# OpenWrt 25.12.7 for TP-Link Archer MR200 v4

Automated GitHub Actions builds of **OpenWrt 25.12.7 (Linux 6.12 LTS)** for **TP-Link Archer MR200 v4** (`ramips/mt76x8`, 8 MiB SPI NOR flash, 64 MiB RAM, internal Qualcomm MDM9607 4G LTE modem `05c6:9025`).

## Two Universal Editions

Both images ship with standard OpenWrt defaults (`192.168.1.1/24`, DHCP server ON, `LAN1–3` + `LAN4/WAN`, empty root password on first boot) and include the complete set of universal MR200 v4 LTE self-healing and VoIP-over-LTE enhancements:

| Edition | Image Files | Included Stack |
|---|---|---|
| **`standard`** | `openwrt-25.12.7-mr200v4-standard-tftp-recovery.bin`<br>`openwrt-25.12.7-mr200v4-standard-sysupgrade.bin` | Full router: **LuCI web UI** + dual-band Wi-Fi (`2.4 GHz` + `5 GHz`) + IPv6/PPPoE + LTE & VoIP suite |
| **`cli`** | `openwrt-25.12.7-mr200v4-cli-tftp-recovery.bin`<br>`openwrt-25.12.7-mr200v4-cli-sysupgrade.bin` | Lean headless **CLI-only** (no LuCI, no Wi-Fi, no PPPoE/IPv6): maximum free RAM & JFFS2 flash headroom + LTE & VoIP suite |

## Built-In Hardware, LTE & VoIP Enhancements

