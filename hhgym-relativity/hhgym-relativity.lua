-- hhgym-relativity.lua -- Rechenkern von hhgym-relativity (Minkowski-Diagramme)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Aufrufe aus TeX:
--   T.run{cmd=, defs={{cmd, opts, {args}}, ...}, scene=, opts=, args={...},
--         solutions=, lang=, hash=, outfile=}
--        schreibt eine TeX-Datei mit TikZ-Code (gelesen von hhgym-relativity.sty);
--        defs sind alle Befehle, die in der Szene schon vorkamen
--   T.value(defs, scene, name, key, lang)   Wert fuer \relValue
--   T.calc(what, opts)                      Wert fuer \relCalc
--
-- Aufbau
--   1. Hilfsfunktionen     2. Szene und Bezugssysteme   3. Ereignisse, Weltlinien
--   4. Zeichnen            5. Befehle                   6. Werte, fertige Abbildungen
-- Intern stehen alle Ereignisse als {x, c*t} im Grundsystem (dem ersten System).
-- Bibliotheken ergaenzen T.cmd.<name> und T.calcs.<name>.
local T = {}
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local Pl = require("hhgym-base-place")
local LR = require("hhgym-base-relativity")
local R = LR                                 -- newscene waehlt LR oder LR.galilei
local I = D.reader("hhgym-relativity")
local warn, num, trim = I.warn, I.num, K.trim
local sqrt, abs, floor, max, min, huge = math.sqrt, math.abs, math.floor, math.max, math.min, math.huge
T.K, T.D, T.R, T.I = K, D, R, I

------------------------------------------------------------------------
-- 1. Hilfsfunktionen
------------------------------------------------------------------------
local function str(v, default)
  if v == nil or v == true then return default end
  return trim(K.stripbraces(tostring(v)))
end
local common = D.set("frame;label;pos;dist;prefer;solution")
local function split(s, known)
  local all = setmetatable({}, { __index = function(_, k) return known[k] or common[k] end })
  return D.split(s, all)
