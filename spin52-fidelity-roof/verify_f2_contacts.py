"""Isolate the seven-variable contact system by an outward-interval contraction."""
from itertools import combinations
from math import comb, inf, nextafter
from mpmath import iv, mp

iv.dps = 70
mp.dps = 75
I = iv.mpf
ONE = I(1)
ZERO = I(0)
CENTERS = (
    '0.14694691733180599776616409801772097631887037462846569',
    '1.37173937356338525415086823584706590427000306766861236',
    '0.54768327264605636435905135542819589563280546859048647',
    '0.14373656688953417033865895348974853721967421393312672',
    '0.46339396792509635165670998490565948908295764562414682',
    '0.54192089856922369644657890557768209647002796942043788',
    '0.29426851187166896975161818764341119358263158141981059',
)
ROOT_RADIUS = '1e-32'
C = [[iv.sqrt(ONE*comb(2,i)*comb(3,j)/comb(5,i+j)) for j in range(4)]
     for i in range(3)]


def box(center, radius):
    """Interval containing the exact decimal center plus or minus radius."""
    return I(center) + I([-1,1])*I(radius)


def mul_derivatives(a, b):
    return (a[0]*b[0], a[1]*b[0]+a[0]*b[1],
            a[2]*b[0]+2*a[1]*b[1]+a[0]*b[2])


def seed_derivatives(z, sign):
    """Real rank-two chart x=(1,B(z),C(z),D(z)) and its derivatives."""
    radicand = sign*iv.sqrt(11)/(3*z*z*(1-z))
    assert radicand > 0
    b = sign*radicand**(ONE/5)
    t = (-2/z+1/(1-z))/5
    t_prime = (2/z**2+1/(1-z)**2)/5
    triples = [(ONE,ZERO,ZERO)]
    for coeff, zp, bp in ((iv.sqrt(5),0,1),(-iv.sqrt(10),1,3),(-iv.sqrt(5),2,4)):
        x = 3/iv.sqrt(20)*coeff*z**zp*b**bp
        log_diff = zp/z+bp*t
        log_diff_prime = -zp/z**2+bp*t_prime
        triples.append((x, x*log_diff, x*(log_diff**2+log_diff_prime)))
    return triples


def minors_derivatives(x):
    a,b,c,d=x
    g = [tuple(3*t/iv.sqrt(20) for t in a),b,(ZERO,ZERO,ZERO),c,d,
         tuple(iv.sqrt(11)*t/iv.sqrt(20) for t in a)]
    M = [[tuple(C[i][j]*t for t in g[i+j]) for j in range(4)] for i in range(3)]
    for i,j in combinations(range(3),2):
        for k,l in combinations(range(4),2):
            u = mul_derivatives(M[i][k],M[j][l])
            v = mul_derivatives(M[i][l],M[j][k])
            yield tuple(p-q for p,q in zip(u,v))


def square_jet(s):
    x,x1,x2=s
    return x*x, 2*x*x1, 2*(x1*x1+x*x2)


def sum_jets(jets):
    return tuple(map(sum,zip(*jets)))


def quotient_jet(a, b):
    q = a[0]/b[0]
    q1 = (a[1]-q*b[1])/b[0]
    q2 = (a[2]-2*q1*b[1]-q*b[2])/b[0]
    return q,q1,q2


def roof_jets(z, sign):
    x = seed_derivatives(z,sign)
    x_sq = list(map(square_jet,x))
    norm = sum_jets(x_sq)
    p = tuple(quotient_jet(a,norm) for a in x_sq)
    e2,e21,e22 = sum_jets(map(square_jet,minors_derivatives(x)))
    h = iv.sqrt(e2)
    h1 = e21/(2*h)
    h2 = (e22-2*h1*h1)/(2*h)
    return p,quotient_jet((h,h1,h2),norm)


def contact_equations_and_jacobian(x):
    z1,z2,w1,w2,*ell = x
    ell.insert(0,iv.sqrt(99)/20)
    p1,h1 = roof_jets(z1,1)
    p2,h2 = roof_jets(z2,-1)
    equations = []
    jacobian = []
    for i,target in enumerate((ONE/4,ONE/3,ONE/12),1):
        a,ap,_ = p1[i]
        b,bp,_ = p2[i]
        equations.append(w1*a+w2*b-target)
        jacobian.append([w1*ap,w2*bp,a,b,ZERO,ZERO,ZERO])
    for order in range(2):
        for j,(p,h) in enumerate(((p1,h1),(p2,h2))):
            def gap(k):
                return h[k]-sum(a[k]*e for a,e in zip(p,ell))
            equations.append(gap(order))
            derivatives = [ZERO,ZERO,ZERO,ZERO]+[-a[order] for a in p[1:]]
            derivatives[j] = gap(order+1)
            jacobian.append(derivatives)
    return iv.matrix(equations),iv.matrix(jacobian)


def verify_stationary_contacts():
    center = tuple(map(I,CENTERS))
    cube = tuple(box(c,ROOT_RADIUS) for c in CENTERS)
    residual,j0 = contact_equations_and_jacobian(center)
    _,j_cube = contact_equations_and_jacobian(cube)
    # The decimal entries of A are fixed. Its accuracy as an inverse is checked
    # by the contraction bound, independently of the inversion method here.
    rational_A = mp.inverse(mp.matrix([[mp.mpf(j0[j,k].mid) for k in range(7)]
                                       for j in range(7)]))
    A = iv.matrix([[I(mp.nstr(rational_A[j,k],60)) for k in range(7)]
                   for j in range(7)])
    displacement = A*residual
    jacobian = iv.eye(7)-A*j_cube
    assert all(abs(q) < I(ROOT_RADIUS)/2 for q in displacement)
    assert all(sum(abs(jacobian[j,k]) for k in range(7)) < ONE/2
               for j in range(7))
    # The map x ↦ x-Af(x) takes the closed cube to itself and contracts.
    # Its fixed point is a zero of f because the matrix AJ is invertible.
    _,_,w1,w2,*ell = cube
    assert w1>0 and w2>0 and 1-w1-w2>0
    cost = iv.sqrt(99)/60+ell[0]/4+ell[1]/3+ell[2]/12
    assert I('0.4868424070114243933314186172227') < cost
    assert cost < I('0.4868424070114243933314186172229')
    print('Unique stationary solution in the radius',ROOT_RADIUS,'cube.')
    print('Candidate roof value:',cost)
    return tuple([iv.sqrt(99)/20]+ell)


def verify_global_witness_intervals(ell):
    """Check that the verifier's binary64 brackets enclose the exact witness."""
    centers = (0.46339396792509635,0.54192089856922370,0.29426851187166897)
    for exact_value,center in zip(ell[1:],centers):
        assert I(nextafter(center,-inf)) < exact_value < I(nextafter(center,inf))
    print('Global verifier binary64 witness brackets enclose the exact witness.')


if __name__ == '__main__':
    if not __debug__:
        raise RuntimeError('Run without -O so that the certificate assertions execute.')
    verify_global_witness_intervals(verify_stationary_contacts())
