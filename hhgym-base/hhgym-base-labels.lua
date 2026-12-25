-- hhgym-base-labels.lua -- Beschriftungen weichen Linien, Punkten und einander aus
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local L = require('hhgym-base-labels')
--   L.record(o, { unit=.., styles=.., soft=.. })  haengt sich an eine Ausgabe von
--        hhgym-base-draw: merkt sich Strecken, Punkte und Texte
--          unit    cm je Koordinateneinheit
--          styles  Menge { [stil] = { size=, sep=, drop=true } } der beweglichen Texte
--                  (erster Stil im Knoten; size: Schriftgroesse in pt, sep: inner sep in pt;
--                  drop: Text entfaellt, wenn er sonst auf einem anderen laege)
--          soft    Liste { muster, gewicht } fuer Linien, die kaum stoeren (0: gar nicht)
--          box     sichtbarer Bereich {x1,y1,x2,y2} (Texte bleiben moeglichst darin)
--   o:movable()              gibt es bewegliche Texte?
--   L.arrange(o, fruehere)   waehlt fuer jeden Text die freieste Seite; fruehere: Liste
--                            schon angeordneter Ausgaben derselben Zeichnung
--   L.textsize(text, pt)     geschaetzte Breite und Hoehe in cm
--   Ein Knoten mit o:node(style, p, text, true) bleibt, wo er ist.
-- Die Textbreite ist eine Schaetzung; TeX hat die Seite noch nicht gesetzt.
local L = {}
local K = require("hhgym-base")
local floor, abs, min, max, cos, sin, rad = math.floor, math.abs, math.min, math.max, math.cos, math.sin, math.rad
local PT = 0.03514598

