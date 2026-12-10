#!/usr/bin/env bash
# Compare exact output from the same authored source, including formatting.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $# == 2 ]] || { printf 'usage: %s COMPILER RUSTC\n' "$0" >&2; exit 2; }
compiler=$(realpath "$1")
rustc=$(command -v -- "$2")
mkdir -p target
work=$(mktemp -d "$PWD/target/f32-witness.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
cp -- "$compiler" "$work/compiler"
compiler=$work/compiler
cp tests/fixtures/f32/witness.lkj "$work/matrix.lkj"
cp tests/fixtures/f32/witness.lkj "$work/matrix.rs"
cat >> "$work/matrix.lkj" <<'SOURCE'
fn main(mut out: Stdout) {
    for (raw, other, double, wide) in inputs() {
        out.write(sample(raw, other, double, wide).as_bytes());
    }
    out.write(duration_summary().as_bytes());
}
SOURCE
cat >> "$work/matrix.rs" <<'SOURCE'
fn main() {
    for (raw, other, double, wide) in inputs() {
        print!("{}", sample(raw, other, double, wide));
    }
    print!("{}", duration_summary());
}
SOURCE
# The eight lkjscript runs are independent; run them together and compare each
# with its own mode's Rust output once all have finished.
runs=()
for mode in off on; do
    if [[ $mode == on ]]; then assertion=yes; else assertion=no; fi
    for optimization in 0 3; do
        "$rustc" --edition=2021 -C "debug-assertions=$assertion" -C "opt-level=$optimization" \
            "$work/matrix.rs" -o "$work/rust"
        "$work/rust" > "$work/rust-$mode-$optimization.out"
    done
    cmp "$work/rust-$mode-0.out" "$work/rust-$mode-3.out"
    "$compiler" ir "$work/matrix.lkj" --library-dir library --no-store \
        --debug-assertions "$mode" -o "$work/matrix-$mode.lkjir"
    for engine in native interpreter; do
        for input in "$work/matrix.lkj" "$work/matrix-$mode.lkjir"; do
            flags=()
            [[ $input == *.lkjir ]] || flags=(--debug-assertions "$mode")
            run=$mode-$engine-${input##*.}
            "$compiler" run "$input" --library-dir library --no-store --engine "$engine" \
                --grant out "${flags[@]}" > "$work/$run.out" 2> "$work/$run.err" &
            runs+=("$!:$mode:$run")
        done
    done
done
failed=0
for entry in "${runs[@]}"; do
    IFS=: read -r pid mode run <<< "$entry"
    if ! wait "$pid"; then
        printf 'f32 witness %s failed\n' "$run" >&2; cat "$work/$run.err" >&2; failed=1
    elif ! cmp "$work/rust-$mode-0.out" "$work/$run.out"; then
        diff -u "$work/rust-$mode-0.out" "$work/$run.out" | head -n 35 || true
        failed=1
    fi
done
((failed == 0))
printf 'ok f32 Rust witness (%s exact output lines per configuration)\n' "$(wc -l < "$work/rust-off-0.out")"
