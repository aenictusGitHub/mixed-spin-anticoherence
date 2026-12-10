"""Verify the supporting inequality near all three spin-5/2 contacts.

Run with Python 3, mpmath and NumPy, in the same directory as
verify_f2_contacts.py. All inequality decisions use outward intervals.
The polynomial coordinates are the real and imaginary displacements from
each contact in an affine chart with its largest support amplitude fixed at 1.
"""
from collections import defaultdict
from fractions import Fraction
from itertools import combinations, product

from mpmath import iv
import numpy as np

from verify_f2_contacts import CENTERS, ROOT_RADIUS, box, verify_global_witness_intervals, verify_stationary_contacts

I = iv.mpf
ROOTS = tuple(box(c, ROOT_RADIUS) for c in CENTERS)
KAPPA = iv.sqrt(11)/3
ELL = (iv.sqrt(99)/20, *ROOTS[4:])
# Centers used by the global checker's excluded boxes of radius 0.0139.
GLOBAL_CENTERS = {
    2: (-0.2749580381380418, -0.935434307333704, 0.23566826053061127),
    3: (-0.24565798149329368, 0.4038134697227333, -0.9407727516296805),
}
DIMENSION = 6
CONSTANT = (0,) * DIMENSION
IDENTITY_EXPONENTS = tuple(
    tuple(int(i == j) for i in range(DIMENSION)) for j in range(DIMENSION)
)
PAIR_INDICES = tuple(product(range(DIMENSION), repeat=2))


def polynomial_sum(*terms):
    result = defaultdict(lambda: 0)
    for term in terms:
        for exponent, coefficient in term.items():
            result[exponent] += coefficient
    return dict(result)


def polynomial_scale(scale, polynomial):
    return {exponent: scale*coefficient for exponent,coefficient in polynomial.items()}


def polynomial_product(left, right):
    result = defaultdict(lambda: 0)
    for u,a in left.items():
        for v,b in right.items():
            exponent = tuple(i+j for i,j in zip(u,v))
            result[exponent] += a*b
    return dict(result)


def derivative(polynomial, axis):
    result = {}
    for exponent,coefficient in polynomial.items():
        power = exponent[axis]
        if power:
            index = list(exponent)
            index[axis] -= 1
            result[tuple(index)] = power*coefficient
    return result


def complex_product(left, right):
    a,b = left
    c,d = right
    return (
        polynomial_sum(polynomial_product(a,c), polynomial_scale(-1,polynomial_product(b,d))),
        polynomial_sum(polynomial_product(a,d), polynomial_product(b,c)),
    )


def complex_sum(*terms):
    real,imag = zip(*terms)
    return polynomial_sum(*real),polynomial_sum(*imag)


def complex_scale(scale, value):
    return tuple(polynomial_scale(scale,p) for p in value)


def modulus_squared(value):
    return polynomial_sum(*(polynomial_product(p,p) for p in value))


def matrix_minor(matrix, rows, columns):
    if len(rows) == 1:
        return matrix[rows[0]][columns[0]]
    cofactors = []
    for i,column in enumerate(columns):
        subcolumns = columns[:i]+columns[i+1:]
        product = complex_product(matrix[rows[0]][column],
                                  matrix_minor(matrix, rows[1:], subcolumns))
        cofactors.append(complex_scale((-1)**i,product))
    return complex_sum(*cofactors)


def polynomials(chart, center):
    # h is the Dicke amplitude divided by the square root of the corresponding
    # binomial coefficient. The support coordinates are (cat, D5^1, D5^3, D5^4).
    support = []
    free_axes = iter(range(3))
    for k in range(4):
        if k == chart:
            support.append(({CONSTANT:1},{}))
        else:
            j = next(free_axes)
            support.append(({CONSTANT:center[j],IDENTITY_EXPONENTS[j]:1},
                            {IDENTITY_EXPONENTS[j+3]:1}))
    chart_norms = tuple(map(modulus_squared,support))
    n = polynomial_sum(*chart_norms)
    L = polynomial_sum(*(polynomial_scale(l,p) for l,p in zip(ELL,chart_norms)))
    a,b,c,d = [complex_scale(1/iv.sqrt(w),z)
               for w,z in zip((1+KAPPA**2,5,10,5),support)]
    h = (a,b,({},{}),c,d,complex_scale(KAPPA,a))
    matrix = [[complex_scale(iv.sqrt(r*s),h[i+j]) for j,s in enumerate((1,3,3,1))]
              for i,r in enumerate((1,2,1))]
    minors_2 = (matrix_minor(matrix,rows,cols)
                for rows in combinations(range(3),2)
                for cols in combinations(range(4),2))
    e2 = polynomial_sum(*(modulus_squared(m) for m in minors_2))
    p = polynomial_sum(e2,polynomial_scale(-1,polynomial_product(L,L)))
    minors_3 = [matrix_minor(matrix,(0,1,2),cols) for cols in combinations(range(4),3)]
    return p,n,L,minors_3


