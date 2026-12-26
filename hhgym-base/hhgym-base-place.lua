-- hhgym-base-place.lua -- Lage der Beschriftungen: pos und dist, gemeinsam fuer alle Pakete
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local Pl = require('hhgym-base-place')
--   P = Pl.read(pos, dist, fail)   liest pos={A=below, c=0.3}, dist={c=3mm}; auch pos=above und dist=2mm
--                                  ohne Namen. nil, wenn beide fehlen. fail(text) meldet Fehler
--                                  (Vorgabe: error); axis=true: pos={x=2.5} ohne Namen meint die
--                                  Stelle auf der x-Achse, nicht eine Beschriftung x
--   P:get(name)                    Angaben fuer diese Beschriftung oder nil; merkt sich, dass es sie gibt
--   P:use(name)                    nur merken, dass es sie gibt (Text ist ausgeblendet)
--   P:label(text, name, ..)        dasselbe fuer eine Beschriftung mit diesem Text: sie heisst wie der
--                                  Text ohne $ \ _ { } oder wie einer der weiteren Namen (auch Zahlen)
--   P:unused()                     Liste der Namen, nach denen nie gefragt wurde
--   Angaben a:  key   Name
--               pos   Text hinter pos
--               at    Zahl: Stelle von 0 bis 1 oder, an einem Punkt, Winkel in Grad
--               from  Punkt, von dem aus at zaehlt ("0.3 from B"); "B" allein ist 0.2 from B
--               x     Stelle auf der x-Achse ("x=2.5")
--               side  "above", "below left", ...
--               dist  Abstand in cm
--               center true bei pos=center (Mitte auf dem Punkt)
--               all   true, wenn die Angabe ohne Namen kam
--   Stelle und Seite duerfen zusammen stehen: pos=0.3 below.
--
--   Pl.length(s)                   Laenge in cm aus "3mm", "2pt", "0.3" oder nil
--   Pl.angles[side], Pl.side(w)    Winkel einer Richtung, naechste Richtung zu einem Winkel (Grad)
--   Pl.opposite(side)
--   Pl.point(a, side, gap)         Lage an einem Punkt: Winkel in Grad, Abstand, Anker, Richtung
--                                  (gap: Abstand ohne dist)
--   Pl.node(a, p, side, gap)       dasselbe fertig fuer o:node: { x, y }, Anker
--   Pl.along(pts, t)               Stelle t (0 bis 1 der Laenge) auf einem Streckenzug
--                                  { {x,y}, .. }: Punkt, Richtung der Kurve in Grad; ein Punkt mit
--                                  gap=true beginnt ein neues Stueck
--   Pl.curve(a, pts, t, side, gap) Lage an einer Kurve: { x, y }, Anker; t, side und gap sind
--                                  die Vorgaben (ohne side: ueber der Kurve); dist geht senkrecht
--                                  zur Kurve
--   Pl.tikz(a, def, oncurve)       Lage als Optionen eines TikZ-Knotens "above", "anchor=30", ..;
--                                  def: Vorgabe in dieser Form, gilt ohne a unveraendert. oncurve=true:
--                                  a.at ist eine Stelle auf einer Kurve, kein Winkel
local Pl = {}
local K = require("hhgym-base")
local trim = K.trim
local abs, floor, sqrt, cos, sin, rad, deg = math.abs, math.floor, math.sqrt, math.cos, math.sin, math.rad, math.deg

local eight = { [0] = "right", "above right", "above", "above left", "left", "below left", "below", "below right" }
local anchors = { [0] = "west", "south west", "south", "south east", "east", "north east", "north", "north west" }
Pl.angles = {}
for i, w in pairs(eight) do Pl.angles[w] = 45 * i end
local function eighth(w) return floor(w / 45 + 0.5) % 8 end
function Pl.side(w) return eight[eighth(w)] end
function Pl.opposite(s) return eight[eighth(Pl.angles[s] + 180)] end

local units = { [""] = 1, cm = 1, mm = 0.1, pt = 2.54 / 72.27 }
function Pl.length(s)
  local x, u = tostring(s):match("^%s*(%-?[%d%.]+)%s*(%a*)%s*$")
  x = tonumber(x)
  return x and units[u] and x * units[u] or nil
