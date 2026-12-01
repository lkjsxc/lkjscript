# Status — 2026-12-02

## Compiler

[Refusal yield](refusal-yield.md)

- Scalar, view and owned Vec/String guards support entry snapshots and exact widened `usize` deltas.
  Generic, inherent and trait guards run on both engines and survive authenticated units.
  [Specifications](language.md#function-specifications)
- Authority ceilings cover functions, traits, dyn/shared callables and owned-dyn
  cleanup. Unit ceilings preserve callers after in-ceiling host edits.
  [Authority ceilings](language.md#declared-authority-ceilings)
- Borrowed/owned dyn passes 5 IR refusals, 24 Rust drop-order comparisons and seed fixed point.
  [Borrowed objects](language.md#borrowed-trait-objects), [owned objects](language.md#owned-trait-objects), [document revision](../examples/README.md#document-revision)
- Units recheck `revision`, reuse `app`. Method edits: one definition/body,
  42.03 to 9.52 s. Compact topology: -7.06% warm wall. Parse packs: 312/313
  reused, parse 2.216 to 0.966 s, wall 7.828 to 6.803 s. Arithmetic and
  renames replay one body. Shifted expression/pattern/block parse suffixes
  relocate; other bases stay exact. Shifted frontend topology still misses.
  [Unit contracts](units.md), [warm re-check](../bench/compiler-warm-check.md), [unit scale](../bench/unit-scale.md#at-fixed-checking-frontier)
- `contracts-unchanged` guards checked edits. Moved guards pass and changed or deleted graphs refuse atomically.
  [Checked editing](structure.md#inspecting-function-specifications)
- Stranger: 51 submissions/49 inputs. Changed first files/commands Luna 15/0, Astra 20/13. Luna commands repeat 5/20, all passed.
  Case 06 replay 7,526 to 998 bytes. Insertion repeats 2/3, 1/3 (baseline 1/3). Guidance 07/19, 0/2 to 3/4.
  Cross-layer change-surface query (c327418ed, reverted): 0/4 blockers resolved; changed checker passes 5/14 to 3/14, bytes/pass 246,928 to 601,968. Next: select the particular declarations and check small edits inside large bodies.
  [Stranger benchmark](../bench/compiler-stranger.md#full-luna-commands-repeat)
- Checked cells preserve 112 checked objects and 7,352 item identities in the unchanged-source census. Refused-root recovery stays frozen.
  [Census](real-programs.md#checked-cells-in-the-pinned-census), [Compiler rules](compiler-rules.md#recovery-in-refused-roots-frozen)
- Native gate, real-program host tools and advisory Rust witness all passed on
  main at `6de4aa35c`. Releases require the gate and host tools in one attempt.
  [Hosted check](https://github.com/lkjsxc/lkjscript/actions/runs/46648382058/attempts/1)

## Next

- Finish historical stranger gates and frozen-help repeats in separate
  four-worker windows; prioritize completed changes through commands.
- Repeat fixed-frontier unit timings and measure warm checkpoint overhead as
  the source root grows. Keep package principals through imported generic
  instantiation and package-wide authority as compiler handoffs.
- At integration, remeasure the 254 prior Ref observations with borrowed dyn and
  checked cells together. Measure the opaque HTTPS capture and enum glob demand
  separately. Keep binding-pattern disagreements explicit. Compare a safe string
  split and prove the affected impl selection in the pinned nom root.
- Add pure `from_raw_os_error` through the ordinary standard-value provider.
  Keep projected slice-key indexing and VecDeque/BTreeMap Index on the library
  frontier. Real-program refusals precede optimizer work.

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
