#!/usr/bin/env bash
# D5: ordinary cleanup does not discharge a protocol obligation.
set -euo pipefail
cd "$(dirname "$0")/.."
compiler=$(realpath "${1:-target/lkjscript}")
fixtures=$PWD/tests/fixtures/cancel-delivery
mkdir -p target
work=$(mktemp -d "$PWD/target/cancel-delivery.XXXXXX")
# Keep the evidence on failure for diagnosis; the caller owns retained evidence.
trap 'c=$?; if ((c)); then printf "cancel-delivery evidence: %s\n" "$work" >&2; else rm -rf "$work"; fi' EXIT
record() {
    local label=$1 code=0
    shift
    "$@" > "$work/$label.out" 2> "$work/$label.err" || code=$?
    printf '%s\n' "$code" > "$work/$label.exit"
}
accept() {
    local label=$1
    shift
    record "$label" "$@"
    [[ $(cat "$work/$label.exit") == 0 && ! -s "$work/$label.err" ]]
}
refuse() {
    local label=$1 expected=$2
    shift 2
    record "$label" "$@"
    [[ $(cat "$work/$label.exit") != 0 && ! -s "$work/$label.out" ]]
    grep -Fq 'E_OBLIGATION' "$work/$label.err"
    grep -Fq "$expected" "$work/$label.err"
    cat "$work/$label.err"
}
both() {
    local label=$1 file=$2
    for engine in native interpreter; do
        record "$label-$engine" "$compiler" run "$file" --engine "$engine" --no-store
    done
    for suffix in out err exit; do cmp "$work/$label-native.$suffix" "$work/$label-interpreter.$suffix"; done
}
cat > "$work/good.expected" <<'EXPECTED'
request=41 done=true r1=true r2=true trace=AB eof=true
request=41 done=false r1=false r2=false trace=AR eof=true
EXPECTED
cat > "$work/bad.expected" <<'EXPECTED'
request=41 done=true r1=true r2=true trace=AB eof=true
request=41 done=false r1=true r2=false trace=A eof=true
EXPECTED
accept source-check "$compiler" check "$fixtures/delivery.lkj" --no-store
both source "$fixtures/delivery.lkj"
[[ $(cat "$work/source-native.exit") == 0 && ! -s "$work/source-native.err" ]]
cmp "$work/source-native.out" "$work/good.expected"
cat "$work/source-native.out"
accept ir "$compiler" ir "$fixtures/delivery.lkj" --no-store -o "$work/good.lkjir"
grep -Fq 'type "Pending" struct consume "request"' "$work/good.lkjir"
accept raw-check "$compiler" check "$work/good.lkjir" --no-store
both raw "$work/good.lkjir"
[[ $(cat "$work/raw-native.exit") == 0 && ! -s "$work/raw-native.err" ]]
cmp "$work/raw-native.out" "$work/good.expected"
refuse missing_rollback 'cannot drop Pending: live must-consume obligation' "$compiler" check "$fixtures/missing_rollback.lkj" --no-store
refuse early_return 'cannot drop pending: live must-consume obligation' "$compiler" check "$fixtures/early_return.lkj" --no-store
# Declaration checks apply to unused generics and tuple fields as well. The
# provider and its descendant can still transfer the intact public token.
passes_scalar() {
    local label=$1 file=$2 expected=$3
    both "$label" "$file"
    [[ $(cat "$work/$label-native.exit") == 0 && ! -s "$work/$label-native.err" ]]
    printf '%s\n' "$expected" > "$work/$label.expected"
    cmp "$work/$label.expected" "$work/$label-native.out"
}
fails_at() {
    local label=$1 file=$2 expected=$3
    both "$label" "$file"
    [[ $(cat "$work/$label-native.exit") != 0 && ! -s "$work/$label-native.out" ]]
    grep -Fq -- "$expected" "$work/$label-native.err"
}
passes_scalar private "$fixtures/module_payload.lkj" 41
passes_scalar block "$fixtures/block_payload.lkj" 41
for vis in pub 'pub(crate)' 'pub(super)' 'pub(in crate)'; do
    sed "s/pub(self) request/$vis request/" "$fixtures/module_payload.lkj" > "$work/public.lkj"
    fails_at public "$work/public.lkj" '2:33: E_OBLIGATION must-consume payload Pending.request must be private'
