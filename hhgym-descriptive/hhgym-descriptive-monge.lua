-- hhgym-descriptive-monge.lua -- Bibliothek monge von hhgym-descriptive
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Konstruktionen im Mehrtafelbild: Spurpunkte und Spurgeraden,
-- Deckgeradenverfahren, Drehung, Umklappung, Schatten von Punkten und
-- Strecken mit Konstruktion in den Rissen.
return function(DG)
local I = DG.internal
local Vec = require("hhgym-base-vec")
local num, bool, trim, fmt, warn, namelist, numlist, stripbraces =
  I.num, I.bool, I.trim, I.fmt, I.warn, I.namelist, I.numlist, I.stripbraces
local vadd, vsub, vmul, vdot, vcross, vnorm, vunit, vlerp =
  Vec.add, Vec.sub, Vec.scale, Vec.dot, Vec.cross, Vec.norm, Vec.unit0, Vec.lerp
local sqrt, abs, floor, pi, min, max = math.sqrt, math.abs, math.floor, math.pi, math.min, math.max

local function sub(oo, t)
  local r = {solution = oo.solution, step = nil}
  for k, v in pairs(t or {}) do r[k] = v end
  return r
end
-- Zeichenbereich der Szene
local function extent(sc, m)
  local e = {math.huge, math.huge, math.huge, -math.huge, -math.huge, -math.huge}
  for _, p in ipairs(sc:allpoints()) do
    for k = 1, 3 do e[k] = min(e[k], p[k]); e[k + 3] = max(e[k + 3], p[k]) end
  end
  for _, p in pairs(sc.pts) do
    for k = 1, 3 do e[k] = min(e[k], p[k]); e[k + 3] = max(e[k + 3], p[k]) end
  end
  for k = 1, 3 do e[k] = e[k] - m; e[k + 3] = e[k + 3] + m end
  return e
end
-- Gerade p + t d auf einen Quader beschneiden
local function clipline(p, d, e)
  local t0, t1 = -math.huge, math.huge
  for k = 1, 3 do
    if abs(d[k]) > 1e-12 then
      local a, b = (e[k] - p[k]) / d[k], (e[k + 3] - p[k]) / d[k]
      if a > b then a, b = b, a end
      t0, t1 = max(t0, a), min(t1, b)
    end
  end
  if t0 >= t1 or t1 == math.huge then return nil end
  return vadd(p, vmul(t0, d)), vadd(p, vmul(t1, d))
end

