#!/bin/sh
set -eu

output_file="${1:-${GITHUB_OUTPUT:-/dev/stdout}}"
api_root="https://api.github.com/repos"

response="$(curl --fail --silent --show-error \
	-H "Authorization: Bearer ${GITHUB_TOKEN}" \
	-H "Accept: application/vnd.github+json" \
	-H "X-GitHub-Api-Version: 2022-11-28" \
	"${api_root}/${GITHUB_REPOSITORY}/actions/workflows/build-firmware.yml/runs?per_page=1&status=success&exclude_pull_requests=true")"

last_build_at="$(printf '%s' "$response" | jq -r '.workflow_runs[0].created_at // empty')"

if [ -z "$last_build_at" ]; then
	should_build=true
	reason="No previous successful firmware build was found."
else
	last_build_epoch="$(date -u -d "$last_build_at" +%s)"
	openwrt_epoch="$(date -u -d "$OPENWRT_PUBLISHED_AT" +%s)"
	vantage_epoch="$(date -u -d "$VANTAGE_PUBLISHED_AT" +%s)"
	if [ "$openwrt_epoch" -gt "$last_build_epoch" ] || [ "$vantage_epoch" -gt "$last_build_epoch" ]; then
		should_build=true
		reason="A newer stable OpenWrt or Vantage release was published."
	else
		should_build=false
		reason="The latest stable OpenWrt and Vantage releases were already built successfully."
	fi
fi

printf 'should_build=%s\n' "$should_build" >> "$output_file"
printf 'reason=%s\n' "$reason" >> "$output_file"
