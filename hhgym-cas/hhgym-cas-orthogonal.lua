-- hhgym-cas-orthogonal.lua -- Gram-Schmidt-Verfahren und orthogonale Funktionensysteme
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local O = require('hhgym-cas-orthogonal')
--   O.gramschmidt(V, inner)          -> L; L[k] = {v=, u=, c={c1, ..}}  mit u = v - Summe c[j] u[j]
--                                    V: Vektoren (Listen aus Bruechen oder Zahlen) oder andere Objekte mit
--                                    inner(a, b), O.gramschmidt(V, inner, sub) mit sub(a, c, b) = a - c b
--   O.loss(n)                        -> klassisch, modifiziert: groesstes |<e_i, e_j>| fuer die Hilbert-Matrix
--   O.basis(name, o)                 Funktionensystem; o: alpha, beta, order, points
--     .a .b                          Grundintervall (Teil, in dem gerechnet und gezeichnet wird)
--     .first                         Nummer der ersten Funktion (0 oder 1);  .infinite, .discrete, .jumps
--     .f(n, x)                       Wert;  .poly(n) Koeffizienten als Brueche (c[1] = Absolutglied) oder nil
--     .nodes                         Stuetzstellen {x, Gewicht} fuer das Skalarprodukt
--     .norm(n)                       Quadrat der Laenge
--   O.dot(B, f, g)                   Skalarprodukt;  O.expand(B, f, n) -> Koeffizienten der ersten n Funktionen
--   O.gauss(B, n)                    Nullstellen und Gewichte der Gauss-Quadratur (nur Polynome)
--   O.panels(a, b, k)                k Teile mit je 5 Gauss-Stellen -> {x, Gewicht}
--   O.harmonic(l, m, theta, phi)     reelle Kugelflaechenfunktion;  O.zernike(n, m, r, phi)
--   O.names                          alle Namen in einer Reihenfolge
local O = {}
local Q = require("hhgym-cas-rational")
local N = require("hhgym-cas-num")
local size = require("hhgym-cas-matrix").size
local abs, max, sqrt, floor, exp, sin, cos, pi = math.abs, math.max, math.sqrt, math.floor, math.exp, math.sin, math.cos, math.pi

------------------------------------------------------------------------
-- Gram-Schmidt
------------------------------------------------------------------------
local function dot(a, b) local s = a[1] * b[1] for i = 2, #a do s = s + a[i] * b[i] end return s end
O.vdot = dot
local function subtract(a, c, b) local r = {} for i = 1, #a do r[i] = a[i] - c * b[i] end return r end
function O.gramschmidt(V, inner, sub)
  inner, sub = inner or dot, sub or subtract
  local L = {}
  for k, v in ipairs(V) do
    local u, c, z = v, {}, {}
    for j = 1, k - 1 do
      z[j] = inner(v, L[j].u)
      if size(L[j].n) > 1e-12 then c[j] = z[j] / L[j].n u = sub(u, c[j], L[j].u) end
    end
    L[k] = { v = v, u = u, c = c, z = z, n = inner(u, u) }   -- z: Skalarprodukte, n: <u, u>
  end
  return L
end
function O.loss(n)
  local function run(modified)
    local E, worst = {}, 0
    for k = 1, n do
      local v, u = {}, {}
      for i = 1, n do v[i] = 1 / (i + k - 1) u[i] = v[i] end
      for j = 1, k - 1 do u = subtract(u, dot(modified and u or v, E[j]), E[j]) end
      local l = sqrt(dot(u, u))
      for i = 1, n do u[i] = u[i] / l end
      for j = 1, k - 1 do worst = max(worst, abs(dot(u, E[j]))) end
      E[k] = u
    end
    return worst
  end
  return run(false), run(true)
end

