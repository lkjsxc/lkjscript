"""Replay the production map builders on opcode projections of the raw fixtures."""

from pathlib import Path
import re
import subprocess
import sys


def function_source(source, visibility, name):
    pattern = rf"^{re.escape(visibility)} (fn {name}\b.*?)^\}}"
    match = re.search(pattern, source, flags=re.MULTILINE | re.DOTALL)
    return match[1] + "}"


def opcode_rows(path, function):
    body = re.search(rf'^fn "{re.escape(function)}" .*?^endfn$', path.read_text(),
                     flags=re.MULTILINE | re.DOTALL)[0]
    return [line.split()[1:] for line in body.splitlines() if line.startswith("@")]


def instruction(row):
    op, *args = row
    if op in ("if", "return"):
        operand = "condition" if op == "if" else "src"
        return f"Op::{op.title()} {{ {operand}: {int(args[0])}usize }}"
    if op in ("continue-to", "break-to"):
        variant = op.title().replace("-", "")
        return f"Op::{variant} {{ depth: {int(args[0])}usize }}"
    if op in ("else", "end", "loop", "break", "continue"):
        return f"Op::{op.title()}"
    if op == "trap":
        return "Op::Trap { message: \"trap\".to_string() }"
    return "Op::Plain"


def observer(out):
    fixture = Path("formal/vec-field-loan")
    flow = Path("src/check/kernel/spec_flow.lkj").read_text()
    interpreter = Path("src/interpreter.lkj").read_text()
    declarations = re.search(
        r"(?m)^(#\[derive[^\n]*\]\npub\(super\) enum Edge[^\n]*\nstruct Frame[^\n]*)", flow
    )[1].replace("pub(super) ", "", 1)
    text = [
        fixture.joinpath("control-observe.lkj").read_text(),
        declarations,
        function_source(flow, "pub(super)", "edges"),
        function_source(interpreter, "pub(crate)", "control_jumps"),
        "pub fn main(mut world: World) {",
        "    let mut out = world.stdout();",
    ]
    for label, path, function in (
        ("push", out / "Push.lkjir", "record"),
        ("incoming", out / "Incoming.ordinary.lkjir", "record"),
        ("targeted", out / "TargetedLoop.lkjir", "probe"),
        ("sentinel", fixture / "control-sentinel.lkjir", "probe"),
    ):
        text.append(f'    out.write(b"{label}\\n");')
        text.append("    show(&mut out, vec![")
        text.extend(f"        Instruction {{ op: {instruction(row)} }},"
                    for row in opcode_rows(path, function))
        text.append("    ]);")
    return "\n".join([*text, "}", ""])


def quote(output):
    lean = ["import ControlMap", "", "namespace ControlObservations", ""]
    sections = iter(output.splitlines())
    for label in sections:
        if label not in ("push", "incoming", "targeted", "sentinel"):
            raise ValueError(f"unexpected body {label!r}")
        edges = []
        jumps = []
        for line in sections:
            if line == "done":
                break
            edge, jump = line.split()
            tag, _, target = edge.partition(":")
            edges.append(f".{tag}" + (f" {int(target)}" if target else ""))
            jumps.append("none" if jump == "-" else f"some {int(jump)}")
        lean.append(f"def {label}Edges : List ControlMap.CheckerEdge := [{', '.join(edges)}]")
        lean.append(f"def {label}Jumps : List (Option Nat) := [{', '.join(jumps)}]")
    lean.extend(["", "end ControlObservations", ""])
    return "\n".join(lean)


compiler, output = sys.argv[1:]
out = Path(output)
source = out / "control-observer.lkj"
source.write_text(observer(out))
binary = out / "control-observer.elf"
subprocess.run([compiler, "build", source, "--no-opt", "--no-store", "-o", binary], check=True)
observed = subprocess.check_output([binary], text=True)
(out / "control-maps.txt").write_text(observed)
(out / "ControlObservations.lean").write_text(quote(observed))
