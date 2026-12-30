-- hhgym-euclid.lua -- Schulgeometrie auf tkz-elements (rechnet) und tkz-euclide (zeichnet)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Jeder Befehl erzeugt Text in zwei Sprachen und fuehrt genau diesen Text aus:
--   F:lua(zeile)          Lua-Zeile fuer tkz-elements, wird sofort ausgefuehrt
--   F:tex(zeile)          Zeile fuer tkz-euclide/TikZ, gehoert zum Schritt F.step
--   F:new("H_A", ...)     meldet Punkte an, die eine Lua-Zeile berechnet hat
-- Deshalb zeigt \euclidset{show code} immer, was wirklich gezeichnet wurde.
-- Aufrufe von tkz-elements stehen nur in dieser Datei und in den Bibliotheken
-- hhgym-euclid-<name>.lua, dort immer als Text in F:lua.
--
-- Zustand je Bild: scene.env.z (Punkte), L (Geraden), T (Dreiecke), C (Kreise).
-- Die Tabellen des Dokuments (z, L, T, ... von tkz-elements) bleiben unberuehrt.
local E = {}
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local Pl = require("hhgym-base-place")
local R = D.reader("hhgym-euclid")
local warn, trim, num = R.warn, K.trim, R.num
local rad, deg, abs, min, max = math.rad, math.deg, math.abs, math.min, math.max
E.warn = warn

--------------------------------------------------------------------------------
-- Bilder
--------------------------------------------------------------------------------
local scene
local tables = { "z", "L", "T", "C" }
local function newscene(pid)
  local env = setmetatable({}, { __index = _G })
  for _, t in ipairs(tables) do env[t] = {} end
  return { pid = pid, env = env, lua = {}, seen = {}, tex = {}, names = {}, labelled = {}, marked = {}, placed = {}, at = {}, moved = {} }
end
function E.scene() return scene end

