import Init

/-- Quote the entire canonical file, including the numeric function-table order.
    Only the final newline is removed. Kernel-side readers interpret the rows. -/
def main (args : List String) : IO Unit := do
  let [path, output, moduleName] := args | throw (IO.userError "expected IR, output, proof module")
  let text ← IO.FS.readFile path
  let "" :: rev := (text.splitOn "\n").reverse | throw (IO.userError "unterminated IR file")
  let quoted := String.intercalate ",\n" (rev.reverse.map reprStr)
  IO.FS.writeFile output s!"import {moduleName}\nset_option maxRecDepth 16384\nset_option maxHeartbeats 1600000\ndef rows : List String := [\n{quoted}]\n"
