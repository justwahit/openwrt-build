#!/bin/sh
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
SCRIPT="$ROOT/scripts/schedule-maintenance.sh"

fail() {
	echo "FAIL: $*" >&2
	exit 1
}

[ -x "$SCRIPT" ] || fail "scripts/schedule-maintenance.sh must exist and be executable"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM

# Fresh heartbeat is preserved.
printf '%s\n' "$(date -u -d '2026-12-26T18:00:00Z' +%Y-%m-%dT%H:%M:%SZ)" >"$TMP/last-check"
HEARTBEAT_FILE="$TMP/last-check" NOW_EPOCH=1766779200 \
	"$SCRIPT" heartbeat >/dev/null ||
	fail "fresh heartbeat should succeed"

# Stale heartbeat is updated when an explicit now is provided.
printf '%s\n' '2025-01-01T00:00:00Z' >"$TMP/last-check"
if HEARTBEAT_FILE="$TMP/last-check" NOW_EPOCH=1766779200 NOW_TEXT='2026-12-26T18:00:00Z' \
	"$SCRIPT" heartbeat | grep -q 'heartbeat updated'; then
	:
else
	fail "stale heartbeat should be updated"
fi
grep -q '2026-12-26T18:00:00Z' "$TMP/last-check" ||
	fail "heartbeat file should contain the supplied update time"

# Cleanup keeps the current run and sends delete calls only for completed runs.
cat >"$TMP/gh" <<'EOF'
#!/bin/sh
set -eu
if [ "$1" = "api" ] && [ "$2" = "--paginate" ]; then
	printf '100\n200\n'
	exit 0
fi
if [ "$1" = "api" ] && [ "$2" = "-X" ] && [ "$3" = "DELETE" ]; then
	printf '%s\n' "$4" >>"${GH_CALLS:?}"
	exit 0
fi
exit 2
EOF
chmod +x "$TMP/gh"
GH_CALLS="$TMP/calls" RUN_ID=200 REPOSITORY=justwahit/openwrt-build \
	PATH="$TMP:$PATH" "$SCRIPT" cleanup >/dev/null
grep -q 'repos/justwahit/openwrt-build/actions/runs/100' "$TMP/calls" ||
	fail "cleanup should delete a completed old run"
if grep -q '/runs/200' "$TMP/calls" || grep -q '/runs/300' "$TMP/calls"; then
	fail "cleanup should exclude the current run and non-completed runs"
fi

echo "PASS: schedule maintenance"