def orbit_center(z, sign, chart):
    # Signed fifth root, holomorphic locally around each real contact.
    radicand = sign*KAPPA/(z*z*(1-z))
    assert radicand > 0
    b = sign*radicand**(I(1)/5)
    x = [iv.sqrt(1+KAPPA*KAPPA), iv.sqrt(5)*b,
         -iv.sqrt(10)*z*b**3, -iv.sqrt(5)*z*z*b**4]
    t = (-2/z+1/(1-z))/5
    log_derivatives = (I(0), t, 1/z+3*t, 2/z+4*t)
    free_axes = [i for i in range(4) if i != chart]
    ratios = tuple(x[i]/x[chart] for i in free_axes)
    tangent = tuple((log_derivatives[i]-log_derivatives[chart])*r
                    for i,r in zip(free_axes,ratios))
    assert all(abs(q) < 1 for q in ratios)
    return ratios,tangent


def inner(a,b):
    return sum(x*y for x,y in zip(a,b))


def local_correction(p, minors, tangent):
    # At a real contact the derivatives in all imaginary directions vanish.
    # The rank-two curve is in the zero locus of every maximal minor. Exact
    # stationarity of p along that curve follows from the contact equations.
    jacobian = [[I(m[0].get(axis,0)) for m in minors] for axis in IDENTITY_EXPONENTS[:3]]
    gradient = [I(p.get(axis,0)) for axis in IDENTITY_EXPONENTS[:3]]
    def independence(pair):
        u,v = (jacobian[j] for j in pair)
        return inner(u,u)*inner(v,v)-inner(u,v)**2
    i,j = max(combinations(range(3),2),key=lambda inds:float(independence(inds).mid))
    omitted = next(k for k in range(3) if k not in (i,j))
    assert abs(tangent[omitted]) > 0
    u,v = jacobian[i],jacobian[j]
    a,b,d = inner(u,u),inner(u,v),inner(v,v)
    determinant = independence((i,j))
    assert determinant > 0
    h1 = -(d*gradient[i]-b*gradient[j])/(2*determinant)
    h2 = -(-b*gradient[i]+a*gradient[j])/(2*determinant)
    # This K solves Re(JK)=-grad(p)/2 along the two selected axes. The nonzero
    # omitted coordinate of the tangent then gives cancellation in that axis.
    return tuple(h1*q+h2*r for q,r in zip(u,v))


def exact_hessian_bounds(polynomial,radius):
    # Choose a rational preconditioner using a numerical Cholesky factor.
    # No positivity decision depends on that computation's accuracy.
    hessian_coeffs = {}
    for i,j in PAIR_INDICES:
        for exponent,coefficient in derivative(derivative(polynomial,i),j).items():
            if exponent not in hessian_coeffs:
                hessian_coeffs[exponent] = iv.zeros(DIMENSION)
            hessian_coeffs[exponent][i,j] = I(coefficient)
    constant_hessian = hessian_coeffs.pop(CONSTANT)
    h0 = np.array([[float(constant_hessian[i,j].mid) for j in range(DIMENSION)]
                   for i in range(DIMENSION)])
    approx = np.linalg.inv(np.linalg.cholesky(h0)).T
    W = iv.matrix([[I(f'{approx[i,j]:.12f}') for j in range(DIMENSION)]
                   for i in range(DIMENSION)])
    def frobenius(matrix):
        return iv.sqrt(sum(matrix[i,j]**2 for i,j in PAIR_INDICES))
    change = frobenius(W.T*constant_hessian*W-iv.eye(DIMENSION))
    for exponent,H in hessian_coeffs.items():
        change += frobenius(W.T*H*W)*radius**sum(exponent)
    # This proves W^T Hess(Q) W is positive definite, and thus also Hess(Q).
    assert change < 1
    return change


