#!/bin/sh
# Universal 3-tier LTE & "No SIM" self-healing watchdog for TP-Link Archer MR200 v4 (MDM9607 05c6:9025)
# Scheduled via cron every 2 minutes: */2 * * * * /usr/bin/lte-watchdog.sh
# Activates automatically once UCI network.wwan.apn is configured; exits quietly on unconfigured routers.
# Optional UCI settings:
#   network.wwan.watchdog_targets  Space-separated IPv4 ping targets (default: wwan0 gateway + 1.1.1.1 8.8.8.8)
#   network.wwan.modes             Preferred radio mode re-applied on reset (e.g. 'lte')

[ -r /lib/functions/qmi-lock.sh ] && . /lib/functions/qmi-lock.sh

LOCKDIR="/var/lock/lte-watchdog.lock"
FAIL_FILE="/tmp/lte_fail_count"
COOLDOWN_FILE="/tmp/lte_tier3_ts"
COOLDOWN_SEC=360
BOOT_GRACE_SEC=180
IFACE="wwan0"

# Do nothing unless user has configured a QMI wwan APN
APN=$(uci -q get network.wwan.apn 2>/dev/null || true)
[ -n "$APN" ] || exit 0

DEVICE=$(uci -q get network.wwan.device 2>/dev/null || echo "/dev/cdc-wdm0")
MODES=$(uci -q get network.wwan.modes 2>/dev/null || true)

mkdir -p /var/lock
if ! mkdir "$LOCKDIR" 2>/dev/null; then
	exit 0
fi

cleanup() {
	command -v qmi_lock_release >/dev/null 2>&1 && qmi_lock_release
	rmdir "$LOCKDIR" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

wait_uqmi() {
	if command -v wait_uqmi_idle >/dev/null 2>&1; then
		wait_uqmi_idle 20
	else
		local waited=0
		while pgrep -x uqmi >/dev/null 2>&1 && [ "$waited" -lt 20 ]; do
			sleep 1
			waited=$((waited + 1))
		done
	fi
}

# Wait until boot grace period (180s) has elapsed
UPTIME=$(awk '{print int($1)}' /proc/uptime 2>/dev/null || echo 0)
if [ "$UPTIME" -le "$BOOT_GRACE_SEC" ]; then
	exit 0
fi

# Resolve probe targets: UCI network.wwan.watchdog_targets, or default gateway + 1.1.1.1 8.8.8.8
PING_TARGETS=$(uci -q get network.wwan.watchdog_targets 2>/dev/null || true)
if [ -z "$PING_TARGETS" ]; then
	GW=$(ip -4 route show dev "$IFACE" 2>/dev/null | awk '/^default via / {print $3; exit}')
	if [ -n "$GW" ]; then
		PING_TARGETS="$GW 1.1.1.1 8.8.8.8"
	else
		PING_TARGETS="1.1.1.1 8.8.8.8"
	fi
fi

# Health check: wwan0 must have IPv4 and at least one probe target must reply
check_health() {
	if ! ip -4 addr show dev "$IFACE" 2>/dev/null | grep -q 'inet '; then
		return 1
	fi
	for host in $PING_TARGETS; do
		if ping -I "$IFACE" -c 2 -W 2 "$host" >/dev/null 2>&1; then
			return 0
		fi
	done
	return 1
}

if check_health; then
	echo 0 > "$FAIL_FILE"
	exit 0
fi

FAILS=0
if [ -f "$FAIL_FILE" ]; then
	FAILS=$(cat "$FAIL_FILE" 2>/dev/null || echo 0)
fi
case "$FAILS" in
	''|*[!0-9]*) FAILS=0 ;;
esac
FAILS=$((FAILS + 1))
echo "$FAILS" > "$FAIL_FILE"

