#!/bin/sh
set -eu

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
temp_dir="$(mktemp -d)"
trap 'rm -f "$temp_dir/curl" "$temp_dir/no-build.out" "$temp_dir/newer.out" "$temp_dir/already.out"; rmdir "$temp_dir"' EXIT

cat > "$temp_dir/curl" <<'MOCK_CURL'
#!/bin/sh
printf '%s' "${MOCK_API_RESPONSE}"
MOCK_CURL
chmod +x "$temp_dir/curl"

run_policy() {
	response="$1"
	openwrt_published_at="$2"
	vantage_published_at="$3"
	output="$4"
	PATH="$temp_dir:$PATH" \
	MOCK_API_RESPONSE="$response" \
	GITHUB_TOKEN=test \
	GITHUB_REPOSITORY=justwahit/openwrt-build \
	OPENWRT_PUBLISHED_AT="$openwrt_published_at" \
	VANTAGE_PUBLISHED_AT="$vantage_published_at" \
	sh "$repo_root/scripts/should-build-firmware.sh" "$output"
}

no_build_output="$temp_dir/no-build.out"
run_policy '{"workflow_runs":[]}' "2026-01-01T00:00:00Z" "2026-01-01T00:00:00Z" "$no_build_output"
grep -Fxq "should_build=true" "$no_build_output"
grep -Fxq "reason=No previous successful firmware build was found." "$no_build_output"

newer_output="$temp_dir/newer.out"
run_policy '{"workflow_runs":[{"created_at":"2026-01-01T00:00:00Z"}]}' "2026-01-02T00:00:00Z" "2026-01-01T00:00:00Z" "$newer_output"
grep -Fxq "should_build=true" "$newer_output"
grep -Fxq "reason=A newer stable OpenWrt or Vantage release was published." "$newer_output"

already_output="$temp_dir/already.out"
run_policy '{"workflow_runs":[{"created_at":"2026-01-03T00:00:00Z"}]}' "2026-01-02T00:00:00Z" "2026-01-01T00:00:00Z" "$already_output"
grep -Fxq "should_build=false" "$already_output"
grep -Fxq "reason=The latest stable OpenWrt and Vantage releases were already built successfully." "$already_output"

echo "release policy tests passed"
