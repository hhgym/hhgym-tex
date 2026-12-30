-- hhgym-base-levels.lua -- Niveauschemata zeichnen: Achsen, Wellen, Beschriftungen ohne Ueberlappung, Lupe
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local Lv = require('hhgym-base-levels')
--   Lv.spread(ys, gap)            Hoehen so auseinanderschieben, dass Nachbarn mindestens gap Abstand haben
--                                 (Reihenfolge und Schwerpunkt bleiben), liefert eine neue Liste
--   Lv.wave(p, q, amp, len)       Wellenzug von p nach q als Kurve fuer o:run, am Ende gerade (fuer eine Spitze)
--   Lv.axis(o, t)                 senkrechte Achse: t.style Vorsilbe, x, y1, y2, side (left, right), scale(wert) -> y,
--                                 from, to (Werte), step, tick(wert) -> Text, title, arrow, grid = {x1, x2}
--   Lv.label(o, t)                Beschriftungen neben Niveaus: t.items = {{y=, text=}, ..}, x, side, gap, style,
--                                 lead (Laenge der Verbindungslinie), line (Stil der Linie)
--   Lv.zoom(o, t)                 Lupe: Kreis um t.at mit Radius t.r und Feld t.box = {x1,y1,x2,y2}, Stile
--                                 "<style> zoom area", "<style> zoom panel", "<style> zoom line"
local Lv = {}
local max, min, floor, sqrt, abs = math.max, math.min, math.floor, math.sqrt, math.abs

function Lv.spread(ys, gap)
  local idx, B = {}, {}
  for i = 1, #ys do idx[i] = i end
  table.sort(idx, function(a, b) return ys[a] < ys[b] or ys[a] == ys[b] and a < b end)
  for k, i in ipairs(idx) do                               -- Bloecke: Summe der Wunschlagen des ersten Elements
    B[#B + 1] = { s = ys[i], n = 1, first = k }
    while #B > 1 do
      local a, b = B[#B - 1], B[#B]
      if b.s / b.n - (a.s / a.n) >= a.n * gap then break end
      a.s, a.n = a.s + b.s - b.n * a.n * gap, a.n + b.n
      B[#B] = nil
    end
  end
  local r = {}
  for _, b in ipairs(B) do for j = 0, b.n - 1 do r[idx[b.first + j]] = b.s / b.n + j * gap end end
  return r
end

function Lv.wave(p, q, amp, len)
  local dx, dy = q[1] - p[1], q[2] - p[2]
  local L = sqrt(dx * dx + dy * dy)
  if L == 0 then return { p, q } end
  local ux, uy = dx / L, dy / L
  local tail = min(0.22, 0.3 * L)
  local n = max(1, floor((L - tail) / len + 0.5))
  local st = (L - tail) / n / 2
  local run, s, sg = { { p[1], p[2] } }, 0, 1
  local function at(a, b) return p[1] + ux * a - uy * b, p[2] + uy * a + ux * b end
  for _ = 1, 2 * n do
    local x1, y1 = at(s + 0.3642 * st, sg * amp * 4 / 3)
    local x2, y2 = at(s + 0.6358 * st, sg * amp * 4 / 3)
    s, sg = s + st, -sg
    local x3, y3 = at(s, 0)
    run[#run + 1] = { x1, y1, x2, y2, x3, y3 }
  end
  run[#run + 1] = { q[1], q[2] }
  return run
end

function Lv.axis(o, t)
  local s, sg, st = t.style, t.side == "right" and 1 or -1, t.step
  o:line(s .. " axis" .. (t.arrow ~= false and ", " .. s .. " axis arrow" or ""), { t.x, t.y1 }, { t.x, t.y2 })
  for k = math.ceil(min(t.from, t.to) / st - 1e-6), floor(max(t.from, t.to) / st + 1e-6) do
    local y = t.scale(k * st)
    if y >= t.y1 - 1e-6 and y <= t.y2 - (t.arrow ~= false and 0.12 or 0) + 1e-6 then
      if t.grid then o:line(s .. " grid", { t.grid[1], y }, { t.grid[2], y }) end
      o:line(s .. " tick", { t.x, y }, { t.x + sg * 0.1, y })
      o:node(s .. " tick label, anchor=" .. (sg > 0 and "west" or "east"), { t.x + sg * 0.14, y }, t.tick(k * st))
    end
  end
  if t.title then o:node(s .. " axis label, anchor=south", { t.x, t.y2 + 0.02 }, t.title) end
end

function Lv.label(o, t)
  local ys = {}
  for i, x in ipairs(t.items) do ys[i] = x.y end
  local at = Lv.spread(ys, t.gap)
  local sg = t.side == "right" and 1 or -1
  local lead = t.lead or 0.25
  for i, x in ipairs(t.items) do
    if x.stage then o:stage(x.stage) end
    local bent = abs(at[i] - x.y) > 0.02
    if bent or t.always then
      o:poly(t.line, { { t.x, x.y }, { t.x + sg * 0.25 * lead, x.y }, { t.x + sg * 0.75 * lead, at[i] }, { t.x + sg * lead, at[i] } })
    end
    o:node(t.style .. ", anchor=" .. (sg > 0 and "west" or "east") .. (x.style and ", " .. x.style or ""), { t.x + sg * (lead + 0.05), at[i] }, x.text)
  end
end

function Lv.zoom(o, t)
  local b, x, y, r = t.box, t.at[1], t.at[2], t.r
  local cx, cy = (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
  local right = cx > x
  local bx = right and b[1] or b[3]
  o:rect(t.style .. " zoom panel", b[1], b[2], b[3], b[4])
  -- Tangenten vom Kreis an die beiden Ecken der zugewandten Seite
  for _, by in ipairs { b[2], b[4] } do
    local dx, dy = bx - x, by - y
    local d = sqrt(dx * dx + dy * dy)
    if d > r then
      local a, w = math.atan(dy, dx), math.acos(r / d)
      local up = by == b[4]
      local th = right == up and a + w or a - w
      o:line(t.style .. " zoom line", { x + r * math.cos(th), y + r * math.sin(th) }, { bx, by })
    end
  end
  o:emit("\\draw[" .. t.style .. " zoom area] " .. o:co { x, y } .. " circle[radius=" .. ("%.3f"):format(r) .. "];")
end
return Lv
