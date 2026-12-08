# Status — 2026-12-07

## Compiler

- `build-units` replays pinned scalar laws before publication.
  [Import contract](units.md#required-scalar-import-laws)
- Trait type defaults and heterogeneous operators lower to checked calls.
  [Operator cases](../tests/conformance/operator_traits/)

[Refusal yield](refusal-yield.md) · [Authenticated unit refusal yield](refusal-yield-units.md)

- Scalar, view and owned Vec/String guards run on both engines and survive
  authenticated units, including generic, inherent and trait guards.
  [Specifications and checked bounds](language.md#function-specifications)
- Authority ceilings cover functions, traits, callable dispatch and owned-dyn
  cleanup. In-ceiling host edits preserve callers. [Contracts](language.md#declared-authority-ceilings)
- World pipes and Unix listeners run on both engines. [Capabilities](language.md#world-and-capabilities)
- Borrowed and owned dyn passed five IR refusals, 24 Rust drop-order comparisons
  and the seed fixed point. [Trait objects](language.md#owned-trait-objects)
- Checked packages specialize sealed `Vault<T>` make/take at opaque owning T.
  Private edits preserve admission and change native keys. The linked-unit
  interpreter checks frame isolation. Lean covers straight-line make/take
  and one payload transfer on normal return.
  [Package rule and proof scope](../formal/package-rule.md) · [D1 limits](../formal/generic-owners.md)
- Const nominal types and checked array dimension products lower to monomorphic IR.
  [Contract](language.md#inference-generics-and-traits)
- `disjoint_mut(i, j)` creates checked owner-bound element loans for Vec, arrays
  and slices. Affine `swap_remove` and `insert` use checked source operations.
  [Qualification](../tests/disjoint-loans/README.md)
- Source BinaryHeap and stable Vec sort_by_key preserve affine payloads.
  [Ordering, permutation and cleanup](../tests/collection-ordering/README.md)
- Fixed arrays support consuming iteration, literal-slot moves and cleanup.
  [Drop and refusal controls](../tests/affine-arrays/README.md)
- A private checker body edit reuses both neighboring units. Persistent body
  claims cannot establish admission.
  [Checker partition](units.md#real-compiler-checker-partition)
- Units recheck `revision` and reuse `app`. One method replay took 9.52 s
  (was 42.03 s). Warm parsing reuses 312/313 packs and relocates suffixes.
  [Warm recheck](../bench/compiler-warm-check.md) · [Unit scale](../bench/unit-scale.md)
- `contracts-unchanged` accepts moved guards and refuses changed or deleted
  graphs atomically. [Checked editing](structure.md#inspecting-function-specifications)
- Checked cells preserve 112 checked objects and 7,352 item identities.
  [Pinned census](real-programs.md#checked-cells-in-the-pinned-census)
- Stranger ran 51 submissions on 49 inputs. Five repeated commands passed.
  [Benchmark](../bench/compiler-stranger.md#full-luna-commands-repeat)
- Copied harnesses derive closure. Explicit roots check dependencies.
- fc41b8a1 passed all 13 jobs. [Archive check](https://github.com/lkjsxc/lkjscript-archive/actions/runs/47727461559/attempts/1)

## Next

Bind constrained callees and witnesses before library-scale packages. Measure
definition-only replay and unspecialized bodies.

Follow with named function values.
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
