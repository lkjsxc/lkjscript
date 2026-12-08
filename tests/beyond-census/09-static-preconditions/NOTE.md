# Preconditions discharged before publication

Closest Rust: `assert!(count <= input.len())` or slice bounds checks; both fail at run time.
lkjscript states the requirement as a checked clause and enforces it on every route, but both
twins publish: the visibly short literal frame traps R0009 only when executed, and a wrapper
that forgets to restate `input.len() >= 4` is accepted (and happens to run). Beyond Rust here
needs the checker to discharge preconditions at direct calls (or require callers to carry them)
and to refuse an unprovable call before publication.