# On fail 1, inspect SIM state under shared QMI lock; escalate immediately to Tier 2 if SIM missing/errored
if [ "$FAILS" -eq 1 ] && [ -c "$DEVICE" ]; then
	qmi_lock_acquire 20 || wait_uqmi
	SIM_STATE=$(uqmi -s -d "$DEVICE" -t 4000 --uim-get-sim-state 2>&1 || true)
	qmi_lock_release
	case "$SIM_STATE" in
		*'not_present'*|*'absent'*|*'Failed'*|*'error'*|*'Error'*|'')
			logger -t lte-watchdog "SIM not-present/error detected ($SIM_STATE) — escalating immediately to Tier 2"
			FAILS=2
			echo "$FAILS" > "$FAIL_FILE"
			;;
		'{'*)
			if ! echo "$SIM_STATE" | grep -q 'pin1_status'; then
				logger -t lte-watchdog "SIM state missing pin1_status ($SIM_STATE) — escalating immediately to Tier 2"
				FAILS=2
				echo "$FAILS" > "$FAIL_FILE"
			fi
			;;
		*)
			logger -t lte-watchdog "Unexpected SIM state ($SIM_STATE) — escalating immediately to Tier 2"
			FAILS=2
			echo "$FAILS" > "$FAIL_FILE"
			;;
	esac
fi

if [ "$FAILS" -eq 1 ]; then
	logger -t lte-watchdog "Tier 1: restarting wwan"
	ifup wwan
	exit 0
fi

if [ "$FAILS" -eq 2 ]; then
	logger -t lte-watchdog "Tier 2: SIM UIM power-cycle + modem op-mode reset"
	ifdown wwan >/dev/null 2>&1 || true
	/etc/init.d/uqmi_d stop >/dev/null 2>&1 || true
	qmi_lock_acquire 20 || wait_uqmi
	if [ -c "$DEVICE" ]; then
		uqmi -s -d "$DEVICE" -t 4000 --uim-power-off --uim-slot 1 >/dev/null 2>&1 || true
		sleep 3
		uqmi -s -d "$DEVICE" -t 4000 --uim-power-on --uim-slot 1 >/dev/null 2>&1 || true
		sleep 3
		[ -n "$MODES" ] && uqmi -s -d "$DEVICE" -t 4000 --set-network-modes "$MODES" >/dev/null 2>&1 || true
		uqmi -s -d "$DEVICE" -t 4000 --set-device-operating-mode reset >/dev/null 2>&1 || true
	fi
	qmi_lock_release
	sleep 15
	ifup wwan
	exit 0
fi

# Tier 3 (FAILS >= 3): Cold-reboot MDM9607 SoC via adb reboot + usbreset + EHCI rebind fallback
LAST_T3=0
if [ -f "$COOLDOWN_FILE" ]; then
	LAST_T3=$(cat "$COOLDOWN_FILE" 2>/dev/null || echo 0)
fi
case "$LAST_T3" in
	''|*[!0-9]*) LAST_T3=0 ;;
esac

if [ "$LAST_T3" -gt 0 ] && [ "$((UPTIME - LAST_T3))" -lt "$COOLDOWN_SEC" ]; then
	logger -t lte-watchdog "Tier 3 cooldown active ($((UPTIME - LAST_T3))s < ${COOLDOWN_SEC}s); retrying ifup wwan only"
	ifup wwan
	exit 0
fi

echo "$UPTIME" > "$COOLDOWN_FILE"
logger -t lte-watchdog "Tier 3: cold-rebooting MDM9607 via adb reboot + usbreset"

ifdown wwan >/dev/null 2>&1 || true
/etc/init.d/uqmi_d stop >/dev/null 2>&1 || true
qmi_lock_acquire 20 || wait_uqmi

timeout 12 adb reboot >/dev/null 2>&1 || true
sleep 5
usbreset 05c6:9025 >/dev/null 2>&1 || true

# Wait up to 45s for /dev/cdc-wdm0 to reappear after MDM9607 cold reboot
waited=0
while [ ! -c "$DEVICE" ] && [ "$waited" -lt 45 ]; do
	sleep 1
	waited=$((waited + 1))
done

if [ ! -c "$DEVICE" ] && [ -w /sys/bus/platform/drivers/ehci-platform/unbind ]; then
	logger -t lte-watchdog "Tier 3: $DEVICE missing after 45s — unbinding/rebinding 101c0000.ehci"
	echo "101c0000.ehci" > /sys/bus/platform/drivers/ehci-platform/unbind 2>/dev/null || true
	sleep 3
	echo "101c0000.ehci" > /sys/bus/platform/drivers/ehci-platform/bind 2>/dev/null || true
fi

qmi_lock_release
sleep 20
ifup wwan
exit 0
