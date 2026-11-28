#!/usr/bin/env bash
# Generated sources are explicit provider inputs; Rust witnesses source behavior,
# not the compiler's selection policy or authenticated replay boundary.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
compiler=
witness=
if [[ ${1:-} == --rust-only ]]; then witness=$(command -v "$2")
else
    compiler=$(realpath "${1:-target/lkjscript}")
    if [[ -n ${2:-} ]]; then witness=$(command -v "$2"); fi
fi
parent=${LKJSCRIPT_MACRO_GENERATED_OUTPUT:-$root/target}
mkdir -p "$parent"
work=$(mktemp -d "$parent/macro-generated.XXXXXX")
cleanup() {
    local status=$?
    trap - EXIT HUP INT TERM
    if ((status)); then
        for file in compiler.error rust.error; do [[ ! -s $work/$file ]] || tail -n 30 "$work/$file" >&2; done
    fi
    if [[ -n ${LKJSCRIPT_MACRO_GENERATED_OUTPUT:-} ]]; then printf 'macro_generated_results=%s\n' "$work"
    else rm -rf -- "$work"; fi
    exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' HUP TERM
fail() { printf 'macro-generated: %s\n' "$*" >&2; exit 1; }
specimen() {
    local name=$1 expected=$2 class=$3 profile=${4:-normal}
    mkdir -p "$work/$name/out"
    cat > "$work/$name/provider.lkj"
    printf 'fn probe() -> i32 { front::answer!() }\n' > "$work/$name/main.lkj"
    printf '#[macro_export] macro_rules! answer { () => { 42i32 }; }\n' > "$work/$name/out/generated.rs"
    printf '%s\t%s\t%s\t%s\n' "$name" "$expected" "$class" "$profile" >> "$work/cases.tsv"
}
generated() { cat > "$work/$1/out/${2:-generated.rs}"; }
consumer() { cat > "$work/$1/main.lkj"; }

specimen literal 42 value <<'LKJ'
include!("out/generated.rs");
LKJ
specimen env_concat 42 value <<'LKJ'
include!(concat!(env!("OUT_DIR"), "/generated.rs"));
LKJ
specimen recursive_concat 42 value <<'LKJ'
include!(concat!(concat!(env!("OUT_DIR"), '/'), concat!("generated", ".rs")));
LKJ
specimen env_message 42 value <<'LKJ'
include!(concat!(env!("OUT_DIR", "select generated sources"), "/generated.rs"));
LKJ
specimen direct_env 42 value directenv <<'LKJ'
include!(env!("GENERATED_FILE"));
LKJ
specimen mixed_delimiters 42 value <<'LKJ'
include! { concat![env!{"OUT_DIR"}, '/', "generated.rs"] }
LKJ
specimen empty_env 42 value emptyenv <<'LKJ'
include!(concat!(env!("PREFIX"), "out/generated.rs"));
LKJ
specimen raw_literals 42 value <<'LKJ'
include!(concat!(env!(r#"OUT_DIR"#), r#"/generated.rs"#));
LKJ
specimen lexical_path 42 value <<'LKJ'
include!("out/../out/generated.rs");
LKJ
specimen parent_helper 42 value <<'LKJ'
macro_rules! helper { () => { 42i32 }; }
include!("out/generated.rs");
LKJ
generated parent_helper <<'LKJ'
pub fn value() -> i32 { helper!() }
#[macro_export] macro_rules! answer { () => { $crate::value() }; }
LKJ
specimen child_helper 42 value <<'LKJ'
include!("out/generated.rs");
pub fn value() -> i32 { helper!() }
#[macro_export] macro_rules! answer { () => { $crate::value() }; }
LKJ
generated child_helper <<'LKJ'
macro_rules! helper { () => { 42i32 }; }
LKJ
specimen helper_before E_UNSUPPORTED_MACRO refuse <<'LKJ'
pub fn value() -> i32 { helper!() }
include!("out/generated.rs");
#[macro_export] macro_rules! answer { () => { $crate::value() }; }
LKJ
generated helper_before <<'LKJ'
macro_rules! helper { () => { 42i32 }; }
LKJ
specimen sibling 42 value sibling <<'LKJ'
include!("out/first.rs");
include!("out/generated.rs");
LKJ
generated sibling first.rs <<'LKJ'
macro_rules! helper { () => { 21i32 }; }
LKJ
generated sibling <<'LKJ'
pub fn value() -> i32 { helper!() + helper!() }
#[macro_export] macro_rules! answer { () => { $crate::value() }; }
LKJ
specimen repeated 42 value <<'LKJ'
pub mod first { include!("out/generated.rs"); }
pub mod second { include!("out/generated.rs"); }
#[macro_export] macro_rules! answer { () => { $crate::first::value() + $crate::second::value() - 42i32 }; }
LKJ
generated repeated <<'LKJ'
macro_rules! helper { () => { 42i32 }; }
pub fn value() -> i32 { helper!() }
LKJ
specimen shadowing 42 value <<'LKJ'
include!("out/generated.rs");
pub fn first() -> i32 { helper!() }
macro_rules! helper { () => { 22i32 }; }
pub fn second() -> i32 { helper!() }
#[macro_export] macro_rules! answer { () => { $crate::first() + $crate::second() }; }
LKJ
generated shadowing <<'LKJ'
macro_rules! helper { () => { 20i32 }; }
LKJ
specimen nested 42 value nested <<'LKJ'
include!("out/generated.rs");
LKJ
generated nested <<'LKJ'
include!("nested/tokens.rs");
pub fn value() -> i32 { helper!() }
#[macro_export] macro_rules! answer { () => { $crate::value() }; }
LKJ
mkdir "$work/nested/out/nested"
cat > "$work/nested/out/nested/tokens.rs" <<'LKJ'
macro_rules! helper { () => { 42i32 }; }
LKJ
specimen inline_module 42 value <<'LKJ'
pub mod inside { include!("out/generated.rs"); }
LKJ
generated inline_module <<'LKJ'
pub fn value() -> i32 { 42 }
#[macro_export] macro_rules! answer { () => { $crate::inside::value() }; }
LKJ
specimen defining_crate 42 value <<'LKJ'
pub fn value() -> i32 { 40 }
include!("out/generated.rs");
LKJ
generated defining_crate <<'LKJ'
#[macro_export] macro_rules! answer { () => { $crate::value() + 2i32 }; }
LKJ
consumer defining_crate <<'LKJ'
fn value() -> i32 { 7 }
fn probe() -> i32 { front::answer!() }
LKJ
specimen caller_helper 42 value <<'LKJ'
macro_rules! helper { () => { 7i32 }; }
include!("out/generated.rs");
LKJ
generated caller_helper <<'LKJ'
#[macro_export] macro_rules! answer { () => { helper!() }; }
LKJ
consumer caller_helper <<'LKJ'
macro_rules! helper { () => { 42i32 }; }
fn probe() -> i32 { front::answer!() }
LKJ
specimen source_context 42 value <<'LKJ'
include!("out/generated.rs");
LKJ
printf 'pub fn context() -> i32 { if file!() == "%s/out/generated.rs" && line!() == 1u32 && module_path!() == "atoms" { 42 } else { 7 } }\n' \
    "$work/source_context" > "$work/source_context/out/generated.rs"
cat >> "$work/source_context/out/generated.rs" <<'LKJ'
#[macro_export] macro_rules! answer { () => { $crate::context() }; }
LKJ
specimen cfg_inactive 42 value inactive <<'LKJ'
#[cfg(any())] include!(env!("UNSELECTED_GENERATED_FILE"));
#[macro_export] macro_rules! answer { () => { 42i32 }; }
LKJ
specimen custom_include 42 value inactive <<'LKJ'
macro_rules! include { ($path:literal) => { pub fn value() -> i32 { 42 } }; }
include!("not-selected.rs");
#[macro_export] macro_rules! answer { () => { $crate::value() }; }
LKJ
specimen reexport 42 value reexport <<'LKJ'
pub fn value() -> i32 { 42 }
include!("out/generated.rs");
LKJ
generated reexport <<'LKJ'
#[macro_export] macro_rules! answer { () => { $crate::value() }; }
LKJ
cat > "$work/reexport/facade.lkj" <<'LKJ'
pub fn value() -> i32 { 7 }
pub use dep::answer;
LKJ
consumer reexport <<'LKJ'
fn value() -> i32 { 13 }
fn probe() -> i32 { facade::answer!() }
LKJ

# Rust accepts these sources when passed ordinary source/environment inputs;
# lkjscript additionally requires the explicit per-owner selection policy.
specimen missing_selection E_INCLUDE_SELECTION boundary missing_selection <<'LKJ'
include!("out/generated.rs");
LKJ
specimen wrong_selection E_INCLUDE_SELECTION boundary wrong_selection <<'LKJ'
include!("out/generated.rs");
LKJ
printf '// A different selected source does not authorize generated.rs.\n' > "$work/wrong_selection/out/wrong.rs"
specimen outside_provider E_INCLUDE_SELECTION boundary outside <<'LKJ'
#[macro_export] macro_rules! unused { () => { 7i32 }; }
LKJ
consumer outside_provider <<'LKJ'
include!("out/consumer.rs");
LKJ
generated outside_provider consumer.rs <<'LKJ'
fn probe() -> i32 { 42 }
LKJ
specimen external_module E_INCLUDE_MODULE boundary <<'LKJ'
include!("out/generated.rs");
LKJ
generated external_module <<'LKJ'
pub mod child;
#[macro_export] macro_rules! answer { () => { $crate::child::value() }; }
LKJ
generated external_module child.rs <<'LKJ'
pub fn value() -> i32 { 42 }
LKJ
specimen generated_include E_UNSUPPORTED_MACRO boundary <<'LKJ'
macro_rules! load { () => { include!("out/generated.rs"); }; }
load!();
LKJ
specimen expression_include E_UNSUPPORTED_MACRO boundary expression <<'LKJ'
pub fn value() -> i32 { include!("out/expression.rs") }
#[macro_export] macro_rules! answer { () => { $crate::value() }; }
LKJ
generated expression_include expression.rs <<'LKJ'
42i32
LKJ

specimen missing_env E_INCLUDE_ENV refuse noenv <<'LKJ'
include!(concat!(env!("OUT_DIR"), "/generated.rs"));
LKJ
specimen owner_env E_INCLUDE_ENV refuse otherenv <<'LKJ'
include!(concat!(env!("OUT_DIR"), "/generated.rs"));
LKJ
printf '#[macro_export] macro_rules! unused { () => { 7i32 }; }\n' > "$work/owner_env/other.lkj"
specimen missing_file E_INCLUDE_MISSING refuse <<'LKJ'
include!("out/generated.rs");
LKJ
rm "$work/missing_file/out/generated.rs"
specimen malformed_path E_INCLUDE_PATH refuse <<'LKJ'
include!(42);
LKJ
specimen malformed_env E_INCLUDE_PATH refuse <<'LKJ'
include!(env!(42));
LKJ
specimen malformed_concat E_INCLUDE_PATH refuse <<'LKJ'
include!(concat!("out/", missing!()));
LKJ
specimen extra_env_argument E_INCLUDE_PATH refuse <<'LKJ'
include!(env!("OUT_DIR", "missing", "extra"));
LKJ
specimen syntax_error E_PARSE refuse <<'LKJ'
include!("out/generated.rs");
LKJ
generated syntax_error <<'LKJ'
pub fn broken( -> i32 { 42 }
LKJ
specimen private_defining E_PRIVACY refuse <<'LKJ'
fn secret() -> i32 { 42 }
include!("out/generated.rs");
LKJ
generated private_defining <<'LKJ'
#[macro_export] macro_rules! answer { () => { $crate::secret() }; }
LKJ

specimen authored_include_ambiguous E_NAME refuse <<'LKJ'
macro_rules! helper { () => { 7i32 }; }
include!("out/generated.rs");
pub fn value() -> i32 { helper!() }
#[macro_export] macro_rules! answer { () => { $crate::value() }; }
LKJ
generated authored_include_ambiguous <<'LKJ'
macro_rules! helper { () => { 42i32 }; }
LKJ
specimen repeated_ambiguous E_NAME refuse <<'LKJ'
include!("out/generated.rs");
include!("out/generated.rs");
pub fn value() -> i32 { helper!() }
#[macro_export] macro_rules! answer { () => { $crate::value() }; }
LKJ
generated repeated_ambiguous <<'LKJ'
macro_rules! helper { () => { 42i32 }; }
LKJ
specimen sibling_ambiguous E_NAME refuse sibling <<'LKJ'
include!("out/first.rs");
include!("out/generated.rs");
pub fn value() -> i32 { helper!() }
#[macro_export] macro_rules! answer { () => { $crate::value() }; }
LKJ
generated sibling_ambiguous first.rs <<'LKJ'
macro_rules! helper { () => { 7i32 }; }
LKJ
generated sibling_ambiguous <<'LKJ'
macro_rules! helper { () => { 42i32 }; }
LKJ
specimen nested_ambiguous E_NAME refuse nested <<'LKJ'
include!("out/generated.rs");
LKJ
generated nested_ambiguous <<'LKJ'
macro_rules! helper { () => { 7i32 }; }
include!("nested/tokens.rs");
pub fn value() -> i32 { helper!() }
#[macro_export] macro_rules! answer { () => { $crate::value() }; }
LKJ
mkdir "$work/nested_ambiguous/out/nested"
cat > "$work/nested_ambiguous/out/nested/tokens.rs" <<'LKJ'
macro_rules! helper { () => { 42i32 }; }
LKJ
specimen same_expansion_shadow 42 value <<'LKJ'
macro_rules! helper { () => { 7i32 }; }
include!("out/generated.rs");
LKJ
generated same_expansion_shadow <<'LKJ'
macro_rules! helper { () => { 42i32 }; }
pub fn value() -> i32 { helper!() }
#[macro_export] macro_rules! answer { () => { $crate::value() }; }
LKJ
specimen nested_inside_shadow 42 value nested <<'LKJ'
include!("out/generated.rs");
LKJ
generated nested_inside_shadow <<'LKJ'
macro_rules! helper { () => { 7i32 }; }
include!("nested/tokens.rs");
#[macro_export] macro_rules! answer { () => { $crate::value() }; }
LKJ
mkdir "$work/nested_inside_shadow/out/nested"
cat > "$work/nested_inside_shadow/out/nested/tokens.rs" <<'LKJ'
macro_rules! helper { () => { 42i32 }; }
pub fn value() -> i32 { helper!() }
LKJ

specimen raw_builtins 42 value <<'LKJ'
include!(r#concat!(r#env!("OUT_DIR"), "/generated.rs"));
LKJ
specimen custom_env_path E_INCLUDE_PATH boundary <<'LKJ'
macro_rules! env { ($name:literal) => { "out" }; }
include!(concat!(env!("OUT_DIR"), "/generated.rs"));
LKJ

specimen late_include_binding E_INCLUDE_SELECTION refuse <<'LKJ'
#[macro_export] macro_rules! replacement { ($file:literal) => { pub fn value() -> i32 { 7 } }; }
macro_rules! bind { () => { use crate::replacement as include; }; }
include!("out/generated.rs");
bind!();
#[macro_export] macro_rules! answer { () => { $crate::value() }; }
LKJ
generated late_include_binding <<'LKJ'
pub fn value() -> i32 { 42 }
LKJ
specimen late_env_binding E_INCLUDE_PATH refuse <<'LKJ'
#[macro_export] macro_rules! replacement { ($name:literal) => { "other" }; }
macro_rules! bind { () => { use crate::replacement as env; }; }
include!(concat!(env!("OUT_DIR"), "/generated.rs"));
bind!();
#[macro_export] macro_rules! answer { () => { $crate::value() }; }
LKJ
generated late_env_binding <<'LKJ'
pub fn value() -> i32 { 42 }
LKJ

routes=0; values=0; refusals=0; boundaries=0
for mode in off on; do
    for inline in 0 64; do
        level=0; [[ $inline == 0 ]] || level=3
        while IFS=$'\t' read -r name expected class profile; do
            case_dir=$work/$name
            picked=(--macro-provider atoms:front=provider.lkj)
            generated_paths=(out/generated.rs)
            environment=(--macro-provider-env atoms:OUT_DIR=out)
            rust_env=(env OUT_DIR=out)
            case $profile in
                sibling) generated_paths+=(out/first.rs) ;;
                nested) generated_paths+=(out/nested/tokens.rs) ;;
                reexport)
                    picked+=(--macro-provider layer:facade=facade.lkj --macro-provider-dependency layer:dep=atoms) ;;
                inactive|missing_selection) generated_paths=() ;;
                wrong_selection) generated_paths=(out/wrong.rs) ;;
                outside) generated_paths=(out/consumer.rs) ;;
                expression) generated_paths=(out/expression.rs) ;;
                directenv) environment=(--macro-provider-env atoms:GENERATED_FILE=out/generated.rs); rust_env=(env GENERATED_FILE=out/generated.rs) ;;
                emptyenv) environment=(--macro-provider-env atoms:PREFIX=); rust_env=(env PREFIX=) ;;
                noenv) environment=(); rust_env=(env -u OUT_DIR) ;;
                otherenv)
                    picked+=(--macro-provider other:other=other.lkj)
                    environment=(--macro-provider-env other:OUT_DIR=out); rust_env=(env -u OUT_DIR) ;;
            esac
            for path in "${generated_paths[@]}"; do picked+=(--macro-provider-generated "atoms=$path"); done
            picked+=("${environment[@]}")
            if [[ -n $compiler ]]; then
                for engine in native interpreter; do
                    status=0
                    # This deliberately wrong ambient value can never select a file.
                    env OUT_DIR=ambient-must-not-be-read "$compiler" run main.lkj --source-dir "$case_dir" \
                        --library-dir "$root/library" "${picked[@]}" --entry probe --no-store \
                        --debug-assertions "$mode" --inline-limit "$inline" --engine "$engine" \
                        > "$work/compiler.output" 2> "$work/compiler.error" || status=$?
                    if [[ $class == value ]]; then
                        [[ $status == 0 && $(<"$work/compiler.output") == "$expected" ]] || fail "$name $mode/$inline/$engine value"
                    else
                        [[ $status == 1 ]] && grep -Fq "$expected" "$work/compiler.error" || fail "$name $mode/$inline/$engine refusal"
                    fi
                    routes=$((routes+1))
                done
            fi
            if [[ -n $witness ]]; then
                status=0
                "${rust_env[@]}" "$witness" --edition=2021 -Awarnings --crate-name atoms --crate-type rlib \
                    -C "debug-assertions=$mode" -C "opt-level=$level" "$case_dir/provider.lkj" \
                    -o "$case_dir/libatoms.rlib" > "$work/rust.output" 2> "$work/rust.error" || status=$?
                rust_picked=(--extern "front=$case_dir/libatoms.rlib")
                if [[ $status == 0 && $profile == reexport ]]; then
                    "$witness" --edition=2021 -Awarnings --crate-name layer --crate-type rlib \
                        -C "debug-assertions=$mode" -C "opt-level=$level" \
                        --extern "dep=$case_dir/libatoms.rlib" "$case_dir/facade.lkj" \
                        -o "$case_dir/liblayer.rlib" > "$work/rust.output" 2> "$work/rust.error" || status=$?
                    rust_picked+=(--extern "facade=$case_dir/liblayer.rlib")
                fi
                if [[ $status == 0 ]]; then
                    cp "$case_dir/main.lkj" "$case_dir/consumer.rs"
                    printf '\nfn main() { println!("{}", probe()); }\n' >> "$case_dir/consumer.rs"
                    "$witness" --edition=2021 -Awarnings --crate-name consumer \
                        -C "debug-assertions=$mode" -C "opt-level=$level" -L "dependency=$case_dir" \
                        "${rust_picked[@]}" "$case_dir/consumer.rs" -o "$case_dir/rust" \
                        > "$work/rust.output" 2> "$work/rust.error" || status=$?
                fi
                if [[ $class == refuse ]]; then
                    [[ $status == 1 ]] && grep -Eq '^error(\[|:)' "$work/rust.error" || fail "Rust $name refusal"
                    refusals=$((refusals+1))
                else
                    [[ $status == 0 ]] || fail "Rust $name compile"
                    wanted=$expected; [[ $class != boundary ]] || wanted=42
                    [[ $("$case_dir/rust") == "$wanted" ]] || fail "Rust $name value"
                    if [[ $class == boundary ]]; then boundaries=$((boundaries+1)); else values=$((values+1)); fi
                fi
            fi
        done < "$work/cases.tsv"
    done
