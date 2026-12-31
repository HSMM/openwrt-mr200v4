#!/usr/bin/env bash
set -euo pipefail

OPENWRT_DIR="${1:?Usage: apply-patches.sh <openwrt-dir> <mrhaav-packages-dir>}"
MRHAAV_DIR="${2:?Usage: apply-patches.sh <openwrt-dir> <mrhaav-packages-dir>}"
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"

echo "=== 1. Installing TP-Link Archer MR200 v4 DTS for OpenWrt 25.12 (Linux 6.12) ==="
cp -v "$REPO_DIR/patches/mr200v4/mt7628an_tplink_archer-mr200-v4.dts" \
	"$OPENWRT_DIR/target/linux/ramips/dts/mt7628an_tplink_archer-mr200-v4.dts"

echo "=== 2. Patching mt76x8.mk, 02_network, and 01_leds ==="
patch -d "$OPENWRT_DIR" -p1 -N --batch < "$REPO_DIR/patches/001-mr200v4-25.12-target.patch"

echo "=== 3. Installing Linux 6.12 option.c patch for 05c6:9025 interface 0 (/dev/ttyUSB0) ==="
mkdir -p "$OPENWRT_DIR/target/linux/ramips/patches-6.12"
cp -v "$REPO_DIR/patches/kernel/999-usb-serial-option-mr200v4-05c6-9025.patch" \
	"$OPENWRT_DIR/target/linux/ramips/patches-6.12/999-usb-serial-option-mr200v4-05c6-9025.patch"

echo "=== 4. Replacing package/network/utils/uqmi with mrhaav uqmi (2022.11.29-r12) ==="
rm -rf "$OPENWRT_DIR/package/network/utils/uqmi"
cp -a "$MRHAAV_DIR/uqmi" "$OPENWRT_DIR/package/network/utils/uqmi"
find "$OPENWRT_DIR/package/network/utils/uqmi" -type f -exec sed -i 's/\r$//' {} +

echo "=== 5. Patching mrhaav uqmi for shared /var/lock/qmi.lock and LTE mode option ==="
patch -d "$OPENWRT_DIR" -p1 -N --batch < "$REPO_DIR/patches/002-mrhaav-uqmi-lock-and-lte-mode.patch"

echo "=== 6. Verifying patched targets and scripts ==="
sh -n "$OPENWRT_DIR/package/network/utils/uqmi/files/lib/netifd/proto/qmi.sh"
sh -n "$OPENWRT_DIR/package/network/utils/uqmi/files/usr/bin/uqmi_d.sh"
grep -A4 "tplink,archer-mr200-v4)" "$OPENWRT_DIR/target/linux/ramips/mt76x8/base-files/etc/board.d/02_network"
grep -A4 "tplink,archer-mr200-v4)" "$OPENWRT_DIR/target/linux/ramips/mt76x8/base-files/etc/board.d/01_leds"
grep "DEPENDS:=" "$OPENWRT_DIR/package/utils/adb/Makefile"
