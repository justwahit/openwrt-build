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
#      OPENWRT_WITH_IPV6=1     keep upstream IPv6 default packages;
#                                unset (default) builds IPv4-only
#                                (ADR-0005)
set -eu

OPENWRT_URL="https://github.com/openwrt/openwrt.git"

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
BUILD_TREE="$ROOT/openwrt"
CONFIG_SEED="$ROOT/configs/redmi-ac2100.config"
RESOLVER="$ROOT/scripts/resolve-latest-stable.sh"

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
	if ! OPENWRT_REF=$("$RESOLVER"); then
		echo "       check network access, or pin one: OPENWRT_REF=vX.Y.Z $0" >&2
		exit 1
	fi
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

# 3. Device configuration seed + first-boot overlay.
echo "==> Installing config seed and files/ overlay"
cp "$CONFIG_SEED" "$BUILD_TREE/.config"
# Optional (CI): enable ccache inside the build tree (openwrt/.ccache, the
# rules.mk default when CCACHE_DIR is empty) so actions/cache can persist
# it. CCACHE is only visible with DEVEL. Requires the ccache binary.
if [ "${OPENWRT_WITH_CCACHE:-}" = "1" ]; then
	printf 'CONFIG_DEVEL=y\nCONFIG_CCACHE=y\n' >> "$BUILD_TREE/.config"
fi
# IPv4-only by default (ADR-0005): exclude the IPv6 default packages
# unless OPENWRT_WITH_IPV6=1. A plain "is not set" is respected by
# defconfig (both are only `default y if DEFAULT_...`, never selected).
# luci-proto-ipv6 cannot be excluded this way (luci-light selects
# +IPV6:luci-proto-ipv6) and is UI-only, so it stays, as does kernel
# IPv6 (CONFIG_IPV6 is def_bool y); no IPv6 service runs either way.
if [ "${OPENWRT_WITH_IPV6:-}" != "1" ]; then
	printf '# CONFIG_PACKAGE_odhcp6c is not set\n# CONFIG_PACKAGE_odhcpd-ipv6only is not set\n' >> "$BUILD_TREE/.config"
fi
rm -rf "$BUILD_TREE/files"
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

# Verify the IPv6 variant survived defconfig as intended, and that
# LuCI was not lost as collateral damage of the package exclusion.
if ! grep -q '^CONFIG_PACKAGE_luci=y' "$BUILD_TREE/.config"; then
	echo "error: LuCI not selected in $BUILD_TREE/.config" >&2
	exit 1
fi
for pkg in odhcp6c odhcpd-ipv6only; do
	if [ "${OPENWRT_WITH_IPV6:-}" = "1" ]; then
		if ! grep -q "^CONFIG_PACKAGE_${pkg}=y" "$BUILD_TREE/.config"; then
			echo "error: CONFIG_PACKAGE_${pkg} must be =y in an IPv6-enabled build" >&2
			exit 1
		fi
	else
		if grep -q "^CONFIG_PACKAGE_${pkg}=y" "$BUILD_TREE/.config"; then
			echo "error: CONFIG_PACKAGE_${pkg} must be excluded in an IPv4-only build (OPENWRT_WITH_IPV6=1 to keep it)" >&2
			exit 1
		fi
	fi
done
if [ "${OPENWRT_WITH_IPV6:-}" = "1" ]; then
	echo "Verified: IPv6-enabled variant (odhcp6c, odhcpd-ipv6only selected)"
else
	echo "Verified: IPv4-only variant (odhcp6c, odhcpd-ipv6only excluded)"
fi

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
