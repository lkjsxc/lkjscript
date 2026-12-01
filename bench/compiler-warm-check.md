# Warm re-check of one implementation body

A same-shape edit to `driver::Stats::finish` took 9.52 s from a warm store,
down from 42.03 s for the matched baseline on the same host. The frontend
rebuilt one definition and the independent checker rechecked one IR body.
The target was at most 15 s. [Protocol and reproduction](compiler-warm-check.protocol.md)

## Measurements

Both producers checked source revision `9c8db30f920aed6fd647877e6d74f35a3cb3a2f8`
with the source workspace and stores on tmpfs. The baseline producer SHA-256
is `97ae1ad79afcb117ad9eb731af97e286377b663e8640e6457428ce371c338405`.
The candidate at `020020948dd71f8e6a83ad507c2aa162289e777b` is 53,627,791 bytes
and has SHA-256 `9f7b191cc3ee3fc709fb1e72602bede0c038a250e70aef4bb38dc1ee11aad5ea`.
The compiler and document IR exports are 64,862,589 and 131,393 bytes
respectively in each admitted variant.
Each cell is one invocation on the shared Linux x86-64 host. Loads varied
between runs, and the table records all three load averages.

| Baseline compiler sample | Wall (s) | Peak RSS (KiB) | Frontend definitions | IR bodies checked / reused | Load 1/5/15 min before → after |
| --- | ---: | ---: | ---: | ---: | --- |
| base-cold | 51.20 | 1573444 | 6498 | 23298 / 0 | 6.69 5.91 7.46 → 5.79 5.82 7.35 |
| base-warm | 6.78 | 1211504 | 0 | 0 / 23298 | 5.79 5.82 7.35 → 5.65 5.79 7.33 |
| body-warm | 42.03 | 1604220 | 6498 | 1 / 23297 | 5.65 5.79 7.33 → 6.10 5.88 7.29 |
| body-cold | 51.25 | 1605468 | 6498 | 23298 / 0 | 6.10 5.88 7.29 → 6.15 5.91 7.22 |

| Candidate route | Sample | Wall (s) | Peak RSS (KiB) | Frontend definitions | IR bodies checked / reused | Units checked / reused | Load 1/5/15 min before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | --- |
| document | base-cold | 1.24 | 106000 | 1750 | 103 / 0 | — | 5.75 6.68 7.21 → 5.75 6.68 7.21 |
| document | base-warm | 1.29 | 105836 | 1750 | 0 / 103 | — | 5.75 6.68 7.21 → 5.75 6.68 7.21 |
| document | body-warm | 1.47 | 106884 | 1750 | 1 / 102 | — | 5.75 6.68 7.21 → 6.42 6.81 7.25 |
| document | body-cold | 1.53 | 105300 | 1750 | 103 / 0 | — | 6.42 6.81 7.25 → 6.42 6.81 7.25 |
| document | contract-warm (refused) | 1.33 | 128744 | 1750 | 103 / 0 | — | 6.42 6.81 7.25 → 6.42 6.81 7.25 |
| document | contract-cold (refused) | 1.65 | 129040 | 1750 | 103 / 0 | — | 6.42 6.81 7.25 → 6.86 6.89 7.27 |
| document-units | base-cold | 2.14 | 98956 | — | — | 2 / 0 | 6.86 6.89 7.27 → 6.86 6.89 7.27 |
| document-units | base-warm | 0.71 | 9268 | — | — | 0 / 2 | 6.86 6.89 7.27 → 6.86 6.89 7.27 |
| document-units | body-warm | 1.59 | 82928 | — | — | 1 / 1 | 6.86 6.89 7.27 → 7.03 6.93 7.28 |
| document-units | body-cold | 1.98 | 98468 | — | — | 2 / 0 | 7.03 6.93 7.28 → 7.03 6.93 7.28 |
| document-units | contract-warm (refused) | 1.52 | 81972 | — | — | — | 7.03 6.93 7.28 → 7.03 6.93 7.28 |
| document-units | contract-cold (refused) | 1.32 | 83452 | — | — | — | 7.03 6.93 7.28 → 7.03 6.93 7.28 |
| compiler | base-cold | 61.22 | 1475272 | 6498 | 23298 / 0 | — | 7.03 6.93 7.28 → 8.49 7.36 7.41 |
| compiler | base-warm | 8.62 | 1112972 | 0 | 0 / 23298 | — | 8.49 7.36 7.41 → 8.77 7.43 7.43 |
| compiler | body-warm | 9.52 | 1184016 | 1 | 1 / 23297 | — | 8.77 7.43 7.43 → 8.88 7.50 7.45 |
| compiler | body-cold | 60.76 | 1515120 | 6498 | 23298 / 0 | — | 8.88 7.50 7.45 → 8.93 7.81 7.57 |
| generic | base-cold | 1.33 | 98872 | 1727 | 2 / 0 | — | 8.93 7.81 7.57 → 8.93 7.81 7.57 |
| generic | base-warm | 1.11 | 83764 | 0 | 0 / 2 | — | 8.93 7.81 7.57 → 8.93 7.81 7.57 |
| generic | body-warm | 1.48 | 99484 | 1727 | 1 / 1 | — | 8.93 7.81 7.57 → 8.93 7.81 7.57 |
| generic | body-cold | 1.21 | 98124 | 1727 | 2 / 0 | — | 8.93 7.81 7.57 → 8.93 7.83 7.57 |