end

-- "0.3 from B below" -> at, from, x, side; rest ist, was nicht zu lesen war
local function parse(a, s)
  a.pos = s
  local head = s
  for _, w in ipairs { "above right", "above left", "below right", "below left", "above", "below", "right", "left" } do
    if s == w then head, a.side = "", w break end
    if s:sub(-#w - 1) == " " .. w then head, a.side = trim(s:sub(1, -#w - 2)), w break end
  end
  if head == "" then return end
  if head == "center" then a.center = true return end
  local x, n = head:match("^(%-?[%d%.]+)%s+from%s+(%S+)$")
  if x and tonumber(x) then a.at, a.from = tonumber(x), n return end
  x = head:match("^x%s*=%s*(%-?[%d%.]+)$")
  if x and tonumber(x) then a.x = tonumber(x) return end
  if tonumber(head) then a.at = tonumber(head) return end
  if head:match("^%a[%w_]*'*$") then a.at, a.from = 0.2, head return end
  a.bad = true
end

local P = {}
P.__index = P
function Pl.read(pos, dist, fail, axis)
  if pos == true then pos = nil end
  if dist == true then dist = nil end
  if pos == nil and dist == nil then return nil end
  fail = fail or function(s) error(s, 0) end
  local r = setmetatable({ map = {} }, P)
  local function put(a, field, v)
    v = trim(K.stripbraces(tostring(v)))
    if field == "pos" then
      parse(a, v)
      if a.bad then
        a.bad = nil
        fail("pos: " .. (a.key and a.key .. "=" or "") .. v .. " passt nicht; erwartet wird eine Stelle wie 0.3, eine Richtung wie below left oder beides")
        a.pos = nil
      end
    else
      a.dist = Pl.length(v)
      if not a.dist then fail("dist: Laenge wie 3mm oder 0.3 erwartet, nicht " .. v .. (a.key and " bei " .. a.key or "")) end
    end
  end
  for _, z in ipairs { { "pos", pos }, { "dist", dist } } do
    local field, v = z[1], z[2]
    if v ~= nil then
      v = K.stripbraces(tostring(v))
      if not K.findeq(v) or axis and field == "pos" and v:match("^x%s*=%s*%-?[%d%.]+%s*[%a ]*$") then
        r.all = r.all or { all = true }
        put(r.all, field, v)
      else
        for _, e in ipairs(K.parse(v).order) do
          local a = r.map[e.k] or { key = e.k }
          r.map[e.k] = a
          if e.v == nil then fail(field .. ": " .. e.k .. " braucht einen Wert, zum Beispiel " .. e.k .. (field == "pos" and "=below" or "=3mm"))
          else put(a, field, e.v) end
        end
      end
    end
  end
  return r
end
function P:use(k) if self.map[k] then self.map[k].used = true end end
function P:get(k)
  local a = self.map[k]
  if a then
    a.used = true
    local g = self.all
    if g and (g.dist and not a.dist or g.pos and not a.pos) then   -- Rest aus der Angabe ohne Namen
      local b = {}
      for i, v in pairs(a) do b[i] = v end
      b.dist = a.dist or g.dist
      if not a.pos then b.pos, b.at, b.from, b.x, b.side, b.center = g.pos, g.at, g.from, g.x, g.side, g.center end
      return b
    end
    return a
  end
  return self.all
end
local function plain(s) return (tostring(s):gsub("[%$\\{}_%s]", "")) end
Pl.plain = plain
function P:label(...)
  if not self.plain then
    self.plain = {}
    for k, a in pairs(self.map) do
      local b = self.map[self.plain[plain(k)]]
      if b then                                    -- P_1 in pos und P1 in dist meinen dasselbe
        for i, v in pairs(a) do if b[i] == nil then b[i] = v end end
        a.used = true
      else self.plain[plain(k)] = k end
    end
  end
  local hit
  for i = 1, select("#", ...) do
    local n = select(i, ...)
    local k = n and self.plain[plain(n)]
    if k then self:use(k); hit = k end
  end
  if hit then return self:get(hit) end
  return self.all
end
function P:unused()
  local t = {}
  for k, a in pairs(self.map) do if not a.used then t[#t + 1] = k end end
  table.sort(t)
  return t
end

function Pl.point(a, side, gap)
  local w = type(side) == "number" and side or Pl.angles[side or "above right"]
  if a and a.center then return 0, 0, "center" end
  if a then w = a.side and Pl.angles[a.side] or a.at and not a.from and a.at or w end
  local d = a and a.dist or gap or 0
  if d < 0 then w, d = w + 180, -d end
  w = w % 360
  return w, d, anchors[eighth(w)], eight[eighth(w)]
end
function Pl.node(a, p, side, gap)
  local w, d, anchor = Pl.point(a, side, gap)
  return { p[1] + d * cos(rad(w)), p[2] + d * sin(rad(w)) }, anchor
end

function Pl.along(pts, t)
  local len, sum = {}, 0
  for i = 2, #pts do
    local dx, dy = pts[i][1] - pts[i - 1][1], pts[i][2] - pts[i - 1][2]
    len[i] = pts[i].gap and 0 or sqrt(dx * dx + dy * dy)
    sum = sum + len[i]
  end
  if sum == 0 then return { pts[1][1], pts[1][2] }, 0 end
  local rest = math.max(0, math.min(1, t)) * sum
  for i = 2, #pts do
    if len[i] > 0 and (rest <= len[i] or i == #pts) then
      local s = math.min(1, rest / len[i])
      local dx, dy = pts[i][1] - pts[i - 1][1], pts[i][2] - pts[i - 1][2]
      return { pts[i - 1][1] + s * dx, pts[i - 1][2] + s * dy }, deg(math.atan(dy, dx))
    end
    rest = rest - len[i]
  end
  return { pts[#pts][1], pts[#pts][2] }, 0
end
function Pl.curve(a, pts, t, side, gap)
  local p, w = Pl.along(pts, a and a.at or t)
  side = a and a.side or side
  if a and a.center then return p, "center" end
  -- Senkrechte auf der gewuenschten Seite; ohne Seite nach oben
  local n = cos(rad(w + 90 - (side and Pl.angles[side] or 90))) >= -1e-9 and w + 90 or w - 90
  local s = side and Pl.angles[side] or n
  local d = a and a.dist or gap or 0
  if d < 0 then n, d, s = n + 180, -d, s + 180 end
  return { p[1] + d * cos(rad(n)), p[2] + d * sin(rad(n)) }, anchors[eighth(s)]
end

-- Richtung einer Vorgabe wie "below right,inner sep=1pt" und die uebrigen Optionen
local bearing = {}
for i, n in pairs(anchors) do bearing[n] = 45 * i end
local function direction(def)
  local w, rest = nil, {}
  for _, o in ipairs(K.splittop(def or "")) do
    o = trim(o)
    local n = o:match("^anchor%s*=%s*(%-?[%d%.]+)$")
    if Pl.angles[o] then w = Pl.angles[o]
    elseif n then w = tonumber(n) + 180
    elseif bearing[o:match("^anchor%s*=%s*([%a ]+)$")] then w = bearing[o:match("^anchor%s*=%s*([%a ]+)$")]
    elseif o ~= "" and not o:match("^anchor%s*=") then rest[#rest + 1] = o end
  end
  return w or 90, rest
end
function Pl.tikz(a, def, oncurve)
  local w = a and (a.side and Pl.angles[a.side] or not oncurve and not a.from and a.at)
  if not w and not (a and (a.dist or a.center)) then return def end
  local w0, rest = direction(def)
  if a.center then table.insert(rest, 1, "anchor=center") return table.concat(rest, ",") end
  w = w or w0
  local d = a.dist
  if d and d < 0 then w, d = w + 180, -d end
  local border = (w + 180) % 360
  table.insert(rest, 1, "anchor=" .. (border % 45 == 0 and anchors[eighth(w)] or string.format("%.4g", border)))
  if d then rest[#rest + 1] = string.format("shift={(%.4g:%.4gcm)},inner sep=0pt", w % 360, d) end
  return table.concat(rest, ",")
end

return Pl
