#!/bin/sh
# Build OpenWrt for the Xiaomi Redmi Router AC2100.
#
# Usage:
#   scripts/build.sh           resolve the latest stable OpenWrt release
#                                (or reuse/switch the build tree), install
#                                feeds + config seed + file overlay, run
#                                `make defconfig` and verify the device
#                                selection (stops before compiling)
#   scripts/build.sh --build   additionally `make download` + `make world`
#
# Env: OPENWRT_REF=vX.Y.Z     build exactly that release instead of
#                                resolving the latest stable one (skips
#                                discovery; for rollback/offline use)
#      OPENWRT_WITH_CCACHE=1 enables ccache (host must provide the
#                                ccache binary; used by CI)
set -eu

OPENWRT_URL="https://github.com/openwrt/openwrt.git"

# Newest stable tag (vX.Y.Z only; -rc tags excluded). Version sort is
# mandatory: lexicographic sort would rank v25.12.7 above v25.12.10.
resolve_latest_stable() {
	git ls-remote --tags --refs "$OPENWRT_URL" \
		| awk '{sub("^refs/tags/", "", $2); print $2}' \
		| grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' \
		| LC_ALL=C sort -V \
		| tail -n 1
}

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

# 1. Resolve the ref: explicit OPENWRT_REF override wins, otherwise the
#    latest stable release. Fail fast rather than silently build stale.
if [ -n "${OPENWRT_REF:-}" ]; then
	echo "==> Using OPENWRT_REF override: $OPENWRT_REF"
else
	OPENWRT_REF=$(resolve_latest_stable)
	if [ -z "$OPENWRT_REF" ]; then
		echo "error: could not resolve latest stable OpenWrt release from $OPENWRT_URL" >&2
		echo "       check network access, or pin one: OPENWRT_REF=vX.Y.Z $0" >&2
		exit 1
	fi
	echo "==> Resolved latest stable OpenWrt release: $OPENWRT_REF"
fi

# Clone the resolved release, or switch an existing tree to it
# (git-ignored via .gitignore). A switch keeps dl/ downloads but runs
# `make clean` to drop stale build artifacts from the old release.
# Untracked files (file overlay, dl/, .ccache) never block a switch;
# tracked modifications do.
if [ ! -d "$BUILD_TREE/.git" ]; then
	echo "==> Cloning OpenWrt $OPENWRT_REF into $BUILD_TREE"
	git clone --depth 1 --branch "$OPENWRT_REF" "$OPENWRT_URL" "$BUILD_TREE"
else
	current=$(git -C "$BUILD_TREE" describe --tags --exact-match 2>/dev/null || git -C "$BUILD_TREE" rev-parse --abbrev-ref HEAD)
	if [ "$current" != "$OPENWRT_REF" ]; then
		echo "==> Switching build tree $current -> $OPENWRT_REF"
		if ! git -C "$BUILD_TREE" diff --quiet || ! git -C "$BUILD_TREE" diff --cached --quiet; then
			echo "error: $BUILD_TREE has tracked modifications; refusing to switch refs" >&2
			echo "       commit/stash them, or delete $BUILD_TREE and retry" >&2
			exit 1
		fi
		git -C "$BUILD_TREE" fetch --depth 1 origin "+refs/tags/$OPENWRT_REF:refs/tags/$OPENWRT_REF"
		git -C "$BUILD_TREE" checkout "$OPENWRT_REF"
		make -C "$BUILD_TREE" clean >/dev/null
		echo "Switched to $OPENWRT_REF (dl/ preserved, build artifacts cleaned)"
	else
		echo "==> Using existing build tree at $BUILD_TREE ($current)"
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
