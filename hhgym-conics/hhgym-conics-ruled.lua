-- hhgym-conics-ruled.lua -- Regelflaechen x(u,v) = c(u) + v r(u) und Abwicklung
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local sqrt, abs, huge, pi, floor = math.sqrt, math.abs, math.huge, math.pi, math.floor
local sin = function(x) return math.sin(math.rad(x)) end
local cos = function(x) return math.cos(math.rad(x)) end
return function(C, H)
local fmt, trim, bool, sty, num = H.fmt, H.trim, H.bool, H.sty, H.num
local dot, cross, add, sub, mul, norm, unit, lerp = H.dot, H.cross, H.add, H.sub, H.mul, H.norm, H.unit, H.lerp
local Scene = H.Scene

-- "{x(u),y(u),z(u)}" -> Funktion (Winkel in Grad; u oder t)
local function vecfn(s, what)
  local e = H.splittop(H.strip(s))
  if #e == 1 then e = H.splittop((H.trim(H.strip(s)):gsub("^%((.*)%)$", "%1"))) end
  local f = load("return function(u) local t = u return (" .. (e[1] or "0") .. "),(" .. (e[2] or "0") .. "),(" .. (e[3] or "0") .. ") end",
    what, "t", H.mathenv)
  if not f then H.warn(what .. ": Ausdruck '" .. s .. "' nicht lesbar"); return function() return { 0, 0, 0 } end end
  f = f()
  return function(u)
    local ok, x, y, z = pcall(f, u)
    if not ok then return { 0, 0, 0 } end
    return { x, y, z }
  end
end

-- Typen: liefern c(u), r(u), Vorgabe fuer u- und v-Bereich
local types = {}
function types.helicoid(m)
  local h, turns = num(m.pitch, 2), num(m.turns, 1)
  local H0 = h*turns
  return function(u) return { 0, 0, h*u/360 - H0/2 } end, function(u) return { cos(u), sin(u), 0 } end,
    { 0, 360*turns }, { -1.5, 1.5 }
end
function types.moebius(m)
  local R, tw = num(m.radius, 1.6), num(m.twists, 1)
  return function(u) return { R*cos(u), R*sin(u), 0 } end,
    function(u) local w = tw*u/2 return { cos(w)*cos(u), cos(w)*sin(u), sin(w) } end, { 0, 360 }, { -0.6, 0.6 }
end
-- gerades Konoid: Erzeugende parallel zu z = 0, durch die z-Achse; Hoehe z(u)
function types.conoid(m)
  local f = H.mathenv
  local s = m["height function"] or "1.2*sin(2*u)"
  local g = load("return function(u) local t = u return " .. s .. " end", "conoid", "t", f)
  g = g and g() or function() return 0 end
  return function(u) return { 0, 0, g(u) } end, function(u) return { cos(u), sin(u), 0 } end, { 0, 360 }, { 0, 1.8 }
end
-- Pluecker-Konoid (Zylindroid): z = c sin(n u)
function types.pluecker(m)
  local c, n = num(m.c, 0.8), num(m.folds, 2)
  return function(u) return { 0, 0, c*sin(n*u) } end, function(u) return { cos(u), sin(u), 0 } end, { 0, 360 }, { 0, 1.8 }
end
-- Konoid ueber einem Kreis: Kreis in der Ebene x = d, Leitgerade parallel zur y-Achse
types["circular conoid"] = function(m)
  local R, d, h = num(m.radius, 1), num(m.distance, 2.5), num(m.top, 1.2)
  return function(u) return { d, R*cos(u), R*sin(u) } end, function(u) return { -d, 0, h - R*sin(u) } end, { 0, 360 }, { 0, 1 }
end
-- Whitneyscher Regenschirm: x = u v, y = u, z = v^2  <=>  Geraden (w v, w, v^2)
function types.whitney()
  return function(u) return { 0, 0, u*u } end, function(u) return { u, 1, 0 } end, { -1.2, 1.2 }, { -1.3, 1.3 }
end
-- windschiefes Viereck A, B, C, D: Sattelflaeche
function types.quadrilateral(m)
  local P = H.pointlist(m.corners or "(-1.5,-1.5,1)(1.5,-1.5,-1)(1.5,1.5,1)(-1.5,1.5,-1)")
  for i = 1, 4 do P[i] = P[i] or { 0, 0, 0 }; P[i][3] = P[i][3] or 0 end
  return function(u) return lerp(P[1], P[2], u) end,
    function(u) return sub(lerp(P[4], P[3], u), lerp(P[1], P[2], u)) end, { 0, 1 }, { 0, 1 }
