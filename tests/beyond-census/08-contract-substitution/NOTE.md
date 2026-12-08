# Contract substitution in trait implementations

Closest Rust: the trait without `#[requires]`/`#[ensures]` (Rust has no contracts; the
`contracts` crate's attributes are not checked against trait declarations). lkjscript makes
implementations inherit the trait's clauses and refuses an implementation that restates them
differently, stronger precondition or weaker postcondition (two twins refused).

Gap: `wrong-silent-violation` inherits the clauses and violates the postcondition in its body.
It is enforced by an always-on guard (R0010 at run time), but published: refusing it needs a
static discharge of the inherited postcondition against the body.
