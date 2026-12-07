#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
lean=${LEAN:-lean}
compiler=${LKJSCRIPT_COMPILER:-target/lkjscript}
case "$("$lean" --version)" in "Lean (version 4.19.0,"*) ;; *) echo 'expected Lean 4.19.0' >&2; exit 1;; esac
mkdir -p target
tmp=$(mktemp -d "$PWD/target/formal-checked-arith.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
export LEAN_PATH="$tmp"

check_lean() {
    "$lean" -DwarningAsError=true "$@" > "$tmp/lean.log" || { cat "$tmp/lean.log"; return 1; }
    cat "$tmp/lean.log"
    awk '/depends on axioms:/ {
        sub(/^.*depends on axioms: /,"")
        gsub(/\[|\]|,/, " ")
        for (i=1; i<=NF; ++i) if ($i != "propext" && $i != "Quot.sound") exit 1
    }' "$tmp/lean.log"
}
for module in Scalar Native Input Calls Bundle CallInput CallRules SealedOwners SealedEven \
        SealedInvariants InvariantEven InvariantEvenInput; do
    check_lean -o "$tmp/$module.olean" "formal/$module.lean"
done

emit_and_run() {
    "$compiler" ir "$tmp/input.lkj" --no-store -o "$tmp/program.lkjir"
    "$compiler" check "$tmp/program.lkjir" --no-store
    for engine in native interpreter; do
        if "$compiler" run "$tmp/program.lkjir" --engine "$engine" --no-store >"$tmp/out" 2>"$tmp/err"; then status=0; else status=$?; fi
        if [ "$expected" = overflow ]; then
            test "$status" = 1 && test ! -s "$tmp/out" && grep -Fq "input.lkj:$site: R0001 integer overflow" "$tmp/err" || {
                cat "$tmp/out" "$tmp/err"; exit 1;
            }
        else
            test "$status" = 0 || { cat "$tmp/err"; exit 1; }
            printf '%s\n' "$expected" > "$tmp/expected"
            cmp "$tmp/expected" "$tmp/out"
        fi
    done
}

scalar_case() {
    label=$1; call=$2; expression=$3; expected=$4; outcome=$5; site=$6
    cat > "$tmp/input.lkj" <<'LKJ'
pub fn twice(x: i64) -> i64 { x + x }
pub fn discard_row(x: i64) -> i64 { let _checked = x + x; 7i64 }
pub fn discard_call(x: i64) -> i64 { let _checked = twice(x); 7i64 }
pub fn sub(x: i64, y: i64) -> i64 { x - y }
pub fn mul(x: i64, y: i64) -> i64 { x * y }
LKJ
    printf 'pub fn probe() -> i64 { %s }\n' "$call" >> "$tmp/input.lkj"
    emit_and_run
    proof="$tmp/Actual.lean"
    "$lean" --run formal/QuoteIR.lean "$tmp/program.lkjir" "$proof" CallRules
    cat >> "$proof" <<'LEAN'
open Lkj Lkj.Calls
def fs : List Function := (parseProgram rows).get (by decide)
def doubled : CheckedExpr := .checked .add (.arg 0) (.arg 0)
def discarded : CheckedExpr := .seq doubled (.lit 7)
example : certifiesChecked rows 0 [.arg 0] doubled = true := by decide
example : certifiesChecked rows 1 [.arg 0] discarded = true := by decide
example : certifiesChecked rows 2 [.arg 0] discarded = true := by decide
example : certifiesChecked rows 3 [.arg 0, .arg 1] (.checked .sub (.arg 0) (.arg 1)) = true := by decide
example : certifiesChecked rows 4 [.arg 0, .arg 1] (.checked .mul (.arg 0) (.arg 1)) = true := by decide
-- Neither a wrapped boundary value nor a dropped overflow can be certified as total.
example : certifiesChecked rows 0 [.lit 0x4000000000000000] (.lit 0x8000000000000000) = false := by decide
example : certifies rows 0 [.lit 0x4000000000000000] (.lit 0x8000000000000000) = false := by decide
example : certifiesChecked rows 1 [.arg 0] (.lit 7) = false := by decide
example : certifiesChecked rows 2 [.arg 0] (.lit 7) = false := by decide
LEAN
    printf 'def wanted : CheckedExpr := %s\n' "$expression" >> "$proof"
    printf 'theorem observed : runStrict fs fs.length 5 [] = some (%s) := by\n' "$outcome" >> "$proof"
    cat >> "$proof" <<'LEAN'
  obtain ⟨parsed, hp, result⟩ := certified_checked_result rows 5 [] wanted (by decide)
  have same : parsed = fs := Option.some.inj (hp.symm.trans (by rfl))
  subst parsed
  have h := result (fun _ => 0)
  change runStrict fs fs.length 5 [] = some (wanted.eval (fun _ => some 0)) at h
  rw [h]
  decide
#print axioms observed
LEAN
    check_lean "$proof"
    echo "$label: strict certificate and native/interpreter $expected"
}

