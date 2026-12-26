-- hhgym-hyperbolic.lua -- Rechenkern fuer hhgym-hyperbolic (hyperbolische Geometrie mit TikZ)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Wird von hhgym-hyperbolic.sty aufgerufen: unter LuaLaTeX per dofile, unter
-- pdfLaTeX per "texlua" (-shell-escape). Das Ergebnis ist eine .tex-Datei mit
-- fertigem TikZ-Code (Cache mit MD5-Pruefung).
--
-- Intern liegt jeder Punkt als komplexe Zahl p im Poincare-Kreisscheibenmodell
-- vor (|p| < 1, Fernpunkte |p| = 1). Isometrien sind Moebius-Abbildungen der
-- Kreisscheibe (ggf. mit Konjugation). Fuer Schnitte wird das
-- Hyperboloid-Modell (Minkowski-Raum) benutzt. Gezeichnet wird in einem von
-- sechs Modellen: poincare, klein, halfplane, band, hyperboloid, hemisphere.
-- Bibliotheken (hhgym-hyperbolic-<name>.lua) ergaenzen weitere Befehle.

local H = {}
H.version = "0.2"

local sin, cos, sqrt, abs, exp, log = math.sin, math.cos, math.sqrt, math.abs, math.exp, math.log
local floor, ceil, max, min, pi = math.floor, math.ceil, math.max, math.min, math.pi
local rad, deg = pi / 180, 180 / pi
local function atan2(y, x) return math.atan(y, x) end
local function clamp(x) if x > 1 then return 1 elseif x < -1 then return -1 end return x end
local function sinh(x) return (exp(x) - exp(-x)) / 2 end
local function cosh(x) return (exp(x) + exp(-x)) / 2 end
local function tanh(x) local e = exp(2 * x); if e == math.huge then return 1 end return (e - 1) / (e + 1) end
local function asinh(x) return log(x + sqrt(x * x + 1)) end
local function acosh(x) if x < 1 then x = 1 end return log(x + sqrt(x * x - 1)) end
local function atanh(x)
  if x >= 1 then return math.huge elseif x <= -1 then return -math.huge end
  return 0.5 * log((1 + x) / (1 - x))
end
local INF = math.huge

-- ---------------------------------------------------------------- komplexe Zahlen
local K = require("hhgym-base")
local Pl = require("hhgym-base-place")
local Z = require("hhgym-base-complex")
local Vec = require("hhgym-base-vec")
local View = require("hhgym-base-view")
local C, cadd, csub, cmul, cdiv = Z.new, Z.add, Z.sub, Z.mul, Z.div
local cconj, cscale, cabs2, cabs, carg, cexpi = Z.conj, Z.scale, Z.abs2, Z.abs, Z.arg, Z.expi
local ONE, ZERO = C(1, 0), C(0, 0)

-- ---------------------------------------------------------------- Modelle
local function isideal(p) return cabs2(p) > 1 - 1e-12 end
local function d2k(p) local s = 1 + cabs2(p); return { 2 * p[1] / s, 2 * p[2] / s } end
local function k2d(k) local s = 1 + sqrt(max(0, 1 - cabs2(k))); return { k[1] / s, k[2] / s } end
local function d2h(p) -- Hyperboloid (x,y,t), nur innen
  local r2 = cabs2(p)
  local s = 1 - r2
  if s <= 1e-14 then return { p[1], p[2], 1 } end -- Fernpunkt: lichtartig
  return { 2 * p[1] / s, 2 * p[2] / s, (1 + r2) / s }
end
local function h2d(v) -- beliebiger zeit- oder lichtartiger Vektor mit t > 0
  if v[3] < 0 then v = { -v[1], -v[2], -v[3] } end
  local k = { v[1] / v[3], v[2] / v[3] }
  local r2 = cabs2(k)
  if r2 > 1 then local r = sqrt(r2); k = { k[1] / r, k[2] / r } end
  return k2d(k)
end
local I = C(0, 1)
local function d2u(p) -- Cayley: Kreisscheibe -> obere Halbebene
  return cdiv(cmul(I, cadd(ONE, p)), csub(ONE, p))
end
local function u2d(w) return cdiv(csub(w, I), cadd(w, I)) end
local function d2b(p) -- Kreisscheibe -> Streifen |y| < pi/2: s = ln((1+z)/(1-z))
  local a, b = cadd(ONE, p), csub(ONE, p)
  return { 0.5 * log(max(cabs2(a), 1e-300) / max(cabs2(b), 1e-300)), carg(cmul(a, cconj(b))) }
end
local function b2d_(s) local w = Z.exp(s); return cdiv(csub(w, ONE), cadd(w, ONE)) end
local function b2d(s) -- z = tanh(s/2)
  if s[1] > 0 then return cscale(-1, b2d_({ -s[1], -s[2] })) end
  return b2d_(s)
end

-- Minkowski-Raum
local function mdot(a, b) return a[1] * b[1] + a[2] * b[2] - a[3] * b[3] end
local cross, vdot, vlin = Vec.cross, Vec.dot, Vec.lin
local function J(a) return { a[1], a[2], -a[3] } end

-- ---------------------------------------------------------------- Isometrien
-- g = { a, b, c, d, conj }: z -> (a w + b)/(c w + d), w = conj and z-quer or z
local function mob(a, b, c, d, cj) return { a, b, c, d, cj or false } end
local function apply(g, z)
  local w = g[5] and cconj(z) or z
  local num = cadd(cmul(g[1], w), g[2])
  local den = cadd(cmul(g[3], w), g[4])
  if cabs2(den) < 1e-300 then return { 1e30, 0 } end
  return cdiv(num, den)
end
local function compose(g, h) -- g nach h
  local a, b, c, d = h[1], h[2], h[3], h[4]
  if g[5] then a, b, c, d = cconj(a), cconj(b), cconj(c), cconj(d) end
  return mob(cadd(cmul(g[1], a), cmul(g[2], c)), cadd(cmul(g[1], b), cmul(g[2], d)),
    cadd(cmul(g[3], a), cmul(g[4], c)), cadd(cmul(g[3], b), cmul(g[4], d)), g[5] ~= h[5])
end
local IDENT = mob(ONE, ZERO, ZERO, ONE)
local function T(a) return mob(ONE, cscale(-1, a), cscale(-1, cconj(a)), ONE) end      -- a -> 0
local function Tinv(a) return mob(ONE, a, cconj(a), ONE) end                          -- 0 -> a
local function rot(t) return mob(cexpi(t), ZERO, ZERO, ONE) end
local function rotation(c, t) return compose(Tinv(c), compose(rot(t), T(c))) end
local function inverse(g)
  -- Moebius-Teil invertieren; bei Konjugation: g(z) = M(zq) -> g^-1(w) = (M^-1(w))q
  local a, b, c, d = g[1], g[2], g[3], g[4]
  local m = mob(d, cscale(-1, b), cscale(-1, c), a)
  if g[5] then return compose(mob(ONE, ZERO, ZERO, ONE, true), m) end
  return m
end

-- ---------------------------------------------------------------- Grundaufgaben
local function dist(a, b)
  if isideal(a) or isideal(b) then
    if cabs2(csub(a, b)) < 1e-18 then return 0 end
    return INF
  end
  return 2 * atanh(min(1, cabs(apply(T(a), b))))
end
-- Klein-Gerade durch a, b -> Fernpunkte u, v (u auf Seite von a)
local function ends(a, b)
  local ka, kb = d2k(a), d2k(b)
  local d = csub(kb, ka)
  local A = cabs2(d)
  if A < 1e-24 then return nil end
  local B = 2 * (ka[1] * d[1] + ka[2] * d[2])
  local Cc = cabs2(ka) - 1
  local disc = max(0, B * B - 4 * A * Cc)
  local s = sqrt(disc)
  local t1, t2 = (-B - s) / (2 * A), (-B + s) / (2 * A)
  local u = cadd(ka, cscale(t1, d))
  local v = cadd(ka, cscale(t2, d))
  return k2d(u), k2d(v), t1, t2
end
-- innerer Punkt einer Geraden mit Fernpunkten u, v
local function linemid(u, v) return k2d(cscale(0.5, cadd(d2k(u), d2k(v)))) end
-- Spiegelung an der Geraden durch a, b
local function reflection(a, b)
  local u, v = ends(a, b)
  if not u then return nil end
  local m = linemid(u, v)
  local th = carg(apply(T(m), v))
  local r = mob(cexpi(2 * th), ZERO, ZERO, ONE, true)
  return compose(Tinv(m), compose(r, T(m)))
end
local function midpoint(a, b)
  local bb = apply(T(a), b)
  local r = cabs(bb)
  if r < 1e-15 then return a end
  local d = 2 * atanh(min(r, 1 - 1e-16))
  local m = cscale(tanh(d / 4) / r, bb)
  return apply(Tinv(a), m)
end
local function onsegment(a, b, t)
  local bb = apply(T(a), b)
  local r = cabs(bb)
  if r < 1e-15 then return a end
  local d = 2 * atanh(min(r, 1 - 1e-16))
  return apply(Tinv(a), cscale(tanh(t * d / 2) / r, bb))
end
local function translation(p, q, d) -- entlang der Geraden pq um d (Richtung p->q)
  local u, v = ends(p, q)
  local m = linemid(u, v)
  local th = carg(apply(T(m), v))
  local t = tanh(d / 2)
  local tr = mob(ONE, C(t), C(t), ONE)
  local R, Ri = rot(th), rot(-th)
  return compose(Tinv(m), compose(R, compose(tr, compose(Ri, T(m)))))
end
-- Winkel bei b zwischen a und c (Grad, 0..180)
local function vangle(a, b, c)
  if isideal(b) then return 0 end
  local g = T(b)
  local x, y = apply(g, a), apply(g, c)
  if cabs2(x) < 1e-30 or cabs2(y) < 1e-30 then return 0 end
  local w = abs(carg(x) - carg(y)) * deg
  if w > 180 then w = 360 - w end
  return w
end
local function sangle(a, b, c) -- orientierter Winkel von Richtung ba nach bc (Grad, -180..180)
  local g = T(b)
  local w = (carg(apply(g, c)) - carg(apply(g, a))) * deg
  w = (w + 180) % 360 - 180
  return w
