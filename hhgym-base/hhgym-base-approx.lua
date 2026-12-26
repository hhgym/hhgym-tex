-- hhgym-base-approx.lua -- wie Rechner Funktionen und Zahlen berechnen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local A = require('hhgym-base-approx')
--   A.series(t, a, n)          Taylor-Koeffizienten {c0, .., cn} des Terms t (hhgym-base-term) um a
--   A.poly(c, h)               Wert des Polynoms;  A.pade(c, m, n) -> Zaehler p, Nenner q (q[1] = 1) oder nil
--   A.chebyshev(f, a, b, n)    Koeffizienten der gekuerzten Tschebyscheff-Entwicklung;  A.clenshaw(c, a, b, x)
--   A.cordic(w, n)             Winkel w (Bogenmass, |w| <= 1.74); Schritte {x=, y=, z=, d=, a=} ohne Laengenfaktor, K
--   A.constant[name]           { of = "pi"|"e", f(n) = n-te Naeherung };  A.order = Namen
--   A.power(b, e, m)           schnelles Potenzieren; Schritte {bit=, square=, result=} (m: Rest bei Division durch m)
--   A.lcg(a, c, m, s, n)       lineare Kongruenz: Folge und Laenge der Periode, Vorlauf
--   A.fft(x)                   x: Liste {re, im}, Laenge 2^k -> Stufen S[0] (umsortiert) .. S[k], Reihenfolge
local A = {}
local X = require("hhgym-base-matrix")
local abs, floor, sqrt, pi, sin, cos, exp, log = math.abs, math.floor, math.sqrt, math.pi, math.sin, math.cos, math.exp, math.log

------------------------------------------------------------------------
-- Rechnen mit abgeschnittenen Potenzreihen (c[1] = Absolutglied)
------------------------------------------------------------------------
local function mul(u, v, n) local r = {} for k = 1, n do local s = 0 for i = 1, k do s = s + u[i] * v[k + 1 - i] end r[k] = s end return r end
local function div(u, v, n)
  local r = {}
  for k = 1, n do local s = u[k] for i = 1, k - 1 do s = s - r[i] * v[k + 1 - i] end r[k] = s / v[1] end
  return r
end
local function derive(u, n) local r = {} for k = 1, n - 1 do r[k] = k * u[k + 1] end r[n] = 0 return r end
local function integrate(u, c, n) local r = { c } for k = 2, n do r[k] = u[k - 1] / (k - 1) end return r end
local function const(c, n) local r = { c } for k = 2, n do r[k] = 0 end return r end
local function sincos(u, n, sign)                            -- sign = 1: sinh und cosh
  local s, c = { sign == 1 and (exp(u[1]) - exp(-u[1])) / 2 or sin(u[1]) }, { sign == 1 and (exp(u[1]) + exp(-u[1])) / 2 or cos(u[1]) }
  for k = 2, n do
    local a, b = 0, 0
    for i = 1, k - 1 do a = a + i * u[i + 1] * c[k - i] b = b + i * u[i + 1] * s[k - i] end
    s[k], c[k] = a / (k - 1), sign * b / (k - 1)
  end
  return s, c
end
local function expo(u, n)
  local r = { exp(u[1]) }
  for k = 2, n do local s = 0 for i = 1, k - 1 do s = s + i * u[i + 1] * r[k - i] end r[k] = s / (k - 1) end
  return r
end
local function power(u, e, n)                                -- u[1] ~= 0
  local r = { u[1] ^ e }
  for k = 2, n do
    local s = 0
    for i = 1, k - 1 do s = s + (e * i - (k - 1 - i)) * u[i + 1] * r[k - i] end
    r[k] = s / ((k - 1) * u[1])
  end
  return r
