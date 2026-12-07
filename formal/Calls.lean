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

/-- Signed i64 arithmetic checks the exact mathematical result, not its
    modular projection. The same rule serves all three integer operations. -/
inductive CheckedOp where
  | add | sub | mul
  deriving Repr, DecidableEq

def CheckedOp.exact : CheckedOp → Int → Int → Int
  | .add => (· + ·)
  | .sub => (· - ·)
  | .mul => (· * ·)

def CheckedOp.eval (op : CheckedOp) (a b : Word) : Option Word :=
  let z := op.exact a.toInt b.toInt
  if -(2^63 : Int) ≤ z ∧ z < 2^63 then some (BitVec.ofInt 64 z) else none

theorem CheckedOp.overflow (op : CheckedOp) (a b : Word) :
    op.eval a b = none ↔
      ¬ (-(2^63 : Int) ≤ op.exact a.toInt b.toInt ∧ op.exact a.toInt b.toInt < 2^63) := by
  dsimp only [CheckedOp.eval]
  split <;> simp_all

theorem CheckedOp.normal (op : CheckedOp) (a b w : Word) :
    op.eval a b = some w ↔
      -(2^63 : Int) ≤ op.exact a.toInt b.toInt ∧
      op.exact a.toInt b.toInt < 2^63 ∧ w.toInt = op.exact a.toInt b.toInt := by
  dsimp only [CheckedOp.eval]
  split
  next h =>
    have exactValue := BitVec.toInt_ofInt_eq_self (w := 64) (by decide) h.1 h.2
    constructor
    · intro eq
      rw [← Option.some.inj eq]
      exact ⟨h.1, h.2, exactValue⟩
    · rintro ⟨_, _, eq⟩
      exact congrArg some (BitVec.eq_of_toInt_eq (exactValue.trans eq.symm))
  next h =>
    constructor
    · intro eq; contradiction
    · rintro ⟨lo, hi, _⟩; exact (h ⟨lo, hi⟩).elim

/-- A partial certificate records strict sequencing even when a checked
    intermediate or a callee's result is discarded. -/
inductive CheckedExpr where
  | arg (i : Nat)
  | lit (v : Word)
  | bin (op : Bin) (a b : CheckedExpr)
  | checked (op : CheckedOp) (a b : CheckedExpr)
  | seq (first result : CheckedExpr)
  deriving Repr, DecidableEq

def liftBinary (op : Word → Word → Option Word) (a b : Option Word) : Option Word := do
  op (← a) (← b)

def CheckedExpr.eval (ρ : Nat → Option Word) : CheckedExpr → Option Word
  | .arg i => ρ i
  | .lit v => some v
  | .bin op a b => liftBinary (fun x y => some (op.eval x y)) (a.eval ρ) (b.eval ρ)
  | .checked op a b => liftBinary op.eval (a.eval ρ) (b.eval ρ)
  | .seq a b => (a.eval ρ).bind fun _ => b.eval ρ

/-- Avoid duplicating the same expression when a checked row directly returns
    its own value. This is safe because these expressions are pure. -/
def CheckedExpr.sequence (a b : CheckedExpr) : CheckedExpr :=
  if a = b then b else .seq a b

theorem CheckedExpr.eval_sequence (ρ : Nat → Option Word) (a b : CheckedExpr) :
    (a.sequence b).eval ρ = (a.eval ρ).bind (fun _ => b.eval ρ) := by
  unfold sequence
  split
  next h => subst b; cases a.eval ρ <;> rfl
  next => rfl

inductive Stmt (n : Nat) where
  | scalar (i : Instr n)
  | checked (dst : Fin n) (op : CheckedOp) (left right : Fin n)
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

private theorem map_step (f : α → β)
    (litA : Word → α) (binA : Bin → α → α → α)
    (litB : Word → β) (binB : Bin → β → β → β)
    (hlit : ∀ w, f (litA w) = litB w)
    (hbin : ∀ op a b, f (binA op a b) = binB op (f a) (f b))
    (s : Slots n α) (i : Instr n) :
    (step litA binA s i).map (mapFrame f) =
      step litB binB (mapFrame f s) i := by
  cases i with
  | lit d v => rw [step, step, ← hlit]; exact map_put _ _ _ _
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
        simp [step, mapFrame, ha, hb, map_put, map_set, setSlot, eq, hbin]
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

/-- The outer Option refuses malformed frames or unsupported operations.
    The payload algebra can separately represent a checked overflow. -/
structure Algebra (α : Type) where
  lit : Word → α
  bin : Bin → α → α → α
  checked : CheckedOp → α → α → Option α
  seq : α → α → α