end
-- Hyperboloid-Vektor eines Punktes (Fernpunkt: lichtartig)
local function hv(p) return d2h(p) end
-- Schnitt der Hyperboloidschale mit zwei Ebenen a1.x = b1, a2.x = b2 (euklidisch)
local function planes(a1, b1, a2, b2)
  local d = cross(a1, a2)
  local dd = vdot(d, d)
  if dd < 1e-24 then return {} end
  local a11, a22, a12 = vdot(a1, a1), vdot(a2, a2), vdot(a1, a2)
  local den = a11 * a22 - a12 * a12
  local x0 = vlin((b1 * a22 - b2 * a12) / den, a1, (b2 * a11 - b1 * a12) / den, a2)
  local A, B, Cc = mdot(d, d), 2 * mdot(x0, d), mdot(x0, x0) + 1
  local res = {}
  if abs(A) < 1e-14 then
    if abs(B) > 1e-14 then res[1] = -Cc / B end
  else
    local disc = B * B - 4 * A * Cc
    if disc >= -1e-12 then
      local s = sqrt(max(0, disc))
      res[1], res[2] = (-B - s) / (2 * A), (-B + s) / (2 * A)
    end
  end
  local out = {}
  for _, s in ipairs(res) do
    local x = vlin(1, x0, s, d)
    if x[3] > 0 then out[#out + 1] = h2d(x) end
  end
  return out
end
-- Ebenen: Gerade (durch a, b) -> Normalenvektor, rechte Seite 0
local function lineplane(a, b) return cross(hv(a), hv(b)), 0 end
-- Kreis um c mit Radius r: <x, c> = -cosh r  ->  (J c).x = -cosh r
local function circleplane(c, r) return J(hv(c)), -cosh(r) end
-- Horozyklus um Fernpunkt xi durch p: <x, xi> = <p, xi>
local function horoplane(xi, p) local n = hv(xi); return J(n), mdot(hv(p), n) end

-- ---------------------------------------------------------------- Zahlen
-- Ausdruecke werden in Lua ausgewertet, Winkelfunktionen in Grad.
local numenv = K.mathenv("deg", { sinh = sinh, cosh = cosh, tanh = tanh,
  asinh = asinh, acosh = acosh, atanh = atanh, inf = INF, infinity = INF })
local function num(s)
  if type(s) == "number" then return s end
  if s == nil or s == "" then return nil end
  local v, err = K.eval(s, numenv)
  if v == nil then error("hhgym-hyperbolic: " .. err) end
  return v
end
H.num = num

local function fmt(v)
  if v ~= v then v = 0 end
  if v > 1e4 then v = 1e4 elseif v < -1e4 then v = -1e4 end
  return K.fmt(v)
end
local warn = K.warner("hhgym-hyperbolic")

-- ---------------------------------------------------------------- Ansicht
-- V.map(p, on) -> x, y (cm) oder nil. Raeumliche Modelle (V.is3d): hyperboloid
-- (Schale t = sqrt(1+x^2+y^2) bis t = height) und hemisphere (Halbkugel ueber
-- der Kreisscheibe); "on" nennt dort eine Modellebene statt der Schale.
local BIG = 40
local function plane2d(V, P)
  V.unit = num(P.unit) or 1
  V.xmin, V.xmax = num(P.xmin) or -4, num(P.xmax) or 4
end
local function newview(P)
  local V = { model = P.model or "poincare" }
  V.R = num(P.radius) or 3
  V.unit = num(P.unit) or 1
  if V.model == "halfplane" then
    plane2d(V, P)
    V.ymax = num(P.ymax) or 4
    V.box = { V.xmin * V.unit, 0, V.xmax * V.unit, V.ymax * V.unit }
    function V.map(p)
      if cabs2(csub(p, ONE)) < 1e-20 then return nil end
      local w = d2u(p)
      if not w then return nil end
      return w[1] * V.unit, w[2] * V.unit
    end
    -- Bild des Fernpunkts unendlich neben dem Randpunkt (x, y) einer Flaeche
    function V.infinity(_, x) return x, (V.ymax + BIG) * V.unit end
  elseif V.model == "band" then
    plane2d(V, P)
    V.box = { V.xmin * V.unit, -pi / 2 * V.unit, V.xmax * V.unit, pi / 2 * V.unit }
    function V.map(p)
      if abs(p[1]) > 0.5 and min(cabs2(csub(p, ONE)), cabs2(cadd(p, ONE))) < 1e-20 then return nil end
      local s = d2b(p)
      return s[1] * V.unit, s[2] * V.unit
    end
    function V.infinity(p, _, y) return (p[1] > 0 and V.xmax + BIG or V.xmin - BIG) * V.unit, y end
  elseif V.model == "klein" then
    function V.map(p) local k = d2k(p); return V.R * k[1], V.R * k[2] end
  elseif V.model == "hyperboloid" or V.model == "hemisphere" then
    local hyp = V.model == "hyperboloid"
    local az, el = num(P.view[1]) or -60, num(P.view[2]) or 20
    V.is3d = true
    V.R = num(P.radius) or (hyp and 1.2 or 2.4)
    V.v, V.r, V.u = View.frame(az, el)
    function V.proj3(x) return V.R * vdot(x, V.r), V.R * vdot(x, V.u) end
    function V.onshell(on) return on == nil or on == V.model or on == "shell" end
    if hyp then
      V.tmax = max(num(P.height) or 3, 1.2)
      V.rmax = sqrt((V.tmax - 1) / (V.tmax + 1)) -- Scheibenradius, der t = tmax entspricht
      V.top = V.tmax
    else V.top = 1 end
    -- Modellebenen: Hoehe der waagerechten Ebenen, halfplane: Ebene x = -1
    V.planeh = { klein = hyp and 1 or num(P.kleinheight) or 0, poincare = 0 }
    V.hpw, V.hph = num(P.hpwidth) or 3, num(P.hpheight) or 3
    function V.lift(p, on)
      if on == "klein" then local k = d2k(p); return { k[1], k[2], V.planeh.klein }
      elseif on == "poincare" then return { p[1], p[2], 0 }
      elseif on == "halfplane" then
        if cabs2(csub(p, ONE)) < 1e-20 then return { -1, 0, 1e6 } end
        local w = d2u(p)
        return { -1, -2 * w[1], 2 * w[2] }
      end
      if hyp then return d2h(p) end
      local s = 1 + cabs2(p)
      return { 2 * p[1] / s, 2 * p[2] / s, (2 - s) / s }
    end
    function V.map(p, on)
      if hyp and V.onshell(on) and cabs2(p) > V.rmax * V.rmax * (1 + 1e-9) then return nil end
      local Q = V.lift(p, on)
      if on == "halfplane" and (abs(Q[2]) > V.hpw + 1e-9 or Q[3] > V.hph + 1e-9) then return nil end
      return V.proj3(Q)
    end
    -- Verdeckung: Rang des hintersten Gegenstands, der den Punkt Q verdeckt
    -- (0 = sichtbar). V.occluders: von hinten nach vorn sortiert.
    local v = V.v
    local function form(a, b) return a[1] * b[1] + a[2] * b[2] + (hyp and -1 or 1) * a[3] * b[3] end
    local vv = form(v, v)
    -- Aussenseite der Schale dem Betrachter zugewandt?
    function V.facing(X) return form(X, v) >= 0 end
    local function shellok(Q, s)
      if s <= 1e-9 then return false end
      local z = Q[3] + s * v[3]
      if hyp then return z > 0 and z <= V.tmax end
      return z >= -1e-12
    end
    local function shellhit(Q, own)
      local b = form(Q, v)
      if own then -- Punkt auf der Schale: nur der zweite Schnittpunkt
        if V.facing(Q) then return false end
        return abs(vv) > 1e-12 and shellok(Q, -2 * b / vv)
      end
      local c = form(Q, Q) + (hyp and 1 or -1)
      if abs(vv) < 1e-12 then return abs(b) > 1e-12 and shellok(Q, -c / (2 * b)) end
      local disc = b * b - vv * c
      if disc <= 1e-12 then return false end
      local s = sqrt(disc)
      return shellok(Q, (-b - s) / vv) or shellok(Q, (-b + s) / vv)
    end
    local function planehit(which, Q)
      if which == "halfplane" then
        if abs(v[1]) < 1e-9 then return false end
        local s = (-1 - Q[1]) / v[1]
        if s <= 1e-9 then return false end
        local y, z = Q[2] + s * v[2], Q[3] + s * v[3]
        return abs(y) <= V.hpw and z >= 0 and z <= V.hph
      end
      if abs(v[3]) < 1e-9 then return false end
      local s = (V.planeh[which] - Q[3]) / v[3]
      if s <= 1e-9 then return false end
      local x, y = Q[1] + s * v[1], Q[2] + s * v[2]
      return x * x + y * y < 1 - 1e-9
    end
    function V.setoccluders(planes)
      local L = { "poincare", "klein" }
      if V.planeh.klein < V.planeh.poincare then L = { "klein", "poincare" } end
      local list = {}
      for _, w in ipairs(L) do if planes[w] then list[#list + 1] = w end end
      list[#list + 1] = "shell"
      if v[3] < 0 then
        local rev = {}
        for i = #list, 1, -1 do rev[#rev + 1] = list[i] end
        list = rev
      end
      if planes.halfplane then
        if v[1] > 0 then table.insert(list, 1, "halfplane") else list[#list + 1] = "halfplane" end
      end
      V.occluders, V.rank = list, {}
      for i, w in ipairs(list) do V.rank[w] = i end
    end
    function V.occ(Q, own)
      for i, w in ipairs(V.occluders) do
        if w == "shell" then if shellhit(Q, own) then return i end
        elseif planehit(w, Q) then return i end
      end
      return 0
    end
    function V.occplanes(Q) -- nur die Ebenen (Umriss der Schale)
      for i, w in ipairs(V.occluders) do if w ~= "shell" and planehit(w, Q) then return i end end
      return 0
    end
    function V.occp(p, on) return V.occ(V.lift(p, on), V.onshell(on)) end
    -- Rang der Ebene bzw. Schale, auf der gezeichnet wird
    function V.rankof(on) return V.rank[V.onshell(on) and "shell" or on] end
    V.setoccluders({})
    -- Oeffnung der Schale (Randkreis) als Punktliste
    function V.rim(n)
      local rho = hyp and sqrt(V.tmax ^ 2 - 1) or 1
      local h = hyp and V.tmax or 0
      local t = {}
      for j = 0, n - 1 do
        local ph = 2 * pi * j / n
        t[#t + 1] = { rho * cos(ph), rho * sin(ph), h }
      end
      return t
    end
    -- durch die Oeffnung sieht man die Innenseite
    V.inside = hyp and v[3] > 1e-6 or (not hyp and v[3] < -1e-6)
    -- Punkt der Schale in Richtung X (Ebenen durch den Ursprung bleiben Ebenen)
    function V.topoint(X)
      if hyp then return h2d(X) end
      local s = 1 / sqrt(form(X, X))
      return { s * X[1] / (1 + s * X[3]), s * X[2] / (1 + s * X[3]) }
    end
  else
    V.model = "poincare"
    function V.map(p) return V.R * p[1], V.R * p[2] end
  end
  if not V.onshell then function V.onshell() return false end end
  return V
end

-- ---------------------------------------------------------------- Ausgabe
local Out = {}
Out.__index = Out
local LAYERS = { "plane0", "plane1", "back", "boundary", "fill", "front", "dots", "labels", "top" }
-- raeumlich: je Gegenstand (von hinten nach vorn) erst was er verdeckt (u), dann
-- er selbst (p), dann die Fuellungen auf ihm (a)
local function layers3d(n)
  local L = { "plane0", "back" }
  for i = 1, n do
    for _, s in ipairs({ "u" .. i .. "fill", "u" .. i, "u" .. i .. "dots", "p" .. i, "a" .. i }) do L[#L + 1] = s end
  end
  for _, s in ipairs({ "boundary", "fill", "front", "dots", "labels", "top" }) do L[#L + 1] = s end
  return L
end
local function newout(V)
  return setmetatable({ V = V, layers = {}, coords = {}, obst = {}, placed = {}, defs = {} }, Out)
end
function Out:add(layer, s)
  local L = self.layers[layer]
  if not L then L = {}; self.layers[layer] = L end
  L[#L + 1] = s
end
local function st(n, extra)
  local s = n and ("hyp@s" .. n) or ""
  if extra then s = (s ~= "" and (s .. ",") or "") .. extra end
  return s
end
function Out:obstacle(x, y, w) self.obst[#self.obst + 1] = { x, y, w } end
local function path(b, xk, yk)
  local t = {}
  for i, q in ipairs(b) do t[i] = "(" .. fmt(q[xk or "x"]) .. "," .. fmt(q[yk or "y"]) .. ")" end
  return table.concat(t, "--")
end

-- adaptive Abtastung einer Kurve f: [t0,t1] -> Scheibenpunkt
-- liefert Liste { {p=, x=, y=} } (x,y = nil, falls nicht abbildbar)
local function evalpt(V, f, t, on)
  local p = f(t)
  local x, y = V.map(p, on)
  return { p = p, x = x, y = y, t = t }
end
function Out:sample(f, t0, t1, o)
  o = o or {}
  local V = self.V
  local on = o.on
  local tol = o.tol or 0.012
  local maxlen = o.maxlen or 0.25
  local maxdepth = o.maxdepth or 13
  local n0 = o.n or 8
  if self.coarse then n0, tol, maxlen = min(o.n or 2, 6), max(tol, 0.015), 0.6 end
  local box = V.box
  local function outside(a, b)
    if not box then return false end
    if not (a.x and b.x) then return false end
    return (a.x < box[1] and b.x < box[1]) or (a.x > box[3] and b.x > box[3]) or
      (a.y > box[4] + 2 and b.y > box[4] + 2) or (a.y < box[2] and b.y < box[2])
  end
  local res = {}
  local function rec(a, b, depth)
    local m = evalpt(V, f, (a.t + b.t) / 2, on)
    local split = false
    if depth < maxdepth or (depth < 30 and box and (a.x ~= nil) ~= (b.x ~= nil)) then
      if not (a.x and b.x and m.x) then
        split = (a.x ~= nil) ~= (b.x ~= nil) or (m.x ~= nil)
      elseif not (outside(a, m) and outside(m, b)) then
        local dx, dy = b.x - a.x, b.y - a.y
        local L = sqrt(dx * dx + dy * dy)
        local sx, sy = m.x - (a.x + b.x) / 2, m.y - (a.y + b.y) / 2
        if L > maxlen or sqrt(sx * sx + sy * sy) > tol then split = true end
      end
    end
    if split then
      rec(a, m, depth + 1); rec(m, b, depth + 1)
    else
      res[#res + 1] = b
    end
  end
  local prev = evalpt(V, f, t0, on)
  res[1] = prev
  for i = 1, n0 do
    local cur = evalpt(V, f, t0 + (t1 - t0) * i / n0, on)
    rec(prev, cur, 0)
    prev = cur
  end
  return res
end

-- Polylinie an Rechteck abschneiden (Liang-Barsky) -> Liste von Laeufen
local function cliprect(pts, box)
  local runs, cur = {}, nil
  local function flush() if cur and #cur > 1 then runs[#runs + 1] = cur end cur = nil end
  for i = 1, #pts - 1 do
    local a, b = pts[i], pts[i + 1]
    if a.x and b.x then
      local x0, y0, x1, y1 = a.x, a.y, b.x, b.y
      local dx, dy = x1 - x0, y1 - y0
      local u0, u1 = 0, 1
      local ok = true
      for _, e in ipairs({ { -dx, x0 - box[1] }, { dx, box[3] - x0 }, { -dy, y0 - box[2] }, { dy, box[4] - y0 } }) do
        local pp, q = e[1], e[2]
        if abs(pp) < 1e-15 then
          if q < 0 then ok = false break end
        else
          local r = q / pp
          if pp < 0 then if r > u1 then ok = false break elseif r > u0 then u0 = r end
          else if r < u0 then ok = false break elseif r < u1 then u1 = r end end
        end
      end
      if ok then
        local p0 = { x = x0 + u0 * dx, y = y0 + u0 * dy, p = a.p }
        local p1 = { x = x0 + u1 * dx, y = y0 + u1 * dy, p = b.p }
        if not cur then cur = { p0 } end
        cur[#cur + 1] = p1
        if u1 < 1 then flush() end
      else flush() end
    else flush() end
  end
  flush()
  return runs
end
-- Laeufe ohne Clipping (nicht abbildbare Punkte trennen)
local function splitnil(pts)
  local runs, cur = {}, nil
  for _, q in ipairs(pts) do
    if q.x then cur = cur or {}; cur[#cur + 1] = q
    else if cur and #cur > 1 then runs[#runs + 1] = cur end cur = nil end
  end
  if cur and #cur > 1 then runs[#runs + 1] = cur end
  return runs
end

-- Lauf an den Stellen teilen, an denen sich der Rang der Verdeckung aendert;
-- point(t) liefert den Abtastpunkt, occ(q) seinen Rang
local function splitrank(run, point, occ)
  local pieces, cur, ch = {}, nil, nil
  local prev
  for _, q in ipairs(run) do
    local h = occ(q)
    if not cur then cur, ch = { q }, h
    elseif h == ch then cur[#cur + 1] = q
    else
      local lo, hi = prev.t, q.t
      local ql, qh = prev, q
      for _ = 1, 24 do
        local m = point((lo + hi) / 2)
        if not m.x then break end
        if occ(m) == ch then lo, ql = m.t, m else hi, qh = m.t, m end
      end
      cur[#cur + 1] = ql
      pieces[#pieces + 1] = { rank = ch, pts = cur }
      cur, ch = { qh }, h
      if qh ~= q then cur[2] = q end
    end
    prev = q
  end
  if cur then pieces[#pieces + 1] = { rank = ch, pts = cur } end
  -- winzige Stuecke (Rundung an Umriss und Rand) dem Nachbarn zuschlagen
  local res = {}
  for _, pc in ipairs(pieces) do
    local len = 0
    for i = 2, #pc.pts do
      len = len + abs(pc.pts[i].x - pc.pts[i - 1].x) + abs(pc.pts[i].y - pc.pts[i - 1].y)
    end
    local last = res[#res]
    if last and (len < 0.01 or last.rank == pc.rank) then
      for i = 1, #pc.pts do last.pts[#last.pts + 1] = pc.pts[i] end
    elseif #pc.pts > 0 then res[#res + 1] = pc end
  end
  return res
end
-- Stuecke ausgeben; o wie bei Out:curve
function Out:pieces(pieces, o, closed)
  for _, pc in ipairs(pieces) do
    local hidden = pc.rank > 0
    if #pc.pts > 1 and not (hidden and o.back == false) then
      for i, q in ipairs(pc.pts) do
        if i % 2 == 1 then self:obstacle(q.x, q.y, (hidden and 0.25 or 1) * (o.weight or 1)) end
      end
      local stl = o.base and (o.base .. "," .. st(o.style)) or st(o.style)
      if hidden then stl = stl .. ",hyp back" end
      self:add(hidden and ("u" .. pc.rank) or o.layer or "front",
        "\\draw[" .. stl .. "] " .. path(pc.pts) .. (closed and #pieces == 1 and "--cycle" or "") ..
        ((o.node and pc == pieces[#pieces]) and (" " .. o.node) or "") .. ";")
    end
  end
end
-- Raumkurve F: [0,1] -> {x,y,z} mit Verdeckung; o.n Schritte, o.own: auf der Schale
function Out:curve3(F, o)
  local V = self.V
  local function point(t)
    local Q = F(t)
    local x, y = V.proj3(Q)
    return { t = t, x = x, y = y, Q = Q }
  end
  local run = {}
  local n = o.n or 60
  for i = 0, n do run[#run + 1] = point(i / n) end
  local pcs = splitrank(run, point, function(q)
    if o.occ == false then return V.occplanes(q.Q) end
    return V.occ(q.Q, o.own)
  end)
  if o.straight then -- gerade Strecken: nur Anfang und Ende jedes Stuecks
    for _, pc in ipairs(pcs) do pc.pts = { pc.pts[1], pc.pts[#pc.pts] } end
  end
  self:pieces(pcs, o)
end

-- Kurve zeichnen; o = { style=, layer=, back=, weight=, on=, closed= }
function Out:curve(f, t0, t1, o)
  local V = self.V
  local pts = self:sample(f, t0, t1, o)
  local runs
  if V.box then runs = cliprect(pts, V.box)
  elseif V.is3d then
    -- nicht abbildbare Teile abschneiden: Randpunkte durch Bisektion
    local function edge(good, bad)
      local lo, hi = good, bad
      for _ = 1, 30 do
        local mid = (lo + hi) / 2
        if V.map(f(mid), o.on) then lo = mid else hi = mid end
      end
      return evalpt(V, f, lo, o.on)
    end
    runs = {}
    local cur
    for i, q in ipairs(pts) do
      if q.x then
        if not cur then cur = {}; if i > 1 then cur[1] = edge(q.t, pts[i - 1].t) end end
        cur[#cur + 1] = q
      elseif cur then
        cur[#cur + 1] = edge(pts[i - 1].t, q.t)
        if #cur > 1 then runs[#runs + 1] = cur end
        cur = nil
      end
    end
    if cur and #cur > 1 then runs[#runs + 1] = cur end
  else runs = splitnil(pts) end
  local closed = o.closed and #runs == 1 and #runs[1] == #pts
  for _, run in ipairs(runs) do
    if V.is3d then
      self:pieces(splitrank(run, function(t) return evalpt(V, f, t, o.on) end,
        function(q) return V.occp(q.p, o.on) end), o, closed)
    else self:pieces({ { rank = 0, pts = run } }, o, closed) end
  end
end

-- Flaeche: geschlossener Rand aus Scheibenpunkten (fertig abgetastet)
local function clippoly(poly, inside, inter)
  -- Sutherland-Hodgman gegen eine konvexe Kante
  local res = {}
  local n = #poly
  for i = 1, n do
    local a, b = poly[i], poly[i % n + 1]
    local ia, ib = inside(a), inside(b)
    if ia then res[#res + 1] = a end
    if ia ~= ib then res[#res + 1] = inter(a, b) end
  end
  return res
end
-- Teil eines Rings (Scheibenpunkte) mit side(X) >= 0; side ist linear in den
-- Schalenkoordinaten X, neue Kanten folgen der Ebene durch den Ursprung
local function halfring(V, ring, side)
  local res, first = {}, nil
  local n = #ring
  local out -- Austrittspunkt, von dem aus die neue Kante weiterlaeuft
  local function arc(A, B)
    for k = 1, 7 do
      local t = k / 8
      local X = vlin(1 - t, A, t, B)
      if vdot(X, X) > 1e-9 then res[#res + 1] = V.topoint(X) end
    end
  end
  for i = 1, n do
    local a, b = ring[i], ring[i % n + 1]
    local A, B = V.lift(a), V.lift(b)
    local fa, fb = side(A), side(B)
    if fa >= 0 then res[#res + 1] = a end
    if (fa >= 0) ~= (fb >= 0) then
      local X = vlin(fb / (fb - fa), A, -fa / (fb - fa), B)
      local p = V.topoint(X)
      X = V.lift(p)
      if fa >= 0 then res[#res + 1] = p; out = X
      else
        if out then arc(out, X) else first = X end
        res[#res + 1] = p; out = nil
      end
    end
  end
  if out and first then arc(out, first) end
  return res
end
-- Fuellung auf der Schale: Aussenseite, durch die Oeffnung sichtbare und
-- verdeckte Innenseite getrennt
function Out:fillshell(dp, style, o)
  local V = self.V
  local r = V.rankof(nil)
  local sgn = V.model == "hyperboloid" and -1 or 1
  local function side(X) return X[1] * V.v[1] + X[2] * V.v[2] + sgn * X[3] * V.v[3] end
  local function image(ring)
    local t = {}
    for _, p in ipairs(ring) do local x, y = V.proj3(V.lift(p)); t[#t + 1] = { x = x, y = y } end
    return path(t) .. "--cycle"
  end
  local front, inner = dp, {}
  local nin = 0
  for _, p in ipairs(dp) do if side(V.lift(p)) < 0 then nin = nin + 1 end end
  if nin == #dp then front, inner = {}, dp
  elseif nin > 0 then
    front = halfring(V, dp, side)
    inner = halfring(V, dp, function(X) return -side(X) end)
  end
  if #front > 2 then self:add(o.layer or ("a" .. r), "\\fill[" .. st(style) .. "] " .. image(front) .. ";") end
  if #inner > 2 then
    local vis = 0
    if V.inside then
      for _, p in ipairs(inner) do if V.occp(p) ~= r then vis = vis + 1 end end
    end
    local img = image(inner)
    local back = "\\fill[" .. st(style) .. ",hyp back fill] " .. img .. ";"
    if vis == 0 then
      if o.back ~= false then self:add("u" .. r .. "fill", back) end
    elseif vis == #inner then self:add(o.layer or ("a" .. r), "\\fill[" .. st(style) .. "] " .. img .. ";")
    else
      self:add(o.layer or ("a" .. r), "\\begin{scope}\\hyp@clipin{\\hyp@rim}\\fill[" .. st(style) .. "] " .. img .. ";\\end{scope}")
      if o.back ~= false then
        self:add("u" .. r .. "fill", "\\begin{scope}\\hyp@clipout{\\hyp@rim}" .. back .. "\\end{scope}")
      end
      self.needrim = true
    end
  end
end
function Out:fillring(ring, style, o)
  -- ring: Liste von Abtastpunkten {p,x,y}
  local V = self.V
  o = o or {}
  local pts = {}
  if V.box then
    local n = #ring
    for i, q in ipairs(ring) do
      if q.x then pts[#pts + 1] = { q.x, q.y }
      else -- Ecke im Unendlichen: auf beiden Seiten weit nach aussen
        for _, nb in ipairs({ ring[(i - 2) % n + 1], ring[i % n + 1] }) do
          if nb.x then pts[#pts + 1] = { V.infinity(q.p, nb.x, nb.y) } end
        end
      end
    end
    local bx = V.box
    local edges = {
      { function(a) return a[1] >= bx[1] end, 1, bx[1] }, { function(a) return a[1] <= bx[3] end, 1, bx[3] },
      { function(a) return a[2] >= bx[2] end, 2, bx[2] }, { function(a) return a[2] <= bx[4] end, 2, bx[4] },
    }
    for _, e in ipairs(edges) do
      local k, c = e[2], e[3]
      pts = clippoly(pts, e[1], function(a, b)
        local t = (c - a[k]) / (b[k] - a[k])
        return { a[1] + t * (b[1] - a[1]), a[2] + t * (b[2] - a[2]) }
      end)
      if #pts < 3 then return end
    end
  elseif V.is3d and V.onshell(o.on) then
    local dp = {}
    for _, q in ipairs(ring) do dp[#dp + 1] = q.p end
    if V.rmax then -- in der Scheibe an |p| <= rmax abschneiden, dann anheben
      local far = false
      for _, p in ipairs(dp) do if cabs2(p) > V.rmax * V.rmax then far = true break end end
      if far then
        local N = 96
        local rr = V.rmax * cos(pi / N) -- innen anliegendes Vieleck
        for k = 0, N - 1 do
          local nx, ny = cos(2 * pi * (k + 0.5) / N), sin(2 * pi * (k + 0.5) / N)
          dp = clippoly(dp, function(a) return a[1] * nx + a[2] * ny <= rr end, function(a, b)
            local fa, fb = a[1] * nx + a[2] * ny - rr, b[1] * nx + b[2] * ny - rr
            local t = fa / (fa - fb)
            return { a[1] + t * (b[1] - a[1]), a[2] + t * (b[2] - a[2]) }
          end)
          if #dp < 3 then return end
        end
      end
    end
    return self:fillshell(dp, style, o)
  else
    for _, q in ipairs(ring) do
      local x, y = q.x, q.y
      if not x then
        if o.on ~= "halfplane" then return end
        -- Halbebene neben der Halbkugel: am Rand der gezeigten Tafel abschneiden
        local Q = V.lift(q.p, "halfplane")
        x, y = V.proj3({ -1, max(-50, min(50, Q[2])), min(50, Q[3]) })
      end
      pts[#pts + 1] = { x, y }
    end
  end
  if #pts < 3 then return end
  local s = "\\fill[" .. st(style) .. "] " .. path(pts, 1, 2) .. "--cycle;"
  if o.on == "halfplane" and V.is3d then s = "\\begin{scope}\\hyp@clipin{\\hyp@board}" .. s .. "\\end{scope}"; self.needboard = true end
  local r = V.is3d and V.rankof(o.on)
  self:add(o.layer or (r and "a" .. r) or (V.is3d and "plane0") or "fill", s)
end

-- ---------------------------------------------------------------- Kurven als Funktionen
-- Geodaetische Strecke a -> b (auch Fernpunkte): linear im Klein-Modell
local function fsegment(a, b)
  local ka, kb = d2k(a), d2k(b)
  return function(t) return k2d({ ka[1] + t * (kb[1] - ka[1]), ka[2] + t * (kb[2] - ka[2]) }) end
end
-- Kreis um c mit Radius r (Parameter Winkel in Grad)
local function fcircle(c, r, phi0)
  local g = Tinv(c)
  local rho = tanh(r / 2)
  phi0 = phi0 or 0
  return function(t) return apply(g, cscale(rho, cexpi(phi0 + t * rad))) end
end
-- Horozyklus um den Fernpunkt xi durch p (Parameter Winkel in Grad, 0 = xi)
local function fhoro(xi, p)
  local s = (1 - cabs2(p)) / (2 * (1 - (p[1] * xi[1] + p[2] * xi[2])))
  local m = cscale(1 - s, xi)
  return function(t)
    local w = cadd(m, cscale(s, cexpi(carg(xi) + t * rad)))
    if cabs2(w) >= 1 then w = cscale((1 - 1e-12) / cabs(w), w) end
    return w
  end, m, s
end
-- Abstandslinie zur Geraden u v im Abstand d (Parameter s in (-1,1))
local function fhyper(u, v, d)
  local m = linemid(u, v)
  local th = carg(apply(T(m), v))
  local g = compose(Tinv(m), rot(th))
  -- in Normallage: Gerade = reelle Achse; Abstandslinie = Kreisbogen durch -1, 1
  -- Punkte: tanh-Translation von i*tanh(d/2)
  local h = tanh(d / 2)
  return function(t)
    local tt = clamp(t)
    if abs(tt) >= 1 then return apply(g, C(tt > 0 and 1 or -1)) end
    local tr = mob(ONE, C(tt), C(tt), ONE)
    return apply(g, apply(tr, C(0, h)))
  end
end

-- glatte Kurve durch Punkte: Catmull-Rom auf dem Hyperboloid (vertraegt sich mit
-- allen Isometrien); Parameter 0..n
local function fsmooth(list, closed)
  local n = #list
  local X = {}
  for i, p in ipairs(list) do X[i] = hv(isideal(p) and cscale(1 - 1e-7, p) or p) end
  local function at(i) if closed then return X[(i - 1) % n + 1] end return X[max(1, min(n, i))] end
  return function(t)
    local i = min(floor(t), (closed and n or n - 1) - 1)
    local s = t - i
    local a, b, c, d = at(i), at(i + 1), at(i + 2), at(i + 3)
    local x = vlin(-0.5 * s + s ^ 2 - 0.5 * s ^ 3, a, 1 - 2.5 * s ^ 2 + 1.5 * s ^ 3, b)
    local y = vlin(0.5 * s + 2 * s ^ 2 - 1.5 * s ^ 3, c, -0.5 * s ^ 2 + 0.5 * s ^ 3, d)
    return h2d(vlin(1, x, 1, y))
  end, closed and n or n - 1
end

-- ---------------------------------------------------------------- Beschriftung
local DIRS = { 0, 45, 90, 135, 180, 225, 270, 315, 22.5, 67.5, 112.5, 157.5, 202.5, 247.5, 292.5, 337.5 }
function Out:place(L)
  local gap = L.gap or 0.08
  local function box(dirdeg, extra)
    local c, s = cos(dirdeg * rad), sin(dirdeg * rad)
    return L.x + c * (gap + extra) + c * L.w / 2, L.y + s * (gap + extra) + s * L.h / 2
  end
  if L.center then return L.x, L.y end
  if L.pos then return box(L.pos, 0) end
  local best, bx, by = math.huge, L.x, L.y
  for _, extra in ipairs({ 0, 0.15, 0.35 }) do
    for _, d in ipairs(DIRS) do
      local cx, cy = box(d, extra)
      local x0, x1, y0, y1 = cx - L.w / 2, cx + L.w / 2, cy - L.h / 2, cy + L.h / 2
      local cost = 0
      for _, o in ipairs(self.obst) do
        if o[1] > x0 and o[1] < x1 and o[2] > y0 and o[2] < y1 then cost = cost + o[3] end
      end
      for _, q in ipairs(self.placed) do
        local ox = min(x1, q[2]) - max(x0, q[1])
        local oy = min(y1, q[4]) - max(y0, q[3])
        if ox > 0 and oy > 0 then cost = cost + 100 * ox * oy / (L.w * L.h) + 20 end
      end
      local diff = abs(((d - (L.pref or d)) + 180) % 360 - 180)
      cost = cost + diff / 90 + extra * 4
      if cost < best then best, bx, by = cost, cx, cy end
    end
    if best < 0.6 then break end
  end
  return bx, by
end
function Out:labelxy(x, y, o, hidden, pref0)
  local pref = o.pref and num(o.pref) or pref0
  local a = o.place or {}
  local pos, gap = a.side and Pl.angles[a.side] or not o.b and not a.from and a.at or nil, a.dist
  if gap and gap < 0 then      -- andere Seite
    gap = -gap
    if pos then pos = pos + 180 else pref = (pref or 90) + 180 end
  end
  local L = { x = x, y = y, w = (num(o.w) or 0.5) + 0.1, h = (num(o.h) or 0.3) + 0.1,
    center = o.pos == "center" or a.center, pos = pos, pref = pref, gap = gap }
  local cx, cy = self:place(L)
  self.placed[#self.placed + 1] = { cx - L.w / 2, cx + L.w / 2, cy - L.h / 2, cy + L.h / 2 }
  local stl = "hyp label," .. st(o.style)
  if hidden then stl = stl .. ",hyp back label" end
  self:add("labels",
    "\\node[" .. stl .. ",anchor=center] at (" .. fmt(cx) .. "," .. fmt(cy) .. ") {\\hyp@T{" .. o.text .. "}};")
end

function Out:write(file, hash)
  local f = assert(io.open(file, "w"))
  f:write("\\hhgymcachedhash{" .. hash .. "}%\n")
  for _, d in ipairs(self.defs) do f:write(d, "\n") end
  for _, c in ipairs(self.coords) do f:write(c, "\n") end
  local V = self.V
  if self.needrim then
    local b = {}
    for _, Q in ipairs(V.rim(120)) do b[#b + 1] = { V.proj3(Q) } end
    f:write("\\def\\hyp@rim{" .. path(b, 1, 2) .. "--cycle}%\n")
  end
  if self.needboard then
    local b = {}
    for _, q in ipairs({ { -1, 0 }, { 1, 0 }, { 1, 1 }, { -1, 1 } }) do
      b[#b + 1] = { V.proj3({ -1, q[1] * V.hpw, q[2] * V.hph }) }
    end
    f:write("\\def\\hyp@board{" .. path(b, 1, 2) .. "--cycle}%\n")
  end
  for _, name in ipairs(V.is3d and layers3d(#V.occluders) or LAYERS) do
    for _, s in ipairs(self.layers[name] or {}) do f:write(s, "\n") end
  end
  f:write("\\endinput\n")
  f:close()
end

-- ---------------------------------------------------------------- Parkettierung
-- Schluessel eines Scheibenpunkts (gerundet, ohne -0)
local function key(z) return floor(z[1] * 1e6 + 0.5) .. ":" .. floor(z[2] * 1e6 + 0.5) end
local function normmob(g) -- Determinante auf 1 bringen (gegen Rundungsdrift)
  local d = csub(cmul(g[1], g[4]), cmul(g[2], g[3]))
  local s = Z.sqrt(d)
  return mob(cdiv(g[1], s), cdiv(g[2], s), cdiv(g[3], s), cdiv(g[4], s), g[5])
end
-- Gruppenelemente der Reihe nach aufzaehlen (Breitensuche). gens: Erzeugende,
-- c: Punkt, dessen Bilder die Kacheln unterscheiden; o.depth: Zahl der Schritte
-- oder nil (bis zur Bildaufloesung), o.keep(g, bild von c) begrenzt die Suche,
-- o.max: Hoechstzahl. Ergebnis: Liste {g=, level=, c=, key=}, Tabelle key->Eintrag
local function enumerate(gens, c, o)
  local first = { g = IDENT, level = 0, c = c, key = key(c) }
  local list, seen = { first }, { [first.key] = first }
  local dropped = {}
  local i, full = 1, false
  while i <= #list and not full do
    local e = list[i]
    if e.level < (o.depth or 200) then
      for k = 1, #gens do
        local g = compose(e.g, gens[k])
        local z = apply(g, c)
        local kk = key(z)
        if not seen[kk] and not dropped[kk] then
          if #list >= o.max then full = true break end
          if o.keep and not o.keep(g, z) then dropped[kk] = true
          else
            local ne = { g = normmob(g), level = e.level + 1, c = z, key = kk }
            seen[kk] = ne
            list[#list + 1] = ne
          end
        end
      end
    end
    i = i + 1
  end
  return list, seen, full
end
-- regelmaessige Parkettierung {p,q}: p-Ecke, q an jeder Ecke
local function tiling(p, q, o, keep)
  if 1 / p + 1 / q >= 0.5 - 1e-12 then
    error("{" .. p .. "," .. q .. "} ist nicht hyperbolisch (1/p + 1/q < 1/2 noetig)")
  end
  local coshR = 1 / (math.tan(pi / p) * math.tan(pi / q))
  local R = acosh(coshR)
  local rho = tanh(R / 2)
  local phi0 = (num(o.rotate) or 0) * rad
  local verts = {}
  for k = 0, p - 1 do verts[#verts + 1] = cscale(rho, cexpi(phi0 + 2 * pi * k / p)) end
  local mids = {}
  for k = 1, p do mids[k] = midpoint(verts[k], verts[k % p + 1]) end
  local gens = {}
  for k = 1, p do
    if o.type == "midpoint" then gens[k] = rotation(mids[k], pi)
    else gens[k] = reflection(verts[k], verts[k % p + 1]) end
  end
  local minsize = num(o.minsize) or 0
  local auto = o.depth == "auto"
  local list, seen, full = enumerate(gens, ZERO, { depth = not auto and (num(o.depth) or 4) or nil,
    max = num(o.max) or 20000,
    keep = function(g, c)
      if (1 - cabs(c)) * 2 < minsize then return false end
      return not auto or keep(c, verts, g)
    end })
  if full then warn("Parkettierung nach " .. #list .. " Kacheln abgebrochen (max tiles)") end
  return list, verts, mids, gens, seen
end
-- Nachbarfaerbung: jede Kachel erhaelt die kleinste Farbe 1..n, die kein schon
-- gefaerbter Nachbar hat
local function neighbourcolors(list, seen, gens, n)
  local more = 0
  for _, e in ipairs(list) do
    local used = {}
    for k = 1, #gens do
      local nb = seen[key(apply(compose(e.g, gens[k]), list[1].c))]
      if nb and nb.color then used[nb.color] = true end
    end
    local c = 1
    while used[c] do c = c + 1 end
    if c > n then more = max(more, c) end
    e.color = (c - 1) % max(n, 1) + 1
  end
  if more > 0 and n > 0 then warn("Nachbarn teilweise gleich gefaerbt: " .. more .. " Farben waeren noetig") end
end

local function polyarea(list)
  local n, s = #list, 0
  -- Orientierung ueber die euklidische Flaeche der Klein-Ecken
  local A = 0
  for i = 1, n do
    local a, b = d2k(list[i]), d2k(list[i % n + 1])
    A = A + a[1] * b[2] - a[2] * b[1]
  end
  local sg = A >= 0 and 1 or -1
  for i = 1, n do
    local a, b, c = list[(i - 2) % n + 1], list[i], list[i % n + 1]
    local w
    if isideal(b) then w = 0
    else
      w = sangle(c, b, a) * sg  -- Innenwinkel (gegen den Uhrzeigersinn von c nach a)
      if w < 0 then w = w + 360 end
    end
    s = s + w
  end
  return (n - 2) * 180 - s
end
H.polyarea = polyarea

-- ---------------------------------------------------------------- Szene
function H.run(P)
  local V = newview(P)
  local out = newout(V)
  local S = { H = H, V = V, out = out, P = P, g = nil } -- g: aktuelle Abbildung (Motive)
  local pts = {}
  S.pts = pts
  local digits = num(P.digits) or 2

  local places = Pl.read(P.pos, P.dist, warn)          -- pos und dist der Szene
  -- Lage einer Beschriftung: eigene Optionen und die der Szene
  local function placing(o, ...)
    local own = Pl.read(o.pos, o.dist, warn)
    local a = Pl.pick(places, own, o.key, ...)
    for _, k in ipairs(own and own:unused() or {}) do warn("pos/dist: keine Beschriftung " .. k) end
    return a
  end
  -- Punkt nach Namen; in Motiven das Bild unter S.g. Pole von Geraden liegen
  -- ausserhalb der Ebene und stehen als { pole = true, u =, v = } (Fernpunkte
  -- der Geraden) in pts; nur getpole nimmt sie an.
  local function getp(name, op)
    local p = pts[name]
    if not p then warn("Punkt '" .. tostring(name) .. "' unbekannt (" .. (op or "?") .. ")"); return nil end
    if p.pole then
      warn("'" .. name .. "' ist der Pol einer Geraden, kein Punkt der Ebene (" .. (op or "?") .. ")")
      return nil
    end
    if S.g then p = apply(S.g, p) end
    return p
  end
  local function getpole(name)
    local p = pts[name]
    if not (p and p.pole) then warn("'" .. tostring(name) .. "' ist kein Pol (geoPole)"); return nil end
    if S.g then return apply(S.g, p.u), apply(S.g, p.v) end
    return p.u, p.v
  end
  local function interior(name, op)
    local p = getp(name, op)
    if p and isideal(p) then warn("Punkt '" .. name .. "' ist ein Fernpunkt (" .. (op or "?") .. ")"); return nil end
    return p
  end
  local function setraw(name, s, raw)
    out.defs[#out.defs + 1] = "\\expandafter\\gdef\\csname geo@val@" .. name .. "\\endcsname{" .. s .. "}%"
    out.defs[#out.defs + 1] = "\\expandafter\\gdef\\csname geo@raw@" .. name .. "\\endcsname{" .. (raw or s) .. "}%"
  end
  local function setval(name, v)
    setraw(name, v == INF and "\\infty" or string.format("%." .. digits .. "f", v),
      v == INF and "16000" or string.format("%.10g", v))
  end
  local function copts(o)
    return { style = o.style, layer = o.layer, back = (o.back == nil) and P.hidden or o.back,
      weight = o.weight and num(o.weight) or (S.g and 0.05 or nil), on = o.on }
  end
  local function setpt(name, p)
    if not p then return end
    local r2 = cabs2(p)
    if r2 > 1 then
      if r2 > 1 + 1e-9 then warn("Punkt '" .. name .. "' liegt ausserhalb der Ebene, auf den Rand gesetzt") end
      p = cscale(1 / sqrt(r2), p)
    end
    pts[name] = p
  end
  -- Koordinaten (x, y) im Modell m -> Scheibenpunkt
  local function frommodel(x, y, m, name)
    m = m or P.input or V.model
    if m == "polar" then return cscale(tanh(x / 2), cexpi(y * rad))
    elseif m == "klein" or m == "hemisphere" then return k2d({ x, y })
    elseif m == "halfplane" then
      if y < 0 then warn("Punkt '" .. (name or "") .. "': y < 0 in der Halbebene") end
      return u2d({ x, max(y, 0) })
    elseif m == "band" then
      if abs(y) > pi / 2 then warn("Punkt '" .. (name or "") .. "': |y| > pi/2 im Streifen") end
      return b2d({ x, max(-pi / 2, min(pi / 2, y)) })
    elseif m == "hyperboloid" then return h2d({ x, y, sqrt(1 + x * x + y * y) }) end
    return { x, y }
  end
  -- Punktliste "(x,y) (A) ...": Koordinaten im Modell m oder Namen
  local function ptlist(s, m)
    local t = {}
    for w in tostring(s):gmatch("%b()") do
      local parts = K.splittop(w:sub(2, -2), ",")
      local p
      if #parts == 2 then
        p = frommodel(num(parts[1]), num(parts[2]), m)
        if S.g then p = apply(S.g, p) end
      else p = getp(K.trim(parts[1]), "Punktliste") end
      if p then t[#t + 1] = p end
    end
    return t
  end
  -- Massstab cm pro hyperbolische Laengeneinheit bei p
  local function localscale(p, on)
    local x0, y0 = V.map(p, on)
    if not x0 then return nil end
    local g = Tinv(p)
    local d = 1e-4
    local s = 0
    for _, ph in ipairs({ 0, pi / 2 }) do
      local x1, y1 = V.map(apply(g, cscale(tanh(d / 2), cexpi(ph))), on)
      if x1 then s = max(s, sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2) / d) end
    end
    return s > 0 and s or nil
  end
  -- Suche bis zur Bildaufloesung: Kachel mit Mitte c, Ecken corners (vor der
  -- Abbildung g) behalten, wenn sie im Bild liegt und mindestens res cm misst
  local function keepfun(res, on)
    return function(c, corners, g)
      local seen, x0, x1, y0, y1 = false, 1e9, -1e9, 1e9, -1e9
      local function look(p)
        local x, y = V.map(p, on)
        if x then
          seen = true
          x0, x1, y0, y1 = min(x0, x), max(x1, x), min(y0, y), max(y1, y)
        end
      end
      look(c)
      for _, q in ipairs(corners) do look(apply(g, q)) end
      if V.rmax and V.onshell(on) then -- Schale: Kachel reicht unter den Rand?
        if isideal(c) then return seen end
        local w = 0
        for _, q in ipairs(corners) do if not isideal(q) then w = max(w, dist(c, apply(g, q))) end end
        return dist(ZERO, c) - w < acosh(V.tmax)
      end
      if not seen then return false end
      if V.box then
        local m = 0.3 * max(x1 - x0, y1 - y0)
        if x1 + m < V.box[1] or x0 - m > V.box[3] or y1 + m < V.box[2] or y0 - m > V.box[4] then return false end
      end
      local s = localscale(c, on)
      if s and not isideal(c) then
        local w = INF
        for _, q in ipairs(corners) do w = min(w, dist(c, apply(g, q))) end
        if w == INF then w = 1 end
        return 2 * s * w >= res
      end
      return max(x1 - x0, y1 - y0) >= res
    end
  end

  local function surface3d(o) -- Schale mit Umriss und Rand
    local hyp = V.model == "hyperboloid"
    local cloud = {}
    local N, M = 72, 16
    for i = 0, M do
      local rr = hyp and sinh(acosh(V.tmax) * i / M) or sin(pi / 2 * i / M)
      local zz = hyp and sqrt(1 + rr * rr) or sqrt(max(0, 1 - rr * rr))
      for j = 0, N - 1 do
        local ph = 2 * pi * j / N
        local sx, sy = V.proj3({ rr * cos(ph), rr * sin(ph), zz })
        cloud[#cloud + 1] = { sx, sy }
      end
    end
    table.sort(cloud, function(a, b) return a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]) end)
    local function crossz(o_, a, b) return (a[1] - o_[1]) * (b[2] - o_[2]) - (a[2] - o_[2]) * (b[1] - o_[1]) end
    local lower, upper = {}, {}
    for _, pnt in ipairs(cloud) do
      while #lower >= 2 and crossz(lower[#lower - 1], lower[#lower], pnt) <= 0 do lower[#lower] = nil end
      lower[#lower + 1] = pnt
    end
    for i = #cloud, 1, -1 do
      local pnt = cloud[i]
      while #upper >= 2 and crossz(upper[#upper - 1], upper[#upper], pnt) <= 0 do upper[#upper] = nil end
      upper[#upper + 1] = pnt
    end
    local hull = {}
    for i = 1, #lower - 1 do hull[#hull + 1] = lower[i] end
    for i = 1, #upper - 1 do hull[#hull + 1] = upper[i] end
    local lay = "p" .. V.rankof(nil)
    if o.fill ~= false then
      local s = path(hull, 1, 2) .. "--cycle"
      if V.inside then
        out.needrim = true
        out:add(lay, "\\path[hyp surface," .. st(o.style) .. ",even odd rule] " .. s .. " \\hyp@rim;")
        out:add(lay, "\\path[hyp surface," .. st(o.style) .. ",hyp surface inside] \\hyp@rim;")
      else out:add(lay, "\\path[hyp surface," .. st(o.style) .. "] " .. s .. ";") end
    end
    local bo = { base = "hyp boundary", layer = "boundary", own = true, back = P.hidden, n = 120, weight = 0.3 }
    local rim = V.rim(121)
    out:curve3(function(t)
      local ph = 2 * pi * t
      return { rim[1][1] * cos(ph), rim[1][1] * sin(ph), rim[1][3] }
    end, bo)
    -- Umriss: Punkte mit x*v1 + y*v2 -+ z*v3 = 0, dort beruehrt der Sehstrahl die Schale
    local rv = sqrt(V.v[1] ^ 2 + V.v[2] ^ 2)
    if rv > 1e-6 then
      local al = atan2(V.v[2], V.v[1])
      local n1 = { -sin(al), cos(al), 0 }
      if hyp then
        if abs(V.v[3]) < rv then -- hoechster Winkel, bis zu dem der Umriss reicht
          local n2 = { cos(al) * V.v[3], sin(al) * V.v[3], rv }
          local nn = sqrt(rv * rv - V.v[3] ^ 2)
          for i = 1, 3 do n2[i] = n2[i] / nn end
          local um = acosh(max(1, V.tmax / n2[3]))
          bo.occ = false
          out:curve3(function(t)
            local u = um * (2 * t - 1)
            return vlin(sinh(u), n1, cosh(u), n2)
          end, bo)
        end
      else
        local sg = V.v[3] >= 0 and 1 or -1
        local n2 = { -cos(al) * V.v[3] * sg, -sin(al) * V.v[3] * sg, rv }
        bo.occ = false
        out:curve3(function(t) return vlin(cos(pi * t), n1, sin(pi * t), n2) end, bo)
      end
    end
  end
  -- Rand des Modells
  local function boundary(o)
    if V.is3d then surface3d(o)
    elseif V.box then
      local b = V.box
      if o.fill ~= false then
        out:add("plane0", "\\path[hyp plane," .. st(o.style) .. "] (" .. fmt(b[1]) .. "," .. fmt(b[2]) .. ") rectangle (" ..
          fmt(b[3]) .. "," .. fmt(b[4]) .. ");")
      end
      for _, y in ipairs(V.model == "band" and { b[2], b[4] } or { 0 }) do
        out:add("boundary", "\\draw[hyp boundary] (" .. fmt(b[1]) .. "," .. fmt(y) .. ") -- (" .. fmt(b[3]) .. "," .. fmt(y) .. ");")
      end
    else
      if o.fill ~= false then
        out:add("plane0", "\\path[hyp plane," .. st(o.style) .. "] (0,0) circle[radius=" .. fmt(V.R) .. "];")
      end
      out:add("boundary", "\\draw[hyp boundary] (0,0) circle[radius=" .. fmt(V.R) .. "];")
    end
  end
  local function plane3d(which, o)
    local b = {}
    if which == "halfplane" then
      for _, q in ipairs({ { -V.hpw, 0 }, { V.hpw, 0 }, { V.hpw, V.hph }, { -V.hpw, V.hph } }) do
        b[#b + 1] = { V.proj3({ -1, q[1], q[2] }) }
      end
    else
      for j = 0, 119 do
        local ph = 2 * pi * j / 120
        b[#b + 1] = { V.proj3({ cos(ph), sin(ph), V.planeh[which] }) }
      end
    end
    out:add("p" .. V.rankof(which), "\\filldraw[hyp model plane," .. st(o.style) .. "] " .. path(b, 1, 2) .. "--cycle;")
  end

  local Hd = {}
  S.Hd = Hd
  -- ---------------- Punkte
  function Hd.point(o) setpt(o.name, frommodel(num(o.x), num(o.y), o.model, o.name)) end
  function Hd.ideal(o)
    local m = o.model or P.input or V.model
    local v = num(o.v)
    if m == "halfplane" then
      if v == INF or v == -INF then setpt(o.name, ONE) else setpt(o.name, u2d({ v, 0 })) end
    elseif m == "band" then
      if v == INF then setpt(o.name, ONE) elseif v == -INF then setpt(o.name, C(-1))
      else setpt(o.name, b2d({ v, o.lower and -pi / 2 or pi / 2 })) end
    else setpt(o.name, cexpi(v * rad)) end
  end
  function Hd.copy(o) local a = getp(o.a); if a then pts[o.name] = a end end
  function Hd.midpoint(o)
    local a, b = interior(o.a, "midpoint"), interior(o.b, "midpoint")
    if a and b then setpt(o.name, midpoint(a, b)) end
  end
  function Hd.onarc(o)
    local a, b = interior(o.a, "point on segment"), getp(o.b)
    if not (a and b) then return end
    if isideal(b) then
      -- Abstand t (nicht Anteil) Richtung Fernpunkt
      local bb = apply(T(a), b)
      setpt(o.name, apply(Tinv(a), cscale(tanh(num(o.t) / 2), bb)))
    else setpt(o.name, onsegment(a, b, num(o.t))) end
  end
  function Hd.atdist(o) -- Punkt auf Strahl a->b im Abstand d
    local a, b = interior(o.a, "point at distance"), getp(o.b)
    if not (a and b) then return end
    local bb = apply(T(a), b)
    local r = cabs(bb)
    if r < 1e-15 then return end
    setpt(o.name, apply(Tinv(a), cscale(tanh(num(o.d) / 2) / r, bb)))
  end
  function Hd.dest(o)
    local a = interior(o.a, "destination")
    if not a then return end
    local phi = num(o.angle) * rad
    if o.from then
      local b = getp(o.from)
      if b then phi = phi + carg(apply(T(a), b)) end
    elseif V.model == "halfplane" then
      -- Richtung im Halbebenenbild: Cayley-Ableitung 2i/(1-z)^2 beruecksichtigen
      local d = csub(ONE, a)
      phi = phi - (pi / 2 - 2 * carg(d))
    elseif V.model == "band" then
      phi = phi + carg(csub(ONE, cmul(a, a)))
    end
    setpt(o.name, apply(Tinv(a), cscale(tanh(num(o.dist) / 2), cexpi(phi))))
  end
  function Hd.rotate(o)
    local a, c = getp(o.a), interior(o.center, "rotate")
    if a and c then setpt(o.name, apply(rotation(c, num(o.angle) * rad), a)) end
  end
  function Hd.reflect(o)
    local a, p, q = getp(o.a), getp(o.p), getp(o.q)
    if not (a and p and q) then return end
    local g = reflection(p, q)
    if g then setpt(o.name, apply(g, a)) end
  end
  function Hd.pointreflect(o)
    local a, m = getp(o.a), interior(o.center, "point reflection")
    if a and m then setpt(o.name, apply(rotation(m, pi), a)) end
  end
  function Hd.translate(o)
    local a, p, q = getp(o.a), getp(o.p), getp(o.q)
    if a and p and q then setpt(o.name, apply(translation(p, q, num(o.d)), a)) end
  end
  -- Pol der Geraden ab: liegt ausserhalb der Ebene (Schnitt der Tangenten im
  -- Klein-Modell, Mittelpunkt des Traegerkreises im Poincare-Modell)
  function Hd.pole(o)
    local a, b = getp(o.a), getp(o.b)
    if not (a and b) then return end
    local u, v = ends(a, b)
    if u then pts[o.name] = { pole = true, u = u, v = v } end
  end
  function Hd.foot(o)
    local a, p, q = getp(o.a), nil, nil
    if o.pole then p, q = getpole(o.pole) else p, q = getp(o.p), getp(o.q) end
    if not (a and p and q) then return end
    local g = reflection(p, q)
    local a2 = apply(g, a)
    if cabs2(csub(a, a2)) < 1e-24 then setpt(o.name, a) else setpt(o.name, midpoint(a, a2)) end
  end
  function Hd.ends(o)
    local a, b = getp(o.a), getp(o.b)
    if not (a and b) then return end
    local u, v = ends(a, b)
    if u then setpt(o.n1, u); setpt(o.n2, v) end
  end
  local function perpends(a, p, q, n1, n2)
    -- Lot durch a auf pq: Gerade durch a und Lotfusspunkt bzw. (a auf pq) senkrechte Richtung
    local g = reflection(p, q)
    local a2 = apply(g, a)
    local u, v
    if cabs2(csub(a, a2)) < 1e-24 then
      local th = carg(apply(T(a), cabs2(csub(a, q)) < 1e-24 and p or q)) + pi / 2
      local w = apply(Tinv(a), cscale(0.5, cexpi(th)))
      u, v = ends(a, w)
    else u, v = ends(a, a2) end
    if u then setpt(n1, u); setpt(n2, v) end
  end
  function Hd.perp(o)
    local a, p, q = getp(o.a), getp(o.p), getp(o.q)
    if a and p and q then perpends(a, p, q, o.n1, o.n2) end
  end
  function Hd.bisector(o) -- Mittelsenkrechte
    local a, b = interior(o.a, "bisector"), interior(o.b, "bisector")
    if not (a and b) then return end
    local m = midpoint(a, b)
    perpends(m, a, b, o.n1, o.n2)
  end
  function Hd.anglebisector(o)
    local a, b, c = getp(o.a), interior(o.b, "angle bisector"), getp(o.c)
    if not (a and b and c) then return end
    local g = T(b)
    local th = (carg(apply(g, a)) + carg(apply(g, c))) / 2
    local x = apply(g, a)
    local y = apply(g, c)
    -- Halbierende des Innenwinkels
    local d = carg(cadd(cscale(1 / cabs(x), x), cscale(1 / cabs(y), y)))
    if cabs(cadd(cscale(1 / cabs(x), x), cscale(1 / cabs(y), y))) < 1e-12 then d = th + pi / 2 end
    local gi = Tinv(b)
    setpt(o.n1, apply(gi, cexpi(d + pi))); setpt(o.n2, apply(gi, cexpi(d)))
  end
  function Hd.inter(o)
    local a, b, c, d = getp(o.a), getp(o.b), getp(o.c), getp(o.d)
    if not (a and b and c and d) then return end
    local n1, n2 = cross(hv(a), hv(b)), cross(hv(c), hv(d))
    local x = cross(n1, n2)
    if vdot(x, x) < 1e-24 then warn("Geraden fallen zusammen"); return end
    local m = mdot(x, x)
    if m > 1e-10 * vdot(x, x) then
      warn("Geraden " .. o.a .. o.b .. " und " .. o.c .. o.d .. " schneiden sich nicht (ueberparallel)")
      return
    end
    setpt(o.name, h2d(x))
    if o.name2 and o.name2 ~= "" then pts[o.name2] = pts[o.name] end
  end
  -- gemeinsames Lot zweier ueberparalleler Geraden: Fusspunkte auf ab und cd
  function Hd.commonperp(o)
    local a, b, c, d = getp(o.a), getp(o.b), getp(o.c), getp(o.d)
    if not (a and b and c and d) then return end
    local n1, n2 = cross(hv(a), hv(b)), cross(hv(c), hv(d))
    local x = cross(n1, n2)
    if mdot(x, x) <= 1e-10 * vdot(x, x) then
      warn("Geraden " .. o.a .. o.b .. " und " .. o.c .. o.d .. " haben kein gemeinsames Lot (nicht ueberparallel)")
      return
    end
    -- Ebene des Lots: euklidische Normale J(x); schneiden mit beiden Geraden
    local m = J(x)
    setpt(o.name, h2d(cross(m, n1))); setpt(o.name2, h2d(cross(m, n2)))
  end
  local function twopoints(res, o, what)
    if #res == 0 then warn(what .. ": kein Schnittpunkt"); return end
    setpt(o.name, res[1]); if o.name2 then setpt(o.name2, res[2] or res[1]) end
  end
  function Hd.cinter(o)
    local c1, c2 = interior(o.c1), interior(o.c2)
    if not (c1 and c2) then return end
    local a1, b1 = circleplane(c1, num(o.r1))
    local a2, b2 = circleplane(c2, num(o.r2))
    twopoints(planes(a1, b1, a2, b2), o, "Kreise")
  end
  function Hd.lcinter(o)
    local a, b, c = getp(o.a), getp(o.b), interior(o.c)
    if not (a and b and c) then return end
    local a1, b1 = lineplane(a, b)
    local a2, b2 = circleplane(c, num(o.r))
    twopoints(planes(a1, b1, a2, b2), o, "Gerade und Kreis")
  end
  local function hyp3(A, B, Cc) return hv(A), hv(B), hv(Cc) end
  local function normalize_t(x, what)
    if x[3] < 0 then x = { -x[1], -x[2], -x[3] } end
    local m = mdot(x, x)
    if m >= -1e-12 then warn(what .. " existiert nicht (liegt nicht in der Ebene)"); return nil end
    return h2d(x)
  end
  function Hd.circumcenter(o)
    local A, B, Cc = interior(o.a), interior(o.b), interior(o.c)
    if not (A and B and Cc) then return end
    local a, b, c = hyp3(A, B, Cc)
    local x = J(cross(vlin(1, a, -1, b), vlin(1, a, -1, c)))
    local p = normalize_t(x, "Umkreismittelpunkt")
    if p then setpt(o.name, p) end
  end
  function Hd.incenter(o)
    local A, B, Cc = interior(o.a), interior(o.b), interior(o.c)
    if not (A and B and Cc) then return end
    local a, b, c = hyp3(A, B, Cc)
    local sa, sb, sc = sinh(dist(B, Cc)), sinh(dist(Cc, A)), sinh(dist(A, B))
    local x = { sa * a[1] + sb * b[1] + sc * c[1], sa * a[2] + sb * b[2] + sc * c[2], sa * a[3] + sb * b[3] + sc * c[3] }
    setpt(o.name, h2d(x))
  end
  function Hd.centroid(o)
    local A, B, Cc = interior(o.a), interior(o.b), interior(o.c)
    if not (A and B and Cc) then return end
    local a, b, c = hyp3(A, B, Cc)
    setpt(o.name, h2d({ a[1] + b[1] + c[1], a[2] + b[2] + c[2], a[3] + b[3] + c[3] }))
  end
  function Hd.orthocenter(o)
    local A, B, Cc = interior(o.a), interior(o.b), interior(o.c)
    if not (A and B and Cc) then return end
    -- Hoehen: Geraden durch Ecke senkrecht zur Gegenseite
    local function alt(P_, Q, R)
      local g = reflection(Q, R)
      local P2 = apply(g, P_)
      return cross(hv(P_), hv(P2))
    end
    local x = cross(alt(A, B, Cc), alt(B, Cc, A))
    local p = normalize_t(x, "Hoehenschnittpunkt")
    if p then setpt(o.name, p) end
  end

  -- ---------------- Zeichnen
  function Hd.boundary(o) boundary(o) end
  function Hd.modelplane(o) if V.is3d and V.rank[o.which] then plane3d(o.which, o) end end
  function Hd.line(o)
    local a, b
    if o.pole then a, b = getpole(o.pole) else a, b = getp(o.a), getp(o.b) end
    if not (a and b) then return end
    local u, v = ends(a, b)
    if u then out:curve(fsegment(u, v), 0, 1, copts(o)) end
  end
  function Hd.segment(o)
    local a, b = getp(o.a), getp(o.b)
    if a and b then out:curve(fsegment(a, b), 0, 1, copts(o)) end
  end
  function Hd.ray(o)
    local a, b = getp(o.a), getp(o.b)
    if not (a and b) then return end
    local _, v = ends(a, b)
    if v then out:curve(fsegment(a, v), 0, 1, copts(o)) end
  end
  local function circlefill(f, o)
    if o.fill then
      local ring = out:sample(f, 0, 360, { on = o.on, n = 24 })
      out:fillring(ring, o.fill, { on = o.on, back = copts(o).back })
    end
  end
  function Hd.circle(o)
    local c = interior(o.c, "circle")
    if not c then return end
    local r
    if o.through then
      local q = getp(o.through)
      if not q then return end
      r = dist(c, q)
    else r = num(o.r) end
    local f = fcircle(c, r)
    circlefill(f, o)
    if o.draw ~= false then local co = copts(o); co.closed = true; co.n = 24; out:curve(f, 0, 360, co) end
  end
  function Hd.carc(o)
    local c, a, b = interior(o.c), getp(o.a), getp(o.b)
    if not (c and a and b) then return end
    local g = T(c)
    local aa, bb = apply(g, a), apply(g, b)
    local r = dist(c, a)
    local t0, t1 = carg(aa) * deg, carg(bb) * deg
    local d = (t1 - t0) % 360
    if o.short then if d > 180 then d = d - 360 end
    elseif (o.cw or false) ~= (S.g and S.g[5] or false) then d = d - 360 end
    local co = copts(o); co.n = 16
    out:curve(fcircle(c, r), t0, t0 + d, co)
  end
  function Hd.horocycle(o)
    local xi, p = getp(o.xi), interior(o.p, "horocycle")
    if not (xi and p) then return end
    if not isideal(xi) then warn("Horozyklus: '" .. o.xi .. "' ist kein Fernpunkt"); return end
    local f = fhoro(xi, p)
    local ff = function(t) return f(t) end
    if o.fill then
      local ring = out:sample(ff, 0.01, 359.99, { on = o.on, n = 24 })
      out:fillring(ring, o.fill, { on = o.on })
    end
    if o.draw ~= false then local co = copts(o); co.n = 24; out:curve(ff, 0.0001, 359.9999, co) end
  end
  function Hd.hypercycle(o)
    local a, b = getp(o.a), getp(o.b)
    if not (a and b) then return end
    local u, v = ends(a, b)
    if not u then return end
    local d = num(o.d)
    if S.g and S.g[5] then d = -d end -- Spiegelung vertauscht die Seiten
    local f = fhyper(u, v, d)
    out:curve(f, -1, 1, copts(o))
  end
  local function polyring(list, closed, on)
    local ring = {}
    local n = #list
    local last = closed and n or n - 1
    for i = 1, last do
      local seg = out:sample(fsegment(list[i], list[i % n + 1]), 0, 1, { on = on, n = 4 })
      for j = 1, #seg - 1 do ring[#ring + 1] = seg[j] end
      if not closed and i == last then ring[#ring + 1] = seg[#seg] end
    end
    return ring
  end
  function S.drawpoly(list, closed, o)
    if o.fill and closed then
      out:fillring(polyring(list, true, o.on), o.fill, { on = o.on, back = copts(o).back, layer = o.layer })
    end
    if o.draw ~= false then
      local n = #list
      for i = 1, closed and n or n - 1 do out:curve(fsegment(list[i], list[i % n + 1]), 0, 1, copts(o)) end
    end
  end
  function Hd.polygon(o)
    local list = {}
    for _, n in ipairs(o.pts) do local p = getp(n, "polygon"); if not p then return end; list[#list + 1] = p end
    S.drawpoly(list, o.closed, o)
  end
  -- glatte Kurve (oder Streckenzug mit straight) durch die Punkte der Liste
  function Hd.curve(o)
    local list = ptlist(o.pts, o.model)
    if #list < 2 then return end
    if o.straight then S.drawpoly(list, o.closed, o) return end
    local f, n = fsmooth(list, o.closed)
    if o.fill then
      out:fillring(out:sample(f, 0, n, { on = o.on, n = 2 * n }), o.fill, { on = o.on, back = copts(o).back, layer = o.layer })
    end
    if o.draw ~= false then
      local co = copts(o); co.closed = o.closed; co.n = 2 * n
      out:curve(f, 0, n, co)
    end
  end
  function Hd.angle(o)
    local a, b, c = getp(o.a), interior(o.b, "angle"), getp(o.c)
    if not (a and b and c) then return end
    local g = T(b)
    local gi = Tinv(b)
    local bx, by = V.map(b, o.on)
    if not bx then return end
    -- hyperbolischer Radius, der auf dem Bild etwa 'cm' Zentimeter misst
    local function hrad(theta, cm)
      local lo, hi = 0, 30
      for _ = 1, 50 do
        local m = (lo + hi) / 2
        local x, y = V.map(apply(gi, cscale(tanh(m / 2), cexpi(theta))), o.on)
        if x and sqrt((x - bx) ^ 2 + (y - by) ^ 2) < cm then lo = m else hi = m end
      end
      return lo
    end
    local ta, tc = carg(apply(g, a)) * deg, carg(apply(g, c)) * deg
    local d = (tc - ta + 180) % 360 - 180
    local rcm = num(o.r) or 0.5
    local r = o.hr and num(o.hr) or hrad((ta + d / 2) * rad, rcm)
    local f = fcircle(b, r)
    local co = copts(o)
    if o.right then
      local rr = tanh(r / 2) * 0.75
      local u1, u2 = cexpi(ta * rad), cexpi(tc * rad)
      local corner = apply(gi, cadd(cscale(rr, u1), cscale(rr, u2)))
      local p1, p2 = apply(gi, cscale(rr, u1)), apply(gi, cscale(rr, u2))
      local seg = function(x, y) return function(t)
        return apply(gi, cadd(cscale(1 - t, apply(g, x)), cscale(t, apply(g, y)))) end end
      if o.fill then
        local ring = {}
        for _, q in ipairs({ b, p1, corner, p2 }) do
          local x, y = V.map(q, o.on); ring[#ring + 1] = { p = q, x = x, y = y }
        end
        out:fillring(ring, o.fill, { on = o.on })
      end
      out:curve(seg(p1, corner), 0, 1, co)
      out:curve(seg(corner, p2), 0, 1, co)
    else
      if o.fill then
        local ring = { { p = b } }
        ring[1].x, ring[1].y = V.map(b, o.on)
        for _, q in ipairs(out:sample(f, ta, ta + d, { on = o.on })) do ring[#ring + 1] = q end
        out:fillring(ring, o.fill, { on = o.on })
      end
      co.n = 6
      out:curve(f, ta, ta + d, co)
    end
    if o.text then
      local lr = o.hr and r * 2 or hrad((ta + d / 2) * rad, rcm + 0.12 + 0.5 * max(num(o.w) or 0.2, num(o.h) or 0.2))
      local m = fcircle(b, lr)(ta + d / 2)
      local x, y = V.map(m, o.on)
      local pl = placing(o)
      if x and pl then                                  -- Lage vom Scheitel aus
        local xb, yb = V.map(b, o.on)
        local q = Pl.node(pl, { xb, yb }, atan2(y - yb, x - xb) * deg, sqrt((x - xb) ^ 2 + (y - yb) ^ 2))
        x, y = q[1], q[2]
      end
      if x then out:labelxy(x, y, { text = o.text, w = o.w, h = o.h, style = o.lstyle, pos = "center" }) end
    end
  end
  function S.drawdot(p, o)
    local x, y = V.map(p, o.on)
    if x and (not V.box or (x >= V.box[1] - 1e-9 and x <= V.box[3] + 1e-9 and y >= V.box[2] - 1e-9 and y <= V.box[4] + 1e-9)) then
      local r = V.is3d and V.occp(p, o.on) or 0
      if r == 0 or P.hidden ~= false then
        out:add(r > 0 and ("u" .. r .. "dots") or "dots", "\\node[hyp dot," .. st(o.style) ..
          (r > 0 and ",hyp back dot" or "") .. "] at (" .. fmt(x) .. "," .. fmt(y) .. ") {};")
        out:obstacle(x, y, r > 0 and 1 or 3)
      end
    end
  end
  function Hd.dot(o)
    for _, n in ipairs(o.pts) do
      local p = pts[n]
      if p and p.pole then
        local x, y = S.polexy(p)
        if x then
          out:add("dots", "\\node[hyp dot," .. st(o.style) .. "] at (" .. fmt(x) .. "," .. fmt(y) .. ") {};")
          out:obstacle(x, y, 3)
        end
      else
        p = getp(n, "dot")
        if p then S.drawdot(p, o) end
      end
    end
  end
  -- Bild des Pols: Schnitt der Tangenten (klein) = Mittelpunkt des Traegerkreises (poincare),
  -- Mittelpunkt des Halbkreises (halfplane); nil, wenn er unendlich fern liegt
  function S.polexy(p)
    local u, v = p.u, p.v
    if S.g then u, v = apply(S.g, u), apply(S.g, v) end
    if V.model == "poincare" or V.model == "klein" then
      local s = cadd(u, v)
      local d = cabs2(s)
      if d < 1e-8 then return nil end
      return V.R * 2 * s[1] / d, V.R * 2 * s[2] / d
    elseif V.model == "halfplane" then
      local x1, x2 = V.map(u), V.map(v)
      if x1 and x2 then return (x1 + x2) / 2, 0 end
    end
  end
  local function defaultpref(x, y)
    local cx, cy = 0, 0
    if V.model == "halfplane" then cx, cy = x, -1 end
    if V.model == "band" then cx, cy = x, 0 end
    if V.is3d then cx, cy = V.proj3({ 0, 0, 1 }) end
    if abs(x - cx) + abs(y - cy) > 1e-6 then return atan2(y - cy, x - cx) * deg end
    return 90
  end
  function Hd.label(o)
    local p
    o.place = placing(o, not o.b and o.a or nil)
    local t = o.place and o.place.at
    if t and o.place.from == o.b then t = 1 - t end
    if o.b then
      local a, b = getp(o.a), getp(o.b)
      if not (a and b) then return end
      if isideal(a) or isideal(b) then p = fsegment(a, b)(t or 0.5)
      elseif t then p = onsegment(a, b, t) else p = midpoint(a, b) end
    elseif pts[o.a] and pts[o.a].pole then
      local x, y = S.polexy(pts[o.a])
      if x then out:labelxy(x, y, o, false, 90) end
      return
    else p = getp(o.a, "label") end
    if not p then return end
    local x, y = V.map(p, o.on)
    if not x then return end
    if V.box and (x < V.box[1] - 0.01 or x > V.box[3] + 0.01 or y > V.box[4] + 0.01 or y < V.box[2] - 0.01) then return end
    local hidden = V.is3d and V.occp(p, o.on) > 0
    if hidden and P.hidden == false then return end
    out:labelxy(x, y, o, hidden, defaultpref(x, y))
  end
  function Hd.coord(o)
    local p = getp(o.a, "coordinate")
    if p then
      local x, y = V.map(p, o.on)
      if x then out.coords[#out.coords + 1] = "\\coordinate (geo-" .. o.name .. ") at (" .. fmt(x) .. "," .. fmt(y) .. ");" end
    end
  end
  function Hd.tikz(o) out:add(o.layer or "top", "\\hyp@K{" .. o.id .. "}") end
  -- Projektionsstrahlen: Zentrum, Schalenpunkt und Punkt der Modellebene
  function Hd.projection(o)
    if not V.is3d then return end
    local hyp = V.model == "hyperboloid"
    for _, n in ipairs(o.pts) do
      local p = interior(n, "projection")
      if p then
        local X, Y = V.lift(p), V.lift(p, o.which)
        local far = X
        local Q0
        if o.which == "klein" then
          Q0 = hyp and { 0, 0, 0 } or Y
        elseif o.which == "halfplane" then
          if hyp then return end
          Q0 = { 1, 0, 0 }; far = V.map(p, o.which) and Y or X
        else Q0 = { 0, 0, -1 } end
        if not hyp and X[3] < Y[3] and o.which ~= "halfplane" then far = Y end
        out:curve3(function(t) return vlin(1 - t, Q0, t, far) end,
          { base = "hyp projection", style = o.style, back = P.hidden, straight = true, n = 80, weight = 0.3 })
        local x, y = V.map(p, o.which)
        local r = V.occ(Y, false)
        if x and (r == 0 or P.hidden ~= false) then
          out:add(r > 0 and ("u" .. r .. "dots") or "dots", "\\node[hyp small dot," .. st(o.style) ..
            (r > 0 and ",hyp back dot" or "") .. "] at (" .. fmt(x) .. "," .. fmt(y) .. ") {};")
        end
      end
    end
  end
  function Hd.axes(o)
    if V.is3d then
      local hyp = V.model == "hyperboloid"
      local Lx = num(o.len) or 1.3
      local function ax(a, b, lab)
        out:curve3(function(t) return vlin(1 - t, a, t, b) end,
          { base = "hyp axis", style = o.style, back = P.hidden, straight = true, n = 100, weight = 0.3,
            node = "node[hyp axis label] {" .. lab .. "}" })
      end
      ax({ 0, 0, 0 }, { Lx, 0, 0 }, "$x$"); ax({ 0, 0, 0 }, { 0, Lx, 0 }, "$y$")
      ax({ 0, 0, hyp and -1.1 or 0 }, { 0, 0, V.top + 0.4 }, hyp and "$t$" or "$z$")
      if o.cone and hyp then
        local rr = V.tmax
        local co = { base = "hyp cone", back = P.hidden, n = 100, weight = 0.1 }
        out:curve3(function(t) return { rr * cos(2 * pi * t), rr * sin(2 * pi * t), rr } end, co)
        co.straight = true
        for _, ph in ipairs({ 0, pi / 2, pi, 3 * pi / 2 }) do
          out:curve3(function(t) return { t * rr * cos(ph), t * rr * sin(ph), t * rr } end, co)
        end
      end
    elseif V.box then
      local b = V.box
      local step = num(o.step) or 1
      local k = ceil(b[1] / V.unit / step)
      while k * step * V.unit <= b[3] + 1e-9 do
        local x = k * step * V.unit
        out:add("boundary", "\\draw[hyp tick] (" .. fmt(x) .. "," .. fmt(b[2]) .. ")--++(0,-0.08) node[below,hyp tick label] {$" ..
          fmt(k * step) .. "$};")
        k = k + 1
      end
    else
      out:add("plane0", "\\draw[hyp axis," .. st(o.style) .. "] (" .. fmt(-V.R) .. ",0)--(" .. fmt(V.R) .. ",0);")
      out:add("plane0", "\\draw[hyp axis," .. st(o.style) .. "] (0," .. fmt(-V.R) .. ")--(0," .. fmt(V.R) .. ");")
    end
  end
  function Hd.grid(o)
    local co = copts(o)
    co.weight = co.weight or 0.15
    local step = num(o.step) or 0.5
    local astep = num(o.astep) or 15
    local maxr = num(o.max) or 3
    if o.kind == "lines" then
      -- Geodaeten senkrecht zur reellen Achse (durch den Mittelpunkt) und Abstandslinien
      local axis = { C(-1), C(1) }
      local k = -floor(maxr / step)
      while k * step <= maxr + 1e-9 do
        local d = k * step
        local c = C(tanh(d / 2))
        -- Lot in c: Gerade durch c und c + i*eps
        local w = apply(Tinv(c), C(0, 0.5))
        local u, v = ends(c, w)
        out:curve(fsegment(u, v), 0, 1, co)
        if k ~= 0 then out:curve(fhyper(axis[1], axis[2], d), -1, 1, co)
        else out:curve(fsegment(axis[1], axis[2]), 0, 1, co) end
        k = k + 1
      end
    elseif o.kind == "strip" and V.model == "band" then
      -- Lote zur Mittelgeraden und Abstandslinien
      local b = V.box
      local k = ceil(b[1] / V.unit / step)
      while k * step * V.unit <= b[3] + 1e-9 do
        local x = k * step
        out:curve(function(t) return b2d({ x, t }) end, -pi / 2, pi / 2, co)
        k = k + 1
      end
      k = 0
      while k * step <= maxr + 1e-9 do -- Hoehe zum Abstand d: gd(d)
        local y = 2 * math.atan(tanh(k * step / 2))
        for _, yy in ipairs(k == 0 and { 0 } or { y, -y }) do
          out:curve(function(t) return b2d({ t, yy }) end, b[1] / V.unit, b[3] / V.unit, co)
        end
        k = k + 1
      end
    elseif o.kind == "horocycles" and V.model == "halfplane" then
      -- waagerechte Horozyklen und senkrechte Geodaeten
      local b = V.box
      local hs = num(o.hstep) or 1
      local k = ceil(b[1] / V.unit / hs)
      while k * hs * V.unit <= b[3] + 1e-9 do
        out:curve(fsegment(u2d({ k * hs, 0 }), ONE), 0, 1, co)
        k = k + 1
      end
      local kmin = ceil(log(max(V.ymax / V.unit * 0.04, 1e-3)) / step)
      local kmax = floor(log(V.ymax / V.unit) / step)
      local y = exp(kmin * step)
      for _ = kmin, kmax do
        local yy = y
        out:curve(function(t) return u2d({ t, yy }) end, b[1] / V.unit, b[3] / V.unit, co)
        y = y * exp(step)
      end
    else
      local center = o.center and interior(o.center) or ZERO
      local k = 1
      while k * step <= maxr + 1e-9 do
        local cc = copts(o); cc.weight = co.weight; cc.closed = true; cc.n = 24
        out:curve(fcircle(center, k * step), 0, 360, cc)
        k = k + 1
      end
      local a = 0
      while a < 360 - 1e-9 do
        local u = apply(Tinv(center), cexpi(a * rad))
        out:curve(fsegment(center, u), 0, 1, co)
        a = a + astep
      end
    end
  end
  -- Motiv: Befehlsliste einmal (Konstruktionen) bzw. je Abbildung (Zeichnen)
  local function isdraw(name) return S.draws[name] end
  function S.prepare(ops) for _, m in ipairs(ops) do if not isdraw(m[1]) then S.exec(m) end end end
  function S.motif(ops, g)
    local g0, c0 = S.g, out.coarse
    S.g = g0 and compose(g0, g) or g
    for _, m in ipairs(ops) do if isdraw(m[1]) then S.exec(m) end end
    S.g, out.coarse = g0, c0
  end
  function S.ring(list, on)
    local ring = {}
    for k = 1, #list do
      local seg = out:sample(fsegment(list[k], list[k % #list + 1]), 0, 1, { tol = 0.01, maxlen = 0.5, n = 1, on = on })
      for i = 1, #seg - 1 do ring[#ring + 1] = seg[i] end
    end
    return ring
  end
  function Hd.tiling(o)
    local p, q = floor(num(o.p) + 0.5), floor(num(o.q) + 0.5)
    local ok, list, verts, mids, gens, seen = pcall(tiling, p, q, o, keepfun(num(o.res) or 0.1, o.on))
    if not ok then warn(tostring(list)); return end
    -- Namen fuer die Ecken des Grundpolygons
    if o.name then
      for k = 1, p do setpt(o.name .. k, verts[k]) end
      setpt(o.name .. "0", ZERO)
    end
    if o.motif then S.prepare(o.motif) end
    local fills = o.fills or {}
    local nf = #fills
    if o.colorby == "neighbour" then neighbourcolors(list, seen, gens, nf) end
    local co = copts(o)
    for idx, e in ipairs(list) do
      local g = e.g
      local P_ = {}
      for k = 1, p do P_[k] = apply(g, verts[k]) end
      if nf > 0 and (o.polygons or (idx == 1 and o.base)) then
        local which
        if o.colorby == "parity" then which = g[5] and 2 or 1
        elseif o.colorby == "neighbour" then which = e.color
        else which = e.level % nf + 1 end
        out:fillring(S.ring(P_, o.on), fills[(which - 1) % nf + 1], { on = o.on, back = co.back })
      end
      -- Motive A und B (Dreiecke Mitte-Ecke-Kantenmitte)
      if o.motifA or o.motifB then
        for k = 1, p do
          local vk, mk, vk1 = P_[k], apply(g, mids[k]), P_[k % p + 1]
          for side = 0, 1 do
            local isA = (side == 0) ~= g[5]
            if isA and o.motifA or (not isA) and o.motifB then
              out:fillring(S.ring(side == 0 and { e.c, vk, mk } or { e.c, mk, vk1 }, o.on),
                isA and o.motifAstyle or o.motifBstyle, { on = o.on, back = co.back })
            end
          end
        end
      end
      if o.motif then out.coarse = idx > 1; S.motif(o.motif, g); out.coarse = nil end
      local isbase = idx == 1 and o.base
      if o.polygons or isbase then
        local cc = copts(o)
        cc.style = isbase and o.basestyle or o.style
        cc.weight, cc.tol, cc.maxlen, cc.n = 0.05, 0.01, 0.5, 1
        cc.layer = isbase and "front" or (o.layer or "front")
        if V.box or V.is3d then
          for k = 1, p do out:curve(fsegment(P_[k], P_[k % p + 1]), 0, 1, cc) end
        else
          out:add(cc.layer, "\\draw[" .. st(cc.style) .. "] " .. path(S.ring(P_, o.on)) .. "--cycle;")
        end
      end
    end
  end

  -- ---------------- Messen
  function Hd.dist(o)
    local a, b = getp(o.a), getp(o.b)
    if a and b then setval(o.name, dist(a, b)) end
  end
  function Hd.angleval(o)
    local a, b, c = getp(o.a), getp(o.b), getp(o.c)
    if a and b and c then setval(o.name, vangle(a, b, c)) end
  end
  function Hd.area(o)
    local list = {}
    for _, n in ipairs(o.pts) do local p = getp(n); if not p then return end; list[#list + 1] = p end
    local D = polyarea(list)
    setval(o.name, D * rad)       -- Flaeche (Kruemmung -1)
    setval(o.name .. "-defect", D)
    setval(o.name .. "-rad", D * rad)
  end
  function Hd.coords(o)
    local a = getp(o.a)
    if not a then return end
    local n = o.name
    local m = o.model or V.model
    if m == "klein" then local k = d2k(a); setval(n .. "-x", k[1]); setval(n .. "-y", k[2])
    elseif m == "halfplane" then
      if cabs2(csub(a, ONE)) < 1e-20 then setval(n .. "-x", INF); setval(n .. "-y", INF)
      else local w = d2u(a); setval(n .. "-x", w[1]); setval(n .. "-y", w[2]) end
    elseif m == "band" then
      if abs(abs(a[1]) - 1) < 1e-14 then setval(n .. "-x", a[1] > 0 and INF or -1e9); setval(n .. "-y", 0)
      else local b = d2b(a); setval(n .. "-x", b[1]); setval(n .. "-y", b[2]) end
    elseif m == "hemisphere" then
      local k = d2k(a); setval(n .. "-x", k[1]); setval(n .. "-y", k[2]); setval(n .. "-z", sqrt(max(0, 1 - cabs2(k))))
    elseif m == "hyperboloid" then
      local h = d2h(a)
      setval(n .. "-x", h[1]); setval(n .. "-y", h[2]); setval(n .. "-t", h[3])
    else setval(n .. "-x", a[1]); setval(n .. "-y", a[2]) end
    setval(n .. "-r", isideal(a) and INF or 2 * atanh(cabs(a)))
    local ph = carg(a) * deg
    if ph < 0 then ph = ph + 360 end
    setval(n .. "-phi", ph)
  end
  function Hd.tridata(o)
    local A, B, Cc = getp(o.a), getp(o.b), getp(o.c)
    if not (A and B and Cc) then return end
    local n = o.name
    local a, b, c = dist(B, Cc), dist(Cc, A), dist(A, B)
    local al, be, ga = vangle(B, A, Cc), vangle(A, B, Cc), vangle(A, Cc, B)
    setval(n .. "-a", a); setval(n .. "-b", b); setval(n .. "-c", c)
    setval(n .. "-alpha", al); setval(n .. "-beta", be); setval(n .. "-gamma", ga)
    local D = 180 - al - be - ga
    setval(n .. "-defect", D); setval(n .. "-area", D * rad)
    setval(n .. "-perimeter", a + b + c)
  end

  -- Zeichenbefehle: in Motiven abgebildet, ohne Loesung (skip) weggelassen
  S.draws = {}
  for n in ("line segment ray circle carc horocycle hypercycle polygon curve angle dot label tikz"):gmatch("%a+") do
    S.draws[n] = true
  end
  function S.exec(o)
    local h = Hd[o[1]]
    if o.skip and S.draws[o[1]] then return end
    if not h then warn("unbekannte Operation " .. tostring(o[1])); return end
    local ok, err = pcall(h, o)
    if not ok then warn("Fehler in " .. o[1] .. ": " .. tostring(err)) end
  end
  -- Werkzeuge fuer die Bibliotheken
  S.getp, S.getpole, S.interior, S.setpt, S.setval, S.setraw = getp, getpole, interior, setpt, setval, setraw
  S.copts, S.ptlist, S.frommodel, S.localscale, S.keepfun = copts, ptlist, frommodel, localscale, keepfun
  S.st, S.path, S.fmt, S.num, S.warn, S.polyring = st, path, fmt, num, warn, polyring
  for lib in tostring(P.libs or ""):gmatch("[%w]+") do
    local f = kpse.find_file("hhgym-hyperbolic-" .. lib .. ".lua", "lua")
    if f then dofile(f)(H, S) else warn("hhgym-hyperbolic-" .. lib .. ".lua fehlt") end
  end
  if V.is3d then -- welche Modellebenen gezeigt werden, bestimmt die Verdeckung
    local planes = {}
    for _, o in ipairs(P.ops or {}) do
      if o[1] == "modelplane" and (V.planeh[o.which] or (o.which == "halfplane" and V.model == "hemisphere")) then
        planes[o.which] = true
      end
    end
    V.setoccluders(planes)
  end
  for _, o in ipairs(P.ops or {}) do S.exec(o) end
  for _, k in ipairs(places and places:unused() or {}) do warn("pos/dist: keine Beschriftung " .. k) end
  -- Koordinaten aller Punkte: (geo-P), mit scene name auch (<name>-P)
  local names = {}
  for k in pairs(pts) do names[#names + 1] = k end
  table.sort(names)
  local coords = {}
  local function coordinate(k, x, y)
    if not x or abs(x) > 400 or abs(y) > 400 then return end
    for _, pre in ipairs({ "geo", P.scenename }) do
      coords[#coords + 1] = "\\coordinate (" .. pre .. "-" .. k .. ") at (" .. fmt(x) .. "," .. fmt(y) .. ");"
    end
  end
  coordinate("O", V.map(ZERO))
  for _, k in ipairs(names) do
    if pts[k].pole then coordinate(k, S.polexy(pts[k])) else coordinate(k, V.map(pts[k])) end
  end
  for _, c in ipairs(out.coords) do coords[#coords + 1] = c end
  out.coords = coords
  out:write(P.outfile, P.hash)
end

-- ---------------------------------------------------------------- Dreiecksaufloesung
-- Seiten a, b, c (hyperbolische Laenge), Winkel alpha, beta, gamma (Grad)
local function ang_sss(x, y, z) -- Winkel gegenueber x
  return math.acos(clamp((cosh(y) * cosh(z) - cosh(x)) / (sinh(y) * sinh(z)))) * deg
end
local function side_aaa(X, Y, Z) -- Seite gegenueber Winkel X
  return acosh((cos(X * rad) + cos(Y * rad) * cos(Z * rad)) / (sin(Y * rad) * sin(Z * rad)))
end
local function solve_canon(kind, x, y, z)
  if kind == "SSS" then
    return { { x, y, z, ang_sss(x, y, z), ang_sss(y, z, x), ang_sss(z, x, y) } }
  elseif kind == "AAA" then
    if x + y + z >= 180 then return {} end
    return { { side_aaa(x, y, z), side_aaa(y, z, x), side_aaa(z, x, y), x, y, z } }
  elseif kind == "SAS" then -- s2=x, s3=y, A1=z
    local s1 = acosh(cosh(x) * cosh(y) - sinh(x) * sinh(y) * cos(z * rad))
    return { { s1, x, y, ang_sss(s1, x, y), ang_sss(x, y, s1), ang_sss(y, s1, x) } }
  elseif kind == "ASA" then -- A2=x, A3=y, s1=z
    local A1 = math.acos(clamp(-cos(x * rad) * cos(y * rad) + sin(x * rad) * sin(y * rad) * cosh(z))) * deg
    if A1 + x + y >= 180 then return {} end
    return { { side_aaa(A1, x, y), side_aaa(x, y, A1), side_aaa(y, A1, x), A1, x, y } }
  elseif kind == "SSA" then -- s1=x, s2=y, A1=z -> Winkel A2 gegenueber s2 (Sinussatz)
    local sB = sinh(y) * sin(z * rad) / sinh(x)
    if sB > 1 + 1e-12 then return {} end
    local res = {}
    local B1 = math.asin(clamp(sB)) * deg
    for _, B in ipairs({ B1, 180 - B1 }) do
      if z + B < 180 then
        -- Seite s3 aus Kosinussatz: cosh x = cosh y cosh s3 - sinh y sinh s3 cos A1 (Newton/Bisektion)
        local function f(s3) return cosh(y) * cosh(s3) - sinh(y) * sinh(s3) * cos(z * rad) - cosh(x) end
        -- nach Winkelsumme: Winkel A3 bestimmen ueber Kosinussatz der Winkel
        local A3 = nil
        local s3 = side_aaa
        -- gamma ueber: cos s1... einfacher: A3 aus A1, A2 und s3 unbekannt -> Wurzeln von f suchen
        local roots = {}
        local prev, pv = 1e-6, f(1e-6)
        for i = 1, 4000 do
          local t = i * 0.005
          local v = f(t)
          if (pv <= 0 and v >= 0) or (pv >= 0 and v <= 0) then
            local lo, hi = prev, t
            for _ = 1, 60 do
              local m = (lo + hi) / 2
              if (f(lo) <= 0) == (f(m) <= 0) then lo = m else hi = m end
            end
            roots[#roots + 1] = (lo + hi) / 2
          end
          prev, pv = t, v
        end
        for _, r in ipairs(roots) do
          local Bc = ang_sss(y, r, x)
          if abs(Bc - B) < 1e-5 then
            res[#res + 1] = { x, y, r, z, Bc, ang_sss(r, x, y) }
          end
        end
        _ = A3; _ = s3
      end
    end
    return res
  elseif kind == "AAS" then -- A1=x, A2=y, s1=z
    local sb = sinh(z) * sin(y * rad) / sin(x * rad)
    local s2 = asinh(sb)
    local res = {}
    -- A3 aus Winkelkosinussatz mit s3 unbekannt: probiere ueber SAS-Konsistenz
    for _, cand in ipairs({ s2 }) do
      -- dritte Seite ueber Bisektion: cos A1 = -cos A2 cos A3 + sin A2 sin A3 cosh s1
      local function g(A3) return -cos(y * rad) * cos(A3 * rad) + sin(y * rad) * sin(A3 * rad) * cosh(z) - cos(x * rad) end
      local prev, pv = 1e-6, g(1e-6)
      for i = 1, 3600 do
        local t = i * 0.05
        local v = g(t)
        if t < 180 and ((pv <= 0 and v >= 0) or (pv >= 0 and v <= 0)) then
          local lo, hi = prev, t
          for _ = 1, 60 do
            local m = (lo + hi) / 2
            if (g(lo) <= 0) == (g(m) <= 0) then lo = m else hi = m end
          end
          local A3 = (lo + hi) / 2
          if x + y + A3 < 180 then
            res[#res + 1] = { side_aaa(x, y, A3), side_aaa(y, A3, x), side_aaa(A3, x, y), x, y, A3 }
          end
        end
        prev, pv = t, v
      end
      _ = cand
    end
    return res
  end
end
local function valid(t)
  for i = 1, 3 do if not (t[i] > 1e-9 and t[i] < 1e6) or t[i] ~= t[i] then return false end end
  for i = 4, 6 do if not (t[i] > 1e-9 and t[i] < 180 - 1e-9) or t[i] ~= t[i] then return false end end
  if t[4] + t[5] + t[6] >= 180 - 1e-9 then return false end
  for i = 1, 3 do
    local j, k = i % 3 + 1, (i + 1) % 3 + 1
    local lhs = cosh(t[i])
    local rhs = cosh(t[j]) * cosh(t[k]) - sinh(t[j]) * sinh(t[k]) * cos(t[i + 3] * rad)
    if abs(lhs - rhs) > 1e-6 * max(1, lhs) then return false end
  end
  return true
end
function H.solve(G)
  local keys = { "a", "b", "c", "alpha", "beta", "gamma" }
  local given = {}
  for i, k in ipairs(keys) do if G[k] and G[k] ~= "" then given[i] = num(G[k]) end end
  local perms = { { 1, 2, 3 }, { 2, 3, 1 }, { 3, 1, 2 }, { 1, 3, 2 }, { 3, 2, 1 }, { 2, 1, 3 } }
  local patterns = {
    { "SSS", { 1, 2, 3 } }, { "AAA", { 4, 5, 6 } }, { "SAS", { 2, 3, 4 } },
    { "ASA", { 5, 6, 1 } }, { "SSA", { 1, 2, 4 } }, { "AAS", { 4, 5, 1 } },
  }
  local count = 0
  for _ in pairs(given) do count = count + 1 end
  if count ~= 3 then error("hhgym-hyperbolic: genau drei Groessen angeben") end
  for _, perm in ipairs(perms) do
    local function orig(ci) if ci <= 3 then return perm[ci] else return perm[ci - 3] + 3 end end
    for _, pat in ipairs(patterns) do
      local ok = true
      local vals = {}
      for j, ci in ipairs(pat[2]) do
        local v = given[orig(ci)]
        if v == nil then ok = false break end
        vals[j] = v
      end
      if ok then
        local sols = {}
        for _, t in ipairs(solve_canon(pat[1], vals[1], vals[2], vals[3]) or {}) do
          if valid(t) then
            local r = {}
            for ci = 1, 6 do r[keys[orig(ci)]] = t[ci] end
            sols[#sols + 1] = r
          end
        end
        return sols, pat[1]
      end
    end
  end
  error("hhgym-hyperbolic: Kombination der Angaben nicht erkannt")
end
function H.runsolve(G)
  local ok, sols = pcall(H.solve, G)
  local f = assert(io.open(G.outfile, "w"))
  f:write("\\hhgymcachedhash{" .. G.hash .. "}%\n")
  local digits = num(G.digits) or 2
  local function def(n, v, int)
    f:write("\\expandafter\\gdef\\csname geo@val@" .. n .. "\\endcsname{" ..
      (int and tostring(v) or string.format("%." .. digits .. "f", v)) .. "}%\n")
    f:write("\\expandafter\\gdef\\csname geo@raw@" .. n .. "\\endcsname{" ..
      string.format("%.10g", v) .. "}%\n")
  end
  if not ok then
    f:write("\\PackageWarning{hhgym-hyperbolic}{" .. tostring(sols):gsub("[\\{}]", "") .. "}%\n")
    def(G.name .. "-solutions", 0, true)
  else
    def(G.name .. "-solutions", #sols, true)
    for i, s in ipairs(sols) do
      local n = (i == 1) and G.name or (G.name .. i)
      for k, v in pairs(s) do def(n .. "-" .. k, v) end
      local D = 180 - s.alpha - s.beta - s.gamma
      def(n .. "-defect", D); def(n .. "-area", D * rad)
    end
  end
  f:write("\\endinput\n")
  f:close()
end

-- Hilfen fuer Tests und die Lua-Schnittstelle
H.d2k, H.k2d, H.d2u, H.u2d, H.d2h, H.h2d = d2k, k2d, d2u, u2d, d2h, h2d
H.dist, H.midpoint, H.vangle, H.reflection, H.apply = dist, midpoint, vangle, reflection, apply
H.planes, H.circleplane, H.lineplane = planes, circleplane, lineplane
H.d2b, H.b2d, H.ends, H.linemid, H.compose, H.inverse, H.IDENT = d2b, b2d, ends, linemid, compose, inverse, IDENT
H.rotation, H.translation, H.T, H.Tinv, H.rot, H.normmob = rotation, translation, T, Tinv, rot, normmob
H.fsegment, H.fcircle, H.fhoro, H.fhyper, H.fsmooth = fsegment, fcircle, fhoro, fhyper, fsmooth
H.enumerate, H.tiling, H.neighbourcolors, H.key = enumerate, tiling, neighbourcolors, key
H.isideal, H.sinh, H.cosh, H.tanh, H.acosh, H.atanh = isideal, sinh, cosh, tanh, acosh, atanh

return H

