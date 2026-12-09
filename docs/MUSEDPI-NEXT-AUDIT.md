# MuseDPI Next — аудит ТЗ и матрица применимости

Дата аудита: 2026-12-09. Основа: `zondaxxx/MuseDPI` HEAD
`bd174560667eda70ce4302785e369e4fbea1e905`, iOS-релиз **0.4.8**
(исходники iOS не менялись с тега `v0.4.8`: `git diff v0.4.8..HEAD` по
`Example/Sources`, `SwByeDPI.xcodeproj` пуст).

Зафиксированные версии компонентов:

| Компонент | Версия / коммит |
|---|---|
| ByeDPI (ядро, патченый форк MuseDPI) | минимум `0.17.3` (`minimumEngineVersion` каталога), upstream-заготовка `ba532298de7b28cfe854aea83d061369d13ca290` (`Sources/ByeDPIC/commit-id`) |
| Подписанный каталог стратегий | schema 2, **generation 7**, Ed25519-подпись `strategy-catalog.json.sig` |
| Flowseal UDP-приманки | Flowseal 1.10.4, снимок `2401b7a13837139b0265632464ba563dddbf80d8` (проверено побайтно, см. `FLOWSEAL-COMPATIBILITY.md`) |
| zapret2 / nfqws2 | **не интегрирован** — см. ограничения ниже |
| iOS IPA | unsigned, собирается GitHub Actions `macos-15` (`.github/workflows/build-release.yml`, `scripts/build_unsigned_ipa.sh`) |

## Что уже реализовано в существующем коде

- **Full Tunnel (iOS):** `PacketTunnelProvider` ставит `includedRoutes = default`
  для IPv4 и IPv6, трафик идёт tun2socks → локальный SOCKS5 → ByeDPI.
  Явные исключения маршрутов: приватные сети (10/8, 172.16/12, 192.168/16,
  CGNAT 100.64/10) и IP публичных DNS — они не уходят в туннель.
- **Smart/выборочная обработка:** стратегии применяются по доменам
  (`-k/-Kt,h` + `{palka_targets}` в каталоге), остальной трафик не
  модифицируется на уровне ByeDPI. Профили по сервисам (YouTube, Telegram,
  Discord, Instagram, TikTok, X, WhatsApp и др.) задаются полем `services`
  каталога; пользовательские домены добавляются в список целей.
- **Adaptive Engine:** `StrategyAutomationManager` (автоподбор стратегии,
  `evaluateRecovery`, откат на последнюю рабочую), `NetworkEnvironmentMonitor`
  (смена Wi-Fi/мобильной сети), `ServiceLatencyMonitor` — детерминированные
  измерения доступности сервисов, без «нейросети ради названия».
- **DNS:** системный / пользовательский plain DNS, DNS-over-HTTPS и
  DNS-over-TLS в `PacketTunnelProvider` (ветка `dnsOverAddr`), по умолчанию
  8.8.8.8/8.8.4.4/1.1.1.1. Смена DNS не выдаётся за обход DPI.
- **Подписанные обновления стратегий:** Ed25519-проверка до парсинга,
  защита от даунгрейда generation, проверка `minimumAppVersion`/
  `minimumEngineVersion`, офлайн-кэш до 3 поколений, ручной откат поколения
  на экране каталога (`docs/STRATEGY-CATALOG.md`). Каталог не исполняет
  shell-команды и не загружает бинарники: WinDivert/raw-injection профили
  валидатор отклоняет.
- **Стабильность в туннеле:** SOCKS5 health-check перед стартом tun2socks,
  при отказе ядро останавливается и туннель не помечается запущенным.
- **Custom Fake SNI (0.5.0):** сохраняемая пользователем настройка вместо
  захардкоженного `google.com` — поле с валидацией ASCII-домена в экспертных
  настройках и в настройках тестера стратегий, пресеты
  (`google.com`, `www.google.com`, `fonts.googleapis.com`, `dl.google.com`),
  единый источник `AppProperties.fakeSNI` для тестера, отладчика и
  автоматики. Значение подставляется в `{sni}` при резолве каталога
  (`OnlineStrategyCatalogScreen.resolvedCommandArgs`, `PalkaPreset.resolve`)
  и повторно — в `PacketTunnelProvider` для прямых команд редактора.
  Fake-пакеты не подменяют реальное SNI в штатном TLS-соединении и не
  ломают проверку сертификатов. IDN вводятся в punycode-форме (`xn--…`):
  ByeDPI пишет в фейковый пакет байты строки, сырой не-ASCII SNI был бы
  невалиден.
