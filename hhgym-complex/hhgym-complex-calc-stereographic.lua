-- hhgym-complex-calc-stereographic.lua -- Riemannsche Zahlenkugel: Projektion vom Nordpol und Sichtbarkeit
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local St = require("hhgym-complex-calc-stereographic")
--   local B = St.new("equator")       Einheitskugel, die Ebene geht durch den Aequator
--             St.new("tangent")       Kugel mit Durchmesser 1, sie liegt im Nullpunkt auf der Ebene
--   B.r, B.c, B.north                 Radius, Mittelpunkt, Nordpol (= unendlich)
--   B.up(x, y) -> {X, Y, Z}           Punkt der Kugel zu x+iy; up(nil) oder sehr grosse Zahlen: Nordpol
--   B.down(P) -> x, y                 zurueck, nil fuer den Nordpol
--   B.hidden(P, v)                    verdeckt die Kugel den Punkt P, wenn man aus Richtung v schaut?
--   St.runs(P, a, b, hidden, inside, n) -> { {punkte.., hidden = ..}, .. }
--       Raumkurve P(t) (Punkt oder nil), zerlegt in sichtbare und verdeckte Stuecke; inside(p): sonst weglassen.
--       Die Schrittweite passt sich an, an Spruengen wird getrennt
local M = {}
local sqrt, abs, max, huge = math.sqrt, math.abs, math.max, math.huge
function M.new(model)
  local B = model == "tangent" and { r = 0.5, c = { 0, 0, 0.5 }, north = { 0, 0, 1 } } or { r = 1, c = { 0, 0, 0 }, north = { 0, 0, 1 } }
  local flat = model == "tangent"
  function B.up(x, y)
    if not x then return { 0, 0, 1 } end
    if x ~= x or y ~= y then return nil end
    local s = x * x + y * y
    if s > 1e24 then return { 0, 0, 1 } end
    if flat then return { x / (1 + s), y / (1 + s), s / (1 + s) } end
    return { 2 * x / (1 + s), 2 * y / (1 + s), (s - 1) / (1 + s) }
  end
  function B.down(p)
    local h = 1 - p[3]
    if h < 1e-14 then return nil end
    return p[1] / h, p[2] / h
  end
  function B.hidden(p, v)
    local x, y, z = p[1] - B.c[1], p[2] - B.c[2], p[3] - B.c[3]
    local b = x * v[1] + y * v[2] + z * v[3]
    local d = b * b - (x * x + y * y + z * z - B.r * B.r)
    return d > 0 and sqrt(d) - b > 1e-5
  end
  return B
end
function M.runs(P, a, b, hidden, inside, n)
  n = n or 72
  local function at(t)
    local p = P(t)
    if not p or inside and not inside(p) then return false end
    return { p[1], p[2], p[3], hidden = hidden(p) }
  end
  local runs, run = {}, nil
  local function cut() if run and #run > 1 then runs[#runs + 1] = run end run = nil end
  local function join(p, q)
    if run and run.hidden ~= q.hidden then cut() end
    if not run then run = { p, hidden = q.hidden } end
    run[#run + 1] = q
  end
  local function rec(s, p, t, q, depth)
    if not p and not q then if depth > 2 then return cut() end end
    local far = p and q and sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2 + (p[3] - q[3]) ^ 2)
    if far and far < 0.12 and (p.hidden == q.hidden or far < 0.004) then return join(p, q) end
    if depth > 11 then
      if far and far < 0.05 then return join(p, q) end
      return cut()
    end
    local m = at((s + t) / 2)
    rec(s, p, (s + t) / 2, m, depth + 1)
    rec((s + t) / 2, m, t, q, depth + 1)
  end
  local p = at(a)
  for i = 1, n do
    local q = at(a + (b - a) * i / n)
    rec(a + (b - a) * (i - 1) / n, p, a + (b - a) * i / n, q, 0)
    p = q
  end
  cut()
  return runs
end
return M
