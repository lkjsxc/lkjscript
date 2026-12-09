# Status — 2026-12-09

## Compiler

- One opcode table drives scalar-fact invalidation and Lean transfer decoding.
  The gate checks 48 fields, loans and slots.
- Direct calls refuse provable overflow.
- [Unit laws](units.md) replay scalar and nominal witnesses cold and warm.
  Reader models compare payload and cursor on each exit.
- Generic function items are callable. Diagnostics locate arguments or name lending callees.
- Trait defaults and mixed-type operators lower to checked calls.
  [Operator cases](../tests/conformance/operator_traits/)

[Refusal yield](refusal-yield.md) · [Authenticated unit refusal yield](refusal-yield-units.md)

- Both engines enforce guards across units. Source proofs include local fields.
  [Specifications](language.md#function-specifications)
- [Ceilings](language.md#declared-authority-ceilings) preserve callers after in-ceiling edits.
- [Arena brands](language.md#branded-arena-handles) refuse foreign handles.
- World pipes and Unix listeners run on both engines. [Capabilities](language.md#world-and-capabilities)
- Borrowed and owned dyn passed five IR refusals and 24 Rust drop-order comparisons.
  [Trait objects](language.md#owned-trait-objects)
- Seals require membership. `?Drop` pairs and vectors transfer linear owners.
  Borrowed batches append and must settle.
  [IR](ir.md) · [Batch](../tests/beyond-census/17-commit-protocol/NOTE.md)
- Nongeneric derives on sealed nominals link from their defining units.
  Local generic struct members use ordinary membership checks.
  [Unit linkage](units.md#real-compiler-checker-partition) · [Package checks](units.md#checked-generic-families)
- Private edits preserve clients of sealed Reader, Stack and Vault packages.
  [Package rule](../formal/package-rule.md)
- Authenticated packages bind ordered owned pairs and prove concrete Ord
  comparisons for integers and small fieldless enums.
  [Package checking](ir.md#checked-owned-family-packages)
- Const nominal types and checked array products lower to monomorphic IR.
  [Contract](language.md#inference-generics-and-traits)
- `disjoint_mut(i, j)` lends Vec, array and slice elements from the owner.
  Affine `swap_remove` and `insert` use checked source operations.
  [Qualification](../tests/disjoint-loans/README.md)
- Ordinary lifetimes carry two checked disjoint mutable results from one exclusive input.
  [Return contracts](../tests/transport/README.md)
- Source BinaryHeap and stable Vec sort_by_key preserve affine payloads.
  [Ordering, permutation and cleanup](../tests/collection-ordering/README.md)
- Fixed arrays support consuming iteration. Cleanup refuses mixed whole and partial moves.
  [Drop and refusal controls](../tests/affine-arrays/README.md)
- Private checker edits reuse neighboring units.
  [Checker partition](units.md#real-compiler-checker-partition)
- Warm replay took 9.52 s and parsing reused 312/313 packs.
  [Warm recheck](../bench/compiler-warm-check.md) · [Unit scale](../bench/unit-scale.md)
- `contracts-unchanged` accepts moved guards and atomically refuses graph edits or deletion.
  [Checked editing](structure.md#inspecting-function-specifications)
- Checked cells preserve 112 objects and 7,352 item identities.
  [Pinned census](real-programs.md#checked-cells-in-the-pinned-census)
- Stranger ran 51 submissions on 49 inputs. Five repeats passed.
  [Benchmark](../bench/compiler-stranger.md#full-luna-commands-repeat)

## Next

Extend witness coverage before library-scale packages. Measure definition-only
replay and unspecialized bodies.

Prove callable input regions.
Lending `Fn` and `FnMut` use checked argument origins on both engines.
[Declared regions and closures](language.md#declared-regions-and-closures)

## Programs

Authenticated `components`/`app` document: native/whole-interpreter output
parity, in-ceiling method edit rechecks only components, predicate/authority
changes reject stale authenticated imports.

<!-- numeric-evidence-v1 sha256:53c52136581be3be25a96ff0bfa4e7077207da1e8f75548cc3aaa456e746a484 -->

The numeric evidence is bound by the canonical digest. Bootstrap starts from published core128 native fd83ea00de8b306e44534b50bdee0da47464e2c096a36c2567e2699a2cb1ec86 and seed 4bbd931edf8422044cb61acfc6c3c4fba580a0d61e7283474ba624b9696f90a3. First and reproduced numeric generations are byte-identical; final acceptance accounting is bits: reused exact first-producer evidence, rhs: reused exact first-producer evidence, range: reused exact first-producer evidence. Core34/strict76 and parent CI are retained history, not fresh numeric proof.

The published [core source facade](../bench/core-facade.md) and its earlier runtime/source slices remain the parent proof at core128, with independently verified completed gate and witness CI.
The current [ordinary numeric source traits](../bench/numeric-traits.md) proof has 37/74 focused routes, 13 Rust values and 24 verdicts (20 matching refusals plus four conservative boundaries), and 200/400 prior routes. First bits/RHS/range evidence and final exact-producer reuse are counted separately.
The actual four-worker full gate passes in 1382.636 seconds with 6840 fresh case requests and zero request reuse. Its current IR artifact records 128 mutants and 0 findings. The separate real-program run passes 18 provenance controls, eight original Levenshtein tests on each engine, and 7,239 native corpus rows. Pending populations remain in their separate raw receipts; they are not added together.
Twelve unchanged-source observations across six projected roots give nom 45 -> 45 classified, 0 prior-unclassified, 0 recovery; dom 39 -> 39 classified, 0 prior-unclassified, 0 recovery; sozu 968 -> 968 classified, 34 prior-unclassified, 18 recovery. The actual changed diagnostic-stream count is 0; new unclassified identities are zero. Original source/projection bytes are unchanged. These refusals do not admit a whole foreign root or execute nom's own tests.
The ordinary numeric slice retains its declared trait/application identity and source obligations. Later receiver, regional, static-field, function-item, equality, callable and associated-implication work is not claimed by this landing. Exact-head numeric hosted CI remains a later publication observation.
