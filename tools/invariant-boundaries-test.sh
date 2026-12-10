#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $# == 1 ]] || { printf 'usage: %s COMPILER\n' "$0" >&2; exit 2; }
compiler=$(realpath "$1")
fixture=$PWD/tests/fixtures/invariant_boundaries.lkj
library=$PWD/library
mkdir -p target
work=$(mktemp -d "$PWD/target/invariant-boundaries.XXXXXX")
trap 'rm -rf -- "$work"' EXIT

"$compiler" ir "$fixture" --library-dir "$library" --no-store -o "$work/lawful.lkjir"
python3 - "$work" <<'PY'
from pathlib import Path
import sys

work = Path(sys.argv[1])
lines = (work / "lawful.lkjir").read_text().splitlines(keepends=True)
functions = [row for row in lines if row.startswith('fn "')]
decoy, = (index for index, row in enumerate(functions) if row.startswith('fn "decoy$'))

# The four rows share the generated guard location. The observer and
# assignment rows at the authored locations deliberately remain in place.
first = next(index for index, row in enumerate(lines) if row.startswith("@0/12:13 borrow "))
second = next(index for index, row in enumerate(lines) if row.startswith("@0/15:13 borrow "))
write = next(index for index, row in enumerate(lines) if row.startswith("@11:13 assign "))
guard = lines[first:first + 4]
assert [row.split()[1] for row in guard] == ["borrow", "call", "call", "drop"]

def save(name, rows):
    (work / f"{name}.lkjir").write_text("".join(rows))

def replace_operand(row, position, operand):
    tokens = row.split()
    tokens[position] = str(operand)
    return " ".join(tokens) + "\n"

save("missing", lines[:second] + lines[second + 4:])
save("wrong-owner", lines[:first] + [replace_operand(guard[0], 4, 1)] + lines[first + 1:])
save("stale", lines[:write] + [replace_operand(guard[0], 4, 0)] + guard[1:]
     + lines[write:first] + lines[first + 4:])
save("decoy", lines[:first + 1] + [replace_operand(guard[1], 3, decoy)] + lines[first + 2:])
PY

mkdir "$work/core"
sh tools/harness-closure.sh tests/fixtures/invariant_binary_verify.lkj "$work/core"
"$compiler" build main.lkj --source-dir "$work/core" --library-dir "$library" --no-store -o "$work/binary"
"$work/binary" 0 < "$work/lawful.lkjir"
for engine in native interpreter; do
    [[ $("$compiler" run "$fixture" --engine "$engine" --library-dir "$library" --no-store) == 60 ]]
    [[ $("$compiler" run "$work/lawful.lkjir" --engine "$engine" --no-store) == 60 ]]
    while read -r name line; do
        if "$compiler" run "$work/$name.lkjir" --engine "$engine" --no-store > "$work/out" 2> "$work/error"; then
            printf 'accepted %s through %s\n' "$name" "$engine" >&2
            exit 1
        fi
        [[ ! -s $work/out ]]
        if ! grep -Fq "$work/$name.lkjir:$line:13: E_CONTRACT " "$work/error"; then
            cat "$work/error" >&2
            exit 1
        fi
    done <<'CASES'
missing 15
wrong-owner 12
stale 12
decoy 12
CASES
done
while read -r name line; do
    "$work/binary" "$line" < "$work/$name.lkjir"
done <<'CASES'
missing 15
wrong-owner 12
stale 12
decoy 12
CASES
printf 'ok invariant boundaries, both engines and binary round trips\n'
