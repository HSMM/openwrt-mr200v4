#!/bin/sh
# Signal strength LED updater for TP-Link Archer MR200 v4 (/sys/class/leds/white:signal1..3)
# Called by /usr/bin/uqmi_d.sh and /etc/init.d/uqmi_d with RSSI value in dBm (or -200 when stopped).

rssi="$1"

set_led() {
	led_name="$1"
	mode="$2"
	led_path="/sys/class/leds/$led_name"
	[ -d "$led_path" ] || return 0
	if [ -w "$led_path/trigger" ]; then
		echo "$mode" > "$led_path/trigger" 2>/dev/null || true
	fi
	if [ "$mode" = "none" ] && [ -w "$led_path/brightness" ]; then
		echo 0 > "$led_path/brightness" 2>/dev/null || true
	elif [ "$mode" = "default-on" ] && [ -w "$led_path/brightness" ]; then
		echo 255 > "$led_path/brightness" 2>/dev/null || true
	fi
}

case "$rssi" in
	''|*[!0-9-]*)
		rssi=-200
		;;
esac

if [ "$rssi" -le -200 ]; then
	set_led "white:signal1" "none"
	set_led "white:signal2" "none"
	set_led "white:signal3" "none"
elif [ "$rssi" -le -90 ]; then
	set_led "white:signal1" "default-on"
	set_led "white:signal2" "none"
	set_led "white:signal3" "none"
elif [ "$rssi" -le -70 ]; then
	set_led "white:signal1" "default-on"
	set_led "white:signal2" "default-on"
	set_led "white:signal3" "none"
else
	set_led "white:signal1" "default-on"
	set_led "white:signal2" "default-on"
	set_led "white:signal3" "default-on"
fi

exit 0
