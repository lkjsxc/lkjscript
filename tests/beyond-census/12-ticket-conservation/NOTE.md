# Conservation of linear values in containers

Closest Rust: `Vec<Job>` with a `#[must_use]` job. `truncate`, `clear` or letting the
vector go out of scope drops pending jobs. The lkjscript job owns an affine payload.
Both twins and the right program are refused because `Vec<Job>` nests the must-consume
token. Queue item #12 tracks admitting linear elements while preserving conservation.
