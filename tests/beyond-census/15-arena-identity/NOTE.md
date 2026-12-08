# Branded handles

Closest Rust: `slotmap::SlotMap<DefaultKey, Node>` or a typed arena: keys are not branded by
their map, so a key from another map of the same type silently addresses a different element
(or misses). GhostCell-style invariant-lifetime brands can refuse it, but only by opting in to
a closure-scoped API. Each lkjscript arena assigns its own identity. A foreign handle
publishes but lookup returns `None`, and the twin's `unwrap` traps with R0016.
Refusal before publication would require a static brand.
