/*
Global interval certificate for the spin-5/2, t=2 fidelity roof.

Build and run:
  c++ -std=c++20 -O3 -ffp-contract=off -fno-fast-math verify_f2_global.cpp -o verify_f2_global
  ./verify_f2_global

Write L = sum_i ell_i |z_i|², n = ||z||², and e2, e3 for the elementary
symmetric polynomials of the squared Schmidt singular values. The test
q = L²-e2 <= 0 or q² <= 4*e3*(n+2L) suffices for F >= L, by monotonicity of
(x²-e2)/sqrt(n+2x) for x >= 0. The polynomial e3 is the sum of squared cubic
minors, so the centered Taylor test is a second sufficient condition.

This global replay takes the ell enclosure from the stationary-contact
certificate, whose root box has radius 1e-32. It requires the companion
local proof of F >= L on the cat chart a=1 with |b|,|c|,|d| <= 1/4 and
the two contact charts c=1 and d=1 with radius at least 0.014 in each
real and imaginary coordinate around the exact contacts. The centers below
agree within 2e-15, so the slightly smaller 0.0139 boxes are contained in
those local regions. The global search certifies the remaining domain.

Use IEEE 754 binary64, round-to-nearest, and gradual underflow. Do not
enable fast math, floating-point reassociation, or contraction.
*/
#include <algorithm>
#include <array>
#include <bit>
#include <cfenv>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <limits>

namespace {

using Binary64 = std::numeric_limits<double>;
static_assert(Binary64::is_iec559 && Binary64::digits == 53);
static_assert(sizeof(double) == sizeof(std::uint64_t));

double down(double x) {
    if (x == 0) return -Binary64::denorm_min();
    const auto bits = std::bit_cast<std::uint64_t>(x);
    return std::bit_cast<double>(x > 0 ? bits - 1 : bits + 1);
}

double up(double x) {
    if (x == 0) return Binary64::denorm_min();
    const auto bits = std::bit_cast<std::uint64_t>(x);
    return std::bit_cast<double>(x > 0 ? bits + 1 : bits - 1);
}

struct Interval {
    double lo;
    double hi;

    Interval(double x = 0): lo(x), hi(x) {}
    Interval(double l, double h): lo(l), hi(h) {}
};

Interval operator+(Interval a, Interval b) { return {down(a.lo + b.lo), up(a.hi + b.hi)}; }
Interval operator-(Interval a, Interval b) { return {down(a.lo - b.hi), up(a.hi - b.lo)}; }
Interval operator*(Interval a, Interval b) {
    const auto [low, high] = std::minmax(
        {a.lo * b.lo, a.lo * b.hi, a.hi * b.lo, a.hi * b.hi});
    return {down(low), up(high)};
}

Interval square(Interval a) {
    const double x = a.lo * a.lo;
    const double y = a.hi * a.hi;
    return {a.lo <= 0 && a.hi >= 0 ? 0 : down(std::min(x, y)), up(std::max(x, y))};
}

Interval root(Interval a) {
    return {down(std::sqrt(std::max(a.lo, 0.0))), up(std::sqrt(a.hi))};
}

Interval enclose(double x) { return {down(x), up(x)}; }
Interval rat(int n, int d) { return enclose(double(n) / d); }
Interval root(int n) { return root(Interval(n)); }

// First-order interval automatic differentiation for the centered Taylor test.
struct FirstOrder {
    Interval value;
    std::array<Interval, 6> derivative{};

