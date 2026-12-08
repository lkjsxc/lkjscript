# Beyond-Rust census

The [source census](../../docs/real-programs.md) measures distance from real Rust. This
corpus measures the other direction: what lkjscript can check that Rust cannot. Each entry
is a small real program in one axis:

- `right.lkj` (or `right.units` for a unit graph under `units/`) must be accepted and, where
  it runs, print its expected output on the native and interpreter routes;
- each `wrong-*.lkj` is a twin that Rust accepts (or catches only at run time or with
  `unsafe`) and that lkjscript must refuse before publication, at `check` or `build-units`;
- an optional `control-*.lkj` must stay accepted, so a twin's refusal is not a blanket ban;
- `NOTE.md` names the closest Rust program and why Rust cannot refuse the twin.

Score the corpus with the built compiler:

```sh
sh tools/bootstrap.sh
tools/real-programs/beyond-census.sh            # table on stdout
tools/real-programs/beyond-census.sh --check    # fail only if a verdict leaves its baseline
tools/real-programs/beyond-census.sh 05-provider-upgrade
```

| Verdict | Meaning |
| --- | --- |
| beyond | Right accepted and every twin refused with its expected code and reason. |
| gap | Right accepted, but a twin publishes: lkjscript is not yet beyond Rust here. |
| unsupported | The right program is refused or prints the wrong output. |
| drift | A twin is refused for another reason, or a control is refused. |

Gaps are the census's output, not failures. `corpus.tsv` records each entry's axis, the
baseline verdict and the queue item that would change it; `--check` exits 1 only when a
verdict moves, so a landing that closes a gap updates the baseline in the same change.
For a published twin the table records what running it does (`trap:R0010`, or the wrong
output it prints).

The real-program host check runs all 17 entries against the built compiler. The baseline
has fourteen beyond, two gap and one unsupported verdicts.

Run each supplemental probe with `target/lkjscript test PATH` to check both engines.

- A conditionally selected short frame traps at the precondition. [Frame probe](09-static-preconditions/boundary-conditional-frame.lkj)
- A call that passes a known foreign handle is refused. [Handle probe](15-arena-identity/boundary-selected-handle.lkj)

## Headers

Every file uses the existing `// expect:` conventions plus a few corpus headers:

| Header | Meaning |
| --- | --- |
| `// expect: output HEX` | Right program's exact stdout bytes on both engines. |
| `// expect: reject E_CODE` | Twin's refusal code; the first located non-`E_BLOCKED` diagnostic. |
| `// expect: accept` | Control that must stay accepted. |
| `// reason: TEXT` | Substring the refusal must contain, so an unrelated refusal earns no credit. |
| `// run: ARGS` | Grants for `run`/`build-units`; `$WORK` names a fresh fixture directory. |
| `// setup: PATH=TEXT ...` | Files created in the fixture directory before running. |
| `// units: MANIFEST` | Unit manifest under `units/` for a `right.units` entry. |
| `// replaces: FILE` | Unit source a twin replaces; it is rebuilt with the same store and output, and a refusal must keep the previous executable. |
| `// proposed: TEXT` | The expected code does not exist yet; the twin names the refusal the census asks for. |
| `// rust: VERDICT (why)` | What rustc does with the corresponding Rust twin. |
