#!/usr/bin/env bash
# Positive source runs do not demonstrate that a requested invariant is checked.
# Print the actual checked nominal rows from the three marker probes.
set -euo pipefail
cd "$(dirname "$0")/../.."
compiler=${LKJSCRIPT_CENSUS_COMPILER:-target/lkjscript}
out=${LKJSCRIPT_CENSUS_OUT:-target/gap-census}/markers
mkdir -p "$out"

emit_marker() {
    local name=$1 nominal=$2 source=$3
    "$compiler" ir "tests/gap-census/$source" -o "$out/$name.lkjir"
    printf '%s\t' "$name"
    grep -e "^type \"$nominal<" -e "^type \"$nominal\"" "$out/$name.lkjir"
}

emit_marker sealed-owner Even minimal/sealed-owner.lkj
emit_marker generic-seal Vault minimal/generic-seal.lkj
emit_marker must-consume Ticket markers/must-consume.lkj
