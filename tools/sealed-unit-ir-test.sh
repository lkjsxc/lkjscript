#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
compiler=${LKJSCRIPT_BINARY:-target/lkjscript}
mkdir -p target
work=$(mktemp -d "$PWD/target/sealed-unit-ir.XXXXXX")
trap 'rm -rf "$work"' EXIT
"$compiler" build src/sealed_units_main.lkj --source-dir . --library-dir library \
    --runtime-source library/runtime.lkj -o "$work/controls"
while read -r provider client expected; do
    case "$provider" in ''|'#'*) continue ;; esac
    "$work/controls" "$provider" "$client" "$expected"
done < tests/fixtures/sealed-units/cases.tsv

fixtures=tests/fixtures/sealed-units
pair() {
    provider="$fixtures/$1.lkjir"
    client="$fixtures/$2.lkjir"
    "$compiler" check "$client" --unit-provider "$provider"
    test "$("$compiler" run "$client" --unit-provider "$provider" --engine interpreter)" = 42
}
pair even honest
pair obligation honest_discharge
refused() {
    provider="$fixtures/$1.lkjir"
    client="$fixtures/$2.lkjir"
    physical=$(awk -v row="$3" '$0 ~ ("^@" row " ") { print NR; exit }' "$client")
    test -n "$physical"
    if "$compiler" check "$client" --unit-provider "$provider" > "$work/diagnostic" 2>&1; then exit 1; fi
    grep -F "$client:$physical:1: E_SEAL" "$work/diagnostic"
    if "$compiler" run "$client" --unit-provider "$provider" --engine interpreter --unchecked-ir > "$work/diagnostic" 2>&1; then exit 1; fi
    grep -F "$client:$physical: M_SEAL" "$work/diagnostic"
}
refused even foreign_construct 12:11
refused sealed_pair foreign_split 7:1
refused obligation foreign_extract 21:2
pair views whole_view_relay
# A bounded whole-input contract still must establish provenance in the body.
if "$compiler" check "$fixtures/wrong_view_root.lkjir" --unit-provider "$fixtures/views.lkjir" > "$work/wrong-root" 2>&1; then exit 1; fi
grep -F 'E_BORROW' "$work/wrong-root"
# Optimizer re-admission must preserve the definition owning each opening.
member="$fixtures/membership.lkjir"
test "$("$compiler" run "$member" --engine native --inline-limit 64 --no-store)" = 42
test "$("$compiler" run "$member" --engine interpreter --no-store)" = 42
source="$fixtures/members.lkj"
for engine in native interpreter; do
    test "$("$compiler" run "$source" --engine "$engine" --no-store)" = 42
done
cp "$source" "$work/unrelated.lkj"
printf '%s\n' 'struct Stranger;' 'impl Stranger { fn mint() -> Percent { Percent { byte: 250u8 } } }' >> "$work/unrelated.lkj"
if "$compiler" check "$work/unrelated.lkj" --no-store > "$work/diagnostic" 2>&1; then exit 1; fi
grep -E 'unrelated.lkj:[0-9]+:[0-9]+: E_SEAL .*member of Percent.*mint' "$work/diagnostic"
cp "$source" "$work/reversed.lkj"
printf '%s\n' 'impl Record { fn spike() -> Percent { Percent { byte: 250u8 } } }' >> "$work/reversed.lkj"
if "$compiler" check "$work/reversed.lkj" --no-store > "$work/diagnostic" 2>&1; then exit 1; fi
grep -E 'reversed.lkj:[0-9]+:[0-9]+: E_SEAL .*member of Percent.*spike' "$work/diagnostic"
for action in mint shred; do
    file="$work/$action.lkj"
    printf '%s\n' 'linear struct Ticket { id: i64 }' 'fn main() {}' > "$file"
    case "$action" in
        mint) echo 'fn mint() -> Ticket { Ticket { id: 42i64 } }' >> "$file" ;;
        shred) echo 'fn shred(ticket: Ticket) -> i64 { let Ticket { id } = ticket; id }' >> "$file" ;;
    esac
    if "$compiler" check "$file" --no-store > "$work/diagnostic" 2>&1; then exit 1; fi
    grep -E "$action.lkj:3:[0-9]+: E_SEAL .*member of Ticket.*$action" "$work/diagnostic"
done
