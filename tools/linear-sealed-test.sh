#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
compiler=$(realpath "${1:-target/lkjscript}")
fixtures="$PWD/tests/fixtures/linear-sealed"
mkdir -p target
work=$(mktemp -d "$PWD/target/linear-sealed.XXXXXX")
trap 'status=$?; if ((status)); then echo "linear sealed evidence: $work" >&2; else rm -rf -- "$work"; fi' EXIT

refuse() {
    local label=$1 code=$2 reason=$3
    shift 3
    if "$@" >"$work/$label.out" 2>"$work/$label.err"; then
        echo "accepted $label" >&2
        return 1
    fi
    if ! grep -Eq ":[0-9]+:[0-9]+: $code " "$work/$label.err" || ! grep -Fq "$reason" "$work/$label.err"; then
        echo "unexpected diagnostic for $label" >&2
        cat "$work/$label.err" >&2
        return 1
    fi
    grep -E ':[0-9]+:[0-9]+: E_' "$work/$label.err"
}
both() {
    local source=$1
    for engine in native interpreter; do
        "$compiler" run "$source" --no-store --engine "$engine" > "$work/$engine.out"
        cmp "$work/42" "$work/$engine.out"
    done
}
printf '42\n' > "$work/42"

cat > "$work/old-sealed.lkj" <<'LKJ'
#[sealed]
pub struct Owner { value: i64 }
fn main() {}
LKJ
refuse old-sealed E_SEAL "use the sealed declaration modifier" \
    "$compiler" check "$work/old-sealed.lkj" --no-store
cat > "$work/old-must-consume.lkj" <<'LKJ'
#[must_consume]
struct Ticket { data: Box<i64> }
fn main() {}
LKJ
refuse old-must-consume E_OBLIGATION "use the linear declaration modifier" \
    "$compiler" check "$work/old-must-consume.lkj" --no-store

both "$fixtures/vector_facts.lkj"
delivery=tests/fixtures/cancel-delivery/runtime_delivery.lkj
both "$delivery"
echo 'ok linear vector cleanup and 12 runtime delivery cuts on both engines'
sed '/receipts.push(recipient::rollback/i\
                if pending.len() + 1usize == next { drop(ticket); continue; }' "$delivery" > "$work/missing-rollback.lkj"
refuse missing-rollback E_OBLIGATION 'cannot drop recipient::InFlight: live must-consume obligation' \
    "$compiler" check "$work/missing-rollback.lkj" --no-store

for fault in stale_pop other_pop join_pop; do
    "$compiler" ir "$fixtures/$fault.lkj" --no-store -o "$work/$fault-plain.lkjir"
    sed 's/^type "Ticket" struct move/type "Ticket" struct consume/' \
        "$work/$fault-plain.lkjir" > "$work/$fault.lkjir"
    refuse "$fault-raw" E_OBLIGATION 'cannot drop Vec<' \
        "$compiler" check "$work/$fault.lkjir" --no-store
done

"$compiler" ir "$fixtures/vector_facts.lkj" --no-store -o "$work/vector.lkjir"
"$compiler" check "$work/vector.lkjir" --no-store
sed -E '/^fn "settle\$/, /^endfn$/ s/(read [0-9]+) move ([0-9]+ field 0)$/\1 copy \2/' \
    "$work/vector.lkjir" > "$work/scalar-copy.lkjir"
refuse scalar-copy E_OBLIGATION 'cannot drop self: live must-consume obligation' \
    "$compiler" check "$work/scalar-copy.lkjir" --no-store

sed 's/struct consume/struct move/' "$fixtures/captured_queue.lkjir" > "$work/ordinary-capture.lkjir"
"$compiler" check "$work/ordinary-capture.lkjir" --no-store
refuse captured-queue E_OBLIGATION 'a callable cannot capture access to a must-consume owner' \
    "$compiler" check "$fixtures/captured_queue.lkjir" --no-store

sed 's/struct consume/struct move/' "$fixtures/erased_queue.lkjir" > "$work/ordinary-dyn.lkjir"
"$compiler" check "$work/ordinary-dyn.lkjir" --no-store
refuse erased-queue E_OBLIGATION 'must-consume type cannot be erased' \
    "$compiler" check "$fixtures/erased_queue.lkjir" --no-store

umask 077
head -c 32 /dev/urandom > "$work/key"
mkdir "$work/src" "$work/store" "$work/cold-store"
cp "$fixtures/"{owner,app,whole,units}.lkj "$work/src"
common=(units.lkj --source-dir "$work/src" --library-dir library --store-key "$work/key" --stats)
link() {
    local phase=$1 store=$2
    if ! "$compiler" build-units "${common[@]}" --store "$store" --grant out -o "$work/image" > "$work/$phase.log" 2>&1; then
        cat "$work/$phase.log" >&2
        return 1
    fi
    "$work/image" > "$work/native.out"
    cmp "$work/42" "$work/native.out"
    grep '^LKJSCRIPT_UNITS ' "$work/$phase.log"
}
link first "$work/store"
link warm "$work/store"
grep -Fxq 'LKJSCRIPT_UNITS checked=0 reused=2 emitted=0 total=2' "$work/warm.log"
cp "$work/image" "$work/warm-image"
link cold "$work/cold-store"
cmp "$work/image" "$work/warm-image"
"$compiler" run whole.lkj --source-dir "$work/src" --library-dir library --engine interpreter --grant out > "$work/interpret.out"
cmp "$work/42" "$work/interpret.out"

sed -i '/fn identity/a\
    fn discard(self) -> T { self.left }' "$work/src/owner.lkj"
refuse owner-discard E_OBLIGATION 'live must-consume obligation' \
    "$compiler" build-units "${common[@]}" --store "$work/store" --grant out -o "$work/image"
cmp "$work/image" "$work/warm-image"

cp "$fixtures/cross-unit-owner.lkj" "$work/src/owner.lkj"
cp "$fixtures/cross-unit-forge.lkj" "$work/src/app.lkj"
refuse cross-unit-forge E_SEAL 'sealed' \
    "$compiler" build-units "${common[@]}" --store "$work/store" -o "$work/image"
cmp "$work/image" "$work/warm-image"
