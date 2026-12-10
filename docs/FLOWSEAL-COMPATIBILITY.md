# Flowseal и MuseDPI: что переносится

Проверено **10 декабря 2026**. Последний релиз upstream —
[2.0.0](https://github.com/Flowseal/zapret-discord-youtube/releases/tag/2.0.0),
опубликован 3 декабря 2026. Данные зафиксированы на
[коммите 7c8937d](https://github.com/Flowseal/zapret-discord-youtube/tree/7c8937de28e0cf6534e565f2ee3820450018e7f0).

MuseDPI развивается для **iOS и Android**. Поддержка Windows перенесена в отдельный проект
[Wakizashi](https://github.com/zondaxxx/Wakizashi) на базе `winws2`/`winws`.

## Мобильный каталог

Поколение 8 сохраняет 17 прежних стратегий и добавляет 7 новых записей (всего 24 активных):
пять профилей TCP/TLS с раздельными протокольными группами (`multidisorder-mid`, `sni-bounds`,
`record-disorder`, `oob-record`, `tlsminor-mid`) и два профиля с новыми UDP-приманками из
Flowseal 2.0.0 (`quic_initial_www_google_com_2.bin` и `quic_initial_rutube_ru.bin`).
Google QUIC (`f4589c57…`) и Discord (`2fe18b3b…`) остались побайтно прежними.

## Границы совместимости на iOS и Android

Мобильные профили на базе **ByeDPI 0.17.3** не эмулируют `winws2`, Lua-скрипты десинхронизации
(`wssize`, `Youtube WS`, `quic-upgrade`), `hostfakesplit`, `seqovl`, `fooling`, TCP fake injection,
фильтрацию Discord/STUN по L7 и WinDivert.

## Проверяемость

Метаданные и хеши встроенных приманок: `THIRD_PARTY_LICENSES/Flowseal-zapret.txt`.
Все 24 активные записи каталога проверены валидатором Ed25519 (`scripts/validate_strategy_catalog.swift`),
тестами Apple-валидатора `SBDConfigTests` и запуском patched-ядра с SOCKS5-рукопожатием (`scripts/test_strategy_candidates.py`).

Эти проверки не доказывают обход блокировок: домашняя и мобильная сеть РФ, звонки,
игры, видео и устойчивость сессий требуют отдельного тестирования на конкретной сети.
