-- hhgym-cas-rootfinding.lua -- Nullstellenverfahren mit allen Zwischenschritten
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local S = require('hhgym-cas-rootfinding')
--   r = S.run{method=, f=, df=, ddf=, x0=, x1=, a=, b=, steps=, tol=, ftol=, round=}
--     method   "newton", "simplified newton", "halley" (Startwert x0), "secant" (x0, x1),
--              "fixed point", "steffensen" (Startwert x0, Funktion g; f = g(x) - x, df dazu),
--              "bisection", "regula falsi", "illinois", "brent" (Intervall a, b)
--     steps    Zahl der Schritte; tol: Ende, wenn sich x um weniger aendert (Intervallverfahren:
--              wenn das Intervall schmaler ist); ftol: Ende, wenn |f(x)| kleiner ist
--     round    mit Zwischenwerten rechnen, die auf so viele Stellen gerundet sind
--   r.x        { {n=, x=, f=, df=, ddf=}, ... } Naeherungen in der Reihenfolge ihrer Entstehung
--   r.rec      { {n=, a=, b=, fa=, fb=, x=, f=, left=, kind=}, ... } Schritte der Intervallverfahren;
--              left = true: weiter mit [a, x]; kind (brent): "bisection", "secant", "interpolation"
--   r.a, r.b   letztes Intervall;  r.root  Nullstelle auf Maschinengenauigkeit, wenn eine gefunden wurde
--   r.status   "steps", "tolerance", "exact", "flat" (Ableitung oder Nenner null), "cycle" (mit r.period),
--              "diverges", "undefined", "no sign change"
--   S.family[method] = "open" | "secant" | "bracket" | "fixed"
--   S.aitken(x)      beschleunigte Folge zu { x0, x1, ... }, zwei Glieder kuerzer
--   S.order(e)       geschaetzte Konvergenzordnung zu den Fehlern { e0, e1, ... }: p[i] ab i = 3
--   S.contraction(g, dg, a, b)    lo, hi, q: Bildbereich und groesstes |g'| auf [a, b] (abgetastet)
--   S.system{f=, g=, fx=, fy=, gx=, gy=, x=, y=, steps=, tol=, round=}   Newton mit zwei Variablen:
--                    r.x = { {n=, x=, y=, f=, g=, fx=, fy=, gx=, gy=, dx=, dy=}, ... }, r.status
--   S.durandkerner(c, n, radius)   alle Nullstellen des Polynoms c[1] + c[2] x + ...: { [0]={{re,im},..}, {..} };
--                    Koeffizienten: Zahlen oder {re, im}; S.durandkerner(c, n, radius, tol): Ende, sobald sich nichts mehr bewegt
--   S.edge(test, a, b)   Rand des Bereichs, in dem test(x) gilt; test(a) gilt, test(b) nicht
local S = {}
local N = require("hhgym-cas-num")
local abs, max, min, huge = math.abs, math.max, math.min, math.huge
S.family = { newton = "open", ["simplified newton"] = "open", halley = "open", ["fixed point"] = "fixed", steffensen = "fixed", secant = "secant",
  bisection = "bracket", ["regula falsi"] = "bracket", illinois = "bracket", brent = "bracket" }
S.steps = { newton = 4, ["simplified newton"] = 5, halley = 3, ["fixed point"] = 8, steffensen = 3, secant = 4, bisection = 5, ["regula falsi"] = 4, illinois = 4, brent = 5 }
local finite = require("hhgym-cas-real").finite

local function polish(f, x, a, b)            -- Nullstelle nahe x auf volle Genauigkeit
  if not finite(x) or not finite(f(x)) then return nil end
  if f(x) == 0 then return x end
  if a and finite(f(a)) and finite(f(b)) and f(a) * f(b) < 0 then return N.brent(f, a, b, 1e-16) end
  local h = 1e-12 * max(1, abs(x))
  for _ = 1, 60 do
    local u, v = f(x - h), f(x + h)
    if finite(u) and finite(v) and u * v <= 0 then
      if u == 0 then return x - h elseif v == 0 then return x + h end
      return N.brent(f, x - h, x + h, 1e-16)
    end
    h = h * 1.8
    if h > 0.05 * max(1, abs(x)) then break end
  end
end

