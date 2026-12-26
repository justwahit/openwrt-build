#!/bin/sh
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
CHECK="$ROOT/scripts/check-release-variant.sh"

fail() {
	echo "FAIL: $*" >&2
	exit 1
}

[ -x "$CHECK" ] || fail "scripts/check-release-variant.sh must exist and be executable"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM

cat >"$TMP/gh" <<'EOF'
#!/bin/sh
set -eu
if [ "$1" = "release" ] && [ "$2" = "view" ]; then
	case "${TEST_RELEASE_BODY:-}" in
		missing)
			echo "release not found" >&2
			exit 1
			;;
		*)
			printf '%s\n' "$TEST_RELEASE_BODY"
			;;
	esac
fi
EOF
chmod +x "$TMP/gh"

# shellcheck disable=SC2016
TEST_RELEASE_BODY='Variant: `IPv4-only (default)`' PATH="$TMP:$PATH" \
	"$CHECK" openwrt-v25.12.7 ipv4 >/dev/null ||
	fail "matching IPv4-only release must be accepted"

# shellcheck disable=SC2016
if TEST_RELEASE_BODY='Variant: `IPv4-only (default)`' PATH="$TMP:$PATH" \
	"$CHECK" openwrt-v25.12.7 ipv6 >/dev/null 2>&1; then
	fail "IPv6 build must not replace an existing IPv4-only release"
fi

if TEST_RELEASE_BODY='missing' PATH="$TMP:$PATH" \
	"$CHECK" openwrt-v25.12.7 ipv6 >/dev/null 2>&1; then
	: 
else
	fail "missing release must be accepted"
fi

WORKFLOW="$ROOT/.github/workflows/build.yml"
# shellcheck disable=SC2016
if ! grep -q 'variant=ipv4' "$WORKFLOW" ||
   ! grep -q 'variant=ipv6' "$WORKFLOW" ||
   ! grep -q 'artifact_name=.*\$variant' "$WORKFLOW"; then
	fail "workflow artifact name must include the IPv4/IPv6 variant"
fi

grep -q 'check-release-variant.sh' "$WORKFLOW" ||
	fail "workflow must preflight the existing release variant"

grep -q 'tests/run-tests.sh' "$WORKFLOW" ||
	fail "workflow must run the shell test harness on push"

grep -q 'schedule-maintenance.sh' "$WORKFLOW" ||
	fail "workflow must use the schedule maintenance helper"

echo "PASS: release variant safeguards"
