#!/usr/bin/env bash
# Source emission, ordinary manifest admission, exact reuse, and a changed by-value ABI.
set -euo pipefail
cd "$(dirname "$0")/.."
compiler=$(realpath "${1:-target/lkjscript}")
mkdir -p target
work=$(mktemp -d "$PWD/target/sealed-source.XXXXXX")
trap 'rm -rf "$work"' EXIT
umask 077
mkdir "$work/src" "$work/store" "$work/fresh" "$work/check-store"
head -c 32 /dev/urandom > "$work/key"
cat > "$work/src/types.lkj" <<'LKJ'
pub struct Private { value: i64 }
#[derive(Clone)] pub struct Derived { value: Vec<i64> }
#[derive(Clone)] #[sealed] pub struct SealedDerived { value: Vec<i64> }
pub struct Mixed { pub value: i64, word: i64 }
pub struct Empty;
pub struct Wrap<T> { value: T }
#[sealed] pub enum Hidden { Ready(i64), Gone }
#[sealed] pub struct Explicit { pub value: i64 }
#[must_consume] pub struct Pending { payload: Vec<i64> }
pub fn probe() -> i64 {
    let x = Wrap { value: 42i64 };
    x.value
}
LKJ
"$compiler" ir types.lkj --source-dir "$work/src" --library-dir library -o "$work/types.lkjir"
grep -Eq '^type "Private" struct move' "$work/types.lkjir"
grep -Eq '^type "Derived" struct move' "$work/types.lkjir"
grep -Eq '^type "SealedDerived" struct sealed move' "$work/types.lkjir"
grep -Eq '^type "Explicit" struct sealed move' "$work/types.lkjir"
grep -Eq '^type "Hidden" enum sealed move' "$work/types.lkjir"
grep -Eq '^type "Pending" struct consume' "$work/types.lkjir"
grep -Eq '^type "Mixed" struct move' "$work/types.lkjir"
grep -Eq '^type "Empty" struct move' "$work/types.lkjir"
grep -Eq '^type "Wrap[^"]*" struct move' "$work/types.lkjir"
# The bounded owned-family rule admits a sealed one-field generic struct.
cat > "$work/src/generic.lkj" <<'LKJ'
#[sealed] pub struct Item<T> { value: T }
pub fn make<T>(value: T) -> Item<T> { Item { value: value } }
pub fn take<T>(value: Item<T>) -> T { value.value }
pub fn main() -> i64 { take(make(42i64)) }
LKJ
"$compiler" check generic.lkj --source-dir "$work/src" --library-dir library
[[ $("$compiler" run generic.lkj --source-dir "$work/src" --library-dir library --engine interpreter) == 42 ]]
# Generic enums remain outside this package rule; preserve that refusal.
cat > "$work/src/generic.lkj" <<'LKJ'
#[sealed] pub enum Item<T> { Full(T) }
pub fn make<T>(value: T) -> Item<T> { Item::Full(value) }
pub fn main() { drop(make(42i64)); }
LKJ
if "$compiler" check generic.lkj --source-dir "$work/src" --library-dir library > "$work/generic.log" 2>&1; then exit 1; fi
grep -q 'E_SEAL.*sealed generic enums' "$work/generic.log"


