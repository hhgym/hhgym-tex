-- hhgym-conics-constructions.lua -- Papierfalten, Fadenkonstruktionen, Ellipsenzirkel, Leitkreis
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local sqrt, abs, sin, cos, rad = math.sqrt, math.abs, math.sin, math.cos, math.rad
return function(C, H)
C.loadlib("algebra")
local fmt, trim, bool, sty, num = H.fmt, H.trim, H.bool, H.sty, H.num
local function regular(s, name)
  local E = H.getconic(s)
  if E and not E.K then H.warn(name .. ": Kegelschnitt ist entartet"); return nil end
  return E and E.K, E
end
local function dist(a, b) return sqrt((a[1]-b[1])^2 + (a[2]-b[2])^2) end
local function circle(style, M, r) H.emit("\\path[" .. style .. "] " .. H.xy(M) .. " circle[radius=" .. fmt(r) .. "];") end
local function along(A, B, s) local d = dist(A, B) return { A[1] + (B[1]-A[1])*s/d, A[2] + (B[2]-A[2])*s/d } end
local function foci(K)
  if K.kind == "parabola" then return K:toworld(K.p/2, 0) end
  return K:toworld(-K.c, 0), K:toworld(K.c, 0)
end
local function lab(m, def) return m.labels ~= nil and H.labels(m.labels, def) or {} end