----------------------------------------------------------------------------
-- Spurpunkte einer Geraden: \dgTracePoints[names={H,V}, extend]{A,B}
----------------------------------------------------------------------------
DG.kinds.tracepoints = function(sc, oo, a, st)
  local L = namelist(a[1])
  local A, B = sc:point(L[1]), sc:point(L[2])
  local z1, y2 = sc:planes()
  local nm = oo.names and namelist(oo.names) or {"H", "V"}
  local d = vsub(B, A)
  local T = {0, 1}
  local function hit(k, c, name)
    if abs(d[k]) < 1e-9 then return end
    local t = (c - A[k]) / d[k]
    T[#T + 1] = t
    if name and name ~= "-" then sc:adddot(name, vlerp(A, B, t), sub(oo, {["label pos"] = oo["label pos"], style = "dg trace point"}), st) end
  end
  hit(3, z1, nm[1])
  hit(2, y2, nm[2])
  if bool(oo.extend, true) then
    table.sort(T)
    if T[1] < -1e-9 then sc:addline(vlerp(A, B, T[1]), A, sub(oo), st, "dg extension") end
    if T[#T] > 1 + 1e-9 then sc:addline(B, vlerp(A, B, T[#T]), sub(oo), st, "dg extension") end
  end
end

----------------------------------------------------------------------------
-- Spurgeraden einer Ebene: \dgTraceLines[names={e_1,e_2}, margin=]{A,B,C}
----------------------------------------------------------------------------
DG.kinds.tracelines = function(sc, oo, a, st)
  local L = namelist(a[1])
  local P, Q, R = sc:point(L[1]), sc:point(L[2]), sc:point(L[3])
  local N = vunit(vcross(vsub(Q, P), vsub(R, P)))
  local c = vdot(N, P)
  local z1, y2 = sc:planes()
  local e = extent(sc, num(oo.margin, 0.5))
  e[3], e[5] = min(e[3], z1), max(e[5], y2)
  e[5] = y2; e[3] = z1
  local nm = oo.names and namelist(oo.names) or {"e_1", "e_2"}
  -- Knoten auf der Rissachse
  local X
  if abs(N[1]) > 1e-9 then X = {(c - N[2] * y2 - N[3] * z1) / N[1], y2, z1} end
  if X then
    local reach = num(oo.reach, 3) * max(e[4] - e[1], 1)
    if X[1] > e[1] - reach and X[1] < e[4] + reach then
      e[1], e[4] = min(e[1], X[1]), max(e[4], X[1])
    end
  end
  local function trace(k, val, dir, name, views)
    if vnorm(dir) < 1e-9 then return end
    dir = vunit(dir)
    -- Punkt der Geraden: loest N.p = c, p[k] = val
    local m = {N[1], N[2], N[3]}
    m[k] = 0
    local q = {0, 0, 0}
    q[k] = val
    local l2 = vdot(m, m)
    q = vadd(q, vmul((c - N[k] * val) / l2, m))
    local box = {e[1], e[2], e[3], e[4], e[5], e[6]}
    box[k], box[k + 3] = val, val
    local U, W = clipline(q, dir, box)
    if U then
      sc:addline(U, W, sub(oo, {views = views, label = name, ["label at"] = oo["label at"] or "0.15", style = oo.style}), st, "dg trace")
    end
  end
  trace(3, z1, vcross(N, {0, 0, 1}), nm[1], "top")
  trace(2, y2, vcross(N, {0, 1, 0}), nm[2], "front")
  if nm[3] and X then sc:adddot(nm[3], X, sub(oo, {views = "front", style = "dg trace point"}), st) end
end

----------------------------------------------------------------------------
-- Deckgerade: \dgCoverLine[view=front, names={1,2,S}, label=s]{P,Q}{A,B,C,..}
----------------------------------------------------------------------------
-- Schritte: k Deckpunkte, k+1 Deckgerade im anderen Riss, k+2 Schnittpunkt
DG.kinds.coverline = function(sc, oo, a, st)
  local L, E = namelist(a[1]), namelist(a[2])
  local P, Q = sc:point(L[1]), sc:point(L[2])
  local V = {}
  for i, n in ipairs(E) do V[i] = sc:point(n) end
  local view = trim(oo.view or "front")
  -- Blickrichtung des Risses
  local d = view == "top" and {0, 0, 1} or (view == "left" or view == "right" or view == "3") and {1, 0, 0} or {0, 1, 0}
  local N = vcross(vsub(V[2], V[1]), vsub(V[3], V[1]))
  local M = vcross(vsub(Q, P), d)      -- Normale der projizierenden Ebene durch g
  local X = {}
  for i = 1, #V do
    local s1, s2 = vdot(M, vsub(V[i], P)), vdot(M, vsub(V[i % #V + 1], P))
    if (s1 > 0) ~= (s2 > 0) then X[#X + 1] = vlerp(V[i], V[i % #V + 1], s1 / (s1 - s2)) end
  end
  if #X < 2 then warn("cover line: the line does not cross the figure in this view"); return end
  local nm = oo.names and namelist(oo.names) or {"1", "2", "S"}
  local stepping = sc.o.step or sc.o.steps
  sc:adddot(nm[1], X[1], sub(oo, {style = "dg cover point"}), st)
  sc:adddot(nm[2], X[2], sub(oo, {style = "dg cover point"}), st)
  local s1 = st > 0 and st + 1 or 0
  local s2 = st > 0 and st + 2 or 0
  sc.maxstep = max(sc.maxstep, s2)
  sc:addline(X[1], X[2], sub(oo, {label = oo.label or "s", ["label at"] = oo["label at"] or "0.22", hidden = "none", occlude = "false"}), s1, "dg cover line")
  local den = vdot(N, vsub(Q, P))
  if abs(den) > 1e-12 and nm[3] then
    local S = vlerp(P, Q, vdot(N, vsub(V[1], P)) / den)
    sc:adddot(nm[3], S, sub(oo, {["label pos"] = oo["label pos"]}), s2)
  end
  sc.projectors[#sc.projectors + 1] = {names = {nm[1], nm[2]}, o = sub(oo), step = st, show = sc.shown(oo, st), xs = sc.extrastyle(oo, st)}
  if nm[3] then
    sc.projectors[#sc.projectors + 1] = {names = {nm[3]}, o = sub(oo), step = s2, show = sc.shown(oo, s2), xs = sc.extrastyle(oo, s2)}
  end
end

----------------------------------------------------------------------------
-- Drehung und Umklappung
----------------------------------------------------------------------------
local function rotated(p, A, k, w) return vadd(A, Vec.rotate(vsub(p, A), k, w)) end
local function newname(n) return n .. "0" end
local function arc(sc, p, A, k, w, oo, st, views)
  local n = max(2, math.ceil(abs(w) / 5))
  local P = {}
  for i = 0, n do P[#P + 1] = rotated(p, A, k, w * i / n) end
  if vnorm(vsub(P[1], P[2])) < 1e-9 then return end
  sc:addpath(P, sub(oo, {views = views, occlude = "false"}), st, "dg rotation arc")
end
-- \dgRotate[axis={A,B}|z|x|y, at=, angle= | to=frontal|horizontal, names=, arcs, draw]{P,Q,...}
DG.kinds.rotate = function(sc, oo, a, st)
  local L = namelist(a[1])
  local ax = trim(tostring(oo.axis or "z"))
  local A, k = sc:point(oo.at or L[1]), ({x = {1, 0, 0}, y = {0, 1, 0}, z = {0, 0, 1}})[ax]
  if not k then
    local X = namelist(ax)
    A = sc:point(X[1])
    k = vunit(vsub(sc:point(X[2]), A))
  end
  local w
  if oo.angle then w = num(oo.angle, 0)
  else
    -- Strecke in Hauptlage: frontal (parallel zu pi2) oder waagrecht
    local d = vsub(sc:point(L[2] or L[1]), sc:point(L[1]))
    local e = vsub(d, vmul(vdot(d, k), k))
    local to = trim(tostring(oo.to or "frontal"))
    local m = vunit(vcross(k, to == "horizontal" and {0, 0, 1} or {0, 1, 0}))
    if vdot(m, e) < 0 then m = vmul(-1, m) end
    w = math.atan(vdot(vcross(e, m), k), vdot(e, m)) * 180 / pi
  end
  DG.values["rotation angle"] = w
  local names = oo.names and namelist(oo.names) or {}
  local R = {}
  for i, n in ipairs(L) do
    local p = sc:point(n)
    local q = rotated(p, A, k, w)
    R[i] = q
    if vnorm(vsub(p, q)) > 1e-9 then
      sc:adddot(names[i] or newname(n), q, sub(oo, {["label pos"] = nil, style = "dg rotated point"}), st)
      if bool(oo.arcs, true) then arc(sc, p, A, k, w, oo, st, oo["arc views"]) end
    end
  end
  if bool(oo.draw, true) and #R >= 2 then
    sc:addpath(R, sub(oo, {label = oo.label, occlude = "false", style = oo.style}), st, "dg rotated line", #R > 2)
  end
  if ax == "z" or not ({x = 1, y = 1})[ax] then end
end
-- \dgRabatment[hinge=horizontal|frontal|{A,B}, through=, names=, side=]{A,B,C,...}
DG.kinds.rabatment = function(sc, oo, a, st)
  local L = namelist(a[1])
  local P = {}
  for i, n in ipairs(L) do P[i] = sc:point(n) end
  local N = vunit(Vec.newell(P))
  local hinge = trim(tostring(oo.hinge or "horizontal"))
  local front = hinge == "frontal"
  local pn = front and {0, 1, 0} or {0, 0, 1}    -- Normale der Zieltafel
  local views = front and "front" or "top"
  local H, k
  if hinge == "horizontal" or hinge == "frontal" then
    k = vcross(N, pn)
    if vnorm(k) < 1e-9 then warn("rabatment: plane already parallel to the picture plane"); return end
    k = vunit(k)
    H = sc:point(oo.through or L[1])
  else
    local X = namelist(hinge)
    H = sc:point(X[1])
    k = vunit(vsub(sc:point(X[2]), H))
    if oo.view == "front" then pn, views = {0, 1, 0}, "front" end
  end
  -- Drehwinkel: Normale N in Richtung +-pn
  local t = vdot(N, pn) >= 0 and pn or vmul(-1, pn)
  local w = math.atan(vdot(vcross(N, t), k), vdot(N, t)) * 180 / pi
  if num(oo.side, 1) < 0 then w = w > 0 and w - 180 or w + 180 end
  DG.values["rotation angle"] = w
  -- Hauptlinie in der Figur
  local lo, hi = 0, 0
  for _, p in ipairs(P) do local s = vdot(vsub(p, H), k); lo, hi = min(lo, s), max(hi, s) end
  local m = num(oo.margin, 0.4)
  sc:addline(vadd(H, vmul(lo - m, k)), vadd(H, vmul(hi + m, k)),
    sub(oo, {label = oo.label or (front and "f" or "h"), ["label at"] = "0", occlude = "false"}), st, "dg hinge")
  local names = oo.names and namelist(oo.names) or {}
  local R = {}
  for i, p in ipairs(P) do
    local q = rotated(p, H, k, w)
    R[i] = q
    if vnorm(vsub(p, q)) > 1e-9 then
      sc:adddot(names[i] or newname(L[i]), q, sub(oo, {views = views, style = "dg rotated point"}), st)
      -- Bahn des Punktes: Senkrechte zur Drehachse
      if bool(oo.arcs, true) then
        local foot = vadd(H, vmul(vdot(vsub(p, H), k), k))
        local far = p
        local qp = vsub(p, foot)
        qp = vsub(qp, vmul(vdot(qp, pn), pn))
        sc:addline(q, vadd(foot, vadd(qp, vmul(vdot(vsub(q, foot), pn), pn))), sub(oo, {views = views, occlude = "false"}), st, "dg rotation arc")
        sc:addline(q, foot, sub(oo, {views = views, occlude = "false"}), st, "dg rotation arc")
      end
    end
  end
  sc:addpath(R, sub(oo, {views = views, occlude = "false", style = oo.style}), st, "dg rotated line", true)
end
-- \dgTrueLength[method=triangle|rotation, view=top|front, name=]{A,B}
DG.kinds.truelength = function(sc, oo, a, st)
  local L = namelist(a[1])
  local A, B = sc:point(L[1]), sc:point(L[2])
  DG.values["true length"] = vnorm(vsub(B, A))
  if trim(tostring(oo.method or "triangle")) == "rotation" then
    oo.axis = "z"; oo.at = L[1]
    oo.names = oo.names or ("-," .. newname(L[2]))
    oo.label = oo.label or "\\ell"
    return DG.kinds.rotate(sc, oo, a, st)
  end
  local vname = trim(oo.view or "top")
  sc:addviewdraw(sub(oo, {views = vname}), st, function(V, out, xs)
    local ax, ay = V.proj.map(A)
    local bx, by = V.proj.map(B)
    local h = V.dist and V.dist(B) - V.dist(A) or B[3] - A[3]
    local l = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
    if l < 1e-9 then return end
    local nx, ny = -(by - ay) / l, (bx - ax) / l
    if num(oo.side, 1) < 0 then nx, ny = -nx, -ny end
    h = abs(h)
    local cx, cy = bx + h * nx, by + h * ny
    out:add("\\draw[dg rotation arc" .. xs .. "] " .. out:pt(bx, by) .. "--" .. out:pt(cx, cy) ..
      " node[dg label, midway, sloped, below] {$\\Delta " .. (vname == "top" and "z" or "y") .. "$};")
    out:add("\\draw[dg rotated line" .. xs .. "] " .. out:pt(ax, ay) .. "--" .. out:pt(cx, cy) ..
      " node[dg label, midway, sloped, above] {$" .. (oo.label and stripbraces(oo.label) or "\\ell") .. "$};")
    -- rechter Winkel
    local s = min(0.2, 0.3 * h, 0.3 * l)
    local ux, uy = (ax - bx) / l * s, (ay - by) / l * s
    out:add("\\draw[dg rotation arc" .. xs .. "] " .. out:pt(bx + ux, by + uy) .. "--" .. out:pt(bx + ux + s * nx, by + uy + s * ny) .. "--" .. out:pt(bx + s * nx, by + s * ny) .. ";")
  end)
end

----------------------------------------------------------------------------
-- Schatten von Strecken: \dgShadowLine[solution, draw segment]{A,B,...}
----------------------------------------------------------------------------
-- Teilungen dort, wo die Lichtebene durch AB eine Kante trifft; jedes Stueck
-- liegt dann auf einer einzigen Flaeche.
local function receivers(sc)
  local R = {}
  for _, S in ipairs(sc.solids) do
    for _, f in ipairs(S.F) do
      local P = {}
      for k, vi in ipairs(f) do P[k] = S.V[vi] end
      local N = Vec.newell(P)
      if vnorm(N) > 1e-12 then
        N = vunit(N)
        local L2, i, j = I.planecoords(P, N)
        R[#R + 1] = {P = P, N = N, c = vdot(N, P[1]), L2 = L2, i = i, j = j, open = not S.closed}
      end
    end
  end
  if sc.groundshadow then R[#R + 1] = {N = {0, 0, 1}, c = sc.ground} end
  if sc.wall then R[#R + 1] = {N = {0, -1, 0}, c = -sc.wall, wall = true} end
  return R
end
local function firsthit(sc, R, p)
  local d = sc:ldir(p)
  local best, bt = nil, math.huge
  for _, F in ipairs(R) do
    local den = vdot(F.N, d)
    if den < -1e-9 or (F.open and den > 1e-9) then
      local t = (F.c - vdot(F.N, p)) / den
      if t > 1e-7 and t < bt then
        local ok = true
        if F.P then
          local X = vadd(p, vmul(t, d))
          ok = I.inpoly(X[F.i], X[F.j], F.L2)
        end
        if ok then best, bt = F, t end
      end
    end
  end
  return best
end
local function shadow_pieces(sc, A, B)
  local R = receivers(sc)
  local cuts = {0, 1}
  local AB = vsub(B, A)
  -- Ebene durch Kante (P,Q) und Licht schneidet AB
  local function edge(P, Q)
    local N
    if sc.lightpoint then N = vcross(vsub(P, sc.lightpoint), vsub(Q, sc.lightpoint))
    else N = vcross(vsub(Q, P), sc.lightdir) end
    local den = vdot(N, AB)
    if abs(den) > 1e-12 then
      local t = vdot(N, vsub(P, A)) / den
      if t > 1e-7 and t < 1 - 1e-7 then cuts[#cuts + 1] = t end
    end
  end
  for _, F in ipairs(R) do
    if F.P then
      for k = 1, #F.P do edge(F.P[k], F.P[k % #F.P + 1]) end
      local s1, s2 = vdot(F.N, A) - F.c, vdot(F.N, B) - F.c
      if s1 * s2 < 0 then cuts[#cuts + 1] = s1 / (s1 - s2) end
    end
  end
  if sc.wall then edge({0, sc.wall, sc.ground}, {1, sc.wall, sc.ground}) end
  table.sort(cuts)
  local L = {}
  for k = 1, #cuts - 1 do
    local t0, t1 = cuts[k], cuts[k + 1]
    if t1 - t0 > 1e-7 then
      local F = firsthit(sc, R, vlerp(A, B, (t0 + t1) / 2))
      if F then
        local function pr(t)
          local p = vlerp(A, B, t)
          local d = sc:ldir(p)
          return vadd(p, vmul((F.c - vdot(F.N, p)) / vdot(F.N, d), d))
        end
        local X, Y = pr(t0), pr(t1)
        local last = L[#L]
        if last and last.F == F and vnorm(vsub(last.b, X)) < 1e-6 then last.b = Y
        elseif vnorm(vsub(X, Y)) > 1e-7 then L[#L + 1] = {a = X, b = Y, F = F} end
      end
    end
  end
  return L
end
DG.shadow_pieces = shadow_pieces
DG.kinds.shadowline = function(sc, oo, a, st)
  local L = namelist(a[1])
  -- wird nach dem Aufbau aller Koerper gerechnet
  sc.shadowlines = sc.shadowlines or {}
  for i = 1, #L - 1 + ((bool(oo.cycle, false) and #L > 2) and 1 or 0) do
    table.insert(sc.shadowlines, {a = sc:point(L[i]), b = sc:point(L[i % #L + 1]), o = oo, show = sc.shown(oo, st), xs = sc.extrastyle(oo, st)})
  end
end
table.insert(DG.segmenthooks, function(sc)
  local L = {}
  for _, s in ipairs(sc.shadowlines or {}) do
    if s.show then
      s.pieces = s.pieces or shadow_pieces(sc, s.a, s.b)
      for _, p in ipairs(s.pieces) do
        L[#L + 1] = {a = p.a, b = p.b, style = "dg shadow line" .. (s.o.style and (", " .. stripbraces(s.o.style)) or ""), xs = s.xs, hidden = s.o.hidden, occlude = true}
      end
    end
  end
  return L
end)

----------------------------------------------------------------------------
-- Schattenkonstruktion in den Rissen: \dgShadowConstruction[names=]{P,...}
----------------------------------------------------------------------------
-- Durchstosspunkte des Lichtstrahls mit pi1 und pi2; der naehere ist der
-- wirkliche Schatten, der andere der Hilfsschatten (in Klammern)
DG.kinds.shadowconstruction = function(sc, oo, a, st)
  local z1, y2 = sc:planes()
  local names = oo.names and namelist(oo.names) or {}
  for i, n in ipairs(namelist(a[1])) do
    local p = sc:point(n)
    local d
    if sc.o["light point"] then d = vsub(p, sc:point(sc.o["light point"]))
    else
      local L = sc.o.light and numlist(sc.o.light) or {1, 1, -1}
      d = vunit(#L >= 3 and L or {1, 1, -1})
    end
    local t1 = d[3] < -1e-9 and (z1 - p[3]) / d[3] or math.huge
    local t2 = d[2] > 1e-9 and (y2 - p[2]) / d[2] or math.huge
    local real, virt = min(t1, t2), max(t1, t2)
    if real < math.huge then
      local X = vadd(p, vmul(real, d))
      local on1 = t1 <= t2
      local nm = names[i] or (n .. "s")
      local base = I.viewlabel(n, nil):gsub("%$", "")
      sc:adddot(nm, X, sub(oo, {views = on1 and "top" or "front", text = "$" .. base .. "^{s}$", style = "dg shadow point", ["label pos"] = oo["label pos"]}), st)
      local Y
      if virt < math.huge and bool(oo.auxiliary, false) then
        Y = vadd(p, vmul(virt, d))
        sc:adddot(nm .. "h", Y, sub(oo, {views = on1 and "front" or "top", text = "$(" .. base .. "^{s})$", style = "dg hidden point"}), st)
      end
      local E = Y or X
      sc:addline(p, E, sub(oo, {occlude = "false", arrow = true}), st, "dg light image")
      -- Ordner vom Achsenpunkt zum Schatten
      sc:addviewdraw(sub(oo, {views = "top"}), st, function(V, out, xs, pre)
        local F = sc.mainproj
        local function line(q)
          local x1, yy1 = V.proj.map(q)
          local x2, yy2 = sc.frontproj.map(q)
          pre[#pre + 1] = "\\draw[dg projector" .. xs .. "] " .. out:pt(x1, yy1) .. "--" .. out:pt(x2, yy2) .. ";"
        end
        line(X)
        if Y then line(Y) end
        line(p)
      end)
    end
  end
end
table.insert(DG.backhooks, function(sc, view) if view.name == "front" then sc.frontproj = view.proj end end)

DG.valuehooks["rotation angle"] = function() return DG.values["rotation angle"] or 0 end
DG.valuehooks["true length"] = function() return DG.values["true length"] or 0 end
end
