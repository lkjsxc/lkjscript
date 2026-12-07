import ObligationFacts

/-! Decode the standalone ownership effects of the first three definitions in
the delivery image. The kernel already checks the other locals, IO, loans,
slot initialization, and callee signatures. Unknown rows in these functions,
including the suffix after an early return, fail the decoder. -/
namespace DeliveryRows
open Obligation

structure Site where
  fnId : Nat
  ordinal : Nat
  token : String
  deriving DecidableEq, Repr

inductive Failure where
  | format
  | atRow (site : Site)
  | atType (typeId : Nat) (decl : String)
  deriving DecidableEq, Repr

abbrev Result := Except Failure
abbrev Tokens := List String

private def require (b : Bool) : Result Unit := unless b do throw .format

private def lift? (x : Option α) : Result α :=
  match x with | some a => .ok a | none => .error .format

-- Structural parsing reduces in Lean's kernel.
private def splitAt (sep : Char) (s : String) : List String :=
  go s.toList [] []
where
  go : List Char → List Char → List String → List String
    | [], token, done => (String.mk token.reverse :: done).reverse
    | c :: rest, token, done =>
      if c = sep then go rest [] (String.mk token.reverse :: done)
      else go rest (c :: token) done

private def begins (s pre : String) : Bool := pre.toList.isPrefixOf s.toList

private def nat (s : String) : Result Nat := do
  require (!s.toList.isEmpty)
  s.toList.foldlM (fun n c => do
    require ('0'.toNat ≤ c.toNat && c.toNat ≤ '9'.toNat)
    return n * 10 + (c.toNat - '0'.toNat)) 0

private def words (s : String) : Tokens := (splitAt ' ' s).filter (· != "")

/-- Type and local names may contain spaces. Take the first quoted IR name
before splitting the type shape or slot declaration. Other quoted strings
accepted by this fixture fragment have no whitespace. -/
private def named (kind : String) (s : String) : Result (String × Tokens) := do
  let head :: name :: rest := splitAt '"' s | throw .format
  require (head == kind ++ " ")
  return (name, words (String.intercalate "\"" rest))

private def fieldTypes : Tokens → Result (List Nat)
  | [] => pure []
  | _ :: ty :: more => return (← nat ty) :: (← fieldTypes more)
  | _ => throw .format

private def typeRow : Tokens → Result TypeRow
  | "struct" :: flag :: fields => do
    require (["consume","copy","move"].contains flag)
    return .record (flag == "consume") (flag == "copy") (← fieldTypes fields)
  | ["cell",n] | ["refcell",n] => return .cell (← nat n)
  | ["ref", _, n] | ["slice", _, n] | ["vec", n] | ["box", n]
  | ["array", n, _] => return .one (← nat n)
  | ["enum", _] => pure (.sum [])
  | ["dyn"] => pure (.dynSlots [])
  | ["int", _, _] => pure .leaf
  | [tag] => if ["unit","bool","char","f32","f64","file","world","str","stdout"].contains tag
      then pure .leaf else throw .format
  | _ => throw .format

private def typeTable (rows : List String) : Result Unit := do
  let mut n := 0
  let mut rev : List TypeRow := []
  let mut owner := none
  let mut boxI64 := false
  for line in rows do
    let mut children := []
    if begins line "type " then
      let (name,shape) ← named "type" line
      let row ← typeRow shape
      if n == 24 then
        let ["struct","consume","\"request\"",payload] := shape | throw .format
        require (name == "Pending")
        owner := some (line, ← nat payload)
      if n == 25 then boxI64 := shape == ["box","3"]
      if n != 24 then require (!row.marked)
      rev := row :: rev
      children := row.children
      n := n + 1
    else if begins line "variant " then
      let (_,fields) ← named "variant" line
      children ← fieldTypes fields
      let .sum variants :: rest := rev | throw .format
      rev := .sum (children :: variants) :: rest
    else if begins line "slot " then
      let (_,mode :: result :: params) ← named "slot" line | throw .format
      require (mode == "shared" || mode == "mut")
      let sig : Signature := ⟨← params.mapM nat, ← nat result⟩
      let .dynSlots slots :: rest := rev | throw .format
      rev := .dynSlots (sig :: slots) :: rest
      children := sig.result :: sig.params
    else if begins line "witness " then
      -- The boxed Store fixture has one owned witness with one method.
      let ["witness","owned",iface,payload,"none",method] := words line | throw .format
      let _ ← nat method
      let .dynSlots [_] := (← lift? (rev.reverse[← nat iface]?)) | throw .format
      let concrete ← nat payload
      if concrete == 24 then throw (.atType 24 line)
      require (concrete < n)
    else require (line == "endtype")
    if children.contains 24 then
      if (step {} .nestedToken).isNone then throw (.atType (n-1) line)
      else throw .format
  let some (decl,payload) := owner | throw .format
  unless payloadTypesOK rev.reverse payload do throw (.atType 24 decl)
  require (payload == 25 && boxI64)