    FirstOrder(Interval x = 0): value(x) {}
    FirstOrder(Interval x, int axis): value(x) { derivative[axis] = 1; }
};

FirstOrder operator+(const FirstOrder& a, const FirstOrder& b) {
    FirstOrder result(a.value + b.value);
    for (int j = 0; j < 6; ++j) result.derivative[j] = a.derivative[j] + b.derivative[j];
    return result;
}

FirstOrder operator-(const FirstOrder& a, const FirstOrder& b) {
    FirstOrder result(a.value - b.value);
    for (int j = 0; j < 6; ++j) result.derivative[j] = a.derivative[j] - b.derivative[j];
    return result;
}

FirstOrder operator*(const FirstOrder& a, const FirstOrder& b) {
    FirstOrder result(a.value * b.value);
    for (int j = 0; j < 6; ++j) {
        result.derivative[j] = a.value * b.derivative[j] + b.value * a.derivative[j];
    }
    return result;
}

FirstOrder operator*(Interval a, const FirstOrder& b) {
    FirstOrder result(a * b.value);
    for (int j = 0; j < 6; ++j) result.derivative[j] = a * b.derivative[j];
    return result;
}

FirstOrder square(const FirstOrder& a) {
    FirstOrder result(square(a.value));
    const Interval twice = Interval(2) * a.value;
    for (int j = 0; j < 6; ++j) result.derivative[j] = twice * a.derivative[j];
    return result;
}

template<class T> struct Complex {
    T real;
    T imag;
};

template<class T> Complex<T> operator+(Complex<T> a, Complex<T> b) {
    return {a.real + b.real, a.imag + b.imag};
}

template<class T> Complex<T> operator-(Complex<T> a, Complex<T> b) {
    return {a.real - b.real, a.imag - b.imag};
}

template<class T> Complex<T> operator*(Complex<T> a, Complex<T> b) {
    return {a.real * b.real - a.imag * b.imag, a.real * b.imag + a.imag * b.real};
}

template<class T> Complex<T> operator*(Interval a, Complex<T> b) {
    return {a * b.real, a * b.imag};
}

template<class T> Complex<T> square(Complex<T> a) {
    return {square(a.real) - square(a.imag), Interval(2) * a.real * a.imag};
}

template<class T> T norm(Complex<T> a) {
    return square(a.real) + square(a.imag);
}

template<class T> T inner(Complex<T> a, Complex<T> b) {
    return a.real * b.real + a.imag * b.imag;
}

constexpr std::array<int, 4> excitations{0, 1, 3, 4};
constexpr int max_depth = 126;
using Box = std::array<Interval, 6>;

const Interval ell[4] = {
    rat(1, 20) * root(99),
    enclose(0.46339396792509635),
    enclose(0.54192089856922370),
    enclose(0.29426851187166897)
};

const Interval e2_population[4][4]{
    {rat(99, 400), rat(11, 20), rat(147, 200), rat(9, 20)},
    {0, rat(6, 25), rat(13, 25), rat(21, 25)},
    {0, 0, rat(27, 100), rat(9, 50)},
    {0, 0, 0, rat(6, 25)}
};
Interval q_population[4][4];

const Interval q_phase[3] = {rat(3, 25) * root(22), rat(3, 50) * root(11), rat(3, 25) * root(2)};

const Interval minor_coeff[4][3]{
    {rat(9, 100) * root(10), rat(3, 25) * root(10), 0},
    {rat(1, 50) * root(330), rat(3, 50) * root(15), rat(1, 50) * root(30)},
    {rat(3, 100) * root(165), rat(3, 50) * root(30), rat(1, 25) * root(15)},
    {rat(3, 50) * root(55), rat(3, 25) * root(10), rat(3, 50) * root(5)}
};

const Interval tan_pi_5 = root(Interval(5) - Interval(2) * root(5));
const Complex<Interval> zeta{rat(1, 4) * (root(5) - Interval(1)),
                             rat(1, 4) * root(Interval(10) + Interval(2) * root(5))};
const Complex<Interval> rotation[5]{{1, 0}, zeta, zeta * zeta, zeta * zeta * zeta,
                                    zeta * zeta * zeta * zeta};

template<class T> std::array<Complex<T>, 4> chart_amplitudes(const std::array<T, 6>& box, int pivot) {
    std::array<Complex<T>, 4> z;
    int k = 0;
    for (int j = 0; j < 4; ++j) {
        if (j == pivot) {
            z[j] = {T(Interval(1)), T()};
        } else {
            z[j] = {box[k], box[k + 1]};
            k += 2;
        }
    }
    return z;
}

template<class T> std::array<T, 4> populations(const std::array<Complex<T>, 4>& z, int pivot) {
    std::array<T, 4> p;
    for (int j = 0; j < 4; ++j) p[j] = j == pivot ? T(Interval(1)) : norm(z[j]);
    return p;
}

template<class T> T q_polynomial(const std::array<Complex<T>, 4>& z, const std::array<T, 4>& p) {
    const auto [a, b, c, d] = z;
    T q = q_phase[0] * inner(square(d), a * c)
        + q_phase[1] * inner(square(c), a * b)
        + q_phase[2] * inner(b * c, a * d);
    for (int i = 0; i < 4; ++i) {
        q = q + q_population[i][i] * square(p[i]);
        for (int j = i + 1; j < 4; ++j) q = q + q_population[i][j] * p[i] * p[j];
    }
    return q;
}

template<class T> T norm_plus_twice_witness(const std::array<T, 4>& p) {
    T n;
    for (int i = 0; i < 4; ++i) n = n + (Interval(1) + Interval(2) * ell[i]) * p[i];
    return n;
}

template<class T> std::array<Complex<T>, 4> cubic_minors(const std::array<Complex<T>, 4>& z) {
    const auto [a, b, c, d] = z;
    const auto aa = square(a), bb = square(b), cc = square(c), dd = square(d);
    const auto& m = minor_coeff;
    return {
        m[0][0] * (a * cc) + m[0][1] * (bb * d),
        m[1][0] * (a * bb) + m[1][1] * (a * c * d) - m[1][2] * (b * cc),
        m[2][0] * (aa * c) - m[2][1] * (a * dd) + m[2][2] * (b * c * d),
        m[3][0] * (a * b * c) - m[3][1] * (b * dd) - m[3][2] * (cc * c)
    };
}

template<class T> T e3_polynomial(const std::array<Complex<T>, 4>& m) {
    return norm(m[0]) + norm(m[1]) + norm(m[2]) + norm(m[3]);
}

struct Contact {
    std::array<double, 3> center;
    std::array<Interval, 4> projection;
    double projection_norm_bound;
    int gamma;
};

const Contact contacts[2]{
    {{-0.2749580381380418, -0.935434307333704, 0.23566826053061127},
     {-0.23045825, 0.04288878, 0.07150438, -0.11420252}, 0.271, 0},
    {{-0.24565798149329368, 0.4038134697227333, -0.9407727516296805},
     {-0.30232578, 0.10282590, 0.04768030, 0.45527936}, 0.559, 8}
};

template<class T> T projected_polynomial(const std::array<T, 6>& box, int pivot,
                                          const Contact& contact, T& e3, T& n2L) {
    const auto z = chart_amplitudes(box, pivot);
    const auto p = populations(z, pivot);
    const auto m = cubic_minors(z);
    e3 = e3_polynomial(m);
    n2L = norm_plus_twice_witness(p);
    T projection;
    for (int j = 0; j < 4; ++j) projection = projection + contact.projection[j] * m[j].real;
    return q_polynomial(z, p) - Interval(2) * projection - Interval(contact.gamma) * e3;
}

// For q=L²-e₂ and v a real four-vector, Cauchy–Schwarz bounds
// 2<v,Re(m)> + gamma*e₃ by 2*sqrt(e₃*(n+2L)) whenever
// ||v|| + gamma*sqrt(e₃)/2 <= sqrt(n+2L).
bool projected_interval_test(const Box& box, int pivot, const Contact& contact) {
    std::array<FirstOrder, 6> variables;
    Box midpoint;
    for (int k = 0; k < 6; ++k) {
        variables[k] = FirstOrder(box[k], k);
        midpoint[k] = (box[k].lo + box[k].hi) * 0.5;
    }
    FirstOrder e3, n2L;
    const auto P = projected_polynomial(variables, pivot, contact, e3, n2L);
    const auto bound = Interval(contact.projection_norm_bound)
                     + Interval(contact.gamma * 0.5) * root(e3.value);
    if (square(bound).hi > n2L.value.lo) return false;

    Interval unused_e3, unused_n2L;
    Interval upper = projected_polynomial(midpoint, pivot, contact, unused_e3, unused_n2L);
    for (int k = 0; k < 6; ++k) upper = upper + (box[k] - midpoint[k]) * P.derivative[k];
    return upper.hi <= 0;
}

bool contact_interval_test(const Box& box, int pivot) {
    if (pivot < 2 || box[0].hi - box[0].lo > 0.04) return false;
    const auto& contact = contacts[pivot - 2];
    for (int r = 0; r < 5; ++r) {
        Box rotated;
        bool near_contact = true;
        bool inside_contact = true;
        for (int k = 0; k < 4; ++k) {
            if (k == pivot) continue;
            const int j = k - (k > pivot ? 1 : 0);
            const int power = (5 + excitations[k] - excitations[pivot]) * r % 5;
            const Complex<Interval> z{box[2*j], box[2*j + 1]};
            const auto v = rotation[power] * z;
            rotated[2*j] = v.real;
            rotated[2*j + 1] = v.imag;
            const double center = contact.center[j];
            if (v.real.lo > center + 0.06 || v.real.hi < center - 0.06 ||
                v.imag.lo > 0.06 || v.imag.hi < -0.06) {
                near_contact = false;
                break;
            }
            constexpr double certified_radius = 0.0139;
            inside_contact = inside_contact
                && v.real.lo >= up(center - certified_radius)
                && v.real.hi <= down(center + certified_radius)
                && v.imag.lo >= -certified_radius && v.imag.hi <= certified_radius;
        }
        if (near_contact && (inside_contact || projected_interval_test(rotated, pivot, contact))) {
            return true;
        }
    }
    return false;
}

bool passes(const Box& box, int pivot) {
    if ((box[1] - tan_pi_5 * box[0]).lo > 0) return true;
    const auto z = chart_amplitudes(box, pivot);
    auto p = populations(z, pivot);
    for (auto& x : p) {
        if (x.lo > 1) return true;
        x.lo = std::max(x.lo, 0.0);
        x.hi = std::min(x.hi, 1.0);
    }
    if (pivot == 0 && std::max({p[1].hi, p[2].hi, p[3].hi}) <= 1 / 16.0) return true;
    const auto q = q_polynomial(z, p);
    if (q.hi <= 0) return true;
    const auto e3 = e3_polynomial(cubic_minors(z));
    const auto rhs = 4 * e3 * norm_plus_twice_witness(p);
    return rhs.lo >= up(q.hi * q.hi) || contact_interval_test(box, pivot);
}

struct Counts {
    std::uint64_t boxes = 0;
    int deepest = 0;
};

bool certify(const Box& box, int pivot, int depth, Counts& counts) {
    ++counts.boxes;
    counts.deepest = std::max(counts.deepest, depth);
    if (passes(box, pivot)) return true;
    if (depth == max_depth) {
        std::fprintf(stderr, "Unresolved chart %d, depth %d\n", pivot, depth);
        for (const auto& x : box) std::fprintf(stderr, " [%.17g, %.17g]", x.lo, x.hi);
        std::fputc('\n', stderr);
        return false;
    }

    const int axis = depth % 6;
    auto child = box;
    const double midpoint = (box[axis].lo + box[axis].hi) * 0.5;
    child[axis].hi = midpoint;
    if (!certify(child, pivot, depth + 1, counts)) return false;
    child[axis] = Interval(midpoint, box[axis].hi);
    return certify(child, pivot, depth + 1, counts);
}

} // namespace