-- \conicFolding[n=, fold=, paper=]{K}: Leitkreis bzw. Leitlinie auf den Brennpunkt falten
function C.cmds.folding(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "folding")
  local K, E = regular(spec.args[1], name); if not K then return end
  local n = math.floor(num(m.n, 36))
  local box = H.clipbox(m.clip)
  local F1, F2 = foci(K)
  local style = sty("conic crease", H.passthrough(O, { name=1, n=1, fold=1, clip=1, labels=1, paper=1, curve=1, width=1 }))
  local labels = lab(m, K.kind == "parabola" and { "$F$", "", "$L$", "$P$" } or { "$F_1$", "$F_2$", "$L$", "$P$" })
  local L, target                               -- L(i): Punkt auf Leitkreis/Leitlinie
  local r
  local pap = H.showopt(m.paper == nil and true or m.paper)
  if K.kind == "parabola" then
    local w = num(m.width, 7*K.p)
    target = F1
    L = function(s) return K:toworld(-K.p/2, s) end
    if not box then
      -- Papier: Rechteck von der Leitlinie nach innen
      local h = num(m.height, 4.5*K.p)
      local c = { K:toworld(-K.p/2, -w/2), K:toworld(-K.p/2, w/2), K:toworld(h, w/2), K:toworld(h, -w/2) }
      if pap then H.path(sty("conic paper", pap), c, true) end
      K.paper = c
    end
    H.line("conic directrix", L(-w/2), L(w/2))
  else
    r = 2*K.a; target = F2
    if pap then circle(sty(K.kind == "ellipse" and "conic paper" or "conic leading circle", pap), F1, r) end
    if K.kind == "ellipse" then circle("conic leading circle", F1, r) end
    L = function(w) return K:toworld(-K.c + r*cos(rad(w)), r*sin(rad(w))) end
    if not box and K.kind == "hyperbola" then
      local c, q = H.extent(K); q = math.max(q, 1.15*(r + K.c)); box = { c[1]-q, c[2]-q, c[1]+q, c[2]+q } end
  end
  local function crease(P)
    -- Mittelsenkrechte von P und target
    local l = { 2*(target[1]-P[1]), 2*(target[2]-P[2]), P[1]^2 + P[2]^2 - target[1]^2 - target[2]^2 }
    return H.normline(l)
  end
  local function draw(st, l)
    if box then H.drawline(st, l, box); return end
    if K.kind == "ellipse" then                   -- Sehne des Papierkreises
      local q = H.lineconic(l, { Q = H.conic.new("ellipse", F1[1], F1[2], 0, r, r):matrix() })
      if #q == 2 then H.line(st, q[1], q[2]) end
    else                                          -- Stueck im Papierrechteck
      local c = K.paper
      local cut = {}
      for i = 1, 4 do
        local A, B = c[i], c[i % 4 + 1]
        local fa, fb = l[1]*A[1]+l[2]*A[2]+l[3], l[1]*B[1]+l[2]*B[2]+l[3]
        if fa*fb < 0 then cut[#cut+1] = H.lerp({ A[1], A[2], 0 }, { B[1], B[2], 0 }, fa/(fa-fb)) end
      end
      if #cut == 2 then H.line(st, cut[1], cut[2]) end
    end
  end
  for i = 0, n-1 do
    local s
    if K.kind == "parabola" then local w = num(m.width, 7*K.p); s = -w/2 + w*(i+0.5)/n else s = 360*(i+0.5)/n end
    draw(style, crease(L(s)))
  end
  local cs = H.showopt(m.curve == nil and true or m.curve)
  if cs then H.drawentry(sty("conic curve", cs), E, box) end
  local folds = m.fold and H.numlist(m.fold) or {}
  for i, s in ipairs(folds) do
    local P = L(s)
    local l = crease(P)
    draw("conic fold", l)
    H.line("conic auxiliary", P, target)
    local T
    if K.kind == "parabola" then T = K:toworld(s*s/(2*K.p), s); H.line("conic focal radius", P, T); H.line("conic focal radius", T, target)
    else
      T = H.touch(l, E)
      if T then H.line("conic focal radius", F1, K.kind == "ellipse" and P or T)
        if K.kind == "hyperbola" and dist(F1, P) > dist(F1, T) then H.line("conic focal radius", T, P) end
        H.line("conic focal radius", T, target) end
    end
    local mid = { (P[1]+target[1])/2, (P[2]+target[2])/2 }
    H.coord(name .. "-L" .. i, P); H.coord(name .. "-M" .. i, mid)
    H.dot2("conic pin", P, i == 1 and labels[3] or nil, "above")
    if T then H.coord(name .. "-T" .. i, T); H.dot2("conic point", T, i == 1 and labels[4] or nil, "above right") end
  end
  H.dot2("conic focus", F1, labels[1], "below"); if F2 then H.dot2("conic focus", F2, labels[2], "below") end
  H.coord(name .. "-F1", F1); if F2 then H.coord(name .. "-F2", F2) end
end

-- \conicString[at=t, from=t0]{K}: Faden (Ellipse), Lineal/Winkel und Faden (Hyperbel, Parabel)
function C.cmds.string(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "string")
  local K, E = regular(spec.args[1], name); if not K then return end
  local dt = K.kind == "ellipse" and 60 or (K.kind == "hyperbola" and 40 or 1.2*K.p)
  local t = num(m.at, dt)
  local t0 = num(m.from, K.kind == "ellipse" and 0 or -t)
  local labels = lab(m, K.kind == "parabola" and { "$F$", "", "$P$" } or { "$F_1$", "$F_2$", "$P$" })
  local gh = H.showopt(m.ghost == nil and true or m.ghost)
  if gh then H.drawentry(sty("conic ghost", gh), E, H.clipbox(m.clip)) end
  if abs(t - t0) > 1e-9 then
    H.path(sty("conic curve", H.passthrough(O, { name=1, at=1, from=1, labels=1, ghost=1, ruler=1, clip=1, pencil=1 })),
      H.curves.sample(K:fn(), t0, t, 200), abs(abs(t-t0)-360) < 1e-9)
  end
  local F1, F2 = foci(K)
  local P = K:point(t)
  local len
  if K.kind == "ellipse" then
    H.path("conic string", { F1, P, F2 }); len = 2*K.a
  elseif K.kind == "hyperbola" then
    -- Lineal dreht sich um F1, Faden von seinem Ende ueber P nach F2
    local x = K:tolocal(P[1], P[2])
    if x < 0 then F1, F2 = F2, F1 end
    local R = num(m.ruler, 1.25*math.max(dist(F1, P), K.c + K.a + 1))
    local e = along(F1, P, R)
    if R < dist(F1, P) then H.warn(name .. ": ruler ist zu kurz") end
    H.line("conic ruler", F1, e)
    H.path("conic string", { e, P, F2 }); H.dot2("conic pin", e)
    H.coord(name .. "-R", e); len = R - 2*K.a
  else
    -- Winkel gleitet an der Leitlinie, Faden von seinem Ende ueber P nach F
    local D = K:toworld(-K.p/2, t)
    local R = num(m.ruler, 1.25*(math.max(abs(t), abs(t0))^2/(2*K.p) + K.p/2) + 0.5*K.p)
    local e = K:toworld(-K.p/2 + R, t)
    local w = math.max(abs(t), abs(t0)) + K.p
    H.line("conic directrix", K:toworld(-K.p/2, -w), K:toworld(-K.p/2, w))
    local g = (t >= 0 and -1 or 1)*0.45*R
    H.path("conic set square", { D, e, K:toworld(-K.p/2, t + g) }, true)
    H.path("conic string", { e, P, F1 }); H.dot2("conic pin", e)
    H.coord(name .. "-R", e); H.coord(name .. "-D", D); len = R
  end
  H.dot2("conic pin", F1, labels[1], "below"); if F2 then H.dot2("conic pin", F2, labels[2], "below") end
  if bool(m.pencil, true) then H.emit("\\path[conic pencil tool] " .. H.xy(P) .. " -- ++(70:0.75);") end
  H.dot2("conic point", P, labels[3], "above left")
  H.coord(name .. "-P", P); H.coord(name .. "-F1", F1); if F2 then H.coord(name .. "-F2", F2) end
  H.setvalue(name, "length", fmt(len))
  H.setvalue(name, "PF1", fmt(dist(P, F1))); if F2 then H.setvalue(name, "PF2", fmt(dist(P, F2))) end
end

-- \conicTrammel[at=t, from=, mode=difference|sum]{K}: Ellipsenzirkel / Papierstreifen
function C.cmds.trammel(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "trammel")
  local K, E = regular(spec.args[1], name); if not K then return end
  if K.kind ~= "ellipse" then H.warn(name .. ": braucht eine Ellipse"); return end
  local t, t0 = num(m.at, 40), num(m.from, 0)
  local sum = m.mode and trim(m.mode) == "sum"
  local a, b = K.a, K.b
  local sg = sum and -1 or 1
  local u = { cos(rad(t)), sg*sin(rad(t)) }
  local x, y = a*cos(rad(t)), b*sin(rad(t))
  local A = K:toworld(x - sg*b*u[1], y - b*sg*u[2])        -- Gleiter auf der Hauptachse
  local B = K:toworld(x - a*u[1], y - a*u[2])              -- Gleiter auf der Nebenachse
  local P = K:toworld(x, y)
  local slot = sum and (a + b) or math.max(a - b, 0.4*a)
  slot = num(m.slot, slot + 0.25)
  if bool(m.slots, true) then
    H.line("conic slot", K:toworld(-slot, 0), K:toworld(slot, 0)); H.line("conic slot", K:toworld(0, -slot), K:toworld(0, slot))
    H.line("conic slot line", K:toworld(-slot, 0), K:toworld(slot, 0)); H.line("conic slot line", K:toworld(0, -slot), K:toworld(0, slot))
  end
  local gh = H.showopt(m.ghost == nil and true or m.ghost)
  if gh then H.drawentry(sty("conic ghost", gh), E) end
  if abs(t - t0) > 1e-9 then
    H.path(sty("conic curve", H.passthrough(O, { name=1, at=1, from=1, mode=1, labels=1, ghost=1, slot=1, slots=1 })),
      H.curves.sample(K:fn(), t0, t, 200), abs(abs(t-t0)-360) < 1e-9)
  end
  -- Stange ueber alle drei Punkte
  if sum then H.line("conic rod", A, B) else H.line("conic rod", B, P) end
  local labels = lab(m, { "$A$", "$B$", "$P$" })
  H.dot2("conic slider", A, labels[1], sum and "below right" or "above right"); H.dot2("conic slider", B, labels[2], sum and "above left" or "below left")
  H.dot2("conic point", P, labels[3], "above right")
  H.coord(name .. "-A", A); H.coord(name .. "-B", B); H.coord(name .. "-P", P)
end

-- \conicTwoCircles[at={..}]{K}: Ellipse aus Haupt- und Nebenkreis (de la Hire)
function C.cmds.twocircles(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "circles")
  local K, E = regular(spec.args[1], name); if not K then return end
  if K.kind ~= "ellipse" then H.warn(name .. ": braucht eine Ellipse"); return end
  local M = { K.cx, K.cy }
  circle("conic auxiliary", M, K.a); circle("conic auxiliary", M, K.b)
  local cs = H.showopt(m.curve == nil and true or m.curve)
  if cs then H.drawentry(sty("conic curve", cs), E) end
  local ts = H.numlist(m.at); if #ts == 0 then ts = { 40 } end
  local labels = lab(m, { "$Q$", "$R$", "$P$" })
  local st = sty("conic construction", H.passthrough(O, { name=1, at=1, curve=1, labels=1 }))
  for i, t in ipairs(ts) do
    local c, s = cos(rad(t)), sin(rad(t))
    local Q, R, P = K:toworld(K.a*c, K.a*s), K:toworld(K.b*c, K.b*s), K:toworld(K.a*c, K.b*s)
    H.line(st, M, Q); H.path(st, { Q, P, R })
    H.dot2("conic pin", Q, i == 1 and labels[1] or nil, "above right"); H.dot2("conic pin", R, i == 1 and labels[2] or nil, "above left")
    H.dot2("conic point", P, i == 1 and labels[3] or nil, "right")
    H.coord(name .. "-Q" .. i, Q); H.coord(name .. "-R" .. i, R); H.coord(name .. "-P" .. i, P)
  end
end

-- \conicPointwise[radii={..}|n=]{K}: Punkte aus Zirkelboegen um die Brennpunkte
function C.cmds.pointwise(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "pointwise")
  local K, E = regular(spec.args[1], name); if not K then return end
  local F1, F2 = foci(K)
  local R = H.numlist(m.radii)
  local n = math.floor(num(m.n, 5))
  if #R == 0 then
    for i = 1, n do
      if K.kind == "ellipse" then R[i] = K.a - K.c + 2*K.c*i/(n+1)
      elseif K.kind == "hyperbola" then R[i] = (K.c - K.a) + K.a*0.45*i
      else R[i] = K.p/2 + 0.45*K.p*i end
    end
  end
  local st = sty("conic construction", H.passthrough(O, { name=1, radii=1, n=1, curve=1, arc=1, clip=1 }))
  local cs = H.showopt(m.curve == nil and true or m.curve)
  if cs then H.drawentry(sty("conic curve", cs), E, H.clipbox(m.clip)) end
  local half = num(m.arc, 9)
  local cnt = 0
  local function arc(M, r, P)
    local w = math.deg(math.atan(P[2]-M[2], P[1]-M[1]))
    H.emit("\\path[" .. st .. "] " .. H.xy(M) .. " +(" .. fmt(w-half) .. ":" .. fmt(r) .. ") arc[start angle=" .. fmt(w-half)
      .. ", end angle=" .. fmt(w+half) .. ", radius=" .. fmt(r) .. "];")
  end
  local pts = {}
  for _, r in ipairs(R) do
    if K.kind == "parabola" then
      -- Parallele zur Leitlinie im Abstand r, Kreis um F mit Radius r
      local x = r - K.p/2
      if x >= 0 then
        local y = sqrt(2*K.p*x)
        H.line(st, K:toworld(x, -y - 0.5*K.p), K:toworld(x, y + 0.5*K.p))
        for _, g in ipairs({ 1, -1 }) do local P = K:toworld(x, g*y); arc(F1, r, P); pts[#pts+1] = P end
      end
    else
      local r2 = K.kind == "ellipse" and 2*K.a - r or 2*K.a + r
      -- lokale x-Koordinate aus r (Abstand zu F2) und r2 (Abstand zu F1)
      local x = (r2*r2 - r*r)/(4*K.c)
      local y2 = r*r - (x - K.c)^2
      if y2 >= -1e-9 then
        local y = sqrt(math.max(y2, 0))
        for _, h in ipairs(K.kind == "hyperbola" and { 1, -1 } or { 1 }) do
          for _, g in ipairs({ 1, -1 }) do
            local P = K:toworld(h*x, g*y)
            arc(h > 0 and F2 or F1, r, P); arc(h > 0 and F1 or F2, r2, P); pts[#pts+1] = P
          end
        end
      end
    end
  end
  if K.kind == "parabola" then
    local w = 0; for _, r in ipairs(R) do w = math.max(w, sqrt(2*K.p*math.max(r - K.p/2, 0))) end
    H.line("conic directrix", K:toworld(-K.p/2, -w - 0.5*K.p), K:toworld(-K.p/2, w + 0.5*K.p))
  end
  for _, P in ipairs(pts) do cnt = cnt + 1; H.coord(name .. "-" .. cnt, P); H.dot2("conic point", P) end
  H.dot2("conic focus", F1); if F2 then H.dot2("conic focus", F2) end
end

-- \conicDirector[at={..}]{K}: Leitkreis (orthoptische Kurve): Ort aller Punkte mit
-- rechtwinkligen Tangenten
function C.cmds.director(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "director")
  local K, E = regular(spec.args[1], name); if not K then return end
  local at = H.numlist(m.at)
  local st = sty("conic director", H.passthrough(O, { name=1, at=1, labels=1, ["right angle"]=1 }))
  local f
  if K.kind == "parabola" then
    if #at == 0 then at = { 1.2*K.p } end
    local w = 2*K.p; for _, s in ipairs(at) do w = math.max(w, abs(s) + 0.6*K.p) end
    H.line(st, K:toworld(-K.p/2, -w), K:toworld(-K.p/2, w))
    f = function(s) return K:toworld(-K.p/2, s) end
    H.setvalue(name, "radius", "\\infty")
  else
    local r2 = K.kind == "ellipse" and K.a^2 + K.b^2 or K.a^2 - K.b^2
    if r2 <= 1e-12 then H.warn(name .. ": keine Punkte mit rechtwinkligen Tangenten (b >= a)"); H.setvalue(name, "radius", 0); return end
    local r = sqrt(r2)
    circle(st, { K.cx, K.cy }, r)
    H.setvalue(name, "radius", fmt(r)); H.coord(name .. "-M", { K.cx, K.cy })
    if #at == 0 then at = { 50 } end
    f = function(w) return K:toworld(r*cos(rad(w)), r*sin(rad(w))) end
  end
  local labels = lab(m, { "$Q$" })
  local ra = num(m["right angle"], 0.25)
  for i, s in ipairs(at) do
    local Q = f(s)
    local l = H.matvec(E.Q, { Q[1], Q[2], 1 })
    local T = H.lineconic(l, E)
    if #T == 2 then
      local e = {}
      for k = 1, 2 do
        H.drawline("conic tangent", H.joinline(Q, T[k]), nil, { Q, T[k] }, 0.4)
        e[k] = along(Q, T[k], ra); H.dot2("conic touch point", T[k]); H.coord(name .. "-T" .. i .. (k == 1 and "a" or "b"), T[k])
      end
      if ra > 0 then H.path("conic right angle", { e[1], { e[1][1]+e[2][1]-Q[1], e[1][2]+e[2][2]-Q[2] }, e[2] }) end
    end
    H.coord(name .. "-Q" .. i, Q); H.dot2("conic point", Q, i == 1 and labels[1] or nil, "above right")
  end
end
end