inductive RowOp where
  | exec (op : Op)
  | branch | otherwise | endIf
  deriving Repr

structure Row where
  site : Site
  instruction : RowOp

/-- Validate canonical place tokens even for a row that will be refused by
the projected-loan guard. Index projections reference a local slot. -/
private def projections (slots : Nat) : Tokens → Result Unit
  | [] => pure ()
  | "deref" :: rest => projections slots rest
  | "field" :: k :: rest => do let _ ← nat k; projections slots rest
  | "index" :: i :: rest => do require ((← nat i) < slots); projections slots rest
  | "variant" :: tag :: k :: rest => do
    let _ ← nat tag
    let _ ← nat k
    projections slots rest
  | _ => throw .format

private def operation (locals : Array Nat) (ws : Tokens) : Result RowOp := do
  let slot := fun s => do
    let i ← nat s
    require (i < locals.size)
    pure i
  let ty := fun (i : Nat) => locals[i]?.getD locals.size
  let tagged := fun i => ty i == 24
  let ordinary := fun (args : Tokens) => do
    let ids ← args.mapM slot
    require (!(ids.any tagged))
    pure (RowOp.exec .nop)
  match ws with
  | ["int",d,_] | ["unit",d] => ordinary [d]
  | "borrow" :: d :: "mut" :: s :: place | "slice-borrow" :: d :: "mut" :: s :: place =>
    if tagged (← slot s) && !place.isEmpty then
      let _ ← slot d
      projections locals.size place
      return .exec .borrowToken
    require (ws.head? == some "borrow" && place == ["deref"])
    ordinary [d,s]
  | "view-range" :: d :: "mut" :: bound :: a :: b :: s :: place =>
    require (bound == "exclusive" || bound == "inclusive")
    let _ ← [d,a,b].mapM slot
    require (tagged (← slot s) && !place.isEmpty)
    projections locals.size place
    return .exec .borrowToken
  | ["read",d,"move",s,"field","0"] =>
    let i ← slot s
    require (tagged i && ty (← slot d) == 25)
    return .exec (.payload i)
  | ["read",d,"move",s] | ["assign",s,d] =>
    let (a,b) := (← slot s, ← slot d)
    require (ty a == ty b)
    if tagged a then return .exec (if ws.head? == some "assign" then .assign a b else .move a b)
    return .exec .nop
  | ["read",d,"copy",s] | ["read",d,"copy",s,"deref"] =>
    if tagged (← slot s) || tagged (← slot d) then return .exec .copyToken
    ordinary [s,d]
  | ["struct",d,s] =>
    let (a,b) := (← slot d, ← slot s)
    require (tagged a && ty b == 25)
    return .exec (.fresh a)
  | ["assign",s,d,"field","0"] =>
    require (tagged (← slot d) && ty (← slot s) == 25)
    return .exec .replacePayload
  | ["drop",s,"field","0"] =>
    let i ← slot s
    require (tagged i)
    return .exec (.dropField i false)
  | ["drop",s] | ["drop-if",s] =>
    let i ← slot s
    if tagged i then return .exec (if ws.head? == some "drop" then .drop i else .dropIf i)
    return .exec .nop
  | "intrinsic" :: d :: name :: args =>
    if (← (d :: args).mapM slot).any tagged then return .exec .intrinsicToken
    require (name == "\"box_new\"" && args.length == 1)
    ordinary (d :: args)
  | "call" :: d :: target :: args =>
    let ids ← args.mapM slot
    let t ← nat target
    let params ← lift? ([(0,[24,26,20]),(1,[24,26]),(5,[26,20,3,5]),(6,[26,3])].lookup t)
    require (ty (← slot d) == 0 && ids.map ty == params)
    match ids with
    | a :: _ => return .exec (if tagged a then .callArg a else .nop)
    | [] => throw .format
  | ["if",c] => require (ty (← slot c) == 1); return .branch
  | ["else"] => return .otherwise
  | ["end"] => return .endIf
  | ["return",s] =>
    let i ← slot s
    return .exec (.ret (if tagged i then some i else none))
  | _ => throw .format

structure Body where
  entry : State
  rows : List Row

private def function (id : Nat) (block : List String) : Result Body := do
  let h :: tail := block | throw .format
  require (some h == ["fn \"complete\" 3 0", "fn \"compensate\" 2 0", "fn \"deliver\" 6 1"][id]?)
  let (decls, inst) := tail.span (fun s => begins s "local ")
  let locals ← decls.mapM fun line => do
    let (_, [ty,flag]) ← named "local" line | throw .format
    require (flag == "mut" || flag == "let")
    nat ty
  let params ← lift? ([[24,26,20],[24,26],[1,3,20,20,26,26]][id]?)
  require (locals.take params.length == params)
  let code ← inst.zipIdx.mapM fun (line,k) => do
    let token :: ws := words line | throw .format
    require (begins token "@")
    return (⟨⟨id,k,token⟩,← operation locals.toArray ws⟩ : Row)
  return ⟨.entry ((params.zipIdx.filter (·.1 == 24)).map Prod.snd),code⟩

