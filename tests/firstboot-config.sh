#!/bin/sh
set -eu

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
temp_dir="$(mktemp -d)"
trap 'rm -f "$temp_dir/uci" "$temp_dir/uci.log" "$temp_dir/setup.log" "$temp_dir/passwd" "$temp_dir/passwd.log"; rmdir "$temp_dir"' EXIT

cat > "$temp_dir/uci" <<'MOCK_UCI'
#!/bin/sh
if [ "$1" = "-q" ]; then
	shift
fi

command="$1"
shift
case "$command" in
	show)
		cat <<'CONFIG'
wireless.radio0=wifi-device
wireless.radio1=wifi-device
wireless.@wifi-iface[0]=wifi-iface
wireless.@wifi-iface[1]=wifi-iface
CONFIG
		;;
	get)
		case "$1" in
			'wireless.@wifi-iface[0].device') echo radio0 ;;
			'wireless.@wifi-iface[1].device') echo radio1 ;;
			'wireless.@wifi-iface[0].mode'|'wireless.@wifi-iface[1].mode') echo ap ;;
			'wireless.@wifi-iface[0].network'|'wireless.@wifi-iface[1].network') echo lan ;;
			*) exit 1 ;;
		esac
		;;
	set)
		printf '%s\n' "$1" >> "$UCI_LOG"
		;;
	commit)
		;;
	*)
		echo "Unexpected uci command: $command" >&2
		exit 1
		;;
esac
MOCK_UCI
chmod +x "$temp_dir/uci"

cat > "$temp_dir/passwd" <<'MOCK_PASSWD'
#!/bin/sh
cat > "$PASSWD_LOG"
MOCK_PASSWD
chmod +x "$temp_dir/passwd"

PATH="$temp_dir:$PATH" UCI_LOG="$temp_dir/uci.log" PASSWD_LOG="$temp_dir/passwd.log" SETUP_LOG="$temp_dir/setup.log" \
	sh "$repo_root/files/etc/uci-defaults/zzzz-redmi-ac2100"

if ! printf 'password\npassword\n' | cmp - "$temp_dir/passwd.log"; then
	echo "Root password was not applied as expected." >&2
	exit 1
fi

for setting in \
	"system.@system[0].hostname=Redmi-AC2100" \
	"system.@system[0].zonename=Asia/Jakarta" \
	"system.@system[0].timezone=WIB-7" \
	"wireless.radio0.country=US" \
	"wireless.radio1.country=US" \
	"wireless.radio0.disabled=0" \
	"wireless.radio1.disabled=0" \
	"wireless.@wifi-iface[0].ssid=OpenWrt" \
	"wireless.@wifi-iface[0].encryption=psk2" \
	"wireless.@wifi-iface[0].key=12345678" \
	"wireless.@wifi-iface[1].ssid=OpenWrt" \
	"wireless.@wifi-iface[1].encryption=psk2" \
	"wireless.@wifi-iface[1].key=12345678" \
	"network.lan.ipaddr=192.168.77.1/24" \
	"luci.main.mediaurlbase=/luci-static/vantage"; do
	if ! grep -Fxq "$setting" "$temp_dir/uci.log"; then
		echo "Expected UCI setting was not applied: $setting" >&2
		exit 1
	fi
done