scalar_case add-high 'twice(4611686018427387903i64)' \
    '.checked .add (.lit 0x3fffffffffffffff) (.lit 0x3fffffffffffffff)' 9223372036854775806 'some 0x7ffffffffffffffe' 1
scalar_case add-high-overflow 'twice(4611686018427387904i64)' \
    '.checked .add (.lit 0x4000000000000000) (.lit 0x4000000000000000)' overflow none 1
scalar_case add-low 'twice(-4611686018427387904i64)' \
    '.checked .add (.lit 0xc000000000000000) (.lit 0xc000000000000000)' -9223372036854775808 'some 0x8000000000000000' 1
scalar_case add-low-overflow 'twice(-4611686018427387905i64)' \
    '.checked .add (.lit 0xbfffffffffffffff) (.lit 0xbfffffffffffffff)' overflow none 1
scalar_case discard-row 'discard_row(4611686018427387904i64)' \
    '.seq (.checked .add (.lit 0x4000000000000000) (.lit 0x4000000000000000)) (.lit 7)' overflow none 2
scalar_case discard-call 'discard_call(4611686018427387904i64)' \
    '.seq (.checked .add (.lit 0x4000000000000000) (.lit 0x4000000000000000)) (.lit 7)' overflow none 1
scalar_case sub 'sub(5i64, 2i64)' '.checked .sub (.lit 5) (.lit 2)' 3 'some 3' 4
scalar_case sub-overflow 'sub(-9223372036854775808i64, 1i64)' \
    '.checked .sub (.lit 0x8000000000000000) (.lit 1)' overflow none 4
scalar_case mul 'mul(-3i64, 4i64)' '.checked .mul (.lit 0xfffffffffffffffd) (.lit 4)' -12 'some 0xfffffffffffffff4' 5
scalar_case mul-overflow 'mul(9223372036854775807i64, 2i64)' \
    '.checked .mul (.lit 0x7fffffffffffffff) (.lit 2)' overflow none 5

# Re-quote the complete Even provider and client at the signed doubling boundaries.
src=formal/examples/sealed/even-invariant.lkj
for owner in old good; do
    case $owner in
        old) sed -e 's/half: i64, spare: i64/value: i64/' -e 's/{ half, spare: /{ value: /' \
            -e 's/s.half + s.half/s.value/' -e 's/s.spare/s.value/' "$src" > "$tmp/provider.lkj";;
        good) cp "$src" "$tmp/provider.lkj";;
    esac
    for boundary in high high-overflow low low-overflow; do
        case $boundary in
            high) input=4611686018427387903; expected=9223372036854775806; outcome='some 0x7ffffffffffffffe';;
            high-overflow) input=4611686018427387904; expected=overflow; outcome=none;;
            low) input=-4611686018427387904; expected=-9223372036854775808; outcome='some 0x8000000000000000';;
            low-overflow) input=-4611686018427387905; expected=overflow; outcome=none;;
        esac
        sed "s/make(21i64)/make(${input}i64)/" "$tmp/provider.lkj" > "$tmp/input.lkj"
        site=$(awk '/^    Even \{/{print NR}' "$tmp/input.lkj")
        emit_and_run
        proof="$tmp/Actual.lean"
        "$lean" --run formal/QuoteIR.lean "$tmp/program.lkjir" "$proof" InvariantEvenInput
        cat >> "$proof" <<'LEAN'
open Lkj Lkj.Sealed Lkj.Sealed.Invariant.EvenIR
def file : File := (parse rows).get (by decide)
LEAN
        printf 'theorem body : file.owner = %s := by decide\n' "$owner" >> "$proof"
        printf 'theorem admitted : Invariant.Linked edge edge file.owner.provider Even.contract file.client := by\n  rw [body]; exact install %s %sValid (by decide)\n' "$owner" "$owner" >> "$proof"
        printf 'theorem observed : run file.owner.provider.body false [] [] file.client = ([], %s) := by decide\n' "$outcome" >> "$proof"
        printf '#print axioms admitted\n#print axioms observed\n' >> "$proof"
        check_lean "$proof"
        echo "Even $owner-$boundary: decoded provider and client checked, native/interpreter $expected"
    done
done
