-- hhgym-cas-polynomial.lua -- Polynome in einer Variablen mit genauen komplexen Koeffizienten
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local P = require('hhgym-cas-polynomial')
--   Ein Polynom ist die Liste seiner Koeffizienten, beginnend mit dem Absolutglied: { c0, c1, c2 } = c0 + c1 x + c2 x^2;
--   die Koeffizienten sind Zahlen aus hhgym-cas-gaussian.
--   P.new{ 6, -5, 1 }          aus Lua-Zahlen, Bruechen oder komplexen Zahlen
--   P.clean(A)                 fuehrende Nullen weg;  P.add(A, B, -1): A - B;  P.mul(A, B)
--   q, ok, r = P.div(A, B)     Quotient, "geht auf?", Rest;  P.derive(A);  P.eval(A, z)
--   P.gcd(A, B)                normiert;  nil, wenn ein Koeffizient gerundet ist
--   P.exact(A), P.isreal(A)
--   P.solve(A, {positive=})    { {z=, m=Vielfachheit}, .. } aller komplexen Nullstellen: genau, soweit es mit Quadratwurzeln,
--                              z^n = a und rationalen Faktoren geht, sonst gerundet (Durand-Kerner); G.exact(z) sagt, was gilt
--   P.nthroots(a, n, o)        alle Loesungen von z^n = a;  P.sqrt(z), P.rroot(r, k): eine Wurzel
local P = {}
local G = require("hhgym-cas-gaussian")
local Q = require("hhgym-cas-rational")
local N = require("hhgym-cas-rootfinding")
local abs, max, floor = math.abs, math.max, math.floor
local new, value = G.new, G.rvalue

