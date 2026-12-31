# Shared QMI serialization lock (/var/lock/qmi.lock) for uqmi_d.sh, lte-watchdog.sh, and lte-status.
# Prevents concurrent uqmi calls from stalling /dev/cdc-wdm0 on MDM9607.

QMI_LOCK_DIR="/var/lock/qmi.lock"
QMI_LOCK_OWNED=0

wait_uqmi_idle() {
	local max_wait="${1:-20}"
	local waited=0
	while pgrep -x uqmi >/dev/null 2>&1 && [ "$waited" -lt "$max_wait" ]; do
		sleep 1
		waited=$((waited + 1))
	done
}

qmi_lock_acquire() {
	local max_wait="${1:-25}"
	local waited=0
	local holder=""

	mkdir -p /var/lock
	while ! mkdir "$QMI_LOCK_DIR" 2>/dev/null; do
		if [ -f "$QMI_LOCK_DIR/pid" ]; then
			holder=$(cat "$QMI_LOCK_DIR/pid" 2>/dev/null || true)
			if [ -n "$holder" ] && ! kill -0 "$holder" 2>/dev/null; then
				rm -rf "$QMI_LOCK_DIR" 2>/dev/null || true
				continue
			fi
		fi
		if [ "$waited" -ge "$max_wait" ]; then
			return 1
		fi
		sleep 1
		waited=$((waited + 1))
	done

	echo "$$" > "$QMI_LOCK_DIR/pid"
	QMI_LOCK_OWNED=1
	wait_uqmi_idle 15
	return 0
}

qmi_lock_release() {
	if [ "$QMI_LOCK_OWNED" -eq 1 ]; then
		rm -rf "$QMI_LOCK_DIR" 2>/dev/null || true
		QMI_LOCK_OWNED=0
	fi
}
