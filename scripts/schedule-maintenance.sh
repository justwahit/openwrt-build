#!/bin/sh
set -eu

mode=${1:-}
heartbeat_file=${HEARTBEAT_FILE:-.github/last-schedule-check}

heartbeat() {
	last_epoch=0
	if [ -f "$heartbeat_file" ]; then
		recorded=$(head -n 1 "$heartbeat_file" || true)
		last_epoch=$(date -u -d "$recorded" +%s 2>/dev/null || echo 0)
	fi

	now_epoch=${NOW_EPOCH:-$(date -u +%s)}
	now_text=${NOW_TEXT:-$(date -u +%Y-%m-%dT%H:%M:%SZ)}
	age=$((now_epoch - last_epoch))

	if [ "$last_epoch" -gt 0 ] && [ "$age" -le 4320000 ]; then
		echo "Schedule heartbeat is fresh; nothing to update."
		exit 0
	fi

	mkdir -p "$(dirname -- "$heartbeat_file")"
	printf '%s\n' "$now_text" >"$heartbeat_file"
	echo "Schedule heartbeat updated keeps the schedule active."
}

cleanup() {
	repository=${REPOSITORY:?REPOSITORY is required}
	run_id=${RUN_ID:?RUN_ID is required}

	ids=$(gh api --paginate \
		"repos/$repository/actions/workflows/build.yml/runs?per_page=100&status=completed" \
		--jq '.workflow_runs[].id')

	for id in $ids; do
		if [ "$id" = "$run_id" ]; then
			continue
		fi
		echo "Deleting old workflow run $id"
		gh api -X DELETE "repos/$repository/actions/runs/$id" ||
			echo "::warning::Could not delete workflow run $id" >&2
	done
}

case "$mode" in
	heartbeat) heartbeat ;;
	cleanup) cleanup ;;
	*)
		echo "Usage: $0 <heartbeat|cleanup>" >&2
		exit 2
		;;
esac
