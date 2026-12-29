-- beschreibende Statistik, Tests, Anpassung; Vergleichswerte aus R und aus Rechnungen von Hand
local T = ...
local S, I, C, F, V = T.load("statistics"), T.load("inference"), T.load("samples"), T.load("fit"), T.load("distributions")
local s = S.new { 2, 4, 4, 4, 5, 5, 7, 9 }
T.eq(s.n, 8) T.near(s.mean, 5) T.near(s:sd(0), 2) T.near(s:variance(1), 32 / 7) local a, m, b = s:quartiles("rank") T.near(a, 4) T.near(m, 4.5) T.near(b, 6)
T.eq(s:modes()[1], 4) T.near(S.new({ 1, 2, 4 }):geometric(), 2) T.near(S.new({ 1, 2, 4 }):harmonic(), 12 / 7)
T.near(S.new({ 1, 2, 3, 4 }):quantile(0.25, "linear"), 1.75) T.near(S.new({ 1, 2 }, { 3, 1 }).mean, 1.25)
local X, Y = { 1, 2, 3, 4 }, { 3, 5, 7, 9 }
local r = S.regression(X, Y, "linear") T.near(r.r2, 1) T.near(r.f(10), 21) T.near(S.pair(X, Y).r, 1)
T.near(S.spearman(X, { 1, 8, 27, 64 }), 1) T.near(S.regression(X, { 2, 4, 8, 16 }, "exponential").f(5), 32, 1e-9)
T.near(S.regression(X, { 1, 4, 9, 16 }, "quadratic").f(6), 36, 1e-9)
-- Tests: Schlafdaten von Student (R: t.test(extra ~ group, data = sleep))
local A, B = { 0.7, -1.6, -0.2, -1.2, -0.1, 3.4, 3.7, 0.8, 0, 2 }, { 1.9, 0.8, 1.1, 0.1, -0.1, 4.4, 5.5, 1.6, 4.6, 3.4 }
local w = C.test("welch", { A, B }, {}) T.near(math.abs(w.x), 1.8608, 1e-4) T.near(w.df, 17.776, 1e-3) T.near(w.pvalue, 0.07939, 1e-4)
T.near(C.test("t", { A, B }, {}).pvalue, 0.07919, 1e-4)
local q = C.test("paired", { A, B }, {}) T.near(math.abs(q.x), 4.0621, 1e-4) T.near(q.pvalue, 0.002833, 1e-5)
T.near(C.test("mannwhitney", { { 1, 2, 3 }, { 4, 5, 6 } }, { method = "exact" }).pvalue, 0.1)
T.near(C.test("wilcoxon", { { 1, 2, 3, 4, 5 }, { 0, 0, 0, 0, 0 } }, { method = "exact" }).pvalue, 0.0625)
local f = C.test("anova", { { 6, 8, 4, 5, 3, 4 }, { 8, 12, 9, 11, 6, 8 }, { 13, 9, 11, 8, 7, 12 } }, {})
T.near(f.x, 9.26470588, 1e-7) T.near(f.ssb, 84) T.near(f.ssw, 68)
-- Binomialtest: n = 100, p = 0,5, rechtsseitig, verworfen ab 59
local t = I.test { n = 100, p0 = "0.5", side = "right", alpha = 0.05, observed = 59 }
T.eq(t.hi, 59) T.near(t.alpha, 0.0443130, 1e-6) T.ok(t.rejected) T.near(t.pvalue, t.alpha)
T.near(I.z(0.95), 1.959963984540054, 1e-9)
local function limits(c) return c.lo or c[1] or c.a, c.hi or c[2] or c.b end
local lo, hi = limits(I.confidence { n = 25, mean = 50, sigma = 10, level = 0.95 }) T.near(lo, 50 - 3.919927969, 1e-8) T.near(hi, 53.919927969, 1e-8)
lo, hi = limits(I.confidence { n = 10, k = 5, level = 0.95, method = "wilson" }) T.near(lo, 0.2365931, 1e-6) T.near(hi, 0.7634069, 1e-6)
lo, hi = limits(I.confidence { n = 10, k = 5, level = 0.95, method = "exact" }) T.near(lo, 0.1870860, 1e-6) T.near(hi, 0.8129140, 1e-6)
-- Anpassung: Schaetzer mit geschlossener Formel
local x = S.new { 1, 2, 3, 6 }
T.near(F.fit("exponential", x, {}).d.mean, 3) T.near(F.fit("normal", x, {}).d.var, 3.5) T.near(F.fit("poisson", x, {}).d.mean, 3)
T.near(F.ks(V.new("exponential", "lambda=1"), S.new { math.log(2) }), 0.5) T.near(F.kolmogorov(1.36 / math.sqrt(1000), 1000), 0.049, 0.002)
local g = F.fit("gamma", x, {})
for _, v in ipairs { 0.99, 1.01 } do
  local d = V.new("gamma", ("alpha=%.12f,beta=%.12f"):format(g.params[1][2] * v, g.params[2][2]))
  T.ok(F.loglik(d, x) < g.loglik, "groesste Wahrscheinlichkeit")
end
T.ok(F.bootstrap(F.fit("normal", x, {}), x, 50, T.load("num").rng(1), {}) > 0.05, "vier Werte widerlegen nichts")
