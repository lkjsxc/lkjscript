# Sealed owner invariants

Closest Rust: `mod gauge { pub struct Percent { value: u8 } ... }`. Every function in
`gauge` can construct or write the representation. These specimens ask whether the
representation can be limited to the type's own methods. lkjscript `#[sealed]` restricts
the representation to the defining checking unit. The construction and write in these twins
are both inside that unit, so both publish.
