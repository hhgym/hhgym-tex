-- hhgym-waves-moire.lua -- Bibliothek moire: ueberlagerte Gitter
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Beschreibungen: grid=lines|circles|radial|fresnel|dots|random, moire={A,B} (nur fuer Werte).
-- Ein Gitter hat Phasenfunktionen phases[i](x,y) in Vielfachen des Gitterabstands; auf den
-- dunklen Linien sind sie ganzzahlig. Helle Moire-Streifen liegen dort, wo sich die Phasen
-- zweier Gitter um eine ganze Zahl unterscheiden (die Luecken liegen dann aufeinander).
return function(T)
local K, D, R = T.K, T.D, T.R
local warn, num, fmt, quantity = R.warn, R.num, K.fmt, T.quantity
local pi, sin, cos, sqrt, abs, rad = math.pi, math.sin, math.cos, math.sqrt, math.abs, math.rad
local max, min, floor, ceil = math.max, math.min, math.floor, math.ceil

for key in pairs(D.set("grid;moire;spacing;angle;shift;ratio;count;scale;sheet;seed;width")) do T.known[key] = true end

-- Zufallszahlen in [0,1), auf allen Rechnern gleich
local function random(seed)
  local s = (floor(seed) * 7919 + 12345) % 2147483647
  if s == 0 then s = 1 end
  for _ = 1, 5 do s = s * 48271 % 2147483647 end
  return function() s = s * 48271 % 2147483647 return s / 2147483647 end
end
T.random = random

local function pair(v, a, b)
  if v == nil or v == true then return a, b end
  local p = R.point(tostring(v), quantity)
  return p[1] or a, p[2] or p[1] or b
end

------------------------------------------------------------------------
-- 1. Gitter
------------------------------------------------------------------------
local shapes = {}
-- jede Form: phases(g) -> Liste von Funktionen in Gitterkoordinaten; draw(g, r, out, style):
-- alles, was naeher als r am Gittermittelpunkt liegt
local function ring(g, out, style, r1, r2)
  local s = "\\path[" .. style .. ",even odd rule] " .. out:co({ g.x, g.y }) .. " circle[radius=" .. fmt(r2, 5) .. "]"
  if r1 > 0 then s = s .. " circle[radius=" .. fmt(r1, 5) .. "]" end
  out:emit(s .. ";")
end
shapes.lines = {
  phases = function(g) return { function(x) return x / g.p end } end,
  draw = function(g, r, out, style)
    local h = g.ratio * g.p / 2
    for i = -ceil(r / g.p), ceil(r / g.p) do
      local x = i * g.p
      out:poly(style, { g.out(x - h, -r), g.out(x + h, -r), g.out(x + h, r), g.out(x - h, r) }, true)
    end
  end }
shapes.circles = {
  phases = function(g) return { function(x, y) return sqrt(x * x + y * y) / g.p end } end,
  draw = function(g, r, out, style)
    for i = 0, ceil(r / g.p) do ring(g, out, style, (i - g.ratio / 2) * g.p, (i + g.ratio / 2) * g.p) end
  end }
-- Zonenplatte: spacing ist der Radius der ersten Zone, r_n = spacing sqrt(n)
shapes.fresnel = {
  phases = function(g) return { function(x, y) return (x * x + y * y) / (2 * g.p ^ 2) - 0.25 end } end,
  draw = function(g, r, out, style)
    for i = 0, ceil(r * r / (2 * g.p ^ 2)) do
      local a, b = i + 0.25 - g.ratio / 2, i + 0.25 + g.ratio / 2
      ring(g, out, style, a > 0 and g.p * sqrt(2 * a) or 0, g.p * sqrt(2 * b))
    end
  end }
shapes.radial = {
  phases = function(g) return { function(x, y) return g.n * math.atan(y, x) / (2 * pi) end } end,
  draw = function(g, r, out, style)
    for i = 0, g.n - 1 do
      local a, b = (i - g.ratio / 2) * 2 * pi / g.n, (i + g.ratio / 2) * 2 * pi / g.n
      out:poly(style, { g.out(0, 0), g.out(r * cos(a), r * sin(a)), g.out(r * cos(b), r * sin(b)) }, true)
    end
  end }
