-- hhgym-conics-quadrics.lua -- Hauptachsentransformation, Schnittkurven zweier Quadriken,
-- Tangentialebenen, Pol und Polarebene
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local sqrt, abs, huge = math.sqrt, math.abs, math.huge
return function(C, H)
local fmt, trim, bool, sty, num = H.fmt, H.trim, H.bool, H.sty, H.num
local dot, cross, add, sub, mul, norm, unit, matvec = H.dot, H.cross, H.add, H.sub, H.mul, H.norm, H.unit, H.matvec
local Scene, Quad, Plane = H.Scene, H.Quad, H.Plane

------------------------------------------------------- Hauptachsentransformation
-- Eigenwerte und -vektoren einer symmetrischen 3x3-Matrix (Jacobi)
local function eigen(M)
  local A, V = {}, { {1,0,0}, {0,1,0}, {0,0,1} }
  for i = 1, 3 do A[i] = { M[i][1], M[i][2], M[i][3] } end
  for _ = 1, 60 do
    local off = abs(A[1][2]) + abs(A[1][3]) + abs(A[2][3])
    if off < 1e-15 then break end
    for p = 1, 2 do for q = p+1, 3 do
      if abs(A[p][q]) > 1e-300 then
        local th = (A[q][q] - A[p][p])/(2*A[p][q])
        local t = (th >= 0 and 1 or -1)/(abs(th) + sqrt(th*th + 1))
        local c = 1/sqrt(t*t + 1); local s = t*c
        for k = 1, 3 do local x, y = A[k][p], A[k][q]; A[k][p], A[k][q] = c*x - s*y, s*x + c*y end
        for k = 1, 3 do local x, y = A[p][k], A[q][k]; A[p][k], A[q][k] = c*x - s*y, s*x + c*y end
        for k = 1, 3 do local x, y = V[k][p], V[k][q]; V[k][p], V[k][q] = c*x - s*y, s*x + c*y end
      end
    end end
  end
  local res = {}
  for i = 1, 3 do
    local v = { V[1][i], V[2][i], V[3][i] }
    -- Vorzeichen: groesste Komponente positiv
    local b = 1; for k = 2, 3 do if abs(v[k]) > abs(v[b]) + 1e-9 then b = k end end
    if v[b] < 0 then v = mul(v, -1) end
    res[i] = { l = A[i][i], v = v }
  end
  return res
end
H.eigen = eigen