done
sed 's/pub(self)/pub(in self)/' "$fixtures/module_payload.lkj" > "$work/private-region.lkj"
passes_scalar private-region "$work/private-region.lkj" 41
# Validate unused declarations before any function references them.
cat > "$work/unused.lkj" <<'SOURCE'
linear struct Pending(pub i64);
fn main() {}
SOURCE
fails_at unused "$work/unused.lkj" '1:23: E_OBLIGATION must-consume payload Pending.0 must be private'
sed 's/struct Pending(pub i64);/struct Pending<T>(T);/' "$work/unused.lkj" > "$work/unused-generic.lkj"
fails_at unused-generic "$work/unused-generic.lkj" '1:1: E_OBLIGATION must-consume requires a nongeneric declaring owner'
sed 's/super::settle(pending)/{ let request = pending.request; *request }/' "$fixtures/module_payload.lkj" > "$work/child.lkj"
fails_at child "$work/child.lkj" 'E_OBLIGATION only the defining module may access must-consume payload Pending.request'
# A named tuple pattern reaches field access; a plain tuple pattern is
# already refused by nominal type inference. Neither exposes field zero.
cat > "$work/tuple.lkj" <<'SOURCE'
mod provider {
    pub linear struct Pending(Box<i64>);
    impl Pending { pub fn issue() -> Pending { Pending(Box::new(41i64)) } }
    pub fn issue() -> Pending { Pending::issue() }
}
fn main() -> i64 { let provider::Pending(request) = provider::issue(); *request }
SOURCE
fails_at tuple "$work/tuple.lkj" 'E_OBLIGATION only the defining module may access must-consume payload Pending.0'
sed 's/let provider::Pending(request)/let (request,)/' "$work/tuple.lkj" > "$work/positional.lkj"
fails_at positional "$work/positional.lkj" 'E_TYPE type mismatch: expected (_), found provider::Pending'
# On the inline arm the root is an extracted shell. On the other arm the
# root is absent. Each arm transferring the token gives the join one state.
passes_scalar branches "$fixtures/branch_settlement.lkj" 31
sed 's/Pending::compensate(pending)/let request = pending.request; -*request/' "$fixtures/branch_settlement.lkj" > "$work/join.lkj"
fails_at join "$work/join.lkj" 'cannot drop pending: live must-consume obligation'
fails_at borrow "$fixtures/borrow_payload.lkj" '7:25: E_OBLIGATION cannot mutably borrow an obligation payload'
# Raw producers must obey the same rule at the granting borrow.
sed 's/^linear struct /struct /' "$fixtures/borrow_payload.lkj" > "$work/borrow-unmarked.lkj"
accept borrow-ir "$compiler" ir "$work/borrow-unmarked.lkj" --no-store -o "$work/borrow-unmarked.lkjir"
sed 's/type "Pending" struct move/type "Pending" struct consume/' "$work/borrow-unmarked.lkjir" > "$work/borrow-raw.lkjir"
fails_at borrow-raw "$work/borrow-raw.lkjir" '7:25: E_OBLIGATION cannot mutably borrow an obligation payload'
# A shared Cell/RefCell reference can replace the request from another helper.
for case in shared_cell shared_refcell; do
    fails_at "$case" "$fixtures/$case.lkj" '2:25: E_OBLIGATION must-consume payload cannot contain Cell or RefCell'
    sed 's/^linear struct /struct /' "$fixtures/$case.lkj" > "$work/$case-plain.lkj"
    passes_scalar "$case-plain" "$work/$case-plain.lkj" 42
done
# The owner sees Box<dyn Store>, while dispatch reads and updates a hidden
# concrete Slot. Replacing Slot's cell with a scalar leaves the same erased
# declaration. Both marked sources and their independently reflagged IR refuse.
dyn_reason='E_OBLIGATION must-consume payload cannot contain dyn because its concrete storage is erased'
sed -e 's/value: Cell<i64>/value: i64/' -e 's/self.value.set(v);/let _ = v;/' \
    -e 's/self.value.get()/self.value/' -e 's/Cell::new(11i64)/11i64/' \
    "$fixtures/dyn_payload.lkj" > "$work/dyn-scalar.lkj"
