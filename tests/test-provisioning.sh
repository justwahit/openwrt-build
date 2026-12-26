#!/bin/sh
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM

fail() {
	echo "FAIL: $*" >&2
	exit 1
}

cat >"$TMP/uci" <<'EOF'
#!/bin/sh
set -eu
DB=${UCI_DB:?}
if [ "${1:-}" = "-q" ]; then
	shift
fi
cmd=${1:-}
[ "$#" -ge 2 ] || exit 0
case "$cmd" in
	get)
		key=$2
	while IFS='=' read -r candidate value; do
		if [ "$candidate" = "$key" ]; then
			printf '%s\n' "$value"
			exit 0
		fi
	done <"$DB"
		;;
	show)
		if [ "$#" -eq 1 ]; then
			cat "$DB"
		elif [ "$#" -eq 2 ]; then
			key=$2
		while IFS='=' read -r candidate value; do
			case "$candidate" in
				"$key".*) printf '%s=%s\n' "$candidate" "$value" ;;
			esac
		done <"$DB"
		fi
		;;
	set)
		key=${2%%=*}
		value=${2#*=}
	tmpdb="${DB}.tmp"
	: >"$tmpdb"
	replaced=0
	while IFS='=' read -r candidate current; do
		if [ "$candidate" = "$key" ]; then
			printf '%s=%s\n' "$key" "$value" >>"$tmpdb"
			replaced=1
		else
			printf '%s=%s\n' "$candidate" "$current" >>"$tmpdb"
		fi
	done <"$DB"
	if [ "$replaced" -eq 0 ]; then
		printf '%s=%s\n' "$key" "$value" >>"$tmpdb"
	fi
	mv "$tmpdb" "$DB"
		;;
	delete)
		key=$2
		tmpdb="${DB}.tmp"
		: >"$tmpdb"
		while IFS='=' read -r candidate value; do
			if [ "$candidate" != "$key" ]; then
				printf '%s=%s\n' "$candidate" "$value" >>"$tmpdb"
			fi
		done <"$DB"
		mv "$tmpdb" "$DB"
		;;
	del_list)
		key=${2%%=*}
		value=${2#*=}
		current=$(sed -n "s/^${key}=//p" "$DB" | head -n 1)
		remaining=
		for item in $current; do
			[ "$item" = "$value" ] || remaining="${remaining:+$remaining }$item"
		done
		sed -i "/^${key}=/d" "$DB"
		[ -z "$remaining" ] || printf '%s=%s\n' "$key" "$remaining" >>"$DB"
		;;
	add_list)
		key=${2%%=*}
		value=${2#*=}
		current=$(sed -n "s/^${key}=//p" "$DB" | head -n 1)
		sed -i "/^${key}=/d" "$DB"
		printf '%s=%s\n' "$key" "${current:+$current }$value" >>"$DB"
		;;
	add)
		type=$3
		name=${type}_${RANDOM:-$$}
		printf '%s.%s=%s\n' "$2" "$name" "$type" >>"$DB"
		printf '%s\n' "$name"
		;;
	commit)
		exit 0
		;;
esac
EOF
chmod +x "$TMP/uci"

cat >"$TMP/cat" <<'EOF'
#!/bin/sh
if [ "${1:-}" = "/tmp/sysinfo/board_name" ]; then
	printf '%s\n' "${TEST_BOARD_NAME:-xiaomi,redmi-router-ac2100}"
	exit 0
fi
exec /bin/cat "$@"
EOF
chmod +x "$TMP/cat"

# 97-system: fresh install applies hostname/timezone and records a marker.
DB="$TMP/system.db"
: >"$DB"
printf '%s\n' \
	'system.@system[0].hostname=OpenWrt' \
	'system.@system[0].zonename=UTC' \
	'system.@system[0].timezone=GMT0' >"$DB"
mkdir -p "$TMP/etc/.openwrt-build"
MARKER_DIR="$TMP/etc/.openwrt-build"
printf '%s\n' 'xiaomi,redmi-router-ac2100' >"$TMP/board_name"

# Run against a copied script that redirects absolute marker/sysinfo paths.
cp "$ROOT/files/etc/uci-defaults/97-system" "$TMP/97-system"
sed -i "s|MARKER_DIR=\"/etc/.openwrt-build\"|MARKER_DIR=\"$MARKER_DIR\"|" "$TMP/97-system"
sed -i "s|/tmp/sysinfo/board_name|$TMP/board_name|" "$TMP/97-system"
PATH="$TMP:/usr/bin:/bin" UCI_DB="$DB" sh "$TMP/97-system" >/dev/null 2>&1 ||
	fail "97-system should complete"