- **Working Internal 4G LTE Modem (`05c6:9025`)**: integrates [`mrhaav/openwrt-packages`](https://github.com/mrhaav/openwrt-packages) `uqmi 2022.11.29-r12` (handles MDM9607 persistent 3GPP APN profile updates, `raw-ip`, static IP assignment, and 30s reconnect daemon) with shared `/var/lock/qmi.lock` serialization.
- **AT Serial & SMS**: Linux 6.12 `option.c` patch exposes interface `0` (`/dev/ttyUSB0`) while reserving interfaces `1..3` (ADB/diag), `4` (QMI WWAN), and `5` (mass storage), paired with `sms-tool`.
- **3-Tier LTE & "No SIM" Self-Healing Watchdog (`/usr/bin/lte-watchdog.sh`)**:
  - Runs via cron every 2 minutes and activates automatically once `network.wwan.apn` is configured (exits quietly on an unconfigured router).
  - Probes `network.wwan.watchdog_targets` (defaults to `wwan0` gateway + `1.1.1.1 8.8.8.8`) and escalates cleanly:
    1. **Tier 1**: `ifup wwan`
    2. **Tier 2** (fail 2 or immediate on missing/errored SIM): UIM slot 1 power-cycle (`--uim-power-off`/`--uim-power-on`) + QMI operating-mode reset
    3. **Tier 3** (fail >= 3, 6-min cooldown): true cold reboot of the independent MDM9607 SoC via lightweight `libmbedtls`-linked `adb reboot` + `usbreset 05c6:9025` + `101c0000.ehci` unbind/rebind fallback (MR200 v4 has no MT7628 GPIO wired to modem VBUS).
- **Universal VoIP-over-LTE & Anti-Bufferbloat**:
  - **Zero SIP ALG** (`nf_conntrack_sip` / `kmod-nf-nathelper-extra` excluded), `flow_offloading='0'`, and tuned UDP conntrack timeouts (`90s`/`180s`).
  - **Auto UDP Conntrack Flush** (`/etc/hotplug.d/iface/30-voip-conntrack-flush`): flushes stale UDP NAT entries automatically whenever `wwan0` reconnects or rotates carrier IP, eliminating post-reconnect SIP trunk blackholes for any PBX or IP phone on LAN.
  - **CAKE `diffserv4` + DSCP Marking**: applies `cake diffserv4 nat ack-filter` on `wwan0` (`35-voip-cake-qdisc`) and marks SIP signaling (`udp/5060–5061`) as `CS3` while preserving LAN `DSCP EF` RTP markings into CAKE's Voice tin (`/etc/nftables.d/20-voip-dscp.nft`).
  - **Optional RRC Keepalive**: enable via `uci set network.wwan.rrc_keepalive='1'` to send a tiny 15s probe over `wwan0` so the LTE radio stays `RRC_CONNECTED` instead of sleeping in `RRC_IDLE`.
- **Diagnostics, LEDs & Stability**: `/usr/bin/lte-status` prints carrier-agnostic JSON modem/SIM/signal/system diagnostics; `/usr/bin/uqmi_led.sh` drives `/sys/class/leds/white:signal1..3`; `16 MiB lzo-rle zram-swap` protects 64 MiB RAM; MT7621 hardware watchdog (`/dev/watchdog`) and `kernel.panic=3` are enabled.

## Installation (U-Boot TFTP Recovery)

1. Download the desired `-tftp-recovery.bin` (`standard` or `cli`) from [GitHub Releases](../../releases) and verify `sha256sums`.
2. Connect an Ethernet cable to LAN port 1–3 and set your computer's static IP to **`192.168.0.225/24`**.
3. Serve the image renamed as **`tp_recovery.bin`** from a TFTP server (UDP port 69).
4. Power off the router, press and hold the **Reset** button, power on, and keep holding **Reset** for ~10 seconds until the TFTP transfer starts.
5. Wait ~2 minutes for reboot, then connect to **`http://192.168.1.1`** (LuCI on `standard`) or `ssh root@192.168.1.1` (empty password on first boot).

> **U-Boot safety**: MR200 v4 U-Boot executes `tftp 0x80060000 tp_recovery.bin; erase tplink 0x20000 0x7a0000; cp.b 0x80080000 0x20000 0x7a0000; reset` — skipping the first `128 KiB` (`0x20000`) and never overwriting `u-boot` (`0x0..0x1ffff`) or `config`/`romfile`/`radio` (`0x7d0000..0x7fffff`).

## Configuring 4G LTE (Any Carrier)

```sh
uci set network.wwan='interface'
uci set network.wwan.proto='qmi'
uci set network.wwan.device='/dev/cdc-wdm0'
uci set network.wwan.apn='your.carrier.apn'
uci set network.wwan.pdptype='ipv4'
uci set network.wwan.auth='none'
uci set network.wwan.modes='lte'          # optional: lock to 4G LTE only
uci set network.wwan.delay='15'
uci set network.wwan.abort_search='0'
# Optional VoIP / watchdog tuning:
uci set network.wwan.rrc_keepalive='1'    # optional: 15s RRC_CONNECTED keepalive
uci set network.wwan.keepalive_target='1.1.1.1'
uci set network.wwan.watchdog_targets='1.1.1.1 8.8.8.8'

uci add_list firewall.@zone[1].network='wwan'
uci commit network && uci commit firewall
/etc/init.d/network reload
```

## Diagnostics & SMS CLI

```sh
# JSON modem, SIM, signal (RSRP/RSRQ/SINR/RSSI), CellID, PLMN & watchdog status:
lte-status

# AT command / SMS diagnostics over /dev/ttyUSB0:
sms_tool -d /dev/ttyUSB0 at "AT+CSQ"
sms_tool -d /dev/ttyUSB0 recv

# Manual cold-reboot of the internal MDM9607 LTE modem:
adb reboot && sleep 5 && usbreset 05c6:9025
```

## Reverting to TP-Link Stock Firmware

Download the official `Archer MR200(EU)_V4` firmware archive from TP-Link, extract the `.bin`, and strip the 512-byte wrapper into an 8,192,000-byte TFTP recovery image:

```sh
dd if='LTE_GATEWAY_1.19.0_0.9.1_up_boot(210201)_all_2021-02-01_19.17.11.bin' \
   of=tp_recovery.bin bs=512 skip=1 count=16000
```

Flash `tp_recovery.bin` using the same U-Boot TFTP recovery procedure (`192.168.0.225`).

## Hardware Reference (from Lochnair/openwrt-mr200v4)

* **SoC**: MediaTek MT7628AN (580 MHz), **RAM**: 64 MiB, **Flash**: 8 MiB W25Q64BV, **Modem**: Qualcomm MDM9207/MDM9607 (`05c6:9025`)
* **GPIOs** (active-low): `4`=WLAN LED, `5`=LAN LED, `38`=Reset button, `39`=Power LED, `40`=WAN LED, `41..43`=Signal LEDs 1..3, `46`=WLAN button (no GPIO controls modem VBUS).
* **MTD partitions**: `0x000000-0x020000` (`boot`), `0x020000-0x160000` (`kernel`), `0x160000-0x7d0000` (`rootfs`), `0x7d0000-0x7e0000` (`config`), `0x7e0000-0x7f0000` (`romfile`), `0x7f0000-0x800000` (`radio`).
