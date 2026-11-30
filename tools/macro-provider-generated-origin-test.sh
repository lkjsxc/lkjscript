#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
compiler=$(realpath "${1:-target/lkjscript}")
mkdir -p target
work=$(mktemp -d "$PWD/target/generated-provider-origins.XXXXXX")
trap 'rm -rf "$work"' EXIT
for module in ast diagnostic ir names syntax resolve source; do cp "src/$module.lkj" "$work/"; done
cp -R src/ast src/syntax src/resolve src/source "$work/"
cp tests/fixtures/generated_provider_origins.lkj "$work/main.lkj"
for engine in native interpreter; do
    "$compiler" run main.lkj --source-dir "$work" --library-dir "$PWD/library" --no-store --engine "$engine" > "$work/output"
    result=$(<"$work/output")
    [[ $result == 40 ]] || { printf 'FAIL generated provider origins: %s controls (%s)\n' "$result" "$engine" >&2; exit 1; }
    printf 'ok generated provider origins: 40 controls (%s)\n' "$engine"
done
