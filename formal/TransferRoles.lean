import BoundsFacts

/-! A test specification of the row grammar and operand roles in docs/ir.md,
plus the conservative base invalidation measured by the production oracle.
Equality on an arbitrary row checks the refusal arm too: adding a decoder
shape requires extending both this specification and the fixture coverage.
The independently executed checker, not this specification, supplies the
write-set observations in TransferCases. -/
namespace Lkj.Bounds.Audit
open Input

private def token (s : String) := decimal s.toList

private def documentedTransfer : List String → Option Transfer
  | ["read", dst, "copy", src] => return .copy (← token dst) (← token src)
  | ["read", dst, "move", src] => return .move (← token dst) (← token src)
  | ["assign", src, dst] => return .move (← token dst) (← token src)
  | ["int", dst, _] | ["unit", dst] | ["drop", dst] => return .forget [← token dst]
  | ["binary", dst, "\"+\"", left, right] =>
      return .forget [← token dst, ← token left, ← token right]
  | ["borrow", dst, "shared", base, "deref"] =>
      return .forget [← token dst, ← token base]
  | ["view-range", dst, "shared", "exclusive", start, stop, base, "deref"] =>
      return .forget [← token dst, ← token start, ← token stop, ← token base]
  | _ => none

theorem transferRoles (row : List String) : transfer row = documentedTransfer row := by rfl

theorem exitRoles (tys : List Nat) (r : String) :
    exitTransfer tys ["return", r] =
      (do let result ← decimal r.toList
          guard (tys[result]? == some 3)
          return .forget [result]) := by rfl

#print axioms transferRoles
#print axioms exitRoles
end Lkj.Bounds.Audit