end
-- Raumkurve: eigener Ausdruck curve={x,y,z} oder Name aus dem Katalog von hhgym-curves
local function spacecurve(m)
  local s = m.curve or "{1.2*cos(t),1.2*sin(t),t/250}"
  if s:find(",") then
    local d = H.numlist(m["u range"])
    return vecfn(s, "curve"), d[1] or 0, d[2] or 360
  end
  local ok, cat = pcall(require, "hhgym-curves-catalog")
  local e = ok and cat.list[trim(s)]
  if not e or not e.space then H.warn("Raumkurve '" .. s .. "' nicht im Katalog von hhgym-curves"); return vecfn("{cos(t),sin(t),t/360}"), 0, 360 end
  local p = {}
  for _, q in ipairs(e.par or {}) do p[q[1]] = num(m[q[1]] or (type(q[2]) == "string" and p[q[2]]) or q[2], 1) end
  local f, a, b = e.make(p)
  return f, a, b
end
local function derivative(f, u, h) return mul(sub(f(u+h), f(u-h)), 1/(2*h)) end
types["tangent developable"] = function(m)
  local f, a, b = spacecurve(m)
  local h = 1e-4*(b - a)
  return f, function(u) return unit(derivative(f, u, h)) end, { a, b }, { 0, 2 }
end
function types.cone(m)                          -- ueber der Leitkurve, Spitze apex
  local f, a, b = spacecurve(m)
  local S = H.point(m.apex) or { 0, 0, 2 }
  return function() return S end, function(u) return sub(f(u), S) end, { a, b }, { 0, 1 }
end
function types.cylinder(m)
  local f, a, b = spacecurve(m)
  local d = H.point(m.direction) or { 0, 0, 1 }
  return f, function() return d end, { a, b }, { 0, 2 }
end
local alias = { ["mobius"] = "moebius", ["möbius"] = "moebius", ["plücker"] = "pluecker", ["plucker"] = "pluecker",
  cylindroid = "pluecker", tangents = "tangent developable", hypar = "quadrilateral" }

local R = {}
R.__index = R
local function make(m)
  local q = setmetatable({}, R)
  local c, r, ur, vr
  local tp = m.type and trim(m.type)
  if m.directrix then
    c = vecfn(m.directrix, "directrix"); ur, vr = { 0, 360 }, { 0, 1 }
    if m["second directrix"] then local d = vecfn(m["second directrix"], "second directrix"); r = function(u) return sub(d(u), c(u)) end
    else r = vecfn(m.direction or "{0,0,1}", "direction"); vr = { -1, 1 } end
  else
    tp = alias[tp or ""] or tp or "helicoid"
    if not types[tp] then H.warn("unbekannte Regelflaeche " .. tp); tp = "helicoid" end
    c, r, ur, vr = types[tp](m)
  end
  local a, b = H.numlist(m["u range"]), H.numlist(m["v range"])
  q.u1, q.u2 = a[1] or ur[1], a[2] or ur[2]
  q.v1, q.v2 = b[1] or vr[1], b[2] or vr[2]
  q.c, q.r, q.type = c, r, tp or "directrix"
  local s, ce = num(m.scale, 1), H.point(m.center)
  if s ~= 1 or ce then
    ce = ce or { 0, 0, 0 }
    q.c = function(u) return add(mul(c(u), s), ce) end
    q.r = function(u) return mul(r(u), s) end
  end
  q.h = 1e-4*(q.u2 - q.u1)
  q.cuts = {}
  local function cut(v, sg) if v then local l = H.numlist(v)
    if #l >= 4 then q.cuts[#q.cuts+1] = { n = { l[1], l[2], l[3] }, d = l[4], s = sg } end end end
  cut(m.cut, 1); cut(m["cut above"], -1)
  return q
end
function R:param(u, v) return add(self.c(u), mul(self.r(u), v)) end
function R:passcuts(p)
  for _, ct in ipairs(self.cuts) do if ct.s*(dot(ct.n, p) - ct.d) > 1e-9 then return false end end
  return true
