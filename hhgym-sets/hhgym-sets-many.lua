-- hhgym-sets-many.lua -- Venn-Diagramme mit mehr als drei Mengen (Bibliothek many)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Szene: layout = ellipses | venn | edwards | triangles | sine | symmetric | carroll | circles,
-- size = halbe Groesse, colored = true|false. Kurven: hhgym-sets-calc-venn.lua.
local M = {}
local K = require("hhgym-base")
local R = require("hhgym-base-regions")
local V = require("hhgym-sets-calc-venn")
local warn = K.warner("hhgym-sets")
local min, max, abs, sqrt, huge = math.min, math.max, math.abs, math.sqrt, math.huge

local default = { [4] = "ellipses", [5] = "ellipses", [6] = "edwards", [7] = "symmetric" }
local sizes = { [3] = 1.9, [4] = 2.7, [5] = 3, [6] = 3.8, [7] = 4.6 }

local moved
function moved(c, q, x, y)
  if c.parts then
    local T = {}
    for i, p in ipairs(c.parts) do T[i] = moved(p, q, x, y) end
    return R.join(T)
  end
  local L = {}
  for i, b in ipairs(c) do
    L[i] = { line = b.line }
    for k = 1, 7, 2 do L[i][k], L[i][k + 1] = q * (b[k] - x), q * (b[k + 1] - y) end
  end
  L.area = c.area * q * q
  return L
end

function M.prepare(C, m, n)
  local form = m.layout
  if C.shape or (form == nil and (n < 4 or m.positions or m.radii or m.radius or m.distance or m.fit or m.proportional or m.empty)) then return end
  form = form or default[n]
  if form == "circles" then C.circles = true return end
  local L = V.curves(form, n)
  if not L then
    warn(("layout=%s gibt es nicht fuer %d Mengen%s"):format(form, n, n > 2 and "; moeglich: " .. table.concat(V.list(n), ", ") or ""))
    form = default[n]
    if not form then return end
    L = V.curves(form, n)
  end
  local bb = { huge, huge, -huge, -huge }
  for _, c in ipairs(L) do R.bbox(c, bb) end
  local s = m.size and K.eval(m.size)
  if m.size and not s then warn("size=" .. m.size .. " ist keine Zahl") end
  s = s or form == "carroll" and (n == 5 and 2.6 or 1.9) or sizes[n]
  local q = 2 * s / max(bb[3] - bb[1], bb[4] - bb[2])
  local x, y = (bb[1] + bb[3]) / 2, (bb[2] + bb[4]) / 2
  if form == "sine" then
    x, y = 0, 0
    local b = V.sinebox
    C.fixbox = { q * b[1], q * b[2], q * b[3], q * b[4] }
  end
  if form == "carroll" then C.fixbox = { -s, -s, s, s } end
  C.shape, C.styles, C.many = {}, {}, form
  for i = 1, n do C.shape[i] = moved(L[i], q, x, y) end
  if K.bool(m.colored, form ~= "carroll") then C.colored = true end
end

