-- hhgym-cartesian.lua -- Koordinatensystem, Punkte und Vektoren zeichnen, Werte und Rechenwege setzen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Rechnung: hhgym-cartesian-calc-objects.lua.  Im Raum zeichnet hhgym-solids, in der Ebene dieses Modul.
-- Jeder Zeichenbefehl zerfaellt in einfache Teile (item), die beide Ausgaben kennen:
--   { type = "path",  pts, color, width, dash, arrow }      { type = "dot", p, color }
--   { type = "label", pts = { p } oder { p, q }, text, side, gap, color, at }    { type = "axes", .. }
--   { type = "face",  pts, color, opacity, border }  (nur Raum: Vieleck)
--   { type = "name",  name, p }  (nur Raum: Punkt fuer die Befehle von hhgym-solids)
local C = {}
local K = require("hhgym-base")
local O = require("hhgym-cartesian-calc-objects")
local B = require("hhgym-cas-latex")
local E = require("hhgym-cas-expression")
local T = require("hhgym-cas-text")
local St = require("hhgym-cas-steps")
local Pl = require("hhgym-base-place")
local trim, strip, splittop, bool = K.trim, K.stripbraces, T.splittop, K.bool
local warn = K.warner("hhgym-cartesian")
C.commands = {}
local scene

------------------------------------------------------------------------
-- Optionen
------------------------------------------------------------------------
local function options(s, known, what)
  local m = K.parse(s or "").map
  for k, v in pairs(m) do
    if known and not known[k] then warn(what .. ": unbekannte Option " .. k) end
    if type(v) == "string" then m[k] = strip(v) end
  end
  return m
end
C.options = options
-- Schluessel mit Texten: "a=.., b=.."; mehrere Angaben (Vorgabe und eigene) ergaenzen sich
function C.texts(opts, key)
  local r = {}
  for _, e in ipairs(K.parse(opts or "").order) do
    if e.k == key and type(e.v) == "string" then
      for k, v in pairs(K.parse(strip(e.v)).map) do r[trim(k)] = type(v) == "string" and strip(v) or "" end
    end
  end
  return r
end
local function set(s) local r = { solution = 1, ["task only"] = 1, step = 1, highlight = 1 } for w in s:gmatch("[^,]+") do r[trim(w)] = 1 end return r end
C.set = set
local function number(s, d, what)
  if s == nil or s == true then return d end
  local t = tonumber(s)
  if not t then
    local e = E.parse(s)
    t = e and #E.symbols(e) == 0 and E.value(e) or nil
  end
  if not t then O.fail((what or "Zahl") .. ": Zahl erwartet, nicht " .. tostring(s)) end
  return t
