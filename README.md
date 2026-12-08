# lkjscript

lkjscript is a language an agent can own completely and trust without a sandbox:
one small self-reproducing binary, a checked IR that admits native code by proof
instead of by confinement, and capabilities for every effect.

The lkjscript IR is the semantic boundary. An independent checker verifies types,
ownership, initialization, loans and capability use before native emission.
The Rust-shaped source language uses `.lkj` files and is one IR producer.
The shared-source rule is to match Rust behavior on programs both compilers
accept. The language reference records the current
[fixed-array cleanup divergence](docs/language.md#ownership-storage-and-views).
The optional Rust witness checks shared forms. Modules use `child.lkj` or
`child/mod.lkj`.

## Repository history

The [initial commit `5a8a6f5158d923380c83af13797e454e825006aa`](https://github.com/lkjsxc/lkjscript/commit/5a8a6f5158d923380c83af13797e454e825006aa)
has the same tracked tree (`e6de19e11097f43fef29e2b42e62d674d6a6ca33`) as the
[verified Formal2 checkpoint `ea4ecd92ef2f6451a8dd422471a6d31fde2860e5`](https://github.com/lkjsxc/lkjscript-archive/commit/ea4ecd92ef2f6451a8dd422471a6d31fde2860e5).
The [archive](https://github.com/lkjsxc/lkjscript-archive) preserves earlier
commits, tags, releases and proof records, including the
[checkpoint check](https://github.com/lkjsxc/lkjscript-archive/actions/runs/47750906432/attempts/1),
[checkpoint release](https://github.com/lkjsxc/lkjscript-archive/releases/tag/2026.12.07-ea4ecd92e)
and [historical evidence tag](https://github.com/lkjsxc/lkjscript-archive/tree/evidence-archive-20261120).
See the [initial successor check](https://github.com/lkjsxc/lkjscript/actions/runs/47792808087/attempts/1)
and the [first successor release](https://github.com/lkjsxc/lkjscript/releases/tag/2026.12.07-5a8a6f515). Browse [current releases](https://github.com/lkjsxc/lkjscript/releases).

## Bootstrap and use

A built toolchain for Linux x86-64 is published from `main` about once a day,
after the gate passes:

```sh
curl -fLO https://github.com/lkjsxc/lkjscript/releases/latest/download/lkjscript-x86_64-linux.tar.gz
tar -xzf lkjscript-x86_64-linux.tar.gz
```

Or build it, on Linux x86-64, from this checkout:

```sh
sh tools/bootstrap.sh
```

This unpacks the previous compiler stored in `seed/`, builds `target/lkjscript`
from the current source, and verifies that the new compiler reproduces itself
byte for byte. Bootstrap requires neither Rust nor Node.

`target/lkjscript` is one static executable containing the frontend, IR checker,
native backend, independent interpreter, command line, library sources and runtime
source. Copy that file to use the toolchain elsewhere; it needs no adjacent
compiler or library files.

```sh
target/lkjscript check examples/hello.lkj
target/lkjscript ir examples/hello.lkj -o target/hello.lkjir
target/lkjscript build target/hello.lkjir -o target/hello
target/hello
target/lkjscript run examples/hello.lkj
target/lkjscript run examples/hello.lkj --engine interpreter
target/lkjscript test path/to/tests.lkj
target/lkjscript test tests/conformance --jobs 4
target/lkjscript authority examples/http.lkj
```

All six commands accept source or `.lkjir` input. `check` is silent on success.
`build` writes a static Linux x86-64 ELF with no libc or dynamic loader. `run`
executes `main`, falling back to `probe`; `--entry NAME` selects another entry.
Arguments after `--` reach a World entry as exact bytes. Program streams and
exit status remain observable on both routes.

The driver prints a scalar entry's return value followed by a newline. Integers
use decimal, bool uses `true` or `false`, and char uses UTF-8. Floating-point
results use exact bits such as `f32:0x01234567` and `f64:0x0123456789abcdef`.
Unit adds no output.

`test` runs `#[test]` functions, IR test entries, or single-file expectation
cases found recursively in a directory. Native workers execute both routes and
check source/IR byte identity. Select one route with `--engine native` or
`--engine interpreter`; `--jobs` selects up to eight workers. Passing suites
produce one line; failures identify the entry and route. See the
[case format](tests/conformance/README.md). `--help` lists options; `--stats`
reports phase times, counts and peak RSS on stderr.
Source commands accept `--debug-assertions on|off` for `cfg(debug_assertions)`
and `cfg!(debug_assertions)`. The deterministic default is on; optimization and
host environment do not choose it. The same selection reaches providers, units,
test workers and checked edits, and forms part of reuse/snapshot identity.

Stored builds also report [accepted payload/publication bytes and disjoint store
phase durations](bench/compiler-cache-io.protocol.md) when stats are enabled.

`build --profile` adds CPU sampling and a function-address map to the executable.
Each process writes its own `OUTPUT.samples.PID` file, with a twenty-digit PID.
Use `lkjscript profile SAMPLE_FILE` for a compact report of self and inclusive
function samples. Profiling needs no external profiler or symbol/debug package.

## Program directories

A directory's `program.lkj` is the reviewed invocation. It contains existing
source constant forms, with literal values only:

```rust
const SOURCE: &str = "main.lkj";
const ENTRY: &str = "main";
const GRANTS: &[&str] = &["out", "clock", "listen=127.0.0.1:8080"];
const CASES: &[&str] = &["cases"];
```

Pass the directory to `check`, `ir`, `build`, `run`, `test`, or `authority` to
use the reviewed source, entry and grants. Ordinary module discovery follows
`SOURCE`. Source and case paths remain beneath the directory. Directory grant
values are relative to that directory unless absolute or selected by `env:NAME`.
The entry signature alone determines authority: missing and unrequested grants
are errors naming both `program.lkj` and the entry's parameters. Command-line
entry, grant and source-root overrides reject instead of bypassing the review.
Checking validates the entry and grants and is silent on success. IR export
validates the same invocation before writing the checked source IR. Testing
validates the invocation, then runs the listed case files or collections.
No manifest expression is executed. The default build output is
`path/to/program/program.elf`; `-o` can select another artifact path.

## Reuse across builds

Bootstrap and the gate use a local, ignored `target/store`. Explicit builds opt in:

```sh
store_key=$(sh tools/store-key.sh)
target/lkjscript build examples/hello.lkj -o target/hello \
    --store target/store --store-key "$store_key"
```

The store retains authenticated checker successes, relocatable function code,
complete images and closed tests using the embedded runtime. Both normal returns
and language traps reuse observations; resource and host failures rerun. Effects
still execute on every test run. Different compiler generations keep separate entries. Every entry binds the exact
compiler, target and dependencies; a changed
source file or previously absent module invalidates the affected result.
`--no-store` disables reuse. Deleting the store is always safe.

The signing key lives outside source and program Directory grants, normally under
`$XDG_STATE_HOME/lkjscript` or `$HOME/.local/state/lkjscript`. Keep it private:
key readers and compiler replacers have the same trust. An untrusted store writer
cannot authorize unchecked code. See [direction](docs/direction.md) for the trust
rule and [benchmarks](bench/README.md) for cold, warm and one-edit measurements.

## Language and authority

Function preconditions and postconditions use a checked total scalar and length fragment,
execute on both engines, and appear in checked interfaces and `query --kind contracts`.
See [function specifications](docs/language.md#function-specifications).

The language supports conditional initialization, local views, per-leaf returned
reference origins, custom Drop, generics, traits, arrays, slices, Box and Vec.
Patterns, guards, question-mark, closures and value-producing breaks lower to
ordinary IR. The source library provides text, iterators, formatting, ordered
maps and collection algorithms. Heap containers own their contents; stored
relationships use indices or owned values.

An entry's owned capability parameters are its authority manifest. Supply each by
name with `--grant NAME`; Directory requires `--grant NAME=PATH`, and Listener
and Connector require `--grant NAME=IPv4:PORT`. A sole World parameter declares implicit full
authority. Missing, duplicate and unknown grants are rejected before execution or
artifact publication. `build` records the grants; the executable acquires the
handles at startup. `run` supports the same grants on both execution routes.

World derives byte arguments, streams, exit status, files and directory changes,
child processes with explicit arguments and streams, a monotonic clock, and IPv4
TCP listeners and exact numeric outbound destinations. Directory confines descendant
operations beneath its root. Connector connects only to its granted destination;
Listener accepts connections as owned Files. File, Directory, Listener and Connector close
on destruction; dropping a live Child terminates and reaps it.

`lkjscript authority PATH` reports the declared entry grants and conservatively
reachable effects, calls and owned cleanup from checked IR. Source and serialized
IR produce the same report. The [HTTP example](examples/README.md) serves a granted
directory with explicit Stdout, Directory, Listener and Clock parameters, and
includes a generated-traffic harness with memory measurement and CPU profiling.

## References and development

- [IR reference](docs/ir.md): text form, operations, ownership and backend contract.
- [Language reference](docs/language.md): source forms, command behavior and capabilities.
- [Matched refusal yield](docs/refusal-yield.md): seeded edits compared with Rust and certificate policy.
- [Status](docs/status.md): current milestone, measurements and known gaps.
- [Direction](docs/direction.md): the ordered development course.

The native gate bootstraps from the stored seed and runs without Rust or Node.
Some unrelated gate shell fixtures still invoke Perl.
Census, reranking, probe observations and Git projection run as checked lkjscript
in the native gate. The projector uses a small C host bridge for Linux file identity,
physical hardlinks and Git plumbing; building that bridge requires a C compiler.
The public probe invokes the adjacent checked projector. A required sibling job
also runs the projection controls and the production probe/projector witness,
without Node (and without invoking Perl). A release requires both jobs on the same check attempt.
The gate exercises HTTP with an explicit lkjscript client.

The exact source-package inventory CLI is `tools/programs-package-manifest.sh`.
Its checked policy decodes gzip/DEFLATE and uses a narrow Linux syscall
adapter; the launcher and native package gate require a C compiler
(`gcc libc6-dev` on Debian), not zlib. These are not compiler bootstrap
requirements. Set `LKJSCRIPT_COMPILER` to select a built compiler.

```sh
LKJSCRIPT_GATE_JOBS=4 bash tools/check.sh
```

The gate accepts 2..4 workers per stream; the HTTP server/client pair needs two.
Individual `lkjscript test --jobs 1` suites can still run with one worker.

It compares native execution with the independent interpreter, checks serialized
IR and executable identity, runs seeded source generators, mutates and reduces
IR, and verifies compiler reproduction. Semantic tests, the runner, generators,
mutator, reducer, and process tests are lkjscript programs. The interpreter shares
no checker or backend implementation.

Rust is an optional witness under `witness/`; the repository root is not a Cargo
package. `bash witness/check.sh` compares compiler bytes and marked source cases
using Rust, with a native coordinator. Its real-program comparison uses Node,
and its CI job is advisory.