cat > "$work/src/units.lkj" <<'LKJ'
const UNITS: &[&str] = &["even=even.lkj", "app=app.lkj"];
const DEPENDS: &[&str] = &["app=even"];
const ENTRY: &str = "app::emit";
LKJ
cat > "$work/src/even.lkj" <<'LKJ'
#[sealed] pub struct Even { value: i64 }
pub fn make(value: i64) -> Option<Even> {
    if value % 2 == 0 { Some(Even { value }) } else { None }
}
pub fn half(e: &Even) -> i64 { e.value / 2 }
pub fn value(e: &Even) -> i64 { e.value }
LKJ
cat > "$work/src/app.lkj" <<'LKJ'
use crate::even::{Even, half, make, value};
fn pass(e: Even) -> Even { e }
pub fn main() -> i64 {
    match make(84i64) {
        Some(e) => { let e = pass(e); half(&e) * 2 - value(&e) + 42 }
        None => 0,
    }
}
pub fn emit(mut out: Stdout) {
    let value = main();
    out.write(format!("{value}\n").as_bytes());
}
LKJ
run() {
    local phase=$1 store=$2
    case "$phase" in
        cold|unchanged|same-layout|by-value|changed-layout)
            "$compiler" check-units units.lkj --source-dir "$work/src" --library-dir library \
                --store "$work/check-store" --store-key "$work/key" --stats > "$work/check-$phase.log" 2>&1 || { cat "$work/check-$phase.log" >&2; return 1; }
            printf 'check-only %s ' "$phase"
            grep '^LKJSCRIPT_UNITS ' "$work/check-$phase.log"
            ;;
    esac
    "$compiler" build-units units.lkj --source-dir "$work/src" --library-dir library \
        --store "$store" --store-key "$work/key" --grant out -o "$work/image" --stats > "$work/$phase.log" 2>&1 || { cat "$work/$phase.log" >&2; return 1; }
    [[ $("$work/image") == 42 ]]
    printf '%s ' "$phase"
    grep '^LKJSCRIPT_UNITS ' "$work/$phase.log"
    case "$phase" in
        by-value|changed-layout|changed-layout-cold)
            awk -v phase="$phase" '/^LKJSCRIPT_UNIT_DETAIL name=app / {
                for (i=1; i<=NF; ++i) if ($i ~ /^object_code_bytes=/) print phase, "app", $i
            }' "$work/$phase.log"
            ;;
    esac
}
# Counters distinguish checking a body from materializing its native object.
# Read the per-unit receipt as well: an aggregate hit alone cannot identify the client.
field() {
    awk -v name="name=$2" -v key="$3=" '
        $1 == "LKJSCRIPT_UNIT_DETAIL" && $2 == name {
            for (i=3; i<=NF; ++i) if (index($i, key) == 1) { print substr($i, length(key)+1); found++ }
        }
        END { if (found != 1) exit 1 }
    ' "$work/$1.log"
}
expect() {
    local phase=$1 checked=$2 reused=$3 emitted=$4 disposition=$5
    grep -Fqx "LKJSCRIPT_UNITS checked=$checked reused=$reused emitted=$emitted total=2" "$work/$phase.log" ||
        { cat "$work/$phase.log" >&2; return 1; }
    [[ $(field "$phase" app disposition) == "$disposition" ]]
    if [[ $phase != check-* ]]; then
        [[ $(field "$phase" app object) =~ ^[0-9a-f]{64}$ ]]
        [[ $(field "$phase" app object_key) =~ ^[0-9a-f]{64}$ ]]
        (( $(field "$phase" app object_code_bytes) > 0 ))
    fi
    if [[ $disposition == reused ]]; then
        [[ $(field "$phase" app checked_bodies) == 0 ]]
    else
        (( $(field "$phase" app checked_bodies) > 0 ))
    fi
}
# A check-only store contains both semantic admissions and no native objects.
mkdir "$work/check-then-build"
"$compiler" check-units units.lkj --source-dir "$work/src" --library-dir library \
    --store "$work/check-then-build" --store-key "$work/key" --stats > "$work/check-no-objects.log" 2>&1 ||
    { cat "$work/check-no-objects.log" >&2; exit 1; }
expect check-no-objects 2 0 0 checked
run materialize "$work/check-then-build"
expect materialize 0 2 2 reused
[[ $(field materialize even disposition) == reused ]]
[[ $(field materialize even checked_bodies) == 0 ]]
run cold "$work/store"
expect cold 2 0 2 checked
expect check-cold 2 0 0 checked
run unchanged "$work/store"
expect unchanged 0 2 0 reused
expect check-unchanged 0 2 0 reused
# P3: replace the stored even value with its half, keeping the ABI and client.
cat > "$work/src/even.lkj" <<'LKJ'
#[sealed] pub struct Even { half: i64 }
pub fn make(value: i64) -> Option<Even> {
    if value % 2 == 0 { Some(Even { half: value / 2 }) } else { None }
}
pub fn half(e: &Even) -> i64 { e.half }
pub fn value(e: &Even) -> i64 { e.half * 2 }
LKJ
run same-layout "$work/store"
expect same-layout 1 1 1 reused
expect check-same-layout 1 1 0 reused
[[ $(field cold app object_key) == "$(field same-layout app object_key)" ]]
[[ $(field cold app object) == "$(field same-layout app object)" ]]
[[ $(field cold even object) != "$(field same-layout even object)" ]]
cp "$work/image" "$work/p3-image"
mkdir "$work/p3-fresh"
run same-layout-cold "$work/p3-fresh"
expect same-layout-cold 2 0 2 checked
cmp "$work/p3-image" "$work/image"
# R2-P13's by-value client and both provider representations. The stdout adapter
# makes the linked result observable in a standalone Linux image.
cat > "$work/src/app.lkj" <<'LKJ'
use crate::even::Even;
fn pass(even: Even) -> Even { even }
pub fn main() -> i64 {
    let even = pass(crate::even::make(21i64));
    crate::even::read(&even)
}
pub fn emit(mut out: Stdout) {
    let value = main();
    out.write(format!("{value}\n").as_bytes());
}
LKJ
cat > "$work/src/even.lkj" <<'LKJ'
#[sealed] pub struct Even { value: i64 }
pub fn make(half: i64) -> Even { Even { value: half + half } }
pub fn read(even: &Even) -> i64 { even.value }
LKJ
run by-value "$work/store"
expect by-value 2 0 2 checked
expect check-by-value 2 0 0 checked
cat > "$work/src/even.lkj" <<'LKJ'
#[sealed] pub struct Even { half: i64, spare: i64 }
pub fn make(half: i64) -> Even { Even { half: half, spare: 0i64 } }
pub fn read(even: &Even) -> i64 { even.half + even.half }
LKJ
run changed-layout "$work/store"
expect changed-layout 1 1 2 reused
expect check-changed-layout 1 1 0 reused
[[ $(field changed-layout app object_key) != "$(field by-value app object_key)" ]]
[[ $(field changed-layout app object) != "$(field by-value app object)" ]]
[[ $(field changed-layout app object_code_bytes) != "$(field by-value app object_code_bytes)" ]]
cp "$work/image" "$work/warm-image"
run changed-layout-cold "$work/fresh"
expect changed-layout-cold 2 0 2 checked
for key in object_key object object_code_bytes; do
    [[ $(field changed-layout app "$key") == "$(field changed-layout-cold app "$key")" ]]
