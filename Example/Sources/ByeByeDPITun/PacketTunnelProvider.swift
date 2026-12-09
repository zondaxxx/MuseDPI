//
//  PacketTunnelProvider.swift
//  ByeByeDPITun
//
//  Created by developer on 25.03.2026.
//

import CoreFoundation
import SystemConfiguration
import NetworkExtension
import Tun2SocksKit
import Darwin
#if canImport(ByeDPIKit)
import ByeDPIKit
#elseif canImport(ByeDPIKitLib)
import ByeDPIKitLib
#endif
//import OSLog

class PacketTunnelProvider: NEPacketTunnelProvider {
    private var tunnelStartedAt: Date?
    private var deadCoreChecks = 0
    private var activeSocksAddress = ""
    private var activeSocksPort: UInt16 = 0
    private let runtimeLogLock = NSLock()
    private var runtimeLogs: [[String: Any]] = []
    
    // Redirects Tun2SOCKS, byedpi stdout/stderr to Console.app
    /*fileprivate static func setupLogRedirection() {
        let pipe = Pipe()
        dup2(pipe.fileHandleForWriting.fileDescriptor, STDOUT_FILENO)
        dup2(pipe.fileHandleForWriting.fileDescriptor, STDERR_FILENO)
        let logger = Logger(subsystem: Constants.PSEUDO_BUNDLE_ID, category: "BBD-NETUN")
        
        Thread.detachNewThread {
            let fileHandle = pipe.fileHandleForReading
            while true {
                let data = fileHandle.availableData
                if data.isEmpty { break }
                if let output = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines), !output.isEmpty {
                    // Записываем в системный лог Apple
                    logger.debug("\(output, privacy: .public)")
                }
            }
        }
    }*/
    
    private enum NetworkInterface: UInt8 {
        case none
        case wifi
        case wwan
    }
    