-- Namen aussen an dem Bogen, an dem nur diese Menge an das Aeussere grenzt
function M.place(C, bb)
  local n = C.n
  local A = R.arrange(C.shape)
  local lines = {}
  for i = 1, n do
    C.curves[i] = C.shape[i]
    local b = R.bbox(C.curves[i], nil)
    R.bbox(C.curves[i], bb)
    C.P[i] = { (b[1] + b[3]) / 2, (b[2] + b[4]) / 2 }
    if C.colored and not C.colors[i] then C.styles[i] = "sets many " .. i end
    for _, p in ipairs(R.flatten(C.curves[i], 4)) do lines[#lines + 1] = p end
  end
  C.tip = {}
  if not K.bool(C.m["show names"], true) then return end
  if C.many == "carroll" then return M.carroll(C) end
  local cx, cy = (bb[1] + bb[3]) / 2, (bb[2] + bb[4]) / 2
  local placed = {}
  local function room(x, y)
    local d = huge
    for _, p in ipairs(lines) do d = min(d, (p[1] - x) ^ 2 + (p[2] - y) ^ 2) end
    return sqrt(d)
  end
  local at = {}
  if C.m["names at"] then warn("names at gilt nicht fuer layout=" .. C.many) end
  for i = 1, n do
    local w = C.names[i]:match("^%$") and 0.2 or 0.09 * (utf8.len(C.names[i]) or #C.names[i]) + 0.05
    local best, bs = nil, -huge
    for _, a in ipairs(A.arcs) do
      local out = (a.left == 0 and a.right == 1 << (i - 1)) and 1 or (a.right == 0 and a.left == 1 << (i - 1)) and -1
      if out then
        for bi, b in ipairs(a) do
          for _, t in ipairs({ 0.25, 0.75 }) do
            local x, y = R.point(b, t)
            local u, v = R.deriv(b, t)
            local h = sqrt(u * u + v * v)
            local nx, ny = -out * v / h, out * u / h
            for _, d in ipairs({ 0.08, 0.35, 0.65, 1, 1.4 }) do
              local e = d + abs(nx) * w + abs(ny) * 0.17
              local px, py = x + e * nx, y + e * ny
              local s = min(room(px, py), 0.17 + d) - 1.05 * d
              if min(room(px + w, py), room(px - w, py)) < 0.1 then s = s - 0.5 end
              for _, q in ipairs(placed) do
                if abs(q[1] - px) < q[3] + w + 0.06 and abs(q[2] - py) < 0.4 then s = s - 2 end
              end
              if C.fixbox and (py > C.fixbox[4] - 0.2 or px - w < C.fixbox[1] + 0.05 or px + w > C.fixbox[3] - 0.05) then s = s - 3 end
              -- Mitte des Bogens bevorzugen
              s = s - 0.04 * abs(bi + t - 1 - #a / 2) / (#a / 2)
              if s > bs then
                bs = s
                best = { px, py, anchor = "center", w = w, to = d > 0.1 and { x + 0.03 * nx, y + 0.03 * ny } or nil }
              end
            end
          end
        end
      end
    end
    if not best then best = { C.P[i][1], C.P[i][2], anchor = "center", w = w } end
    if C.colored and not C.colors[i] then best.style = "sets many name " .. i end
    placed[i] = { best[1], best[2], w }
    C.tip[i], C.avoid[i] = best, { best[1], best[2], w }
    if not C.fixbox and not C.m.margin then
      bb[1], bb[3] = min(bb[1], best[1] - w + 0.3), max(bb[3], best[1] + w - 0.3)
      bb[2], bb[4] = min(bb[2], best[2] + 0.1), max(bb[4], best[2] - 0.1)
    end
  end
end

-- Namen beim Carroll-Diagramm: aussen an den Haelften, sonst mit Linie
function M.carroll(C)
  local s = C.fixbox[3]
  local q, a, b = table.unpack(V.carrollsize)
  local tip = { { -s, s / 2, anchor = "east" }, { -s / 2, s, anchor = "south" } }
  if C.n == 3 then tip[3] = { s + 0.3, s / 2, anchor = "west", to = { q * s, 0.3 * s } }
  else
    tip[3] = { s + 0.3, 0.55 * s, anchor = "west", to = { b * s, 0.3 * s } }
    tip[4] = { 0.55 * s, s + 0.3, anchor = "south", to = { 0.3 * s, b * s } }
    tip[5] = { s + 0.3, -0.55 * s, anchor = "west", to = { 0.93 * s, -0.55 * s } }
  end
  for i = 1, C.n do
    if C.colored and not C.colors[i] then tip[i].style = "sets many name " .. i end
    C.tip[i] = tip[i]
  end
end

-- Beschriftungen um das Bild verteilen: L[i] = {x, y, w = halbe Breite}; ergaenzt px, py
function M.around(C, L)
  local b, g = C.inner, 0.38
  local x1, y1, x2, y2 = b[1] - g, b[2] - g, b[3] + g, b[4] + g
  local W, H = x2 - x1, y2 - y1
  local U = 2 * (W + H)
  local cx, cy = (x1 + x2) / 2, (y1 + y2) / 2
  -- Stelle auf dem Rechteck in Richtung des Ziels, gegen den Uhrzeigersinn ab rechts unten
  for _, e in ipairs(L) do
    local u, v = e[1] - cx, e[2] - cy
    if abs(u) + abs(v) < 1e-6 then u = 1 end
    local k = min(abs(u) > 0 and W / 2 / abs(u) or huge, abs(v) > 0 and H / 2 / abs(v) or huge)
    local x, y = cx + k * u, cy + k * v
    if abs(x - x2) < 1e-6 then e.s = y - y1
    elseif abs(y - y2) < 1e-6 then e.s = H + x2 - x
    elseif abs(x - x1) < 1e-6 then e.s = H + W + y2 - y
    else e.s = 2 * H + W + x - x1 end
  end
  table.sort(L, function(a, c) return a.s < c.s end)
  local n = #L
  local function side(s) s = s % U return (s < H or (s >= H + W and s < 2 * H + W)) and 0 or 1 end
  local function need(p, q)
    if side(p.s) == 0 and side(q.s) == 0 then return 0.4 end
    return p.w + q.w + 0.12
  end
  -- Linien, die einen Mengennamen treffen, weichen zur Seite aus
  local function hit(e)
    for i, q in pairs(C.tip or {}) do
      local dx, dy = e.px - e[1], e.py - e[2]
      local h = sqrt(dx * dx + dy * dy)
      local t = max(0, min(1, ((q[1] - e[1]) * dx + (q[2] - e[2]) * dy) / (h * h)))
      if sqrt((e[1] + t * dx - q[1]) ^ 2 + (e[2] + t * dy - q[2]) ^ 2) < 0.24 then
        -- Vorzeichen: Name links oder rechts der Linie
        return dx * (q[2] - e[2]) - dy * (q[1] - e[1]) > 0 and -1 or 1
      end
    end
  end
  for round = 1, 12 do
    for _ = 1, 400 do
      local worst = 0
      for i = 1, n > 1 and n or 0 do
        local p, q = L[i], L[i % n + 1]
        local d = q.s - p.s + (i == n and U or 0)
        local f = need(p, q) - d
        if f > 1e-3 then p.s, q.s = p.s - f / 2, q.s + f / 2; worst = max(worst, f) end
      end
      if worst < 2e-3 then break end
    end
    for _, e in ipairs(L) do
      local s = e.s % U
      if s < H then e.px, e.py = x2 + e.w - 0.1, y1 + s
      elseif s < H + W then e.px, e.py = x2 - (s - H), y2
      elseif s < 2 * H + W then e.px, e.py = x1 - e.w + 0.1, y2 - (s - H - W)
      else e.px, e.py = x1 + (s - 2 * H - W), y1 end
    end
    local again
    for _, e in ipairs(L) do
      local d = round < 12 and hit(e)
      if d then e.s, again = e.s + 0.2 * d, true end
    end
    if not again then break end
  end
end

-- fehlende Bereiche bei layout=circles nennen
function M.check(C, region, cellname)
  local L = {}
  for c = 1, C.all - 1 do
    if #region(C, { [c] = true }).pieces == 0 then L[#L + 1] = cellname(C, c) end
  end
  if #L > 0 then
    local more = #L - 6
    warn(("Diese Kreise zeigen nur %d von %d Bereichen; es fehlen: "):format(C.all - #L, C.all)
      .. table.concat(L, "; ", 1, min(6, #L)) .. (more > 0 and "; und " .. more .. " weitere" or ""))
  end
end

return M