end
local function join(...)
  local t = {}
  for i = 1, select("#", ...) do
    local s = select(i, ...)
    if s and s ~= "" then t[#t + 1] = s end
  end
  return table.concat(t, ",")
end
local function nice(x)                       -- naechste Stufe 1, 2, 5, 10, ... >= x
  local p = 10 ^ floor(math.log(x, 10) + 1e-9)
  for _, m in ipairs{ 1, 2, 5, 10 } do if m * p >= x * (1 - 1e-9) then return m * p end end
end
-- "E1" -> $E_{1}$, sonst der Name in Mathematikschrift
local function autolabel(name)
  local a, b = name:match("^(%a)(%d+)$")
  if a then return "$" .. a .. "_{" .. b .. "}$" end
  if name:match("^%a'*$") then return "$" .. name .. "$" end
  return name
end
T.str, T.split, T.join, T.nice, T.autolabel = str, split, join, nice, autolabel

------------------------------------------------------------------------
-- 2. Szene und Bezugssysteme
------------------------------------------------------------------------
local function framelabels(F, t)
  local base, primes = F.name:match("^(.-)('*)$")
  if #base <= 1 or primes ~= "" then return "$x" .. primes .. "$", "$" .. t .. primes .. "$" end
  return "$x_{\\mathrm{" .. base .. "}}$", "$" .. t .. "_{\\mathrm{" .. base .. "}}$"
end

local function speed(v, default)
  local x = num(v, default)
  if x and abs(x) >= 1 then
    warn("Bezugssysteme brauchen |v| < c, gegeben: " .. x); x = x > 0 and 0.99 or -0.99 end
  return x
end

local function newscene(sc, flags)
  local m = K.parse(sc).map
  local W = { m = m, flags = flags or {}, frames = {}, order = {}, pts = {}, lines = {}, rods = {}, signals = {} }
  W.lang = W.flags.lang or "de"
  W.c = num(m.c, 1)
  local law = str(m.transformation, "lorentz")
  if law ~= "lorentz" and law ~= "galilei" then warn("transformation: lorentz oder galilei, nicht '" .. law .. "'") end
  W.galilei = law == "galilei"
  R = W.galilei and LR.galilei or LR
  T.R = R
  local spec = str(m.frames)
  if not spec then spec = m.v and "S,S'={v=" .. str(m.v) .. "}" or "S" end
  for i, it in ipairs(K.parse(spec).order) do
    local f = K.parse(it.v or "").map
    local up = f["relative to"] and W.frames[str(f["relative to"])]
    if f["relative to"] and not up then warn("System '" .. str(f["relative to"]) .. "' unbekannt") end
    up = up or W.order[1] or { v = 0, x0 = 0, t0 = 0 }
    local o = I.point(f.origin) or { 0, 0 }
    local v = speed(f.v, 0)
    if i == 1 and v ~= 0 then warn("Das erste System ist das Grundsystem und ruht"); v = 0 end
    local F = R.compose(up, v, o[1], (o[2] or 0) * W.c)
    F.name, F.m, F.i = it.k, f, i
    F.style = "rel frame " .. ((i - 1) % 6 + 1)
    if f.color then F.style = join(F.style, "color=" .. str(f.color)) end
    local a, b = framelabels(F, str(m["time axis"], "t"))
    F.xl, F.tl = str(f["x label"], a), str(f["t label"], b)
    W.frames[F.name], W.order[i] = F, F
  end
  W.ref = W.order[1]
  W.rest = W.frames[str(m.rest, W.ref.name)]
  local mid = str(m.rest, ""):match("^loedel(.*)$")
  if not W.rest and mid then                 -- Loedel: das System in der Mitte zwischen zweien
    local n = {}
    for _, q in ipairs(K.splittop((mid:gsub("^%s*:", "")))) do if trim(q) ~= "" then n[#n + 1] = trim(q) end end
    local A, B = W.frames[n[1] or W.ref.name], n[2] and W.frames[n[2]] or not n[2] and W.order[2]
    if W.galilei then warn("Loedel-Diagramm gibt es nur mit der Lorentz-Transformation")
    elseif A and B then
      local r = (LR.rapidity(A.v) + LR.rapidity(B.v)) / 2
      W.rest = { v = (math.exp(2 * r) - 1) / (math.exp(2 * r) + 1), x0 = A.x0, t0 = A.t0, name = "", hidden = true }
      W.loedel = { A, B }
    else warn("Loedel-Diagramm braucht zwei Systeme") end
    W.rest = W.rest or W.ref
  end
  if not W.rest and K.eval(str(m.rest)) then -- Zahl: unsichtbares System mit dieser Geschwindigkeit
    W.rest = R.compose(W.ref, speed(m.rest, 0), 0, 0)
    W.rest.name, W.rest.hidden = "", true
  end
  if not W.rest then warn("System '" .. str(m.rest) .. "' unbekannt"); W.rest = W.ref end
  local x1, x2 = I.range(m.x or "-1:5")
  local t1, t2 = I.range(m.t or "-1:5")
  W.box = { x1 or -1, (t1 or -1) * W.c, x2 or 5, (t2 or 5) * W.c }
  W.unit = num(m.unit, 1)
  W.big = 1e4 * (abs(W.box[1]) + abs(W.box[2]) + abs(W.box[3]) + abs(W.box[4]) + 1)
  for _, F in ipairs(W.order) do             -- Weltlinie des Ursprungs, Ereignis O
    W.lines[F.name] = { base = { F.x0, F.t0 }, v = F.v, frame = F }
  end
  W.pts.O = { W.ref.x0, W.ref.t0 }
  return W
end

local function frame(W, m, default)
  local s = str(m.frame)
  if not s then return default or W.ref end
  if W.frames[s] then return W.frames[s] end
  warn("System '" .. s .. "' unbekannt")
  return W.ref
end
-- Ereignis im Bild (Koordinaten des rechtwinkligen Systems)
local function disp(W, e) return R.tosys(W.rest, e) end
T.frame, T.disp = frame, disp

------------------------------------------------------------------------
-- 3. Ereignisse und Weltlinien
------------------------------------------------------------------------
-- Weltlinie: entweder { base = Ereignis, v = } (gerade, beidseitig unbegrenzt, auch
-- mit t1, t2 begrenzt) oder { pts = Ereignisse }; Eigenzeit 0 bei base bzw. zero.
local function polyline(W, L)
  if L.pts then return L.pts end
  local function at(t) return { L.base[1] + L.v * (t - L.base[2]), t } end
  if abs(L.v) == huge then return { L.base, L.base } end
  L.pts = { at(L.t1 or L.base[2] - W.big), L.base, at(L.t2 or L.base[2] + W.big) }
  if L.t1 and L.t1 >= L.base[2] then L.pts = { L.pts[1], L.pts[3] } end
  if L.t2 and L.t2 <= L.base[2] then L.pts = { L.pts[1], L.pts[#L.pts] } end
  return L.pts
end
-- Ereignis auf der Weltlinie zur Eigenzeit tau (in Laengeneinheiten c*tau)
local function atproper(W, L, tau)
  if L.base then
    if abs(L.v) >= 1 then return nil end
    local g = R.gamma(L.v)
    return { L.base[1] + g * L.v * tau, L.base[2] + g * tau }
  end
  local p, acc = L.pts, 0
  local s = -(L.zero or 0)
  for i = 2, #p do
    local d2 = R.interval(p[i - 1], p[i])
    local d = d2 > 0 and sqrt(d2) or 0
    if s + d >= tau - 1e-9 and d > 0 then
      local q = max(0, (tau - s) / d)
      return { p[i-1][1] + q * (p[i][1] - p[i-1][1]), p[i-1][2] + q * (p[i][2] - p[i-1][2]) }
    end
    s = s + d
  end
  return nil
end
local function propertime(L, k)              -- Eigenzeit von pts[1] bis pts[k]
  local s = 0
  for i = 2, k or #L.pts do
    local d2 = R.interval(L.pts[i - 1], L.pts[i])
    s = s + (d2 > 0 and sqrt(d2) or 0)
  end
  return s
end

local function getline(W, s)
  s = str(s, "")
  if W.lines[s] then return W.lines[s], s end
  return nil, s
end

-- Ereignis: Name, (x,t) im System F, System:(x,t) oder Weltlinie@Eigenzeit
local function event(W, s, F, quiet)
  s = str(s, "")
  if W.pts[s] then return W.pts[s] end
  local f, q = s:match("^(.-):%s*(%b())$")
  if f then
    f = trim(f)
    if W.frames[f] then F = W.frames[f] else warn("System '" .. f .. "' unbekannt") end
    s = q
  end
  if s:match("^%b()$") then
    local p = I.point(s)
    return R.fromsys(F or W.ref, { p[1] or 0, (p[2] or 0) * W.c })
  end
  local l, tau = s:match("^(.-)@(.+)$")
  if l and W.lines[trim(l)] then
    local e = atproper(W, W.lines[trim(l)], num(tau, 0) * W.c)
    if e then return e end
    warn("Weltlinie '" .. trim(l) .. "' hat keine Eigenzeit " .. tau)
    return nil
  end
  if not quiet then warn("Ereignis '" .. s .. "' unbekannt") end
  return nil
end
T.event, T.getline, T.polyline, T.atproper = event, getline, polyline, atproper

-- Signal mit Geschwindigkeit w (im System F) von E bis zur Weltlinie L:
-- fruehestes Treffen in der Zukunft (past: spaetestes in der Vergangenheit)
local function hit(W, E, L, F, w, side, past)
  local e = R.tosys(F, E)
  local p = polyline(W, L)
  local best, bt
  local tiny = 1e-7 * (abs(W.box[3] - W.box[1]) + abs(W.box[4] - W.box[2]))
  for _, s in ipairs{ 1, -1 } do
    if side == 0 or side == s then
      local function f(q) return (q[1] - e[1]) - s * (past and -w or w) * (q[2] - e[2]) end
      local a = R.tosys(F, p[1])
      local fa = f(a)
      for i = 2, #p do
        local b = R.tosys(F, p[i])
        local fb = f(b)
        if fa * fb <= 0 and fa ~= fb then
          local u = fa / (fa - fb)
          local q = { a[1] + u * (b[1] - a[1]), a[2] + u * (b[2] - a[2]) }
          local dt = (q[2] - e[2]) * (past and -1 or 1)
          if dt > tiny and (not bt or dt < bt) then best, bt = q, dt end
        end
        a, fa = b, fb
      end
    end
  end
  return best and R.fromsys(F, best)
end
T.hit = hit

------------------------------------------------------------------------
-- 4. Zeichnen
------------------------------------------------------------------------
-- Strecke a-b auf das Rechteck B zuschneiden
local function clip(B, a, b)
  local u, v, dx, dy = 0, 1, b[1] - a[1], b[2] - a[2]
  local e = 1e-9 * (B[3] - B[1] + B[4] - B[2])
  for _, k in ipairs{ { -dx, a[1] - B[1] + e }, { dx, B[3] - a[1] + e }, { -dy, a[2] - B[2] + e }, { dy, B[4] - a[2] + e } } do
    if k[1] == 0 then if k[2] < 0 then return nil end
    else
      local r = k[2] / k[1]
      if k[1] < 0 then if r > v then return nil end u = max(u, r)
      else if r < u then return nil end v = min(v, r) end
    end
  end
  if v - u < 1e-12 then return nil end
  return { a[1] + u * dx, a[2] + u * dy }, { a[1] + v * dx, a[2] + v * dy }, u > 1e-9, v < 1 - 1e-9
end
-- Linienzug (Bildkoordinaten) in sichtbare Stuecke zerlegen
local function runs(B, p)
  local out, cur = {}, nil
  for i = 2, #p do
    local a, b, _, cut = clip(B, p[i - 1], p[i])
    if a then
      if cur and abs(cur[#cur][1] - a[1]) + abs(cur[#cur][2] - a[2]) < 1e-9 * (B[3] - B[1]) then cur[#cur + 1] = b
      else cur = { a, b }; out[#out + 1] = cur end
      if cut then cur = nil end
    end
  end
  return out
end
-- zeichnet Ereignisse als Linienzug; liefert das letzte sichtbare Stueck
local function trace(W, o, style, evs)
  local p = {}
  for i, e in ipairs(evs) do p[i] = disp(W, e) end
  local r = runs(W.box, p)
  for _, q in ipairs(r) do o:poly(style, q) end
  return r[#r]
end
-- Halbebene n.p <= d aus einem Vieleck schneiden
local function halfplane(poly, n1, n2, d)
  local out = {}
  for i, a in ipairs(poly) do
    local b = poly[i % #poly + 1]
    local fa, fb = n1 * a[1] + n2 * a[2] - d, n1 * b[1] + n2 * b[2] - d
    if fa <= 0 then out[#out + 1] = a end
    if fa * fb < 0 then
      local u = fa / (fa - fb)
      out[#out + 1] = { a[1] + u * (b[1] - a[1]), a[2] + u * (b[2] - a[2]) }
    end
  end
  return out
end
local function rect(B) return { { B[1], B[2] }, { B[3], B[2] }, { B[3], B[4] }, { B[1], B[4] } } end
local function centroid(p)
  local A, x, y = 0, 0, 0
  for i, a in ipairs(p) do
    local b = p[i % #p + 1]
    local c = a[1] * b[2] - b[1] * a[2]
    A, x, y = A + c, x + (a[1] + b[1]) * c, y + (a[2] + b[2]) * c
  end
  if A == 0 then return p[1] end
  return { x / (3 * A), y / (3 * A) }
end
local function inside(W, p, pad)
  local B, e = W.box, (pad or 1e-6) * (W.box[3] - W.box[1])
  return p[1] >= B[1] - e and p[1] <= B[3] + e and p[2] >= B[2] - e and p[2] <= B[4] + e
end
-- Richtung (Grad) der Beschriftung an den Achsen von F: Seite von x' bzw. t'
local function dir(a, b) return K.fmt(math.deg(math.atan(b[2] - a[2], b[1] - a[1])), 2) end
local function sides(W, F)
  local u = R.relative(F.v, W.rest.v)        -- Geschwindigkeit im Bild
  local a = math.deg(math.atan(u))
  return K.fmt(W.galilei and (F == W.rest and -90 or 90) or a - 90, 2), K.fmt(u > 0 and -a or 180 - a, 2), u
end
local function textat(o, style, p, angle, text)
  o:node(join(style, "anchor=" .. K.fmt((tonumber(angle) + 180) % 360, 2)), p, text)
end
-- pos und dist: o:node setzt Texte, die der Befehl (m) oder die Szene nennt, an die verlangte Stelle; sie
-- weichen dann nicht mehr aus. Sie heissen wie ihr Text oder wie key. Eine Zahl ist die Stelle auf curve,
-- ohne curve ein Winkel
local function movable(o, W, m)
  if W.places == nil then W.places = Pl.read(W.m.pos, W.m.dist, warn) or false end
  local scene, own, node = W.places, Pl.read(m.pos, m.dist, warn), o.node
  if not (scene or own) then return end
  function o:node(style, p, text, fixed, key, curve)
    local a = text and text ~= "" and Pl.pick(scene, own, key, Pl.visible(text))
    if a then
      fixed = true
      if curve and a.at then
        p = Pl.along(curve, a.at)
        a = setmetatable({ at = false }, { __index = a })
      end
      style = Pl.restyle(a, style)
    end
    return node(self, style, p, text, fixed)
  end
  return own
end
-- Beschriftung am Ende eines Linienzugs
local function endlabel(o, m, q, text, style)
  if not text or text == "" or not q then return end
  local a, b = q[#q - 1], q[#q]
  local pos = str(m.prefer) or "anchor=" .. K.fmt((tonumber(dir(a, b)) + 180) % 360, 2)
  o:node(join(style, pos), b, text, nil, nil, q)
end
local function number(x) return "$\\relnum{" .. K.fmt(x, 6) .. "}$" end
-- Beschriftung eines Ereignisses: label={} laesst sie weg
local function eventlabel(m, name)
  if m.label == nil or m.label == true then return name ~= "" and autolabel(name) or "" end
  local s = str(m.label, "")
  return s == "false" and "" or s
end
local function drawevent(W, o, m, name, e, rest, style)
  local p = disp(W, e)
  if name ~= "" then o:coordinate(name, p) end
  if not inside(W, p) then return end
  if K.bool(m.dot, true) then o:node(join("rel event", style, rest), p, "") end
  local l = eventlabel(m, name)
  if l ~= "" then o:node(join("rel label", style, rest, str(m.prefer, "right")), p, l, nil, name) end
end
T.clip, T.runs, T.trace, T.halfplane, T.rect, T.centroid = clip, runs, trace, halfplane, rect, centroid
T.inside, T.sides, T.textat, T.endlabel, T.number, T.drawevent = inside, sides, textat, endlabel, number, drawevent

------------------------------------------------------------------------
-- 5. Befehle: { opts, build(W, m, args) -> Eintrag, draw(W, e, m, rest, o) }
------------------------------------------------------------------------
local cmd = {}
T.cmd = cmd
local set = D.set

-- Gitter und Achsen (ruft die Umgebung selbst auf)
local function steps(W)
  local base = nice(0.6 / W.unit)
  local s = { x = base, t = nice(0.6 / W.unit / W.c) }
  local g = str(W.m["ticks"])
  if g == "none" or g == "false" then return nil end
  if g and g ~= "auto" and g ~= "true" then
    local q = K.splittop(g, ":")
    s.x = num(q[1], base); s.t = num(q[2], q[1] and s.x) end
  return s
end
local function gridlines(W, o, F, sx, st)
  local B, lo, hi = W.box, { huge, huge }, { -huge, -huge }
  for _, p in ipairs(rect(B)) do
    local q = R.tosys(F, R.fromsys(W.rest, p))
    for i = 1, 2 do lo[i], hi[i] = min(lo[i], q[i]), max(hi[i], q[i]) end
  end
  local st2 = join("rel grid", F.style, "rel grid line")
  for i, s in ipairs{ sx, st * W.c } do
    if (hi[i] - lo[i]) / s > 400 then warn("Gitter zu fein"); return end
    for k = math.ceil(lo[i] / s - 1e-9), floor(hi[i] / s + 1e-9) do
      local a, b = { k * s, lo[2] - 1 }, { k * s, hi[2] + 1 }
      if i == 2 then a, b = { lo[1] - 1, k * s }, { hi[1] + 1, k * s } end
      trace(W, o, st2, { R.fromsys(F, a), R.fromsys(F, b) })
    end
  end
end
local function framelist(W, v, default)
  local s = str(v)
  if v == nil then s = default end
  if v == true or s == "true" or s == "rest" then return { W.rest } end
  if not s or s == "false" or s == "none" then return {} end
  if s == "all" then return W.order end
  local out = {}
  for _, n in ipairs(K.splittop(s)) do
    if W.frames[trim(n)] then out[#out + 1] = W.frames[trim(n)] else warn("System '" .. trim(n) .. "' unbekannt") end
  end
  return out
end
T.framelist = framelist

cmd.axes = { opts = {}, build = function() return {} end }
function cmd.axes.draw(W, e, m, rest, o)
  local s, sc = steps(W), W.m
  local gs = str(sc["grid step"])
  local gx = gs and num(gs, 1) or (s and s.x or nice(0.6 / W.unit))
  local gt = gs and num(gs, 1) or (s and s.t or nice(0.6 / W.unit / W.c))
  for _, F in ipairs(framelist(W, sc.grid, "none")) do gridlines(W, o, F, gx, gt) end
  local tick = 0.07 / W.unit                 -- halbe Strichlaenge 0,7 mm
  local labelled = {}
  for _, F in ipairs(framelist(W, sc["tick labels"], "all")) do labelled[F] = true end
  local list, later = framelist(W, sc.axes, "all"), {}
  if not W.flags.solutions then              -- Achsen, die erst die Loesung zeigt
    for _, F in ipairs(framelist(W, sc["solution axes"], "none")) do later[F] = true end
    for i = #list, 1, -1 do if later[list[i]] then table.remove(list, i) end end
  end
  table.sort(list, function(a, b) if (a == W.rest) ~= (b == W.rest) then return a ~= W.rest end return a.i < b.i end)
  for _, F in ipairs(list) do
    local isrest = F == W.rest
    local ax, at, u = sides(W, F)
    if isrest then at = "180" end
    local units = (isrest or W.loedel and F == W.loedel[1]) and { str(sc["x unit"]), str(sc["t unit"]) } or {}
    for i = 1, 2 do
      local spec = str(F.m[i == 1 and "x axis" or "t axis"])
      local r1, r2 = I.range(spec)
      local k = i == 2 and W.c or 1
      local function P(z) return R.fromsys(F, i == 1 and { z, 0 } or { 0, z }) end
      local q = spec ~= "none" and trace(W, o, join("rel axis", F.style, "rel axis tip"),
        { P(r1 and r1 * k or -W.big), P(r2 and r2 * k or W.big) })
      if q then
        local text = i == 1 and F.xl or F.tl
        if units[i] then text = text .. " in " .. units[i] end
        local a, b = q[1], q[#q]
        if i == 2 and F.m.title then text = text .. "\\\\" .. str(F.m.title) end
        textat(o, join("rel axis label", F.style), b, W.galilei and i == 1 and not isrest and 90 or dir(a, b), text)
        if s then
          local st = (i == 1 and s.x or s.t)
          local own = str(F.m.ticks)
          if own == "none" or own == "false" then st = nil elseif own then st = num(own, st) end
          if st then
            local za, zb = R.tosys(F, R.fromsys(W.rest, a))[i], R.tosys(F, R.fromsys(W.rest, b))[i]
            local len = sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) / abs(zb - za)
            local n1, n2 = math.ceil(za / (st * k) - 1e-6), floor((zb - 0.3 / W.unit / len) / (st * k) + 1e-6)
            local show = labelled[F] and K.bool(F.m["tick labels"], true)
            for n = n1, min(n2, n1 + 400) do
              if n ~= 0 then
                local p = disp(W, P(n * st * k))
                -- Strich in Richtung der anderen Achse
                local w = i == 1 and { u, 1 } or { 1, R.tilt(u) }
                local l = tick / sqrt(w[1] * w[1] + w[2] * w[2])
                o:line(join("rel tick", F.style), { p[1] - l * w[1], p[2] - l * w[2] }, { p[1] + l * w[1], p[2] + l * w[2] })
                if show then textat(o, join("rel tick label", F.style), p, i == 1 and ax or at, number(n * st)) end
              end
            end
          end
        end
      end
    end
  end
end

-- \relEvent{Name}{Ereignis}
cmd.event = { opts = set("dot") }
function cmd.event.build(W, m, a)
  local n = str(a[1], "")
  local e = event(W, a[2], frame(W, m))
  if e and n ~= "" then W.pts[n] = e end
  return { n = n, e = e }
end
function cmd.event.draw(W, e, m, rest, o)
  if e.e then drawevent(W, o, m, e.n, e.e, rest, m.frame and frame(W, m).style or nil) end
end

-- \relMeeting{Name}{Weltlinie}{Weltlinie}
cmd.meeting = { opts = set("dot;number") }
local function meet(W, L, M, nth)
  local p, q, found = polyline(W, L), polyline(W, M), {}
  for i = 2, #p do
    for j = 2, #q do
      local a, b, c, d = p[i-1], p[i], q[j-1], q[j]
      local r1, r2, s1, s2 = b[1]-a[1], b[2]-a[2], d[1]-c[1], d[2]-c[2]
      local det = r1 * s2 - r2 * s1
      if abs(det) > 1e-14 * (abs(r1) + abs(r2)) * (abs(s1) + abs(s2)) then
        local u = ((c[1]-a[1]) * s2 - (c[2]-a[2]) * s1) / det
        local w = ((c[1]-a[1]) * r2 - (c[2]-a[2]) * r1) / det
        if u >= -1e-9 and u <= 1 + 1e-9 and w >= -1e-9 and w <= 1 + 1e-9 then
          found[#found + 1] = { a[1] + u * r1, a[2] + u * r2 } end
      end
    end
  end
  table.sort(found, function(a, b) return a[2] < b[2] end)
  local out = {}
  for _, z in ipairs(found) do
    local l = out[#out]
    if not l or abs(l[1] - z[1]) + abs(l[2] - z[2]) > 1e-6 * (W.box[3] - W.box[1]) then out[#out + 1] = z end end
  return out[nth or 1]
end
T.meet = meet
function cmd.meeting.build(W, m, a)
  local n = str(a[1], "")
  local L, l = getline(W, a[2])
  local M, k = getline(W, a[3])
  if not L or not M then warn("Weltlinie '" .. (L and k or l) .. "' unbekannt"); return {} end
  local e = meet(W, L, M, floor(num(m.number, 1)))
  if not e then warn("Weltlinien '" .. l .. "' und '" .. k .. "' treffen sich nicht"); return {} end
  if n ~= "" then W.pts[n] = e end
  return { n = n, e = e }
end
cmd.meeting.draw = cmd.event.draw

-- \relWorldline{Name}{x=3 | v=0.6, through=E | events={..} | x={Term in t}}
cmd.worldline = { opts = set("from;to;marks;mark labels;samples") }
local function limit(W, v, F)                -- Grenze from/to: Zeit in F oder Ereignis
  local s = str(v)
  if not s then return nil end
  if W.pts[s] or s:find("[@(]") and not K.eval(s) then
    local e = event(W, s, F)
    return e and R.tosys(F, e)[2]
  end
  return num(s) and num(s) * W.c
end
function cmd.worldline.build(W, m, a)
  local n, F = str(a[1], ""), frame(W, m)
  local d = K.parse(str(a[2], "")).map
  local t1, t2 = limit(W, m.from, F), limit(W, m.to, F)
  local L = { frame = m.frame and F }
  if d.events then
    L.pts = {}
    local s = str(d.events)
    for _, x in ipairs(K.splittop(s)) do
      local e = event(W, x, F)
      if e then L.pts[#L.pts + 1] = e end
    end
    if #L.pts < 2 then warn("Weltlinie '" .. n .. "' braucht zwei Ereignisse"); return {} end
  else
    local x0 = d.x and K.eval(str(d.x))
    if d.x and not x0 then                     -- gekruemmt: x als Term in t
      local lo, hi = huge, -huge
      for _, p in ipairs(rect(W.box)) do
        local q = R.tosys(F, R.fromsys(W.rest, p))[2]
        lo, hi = min(lo, q), max(hi, q)
      end
      lo, hi = t1 or lo, t2 or hi
      local f, N = I.fun(d.x, "t"), floor(num(m.samples, 200))
      local function at(t) return R.fromsys(F, { f(t / W.c), t }) end
      L.pts = {}
      for i = 0, N do
        local t = lo + (hi - lo) * i / N
        if lo < 0 and #L.pts > 0 and t >= 0 and not L.zero then  -- Eigenzeit 0 bei t = 0
          if t > 1e-12 then L.pts[#L.pts + 1] = at(0) end
          L.zero = propertime(L)
          if t <= 1e-12 then L.pts[#L.pts + 1] = at(0); L.zero = propertime(L) end
        end
        if not (L.zero and abs(t) <= 1e-12) then L.pts[#L.pts + 1] = at(t) end
      end
    else
      local v = num(d.v, 0)
      local e = d.through and event(W, d.through, F) or R.fromsys(F, { x0 or 0, 0 })
      local z = R.tosys(F, e)
      if abs(v) >= 1 or t1 or t2 then          -- begrenzt oder schneller als Licht
        local a1, a2 = t1 or z[2] - W.big, t2 or z[2] + W.big
        L.pts = { R.fromsys(F, { z[1] + v * (a1 - z[2]), a1 }), R.fromsys(F, { z[1] + v * (a2 - z[2]), a2 }) }
        if a1 < z[2] and z[2] < a2 and abs(v) < 1 then
          table.insert(L.pts, 2, e); L.zero = propertime(L, 2) end
        L.fast = abs(v) > 1 + 1e-12
        L.speed = v; L.speedframe = F
        if t1 and abs(v) < 1 then L.zero = 0 end
      else
        L.base, L.v = e, R.add(v, F.v)
      end
    end
  end
  if n ~= "" then W.lines[n] = L end
  return { n = n, L = L }
end
-- Eigenzeitmarken auf einer Weltlinie
local function marks(W, o, L, step, labels, style)
  local k = step * W.c
  local lo, hi = -200, 200
  if not L.base then
    lo = math.ceil(-(L.zero or 0) / k - 1e-6); hi = floor((propertime(L) - (L.zero or 0)) / k + 1e-6) end
  local cnt = 0
  for n = lo, hi do
    local e = atproper(W, L, n * k)
    local p = e and disp(W, e)
    if p and inside(W, p) and cnt < 400 then
      cnt = cnt + 1
      o:node(join("rel mark", style), p, "")
      if labels then o:node(join("rel mark label", style, type(labels) == "string" and labels or "right"), p, number(n * step)) end
    end
  end
end
T.marks, T.propertime = marks, propertime
function cmd.worldline.draw(W, e, m, rest, o)
  if not e.L then return end
  local style = join(e.L.frame and e.L.frame.style, rest)
  local q = trace(W, o, join("rel worldline", e.L.fast and "rel forbidden", style), polyline(W, e.L))
  if m.marks then
    local ml = m["mark labels"]
    if ml ~= nil and not K.bool(ml, true) then ml = nil elseif ml ~= true and ml then ml = str(ml) end
    if ml == "true" then ml = true end
    marks(W, o, e.L, num(m.marks, 1), ml, style)
  end
  endlabel(o, m, q, str(m.label), join("rel label", style))
end

-- \relSignal{Start}{Ziel}{Name des Zielereignisses}; Ziel: Weltlinie, Ereignis, left, right
cmd.signal = { opts = set("speed;direction;backward;dot;event label") }
function cmd.signal.build(W, m, a)
  local F = frame(W, m)
  local E, n = event(W, a[1], F), str(a[3], "")
  if not E then return {} end
  local past, w = K.bool(m.backward, false), abs(num(m.speed, 1))
  local goal = str(a[2], "")
  local L = getline(W, goal)
  local r = { n = n, a = E, past = past, fast = w > 1 + 1e-12 }
  if L then
    local ds = str(m.direction)
    r.b = hit(W, E, L, F, w, ds == "right" and 1 or ds == "left" and -1 or 0, past)
    if not r.b then warn("Signal erreicht '" .. goal .. "' nicht") end
  elseif goal == "right" or goal == "left" then
    local e = R.tosys(F, E)
    local z = W.big * (past and -1 or 1)
    r.b = R.fromsys(F, { e[1] + (goal == "right" and 1 or -1) * w * abs(z), e[2] + z })
    r.free = true
  else
    r.b = event(W, a[2], F)
  end
  if r.b and n ~= "" and not r.free then W.pts[n] = r.b end
  if r.b then W.signals[#W.signals + 1] = past and { r.b, E } or { E, r.b } end
  return r
end
function cmd.signal.draw(W, e, m, rest, o)
  if not e.b then return end
  local p = e.past and { e.b, e.a } or { e.a, e.b }
  local q = trace(W, o, join("rel signal", e.fast and "rel tachyon", rest), p)
  if m.label and q then
    local a, b = q[1], q[#q]
    o:node(join("rel label", "rel signal label", rest, "rotate=" .. K.fmt((math.deg(math.atan(b[2]-a[2], b[1]-a[1])) + 90) % 180 - 90, 2),
      "above"), { (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 }, str(m.label, ""), nil, nil, q)
  end
  if e.n ~= "" and not e.free then
    drawevent(W, o, { dot = m.dot, label = m["event label"], prefer = m.prefer }, e.n, e.b, "", nil) end
end

-- \relIsotemporal{Ereignis}, \relIsopositional{Ereignis}
local function parallel(which)
  local c = { opts = set("range") }
  function c.build(W, m, a)
    local F = frame(W, m)
    local e = event(W, a[1], F)
    return { F = F, e = e and R.tosys(F, e) }
  end
  function c.draw(W, e, m, rest, o)
    if not e.e then return end
    local a, b = I.range(m.range)
    local k = which == 2 and W.c or 1
    a, b = a and a * k or -W.big, b and b * k or W.big
    local function P(z) return R.fromsys(e.F, which == 1 and { z, e.e[2] } or { e.e[1], z }) end
    local q = trace(W, o, join(which == 1 and "rel isotemporal" or "rel isopositional", e.F.style, rest), { P(a), P(b) })
    endlabel(o, m, q, str(m.label), join("rel label", e.F.style, rest))
  end
  return c
end
cmd.isotemporal, cmd.isopositional = parallel(1), parallel(2)

-- \relCone{Ereignis}: Lichtkegel
cmd.cone = { opts = set("fill;labels;part") }
function cmd.cone.build(W, m, a) return { e = event(W, a[1], frame(W, m)) } end
function cmd.cone.draw(W, e, m, rest, o)
  if not e.e then return end
  local p, B = disp(W, e.e), W.box
  local part = str(m.part, "both")
  local future, past = part ~= "past", part ~= "future"
  -- Lichtgeschwindigkeit nach rechts (a) und links (b) im Bild; nach Lorentz immer 1
  local a, b = R.relative(1, W.rest.v), -R.relative(-1, W.rest.v)
  local function region(s, w)                -- s: Zukunft +1, Vergangenheit -1; w: rechts, links
    local r = rect(B)
    if s then
      if s < 0 then a, b = -b, -a end
      r = halfplane(r, 1, -a, p[1] - a * p[2]); r = halfplane(r, -1, -b, -p[1] - b * p[2])
      if s < 0 then a, b = -b, -a end
    else
      r = halfplane(r, -w, a * w, -w * p[1] + a * w * p[2]); r = halfplane(r, -w, -b * w, -w * p[1] - b * w * p[2])
    end
    return r
  end
  local fu, pa, ri, le = region(1), region(-1), region(nil, 1), region(nil, -1)
  if K.bool(m.fill, false) then
    if future and #fu > 2 then o:poly(join("rel future", rest), fu, true) end
    if past and #pa > 2 then o:poly(join("rel past", rest), pa, true) end
  end
  local L = B[3] - B[1] + B[4] - B[2]
  for _, s in ipairs{ 1, -1 } do
    local k = s > 0 and a or -b
    for _, z in ipairs(runs(B, { { p[1] - (past and k * L or 0), p[2] - (past and L or 0) },
        { p[1] + (future and k * L or 0), p[2] + (future and L or 0) } })) do
      o:poly(join("rel light", rest), z) end
  end
  if m.labels and K.bool(m.labels, true) then
    local t = W.lang == "de" and { "Zukunft", "Vergangenheit", "Gegenwart" } or { "future", "past", "elsewhere" }
    local own = str(m.labels)
    if own and own ~= "true" then for i, x in ipairs(K.splittop(own)) do t[i] = trim(x) end end
    local function put(r, s, side) if #r > 2 and s and s ~= "" then o:node(join("rel region label", side), centroid(r), s) end end
    if future then put(fu, t[1], "right") end
    if past then put(pa, t[2], "right") end
    put(ri, t[3], "above"); put(le, t[3], "above")
  end
end

-- \relReadoff{Ereignis}: Ableselinien zu den Achsen eines Systems
cmd.readoff = { opts = set("to;arc;values;t text;x text") }
function cmd.readoff.build(W, m, a)
  local F = frame(W, m)
  return { F = F, e = event(W, a[1], F) }
end
function cmd.readoff.draw(W, e, m, rest, o)
  if not e.e then return end
  local F, q = e.F, R.tosys(e.F, e.e)
  local to = str(m.to, "both")
  local E, B = disp(W, e.e), W.box
  local st = join(F.style, rest)
  local ax, at = sides(W, F)
  if F == W.rest then at = "180" end
  local same = abs(F.x0 - W.rest.x0) + abs(F.t0 - W.rest.t0) < 1e-9 * (B[3] - B[1])
  local arc = K.bool(m.arc, false) and F ~= W.rest
  if arc and (W.rest.hidden or W.galilei) then
    warn("Zirkelbogen nur in Minkowski-Diagrammen mit rechtwinkligem System"); arc = false end
  if arc and not same then warn("Zirkelbogen braucht einen gemeinsamen Ursprung"); arc = false end
  local show = K.bool(m.values, true)
  for i = 1, 2 do
    local key = i == 1 and "x" or "t"
    if to == "both" or to == key then
      local f = disp(W, R.fromsys(F, i == 1 and { q[1], 0 } or { 0, q[2] }))
      if abs(f[1] - E[1]) + abs(f[2] - E[2]) > 1e-9 * (B[3] - B[1]) then
        for _, z in ipairs(runs(B, { E, f })) do o:poly(join("rel readoff", st), z) end
      end
      local txt = str(m[key .. " text"]) or number(q[i] / (i == 2 and W.c or 1))
      local tp, ta = f, i == 1 and ax or at
      if arc and abs(f[1]) + abs(f[2]) > 1e-9 * (B[3] - B[1]) then
        -- Zirkel um den Lotfusspunkt des abgelesenen Punkts auf der anderen Achse
        local r, off = f[i], f[3 - i]
        local w = sqrt(max(0, r * r - off * off)) * (r < 0 and -1 or 1)
        local r0 = abs(r)
        local a0 = i == 2 and math.atan(r, 0) or math.atan(0, r)
        local a1 = i == 2 and math.atan(w, -off) or math.atan(-off, w)
        if a1 - a0 > math.pi then a1 = a1 - 2 * math.pi elseif a0 - a1 > math.pi then a1 = a1 + 2 * math.pi end
        local cx, cy = i == 2 and off or 0, i == 2 and 0 or off
        if inside(W, f) and abs(a1 - a0) > 1e-6 then
          o:param(join("rel compass", st), function(z) return cx + r0 * math.cos(z), cy + r0 * math.sin(z) end,
            function(z) return -r0 * math.sin(z), r0 * math.cos(z) end, a0, a1, 6)
        end
        if inside(W, f) then o:node(join("rel foot", st), f, "")
        else warn("Zirkelbogen liegt ausserhalb des Ausschnitts, x oder t vergroessern") end
        tp = i == 2 and { 0, w } or { w, 0 }
        ta = i == 2 and "180" or "-90"
      end
      if show and inside(W, tp) then textat(o, join("rel value", st), tp, ta, txt) end
    end
  end
end

-- \relRod{Name}{x1:x2}: im System ruhender Koerper, Weltflaeche mit Enden
cmd.rod = { opts = set("at;at frame;fill;ends") }
function cmd.rod.build(W, m, a)
  local n, F = str(a[1], ""), frame(W, m)
  local x1, x2 = I.range(str(a[2], ""))
  if not x1 then warn("Koerper '" .. n .. "' braucht x1:x2"); return {} end
  if x1 > x2 then x1, x2 = x2, x1 end
  local r = { n = n, F = F, x1 = x1, x2 = x2, at = {} }
  r.l = { base = R.fromsys(F, { x1, 0 }), v = F.v, frame = F }
  r.r = { base = R.fromsys(F, { x2, 0 }), v = F.v, frame = F }
  if n ~= "" then W.lines[n .. "-left"], W.lines[n .. "-right"], W.rods[n] = r.l, r.r, r end
  local G = m["at frame"] and frame(W, { frame = m["at frame"] }) or F
  for i, t in ipairs(I.list(m.at)) do
    -- Enden, die in G gleichzeitig sind
    local e = {}
    for k, L in ipairs{ r.l, r.r } do
      local b, u = R.tosys(G, L.base), R.relative(F.v, G.v)
      e[k] = R.fromsys(G, { b[1] + u * (t * W.c - b[2]), t * W.c })
    end
    r.at[i] = e
    if n ~= "" then W.pts[n .. "-left-" .. i], W.pts[n .. "-right-" .. i] = e[1], e[2] end
  end
  return r
end
function cmd.rod.draw(W, e, m, rest, o)
  if not e.F then return end
  local st = join(e.F.style, rest)
  local u = R.relative(e.F.v, W.rest.v)
  local a, b = disp(W, e.l.base), disp(W, e.r.base)
  if K.bool(m.fill, true) then
    local r = halfplane(rect(W.box), -1, u, -a[1] + u * a[2])
    r = halfplane(r, 1, -u, b[1] - u * b[2])
    if #r > 2 then o:poly(join("rel rod area", st), r, true) end
  end
  local q
  if K.bool(m.ends, true) then
    for _, L in ipairs{ e.l, e.r } do q = trace(W, o, join("rel worldline", "rel rod end", st), polyline(W, L)) end
  end
  for i, p in ipairs(e.at) do
    trace(W, o, join("rel rod", st), p)
    if e.n ~= "" then
      o:coordinate(e.n .. "-left-" .. i, disp(W, p[1])); o:coordinate(e.n .. "-right-" .. i, disp(W, p[2])) end
  end
  if m.label then endlabel(o, m, q, str(m.label), join("rel label", st)) end
end

------------------------------------------------------------------------
-- 6. Ausfuehren, Werte, fertige Abbildungen
------------------------------------------------------------------------
local parts
function T.parts()                           -- gemeinsame Bausteine der Bibliotheken
  parts = parts or require("hhgym-relativity-parts")(T)
  return parts
end
local function loadlibs(libs)
  for _, l in ipairs(K.splittop(libs or "")) do
    if trim(l) ~= "" then require("hhgym-relativity-" .. trim(l))(T) end end
  for _, c in pairs(cmd) do                  -- fertige Abbildungen kennen step; eigene Schritte: ownstep
    if c.scene and c.ownstep == nil then c.ownstep = c.opts.step or false; c.opts.step = true end end
end
-- Funktion T[name] einer Bibliothek aufrufen (laedt sie vorher)
function T.call(libs, name, ...) loadlibs(libs) return T[name](...) end
local function build(defs, scene, flags, each)
  local W = newscene(scene, flags)
  for _, d in ipairs(defs or {}) do
    local c = cmd[d[1]]
    if c then
      local m, rest = split(d[2], c.opts)
      local e = c.build(W, m, d[3] or {})
      if each then each(W, c, e, m, rest) end
    end
  end
  return W
end
T.build = build

-- Beschriftungen, die ausweichen duerfen, und Linien, die kaum stoeren
local Labels = require("hhgym-base-labels")
local free = { ["rel label"] = { size = 9, sep = 3 }, ["rel value"] = { size = 9, sep = 4 },
  ["rel age"] = { size = 7, sep = 3 }, ["rel mark label"] = { size = 7, sep = 3 },
  ["rel tick label"] = { size = 7, sep = 3.5, drop = true } }
local soft = { { "rel grid", 0.03 }, { "rel paper", 0 }, { "rel greeting", 0.25 }, { "rel tick", 0 }, { "rel jump", 0 } }
local function recorder(o, W) Labels.record(o, { unit = W.unit, styles = free, soft = soft, box = W.box }) end
function T.run(q)
  loadlibs(q.libs)
  local o = D.output("rl")
  local c = cmd[q.cmd]
  local W = build(q.defs, q.scene, q)
  local m, rest = split(q.opts, c.opts)
  local free = str(W.m.axes) ~= "none" and K.bool(W.m["arrange labels"], true)
  if free then recorder(o, W) end
  local own = movable(o, W, m)
  if c.scene and m.step == nil then m.step = q.step end
  c.draw(W, c.build(W, m, q.args or {}), m, rest, o)
  if free and o:movable() then               -- was die frueheren Befehle gezeichnet haben
    local before = {}
    build(q.defs, q.scene, q, function(V, d, e, dm, drest)
      local p = D.output("rl")
      recorder(p, V)
      movable(p, V, dm)
      d.draw(V, e, dm, drest, p)
      Labels.arrange(p, before)
      before[#before + 1] = p
    end)
    Labels.arrange(o, before)
  end
  if c.scene then                            -- Zahl der Schritte fuer \relSteps und \relSlides
    local n = c.ownstep and (o.total or 1) or o:reveal(I.num(m.step), "rel covered", str(W.m.axes) ~= "none")
    q.tail = "\\rlSteps{" .. n .. "}%\n" end
  for _, k in ipairs(own and own:unused() or {}) do
    if not (W.places and W.places.map[k]) then warn("pos/dist: keine Beschriftung " .. k) end end
  o:write(q, K.bool(m.solution, false))
end

local kinds = { de = { time = "zeitartig", space = "raumartig", light = "lichtartig" },
  en = { time = "timelike", space = "spacelike", light = "lightlike" } }
local function out(x)
  if type(x) == "string" then return "\\reltext{" .. x .. "}" end
  return "\\relval{" .. K.fmt(x, 10) .. "}"
end
local function fail(s) warn(s) return "\\reltext{??}" end

function T.value(defs, scene, name, key, lang, libs)
  loadlibs(libs)
  local W = build(defs, scene, { lang = lang })
  name, key = str(name, ""), str(key, "")
  local q, sys = key:match("^(.-)%s+in%s+(.+)$")
  q = q or key
  local F = W.ref
  if sys then
    F = W.frames[trim(sys)]
    if not F then return fail("\\relValue: System '" .. sys .. "' unbekannt") end
  end
  local names = {}
  for _, x in ipairs(K.splittop(name)) do names[#names + 1] = trim(x) end
  if #names == 2 then
    local a, b = event(W, names[1], F), event(W, names[2], F)
    if not (a and b) then return "\\reltext{??}" end
    local s2, kind = R.interval(a, b)
    local p, r = R.tosys(F, a), R.tosys(F, b)
    if q == "dx" then return out(r[1] - p[1]) end
    if q == "dt" then return out((r[2] - p[2]) / W.c) end
    if q == "interval" then return out(s2) end
    if q == "kind" then return out((kinds[lang] or kinds.en)[kind]) end
    if q == "proper time" and kind ~= "space" then return out(sqrt(max(0, s2)) / W.c) end
    if q == "proper length" and kind ~= "time" then return out(sqrt(max(0, -s2))) end
    if q == "v" then return out((r[1] - p[1]) / (r[2] - p[2])) end
    return fail("\\relValue{" .. name .. "}{" .. key .. "} gibt es nicht")
  end
  if W.rods[name] then
    local r = W.rods[name]
    local L0, u = r.x2 - r.x1, R.relative(r.F.v, F.v)
    if q == "proper length" then return out(L0) end
    if q == "length" then return out(L0 / R.gamma(u)) end
    if q == "v" then return out(u) end
  end
  local G = W.frames[name]
  if G or W.lines[name] then
    local L = W.lines[name]
    if q == "proper time" and L.pts and not L.base then return out(propertime(L) / W.c) end
    if L.base or L.speed then
      local u = L.base and R.relative(L.v, F.v) or R.relative(R.add(L.speed, L.speedframe.v), F.v)
      if q == "v" then return out(u) end
      if q == "gamma" and abs(u) < 1 then return out(R.gamma(u)) end
      if q == "rapidity" and abs(u) < 1 then return out(R.rapidity(u)) end
      if q == "angle" and abs(u) < 1 then return out(math.deg(math.atan(abs(u)))) end
    end
  end
  local e = not G and event(W, name, F)
  if e then
    local p = R.tosys(F, e)
    if q == "x" then return out(p[1]) end
    if q == "t" then return out(p[2] / W.c) end
  end
  return fail("\\relValue{" .. name .. "}{" .. key .. "} gibt es nicht")
end

-- \relCalc: Formeln ohne Diagramm, Geschwindigkeiten als Bruchteil von c
local calcs = {}
T.calcs = calcs
function calcs.gamma(m) return LR.gamma(speed(m.v, 0)) end
function calcs.contraction(m) return 1 / LR.gamma(speed(m.v, 0)) end
function calcs.rapidity(m) return LR.rapidity(speed(m.v, 0)) end
function calcs.doppler(m) return LR.doppler(speed(m.v, 0)) end
function calcs.angle(m) return math.deg(math.atan(speed(m.v, 0))) end
function calcs.add(m) return LR.add(num(m.u, 0), speed(m.v, 0)) end
calcs["x'"] = function(m) return LR.boost({ num(m.x, 0), num(m.t, 0) }, speed(m.v, 0))[1] end
calcs["t'"] = function(m) return LR.boost({ num(m.x, 0), num(m.t, 0) }, speed(m.v, 0))[2] end
function T.calc(what, opts, libs)
  loadlibs(libs)
  local f = calcs[str(what, "")]
  if not f then return fail("\\relCalc: '" .. tostring(what) .. "' unbekannt") end
  return out(f(K.parse(opts).map))
end

-- Fertige Abbildungen: cmd[<name>].scene(m, sc) liefert die Szenenoptionen; die uebrigen
-- Optionen aus dem Aufruf folgen dahinter und gewinnen
function T.figure(name, opts, libs)
  loadlibs(libs)
  local c = cmd[name]
  local m, rest = split(opts, c.opts)
  -- pos und dist gelten auch fuer die Achsen
  return (join(c.scene(m, K.parse(rest).map), rest, m.pos and "pos={" .. tostring(m.pos) .. "}", m.dist and "dist={" .. tostring(m.dist) .. "}"):gsub("\n", " "))
end

-- Ausschnitt fuer \relEcho: Signal zur Eigenzeit send, Antwort der Station
function T.echowindow(v, send, rest, height)
  v, send, height = speed(v, 0.6), num(send, 1), num(height, 6)
  local k, g = LR.doppler(abs(v)), LR.gamma(v)
  local x1, x2, t2
  if rest == "S" then
    t2 = g * k * k * send; x1, x2 = min(0, v * t2), max(0, v * t2)
  else
    t2 = g * g * k * k * send; local x = -v * t2
    x1, x2 = min(0, x), max(0, x)
  end
  local pad = 0.18 * t2
  local f = function(x) return K.fmt(x, 5) end
  return string.format("x=%s:%s,t=%s:%s,unit=%s", f(x1 - pad), f(x2 + 2 * pad), f(-pad), f(t2 + 1.5 * pad), f(height / (t2 + 2.5 * pad)))
end

return T
