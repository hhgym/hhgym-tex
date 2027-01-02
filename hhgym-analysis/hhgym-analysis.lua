-- hhgym-analysis.lua -- Analysis auf tkz-fn: Szenen, Funktionen, Beschriftungen, Texte
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Zeichenbefehle stehen in T.cmd.<Name>(F, m, args). Sie werden zweimal benutzt: Zuerst rechnet der Befehl und meldet mit F:see,
-- welchen Ausschnitt er braucht. Er liefert eine Funktion, die spaeter im fertigen Koordinatensystem zeichnet.
--   F:tex(zeile)          Zeile fuer tkz-fn oder TikZ, gehoert zum Schritt F.step; genau diese Zeilen zeigt show code
--   F:next()              naechster Schritt
--   F:see(x1,x2,y1,y2)    gewuenschter Ausschnitt;  F:window() -> x1,x2,y1,y2 (beim Zeichnen)
--   F:read(text)          Funktion (hhgym-analysis-calc-function) mit den Optionen values, positive, var;  F:num(text)
--   F:def(f)              Name von f in tkz-fn (legt ihn mit \tkzFnDef an)
--   F:curve(f, o)         Graph: o = { style=, from=, to=, label=, name=, t=, side=, keep= }
--   F:line(stil, p, q, ..), F:area(stil, punkte), F:point(x, y, stil), F:marks(f, { x, .. }, stil)
--   F:extend(p, q)        Enden der Geraden durch p und q am Rand des Ausschnitts
--   F:label{ text=, name=, x=, y=, side=, gap=, style= }      Beschriftung an einem Punkt, sucht selbst einen freien Platz
--   F:co(x, y)            "(x,y)" fuer TikZ;  F:cm(x, y) Ort in cm;  F:user(a, b) zurueck
-- T.known.<Name>: eigene Optionen; was weder dort noch bei den Optionen der Szene steht, ist TikZ und geht an das Wichtigste im Bild.
-- Texte: T.texts.<Name>(C, m, args), T.textknown.<Name>. Rechenwege: hhgym-analysis-steps.lua.
local T = { cmd = {}, known = {}, texts = {}, textknown = {}, stepkinds = {}, store = {} }
ana = T
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local Pl = require("hhgym-base-place")
local B = require("hhgym-base-table")
local A = require("hhgym-analysis-calc-function")
local S = require("hhgym-analysis-calc-study")
local E = require("hhgym-cas-expression")
local Cal = require("hhgym-cas-calculus")
T.K, T.D, T.B, T.Pl, T.A, T.S, T.E, T.Cal = K, D, B, Pl, A, S, E, Cal
local R = D.reader("hhgym-analysis")
local warn, trim = R.warn, K.trim
T.warn, T.R = warn, R
local abs, max, min, floor, ceil, huge, sqrt = math.abs, math.max, math.min, math.floor, math.ceil, math.huge, math.sqrt

-- tkz-fn kennt dann auch diese Namen
if tkzfn and tkzfn.env then for k, v in pairs(A.env) do if rawget(tkzfn.env, k) == nil then tkzfn.env[k] = v end end end

------------------------------------------------------------------------
-- Zahlen und Texte
------------------------------------------------------------------------
function T.fail(s) error({ s }, 0) end
function T.say(C, de, en) return C.lang == "de" and de or en end
function T.flag(v, default) if v == nil then return default end return v == true or v == "true" end
function T.dec(C, s) return C.lang == "de" and (s:gsub("%.", "{,}")) or s end
-- hoechstens d Nachkommastellen, ohne Nullen am Ende
function T.fixed(C, x, d)
  if abs(x) >= 1e7 or x ~= 0 and abs(x) < 0.5 * 10 ^ -(d or 2) then
    local a, e = ("%.2e"):format(x):match("^(.-)e(.*)$")
    return T.dec(C, (a:gsub("%.?0+$", ""))) .. "\\cdot 10^{" .. tonumber(e) .. "}"
  end
  return T.dec(C, K.fmt(x, d or 2))
end
function T.math(s) return "$" .. s .. "$" end
local function visible(s) return (Pl.visible(s):gsub("\\%a+", "x"):gsub("[{}$^_\\]", "")) end
T.visible = visible
-- genauer Wert als Formel, sonst gerundet: v = Term, Zahl oder { t =, x = }; zweiter Wert: "=" oder "\approx"
function T.exact(C, v, d)
  local t, x
  if E.is(v) then t, x = v, E.value(v, {}) elseif type(v) == "table" then t, x = v.t, v.x else x = v end
  if x and abs(x) == huge then return x > 0 and "\\infty" or "-\\infty", "=" end
  if t then return A.short(t, C.o), "=" end
  if x == floor(x) and abs(x) < 1e6 then return ("%d"):format(x), "=" end
  return T.fixed(C, x, d or C.digits or 2), "\\approx"
end
-- "=4,5" oder "\approx 4,33"
function T.near(C, x, d)
  local s = T.fixed(C, x, d)
  local y = tonumber((s:gsub("{,}", "."):gsub(",", ".")))
  return (y and abs(y - x) < 1e-10 * max(1, abs(x)) and "=" or "\\approx ") .. s
