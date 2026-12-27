-- hhgym-base-conformal.lua -- Bilder von Kurven unter Abbildungen der Ebene
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local Cf = require("hhgym-base-conformal")
--   Cf.curve(P, a, b, fenster, n) -> { { {x,y}, .., closed = true|nil }, .. }
--       P(t) -> x, y (oder nil); fenster = {x1, x2, y1, y2}; n: Teilstuecke am Anfang.
--       Die Schrittweite passt sich an. An Polen, an Spruengen (Verzweigungsschnitt) und weit ausserhalb des
--       Fensters wird die Kurve getrennt; gezeichnet wird sie im auf das Fenster beschnittenen Bereich.
--   Cf.window(punkte) -> x1, x2, y1, y2    Bereich, in dem fast alle Punkte liegen (Ausreisser an Polen zaehlen nicht)
--   Cf.derivative(f, x, y) -> a, b, c, d   Ableitungen in x- und y-Richtung: f_x = a+bi, f_y = c+di
--   Cf.holomorphic(f, x, y)                gilt dort f_y = i f_x (Cauchy-Riemann)?
local M = {}
local abs, max, min, sqrt, floor, huge = math.abs, math.max, math.min, math.sqrt, math.floor, math.huge
local function finite(x) return x == x and x < huge and x > -huge end

function M.curve(P, a, b, w, n)
  n = n or 48
  local size = max(w[2] - w[1], w[4] - w[3])
  local tol, long, jump = size / 2500, size / 12, size / 150
  local X1, X2, Y1, Y2 = w[1] - size, w[2] + size, w[3] - size, w[4] + size
  local function at(t)
    local x, y = P(t)
    if x and finite(x) and finite(y) then return { x, y, x > X1 and x < X2 and y > Y1 and y < Y2 } end
    return { 0, 0, false, lost = true }
  end
  local runs, run = {}, nil
  local function cut() if run and #run > 1 then runs[#runs + 1] = run end run = nil end
  local function join(p, q) if not run then run = { { p[1], p[2] } } end run[#run + 1] = { q[1], q[2] } end
  local function rec(s, p, t, q, depth)
    if not p[3] and not q[3] and depth >= 4 then return cut() end
    local d = sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2)
    local m = (s + t) / 2
    if depth >= 16 then
      if p[3] and q[3] and d < jump then return join(p, q) end
      return cut()
    end
    local r = at(m)
    if p[3] and q[3] and r[3] and d < long then
      -- Abstand der Mitte von der Sehne
      local h = d < 1e-12 and sqrt((r[1] - p[1]) ^ 2 + (r[2] - p[2]) ^ 2) or abs((q[1] - p[1]) * (r[2] - p[2]) - (q[2] - p[2]) * (r[1] - p[1])) / d
      local e = sqrt((r[1] - p[1]) ^ 2 + (r[2] - p[2]) ^ 2) + sqrt((r[1] - q[1]) ^ 2 + (r[2] - q[2]) ^ 2)
      if h < tol and e < 1.2 * d + tol then join(p, r) return join(r, q) end
    end
    rec(s, p, m, r, depth + 1)
    rec(m, r, t, q, depth + 1)
  end
  local h = (b - a) / n
  local first = at(a)
  local p = first
  for i = 1, n do
    local s, t = a + (i - 1) * h, i == n and b or a + i * h
    local q = at(t)
    rec(s, p, t, q, 0)
    p = q
  end
  cut()
  -- geschlossen: ein Zug, Anfang und Ende gleich; sonst erstes und letztes Stueck verbinden
  if #runs > 0 and first[3] and p[3] and sqrt((first[1] - p[1]) ^ 2 + (first[2] - p[2]) ^ 2) < 1e-6 * size then
    if #runs == 1 then runs[1].closed = true
    else
      local l = table.remove(runs)
      for i = 2, #runs[1] do l[#l + 1] = runs[1][i] end
      runs[1] = l
    end
  end
  return runs
end

function M.window(L)
  local function span(k)
    local s = {}
    for _, p in ipairs(L) do if finite(p[1]) and finite(p[2]) then s[#s + 1] = p[k] end end
    if #s == 0 then return -1, 1 end
    table.sort(s)
    local lo, hi = s[max(1, floor(0.05 * #s))], s[min(#s, floor(0.95 * #s) + 1)]
    if s[#s] - s[1] <= 2 * (hi - lo) + 1e-9 then return s[1], s[#s] end
    return max(s[1], lo - 0.1 * (hi - lo)), min(s[#s], hi + 0.1 * (hi - lo))
  end
  local x1, x2 = span(1)
  local y1, y2 = span(2)
  return x1, x2, y1, y2
end

function M.derivative(f, x, y)
  local h = 1e-5 * max(1, abs(x), abs(y))
  local a, b = f(x + h, y)
  local c, d = f(x - h, y)
  local u, v = f(x, y + h)
  local p, q = f(x, y - h)
  return (a - c) / (2 * h), (b - d) / (2 * h), (u - p) / (2 * h), (v - q) / (2 * h)
end
function M.holomorphic(f, x, y)
  local a, b, c, d = M.derivative(f, x, y)
  if not (finite(a) and finite(b) and finite(c) and finite(d)) then return false end
  return abs(c + b) + abs(d - a) < 1e-4 * (1 + abs(a) + abs(b))
end
return M
