#!/usr/bin/env bash
# Borrowed dynamic dispatch: source/IR engines, exact boundaries and optional Rust 2021.
set -euo pipefail
[[ $# == 1 || $# == 2 ]] || { printf 'usage: %s COMPILER [RUSTC]\n' "$0" >&2; exit 2; }
cd "$(dirname "$0")/.."
compiler=$(realpath -- "$1")
witness=${2:-}
library=$PWD/library
mkdir -p target
work=$(mktemp -d "$PWD/target/dyn-trait.XXXXXX")
started=$(date +%s%N)
cleanup() {
    local status=$?
    trap - EXIT HUP INT TERM
    if ((status)); then [[ ! -s $work/error ]] || tail -n 35 "$work/error" >&2; fi
    if [[ ${LKJSCRIPT_DYN_KEEP:-0} == 1 ]]; then printf 'retained_fixture=%s\n' "$work" >&2
    else rm -rf -- "$work"; fi
    exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' HUP TERM
fail() { printf 'dyn-trait: %s\n' "$*" >&2; exit 1; }
sources=(tests/conformance/dyn_trait/*.lkj)
[[ ${#sources[@]} == 42 ]] || fail 'expected 42 source cases'
exports=0 values=0 refusals=0 exact=0 rust=0
for mode in off on; do
    "$compiler" test tests/conformance/dyn_trait --library-dir "$library" --debug-assertions "$mode" --jobs 1 --no-store
    for source in "${sources[@]}"; do
        expectation=$(sed -n 's|^// expect: ||p' "$source")
        if [[ $expectation == 'reject '* ]]; then
            status=0
            "$compiler" check "$source" --library-dir "$library" --debug-assertions "$mode" --no-store \
                > "$work/output" 2> "$work/error" || status=$?
            [[ $status == 1 && ! -s $work/output ]] || fail "$source/$mode refusal status"
            expected=$(sed -n 's|^// exact: ||p' "$source")
            if [[ -n $expected ]]; then
                expected=${expected//\$SOURCE/$source}
                IFS= read -r primary < "$work/error"
                [[ $primary == "$expected" ]] || fail "$source/$mode exact diagnostic: $primary"
                exact=$((exact + 1))
            fi
            reason=$(sed -n 's|^// reason: ||p' "$source")
            [[ -z $reason ]] || grep -Fq -- "$reason" "$work/error" || fail "$source/$mode refusal reason"
            refusals=$((refusals + 1))
        else
            [[ $expectation == 'value 42' ]] || fail "$source unexpected value expectation"
            ir=$work/$(basename "$source" .lkj).$mode.lkjir
            "$compiler" ir "$source" --library-dir "$library" --debug-assertions "$mode" --no-store -o "$ir" \
                > "$work/output" 2> "$work/error" || fail "$source/$mode IR export"
            [[ -s $ir && ! -s $work/output && ! -s $work/error ]] || fail "$source/$mode IR export streams"
            grep -q '^witness ' "$ir" || fail "$source/$mode emitted no checked witness record"
            grep -q ' dyn-call ' "$ir" || fail "$source/$mode emitted no dynamic call"
            exports=$((exports + 1))
            for engine in native interpreter; do
                "$compiler" run "$ir" --engine "$engine" --no-store > "$work/output" 2> "$work/error" || fail "$source/$mode/$engine IR execution"
                [[ $(< "$work/output") == 42 && ! -s $work/error ]] || fail "$source/$mode/$engine IR value"
                values=$((values + 1))
            done
        fi
    done
done
"$compiler" test tests/fixtures/dyn_trait/ir --jobs 1 --no-store
ir_cases=(tests/fixtures/dyn_trait/ir/*.lkjir)
[[ ${#ir_cases[@]} == 22 ]] || fail 'expected 22 direct IR cases'
for input in tests/fixtures/dyn_trait/ir/reject-*.lkjir; do
    reason=$(sed -n 's|^# reason: ||p' "$input")
    [[ -n $reason ]] || continue
    status=0
    "$compiler" check "$input" --no-store > "$work/output" 2> "$work/error" || status=$?
    [[ $status == 1 && ! -s $work/output ]] || fail "$input direct IR refusal status"
    grep -Fq -- "$reason" "$work/error" || fail "$input direct IR refusal reason"
done
unchecked=0
for name in witness-index slot-index receiver-mode unused-witness return-contract return-origin-missing unsized-payload; do
    case "$name" in
        witness-index) reason='dynamic binding has an unknown witness' ;;
        slot-index) reason='dynamic invocation slot is absent' ;;
        receiver-mode) reason='dynamic witness method signature differs' ;;
        unused-witness) reason='dynamic witness method is absent' ;;
        return-contract) reason='dynamic witness returned origins exceed its interface' ;;
        return-origin-missing) reason='dynamic returned views lack an origin contract' ;;
        unsized-payload) reason='dynamic signature has an unsized value' ;;
    esac
    status=0
    "$compiler" run "tests/fixtures/dyn_trait/ir/reject-$name.lkjir" --unchecked-ir --engine interpreter --no-store \
        > "$work/output" 2> "$work/error" || status=$?
    [[ $status == 1 && ! -s $work/output ]] || fail "$name unchecked interpreter refusal"
    grep -Fq "M_INVALID_IR $reason" "$work/error" || fail "$name unchecked interpreter reason"
    unchecked=$((unchecked + 1))
done
if [[ -n $witness ]]; then
    witness=$(command -v -- "$witness")
    witness=$(realpath -s -- "$witness")
    for level in 0 3; do
        {
            printf '#!/usr/bin/env bash\nset -euo pipefail\narguments=()\n'
            printf 'for argument in "$@"; do\n case "$argument" in\n --edition=*) argument=--edition=2021 ;;\n opt-level=*) argument=opt-level=%s ;;\n esac\n arguments+=("$argument")\ndone\n' "$level"
            printf 'exec %q "${arguments[@]}" -C opt-level=%s\n' "$witness" "$level"
        } > "$work/rustc-$level"
        chmod 700 "$work/rustc-$level"
        for source in tests/conformance/dyn_trait/reject_*.lkj; do
            grep -q '^// expect: reject E0038$' "$source" || continue
            expected=$(sed -n 's|^// exact: \$SOURCE:||p' "$source")
            location=${expected%%: E0038 *}
            status=0
            "$work/rustc-$level" --crate-name dyn_object_safety --crate-type=lib --emit=metadata --edition=2021 \
                --error-format=short -A warnings "$source" -o "$work/object-safety.rmeta" \
                > "$work/output" 2> "$work/error" || status=$?
            [[ $status == 1 && ! -s $work/output ]] || fail "$source Rust object-safety refusal"
            grep -Fq "$source:$location: error[E0038]" "$work/error" || fail "$source Rust object-safety location"
        done
        for mode in off on; do
            "$compiler" test tests/conformance/dyn_trait --library-dir "$library" --debug-assertions "$mode" \
                --witness "$work/rustc-$level" --jobs 1 --no-store
            rust=$((rust + 1))
        done
    done
fi
[[ $exports == 48 && $values == 96 && $refusals == 36 && $exact == 22 && $unchecked == 7 ]] || fail 'source/IR/refusal inventory differs'
elapsed=$(awk -v ns="$(($(date +%s%N)-started))" 'BEGIN {printf "%.3f", ns/1000000000}')
printf 'ok dyn-trait: %d IR exports, %d native/interpreter IR values, %d refusals (%d exact), 22 direct IR cases, 7 unchecked interpreter controls, %d optional Rust suites (%s s)\n' \
    "$exports" "$values" "$refusals" "$exact" "$rust" "$elapsed"
