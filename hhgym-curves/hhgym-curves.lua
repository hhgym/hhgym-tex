-- hhgym-curves.lua -- Rechenkern von hhgym-curves (ebene und raeumliche Kurven)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Aufrufe aus TeX:
--   T.run{cmd=, defs={{name, spec}, ...}, opts=, args={...}, view=, hash=, outfile=}
--        schreibt eine TeX-Datei mit PGF-Code (gelesen von hhgym-curves.sty)
--   T.value(defs, name, key, lang)   Wert als Text fuer \curveValue
--
-- Aufbau
--   1. Hilfsfunktionen (Optionen, Ausdruecke, Punkte)
--   2. Kurven aus einer Beschreibung bauen (T.build)
--   3. Ausgabe (Pfade, Punkte, Beschriftungen)
--   4. Zeichenbefehle des Kerns
--   5. Werte
-- Die Numerik steht in hhgym-base-curves.lua, der Katalog in hhgym-curves-catalog.lua;
-- Bibliotheken: hhgym-curves-roulettes, -linkages, -space, hhgym-numerics-bezier (T.cmd.<name>).
local T = {}
local K = require("hhgym-base")
local Cu = require("hhgym-base-curves")
local Pl = require("hhgym-base-place")
local cat = require("hhgym-curves-catalog")
local sqrt, abs, floor, rad, deg, pi = math.sqrt, math.abs, math.floor, math.rad, math.deg, math.pi
local trim = K.trim
local warn = K.warner("hhgym-curves")
T.warn, T.K, T.Cu, T.catalog = warn, K, Cu, cat

------------------------------------------------------------------------
-- 1. Hilfsfunktionen
------------------------------------------------------------------------
local function env_of(vars) return setmetatable(vars or {}, { __index = K.degenv }) end
local degenv = env_of({})
local function num(v, default, env)
  if v == nil or v == true then return default end
  local x, err = K.eval(v, env or degenv)
  if x then return x end
  if err then warn(err) end
  return default
end
-- Funktion der Veraenderlichen args ("t" oder "x,y") aus einem Ausdruck
local function compile(expr, args, env)
  expr = K.stripbraces(tostring(expr))
  local f, err = load("local " .. args .. " = ... return " .. expr, "Ausdruck", "t", env or degenv)
  if not f then warn("Ausdruck '" .. expr .. "' nicht lesbar") return function() return nil end end
  local told
  return function(...)
    local ok, r = pcall(f, ...)
    if ok then return r end
    if not told then told = true; warn("Ausdruck '" .. expr .. "': " .. tostring(r)) end
    return nil
  end
