import VecFieldIR

namespace VecFieldLoanChecks

open VecFieldBinding VecFieldLoan

def positive := select Push.rows 4

def rows := (positive.map (·.rows)).getD []

theorem accepted : verdict Push.rows 4 = some true := by decide

theorem exact_sites : rows[4]? = some (.fieldBorrow 2 0) ∧
    rows[5]? = some (.intrinsic "vec_push" 3 [2, 1]) ∧
    (positive.bind (·.callee.ops[5]?)) = some ["@21:9", "intrinsic", "3", "\"vec_push\"", "2", "1"] := by
  decide

theorem borrow_push_edge : Edge rows 4 5 ∧ (∀ pred, Edge rows pred 5 → pred = 4) ∧
    (∀ succ, Edge rows 4 succ → succ = 5) := by
  exact ⟨Edge.next exact_sites.1 trivial, fun _ edge => unique_incoming exact_sites.1 edge,
    fun _ edge => unique_outgoing exact_sites.1 edge⟩

theorem caller_discharges :
    positive.map (fun chosen => ownerExit chosen.table chosen.callee) = some true := by decide

-- `some false` requires successful extraction of the projected borrow and its
-- typed owner before a negative verdict can count.
theorem replacement : verdict Replace.rows 4 = some false := by decide
theorem wrong_receiver : verdict WrongReceiver.rows 4 = some false := by decide
theorem forwarded : verdict Forward.rows 4 = some false := by decide
theorem bypassed : verdict Bypass.rows 4 = some false := by decide
theorem dormant : verdict Dormant.rows 5 = some false := by decide

theorem parent_and_payload_conflict :
    Origin.overlaps ⟨1, []⟩ ⟨1, [0]⟩ = true ∧ Origin.overlaps ⟨1, [0]⟩ ⟨4, []⟩ = false := by decide

theorem concrete_transfer :
    (do
      let whole ← borrowOwner 1 [] (.available ([] : List Nat))
      let field ← borrowField 1 [⟨4, []⟩] rows 4 2 0 whole
      let .resumed afterPush ← push true 42 field | none
      let available ← endCall afterPush
      let (payload, emptyOwner) ← movePayload available
      let finished ← dropShell emptyOwner
      pure (payload, normalReturn finished)) = some ([42], true) := by decide

end VecFieldLoanChecks
