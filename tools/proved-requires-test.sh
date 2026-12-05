#!/usr/bin/env bash
# Differential direct-call proof and runtime guard controls.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $# == 1 ]] || { echo "usage: $0 COMPILER" >&2; exit 2; }
compiler=$(realpath "$1")
library=$PWD/library
fixture=$PWD/tests/fixtures/proved_requires.lkj
mkdir -p target
work=$(mktemp -d "$PWD/target/proved-requires.XXXXXX")
cleanup() {
    local status=$?
    if ((status)); then
        for log in "$work"/{query,build.err,native.err,interpreter.err,native.out,interpreter.out,core.err,core.out}; do
            [[ ! -s $log ]] || tail -n 30 "$log" >&2
        done
    fi
    if [[ ${LKJSCRIPT_SPEC_KEEP:-0} == 1 ]]; then echo "retained_fixture=$work" >&2; else rm -rf "$work"; fi
    exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' HUP TERM
fail() { echo "proved-requires: $*" >&2; exit 1; }
umask 077
mkdir "$work/source" "$work/store"
head -c 32 /dev/urandom > "$work/key"
options=(--source-dir "$work/source" --library-dir "$library" --store "$work/store" --store-key "$work/key")
query() {
    "$compiler" query main.lkj "${options[@]}" --kind contracts --id "$1" > "$work/query" 2> "$work/build.err" || fail "query $1"
}
replace_main() { sed -i "/^fn main()/d" "$work/source/main.lkj"; printf "fn main() -> i64 { %s }\n" "$1" >> "$work/source/main.lkj"; }
routes=0
guard_cases=0
absent_cases=0
for variant in positive below mutable address computed unproved forged-provider forged-requires weak dyn-good dyn-bad guard-true guard-false guard-reversed-true guard-reversed-false guard-stronger guard-merge guard-copy guard-loop guard-mutable guard-loan guard-capture guard-one-merge guard-prior-iteration guard-implicit-backedge guard-post-loop guard-inverted guard-other guard-signed guard-narrow guard-wrapped guard-declared guard-strict guard-bounds guard-projected ; do
    cp "$fixture" "$work/source/main.lkj"
    trap_code=R0009
    query_id=main
    guard_count=0
    guard_minimum=4
    case "$variant" in
        positive) trap_code=none ;;
        below) replace_main 'accept(1usize)' ;;
        mutable) replace_main 'let mut value = 3usize; value = 1usize; accept(value)' ;;
        address) replace_main 'let value = 1usize; let borrowed = &value; accept(*borrowed)' ;;
        computed) replace_main 'let value = 1usize; accept(value + 0usize)' ;;
        unproved)
            sed -i 's/ensures(result >= 3usize)/ensures(result >= 1usize)/; s/usize { 3usize }/usize { input }/' "$work/source/main.lkj"
            replace_main 'accept(Provider.provide(1usize))' ;;
        forged-provider)
            sed -i 's/usize { 3usize }/usize { 1usize }/' "$work/source/main.lkj"
            replace_main 'accept(Provider.provide(1usize))'; trap_code=R0010 ;;
        forged-requires)
            sed -i 's/requires(input >= 2usize)/requires(input >= 4usize)/' "$work/source/main.lkj"
            replace_main 'accept(2usize)' ;;
        weak)
            sed -i 's/ensures(result >= 3usize)/ensures(result >= 1usize)/' "$work/source/main.lkj"
            replace_main 'accept(Provider.provide(1usize))'; trap_code=none ;;
        dyn-good) replace_main 'let item = Provider; let erased: &dyn Dynamic = &item; erased.accept(2usize)'; trap_code=none ;;
        dyn-bad) replace_main 'let item = Provider; let erased: &dyn Dynamic = &item; erased.accept(1usize)' ;;
        guard-true) replace_main "guard_true(4usize)"; query_id=guard_true; guard_count=1; trap_code=none ;;
        guard-false) replace_main "guard_false(4usize)"; query_id=guard_false; guard_count=1; trap_code=none ;;
        guard-reversed-true) replace_main 'guard_reversed_true(4usize)'; query_id=guard_reversed_true; guard_count=1; trap_code=none ;;
        guard-reversed-false) replace_main 'guard_reversed_false(4usize)'; query_id=guard_reversed_false; guard_count=1; trap_code=none ;;
        guard-stronger) replace_main 'guard_stronger(8usize)'; query_id=guard_stronger; guard_count=1; guard_minimum=8; trap_code=none ;;
        guard-merge) replace_main 'guard_merge(8usize, false)'; query_id=guard_merge; guard_count=1; trap_code=none ;;
        guard-copy) replace_main 'guard_copy(4usize)'; query_id=guard_copy; guard_count=1; trap_code=none ;;
        guard-loop) replace_main 'guard_loop(4usize)'; query_id=guard_loop; guard_count=1; trap_code=none ;;
        guard-mutable) replace_main 'guard_mutable(4usize)'; query_id=guard_mutable ;;
        guard-loan) replace_main 'guard_loan(4usize)'; query_id=guard_loan ;;
        guard-capture) replace_main 'guard_capture(4usize)'; query_id=guard_capture ;;
        guard-one-merge) replace_main 'guard_one_merge(1usize, false)'; query_id=guard_one_merge ;;
        guard-prior-iteration) replace_main 'guard_prior_iteration(4usize)'; query_id=guard_prior_iteration; trap_code=none ;;
        guard-implicit-backedge) replace_main 'guard_implicit_backedge(4usize)'; query_id=guard_implicit_backedge; trap_code=none ;;
        guard-post-loop) replace_main 'guard_post_loop(4usize)'; query_id=guard_post_loop; trap_code=none ;;
        guard-inverted) replace_main 'guard_inverted(1usize)'; query_id=guard_inverted ;;
        guard-other) replace_main 'guard_other(4usize, 1usize)'; query_id=guard_other ;;
        guard-signed) replace_main 'guard_signed(4i64)'; query_id=guard_signed; trap_code=none ;;
        guard-narrow) replace_main 'guard_narrow(256usize)'; query_id=guard_narrow ;;
        guard-wrapped) replace_main 'guard_wrapped(4usize)'; query_id=guard_wrapped ;;
        guard-declared) replace_main 'guard_declared(4usize)'; query_id=guard_declared; trap_code=none ;;
        guard-strict) replace_main 'guard_strict(4usize)'; query_id=guard_strict; trap_code=none ;;
        guard-bounds) replace_main 'guard_bounds(4usize)'; query_id=guard_bounds; guard_count=1; trap_code=R0003 ;;
        guard-projected) replace_main 'let values = [4usize]; guard_projected(&values)'; query_id=guard_projected; trap_code=none ;;
    esac
    "$compiler" build main.lkj "${options[@]}" --index -o "$work/image" > "$work/build.out" 2> "$work/build.err" || fail "$variant index build"
    query "$query_id"
    if [[ $variant == positive ]]; then
        [[ $(grep -c 'scope=checked-call-site' "$work/query") == 2 ]] || fail 'expected two call-site proofs'
        grep -Eq 'kind=requires clause=0000000000000000 scope=checked-call-site site=[0-9a-f]{16} callee="ir:.*accept.*" parameter=0 bound=2 minimum=2 producer-site=[0-9a-f]{16} rule=constant-argument-lower-bound enforcement=runtime' "$work/query" || fail 'literal proof'
        grep -Eq 'kind=requires clause=0000000000000000 scope=checked-call-site site=[0-9a-f]{16} callee="ir:.*accept.*" parameter=0 bound=2 minimum=3 producer-site=[0-9a-f]{16} rule=proved-result-lower-bound evidence-callee="ir:.*provide.*" evidence-clause=0000000000000000 enforcement=runtime' "$work/query" || fail 'composition proof'
        instance=$(sed -n 's/^"\([^"]*\)".*scope=checked-call-site.*/\1/p' "$work/query" | sort -u)
        [[ -n $instance && $(printf '%s\n' "$instance" | wc -l) == 1 ]] || fail 'caller identity'
        query "$instance"
        [[ $(grep -c 'scope=checked-call-site' "$work/query") == 2 ]] || fail 'instance proof coverage'
        query accept
        grep -Fq 'kind=requires clause=0000000000000000' "$work/query" || fail 'callee precondition absent'
        if grep -Eq 'scope=checked-call-site|truth=statically-proven' "$work/query"; then fail 'callee-wide discharge'; fi
    elif ((guard_count)); then
        guard_cases=$((guard_cases + 1))
        [[ $(grep -c "scope=checked-call-site" "$work/query") == "$guard_count" ]] || fail "$variant guard proof count"
        grep -Eq "kind=requires clause=0000000000000000 scope=checked-call-site site=[0-9a-f]{16} callee=\"ir:.*accept_four.*\" parameter=0 bound=4 minimum=$guard_minimum rule=guard-refined-lower-bound enforcement=runtime" "$work/query" || fail "$variant guard proof"
    else
        absent_cases=$((absent_cases + 1))
        if grep -Fq 'scope=checked-call-site' "$work/query"; then fail "spurious proof $variant"; fi
    fi
    for engine in native interpreter; do
        status=0
        "$compiler" run main.lkj "${options[@]}" --engine "$engine" > "$work/$engine.out" 2> "$work/$engine.err" || status=$?
        if [[ $trap_code == none ]]; then
            [[ $status == 0 && $(< "$work/$engine.out") == 42 && ! -s "$work/$engine.err" ]] || fail "$variant/$engine output"
        else
            [[ $status == 1 && ! -s "$work/$engine.out" ]] || fail "$variant/$engine trap status/output"
            grep -Fq "$trap_code " "$work/$engine.err" || fail "$variant/$engine trap code"
        fi
        routes=$((routes + 1))
    done
    cmp "$work/native.out" "$work/interpreter.out" || fail "$variant engine output disagreement"
    cmp "$work/native.err" "$work/interpreter.err" || fail "$variant engine diagnostic disagreement"
done
mkdir "$work/core"
sh tools/harness-closure.sh tests/fixtures/proved_requires_core.lkj "$work/core"
for engine in native interpreter; do
    "$compiler" run main.lkj --source-dir "$work/core" --library-dir "$library" --grant out --engine "$engine" --no-store > "$work/core.out" 2> "$work/core.err" || fail "raw checker $engine"
    grep -Fxq "proved requires core: 24 positive, 66 unsupported, 6 rejected checker routes; text and 3 binary proof forgeries refused" "$work/core.out" || fail "raw checker $engine output"
    [[ ! -s "$work/core.err" ]] || fail "raw checker $engine stderr"
done
cat "$work/core.out"
echo "ok proved requires: $routes engine routes, two direct proofs, $guard_cases guard cases, $absent_cases proof-absence cases, no callee-wide/dyn proof, runtime guards retained"
