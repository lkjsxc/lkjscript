# Client-pinned import laws

Closest Rust: `quota::clamp(i64) -> i64` in a dependency, documented to return 0..=100.
A new version that stops clamping keeps the signature, so `cargo update` builds and the
client's table index panics later. lkjscript can pin a first-argument or zero scalar law.
This client needs the stronger range proposition that the quota stays within 0..=100.
Here a provider that drops its `#[ensures]` still publishes, and one that keeps and
violates it traps R0010 on the violating call. Queue item #10 tracks the range-law work.
