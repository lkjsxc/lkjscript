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

payload="$fixtures/payload-push.lkjir"
"$compiler" check "$payload" --no-store
both "$payload"
payload_reason='a linear owner loan only allows a direct payload borrow consumed by Vec::push'
payload_refuse() {
    local label=$1
    sed 's/^type "Batch" struct consume /type "Batch" struct sealed move /' \
        "$work/$label.lkjir" > "$work/$label-ordinary.lkjir"
    "$compiler" check "$work/$label-ordinary.lkjir" --no-store
    refuse "$label" E_OBLIGATION "$payload_reason" "$compiler" check "$work/$label.lkjir" --no-store
    grep -q ':20:9: E_OBLIGATION ' "$work/$label.err"
}
sed -e 's/^@21:9 .*/@21:9 intrinsic 7 "replace" 2 8/' \
    -e 's/^@23:5 .*/@23:5 drop 7\n@23:6 unit 3/' "$payload" > "$work/replace-payload.lkjir"
payload_refuse replace-payload
sed -e 's/^@21:9 .*/@21:9 intrinsic 3 "vec_push" 5 1/' \
    -e 's/^@22:5 .*/@22:5 intrinsic 7 "replace" 2 8/' \
    -e 's/^@23:5 .*/@23:5 drop 7/' "$payload" > "$work/wrong-push-receiver.lkjir"
payload_refuse wrong-push-receiver
sed 's/^@21:9 .*/@21:9 call 3 1 2 1/' "$payload" > "$work/forward-payload.lkjir"
payload_refuse forward-payload
sed '/^@21:9 /c\
@21:8 if 6\n@21:9 intrinsic 3 "vec_push" 2 1\n@21:10 else\n@21:11 drop 2\n@21:12 unit 3\n@21:13 end' "$payload" > "$work/branch-between-payload-and-push.lkjir"
payload_refuse branch-between-payload-and-push
sed -e '/^@20:9 /i @20:5 trap "dormant row"' \
    -e 's/^@21:9 .*/@21:9 call 3 1 2 1/' "$payload" > "$work/dormant-payload-loan.lkjir"
payload_refuse dormant-payload-loan

loans=tests/conformance/linear_loans
sed -e 's/^linear struct/sealed struct/' -e '/^fn main()/,$d' "$loans/exchange_payload.lkj" > "$work/ordinary-exchange.lkj"
cat >> "$work/ordinary-exchange.lkj" <<'LKJ'
impl Batch {
    fn demo() -> i64 {
        let mut batch = Batch { entries: vec![19i64] };
        let mut other = vec![23i64];
        batch.exchange(&mut other);
        let Batch { entries } = batch;
        entries[0usize] * 100i64 + other[0usize]
    }
}
pub fn probe() -> i64 { Batch::demo() }
LKJ
printf '2319\n' > "$work/2319"
for engine in native interpreter; do
    "$compiler" run "$work/ordinary-exchange.lkj" --engine "$engine" --no-store > "$work/$engine.out"
    cmp "$work/2319" "$work/$engine.out"
done
"$compiler" ir "$work/ordinary-exchange.lkj" --no-store -o "$work/ordinary-exchange.lkjir"
sed 's/^type "Batch" struct sealed move /type "Batch" struct consume /' \
    "$work/ordinary-exchange.lkjir" > "$work/exchange-payload-raw.lkjir"
refuse exchange-payload-raw E_OBLIGATION "$payload_reason" \
    "$compiler" check "$work/exchange-payload-raw.lkjir" --no-store
grep -Fq ':5:37: E_OBLIGATION ' "$work/exchange-payload-raw.err"

for case in move_payload:4:48 copy_payload:4:34 drop_payload:4:34 exchange_payload:5:37 leak_payload:4:43; do
    name=${case%%:*}
    site=${case#*:}
    refuse "$name" E_OBLIGATION "$payload_reason" "$compiler" check "$loans/$name.lkj" --no-store
    grep -Fq ":$site: E_OBLIGATION " "$work/$name.err"
done
refuse return-owner-loan E_OBLIGATION 'a linear owner loan cannot be returned' \
    "$compiler" check "$loans/return_owner_loan.lkj" --no-store
refuse discharge-while-borrowed E_BORROW 'batch conflicts with exclusive borrow held by loan' \
    "$compiler" check "$loans/discharge_while_borrowed.lkj" --no-store
grep -Fq ':11:5: E_BORROW ' "$work/discharge-while-borrowed.err"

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