for storage in cell scalar; do
    if [[ $storage == cell ]]; then src="$fixtures/dyn_payload.lkj"; value=42
    else src="$work/dyn-scalar.lkj"; value=11; fi
    label="dyn-$storage"
    refuse "$label-check" "8:25: $dyn_reason" "$compiler" check "$src" --no-store
    fails_at "$label" "$src" "8:25: $dyn_reason"
    sed 's/^linear struct /struct /' "$src" > "$work/$label-plain.lkj"
    accept "$label-plain-check" "$compiler" check "$work/$label-plain.lkj" --no-store
    passes_scalar "$label-plain" "$work/$label-plain.lkj" "$value"
    accept "$label-ir" "$compiler" ir "$work/$label-plain.lkj" --no-store -o "$work/$label-plain.lkjir"
    grep -q '^witness owned ' "$work/$label-plain.lkjir"
    accept "$label-plain-ir-check" "$compiler" check "$work/$label-plain.lkjir" --no-store
    passes_scalar "$label-plain-ir" "$work/$label-plain.lkjir" "$value"
    sed 's/type "Pending" struct move/type "Pending" struct consume/' "$work/$label-plain.lkjir" > "$work/$label-raw.lkjir"
    refuse "$label-raw-check" "1:1: $dyn_reason" "$compiler" check "$work/$label-raw.lkjir" --no-store
    fails_at "$label-raw" "$work/$label-raw.lkjir" "1:1: $dyn_reason"
done
# Dynamic dispatch and its cell-bearing witness may coexist elsewhere in an
# image that traffics in a concrete, marked Box<i64> obligation.
sed -e '/^impl Pending/,$d' -e 's/struct Pending { request: Box<dyn Store> }/struct Pending { request: Box<i64> }/' \
    "$fixtures/dyn_payload.lkj" > "$work/dyn-unrelated.lkj"
cat >> "$work/dyn-unrelated.lkj" <<'SOURCE'
impl Pending { fn settle() -> i64 {
    let pending = Pending { request: Box::new(1i64) };
    let slot: Box<dyn Store> = Box::new(Slot { value: Cell::new(11i64) });
    swap_request(&slot);
    let request = pending.request;
    *request + slot.get()
} }
fn main() -> i64 { Pending::settle() }
SOURCE
accept dyn-unrelated-check "$compiler" check "$work/dyn-unrelated.lkj" --no-store
passes_scalar dyn-unrelated "$work/dyn-unrelated.lkj" 43
accept dyn-unrelated-ir "$compiler" ir "$work/dyn-unrelated.lkj" --no-store -o "$work/dyn-unrelated.lkjir"
accept dyn-unrelated-raw-check "$compiler" check "$work/dyn-unrelated.lkjir" --no-store
passes_scalar dyn-unrelated-raw "$work/dyn-unrelated.lkjir" 43
# A cell elsewhere in the program is harmless, including in a program whose
# marked payload type has a Box/Option cycle. A cell in that cycle is refused.
passes_scalar recursive "$fixtures/recursive_payload.lkj" 41
sed -e 's/value: i64/value: Cell<i64>/' -e 's/value: 39i64/value: Cell::new(39i64)/' \
    -e 's/node.value +/node.value.get() +/' "$fixtures/recursive_payload.lkj" > "$work/recursive-cell.lkj"
fails_at recursive-cell "$work/recursive-cell.lkj" '4:25: E_OBLIGATION must-consume payload cannot contain Cell or RefCell'
passes_scalar shared-views "$fixtures/payload_views.lkjir" 41
for projection in slice range; do
    if [[ $projection == slice ]]; then row='@3 slice-borrow 4'; else row='@7 view-range 5'; fi
    sed -e "s/local \"$projection\" 10 let/local \"$projection\" 11 let/" \
        -e "s/$row shared/$row mut/" "$fixtures/payload_views.lkjir" > "$work/mut-$projection.lkjir"
    fails_at "mut-$projection" "$work/mut-$projection.lkjir" 'E_OBLIGATION cannot mutably borrow an obligation payload'
    sed -e 's/struct consume/struct move/' -e '/^seal-members /d' "$work/mut-$projection.lkjir" > "$work/plain-$projection.lkjir"
    passes_scalar "plain-$projection" "$work/plain-$projection.lkjir" 41
