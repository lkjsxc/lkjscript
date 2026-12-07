import Input

/-! Parse canonical function blocks without renumbering direct call targets.
    The driver supplies every type and every complete body in file order. -/
namespace Lkj.Bundle
open Input

structure Table where
  types : List String
  bodies : List (List String)

/-- The section reader consumes all lines and refuses incomplete functions. -/
private def blocks (closed : List (List String)) (body : List String) :
    List String → Option (List (List String))
  | [] => if body.isEmpty then some closed.reverse else none
  | s :: ss =>
    if s == "endfn" then
      if body.isEmpty then none else blocks (body.reverse :: closed) [] ss
    else if body.isEmpty != ((words s).head? == some "fn") then none
    else blocks closed (s :: body) ss

def parse (lines : List String) : Option Table := do
  let "lkjscript-ir 1" :: rest := lines | none
  let (_, rest) := rest.span (fun s => (words s).head? == some "source")
  let (types, rest) := rest.span (fun s => (words s).head? == some "type")
  guard (types.take 7 == ["type \"()\" unit", "type \"bool\" bool", "type \"i32\" int 32 signed",
    "type \"i64\" int 64 signed", "type \"usize\" int 64 unsigned", "type \"u8\" int 8 unsigned", "type \"f64\" f64"])
  return ⟨types, ← blocks [] [] rest⟩

/-- Canonical type labels may contain spaces, including "&mut t3". -/
def typeWords (line : String) : Option (List String) := do
  let ["type ", _, suffix] := splitChar '"' line | none
  let "" :: tokens := words suffix | none
  return tokens

def localType (line : String) : Option Nat := do
  let ["local", name, ty, mode] := words line | none
  guard (name.toList.head? == some '"' && name.toList.getLast? == some '"')
  guard (mode == "let" || mode == "mut")
  decimal ty.toList

def opWords (line : String) : Option (List String) := do
  let loc :: op := words line | none
  guard (location loc)
  return op

end Lkj.Bundle
