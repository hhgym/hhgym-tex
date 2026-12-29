-- hhgym-cartesian-bodies.lua -- Bibliothek bodies: Koerper aus eigenen Punkten, Schnitte und ihre wahre Gestalt
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Rechnung: hhgym-cartesian-calc-bodies.lua
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local R = require("hhgym-cartesian-calc-positions")
local B = require("hhgym-cartesian-calc-spheres")
local T = require("hhgym-cartesian-calc-construct")
local D = require("hhgym-cartesian-calc-bodies")
local G = require("hhgym-cartesian-construct")
local S = require("hhgym-cas-text")
local K = require("hhgym-base")
local M = {}
local set, bool, trim, number, list = C.set, K.bool, K.trim, C.number, C.list
local add, sub, norm = C.vadd, C.vsub, C.vnorm

local function floats(k) local V = {} for i, v in ipairs(k.V) do V[i] = k.round and v or O.floats(v) end return V end
M.floats = floats
local function middle(V) local c = { 0, 0, 0 } for _, v in ipairs(V) do c = add(c, v, 1 / #V) end return c end
local function space() if C.scenedim() ~= 3 then O.fail("Körper gehören in den Raum") end end

C.known.solid = set "label,labels,points,color,opacity,edges,width,lengths,vectors,pos,dist"
function C.commands.solid(op, s)
  space()
  local L = C.placing(op)
  for _, n in ipairs(list(s)) do
    local k = D.get(n)
    local V = floats(k)
    local col = C.color(op, "cartarrow")
    local c = middle(V)
    if not C.visible() then
      for _, v in ipairs(V) do C.emit { type = "path", pts = { v, v } } end
    else
      local vs, fs = {}, {}
      for i, v in ipairs(V) do vs[i] = ("(%.7f,%.7f,%.7f)"):format(v[1], v[2], v[3]) end
      for i, f in ipairs(k.F) do fs[i] = "{" .. table.concat(f, ",") .. "}" end
      local o = number(op.opacity, 0.3, "opacity")
      tsolids.scene:add("solid", ("vertices={%s},faces={%s},opacity=%g,fill=%s%s%s"):format(table.concat(vs, ","), table.concat(fs, ","), o, col .. "!45!white",
        bool(op.edges, true) and "" or ",edges=false", (op.width and ",edge width=" .. number(op.width, 0.6, "width") or "") .. (k.round and ",crease=30,outline=true" or "")), "custom")
    end
    for _, v in ipairs(V) do C.hint(v) end
    if not k.round then
      if bool(op.points, false) then G.vertices(op, L, V, bool(op.labels, true) and k.names or {}, C.color({}, "cartpoint"), true)
      elseif bool(op.labels, true) then
        for i, v in ipairs(V) do if k.names[i] then C.label(L, { v, c }, "$" .. O.nametex(k.names[i]) .. "$", k.names[i], "away", 0.08, "black") end end
      end
      if bool(op.lengths, false) then       -- jede Kante einmal
        local seen = {}
        for _, f in ipairs(k.F) do for i, a in ipairs(f) do
          local b = f[i % #f + 1]
          local key = math.min(a, b) .. "-" .. math.max(a, b)
          if not seen[key] then
            seen[key] = true
            C.label(L, { add(V[a], sub(V[b], V[a]), 0.5), c }, "$" .. O.numtex(T.root(T.square(T.sub(k.V[b], k.V[a]))), { lang = C.scenelang() }) .. "$", key, "away", 0.06, "black")
          end
        end end
      end
    end
    if C.wants(op, "position") and not k.round then
      for _, v in ipairs(V) do if norm(v) > 1e-9 then C.arrow({ 0, 0, 0 }, v, C.color({}, "cartarrow"), 0.8) end end
    end
    if op.label then C.label(L, { c }, C.caption(op, "$" .. O.nametex(n) .. "$"), n, "center", 0, "black") end
  end
  C.unused(L)
end

-- Schnitt eines Koerpers mit einer Ebene
C.known.section = set "name,names,label,points,lengths,color,fill,opacity,border,width,dashed,vectors,pos,dist"
local function pair(s)
  local N = T.expand(list(s), "solid")
  if #N ~= 2 then O.fail("ein Körper und eine Ebene erwartet, zum Beispiel P,E") end
  if not D.solids[N[1]] then N[1], N[2] = N[2], N[1] end
  return D.get(N[1]), N
end
local function store(op, Q, k)             -- Schnittfiguren festlegen: name=s (Vieleck), names={K,L,M} (Ecken)
  local own = op.names and op.names ~= true and list(op.names) or {}
  local at = 0
  for i, V in ipairs(Q) do
    local g = { V = V, round = k.round, names = {} }
    for j, v in ipairs(V) do if own[at + j] then O.set(own[at + j], v, "point") g.names[j] = own[at + j] end end
    at = at + #V
    if op.name then T.store.polygon(trim(op.name) .. (#Q > 1 and i or ""), g) end
    Q[i] = g
  end
  if #own > at then O.fail(#own .. " Namen, aber nur " .. at .. " Ecken") end
  return Q
end
local function gon(op, g, key)             -- Vieleck zeichnen, auch mit Naeherungswerten
  local V = floats(g)
  local col = C.color(op, "cartresult")
  local o = number(op.opacity, 0.45, "opacity")
  if o > 0 and bool(op.fill, true) or type(op.fill) == "string" and op.fill ~= "false" then
    C.emit { type = "face", pts = V, color = type(op.fill) == "string" and op.fill ~= "true" and op.fill or col, opacity = o }
  end
  local Z = { table.unpack(V) }
  Z[#Z + 1] = V[1]
  if op.border ~= "false" then C.emit { type = "path", pts = Z, color = type(op.border) == "string" and op.border or col, width = number(op.width, 1.1, "width"), dash = bool(op.dashed, false) } end
  local L = C.placing(op)
  if not g.round and (bool(op.points, false) or #g.names > 0) then G.vertices(op, L, V, g.names, col, bool(op.points, false)) end
  if bool(op.lengths, false) and not g.round then
    for i, v in ipairs(V) do
      local j = i % #V + 1
      C.label(L, { add(v, sub(V[j], v), 0.5), middle(V) }, "$" .. O.numtex(T.root(T.square(T.sub(g.V[j], g.V[i]))), { lang = C.scenelang() }) .. "$", "length" .. i, "away", 0.06, C.color({}, "black"))
    end
  end
  if op.label then C.label(L, { middle(V) }, op.label ~= true and C.caption(op, nil) or nil, key or "section", "center", 0, C.color({}, "black")) end
  C.unused(L)
end
M.gon = gon
function C.commands.section(op, s)
  space()
  local k, N = pair(s)
  T.names({ N[2] }, function(Q)
    local f = T.flat(Q[1], "plane")
    local V = D.section(k, f)
    if #V == 0 then O.fail(N[1] .. " und " .. N[2] .. " haben keine Schnittfläche") end
    for i, g in ipairs(store(op, V, k)) do gon(op, g) end
    C.names()
    if C.wants(op, "normal") then
      local n = G.unit(O.floats(f.n))
      local c = middle(floats(V[1]))
      C.arrow(c, add(c, n, 1.2), C.color({}, "cartpoint"), 1)
    end
  end)
end

-- Schnitte mit den Koordinatenebenen oder mit anderen Ebenen
C.known.coordinatesections = set "planes,color,opacity,width,points,lengths,label,coordinates,pos,dist"
function C.commands.coordinatesections(op, s)
  space()
  local E = op.planes and op.planes ~= true and list(op.planes) or { "x1x2", "x2x3", "x1x3" }
  local known = { x1x2 = 1, x2x3 = 1, x1x3 = 1 }
  local own = false
  for _, x in ipairs(E) do own = own or not known[x] end
  local col = C.color(op, "cartresult")
  for _, n in ipairs(list(s)) do
    local count = 0
    if D.solids[n] or T.polygons[n] then
      local k = D.solids[n]
      if not k then O.fail(n .. " ist kein Körper, keine Kugel, Gerade oder Ebene") end
      for _, x in ipairs(E) do
        T.names({ x }, function(Q)
          for _, V in ipairs((D.section(k, T.flat(Q[1], "plane")))) do
            count = count + 1
            gon({ color = col, opacity = op.opacity or "0.35", width = op.width, points = op.points, lengths = op.lengths }, { V = V, round = k.round, names = {} })
          end
        end)
      end
    else
      T.names({ n, table.unpack(E) }, function(Q)
        local f = P.flats[Q[1]]
        if not f and not B.balls[Q[1]] then O.fail(n .. " ist kein Körper, keine Kugel, Gerade oder Ebene") end
        if f and not own and #E == 3 then
          count = 1
          if f.kind == "line" then C.commands.tracepoints({ color = col, label = op.label, coordinates = op.coordinates, pos = op.pos, dist = op.dist }, Q[1])
          else C.commands.tracelines({ color = col, label = op.label, width = op.width, pos = op.pos, dist = op.dist }, Q[1]) end
          return
        end
        for i = 2, #Q do
          local r = R.classify { Q[1], Q[i] }
          if r.circle then
            count = count + 1
            local c, q = O.floats(r.circle.c), math.sqrt(O.floats({ r.circle.r2 })[1])
            local pts = G.ring(c, q, O.floats(r.circle.n))
            C.emit { type = "face", pts = pts, color = col, opacity = number(op.opacity, 0.35, "opacity") }
            C.emit { type = "path", pts = pts, color = col, width = number(op.width, 1.1, "width") }
          elseif r.points or r.point then
            for _, p in ipairs(r.points or { r.point }) do count = count + 1 C.emit { type = "dot", p = O.floats(p), color = col } end
          elseif r.line then
            count = count + 1
            r.line.kind = "line"
            local g = P.finish(r.line)
            g.name = "cartq" .. n .. i
            P.flats[g.name] = g
            C.commands.line({ color = col, label = "none", width = op.width, vectors = "false" }, g.name)
            P.flats[g.name] = nil
          end
        end
      end)
    end
    if count == 0 then O.fail(n .. " schneidet keine dieser Ebenen") end
  end
end

-- wahre Gestalt als eigenes ebenes Bild
local shapeknown = set "scale,color,fill,opacity,lengths,points,width,rotate,area,right angles,label,pos,dist"
function M.trueshape(opts, s, env)
  if C.scenedim() then C.warn("\\cartTrueShape steht außerhalb von cartscene") return end
  local ok, err = O.guarded(function()
    local op = C.options(C.clock(opts), shapeknown, "\\cartTrueShape")
    s = C.clock(s)
    local g = T.polygons[trim(s)]
    local N = list(s)
    if not g and #N == 2 then
      local k, Z = pair(s)
      local Q = T.names({ Z[2] }, function(Q) return (D.section(k, T.flat(Q[1], "plane"))) end)
      if #Q == 0 then O.fail(s .. ": keine Schnittfläche") end
      g = { V = Q[1], round = k.round, names = {} }
    elseif not g then
      local _, names, X = G.corners(s)
      if not T.flatpoints(X) then O.fail("die Ecken liegen nicht in einer Ebene") end
      g = { V = X, names = names }
    end
    local V, len = D.outline(g)
    local w = math.rad(number(op.rotate, 0, "rotate"))
    for i, p in ipairs(V) do V[i] = { p[1] * math.cos(w) - p[2] * math.sin(w), p[1] * math.sin(w) + p[2] * math.cos(w) } end
    C.begin("dim=2,vectors=false,scale=" .. number(op.scale, 1, "scale"), env)
    local good, e = O.guarded(function()
      local col = C.color(op, "cartresult")
      local c = { 0, 0 }
      for _, v in ipairs(V) do c = add(c, v, 1 / #V) end
      if bool(op.fill, true) then
        C.emit { type = "face", pts = V, color = type(op.fill) == "string" and op.fill ~= "true" and op.fill or col, opacity = number(op.opacity, 0.3, "opacity") }
      end
      local Z = { table.unpack(V) }
      Z[#Z + 1] = V[1]
      C.emit { type = "path", pts = Z, color = col, width = number(op.width, 1.1, "width") }
      local L = C.placing(op)
      if not g.round then
        local names = g.names or {}
        for i, v in ipairs(V) do
          if bool(op.points, true) and names[i] then
            C.emit { type = "dot", p = v, color = "black" }
            C.label(L, { v, c }, "$" .. O.nametex(names[i]) .. "$", names[i], "away", 0.08, "black")
          end
          if bool(op.lengths, true) then
            C.label(L, { add(v, sub(V[i % #V + 1], v), 0.5), c }, "$" .. O.numtex(len[i], { lang = env.lang }) .. "$", "length" .. i, "away", 0.06, "black")
          end
          if bool(op["right angles"], false) then
            local a, b = G.unit(sub(V[(i - 2) % #V + 1], v)), G.unit(sub(V[i % #V + 1], v))
            if math.abs(G.dot(a, b)) < 1e-7 then
              local h = 0.3 / number(op.scale, 1, "scale")
              C.emit { type = "path", pts = { add(v, a, h), add(add(v, a, h), b, h), add(v, b, h) }, color = col, width = 0.7 }
            end
          end
        end
        if bool(op.area, false) then C.label(L, { c }, "$A=" .. O.numtex(D.area(g), { lang = env.lang }) .. "$", "area", "center", 0, "black") end
      end
      C.unused(L)
      return true
    end)
    C.finish()
    if not good then C.warn(e) end
    return true
  end)
  if not ok then C.warn(err) end
end
return M
