-- hhgym-cartesian-projections.lua -- Bibliothek projections: Schatten und Projektionen, Risse mit hhgym-descriptive
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Genaue Bilder von Punkten, Geraden und Vielecken liefert hhgym-cartesian-calc-construct.lua (projection);
-- die Umrisse von Koerpern und Kugeln werden hier mit Naeherungswerten gezeichnet.
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local B = require("hhgym-cartesian-calc-spheres")
local T = require("hhgym-cartesian-calc-construct")
local D = require("hhgym-cartesian-calc-bodies")
local G = require("hhgym-cartesian-construct")
local K = require("hhgym-base")
local M = {}
local set, bool, trim, number, list = C.set, K.bool, K.trim, C.number, C.list
local add, sub, norm = C.vadd, C.vsub, C.vnorm
local dot, unit, cross = G.dot, G.unit, G.cross

-- Projektion in Zahlen auf die Ebene f
local function numeric(f, o)
  local n, d = O.floats(f.n), O.floats({ f.d })[1]
  if o.center then
    local z = O.floats(T.point(trim(o.center)))
    return function(p)
      local q = dot(n, sub(p, z))
      local t = (d - dot(n, z)) / q
      if math.abs(q) < 1e-9 or t < 1e-9 then O.fail("ein Teil des Körpers liegt auf der falschen Seite des Zentrums, sein Bild ist nicht beschränkt") end
      return add(z, sub(p, z), t)
    end, z
  end
  local u = n
  if o.direction then
    local w = trim(o.direction)
    u = P.flats[w] and O.floats(P.flats[w].D[1]) or O.floats(O.vector(w))
  end
  local q = dot(n, u)
  if math.abs(q) < 1e-9 then O.fail("die Projektionsrichtung ist parallel zur Bildebene") end
  return function(p) return add(p, u, (d - dot(n, p)) / q) end, nil, u