done
cmp "$work/warm-image" "$work/image"
# Put the old one-word caller object at the new filename. A valid envelope for
# another native key cannot authorize the stale frame or its relocation table.
old_object=("$work/store"/unit-native-3-*-"$(field by-value app object_key)")
new_object=("$work/store"/unit-native-3-*-"$(field changed-layout app object_key)")
[[ ${#old_object[@]} == 1 && -f ${old_object[0]} && ${#new_object[@]} == 1 && -f ${new_object[0]} ]]
cp "${old_object[0]}" "${new_object[0]}"
run stale-native-object "$work/store"
grep -Eq '^LKJSCRIPT_UNITS .* emitted=1 total=2$' "$work/stale-native-object.log"
[[ $(field stale-native-object app object) == "$(field changed-layout-cold app object)" ]]
cmp "$work/warm-image" "$work/image"
echo 'ok sealed unit source and native layouts'


# An owner's ordinary templates can still be instantiated in the dependent.
# With an explicit seal, a client-emitted instance must use an owner operation.
cat > "$work/src/even.lkj" <<'LKJ'
pub struct Even { value: i64 }
pub fn make(half: i64) -> Even { Even { value: half + half } }
pub fn scaled<T>(even: &Even, _tag: T) -> i64 { even.value }
impl Even {
    pub fn map<F: Fn(i64) -> i64>(&self, f: F) -> i64 { f(self.value) }
}
LKJ
for choice in scaled map; do
    case "$choice" in
        scaled) call='crate::even::scaled(&even, 7u8)' ;;
        map) call='even.map(|word: i64| -> i64 { word })' ;;
    esac
    cat > "$work/src/app.lkj" <<LKJ
pub fn emit(mut out: Stdout) {
    let even = crate::even::make(21i64);
    let value = $call;
    out.write(format!("{value}\n").as_bytes());
}
LKJ
    run "ordinary-$choice" "$work/store"
    sed -i '1s/^/#[sealed] /' "$work/src/even.lkj"
    if "$compiler" check-units units.lkj --source-dir "$work/src" --library-dir library \
        --store "$work/store" --store-key "$work/key" > "$work/refusal.log" 2>&1; then exit 1; fi
    grep -Eq "even.lkj:[0-9]+:[0-9]+: E_SEAL .*generic function .*$choice" "$work/refusal.log" || { cat "$work/refusal.log" >&2; exit 1; }
    sed -i '1s/^#\[sealed\] //' "$work/src/even.lkj"
done
# A generic body can call an owner-defined operation on the sealed value.
cat > "$work/src/even.lkj" <<'LKJ'
#[sealed] pub struct Even { value: i64 }
pub fn make(half: i64) -> Even { Even { value: half + half } }
pub fn value(e: &Even) -> i64 { e.value }
impl Even {
    pub fn map<F: Fn(i64) -> i64>(&self, f: F) -> i64 { f(value(self)) }
}
LKJ
run sealed-template-export "$work/store"

# Demand an owner-only diagnostic even when no consumer instantiates anything.
cat > "$work/src/units.lkj" <<'LKJ'
const UNITS: &[&str] = &["even=even.lkj"];
const DEPENDS: &[&str] = &[];
const ENTRY: &str = "even::main";
LKJ
cat > "$work/src/even.lkj" <<'LKJ'
#[must_consume] pub struct Pending { payload: Vec<i64> }
pub fn finish<T>(token: Pending, _tag: T) -> Vec<i64> { token.payload }
pub fn main() {}
LKJ
if "$compiler" check-units units.lkj --source-dir "$work/src" --library-dir library \
    --store "$work/store" --store-key "$work/key" > "$work/refusal.log" 2>&1; then exit 1; fi
grep -Eq 'even.lkj:2:[0-9]+: E_SEAL .*generic function .*finish' "$work/refusal.log" || { cat "$work/refusal.log" >&2; exit 1; }
echo 'ok ordinary generic owners, opaque generic calls and owner-site diagnostics'
bash tools/opaque-unit-contract-test.sh "$compiler" "${2:-}"
