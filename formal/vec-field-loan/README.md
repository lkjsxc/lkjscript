# Linear Vec field loan

Run `LEAN=/path/to/lean bash formal/check-vec-field-loan.sh` with Lean 4.19.0
and a bootstrapped compiler. Set `LKJSCRIPT_COMPILER` to select a different
binary. This optional check quotes the full accepted and refused IR files.
Both production engines return `42` on the accepted file. The runner retains
the emitted ELF and compiler, IR and ELF digests under
`target/formal-vec-field-loan.*`.

[VecFieldLoan](../VecFieldLoan.lean) mirrors `linear_vector_ref` and the
`pushed_payload` decision in `check_shape` in the
[IR kernel](../../src/check/kernel.lkj). The qualifier is an exclusive reference
to a one-field linear struct containing a Vec. Its mutable `deref field 0`
borrow must feed the first argument of the adjacent two-argument `vec_push`.
The shape check includes dormant instructions. `check_function_body` performs
the separate live-flow checks for resolved loans, consumption and discharge.

In the [accepted fixture](../../tests/fixtures/linear-sealed/payload-push.lkjir),
function 0 `record` borrows at offset 4 (`20:9`) into local 2 and consumes that
receiver at offset 5 (`21:9`). The proof admits a structured jump only to the
successor of a control delimiter, as in `control_jumps` in the
[interpreter](../../src/interpreter.lkj). A borrow is a fallthrough operation
and cannot also be the delimiter needed for a jump into the push. The actual
origin is caller `probe`'s local 1. Its whole-local loan at offset 2 moves to
`record` through the call at offset 4, and `record` releases it before return.
The caller moves the Vec out at offset 6 and discharges the shell at offset 7.

The production checker and Lean refuse replacement, a different push receiver,
forwarding to a helper, an intervening branch, and a dormant projected borrow
with a forwarding consumer. Lean requires each negative file to decode the
typed borrow and obtain a negative rule verdict. The checker accepts the
ordinary non-linear twin of each control.

The transition proof starts with one initialized owner, a faithful field
layout and resolved origins for all competing loans. It preserves the owner
while appending the element and checks that the owner cannot be discharged
through a live loan. On a failed growth step the existing logical payload is
unchanged and execution traps before the caller can settle the owner. The two
outcomes assume that allocation checks precede publication. The native
`intrinsic_vec_push` growth path allocates before publishing pointer or capacity
and writes the element before publishing length. The interpreter's `VecPush`
allocates a child before appending it. The proof covers the logical payload
and terminal trap boundary. Allocator internals, transient locals, physical
layout, native instruction refinement, and unwinding are outside its scope.
