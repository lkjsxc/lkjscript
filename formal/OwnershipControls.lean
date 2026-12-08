import DisjointSelection

namespace SplitPartitions.Controls

theorem equal_indices_refused : (select 3 1 1).isNone = true := by decide
theorem left_bounds_refused : (select 3 3 1).isNone = true := by decide
theorem right_bounds_refused : (select 3 1 3).isNone = true := by decide
theorem distinct_indices_selected : (select 3 2 0).isSome = true := by decide

end SplitPartitions.Controls
