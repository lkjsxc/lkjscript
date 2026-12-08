# Beyond-Rust census on the combined successor

Measured revision `f2ac1535886b23e1a29d9f3ee60e17053aa55367`. The main-push run passed the required gate and the real-program host job. [Exact base check](https://github.com/lkjsxc/lkjscript/actions/runs/48111903211/attempts/1)

The stored seed reproduced compiler SHA-256
`e43fd56222fdb649971d76c48fdea377bf9dfb8fb3542838f129f39d743bd375`.
The 17-entry `--check` run returned **11 beyond, five gaps, one unsupported, zero drift**.
Of 33 wrong twins, 25 were refused and eight published. The refusals were 12
kernel, two publication, and 11 producer. The provider-refactor control passed.
[Raw scorer output](observations-f2ac153588.tsv)

## Refusing layer by twin

The scorer checks each right program before scoring its twins. The unit twins replace the provider in a warm build with the same store and output path. A refusal must preserve the preceding ELF. Each recorded refusal matches the expected code and any reason in the fixture.

**Kernel** identifies independent checked-IR admission, including whole-program authority and ownership. **Publication** identifies a refusal of the selected authenticated provider against the unchanged client's ceiling, using the same effect checker with imported summaries. **Producer** identifies source loading, syntax, elaboration, or source-only checks. A dash means the twin passed admission. Runtime guards still apply to admitted twins.

| Twin | Expected | Actual | Refusing layer |
| --- | --- | --- | --- |
| 01 [wrong-trace](01-pure-parser/wrong-trace.lkj) | refuse `E_AUTHORITY` | refused `E_AUTHORITY` | kernel |
| 01 [wrong-transitive](01-pure-parser/wrong-transitive.lkj) | refuse `E_AUTHORITY` | refused `E_AUTHORITY` | kernel |
| 02 [wrong-env-token](02-ambient-authority/wrong-env-token.lkj) | refuse `E_CAPABILITY` | refused `E_CAPABILITY` | producer |
| 02 [wrong-exfiltrate](02-ambient-authority/wrong-exfiltrate.lkj) | refuse `E_CAPABILITY` | refused `E_CAPABILITY` | producer |
| 02 [wrong-read-secret](02-ambient-authority/wrong-read-secret.lkj) | refuse `E_CAPABILITY` | refused `E_CAPABILITY` | producer |
| 02 [wrong-spawn](02-ambient-authority/wrong-spawn.lkj) | refuse `E_CAPABILITY` | refused `E_CAPABILITY` | producer |
| 03 [wrong-erased-callable](03-effect-bounded-callback/wrong-erased-callable.lkj) | refuse `E_CAPABILITY` | refused `E_CAPABILITY` | kernel |
| 03 [wrong-logging-closure](03-effect-bounded-callback/wrong-logging-closure.lkj) | refuse `E_AUTHORITY` | refused `E_AUTHORITY` | kernel |
| 04 [wrong-impl-exceeds-slot](04-plugin-payload/wrong-impl-exceeds-slot.lkj) | refuse `E_AUTHORITY` | refused `E_AUTHORITY` | kernel |
| 04 [wrong-smuggled-stdout](04-plugin-payload/wrong-smuggled-stdout.lkj) | refuse `E_CAPABILITY` | refused `E_CAPABILITY` | kernel |
| 05 [wrong-prunes-files.archive](05-provider-upgrade/wrong-prunes-files.archive.lkj) | refuse `E_AUTHORITY` | refused `E_AUTHORITY` | publication |
| 05 [wrong-reads-back.archive](05-provider-upgrade/wrong-reads-back.archive.lkj) | refuse `E_AUTHORITY` | refused `E_AUTHORITY` | publication |
| 05 [control-refactor.archive](05-provider-upgrade/control-refactor.archive.lkj) | accept | accepted | — |
| 06 [wrong-escalate](06-read-only-index/wrong-escalate.lkj) | refuse `E_UNSUPPORTED` | refused `E_UNSUPPORTED` | producer |
| 06 [wrong-writes-cache](06-read-only-index/wrong-writes-cache.lkj) | refuse `E_UNSUPPORTED` | refused `E_UNSUPPORTED` | producer |
| 07 [wrong-absolute](07-include-confinement/wrong-absolute.lkj) | refuse `E_INCLUDE_PATH` | refused `E_INCLUDE_PATH` | producer |
| 07 [wrong-escape](07-include-confinement/wrong-escape.lkj) | refuse `E_INCLUDE_PATH` | refused `E_INCLUDE_PATH` | producer |
| 08 [wrong-silent-violation](08-contract-substitution/wrong-silent-violation.lkj) | refuse `E_CONTRACT` | published, traps `R0010` | — |
| 08 [wrong-stronger-requires](08-contract-substitution/wrong-stronger-requires.lkj) | refuse `E_CONTRACT` | refused `E_CONTRACT` | producer |
| 08 [wrong-weaker-ensures](08-contract-substitution/wrong-weaker-ensures.lkj) | refuse `E_CONTRACT` | refused `E_CONTRACT` | producer |
| 09 [wrong-dropped-guard](09-static-preconditions/wrong-dropped-guard.lkj) | refuse `E_CONTRACT` | published, output `lkjs` | — |
| 09 [wrong-short-frame](09-static-preconditions/wrong-short-frame.lkj) | refuse `E_CONTRACT` | published, traps `R0009` | — |
| 10 [wrong-discard](10-must-consume-ticket/wrong-discard.lkj) | refuse `E_OBLIGATION` | refused `E_OBLIGATION` | kernel |
| 10 [wrong-early-return](10-must-consume-ticket/wrong-early-return.lkj) | refuse `E_OBLIGATION` | refused `E_OBLIGATION` | kernel |
| 11 [wrong-module-forge](11-sealed-invariant/wrong-module-forge.lkj) | refuse `E_SEAL` | published, output `load=150` | — |
| 11 [wrong-module-write](11-sealed-invariant/wrong-module-write.lkj) | refuse `E_SEAL` | published, output `load=180` | — |
| 12 [wrong-abandon-queue](12-ticket-conservation/wrong-abandon-queue.lkj) | refuse `E_OBLIGATION` | refused `E_OBLIGATION` | kernel |
| 12 [wrong-truncate](12-ticket-conservation/wrong-truncate.lkj) | refuse `E_OBLIGATION` | refused `E_OBLIGATION` | kernel |
| 13 [wrong-narrow-product](13-checked-arithmetic/wrong-narrow-product.lkj) | refuse `E_OVERFLOW` | refused `E_OVERFLOW` | producer |
| 14 [wrong-breaks-law.quota](14-client-pinned-law/wrong-breaks-law.quota.lkj) | refuse `E_CONTRACT` | published, traps `R0010` | — |
| 14 [wrong-drops-law.quota](14-client-pinned-law/wrong-drops-law.quota.lkj) | refuse `E_CONTRACT` | published, traps `R0003` | — |
| 15 [wrong-foreign-handle](15-arena-identity/wrong-foreign-handle.lkj) | refuse `E_BRAND` | published, traps `R0016` | — |
| 16 [wrong-same-slot](16-disjoint-loans/wrong-same-slot.lkj) | refuse `E_BORROW` | refused `E_BORROW` | kernel |
| 17 [wrong-question-mark](17-commit-protocol/wrong-question-mark.lkj) | refuse `E_OBLIGATION` | refused `E_OBLIGATION` | kernel |

Authority checks over whole programs and the tests for borrowed callable effects, dynamic destructor authority, loan conflicts and undischarged obligations live in the independent checker. [Kernel](../../src/check/kernel.lkj) · [Dynamic witness checks](../../src/check/kernel/dyn_objects.lkj)

The provider-upgrade checks use the admitted interface and imported effect summaries before publishing the linked image. [Authenticated unit checking](../../src/check/kernel/units.lkj) · [Effect ceiling check](../../src/check/kernel/units/effects.lkj)

Ambient APIs, attenuated method lookup, escaped embeds, trait clause comparison and direct-call overflow are refused before IR admission. [Syntax](../../src/syntax.lkj) · [Method lookup](../../src/elaborate.lkj) · [Source loading](../../src/source.lkj) · [Trait contracts](../../src/elaborate/spec_contracts.lkj) · [Static range](../../src/elaborate/static_range.lkj)

## Producer boundary twins

These are measurement rows outside the scored corpus. Each passed `check` and published an ELF using `build`. Native and interpreter runs both exited 1 with the same trap and location. Static range is present on the measured revision. The specification and arena-brand measurements exercise the runtime obligations on this pin ahead of their source passes.

| Producer pass and twin | Expected | Actual | Refusing layer |
| --- | --- | --- | --- |
| Static range, [conditional overflowing call](../conformance/static_range/caller_branch.lkj) | Publish, then trap on overflow | Published, both engines trap `R0001` at line 2 | — |
| Specification discharge, [conditionally selected short frame](09-static-preconditions/boundary-conditional-frame.lkj) | Publish, then trap on the guard | Published, both engines trap `R0009` at line 2 | — |
| Arena branding, [conditionally selected foreign handle](15-arena-identity/boundary-selected-handle.lkj) | Publish, then trap on the required lookup | Published, both engines trap `R0016` at the library's `Option::unwrap` | — |

## Changes since the December 8 beyond-Rust census

| Snapshot | Beyond | Gap | Unsupported | Drift |
| --- | ---: | ---: | ---: | ---: |
| First December 8 capture, `853c87bc4` | 7 | 9 | 1 | 0 |
| Last December 8 capture, `9bf5b9d99` | 9 | 6 | 2 | 0 |
| Combined successor, `f2ac153588` | 11 | 5 | 1 | 0 |

- **12, ticket conservation** moved from unsupported to beyond. The former positive stopped at a declaration-shape restriction. The positive now runs through linear vector draining on both engines. Dropping a nonempty queue and discarding jobs via truncation both produce the expected live-obligation refusal.
- **13, checked arithmetic** moved from gap to beyond on the submitted pair. The corpus re-expresses the overflowing multiply as `price(300u16, 300u16)`, the direct call the producer can prove will overflow. The prior implementation shape published and trapped. The conditional-call boundary still traps after publication.
- **15, arena identity** stays a gap. The updated fixture uses execution-local arena incarnations. The foreign handle formerly selected the wrong node and printed `weight=20`. It now misses, and the required lookup traps.
- **10 and 17** retain their kernel refusals after moving to `sealed` and `linear` declaration syntax. **11** still allows both same-unit accesses. **16** still refuses distinct literal slots with `E_BORROW`. The checked `disjoint_mut` operation and checked return transport are available through their dedicated forms.
- All other entry verdicts stayed fixed. The counted denominator is 33 wrong twins in both captures, plus one accepted provider refactor control. The December 8 narrative lists 37 twins, while its recorded table enumerates 33.

## Changes since the December 7 programmer census

The older census asks which desired Rust-shaped programs can check, build and return the expected value on both engines. Of 32 current programs, 31 pass all four routes, down from 32. Of 25 distinct desired variants, 11 pass all four routes, up from four in the original capture. The earlier four include forms whose intent depended on ignored attributes.

- Named function items now pass all four routes in desired 10 (iterator pipeline), desired 24 (callback table), and the minimal `apply(identity)` probe. Both desired samples and the reduction previously stopped at `E_TYPE`.
- The priority scheduler, bitset operator, const-nominal matrix, generic operator, stable sort, flat matrix and owned array now pass in their desired forms. The affine array destructure, swap-remove and Vec insert reductions also pass. The supported forms confirm collection and ownership gains independently of ticket-conservation row 12.
- The `get_disjoint_mut` spellings from the older corpus still refuse in the cache and borrowed-field specimens. The checked `disjoint_mut` versions use the existing operation, and the positive opaque pair return demonstrates transport. Direct array indexing still fails in beyond-Rust row 16. [Checked disjoint programs](../disjoint-loans/README.md) · [Return qualification](../transport/README.md)
- The legacy explicit-identity Arena API still refuses in both forms of the old graph specimen. The updated beyond-Rust program exercises the current API and observes a runtime miss instead of the old alias. The positive affine token probe emits a linear layout. The December 7 scalar-token and generic ring buffer cases still refuse under the current declaration rules.
- The concrete Vault examples pass. The ledger private-state, queue contents and cross-import relation examples still refuse with `E_CONTRACT`. The older universal-law guard counterexample still publishes and traps. The ranged quota twin shows why scalar law replay alone leaves a useful client requirement uncovered.
- The older unit replay reproduced the tracked reuse counts and outputs. A compatible private edit reused the client, and the wrong provider still published and returned the wrong snapshot values on both routes. [Unit observations](../gap-census/observations/units.tsv)

## Proposed queue slices

1. **Type-owned seals (11, queue #18).** Bind representation access for explicit seals to authenticated impl membership. Same-unit raw constructor and write twins must refuse while the associated constructor and updater still run.
2. **Client-pinned range laws (14, queue #10).** Bind one signed scalar result-range requirement to the exact selected quota body and import slot. Both warm provider swaps must refuse and preserve the old ELF, with the original clamp as the positive control.
3. **Static disjoint array indexing (16).** Prototype lowering simultaneous mutable borrows of two distinct in-bounds literal array slots through the existing checked partition operation. Preserve the same-slot refusal and the checked loan origins through the call.

Qualify the queued specification pass on the silent trait postcondition and both missing precondition proofs (08 and 09). Qualify the queued brand pass on the provably foreign handle (15). Score the unchanged fixtures alongside each updated corpus form to distinguish producer refusals from specimen changes. Replay the three boundary rows as runtime controls.

## Reproduce

From the repository root on the measured revision with this report's boundary specimens:

```sh
LKJSCRIPT_GATE_JOBS=4 sh tools/bootstrap.sh
tools/real-programs/beyond-census.sh --check
target/lkjscript test tests/conformance --jobs 4
for case in tests/conformance/static_range/caller_branch.lkj \
    tests/beyond-census/09-static-preconditions/boundary-conditional-frame.lkj \
    tests/beyond-census/15-arena-identity/boundary-selected-handle.lkj; do
    target/lkjscript check "$case" --no-store
    target/lkjscript build "$case" --no-store -o target/boundary-probe
    target/lkjscript test "$case" --no-store
done
```

For the older source-gap corpus, invoke `tests/gap-census/run.sh corpus`, `tests/gap-census/run.sh minimal`, `tests/gap-census/markers.sh` and `tests/gap-census/units.sh` on the same compiler and compare the tables with the [recorded observations](../gap-census/observations/).
