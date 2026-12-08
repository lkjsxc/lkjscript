# Disjoint footprints

Closest Rust: `let (a, c) = (&mut cells[0], &mut cells[2]);` is refused (E0499); Rust needs
`split_at_mut` or `get_disjoint_mut`, which check distinctness at run time and panic or
return an error for equal indices. The beyond-Rust program is the right one: distinct constant
slots admitted statically, while the same-slot twin stays refused. lkjscript provides
`disjoint_mut` with a checked distinctness test and can carry those loans in ordinary
returns. Both direct indexing specimens still receive `E_BORROW`.
