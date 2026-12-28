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
--   Pl.pick(scene, own, text, name, ..)  Angaben fuer eine Beschriftung, die eigene Optionen own und die
--                                  Optionen der ganzen Szene haben kann; der Name in der Szene geht vor
--   P:unused()                     Liste der Namen, nach denen nie gefragt wurde
--   Pl.both(pos, dist, scenepos, scenedist, fail)  eigene Angaben und die der Szene als ein P mit label und unused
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
--   Pl.split(spec)                 trennt pos und dist aus einer Optionsliste heraus: uebrige Optionen, pos, dist
--   Pl.restyle(a, opts, onpath)    Optionen opts eines Knotens mit der Lage a; onpath: Knoten auf einem Weg
--   Pl.options(pos, dist, scenepos, scenedist, text, def, radius, onpath)
--                                  fuer Aufrufe aus TeX: Lage der Beschriftung text als Optionen; def "above",
--                                  radius: Abstand in cm, ab dem dist zaehlt (Rand einer Scheibe)
--   Pl.nodes(code, P, names)       names: weitere Namen { [Text] = Name }; verschiebt in fertigem TikZ-Code die Knoten, deren Text P nennt. Eine Zahl ist
--                                  an einem Weg die Stelle, an einem Punkt (node .. at, circle) der Winkel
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
local umlaut = { a = "ä", o = "ö", u = "ü", A = "Ä", O = "Ö", U = "Ü" }
-- \frac{3}{10} heisst auch 3/10, 0{,}3 auch 0.3
local function plain(s) return (tostring(s):gsub("\\%a*frac%s*{([^{}]*)}%s*{([^{}]*)}", "%1/%2"):gsub("{,}", "."):gsub('\\"{?([aouAOU])}?', umlaut):gsub("[%$\\{}_%s]", "")) end
Pl.plain = plain
function P:label(...)
  if not self.plain then
    self.plain = {}
    for k0, a in pairs(self.map) do
      local k = Pl.visible(k0)
      local b = self.map[self.plain[plain(k)]]
      if b then                                    -- P_1 in pos und P1 in dist meinen dasselbe
        for i, v in pairs(a) do if b[i] == nil then b[i] = v end end
        a.used = true
      else self.plain[plain(k)] = k0 end
    end
  end
  local hit
  for i = 1, select("#", ...) do
    local n = select(i, ...)
    local k = n and self.plain[plain(Pl.visible(tostring(n)))]
    if k then self:use(k); hit = k end
  end
  if hit then return self:get(hit) end
  return self.all
end
function Pl.pick(scene, own, ...)
  local s = scene and scene:label(...)
  local o = own and own:label(...)
  return s and not s.all and s or o or s
end
-- eigene Angaben und die der Szene zusammen, zum Beispiel fuer Pl.nodes; nil, wenn alle fehlen
local B = {}
B.__index = B
-- Leser fuer Kerne mit pos und dist an der Szene und am Objekt o: function(o, ...) wie Pl.pick
function Pl.placing(scene, fail)
  return function(o, ...)
    local own = Pl.read(o.pos, o.dist, fail)
    local a = Pl.pick(scene, own, o.key, ...)
    for _, k in ipairs(own and own:unused() or {}) do fail("pos/dist: keine Beschriftung " .. k) end
    return a
  end
end
function Pl.both(pos, dist, scenepos, scenedist, fail)
  local own, scene = Pl.read(pos, dist, fail), Pl.read(scenepos, scenedist, fail)
  return (own or scene) and setmetatable({ own = own, scene = scene }, B)
