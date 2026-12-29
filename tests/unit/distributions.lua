-- Verteilungen, Kenngroessen, Ziehen
local T = ...
local V, C, N, Q = T.load("distributions"), T.load("characteristics"), T.load("num"), T.load("rational")
T.near(V.phi(1.96), 0.9750021048517795) T.near(V.probit(0.975), 1.959963984540054, 1e-10) T.near(V.zeta(2, 1), math.pi ^ 2 / 6, 1e-10)
T.near(V.ibeta(0.3, 1, 1), 0.3) T.near(V.igamma(1, 2), 1 - math.exp(-2)) T.near(V.quad(function(x) return math.exp(-x * x) end, -math.huge, math.huge), math.sqrt(math.pi), 1e-8)
local L = { binomial = "n=50,p=0.4", geometric = "p=0.2", poisson = "lambda=4", normal = "mu=3,sigma=2", exponential = "lambda=0.5",
  uniform = "1..6", gamma = "alpha=3,beta=2", beta = "alpha=2,beta=5", lognormal = "mu=0,sigma=0.5", hypergeometric = "N=30,M=12,n=8",
  weibull = "k=2,lambda=3", logistic = "mu=1,s=2", laplace = "mu=1,s=2", rayleigh = "sigma=2" }
for name, p in pairs(L) do
  local ok, d = pcall(V.new, name, p)
  if T.ok(ok and d, name .. ": " .. tostring(d)) then
    for _, u in ipairs { 0.01, 0.2, 0.5, 0.9, 0.999 } do
      local x = d:quantile(u)
      T.near(d:cdf(x) + d:sf(x), 1, 1e-10, name .. " Raender")
      if d.discrete then
        T.ok(d:cdf(x) >= u - 1e-12 and d:cdf(x - 1) < u, name .. " Quantil")
        local s = 0 for k = d.lo, x do s = s + d:f(k) end T.near(s, d:cdf(x), 1e-10, name .. " Summe")
      else
        T.near(d:cdf(x), u, 1e-8, name .. " Quantil")
        local h = 1e-4 if name ~= "laplace" or u ~= 0.5 then T.near((d:cdf(x + h) - d:cdf(x - h)) / (2 * h), d:f(x), 1e-5, name .. " Dichte") end
      end
    end
    -- Mittelwert und Varianz einer gezogenen Reihe, 5 Standardfehler Abstand
    local draw, s, r, n = V.sampler(d, N.rng(7)), 0, 0, 20000
    for _ = 1, n do local x = draw() s, r = s + x, r + (x - d.mean) ^ 2 end
    T.ok(math.abs(s / n - d.mean) < 5 * math.sqrt(d.var / n), name .. " Mittel der Ziehungen")
    T.near(r / n / d.var, 1, 0.1, name .. " Streuung der Ziehungen")
    T.near(C.mean(d), d.mean, name) T.near(C.var(d), d.var, name) T.near(C.moment(d, 2), d.var + d.mean ^ 2, 1e-8, name)
  end
end
local d = V.new("uniform", "1..6")
T.eq(V.prob(d, V.event("X>=5", d, "X")), Q.new(1, 3)) T.eq(V.prob(d, V.event("X<=2 or X=6", d, "X")), Q.new(1, 2)) T.eq(V.prob(d, V.event("not X=6", d, "X")), Q.new(5, 6))
local b = V.new("binomial", "n=10,p=0.5") T.eq(b:exact(5), Q.new(63, 256)) T.near(b.mean, 5) T.near(b.var, 2.5)
T.near(Q.value(V.prob(V.new("normal", "mu=0,sigma=1"), V.event("|X-mu|<=2sigma", V.new("normal", "mu=0,sigma=1"), "X"))), 0.954499736103642, 1e-10)
-- Kenngroessen bekannter Verteilungen
local e = V.new("exponential", "lambda=2")
T.near(C.skewness(e), 2) T.near(C.excess(e), 6) T.near(C.cv(e), 1) T.near(C.entropy(e), 1 - math.log(2)) T.near(C.mgf(e, 1), 2) T.near(C.domain(e), 2)
local g = V.new("normal", "mu=1,sigma=2")
T.near(C.kurtosis(g), 3) T.near(C.entropy(g), 0.5 * math.log(2 * math.pi * math.exp(1) * 4)) T.near(C.mgf(g, 0.5), math.exp(1))
local re, im = C.cf(g, 1) T.near(re, math.exp(-2) * math.cos(1)) T.near(im, math.exp(-2) * math.sin(1))
local p = V.new("poisson", "lambda=4") T.near(C.pgf(p, 0.5), math.exp(-2)) T.near(C.skewness(p), 0.5)