done
# An untrusted text producer must not bypass the flag by using ordinary drop.
sed 's/^linear struct /struct /' "$fixtures/missing_rollback.lkj" > "$work/unmarked.lkj"
accept unmarked-ir "$compiler" ir "$work/unmarked.lkj" --no-store -o "$work/unmarked.lkjir"
sed 's/type "Pending" struct move/type "Pending" struct consume/' "$work/unmarked.lkjir" > "$work/forged-drop.lkjir"
refuse raw-drop 'live must-consume obligation' "$compiler" check "$work/forged-drop.lkjir" --no-store
# A handler can intentionally consume the token and still omit rollback.
# This is the behavioral law that neither linearity mechanism proves.
sed 's/r1.rollback(\*request);/drop(request);/' "$fixtures/delivery.lkj" > "$work/false-handler.lkj"
accept false-handler-check "$compiler" check "$work/false-handler.lkj" --no-store
both false-handler "$work/false-handler.lkj"
[[ $(cat "$work/false-handler-native.exit") == 0 && ! -s "$work/false-handler-native.err" ]]
cmp "$work/false-handler-native.out" "$work/bad.expected"
cat "$work/false-handler-native.out"
# Traps bypass cleanup; normal-return obligations do not promise unwind.
accept trap-check "$compiler" check "$fixtures/trap.lkj" --no-store
both trap "$fixtures/trap.lkj"
[[ $(cat "$work/trap-native.exit") == 1 ]]
printf 'A before trap\n' > "$work/trap.expected"
cmp "$work/trap-native.out" "$work/trap.expected"
grep -Fq 'R0016 trap at cancellation cut' "$work/trap-native.err"
cat "$work/trap-native.out" "$work/trap-native.err"
cat > "$work/nested.lkj" <<'SOURCE'
linear struct Pending { request: Box<i64> }
fn main() {
    let pending = Pending { request: Box::new(41i64) };
    let nested = Box::new(pending);
    drop(nested);
}
SOURCE
refuse nested 'must-consume type cannot be nested or borrowed' "$compiler" check "$work/nested.lkj" --no-store
cat > "$work/copy-payload.lkj" <<'SOURCE'
linear struct Pending { request: i64 }
fn main() { let pending = Pending { request: 41i64 }; drop(pending); }
SOURCE
refuse scalar-drop 'live must-consume obligation' "$compiler" check "$work/copy-payload.lkj" --no-store
# Authenticated interface, including binary serialization and a warm reuse.
mkdir -p "$work/units/store" "$work/key"
unit_root=$work/units
unit_key=$(XDG_STATE_HOME="$work/key" sh tools/store-key.sh)
cat > "$unit_root/units.lkj" <<'SOURCE'
const UNITS: &[&str] = &["provider=provider.lkj", "app=app.lkj"];
const DEPENDS: &[&str] = &["app=provider"];
const ENTRY: &str = "app::main";
SOURCE
cat > "$unit_root/provider.lkj" <<'SOURCE'
pub linear struct Pending { request: Box<i64> }
impl Pending {
    pub fn issue(request: i64) -> Pending { Pending { request: Box::new(request) } }
    pub fn settle(pending: Pending) -> i64 { let request = pending.request; *request }
}
pub fn issue(request: i64) -> Pending { Pending::issue(request) }
pub fn settle(pending: Pending) -> i64 { Pending::settle(pending) }
SOURCE
cat > "$unit_root/app.lkj" <<'SOURCE'
pub fn main() {
    let pending = crate::provider::issue(41i64);
    let request = crate::provider::settle(pending);
    assert_eq!(request, 41i64);
}
SOURCE
unit_opts=(units.lkj --source-dir "$unit_root" --store "$unit_root/store" --store-key "$unit_key" --stats)
record units-cold "$compiler" check-units "${unit_opts[@]}"
[[ $(cat "$work/units-cold.exit") == 0 ]]
record units-warm "$compiler" check-units "${unit_opts[@]}"
[[ $(cat "$work/units-warm.exit") == 0 ]]
grep -Fq 'checked=0 reused=2' "$work/units-warm.out"
record units-link "$compiler" build-units "${unit_opts[@]}" -o "$work/linked"
[[ $(cat "$work/units-link.exit") == 0 ]]
accept linked-run "$work/linked"
cp "$work/linked" "$work/linked-good"
cp "$unit_root/app.lkj" "$work/good-app.lkj"
sed 's/let request = crate::provider::settle(pending);/let boxed = pending.request; let request = *boxed;/' "$work/good-app.lkj" > "$unit_root/app.lkj"
refuse unit-extraction 'only the defining module may access must-consume payload Pending.request' \
    "$compiler" build-units "${unit_opts[@]}" -o "$work/linked"
cmp "$work/linked-good" "$work/linked"
sed 's/let request = crate::provider::settle(pending);/drop(pending); let request = 41i64;/' "$work/good-app.lkj" > "$unit_root/app.lkj"
refuse unit-drop 'live must-consume obligation' "$compiler" check-units "${unit_opts[@]}"
printf 'ok D5 must-consume: source/raw IR, both engines, early return, trap, forged handler limit, unit reuse and linked settlement\n'
