<div align="center">

# 📡 OpenWrt 25.12.7 for TP-Link Archer MR200 v4

**🇬🇧 [English](README.md) · 🇷🇺 [Русский](README.ru.md)**

Automated, carrier-agnostic **OpenWrt 25.12.7 (Linux 6.12 LTS)** firmware builds for **TP-Link Archer MR200 v4** (`ramips/mt76x8`) with a working internal **Qualcomm MDM9607 4G LTE modem (`05c6:9025`)**, 3-tier self-healing watchdog, and VoIP-over-LTE anti-bufferbloat tuning.

[![Build OpenWrt](https://github.com/HSMM/openwrt-mr200v4/actions/workflows/build.yml/badge.svg)](https://github.com/HSMM/openwrt-mr200v4/actions/workflows/build.yml)
[![GitHub Release](https://img.shields.io/github/v/release/HSMM/openwrt-mr200v4?style=flat-square&color=blue)](https://github.com/HSMM/openwrt-mr200v4/releases/latest)
![OpenWrt 25.12.7](https://img.shields.io/badge/OpenWrt-25.12.7-00B5E2?style=flat-square&logo=openwrt&logoColor=white)
![Linux 6.12 LTS](https://img.shields.io/badge/Kernel-Linux%206.12%20LTS-FCC624?style=flat-square&logo=linux&logoColor=black)
![Target ramips/mt76x8](https://img.shields.io/badge/Target-ramips%2Fmt76x8-6e5494?style=flat-square)
![LTE QMI](https://img.shields.io/badge/LTE%20QMI-05c6%3A9025%20%E2%9C%93-2ea44f?style=flat-square)

</div>

---

## 📋 Hardware Overview & Support Status

Both firmware editions ship with clean, standard OpenWrt defaults (`192.168.1.1/24`, DHCP server ON, `LAN1–LAN3` bridged as LAN, `LAN4/WAN` wired WAN, empty `root` password on first boot).

| Component | Hardware Specification | Status on OpenWrt 25.12.7 |
|---|---|---|
| **SoC** | MediaTek MT7628AN (MIPS 24KEc, 580 MHz) | ✅ Supported + hardware WDT (`mt7621_wdt`) |
| **RAM** | 64 MiB DDR2 | ✅ Supported + `16 MiB` `lzo-rle` `zram-swap` |
| **Flash** | 8 MiB SPI NOR (Winbond W25Q64BV) | ✅ Supported (`firmware` 7,872 KiB, factory partitions read-only) |
| **4G LTE Modem** | Qualcomm MDM9607 (`05c6:9025`, internal USB 2.0) | ✅ QMI (`wwan0`), AT/SMS (`/dev/ttyUSB0`), ADB cold reboot |
| **Wi-Fi 2.4 GHz** | Integrated MT7628AN (`kmod-mt7603`) | ✅ `standard` edition (`cli`: stripped) |
| **Wi-Fi 5 GHz** | MediaTek MT7610EN over PCIe (`kmod-mt76x0e`) | ✅ `standard` edition (`cli`: stripped) |
| **Ethernet** | 4 × 100 Mbps (`LAN1–LAN3` → `eth0.1`, `LAN4/WAN` → `eth0.2`) | ✅ Supported |
| **LEDs** | Power, WLAN, LAN, WAN (`wwan0`), 3 × signal (`white:signal1..3`) | ✅ Supported |
| **Buttons** | `WPS/RESET` (GPIO 38), `Wi-Fi` (GPIO 46) | ✅ Supported |

### 📡 Why LTE `05c6:9025` Failed in the 2019 Port — and How It Is Fixed

In early MR200 v4 OpenWrt ports, stock `uqmi` could not bring up reliable mobile data on the internal Qualcomm MDM9607 (`05c6:9025`) for four reasons:

1. **Persistent 3GPP APN profile updates:** MDM9607 requires switching the radio into `low_power` mode so APN and PDP type changes persist cleanly in the modem profile.
2. **`raw-ip` framing & static QMI addressing:** the modem expects `raw-ip` mode and static IP configuration read from QMI (`--get-current-settings`), rather than DHCP over `wwan0`.
3. **Concurrent `/dev/cdc-wdm0` races:** simultaneous `uqmi` invocations from background daemons, watchdogs, or CLI tools can wedge the QMI control channel.
4. **No modem VBUS GPIO:** TP-Link did not wire any MT7628AN GPIO pin to cut power to the internal MDM9607 SoC, so a USB reset alone cannot reboot a frozen modem.

**How this build solves all four:**

- Integrates [`mrhaav/openwrt-packages`](https://github.com/mrhaav/openwrt-packages) **`uqmi` (`2022.11.29-r12`)**: handles `low_power` 3GPP profile updates, `raw-ip` static QMI IP assignment, 30-second reconnect daemon (`uqmi_d`), and adds a UCI `modes` option (e.g., `modes='lte'` to lock 4G LTE without 3G/2G fallback).
- Serializes all QMI access through a shared lock **`/var/lock/qmi.lock`** (`/lib/functions/qmi-lock.sh`) across `uqmi_d.sh`, `lte-watchdog.sh`, and `lte-status`.
- Performs a true cold reboot of the independent MDM9607 SoC via lightweight `libmbedtls`-linked **`adb reboot`**, paired with `usbreset 05c6:9025` and a `101c0000.ehci` unbind/bind fallback.

---

## 📦 Two Universal Editions

Both editions include the complete LTE self-healing and VoIP-over-LTE suite. Choose the one that fits your deployment:

| Feature | `standard` (Full Router) | `cli` (Headless Gateway) |
|---|---|---|
| **TFTP Recovery Image** | `openwrt-25.12.7-mr200v4-standard-tftp-recovery.bin` | `openwrt-25.12.7-mr200v4-cli-tftp-recovery.bin` |
| **Sysupgrade Image** | `openwrt-25.12.7-mr200v4-standard-sysupgrade.bin` | `openwrt-25.12.7-mr200v4-cli-sysupgrade.bin` |
| **LuCI Web UI** | ✅ Included (`uhttpd` + `luci`, no OpenSSL) | ❌ Stripped (SSH-only management) |
| **Dual-Band Wi-Fi** | ✅ 2.4 GHz + 5 GHz (`wpad-basic-mbedtls`) | ❌ Stripped (`mac80211` / Wi-Fi drivers removed) |
| **IPv6 & PPPoE** | ✅ Included | ❌ Stripped |
| **LTE & VoIP Suite** | ✅ Full suite | ✅ Full suite |
| **Best For** | Home / branch LTE + Wi-Fi router | 24/7 headless LTE / VoIP gateway with max RAM & JFFS2 headroom |

---

## 🛡️ Built-In LTE Self-Healing & VoIP-over-LTE Suite

### 3-Tier LTE & "No SIM" Self-Healing Watchdog (`/usr/bin/lte-watchdog.sh`)

Runs via `cron` every 2 minutes (`*/2 * * * *`) and activates automatically once `network.wwan.apn` is configured (exits quietly on unconfigured routers; skips the first 180s after boot). Probes `network.wwan.watchdog_targets` (default: `wwan0` gateway + `1.1.1.1 8.8.8.8`).

```mermaid
flowchart TD
    A["cron every 2 min (after 180s boot grace)"] --> B{"network.wwan.apn set?"}
    B -- "No" --> Z["Exit quietly"]
    B -- "Yes" --> C{"wwan0 IPv4 + ping OK?"}
    C -- "Yes" --> D["Reset fail counter = 0"]
    C -- "No" --> E["Increment fail counter"]
    E --> F{"Fail count?"}
    F -- "Fail 1" --> G{"Check SIM state via /var/lock/qmi.lock"}
    G -- "SIM OK" --> H["Tier 1: ifup wwan"]
    G -- "No SIM / error" --> I["Tier 2: UIM slot 1 power-cycle + QMI op-mode reset"]
    F -- "Fail 2" --> I
    F -- "Fail 3+" --> J{"6-min cooldown elapsed?"}
    J -- "No" --> H
    J -- "Yes" --> K["Tier 3: adb reboot + usbreset 05c6:9025"]
    K --> L{"/dev/cdc-wdm0 back within 45s?"}
    L -- "No" --> M["Unbind / bind 101c0000.ehci"]
    L -- "Yes" --> N["Wait 20s and ifup wwan"]
    M --> N
```

### ⚡ VoIP-over-LTE & Anti-Bufferbloat Tuning

- **Zero broken SIP ALG:** `nf_conntrack_sip`, `nf_nat_sip`, and `kmod-nf-nathelper-extra` are excluded from kernel and packages. `flow_offloading` and `flow_offloading_hw` stay disabled (`0`) so QoS and conntrack flushing work deterministically.
- **Tuned UDP conntrack timeouts:** `/etc/sysctl.d/99-voip-lte.conf` sets `nf_conntrack_udp_timeout=90` and `nf_conntrack_udp_timeout_stream=180` — safely above standard 60s SIP qualify/keepalive timers.
- **Auto UDP conntrack flush (`/etc/hotplug.d/iface/30-voip-conntrack-flush`):** runs `conntrack -D -p udp` automatically on `wwan` `ifdown`, `ifup`, or carrier IP rotation, eliminating post-reconnect SIP trunk blackholes for any LAN PBX or IP phone.
- **CAKE `diffserv4` + DSCP marking:** `/etc/hotplug.d/iface/35-voip-cake-qdisc` attaches `cake diffserv4 nat ack-filter` to `wwan0`, while `/etc/nftables.d/20-voip-dscp.nft` marks outbound SIP (`UDP 5060–5061`) as `CS3` and preserves LAN `DSCP EF` RTP markings into CAKE's Voice tin.
- **Optional RRC Keepalive (`/etc/init.d/lte-keepalive`):** off by default; enable via `uci set network.wwan.rrc_keepalive='1'` to send a tiny 8-byte ping over `wwan0` every 15s (configurable, min 5s), keeping the LTE radio in `RRC_CONNECTED` instead of suffering ~500 ms `RRC_IDLE` wakeup lag.

### 🔧 Stability, Diagnostics, AT/SMS & Signal LEDs

- **`16 MiB lzo-rle zram-swap`:** configured automatically on first boot (`/etc/uci-defaults/99-mr200v4-defaults`) with `vm.swappiness=20` to protect 64 MiB RAM.
- **Hardware silicon watchdog:** `mt7621_wdt` (`/dev/watchdog`) + `kernel.panic=3` + `kernel.panic_on_oops=1` for automatic recovery from kernel hangs or panics.
- **JSON diagnostics (`/usr/bin/lte-status`):** carrier-agnostic JSON report of QMI lock status, `wwan0` IP, radio type, registration, PLMN, operator, roaming, `cell_id`, `tracking_area`, `RSSI`/`RSRP`/`RSRQ`/`SINR`, SIM state, uptime, free RAM, and watchdog counters.
- **AT serial `/dev/ttyUSB0` + `sms-tool`:** Linux 6.12 `option.c` patch (`999-usb-serial-option-mr200v4-05c6-9025.patch`) exposes interface `0` as `/dev/ttyUSB0` while reserving interfaces `1–3` (ADB/diag), `4` (QMI WWAN), and `5` (mass storage).
- **Signal strength LEDs (`/usr/bin/uqmi_led.sh`):** drives `/sys/class/leds/white:signal1..3` from live RSSI (`<= -90 dBm`: 1 bar, `<= -70 dBm`: 2 bars, `> -70 dBm`: 3 bars).

---

## 🚀 Installation from Stock Firmware (U-Boot TFTP Recovery)

```mermaid
flowchart LR
    A["PC on LAN1–LAN3 (192.168.0.225/24)"] --> B["TFTP: tp_recovery.bin"]
    B --> C["Hold WPS/RESET ~8–10s"]
    C --> D["U-Boot flash (skip 128 KiB)"]
    D --> E["OpenWrt 192.168.1.1"]
```

1. Download the desired `-tftp-recovery.bin` (`standard` or `cli`) from [GitHub Releases](../../releases) and verify `sha256sums`.
2. Rename the downloaded file to **`tp_recovery.bin`** and place it in your TFTP server root directory (UDP port 69; allow UDP 69 through your OS firewall).
3. Connect an Ethernet cable from your PC to **`LAN1`, `LAN2`, or `LAN3`** (do not use `LAN4/WAN`).
4. Set your PC's Ethernet interface to static IP **`192.168.0.225`**, subnet mask **`255.255.255.0`** (`/24`).
5. Power off the router, press and hold **`WPS/RESET`**, power it on, and keep holding **`WPS/RESET`** for **~8–10 seconds** until your TFTP server begins transferring `tp_recovery.bin`.
6. Wait **~2 minutes** for flashing and reboot, switch your PC back to DHCP, and connect:
   - Web UI (`standard` only): **`http://192.168.1.1`**
   - SSH (both editions): **`ssh root@192.168.1.1`** (empty password on first boot — run `passwd` immediately).

> [!IMPORTANT]
> **U-Boot flash safety:** MR200 v4 U-Boot executes `tftp 0x80060000 tp_recovery.bin; erase tplink 0x20000 0x7a0000; cp.b 0x80080000 0x20000 0x7a0000; reset`. It skips the first `128 KiB` (`0x20000`) and never touches `u-boot` (`0x000000–0x01ffff`) or factory `config`/`romfile`/`radio` (`0x7d0000–0x7fffff`).

### Upgrading Existing OpenWrt (`sysupgrade`)

Once OpenWrt is installed, use the **`-sysupgrade.bin`** image for future updates:

```sh
# Copy image from PC to router:
scp openwrt-25.12.7-mr200v4-standard-sysupgrade.bin root@192.168.1.1:/tmp/

# Flash on the router (keeps configuration):
sysupgrade /tmp/openwrt-25.12.7-mr200v4-standard-sysupgrade.bin
```

> [!TIP]
> When switching between `standard` and `cli` editions (or performing a clean reset), pass `-n` to discard old config: `sysupgrade -n /tmp/<image>-sysupgrade.bin`. On `standard`, you can also flash `-sysupgrade.bin` in LuCI via **System → Backup / Flash Firmware**.

---

## ⚙️ Configuring 4G LTE (Carrier-Agnostic UCI)

Replace `your.carrier.apn` with your mobile operator's APN:

```sh
uci set network.wwan='interface'
uci set network.wwan.proto='qmi'
uci set network.wwan.device='/dev/cdc-wdm0'
uci set network.wwan.apn='your.carrier.apn'
uci set network.wwan.pdptype='ipv4'       # ipv4, ipv6, or ipv4v6
uci set network.wwan.auth='none'          # none, pap, chap, or both
# uci set network.wwan.username='user'    # uncomment if required by carrier
# uci set network.wwan.password='pass'    # uncomment if required by carrier
# uci set network.wwan.pincode='1234'     # uncomment if SIM PIN is enabled
uci set network.wwan.modes='lte'          # optional: lock to 4G LTE only
uci set network.wwan.delay='15'
uci set network.wwan.abort_search='0'

# Optional: VoIP RRC keepalive & custom watchdog probe targets
uci set network.wwan.rrc_keepalive='1'          # 1 = enable 15s RRC_CONNECTED keepalive
uci set network.wwan.keepalive_target='1.1.1.1'
uci set network.wwan.keepalive_interval='15'    # seconds (min 5)
uci set network.wwan.watchdog_targets='1.1.1.1 8.8.8.8'

# Assign wwan to WAN firewall zone
uci add_list firewall.@zone[1].network='wwan'

uci commit network && uci commit firewall
/etc/init.d/network reload
/etc/init.d/lte-keepalive restart
```

### Diagnostics, AT/SMS & Manual Modem Reset

```sh
# JSON modem, SIM, signal (RSRP/RSRQ/SINR/RSSI), CellID, PLMN & watchdog status:
lte-status

# AT commands & SMS over /dev/ttyUSB0:
sms_tool -d /dev/ttyUSB0 at "AT+CSQ"
sms_tool -d /dev/ttyUSB0 recv

# Inspect watchdog, conntrack flush, and CAKE qdisc logs:
logread -e lte-watchdog
logread -e voip-
tc -s qdisc show dev wwan0

# Manual cold reboot of the internal MDM9607 LTE modem:
adb reboot && sleep 5 && usbreset 05c6:9025
```

---

## 🔄 Reverting to Stock TP-Link Firmware

1. Download the official **`Archer MR200(EU)_V4`** firmware archive from TP-Link and extract the `.bin` file.
2. Strip the 512-byte wrapper into an exact 8,192,000-byte TFTP recovery image:

```sh
dd if='LTE_GATEWAY_1.19.0_0.9.1_up_boot(210201)_all_2021-02-01_19.17.11.bin' \
   of=tp_recovery.bin bs=512 skip=1 count=16000
```

3. Flash `tp_recovery.bin` using the same U-Boot TFTP Recovery procedure (`192.168.0.225/24`, `LAN1–LAN3`, hold `WPS/RESET` ~8–10s on power-on).

> [!WARNING]
> Always double-check that the resulting `tp_recovery.bin` is **8,192,000 bytes** and comes from an **Archer MR200 v4 (EU)** stock archive before flashing.

---

## 📸 Hardware Photo Gallery

Board photographs of **TP-Link Archer MR200(EU) Ver 4.0** (from [Lochnair/openwrt-mr200v4](https://github.com/Lochnair/openwrt-mr200v4)):

| Mainboard Overview | Internal Qualcomm MDM9607 LTE Module |
| :---: | :---: |
| ![Mainboard Overview](Overview.JPG) | ![Qualcomm MDM9607 LTE Modem](LTE%20modem.JPG) |
| *MT7628AN (center), MDM9607 LTE board (right), MT7610EN 5 GHz (top-left)* | *Soldered MDM9607 (`05c6:9025`) with heatsink, U.FL antennas & SIM slot* |

| 5 GHz Wi-Fi (MT7610EN) | Serial UART Header (`115200 8N1`, 3.3 V) |
| :---: | :---: |
| ![MediaTek MT7610EN 5 GHz Wi-Fi](WLAN_5G.JPG) | ![UART Serial Pinout](Serial.JPG) |
| *MediaTek MT7610EN PCIe 5 GHz radio & front-panel white LEDs* | *MT7628AN, Winbond W25Q64BV SPI flash & `TX / RX / GND / VCC` pads* |

---

## 🗺️ Hardware Reference (GPIO & MTD Layout)

- **GPIOs (active-low):** `4` = WLAN LED, `5` = LAN LED, `38` = `WPS/RESET` button, `39` = Power LED, `40` = WAN (`wwan0`) LED, `41–43` = Signal LEDs `white:signal1..3`, `46` = `Wi-Fi` (`rfkill`) button. No GPIO controls modem VBUS.
- **SPI NOR Flash Partitions (8 MiB, `W25Q64BV`):**

| Partition | Address Range | Size | Notes |
|---|---|---|---|
| `u-boot` | `0x000000–0x020000` | 128 KiB | Bootloader (read-only) |
| `firmware` | `0x020000–0x7d0000` | 7,872 KiB | Kernel + SquashFS/JFFS2 rootfs |
| `config` | `0x7d0000–0x7e0000` | 64 KiB | TP-Link factory config (read-only) |
| `romfile` | `0x7e0000–0x7f0000` | 64 KiB | Factory base MAC at `@0xf100` (read-only) |
| `radio` | `0x7f0000–0x800000` | 64 KiB | 2.4/5 GHz Wi-Fi calibration EEPROM (`@0x0`, `@0x8000`, read-only) |
