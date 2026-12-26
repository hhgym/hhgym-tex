-- hhgym-euclid-space.lua -- Koerper: Cavalieri, Volumen, Netze, Saetze (Bibliothek space)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Raeumliche Bilder zeichnet hhgym-solids, die Dandelin-Kugeln hhgym-conics. Dieses Modul rechnet
-- die Figuren aus und schreibt den Code dafuer; genau diesen Code zeigt show code.
local E = require("hhgym-euclid")
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local short = E.short
local num, trim = D.reader("hhgym-euclid").num, K.trim
local rad, deg, min, max, sqrt, pi, abs = math.rad, math.deg, math.min, math.max, math.sqrt, math.pi, math.abs
local floor = math.floor
local T = E.texts
local function fail(s) error(s, 0) end
local function sin(w) return math.sin(rad(w)) end
local function cos(w) return math.cos(rad(w)) end
local function n4(x) x = short(x, 4) return x == "-0" and "0" or x end

--------------------------------------------------------------------------------
-- Bilder: S raeumlich (solidscene), F eben (tikzpicture)
--------------------------------------------------------------------------------
local function P3(p) if type(p) == "string" then return p end return "(" .. n4(p[1]) .. "," .. n4(p[2]) .. "," .. n4(p[3] or 0) .. ")" end
local function P2(p) return "(" .. n4(p[1]) .. "," .. n4(p[2]) .. ")" end
local function brace(p) return "{" .. n4(p[1]) .. "," .. n4(p[2]) .. "," .. n4(p[3] or 0) .. "}" end
local function lerp(A, B, t) local r = {} for i = 1, max(#A, #B) do r[i] = (A[i] or 0) + t * ((B[i] or 0) - (A[i] or 0)) end return r end
local function add(A, B) local r = {} for i = 1, 3 do r[i] = (A[i] or 0) + (B[i] or 0) end return r end
local function mul(k, A) return { k * A[1], k * A[2], k * (A[3] or 0) } end
local function opts(...)
  local t = {}
  for i = 1, select("#", ...) do local s = select(i, ...) if s and s ~= "" then t[#t + 1] = s end end
  return #t > 0 and "[" .. table.concat(t, ", ") .. "]" or ""
end
local compass = { above = "N", ["above right"] = "NE", right = "E", ["below right"] = "SE", below = "S", ["below left"] = "SW", left = "W", ["above left"] = "NW" }
local word = {} for k, v in pairs(compass) do word[v] = k end

-- Stelle und Seite einer Beschriftung an der Strecke AB: pos={h=0.3} oder {h=left}, dist={h=3mm}
local function place(text, at, side, gap)
  local s, p = E.take(text)
  local own                                -- Abstand aus dist
  if p then
    if p.pos then
      if p.side then side = compass[p.side] end
      if p.at and not p.from then at = p.at end
      if p.from or p.x then fail("pos: " .. p.key .. "=" .. p.pos .. " passt nicht; erwartet wird eine Zahl von 0 bis 1 oder eine Richtung wie below left") end
    end
    if p.dist then gap, own = p.dist, true end
  end
  return s, at, side, gap, own
end

local Scene = {}
Scene.__index = Scene
function Scene:add(s) self.lines[#self.lines + 1] = { self.step, s } end
function Scene:next() self.step = self.step + 1 end
function Scene:solid(kind, ...) self:add("\\solid" .. opts(...) .. "{" .. kind .. "}") end
function Scene:cut(name, z, ...) self:add("\\solidCut" .. opts(...) .. "{" .. name .. "}{(0,0," .. n4(z) .. "),(0,0,1)}") end
function Scene:path(list, ...)
  local t = {}
  for i, p in ipairs(list) do t[i] = P3(p) end
  self:add("\\solidPath" .. opts(...) .. "{" .. table.concat(t, ",") .. "}")
end
function Scene:circle(M, r, n, ...) self:add("\\solidCircle" .. opts(...) .. "{" .. P3(M) .. "}{" .. n4(r) .. "}{" .. P3(n) .. "}") end
function Scene:label(p, text, side, gap)
  if not text then return end
  local s, _, sd, g, own = place(text, 0, side or "E", gap)
  self:add("\\solidLabel" .. opts("pos=" .. (word[sd] or sd), g and (own and "dist=" or "gap=") .. n4(g)) .. "{" .. P3(p) .. "}{" .. s .. "}")
end
-- Beschriftung an der Strecke AB
function Scene:side(A, B, text, side, at, gap)
  if not text then return end
  local s, t, sd, g, own = place(text, at or 0.5, side or "E", gap)
  self:add("\\solidLabel" .. opts("pos=" .. (word[sd] or sd), g and (own and "dist=" or "gap=") .. n4(g)) .. "{" .. P3(lerp(A, B, t)) .. "}{" .. s .. "}")
end
-- benannter Punkt; ohne Beschriftung nur mit show points sichtbar
function Scene:point(name, p, side, dot)
  local t = self.text(name, "$" .. name .. "$")
  if self.showall then t, dot = t or "$" .. name .. "$", true end
  if not t and not dot then self:add("\\solidPoint[no dot, show label=false]{" .. name .. "}{" .. P3(p) .. "}") return end
  local s, sd, g, own = nil, side or "NE", nil
  if t then s, _, sd, g, own = place(t, 0, sd) end
  self:add("\\solidPoint" .. opts(s and "label=" .. s or "show label=false", s and "pos=" .. (word[sd] or sd), g and (own and "dist=" or "gap=") .. n4(g), not dot and "no dot") .. "{" .. name .. "}{" .. P3(p) .. "}")
end
-- Hilfspunkt, nur mit show points zu sehen
function Scene:hidden(name, p, side) if self.showall then self:point(name, p, side) end end
function Scene:keep(...) for _, p in ipairs({ ... }) do self.box[#self.box + 1] = p end end
-- waagerechte Ebene als Parallelogramm
function Scene:plane(z, x1, x2, d, ...)
  local s = self.flat and 0 or 0.35 * d
  self:path({ { x1 - s, -d, z }, { x2 - s, -d, z }, { x2 + s, d, z }, { x1 + s, d, z } }, "cycle", ...)
end

local Flat = setmetatable({}, { __index = Scene })
Flat.__index = Flat
function Flat:point(name, p, side)
  local t = self.text(name, "$" .. name .. "$")
  if self.showall then t = t or "$" .. name .. "$" end
  self:add("\\coordinate (" .. name .. ") at " .. P2(p) .. ";")
  if not t then return end
  local s, _, sd, g = place(t, 0, side or "NE")
  self:add(("\\fill (%s) circle[radius=1.2pt] node[font=\\small, %s%s] {%s};"):format(name, word[sd], g and "=" .. n4(g) .. "cm" or "=1pt", s))
end
function Flat:side(A, B, text, side, at, gap)
  if not text then return end
  local s, t, sd, g = place(text, at or 0.5, side or "E", gap)
  self:add(("\\node[font=\\small, %s=%s] at %s {%s};"):format(word[sd], g and n4(g) .. "cm" or "1pt", P2(lerp(A, B, t)), s))
end
function Flat:poly(style, list)
  local t = {}
  for i, p in ipairs(list) do t[i] = P2(p) end
  self:add("\\draw[" .. style .. "] " .. table.concat(t, " -- ") .. " -- cycle;")
end
function Flat:line(style, A, B) self:add("\\draw[" .. style .. "] " .. P2(A) .. " -- " .. P2(B) .. ";") end
function Flat:disc(style, M, r) self:add("\\draw[" .. style .. "] " .. P2(M) .. " circle[radius=" .. n4(r) .. "];") end
function Flat:text_(p, text, style) if text then self:add("\\node[" .. (style or "font=\\small") .. "] at " .. P2(p) .. " {" .. (E.take(text)) .. "};") end end

--------------------------------------------------------------------------------
-- Rahmen aller Befehle: Bilder sammeln, Aussage darunter, Code zeigen
--------------------------------------------------------------------------------
local generalkeys = "view;projection;oblique;scale;turn;fill;other fill;section fill;color;opacity;scene;solid;statement;"
local BASE = "baseline={(current bounding box.center)}"
local colors = { fill = "blue!35!cyan!30!white", ["other fill"] = "orange!55!white", ["section fill"] = "red!65!white", color = "red!80!black" }

local function command(name, known, fn)
  T[name] = { known = D.set(generalkeys .. known), run = function(q, O)
    if O.rest and #K.splittop(O.rest) > 0 and trim(O.rest) ~= "" then fail("Option unbekannt: " .. O.rest) end
    O.place = E.placement(O)
    local text = E.labeller(O)
    local c = { q = q, O = O, text = text, find = E.findset(O.find), pics = {}, rows = {}, caption = {} }
    local oblique = O.projection == "oblique"
    c.oblique = oblique
    c.turn = oblique and 0 or num(O.turn, 25)
    for k, v in pairs(colors) do c[k] = O[k] and K.stripbraces(tostring(O[k])) or v end
    c.opacity = num(O.opacity, nil)
    c.values = q.values
    local scale = num(O.scale, 1)
    if scale <= 0 then fail("scale muss positiv sein") end
    local function new(class, t)
      t.lines, t.step, t.text, t.box, t.showall = {}, 1, text, {}, K.bool(O["show points"], false)
      c.pics[#c.pics + 1] = setmetatable(t, class)
      return t
    end
    -- Ansicht als Text "{Azimut}{Hoehe}"; row=n: Zeile der Anordnung
    function c.scene(view, extra)
      local v = O.view and tostring(O.view) or view
      local p = O.projection and "projection=" .. tostring(O.projection)
      local paper = O.paper ~= nil and K.bool(O.paper, true) and "grid paper=" .. n4(tonumber(tostring(O.paper)) or 0.5) or nil
      return new(Scene, { flat = oblique, head = "\\begin{solidscene}" .. opts(oblique and p or "view=" .. v, not oblique and p, O.oblique and "oblique=" .. tostring(O.oblique),
        scale ~= 1 and "scale=" .. n4(scale), paper, extra, O.scene and K.stripbraces(tostring(O.scene)), O.solid and "solid style={" .. K.stripbraces(tostring(O.solid)) .. "}",
        "picture options={" .. BASE .. "}"), foot = "\\end{solidscene}" })
    end
    function c.flat() return new(Flat, { plane = true, head = "\\begin{tikzpicture}[" .. BASE .. (scale ~= 1 and ", scale=" .. n4(scale) or "") .. "]", foot = "\\end{tikzpicture}" }) end
    function c.raw(head, foot) return new(Scene, { head = head, foot = foot }) end
    local function unit(k) return q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}" .. (k and "^" .. k or "") or "" end
    c.unit = unit
    -- Text einer Groesse; k: Laenge (nil), 2, 3 oder "deg"
    function c.size(key, sym, x, k)
      if c.plain then return text(key, "$" .. sym .. "$") end   -- der Wert steht im ebenen Bild daneben
      return E.quantity({ q = q }, text, c.find, key, sym, k == "deg" and E.degrees(q, x) or E.show(q, x) .. unit(k))
    end
    -- Zeile der Aussage; mit values oder find auch der Wert
    function c.row(lhs, formula, key, x, k)
      local s = lhs .. (formula and "=" .. formula or "")
      if key and (c.find[key] or q.values) then
        local val = k == "deg" and E.degrees(q, x) or k == "" and E.show(q, x) or E.show(q, x) .. unit(k)
        local exact = k ~= "deg" and abs(tonumber(short(x, q.digits)) - x) < 1e-7
        if not c.find[key] then s = s .. (exact and "=" or "\\approx ") .. val
        elseif q.solutions then s = s .. (exact and "=" or "\\approx ") .. "\\textcolor{red!75!black}{" .. val .. "}"
        else s = s .. "={?}" end
      end
      c.rows[#c.rows + 1] = "$" .. s .. "$"
    end
    function c.say(de, en) c.rows[#c.rows + 1] = q.lang == "de" and de or en or de end
    function c.word(de, en) return q.lang == "de" and de or en end

    fn(c, trim(q.arg), q, O)

    -- Zeilen des Codes zusammensetzen
    local t, steps = {}, 1
    local function put(s) t[#t + 1] = s end
    if O.print == "bw" or O.print == "color" then put("{\\hhgymset{print=" .. O.print .. "}%") end
    local stated = K.bool(O.statement, false) and #c.rows > 0
    local columns = c.columns or #c.pics
    local grid = #c.pics > columns or next(c.caption)
    if stated then put("\\begin{tabular}{@{}c@{}}") end
    if grid then put("\\begin{tabular}{@{}" .. ("c"):rep(columns, "@{\\quad}") .. "@{}}") end
    for i, p in ipairs(c.pics) do
      put(p.head)
      for _, l in ipairs(p.lines) do
        steps = max(steps, l[1])
        if not q.upto or l[1] <= q.upto then put("  " .. l[2]) end
      end
      if q.upto and #p.box > 0 then
        for _, b in ipairs(p.box) do put("  \\solidLabel[node={inner sep=0pt}]{" .. P3(b) .. "}{}") end
      end
      local last = i % columns == 0 or i == #c.pics
      if not grid then put(p.foot .. (i < #c.pics and "\\quad" or "%"))
      else
        put(p.foot .. (last and "" or " &"))
        if last then
          local first = i - (i - 1) % columns
          for _, line in ipairs(c.caption) do
            local r = {}
            for j = first, i do r[#r + 1] = line[j] or "" end
            if table.concat(r) ~= "" then put("\\\\[2pt] " .. table.concat(r, " & ")) end
          end
          if i < #c.pics then put("\\\\[8pt]") end
        end
      end
    end
    if grid then put("\\end{tabular}%") end
    if stated then
      for i, r in ipairs(c.rows) do put((i == 1 and "\\\\[6pt] " or "\\\\[3pt] ") .. (r:find("dfrac") and "\\rule[-11pt]{0pt}{27pt}" or "") .. "\\small " .. r) end
      put("\\end{tabular}%")
    end
    if O.print == "bw" or O.print == "color" then put("}%") end
    token.set_macro("euclidStepCount", tostring(steps), "global")
    E.maxstep = max(E.maxstep or 1, steps)
    local run = {}
    for i, l in ipairs(t) do run[i] = l:gsub("%%$", "") end
    local out = table.concat(run, " ")
    local code, save = O["show code"], type(O["save code"]) == "string" and O["save code"] or nil
    if code == nil or not K.bool(code, true) then code = nil end
    if code or save then
      local st = E.styles(t)
      if #st > 0 then
        table.insert(st, 1, "\\tikzset{")
        st[#st + 1] = "}%"
        table.move(t, 1, #t, #st + 1, st)
        t = st
      end
      E.spacefiles = (E.spacefiles or 0) + 1
      local file = save or tex.jobname .. "-euclidspace" .. E.spacefiles .. ".tex"
      local h, err = io.open(file, "w")
      if not h then fail("Code laesst sich nicht schreiben: " .. tostring(err)) end
      h:write(table.concat(t, "\n"), "\n")
      h:close()
      if code then
        token.set_macro("euclid@file", file)
        out = (code == "only" and "" or out) .. "\\csname euclid@spacelisting\\endcsname "
      end
    end
    return "\\leavevmode " .. out
  end }
end
local function choose(t, k, what)
  if t[k] then return t[k] end
  local n = {}
  for x in pairs(t) do n[#n + 1] = x end
  table.sort(n)
  fail(what .. " " .. k .. " unbekannt (" .. table.concat(n, ", ") .. ")")
end
local function positive(O, list)
  local r = {}
  for k, v in pairs(list) do
    r[k] = num(O[k], v)
    if r[k] <= 0 then fail(k .. " muss positiv sein") end
  end
  return r
end
local function alpha(c, default) return "opacity=" .. n4(c.opacity or default) end
local function sh(x, y, z) return "shift={" .. n4(x) .. "," .. n4(y or 0) .. "," .. n4(z or 0) .. "}" end
local function turned(c, p, w) -- Punkt um die z-Achse drehen
  w = w or c.turn
  return { p[1] * cos(w) - p[2] * sin(w), p[1] * sin(w) + p[2] * cos(w), p[3] or 0 }
end
local function turn(c) return c.turn ~= 0 and "rotate z=" .. n4(c.turn) or nil end
local FRONT = "{-90}{18}"

--------------------------------------------------------------------------------
-- Prinzip von Cavalieri
--------------------------------------------------------------------------------
-- Jede Art liefert Hoehe, Mittenabstand, halbe Breiten und zeichnet links und rechts
local cavalieri = {}
cavalieri.prism = function(c, s, d, z)
  local lean = num(c.O.lean, 1.2)
  local v = turned(c, { lean, 0, 0 }, -c.turn)
  local x = d.a * 1.4 + 1.6 + max(0, -lean)
  s:solid("prism", "name=K", "n=4", "a=" .. n4(d.a), "h=" .. n4(d.h), turn(c), "fill=" .. c.fill, alpha(c, 0.55))
  s:solid("prism", "name=L", "n=4", "a=" .. n4(d.a), "h=" .. n4(d.h), "direction=" .. brace({ v[1], v[2], d.h }), turn(c), sh(x), "fill=" .. c["other fill"], alpha(c, 0.55))
  c.row("V_1", "V_2=a^2\\cdot h", "V", d.a ^ 2 * d.h, 3)
  return x, { 0, 0, z }, { x + lean * z / d.h, 0, z }, d.a * 0.7, max(lean, 0) + d.a * 0.7
end
cavalieri.cylinder = function(c, s, d, z)
  local r = d.a / sqrt(pi)
  local x = d.a * 0.7 + r + 1.4
  s:solid("prism", "name=K", "n=4", "a=" .. n4(d.a), "h=" .. n4(d.h), turn(c), "fill=" .. c.fill, alpha(c, 0.55))
  s:solid("cylinder", "name=L", "r=" .. n4(r), "h=" .. n4(d.h), sh(x), "fill=" .. c["other fill"], alpha(c, 0.55))
  c.row("a^2", "\\pi r^2") c.row("V_1", "V_2=a^2\\cdot h", "V", d.a ^ 2 * d.h, 3)
  return x, { 0, 0, z }, { x, 0, z }, d.a * 0.7, r
end
cavalieri.pyramid = function(c, s, d, z) -- gleich grosse Grundflaechen: Quadrat und gleichseitiges Dreieck
  local g = 2 * d.a / 3 ^ 0.25
  local lean = num(c.O.lean, 0.8)
  local v = turned(c, { lean, 0, 0 }, -c.turn)
  local x = d.a * 0.7 + g * 0.6 + 1.3
  s:solid("pyramid", "name=K", "n=4", "a=" .. n4(d.a), "h=" .. n4(d.h), turn(c), "fill=" .. c.fill, alpha(c, 0.55))
  s:solid("pyramid", "name=L", "n=3", "a=" .. n4(g), "apex=" .. brace({ v[1], v[2], d.h }), turn(c), sh(x), "fill=" .. c["other fill"], alpha(c, 0.55))
  local k = 1 - z / d.h
  c.row("\\dfrac{A_1}{G}", "\\left(\\dfrac{h-z}{h}\\right)^2=\\dfrac{A_2}{G}", "ratio", k * k, "")
  c.row("V_1", "V_2")
  return x, { 0, 0, z }, { x + lean * z / d.h, 0, z }, d.a * 0.7, g * 0.6
end
local function sphereproof(c, s, r, z)
  local x = 2 * r + 1.4
  local ghost = { "mode=wireframe", "edge color=black!45", "edge width=0.4" }
  s:solid("hemisphere", "r=" .. n4(r), table.unpack(ghost)) s:solid("hemisphere", "name=K", "r=" .. n4(r), "fill=" .. c.fill)
  s:solid("cylinder", "r=" .. n4(r), "h=" .. n4(r), sh(x), table.unpack(ghost))
  s:solid("revolution", "name=L", ("profile={(0,0),(%s,0),(%s,%s),(0,0)}"):format(n4(r), n4(r), n4(r)), sh(x), "fill=" .. c["other fill"])
  return x
end
command("cavalieri", "a;h;r;lean;n;at;planes;sections", function(c, kind, q, O)
  if kind == "" then kind = "prism" end
  if kind ~= "coins" and kind ~= "sphere" then choose(cavalieri, kind, "Figur") end
  local s = c.scene(FRONT)
  local planes, sections = K.bool(O.planes, true), K.bool(O.sections, true)
  local at = num(O.at, 0.45)
  if at <= 0 or at >= 1 then fail("at muss zwischen 0 und 1 liegen") end
  local h, x, c1, c2, w1, w2
  if kind == "sphere" then
    local r = positive(O, { r = 1.5 }).r
    h = r
    x = sphereproof(c, s, r, at * r)
    w1, w2, c1, c2 = r, r, { r, 0, at * r }, { x + r, 0, at * r }
    c.row("A_1", "\\pi(r^2-z^2)=\\pi r^2-\\pi z^2=A_2")
    c.row("V_1", "\\pi r^2\\cdot r-\\tfrac13\\pi r^2\\cdot r=\\tfrac23\\pi r^3", "V", 2 / 3 * pi * r ^ 3, 3)
  elseif kind == "coins" then
    local d = positive(O, { r = 0.9, h = 2.4 })
    local n = floor(num(O.n, 12))
    if n < 2 or n > 40 then fail("n: 2 bis 40 Muenzen") end
    h = d.h
    x = 2 * d.r + 1.8
    local lean, mark = num(O.lean, 0.5), min(n, floor(at * n) + 1)
    for i = 1, n do
      local z = (i - 1) * h / n
      for k = 0, 1 do
        local dx = k == 1 and lean * math.sin(2 * pi * (i - 1) / max(n - 1, 1)) or 0
        s:solid("cylinder", "r=" .. n4(d.r), "h=" .. n4(h / n), sh(k * x + dx, 0, z), "fill=" .. (sections and i == mark and c["section fill"] or k == 0 and c.fill or c["other fill"]))
      end
    end
    w1, w2 = d.r, d.r + abs(lean)
    local z = (mark - 0.5) * h / n
    c1, c2 = { d.r, 0, z }, { x + d.r + abs(lean), 0, z }
    c.row("V_1", "V_2=\\pi r^2\\cdot h", "V", pi * d.r ^ 2 * h, 3)
  else
    local d = positive(O, { a = 1.6, h = 2.4 })
    h = d.h
    x, c1, c2, w1, w2 = cavalieri[kind](c, s, d, at * h)
  end
  local left, right, depth = -w1 - 0.5, x + w2 + 0.4, max(w1, 1) + 0.15
  s:keep({ left - 0.4 * depth, -depth, 0 }, { right + 0.4 * depth, depth, h })
  if planes then
    s:plane(0, left, right, depth, "width=0.4", "color=black!50", "fill=black!25", "fill opacity=0.25")
    s:plane(h, left, right, depth, "width=0.4", "color=black!50", "fill=black!25", "fill opacity=0.12")
  end
  s:next()
  local A, B = { left, 0, 0 }, { left, 0, h }
  local sym = kind == "sphere" and "r" or "h"
  local t = c.size(sym, sym, h)
  if t then s:path({ A, B }, "width=0.5", "<->", "hidden=none") s:side(A, B, t, "W") end
  s:label({ 0, -w1, 0 }, c.size("V1", "V_1", 0) and c.text("V1", "$V_1$"), "S", 0.25)
  s:label({ x, -w1, 0 }, c.text("V2", "$V_2$"), "S", 0.25)
  if sections then
    s:next()
    if kind ~= "coins" then
      local how = kind == "sphere" and "keep=below" or "keep=both"
      s:cut("K", at * h, how, "section fill=" .. c["section fill"]) s:cut("L", at * h, how, "section fill=" .. c["section fill"])
      if kind == "sphere" then
        local r = sqrt(h * h - (at * h) ^ 2)
        s:path({ { 0, 0, 0 }, { 0, 0, at * h } }, "width=0.6") s:side({ 0, 0, 0 }, { 0, 0, at * h }, c.size("z", "z", at * h), "W")
        c1, c2 = { r * 0.45, 0, at * h }, { x + (h + at * h) / 2, 0, at * h }
      end
      s:label(c1, c.text("A1", "$A_1$"), "center") s:label(c2, c.text("A2", "$A_2$"), "center")
    else
      s:label(c1, c.text("A1", "$A_1$"), "E") s:label(c2, c.text("A2", "$A_2$"), "E")
    end
  end
  table.insert(c.rows, 1, "$" .. "A_1(z)=A_2(z)\\text{ " .. c.word("für jede Höhe", "for every height") .. " }z\\ \\Rightarrow\\ V_1=V_2$")
  if c.rows[#c.rows] == "$V_1=V_2$" then c.rows[#c.rows] = nil end
end)

--------------------------------------------------------------------------------
-- Volumenformeln begruenden
--------------------------------------------------------------------------------
local volume = {}
-- dreiseitiges Prisma in drei gleich grosse Pyramiden
volume.prism = function(c, q, O)
  local d = positive(O, { a = 2.2, h = 2.4 })
  local gap = num(O.gap, 0.55)
  local s = c.scene("{-90}{16}")
  local R = d.a / sqrt(3)
  local P = {}
  for i = 0, 2 do
    local w = -150 + 120 * i + (c.oblique and 0 or 12)
    P[i + 1], P[i + 4] = { R * cos(w), R * sin(w), 0 }, { R * cos(w), R * sin(w), d.h }
  end
  local x = d.a + 1.5
  local parts = { { 1, 2, 3, 4 }, { 4, 5, 6, 2 }, { 4, 2, 3, 6 } }
  local fills = { c.fill, c["other fill"], O["section fill"] and c["section fill"] or "green!45!black!35!white" }
  local function tetra(i, shift, op)
    local v = {}
    for j, k in ipairs(parts[i]) do v[j] = P3(add(P[k], shift)) end
    s:solid("custom", "vertices={" .. table.concat(v, ",") .. "}", "faces={{1,2,3},{1,2,4},{2,3,4},{1,3,4}}", "fill=" .. fills[i], op)
  end
  local names = { "A", "B", "C", "D", "E", "F" }
  for i = 1, 3 do tetra(i, { 0, 0, 0 }, alpha(c, 0.8)) end
  local sides = { "SW", "S", "NE", "NW", "N", "NE" }
  if not c.oblique then sides[3] = "E" end
  for i = 1, 6 do s:point(names[i], P[i], sides[i]) end
  s:side(P[1], P[4], c.size("h", "h", d.h), "W")
  s:next()
  -- auseinandergezogen nebeneinander, jede Pyramide an ihrer Hoehe
  local cx = x + 0.2
  for i = 1, 3 do
    local shift = { cx, 0, i == 2 and gap or 0 }
    tetra(i, shift)
    local m = { 0, 0, 0 }
    for _, k in ipairs(parts[i]) do m = add(m, mul(0.25, P[k])) end
    s:label(add({ m[1], m[2], i == 2 and d.h + 0.25 or -0.25 }, shift), c.text("V" .. i, "$V_" .. i .. "$"), i == 2 and "N" or "S")
    cx = cx + d.a + gap
  end
  c.row("V_1", "V_2=V_3=\\tfrac13\\,G\\cdot h", "V", sqrt(3) / 4 * d.a ^ 2 * d.h / 3, 3)
  c.say("$V_1=V_2$: $ABC\\cong DEF$, gleiche Höhe", "$V_1=V_2$: $ABC\\cong DEF$, same height")
  c.say("$V_2=V_3$: $BEF\\cong BCF$, gleiche Spitze $D$", "$V_2=V_3$: $BEF\\cong BCF$, same apex $D$")
end
-- Pyramide und Kegel aus Stufen
local function steps(round) return function(c, q, O)
  local d = positive(O, round and { r = 1.2, h = 2.4 } or { a = 2, h = 2.4 })
  local n = floor(num(O.n, 6))
  if n < 2 or n > 30 then fail("n: 2 bis 30 Stufen") end
  local inner = O.steps == "inner"
  if O.steps and O.steps ~= "inner" and O.steps ~= "outer" then fail("steps: outer oder inner") end
  local w = round and d.r or d.a / 2
  local s = c.scene(FRONT)
  local x = 2.8 * w + 1
  local function body(at, ...)
    if round then s:solid("cone", "r=" .. n4(w), "h=" .. n4(d.h), sh(at), ...)
    else s:solid("pyramid", "n=4", "a=" .. n4(d.a), "h=" .. n4(d.h), turn(c), sh(at), ...) end
  end
  body(0, "fill=" .. c.fill)
  local e = { 0, 0, 0 }
  s:side({ 0, 0, 0 }, { 0, 0, 0 }, round and c.size("r", "r", d.r) or c.size("a", "a", d.a), "S", 0.5, 0.45 * w + 0.1)
  s:path({ { -1.4 * w - 0.2, 0, 0 }, { -1.4 * w - 0.2, 0, d.h } }, "width=0.5", "<->")
  s:side({ -1.4 * w - 0.2, 0, 0 }, { -1.4 * w - 0.2, 0, d.h }, c.size("h", "h", d.h), "W")
  s:keep({ x + 1.4 * w, 0, d.h })
  s:next()
  local sum = 0
  for i = 1, n do
    local k = (n - i + (inner and 0 or 1)) / n
    if k > 0 then
      sum = sum + k * k / n
      local z = (i - 1) * d.h / n
      if round then s:solid("cylinder", "r=" .. n4(k * w), "h=" .. n4(d.h / n), sh(x, 0, z), "fill=" .. c["other fill"])
      else s:solid("prism", "n=4", "a=" .. n4(k * d.a), "h=" .. n4(d.h / n), turn(c), sh(x, 0, z), "fill=" .. c["other fill"]) end
    end
  end
  local G = round and "\\pi r^2" or "a^2"
  local g = round and pi * d.r ^ 2 or d.a ^ 2
  s:label({ x, -w, 0 }, c.text("n", "$n=" .. n .. "$"), "S", 0.25)
  c.row("V_n", G .. "h\\cdot\\dfrac{1^2+2^2+\\dots+" .. (inner and "(n-1)" or "n") .. "^2}{n^3}", "Vn", sum * g * d.h, 3)
  c.row("V", "\\lim\\limits_{n\\to\\infty}V_n=\\tfrac13" .. G .. "\\,h", "V", g * d.h / 3, 3)
end end
volume.pyramid, volume.cone = steps(false), steps(true)
-- Stuempfe durch Ergaenzen
local function frustum(round) return function(c, q, O)
  local d = positive(O, round and { r1 = 1.4, r2 = 0.7, h = 1.6 } or { a1 = 2.4, a2 = 1.2, h = 1.6 })
  local w1, w2 = d.r1 or d.a1 / 2, d.r2 or d.a2 / 2
  if w2 >= w1 then fail("Die Deckflaeche muss kleiner als die Grundflaeche sein") end
  local x = d.h * w2 / (w1 - w2)
  local s = c.scene(FRONT)
  local ghost = { "opacity=" .. n4(c.opacity or 0.35), "fill=" .. c["other fill"] }
  if round then s:solid("frustum", "r1=" .. n4(d.r1), "r2=" .. n4(d.r2), "h=" .. n4(d.h), "fill=" .. c.fill)
  else s:solid("truncated pyramid", "n=4", "a1=" .. n4(d.a1), "a2=" .. n4(d.a2), "h=" .. n4(d.h), turn(c), "fill=" .. c.fill) end
  local L = -1.4 * w1 - 0.3
  s:path({ { L, 0, 0 }, { L, 0, d.h } }, "width=0.5", "<->") s:side({ L, 0, 0 }, { L, 0, d.h }, c.size("h", "h", d.h), "W")
  if round then
    s:side({ 0, -w1, 0 }, { 0, -w1, 0 }, c.size("r1", "r_1", d.r1), "S") s:side({ w2, 0, d.h }, { w2, 0, d.h }, c.size("r2", "r_2", d.r2), "E", 0.5, 0.15)
  else
    local A, B = turned(c, { -w1, -w1, 0 }), turned(c, { w1, -w1, 0 })
    s:side(A, B, c.size("a1", "a_1", d.a1), "S")
    A, B = turned(c, { -w2, -w2, d.h }), turned(c, { w2, -w2, d.h })
    s:side(A, B, c.size("a2", "a_2", d.a2), "E", 1, 0.15)
  end
  s:keep({ 0, 0, d.h + x })
  s:next()
  if round then s:solid("cone", "r=" .. n4(d.r2), "h=" .. n4(x), sh(0, 0, d.h), table.unpack(ghost))
  else s:solid("pyramid", "n=4", "a=" .. n4(d.a2), "h=" .. n4(x), turn(c), sh(0, 0, d.h), table.unpack(ghost)) end
  s:path({ { L, 0, d.h }, { L, 0, d.h + x } }, "width=0.5", "<->") s:side({ L, 0, d.h }, { L, 0, d.h + x }, c.size("x", "x", x), "W")
  s:point("S", { 0, 0, d.h + x }, "N")
  local p, r = round and "\\pi " or "", round and "r" or "a"
  local k = round and pi or 1
  local a1, a2 = d.r1 or d.a1, d.r2 or d.a2
  c.row("\\dfrac{x}{x+h}", "\\dfrac{" .. r .. "_2}{" .. r .. "_1}\\ \\Rightarrow\\ x=\\dfrac{" .. r .. "_2\\,h}{" .. r .. "_1-" .. r .. "_2}", "x", x)
  c.row("V", ("\\tfrac13 %s%s_1^2(x+h)-\\tfrac13 %s%s_2^2\\,x=\\tfrac13 %sh\\left(%s_1^2+%s_1%s_2+%s_2^2\\right)"):format(p, r, p, r, p, r, r, r, r), "V", k * d.h / 3 * (a1 ^ 2 + a1 * a2 + a2 ^ 2), 3)
end end
volume["truncated pyramid"], volume.frustum = frustum(false), frustum(true)
command("volumeproof", "a;h;r;n;steps;gap;a1;a2;r1;r2", function(c, kind, q, O) choose(volume, kind, "Figur")(c, q, O) end)

--------------------------------------------------------------------------------
-- Kugel
--------------------------------------------------------------------------------
local sphere = {}
sphere.ratio = function(c, q, O)
  local r = positive(O, { r = 1 }).r
  local s = c.scene("{-90}{14}")
  local x = 2 * r + 0.9
  s:solid("cone", "r=" .. n4(r), "h=" .. n4(2 * r), "fill=" .. c.fill)
  s:solid("sphere", "r=" .. n4(r), sh(x, 0, r), "fill=" .. c["other fill"])
  s:solid("cylinder", "r=" .. n4(r), "h=" .. n4(2 * r), sh(2 * x), "fill=" .. (O["section fill"] and c["section fill"] or "green!45!black!35!white"))
  local L = -r - 0.35
  s:path({ { L, 0, 0 }, { L, 0, 2 * r } }, "width=0.5", "<->") s:side({ L, 0, 0 }, { L, 0, 2 * r }, c.size("h", "2r", 2 * r), "W")
  for i, f in ipairs({ "\\tfrac23", "\\tfrac43", "2" }) do
    s:label({ (i - 1) * x, -r, 0 }, c.text("V" .. i, "$" .. f .. "\\pi r^3$"), "S", 0.25)
  end
  c.say("$V_{\\text{Kegel}}:V_{\\text{Kugel}}:V_{\\text{Zylinder}}=1:2:3$", "$V_{\\text{cone}}:V_{\\text{sphere}}:V_{\\text{cylinder}}=1:2:3$")
  c.row(c.word("V_{\\text{Kugel}}", "V_{\\text{sphere}}"), "\\tfrac43\\pi r^3", "V", 4 / 3 * pi * r ^ 3, 3)
end
-- Oberflaeche: Kugel aus schmalen Pyramiden mit der Spitze im Mittelpunkt
sphere.pyramids = function(c, q, O)
  local r = positive(O, { r = 1.8 }).r
  local n = floor(num(O.n, 3))
  if n < 1 or n > 12 then fail("n: 1 bis 12 Pyramiden") end
  local s = c.scene("{-90}{18}")
  s:solid("sphere", "r=" .. n4(r), "fill=" .. c.fill, alpha(c, 0.25))
  s:next()
  local dl, db, l0 = min(28, 110 / n), 26, -58
  local function at(l, b) return P3({ r * cos(b) * cos(l), r * cos(b) * sin(l), r * sin(b) }) end
  for i = 1, n do
    local l, b = l0 + (i - (n + 1) / 2) * dl, 12
    s:solid("custom", "vertices={(0,0,0)," .. table.concat({ at(l - dl / 2, b), at(l + dl / 2, b), at(l + dl / 2, b + db), at(l - dl / 2, b + db) }, ",") .. "}",
      "faces={{1,2,3},{1,3,4},{1,4,5},{1,5,2},{2,3,4,5}}", "fill=" .. c["other fill"])
  end
  s:point("M", { 0, 0, 0 }, "W", true)
  local l = l0 - n / 2 * dl
  s:side({ 0, 0, 0 }, { r * cos(12) * cos(l), r * cos(12) * sin(l), r * sin(12) }, c.size("r", "r", r), "S")
  c.row("V", "\\tfrac13 G_1 r+\\tfrac13 G_2 r+\\dots=\\tfrac13\\,O\\cdot r", nil)
  c.row("O", "\\dfrac{3V}{r}=\\dfrac{3\\cdot\\frac43\\pi r^3}{r}=4\\pi r^2", "O", 4 * pi * r * r, 2)
end
-- Kugelzone und Zylinderstreifen gleicher Hoehe sind gleich gross (Archimedes)
sphere.zone = function(c, q, O)
  local r = positive(O, { r = 1.5 }).r
  local z1, z2 = num(O.z1, 0.3 * r), num(O.z2, 0.7 * r)
  if not (z1 > -r and z1 < z2 and z2 < r) then fail("Es muss -r < z1 < z2 < r gelten") end
  local s = c.scene("{-90}{14}")
  local x = 2 * r + 1.4
  local function band(a, b, fill, ...)
    s:solid("revolution", ("r={sqrt(max(0,%s-z*z))}"):format(n4(r * r)), ("z range={%s,%s}"):format(n4(a), n4(b)), "m=8", "open", "fill=" .. fill, "inner fill=" .. fill)
    s:solid("cylinder", "r=" .. n4(r), "h=" .. n4(b - a), "open", sh(x, 0, a), "fill=" .. fill, "inner fill=" .. fill)
  end
  band(-r, z1, c.fill) band(z1, z2, c["section fill"]) band(z2, r, c.fill)
  local X = (r + x - r) / 2
  s:path({ { X, 0, z1 }, { X, 0, z2 } }, "width=0.5", "<->") s:side({ X, 0, z1 }, { X, 0, z2 }, c.size("h", "h", z2 - z1), "E")
  s:path({ { x + r + 0.3, 0, -r }, { x + r + 0.3, 0, r } }, "width=0.5", "<->") s:side({ x + r + 0.3, 0, -r }, { x + r + 0.3, 0, r }, c.size("2r", "2r", 2 * r), "E")
  c.row(c.word("A_{\\text{Zone}}", "A_{\\text{zone}}"), "2\\pi r\\cdot h", "A", 2 * pi * r * (z2 - z1), 2)
  c.row("O", "2\\pi r\\cdot 2r=4\\pi r^2", "O", 4 * pi * r * r, 2)
end
command("sphereproof", "r;n;z1;z2;h", function(c, kind, q, O) choose(sphere, kind, "Figur")(c, q, O) end)

--------------------------------------------------------------------------------
-- Netze
--------------------------------------------------------------------------------
local function regular(n, a, M, w) -- regelmaessiges Vieleck, erste Seite zeigt in Richtung w
  local R, p = a / (2 * math.sin(pi / n)), {}
  for i = 0, n - 1 do local u = w - 180 / n + 360 / n * i p[i + 1] = { M[1] + R * cos(u), M[2] + R * sin(u) } end
  return p
end
-- offene gekruemmte Flaeche aus Streifen: rows ist eine Liste von Punktreihen
local function sheet(s, rows, ...)
  local v, f, m = {}, {}, #rows[1]
  for _, r in ipairs(rows) do for _, p in ipairs(r) do v[#v + 1] = P3(p) end end
  for i = 1, #rows - 1 do for j = 1, m - 1 do
    local a = (i - 1) * m + j
    f[#f + 1] = ("{%d,%d,%d,%d}"):format(a, a + 1, a + m + 1, a + m)
  end end
  s:solid("custom", "vertices={" .. table.concat(v, ",") .. "}", "faces={" .. table.concat(f, ",") .. "}", "orient=false", "crease=30", ...)
end
local function lid(s, F, e, d, r, fill) -- Kreisscheibe: Punkt F des Randes, Richtung e am Rand, d zur Mitte
  local v = {}
  for i = 0, 35 do v[i + 1] = add(F, add(mul(r * (1 + sin(10 * i)), d), mul(r * cos(10 * i), e))) end
  s:path(v, "cycle", "width=0.6", "fill=" .. fill, "fill opacity=1")
end
local nets = {}
nets.cuboid = { size = { a = 2, b = 1.2, c = 1.5 }, solid = function(c, s, d, t)
  s:solid("cuboid", "a=" .. n4(d.a), "b=" .. n4(d.b), "c=" .. n4(d.c), t > 0 and "unfold=" .. n4(t), "fill=" .. c.fill)
  if t > 0 then return end
  s:side({ 0, 0, 0 }, { d.a, 0, 0 }, c.size("a", "a", d.a), "S") s:side({ d.a, 0, 0 }, { d.a, d.b, 0 }, c.size("b", "b", d.b), "SE")
  s:side({ d.a, d.b, 0 }, { d.a, d.b, d.c }, c.size("c", "c", d.c), "E")
end, net = function(c, p, d)
  local x = 0
  for i, w in ipairs({ d.a, d.b, d.a, d.b }) do p:poly("euclid net side", { { x, 0 }, { x + w, 0 }, { x + w, d.c }, { x, d.c } }) x = x + w end
  p:poly("euclid net base", { { 0, 0 }, { d.a, 0 }, { d.a, -d.b }, { 0, -d.b } }) p:poly("euclid net base", { { 0, d.c }, { d.a, d.c }, { d.a, d.c + d.b }, { 0, d.c + d.b } })
  p:side({ 0, -d.b }, { d.a, -d.b }, c.size("a", "a", d.a), "S") p:side({ d.a, 0 }, { d.a + d.b, 0 }, c.size("b", "b", d.b), "S") p:side({ x, 0 }, { x, d.c }, c.size("c", "c", d.c), "E")
  c.row("O", "2(ab+ac+bc)", "O", 2 * (d.a * d.b + d.a * d.c + d.b * d.c), 2)
end }
nets.cube = { size = { a = 1.4 }, solid = function(c, s, d, t)
  s:solid("cube", "a=" .. n4(d.a), t > 0 and "unfold=" .. n4(t), "fill=" .. c.fill)
  if t == 0 then s:side({ 0, 0, 0 }, { d.a, 0, 0 }, c.size("a", "a", d.a), "S") end
end, net = function(c, p, d)
  local a = d.a
  for i = 0, 3 do p:poly("euclid net side", { { i * a, 0 }, { i * a + a, 0 }, { i * a + a, a }, { i * a, a } }) end
  p:poly("euclid net base", { { a, 0 }, { 2 * a, 0 }, { 2 * a, -a }, { a, -a } }) p:poly("euclid net base", { { a, a }, { 2 * a, a }, { 2 * a, 2 * a }, { a, 2 * a } })
  p:side({ a, -a }, { 2 * a, -a }, c.size("a", "a", a), "S")
  c.row("O", "6a^2", "O", 6 * a * a, 2)
end }
nets.prism = { size = { a = 1.2, h = 1.8 }, n = 3, solid = function(c, s, d, t)
  s:solid("prism", "n=" .. d.n, "a=" .. n4(d.a), "h=" .. n4(d.h), t > 0 and "unfold=" .. n4(t), "fill=" .. c.fill)
  if t > 0 then return end
  local A, B = regular(d.n, d.a, { 0, 0 }, -90)[1], regular(d.n, d.a, { 0, 0 }, -90)[2]
  s:side(A, B, c.size("a", "a", d.a), "S") s:side(B, { B[1], B[2], d.h }, c.size("h", "h", d.h), "E")
end, net = function(c, p, d)
  local a, m = d.a, math.ceil(d.n / 2)
  local k = a / (2 * math.tan(pi / d.n))
  for i = 0, d.n - 1 do p:poly("euclid net side", { { i * a, 0 }, { i * a + a, 0 }, { i * a + a, d.h }, { i * a, d.h } }) end
  p:poly("euclid net base", regular(d.n, a, { (m - 0.5) * a, -k }, 90)) p:poly("euclid net base", regular(d.n, a, { (m - 0.5) * a, d.h + k }, -90))
  p:side({ 0, 0 }, { a, 0 }, c.size("a", "a", a), "S") p:side({ 0, 0 }, { 0, d.h }, c.size("h", "h", d.h), "W")
  p:text_({ (m - 0.5) * a, -k }, c.text("G", "$G$")) p:text_({ (m - 0.5) * a, d.h / 2 }, c.text("M", "$M$"), "font=\\small, fill=white, inner sep=1.5pt")
  local G = d.n * a * k / 2
  c.row("M", "u\\cdot h=" .. d.n .. "\\,a\\cdot h", "M", d.n * a * d.h, 2) c.row("O", "2\\,G+M", "O", 2 * G + d.n * a * d.h, 2)
end }
nets.pyramid = { size = { a = 1.6, h = 1.8 }, n = 4, solid = function(c, s, d, t)
  s:solid("pyramid", "n=" .. d.n, "a=" .. n4(d.a), "h=" .. n4(d.h), t > 0 and "unfold=" .. n4(t), "fill=" .. c.fill, t == 0 and alpha(c, 0.75))
  if t > 0 then return end
  local A, B = regular(d.n, d.a, { 0, 0 }, -90)[1], regular(d.n, d.a, { 0, 0 }, -90)[2]
  local m, S = lerp(A, B, 0.5), { 0, 0, d.h }
  m[3] = 0
  s:side(A, B, c.size("a", "a", d.a), "S", 0.3)
  s:path({ m, S }, "color=" .. c.color) s:side(m, S, c.size("ha", "h_a", d.ha), "W", 0.35)
  s:path({ { 0, 0, 0 }, S }, "color=black!60", "hidden=dashed") s:side({ 0, 0, 0 }, S, c.size("h", "h", d.h), "E", 0.45)
end, prepare = function(d) d.k = d.a / (2 * math.tan(pi / d.n)) d.ha = sqrt(d.h ^ 2 + d.k ^ 2) end, net = function(c, p, d)
  local v = regular(d.n, d.a, { 0, 0 }, -90)
  p:poly("euclid net base", v)
  for i = 1, d.n do
    local w = -90 + 360 / d.n * (i - 1)
    p:poly("euclid net side", { v[i], v[i % d.n + 1], { (d.k + d.ha) * cos(w), (d.k + d.ha) * sin(w) } })
  end
  local A, B = { 0, -d.k }, { 0, -d.k - d.ha }
  p:line("euclid net line", A, B) p:side(A, B, c.size("ha", "h_a", d.ha), "E", 0.35) p:side(A, A, c.size("a", "a", d.a), "N")
  p:text_({ 0, 0.15 * d.k }, c.text("G", "$G$"))
  c.row("M", d.n .. "\\cdot\\tfrac12\\,a\\,h_a", "M", d.n * d.a * d.ha / 2, 2) c.row("O", "G+M", "O", d.n * d.a * (d.k + d.ha) / 2, 2)
end }
nets.cylinder = { size = { r = 0.8, h = 1.8 }, solid = function(c, s, d, t)
  if t == 0 then
    s:solid("cylinder", "r=" .. n4(d.r), "h=" .. n4(d.h), "fill=" .. c.fill)
    s:path({ { 0, 0, d.h }, { d.r, 0, d.h } }) s:side({ 0, 0, d.h }, { d.r, 0, d.h }, c.size("r", "r", d.r), "N") s:side({ d.r, 0, 0 }, { d.r, 0, d.h }, c.size("h", "h", d.h), "E")
    return
  end
  local r, rows = d.r, { {}, {} }
  for i = 0, 48 do
    local u = -pi * r + 2 * pi * r * i / 48
    local x, y = u, r
    if t < 0.999 then local R = r / (1 - t) x, y = R * math.sin(u / R), r - R * (1 - math.cos(u / R)) end
    rows[1][i + 1], rows[2][i + 1] = { x, y, 0 }, { x, y, d.h }
  end
  sheet(s, rows, "fill=" .. c.fill, "inner fill=" .. c.fill)
  local b = 90 * t
  lid(s, { 0, r, 0 }, { 1, 0, 0 }, { 0, -cos(b), -sin(b) }, r, c["other fill"])
  lid(s, { 0, r, d.h }, { 1, 0, 0 }, { 0, -cos(b), sin(b) }, r, c["other fill"])
end, net = function(c, p, d)
  local u = 2 * pi * d.r
  p:poly("euclid net side", { { 0, 0 }, { u, 0 }, { u, d.h }, { 0, d.h } }) p:disc("euclid net base", { u / 2, -d.r }, d.r) p:disc("euclid net base", { u / 2, d.h + d.r }, d.r)
  p:line("euclid net line", { u / 2, -d.r }, { u / 2 + d.r, -d.r }) p:side({ u / 2, -d.r }, { u / 2 + d.r, -d.r }, c.size("r", "r", d.r), "S")
  p:side({ 0, 0 }, { u, 0 }, c.size("u", "2\\pi r", u), "S", 0.15) p:side({ u, 0 }, { u, d.h }, c.size("h", "h", d.h), "E") p:text_({ u / 2, d.h / 2 }, c.text("M", "$M$"))
  c.row("M", "2\\pi r\\cdot h", "M", u * d.h, 2) c.row("O", "2\\pi r^2+2\\pi r h", "O", u * (d.r + d.h), 2)
end }
nets.cone = { size = { r = 0.9, h = 1.8 }, prepare = function(d) d.s = sqrt(d.r ^ 2 + d.h ^ 2) end, solid = function(c, s, d, t)
  if t == 0 then
    s:solid("cone", "r=" .. n4(d.r), "h=" .. n4(d.h), "fill=" .. c.fill, alpha(c, 0.75))
    s:path({ { 0, 0, 0 }, { 0, 0, d.h } }, "color=black!60", "hidden=dashed") s:side({ 0, 0, 0 }, { 0, 0, d.h }, c.size("h", "h", d.h), "W")
    s:path({ { 0, 0, 0 }, { d.r, 0, 0 } }, "color=black!60", "hidden=dashed") s:side({ 0, 0, 0 }, { d.r, 0, 0 }, c.size("r", "r", d.r), "S") s:side({ d.r, 0, 0 }, { 0, 0, d.h }, c.size("s", "s", d.s), "E")
    return
  end
  -- S Spitze; g Mantellinie hinten, m Senkrechte zur Tangentialebene nach innen, e waagerecht
  local sa, ca = d.r / d.s, d.h / d.s
  local S, g, m, e = { 0, 0, d.h }, { 0, sa, -ca }, { 0, -ca, -sa }, { 1, 0, 0 }
  local st = sa + (1 - sa) * min(t, 0.999)
  local ct = sqrt(1 - st * st)
  local axis = add(mul(ct, g), mul(st, m))
  local side = add(mul(st, g), mul(-ct, m))             -- von der Achse zur Mantellinie g
  local rows = { {}, {} }
  for i = 0, 48 do
    local w = (-pi + 2 * pi * i / 48) * sa / st
    local dir = add(mul(ct, axis), mul(st, add(mul(math.cos(w), side), mul(math.sin(w), e))))
    rows[1][i + 1], rows[2][i + 1] = add(S, mul(0.02 * d.s, dir)), add(S, mul(d.s, dir))
  end
  sheet(s, rows, "fill=" .. c.fill, "inner fill=" .. c.fill)
  local G = math.acos(-sa)                              -- Winkel von (0,-1,0) nach g
  local dd = add(mul(math.sin((1 - t) * G) / math.sin(G), { 0, -1, 0 }), mul(math.sin(t * G) / math.sin(G), g))
  lid(s, add(S, mul(d.s, g)), e, dd, d.r, c["other fill"])
end, net = function(c, p, d)
  local w = 360 * d.r / d.s
  p:add(("\\draw[euclid net side] (0,0) -- (%s:%s) arc[start angle=%s, delta angle=%s, radius=%s] -- cycle;"):format(n4(-90 - w / 2), n4(d.s), n4(-90 - w / 2), n4(w), n4(d.s)))
  p:disc("euclid net base", { 0, -d.s - d.r }, d.r)
  p:line("euclid net line", { 0, -d.s - d.r }, { d.r, -d.s - d.r }) p:side({ 0, -d.s - d.r }, { d.r, -d.s - d.r }, c.size("r", "r", d.r), "S")
  p:side({ 0, 0 }, { d.s * cos(-90 + w / 2), d.s * sin(-90 + w / 2) }, c.size("s", "s", d.s), w < 180 and "NE" or "N")
  local z = 0.35 * d.s
  p:add(("\\draw (%s:%s) arc[start angle=%s, delta angle=%s, radius=%s];"):format(n4(-90 - w / 2), n4(z), n4(-90 - w / 2), n4(w), n4(z)))
  p:side({ 0, -z }, { 0, -z }, c.size("phi", "\\varphi", w, "deg"), "N") p:text_({ 0, -0.7 * d.s }, c.text("M", "$M$"))
  c.row("\\varphi", "\\dfrac rs\\cdot 360^\\circ", "phi", w, "deg") c.row("M", "\\pi r s", "M", pi * d.r * d.s, 2) c.row("O", "\\pi r^2+\\pi r s", "O", pi * d.r * (d.r + d.s), 2)
end }
command("solidnet", "a;b;c;h;r;n;unfold;net;body", function(c, kind, q, O)
  local k = choose(nets, kind, "Koerper")
  local d = positive(O, k.size)
  if k.n then
    d.n = floor(num(O.n, k.n))
    if d.n < 3 or d.n > 12 then fail("n: 3 bis 12") end
  end
  if k.prepare then k.prepare(d) end
  local list = {}
  for _, t in ipairs(K.splittop(K.stripbraces(tostring(O.unfold == nil and "0" or O.unfold)))) do
    t = num(trim(t), 0)
    if t < 0 or t > 1 then fail("unfold: 0 (zu) bis 1 (flach)") end
    list[#list + 1] = t
  end
  c.plain = K.bool(O.net, true)
  if K.bool(O.body, true) then for _, t in ipairs(list) do k.solid(c, c.scene(k.size.a and "{-65}{22}" or "{-90}{22}"), d, t) end end
  if K.bool(O.net, true) then
    c.plain = false
    local p = c.flat()
    p.step = #c.pics > 1 and 2 or 1
    k.net(c, p, d)
  end
end)

--------------------------------------------------------------------------------
-- Strecken und Winkel im Koerper: Stuetzdreieck FAS mit rechtem Winkel bei F
--------------------------------------------------------------------------------
-- legs: waagerechte Kathete, senkrechte Kathete, Hypotenuse { Schluessel, Zeichen }
local support = {}
support.diagonal = { size = { a = 3, b = 2, c = 1.8 }, make = function(c, s, d)
  s:solid("cuboid", "a=" .. n4(d.a), "b=" .. n4(d.b), "c=" .. n4(d.c), "fill=" .. c.fill, alpha(c, 0.35))
  s:side({ 0, 0, 0 }, { d.a, 0, 0 }, c.size("a", "a", d.a), "S") s:side({ d.a, 0, 0 }, { d.a, d.b, 0 }, c.size("b", "b", d.b), "SE")
  local p = sqrt(d.a ^ 2 + d.b ^ 2)
  c.row("d^2", "a^2+b^2", "d", p) c.rows[#c.rows] = c.find.d or c.values and "$d=\\sqrt{a^2+b^2}" .. c.rows[#c.rows]:sub(#"$d^2=a^2+b^2" + 1) or c.rows[#c.rows]
  return { "A", { 0, 0, 0 }, "SW" }, { "C", { d.a, d.b, 0 }, "E" }, { "G", { d.a, d.b, d.c }, "NE" }, { "d", "d" }, { "c", "c" }, { "e", "e" }
end }
local function pyramid(edge) return function(c, s, d)
  s:solid("pyramid", "n=4", "a=" .. n4(d.a), "h=" .. n4(d.h), "fill=" .. c.fill, alpha(c, 0.35))
  local u = d.a / 2
  s:side({ -u, -u, 0 }, { u, -u, 0 }, c.size("a", "a", d.a), "S")
  if edge then return { "C", { u, u, 0 }, "E" }, { "F", { 0, 0, 0 }, "SW" }, { "S", { 0, 0, d.h }, "N" }, { "d", "\\tfrac d2" }, { "h", "h" }, { "s", "s" } end
  return { "M", { u, 0, 0 }, "SE" }, { "F", { 0, 0, 0 }, "SW" }, { "S", { 0, 0, d.h }, "N" }, { "p", "\\tfrac a2" }, { "h", "h" }, { "ha", "h_a" }
end end
support.slant = { size = { a = 2.6, h = 2.6 }, make = pyramid(false) }
support.edge = { size = { a = 2.6, h = 2.6 }, make = pyramid(true) }
support.cone = { size = { r = 1.4, h = 2.4 }, view = "{-90}{18}", make = function(c, s, d)
  s:solid("cone", "r=" .. n4(d.r), "h=" .. n4(d.h), "fill=" .. c.fill, alpha(c, 0.35))
  return { "A", { d.r, 0, 0 }, "E" }, { "M", { 0, 0, 0 }, "SW" }, { "S", { 0, 0, d.h }, "N" }, { "r", "r" }, { "h", "h" }, { "s", "s" }
end }
command("supporttriangle", "a;b;c;h;r;angle;triangle", function(c, kind, q, O)
  local k = choose(support, kind, "Dreieck")
  local d = positive(O, k.size)
  c.plain = K.bool(O.triangle, true)
  local given = c.plain and c.values                     -- a, b und r stehen nur am Koerper
  local s = c.scene(k.view or "{-65}{20}")
  local A, F, S, p, h, e = k.make(c, s, d)
  local lp = sqrt((A[2][1] - F[2][1]) ^ 2 + (A[2][2] - F[2][2]) ^ 2)
  local lh = S[2][3]
  local le, w = sqrt(lp ^ 2 + lh ^ 2), deg(math.atan(lh, lp))
  s:keep(A[2], S[2])
  s:next()
  s:path({ A[2], F[2], S[2] }, "cycle", "color=" .. c.color, "width=1", "fill=" .. c["section fill"], "fill opacity=0.45")
  s:add("\\solidRightAngle[size=0.2]{" .. P3(A[2]) .. "}{" .. P3(F[2]) .. "}{" .. P3(S[2]) .. "}")
  for _, v in ipairs({ A, F, S }) do s:point(v[1], v[2], v[3]) end
  local left = kind == "diagonal"
  s:side(A[2], F[2], c.size(p[1], p[2], lp), "S") s:side(F[2], S[2], c.size(h[1], h[2], lh), left and "E" or "W") s:side(A[2], S[2], c.size(e[1], e[2], le), left and "NW" or "NE")
  local angle = K.bool(O.angle, true) and c.size("alpha", "\\alpha", w, "deg")
  if K.bool(O.triangle, true) then -- wahre Groesse
    local f = c.flat()
    f.step = 3
    c.plain = false
    local a, b, t = { left and 0 or lp, 0 }, { left and lp or 0, 0 }, { left and lp or 0, lh }
    f:poly("euclid true triangle", { a, b, t })
    local z = left and -0.22 or 0.22
    f:add(("\\draw[euclid angle] %s -- %s -- %s;"):format(P2({ b[1] + z, 0 }), P2({ b[1] + z, 0.22 }), P2({ b[1], 0.22 })))
    if angle then
      local r = min(0.6, 0.35 * lp + 0.1)
      f:add(("\\draw[euclid angle] %s arc[start angle=%s, delta angle=%s, radius=%s];"):format(P2({ a[1] + (left and r or -r), 0 }), left and 0 or 180, n4(left and w or -w), n4(r)))
      f:side({ a[1] + (left and 1 or -1) * (r + 0.05) * cos(w / 2), (r + 0.05) * sin(w / 2) }, { 0, 0 }, angle, left and "E" or "W", 0)
    end
    f:side(a, b, c.size(p[1], p[2], lp), "S", 0.5, (c.values or c.find[p[1]]) and lp < 2.4 and 0.35 or nil) f:side(b, t, c.size(h[1], h[2], lh), left and "E" or "W") f:side(a, t, c.size(e[1], e[2], le), left and "NW" or "NE")
    f:point(A[1], a, left and "SW" or "SE") f:point(F[1], b, left and "SE" or "SW") f:point(S[1], t, "N")
  elseif angle then
    local u = lerp(A[2], F[2], min(0.6 / lp, 0.4))
    local v = lerp(A[2], S[2], min(0.6 / le, 0.4))
    s:label(lerp(u, v, 0.5), angle, "center")
  end
  if given and kind ~= "cone" then
    local t = { "a=" .. E.length(q, d.a) }
    if d.b then t[2] = "b=" .. E.length(q, d.b) end
    table.insert(c.rows, 1, "$" .. table.concat(t, ",\\quad ") .. "$")
  end
  local ps = p[2]:gsub("\\tfrac", "\\dfrac")
  if kind == "edge" then c.row("d", "a\\sqrt2", nil) end
  local root = kind == "diagonal" and "\\sqrt{d^2+c^2}=\\sqrt{a^2+b^2+c^2}" or "\\sqrt{" .. h[2] .. "^2+" .. (p[2]:find("frac") and "\\left(" .. ps .. "\\right)" or ps) .. "^2}"
  c.row(e[2], root, e[1], le)
  c.row("\\tan\\alpha", p[2]:find("frac") and "\\dfrac{2" .. h[2] .. "}{" .. (kind == "edge" and "d" or "a") .. "}" or "\\dfrac{" .. h[2] .. "}{" .. p[2] .. "}", nil)
  if c.values or c.find.alpha then
    c.rows[#c.rows] = c.rows[#c.rows]:sub(1, -2) .. (c.find.alpha and not q.solutions and ",\\quad\\alpha={?}$" or ",\\quad\\alpha\\approx " .. (c.find.alpha and "\\textcolor{red!75!black}{" .. E.degrees(q, w) .. "}" or E.degrees(q, w)) .. "$")
  end
end)

--------------------------------------------------------------------------------
-- Eulerscher Polyedersatz, platonische Koerper, Dualitaet
--------------------------------------------------------------------------------
local poly = {   -- Ecken, Kanten, Flaechen, Name, dualer Koerper, Massstab des dualen, Kante
  tetrahedron = { 4, 6, 4, "Tetraeder", "tetrahedron", "tetrahedron", 1 / 3, 2 },
  cube = { 8, 12, 6, "Würfel", "cube", "octahedron", 1 / 2, 1.5 },
  octahedron = { 6, 12, 8, "Oktaeder", "octahedron", "cube", 2 / 3, 1.7 },
  dodecahedron = { 20, 30, 12, "Dodekaeder", "dodecahedron", "icosahedron", 0.7236, 0.85 },
  icosahedron = { 12, 30, 20, "Ikosaeder", "icosahedron", "dodecahedron", 0.8727, 1.2 },
  cuboid = { 8, 12, 6, "Quader", "cuboid" },
  prism = { 2, 3, 1, "Prisma", "prism", n = 6, plus = { 0, 0, 2 } },
  pyramid = { 1, 2, 1, "Pyramide", "pyramid", n = 4, plus = { 1, 0, 1 } },
  antiprism = { 2, 4, 2, "Antiprisma", "antiprism", n = 5, plus = { 0, 0, 2 } },
  bipyramid = { 1, 3, 2, "Doppelpyramide", "bipyramid", n = 5, plus = { 2, 0, 0 } },
  cuboctahedron = { 12, 24, 14, "Kuboktaeder", "cuboctahedron", nil, nil, 1.1 },
  ["truncated icosahedron"] = { 60, 90, 32, "Ikosaederstumpf", "truncated icosahedron", nil, nil, 0.5 },
}
local platonic = { "tetrahedron", "cube", "octahedron", "dodecahedron", "icosahedron" }
local function kinds(arg)
  if arg == "" or arg == "platonic" then return platonic end
  local t = {}
  for _, k in ipairs(K.splittop(K.stripbraces(arg))) do t[#t + 1] = trim(k) end
  return t
end
command("polyhedra", "n;columns", function(c, arg, q, O)
  local list = kinds(arg)
  c.columns = floor(num(O.columns, min(#list, 5)))
  if c.columns < 1 then fail("columns muss positiv sein") end
  local sym = q.lang == "de" and { "E", "K", "F" } or { "V", "E", "F" }
  local cap = {}
  for i = 1, 5 do cap[i] = {} end
  local shown = {}
  for i, k in ipairs(list) do
    local p = choose(poly, k, "Koerper")
    local s = c.scene("{-65}{20}")
    local n = p.n and floor(num(O.n, p.n))
    s:solid(k, n and "n=" .. n, p[8] and "a=" .. n4(p[8]), "fill=" .. c.fill, alpha(c, 0.8))
    local t = c.text("name", c.word(p[4], p[5]))
    if t then shown[1] = true cap[1][i] = "\\small " .. E.take(t) end
    local v = {}
    for j = 1, 3 do
      v[j] = n and p[j] * n + p.plus[j] or p[j]
      local val = c.find[sym[j]] and (q.solutions and "\\textcolor{red!75!black}{" .. v[j] .. "}" or "{?}") or v[j]
      local u = c.text(sym[j], "$" .. sym[j] .. "$")
      if u then shown[j + 1] = true cap[j + 1][i] = "\\small " .. E.equals(E.take(u), tostring(val)) end
      v[j] = val
    end
    if K.bool(O.statement, false) then
      shown[5] = true
      cap[5][i] = ("\\small $%s-%s+%s=2$"):format(v[1], v[2], v[3])
    end
  end
  for j = 1, 5 do if shown[j] then c.caption[#c.caption + 1] = cap[j] end end
  c.row(sym[1] .. "-" .. sym[2] .. "+" .. sym[3], "2")
end)
-- Vielecke um eine Ecke: warum es nur fuenf platonische Koerper gibt
local corner = { ["3x3"] = "tetrahedron", ["3x4"] = "octahedron", ["3x5"] = "icosahedron", ["4x3"] = "cube", ["5x3"] = "dodecahedron" }
command("vertexangles", "a;solids;columns", function(c, arg, q, O)
  if arg == "" or arg == "platonic" then arg = "3x3,3x4,3x5,4x3,5x3" elseif arg == "all" then arg = "3x3,3x4,3x5,3x6,4x3,4x4,5x3,6x3" end
  local a = positive(O, { a = 0.8 }).a
  local list = {}
  for _, s in ipairs(K.splittop(K.stripbraces(arg))) do
    local p, k = trim(s):match("^(%d+)x(%d+)$")
    p, k = tonumber(p), tonumber(k)
    if not p or p < 3 or p > 12 or k < 3 or k > 12 then fail("Ecke " .. s .. ": erwartet wird etwa 3x5 (fuenf Dreiecke)") end
    list[#list + 1] = { p, k, trim(s) }
  end
  c.columns = floor(num(O.columns, min(#list, 5)))
  if c.columns < 1 then fail("columns muss positiv sein") end
  local sum, name, solids = {}, {}, K.bool(O.solids, false)
  for i, l in ipairs(list) do
    local p, k = l[1], l[2]
    local w = 180 - 360 / p
    local gap = 360 - k * w
    local f = c.flat()
    for j = 0, k - 1 do
      local dir, at, v = -90 + gap / 2 + j * w, { 0, 0 }, {}
      for m = 1, p do
        v[m] = at
        at = { at[1] + a * cos(dir), at[2] + a * sin(dir) }
        dir = dir + 360 / p
      end
      f:poly((j % 2 == 0 and "euclid net side" or "euclid net base") .. (gap < -1e-6 and ", fill opacity=0.5" or ""), v)
    end
    f:add("\\fill (0,0) circle[radius=1.4pt];")
    if gap > 1e-6 then
      local r = 0.45 * a
      f:add(("\\draw[euclid find, line width=0.8pt] (%s:%s) arc[start angle=%s, delta angle=%s, radius=%s];"):format(n4(-90 - gap / 2), n4(r), n4(-90 - gap / 2), n4(gap), n4(r)))
    end
    local t = c.text("sum", "$" .. k .. "\\cdot " .. E.degrees(q, w) .. "=" .. E.degrees(q, k * w) .. (gap < -1e-6 and ">360^\\circ" or "") .. "$")
    sum[i] = t and "\\footnotesize " .. E.take(t) or ""
    local s = corner[l[3]]
    t = c.text("name", s and c.word(poly[s][4], poly[s][5]) or abs(gap) < 1e-6 and c.word("eben", "flat") or c.word("unmöglich", "impossible"))
    name[i] = t and "\\small " .. E.take(t) or ""
  end
  c.caption = { sum, name }
  if solids then
    if #list > c.columns then fail("solids geht nur mit einer Zeile, columns=" .. #list) end
    local pics = {}
    for i, l in ipairs(list) do
      local s = corner[l[3]]
      if s then c.scene("{-65}{20}"):solid(s, "a=" .. n4(poly[s][8] * 0.75), "fill=" .. c.fill, alpha(c, 0.8)) else c.flat() end
    end
    -- erst die Koerper mit leerer Beschriftung, dann die Ecken: Zeile fuer Zeile
    for i = 1, #list do pics[i], pics[i + #list] = c.pics[i + #list], c.pics[i] end
    c.pics = pics
    for _, r in ipairs(c.caption) do for i = #list, 1, -1 do r[i + #list], r[i] = r[i], "" end end
  end
  c.say("An jeder Ecke stoßen mindestens drei Flächen zusammen,", "At least three faces meet at every vertex,")
  c.say("ihre Winkel ergeben zusammen weniger als $360^\\circ$.", "and their angles add up to less than $360^\\circ$.")
end)
command("dualsolid", "a;points", function(c, kind, q, O)
  local p = poly[kind]
  if not p or not p[6] then fail("Koerper " .. kind .. ": erwartet wird ein platonischer Koerper (" .. table.concat(platonic, ", ") .. ")") end
  local a = positive(O, { a = p[8] * 1.6 }).a
  local s = c.scene("{-70}{18}")
  s:solid(kind, "a=" .. n4(a), "center", "fill=" .. c.fill, alpha(c, 0.25))
  s:next()
  s:solid(kind, "a=" .. n4(a), "center", "dual", "dual scale=" .. n4(p[7]), "fill=" .. c["other fill"], K.bool(O.points, true) and "dots")
  local d = poly[p[6]]
  c.row(c.word("\\text{" .. p[4] .. "}", "\\text{" .. p[5] .. "}"), nil)
  c.rows[#c.rows] = c.word(("%s: $E=%d$, $K=%d$, $F=%d$"):format(p[4], p[1], p[2], p[3]), ("%s: $V=%d$, $E=%d$, $F=%d$"):format(p[5], p[1], p[2], p[3]))
  c.say(("dual: %s: $E=%d$, $K=%d$, $F=%d$"):format(d[4], d[1], d[2], d[3]), ("dual: %s: $V=%d$, $E=%d$, $F=%d$"):format(d[5], d[1], d[2], d[3]))
end)

--------------------------------------------------------------------------------
-- Guldinsche Regeln: Profil dreht sich um die z-Achse
--------------------------------------------------------------------------------
-- profile(d): Flaeche, Schwerpunktabstand, Hoehe des Schwerpunkts, Laenge, Abstand, Hoehe; Punkte des Profils
local guldin = {}
local function arcpoints(M, r, a, b, n)
  local t = {}
  for i = 0, n do local w = a + (b - a) * i / n t[#t + 1] = { M[1] + r * cos(w), M[2] + r * sin(w) } end
  return t
end
guldin.torus = { size = { R = 1.7, r = 0.6 }, make = function(d)
  if d.r > d.R then fail("r darf nicht groesser als R sein") end
  return "torus", "R=" .. n4(d.R) .. ", r=" .. n4(d.r), { pi * d.r ^ 2, d.R, 0 }, { 2 * pi * d.r, d.R, 0 }, arcpoints({ d.R, 0 }, d.r, 0, 350, 35), nil, "\\pi r^2", "2\\pi r", "2\\pi^2 r^2R", "4\\pi^2 rR"
end }
guldin.ring = { size = { R = 1.9, r = 1, h = 1.1 }, make = function(d)
  if d.r >= d.R then fail("r muss kleiner als R sein") end
  local b = d.R - d.r
  return "tube", "R=" .. n4(d.R) .. ", r=" .. n4(d.r) .. ", h=" .. n4(d.h), { b * d.h, (d.R + d.r) / 2, d.h / 2 }, { 2 * (b + d.h), (d.R + d.r) / 2, d.h / 2 },
    { { d.r, 0 }, { d.R, 0 }, { d.R, d.h }, { d.r, d.h } }, nil, "(R-r)h", "2(R-r+h)", "\\pi(R^2-r^2)h", "2\\pi(R+r)(R-r+h)"
end }
guldin.cylinder = { size = { r = 1.4, h = 1.8 }, make = function(d)
  return "cylinder", "r=" .. n4(d.r) .. ", h=" .. n4(d.h), { d.r * d.h, d.r / 2, d.h / 2 }, { d.h, d.r, d.h / 2 }, { { 0, 0 }, { d.r, 0 }, { d.r, d.h }, { 0, d.h } }, { { d.r, 0 }, { d.r, d.h } }, "rh", "h", "\\pi r^2h", "2\\pi rh"
end }
guldin.cone = { size = { r = 1.4, h = 2.1 }, make = function(d)
  return "cone", "r=" .. n4(d.r) .. ", h=" .. n4(d.h), { d.r * d.h / 2, d.r / 3, d.h / 3 }, { sqrt(d.r ^ 2 + d.h ^ 2), d.r / 2, d.h / 2 }, { { 0, 0 }, { d.r, 0 }, { 0, d.h } }, { { d.r, 0 }, { 0, d.h } }, "\\tfrac12rh", "s", "\\tfrac13\\pi r^2h", "\\pi rs"
end }
guldin.sphere = { size = { r = 1.5 }, make = function(d)
  local p = arcpoints({ 0, 0 }, d.r, -90, 90, 36)
  return "sphere", "r=" .. n4(d.r), { pi * d.r ^ 2 / 2, 4 * d.r / (3 * pi), 0 }, { pi * d.r, 2 * d.r / pi, 0 }, p, p, "\\tfrac12\\pi r^2", "\\pi r", "\\tfrac43\\pi r^3", "4\\pi r^2"
end }
command("guldin", "R;r;h;rule", function(c, kind, q, O)
  local k = choose(guldin, kind, "Drehkoerper")
  local d = positive(O, k.size)
  local surface = O.rule == "surface"
  if O.rule and O.rule ~= "surface" and O.rule ~= "volume" then fail("rule: volume oder surface") end
  local solid, size, F, L, prof, line, fF, fL, fV, fO = k.make(d)
  local s = c.scene("{-90}{24}")
  local G = surface and L or F
  local lo, hi, w = math.huge, -math.huge, 0
  local pts = {}
  for i, p in ipairs(surface and line or prof) do pts[i] = { p[1], -0.01, p[2] } end
  for _, p in ipairs(prof) do lo, hi, w = min(lo, p[2]), max(hi, p[2]), max(w, p[1]) end
  s:solid(solid, "name=K", size, "fill=" .. c.fill, "inner fill=" .. c.fill)
  s:add("\\solidCut" .. opts("keep=above", "section fill=" .. c.fill .. "!60!white", "section edge color=black", "section width=0.6") .. "{K}{(0,0,0),(0,1,0)}")
  if surface and line then s:path(pts, "color=" .. c.color, "width=1.6")
  else s:path(pts, "cycle", "color=" .. c.color, "width=" .. (surface and "1.6" or "0.8"), not surface and "fill=" .. c["section fill"], not surface and "fill opacity=0.9") end
  s:path({ { 0, -0.01, lo - 0.4 }, { 0, -0.01, hi + 0.6 } }, "color=darkgray", "width=0.6", "style=dash dot", "arrow")
  s:next()
  s:circle({ 0, 0, G[3] }, G[2], { 0, 0, 1 }, "color=" .. c.color, "width=0.9")
  local S = { G[2], -0.02, G[3] }
  s:path({ { 0, -0.02, G[3] }, S }, "width=0.6", "<->") s:side({ 0, 0, G[3] }, S, c.size("d", "d", G[2]), "N")
  s:point("S", S, "E", true)
  s:label({ w, 0, hi }, surface and c.size("L", "\\ell", G[1]) or c.size("F", "F", G[1], 2), "NE")
  if surface then
    c.row(line and kind ~= "sphere" and "M" or "O", "\\ell\\cdot 2\\pi d=" .. fL .. "\\cdot 2\\pi\\cdot d=" .. fO, "O", G[1] * 2 * pi * G[2], 2)
  else c.row("V", "F\\cdot 2\\pi d=" .. fF .. "\\cdot 2\\pi\\cdot d=" .. fV, "V", G[1] * 2 * pi * G[2], 3) end
end)

--------------------------------------------------------------------------------
-- Dandelin-Kugeln: hhgym-conics
--------------------------------------------------------------------------------
local dandelin = {
  ellipse = { 24, 27, 2.6, 235, nil, "{205}{16}" }, parabola = { 30, 60, 2.2, 0.9, 4.6, "{205}{16}" }, hyperbola = { 40, 70, 1.8, 40, 3.2, "{205}{16}" } }
command("dandelin", "angle;tilt;height;point;cone height;section;directrices", function(c, kind, q, O)
  local k = choose(dandelin, kind, "Kegelschnitt")
  local w, h = num(O.angle, k[1]), num(O.height, k[3])
  local t = num(O.tilt, kind == "parabola" and 90 - w or k[2])
  local is = abs(t - (90 - w)) < 1e-6 and "parabola" or t < 90 - w and "ellipse" or "hyperbola"
  if is ~= kind then fail(kind .. ": tilt muss " .. (kind == "ellipse" and "kleiner als " or kind == "hyperbola" and "groesser als " or "gleich ") .. short(90 - w, 2) .. " sein") end
  local cone = O["cone height"] or k[5]
  local mode = E.labelmode(O)
  local base = "angle=" .. n4(w) .. ", tilt=" .. n4(t) .. ", height=" .. n4(h) .. (cone and ", cone height=" .. n4(num(cone, 4)) or "") .. (K.bool(O.directrices, false) and ", directrices" or "") .. (mode == "none" and ", labels=false" or "")
  local scale = num(O.scale, 1) * 0.95
  local s = c.raw("\\begin{tikzpicture}[" .. BASE .. "]", "\\end{tikzpicture}")
  s:add("\\begin{quadricscene}[view=" .. (O.view and tostring(O.view) or k[6]) .. ", scale=" .. n4(scale) .. "]")
  s:add("  \\dandelin[" .. base .. ", point=" .. n4(num(O.point, k[4])) .. "]") s:add("\\end{quadricscene}")
  if K.bool(O.section, false) then
    s = c.raw("\\begin{tikzpicture}[" .. BASE .. ", scale=" .. n4(0.8 * num(O.scale, 1)) .. "]", "\\end{tikzpicture}")
    s:add("\\dandelinsection[" .. base .. ", name=E]")
  end
  local function v(x) return c.values and "\\approx\\conicValue[precision=" .. floor(q.digits) .. (q.lang == "de" and ", use comma" or "") .. "]{D}{" .. x .. "}" or "" end
  if kind == "ellipse" then
    c.row("|PF_1|+|PF_2|", "|PQ_1|+|PQ_2|=|Q_1Q_2|" .. v("sum"))
  elseif kind == "hyperbola" then c.row("\\bigl||PF_1|-|PF_2|\\bigr|", "\\bigl||PQ_1|-|PQ_2|\\bigr|=|Q_1Q_2|" .. v("difference"))
  else c.row("|PF_1|", "|PQ_1|=|Pd_1|" .. v("PF1")) end
end)

--------------------------------------------------------------------------------
-- kuerzester Weg auf der Oberflaeche ueber das Netz
--------------------------------------------------------------------------------
local paths = {}
paths.cuboid = function(c, q, O)
  local d = positive(O, { a = 2.6, b = 1.4, c = 1.6 })
  local a, b, h = d.a, d.b, d.c
  -- drei Wege von A nach G: vorn+rechts, vorn+oben, unten+rechts
  local ways = { { a + b, h, "(a+b)^2+c^2" }, { a, b + h, "a^2+(b+c)^2" }, { a + h, b, "(a+c)^2+b^2" } }
  local best = 1
  for i = 2, 3 do if ways[i][1] ^ 2 + ways[i][2] ^ 2 < ways[best][1] ^ 2 + ways[best][2] ^ 2 - 1e-9 then best = i end end
  local i = O.path and floor(num(O.path, best)) or best
  if not ways[i] then fail("path: 1, 2 oder 3") end
  local W = ways[i]
  local l = sqrt(W[1] ^ 2 + W[2] ^ 2)
  local P = i == 1 and { a, 0, h * a / (a + b) } or i == 2 and { a * h / (b + h), 0, h } or { a, b * a / (a + h), 0 }
  local s = c.scene("{-60}{25}")
  s:solid("cuboid", "a=" .. n4(a), "b=" .. n4(b), "c=" .. n4(h), "fill=" .. c.fill, alpha(c, 0.6))
  s:side({ 0, 0, 0 }, { a, 0, 0 }, c.size("a", "a", a), "S") s:side({ a, 0, 0 }, { a, b, 0 }, c.size("b", "b", b), "SE") s:side({ 0, 0, 0 }, { 0, 0, h }, c.size("c", "c", h), "W")
  s:path({ { 0, 0, 0 }, P, { a, b, h } }, "color=" .. c.color, "width=1.3")
  s:point("A", { 0, 0, 0 }, "SW", true) s:point("G", { a, b, h }, "NE", true) s:point("P", P, i == 2 and "SE" or "E", true)
  local f = c.flat()
  f.step, c.plain = 2, false
  local p
  if i == 1 then
    f:poly("euclid net side", { { 0, 0 }, { a, 0 }, { a, h }, { 0, h } }) f:poly("euclid net base", { { a, 0 }, { a + b, 0 }, { a + b, h }, { a, h } }) p = { P[1], P[3] }
    f:side({ 0, 0 }, { a, 0 }, c.size("a", "a", a), "S") f:side({ a, 0 }, { a + b, 0 }, c.size("b", "b", b), "S") f:side({ 0, 0 }, { 0, h }, c.size("c", "c", h), "W")
  elseif i == 2 then
    f:poly("euclid net side", { { 0, 0 }, { a, 0 }, { a, h }, { 0, h } }) f:poly("euclid net base", { { 0, h }, { a, h }, { a, h + b }, { 0, h + b } }) p = { P[1], P[3] }
    f:side({ 0, 0 }, { a, 0 }, c.size("a", "a", a), "S") f:side({ 0, 0 }, { 0, h }, c.size("c", "c", h), "W") f:side({ 0, h }, { 0, h + b }, c.size("b", "b", b), "W")
  else
    f:poly("euclid net side", { { 0, 0 }, { a, 0 }, { a, b }, { 0, b } }) f:poly("euclid net base", { { a, 0 }, { a + h, 0 }, { a + h, b }, { a, b } }) p = { P[1], P[2] }
    f:side({ 0, 0 }, { a, 0 }, c.size("a", "a", a), "S") f:side({ a, 0 }, { a + h, 0 }, c.size("c", "c", h), "S") f:side({ 0, 0 }, { 0, b }, c.size("b", "b", b), "W")
  end
  f:line("euclid surface path", { 0, 0 }, { W[1], W[2] }) f:side({ 0, 0 }, { W[1], W[2] }, c.size("l", "\\ell", l), "NW", i == 2 and 0.78 or 0.6)
  f:point("A", { 0, 0 }, "SW") f:point("G", { W[1], W[2] }, "NE") f:point("P", p, "SE")
  c.row("\\ell", "\\sqrt{" .. W[3] .. "}", "l", l)
end
paths.cylinder = function(c, q, O)
  local d = positive(O, { r = 1, h = 2.2 })
  local w = num(O.angle, 360)
  if w <= 0 then fail("angle muss positiv sein") end
  local b = pi * d.r * w / 180
  local l = sqrt(b ^ 2 + d.h ^ 2)
  local s = c.scene("{-90}{18}")
  s:solid("cylinder", "r=" .. n4(d.r), "h=" .. n4(d.h), "fill=" .. c.fill, alpha(c, 0.7))
  s:add("\\solidCurve" .. opts("color=" .. c.color, "width=1.3", "t range={0," .. n4(w) .. "}", "samples=" .. max(60, floor(w / 3))) .. ("{%s*cos(t-90), %s*sin(t-90), %s*t}"):format(n4(1.004 * d.r), n4(1.004 * d.r), short(d.h / w, 6)))
  s:side({ d.r, 0, 0 }, { d.r, 0, d.h }, c.size("h", "h", d.h), "E")
  s:point("A", { 0, -d.r, 0 }, "S", true) s:point("B", { d.r * cos(w - 90), d.r * sin(w - 90), d.h }, "N", true)
  local f = c.flat()
  f.step, c.plain = 2, false
  local u, k = 2 * pi * d.r, math.ceil(w / 360 - 1e-9)
  for i = 0, k - 1 do f:poly(i % 2 == 0 and "euclid net side" or "euclid net base", { { i * u, 0 }, { i * u + u, 0 }, { i * u + u, d.h }, { i * u, d.h } }) end
  f:line("euclid surface path", { 0, 0 }, { b, d.h }) f:side({ 0, 0 }, { b, d.h }, c.size("l", "\\ell", l), "NW", 0.45)
  f:side({ 0, 0 }, { b, 0 }, c.size("b", w == 360 and "2\\pi r" or "b", b), "S") f:side({ k * u, 0 }, { k * u, d.h }, c.size("h", "h", d.h), "E")
  f:point("A", { 0, 0 }, "SW") f:point("B", { b, d.h }, "NE")
  c.row("\\ell", w == 360 and "\\sqrt{(2\\pi r)^2+h^2}" or "\\sqrt{b^2+h^2}", "l", l)
end
paths.cone = function(c, q, O)
  local d = positive(O, { r = 0.8, h = 2.6 })
  local R = sqrt(d.r ^ 2 + d.h ^ 2)
  local w = num(O.angle, 360)
  local net = w * d.r / R                                    -- Winkel im Netz
  if w <= 0 or w > 360 then fail("angle: ueber 0 bis 360") end
  if net >= 180 then fail("Der kuerzeste Weg fuehrt ueber die Spitze; r kleiner oder h groesser waehlen") end
  local l = 2 * R * sin(net / 2)
  local s = c.scene("{-90}{20}")
  s:solid("cone", "r=" .. n4(d.r), "h=" .. n4(d.h), "fill=" .. c.fill, alpha(c, 0.7))
  local list = {}
  for i = 0, 72 do -- Sehne in Polarkoordinaten des Netzes
    local u = net * i / 72
    local rho = R * cos(net / 2) / cos(u - net / 2)
    local v, k = -90 + u * R / d.r, rho / R
    list[i + 1] = { 1.004 * k * d.r * cos(v), 1.004 * k * d.r * sin(v), d.h * (1 - k) }
  end
  s:path(list, "color=" .. c.color, "width=1.3")
  s:side({ d.r, 0, 0 }, { 0, 0, d.h }, c.size("s", "s", R), "E")
  s:point("A", { 0, -d.r, 0 }, "S", true) s:point("S", { 0, 0, d.h }, "N")
  if w < 360 then s:point("B", list[73], "SE", true) end
  local f = c.flat()
  f.step, c.plain = 2, false
  local full = 360 * d.r / R
  local a = -90 - net / 2
  f:add(("\\draw[euclid net side] (0,0) -- (%s:%s) arc[start angle=%s, delta angle=%s, radius=%s] -- cycle;"):format(n4(a), n4(R), n4(a), n4(full), n4(R)))
  local A, B = { R * cos(a), R * sin(a) }, { R * cos(a + net), R * sin(a + net) }
  if w < 360 then f:line("euclid net line", { 0, 0 }, B) end
  f:line("euclid surface path", A, B) f:side(A, B, c.size("l", "\\ell", l), "N") f:side(A, { 0, 0 }, c.size("s", "s", R), "W")
  local z = 0.25 * R
  f:add(("\\draw (%s:%s) arc[start angle=%s, delta angle=%s, radius=%s];"):format(n4(a), n4(z), n4(a), n4(net), n4(z)))
  f:side({ 0, -z }, { 0, -z }, c.size("phi", "\\varphi", net, "deg"), "S")
  f:point("S", { 0, 0 }, "N") f:point("A", A, "SW") f:point(w < 360 and "B" or "A'", B, "SE")
  c.row("\\varphi", "\\dfrac rs\\cdot " .. (w == 360 and "360" or E.show(q, w)) .. "^\\circ", "phi", net, "deg") c.row("\\ell", "2s\\cdot\\sin\\dfrac{\\varphi}{2}", "l", l)
end
command("surfacepath", "a;b;c;h;r;angle;path", function(c, kind, q, O) c.plain = true choose(paths, kind, "Koerper")(c, q, O) end)
return E