local function dot(g, out, style, x, y, r)
  out:emit("\\path[" .. style .. "] " .. out:co(g.out(x, y)) .. " circle[radius=" .. fmt(r, 5) .. "];")
end
shapes.dots = {
  phases = function(g) return { function(x) return x / g.p end, function(_, y) return y / g.p end } end,
  draw = function(g, r, out, style, inside)
    local n = ceil(r / g.p)
    for i = -n, n do for j = -n, n do
      local q = g.out(i * g.p, j * g.p)
      if inside(q[1], q[2], g.p) then dot(g, out, style, i * g.p, j * g.p, g.ratio * g.p / 2) end
    end end
  end }
-- Zufallspunkte im Quadrat; gleiche seed und count ergeben dasselbe Muster (Glass-Muster)
shapes.random = {
  phases = function() return {} end,
  draw = function(g, _, out, style, inside)
    local z, a = random(g.seed), g.field / 2
    for _ = 1, g.count do
      local x, y = (2 * z() - 1) * a, (2 * z() - 1) * a
      local q = g.out(x, y)
      if inside(q[1], q[2], 0.1) then dot(g, out, style, x, y, g.width) end
    end
  end }

function T.kinds.grid(m)
  local s = shapes[m.grid == true and "lines" or m.grid]
  if not s then warn("grid=" .. tostring(m.grid) .. " unbekannt"); s = shapes.lines end
  local x0, y0 = pair(m.shift, 0, 0)
  local a, k = rad(num(m.angle, 0)), num(m.scale, 1)
  if k <= 0 then warn("scale muss positiv sein"); k = 1 end
  local ca, sa = cos(a), sin(a)
  local g = { kind = "grid", shape = m.grid == true and "lines" or m.grid, x = x0, y = y0, a = a, k = k,
    p = max(1e-3, quantity(m.spacing, 0.2)) * (s == shapes.random and 1 or k), ratio = max(0.02, min(0.98, num(m.ratio, 0.5))),
    n = max(1, floor(num(m.count, 60) + 0.5)), count = max(1, floor(num(m.count, 3000) + 0.5)), seed = num(m.seed, 1),
    field = 12, width = quantity(m.width, 0.03) }
  if m.sheet then g.w, g.h = pair(m.sheet, 4, 4) end
  local kk = s == shapes.random and k or 1
  function g.out(x, y) return { x0 + kk * (ca * x - sa * y), y0 + kk * (sa * x + ca * y) } end
  function g.into(x, y) x, y = x - x0, y - y0 return (ca * x + sa * y) / kk, (ca * y - sa * x) / kk end
  function g.inside(x, y, tol)
    if not g.w then return true end
    x, y = g.into(x, y)
    return abs(x) <= g.w / 2 + (tol or 0) and abs(y) <= g.h / 2 + (tol or 0)
  end
  g.phases, g.draw = {}, s.draw
  for i, f in ipairs(s.phases(g)) do g.phases[i] = function(x, y) return f(g.into(x, y)) end end
  function g.values(key)
    if key == "spacing" then return g.p end
    if key == "line density" then return 1 / g.p end
  end
  return g
end