- **Режимы туннелирования Full/Smart (0.5.0):** обе настройки захватывают
  весь трафик в Packet Tunnel; разница — в обработке ByeDPI. Full применяет
  стратегию ко всем соединениям. Smart, если у стратегии нет host-групп
  (`-k`/`-Kt`/`-Kh`), ограничивает её выбранными доменами сервисов
  (`-Kt,h` + `{palka_targets}`-совместимый список через start options),
  остальное проходит без обработки. Режим и Fake SNI передаются в
  расширение через `providerConfiguration`/start options
  (`NEUtil.generateConnectionParamsFromAppUserDefaults`) и пишутся в
  runtime-лог туннеля. Применяется со следующего подключения.

## Объективные ограничения (не обещаем невозможного)

| Требование ТЗ | Статус | Причина |
|---|---|---|
| zapret2/`nfqws2` на iOS | **невозможно** | nfqws2 требует Linux NFQUEUE/raw packet injection и root; песочница iOS Network Extension этого не даёт. На Windows zapret2 требует WinDivert-драйвер — desktop-сборка MuseDPI на ByeDPI, не nfqws2. |
| Lua-стратегии zapret2 | **не переносится** | Lua-движок nfqws2 завязан на перехват пакетов в ядре ОС; на iOS/Android (VpnService/Network Extension, userspace SOCKS) эквивалента нет. Стратегии MuseDPI — аргументы ByeDPI из подписанного JSON-каталога. |
| Selected Apps на iOS | **не поддерживается ОС** | iOS не даёт per-app туннелирование обычному VPN-приложению (в отличие от Android `VpnService` split-tunneling, где в MuseDPI это есть). На iOS доступна только фильтрация по доменам/IP. |
| Отдельный раздел «Fake SNI» с профилями per-network/per-destination | **частично (0.5.0)** | Есть пользовательская настройка Fake SNI с пресетами и валидацией, единая для тестера/автоматики и `{sni}` в стратегиях. Профилей per-network/per-destination и импорта-экспорта профилей нет — доставка через отдельное поле настроек осознанно проще и не плодит неработающих переключателей. |
| Full Tunnel «абсолютно всего» | **частично** | Исключения обязательны: локальные/приватные сети и IP DNS-серверов исключены из маршрутов, `excludeLocalNetworks`/`excludeDeviceCommunication`/`excludeAPNs` ставит система. Это показывается пользователю как системное ограничение, а не баг. |
| Обход блокировок по IP / белых списков / замедления на уровне L7 | **не решается локально** | Если оператор режет по IP или душит трафик после успешного соединения, локальная обработка пакетов не поможет — нужен внешний маршрут (свой VPN/прокси пользователя, по умолчанию выключен, чужие серверы не подставляются). |
| Готовый подписанный IPA из CI | **unsigned** | GitHub Actions собирает unsigned IPA (`CODE_SIGNING_ALLOWED=NO`). Для установки нужен свой сертификат/профиль: AltStore/Sideloadly с бесплатным Apple ID (ограничения: срок подписи, лимит приложений) или платный Developer account для Network Extension и распространения. |

## Сборка IPA

GitHub Actions (`.github/workflows/build-release.yml`): push в `main` →
`macos-15` → валидация plist и каталога → `./scripts/build_unsigned_ipa.sh`
→ артефакт `MuseDPI-<sha>` (IPA + SHA-256) на 30 дней. По тегу `v*` тот же
IPA публикуется в GitHub Release. Последний успешный прогон на `main` —
43199323508 (2026-11-12); iOS-код с релиза 0.4.8 не менялся, поэтому
релизный `MuseDPI-0.4.8-unsigned.ipa` соответствует текущему iOS-коду.

**Пин Tun2SocksKit = exact 5.16.0.** Релиз 5.20.0 (2026-11-14) сломан
апстримом: checksum в его `Package.swift`
(`a915e2e7…43f47`) не совпадает с фактическим SHA-256 ассета
`HevSocks5Tunnel.xcframework.zip`
(`cef44848…65030`, проверено скачиванием), из-за чего любая свежая
сборка падает на `xcodebuild -list` ещё до компиляции. У 5.16.0
checksum манифеста и ассета совпадают (`44d3ad45…233c`, проверено).
Пин в `SwByeDPI.xcodeproj/project.pbxproj` и `Example/Package.swift`;
снять, когда апстрим починит checksum 5.20.0+.
