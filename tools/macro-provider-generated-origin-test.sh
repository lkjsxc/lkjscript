#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
compiler=$(realpath "${1:-target/lkjscript}")
mkdir -p target
work=$(mktemp -d "$PWD/target/generated-provider-origins.XXXXXX")
trap 'rm -rf "$work"' EXIT
sh tools/harness-closure.sh tests/fixtures/generated_provider_origins.lkj "$work"
for engine in native interpreter; do
    "$compiler" run main.lkj --source-dir "$work" --library-dir "$PWD/library" --no-store --engine "$engine" > "$work/output"
    result=$(<"$work/output")
    [[ $result == 40 ]] || { printf 'FAIL generated provider origins: %s controls (%s)\n' "$result" "$engine" >&2; exit 1; }
    printf 'ok generated provider origins: 40 controls (%s)\n' "$engine"
done
