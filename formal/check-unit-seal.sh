#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
lean=${LEAN:-lean}
case "$("$lean" --version)" in
    'Lean (version 4.19.0,'*) ;;
    *) echo 'expected Lean 4.19.0' >&2; exit 1 ;;
esac
mkdir -p target
tmp=$(mktemp -d "$PWD/target/unit-seal.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
export LEAN_PATH="$tmp"
fixtures=tests/fixtures/sealed-units

compile() {
    local m=$1 path=$2
    "$lean" -DwarningAsError=true -o "$tmp/$m.olean" "$path" | tee "$tmp/$m.log"
    awk '/depends on axioms:/ {
        sub(/^.*depends on axioms: /,"")
        gsub(/\[|\]|,/, " ")
        for (i=1; i<=NF; ++i) if ($i != "propext" && $i != "Quot.sound") exit 1
    }' "$tmp/$m.log"
}

for m in Scalar Native Input UnitSeal UnitSealRows; do compile "$m" "formal/$m.lean"; done


# Quote the exact cases table as well as every raw file. The checked name
# lookup is driven by those quoted manifest rows, independent of file order.
modules=()
entries=()
for file in "$fixtures"/*.lkjir; do
    stem=${file##*/}
    stem=${stem%.lkjir}
    [[ $stem =~ ^[A-Za-z0-9_]+$ ]] || exit 1
    mod="UnitSealFile_$stem"
    modules+=("$mod")
    entries+=("(\"$stem\", $mod.rows)")
    "$lean" --run formal/QuoteIR.lean "$file" "$tmp/$mod.lean" UnitSealRows "$mod"
    compile "$mod" "$tmp/$mod.lean"
done
"$lean" --run formal/QuoteIR.lean "$fixtures/cases.tsv" "$tmp/UnitSealCases.lean" UnitSealRows UnitSealCases
compile UnitSealCases "$tmp/UnitSealCases.lean"
{
    printf 'import %s\n' UnitSealCases "${modules[@]}"
    echo 'namespace UnitSealCases'
    echo 'def files : List (String × List String) := ['
    (IFS=,; echo "${entries[*]}")
    echo ']'
    echo 'end UnitSealCases'
} > "$tmp/UnitSealFiles.lean"
compile UnitSealFiles "$tmp/UnitSealFiles.lean"
compile UnitSealControls formal/UnitSealControls.lean
echo 'Unit seals: linked access theorem and decoded two-unit controls checked'