local function grids(defs, list, upto)
  local L = {}
  local names = K.splittop(K.stripbraces(tostring(list)))
  if names[1] and names[1]:match("^%s*[%a ]+=") then names = { list } end   -- eine einzelne Beschreibung
  for _, n in ipairs(names) do
    local g = T.lookup(defs, K.stripbraces(K.trim(n)), upto)
    if g and g.kind == "moire" then for _, h in ipairs(g.members) do L[#L + 1] = h end
    elseif g and g.kind == "grid" then L[#L + 1] = g
    elseif g then warn("'" .. n .. "' ist kein Gitter (grid=...)") end
  end
  return L
end

-- Werte des Streifenmusters zweier Gitter
function T.kinds.moire(m, defs, upto)
  local L = grids(defs, m.moire, upto)
  if #L == 0 then return nil end
  local g, h = L[1], L[2]
  local o = { kind = "moire", members = L }
  function o.values(key)
    if not h then return nil end
    local same = g.shape == h.shape
    if g.shape == "radial" and same then
      return key == "fringe count" and g.x == h.x and g.y == h.y and abs(g.n - h.n) or nil
    end
    -- Wellenvektor der Streifen
    local kx, ky
    if same and (g.shape == "lines" or g.shape == "dots") then
      kx, ky = cos(g.a) / g.p - cos(h.a) / h.p, sin(g.a) / g.p - sin(h.a) / h.p
    elseif same and g.shape == "fresnel" and abs(g.p - h.p) < 1e-9 then
      kx, ky = (h.x - g.x) / g.p ^ 2, (h.y - g.y) / g.p ^ 2
    else return nil end
    local k = sqrt(kx * kx + ky * ky)
    if k < 1e-9 then return nil end
    if key == "fringe spacing" then return 1 / k end
    if key == "magnification" then return 1 / (k * g.p) end
    if key == "fringe angle" then
      local b = (math.deg(math.atan(ky, kx)) + 90) % 180
      return b > 180 - 1e-7 and 0 or b
    end
  end
  return o
end

------------------------------------------------------------------------
-- 2. Zeichnen
------------------------------------------------------------------------
local keys = D.set("size;radius;center;fringes;frame;samples;solution")
function T.cmd.moire(q)
  local m, rest = D.split(q.opts, keys)
  local L = grids(q.defs, q.args[1], #q.defs)
  if #L == 0 then return end
  local out = T.out
  local cx, cy = pair(m.center, 0, 0)
  local rr = m.radius and quantity(m.radius, 2)
  local w, h = pair(m.size, 6, 4)
  if rr then w, h = 2 * rr, 2 * rr end
  local function inside(x, y, tol)
    tol = tol or 0
    if rr then return (x - cx) ^ 2 + (y - cy) ^ 2 <= (rr + tol) ^ 2 end
    return abs(x - cx) <= w / 2 + tol and abs(y - cy) <= h / 2 + tol
  end
  local box = { cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2 }
  local function edge(style)
    if rr then out:emit("\\path[" .. style .. "] " .. out:co({ cx, cy }) .. " circle[radius=" .. fmt(rr, 5) .. "];")
    else out:rect(style, box[1], box[2], box[3], box[4]) end
  end
  out:open("")
  edge("clip")
  for i, g in ipairs(L) do
    out:open("")
    if g.w then
      local a, b = g.w / 2, g.h / 2
      local c = { g.out(-a, -b), g.out(a, -b), g.out(a, b), g.out(-a, b) }
      out:poly("wave moire sheet", c, true)
      out:poly("clip", c, true)
    end
    local r = sqrt((g.x - cx) ^ 2 + (g.y - cy) ^ 2) + (rr or sqrt(w * w + h * h) / 2)
    local style = "wave moire grid,wave moire " .. ((i - 1) % 3 + 1) .. (rest ~= "" and "," .. rest or "")
    g.draw(g, r, out, style, function(x, y, tol) return inside(x, y, tol) and g.inside(x, y, tol) end)
    out.bb = { box[1], box[2], box[3], box[4] }
    out:close()
  end
  if m.fringes then
    local g, k = L[1], L[2]
    if not k or #g.phases == 0 or #g.phases ~= #k.phases then warn("fringes braucht zwei Gitter gleicher Art")
    else
      local n = max(20, floor(num(m.samples, 180)))
      local step = max(w, h) / n
      for i, f in ipairs(g.phases) do
        local e = k.phases[i]
        -- sin(2 pi d) = 0 mit cos > 0: d ganzzahlig, unempfindlich gegen Spruenge um ganze Zahlen
        local lines = D.contour(function(x, y)
          local d = 2 * pi * (f(x, y) - e(x, y))
          return sin(d), inside(x, y, step) and g.inside(x, y) and k.inside(x, y) and cos(d) or -9
        end, box[1] - 1e-4, box[3] + 1.3e-4, box[2] - 1.1e-4, box[4] + 1e-4, ceil(w / step), ceil(h / step),
          function(c) return c > 0 end)
        for _, l in ipairs(lines) do if #l > 3 then out:poly("wave moire fringe", l, l.closed) end end
      end
    end
  end
  out.bb = box
  out:close()
  if K.bool(m.frame, true) then edge("wave moire frame") end
end
end
