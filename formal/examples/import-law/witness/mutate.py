"""Prepare a compiler with four independently selected replay defects."""
import argparse
from pathlib import Path


def replace(path, old, new):
    source = path.read_text()
    if source.count(old) != 1:
        raise SystemExit(f"Expected one anchor in {path}: {old}")
    path.write_text(source.replace(old, new))


parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("scratch", type=Path, help="disposable source tree extracted with git archive")
tree = parser.parse_args().scratch.resolve()
if (tree / ".git").exists() or not (tree / "AGENTS.md").is_file():
    parser.error("scratch must name an extracted source tree without Git metadata")
law = tree / "src/driver/units/law.lkj"
model = law.with_suffix("") / "model.lkj"
transition = law.with_suffix("") / "transition.lkj"
harness = tree / "tools/witness-law-test.sh"
law.write_text(law.read_text() + """
fn selected_mutant(program: &ir::Program, marker: &str) -> bool {
    for source in &program.sources {
        if source.contains(marker) { return true; }
    }
    false
}
""")
replace(
    model,
    "unit_id != 0usize || !entry_imports.contains(&*function)",
    'unit_id != 0usize || (!entry_imports.contains(&*function) && !super::selected_mutant(&program, "witness-law-misbinding."))',
)
replace(
    model,
    "let provider = selected(store, records, &binding.unit)?;",
    """let mut provider = selected(store, records, &binding.unit)?;
                    if binding.unit == "witness" && super::selected_mutant(&program, "witness-law-stale.") {
                        let cache = "experiment-replay-stale";
                        let identity = &binding.interface_identity;
                        if let Some(bytes) = store.get(cache, identity) {
                            provider.program = crate::ir_binary::read(&bytes).unwrap();
                        } else {
                            store.put(cache, identity, &crate::ir_binary::write(&provider.program));
                        }
                    }""",
)
replace(
    transition,
    "model && !exclusive && variants.iter().all(|variant| variant.fields.is_empty())",
    """model && !exclusive && (variants.iter().all(|variant| variant.fields.is_empty()) ||
            super::selected_mutant(program, "witness-law-payload."))""",
)
replace(
    transition,
    "if !supported {",
    'if !supported && !(f.name == "witness::index" && super::selected_mutant(program, "witness-law-shallow.")) {',
)
replace(harness, "witness-law.XXXXXX", 'witness-law-${LKJSCRIPT_WITNESS_MUTANT}.XXXXXX')