local function clean(P) while #P > 1 and G.iszero(P[#P]) do P[#P] = nil end return P end
local function padd(A, B, sign)
  local P = {}
  for i = 1, max(#A, #B) do
    local a, b = A[i] or new(0), B[i] or new(0)
    P[i] = sign < 0 and G.sub(a, b) or G.add(a, b)
  end
  return P
end
local function pmul(A, B)
  local P = {}
  for i = 1, #A + #B - 1 do P[i] = new(0) end
  for i, a in ipairs(A) do
    for j, b in ipairs(B) do
      if not G.iszero(a) and not G.iszero(b) then P[i + j - 1] = G.add(P[i + j - 1], G.mul(a, b)) end
    end
  end
  return P
end
-- Division mit Rest
local function pdiv(A, B)
  local r, q = {}, {}
  for i, a in ipairs(A) do r[i] = a end
  for i = #A - #B + 1, 1, -1 do
    local c = G.div(r[i + #B - 1], B[#B])
    q[i] = c
    for j, b in ipairs(B) do r[i + j - 1] = G.sub(r[i + j - 1], G.mul(c, b)) end
  end
  local zero = true
  for i = 1, #B - 1 do r[i] = r[i] or new(0) zero = zero and G.iszero(r[i]) end
  local rest = { r[1] or new(0) }
  for i = 2, #B - 1 do rest[i] = r[i] end
  return q, zero, clean(rest)
end
local function isexact(A) for _, c in ipairs(A) do if not G.exact(c) then return false end end return true end
local function precise(A) for _, c in ipairs(A) do if not G.precise(c) then return false end end return true end
local function derive(A) local B = {} for i = 2, #A do B[i - 1] = G.mul(A[i], new(i - 1)) end return #B > 0 and B or { new(0) } end
local function null(A) return #A == 1 and G.iszero(A[1]) end
local function pgcd(A, B)
  if not (precise(A) and precise(B)) then return nil end
  A, B = clean({ table.unpack(A) }), clean({ table.unpack(B) })
  while not null(B) do
    local _, _, r = pdiv(A, B)
    if not precise(r) then return nil end
    A, B = B, r
  end
  if null(A) then return A end
  local C = {}
  for i, c in ipairs(A) do C[i] = G.div(c, A[#A]) end
  return C
end
function P.new(L) local A = {} for i, c in ipairs(L) do A[i] = G.lift(c) end return clean(A) end
function P.eval(A, z)
  z = G.lift(z)
  local s = new(0)
  for i = #A, 1, -1 do s = G.add(G.mul(s, z), A[i]) end
  return s
end

------------------------------------------------------------------------
-- Nullstellen
------------------------------------------------------------------------
local function iroot(n, k)
  local x = floor(n ^ (1 / k) + 0.5)
  for y = max(0, x - 1), x + 1 do
    local p = 1
    for _ = 1, k do p = p * y if p > n then break end end
    if p == n then return y end
  end
end
-- k-te Wurzel einer reellen Zahl >= 0
local function rroot(a, k)
  if k == 1 then return a end
  local q = G.rational(a)
  if q and q.n then
    local n, d = iroot(q.n, k), iroot(q.d, k)
    if n and d then return G.real(Q.new(n, d)) end
    if k % 2 == 0 then
      local s = G.rsqrt(a)
      if k == 2 or G.rational(s) then return rroot(s, k // 2) end
    end
  elseif k == 2 then return G.rsqrt(a) end
  return G.real(value(a) ^ (1 / k) + 0.0)
end
-- alle Loesungen von z^n = a, bei der mit dem kleinsten Winkel beginnend
local function nthroots(a, n, st)
  if G.iszero(a) then return { new(0) } end
  local r, w = G.polar(a)
  w = G.angle(w, not st or st.positive)
  local s = rroot(r, n)
  local L = {}
  for k = 0, n - 1 do
    L[k + 1] = G.cis(s, G.rdiv(G.radd(w, G.real(360 * k)), G.real(n)))
    L[k + 1].dec = a.dec
  end
  return L, s, w
end
local function realnumber(z) return G.riszero(z.im) end
local function allreal(P) for _, c in ipairs(P) do if not realnumber(c) then return false end end return true end
local function csqrt(D)
  if realnumber(D) then
    if value(D.re) >= 0 then return new(G.rsqrt(D.re)) end
    return new(0, G.rsqrt(G.rneg(D.re)))
  end
  return G.pow(D, Q.new(1, 2))
end
local function near(a, b, eps)
  local x, y = G.xy(a)
  local u, v = G.xy(b)
  return abs(x - u) < eps and abs(y - v) < eps
end
local function rationals(x, eps)                  -- Brueche nahe x mit kleinem Nenner
  local L = {}
  for d = 1, 60 do
    local n = floor(x * d + 0.5)
    if abs(x - n / d) < eps and Q.gcd(n, d) == 1 then L[#L + 1] = Q.new(n, d) end
  end
  return L
end
local function numeric(P, simple)            -- simple: alle Nullstellen sind einfach
  local c = {}
  for i, a in ipairs(P) do c[i] = { G.xy(a) } end
  local L = N.durandkerner(c, 400)
  local Z, real = {}, allreal(P)
  for _, p in ipairs(L[#L]) do
    for _, q in ipairs(simple and {} or Z) do                 -- mehrfache Nullstellen liegen dicht beisammen
      if abs(p[1] - q[1] / q.m) + abs(p[2] - q[2] / q.m) < 1e-3 * max(1, abs(p[1]) + abs(p[2])) then
        q[1], q[2], q.m = q[1] + p[1], q[2] + p[2], q.m + 1
        goto next
      end
    end
    Z[#Z + 1] = { p[1], p[2], m = 1 }
    ::next::
  end
  local out = {}
  for i, q in ipairs(Z) do
    local x, y = q[1] / q.m, q[2] / q.m
    if real and abs(y) < 1e-7 * max(1, abs(x)) then y = 0 end
    if abs(x) < 1e-12 then x = 0 end
    out[i] = { z = new(x, y), m = q.m }
  end
  return out
end
local solve
local function deflate(P)                         -- genaue Teiler suchen
  for _, c in ipairs(P) do if not G.exact(c) then return nil end end
  local Z = numeric(P)
  for _, q in ipairs(Z) do
    local x, y = G.xy(q.z)
    for _, a in ipairs(rationals(x, 1e-4)) do
      for _, b in ipairs(rationals(y, 1e-4)) do
        local F = { G.neg(new(a, b)), new(1) }
        local p, ok = pdiv(P, F)
        if ok then return p, F end
      end
    end
  end
  if #P > 14 then return nil, nil, Z end
  for i, q in ipairs(Z) do                                    -- quadratische Faktoren
    for j = i + 1, #Z do
      local a, b = G.xy(q.z)
      local c, d = G.xy(Z[j].z)
      if abs(b + d) < 1e-4 and abs(a * d + b * c) < 1e-4 then
        for _, s in ipairs(rationals(a + c, 1e-6)) do
          for _, t in ipairs(rationals(a * c - b * d, 1e-6)) do
            local F = { new(t), new(-s), new(1) }
            local p, ok = pdiv(P, F)
            if ok then return p, F end
          end
        end
      end
    end
  end
  return nil, nil, Z
end
local function merge(L, M, k)
  for _, q in ipairs(M) do
    local known
    for _, p in ipairs(L) do if near(p.z, q.z, 1e-9) then known = p end end
    if known then known.m = known.m + q.m * (k or 1) else L[#L + 1] = { z = q.z, m = q.m * (k or 1) } end
  end
  return L
end
function solve(P, st)
  local n = #P - 1
  if n < 1 then return {} end
  local low = 1
  while G.iszero(P[low]) do low = low + 1 end
  if low > 1 then
    local A = {}
    for i = low, #P do A[#A + 1] = P[i] end
    return merge({ { z = new(0), m = low - 1 } }, solve(A, st))
  end
  if n == 1 then return { { z = G.neg(G.div(P[1], P[2])), m = 1 } } end
  local k = 0
  for i = 2, #P do if not G.iszero(P[i]) then k = Q.gcd(k, i - 1) end end
  if k > 1 and (n > 2 or not allreal(P)) then                  -- Polynom in z^k
    local A = {}
    for i = 1, #P, k do A[#A + 1] = P[i] end
    local L = {}
    for _, w in ipairs(solve(A, st)) do
      for _, z in ipairs(nthroots(w.z, k, st)) do L[#L + 1] = { z = z, m = w.m } end
    end
    return L
  end
  if n == 2 then
    local a, b, c = P[3], P[2], P[1]
    local D = G.sub(G.mul(b, b), G.mul(new(4), G.mul(a, c)))
    local h = G.div(new(1), G.mul(new(2), a))
    if G.iszero(D) then return { { z = G.neg(G.mul(b, h)), m = 2 } } end
    local s = csqrt(D)
    return { { z = G.mul(G.add(G.neg(b), s), h), m = 1 }, { z = G.mul(G.sub(G.neg(b), s), h), m = 1 } }
  end
  local p, F, Z = deflate(P)
  if p then return merge(solve(F, st), solve(p, st)) end
  local g = pgcd(P, derive(P))                                -- mehrfache Nullstellen abspalten
  if not g then return Z or numeric(P) end
  if #g == 1 then return numeric(P, true) end
  return merge(solve((pdiv(P, g)), st), solve(g, st))
end

P.clean, P.add, P.mul, P.div, P.derive, P.gcd, P.exact, P.isreal = clean, padd, pmul, pdiv, derive, pgcd, isexact, allreal
P.solve, P.nthroots, P.sqrt, P.rroot, P.near = solve, nthroots, csqrt, rroot, near
return P
