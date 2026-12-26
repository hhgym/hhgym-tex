-- hhgym-descriptive-cut.lua -- Bibliothek cut von hhgym-descriptive
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Durchdringungen und Bohrungen (hhgym-base-csg), ebene Schnitte mit Schraffur,
-- wahre Gestalt der Schnittflaeche, Abwicklung von Prisma, Pyramide,
-- Zylinder und Kegel (auch angeschnitten oder durchbohrt).
return function(DG)
local I = DG.internal
local CSG = require("hhgym-base-csg")
local Vec = require("hhgym-base-vec")
local num, bool, trim, fmt, warn = I.num, I.bool, I.trim, I.fmt, I.warn
local namelist, numlist, stripbraces, parsekeys = I.namelist, I.numlist, I.stripbraces, I.parsekeys
local vadd, vsub, vmul, vdot, vcross, vnorm, vunit, vlerp =
  Vec.add, Vec.sub, Vec.scale, Vec.dot, Vec.cross, Vec.norm, Vec.unit0, Vec.lerp
local sqrt, abs, floor, cos, sin, pi, min, max = math.sqrt, math.abs, math.floor, math.cos, math.sin, math.pi, math.min, math.max

----------------------------------------------------------------------------
-- Umrechnung Koerper <-> hhgym-base-csg
----------------------------------------------------------------------------
local function tocsg(S)
  local P = {vertices = {}, facets = S.F}
  for i, p in ipairs(S.V) do P.vertices[i] = CSG.point(p[1], p[2], p[3]) end
  return P
end
-- Merkmale einer Flaeche: Ausgangskoerper, -flaeche, glatte Gruppe, Farbe
local function attrof(S, f)
  if S.attr then return S.attr[f] end
  return {root = S, rf = f, tag = S.tag and S.tag[f], group = S.group[f] and (tostring(S):sub(8) .. ":" .. S.group[f]) or nil,
    fill = S.o and (S.o.fill or S.o.color)}
end
local function fromcsg(R, A, B, extra)
  local S = {V = {}, F = {}, group = {}, attr = {}, vnames = {}, closed = true, crease = max(A.crease or 2, B and B.crease or 0)}
  for i, v in ipairs(R.vertices) do S.V[i] = {v.x, v.y, v.z} end
  for i, f in ipairs(R.facets) do
    local g = {}
    for k, j in ipairs(f) do g[k] = j end
    S.F[i] = g
    local a = R.src[i] == 0 and extra or attrof(R.src[i] == 2 and B or A, R.face[i])
    S.attr[i] = a
    S.group[i] = a.group
  end
  -- Volumen
  local vol, ext = 0, {math.huge, -math.huge}
  for _, f in ipairs(S.F) do
    local a = S.V[f[1]]
    for k = 2, #f - 1 do vol = vol + vdot(a, vcross(S.V[f[k]], S.V[f[k + 1]])) end
  end
  for _, p in ipairs(S.V) do for k = 1, 3 do ext[1] = min(ext[1], p[k]); ext[2] = max(ext[2], p[k]) end end
  S.vol = vol / 6
  S.csg = max(ext[2] - ext[1], 1e-6)
  S.tf = A.tf
  S.skel, S.h0 = A.skel, A.h0
  -- Eckennamen der Ausgangskoerper behalten
  for _, Q in ipairs({A, B}) do
    for i, nm in pairs(Q.vnames or {}) do
      for j, p in ipairs(S.V) do
        if vnorm(vsub(p, Q.V[i])) < 1e-6 * S.csg then S.vnames[j] = nm; break end
      end
    end
  end
  return S
end
DG.csg_from, DG.csg_to = fromcsg, tocsg

local function finddsolid(sc, name)
  name = trim(name)
  local S = sc.solidname[name]
  if not S then warn("unknown solid '" .. name .. "'") end
  return S
end
DG.findsolid = finddsolid
local function remove(sc, S)
  for i, T in ipairs(sc.solids) do if T == S then table.remove(sc.solids, i); return end end
