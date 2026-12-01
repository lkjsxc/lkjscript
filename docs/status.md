# Status — 2026-12-01

## Compiler

- Scalar/length contracts: type-generic free functions, engines, units, queries.
  [Function specifications](language.md#function-specifications)
- Authority ceilings cover functions, traits, dyn/shared callables and owned-dyn
  cleanup. Unit ceilings preserve callers after in-ceiling host edits.
  [Authority ceilings](language.md#declared-authority-ceilings)
- Borrowed and owned trait objects run on both engines. The owned suite passed
  five IR refusals and 24 drop-order observations against Rust, with a byte-identical
  stored-seed fixed point. The document revision exercises arena edits, owned
  dynamic components and an explicit output ceiling.
  [Borrowed objects](language.md#borrowed-trait-objects),
  [owned objects](language.md#owned-trait-objects),
  [document revision](../examples/README.md#document-revision)
- Authenticated units recheck `revision` and reuse `app` on document edits.
  Compiler method edits elaborate/check one definition/body (42.03 to 9.52 s).
  Compact topology cuts paired warm means 7.06%. Authored parse packs reuse
  312/313 files; paired parse 2.216 to 0.966 s, wall 7.828 to 6.803 s.
  Producer-only literal-edit resolution replay cuts paired resolve 0.652 to
  0.236 s, wall 5.840 to 5.423 s. Warm and cold IR exports agree.
  [Unit contracts](units.md), [warm re-check](../bench/compiler-warm-check.md), [unit scale](../bench/unit-scale.md#at-fixed-checking-frontier)
- Checked edits replace calls and insert statements. File outlines resolve to checked identities.
  Stranger baselines had 51 submissions across 49 gate inputs. Changed first
  proposals in files/commands were 15/0 for Luna and 20/13 for Astra. The full
  Luna commands repeat had 5/20 changed first proposals, all checker-passing.
  The case 06 replay request shrank from 7,526 to 998 bytes. Insertion repeats
  scored 2/3 and 1/3 from a baseline of 1/3. Request/apply guidance moved changed
  checker-passing first submissions for 07/19 from 0/2 to 3/4.
  [Checked editing](structure.md), [Stranger benchmark](../bench/compiler-stranger.md#full-luna-commands-repeat)
- The unchanged-source census is an integration measurement. Checked cells
  preserve 112 checked objects and 7,352 item identities. Recovery inside
  refused roots is frozen at its existing guarantees.
  [Census](real-programs.md#checked-cells-in-the-pinned-census),
  [Compiler rules](compiler-rules.md#recovery-in-refused-roots-frozen)
- The required native and real-program host-tool checks share an exact-revision
  release attempt. The Rust witness is advisory.
  [Recorded hosted check](https://github.com/lkjsxc/lkjscript/actions/runs/45602127307/attempts/1)

## Next

- Finish the historical stranger gates and the frozen-help repeats in separate
  four-worker windows. Prioritize completed changes through commands.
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

<!-- numeric-evidence-v1 sha256:53c52136581be3be25a96ff0bfa4e7077207da1e8f75548cc3aaa456e746a484 -->

The actual source checkpoint, independent source review, completed unchanged-source census and review, and current full gate are bound by the canonical evidence digest above. Bootstrap starts from published core128 native fd83ea00de8b306e44534b50bdee0da47464e2c096a36c2567e2699a2cb1ec86 and seed 4bbd931edf8422044cb61acfc6c3c4fba580a0d61e7283474ba624b9696f90a3. The initial and refreshed logs record no automatic seed bridge. First and reproduced numeric generations are byte-identical; final acceptance accounting is bits: reused exact first-producer evidence, rhs: reused exact first-producer evidence, range: reused exact first-producer evidence. Core34/strict76 and parent CI are retained history, not fresh numeric proof.

The published [core source facade](../bench/core-facade.md) and its earlier runtime/source slices remain the parent proof at core128, with independently verified completed gate and witness CI.
The current [ordinary numeric source traits](../bench/numeric-traits.md) proof has 37/74 focused routes, 13 Rust values and 24 verdicts (20 matching refusals plus four conservative boundaries), and 200/400 prior routes. First bits/RHS/range evidence and final exact-producer reuse are counted separately.
The actual four-worker full gate passes in 1382.636 seconds with 6840 fresh case requests and zero request reuse. Its current IR artifact records 128 mutants and 0 findings. The separate real-program run passes 18 provenance controls, eight original Levenshtein tests on each engine, and 7,239 native corpus rows. Pending populations remain in their separate raw receipts; they are not added together.
Twelve unchanged-source observations across six projected roots give nom 45 -> 45 classified, 0 prior-unclassified, 0 recovery; dom 39 -> 39 classified, 0 prior-unclassified, 0 recovery; sozu 968 -> 968 classified, 34 prior-unclassified, 18 recovery. The actual changed diagnostic-stream count is 0; new unclassified identities are zero. Original source/projection bytes are unchanged. These refusals do not admit a whole foreign root or execute nom's own tests.
The ordinary numeric slice retains its declared trait/application identity and source obligations. Later receiver, regional, static-field, function-item, equality, callable and associated-implication work is not claimed by this landing. Exact-head numeric hosted CI remains a later publication observation.
