#!/bin/sh
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
VALIDATOR="$ROOT/scripts/validate-release-assets.sh"
WORKFLOW="$ROOT/.github/workflows/build.yml"

fail() {
	echo "FAIL: $*" >&2
	exit 1
}

[ -x "$VALIDATOR" ] || fail "scripts/validate-release-assets.sh must exist and be executable"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
mkdir -p "$TMP/assets"
touch "$TMP/assets/openwrt-test-squashfs-sysupgrade.bin"
touch "$TMP/assets/openwrt-test-squashfs-kernel1.bin"
touch "$TMP/assets/openwrt-test-squashfs-rootfs0.bin"
touch "$TMP/assets/sha256sums"
touch "$TMP/assets/config.buildinfo"

"$VALIDATOR" "$TMP/assets" >/dev/null ||
	fail "complete firmware asset set should validate"

rm "$TMP/assets/openwrt-test-squashfs-rootfs0.bin"
if "$VALIDATOR" "$TMP/assets" >/dev/null 2>&1; then
	fail "missing split factory rootfs asset must fail validation"
fi

grep -n 'Create draft GitHub Release' "$WORKFLOW" >/dev/null ||
	fail "workflow must stage a draft release before destructive cleanup"
grep -n 'Publish staged GitHub Release' "$WORKFLOW" >/dev/null ||
	fail "workflow must publish the staged release after cleanup"

draft_line=$(grep -n 'Create draft GitHub Release' "$WORKFLOW" | cut -d: -f1)
delete_line=$(grep -n 'Delete existing GitHub Releases' "$WORKFLOW" | cut -d: -f1)
publish_line=$(grep -n 'Publish staged GitHub Release' "$WORKFLOW" | cut -d: -f1)
if [ "$draft_line" -ge "$delete_line" ] || [ "$delete_line" -ge "$publish_line" ]; then
	fail "release steps must be draft, cleanup, publish"
fi

echo "PASS: failure-safe release publication"
