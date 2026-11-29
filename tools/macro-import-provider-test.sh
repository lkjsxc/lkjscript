#!/usr/bin/env bash
# Selected providers expose macro imports while ordinary namespace twins remain explicit.
set -euo pipefail
cd "$(dirname "$0")/.."
compiler=
witness=
engines=(native interpreter)
engine_label=native/interpreter
[[ $# -le 2 ]] || exit 2
if [[ ${1:-} == --rust-only ]]; then witness=$(command -v "$2")
else
    compiler=$(realpath "${1:-target/lkjscript}")
    if [[ ${2:-} == --native ]]; then
        engines=(native)
        engine_label=native
    elif [[ -n ${2:-} ]]; then witness=$(command -v "$2"); fi
fi
root=$PWD
parent=${LKJSCRIPT_MACRO_IMPORT_OUTPUT:-$root/target}
mkdir -p "$parent"
work=$(mktemp -d "$parent/macro-import-providers.XXXXXX")
cleanup() {
    local status=$?
    trap - EXIT HUP INT TERM
    if ((status)); then
        for file in "$work"/*.error; do [[ ! -s $file ]] || tail -n 25 "$file" >&2; done
    fi
    if [[ -n ${LKJSCRIPT_MACRO_IMPORT_OUTPUT:-} ]]; then printf 'macro_import_provider_results=%s\n' "$work"
    else rm -rf -- "$work"; fi
    exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
fail() { printf 'macro-import-providers: %s\n' "$*" >&2; exit 1; }
cat > "$work/provider.lkj" <<'LKJ'
#[macro_export] macro_rules! number { () => { 42i32 }; }
#[macro_export] macro_rules! twin { () => { 2i32 }; }
pub fn twin() -> i32 { 40 }
#[macro_export] macro_rules! private_twin { () => { 42i32 }; }
fn private_twin() -> i32 { 7 }
#[macro_export] macro_rules! helper { () => { 42i32 }; }
#[macro_export] macro_rules! outer { () => { helper!() }; }
#[macro_export] macro_rules! qualified { () => { $crate::api::number!() }; }
#[macro_export] macro_rules! private_helper { () => { $crate::restricted::secret!() }; }
pub mod api { pub use crate::number; }
pub mod restricted {
    macro_rules! secret { () => { 42i32 }; }
    pub(crate) use secret;
}
mod hidden { pub use crate::number as through_private; }
pub use hidden::through_private;
LKJ
specimen() {
    local name=$1 expected=$2 class=$3
    cat > "$work/$name.lkj"
    printf '%s\t%s\t%s\n' "$name" "$expected" "$class" >> "$work/cases.tsv"
}
specimen direct 42 value <<'LKJ'
use chosen::number; fn probe() -> i32 { number!() }
LKJ
specimen absolute_group 42 value <<'LKJ'
use ::{chosen::{number as answer}}; fn probe() -> i32 { answer!() }
LKJ
specimen nested_reexport 42 value <<'LKJ'
use chosen::api::{number as answer}; fn probe() -> i32 { answer!() }
LKJ
specimen consumer_reexport 42 value <<'LKJ'
mod facade { pub use chosen::number as answer; }
fn probe() -> i32 { facade::answer!() }
LKJ
specimen grouped_aliases 42 value <<'LKJ'
use chosen::{number as first, api::{number as second}};
fn probe() -> i32 { first!() + second!() - 42 }
LKJ
specimen private_module_reexport 42 value <<'LKJ'
use chosen::through_private; fn probe() -> i32 { through_private!() }
LKJ
specimen provider_glob E_MACRO_PROVIDER boundary <<'LKJ'
use chosen::*;
fn probe() -> i32 { number!() }
LKJ
specimen provider_module_alias E_MACRO_PROVIDER boundary <<'LKJ'
use chosen as renamed;
fn probe() -> i32 { renamed::number!() }
LKJ
specimen public_twin E_MACRO_PROVIDER boundary <<'LKJ'
use chosen::twin; fn probe() -> i32 { twin() + twin!() }
LKJ
specimen public_twin_prelude_alias E_MACRO_PROVIDER boundary <<'LKJ'
use chosen::twin as drop; fn probe() -> i32 { drop() + drop!() }
LKJ
specimen unused_public_twin E_MACRO_PROVIDER boundary <<'LKJ'
use chosen::twin; fn probe() -> i32 { twin!() + 40 }
LKJ
specimen private_twin 42 value <<'LKJ'
use chosen::private_twin; fn probe() -> i32 { private_twin!() }
LKJ
specimen private_twin_prelude_alias 42 value <<'LKJ'
use chosen::private_twin as drop;
fn probe() -> i32 { let value = 42; drop(value); drop!() }
LKJ
specimen macro_only_prelude_alias 42 value <<'LKJ'
use chosen::number as drop;
fn probe() -> i32 { let value = 42; drop(value); drop!() }
LKJ
specimen nested_caller_helpers 42 value <<'LKJ'
use chosen::{outer, helper}; fn probe() -> i32 { outer!() }
LKJ
specimen nested_missing_helper E_UNSUPPORTED_MACRO refuse <<'LKJ'
use chosen::outer; fn probe() -> i32 { outer!() }
LKJ
specimen defining_crate_nested 42 value <<'LKJ'
use chosen::qualified as answer; fn probe() -> i32 { answer!() }
LKJ
specimen private_import E_PRIVACY refuse <<'LKJ'
use chosen::restricted::secret; fn probe() -> i32 { secret!() }
LKJ
specimen private_module E_PRIVACY refuse <<'LKJ'
use chosen::hidden::through_private; fn probe() -> i32 { through_private!() }
LKJ
specimen defining_crate_private E_PRIVACY refuse <<'LKJ'
use chosen::private_helper; fn probe() -> i32 { private_helper!() }
LKJ
routes=0
values=0
refusals=0
boundaries=0
for mode in off on; do
    for inline in 0 64; do
        if [[ -n $compiler ]]; then
            while IFS=$'\t' read -r name expected class; do
                for engine in "${engines[@]}"; do
                    status=0
                    "$compiler" run "$name.lkj" --source-dir "$work" --library-dir "$root/library" \
                        --macro-provider macro_imports:chosen=provider.lkj --entry probe --no-store \
                        --debug-assertions "$mode" --inline-limit "$inline" --engine "$engine" \
                        > "$work/compiler.output" 2> "$work/compiler.error" || status=$?
                    if [[ $class == value ]]; then
                        [[ $status == 0 && $(<"$work/compiler.output") == "$expected" ]] || fail "$name $mode/$inline/$engine value"
                    else
                        [[ $status == 1 ]] && grep -Fq "$expected" "$work/compiler.error" || fail "$name $mode/$inline/$engine refusal"
                    fi
                    routes=$((routes + 1))
                done
            done < "$work/cases.tsv"
        fi
        if [[ -n $witness ]]; then
            level=0
            if [[ $inline == 64 ]]; then level=3; fi
            cp "$work/provider.lkj" "$work/provider.rs"
            "$witness" --edition=2021 -A warnings --crate-name macro_imports --crate-type rlib \
                -C "debug-assertions=$mode" -C "opt-level=$level" "$work/provider.rs" \
                -o "$work/libmacro_imports.rlib" > "$work/rust.output" 2> "$work/rust.error" || fail 'Rust provider'
            while IFS=$'\t' read -r name expected class; do
                cp "$work/$name.lkj" "$work/consumer.rs"
                printf '\nfn main() { println!("{}", probe()); }\n' >> "$work/consumer.rs"
                status=0
                "$witness" --edition=2021 -A warnings --crate-name consumer \
                    -C "debug-assertions=$mode" -C "opt-level=$level" \
                    --extern "chosen=$work/libmacro_imports.rlib" "$work/consumer.rs" -o "$work/rust" \
                    > "$work/rust.output" 2> "$work/rust.error" || status=$?
                if [[ $class == refuse ]]; then
                    [[ $status == 1 ]] || fail "Rust $name refusal"
                    refusals=$((refusals + 1))
                else
                    [[ $status == 0 ]] || fail "Rust $name compile"
                    [[ $("$work/rust") == 42 ]] || fail "Rust $name value"
                    if [[ $class == boundary ]]; then boundaries=$((boundaries + 1))
                    else values=$((values + 1)); fi
                fi
            done < "$work/cases.tsv"
        fi
    done
done
printf 'ok macro-import providers: %s %s routes; Rust %s shared values, %s shared refusals, %s ordinary-provider boundaries\n' \
    "$routes" "$engine_label" "$values" "$refusals" "$boundaries"
