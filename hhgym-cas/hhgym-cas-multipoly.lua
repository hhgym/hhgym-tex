-- hhgym-cas-multipoly.lua -- Polynome in beliebig vielen Variablen mit Bruechen als Koeffizienten
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local M = require('hhgym-cas-multipoly')
--   M.new(3), M.new(q)          Konstante aus ganzer Zahl oder Bruch;  M.var("x", k)  Potenz einer Variablen
--   + - * ^ == , unaeres Minus  auch gemischt mit ganzen Zahlen und Bruechen (== nur unter Polynomen)
--   p:iszero(), p:const()       Wert als Bruch, wenn keine Variable vorkommt, sonst nil
--   p:degree(v), p:total(), p:vars()        Grad in v, Gesamtgrad, Liste der Variablen (alphabetisch)
--   p:coeffs(v)                 { [0]=, [1]=, .. } Koeffizienten der Potenzen von v (Polynome ohne v), Grad
--   M.fromcoeffs(C, v)          Umkehrung;  p:diff(v), p:subst(v, q), p:eval{ x = Lua-Zahl, .. }
--   p:terms()                   Liste { c = Bruch, e = { x = 2, y = 1 } }, hoechster Gesamtgrad zuerst, dann alphabetisch
--   M.divide(p, q)              Quotient, wenn die Division aufgeht, sonst nil
--   M.gcd(p, q)                 groesster gemeinsamer Teiler: ganzzahlige teilerfremde Koeffizienten, erster positiv
--   c, r = p:primitive()        p = c r mit Bruch c und ganzzahligem r wie bei gcd
--   M.resultant(p, q, v)
local M = {}
M.__index = M
local Q = require("hhgym-cas-rational")
local I = require("hhgym-cas-integer")
local zero, one = Q.new(0), Q.new(1)