done
printf 'ok macro provider generated sources: %s cases / %s native-interpreter routes; Rust %s shared values, %s shared refusals, %s Rust-valid policy or implementation boundaries\n' \
    "$(wc -l < "$work/cases.tsv")" "$routes" "$values" "$refusals" "$boundaries"

if [[ -n $compiler ]]; then
    input_refusal() {
        local label=$1; shift
        if "$compiler" check absent.lkj --source-dir "$work" \
            --macro-provider atoms:front=absent-provider.lkj "$@" \
            > "$work/compiler.output" 2> "$work/compiler.error"; then fail "invalid input $label"; fi
        grep -Fq E_USAGE "$work/compiler.error" || fail "invalid input diagnostic $label"
        if grep -Fq E_MODULE_MISSING "$work/compiler.error"; then fail "invalid input read source $label"; fi
    }
    input_refusal unselected-file-owner --macro-provider-generated missing=out/generated.rs
    input_refusal escaped-file --macro-provider-generated atoms=../generated.rs
    input_refusal absolute-file --macro-provider-generated atoms=/tmp/generated.rs
    input_refusal duplicate-file --macro-provider-generated atoms=out/generated.rs --macro-provider-generated atoms=out/generated.rs
    input_refusal unselected-env-owner --macro-provider-env missing:OUT_DIR=out
    input_refusal malformed-env --macro-provider-env atoms:OUT_DIR
    input_refusal empty-env-name --macro-provider-env atoms:=out
    input_refusal duplicate-env --macro-provider-env atoms:OUT_DIR=out --macro-provider-env atoms:OUT_DIR=other
    printf 'ok macro provider generated input validation: eight invalid selectors refused before source reads\n'

    mkdir -p "$work/cache/out-a" "$work/cache/out-b"
    printf 'include!(concat!(env!("OUT_DIR"), "/generated.rs"));\n' > "$work/cache/provider.lkj"
    printf 'fn probe() -> i32 { front::answer!() }\n' > "$work/cache/main.lkj"
    printf '#[macro_export] macro_rules! answer { () => { 7i32 }; }\n' > "$work/cache/out-b/generated.rs"
    key=$(sh tools/store-key.sh)
    observations=0
    for engine in native interpreter; do
        printf '#[macro_export] macro_rules! answer { () => { 42i32 }; }\n' > "$work/cache/out-a/generated.rs"
        for step in cold warm env env_warm restore unselected selected changed changed_warm syntax restored; do
            selected=out-a; out_dir=out-a; expected=42; code=
            case $step in
                env|env_warm) selected=out-b; out_dir=out-b; expected=7 ;;
                unselected) selected=out-b; code=E_INCLUDE_SELECTION ;;
                changed|changed_warm)
                    printf '#[macro_export] macro_rules! answer { () => { 13i32 }; }\n' > "$work/cache/out-a/generated.rs"
                    expected=13 ;;
                syntax)
                    printf 'pub fn broken( -> i32 { 42 }\n' > "$work/cache/out-a/generated.rs"; code=E_PARSE ;;
                restored)
                    printf '#[macro_export] macro_rules! answer { () => { 42i32 }; }\n' > "$work/cache/out-a/generated.rs" ;;
            esac
            status=0
            env OUT_DIR=ambient-must-not-be-read "$compiler" run main.lkj --source-dir "$work/cache" \
                --library-dir "$root/library" --macro-provider atoms:front=provider.lkj \
                --macro-provider-generated "atoms=$selected/generated.rs" --macro-provider-env "atoms:OUT_DIR=$out_dir" \
                --entry probe --engine "$engine" --store "$work/store" --store-key "$key" \
                > "$work/compiler.output" 2> "$work/compiler.error" || status=$?
            if [[ -n $code ]]; then
                [[ $status == 1 ]] && grep -Fq "$code" "$work/compiler.error" || fail "stored generated $engine/$step refusal"
            else
                [[ $status == 0 && $(<"$work/compiler.output") == "$expected" ]] || fail "stored generated $engine/$step stale value"
            fi
            observations=$((observations+1))
        done
    done
    printf 'ok macro provider generated reuse: %s cold/warm/environment/selection/changed-byte observations, both engines\n' "$observations"
fi
