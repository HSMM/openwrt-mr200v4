#!/bin/sh
# Optional lightweight LTE RRC-keepalive loop.
# Enable via UCI:
#   uci set network.wwan.rrc_keepalive='1'
#   uci set network.wwan.keepalive_target='1.1.1.1'
#   uci commit network && /etc/init.d/lte-keepalive restart

IFACE="wwan0"
ENABLED=$(uci -q get network.wwan.rrc_keepalive 2>/dev/null || echo 0)
TARGET=$(uci -q get network.wwan.keepalive_target 2>/dev/null || echo "1.1.1.1")
INTERVAL=$(uci -q get network.wwan.keepalive_interval 2>/dev/null || echo 15)

[ "$ENABLED" = "1" ] || exit 0
[ -n "$TARGET" ] || TARGET="1.1.1.1"
case "$INTERVAL" in
	''|*[!0-9]*) INTERVAL=15 ;;
esac
[ "$INTERVAL" -lt 5 ] && INTERVAL=5

logger -t lte-keepalive "Started RRC keepalive: target=$TARGET iface=$IFACE interval=${INTERVAL}s"

while true; do
	if ip -4 addr show dev "$IFACE" 2>/dev/null | grep -q 'inet '; then
		ping -I "$IFACE" -c 1 -W 2 -s 8 "$TARGET" >/dev/null 2>&1 || true
	fi
	sleep "$INTERVAL"
done
