-- hhgym-cas-euclidean.lua -- euklidischer Algorithmus und Kettenbrueche
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   E.steps(48, 18)        { {a=48,b=18,q=2,r=12}, {a=18,b=12,q=1,r=6}, {a=12,b=6,q=2,r=0} }, ggT 6
--   E.back(steps)          Rueckwaerts einsetzen: { {i=2, s=1, t=-1}, {i=1, s=-1, t=3} },
--                          jede Zeile heisst ggT = s*a_i + t*b_i mit den Zahlen aus Schritt i
--   E.bezout(48, 18)       ggT, s, t mit ggT = s*48 + t*18
--   E.squares(48, 18)      Quadrate, die das Rechteck auslegen: { {x=,y=,size=,step=}, ... }
--   E.table(48, 18)        erweiterter Algorithmus vorwaerts: { {r=, q=, s=, t=}, ... } mit r = s*a + t*b
--   E.subtractions(48, 18) Paare beim wiederholten Abziehen: { {48,18}, {30,18}, ..., {6,0} }
--   E.count(48, 18)        ggT, Zahl der Divisionen, Zahl der Subtraktionen
--   E.fraction(n, d)       Kettenbruch von n/d: { 2, 1, 2 }
--   E.root(n, k)           Kettenbruch von sqrt(n): k Glieder, Laenge der Periode
--   E.real(x, k)           hoechstens k Glieder zu einer Gleitkommazahl
--   E.convergents(c)       Naeherungsbrueche { {p=, q=}, ... } zu den Gliedern c
local E = {}
local max, min, floor, abs = math.max, math.min, math.floor, math.abs

function E.steps(a, b)
  local L = {}
  while b ~= 0 do
    L[#L + 1] = { a = a, b = b, q = a // b, r = a % b }
    a, b = b, a % b
  end
  return L, a
end
function E.back(L)
  local n = #L
  if n < 2 then return { { i = 1, s = 0, t = 1 } } end
  local s, t = 1, -L[n - 1].q
  local B = { { i = n - 1, s = s, t = t } }
  for i = n - 2, 1, -1 do
    s, t = t, s - L[i].q * t
    B[#B + 1] = { i = i, s = s, t = t }
  end
  return B
end
function E.bezout(a, b)
  local L, g = E.steps(a, b)
  if #L == 0 then return g, 1, 0 end
  local B = E.back(L)
  return g, B[#B].s, B[#B].t
end
function E.table(a, b)
  local L = { { r = a, s = 1, t = 0 }, { r = b, s = 0, t = 1 } }
  while L[#L].r ~= 0 do
    local u, v = L[#L - 1], L[#L]
    v.q = u.r // v.r
    L[#L + 1] = { r = u.r % v.r, s = u.s - v.q * v.s, t = u.t - v.q * v.t }
  end
  return L, L[#L - 1]
end
function E.subtractions(a, b)
  local L = { { a, b } }
  while a > 0 and b > 0 and #L < 1000 do
    if a >= b then a = a - b else b = b - a end
    L[#L + 1] = { a, b }
  end
  return L
end
function E.count(a, b)
  local L, g = E.steps(max(a, b), min(a, b))
  local n = 0
  for _, e in ipairs(L) do n = n + e.q end
  return g, #L, n
end
function E.fraction(n, d)
  local c = {}
  while d ~= 0 do c[#c + 1] = n // d; n, d = d, n % d end
  return c
end
function E.root(n, k)
  local a0 = floor(math.sqrt(n))
  while a0 * a0 > n do a0 = a0 - 1 end
  while (a0 + 1) * (a0 + 1) <= n do a0 = a0 + 1 end
  local c = { a0 }
  if a0 * a0 == n then return c, 0 end
  local m, d, a, period = 0, 1, a0, 0
  repeat
    m = d * a - m
    d = (n - m * m) // d
    a = (a0 + m) // d
    period = period + 1
    if #c < k then c[#c + 1] = a end
  until a == 2 * a0
  for i = #c + 1, k do c[i] = c[i - period] end
  return c, period
end
function E.real(x, k)
  local c, e = {}, 1e-15 * max(1, abs(x))                 -- e: Unsicherheit der Zahl
  for i = 1, k do
    local a = floor(x + e)
    c[i] = math.tointeger(a)
    local r = x - a
    if r <= 2 * e then break end
    x, e = 1 / r, e / (r * r)
    if e > 0.01 then break end
  end
  return c
end
function E.convergents(c)
  local L, p0, q0, p1, q1 = {}, 0, 1, 1, 0
  for i, a in ipairs(c) do
    p0, q0, p1, q1 = p1, q1, a * p1 + p0, a * q1 + q0
    L[i] = { p = p1, q = q1 }
  end
  return L
end
function E.squares(a, b)
  local S, x, y, w, h, k = {}, 0, 0, a, b, 0
  while w > 0 and h > 0 do
    k = k + 1
    if w >= h then
      for _ = 1, w // h do S[#S + 1] = { x = x, y = y, size = h, step = k } x = x + h end
      w = w % h
    else
      for _ = 1, h // w do S[#S + 1] = { x = x, y = y, size = w, step = k } y = y + w end
      h = h % w
    end
  end
  return S, k
end
return E
