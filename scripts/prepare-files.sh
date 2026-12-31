#!/usr/bin/env bash
set -euo pipefail

OPENWRT_DIR="${1:?Usage: prepare-files.sh <openwrt-dir>}"
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"

echo "=== Staging universal files/ overlay into $OPENWRT_DIR/files ==="
rm -rf "$OPENWRT_DIR/files"
cp -a "$REPO_DIR/files" "$OPENWRT_DIR/files"
find "$OPENWRT_DIR/files" -type f -exec sed -i 's/\r$//' {} +

chmod 600 "$OPENWRT_DIR/files/etc/crontabs/root"
chmod 644 "$OPENWRT_DIR/files/etc/sysctl.d/99-voip-lte.conf"
chmod 644 "$OPENWRT_DIR/files/etc/nftables.d/20-voip-dscp.nft"
chmod 644 "$OPENWRT_DIR/files/lib/functions/qmi-lock.sh"
chmod 755 "$OPENWRT_DIR/files/etc/rc.local"
chmod 755 "$OPENWRT_DIR/files/etc/init.d/lte-keepalive"
chmod 755 "$OPENWRT_DIR/files/etc/uci-defaults/99-mr200v4-defaults"
chmod 755 "$OPENWRT_DIR/files/etc/hotplug.d/iface/30-voip-conntrack-flush"
chmod 755 "$OPENWRT_DIR/files/etc/hotplug.d/iface/35-voip-cake-qdisc"
chmod 755 "$OPENWRT_DIR/files/usr/bin/lte-watchdog.sh"
chmod 755 "$OPENWRT_DIR/files/usr/bin/lte-keepalive.sh"
chmod 755 "$OPENWRT_DIR/files/usr/bin/lte-status"
chmod 755 "$OPENWRT_DIR/files/usr/bin/uqmi_led.sh"

for script in \
	"$OPENWRT_DIR/files/lib/functions/qmi-lock.sh" \
	"$OPENWRT_DIR/files/etc/rc.local" \
	"$OPENWRT_DIR/files/etc/init.d/lte-keepalive" \
	"$OPENWRT_DIR/files/etc/uci-defaults/99-mr200v4-defaults" \
	"$OPENWRT_DIR/files/etc/hotplug.d/iface/30-voip-conntrack-flush" \
	"$OPENWRT_DIR/files/etc/hotplug.d/iface/35-voip-cake-qdisc" \
	"$OPENWRT_DIR/files/usr/bin/lte-watchdog.sh" \
	"$OPENWRT_DIR/files/usr/bin/lte-keepalive.sh" \
	"$OPENWRT_DIR/files/usr/bin/lte-status" \
	"$OPENWRT_DIR/files/usr/bin/uqmi_led.sh"; do
	sh -n "$script"
	echo "  sh -n OK: $script"
done

ls -laR "$OPENWRT_DIR/files"
