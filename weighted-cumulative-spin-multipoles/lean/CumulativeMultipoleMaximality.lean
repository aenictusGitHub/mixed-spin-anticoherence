import Mathlib.Algebra.BigOperators.Group.Finset.Sigma
import Mathlib.Algebra.BigOperators.Intervals
import Mathlib.Algebra.BigOperators.Ring.Finset
import Mathlib.Algebra.Order.BigOperators.Ring.Finset
import Mathlib.Algebra.Polynomial.Coeff
import Mathlib.Algebra.Polynomial.Derivative
import Mathlib.Analysis.Complex.Order
import Mathlib.Data.Complex.BigOperators
import Mathlib.Data.Nat.Choose.Basic
import Mathlib.Data.Nat.Choose.Cast
import Mathlib.Data.Nat.Factorial.Basic
import Mathlib.Data.Real.Basic
import Mathlib.Data.Real.Sqrt
import Mathlib.FieldTheory.IsAlgClosed.Basic
import Mathlib.LinearAlgebra.Matrix.Hermitian
import Mathlib.LinearAlgebra.Matrix.Kronecker
import Mathlib.LinearAlgebra.Matrix.PosDef
import Mathlib.LinearAlgebra.Matrix.Spectrum
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.IntervalCases
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.LinearCombination
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.Ring

/-!
# Coherent-state bounds for cumulative spin multipoles

Certificate accompanying Theorems 1 and 2 of `../proof.pdf`.
The all-order bound on the explicit terminating Racah sum and the
identification of the physical SU(2) projectors and eigenvalues enter
through hypotheses. The low-cutoff and finite-grid checks give
unconditional instances of the scalar Racah estimate.
-/

/-! ## Rational Racah coefficients and the cutoff identity -/

section

open scoped BigOperators

namespace CumulativeMultipoles.Racah

/-- A finite difference on a prefix sum telescopes. -/
theorem sum_range_first_difference (b : ℕ → ℚ) (m : ℕ) :
    (∑ l ∈ Finset.range m, (b l - b (l + 1))) = b 0 - b m := by
  induction m with
  | zero => simp
  | succ m ih =>
      rw [Finset.sum_range_succ, ih]
      ring

/-- The adjacent recurrence for the coefficient array suffices for summation in rank. -/
theorem alternating_rank_sum (A : ℕ → ℕ → ℚ)
    (step : ∀ k l : ℕ, ((l : ℚ) + k + 1) * A k l =
      ((l : ℚ) + 1 - k) * A k (l + 1))
    (initial : ∀ k : ℕ, (k : ℚ) * A k 0 = 0)
    (k m : ℕ) :
    (∑ l ∈ Finset.range m, (-1 : ℚ) ^ l * (2 * (l : ℚ) + 1) * A k l) =
      -((-1 : ℚ) ^ m * ((m : ℚ) - k) * A k m) := by
  let b (l : ℕ) := (-1 : ℚ) ^ l * ((l : ℚ) - k) * A k l
  have hterm (l : ℕ) :
      (-1 : ℚ) ^ l * (2 * (l : ℚ) + 1) * A k l = b l - b (l + 1) := by
    dsimp [b]
    rw [pow_succ]
    push_cast
    linear_combination (-1 : ℚ) ^ l * step k l
  have hzero : b 0 = 0 := by
    dsimp [b]
    simp [neg_mul, initial k]
  simp_rw [hterm]
  rw [sum_range_first_difference, hzero, zero_sub]

/-- The binomial coefficient array in the flat finite sum. -/
def binomialArray (k l : ℕ) : ℚ :=
  (l.choose k : ℚ) * ((l + k).choose k : ℚ)

