# Matched refusal yield

Main compiler source: `b9c072efa` (SHA-256 `a23c832287abedb3c2a7758328f78a833925e53e4668219a11ead7e3debd7cf1`).

Rust: `rustc 1.98.1 (48a229cea 2026-09-01)`; `clippy 0.1.98 (48a229ceae 2026-09-01)`.

Certificate branch compiler: `56d22652c` (SHA-256 `fb691c040313fda3a9dd6e08f3538d6ee2651ec20440c73739cdaefe4c756f4b`).

Ten unchanged checked fixtures (six authority-ceiling and four specification fixtures) each passed
`lkjscript check`, rustc and default stable Clippy with warnings denied. Their stdout and stderr
matched on native, interpreter and Rust: stdout `42\n`, empty stderr. The score does not
execute mutants. Each seeded pair starts from the original fixture; the Rust counterpart
uses ordinary assertions for nontrivial contracts, elides tautological assertions and prints the
same scalar result. Rust uses ordinary standard-library effects; LK uses explicit World capability
threading when necessary. The corpus is deliberately conditioned on clean baselines and is not a
representative sample of all software edits.

Regenerate with `bench/refusal-yield.sh MAIN_COMPILER MAIN_REV [CERTIFICATE_COMPILER CERTIFICATE_REV] > bench/refusal-yield.md`.
Set `REFUSAL_YIELD_RESULTS` to a path to retain the per-edit TSV.
`authority` mutations add a stderr write (not a widened declared ceiling); `guard` mutations
relax or delete a precondition. The meaning mutations are committed locally with a `refactor:` subject and change
the final observable scalar. Harmless edits are intended equivalent refactors. Certificate
counts are change reports, not refusals: authority/ceiling changes, requires/ensures changes,
or instance changes respectively; on harmless edits any report counts as an alert.
Rejected checked inputs cannot produce a certificate, and are shown separately rather than
counted as reported. Certificate errors are not counted as silence or refusal.

| Seed kind | lkjscript check refused / total | rustc + Clippy refused / total | Certificate branch reported / total (not admitted; errors) |
| --- | ---: | ---: | ---: |
| authority | 7 / 10 | 0 / 10 | 3 / 10 (7; 0) |
| guard | 0 / 11 | 0 / 11 | 11 / 11 (0; 0) |
| meaning | 0 / 10 | 0 / 10 | 10 / 10 (0; 0) |
| Harmless (false refusals / alerts) | 0 / 10 | 0 / 10 | 3 / 10 (0; 0) |
