# Formal witnesses for checked IR

The optional Lean suite checks scalar initialization, one native register-only return region, acyclic scalar calls and a restricted lending fragment. Each file witness starts with fresh compiler output. The native validator covers one closed straight-line i64 function named `probe` after a successful stack guard. Direct calls and lending have IR-level proofs and concrete tests on both production engines.

Production admission, build and gate decisions run independently of these proofs. The optional development command `sh formal/check.sh` adds no production dependency or gate.

## Reproduce on Linux x86-64

Use the compiler made by `sh tools/bootstrap.sh`. All proof modules use Lean 4.19.0 and its bundled library. To install the exact tool under the ignored worktree target directory:

```sh
mkdir -p target/formal-tools
archive=target/formal-tools/lean-4.19.0-linux.tar.zst
curl -fLsS --retry 3 https://github.com/leanprover/lean4/releases/download/v4.19.0/lean-4.19.0-linux.tar.zst -o "$archive"
printf '%s  %s\n' 6fe3ce97a58f44e2b3567d455b994eacec5bfe9ae7774f2a573444480ba813fe "$archive" | sha256sum -c -
tar --zstd -xf "$archive" -C target/formal-tools
export LEAN="$PWD/target/formal-tools/lean-4.19.0-linux/bin/lean"
sh formal/check.sh
```

`sh formal/check-safety.sh` needs only Lean. The full command also accepts `LKJSCRIPT_COMPILER` for the checked compiler. The install and proof commands run separately from ordinary compiler builds and gates.

## What the kernel checks

- `Scalar.lean` gives each local an index bounded by the declarations, and each initialized slot a 64-bit bitvector. Literals write empty slots. Copy retains its source, move transfers it, assignment initializes a distinct empty immutable local, a binary instruction consumes both operands in order, and drop clears a live slot. Return requires that only the result remains live. Reusing a consumed slot as a destination is allowed. Erasing word payloads to unit gives the liveness checker. `initialization_safety` proves that every body it admits evaluates to an initialized word.
- `Native.lean` decodes a restricted subset of little-endian x86-64 bytes. It models register moves, zero-extended 32-bit and full 64-bit immediates, and register AND, OR and XOR. The validator starts with all four registers unknown. `return_refinement` proves that a validated body returns the IR word in RAX for every incoming assignment to RAX, RCX, R8 and R9. A correct translation that depends on a correlation the analysis loses may refuse.
- `Input.lean` parses the complete canonical entry text, including the final return. `checked_text_refines` connects that text and the exact supplied bytes to the two semantics. For each real pair, Lean's kernel reduces a concrete validation proposition and checks an application of the theorem. The proofs use no solver or native decision oracle.
- `Project.lean` selects the entry and checks the primitive type prefix of the compiler's canonical IR. It maps the ELF entry through an executable load segment, follows the current no-grant startup call and the stack guard's success edge, recognizes the frame setup and copies the region through the exact epilogue signature. Its file-location and I/O code remain an explicit bridge to the concrete files. The full compiler has already checked every function in each bundle.

The ISA model covers RAX at the epilogue. Correct hardware instruction semantics, successful frame setup, a valid stack and calling convention, execution reaching the selected entry, the ELF loader and OS remain assumptions for a hardware-level conclusion. The proof checks the supplied region bytes regardless of which emitter produced them. The production checker, backend, complete ELF and standard library have broader responsibilities outside this theorem.

`SafetyControls.lean`, `NativeControls.lean` and the shell checks exercise moved slots, missing cleanup, aliased consumption, a changed register, malformed text or bytes, and a genuine value-changing opcode mutation in an emitted ELF. The four source cases cover a literal, copies and consumption, mixed bitwise operations, and wide immediates.

## Direct scalar calls and shared lending

Run `sh formal/check-calls.sh` and `sh formal/check-lending.sh` with the same compiler and pinned Lean. The full `sh formal/check.sh` includes both. The new witnesses quote every canonical IR line and retain the original numeric function table. The independent production checker checks each whole passing file.

The scalar runner proves that the sole return admitted by the unfuelled call rules for the emitted two-parameter entry is `(x & 15) ^ y`, for every pair of 64-bit words. `Calls.lean` proves ordered consumption and fresh-frame substitution. `CallRules.lean` characterizes evaluator results by terminating derivations for the admitted graph. The runner checks acyclicity, duplicate consumption and two well-typed, value-changing mutants. Native results and the production interpreter are differential observations for concrete inputs. Native call/stack refinement remains open.

The lending runner selects a real call by caller and instruction position. It checks its operand types against the target, interprets the entire shared callee, then checks its inferred input index and projection suffix against the declared leaf. `Lending.file_lending` produces the result on arbitrary valid shared inputs. `Lending.transfer_origin` relates it to the consumed caller slots and return destination. For the ordinary slice closure, `Scope.scoped_origin` binds the returned descriptor to the caller-supplied allocation incarnation of the observed array local. The emitted caller supplies the positions of release and retirement. The small suffix grammar tracks the returned descriptor and refuses retirement while it lives.

The shared theorem covers normal origin transport; path construction assumes any executed index succeeds. It has no heap/bounds model, permission-tag allocator, branch joins or general destruction. The production checker also allows certain shared bound results from immutable static storage. Such producers are outside this fragment. See the [field-contract and owner-opacity design note](field-contracts.md).

The limited mutable proof checks the move-only inner identity in the emitted `FnMut` adapter. `Exclusive.linear_prefix` preserves uniqueness of an existing exclusive descriptor through every executed linear prefix. `Exclusive.exclusive_result` transfers the descriptor, with a bounded deadline, to the destination. It checks path overlap against other live caller slots and the supplied list of all competing external references. It assumes an already valid exclusive input. Creation and reactivation of exclusive loans, writes through them and whole-program alias analysis remain open. The concrete mutable program runs on both engines, and a second borrow of the same storage fails in production.
