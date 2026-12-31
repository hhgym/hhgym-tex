-- hhgym-cas-schroedinger.lua -- stationaere und zeitabhaengige Gleichung -a u'' + V u = E u in einer Dimension
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local S = require('hhgym-cas-schroedinger')
--   S.states(V, x1, x2, a, count, n)   tiefste count Zustaende mit u(x1) = u(x2) = 0 auf n Teilstrecken:
--                                      Liste { E =, psi = f(x) (normiert, rechts vom linken Rand positiv), u = Werte }
--   S.transfer(steps, E, a)            stueckweise konstantes Potential steps = { {x =, V =}, .. } (x = linke Grenze des Stuecks,
--                                      das erste Stueck beginnt bei -inf): T, R, u(x) -> re, im fuer eine Welle von links (Amplitude 1)
--   S.evolve(re, im, V, h, dt, b, n)   n Schritte Crank-Nicolson fuer i u_t = -b u'' + V u (Listen, am Rand u = 0),
--                                      aendert re und im und erhaelt die Norm
-- Reine Rechnung ohne Einheiten: a = hbar^2/(2m), b = hbar/(2m), V bei evolve in 1/Zeit.
local S = {}
local Z = require("hhgym-cas-complex")
local sqrt, abs, max, min, floor, exp, cos, sin = math.sqrt, math.abs, math.max, math.min, math.floor, math.exp, math.cos, math.sin

function S.states(V, x1, x2, a, count, n)
  n = n or 1000
  local h = (x2 - x1) / n
  local t = a / (h * h)
  local N = n - 1
  local d, lo, hi = {}, math.huge, -math.huge
  for i = 1, N do
    d[i] = 2 * t + V(x1 + i * h)
    lo, hi = min(lo, d[i] - 2 * t), max(hi, d[i] + 2 * t)
  end
  -- Sturm: Zahl der Eigenwerte unter E
  local function below(E)
    local c, q = 0, 1
    for i = 1, N do
      q = d[i] - E - (i > 1 and t * t / q or 0)
      if q == 0 then q = 1e-300 end
      if q < 0 then c = c + 1 end
    end
    return c
  end
  local r = {}
  for k = 1, min(count, N) do
    local p, q = k > 1 and r[k - 1].E or lo, hi
    for _ = 1, 200 do
      local m = (p + q) / 2
      if m == p or m == q then break end
      if below(m) >= k then q = m else p = m end
      if q - p < 1e-13 * max(1, abs(q)) then break end
    end
    local E = (p + q) / 2
    -- inverse Iteration, bei dicht liegenden Werten senkrecht zu den vorigen Zustaenden
    local u, c, s = {}, {}, E + 1e-10 * max(1, abs(E))
    for i = 1, N do u[i] = 1 + 0.5 * sin(i * (0.7 + k)) end
    for _ = 1, 5 do
      for j = max(1, k - 6), k - 1 do
        local w, z = r[j].u, 0
        for i = 1, N do z = z + u[i] * w[i] end
        z = z * h
        for i = 1, N do u[i] = u[i] - z * w[i] end
      end
      local b = d[1] - s
      c[1], u[1] = -t / b, u[1] / b
      for i = 2, N do
        b = d[i] - s + t * c[i - 1]
        if b == 0 then b = 1e-300 end
        c[i], u[i] = -t / b, (u[i] + t * u[i - 1]) / b
      end
      for i = N - 1, 1, -1 do u[i] = u[i] - c[i] * u[i + 1] end
      local z = 0
      for i = 1, N do z = z + u[i] * u[i] end
      z = 1 / sqrt(z * h)
      for i = 1, N do u[i] = u[i] * z end
    end
    local top, sg = 0, 1
    for i = 1, N do top = max(top, abs(u[i])) end
    for i = 1, N do if abs(u[i]) > 0.1 * top then sg = u[i] < 0 and -1 or 1 break end end
    for i = 1, N do u[i] = sg * u[i] end
    u[0], u[n] = 0, 0
    r[k] = { E = E, u = u, psi = function(x)
      local y = (x - x1) / h
      if y <= 0 or y >= n then return 0 end
      local i = floor(y)
      return u[i] + (y - i) * (u[min(n, i + 1)] - u[i])
    end }
  end
  return r