end
-- konvexe Huelle von Punkten der Ebene mit der Normalen n
local function hull(V, n)
  n = unit(n)
  local a = math.abs(n[3]) > 0.9 and { 1, 0, 0 } or { 0, 0, 1 }
  local u = unit(cross(a, n))
  local v = cross(n, u)
  local Q = {}
  for i, p in ipairs(V) do Q[i] = { dot(p, u), dot(p, v), p } end
  table.sort(Q, function(p, q) if math.abs(p[1] - q[1]) > 1e-9 then return p[1] < q[1] end return p[2] < q[2] end)
  local function half(from, to, step)
    local H = {}
    for i = from, to, step do
      local p = Q[i]
      while #H > 1 do
        local a_, b = H[#H - 1], H[#H]
        if (b[1] - a_[1]) * (p[2] - a_[2]) - (b[2] - a_[2]) * (p[1] - a_[1]) <= 1e-9 then H[#H] = nil else break end
      end
      H[#H + 1] = p
    end
    H[#H] = nil
    return H
  end
  local R = {}
  for _, H in ipairs { half(1, #Q, 1), half(#Q, 1, -1) } do for _, p in ipairs(H) do R[#R + 1] = p[3] end end
  return R
end

C.known.shadow = set "onto,direction,center,name,rays,color,ray color,opacity,edges,points,label,labels,coordinates,width,right angles,pos,dist"
local primes = { "\\prime", "\\prime\\prime", "\\prime\\prime\\prime" }
function C.commands.shadow(op, s)
  if C.scenedim() ~= 3 then O.fail("\\cartShadow geht nur im Raum") end
  if op.direction and op.center then O.fail("entweder direction (parallel) oder center (von einem Punkt aus)") end
  local onto = op.onto and op.onto ~= true and list(op.onto) or { "x1x2" }
  local L, own, used = C.placing(op), op.name and list(op.name) or {}, 0
  local col = C.color(op, "black!60")
  local rc = op["ray color"] or C.color({}, "cartresult")
  for k, w in ipairs(onto) do
    T.names({ w }, function(Q)
      local f = T.flat(Q[1], "plane")
      local F, z = numeric(f, op)
      local exact = T.map("projection", true, Q[1], op)
      local mark = "^{" .. (primes[k] or "(" .. k .. ")") .. "}"
      local rays = op.rays
      local function ray(p, q)
        if norm(sub(q, p)) > 1e-9 then C.emit { type = "path", pts = { z or p, q }, color = rc, width = 0.5, dash = true } end
      end
      local function outline(pts)
        local o = number(op.opacity, 0.35, "opacity")
        if o > 0 then C.emit { type = "face", pts = pts, color = col, opacity = o } end
        local Z = { table.unpack(pts) }
        Z[#Z + 1] = pts[1]
        C.emit { type = "path", pts = Z, color = col, width = number(op.width, 0.8, "width") }
      end
      local function corners(g, V)           -- Bilder der Ecken mit Namen A', B', ..
        if not (bool(op.points, false) or bool(op.labels, false)) then return end
        local c = { 0, 0, 0 }
        for _, v in ipairs(V) do c = add(c, v, 1 / #V) end
        for i, v in ipairs(V) do
          C.emit { type = "dot", p = v, color = col }
          if g.names and g.names[i] then C.label(L, { v, c }, "$" .. O.nametex(g.names[i]) .. mark .. "$", g.names[i], "away", 0.08, col) end
        end
      end
      for _, n in ipairs(list(s)) do
        local g = D.solids[n] or T.polygons[n]
        local pts = T.group(n)
        if g then
          local V, W = {}, {}
          for i, v in ipairs(g.V) do V[i] = g.round and v or O.floats(v) W[i] = F(V[i]) end
          if T.polygons[n] then
            local H = hull(W, O.floats(f.n))
            if #H < 3 then C.emit { type = "path", pts = { H[1], H[2] or H[1] }, color = col, width = 1.2 } else outline(W) end
          elseif D.convex(g) then outline(hull(W, O.floats(f.n)))
          else for _, a in ipairs(g.F) do local A = {} for i, x in ipairs(a) do A[i] = W[x] end if #hull(A, O.floats(f.n)) > 2 then C.emit { type = "face", pts = A, color = col .. "!45!white", opacity = number(op.opacity, 1, "opacity") } end end end
          if D.solids[n] and not g.round and bool(op.edges, false) then
            local seen = {}
            for _, a in ipairs(g.F) do for i, x in ipairs(a) do
              local y = a[i % #a + 1]
              if not seen[x .. "-" .. y] then seen[y .. "-" .. x] = true C.emit { type = "path", pts = { W[x], W[y] }, color = col, width = 0.5 } end
            end end
          end
          if not g.round then
            corners(g, W)
            if bool(rays, false) then for i, v in ipairs(V) do ray(v, W[i]) end end
          elseif bool(rays, false) then for i = 1, 72, 9 do ray(V[i], W[i]) end end
        elseif pts and #pts == 2 then      -- Strecke
          local a, b = O.floats(T.point(pts[1])), O.floats(T.point(pts[2]))
          C.emit { type = "path", pts = { F(a), F(b) }, color = col, width = number(op.width, 1, "width") }
          if bool(rays, true) then ray(a, F(a)) ray(b, F(b)) end
        elseif B.balls[n] or T.circles[n] then
          local b = B.balls[n] or T.circles[n]
          local c, r = O.floats(b.c), math.sqrt(O.floats({ b.r2 })[1])
          local axis = b.n and O.floats(b.n)
          if not axis then
            local _, _, u = numeric(f, op)
            if z then
              local e = sub(z, c)
              local d = norm(e)
              if d <= r then O.fail("das Zentrum liegt in der Kugel") end
              c, r, axis = add(c, e, r * r / d / d), r * math.sqrt(1 - r * r / d / d), e
            else axis = u end
          end
          local W, V = {}, G.ring(c, r, axis)
          V[#V] = nil
          for i, v in ipairs(V) do W[i] = F(v) end
          outline(W)
          if bool(rays, false) then for i = 1, 90, 15 do ray(V[i], W[i]) end end
        elseif P.flats[n] then
          local ok, g_ = pcall(T.movedflat, T.flat(n, "line"), exact)
          if not ok then O.fail("das Bild von " .. n .. " ist ein Punkt") end
          local id = "cartp" .. k .. n
          g_.name, P.flats[id] = id, g_
          O.shown[id] = P.nametex(n) .. mark
          C.commands.line({ color = col, label = op.label, width = op.width, vectors = "false", pos = op.pos, dist = op.dist }, id)
          P.flats[id] = nil
        else                               -- Punkt, genau
          local v = T.point(n)
          local x = exact(v)
          used = used + 1
          local q = O.floats(x)
          ray(O.floats(v), bool(rays, true) and q or O.floats(v))
          local text
          if own[used] then O.set(own[used], x, "point") text = O.nametex(own[used])
          elseif O.kind(n) then text = O.nametex(n) .. mark end
          if bool(op.coordinates, false) then text = (text or "") .. O.pointtex(nil, x, { lang = C.scenelang() }) end
          C.emit { type = "dot", p = q, color = col }
          if text then C.label(L, { q }, C.caption(op, "$" .. text .. "$"), own[used] or n, "below right", 0.08, col) end
        end
      end
    end)
  end
  C.names()
  if #own > used then O.fail(#own .. " Namen, aber nur " .. used .. " Bildpunkte") end
  C.unused(L)
end

------------------------------------------------------------------------
-- Risse mit hhgym-descriptive: x nach rechts = x_2, y nach hinten = -x_1, z nach oben = x_3
------------------------------------------------------------------------
local viewknown = set "views,projection,projectors,points,color,lines"
local function at(p) return ("%.5f,%.5f,%.5f"):format(p[2], -p[1], p[3]) end
function M.views(opts, s, installed)
  local r, err = O.guarded(function()
    if not installed then O.fail("\\cartViews braucht das Paket hhgym-descriptive") end
    local own, rest = {}, {}
    for _, e in ipairs(K.parse(C.clock(opts)).order) do
      if viewknown[e.k] then own[e.k] = type(e.v) == "string" and K.stripbraces(e.v) or e.v == nil and true or e.v else rest[#rest + 1] = e.raw end
    end
    local out, dots, done = {}, {}, {}
    local function point(n, v)
      if done[n] then return end
      done[n] = true
      dots[#dots + 1] = ("\\dgPoint[text={$%s$}]{%s}{%s}"):format(O.nametex(n), n, at(O.floats(v or T.point(n))))
    end
    local col = own.color and own.color ~= true and own.color or nil
    for _, n in ipairs(list(C.clock(s))) do
      local g, pts = D.solids[n], T.group(n)
      if g then
        local V, F = {}, {}
        for i, v in ipairs(g.V) do V[i] = "(" .. at(g.round and v or O.floats(v)) .. ")" end
        for i, f in ipairs(g.F) do F[i] = "{" .. table.concat(f, ",") .. "}" end
        out[#out + 1] = ("\\dgSolid[vertices={%s},faces={%s}%s]{polyhedron}"):format(table.concat(V, " "), table.concat(F, ","), g.round and ",crease=30" or "")
        if bool(own.points, true) then for i in ipairs(g.V) do local w = g.names and g.names[i] if w then point(w, g.V[i]) end end end
      elseif T.polygons[n] then
        local V = {}
        for i, v in ipairs(T.polygons[n].V) do V[i] = "(" .. at(O.floats(v)) .. ")" end
        out[#out + 1] = ("\\dgPolygon[style={draw=%s},fill=%s!60,opacity=0.4]{%s}"):format(col or "cartresult", col or "cartresult", table.concat(V, ","))
        if bool(own.points, true) then for i, w in pairs(T.polygons[n].names or {}) do point(w, T.polygons[n].V[i]) end end
      elseif pts then
        local V = {}
        for i, w in ipairs(pts) do V[i] = "(" .. at(O.floats(T.point(w))) .. ")" end
        out[#out + 1] = ("\\dgLine[style={%s}%s]{%s}"):format(col or "cartresult", #pts > 2 and ",cycle" or "", table.concat(V, ","))
        if bool(own.points, true) then for _, w in ipairs(pts) do if O.kind(w) == "point" then point(w) end end end
      elseif T.ispoint(n) then point(n)
      else O.fail(n .. ": erwartet werden Punkte, Strecken (A,B), Vielecke oder Körper") end
    end
    local head = "projection=" .. (own.projection or "multiview")
    if not own.projection or own.projection == "multiview" then
      head = head .. ",views={" .. (own.views and own.views ~= true and own.views or "front,top,left") .. "}"
      if own.projectors and own.projectors ~= "false" then
        local p = own.projectors
        if p == true or p == "true" then
          local N = {}
          for n in pairs(done) do N[#N + 1] = n end
          table.sort(N)
          p = table.concat(N, ",")
        end
        head = head .. ",projectors={" .. p .. "}"
      end
    end
    return "\\begin{dgscene}[" .. head .. (#rest > 0 and "," .. table.concat(rest, ",") or "") .. "]" .. table.concat(out) .. table.concat(dots) .. "\\end{dgscene}"
  end)
  if not r then C.warn(err) return "\\textbf{??}" end
  return r
end
return M