-- Name im Dokument -> Schluessel in z: A' -> Ap, A'' -> App (wie \tkzGetNodes)
local function key(name) return (name:gsub("''$", "pp"):gsub("'$", "p")) end
E.key = key
local function valid(name) return key(name):match("^%a[%w_]*$") ~= nil end
-- Name in Formeln: H_A -> H_{A}, M_AB -> M_{AB}
local function mathname(name)
  local a, b, c = name:match("^([^_']+)_([^']+)('*)$")
  if a then return a .. (#b > 1 and "_{" .. b .. "}" or "_" .. b) .. c end
  return name
end
E.mathname = mathname
-- Zusatz im Namen von Hilfspunkten: B_1 und C' -> B1C' (Strich nur am Ende, sonst p)
local function suffix(...)
  local s = key(table.concat({ ... }, "\1"):gsub("_", "")):gsub("'\1", "p"):gsub("\1", ""):gsub("''", "pp")
  return (s:gsub("pp$", "''"):gsub("p$", "'"))
end
E.suffix = suffix
local function number(x)
  if abs(x) < 5e-11 then x = 0 end
  return (string.format("%.10g", x))
end
E.number = number
local function short(x, d) return K.fmt(x, d or 2) end
E.short = short

local function Z(name) return scene.env.z[key(name)] end
E.point = Z
local function dist(A, B) A, B = Z(A), Z(B) return math.sqrt((A.re - B.re) ^ 2 + (A.im - B.im) ^ 2) end
local function dir(A, B) A, B = Z(A), Z(B) return math.atan(B.im - A.im, B.re - A.re) end
local function cross(A, B, C)
  A, B, C = Z(A), Z(B), Z(C)
  return (B.re - A.re) * (C.im - A.im) - (B.im - A.im) * (C.re - A.re)
end
local function angle(B, A, C) -- Winkel BAC in Grad, 0..180
  local w = abs(deg(dir(A, B) - dir(A, C))) % 360
  return w > 180 and 360 - w or w
end
E.dist, E.dir, E.cross, E.angle = dist, dir, cross, angle

--------------------------------------------------------------------------------
-- Figur: sammelt Text, fuehrt die Lua-Zeilen aus
--------------------------------------------------------------------------------
local F = {}
F.__index = F
local function figure(q) return setmetatable({ q = q, step = 1, steps = 1, lines = {}, new_ = {}, box = {} }, F) end

function F:lua(line)
  if scene.seen[line] then return end
  local f, err = load(line, "hhgym-euclid", "t", scene.env)
  if not f then error("Lua-Zeile nicht lesbar: " .. line .. " (" .. tostring(err) .. ")", 0) end
  local ok, msg = pcall(f)
  if not ok then error((tostring(msg):gsub("^.-tkz%-elements: ", "")), 0) end
  -- ein Punkt bekommt einen neuen Ort: alles davon Abhaengige neu rechnen
  local target = line:match("^(z%.[%w_]+) = ")
  if target then
    if scene.placed[target] then scene.seen = {} end
    scene.placed[target] = true
  end
  scene.seen[line] = true
  scene.lua[#scene.lua + 1] = line
end
function F:new(...)
  for _, n in ipairs({ ... }) do
    if not Z(n) then error("Punkt " .. n .. " wurde nicht berechnet", 0) end
    self.new_[#self.new_ + 1] = n
    scene.names[n] = true
  end
end
function F:tex(line)
  if line:find("\1", 1, true) then line = E.placeline(line) end
  self.lines[#self.lines + 1] = { self.step, line }
end
function F:next() self.step = self.step + 1 self.steps = max(self.steps, self.step) end
-- Tabelle nur einmal anlegen: F:object("L", "AB", 'line:new(z.A, z.B)') -> "L.AB"
function F:object(t, name, code) self:lua(t .. "." .. name .. " = " .. code) return t .. "." .. name end
function F:line(A, B)
  return self:object("L", key(suffix(A, B)), "line:new(z." .. key(A) .. ", z." .. key(B) .. ")")
end
function F:triangle(A, B, C)
  return self:object("T", key(suffix(A, B, C)),
    "triangle:new(z." .. key(A) .. ", z." .. key(B) .. ", z." .. key(C) .. ")")
end
E.figure = figure
E.F = F

local function opt(...) -- Optionen verbinden, leere weglassen
  local t = {}
  for i = 1, select("#", ...) do
    local s = select(i, ...)
    if s and s ~= "" then t[#t + 1] = s end
  end
  return #t > 0 and "[" .. table.concat(t, ", ") .. "]" or ""
end
E.opt = opt

-- acht Richtungen fuer Beschriftungen, lesbar im erzeugten Code
local eight = { [0] = "right", "above right", "above", "above left", "left", "below left", "below", "below right" }
local function side(w) return eight[math.floor(deg(w) / 45 + 0.5) % 8] end
E.side = side

--------------------------------------------------------------------------------
-- Lage der Beschriftungen: pos={c=0.3, A=below, alpha=0.4}, dist={c=3mm}
--------------------------------------------------------------------------------
-- Der Text einer Groesse mit pos oder dist traegt eine unsichtbare Marke \1<Nr>\2. Wer den Text
-- setzt, nimmt sie mit E.take heraus; bei allen uebrigen Zeilen macht das E.placeline.
-- Gelesen werden die Angaben in hhgym-base-place: p.side (Richtung), p.at (Zahl), p.from (Punkt), p.dist (cm).
local places = {}
local angles_ = Pl.angles
function E.placement(O)
  local P = Pl.read(O.pos, O.dist)
  if P then places = {} end
  return P
end
-- Marke an den Text der Groesse k haengen, hinter ein Dollarzeichen am Anfang
local function marked(p, s)
  places[#places + 1] = p
  local m = "\1" .. #places .. "\2"
  return s:sub(1, 1) == "$" and "$" .. m .. s:sub(2) or m .. s
end
function E.mark(P, k, s)
  if not P or not s then return s end
  local p = P:get(k)
  if not p or p.all and not p.dist and not P.sole then return s end -- pos ohne Namen: nur mit P.sole
  return marked(p, s)
end
-- einzige Beschriftung eines Befehls: pos und dist gelten ohne Namen
function E.sole(P, s)
  if not P then return s end
  P.sole = true
  local g = P.all
  if not g or not s then return s end
  return marked({ key = "label", pos = g.pos, at = g.at, from = g.from, side = g.side, dist = g.dist }, s)
end
function E.take(s) -- Text ohne Marke, Angaben zur Lage
  if not s then return s end
  local n = s:match("\1(%d+)\2")
  return n and s:gsub("\1%d+\2", "") or s, n and places[tonumber(n)] or nil
end
local function fail_pos(p, what) error("pos: " .. (p.key == "label" and "" or p.key .. "=") .. p.pos .. " passt nicht; erwartet wird " .. what, 0) end
-- Stelle auf der Strecke von A nach B: 0.3 zaehlt von links (oder unten), "0.3 from B" oder "B" vom Punkt aus
function E.fraction(p, A, B)
  local x, n = p.at, p.from
  if not x then fail_pos(p, "eine Zahl von 0 bis 1, ein Punkt, 0.3 from A oder eine Richtung wie below") end
  local first
  if n then
    if not Z(n) then error("pos: Punkt " .. n .. " gibt es nicht", 0) end
    first = dist(n, A) <= dist(n, B)
  else
    local a, b = Z(A), Z(B)
    first = a.re < b.re - 1e-6 or abs(a.re - b.re) <= 1e-6 and a.im < b.im
  end
  return first and x or 1 - x
end
local function cm(x) return short(x, 3) .. "cm" end
-- Richtung in Grad aus below, above right, ... oder einer Zahl
local function bearing(p, default)
  if not p.pos then return default end
  if p.at and p.side then fail_pos(p, "eine Richtung wie below left oder ein Winkel, nicht beides") end
  return angles_[p.side] or not p.from and p.at or fail_pos(p, "eine Richtung wie below left oder ein Winkel in Grad")
end
E.bearing, E.bearings = bearing, angles_
-- Zeile mit Marke: die Angaben in die Optionen des Textes eintragen
function E.placeline(line)
  local at = line:find("\1", 1, true)
  local _, p = E.take(line)
  local function clean(s) return (s:gsub("\1%d+\2", "")) end
  if not p or p.all or line:find("\\foreach") or line:find("euclid statement", 1, true) then return clean(line) end
  -- Ende der Optionen des Textes suchen; hat er keine, bekommt er welche
  local head, start, i = line:sub(1, at), nil, 1
  while true do
    local a, b = head:find("node", i, true)
    local c, d = head:find("\\tkzLabel%a+", i)
    if c and (not a or c < a) then a, b = c, d end
    if not a then break end
    start, i = b, b + 1
  end
  if not start then return clean(line) end
  local opts = line:match("^%b[]", start + 1)
  local before, after = line:sub(1, start), line:sub(start + 1 + #(opts or ""))
  opts = opts and opts:sub(2, -2) or ""
  local extra = {}
  local path = before:match("%-%- node$") or before:match("tkzLabelSegment$")
  if path then
    local A, B = after:match("^%(([^,()]+),([^,()]+)%)")
    if not A then A, B = before:match("%(([^()]+)%) %-%- node$"), after:match("%(([^()]+)%);$") end
    local known = A and B and Z(A) and Z(B)
    if p.pos and (p.at or not p.side) then extra[1] = "pos=" .. short(known and E.fraction(p, A, B) or not p.from and p.at or fail_pos(p, "eine Zahl von 0 bis 1"), 3) end
    if p.side and not p.dist then extra[#extra + 1] = p.side end
    if p.dist then
      local side_ = p.side
      for _, o in ipairs(K.splittop(opts)) do o = trim(o) if angles_[o] and not side_ then side_ = o end end
      side_ = side_ or "above"
      if p.dist < 0 then side_ = Pl.opposite(side_) end
      extra[#extra + 1] = side_ .. "=" .. cm(abs(p.dist))
    end
  elseif before:match("tkzLabelAngle$") then
    if p.dist then extra[1] = "dist=" .. short(p.dist / (scene.zoom or 1), 3) end
  else
    local w, d = after:match("^ at %(%$%(O%)%+%((%-?[%d%.]+):([%d%.]+)%)%$%)")
    if w and not p.side then
      after = after:gsub("^( at %(%$%(O%)%+%()[^)]*", function(s) return s .. short(bearing(p, tonumber(w)), 3) .. ":" .. short(p.dist and p.dist / (scene.zoom or 1) or tonumber(d), 3) end)
    else
      local own                                             -- Richtung, die der Text schon hat
      for _, o in ipairs(K.splittop(opts)) do own = angles_[trim(o)] or own end
      extra[1] = "shift={(" .. short(bearing(p, own or 90), 3) .. ":" .. cm(p.dist or 0.3) .. ")}"
    end
  end
  return clean(before .. opt(opts, table.unpack(extra)) .. after)
end

function F:segment(style, A, B, extra) self:tex("\\tkzDrawSegment" .. opt(style, extra) .. "(" .. A .. "," .. B .. ")") end
function F:pointlabel(name, text, where, style)
  if not text then return end
  local place
  text, place = E.take(text)
  if place then
    if place.pos and (place.at or not place.side) then
      local w = bearing(place)
      where = ("anchor=%s, shift={(%s:%s)}"):format(short((w + 180) % 360, 3), short(w, 3), cm(place.dist or 0))
    elseif place.pos or place.dist then
      where = place.side or angles_[where] and where or "above right"
      if place.dist then where = where .. "=" .. cm(place.dist) end
    end
  end
  self:tex("\\tkzLabelPoint" .. opt(style or "euclid label", where) .. "(" .. name .. "){" .. text .. "}")
  if self.q.upto and self.step > self.q.upto then return end   -- Schritt wird nicht gezeichnet
  scene.marked[name] = true
  if text == "$" .. mathname(name) .. "$" then scene.labelled[name] = true end
end
-- geschaetzte halbe Breite und Hoehe eines Textes in cm
local function textsize(s)
  if not s then return 0.05, 0.05 end
  s = s:gsub("\\textcolor%s*%b{}", ""):gsub("\\[,;:!]", ""):gsub("\\mathrm", ""):gsub("\\%a+", "x")
    :gsub("[%${}%^_%s]", ""):gsub("=", "xx")
  return max(0.09, 0.09 * #s), 0.12
end
-- Beschriftung einer Strecke auf der Seite, die von P wegzeigt
function F:segmentlabel(A, B, text, P, style, pos)
  if not text then return end
  local place
  text, place = E.take(text)
  local w = dir(A, B) + math.pi / 2
  if P == true or P and cross(A, B, P) > 0 then w = w + math.pi end -- true: rechts von AB
  if place and place.dist and place.dist < 0 then w = w + math.pi end -- andere Seite
  -- breiter Text an einer leicht geneigten Strecke: schraeg ansetzen, sonst schneidet sie ihn
  local where = side(w)
  if (where == "above" or where == "below") and textsize(text) * abs(math.cos(w)) > 0.1 then
    where = where .. (math.cos(w) > 0 and " right" or " left")
  end
  if place then
    if place.side then where = place.side end
    if place.pos and (place.at or not place.side) then pos = short(E.fraction(place, A, B), 3) end
    if place.dist then
      if place.side and place.dist < 0 then where = Pl.opposite(where) end
      where = where .. "=" .. cm(abs(place.dist))
    end
  end
  self:tex("\\tkzLabelSegment" .. opt(style or "euclid label", pos and "pos=" .. pos, where)
    .. "(" .. A .. "," .. B .. "){" .. text .. "}")
end
function F:points(style, ...)
  local n = { ... }
  if #n > 0 then self:tex("\\tkzDrawPoints" .. opt(style or "euclid point") .. "(" .. table.concat(n, ",") .. ")") end
end

-- Winkel BAC mit Bogen, Fuellung und Text; rechte Winkel bekommen ihr Zeichen
-- o: text, size, style, fill (Stil der Fuellung), right = dot|square|false, arc
function F:angle(B, A, C, o)
  o = o or {}
  local text, place = E.take(o.text)
  if place and place.all then place = nil end
  if not o.reflex and cross(A, B, C) < 0 then B, C = C, B end
  local w = angle(B, A, C)
  if o.reflex then w = (deg(dir(A, C) - dir(A, B))) % 360 end
  local reach = min(dist(A, B), dist(A, C))
  local right = o.right == nil and self.q.right or o.right
  local arg = "(" .. B .. "," .. A .. "," .. C .. ")"
  -- Text zwischen die Schenkel: room = kleinster Abstand vom Scheitel, along = halbe Tiefe
  local half = math.sin(rad(min(w, 180) / 2))
  local middle = dir(A, B) + rad(w / 2)
  local hw, hh = textsize(text)
  local zoom = self.q.scale or 1               -- Text wird nicht mit skaliert
  hw, hh = hw / zoom, hh / zoom
  local along = hw * abs(math.cos(middle)) + hh * abs(math.sin(middle))
  local function label(style, d)
    if not text then return end
    if place and place.side then bearing(place) text = o.text   -- Verschiebung: siehe E.placeline
    elseif place then
      d = place.dist and place.dist / zoom or d
      if place.pos then
        local x = not place.from and place.at or fail_pos(place, "eine Zahl von 0 bis 1 oder eine Richtung wie below")
        self:tex(("\\node%s at ($(%s)+(%s:%s)$) {%s};"):format(opt(style), A, short(deg(dir(A, B)) + x * w, 3), short(d, 3), text))
        return
      end
    end
    self:tex("\\tkzLabelAngle" .. opt(style, "dist=" .. short(d)) .. arg .. "{" .. text .. "}")
  end
  local room = 0
  for _, d in ipairs({ dir(A, B), dir(A, C) }) do
    room = max(room, (hw * abs(math.sin(d)) + hh * abs(math.cos(d)) + 0.04) / half)
  end
  if abs(w - 90) < 1e-3 and right and not o.force then
    local size = o.size or min(0.45, 0.35 * reach)
    if o.fill then self:tex("\\tkzFillAngle" .. opt(o.fill, "size=" .. short(size)) .. arg) end
    self:tex("\\tkzMarkRightAngle" .. opt(right == "dot" and "german" or nil, o.style or "euclid angle",
      "size=" .. short(right == "dot" and size or 0.6 * size)) .. arg)
    label("euclid label", max(room, size + along + 0.03))
    return
  end
  local small = hw * zoom < 0.13                    -- kurzer Text steht im Bogen, langer davor
  local size = o.size or min(max(0.62, small and room + along + 0.06 or 0), 0.75 * reach)
  local dist_ = max(room, 0.6 * size)
  if o.text and dist_ + along > size - 0.02 then dist_ = max(room, size + along + 0.05) end
  if o.fill then self:tex("\\tkzFillAngle" .. opt(o.fill, "size=" .. short(size)) .. arg) end
  self:tex("\\tkzMarkAngle" .. opt(o.style or "euclid angle", o.arc and "arc=" .. o.arc, "size=" .. short(size)) .. arg)
  label(o.labelstyle or "euclid label", dist_)
end

--------------------------------------------------------------------------------
-- Aufruf von TeX aus
--------------------------------------------------------------------------------
E.commands = {}      -- name -> { args = Zahl oder nil, free = true (Punkte entstehen erst), run = function(F, P, O) }
local general = D.set("labels;pos;dist;values;given;find;digits;unit;step;solutions;show points;show code;right angle;language;print;name;construct;foot;label;save code;statement;paper;blanks")

-- blanks: Luecken statt der Beschriftungen, mit solutions der Text in Rot.
-- true (alles ausser den Punktnamen), points, all oder einzelne Namen, dazu width=12mm
local RED = "\\textcolor{red!75!black}"
function E.gaps(O, q)
  local v = O.blanks
  if v == nil or v ~= true and tostring(v) ~= "points" and tostring(v) ~= "all" and not tostring(v):find("[=,]") and not K.bool(v, true) then return nil end
  local G = { names = {}, used = {}, width = "8mm", solved = q.solutions }
  if v == true or v == "true" then G.texts = true return G end
  for k, x in pairs(K.parse(K.stripbraces(tostring(v))).map) do
    k = trim(k)
    if k == "width" then G.width = tostring(x):match("^%s*(%d*%.?%d+%s*%a%a)%s*$") or error("blanks: width braucht eine Laenge wie 12mm", 0)
    elseif k == "all" then G.texts, G.points = true, true
    elseif k == "points" then G.points = true
    elseif k == "texts" then G.texts = true
    else G.names[k] = true end
  end
  if not G.texts and not G.points and not next(G.names) then G.texts = true end
  return G
end
-- Luecke fuer den Text s der Groesse k
local function gap(G, k, s, point)
  if G.names[k] then G.used[k] = true
  elseif not (point and G.points or not point and G.texts) then return s end
  return G.solved and RED .. "{" .. s .. "}" or "\\underline{\\hspace{" .. G.width .. "}}"
end
-- fn auf den Text anwenden, der in einer geloesten Luecke steht; eine leere Luecke bleibt
function E.within(s, fn)
  local mark, rest = s:match("^(\1%d+\2)(.*)$")
  mark, rest = mark or "", rest or s
  if rest:find("^\\underline{\\hspace{[^{}]*}}$") then return s end
  local own = rest:sub(1, #RED) == RED and rest:match("^%b{}$", #RED + 1)
  if own then return mark .. RED .. "{" .. fn(own:sub(2, -2)) .. "}" end
  return fn(s)
end
local function unusedgaps(q, O)
  for k in pairs(O.gaps and O.gaps.names or {}) do
    if not O.gaps.used[k] and q.opts:find("blanks") then warn("\\euclid" .. (q.name or "") .. ": blanks: Beschriftung " .. k .. " gibt es hier nicht") end
  end
end

-- Vorgaben und eigene Optionen; unbekannte gehen als TikZ-Optionen an die Hauptlinie
local function options(q, known)
  local set = {}
  for k in pairs(general) do set[k] = true end
  for k in pairs(known or {}) do set[k] = true end
  local O, rest = D.split(q.defaults .. "," .. q.opts, set)
  O.rest = rest
  return O
end
local function common(q, O)
  O.gaps = nil
  q.values = K.bool(O.values, false)
  q.digits = num(O.digits, 2)
  q.unit = O.unit == nil and "cm" or O.unit == true and "" or O.unit
  if q.unit == "none" then q.unit = "" end
  if O.solutions ~= nil then q.solutions = K.bool(O.solutions) end
  local r = O["right angle"]
  q.right = (r == nil or r == true or r == "dot") and "dot" or (r == "square" and "square") or false
  q.upto = O.step ~= nil and O.step ~= true and num(O.step) or nil
  O.gaps = E.gaps(O, q)
end

-- Zahl fuer Beschriftungen in der Schreibweise der Sprache
local function show(q, x, d)
  local s = short(x, d or q.digits)
  return q.lang == "de" and (s:gsub("%.", "{,}")) or s
end
local function length(q, x) return show(q, x) .. (q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}" or "") end
local function degrees(q, x) return show(q, x, min(q.digits, 1)) .. "^\\circ" end
E.show, E.length, E.degrees = show, length, degrees

-- labels={c=$x$, a=} -> function(schluessel, vorgabe) ergibt Text oder nil
-- labels=none: keine Texte; labels=points: nur Punktnamen, auch labels={points, a=$x$}
local function labelmode(O)
  local L = O.labels
  if L == nil or L == true then return nil, {} end
  if not tostring(L):find("=") and not K.bool(L, true) then return "none", {} end
  local m = K.parse(tostring(L)).map
  return m.points and "points" or nil, m
end
E.labelmode = labelmode
-- A, P_1, B' oder ein Punkt des Bildes; a, b, c heissen immer die Seiten
local function pointkey(k)
  return k:match("^%u%d*'*$") or k:match("^%u_%w+'*$") or (not k:match("^[abc]$") and Z(k) ~= nil)
end
local function labeller(O)
  local mode, m = labelmode(O)
  if mode == "none" then return function() return nil end, true, m end
  return function(k, default)
    local v = m[k]
    if v == nil then v = (mode ~= "points" or pointkey(k)) and default or nil end
    if not v or v == true or v == "" then
      if O.place then O.place:use(k) end
      return nil
    end
    if O.gaps then v = gap(O.gaps, k, v, pointkey(k)) end
    return E.mark(O.place, k, v)
  end, false, m
end
E.labeller = labeller

local function names(list)
  local P = {}
  for _, n in ipairs(K.splittop(K.stripbraces(list))) do
    n = trim(n):gsub("^%((.*)%)$", "%1")
    if n ~= "" then
      if not valid(n) then error("Punktname " .. n .. " nicht erlaubt (Buchstabe, dann Buchstaben, Ziffern, _, am Ende ')", 0) end
      P[#P + 1] = n
    end
  end
  return P
end
E.names = names

-- Punkte, die im Bild als Koordinaten stehen, uebernehmen
local function import(list)
  for n, x, y in (list or ""):gmatch("(%S+) (%S+) (%S+);") do
    x, y = tonumber(x), tonumber(y)
    local p = Z(n)
    if not p or abs(p.re - x) > 0.005 or abs(p.im - y) > 0.005 then
      local line = ("z.%s = point:new(%s, %s)"):format(key(n), short(x, 4), short(y, 4))
      if p then scene.seen = {} end       -- Punkt hat sich bewegt: alles neu rechnen
      figure({}):lua(line)
      scene.names[n] = true
    end
  end
end

local function macro(name, text, ...) -- auch Namen mit @
  if ... then token.set_macro(name, text, ...) else token.set_macro(name, text) end
end
local function sprint(s) tex.sprint(s .. " ") end
local function coordinates(list)
  for _, n in ipairs(list) do
    local p = Z(n)
    sprint(("\\coordinate (%s) at (%.6f,%.6f);"):format(n, p.re, p.im))
  end
end

-- lesbarer Text aus \detokenize: \alpha $ -> \alpha$, \protect weg
local function clean(s)
  return (s:gsub("\\protect%s*", ""):gsub("(\\%a+)%s+([^%a%s])", "%1%2"):gsub("##", "#"))
end

local function failed(q, msg)
  warn("\\euclid" .. (q.name or "") .. ": " .. msg)
  sprint("\\node[red, font=\\small, align=center] at (0,0) {\\textbf{??}};")
end

function E.run(q)
  if not scene or scene.pid ~= q.pid then scene = newscene(q.pid) end
  q.defaults, q.opts, q.arg = clean(q.defaults), clean(q.opts), clean(q.arg or "")
  local c = E.commands[q.cmd]
  local f = figure(q)
  scene.zoom = tonumber(q.scale) or 1                      -- Abstaende auf dem Papier bleiben gleich
  local ok, err = pcall(function()
    import(q.coords)
    local O = options(q, c.known)
    common(q, O)
    O.place = E.placement(O)
    f.O = O
    local P = c.raw and q.arg or names(q.arg)
    if not c.raw then
      if c.args and #P ~= c.args then error(c.args .. " Punkte erwartet, " .. #P .. " angegeben", 0) end
      if not c.free then
        for _, n in ipairs(P) do
          if not Z(n) then error("Punkt " .. n .. " gibt es in diesem Bild nicht", 0) end
        end
      end
    end
    c.run(f, P, O)
    unusedgaps(q, O)
    if O.place and q.opts:find("=") then -- nur eigene Angaben melden, keine Voreinstellungen
      if O.place.all and O.place.all.pos and not O.place.sole and not q.defaults:find("pos") then
        error("pos: " .. O.place.all.pos .. " ohne Namen geht nur bei Befehlen mit einer Beschriftung; sonst pos={c=0.3, A=below}", 0)
      end
      for _, k in ipairs(O.place:unused()) do
        if labelmode(O) ~= "none" and not q.defaults:find(k .. "%s*=") then
          warn("\\euclid" .. (q.name or "") .. ": pos/dist: Beschriftung " .. k .. " gibt es hier nicht")
        end
      end
    end
    if q.upto then -- gleicher Ausschnitt fuer jeden Schritt
      local x1, y1, x2, y2 = math.huge, math.huge, -math.huge, -math.huge
      local function add(n) local p = Z(n) x1, y1, x2, y2 = min(x1, p.re), min(y1, p.im), max(x2, p.re), max(y2, p.im) end
      for _, n in ipairs(f.new_) do add(n) end
      if not c.raw then for _, n in ipairs(P) do add(n) end end
      if x1 < x2 + 1 then
        table.insert(f.lines, 1, { 0, ("\\path (%s,%s) rectangle (%s,%s);"):format(short(x1 - 0.6), short(y1 - 0.6), short(x2 + 0.6), short(y2 + 0.6)) })
      end
    end
    if K.bool(O["show points"], false) and not scene.show then
      f.step = 0
      E.tags(f, c.raw and f.new_ or table.move(f.new_, 1, #f.new_, #P + 1, table.move(P, 1, #P, 1, {})))
    end
    if O["show code"] ~= nil and K.bool(O["show code"]) then scene.code = O["show code"] end
    if type(O["save code"]) == "string" then scene.save = O["save code"] end
    if O.paper ~= nil and scene.paper == nil then E.setpaper(O.paper) end
  end)
  if not ok then return failed(q, tostring(err)) end
  coordinates(f.new_)
  -- Ein Name kann im selben Bild ein zweites Mal vergeben werden. \tkzGetNodes kennt nur
  -- den letzten Ort; E.write setzt solche Punkte deshalb vor jedem Befehl neu.
  local here = {}
  for _, n in ipairs(f.new_) do
    local p, old = Z(n), scene.at[n]
    if old and (abs(old.re - p.re) > 1e-6 or abs(old.im - p.im) > 1e-6) then scene.moved[n] = true end
    scene.at[n] = p
    here[#here + 1] = { n, p.re, p.im }
  end
  scene.tex[#scene.tex + 1] = here
  tex.sprint("\\gdef\\euclidStepCount{" .. f.steps .. "}")
  E.maxstep = max(E.maxstep or 1, f.steps)       -- fuer \euclidStages
  for _, l in ipairs(f.lines) do
    if not q.upto or l[1] <= q.upto then
      scene.tex[#scene.tex + 1] = l[2]
      sprint(l[2])
    end
  end
end

-- Befehle, die Text statt einer Figur setzen: E.texts[name](q, O) ergibt den Text
E.texts = {}
function E.text(name, q)
  q.defaults, q.opts, q.arg = clean(q.defaults), clean(q.opts), clean(q.arg)
  local t = E.texts[name]
  local ok, s = pcall(function()
    local O = options(q, t.known)
    common(q, O)
    local s = t.run(q, O)
    unusedgaps(q, O)
    return s
  end)
  if not ok then warn("\\euclid" .. q.name .. ": " .. tostring(s)) s = "\\textbf{??}" end
  tex.sprint(s)
end

--------------------------------------------------------------------------------
-- alle Punktnamen anzeigen
--------------------------------------------------------------------------------
-- Zusammenfallende Punkte teilen sich ein Schild.
function E.tags(f, list, at)
  local groups, done = {}, {}
  for _, n in ipairs(list) do
    if not done[n] then
      done[n] = true
      local p = at and at[n] or Z(n)
      local x, y = p.re or p[1], p.im or p[2]
      local g
      for _, h in ipairs(groups) do if abs(h.x - x) < 0.02 and abs(h.y - y) < 0.02 then g = h end end
      if not g then g = { x = x, y = y } groups[#groups + 1] = g end
      g[#g + 1] = n
    end
  end
  -- Schild dorthin, wo am wenigsten andere Punkte sind
  for _, g in ipairs(groups) do
    local open_ = {}                        -- Namen, die noch nicht im Bild stehen
    for _, n in ipairs(g) do if not scene.labelled[n] then open_[#open_ + 1] = n end end
    local best, score = "above right", -1
    for _, d in ipairs({ { "above right", 1, 1 }, { "below right", 1, -1 }, { "above left", -1, 1 }, { "below left", -1, -1 } }) do
      local s = math.huge
      for _, h in ipairs(groups) do
        if h ~= g then s = min(s, math.sqrt((h.x - g.x - 0.35 * d[2]) ^ 2 + (h.y - g.y - 0.2 * d[3]) ^ 2)) end
      end
      if s > score + 0.05 then best, score = d[1], s end
    end
    f:tex("\\tkzDrawPoint[euclid named point](" .. g[1] .. ")")
    if #open_ > 0 then f:tex("\\tkzLabelPoint[euclid point name, " .. best .. "](" .. g[1] .. "){"
      .. (table.concat(open_, ", "):gsub("_", "\\_")) .. "}") end
  end
end
-- Knoten dieses Bildes: pgf speichert zu jedem Namen die Nummer des Bildes
function E.nodes(pid)
  local head, out = "pgf@sh@pi@", {}
  for _, t in ipairs(tex.hashtokens()) do
    if t:sub(1, #head) == head then
      local n = t:sub(#head + 1)
      if token.get_macro(t) == pid and n:match("^%a[%w_]*'*$") and not n:match("^tkz") then out[#out + 1] = n end
    end
  end
  table.sort(out)
  macro("euclid@names", table.concat(out, ","))
end
function E.showall(coords)
  local f, list, at = figure({}), {}, {}
  for n, x, y in coords:gmatch("(%S+) (%S+) (%S+);") do
    list[#list + 1] = n
    at[n] = { tonumber(x), tonumber(y) }
  end
  E.tags(f, list, at)
  for _, l in ipairs(f.lines) do scene.tex[#scene.tex + 1] = l[2] sprint(l[2]) end
end

--------------------------------------------------------------------------------
-- Umgebung euclidscene
--------------------------------------------------------------------------------
function E.options(q)   -- vor \begin{tikzpicture}
  local own = D.set("show points;show code;save code;print;paper")
  local O = D.split(clean(q.defaults) .. "," .. clean(q.opts), own)
  local _, rest = D.split(clean(q.opts), own)      -- Vorgaben der Befehle gehen nicht an das Bild
  E.pending = { show = K.bool(O["show points"], false),
    code = O["show code"] ~= nil and K.bool(O["show code"]) and O["show code"] or nil,
    save = type(O["save code"]) == "string" and O["save code"] or nil, options = rest, paper = O.paper }
  local p = O.print
  if p ~= nil and p ~= "bw" and p ~= "color" then warn("print: bw oder color, nicht " .. tostring(p)) p = nil end
  macro("euclid@print", p or "")
  macro("euclid@tikz", rest)
end
function E.printof(opts) -- print=... aus den Optionen eines Befehls, der allein steht
  local p = D.split(clean(opts), D.set("print")).print
  if p ~= nil and p ~= "bw" and p ~= "color" then warn("print: bw oder color, nicht " .. tostring(p)) end
  tex.sprint(-2, (p == "bw" or p == "color") and "print=" .. p or "")
end
function E.begin(pid)
  scene = newscene(pid)
  for k, v in pairs(E.pending or {}) do if k ~= "paper" then scene[k] = v end end
  scene.framed = true                              -- in euclidscene, also mit eigenem Ende
  if E.pending and E.pending.paper then
    local ok, err = pcall(E.setpaper, E.pending.paper)
    if not ok then warn("euclidscene: " .. tostring(err)) end
  end
  E.pending = nil
end
function E.finish(pid)    -- setzt \euclid@show und \euclid@code (0 aus, 1 mit Bild, 2 nur Code)
  if not scene or scene.pid ~= pid then scene = newscene(pid) end
  macro("euclid@show", scene.show and "1" or "0")
  macro("euclid@paper", scene.paper and "1" or "0")
end
function E.mode()
  macro("euclid@code", scene.code == nil and "0" or scene.code == "only" and "2" or "1", "global")
end

--------------------------------------------------------------------------------
-- Papier unter der Figur: paper, paper=dots, paper=mm, paper={step=1, axes, margin=0.5, window={x1,y1,x2,y2}}
--------------------------------------------------------------------------------
local function numbers(v, n, name)
  local t = {}
  for _, s in ipairs(K.splittop(K.stripbraces(tostring(v)))) do t[#t + 1] = tonumber(trim(s)) or error("paper: " .. name .. ": Zahl erwartet, nicht " .. s, 0) end
  if #t ~= n then error("paper: " .. name .. " braucht " .. n .. " Zahlen", 0) end
  return t
end
function E.setpaper(v)
  if v == false or v == "false" or v == "none" then scene.paper = false return end
  if not scene.framed then warn("paper geht nur in euclidscene und bei Befehlen, die allein stehen") return end
  local g = { step = 0.5, margin = 0.25 }
  if v ~= true and v ~= "true" then
    for k, x in pairs(K.parse(K.stripbraces(tostring(v))).map) do
      if k == "dots" or k == "mm" or k == "axes" then g[k] = K.bool(x, true)
      elseif k == "step" or k == "margin" then g[k] = numbers(x, 1, k)[1]
      elseif k == "window" then
        g.window = numbers(x, 4, k)
        if g.window[3] <= g.window[1] or g.window[4] <= g.window[2] then error("paper: window braucht x1 < x2 und y1 < y2", 0) end
      elseif tonumber(k) then g.step = tonumber(k)
      elseif k ~= "lines" then error("paper: " .. k .. " unbekannt (dots, mm, axes, step, margin, window)", 0) end
    end
  end
  if g.step <= 0 or g.margin < 0 then error("paper: step muss positiv sein, margin darf nicht negativ sein", 0) end
  if g.mm then g.step = 0.5 end
  scene.paper = g
end
function E.lattice() -- Gitterpunkte mit ganzen Zahlen, wenn die Szene kein anderes Papier hat
  if scene.framed and scene.paper == nil then E.setpaper("dots,step=1") end
end
-- Am Ende der Szene: Rahmen des Bildes auf ganze Kaestchen erweitern. Im Bild liegt das Gitter auf
-- der Hintergrundebene, im erzeugten Code stehen seine Zeilen am Anfang.
function E.drawpaper(x1, y1, x2, y2)
  local g, d = scene.paper, scene.paper.step
  if g.window then x1, y1, x2, y2 = table.unpack(g.window)
  else
    if g.axes then x1, y1, x2, y2 = min(x1, 0), min(y1, 0), max(x2, 0), max(y2, 0) end
    local m = g.margin
    x1, y1 = math.floor((x1 - m) / d + 1e-6) * d, math.floor((y1 - m) / d + 1e-6) * d
    x2, y2 = math.ceil((x2 + m) / d - 1e-6) * d, math.ceil((y2 + m) / d - 1e-6) * d
  end
  local nx, ny = math.floor((x2 - x1) / d + 1e-6), math.floor((y2 - y1) / d + 1e-6)
  if nx > 300 or ny > 300 or g.dots and nx * ny > 10000 then warn("paper: step ist zu klein fuer dieses Bild") return end
  local t = {}
  local function lines(style, step) -- ein Hauch laenger, sonst fehlt durch Rundung manchmal die letzte Linie
    t[#t + 1] = ("\\draw[%s, step=%s] (%s,%s) grid (%s,%s);"):format(style, short(step, 4), short(x1 - 0.001, 4), short(y1 - 0.001, 4), short(x2 + 0.001, 4), short(y2 + 0.001, 4))
  end
  if g.dots then
    t[1] = ("\\foreach \\i in {0,...,%d} \\foreach \\j in {0,...,%d} \\fill[euclid paper dot] ({%s+%s*\\i},{%s+%s*\\j}) circle[radius=0.6pt];"):format(
      nx, ny, short(x1, 4), short(d, 4), short(y1, 4), short(d, 4))
  elseif g.mm then lines("euclid paper fine", 0.1) lines("euclid paper half", 0.5) lines("euclid paper main", 1)
  else lines("euclid paper", d) end
  if g.axes then
    t[#t + 1] = ("\\draw[euclid paper axis] (%s,0) -- (%s,0) node[euclid tick label, below] {$x$};"):format(short(x1, 4), short(x2 + 0.3, 4))
    t[#t + 1] = ("\\draw[euclid paper axis] (0,%s) -- (0,%s) node[euclid tick label, left] {$y$};"):format(short(y1, 4), short(y2 + 0.3, 4))
    local function ticks(a, b, code)
      local n = {}
      for i = math.ceil(a - 1e-6), math.floor(b + 1e-6) do if i ~= 0 then n[#n + 1] = i end end
      if #n > 0 then t[#t + 1] = ("\\foreach \\i in {%s} %s"):format(table.concat(n, ","), code) end
    end
    ticks(x1, x2 - 0.2, "\\draw (\\i,0) +(0,1.5pt) -- +(0,-1.5pt) node[euclid tick label, below] {$\\i$};")
    ticks(y1, y2 - 0.2, "\\draw (0,\\i) +(1.5pt,0) -- +(-1.5pt,0) node[euclid tick label, left] {$\\i$};")
  end
  sprint("\\begin{scope}[on background layer]")
  for i, l in ipairs(t) do table.insert(scene.tex, i, l) sprint(l) end
  sprint("\\end{scope}")
end

--------------------------------------------------------------------------------
-- erzeugten Code schreiben
--------------------------------------------------------------------------------
-- Stile euclid ... mit ihren aktuellen Werten, damit der Code allein laeuft
local function styles(lines)
  local out, seen, queue = {}, {}, {}
  local function scan(s)
    for a in s:gmatch("%[(.-)%]") do for _, k in ipairs(K.splittop(a)) do
      k = trim(k)
      if k:match("^euclid [%w ]+$") and not seen[k] then seen[k] = true queue[#queue + 1] = k end
    end end
  end
  for _, l in ipairs(lines) do scan(l) end
  local i = 1
  while queue[i] do
    local body = token.get_macro("pgfk@/tikz/" .. queue[i] .. "/.@cmd")
    local parts = {}                        -- append style haengt weitere \pgfkeysalso an
    for part in (body or ""):gmatch("\\pgfkeysalso%s*(%b{})") do parts[#parts + 1] = part:sub(2, -2) end
    if #parts > 0 then
      body = table.concat(parts, ", ")
      body = clean(body)
      scan("[" .. body .. "]")
      out[#out + 1] = "  " .. queue[i] .. "/.style={" .. body .. "},"
    end
    i = i + 1
  end
  table.sort(out)
  return out
end
E.styles = styles
function E.write(file)
  file = scene.save or file
  local body = {}
  for _, l in ipairs(scene.tex) do
    if type(l) == "string" then body[#body + 1] = l
    else for _, p in ipairs(l) do
      if scene.moved[p[1]] then body[#body + 1] = ("\\coordinate (%s) at (%s,%s);"):format(p[1], short(p[2], 5), short(p[3], 5)) end
    end end
  end
  local t, marks = {}, {}
  local st = styles(body)
  if token.get_macro("euclid@bwon") == "1" then
    t[1] = "\\selectcolormodel{gray}%"
  end
  if #st > 0 then
    t[#t + 1] = "\\tikzset{"
    for _, s in ipairs(st) do t[#t + 1] = s end
    t[#t + 1] = "}%"
  end
  t[#t + 1] = "\\directlua{"
  marks[1] = #t
  t[#t + 1] = "  init_elements()"
  for _, l in ipairs(scene.lua) do t[#t + 1] = "  " .. l end
  marks[2] = #t
  t[#t + 1] = "}%"
  t[#t + 1] = "\\begin{tikzpicture}" .. ((scene.options or "") ~= "" and "[" .. scene.options .. "]" or "")
  t[#t + 1] = "  \\tkzGetNodes"
  for _, l in ipairs(body) do t[#t + 1] = "  " .. l end
  t[#t + 1] = "\\end{tikzpicture}"
  local h, err = io.open(file, "w")
  if not h then return warn("Code laesst sich nicht schreiben: " .. tostring(err)) end
  h:write(table.concat(t, "\n"), "\n")
  h:close()
  macro("euclid@file", file)
  macro("euclid@la", tostring(marks[1]))
  macro("euclid@lb", tostring(marks[1] + 1))
  macro("euclid@lc", tostring(marks[2]))
  macro("euclid@ld", tostring(marks[2] + 1))
end

--------------------------------------------------------------------------------
-- Werte: \euclidValue{length(A,B)}
--------------------------------------------------------------------------------
local function valueenv()
  local env = K.mathenv("deg")
  local function P(p) if type(p) ~= "table" then error("Punkt fehlt", 0) end return p end
  local function len(A, B) A, B = P(A), P(B) return math.sqrt((A.re - B.re) ^ 2 + (A.im - B.im) ^ 2) end
  local function tri(A, B, C) return triangle:new(P(A), P(B), P(C)) end
  env.length = len
  env.angle = function(B, A, C)
    P(A) P(B) P(C)
    local w = abs(deg(math.atan(B.im - A.im, B.re - A.re) - math.atan(C.im - A.im, C.re - A.re))) % 360
    return w > 180 and 360 - w or w
  end
  env.area = function(...)
    local p, s = { ... }, 0
    for i, a in ipairs(p) do local b = P(p[i % #p + 1]) s = s + P(a).re * b.im - a.im * b.re end
    return abs(s) / 2
  end
  env.perimeter = function(...)
    local p, s = { ... }, 0
    for i, a in ipairs(p) do s = s + len(a, p[i % #p + 1]) end
    return s
  end
  env.circumradius = function(...) return tri(...).circumradius end
  env.inradius = function(...) return tri(...).inradius end
  env.x = function(A) return P(A).re end
  env.y = function(A) return P(A).im end
  env.distance = function(A, B, C) return 2 * env.area(A, B, C) / len(B, C) end
  return setmetatable(env, { __index = function(_, k) return scene and scene.env.z[k] end })
end
local function prime(s) return (s:gsub("([%a][%w_]*)''", "%1pp"):gsub("([%a][%w_]*)'", "%1p")) end
function E.value(expr)
  local x, err = K.eval(prime(clean(expr)), valueenv())
  if not x then warn("\\euclidValue: " .. (err or "kein Wert")) end
  return x
end
function E.raw(expr) local x = E.value(expr) tex.sprint(x and number(x) or "0") end
function E.formatted(expr, opts, lang)
  local x = E.value(expr)
  if not x then return tex.sprint("\\textbf{??}") end
  local O = K.parse(clean(opts)).map
  tex.sprint("\\ensuremath{" .. show({ lang = lang, digits = 2 }, x, num(O.digits, 2)) .. "}")
end

package.loaded["hhgym-euclid"] = E
require("hhgym-euclid-core")
return E
