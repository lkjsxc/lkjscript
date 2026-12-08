# Protocol completion on every path

Closest Rust: a transaction guard type with `#[must_use]`. A refactor to `?` drops an
open batch on the error path without complaint; Drop-based rollback is implicit and cannot
be required to be an explicit decision. A linear `Batch` would make commit-or-rollback a
checked obligation on every exit, including `?`. Since successor `81c60652f` the `?` twin is
refused with `E_OBLIGATION`. The calculus refuses a mutable loan into the payload, so the
right program threads the batch by value (`batch = record(batch, v)`): a typestate-style
update rather than `batch.entries.push(v)`.