end
-- Teil der Erzeugenden zu u nach den Schnittebenen: v-Intervall oder nil
function R:interval(u)
  local a, b = self.v1, self.v2
  local c, r = self.c(u), self.r(u)
  for _, ct in ipairs(self.cuts) do
    local k, e = ct.s*dot(ct.n, r), ct.s*(ct.d - dot(ct.n, c))     -- k v <= e
    if abs(k) < 1e-12 then if e < -1e-9 then return nil end
    elseif k > 0 then b = math.min(b, e/k) else a = math.max(a, e/k) end
  end
  if a >= b then return nil end
  return a, b
end
function R:mesh(nu, nv)
  local F = {}
  local P = {}
  for i = 0, nu do P[i] = {} for j = 0, nv do
    P[i][j] = self:param(self.u1 + (self.u2-self.u1)*i/nu, self.v1 + (self.v2-self.v1)*j/nv) end end
  for i = 0, nu-1 do for j = 0, nv-1 do
    F[#F+1] = { P[i][j], P[i+1][j], P[i+1][j+1], P[i][j+1], i = i, j = j,
      uv = { self.u1 + (self.u2-self.u1)*i/nu, self.v1 + (self.v2-self.v1)*j/nv,
        self.u1 + (self.u2-self.u1)*(i+1)/nu, self.v1 + (self.v2-self.v1)*(j+1)/nv } }
  end end
  return F
