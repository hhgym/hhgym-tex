-- tikz-solids.lua -- Koerper, Polyeder, Schnitte und Netze auf luadraw
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Aufsatz auf luadraw (Patrick Fradin): Koerperkatalog, Abwandlungen
-- (Abstumpfen, Kantenbrechen, Dual, Pyramidenaufsatz, Rahmen), Licht,
-- ebene Schnitte, Netze, Werte (Volumen, Oberflaeche, Ecken/Kanten/Flaechen),
-- Beschriftung.  Die TeX-Seite (tikz-solids.sty) reicht die Optionen als
-- Zeichenketten durch; dieses Modul kann auch direkt in luadraw-Umgebungen
-- benutzt werden:  local sol = require 'tikz-solids'

local ld = luadraw
if (ld == nil) or (ld.graph3d == nil) then
  error("tikz-solids: luadraw must be loaded with option 3d")
end
local pt3d = ld.pt3d
local M = pt3d.M
local cpx = ld.cpx
local Zc = cpx.Z
local poly = require 'luadraw_polyhedrons'
pcall(require, 'luadraw_cvx_polyhedra_nets')

local S = {version = '0.1'}
S.values = {}      -- Werte je Koerpername
S.points = {}      -- benannte Punkte (global ueber das Dokument)
S.registry = {}    -- benannte Koerper (fuer Netze ausserhalb der Szene)

local floor, sqrt, abs, cos, sin, pi = math.floor, math.sqrt, math.abs, math.cos, math.sin, math.pi
local unpack = table.unpack or unpack

local function warn(msg)
  texio.write_nl("term and log", "tikz-solids warning: " .. msg)
end
S.warn = warn