The compiler body edit cut warm wall time by 77.3%. The measured frontend
phases went from 38.777 s to 4.315 s, and the independent checker spent
0.242 s in its body phase. In the historical run under higher shared load,
the same warm edit took 50.21 s and the cold edit took 62.70 s.

## Declared authority as a unit contract

The authority-edit specimen adds `output.write(b"")` to `revise` under an unchanged
`stdout_write` ceiling. Its source document is from
`cf02bbe582012d736c6a783c26855c9cb8634aab`; the producer SHA-256 is
`065f65cdabc3e3537f40a0e58b2e01963eded85c310d6cf071012994dcc4ce25`.
This is a separate sample on the shared Linux x86-64 host with source and store
on tmpfs, taken on 2026-12-01. The cold setup checked both units; the unchanged
warm setup reused both.

| Route | Edit | Wall (s) | Peak RSS (KiB) | Units checked / reused | Load 1/5/15 min before → after |
| --- | --- | ---: | ---: | ---: | --- |
| document-units | Host operation added inside the declared ceiling | 1.24 | 75088 | 1 / 1 | 4.85 4.85 6.33 → 4.85 4.85 6.33 |

The changed `revision` body is checked and its new object is linked; `app` reuses
its checked interface and object. Both source engines and both linked unit
variants match the committed document output. The focused suite separately
pins byte-identical semantic interface identity, refusals for exceeded and
widened ceilings, and the unchanged unbounded identity.

Reproduce only this authority-edit measurement with:

```sh
TMPDIR=/dev/shm bash bench/compiler-unit-ceilings.sh target/lkjscript cf02bbe58
```

The change stabilizes the declared host-operation contract. Different non-host
intrinsic facts, generic template bodies or source-projection positions retain
their existing invalidation behavior.

## Replay and admission

The candidate binds the implementation owner and its declaration bytes in the
frontend checkpoint. Ordinary inference reconstructs changed methods against
the saved concrete receiver and signature. Replay compares the storage and
call skeleton, and independently checks the resulting IR. The compiler
specimen's unchanged error-mapping closure gets its existing type identity
only if the freshly inferred layout agrees. Its freshly generated helper
must match the saved IR exactly. Included file contents remain part of the
root shape, including when another source module is read as data.

The compiler, document and generic-method body exports from warmed stores
are byte-identical to exports of the same edited bytes with storage disabled.
The compiler's warm IR export elaborates one definition. The generic method
and the dyn-dependent document take full frontend elaboration. Each ordinary
body edit independently rechecks one IR body. The explicit unit route
rechecks `revision` and reuses `app`.

Pinned `query --kind authority` facts stay byte-identical across each body edit
for `revise` and `main` in the document, and `driver::main` and `main` in the
compiler. Widening the document's `lay_out` trait slot ceiling is refused with
`E_AUTHORITY` in `revise` through the dynamic slot. It produces neither a
checked snapshot nor a linked artifact. Both admitted document variants
match the output oracle on both engines and when linked by unit. Both
compiler variants print identical help on both engines and the expected
edited stats route label.