/-- Two adjacent factorial ratios give the binomial array recurrence. -/
theorem binomialArray_step (k l : ℕ) :
    ((l : ℚ) + k + 1) * binomialArray k l =
      ((l : ℚ) + 1 - k) * binomialArray k (l + 1) := by
  by_cases hk : k ≤ l + 1
  · have h₁ := congrArg (fun n : ℕ => (n : ℚ)) (Nat.choose_mul_succ_eq l k)
    push_cast [Nat.cast_sub hk] at h₁
    have hindex : l + k + 1 - k = l + 1 := by omega
    have hadd : l + k + 1 = l + 1 + k := by omega
    have h₂ := congrArg (fun n : ℕ => (n : ℚ)) (Nat.choose_mul_succ_eq (l + k) k)
    change (((l + k).choose k * (l + k + 1) : ℕ) : ℚ) =
      ((((l + k + 1).choose k) * (l + k + 1 - k) : ℕ) : ℚ) at h₂
    rw [hindex, hadd] at h₂
    push_cast at h₂
    calc
      _ = (l.choose k : ℚ) * (((l + k).choose k : ℚ) * ((l : ℚ) + 1 + k)) := by
        unfold binomialArray
        ring
      _ = (l.choose k : ℚ) * (((l + 1 + k).choose k : ℚ) * ((l : ℚ) + 1)) := by rw [h₂]
      _ = ((l.choose k : ℚ) * ((l : ℚ) + 1)) * ((l + 1 + k).choose k : ℚ) := by ring
      _ = _ := by
        rw [h₁]
        unfold binomialArray
        ring
  · have hkl : l < k := by omega
    have hk' : l + 1 < k := by omega
    simp [binomialArray, Nat.choose_eq_zero_of_lt hkl, Nat.choose_eq_zero_of_lt hk']

theorem binomialArray_initial (k : ℕ) : (k : ℚ) * binomialArray k 0 = 0 := by
  cases k <;> simp [binomialArray]

/-- The alternating rank prefix plus its last-rank correction equals the flat
finite sum. The two input identities for A are purely binomial, while the
expansion supplies the angular-momentum recoupling coefficients. -/
theorem racah_cutoff_from_expansion (N m : ℕ) (s : Finset ℕ)
    (A : ℕ → ℕ → ℚ) (w c : ℕ → ℚ)
    (step : ∀ k l : ℕ, ((l : ℚ) + k + 1) * A k l =
      ((l : ℚ) + 1 - k) * A k (l + 1))
    (initial : ∀ k : ℕ, (k : ℚ) * A k 0 = 0)
    (expanded : ∀ l ≤ m, c l = (-1 : ℚ) ^ l *
      ∑ k ∈ s, A k l * (w k / ((N : ℚ) + k + 1))) :
    (∑ l ∈ Finset.range m, (2 * (l : ℚ) + 1) * c l) +
      ((N : ℚ) + m + 1) * c m =
      (-1 : ℚ) ^ m * ∑ k ∈ s, A k m * w k := by
  have hprefix :
      (∑ l ∈ Finset.range m, (2 * (l : ℚ) + 1) * c l) =
      ∑ k ∈ s, (-((-1 : ℚ) ^ m * ((m : ℚ) - k) * A k m)) *
        (w k / ((N : ℚ) + k + 1)) := by
    calc
      _ = ∑ l ∈ Finset.range m, ∑ k ∈ s,
          ((-1 : ℚ) ^ l * (2 * (l : ℚ) + 1) * A k l) *
            (w k / ((N : ℚ) + k + 1)) := by
        apply Finset.sum_congr rfl
        intro l hl
        rw [expanded l (Nat.le_of_lt (Finset.mem_range.mp hl))]
        simp only [Finset.mul_sum]
        apply Finset.sum_congr rfl
        intro k _
        ring
      _ = ∑ k ∈ s, ∑ l ∈ Finset.range m,
          ((-1 : ℚ) ^ l * (2 * (l : ℚ) + 1) * A k l) *
            (w k / ((N : ℚ) + k + 1)) := Finset.sum_comm
      _ = _ := by
        apply Finset.sum_congr rfl
        intro k _
        rw [← Finset.sum_mul, alternating_rank_sum A step initial]
  rw [hprefix, expanded m le_rfl]
  simp only [Finset.mul_sum, ← Finset.sum_add_distrib]
  apply Finset.sum_congr rfl
  intro k _
  have hden : ((N : ℚ) + k + 1) ≠ 0 := by positivity
  field_simp [hden]
  ring

/-- The ordinary Racah coefficients are the only angular-momentum input. -/
theorem binomial_racah_cutoff (N m J : ℕ) (c : ℕ → ℚ)
    (expanded : ∀ l ≤ m, c l = (-1 : ℚ) ^ l * ∑ k ∈ Finset.range (N + 1),
      binomialArray k l * (((-1 : ℚ) ^ k * binomialArray k J /
        binomialArray k N) / ((N : ℚ) + k + 1))) :
    (∑ l ∈ Finset.range m, (2 * (l : ℚ) + 1) * c l) +
      ((N : ℚ) + m + 1) * c m =
      (-1 : ℚ) ^ m * ∑ k ∈ Finset.range (N + 1),
        binomialArray k m * ((-1 : ℚ) ^ k * binomialArray k J / binomialArray k N) :=
  racah_cutoff_from_expansion N m _ binomialArray _ c
    binomialArray_step binomialArray_initial expanded

/-- Turn the cutoff identity into the normalized-tail increment. -/
theorem normalized_tail_increment_of_cutoff (N m : ℕ) (hm : m < N)
    (c : ℕ → ℚ) (β : ℕ → ℚ) (hβ : β m ≠ 0) (F : ℚ)
    (βstep : β (m + 1) = β m * ((N : ℚ) - m) / ((N : ℚ) + m + 1))
    (cutoff : (∑ l ∈ Finset.range m, (2 * (l : ℚ) + 1) * c l) +
      ((N : ℚ) + m + 1) * c m = (-1 : ℚ) ^ m * F) :
    (1 - ∑ l ∈ Finset.range (m + 1), (2 * (l : ℚ) + 1) * c l) / β (m + 1) -
      (1 - ∑ l ∈ Finset.range m, (2 * (l : ℚ) + 1) * c l) / β m =
      (2 * (m : ℚ) + 1) / (((N : ℚ) - m) * β m) *
        (1 - (-1 : ℚ) ^ m * F) := by
  have hsub : ((N : ℚ) - m) ≠ 0 := sub_ne_zero.mpr (by exact_mod_cast hm.ne')
  have hadd : ((N : ℚ) + m + 1) ≠ 0 := by positivity
  rw [Finset.sum_range_succ, βstep, ← cutoff]
  field_simp [hβ, hsub, hadd]
  ring

/-- Normalization for the highest total-spin sector. -/
def coherentTail (N m : ℕ) : ℚ :=
  (N.factorial : ℚ) ^ 2 /
    (((N - m).factorial : ℚ) * ((N + m).factorial : ℚ))

theorem coherentTail_pos (N m : ℕ) : 0 < coherentTail N m := by
  have hpos (n : ℕ) : 0 < (n.factorial : ℚ) := by
    exact_mod_cast Nat.factorial_pos n
  exact div_pos (pow_pos (hpos N) _) (mul_pos (hpos _) (hpos _))

theorem coherentTail_step (N m : ℕ) (hm : m < N) :
    coherentTail N (m + 1) =
      coherentTail N m * ((N : ℚ) - m) / ((N : ℚ) + m + 1) := by
  have hindex : N - (m + 1) + 1 = N - m := by omega
  have hleft : (N - m).factorial = (N - m) * (N - (m + 1)).factorial := by
    calc
      _ = (N - (m + 1) + 1).factorial := congrArg Nat.factorial hindex.symm
      _ = _ := by rw [Nat.factorial_succ, hindex]
  have hright : (N + (m + 1)).factorial = (N + m + 1) * (N + m).factorial := by
    rw [← Nat.add_assoc, Nat.factorial_succ]
  have hpos (n : ℕ) : (n.factorial : ℚ) ≠ 0 := by
    exact_mod_cast (ne_of_gt (Nat.factorial_pos n))
  have hs : ((N : ℚ) - m) ≠ 0 := sub_ne_zero.mpr (by exact_mod_cast hm.ne')
  have ha : ((N : ℚ) + m + 1) ≠ 0 := by positivity
  unfold coherentTail
  rw [hleft, hright]
  push_cast [Nat.cast_sub hm.le]
  field_simp [hpos, hs, ha]

/-- The flat, zero-padded terminating sum. -/
def flatRacah (N m J : ℕ) : ℚ :=
  ∑ k ∈ Finset.range (N + 1),
    binomialArray k m * ((-1 : ℚ) ^ k * binomialArray k J / binomialArray k N)

/-- The normalized-tail increment specialized to the binomial array and
factorial normalization. The ordinary equal-spin Racah expansion is explicit. -/
theorem binomial_tail_increment (N m J : ℕ) (hm : m < N) (c : ℕ → ℚ)
    (expanded : ∀ l ≤ m, c l = (-1 : ℚ) ^ l * ∑ k ∈ Finset.range (N + 1),
      binomialArray k l * (((-1 : ℚ) ^ k * binomialArray k J /
        binomialArray k N) / ((N : ℚ) + k + 1))) :
    (1 - ∑ l ∈ Finset.range (m + 1), (2 * (l : ℚ) + 1) * c l) / coherentTail N (m + 1) -
      (1 - ∑ l ∈ Finset.range m, (2 * (l : ℚ) + 1) * c l) / coherentTail N m =
      (2 * (m : ℚ) + 1) / (((N : ℚ) - m) * coherentTail N m) *
        (1 - (-1 : ℚ) ^ m * flatRacah N m J) :=
  normalized_tail_increment_of_cutoff N m hm c (coherentTail N)
    (ne_of_gt (coherentTail_pos N m)) (flatRacah N m J)
    (coherentTail_step N m hm) (binomial_racah_cutoff N m J c expanded)

#print axioms binomial_racah_cutoff
#print axioms binomial_tail_increment

end CumulativeMultipoles.Racah

end

/-! ## The original unweighted spectral gap and ensemble variance -/

section

/-!
The exact arithmetic from the normalized Racah-tail increment to a spectral gap.
The increment identity, the all-order finite-sum bound, and the evaluation of
its first term are explicit hypotheses of the spectral theorem below.
-/

namespace CumulativeMultipoles

open scoped BigOperators

noncomputable section

/-- The spin-coherent Racah tail at cutoff \(m\). -/
def coherentTail (N m : ℕ) : ℝ :=
  (N.factorial : ℝ) ^ 2 / (((N - m).factorial : ℝ) * ((N + m).factorial : ℝ))

theorem coherentTail_pos (N m : ℕ) : 0 < coherentTail N m := by
  unfold coherentTail
  have hN : (0 : ℝ) < (N.factorial : ℝ) := by
    exact_mod_cast Nat.factorial_pos N
  have hL : (0 : ℝ) < ((N - m).factorial : ℝ) := by
    exact_mod_cast Nat.factorial_pos (N - m)
  have hR : (0 : ℝ) < ((N + m).factorial : ℝ) := by
    exact_mod_cast Nat.factorial_pos (N + m)
  exact div_pos (pow_pos hN _) (mul_pos hL hR)

private theorem coherentTail_one {N : ℕ} (hN : 1 ≤ N) :
    coherentTail N 1 = (N : ℝ) / ((N : ℝ) + 1) := by
  obtain ⟨n, rfl⟩ := Nat.exists_eq_succ_of_ne_zero (by omega : N ≠ 0)
  rw [coherentTail]
  simp only [Nat.succ_sub_one, Nat.factorial_succ, Nat.cast_mul, Nat.cast_succ, pow_two]
  have hn : (0 : ℝ) < (n.factorial : ℝ) := by
    exact_mod_cast Nat.factorial_pos n
  have hn1 : (0 : ℝ) < (n : ℝ) + 1 := by positivity
  have hn2 : (0 : ℝ) < (n : ℝ) + 1 + 1 := by positivity
  field_simp [ne_of_gt hn, ne_of_gt hn1, ne_of_gt hn2]

/-- First-step coefficient in the uniform spectral gap. -/
def gapCoefficient (N J : ℕ) : ℝ :=
  6 * ((N : ℝ) * ((N : ℝ) + 1) - (J : ℝ) * ((J : ℝ) + 1)) /
    ((N : ℝ) ^ 2 * ((N : ℝ) - 1))

theorem gapCoefficient_pos {N J : ℕ} (hN : 2 ≤ N) (hJ : J < N) :
    0 < gapCoefficient N J := by
  have hN' : (2 : ℝ) ≤ (N : ℝ) := by exact_mod_cast hN
  have hd : (J : ℝ) < (N : ℝ) := by exact_mod_cast hJ
  have hsum : 0 < (N : ℝ) + (J : ℝ) + 1 := by positivity
  have hdif :
      0 < (N : ℝ) * ((N : ℝ) + 1) - (J : ℝ) * ((J : ℝ) + 1) := by
    nlinarith only [mul_pos (sub_pos.mpr hd) hsum]
  unfold gapCoefficient
  exact div_pos (mul_pos (by norm_num) hdif) (mul_pos (by positivity) (by linarith))

/-- The proof's adjacent normalized-tail identity, restricted to the symmetric square. -/
def TailIncrement (N : ℕ) (Z F : ℕ → ℝ) : Prop :=
  ∀ m : ℕ, 1 ≤ m → m < N →
    Z (m + 1) - Z m =
      (2 * (m : ℝ) + 1) / (((N : ℝ) - (m : ℝ)) * coherentTail N m) *
        (1 - (-1 : ℝ) ^ m * F m)

private theorem nonnegative_increment {N : ℕ} {Z F : ℕ → ℝ}
    (hstep : TailIncrement N Z F)
    (hbound : ∀ k, 1 ≤ k → k < N → |F k| ≤ 1) {m : ℕ}
    (hm : 1 ≤ m) (hmN : m < N) :
    Z m ≤ Z (m + 1) := by
  have hnm : (m : ℝ) < (N : ℝ) := by exact_mod_cast hmN
  have hf : (-1 : ℝ) ^ m * F m ≤ 1 := by
    calc
      (-1 : ℝ) ^ m * F m ≤ |(-1 : ℝ) ^ m * F m| := le_abs_self _
      _ = |F m| := by simp [abs_mul, abs_pow]
      _ ≤ 1 := hbound m hm hmN
  apply sub_nonneg.mp
  rw [hstep m hm hmN]
  exact mul_nonneg
    (div_nonneg (by positivity)
      (mul_nonneg (sub_nonneg.mpr hnm.le) (coherentTail_pos N m).le))
    (sub_nonneg.mpr hf)

private theorem exact_first_increment {N J : ℕ} {Z F : ℕ → ℝ}
    (hN : 2 ≤ N) (hstep : TailIncrement N Z F)
    (hfirst :
      F 1 = 1 - 2 * (J : ℝ) * ((J : ℝ) + 1) / ((N : ℝ) * ((N : ℝ) + 1))) :
    Z 2 - Z 1 = gapCoefficient N J := by
  have ha : (2 : ℝ) ≤ (N : ℝ) := by exact_mod_cast hN
  have ha0 : (N : ℝ) ≠ 0 := by linarith
  have ha1 : (N : ℝ) + 1 ≠ 0 := by linarith
  have ham : (N : ℝ) - 1 ≠ 0 := by linarith
  rw [show (2 : ℕ) = 1 + 1 by rfl, hstep 1 (by decide) (by omega), hfirst,
    coherentTail_one (by omega), gapCoefficient]
  norm_num only [Nat.cast_one, pow_one]
  field_simp [ha0, ha1, ham]
  ring

/-- The normalized tail is at least one plus the explicit first-step gap. -/
theorem normalizedTail_lower_bound {N J m : ℕ} {Z F : ℕ → ℝ}
    (hm : 2 ≤ m) (hmN : m ≤ N)
    (hbase : Z 1 = 1)
    (hstep : TailIncrement N Z F)
    (hbound : ∀ k, 1 ≤ k → k < N → |F k| ≤ 1)
    (hfirst :
      F 1 = 1 - 2 * (J : ℝ) * ((J : ℝ) + 1) / ((N : ℝ) * ((N : ℝ) + 1))) :
    1 + gapCoefficient N J ≤ Z m := by
  have hN : 2 ≤ N := hm.trans hmN
  have h2 : 1 + gapCoefficient N J = Z 2 := by
    linarith [exact_first_increment hN hstep hfirst]
  rw [h2]
  obtain ⟨k, rfl⟩ := Nat.exists_eq_add_of_le hm
  induction k with
  | zero => exact le_rfl
  | succ k ih =>
      apply le_trans (ih (by omega) (by omega))
      exact nonnegative_increment hstep hbound (by omega) (by omega)

/--
Strict two-copy gap for every proper order. The Schur bound and the Racah
increment are supplied as hypotheses, rather than global axioms.
-/
theorem spectral_gap {N J m : ℕ} {tail F : ℕ → ℝ}
    (hm : 2 ≤ m) (hmN : m ≤ N) (hJ : J < N)
    (hbase : tail 1 = coherentTail N 1)
    (hstep : TailIncrement N (fun k => tail k / coherentTail N k) F)
    (hbound : ∀ k, 1 ≤ k → k < N → |F k| ≤ 1)
    (hfirst :
      F 1 = 1 - 2 * (J : ℝ) * ((J : ℝ) + 1) / ((N : ℝ) * ((N : ℝ) + 1))) :
    0 < coherentTail N m * gapCoefficient N J ∧
      coherentTail N m * gapCoefficient N J ≤ tail m - coherentTail N m := by
  have hb : (fun k => tail k / coherentTail N k) 1 = 1 := by
    simp [hbase, ne_of_gt (coherentTail_pos N 1)]
  have hlow :
      1 + gapCoefficient N J ≤ tail m / coherentTail N m :=
    normalizedTail_lower_bound hm hmN hb hstep hbound hfirst
  have hp := coherentTail_pos N m
  refine ⟨mul_pos hp (gapCoefficient_pos (hm.trans hmN) hJ), ?_⟩
  have hprod := (le_div_iff₀ hp).mp hlow
  rw [add_mul, one_mul, mul_comm (gapCoefficient N J) (coherentTail N m)] at hprod
  linarith only [hprod]

def binomialFactor (a k : ℕ) : ℕ :=
  a.choose k * (a + k).choose k

/-- On the physical cutoff grid, truncation at \(m\) or \(\min(m,J)\)
    yields the same finite sum by vanishing of the binomial coefficient. -/
def finiteSum (N m J : ℕ) : ℝ :=
  ∑ k ∈ Finset.range (m + 1),
    (-1 : ℝ) ^ k * ((binomialFactor m k : ℝ) * (binomialFactor J k : ℝ)) /
      (binomialFactor N k : ℝ)

theorem finiteSum_first (N J : ℕ) :
    finiteSum N 1 J =
      1 - 2 * (J : ℝ) * ((J : ℝ) + 1) / ((N : ℝ) * ((N : ℝ) + 1)) := by
  norm_num [finiteSum, Finset.sum_range_succ, binomialFactor, Nat.cast_mul, Nat.cast_add]
  ring

/-- With the explicit binomial sum, only its uniform bound and the normalized
    Racah-tail identity still need to be supplied. -/
theorem spectral_gap_from_racah {N J m : ℕ} {tail : ℕ → ℝ}
    (hm : 2 ≤ m) (hmN : m ≤ N) (hJ : J < N)
    (hbase : tail 1 = coherentTail N 1)
    (hstep : TailIncrement N (fun k => tail k / coherentTail N k) (fun k => finiteSum N k J))
    (hbound : ∀ k, 1 ≤ k → k < N → |finiteSum N k J| ≤ 1) :
    0 < coherentTail N m * gapCoefficient N J ∧
      coherentTail N m * gapCoefficient N J ≤ tail m - coherentTail N m :=
  spectral_gap hm hmN hJ hbase hstep hbound (finiteSum_first N J)

/-- A convex combination of sector eigenvalues saturates the largest eigenvalue
    only if all positive weights are on maximizing sectors. -/
theorem weighted_spectrum_equality {ι : Type*} [Fintype ι]
    (weight value : ι → ℝ) (M : ℝ)
    (hw : ∀ i, 0 ≤ weight i) (hs : ∑ i, weight i = 1)
    (hv : ∀ i, value i ≤ M) :
    (∑ i, weight i * value i) ≤ M ∧
      ((∑ i, weight i * value i) = M → ∀ i, value i < M → weight i = 0) := by
  have hn : ∀ i, 0 ≤ weight i * (M - value i) :=
    fun i => mul_nonneg (hw i) (sub_nonneg.mpr (hv i))
  have hd : (∑ i, weight i * (M - value i)) = M - ∑ i, weight i * value i := by
    simp only [mul_sub, Finset.sum_sub_distrib, ← Finset.sum_mul, hs, one_mul]
  have hnn : 0 ≤ ∑ i, weight i * (M - value i) :=
    Finset.sum_nonneg fun i _ => hn i
  rw [hd] at hnn
  refine ⟨sub_nonneg.mp hnn, ?_⟩
  intro heq i hi
  have hsingle : weight i * (M - value i) ≤ ∑ k, weight k * (M - value k) :=
    Finset.single_le_sum (fun k _ => hn k) (Finset.mem_univ i)
  rw [hd, heq, sub_self] at hsingle
  by_contra hnz
  exact (not_lt_of_ge hsingle) (mul_pos (lt_of_le_of_ne (hw i) (Ne.symm hnz)) (sub_pos.mpr hi))

/-- The variance identity used in the mixed-state equality argument, for one
    real coordinate of a multipole vector. -/
theorem weighted_coordinate_variance {ι : Type*} [Fintype ι]
    (weight value : ι → ℝ) (hs : ∑ i, weight i = 1) :
    let mean := ∑ i, weight i * value i
    (∑ i, weight i * (value i - mean)^2) =
      (∑ i, weight i * (value i)^2) - mean^2 := by
  let mean := ∑ i, weight i * value i
  change (∑ i, weight i * (value i - mean)^2) =
    (∑ i, weight i * (value i)^2) - mean^2
  calc
    _ = ∑ i, (weight i * (value i)^2 - (2 * mean) * (weight i * value i)
        + weight i * mean^2) := by
          apply Finset.sum_congr rfl
          intro i _
          ring
    _ = _ := by
          simp only [Finset.sum_add_distrib, Finset.sum_sub_distrib, ← Finset.mul_sum,
            ← Finset.sum_mul, hs, one_mul]
          change (∑ i, weight i * (value i)^2) - (2 * mean) * mean + mean^2 = _
          ring

/-- The finite-dimensional mixed-state step. Real and imaginary parts can be
    taken as separate coordinates. Saturation forces every positively weighted
    component to attain the same maximum and to have the mean coordinates. -/
theorem weighted_vector_equality {ι κ : Type*} [Fintype ι] [Fintype κ]
    (weight : ι → ℝ) (coordinate : ι → κ → ℝ) (M : ℝ)
    (hw : ∀ i, 0 ≤ weight i) (hs : ∑ i, weight i = 1)
    (hm : ∀ i, ∑ k, (coordinate i k)^2 ≤ M) :
    let mean := fun k => ∑ i, weight i * coordinate i k
    (∑ k, (mean k)^2) ≤ M ∧
      ((∑ k, (mean k)^2) = M →
        ∀ i, 0 < weight i →
          (∑ k, (coordinate i k)^2) = M ∧ ∀ k, coordinate i k = mean k) := by
  let mean := fun k => ∑ i, weight i * coordinate i k
  let value := fun i => ∑ k, (coordinate i k)^2
  let variance := fun (k : κ) => ∑ i, weight i * (coordinate i k - mean k)^2
  have hvar : ∀ k, 0 ≤ variance k := fun k =>
    Finset.sum_nonneg fun i _ => mul_nonneg (hw i) (sq_nonneg _)
  have heq : (∑ k, variance k) = (∑ i, weight i * value i) - ∑ k, (mean k)^2 := by
    calc
      _ = ∑ k, ((∑ i, weight i * (coordinate i k)^2) - (mean k)^2) := by
        apply Finset.sum_congr rfl
        intro k _
        exact weighted_coordinate_variance weight (fun i => coordinate i k) hs
      _ = _ := by
        rw [Finset.sum_sub_distrib]
        congr 1
        simp only [value, Finset.mul_sum]
        exact Finset.sum_comm
  have hvarsum : 0 ≤ ∑ k, variance k := Finset.sum_nonneg fun k _ => hvar k
  rw [heq] at hvarsum
  obtain ⟨hupper, hsole⟩ := weighted_spectrum_equality weight value M hw hs hm
  have hmean : (∑ k, (mean k)^2) ≤ ∑ i, weight i * value i := sub_nonneg.mp hvarsum
  refine ⟨hmean.trans hupper, ?_⟩
  intro heqM i hi
  have hvM : (∑ i, weight i * value i) = M :=
    le_antisymm hupper (heqM ▸ hmean)
  have hzero : (∑ k, variance k) = 0 := by rw [heq, hvM, heqM, sub_self]
  refine ⟨le_antisymm (hm i) ?_, ?_⟩
  · by_contra hn
    exact (ne_of_gt hi) (hsole hvM i (lt_of_not_ge hn))
  · intro k
    have hsingle : variance k ≤ ∑ l, variance l :=
      Finset.single_le_sum (fun l _ => hvar l) (Finset.mem_univ k)
    rw [hzero] at hsingle
    have hrow :
        weight i * (coordinate i k - mean k)^2 ≤ variance k :=
      Finset.single_le_sum
        (f := fun a => weight a * (coordinate a k - mean k)^2)
        (fun a _ => mul_nonneg (hw a) (sq_nonneg _)) (Finset.mem_univ i)
    by_contra hd
    exact (not_lt_of_ge (hrow.trans hsingle))
      (mul_pos hi (sq_pos_of_ne_zero (sub_ne_zero.mpr hd)))

end

end CumulativeMultipoles

#print axioms CumulativeMultipoles.spectral_gap_from_racah
#print axioms CumulativeMultipoles.weighted_spectrum_equality
#print axioms CumulativeMultipoles.weighted_coordinate_variance
#print axioms CumulativeMultipoles.weighted_vector_equality

end

/-! ## Strict gap in the spin N minus two sector -/

section

open scoped BigOperators

namespace CumulativeMultipoles.Racah

open Polynomial

/-- Rational Mellin coefficients of a shifted Legendre polynomial. -/
def mellinSum (m : ℕ) (s : ℚ) : ℚ :=
  ∑ k ∈ Finset.range (m + 1), (-1 : ℚ) ^ k * binomialArray k m / (s + k)

private theorem choose_power_times_poly (m n : ℕ) :
    (∑ k ∈ Finset.range (n + 1),
      C ((-1 : ℚ) ^ k * (n.choose k : ℚ)) * (1 + X) ^ (m + k)) =
      (-X) ^ n * ((1 : ℚ[X]) + X) ^ m := by
  calc
    _ = (∑ k ∈ Finset.range (n + 1),
        (-(1 + X) : ℚ[X]) ^ k * 1 ^ (n - k) * ↑(n.choose k)) *
          ((1 : ℚ[X]) + X) ^ m := by
      rw [Finset.sum_mul]
      apply Finset.sum_congr rfl
      intro k _
      have hcast : C ((n.choose k : ℕ) : ℚ) =
          ((n.choose k : ℕ) : ℚ[X]) := C_eq_natCast _
      rw [neg_pow (1 + X : ℚ[X])]
      simp only [one_pow, mul_one, map_mul, map_pow, C_neg, C_1, hcast, pow_add]
      ring
    _ = _ := by
      rw [← add_pow, show (-(1 + X) + 1 : ℚ[X]) = -X by ring]

private theorem signed_choose_zero (m : ℕ) :
    (∑ k ∈ Finset.range (m + 2),
      (-1 : ℚ) ^ k * (((m + 1).choose k : ℕ) : ℚ) * (((m + k).choose m : ℕ) : ℚ)) = 0 := by
  have h := congrArg (fun p : ℚ[X] => p.coeff m) (choose_power_times_poly m (m + 1))
  simp only [finset_sum_coeff, coeff_C_mul, coeff_one_add_X_pow] at h
  rw [neg_pow, ← C_1, ← C_neg, ← map_pow, mul_assoc, coeff_C_mul,
    coeff_X_pow_mul', if_neg (by omega)] at h
  simpa using h

/-- The diagonal Mellin value vanishes, by a binomial coefficient identity. -/
theorem mellinSum_at_degree (m : ℕ) :
    mellinSum (m + 1) ((m : ℚ) + 1) = 0 := by
  have hm : (m : ℚ) + 1 ≠ 0 := by positivity
  apply (mul_left_cancel₀ hm)
  rw [mul_zero, mellinSum, Finset.mul_sum]
  calc
    _ = ∑ k ∈ Finset.range (m + 2),
        (-1 : ℚ) ^ k * ((m + 1).choose k : ℚ) * ((m + k).choose m : ℚ) := by
      apply Finset.sum_congr rfl
      intro k _
      have h := congrArg (fun n : ℕ => (n : ℚ)) (Nat.succ_mul_choose_eq (m + k) m)
      push_cast at h
      rw [← Nat.choose_symm (n := m + k + 1) (k := m + 1) (by omega : m + 1 ≤ m + k + 1),
        show m + k + 1 - (m + 1) = k by omega,
        show m + k + 1 = m + 1 + k by omega] at h
      unfold binomialArray
      have hden : (m : ℚ) + 1 + k ≠ 0 := by positivity
      have he : ((m : ℚ) + 1) * ((m + 1 + k).choose k : ℚ) / ((m : ℚ) + 1 + k) =
          ((m + k).choose m : ℚ) := (div_eq_iff hden).2 (by linear_combination -h)
      calc
        _ = (-1 : ℚ) ^ k * ((m + 1).choose k : ℚ) *
            (((m : ℚ) + 1) * ((m + 1 + k).choose k : ℚ) / ((m : ℚ) + 1 + k)) := by ring
        _ = _ := by rw [he]
    _ = 0 := signed_choose_zero m

/-- The rational Mellin sum obeys the adjacent shifted-Legendre recurrence. -/
theorem mellinSum_step (m : ℕ) {s : ℚ} (hs : 0 < s) :
    (s + m + 1) * mellinSum (m + 1) s = - (s - m - 1) * mellinSum m s := by
  let R (k : ℕ) := (-1 : ℚ) ^ k * binomialArray k (m + 1) / (s + k)
  let T (k : ℕ) := (-1 : ℚ) ^ k * binomialArray k m / (s + k)
  let V (k : ℕ) := (-1 : ℚ) ^ k * binomialArray k (m + 1) / ((m : ℚ) + 1 + k)
  have hpad : mellinSum m s = ∑ k ∈ Finset.range (m + 2), T k := by
    change (∑ k ∈ Finset.range (m + 1), T k) = ∑ k ∈ Finset.range (m + 2), T k
    rw [Finset.sum_range_succ T (m + 1)]
    simp [T, binomialArray]
  have hterm (k : ℕ) :
      (s + m + 1) * R k + (s - m - 1) * T k = (2 * ((m : ℚ) + 1)) * V k := by
    have hc : binomialArray k m = ((m : ℚ) + 1 - k) * binomialArray k (m + 1) /
        ((m : ℚ) + k + 1) :=
      (eq_div_iff (by positivity)).2 (by
        rw [mul_comm (binomialArray k m)]
        exact binomialArray_step k m)
    dsimp [R, T, V]
    rw [hc]
    have h₁ : s + k ≠ 0 := by positivity
    have h₂ : (m : ℚ) + 1 + k ≠ 0 := by positivity
    have h₃ : (m : ℚ) + k + 1 ≠ 0 := by positivity
    field_simp [h₁, h₂, h₃]
    ring
  have hz : (s + m + 1) * mellinSum (m + 1) s + (s - m - 1) * mellinSum m s = 0 := by
    rw [hpad]
    change (s + m + 1) * (∑ k ∈ Finset.range (m + 2), R k) +
      (s - m - 1) * (∑ k ∈ Finset.range (m + 2), T k) = 0
    simp_rw [Finset.mul_sum]
    rw [← Finset.sum_add_distrib]
    simp_rw [hterm]
    rw [← Finset.mul_sum]
    change 2 * ((m : ℚ) + 1) * mellinSum (m + 1) ((m : ℚ) + 1) = 0
    rw [mellinSum_at_degree, mul_zero]
  linear_combination hz

/-- Product expression for the rational Mellin sum. -/
theorem mellinSum_product (m : ℕ) {s : ℚ} (hs : 0 < s) :
    s * mellinSum m s = (-1 : ℚ) ^ m *
      ∏ k ∈ Finset.range m, (s - k - 1) / (s + k + 1) := by
  induction m with
  | zero =>
    simp [mellinSum, binomialArray, hs.ne']
  | succ m ih =>
    rw [Finset.prod_range_succ, pow_succ]
    have hden : s + m + 1 ≠ 0 := by positivity
    have hstep : mellinSum (m + 1) s = (-(s - m - 1) * mellinSum m s) /
        (s + m + 1) := by
      apply (eq_div_iff hden).2
      rw [mul_comm, mellinSum_step m hs]
    rw [hstep]
    calc
      _ = -((s - m - 1) / (s + m + 1)) * (s * mellinSum m s) := by ring
      _ = _ := by rw [ih]; ring

/-- The unweighted signed sum is the endpoint Legendre value. -/
theorem signed_binomialArray_sum (m : ℕ) :
    (∑ k ∈ Finset.range (m + 1), (-1 : ℚ) ^ k * binomialArray k m) = (-1 : ℚ) ^ m := by
  have h := congrArg (fun p : ℚ[X] => p.coeff m) (choose_power_times_poly m m)
  simp only [finset_sum_coeff, coeff_C_mul, coeff_one_add_X_pow] at h
  rw [neg_pow, ← C_1, ← C_neg, ← map_pow, mul_assoc, coeff_C_mul, coeff_X_pow_mul', if_pos le_rfl,
    Nat.sub_self, C_1, coeff_one_add_X_pow, Nat.choose_zero_right, Nat.cast_one, mul_one] at h
  rw [← h]
  apply Finset.sum_congr rfl
  intro k hk
  unfold binomialArray
  rw [← Nat.choose_symm (n := m + k) (k := m) (by omega : m ≤ m + k),
    show m + k - m = k by omega]
  ring

/-- Two steps of the binomial array give the ratio for spin N-2. -/
theorem binomialArray_two_below (n k : ℕ) (hk : k ≤ n + 2) :
    binomialArray k n / binomialArray k (n + 2) =
      1 - 2 * (2 * (n : ℚ) + 3) *
        (((n : ℚ) + 2) / ((n : ℚ) + 2 + k) - ((n : ℚ) + 1) / ((n : ℚ) + 1 + k)) := by
  have h₁ : binomialArray k n = (((n : ℚ) + 1 - k) * binomialArray k (n + 1)) /
      ((n : ℚ) + k + 1) :=
    (eq_div_iff (by positivity)).2 (by
      rw [mul_comm (binomialArray k n)]
      exact binomialArray_step k n)
  have h₂ : binomialArray k (n + 1) = (((n : ℚ) + 2 - k) * binomialArray k (n + 2)) /
      ((n : ℚ) + k + 2) := by
    apply (eq_div_iff (by positivity)).2
    have hh := binomialArray_step k (n + 1)
    push_cast at hh
    linear_combination hh
  have hden : 0 < binomialArray k (n + 2) := by
    unfold binomialArray
    exact mul_pos (by exact_mod_cast Nat.choose_pos hk)
      (by exact_mod_cast Nat.choose_pos (by omega : k ≤ n + 2 + k))
  rw [h₁, h₂]
  have h₃ : (n : ℚ) + k + 1 ≠ 0 := by positivity
  have h₄ : (n : ℚ) + k + 2 ≠ 0 := by positivity
  have h₅ : (n : ℚ) + 2 + k ≠ 0 := by positivity
  have h₆ : (n : ℚ) + 1 + k ≠ 0 := by positivity
  field_simp [hden.ne', h₃, h₄, h₅, h₆]
  ring

/-- The finite product that appears in the positive Mellin value. -/
def mellinProduct (m : ℕ) (s : ℚ) : ℚ :=
  ∏ k ∈ Finset.range m, (s - k - 1) / (s + k + 1)

/-- The signed eigenvalue in the spin-N-2 sector, expressed using two products. -/
theorem signed_flatRacah_two_below (n m : ℕ) (hm : m < n + 2) :
    (-1 : ℚ) ^ m * flatRacah (n + 2) m n =
      1 - 2 * (2 * (n : ℚ) + 3) *
        (mellinProduct m ((n : ℚ) + 2) - mellinProduct m ((n : ℚ) + 1)) := by
  let R (k : ℕ) := (-1 : ℚ) ^ k * binomialArray k m
  let U (k : ℕ) := R k / ((n : ℚ) + 2 + k)
  let V (k : ℕ) := R k / ((n : ℚ) + 1 + k)
  let a := 2 * (2 * (n : ℚ) + 3)
  have he : flatRacah (n + 2) m n =
      (∑ k ∈ Finset.range (m + 1), R k) -
        a * (((n : ℚ) + 2) * (∑ k ∈ Finset.range (m + 1), U k) -
          ((n : ℚ) + 1) * (∑ k ∈ Finset.range (m + 1), V k)) := by
    unfold flatRacah
    rw [← Finset.sum_subset (Finset.range_mono (by omega : m + 1 ≤ n + 2 + 1))]
    · simp_rw [mul_sub, Finset.mul_sum, ← Finset.sum_sub_distrib]
      apply Finset.sum_congr rfl
      intro k hk
      have hk' : k ≤ n + 2 := by
        have := Finset.mem_range.mp hk
        omega
      calc
        _ = R k * (binomialArray k n / binomialArray k (n + 2)) := by dsimp [R]; ring
        _ = _ := by rw [binomialArray_two_below n k hk']; dsimp [a, U, V]; ring
    · intro k _ hkm
      have hk : m < k := by
        have : ¬ k < m + 1 := fun h => hkm (Finset.mem_range.mpr h)
        omega
      simp [binomialArray, Nat.choose_eq_zero_of_lt hk]
  have hsum : (∑ k ∈ Finset.range (m + 1), R k) = (-1 : ℚ) ^ m :=
    signed_binomialArray_sum m
  rw [hsum] at he
  change flatRacah (n + 2) m n = ((-1 : ℚ) ^ m) -
      a * (((n : ℚ) + 2) * mellinSum m ((n : ℚ) + 2) -
        ((n : ℚ) + 1) * mellinSum m ((n : ℚ) + 1)) at he
  rw [he, mellinSum_product m (by positivity : 0 < (n : ℚ) + 2),
    mellinSum_product m (by positivity : 0 < (n : ℚ) + 1)]
  have hs : ((-1 : ℚ) ^ m) ^ 2 = 1 := by rw [← pow_mul, mul_comm, pow_mul]; norm_num
  change _ = 1 - a * _
  calc
    _ = ((-1 : ℚ) ^ m) ^ 2 * (1 - a * (mellinProduct m ((n : ℚ) + 2) -
        mellinProduct m ((n : ℚ) + 1))) := by unfold mellinProduct; ring
    _ = _ := by rw [hs, one_mul]

/-- The spin-N-2 sector is strict at every proper nonzero cutoff. -/
theorem signed_flatRacah_two_below_lt_one (n m : ℕ) (hm₀ : 0 < m) (hm : m < n + 2) :
    (-1 : ℚ) ^ m * flatRacah (n + 2) m n < 1 := by
  rw [signed_flatRacah_two_below n m hm]
  apply sub_lt_self
  apply mul_pos (by positivity)
  apply sub_pos.mpr
  unfold mellinProduct
  have hp (k : ℕ) (hk : k ∈ Finset.range m) : 0 < ((n : ℚ) + 2 - k - 1) /
      ((n : ℚ) + 2 + k + 1) := by
    have hh : k ≤ n := by
      have := Finset.mem_range.mp hk
      omega
    exact div_pos (by linarith [show (k : ℚ) ≤ n by exact_mod_cast hh]) (by positivity)
  by_cases hn : m = n + 1
  · have hz :
        (∏ k ∈ Finset.range m, ((n : ℚ) + 1 - k - 1) / ((n : ℚ) + 1 + k + 1)) = 0 := by
      apply Finset.prod_eq_zero (Finset.mem_range.mpr (by omega : n < m))
      ring
    rw [hz]
    exact Finset.prod_pos hp
  · apply Finset.prod_lt_prod_of_nonempty
    · intro k hk
      have hh : k < n := by
        have := Finset.mem_range.mp hk
        omega
      exact div_pos (by linarith [show (k : ℚ) < n by exact_mod_cast hh]) (by positivity)
    · intro k hk
      apply (div_lt_div_iff₀ (by positivity) (by positivity)).2
      nlinarith only [show (0 : ℚ) ≤ k by positivity]
    · exact ⟨0, Finset.mem_range.mpr hm₀⟩

#print axioms signed_flatRacah_two_below_lt_one



end CumulativeMultipoles.Racah

end

/-! ## Weighted cutoff, exact saturation, and general rank weights -/

section

/-!
The weighted cutoff theorem and the extension to general rank weights.
The uniform Racah bound and the identification of the physical two-copy
sectors enter as explicit hypotheses.
-/

namespace CumulativeMultipoles

open scoped BigOperators

noncomputable section

/-- Last-rank multiplier for the strengthened cutoff inequality. -/
def cutoffWeight (N t : ℕ) : ℝ :=
  ((N : ℝ) + t + 1) / (2 * (t : ℝ) + 1)

theorem cutoffWeight_gt_one {N t : ℕ} (ht : t < N) : 1 < cutoffWeight N t := by
  have ht' : (t : ℝ) < (N : ℝ) := by exact_mod_cast ht
  apply (lt_div_iff₀ (by positivity)).2
  linarith

/-- Equal-spin coefficient described by its binomial Racah expansion. -/
def racahCoefficient (N J l : ℕ) : ℚ :=
  (-1 : ℚ) ^ l * ∑ k ∈ Finset.range (N + 1),
    Racah.binomialArray k l *
      (((-1 : ℚ) ^ k * Racah.binomialArray k J / Racah.binomialArray k N) /
        ((N : ℚ) + k + 1))

/-- The weighted operator eigenvalue is exactly the signed flat Racah sum. -/
theorem weighted_cutoff_identity (N t J : ℕ) :
    (∑ l ∈ Finset.range t, (2 * (l : ℝ) + 1) * (racahCoefficient N J l : ℝ)) +
        cutoffWeight N t * ((2 * (t : ℝ) + 1) * (racahCoefficient N J t : ℝ)) =
      (-1 : ℝ) ^ t * (Racah.flatRacah N t J : ℝ) := by
  have hr := Racah.binomial_racah_cutoff N t J (racahCoefficient N J) (fun _ _ => rfl)
  have hc := congrArg (fun q : ℚ => (q : ℝ)) hr
  simp only [Rat.cast_add, Rat.cast_mul, Rat.cast_natCast, Rat.cast_pow, Rat.cast_neg, Rat.cast_one] at hc
  change _ = (-1 : ℝ) ^ t * (Racah.flatRacah N t J : ℝ) at hc
  rw [← hc]
  congr 1
  · symm
    change (Rat.castHom ℝ) (∑ l ∈ Finset.range t,
      (2 * (l : ℚ) + 1) * racahCoefficient N J l) = _
    rw [map_sum]
    apply Finset.sum_congr rfl
    intro l _
    change (((2 * (l : ℚ) + 1) * racahCoefficient N J l : ℚ) : ℝ) = _
    push_cast
    rfl
  · unfold cutoffWeight
    have hden : 2 * (t : ℝ) + 1 ≠ 0 := by positivity
    field_simp [hden]

/-- A signed Racah sum is bounded by its absolute value. -/
theorem signed_flatRacah_le_abs (N t J : ℕ) :
    (-1 : ℝ) ^ t * (Racah.flatRacah N t J : ℝ) ≤
      |(Racah.flatRacah N t J : ℝ)| := by
  calc
    _ ≤ |(-1 : ℝ) ^ t * (Racah.flatRacah N t J : ℝ)| := le_abs_self _
    _ = _ := by simp [abs_mul, abs_pow]

/-- Weighted cutoff on a two-copy state, from its sector expansion and the
Racah estimate. Saturation forces zero mass in every strict sector. -/
theorem weighted_cutoff_from_racah {ι : Type*} [Fintype ι]
    (N t : ℕ) (spin : ι → ℕ) (mass : ι → ℝ)
    (previous last : ℝ)
    (hmass : ∀ i, 0 ≤ mass i) (hsum : ∑ i, mass i = 1)
    (hprevious : previous + 1 / ((N : ℝ) + 1) =
      ∑ i, mass i *
        ∑ l ∈ Finset.range t, (2 * (l : ℝ) + 1) * (racahCoefficient N (spin i) l : ℝ))
    (hlast : last = ∑ i, mass i *
      ((2 * (t : ℝ) + 1) * (racahCoefficient N (spin i) t : ℝ)))
    (hbound : ∀ i, |(Racah.flatRacah N t (spin i) : ℝ)| ≤ 1) :
    previous + cutoffWeight N t * last ≤ (N : ℝ) / ((N : ℝ) + 1) ∧
      (previous + cutoffWeight N t * last = (N : ℝ) / ((N : ℝ) + 1) →
        ∀ i, (-1 : ℝ) ^ t * (Racah.flatRacah N t (spin i) : ℝ) < 1 → mass i = 0) := by
  let value := fun i => (-1 : ℝ) ^ t * (Racah.flatRacah N t (spin i) : ℝ)
  have hvalue (i : ι) : value i ≤ 1 :=
    (signed_flatRacah_le_abs N t (spin i)).trans (hbound i)
  have hexpectation : previous + 1 / ((N : ℝ) + 1) + cutoffWeight N t * last =
      ∑ i, mass i * value i := by
    rw [hprevious, hlast, Finset.mul_sum, ← Finset.sum_add_distrib]
    apply Finset.sum_congr rfl
    intro i _
    dsimp [value]
    rw [← weighted_cutoff_identity N t (spin i)]
    ring
  have hnorm : (1 : ℝ) - 1 / ((N : ℝ) + 1) = (N : ℝ) / ((N : ℝ) + 1) := by
    have hn : (N : ℝ) + 1 ≠ 0 := by positivity
    field_simp [hn]
    ring
  obtain ⟨hle, heq⟩ := weighted_spectrum_equality mass value 1 hmass hsum hvalue
  refine ⟨?_, ?_⟩
  · rw [← hexpectation] at hle
    linarith only [hle, hnorm]
  · intro hs i hi
    apply heq _ i hi
    rw [← hexpectation]
    linarith only [hs, hnorm]

/-- Sharpness on pure states follows from one strict sector and the condition
that vanishing of that sector characterizes coherent power tensors. -/
theorem weighted_cutoff_pure_equality_from_sector {ι : Type*} [Fintype ι]
    (N t : ℕ) (spin : ι → ℕ) (mass : ι → ℝ)
    (previous last : ℝ) (coherent : Prop) (strictSector : ι)
    (hmass : ∀ i, 0 ≤ mass i) (hsum : ∑ i, mass i = 1)
    (hprevious : previous + 1 / ((N : ℝ) + 1) =
      ∑ i, mass i *
        ∑ l ∈ Finset.range t, (2 * (l : ℝ) + 1) * (racahCoefficient N (spin i) l : ℝ))
    (hlast : last = ∑ i, mass i *
      ((2 * (t : ℝ) + 1) * (racahCoefficient N (spin i) t : ℝ)))
    (hbound : ∀ i, |(Racah.flatRacah N t (spin i) : ℝ)| ≤ 1)
    (hN : 2 ≤ N) (ht₀ : 0 < t) (ht : t < N)
    (hspin : spin strictSector = N - 2)
    (hrecognize : mass strictSector = 0 → coherent)
    (hattain : coherent → previous + cutoffWeight N t * last = (N : ℝ) / ((N : ℝ) + 1)) :
    previous + cutoffWeight N t * last ≤ (N : ℝ) / ((N : ℝ) + 1) ∧
      (previous + cutoffWeight N t * last = (N : ℝ) / ((N : ℝ) + 1) ↔ coherent) := by
  obtain ⟨hle, heq⟩ :=
    weighted_cutoff_from_racah N t spin mass previous last hmass hsum hprevious hlast hbound
  have hN' : N - 2 + 2 = N := by omega
  have hstrict' := Racah.signed_flatRacah_two_below_lt_one (N - 2) t ht₀ (by omega)
  rw [hN'] at hstrict'
  have hstrict : (-1 : ℝ) ^ t * (Racah.flatRacah N t (spin strictSector) : ℝ) < 1 := by
    rw [hspin]
    exact_mod_cast hstrict'
  exact ⟨hle, ⟨fun h => hrecognize (heq h strictSector hstrict), hattain⟩⟩

/-- Real counterpart of the factorial-tail recurrence. -/
theorem coherentTail_step_real (N t : ℕ) (ht : t < N) :
    coherentTail N (t + 1) =
      coherentTail N t * ((N : ℝ) - t) / ((N : ℝ) + t + 1) := by
  have hc := congrArg (fun q : ℚ => (q : ℝ)) (Racah.coherentTail_step N t ht)
  simpa only [Racah.coherentTail, coherentTail, Rat.cast_div, Rat.cast_pow,
    Rat.cast_mul, Rat.cast_sub, Rat.cast_add, Rat.cast_natCast, Rat.cast_one] using hc

/-- The extra at the highest retained rank exactly consumes the coherent tail. -/
theorem cutoffWeight_coherentRank (N t : ℕ) (ht : t < N) :
    cutoffWeight N t * (coherentTail N t - coherentTail N (t + 1)) =
      coherentTail N t := by
  rw [coherentTail_step_real N t ht, cutoffWeight]
  have hden₁ : 2 * (t : ℝ) + 1 ≠ 0 := by positivity
  have hden₂ : (N : ℝ) + t + 1 ≠ 0 := by positivity
  field_simp [hden₁, hden₂]
  ring

/-- The original comparison and the strengthened comparison intersect at the
coherent rank population. -/
theorem cutoffWeight_tradeoff (N t : ℕ) (previous last : ℝ)
    (hcutoff : previous + cutoffWeight N t * last ≤ (N : ℝ) / ((N : ℝ) + 1)) :
    previous + last ≤ (N : ℝ) / ((N : ℝ) + 1) -
      (cutoffWeight N t - 1) * last := by
  linarith only [hcutoff]

/-- Summation by parts, with both boundary terms displayed. -/
private theorem rank_abel (a f : ℕ → ℝ) (t : ℕ) :
    (∑ k ∈ Finset.range t, a k * (f (k + 1) - f k)) =
      a t * f t - a 0 * f 0 +
        ∑ k ∈ Finset.range t, (a k - a (k + 1)) * f (k + 1) := by
  induction t with
  | zero => simp
  | succ t ih =>
    simp only [Finset.sum_range_succ]
    rw [ih]
    ring

/-- The coefficient of the normalized deficit increment at cutoff \(m\). -/
def rankWeightCoefficient (N t : ℕ) (w : ℕ → ℝ) (m : ℕ) : ℝ :=
  w m * coherentTail N (m + 1) -
    ∑ l ∈ Finset.Ico (m + 1) (t + 1),
      w l * (coherentTail N l - coherentTail N (l + 1))

private theorem rankWeightCoefficient_step (N t : ℕ) (w : ℕ → ℝ)
    (hzero : w (t + 1) = 0) {m : ℕ} (hm : m ≤ t) :
    rankWeightCoefficient N t w m - rankWeightCoefficient N t w (m + 1) =
      (w m - w (m + 1)) * coherentTail N (m + 1) := by
  unfold rankWeightCoefficient
  by_cases h : m = t
  · subst m
    simp [hzero]
  · have hm' : m + 1 < t + 1 := by omega
    rw [Finset.sum_eq_sum_Ico_succ_bot hm']
    ring

/-- Normalize the cumulative deficit using the coherent factorial tail. -/
def normalizedRankDeficit (N : ℕ) (deficit : ℕ → ℝ) (m : ℕ) : ℝ :=
  (∑ k ∈ Finset.range m, deficit (k + 1)) / coherentTail N (m + 1)

/-- Exact decomposition of a weighted rank deficit into successive normalized
deficit increments. The rank weights vanish above the retained cutoff. -/
theorem weighted_rank_deficit_identity (N t : ℕ) (w deficit : ℕ → ℝ)
    (hzero : w (t + 1) = 0) :
    (∑ k ∈ Finset.range t, w (k + 1) * deficit (k + 1)) =
      ∑ k ∈ Finset.range t, rankWeightCoefficient N t w (k + 1) *
        (normalizedRankDeficit N deficit (k + 1) - normalizedRankDeficit N deficit k) := by
  let D := fun m => ∑ k ∈ Finset.range m, deficit (k + 1)
  let Q := normalizedRankDeficit N deficit
  let B := rankWeightCoefficient N t w
  have hD (m : ℕ) : D (m + 1) - D m = deficit (m + 1) :=
    Finset.sum_range_succ_sub_sum (fun k => deficit (k + 1))
  have hDQ (m : ℕ) : D m = coherentTail N (m + 1) * Q m := by
    change D m = coherentTail N (m + 1) * (D m / coherentTail N (m + 1))
    have hβ : coherentTail N (m + 1) ≠ 0 := ne_of_gt (coherentTail_pos N (m + 1))
    field_simp [hβ]
  have hBzero : B (t + 1) = 0 := by
    change rankWeightCoefficient N t w (t + 1) = 0
    simp [rankWeightCoefficient, hzero]
  have hsum₁ := rank_abel (fun k => w (k + 1)) D t
  have hsum₂ := rank_abel (fun k => B (k + 1)) Q t
  simp only [hD, hzero, zero_mul] at hsum₁
  have hDzero : D 0 = 0 := by simp [D]
  have hQzero : Q 0 = 0 := by simp [Q, normalizedRankDeficit]
  simp only [hDzero, mul_zero, sub_zero, zero_add] at hsum₁
  simp only [hBzero, hQzero, mul_zero, zero_mul, sub_zero, zero_add] at hsum₂
  rw [hsum₁, hsum₂]
  apply Finset.sum_congr rfl
  intro k hk
  rw [hDQ, rankWeightCoefficient_step N t w hzero (by simpa using hk)]
  ring

/-- All rank weights in the stated cone preserve the upper bound. Strict
increments give strictness as soon as any of the cone coefficients is positive. -/
theorem weighted_rank_deficit_nonneg (N t : ℕ) (w deficit : ℕ → ℝ)
    (hzero : w (t + 1) = 0)
    (hB : ∀ m, 1 ≤ m → m ≤ t → 0 ≤ rankWeightCoefficient N t w m)
    (hstep : ∀ m, m < t →
      normalizedRankDeficit N deficit m ≤ normalizedRankDeficit N deficit (m + 1)) :
    0 ≤ ∑ k ∈ Finset.range t, w (k + 1) * deficit (k + 1) := by
  rw [weighted_rank_deficit_identity N t w deficit hzero]
  apply Finset.sum_nonneg
  intro k hk
  have hk' := Finset.mem_range.mp hk
  exact mul_nonneg (hB (k + 1) (by omega) (by omega)) (sub_nonneg.mpr (hstep k hk'))

/-- Strictness of a general weighted deficit, from one positive rank-weight
coefficient and the strictly positive increment at that cutoff. -/
theorem weighted_rank_deficit_pos (N t : ℕ) (w deficit : ℕ → ℝ)
    (hzero : w (t + 1) = 0)
    (hB : ∀ m, 1 ≤ m → m ≤ t → 0 ≤ rankWeightCoefficient N t w m)
    (hstep : ∀ m, m < t →
      normalizedRankDeficit N deficit m ≤ normalizedRankDeficit N deficit (m + 1))
    (hstrict : ∃ m, m < t ∧ 0 < rankWeightCoefficient N t w (m + 1) ∧
      normalizedRankDeficit N deficit m < normalizedRankDeficit N deficit (m + 1)) :
    0 < ∑ k ∈ Finset.range t, w (k + 1) * deficit (k + 1) := by
  rw [weighted_rank_deficit_identity N t w deficit hzero]
  apply Finset.sum_pos'
  · intro k hk
    have hk' := Finset.mem_range.mp hk
    exact mul_nonneg (hB (k + 1) (by omega) (by omega)) (sub_nonneg.mpr (hstep k hk'))
  · obtain ⟨m, hm, hBpos, hstep'⟩ := hstrict
    exact ⟨m, Finset.mem_range.mpr hm, mul_pos hBpos (sub_pos.mpr hstep')⟩

/-- Coherent power of a proper rank. -/
def coherentRankPower (N l : ℕ) : ℝ :=
  coherentTail N l - coherentTail N (l + 1)

private theorem coherentTail_one_real {N : ℕ} (hN : 0 < N) :
    coherentTail N 1 = (N : ℝ) / ((N : ℝ) + 1) := by
  have hzero : coherentTail N 0 = 1 := by
    have hpos : (N.factorial : ℝ) ≠ 0 := by
      exact_mod_cast (ne_of_gt (Nat.factorial_pos N))
    simp [coherentTail, pow_two, hpos]
  simpa [hzero] using coherentTail_step_real N 0 hN

/-- The weighted coherent value used as the upper bound. -/
theorem coherent_weighted_cutoff (N k : ℕ) (hk : k + 1 < N) :
    (∑ l ∈ Finset.range k, coherentRankPower N (l + 1)) +
      cutoffWeight N (k + 1) * coherentRankPower N (k + 1) =
        (N : ℝ) / ((N : ℝ) + 1) := by
  unfold coherentRankPower
  rw [cutoffWeight_coherentRank N (k + 1) hk]
  rw [Finset.sum_range_sub' (fun l => coherentTail N (l + 1)) k]
  rw [sub_add_cancel, coherentTail_one_real (by omega : 0 < N)]

/-- Deficit of the strengthened inequality at cutoff `k+1`. -/
def cutoffDeficit (N : ℕ) (deficit : ℕ → ℝ) (k : ℕ) : ℝ :=
  (∑ l ∈ Finset.range k, deficit (l + 1)) + cutoffWeight N (k + 1) * deficit (k + 1)

/-- The normalized-deficit increment is a positive multiple of the
strengthened cutoff deficit. -/
theorem cutoffDeficit_eq_increment (N k : ℕ) (hk : k + 1 < N) (deficit : ℕ → ℝ) :
    cutoffDeficit N deficit k =
      cutoffWeight N (k + 1) * coherentTail N (k + 2) *
        (normalizedRankDeficit N deficit (k + 1) - normalizedRankDeficit N deficit k) := by
  let β := coherentTail N
  let κ := cutoffWeight N (k + 1)
  let D := fun m => ∑ l ∈ Finset.range m, deficit (l + 1)
  have hprefix : D (k + 1) = D k + deficit (k + 1) := Finset.sum_range_succ _ _
  have hβ : β (k + 1) ≠ 0 := ne_of_gt (coherentTail_pos N (k + 1))
  have hβ' : β (k + 2) ≠ 0 := ne_of_gt (coherentTail_pos N (k + 2))
  have hcut : κ * (β (k + 1) - β (k + 2)) = β (k + 1) :=
    cutoffWeight_coherentRank N (k + 1) hk
  change D k + κ * deficit (k + 1) = κ * β (k + 2) *
    (D (k + 1) / β (k + 2) - D k / β (k + 1))
  rw [hprefix]
  field_simp [hβ, hβ']
  linear_combination (-D k) * hcut

/-- A nonnegative cutoff deficit is equivalent to an adjacent normalized-rank
deficit comparison. -/
theorem cutoffDeficit_nonneg_iff (N k : ℕ) (hk : k + 1 < N) (deficit : ℕ → ℝ) :
    0 ≤ cutoffDeficit N deficit k ↔
      normalizedRankDeficit N deficit k ≤ normalizedRankDeficit N deficit (k + 1) := by
  rw [cutoffDeficit_eq_increment N k hk]
  have hκ : 0 < cutoffWeight N (k + 1) := lt_trans (by norm_num) (cutoffWeight_gt_one hk)
  rw [mul_nonneg_iff_of_pos_left (mul_pos hκ (coherentTail_pos N (k + 2))), sub_nonneg]

/-- A strict cutoff deficit is equivalent to a strict adjacent comparison. -/
theorem cutoffDeficit_pos_iff (N k : ℕ) (hk : k + 1 < N) (deficit : ℕ → ℝ) :
    0 < cutoffDeficit N deficit k ↔
      normalizedRankDeficit N deficit k < normalizedRankDeficit N deficit (k + 1) := by
  rw [cutoffDeficit_eq_increment N k hk]
  have hκ : 0 < cutoffWeight N (k + 1) := lt_trans (by norm_num) (cutoffWeight_gt_one hk)
  rw [mul_pos_iff_of_pos_left (mul_pos hκ (coherentTail_pos N (k + 2))), sub_pos]

/-- A bound for the weighted cutoff at every proper rank implies the general
rank-weight bound. A strict cutoff with positive cone coefficient gives a
strict general bound. -/
theorem weighted_rank_bound_from_cutoffs (N t : ℕ) (w power : ℕ → ℝ) (ht : t < N)
    (hzero : w (t + 1) = 0)
    (hB : ∀ m, 1 ≤ m → m ≤ t → 0 ≤ rankWeightCoefficient N t w m)
    (hcutoff : ∀ k, k < t →
      (∑ l ∈ Finset.range k, power (l + 1)) + cutoffWeight N (k + 1) * power (k + 1)
        ≤ (N : ℝ) / ((N : ℝ) + 1)) :
    (∑ k ∈ Finset.range t, w (k + 1) * power (k + 1)) ≤
      (∑ k ∈ Finset.range t, w (k + 1) * coherentRankPower N (k + 1)) ∧
    ((∃ k, k < t ∧ 0 < rankWeightCoefficient N t w (k + 1) ∧
      (∑ l ∈ Finset.range k, power (l + 1)) + cutoffWeight N (k + 1) * power (k + 1) <
        (N : ℝ) / ((N : ℝ) + 1)) →
      (∑ k ∈ Finset.range t, w (k + 1) * power (k + 1)) <
        (∑ k ∈ Finset.range t, w (k + 1) * coherentRankPower N (k + 1))) := by
  let deficit := fun l => coherentRankPower N l - power l
  have hdef (k : ℕ) (hk : k < t) :
      cutoffDeficit N deficit k = (N : ℝ) / ((N : ℝ) + 1) -
        ((∑ l ∈ Finset.range k, power (l + 1)) + cutoffWeight N (k + 1) * power (k + 1)) := by
    unfold cutoffDeficit deficit
    rw [Finset.sum_sub_distrib, ← coherent_weighted_cutoff N k (by omega : k + 1 < N)]
    ring
  have hstep (k : ℕ) (hk : k < t) :
      normalizedRankDeficit N deficit k ≤ normalizedRankDeficit N deficit (k + 1) :=
    (cutoffDeficit_nonneg_iff N k (by omega) deficit).mp (by
      rw [hdef k hk]
      exact sub_nonneg.mpr (hcutoff k hk))
  have hnon := weighted_rank_deficit_nonneg N t w deficit hzero hB hstep
  simp only [deficit, mul_sub, Finset.sum_sub_distrib] at hnon
  refine ⟨sub_nonneg.mp hnon, ?_⟩
  rintro ⟨k, hk, hBpos, hstrict⟩
  have hpos :=
    weighted_rank_deficit_pos N t w deficit hzero hB hstep
      ⟨k, hk, hBpos, (cutoffDeficit_pos_iff N k (by omega) deficit).mp (by
        rw [hdef k hk]
        exact sub_pos.mpr hstrict)⟩
  simp only [deficit, mul_sub, Finset.sum_sub_distrib] at hpos
  exact sub_pos.mp hpos

end
end CumulativeMultipoles

#print axioms CumulativeMultipoles.weighted_cutoff_identity
#print axioms CumulativeMultipoles.weighted_cutoff_from_racah
#print axioms CumulativeMultipoles.weighted_cutoff_pure_equality_from_sector
#print axioms CumulativeMultipoles.coherent_weighted_cutoff
#print axioms CumulativeMultipoles.weighted_rank_deficit_identity
#print axioms CumulativeMultipoles.weighted_rank_bound_from_cutoffs

end

/-! ## Agreement between the real and rational sums -/

section

namespace CumulativeMultipoles

open scoped BigOperators

/-- The rational zero-padded sum in Racah and the real cutoff sum in Tail
agree at every cutoff at most N. -/
theorem flatRacah_cast_eq_finiteSum (N m J : ℕ) (hm : m ≤ N) :
    (Racah.flatRacah N m J : ℝ) = finiteSum N m J := by
  let f := fun k : ℕ => Racah.binomialArray k m *
    ((-1 : ℚ) ^ k * Racah.binomialArray k J / Racah.binomialArray k N)
  have hprefix : (∑ k ∈ Finset.range (m + 1), f k) =
      ∑ k ∈ Finset.range (N + 1), f k := by
    refine Finset.sum_subset (Finset.range_mono (Nat.succ_le_succ hm)) ?_
    intro k _ hkm
    have hlt : m < k := by simpa using hkm
    simp [f, Racah.binomialArray, Nat.choose_eq_zero_of_lt hlt]
  change ((∑ k ∈ Finset.range (N + 1), f k : ℚ) : ℝ) = _
  rw [← hprefix]
  change (Rat.castHom ℝ) (∑ k ∈ Finset.range (m + 1), f k) = _
  rw [map_sum]
  unfold finiteSum
  apply Finset.sum_congr rfl
  intro k _
  change (f k : ℝ) = _
  simp only [f, Racah.binomialArray, binomialFactor, Rat.cast_mul, Rat.cast_div,
    Rat.cast_pow, Rat.cast_neg, Rat.cast_one, Rat.cast_natCast, Nat.cast_mul]
  ring

end CumulativeMultipoles

#print axioms CumulativeMultipoles.flatRacah_cast_eq_finiteSum

end

/-! ## Monotone rank weights -/

section

namespace CumulativeMultipoles

open scoped BigOperators

/-- Each coherent proper-rank power is positive. -/
theorem coherentRankPower_pos {N l : ℕ} (hl : l < N) : 0 < coherentRankPower N l := by
  have hw : 0 < cutoffWeight N l := lt_trans (by norm_num) (cutoffWeight_gt_one hl)
  have he : cutoffWeight N l * coherentRankPower N l = coherentTail N l :=
    cutoffWeight_coherentRank N l hl
  have hp := coherentTail_pos N l
  rw [← he] at hp
  exact (mul_pos_iff_of_pos_left hw).mp hp

private theorem sum_coherentRankPower_Ico (N a b : ℕ) (h : a ≤ b) :
    (∑ l ∈ Finset.Ico a b, coherentRankPower N l) =
      coherentTail N a - coherentTail N b := by
  unfold coherentRankPower
  rw [Finset.sum_Ico_eq_sub _ h, Finset.sum_range_sub', Finset.sum_range_sub']
  ring

/-- Nonnegative, nonincreasing weights satisfy the cone condition. -/
theorem rankWeightCoefficient_nonneg_of_antitone
    (N t : ℕ) (w : ℕ → ℝ) (ht : t < N) {m : ℕ} (hm : m ≤ t)
    (hwm : 0 ≤ w m) (hanti : ∀ l, m ≤ l → l ≤ t → w l ≤ w m) :
    0 ≤ rankWeightCoefficient N t w m := by
  unfold rankWeightCoefficient
  apply sub_nonneg.mpr
  calc
    _ ≤ ∑ l ∈ Finset.Ico (m + 1) (t + 1), w m * coherentRankPower N l := by
      apply Finset.sum_le_sum
      intro l hl
      obtain ⟨hl₁, hl₂⟩ := Finset.mem_Ico.mp hl
      change w l * coherentRankPower N l ≤ _
      exact mul_le_mul_of_nonneg_right (hanti l (by omega) (by omega))
        (coherentRankPower_pos (by omega : l < N)).le
    _ = w m * (coherentTail N (m + 1) - coherentTail N (t + 1)) := by
      rw [← Finset.mul_sum, sum_coherentRankPower_Ico N _ _ (by omega)]
    _ ≤ w m * coherentTail N (m + 1) :=
      mul_le_mul_of_nonneg_left
        (sub_le_self _ (coherentTail_pos N (t + 1)).le) hwm

/-- The last positive weight gives a positive cone coefficient. -/
theorem rankWeightCoefficient_pos_at_last
    (N t : ℕ) (w : ℕ → ℝ) {m : ℕ}
    (hwm : 0 < w m) (hzero : ∀ l, m < l → l ≤ t → w l = 0) :
    0 < rankWeightCoefficient N t w m := by
  unfold rankWeightCoefficient
  have hsum : (∑ l ∈ Finset.Ico (m + 1) (t + 1),
      w l * (coherentTail N l - coherentTail N (l + 1))) = 0 := by
    apply Finset.sum_eq_zero
    intro l hl
    obtain ⟨hl₁, hl₂⟩ := Finset.mem_Ico.mp hl
    rw [hzero l (by omega) (by omega), zero_mul]
  rw [hsum, sub_zero]
  exact mul_pos hwm (coherentTail_pos N (m + 1))

end CumulativeMultipoles

#print axioms CumulativeMultipoles.rankWeightCoefficient_nonneg_of_antitone
#print axioms CumulativeMultipoles.rankWeightCoefficient_pos_at_last

end

/-! ## Recovering the unweighted family by induction -/

section

open scoped BigOperators

namespace CumulativeMultipoles

/-- Each strengthened cutoff inequality controls a convex combination of
the original partial sum and its preceding cutoff. -/
theorem original_cutoff_from_weighted_family (N : ℕ)
    (power : ℕ → ℝ)
    (hweighted : ∀ t, t < N → 1 ≤ t →
      (∑ l ∈ Finset.range (t - 1), power (l + 1)) + cutoffWeight N t * power t ≤
        (N : ℝ) / ((N : ℝ) + 1))
    (t : ℕ) (ht : t < N) :
    (∑ l ∈ Finset.range t, power (l + 1)) ≤
      (N : ℝ) / ((N : ℝ) + 1) - coherentTail N (t + 1) := by
  induction t with
  | zero =>
    have hβ : coherentTail N 0 = 1 := by
      simp only [coherentTail, Nat.sub_zero, Nat.add_zero, pow_two]
      have hpos : (0 : ℝ) < (N.factorial : ℝ) := by
        exact_mod_cast Nat.factorial_pos N
      exact div_self (mul_ne_zero hpos.ne' hpos.ne')
    rw [show (1 : ℕ) = 0 + 1 by rfl, coherentTail_step_real N 0 (by omega), hβ]
    simp
  | succ k ih =>
    have hk : k < N := by omega
    let C : ℝ := (N : ℝ) / ((N : ℝ) + 1)
    let β := coherentTail N
    let W := cutoffWeight N (k + 1)
    let S := ∑ l ∈ Finset.range k, power (l + 1)
    have hS : S ≤ C - β (k + 1) := ih hk
    have hW : 1 < W := cutoffWeight_gt_one ht
    have hstep : S + W * power (k + 1) ≤ C := by
      simpa [S, W, C] using hweighted (k + 1) ht (by omega)
    have hβ := cutoffWeight_coherentRank N (k + 1) ht
    change W * (β (k + 1) - β (k + 2)) = β (k + 1) at hβ
    rw [Finset.sum_range_succ]
    change S + power (k + 1) ≤ C - β (k + 2)
    apply le_of_mul_le_mul_left _ (show 0 < W by linarith)
    nlinarith only [hW, hstep, hβ, mul_nonneg (sub_nonneg.mpr hW.le) (sub_nonneg.mpr hS)]

#print axioms original_cutoff_from_weighted_family

end CumulativeMultipoles

end

/-! ## Binary-form Hessian and coherent powers -/

section

namespace CumulativeMultipoles

open Polynomial

noncomputable section

variable {K : Type*} [Field K] [CharZero K]

/-- Multiplication by the linear factor exposes a derivative at a root
without a truncated subtraction in the resulting expression. -/
private theorem factor_first_derivative (a : K) (r : ℕ) (q : K[X]) :
    (X - C a) * derivative ((X - C a) ^ r * q) =
      (X - C a) ^ r * (C (r : K) * q + (X - C a) * derivative q) := by
  cases r with
  | zero => simp
  | succ r =>
    rw [derivative_mul, derivative_pow_succ]
    simp only [map_sub, derivative_X, derivative_C, sub_zero, mul_one]
    simp only [Nat.cast_add, Nat.cast_one, pow_succ]
    ring

private theorem factor_second_derivative (a : K) (r : ℕ) (q : K[X]) :
    (X - C a) ^ 2 * derivative (derivative ((X - C a) ^ r * q)) =
      (X - C a) ^ r *
        (C ((r : K) * ((r : K) - 1)) * q +
          C (2 * (r : K)) * (X - C a) * derivative q +
          (X - C a) ^ 2 * derivative (derivative q)) := by
  let l : K[X] := X - C a
  let p : K[X] := l ^ r * q
  let b : K[X] := C (r : K) * q + l * derivative q
  have hl : derivative l = 1 := by simp [l]
  have h₁ : l * derivative p = l ^ r * b := factor_first_derivative a r q
  have h₂ : l * derivative (l ^ r * b) =
      l ^ r * (C (r : K) * b + l * derivative b) := factor_first_derivative a r b
  have hb : derivative b =
      C (r : K) * derivative q + derivative q + l * derivative (derivative q) := by
    simp only [b, map_add, derivative_mul, derivative_C, hl, zero_mul, zero_add, one_mul]
    ring
  change l ^ 2 * derivative (derivative p) = _
  calc
    l ^ 2 * derivative (derivative p) =
        l * derivative (l * derivative p) - l * derivative p := by
          rw [show derivative (l * derivative p) =
            derivative l * derivative p + l * derivative (derivative p) from derivative_mul, hl]
          ring
    _ = l ^ r * (C (r : K) * b + l * derivative b) - l ^ r * b := by rw [h₁, h₂]
    _ = _ := by
      rw [hb]
      dsimp [b]
      simp only [map_mul, map_sub, map_ofNat, map_one]
      ring

/-- At a root of a nonzero polynomial satisfying the dehomogenized Hessian
equation, the root multiplicity is the full homogeneous degree. -/
theorem hessian_root_multiplicity {N : ℕ} {a : K} {p : K[X]}
    (hp : p ≠ 0) (ha : p.IsRoot a)
    (hess : C (N : K) * p * derivative (derivative p) =
      C ((N : K) - 1) * derivative p ^ 2) :
    p.rootMultiplicity a = N := by
  obtain ⟨q, hq, hqn⟩ := p.exists_eq_pow_rootMultiplicity_mul_and_not_dvd hp a
  let r := p.rootMultiplicity a
  let l : K[X] := X - C a
  have hr : r ≠ 0 := (p.rootMultiplicity_pos hp |>.2 ha).ne'
  have hl : l ≠ 0 := X_sub_C_ne_zero a
  have hqr : q.eval a ≠ 0 := by
    rwa [dvd_iff_isRoot, IsRoot] at hqn
  have hd₁ : l * derivative p = l ^ r * (C (r : K) * q + l * derivative q) := by
    conv_lhs => rw [hq]
    exact factor_first_derivative a r q
  have hd₂ : l ^ 2 * derivative (derivative p) =
    l ^ r * (C ((r : K) * ((r : K) - 1)) * q +
      C (2 * (r : K)) * l * derivative q + l ^ 2 * derivative (derivative q)) := by
    conv_lhs => rw [hq]
    exact factor_second_derivative a r q
  let A := C ((r : K) * ((r : K) - 1)) * q +
    C (2 * (r : K)) * l * derivative q + l ^ 2 * derivative (derivative q)
  let B := C (r : K) * q + l * derivative q
  have hprod : (l ^ r) ^ 2 * (C (N : K) * q * A) =
      (l ^ r) ^ 2 * (C ((N : K) - 1) * B ^ 2) := by
    calc
      _ = C (N : K) * (l ^ r * q) * (l ^ r * A) := by ring
      _ = C (N : K) * p * (l ^ 2 * derivative (derivative p)) := by
        rw [hd₂]
        change _ = C (N : K) * p * (l ^ r * A)
        rw [show p = l ^ r * q from hq]
      _ = C ((N : K) - 1) * (l * derivative p) ^ 2 := by
        calc
          _ = l ^ 2 * (C (N : K) * p * derivative (derivative p)) := by ring
          _ = _ := by rw [hess]; ring
      _ = _ := by rw [hd₁]; dsimp [B]; ring
  have heq : C (N : K) * q * A = C ((N : K) - 1) * B ^ 2 :=
    mul_left_cancel₀ (pow_ne_zero _ (pow_ne_zero _ hl)) hprod
  have hnum := congrArg (eval a) heq
  simp [A, B, l] at hnum
  have hrc : (r : K) ≠ 0 := by exact_mod_cast hr
  have hzero : (r : K) * ((r : K) - (N : K)) * q.eval a ^ 2 = 0 := by
    linear_combination hnum
  have he : (r : K) = (N : K) := by
    rcases mul_eq_zero.mp hzero with h | h
    · exact sub_eq_zero.mp ((mul_eq_zero.mp h).resolve_left hrc)
    · exact (pow_ne_zero _ hqr h).elim
  exact_mod_cast he

/-- The nonzero dehomogenizations satisfying the Hessian equation are constant
or scalar multiples of powers of a linear polynomial. Homogenizing back to
degree N gives a pure power in both cases. -/
theorem hessian_zero_is_power [IsAlgClosed K] {N : ℕ} {p : K[X]} (hp : p ≠ 0)
    (hdegree : p.natDegree ≤ N)
    (hess : C (N : K) * p * derivative (derivative p) =
      C ((N : K) - 1) * derivative p ^ 2) :
    (∃ c : K, p = C c) ∨ ∃ a c : K, p = C c * (X - C a) ^ N := by
  by_cases h0 : p.natDegree = 0
  · exact Or.inl ⟨p.coeff 0, eq_C_of_natDegree_eq_zero h0⟩
  have hdeg : p.degree ≠ 0 := by
    intro h
    exact h0 (natDegree_eq_of_degree_eq_some h)
  obtain ⟨a, ha⟩ := IsAlgClosed.exists_root p hdeg
  have hr := hessian_root_multiplicity hp ha hess
  obtain ⟨q, hq⟩ := p.pow_rootMultiplicity_dvd a
  rw [hr] at hq
  have hn : (X - C a : K[X]) ^ N ≠ 0 := pow_ne_zero _ (X_sub_C_ne_zero a)
  have hqn : q ≠ 0 := by
    rintro rfl
    simp [hq] at hp
  have hqd : q.natDegree = 0 := by
    rw [hq, natDegree_mul hn hqn, natDegree_pow, natDegree_X_sub_C, mul_one] at hdegree
    omega
  refine Or.inr ⟨a, q.coeff 0, ?_⟩
  conv_lhs => rw [hq, eq_C_of_natDegree_eq_zero hqd]
  exact mul_comm _ _

/-- The derivative in the second variable of a homogeneous degree-N form,
expressed in the affine chart y=1. The derivative in the first variable is
the ordinary polynomial derivative. -/
def homogeneousYDerivative (N : ℕ) (p : K[X]) : K[X] :=
  C (N : K) * p - X * derivative p

/-- The Hessian determinant in the affine chart of a degree-N binary form. -/
def affineHessian (N : ℕ) (p : K[X]) : K[X] :=
  derivative (derivative p) * homogeneousYDerivative (N - 1) (homogeneousYDerivative N p) -
    homogeneousYDerivative (N - 1) (derivative p) ^ 2

omit [CharZero K] in
/-- The dehomogenized Hessian formula follows from the two formal derivatives. -/
theorem affineHessian_eq {N : ℕ} (hN : 1 ≤ N) (p : K[X]) :
    affineHessian N p =
      C ((N : K) - 1) *
        (C (N : K) * p * derivative (derivative p) -
          C ((N : K) - 1) * derivative p ^ 2) := by
  unfold affineHessian homogeneousYDerivative
  push_cast [Nat.cast_sub hN]
  simp only [map_one, map_sub, derivative_mul, derivative_C, derivative_X, zero_mul,
    zero_add, one_mul]
  ring

/-- Classification of nonzero affine binary forms with vanishing Hessian. -/
theorem affineHessian_zero_is_power [IsAlgClosed K] {N : ℕ} {p : K[X]}
    (hN : 2 ≤ N) (hp : p ≠ 0) (hdegree : p.natDegree ≤ N)
    (hess : affineHessian N p = 0) :
    (∃ c : K, p = C c) ∨ ∃ a c : K, p = C c * (X - C a) ^ N := by
  have hn : (N : K) - 1 ≠ 0 := by
    intro h
    have he : N = 1 := by exact_mod_cast sub_eq_zero.mp h
    omega
  rw [affineHessian_eq (by omega)] at hess
  exact hessian_zero_is_power hp hdegree
    (sub_eq_zero.mp ((mul_eq_zero.mp hess).resolve_left (C_ne_zero.mpr hn)))

#print axioms CumulativeMultipoles.affineHessian_zero_is_power


end
end CumulativeMultipoles

end

/-! ## Two-copy expectations and the lift to density operators -/

section

open scoped BigOperators ComplexConjugate Kronecker Matrix

namespace CumulativeMultipoles.Physical

variable {d κ ι : Type*} [Fintype d] [Fintype κ] [Fintype ι]

/-- A Hilbert–Schmidt component of the state in the direction `A`. -/
noncomputable def component (A ρ : Matrix d d ℂ) : ℂ :=
  (Aᴴ * ρ).trace

/-- Evaluation of one multipole contribution on two copies of a Hermitian state. -/
theorem trace_kronecker_component (A ρ : Matrix d d ℂ) (hρ : ρ.IsHermitian) :
    (((A ⊗ₖ Aᴴ) * (ρ ⊗ₖ ρ)).trace) = (Complex.normSq (component A ρ) : ℂ) := by
  have hc : star (component A ρ) = (A * ρ).trace := by
    rw [component, ← Matrix.trace_conjTranspose, Matrix.conjTranspose_mul,
      Matrix.conjTranspose_conjTranspose, hρ.eq, Matrix.trace_mul_comm]
  rw [← Matrix.mul_kronecker_mul, Matrix.trace_kronecker, ← hc]
  change star (component A ρ) * component A ρ = _
  exact Complex.normSq_eq_conj_mul_self.symm

/-- The weighted multipole power evaluated on a concrete matrix state. -/
noncomputable def multipolePower (A : κ → Matrix d d ℂ) (w : κ → ℝ)
    (ρ : Matrix d d ℂ) : ℝ :=
  ∑ k, w k * Complex.normSq (component (A k) ρ)

/-- The weighted two-copy observable, before adding any scalar term. -/
noncomputable def twoCopyObservable (A : κ → Matrix d d ℂ) (w : κ → ℝ) :
    Matrix (d × d) (d × d) ℂ :=
  ∑ k, (w k : ℂ) • (A k ⊗ₖ (A k)ᴴ)

/-- The weighted multipole power equals the expectation of the stated observable. -/
theorem trace_twoCopyObservable (A : κ → Matrix d d ℂ) (w : κ → ℝ)
    (ρ : Matrix d d ℂ) (hρ : ρ.IsHermitian) :
    ((twoCopyObservable A w * (ρ ⊗ₖ ρ)).trace).re = multipolePower A w ρ := by
  unfold twoCopyObservable multipolePower
  simp only [Matrix.sum_mul, Matrix.smul_mul, Matrix.trace_sum, Matrix.trace_smul,
    trace_kronecker_component _ _ hρ, smul_eq_mul, Complex.re_sum, ← Complex.ofReal_mul, Complex.ofReal_re]

/-- A rank-one density matrix on the vector `x`. -/
noncomputable def pureDensity (x : d → ℂ) : Matrix d d ℂ :=
  Matrix.vecMulVec x (star x)

omit [Fintype d] in
theorem pureDensity_isHermitian (x : d → ℂ) : (pureDensity x).IsHermitian := by
  apply Matrix.IsHermitian.ext
  intro i j
  simp [pureDensity, Matrix.vecMulVec_apply, mul_comm]

open scoped ComplexOrder in
/-- The finite-dimensional spectral ensemble of a positive, trace-one state. -/
theorem density_spectral_ensemble (ρ : Matrix d d ℂ)
    (hpos : ρ.PosSemidef) (htrace : ρ.trace = 1) :
    ∃ (p : d → ℝ) (x : d → d → ℂ),
      (∀ i, 0 ≤ p i) ∧ (∑ i, p i) = 1 ∧
      (∀ i, (∑ j, Complex.normSq (x i j)) = 1) ∧
      ρ = ∑ i, (p i : ℂ) • pureDensity (x i) := by
  classical
  let hH := hpos.isHermitian
  refine ⟨hH.eigenvalues, fun i => ⇑(hH.eigenvectorBasis i), ?_, ?_, ?_, ?_⟩
  · intro i
    rw [hH.eigenvalues_eq]
    exact hpos.re_dotProduct_nonneg _
  · have ht := congrArg Complex.re (hH.trace_eq_sum_eigenvalues)
    simpa [htrace] using ht.symm
  · intro i
    calc
      _ = ‖hH.eigenvectorBasis i‖ ^ 2 := by
        rw [EuclideanSpace.norm_sq_eq]
        exact Finset.sum_congr rfl fun _ _ => (Complex.sq_norm _).symm
      _ = 1 := by rw [hH.eigenvectorBasis.orthonormal.1, one_pow]
  · ext i j
    let U : Matrix d d ℂ := hH.eigenvectorUnitary
    calc
      ρ i j = (U * Matrix.diagonal (fun k => (hH.eigenvalues k : ℂ)) * star U) i j :=
        congrArg (fun A : Matrix d d ℂ => A i j) hH.spectral_theorem
      _ = _ := by
        rw [Matrix.mul_apply]
        simp only [Matrix.mul_diagonal, Matrix.star_apply, U, Matrix.IsHermitian.eigenvectorUnitary_apply,
          Matrix.sum_apply, Matrix.smul_apply, pureDensity, Matrix.vecMulVec_apply, Pi.star_apply,
          smul_eq_mul]
        apply Finset.sum_congr rfl
        intro k _
        ring

private noncomputable def coordinates (A : κ → Matrix d d ℂ) (w : κ → ℝ)
    (ρ : Matrix d d ℂ) : κ ⊕ κ → ℝ :=
  Sum.elim (fun k => Real.sqrt (w k) * (component (A k) ρ).re)
    (fun k => Real.sqrt (w k) * (component (A k) ρ).im)

private theorem normSq_coordinates (A : κ → Matrix d d ℂ) (w : κ → ℝ)
    (hw : ∀ k, 0 ≤ w k) (ρ : Matrix d d ℂ) :
    (∑ k, (coordinates A w ρ k)^2) = multipolePower A w ρ := by
  simp only [Fintype.sum_sum_type, coordinates, Sum.elim_inl, Sum.elim_inr,
    ← Finset.sum_add_distrib, multipolePower]
  apply Finset.sum_congr rfl
  intro k _
  rw [mul_pow, mul_pow, ← mul_add, Real.sq_sqrt (hw k), Complex.normSq_apply]
  ring

private theorem component_ensemble (A : Matrix d d ℂ) (p : ι → ℝ)
    (ρ : ι → Matrix d d ℂ) :
    component A (∑ i, (p i : ℂ) • ρ i) = ∑ i, (p i : ℂ) * component A (ρ i) := by
  simp only [component, Matrix.mul_sum, Matrix.mul_smul, Matrix.trace_sum,
    Matrix.trace_smul, smul_eq_mul]

/-- A finite mixture satisfies every bound on its components, with equality only if
its positively weighted states saturate the bound and agree on every positive-weight multipole. -/
theorem multipolePower_ensemble (A : κ → Matrix d d ℂ) (w : κ → ℝ)
    (hw : ∀ k, 0 ≤ w k) (p : ι → ℝ) (hp : ∀ i, 0 ≤ p i)
    (hs : ∑ i, p i = 1) (ρ : ι → Matrix d d ℂ) (M : ℝ)
    (hM : ∀ i, multipolePower A w (ρ i) ≤ M) :
    let mixed := ∑ i, (p i : ℂ) • ρ i
    multipolePower A w mixed ≤ M ∧
      (multipolePower A w mixed = M → ∀ i, 0 < p i →
        multipolePower A w (ρ i) = M ∧
        ∀ k, 0 < w k → component (A k) (ρ i) = component (A k) mixed) := by
  let mixed := ∑ i, (p i : ℂ) • ρ i
  have hc (q : κ ⊕ κ) :
      (∑ i, p i * coordinates A w (ρ i) q) = coordinates A w mixed q := by
    cases q <;>
      simp only [mixed, coordinates, Sum.elim_inl, Sum.elim_inr, component_ensemble,
        Complex.re_sum, Complex.im_sum, Complex.mul_re, Complex.mul_im,
        Complex.ofReal_re, Complex.ofReal_im, zero_mul, sub_zero, Finset.mul_sum] <;>
      apply Finset.sum_congr rfl <;> intros <;> ring
  have hv := weighted_vector_equality p (fun i => coordinates A w (ρ i)) M hp hs
    (fun i => (normSq_coordinates A w hw (ρ i)).trans_le (hM i))
  dsimp only at hv
  simp_rw [hc, normSq_coordinates A w hw] at hv
  refine ⟨hv.1, ?_⟩
  intro hm i hi
  obtain ⟨he, hcoords⟩ := hv.2 hm i hi
  refine ⟨he, ?_⟩
  intro k hk
  apply Complex.ext
  · exact mul_left_cancel₀ (ne_of_gt (Real.sqrt_pos.2 hk)) (hcoords (Sum.inl k))
  · exact mul_left_cancel₀ (ne_of_gt (Real.sqrt_pos.2 hk)) (hcoords (Sum.inr k))

/-- Coordinates of the two-copy vector `x ⊗ x`. -/
noncomputable def squareVector (x : d → ℂ) : d × d → ℂ := fun i => x i.1 * x i.2

omit [Fintype d] in
theorem pureDensity_kronecker (x : d → ℂ) :
    pureDensity x ⊗ₖ pureDensity x = pureDensity (squareVector x) := by
  ext i j
  simp only [Matrix.kroneckerMap_apply, pureDensity, squareVector, Matrix.vecMulVec_apply,
    Pi.star_apply, star_mul]
  ring

theorem trace_mul_pureDensity (H : Matrix d d ℂ) (x : d → ℂ) :
    (H * pureDensity x).trace = star x ⬝ᵥ (H *ᵥ x) := by
  rw [pureDensity, Matrix.mul_vecMulVec, Matrix.trace_vecMulVec, dotProduct_comm]

theorem squareVector_unit (x : d → ℂ) (hx : (∑ j, Complex.normSq (x j)) = 1) :
    (∑ j, Complex.normSq (squareVector x j)) = 1 := by
  simp only [Fintype.sum_prod_type, squareVector, Complex.normSq_mul, ← Finset.mul_sum, hx,
    mul_one]

private theorem self_pairing (x : d → ℂ) :
    star x ⬝ᵥ x = Complex.ofReal (∑ j, Complex.normSq (x j)) := by
  rw [Complex.ofReal_sum]
  exact Finset.sum_congr rfl fun _ _ => Complex.normSq_eq_conj_mul_self.symm

private theorem projection_pairing {P : Matrix d d ℂ} (hP : P.IsHermitian) (hPP : P * P = P)
    (x : d → ℂ) :
    (star x ⬝ᵥ (P *ᵥ x)).re = ∑ j, Complex.normSq ((P *ᵥ x) j) := by
  rw [← Complex.ofReal_re (∑ j, Complex.normSq ((P *ᵥ x) j)), ← self_pairing,
    Matrix.star_mulVec, hP.eq, ← Matrix.dotProduct_mulVec, Matrix.mulVec_mulVec, hPP]

/-- A two-copy sector decomposition bounds the concrete multipole power on a unit vector.
The resolution of the identity and the eigenvalue expansion are required only on its
tensor square, so the hypotheses need not include antisymmetric sectors. -/
theorem multipolePower_pure_from_sectors {s : Type*} [Fintype s]
    (A : κ → Matrix d d ℂ) (w : κ → ℝ) (offset M : ℝ)
    (P : s → Matrix (d × d) (d × d) ℂ) (value : s → ℝ)
    (hH : ∀ i, (P i).IsHermitian) (hIdem : ∀ i, P i * P i = P i)
    (hval : ∀ i, value i ≤ M)
    (x : d → ℂ) (hx : (∑ j, Complex.normSq (x j)) = 1)
    (hcover : ∑ i, P i *ᵥ squareVector x = squareVector x)
    (hAction : (offset : ℂ) • squareVector x + twoCopyObservable A w *ᵥ squareVector x =
      ∑ i, (value i : ℂ) • (P i *ᵥ squareVector x)) :
    multipolePower A w (pureDensity x) + offset ≤ M ∧
       (multipolePower A w (pureDensity x) + offset = M →
         ∀ i, value i < M → P i *ᵥ squareVector x = 0) := by
  let y := squareVector x
  let probability (i : s) := ∑ j, Complex.normSq ((P i *ᵥ y) j)
  have hn : ∀ i, 0 ≤ probability i := fun i =>
    Finset.sum_nonneg fun j _ => Complex.normSq_nonneg _
  have hnorm : star y ⬝ᵥ y = 1 := by
    rw [self_pairing, show (∑ j, Complex.normSq (y j)) = 1 from squareVector_unit x hx,
      Complex.ofReal_one]
  have hpair (i : s) : (star y ⬝ᵥ (P i *ᵥ y)).re = probability i :=
    projection_pairing (hH i) (hIdem i) y
  have hsum : ∑ i, probability i = 1 := by
    rw [show (∑ i, probability i) = (star y ⬝ᵥ (∑ i, P i *ᵥ y)).re by
      rw [dotProduct_sum, Complex.re_sum]; exact Finset.sum_congr rfl fun i _ => (hpair i).symm]
    rw [show (∑ i, P i *ᵥ y) = y from hcover, hnorm, Complex.one_re]
  have hp :
      (star y ⬝ᵥ (twoCopyObservable A w *ᵥ y)).re = multipolePower A w (pureDensity x) := by
    rw [← trace_mul_pureDensity, ← pureDensity_kronecker]
    exact trace_twoCopyObservable A w _ (pureDensity_isHermitian x)
  have heval := congrArg (fun z : d × d → ℂ => (star y ⬝ᵥ z).re) hAction
  change (star y ⬝ᵥ ((offset : ℂ) • y + twoCopyObservable A w *ᵥ y)).re =
    (star y ⬝ᵥ (∑ i, (value i : ℂ) • (P i *ᵥ y))).re at heval
  simp only [dotProduct_add, dotProduct_smul, smul_eq_mul, hnorm, mul_one, Complex.add_re,
    Complex.ofReal_re, hp, dotProduct_sum, Complex.re_sum, Complex.mul_re, Complex.ofReal_im,
    zero_mul, sub_zero, hpair] at heval
  simp_rw [mul_comm (value _) (probability _)] at heval
  obtain ⟨hb, he⟩ := weighted_spectrum_equality probability value M hn hsum hval
  refine ⟨by linarith, ?_⟩
  intro hs i hi
  have hz : probability i = 0 := he (by linarith) i hi
  ext j
  change (P i *ᵥ y) j = 0
  apply Complex.normSq_eq_zero.mp
  apply le_antisymm _ (Complex.normSq_nonneg _)
  have hsingle : Complex.normSq ((P i *ᵥ y) j) ≤ probability i :=
    Finset.single_le_sum (fun j _ => Complex.normSq_nonneg ((P i *ᵥ y) j)) (Finset.mem_univ j)
  simpa [hz] using hsingle

open scoped ComplexOrder in
/-- Pure-state bounds on the concrete multipoles imply the mixed-state bounds. -/
theorem multipolePower_density (A : κ → Matrix d d ℂ) (w : κ → ℝ)
    (hw : ∀ k, 0 ≤ w k) (M : ℝ)
    (hM : ∀ x : d → ℂ, (∑ j, Complex.normSq (x j)) = 1 →
      multipolePower A w (pureDensity x) ≤ M)
    (ρ : Matrix d d ℂ) (hpos : ρ.PosSemidef) (htrace : ρ.trace = 1) :
    multipolePower A w ρ ≤ M := by
  obtain ⟨p, x, hp, hs, hx, hr⟩ := density_spectral_ensemble ρ hpos htrace
  rw [hr]
  exact (multipolePower_ensemble A w hw p hp hs _ M fun i => hM (x i) (hx i)).1

open scoped ComplexOrder in
/-- Sector eigenvalue estimates on tensor squares imply the weighted multipole bound on
all density matrices. In the spin application, `hcover` and `hAction` are the SU(2)
sector decomposition and recoupling inputs. -/
theorem multipolePower_density_from_sectors {s : Type*} [Fintype s]
    (A : κ → Matrix d d ℂ) (w : κ → ℝ) (hw : ∀ k, 0 ≤ w k) (offset M : ℝ)
    (P : s → Matrix (d × d) (d × d) ℂ) (value : s → ℝ)
    (hH : ∀ i, (P i).IsHermitian) (hIdem : ∀ i, P i * P i = P i)
    (hval : ∀ i, value i ≤ M)
    (hcover : ∀ x : d → ℂ, (∑ j, Complex.normSq (x j)) = 1 →
      ∑ i, P i *ᵥ squareVector x = squareVector x)
    (hAction : ∀ x : d → ℂ, (∑ j, Complex.normSq (x j)) = 1 →
      (offset : ℂ) • squareVector x + twoCopyObservable A w *ᵥ squareVector x =
        ∑ i, (value i : ℂ) • (P i *ᵥ squareVector x))
    (ρ : Matrix d d ℂ) (hpos : ρ.PosSemidef) (htrace : ρ.trace = 1) :
    multipolePower A w ρ + offset ≤ M := by
  have h := multipolePower_density A w hw (M - offset) (fun x hx =>
    (le_sub_iff_add_le).2 (multipolePower_pure_from_sectors A w offset M P value
      hH hIdem hval x hx (hcover x hx) (hAction x hx)).1) ρ hpos htrace
  exact (le_sub_iff_add_le).1 h

open scoped ComplexOrder in
/-- The equality characterization of a pure-state multipole bound lifts to density
matrices when saturating pure states are distinguished by positive-weight multipoles. -/
theorem multipolePower_density_equality_from_pure
    (A : κ → Matrix d d ℂ) (w : κ → ℝ) (hw : ∀ k, 0 ≤ w k) (M : ℝ)
    (coherent : (d → ℂ) → Prop)
    (hPure : ∀ x : d → ℂ, (∑ j, Complex.normSq (x j)) = 1 →
      multipolePower A w (pureDensity x) ≤ M ∧
        (multipolePower A w (pureDensity x) = M ↔ coherent x))
    (hDistinguish : ∀ x y : d → ℂ, (∑ j, Complex.normSq (x j)) = 1 →
      (∑ j, Complex.normSq (y j)) = 1 → coherent x → coherent y →
      (∀ k, 0 < w k → component (A k) (pureDensity x) = component (A k) (pureDensity y)) →
      pureDensity x = pureDensity y)
    (ρ : Matrix d d ℂ) (hpos : ρ.PosSemidef) (htrace : ρ.trace = 1) :
    multipolePower A w ρ ≤ M ∧ (multipolePower A w ρ = M ↔
      ∃ x : d → ℂ, (∑ j, Complex.normSq (x j)) = 1 ∧ coherent x ∧ ρ = pureDensity x) := by
  obtain ⟨p, x, hp, hs, hx, hr⟩ := density_spectral_ensemble ρ hpos htrace
  have he := multipolePower_ensemble A w hw p hp hs (fun i => pureDensity (x i)) M
    (fun i => (hPure (x i) (hx i)).1)
  rw [← hr] at he
  refine ⟨he.1, ?_⟩
  constructor
  · intro hm
    have hexists : ∃ i, 0 < p i := by
      by_contra! h
      have hz (i : d) : p i = 0 := le_antisymm (h i) (hp i)
      simp [hz] at hs
    obtain ⟨i, hi⟩ := hexists
    have hi' := he.2 hm i hi
    have hci : coherent (x i) := (hPure (x i) (hx i)).2.1 hi'.1
    refine ⟨x i, hx i, hci, ?_⟩
    calc
      ρ = ∑ j, (p j : ℂ) • pureDensity (x j) := hr
      _ = ∑ j, (p j : ℂ) • pureDensity (x i) := by
        apply Finset.sum_congr rfl
        intro j _
        by_cases hj : 0 < p j
        · have hj' := he.2 hm j hj
          have hcj := (hPure (x j) (hx j)).2.1 hj'.1
          rw [hDistinguish (x j) (x i) (hx j) (hx i) hcj hci
            (fun k hk => (hj'.2 k hk).trans (hi'.2 k hk).symm)]
        · have hz : p j = 0 := le_antisymm (le_of_not_gt hj) (hp j)
          simp [hz]
      _ = _ := by rw [← Finset.sum_smul, ← Complex.ofReal_sum, hs, Complex.ofReal_one, one_smul]
  · rintro ⟨x, hx, hc, hr⟩
    rw [hr]
    exact (hPure x hx).2.2 hc

/-- The nonzero weights of the strengthened cutoff are the unit weights
below `t` and the enhanced weight exactly at `t`. -/
noncomputable def cutoffWeights (N t : ℕ) (rank : κ → ℕ) : κ → ℝ :=
  fun k => if 0 < rank k ∧ rank k < t then 1
    else if rank k = t then cutoffWeight N t else 0

omit [Fintype κ] in
theorem cutoffWeights_nonneg (N t : ℕ) (rank : κ → ℕ) :
    ∀ k, 0 ≤ cutoffWeights N t rank k := by
  intro k
  unfold cutoffWeights
  split_ifs
  · exact zero_le_one
  · unfold cutoffWeight
    positivity
  · exact le_rfl

open scoped ComplexOrder in
/-- The strengthened cutoff inequality for matrix density operators. The physical
Racah recoupling and absolute bound on the flat Racah sum are explicit hypotheses. -/
theorem weighted_cutoff_density_from_racah {s : Type*} [Fintype s]
    (N t : ℕ) (A : κ → Matrix d d ℂ) (rank : κ → ℕ)
    (P : s → Matrix (d × d) (d × d) ℂ) (spin : s → ℕ)
    (hH : ∀ i, (P i).IsHermitian) (hIdem : ∀ i, P i * P i = P i)
    (hbound : ∀ i, |(Racah.flatRacah N t (spin i) : ℝ)| ≤ 1)
    (hcover : ∀ x : d → ℂ, (∑ j, Complex.normSq (x j)) = 1 →
      ∑ i, P i *ᵥ squareVector x = squareVector x)
    (hRecoupling : ∀ x : d → ℂ, (∑ j, Complex.normSq (x j)) = 1 →
      ((1 / ((N : ℝ) + 1) : ℝ) : ℂ) • squareVector x +
          twoCopyObservable A (cutoffWeights N t rank) *ᵥ squareVector x =
        ∑ i, ((∑ l ∈ Finset.range t,
              (2 * (l : ℝ) + 1) * (racahCoefficient N (spin i) l : ℝ)) +
            cutoffWeight N t * ((2 * (t : ℝ) + 1) * (racahCoefficient N (spin i) t : ℝ)) : ℝ) •
          (P i *ᵥ squareVector x))
    (ρ : Matrix d d ℂ) (hpos : ρ.PosSemidef) (htrace : ρ.trace = 1) :
    multipolePower A (cutoffWeights N t rank) ρ ≤ (N : ℝ) / ((N : ℝ) + 1) := by
  have hb := multipolePower_density_from_sectors A (cutoffWeights N t rank)
    (cutoffWeights_nonneg N t rank) (1 / ((N : ℝ) + 1)) 1 P
    (fun i => (-1 : ℝ) ^ t * (Racah.flatRacah N t (spin i) : ℝ))
    hH hIdem (fun i => (signed_flatRacah_le_abs N t (spin i)).trans (hbound i)) hcover
    (fun x hx => by
      have h := hRecoupling x hx
      simp_rw [weighted_cutoff_identity] at h
      simpa only [RCLike.real_smul_eq_coe_smul (K := ℂ)] using h) ρ hpos htrace
  have hn : (N : ℝ) + 1 ≠ 0 := by positivity
  have ht : (N : ℝ) / ((N : ℝ) + 1) + 1 / ((N : ℝ) + 1) = 1 := by
    field_simp [hn]
  linarith only [hb, ht]

#print axioms trace_twoCopyObservable
#print axioms multipolePower_ensemble
#print axioms density_spectral_ensemble
#print axioms multipolePower_pure_from_sectors
#print axioms multipolePower_density_from_sectors
#print axioms multipolePower_density_equality_from_pure
#print axioms weighted_cutoff_density_from_racah

end CumulativeMultipoles.Physical

end

/-! ## Rank weights for the marginal purity measure -/

section

open scoped BigOperators

namespace CumulativeMultipoles.Purity

/-- The purity weights are the squared partial-trace rescaling factors. -/
def purityWeight (N t L : ℕ) : ℚ :=
  ((t.factorial : ℚ) / (N.factorial : ℚ)) ^ 2 *
    (((N - L).factorial : ℚ) * ((N + L + 1).factorial : ℚ)) /
    (((t - L).factorial : ℚ) * ((t + L + 1).factorial : ℚ))

private theorem factorial_pos (n : ℕ) : (0 : ℚ) < n.factorial := by
  exact_mod_cast Nat.factorial_pos n

private theorem factorial_ne_zero (n : ℕ) : (n.factorial : ℚ) ≠ 0 :=
  (factorial_pos n).ne'

theorem purityWeight_pos (N t L : ℕ) : 0 < purityWeight N t L := by
  unfold purityWeight
  exact div_pos
    (mul_pos (pow_pos (div_pos (factorial_pos _) (factorial_pos _)) 2)
      (mul_pos (factorial_pos _) (factorial_pos _)))
    (mul_pos (factorial_pos _) (factorial_pos _))

private theorem factorial_sub_succ {n L : ℕ} (h : L < n) :
    (n - L).factorial = (n - L) * (n - (L + 1)).factorial := by
  have hi : n - (L + 1) + 1 = n - L := by omega
  conv_lhs => rw [← hi, Nat.factorial_succ, hi]

/-- Successive purity weights differ by an explicit rational factor. -/
theorem purityWeight_step {N t L : ℕ} (htN : t ≤ N) (hLt : L < t) :
    purityWeight N t (L + 1) = purityWeight N t L *
      (((t : ℚ) - L) * ((N : ℚ) + L + 2)) /
      (((N : ℚ) - L) * ((t : ℚ) + L + 2)) := by
  have hLN : L < N := hLt.trans_le htN
  have hN : ((N : ℚ) - L) ≠ 0 := sub_ne_zero.mpr (by exact_mod_cast hLN.ne')
  have ht : ((t : ℚ) - L) ≠ 0 := sub_ne_zero.mpr (by exact_mod_cast hLt.ne')
  have hs : ∀ n : ℕ, (n + (L + 1) + 1).factorial =
      (n + L + 2) * (n + L + 1).factorial := by
    intro n
    rw [show n + (L + 1) + 1 = (n + L + 1) + 1 by omega, Nat.factorial_succ]
  unfold purityWeight
  rw [hs N, hs t, factorial_sub_succ hLN, factorial_sub_succ hLt]
  push_cast [Nat.cast_sub hLN.le, Nat.cast_sub hLt.le]
  field_simp [factorial_ne_zero, hN, ht]

/-- Purity weights strictly decrease through the retained ranks. -/
theorem purityWeight_strictDecrease {N t L : ℕ} (htN : t < N) (hLt : L < t) :
    purityWeight N t (L + 1) < purityWeight N t L := by
  rw [purityWeight_step htN.le hLt, mul_div_assoc]
  apply mul_lt_of_lt_one_right (purityWeight_pos N t L)
  have hN : (L : ℚ) < N := by exact_mod_cast hLt.trans htN
  have hdiff : (0 : ℚ) < (N : ℚ) - t := sub_pos.mpr (by exact_mod_cast htN)
  have hden : 0 < ((N : ℚ) - L) * ((t : ℚ) + L + 2) :=
    mul_pos (sub_pos.mpr hN) (by positivity)
  apply (div_lt_iff₀ hden).2
  rw [one_mul]
  nlinarith only [mul_pos hdiff (by positivity : 0 < 2 * ((L : ℚ) + 1))]

/-- The coherent power at one rank, in Hilbert–Schmidt normalization. -/
def coherentRankPower (N L : ℕ) : ℚ :=
  (2 * (L : ℚ) + 1) * (N.factorial : ℚ) ^ 2 /
    (((N - L).factorial : ℚ) * ((N + L + 1).factorial : ℚ))

/-- The partial trace maps coherent rank powers to those of the retained spin. -/
theorem purityWeight_mul_coherentRankPower (N t L : ℕ) :
    purityWeight N t L * coherentRankPower N L = coherentRankPower t L := by
  unfold purityWeight coherentRankPower
  field_simp [factorial_ne_zero]

private def extendedTail (N m : ℕ) : ℚ :=
  if m ≤ N then Racah.coherentTail N m else 0

private theorem coherentRankPower_eq_difference {N L : ℕ} (hL : L ≤ N) :
    coherentRankPower N L = extendedTail N L - extendedTail N (L + 1) := by
  unfold extendedTail
  rw [if_pos hL]
  by_cases h : L < N
  · rw [if_pos (Nat.succ_le_of_lt h), Racah.coherentTail_step N L h]
    unfold coherentRankPower Racah.coherentTail
    rw [Nat.factorial_succ (N + L)]
    push_cast
    field_simp [factorial_ne_zero]
    ring
  · have he : L = N := by omega
    subst L
    rw [if_neg (by omega)]
    unfold coherentRankPower Racah.coherentTail
    rw [Nat.factorial_succ (N + N), sub_zero]
    push_cast
    field_simp [factorial_ne_zero]
    ring

/-- The coherent truncated weighted power equals the traceless purity normalization. -/
theorem coherentPurityNormalization (N t : ℕ) :
    (∑ l ∈ Finset.range t, purityWeight N t (l + 1) * coherentRankPower N (l + 1)) =
      (t : ℚ) / ((t : ℚ) + 1) := by
  simp_rw [purityWeight_mul_coherentRankPower]
  calc
    _ = ∑ l ∈ Finset.range t, (extendedTail t (l + 1) - extendedTail t (l + 2)) := by
      apply Finset.sum_congr rfl
      intro l hl
      exact coherentRankPower_eq_difference (Nat.succ_le_of_lt (Finset.mem_range.mp hl))
    _ = extendedTail t 1 - extendedTail t (t + 1) := by
      simpa only [Nat.zero_add, Nat.add_assoc] using
        Racah.sum_range_first_difference (fun l => extendedTail t (l + 1)) t
    _ = _ := by
      unfold extendedTail
      rw [if_neg (by omega : ¬t + 1 ≤ t), sub_zero]
      by_cases ht : 1 ≤ t
      · rw [if_pos ht, Racah.coherentTail_step t 0 (by omega)]
        simp [Racah.coherentTail, pow_two, div_self (mul_ne_zero (factorial_ne_zero t)
          (factorial_ne_zero t))]
      · rw [if_neg ht, show t = 0 by omega]
        norm_num

/-- Given the traceless purity expansion, coherent normalization gives the usual
    total purity-based measure for the retained particles. -/
theorem normalizedPurityMeasure {N t : ℕ} (ht : 0 < t)
    (power : ℕ → ℝ) (purity : ℝ)
    (hexpanded : purity = 1 / ((t : ℝ) + 1) +
      ∑ l ∈ Finset.range t, (purityWeight N t (l + 1) : ℝ) * power (l + 1)) :
    1 - (∑ l ∈ Finset.range t, (purityWeight N t (l + 1) : ℝ) * power (l + 1)) /
      (∑ l ∈ Finset.range t, (purityWeight N t (l + 1) : ℝ) * coherentRankPower N (l + 1)) =
      ((t : ℝ) + 1) / (t : ℝ) * (1 - purity) := by
  have hnorm : (∑ l ∈ Finset.range t,
      (purityWeight N t (l + 1) : ℝ) * coherentRankPower N (l + 1)) =
        (t : ℝ) / ((t : ℝ) + 1) := by
    have h := congrArg (Rat.castHom ℝ) (coherentPurityNormalization N t)
    rw [map_sum] at h
    simpa using h
  rw [hnorm, hexpanded]
  have h0 : (t : ℝ) ≠ 0 := by exact_mod_cast ht.ne'
  have h1 : (t : ℝ) + 1 ≠ 0 := by positivity
  field_simp [h0, h1]
  ring

#print axioms purityWeight_strictDecrease
#print axioms normalizedPurityMeasure

end CumulativeMultipoles.Purity

end

/-! ## Unconditional Racah bounds at the lowest cutoffs -/

section

namespace CumulativeMultipoles.Racah

open scoped BigOperators

private theorem flatRacah_trim (N m J : ℕ) (hm : m ≤ N) :
    flatRacah N m J = ∑ k ∈ Finset.range (m+1),
      binomialArray k m * ((-1 : ℚ)^k * binomialArray k J / binomialArray k N) := by
  unfold flatRacah
  symm
  apply Finset.sum_subset (Finset.range_mono (Nat.succ_le_succ hm))
  intro k _ hkm
  have hk : m < k := by
    rw [Finset.mem_range] at hkm
    omega
  simp [binomialArray, Nat.choose_eq_zero_of_lt hk]

private theorem binomialArray_zero (n : ℕ) : binomialArray 0 n = 1 := by
  simp [binomialArray]

private theorem binomialArray_one (n : ℕ) :
    binomialArray 1 n = (n : ℚ) * ((n : ℚ)+1) := by
  simp [binomialArray, Nat.cast_add]

private theorem binomialArray_two (n : ℕ) :
    binomialArray 2 n =
      ((n : ℚ) * ((n : ℚ)+1)) * ((n : ℚ) * ((n : ℚ)+1)-2) / 4 := by
  unfold binomialArray
  rw [Nat.cast_choose_two ℚ n, Nat.cast_choose_two ℚ (n+2)]
  push_cast
  ring

/-- Closed form of the first cutoff's finite sum. -/
theorem flatRacah_one (N J : ℕ) (hN : 1 ≤ N) :
    flatRacah N 1 J =
      1 - 2 * ((J : ℚ) * ((J : ℚ)+1)) / ((N : ℚ) * ((N : ℚ)+1)) := by
  rw [flatRacah_trim N 1 J hN, Finset.sum_range_succ, Finset.sum_range_one]
  rw [binomialArray_zero, binomialArray_zero, binomialArray_zero,
    binomialArray_one, binomialArray_one, binomialArray_one]
  ring

/-- Closed form of the second cutoff's finite sum. -/
theorem flatRacah_two (N J : ℕ) (hN : 2 ≤ N) :
    flatRacah N 2 J =
      1 - 6 * ((J : ℚ) * ((J : ℚ)+1)) *
        (((N : ℚ) * ((N : ℚ)+1)) - ((J : ℚ) * ((J : ℚ)+1))) /
        (((N : ℚ) * ((N : ℚ)+1)) * (((N : ℚ) * ((N : ℚ)+1))-2)) := by
  rw [flatRacah_trim N 2 J hN, Finset.sum_range_succ, Finset.sum_range_succ,
    Finset.sum_range_one]
  norm_num [binomialArray_zero, binomialArray_one, binomialArray_two]
  have hn : (2 : ℚ) ≤ (N : ℚ) := by exact_mod_cast hN
  have hk : (6 : ℚ) ≤ (N : ℚ) * ((N : ℚ)+1) := by
    nlinarith only [hn, mul_nonneg (sub_nonneg.mpr hn)
      (by linarith only [hn] : (0 : ℚ) ≤ (N : ℚ) + 3)]
  have hk0 : (N : ℚ) ≠ 0 := by linarith only [hn]
  have hk1 : (N : ℚ) + 1 ≠ 0 := by linarith only [hn]
  have hk2 : (N : ℚ) * ((N : ℚ)+1) - 2 ≠ 0 := by linarith only [hk]
  field_simp [hk0, hk1, hk2]
  ring

private theorem casimir_le (N J : ℕ) (hJ : J ≤ N) :
    (J : ℚ) * ((J : ℚ)+1) ≤ (N : ℚ) * ((N : ℚ)+1) := by
  have hJN : (J : ℚ) ≤ (N : ℚ) := by exact_mod_cast hJ
  nlinarith only [mul_nonneg (sub_nonneg.mpr hJN)
    (by positivity : (0 : ℚ) ≤ (N : ℚ) + (J : ℚ) + 1)]

/-- The order-one finite-sum bound holds uniformly in N. -/
theorem abs_flatRacah_one_le_one (N J : ℕ) (hN : 1 ≤ N) (hJ : J ≤ N) :
    |flatRacah N 1 J| ≤ 1 := by
  have hn : (1 : ℚ) ≤ (N : ℚ) := by exact_mod_cast hN
  have hK : 0 < (N : ℚ) * ((N : ℚ)+1) :=
    mul_pos (by linarith only [hn]) (by positivity)
  have hB : 0 ≤ (J : ℚ) * ((J : ℚ)+1) := by positivity
  have hBK := casimir_le N J hJ
  rw [flatRacah_one N J hN, abs_le]
  constructor
  · have hb : 2 * ((J : ℚ) * ((J : ℚ)+1)) / ((N : ℚ) * ((N : ℚ)+1)) ≤ 2 :=
      (div_le_iff₀ hK).mpr (by linarith only [hBK])
    linarith only [hb]
  · have hb := div_nonneg (mul_nonneg (by norm_num : (0 : ℚ) ≤ 2) hB) hK.le
    linarith only [hb]

/-- At every proper order-two cutoff the finite sum obeys the required bound. -/
theorem abs_flatRacah_two_le_one (N J : ℕ) (hN : 3 ≤ N) (hJ : J ≤ N) :
    |flatRacah N 2 J| ≤ 1 := by
  have hn : (3 : ℚ) ≤ (N : ℚ) := by exact_mod_cast hN
  let K : ℚ := (N : ℚ) * ((N : ℚ)+1)
  let B : ℚ := (J : ℚ) * ((J : ℚ)+1)
  have hK : 12 ≤ K := by
    dsimp [K]
    nlinarith only [hn, mul_nonneg (sub_nonneg.mpr hn)
      (by linarith only [hn] : (0 : ℚ) ≤ (N : ℚ) + 4)]
  have hK0 : 0 < K := by linarith only [hK]
  have hK2 : 0 < K - 2 := by linarith only [hK]
  have hDen : 0 < K * (K-2) := mul_pos hK0 hK2
  have hB0 : 0 ≤ B := by dsimp [B]; positivity
  have hBK : B ≤ K := casimir_le N J hJ
  rw [flatRacah_two N J (by omega), abs_le]
  change -1 ≤ 1 - 6 * B * (K-B) / (K*(K-2)) ∧
    1 - 6 * B * (K-B) / (K*(K-2)) ≤ 1
  constructor
  · have hb : 6 * B * (K-B) / (K*(K-2)) ≤ 2 := by
      apply (div_le_iff₀ hDen).mpr
      nlinarith only [sq_nonneg (K-2*B),
        mul_nonneg hK0.le (by linarith only [hK] : 0 ≤ K-8)]
    linarith only [hb]
  · have hb := div_nonneg
      (mul_nonneg (mul_nonneg (by norm_num : (0 : ℚ) ≤ 6) hB0)
        (sub_nonneg.mpr hBK)) hDen.le
    linarith only [hb]

private theorem cast_choose_three (n : ℕ) :
    (n.choose 3 : ℚ) = (n : ℚ) * ((n : ℚ)-1) * ((n : ℚ)-2) / 6 := by
  induction n with
  | zero => norm_num
  | succ n ih =>
      rw [show (3 : ℕ) = 2+1 by rfl, Nat.choose_succ_succ, Nat.cast_add]
      rw [show Nat.succ 2 = 3 by rfl, ih, Nat.cast_choose_two ℚ]
      push_cast
      ring

private theorem binomialArray_three (n : ℕ) :
    binomialArray 3 n =
      ((n : ℚ) * ((n : ℚ)+1)) * ((n : ℚ) * ((n : ℚ)+1)-2) *
        ((n : ℚ) * ((n : ℚ)+1)-6) / 36 := by
  unfold binomialArray
  rw [cast_choose_three, cast_choose_three]
  push_cast
  ring

private theorem casimir_ge {N n : ℕ} (hN : n ≤ N) :
    (n : ℚ) * ((n : ℚ) + 1) ≤ (N : ℚ) * ((N : ℚ)+1) := casimir_le N n hN

private theorem flatRacah_three (N J : ℕ) (hN : 4 ≤ N) :
    let K : ℚ := N * ((N : ℚ)+1)
    let B : ℚ := J * ((J : ℚ)+1)
    flatRacah N 3 J = 1 - 12*B/K + 30*B*(B-2)/(K*(K-2)) -
       20*B*(B-2)*(B-6)/(K*(K-2)*(K-6)) := by
  dsimp only
  rw [flatRacah_trim N 3 J (by omega), Finset.sum_range_succ, Finset.sum_range_succ,
    Finset.sum_range_succ, Finset.sum_range_one]
  norm_num [binomialArray_zero, binomialArray_one, binomialArray_two, binomialArray_three]
  have hK : 20 ≤ (N : ℚ) * ((N : ℚ)+1) := by
    have h := casimir_ge hN
    norm_num at h
    exact h
  let K : ℚ := N * ((N : ℚ)+1)
  let B : ℚ := J * ((J : ℚ)+1)
  change 1 + 12 * (-B / K) +
    30 * (B * (B-2) / 4 / (K * (K-2) / 4)) +
    20 * (-(B * (B-2) * (B-6) / 36) / (K * (K-2) * (K-6) / 36)) =
    1 - 12*B/K + 30*B*(B-2)/(K*(K-2)) -
      20*B*(B-2)*(B-6)/(K*(K-2)*(K-6))
  have hk0 : K ≠ 0 := by linarith only [show 20 ≤ K from hK]
  have hk2 : K-2 ≠ 0 := by linarith only [show 20 ≤ K from hK]
  have hk6 : K-6 ≠ 0 := by linarith only [show 20 ≤ K from hK]
  field_simp [hk0, hk2, hk6]
  ring

/-- At every proper order-three cutoff the finite sum obeys the required bound. -/
theorem abs_flatRacah_three_le_one (N J : ℕ) (hN : 4 ≤ N) (hJ : J ≤ N) :
    |flatRacah N 3 J| ≤ 1 := by
  by_cases hN4 : N = 4
  · subst N
    interval_cases J <;> rw [flatRacah_three 4 _ (by decide)] <;> norm_num [abs_le]
  have hn : 5 ≤ N := by omega
  let K : ℚ := N * ((N : ℚ)+1)
  let B : ℚ := J * ((J : ℚ)+1)
  have hK : 30 ≤ K := by
    have h := casimir_ge hn
    norm_num at h
    exact h
  have hK0 : 0 < K := by linarith only [hK]
  have hK2 : 0 < K - 2 := by linarith only [hK]
  have hK6 : 0 < K - 6 := by linarith only [hK]
  have hDen : 0 < K * (K-2) * (K-6) := mul_pos (mul_pos hK0 hK2) hK6
  have hB0 : 0 ≤ B := by dsimp [B]; positivity
  have hBK : B ≤ K := casimir_le N J hJ
  let qMinus : ℚ := 10*B^2+(10-15*K)*B+6*K^2-18*K+12
  let qPlus : ℚ := 10*B^2+(10-5*K)*B+K^2-8*K+12
  have hqMinus : 0 ≤ qMinus := by
    dsimp [qMinus]
    have hn' : 0 ≤ K-28 := by linarith only [hK]
    nlinarith only [sq_nonneg (20*B+10-15*K), mul_nonneg hK0.le hn']
  have hqPlus : 0 ≤ qPlus := by
    dsimp [qPlus]
    have hn' : 0 ≤ 15*K-220 := by linarith only [hK]
    nlinarith only [sq_nonneg (20*B+10-5*K), mul_nonneg hK0.le hn']
  have hminus : 1 - flatRacah N 3 J = 2*B*qMinus / (K*(K-2)*(K-6)) := by
    rw [flatRacah_three N J hN]
    change 1 - (1 - 12*B/K + 30*B*(B-2)/(K*(K-2)) -
      20*B*(B-2)*(B-6)/(K*(K-2)*(K-6))) = 2*B*qMinus/(K*(K-2)*(K-6))
    dsimp only [qMinus]
    field_simp [hK0.ne', hK2.ne', hK6.ne']
    ring
  have hplus : 1 + flatRacah N 3 J = 2*(K-B)*qPlus / (K*(K-2)*(K-6)) := by
    rw [flatRacah_three N J hN]
    change 1 + (1 - 12*B/K + 30*B*(B-2)/(K*(K-2)) -
      20*B*(B-2)*(B-6)/(K*(K-2)*(K-6))) = 2*(K-B)*qPlus/(K*(K-2)*(K-6))
    dsimp only [qPlus]
    field_simp [hK0.ne', hK2.ne', hK6.ne']
    ring
  rw [abs_le]
  constructor
  · have hb : 0 ≤ 1 + flatRacah N 3 J := by
      rw [hplus]
      exact div_nonneg
        (mul_nonneg (mul_nonneg (by norm_num) (sub_nonneg.mpr hBK)) hqPlus) hDen.le
    linarith only [hb]
  · have hb : 0 ≤ 1 - flatRacah N 3 J := by
      rw [hminus]
      exact div_nonneg (mul_nonneg (mul_nonneg (by norm_num) hB0) hqMinus) hDen.le
    linarith only [hb]

#print axioms abs_flatRacah_three_le_one
#print axioms abs_flatRacah_one_le_one
#print axioms abs_flatRacah_two_le_one

end CumulativeMultipoles.Racah

end

/-! ## Bounded exact verification in the Lean kernel -/

section

namespace CumulativeMultipoles.Racah

set_option maxRecDepth 10000 in
set_option maxHeartbeats 0 in
/-- An exact bounded check of the flat Racah sum, including all endpoint cases.
This uses reduction inside the kernel and no native-code proof axiom. -/
theorem flatRacah_abs_le_one_through_sixteen :
    ∀ N : Fin 17, ∀ m J : Fin (N.val + 1), |flatRacah N m J| ≤ 1 := by
  decide +kernel

set_option maxRecDepth 10000 in
set_option maxHeartbeats 0 in
/-- Exact strictness on the interior of the same bounded grid. -/
theorem flatRacah_abs_lt_one_through_sixteen :
    ∀ N : Fin 17, ∀ m J : Fin N.val, 0 < m.val → 0 < J.val → |flatRacah N m J| < 1 := by
  decide +kernel

#print axioms flatRacah_abs_le_one_through_sixteen
#print axioms flatRacah_abs_lt_one_through_sixteen

end CumulativeMultipoles.Racah

end

/-! ## Combined scalar estimate at small parameters -/

section

namespace CumulativeMultipoles.Racah

/-- The uniform low-order proofs and the bounded grid supply the scalar
estimate whenever either of their parameter ranges applies. -/
theorem flatRacah_abs_le_one_of_small_parameters {N t J : ℕ}
    (ht : 1 ≤ t) (htN : t < N) (hJ : J ≤ N)
    (hsmall : t ≤ 3 ∨ N ≤ 16) :
    |flatRacah N t J| ≤ 1 := by
  rcases hsmall with ht3 | hN
  · have hcases : t = 1 ∨ t = 2 ∨ t = 3 := by omega
    rcases hcases with rfl | rfl | rfl
    · exact abs_flatRacah_one_le_one N J (by omega) hJ
    · exact abs_flatRacah_two_le_one N J (by omega) hJ
    · exact abs_flatRacah_three_le_one N J (by omega) hJ
  · exact flatRacah_abs_le_one_through_sixteen ⟨N, by omega⟩
      ⟨t, show t < N + 1 by omega⟩ ⟨J, show J < N + 1 by omega⟩

#print axioms flatRacah_abs_le_one_of_small_parameters

end CumulativeMultipoles.Racah

end