end
local function root3(x) return x < 0 and -(-x) ^ (1 / 3) or x ^ (1 / 3) end
function A.series(t, a, n)
  local want = n + 1
  n = want + 4                                               -- Reserve, falls sich Nullstellen wegkuerzen
  local function go(z)
    local op = z.op
    if op == "num" then return const(z.v, n) end
    if op == "const" then return const(z.name == "pi" and pi or exp(1), n) end
    if op == "var" then local r = const(a, n) if n > 1 then r[2] = 1 end return r end
    if op == "neg" then local u = go(z.a) for k = 1, n do u[k] = -u[k] end return u end
    if op == "add" or op == "sub" then
      local u, v, s = go(z.a), go(z.b), op == "add" and 1 or -1
      local r = {} for k = 1, n do r[k] = u[k] + s * v[k] end
      return r
    end
    if op == "mul" then return mul(go(z.a), go(z.b), n) end
    if op == "div" then
      local u, v = go(z.a), go(z.b)
      while abs(v[1]) < 1e-14 and abs(u[1]) < 1e-14 and #v > 1 do table.remove(u, 1) table.remove(v, 1) u[#u + 1], v[#v + 1] = 0 / 0, 0 / 0 end
      return div(u, v, n)
    end
    if op == "pow" then
      local v = go(z.b)
      local plain = true
      for k = 2, n do if v[k] ~= 0 then plain = false end end
      local u = go(z.a)
      if plain then
        local e = v[1]
        if e == floor(e) and e >= 0 and e <= 200 then local r = const(1, n) for _ = 1, e do r = mul(r, u, n) end return r end
        return power(u, e, n)
      end
      local l = integrate(div(derive(u, n), u, n), log(u[1]), n)
      return expo(mul(l, v, n), n)
    end
    local u, f = go(z.a), z.name
    if f == "exp" then return expo(u, n) elseif f == "sqrt" then return power(u, 0.5, n)
    elseif f == "cbrt" then local r = power(u, 1 / 3, n) if u[1] < 0 then local w = {} for k = 1, n do w[k] = -u[k] end r = power(w, 1 / 3, n) for k = 1, n do r[k] = -r[k] end end r[1] = root3(u[1]) return r
    elseif f == "ln" or f == "lg" then
      local r = integrate(div(derive(u, n), u, n), log(u[1]), n)
      if f == "lg" then for k = 1, n do r[k] = r[k] / log(10) end end
      return r
    elseif f == "sin" then return (sincos(u, n, -1)) elseif f == "cos" then return (select(2, sincos(u, n, -1)))
    elseif f == "tan" then local s, c = sincos(u, n, -1) return div(s, c, n)
    elseif f == "sinh" then return (sincos(u, n, 1)) elseif f == "cosh" then return (select(2, sincos(u, n, 1)))
    elseif f == "tanh" then local s, c = sincos(u, n, 1) return div(s, c, n)
    elseif f == "atan" then local w = mul(u, u, n) w[1] = w[1] + 1 return integrate(div(derive(u, n), w, n), math.atan(u[1]), n)
    elseif f == "asin" or f == "acos" then
      local w = mul(u, u, n)
      for k = 1, n do w[k] = -w[k] end
      w[1] = w[1] + 1
      local r = integrate(mul(derive(u, n), power(w, -0.5, n), n), math.asin(u[1]), n)
      if f == "acos" then for k = 1, n do r[k] = -r[k] end r[1] = math.acos(u[1]) end
      return r
    elseif f == "abs" then if u[1] < 0 then for k = 1, n do u[k] = -u[k] end end return u end
    return const(0 / 0, n)
  end
  local r = go(t)
  for k = #r, want + 1, -1 do r[k] = nil end
  return r
end
function A.poly(c, h) local s = 0 for k = #c, 1, -1 do s = s * h + c[k] end return s end
function A.pade(c, m, n)
  local M, b = {}, {}
  for i = 1, n do
    M[i] = {}
    for j = 1, n do M[i][j] = c[m + i - j + 1] or 0 end
    b[i] = -(c[m + i + 1] or 0)
  end
  local z = n > 0 and X.solve(M, b) or {}
  if not z then return nil end
  local q, p = { 1 }, {}
  for j = 1, n do q[j + 1] = z[j] end
  for i = 0, m do local s = 0 for j = 0, math.min(i, n) do s = s + q[j + 1] * c[i - j + 1] end p[i + 1] = s end
  return p, q
end
function A.chebyshev(f, a, b, n)
  local N, c = 64, {}
  for k = 0, n do
    local s = 0
    for j = 0, N - 1 do local t = pi * (j + 0.5) / N s = s + f((a + b) / 2 + (b - a) / 2 * cos(t)) * cos(k * t) end
    c[k + 1] = s * (k == 0 and 1 or 2) / N
  end
  return c
end
function A.clenshaw(c, a, b, x)
  local t = (2 * x - a - b) / (b - a)
  local u, v = 0, 0
  for k = #c, 2, -1 do u, v = 2 * t * u - v + c[k], u end
  return t * u - v + c[1]
end

