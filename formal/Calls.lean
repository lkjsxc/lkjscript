import Scalar

namespace Lkj.Calls

inductive Expr where
  | arg (i : Nat)
  | lit (v : Word)
  | bin (op : Bin) (a b : Expr)
  deriving Repr, DecidableEq

def Expr.eval (ρ : Nat → Word) : Expr → Word
  | .arg i => ρ i
  | .lit v => v
  | .bin op a b => op.eval (a.eval ρ) (b.eval ρ)

inductive Stmt (n : Nat) where
  | scalar (i : Instr n)
  | call (dst : Fin n) (target : Nat) (args : List (Fin n))

structure Function where
  name : String
  arity : Nat
  size : Nat
  code : List (Stmt size)
  result : Fin size

def mapFrame (f : α → β) (s : Slots n α) : Slots n β := fun i => (s i).map f

theorem map_set (f : α → β) (s : Slots n α) (i : Fin n) (v : Option α) :
    mapFrame f (setSlot s i v) = setSlot (mapFrame f s) i (v.map f) := by
  funext j
  by_cases h : j = i <;> simp [mapFrame, setSlot, h]

theorem map_put (f : α → β) (s : Slots n α) (i : Fin n) (v : α) :
    (put s i v).map (mapFrame f) = put (mapFrame f s) i (f v) := by
  cases h : s i <;> simp [mapFrame, put, h, map_set]

private theorem map_step (ρ : Nat → Word) (s : Slots n Expr) (i : Instr n) :
    (step Expr.lit Expr.bin s i).map (mapFrame (Expr.eval ρ)) =
      step id Bin.eval (mapFrame (Expr.eval ρ) s) i := by
  cases i with
  | lit d v => exact map_put _ _ _ _
  | copy d a => cases h : s a <;> simp [step, mapFrame, h, map_put]
  | transfer d a => cases h : s a <;> simp [step, mapFrame, h, map_put, map_set]
  | assign a d =>
    by_cases eq : a = d
    · simp [step, eq]
    · cases h : s a <;> simp [step, eq, mapFrame, h, map_put, map_set]
  | binary d op a b =>
    by_cases eq : b = a
    · subst b
      cases h : s a <;> simp [step, setSlot, mapFrame, h]
    · cases ha : s a <;> cases hb : s b <;>
        simp [step, mapFrame, ha, hb, map_put, map_set, setSlot, eq, Expr.eval]
  | drop a => cases h : s a <;> simp [step, mapFrame, h, map_set]

/-- Consuming the same caller slot twice fails, even for two Copy parameters. -/
def takeArgs (s : Slots n α) : List (Fin n) → Option (List α × Slots n α)
  | [] => some ([], s)
  | i :: is => do
    let x ← s i
    let (xs, rest) ← takeArgs (setSlot s i none) is
    return (x :: xs, rest)

def fresh (n : Nat) (args : List α) : Slots n α := fun i => args[i.val]?

/-- Parameter order and the entire residual caller frame commute with substitution. -/
theorem argument_substitution (f : α → β) (s : Slots n α) (args : List (Fin n)) :
    (takeArgs s args).map (fun (xs, rest) => (xs.map f, mapFrame f rest)) =
      takeArgs (mapFrame f s) args := by
  induction args generalizing s with
  | nil => rfl
  | cons i is ih =>
    simp only [takeArgs, mapFrame]
    cases h : s i with
    | none => simp [h]
    | some x =>
      dsimp only [Bind.bind, Option.bind, Option.map]
      rw [show (setSlot (mapFrame f s) i none) = mapFrame f (setSlot s i none) from
        (map_set f s i none).symm, ← ih]
      cases takeArgs (setSlot s i none) is <;> rfl

theorem frame_substitution (f : α → β) (args : List α) :
    mapFrame f (fresh n args) = fresh n (args.map f) := by
  funext i
  simp [mapFrame, fresh, List.getElem?_map]

def finish (r : Fin n) (s : Slots n α) : Option α :=
  if cleanReturn s r then s r else none

