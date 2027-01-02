#!/bin/sh
set -eu

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
temp_dir="$(mktemp -d)"
trap 'rm -f "$temp_dir/curl" "$temp_dir/sha256sum" "$temp_dir/output"; rmdir "$temp_dir"' EXIT

cat > "$temp_dir/curl" <<'MOCK_CURL'
#!/bin/sh
set -eu
url=""
output=""
while [ "$#" -gt 0 ]; do
	case "$1" in
	-o)
		output="$2"
		shift 2
		;;
	http*)
		url="$1"
		shift
		;;
	*)
		shift
		;;
	esac
done

case "$url" in
	*/repos/openwrt/openwrt/releases/latest)
		printf '%s\n' '{"tag_name":"v25.12.0","published_at":"2026-01-01T00:00:00Z","draft":false,"prerelease":false}'
		;;
	*/repos/anothaDev/luci-theme-vantage/releases/latest)
		printf '%s\n' '{"tag_name":"v1.2.3","published_at":"2026-01-02T00:00:00Z","draft":false,"prerelease":false,"assets":[{"name":"luci-theme-vantage-1.2.3-r1.apk"},{"name":"luci-app-vantage-1.2.3-r1.apk"}]}'
		;;
	*/vantage-signing.pem)
		printf '%s\n' 'mock signing key' > "$output"
		;;
	*/packages.adb)
		;;
	*)
		echo "Unexpected URL: $url" >&2
		exit 1
		;;
esac
MOCK_CURL
chmod +x "$temp_dir/curl"

cat > "$temp_dir/sha256sum" <<'MOCK_SHA256SUM'
#!/bin/sh
printf '%s  %s\n' c8a6c83eeb49ca2407932fb5e95785776128cef87db75ebaea0fe4171eee2157 "$1"
MOCK_SHA256SUM
chmod +x "$temp_dir/sha256sum"

PATH="$temp_dir:$PATH" sh "$repo_root/scripts/resolve-stable-releases.sh" "$temp_dir/output"
grep -Fxq 'compatible=true' "$temp_dir/output"
grep -Fxq 'vantage_package_version=1.2.3-r1' "$temp_dir/output"

echo "Vantage release compatibility tests passed"