end
-- neuen Koerper in die Szene stellen; Optionen von base erben
local function insert(sc, S, base, oo, st)
  local o = {__order = {}}
  for k, v in pairs(base.o or {}) do if k ~= "solution" and k ~= "step" then o[k] = v end end
  for k, v in pairs(oo) do o[k] = v end
  S.o = o
  if oo.fill or oo.color then
    for i, a in ipairs(S.attr) do
      local c = {}
      for k, v in pairs(a) do c[k] = v end
      if not a.cap then c.fill = oo.fill or oo.color end
      S.attr[i] = c
    end
  end
  S.step = st
  S.show = sc.shown(oo, st)
  S.xs = sc.extrastyle(oo, st)
  S.closed = not base.open
  S.name = oo.name and trim(oo.name) or base.name
  sc.solids[#sc.solids + 1] = S
  if S.name then sc.solidname[S.name] = S end
  return S
end

local opnames = {union = "union", interpenetration = "union", join = "union",
  difference = "difference", subtract = "difference", drill = "difference",
  intersection = "intersection", common = "intersection"}
-- \dgBoolean[Optionen]{Art}{A,B,...}
function DG.boolean(sc, op, A, B)
  local ok, R = pcall(CSG.op, tocsg(A), tocsg(B), op)
  if not ok or not R or #R.facets == 0 then
    warn("boolean operation '" .. op .. "' failed or empty" .. (ok and "" or (": " .. tostring(R))))
    return nil
  end
  return fromcsg(R, A, B)
end
DG.kinds.boolean = function(sc, oo, a, st)
  local op = opnames[trim(a[1])]
  if not op then warn("unknown operation '" .. a[1] .. "'"); return end
  local L = {}
  for _, n in ipairs(namelist(a[2])) do local S = finddsolid(sc, n); if S then L[#L + 1] = S end end
  if #L < 2 then return end
  local S = L[1]
  for i = 2, #L do
    local T = DG.boolean(sc, op, S, L[i])
    if not T then return end
    S = T
  end
  if not bool(oo.keep, false) then for _, T in ipairs(L) do remove(sc, T) end end
  insert(sc, S, L[1], oo, st)
end
-- \dgDrill[r=, at=, axis=z|x|y|{a,b,c}, depth=, n=, name=]{Koerper}
DG.kinds.drill = function(sc, oo, a, st)
  local S = finddsolid(sc, a[1])
  if not S then return end
  local ax = trim(tostring(oo.axis or "z"))
  local d = vunit(({x = {1, 0, 0}, y = {0, 1, 0}, z = {0, 0, 1}})[ax] or sc:point(ax))
  local p = sc:point(oo.at or "0,0,0")
  local lo, hi = math.huge, -math.huge
  for _, q in ipairs(S.V) do local t = vdot(vsub(q, p), d); lo, hi = min(lo, t), max(hi, t) end
  local m = 0.05 * (hi - lo)
  local e0, e1 = lo - m, hi + m
  local D = oo.depth and num(oo.depth, nil)
  if D then
    -- Sackloch: von der Seite, auf der at liegt
    if abs(hi) <= abs(lo) then e0 = hi - D; e1 = hi + m else e1 = lo + D; e0 = lo - m end
  end
  local n = floor(num(oo.n, 48))
  local r = num(oo.r, 0.5)
  local u = Vec.perp(d)
  if abs(d[3]) < 0.999 then u = vunit(vcross({0, 0, 1}, d)) end
  local v = vcross(d, u)
  local T
  if oo.shape == "square" or oo.sides then
    local k = floor(num(oo.sides, 4))
    T = I.prism(I.regpoly(k, r, k == 4 and pi / 4 or pi / 2), e1 - e0)
  else T = I.prism(I.regpoly(n, r, 0), e1 - e0, {0, 0}, 1, true) end
  local function tf(q) return vadd(vadd(p, vmul(e0 + q[3], d)), vadd(vmul(q[1], u), vmul(q[2], v))) end
  for i, q in ipairs(T.V) do T.V[i] = tf(q) end
  T.tf, T.o, T.vnames, T.crease = tf, {fill = S.o.fill}, {}, 2
  if not (oo.shape == "square" or oo.sides) then
    T.round = {type = "cone", k = 1, pts = {tf({0, 0, 0}), tf({r, 0, 0}), tf({0, r, 0}), tf({0, 0, e1 - e0})}}
    T.axisends = {vadd(p, vmul(max(lo, e0), d)), vadd(p, vmul(min(hi, e1), d))}
  end
  local R = DG.boolean(sc, "difference", S, T)
  if not R then return end
  if oo.name then T.name = trim(oo.name); sc.solidname[T.name] = T end
  sc.drills = sc.drills or {}
  sc.drills[#sc.drills + 1] = T
  T.host = S.name
  remove(sc, S)
  local o2 = {}
  for k, v in pairs({solution = oo.solution, ["curve style"] = oo["curve style"]}) do o2[k] = v end
  R = insert(sc, R, S, o2, S.step or st)
  R.name = S.name
  R.drills = {T}
end

----------------------------------------------------------------------------
-- Ebene Schnitte
----------------------------------------------------------------------------
-- Ebene aus x=, y=, z=, through={A,B,C}, point= + normal=
local function planeof(sc, oo)
  for i, k in ipairs({"x", "y", "z"}) do
    if oo[k] then
      local n = {0, 0, 0}
      n[i] = 1
      return n, num(oo[k], 0)
    end
  end
  if oo.through then
    local P = {}
    for _, g in ipairs(namelist(oo.through)) do P[#P + 1] = sc:point(g) end
    if #P >= 3 then
      local n = vunit(vcross(vsub(P[2], P[1]), vsub(P[3], P[1])))
      if n[3] < -1e-9 or (abs(n[3]) <= 1e-9 and (n[2] < -1e-9 or (abs(n[2]) <= 1e-9 and n[1] < 0))) then n = vmul(-1, n) end
      return n, vdot(n, P[1])
    end
  end
  if oo.normal then
    local n = vunit(sc:point(oo.normal))
    return n, vdot(n, sc:point(oo.point or "0,0,0"))
  end
  warn("cut: no plane given (x=, y=, z=, through= or point= and normal=)")
  return nil
end
DG.planeof = planeof
-- Ebenenbasis: u waagrecht, v = n x u nach oben
local function planebasis(n)
  local u = vcross({0, 0, 1}, n)
  if vnorm(u) < 1e-9 then u = {1, 0, 0}; return u, {0, 1, 0} end
  u = vunit(u)
  local v = vunit(vcross(n, u))
  if v[3] < 0 then v = vmul(-1, v) end
  -- in Zeichenrichtung (Blick von vorn) x nach rechts
  if u[1] < -1e-9 or (abs(u[1]) <= 1e-9 and u[2] < 0) then u = vmul(-1, u) end
  return u, v
end
local function polyarea(P) return vnorm(Vec.newell(P)) / 2 end

-- Ecken einer Schnittkurve, an denen sie knickt
local function corners(L)
  local C = {}
  for i = 1, #L do
    local p, q, r = L[(i - 2) % #L + 1], L[i], L[i % #L + 1]
    local a, b = vunit(vsub(q, p)), vunit(vsub(r, q))
    if vdot(a, b) < cos(14 * pi / 180) then C[#C + 1] = i end
  end
  return C
end
local function dropcollinear(L)
  local Q = {}
  for i = 1, #L do
    local p, q, r = Q[#Q] or L[#L], L[i], L[i % #L + 1]
    if vnorm(vsub(p, q)) > 1e-9 and vdot(vunit(vsub(q, p)), vunit(vsub(r, q))) < 1 - 1e-10 then Q[#Q + 1] = q end
  end
  return #Q >= 3 and Q or L
end

-- \dgCut[Ebene, keep=-|+|both|Punkt, hatch, name=, names=, fill=, section fill=]{Koerper}
DG.kinds.cut = function(sc, oo, a, st)
  local n, c = planeof(sc, oo)
  if not n then return end
  for _, sname in ipairs(namelist(a[1])) do
    local S = finddsolid(sc, sname)
    if S then
      local keep = oo.keep and trim(tostring(oo.keep)) or "-"
      local s = 1
      if keep == "+" then s = -1
      elseif keep ~= "-" and keep ~= "both" then
        if vdot(n, sc:point(keep)) > c then s = -1 end
      end
      local nn = vmul(s, n)
      local ok, R = pcall(CSG.halfspace, tocsg(S), nn, s * c)
      if not ok or not R.section or #R.section == 0 then
        warn("plane does not cut '" .. sname .. "'" .. (ok and "" or (": " .. tostring(R))))
      else
        local spec = {root = {}, rf = 0, cap = true, fill = oo["section fill"] or (S.o and (S.o.fill or S.o.color)),
          hatch = bool(oo.hatch, true), N = nn, c = s * c,
          angle = num(oo["hatch angle"], sc.cutcount and sc.cutcount[sname] and -45 or 45),
          dist = num(oo["hatch distance"], 0.16), hstyle = oo["hatch style"]}
        local Sec = {N = n, c = c, loops = {}, area = 0, of = S, spec = spec, name = trim(oo.name or sname)}
        for _, reg in ipairs(R.section) do
          Sec.area = Sec.area + abs(reg.area or 0)
          for _, lp in ipairs(reg.loops) do
            local L = {}
            for i, vi in ipairs(lp) do local v = R.vertices[vi]; L[i] = {v.x, v.y, v.z} end
            Sec.loops[#Sec.loops + 1] = dropcollinear(L)
          end
        end
        Sec.u, Sec.v = planebasis(n)
        sc.sections[Sec.name] = Sec
        if oo.names then
          -- Ecken der Schnittfigur benennen (Umlauf der ersten Randlinie)
          local L = Sec.loops[1]
          for _, M in ipairs(Sec.loops) do if polyarea(M) > polyarea(L) then L = M end end
          local C = corners(L)
          if #C == 0 then for k = 0, 3 do C[#C + 1] = floor(#L * k / 4) + 1 end end
          for i, nm in ipairs(namelist(oo.names)) do
            if C[i] and nm ~= "-" then sc:adddot(nm, L[C[i]], I.part(oo), st) end
          end
        end
        if keep == "both" then
          for _, L in ipairs(Sec.loops) do
            sc:addpath(L, {solution = oo.solution, style = oo.style}, st, "dg cut line", true)
          end
          if bool(oo.hatch, false) or oo["section fill"] then
            -- Schnittflaeche im Koerper, nur Schraffur
            sc.innercaps = sc.innercaps or {}
            local P = {}
            for i, f in ipairs(R.facets) do
              if R.src[i] == 0 then
                local Q = {}
                for k, vi in ipairs(f) do local v = R.vertices[vi]; Q[k] = {v.x, v.y, v.z} end
                P[#P + 1] = Q
              end
            end
            spec.inner = true
            sc.innercaps[#sc.innercaps + 1] = {spec = spec, faces = P, show = sc.shown(oo, st), xs = sc.extrastyle(oo, st)}
          end
        else
          local T = fromcsg(R, S, nil, spec)
          -- only=front: Schnitt nur in diesem Riss, die anderen zeigen das Teil ganz
          if oo.only then S.notin = oo.only else remove(sc, S) end
          local o2 = {views = oo.only}
          for _, k in ipairs({"solution", "curve style"}) do o2[k] = oo[k] end
          T = insert(sc, T, S, o2, S.step or st)
          T.name = S.name
          T.drills = S.drills
        end
      end
    end
  end
end

----------------------------------------------------------------------------
-- Schraffur in den Ansichten
----------------------------------------------------------------------------
-- Schraffurlinien eines ebenen Gebiets (konvexe 3D-Stuecke) in der Ansicht:
-- im Bild unter dem Winkel angle, Abstand dist (cm auf dem Papier)
local function hatchlines(sc, view, spec, pieces, skip, xs)
  local proj = view.proj
  local rows = {}
  local ang = spec.angle * pi / 180
  local tx, ty = cos(ang), sin(ang)
  local dist = spec.dist / num(sc.o.scale, 1)
  local u, v = planebasis(spec.N)
  for _, P in ipairs(pieces) do
    local q = {}
    for k, p in ipairs(P) do
      local x, y
      if proj.kind == "central" then x, y = vdot(p, u), vdot(p, v) else x, y = proj.map(p) end
      q[k] = {x * tx + y * ty, -x * ty + y * tx, p}
    end
    local lo, hi = math.huge, -math.huge
    for _, e in ipairs(q) do lo, hi = min(lo, e[2]), max(hi, e[2]) end
    for i = math.ceil(lo / dist - 0.5), floor(hi / dist - 0.5) do
      local h = (i + 0.5) * dist
      local X = {}
      for k = 1, #q do
        local a, b = q[k], q[k % #q + 1]
        if (a[2] - h) * (b[2] - h) < 0 then
          local t = (h - a[2]) / (b[2] - a[2])
          X[#X + 1] = {a[1] + t * (b[1] - a[1]), vlerp(a[3], b[3], t)}
        end
      end
      table.sort(X, function(a, b) return a[1] < b[1] end)
      rows[i] = rows[i] or {}
      for k = 1, #X - 1, 2 do table.insert(rows[i], {X[k][1], X[k + 1][1], X[k][2], X[k + 1][2]}) end
    end
  end
  local L = {}
  for _, R in pairs(rows) do
    table.sort(R, function(a, b) return a[1] < b[1] end)
    local cur
    for _, r in ipairs(R) do
      if cur and r[1] < cur[2] + 1e-6 then
        if r[2] > cur[2] then cur[2], cur[4] = r[2], r[4] end
      else
        cur = r
        L[#L + 1] = {cur = cur}
      end
    end
  end
  for i, l in ipairs(L) do
    L[i] = {a = l.cur[3], b = l.cur[4], style = "dg hatch" .. (spec.hstyle and (", " .. stripbraces(spec.hstyle)) or ""),
      xs = xs or "", hidden = "none", occlude = not spec.inner, skip = skip}
  end
  return L
end
table.insert(DG.segmenthooks, function(sc, view, VF)
  local L = {}
  for _, S in ipairs(sc.solids) do
    if S.show and S.attr and DG.inview(S.o, view) then
      local by = {}
      for fi, a in ipairs(S.attr) do
        local gf = S.fidx[fi]
        if a.hatch and gf and VF[gf].front then
          local e = by[a]
          if not e then e = {pieces = {}, skip = {}}; by[a] = e end
          for _, P in ipairs(sc.faces[gf].pieces) do e.pieces[#e.pieces + 1] = P end
          e.skip[gf] = true
        end
      end
      for a, e in pairs(by) do
        for _, l in ipairs(hatchlines(sc, view, a, e.pieces, e.skip, S.xs)) do L[#L + 1] = l end
      end
    end
  end
  for _, C in ipairs(sc.innercaps or {}) do
    if C.show then for _, l in ipairs(hatchlines(sc, view, C.spec, C.faces, {}, C.xs)) do L[#L + 1] = l end end
  end
  return L
end)

----------------------------------------------------------------------------
-- Figuren neben den Rissen: wahre Gestalt, Abwicklung
----------------------------------------------------------------------------
-- Lage: at=(x,y) = linke untere Ecke, sonst rechts neben dem Bisherigen
local function place(sc, out, oo, bb)
  local x, y
  if oo.at then local p = sc:point(oo.at); x, y = p[1], p[2]
  elseif out.bb[1] >= out.bb[3] then x, y = 0, 0
  elseif oo.below then x, y = out.bb[1], out.bb[2] - num(oo.gap, 1) - (bb[4] - bb[2])
  else x, y = out.bb[3] + num(oo.gap, 1), out.bb[2] end
  return x - bb[1], y - bb[2]
end
local function boxof(L)
  local b = {math.huge, math.huge, -math.huge, -math.huge}
  for _, P in ipairs(L) do
    for _, p in ipairs(P) do b[1], b[2], b[3], b[4] = min(b[1], p[1]), min(b[2], p[2]), max(b[3], p[1]), max(b[4], p[2]) end
  end
  return b
end
local function addpost(sc, f)
  sc.post = sc.post or {}
  sc.post[#sc.post + 1] = f
end
table.insert(DG.posthooks, function(sc, out, pre)
  for _, f in ipairs(sc.post or {}) do f(out, pre) end
end)
DG.addpost, DG.placefigure, DG.boxof = addpost, place, boxof

-- \dgTrueShape[at=, rotate=, hatch, points={..}, label=, solution]{Schnitt oder Punkte}
DG.kinds.trueshape = function(sc, oo, a, st)
  local nm = trim(a[1])
  local Sec = sc.sections[nm]
  local plist = oo.points and namelist(oo.points) or {}
  if not Sec then
    local L = namelist(nm)
    if #L < 3 then warn("unknown section '" .. nm .. "'"); return end
    local P = {}
    for i, q in ipairs(L) do P[i] = sc:point(q) end
    local n = vunit(Vec.newell(P))
    if n[3] < 0 then n = vmul(-1, n) end
    Sec = {N = n, c = vdot(n, P[1]), loops = {P}}
    Sec.u, Sec.v = planebasis(n)
    if not oo.points then plist = L end
  end
  if not sc.shown(oo, st) then return end
  local xs = sc.extrastyle(oo, st)
  addpost(sc, function(out)
    local r = num(oo.rotate, 0) * pi / 180
    local function T0(p)
      local x, y = vdot(p, Sec.u), vdot(p, Sec.v)
      return {x * cos(r) - y * sin(r), x * sin(r) + y * cos(r)}
    end
    local L = {}
    for i, P in ipairs(Sec.loops) do L[i] = {}; for k, p in ipairs(P) do L[i][k] = T0(p) end end
    local dx, dy = place(sc, out, oo, boxof(L))
    local paths, cx, cy, m = {}, 0, 0, 0
    for i, P in ipairs(L) do
      for _, p in ipairs(P) do p[1], p[2] = p[1] + dx, p[2] + dy; cx, cy, m = cx + p[1], cy + p[2], m + 1 end
      paths[i] = out:path(P) .. "--cycle"
    end
    cx, cy = cx / m, cy / m
    out:add("\\path[dg true shape, even odd rule" .. xs .. (oo.style and (", " .. stripbraces(oo.style)) or "") .. "] " .. table.concat(paths, " ") .. ";")
    if bool(oo.hatch, true) then
      local h = num(oo["hatch distance"], 0.16) / num(sc.o.scale, 1)
      local hx = {}
      -- Schraffur unter 45 Grad ueber alle Randlinien (gerade/ungerade)
      local ang = num(oo["hatch angle"], 45) * pi / 180
      local tx, ty = cos(ang), sin(ang)
      local rows = {}
      for _, P in ipairs(L) do
        for k = 1, #P do
          local p, q = P[k], P[k % #P + 1]
          local a1, b1 = p[1] * tx + p[2] * ty, -p[1] * ty + p[2] * tx
          local a2, b2 = q[1] * tx + q[2] * ty, -q[1] * ty + q[2] * tx
          for i = math.ceil(min(b1, b2) / h), floor(max(b1, b2) / h) do
            local y = i * h
            if (b1 > y) ~= (b2 > y) then
              rows[i] = rows[i] or {}
              table.insert(rows[i], a1 + (y - b1) / (b2 - b1) * (a2 - a1))
            end
          end
        end
      end
      for i, R in pairs(rows) do
        table.sort(R)
        for k = 1, #R - 1, 2 do
          hx[#hx + 1] = "(" .. fmt(R[k] * tx - i * h * ty) .. "," .. fmt(R[k] * ty + i * h * tx) .. ")--(" .. fmt(R[k + 1] * tx - i * h * ty) .. "," .. fmt(R[k + 1] * ty + i * h * tx) .. ")"
        end
      end
      table.sort(hx)
      if #hx > 0 then out:add("\\draw[dg hatch" .. xs .. "] " .. table.concat(hx, " ") .. ";") end
    end
    for _, q in ipairs(plist) do
      local p = T0(sc:point(q))
      local x, y = p[1] + dx, p[2] + dy
      out:add("\\fill[dg point" .. xs .. "] " .. out:pt(x, y) .. " circle[radius=\\dgPointRadius];")
      local tx = I.viewlabel(q, nil):gsub("%$$", function() return "^{0}$" end)
      if tx:find("_{") then tx = I.viewlabel(q, nil) end
      out:add("\\node[dg label, " .. I.labelopt(oo, I.anchor_for(x - cx, y - cy), q) .. xs .. "] (" .. q .. "-0) at (" .. fmt(x) .. "," .. fmt(y) .. ") {" .. tx .. "};")
    end
    local b = boxof(L)
    if oo.label ~= "false" and oo.label ~= "none" then
      local t = (oo.label and oo.label ~= true) and stripbraces(oo.label) or (DG.lang == "en" and "true shape" or "wahre Gestalt")
      out:add("\\node[dg view name, anchor=north" .. xs .. "] at " .. out:pt((b[1] + b[3]) / 2, b[2] - 0.35) .. " {" .. t .. "};")
    end
  end)
end

-- Abwicklung ---------------------------------------------------------------
-- \dgDevelopment[of=Ausgangskoerper, at=, start=, generators=12, numbers,
--   caps, points={..}, tabs, label=]{Koerper}
local function weld2(P, tol)
  -- Punkte (2D) zusammenfassen: Rasterzellen mit Nachbarn
  local cells, pts = {}, {}
  return function(p)
    local i, j = floor(p[1] / tol), floor(p[2] / tol)
    for a = i - 1, i + 1 do
      for b = j - 1, j + 1 do
        for _, k in ipairs(cells[a .. ":" .. b] or {}) do
          if abs(pts[k][1] - p[1]) < tol and abs(pts[k][2] - p[2]) < tol then return k end
        end
      end
    end
    pts[#pts + 1] = p
    local key = i .. ":" .. j
    cells[key] = cells[key] or {}
    table.insert(cells[key], #pts)
    return #pts
  end, pts
end
function DG.development(S, root, start)
  -- Bild jeder Mantelflaeche: Abbildung 3D -> Ebene
  local F, V = root.F, root.V
  local lat = root.lateral
  local n = #lat
  local maps = {}
  -- Startkante: letzte Kante der Flaeche davor; Umlauf wie die Grundkante
  local function frame(a3, b3, a2, b2, inside3, side)
    local e1 = vunit(vsub(b3, a3))
    local w = vsub(inside3, a3)
    local e2 = vunit(vsub(w, vmul(vdot(w, e1), e1)))
    local dx, dy = b2[1] - a2[1], b2[2] - a2[2]
    local l = sqrt(dx * dx + dy * dy)
    local f1 = {dx / l, dy / l}
    local f2 = side > 0 and {f1[2], -f1[1]} or {-f1[2], f1[1]}
    return function(p)
      local q = vsub(p, a3)
      local s, t = vdot(q, e1), vdot(q, e2)
      return {a2[1] + s * f1[1] + t * f2[1], a2[2] + s * f1[2] + t * f2[2]}
    end
  end
  start = ((start or 1) - 1) % n
  local a2, b2 = {0, 0}, nil
  local first
  for k = 0, n - 1 do
    local f = F[lat[(start + k) % n + 1]]
    -- f = {i, j, oben j, oben i} oder {i, j, Spitze}; orientierte Flaechen
    -- koennen umgelaufen sein: Grundkante suchen (Ecken 1..n)
    local i, j, ti, tj
    local base = {}
    for q = 1, #f do if f[q] <= n then base[#base + 1] = q end end
    local q1 = base[1]
    if #base == 2 and base[2] ~= base[1] + 1 then q1 = base[2] end
    i, j = f[q1], f[q1 % #f + 1]
    if #f == 4 then tj, ti = f[(q1 + 1) % 4 + 1], f[(q1 + 2) % 4 + 1] else ti = f[(q1 + 1) % 3 + 1]; tj = ti end
    if k == 0 then
      b2 = {0, vnorm(vsub(V[ti], V[i]))}
      first = {i, ti}
    end
    local m = frame(V[i], V[ti], a2, b2, V[j], 1)
    maps[lat[(start + k) % n + 1]] = {map = m, i = i, j = j, ti = ti, tj = tj, k = k}
    a2, b2 = m(V[j]), m(V[tj])
  end
  return maps, frame
end
DG.kinds.development = function(sc, oo, a, st)
  local S = finddsolid(sc, a[1])
  if not S then return end
  -- Ausgangskoerper mit Mantelflaeche
  local root
  if oo.of then
    root = finddsolid(sc, oo.of)
    while root and root.attr and not root.lateral do root = root.attr[1].root end
  elseif S.lateral then root = S
  elseif S.attr then
    for _, at in ipairs(S.attr) do if at.root.lateral then root = at.root; break end end
  end
  if not root or not root.lateral then warn("development: '" .. a[1] .. "' has no lateral surface"); return end
  if not sc.shown(oo, st) then return end
  local xs = sc.extrastyle(oo, st)
  local maps, frame = DG.development(S, root, num(oo.start, 1))
  local n = #root.lateral
  -- Stuecke der Flaechen
  local pieces = {}
  local size = 0
  local function face3(f) local P = {}; for k, vi in ipairs(f) do P[k] = S.V[vi] end; return P end
  local caps = {}
  local capson = bool(oo.caps, false)
  for fi, f in ipairs(S.F) do
    local at = S.attr and S.attr[fi] or {root = S, rf = fi}
    local m = (at.root == root) and maps[at.rf] or nil
    if m then
      local Q, P = {}, face3(f)
      for k, p in ipairs(P) do Q[k] = m.map(p); size = max(size, abs(Q[k][1]), abs(Q[k][2])) end
      pieces[#pieces + 1] = {Q = Q, k = m.k, P = P, m = m}
    elseif capson and (at.root == root or at.cap) then
      local key = at.cap and at or at.rf
      caps[key] = caps[key] or {}
      table.insert(caps[key], face3(f))
    end
  end
  -- Deckflaechen an einer Kante anhaengen: moeglichst mittlere Mantelflaeche
  local capouts = {}
  local tol3 = 1e-6 * max(size, 1)
  for key, list in pairs(caps) do
    local best, bd
    for _, P in ipairs(list) do
      for k = 1, #P do
        local p, q = P[k], P[k % #P + 1]
        for _, pc in ipairs(pieces) do
          local c = abs(pc.k - (n - 1) / 2) - 0.01 * vnorm(vsub(p, q))
          if not bd or c < bd then
            for h = 1, #pc.P do
              local r, s = pc.P[h], pc.P[h % #pc.P + 1]
              if vnorm(vsub(p, s)) < tol3 and vnorm(vsub(q, r)) < tol3 then
                best, bd = {p = p, q = q, m = pc.m, P = P, k = k, pc = pc}, c
              end
            end
          end
        end
      end
    end
    if best then
      local N = vunit(Vec.newell(best.P))
      local inn = vadd(best.p, vcross(N, vsub(best.q, best.p)))
      local a2, b2 = best.m.map(best.p), best.m.map(best.q)
      -- Seite: gegenueber dem Mantelstueck
      local cx, cy = 0, 0
      for _, p in ipairs(best.pc.Q) do cx, cy = cx + p[1] / #best.pc.Q, cy + p[2] / #best.pc.Q end
      local side = I.cross2(b2[1] - a2[1], b2[2] - a2[2], cx - a2[1], cy - a2[2]) > 0 and 1 or -1
      local mp = frame(best.p, best.q, a2, b2, inn, side)
      for _, P in ipairs(list) do
        local Q = {}
        for k, p in ipairs(P) do Q[k] = mp(p); size = max(size, abs(Q[k][1]), abs(Q[k][2])) end
        pieces[#pieces + 1] = {Q = Q, k = -10 - #capouts, cap = true}
      end
      capouts[#capouts + 1] = key
    end
  end
  if #pieces == 0 then warn("development: nothing left of the lateral surface"); return end
  -- Kanten: Rand (einmal), Mantellinien und Falze (zweimal)
  local idx, pts = weld2(nil, 1e-6 * max(size, 1))
  local E, order = {}, {}
  for _, pc in ipairs(pieces) do
    pc.id = {}
    for k, q in ipairs(pc.Q) do pc.id[k] = idx(q) end
    for k = 1, #pc.id do
      local i, j = pc.id[k], pc.id[k % #pc.id + 1]
      if i ~= j then
        local key = min(i, j) .. ":" .. max(i, j)
        if not E[key] then E[key] = {i = i, j = j, pcs = {}}; order[#order + 1] = key end
        table.insert(E[key].pcs, pc)
      end
    end
  end
  local smooth = root.group[root.lateral[1]] ~= nil
  local gen = floor(num(oo.generators, smooth and 12 or 0))
  local edges, folds, gens = {}, {}, {}
  for _, key in ipairs(order) do
    local e = E[key]
    if #e.pcs == 1 then edges[#edges + 1] = {e.i, e.j}
    else
      local p, q = e.pcs[1], e.pcs[2]
      if p.cap ~= q.cap then folds[#folds + 1] = {e.i, e.j}
      elseif p.k ~= q.k and not p.cap then
        local k = max(p.k, q.k)
        if not smooth then folds[#folds + 1] = {e.i, e.j}
        elseif gen > 0 and abs(k * gen / n - floor(k * gen / n + 0.5)) < 1e-9 then gens[#gens + 1] = {e.i, e.j} end
      end
    end
  end
  -- Randstrecken zu Linienzuegen
  local function chains(L)
    local adj = {}
    for t, e in ipairs(L) do for _, i in ipairs(e) do adj[i] = adj[i] or {}; table.insert(adj[i], t) end end
    local used, C = {}, {}
    for t, e in ipairs(L) do
      if not used[t] then
        used[t] = true
        local P = {e[1], e[2]}
        local grown = true
        while grown do
          grown = false
          local l = P[#P]
          for _, s in ipairs(adj[l]) do
            if not used[s] then
              used[s] = true
              P[#P + 1] = L[s][1] == l and L[s][2] or L[s][1]
              grown = true
              break
            end
          end
          if not grown and P[1] ~= P[#P] then
            for _, s in ipairs(adj[P[1]]) do
              if not used[s] then
                used[s] = true
                table.insert(P, 1, L[s][1] == P[1] and L[s][2] or L[s][1])
                grown = true
                break
              end
            end
          end
        end
        C[#C + 1] = P
      end
    end
    return C
  end
  local outline = chains(edges)
  if not smooth then folds = folds end
  local area = 0
  for _, pc in ipairs(pieces) do if not pc.cap then area = area + abs(I.area2(pc.Q)) end end
  sc.devarea = sc.devarea or {}
  sc.devarea[trim(a[1])] = area
  addpost(sc, function(out)
    -- im Bild aufrecht: r = Drehung
    local r = num(oo.rotate, 0) * pi / 180
    if oo.rotate == nil and root.round and abs(root.round.k - 1) > 1e-9 then
      -- Kegel: Symmetrieachse des Sektors senkrecht, Spitze oben
      local m1, m2
      for _, m in pairs(maps) do
        if m.k == 0 then m1 = m.map(root.V[m.i]) end
        if m.k == n - 1 then m2 = m.map(root.V[m.j]) end
      end
      r = -math.atan(m2[2] - m1[2], m2[1] - m1[1])
    end
    local function T0(p) return {p[1] * cos(r) - p[2] * sin(r), p[1] * sin(r) + p[2] * cos(r)} end
    local Q = {}
    for i, p in ipairs(pts) do Q[i] = T0(p) end
    local dx, dy = place(sc, out, oo, boxof({Q}))
    for _, p in ipairs(Q) do p[1], p[2] = p[1] + dx, p[2] + dy end
    local function path(C)
      local L = {}
      for i, k in ipairs(C) do L[i] = Q[k] end
      if C[1] == C[#C] then L[#L] = nil; return out:path(L) .. "--cycle" end
      return out:path(L)
    end
    if bool(oo.tabs, false) then
      -- Klebelaschen an der Naht und an Randkanten von Prisma/Pyramide
      local w = num(oo["tab width"], 0.35)
      for _, m in pairs(maps) do
        if m.k == 0 then
          local p, q = T0(m.map(root.V[m.i])), T0(m.map(root.V[m.ti]))
          p, q = {p[1] + dx, p[2] + dy}, {q[1] + dx, q[2] + dy}
          local ex, ey = q[1] - p[1], q[2] - p[2]
          local l = sqrt(ex * ex + ey * ey)
          ex, ey = ex / l, ey / l
          out:add("\\draw[dg tab" .. xs .. "] " .. out:path({p, {p[1] + 0.25 * w * ex - w * ey, p[2] + 0.25 * w * ey + w * ex},
            {q[1] - 0.25 * w * ex - w * ey, q[2] - 0.25 * w * ey + w * ex}, q}) .. ";")
        end
      end
    end
    local ps = {}
    for i, C in ipairs(outline) do ps[i] = path(C) end
    out:add("\\path[dg development, even odd rule" .. xs .. (oo.style and (", " .. stripbraces(oo.style)) or "") .. "] " .. table.concat(ps, " ") .. ";")
    for _, e in ipairs(chains(gens)) do out:add("\\draw[dg generator" .. xs .. "] " .. path(e) .. ";") end
    for _, e in ipairs(chains(folds)) do out:add("\\draw[dg fold edge" .. xs .. "] " .. path(e) .. ";") end
    local low = math.huge
    if bool(oo.numbers, false) and gen > 0 then
      for _, m in pairs(maps) do
        local function lab(p, pt, t)
          local x = T0(m.map(p))
          local y = T0(m.map(pt))
          local ex, ey = x[1] - y[1], x[2] - y[2]
          local l = sqrt(ex * ex + ey * ey)
          low = min(low, x[2] + dy + 0.22 * ey / l)
          out:add("\\node[dg label" .. xs .. "] at " .. out:pt(x[1] + dx + 0.22 * ex / l, x[2] + dy + 0.22 * ey / l) .. " {$" .. t .. "$};")
        end
        local t = m.k * gen / n
        if abs(t - floor(t + 0.5)) < 1e-9 then lab(root.V[m.i], root.V[m.ti], fmt(t)) end
        if m.k == n - 1 then lab(root.V[m.j], root.V[m.tj], "0") end
      end
    end
    for _, q in ipairs(oo.points and namelist(oo.points) or {}) do
      local p = sc:point(q)
      -- Mantelflaeche, auf der der Punkt liegt
      for _, pc in ipairs(pieces) do
        if pc.P and abs(vdot(vunit(Vec.newell(pc.P)), vsub(p, pc.P[1]))) < 1e-5 * max(size, 1) then
          local x = pc.m.map(p)
          if I.inpoly(x[1], x[2], pc.Q) or (function()
            for k = 1, #pc.P do
              local u1, u2 = pc.P[k], pc.P[k % #pc.P + 1]
              if abs(vnorm(vsub(p, u1)) + vnorm(vsub(p, u2)) - vnorm(vsub(u1, u2))) < 1e-6 then return true end
            end end)() then
            local y = T0(x)
            out:add("\\fill[dg point" .. xs .. "] " .. out:pt(y[1] + dx, y[2] + dy) .. " circle[radius=\\dgPointRadius] node[dg label, " .. I.labelopt(oo, "south west", q) .. "] {" .. I.viewlabel(q, nil) .. "};")
            break
          end
        end
      end
    end
    local b = boxof({Q})
    if oo.label ~= "false" and oo.label ~= "none" then
      local t = (oo.label and oo.label ~= true) and stripbraces(oo.label) or (DG.lang == "en" and "development" or "Abwicklung")
      out:add("\\node[dg view name, anchor=north" .. xs .. "] at " .. out:pt((b[1] + b[3]) / 2, min(b[2] - 0.35, low - 0.3)) .. " {" .. t .. "};")
    end
  end)
end

-- Rohr ---------------------------------------------------------------------
DG.solidkinds.pipe = function(sc, o)
  local r, h = num(o.r, 1), num(o.h, 2)
  local ri = num(o.ri or o["inner radius"], 0.7 * r)
  local n = floor(num(o.n, 48))
  local S = {V = {}, F = {}, group = {}}
  local O, J = I.regpoly(n, r, 0), I.regpoly(n, ri, 0)
  for i = 1, n do
    S.V[i], S.V[n + i] = {O[i][1], O[i][2], 0}, {O[i][1], O[i][2], h}
    S.V[2 * n + i], S.V[3 * n + i] = {J[i][1], J[i][2], 0}, {J[i][1], J[i][2], h}
  end
  S.lateral = {}
  for i = 1, n do
    local j = i % n + 1
    S.F[#S.F + 1] = {i, j, n + j, n + i}
    S.group[#S.F] = 1
    S.lateral[i] = #S.F
  end
  for i = 1, n do
    local j = i % n + 1
    S.F[#S.F + 1] = {2 * n + j, 2 * n + i, 3 * n + i, 3 * n + j}
    S.group[#S.F] = 2
  end
  for i = 1, n do
    local j = i % n + 1
    S.F[#S.F + 1] = {n + i, n + j, 3 * n + j, 3 * n + i}
    S.F[#S.F + 1] = {j, i, 2 * n + i, 2 * n + j}
  end
  S.axispts = {{0, 0, 0}, {0, 0, h}, {r, 0, 0}}
  return S
end

DG.valuehooks["section area"] = function(sc, args) return sc.sections[args] and sc.sections[args].area or 0 end
DG.valuehooks["development area"] = function(sc, args) return sc.devarea and sc.devarea[args] or 0 end
end
