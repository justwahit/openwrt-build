#!/bin/sh
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)

for test_script in "$ROOT"/tests/test-*.sh; do
	"$test_script"
done
