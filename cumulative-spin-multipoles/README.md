# Coherent-state bounds for cumulative spin multipoles

Let $P_L(\rho)=\sum_{M=-L}^{L}|\operatorname{Tr}(T_{LM}^{\dagger}\rho)|^2$ and $C_{\le t}(\rho)=\sum_{L=1}^{t}P_L(\rho)$, using Hilbert–Schmidt orthonormal spin tensors. For spin $j=N/2$ and every proper order $1\le t<N$, the two bounds are

$$
C_{\le t}(\rho)\le \frac{N}{N+1}-\frac{(N!)^2}{(N-t-1)!(N+t+1)!},
\qquad
C_{\le t-1}(\rho)+\frac{N+t+1}{2t+1}P_t(\rho)\le\frac{N}{N+1}.
$$

Each bound is saturated exactly by the pure spin-coherent states. The proof also gives a sufficient criterion for general rank weights and recovers the purity-based anticoherence measure by using the squared partial-trace rescaling factors as weights. Coherent maximality of the unweighted sum was previously reported by [Björk et al.](https://doi.org/10.1103/PhysRevA.92.031801).

- [Combined proof](proof.pdf) and [LaTeX source](proof.tex). The strengthened result is Theorem 2, immediately after the original result.
- [Lean certificate](lean/CumulativeMultipoleMaximality.lean). One Lean source file, with the original spectral-gap argument followed by the weighted argument.
- [Exact-arithmetic verification program](verify_racah.py).

## Lean certificate

The certificate checks the binomial Racah cutoff identity, the original spectral-gap calculation, the weighted bound and its equality reduction, the rank-weight criterion, and the purity-weight identities. It proves the strict spin-$N-2$ gap at every proper cutoff and checks the Hessian characterization of coherent powers, the matrix identity for two-copy expectation values, and the lift from pure states to arbitrary density matrices.

The all-order finite-sum bound from the analytic proof and the physical SU(2) recoupling and projection identities are explicit hypotheses of the relevant Lean theorems. The scalar finite-sum estimate is proved unconditionally in Lean at cutoffs $t=1,2,3$ for every $N>t$. The complete finite grid through $N=16$ is also checked with kernel evaluation. The audited declarations use Lean's standard axioms `propext`, `Classical.choice`, and `Quot.sound`.

Use Lean 4.24.0 and the pinned Mathlib revision.

```sh
cd lean
lake update
lake exe cache get
lake build
```

## Exact-arithmetic verification

From this directory, compile the proof with LaTeX and run the independent checks with Python 3.8 or later. The program uses only the standard library.

```sh
pdflatex -halt-on-error proof.tex
pdflatex -halt-on-error proof.tex
python3 verify_racah.py --max-n 64
```

The program evaluates the factorial Wigner $6j$ formula with exact rational arithmetic. The default run checks 91,518 cutoff increments, 43,184 original spectral gaps, and 45,200 weighted cutoff eigenvalues through $N=64$, together with 814 residue identities through $N=12$. The analytic argument applies uniformly at every spin.
