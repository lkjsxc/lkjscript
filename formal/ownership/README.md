# Disjoint ownership models

Run `LEAN=/path/to/lean bash formal/check-ownership.sh` with Lean 4.19.0 and a
bootstrapped compiler. Set `LKJSCRIPT_COMPILER` to select a different binary.
The runner checks the proof axioms, exercises closed controls, and recompiles
the inclusive bounds mutant against its named counterexample. It quotes the
entire checked or refused fixture file and binds function-table index, numeric
instruction offset, and operands for the modeled points. The production checker
and both engines independently check the fixture verdicts. Logs and quoted
files stay under `target/formal-ownership.*`.

- [Disjoint selection](../DisjointSelection.lean) checks distinct, in-bounds
  indices before returning a split. [Live partition paths](../SplitPartitions.lean)
  prove that opposite children at the first different edge are disjoint under
  guarded acquisition. The live inventory includes descendants retained in
  scoped effects. A trap at the index guard exposes neither child.

The model transcribes the pre-selection guard for flat indices in the production
interpreter. The emitted fixture binds the intrinsic and result fields. The raw
twins tie the guard to the declared extent and index definitions in the same
function. They exercise equal indices and both bounds failures.

The partition proof assumes type-checked operations, resolved aliases, faithful
logical layout and a complete live-path inventory. The bindings cover logical IR
sites and operations. Native bytes and allocation failures are outside the proof.