end
function B:label(...) return Pl.pick(self.scene, self.own, ...) end
function B:unused()                       -- nur eigene Namen: die der Szene koennen zu einem anderen Befehl gehoeren
  local t = {}
  for _, k in ipairs(self.own and self.own:unused() or {}) do
    if not (self.scene and self.scene.map[k]) then t[#t + 1] = k end
  end
  return t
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

-- Text s an den Punkt p der Ausgabe o (hhgym-base-draw) setzen
function Pl.put(o, style, p, a, side, gap, s)
  local q, anchor = Pl.node(a, p, side, gap)
  o:node(style .. ", anchor=" .. anchor, q, s)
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

function Pl.split(spec)
  spec = spec or ""
  if not (spec:find("pos", 1, true) or spec:find("dist", 1, true)) then return spec end
  local rest, m = {}, {}
  for _, e in ipairs(K.parse(spec).order) do
    if e.k == "pos" or e.k == "dist" then m[e.k] = e.v else rest[#rest + 1] = e.raw end
  end
  if m.pos == nil and m.dist == nil then return spec end
  return table.concat(rest, ","), m.pos, m.dist
end

-- Text eines Knotens ohne Schriftbefehle, damit sein Name nur aus dem Sichtbaren besteht
local fonts = {}
for w in ("tiny scriptsize footnotesize small normalsize large bfseries itshape sffamily rmfamily strut displaystyle "
  .. "textstyle scriptstyle ensuremath mathrm mathbf mathit mathsf text textbf textit textsf textrm mbox hbox "
  .. "vphantom hphantom boldsymbol vec"):gmatch("%a+") do fonts[w] = "" end
local function visible(t)
  t = t:gsub("\\[tc]?e?x?t?color%s*%b{}", ""):gsub("\\[,;:! ]", ""):gsub("~", "")
  return (t:gsub("\\(%a+)", fonts))
end
Pl.visible = visible

-- Optionen eines Knotens mit der Lage a; onpath: Knoten auf einem Weg
function Pl.restyle(a, opts, onpath)
  local w0, rest = nil, {}
  for _, o in ipairs(K.splittop(opts)) do
    local q = trim(o)
    local n = q:match("^anchor%s*=%s*(.-)$")
    local side = Pl.angles[q] and q or trim(q:match("^([%a ]+)=") or "")
    if n then w0 = bearing[n] or tonumber(n) and tonumber(n) + 180 or w0
    elseif Pl.angles[side] then w0 = Pl.angles[side]
    elseif not (onpath and a.at and (q == "midway" or q:match("^near ") or q:match("^at ") or q:match("^pos%s*="))) then
      rest[#rest + 1] = o
    end
  end
  if a.center then rest[#rest + 1] = "anchor=center"
  else
    local w = a.side and Pl.angles[a.side] or not onpath and not a.from and a.at or w0
    local d = a.dist
    if w and d and d < 0 then w, d = w + 180, -d end
    if w then
      local border = (w + 180) % 360
      rest[#rest + 1] = "anchor=" .. (border % 45 == 0 and anchors[eighth(w)] or string.format("%.4g", border))
      if d then rest[#rest + 1] = string.format("shift={(%.4g:%.4gcm)},inner sep=0pt", w % 360, d) end
    elseif d then rest[#rest + 1] = string.format("hhgym dist=%.4g", d) end   -- Richtung steht im Stil
  end
  if onpath and a.at then rest[#rest + 1] = string.format("pos=%.4g", a.at) end
  return table.concat(rest, ",")
end
function Pl.options(pos, dist, scenepos, scenedist, text, def, radius, onpath)
  local warn = K.warner("hhgym")
  local function read(p, d) return Pl.read(p ~= "" and p or nil, d ~= "" and d or nil, warn) end
  local a = Pl.pick(read(scenepos, scenedist), read(pos, dist), visible(text))
  if not a then return radius and def .. "=" .. radius .. "cm" or def end
  if not radius then return Pl.restyle(a, def, onpath) end
  if a.center then return "anchor=center" end
  local w, d, anchor = Pl.point(a, def, 0)          -- negatives dist: andere Seite
  return string.format("anchor=%s,shift={(%.4g:%.4gcm)}%s", anchor, w, radius + d, a.dist and ",inner sep=0pt" or "")
end
function Pl.nodes(code, places, names)
  if not places then return code end
  local out, last, i = {}, 1, 1
  while true do
    local s, e = code:find("node%s*%f[%[({]", i)
    if not s then break end
    i = e + 1
    if not code:sub(math.max(1, s - 1), s - 1):match("%a") then
      -- Aufbau: node [Optionen] (Name) at (Stelle) {Text}
      local p, o1, o2, at = e + 1, nil, nil, false
      while true do
        p = code:find("%S", p)
        local c = p and code:sub(p, p)
        if c == "[" then
          local _, q = code:find("^%b[]", p)
          if not q then break end
          if not o1 then o1, o2 = p, q end
          p = q + 1
        elseif c == "(" then
          local _, q = code:find("^%b()", p)
          if not q then break end
          p = q + 1
        elseif code:find("^at%A", p or 1) then at, p = true, p + 2
        else
          local _, q
          if c == "{" then _, q = code:find("^%b{}", p) end
          if q and not (o1 and code:sub(o1, o2):find("hhgym fixed", 1, true)) then
            local a = places:label(visible(code:sub(p + 1, q - 1)), names and names[code:sub(p + 1, q - 1)])
            local before = trim(code:sub(math.max(1, s - 120), s - 1))
            local point = at or before:match("circle%s*%b[]$") or before:match("circle%s*%b()$") or before:match("coordinates%s*%b{}$")
            if a and not (point and a.all and places.pathsonly) and code:sub(p + 1, q - 1):find("%S") then
              local new = "[" .. Pl.restyle(a, o1 and code:sub(o1 + 1, o2 - 1) or "", not point) .. "]"
              if o1 then
                out[#out + 1] = code:sub(last, o1 - 1) .. new
                last = o2 + 1
              else
                out[#out + 1] = code:sub(last, e) .. new
                last = e + 1
              end
            end
          end
          if q then i = q + 1 end
          break
        end
      end
    end
  end
  if last == 1 then return code end
  out[#out + 1] = code:sub(last)
  return table.concat(out)
end

return Pl
