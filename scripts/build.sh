#!/bin/sh
# Build OpenWrt for the Xiaomi Redmi Router AC2100.
#
# Usage:
#   scripts/build.sh           clone/pin OpenWrt, install the device
#                                config seed + file overlay, run
#                                `make defconfig` and verify the device
#                                selection (stops before compiling)
#   scripts/build.sh --build   additionally `make download` + `make world`
#
# Env: OPENWRT_WITH_CCACHE=1 enables ccache (host must provide the
# ccache binary; used by CI). Default off for local builds.
set -eu

OPENWRT_URL="https://github.com/openwrt/openwrt.git"
OPENWRT_REF="v25.12.7"

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
BUILD_TREE="$ROOT/openwrt"
CONFIG_SEED="$ROOT/configs/redmi-ac2100.config"

usage() {
	echo "Usage: $0 [--build]" >&2
}

MODE="verify"
if [ $# -eq 1 ] && [ "$1" = "--build" ]; then
	MODE="build"
elif [ $# -eq 0 ]; then
	:
elif [ $# -eq 1 ] && { [ "$1" = "-h" ] || [ "$1" = "--help" ]; }; then
	usage
	exit 0
else
	usage
	exit 2
fi

# 1. Clone the pinned OpenWrt tree (git-ignored via .gitignore).
if [ ! -d "$BUILD_TREE/.git" ]; then
	echo "==> Cloning OpenWrt $OPENWRT_REF into $BUILD_TREE"
	git clone --depth 1 --branch "$OPENWRT_REF" "$OPENWRT_URL" "$BUILD_TREE"
else
	echo "==> Using existing build tree at $BUILD_TREE"
	current=$(git -C "$BUILD_TREE" describe --tags --exact-match 2>/dev/null || git -C "$BUILD_TREE" rev-parse --abbrev-ref HEAD)
	if [ "$current" != "$OPENWRT_REF" ]; then
		echo "Warning: build tree is at '$current', expected '$OPENWRT_REF'" >&2
	fi
fi

# 2. Feeds.
echo "==> Updating and installing feeds"
cd "$BUILD_TREE"
./scripts/feeds update -a
./scripts/feeds install -a

# 3. Device configuration seed + first-boot Wi-Fi overlay.
echo "==> Installing config seed and files/ overlay"
cp "$CONFIG_SEED" "$BUILD_TREE/.config"
# Optional (CI): enable ccache inside the build tree (openwrt/.ccache, the
# rules.mk default when CCACHE_DIR is empty) so actions/cache can persist
# it. CCACHE is only visible with DEVEL. Requires the ccache binary.
if [ "${OPENWRT_WITH_CCACHE:-}" = "1" ]; then
	printf 'CONFIG_DEVEL=y\nCONFIG_CCACHE=y\n' >> "$BUILD_TREE/.config"
fi
mkdir -p "$BUILD_TREE/files"
cp -a "$ROOT/files/." "$BUILD_TREE/files/"

# 4. Expand the seed into a full .config and verify the device survived.
echo "==> make defconfig"
make defconfig

if ! grep -q '^CONFIG_TARGET_ramips_mt7621_DEVICE_xiaomi_redmi-router-ac2100=y' "$BUILD_TREE/.config"; then
	echo "error: Redmi AC2100 device not selected in $BUILD_TREE/.config" >&2
	exit 1
fi
echo "Verified: xiaomi_redmi-router-ac2100 selected in .config"

# 5. Full compile only on request (--build); hours and many GBs.
if [ "$MODE" = "build" ]; then
	echo "==> make download"
	make -j"$(nproc)" download
	echo "==> make world"
	make -j"$(nproc)" world
	echo "==> Images in $BUILD_TREE/bin/targets/ramips/mt7621/"
	ls -l "$BUILD_TREE"/bin/targets/ramips/mt7621/*xiaomi_redmi-router-ac2100*
else
	echo "Verify-only. Full compile: $ROOT/scripts/build.sh --build"
fi
