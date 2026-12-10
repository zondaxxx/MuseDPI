<div align="center">

<img src="./RepoAssets/muse-banner.png" alt="MuseDPI — локальный обход DPI для iPhone и Android" width="100%" />

<br /><br />

# MuseDPI

**Локальный обход DPI для iPhone и Android с единым морским интерфейсом на базе [ByeDPI](https://github.com/hufrea/byedpi)**  
Без внешнего VPN-сервера · Подписанный онлайн-каталог стратегий (`Ed25519`) · Диагностика DNS / TLS / HTTP / 256 КБ

<p>
  <a href="https://github.com/zondaxxx/MuseDPI/releases/tag/android-v0.5.2">
    <img src="https://img.shields.io/badge/Android-0.5.2-4dc4c2?style=for-the-badge&labelColor=06131c&logo=android&logoColor=4dc4c2" alt="Android 0.5.2" />
  </a>
  <a href="https://github.com/zondaxxx/MuseDPI/releases/tag/v0.4.9">
    <img src="https://img.shields.io/badge/iOS-0.4.9-2b9eb3?style=for-the-badge&labelColor=06131c&logo=apple&logoColor=dff5f1" alt="iOS 0.4.9" />
  </a>
  <a href="https://github.com/zondaxxx/MuseDPI/releases">
    <img src="https://img.shields.io/github/downloads/zondaxxx/MuseDPI/total?style=for-the-badge&color=1f7a8c&labelColor=06131c&label=Downloads" alt="Downloads" />
  </a>
  <a href="https://github.com/zondaxxx/MuseDPI/actions/workflows/build-release.yml">
    <img src="https://img.shields.io/github/actions/workflow/status/zondaxxx/MuseDPI/build-release.yml?branch=main&style=for-the-badge&label=iOS%20CI&labelColor=06131c&logo=githubactions" alt="iOS CI" />
  </a>
  <a href="https://github.com/zondaxxx/MuseDPI/actions/workflows/android.yml">
    <img src="https://img.shields.io/github/actions/workflow/status/zondaxxx/MuseDPI/android.yml?branch=main&style=for-the-badge&label=Android%20CI&labelColor=06131c&logo=githubactions" alt="Android CI" />
  </a>
  <a href="./LICENSE">
    <img src="https://img.shields.io/badge/License-AGPL--3.0-3caea3?style=for-the-badge&labelColor=06131c" alt="AGPL-3.0" />
  </a>
</p>

<p>
  <a href="#быстрая-загрузка">Скачать</a> ·
  <a href="#скриншоты-интерфейса">Скриншоты</a> ·
  <a href="#возможности">Возможности</a> ·
  <a href="#онлайн-каталог-стратегий">Каталог стратегий</a> ·
  <a href="#сборка-и-структура">Сборка</a> ·
  <a href="#безопасность-и-лицензии">Безопасность</a>
</p>

</div>

---

> [!NOTE]
> **Локальная обработка без удалённых серверов.** MuseDPI поднимает системный VPN-туннель только для маршрутизации трафика в локальное ядро ByeDPI прямо на телефоне. Приложение **не скрывает IP-адрес**, **не меняет страну** и не добавляет VPN-шифрование.

> [!TIP]
> **Ищете версию для Windows?** Десктопный клиент полностью перенесён в отдельный проект **[Wakizashi (`脇差`)](https://github.com/zondaxxx/Wakizashi)** — эстетичную GUI-оболочку для Flowseal Zapret (`winws2` / `winws`). В MuseDPI фокус сосредоточен на **iOS и Android** (старые alpha-сборки сохранены в истории релизов).

---

## Быстрая загрузка

| Платформа | Актуальный релиз | Что внутри | Скачать |
|---|---|---|---|
| **Android `5.0+`** | `android-v0.5.2` | Подписанные APK (`universal` для большинства устройств и отдельные ABI) + `SHA-256`. Обновление поверх старой MuseDPI / PalkaDPI без потери данных | [**Скачать `MuseDPI-0.5.2-universal-release.apk`**](https://github.com/zondaxxx/MuseDPI/releases/download/android-v0.5.2/MuseDPI-0.5.2-universal-release.apk) · [`Все APK и SHA256`](https://github.com/zondaxxx/MuseDPI/releases/tag/android-v0.5.2) |
| **iOS `14+`** | `v0.4.9` | Неподписанная IPA с приложением, `ByeByeDPITun.appex` и `PalkaWidget.appex` + `SHA-256`. Требуется собственная подпись с Network Extension и App Groups | [**Скачать `MuseDPI-0.4.9-unsigned.ipa`**](https://github.com/zondaxxx/MuseDPI/releases/download/v0.4.9/MuseDPI-0.4.9-unsigned.ipa) · [`Страница релиза`](https://github.com/zondaxxx/MuseDPI/releases/tag/v0.4.9) |
| **Windows `10/11`** | Отдельный проект | Полноценный клиент с `winws2` / `winws`, Sakura-установщиком и автофиксом | [**Перейти в `zondaxxx/Wakizashi`**](https://github.com/zondaxxx/Wakizashi) |

### Установка на Android
1. Скачайте [`MuseDPI-0.5.2-universal-release.apk`](https://github.com/zondaxxx/MuseDPI/releases/download/android-v0.5.2/MuseDPI-0.5.2-universal-release.apk) (или сборку под нужную архитектуру со страницы релиза).
2. Установите APK, откройте приложение и нажмите **«Подключить»** — система запросит разрешение на создание локального VPN.
3. Если нужные сервисы не открываются — откройте **«Автоматическая настройка» → «Подобрать и подключить»**.

### Установка на iOS
1. Скачайте [`MuseDPI-0.4.9-unsigned.ipa`](https://github.com/zondaxxx/MuseDPI/releases/download/v0.4.9/MuseDPI-0.4.9-unsigned.ipa).
2. Подпишите расширения `PalkaWidget.appex` и `ByeByeDPITun.appex`, затем основное приложение (нужны три App ID и provisioning profiles с общим App Group; entitlement `packet-tunnel-provider` требуется только туннелю).
3. Установите подписанную IPA на физический iPhone, выберите сервисы и запустите **«Автонастройка»**.

<details>
<summary>Подробнее о подписи iOS и сборке Android из исходников</summary>

- **iOS:** одного обычного сертификата разработчика без App Group и Network Extension недостаточно. Подробное руководство: [PALKA-README.md](./PALKA-README.md).
- **Android:** сборка из исходников, режимы работы и описание архитектуры — в [android/PALKA-README.md](./android/PALKA-README.md).
- **Бренд и совместимость обновлений:** идентификаторы `applicationId`, Bundle ID, App Group и ключи настроек сохранены; визуальная система описана в [docs/MUSEDPI-BRAND.md](./docs/MUSEDPI-BRAND.md).

</details>

---

## Скриншоты интерфейса

Обе платформы используют единую морскую палитру (`#06131c` · `#122430` · `#4dc4c2` · `#dff5f1`), одинаковый порядок экранов и общий подписанный каталог.

### Android · главный экран и диагностика
<table>
  <tr>
    <td width="50%" align="center">
      <b>Главный экран и HTTP-отклик</b><br /><br />
      <img src="./RepoAssets/screens/muse-android-home.png" width="280" alt="MuseDPI Android: главный экран с HTTP-откликом Discord и YouTube" />
    </td>
    <td width="50%" align="center">
      <b>Диагностика DNS / TLS / HTTP / 256 КБ</b><br /><br />
      <img src="./RepoAssets/screens/muse-android-diagnostics.png" width="280" alt="MuseDPI Android: реальные результаты DNS, TLS, HTTP и загрузки 256 КБ" />
    </td>
  </tr>
</table>

### iPhone · настройки, сервисы и сети
<table>
  <tr>
    <td width="33.3%" align="center">
      <b>Быстрые настройки и стратегии</b><br /><br />
      <img src="./RepoAssets/screens/muse-ios-settings.png" width="240" alt="MuseDPI iPhone: быстрые настройки и стратегии" />
    </td>
    <td width="33.3%" align="center">
      <b>Выбор защищаемых сервисов</b><br /><br />
      <img src="./RepoAssets/screens/muse-ios-services.png" width="240" alt="MuseDPI iPhone: выбор защищаемых сервисов" />
    </td>
    <td width="33.3%" align="center">
      <b>Wi-Fi, LTE, On Demand и откат</b><br /><br />
      <img src="./RepoAssets/screens/muse-ios-networks.png" width="240" alt="MuseDPI iPhone: Wi-Fi, мобильная сеть, On Demand и восстановление" />
    </td>
  </tr>
</table>

<details>
<summary>Примечание о среде съёмки скриншотов</summary>

Снимки сделаны в Android Emulator и iPhone 17 Pro Max Simulator. На Android показаны реальные HTTP-измерения (оба сервиса ответили, полная диагностика выполнила по три запроса и загрузила 256 КБ через подключение Mac), но тесты в эмуляторе не подтверждают работу в LTE-сети оператора. В iPhone Simulator проверка упёрлась в DNS, поэтому показаны экраны настроек без выдуманных задержек.

</details>

---

## Возможности

- **Подключение в одно касание:** компактная карточка состояния, счётчики трафика туннеля и медианный HTTP round trip выбранных сервисов прямо на главном экране.
- **Сервисы из коробки и свои домены:** Discord, YouTube, Instagram, TikTok, X / Twitter, Telegram и произвольные пользовательские домены.
- **Честная диагностика 256 КБ:** проверяет не только DNS, TLS и HTTP-заголовок, но и скачивание реального 256 КБ-объекта — ловит сценарий ТСПУ «рукопожатие проходит, поток зависает».
- **Умное восстановление и сети:** отдельные профили стратегий для Wi-Fi и мобильной сети, предложение ранее рабочей стратегии после двух неудачных проверок.
- **Блокировка QUIC (UDP 443):** переводит HTTP/3-клиенты (например, мобильный YouTube) на TCP-стратегию без ожидания таймаута QUIC.
- **Приватность и локальность:** без аккаунтов, телеметрии и облачных прокси; приватный JSON-отчёт для поддержки не содержит IP-адресов и содержимого трафика; русский и английский язык.

| Возможность | iOS | Android |
|---|---|---|
| **Автоподбор** | Предпроверка без туннеля + подтверждение топ-3 через VPN | Проверка каждой стратегии в процессе через локальное ядро без перезапуска туннеля |
| **Стратегии** | `split` / `disorder` / `OOB` / `TLS-record` + UDP-приманки | Всё то же **плюс TCP-фейки** (`-f`, TTL) и расширенный подбор из **60 стратегий ByeByeDPI** |
| **Выбор приложений** | — (ограничение iOS) | Раздельное туннелирование: все / кроме выбранных / только выбранные |
| **Режим работы** | Системный VPN | Системный VPN или локальный SOCKS5-прокси |
| **Автозапуск** | VPN On Demand (Wi-Fi / сотовая сеть) | При включении, при открытии, «Постоянная VPN» Android |
| **Быстрый доступ** | Виджет, Siri / Shortcuts | Плитка в шторке быстрых настроек, ярлыки |
| **Экспертный режим** | DNS, прокси, списки, тестер | Классический экран ByeByeDPI: командная строка, UI-редактор, тестер |

---

## Онлайн-каталог стратегий

Приложения загружают [`strategy-catalog.json`](./strategy-catalog.json) и отделённую подпись [`strategy-catalog.json.sig`](./strategy-catalog.json.sig) по HTTPS — стратегии обновляются без перевыпуска приложений.

- **Поколение 8 · 24 активные стратегии:** сохранены все 17 прежних стратегий и добавлены 7 новых — 5 профилей TCP/TLS с раздельными протокольными группами (`multidisorder-mid`, `sni-bounds`, `record-disorder`, `oob-record`, `tlsminor-mid`) и 2 профиля с новыми UDP-приманками из **Flowseal 2.0.0** (`QUIC Google v2` и `QUIC Rutube`).
- **Криптографическая проверка:** встроенный публичный ключ `Ed25519` проверяет точные байты JSON до декодирования, версию схемы (`2`), совместимость с версией приложения/ядра, отозванные ID и допустимость аргументов ByeDPI.
- **Офлайн-откат:** 3 последних проверенных поколения кэшируются локально — в настройках можно откатиться на предыдущее поколение.

Подробнее: [описание каталога](./docs/STRATEGY-CATALOG.md) · [совместимость с Flowseal 2.0.0](./docs/FLOWSEAL-COMPATIBILITY.md).

---

## Сборка и структура

<details>
<summary>Сборка iOS (`SwByeDPI.xcodeproj` / `build_unsigned_ipa.sh`) и Android (`Gradle`)</summary>

**iOS** (Xcode 16.x на macOS, для CI используется `macos-15` и закреплённый `Tun2SocksKit 5.16.0`):

```bash
git clone https://github.com/zondaxxx/MuseDPI.git
cd MuseDPI
open SwByeDPI.xcodeproj
```

Укажите Team, Bundle ID и общий App Group для приложения, виджета и Packet Tunnel extension. Сборка неподписанной IPA:

```bash
PALKA_BUNDLE_ID=your.unique.palkadpi \
PALKA_APP_GROUP=group.your.unique.palkadpi \
./scripts/build_unsigned_ipa.sh
# Результат: packages/MuseDPI-unsigned.ipa
```

**Android** (JDK 17, Android SDK с `ndk;27.x` и `cmake;3.22.1`):

```bash
cd android
./gradlew assembleRelease
# Результат: android/app/build/outputs/apk/release/
```

</details>

<details>
<summary>Структура репозитория</summary>

```text
Example/Sources/ByeByeDPI/            iOS-приложение и SwiftUI
Example/Sources/ByeByeDPITun/         Packet Tunnel extension
Example/Sources/PalkaWidget/          WidgetKit extension
android/app/src/main/java/.../palka/  Android: модель, пробы, автоподбор, каталог
android/app/src/main/java/.../palka/ui/ Android: Compose-интерфейс (порт SwiftUI 1:1)
Sources/ByeDPIC/                      встроенное C-ядро byedpi + patches/byedpi/
Sources/ByeDPIKit/                    Swift-обёртка над ядром
Sources/SwByeDPI/                     модели, списки доменов и диагностика
strategy-catalog.json                 подписанный онлайн-каталог (поколение 8)
strategy-catalog.json.sig             отделённая подпись Ed25519
scripts/                              сборка IPA, подпись и валидация каталога
docs/                                 совместимость Flowseal, брендбук, политика данных
```

</details>

---

## Безопасность и лицензии

### Ограничения
- Эффективность каждой стратегии зависит от провайдера, мобильного оператора и текущей конфигурации ТСПУ.
- iOS не предоставляет `WinDivert`/`NFQUEUE` и произвольную raw TCP-инъекцию (`winws2`, Lua-скрипты, `hostfakesplit`, `seqovl` в мобильном ядре ByeDPI не эмулируются).
- Тестировать туннель необходимо на физическом устройстве.
- Используйте приложение только в соответствии с применимым законодательством.

### Происхождение и лицензии
- **MuseDPI** основан на [mIwr/SwByeDPI](https://github.com/mIwr/SwByeDPI) и ядре [hufrea/byedpi](https://github.com/hufrea/byedpi) ([MIT](./Sources/ByeDPIC/byedpi/LICENSE)); распространяется под лицензией **[AGPL-3.0](./LICENSE)**.
- **Android-клиент** в [`android/`](./android/) — форк [romanvht/ByeDPIAndroid](https://github.com/romanvht/ByeDPIAndroid) под лицензией **[GPL-3.0](./android/LICENSE)**.
- **UDP-приманки каталога** адаптированы из [Flowseal/zapret-discord-youtube](https://github.com/Flowseal/zapret-discord-youtube) (проверено на релизе **2.0.0**, [MIT](./THIRD_PARTY_LICENSES/Flowseal-zapret.txt)) и документации [bol-van/zapret](https://github.com/bol-van/zapret).
- Полный список зависимостей и атрибуций: [ACKNOWLEDGEMENTS.md](./ACKNOWLEDGEMENTS.md) · Политика обработки данных: [docs/PRIVACY.md](./docs/PRIVACY.md).
