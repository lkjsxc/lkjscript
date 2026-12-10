#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $# == 1 ]] || { printf 'usage: %s COMPILER\n' "$0" >&2; exit 2; }
compiler=$(realpath "$1")
library=$PWD/library
mkdir -p target
work=$(mktemp -d "$PWD/target/invariant-reader.XXXXXX")
trap 'rm -rf -- "$work"' EXIT

reader=$PWD/tests/fixtures/invariant_reader.lkj
"$compiler" ir "$reader" --library-dir "$library" --no-store -o "$work/reader.lkjir"
"$compiler" residual "$work/reader.lkjir" --entry main --no-store -o "$work/reader.residual"
"$compiler" residual "$work/reader.lkjir" --entry peek --no-store -o "$work/peek.residual"
python3 - "$work" <<'PY'
from pathlib import Path
import sys

work = Path(sys.argv[1])
bodies = []
for row in (work / "reader.lkjir").read_text().splitlines():
    if row.startswith('fn "'):
        bodies.append([])
    elif row.startswith("@"):
        bodies[-1].append(row.split()[1])

def require_site(report, line, operation, kind, disposition):
    matches = []
    for row in (work / report).read_text().splitlines():
        fields = row.split("\t")
        if fields[0] != "site" or fields[3:5] != [kind, disposition] or int(fields[6]) != line:
            continue
        function, site = map(int, fields[1:3])
        matches.append(bodies[function][site])
    assert matches == [operation], (report, line, kind, disposition, matches)

require_site("reader.residual", 14, "read", "index-bounds", "discharged")
require_site("reader.residual", 15, "binary", "checked-arithmetic", "discharged")
require_site("peek.residual", 19, "read", "index-bounds", "residual")
PY
for engine in native interpreter; do
    [[ $("$compiler" run "$work/reader.lkjir" --engine "$engine" --no-store) == 42 ]]
done
"$compiler" build "$reader" --library-dir "$library" --no-store -o "$work/reader-source"
"$compiler" build "$work/reader.lkjir" --no-store -o "$work/reader-ir"
cmp "$work/reader-source" "$work/reader-ir"
printf 'ok Reader sites, both engines and identical native bytes\n'
