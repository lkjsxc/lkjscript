# Warm re-check of one implementation body

The document and the compiler each need one fresh independent IR body check
after a same-length method edit. The ordinary frontend still elaborates the
whole source root in both cases. An explicit unit boundary in the document
lets the output caller reuse its authenticated admission when the revision
body changes. Widening the trait slot ceiling is refused on both the ordinary
and explicit-unit routes. [Protocol and reproduction](compiler-warm-check.protocol.md)

## Measurements

The source revision is `ec87389ebf18ced82e8882b5024f6d42d071965f` and the
Linux x86-64 producer SHA-256 is
`97ae1ad79afcb117ad9eb731af97e286377b663e8640e6457428ce371c338405`.
Two consecutive current-emitter generations reproduced those exact compiler
bytes from the stored seed. The producer is 53,586,780 bytes. The document
and compiler IR exports are 131,393 and 64,862,589 bytes respectively in both
admitted variants. The source workspace and stores were on tmpfs.
Each observation is one invocation on the shared host. The other stream's
full gate was active and load averages are shown for each observation.

The cold body and contract samples use empty stores for the same edited
bytes. A dash marks an unreported count.

| Route | Sample | Wall (s) | Peak RSS (KiB) | Frontend definitions | IR bodies checked / reused | Units checked / reused | Load 1/5/15 min before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | --- |
| document | base-cold | 1.95 | 104776 | 1750 | 103 / 0 | — | 11.49 10.14 7.79 → 11.49 10.14 7.79 |
| document | base-warm | 1.50 | 104304 | 1750 | 0 / 103 | — | 11.49 10.14 7.79 → 11.37 10.14 7.81 |
| document | body-warm | 1.33 | 107088 | 1750 | 1 / 102 | — | 11.37 10.14 7.81 → 11.37 10.14 7.81 |
| document | body-cold | 1.53 | 105704 | 1750 | 103 / 0 | — | 11.37 10.14 7.81 → 11.37 10.14 7.81 |
| document | contract-warm (refused) | 1.34 | 128856 | 1750 | 103 / 0 | — | 11.37 10.14 7.81 → 11.37 10.14 7.81 |
| document | contract-cold (refused) | 1.66 | 127028 | 1750 | 103 / 0 | — | 11.37 10.14 7.81 → 11.42 10.17 7.83 |
| document-units | base-cold | 2.69 | 96508 | — | — | 2 / 0 | 11.42 10.17 7.83 → 11.42 10.17 7.83 |
| document-units | base-warm | 0.53 | 9120 | — | — | 0 / 2 | 11.42 10.17 7.83 → 11.42 10.17 7.83 |
| document-units | body-warm | 1.66 | 80708 | — | — | 1 / 1 | 11.42 10.17 7.83 → 11.31 10.17 7.84 |
| document-units | body-cold | 2.28 | 95372 | — | — | 2 / 0 | 11.31 10.17 7.84 → 11.31 10.17 7.84 |
| document-units | contract-warm (refused) | 1.52 | 80448 | — | — | — | 11.31 10.17 7.84 → 11.31 10.17 7.84 |
| document-units | contract-cold (refused) | 1.33 | 80236 | — | — | — | 11.31 10.17 7.84 → 11.20 10.17 7.85 |
| compiler | base-cold | 63.54 | 1577564 | 6498 | 23298 / 0 | — | 11.20 10.17 7.85 → 11.20 10.30 8.04 |
| compiler | base-warm | 8.93 | 1133116 | 0 | 0 / 23298 | — | 11.20 10.30 8.04 → 11.02 10.29 8.07 |
| compiler | body-warm | 50.21 | 1605828 | 6498 | 1 / 23297 | — | 11.02 10.29 8.07 → 11.37 10.47 8.24 |
| compiler | body-cold | 62.70 | 1605656 | 6498 | 23298 / 0 | — | 11.37 10.47 8.24 → 11.84 10.74 8.49 |

## Admission and authority

The ordinary document check rechecks only the `Heading` implementation of
`Component::lay_out` on the body edit. The explicit-unit check rechecks
`revision` and reuses `app`. The widened contract changes the checked graph
and reuses zero ordinary IR body proofs. It is refused with `E_AUTHORITY` in
`revise` through the `lay_out` dynamic slot. The unit route tries `revision`
and stops there. The ordinary indexed build, both engine routes and the
linked build all refuse the widened ceiling. Both admitted variants produce
the exact expected document on both engines and as linked unit builds.

The compiler rechecks only the changed `driver::Stats::finish` IR body. Its
native and interpreted compiler print the same help bytes, and both emit the
variant's expected stats route label. Independent IR exports agree outside
the edited method's instructions in both specimens.

Pinned `query --kind authority` fact lines are byte-identical across each body
edit. In the document, `revise` still has an empty bound and reachable set,
and `main` retains only `stdout_write`. The compiler retains the checked
facts for `driver::main` and `main`. The widened document ceiling earns no
checked snapshot or executable.

## Next optimization to test

Extend the existing frontend checkpoint to resume a same-shape nongeneric
implementation method edit. Bind the exact implementation owner, receiver
and selected call contracts before reconstructing the changed method through
ordinary inference and independent IR checking. The compiler root identifies
the first trial because its unchanged baseline already resumes from this
checkpoint, and changed methods currently fail its free-function eligibility
check. The document is an additional comparison with an explicit unit
boundary. Ordinary source with dyn types still requires its current fallback
until the frontend can restore the necessary interface and witness maps.

The compiler's warm edit took 50.21 s, with 46.492 s in the measured frontend
phases and 0.266 s in the checker phase. The same edited bytes took 62.70 s
with an empty store. The unchanged warm compiler took 8.93 s and elaborated
zero fresh definitions. These are observations of the current implementation
under shared load. The trial would need its own matched baseline and the
authority, refusal and engine controls above.
