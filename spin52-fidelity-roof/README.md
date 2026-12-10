# Second-order fidelity roof of the spin-5/2 rank-four state

The exact value is the isolated algebraic number specified below. Its value rounded to 31 decimal places is `0.4868424070114243933314186172228`.

## State and pure-state cost

Write $D_k$ for the normalized five-qubit Dicke state with $k$ excitations.
Use the orthonormal support basis

```math
\left(\frac{3D_0+\sqrt{11}D_5}{\sqrt{20}},D_1,D_3,D_4\right).
```

The density matrix is diagonal in this basis with populations
`(1/3, 1/4, 1/3, 1/12)`. For support amplitudes $x=(a,b,c,d)$, let
$M(x)$ be the $3\times4$ Schmidt matrix across the two-versus-three
symmetric-qubit cut. If $v$ is the corresponding Dicke vector, then

```math
M_{ij}=\sqrt{\binom2i\binom3j/\binom5{i+j}}\,v_{i+j},
\qquad
v=\left(3a/\sqrt{20},b,0,c,d,\sqrt{11}a/\sqrt{20}\right).
```

If $s_i$ are the singular values of $M$, the homogeneous pure-state cost is
$F=\sum_{i<j}s_i s_j$. Write $n=\|x\|^2$, let $e_2$ be the squared
norm of the vector of all two-row minors, and let $m$ be the vector of the
four maximal minors. The elementary symmetric polynomial identity

```math
F^2=e_2+2\sqrt{n+2F}\,\|m\|_2
```

supplies the global witness test. For a positive diagonal witness
$L=\sum_i\ell_i|x_i|^2$, the inequality $F\ge L$ is equivalent to

```math
L^2-e_2\le 2\sqrt{n+2L}\,\|m\|_2 .
```

Indeed $(s^2-e_2)/\sqrt{n+2s}$ is nondecreasing for $s\ge0$, with
derivative $(2ns+3s^2+e_2)/(n+2s)^{3/2}$.

## Exact specification and attaining ensemble

Let $p(z)$ be the vector of support populations of the normalized seed
proportional to

```math
v(z)=\left(1,\sqrt5 u,0,-\sqrt{10}zu^3,-\sqrt5 z^2u^4,k\right),
\qquad k=\sqrt{11}/3,\qquad u^5=\frac{k}{z^2(1-z)}.
```

Use the real fifth root for real $z$. The scaled Dicke amplitudes
$h_i=v_i/\sqrt{\binom5i}$ obey $h_{i+2}=zu h_{i+1}-zu^2h_i$ for
$0\le i\le3$. Thus the Schmidt matrix has rank at most two and the normalized
cost $g(z)$ is $\sqrt{e_2(v(z))}/\|v(z)\|^2$, with the minors evaluated
on the unnormalized seed.

Set $\ell_0=\sqrt{99}/20$. Determine the seven real numbers
$(z_-,z_+,w_-,w_+,\ell_1,\ell_2,\ell_3)$ by

```math
\begin{aligned}
 w_-p_i(z_-)+w_+p_i(z_+)&=p_i^*, && i=1,2,3,\\
 g(z_\pm)-\ell\cdot p(z_\pm)&=0,\\
 \frac{d}{dz}\bigl(g(z)-\ell\cdot p(z)\bigr)\bigg|_{z=z_\pm}&=0,
\end{aligned}
```

where $p^*=(1/3,1/4,1/3,1/12)$. The isolating cube and the contraction check
for this system are in the Python certificate. The solution is near

| Quantity | Approximate value |
|---|---:|
| $z_-$ | 0.146946917331806 |
| $z_+$ | 1.371739373563385 |
| $w_-$ | 0.547683272646056 |
| $w_+$ | 0.143736566889534 |
| $\ell_1$ | 0.463393967925096 |
| $\ell_2$ | 0.541920898569224 |
| $\ell_3$ | 0.294268511871669 |

Take the five equally spaced rotations about $z$ of each of the two seeds,
with total weights $w_-$ and $w_+$. Add the cat basis state with weight
$1-w_--w_+$. The $C_5$ rotation average cancels the support coherences
since the excitation residues are $0,1,3,4$. The population equations then
give exactly the stated density matrix. All three weights are positive.
The contact equations and the cat's cost give this ensemble the average
$\ell\cdot p^*$.

## Global lower certificate

The certificate checks $F\ge L$ on the full complex support. For the
complement of the three contact neighborhoods, it covers the support by
setting a largest-modulus amplitude to one. In each chart the other three
complex amplitudes have modulus at most one. Rotations by $2\pi/5$ and
complex conjugation allow the first free amplitude to lie in the sector
with argument in $[0,\pi/5]$. The interval search bisects enclosing
Cartesian boxes and proves the witness inequality with either its
squared polynomial form or a projection on the vector of maximal minors.

At the two noncat contacts the code checks a smooth local lower bound for
$e_2-L^2+2\sqrt{n+2L}\,\|m\|_2$. It uses the polynomial

```math
Q(x)=e_2-L^2+2\mathrm{Re}(K^*m)+\gamma\|m\|_2^2,
```

where $K$ cancels the gradient at the contact and the minor-norm
budget ensures $Q$ is a lower bound. On a certified cube about the
contact, $Q$ has positive-definite Hessian and vanishes to first order
at the contact. At the cat contact a direct lower bound on
$e_2-L^2$ suffices. The exact local certificates cover every box skipped
by the global verifier.

Averaging the witness over an arbitrary decomposition gives the lower
bound $\ell\cdot p^*$, and the explicit ensemble attains it. Therefore

```math
f_2=\frac{\sqrt{99}}{60}+\frac{\ell_1}{4}
       +\frac{\ell_2}{3}+\frac{\ell_3}{12}.
```

For order three the complementary-cut identity gives
`(2/3)*f2 = 0.3245616046742829288876124114819…`.

## Replay the certificate

The Python checks require Python 3.9 or newer, mpmath and NumPy. The global
check uses a C++20 compiler and IEEE 754 binary64 with round-to-nearest and
gradual underflow. Compile without fast-math optimizations or contraction.

```sh
python3 verify_f2_local.py
c++ -std=c++20 -O3 -ffp-contract=off -fno-fast-math verify_f2_global.cpp -o verify_f2_global
./verify_f2_global
```

The Python command checks the exact contact system, the link between the
root enclosure and the C++ constants, and the three local neighborhoods.
The C++ command checks the complementary domain. The full replay certifies
all four charts.