int main() {
    if (std::fegetround() != FE_TONEAREST) return 1;
    volatile double smallest = Binary64::denorm_min();
    if (smallest + smallest <= smallest) return 1;
    for (const auto& contact : contacts) {
        Interval sum;
        for (const auto& x : contact.projection) sum = sum + square(x);
        if (sum.hi > square(Interval(contact.projection_norm_bound)).lo) return 1;
    }
    for (int i = 0; i < 4; ++i) {
        for (int j = i; j < 4; ++j) {
            q_population[i][j] = Interval(i == j ? 1 : 2) * ell[i] * ell[j] - e2_population[i][j];
        }
    }
    // ell[0]² = 99/400 exactly.
    q_population[0][0] = 0;

    // In a largest-amplitude chart the pivot is one. Five-fold rotations and
    // complex conjugation reduce the argument of the first free amplitude to [0, pi/5].
    Box initial;
    initial.fill(Interval(-1, 1));
    initial[0].lo = initial[1].lo = 0;
    for (int pivot = 0; pivot < 4; ++pivot) {
        Counts counts;
        if (!certify(initial, pivot, 0, counts)) return 1;
        std::printf("Verified chart %d: %llu cells, maximum depth %d\n",
                    pivot, static_cast<unsigned long long>(counts.boxes), counts.deepest);
        std::fflush(stdout);
    }
    return 0;
}
