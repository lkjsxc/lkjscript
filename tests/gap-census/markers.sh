#!/usr/bin/env bash
# Positive source runs do not demonstrate that a requested invariant is checked.
# Print the actual checked nominal rows from the three marker probes.
set -euo pipefail
cd "$(dirname "$0")/../.."
compiler=${LKJSCRIPT_CENSUS_COMPILER:-target/lkjscript}
out=${LKJSCRIPT_CENSUS_OUT:-target/gap-census}/markers
mkdir -p "$out"
for item in sealed-owner:Even generic-seal:Vault must-consume:Ticket; do
    name=${item%:*}; nominal=${item#*:}
    "$compiler" ir "tests/gap-census/minimal/$name.lkj" -o "$out/$name.lkjir"
    printf '%s\t' "$name"
    grep -E "^type \"$nominal([<\"])" "$out/$name.lkjir"
done
