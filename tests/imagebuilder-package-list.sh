#!/bin/sh
set -eu

workflow="$(dirname "$0")/../.github/workflows/build-firmware.yml"
packages="$(sed -n 's/^[[:space:]]*packages="\([^"]*\)"/\1/p' "$workflow" | head -n 1)"
expected="luci luci-theme-vantage luci-app-vantage luci-app-vantage-aps luci-app-vantage-traffic luci-app-vantage-tailscale luci-app-vantage-updater"

if [ "$packages" != "$expected" ]; then
	echo "Unexpected ImageBuilder package list: $packages" >&2
	echo "Expected only unpinned package names: $expected" >&2
	exit 1
fi