-- p.t: Schluessel des Monoms -> { c = Bruch, e = { Variable = Hochzahl } }
local function key(e)
  local L = {}
  for v, k in pairs(e) do L[#L + 1] = v .. "^" .. k end
  table.sort(L)
  return table.concat(L, "*")
end
local function make(t) return setmetatable({ t = t }, M) end
function M.is(p) return getmetatable(p) == M end
function M.new(c)
  if M.is(c) then return c end
  c = Q.lift(c)
  return make(Q.iszero(c) and {} or { [""] = { c = c, e = {} } })
end
function M.var(v, k)
  if k == 0 then return M.new(1) end
  local e = { [v] = k or 1 }
  return make { [key(e)] = { c = one, e = e } }
end
local lift = M.new
local function put(t, k, c, e)
  local s = t[k]
  if s then c = s.c + c end
  if Q.iszero(c) then t[k] = nil else t[k] = { c = c, e = e } end
end
local function add(a, b, sign)
  a, b = lift(a), lift(b)
  local t = {}
  for k, s in pairs(a.t) do t[k] = s end
  for k, s in pairs(b.t) do put(t, k, sign < 0 and -s.c or s.c, s.e) end
  return make(t)
end
function M.__add(a, b) return add(a, b, 1) end
function M.__sub(a, b) return add(a, b, -1) end
function M.__unm(a) return add(0, a, -1) end
function M.__mul(a, b)
  a, b = lift(a), lift(b)
  local t = {}
  for i, s in pairs(a.t) do
    for j, u in pairs(b.t) do
      if i == "" then put(t, j, s.c * u.c, u.e)
      elseif j == "" then put(t, i, s.c * u.c, s.e)
      else
        local e = {}
        for v, k in pairs(s.e) do e[v] = k end
        for v, k in pairs(u.e) do e[v] = (e[v] or 0) + k end
        put(t, key(e), s.c * u.c, e)
      end
    end
  end
  return make(t)
end
function M.__pow(a, n)
  local r = M.new(1)
  while n > 0 do
    if n % 2 == 1 then r = r * a end
    n = n // 1 // 2
    if n > 0 then a = a * a end
  end
  return r
end
function M.__eq(a, b)
  for k, s in pairs(a.t) do if not b.t[k] or b.t[k].c ~= s.c then return false end end
  for k in pairs(b.t) do if not a.t[k] then return false end end
  return true
end
function M:iszero() return next(self.t) == nil end
function M:const()
  local k, s = next(self.t)
  if not k then return zero end
  if k == "" and next(self.t, k) == nil then return s.c end
end
function M:degree(v) local d = 0 for _, s in pairs(self.t) do d = math.max(d, s.e[v] or 0) end return d end
local function weight(e) local d = 0 for _, k in pairs(e) do d = d + k end return d end
function M:total() local d = 0 for _, s in pairs(self.t) do d = math.max(d, weight(s.e)) end return d end
function M:vars()
  local seen, L = {}, {}
  for _, s in pairs(self.t) do for v in pairs(s.e) do if not seen[v] then seen[v] = true L[#L + 1] = v end end end
  table.sort(L)
  return L
end
-- a vor b: groesserer Gesamtgrad, dann hoehere Potenz der ersten Variablen
local function before(a, b, V)
  local p, q = weight(a), weight(b)
  if p ~= q then return p > q end
  for _, v in ipairs(V) do
    local x, y = a[v] or 0, b[v] or 0
    if x ~= y then return x > y end
  end
  return false
end
function M:terms()
  local L, V = {}, self:vars()
  for _, s in pairs(self.t) do L[#L + 1] = s end
  table.sort(L, function(a, b) return before(a.e, b.e, V) end)
  return L
end
local function leading(p, V)
  local m
  for _, s in pairs(p.t) do if not m or before(s.e, m.e, V) then m = s end end
  return m
end
function M:lead() return leading(self, self:vars()) end
function M:coeffs(v)
  local C, d = {}, 0
  for _, s in pairs(self.t) do
    local k, e = s.e[v] or 0, {}
    for w, n in pairs(s.e) do if w ~= v then e[w] = n end end
    C[k] = C[k] or {}
    put(C[k], key(e), s.c, e)
    d = math.max(d, k)
  end
  for k = 0, d do C[k] = make(C[k] or {}) end
  return C, d
end
function M.fromcoeffs(C, v)
  local t = {}
  for k, c in pairs(C) do
    for _, s in pairs(lift(c).t) do
      local e = {}
      for w, n in pairs(s.e) do e[w] = n end
      if k > 0 then e[v] = (e[v] or 0) + k end
      put(t, key(e), s.c, e)
    end
  end
  return make(t)
end
function M:diff(v)
  local C, d = self:coeffs(v)
  local D = {}
  for k = 1, d do D[k - 1] = C[k] * k end
  return M.fromcoeffs(D, v)
end
function M:subst(v, q)                     -- Horner; q: Polynom oder etwas anderes mit + und *
  local C, d = self:coeffs(v)
  local r = C[d]
  for k = d - 1, 0, -1 do r = r * q + C[k] end
  return r
end
function M:eval(values)
  local r = 0.0
  for _, s in pairs(self.t) do
    local m = Q.value(s.c)
    for v, k in pairs(s.e) do m = m * (values[v] or 0 / 0) ^ k end
    r = r + m
  end
  return r
end
function M:primitive()
  if self:iszero() then return zero, self end
  local g, m
  for _, s in pairs(self.t) do
    local n, d = Q.parts(s.c)
    g, m = g and I.gcd(g, n) or n:abs(), m and I.lcm(m, d) or d
  end
  local c = Q.new(g, m)
  if Q.cmp(self:lead().c, 0) < 0 then c = -c end
  return c, self * (one / c)
end

------------------------------------------------------------------------
-- Division und groesster gemeinsamer Teiler
------------------------------------------------------------------------
function M.divide(a, b)
  a, b = lift(a), lift(b)
  if b:iszero() then return nil end
  local c = b:const()
  if c then return a * (one / c) end
  local seen, V = {}, {}
  for _, p in ipairs { a, b } do for _, v in ipairs(p:vars()) do seen[v] = true end end
  for v in pairs(seen) do V[#V + 1] = v end
  table.sort(V)
  for _, v in ipairs(V) do if b:degree(v) > a:degree(v) then return a:iszero() and a or nil end end
  local l, q, r = leading(b, V), {}, a
  while not r:iszero() do
    local m = leading(r, V)
    local e = {}
    for v, k in pairs(m.e) do e[v] = k end
    for v, k in pairs(l.e) do
      local n = (e[v] or 0) - k
      if n < 0 then return nil end
      e[v] = n > 0 and n or nil
    end
    local k, c = key(e), m.c / l.c
    q[k] = { c = c, e = e }
    r = r - make { [k] = q[k] } * b
  end
  return make(q)
end
local gcd
local function content(p, v)               -- ggT der Koeffizienten von v
  local C, d = p:coeffs(v)
  local g = C[d]
  for k = d - 1, 0, -1 do
    if g:const() then return M.new(1) end
    if not C[k]:iszero() then g = gcd(g, C[k]) end
  end
  return g:const() and M.new(1) or g
end
M.content = content
-- Pseudorest: lc(b)^k a = q b + r in der Variablen v
local function pseudorest(a, b, v)
  local B, m = b:coeffs(v)
  while not a:iszero() do
    local A, n = a:coeffs(v)
    if n < m then break end
    a = a * B[m] - b * (A[n] * M.var(v, n - m))
  end
  return a
end
local function normal(p) local _, r = p:primitive() return r end
-- Schnelltest: ganze Zahlen fuer alle Variablen bis auf v eingesetzt, Rest modulo der Primzahl 2147483629. Bleibt der
-- Grad erhalten und ist der ggT dort konstant, dann haben a und b keinen gemeinsamen Teiler, der v enthaelt.
local PRIME = 2147483629
local function image(p, v)
  local r, d = {}, p:degree(v)
  for i = 1, d + 1 do r[i] = 0 end
  for _, s in pairs(p.t) do
    local c = s.c.n or s.c.N % PRIME
    c = type(c) == "table" and c:small() or c % PRIME
    for w, k in pairs(s.e) do
      if w ~= v then
        local x = 7
        for i = 1, #w do x = (x * 131 + w:byte(i)) % 1000003 end
        for _ = 1, k do c = c * x % PRIME end
      end
    end
    local i = (s.e[v] or 0) + 1
    r[i] = (r[i] + c) % PRIME
  end
  return r
end
local function coprime(a, b, v)            -- a, b ganzzahlig
  local r, s = image(a, v), image(b, v)
  if r[#r] == 0 or s[#s] == 0 then return false end
  while #s > 1 do
    local f, m, g, y = 1, 0, s[#s], PRIME  -- f: Kehrwert des Leitkoeffizienten
    while y ~= 0 do local q = g // y g, y, f, m = y, g - q * y, m, f - q * m end
    f = f % PRIME
    while #r >= #s do
      local c, n = r[#r] * f % PRIME, #r - #s
      for i, z in ipairs(s) do r[n + i] = (r[n + i] - c * z) % PRIME end
      while r[#r] == 0 do r[#r] = nil end
    end
    r, s = s, r
  end
  return #s == 1
end
function gcd(a, b)
  if a:iszero() then return normal(b) end
  if b:iszero() then return normal(a) end
  if a:const() or b:const() then return M.new(1) end
  a, b = normal(a), normal(b)
  if a == b then return a end
  for _, v in ipairs(a:vars()) do if b:degree(v) == 0 then return gcd(content(a, v), b) end end
  for _, v in ipairs(b:vars()) do if a:degree(v) == 0 then return gcd(a, content(b, v)) end end
  local best                               -- Hauptvariable mit kleinstem Grad
  for _, v in ipairs(a:vars()) do
    local d = math.min(a:degree(v), b:degree(v))
    if not best or d < best[2] then best = { v, d } end
  end
  local v = best[1]
  local ca, cb = content(a, v), content(b, v)
  local g = gcd(ca, cb)
  a, b = M.divide(a, ca), M.divide(b, cb)
  if coprime(a, b, v) then return normal(g) end
  if a:degree(v) < b:degree(v) then a, b = b, a end
  while not b:iszero() do
    if b:degree(v) == 0 then return normal(g) end
    local r = pseudorest(a, b, v)
    if not r:iszero() then r = normal(M.divide(r, content(r, v))) end
    a, b = b, r
  end
  return normal(g * a)
end
function M.gcd(a, b) return gcd(lift(a), lift(b)) end
-- Resultante als Determinante der Sylvester-Matrix, ohne Brueche nach Bareiss
function M.resultant(p, q, v)
  local A, m = p:coeffs(v)
  local B, n = q:coeffs(v)
  local N, S, sign, last = m + n, {}, 1, M.new(1)
  if N == 0 then return M.new(1) end
  for i = 1, N do
    S[i] = {}
    for j = 1, N do
      local c = i <= n and A[m - j + i] or i > n and B[n - j + i - n]
      S[i][j] = c or M.new(0)
    end
  end
  for k = 1, N - 1 do
    local s = k
    while s <= N and S[s][k]:iszero() do s = s + 1 end
    if s > N then return M.new(0) end
    if s ~= k then S[s], S[k], sign = S[k], S[s], -sign end
    for i = k + 1, N do
      for j = k + 1, N do S[i][j] = M.divide(S[i][j] * S[k][k] - S[i][k] * S[k][j], last) end
    end
    last = S[k][k]
  end
  return S[N][N] * sign
end
return M
