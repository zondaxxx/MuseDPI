//
//  PalkaPreset.swift
//  PalkaDPI
//
//  A conservative, local-only preset built only from primitives available in
//  the Apple ByeDPI build. Flowseal's raw-packet tricks are intentionally not
//  represented here because iOS cannot provide WinDivert/NFQUEUE semantics.
//

import Foundation

enum PalkaPreset {
    static let id = "builtin.multisplit.v3"
    static let name = "MuseDPI Multisplit"

    static let catalogTargetsPlaceholder = "{palka_targets}"
    static var hostsArgument: String {
        PalkaService.targetsArgument(for: PalkaService.defaultIDs)
    }

    /// Strategy groups:
    /// 1. Split the target TLS ClientHello into several ordinary TCP writes.
    /// 2. Morph clear-text HTTP requests for the same selected hosts.
    /// 3. The final empty group passes all unmatched traffic through normally.
    ///
    /// UDP fake groups are deliberately absent from the offline fallback. The
    /// signed online catalog carries the real Flowseal QUIC/Discord payloads;
    /// sending the engine's default 64 zero bytes was ineffective.
    static let recommendedTemplateArgs: [String] = [
        "-Kt,h", catalogTargetsPlaceholder, "-s1", "-s1+s", "-s3+s", "-s6+s", "-An",
        "-Kh", catalogTargetsPlaceholder, "-Mh,d,r", "-s1+h", "-An",
    ]

    static var recommendedCommandArgs: [String] {
        resolve(template: recommendedTemplateArgs, serviceIDs: PalkaService.defaultIDs)
    }

    /// Leading group that silently drops QUIC (UDP/443). Placed first so it wins
    /// over any UDP fake group in the template; TCP traffic never matches it.
    static let quicDropGroupArgs: [String] = ["-Ku", "-V443", "--udp-drop", "-An"]

    static func resolve(
        template: [String],
        serviceIDs: [String],
        customDomains: [String] = [],
        blockQUIC: Bool = UserDefaultsAppProperties.blockQUICEnabled,
        fakeSNI: String = UserDefaultsAppProperties.fakeSNI
    ) -> [String] {
        let targets = PalkaService.targetsArgument(for: serviceIDs, customDomains: customDomains)
        let resolved = template.map { argument -> String in
            if argument == catalogTargetsPlaceholder {
                return targets
            }
            return argument.replacingOccurrences(of: "{sni}", with: fakeSNI)
        }
        guard blockQUIC, !resolved.isEmpty, !resolved.contains("--udp-drop") else { return resolved }
        return quicDropGroupArgs + resolved
    }
}

/// User-configurable Fake SNI hostname. It is substituted for the `{sni}`
/// placeholder in strategies (fake packets only); the real TLS handshake and
/// certificate validation are never altered.
enum PalkaFakeSNI {
    static let defaultValue = "google.com"
    static let presets = ["google.com", "www.google.com", "fonts.googleapis.com", "dl.google.com"]

    static func sanitized(_ raw: String) -> String {
        normalize(raw) ?? defaultValue
    }

    static func isValid(_ raw: String) -> Bool {
        normalize(raw) != nil
    }

    /// ASCII hostname only. Internationalized names must be entered in their
    /// punycode (`xn--…`) form, which is also what ByeDPI writes into fake
    /// packets — raw non-ASCII bytes would produce an invalid SNI.
    static func normalize(_ raw: String) -> String? {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let schemeRange = value.range(of: "://") {
            value = String(value[schemeRange.upperBound...])
        }
        value = String(value.split(separator: "/").first ?? "")
        if let colonRange = value.range(of: ":") {
            value = String(value[..<colonRange.lowerBound])
        }
        while value.hasSuffix(".") { value.removeLast() }
        while value.hasPrefix(".") { value.removeFirst() }
        let labels = value.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.count >= 2, value.count >= 4, value.count <= 253 else { return nil }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789-")
        for label in labels {
            guard label.count >= 1, label.count <= 63,
                  !label.hasPrefix("-"), !label.hasSuffix("-"),
                  label.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
                return nil
            }
        }
        guard let tld = labels.last, tld.count >= 2,
              tld.unicodeScalars.allSatisfy({ CharacterSet.letters.contains($0) }) else {
            return nil
        }
        return value
    }
}

/// How the packet tunnel applies DPI evasion. Both modes capture all traffic
/// into the tunnel; they differ in which connections ByeDPI processes:
/// `full` applies the active strategy to every connection, `smart` restricts
/// a strategy without host groups to the user-selected service domains.
enum PalkaTunnelMode: String, CaseIterable {
    case full
    case smart

    static var current: PalkaTunnelMode {
        PalkaTunnelMode(rawValue: UserDefaultsAppProperties.tunnelModeRaw) ?? .full
    }
}