end
-- Summe auf der obersten Ebene?
function T.issum(s) return s:gsub("%b{}", ""):gsub("%b()", ""):sub(2):find("[%+%-]") ~= nil end
-- kurz genug fuer ein Bild: genau oder gerundet
function T.brief(C, v)
  local s, rel = T.exact(C, v)
  local x = E.is(v) and E.value(v, {}) or type(v) == "table" and v.x or v
  if rel == "=" and (C.numbers == "decimal" or C.numbers ~= "exact" and #visible(s) > 7) and type(x) == "number" and x == x then
    if C.numbers == "decimal" and x == floor(x) then return s, rel end
    return T.fixed(C, x, C.digits or 2), "\\approx"
  end
  return s, rel
end
-- Brueche im Text- und Paarsatz klein, im Exponenten bleiben sie, wie sie sind
function T.small(s) return (s:gsub("(%^{%-?)\\frac", "%1\\FRAC"):gsub("\\frac", "\\tfrac"):gsub("\\FRAC", "\\frac")) end
function T.pair(C, x, y)
  x, y = T.small(x), T.small(y)
  return C.lang == "de" and "(" .. x .. "\\mid " .. y .. ")" or "(" .. x .. "," .. y .. ")"
end
function T.list(v)
  local L = {}
  for _, s in ipairs(K.splittop(K.stripbraces(type(v) == "string" and v or ""))) do s = trim(s) if s ~= "" then L[#L + 1] = K.stripbraces(s) end end
  return L
end
-- "1,2,...,5", "a:b" bleibt Text
function T.numbers(C, v)
  local L, r = T.list((tostring(v or ""):gsub("\\l?dots%s*", "..."))), {}
  for i, s in ipairs(L) do
    if s == "..." then
      local a, b = r[#r] or 0, T.num(C, L[i + 1]) or 0
      local st = #r > 1 and r[#r] - r[#r - 1] or b >= a and 1 or -1
      for k = 1, 500 do local x = a + k * st if st > 0 and x > b - st + 1e-9 or st < 0 and x < b - st - 1e-9 then break end r[#r + 1] = x end
    else r[#r + 1] = T.num(C, s) end
  end
  return r
end
function T.num(C, v, default)
  if v == nil or v == true or v == "" then return default end
  local x, err = A.num(v, C and C.o)
  if not x then warn(err) return default end
  return x
end
-- "a:b" -> Terme oder nil
function T.range(C, v)
  if type(v) ~= "string" then return nil end
  local q = K.splittop(K.stripbraces(v), ":")
  if #q ~= 2 then warn("Bereich a:b erwartet, nicht '" .. v .. "'") return nil end
  return trim(q[1]) ~= "" and trim(q[1]) or nil, trim(q[2]) ~= "" and trim(q[2]) or nil
end
-- Optionen values={a=2}, positive={a}, var -> Vorgaben fuer A.read
function T.readopts(C, m)
  local o = { store = T.store, lang = C.lang, positive = {} }
  if type(m.values) == "string" then
    o.values, o.terms = {}, {}
    for _, e in ipairs(K.parse(m.values).order) do
      local t = e.v and A.term(e.v)
      if E.is(t) then o.values[e.k], o.terms[e.k] = E.value(t, {}), t else warn("values: " .. e.raw .. " nicht lesbar") end
    end
  end
  for _, p in ipairs(T.list(m.positive)) do o.positive[#o.positive + 1] = p end
  if type(m.var) == "string" then o.var = m.var end
  return o
end
local samples = { 1.7, 1.3, 2.3, 0.7, 1.1 }
-- Funktion lesen; o.sample: Parameter ohne Wert bekommen zum Zeichnen und Probieren Werte
function T.read(C, s, sample)
  local o = C.o
  local n = trim(s):match("^([fghFGH])'*$")
  if n and not T.store[n] and not (o.values and o.values[n]) then T.fail("Funktion " .. n .. " ist nicht definiert") end
  local f, err = A.read(s, o)
  if not f then T.fail(err) end
  if #f.params > 0 and sample ~= false then
    local V = {}
    for i, p in ipairs(f.params) do V[p] = samples[(i - 1) % #samples + 1] end
    f = A.read(s, setmetatable({ sample = V }, { __index = o }))
  end
  return f
end
local function context(q, m)
  local C = { lang = q.lang == "en" and "en" or "de", solutions = q.solutions, m = m, digits = tonumber(m.digits) or nil, numbers = type(m.numbers) == "string" and m.numbers or nil }
  C.o = T.readopts(C, m)
  return C
end
T.context = context

------------------------------------------------------------------------
-- Szene
------------------------------------------------------------------------
local scene
local scenekeys = D.set("x;y;width;height;equal;grid;axes;xlabel;ylabel;xstep;ystep;trig;ticks;origin;step;highlight;show code;pos;dist;labels;values;positive;var;digits;numbers;gap dots;graph;trim;view;size;scene")
local function merge(...)
  local L = {}
  for i = 1, select("#", ...) do local s = select(i, ...) if s and trim(s) ~= "" then L[#L + 1] = s end end
  return table.concat(L, ",")
end
function T.open(q)
  T.store = setmetatable({}, { __index = T.store })
  local m, rest = D.split(merge(q.defaults, q.opts), scenekeys)
  if q.alone then rest = "" end
  scene = { m = m, rest = rest, figures = {}, k = 0, lines = {}, labels = {}, obstacles = {}, boxes = {}, defs = {}, used = {}, steps = 1,
    step = 1, lang = q.lang, alone = q.alone, solutions = q.solutions, shown = tonumber(m.step) }
  scene.C = context(q, m)
  scene.places = Pl.read(m.pos, m.dist, warn)
end

local F = {}
F.__index = F
function T.run(q)
  local cmd = T.cmd[q.cmd]
  if scene.ready then return T.draw() end
  local known = T.known[q.cmd]
  known = type(known) == "string" and D.set(known) or known or {}
  T.known[q.cmd] = known
  local all = setmetatable({}, { __index = function(_, k) return known[k] or scenekeys[k] end })
  local m, rest = D.split(merge(scene.alone and "" or "", q.defaults, q.opts), all)
  -- Optionen der Szene gelten auch fuer den Befehl, wenn er sie nicht selbst nennt
  for _, k in ipairs { "values", "positive", "var", "digits", "numbers", "labels", "gap dots", "graph" } do if m[k] == nil then m[k] = scene.m[k] end end
  local f = setmetatable({ m = m, rest = rest, name = q.cmd, lang = scene.C.lang, solutions = scene.solutions, step = 1, labels = m.labels ~= "false" and m.labels ~= "none" }, F)
  local C = context({ lang = scene.C.lang, solutions = scene.solutions }, m)
  f.C = C
  for k, v in pairs(C) do if f[k] == nil then f[k] = v end end
  f.places = Pl.read(m.pos, m.dist, warn)
  scene.figures[#scene.figures + 1] = f
  local ok, r = pcall(cmd, f, m, q.args)
  if ok then f.draw = r
  else
    if type(r) ~= "table" then error(r, 0) end
    warn("\\ana" .. q.cmd .. ": " .. r[1])
    f.bad = r[1]
  end
end
function F:see(x1, x2, y1, y2) self.want = self.want or {} self.want[#self.want + 1] = { x1, x2, y1, y2 } end
-- Namen gelten bis zum Ende der Szene: \anaDraw{f(x)=x^2}\anaPoint{f}{1}
function F:read(s, sample)
  local f = T.read(self.C, s, sample)
  if f.name and s:find("=") and not s:find("'") then T.store[f.name] = T.read(self.C, s, false) self.C.o.store = T.store end
  return f
end
function F:num(v, default) return T.num(self.C, v, default) end
-- Ausschnitt, in dem man f gut sieht
function F:fit(f, o)
  local x1, x2, y1, y2, trig = S.window(f, o)
  if trig and not scene.m.trig then scene.trig = scene.trig or 2 end
  scene.var = scene.var or f.var
  self:see(x1, x2, y1, y2)
  self.want[#self.want].soft = true
  return x1, x2, y1, y2
end

local function tidy(x) return (("%.10g"):format(abs(x) < 1e-12 and 0 or x)) end
T.tidy = tidy
-- Ausschnitt und Massstab festlegen; setzt die Makros \ana@x, \ana@y, \ana@tikz
function T.layout()
  local m, C = scene.m, scene.C
  for _, f in ipairs(scene.figures) do
    if scene.alone then for k, v in pairs(f.m) do if scenekeys[k] and m[k] == nil then m[k] = v end end scene.C.digits = f.C.digits end
  end
  if scene.alone then scene.shown = tonumber(m.step) end
  local x1, x2, y1, y2 = huge, -huge, huge, -huge
  local first
  for _, f in ipairs(scene.figures) do
    for _, w in ipairs(f.want or {}) do
      if w[1] then x1, x2 = min(x1, w[1]), max(x2, w[2]) end
      if w[3] then
        if not w.soft then y1, y2 = min(y1, w[3]), max(y2, w[4])
        elseif not first then y1, y2, first = min(y1, w[3]), max(y2, w[4]), w
        else
          local h = first[4] - first[3]
          y1, y2 = min(y1, max(w[3], first[3] - 0.6 * h)), max(y2, min(w[4], first[4] + 0.6 * h))
        end
      end
    end
  end
  if x1 == huge then x1, x2 = -5, 5 end
  if y1 == huge then y1, y2 = -5, 5 end
  local a, b = T.range(C, m.x)
  a, b = T.num(C, a), T.num(C, b)
  local c, d = T.range(C, m.y)
  c, d = T.num(C, c), T.num(C, d)
  x1, x2, y1, y2 = a or x1, b or x2, c or y1, d or y2
  if x2 <= x1 then x2 = x1 + 1 end
  if y2 <= y1 then y2 = y1 + 1 end
  local w, h = R.num(m.width, 7), R.num(m.height, 5)
  if T.flag(m.equal) then
    local u = m.height and not m.width and h / (y2 - y1) or not m.height and w / (x2 - x1) or min(w / (x2 - x1), h / (y2 - y1))
    if not m.height and (y2 - y1) * u > 9 then u = 9 / (y2 - y1) end
    w, h = u * (x2 - x1), u * (y2 - y1)
  end
  local trig = m.trig and (m.trig == true and 2 or tonumber(m.trig)) or m.trig == nil and not m.xstep and scene.trig or nil
  if m.trig == "false" then trig = nil end
  local sx = T.num(C, m.xstep) or trig and math.pi / trig or B.nice(x2 - x1, max(2, floor(w / 0.75)))
  local sy = T.num(C, m.ystep) or B.nice(y2 - y1, max(2, floor(h / 0.7)))
  if trig and not m.trig then while (x2 - x1) / sx > w / 0.8 and trig > 0.5 do trig = trig / 2 sx = math.pi / trig end if trig < 1 then trig = 1 end end
  if not a and not trig then x1 = floor(x1 / sx * 2 + 1e-6) * sx / 2 end
  if not b and not trig then x2 = ceil(x2 / sx * 2 - 1e-6) * sx / 2 end
  if not c then y1 = floor(y1 / sy * 2 + 1e-6) * sy / 2 end
  if not d then y2 = ceil(y2 / sy * 2 - 1e-6) * sy / 2 end
  if T.flag(m.equal) then
    local u = w / (x2 - x1)
    h = u * (y2 - y1)
  end
  local ux, uy = w / (x2 - x1), h / (y2 - y1)
  -- sehr grosse oder kleine Zahlen: eine Einheit in TikZ ist dann ein Teilstrich
  local kx, ky = (ux < 0.02 or ux > 200) and sx or 1, (uy < 0.02 or uy > 200) and sy or 1
  scene.w = { x1 = x1, x2 = x2, y1 = y1, y2 = y2, w = w, h = h, ux = ux, uy = uy, kx = kx, ky = ky, sx = sx, sy = sy, trig = trig }
  token.set_macro("ana@tikz", ("x=%scm, y=%scm%s"):format(tidy(K.fmt(ux * kx, 5)), tidy(K.fmt(uy * ky, 5)), (scene.rest ~= "" and ", " .. scene.rest or "")
    -- gleich breite Bilder untereinander: nur die Zeichenflaeche zaehlt
    .. (T.flag(m.trim) and (", trim left=%scm, trim right=%scm"):format(tidy(x1 * ux), tidy(x2 * ux)) or "")))
  scene.ready = true
end
function F:window() local w = scene.w return w.x1, w.x2, w.y1, w.y2 end
function F:size() return scene.w end
function F:cm(x, y) local w = scene.w return { (x - w.x1) * w.ux, (y - w.y1) * w.uy } end
function F:user(a, b) local w = scene.w return w.x1 + a / w.ux, w.y1 + b / w.uy end
local function short(x, u)                      -- Koordinate mit etwa 0,001 cm Genauigkeit
  local d = max(0, ceil(math.log(u * 1000, 10)))
  return K.fmt(x, min(d, 12))
end
function F:co(x, y)
  local w = scene.w
  return "(" .. short(x / w.kx, w.ux * w.kx) .. "," .. short(y / w.ky, w.uy * w.ky) .. ")"
end
function F:xy(x, y) local w = scene.w return short(x, w.ux) .. "," .. short(y, w.uy) end
function F:tex(s) scene.lines[#scene.lines + 1] = { scene.base + self.step - 1, s } end
function F:next() self.step = self.step + 1 end
function F:opt(...) return merge(...) end

local function init()
  local w, m, C = scene.w, scene.m, scene.C
  local f = F
  local function put(s) scene.lines[#scene.lines + 1] = { 0, s } end
  local k = ""
  if w.kx ~= 1 then k = k .. ", xstep=" .. tidy(w.kx) end
  if w.ky ~= 1 then k = k .. ", ystep=" .. tidy(w.ky) end
  put(("\\tkzFnInit[xmin=%s, xmax=%s, ymin=%s, ymax=%s%s]"):format(tidy(w.x1), tidy(w.x2), tidy(w.y1), tidy(w.y2), k))
  local grid = m.grid
  if T.flag(grid) or grid == "fine" then
    put(("\\tkzFnGrid[dx=%s, dy=%s%s]"):format(w.trig and "pi/" .. tidy(w.trig) or tidy(w.sx), tidy(w.sy), grid == "fine" and ", sub, subdx=" .. tidy(w.sx / 2) .. ", subdy=" .. tidy(w.sy / 2) or ""))
  end
  if m.axes ~= "false" and m.axes ~= "none" then
    local function lab(v, default) if v == nil then return default end if v == "none" or v == "false" then return "none" end return K.stripbraces(v) end
    local o = { w.trig and "trig=" .. tidy(w.trig) or "dx=" .. tidy(w.sx), "dy=" .. tidy(w.sy), "xlabel={" .. lab(m.xlabel, "$" .. A.nametex(scene.var or "x") .. "$") .. "}", "ylabel={" .. lab(m.ylabel, "$y$") .. "}" }
    if m.axes == "box" then o[#o + 1] = "box" end
    if m.ticks == "false" or m.ticks == "none" then o[#o + 1] = "ticks=false" o[#o + 1] = "labels=false" elseif m.ticks == "plain" then o[#o + 1] = "labels=false" end
    if m.origin == "false" or m.origin == "none" then o[#o + 1] = "origin=false" elseif m.origin then o[#o + 1] = "origin={" .. m.origin .. "}" else o[#o + 1] = "origin={$0$}" end
    put("\\tkzFnAxes[" .. table.concat(o, ", ") .. "]")
  end
  local x0, y0 = f:cm(0, 0)[1], f:cm(0, 0)[2]
  -- Achsen und ihre Zahlen sind belegt
  for i = 0, 60 do
    if y0 >= 0 and y0 <= w.h then scene.obstacles[#scene.obstacles + 1] = { w.w * i / 60, y0, 0.5 } end
    if x0 >= 0 and x0 <= w.w then scene.obstacles[#scene.obstacles + 1] = { x0, w.h * i / 60, 0.5 } end
  end
  if m.ticks ~= "false" and m.ticks ~= "none" and m.axes ~= "none" and m.axes ~= "false" then
    for j = ceil(w.x1 / w.sx - 1e-9), floor(w.x2 / w.sx - 1e-6) do if j ~= 0 then scene.boxes[#scene.boxes + 1] = { f:cm(j * w.sx, 0)[1], max(0, min(y0, w.h)) - 0.28, 0.3, 0.2, soft = true } end end
    for j = ceil(w.y1 / w.sy - 1e-9), floor(w.y2 / w.sy - 1e-6) do if j ~= 0 then scene.boxes[#scene.boxes + 1] = { max(0, min(x0, w.w)) - 0.3, f:cm(0, j * w.sy)[2], 0.3, 0.15, soft = true } end end
  end
end
local function emit(from)
  local c = luatexbase and luatexbase.registernumber and luatexbase.registernumber("catcodetable@latex") or -1
  local shown, hidden = scene.shown, false
  for i = from, #scene.lines do
    local l = scene.lines[i]
    local hide = shown and l[1] > shown and l[2]:sub(1, 7) ~= "\\tkzFnD" .. "e" and not l[2]:find("^\\tkzFnInit")
    if hide ~= hidden and (hide or hidden) then tex.print(c, hide and "\\begin{scope}[ana covered]" or "\\end{scope}") hidden = hide end
    tex.print(c, l[2])
  end
  if hidden then tex.print(c, "\\end{scope}") end
end
function T.start()
  scene.base = 1
  init()
  emit(1)
end
-- den naechsten Befehl zeichnen
function T.draw()
  scene.k = scene.k + 1
  local f = scene.figures[scene.k]
  if not f then return end
  local from = #scene.lines + 1
  if f.bad then f:tex("\\node[red, font=\\small, align=center] at " .. f:co((scene.w.x1 + scene.w.x2) / 2, (scene.w.y1 + scene.w.y2) / 2) .. " {\\textbf{??}};")
  elseif f.draw then
    local ok, r = pcall(f.draw)
    if not ok then if type(r) ~= "table" then error(r, 0) end warn("\\ana" .. f.name .. ": " .. r[1]) end
  end
  scene.steps = max(scene.steps, scene.base + f.step - 1)
  scene.base = scene.base + f.step
  emit(from)
end

------------------------------------------------------------------------
-- Bausteine
------------------------------------------------------------------------
-- Name in tkz-fn: f, df, ddf; ungueltige Zeichen entfallen
function F:def(f)
  for _, d in ipairs(scene.defs) do if d[1] == f.lua then return d[2] end end
  if f.lua == "0" then return "0" end
  local base = (f.name or "f"):gsub("[^%w]", "")
  if not base:match("^%a") then base = "f" end
  local n = ("d"):rep(f.order) .. base
  local k, name = 1, n
  while scene.used[name] or A.env[name] do k = k + 1 name = n .. "_" .. k end
  if name == "x" or name == "e" or name == "t" then name = name .. "_1" end
  scene.used[name] = true
  scene.defs[#scene.defs + 1] = { f.lua, name }
  local lua = f.lua
  if f.sample then lua = lua:gsub("%f[%w_]([%a_][%w_]*)", function(w) return f.sample[w] and "(" .. tidy(f.sample[w]) .. ")" or nil end) end
  self:tex("\\tkzFnDef{" .. name .. "}{" .. lua .. "}")
  return name
end
-- zusammenhaengende Stuecke des Graphen im Ausschnitt
function F:branches(f, from, to)
  local x1, x2 = self:window()
  from, to = max(from or -huge, x1), min(to or huge, x2)
  if from >= to then return {} end
  local e = (x2 - x1) * 1e-6
  local L, cuts = {}, {}
  local dom = S.domain(f, { from = from, to = to })
  for _, g in ipairs(S.gaps(f, { from = from, to = to })) do if g.kind ~= "removable" then cuts[#cuts + 1] = g.x end end
  for _, v in ipairs(dom) do
    local a, b = A.endpoint(v.a, from), A.endpoint(v.b, to)
    if v.a and not v.ca then a = a + e end
    if v.b and not v.cb then b = b - e end
    for _, c in ipairs(cuts) do
      if c > a + 2 * e and c < b - 2 * e then L[#L + 1] = { a, c - e } a = c + e end
    end
    if b > a then L[#L + 1] = { a, b } end
  end
  return L
end
function F:curve(f, o)
  o = o or {}
  local name = self:def(f)
  scene.drawn = scene.drawn or {}
  scene.drawn[f.lua] = true
  local x1, x2, y1, y2 = self:window()
  local wide = S.period(f) and 400 or nil
  local n = o.samples or tonumber(self.m.samples) or wide
  local all = {}
  for _, b in ipairs(self:branches(f, o.from, o.to)) do
    local dom = (b[1] > x1 + 1e-9 or b[2] < x2 - 1e-9) and "domain=" .. short(b[1], 1e4) .. ":" .. short(b[2], 1e4) or ""
    self:tex("\\tkzFnDraw[" .. merge(o.style or "ana curve", dom, n and "samples=" .. n) .. "](" .. name .. ")")
    for i = 0, 240 do
      local x = b[1] + (b[2] - b[1]) * i / 240
      local y = f(x)
      if y == y and y >= y1 and y <= y2 then
        local p = self:cm(x, y)
        scene.obstacles[#scene.obstacles + 1] = { p[1], p[2], 1 }
        if i == 0 or #all > 0 and all[#all].i ~= i - 1 then p.gap = true end
        p.i = i
        all[#all + 1] = p
      end
    end
  end
  if o.label and self.labels and #all > 1 then self:label { text = o.label, name = o.name, key = o.key, pts = all, t = o.t, side = o.side, style = o.labelstyle } end
  return all
end
-- Graph fuer Befehle, die ihn nur brauchen: in einer Szene nicht ein zweites Mal
function F:graph(f, o)
  o = o or {}
  scene.drawn = scene.drawn or {}
  if scene.drawn[f.lua] or self.m.graph == "false" then self:def(f) return end
  if o.label == nil then o.label = T.curvename(self.C, f) o.name = f.name and f:symbol() end
  return self:curve(f, o)
end
function F:obstacle(x, y, k) local p = self:cm(x, y) scene.obstacles[#scene.obstacles + 1] = { p[1], p[2], k or 1 } end
function F:line(style, ...)
  local L = {}
  local P = { ... }
  for i, p in ipairs(P) do
    L[i] = self:co(p[1], p[2])
    if i > 1 then for j = 0, 20 do self:obstacle(P[i - 1][1] + (p[1] - P[i - 1][1]) * j / 20, P[i - 1][2] + (p[2] - P[i - 1][2]) * j / 20, 0.6) end end
  end
  self:tex("\\draw[" .. style .. "] " .. table.concat(L, "--") .. ";")
end
function F:area(style, pts)
  local L = {}
  for i, p in ipairs(pts) do L[i] = self:co(p[1], p[2]) end
  self:tex("\\path[" .. style .. "] " .. table.concat(L, "--") .. "--cycle;")
end
function F:point(x, y, style)
  local x1, x2, y1, y2 = self:window()
  local h = 1e-6 * (x2 - x1)
  if x ~= x or y ~= y or x < x1 - h or x > x2 + h or y < y1 - 1e-6 * (y2 - y1) or y > y2 + 1e-6 * (y2 - y1) then return false end
  self:tex("\\node[" .. (style or "ana point") .. "] at " .. self:co(x, y) .. " {};")
  local p = self:cm(x, y)
  scene.boxes[#scene.boxes + 1] = { p[1], p[2], 0.07, 0.07 }
  return true
end
-- Gerade durch p und q (oder mit Steigung) bis zum Rand
function F:extend(p, q, far)
  local x1, x2, y1, y2 = self:window()
  local dx, dy = q[1] - p[1], q[2] - p[2]
  local lo, hi = -huge, huge
  local function cut(d, a, b)
    if abs(d) < 1e-300 then return end
    local u, v = a / d, b / d
    if u > v then u, v = v, u end
    lo, hi = max(lo, u), min(hi, v)
  end
  cut(dx, x1 - p[1], x2 - p[1]) cut(dy, y1 - p[2], y2 - p[2])
  if lo >= hi then return nil end
  if far then                                 -- nur ein Stueck der Laenge far cm nach beiden Seiten
    local w = scene.w
    local l = sqrt((dx * w.ux) ^ 2 + (dy * w.uy) ^ 2)
    local a, b = type(far) == "table" and far[1] or -far / l, type(far) == "table" and far[2] or far / l
    lo, hi = max(lo, a), min(hi, b)
  end
  return { p[1] + lo * dx, p[2] + lo * dy }, { p[1] + hi * dx, p[2] + hi * dy }
end
-- Beschriftung merken; gesetzt wird sie am Ende der Szene, wenn alle Kurven bekannt sind
function F:label(l)
  if not self.labels or l.text == nil or l.text == "" then return end
  l.step, l.places = scene.base + self.step - 1, self.places
  if l.x then
    local x1, x2, y1, y2 = self:window()
    if not l.free and (l.x < x1 - 1e-9 or l.x > x2 + 1e-9 or l.y < y1 - 1e-9 or l.y > y2 + 1e-9) then return end
    l.p = self:cm(l.x, l.y)
  end
  scene.labels[#scene.labels + 1] = l
end
-- Breite und Hoehe eines Textes in cm, geschaetzt
local function size(text)
  local w, h = 0, 1
  for s in (text .. "\\\\"):gmatch("(.-)\\\\") do
    local v = visible(s:gsub("\\d?t?frac(%b{})(%b{})", function(a, b) return #a > #b and a or b end))
    w = max(w, 0.17 * (utf8.len(v) or #v) + 0.05)
    h = h + 1
  end
  return w, 0.36 * (h - 1) * (text:find("frac") and 1.5 or 1)
end
T.textsize = size
local sides = { "above right", "above left", "below right", "below left", "above", "below", "right", "left" }
local dirs = { right = { 1, 0 }, ["above right"] = { 1, 1 }, above = { 0, 1 }, ["above left"] = { -1, 1 }, left = { -1, 0 }, ["below left"] = { -1, -1 }, below = { 0, -1 }, ["below right"] = { 1, -1 } }
local function cost(cx, cy, w, h)
  local W = scene.w
  local c = 0
  local x1, x2, y1, y2 = cx - w / 2 - 0.03, cx + w / 2 + 0.03, cy - h / 2 - 0.03, cy + h / 2 + 0.03
  for _, o in ipairs(scene.obstacles) do if o[1] > x1 and o[1] < x2 and o[2] > y1 and o[2] < y2 then c = c + o[3] end end
  for _, b in ipairs(scene.boxes) do
    if b[1] + b[3] > x1 and b[1] - b[3] < x2 and b[2] + b[4] > y1 and b[2] - b[4] < y2 then c = c + (b.soft and 3 or 12) end
  end
  c = c + 6 * (max(0, -x1 - 0.3) + max(0, x2 - W.w - 0.6) + max(0, -y1 - 0.3) + max(0, y2 - W.h - 0.3))
  return c
end
local function setlabels()
  for _, l in ipairs(scene.labels) do
    local w, h = size(l.text)
    local gap = l.gap or l.pts and 0.1 or 0.12
    local a = Pl.pick(scene.places, l.places, l.text, l.name, l.key)
    local p, anchor, side
    if l.pts then
      if a then
        p, anchor = Pl.curve(a, l.pts, a.at or l.t or 0.95, a.side or l.side, a.dist or gap)
      else
        local best = huge
        for i = 0, 18 do
          local t = l.t and l.t + (i % 2 == 0 and 1 or -1) * ceil(i / 2) * 0.05 or 0.97 - 0.05 * i
          if t >= 0 and t <= 1 then
            local q, dir = Pl.along(l.pts, t)
            for _, n in ipairs { dir + 90, dir - 90 } do
              local s = Pl.side(n)
              local d = dirs[s]
              local x, y = q[1] + gap * math.cos(math.rad(n)), q[2] + gap * math.sin(math.rad(n))
              local c = cost(x + d[1] * w / 2, y + d[2] * h / 2, w, h) + 0.25 * i + (l.side and l.side ~= s and 1 or 0)
              if c < best then best, p, side = c, { x, y }, s end
            end
          end
        end
      end
    elseif a then
      p, anchor = Pl.node(a, l.p, l.side or "above right", gap)
      if a.center then anchor = "center" end
    else
      local best = huge
      local list = { l.side }
      if l.corner then                           -- in eine Ecke des Bildes
        local W = scene.w
        local y0 = max(0, min(W.w, (0 - W.x1) * W.ux))
        for i, q in ipairs { { y0 + 0.15, W.h - 0.1, 1 }, { W.w - 0.1, W.h - 0.1, -1 }, { 0.1, W.h - 0.1, 1 }, { W.w - 0.1, h + 0.1, -1 }, { 0.1, h + 0.1, 1 }, { W.w + 0.15, W.h - 0.3, 1 } } do
          local c = cost(q[1] + q[3] * w / 2, q[2] - h / 2, w, h) + 0.2 * i - (i == 6 and 6 * max(0, 0.15 + w - 0.6) or 0) + (i == 6 and 2 or 0)
          if c < best then best, p, side = c, { q[1], q[2] }, q[3] > 0 and "below right" or "below left" end
        end
        list = {}
      elseif l.center then                           -- in eine Flaeche: dort, wo nichts stoert, sonst etwas verschoben
        for _, q in ipairs { { 0, 0 }, { 0, 0.3 }, { 0, -0.3 }, { 0.35, 0 }, { -0.35, 0 }, { 0.3, 0.3 }, { -0.3, -0.3 } } do
          local x, y = l.p[1] + q[1], l.p[2] + q[2]
          local c = cost(x, y, w, h) + 3 * (abs(q[1]) + abs(q[2]))
          if c < best then best, p = c, { x, y } end
        end
        list, anchor = {}, "center"
      end
      if l.p and not l.fixed then for _, s in ipairs(sides) do list[#list + 1] = s end end
      for i, s in ipairs(list) do
        local d = dirs[s]
        local g = (d[1] ~= 0 and d[2] ~= 0) and gap * 0.7 or gap
        local x, y = l.p[1] + d[1] * g, l.p[2] + d[2] * g
        local c = cost(x + d[1] * w / 2, y + d[2] * h / 2, w, h) + 0.2 * i
        if c < best then best, p, side = c, { x, y }, s end
      end
    end
    local names = { right = "west", ["above right"] = "south west", above = "south", ["above left"] = "south east", left = "east", ["below left"] = "north east", below = "north", ["below right"] = "north west" }
    anchor = anchor or names[side]
    local ax = ({ west = 1, ["south west"] = 1, ["north west"] = 1, east = -1, ["south east"] = -1, ["north east"] = -1 })[anchor] or 0
    local ay = ({ south = 1, ["south west"] = 1, ["south east"] = 1, north = -1, ["north east"] = -1, ["north west"] = -1 })[anchor] or 0
    scene.boxes[#scene.boxes + 1] = { p[1] + ax * w / 2, p[2] + ay * h / 2, w / 2, h / 2 }
    local x, y = F:user(p[1], p[2])
    scene.lines[#scene.lines + 1] = { l.step, "\\tkzFnText[" .. merge(l.style or "ana label", "anchor=" .. anchor) .. "](" .. F:xy(x, y) .. "){" .. l.text .. "}" }
  end
end
function T.finish()
  local from = #scene.lines + 1
  setlabels()
  emit(from)
  for _, f in ipairs(scene.figures) do for _, k in ipairs(f.places and f.places:unused() or {}) do
    if not (scene.places and scene.places.map[k]) then warn("pos/dist: keine Beschriftung " .. k) end end end
  tex.sprint("\\anaStepCount{" .. scene.steps .. "}")
end
-- Zustand fuer die Schachtelung sichern
function T.close()
  local code = scene.m["show code"]
  token.set_macro("ana@code", code and code ~= "false" and (code == "only" and "2" or "1") or "0")
  T.last = scene
  scene = nil
  T.store = getmetatable(T.store).__index
end
function T.save(file, tikz)
  local f = assert(io.open(file, "w"))
  f:write("\\begin{tikzpicture}[" .. tikz .. "]\n")
  for _, l in ipairs(T.last.lines) do f:write("  ", l[2], "\n") end
  f:write("\\end{tikzpicture}\n")
  f:close()
end
function T.scene() return scene end
function F:scene() return scene end

------------------------------------------------------------------------
-- Namen, Werte, Texte
------------------------------------------------------------------------
function T.define(name, s, opts)
  name = trim(name)
  local m = D.split(opts or "", D.set("values;positive;var"))
  local C = { lang = "de" }
  local o = T.readopts(C, m)
  local n, q, v = name:match("^(%a[%w_{}]*)('*)%((%a+)%)$")
  if n then name, o.var = n, v end
  local f, err = A.read(s, o)
  if not f then warn("\\anaDefine{" .. name .. "}: " .. err) return end
  if f.order > 0 or f.name then f = setmetatable({}, { __index = f, __call = function(_, x) return f(x) end }) f.cache = nil end
  f.name, f.order, f.base, f.plain = name:gsub("[{}]", ""), 0, nil, nil
  -- neu anlegen, damit Ableitungen den neuen Namen tragen
  local g = setmetatable({ name = f.name, order = 0, var = f.var, o = f.o, pieces = f.pieces, params = f.params, lua = f.lua, eval = f.eval, t = f.t, src = f.src, piecewise = f.piecewise, sample = f.sample }, A.meta)
  T.store[g.name] = g
end
local parts = {}
function T.load(list)
  for w in (list or ""):gmatch("[^,]+") do
    if not parts[w] then parts[w] = true require("hhgym-analysis-" .. w)(T) end
  end
end
-- Rechenwege einer anderen Bibliothek mitbenutzen (nur Lua)
function T.nice(span, n) return B.nice(span, n) end
function T.need(list) T.load(list) end
function T.text(q)
  local known = T.textknown[q.cmd]
  if type(known) ~= "table" then known = D.set((known or "") .. ";values;positive;var;digits;numbers;blank;blanks;step;highlight;labels") T.textknown[q.cmd] = known end
  local m, rest = D.split(merge(q.defaults, q.opts), known)
  rest = select(2, D.split(q.opts or "", known))
  if trim(rest) ~= "" and trim(select(2, D.split(rest, scenekeys))) ~= "" then warn("\\ana" .. q.cmd .. ": Option unbekannt: " .. rest) end
  local C = context(q, m)
  C.blank, C.step, C.highlight = T.flag(m.blank) or T.flag(m.blanks), tonumber(m.step), T.flag(m.highlight)
  local ok, s = pcall(T.texts[q.cmd], C, m, q.args)
  if not ok then
    if type(s) ~= "table" then error(s, 0) end
    warn("\\ana" .. q.cmd .. ": " .. s[1])
    s = "\\textbf{??}"
  end
  local c = luatexbase and luatexbase.registernumber and luatexbase.registernumber("catcodetable@latex") or -1
  tex.sprint(c, s)
end
-- mehrere Bilder mit gleichem x-Bereich untereinander: L = { { Optionen, Inhalt }, .. }
function T.stack(C, m, L, x1, x2, h)
  local w = m.width or "7"
  local R0 = {}
  for i, p in ipairs(L) do
    R0[i] = "\\begin{anascene}[" .. merge("x=" .. tidy(x1) .. ":" .. tidy(x2) .. ", width=" .. w .. ", height=" .. (m.height or h or "3") .. ", trim", p[1]) .. "]" .. p[2] .. "\\end{anascene}"
  end
  return "\\begin{tabular}{@{}c@{}}" .. table.concat(R0, "\\\\[2pt]") .. "\\end{tabular}"
end
function T.gap(C, s) return C.blank and "\\anaGap{$\\displaystyle " .. s .. "$}" or s end
T.load("steps,core")
return T
