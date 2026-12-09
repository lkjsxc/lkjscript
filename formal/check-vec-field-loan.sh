#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
lean=$(command -v "${LEAN:-lean}")
compiler=$(realpath "${LKJSCRIPT_COMPILER:-target/lkjscript}")
mkdir -p target
out=$(mktemp -d "$PWD/target/formal-vec-field-loan.XXXXXX")
printf 'Vec field loan proof output %s\n' "$out"
export LEAN_PATH="$out/lean"
mkdir "$LEAN_PATH"

for model in Scalar Native Input Bundle SplitPartitions SpatialPaths VecFieldLoan VecFieldBinding; do
    "$lean" -DwarningAsError=true -o "$LEAN_PATH/$model.olean" "formal/$model.lean"
done

fixture=tests/fixtures/linear-sealed/payload-push.lkjir
cp "$fixture" "$out/Push.lkjir"
"$compiler" check "$out/Push.lkjir" --no-store
"$compiler" build "$out/Push.lkjir" -o "$out/push.elf" --no-store
"$compiler" run "$out/Push.lkjir" --engine native --no-store > "$out/native.out"
"$compiler" run "$out/Push.lkjir" --engine interpreter --no-store > "$out/interpreter.out"
printf '42\n' > "$out/expected.out"
cmp "$out/expected.out" "$out/native.out"
cmp "$out/expected.out" "$out/interpreter.out"
sha256sum "$compiler" "$out/Push.lkjir" "$out/push.elf" > "$out/sha256.txt"

# Reproduce the five raw controls in tools/linear-sealed-test.sh.
sed -e 's/^@21:9 .*/@21:9 intrinsic 7 "replace" 2 8/' \
    -e 's/^@23:5 .*/@23:5 drop 7\n@23:6 unit 3/' "$fixture" > "$out/Replace.lkjir"
sed -e 's/^@21:9 .*/@21:9 intrinsic 3 "vec_push" 5 1/' \
    -e 's/^@22:5 .*/@22:5 intrinsic 7 "replace" 2 8/' \
    -e 's/^@23:5 .*/@23:5 drop 7/' "$fixture" > "$out/WrongReceiver.lkjir"
sed 's/^@21:9 .*/@21:9 call 3 1 2 1/' "$fixture" > "$out/Forward.lkjir"
sed '/^@21:9 /c\
@21:8 if 6\n@21:9 intrinsic 3 "vec_push" 2 1\n@21:10 else\n@21:11 drop 2\n@21:12 unit 3\n@21:13 end' \
    "$fixture" > "$out/Bypass.lkjir"
sed -e '/^@20:9 /i @20:5 trap "dormant row"' \
    -e 's/^@21:9 .*/@21:9 call 3 1 2 1/' "$fixture" > "$out/Dormant.lkjir"

quoted="$out/VecFieldIR.lean"
printf '%s\n' 'import VecFieldBinding' > "$quoted"
for label in Push Replace WrongReceiver Forward Bypass Dormant; do
    ir="$out/$label.lkjir"
    if [[ $label != Push ]]; then
        if "$compiler" check "$ir" --no-store > "$out/$label.log" 2>&1; then
            printf 'Vec field loan control escaped %s\n' "$label" >&2
            exit 1
        fi
        grep -F ':20:9: E_OBLIGATION a linear owner loan only allows a direct payload borrow consumed by Vec::push' \
            "$out/$label.log"
        sed 's/^type "Batch" struct consume /type "Batch" struct sealed move /' \
            "$ir" > "$out/$label.ordinary.lkjir"
        "$compiler" check "$out/$label.ordinary.lkjir" --no-store
    fi
    "$lean" --run formal/QuoteIR.lean "$ir" "$out/$label.lean" Init "$label"
    sed -n '/^namespace /,$p' "$out/$label.lean" >> "$quoted"
done
"$lean" -DwarningAsError=true -o "$LEAN_PATH/VecFieldIR.olean" "$quoted"
"$lean" -DwarningAsError=true -o "$LEAN_PATH/Bindings.olean" formal/vec-field-loan/Bindings.lean

{
    printf '%s\n' 'import Bindings'
    awk '/^namespace / {name=$2}
        /^theorem / {sub(/:$/, "", $2); print "#print axioms " name "." $2}' \
        formal/VecFieldLoan.lean formal/vec-field-loan/Bindings.lean
} > "$out/Audit.lean"
"$lean" -DwarningAsError=true "$out/Audit.lean" | tee "$out/axioms.log"
[[ $(grep -c '^#print axioms ' "$out/Audit.lean") == $(wc -l < "$out/axioms.log") ]]
awk -f formal/check-axiom-log.awk "$out/axioms.log"
printf 'ok Vec field loan model and IR controls (%s)\n' "$out"