function S.run(o)
  local method, f0 = o.method, o.f
  local p = o.round and 10 ^ o.round
  local function rd(x) return p and finite(x) and (x >= 0 and math.floor(x * p + 0.5) or -math.floor(-x * p + 0.5)) / p or x end
  local function f(x) return rd(f0(x)) end
  local limit = o.steps or (o.tol or o.ftol) and 60 or S.steps[method]
  local r = { method = method, x = {}, rec = {}, status = "steps", family = S.family[method] }
  local function small(x, y) return o.tol and abs(x - y) < o.tol end
  local function fsmall(v) return o.ftol and abs(v) < o.ftol end

  if r.family == "bracket" then
    local a, b = min(o.a, o.b), max(o.a, o.b)
    local fa, fb = f(a), f(b)
    r.a, r.b, r.a0, r.b0 = a, b, a, b
    if not finite(fa) or not finite(fb) then r.status = "undefined" return r end
    if fa == 0 or fb == 0 then
      r.status, r.root = "exact", fa == 0 and a or b
      r.x[1] = { n = 0, x = r.root, f = 0 }
      return r
    end
    if fa * fb > 0 then r.status = "no sign change" return r end
    r.root = N.brent(f0, a, b, 1e-16)
    local wa, wb, last = fa, fb, nil                 -- Gewichte (illinois)
    local B = { b = b, fb = fb, c = a, fc = fa, a = a, fa = fa, d = b - a, e = b - a }      -- brent
    for n = 1, limit do
      local e = { n = n, a = a, b = b, fa = fa, fb = fb, wa = wa, wb = wb }
      if method == "bisection" then e.x = rd((a + b) / 2)
      elseif method == "brent" then
        if B.fb * B.fc > 0 then B.c, B.fc, B.d, B.e = B.a, B.fa, B.b - B.a, B.b - B.a end
        if abs(B.fc) < abs(B.fb) then B.a, B.b, B.c, B.fa, B.fb, B.fc = B.b, B.c, B.b, B.fb, B.fc, B.fb end
        local m = (B.c - B.b) / 2
        e.kind = "bisection"
        local d = m
        if abs(B.fa) > abs(B.fb) then
          local s, u, v = B.fb / B.fa
          local kind
          if B.a == B.c then u, v, kind = 2 * m * s, 1 - s, "secant"
          else
            local q, t = B.fa / B.fc, B.fb / B.fc
            u, v, kind = s * (2 * m * q * (q - t) - (B.b - B.a) * (t - 1)), (q - 1) * (t - 1) * (s - 1), "interpolation"
          end
          if u > 0 then v = -v end
          u = abs(u)
          if 2 * u < min(3 * m * v - 1e-16, abs(B.e * v)) then B.e, d, e.kind = B.d, u / v, kind else B.e = m end
        else B.e = m end
        B.d = d
        B.a, B.fa = B.b, B.fb
        B.b = rd(B.b + d)
        e.x = B.b
      else
        e.x = rd(a - wa * (b - a) / (wb - wa))
      end
      e.f = f(e.x)
      if not finite(e.f) then r.status = "undefined" break end
      B.fb = method == "brent" and e.f or B.fb
      r.rec[#r.rec + 1] = e
      r.x[#r.x + 1] = { n = n, x = e.x, f = e.f }
      if e.f == 0 then r.status, r.a, r.b = f0(e.x) == 0 and "exact" or "tolerance", e.x, e.x break end
      local stuck = e.x <= a or e.x >= b                       -- nur bei gerundeter Rechnung
      e.left = e.f * fa < 0
      local before = r.x[#r.x - 1]
      if e.left then
        b, fb, wb = e.x, e.f, e.f
        if method == "illinois" and last == "left" then wa = wa / 2 else wa = fa end
        last = "left"
      else
        a, fa, wa = e.x, e.f, e.f
        if method == "illinois" and last == "right" then wb = wb / 2 else wb = fb end
        last = "right"
      end
      r.a, r.b = a, b
      if fsmall(e.f) or small(a, b) or method ~= "bisection" and before and small(before.x, e.x) or stuck then r.status = "tolerance" break end
    end
    return r
  end

  -- Verfahren mit einem oder zwei Startwerten
  local x, slope = rd(o.x0), nil
  local function put(n, v)
    local e = { n = n, x = v, f = f(v) }
    if o.df then e.df = rd(o.df(v)) end
    if o.ddf then e.ddf = rd(o.ddf(v)) end
    r.x[#r.x + 1] = e
    return e
  end
  local e = put(0, x)
  if r.family == "secant" then e = put(1, rd(o.x1)) end
  local function done(v) if v == 0 then r.status = "exact" elseif fsmall(v) then r.status = "tolerance" else return false end return true end
  if not finite(e.f) then r.status = "undefined" return r end
  if not done(e.f) then
    for _ = 1, limit do
      local y, u, v
      if method == "newton" then u, v = e.f, e.df
      elseif method == "simplified newton" then slope = slope or e.df; u, v = e.f, slope
      elseif method == "halley" then u, v = 2 * e.f * e.df, 2 * e.df * e.df - e.f * e.ddf
      elseif method == "fixed point" then u, v = -e.f, 1
      elseif method == "steffensen" then
        local y1 = rd(o.g(e.x))
        u, v = e.f * e.f, rd(o.g(y1)) - 2 * y1 + e.x
      else
        local q = r.x[#r.x - 1]
        u, v = e.f * (e.x - q.x), e.f - q.f
      end
      if not finite(v) then r.status = "undefined" break end
      if abs(v) <= 1e-13 * max(1, abs(u)) and #r.x > 1 and abs(e.x - r.x[#r.x - 1].x) < 1e-6 * max(1, abs(e.x)) then r.status = "tolerance" break end
      if abs(v) <= 1e-13 * max(1, abs(u)) then r.status = "flat" break end
      y = rd(e.x - u / v)
      local q = e
      e = put(q.n + 1, y)
      if not finite(e.f) then r.status = "undefined" break end
      if done(e.f) then break end
      if abs(y) > 1e8 * max(1, abs(o.x0)) then r.status = "diverges" break end
      if small(q.x, y) or q.x == y then r.status = "tolerance" break end
      if r.family == "open" or r.family == "fixed" then
        for i = 1, #r.x - 2 do
          if abs(r.x[i].x - y) < 1e-9 * max(1, abs(y)) and abs(e.f) > 1e-7 then r.status, r.period = "cycle", #r.x - i end
        end
        if r.status == "cycle" then break end
      end
    end
  end
  local w, k = r.x[#r.x].x, #r.x
  if (r.status == "steps" or r.status == "flat") and k >= 4 then       -- Schritte und Werte werden immer groesser
    local away = true
    for i = k - 1, k do
      local d, e = abs(r.x[i].x - r.x[i - 1].x), abs(r.x[i - 1].x - r.x[i - 2].x)
      away = away and d > 1.2 * e and abs(r.x[i].f) > abs(r.x[i - 1].f)
    end
    if away then r.status = "diverges" end
  end
  if o.round and r.status == "exact" and f0(w) ~= 0 then r.status = "tolerance" end
  if r.status ~= "cycle" and r.status ~= "flat" and r.status ~= "undefined" then
    r.root = polish(f0, w)
    if not r.root and not o.inner and finite(w) and (r.status == "steps" or r.status == "tolerance") then      -- unterwegs: genau weiterrechnen
      local z = S.run { method = method == "secant" and "secant" or "newton", f = f0, df = o.df, x0 = method == "secant" and r.x[#r.x - 1].x or w, x1 = w, steps = 60, tol = 1e-13 * max(1, abs(w)), inner = true }
      if (z.status == "tolerance" or z.status == "exact") then r.root = polish(f0, z.x[#z.x].x) or z.status == "exact" and z.x[#z.x].x or nil end
      if not r.root and z.status == "tolerance" then                                       -- doppelte Nullstelle
        local y = z.x[#z.x].x
        local g = math.floor(y * 1e6 + 0.5) / 1e6
        if f0(g) == 0 then r.root = g elseif abs(f0(y)) < 1e-12 then r.root = y end
      end
    end
    if not r.root and o.df and (r.status == "tolerance") and abs(f0(w)) < 1e-9 then r.root = w end
  end
  return r
end

function S.aitken(x)
  local L = {}
  for i = 1, #x - 2 do
    local u, v = x[i + 1] - x[i], x[i + 2] - 2 * x[i + 1] + x[i]
    L[i] = v == 0 and x[i + 2] or x[i] - u * u / v
  end
  return L
end
function S.order(e)
  local p = {}
  for i = 3, #e do
    local a, b, c = e[i - 2], e[i - 1], e[i]
    if a > 0 and b > 0 and c > 0 and a ~= b then p[i] = math.log(c / b) / math.log(b / a) end
  end
  return p
end
function S.contraction(g, dg, a, b)
  local lo, hi, q, n = huge, -huge, 0, 2000
  for i = 0, n do
    local x = a + (b - a) * i / n
    local y, d = g(x), dg(x)
    if not finite(y) or not finite(d) then return nil end
    lo, hi, q = min(lo, y), max(hi, y), max(q, abs(d))
  end
  return lo, hi, q
end
function S.system(o)
  local p = o.round and 10 ^ o.round
  local function rd(v) return p and finite(v) and math.floor(v * p + 0.5) / p or v end
  local r = { x = {}, status = "steps" }
  local x, y = rd(o.x), rd(o.y)
  local limit = o.steps or o.tol and 60 or 4
  for n = 0, limit do
    local e = { n = n, x = x, y = y }
    for _, k in ipairs { "f", "g", "fx", "fy", "gx", "gy" } do e[k] = rd(o[k](x, y)) end
    r.x[#r.x + 1] = e
    if not (finite(e.f) and finite(e.g)) then r.status = "undefined" break end
    if e.f == 0 and e.g == 0 then r.status = "exact" break end
    local q = r.x[#r.x - 1]
    if o.tol and q and max(abs(q.dx), abs(q.dy)) < o.tol then r.status = "tolerance" break end
    if max(abs(x), abs(y)) > 1e8 then r.status = "diverges" break end
    if n == limit then break end
    local d = e.fx * e.gy - e.fy * e.gx
    if not finite(d) or abs(d) < 1e-13 then r.status = "flat" break end
    e.dx, e.dy = rd((-e.f * e.gy + e.g * e.fy) / d), rd((-e.g * e.fx + e.f * e.gx) / d)
    x, y = rd(x + e.dx), rd(y + e.dy)
  end
  return r
end

-- Weierstrass (Durand-Kerner): Startwerte gleichmaessig auf einem Kreis, leicht gedreht
function S.durandkerner(c, n, radius, tol)
  local d = #c - 1
  local top = c[#c]
  local a, b = {}, {}                                              -- Real- und Imaginaerteile
  for i = 1, #c do
    if type(top) == "number" and type(c[i]) == "number" then a[i], b[i] = c[i] / top, 0
    else
      local p, q = c[i], top
      if type(p) == "number" then p = { p, 0 } end
      if type(q) == "number" then q = { q, 0 } end
      local m = q[1] * q[1] + q[2] * q[2]
      a[i], b[i] = (p[1] * q[1] + p[2] * q[2]) / m, (p[2] * q[1] - p[1] * q[2]) / m
    end
  end
  if not radius then
    local m = 0
    for i = 1, d do m = max(m, (b[i] == 0 and abs(a[i]) or math.sqrt(a[i] ^ 2 + b[i] ^ 2)) ^ (1 / (d + 1 - i))) end
    radius = max(m, 1e-3)
  end
  local mid, up = -a[d] / d, -b[d] / d                                            -- Schwerpunkt der Nullstellen
  local Z = {}
  for k = 1, d do
    local w = 2 * math.pi * (k - 1) / d + 0.5 / d * math.pi + 0.1
    Z[k] = { mid + radius * math.cos(w), up + radius * math.sin(w) }
  end
  local L = { [0] = Z }
  for i = 1, n do
    local W, step = {}, 0
    for k = 1, d do
      local x, y = L[i - 1][k][1], L[i - 1][k][2]
      local u, v = 1, 0
      for j = d, 1, -1 do u, v = u * x - v * y + a[j], u * y + v * x + b[j] end
      local s, t = 1, 0
      for j = 1, d do
        if j ~= k then
          local q = L[i - 1][j]
          local g, h = x - q[1], y - q[2]
          s, t = s * g - t * h, s * h + t * g
        end
      end
      local m = s * s + t * t
      if m == 0 then m = 1e-300 end
      local g, h = (u * s + v * t) / m, (v * s - u * t) / m
      W[k] = { x - g, y - h }
      step = max(step, abs(g), abs(h))
    end
    L[i] = W
    L.change = step
    if tol and step < tol * radius then break end
  end
  return L
end
-- Rand des Bereichs, in dem test(x) gilt: a liegt darin, b nicht
function S.edge(test, a, b)
  for _ = 1, 40 do
    local m = (a + b) / 2
    if test(m) then a = m else b = m end
  end
  return a
end

return S
