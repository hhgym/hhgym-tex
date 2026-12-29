-- hhgym-sets-calc-euler.lua -- flaechentreue Euler-Diagramme aus Kreisen oder Ellipsen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local E = require('hhgym-sets-calc-euler')
--   F = E.fit(n, w, form)     w[c] = gewuenschte Groesse des Grundbereichs c = 1 .. 2^n-1
--                             (Bit i-1: in Menge i); form = 'circles' | 'ellipses'
--        F.shapes[i] = {x, y, a, b, winkel in Grad}
--        F.area[c]   = erreichte Flaeche; Summe aller w[c] ist der Massstab
--        F.error     = groesste Abweichung der Anteile (diagError)
--        F.missing, F.extra = Bereiche, die fehlen oder zu viel sind
--   F = E.layout(n, ok)        nur die Lage: ok[c] = true fuer vorhandene Bereiche; F.good
--   E.align(F, ziele)           drehen/spiegeln, so dass die Mittelpunkte den Zielen folgen
--   d = E.distance(r1, r2, A)  Abstand zweier Kreise mit der Schnittflaeche A
--   A = E.lens(r1, r2, d)      Schnittflaeche
--
-- Verfahren: Radien aus den Groessen der Mengen, Abstaende aus den paarweisen
-- Schnitten (exakt fuer zwei Kreise), Anordnung der Mittelpunkte und danach alle
-- Bereiche gemeinsam nach kleinsten Fehlerquadraten (Levenberg-Marquardt).
local E = {}
local N = require("hhgym-cas-num")
local R = require("hhgym-base-regions")
local sqrt, abs, min, max, pi = math.sqrt, math.abs, math.min, math.max, math.pi

function E.lens(r, s, d)
  if d >= r + s then return 0 end
  if d <= abs(r - s) then return pi * min(r, s) ^ 2 end
  local a = (d * d + r * r - s * s) / (2 * d)
  local b = d - a
  local h = sqrt(max(0, r * r - a * a))
  return r * r * math.atan(h, a) + s * s * math.atan(h, b) - d * h
end
function E.distance(r, s, A)
  local full = pi * min(r, s) ^ 2
  if A <= 1e-12 * full then return r + s end
  if A >= full * (1 - 1e-12) then return abs(r - s) end
  local lo, hi = abs(r - s), r + s
  for _ = 1, 100 do
    local m = (lo + hi) / 2
    if E.lens(r, s, m) > A then lo = m else hi = m end
  end
  return (lo + hi) / 2
end

local function has(c, i) return (c >> (i - 1)) & 1 == 1 end

-- Levenberg-Marquardt fuer eine Funktion, die alle Werte auf einmal liefert
local function lsq(model, target, p0, maxit, tol)
  local memo = setmetatable({}, { __mode = "k" })
  local xs = {}
  for i = 1, #target do xs[i] = i end
  return N.lmfit(function(i, q)
    local v = memo[q]
    if not v then v = model(q); memo[q] = v end
    return v[i]
  end, xs, target, nil, p0, { maxit = maxit or 60, hfloor = 1e-3, tol = tol or 1e-12 })
end

local function shapes(n, q, form)
  local L = {}
  for i = 1, n do
    if form == "ellipses" then
      local k = 5 * (i - 1)
      L[i] = { q[k + 1], q[k + 2], abs(q[k + 3]), abs(q[k + 4]), math.deg(q[k + 5]) }
    else
      local k = 3 * (i - 1)
      L[i] = { q[k + 1], q[k + 2], abs(q[k + 3]), abs(q[k + 3]), 0 }
    end
  end
  return L
end
local function areas(n, L)
  local C = {}
  for i, s in ipairs(L) do C[i] = R.ellipse(s[1], s[2], max(s[3], 1e-3), max(s[4], 1e-3), s[5]) end
  local A = R.arrange(C)
  return A:areas(), A
end

