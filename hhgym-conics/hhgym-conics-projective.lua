-- hhgym-conics-projective.lua -- Pascal, Brianchon, Pol und Polare, projektive Erzeugung
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local sqrt, abs, huge = math.sqrt, math.abs, math.huge
return function(C, H)
C.loadlib("algebra")
local fmt, trim, bool, sty, num = H.fmt, H.trim, H.bool, H.sty, H.num

local function regular(E, name)
  if E and not E.K then H.warn(name .. ": Kegelschnitt ist entartet"); return nil end
  return E and E.K
end
local function polarline(E, P) return H.normline(H.matvec(E.Q, { P[1], P[2], 1 })) end

-- sechs Parameter; bei der Parabel Koordinaten, sonst Winkel
local function sixparams(m, K)
  local t = H.numlist(m.params)
  if #t >= 6 then return t end
  if K.kind == "ellipse" then return { 20, 210, 100, 330, 160, 280 } end
  if K.kind == "hyperbola" then return { -45, 200, 30, 145, 50, 170 } end
  local p = K.p
  return { -2*p, 0.8*p, -1.2*p, 1.6*p, -0.4*p, 2.2*p }
end

-- \conicPascal[params={t1,...,t6}]{K}: Reihenfolge der Punkte = Reihenfolge im Sechseck
function C.cmds.pascal(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "Pascal")
  local E = H.getconic(spec.args[1])
  local K = regular(E, name); if not K then return end
  local P, box = {}, H.clipbox(m.clip)
  for i, t in ipairs(sixparams(m, K)) do P[i] = K:point(t) end
  local colors = H.labels(m.colors, { "red!75!black", "orange!85!black", "violet!75!black" })
  local X, side = {}, {}
  for i = 1, 6 do side[i] = H.joinline(P[i], P[i % 6 + 1]) end
  for k = 1, 3 do X[k] = H.meet(side[k], side[k+3]) or false end
  local ext = num(m.extend, 0.3)
  if bool(m.sides, true) then
    for k = 1, 3 do for _, i in ipairs({ k, k+3 }) do
      local st = sty(sty("conic side line", "draw=" .. (colors[k] or "black")), H.showopt(m.sides) or "")
      H.drawline(st, side[i], box, { P[i], P[i % 6 + 1], X[k] }, ext)
    end end
  end
  H.path(sty("conic hexagon", H.passthrough(O, { name=1, params=1, clip=1, labels=1, colors=1, sides=1,
    extend=1, line=1, ["line style"]=1 })), P, true)
  local L = {}
  for k = 1, 3 do if X[k] then L[#L+1] = X[k] end end
  local pl
  if #L >= 2 then
    -- die beiden am weitesten entfernten Punkte bestimmen die Gerade
    local best = -1
    for i = 1, #L do for j = i+1, #L do
      local d = H.norm(H.sub(L[i], L[j]))
      if d > best then best, pl = d, H.joinline(L[i], L[j]) end
    end end
    if bool(m.line, true) then H.drawline(sty("conic pascal line", m["line style"] or ""), pl, box, L, 2*ext) end
  end
  local lab = H.labels(m.labels, { "$P_1$", "$P_2$", "$P_3$", "$P_4$", "$P_5$", "$P_6$", "$X$", "$Y$", "$Z$" })
  local pos = function(p)
    local w = math.deg(math.atan(p[2]-K.cy, p[1]-K.cx)) % 360
    return "anchor=" .. string.format("%.0f", (w + 180) % 360)
  end
  if K.kind == "parabola" then pos = function() return "above right" end end
  for i, p in ipairs(P) do H.coord(name .. "-" .. i, p); H.dot2("conic point", p, lab[i], pos(p), "P" .. i) end
  for k = 1, 3 do if X[k] then
    H.coord(name .. "-X" .. k, X[k])
    if not box or (X[k][1] >= box[1] and X[k][1] <= box[3] and X[k][2] >= box[2] and X[k][2] <= box[4]) then
      H.dot2("conic pascal point", X[k], lab[6+k], "above right", ({ "X", "Y", "Z" })[k]) end
  end end
  -- Abweichung des dritten Punktes von der Geraden (Kontrolle)
  local err = 0
  if pl then for _, p in ipairs(L) do err = math.max(err, abs(pl[1]*p[1] + pl[2]*p[2] + pl[3])) end end
  H.setvalue(name, "deviation", string.format("%.1e", err))
end

-- \conicBrianchon[params={t1,...,t6}]{K}: Tangentensechseck
function C.cmds.brianchon(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "Brianchon")
  local E = H.getconic(spec.args[1])
  local K = regular(E, name); if not K then return end
  local t = H.numlist(m.params)
  if #t < 6 then t = K.kind == "ellipse" and { 10, 65, 130, 185, 235, 310 } or sixparams(m, K) end
  local P, tl, V, box = {}, {}, {}, H.clipbox(m.clip)
  for i = 1, 6 do P[i] = K:point(t[i]); tl[i] = polarline(E, P[i]) end
  for i = 1, 6 do
    V[i] = H.meet(tl[i], tl[i % 6 + 1])
    if not V[i] then H.warn(name .. ": zwei Nachbartangenten sind parallel"); return end
  end
  if m.tangents and bool(m.tangents, true) then
    for i = 1, 6 do H.drawline(sty("conic side line", H.showopt(m.tangents) or ""), tl[i], box, { P[i], V[i], V[(i+4) % 6 + 1] }) end
  end
  H.path(sty("conic hexagon", H.passthrough(O, { name=1, params=1, clip=1, labels=1, colors=1, tangents=1,
    ["touch points"]=1 })), V, true)
  local colors = H.labels(m.colors, { "red!75!black", "orange!85!black", "violet!75!black" })
  local B = H.meet(H.joinline(V[1], V[4]), H.joinline(V[2], V[5]))
  for k = 1, 3 do
    H.drawline("conic diagonal,draw=" .. (colors[k] or "black"), H.joinline(V[k], V[k+3]), box, { V[k], V[k+3], B }, 0)
  end
  local lab = H.labels(m.labels, { "$A_1$", "$A_2$", "$A_3$", "$A_4$", "$A_5$", "$A_6$", "$B$" })
  for i, p in ipairs(V) do
    local w = math.deg(math.atan(p[2]-K.cy, p[1]-K.cx)) % 360
    H.coord(name .. "-" .. i, p); H.dot2("conic point", p, lab[i], "anchor=" .. string.format("%.0f", (w+180) % 360), "A" .. i)
  end
  if m["touch points"] and bool(m["touch points"], true) then for _, p in ipairs(P) do H.dot2("conic touch point", p) end end
  if B then H.coord(name .. "-B", B); H.dot2("conic pascal point", B, lab[7], "above right", "B") end
end

-- \conicPolar[..]{K}{(P)}: Polare mit Konstruktion
function C.cmds.polar(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "Pol")
  local E = H.getconic(spec.args[1])
  local K = regular(E, name); if not K then return end
  local P = H.point(spec.args[2])
  local box = H.clipbox(m.clip)
  local l = H.matvec(E.Q, { P[1], P[2], 1 })
  if l[1]^2 + l[2]^2 < 1e-16*l[3]^2 then
    H.warn(name .. ": Pol ist der Mittelpunkt, die Polare ist die Ferngerade"); return end
  l = H.normline(l)
  local pts = H.lineconic(l, E)                      -- Beruehrpunkte
  local onpolar = {}
  for _, q in ipairs(pts) do onpolar[#onpolar+1] = q end
  local lab = m.labels ~= nil and H.labels(m.labels, { "$P$" }) or {}
  -- Konstruktion mit dem Viereck: zwei Sekanten durch P
  local sec = H.numlist(m.secants)
  if #sec >= 2 then
    local cs = {}
    for i = 1, 2 do
      local w = math.rad(sec[i])
      local s = H.joinline(P, { P[1] + math.cos(w), P[2] + math.sin(w) })
      local q = H.lineconic(s, E)
      if #q == 2 then
        cs[#cs+1] = q
        H.drawline("conic secant", s, box, { P, q[1], q[2] }, 0.2)
        -- vierter harmonischer Punkt = Schnitt mit der Polaren
        local h = H.meet(s, l)
        if h then onpolar[#onpolar+1] = h; H.coord(name .. "-H" .. i, h) end
        for k = 1, 2 do H.coord(name .. "-" .. (i == 1 and "A" or "C") .. k, q[k]) end
      else H.warn(name .. ": Sekante " .. i .. " trifft den Kegelschnitt nicht in zwei Punkten") end
    end
    if #cs == 2 then
      local a, b = cs[1], cs[2]
      local U = H.meet(H.joinline(a[1], b[1]), H.joinline(a[2], b[2]))
      local W = H.meet(H.joinline(a[1], b[2]), H.joinline(a[2], b[1]))
      for i, g in ipairs({ { a[1], b[1], U }, { a[2], b[2], U }, { a[1], b[2], W }, { a[2], b[1], W } }) do
        H.drawline("conic quadrangle", H.joinline(g[1], g[2]), box, { g[1], g[2], g[3] }, 0)
      end
      for i, q in ipairs({ U or false, W or false }) do if q then
        onpolar[#onpolar+1] = q
        H.coord(name .. "-U" .. i, q); H.dot2("conic pole", q) end end
      for i = 1, 2 do for k = 1, 2 do H.dot2("conic point", cs[i][k]) end end
    end
  end
  local ts = H.showopt(m.tangents)
  if ts then
    if #pts == 0 then H.warn(name .. ": Pol liegt innen, keine Tangenten") end
    for i, q in ipairs(pts) do
      H.drawline(sty("conic tangent", ts), H.joinline(P, q), box, { P, q }, 0.4)
      H.dot2("conic touch point", q)
    end
  end
  for i, q in ipairs(pts) do H.coord(name .. "-T" .. i, q) end
  if #onpolar == 0 then
    local foot = { P[1] - (l[1]*P[1]+l[2]*P[2]+l[3])*l[1], P[2] - (l[1]*P[1]+l[2]*P[2]+l[3])*l[2] }
    local r = select(2, H.extent(K))
    onpolar = { { foot[1] - l[2]*r, foot[2] + l[1]*r }, { foot[1] + l[2]*r, foot[2] - l[1]*r } }
  end
  H.drawline(sty("conic polar", H.passthrough(O, { name=1, clip=1, labels=1, secants=1, tangents=1 })),
    l, box, onpolar)
  H.coord(name, P); H.dot2("conic pole", P, lab[1], "above right", "P")
  H.setvalue(name, "line", H.lineequation(l))
end

-- \conicPole[..]{K}{(A)(B)}: Pol der Geraden AB
function C.cmds.pole(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "Pol")
  local E = H.getconic(spec.args[1])
  if not regular(E, name) then return end
  local A = H.pointlist(spec.args[2]); if #A < 2 then H.warn(name .. ": zwei Punkte noetig") return end
  local l = H.joinline(A[1], A[2])
  local P = H.touch(l, E)
  H.drawline(sty("conic polar", H.passthrough(O, { name=1, clip=1, labels=1, tangents=1 })), l, H.clipbox(m.clip), A)
  if not P then H.warn(name .. ": Gerade geht durch den Mittelpunkt, der Pol ist unendlich fern"); return end
  if m.tangents and bool(m.tangents, true) then
    for _, q in ipairs((H.lineconic(l, E))) do
      H.drawline("conic tangent", H.joinline(P, q), H.clipbox(m.clip), { P, q }, 0.4); H.dot2("conic touch point", q) end
  end
  local lab = m.labels ~= nil and H.labels(m.labels, { "$P$" }) or {}
  H.coord(name, P); H.dot2("conic pole", P, lab[1], "above right", "P")
  H.setvalue(name, "x", fmt(P[1])); H.setvalue(name, "y", fmt(P[2]))
end

-- \conicPolarTriangle[position=s]{K}{(P)}: P, Q auf der Polare von P, R = Pol von PQ
function C.cmds.polartriangle(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "Dreieck")
  local E = H.getconic(spec.args[1])
  local K = regular(E, name); if not K then return end
  local L = H.pointlist(spec.args[2])
  local P = L[1]; local l = polarline(E, P)
  local e = l[1]*P[1] + l[2]*P[2] + l[3]
  local s = num(m.position, 0)
  -- zweiter Punkt: Projektion eines Hinweispunktes oder Fusspunkt + position
  local R0 = L[2] or P
  e = l[1]*R0[1] + l[2]*R0[2] + l[3]
  local Q = { R0[1] - e*l[1] - s*l[2], R0[2] - e*l[2] + s*l[1] }
  local k = polarline(E, Q)
  local R = H.meet(l, k)
  if not R then H.warn(name .. ": dritte Ecke ist unendlich fern, position aendern"); return end
  local lab = H.labels(m.labels, { "$P$", "$Q$", "$R$" })
  H.path(sty("conic polar triangle", H.passthrough(O, { name=1, labels=1, position=1 })), { P, Q, R }, true)
  for i, p in ipairs({ P, Q, R }) do H.coord(name .. "-" .. i, p); H.dot2("conic pole", p, lab[i], "above right", ({ "P", "Q", "R" })[i]) end
end

-- \conicSteiner[..]{(S1)(S2)}{(P1)(P2)(P3)}: projektive Strahlenbueschel (Steiner)
function C.cmds.steiner(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "Steiner")
  local S, P = H.pointlist(spec.args[1]), H.pointlist(spec.args[2])
  if #S < 2 or #P < 3 then H.warn(name .. ": zwei Traeger und drei Punkte noetig"); return end
  local c = H.through5({ S[1], S[2], P[1], P[2], P[3] })
  local E = H.entry(c)
  H.register(name, E.K or E.Q)
  local box = H.clipbox(m.clip)
  local n = math.floor(num(m.n, 9))
  local lab = H.labels(m.labels, { "$S_1$", "$S_2$" })
  local w0 = num(m.start, 5)
  local X = {}
  for i = 0, n-1 do
    local w = math.rad(w0 + 180*i/n)
    local d = { S[1][1] + math.cos(w), S[1][2] + math.sin(w) }
    local q = H.lineconic(H.joinline(S[1], d), E)
    -- der von S1 verschiedene Schnittpunkt
    local best, bd = nil, 1e-6
    for _, r in ipairs(q) do local e = H.norm(H.sub(r, S[1])); if e > bd then best, bd = r, e end end
    if best and H.norm(H.sub(best, S[2])) > 1e-6 and (not box or
      (best[1] > box[1] and best[1] < box[3] and best[2] > box[2] and best[2] < box[4])) then
      X[#X+1] = best
      local col = "draw={rgb,255:red," .. ({ 200, 215, 130, 0, 70 })[i % 5 + 1] .. ";green," .. ({ 40, 120, 60, 130, 90 })[i % 5 + 1]
        .. ";blue," .. ({ 40, 0, 170, 110, 190 })[i % 5 + 1] .. "}"
      for k = 1, 2 do H.drawline("conic pencil ray," .. col, H.joinline(S[k], best), box, { S[k], best }, 0.25) end
    end
  end
  if bool(m.curve, true) then
    H.drawentry(sty("conic curve", H.passthrough(O, { name=1, clip=1, n=1, labels=1, curve=1, start=1 })), E, box) end
  for _, q in ipairs(X) do H.dot2("conic point", q) end
  for i = 1, 2 do H.coord(name .. "-S" .. i, S[i]); H.dot2("conic focus", S[i], lab[i], i == 1 and "left" or "right", "S" .. i) end
  if E.K then H.setconic(name, E.K) end
end

-- \conicImage[matrix={a,..,i}|from={4 Punkte}, to={4 Punkte}]{K}{Bild}: projektive Abbildung
local function homography(P)            -- Einheitspunkte -> vier Punkte
  local A = { { P[1][1], P[2][1], P[3][1] }, { P[1][2], P[2][2], P[3][2] }, { 1, 1, 1 } }
  local d = H.det3(A)
  if abs(d) < 1e-12 then return nil end
  local v = H.matvec(H.adjugate(A), { P[4][1], P[4][2], 1 })
  local R = {}
  for i = 1, 3 do R[i] = {} for j = 1, 3 do R[i][j] = A[i][j]*v[j]/d end end
  return R
end
function C.cmds.image(spec)
  local O = H.parse(spec.opts); local m = O.map
  local E = H.getconic(spec.args[1]); if not E then return end
  local name = trim(spec.args[2])
  local M
  if m.from and m.to then
    local A, B = homography(H.pointlist(m.from)), homography(H.pointlist(m.to))
    if not (A and B) then H.warn(name .. ": je vier Punkte, keine drei auf einer Geraden"); return end
    M = H.matmul(B, H.adjugate(A))
  else
    local a = H.numlist(m.matrix)
    if #a < 9 then H.warn(name .. ": matrix={9 Zahlen} oder from=, to="); return end
    M = { { a[1], a[2], a[3] }, { a[4], a[5], a[6] }, { a[7], a[8], a[9] } }
  end
  if abs(H.det3(M)) < 1e-12 then H.warn(name .. ": Abbildung ist nicht umkehrbar"); return end
  local I = H.adjugate(M)
  local Q = H.matmul(H.transpose(I), H.matmul(E.Q, I))
  local R = H.entry(H.coeffs(Q))
  H.register(name, R.K or R.Q)
  local box = H.clipbox(m.clip)
  local grid = m.grid and H.numlist(m.grid)
  if grid and #grid >= 5 then
    -- grid={x1,y1,x2,y2,schritt}: Bild eines Gitters
    local function f(x, y) return H.finite(H.matvec(M, { x, y, 1 })) end
    local x1, y1, x2, y2, h = table.unpack(grid)
    local function gl(a, b) local p, q = f(a[1], a[2]), f(b[1], b[2]); if p and q then
      for _, r in ipairs(box and H.curves.clip_box({ p, q }, box) or { { p, q } }) do H.line("conic grid", r[1], r[2]) end end end
    for i = 0, math.floor((x2-x1)/h + 1e-6) do gl({ x1+i*h, y1 }, { x1+i*h, y2 }) end
    for i = 0, math.floor((y2-y1)/h + 1e-6) do gl({ x1, y1+i*h }, { x2, y1+i*h }) end
  end
  H.drawentry(sty("conic curve", H.passthrough(O, { matrix=1, from=1, to=1, clip=1, grid=1 })), R, box)
  if R.K then H.setconic(name, R.K) end
end

-------------------------------------------------- Szene: Projektion eines Kreises
-- \conicProjection[eye=(..), center=(..), radius=, normal=(..), rays=]{a,b,c,d}
function H.Scene:obj_projection(m, args, O)
  local name = trim(m.name or "projection")
  local eye = H.point(m.eye) or { 0, 0, 4 }
  local ctr, r = H.point(m.center) or { 0, 0, 2 }, num(m.radius, 1)
  local n = H.unit(H.point(m.normal) or { 0, 0, 1 })
  local pl = self:parse_plane(args[1])
  local _, u, v = H.plane_frame(n)
  local parallel = m.direction and H.point(m.direction)
  local function circ(t) return H.add(ctr, H.add(H.mul(u, r*math.cos(t)), H.mul(v, r*math.sin(t)))) end
  local lim = num(m.limit, 6)
  local function image(p)
    local d = parallel or H.sub(p, eye)
    local den = H.dot(pl.n, d)
    if abs(den) < 1e-9 then return nil end
    local s = (pl.d - H.dot(pl.n, p))/den
    if not parallel and s <= -1 + 1e-9 then return nil end   -- hinter dem Auge
    local q = H.add(p, H.mul(d, s))
    if H.norm(H.sub(q, pl.C or pl.P0)) > lim then return nil end
    return q
  end
  local pts, img = {}, {}
  for i = 0, 720 do
    local p = circ(math.rad(i/2))
    pts[#pts+1] = p; img[#img+1] = image(p) or false
  end
  self:add_curve(pts, sty("quadric circle", m["circle style"] or ""))
  self:add_curve(img, sty("quadric section", H.passthrough(O, { name=1, eye=1, center=1, radius=1, normal=1, rays=1,
    limit=1, direction=1, ["circle style"]=1, labels=1 })))
  local nr = math.floor(num(m.rays, 12))
  for i = 0, nr-1 do
    local p = circ(2*math.pi*i/nr)
    local q = image(p)
    if q then
      local start = parallel and p or eye
      -- Bild zwischen Auge und Kreis oder dahinter
      local far = (not parallel and H.norm(H.sub(p, eye)) > H.norm(H.sub(q, eye))) and p or q
      self:add_curve({ start, far }, "conic projection ray")
    end
  end
  if not parallel then
    self:add_dot(eye, "conic focus", bool(m.labels, true) and "$O$" or nil, "above", name .. "-eye") end
  -- Art: Sehkegel mit der Ebene schneiden (Kegelschnitt durch fuenf Bildpunkte)
  local five = {}
  for i = 1, 5 do
    local p = circ(2*math.pi*(i/5 + 0.03))
    local d = parallel or H.sub(p, eye)
    local w = H.dot(pl.n, d)
    local nm = pl.d - H.dot(pl.n, p)
    local q = H.add(H.mul(p, w), H.mul(d, nm))          -- homogen mit Gewicht w
    local rel = H.sub(q, H.mul(pl.P0, w))
    five[i] = { H.dot(rel, pl.u), H.dot(rel, pl.v), w }
  end
  local E = H.entry(H.through5(five))
  H.register(name, E.K or E.Q)
  if E.K then H.setconic(name, E.K) end
end
end
