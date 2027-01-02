#!/bin/sh
set -eu

output_file="${1:-${GITHUB_OUTPUT:-/dev/stdout}}"
api_root="https://api.github.com/repos"
vantage_site="https://anothadev.github.io/luci-theme-vantage"

fetch_latest_release() {
	repository="$1"
	if [ -n "${GITHUB_TOKEN:-}" ]; then
		curl -fsSL --retry 2 \
			-H "Authorization: Bearer ${GITHUB_TOKEN}" \
			-H "Accept: application/vnd.github+json" \
			-H "X-GitHub-Api-Version: 2022-11-28" \
			"${api_root}/${repository}/releases/latest"
	else
		curl -fsSL --retry 2 \
			-H "Accept: application/vnd.github+json" \
			-H "X-GitHub-Api-Version: 2022-11-28" \
			"${api_root}/${repository}/releases/latest"
	fi
}

fetch_release() {
	repository="$1"
	tag="${2:-}"
	if [ -n "$tag" ]; then
		if [ -n "${GITHUB_TOKEN:-}" ]; then
			curl -fsSL --retry 2 \
				-H "Authorization: Bearer ${GITHUB_TOKEN}" \
				-H "Accept: application/vnd.github+json" \
				-H "X-GitHub-Api-Version: 2022-11-28" \
				"${api_root}/${repository}/releases/tags/${tag}"
		else
			curl -fsSL --retry 2 \
				-H "Accept: application/vnd.github+json" \
				-H "X-GitHub-Api-Version: 2022-11-28" \
				"${api_root}/${repository}/releases/tags/${tag}"
		fi
	else
		fetch_latest_release "$repository"
	fi
}

write_output() {
	printf '%s=%s\n' "$1" "$2" >> "$output_file"
}

openwrt_release="$(fetch_release openwrt/openwrt "${OPENWRT_TAG_OVERRIDE:-}")"
vantage_release="$(fetch_release anothaDev/luci-theme-vantage "${VANTAGE_TAG_OVERRIDE:-}")"

openwrt_tag="$(printf '%s' "$openwrt_release" | jq -er '
	select(.draft == false and .prerelease == false) | .tag_name
')"
vantage_tag="$(printf '%s' "$vantage_release" | jq -er '
	select(.draft == false and .prerelease == false) | .tag_name
')"
openwrt_published_at="$(printf '%s' "$openwrt_release" | jq -er '.published_at')"
vantage_published_at="$(printf '%s' "$vantage_release" | jq -er '.published_at')"
if ! printf '%s\n' "$vantage_tag" | grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+$'; then
	echo "Unexpected Vantage stable release tag: ${vantage_tag}" >&2
	exit 1
fi
vantage_version="${vantage_tag#v}"

if ! printf '%s\n' "$openwrt_tag" | grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+$'; then
	echo "Unexpected OpenWrt stable release tag: ${openwrt_tag}" >&2
	exit 1
fi

openwrt_version="${openwrt_tag#v}"
openwrt_series="$(printf '%s\n' "$openwrt_version" | cut -d. -f1-2)"

compatible=false
reason="No verified Vantage feed configuration for OpenWrt ${openwrt_series}."
feed_type=""
feed_url=""
key_url=""
key_sha256=""
key_filename=""
vantage_package_version=""

openwrt_major="$(printf '%s\n' "$openwrt_series" | cut -d. -f1)"
openwrt_minor="$(printf '%s\n' "$openwrt_series" | cut -d. -f2)"
if [ "$openwrt_major" -gt 25 ] || { [ "$openwrt_major" -eq 25 ] && [ "$openwrt_minor" -ge 12 ]; }; then
	compatible=true
	feed_type="apk"
	feed_url="${vantage_site}/${openwrt_series}/packages.adb"
	key_url="${vantage_site}/vantage-signing.pem"
	key_sha256="c8a6c83eeb49ca2407932fb5e95785776128cef87db75ebaea0fe4171eee2157"
	key_filename="vantage-signing.pem"
fi

if [ "$compatible" = true ]; then
	for package in \
		luci-theme-vantage \
		luci-app-vantage \
		luci-app-vantage-aps \
		luci-app-vantage-traffic \
		luci-app-vantage-tailscale \
		luci-app-vantage-updater; do
		asset="$(printf '%s' "$vantage_release" | jq -er \
			--arg package "$package" --arg version "$vantage_version" '
			[.assets[]?.name | select(startswith($package + "-" + $version + "-r") and endswith(".apk"))]
			| if length == 1 then .[0] else empty end
		' 2>/dev/null || true)"
		if [ -z "$asset" ]; then
			compatible=false
			reason="Vantage ${vantage_tag} does not publish exactly one APK for ${package}."
			break
		fi

		package_version="${asset#"$package"-}"
		package_version="${package_version%.apk}"
		case "$package_version" in
			"${vantage_version}"-r*)
				if [ -z "$vantage_package_version" ]; then
					vantage_package_version="$package_version"
				elif [ "$vantage_package_version" != "$package_version" ]; then
					compatible=false
					reason="Vantage ${vantage_tag} publishes mismatched package versions."
					break
				fi
				;;
			*)
				compatible=false
				reason="Vantage ${vantage_tag} has an unexpected package version for ${package}."
				break
				;;
		esac
	done
fi

if [ "$compatible" = true ]; then
	key_file="$(mktemp)"
	trap 'rm -f "$key_file"' EXIT HUP INT TERM
	if ! curl -fsSL --retry 2 "$key_url" -o "$key_file"; then
		compatible=false
		reason="Could not fetch the Vantage signing key for OpenWrt ${openwrt_series}."
	elif [ "$(sha256sum "$key_file" | awk '{ print $1 }')" != "$key_sha256" ]; then
		compatible=false
		reason="The Vantage signing key changed for OpenWrt ${openwrt_series}; verify and pin it before building."
	elif ! curl -fsSI --retry 2 "$feed_url" >/dev/null; then
		compatible=false
		reason="The Vantage signed feed is not available for OpenWrt ${openwrt_series}."
	else
		reason="The Vantage signed feed and pinned key are available for OpenWrt ${openwrt_series}."
	fi
	rm -f "$key_file"
	trap - EXIT HUP INT TERM
fi

write_output openwrt_tag "$openwrt_tag"
write_output openwrt_version "$openwrt_version"
write_output openwrt_series "$openwrt_series"
write_output openwrt_published_at "$openwrt_published_at"
write_output vantage_tag "$vantage_tag"
write_output vantage_package_version "$vantage_package_version"
write_output vantage_published_at "$vantage_published_at"
write_output compatible "$compatible"
write_output reason "$reason"
write_output feed_type "$feed_type"
write_output feed_url "$feed_url"
write_output key_url "$key_url"
write_output key_sha256 "$key_sha256"
write_output key_filename "$key_filename"
