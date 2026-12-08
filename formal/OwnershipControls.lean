import DisjointSelection
import PairTransport
import SplitPartitionControls

namespace SplitPartitions.Controls

theorem equal_indices_refused : (select 3 1 1).isNone = true := by decide
theorem left_bounds_refused : (select 3 3 1).isNone = true := by decide
theorem right_bounds_refused : (select 3 1 3).isNone = true := by decide
theorem distinct_indices_selected : (select 3 2 0).isSome = true := by decide

end SplitPartitions.Controls

namespace PairTransport.Controls

open SplitPartitions SplitPartitions.Controls

def selected : Input := ⟨0, []⟩
def contract : Contract := ⟨selected, [0], [1]⟩
def field (index : Nat) : Source := ⟨0, [index], []⟩
def child (edge : Edge) : Source := ⟨0, [], [edge]⟩
def outputs (left right : List Source) : Loans := [([0], left), ([1], right)]

theorem opposite_leaves_transport :
    admitted contract (outputs [child (low first)] [child (high first)]) = true := by decide

theorem both_normal_returns_transport :
    admitted contract (outputs [field 0] [field 1]) = true ∧
    admitted contract (outputs [field 1] [field 0]) = true := by decide

theorem refused_declarations :
    (declare [([0], selected), ([1], ⟨1, []⟩)]).isNone = true ∧
    (declare [([0], selected), ([0], selected)]).isNone = true := by decide

theorem refused_holders :
    admitted contract [([0], [field 0])] = false ∧
    admitted contract [([0], [field 0]), ([0], [field 0]), ([1], [field 1])] = false ∧
    admitted contract (outputs [] [field 1]) = false := by decide

theorem wrong_owner_refused :
    admitted contract (outputs [field 0] [⟨1, [1], []⟩]) = false ∧
    admitted ⟨⟨0, [0]⟩, [0], [1]⟩ (outputs [field 0] [field 1]) = false := by decide

theorem same_cell_refused :
    admitted contract (outputs [field 0] [field 0]) = false := by decide

-- Only one of four combinations overlaps. Zipping or checking just the first
-- source would miss it.
theorem joined_overlap_refused :
    admitted contract (outputs [field 0, field 1] [field 1, field 2]) = false := by decide

theorem retained_site_refused :
    (instantiate [[low group, low nested]] [] [low group] nested).isNone = true ∧
    (instantiate [] [[low group, low nested]] [low group] nested).isNone = true := by decide

theorem call_keeps_mapped_ancestry :
    ((instantiate [[low group]] [] [low group] nested).map (List.map keys)) =
      some [[(10, 0), (11, 0)], [(10, 0), (11, 1)], [(10, 0)]] := by decide

end PairTransport.Controls
