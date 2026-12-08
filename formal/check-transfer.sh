#!/usr/bin/env bash
# Cross-check actual decoder effects against the production reader and the
# checker-private scalar fact transfer. Build only a small audit executable,
# not another compiler. All generated material stays in the witness directory.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $# == 2 ]] || { echo "usage: $0 FIXTURE_DIR OLEAN_DIR" >&2; exit 2; }
fixtures=$(realpath "$1")
olean=$(realpath "$2")
lean=$(command -v "${LEAN:-lean}")
compiler=$(realpath "${LKJSCRIPT_COMPILER:-target/lkjscript}")
export LEAN_PATH="$olean"
out=$(mktemp -d "$fixtures/transfer.XXXXXX")
helper="$out/helper"
mkdir -p "$helper" "$out/source"
cp src/{ir,ir_text,diagnostic}.lkj "$helper"
# Preserve the actual transfer and its dependency definitions verbatim.
# The subsequent CFG/call analysis is irrelevant to one-instruction kills.
awk '
    /^fn transfer\(/ { active=1 }
    { print }
    active && /^}$/ { found=1; exit }
    END { if (!found) exit 1 }
' src/check/kernel/spec_flow.lkj > "$helper/spec_flow.lkj"
cat formal/transfer-oracle.lkj >> "$helper/spec_flow.lkj"
cat > "$helper/main.lkj" <<'LKJ'
mod ir;
mod ir_text;
mod diagnostic;
mod spec_flow;
pub fn main(mut input: Stdin, mut output: Stdout) {
    let text = String::from_utf8(input.read_to_end().unwrap()).unwrap();
    let program = match ir_text::read(&text) {
        Ok(program) => program,
        Err(diagnostic) => panic!("{}", diagnostic.message),
    };
    output.write(spec_flow::audit(&program.functions[0usize]).as_bytes());
}
LKJ
(cd "$helper" && "$compiler" build main.lkj --no-store --grant input --grant output -o oracle)
cp formal/examples/points/transfer-move.lkj "$out/source/"
(cd "$out/source" && "$compiler" ir transfer-move.lkj --no-store -o "$out/move.lkjir")
"$compiler" check "$out/move.lkjir" --no-store

"$lean" -DwarningAsError=true -o "$olean/TransferAudit.olean" formal/TransferAudit.lean
proof="$out/TransferCases.lean"
cat > "$proof" <<'LEAN'
import TransferAudit
set_option maxRecDepth 32768
set_option maxHeartbeats 2400000
open Lkj.Bounds Lkj.Bounds.Audit
LEAN
for name in Base Descriptor Branch Move; do
    case "$name" in
        Base) ir="$fixtures/range-base.lkjir";;
        Descriptor) ir="$fixtures/range-descriptor.lkjir";;
        Branch) ir="$fixtures/range-branch.lkjir";;
        Move) ir="$out/move.lkjir";;
    esac
    "$compiler" check "$ir" --no-store
    "$lean" --run formal/QuoteIR.lean "$ir" "$out/$name.quoted.lean" Init
    "$helper/oracle" < "$ir" > "$out/$name.oracle.lean"
    {
        echo "namespace $name"
        sed -n '/^def rows/,$p' "$out/$name.quoted.lean"
        cat "$out/$name.oracle.lean"
        echo "end $name"
        echo "theorem ${name}Rows : auditRows $name.rows 0 $name.oracle = true := by decide"
        if [[ $name != Move ]]; then
            echo "theorem ${name}Loop : auditLoop $name.rows 0 $name.oracle = true := by decide"
        fi
    } >> "$proof"
done
cat >> "$proof" <<'LEAN'
theorem allShapes : coverage (Base.oracle ++ Descriptor.oracle ++ Branch.oracle ++ Move.oracle) = true := by decide
#print axioms BaseRows
#print axioms BaseLoop
#print axioms DescriptorRows
#print axioms DescriptorLoop
#print axioms BranchRows
#print axioms BranchLoop
#print axioms MoveRows
#print axioms allShapes
LEAN
"$lean" -DwarningAsError=true -o "$out/TransferCases.olean" "$proof" | tee "$out/positive.log"
"$lean" -DwarningAsError=true -o "$out/TransferRoles.olean" formal/TransferRoles.lean | tee -a "$out/positive.log"
awk '/depends on axioms:/ {
    names=substr($0,index($0,"axioms:")+7)
    gsub(/propext|Quot[.]sound|,| |\[|\]/, "", names)
    if (length(names)) exit 1
}' "$out/positive.log"

# Compile each mutant independently so an elaboration error or an unrelated
# import failure cannot pass a negative control. Reuse the exact quoted files
# and independent oracle. The mutant must falsify the row agreement assertion.
mutation() {
    local name=$1 expression=$2 namespace=$3 dir="$out/$1"
    mkdir "$dir"
    sed "$expression" formal/BoundsFacts.lean > "$dir/BoundsFacts.lean"
    if cmp -s "$dir/BoundsFacts.lean" formal/BoundsFacts.lean; then
        echo "mutation $name did not change the decoder" >&2; return 1
    fi
    (
        export LEAN_PATH="$dir:$olean"
        "$lean" -DwarningAsError=true -o "$dir/BoundsFacts.olean" "$dir/BoundsFacts.lean" > "$dir/compile.log" 2>&1
        "$lean" -DwarningAsError=true -o "$dir/TransferAudit.olean" formal/TransferAudit.lean >> "$dir/compile.log" 2>&1
        if "$lean" -DwarningAsError=true "$proof" > "$dir/rejected.log" 2>&1; then
            echo "mutation $name escaped the cross-check" >&2; exit 1
        fi
        # Lean's diagnostic identifies the false proposition, not just a
        # generic nonzero exit. The fixture's namespace occurs in its names.
        grep -Fq "auditRows $namespace.rows 0 $namespace.oracle = true" "$dir/rejected.log"
        grep -Fq "tactic 'decide' proved that the proposition" "$dir/rejected.log"
    )
    echo "transfer control $name: rejected by row agreement"
}
mutation assign-swap '/^  | \["assign", a, d\]/s/(← natToken d) (← natToken a)/(← natToken a) (← natToken d)/' Base
mutation binary-drop '/^def transfer :/,/^def /{
    /^  | \["binary", d, /{s/, b\]/, _\]/;n;s/, ← natToken b\]$/\]/;}
}' Base
mutation borrow-base '/^  | \["borrow", d, /{s/, a, "deref"/, _, "deref"/;s/, ← natToken a\]$/\]/;}' Descriptor
mutation range-base '/^  | \["view-range", d, /{s/, s, "deref"/, _, "deref"/;n;s/, ← natToken s\]$/\]/;}' Descriptor
printf 'ok transfer row/loop agreement, all shapes and four decoder mutations (%s)\n' "$out"