def runCode (lit : Word → α) (bin : Bin → α → α → α)
    (invoke : Nat → List α → Option α) (r : Fin n) (s : Slots n α) :
    List (Stmt n) → Option α
  | [] => finish r s
  | .scalar i :: code => do runCode lit bin invoke r (← step lit bin s i) code
  | .call d g args :: code => do
    let (xs, rest) ← takeArgs s args
    let v ← invoke g xs
    runCode lit bin invoke r (← put rest d v) code

private theorem map_code (ρ : Nat → Word)
    (sym : Nat → List Expr → Option Expr) (con : Nat → List Word → Option Word)
    (h : ∀ g xs, (sym g xs).map (Expr.eval ρ) = con g (xs.map (Expr.eval ρ)))
    (r : Fin n) (s : Slots n Expr) (code : List (Stmt n)) :
    (runCode Expr.lit Expr.bin sym r s code).map (Expr.eval ρ) =
      runCode id Bin.eval con r (mapFrame (Expr.eval ρ) s) code := by
  induction code generalizing s with
  | nil =>
    have hc : cleanReturn (mapFrame (Expr.eval ρ) s) r = cleanReturn s r := by
      unfold cleanReturn
      congr 1
      funext i
      cases h : s i <;> simp [mapFrame, h]
    simp only [runCode, finish, hc]
    split <;> rfl
  | cons op code ih =>
    cases op with
    | scalar i =>
      simp only [runCode, ← map_step]
      cases step Expr.lit Expr.bin s i with
      | none => rfl
      | some t => exact ih t
    | call d g args =>
      simp only [runCode, ← argument_substitution]
      cases takeArgs s args with
      | none => rfl
      | some pair =>
        obtain ⟨xs, rest⟩ := pair
        dsimp only [Bind.bind, Option.bind, Option.map]
        rw [← h]
        cases sym g xs with
        | none => rfl
        | some v =>
          dsimp only [Bind.bind, Option.bind, Option.map]
          rw [← map_put]
          cases put rest d v with
          | none => rfl
          | some t => exact ih t

/-- Depth comes from the file's function count. A cycle or unresolved edge
    is refused by closedGraph before the public text witness runs. -/
def run (lit : Word → α) (bin : Bin → α → α → α) (fs : List Function) :
    Nat → Nat → List α → Option α
  | 0, _, _ => none
  | depth + 1, idx, xs => do
    let fn ← fs[idx]?
    guard (xs.length == fn.arity && fn.arity ≤ fn.size)
    runCode lit bin (run lit bin fs depth) fn.result (fresh fn.size xs) fn.code

/-- Independent concrete frames and symbolic frames agree, including refusal.
    Every call invokes the target on a fresh frame; only its result is written
    into the caller left over after left-to-right argument consumption. -/
theorem result_agreement (ρ : Nat → Word) (fs : List Function) (depth idx : Nat) (xs : List Expr) :
    (run Expr.lit Expr.bin fs depth idx xs).map (Expr.eval ρ) =
      run id Bin.eval fs depth idx (xs.map (Expr.eval ρ)) := by
  induction depth generalizing idx xs with
  | zero => rfl
  | succ k ih =>
    simp only [run, List.length_map]
    cases h : fs[idx]? with
    | none => rfl
    | some fn =>
      dsimp only [Bind.bind, Option.bind]
      by_cases ha : (xs.length == fn.arity && decide (fn.arity ≤ fn.size)) = true
      · simp [guard, ha, ← frame_substitution (Expr.eval ρ), map_code ρ _ _ ih]
      · simp [guard, ha]

/-- All call targets must resolve along every path within |functions| frames.
    The bound follows from having distinct vertices on an acyclic path and
    does not depend on source ordering. Empty-argument entry wrappers are allowed. -/
def reachable (fs : List Function) : Nat → Nat → Bool
  | 0, _ => false
  | depth + 1, idx =>
    match fs[idx]? with
    | none => false
    | some fn => fn.code.all fun
      | .scalar _ => true
      | .call _ target _ => reachable fs depth target

def closedGraph (fs : List Function) : Bool :=
  (List.range fs.length).all (reachable fs fs.length)

end Lkj.Calls