end
local function list(s) local r = {} for _, x in ipairs(splittop(s, ",")) do x = trim(x) if x ~= "" then r[#r + 1] = x end end return r end
C.number, C.list = number, list
-- Makros mit einer Zahl (\cartTime, Laufvariablen) durch ihren Wert ersetzen
function C.clock(s)
  if type(s) ~= "string" or not token then return s end
  return (s:gsub("([^\\]?)\\(%a+)%s*", function(before, n)
    local v = token.get_macro(n)
    v = v and v:match("^%s*(%-?%d*%.?%d*)%s*$")
    if not v or not v:find("%d") then return nil end
    return before .. (v:find("^%-") and before:find("[%*/%+%-%^]") and "(" .. v .. ")" or v)
  end))
end
-- Zahl der Schritte fuer die Bibliothek animation melden
function C.stepcount(n)
  if token and n > (tonumber(token.get_macro("cart@steps") or "") or 1) then token.set_macro("cart@steps", tostring(n), "global") end
end

------------------------------------------------------------------------
-- Szene
------------------------------------------------------------------------
local sceneknown = set "dim,scale,oblique,pos,dist,width,vectors,names,step,highlight"
-- liefert die Optionen fuer solidscene oder nil (Ebene)
function C.begin(opts, env)
  local m = K.parse(opts or "")
  local own, rest = {}, {}
  for _, e in ipairs(m.order) do
    if sceneknown[e.k] then own[e.k] = type(e.v) == "string" and strip(e.v) or e.v == nil and true or e.v
      if e.k == "scale" then rest[#rest + 1] = e.raw end
    else rest[#rest + 1] = e.raw end
  end
  scene = { o = own, env = env, items = {}, dim = tostring(own.dim or "3") == "2" and 2 or 3, scale = 1, count = 0, now = 0,
    limit = tonumber(own.step), highlight = own.highlight and own.highlight ~= "false" }
  C.scene = scene
  local ok, err = O.guarded(function() scene.scale = number(own.scale, 1, "scale") return true end)
  if not ok then warn(err) end
  if scene.dim == 2 then
    for _, e in ipairs(m.order) do if not sceneknown[e.k] then warn("cartscene, dim=2: unbekannte Option " .. e.k) end end
    return nil
  end
  local pre = "view={30}{20},margin=0.5,"
  if own.oblique then
    local l = own.oblique ~= true and own.oblique ~= "true" and list(own.oblique) or {}
    pre = ("margin=0.5,projection=oblique,oblique plane=yz,oblique factor=%s,oblique angle=%s,"):format(l[1] or "0.5", l[2] or "45")
  end
  return pre .. table.concat(rest, ",")
end
local function serial(v)
  if type(v) == "table" then
    local t, keys = {}, {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do t[#t + 1] = tostring(k) .. "=" .. serial(v[k]) end
    return "{" .. table.concat(t, ";") .. "}"
  elseif type(v) == "number" then return string.format("%.6g", v) end
  return tostring(v)
end
local function emit(it)
  local n = #scene.items + 1
  if it.type ~= "name" and scene.limit then  -- Bildfolge: spaetere Schritte zaehlen nur fuer den Ausschnitt
    if scene.now > scene.limit then it.ghost = true
    elseif scene.highlight and scene.now == scene.limit and it.color then it.color = "cartnew" end
  end
  scene.items[n] = it
  if scene.dim == 3 then tsolids.scene:add("cartitem", "", serial(it), tostring(n)) end
end
C.emit = emit
-- Koordinaten zum Zeichnen; die Ebene bekommt zwei, der Raum drei
local function coordinates(v)
  local p = O.floats(v)
  if scene.dim == 2 and #p ~= 2 then O.fail("im Koordinatensystem der Ebene (dim=2) sind zwei Koordinaten noetig") end
  if scene.dim == 3 and #p ~= 3 then O.fail("im Raum sind drei Koordinaten noetig; fuer die Ebene dim=2 an cartscene") end
  return p
end
C.coordinates = coordinates
local function names()
  if not scene then return end
  if scene.dim ~= 3 then return end
  local L = {}
  for n in pairs(B.names) do if O.kind(n) == "point" then L[#L + 1] = n end end
  table.sort(L)
  for _, n in ipairs(L) do
    if not n:find("^O$") then
      local p = O.guarded(function() return O.floats(O.vector(n)) end)
      if p and #p == 3 and serial(p) ~= (scene.named or {})[n] then
        scene.named = scene.named or {}
        scene.named[n] = serial(p)
        emit { type = "name", name = n, p = p }
      end
    end
  end
end
function C.opened()
  if scene.dim == 3 then
    tsolids.scene.cart = scene
    emit { type = "name", name = "O", p = { 0, 0, 0 } }
    names()
  end
end

-- Bezeichnung eines Vektors (p, u, v, n) am Objekt name: names={u=\vec{r}, u_g=\vec{a}} am Befehl oder an der Szene
function C.vectorname(op, k, name, tex, index)
  for _, s in ipairs { op.names or "", scene.o.names or "" } do
    local N = type(s) == "string" and C.texts("names={" .. s .. "}", "names") or {}
    if N[k .. "_" .. name] then return "$" .. N[k .. "_" .. name] .. "$" end
    if N[k] then return "$" .. N[k] .. (index and "_{" .. tex .. "}" or "") .. "$" end
  end
  return "$\\vec{" .. k .. "}" .. (index and "_{" .. tex .. "}" or "") .. "$"
end
-- Vektoren mitzeichnen: eigene Option vectors, sonst die der Szene; zweites Ergebnis: Schalter der Szene
-- Der Wert ist true, false oder eine Auswahl aus position, direction, normal; kind fragt nach einer Art.
-- Drittes Ergebnis: die Auswahl nennt die Art ausdruecklich.
local vectorkinds = { position = true, direction = true, normal = true }
function C.wants(op, kind)
  local own = op.vectors ~= nil
  local v = own and op.vectors or not own and scene.o.vectors
  if type(v) == "string" and v ~= "true" and v ~= "false" and v ~= "" then
    local found = false
    for x in v:gmatch("[^,{}%s]+") do
      if not vectorkinds[x] then O.fail("vectors: erwartet wird true, position, direction oder normal, nicht " .. x) end
      found = found or x == kind
    end
    return kind == nil or found, not own, found
  end
  return bool(v, own), not own, false
end
local function add(p, q, k) local r = {} for i = 1, #p do r[i] = p[i] + (k or 1) * q[i] end return r end
local function sub(p, q) return add(p, q, -1) end
local function norm(p) local s = 0 for _, x in ipairs(p) do s = s + x * x end return math.sqrt(s) end
C.vadd, C.vsub, C.vnorm = add, sub, norm
local function zero() return scene.dim == 2 and { 0, 0 } or { 0, 0, 0 } end

-- Farbe: eigene, sonst Vorgabe; im Schwarzweissdruck schwarz
local function color(op, default) return op.color and op.color ~= true and op.color or scene.env.bw and "black" or default end
C.color = color
-- Lage der Beschriftung aus pos/dist des Befehls und der Szene
local function placing(op)
  return Pl.both(op.pos, op.dist, scene.o.pos, scene.o.dist, warn)
end
local function unused(P) if P then for _, k in ipairs(P:unused()) do warn("pos/dist: keine Beschriftung " .. k) end end end
local function label(P, pts, text, name, side, gap, col, t)
  if not text or text == "" then return end
  local a = P and P:label(text, name) or nil
  if side == "center" then a, side = a or { center = true }, "above right" end
  emit { type = "label", pts = pts, text = text, side = side, gap = gap, color = col, t = t, a = a }
end
C.placing, C.unused, C.label = placing, unused, label
-- Text: label=.. wie angegeben, label=none ohne, sonst die Vorgabe
local function caption(op, default)
  if op.label == nil or op.label == true or op.label == "true" then return default end
  if op.label == "none" or op.label == "false" then return nil end
  return op.label
end
C.caption = caption
-- "a=(1,2,3)" legt fest und liefert den Namen
local function resolve(s)
  if K.findeq(s) then
    local N = O.define(s)
    names()
    return N[1]
  end
  return s
end
local function eachname(s, f) for _, x in ipairs(list(s)) do f(resolve(x)) end end
C.resolve = resolve

------------------------------------------------------------------------
-- Zeichenbefehle: C.commands.<Art>(op, Argumente ..)
------------------------------------------------------------------------
local known = {
  axes = set "from,to,step,labels,numbers,ticks,grid,color,width,pos,dist,negative",
  point = set "label,coordinates,lines,color,line color,pos,dist,dot,vectors",
  arrow = set "from,label,color,width,components,pos,dist,dashed,label all",
  sum = set "from,rule,color,sum color,label,sum label,width,pos,dist",
  multiples = set "factors,from,step,label,color,width,pos,dist",
  segment = set "label,color,width,dashed,pos,dist,cycle",
}
C.known = known
function C.add(kind, opts, ...)
  if not scene then warn("\\cart.. zum Zeichnen gehoert in die Umgebung cartscene") return end
  local arg = { ... }
  local ok, err = O.guarded(function()
    local op = options(opts, known[kind], kind)
    if op.solution ~= nil and bool(op.solution, true) and not scene.env.solutions then return true end
    if bool(op["task only"], false) and scene.env.solutions then return true end
    if op.step then scene.now = number(op.step, 1, "step") scene.count = math.max(scene.count, scene.now)
    elseif kind == "axes" then scene.now = 0
    else scene.count = scene.count + 1 scene.now = scene.count end
    C.commands[kind](op, table.unpack(arg))
    return true
  end)
  if not ok then warn(err) end
end

function C.commands.axes(op)
  local function three(s, what)
    if s == nil or s == true then return {} end
    local L = list(s)
    local r = {}
    for i = 1, scene.dim do r[i] = number(L[i] or L[1], nil, what) end
    return r
  end
  local it = { type = "axes", from = three(op.from, "from"), to = three(op.to, "to"), step = number(op.step, 1, "step"),
    negative = bool(op.negative, scene.dim == 2), numbers = op.numbers or "all", ticks = bool(op.ticks, true),
    color = color(op, "black"), width = number(op.width, 0.5, "width"), a = {} }
  if it.step <= 0 then O.fail("step: positive Zahl erwartet") end
  if not ({ all = 1, one = 1, none = 1 })[it.numbers] then warn("numbers: erwartet wird all, one oder none") it.numbers = "all" end
  local g = op.grid
  if g == true or g == "true" then g = "x1x2" end
  if g and g ~= "none" and g ~= "false" then
    local G = {}
    for _, x in ipairs(list(g)) do
      local a, b = x:match("^x([123])x([123])$")
      if not a or a == b then warn("grid: erwartet wird x1x2, x2x3 oder x1x3") else G[#G + 1] = { tonumber(a), tonumber(b) } end
    end
    it.grid = G
  end
  local L = op.labels and op.labels ~= true and list(op.labels) or { "$x_1$", "$x_2$", "$x_3$" }
  if op.labels == "xyz" then L = { "$x$", "$y$", "$z$" } elseif op.labels == "none" then L = {} end
  it.labels = L
  local P = placing(op)
  for i, s in ipairs(L) do it.a[i] = P and P:label(s, "x" .. i) or false end
  unused(P)
  scene.axes = it
end

local help = 0.5
local function dashed(p, q, col) if norm(sub(p, q)) > 1e-9 then emit { type = "path", pts = { p, q }, color = col, width = help, dash = true } end end
-- Weg von p nach q entlang der Achsen, Zwischenpunkte
local function route(p, q)
  local r, last = { p }, p
  for i = 1, #p do
    local n = { table.unpack(last) }
    n[i] = q[i]
    if math.abs(q[i] - last[i]) > 1e-9 then r[#r + 1] = n end
    last = n
  end
  return r
end
function C.commands.point(op, s)
  local P = placing(op)
  eachname(s, function(n)
    local v = O.vector(n)
    local p = coordinates(v)
    local col = color(op, "cartpoint")
    if op.lines and op.lines ~= "none" then
      local lc = op["line color"] or "black!55"
      if op.lines == "box" and scene.dim == 3 then
        for i = 1, 3 do
          local j, k = i % 3 + 1, (i + 1) % 3 + 1
          for _, z in ipairs { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
            local a, b = { 0, 0, 0 }, { 0, 0, 0 }
            a[j], a[k] = z[1] * p[j], z[2] * p[k]
            b[j], b[k], b[i] = a[j], a[k], p[i]
            if z[1] + z[2] > 0 then dashed(a, b, lc) end      -- die Kanten auf den Achsen fehlen
          end
        end
      elseif scene.dim == 2 then
        dashed({ p[1], 0 }, p, lc) dashed({ 0, p[2] }, p, lc)
      else
        local R = route({ 0, 0, 0 }, p)
        for i = 2, #R do dashed(R[i - 1], R[i], lc) end
      end
    end
    if C.wants(op, "position") and norm(p) > 1e-9 then   -- Ortsvektor
      C.arrow(zero(), p, scene.env.bw and "black" or "cartarrow", 0.8)
      if O.kind(n) and n:find("^%u") then label(P, { zero(), p }, "$\\vec{" .. n:sub(1, 1):lower() .. "}" .. (#n > 1 and "_{" .. n:sub(2) .. "}" or "") .. "$", n:lower(), nil, 0.08, scene.env.bw and "black" or "cartarrow", 0.5) end
    end
    if bool(op.dot, true) then emit { type = "dot", p = p, color = col } end
    local name = O.kind(n) and O.nametex(n) or nil
    local text = "$" .. (bool(op.coordinates, false) and O.pointtex(name and n, v, { lang = scene.env.lang }) or name or "") .. "$"
    if text == "$$" then text = nil end
    label(P, { p }, caption(op, text), n, "above right", 0.1, col)
  end)
  unused(P)
end

-- Anfang eines Pfeils zu s: from, bei AB der Punkt A, sonst der Ursprung
local function start(s)
  local v = O.terms(s)
  if #v == 1 and v[1].name and v[1].f == E.new(1) and not O.kind(v[1].name) then
    for i = 1, #s - 1 do
      local p, q = s:sub(1, i), s:sub(i + 1)
      if O.kind(p) == "point" and O.kind(q) == "point" then return p == "O" and zero() or coordinates(O.vector(p)) end
    end
  end
  return zero()
end
local function origins(op, s)
  if not op.from or op.from == true then return { start(s) } end
  local r = {}
  for _, x in ipairs(list(op.from)) do r[#r + 1] = x == "O" and zero() or coordinates(O.vector(x)) end
  return r
end
local function texof(s) return "$" .. O.sumtex(O.terms(s), { lang = scene.env.lang }) .. "$" end
local function arrow(p, q, col, w, dash)
  if norm(sub(p, q)) < 1e-9 then warn("der Nullvektor hat keinen Pfeil") return end
  emit { type = "path", pts = { p, q }, color = col, width = w, arrow = true, dash = dash }
end
C.arrow = arrow
function C.commands.arrow(op, s)
  local P = placing(op)
  eachname(s, function(n)
    local v = O.vector(n)
    local d = coordinates(v)
    local col = color(op, "cartarrow")
    for i, p in ipairs(origins(op, n)) do
      local q = add(p, d)
      if bool(op.components, false) then
        local R = route(p, q)
        for j = 2, #R do
          dashed(R[j - 1], R[j], "black!55")
          local e = sub(R[j], R[j - 1])
          local x = 0
          for k = 1, #e do if math.abs(e[k]) > 1e-9 then x = k end end
          label(P, { R[j - 1], R[j] }, "$" .. O.numtex(v[x], { lang = scene.env.lang }) .. "$", "x" .. x, x == 1 and scene.dim == 3 and "above left" or x == scene.dim and "right" or "below", 0.06, "black!70", 0.5)
        end
      end
      arrow(p, q, col, number(op.width, 1, "width"), bool(op.dashed, false))
      if i == 1 or bool(op["label all"], false) then label(P, { p, q }, caption(op, texof(n)), n, nil, 0.08, col, 0.5) end
    end
  end)
  unused(P)
end

function C.commands.sum(op, s)
  local P = placing(op)
  local L = list(s)
  if #L < 2 then O.fail("mindestens zwei Vektoren erwartet, durch Komma getrennt") end
  local rule = op.rule or "chain"
  if rule ~= "chain" and rule ~= "parallelogram" then warn("rule: erwartet wird chain oder parallelogram") rule = "chain" end
  if rule == "parallelogram" and #L ~= 2 then O.fail("das Parallelogramm braucht genau zwei Vektoren") end
  local w = number(op.width, 1, "width")
  local p0 = op.from and origins(op, L[1])[1] or zero()
  local col = color(op, "cartarrow")
  local V, all = {}, {}
  for i, x in ipairs(L) do V[i] = coordinates(O.vector(x)) for _, t in ipairs(O.terms(x)) do all[#all + 1] = t end end
  local p = p0
  for i, d in ipairs(V) do
    local a = rule == "chain" and p or p0
    arrow(a, add(a, d), col, w)
    if op.label ~= "none" then label(P, { a, add(a, d) }, texof(L[i]), L[i], nil, 0.08, col, 0.5) end
    p = add(p, d)
  end
  if rule == "parallelogram" then
    dashed(add(p0, V[1]), p, "black!55") dashed(add(p0, V[2]), p, "black!55")
  end
  local sc = op["sum color"] or scene.env.bw and "black" or "cartresult"
  if norm(sub(p, p0)) < 1e-9 then warn("die Summe ist der Nullvektor") else arrow(p0, p, sc, w * 1.3) end
  local text = op["sum label"]
  if text == "none" or op.label == "none" and not text then text = nil
  elseif not text or text == true then text = "$" .. O.sumtex(all, { lang = scene.env.lang }) .. "$" end
  if norm(sub(p, p0)) > 1e-9 then label(P, { p0, p }, text, "sum", nil, 0.08, sc, 0.5) end
  unused(P)
end

function C.commands.multiples(op, s)
  local P = placing(op)
  s = resolve(trim(s))
  local d = coordinates(O.vector(s))
  local l = norm(d)
  if l < 1e-9 then O.fail("der Nullvektor hat keinen Pfeil") end
  local shift
  if op.step and op.step ~= true then shift = coordinates(O.vector(op.step))
  elseif scene.dim == 2 then shift = { 0.6 * d[2] / l, -0.6 * d[1] / l }
  else                                       -- waagerecht quer zum Vektor
    local h = math.sqrt(d[1] ^ 2 + d[2] ^ 2)
    shift = h > 1e-9 and { -0.6 * d[2] / h, 0.6 * d[1] / h, 0 } or { 0, 0.6, 0 }
  end
  local p = op.from and origins(op, s)[1] or zero()
  local col = color(op, "cartarrow")
  for _, f in ipairs(list(op.factors and op.factors ~= true and op.factors or "1,2,-1")) do
    local k = number(f, 1, "factors")
    local q = add(p, d, k)
    local t = "(" .. f .. ")" .. s
    arrow(p, q, col, number(op.width, 1, "width"))
    if op.label ~= "none" then label(P, { p, q }, texof(t), f, nil, 0.08, col, 0.5) end
    p = add(p, shift)
  end
  unused(P)
end

-- Laenge der Strecke zwischen zwei Punkten, genau
function C.length(a, b)
  local s = 0
  local p, q = O.vector(a), O.vector(b)
  for i = 1, #p do local d = E.new(q[i]) - p[i] s = s + d * d end
  return "$" .. O.numtex(E.apply("sqrt", E.new(s)), { lang = scene.env.lang }) .. "$"
end
function C.commands.segment(op, s)
  local P = placing(op)
  local pts, N = {}, {}
  for _, x in ipairs(list(s)) do
    if x == "cycle" then op.cycle = true
    else
      x = resolve(x)
      pts[#pts + 1] = x == "O" and zero() or coordinates(O.vector(x))
      N[#N + 1] = x
    end
  end
  if #pts < 2 then O.fail("mindestens zwei Punkte erwartet") end
  if bool(op.cycle, false) then pts[#pts + 1] = pts[1] end
  local col = color(op, "black")
  emit { type = "path", pts = pts, color = col, width = number(op.width, 0.8, "width"), dash = bool(op.dashed, false) }
  if op.label == "length" or op.label == "value" then   -- jede Strecke mit ihrer Laenge
    for i = 2, #pts do
      local a, b = N[i - 1], N[i] or N[1]
      label(P, { pts[i - 1], pts[i] }, C.length(a, b), a .. b, nil, 0.08, col, 0.5)
    end
  elseif op.label then label(P, { pts[1], pts[2] }, caption(op, "$\\overline{" .. N[1] .. N[2] .. "}$"), nil, nil, 0.08, col, 0.5) end
  unused(P)
end

------------------------------------------------------------------------
-- Achsen, fuer beide Ausgaben: liefert Teile zu den Grenzen lo, hi der Punkte
------------------------------------------------------------------------
local function axisparts(it, lo, hi, dim, scale, lang)
  local R = {}
  local from, to = {}, {}
  local st = it.step
  for i = 1, dim do
    local a, b = math.min(lo[i], 0), math.max(hi[i], 0)
    from[i] = it.from[i] or math.floor(a / st + 1e-9) * st
    if it.negative and not it.from[i] then from[i] = math.min(from[i], -st) end
    to[i] = it.to[i] or math.max(math.ceil(b / st - 1e-9) * st, st)
  end
  local function unitp(i, t) local p = {} for j = 1, dim do p[j] = j == i and t or 0 end return p end
  local function push(x) R[#R + 1] = x end
  for _, g in ipairs(it.grid or {}) do
    local a, b = g[1], g[2]
    if a <= dim and b <= dim then
      for _, z in ipairs { { a, b }, { b, a } } do
        local i, j = z[1], z[2]
        for k = math.ceil(from[i] / st - 1e-9), math.floor(to[i] / st + 1e-9) do
          local p, q = unitp(i, k * st), unitp(i, k * st)
          p[j], q[j] = from[j], to[j]
          push { type = "path", pts = { p, q }, color = "cartgrid", width = 0.3, plain = true, grid = true }
        end
      end
    end
  end
  local side = dim == 2 and { "below", "left" } or { "above left", "below", "left" }
  local ending = dim == 2 and { "below", "left" } or { "above left", "above", "left" }
  local across = dim == 2 and { 2, 1 } or { 2, 1, 2 }
  for i = 1, dim do
    local a, b = from[i] < 0 and from[i] - 0.35 / scale or 0, to[i] + 0.6 / scale
    push { type = "path", pts = { unitp(i, a), unitp(i, b) }, color = it.color, width = it.width, arrow = true, axis = true }
    if it.labels[i] and it.labels[i] ~= "" then
      push { type = "label", pts = { unitp(i, a), unitp(i, b) }, t = 1, text = it.labels[i], side = ending[i], gap = 0.1, color = it.color, a = it.a[i] or nil }
    end
    for k = math.ceil(from[i] / st - 1e-9), math.floor(to[i] / st + 1e-9) do
      if k ~= 0 and it.ticks then
        local p = unitp(i, k * st)
        local d = unitp(across[i], 0.07 / scale)
        push { type = "path", pts = { sub(p, d), add(p, d) }, color = it.color, width = it.width, plain = true, axis = true }
        if it.numbers == "all" or it.numbers == "one" and k == 1 then
          push { type = "label", pts = { p, unitp(i, k * st + 0.01) }, t = 0, text = "$" .. T.fmt(k * st, 4):gsub("%.", lang == "de" and "{,}" or ".") .. "$",
            side = side[i], gap = 0.1, color = it.color, tick = true }
        end
      end
    end
  end
  return R, from, to
end
local function bounds(dim) local lo, hi = {}, {} for i = 1, dim do lo[i], hi[i] = math.huge, -math.huge end return lo, hi end
local function widen(lo, hi, p) for i = 1, #lo do lo[i], hi[i] = math.min(lo[i], p[i]), math.max(hi[i], p[i]) end end
local function closed(lo, hi) for i = 1, #lo do if lo[i] == math.huge then lo[i], hi[i] = 0, 0 end end end

-- Bereich aller bisherigen Teile und des Ursprungs, in den Einheiten der Achsen; mit from und to an \cartAxes diese
function C.extent()
  local lo, hi = bounds(scene.dim)
  widen(lo, hi, zero())
  for _, it in ipairs(scene.items) do
    if it.type == "path" or it.type == "face" then for _, p in ipairs(it.pts) do widen(lo, hi, p) end
    elseif it.type == "dot" then widen(lo, hi, it.p) end
  end
  for _, p in ipairs(scene.hints or {}) do widen(lo, hi, p) end
  local a = scene.axes or { from = {}, to = {} }
  for i = 1, scene.dim do
    lo[i] = a.from[i] or math.floor(lo[i] + 1e-9)
    hi[i] = a.to[i] or math.max(math.ceil(hi[i] - 1e-9), 1)
  end
  return lo, hi
end
-- f(lo, hi) erst ausfuehren, wenn der Bereich feststeht
function C.hint(p) scene.hints = scene.hints or {} scene.hints[#scene.hints + 1] = p end
function C.later(f)
  local now = scene.now
  scene.late = scene.late or {}
  scene.late[#scene.late + 1] = function(lo, hi) scene.now = now f(lo, hi) end
end
-- ist der laufende Zeichenbefehl in diesem Bild der Folge zu sehen?
function C.visible() return not scene.limit or scene.now <= scene.limit end
function C.scenelang() return scene.env.lang end
function C.scenedim() return scene and scene.dim end

-- Knoten zu einer Beschriftung; pts und Ergebnis in cm auf dem Blatt
local compass = { [0] = "right", "above right", "above", "above left", "left", "below left", "below", "below right" }
local function nodeof(it, pts)
  local a = it.a
  if it.side == "away" then                  -- pts = { Ecke, Mitte }: von der Mitte weg
    local dx, dy = pts[1][1] - pts[2][1], pts[1][2] - pts[2][2]
    local k = dx * dx + dy * dy < 1e-6 and 1 or math.floor(math.deg(math.atan(dy, dx)) / 45 + 0.5) % 8
    return Pl.node(a, pts[1], compass[k], it.gap)
  end
  if #pts == 1 then
    local q, anchor = Pl.node(a, pts[1], it.side, it.gap)
    return q, anchor
  end
  return Pl.curve(a, pts, it.t or 0.5, it.side, it.gap)
end
-- Marke auf der Strecke a b (cm auf dem Blatt): |, ||, |||, x, o; liefert Pfade relativ zur Mitte
local function markpaths(it, a, b)
  local dx, dy = b[1] - a[1], b[2] - a[2]
  local l = math.sqrt(dx * dx + dy * dy)
  if l < 1e-6 then return {} end
  dx, dy = dx / l, dy / l
  local mx, my, h = a[1] + (b[1] - a[1]) * it.t, a[2] + (b[2] - a[2]) * it.t, it.size / 2
  local r = {}
  local function seg(x1, y1, x2, y2)       -- laengs, quer
    r[#r + 1] = { { mx + x1 * dx - y1 * dy, my + x1 * dy + y1 * dx }, { mx + x2 * dx - y2 * dy, my + x2 * dy + y2 * dx } }
  end
  if it.mark == "x" then seg(-h * 0.7, -h * 0.7, h * 0.7, h * 0.7) seg(-h * 0.7, h * 0.7, h * 0.7, -h * 0.7)
  elseif it.mark == "o" then r.circle = { mx, my, h * 0.6 }
  else
    local n = #it.mark
    for i = 1, n do local x = (i - (n + 1) / 2) * 0.07 seg(x - 0.02, -h, x + 0.02, h) end
  end
  return r
end
local function marktex(it, a, b, at)
  local r, out = markpaths(it, a, b), {}
  local st = ("\\draw[draw=%s,line width=%gpt] "):format(it.color, it.width)
  for _, s in ipairs(r) do out[#out + 1] = st .. at(s[1]) .. "--" .. at(s[2]) .. ";" end
  if r.circle then out[#out + 1] = st .. at(r.circle) .. (" circle[radius=%.4fcm];"):format(r.circle[3]) end
  return table.concat(out)
end
local function nodetex(it, where, anchor)
  return ("\\node[%s,text=%s,anchor=%s] at %s {%s};"):format(it.tick and "cart number" or "cart label", it.color, anchor, where, it.text)
end

------------------------------------------------------------------------
-- Raum: Teile fuer hhgym-solids
------------------------------------------------------------------------
function C.install(S)
  S.codefiles[#S.codefiles + 1] = "hhgym-cartesian.lua"
  local point = S.CSG.point
  local flat = { cartitem = 1, point = 1, path = 1, curve = 1, circle = 1, label = 1, tikz = 1, angle = 1, axes = 1, cartmark = 1 }
  local function P3(p) return point(p[1], p[2], p[3]) end
  local function push(Bx, it, silent)
    if it.ghost then
      for _, p in ipairs(it.type == "dot" and { it.p } or it.type ~= "label" and it.pts or {}) do Bx.track(P3(p)) end
    elseif it.type == "name" then S.points[it.name] = P3(it.p)
    elseif it.type == "path" then
      local pts = {}
      for i, p in ipairs(it.pts) do pts[i] = P3(p) if not silent or not it.plain then Bx.track(pts[i]) end end
      Bx.push { kind = "path", pts = pts, op = { color = it.color, width = tostring(it.width), arrow = it.arrow or nil,
        style = it.dash and "dashed" or nil, hidden = (it.plain or Bx.cartopen) and "none" or nil } }
    elseif it.type == "face" then
      local pts = {}
      for i, p in ipairs(it.pts) do pts[i] = P3(p) Bx.track(pts[i]) end
      Bx.push { kind = "cartface", it = it, pts = pts, open = Bx.cartopen }
    elseif it.type == "dot" then
      local p = P3(it.p)
      Bx.track(p)
      Bx.push { kind = "point", name = "", p = p, op = { ["show label"] = "false", color = it.color } }
    elseif it.type == "mark" then Bx.push { kind = "cartmark", it = it }
    elseif it.type == "label" then Bx.push { kind = "cartlabel", it = it } end
  end
  S.objects.cartitem = function(sc, obj, _, Bx)
    local own = sc.cart
    if Bx.cartopen == nil then               -- ohne Koerper und Ebenen ist nichts verdeckt
      Bx.cartopen = true
      for _, q in ipairs(sc.objs) do if not flat[q.kind] then Bx.cartopen = false end end
      for _, q in ipairs(own.items) do if q.type == "face" and q.opacity > 0.95 then Bx.cartopen = false end end
    end
    local it = own.items[tonumber(obj.args[2])]
    if it.type ~= "axes" then return push(Bx, it) end
    local lo, hi = bounds(3)
    local function grow(p) widen(lo, hi, { p.x, p.y, p.z }) end
    for _, q in ipairs(Bx.items) do
      if q.kind == "solid" and not q.sol.consumed then for _, p in ipairs(q.sol.P.vertices) do grow(p) end
      elseif q.kind == "path" or q.kind == "cartface" then for _, p in ipairs(q.pts) do grow(p) end
      elseif q.kind == "point" then grow(q.p) end
    end
    for _, q in ipairs(own.items) do
      if q.ghost and q.type ~= "label" then for _, p in ipairs(q.pts or { q.p }) do widen(lo, hi, p) end end
    end
    closed(lo, hi)
    for _, x in ipairs((axisparts(it, lo, hi, 3, own.scale, own.env.lang))) do push(Bx, x) end
  end
  S.emitters.cartface = function(q, D)
    local col = S.rgb(q.it.color)
    D.face(q.pts, { color = col, contrast = 0, twoside = false, opacity = q.it.opacity })
    if q.it.border then
      D.line({ q.pts }, { color = q.it.border, width = 4, close = true, hidden = not q.open, hiddenstyle = D.hidden })
    end
  end
  S.emitters.cartmark = function(q, D)
    local it, pts = q.it, {}
    for i, p in ipairs(it.pts) do local x, y = D.p2(P3(p)) pts[i] = { x * D.scale, y * D.scale } end
    D.tikz2d[#D.tikz2d + 1] = marktex(it, pts[1], pts[2], function(w)
      return D.shifted(P3(it.pts[1]), (w[1] - pts[1][1]) / D.scale, (w[2] - pts[1][2]) / D.scale)
    end)
  end
  S.emitters.cartlabel = function(q, D)
    local it, pts = q.it, {}
    for i, p in ipairs(it.pts) do local x, y = D.p2(P3(p)) pts[i] = { x * D.scale, y * D.scale } end
    local w, anchor = nodeof(it, pts)
    D.tikz2d[#D.tikz2d + 1] = nodetex(it, D.shifted(P3(it.pts[1]), (w[1] - pts[1][1]) / D.scale, (w[2] - pts[1][2]) / D.scale), anchor)
  end
end

------------------------------------------------------------------------
-- Ebene
------------------------------------------------------------------------
local function plane()
  local s = scene.scale
  local function at(p) return ("(%.4f,%.4f)"):format(p[1] * s, p[2] * s) end
  local items = scene.items
  if scene.axes then
    local lo, hi = bounds(2)
    for _, it in ipairs(items) do
      if it.type == "path" then for _, p in ipairs(it.pts) do widen(lo, hi, p) end
      elseif it.type == "face" then for _, p in ipairs(it.pts) do widen(lo, hi, p) end
      elseif it.type == "dot" then widen(lo, hi, it.p) end
    end
    closed(lo, hi)
    local R = axisparts(scene.axes, lo, hi, 2, s, scene.env.lang)
    for _, it in ipairs(items) do R[#R + 1] = it end
    items = R
  end
  local out, late = {}, {}
  for _, it in ipairs(items) do
    if it.ghost then goto continue end
    if it.type == "face" then
      local t = {}
      for i, p in ipairs(it.pts) do t[i] = at(p) end
      out[#out + 1] = ("\\path[fill=%s,fill opacity=%g%s] %s--cycle;"):format(it.color, it.opacity, it.border and ",draw=" .. it.border or "", table.concat(t, "--"))
    elseif it.type == "path" then
      local t = {}
      for i, p in ipairs(it.pts) do t[i] = at(p) end
      out[#out + 1] = ("\\draw[%s,draw=%s,line width=%gpt%s%s] %s;"):format(it.grid and "cart grid" or it.axis and "cart axis" or "cart line",
        it.color, it.width, it.dash and ",dashed" or "", it.arrow and ",cart tip" or "", table.concat(t, "--"))
    elseif it.type == "dot" then late[#late + 1] = ("\\fill[%s] %s circle[radius=1.6pt];"):format(it.color, at(it.p))
    elseif it.type == "mark" then
      local pts = {}
      for i, p in ipairs(it.pts) do pts[i] = { p[1] * s, p[2] * s } end
      late[#late + 1] = marktex(it, pts[1], pts[2], function(w) return ("(%.4f,%.4f)"):format(w[1], w[2]) end)
    elseif it.type == "label" then
      local pts = {}
      for i, p in ipairs(it.pts) do pts[i] = { p[1] * s, p[2] * s } end
      local w, anchor = nodeof(it, pts)
      late[#late + 1] = nodetex(it, ("(%.4f,%.4f)"):format(w[1], w[2]), anchor)
    end
    ::continue::
  end
  return "\\begin{tikzpicture}[cart scene]" .. table.concat(out) .. table.concat(late) .. "\\end{tikzpicture}"
end
-- vor \end{solidscene} bzw. am Ende der Ebene
function C.finish()
  local s = scene
  if not s then return end
  local lo, hi
  if s.late then lo, hi = C.extent() end
  for _, f in ipairs(s.late or {}) do
    local ok, err = O.guarded(function() f(lo, hi) return true end)
    if not ok then warn(err) end
  end
  C.stepcount(s.count)
  s.now = 0
  if s.dim == 3 then
    if s.axes then emit(s.axes) end
    scene = nil
  else
    local r = plane()
    scene = nil
    tex.sprint(r)
  end
end

------------------------------------------------------------------------
-- Text: Festlegen, Anzeigen, Werte
------------------------------------------------------------------------
local bad = "\\textbf{??}"
function C.define(s)
  local ok, err = O.guarded(O.define, C.clock(s))
  if not ok then warn(err) end
  if scene then names() end
  return ""
end
function C.shown(n, tex) O.shown[n] = tex end
function C.clear(s) O.clear(s) return "" end
local showknown = set "name,form"
function C.show(q)
  local op = options(q.opts, showknown, "\\cartShow")
  local r, err = O.guarded(function()
    local o = { lang = q.lang }
    local L = {}
    for _, s in ipairs(list(C.clock(q.expr))) do
      s = resolve(s)
      local v = O.vector(s, o)
      local form = op.form or O.kind(s) == "point" and "point" or "column"
      local named = bool(op.name, true) and s:sub(1, 1) ~= "("
      if form == "point" then L[#L + 1] = O.pointtex(named and O.kind(s) and s or nil, v, o)
      elseif form == "column" then L[#L + 1] = (named and O.sumtex(O.terms(s, o), o) .. "=" or "") .. O.columntex(v, o)
      else O.fail("form: erwartet wird point oder column") end
    end
    return "\\ensuremath{" .. table.concat(L, ",\\; ") .. "}"
  end)
  if not r then warn(err) return bad end
  return r
end
function C.value(s, key)
  local r, err = O.guarded(function()
    local v = O.floats(O.vector(C.clock(s)))
    key = trim(key)
    if key == "length" then return norm(v) end
    local i = ({ x = 1, y = 2, z = 3, x1 = 1, x2 = 2, x3 = 3 })[key]
    if not i or not v[i] then O.fail("\\cartValue: erwartet wird x1, x2, x3 (oder x, y, z) oder length, nicht " .. key) end
    return v[i]
  end)
  if not r then warn(err) return "0" end
  return (string.format("%.10f", r):gsub("0+$", ""):gsub("%.$", ""):gsub("^%-0$", "0"))
end

------------------------------------------------------------------------
-- Rechenwege
------------------------------------------------------------------------
local stepknown = {
  combine = set "layout,gap,digits", connect = set "layout,gap,digits", length = set "layout,gap,digits", unit = set "layout,gap,digits",
  midpoint = set "layout,gap,digits,name,ratio", decompose = set "layout,gap,digits,names,store",
}
local function pair(s)
  local L = list(s)
  if #L ~= 2 then O.fail("zwei Punkte erwartet, zum Beispiel {A,B}") end
  return L[1], L[2]
end
C.stepknown = stepknown
local ways = {
  combine = function(q, o) return O.combine(q.expr, o) end,
  connect = function(q, o) local a, b = pair(q.expr) return O.connect(a, b, o) end,
  length = function(q, o) return O.length(q.expr, o) end,
  unit = function(q, o) return O.unit(q.expr, o) end,
  midpoint = function(q, o, m) local a, b = pair(q.expr) return O.divide(a, b, m.ratio, o) end,
  decompose = function(q, o, m)
    local r = O.decompose(q.expr, list(q.second), o)
    if m.store then B.names[trim(m.store)] = r.matrix end
    return r
  end,
}
C.ways, C.stepnames = ways, {}
function C.steps(q)
  local m = options(q.opts, stepknown[q.what],  "\\cart" .. (C.stepnames[q.what] or q.what:gsub("^%l", string.upper)))
  local o = { lang = q.lang, digits = tonumber(m.digits) or 2, names = m.names, name = m.name }
  o.variables = m.variables
  q.expr, q.second = C.clock(q.expr), C.clock(q.second)
  local r, err = O.guarded(ways[q.what], q, o, m)
  if not r then warn(err) return bad end
  local extra = (r.note or r.why) and 1 or 0
  C.stepcount(#r.rows + extra)
  if scene then names() end
  local layout = m.layout or "lines"
  if not ({ lines = 1, display = 1, result = 1 })[layout] then warn("layout: erwartet wird lines, display oder result") layout = "lines" end
  local gap = bool(m.gap, false)
  local function box(s) return gap and "\\cartgap{$" .. s .. "$}" or s end
  if layout == "result" then
    if not r.tex then return "\\text{" .. (r.note or r.message or St.word(o, "unendlich viele Lösungen", "infinitely many solutions")) .. "}" end
    return "\\ensuremath{" .. box(r.tex) .. "}"
  end
  if gap and r.tex then
    local e = r.rows[#r.rows]
    if r.whole then e.s = r.whole .. box(e.s:sub(#r.whole + 1)) goto done end
    local a, b = St.split(e.s)
    local rel, rest = b:match("^(\\approx )(.*)$")
    if not rel then rel, rest = b:sub(1, 1), b:sub(2) end
    e.s = a .. rel .. box(rest)
    ::done::
  end
  local limit = tonumber(m.step)
  if limit then                              -- Bildfolge: spaetere Zeilen halten nur den Platz frei
    for i, e in ipairs(r.rows) do
      if i > limit then e.hidden = true elseif i == limit and bool(m.highlight, false) then e.color = "cartnew" end
    end
    for _, k in ipairs { "why", "note" } do
      if r[k] and limit <= #r.rows then r[k] = "\\phantom{" .. r[k] .. "}"
      elseif r[k] and bool(m.highlight, false) and limit == #r.rows + 1 then r[k] = "\\textcolor{cartnew}{" .. r[k] .. "}" end
    end
  end
  if layout == "display" then return St.tex(r.rows) .. (r.note and "\\noindent " .. (r.why and r.why .. " " or "") .. r.note .. " " or "") end
  local s = St.tex(r.rows, true)
  if r.note then s = "\\begin{array}{@{}l@{}}" .. s .. "\\\\\\noalign{\\vskip1ex}" .. (r.why and "\\text{" .. r.why .. "}\\\\" or "") .. "\\text{" .. r.note .. "}\\end{array}" end
  return "\\ensuremath{" .. s .. "}"
end
C.warn, C.names = warn, names
function C.query(f, q)                     -- Formel oder ??
  local r, err = O.guarded(f, q)
  if not r then warn(err) return bad end
  return "\\ensuremath{" .. r .. "}"
end
return C
