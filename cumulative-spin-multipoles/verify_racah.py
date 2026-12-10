#!/usr/bin/env python3
"""Check the cutoff identities against the factorial Wigner 6j formula."""

import argparse
from fractions import Fraction
from math import comb, factorial, prod


def equal_spin_6j(n, j_total, rank, fac):
    """Return {n/2 n/2 j_total; n/2 n/2 rank} as an exact rational."""
    prefactor = Fraction(
        fac[n - j_total] * fac[j_total] ** 2 * fac[n - rank] * fac[rank] ** 2,
        fac[n + j_total + 1] * fac[n + rank + 1],
    )
    first = n + max(j_total, rank)
    last = min(2 * n, n + j_total + rank)
    total = 0
    for z in range(first, last + 1):
        # The quotient is an integer because the denominator is a
        # product of factorials whose arguments sum to z.
        denominator = (
            fac[z - n - j_total] ** 2
            * fac[z - n - rank] ** 2
            * fac[2 * n - z]
            * fac[n + j_total + rank - z] ** 2
        )
        total += (-1) ** z * (fac[z + 1] // denominator)
    return prefactor * total


def binomial_factor(index, k):
    return comb(index, k) * comb(index + k, k)


def finite_sum(denominators, cutoff, j_total):
    return sum(
        (-1) ** k
        * Fraction(binomial_factor(cutoff, k) * binomial_factor(j_total, k), denominators[k])
        for k in range(min(cutoff, j_total) + 1)
    )


def residue_sum(n, d, e):
    """Constant coefficient as the sum of residues at zero and the negative poles."""
    total = Fraction(1)
    for k in range(1, d + 1):
        inner = prod(Fraction(a + k, a - k) for a in range(1, d + 1) if a != k)
        outer = prod(Fraction(b - k, b + k) for b in range(e + 1, n + 1))
        total -= 2 * inner * outer
    return total


def verify(max_n):
    fac = [factorial(i) for i in range(2 * max_n + 2)]
    checked_increments = 0
    checked_gaps = 0
    checked_residues = 0
    checked_weighted = 0
    for n in range(2, max_n + 1):
        beta = [Fraction(fac[n] ** 2, fac[n - m] * fac[n + m]) for m in range(n + 1)]
        denominators = [binomial_factor(n, k) for k in range(n + 1)]
        for j_total in range(n + 1):
            # The raw tail is the eigenvalue tail for H_t times the swap.
            # On the symmetric square it is the eigenvalue tail for H_t.
            phase = (-1) ** (n - j_total)
            tail = Fraction(1)
            for m in range(n + 1):
                f = finite_sum(denominators, m, j_total)
                assert abs(f) <= 1, ("finite sum", n, m, j_total)
                if 0 < m < n and 0 < j_total < n:
                    assert abs(f) < 1, ("strict finite sum", n, m, j_total)
                if n <= 12:
                    d, e = sorted((m, j_total))
                    assert f == residue_sum(n, d, e), ("residue", n, m, j_total)
                    checked_residues += 1
                if j_total == n:
                    assert tail == beta[m], ("coherent tail", n, m)
                if phase == 1 and j_total < n and m >= 2:
                    lower = beta[m] * Fraction(
                        6 * (n * (n + 1) - j_total * (j_total + 1)), n * n * (n - 1)
                    )
                    assert tail - beta[m] >= lower > 0, ("gap", n, m - 1, j_total)
                    if m == 2:
                        assert tail - beta[m] == lower, ("dipole gap", n, j_total)
                    checked_gaps += 1

                coefficient = equal_spin_6j(n, j_total, m, fac)
                next_tail = tail - (2 * m + 1) * coefficient
                if phase == 1 and 1 <= m < n:
                    weighted_eigenvalue = 1 - tail + (n + m + 1) * coefficient
                    assert weighted_eigenvalue == (-1) ** m * f, (
                        "weighted cutoff identity", n, m, j_total
                    )
                    assert weighted_eigenvalue <= 1, ("weighted upper bound", n, m, j_total)
                    if j_total == n:
                        assert weighted_eigenvalue == 1, ("weighted saturation", n, m)
                    if j_total == n - 2:
                        assert weighted_eigenvalue < 1, ("weighted strict sector", n, m)
                    checked_weighted += 1
                if m < n:
                    increment = next_tail / beta[m + 1] - tail / beta[m]
                    predicted = Fraction(2 * m + 1, n - m) / beta[m] * (1 - phase * (-1) ** m * f)
                    assert increment == predicted, ("increment", n, m, j_total)
                    checked_increments += 1
                tail = next_tail
            assert tail == 0, ("full tail", n, j_total)

    print(
        f"N <= {max_n}: {checked_increments:,} cutoff increments, "
        f"{checked_gaps:,} spectral gaps, {checked_weighted:,} weighted cutoffs, "
        f"and {checked_residues:,} residue identities verified."
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--max-n", type=int, default=64)
    args = parser.parse_args()
    if args.max_n < 2:
        parser.error("--max-n must be at least 2")
    verify(args.max_n)
