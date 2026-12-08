#!/usr/bin/env bash
# The production ownership checker referees tools/ir-effects.table: the real
# table must agree on every observed operand, and each role mutation below
# must be refused at its own row. Independent of tools/ir-effects.sh.
set -euo pipefail
[[ $# == 1 ]] || { echo "usage: $0 COMPILER" >&2; exit 2; }
compiler=$(realpath "$1")
cd "$(dirname "$0")/.."
mkdir -p target
work=$(mktemp -d "$PWD/target/ir-effects-referee.XXXXXX")
trap 'rm -rf "$work"' EXIT
(cd tools/fixtures/ir-effects && "$compiler" ir roles.lkj --no-store -o "$work/roles.lkjir")
"$compiler" check "$work/roles.lkjir" --no-store
inputs=("$work/roles.lkjir"
    tests/conformance/cells/ir_callable_cell.lkjir
    tests/conformance/ir/drop_if_owned.lkjir
    tests/conformance/ir/enum_alternative_join.lkjir
    tests/conformance/ir/range_full_extent.lkjir
    tests/semantics/values/source_carriers_can_die_after_their_stored_references_are_returned_0.lkjir)
# Every mnemonic whose operands these inputs exercise; immediates-only and
# terminator rows have nothing to observe.
required=array,assign,binary,bind,borrow,call,drop,drop-if,dyn-bind,dyn-call,float,if,int,intrinsic,invoke,read,slice-borrow,struct,tag-test,tag-test-place,text,unary,unit,variant,view-range
referee() {
    LKJSCRIPT_REFEREE_TABLE="$1" LKJSCRIPT_REFEREE_COMPILER="$compiler" LKJSCRIPT_REFEREE_WORK="$2" \
        awk -v required="$required" -f tools/ir-effects-referee.awk "${inputs[@]}"
}
mkdir "$work/real"
referee tools/ir-effects.table "$work/real"

# Mutations reuse the real run's checker observations; only the table differs.
mutation() {
    local name=$1 expression=$2 expected=$3 dir="$work/$1"
    mkdir "$dir"
    sed "$expression" tools/ir-effects.table > "$dir/table"
    if cmp -s "$dir/table" tools/ir-effects.table; then
        echo "mutation $name did not change the table" >&2; exit 1
    fi
    if referee "$dir/table" "$work/real" > "$dir/out" 2> "$dir/err"; then
        echo "mutation $name escaped the ownership referee" >&2; exit 1
    fi
    grep -Fq "$expected" "$dir/err" || { echo "mutation $name refused without $expected" >&2; cat "$dir/err" >&2; exit 1; }
    echo "referee control $name: refused ($(grep -c . "$dir/err") observations)"
}
mutation binary-drop '/^op binary /s/right:use/right:observe/' 'binary right:observe'
mutation borrow-base '/^op borrow /s/place:place-loan/place:place-observe/' 'borrow place:place-observe'
mutation range-base '/^op view-range /s/place:place-loan/place:place-observe/' 'view-range place:place-observe'
mutation slice-base '/^op slice-borrow /s/place:place-loan/place:place-observe/' 'slice-borrow place:place-observe'
mutation int-def '/^op int /s/dst:def/dst:use/' 'int dst:use'
mutation if-condition '/^op if /s/condition:use/condition:observe/' 'if condition:observe'
mutation call-args '/^op call /s/args:uses/args:observe/' 'call args:observe'
mutation read-move '/^op read /s/place:place-move-moving/place:place-observe/' 'read place:place-observe'
mutation assign-source '/^op assign /s/src:use/src:observe/' 'assign src:observe'
mutation drop-place '/^op drop /s/place:place-write/place:place-observe/' 'drop place:place-observe'
mutation tag-test-def '/^op tag-test-place /s/dst:def/dst:observe/' 'tag-test-place dst:observe'
echo "ok ir-effects referee: real table agrees, 11 role mutations refused"
