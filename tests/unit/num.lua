local T = ...
local N = T.load("num")
local pi, sqrt = math.pi, math.sqrt
T.near(N.brent(math.cos, 0, 3, 1e-14), pi / 2)
local r = N.roots(math.sin, 1, 10, 200) T.eq(#r, 3) for i, x in ipairs(r) do T.near(x, i * pi, 1e-9) end
T.near((N.minimize(function(x) return (x - 2) ^ 2 + 1 end, 0, 5, 1e-10)), 2, 1e-6)
local ex = N.extrema(function(x) return x ^ 3 - 3 * x end, -2, 2, 200)
T.eq(#ex, 2) T.near(ex[1].x, -1, 1e-6) T.eq(ex[1].kind, "max") T.near(ex[2].y, -2, 1e-9)
T.near(N.deriv(math.sin, 1), math.cos(1), 1e-8) T.near(N.deriv2(math.sin, 1), -math.sin(1), 1e-5)
T.near(N.integrate(math.sin, 0, pi), 2, 1e-10) T.near(N.integrate_inf(function(x) return math.exp(-x) end, 0), 1, 1e-8)
T.near(N.trapz({ 0, 1, 3 }, { 0, 1, 3 }), 4.5)
-- spezielle Funktionen (Werte nach Abramowitz/Stegun bzw. DLMF)
T.near(N.erf(1), 0.8427007929497149, 1e-7, "erf, zugesagt sind 1e-7") T.near(N.erf(0.5) + N.erfc(0.5), 1) T.near(N.gamma(0.5), sqrt(pi), 1e-10)
T.near(N.gamma(6), 120, 1e-10) T.near(N.lgamma(10), math.log(362880), 1e-10)
T.near(N.besselJ(0, 1), 0.7651976865579666, 1e-8) T.near(N.besselJ(1, 2), 0.5767248077568734, 1e-8)
T.near(N.besselJzero(0, 1), 2.404825557695773, 1e-8) T.near(N.besselJzero(1, 1), 3.831705970207512, 1e-8)
T.near(N.besselI0(1), 1.2660658777520084, 1e-6) T.near(N.besselI1(1), 0.5651591039924851, 1e-6)
T.near(N.besselK0(1), 0.42102443824070834, 1e-6) T.near(N.besselK1(1), 0.6019072301972346, 1e-6)
T.near(N.ellipK(0.5), 1.8540746773013719, 1e-9) T.near(N.ellipE(0.5), 1.3506438810476755, 1e-9) T.near(N.ellipPi(0, 0.5), N.ellipK(0.5), 1e-9)
local c, s = N.fresnel(1) T.near(c, 0.7798934003768228, 1e-6) T.near(s, 0.4382591473903548, 1e-6)
T.near(N.lambertW(1), 0.5671432904097838, 1e-10) T.near(N.lambertW(math.exp(1)), 1, 1e-10)
T.near(N.integrate(function(x) return N.voigt(x, 0.6, 0.3) end, -400, 400, 1e-9), 1, 2e-3, "Voigt normiert")
T.near(N.voigt(0.4, 1, 1e-9), N.gauss(0.4, 1), 1e-5)
-- y' = y und Schwingung
local ts, us = N.rk4(function(_, u) return { u[1] } end, 0, { 1 }, 1, 100) T.near(ts[#ts], 1) T.near(us[#us][1], math.exp(1), 1e-7, "rk4")
ts, us = N.dopri(function(_, u) return { u[2], -u[1] } end, 0, { 1, 0 }, 3, { rtol = 1e-10, atol = 1e-12 }) T.near(ts[#ts], 3) T.near(us[#us][1], math.cos(3), 1e-7, "dopri")
local xs, ys = {}, {} for i = 0, 20 do xs[#xs + 1] = i / 4 ys[#ys + 1] = math.sin(i / 4) end
T.near(N.spline(xs, ys)(1.9), math.sin(1.9), 1e-3) T.near(N.spline(xs, ys)(1.25), math.sin(1.25)) T.near(N.linterp({ 0, 2 }, { 1, 5 })(0.5), 2)
local g1, g2 = N.rng(7), N.rng(7) for _ = 1, 5 do T.eq(g1.uniform(), g2.uniform(), "gleicher Startwert") end
local fit = N.linfit({ 0, 1, 2, 3 }, { 1, 3, 5, 7 }) T.near(fit.a + fit.b, 3) T.near(fit.a * fit.b, 2)
local sol = N.solve({ { 0, 2 }, { 1, 1 } }, { 4, 3 }) T.near(sol[1], 1) T.near(sol[2], 2) T.eq(N.solve({ { 1, 1 }, { 1, 1 } }, { 1, 2 }), nil)