local function group(s)                       -- {..} am Anfang: Inhalt, Rest
  local g = s:match("^%s*(%b{})")
  if g then return g:sub(2, -2), s:sub(#s:match("^%s*%b{}") + 1) end
  return nil, s
end
-- Zahl der Zeichen (Breite in halben Geviert)
local function chars(s)
  local n = 0
  while #s > 0 do
    local m = s:match("^\\(%a+)%s*")
    if m then
      s = s:sub(#s:match("^\\%a+%s*") + 1)
      if m:match("num$") then
        local g; g, s = group(s)
        local x = tonumber(g)
        if x then
          local t = string.format("%.2f", x):gsub("%.?0+$", "")
          if t:sub(1, 1) == "-" then n = n + 1.6; t = t:sub(2) end
          n = n + #t - (t:find("%.") and 0.4 or 0)
        elseif g then n = n + chars(g) end
      elseif m == "frac" or m == "tfrac" or m == "dfrac" then
        local a, b; a, s = group(s); b, s = group(s)
        n = n + 0.75 * max(chars(a or ""), chars(b or ""))
      elseif m == "quad" then n = n + 2
      elseif m == "mathrm" or m == "text" or m == "vec" or m == "mathcal" or m == "bar" then n = n
      else n = n + 1.2 end
    else
      local c = s:sub(1, 1)
      if c == "\\" then n = n + 0.4; s = s:sub(3)
      elseif c == "_" or c == "^" then
        s = s:sub(2)
        local g, r = group(s)
        if g then n = n + 0.7 * chars(g); s = r else n = n + 0.7; s = s:sub(2) end
      else
        if c == "'" then n = n + 0.5
        elseif c == "," or c == "." or c == " " then n = n + 0.6
        elseif not c:match("[{}$%z\128-\191]") then n = n + (c == "=" and 2.6 or c:match("[%+%-<>%umw]") and 1.5 or 1) end
        s = s:sub(2)
      end
    end
  end
  return n
end
function L.textsize(text, pt)
  local w, rows = 0, 0
  for r in (text:gsub("\\\\", "\n") .. "\n"):gmatch("(.-)\n") do rows = rows + 1; w = max(w, chars(r)) end
  return w * 0.5 * pt * PT, (0.75 + 1.2 * (rows - 1) + (text:find("\\d?frac") and 0.9 or 0)) * pt * PT
end

local compass = { right = 0, ["above right"] = 45, above = 90, ["above left"] = 135, left = 180,
  ["below left"] = 225, below = 270, ["below right"] = 315 }
local names = {}
for k, a in pairs(compass) do names[a] = k end
-- Richtung des Texts vom Punkt aus: Winkel, compass?
local function direction(style)
  local a, c, i
  local parts = K.splittop(style)
  for k, s in ipairs(parts) do
    s = K.trim(s)
    if compass[s] then a, c, i = compass[s], true, k end
    local n = s:match("^anchor=(.+)$")
    if n and tonumber(n) then a, c, i = (tonumber(n) + 180) % 360, false, k end
    if s:match("shift=") or s:match("^rotate") or (n and not tonumber(n)) then return nil end
  end
  return a, c, i, parts
end
-- Mitte des Kastens mit halben Seiten a, b (mit inner sep), wenn er in Richtung w am Punkt haengt
local function centre(p, w, corner, a, b)
  local x, y = cos(rad(w)), sin(rad(w))
  if corner then
    return p[1] + (abs(x) > 0.1 and (x > 0 and a or -a) or 0), p[2] + (abs(y) > 0.1 and (y > 0 and b or -b) or 0) end
  local k = min(abs(x) > 1e-9 and a / abs(x) or 1e9, abs(y) > 1e-9 and b / abs(y) or 1e9)
  return p[1] + k * x, p[2] + k * y
end
-- Laenge der Strecke im Kasten
local function inside(s, x, y, a, b)
  local u, v, dx, dy = 0, 1, s[3] - s[1], s[4] - s[2]
  for i = 1, 4 do
    local d = i == 1 and -dx or i == 2 and dx or i == 3 and -dy or dy
    local q = i == 1 and s[1] - (x - a) or i == 2 and (x + a) - s[1] or i == 3 and s[2] - (y - b) or (y + b) - s[2]
    if d == 0 then if q < 0 then return 0 end
    else
      local r = q / d
      if d < 0 then u = max(u, r) else v = min(v, r) end
      if u >= v then return 0 end
    end
  end
  return (v - u) * math.sqrt(dx * dx + dy * dy)
end

function L.record(o, q)
  local un = q.unit
  o.seg, o.dots, o.texts = {}, {}, {}
  o.q = q
  local run, node = o.run, o.node
  local depth = 0
  local open, close = o.open, o.close
  function o:open(s) depth = depth + 1; return open(self, s) end
  function o:close() depth = depth - 1; return close(self) end
  function o:run(style, r)
    local k = 1
    for _, z in ipairs(q.soft or {}) do if style:find(z[1], 1, true) then k = z[2] break end end
    if k > 0 and depth == 0 then
      local a
      for _, z in ipairs(r) do
        local b = { z[#z - 1] * un, z[#z] * un }
        if a then self.seg[#self.seg + 1] = { a[1], a[2], b[1], b[2], k } end
        a = b
      end end
    return run(self, style, r)
  end
  function o:poly(style, pts, closed)
    if closed then return getmetatable(self).__index.poly(self, style, pts, closed) end
    return self:run(style, pts)
  end
  function o:node(style, p, text, fixed)
    node(self, style, p, text)
    if depth > 0 then return end
    local c = { p[1] * un, p[2] * un }
    if not text or text == "" then
      if not style:find("draw=none", 1, true) then self.dots[#self.dots + 1] = c end
      return
    end
    local first = style:match("^([^,]*)")
    local s = q.styles[first]
    local a, corner, i, parts = direction(style)
    self.texts[#self.texts + 1] = { p = c, raw = p, text = text, style = style, at = #self.L, set = s,
      a = a, corner = corner, i = i, parts = parts, move = s and a and not fixed }
  end
  function o:movable() for _, t in ipairs(self.texts) do if t.move then return true end end return false end
end

local ranks = { { 0, 0 }, { 180, 0.05 }, { 45, 0.08 }, { -45, 0.08 }, { 90, 0.1 }, { -90, 0.1 }, { 135, 0.12 }, { -135, 0.12 } }
local tickranks = { { 0, 0 }, { 180, 0.05 }, { 40, 0.08 }, { -40, 0.08 }, { 140, 0.12 }, { -140, 0.12 } }

function L.arrange(o, before)
  local q = o.q
  local boxes, seg, dots = {}, {}, {}
  local function add(from)
    for _, s in ipairs(from.seg) do seg[#seg + 1] = s end
    for _, d in ipairs(from.dots) do dots[#dots + 1] = d end
    for _, t in ipairs(from.texts) do if t.box and not t.gone then boxes[#boxes + 1] = t.box end end
  end
  local there = {}                          -- Zahlen, die schon an einer Achse stehen
  for _, b in ipairs(before or {}) do
    add(b)
    for _, t in ipairs(b.texts) do if t.set and t.set.drop and not t.gone then there[#there + 1] = t end end
  end
  -- feste Texte zuerst, dann die beweglichen in der Reihenfolge der Zeichnung
  for _, t in ipairs(o.texts) do
    local s = t.set or { size = 9, sep = 3 }
    local w, h = L.textsize(t.text, s.size)
    t.w, t.h, t.sep = w / 2, h / 2, s.sep * PT
    if not t.move then
      local x, y = t.p[1], t.p[2]
      if t.a then x, y = centre(t.p, t.a, t.corner, t.w + t.sep, t.h + t.sep) end
      t.box = { x, y, t.w, t.h }
    end
  end
  add(o)
  local function plain(s) return (s:gsub("[%$%s{}]", "")) end
  for _, t in ipairs(o.texts) do
    local same
    if t.move and not t.set.drop then
      for _, z in ipairs(there) do
        if abs(z.p[1] - t.p[1]) < 0.03 and abs(z.p[2] - t.p[2]) < 0.03 and plain(z.text) == plain(t.text) then same = true end end
    end
    if same then t.gone = true; o.L[t.at] = "%"
    elseif t.move then
      local best, bc, bt
      for _, r in ipairs(t.set.drop and tickranks or ranks) do
        local w = (t.a + r[1]) % 360
        local x, y = centre(t.p, w, t.corner, t.w + t.sep, t.h + t.sep)
        local c, hit = r[2], 0
        for _, b in ipairs(boxes) do
          local u = min(x + t.w, b[1] + b[3]) - max(x - t.w, b[1] - b[3])
          local v = min(y + t.h, b[2] + b[4]) - max(y - t.h, b[2] - b[4])
          if u > 0 and v > 0 then
            hit = max(hit, u * v / (4 * min(t.w * t.h, b[3] * b[4]))) end end
        if hit > 0 then c = c + 1.5 + 4 * hit end
        for _, d in ipairs(dots) do
          if abs(d[1] - x) < t.w + 0.04 and abs(d[2] - y) < t.h + 0.04 then c = c + 1 end end
        local l = 0
        for _, s in ipairs(seg) do l = l + s[5] * inside(s, x, y, t.w, t.h) end
        c = c + min(3, 1.6 * l / (t.h + 0.1))
        if q.box then
          local out = max(q.box[1] * q.unit - (x - t.w), x + t.w - q.box[3] * q.unit, q.box[2] * q.unit - (y - t.h), y + t.h - q.box[4] * q.unit)
          if out > 0.6 then c = c + 0.3 end end
        if not bc or c < bc - 1e-9 then best, bc, bt = { x, y, t.w, t.h, w, r[1] }, c, hit end
      end
      if t.set.drop and bt > 0.12 then
        t.gone = true
        o.L[t.at] = "%"
      else
        t.box = best; boxes[#boxes + 1] = best
        if best[6] ~= 0 then
          t.parts[t.i] = t.corner and names[best[5]] or "anchor=" .. K.fmt((best[5] + 180) % 360, 2)
          o.L[t.at] = "\\node[" .. table.concat(t.parts, ",") .. "] at (" .. K.fmt(t.raw[1], 5) .. "," .. K.fmt(t.raw[2], 5) .. ") {" .. t.text .. "};"
        end
      end
    end end
end

return L