end
local function point(v, env)
  if v == nil or v == true then return nil end
  local inner = trim(v):match("^%((.*)%)$") or v
  local p = {}
  for _, x in ipairs(K.splittop(inner)) do p[#p+1] = num(x, 0, env) end
  return p
end
local function points(v, env)
  local out = {}
  if type(v) ~= "string" then return out end
  for p in v:gmatch("%b()") do out[#out+1] = point(p, env) end
  return out
end
local function groups(v)
  local out = {}
  if type(v) == "string" then for g in v:gmatch("%b{}") do out[#out+1] = trim(g:sub(2, -2)) end end
  return out
end
local function range(v, env)
  if type(v) ~= "string" then return nil end
  local q = K.splittop(v, ":")
  if #q < 2 then return nil end
  return num(q[1], 0, env), num(q[2], 1, env), q[3] and num(q[3], nil, env)
end
local function numlist(v, env)
  local out = {}
  if type(v) ~= "string" then return out end
  for _, x in ipairs(K.splittop(K.stripbraces(v))) do
    if trim(x) ~= "" then
      local a, b, st = range(x, env)
      if a then
        st = st or (b - a) / 10
        if st == 0 then st = 1 end
        for i = 0, math.min(5000, floor((b - a) / st + 1e-6)) do out[#out+1] = a + i*st end
      else out[#out+1] = num(x, 0, env) end
    end
  end
  return out
end
local function box_of(v, env)
  local p = points(v, env)
  if #p < 2 then return nil end
  return { math.min(p[1][1], p[2][1]), math.min(p[1][2], p[2][2]),
    math.max(p[1][1], p[2][1]), math.max(p[1][2], p[2][2]) }
end
local function on(v) return v ~= nil and K.bool(v, true) end
T.num, T.compile, T.point, T.points, T.groups, T.range = num, compile, point, points, groups, range
T.numlist, T.box_of, T.on, T.env_of = numlist, box_of, on, env_of

-- Optionen in eigene (known) und TikZ-Optionen (Text) trennen
local function split_opts(str, known)
  local O = K.parse(str)
  local m, rest = {}, {}
  for _, it in ipairs(O.order) do
    if known[it.k] then m[it.k] = it.v == nil and true or it.v
    elseif it.k == "pos" or it.k == "dist" then           -- liest T.run
    else rest[#rest+1] = it.raw end
  end
  return m, table.concat(rest, ",")
end
T.split_opts = split_opts

------------------------------------------------------------------------
-- 2. Kurven bauen
--    C = { pieces = {Piece, ...}, space = bool, box = {..}|nil, entry = Katalogeintrag, ... }
------------------------------------------------------------------------
local general = { domain = 1, samples = 1, box = 1, rotate = 1, scale = 1, xscale = 1, yscale = 1, shift = 1 }
local build
local kinds = {}       -- Schluessel -> function(ctx) -> C
T.kinds = kinds
local libkinds = { linkage = "hhgym-curves-linkages", roulette = "hhgym-curves-roulettes",
  bezier = "hhgym-numerics-bezier", bspline = "hhgym-numerics-bezier" }

local function lookup(defs, name, upto)
  name = trim(name)
  for i = upto, 1, -1 do
    if trim(defs[i][1]) == name then return build(defs, defs[i][2], i - 1) end
  end
  return build(defs, name, upto)  -- Katalogname oder Beschreibung
end
T.lookup = lookup

function T.bbox(C)
  local b = { math.huge, math.huge, -math.huge, -math.huge }
  for _, P in ipairs(C.pieces) do
    for i = 0, 160 do
      local p = P:p(P.a + (P.b - P.a) * i / 160)
      if p and (not C.box or (p[1] >= C.box[1] and p[1] <= C.box[3] and p[2] >= C.box[2] and p[2] <= C.box[4])) then
        b[1], b[2] = math.min(b[1], p[1]), math.min(b[2], p[2])
        b[3], b[4] = math.max(b[3], p[1]), math.max(b[4], p[2])
      end
    end
  end
  if b[1] > b[3] then return { -5, -5, 5, 5 } end
  return b
end
local function wide_box(C, f)
  local b = T.bbox(C)
  local w = math.max(b[3]-b[1], b[4]-b[2], 0.5) * (f or 1)
  return { b[1]-w, b[2]-w, b[3]+w, b[4]+w }
end

local function single(ctx, f, a, b, closed)
  local lo, hi = range(ctx.m.domain, ctx.env)
  if lo then
    closed = closed and abs((hi - lo) - (b - a)) < 1e-9
    a, b = lo, hi
  end
  local P = Cu.piece(f, a, b, { closed = closed })
  if not closed then
    -- geschlossen, wenn Anfang und Ende in Lage und Richtung uebereinstimmen
    local p, u = P:tangent(a)
    local q, v = P:tangent(b)
    if p and q and u and v and Cu.dist(p, q) < 1e-6 and Cu.dist(u, v) < 1e-3 then
      P = Cu.piece(f, a, b, { closed = true })
    end
  end
  return P
end
T.single = single

-- Funktionsterme
function kinds.x(ctx)
  local fx, fy = compile(ctx.m.x, "t", ctx.env), compile(ctx.m.y or "0", "t", ctx.env)
  if ctx.m.z then
    local fz = compile(ctx.m.z, "t", ctx.env)
    return { space = true, pieces = { single(ctx, function(t) return { fx(t), fy(t), fz(t) } end, 0, 360) } }
  end
  return { pieces = { single(ctx, function(t)
    local x, y = fx(t), fy(t)
    return x and y and { x, y } end, 0, 360) } }
end
function kinds.polar(ctx)
  local f = compile(ctx.m.polar, "t", ctx.env)
  return { pieces = { single(ctx, function(t)
    local q = f(t)
    return q and { q * math.cos(rad(t)), q * math.sin(rad(t)) } end, 0, 360) } }
end
function kinds.graph(ctx)
  local f = compile(ctx.m.graph, "x", ctx.env)
  return { pieces = { single(ctx, function(x) local y = f(x) return y and { x, y } end, -3, 3) } }
end
function kinds.complex(ctx)
  local Z = require("hhgym-base-complex")
  local env = setmetatable({}, { __index = function(_, k)
    local v = rawget(ctx.vars, k)
    if v ~= nil then return v end
    return Z.env[k] end })
  env.cis = function(t) return Z.num(math.cos(rad(t)), math.sin(rad(t))) end
  env.rad = rad
  local f = compile(ctx.m.complex, "t", env)
  return { pieces = { single(ctx, function(t)
    local z = f(t)
    if type(z) == "number" then return { z, 0 } end
    return z and { z[1], z[2] } end, 0, 360) } }
end
function kinds.implicit(ctx)
  local lhs, rhs = ctx.m.implicit, nil
  local e = K.findeq(lhs)
  if e then lhs, rhs = lhs:sub(1, e - 1), lhs:sub(e + 1) end
  local expr = rhs and ("(" .. lhs .. ")-(" .. rhs .. ")") or lhs
  local box = box_of(ctx.m.box, ctx.env) or { -3, -3, 3, 3 }
  return { box = box, pieces = Cu.implicit(compile(expr, "x,y", ctx.env), box, num(ctx.m.samples, 120)) }
end
function kinds.line(ctx)
  local p = points(ctx.m.line, ctx.env)
  local a, b = p[1] or { 0, 0 }, p[2] or { 1, 0 }
  return { space = #a == 3, pieces = { Cu.piece(function(t) return Cu.lerp(a, b, t) end,
    range(ctx.m.domain, ctx.env) or 0, select(2, range(ctx.m.domain, ctx.env)) or 1) } }
end
function kinds.through(ctx)
  local p = points(ctx.m.through, ctx.env)
  local cl = on(ctx.m.closed)
  if #p < 3 then return nil, "through braucht mindestens drei Punkte" end
  return { space = #p[1] == 3, control = p,
    pieces = { Cu.piece(Cu.spline(p, cl), 0, 1, { closed = cl }) } }
end

-- Abgeleitete Kurven: map(P) -> f, closed  oder Liste davon
local function derive(ctx, key, map, unbounded)
  local B = lookup(ctx.defs, ctx.m[key], ctx.upto)
  if not B then return nil, "Kurve '" .. tostring(ctx.m[key]) .. "' unbekannt" end
  if B.space then return nil, key .. " gibt es nur fuer ebene Kurven" end
  local C = { pieces = {}, base = B }
  local lo, hi = range(ctx.m.domain, ctx.env)
  for _, P in ipairs(B.pieces) do
    for _, g in ipairs(map(P, B)) do
      local cl = P.closed and g[2] ~= false
      local a, b = P.a, P.b
      if lo then a, b = lo, hi; cl = cl and abs(b - a - P.b + P.a) < 1e-9 end
      C.pieces[#C.pieces+1] = Cu.piece(g[1], a, b, { closed = cl, h = P.h })
    end
  end
  if unbounded or B.box then C.box = wide_box(B, unbounded and 0.4 or 0.1) end
  return C
end
local function pt(ctx, k, d) return point(ctx.m[k], ctx.env) or d or { 0, 0 } end
function kinds.curve(ctx) return derive(ctx, "curve", function(P) return { { P.raw } } end) end
function kinds.evolute(ctx) return derive(ctx, "evolute", function(P) return { { Cu.derived.evolute(P) } } end, 1) end
function kinds.involute(ctx)
  return derive(ctx, "involute", function(P)
    return { { Cu.derived.involute(P, num(ctx.m.start, P.a, ctx.env), num(ctx.m["string length"], 0, ctx.env)), false } }
  end)
end
function kinds.parallel(ctx)
  return derive(ctx, "parallel", function(P)
    return { { Cu.derived.parallel(P, num(ctx.m.distance, 0.5, ctx.env)) } } end)
end
function kinds.pedal(ctx) return derive(ctx, "pedal", function(P) return { { Cu.derived.pedal(P, pt(ctx, "point"), 1) } } end) end
function kinds.contrapedal(ctx)
  return derive(ctx, "contrapedal", function(P) return { { Cu.derived.pedal(P, pt(ctx, "point"), 1, true) } } end) end
function kinds.orthotomic(ctx) return derive(ctx, "orthotomic", function(P) return { { Cu.derived.pedal(P, pt(ctx, "point"), 2) } } end) end
kinds["negative pedal"] = function(ctx)
  return derive(ctx, "negative pedal", function(P) return { { Cu.derived.negpedal(P, pt(ctx, "point")) } } end, 1) end
function kinds.inverse(ctx)
  return derive(ctx, "inverse", function(P)
    return { { Cu.derived.inverse(P, pt(ctx, "point"), num(ctx.m.radius, 1, ctx.env)) } } end, 1) end
function kinds.radial(ctx) return derive(ctx, "radial", function(P) return { { Cu.derived.radial(P, pt(ctx, "point")) } } end, 1) end
kinds["conchoid of"] = function(ctx)
  local d = num(ctx.m.distance, 1, ctx.env)
  return derive(ctx, "conchoid of", function(P) return {
    { Cu.derived.conchoid(P, pt(ctx, "point"), d) }, { Cu.derived.conchoid(P, pt(ctx, "point"), -d) } } end) end
-- Licht: light=(x,y) Lichtquelle, light angle=<Grad> paralleles Licht (Ausbreitungsrichtung)
local function light_of(m, env)
  if m.light then return { point = point(m.light, env) } end
  local a = rad(num(m["light angle"], 0, env))
  return { dir = { math.cos(a), math.sin(a) } }
end
T.light_of = light_of
function kinds.caustic(ctx)
  local eta = ctx.m.index and 1 / num(ctx.m.index, 1.5, ctx.env) or nil
  return derive(ctx, "caustic", function(P)
    return { { Cu.derived.caustic(P, light_of(ctx.m, ctx.env), eta, on(ctx.m.real)) } } end, 1)
end
-- Zwischenkurve zweier Kurven
function kinds.morph(ctx)
  local g = groups(ctx.m.morph)
  local A, B = g[1] and lookup(ctx.defs, g[1], ctx.upto), g[2] and lookup(ctx.defs, g[2], ctx.upto)
  if not (A and B) then return nil, "morph={A}{B} braucht zwei Kurven" end
  local P, Q, w = A.pieces[1], B.pieces[1], num(ctx.m.weight, 0.5, ctx.env)
  return { space = A.space, pieces = { Cu.piece(function(u)
    local p, q = P:p(P.a + (P.b - P.a)*u), Q:p(Q.a + (Q.b - Q.a)*u)
    return p and q and Cu.lerp(p, q, w) end, 0, 1, { closed = P.closed and Q.closed }) } }
end

-- Scharen: line={a}{b}{c} (a x + b y = c), segment={P}{Q}, circle={M}{r}, x=.., y=.. in s, t
-- Rueckgabe: Art und Funktionen von t
local function family(m, env)
  local function pf(txt)
    local q = K.splittop((trim(txt):match("^%((.*)%)$")) or txt)
    local fx, fy = compile(q[1] or "0", "t", env), compile(q[2] or "0", "t", env)
    return function(t) local x, y = fx(t), fy(t) return x and y and { x, y } end
  end
  if m.line then
    local g = groups(m.line)
    local a, b, c = compile(g[1] or "1", "t", env), compile(g[2] or "0", "t", env), compile(g[3] or "0", "t", env)
    return "line", function(t) local u, v, w = a(t), b(t), c(t) return u and v and w and { u, v, w } end
  elseif m.segment then
    local g = groups(m.segment)
    return "segment", pf(g[1] or "(0,0)"), pf(g[2] or "(1,0)")
  elseif m.circle then
    local g = groups(m.circle)
    return "circle", pf(g[1] or "(0,0)"), compile(g[2] or "1", "t", env)
  elseif m.x and m.y then
    local fx, fy = compile(m.x, "s,t", env), compile(m.y, "s,t", env)
    return "curve", function(s, t) local x, y = fx(s, t), fy(s, t) return x and y and { x, y } end
  end
end
T.family = family
function kinds.envelope(ctx)
  local m, env = ctx.m, ctx.env
  local kind, F, G = family(m, env)
  local a, b = range(m.domain, env)
  a, b = a or 0, b or 360
  if not kind then return nil, "envelope braucht line, segment, circle oder x und y" end
  local C = { pieces = {}, box = box_of(m.box, env) or { -10, -10, 10, 10 } }
  if kind == "line" or kind == "segment" then
    local L = F
    if kind == "segment" then L = function(t)
      local p, q = F(t), G(t)
      if not (p and q) then return nil end
      local n1, n2 = p[2]-q[2], q[1]-p[1]
      local n = sqrt(n1*n1 + n2*n2)
      if n < 1e-12 then return nil end
      return { n1/n, n2/n, (n1*p[1] + n2*p[2])/n } end end
    C.pieces[1] = single(ctx, Cu.line_envelope(L, a, b), a, b)
  elseif kind == "circle" then
    local M = Cu.piece(function(t) local p, r = F(t), G(t) return p and r and { p[1], p[2], r } end, a, b)
    for _, sg in ipairs({ 1, -1 }) do
      C.pieces[#C.pieces+1] = single(ctx, function(t)
        local p, d = M:jet(t)
        if not p then return nil end
        local v = sqrt(d[1]^2 + d[2]^2)
        if v < 1e-12 then return nil end
        local c = -d[3]/v
        if abs(c) > 1 then return nil end
        local s, r = sg*sqrt(1 - c*c), p[3]
        return { p[1] + r*(c*d[1] - s*d[2])/v, p[2] + r*(c*d[2] + s*d[1])/v }
      end, a, b)
    end
  else
    -- Nullstellen der Funktionaldeterminante in der (s,t)-Ebene
    local s1, s2 = range(m["s domain"], env)
    s1, s2 = s1 or 0, s2 or 1
    local hs, ht = (s2 - s1)*1e-4, (b - a)*1e-4
    local function J(s, t)
      local p, q, u, v = F(s+hs, t), F(s-hs, t), F(s, t+ht), F(s, t-ht)
      if not (p and q and u and v) then return nil end
      return ((p[1]-q[1])*(u[2]-v[2]) - (p[2]-q[2])*(u[1]-v[1])) / (4*hs*ht)
    end
    for _, P in ipairs(Cu.implicit(function(x, y)
        return J(s1 + x*(s2-s1), a + y*(b-a)) end, { 0, 0, 1, 1 }, num(m.samples, 90))) do
      C.pieces[#C.pieces+1] = Cu.piece(function(u)
        local q = P:p(u)
        return q and F(s1 + q[1]*(s2-s1), a + q[2]*(b-a)) end, 0, 1, { closed = P.closed, h = P.h })
    end
  end
  return C
end

local order = { "roulette", "linkage", "bezier", "bspline", "envelope", "polar", "graph", "complex", "implicit",
  "through", "curve", "evolute", "involute", "parallel", "pedal", "contrapedal", "orthotomic", "negative pedal",
  "inverse", "radial", "conchoid of", "caustic", "morph", "x", "line" }

function build(defs, spec, upto)
  local O = K.parse(spec)
  local m = O.map
  local vars = {}
  local ctx = { m = m, defs = defs, upto = upto, vars = vars, env = env_of(vars), order = O.order }
  local kind, entry
  for _, k in ipairs(order) do if m[k] ~= nil then kind = k; break end end
  if not kind then
    for _, it in ipairs(O.order) do
      if it.v == nil then
        if cat.list[it.k] then entry = cat.list[it.k]; break end
        for i = upto, 1, -1 do
          if trim(defs[i][1]) == it.k then kind = "curve"; m.curve = it.k; break end
        end
        if kind then break end
      end
    end
  end
  -- eigene Konstanten (in der Reihenfolge der Eingabe)
  local C, err
  if entry then
    for _, d in ipairs(entry.par) do
      vars[d[1]] = num(m[d[1]] ~= nil and m[d[1]] or tostring(d[2]), 0, ctx.env)
    end
    local r = { entry.make(vars) }
    C = { pieces = {}, entry = entry, space = entry.space, box = entry.box and entry.box(vars) }
    if type(r[1]) == "function" then r = { r } else r = r[1] end
    local lo = range(m.domain, ctx.env)
    for _, q in ipairs(r) do C.pieces[#C.pieces+1] = single(ctx, q[1], q[2], q[3], q[4]) end
    if lo and #r > 1 then
      -- domain waehlt bei mehreren Zweigen mit getrennten Bereichen nur passende Stuecke
      local keep = {}
      for i, q in ipairs(r) do
        local a, b = range(m.domain, ctx.env)
        a, b = math.max(a, q[2]), math.min(b, q[3])
        if b > a then keep[#keep+1] = Cu.piece(q[1], a, b, { closed = q[4] and a == q[2] and b == q[3] }) end
      end
      C.pieces = keep
    end
  elseif kind then
    for _, it in ipairs(O.order) do
      if it.v and not general[it.k] and it.k:match("^[%a][%w_]*$") and not kinds[it.k] and tostring(it.v):match("^[^%(]")
        and it.k ~= "y" and it.k ~= "z" then
        local x = K.eval(it.v, ctx.env)
        if x then vars[it.k] = x end
      end
    end
    if not kinds[kind] then require(libkinds[kind])(T) end
    C, err = kinds[kind](ctx)
  else err = "Kurve '" .. tostring(spec) .. "' unbekannt" end
  if not C then warn(err or ("Kurve '" .. spec .. "' nicht lesbar")) return nil end
  if m.box then C.box = box_of(m.box, ctx.env) or C.box end
  C.samples = m.samples and num(m.samples, nil)
  C.kind, C.vars, C.ctx = kind or entry.key, vars, ctx
  -- Aehnlichkeiten und Streckungen
  if m.rotate or m.scale or m.xscale or m.yscale or m.shift then
    local s, w, v = num(m.scale, 1, ctx.env), rad(num(m.rotate, 0, ctx.env)), point(m.shift, ctx.env) or { 0, 0 }
    local sx, sy = s * num(m.xscale, 1, ctx.env), s * num(m.yscale, 1, ctx.env)
    local c, sn = math.cos(w), math.sin(w)
    local function map(p)
      local x, y = sx*p[1], sy*p[2]
      local q = { c*x - sn*y + v[1], sn*x + c*y + v[2] }
      if p[3] then q[3] = s*p[3] + (v[3] or 0) end
      return q
    end
    for i, P in ipairs(C.pieces) do
      local f = P.raw
      C.pieces[i] = Cu.piece(function(t) local p = f(t) return p and map(p) end, P.a, P.b, { closed = P.closed, h = P.h })
    end
    C.map = map
    if C.box and not m.box then C.box = nil; C.box = wide_box(C, 0.02) end
  end
  return C
end
T.build = build

------------------------------------------------------------------------
-- 3. Ausgabe
------------------------------------------------------------------------
local out, bb, view
local function track(p)
  bb[1], bb[2] = math.min(bb[1], p[1]), math.min(bb[2], p[2])
  bb[3], bb[4] = math.max(bb[3], p[1]), math.max(bb[4], p[2])
end
local function emit(s) out[#out+1] = s end
local f4 = K.fmt
local function xy(p)
  local z = p[3]
  if not z then track(p); return "{" .. f4(p[1]) .. "}{" .. f4(p[2]) .. "}" end
  return "{" .. f4(p[1]) .. "}{" .. f4(p[2]) .. "}{" .. f4(z) .. "}"
end
local function co(p)
  if not p[3] then track(p) end
  return "(" .. f4(p[1]) .. "," .. f4(p[2]) .. (p[3] and ("," .. f4(p[3])) or "") .. ")"
end
T.co = co
local function pathstr(runs, close)
  local s, n = {}, 0
  for _, r in ipairs(runs) do
    local x = r[1][3] and "x" or ""
    s[#s+1] = "\\cvM" .. x .. xy(r[1])
    for i = 2, #r do
      s[#s+1] = "\\cvC" .. x .. xy(r[i][1]) .. xy(r[i][2]) .. xy(r[i][3])
      n = n + 1
      if n % 6 == 0 then s[#s+1] = "%\n" end
    end
    if close then s[#s+1] = "\\cvZ" end
  end
  return table.concat(s)
end
T.pathstr = pathstr
-- Style mit TikZ-Optionen des Nutzers
local function sty(base, rest) return (rest and rest ~= "") and (base .. "," .. rest) or base end
T.sty = sty
local function path(style, runs, close)
  if #runs > 0 then emit("\\cvPath{" .. style .. "}{" .. pathstr(runs, close) .. "}%") end
end
local function lines(style, segs)
  if #segs == 0 then return end
  local s = {}
  for i, g in ipairs(segs) do
    for j, p in ipairs(g) do
      s[#s+1] = (j == 1 and "\\cvM" or "\\cvL") .. (p[3] and "x" or "") .. xy(p)
    end
    if g.close then s[#s+1] = "\\cvZ" end
    if i % 6 == 0 then s[#s+1] = "%\n" end
  end
  emit("\\cvPath{" .. style .. "}{" .. table.concat(s) .. "}%")
end
local function dot(style, p) emit("\\node[curve dot," .. style .. "] at " .. co(p) .. " {};") end
local function coordinate(name, p) emit("\\coordinate (" .. name .. ") at " .. co(p) .. ";") end
-- pos und dist des laufenden Befehls
local placing
local function placed(...) return placing and placing:label(...) or nil end
-- name: Nummer oder fester Name, unter dem pos und dist die Beschriftung auch finden;
-- false: nicht verschiebbar
local function label(text, p, pos, name, oncurve)
  pos = Pl.tikz(name ~= false and placed(text, name) or nil, pos or "above right", oncurve)
  emit("\\node[curve label," .. (pos or "above right") .. "] at " .. co(p) .. " {" .. text .. "};")
end
T.placed = placed
-- Kreis(bogen) um M mit den Achsen u, v (Einheitsvektoren), Winkel a..b in Grad
local function arc(M, u, v, r, a, b)
  local n = math.max(1, math.ceil(abs(b - a) / 90))
  local st = rad((b - a) / n)
  local k = 4/3 * math.tan(st/4)
  local function at(w, d)
    local c, s = math.cos(w), math.sin(w)
    if d then c, s = -s, c end
    local q = {}
    for i = 1, #M do q[i] = (d and 0 or M[i]) + r*(c*u[i] + s*v[i]) end
    return q
  end
  local run = { at(rad(a)) }
  for i = 1, n do
    local w0, w1 = rad(a) + (i-1)*st, rad(a) + i*st
    local p0, p1, d0, d1 = at(w0), at(w1), at(w0, true), at(w1, true)
    local c1, c2 = {}, {}
    for j = 1, #M do c1[j] = p0[j] + k*d0[j]; c2[j] = p1[j] - k*d1[j] end
    run[#run+1] = { c1, c2, p1 }
  end
  return run
end
T.emit, T.path, T.lines, T.dot, T.coordinate, T.label, T.arc = emit, path, lines, dot, coordinate, label, arc

-- Parameterstellen: "30", "0:360:30", "s=2.5" (Bogenlaenge), "u=0.25" (Anteil der Laenge),
-- "vertices", "inflections", "cusps", "start", "end"  -> Liste { {P, t}, ... }
local function places(C, arg, which)
  local L = {}
  local Ps = C.pieces
  if which then Ps = { C.pieces[which] } end
  local function piece_of(t)
    for _, P in ipairs(Ps) do if t >= P.a - 1e-9 and t <= P.b + 1e-9 then return P end end
    return Ps[1]
  end
  for _, it in ipairs(K.splittop(K.stripbraces(arg or ""))) do
    it = trim(it)
    local k, v = it:match("^([su])%s*=%s*(.+)$")
    if it == "" then
    elseif k then
      for _, x in ipairs(numlist(v, C.ctx.env)) do
        local P = Ps[1]
        if P then L[#L+1] = { P, P:tofS(k == "u" and x * P:L() or x) } end
      end
    elseif it == "vertices" or it == "inflections" or it == "cusps" then
      for _, P in ipairs(Ps) do for _, t in ipairs(Cu[it](P)) do L[#L+1] = { P, t } end end
    elseif it == "start" or it == "end" then
      local P = it == "start" and Ps[1] or Ps[#Ps]
      if P then L[#L+1] = { P, it == "start" and P.a or P.b } end
    else
      for _, x in ipairs(numlist(it, C.ctx.env)) do
        local P = piece_of(x)
        if P then L[#L+1] = { P, x } end
      end
    end
  end
  return L
end
T.places = places
-- Parameterstellen gleichmaessig ueber alle Stuecke (by = "arc": gleiche Bogenlaengen)
local function evenly(C, n, by)
  local L, tot = {}, 0
  for _, P in ipairs(C.pieces) do tot = tot + (by == "arc" and P:L() or 1) end
  for _, P in ipairs(C.pieces) do
    local k = math.max(1, floor(n * (by == "arc" and P:L() or 1) / tot + 0.5))
    for i = 0, P.closed and k - 1 or k do
      L[#L+1] = { P, by == "arc" and P:tofS(P:L()*i/k) or P.a + (P.b - P.a)*i/k }
    end
  end
  return L
end
T.evenly = evenly

local function names(m, n)
  local ls = m.labels and K.splittop(K.stripbraces(m.labels)) or {}
  return function(i)
    local nm = m.name and (n > 1 and m.name .. "-" .. i or m.name)
    local lb = ls[i] and K.stripbraces(ls[i]) or (m.label ~= true and m.label) or nil
    return nm, lb
  end
end

------------------------------------------------------------------------
-- 4. Zeichenbefehle
------------------------------------------------------------------------
local cmd = {}
T.cmd = cmd
local function get(q, i) return lookup(q.defs, q.args[i or 1], #q.defs) end
T.get = get
local function set(s) local t = {} for w in s:gmatch("[^;]+") do t[w] = 1 end return t end
T.set = set

-- Zuege einer Kurve im Ausschnitt; geschlossen, wenn ein Zug alles enthaelt
local function runs_of(C, P, a, b, box)
  local full = a == P.a and b == P.b
  local R = Cu.bezfit(P, a, b, { n = C.samples })
  if box and not C.space then R = Cu.clip_bez(R, box) end
  local close = P.closed and full and #R == 1 and Cu.dist(R[1][1], R[1][#R[1]][3]) < 1e-6
  return R, close
end
T.runs_of = runs_of

local maps = {
  heat = "blue!70!black,cyan!80!black,yellow!90!orange,red!85!black",
  cool = "white!60!blue,blue!60!black", diverging = "blue!80!black,gray!40,red!80!black",
}
local function colormap(s)
  s = (s == nil or s == true) and "heat" or s
  local L = K.splittop(maps[s] or s)
  return function(x)
    x = math.max(0, math.min(1, x)) * (#L - 1)
    local i = math.min(#L - 2, floor(x))
    if #L == 1 then return trim(L[1]) end
    return i + 1, floor((x - i)*100 + 0.5)
  end, L
end
local function def_colors(L)
  for i, c in ipairs(L) do emit("\\colorlet{cv@map" .. i .. "}{" .. trim(c) .. "}%") end
end
local function mapcolor(cm, x)
  local i, w = cm(x)
  return "cv@map" .. (i + 1) .. "!" .. w .. "!cv@map" .. i
end
T.colormap, T.def_colors, T.mapcolor = colormap, def_colors, mapcolor

local quantity = {
  curvature = function(P, t, sp)
    if sp then local F = Cu.frenet(P, t) return F and F.k end
    return (P:kappa(t)) end,
  torsion = function(P, t, sp) local F = sp and Cu.frenet(P, t) return F and F.tau or 0 end,
  speed = function(P, t) return P:speed(t) end,
  t = function(_, t) return t end,
  arc = function(P, t) return P:S(t) end,
}
local K_draw = set("domain;box;samples;color by;colormap;color range;arrow at;label;label at;piece;halo;solution")
function cmd.draw(q)
  local C = get(q)
  if not C then return end
  local m, rest = split_opts(q.opts, K_draw)
  local env = C.ctx.env
  local box = box_of(m.box, env) or C.box
  local lo, hi = range(m.domain, env)
  local only = m.piece and num(m.piece, 1)
  C.samples = m.samples and num(m.samples) or C.samples
  local style = sty(C.space and "curve space" or "curve line", rest)
  for i, P in ipairs(C.pieces) do
    if not only or only == i then
      local a, b = lo or P.a, hi or P.b
      if m["color by"] then
        local g = quantity[m["color by"]] or quantity.curvature
        local cm, L = colormap(m.colormap)
        def_colors(L)
        local n = num(m.samples, 160)
        local v, vals = {}, {}
        for j = 1, n do
          v[j] = g(P, a + (b-a)*(j-0.5)/n, C.space)
          if v[j] then vals[#vals+1] = v[j] end
        end
        table.sort(vals)
        -- Vorgabe: 3 %- und 97 %-Quantil, damit Spitzen die Farben nicht zusammendruecken
        local r = m["color range"] and groups(m["color range"]) or {}
        local v0 = num(r[1], vals[math.max(1, floor(0.03*#vals))] or 0, env)
        local v1 = num(r[2], vals[math.max(1, math.ceil(0.97*#vals))] or 1, env)
        for j = 1, n do
          if v[j] then
            local R = Cu.bezfit(P, a + (b-a)*(j-1)/n, a + (b-a)*j/n, { n = 1 })
            if box and not C.space then R = Cu.clip_bez(R, box) end
            path(style .. ",line cap=round,draw=" .. mapcolor(cm, v1 > v0 and (v[j]-v0)/(v1-v0) or 0.5), R)
          end
        end
      elseif C.space and m.halo then
        if i == 1 then T.space_halo(C, lo, hi, style, m) end
      else
        local R, close = runs_of(C, P, a, b, box)
        if #R == 0 then warn("Kurve ohne sichtbaren Teil (Ausschnitt box pruefen)") end
        path(style, R, close)
      end
    end
  end
  for _, w in ipairs(m["arrow at"] and places(C, m["arrow at"], only) or {}) do
    local p, u = w[1]:tangent(w[2])
    if p and u then
      local a, b = {}, {}
      for i = 1, #p do a[i] = p[i] - 0.06*u[i]; b[i] = p[i] + 0.06*u[i] end
      emit("\\draw[" .. sty("curve arrow", rest) .. ",curve arrow tip] " .. co(a) .. " -- " .. co(b) .. ";")
    end
  end
  if m.label then
    local a, w = placed(m.label, 1), nil
    if a and a.at then                    -- Stelle auf dem gezeichneten Stueck, Anteil der Laenge
      local P = C.pieces[only or 1]
      local s0, s1 = P:S(lo or P.a), P:S(hi or P.b)
      w = { P, P:tofS(s0 + math.max(0, math.min(1, a.at))*(s1 - s0)) }
    else w = places(C, m["label at"] or "end", only)[1] end
    local p = w and w[1]:p(w[2])
    if p then label(m.label, p, nil, 1, true) end
  end
end

local K_point = set("name;label;labels;dot;piece;solution")
function cmd.point(q)
  local C = get(q)
  if not C then return end
  local m, rest = split_opts(q.opts, K_point)
  local L = places(C, q.args[2], m.piece and num(m.piece))
  local nm = names(m, #L)
  for i, w in ipairs(L) do
    local p = w[1]:p(w[2])
    if p then
      local n, l = nm(i)
      if n then coordinate(n, p) end
      if K.bool(m.dot, true) then dot(sty("curve point", rest), p) end
      if l then label(l, p, nil, i) end
    end
  end
end
-- gleichmaessig verteilte Punkte
local K_dots = set("n;by;ticks;solution;name")
function cmd.dots(q)
  local C = get(q)
  if not C then return end
  local m, rest = split_opts(q.opts, K_dots)
  local segs, k = {}, num(m.ticks, 0.2)
  for i, w in ipairs(evenly(C, num(m.n, 12), m.by or "arc")) do
    local p, u = w[1]:tangent(w[2])
    if p then
      if m.name then coordinate(m.name .. "-" .. i, p) end
      if m.ticks and u and not p[3] then
        segs[#segs+1] = { { p[1] + u[2]*k/2, p[2] - u[1]*k/2 }, { p[1] - u[2]*k/2, p[2] + u[1]*k/2 } }
      elseif not m.ticks then dot(sty("curve point", rest), p) end
    end
  end
  lines(sty("curve tick", rest), segs)
end

local K_tan = set("length;side;name;label;labels;piece;solution;foot")
local function along(p, u, s) local r = {} for i = 1, #p do r[i] = p[i] + s*u[i] end return r end
T.along = along
function cmd.tangent(q)
  local C = get(q)
  if not C then return end
  local m, rest = split_opts(q.opts, K_tan)
  local L = places(C, q.args[2], m.piece and num(m.piece))
  local l, nm = num(m.length, 3), names(m, #L)
  for i, w in ipairs(L) do
    local p, u = w[1]:tangent(w[2])
    if p and u then
      local a, b = -l/2, l/2
      if m.side == "forward" then a, b = 0, l elseif m.side == "backward" then a, b = 0, -l end
      lines(sty("curve tangent", rest), { { along(p, u, a), along(p, u, b) } })
      local n, lb = nm(i)
      if n then coordinate(n, along(p, u, b)) end
      if lb then label(lb, along(p, u, b), nil, i) end
    end
  end
end
function cmd.normal(q)
  local C = get(q)
  if not C then return end
  local m, rest = split_opts(q.opts, set("length;side;name;label;labels;piece;solution;to center;mark"))
  local L = places(C, q.args[2], m.piece and num(m.piece))
  local l, nm = num(m.length, 1.5), names(m, #L)
  local bx = wide_box(C, 2)
  for i, w in ipairs(L) do
    local P, t = w[1], w[2]
    local p, u = P:tangent(t)
    local v
    if p and C.space then local F = Cu.frenet(P, t); v = F and F.N
    elseif p and u then v = { -u[2], u[1] } end
    if v then
      local a, b = 0, l
      if m.side == "right" then b = -l elseif m.side == "both" then a, b = -l/2, l/2 end
      local e = along(p, v, b)
      if on(m["to center"]) then
        if C.space then e = along(p, v, 1/Cu.frenet(P, t).k)
        else local _, c = P:kappa(t); e = c end
        a = 0
      end
      if e and (C.space or (e[1] > bx[1] and e[1] < bx[3] and e[2] > bx[2] and e[2] < bx[4])) then
        lines(sty("curve normal", rest), { { along(p, v, a), e } })
        if m.mark then
          local s, d = num(m.mark, 0.18), (e[1]-p[1])*v[1] + (e[2]-p[2])*v[2]
          local n = along(p, v, d < 0 and -s or s)
          lines("curve right angle", { { along(p, u, s), along(n, u, s), n } })
        end
        local n, lb = nm(i)
        if n then coordinate(n, e) end
        if lb then label(lb, e, nil, i) end
      end
    end
  end
end
function cmd.osculating(q)
  local C = get(q)
  if not C then return end
  local m, rest = split_opts(q.opts, set("center;radius;name;label;labels;piece;max radius;solution"))
  local L = places(C, q.args[2], m.piece and num(m.piece))
  local rmax, nm = num(m["max radius"], 50), names(m, #L)
  for i, w in ipairs(L) do
    local P, t = w[1], w[2]
    local p, c, u, v, r
    if C.space then
      local F = Cu.frenet(P, t)
      if F and F.N then p, r, u, v = F.p, 1/F.k, F.T, F.N; c = along(p, v, r) end
    else
      local k; k, c, p = P:kappa(t)
      if c then r, u, v = abs(1/k), { 1, 0 }, { 0, 1 } end
    end
    if c and r <= rmax then
      path(sty("curve osculating", rest), { arc(c, u, v, r, 0, 360) }, true)
      if on(m.radius) then lines("curve radius", { { c, p } }) end
      if on(m.center) or m.name then
        local n, lb = nm(i)
        if on(m.center) then dot("curve center", c) end
        if n then coordinate(n, c) end
        if lb then label(lb, c, nil, i) end
      end
    elseif c or not C.space then warn("Kruemmungskreis: Kruemmung (fast) null") end
  end
end
-- Kruemmungskamm
function cmd.comb(q)
  local C = get(q)
  if not C then return end
  local m, rest = split_opts(q.opts, set("n;scale;hull;solution"))
  local s = num(m.scale, 0.5)
  for _, P in ipairs(C.pieces) do
    local n = num(m.n, 100)
    local segs, hull = {}, {}
    for i = 0, n do
      local t = P:tofS(P:L()*i/n)
      local k, _, p = P:kappa(t)
      local _, u = P:tangent(t)
      if k and p and u and abs(k*s) < 20 then
        local e = { p[1] + s*k*u[2], p[2] - s*k*u[1] }
        segs[#segs+1] = { p, e }; hull[#hull+1] = e
      end
    end
    lines(sty("curve comb", rest), segs)
    if K.bool(m.hull, true) and #hull > 1 then lines(sty("curve comb hull", rest), { hull }) end
  end
end
-- besondere Punkte
function cmd.special(q)
  local C = get(q)
  if not C then return end
  local m, rest = split_opts(q.opts, set("vertices;inflections;cusps;nodes;extrema;name;solution"))
  local n = 0
  local function mark(style, p)
    if not p then return end
    n = n + 1
    dot(sty(style, rest), p)
    if m.name then coordinate(m.name .. "-" .. n, p) end
  end
  for i, P in ipairs(C.pieces) do
    if on(m.vertices) then for _, t in ipairs(Cu.vertices(P)) do mark("curve vertex", P:p(t)) end end
    if on(m.inflections) then for _, t in ipairs(Cu.inflections(P)) do mark("curve inflection", P:p(t)) end end
    if on(m.cusps) then for _, t in ipairs(Cu.cusps(P)) do mark("curve cusp", P:p(t)) end end
    if on(m.extrema) then
      for c = 1, 2 do
        for _, t in ipairs(Cu.zeros(function(x) local _, d = P:jet(x) return d and d[c] end, P.a, P.b, 720, P.closed)) do
          if P:speed(t) > 1e-3*P:vscale() then mark("curve extremum", P:p(t)) end
        end
      end
    end
    if on(m.nodes) then
      for j = i, #C.pieces do
        for _, s in ipairs(Cu.intersect(P, C.pieces[j])) do mark("curve node", s[3]) end
      end
    end
  end
end
function cmd.intersections(q)
  local A, B = get(q, 1), get(q, 2)
  if not (A and B) then return end
  local m, rest = split_opts(q.opts, set("name;labels;dot;solution"))
  local pts = {}
  for _, P in ipairs(A.pieces) do for _, Q in ipairs(B.pieces) do
    for _, s in ipairs(Cu.intersect(P, Q)) do
      local p, ok = s[3], true
      if A.box and (p[1] < A.box[1] or p[1] > A.box[3] or p[2] < A.box[2] or p[2] > A.box[4]) then ok = false end
      for _, o in ipairs(pts) do if Cu.dist(o, p) < 1e-5 then ok = false end end
      if ok then pts[#pts+1] = p end
    end
  end end
  table.sort(pts, function(a, b) if abs(a[1]-b[1]) > 1e-6 then return a[1] < b[1] end return a[2] < b[2] end)
  local nm = names(m, 2)
  for i, p in ipairs(pts) do
    local n, lb = nm(i)
    if n then coordinate(n, p) end
    if K.bool(m.dot, true) then dot(sty("curve intersection", rest), p) end
    if lb then label(lb, p, nil, i) end
  end
end
-- Fadengrafik: Punkt i der ersten mit Punkt factor*i + offset der zweiten Kurve verbinden
function cmd.strings(q)
  local A, B = get(q, 1), get(q, 2)
  if not (A and B) then return end
  local m, rest = split_opts(q.opts, set("n;factor;offset;reverse;by;colormap;solution"))
  local P, Q, n = A.pieces[1], B.pieces[1], num(m.n, 36)
  local fac, off, by = num(m.factor, 1), num(m.offset, 0), m.by or "arc"
  local function at(R, x)
    if R.closed then x = x % n elseif x < -1e-9 or x > n + 1e-9 then return nil end
    if by == "arc" then return R:p(R:tofS(R:L()*x/n)) end
    return R:p(R.a + (R.b - R.a)*x/n)
  end
  local segs, cm, L = {}, nil, nil
  if m.colormap then cm, L = colormap(m.colormap); def_colors(L) end
  for i = 0, P.closed and n - 1 or n do
    local j = fac*i + off
    if on(m.reverse) then j = n - j end
    local p, r = at(P, i), at(Q, j)
    if p and r and Cu.dist(p, r) > 1e-9 then
      if cm then lines(sty("curve string,draw=" .. mapcolor(cm, i/n), rest), { { p, r } })
      else segs[#segs+1] = { p, r } end
    end
  end
  lines(sty("curve string", rest), segs)
end
-- Lichtstrahlen: einfallend, gespiegelt bzw. gebrochen
function cmd.rays(q)
  local C = get(q)
  if not C then return end
  local m, rest = split_opts(q.opts, set("light;light angle;index;n;at;incoming;length;source;solution"))
  local env = C.ctx.env
  local light = light_of(m, env)
  local eta = m.index and 1/num(m.index, 1.5, env)
  local L = m.at and places(C, m.at) or evenly(C, num(m.n, 24), "param")
  local lin, lout = num(m.incoming, 1.5, env), m.length ~= "caustic" and num(m.length, 2, env)
  local A, B = {}, {}
  for _, w in ipairs(L) do
    local p, d, r = Cu.ray(w[1], w[2], light, eta)
    if p then
      A[#A+1] = { light.point or along(p, d, -lin), p }
      if r then
        local e = lout and along(p, r, lout) or Cu.derived.caustic(w[1], light, eta, true)(w[2])
        if e and Cu.dist(e, p) < 60 then B[#B+1] = { p, e } end
      end
    end
  end
  lines(sty("curve ray", rest), A)
  lines(sty("curve ray out", rest), B)
  if light.point and K.bool(m.source, true) then dot("curve light", light.point) end
end
-- Konstruktion der Fusspunktkurve
function cmd.pedal(q)
  local C = get(q)
  if not C then return end
  local m, rest = split_opts(q.opts, set("point;name;label;labels;mark;solution"))
  local M = point(m.point, C.ctx.env) or { 0, 0 }
  local L = places(C, q.args[2])
  local nm = names(m, #L)
  for i, w in ipairs(L) do
    local p, u = w[1]:tangent(w[2])
    if p and u then
      local s = (M[1]-p[1])*u[1] + (M[2]-p[2])*u[2]
      local f = along(p, u, s)
      local over = s > 0 and 0.4 or -0.4
      lines(sty("curve tangent", rest), { { along(p, u, -over), along(f, u, over) } })
      lines(sty("curve construction", rest), { { M, f } })
      local k, d = num(m.mark, 0.16), Cu.dist(M, f)
      if d > 2*k and k > 0 then
        local v = { (M[1]-f[1])/d, (M[2]-f[2])/d }
        local g = s > 0 and -k or k
        lines("curve right angle", { { along(f, u, g), along(along(f, u, g), v, k), along(f, v, k) } })
      end
      dot("curve point", p); dot("curve foot", f)
      local n, lb = nm(i)
      if n then coordinate(n, f) end
      if lb then label(lb, f, nil, i) end
    end
  end
  dot("curve pole", M)
end
-- Abwickeln eines Fadens: Stueck auf der Kurve und straffer Teil
function cmd.unwind(q)
  local C = get(q)
  if not C then return end
  local m, rest = split_opts(q.opts, set("start;string length;name;label;labels;until;solution"))
  local L = places(C, q.args[2])
  local nm = names(m, #L)
  for i, w in ipairs(L) do
    local P, t = w[1], w[2]
    local p = P:p(t)
    local e = Cu.derived.involute(P, num(m.start, P.a, C.ctx.env), num(m["string length"], 0, C.ctx.env))(t)
    if p and e then
      if m["until"] then
        path(sty("curve thread", rest), Cu.bezfit(P, t, num(m["until"], P.b, C.ctx.env), { n = 24 }))
      end
      lines(sty("curve thread", rest), { { p, e } })
      dot("curve point", p); dot("curve foot", e)
      local n, lb = nm(i)
      if n then coordinate(n, e) end
      if lb then label(lb, e, nil, i) end
    end
  end
end

-- Kurvenscharen --------------------------------------------------------
local function clipline(p, q, box)
  local r = Cu.clip_box({ p, q }, box)
  return r[1]
end
function cmd.family(q)
  local O = K.parse(q.args[1])
  local vars = {}
  local env = env_of(vars)
  for _, it in ipairs(O.order) do
    if it.v and not ({ x = 1, y = 1, line = 1, segment = 1, circle = 1, box = 1 })[it.k] then
      local x = K.eval(it.v, env)
      if x then vars[it.k] = x end
    end
  end
  local m, rest = split_opts(q.opts, set("box;colormap;solution"))
  local kind, F, G = family(O.map, env)
  if not kind then warn("\\drawfamily braucht line, segment, circle oder x und y") return end
  local box = box_of(m.box or O.map.box, env)
  local ts = numlist(q.args[2], env)
  local cm, L
  if m.colormap then cm, L = colormap(m.colormap); def_colors(L) end
  local segs = {}
  for i, t in ipairs(ts) do
    local st = sty("curve family", rest)
    if cm then st = sty("curve family,draw=" .. mapcolor(cm, #ts > 1 and (i-1)/(#ts-1) or 0), rest) end
    if kind == "line" or kind == "segment" then
      local a, b
      if kind == "line" then
        local l = F(t)
        if l then
          local n2 = l[1]^2 + l[2]^2
          local p = { l[1]*l[3]/n2, l[2]*l[3]/n2 }
          local bx = box or { -3, -3, 3, 3 }
          local g = (abs(bx[1]) + abs(bx[2]) + abs(bx[3]) + abs(bx[4]) + sqrt(p[1]^2 + p[2]^2)) * 2 / sqrt(n2)
          local s = clipline({ p[1] - g*l[2], p[2] + g*l[1] }, { p[1] + g*l[2], p[2] - g*l[1] }, bx)
          if s then a, b = s[1], s[2] end
        end
      else
        a, b = F(t), G(t)
        if a and b and box then
          local s = clipline(a, b, box)
          a, b = s and s[1], s and s[2]
        end
      end
      if a and b then
        if cm then lines(st, { { a, b } }) else segs[#segs+1] = { a, b } end
      end
    else
      local R
      if kind == "circle" then
        local p, r = F(t), G(t)
        R = p and r and abs(r) > 1e-9 and { arc(p, { 1, 0 }, { 0, 1 }, abs(r), 0, 360) } or {}
        for _, run in ipairs(R) do for j = 2, #run do run[j][4], run[j][5] = 0, 1 end end
      else
        local s1, s2 = range(O.map["s domain"], env)
        R = Cu.bezfit(Cu.piece(function(s) return F(s, t) end, s1 or 0, s2 or 1), s1 or 0, s2 or 1, { n = 24 })
      end
      if box then R = Cu.clip_bez(R, box) end
      path(st, R)
    end
  end
  lines(sty("curve family", rest), segs)
end
-- Niveaulinien F(x,y) = c und (orthogonale) Trajektorien
local function scalar(q, m)
  local vars = {}
  return compile(q.args[1], "x,y", env_of(vars)), box_of(m.box) or { -3, -3, 3, 3 }
end
function cmd.levels(q)
  local m, rest = split_opts(q.opts, set("box;samples;colormap;solution"))
  local F, box = scalar(q, m)
  local cs, cm, L = numlist(q.args[2]), nil, nil
  if m.colormap then cm, L = colormap(m.colormap); def_colors(L) end
  for i, c in ipairs(cs) do
    local R = {}
    for _, P in ipairs(Cu.implicit(function(x, y) local v = F(x, y) return v and v - c end, box, num(m.samples, 90))) do
      for _, r in ipairs(Cu.clip_bez(Cu.bezfit(P, P.a, P.b, { n = 32 }), box)) do R[#R+1] = r end
    end
    path(sty(cm and "curve level,draw=" .. mapcolor(cm, #cs > 1 and (i-1)/(#cs-1) or 0) or "curve level", rest), R)
  end
end
function cmd.trajectories(q)
  local m, rest = split_opts(q.opts, set("box;angle;length;solution;dot"))
  local F, box = scalar(q, m)
  local w = rad(num(m.angle, 90))
  local cw, sw = math.cos(w), math.sin(w)
  local size = math.max(box[3]-box[1], box[4]-box[2])
  local h, Lmax = size/300, num(m.length, 6*size)
  local e = size*1e-6
  local function dir(p)
    local a, b, c, d = F(p[1]+e, p[2]), F(p[1]-e, p[2]), F(p[1], p[2]+e), F(p[1], p[2]-e)
    if not (a and b and c and d) then return nil end
    local gx, gy = a - b, c - d
    local n = sqrt(gx*gx + gy*gy)
    if n ~= n or n < 1e-14 then return nil end
    local tx, ty = gy/n, -gx/n                 -- Richtung der Niveaulinie
    return { cw*tx - sw*ty, sw*tx + cw*ty }
  end
  for _, p0 in ipairs(points(q.args[2])) do
    for _, sg in ipairs({ 1, -1 }) do
      local p, run, s = p0, { p0 }, 0
      local d = dir(p)
      while d and s < Lmax do
        local st = sg*h
        local k2 = dir({ p[1] + st/2*d[1], p[2] + st/2*d[2] })
        local k3 = k2 and dir({ p[1] + st/2*k2[1], p[2] + st/2*k2[2] })
        local k4 = k3 and dir({ p[1] + st*k3[1], p[2] + st*k3[2] })
        if not k4 or d[1]*k4[1] + d[2]*k4[2] < 0.3 then break end   -- singulaere Stelle
        local r = { p[1] + st/6*(d[1] + 2*k2[1] + 2*k3[1] + k4[1]), p[2] + st/6*(d[2] + 2*k2[2] + 2*k3[2] + k4[2]) }
        local dr = dir(r)
        if not dr then break end
        run[#run+1] = { { p[1] + st/3*d[1], p[2] + st/3*d[2] }, { r[1] - st/3*dr[1], r[2] - st/3*dr[2] }, r, 0, 1 }
        p, d, s = r, dr, s + h
        if r[1] < box[1] or r[1] > box[3] or r[2] < box[2] or r[2] > box[4] then break end
        if s > 5*h and Cu.dist(r, p0) < 0.6*h then break end          -- geschlossen
      end
      if #run > 1 then path(sty("curve trajectory", rest), Cu.clip_bez({ run }, box)) end
    end
    if on(m.dot) then dot("curve point", p0) end
  end
end

------------------------------------------------------------------------
-- Einstieg
------------------------------------------------------------------------
local cmdlibs = { roulette = "roulettes", drawlinkage = "linkages", bezierconstruction = "bezier",
  bezierpolygon = "bezier", bezierhodograph = "bezier", bezierbasis = "bezier", beziersplit = "bezier",
  bezierelevate = "bezier", bezierinterpolant = "bezier", frame = "space", spaceplane = "space", spacesurface = "space",
  spacetube = "space", spaceprojection = "space", spaceaxes = "space" }
function T.run(q)
  out, bb = {}, { math.huge, math.huge, -math.huge, -math.huge }
  q.args = q.args or {}
  q.defs = q.defs or {}
  T.view = q.view
  if K.parse(q.opts).map.halo then require("hhgym-curves-space")(T) end
  if not cmd[q.cmd] and cmdlibs[q.cmd] then require((cmdlibs[q.cmd] == "bezier" and "hhgym-numerics-" or "hhgym-curves-") .. cmdlibs[q.cmd])(T) end
  local m = K.parse(q.opts).map
  placing = Pl.read(m.pos, m.dist, function(s) warn(s) end)
  local ok, err = xpcall(cmd[q.cmd], debug.traceback, q)
  for _, n in ipairs(ok and placing and placing:unused() or {}) do warn("pos/dist: eine Beschriftung " .. n .. " gibt es hier nicht") end
  if not ok then warn("interner Fehler bei " .. q.cmd .. ": " .. tostring(err)); out = {} end
  -- Loesungen ausblenden: Platz und benannte Punkte bleiben
  if K.parse(q.opts).map.solution and not q.solutions then
    local keep = {}
    for _, l in ipairs(out) do if l:sub(1, 11) == "\\coordinate" then keep[#keep+1] = l end end
    if bb[1] <= bb[3] then
      keep[#keep+1] = "\\path (" .. f4(bb[1]) .. "," .. f4(bb[2]) .. ") rectangle (" .. f4(bb[3]) .. "," .. f4(bb[4]) .. ");"
    end
    out = keep
  end
  local f = assert(io.open(q.outfile, "w"))
  f:write(K.cachehead(q.hash), "\n", table.concat(out, "\n"), "\n")
  f:close()
end

------------------------------------------------------------------------
-- 5. Werte
------------------------------------------------------------------------
local memo = {}
local function count(C, f)
  local n = 0
  for _, P in ipairs(C.pieces) do n = n + #Cu[f](P) end
  return n
end
local global = {
  length = function(C) local s = 0 for _, P in ipairs(C.pieces) do s = s + P:L() end return s end,
  area = function(C) local s = 0 for _, P in ipairs(C.pieces) do s = s + Cu.area(P) end return abs(s) end,
  ["signed area"] = function(C) local s = 0 for _, P in ipairs(C.pieces) do s = s + Cu.area(P) end return s end,
  ["centroid x"] = function(C) local _, c = Cu.area(C.pieces[1]) return c and c[1] end,
  ["centroid y"] = function(C) local _, c = Cu.area(C.pieces[1]) return c and c[2] end,
  pieces = function(C) return #C.pieces end,
  start = function(C) return C.pieces[1].a end,
  ["end"] = function(C) return C.pieces[1].b end,
  vertices = function(C) return count(C, "vertices") end,
  inflections = function(C) return count(C, "inflections") end,
  cusps = function(C) return count(C, "cusps") end,
  nodes = function(C)
    local n = 0
    for i, P in ipairs(C.pieces) do for j = i, #C.pieces do n = n + #Cu.intersect(P, C.pieces[j]) end end
    return n
  end,
  -- Umlaufzahl der Tangente
  turning = function(C)
    local P, s, last = C.pieces[1], 0, nil
    for i = 0, 720 do
      local _, u = P:tangent(P.a + (P.b - P.a)*(i + 0.31)/720.31)
      if u then
        if last then s = s + math.atan(last[1]*u[2] - last[2]*u[1], last[1]*u[1] + last[2]*u[2]) end
        last = u
      end
    end
    if P.closed then return floor(s/(2*pi) + 0.5) end
    return s/(2*pi)
  end,
}
local localv = {
  x = function(_, P, t) local p = P:p(t) return p and p[1] end,
  y = function(_, P, t) local p = P:p(t) return p and p[2] end,
  z = function(_, P, t) local p = P:p(t) return p and p[3] end,
  t = function(_, _, t) return t end,
  arc = function(_, P, t) return P:S(t) end,
  speed = function(_, P, t) return P:speed(t) end,
  slope = function(_, P, t) local _, u = P:tangent(t) return u and u[2]/u[1] end,
  angle = function(_, P, t) local _, u = P:tangent(t) return u and deg(math.atan(u[2], u[1])) end,
  curvature = function(C, P, t) return quantity.curvature(P, t, C.space) end,
  torsion = function(C, P, t) return quantity.torsion(P, t, C.space) end,
  radius = function(C, P, t) local k = quantity.curvature(P, t, C.space) return k and abs(1/k) end,
  ["center x"] = function(_, P, t) local _, c = P:kappa(t) return c and c[1] end,
  ["center y"] = function(_, P, t) local _, c = P:kappa(t) return c and c[2] end,
}
-- key: "length", "curvature at 30", "name", "formula", "equation"
function T.value(defs, name, key, lang)
  local id = { name }
  for _, d in ipairs(defs) do id[#id+1] = d[1] .. "=" .. d[2] end
  id = table.concat(id, "\1")
  local C = memo[id]
  if C == nil then C = lookup(defs, name, #defs) or false; memo[id] = C end
  if not C then return "\\cvtext{??}" end
  key = trim(key)
  if key == "name" or key == "formula" or key == "equation" then
    local e = C.entry
    local s = e and (key == "name" and (lang == "en" and e.en or e.de) or e[key])
    return "\\cvtext{" .. (s or "??") .. "}"
  end
  local v
  local q, at = key:match("^(.-)%s+at%s+(.+)$")
  if q and localv[q] then
    local w = places(C, at)[1]
    if w then v = localv[q](C, w[1], w[2]) end
  elseif global[key] then v = global[key](C)
  else warn("Wert '" .. key .. "' unbekannt") end
  if not v or v ~= v or abs(v) == math.huge then return "\\cvtext{??}" end
  return "\\cvnum{" .. K.fmt(v, 6) .. "}"
end
-- Namen aller Katalogkurven (durch Kommas getrennt)
function T.names(space)
  local r = {}
  for _, n in ipairs(cat.order) do if (cat.list[n].space or false) == space then r[#r+1] = n end end
  return table.concat(r, ",")
end
function T.params(name)
  local e, r = cat.list[name], {}
  for _, d in ipairs(e and e.par or {}) do r[#r+1] = d[1] .. "=" .. d[2] end
  return table.concat(r, ", ")
end

return T
