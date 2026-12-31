<div align="center">

# 📡 OpenWrt 25.12.7 для TP-Link Archer MR200 v4

**🇬🇧 [English](README.md) · 🇷🇺 [Русский](README.ru.md)**

Автоматические, универсальные сборки **OpenWrt 25.12.7 (Linux 6.12 LTS)** для роутера **TP-Link Archer MR200 v4** (`ramips/mt76x8`) с рабочим встроенным **4G LTE-модемом Qualcomm MDM9607 (`05c6:9025`)**, трёхуровневым сторожевым таймером и оптимизацией VoIP поверх LTE.

[![Build OpenWrt](https://github.com/HSMM/openwrt-mr200v4/actions/workflows/build.yml/badge.svg)](https://github.com/HSMM/openwrt-mr200v4/actions/workflows/build.yml)
[![GitHub Release](https://img.shields.io/github/v/release/HSMM/openwrt-mr200v4?style=flat-square&color=blue)](https://github.com/HSMM/openwrt-mr200v4/releases/latest)
![OpenWrt 25.12.7](https://img.shields.io/badge/OpenWrt-25.12.7-00B5E2?style=flat-square&logo=openwrt&logoColor=white)
![Linux 6.12 LTS](https://img.shields.io/badge/Kernel-Linux%206.12%20LTS-FCC624?style=flat-square&logo=linux&logoColor=black)
![Target ramips/mt76x8](https://img.shields.io/badge/Target-ramips%2Fmt76x8-6e5494?style=flat-square)
![LTE QMI](https://img.shields.io/badge/LTE%20QMI-05c6%3A9025%20%E2%9C%93-2ea44f?style=flat-square)

</div>

---

## 📋 Аппаратная платформа и статус поддержки

Обе редакции не привязаны к оператору связи и поставляются со стандартными настройками OpenWrt: подсеть LAN `192.168.1.1/24`, включённый DHCP-сервер, порты `LAN1–LAN3` в локальной сети, `LAN4/WAN` для проводного WAN и пустой пароль `root` при первом запуске.

| Компонент | Характеристики | Статус в OpenWrt 25.12.7 |
|---|---|---|
| **SoC** | MediaTek MT7628AN (MIPS 24KEc, 580 МГц) | ✅ Работает + аппаратный WDT (`mt7621_wdt`) |
| **ОЗУ** | 64 МиБ DDR2 | ✅ Работает + `16 МиБ` сжатого `zram-swap` (`lzo-rle`) |
| **Флеш-память** | 8 МиБ SPI NOR (Winbond W25Q64BV) | ✅ Работает (`firmware` 7 872 КиБ, заводские разделы защищены) |
| **4G LTE-модем** | Qualcomm MDM9607 (`05c6:9025`, внутренний USB 2.0) | ✅ QMI (`wwan0`), AT/SMS (`/dev/ttyUSB0`), ADB-перезагрузка |
| **Wi-Fi 2,4 ГГц** | Встроенный MT7628AN (`kmod-mt7603`) | ✅ В редакции `standard` (отключён в `cli`) |
| **Wi-Fi 5 ГГц** | MediaTek MT7610EN по PCIe (`kmod-mt76x0e`) | ✅ В редакции `standard` (отключён в `cli`) |
| **Ethernet** | 4 × 100 Мбит/с (`LAN1–LAN3` → `eth0.1`, `LAN4/WAN` → `eth0.2`) | ✅ Работает |
| **Индикаторы** | Power, WLAN, LAN, WAN (`wwan0`), 3 × сигнал (`white:signal1..3`) | ✅ Работают |
| **Кнопки** | `WPS/RESET` (GPIO 38), `Wi-Fi` (GPIO 46) | ✅ Работают |

### 📡 Почему LTE-модем `05c6:9025` не работал в порте 2019 года и как это исправлено

В раннем порте MR200 v4 на OpenWrt штатный `uqmi` не поднимал передачу данных на внутреннем модеме Qualcomm MDM9607 (`05c6:9025`) по четырём причинам:

1. **Запись 3GPP-профиля APN.** MDM9607 требует предварительного перевода радиомодуля в режим `low_power`, чтобы изменения APN и типа PDP сохранились в постоянном профиле модема.
2. **Формат кадра `raw-ip` и статическая адресация.** Модем отдаёт сетевые параметры через QMI (`--get-current-settings`) в режиме `raw-ip`, а не через классический DHCP поверх `wwan0`.
3. **Гонки доступа к `/dev/cdc-wdm0`.** Параллельные вызовы `uqmi` (демон переподключения, сторожевой таймер, диагностика) легко вешают управляющий канал QMI.
4. **Нет линии GPIO для сброса питания модема.** У MT7628AN на плате MR200 v4 нет контакта, управляющего линией VBUS внутреннего модема, поэтому программный сброс USB-порта сам по себе не перезагружает зависший MDM9607.

**Как эти проблемы решены в сборке:**

- Интегрирован пакет **`uqmi` (`2022.11.29-r12`)** из [`mrhaav/openwrt-packages`](https://github.com/mrhaav/openwrt-packages): корректная настройка 3GPP-профиля через `low_power`, работа в `raw-ip` со статическими параметрами QMI, фоновый демон переподключения `uqmi_d` (проверка каждые 30 с) и поддержка UCI-опции `modes` (например, `modes='lte'` для фиксации на 4G без отката в 3G/2G).
- Внедрена общая блокировка **`/var/lock/qmi.lock`** (`/lib/functions/qmi-lock.sh`), сериализующая все обращения к `/dev/cdc-wdm0` между `uqmi_d.sh`, `lte-watchdog.sh` и `lte-status`.
- Для полной холодной перезагрузки независимого SoC модема MDM9607 используется облегчённый **`adb reboot`** (собранный с `libmbedtls`, без OpenSSL), дополненный `usbreset 05c6:9025` и резервным переподключением хост-контроллера `101c0000.ehci`.

---

## 📦 Две универсальные редакции прошивки

Обе редакции включают полный стек самовосстановления LTE и оптимизации VoIP поверх LTE:

| Параметр | `standard` (универсальный роутер) | `cli` (лёгкий шлюз без веб-интерфейса) |
|---|---|---|
| **Образ TFTP** | `openwrt-25.12.7-mr200v4-standard-tftp-recovery.bin` | `openwrt-25.12.7-mr200v4-cli-tftp-recovery.bin` |
| **Образ sysupgrade** | `openwrt-25.12.7-mr200v4-standard-sysupgrade.bin` | `openwrt-25.12.7-mr200v4-cli-sysupgrade.bin` |
| **Веб-интерфейс LuCI** | ✅ Включён (`uhttpd` + `luci`, без OpenSSL) | ❌ Удалён (управление по SSH) |
| **Wi-Fi 2,4 ГГц и 5 ГГц** | ✅ Включён (`wpad-basic-mbedtls`) | ❌ Удалён (`mac80211` и драйверы вырезаны) |
| **IPv6 и PPPoE** | ✅ Включены | ❌ Удалены |
| **Стек LTE и VoIP** | ✅ Полный | ✅ Полный |
| **Сценарий применения** | Домашний или офисный LTE + Wi-Fi роутер | Круглосуточный LTE/VoIP-шлюз с максимумом ОЗУ и JFFS2 |

---

## 🛡️ Самовосстановление LTE и оптимизация VoIP поверх LTE

### Трёхуровневый сторожевой таймер LTE и «No SIM» (`/usr/bin/lte-watchdog.sh`)

Запускается через `cron` каждые 2 минуты (`*/2 * * * *`). На ненастроенном роутере завершается без действий и активируется автоматически после задания `network.wwan.apn` (пропускает первые 180 с после загрузки). Проверяет наличие IPv4 на `wwan0` и доступность по ICMP узлов из `network.wwan.watchdog_targets` (по умолчанию: шлюз `wwan0`, `1.1.1.1` и `8.8.8.8`).

```mermaid
flowchart TD
    A["cron каждые 2 мин (после 180 с старта)"] --> B{"Задан network.wwan.apn?"}
    B -- "Нет" --> Z["Тихий выход"]
    B -- "Да" --> C{"IPv4 на wwan0 и ping OK?"}
    C -- "Да" --> D["Сброс счётчика сбоев = 0"]
    C -- "Нет" --> E["Увеличить счётчик сбоев"]
    E --> F{"Номер сбоя?"}
    F -- "Сбой 1" --> G{"Проверка SIM через /var/lock/qmi.lock"}
    G -- "SIM OK" --> H["Уровень 1: ifup wwan"]
    G -- "No SIM / ошибка" --> I["Уровень 2: питание UIM slot 1 + QMI reset"]
    F -- "Сбой 2" --> I
    F -- "Сбой 3+" --> J{"Прошла пауза 6 мин?"}
    J -- "Нет" --> H
    J -- "Да" --> K["Уровень 3: adb reboot + usbreset 05c6:9025"]
    K --> L{"/dev/cdc-wdm0 вернулся за 45 с?"}
    L -- "Нет" --> M["unbind / bind 101c0000.ehci"]
    L -- "Да" --> N["Пауза 20 с и ifup wwan"]
    M --> N
```

### ⚡ VoIP поверх LTE и борьба с bufferbloat

- **Без сломанного SIP ALG.** Модули `nf_conntrack_sip`, `nf_nat_sip` и `kmod-nf-nathelper-extra` исключены на этапе сборки ядра и пакетов. Параметры `flow_offloading` и `flow_offloading_hw` отключены (`0`), чтобы стабильно работали QoS и очистка `conntrack`.
- **Таймауты UDP `conntrack`.** В `/etc/sysctl.d/99-voip-lte.conf` заданы `nf_conntrack_udp_timeout=90` и `nf_conntrack_udp_timeout_stream=180` — выше типичного 60-секундного интервала SIP qualify/keepalive.
- **Автоочистка UDP `conntrack` (`/etc/hotplug.d/iface/30-voip-conntrack-flush`).** Автоматически выполняет `conntrack -D -p udp` при падении (`ifdown`), подъёме (`ifup`) или смене операторского IP на `wwan0`. Устраняет «зависание» SIP-транков и IP-телефонов в LAN после переподключения LTE.
- **Очередь `CAKE diffserv4` + маркировка DSCP.** При подъёме `wwan0` скрипт `/etc/hotplug.d/iface/35-voip-cake-qdisc` включает `cake diffserv4 nat ack-filter`, а правило `/etc/nftables.d/20-voip-dscp.nft` маркирует исходящую SIP-сигнализацию (`UDP 5060–5061`) классом `CS3` и сохраняет метки `DSCP EF` у RTP-трафика из LAN для приоритетной очереди Voice.
- **Опциональный `rrc_keepalive` (`/etc/init.d/lte-keepalive`).** По умолчанию выключен; включается через `uci set network.wwan.rrc_keepalive='1'` и раз в 15 секунд (минимум 5 с) отправляет 8-байтный ping через `wwan0`, удерживая радиомодуль в `RRC_CONNECTED` и избавляя от ~500 мс задержки пробуждения из `RRC_IDLE`.

### 🔧 Память, надёжность, диагностика и AT/SMS

- **`16 МиБ lzo-rle zram-swap`.** Включается при первом запуске (`/etc/uci-defaults/99-mr200v4-defaults`) с `vm.swappiness=20`, защищая 64 МиБ ОЗУ от OOM.
- **Аппаратный сторожевой таймер.** В ядре включён `mt7621_wdt` (`/dev/watchdog`), а в `sysctl` заданы `kernel.panic=3` и `kernel.panic_on_oops=1` для автоперезагрузки при критических сбоях.
- **JSON-диагностика `/usr/bin/lte-status`.** Выводит в JSON статус блокировки QMI, IP на `wwan0`, тип сети, регистрацию, PLMN, оператора, роуминг, `cell_id`, `tracking_area`, `RSSI`/`RSRP`/`RSRQ`/`SINR`, состояние SIM, uptime, свободную ОЗУ и счётчики `lte-watchdog`.
- **AT-порт `/dev/ttyUSB0` и `sms-tool`.** Патч ядра Linux 6.12 для `drivers/usb/serial/option.c` (`999-usb-serial-option-mr200v4-05c6-9025.patch`) открывает интерфейс `0` как `/dev/ttyUSB0` и резервирует интерфейсы `1–3` (ADB/диагностика), `4` (QMI WWAN) и `5` (mass storage).
- **Индикаторы сигнала (`/usr/bin/uqmi_led.sh`).** Управляет тремя белыми светодиодами `/sys/class/leds/white:signal1..3` по RSSI (`<= -90 дБм` — 1 деление, `<= -70 дБм` — 2 деления, лучше `-70 дБм` — 3 деления).

---

## 🚀 Установка со стоковой прошивки (U-Boot TFTP Recovery)

```mermaid
flowchart LR
    A["ПК в LAN1–LAN3 (192.168.0.225/24)"] --> B["TFTP: tp_recovery.bin"]
    B --> C["Удержать WPS/RESET ~8–10 с"]
    C --> D["Прошивка U-Boot (без 128 КиБ)"]
    D --> E["OpenWrt 192.168.1.1"]
```

1. Скачайте образ `-tftp-recovery.bin` нужной редакции (`standard` или `cli`) со страницы [GitHub Releases](../../releases) и проверьте `sha256sums`.
2. Переименуйте скачанный файл в **`tp_recovery.bin`** и поместите его в корневую папку TFTP-сервера (например, `tftpd64` на Windows или `dnsmasq`/`tftpd-hpa` на Linux, UDP-порт 69; разрешите входящий UDP 69 в брандмауэре).
3. Подключите ПК сетевым кабелем к порту **`LAN1`, `LAN2` или `LAN3`** роутера (не используйте `LAN4/WAN`).
4. Задайте сетевому адаптеру ПК статический IP **`192.168.0.225`** с маской **`255.255.255.0`** (`/24`).
5. Выключите питание роутера, зажмите кнопку **`WPS/RESET`**, подайте питание и удерживайте **`WPS/RESET`** около **8–10 секунд**, пока TFTP-сервер не начнёт передачу `tp_recovery.bin`.
6. Дождитесь записи и перезагрузки (~2 минуты), верните на ПК получение IP по DHCP и подключитесь:
   - Веб-интерфейс (только в `standard`): **`http://192.168.1.1`**
   - SSH (в обеих редакциях): **`ssh root@192.168.1.1`** (при первом входе пароль пустой — сразу задайте его командой `passwd`).

> [!IMPORTANT]
> **Безопасность загрузчика U-Boot:** при TFTP-восстановлении MR200 v4 выполняет `tftp 0x80060000 tp_recovery.bin; erase tplink 0x20000 0x7a0000; cp.b 0x80080000 0x20000 0x7a0000; reset`. Первые `128 КиБ` (`0x20000`) пропускаются, поэтому `u-boot` (`0x000000–0x01ffff`) и заводские разделы `config`/`romfile`/`radio` (`0x7d0000–0x7fffff`) не затрагиваются.

### Обновление установленной OpenWrt (`sysupgrade`)

После перехода на OpenWrt последующие обновления выполняются образом **`-sysupgrade.bin`**:

```sh
# Скопируйте образ на роутер с ПК:
scp openwrt-25.12.7-mr200v4-standard-sysupgrade.bin root@192.168.1.1:/tmp/

# Запустите обновление на роутере (с сохранением настроек):
sysupgrade /tmp/openwrt-25.12.7-mr200v4-standard-sysupgrade.bin
```

> [!TIP]
> При смене редакции (`standard` ↔ `cli`) или для сброса конфигурации используйте ключ `-n`: `sysupgrade -n /tmp/<образ>-sysupgrade.bin`. В редакции `standard` образ `-sysupgrade.bin` также можно загрузить через LuCI: **System → Backup / Flash Firmware**.

---

## ⚙️ Настройка 4G LTE через UCI (для любого оператора)

Подставьте точку доступа (APN) вашего оператора:

```sh
uci set network.wwan='interface'
uci set network.wwan.proto='qmi'
uci set network.wwan.device='/dev/cdc-wdm0'
uci set network.wwan.apn='your.carrier.apn'
uci set network.wwan.pdptype='ipv4'       # варианты: ipv4, ipv6, ipv4v6
uci set network.wwan.auth='none'          # варианты: none, pap, chap, both
# uci set network.wwan.username='user'    # если требуется оператором
# uci set network.wwan.password='pass'    # если требуется оператором
# uci set network.wwan.pincode='1234'     # если на SIM включён PIN-код
uci set network.wwan.modes='lte'          # опционально: фиксация только на 4G LTE
uci set network.wwan.delay='15'
uci set network.wwan.abort_search='0'

# Опционально: VoIP RRC-keepalive и цели сторожевого таймера
uci set network.wwan.rrc_keepalive='1'          # 1 — включить 15-секундный keepalive
uci set network.wwan.keepalive_target='1.1.1.1'
uci set network.wwan.keepalive_interval='15'    # интервал в секундах (минимум 5)
uci set network.wwan.watchdog_targets='1.1.1.1 8.8.8.8'

# Добавьте wwan в межсетевую зону WAN
uci add_list firewall.@zone[1].network='wwan'

uci commit network && uci commit firewall
/etc/init.d/network reload
/etc/init.d/lte-keepalive restart
```

### Диагностика, AT/SMS и ручная перезагрузка модема

```sh
# JSON-отчёт по модему, SIM, сигналу (RSRP/RSRQ/SINR/RSSI), CellID, PLMN и watchdog:
lte-status

# AT-команды и входящие SMS через /dev/ttyUSB0:
sms_tool -d /dev/ttyUSB0 at "AT+CSQ"
sms_tool -d /dev/ttyUSB0 recv

# Логи сторожевого таймера, сброса conntrack и очереди CAKE:
logread -e lte-watchdog
logread -e voip-
tc -s qdisc show dev wwan0

# Ручная холодная перезагрузка встроенного LTE-модема MDM9607:
adb reboot && sleep 5 && usbreset 05c6:9025
```

---

## 🔄 Возврат на заводскую прошивку TP-Link (TFTP)

1. Скачайте официальную прошивку для **Archer MR200(EU) V4** с сайта TP-Link и распакуйте архив.
2. Удалите 512-байтный заголовок и соберите образ `tp_recovery.bin` ровно на `8 192 000` байт:

```sh
dd if='LTE_GATEWAY_1.19.0_0.9.1_up_boot(210201)_all_2021-02-01_19.17.11.bin' \
   of=tp_recovery.bin bs=512 skip=1 count=16000
```

3. Прошейте `tp_recovery.bin` через U-Boot TFTP Recovery с теми же параметрами (`192.168.0.225/24`, порт `LAN1–LAN3`, удержание `WPS/RESET` ~8–10 с при подаче питания).

> [!WARNING]
> Перед прошивкой убедитесь, что итоговый файл `tp_recovery.bin` имеет размер ровно **8 192 000 байт** и взят из официального архива именно для **Archer MR200 v4 (EU)**.

---

## 📸 Фотогалерея платы

Реальные фотографии аппаратной ревизии **TP-Link Archer MR200(EU) Ver 4.0** (материалы [Lochnair/openwrt-mr200v4](https://github.com/Lochnair/openwrt-mr200v4)):

| Общий вид платы | Встроенный LTE-модем Qualcomm MDM9607 |
| :---: | :---: |
| ![Общий вид платы](Overview.JPG) | ![LTE-модем Qualcomm MDM9607](LTE%20modem.JPG) |
| *MT7628AN (в центре), плата MDM9607 (справа), MT7610EN 5 ГГц (слева вверху)* | *Распаянный модуль MDM9607 (`05c6:9025`), радиатор, разъёмы U.FL и слот SIM* |

| Модуль Wi-Fi 5 ГГц (MT7610EN) | Контакты UART (`115200 8N1`, 3,3 В) |
| :---: | :---: |
| ![Wi-Fi 5 ГГц MediaTek MT7610EN](WLAN_5G.JPG) | ![Распиновка UART](Serial.JPG) |
| *Чип MediaTek MT7610EN (PCIe, 5 ГГц) и ряд белых светодиодов индикации* | *MT7628AN, флеш-память Winbond W25Q64BV и площадки `TX / RX / GND / VCC`* |

---

## 🗺️ Аппаратная справка (GPIO и разделы MTD)

- **GPIO (active-low):** `4` — индикатор WLAN, `5` — индикатор LAN, `38` — кнопка `WPS/RESET`, `39` — индикатор Power, `40` — индикатор WAN (`wwan0`), `41–43` — индикаторы уровня сигнала `white:signal1..3`, `46` — кнопка `Wi-Fi` (`rfkill`). Линия управления питанием VBUS модема на GPIO отсутствует.
- **Разделы SPI NOR (8 МиБ, `W25Q64BV`):**

| Раздел | Диапазон адресов | Размер | Назначение |
|---|---|---|---|
| `u-boot` | `0x000000–0x020000` | 128 КиБ | Загрузчик U-Boot (только чтение) |
| `firmware` | `0x020000–0x7d0000` | 7 872 КиБ | Ядро (`kernel`) + файловая система (`rootfs` / `rootfs_data`) |
| `config` | `0x7d0000–0x7e0000` | 64 КиБ | Заводская конфигурация TP-Link (только чтение) |
| `romfile` | `0x7e0000–0x7f0000` | 64 КиБ | Заводской MAC-адрес (`@0xf100`, только чтение) |
| `radio` | `0x7f0000–0x800000` | 64 КиБ | Калибровки Wi-Fi 2,4/5 ГГц (`@0x0` и `@0x8000`, только чтение) |
