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

theorem emitted_call_sites :
    (body Disjoint.rows 0 "split" >>= contract) = some ⟨⟨0, []⟩, [1], [0]⟩ ∧
    atSite Disjoint.rows 0 "split" 3 = some ["intrinsic", "6", "\"disjoint_mut\"", "5", "3", "4"] ∧
    atSite Disjoint.rows 0 "split" 7 = some ["return", "6"] ∧
    atSite Disjoint.rows 2 "transported" 6 = some ["borrow", "8", "mut", "7"] ∧
    atSite Disjoint.rows 2 "transported" 7 = some ["slice-borrow", "9", "mut", "8", "deref"] ∧
    atSite Disjoint.rows 2 "transported" 11 = some ["call", "12", "0", "9", "10", "11"] ∧
    atSite Disjoint.rows 2 "transported" 12 = some ["read", "13", "move", "12", "field", "0"] ∧
    atSite Disjoint.rows 2 "transported" 14 = some ["read", "15", "move", "12", "field", "1"] := by decide

theorem transport_contract_agrees :
    (body RawPair.rows 0 "split" >>= contract) = some ⟨⟨0, []⟩, [0], [1]⟩ ∧
    atSite RawPair.rows 0 "split" 0 = some ["intrinsic", "3", "disjoint_mut", "0", "1", "2"] ∧
    atSite RawPair.rows 0 "split" 1 = some ["return", "3"] ∧
    atSite RawPair.rows 1 "probe" 6 = some ["call", "6", "0", "5", "3", "4"] ∧
    (body WrongOwner.rows 0 "split" >>= contract).isNone = true ∧
    (body RepeatedLeaf.rows 0 "split" >>= contract).isNone = true := by decide

#print axioms emitted_disjoint_sites
#print axioms intrinsic_guard_agrees
#print axioms emitted_call_sites
#print axioms transport_contract_agrees
