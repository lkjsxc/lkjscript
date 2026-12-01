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
for variant in parent identical rename widen guard; do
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
for variant in identical rename widen guard; do
    "$compiler" certificate whole.lkj --against whole.lkj --source-dir "$work/$variant" \
        --against-source-dir "$work/parent" --library-dir "$library" --against-library-dir "$library" \
        --units units.lkj --against-units units.lkj --store "$work/store" --store-key "$work/key" \
        --limit 100000 --format json >"$work/$variant.json"
    jq -e '.version == 1 and .all_other_instances_identical and .counts.omitted == 0
        and (.counts.parent_instances == (.counts.identical + .counts.modified + .counts.removed))
        and (.counts.candidate_instances == (.counts.identical + .counts.modified + .counts.added))' "$work/$variant.json" >/dev/null
done
for variant in identical rename; do
    jq -e '.counts.identical == 96 and (.counts.by_kind | all(.[]; . == 0))' "$work/$variant.json" >/dev/null
done
jq -e 'any(.changes[]; .kind=="ceiling" and .identity=="ir:app::main" and .before=="declared:stdout_write" and .after=="declared:stderr_write,stdout_write")
    and ([.changes[] | select(.kind=="unit-interface") | .identity] == ["app"])
    and .counts.identical == 94 and .counts.by_kind == {"instance":2,"authority":1,"ceiling":2,"requires":0,"ensures":0,"signature":0,"unit-interface":1,"layout":0,"type-identity":0,"destructor":0}' "$work/widen.json" >/dev/null
jq -e 'any(.changes[]; .kind=="requires" and (.identity|contains("Component")) and (.before|startswith("clauses=1 ")) and (.after|startswith("clauses=0 ")))
    and ([.changes[] | select(.kind=="unit-interface") | .identity] == ["components"])
    and .counts.identical == 66
    and .counts.by_kind == {"instance":30,"authority":0,"ceiling":0,"requires":7,"ensures":0,"signature":23,"unit-interface":1,"layout":0,"type-identity":24,"destructor":0}
    and all(.changes[] | select(.kind=="requires"); (.before|startswith("clauses=1 ")) and (.after|startswith("clauses=0 ")))' "$work/guard.json" >/dev/null
# Reuse the authenticated interfaces on the second pass; the human form
# has the same leading partition and contains no opaque hashes.
"$compiler" certificate whole.lkj --against whole.lkj --source-dir "$work/widen" \
    --against-source-dir "$work/parent" --library-dir "$library" --against-library-dir "$library" \
    --units units.lkj --against-units units.lkj --store "$work/store" --store-key "$work/key" \
    --limit 100000 >"$work/widen-human.txt"
grep -q '^changes instance=2 authority=1 ceiling=2 ' <(head -n 1 "$work/widen-human.txt")
grep -q '^All other 94 checked instances are identical' <(sed -n '2p' "$work/widen-human.txt")
if grep -Eq '[0-9a-f]{64}' "$work/widen-human.txt"; then echo "human report leaked opaque digest" >&2; exit 1; fi
cat "$work/widen-human.txt"
# Raw IR inputs are rechecked, not trusted just because a dump exists.
for variant in parent widen; do
    "$compiler" ir whole.lkj --source-dir "$work/$variant" --library-dir "$library" --no-store -o "$work/$variant.lkjir"
done
"$compiler" certificate "$work/widen.lkjir" --against "$work/parent.lkjir" --limit 0 --format json > "$work/bounded.json"
jq -e '.counts.by_kind.instance > 0 and .counts.omitted > 0 and (.changes|length)==0 and .all_other_instances_identical and .unit_interfaces=="not-selected"' "$work/bounded.json" >/dev/null
"$compiler" certificate "$work/widen.lkjir" --against "$work/parent.lkjir" > "$work/sample.txt"
cat "$work/sample.txt"
# An unused type with a repeated canonical label is independently admitted
# by the IR checker, but cannot be unambiguously paired in a certificate.
awk '!seen && /^fn / {print "type \"components::DocumentNode\" struct copy"; seen=1} {print}' "$work/parent.lkjir" >"$work/duplicate.lkjir"
"$compiler" check "$work/duplicate.lkjir" >/dev/null
if "$compiler" certificate "$work/duplicate.lkjir" --against "$work/parent.lkjir" --format json >"$work/duplicate.out" 2>"$work/duplicate.err"; then
    echo "duplicate canonical type label admitted by certificate" >&2; exit 1
fi
test ! -s "$work/duplicate.out"
grep -q 'E_CERTIFICATE_IDENTITY duplicate canonical type label' "$work/duplicate.err"
# A malformed input cannot yield a successful-looking certificate.
printf 'lkjscript-ir 1\ninvalid\n' >"$work/invalid.lkjir"
if "$compiler" certificate "$work/invalid.lkjir" --against "$work/parent.lkjir" >"$work/invalid.out" 2>"$work/invalid.err"; then
    echo "invalid checked input admitted" >&2; exit 1
fi
test ! -s "$work/invalid.out"
printf 'ok certificate: rename, widened ceiling, removed guard, unit interfaces, raw IR, bounded output, rejection\n'
