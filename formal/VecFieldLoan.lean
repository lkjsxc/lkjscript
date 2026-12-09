import SpatialPaths

namespace VecFieldLoan

/-- The borrow constructor represents exactly a mutable `deref field 0` borrow. -/
inductive Row where
  | fieldBorrow (holder parent : Nat)
  | intrinsic (name : String) (dst : Nat) (args : List Nat)
  | boundary
  | transfer
  | stop
  | ordinary
  deriving DecidableEq

def Row.fallsThrough : Row → Prop
  | .transfer | .stop => False
  | _ => True

def Row.canJump : Row → Prop
  | .boundary | .transfer => True
  | _ => False

/-- An overapproximation of the structured IR edges. Every nonfallthrough
    transfer targets the successor of a control boundary. -/
inductive Edge (rows : List Row) : Nat → Nat → Prop where
  | next {pc row} : rows[pc]? = some row → row.fallsThrough → Edge rows pc (pc + 1)
  | jump {pc row anchor} : rows[pc]? = some row → row.canJump →
      rows[anchor]? = some .boundary → Edge rows pc (anchor + 1)

def consumer (row : Row) (holder : Nat) : Bool :=
  match row with
  | .intrinsic "vec_push" _ [receiver, _] => receiver == holder
  | _ => false

/-- Applied only at a projected use of the special linear vector reference.
    This decision also runs when flow will never reach the borrow. -/
def admits (rows : List Row) (pc holder parent : Nat) : Bool :=
  decide (rows[pc]? = some (.fieldBorrow holder parent)) &&
    (rows[pc + 1]?).any (fun row => consumer row holder)

theorem unique_incoming {rows : List Row} {pc holder parent pred : Nat}
    (borrow : rows[pc]? = some (.fieldBorrow holder parent))
    (edge : Edge rows pred (pc + 1)) : pred = pc := by
  cases edge with
  | next => rfl
  | jump _ _ boundary => simp [borrow] at boundary

theorem unique_outgoing {rows : List Row} {pc holder parent succ : Nat}
    (borrow : rows[pc]? = some (.fieldBorrow holder parent))
    (edge : Edge rows pc succ) : succ = pc + 1 := by
  cases edge with
  | next => rfl
  | jump source jumps =>
    obtain rfl : _ = _ := Option.some.inj (source.symm.trans borrow)
    exact False.elim jumps

theorem exact_receiver {rows : List Row} {pc holder parent : Nat}
    (admitted : admits rows pc holder parent = true) : ∃ dst value,
    rows[pc + 1]? = some (.intrinsic "vec_push" dst [holder, value]) := by
  unfold admits at admitted
  rcases Bool.and_eq_true_iff.mp admitted with ⟨_, admitted⟩
  cases lookup : rows[pc + 1]? with
  | none => simp [lookup] at admitted
  | some row =>
    cases row <;> simp [lookup, consumer] at admitted
    case intrinsic name dst args =>
      split at admitted <;> simp_all

structure Origin where
  owner : Nat
  fields : SpatialPaths.Fields

def Origin.overlaps (a b : Origin) : Bool :=
  a.owner == b.owner && !SpatialPaths.separated a.fields b.fields

def clear (origin : Origin) (live : List Origin) : Bool :=
  !live.any (origin.overlaps ·)

/-- Phases of one resolved owner in the caller and callee. A field loan
    temporarily suspends use of the parent descriptor. -/
inductive Owner (α : Type) where
  | available (payload : List α)
  | wholeLoan (payload : List α)
  | fieldLoan (payload : List α)
  | shell
  | discharged
  deriving DecidableEq

def borrowOwner (owner : Nat) (live : List Origin) : Owner α → Option (Owner α)
  | .available xs => if clear ⟨owner, []⟩ live then some (.wholeLoan xs) else none
  | _ => none

def borrowField (owner : Nat) (others : List Origin) (rows : List Row)
    (pc holder parent : Nat) : Owner α → Option (Owner α)
  | .wholeLoan xs =>
      if admits rows pc holder parent && clear ⟨owner, [0]⟩ others
      then some (.fieldLoan xs) else none
  | _ => none

inductive Outcome (α : Type) where
  | resumed (state : Owner α)
  | trapped (existingPayload : List α)
  deriving DecidableEq

/-- Reallocation failure traps before publication. The failure observation
    records the existing payload, with no continuation or owner value returned. -/
def push (growthOk : Bool) (value : α) : Owner α → Option (Outcome α)
  | .fieldLoan xs => some (if growthOk then .resumed (.wholeLoan (xs ++ [value]))
                         else .trapped xs)
  | _ => none

def endCall : Owner α → Option (Owner α)
  | .wholeLoan xs => some (.available xs)
  | _ => none

def movePayload : Owner α → Option (List α × Owner α)
  | .available xs => some (xs, .shell)
  | _ => none

def dropShell : Owner α → Option (Owner α)
  | .shell => some .discharged
  | _ => none

def normalReturn : Owner α → Bool
  | .discharged => true
  | _ => false

theorem owner_loan_blocks_discharge (xs : List α) :
    movePayload (.wholeLoan xs) = none ∧ movePayload (.fieldLoan xs) = none ∧
    dropShell (.wholeLoan xs) = none ∧ dropShell (.fieldLoan xs) = none := by
  simp [movePayload, dropShell]

theorem push_and_discharge (xs : List α) (value : α) :
    push true value (.fieldLoan xs) = some (.resumed (.wholeLoan (xs ++ [value]))) ∧
    endCall (.wholeLoan (xs ++ [value])) = some (.available (xs ++ [value])) ∧
    movePayload (.available (xs ++ [value])) = some (xs ++ [value], .shell) ∧
    dropShell (.shell : Owner α) = some .discharged ∧
    normalReturn (.discharged : Owner α) = true := by
  repeat' constructor

theorem failed_growth (xs : List α) (value : α) :
    push false value (.fieldLoan xs) = some (.trapped xs) ∧
    endCall (.fieldLoan xs) = none ∧ normalReturn (.fieldLoan xs) = false := by
  repeat' constructor

end VecFieldLoan
