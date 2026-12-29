-- hhgym-complex-calc-moebius.lua -- Moebius-Abbildungen w = (az+b)/(cz+d) mit genauen Zahlen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local Mb = require("hhgym-complex-calc-moebius")       Zahlen aus hhgym-cas-gaussian, dazu Mb.inf
--   Mb.new(a, b, c, d) -> M (nil, wenn ad = bc);  M.a .. M.d
--   Mb.apply(M, z), Mb.compose(M, N) (erst N, dann M), Mb.inverse(M), Mb.det(M)
--   Mb.standard(z1, z2, z3)                        bildet z1, z2, z3 auf 0, 1, unendlich ab (Doppelverhaeltnis)
--   Mb.through(Z, W)                               bildet Z[1..3] auf W[1..3] ab
--   Mb.simplify(M)                                 gemeinsame Faktoren und Nenner entfernen
--   Mb.invariant(M) -> t                           (a+d)^2/(ad-bc)
--   Mb.kind(M) -> identity, parabolic, elliptic, hyperbolic, loxodromic
--   Mb.image(M, s) -> s'                           genaues Bild von Kreis {kind="circle", c=, r=} oder
--                                                  Gerade {kind="line", p=, q=, d=}: px+qy=d
local G = require("hhgym-cas-gaussian")
local M = {}
local inf = { infinite = true }
M.inf = inf
local new, mul, add, sub = G.new, G.mul, G.add, G.sub

function M.det(m) return sub(mul(m.a, m.d), mul(m.b, m.c)) end
function M.new(a, b, c, d)
  local m = { a = a, b = b, c = c, d = d }
  if G.iszero(M.det(m)) then return nil end
  return m
end
function M.apply(m, z)
  if z == inf then
    if G.iszero(m.c) then return inf end
    return G.div(m.a, m.c)
  end
  local q = add(mul(m.c, z), m.d)
  if G.iszero(q) then return inf end
  return G.div(add(mul(m.a, z), m.b), q)
end
function M.compose(m, n)
  return M.new(add(mul(m.a, n.a), mul(m.b, n.c)), add(mul(m.a, n.b), mul(m.b, n.d)),
    add(mul(m.c, n.a), mul(m.d, n.c)), add(mul(m.c, n.b), mul(m.d, n.d)))
end
function M.inverse(m) return M.new(m.d, G.neg(m.b), G.neg(m.c), m.a) end
function M.standard(p, q, r)
  local o, l = new(0), new(1)
  if p == inf then return M.new(o, sub(q, r), l, G.neg(r)) end
  if q == inf then return M.new(l, G.neg(p), l, G.neg(r)) end
  if r == inf then return M.new(l, G.neg(p), o, sub(q, p)) end
  local a, c = sub(q, r), sub(q, p)
  return M.new(a, G.neg(mul(a, p)), c, G.neg(mul(c, r)))
end
function M.through(Z, W)
  local s, t = M.standard(Z[1], Z[2], Z[3]), M.standard(W[1], W[2], W[3])
  if not s or not t then return nil end
  return M.simplify(M.compose(M.inverse(t), s))
end
function M.simplify(m)
  local f = not G.iszero(m.c) and m.c or m.d
  if not G.iszero(m.a) and G.iszero(m.b) and G.iszero(m.c) then f = m.d end
  local L, n = {}, 1
  for _, k in ipairs { "a", "b", "c", "d" } do
    L[k] = G.div(m[k], f)
    for _, x in ipairs { L[k].re, L[k].im } do
      for _, q in pairs(x.t or {}) do                           -- kleinstes gemeinsames Vielfaches der Nenner
        local a, b = n, q.d
        while b ~= 0 do a, b = b, a % b end
        n = n // a * q.d
      end
    end
  end
  if n > 1 and n < 1000 then for k, z in pairs(L) do L[k] = mul(z, new(n)) end end
  return L
end
function M.invariant(m)
  local s = add(m.a, m.d)
  return G.div(mul(s, s), M.det(m))
end
function M.kind(m)
  if G.iszero(m.b) and G.iszero(m.c) and G.iszero(sub(m.a, m.d)) then return "identity" end
  local x, y = G.xy(M.invariant(m))
  if math.abs(y) > 1e-9 * (1 + math.abs(x)) or x < -1e-9 then return "loxodromic" end
  if math.abs(x - 4) < 1e-9 then return "parabolic" end
  return x < 4 and "elliptic" or "hyperbolic"
end
-- Kreis oder Gerade: A z zq + B z + Bq zq + D = 0
local function twice(z) return G.radd(z.re, z.re) end
function M.image(m, s)
  local A, B, D
  if s.kind == "circle" then
    A, B = G.real(1), G.neg(G.conj(s.c))
    D = G.rsub(mul(s.c, G.conj(s.c)).re, G.rmul(s.r, s.r))
  else A, B, D = G.real(0), new(s.p, G.rneg(s.q)), G.rneg(G.radd(s.d, s.d)) end
  local a, b, c, d = m.a, m.b, m.c, m.d
  local ca, cb, cc = G.conj(a), G.conj(b), G.conj(c)
  local function sq(z) return mul(z, G.conj(z)).re end
  local A1 = G.radd(G.rsub(G.rmul(A, sq(d)), twice(mul(B, mul(d, cc)))), G.rmul(D, sq(c)))
  local D1 = G.radd(G.rsub(G.rmul(A, sq(b)), twice(mul(B, mul(b, ca)))), G.rmul(D, sq(a)))
  local B1 = add(sub(mul(B, mul(d, ca)), mul(new(A), mul(d, cb))), sub(mul(G.conj(B), mul(cb, c)), mul(new(D), mul(c, ca))))
  if G.iszero(new(A1)) or math.abs(G.rvalue(A1)) < 1e-10 then
    return { kind = "line", p = B1.re, q = G.rneg(B1.im), d = G.rneg(G.rdiv(D1, G.real(2))) }
  end
  local r = G.rdiv(G.rsqrt(G.rsub(sq(B1), G.rmul(A1, D1))), A1)
  if G.rvalue(r) < 0 then r = G.rneg(r) end
  return { kind = "circle", c = G.neg(G.div(G.conj(B1), new(A1))), r = r, sign = 1 }
end
return M