local names = {
  ellipsoid = { "ellipsoid", "Ellipsoid" }, sphere = { "sphere", "Kugel" },
  hyperboloid = { "one-sheet hyperboloid", "einschaliges Hyperboloid" },
  hyperboloid2 = { "two-sheet hyperboloid", "zweischaliges Hyperboloid" },
  cone = { "cone", "Kegel" }, paraboloid = { "elliptic paraboloid", "elliptisches Paraboloid" },
  saddle = { "hyperbolic paraboloid", "hyperbolisches Paraboloid" },
  cylinder = { "elliptic cylinder", "elliptischer Zylinder" },
  ["hyperbolic cylinder"] = { "hyperbolic cylinder", "hyperbolischer Zylinder" },
  ["parabolic cylinder"] = { "parabolic cylinder", "parabolischer Zylinder" },
  empty = { "empty", "leer" }, point = { "point", "Punkt" }, line = { "line", "Gerade" },
  planes = { "two intersecting planes", "zwei sich schneidende Ebenen" },
  parallel = { "two parallel planes", "zwei parallele Ebenen" },
  double = { "double plane", "Doppelebene" }, plane = { "plane", "Ebene" }, all = { "whole space", "ganzer Raum" },
}
-- c = {A,B,C,D,E,F,G,H,I,J}:
-- A x^2 + B y^2 + C z^2 + D xy + E xz + F yz + G x + H y + I z + J = 0
function H.principal(c)
  for i = 1, 10 do c[i] = c[i] or 0 end
  local m = 0; for i = 1, 10 do m = math.max(m, abs(c[i])) end
  local P = { coeffs = c, opts = {}, center = { 0, 0, 0 } }
  local function done(tp, lat) P.type = tp; P.name = names[tp]; P.normal = lat; return P end
  if m == 0 then return done("all", "0=0") end
  local M = { { c[1], c[4]/2, c[5]/2 }, { c[4]/2, c[2], c[6]/2 }, { c[5]/2, c[6]/2, c[3] } }
  local n, J = { c[7]/2, c[8]/2, c[9]/2 }, c[10]
  local E = eigen(M)
  P.lambda = { E[1].l, E[2].l, E[3].l }
  table.sort(P.lambda, function(a, b) return a > b end)
  local nz, zr = {}, {}
  for _, e in ipairs(E) do if abs(e.l) > 1e-10*m then nz[#nz+1] = e else e.l = 0; zr[#zr+1] = e end end
  P.rank = #nz
  -- quadratische Ergaenzung in den Richtungen mit Eigenwert ungleich 0
  local ctr, k = { 0, 0, 0 }, J
  for _, e in ipairs(nz) do
    local b = dot(n, e.v)/e.l
    ctr = add(ctr, mul(e.v, -b)); k = k - e.l*b*b
  end
  if abs(k) < 1e-10*m then k = 0 end
  -- verbleibender linearer Anteil in den Nullrichtungen
  local rest = { 0, 0, 0 }
  for _, e in ipairs(zr) do rest = add(rest, mul(e.v, dot(n, e.v))) end
  local rl = norm(rest)
  if rl < 1e-10*m then rl = 0 end
  local function frame(x, y, z)                  -- Spalten der Drehmatrix; Rechtssystem
    if dot(cross(x, y), z) < 0 then y = mul(y, -1) end
    P.R = { { x[1], y[1], z[1] }, { x[2], y[2], z[2] }, { x[3], y[3], z[3] } }
  end
  local function setctr(p) P.center = p; P.opts.center = string.format("(%.12g,%.12g,%.12g)", p[1], p[2], p[3]) end
  local function abc(a, b, cc) P.opts.a, P.opts.b, P.opts.c = string.format("%.12g", a), string.format("%.12g", b), string.format("%.12g", cc) end
  local function sq(x) return fmt(x*x) end
  local pos, neg = {}, {}
  local function signs(f)
    for _, e in ipairs(nz) do e.m = e.l*f; if e.m > 0 then pos[#pos+1] = e else neg[#neg+1] = e end end
    local function by(a, b) return abs(a.m) < abs(b.m) end        -- lange Halbachse zuerst
    table.sort(pos, by); table.sort(neg, by)
  end
  local function r(e) return 1/sqrt(abs(e.m)) end
  local function fr(v, a) return "\\frac{" .. v .. "^2}{" .. sq(a) .. "}" end
  if #nz == 3 then
    setctr(ctr)
    if k == 0 then
      signs(1)
      if #pos == 3 or #neg == 3 then return done("point", "") end
      local two, one = pos, neg
      if #neg == 2 then two, one = neg, pos end
      frame(two[1].v, two[2].v, one[1].v)
      abc(r(two[1]), r(two[2]), r(one[1])); P.opts.type = "cone"
      return done("cone", fr("\\xi", r(two[1])) .. "+" .. fr("\\eta", r(two[2])) .. "-" .. fr("\\zeta", r(one[1])) .. "=0")
    end
    signs(-1/k)
    if #pos == 0 then return done("empty", "") end
    if #pos == 3 then
      local a, b, d = r(pos[1]), r(pos[2]), r(pos[3])
      frame(pos[1].v, pos[2].v, pos[3].v)
      if a - d < 1e-9*a then
        P.opts.radius = string.format("%.12g", a); P.opts.type = "sphere"
        P.R = { {1,0,0}, {0,1,0}, {0,0,1} }
        return done("sphere", "\\xi^2+\\eta^2+\\zeta^2=" .. sq(a)) end
      abc(a, b, d); P.opts.type = "ellipsoid"
      return done("ellipsoid", fr("\\xi", a) .. "+" .. fr("\\eta", b) .. "+" .. fr("\\zeta", d) .. "=1")
    elseif #pos == 2 then
      frame(pos[1].v, pos[2].v, neg[1].v); abc(r(pos[1]), r(pos[2]), r(neg[1])); P.opts.type = "hyperboloid"
      return done("hyperboloid", fr("\\xi", r(pos[1])) .. "+" .. fr("\\eta", r(pos[2])) .. "-" .. fr("\\zeta", r(neg[1])) .. "=1")
    end
    frame(neg[1].v, neg[2].v, pos[1].v); abc(r(neg[1]), r(neg[2]), r(pos[1])); P.opts.type = "hyperboloid2"
    return done("hyperboloid2", fr("\\zeta", r(pos[1])) .. "-" .. fr("\\xi", r(neg[1])) .. "-" .. fr("\\eta", r(neg[2])) .. "=1")
  elseif #nz == 2 then
    if rl > 0 then                                -- 2 rl z' + k + sum l y^2 = 0
      local z = mul(rest, 1/rl)
      setctr(add(ctr, mul(z, -k/(2*rl))))
      signs(-1/(2*rl))
      if #pos == 0 then z = mul(z, -1); pos, neg = neg, pos end
      if #pos == 2 then
        frame(pos[1].v, pos[2].v, z); abc(r(pos[1]), r(pos[2]), 1); P.opts.type = "paraboloid"
        return done("paraboloid", "\\zeta=" .. fr("\\xi", r(pos[1])) .. "+" .. fr("\\eta", r(pos[2])))
      end
      frame(pos[1].v, neg[1].v, z); abc(r(pos[1]), r(neg[1]), 1); P.opts.type = "saddle"
      return done("saddle", "\\zeta=" .. fr("\\xi", r(pos[1])) .. "-" .. fr("\\eta", r(neg[1])))
    end
    setctr(ctr)
    if k == 0 then
      signs(1)
      if #pos ~= 1 then return done("line", "") end
      P.planes = {}
      for i, g in ipairs({ 1, -1 }) do
        local nn = add(mul(pos[1].v, sqrt(pos[1].m)), mul(neg[1].v, g*sqrt(-neg[1].m)))
        P.planes[i] = { nn, dot(nn, ctr) } end
      return done("planes", "") end
    signs(-1/k)
    if #pos == 0 then return done("empty", "") end
    if #pos == 2 then
      frame(pos[1].v, pos[2].v, zr[1].v); abc(r(pos[1]), r(pos[2]), 1); P.opts.type = "cylinder"
      return done("cylinder", fr("\\xi", r(pos[1])) .. "+" .. fr("\\eta", r(pos[2])) .. "=1") end
    frame(pos[1].v, neg[1].v, zr[1].v); abc(r(pos[1]), r(neg[1]), 1); P.opts.type = "hyperbolic cylinder"
    return done("hyperbolic cylinder", fr("\\xi", r(pos[1])) .. "-" .. fr("\\eta", r(neg[1])) .. "=1")
  elseif #nz == 1 then
    if rl > 0 then
      local z = mul(rest, 1/rl)
      setctr(add(ctr, mul(z, -k/(2*rl))))
      signs(-1/(2*rl))
      local e = pos[1] or neg[1]
      if not pos[1] then z = mul(z, -1) end
      frame(e.v, cross(z, e.v), z); abc(r(e), 1, 1); P.opts.type = "parabolic cylinder"
      return done("parabolic cylinder", "\\zeta=" .. fr("\\xi", r(e)))
    end
    setctr(ctr)
    local v = nz[1].v
    if k == 0 then P.planes = { { v, dot(v, ctr) } }; return done("double", "") end
    if k*nz[1].l > 0 then return done("empty", "") end
    local h = sqrt(-k/nz[1].l)
    P.planes = { { v, dot(v, ctr) - h }, { v, dot(v, ctr) + h } }
    return done("parallel", "")
  end
  if rl == 0 then return done("empty", "") end
  P.planes = { { rest, -J/2 } }
  return done("plane", "")
end
-- Gleichung als Text
local vars = { "x^2", "y^2", "z^2", "xy", "xz", "yz", "x", "y", "z", "" }
local function polynomial(c)
  local t = ""
  for i = 1, 10 do
    if abs(c[i]) > 1e-9 then
      local a = abs(c[i])
      t = t .. (c[i] < 0 and "-" or (t == "" and "" or "+")) .. ((abs(a-1) < 1e-9 and i < 10) and "" or fmt(a)) .. vars[i]
    end
  end
  return (t == "" and "0" or t) .. "=0"
end
function H.principalvalues(name, P)
  H.setvalue(name, "type", P.name[1]); H.setvalue(name, "typ", P.name[2])
  H.setvalue(name, "normalform", P.normal); H.setvalue(name, "equation", polynomial(P.coeffs))
  for i = 1, 3 do
    H.setvalue(name, "lambda" .. i, fmt(P.lambda and P.lambda[i] or 0))
    H.setvalue(name, ({ "cx", "cy", "cz" })[i], fmt(P.center[i]))
    if P.R then H.setvalue(name, "axis" .. i, "(" .. fmt(P.R[1][i], 3) .. "," .. fmt(P.R[2][i], 3) .. "," .. fmt(P.R[3][i], 3) .. ")") end
  end
  H.setvalue(name, "rank", P.rank or 0)
  for _, k in ipairs({ "a", "b", "c" }) do if P.opts[k] then H.setvalue(name, k, fmt(tonumber(P.opts[k]))) end end
end
-- \quadricClassify[name=]{A,...,J}: nur Werte
function C.cmds.classify3(spec)
  local m = H.parse(spec.opts).map
  H.principalvalues(trim(m.name or "Q"), H.principal(H.numlist(spec.args[1])))
end

------------------------------------------------------- Schnittkurven
-- Kurve F = 0 auf einer parametrisierten Flaeche q (Netz mit uv): Dreiecke
-- absuchen, Kantenpunkte auf der Flaeche per Bisektion verfeinern, verketten
function H.levelcurve(q, F, nu, nv)
  local edge, segs, ends = {}, {}, {}
  local function key(p) return string.format("%.6f,%.6f,%.6f", p[1], p[2], p[3]) end
  local val = {}
  local function vertex(p, u, v)
    local k = key(p)
    if val[k] == nil then val[k] = F(p) end
    return { k = k, u = u, v = v, f = val[k] }
  end
  local function cut(a, b)
    if (a.f < 0) == (b.f < 0) then return nil end
    local k = a.k < b.k and a.k .. "|" .. b.k or b.k .. "|" .. a.k
    if not edge[k] then
      local s0, s1 = 0, 1
      local p
      for _ = 1, 26 do
        local s = (s0+s1)/2
        p = q:param(a.u + (b.u-a.u)*s, a.v + (b.v-a.v)*s)
        if (F(p) < 0) == (a.f < 0) then s0 = s else s1 = s end
      end
      edge[k] = p
    end
    return k
  end
  for _, c in ipairs(q:mesh(nu, nv)) do
    local u1, v1, u2, v2 = table.unpack(c.uv)
    local A, B, D, E = vertex(c[1], u1, v1), vertex(c[2], u2, v1), vertex(c[3], u2, v2), vertex(c[4], u1, v2)
    for _, t in ipairs({ { A, B, D }, { A, D, E } }) do
      local e = {}
      for i = 1, 3 do local k = cut(t[i], t[i % 3 + 1]); if k then e[#e+1] = k end end
      if #e == 2 and e[1] ~= e[2] then
        local n = #segs + 1
        segs[n] = e
        for i = 1, 2 do ends[e[i]] = ends[e[i]] or {}; table.insert(ends[e[i]], n) end
      end
    end
  end
  local used, res = {}, {}
  local function grow(chain, front)
    while true do
      local k = front and chain[1] or chain[#chain]
      local nx
      for _, j in ipairs(ends[k]) do if not used[j] then nx = j; break end end
      if not nx then return end
      used[nx] = true
      local o = segs[nx][1] == k and segs[nx][2] or segs[nx][1]
      if front then table.insert(chain, 1, o) else chain[#chain+1] = o end
    end
  end
  for i, s in ipairs(segs) do if not used[i] then
    used[i] = true
    local chain = { s[1], s[2] }
    grow(chain, false); grow(chain, true)
    local pts = {}
    for j, k in ipairs(chain) do pts[j] = edge[k] end
    res[#res+1] = pts
  end end
  return res
end
function Scene:surface(name)
  local q = self.named[trim(name or "")]
  if not q or not (q.param or q.kind == "plane") then H.warn("Flaeche '" .. tostring(name) .. "' unbekannt"); return nil end
  return q
end
function Scene:drawlevel(q, F, inside, m, st, name)
  local g = H.numlist(m.mesh)
  local n, len = 0, 0
  local runs = {}
  for _, pts in ipairs(H.levelcurve(q, F, math.floor(g[1] or 160), math.floor(g[2] or 80))) do
    for _, r in ipairs(H.clip_by(pts, inside)) do
      self:add_curve(r, st); n = n + 1; runs[n] = r
      for i = 2, #r do len = len + norm(sub(r[i], r[i-1])) end
    end
  end
  if n == 0 then H.warn(name .. ": keine Schnittkurve") end
  -- zusammenhaengende Teile: Zuege mit gemeinsamen Endpunkten zusammenfassen
  local root = {}
  for i = 1, n do root[i] = i end
  local function find(i) while root[i] ~= i do i = root[i] end return i end
  local parts = n
  for i = 1, n do for j = i+1, n do
    local near = false
    for _, p in ipairs({ runs[i][1], runs[i][#runs[i]] }) do for _, r in ipairs(runs[j]) do
      if norm(sub(p, r)) < 0.004*len then near = true end end end
    for _, p in ipairs({ runs[j][1], runs[j][#runs[j]] }) do for _, r in ipairs(runs[i]) do
      if norm(sub(p, r)) < 0.004*len then near = true end end end
    if near and find(i) ~= find(j) then root[find(i)] = find(j); parts = parts - 1 end
  end end
  H.setvalue(name, "components", parts); H.setvalue(name, "length", fmt(len))
end
-- \quadricIntersection[..]{Q1}{Q2}
function Scene:obj_intersection(m, args, O)
  local q1, q2 = self:surface(args[1]), self:surface(args[2])
  if not (q1 and q2) then return end
  if not q1.param or (not q2.D and q2.kind ~= "plane" and q1.D) then q1, q2 = q2, q1 end
  local name = trim(m.name or "s")
  if not q1.param or not (q2.D or q2.kind == "plane") then
    H.warn(name .. ": mindestens eine Flaeche muss eine Quadrik oder Ebene sein"); return end
  local F, inside
  if q2.kind == "plane" then
    F = function(p) return dot(q2.n, p) - q2.d end
    inside = function(p) return not q1.passcuts or q1:passcuts(p) end
  else
    F = function(p) return q2:F(q2:tolocal(p)) end
    inside = function(p) return (not q1.passcuts or q1:passcuts(p)) and q2:indomain(p, 1e-6) end
  end
  self:drawlevel(q1, F, inside, m, sty("quadric intersection", H.passthrough(O, { name=1, mesh=1 })), name)
end

------------------------------------------------------- Tangentialebene
local function planetext(n, d)
  local s = 0
  for i = 1, 3 do if abs(n[i]) > abs(s) + 1e-12 then s = n[i] end end
  local t = ""
  for i, v in ipairs({ "x", "y", "z" }) do
    local a = n[i]/s
    if abs(a) > 1e-6 then
      t = t .. (a < 0 and "-" or (t == "" and "" or "+")) .. (abs(abs(a)-1) < 1e-6 and "" or fmt(abs(a))) .. v end
  end
  return t .. "=" .. fmt(d/s)
end
-- Punkt auf der Quadrik: "u,v" (Parameter) oder "(x,y,z)" (naechster Punkt laengs der Normalen)
function Scene:surfacepoint(q, s)
  local p = H.point(s)
  if #p == 2 then return q:param(p[1], p[2]) end
  if not q.D then return p end
  for _ = 1, 50 do
    local l = q:tolocal(p)
    local g = { 2*q.D[1]*l[1], 2*q.D[2]*l[2], 2*q.D[3]*l[3] + q.g }
    local gg = dot(g, g)
    if gg < 1e-20 then break end
    local f = q:F(l)
    p = q:toworld(sub(l, mul(g, f/gg)))
    if abs(f) < 1e-14 then break end
  end
  return p
end
-- \quadricTangentPlane[size=, normal=, section, label=]{Q}{Punkt}
function Scene:obj_tangentplane(m, args, O)
  local q = self:surface(args[1]); if not q or not q.grad_world then return end
  local name = trim(m.name or "T")
  local p = self:surfacepoint(q, args[2])
  local n = q:grad_world(p)
  if norm(n) < 0.5 then H.warn(name .. ": kein regulaerer Punkt (Kegelspitze?)"); return end
  local pl = H.make_plane(n, dot(n, p))
  self.named[name] = pl
  if bool(m.plane, true) then
    local pm = {}
    for k, v in pairs(m) do pm[k] = v end
    pm.at = string.format("(%.12g,%.12g,%.12g)", p[1], p[2], p[3])
    pm.size = m.size or "2.4,2.4"; pm.fill = m.fill or "orange!45"; pm.mesh = m.mesh or "20"
    -- konvexe Flaeche: die Ebene liegt ganz davor bzw. dahinter
    if q.D and q.type ~= "hyperboloid" and q.type ~= "saddle" then
      pm.bias = (dot(n, self.d) >= 0 and 0.12 or -0.12)*math.max(q.a, q.b, q.c) end
    self:add_plane(pl, pm)
  end
  if m.section and bool(m.section, true) and q.D then
    for _, r in ipairs((self:section_curves(q, pl, 360))) do self:add_curve(r, sty("quadric section", H.showopt(m.section))) end
  end
  if m.normal then
    local len = m.normal == true and 1.2 or num(m.normal, 1.2)
    self:add_curve({ p, add(p, mul(n, len)) }, "quadric normal", { arrow = "-latex" })
    self.coords[#self.coords+1] = { name .. "-n", add(p, mul(n, len)) }
  end
  self:add_dot(p, "quadric dot", m.label, m["label pos"] or "above right", name .. "-P")
  H.setvalue(name, "equation", planetext(n, dot(n, p)))
  H.setvalue(name, "normal", "(" .. fmt(n[1]) .. "," .. fmt(n[2]) .. "," .. fmt(n[3]) .. ")")
  H.setvalue(name, "x", fmt(p[1])); H.setvalue(name, "y", fmt(p[2])); H.setvalue(name, "z", fmt(p[3]))
end

------------------------------------------------------- Pol und Polarebene
-- \quadricPolarPlane[rays=, plane=]{Q}{(x,y,z)}: Beruehrkurve des Tangentialkegels
function Scene:obj_polarplane(m, args, O)
  local q = self:surface(args[1]); if not q or not q.D then return end
  local name = trim(m.name or "polar")
  local P = H.point(args[2])
  local l = q:tolocal(P)
  local nl = { q.D[1]*l[1], q.D[2]*l[2], q.D[3]*l[3] + q.g/2 }
  if norm(nl) < 1e-12 then H.warn(name .. ": Polarebene des Mittelpunkts ist unendlich fern"); return end
  local n = matvec(q.R, nl)
  local d = -(q.g*l[3]/2 + q.k) + dot(n, q.center)
  local pl = H.make_plane(n, d)
  self.named[name] = pl
  local lines = self:section_curves(q, pl, 360)
  if bool(m.plane, true) then
    local pm = {}
    for k, v in pairs(m) do pm[k] = v end
    local c = P
    if lines[1] then c = { 0, 0, 0 }; for _, p in ipairs(lines[1]) do c = add(c, mul(p, 1/#lines[1])) end end
    pm.at = string.format("(%.12g,%.12g,%.12g)", c[1], c[2], c[3])
    pm.fill = m.fill or "teal!35"; pm.mesh = m.mesh or "20"
    self:add_plane(pl, pm)
  end
  for _, r in ipairs(lines) do self:add_curve(r, "quadric contact curve") end
  local nr = math.floor(num(m.rays, 16))
  if #lines > 0 and nr > 0 then
    local all = {}
    for _, r in ipairs(lines) do for _, p in ipairs(r) do all[#all+1] = p end end
    for i = 0, nr-1 do self:add_curve({ P, all[math.floor(i*(#all-1)/nr) + 1] }, "quadric tangent ray") end
  end
  self:add_dot(P, "conic pole", m.label, m["label pos"] or "above right", name .. "-P")
  H.setvalue(name, "equation", planetext(n, d))
end
end