function E.fit(n, w, form, quick)
  local total, size, pair = 0, {}, {}
  for c = 1, (1 << n) - 1 do
    local v = max(w[c] or 0, 0)
    total = total + v
    for i = 1, n do
      if has(c, i) then
        size[i] = (size[i] or 0) + v
        for j = i + 1, n do
          if has(c, j) then pair[i * n + j] = (pair[i * n + j] or 0) + v end
        end
      end
    end
  end
  if total <= 0 then return nil end
  -- Gesamtflaeche 1
  local r, D, loose = {}, {}, false
  for i = 1, n do r[i] = sqrt((size[i] or 0) / total / pi) end
  for i = 1, n do
    for j = i + 1, n do
      D[i * n + j] = E.distance(r[i], r[j], (pair[i * n + j] or 0) / total)
      if (pair[i * n + j] or 0) == 0 then loose = true end
    end
  end
  local target = {}
  for c = 1, (1 << n) - 1 do target[c] = max(w[c] or 0, 0) / total end

  -- Mittelpunkte: Abstaende treffen; bei Teilmengen und fremden Mengen genuegen Schranken
  local rng = N.rng(7)
  local best
  for try = 1, n <= 2 and 1 or quick and 2 or 4 do
    local near, far = try % 2 == 1 and 0.5 or 0.93, try % 2 == 1 and 1.08 or 1.03
    local p0 = {}
    for i = 1, n do
      local a = 2 * pi * (i - 1) / n + pi - pi / n + (try - 1) * 0.3
      local s = try == 1 and 0.4 or 0.2 + 0.5 * rng.uniform()
      p0[2 * i - 1], p0[2 * i] = s * math.cos(a), -s * math.sin(a)
    end
    local t0 = {}
    for _ = 1, n * (n - 1) / 2 do t0[#t0 + 1] = 0 end
    local start = p0
    if n == 2 then                          -- zwei Kreise: geschlossen
      local g = D[1 * n + 2]
      if g >= r[1] + r[2] - 1e-12 then g = 1.08 * g elseif g <= abs(r[1] - r[2]) + 1e-12 then g = 0.5 * g end
      start = { -g / 2, 0, g / 2, 0 }
    elseif n > 2 then
      start = lsq(function(q)
        local v = {}
        for i = 1, n do
          for j = i + 1, n do
            local d = sqrt((q[2 * i - 1] - q[2 * j - 1]) ^ 2 + (q[2 * i] - q[2 * j]) ^ 2)
            local g = D[i * n + j]
            local e = d - g
            if g >= r[i] + r[j] - 1e-12 then 
              e = d - far * g                           -- mit Luft, aber nicht weit weg
              if e > 0 then e = 0.2 * e end
            elseif g <= abs(r[i] - r[j]) + 1e-12 then e = max(d - near * g, 0) end
            v[#v + 1] = e
          end
        end
        return v
      end, t0, p0, 80).p
    end
    local q = {}
    for i = 1, n do
      q[#q + 1], q[#q + 2] = start[2 * i - 1], start[2 * i]
      if form == "ellipses" then
        q[#q + 1], q[#q + 2], q[#q + 3] = r[i] * 1.02, r[i] * 0.98, 0.3 * i
      else q[#q + 1] = r[i] end
    end
    local function model(p)
      local a = areas(n, shapes(n, p, form))
      local v = {}
      for c = 1, (1 << n) - 1 do v[c] = a[c] or 0 end
      -- schwache Bindung an den Anfang: fremde Mengen haben sonst keinen festen Ort
      for k = 1, loose and #q or 0 do v[#v + 1] = 3e-4 * (p[k] - q[k]) end
      return v
    end
    local function misfit(p)
      local v, s = model(p), 0
      for c = 1, #target do s = s + (v[c] - target[c]) ^ 2 end
      return s
    end
    local chi, p = misfit(q), q
    if chi > 1e-14 then
      local aim = { table.unpack(target) }
      for _ = 1, loose and #q or 0 do aim[#aim + 1] = 0 end
      local f = lsq(model, aim, q, quick and 20 or form == "ellipses" and 60 or 25, 1e-5)
      local g = misfit(f.p)
      if g < chi then chi, p = g, f.p end
    end
    local same = best and abs(chi - best.chi) < 0.02 * best.chi
    if not best or chi < best.chi * 0.99 then best = { chi = chi, p = p } end
    if best.chi < 1e-10 or same then break end
  end

  local L = shapes(n, best.p, form)
  local F = { shapes = L, area = areas(n, L), error = 0, missing = {}, extra = {}, total = total }
  local sum = 0
  for c = 1, (1 << n) - 1 do F.area[c] = F.area[c] or 0; sum = sum + F.area[c] end
  for c = 1, (1 << n) - 1 do
    F.error = max(F.error, abs(target[c] - F.area[c] / sum))
    if target[c] > 0 and F.area[c] < 1e-6 then F.missing[#F.missing + 1] = c end
    if target[c] == 0 and F.area[c] > 1e-4 then F.extra[#F.extra + 1] = c end
  end
  return F
end

-- Lage statt Groessen: ok[c] = true, wenn der Grundbereich c vorkommen soll. Versucht
-- Kreise, dann Ellipsen mit verschiedenen Groessen; F.good = Lage genau getroffen
function E.layout(n, ok, forms)
  local best
  for _, form in ipairs(forms or { "circles", "ellipses" }) do
    for _, q in ipairs(form == "circles" and { 0.7, 0.35, 0.15, 0.05 } or { 0.7, 0.35 }) do
      local w = {}
      for c = 1, (1 << n) - 1 do
        local k = 0
        for i = 1, n do if has(c, i) then k = k + 1 end end
        w[c] = ok[c] and q ^ (k - 1) or 0
      end
      local F = E.fit(n, w, form, true)
      if not F then return end
      local small, bad = 1, #F.missing + #F.extra
      for c = 1, (1 << n) - 1 do if ok[c] then small = min(small, F.area[c]) end end
      F.good, F.form, F.score = bad == 0, form, min(small, 0.03) - bad
      if not best or F.score > best.score then best = F end
      if best.score >= (form == "circles" and 0.012 or 0.03) then return best end
    end
  end
  return best
end

function E.align(F, Q)
  local L, n = F.shapes, #F.shapes
  local mx, my, qx, qy = 0, 0, 0, 0
  for i = 1, n do
    mx, my, qx, qy = mx + L[i][1] / n, my + L[i][2] / n, qx + Q[i][1] / n, qy + Q[i][2] / n
  end
  -- beste Drehung mit und ohne Spiegelung (y -> s y)
  local best
  for s = 1, -1, -2 do
    local u, v = 0, 0
    for i = 1, n do
      local x, y, X, Y = L[i][1] - mx, s * (L[i][2] - my), Q[i][1] - qx, Q[i][2] - qy
      u, v = u + x * X + y * Y, v + x * Y - y * X
    end
    local g = sqrt(u * u + v * v)
    if not best or g > best.g * (1 + 1e-6) + 1e-12 then best = { g = g, s = s, a = g > 1e-12 and math.atan(v, u) or 0 } end
  end
  local c, d = math.cos(best.a), math.sin(best.a)
  for i = 1, n do
    local x, y = L[i][1] - mx, best.s * (L[i][2] - my)
    L[i][1], L[i][2] = c * x - d * y, d * x + c * y
    L[i][5] = best.s * L[i][5] + math.deg(best.a)
  end
  return F
end

return E
