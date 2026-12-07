#!/usr/bin/env bash
# Bind the first-order obligation proof to the emitted delivery and fault rows.
set -euo pipefail
cd "$(dirname "$0")/.."
lean=${LEAN:-lean}
compiler=${LKJSCRIPT_COMPILER:-target/lkjscript}
case "$("$lean" --version)" in
    'Lean (version 4.19.0,'*) ;;
    *) echo 'expected Lean 4.19.0' >&2; exit 1 ;;
esac
mkdir -p target
tmp=$(mktemp -d "$PWD/target/obligation.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
export LEAN_PATH="$tmp"
fixtures=tests/fixtures/cancel-delivery

compile() {
    local name=$1 path=$2
    "$lean" -DwarningAsError=true -o "$tmp/$name.olean" "$path" | tee "$tmp/$name.log"
    awk '/depends on axioms:/ {
        sub(/^.*depends on axioms: /,"")
        gsub(/\[|\]|,/, " ")
        for (i=1; i<=NF; ++i) if ($i != "propext" && $i != "Quot.sound") exit 1
    }' "$tmp/$name.log"
}

for module in Obligation ObligationFacts DeliveryRows; do
    compile "$module" "formal/$module.lean"
done

"$compiler" ir "$fixtures/delivery.lkj" --no-store -o "$tmp/Good.lkjir"
# Ordinary affine lowering yields the same fault rows without admitting an
# invalid marked source. Keep the source locations by replacing one line.
for pair in 'missing_rollback Missing' 'early_return Early'; do
    read -r src name <<<"$pair"
    sed 's/^#\[must_consume\]$/\/\/ unmarked for raw producer/' "$fixtures/$src.lkj" > "$tmp/$src.lkj"
    "$compiler" ir "$tmp/$src.lkj" --no-store -o "$tmp/$name-unmarked.lkjir"
    sed 's/type "Pending" struct move/type "Pending" struct consume/' "$tmp/$name-unmarked.lkjir" > "$tmp/$name.lkjir"
done
# Forge a direct projected drop, and separately leave the whole moved local
# in the frame until Return. They exercise different guards.
sed 's/^@29:19 read 2 move 0 field 0$/@29:19 drop 0 field 0/' "$tmp/Good.lkjir" > "$tmp/Drop.lkjir"
sed '/^@38:9 drop 16$/d' "$tmp/Missing.lkjir" > "$tmp/Omitted.lkjir"
# Make the receiver mutable and use a correctly typed replacement value so
# shape/permission validation reaches the marked payload's Assign rule. The
# read and assign share @29:19. Lean identifies ordinal 1; the compiler also
# needs its exact replacement reason to distinguish the second instruction.
sed '/^fn "compensate"/,/^endfn$/ {
    s/^local "pending" 24 let$/local "pending" 24 mut/
    /^@29:19 read 2 move 0 field 0$/a\
@29:19 assign 2 0 field 0
}' "$tmp/Good.lkjir" > "$tmp/Replace.lkjir"
# This loan's result is a real &mut Box<i64> local. Its complete unmarked
# twin must pass ordinary checking, including the loan's explicit drop.
sed -e '/^fn "complete"/i\
type "&mut t25" ref mut 25' -e '/^fn "compensate"/,/^endfn$/ {
    s/^local "pending" 24 let$/local "pending" 24 mut/
    /^@29:19 read 2 move 0 field 0$/i\
local "$" 70 let\
@29:18 borrow 8 mut 0 field 0\
@29:18 drop 8
}' "$tmp/Good.lkjir" > "$tmp/Loan.lkjir"
sed 's/type "Pending" struct consume/type "Pending" struct move/' "$tmp/Loan.lkjir" > "$tmp/loan-unmarked.lkjir"
"$compiler" check "$tmp/loan-unmarked.lkjir" --no-store
sed 's/^@29:19 read 2 move 0 field 0$/@29:19 intrinsic 2 "box_new" 0/' "$tmp/Good.lkjir" > "$tmp/Intrinsic.lkjir"
# Lower a real generic Option<Pending> in the unmarked program. Reapplying
# the marker isolates the type edge from any later ownership fault.
sed '/^    let pending = Pending/a\
    let pending = Some(pending).unwrap();' "$fixtures/delivery.lkj" > "$tmp/option-source.lkj"
sed 's/^#\[must_consume\]$/\/\/ unmarked for raw producer/' "$tmp/option-source.lkj" > "$tmp/option-unmarked.lkj"
"$compiler" ir "$tmp/option-unmarked.lkj" --no-store -o "$tmp/option-unmarked.lkjir"
sed 's/type "Pending" struct move/type "Pending" struct consume/' "$tmp/option-unmarked.lkjir" > "$tmp/Option.lkjir"

# Lower a well-typed Box<Cell<i64>> delivery. Its marked twin differs only
# in the owner flag. The cell is reachable beyond a heap indirection.
sed -e 's/^#\[must_consume\]$/use std::cell::Cell;/' \
    -e 's/struct Pending { request: Box<i64> }/struct Pending { request: Box<Cell<i64>> }/' \
    -e 's/Box::new(request)/Box::new(Cell::new(request))/' \
    -e 's/\*request/(*request).get()/g' "$fixtures/delivery.lkj" > "$tmp/cell-unmarked.lkj"
"$compiler" ir "$tmp/cell-unmarked.lkj" --no-store -o "$tmp/cell-unmarked.lkjir"
sed 's/type "Pending" struct move/type "Pending" struct consume/' "$tmp/cell-unmarked.lkjir" > "$tmp/Cell.lkjir"

