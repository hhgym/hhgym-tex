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
--   Cf.winding(P, a, b) -> Winkel          um den sich P(t) auf dem Weg um 0 dreht; nil, wenn die Kurve 0 oder einen Pol trifft
--   Cf.zeros(f, fenster) -> { {x=, y=, m=}, .. }   Nullstellen (m > 0) und Pole (m < 0) im Fenster mit Vielfachheit,
--                                          aus den Umlaufzahlen auf einem Raster; Verzweigungspunkte zaehlen nicht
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
-- Phasensprung zwischen zwei Werten in (-pi, pi]
local pi, atan = math.pi, math.atan
local function turn(a, b)
  local d = b - a
  if d > pi then d = d - 2 * pi elseif d <= -pi then d = d + 2 * pi end
  return d
end
function M.winding(P, a, b, n)
  n = n or 64
  local function at(t)
    local u, v = P(t)
    if not u or not finite(u) or not finite(v) or u == 0 and v == 0 then return nil end
    return atan(v, u)
  end
  local function rec(s, p, t, q, depth)
    local d = turn(p, q)
    if abs(d) < 0.8 and depth > 0 then return d end
    if depth > 24 then return nil end
    local r = at((s + t) / 2)
    if not r then return nil end
    local x = rec(s, p, (s + t) / 2, r, depth + 1)
    local y = x and rec((s + t) / 2, r, t, q, depth + 1)
    return y and x + y
  end
  local sum, p = 0, at(a)
  if not p then return nil end
  for i = 1, n do
    local q = at(a + (b - a) * i / n)
    local d = q and rec(a + (b - a) * (i - 1) / n, p, a + (b - a) * i / n, q, 0)
    if not d then return nil end
    sum, p = sum + d, q
  end
  return sum
end
-- Umlauf um c mit Radius r: Vielfachheit und Schwerpunkt der Nullstellen und Pole im Kreis, mittleres ln|f|
local function loop(f, x, y, r)
  local n = 128
  while true do
    local ok, W, sx, sy, mean = true, 0, 0, 0, 0
    local u0, v0 = f(x + r, y)
    local a0, l0 = atan(v0, u0), 0.5 * math.log(u0 * u0 + v0 * v0)
    local px, py = r, 0
    for i = 1, n do
      local t = 2 * pi * i / n
      local qx, qy = r * math.cos(t), r * math.sin(t)
      local u, v = f(x + qx, y + qy)
      local s = u * u + v * v
      if not (s > 0 and finite(s)) then return nil end
      local a1, l1 = atan(v, u), 0.5 * math.log(s)
      local da, dl = turn(a0, a1), l1 - l0
      if not (abs(da) < 0.8 and abs(dl) < 1.5) then ok = false break end
      local mx, my = (px + qx) / 2, (py + qy) / 2
      W, mean = W + da, mean + l1 / n
      -- (1/2 pi i) z dlog f mit dlog f = dl + i da
      sx, sy = sx + (mx * da + my * dl), sy + (my * da - mx * dl)
      a0, l0, px, py = a1, l1, qx, qy
    end
    if ok then
      W = floor(W / (2 * pi) + 0.5)
      if W == 0 then return 0 end
      return W, x + sx / (2 * pi * W), y + sy / (2 * pi * W), mean
    end
    if n >= 1024 then return nil end
    n = n * 2
  end
end
function M.zeros(f, w, n)
  n = n or 72
  local size = max(w[2] - w[1], w[4] - w[3])
  local h = size / n
  local x0, y0 = w[1] - 0.618 * h, w[3] - 0.382 * h             -- Rasterpunkte treffen keine glatten Zahlen
  local nx, ny = math.ceil((w[2] - x0) / h) + 1, math.ceil((w[4] - y0) / h) + 1
  local A = {}
  for j = 0, ny do
    A[j] = {}
    for i = 0, nx do
      local u, v = f(x0 + i * h, y0 + j * h)
      A[j][i] = u and finite(u) and finite(v) and atan(v, u) or 0
    end
  end
  local L = {}
  local function known(x, y) for _, q in ipairs(L) do if abs(q.x - x) + abs(q.y - y) < 1e-3 * size then return true end end end
  local function refine(x, y, r)
    local W, a, b, mean = loop(f, x, y, r)
    if not W or W == 0 then return end
    local best
    for _ = 1, 12 do
      if sqrt((a - x) ^ 2 + (b - y) ^ 2) > 2 * r then return end
      best = { x = a, y = b, m = W }
      if r < 2e-4 * size then break end
      local q = max(r / 5, 1e-4 * size)
      local W2, a2, b2, mean2 = loop(f, a, b, q)
      if not W2 or W2 == 0 then return end
      -- an einer Nullstelle wird |f| kleiner, an einem Pol groesser
      if (mean2 - mean) * W2 > 0 then return end
      x, y, r, W, a, b, mean = a, b, q, W2, a2, b2, mean2
    end
    if known(best.x, best.y) then return end
    if best.x > w[1] - 1e-9 * size and best.x < w[2] + 1e-9 * size and best.y > w[3] - 1e-9 * size and best.y < w[4] + 1e-9 * size then L[#L + 1] = best end
  end
  for j = 0, ny - 1 do
    for i = 0, nx - 1 do
      local a, b, c, d = A[j][i], A[j][i + 1], A[j + 1][i + 1], A[j + 1][i]
      local s = turn(a, b) + turn(b, c) + turn(c, d) + turn(d, a)
      if abs(s) > 3 then
        local x, y = x0 + (i + 0.5) * h, y0 + (j + 0.5) * h
        local k = #L
        refine(x, y, 0.75 * h)
        if #L == k then refine(x, y, 1.6 * h) end
        if #L >= 200 then return L end
      end
    end
  end
  return L
end

return M
