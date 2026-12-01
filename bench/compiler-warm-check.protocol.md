# One-body warm re-check protocol

Run from the checkout with a bootstrapped native producer and GNU `time`,
`timeout`, Bash and `jq` available:

```sh
TMPDIR=/dev/shm bash bench/compiler-warm-check.sh target/lkjscript 9c8db30f9
```

The second argument selects the source revision and defaults to `HEAD`. The
harness copies the producer and extracts `src/`, `library/` and the native
document example from that revision into private scratch space. All edits,
stores and the ephemeral store key live in scratch. Compiler digest and source
revision appear above the table. The store's 2 GiB disk quota accommodates
semantic snapshots for both compiler variants. It sets no process memory cap.

## Specimens and order

1. Check `examples/document_tree/main.lkj` with ordinary `check`. In the
   implementation of `Component::lay_out` for `Heading`, change the two-byte
   heading prefix from `# ` to `> `. The separately run control changes only
   the trait's `lay_out` authority ceiling from empty to `stdout_write`.
2. Repeat on the same document code with `check-units`. Move the original
   `main` to `app`, and export `revise` from `revision` for `app` to call.
   `revision` retains the trait, its implementations, dyn construction and
   traversal. The manifest declares `app=revision`. The measured boundary is
   between the revision algorithm and its output caller.
3. Check `src/main.lkj` with ordinary `check`. In `driver::Stats::finish`,
   change the emitted JSON route label from `compiler` to `frontend`. The
   edit preserves the literal length, the method contract and the caller.
   The compiler is checked as its authored root, with all its source modules.
4. Change the integer literal in a generic method in a small standalone root.
   Check that the warmed store still takes the full elaboration path.

Each route checks the baseline into an empty store, checks the unchanged
baseline again, overwrites the same source path with the body edit and checks
it against the warmed baseline store. It then checks the exact edited input
in a separate empty store. For the document control, the script restores the
original body and applies the independent ceiling edit, then checks that
input once against the warmed store and once against an empty store. Each
cell is one invocation. OS file cache stays in its observed state. There is
one compiler process at a time and a generous nontermination watchdog. GNU
`time` records wall time and peak process RSS. The table includes all three
load-average windows immediately before and after each sample.

The ordinary checker reports fresh frontend definition count and reused
independent IR body proofs. The script subtracts proof hits from the final
IR function count and checks that count against separate checked IR exports.
For each ordinary root, it warms a separate store with an `ir` export of the
baseline, then exports the edited bytes against that store and with `--no-store`.
It requires byte-identical IR and confirms that the warmed export elaborates as
many fresh definitions as the warmed check.
It compares all exported bytes outside the edited implementation's
instructions and requires exactly one changed implementation. For the ordinary
authority refusal, the lowered body count stands in for the admitted IR count
because the checker checks local bodies before reporting authority failure.
Proof reuse still runs shared validation and required authority derivation.
The unit route reports authenticated units checked and reused. The manifest has only two
units. A changed `revision` source requires that unit to be checked, so a
single fresh check and a single reuse identify `revision` and `app`
respectively. A dash means the command did not produce that count or phase.
`frontend_ms` sums loading/parsing, resolution, typing and IR construction
for ordinary checks, and loading plus elaboration for `check-units`.
`checker_ms` is the reported IR checker or unit checker phase. These are
instrumented phase timings, separate from process wall time.

## Authority and execution controls

For each admitted baseline and edit, build an authenticated semantic
snapshot and issue `query --kind authority` pinned to that snapshot. Compare
the checked authority fact lines byte for byte for both callers of interest
in each root: `revise` and `main` in the document, `driver::main` and `main`
in the compiler. Snapshot headers identify different input versions.

The document must match the committed output in the baseline on the native
and interpreter engines. The edited output replaces only the heading marker
in that oracle. Both variants also run as linked unit builds. The ceiling
control must refuse in `revise` through the `lay_out` dynamic slot on both
execution routes, ordinary check and index, and unit check and build. The
refused index and link must leave no output artifact. The compiler help
probe runs the indexed native artifact and the independently exported IR
through the interpreter. It checks identical help text on both engines and
looks for the variant's route label in the emitted JSON.

The check timings exclude IR exports, index construction and execution controls.
Compare producer binaries on the same host with the same source revision and
scratch filesystem. The load windows show contention during each sample.
