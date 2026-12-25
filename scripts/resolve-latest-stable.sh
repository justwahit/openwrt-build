#!/bin/sh
# Print the newest stable OpenWrt release tag (vX.Y.Z, no -rc prereleases).
# Used by scripts/build.sh and by the CI check job, so there is exactly
# one definition of "latest". Exits 1 (message on stderr) if none found.
set -eu

OPENWRT_URL="https://github.com/openwrt/openwrt.git"

# Version sort is mandatory: lexicographic sort would rank v25.12.7
# above v25.12.10.
ref=$(git ls-remote --tags --refs "$OPENWRT_URL" \
	| awk '{sub("^refs/tags/", "", $2); print $2}' \
	| grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' \
	| LC_ALL=C sort -V \
	| tail -n 1)

if [ -z "$ref" ]; then
	echo "error: could not resolve latest stable OpenWrt release from $OPENWRT_URL" >&2
	exit 1
fi

printf '%s\n' "$ref"
