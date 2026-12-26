#!/bin/sh
set -eu

assets=${1:?assets directory is required}

missing=0
for pattern in \
	'*-squashfs-sysupgrade.bin' \
	'*-squashfs-kernel1.bin' \
	'*-squashfs-rootfs0.bin' \
	'sha256sums' \
	'config.buildinfo'; do
	found=0
	for file in "$assets"/$pattern; do
		if [ -f "$file" ]; then
			found=1
			break
		fi
	done
	if [ "$found" -eq 0 ]; then
		echo "error: missing release asset matching $pattern" >&2
		missing=1
	fi
done

[ "$missing" -eq 0 ] || exit 1
echo "Validated required firmware release assets."