----------------------------------------------------------------------------
-- Vektoren
----------------------------------------------------------------------------
local function V(x, y, z) return M(x, y, z) end
local function add(a, b) return M(a.x + b.x, a.y + b.y, a.z + b.z) end
local function sub(a, b) return M(a.x - b.x, a.y - b.y, a.z - b.z) end
local function mul(k, a) return M(k * a.x, k * a.y, k * a.z) end
local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end
local function cross(a, b)
  return M(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
end
local function norm(a) return sqrt(dot(a, a)) end
local function unit(a)
  local n = norm(a)
  if n < 1e-14 then return M(0, 0, 0) end
  return mul(1 / n, a)
end
local function lerp(a, b, t) return add(a, mul(t, sub(b, a))) end
local function centroid(L)
  local x, y, z = 0, 0, 0
  for _, p in ipairs(L) do x = x + p.x; y = y + p.y; z = z + p.z end
  local n = #L
  return M(x / n, y / n, z / n)
end
-- Normale (Newell), nicht normiert
local function newell(L)
  local nx, ny, nz = 0, 0, 0
  local n = #L
  for i = 1, n do
    local a, b = L[i], L[i % n + 1]
    nx = nx + (a.y - b.y) * (a.z + b.z)
    ny = ny + (a.z - b.z) * (a.x + b.x)
    nz = nz + (a.x - b.x) * (a.y + b.y)
  end
  return M(nx, ny, nz)
end
S.vec = {add = add, sub = sub, mul = mul, dot = dot, cross = cross, norm = norm,
  unit = unit, centroid = centroid, newell = newell}

----------------------------------------------------------------------------
-- Zerlegen der Optionen
----------------------------------------------------------------------------
local function trim(s) return (tostring(s):gsub("^%s+", ""):gsub("%s+$", "")) end

-- teilt an Kommas der obersten Ebene ({}, (), [] werden respektiert)
local function splitlist(s, sep)
  sep = sep or ","
  local out, depth, cur = {}, 0, {}
  s = s or ""
  for ch in s:gmatch(".") do
    if ch == "{" or ch == "(" or ch == "[" then depth = depth + 1
    elseif ch == "}" or ch == ")" or ch == "]" then depth = depth - 1 end
    if ch == sep and depth == 0 then
      out[#out + 1] = trim(table.concat(cur)); cur = {}
    else
      cur[#cur + 1] = ch
    end
  end
  local last = trim(table.concat(cur))
  if last ~= "" or #out > 0 then out[#out + 1] = last end
  local res = {}
  for _, v in ipairs(out) do if v ~= "" then res[#res + 1] = v end end
  return res
end
S.splitlist = splitlist

local function stripbraces(s)
  s = trim(s)
  while s:sub(1, 1) == "{" and s:sub(-1) == "}" do
    -- nur entfernen, wenn die Klammern zusammengehoeren
    local depth, ok = 0, true
    for i = 1, #s do
      local c = s:sub(i, i)
      if c == "{" then depth = depth + 1 elseif c == "}" then depth = depth - 1 end
      if depth == 0 and i < #s then ok = false; break end
    end
    if not ok then break end
    s = trim(s:sub(2, -2))
  end
  return s
end
S.stripbraces = stripbraces

local function normkey(k)
  return (trim(k):lower():gsub("%s+", " "))
end

-- "a=1, fill=red, edges" -> {a='1', fill='red', edges=true}, Liste der Reihenfolge
local function parsekeys(s)
  local t, order = {}, {}
  for _, item in ipairs(splitlist(s or "")) do
    local k, v = item:match("^([^=]+)=(.*)$")
    if k then
      k = normkey(k); v = stripbraces(v)
    else
      k = normkey(item); v = true
    end
    t[k] = v; order[#order + 1] = k
  end
  return t, order
end
S.parsekeys = parsekeys

-- Ausdruecke (Lua-Syntax, Winkel im Bogenmass; sind/cosd/tand in Grad)
local mathenv = {}
for k, v in pairs(math) do mathenv[k] = v end
mathenv.pi = math.pi
mathenv.e = math.exp(1)
mathenv.sind = function(x) return math.sin(x * pi / 180) end
mathenv.cosd = function(x) return math.cos(x * pi / 180) end
mathenv.tand = function(x) return math.tan(x * pi / 180) end
mathenv.sqrt = math.sqrt
mathenv.ln = math.log
mathenv.pow = function(a, b) return a ^ b end
mathenv.sinh = function(x) return (math.exp(x) - math.exp(-x)) / 2 end
mathenv.cosh = function(x) return (math.exp(x) + math.exp(-x)) / 2 end
mathenv.tanh = function(x) local a, b = math.exp(x), math.exp(-x); return (a - b) / (a + b) end
mathenv.sign = function(x) if x > 0 then return 1 elseif x < 0 then return -1 else return 0 end end
S.mathenv = mathenv

local exprcache = {}
local function compile(expr, args)
  local key = (args or "") .. "|" .. expr
  local f = exprcache[key]
  if f then return f end
  local code
  if args then
    code = "return function(" .. args .. ") return " .. expr .. " end"
  else
    code = "return " .. expr
  end
  local chunk, err = load(code, "=tikz-solids", "t", mathenv)
  if not chunk then error("tikz-solids: cannot read expression '" .. expr .. "': " .. tostring(err)) end
  local ok, res = pcall(chunk)
  if not ok then error("tikz-solids: error in expression '" .. expr .. "': " .. tostring(res)) end
  if args then exprcache[key] = res; return res end
  return res
end
S.compile = compile

local function num(v, default)
  if v == nil or v == true then return default end
  if type(v) == "number" then return v end
  v = stripbraces(v)
  if v == "" then return default end
  local n = tonumber(v)
  if n then return n end
  local ok, r = pcall(compile, v)
  if ok and type(r) == "number" then return r end
  warn("not a number: '" .. v .. "'")
  return default
end
S.num = num

local function numlist(v)
  local out = {}
  if v == nil or v == true then return out end
  v = stripbraces(v):gsub("^%((.*)%)$", "%1")
  for _, x in ipairs(splitlist(v)) do out[#out + 1] = num(x, 0) end
  return out
end
S.numlist = numlist

local function bool(v, default)
  if v == nil then return default end
  if v == true then return true end
  v = trim(v):lower()
  if v == "true" or v == "yes" or v == "on" or v == "1" or v == "ja" then return true end
  if v == "false" or v == "no" or v == "off" or v == "0" or v == "none" or v == "nein" then return false end
  return default
end
S.bool = bool

----------------------------------------------------------------------------
-- Farben ueber TeX (xcolor) nach RGB
----------------------------------------------------------------------------
local colorcache = {}
local function rgb(c)
  if c == nil then return nil end
  if type(c) == "table" then return c end
  c = trim(c)
  if colorcache[c] then return colorcache[c] end
  local res
  if tex and tex.runtoks and token and token.set_macro then
    token.set_macro("tsolidsColorIn", c)
    local ok = pcall(tex.runtoks, function()
      tex.sprint("\\tsolidsToRGB")
    end)
    local s = ok and token.get_macro("tsolidsColorOut") or nil
    if s then
      local r, g, b = s:match("([%d%.]+),([%d%.]+),([%d%.]+)")
      if r then res = {tonumber(r), tonumber(g), tonumber(b)} end
    end
  end
  if not res then
    warn("unknown color '" .. c .. "', using gray")
    res = {0.6, 0.6, 0.6}
  end
  colorcache[c] = res
  return res
end
S.rgb = rgb
local function rgbstr(t)
  return string.format("{rgb,1:red,%.4f;green,%.4f;blue,%.4f}", t[1], t[2], t[3])
end
S.rgbstr = rgbstr

----------------------------------------------------------------------------
-- Polyeder: {vertices={pt3d}, facets={{i,j,k,...}}}
----------------------------------------------------------------------------
local function keyof(p, eps)
  eps = eps or 1e-6
  return string.format("%d;%d;%d", floor(p.x / eps + 0.5), floor(p.y / eps + 0.5), floor(p.z / eps + 0.5))
end

-- Facettenliste (Punkte) -> Polyeder, gleiche Punkte werden verschmolzen
local function facets2poly(F, eps)
  local verts, idx, faces = {}, {}, {}
  for _, f in ipairs(F) do
    local face, last = {}, nil
    for _, p in ipairs(f) do
      local k = keyof(p, eps)
      local i = idx[k]
      if not i then verts[#verts + 1] = p; i = #verts; idx[k] = i end
      if i ~= last then face[#face + 1] = i; last = i end
    end
    if #face > 1 and face[1] == face[#face] then table.remove(face) end
    if #face >= 3 then faces[#faces + 1] = face end
  end
  return {vertices = verts, facets = faces}
end
S.facets2poly = facets2poly

local function poly2facets(P)
  local out = {}
  for i, f in ipairs(P.facets) do
    local L = {}
    for j, k in ipairs(f) do L[j] = P.vertices[k] end
    out[i] = L
  end
  return out
end
S.poly2facets = poly2facets

local function facepts(P, f)
  local L = {}
  for j, k in ipairs(f) do L[j] = P.vertices[k] end
  return L
end

local function copypoly(P)
  local Q = {vertices = {}, facets = {}}
  for i, v in ipairs(P.vertices) do Q.vertices[i] = M(v.x, v.y, v.z) end
  for i, f in ipairs(P.facets) do
    local g = {}
    for j, k in ipairs(f) do g[j] = k end
    Q.facets[i] = g
  end
  return Q
end
S.copypoly = copypoly

-- Mittelpunkt (Mittel der Ecken)
local function polycenter(P) return centroid(P.vertices) end

-- Facetten nach aussen orientieren (fuer konvexe/sternfoermige Koerper)
local function orient_outward(P, C)
  C = C or polycenter(P)
  for i, f in ipairs(P.facets) do
    local L = facepts(P, f)
    if dot(newell(L), sub(centroid(L), C)) < 0 then
      local g = {}
      for j = #f, 1, -1 do g[#g + 1] = f[j] end
      P.facets[i] = g
    end
  end
  return P
end
S.orient_outward = orient_outward

-- Kanten: Schluessel "i;j" (i<j) -> {i, j, Flaechen...}
local function edgemap(P)
  local E, order = {}, {}
  for fi, f in ipairs(P.facets) do
    local n = #f
    for j = 1, n do
      local a, b = f[j], f[j % n + 1]
      local i1, i2 = a, b
      if i1 > i2 then i1, i2 = i2, i1 end
      local k = i1 .. ";" .. i2
      local e = E[k]
      if not e then e = {i1, i2, faces = {}}; E[k] = e; order[#order + 1] = e end
      e.faces[#e.faces + 1] = fi
    end
  end
  return order
end
S.edgemap = edgemap

-- Volumen und Oberflaeche
local function volume(P)
  local v = 0
  for _, f in ipairs(P.facets) do
    local a = P.vertices[f[1]]
    for j = 2, #f - 1 do
      local b, c = P.vertices[f[j]], P.vertices[f[j + 1]]
      v = v + dot(a, cross(b, c))
    end
  end
  return abs(v) / 6
end
local function area(P)
  local s = 0
  for _, f in ipairs(P.facets) do s = s + norm(newell(facepts(P, f))) / 2 end
  return s
end
S.volume, S.area = volume, area

----------------------------------------------------------------------------
-- Transformationen
----------------------------------------------------------------------------
local function rotx(p, a) local c, s = cos(a), sin(a); return M(p.x, c * p.y - s * p.z, s * p.y + c * p.z) end
local function roty(p, a) local c, s = cos(a), sin(a); return M(c * p.x + s * p.z, p.y, -s * p.x + c * p.z) end
local function rotz(p, a) local c, s = cos(a), sin(a); return M(c * p.x - s * p.y, s * p.x + c * p.y, p.z) end
-- Drehung um Achse u (durch 0) um Winkel a (Rodrigues)
local function rotaxis(p, u, a)
  u = unit(u)
  local c, s = cos(a), sin(a)
  return add(add(mul(c, p), mul(s, cross(u, p))), mul((1 - c) * dot(u, p), u))
end
S.rotaxis = rotaxis

local function mappoly(P, f)
  for i, v in ipairs(P.vertices) do P.vertices[i] = f(v) end
  return P
end

----------------------------------------------------------------------------
-- Grundkoerper
----------------------------------------------------------------------------
local function regpoly(n, r, z, phase)
  local L = {}
  phase = phase or 0
  for k = 0, n - 1 do
    local t = phase + 2 * pi * k / n
    L[#L + 1] = M(r * cos(t), r * sin(t), z or 0)
  end
  return L
end

-- Umkreisradius des regelmaessigen n-Ecks aus Seite a
local function circumr(n, a) return a / (2 * sin(pi / n)) end

local function prism_from(base, top, open)
  -- base, top: gleich lange Listen, base gegen den Uhrzeigersinn von unten gesehen ... wird orientiert
  local n = #base
  local verts, faces = {}, {}
  for i = 1, n do verts[i] = base[i] end
  for i = 1, n do verts[n + i] = top[i] end
  if not open then
    local b, t = {}, {}
    for i = n, 1, -1 do b[#b + 1] = i end
    for i = 1, n do t[#t + 1] = n + i end
    faces[#faces + 1] = b; faces[#faces + 1] = t
  end
  for i = 1, n do
    local j = i % n + 1
    faces[#faces + 1] = {i, j, n + j, n + i}
  end
  return {vertices = verts, facets = faces}
end

local function pyramid_from(base, apex, open)
  local n = #base
  local verts, faces = {}, {}
  for i = 1, n do verts[i] = base[i] end
  verts[n + 1] = apex
  if not open then
    local b = {}
    for i = n, 1, -1 do b[#b + 1] = i end
    faces[#faces + 1] = b
  end
  for i = 1, n do faces[#faces + 1] = {i, i % n + 1, n + 1} end
  return {vertices = verts, facets = faces}
end

-- Rotationsflaeche aus Profil {(r,z)}; Pol (r=0) wird zu einem Punkt
local function revolve(profile, n, closebottom, closetop, phase)
  phase = phase or 0
  local verts, faces, rings = {}, {}, {}
  for i, rz in ipairs(profile) do
    local r, z = rz[1], rz[2]
    if abs(r) < 1e-12 then
      verts[#verts + 1] = M(0, 0, z)
      rings[i] = {pole = #verts}
    else
      local ring = {}
      for k = 0, n - 1 do
        local t = phase + 2 * pi * k / n
        verts[#verts + 1] = M(r * cos(t), r * sin(t), z)
        ring[k + 1] = #verts
      end
      rings[i] = ring
    end
  end
  for i = 1, #profile - 1 do
    local A, B = rings[i], rings[i + 1]
    for k = 1, n do
      local k2 = k % n + 1
      if A.pole and B.pole then
      elseif A.pole then
        faces[#faces + 1] = {A.pole, B[k2], B[k]}
      elseif B.pole then
        faces[#faces + 1] = {A[k], A[k2], B.pole}
      else
        faces[#faces + 1] = {A[k], A[k2], B[k2], B[k]}
      end
    end
  end
  local first, last = rings[1], rings[#profile]
  if closebottom and not first.pole then
    local f = {}
    for k = n, 1, -1 do f[#f + 1] = first[k] end
    faces[#faces + 1] = f
  end
  if closetop and not last.pole then
    local f = {}
    for k = 1, n do f[#f + 1] = last[k] end
    faces[#faces + 1] = f
  end
  return {vertices = verts, facets = faces}
end
S.revolve = revolve

-- Flaeche aus Gitter (u,v) -> pt3d
local function gridsurface(f, u1, u2, v1, v2, nu, nv, wrapu, wrapv)
  local verts, faces, id = {}, {}, {}
  local mu = wrapu and nu or nu + 1
  local mv = wrapv and nv or nv + 1
  for i = 0, mu - 1 do
    id[i] = {}
    local u = u1 + (u2 - u1) * i / nu
    for j = 0, mv - 1 do
      local v = v1 + (v2 - v1) * j / nv
      local p = f(u, v)
      verts[#verts + 1] = p
      id[i][j] = #verts
    end
  end
  for i = 0, nu - 1 do
    local i2 = i + 1
    if wrapu then i2 = i2 % nu end
    for j = 0, nv - 1 do
      local j2 = j + 1
      if wrapv then j2 = j2 % nv end
      local a, b, c, d = id[i][j], id[i2][j], id[i2][j2], id[i][j2]
      local pa, pb, pc, pd = verts[a], verts[b], verts[c], verts[d]
      -- entartete Vierecke (Pole) zu Dreiecken
      local q, last = {}, nil
      for _, k in ipairs({a, b, c, d}) do
        local p = verts[k]
        local dup = false
        for _, k2 in ipairs(q) do if norm(sub(verts[k2], p)) < 1e-10 then dup = true end end
        if not dup then q[#q + 1] = k end
      end
      if #q >= 3 then
        -- nichtebene Vierecke in zwei Dreiecke teilen
        if #q == 4 then
          local n1 = newell({pa, pb, pc})
          local planar = abs(dot(unit(n1), sub(pd, pa))) < 1e-6 * (1 + norm(sub(pc, pa)))
          if planar then faces[#faces + 1] = q
          else faces[#faces + 1] = {q[1], q[2], q[3]}; faces[#faces + 1] = {q[1], q[3], q[4]} end
        else
          faces[#faces + 1] = q
        end
      end
    end
  end
  return {vertices = verts, facets = faces}
end
S.gridsurface = gridsurface

-- Ikosaeder-Geode
local function geodesic(r, freq)
  local I = poly.icosahedron(M(0, 0, 0), M(0, 0, 1))
  local F = {}
  for _, f in ipairs(I.facets) do
    local A, B, C = I.vertices[f[1]], I.vertices[f[2]], I.vertices[f[3]]
    local P = function(i, j) -- i Schritte Richtung B, j Richtung C
      local p = add(A, add(mul(i / freq, sub(B, A)), mul(j / freq, sub(C, A))))
      return mul(r, unit(p))
    end
    for i = 0, freq - 1 do
      for j = 0, freq - 1 - i do
        F[#F + 1] = {P(i, j), P(i + 1, j), P(i, j + 1)}
        if i + j < freq - 1 then
          F[#F + 1] = {P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)}
        end
      end
    end
  end
  local G = facets2poly(F, 1e-7)
  return orient_outward(G, M(0, 0, 0))
end

-- Polyeder aus luadraw_polyhedrons auf Kantenlaenge a bringen
local function scaled_ld(fn, a, rad)
  local P = poly[fn](nil, nil)
  if P == nil then error("tikz-solids: luadraw polyhedron '" .. fn .. "' not found") end
  P = copypoly(P)
  local C = polycenter(P)
  mappoly(P, function(v) return sub(v, C) end)
  local E = edgemap(P)
  local len = norm(sub(P.vertices[E[1][1]], P.vertices[E[1][2]]))
  local k
  if rad then
    local R = norm(P.vertices[1]); k = rad / R
  else
    k = a / len
  end
  mappoly(P, function(v) return mul(k, v) end)
  return orient_outward(P, M(0, 0, 0))
end

local archimedean = {
  cuboctahedron = "cuboctahedron", icosidodecahedron = "icosidodecahedron",
  truncatedtetrahedron = "truncatedtetrahedron", truncatedcube = "truncatedcube",
  truncatedoctahedron = "truncatedoctahedron", truncateddodecahedron = "truncateddodecahedron",
  truncatedicosahedron = "truncatedicosahedron", rhombicuboctahedron = "rhombicuboctahedron",
  rhombicosidodecahedron = "rhombicosidodecahedron", truncatedcuboctahedron = "truncatedcuboctahedron",
  truncatedicosidodecahedron = "truncatedicosidodecahedron", snubcube = "lsnubcube",
  snubdodecahedron = "lsnubdodecahedron", snubcuberight = "rsnubcube",
  snubdodecahedronright = "rsnubdodecahedron",
  smallstellateddodecahedron = "small_stellated_dodecahedron",
  octahemioctahedron = "octahemioctahedron",
}

-- deutsche/alternative Namen
local aliases = {
  wuerfel = "cube", ["würfel"] = "cube", hexahedron = "cube", quader = "cuboid", box = "cuboid",
  tetraeder = "tetrahedron", oktaeder = "octahedron", octaeder = "octahedron",
  dodekaeder = "dodecahedron", ikosaeder = "icosahedron",
  prisma = "prism", pyramide = "pyramid", zylinder = "cylinder", kegel = "cone",
  kugel = "sphere", halbkugel = "hemisphere", torus = "torus",
  kegelstumpf = "frustum", pyramidenstumpf = "truncatedpyramid", conefrustum = "frustum",
  truncatedcone = "frustum", kugelkappe = "cap", sphericalcap = "cap", calotte = "cap",
  hohlzylinder = "tube", ring = "tube", hollowcylinder = "tube",
  antiprisma = "antiprism", doppelpyramide = "bipyramid", geode = "geodesic",
  geodesicsphere = "geodesic", parallelepiped = "parallelepiped", spat = "parallelepiped",
  rotationskoerper = "revolution", surfaceofrevolution = "revolution",
  funktion = "surface", function_ = "surface", graph = "surface",
  parametric = "parametric", parameterflaeche = "parametric",
  custom = "custom", file = "file", obj = "file", off = "file",
  regulartetrahedron = "tetrahedron", truncatedicosahedronball = "truncatedicosahedron",
  football = "truncatedicosahedron", fussball = "truncatedicosahedron",
  kuboktaeder = "cuboctahedron", ikosidodekaeder = "icosidodecahedron",
  keil = "wedge", sattel = "saddle", wedge = "wedge",
}

local function canon(name)
  local n = trim(name):lower():gsub("[%s%-_]", "")
  return aliases[n] or n
end
S.canon = canon

-- Liste von 2D-/3D-Punkten "(x,y),(x,y)" oder "{x,y},{x,y}"
local function pointlist2d(s)
  local out = {}
  for _, it in ipairs(splitlist(stripbraces(s))) do
    local l = numlist(it)
    out[#out + 1] = {l[1] or 0, l[2] or 0, l[3]}
  end
  return out
end

-- Datei lesen (obj oder off)
local function readfile(name)
  local path = name
  if kpse and kpse.find_file then path = kpse.find_file(name, "tex") or kpse.find_file(name) or name end
  local fh = io.open(path, "r")
  if not fh then error("tikz-solids: cannot open file " .. name) end
  local txt = fh:read("*a"); fh:close()
  local verts, faces = {}, {}
  if name:lower():match("%.off$") then
    local toks = {}
    for line in txt:gmatch("[^\n]+") do
      line = line:gsub("#.*", "")
      for t in line:gmatch("%S+") do toks[#toks + 1] = t end
    end
    local p = 1
    if toks[p]:upper():match("OFF") then p = p + 1 end
    local nv, nf = tonumber(toks[p]), tonumber(toks[p + 1]); p = p + 3
    for i = 1, nv do verts[i] = M(tonumber(toks[p]), tonumber(toks[p + 1]), tonumber(toks[p + 2])); p = p + 3 end
    for i = 1, nf do
      local k = tonumber(toks[p]); p = p + 1
      local f = {}
      for j = 1, k do f[j] = tonumber(toks[p]) + 1; p = p + 1 end
      faces[i] = f
      -- evtl. Farbe am Zeilenende wird ignoriert (Zeilenstruktur geht verloren) -> nur reine OFF-Dateien
    end
  else
    for line in txt:gmatch("[^\n]+") do
      local x, y, z = line:match("^v%s+(%S+)%s+(%S+)%s+(%S+)")
      if x then verts[#verts + 1] = M(tonumber(x), tonumber(y), tonumber(z))
      elseif line:match("^f%s") then
        local f = {}
        for t in line:gmatch("%s(%-?%d+)[^%s]*") do
          local k = tonumber(t)
          if k < 0 then k = #verts + 1 + k end
          f[#f + 1] = k
        end
        faces[#faces + 1] = f
      end
    end
  end
  return {vertices = verts, facets = faces}
end

-- Grundflaeche fuer Netze: Nummer oder "bottom" (tiefste Flaeche, Vorgabe)
function S.rootface(P, v)
  if v ~= nil and v ~= true and trim(v) ~= "bottom" then return floor(num(v, 1)) end
  local best, bz = 1, math.huge
  for i, f in ipairs(P.facets) do
    local z = centroid(facepts(P, f)).z
    if z < bz - 1e-9 then best, bz = i, z end
  end
  return best
end

-- Hauptfunktion: Grundkoerper erzeugen
-- liefert P und Info {smooth=bool, names={...}, axis=...}
function S.build(kind, o)
  o = o or {}
  local k = canon(kind)
  local info = {smooth = false, kind = k}
  local P
  local a = num(o.a, nil)
  if k == "cube" then
    a = a or 2
    P = prism_from({M(0, 0, 0), M(a, 0, 0), M(a, a, 0), M(0, a, 0)},
                   {M(0, 0, a), M(a, 0, a), M(a, a, a), M(0, a, a)})
    info.names = {"A", "B", "C", "D", "E", "F", "G", "H"}
  elseif k == "cuboid" then
    local x, y, z = num(o.a, 3), num(o.b, 2), num(o.c, 1.5)
    P = prism_from({M(0, 0, 0), M(x, 0, 0), M(x, y, 0), M(0, y, 0)},
                   {M(0, 0, z), M(x, 0, z), M(x, y, z), M(0, y, z)})
    info.names = {"A", "B", "C", "D", "E", "F", "G", "H"}
  elseif k == "parallelepiped" then
    local u = numlist(o.u or "3,0,0"); local v = numlist(o.v or "1,2,0"); local w = numlist(o.w or "0.5,0.5,2")
    local U, Vv, W = M(u[1], u[2], u[3]), M(v[1], v[2], v[3]), M(w[1], w[2], w[3])
    local O = M(0, 0, 0)
    P = prism_from({O, U, add(U, Vv), Vv}, {W, add(U, W), add(add(U, Vv), W), add(Vv, W)})
    info.names = {"A", "B", "C", "D", "E", "F", "G", "H"}
  elseif k == "tetrahedron" then
    a = a or 2.5
    local r = a / sqrt(3)
    local h = a * sqrt(2 / 3)
    local base = regpoly(3, r, 0, -pi / 2)
    P = pyramid_from(base, M(0, 0, h))
    info.names = {"A", "B", "C", "D"}
  elseif k == "octahedron" then
    a = a or 2.5
    local r = a / sqrt(2)
    local verts = {M(r, 0, 0), M(0, r, 0), M(-r, 0, 0), M(0, -r, 0), M(0, 0, r), M(0, 0, -r)}
    P = {vertices = verts, facets = {{1, 2, 5}, {2, 3, 5}, {3, 4, 5}, {4, 1, 5}, {2, 1, 6}, {3, 2, 6}, {4, 3, 6}, {1, 4, 6}}}
  elseif k == "dodecahedron" then
    P = scaled_ld("dodecahedron", a or 1.4)
  elseif k == "icosahedron" then
    P = scaled_ld("icosahedron", a or 1.8)
  elseif archimedean[k] then
    P = scaled_ld(archimedean[k], a or 1)
  elseif k == "prism" or k == "extrusion" then
    local h = num(o.h, 2)
    local base
    if o.base then
      base = {}
      for _, p in ipairs(pointlist2d(o.base)) do base[#base + 1] = M(p[1], p[2], 0) end
      -- gegen den Uhrzeigersinn
      if newell(base).z < 0 then local b = {}; for i = #base, 1, -1 do b[#b + 1] = base[i] end; base = b end
    else
      local n = floor(num(o.n, 6))
      local r = num(o.r, nil) or circumr(n, a or 1)
      base = regpoly(n, r, 0, num(o.phase, 0) * pi / 180 - pi / 2 - pi / n)
    end
    local d = o.direction and numlist(o.direction) or {0, 0, 1}
    local dv = mul(h / ((d[3] ~= 0) and d[3] or 1), M(d[1], d[2], d[3]))
    if d[3] == 0 then dv = mul(h, unit(M(d[1], d[2], d[3]))) end
    local top = {}
    for i, p in ipairs(base) do top[i] = add(p, dv) end
    P = prism_from(base, top, bool(o.open, false))
    local names = {}
    for i = 1, #base do names[i] = "A_{" .. i .. "}" end
    for i = 1, #base do names[#base + i] = "B_{" .. i .. "}" end
    if #base == 3 then names = {"A", "B", "C", "D", "E", "F"} end
    if #base == 4 then names = {"A", "B", "C", "D", "E", "F", "G", "H"} end
    info.names = names
  elseif k == "antiprism" then
    local n = floor(num(o.n, 5))
    local r = num(o.r, nil) or circumr(n, a or 1.2)
    local s = a or 2 * r * sin(pi / n)
    -- Hoehe fuer gleichseitige Dreiecke
    local h = num(o.h, nil) or sqrt(math.max(s * s - (r * r) * (2 - 2 * cos(pi / n)), 0.01))
    local b = regpoly(n, r, 0, -pi / 2)
    local t = regpoly(n, r, h, -pi / 2 + pi / n)
    local verts, faces = {}, {}
    for i = 1, n do verts[i] = b[i]; verts[n + i] = t[i] end
    local fb, ft = {}, {}
    for i = n, 1, -1 do fb[#fb + 1] = i end
    for i = 1, n do ft[#ft + 1] = n + i end
    faces[1] = fb; faces[2] = ft
    for i = 1, n do
      local j = i % n + 1
      faces[#faces + 1] = {i, j, n + i}
      faces[#faces + 1] = {j, n + j, n + i}
    end
    P = {vertices = verts, facets = faces}
  elseif k == "pyramid" then
    local h = num(o.h, 2.5)
    local base
    if o.base then
      base = {}
      for _, p in ipairs(pointlist2d(o.base)) do base[#base + 1] = M(p[1], p[2], 0) end
      if newell(base).z < 0 then local b = {}; for i = #base, 1, -1 do b[#b + 1] = base[i] end; base = b end
    else
      local n = floor(num(o.n, 4))
      local r = num(o.r, nil) or circumr(n, a or 2)
      base = regpoly(n, r, 0, num(o.phase, 0) * pi / 180 - pi / 2 - pi / n)
    end
    local apex
    if o.apex then local l = numlist(o.apex); apex = M(l[1], l[2], l[3] or h)
    else local c = centroid(base); apex = M(c.x, c.y, h) end
    P = pyramid_from(base, apex, bool(o.open, false))
    local names = {}
    local abc = {"A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L"}
    for i = 1, #base do names[i] = abc[i] or ("A_{" .. i .. "}") end
    names[#base + 1] = "S"
    info.names = names
  elseif k == "bipyramid" then
    local n = floor(num(o.n, 5))
    local r = num(o.r, nil) or circumr(n, a or 1.5)
    local h = num(o.h, 1.6)
    local base = regpoly(n, r, 0, -pi / 2)
    local verts, faces = {}, {}
    for i = 1, n do verts[i] = base[i] end
    verts[n + 1] = M(0, 0, h); verts[n + 2] = M(0, 0, -h)
    for i = 1, n do
      local j = i % n + 1
      faces[#faces + 1] = {i, j, n + 1}
      faces[#faces + 1] = {j, i, n + 2}
    end
    P = {vertices = verts, facets = faces}
  elseif k == "truncatedpyramid" then
    local n = floor(num(o.n, 4))
    local r1 = num(o.r1, nil) or circumr(n, num(o.a1, nil) or a or 3)
    local r2 = num(o.r2, nil) or circumr(n, num(o.a2, nil) or 1.5)
    local h = num(o.h, 2)
    local ph = num(o.phase, 0) * pi / 180 - pi / 2 - pi / n
    P = prism_from(regpoly(n, r1, 0, ph), regpoly(n, r2, h, ph), bool(o.open, false))
    local names = {}
    for i = 1, n do names[i] = "A_{" .. i .. "}"; names[n + i] = "B_{" .. i .. "}" end
    if n == 4 then names = {"A", "B", "C", "D", "E", "F", "G", "H"} end
    info.names = names
  elseif k == "wedge" then
    local x, y, z = num(o.a, 3), num(o.b, 2), num(o.c, 1.5)
    local verts = {M(0, 0, 0), M(x, 0, 0), M(x, y, 0), M(0, y, 0), M(0, 0, z), M(x, 0, z)}
    P = {vertices = verts, facets = {{4, 3, 2, 1}, {1, 2, 6, 5}, {2, 3, 6}, {3, 4, 5, 6}, {4, 1, 5}}}
    info.names = {"A", "B", "C", "D", "E", "F"}
  elseif k == "cylinder" then
    local r, h, n = num(o.r, 1), num(o.h, 2.5), floor(num(o.n, 48))
    local open = bool(o.open, false)
    P = revolve({{r, 0}, {r, h}}, n, not open, not open)
    info.smooth = true
  elseif k == "cone" then
    local r, h, n = num(o.r, 1.2), num(o.h, 2.5), floor(num(o.n, 48))
    P = revolve({{r, 0}, {0, h}}, n, not bool(o.open, false), false)
    info.smooth = true
  elseif k == "frustum" then
    local r1, r2, h, n = num(o.r1, num(o.r, 1.5)), num(o.r2, 0.8), num(o.h, 2), floor(num(o.n, 48))
    local open = bool(o.open, false)
    P = revolve({{r1, 0}, {r2, h}}, n, not open, not open)
    info.smooth = true
  elseif k == "tube" then
    local r, R, h, n = num(o.r, 0.7), num(o.R, 1.2), num(o.h, 1.5), floor(num(o.n, 48))
    P = revolve({{r, h}, {r, 0}, {R, 0}, {R, h}, {r, h}}, n, false, false)
    info.smooth = true
  elseif k == "sphere" then
    local r, n, m = num(o.r, 1.5), floor(num(o.n, 36)), floor(num(o.m, 18))
    local prof = {}
    for i = 0, m do
      local t = -pi / 2 + pi * i / m
      prof[#prof + 1] = {r * cos(t), r * sin(t)}
    end
    prof[1][1] = 0; prof[#prof][1] = 0
    P = revolve(prof, n, false, false)
    info.smooth = true
  elseif k == "hemisphere" then
    local r, n, m = num(o.r, 1.5), floor(num(o.n, 36)), floor(num(o.m, 9))
    local prof = {}
    for i = 0, m do
      local t = pi / 2 * i / m
      prof[#prof + 1] = {r * cos(t), r * sin(t)}
    end
    prof[#prof][1] = 0
    P = revolve(prof, n, not bool(o.open, false), false)
    info.smooth = true
  elseif k == "cap" then
    local r, h, n, m = num(o.r, 1.5), num(o.h, 0.8), floor(num(o.n, 36)), floor(num(o.m, 8))
    local z0 = r - h
    local t0 = math.asin(math.max(-1, math.min(1, z0 / r)))
    local prof = {}
    for i = 0, m do
      local t = t0 + (pi / 2 - t0) * i / m
      prof[#prof + 1] = {r * cos(t), r * sin(t) - z0}
    end
    prof[#prof][1] = 0
    P = revolve(prof, n, not bool(o.open, false), false)
    info.smooth = true
  elseif k == "torus" then
    local R, r, n, m = num(o.R, 1.6), num(o.r, 0.55), floor(num(o.n, 36)), floor(num(o.m, 18))
    P = gridsurface(function(u, v)
      return M((R + r * cos(v)) * cos(u), (R + r * cos(v)) * sin(u), r * sin(v))
    end, 0, 2 * pi, 0, 2 * pi, n, m, true, true)
    info.smooth = true
    info.closed = true
  elseif k == "geodesic" then
    P = geodesic(num(o.r, 1.5), floor(num(o.frequency, num(o.f, 3))))
  elseif k == "revolution" then
    -- Profil r = f(z) oder Punktliste (r,z)
    local n = floor(num(o.n, 48))
    local prof = {}
    if o.profile then
      for _, p in ipairs(pointlist2d(o.profile)) do prof[#prof + 1] = {p[1], p[2]} end
    else
      local f = compile(o.r or o.radius or "1", "z")
      local zr = numlist(o["z range"] or "0,2")
      local m = floor(num(o.m, 24))
      for i = 0, m do
        local z = zr[1] + (zr[2] - zr[1]) * i / m
        prof[#prof + 1] = {f(z), z}
      end
    end
    local open = bool(o.open, false)
    P = revolve(prof, n, not open, not open)
    info.smooth = true
  elseif k == "surface" then
    local f = compile(o.f or o["function"] or "0", "x,y")
    local xr = numlist(o["x range"] or o.domain or "-2,2")
    local yr = numlist(o["y range"] or o["x range"] or o.domain or "-2,2")
    local g = numlist(o.grid or "20,20")
    P = gridsurface(function(x, y) return M(x, y, f(x, y)) end, xr[1], xr[2], yr[1], yr[2],
      floor(g[1] or 20), floor(g[2] or g[1] or 20))
    info.smooth = true; info.open = true
  elseif k == "parametric" then
    local fx = compile(o.x or "u", "u,v")
    local fy = compile(o.y or "v", "u,v")
    local fz = compile(o.z or "0", "u,v")
    local ur = numlist(o["u range"] or "0,1")
    local vr = numlist(o["v range"] or "0,1")
    local g = numlist(o.grid or "24,24")
    P = gridsurface(function(u, v) return M(fx(u, v), fy(u, v), fz(u, v)) end,
      ur[1], ur[2], vr[1], vr[2], floor(g[1] or 24), floor(g[2] or g[1] or 24),
      bool(o["wrap u"], false), bool(o["wrap v"], false))
    info.smooth = true; info.open = true
  elseif k == "saddle" then
    P = gridsurface(function(x, y) return M(x, y, (x * x - y * y) / 2) end, -1.5, 1.5, -1.5, 1.5, 16, 16)
    info.smooth = true; info.open = true
  elseif k == "custom" then
    local verts, faces = {}, {}
    for _, p in ipairs(pointlist2d(o.vertices or "")) do verts[#verts + 1] = M(p[1], p[2], p[3] or 0) end
    for _, f in ipairs(splitlist(stripbraces(o.faces or ""))) do
      local l = numlist(f)
      local g = {}
      for i, x in ipairs(l) do g[i] = floor(x + 0.5) + (bool(o["index from zero"], false) and 1 or 0) end
      faces[#faces + 1] = g
    end
    P = {vertices = verts, facets = faces}
    if bool(o["orient"], true) then orient_outward(P) end
  elseif k == "file" then
    P = readfile(stripbraces(o.file or o.name or ""))
  else
    error("tikz-solids: unknown solid '" .. kind .. "'")
  end
  return P, info
end

----------------------------------------------------------------------------
-- Abwandlungen
----------------------------------------------------------------------------
-- Nachbarn je Ecke in zyklischer Reihenfolge um die Ecke (fuer orientierte Polyeder)
local function vertexfaces(P)
  local VF = {}
  for fi, f in ipairs(P.facets) do
    for j, v in ipairs(f) do
      VF[v] = VF[v] or {}
      table.insert(VF[v], {fi, j})
    end
  end
  return VF
end

-- Punkte L um Achse n (durch C) nach Winkel sortieren, Orientierung nach n
local function sortaround(L, C, n)
  n = unit(n)
  local u = sub(L[1], C)
  u = unit(sub(u, mul(dot(u, n), n)))
  local w = cross(n, u)
  table.sort(L, function(p, q)
    local dp, dq = sub(p, C), sub(q, C)
    return math.atan(dot(dp, w), dot(dp, u)) < math.atan(dot(dq, w), dot(dq, u))
  end)
  return L
end

-- Ecken abstumpfen; t in (0, 0.5]: Anteil der Kante
function S.truncate(P, t)
  local F = {}
  local VF = vertexfaces(P)
  for fi, f in ipairs(P.facets) do
    local n, L = #f, {}
    for j = 1, n do
      local a, prev, nxt = P.vertices[f[j]], P.vertices[f[(j - 2) % n + 1]], P.vertices[f[j % n + 1]]
      L[#L + 1] = lerp(a, prev, t)
      L[#L + 1] = lerp(a, nxt, t)
    end
    F[#F + 1] = L
  end
  for v, list in pairs(VF) do
    local a = P.vertices[v]
    local pts, nsum = {}, M(0, 0, 0)
    for _, e in ipairs(list) do
      local f = P.facets[e[1]]
      local n = #f
      local nxt = P.vertices[f[e[2] % n + 1]]
      pts[#pts + 1] = lerp(a, nxt, t)
      nsum = add(nsum, unit(newell(facepts(P, f))))
    end
    if #pts >= 3 then
      local C = centroid(pts)
      sortaround(pts, C, nsum)
      F[#F + 1] = pts
    end
  end
  return facets2poly(F, 1e-7)
end

-- Kanten brechen (Flaechen zum Mittelpunkt hin verkleinern, Kanten und Ecken als neue Flaechen)
function S.chamfer(P, t)
  local F, copies = {}, {}
  for fi, f in ipairs(P.facets) do
    local L = facepts(P, f)
    local C = centroid(L)
    local G = {}
    copies[fi] = {}
    for j, p in ipairs(L) do
      G[j] = lerp(p, C, t); copies[fi][f[j]] = G[j]
    end
    F[#F + 1] = G
  end
  for _, e in ipairs(edgemap(P)) do
    if #e.faces == 2 then
      local f1, f2 = e.faces[1], e.faces[2]
      local a, b = e[1], e[2]
      -- Reihenfolge so, dass die Normale nach aussen zeigt
      local q = {copies[f1][a], copies[f1][b], copies[f2][b], copies[f2][a]}
      local nout = add(unit(newell(facepts(P, P.facets[f1]))), unit(newell(facepts(P, P.facets[f2]))))
      if dot(newell(q), nout) < 0 then q = {q[4], q[3], q[2], q[1]} end
      F[#F + 1] = q
    end
  end
  local VF = vertexfaces(P)
  for v, list in pairs(VF) do
    local pts, nsum = {}, M(0, 0, 0)
    for _, e in ipairs(list) do
      pts[#pts + 1] = copies[e[1]][v]
      nsum = add(nsum, unit(newell(facepts(P, P.facets[e[1]]))))
    end
    if #pts >= 3 then
      sortaround(pts, centroid(pts), nsum)
      F[#F + 1] = pts
    end
  end
  return facets2poly(F, 1e-7)
end

-- Dualer Koerper durch Polarisierung an der Kugel um C (Radius rho = mittlerer Kantenmittelpunktabstand)
function S.dual(P, scale)
  local C = polycenter(P)
  local E = edgemap(P)
  local rho = 0
  for _, e in ipairs(E) do rho = rho + norm(sub(lerp(P.vertices[e[1]], P.vertices[e[2]], 0.5), C)) end
  rho = rho / #E
  local D = {}
  for fi, f in ipairs(P.facets) do
    local L = facepts(P, f)
    local n = unit(newell(L))
    local d = dot(sub(L[1], C), n)
    if abs(d) < 1e-12 then d = 1e-12 end
    D[fi] = add(C, mul(rho * rho / d, n))
  end
  local VF = vertexfaces(P)
  local F = {}
  for v, list in pairs(VF) do
    local pts = {}
    for _, e in ipairs(list) do pts[#pts + 1] = D[e[1]] end
    if #pts >= 3 then
      sortaround(pts, centroid(pts), sub(P.vertices[v], C))
      F[#F + 1] = pts
    end
  end
  local Q = facets2poly(F, 1e-7)
  if scale and scale ~= 1 then mappoly(Q, function(p) return add(C, mul(scale, sub(p, C))) end) end
  return orient_outward(Q, C)
end

-- Pyramiden auf alle Flaechen (Hoehe h relativ zum Inkreis-ähnlichen Mass: absolute Laenge)
function S.kis(P, h, only)
  local F = {}
  for fi, f in ipairs(P.facets) do
    local L = facepts(P, f)
    if (only == nil) or only[#f] then
      local n = unit(newell(L))
      local apex = add(centroid(L), mul(h, n))
      for j = 1, #L do F[#F + 1] = {L[j], L[j % #L + 1], apex} end
    else
      F[#F + 1] = L
    end
  end
  return facets2poly(F, 1e-7)
end

-- Flaechen als Rahmen (Loch in der Mitte), t = Anteil, um den verkleinert wird
function S.frame(P, t, faces)
  local F = {}
  local sel
  if faces then sel = {}; for _, i in ipairs(faces) do sel[i] = true end end
  for fi, f in ipairs(P.facets) do
    local L = facepts(P, f)
    if sel == nil or sel[fi] then
      local C = centroid(L)
      local n = #L
      for j = 1, n do
        local a, b = L[j], L[j % n + 1]
        F[#F + 1] = {a, b, lerp(b, C, 1 - t), lerp(a, C, 1 - t)}
      end
    else
      F[#F + 1] = L
    end
  end
  return facets2poly(F, 1e-7)
end

function S.removefaces(P, list)
  local del = {}
  for _, i in ipairs(list) do del[floor(i)] = true end
  local Q = {vertices = P.vertices, facets = {}}
  for i, f in ipairs(P.facets) do if not del[i] then Q.facets[#Q.facets + 1] = f end end
  return Q
end

-- Ebene {A, n} aus Spezifikation
local function pointref(s) return S.point(s) end

function S.plane(spec)
  spec = stripbraces(spec)
  local items = splitlist(spec)
  -- Gleichung "x+y+z=2"
  if #items == 1 and spec:find("=") then
    local lhs, rhs = spec:match("^(.-)=(.*)$")
    local f = compile("(" .. lhs .. ")-(" .. rhs .. ")", "x,y,z")
    local d = f(0, 0, 0)
    local a, b, c = f(1, 0, 0) - d, f(0, 1, 0) - d, f(0, 0, 1) - d
    items = {tostring(a), tostring(b), tostring(c), tostring(d)}
  end
  if #items == 4 then
    local a, b, c, d = num(items[1], 0), num(items[2], 0), num(items[3], 0), num(items[4], 0)
    local n = M(a, b, c)
    local nn = dot(n, n)
    if nn < 1e-14 then error("tikz-solids: plane with zero normal") end
    return {mul(-d / nn, n), n}
  elseif #items == 3 then
    local A, B, C = pointref(items[1]), pointref(items[2]), pointref(items[3])
    return {A, cross(sub(B, A), sub(C, A))}
  elseif #items == 2 then
    return {pointref(items[1]), pointref(items[2])}
  end
  error("tikz-solids: cannot read plane '" .. spec .. "'")
end

-- Normale "nach oben" ausrichten (z>0, sonst y>0, sonst x>0)
function S.upplane(pl)
  local n = pl[2]
  local e = 1e-12
  if n.z < -e or (abs(n.z) <= e and (n.y < -e or (abs(n.y) <= e and n.x < 0))) then
    return {pl[1], mul(-1, n)}
  end
  return pl
end

-- Schnitt: liefert Teil auf der Seite von n, anderen Teil, Schnittflaeche (Punktliste)
function S.cut(P, plane)
  local A, n = plane[1], plane[2]
  local keep, other = {}, {}
  local secpts = {}
  local function addsec(p)
    for _, q in ipairs(secpts) do if norm(sub(p, q)) < 1e-8 then return end end
    secpts[#secpts + 1] = p
  end
  for _, f in ipairs(P.facets) do
    local L = facepts(P, f)
    local nL = #L
    local k1, k2 = {}, {}
    for j = 1, nL do
      local a, b = L[j], L[j % nL + 1]
      local da, db = dot(sub(a, A), n), dot(sub(b, A), n)
      if abs(da) < 1e-9 then da = 0 end
      if abs(db) < 1e-9 then db = 0 end
      if da >= 0 then k1[#k1 + 1] = a end
      if da <= 0 then k2[#k2 + 1] = a end
      if da == 0 then addsec(a) end
      if (da > 0 and db < 0) or (da < 0 and db > 0) then
        local I = lerp(a, b, da / (da - db))
        k1[#k1 + 1] = I; k2[#k2 + 1] = I; addsec(I)
      end
    end
    if #k1 >= 3 then keep[#keep + 1] = k1 end
    if #k2 >= 3 then other[#other + 1] = k2 end
  end
  local sec = nil
  if #secpts >= 3 then
    sec = sortaround(secpts, centroid(secpts), mul(-1, n))
  end
  return keep, other, sec
end

----------------------------------------------------------------------------
-- Punkte
----------------------------------------------------------------------------
-- "(1,2,3)", "{1,2,3}", "A", "W.3" (Ecke 3), "W.f2" (Flaechenmitte), "W.c" (Mitte)
local current_scene = nil
function S.point(s)
  if type(s) == "table" then return s end
  s = trim(s)
  local inner = s:match("^%((.*)%)$") or (s:match("^{(.*)}$"))
  if inner then
    local l = numlist(inner)
    return M(l[1] or 0, l[2] or 0, l[3] or 0)
  end
  if s:find(",") then
    local l = numlist(s)
    return M(l[1] or 0, l[2] or 0, l[3] or 0)
  end
  -- Ausdruck p + k*q ? nur einfache Formen: "A!0.5!B" (Teilungspunkt)
  local p1, t, p2 = s:match("^(.-)!([^!]+)!(.-)$")
  if p1 then return lerp(S.point(p1), S.point(p2), num(t, 0.5)) end
  if S.points[s] then return S.points[s] end
  local name, sel = s:match("^(.-)%.(.+)$")
  if name then
    local sol = (current_scene and current_scene.solids[name]) or S.registry[name]
    if sol then
      local P = sol.P
      if sel == "c" or sel == "center" then return polycenter(P) end
      local fi = sel:match("^f(%d+)$")
      if fi then return centroid(facepts(P, P.facets[tonumber(fi)])) end
      local vi = tonumber(sel)
      if vi and P.vertices[vi] then return P.vertices[vi] end
      if sol.namemap and sol.namemap[sel] then return P.vertices[sol.namemap[sel]] end
      if sol.secnames and sol.secnames[sel] then return sol.secnames[sel] end
    end
  end
  error("tikz-solids: unknown point '" .. s .. "'")
end

----------------------------------------------------------------------------
-- Licht
----------------------------------------------------------------------------
local function clamp01(x) if x < 0 then return 0 elseif x > 1 then return 1 end return x end
local function shade(col, n, L, amb, viewN, spec)
  local d = dot(n, L)
  if d < 0 then d = 0 end
  local I = amb + (1 - amb) * d
  local r, g, b = col[1] * I, col[2] * I, col[3] * I
  if spec and spec > 0 then
    -- Glanzlicht (Blinn)
    local H = unit(add(L, viewN))
    local s = dot(n, H)
    if s > 0 then
      s = spec * s ^ 40
      r, g, b = r + s, g + s, b + s
    end
  end
  return {clamp01(r), clamp01(g), clamp01(b)}
end
S.shade = shade

----------------------------------------------------------------------------
-- Szene
----------------------------------------------------------------------------
local Scene = {}
Scene.__index = Scene
S.Scene = Scene

function S.newscene(opts)
  local sc = setmetatable({}, Scene)
  sc.opts = parsekeys(opts or "")
  sc.rawopts = opts or ""
  sc.objs = {}
  sc.solids = {}
  sc.order = {}
  current_scene = sc
  return sc
end

function S.begin_scene(opts)
  S.scene = S.newscene(opts)
  return S.scene
end

function Scene:add(kind, opts, ...)
  self.objs[#self.objs + 1] = {kind = kind, opts = opts or "", args = {...}}
end

local face_palette_default = {"solidcolor!60!white", "orange!80!yellow", "green!55!black!70!white",
  "red!60!white", "violet!55!white", "yellow!80!orange", "cyan!60!white", "brown!60!white"}

-- Koerper vollstaendig aufbauen (Katalog -> Abwandlungen -> Lage)
function S.make(kind, o)
  local P, info = S.build(kind, o)
  P = copypoly(P)
  if o.dual then P = S.dual(P, num(o["dual scale"], 1)); info.names = nil end
  if o.truncate then P = S.truncate(P, num(o.truncate, 1 / 3)); info.names = nil end
  if o.chamfer then P = S.chamfer(P, num(o.chamfer, 0.25)); info.names = nil end
  if o.kis then P = S.kis(P, num(o.kis, 0.5)); info.names = nil end
  if o.stellate then
    -- Pyramiden so hoch, dass benachbarte Flaechen sich fortsetzen: einfache Wahl
    P = S.kis(P, num(o.stellate, 1)); info.names = nil
  end
  -- Lage
  local sc = num(o.scale, 1)
  if sc ~= 1 then mappoly(P, function(p) return mul(sc, p) end) end
  local function deg(x) return num(x, 0) * pi / 180 end
  -- Reihenfolge der Drehungen: wie angegeben
  for _, key in ipairs(o.__order or {}) do
    if key == "rotate x" then local a = deg(o[key]); mappoly(P, function(p) return rotx(p, a) end)
    elseif key == "rotate y" then local a = deg(o[key]); mappoly(P, function(p) return roty(p, a) end)
    elseif key == "rotate z" then local a = deg(o[key]); mappoly(P, function(p) return rotz(p, a) end)
    elseif key == "rotate" then
      -- rotate={Winkel, Achse x,y,z}
      local l = numlist(o[key])
      local a = (l[1] or 0) * pi / 180
      local u = M(l[2] or 0, l[3] or 0, l[4] or 1)
      mappoly(P, function(p) return rotaxis(p, u, a) end)
    elseif key == "axis" then
      -- z-Achse des Koerpers auf diese Richtung drehen
      local l = numlist(o[key])
      local w = unit(M(l[1], l[2], l[3]))
      local z = M(0, 0, 1)
      local ax = cross(z, w)
      if norm(ax) > 1e-12 then
        local a = math.acos(math.max(-1, math.min(1, dot(z, w))))
        mappoly(P, function(p) return rotaxis(p, ax, a) end)
      elseif w.z < 0 then
        mappoly(P, function(p) return rotx(p, pi) end)
      end
    elseif key == "centered" or key == "center" then
      if bool(o[key], true) then
        local C = polycenter(P)
        mappoly(P, function(p) return sub(p, C) end)
      end
    end
  end
  local sh = o.shift or o.at
  if sh then
    local l = S.point(stripbraces(sh):find(",") and ("(" .. stripbraces(sh) .. ")") or sh)
    mappoly(P, function(p) return add(p, l) end)
  end
  if o.unfold then
    local t = num(o.unfold, 0.5)
    if t > 0 and ld.unfold_polyhedron then
      local net = ld.unfold_polyhedron(P, {opening = t, root = S.rootface(P, o.root)})
      if net and net.facets then P = facets2poly(net.facets, 1e-7) end
      info.names = nil
      info.unfolded = true
    end
  end
  if o["remove faces"] then P = S.removefaces(P, numlist(o["remove faces"])) end
  if o.frame then
    local fl = o["frame faces"] and numlist(o["frame faces"]) or nil
    P = S.frame(P, num(o.frame, 0.6), fl)
  end
  return P, info
end

-- Ansicht
local function viewsetup(sc)
  local o = sc.opts
  local vd = {-60, 65}
  local view = o.view
  local central = false
  if view then
    local s = stripbraces(view)
    local l = numlist(s)
    if #l >= 2 then vd = {l[1], l[2]}
    elseif s == "iso" or s == "xOy" or s == "xOz" or s == "yOz" or s == "front" or s == "top" or s == "side" then
      if s == "front" then vd = {-90, 90} elseif s == "top" then vd = {-90, 0} elseif s == "side" then vd = {0, 90}
      else vd = s end
    end
  end
  local proj = o.projection and trim(o.projection) or "parallel"
  if proj == "central" or proj == "perspective" or o.perspective then
    central = true
  end
  return vd, central
end

local function anchor_for(dx, dy)
  -- Richtung -> luadraw-Position (Text liegt in Richtung (dx,dy) vom Punkt)
  local a = math.atan(dy, dx) * 180 / pi
  local dirs = {"E", "NE", "N", "NW", "W", "SW", "S", "SE"}
  local k = floor(((a + 22.5) % 360) / 45) + 1
  return dirs[k]
end

local function face_basis(n)
  n = unit(n)
  local u
  if abs(n.z) < 0.9 then u = unit(cross(M(0, 0, 1), n)) else u = unit(cross(n, M(0, 1, 0))) end
  local v = cross(n, u)
  return u, v
end

-- Werte eines Koerpers speichern
local function fmt(x)
  if type(x) ~= "number" then return tostring(x) end
  if abs(x - floor(x + 0.5)) < 1e-9 then return string.format("%d", floor(x + 0.5)) end
  local s = string.format("%.6f", x):gsub("0+$", ""):gsub("%.$", "")
  return s
end
S.fmt = fmt

local function storevalues(name, P, extra)
  if not name then return end
  local E = edgemap(P)
  local nv = 0
  local used = {}
  for _, f in ipairs(P.facets) do for _, i in ipairs(f) do if not used[i] then used[i] = true; nv = nv + 1 end end end
  local closed = true
  for _, e in ipairs(E) do if #e.faces ~= 2 then closed = false end end
  local t = S.values[name] or {}
  t.vertices = nv; t.edges = #E; t.faces = #P.facets; t.euler = nv - #E + #P.facets
  t.area = area(P)
  t.volume = closed and volume(P) or 0
  t.closed = closed and 1 or 0
  if extra then for k, v in pairs(extra) do t[k] = v end end
  S.values[name] = t
end
S.storevalues = storevalues

function S.value(name, key)
  local t = S.values[trim(name)]
  if not t then return "??" end
  local v = t[normkey(key)]
  if v == nil then return "??" end
  return fmt(v)
end

-- Linienstil fuer verdeckte Kanten
local dashnames = {
  ["dashed"] = "{2.5pt}{2pt}", ["densely dashed"] = "{2pt}{1.4pt}", ["loosely dashed"] = "{3pt}{3pt}",
  ["dotted"] = "dotted", ["densely dotted"] = "dotted", ["loosely dotted"] = "dotted",
  ["dash dot"] = "{3pt}{1.5pt}{0.6pt}{1.5pt}", ["solid"] = "solid",
}
local function dashof(s)
  s = trim(s)
  return dashnames[s] or s
end
S.dashof = dashof
local function hiddenstyle(v)
  if v == nil then return dashof("densely dashed"), true end
  if v == true then return dashof("densely dashed"), true end
  local s = trim(v)
  if s == "none" or s == "false" or s == "no" or s == "off" then return nil, false end
  if s == "true" then return dashof("densely dashed"), true end
  return dashof(s), true
end

-- Kanten auswaehlen: Knick > crease (Grad), Rand immer; Umriss (Silhouette) optional
local function select_edges(P, crease, viewN, outline)
  local segs, sil = {}, {}
  local normals = {}
  for i, f in ipairs(P.facets) do normals[i] = unit(newell(facepts(P, f))) end
  local cc = cos(crease * pi / 180)
  for _, e in ipairs(edgemap(P)) do
    local A, B = P.vertices[e[1]], P.vertices[e[2]]
    if #e.faces ~= 2 then
      segs[#segs + 1] = {A, B}
    else
      local n1, n2 = normals[e.faces[1]], normals[e.faces[2]]
      if dot(n1, n2) < cc then
        segs[#segs + 1] = {A, B}
      elseif outline and viewN then
        local s1, s2 = dot(n1, viewN), dot(n2, viewN)
        if s1 * s2 <= 0 then sil[#sil + 1] = {A, B} end
      end
    end
  end
  return segs, sil, normals
end

-- Malerverfahren mit Sichtbarkeitstest fuer Linien
local PT = 28.45274
function S.painter(g, d)
  local viewN, central, camera = d.viewN, d.central, d.camera
  local function depth(p)
    if central then return -norm(sub(camera, p)) end
    return dot(p, viewN)
  end
  local function P2(p)
    local z = g:Proj3d(p)
    return (z.re - d.x1) * d.scale * PT, (z.im - d.y1) * d.scale * PT
  end
  local out = {}
  local function w(s) out[#out + 1] = s end
  local function f4(x) return string.format("%.2f", x) end
  local function col3(c)
    if type(c) ~= "table" then c = rgb(c) end
    return string.format("{%.3f}{%.3f}{%.3f}", c[1], c[2], c[3])
  end
  -- Flaechen sortieren
  local F = {}
  for _, f in ipairs(d.faces) do
    local L = f[1]
    local pts2 = {}
    local minx, maxx, miny, maxy = math.huge, -math.huge, math.huge, -math.huge
    for i, p in ipairs(L) do
      local x, y = P2(p)
      pts2[i] = {x, y}
      if x < minx then minx = x end; if x > maxx then maxx = x end
      if y < miny then miny = y end; if y > maxy then maxy = y end
    end
    F[#F + 1] = {L = L, p2 = pts2, c = f[2], op = f[3], dep = depth(centroid(L)), n = newell(L), A = L[1],
      bb = {minx, maxx, miny, maxy}}
  end
  table.sort(F, function(a, b) return a.dep < b.dep end)
  for _, f in ipairs(F) do
    local s = {}
    for i, q in ipairs(f.p2) do
      s[#s + 1] = (i == 1 and "\\tsM{" or "\\tsL{") .. f4(q[1]) .. "}{" .. f4(q[2]) .. "}"
    end
    w("\\tsF" .. col3(f.c) .. "{" .. string.format("%.3f", f.op) .. "}{" .. table.concat(s) .. "}")
  end
  -- Raster fuer den Sichtbarkeitstest
  local gx1, gx2, gy1, gy2 = math.huge, -math.huge, math.huge, -math.huge
  for _, f in ipairs(F) do
    gx1 = math.min(gx1, f.bb[1]); gx2 = math.max(gx2, f.bb[2]); gy1 = math.min(gy1, f.bb[3]); gy2 = math.max(gy2, f.bb[4])
  end
  local NG = 48
  local grid = {}
  local dx, dy = (gx2 - gx1) / NG + 1e-9, (gy2 - gy1) / NG + 1e-9
  for fi, f in ipairs(F) do
    if f.op >= 0.25 then
      local i1, i2 = floor((f.bb[1] - gx1) / dx), floor((f.bb[2] - gx1) / dx)
      local j1, j2 = floor((f.bb[3] - gy1) / dy), floor((f.bb[4] - gy1) / dy)
      for i = i1, i2 do for j = j1, j2 do
        local k = i * (NG + 1) + j
        local cell = grid[k]; if not cell then cell = {}; grid[k] = cell end
        cell[#cell + 1] = fi
      end end
    end
  end
  local diag = 1
  if d.box then diag = norm(M(d.box[2] - d.box[1], d.box[4] - d.box[3], d.box[6] - d.box[5])) end
  local eps = 1e-4 * diag
  local function inside(q, poly2)
    local x, y = q[1], q[2]
    local c = false
    local n = #poly2
    local j = n
    for i = 1, n do
      local xi, yi, xj, yj = poly2[i][1], poly2[i][2], poly2[j][1], poly2[j][2]
      if ((yi > y) ~= (yj > y)) and (x < (xj - xi) * (y - yi) / (yj - yi) + xi) then c = not c end
      j = i
    end
    return c
  end
  local function hidden(p)
    local x, y = P2(p)
    if x < gx1 or x > gx2 or y < gy1 or y > gy2 then return false end
    local cell = grid[floor((x - gx1) / dx) * (NG + 1) + floor((y - gy1) / dy)]
    if not cell then return false end
    local ray = central and sub(camera, p) or viewN
    for _, fi in ipairs(cell) do
      local f = F[fi]
      local bb = f.bb
      if x >= bb[1] and x <= bb[2] and y >= bb[3] and y <= bb[4] then
        local dn = dot(ray, f.n)
        if abs(dn) > 1e-12 then
          local t = dot(sub(f.A, p), f.n) / dn
          local tl = t * norm(ray)
          if tl > eps and ((not central) or t < 1) then
            if inside({x, y}, f.p2) then return true end
          end
        end
      end
    end
    return false
  end
  local h = diag / 160
  local vis_out, hid_out = {}, {}
  for _, ln in ipairs(d.lines) do
    local segs, a = ln[1], ln[2]
    local c = col3(a.color or "black")
    local wd = (a.width or 4) / 10
    local hs = a.hiddenstyle or "{2pt}{1.4pt}"
    local showh = a.hidden
    local style = a.style or "solid"
    if segs[1] and segs[1].x then segs = {segs} end
    for _, pl in ipairs(segs) do
      local pts = {}
      for i, p in ipairs(pl) do pts[i] = p end
      if a.close and #pts > 2 then pts[#pts + 1] = pts[1] end
      -- in Stuecke teilen
      local pieces = {}
      for i = 1, #pts - 1 do
        local A, B = pts[i], pts[i + 1]
        local n = math.max(1, math.ceil(norm(sub(B, A)) / h))
        for k = 0, n - 1 do
          local P1, P2_ = lerp(A, B, k / n), lerp(A, B, (k + 1) / n)
          pieces[#pieces + 1] = {P1, P2_, hidden(lerp(P1, P2_, 0.5))}
        end
      end
      -- zusammenfassen
      local runs = {}
      for _, pc in ipairs(pieces) do
        local r = runs[#runs]
        if r and r.h == pc[3] then r.pts[#r.pts + 1] = pc[2]
        else runs[#runs + 1] = {h = pc[3], pts = {pc[1], pc[2]}} end
      end
      for ri, r in ipairs(runs) do
        if (not r.h) or showh then
          local s = {}
          for i, p in ipairs(r.pts) do
            local x, y = P2(p)
            s[#s + 1] = (i == 1 and "\\tsM{" or "\\tsL{") .. f4(x) .. "}{" .. f4(y) .. "}"
          end
          local dash = r.h and hs or style
          if dash == "solid" then dash = "" elseif dash == "dotted" then dash = "{0pt}{2pt}" end
          local arrow = ""
          if a.arrows and a.arrows >= 1 and ri == #runs then arrow = "e" end
          if a.arrows and a.arrows >= 2 and ri == 1 then arrow = arrow .. "s" end
          local line = "\\tsE" .. c .. "{" .. string.format("%.2f", r.h and wd * 0.7 or wd) .. "}{" .. dash .. "}{" ..
            table.concat(s) .. "}{" .. arrow .. "}"
          if r.h then hid_out[#hid_out + 1] = line else vis_out[#vis_out + 1] = line end
        end
      end
    end
  end
  for _, l in ipairs(hid_out) do w(l) end
  for _, l in ipairs(vis_out) do w(l) end
  for _, dt in ipairs(d.dots) do
    local pts, a = dt[1], dt[2]
    local c = col3(a.color or "black")
    for _, p in ipairs(pts) do
      local x, y = P2(p)
      w("\\tsD" .. c .. "{" .. f4(x) .. "}{" .. f4(y) .. "}{" .. string.format("%.2f", 1.6 * (a.scale or 1)) .. "}{" ..
        (hidden(p) and "h" or "") .. "}")
    end
  end
  g:Writeln("\\begin{pgfscope}")
  for _, l in ipairs(out) do g:Writeln(l) end
  g:Writeln("\\end{pgfscope}")
end

-- Bildung des Graphen, Ausgabe nach file
function Scene:render(file)
  local o = self.opts
  local vd, central = viewsetup(self)
  local scale = num(o.scale, 1)
  -- 1. Koerper und Punkte in Reihenfolge aufbauen
  local items = {}
  local allpts = {}
  local function track(p) allpts[#allpts + 1] = p end
  local defaults = parsekeys(o["solid style"] or "")
  for _, obj in ipairs(self.objs) do
    local ok, err = pcall(function()
      local kind = obj.kind
      if kind == "solid" then
        local op, order = parsekeys(obj.opts)
        for k, v in pairs(defaults) do if op[k] == nil then op[k] = v end end
        op.__order = order
        local P, info = S.make(obj.args[1], op)
        local name = op.name and trim(op.name) or ("solid" .. (#self.order + 1))
        local sol = {P = P, info = info, o = op, name = name, kind = canon(obj.args[1])}
        -- Eckennamen
        if op.names then
          local nm = {}
          if op.names == true or trim(op.names) == "auto" then nm = info.names or {}
          else for i, s in ipairs(splitlist(stripbraces(op.names))) do nm[i] = s end end
          sol.names = nm
          sol.namedpts = {}
          for i, s in ipairs(nm) do if P.vertices[i] then sol.namedpts[#sol.namedpts + 1] = {s, P.vertices[i]} end end
          sol.namemap = {}
          for i, s in ipairs(nm) do
            if s ~= "" and s ~= "{}" then
              sol.namemap[s] = i
              if bool(op["global names"], true) then S.points[s] = P.vertices[i] end
            end
          end
        end
        self.solids[name] = sol
        S.registry[name] = sol
        self.order[#self.order + 1] = sol
        items[#items + 1] = {kind = "solid", sol = sol}
        for _, v in ipairs(P.vertices) do track(v) end
        storevalues(name, P)
      elseif kind == "cut" then
        local op = parsekeys(obj.opts)
        local name = trim(obj.args[1])
        local sol = self.solids[name]
        if not sol then error("unknown solid '" .. name .. "'") end
        local plane = S.plane(obj.args[2])
        plane = S.upplane(plane)
        local keepside = op.keep and trim(op.keep) or "below"
        local n = plane[2]
        -- "above": Seite in Richtung n; "below": Gegenseite
        local k1, k2, sec = S.cut(sol.P, plane)
        local vol0 = volume(sol.P)
        local Pa = facets2poly(k1, 1e-7)  -- Seite von n
        local Pb = facets2poly(k2, 1e-7)
        local closed = not bool(op.open, false)
        if sec and closed then
          local s1 = {}
          for i = 1, #sec do s1[i] = sec[i] end -- orientiert nach -n: Abschluss fuer Pa
          local sa = facets2poly(poly2facets(Pa), 1e-7)
          local Fa = poly2facets(Pa); Fa[#Fa + 1] = s1; Pa = facets2poly(Fa, 1e-7)
          Pa.secface = centroid(s1)
          local s2 = {}
          for i = #sec, 1, -1 do s2[#s2 + 1] = sec[i] end
          local Fb = poly2facets(Pb); Fb[#Fb + 1] = s2; Pb = facets2poly(Fb, 1e-7)
          Pb.secface = centroid(s2)
        end
        local gap = num(op.gap, 0)
        local un = unit(n)
        local secarea = sec and norm(newell(sec)) / 2 or 0
        local va, vb = volume(Pa), volume(Pb)
        -- Werte
        local t = S.values[name] or {}
        t["section area"] = secarea; t["section vertices"] = sec and #sec or 0
        t["volume above"] = va; t["volume below"] = vb
        S.values[name] = t
        sol.section = sec
        sol.secface = nil
        local parts = {}
        if keepside == "above" or keepside == "both" then
          parts[#parts + 1] = {P = Pa, shift = mul(gap / 2 * ((keepside == "both") and 1 or 0), un), side = "above"}
        end
        if keepside == "below" or keepside == "both" then
          parts[#parts + 1] = {P = Pb, shift = mul(-gap / 2 * ((keepside == "both") and 1 or 0), un), side = "below"}
        end
        if keepside == "none" then parts = {} end
        if #parts == 1 and gap ~= 0 then
          parts[1].shift = mul(parts[1].side == "above" and gap or -gap, un)
        end
        -- ersten Teil ersetzt den Koerper, zweiten als neuen Koerper
        local first = true
        sol.cutshift0 = sol.cutshift
        for _, part in ipairs(parts) do
          local Q = part.P
          if norm(part.shift) > 0 then mappoly(Q, function(p) return add(p, part.shift) end) end
          if Q.secface then
            Q.secfaces = Q.secfaces or {}
            local c = add(Q.secface, part.shift)
            Q.secfaces[#Q.secfaces + 1] = c
            -- fruehere Schnittflaechen mitnehmen
            for _, c0 in ipairs(sol.P.secfaces or {}) do Q.secfaces[#Q.secfaces + 1] = add(c0, part.shift) end
            Q.seccolor = op["section fill"] and stripbraces(op["section fill"]) or "red!65!white"
          end
          if first then
            sol.P = Q; sol.cutshift = add(sol.cutshift or M(0, 0, 0), part.shift)
            sol.secside = part.side
            first = false
          else
            local nm = name .. "'"
            local o2 = {}
            for k, v in pairs(sol.o) do o2[k] = v end
            if op["other fill"] then o2.fill = op["other fill"] end
            o2.numbers = nil
            local s2 = {P = Q, info = sol.info, o = o2, name = nm, kind = sol.kind, namedpts = sol.namedpts,
              cutshift = add(sol.cutshift0 or M(0, 0, 0), part.shift),
              section = sec, secside = part.side, secopts = op}
            self.solids[nm] = s2; S.registry[nm] = s2
            items[#items + 1] = {kind = "solid", sol = s2}
            storevalues(nm, Q)
          end
        end
        if #parts == 0 then sol.hiddenall = true end
        sol.secopts = op
        sol.names = (keepside == "both" or gap == 0) and sol.names or sol.names
        storevalues(name, sol.P, nil)
        S.values[name]["section area"] = secarea
        S.values[name]["volume above"] = va; S.values[name]["volume below"] = vb
        S.values[name]["original volume"] = vol0
        -- benannte Schnittpunkte
        if sec and op["section names"] then
          sol.secnames = {}
          local nm = splitlist(stripbraces(op["section names"]))
          -- Startpunkt: Ordnung wie berechnet
          for i, s in ipairs(nm) do
            if sec[i] then
              local p = sec[i]
              if gap ~= 0 and #parts == 1 then p = add(p, parts[1].shift) end
              S.points[s] = p; sol.secnames[s] = p
              items[#items + 1] = {kind = "seclabel", text = s, p = p, sol = sol, op = op}
            end
          end
        end
        if sec then
          for _, p in ipairs(sec) do track(p) end
          items[#items + 1] = {kind = "section", sol = sol, sec = sec, op = op, parts = parts, plane = plane}
        end
        if bool(op["show plane"], false) then
          items[#items + 1] = {kind = "plane", plane = plane, op = parsekeys(op["plane style"] or "")}
        end
      elseif kind == "point" then
        local op = parsekeys(obj.opts)
        local name = trim(obj.args[1])
        local p = S.point(obj.args[2])
        S.points[name] = p
        track(p)
        items[#items + 1] = {kind = "point", name = name, p = p, op = op}
      elseif kind == "path" then
        local op = parsekeys(obj.opts)
        local pts = {}
        for _, s in ipairs(splitlist(stripbraces(obj.args[1]))) do
          if s == "cycle" then op.cycle = true else pts[#pts + 1] = S.point(s) end
        end
        for _, p in ipairs(pts) do track(p) end
        items[#items + 1] = {kind = "path", pts = pts, op = op}
      elseif kind == "curve" then
        local op = parsekeys(obj.opts)
        local comps = splitlist(stripbraces(obj.args[1]))
        local fx, fy, fz = compile(comps[1] or "t", "t"), compile(comps[2] or "0", "t"), compile(comps[3] or "0", "t")
        local tr = numlist(op["t range"] or op.domain or "0,1")
        local n = floor(num(op.samples, 100))
        local pts = {}
        for i = 0, n do
          local t = tr[1] + (tr[2] - tr[1]) * i / n
          pts[#pts + 1] = M(fx(t), fy(t), fz(t))
        end
        for _, p in ipairs(pts) do track(p) end
        items[#items + 1] = {kind = "path", pts = pts, op = op}
      elseif kind == "circle" then
        local op = parsekeys(obj.opts)
        local C = S.point(obj.args[1])
        local r = num(obj.args[2], 1)
        local nv = S.point(obj.args[3] ~= "" and obj.args[3] or "(0,0,1)")
        local u, v = face_basis(nv)
        local n = floor(num(op.samples, 72))
        local pts = {}
        for i = 0, n - 1 do
          local t = 2 * pi * i / n
          pts[#pts + 1] = add(C, add(mul(r * cos(t), u), mul(r * sin(t), v)))
        end
        op.cycle = true
        for _, p in ipairs(pts) do track(p) end
        items[#items + 1] = {kind = "path", pts = pts, op = op}
      elseif kind == "plane" then
        local op = parsekeys(obj.opts)
        items[#items + 1] = {kind = "plane", plane = S.plane(obj.args[1]), op = op}
      elseif kind == "label" then
        local op = parsekeys(obj.opts)
        local p = S.point(obj.args[1])
        items[#items + 1] = {kind = "label", p = p, text = obj.args[2], op = op}
      elseif kind == "facetext" then
        local op = parsekeys(obj.opts)
        items[#items + 1] = {kind = "facetext", solname = trim(obj.args[1]), face = floor(num(obj.args[2], 1)),
          text = obj.args[3], op = op}
      elseif kind == "axes" then
        local op = parsekeys(obj.opts)
        items[#items + 1] = {kind = "axes", op = op}
      elseif kind == "angle" then
        local op = parsekeys(obj.opts)
        items[#items + 1] = {kind = "angle", B = S.point(obj.args[1]), A = S.point(obj.args[2]),
          C = S.point(obj.args[3]), op = op}
      elseif kind == "tikz" then
        items[#items + 1] = {kind = "tikz", code = obj.args[1]}
      end
    end)
    if not ok then warn(tostring(err)) end
  end

  -- endgueltige Lage der Koerper (nach Schnitten/Verschiebungen)
  for _, it in ipairs(items) do
    if it.kind == "solid" and not it.sol.hiddenall then
      for _, v in ipairs(it.sol.P.vertices) do track(v) end
    end
  end
  -- Achsen: Laenge vorher bestimmen
  local bx = {math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge}
  for _, p in ipairs(allpts) do
    bx[1] = math.min(bx[1], p.x); bx[2] = math.max(bx[2], p.x)
    bx[3] = math.min(bx[3], p.y); bx[4] = math.max(bx[4], p.y)
    bx[5] = math.min(bx[5], p.z); bx[6] = math.max(bx[6], p.z)
  end
  if bx[1] == math.huge then bx = {-1, 1, -1, 1, -1, 1} end
  for _, it in ipairs(items) do
    if it.kind == "axes" then
      local op = it.op
      local L = numlist(op.length or "")
      local O = op.origin and S.point(op.origin) or M(0, 0, 0)
      local lx = L[1] or math.max(bx[2], 0) + 1
      local ly = L[2] or L[1] or math.max(bx[4], 0) + 1
      local lz = L[3] or L[1] or math.max(bx[6], 0) + 1
      it.O = O; it.ends = {add(O, M(lx, 0, 0)), add(O, M(0, ly, 0)), add(O, M(0, 0, lz))}
      if bool(op.negative, false) then
        it.starts = {add(O, M(math.min(bx[1], 0) - 0.5, 0, 0)), add(O, M(0, math.min(bx[3], 0) - 0.5, 0)),
          add(O, M(0, 0, math.min(bx[5], 0) - 0.5))}
      else
        it.starts = {O, O, O}
      end
      for _, p in ipairs(it.ends) do track(p) end
      for _, p in ipairs(it.starts) do track(p) end
    end
  end
  -- 3D-Fenster
  local bx3 = {math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge}
  for _, p in ipairs(allpts) do
    bx3[1] = math.min(bx3[1], p.x); bx3[2] = math.max(bx3[2], p.x)
    bx3[3] = math.min(bx3[3], p.y); bx3[4] = math.max(bx3[4], p.y)
    bx3[5] = math.min(bx3[5], p.z); bx3[6] = math.max(bx3[6], p.z)
  end
  if bx3[1] == math.huge then bx3 = {-1, 1, -1, 1, -1, 1} end
  local margin3 = num(o["box margin"], 0.6)
  for i = 1, 6, 2 do bx3[i] = bx3[i] - margin3; bx3[i + 1] = bx3[i + 1] + margin3 end
  if o.box then local l = numlist(o.box); if #l == 6 then bx3 = l end end

  local viewdir
  if type(vd) == "string" then viewdir = vd
  elseif central then viewdir = {"central", vd[1], vd[2], num(o.distance, 15)}
  else viewdir = {vd[1], vd[2]} end

  -- Hilfsgraph fuer die Projektion
  local g0 = ld.graph3d:new{window3d = bx3, window = {-1, 1, -1, 1}, viewdir = viewdir, bbox = false,
    margin = {0, 0, 0, 0}}
  local viewN = g0.Normal
  local camera = central and ld.camera or nil
  -- Bildbereich: Projektion aller Punkte (plus Ebenen)
  local x1, x2, y1, y2 = math.huge, -math.huge, math.huge, -math.huge
  local function grow(p)
    local z = g0:Proj3d(p)
    if z then
      x1 = math.min(x1, z.re); x2 = math.max(x2, z.re)
      y1 = math.min(y1, z.im); y2 = math.max(y2, z.im)
    end
  end
  for _, p in ipairs(allpts) do grow(p) end
  for _, it in ipairs(items) do
    if it.kind == "plane" then
      local f = g0:Plane2facet(it.plane, num(it.op.scale, 1))
      if f then for _, p in ipairs(f) do grow(p) end end
    end
  end
  if x1 == math.huge then x1, x2, y1, y2 = -1, 1, -1, 1 end
  local mg = numlist(o.margin or "0.3")
  local ml, mr, mt, mb = mg[1] or 0.3, mg[2] or mg[1] or 0.3, mg[3] or mg[1] or 0.3, mg[4] or mg[1] or 0.3
  x1 = x1 - ml / scale; x2 = x2 + mr / scale; y1 = y1 - mb / scale; y2 = y2 + mt / scale
  if o.window then local l = numlist(o.window); if #l == 4 then x1, x2, y1, y2 = l[1], l[2], l[3], l[4] end end

  local g = ld.graph3d:new{window3d = bx3, window = {x1, x2, y1, y2, scale, scale}, viewdir = viewdir,
    bbox = false, margin = {0, 0, 0, 0}, bg = o.background and stripbraces(o.background) or nil,
    pictureoptions = o["picture options"] and stripbraces(o["picture options"]) or ""}
  viewN = g.Normal
  if central then camera = ld.camera end

  -- Licht
  local lightdir
  local lightmode = o.light and trim(o.light) or "default"
  local amb = num(o.ambient, 0.45)
  local spec = num(o.specular, 0)
  do
    local up = sub(M(0, 0, 1), mul(viewN.z, viewN))
    if norm(up) < 1e-9 then up = M(0, 1, 0) end
    up = unit(up)
    local right = cross(up, viewN)
    if lightmode == "default" or lightmode == "true" then
      lightdir = unit(add(add(mul(1.0, viewN), mul(0.55, up)), mul(-0.45, right)))
    elseif lightmode == "viewer" then
      lightdir = viewN
    elseif lightmode == "none" or lightmode == "false" or lightmode == "off" then
      lightdir = nil
    else
      local l = numlist(lightmode)
      lightdir = unit(M(l[1] or 1, l[2] or 1, l[3] or 1))
    end
  end

  local hs_global, hshow_global = hiddenstyle(o["hidden edges"])
  ld.Hiddenlinestyle = hs_global or "{2pt}{1.4pt}"
  ld.Hiddenlinescale = num(o["hidden scale"], 0.6)
  local defwidth = num(o["edge width"], 0.6) * 10

  local elems = {}
  local function push(res) if res then for _, e in ipairs(res) do elems[#elems + 1] = e end end end
  -- Verfahren: exakt (luadraw Dscene3d) oder Maler (schnell, fuer viele Facetten)
  local nfac = 0
  for _, it in ipairs(items) do
    if it.kind == "solid" and not it.sol.hiddenall then nfac = nfac + #it.sol.P.facets end
  end
  local method = o.method and trim(o.method) or "auto"
  local exact
  if method == "exact" then exact = true
  elseif method == "painter" or method == "fast" then exact = false
  else exact = nfac <= num(o["exact limit"], 400) end
  local faces_p, lines_p, dots_p = {}, {}, {}
  local function AF(L, a)
    if exact then return g:addFacet(L, a) end
    faces_p[#faces_p + 1] = {L, a.color, a.opacity or 1}
  end
  local function AL(segs, a)
    if exact then return g:addPolyline(segs, a) end
    lines_p[#lines_p + 1] = {segs, a}
  end
  local function AD(pts, a)
    if exact then return g:addDots(pts, a) end
    dots_p[#dots_p + 1] = {pts, a}
  end
  local function AA(B, A, C, r, a)
    local u, v = unit(sub(B, A)), unit(sub(C, A))
    return AL({{add(A, mul(r, u)), add(A, add(mul(r, u), mul(r, v))), add(A, mul(r, v))}}, a)
  end
  local toplabels = {}
  local after = {}

  local function viewdirAt(p)
    if central and camera then return unit(sub(camera, p)) end
    return viewN
  end

  -- Koerper
  local function emit_solid(sol)
    local op = sol.o
    local P = sol.P
    if sol.hiddenall then return end
    local mode = op.mode and trim(op.mode) or "shaded"
    local fill = rgb(op.fill and stripbraces(op.fill) or "solidcolor!45!white")
    local infill
    if op["inner fill"] then infill = rgb(stripbraces(op["inner fill"]))
    else infill = {0.45 * fill[1] + 0.55, 0.45 * fill[2] + 0.55, 0.45 * fill[3] + 0.55} end
    local opac = num(op.opacity, 1)
    local edgecol = op["edge color"] and stripbraces(op["edge color"]) or (o["edge color"] and stripbraces(o["edge color"])) or "black"
    local ew = op["edge width"] and num(op["edge width"], 0.6) * 10 or defwidth
    local hs, hshow = hs_global, hshow_global
    if op["hidden edges"] ~= nil then hs, hshow = hiddenstyle(op["hidden edges"]) end
    local smooth = sol.info.smooth
    local crease = num(op.crease, smooth and 30 or 1)
    local outline = bool(op.outline, smooth)
    local gridmode = bool(op.grid, false)
    local facecolors = nil
    if op["face colors"] then
      facecolors = {}
      for i, c in ipairs(splitlist(stripbraces(op["face colors"]))) do facecolors[i] = rgb(c) end
    end
    local colorby = op["color by"] and trim(op["color by"]) or (facecolors and "index" or nil)
    if op["face colors"] and not op["color by"] then colorby = "index" end
    local palette = nil
    if op.palette then
      palette = {}
      for i, c in ipairs(splitlist(stripbraces(op.palette))) do palette[i] = rgb(c) end
    end
    -- Typen nach Eckenzahl (fuer color by=type)
    local typeidx = {}
    if colorby == "type" then
      local sizes, seen = {}, {}
      for _, f in ipairs(P.facets) do if not seen[#f] then seen[#f] = true; sizes[#sizes + 1] = #f end end
      table.sort(sizes)
      for i, s in ipairs(sizes) do typeidx[s] = i end
    end
    -- Palette nach Koordinate
    local pmin, pmax = math.huge, -math.huge
    local coordf = nil
    if colorby == "x" or colorby == "y" or colorby == "z" then
      coordf = function(c) return c[colorby] end
      for _, f in ipairs(P.facets) do
        local c = coordf(centroid(facepts(P, f)))
        pmin = math.min(pmin, c); pmax = math.max(pmax, c)
      end
    end
    local function palcolor(t)
      local pal = palette or {rgb("blue!70!white"), rgb("green!60!white"), rgb("yellow!90!orange"), rgb("red!80!white")}
      if #pal == 1 then return pal[1] end
      t = clamp01(t) * (#pal - 1)
      local i = floor(t); if i >= #pal - 1 then i = #pal - 2 end
      local s = t - i
      local a, b = pal[i + 1], pal[i + 2]
      return {a[1] + s * (b[1] - a[1]), a[2] + s * (b[2] - a[2]), a[3] + s * (b[3] - a[3])}
    end
    local facelist = {}
    if mode ~= "wireframe" and mode ~= "none" then
      for fi, f in ipairs(P.facets) do
        local L = facepts(P, f)
        local n = unit(newell(L))
        local c = fill
        if colorby == "index" and facecolors then c = facecolors[(fi - 1) % #facecolors + 1]
        elseif colorby == "type" then
          local list = facecolors or {fill, rgb("orange!80!yellow"), rgb("green!50!white"), rgb("red!55!white")}
          c = list[(typeidx[#f] - 1) % #list + 1]
        elseif coordf then
          local cv = coordf(centroid(L))
          c = palcolor((pmax > pmin) and (cv - pmin) / (pmax - pmin) or 0.5)
        end
        if op["face fill"] then
          -- face fill={3:red, 5:blue}
          for _, it in ipairs(splitlist(stripbraces(op["face fill"]))) do
            local idx, col = it:match("^%s*(%d+)%s*:%s*(.-)%s*$")
            if idx and tonumber(idx) == fi then c = rgb(col) end
          end
        end
        local issec = false
        if P.secfaces then
          local cL = centroid(L)
          for _, c0 in ipairs(P.secfaces) do
            if norm(sub(cL, c0)) < 1e-6 then c = rgb(P.seccolor); issec = true end
          end
        end
        local vdir = viewdirAt(centroid(L))
        local front = dot(n, vdir) >= 0
        local col
        local nn = n
        if not front then
          nn = mul(-1, n)
          if not op.fill or op["inner fill"] or colorby then
            col = (colorby and c ~= fill) and {c[1] * 0.85, c[2] * 0.85, c[3] * 0.85} or infill
          else
            col = infill
          end
        else
          col = c
        end
        local shaded
        if issec then col = c end
        if mode == "flat" or lightdir == nil then shaded = col
        elseif issec then shaded = shade(col, nn, lightdir, math.max(amb, 0.8), viewN, 0)
        else shaded = shade(col, nn, lightdir, amb, viewN, spec) end
        local facetop = opac
        if op["face opacity"] then
          for _, it in ipairs(splitlist(stripbraces(op["face opacity"]))) do
            local idx, val = it:match("^%s*(%d+)%s*:%s*(.-)%s*$")
            if idx and tonumber(idx) == fi then facetop = num(val, opac) end
          end
        end
        facelist[#facelist + 1] = {L, shaded, facetop}
      end
      for _, fl in ipairs(facelist) do
        push(AF(fl[1], {color = fl[2], contrast = 0, twoside = false, opacity = fl[3]}))
      end
    end
    -- Kanten
    if bool(op.edges, true) and mode ~= "none" then
      local segs, sil
      if gridmode then
        segs = {}
        for _, e in ipairs(edgemap(P)) do segs[#segs + 1] = {P.vertices[e[1]], P.vertices[e[2]]} end
        sil = {}
      else
        segs, sil = select_edges(P, crease, viewN, outline and not central)
      end
      local wire = (mode == "wireframe")
      if #segs > 0 then
        push(AL(segs, {color = edgecol, width = gridmode and ew * 0.6 or ew,
          hidden = wire or hshow, hiddenstyle = hs or "{2pt}{1.4pt}"}))
      end
      if #sil > 0 then
        push(AL(sil, {color = edgecol, width = ew, hidden = false}))
      end
      if gridmode and outline and not central then
        local _, sil2 = select_edges(P, 360, viewN, true)
        if #sil2 > 0 then push(AL(sil2, {color = edgecol, width = ew, hidden = false})) end
      end
    end
    -- Ecken
    if op.dots or op["vertex dots"] then
      push(AD(P.vertices, {color = stripbraces(op["dot color"] or "black"), scale = num(op["dot scale"], 1)}))
    end
    -- Nummern und Namen
    local C = polycenter(P)
    local C2 = g:Proj3d(C)
    local numbers = op.numbers and trim(op.numbers) or nil
    local labsize = op["label font"] and stripbraces(op["label font"]) or "\\small"
    local hiddenlabels = bool(op["hidden labels"], true)
    local vis = {}
    -- Sichtbarkeit von Ecken grob: Ecke sichtbar, wenn an einer Vorderflaeche
    for _, f in ipairs(P.facets) do
      local L = facepts(P, f)
      local n = newell(L)
      if dot(n, viewdirAt(centroid(L))) > 1e-9 then for _, i in ipairs(f) do vis[i] = true end end
    end
    local function vlabel(i, text, color)
      local p = P.vertices[i]
      local z = g:Proj3d(p)
      local d = z - C2
      local pos = anchor_for(d.re, d.im)
      if cpx.abs(d) < 1e-6 then pos = "N" end
      local hidden = not vis[i]
      if hidden and not hiddenlabels then return end
      local nodeopt = "font=" .. labsize .. ((hidden and ",text opacity=0.55") or "") .. (color and (",text=" .. color) or "")
      toplabels[#toplabels + 1] = {text, p, {pos = pos, dist = num(op["label distance"], 0.08), node_options = nodeopt}}
    end
    if sol.namedpts and not op["hide names"] then
      local sh = sol.cutshift or M(0, 0, 0)
      for _, np in ipairs(sol.namedpts) do
        local s, q = np[1], add(np[2], sh)
        if s ~= "" then
          for i, v in ipairs(P.vertices) do
            if norm(sub(v, q)) < 1e-6 then
              vlabel(i, "$" .. s .. "$", op["label color"] and stripbraces(op["label color"])); break
            end
          end
        end
      end
    end
    if numbers == "vertices" or numbers == "both" or numbers == "all" then
      for i = 1, #P.vertices do vlabel(i, tostring(i), "red!70!black") end
    end
    if numbers == "faces" or numbers == "both" or numbers == "all" then
      for fi, f in ipairs(P.facets) do
        local L = facepts(P, f)
        local cn = centroid(L)
        local n = newell(L)
        local front = dot(n, viewdirAt(cn)) > 0
        if front or hiddenlabels then
          toplabels[#toplabels + 1] = {tostring(fi), cn, {pos = "center", node_options = "font=\\scriptsize\\bfseries,text=" ..
            (front and "solidcolor!60!black" or "black!45") .. (front and ",fill=white,fill opacity=0.6,text opacity=1,inner sep=1pt,rounded corners=1pt" or "")}}
        end
      end
    end
  end

  for _, it in ipairs(items) do
    if it.kind == "solid" then emit_solid(it.sol)
    elseif it.kind == "section" then
      local op = it.op
      local sec = it.sec
      local col = op["section fill"] and stripbraces(op["section fill"]) or "red!65!white"
      local sopac = num(op["section opacity"], 1)
      local secstyle = op["section edge color"] and stripbraces(op["section edge color"]) or "red!60!black"
      local sw = num(op["section width"], 1) * 10
      local parts = it.parts
      -- Schnittflaeche: je Teil an der verschobenen Lage; ohne Teile (keep=none) am Ort
      local targets = {}
      if #parts == 0 then targets[1] = {shift = M(0, 0, 0), side = "above"} end
      for _, p in ipairs(parts) do targets[#targets + 1] = p end
      for ti, t in ipairs(targets) do
        local L = {}
        for i, p in ipairs(sec) do L[i] = add(p, t.shift) end
        if bool(op["section outline"], true) then
          -- eigene Flaeche ueber der Abschlussflaeche: leicht verschoben gegen Flimmern
          local n = unit(newell(L))
          local vdir = viewdirAt(centroid(L))
          local cc = rgb(col)
          local sh = cc
          if lightdir and not bool(op["flat section"], true) then
            local nn = dot(n, vdir) >= 0 and n or mul(-1, n)
            sh = shade(cc, nn, lightdir, amb, viewN, 0)
          end
          local eps = 0.002
          local off = dot(n, vdir) >= 0 and n or mul(-1, n)
          local L2 = {}
          for i, p in ipairs(L) do L2[i] = add(p, mul(eps, off)) end
          if #parts == 0 then
            push(AF(L2, {color = sh, contrast = 0, twoside = false, opacity = sopac}))
          end
          push(AL({L2}, {color = secstyle, width = sw, close = true,
            hidden = bool(op["hidden section"], true), hiddenstyle = hs_global or "{2pt}{1.4pt}"}))
        end
      end
    elseif it.kind == "seclabel" then
      local p = it.p
      local C2 = g:Proj3d(centroid(it.sol.section))
      local d = g:Proj3d(p) - C2
      toplabels[#toplabels + 1] = {"$" .. it.text .. "$", p, {pos = anchor_for(d.re, d.im), dist = 0.08,
        node_options = "font=\\small,text=red!50!black"}}
    elseif it.kind == "point" then
      local op = it.op
      local col = op.color and stripbraces(op.color) or "black"
      if not bool(op["no dot"], false) then
        push(AD({it.p}, {color = col, scale = num(op["dot scale"], 1), style = op.style and stripbraces(op.style) or "ball"}))
      end
      if op.label ~= false then
        local text = op.label and op.label ~= true and stripbraces(op.label) or ("$" .. it.name .. "$")
        if bool(op["show label"], true) then
          toplabels[#toplabels + 1] = {text, it.p, {pos = op.pos and trim(op.pos) or "NE", dist = num(op.distance, 0.08),
            node_options = "font=\\small" .. (op.color and (",text=" .. col) or "")}}
        end
      end
    elseif it.kind == "path" then
      local op = it.op
      local col = op.color and stripbraces(op.color) or "black"
      local w = num(op.width, 0.8) * 10
      local hs, hshow = hs_global, true
      if op.hidden ~= nil then hs, hshow = hiddenstyle(op.hidden) end
      if op.fill then
        local L = it.pts
        local fc = rgb(stripbraces(op.fill))
        push(AF(L, {color = fc, contrast = 0, twoside = false, opacity = num(op["fill opacity"], 0.6)}))
      end
      local arrows = 0
      if op.arrow or op["->"] then arrows = 1 end
      if op["<->"] then arrows = 2 end
      push(AL({it.pts}, {color = col, width = w, close = op.cycle and true or false, hidden = hshow,
        hiddenstyle = hs or "{2pt}{1.4pt}", style = op.style and dashof(stripbraces(op.style)) or "solid", arrows = arrows,
        arrowscale = {num(op["arrow scale"], 1), num(op["arrow scale"], 1)}}))
    elseif it.kind == "plane" then
      local op = it.op
      local col = rgb(op.fill and stripbraces(op.fill) or "yellow!70!orange")
      local f
      if op.size then
        local l = numlist(op.size)
        local A, n = it.plane[1], it.plane[2]
        -- Mittelpunkt: Lot vom Szenenmittelpunkt
        local Cb = M((bx3[1] + bx3[2]) / 2, (bx3[3] + bx3[4]) / 2, (bx3[5] + bx3[6]) / 2)
        if op.center then Cb = S.point(op.center) end
        local un = unit(n)
        local Cp = sub(Cb, mul(dot(sub(Cb, A), un), un))
        local u, v = face_basis(un)
        local a, b = (l[1] or 4) / 2, (l[2] or l[1] or 4) / 2
        f = {add(Cp, add(mul(-a, u), mul(-b, v))), add(Cp, add(mul(a, u), mul(-b, v))),
             add(Cp, add(mul(a, u), mul(b, v))), add(Cp, add(mul(-a, u), mul(b, v)))}
      else
        f = g:Plane2facet(it.plane, num(op.scale, 1))
      end
      if f then
        local sh = col
        if lightdir and bool(op.shaded, false) then
          local n = unit(newell(f))
          if dot(n, viewN) < 0 then n = mul(-1, n) end
          sh = shade(col, n, lightdir, amb, viewN, 0)
        end
        push(AF(f, {color = sh, contrast = 0, twoside = false, opacity = num(op.opacity, 0.45)}))
        if bool(op.border, true) then
          push(AL({f}, {color = op["border color"] and stripbraces(op["border color"]) or "black!60",
            width = 4, close = true, hidden = true, hiddenstyle = hs_global or "{2pt}{1.4pt}"}))
        end
        if op.label then
          toplabels[#toplabels + 1] = {stripbraces(op.label), f[3], {pos = "SW", dist = 0.1,
            node_options = "font=\\small"}}
        end
      end
    elseif it.kind == "axes" then
      local op = it.op
      local col = op.color and stripbraces(op.color) or "black"
      local labels = op.labels and splitlist(stripbraces(op.labels)) or {"$x$", "$y$", "$z$"}
      for i = 1, 3 do
        push(AL({{it.starts[i], it.ends[i]}}, {color = col, width = num(op.width, 0.5) * 10, arrows = 1,
          hidden = bool(op.hidden, true), hiddenstyle = hs_global or "{2pt}{1.4pt}",
          arrowscale = {num(op["arrow scale"], 0.8), num(op["arrow scale"], 0.8)}}))
        local d = g:Proj3d(it.ends[i]) - g:Proj3d(it.O)
        toplabels[#toplabels + 1] = {labels[i] or "", it.ends[i], {pos = anchor_for(d.re, d.im), dist = 0.1,
          node_options = "font=\\small"}}
      end
      if op.ticks then
        local step = num(op.ticks, 1)
        local segs = {}
        local tl = 0.08
        for i = 1, 3 do
          local e = sub(it.ends[i], it.O)
          local len = norm(e) - 0.3
          local u = unit(e)
          local w = (i == 3) and M(tl, 0, 0) or M(0, 0, tl)
          local t = step
          while t <= len + 1e-9 do
            local p = add(it.O, mul(t, u))
            segs[#segs + 1] = {sub(p, w), add(p, w)}
            if bool(op["tick labels"], true) then
              local d = g:Proj3d(w) - g:Proj3d(M(0, 0, 0))
              toplabels[#toplabels + 1] = {"$" .. fmt(t) .. "$", sub(p, w), {pos = (i == 3) and "W" or "S", dist = 0.05,
                node_options = "font=\\scriptsize"}}
            end
            t = t + step
          end
        end
        if #segs > 0 then push(AL(segs, {color = col, width = 4, hidden = false})) end
      end
    elseif it.kind == "angle" then
      local op = it.op
      push(AA(it.B, it.A, it.C, num(op.size, 0.3), {color = op.color and stripbraces(op.color) or "black",
        width = num(op.width, 0.5) * 10}))
    elseif it.kind == "label" then
      local op = it.op
      local nodeopt = op.font and ("font=" .. stripbraces(op.font)) or "font=\\small"
      if op.color then nodeopt = nodeopt .. ",text=" .. stripbraces(op.color) end
      if op["node"] then nodeopt = nodeopt .. "," .. stripbraces(op.node) end
      toplabels[#toplabels + 1] = {it.text, it.p, {pos = op.pos and trim(op.pos) or "center", dist = num(op.distance, 0),
        node_options = nodeopt}}
    elseif it.kind == "facetext" then
      local sol = self.solids[it.solname]
      if sol and sol.P.facets[it.face] then
        local L = facepts(sol.P, sol.P.facets[it.face])
        local n = unit(newell(L))
        local cn = centroid(L)
        local front = dot(n, viewdirAt(cn)) > 0
        if front or bool(it.op.hidden, false) then
          local u, v
          if it.op.direction then
            local l = numlist(it.op.direction)
            u = unit(M(l[1], l[2], l[3]))
            u = unit(sub(u, mul(dot(u, n), n)))
            v = cross(n, u)
          else
            u, v = face_basis(n)
            -- Text aufrecht: v soll moeglichst nach oben (Bildschirm) zeigen
            local pu = g:Proj3d(add(cn, v)) - g:Proj3d(cn)
            if pu.im < 0 then u = mul(-1, u); v = mul(-1, v) end
          end
          local rot = num(it.op.rotate, 0) * pi / 180
          if rot ~= 0 then u, v = add(mul(cos(rot), u), mul(sin(rot), v)), add(mul(-sin(rot), u), mul(cos(rot), v)) end
          local nodeopt = it.op.font and ("font=" .. stripbraces(it.op.font)) or "font=\\bfseries"
          if it.op.color then nodeopt = nodeopt .. ",text=" .. stripbraces(it.op.color) end
          local sc2 = num(it.op.scale, 1)
          if sc2 ~= 1 then nodeopt = nodeopt .. ",scale=" .. sc2 end
          local p = cn
          if it.op.shift then
            local l = numlist(it.op.shift)
            p = add(p, add(mul(l[1] or 0, u), mul(l[2] or 0, v)))
          end
          toplabels[#toplabels + 1] = {it.text, p, {pos = "center", dir = {u, v}, node_options = nodeopt}}
        end
      end
    elseif it.kind == "tikz" then
      after[#after + 1] = it.code
    end
  end

  if exact then
    if #elems > 0 then g:Dscene3d(elems) end
  else
    S.painter(g, {faces = faces_p, lines = lines_p, dots = dots_p, viewN = viewN, central = central,
      camera = camera, x1 = x1, y1 = y1, scale = scale, box = bx3})
  end
  -- Beschriftungen obenauf
  for _, l in ipairs(toplabels) do
    local ok, err = pcall(function() g:Dlabel3d(l[1], l[2], l[3]) end)
    if not ok then warn("label: " .. tostring(err)) end
  end
  -- eigene TikZ-Befehle mit 3D-Koordinaten
  if #after > 0 then
    local O = g:Proj3d(M(0, 0, 0))
    local ex, ey, ez = g:Proj3d(M(1, 0, 0)), g:Proj3d(M(0, 1, 0)), g:Proj3d(M(0, 0, 1))
    local function cm(z) return g:Coord(z):gsub("[()]", "") end
    local o2 = g:Coord(O)
    local function vec(z)
      local a = g:Coord(z):gsub("[()]", "")
      local b = o2:gsub("[()]", "")
      local ax, ay = a:match("([^,]+),([^,]+)")
      local bx2, by2 = b:match("([^,]+),([^,]+)")
      return string.format("(%.5fcm,%.5fcm)", tonumber(ax) - tonumber(bx2), tonumber(ay) - tonumber(by2))
    end
    g:Writeln("\\begin{scope}[shift={" .. o2 .. "}, x={" .. vec(ex) .. "}, y={" .. vec(ey) .. "}, z={" .. vec(ez) .. "}]")
    for _, code in ipairs(after) do g:Writeln(code) end
    g:Writeln("\\end{scope}")
  end
  g:Savetofile(file)
  return g
end

function S.end_scene(file)
  local sc = S.scene
  if not sc then return end
  local ok, err = pcall(function() sc:render(file) end)
  if not ok then
    warn(tostring(err))
    local fh = io.open(file, "w")
    fh:write("\\begin{tikzpicture}\\node[red,font=\\small]{tikz-solids: " ..
      tostring(err):gsub("[\\{}%%#&_^$~]", "") .. "};\\end{tikzpicture}%\n")
    fh:close()
  end
  current_scene = nil
end

-- Szene abschliessen: Cache pruefen, rechnen, einlesen
function S.finish(file, force)
  local sc = S.scene
  if not sc then return end
  if not S.codehash then
    local path = kpse and kpse.find_file and kpse.find_file("tikz-solids.lua", "lua") or nil
    local fh = path and io.open(path, "rb")
    S.codehash = fh and md5.sumhexa(fh:read("*a")) or S.version
    if fh then fh:close() end
  end
  local parts = {S.version, S.codehash, sc.rawopts or ""}
  for _, obj in ipairs(sc.objs) do
    parts[#parts + 1] = obj.kind .. "\1" .. obj.opts .. "\1" .. table.concat(obj.args, "\2")
  end
  local h = md5.sumhexa(table.concat(parts, "\0"))
  local head = "% tikz-solids " .. h
  local cached = false
  if not force then
    local fh = io.open(file, "r")
    if fh then
      local l = fh:read("*l"); fh:close()
      cached = (l == head)
    end
  end
  if cached then
    S.end_scene_values()
  else
    local t0 = os.clock()
    S.end_scene(file)
    texio.write_nl("log", string.format("tikz-solids: %s computed in %.2f s", file, os.clock() - t0))
    local fh = io.open(file, "r")
    local body = fh and fh:read("*a") or ""
    if fh then fh:close() end
    fh = io.open(file, "w")
    fh:write(head .. "\n" .. body)
    fh:close()
  end
  tex.sprint("\\input{" .. file .. "}")
end

-- nur Werte/Geometrie (wenn das Bild aus dem Cache kommt)
function S.end_scene_values()
  local sc = S.scene
  if not sc then return end
  for _, obj in ipairs(sc.objs) do
    pcall(function()
      if obj.kind == "solid" then
        local op, order = parsekeys(obj.opts)
        op.__order = order
        local P, info = S.make(obj.args[1], op)
        local name = op.name and trim(op.name) or ("solid" .. (#sc.order + 1))
        local sol = {P = P, info = info, o = op, name = name}
        sc.solids[name] = sol; S.registry[name] = sol; sc.order[#sc.order + 1] = sol
        storevalues(name, P)
        if op.names then
          local nm = (op.names == true or trim(op.names) == "auto") and (info.names or {}) or splitlist(stripbraces(op.names))
          for i, s in ipairs(nm) do if s ~= "" then S.points[s] = P.vertices[i] end end
        end
      elseif obj.kind == "cut" then
        local name = trim(obj.args[1])
        local sol = sc.solids[name]
        if sol then
          local op = parsekeys(obj.opts)
          local plane = S.plane(obj.args[2])
          local k1, k2, sec = S.cut(sol.P, plane)
          local t = S.values[name] or {}
          local Pa, Pb = facets2poly(k1), facets2poly(k2)
          if sec then
            local Fa = poly2facets(Pa); Fa[#Fa + 1] = sec; Pa = facets2poly(Fa)
            local s2 = {}; for i = #sec, 1, -1 do s2[#s2 + 1] = sec[i] end
            local Fb = poly2facets(Pb); Fb[#Fb + 1] = s2; Pb = facets2poly(Fb)
          end
          t["section area"] = sec and norm(newell(sec)) / 2 or 0
          t["section vertices"] = sec and #sec or 0
          t["volume above"] = volume(Pa); t["volume below"] = volume(Pb)
          S.values[name] = t
          if sec and op["section names"] then
            for i, s in ipairs(splitlist(stripbraces(op["section names"]))) do if sec[i] then S.points[s] = sec[i] end end
          end
        end
      elseif obj.kind == "point" then
        S.points[trim(obj.args[1])] = S.point(obj.args[2])
      end
    end)
  end
  current_scene = nil
end

----------------------------------------------------------------------------
-- Netz (2D) als TikZ-Code
----------------------------------------------------------------------------
function S.net(kind, opts)
  local o, order = parsekeys(opts or "")
  o.__order = order
  local P
  if S.registry[trim(kind)] and not o.rebuild then
    P = copypoly(S.registry[trim(kind)].P)
  else
    P = S.make(kind, o)
  end
  local nets = ld.unfold_polyhedron
  if not nets then error("tikz-solids: luadraw_cvx_polyhedra_nets not available") end
  local tabs = bool(o.tabs, false)
  local root = S.rootface(P, o.root)
  local net = ld.unfold_polyhedron(P, {to2d = true, tabs = tabs, root = root, rotate = num(o.rotate, 0),
    tabs_wd = num(o["tab width"], 0.25), tabs_lg = num(o["tab length"], 0.6)})
  if not net then error("tikz-solids: cannot unfold") end
  local sc = num(o.scale, 1)
  local out = {}
  local function w(s) out[#out + 1] = s end
  local function pt(z) return string.format("(%.4f,%.4f)", z.re * sc, z.im * sc) end
  local fill = o.fill and stripbraces(o.fill) or "solidcolor!25!white"
  local facecolors = o["face colors"] and splitlist(stripbraces(o["face colors"])) or nil
  local colorby = o["color by"] and trim(o["color by"]) or (facecolors and "index" or nil)
  local sizes, typeidx = {}, {}
  if colorby == "type" then
    local seen = {}
    for _, f in ipairs(P.facets) do if not seen[#f] then seen[#f] = true; sizes[#sizes + 1] = #f end end
    table.sort(sizes)
    for i, s in ipairs(sizes) do typeidx[s] = i end
  end
  local edgecol = o["edge color"] and stripbraces(o["edge color"]) or "black"
  local ew = num(o["edge width"], 0.6)
  w("\\begin{tikzpicture}[line join=round" .. (o["picture options"] and ("," .. stripbraces(o["picture options"])) or "") .. "]")
  if tabs and net.tabs then
    for _, t in ipairs(net.tabs) do
      local s = {}
      for _, z in ipairs(t) do s[#s + 1] = pt(z) end
      w("\\path[solid net tab]" .. table.concat(s, "--") .. ";")
    end
  end
  for fi, f in ipairs(net.facets) do
    if #f > 0 then
      local c = fill
      local nv = #f
      if colorby == "index" and facecolors then c = facecolors[(fi - 1) % #facecolors + 1]
      elseif colorby == "type" then
        local list = facecolors or {fill, "orange!40!white", "green!30!white", "red!30!white"}
        c = list[(typeidx[nv] - 1) % #list + 1]
      end
      local s = {}
      for _, z in ipairs(f) do s[#s + 1] = pt(z) end
      w("\\path[fill=" .. c .. ",draw=" .. edgecol .. ",line width=" .. ew .. "pt]" .. table.concat(s, "--") .. "--cycle;")
    end
  end
  -- Faltlinien gestrichelt?  (Innenkanten = gemeinsame Kanten benachbarter Flaechen)
  if bool(o["fold lines"], false) then
    local seen = {}
    local cnt = {}
    for _, f in ipairs(net.facets) do
      for j = 1, #f do
        local a, b = f[j], f[j % #f + 1]
        local ka = string.format("%.3f;%.3f", a.re, a.im)
        local kb = string.format("%.3f;%.3f", b.re, b.im)
        local k = (ka < kb) and (ka .. "|" .. kb) or (kb .. "|" .. ka)
        cnt[k] = (cnt[k] or 0) + 1
        seen[k] = {a, b}
      end
    end
    for k, c in pairs(cnt) do
      if c == 2 then w("\\draw[solid net fold]" .. pt(seen[k][1]) .. "--" .. pt(seen[k][2]) .. ";") end
    end
  end
  if bool(o.numbers, false) then
    for fi, f in ipairs(net.facets) do
      if #f > 0 then w("\\node[solid net number] at " .. pt(cpx.isobar(f)) .. " {" .. fi .. "};") end
    end
  end
  if bool(o["edge numbers"], false) and net.twins then
    for k, t in ipairs(net.twins) do
      for _, e in ipairs(t) do
        local a, b = e[1], e[2]
        local m = (a + b) / 2
        local d = b - a
        local nn = cpx.I * d / cpx.abs(d)
        w("\\node[solid net edge number] at " .. pt(m - 0.15 / sc * nn) .. " {" .. k .. "};")
      end
    end
  end
  w("\\end{tikzpicture}")
  -- Werte
  if o.name then storevalues(trim(o.name), P) end
  return table.concat(out, " ")
end

return S
