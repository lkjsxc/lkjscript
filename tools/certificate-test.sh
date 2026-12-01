#!/usr/bin/env bash
# Certificate controls over independently checked document source and unit interfaces.
set -euo pipefail
cd "$(dirname "$0")/.."
compiler=$(realpath "${1:-target/lkjscript}")
library=$PWD/library
mkdir -p target
umask 077
work=$(mktemp -d "$PWD/target/certificate-test.XXXXXX")
trap 'status=$?; if ((status)); then echo "certificate fixture: $work" >&2; else rm -rf "$work"; fi' EXIT
for variant in parent rename widen guard; do
    mkdir "$work/$variant"
    cp examples/document_units/{app,components,whole,units}.lkj "$work/$variant/"
done
# Rename a private function and its uses; no change in public unit interfaces.
sed -i 's/\brevise\b/revise_document/g' "$work/rename/app.lkj"
sed -i '1i // Location-only movement.' "$work/rename/components.lkj"
sed -i 's/authority(stdout_write)/authority(stderr_write, stdout_write)/' "$work/widen/app.lkj" "$work/widen/whole.lkj"
sed -i '/#\[requires(depth <= 8usize)\]/d' "$work/guard/components.lkj"
mkdir "$work/store"
head -c 32 /dev/urandom > "$work/key"
for variant in rename widen guard; do
    "$compiler" certificate whole.lkj --against whole.lkj --source-dir "$work/$variant" \
        --against-source-dir "$work/parent" --library-dir "$library" --against-library-dir "$library" \
        --units units.lkj --against-units units.lkj --store "$work/store" --store-key "$work/key" \
        --limit 100000 --format json >"$work/$variant.json"
    jq -e '.version == 1 and .all_other_instances_identical and .counts.omitted == 0
        and (.counts.parent_instances == (.counts.identical + .counts.modified + .counts.removed))
        and (.counts.candidate_instances == (.counts.identical + .counts.modified + .counts.added))' "$work/$variant.json" >/dev/null
done
jq -e '.counts.by_kind.instance == 0 and .counts.by_kind["unit-interface"] == 0' "$work/rename.json" >/dev/null
jq -e 'any(.changes[]; .kind=="ceiling" and .identity=="ir:app::main" and .before=="declared:stdout_write" and .after=="declared:stderr_write,stdout_write")
    and any(.changes[]; .kind=="unit-interface" and .identity=="app")' "$work/widen.json" >/dev/null
jq -e 'any(.changes[]; .kind=="requires" and (.identity|contains("Component")) and (.before|startswith("clauses=1 ")) and (.after|startswith("clauses=0 ")))
    and any(.changes[]; .kind=="unit-interface" and .identity=="components")' "$work/guard.json" >/dev/null
# Raw IR inputs are rechecked, not trusted just because a dump exists.
for variant in parent widen; do
    "$compiler" ir whole.lkj --source-dir "$work/$variant" --library-dir "$library" --no-store -o "$work/$variant.lkjir"
done
"$compiler" certificate "$work/widen.lkjir" --against "$work/parent.lkjir" --limit 0 --format json > "$work/bounded.json"
jq -e '.counts.by_kind.instance > 0 and .counts.omitted > 0 and (.changes|length)==0 and .all_other_instances_identical and .unit_interfaces=="not-selected"' "$work/bounded.json" >/dev/null
"$compiler" certificate "$work/widen.lkjir" --against "$work/parent.lkjir" > "$work/sample.txt"
cat "$work/sample.txt"
# A malformed input cannot yield a successful-looking certificate.
printf 'lkjscript-ir 1\ninvalid\n' >"$work/invalid.lkjir"
if "$compiler" certificate "$work/invalid.lkjir" --against "$work/parent.lkjir" >"$work/invalid.out" 2>"$work/invalid.err"; then
    echo "invalid checked input admitted" >&2; exit 1
fi
test ! -s "$work/invalid.out"
printf 'ok certificate: rename, widened ceiling, removed guard, unit interfaces, raw IR, bounded output, rejection\n'