------------------------------------------------------------------------
-- Funktionensysteme
------------------------------------------------------------------------
local gx = { -0.906179845938664, -0.538469310105683, 0, 0.538469310105683, 0.906179845938664 }
local gw = { 0.236926885056189, 0.478628670499366, 0.568888888888889, 0.478628670499366, 0.236926885056189 }
function O.panels(a, b, k)
  local L, h = {}, (b - a) / k
  for i = 0, k - 1 do
    for j = 1, 5 do L[#L + 1] = { a + h * (i + 0.5 + gx[j] / 2), gw[j] * h / 2 } end
  end
  return L
end
local function mapped(L, x, w) local r = {} for i, p in ipairs(L) do r[i] = { x(p[1]), p[2] * w(p[1]) } end return r end
-- Gewicht (1-x)^a (1+x)^b auf [-1, 1] mit x = cos t
local function jacobinodes(a, b)
  return mapped(O.panels(0, pi, 64), function(t) return -cos(t) end, function(t) local x = -cos(t) return (1 - x) ^ a * (1 + x) ^ b * sin(t) end)
end
-- Polynome aus p_{n+1} = (A x + B) p_n - C p_{n-1}
local function recursive(B, step)
  local Z = {}
  local function coefficient(n) if not Z[n] then local a, b, c = step(n) Z[n] = { Q.lift(a), Q.lift(b), Q.lift(c), Q.value(a), Q.value(b), Q.value(c) } end return Z[n] end
  B.step = coefficient
  function B.f(n, x)
    local p, q = 1, 0
    for k = 0, n - 1 do local z = coefficient(k) p, q = (z[4] * x + z[5]) * p - z[6] * q, p end
    return p
  end
  local P = { [0] = { Q.new(1) } }
  function B.poly(n)
    if not P[n] then
      local p, q, z = B.poly(n - 1), n > 1 and B.poly(n - 2) or {}, coefficient(n - 1)
      local r = {}
      for i = 1, n + 1 do
        local v = Q.new(0)
        if p[i - 1] then v = v + z[1] * p[i - 1] end
        if p[i] then v = v + z[2] * p[i] end
        if q[i] then v = v - z[3] * q[i] end
        r[i] = v
      end
      P[n] = r
    end
    return P[n]
  end
  return B
end
local q = Q.new
local make = {}
function make.legendre()
  return recursive({ a = -1, b = 1, nodes = jacobinodes(0, 0) }, function(n) return q(2 * n + 1, n + 1), 0, q(n, n + 1) end)
end
function make.chebyshev()
  return recursive({ a = -1, b = 1, nodes = jacobinodes(-0.5, -0.5) }, function(n) return n == 0 and 1 or 2, 0, 1 end)
end
make["chebyshev 2"] = function()
  return recursive({ a = -1, b = 1, nodes = jacobinodes(0.5, 0.5) }, function() return 2, 0, 1 end)
end
function make.gegenbauer(o)
  local l = Q.parse(o.alpha or "") or q(3, 2)
  local v = Q.value(l) - 0.5
  return recursive({ a = -1, b = 1, alpha = l, nodes = jacobinodes(v, v) }, function(n) return 2 * (n + l) / q(n + 1), 0, (n + 2 * l - 1) / q(n + 1) end)
end
function make.jacobi(o)
  local a, b = Q.parse(o.alpha or "") or q(1), Q.parse(o.beta or "") or q(0)
  return recursive({ a = -1, b = 1, alpha = a, beta = b, nodes = jacobinodes(Q.value(a), Q.value(b)) }, function(n)
    if n == 0 then return (a + b + 2) / 2, (a - b) / 2, 0 end
    local s, d = 2 * n + a + b, 2 * (n + 1) * (n + a + b + 1)
    return (s + 1) * (s + 2) / d, (a * a - b * b) * (s + 1) / (d * s), 2 * (n + a) * (n + b) * (s + 2) / (d * s)
  end)
end
function make.hermite()
  return recursive({ a = -3, b = 3, infinite = true, nodes = mapped(O.panels(-12, 12, 96), function(x) return x end, function(x) return exp(-x * x) end) },
    function(n) return 2, 0, 2 * n end)
end
make["hermite function"] = function()
  return { a = -5, b = 5, infinite = true, nodes = O.panels(-14, 14, 112), f = function(n, x)
    local p, r = pi ^ -0.25 * exp(-x * x / 2), 0
    for k = 0, n - 1 do p, r = sqrt(2 / (k + 1)) * x * p - sqrt(k / (k + 1)) * r, p end
    return p
  end }
end
function make.laguerre(o)
  local a = Q.parse(o.alpha or "") or q(0)
  local v = Q.value(a)
  return recursive({ a = 0, b = 10, infinite = true, alpha = a, nodes = mapped(O.panels(0, 12, 120), function(t) return t * t end, function(t) return 2 * t ^ (2 * v + 1) * exp(-t * t) end) },
    function(n) return q(-1, n + 1), (2 * n + 1 + a) / q(n + 1), (n + a) / q(n + 1) end)
end
function make.discrete(o)
  local M = max(1, floor(o.points or 11) - 1)
  local L = {}
  for x = 0, M do L[x + 1] = { x, 1 } end
  return recursive({ a = 0, b = M, discrete = true, last = M, nodes = L }, function(n)
    local d = q((n + 1) * max(1, M - n))
    return -2 * (2 * n + 1) / d, (2 * n + 1) * M / d, n * (M + n + 1) / d
  end)
end
function make.fourier()
  return { a = -pi, b = pi, nodes = O.panels(-pi, pi, 64), f = function(n, x)
    if n == 0 then return 1 end
    local k = (n + 1) // 2
    return n % 2 == 1 and cos(k * x) or sin(k * x)
  end }
end
function make.sine() return { a = 0, b = pi, first = 1, nodes = O.panels(0, pi, 64), f = function(n, x) return sin(n * x) end } end
function make.cosine() return { a = 0, b = pi, nodes = O.panels(0, pi, 64), f = function(n, x) return cos(n * x) end } end
function make.bessel(o)
  local v, Z = floor(o.order or 0), {}
  local function zero(n) Z[n] = Z[n] or N.besselJzero(v, n) return Z[n] end
  return { a = 0, b = 1, first = 1, order = v, zero = zero, nodes = mapped(O.panels(0, 1, 48), function(x) return x end, function(x) return x end),
    f = function(n, x) return N.besselJ(v, zero(n) * x) end }
end
function make.haar()
  return { a = 0, b = 1, jumps = true, nodes = O.panels(0, 1, 64), f = function(n, x)
    if n == 0 then return 1 end
    local j = floor(math.log(n, 2) + 1e-9)
    local t = x * 2 ^ j - (n - 2 ^ j)
    return (t < 0 or t >= 1) and 0 or 2 ^ (j / 2) * (t < 0.5 and 1 or -1)
  end }
end
function make.walsh()                                        -- geordnet nach der Zahl der Vorzeichenwechsel
  return { a = 0, b = 1, jumps = true, nodes = O.panels(0, 1, 64), f = function(n, x)
    n = floor(n)
    local g, s = n ~ (n >> 1), 1
    x = math.min(x, 1 - 1e-12)
    while g > 0 do
      x = 2 * x
      if g & 1 == 1 and floor(x) % 2 == 1 then s = -s end
      g = g >> 1
    end
    return s
  end }
end
O.names = { "legendre", "chebyshev", "chebyshev 2", "gegenbauer", "jacobi", "hermite", "hermite function", "laguerre", "discrete", "fourier", "sine", "cosine", "bessel", "haar", "walsh" }
function O.basis(name, o)
  if not make[name] then return nil end
  local B = make[name](o or {})
  B.name, B.first = name, B.first or 0
  local Z = {}
  function B.norm(n) if not Z[n] then local s = 0 for _, p in ipairs(B.nodes) do s = s + p[2] * B.f(n, p[1]) ^ 2 end Z[n] = s end return Z[n] end
  return B
end
function O.dot(B, f, g) local s = 0 for _, p in ipairs(B.nodes) do s = s + p[2] * f(p[1]) * g(p[1]) end return s end
function O.expand(B, f, n)
  local L, v = {}, {}
  for i, p in ipairs(B.nodes) do v[i] = f(p[1]) end
  for k = 1, n do
    local i, s = B.first + k - 1, 0
    for j, p in ipairs(B.nodes) do s = s + p[2] * v[j] * B.f(i, p[1]) end
    L[k] = B.norm(i) > 0 and s / B.norm(i) or 0
  end
  return L
end
function O.gauss(B, n)
  local lo, hi = B.a, B.b
  if B.infinite then lo, hi = B.name == "laguerre" and 0 or -sqrt(2 * n + 2) - 1, B.name == "laguerre" and 4 * n + 2 * Q.value(B.alpha) + 6 or sqrt(2 * n + 2) + 1 end
  local L, k = {}, 400 * n
  local function g(t) return B.infinite and lo + (hi - lo) * t * t or (lo + hi) / 2 - (hi - lo) / 2 * cos(pi * t) end
  if B.name ~= "laguerre" and B.infinite then g = function(t) return lo + (hi - lo) * t end end
  local x, y = g(0), B.f(n, g(0))
  for i = 1, k do
    local u = g(i / k)
    local v = B.f(n, u)
    if y * v < 0 or v == 0 then
      local z = v == 0 and u or N.brent(function(s) return B.f(n, s) end, x, u, 1e-15)
      local s = 0
      for j = 0, n - 1 do s = s + B.f(j, z) ^ 2 / B.norm(j) end
      L[#L + 1] = { z, 1 / s }
      if v == 0 then v = -y end
    end
    x, y = u, v
  end
  return L
end

------------------------------------------------------------------------
-- Kugel und Kreis
------------------------------------------------------------------------
local factorial = require("hhgym-cas-real").factorial
function O.harmonic(l, m, theta, phi)
  local a, x = abs(m), cos(theta)
  local p = 1.0                                              -- P_a^a ohne Vorzeichen (-1)^m
  for i = 1, a do p = p * (2 * i - 1) * sin(theta) end
  local r = 0.0
  for k = a + 1, l do p, r = ((2 * k - 1) * x * p - (k + a - 1) * r) / (k - a), p end
  local c = sqrt((2 * l + 1) / (4 * pi) * factorial(l - a) / factorial(l + a)) * (m == 0 and 1 or sqrt(2))
  return c * p * (m < 0 and sin(a * phi) or cos(a * phi))
end
function O.zernike(n, m, r, phi)
  local a, s = abs(m), 0.0
  for k = 0, (n - a) // 2 do
    s = s + (-1) ^ k * factorial(n - k) / (factorial(k) * factorial((n + a) // 2 - k) * factorial((n - a) // 2 - k)) * r ^ (n - 2 * k)
  end
  return s * (m < 0 and sin(a * phi) or cos(a * phi))
end
return O