private def readBody (id : Nat) (rows : List String) : Result (Body × List String) := do
  let (b,r) := rows.span (· != "endfn")
  let "endfn" :: tail := r | throw .format
  return (← function id b, tail)

-- In the remaining dependency bodies ordinary checked-IR typing suffices:
-- no local (including parameters) or function result can hold the sole marked type.
private def unmarkedTail (rows : List String) : Result Unit := do
  for line in rows do
    if begins line "local " then
      let (_, [ty,_]) ← named "local" line | throw .format
      require ((← nat ty) != 24)
    else if begins line "fn " then
      let (_, _ :: ret :: _) ← named "fn" line | throw .format
      require ((← nat ret) != 24)
    else
      require (begins line "@" || line == "endfn" || begins line "return-leaf ")

private def bodies (rows : List String) : Result (List Body) := do
  let "lkjscript-ir 1" :: tail := rows | throw .format
  let (sources, rest) := tail.span (fun s => begins s "source ")
  require (!sources.isEmpty)
  let (types, fns) := rest.span (fun s => !begins s "fn ")
  typeTable types
  let (complete,r) ← readBody 0 fns
  let (compensate,r) ← readBody 1 r
  let (deliver,r) ← readBody 2 r
  require (r.head? == some "fn \"run_case\" 2 0")
  unmarkedTail r
  return [complete,compensate,deliver]

abbrev Located := Site × Op
abbrev Path := State × List Located

/-- Only deliver branches, exactly once with an else. The straight-line
projection stops at the first return of its selected arm. Still decode and
check all instructions and control delimiters, even after a return. -/
private def path (b : Body) (choice : Option Bool) : Result Path := do
  let mut active := true
  let mut arm := 0
  let mut terminal := false
  let mut rev := []
  for row in b.rows do
    match row.instruction with
    | .branch =>
      require (arm == 0 && choice.isSome)
      arm := 1
      active := choice.getD false
    | .otherwise =>
      require (arm == 1)
      arm := 2
      active := !choice.getD false
    | .endIf =>
      require (arm == 2)
      arm := 3
      active := true
    | .exec op =>
      if active && !terminal then
        rev := (row.site,op) :: rev
        if let .ret _ := op then terminal := true
  require (arm == (if choice.isSome then 3 else 0) && terminal)
  return (b.entry,rev.reverse)

def paths (rows : List String) : Result (List Path) := do
  let [a,b,c] ← bodies rows | throw .format
  return [← path a none, ← path b none, ← path c (some true), ← path c (some false)]

def runAt (s : State) : List Located → Result Site
  | [] => throw .format
  | (site,op) :: more => do
    let some t := step s op | throw (.atRow site)
    match op with
    | .ret _ => require more.isEmpty; return site
    | .trap => throw .format
    | _ => runAt t more

def verdict (rows : List String) : Result (List Site) := do
  (← paths rows).mapM fun (s,ops) => runAt s ops

def allChecked (rows : List String) : Bool :=
  match paths rows with
  | .error _ => false
  | .ok ps => ps.all fun (s,ops) => checkPath s (ops.map Prod.snd)

/-- For every position reached on either delivery branch or in either handler,
the decoded suffix accounts for each token that was live at that position. -/
def AccountedFile (rows : List String) : Prop :=
  ∀ ps, paths rows = .ok ps → ∀ p ∈ ps, ∀ pre tail t i,
    p.2.map Prod.snd = pre ++ tail → Prefix p.1 pre t → i ∈ t.whole → Accounted i tail

theorem file_accounts {rows : List String} (h : allChecked rows = true) : AccountedFile rows := by
  intro ps decoded p mem pre tail t i splitAt reached owns
  unfold allChecked at h
  rw [decoded] at h
  have ok := List.all_eq_true.mp h p mem
  change checkPath p.1 (p.2.map Prod.snd) = true at ok
  rw [splitAt] at ok
  exact every_live_token ok reached owns

#print axioms file_accounts

end DeliveryRows

/-- Quote every line, including function bodies outside the decoded fragment.
Only one final newline is stripped. No instruction decoding is delegated to
this I/O bridge. -/
def main (args : List String) : IO Unit := do
  let [path,output] := args | throw (IO.userError "expected input.lkjir and quoted.lean")
  let raw ← IO.FS.readFile path
  let "" :: rev := (raw.splitOn "\n").reverse | throw (IO.userError "unterminated IR")
  let quote := String.intercalate ",\n" (rev.reverse.map reprStr)
  IO.FS.writeFile output s!"import DeliveryRows\nopen DeliveryRows\nset_option maxRecDepth 12000\nset_option maxHeartbeats 5000000\ndef rows : List String := [\n{quote}]\n"