end

function S.transfer(P, E, a)
  local n, k = #P, {}
  for i, p in ipairs(P) do
    local w = E - p.V
    if abs(w) < 1e-9 * max(1, abs(E)) then w = 1e-9 * max(1, abs(E)) end
    k[i] = w > 0 and { sqrt(w / a), 0 } or { 0, sqrt(-w / a) }
  end
  -- von rechts: im letzten Stueck nur die auslaufende Welle; Amplituden bezogen auf die linke Grenze (Stueck 1: rechte)
  local A, B = {}, {}
  A[n], B[n] = { 1, 0 }, { 0, 0 }
  for i = n - 1, 1, -1 do
    local q = Z.div(k[i + 1], k[i])
    local up, um = Z.scale(0.5, Z.add({ 1, 0 }, q)), Z.scale(0.5, Z.sub({ 1, 0 }, q))
    local a1 = Z.add(Z.mul(up, A[i + 1]), Z.mul(um, B[i + 1]))
    local b1 = Z.add(Z.mul(um, A[i + 1]), Z.mul(up, B[i + 1]))
    if i > 1 then
      local e = Z.exp(Z.scale(P[i + 1].x - P[i].x, { -k[i][2], k[i][1] }))
      a1, b1 = Z.div(a1, e), Z.mul(b1, e)
    end
    A[i], B[i] = a1, b1
  end
  local s = A[1]
  for i = 1, n do A[i], B[i] = Z.div(A[i], s), Z.div(B[i], s) end
  local R = Z.abs2(B[1])
  local T = k[n][1] > 0 and k[n][1] / k[1][1] * Z.abs2(A[n]) or 0
  return T, R, function(x)
    local i = 1
    while i < n and x >= P[i + 1].x do i = i + 1 end
    local y = x - (i == 1 and P[2] and P[2].x or P[i].x or 0)
    local e = Z.exp(Z.scale(y, { -k[i][2], k[i][1] }))
    local u = Z.add(Z.mul(A[i], e), Z.div(B[i], e))
    return u[1], u[2]
  end
end

function S.evolve(re, im, V, h, dt, b, steps)
  local N = #re
  local g = b * dt / (2 * h * h)                 -- (1 + iH dt/2) u' = (1 - iH dt/2) u,  H = -b d2 + V
  local cr, ci, mr, mi = {}, {}, {}, {}
  -- Hauptdiagonale 1 + i(2g + V dt/2), Nebendiagonale -i g: Vorwaertselimination einmal
  for i = 1, N do
    local dr, di = 1, 2 * g + V[i] * dt / 2
    if i > 1 then dr, di = dr - g * ci[i - 1], di + g * cr[i - 1] end     -- d - (-ig) c_{i-1}
    local q = dr * dr + di * di
    mr[i], mi[i] = dr / q, -di / q
    cr[i], ci[i] = g * mi[i], -g * mr[i]                                  -- -ig / d
  end
  local yr, yi = {}, {}
  for _ = 1, steps do
    for i = 1, N do
      local w = 2 * g + V[i] * dt / 2
      local sr, si = (re[i - 1] or 0) + (re[i + 1] or 0), (im[i - 1] or 0) + (im[i + 1] or 0)
      local r, s = re[i] + w * im[i] - g * si, im[i] - w * re[i] + g * sr
      if i > 1 then r, s = r - g * yi[i - 1], s + g * yr[i - 1] end
      yr[i], yi[i] = r * mr[i] - s * mi[i], r * mi[i] + s * mr[i]
    end
    re[N], im[N] = yr[N], yi[N]
    for i = N - 1, 1, -1 do
      re[i] = yr[i] - (cr[i] * re[i + 1] - ci[i] * im[i + 1])
      im[i] = yi[i] - (cr[i] * im[i + 1] + ci[i] * re[i + 1])
    end
  end
end
return S