def runCodeWith (alg : Algebra α) (invoke : Nat → List α → Option α)
    (r : Fin n) (s : Slots n α) : List (Stmt n) → Option α
  | [] => finish r s
  | .scalar i :: code => do runCodeWith alg invoke r (← step alg.lit alg.bin s i) code
  | .checked d op a b :: code => do
    let (xs, rest) ← takeArgs s [a,b]
    let [x,y] := xs | none
    let v ← alg.checked op x y
    let t ← put rest d v
    return alg.seq v (← runCodeWith alg invoke r t code)
  | .call d g args :: code => do
    let (xs, rest) ← takeArgs s args
    let v ← invoke g xs
    let t ← put rest d v
    return alg.seq v (← runCodeWith alg invoke r t code)

def total (lit : Word → α) (bin : Bin → α → α → α) : Algebra α :=
  ⟨lit, bin, fun _ _ _ => none, fun _ b => b⟩

abbrev runCode {n : Nat} (lit : Word → α) (bin : Bin → α → α → α) :=
  @runCodeWith α n (total lit bin)

structure Hom (f : α → β) (a : Algebra α) (b : Algebra β) : Prop where
  lit : ∀ w, f (a.lit w) = b.lit w
  bin : ∀ op x y, f (a.bin op x y) = b.bin op (f x) (f y)
  checked : ∀ op x y, (a.checked op x y).map f = b.checked op (f x) (f y)
  seq : ∀ x y, f (a.seq x y) = b.seq (f x) (f y)

