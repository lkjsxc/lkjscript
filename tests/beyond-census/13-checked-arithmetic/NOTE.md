# Range errors before publication

Closest Rust: `fn price(seats: u16, cents: u16) -> u16 { seats * cents }`. rustc's
`arithmetic_overflow` lint sees only constant expressions; this call panics in debug builds
and wraps to 24464 in release. lkjscript always traps (R0001) on both routes, which is already
better than release Rust, but the twin publishes. Beyond Rust needs range facts carried
through calls (the formal checked-arithmetic model on successor main is not a compiler rule).
`E_OVERFLOW` is a proposed name.