end
-- groesster Betrag von (c', r, r')/(|c'| |r|^2 ...): 0 = abwickelbar (Torse)
function R:twist()
  local mx = 0
  for i = 1, 40 do
    local u = self.u1 + (self.u2-self.u1)*(i-0.5)/40
    local c1, r1, r = derivative(self.c, u, self.h), derivative(self.r, u, self.h), self.r(u)
    local n = norm(c1)*norm(r1)*norm(r)
    if n > 1e-14 then mx = math.max(mx, abs(dot(c1, cross(r, r1)))/n) end
  end
  return mx
end
-- Gausssche Kruemmung K = -det(c', r, r')^2 / |x_u x r|^4 (Ableitungen nach demselben Parameter)
function R:gauss(u, v)
  local c1, r1, r = derivative(self.c, u, self.h), derivative(self.r, u, self.h), self.r(u)
  local w = norm(cross(add(c1, mul(r1, v)), r))
  if w < 1e-12 then return 0 end
  return -(dot(c1, cross(r, r1)))^2/w^4
end
-- Kehlpunkt der Erzeugenden (Striktionslinie)
function R:striction(u)
  local c1, r1, r = derivative(self.c, u, self.h), derivative(self.r, u, self.h), self.r(u)
  -- r normieren: e = r/|r|, v = -(c'.e')/(e'.e')
  local n = norm(r); local e = mul(r, 1/n)
  local e1 = mul(sub(r1, mul(e, dot(r1, e))), 1/n)
  local d = dot(e1, e1)
  if d < 1e-18 then return nil end
  return -dot(c1, e1)/d/n
end
local function setvalues(name, q)
  local dev = q:twist() < 1e-5
  local T = dev and { "developable", "abwickelbar" } or { "not developable", "nicht abwickelbar" }
  H.setvalue(name, "type", T[1]); H.setvalue(name, "typ", T[2])
  H.setvalue(name, "K", fmt(q:gauss((q.u1+q.u2)/2, (q.v1+q.v2)/2)))
  return dev
end

-- Verdeckung durch das Dreiecksnetz: Dreiecke im Bild in Kaestchen einsortieren
local Occ = {}
Occ.__index = Occ
local function occluder(S, polys, opacity)
  local o = setmetatable({ opacity = opacity, tri = {}, bins = {} }, Occ)
  local x1, y1, x2, y2 = huge, huge, -huge, -huge
  local sag = 0
  for _, p in ipairs(polys) do
    local q = {}
    for i, a in ipairs(p) do
      local X, Y, Z = dot(a, S.e1), dot(a, S.e2), dot(a, S.d)
      q[i] = { X, Y, Z }
      x1, y1, x2, y2 = math.min(x1, X), math.min(y1, Y), math.max(x2, X), math.max(y2, Y)
    end
    for i = 3, #q do o.tri[#o.tri+1] = { q[1], q[i-1], q[i] } end
    if #p == 4 then sag = math.max(sag, norm(sub(mul(add(p[1], p[3]), 0.5), mul(add(p[2], p[4]), 0.5)))) end
  end
  o.n = math.max(1, math.min(120, floor(sqrt(#o.tri))))
  o.x, o.y = x1, y1
  o.w = math.max(x2-x1, y2-y1, 1e-9)/o.n*1.0001
  o.S = S
  o.tol = 0.012*math.max(x2-x1, y2-y1) + sag
  for i, t in ipairs(o.tri) do
    local function b(k, f) return floor((f(t[1][k], t[2][k], t[3][k]) - (k == 1 and o.x or o.y))/o.w) end
    for a = b(1, math.min), b(1, math.max) do for c = b(2, math.min), b(2, math.max) do
      local k = a*4096 + c
      o.bins[k] = o.bins[k] or {}; table.insert(o.bins[k], i)
    end end
  end
  return o
end
function Occ:hits(p, d, eps)
  local S = self.S
  local X, Y, Z = dot(p, S.e1), dot(p, S.e2), dot(p, S.d)
  local L = self.bins[floor((X-self.x)/self.w)*4096 + floor((Y-self.y)/self.w)]
  if not L then return false end
  for _, i in ipairs(L) do
    local a, b, c = self.tri[i][1], self.tri[i][2], self.tri[i][3]
    local D = (b[1]-a[1])*(c[2]-a[2]) - (c[1]-a[1])*(b[2]-a[2])
    if abs(D) > 1e-14 then
      local s = ((X-a[1])*(c[2]-a[2]) - (c[1]-a[1])*(Y-a[2]))/D
      local t = ((b[1]-a[1])*(Y-a[2]) - (X-a[1])*(b[2]-a[2]))/D
      if s >= -1e-9 and t >= -1e-9 and s + t <= 1 + 1e-9 then
        if a[3] + s*(b[3]-a[3]) + t*(c[3]-a[3]) - Z > self.tol then return true end
      end
    end
  end
  return false
end

local keys = { name=1, ["type"]=1, pitch=1, turns=1, radius=1, twists=1, ["height function"]=1, c=1, folds=1, distance=1,
  top=1, corners=1, curve=1, apex=1, direction=1, directrix=1, ["second directrix"]=1, ["u range"]=1, ["v range"]=1,
  scale=1, center=1, cut=1, ["cut above"]=1, mesh=1, rulings=1, ["ruling style"]=1 }

-- \ruledSurface[..]
function Scene:obj_ruled(m, args, O)
  local name = trim(m.name or "R")
  local q = make(m)
  self.named[name] = q
  local g = H.numlist(m.mesh)
  local nu, nv = floor(g[1] or 72), floor(g[2] or 12)
  local op = num(m.opacity, 1)
  local fill = self:color(m.fill or m.color or "conicblue!60!white")
  local inner = m["inner color"] and self:color(m["inner color"])
    or (q.type == "moebius" and fill or self:color("orange!45!white"))
  local mesh = H.showopt(m["mesh lines"])
  local checker = m.checker and self:color(H.strip(m.checker)) or nil
  local info = { outer = fill, inner = inner, opacity = op, checker = checker, checkerin = checker,
    mesh = mesh and self:color(mesh ~= "" and mesh or "black!45") or nil, meshwidth = num(m["mesh width"], 0.2),
    flat = bool(m.flat, false), minmax = true }
  if bool(m.surface, true) then
    local polys = {}
    for _, f in ipairs(q:mesh(nu, nv)) do
      local poly = {}
      for i = 1, 4 do                            -- zusammenfallende Ecken (Kegelspitze) weglassen
        local p, prev = f[i], poly[#poly]
        if not prev or norm(sub(p, prev)) > 1e-9 then poly[#poly+1] = p end end
      if #poly > 1 and norm(sub(poly[1], poly[#poly])) < 1e-9 then poly[#poly] = nil end
      for _, ct in ipairs(q.cuts) do if #poly >= 3 then poly = H.clip_poly(poly, ct.n, ct.d, ct.s) end end
      if #poly >= 3 then
        info.ij = f.i + f.j
        self:add_face(poly, info); polys[#polys+1] = poly end
    end
    if #polys > 0 then self.occluders[#self.occluders+1] = occluder(self, polys, op) end
  end
  local function along(f, n)
    local cur
    for i = 0, n do
      local p = f(q.u1 + (q.u2-q.u1)*i/n)
      if p then
        if not cur then cur = {} end
        cur[#cur+1] = p
      elseif cur then if #cur > 1 then self:add_curve(cur, self._st) end cur = nil end
    end
    if cur and #cur > 1 then self:add_curve(cur, self._st) end
  end
  local nr = num(m.rulings, nil)
  if nr and nr > 0 then
    local st = sty("quadric ruling", m["ruling style"] or "")
    for i = 0, nr do
      local u = q.u1 + (q.u2-q.u1)*i/nr
      local a, b = q:interval(u)
      if a then self:add_curve({ q:param(u, a), q:param(u, b) }, st) end
    end
  end
  local s = H.showopt(m.outline == nil and true or m.outline)
  if s then
    self._st = sty("quadric outline", s)
    along(function(u) local a, b = q:interval(u) return a and q:param(u, a) end, 360)
    along(function(u) local a, b = q:interval(u) return a and q:param(u, b) end, 360)
    if norm(sub(q:param(q.u1, q.v1), q:param(q.u2, q.v1))) > 1e-6 or norm(sub(q:param(q.u1, q.v2), q:param(q.u2, q.v2))) > 1e-6 then
      for _, u in ipairs({ q.u1, q.u2 }) do local a, b = q:interval(u)
        if a and norm(sub(q:param(q.u1, q.v1), q:param(q.u2, q.v2))) > 1e-6 then self:add_curve({ q:param(u, a), q:param(u, b) }, self._st) end end
    end
  end
  s = H.showopt(m["show directrix"])
  if s then
    self._st = sty("ruled directrix", s); along(function(u) return q.c(u) end, 360)
    if m["second directrix"] then along(function(u) return q:param(u, 1) end, 360) end
  end
  s = H.showopt(m.striction)
  if s then
    self._st = sty("ruled striction", s)
    along(function(u) local v = q:striction(u) return v and v >= q.v1 - 1e-6 and v <= q.v2 + 1e-6 and q:param(u, v) or nil end, 360)
  end
  setvalues(name, q)
end
-- \quadricSection{Regelflaeche}{Ebene}
function R:section(S, m, args, O)
  C.loadlib("quadrics")
  local pl = S:parse_plane(args[2] or "0,0,1,0")
  S:drawlevel(self, function(p) return dot(pl.n, p) - pl.d end, function(p) return self:passcuts(p) end, m,
    sty("quadric section", H.passthrough(O, { name=1, samples=1, mesh=1, label=1, ["label at"]=1, ["label pos"]=1 })), trim(m.name or "s"))
end
-- \ruledPoint[..]{Flaeche}{u,v}: Punkt mit Tangentialebene und Normale
function Scene:obj_ruledpoint(m, args, O)
  local q = self.named[trim(args[1])]
  if not q or not q.c then H.warn("Regelflaeche '" .. tostring(args[1]) .. "' unbekannt"); return end
  local name = trim(m.name or "P")
  local uv = H.numlist(args[2])
  local u, v = uv[1] or 0, uv[2] or 0
  local p = q:param(u, v)
  local n = unit(cross(add(derivative(q.c, u, q.h), mul(derivative(q.r, u, q.h), v)), q.r(u)))
  if m.ruling and bool(m.ruling, true) then local a, b = q:interval(u)
    if a then self:add_curve({ q:param(u, a), q:param(u, b) }, sty("ruled ruling", H.showopt(m.ruling))) end end
  if (m.plane and bool(m.plane, true)) and norm(n) > 0.5 then
    local pl = H.make_plane(n, dot(n, p))
    -- eine Seite der Ebene parallel zur Erzeugenden
    pl.u = unit(q.r(u)); pl.v = cross(pl.n, pl.u)
    self.named[name .. "-plane"] = pl
    self:add_plane(pl, { size = m.size or "2,2", fill = m.fill or "orange!45", opacity = m.opacity or "0.6", mesh = "16",
      at = string.format("(%.12g,%.12g,%.12g)", p[1], p[2], p[3]) })
  end
  if m.normal and norm(n) > 0.5 then self:add_curve({ p, add(p, mul(n, m.normal == true and 1 or num(m.normal, 1))) }, "ruled normal", { arrow = "-latex" }) end
  self:add_dot(p, "quadric dot", m.label, m["label pos"] or "above right", name)
  H.setvalue(name, "K", fmt(q:gauss(u, v)))
end

-- \ruledUnroll[..]: Abwicklung einer Torse in die Ebene
function C.cmds.unroll(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "U")
  local q = make(m)
  if not setvalues(name, q) then H.warn(name .. ": Flaeche ist nicht abwickelbar (Gaussche Kruemmung ungleich 0)"); return end
  local n = floor(num(m.samples, 720))
  local du = (q.u2 - q.u1)/n
  -- mitbewegtes Zweibein: e Richtung der Erzeugenden, b senkrecht dazu in der Tangentialebene.
  -- c' = alpha e + beta b, e' = omega b  (in der Ebene ebenso)
  local vm = (q.v1 + q.v2)/2
  local prev
  local function rates(u)
    local c1, r1, r = derivative(q.c, u, q.h), derivative(q.r, u, q.h), q.r(u)
    local l = norm(r); local e = mul(r, 1/l)
    local w = add(c1, mul(r1, vm)); w = sub(w, mul(e, dot(w, e)))
    local b = norm(w) > 1e-13 and unit(w) or prev or { 0, 0, 0 }
    if prev and dot(b, prev) < 0 then b = mul(b, -1) end
    prev = b
    return dot(c1, e), dot(c1, b), dot(r1, b)/l, l
  end
  local th = num(m.start, 90)*pi/180
  local P = { 0, 0 }
  local rows = {}
  local function row(u, l)
    local a, b = q:interval(u)
    rows[#rows+1] = { u = u, P = { P[1], P[2] }, th = th, l = norm(q.r(u)), a = a, b = b }
  end
  row(q.u1)
  for i = 1, n do
    local u = q.u1 + (i-1)*du
    local al, be, om = rates(u + du/2)
    -- ein Schritt nach der Mittelpunktregel; b liegt rechts von e
    local tm = th - om*du/2
    P = { P[1] + du*(al*math.cos(tm) + be*math.sin(tm)), P[2] + du*(al*math.sin(tm) - be*math.cos(tm)) }
    th = th - om*du
    row(u + du)
  end
  local function pt(rw, v) return { rw.P[1] + v*rw.l*math.cos(rw.th), rw.P[2] + v*rw.l*math.sin(rw.th) } end
  -- zusammenhaengende Teile (nach Schnitten)
  local parts, cur = {}, nil
  for _, rw in ipairs(rows) do
    if rw.a then if not cur then cur = {}; parts[#parts+1] = cur end cur[#cur+1] = rw else cur = nil end end
  local st = sty("ruled development", H.passthrough(O, (function() local t = { samples=1, start=1, ["base curve"]=1,
    ["net"]=1, ["ruling style"]=1 } for k in pairs(keys) do t[k] = 1 end return t end)()))
  local area, len1, len2 = 0, 0, 0
  for _, part in ipairs(parts) do if #part > 1 then
    local poly = {}
    for _, rw in ipairs(part) do poly[#poly+1] = pt(rw, rw.b) end
    for i = #part, 1, -1 do poly[#poly+1] = pt(part[i], part[i].a) end
    for i = 1, #poly do local a, b = poly[i], poly[i % #poly + 1]; area = area + (a[1]*b[2] - a[2]*b[1])/2 end
    for i = 2, #part do
      len1 = len1 + norm(sub(pt(part[i], part[i].a), pt(part[i-1], part[i-1].a)))
      len2 = len2 + norm(sub(pt(part[i], part[i].b), pt(part[i-1], part[i-1].b))) end
    H.path(st, H.simplify(poly, 0.0015), true)
  end end
  local nr = num(m.rulings, nil)
  if nr and nr > 0 then
    for i = 0, nr do local rw = rows[floor(i*n/nr + 0.5) + 1]
      if rw.a then H.line(sty("ruled development ruling", m["ruling style"] or ""), pt(rw, rw.a), pt(rw, rw.b)) end end
  end
  if m["base curve"] and bool(m["base curve"], true) then
    local L = {}
    for i, rw in ipairs(rows) do L[i] = rw.P end
    H.path(sty("ruled directrix", H.showopt(m["base curve"])), H.simplify(L, 0.0015)) end
  local f, l = rows[1], rows[#rows]
  if f.a then H.coord(name .. "-A", pt(f, f.a)); H.coord(name .. "-B", pt(f, f.b)) end
  if l.a then H.coord(name .. "-D", pt(l, l.a)); H.coord(name .. "-C", pt(l, l.b)) end
  H.coord(name .. "-O", rows[1].P)
  H.setvalue(name, "area", fmt(abs(area))); H.setvalue(name, "lower length", fmt(len1)); H.setvalue(name, "upper length", fmt(len2))
  H.setvalue(name, "angle", fmt(abs(math.deg(rows[1].th - rows[#rows].th))))
end
end