private theorem map_code (f : α → β) (a : Algebra α) (b : Algebra β) (hom : Hom f a b)
    (sym : Nat → List α → Option α) (con : Nat → List β → Option β)
    (h : ∀ g xs, (sym g xs).map f = con g (xs.map f))
    (r : Fin n) (s : Slots n α) (code : List (Stmt n)) :
    (runCodeWith a sym r s code).map f =
      runCodeWith b con r (mapFrame f s) code := by
  induction code generalizing s with
  | nil =>
    have hc : cleanReturn (mapFrame f s) r = cleanReturn s r := by
      unfold cleanReturn
      congr 1
      funext i
      cases h : s i <;> simp [mapFrame, h]
    simp only [runCodeWith, finish, hc]
    split <;> rfl
  | cons op code ih =>
    cases op with
    | scalar i =>
      simp only [runCodeWith, ← map_step f a.lit a.bin b.lit b.bin hom.lit hom.bin]
      cases step a.lit a.bin s i with
      | none => rfl
      | some t => exact ih t
    | checked d op l r' =>
      simp only [runCodeWith, ← argument_substitution]
      cases takeArgs s [l,r'] with
      | none => rfl
      | some pair =>
        obtain ⟨xs, rest⟩ := pair
        cases xs with
        | nil => rfl
        | cons x xs =>
          cases xs with
          | nil => rfl
          | cons y xs =>
            cases xs with
            | cons z zs => rfl
            | nil =>
              simp only [List.map_cons, List.map_nil, Bind.bind, Option.bind, Option.map]
              rw [← hom.checked]
              cases a.checked op x y with
              | none => rfl
              | some v =>
                simp only [Option.map, Option.bind]
                rw [← map_put]
                cases put rest d v with
                | none => rfl
                | some t =>
                  simp only [Option.map, Option.bind, ← ih]
                  cases runCodeWith a sym r t code <;> simp [hom.seq]
    | call d g args =>
      simp only [runCodeWith, ← argument_substitution]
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
          | some t =>
            simp only [Option.map, Option.bind, ← ih]
            cases runCodeWith a sym r t code <;> simp [hom.seq]

/-- Depth comes from the file's function count. A cycle or unresolved edge
    is refused by closedGraph before the public text witness runs. -/
def runWith (alg : Algebra α) (fs : List Function) :
    Nat → Nat → List α → Option α
  | 0, _, _ => none
  | depth + 1, idx, xs => do
    let fn ← fs[idx]?
    guard (xs.length == fn.arity && fn.arity ≤ fn.size)
    runCodeWith alg (runWith alg fs depth) fn.result (fresh fn.size xs) fn.code

abbrev run (lit : Word → α) (bin : Bin → α → α → α) := runWith (total lit bin)

theorem result_agreement_with (f : α → β) (a : Algebra α) (b : Algebra β) (hom : Hom f a b)
    (fs : List Function) (depth idx : Nat) (xs : List α) :
    (runWith a fs depth idx xs).map f = runWith b fs depth idx (xs.map f) := by
  induction depth generalizing idx xs with
  | zero => rfl
  | succ k ih =>
    simp only [runWith, List.length_map]
    cases h : fs[idx]? with
    | none => rfl
    | some fn =>
      dsimp only [Bind.bind, Option.bind]
      by_cases ha : (xs.length == fn.arity && decide (fn.arity ≤ fn.size)) = true
      · simp [guard, ha, ← frame_substitution f, map_code f a b hom _ _ ih]
      · simp [guard, ha]

/-- Independent concrete frames and symbolic frames agree, including refusal.
    Every call invokes the target on a fresh frame; only its result is written
    into the caller left over after left-to-right argument consumption. -/
theorem result_agreement (ρ : Nat → Word) (fs : List Function) (depth idx : Nat) (xs : List Expr) :
    (run Expr.lit Expr.bin fs depth idx xs).map (Expr.eval ρ) =
      run id Bin.eval fs depth idx (xs.map (Expr.eval ρ)) :=
  result_agreement_with _ _ _ ⟨fun _ => rfl, fun _ _ _ => rfl,
    fun _ _ _ => rfl, fun _ _ => rfl⟩ fs depth idx xs

def symbolicChecked : Algebra CheckedExpr :=
  ⟨.lit, .bin, fun op x y => some (.checked op x y), CheckedExpr.sequence⟩

/-- On structurally admitted finite pure code, a failed checked operation
    propagates through the strict result sequence, even if its slot is dropped.
    Outer none is structural refusal; some none denotes integer overflow. -/
def concreteChecked : Algebra (Option Word) :=
  ⟨some, fun op => liftBinary (fun x y => some (op.eval x y)),
    fun op x y => some (liftBinary op.eval x y), fun x y => x.bind fun _ => y⟩

theorem checked_result_agreement (ρ : Nat → Option Word) (fs : List Function)
    (depth idx : Nat) (xs : List CheckedExpr) :
    (runWith symbolicChecked fs depth idx xs).map (CheckedExpr.eval ρ) =
      runWith concreteChecked fs depth idx (xs.map (CheckedExpr.eval ρ)) :=
  result_agreement_with _ _ _ ⟨fun _ => rfl, fun _ _ _ => rfl, fun _ _ _ => rfl,
    CheckedExpr.eval_sequence ρ⟩ fs depth idx xs

/-- A distinct concrete execution: on overflow stop before writing the
    destination or executing the continuation. Outer none is refusal. -/
private def resumeChecked (s : Slots n Word) (d : Fin n) (v : Option Word)
    (k : Slots n Word → Option (Option Word)) : Option (Option Word) :=
  match v with
  | none => some none
  | some w => do k (← put s d w)

def strictCode (invoke : Nat → List Word → Option (Option Word))
    (r : Fin n) (s : Slots n Word) : List (Stmt n) → Option (Option Word)
  | [] => (finish r s).map some
  | .scalar i :: code => do strictCode invoke r (← step id Bin.eval s i) code
  | .checked d op a b :: code => do
    let (xs, rest) ← takeArgs s [a,b]
    let [x,y] := xs | none
    resumeChecked rest d (op.eval x y) (fun t => strictCode invoke r t code)
  | .call d g args :: code => do
    let (xs, rest) ← takeArgs s args
    let v ← invoke g xs
    resumeChecked rest d v (fun t => strictCode invoke r t code)

def runStrict (fs : List Function) : Nat → Nat → List Word → Option (Option Word)
  | 0, _, _ => none
  | depth + 1, idx, xs => do
    let fn ← fs[idx]?
    guard (xs.length == fn.arity && fn.arity ≤ fn.size)
    strictCode (runStrict fs depth) fn.result (fresh fn.size xs) fn.code

private theorem strict_resume (s : Slots n Word) (d : Fin n) (v out : Option Word)
    (k : Slots n (Option Word) → Option (Option Word))
    (strict : Slots n Word → Option (Option Word))
    (ih : ∀ t w, k (mapFrame some t) = some w → strict t = some w)
    (ok : (do
      let t ← put (mapFrame some s) d v
      let w ← k t
      return v.bind fun _ => w) = some out) :
    resumeChecked s d v strict = some out := by
  cases v with
  | none =>
    cases ht : put (mapFrame some s) d none with
    | none => simp [ht] at ok
    | some t =>
      cases hw : k t with
      | none => simp [ht, hw] at ok
      | some w => simpa [resumeChecked, ht, hw] using ok
  | some v =>
    rw [← map_put some s d v] at ok
    cases ht : put s d v with
    | none => simp [ht] at ok
    | some t =>
      have h : k (mapFrame some t) = some out := by simpa [ht] using ok
      simpa [resumeChecked, ht] using ih t out h

private theorem strict_code_agreement
    (con : Nat → List (Option Word) → Option (Option Word))
    (strict : Nat → List Word → Option (Option Word))
    (callee : ∀ g xs w, con g (xs.map some) = some w → strict g xs = some w)
    (r : Fin n) (s : Slots n Word) (code : List (Stmt n)) (out : Option Word)
    (ok : runCodeWith concreteChecked con r (mapFrame some s) code = some out) :
    strictCode strict r s code = some out := by
  induction code generalizing s out with
  | nil =>
    have hc : cleanReturn (mapFrame some s) r = cleanReturn s r := by
      unfold cleanReturn
      congr 1
      funext i
      cases h : s i <;> simp [mapFrame, h]
    simp only [runCodeWith, strictCode, finish, hc, mapFrame] at ok ⊢
    split <;> simp_all
  | cons inst code ih =>
    cases inst with
    | scalar i =>
      have hm := map_step (some : Word → Option Word) id Bin.eval
        concreteChecked.lit concreteChecked.bin (fun _ => rfl) (fun _ _ _ => rfl) s i
      simp only [runCodeWith, ← hm] at ok
      cases ht : step id Bin.eval s i with
      | none => simp [ht] at ok
      | some t => exact (by simpa [strictCode, ht] using ih t out (by simpa [ht] using ok))
    | checked d op a b =>
      simp only [runCodeWith, ← argument_substitution] at ok
      cases ha : takeArgs s [a,b] with
      | none => simp [ha] at ok
      | some pair =>
        obtain ⟨xs, rest⟩ := pair
        cases xs with
        | nil => simp [ha] at ok
        | cons x xs =>
          cases xs with
          | nil => simp [ha] at ok
          | cons y xs =>
            cases xs with
            | cons z zs => simp [ha] at ok
            | nil =>
              have result := strict_resume rest d (op.eval x y) out
                (fun t => runCodeWith concreteChecked con r t code)
                (fun t => strictCode strict r t code) ih (by simpa [ha, concreteChecked, liftBinary] using ok)
              simpa [strictCode, ha] using result
    | call d g args =>
      simp only [runCodeWith, ← argument_substitution] at ok
      cases ha : takeArgs s args with
      | none => simp [ha] at ok
      | some pair =>
        obtain ⟨xs, rest⟩ := pair
        simp only [ha, Option.map, Bind.bind, Option.bind] at ok
        cases hv : con g (xs.map some) with
        | none => simp [hv] at ok
        | some v =>
          have result := strict_resume rest d v out
            (fun t => runCodeWith concreteChecked con r t code)
            (fun t => strictCode strict r t code) ih (by simpa [hv, concreteChecked] using ok)
          simpa [strictCode, ha, callee g xs v hv] using result

/-- A structurally successful certificate cannot mask a real trap. The
    strict evaluator agrees and never executes rows after that trap. -/
theorem strict_result_agreement (fs : List Function) (depth idx : Nat)
    (xs : List Word) (out : Option Word)
    (ok : runWith concreteChecked fs depth idx (xs.map some) = some out) :
    runStrict fs depth idx xs = some out := by
  induction depth generalizing idx xs out with
  | zero => simp [runWith] at ok
  | succ k ih =>
    cases hf : fs[idx]? with
    | none => simp [runWith, hf] at ok
    | some fn =>
      by_cases ha : xs.length = fn.arity ∧ fn.arity ≤ fn.size
      · simp [runWith, hf, ha, guard, ← frame_substitution] at ok
        simpa [runStrict, hf, ha, guard] using
          strict_code_agreement _ _ ih fn.result (fresh fn.size xs) fn.code out ok
      · simp [runWith, hf, ha, guard, failure] at ok

#print axioms strict_result_agreement

/-- All call targets must resolve along every path within |functions| frames.
    The bound follows from having distinct vertices on an acyclic path and
    does not depend on source ordering. Empty-argument entry wrappers are allowed. -/
def reachable (fs : List Function) : Nat → Nat → Bool
  | 0, _ => false
  | depth + 1, idx =>
    match fs[idx]? with
    | none => false
    | some fn => fn.code.all fun
      | .scalar _ | .checked .. => true
      | .call _ target _ => reachable fs depth target

def closedGraph (fs : List Function) : Bool :=
  (List.range fs.length).all (reachable fs fs.length)

#print axioms CheckedOp.overflow
#print axioms CheckedOp.normal
#print axioms checked_result_agreement
end Lkj.Calls