    private static var enabledNetworkInterface: NetworkInterface {
        get {
            var zeroAddress = sockaddr_in()
            zeroAddress.sin_len = UInt8(MemoryLayout.size(ofValue: zeroAddress))
            zeroAddress.sin_family = sa_family_t(AF_INET)
            
            guard let reachability = withUnsafePointer(to: &zeroAddress, {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    SCNetworkReachabilityCreateWithAddress(nil, $0)
                }
            }) else {
                return .none
            }
            
            var flags: SCNetworkReachabilityFlags = []
            if (!SCNetworkReachabilityGetFlags(reachability, &flags)) {
                return .none
            }
            
            let isReachable = flags.contains(.reachable)
            let needsConnection = flags.contains(.connectionRequired)
            let canConnectAutomatically = flags.contains(.connectionOnDemand) || flags.contains(.connectionOnTraffic)
            let canConnectWithoutUserInteraction = canConnectAutomatically && !flags.contains(.interventionRequired)
            
            let isNetworkReachable = isReachable && (!needsConnection || canConnectWithoutUserInteraction)
            
            if !isNetworkReachable {
                return .none
            }
            
            #if os(iOS)
            if flags.contains(.isWWAN) {
                return .wwan
            }
            #endif
            
            return .wifi
        }
    }

    override func startTunnel(options: [String : NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        resetRuntimeLogs()
        appendRuntimeLog("Packet Tunnel start requested")
        let cachedConfig = protocolConfiguration as? NETunnelProviderProtocol
        let stockSocksListenIp = options?[UserDefaultsAppKeys.selectedByeDPIListenIpAddrKey.rawValue] as? String ?? cachedConfig?.byeDPIListenIp ?? "127.0.0.1"
        var socksListenIp = stockSocksListenIp
        if (socksListenIp == "127.0.0.1" || socksListenIp == "::1" || socksListenIp == "0.0.0.0" || socksListenIp == "::") {
            // iOS 18+ permits a Packet Tunnel extension to use loopback for its
            // in-process SOCKS server. This avoids cellular-IP hairpinning and
            // interface changes while the tunnel is active.
            if #available(iOS 18.0, *) {
                socksListenIp = "127.0.0.1"
            } else if PacketTunnelProvider.enabledNetworkInterface == .wifi {
                // Older iOS versions require a physical interface address.
                //Wi-Fi or Ethernet -> Get device local IP address
                if let localAddress = getLNWAddress(), !localAddress.isEmpty {
                    socksListenIp = localAddress
                } else {
                    socksListenIp = "0.0.0.0"
                }
            } else if (PacketTunnelProvider.enabledNetworkInterface == .wwan) {
                if let cellularAddress = getCellularAddress(), !cellularAddress.isEmpty {
                   socksListenIp = cellularAddress
                } else {
                    socksListenIp = "0.0.0.0"
                }
            } else {
                socksListenIp = "0.0.0.0"
            }
        }
        
        var port = options?[UserDefaultsAppKeys.selectedByeDPIListenPortKey.rawValue] as? UInt16 ?? cachedConfig?.byeDPIListenPort ?? 10800
        if (port == 0) {
            port = 10800
        }
        var bufSize = options?[UserDefaultsAppKeys.selectedByeDPIBufSizeKey.rawValue] as? UInt32 ?? cachedConfig?.byeDPIBufSize ?? 16384
        if (bufSize == 0) {
            bufSize = 16384
        }
        var maxConn = options?[UserDefaultsAppKeys.selectedByeDPIMaxConn.rawValue] as? UInt16 ?? cachedConfig?.byeDPIMaxConn ?? 512
        if (maxConn == 0) {
            maxConn = 512
        }
        let ttl = options?[UserDefaultsAppKeys.selectedByeDPITTL.rawValue] as? UInt8 ?? cachedConfig?.byeDPITTL
        let noDomain = options?[UserDefaultsAppKeys.byeDPIRestrictDomainResolve.rawValue] as? Bool ?? cachedConfig?.byeDPINoDomains ?? false
        let noUDP = options?[UserDefaultsAppKeys.byeDPIRestrictUDP.rawValue] as? Bool ?? cachedConfig?.byeDPINoUDP ?? false
        let logLevelRaw = options?[UserDefaultsAppKeys.selectedbyeDPILogLevel.rawValue] as? UInt8 ?? cachedConfig?.byeDPILogLevel
        var args: [String] = [
            "-i", socksListenIp,
            "-p", String(port),
            "-b", String(bufSize),
            "-c", String(maxConn)
        ]
        if let safeTtl = ttl, safeTtl != 0 {
            args.append(contentsOf: ["-g", String(safeTtl)])
        }
        if (noDomain) {
            args.append("-N")
        }
        if (noUDP) {
            args.append("-U")
        }
        if let safeLogLevel = logLevelRaw {
            args.append(contentsOf: ["-x", String(safeLogLevel)])
        }
        
        var usedStrategyArgs = false
        if let safeArgs = options?[UserDefaultsAppKeys.selectedByeDPICmdArgsKey.rawValue] as? [String] ?? cachedConfig?.byeDPICmdArgs, !safeArgs.isEmpty {
            args = safeArgs
            usedStrategyArgs = true
            Self.replaceOption(in: &args, names: ["-i", "--ip"], value: socksListenIp)
            Self.replaceOption(in: &args, names: ["-p", "--port"], value: String(port))
        }

        let tunnelModeRaw = options?[UserDefaultsAppKeys.tunnelMode.rawValue] as? String ?? cachedConfig?.tunnelMode ?? "full"
        let tunnelMode = tunnelModeRaw == "smart" ? "smart" : "full"
        let fakeSNIValue = options?[UserDefaultsAppKeys.fakeSNI.rawValue] as? String ?? cachedConfig?.fakeSNI ?? "google.com"
        let safeFakeSNI = Self.sanitizedFakeSNI(fakeSNIValue)
        args = args.map { $0.replacingOccurrences(of: "{sni}", with: safeFakeSNI) }

        if tunnelMode == "smart", usedStrategyArgs {
            let smartHosts = options?[UserDefaultsAppKeys.smartTargetHostsKey.rawValue] as? String ?? cachedConfig?.smartTargetHosts ?? ""
            let hasHostGroup = args.contains { $0 == "-k" || $0.hasPrefix("-Kt") || $0.hasPrefix("-Kh") }
            if !smartHosts.isEmpty, !hasHostGroup {
                // Restrict the whole strategy to the selected service domains:
                // unmatched traffic falls through to ByeDPI's default pass-through.
                // Insert at the start of the strategy groups — after the global
                // listener options (-i/-p/-b/-c/-g/-x pairs, -N/-U flags) that
                // SBDConfig.args puts first, and after a leading QUIC-drop
                // group, which must stay first to win over later UDP groups.
                // Inserting at index 0 put the group before the globals and
                // merged them into the group parse.
                var insertionIndex = 0
                let globalPairOptions: Set<String> = ["-i", "-p", "-b", "-c", "-g", "-x"]
                let globalFlagOptions: Set<String> = ["-N", "-U"]
                while insertionIndex < args.count {
                    let token = args[insertionIndex]
                    if globalPairOptions.contains(token), insertionIndex + 1 < args.count {
                        insertionIndex += 2
                    } else if globalFlagOptions.contains(token) {
                        insertionIndex += 1
                    } else {
                        break
                    }
                }
                if args.count >= insertionIndex + 4,
                   args[insertionIndex] == "-Ku",
                   args[insertionIndex + 3] == "-An" {
                    insertionIndex += 4
                }
                args.insert(contentsOf: ["-Kt,h", smartHosts], at: insertionIndex)
            }
        }
        appendRuntimeLog("Tunnel mode: \(tunnelMode), Fake SNI: \(safeFakeSNI)")

        appendRuntimeLog("SOCKS endpoint: \(socksListenIp):\(port)")
        appendRuntimeLog("ByeDPI args: \(Self.logSafeArgs(args))")
        
        let tunMtu = options?[UserDefaultsAppKeys.selectedTunMtuKey.rawValue] as? UInt16 ?? cachedConfig?.tunMtu ?? 1500
        let tunIpAddr = "10.0.0.1"
        //iOS <10 - ~5mb memory max
        //iOS 10..14 - 15 mb memory max
        //iOS 15+ - 50 mb memory max
        //iOS Low memory usage tips - https://github.com/heiher/hev-socks5-tunnel?tab=readme-ov-file#low-memory-usage
        let tun2SocksConfigYAML = """
tunnel:
  mtu: \(tunMtu)

socks5:
  port: \(port)
  address: \(socksListenIp)
  udp: 'udp'

misc:
  task-stack-size: 24576 # 20480 + tcp-buffer-size 
  tcp-buffer-size: 4096 
  max-session-count: 1200 
  connect-timeout: 5000
  tcp-read-write-timeout: 300000
  udp-read-write-timeout: 30000
  log-level: error
"""
#if DEBUG
        //args.insert("-x2", at: 0)
        //tun2SocksConfigYAML += "\n  log-file: stdout\n  log-level: debug"
        //PacketTunnelProvider.setupLogRedirection()
#endif
        
        let tunnelSettings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: socksListenIp)
        tunnelSettings.mtu = NSNumber(integerLiteral: Int(tunMtu))
        //Set default DNS
        let dnsSettings = NEDNSSettings(servers: ["8.8.8.8", "8.8.4.4", "1.1.1.1"])
        dnsSettings.matchDomains = [""]
        tunnelSettings.dnsSettings = dnsSettings
        var dnsLogDescription = "plain [8.8.8.8, 8.8.4.4, 1.1.1.1]"
        if let safeDnsAddr = options?[UserDefaultsAppKeys.selectedDnsOverAddrKey.rawValue] as? String ?? cachedConfig?.dnsOverAddr, !safeDnsAddr.isEmpty {
            if (safeDnsAddr.hasPrefix("http") || safeDnsAddr.split(separator: ".").count != 4) {
                //DoH or DoT
                if let safeResolvedServers = options?[UserDefaultsAppKeys.resolvedDnsServersKey.rawValue] as? [String] ?? cachedConfig?.resolvedDnsServers, !safeResolvedServers.isEmpty {
                    if (safeDnsAddr.hasPrefix("http")) {
                        //DoH
                        let dohSettings = NEDNSOverHTTPSSettings(servers: safeResolvedServers)
                        if let safeUrl = URL(string: safeDnsAddr) {
                            dohSettings.serverURL = safeUrl
                            dohSettings.matchDomains = [""]
                            tunnelSettings.dnsSettings = dohSettings
                            dnsLogDescription = "DoH \(safeDnsAddr) via \(safeResolvedServers)"
                        }
                    } else {
                        //DoT
                        let dotSettings = NEDNSOverTLSSettings(servers: safeResolvedServers)
                        dotSettings.serverName = safeDnsAddr
                        dotSettings.matchDomains = [""]
                        tunnelSettings.dnsSettings = dotSettings
                        dnsLogDescription = "DoT \(safeDnsAddr) via \(safeResolvedServers)"
                    }
                }
            } else {
                //General plain DNS
                let dnsSettings = NEDNSSettings(servers: [safeDnsAddr])
                dnsSettings.matchDomains = [""]
                tunnelSettings.dnsSettings = dnsSettings
                dnsLogDescription = "plain \(safeDnsAddr)"
            }
        }
        appendRuntimeLog("DNS: \(dnsLogDescription)")
        let ipv4Settings = NEIPv4Settings(addresses: [tunIpAddr], subnetMasks: ["255.255.255.0"])
        ipv4Settings.includedRoutes = [
            NEIPv4Route.default()
        ]
        ipv4Settings.excludedRoutes = [
            NEIPv4Route(destinationAddress: "192.168.0.0", subnetMask: "255.255.0.0"),
            NEIPv4Route(destinationAddress: "172.16.0.0", subnetMask: "255.240.0.0"),
            NEIPv4Route(destinationAddress: "10.0.0.0",    subnetMask: "255.0.0.0"),
            NEIPv4Route(destinationAddress: "100.64.0.0",  subnetMask: "255.192.0.0"),
            
            // Google DNS
            NEIPv4Route(destinationAddress: "8.8.8.8", subnetMask: "255.255.255.255"),
            NEIPv4Route(destinationAddress: "8.8.4.4", subnetMask: "255.255.255.255"),
            // Cloudflare DNS
            NEIPv4Route(destinationAddress: "1.1.1.1", subnetMask: "255.255.255.255"),
            NEIPv4Route(destinationAddress: "1.0.0.1", subnetMask: "255.255.255.255"),
            // Quad9 DNS
            NEIPv4Route(destinationAddress: "9.9.9.9", subnetMask: "255.255.255.255"),
            NEIPv4Route(destinationAddress: "149.112.112.112", subnetMask: "255.255.255.255"),
            // Comss DNS
            NEIPv4Route(destinationAddress: "83.220.169.155", subnetMask: "255.255.255.255"),
            NEIPv4Route(destinationAddress: "195.133.25.16", subnetMask: "255.255.255.255"),
            // Adguard DNS
            NEIPv4Route(destinationAddress: "94.140.14.14", subnetMask: "255.255.255.255"),
            NEIPv4Route(destinationAddress: "94.140.14.15", subnetMask: "255.255.255.255"),
        ]
        if (socksListenIp != "0.0.0.0") {
            ipv4Settings.excludedRoutes?.append(NEIPv4Route(destinationAddress: socksListenIp, subnetMask: "255.255.255.255"))
        }
        tunnelSettings.ipv4Settings = ipv4Settings

        // Capture IPv6 as well. Without this route, IPv6-capable apps can bypass
        // the local DPI strategy on dual-stack Wi-Fi and cellular networks.
        let ipv6Settings = NEIPv6Settings(
            addresses: ["fd00::1"],
            networkPrefixLengths: [64]
        )
        ipv6Settings.includedRoutes = [NEIPv6Route.default()]
        tunnelSettings.ipv6Settings = ipv6Settings
    
        let tun2SocksConfig = Socks5Tunnel.Config.string(content: tun2SocksConfigYAML)
        
        let launchArgs = args
        let launchSocksAddress = socksListenIp
        let launchSocksPort = port

        setTunnelNetworkSettings(tunnelSettings) { setErr in
            if let safeSetErr = setErr {
                self.appendRuntimeLog("Network settings failed: \(safeSetErr.localizedDescription)", level: "error")
                completionHandler(safeSetErr)
                return
            }
            self.appendRuntimeLog("Network settings applied (MTU \(tunMtu), IPv4 + IPv6)")
            Task(priority: .high) {
                if let byeDPIStartErr = await ByeDPI.start(args: launchArgs) {
                    self.appendRuntimeLog("ByeDPI failed: \(byeDPIStartErr.localizedDescription)", level: "error")
                    completionHandler(byeDPIStartErr)
                    UserDefaultsAppProperties.byeDPIVPNRunning = false
                    if let safeCenter = CFNotificationCenterGetDarwinNotifyCenter() {
                        CFNotificationCenterPostNotification(safeCenter, .byeDPIVpnStopped, nil, nil, true)
                    }
                    return
                }
                self.appendRuntimeLog("ByeDPI listener started")
                if let healthError = self.verifyLocalSocks5(
                    address: launchSocksAddress,
                    port: launchSocksPort
                ) {
                    self.appendRuntimeLog("SOCKS5 handshake failed: \(healthError.localizedDescription)", level: "error")
                    _ = ByeDPI.forceStop()
                    UserDefaultsAppProperties.byeDPIVPNRunning = false
                    completionHandler(healthError)
                    return
                }
                self.appendRuntimeLog("SOCKS5 handshake passed", level: "success")
                let hevSocksStartOpCode = await Socks5Tunnel.run(with: tun2SocksConfig)
                if (hevSocksStartOpCode == 0) {
                    self.activeSocksAddress = launchSocksAddress
                    self.activeSocksPort = launchSocksPort
                    self.tunnelStartedAt = Date()
                    self.deadCoreChecks = 0
                    self.scheduleCoreWatchdog()
                    UserDefaultsAppProperties.byeDPIVPNRunning = true
                    if let safeCenter = CFNotificationCenterGetDarwinNotifyCenter() {
                        CFNotificationCenterPostNotification(safeCenter, .byeDPIVpnStarted, nil, nil, true)
                    }
                    self.appendRuntimeLog("tun2socks started; tunnel is ready", level: "success")
                    completionHandler(nil)
                    return
                }
                self.appendRuntimeLog("tun2socks failed with code \(hevSocksStartOpCode)", level: "error")
                _ = ByeDPI.forceStop()
                UserDefaultsAppProperties.byeDPIVPNRunning = false
                if let safeCenter = CFNotificationCenterGetDarwinNotifyCenter() {
                    CFNotificationCenterPostNotification(safeCenter, .byeDPIVpnStopped, nil, nil, true)
                }
                completionHandler(NSError(domain: NEVPNErrorDomain, code: Int(hevSocksStartOpCode)))
            }
        }
    }
    
    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        appendRuntimeLog("Packet Tunnel stopping (reason \(reason.rawValue))")
        UserDefaultsAppProperties.byeDPIVPNRunning = false
        if let safeCenter = CFNotificationCenterGetDarwinNotifyCenter() {
            CFNotificationCenterPostNotification(safeCenter, .byeDPIVpnStopped, nil, nil, true)
        }
        Socks5Tunnel.stop()
        tunnelStartedAt = nil
        if (ByeDPI.proxyStarted) {
            _ = ByeDPI.forceStop()
        }
        completionHandler()
    }
    
    override func handleAppMessage(_ messageData: Data, completionHandler: ((Data?) -> Void)?) {
        guard let handler = completionHandler else { return }
        let stats = Socks5Tunnel.stats
        let payload: [String: Any] = [
            "coreRunning": ByeDPI.proxyStarted,
            "socksAddress": activeSocksAddress,
            "socksPort": Int(activeSocksPort),
            "uptimeSeconds": tunnelStartedAt.map { Int(Date().timeIntervalSince($0)) } ?? 0,
            "upPackets": stats.up.packets,
            "upBytes": stats.up.bytes,
            "downPackets": stats.down.packets,
            "downBytes": stats.down.bytes,
            "logs": runtimeLogSnapshot(),
        ]
        handler(try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]))
    }
    
    // sleep/wake are power notifications: the tunnel, tun2socks and the ByeDPI
    // listener all stay alive. Flipping byeDPIVPNRunning here made the widget
    // and the home screen report "disconnected" on every screen lock.
    override func sleep(completionHandler: @escaping () -> Void) {
        appendRuntimeLog("Device sleep notification received; tunnel stays up")
        completionHandler()
    }
    
    override func wake() {
        appendRuntimeLog("Device wake notification received")
        if ByeDPI.proxyStarted, !UserDefaultsAppProperties.byeDPIVPNRunning {
            UserDefaultsAppProperties.byeDPIVPNRunning = true
            if let safeCenter = CFNotificationCenterGetDarwinNotifyCenter() {
                CFNotificationCenterPostNotification(safeCenter, .byeDPIVpnStarted, nil, nil, true)
            }
        }
    }

    /// Watches the ByeDPI core after the tunnel is reported connected. If the
    /// core dies (crash, rejected strategy on first real connection), tun2socks
    /// would keep routing all device traffic into a dead SOCKS listener forever
    /// — the VPN icon stays on while nothing loads. Two consecutive dead checks
    /// (~10 s) tear the tunnel down with an error so the system removes the
    /// routes and connectivity outside the tunnel comes back instead of a
    /// silent blackhole. The loop ends when stopTunnel clears tunnelStartedAt.
    private func scheduleCoreWatchdog() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            guard let self = self, self.tunnelStartedAt != nil else { return }
            if ByeDPI.proxyStarted {
                self.deadCoreChecks = 0
                self.scheduleCoreWatchdog()
                return
            }
            self.deadCoreChecks += 1
            if self.deadCoreChecks >= 2 {
                self.appendRuntimeLog("ByeDPI core is dead after tunnel start; tearing tunnel down instead of blackholing all traffic", level: "error")
                _ = ByeDPI.forceStop()
                Socks5Tunnel.stop()
                self.tunnelStartedAt = nil
                UserDefaultsAppProperties.byeDPIVPNRunning = false
                self.cancelTunnelWithError(
                    NSError(
                        domain: "MuseDPI.Tunnel",
                        code: 3001,
                        userInfo: [NSLocalizedDescriptionKey: "ByeDPI core stopped unexpectedly"]
                    )
                )
                return
            }
            self.scheduleCoreWatchdog()
        }
    }

    /// Same acceptance rules as the app-side PalkaFakeSNI, reduced to a plain
    /// hostname check: the extension only receives an already-sanitized value
    /// via start options, this guards against stale cached configurations.
    private static func sanitizedFakeSNI(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let schemeRange = value.range(of: "://") {
            value = String(value[schemeRange.upperBound...])
        }
        value = String(value.split(separator: "/").first ?? "")
        if let colonRange = value.range(of: ":") {
            value = String(value[..<colonRange.lowerBound])
        }
        while value.hasSuffix(".") { value.removeLast() }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789-.")
        guard value.count >= 4, value.count <= 253, value.contains("."),
              value.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            return "google.com"
        }
        return value
    }

    private static func replaceOption(
        in args: inout [String],
        names: [String],
        value: String
    ) {
        if let index = args.firstIndex(where: { names.contains($0) }), index + 1 < args.count {
            args[index + 1] = value
            return
        }
        guard let preferredName = names.first else { return }
        args.insert(contentsOf: [preferredName, value], at: 0)
    }

    private static func logSafeArgs(_ args: [String]) -> String {
        let joined = args.joined(separator: " ")
        guard joined.count > 420 else { return joined }
        return String(joined.prefix(420)) + "…"
    }

    private func resetRuntimeLogs() {
        runtimeLogLock.lock()
        runtimeLogs.removeAll(keepingCapacity: true)
        runtimeLogLock.unlock()
        UserDefaultsAppProperties.tunnelRuntimeLogs = try? JSONSerialization.data(
            withJSONObject: [],
            options: []
        )
    }

    private func appendRuntimeLog(_ message: String, level: String = "info") {
        let entry: [String: Any] = [
            "timestamp": Date().timeIntervalSince1970,
            "level": level,
            "message": message,
        ]
        runtimeLogLock.lock()
        runtimeLogs.append(entry)
        if runtimeLogs.count > 80 {
            runtimeLogs.removeFirst(runtimeLogs.count - 80)
        }
        let snapshot = runtimeLogs
        runtimeLogLock.unlock()
        UserDefaultsAppProperties.tunnelRuntimeLogs = try? JSONSerialization.data(
            withJSONObject: snapshot,
            options: [.sortedKeys]
        )
    }

    private func runtimeLogSnapshot() -> [[String: Any]] {
        runtimeLogLock.lock()
        let snapshot = runtimeLogs
        runtimeLogLock.unlock()
        return snapshot
    }

    private func verifyLocalSocks5(address: String, port: UInt16) -> Error? {
        let socketFD = Darwin.socket(AF_INET, SOCK_STREAM, 0)
        guard socketFD >= 0 else {
            return NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
        defer { Darwin.close(socketFD) }

        var timeout = timeval(tv_sec: 2, tv_usec: 0)
        _ = withUnsafePointer(to: &timeout) {
            Darwin.setsockopt(socketFD, SOL_SOCKET, SO_RCVTIMEO, $0, socklen_t(MemoryLayout<timeval>.size))
        }
        _ = withUnsafePointer(to: &timeout) {
            Darwin.setsockopt(socketFD, SOL_SOCKET, SO_SNDTIMEO, $0, socklen_t(MemoryLayout<timeval>.size))
        }

        var socketAddress = sockaddr_in()
        socketAddress.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        socketAddress.sin_family = sa_family_t(AF_INET)
        socketAddress.sin_port = in_port_t(port).bigEndian
        guard inet_pton(AF_INET, address, &socketAddress.sin_addr) == 1 else {
            return NSError(
                domain: "MuseDPI.Tunnel",
                code: 2001,
                userInfo: [NSLocalizedDescriptionKey: "Invalid local SOCKS address: \(address)"]
            )
        }

        let connectResult = withUnsafePointer(to: &socketAddress) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(socketFD, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard connectResult == 0 else {
            return NSError(
                domain: "MuseDPI.Tunnel",
                code: 2002,
                userInfo: [NSLocalizedDescriptionKey: "ByeDPI SOCKS listener is unreachable (errno \(errno))"]
            )
        }

        let greeting: [UInt8] = [0x05, 0x01, 0x00]
        let sent = greeting.withUnsafeBytes {
            Darwin.send(socketFD, $0.baseAddress, $0.count, 0)
        }
        guard sent == greeting.count else {
            return NSError(
                domain: "MuseDPI.Tunnel",
                code: 2003,
                userInfo: [NSLocalizedDescriptionKey: "ByeDPI rejected the SOCKS greeting"]
            )
        }

        var response = [UInt8](repeating: 0, count: 2)
        let received = response.withUnsafeMutableBytes {
            Darwin.recv(socketFD, $0.baseAddress, $0.count, 0)
        }
        guard received == 2, response == [0x05, 0x00] else {
            return NSError(
                domain: "MuseDPI.Tunnel",
                code: 2004,
                userInfo: [NSLocalizedDescriptionKey: "ByeDPI SOCKS handshake failed"]
            )
        }
        // A successful greeting only proves the listener accepts connections.
        // Probe an actual CONNECT upstream before the tunnel is declared
        // ready: reporting connected with a dead upstream blackholes all
        // device traffic into tun2socks, which is exactly the failure where
        // the VPN icon is on but nothing loads.
        let probeTargets: [[UInt8]] = [[1, 1, 1, 1], [8, 8, 8, 8]]
        for target in probeTargets {
            if socksConnectProbe(address: address, port: port, targetIPv4: target) {
                return nil
            }
        }
        return NSError(
            domain: "MuseDPI.Tunnel",
            code: 2005,
            userInfo: [NSLocalizedDescriptionKey: "SOCKS5 CONNECT probe failed via 1.1.1.1 and 8.8.8.8; upstream unreachable through ByeDPI"]
        )
    }

    /// Opens a fresh SOCKS connection and issues CONNECT to the given IPv4
    /// target. True only when the proxy replies with success — the listener
    /// is up *and* upstream connectivity works through it.
    private func socksConnectProbe(address: String, port: UInt16, targetIPv4: [UInt8]) -> Bool {
        let socketFD = Darwin.socket(AF_INET, SOCK_STREAM, 0)
        guard socketFD >= 0 else { return false }
        defer { Darwin.close(socketFD) }

        var timeout = timeval(tv_sec: 2, tv_usec: 0)
        _ = withUnsafePointer(to: &timeout) {
            Darwin.setsockopt(socketFD, SOL_SOCKET, SO_RCVTIMEO, $0, socklen_t(MemoryLayout<timeval>.size))
        }
        _ = withUnsafePointer(to: &timeout) {
            Darwin.setsockopt(socketFD, SOL_SOCKET, SO_SNDTIMEO, $0, socklen_t(MemoryLayout<timeval>.size))
        }

        var socketAddress = sockaddr_in()
        socketAddress.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        socketAddress.sin_family = sa_family_t(AF_INET)
        socketAddress.sin_port = in_port_t(port).bigEndian
        guard inet_pton(AF_INET, address, &socketAddress.sin_addr) == 1 else { return false }

        let connectResult = withUnsafePointer(to: &socketAddress) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(socketFD, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard connectResult == 0 else { return false }

        let greeting: [UInt8] = [0x05, 0x01, 0x00]
        let sentGreeting = greeting.withUnsafeBytes {
            Darwin.send(socketFD, $0.baseAddress, $0.count, 0)
        }
        guard sentGreeting == greeting.count else { return false }
        var greetingResponse = [UInt8](repeating: 0, count: 2)
        let receivedGreeting = greetingResponse.withUnsafeMutableBytes {
            Darwin.recv(socketFD, $0.baseAddress, $0.count, 0)
        }
        guard receivedGreeting == 2, greetingResponse == [0x05, 0x00] else { return false }

        var request: [UInt8] = [0x05, 0x01, 0x00, 0x01]
        request.append(contentsOf: targetIPv4)
        request.append(contentsOf: [0x01, 0xBB]) // port 443
        let sentRequest = request.withUnsafeBytes {
            Darwin.send(socketFD, $0.baseAddress, $0.count, 0)
        }
        guard sentRequest == request.count else { return false }

        var reply = [UInt8](repeating: 0, count: 4)
        var receivedTotal = 0
        while receivedTotal < 4 {
            let chunk = reply.withUnsafeMutableBytes {
                Darwin.recv(socketFD, $0.baseAddress!.advanced(by: receivedTotal), 4 - receivedTotal, 0)
            }
            if chunk <= 0 { return false }
            receivedTotal += chunk
        }
        return reply[0] == 0x05 && reply[1] == 0x00
    }
    
    func getLNWAddress() -> String? {
        var address: String?

        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0 else { return nil }
        guard let firstAddr = ifaddr else { return nil }

        for ptr in sequence(first: firstAddr, next: { $0.pointee.ifa_next }) {
            let interface = ptr.pointee
            let addrFamily = interface.ifa_addr.pointee.sa_family

            if addrFamily == UInt8(AF_INET) {
                let name = String(cString: interface.ifa_name)
                if (!name.hasPrefix("en")) {
                    // Not Wi-Fi -> Skip
                    continue
                }
                var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                getnameinfo(interface.ifa_addr, socklen_t(interface.ifa_addr.pointee.sa_len),
                            &hostname, socklen_t(hostname.count),
                            nil, socklen_t(0), NI_NUMERICHOST)
                address = String(cString: hostname)
                if (name == "en0") {
                    break
                }
            }
        }
        freeifaddrs(ifaddr)

        return address
    }
    
    func getCellularAddress() -> String? {
        var address: String?

        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0 else { return nil }
        guard let firstAddr = ifaddr else { return nil }

        for ptr in sequence(first: firstAddr, next: { $0.pointee.ifa_next }) {
            let interface = ptr.pointee
            let addrFamily = interface.ifa_addr.pointee.sa_family

            if addrFamily == UInt8(AF_INET) {
                let name = String(cString: interface.ifa_name)
                if (!name.hasPrefix("pdp_ip")) {
                    // Not cellular -> Skip
                    continue
                }
                var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                getnameinfo(interface.ifa_addr, socklen_t(interface.ifa_addr.pointee.sa_len),
                            &hostname, socklen_t(hostname.count),
                            nil, socklen_t(0), NI_NUMERICHOST)
                address = String(cString: hostname)
                if (name == "pdp_ip0") {
                    break
                }
            }
        }
        freeifaddrs(ifaddr)

        return address
    }
}