------------------------------------------------------------------------
-- CORDIC, Zahlen, Potenzen, Zufall
------------------------------------------------------------------------
function A.cordic(w, n)
  local x, y, z, L, K = 1, 0, w, { { x = 1, y = 0, z = w } }, 1
  for i = 0, n - 1 do
    local d, a, s = z >= 0 and 1 or -1, math.atan(2.0 ^ -i), 2.0 ^ -i
    x, y, z = x - d * s * y, y + d * s * x, z - d * a
    K = K / sqrt(1 + s * s)
    L[#L + 1] = { x = x, y = y, z = z, d = d, a = a, K = K }
  end
  return L, K
end
local function fold(g) return function(n) return g(n) end end
A.constant = {
  leibniz = { of = "pi", f = fold(function(n) local s = 0 for k = n - 1, 0, -1 do s = s + (k % 2 == 0 and 4 or -4) / (2 * k + 1) end return s end) },
  euler = { of = "pi", f = fold(function(n) local s = 0 for k = n, 1, -1 do s = s + 1 / (k * k) end return sqrt(6 * s) end) },
  wallis = { of = "pi", f = fold(function(n) local p = 2 for k = 1, n do p = p * (4 * k * k) / (4 * k * k - 1) end return p end) },
  vieta = { of = "pi", f = fold(function(n) local r, p = 0, 2 for _ = 1, n do r = sqrt(2 + r) p = p * 2 / r end return p end) },
  machin = { of = "pi", f = fold(function(n)
    local function at(x) local s = 0 for k = n - 1, 0, -1 do s = s + (k % 2 == 0 and 1 or -1) / ((2 * k + 1) * x ^ (2 * k + 1)) end return s end
    return 16 * at(5) - 4 * at(239)
  end) },
  ["gauss legendre"] = { of = "pi", f = fold(function(n)
    local a, b, t, p = 1, sqrt(0.5), 0.25, 1
    for _ = 1, n do local c = (a + b) / 2 b = sqrt(a * b) t = t - p * (a - c) ^ 2 a, p = c, 2 * p end
    return (a + b) ^ 2 / (4 * t)
  end) },
  ramanujan = { of = "pi", f = fold(function(n)
    local s, q = 0, 1
    for k = 0, n - 1 do
      s = s + q * (1103 + 26390 * k)
      q = q * ((4 * k + 1) * (4 * k + 2) * (4 * k + 3) * (4 * k + 4)) / ((k + 1) ^ 4 * 396.0 ^ 4)
    end
    return 9801 / (2 * sqrt(2) * s)
  end) },
  limit = { of = "e", f = fold(function(n) return (1 + 1 / n) ^ n end) },
  series = { of = "e", f = fold(function(n) local s = 1 for k = n - 1, 1, -1 do s = 1 + s / k end return s end) },
  ["continued fraction"] = { of = "e", f = fold(function(n)  -- 2; 1, 2, 1, 1, 4, 1, ..
    local function q(k) return k == 1 and 2 or k % 3 == 0 and 2 * (k // 3) or 1 end
    local s = q(n)
    for k = n - 1, 1, -1 do s = q(k) + 1 / s end
    return s
  end) },
}
A.order = { "leibniz", "euler", "wallis", "vieta", "machin", "gauss legendre", "ramanujan", "limit", "series", "continued fraction" }
function A.power(b, e, m)
  local bits, k = {}, e
  while k > 0 do table.insert(bits, 1, k % 2) k = k // 2 end
  local r, L = nil, {}
  local function red(v) return m and v % m or v end
  for i, d in ipairs(bits) do
    local s
    if i == 1 then r = red(b) else
      s = red(r * r)
      r = d == 1 and red(s * b) or s
    end
    L[i] = { bit = d, square = s, result = r }
  end
  return L
end
function A.lcg(a, c, m, s, n)
  local L, seen, x, start, period = { s % m }, {}, s % m, nil, nil
  for k = 1, math.max(n, math.min(m + 1, 200000)) do
    if seen[x] then start, period = seen[x], k - 1 - seen[x] break end
    seen[x] = k - 1
    x = (a * x + c) % m
    if k < n then L[k + 1] = x end
  end
  while #L < n do L[#L + 1] = (a * L[#L] + c) % m end
  return L, period, start
end
function A.fft(x)
  local n, k = #x, 0
  while 2 ^ k < n do k = k + 1 end
  local S, order = { [0] = {} }, {}
  for i = 0, n - 1 do
    local r, z = 0, i
    for _ = 1, k do r = 2 * r + z % 2 z = z // 2 end
    order[i + 1] = r
    S[0][i + 1] = { x[r + 1][1], x[r + 1][2] }
  end
  for s = 1, k do
    local h, P, R = 2 ^ (s - 1), S[s - 1], {}
    for i = 0, n - 1 do
      if floor(i / h) % 2 == 0 then
        i = floor(i)
        local j = floor(i + h)
        local w = -pi * (i % h) / h
        local c, d, u, v = cos(w), sin(w), P[j + 1], P[i + 1]
        local p, q = c * u[1] - d * u[2], c * u[2] + d * u[1]
        R[i + 1], R[j + 1] = { v[1] + p, v[2] + q }, { v[1] - p, v[2] - q }
      end
    end
    S[s] = R
  end
  return S, order, k
end
return A
