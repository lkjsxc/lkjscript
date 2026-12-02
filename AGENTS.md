# lkjscript

Read [status](docs/status.md) first, then inspect Git and running jobs.
Read the matching section of [compiler rules](docs/compiler-rules.md) before changing a subsystem.

lkjscript is an AI-native general-purpose language. Agents directly understand,
query and change semantic structure at Chromium scale. One self-reproducing
binary, checked IR and capabilities for every effect make that independently
verifiable. Applications are test specimens.

The checked lkjscript IR is the single trust boundary. Producers are untrusted.
Keep the checker independent of elaboration and the interpreter independent of
the checker and backend. Recheck optimizer output and discard it on rejection.
Native emission assumes only checked IR and the sealed runtime interface.
Views live in locals, parameters, results and view aggregates, never heap containers.
Name the ecosystem lkjscript, its representation lkjscript IR, and its files .lkj
and .lkjir. Use ir/interpreter/backend in code, lkjscript for commands, and
LKJSCRIPT_* variables. IR text starts with `lkjscript-ir 1`.

No resource policy exists except representation facts. Request memory when needed
and adapt to refusal. Run under limits that fit actual use. Report located allocation
and stack traps. Never size from RAM or rlimits. No default tool budgets, output
caps, stack settings or address-space envelopes. Use a generous test watchdog
and a short nontermination allowance for mutants. Keep one heap and one stack
exhaustion test. Use four workers per stream and clean up your own processes.

Text remains the stored projection. Storing structure requires the owner's decision.
The surface has Rust shape and programs both compilers accept behave the same.
The optional Rust witness must never constrain the design. No Clippy gate.
Apply the two-way rule. Add ordinary forms with existing IR/library rules, or
rewrite a consumer when a rare form would enlarge trusted semantics.
Use English everywhere. No Python. Other technical decisions are delegated.
Keep proof receipts, evidence files and Perl out of the repository.

Work on main inside /home/coder/workspace/lkjscript. Preserve .generation-one,
other projects, running services and their data. Never restore WebAssembly, a
Node execution host, compatibility aliases, obsolete paths or backward compatibility.
Do not create GitHub releases or tags by hand. `.github/workflows/release.yml`
publishes the gated compiler from main daily.

Run `tools/handoff-check.sh COMPILER [BASELINE]` before handoff. Landing workers
run targeted checks (always `sh tools/harness-closure.sh`) and verify the
stored-seed fixed point, push main, watch
the hosted check for their exact commit, and fix failures forward. Run a local
full gate only to reproduce a hosted failure. During bootstrap, keep
`target/lkjscript` idle so the seed bridge can replace the ELF without ETXTBSY.
Compiler source may use only the stored seed's embedded library surface.
At the next seed refresh, restore the std::sha256 re-export and remove src/sha256.lkj.

Prefix compiler gateway IDs with compiler- and recover uncertain operations before
retrying. Compiler owns main. Programs owns its worktree and the Programs section
in status. Recheck upstream, push main directly and inspect CI. Never force-push
or rewrite shared history.

Keep this file at most 4,000 bytes and docs/status.md and docs/direction.md at
most 6,000 bytes each. Read docs/compiler-rules.md on demand. Record decisions in
direction, current results and next actions in status, and contracts in docs/ir.md
and docs/language.md. Record every optimization approach in
docs/optimization-ledger.md. Git holds other history. Keep other observation ledgers out.