grep -q '^system.@system\[0\].hostname=RedmiAC2100$' "$DB" ||
	fail "97-system should set the Redmi hostname"
grep -q '^system.@system\[0\].timezone=WIB-7$' "$DB" ||
	fail "97-system should set the Jakarta timezone"
[ -f "$MARKER_DIR/system-provisioned" ] ||
	fail "97-system should record its provisioning marker"

# Marker-preserved upgrade must leave custom identity values untouched.
cp "$DB" "$TMP/system-marker.db"
printf '%s\n' \
	'system.@system[0].hostname=CustomRouter' \
	'system.@system[0].zonename=Europe/London' \
	'system.@system[0].timezone=GMT0BST-1,M3.5.0,M10.5.0/3' >"$TMP/system-marker.db"
PATH="$TMP:/usr/bin:/bin" UCI_DB="$TMP/system-marker.db" sh "$TMP/97-system" >/dev/null 2>&1 ||
	fail "97-system should complete on a marker-preserved upgrade"
grep -q 'CustomRouter' "$TMP/system-marker.db" ||
	fail "97-system marker path should preserve custom hostname"

# 99-wifi: marker-preserved upgrade exits before changing existing settings.
WIFI_DB="$TMP/wifi.db"
printf '%s\n' \
	'wireless.radio0=wifi-device' \
	'wireless.default_radio0=wifi-iface' \
	'wireless.radio0.band=2g' \
	'wireless.default_radio0.device=radio0' \
	'wireless.default_radio0.ssid=MyNetwork' \
	'wireless.default_radio0.encryption=psk2' \
	'wireless.default_radio0.key=CustomKey123' >"$WIFI_DB"
cp "$ROOT/files/etc/uci-defaults/99-wifi" "$TMP/99-wifi"
sed -i "s|MARKER_DIR=\"/etc/.openwrt-build\"|MARKER_DIR=\"$MARKER_DIR\"|" "$TMP/99-wifi"
: >"$MARKER_DIR/wifi-provisioned"
PATH="$TMP:/usr/bin:/bin" UCI_DB="$WIFI_DB" sh "$TMP/99-wifi" >/dev/null 2>&1 ||
	fail "99-wifi should complete with a provisioning marker"
grep -q 'MyNetwork' "$WIFI_DB" ||
	fail "99-wifi marker path should preserve custom Wi-Fi settings"

# 98-network: markerless fresh/upgrade fallback enables steering and offloading
# and then applies IPv4-only cleanup.
NET_DB="$TMP/network.db"
printf '%s\n' \
	'network.globals=globals' \
	'network.globals.packet_steering=' \
	'firewall.cfg=defaults' \
	'firewall.cfg.flow_offloading=' \
	'firewall.cfg.flow_offloading_hw=' \
	'dhcp.dnsmasq=dnsmasq' \
	'dhcp.dnsmasq.filter_aaaa=0' >"$NET_DB"
cp "$ROOT/files/etc/uci-defaults/98-network" "$TMP/98-network"
sed -i "s|MARKER_DIR=\"/etc/.openwrt-build\"|MARKER_DIR=\"$MARKER_DIR\"|" "$TMP/98-network"
sed -i "s|VARIANT_MARKER=\"\$MARKER_DIR/ip-variant\"|VARIANT_MARKER=\"$MARKER_DIR/ip-variant\"|" "$TMP/98-network"
sed -i "s|SYSCTL_CONF=\"/etc/sysctl.conf\"|SYSCTL_CONF=\"$TMP/sysctl.conf\"|" "$TMP/98-network"
rm -f "$MARKER_DIR/network-provisioned" "$MARKER_DIR/ip-variant"
PATH="$TMP:/usr/bin:/bin" UCI_DB="$NET_DB" sh "$TMP/98-network" >/dev/null 2>&1 ||
	fail "98-network should complete for IPv4-only provisioning"
grep -q '^network.globals.packet_steering=2$' "$NET_DB" ||
	fail "98-network should enable packet steering on all CPUs"
grep -q '^firewall.cfg.flow_offloading=1$' "$NET_DB" ||
	fail "98-network should enable hardware flow offloading"
grep -q '^dhcp.@dnsmasq\[0\].filter_aaaa=1$' "$NET_DB" ||
	fail "98-network should force dnsmasq AAAA filtering"
[ -f "$MARKER_DIR/network-provisioned" ] ||
	fail "98-network should record its provisioning marker"
[ "$(cat "$MARKER_DIR/ip-variant")" = "ipv4-only" ] ||
	fail "98-network should record the IPv4-only variant"

echo "PASS: provisioning behavior"
