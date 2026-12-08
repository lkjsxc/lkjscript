import OwnershipIR

set_option maxRecDepth 16384
set_option maxHeartbeats 2400000

open OwnershipBinding

private def atSite (rows : List String) (fn : Nat) (name : String) (site : Nat) :=
  body rows fn name >>= (pc · site)

theorem emitted_disjoint_sites :
    (body Disjoint.rows 1 "direct" >>= (arrayOwner · 3)) = some (6, 3) ∧
    atSite Disjoint.rows 3 "main" 0 = some ["int", "0", "0"] ∧
    atSite Disjoint.rows 3 "main" 1 = some ["int", "1", "2"] ∧
    atSite Disjoint.rows 3 "main" 2 = some ["call", "2", "1", "0", "1"] ∧
    atSite Disjoint.rows 1 "direct" 5 = some ["read", "7", "copy", "0"] ∧
    atSite Disjoint.rows 1 "direct" 6 = some ["read", "8", "copy", "1"] ∧
    (SplitPartitions.select 3 0 2).isSome = true ∧
    atSite Disjoint.rows 1 "direct" 7 = some ["slice-borrow", "9", "mut", "6"] ∧
    atSite Disjoint.rows 1 "direct" 8 = some ["intrinsic", "10", "\"disjoint_mut\"", "9", "7", "8"] ∧
    atSite Disjoint.rows 1 "direct" 9 = some ["read", "11", "move", "10", "field", "0"] ∧
    atSite Disjoint.rows 1 "direct" 11 = some ["read", "13", "move", "10", "field", "1"] := by decide

theorem intrinsic_guard_agrees :
    let outcome rows := ((body rows 0 "probe" >>= (rawSplit · 6)).map Option.isSome)
    outcome RawSplit.rows = some true ∧ outcome Equal.rows = some false ∧
      outcome LeftOob.rows = some false ∧ outcome RightOob.rows = some false := by decide

#print axioms emitted_disjoint_sites
#print axioms intrinsic_guard_agrees
