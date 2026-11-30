#!/usr/bin/env bash
# Literal static tables remain refused. Only their unrelated coherence poison narrows.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $# -le 3 ]] || { printf 'usage: %s [compiler [rustc [baseline-compiler]]]\n' "$0" >&2; exit 2; }
compiler=$(realpath "${1:-target/lkjscript}")
witness=${2:-}
baseline=${3:-}
[[ -z $witness ]] || witness=$(command -v "$witness")
[[ -z $baseline ]] || baseline=$(realpath "$baseline")
library=$PWD/library
mkdir -p target
work=$(mktemp -d "$PWD/target/literal-statics.XXXXXX")
cleanup() {
    local status=$?
    trap - EXIT HUP INT TERM
    if ((status)); then
        for log in error verifier-error rust-error internal-error; do
            [[ ! -s $work/$log ]] || tail -n 25 "$work/$log" >&2
        done
    fi
    rm -f -- "$work/edit-key"
    if [[ ${LKJSCRIPT_LITERAL_KEEP:-0} == 1 ]]; then printf 'retained_fixture=%s\n' "$work" >&2
    else rm -rf -- "$work"; fi
    exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' HUP TERM
fail() { printf 'literal-statics: %s\n' "$*" >&2; exit 1; }
mkdir "$work/cases" "$work/edit"
cp tests/fixtures/literal_statics/*.lkj "$work/cases/"
verifier_compiler=${baseline:-$compiler}
"$verifier_compiler" build tests/fixtures/literal_statics_verify.lkj --library-dir "$library" --no-store \
    -o "$work/verify" > "$work/verifier-output" 2> "$work/verifier-error" || fail 'independent verifier build'
head -c 32 /dev/urandom > "$work/edit-key"
printf '%s\n' '{"version":1,"operations":[{"op":"replace-body","id":"probe","source":"{ 0i64 }"}]}' > "$work/edit-request"
cases=(block doc_name doc_value documentation empty explicit_lifetime five_tables generated implementation interior_mutable
    known_attribute malformed malformed_tail mutable nonliteral_block nonliteral_call nonliteral_path nonstring opaque_macro
    opaque_type ordinary_comments raw_name repeat scalar simple strings trailing trait_member unknown_attribute
    unsafe_initializer unsafe_qualifier visibility)
valid=(valid_const valid_array)
inventories=0 refusals=0 values=0 boundary_checks=0 oracle_mutants=0
rust_values=0 rust_table_values=0 rust_refusals=0 rust_boundaries=0
refuse_routes() {
    local source=$1 cause=$2 mode=$3 edit_path=${4:-main.lkj} status engine command apply
    for engine in native interpreter; do
        status=0
        "$compiler" run "$source" --entry probe --library-dir "$library" --debug-assertions "$mode" \
            --no-store --engine "$engine" > "$work/output" 2> "$work/error" || status=$?
        [[ $status == 1 && ! -s $work/output ]] || fail "$(basename "$source")/$mode/$engine executed refused source"
        grep -Fqx -- "$source:$cause" "$work/error" || fail 'execution lost original exact cause'
        ! grep -q '^LKJSCRIPT_ITEMS ' "$work/error" || fail 'partial reporting authorized execution'
        refusals=$((refusals + 1))
    done
    for command in build ir; do
        printf 'unchanged destination\n' > "$work/destination"
        cp "$work/destination" "$work/destination-before"
        status=0
        "$compiler" "$command" "$source" --entry probe --library-dir "$library" --debug-assertions "$mode" \
            --no-store -o "$work/destination" > "$work/output" 2> "$work/error" || status=$?
        [[ $status == 1 && ! -s $work/output ]] || fail "$(basename "$source")/$mode/$command published refused source"
        grep -Fqx -- "$source:$cause" "$work/error" || fail 'publication lost original exact cause'
        cmp "$work/destination-before" "$work/destination" || fail 'refusal replaced publication target'
        refusals=$((refusals + 1))
    done
    cp "$source" "$work/edit/main.lkj"
    cp "$source" "$work/edit-before"
    for apply in dry-run apply; do
        flags=()
        [[ $apply != dry-run ]] || flags=(--dry-run)
        status=0
        "$compiler" edit main.lkj --source-dir "$work/edit" --library-dir "$library" --debug-assertions "$mode" \
            --no-store --store-key "$work/edit-key" --request "$work/edit-request" "${flags[@]}" \
            > "$work/output" 2> "$work/error" || status=$?
        [[ $status == 1 && ! -s $work/output ]] || fail "$(basename "$source")/$mode/$apply edited refused source"
        grep -Fqx -- "$edit_path:$cause" "$work/error" || fail 'edit lost original exact cause'
        cmp "$work/edit-before" "$work/edit/main.lkj" || fail 'refused edit changed source'
        [[ ! -e $work/edit/.lkjscript-edit.pending ]] || fail 'refused edit left pending publication'
        refusals=$((refusals + 1))
    done
}
for mode in off on; do
    for name in "${cases[@]}"; do
        source="$work/cases/$name.lkj"
        status=0
        "$compiler" check "$source" --library-dir "$library" --debug-assertions "$mode" --no-store \
            > "$work/output" 2> "$work/error" || status=$?
        [[ $status == 1 && ! -s $work/output ]] || fail "$name/$mode whole-source refusal"
        "$work/verify" "$source" "$name" after "$(<"$source")" < "$work/error" \
            > "$work/catalog" 2> "$work/verifier-error" || fail "$name/$mode exact identity, owner, cause, namespace or coherence"
        cp "$work/error" "$work/$name-$mode.check"
        primary=$(head -n 1 "$work/error")
        cause=${primary#"$source:"}
        inventories=$((inventories + 1))
        if [[ -n $baseline ]]; then
            status=0
            "$baseline" check "$source" --library-dir "$library" --debug-assertions "$mode" --no-store \
                > "$work/output" 2> "$work/error" || status=$?
            [[ $status == 1 && ! -s $work/output ]] || fail "$name/$mode baseline source refusal"
            "$work/verify" "$source" "$name" before "$(<"$source")" < "$work/error" \
                > "$work/catalog-before" 2> "$work/verifier-error" || fail "$name/$mode baseline exact inventory"
            cmp "$work/catalog-before" "$work/catalog" || fail 'ordinary diagnostic bytes, names, owners or authored identities changed'
        fi
        refuse_routes "$source" "$cause" "$mode"
        cmp "tests/fixtures/literal_statics/$name.lkj" "$source" || fail 'specimen bytes changed'
    done
    # The equivalent borrowed string-array const is already a storage refusal.
    # It must not be counted as admitted static or table value semantics.
    source="$work/cases/const_storage_boundary.lkj"
    cause='1:25: E_BORROW views cannot be stored in Box, Vec, or owned arrays; help: store an owned String/value or an owner index, and keep views in locals or view structs'
    for selected in "$compiler" ${baseline:+"$baseline"}; do
        status=0
        "$selected" check "$source" --library-dir "$library" --debug-assertions "$mode" --no-store \
            > "$work/output" 2> "$work/error" || status=$?
        [[ $status == 1 && ! -s $work/output ]] || fail 'borrowed string-array const storage boundary'
        grep -Fqx -- "$source:$cause" "$work/error" || fail 'const storage boundary changed its exact cause'
    done
    boundary_checks=$((boundary_checks + 1))
    # Semantic-body edit diagnostics retain the resolved source path; parser
    # refusals above retain the logical entry spelling; both match baseline.
    refuse_routes "$source" "$cause" "$mode" "$work/edit/main.lkj"
    # These are existing scalar/&str and scalar-array const controls only.
    for name in "${valid[@]}"; do
        source="$work/cases/$name.lkj"
        "$compiler" ir "$source" --library-dir "$library" --debug-assertions "$mode" --no-store \
            -o "$work/valid.lkjir" > "$work/output" 2> "$work/error" || fail "$name/$mode existing const IR"
        if [[ -n $baseline ]]; then
            "$baseline" ir "$source" --library-dir "$library" --debug-assertions "$mode" --no-store \
                -o "$work/baseline.lkjir" > "$work/output" 2> "$work/error" || fail "$name baseline IR"
            cmp "$work/baseline.lkjir" "$work/valid.lkjir" || fail 'existing const IR changed'
        fi
        for engine in native interpreter; do
            for input in "$source" "$work/valid.lkjir"; do
                input_flags=()
                [[ $input != *.lkj ]] || input_flags=(--library-dir "$library" --debug-assertions "$mode")
                actual=$("$compiler" run "$input" --entry probe "${input_flags[@]}" --no-store --engine "$engine" \
                    2> "$work/error") || fail "$name/$mode/$engine existing value route"
                [[ $actual == 42 ]] || fail "$name existing value changed"
                values=$((values + 1))
            done
        done
    done
done
# Discriminating oracle mutants cannot hide a changed binding/owner or manufacture
# the claimed precision. These mutate only diagnostic input to the independent oracle.
for mutation in namespace coherence names owner; do
    case $mutation in
        namespace) expression='s/"namespace":true/"namespace":false/g';;
        coherence) expression='s/"coherence":false/"coherence":true/g';;
        names) expression='s/"names":\["TABLE"\]/"names":[]/g';;
        owner) expression='s/"owner":{"kind":"module","scope":0}/"owner":{"kind":"module","scope":1}/g';;
    esac
    sed "$expression" "$work/simple-on.check" > "$work/mutant"
    ! cmp -s "$work/simple-on.check" "$work/mutant" || fail "$mutation mutant did not change diagnostic input"
    if "$work/verify" "$work/cases/simple.lkj" simple after "$(<"$work/cases/simple.lkj")" \
        < "$work/mutant" > "$work/output" 2> "$work/verifier-error"; then fail "$mutation oracle mutant accepted"; fi
    [[ ! -s $work/output ]] || fail 'failed oracle published partial verification'
    oracle_mutants=$((oracle_mutants + 1))
done
sed 's/"coherence":true/"coherence":false/g' "$work/opaque_type-on.check" > "$work/mutant"
! cmp -s "$work/opaque_type-on.check" "$work/mutant" || fail 'opaque type mutant did not change diagnostic input'
if "$work/verify" "$work/cases/opaque_type.lkj" opaque_type after "$(<"$work/cases/opaque_type.lkj")" \
    < "$work/mutant" > "$work/output" 2> "$work/verifier-error"; then fail 'opaque type coherence mutant accepted'; fi
[[ ! -s $work/output ]] || fail 'failed opaque type oracle published partial verification'
oracle_mutants=$((oracle_mutants + 1))
: > "$work/verifier-error"
[[ $inventories == 64 && $refusals == 396 && $values == 16 && $boundary_checks == 2 && $oracle_mutants == 5 ]] \
    || fail 'fixture inventory changed'
mkdir "$work/tree"
cp -a src library "$work/tree/"
cat tests/fixtures/literal_static_predicate.lkj >> "$work/tree/src/syntax.lkj"
sed '/^pub fn main(world: World)/,$d' src/main.lkj > "$work/tree/src/literal_static_main.lkj"
cat tests/fixtures/literal_static_internal.lkj >> "$work/tree/src/literal_static_main.lkj"
engines=(native)
# The compiler-in-interpreter route is deliberately outside the serialized gate.
[[ -z $witness ]] || engines+=(interpreter)
for engine in "${engines[@]}"; do
    "$compiler" run src/literal_static_main.lkj --source-dir "$work/tree" --library-dir "$work/tree/library" --no-store --engine "$engine" > "$work/internal-output" 2> "$work/internal-error" || fail "internal predicate, state or coherence control $engine"
    [[ $(<"$work/internal-output") == 318 ]] || fail "internal control count $engine"
    printf 'ok literal static internal: 304 predicate/state controls and 14 five-table coherence controls (%s)\n' "$engine"
done
printf 'ok literal statics: %s exact inventories, %s existing-const source/IR values, %s retained execution/publication/edit refusals, %s const-storage boundaries and %s oracle mutants\n' \
    "$inventories" "$values" "$refusals" "$boundary_checks" "$oracle_mutants"
[[ -z $baseline ]] || printf 'ok literal static baseline: every ordinary diagnostic byte, full authored identity/owner/span/name and accepted const IR retained\n'
if [[ -n $witness ]]; then
    for mode in off on; do
        for opt in 0 3; do
            for name in "${cases[@]}" "${valid[@]}" const_storage_boundary; do
                source="$work/cases/$name.lkj"
                cp "$source" "$work/rust.rs"
                expected=42
                case $name in
                    simple|empty|trailing|raw_name|strings|ordinary_comments)
                        cat >> "$work/rust.rs" <<'RUST'
fn main() {
    let bytes: usize = TABLE.iter().map(|text| text.len()).sum();
    println!("{}:{}", TABLE.len(), bytes);
}
RUST
                        case $name in
                            simple|ordinary_comments) expected=2:6;;
                            empty) expected=0:0;;
                            trailing) expected=1:3;;
                            raw_name) expected=1:10;;
                            strings) expected=5:127;;
                        esac;;
                    block)
                        printf '\nfn main() { println!("{}", denied()); }\n' >> "$work/rust.rs"
                        expected=1;;
                    five_tables)
                        cat >> "$work/rust.rs" <<'RUST'
fn table_bytes(table: &[&str]) -> usize { table.iter().map(|text| text.len()).sum() }
fn main() {
    println!("{}:{} {}:{} {}:{} {}:{} {}:{}",
        QUIRKY_PUBLIC_PREFIXES.len(), table_bytes(QUIRKY_PUBLIC_PREFIXES),
        QUIRKY_PUBLIC_MATCHES.len(), table_bytes(QUIRKY_PUBLIC_MATCHES),
        QUIRKY_SYSTEM_MATCHES.len(), table_bytes(QUIRKY_SYSTEM_MATCHES),
        LIMITED_QUIRKY_PUBLIC_PREFIXES.len(), table_bytes(LIMITED_QUIRKY_PUBLIC_PREFIXES),
        HTML4_PUBLIC_PREFIXES.len(), table_bytes(HTML4_PUBLIC_PREFIXES));
}
RUST
                        expected='54:1974 3:74 1:58 2:68 2:68';;
                    *) printf '\nfn main() { println!("{}", probe()); }\n' >> "$work/rust.rs";;
                esac
                status=0
                "$witness" --edition=2021 --crate-name literal_statics -Awarnings -C "debug-assertions=$mode" -C "opt-level=$opt" \
                    "$work/rust.rs" -o "$work/rust" > "$work/rust-output" 2> "$work/rust-error" || status=$?
                case $name in
                    doc_name|implementation|interior_mutable|malformed|malformed_tail|mutable|nonliteral_call|nonliteral_path|nonstring|opaque_macro|opaque_type|trait_member|unknown_attribute|unsafe_qualifier)
                        [[ $status != 0 && -s $work/rust-error ]] || fail "$name Rust refusal changed"
                        rust_refusals=$((rust_refusals + 1));;
                    *)
                        [[ $status == 0 ]] || fail "$name Rust accepted context changed"
                        [[ $("$work/rust") == "$expected" ]] || fail "$name Rust value changed"
                        case $name in
                            valid_*) rust_values=$((rust_values + 1));;
                            simple|empty|trailing|raw_name|strings|ordinary_comments|block|five_tables)
                                rust_table_values=$((rust_table_values + 1));;
                            *) rust_boundaries=$((rust_boundaries + 1));;
                        esac;;
                esac
            done
        done
    done
    [[ $rust_values == 8 && $rust_table_values == 32 && $rust_refusals == 56 && $rust_boundaries == 44 ]] \
        || fail 'Rust fixture inventory changed'
    printf 'ok literal static Rust: %s existing-const values, %s static table values, %s invalid contexts and %s explicit Rust-valid boundaries; opt0/opt3 and both configurations\n' \
        "$rust_values" "$rust_table_values" "$rust_refusals" "$rust_boundaries"
fi