def interval_bounds(polynomial,radius,vanishes=False):
    base = I(0) if vanishes else I(polynomial.get(CONSTANT,0))
    dev = sum(abs(I(c))*radius**sum(e) for e,c in polynomial.items() if e != CONSTANT)
    return base+I([-1,1])*dev


def verify_cat_neighborhood():
    # In the a=1 chart, B,C,D denote moduli of normalized support amplitudes.
    # The quartic e2-L² has diagonal coefficients below. Its constant term
    # is exactly zero because L equals sqrt(e2) at the cat.
    a,b,c,d = ELL
    h0_squared = 1/(1+KAPPA*KAPPA)
    h0 = iv.sqrt(h0_squared)
    assert KAPPA**2*h0_squared-2*a*b > I('.088')
    assert (6*KAPPA**2+9)*h0_squared/10-2*a*c > I('.195')
    assert h0_squared-2*a*d > I('.157')
    assert I(6)/25-b*b > 0
    assert I(27)/100-c*c > -I('.025')
    assert I(6)/25-d*d > 0
    assert I(26)/50-2*b*c > 0
    assert I(21)/25-2*b*d > 0
    assert I(9)/50-2*c*d > -I('.140')

    # The off-diagonal terms are bounded in modulus by .200 B C²,
    # .563 C D² and .170 B C D, respectively.
    assert 6*KAPPA*h0/(10*iv.sqrt(5)) < I('.200')
    assert 12*KAPPA*h0/(5*iv.sqrt(10)) < I('.563')
    assert 4*h0/(5*iv.sqrt(10)) < I('.170')

    # On B,C,D <= r, C^4 <= r² C², C²D² <= r² D².
    # Apply AM-GM to BC and CD after bounding the other factor by r.
    r = Fraction(1,4)
    B = Fraction('.088') - r*(Fraction('.200')+Fraction('.170'))/2
    C = Fraction('.195') - r*r*Fraction('.025') - r*(Fraction('.563')+Fraction('.200')+Fraction('.170'))/2
    D = Fraction('.157') - r*r*Fraction('.140') - r*Fraction('.563')/2
    assert min(B,C,D) > 0
    print('Cat chart certified for all three moduli at most 1/4.')


def verify_contact_neighborhoods():
    verify_cat_neighborhood()
    for z,sign,chart,gamma in ((ROOTS[0],1,2,I('.3')),(ROOTS[1],-1,3,I(6))):
        center,tangent = orbit_center(z,sign,chart)
        for rigorously_enclosed, global_center in zip(center, GLOBAL_CENTERS[chart]):
            assert abs(rigorously_enclosed-I(global_center)) < I('2e-15')
        p,n,L,minors = polynomials(chart,center)
        K = local_correction(p,minors,tangent)
        e3 = polynomial_sum(*(modulus_squared(q) for q in minors))
        Q = polynomial_sum(p,*(polynomial_scale(2*c,q[0]) for c,q in zip(K,minors)),
                           polynomial_scale(gamma,e3))
        # Q has exact value and gradient zero at the contact by construction.
        # Positive Hessian puts it above zero throughout the affine cube.
        radius = I('.014')
        change = exact_hessian_bounds(Q,radius)
        norm_k = iv.sqrt(sum(q**2 for q in K))
        norm_m = iv.sqrt(sum(abs(interval_bounds(comp,radius,vanishes=True))**2
                             for minor in minors for comp in minor))
        budget = iv.sqrt(interval_bounds(polynomial_sum(n,polynomial_scale(2,L)),radius))
        # Cauchy-Schwarz then gives Q <= p+2 sqrt((n+2L)e3).
        # The latter being nonnegative is equivalent to F >= L.
        assert norm_k+gamma*norm_m/2 < budget
        print(f'Chart {chart} certified at radius .014, Hessian perturbation < {float(change.b):.6f}.')


if __name__ == '__main__':
    if not __debug__:
        raise RuntimeError('Run without -O so that all exact checks execute.')
    verify_global_witness_intervals(verify_stationary_contacts())
    verify_contact_neighborhoods()