# The public slot of Store returns an i64; only its erased implementation
# reveals the Cell that can be mutated through a shared receiver.
sed -e 's/^#\[must_consume\]$/use std::cell::Cell;/' \
    -e 's/struct Pending { request: Box<i64> }/struct Pending { request: Box<dyn Store> }/' \
    -e 's/Box::new(request)/erase(request)/' \
    -e 's/let request = pending.request;/let saved = pending.request.read(); let request = pending.request; assert_eq!(request.read(), 0i64);/' \
    -e 's/\*request/saved/g' "$fixtures/delivery.lkj" > "$tmp/dyn-unmarked.lkj"
cat >> "$tmp/dyn-unmarked.lkj" <<'SOURCE'
trait Store { fn read(&self) -> i64; }
struct Hidden { cell: Cell<i64> }
impl Store for Hidden {
    fn read(&self) -> i64 { self.cell.replace(0i64) }
}
fn erase(request: i64) -> Box<dyn Store> {
    let erased: Box<dyn Store> = Box::new(Hidden { cell: Cell::new(request) });
    erased
}
SOURCE
"$compiler" ir "$tmp/dyn-unmarked.lkj" --no-store -o "$tmp/dyn-unmarked.lkjir"
grep -Fqx 'type "dyn Store" dyn' "$tmp/dyn-unmarked.lkjir"
grep -Fqx 'slot "read" shared 3' "$tmp/dyn-unmarked.lkjir"
grep -Fqx 'type "Hidden" struct move "cell" 29' "$tmp/dyn-unmarked.lkjir"
grep -Fq 'witness owned 25 28 none ' "$tmp/dyn-unmarked.lkjir"
sed 's/type "Pending" struct move/type "Pending" struct consume/' "$tmp/dyn-unmarked.lkjir" > "$tmp/Dyn.lkjir"

cat > "$tmp/expected" <<'OUT'
request=41 done=true r1=true r2=true trace=AB eof=true
request=41 done=false r1=false r2=false trace=AR eof=true
OUT

for caseName in Good Missing Early Drop Omitted Replace Loan Intrinsic Option Cell Dyn; do
    ir="$tmp/$caseName.lkjir"
    proof="$tmp/Bound$caseName.lean"
    "$lean" --run formal/DeliveryRows.lean "$ir" "$proof"
    # Function ID, instruction ordinal within the body, and source token.
    case "$caseName" in
        Good)
            expected='.ok [⟨0,12,"@24:1"⟩,⟨1,10,"@28:1"⟩,⟨2,25,"@40:9"⟩,⟨2,42,"@33:1"⟩]'
            ;;
        Missing) fid=2; ord=13; pos=38:9; diag=E_OBLIGATION; reason='live must-consume obligation' ;;
        Early) fid=2; ord=17; pos=40:9; diag=E_OBLIGATION; reason='live must-consume obligation' ;;
        Drop) fid=1; ord=0; pos=29:19; diag=E_OBLIGATION; reason='live must-consume obligation' ;;
        Omitted) fid=2; ord=24; pos=40:9; diag=E_IR; reason='return leaves a value without an explicit drop' ;;
        Replace) fid=1; ord=1; pos=29:19; diag=E_OBLIGATION; reason='cannot replace an obligation payload' ;;
        Loan) fid=1; ord=0; pos=29:18; diag=E_OBLIGATION; reason='cannot mutably borrow an obligation payload' ;;
        Intrinsic) fid=1; ord=0; pos=29:19; diag=E_OBLIGATION; reason='intrinsics cannot transfer or discharge an obligation' ;;
        Cell)
            expected='.error (.atType 24 "type \"Pending\" struct consume \"request\" 26")'
            pos=1:1; diag=E_OBLIGATION; reason='must-consume payload cannot contain Cell or RefCell'
            ;;
        Dyn)
            expected='.error (.atType 24 "type \"Pending\" struct consume \"request\" 27")'
            pos=1:1; diag=E_OBLIGATION; reason='must-consume payload cannot contain dyn because its concrete storage is erased'
            ;;
        Option)
            expected='.error (.atType 29 "variant \"Some\" \"0\" 24")'
            pos=1:1; diag=E_OBLIGATION; reason='must-consume type cannot be nested or borrowed'
            ;;
    esac
    if [[ $caseName != Good && $caseName != Option && $caseName != Cell && $caseName != Dyn ]]; then
        expected=".error (.atRow ⟨$fid,$ord,\"@$pos\"⟩)"
    fi
    printf 'theorem observed : verdict rows = %s := by rfl\n#print axioms observed\n' "$expected" >> "$proof"
    if [[ $caseName == Good ]]; then
        cat >> "$proof" <<'LEAN'
theorem allLiveAccounted : AccountedFile rows := file_accounts (by rfl)
#print axioms allLiveAccounted
LEAN
    fi
    compile "Bound$caseName" "$proof"
    for engine in check native interpreter; do
        args=(run "$ir" --engine "$engine")
        [[ $engine != check ]] || args=(check "$ir")
        rc=0
        "$compiler" "${args[@]}" --no-store >"$tmp/out" 2>"$tmp/err" || rc=$?
        if [[ $caseName == Good ]]; then
            [[ $rc == 0 && ! -s $tmp/err ]]
            if [[ $engine == check ]]; then [[ ! -s $tmp/out ]]; else cmp "$tmp/expected" "$tmp/out"; fi
        else
            [[ $rc == 1 && ! -s $tmp/out && $(wc -l < "$tmp/err") == 1 ]]
            grep -Fq "$ir:$pos: $diag " "$tmp/err"
            grep -Fq "$reason" "$tmp/err"
        fi
    done
    printf '%s: %s (check, native, interpreter)\n' "$caseName" "$expected"
done
