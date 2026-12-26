-- hhgym-conics.lua -- Rechenkern von hhgym-conics (Kegelschnitte und Quadriken)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Aufruf aus TeX:  C.run{cmd=..., objs={...}, scene=..., hash=..., outfile=...}
-- Das Ergebnis ist eine TeX-Datei mit TikZ/PGF-Code, die hhgym-conics.sty liest.
--
-- Aufbau
--   1. Hilfsfunktionen (Optionen, Zahlen, Vektoren, Ausgabe)
--   2. curves: allgemeine Werkzeuge fuer Parameterkurven (Tangente,
--      Kruemmung, Evolute, Abschneiden).  Bewusst unabhaengig gehalten, damit
--      ein spaeteres Paket hhgym-curves sie uebernehmen kann.
--   3. conic: ebene Kegelschnitte (Normalform <-> allgemeine Gleichung)
--   4. 2D-Befehle \conic und \dandelinsection
--   5. 3D-Szene: Quadriken, Ebenen, Schnitte, Kurven, Punkte, Dandelin
--   6. Bibliotheken: hhgym-conics-<bib>.lua liefern function(C, H); H (C.h)
--      sind die Hilfsfunktionen des Kerns.  Sie tragen 2D-Befehle in C.cmds
--      und Szenenobjekte als Scene:obj_<art> ein.
--
-- Benannte Kegelschnitte: \conic[name=K,...] und die Bibliotheken melden mit
-- \cq@reg ihre Gleichung an TeX; spaetere Befehle derselben Gruppe bekommen sie
-- als spec.defs zurueck und duerfen sie mit ihrem Namen benutzen.

local C = {}
local sqrt, abs, floor = math.sqrt, math.abs, math.floor
local sin, cos, atan2 = math.sin, math.cos, math.atan
local rad, deg, pi = math.rad, math.deg, math.pi
local huge = math.huge

------------------------------------------------------------------------
-- 1. Hilfsfunktionen
------------------------------------------------------------------------
local warnings = {}
local function warn(s) warnings[#warnings+1] = s end

local K = require("hhgym-base")
local Vec = require("hhgym-base-vec")
local View = require("hhgym-base-view")
local Pl = require("hhgym-base-place")
local trim, split_top, strip_braces, parse_opts = K.trim, K.splittop, K.stripbraces, K.parse

-- Rechnen mit Ausdruecken (Winkel in Grad wie in TikZ)
local mathenv = K.degenv
local function num(v, default)
  if v == nil or v == true then return default end
  v = trim(tostring(v))
  if v == "" then return default end
  local x, err = K.eval(v, mathenv)
  if x then return x end
  warn("Ausdruck '" .. v .. "' nicht auswertbar")
  return default
end

local function numlist(v)
  local out = {}
  if v == nil or v == true then return out end
  for _, x in ipairs(split_top(strip_braces(v))) do
    if trim(x) ~= "" then out[#out+1] = num(x, 0) end
  end
  return out
end

local function point(v)
  if v == nil or v == true then return nil end
  v = trim(v)
  local inner = v:match("^%((.*)%)$")
  if not inner then inner = v end
  local p = {}
  for _, x in ipairs(split_top(inner)) do p[#p+1] = num(x, 0) end
  return p
end

local function pointlist(v)
  local out = {}
  if v == nil or v == true then return out end
  for p in strip_braces(v):gmatch("%b()") do out[#out+1] = point(p) end
  return out
end

local bool = K.bool

-- Wert einer Anzeige-Option: nil/false -> aus; true -> an; sonst Stil
local function showopt(v)
  if v == nil then return nil end
  if v == true then return "" end
  local s = trim(v)
  if s == "false" or s == "none" then return nil end
  if s == "true" then return "" end
  return s
end

local fmt = K.fmt
local function fmt3(x)
  if x ~= x then x = 0 end
  local s = string.format("%.3f", x)
  if s == "-0.000" then s = "0.000" end
  return s
end

-- Vektoren (3D)
local function v3(x, y, z) return { x or 0, y or 0, z or 0 } end
local add, sub, dot, cross, norm = Vec.add, Vec.sub, Vec.dot, Vec.cross, Vec.norm
local function mul(a, s) return Vec.scale(s, a) end
local function unit(a) local n = norm(a) if n < 1e-15 then return v3(0,0,0) end return mul(a, 1/n) end
local function lerp(a, b, s) return add(a, mul(sub(b, a), s)) end

-- 3x3-Matrizen
local matmul, transpose, matvec, det3 = Vec.matmul, Vec.transpose, Vec.matvec, Vec.det
local rotmatrix = Vec.rotxyz

-- Ausgabe
local out = {}
local function emit(s) out[#out+1] = s end
local function setvalue(name, key, val)
  emit("\\cq@setvalue{" .. name .. "}{" .. key .. "}{" .. tostring(val) .. "}")
end

------------------------------------------------------------------------
-- 2. curves: Werkzeuge fuer ebene Parameterkurven (Kurvenkern hhgym-base-curves)
------------------------------------------------------------------------
local curves = require("hhgym-base-curves")
C.curves = curves

------------------------------------------------------------------------
-- 3. conic: ebene Kegelschnitte
--    Normalform im lokalen System (x-Achse = Hauptachse):
--      Ellipse   x^2/a^2 + y^2/b^2 = 1        Punkt(t) = (a cos t, b sin t)
--      Hyperbel  x^2/a^2 - y^2/b^2 = 1        Punkt(t) = (a/cos t, b tan t)
--                (t in (-90,90): rechter Ast, t in (90,270): linker Ast)
--      Parabel   y^2 = 2 p x                  Punkt(t) = (t^2/(2p), t)
------------------------------------------------------------------------
local conic = {}
C.conic = conic
local Conic = {}
Conic.__index = Conic

function conic.new(kind, cx, cy, ang, a, b, p)
  local K = setmetatable({ kind = kind, cx = cx, cy = cy, ang = ang, a = a, b = b, p = p }, Conic)
  if kind == "ellipse" and b > a then
    K.a, K.b = b, a; K.ang = ang + pi/2
  end
  K.ca, K.sa = cos(K.ang), sin(K.ang)
  if kind == "ellipse" then
    K.c = sqrt(math.max(K.a^2 - K.b^2, 0)); K.e = K.c / K.a
    K.circle = K.c < 1e-9 * K.a
  elseif kind == "hyperbola" then
    K.c = sqrt(K.a^2 + K.b^2); K.e = K.c / K.a
  else
    K.c = K.p / 2; K.e = 1
  end
  return K
end

function Conic:toworld(x, y)
  return { self.cx + x*self.ca - y*self.sa, self.cy + x*self.sa + y*self.ca }
end
function Conic:tolocal(X, Y)
  local dx, dy = X - self.cx, Y - self.cy
  return dx*self.ca + dy*self.sa, -dx*self.sa + dy*self.ca
end
function Conic:localpoint(t)
  if self.kind == "ellipse" then
    return self.a*cos(rad(t)), self.b*sin(rad(t))
  elseif self.kind == "hyperbola" then
    return self.a/cos(rad(t)), self.b*math.tan(rad(t))
  else
    return t*t/(2*self.p), t
  end
end
function Conic:point(t) return self:toworld(self:localpoint(t)) end
function Conic:fn() return function(t) return self:point(t) end end
-- Schrittweite fuer numerische Ableitungen
function Conic:h() if self.kind == "parabola" then return 1e-3*self.p else return 1e-2 end end

-- allgemeine Gleichung A x^2 + B xy + C y^2 + D x + E y + F = 0
function Conic:general()
  local Ql
  if self.kind == "ellipse" then Ql = { {1/self.a^2,0,0}, {0,1/self.b^2,0}, {0,0,-1} }
  elseif self.kind == "hyperbola" then Ql = { {1/self.a^2,0,0}, {0,-1/self.b^2,0}, {0,0,-1} }
  else Ql = { {0,0,-self.p}, {0,1,0}, {-self.p,0,0} } end
  local c, s = self.ca, self.sa
  local T = { {c, s, -(c*self.cx + s*self.cy)}, {-s, c, s*self.cx - c*self.cy}, {0,0,1} }
  local Q = matmul(transpose(T), matmul(Ql, T))
  -- normieren: groesster Koeffizient 1
  local m = 0
  for i = 1, 3 do for j = 1, 3 do m = math.max(m, abs(Q[i][j])) end end
  for i = 1, 3 do for j = 1, 3 do Q[i][j] = Q[i][j] / m end end
  self.Q = Q
  return Q[1][1], 2*Q[1][2], Q[2][2], 2*Q[1][3], 2*Q[2][3], Q[3][3]
end
function Conic:matrix() if not self.Q then self:general() end return self.Q end
function Conic:eval(X, Y)
  local Q = self:matrix()
  local v = { X, Y, 1 }
  return dot(v, matvec(Q, v))
end

-- Schnitt einer Geraden P + s d mit dem Kegelschnitt -> Liste von s
function Conic:intersect_line(P, d)
  local Q = self:matrix()
  local p = { P[1], P[2], 1 }; local dd = { d[1], d[2], 0 }
  local A = dot(dd, matvec(Q, dd))
  local B = 2 * dot(p, matvec(Q, dd))
  local Cc = dot(p, matvec(Q, p))
  if abs(A) < 1e-12 then
    if abs(B) < 1e-12 then return {} end
    return { -Cc/B }
  end
  local D = B*B - 4*A*Cc
  if D < -1e-12 then return {} end
  D = sqrt(math.max(D, 0))
  return { (-B - D)/(2*A), (-B + D)/(2*A) }
end

-- Polare eines Punktes (homogene Gerade l1 x + l2 y + l3 = 0)
function Conic:polar(P)
  local Q = self:matrix()
  return matvec(Q, { P[1], P[2], 1 })
end

-- Parameter des Kurvenpunkts, der (X,Y) am naechsten liegt (fuer Beruehrpunkte)
function Conic:param_of(X, Y)
  local x, y = self:tolocal(X, Y)
  if self.kind == "ellipse" then return deg(atan2(y/self.b, x/self.a))
  elseif self.kind == "hyperbola" then
    local t = deg(math.atan(y/self.b * self.a / x))
    if x < 0 then t = t + 180 end
    return t
  else return y end
end

-- Hauptachse zwischen -90 (ausschliesslich) und 90 Grad, damit F1, S1 links liegen
local function upright(K)
  local w = K.ang
  while w > pi/2 + 1e-12 do w = w - pi end
  while w <= -pi/2 + 1e-12 do w = w + pi end
  K.ang, K.ca, K.sa = w, cos(w), sin(w)
  return K
end
-- Klassifikation der allgemeinen Gleichung
function conic.classify(A, B, Cq, D, E, F)
  local s = math.max(abs(A), abs(B), abs(Cq), abs(D), abs(E), abs(F))
  if s < 1e-300 then return nil, "zero" end
  A, B, Cq, D, E, F = A/s, B/s, Cq/s, D/s, E/s, F/s
  local Q = { {A, B/2, D/2}, {B/2, Cq, E/2}, {D/2, E/2, F} }
  local Det = det3(Q)
  local delta = A*Cq - B*B/4
  local R = sqrt(((A - Cq)/2)^2 + (B/2)^2)
  local lp, lm = (A + Cq)/2 + R, (A + Cq)/2 - R
  local th = 0.5 * atan2(B, A - Cq)
  local tol = 1e-9
  if abs(delta) > tol then
    local cx = (-D/2*Cq + E/2*B/2) / delta
    local cy = (-E/2*A + D/2*B/2) / delta
    local Fp = F + (D*cx + E*cy)/2
    if abs(Fp) < 1e-10 then return nil, (delta > 0) and "point" or "lines", { cx = cx, cy = cy } end
    if delta > 0 then
      if Fp * lp > 0 then return nil, "imaginary" end
      return upright(conic.new("ellipse", cx, cy, th, sqrt(-Fp/lp), sqrt(-Fp/lm)))
    else
      local r1, r2 = -Fp/lp, -Fp/lm
      if r1 > 0 then return upright(conic.new("hyperbola", cx, cy, th, sqrt(r1), sqrt(-r2)))
      else return upright(conic.new("hyperbola", cx, cy, th + pi/2, sqrt(r2), sqrt(-r1))) end
    end
  else
    if abs(Det) < 1e-12 then return nil, "parallel" end
    local lam = A + Cq
    local wa = (lam * lp > 0 and abs(lp) > abs(lm)) and th or th + pi/2
    if abs(lp) >= abs(lm) then wa = th else wa = th + pi/2 end
    local w = { cos(wa), sin(wa) }
    local u = { -w[2], w[1] }
    local gu, gw = D*u[1] + E*u[2], D*w[1] + E*w[2]
    if abs(gu) < 1e-12 then return nil, "parallel" end
    local r0 = -gw / (2*lam)
    local s0 = (lam*r0*r0 - F) / gu
    local k = -lam / gu
    local vx, vy = s0*u[1] + r0*w[1], s0*u[2] + r0*w[2]
    local ax = k > 0 and atan2(u[2], u[1]) or atan2(-u[2], -u[1])
    return conic.new("parabola", vx, vy, ax, nil, nil, 1/(2*abs(k)))
  end
end

-- symmetrische Matrix <-> Koeffizienten A..F
local function coeffs(Q) return { Q[1][1], 2*Q[1][2], Q[2][2], 2*Q[1][3], 2*Q[2][3], Q[3][3] } end
local function matrix(c)
  local m = 0
  for i = 1, 6 do m = math.max(m, abs(c[i] or 0)) end
  if m == 0 then m = 1 end
  local A, B, Cq, D, E, F = (c[1] or 0)/m, (c[2] or 0)/m, (c[3] or 0)/m, (c[4] or 0)/m, (c[5] or 0)/m, (c[6] or 0)/m
  return { {A, B/2, D/2}, {B/2, Cq, E/2}, {D/2, E/2, F} }
end
local function adjugate(M)
  local function c(i, j, k, l) return M[i][k]*M[j][l] - M[i][l]*M[j][k] end
  return { { c(2,3,2,3), -c(1,3,2,3), c(1,2,2,3) },
           { -c(2,3,1,3), c(1,3,1,3), -c(1,2,1,3) },
           { c(2,3,1,2), -c(1,3,1,2), c(1,2,1,2) } }
end
-- Gleichung durch fuenf Punkte (homogen): Nullraum der 5x6-Matrix ueber Minoren
local function through5(P)
  local rows = {}
  for i = 1, 5 do local x, y, w = P[i][1], P[i][2], P[i][3] or 1
    rows[i] = { x*x, x*y, y*y, x*w, y*w, w*w } end
  local function det5(M)
    local d = 1
    for c = 1, 5 do
      local piv, best = c, abs(M[c][c])
      for r = c+1, 5 do if abs(M[r][c]) > best then piv, best = r, abs(M[r][c]) end end
      if best < 1e-300 then return 0 end
      if piv ~= c then M[piv], M[c] = M[c], M[piv]; d = -d end
      d = d * M[c][c]
      for r = c+1, 5 do
        local f = M[r][c] / M[c][c]
        for j = c, 5 do M[r][j] = M[r][j] - f*M[c][j] end
      end
    end
    return d
  end
  local coef = {}
  for k = 1, 6 do
    local M = {}
    for i = 1, 5 do M[i] = {} local jj = 0
      for j = 1, 6 do if j ~= k then jj = jj + 1; M[i][jj] = rows[i][j] end end end
    coef[k] = ((k % 2 == 1) and 1 or -1) * det5(M)
  end
  return coef
end
-- Gerade durch zwei Punkte, normiert (l1^2 + l2^2 = 1)
local function normline(l)
  local n = sqrt(l[1]^2 + l[2]^2)
  if n < 1e-300 then return l end
  return { l[1]/n, l[2]/n, l[3]/n }
end
local function joinline(P, Q)
  return normline(cross({ P[1], P[2], P[3] or 1 }, { Q[1], Q[2], Q[3] or 1 }))
end

-- Registrierte Kegelschnitte (spec.defs): name -> { q = {A..F}, tr = {t1,t2}, br = 'both',
--   k = {Art, cx, cy, Winkel, a, b, p} }
-- Eintrag E: E.Q Matrix, E.K Kegelschnitt oder nil (entartet, E.why), E.tr, E.br
local registry = {}
local conic_from_opts
local function entry(c, info)
  local E = { Q = matrix(c), tr = info and info.tr or {}, br = info and info.br }
  if info and info.k then                       -- Lage unveraendert (Parameter t bleibt gleich)
    local k = info.k
    E.K = conic.new(k[1], k[2], k[3], k[4], k[5], k[6], k[7])
  else E.K, E.why = conic.classify(c[1], c[2], c[3], c[4], c[5], c[6]) end
  return E
end
local function getconic(s)
  s = trim(s or "")
  if registry[s] then
    local r = registry[s]
    if not r.entry then r.entry = entry(r.q, r) end
    return r.entry, s
  end
  if s:find("=") then
    local m = parse_opts(strip_braces(s)).map
    local K, why, c = conic_from_opts(m)
    if K then return { Q = K:matrix(), K = K, tr = numlist(m["t range"] or m.range), br = m.branches and trim(m.branches) }, m.name end
    if c then return entry(c), m.name end
    warn("Kegelschnitt " .. s .. ": " .. tostring(why)); return nil
  end
  warn("Kegelschnitt '" .. s .. "' unbekannt (\\conic[name=...] in derselben Gruppe?)")
  return nil
end
local function register(name, Q, tr, br)          -- Q: Matrix oder Kegelschnitt
  local K = Q.kind and Q
  local c = coeffs(K and K:matrix() or Q)
  for i = 1, 6 do c[i] = string.format("%.15g", c[i]) end
  local t = ""
  if tr and tr[1] and tr[2] then t = t .. ",tr={" .. string.format("%.10g,%.10g", tr[1], tr[2]) .. "}" end
  if br then t = t .. ",br='" .. br .. "'" end
  if K then
    t = t .. string.format(",k={'%s',%.15g,%.15g,%.15g,", K.kind, K.cx, K.cy, K.ang)
      .. (K.kind == "parabola" and string.format("nil,nil,%.15g}", K.p) or string.format("%.15g,%.15g}", K.a, K.b))
  end
  emit("\\cq@reg{" .. name .. "}{q={" .. table.concat(c, ",") .. "}" .. t .. "}")
end

-- Kegelschnitt aus Optionen
function conic_from_opts(map)
  local kind = map.type and trim(map.type) or nil
  local rot = rad(num(map.rotate, 0))
  if map.equation then
    local c = numlist(map.equation)
    for i = 1, 6 do c[i] = c[i] or 0 end
    local K, why = conic.classify(c[1], c[2], c[3], c[4], c[5], c[6])
    return K, why, c
  elseif map.of then
    local E = getconic(map.of)
    if not E then return nil, "none" end
    if not E.K then return nil, E.why, coeffs(E.Q) end
    local K = E.K
    if map["t range"] == nil and E.tr[1] then map["t range"] = E.tr[1] .. "," .. E.tr[2] end
    if map.branches == nil and E.br then map.branches = E.br end
    if bool(map.centered, false) then
      return conic.new(K.kind, 0, 0, rot, K.a, K.b, K.p)
    end
    return K
  elseif map.through then
    local P = pointlist(map.through)
    if #P < 5 then return nil, "need 5 points" end
    local c = through5(P)
    local K, why = conic.classify(table.unpack(c))
    return K, why, c
  elseif map["tangent to"] then
    -- fuenf Tangenten: duale Aufgabe (Geraden als Punkte), dann zurueck
    local P = pointlist(map["tangent to"])
    if #P < 10 then return nil, "need 5 lines (10 points)" end
    local L = {}
    for i = 1, 5 do L[i] = joinline(P[2*i-1], P[2*i]) end
    local c = coeffs(adjugate(matrix(through5(L))))
    local K, why = conic.classify(table.unpack(c))
    return K, why, c
  elseif map.focus and map.directrix then
    local F = point(map.focus)
    local L = pointlist(map.directrix)
    local e = num(map.e, 1)
    local d = unit(sub(L[2], L[1])); local n = { -d[2], d[1] }
    local off = n[1]*L[1][1] + n[2]*L[1][2]
    -- (x-fx)^2+(y-fy)^2 - e^2 (n1 x + n2 y - off)^2 = 0
    local e2 = e*e
    local A = 1 - e2*n[1]^2
    local B = -2*e2*n[1]*n[2]
    local Cq = 1 - e2*n[2]^2
    local D = -2*F[1] + 2*e2*off*n[1]
    local E = -2*F[2] + 2*e2*off*n[2]
    local Ff = F[1]^2 + F[2]^2 - e2*off*off
    return conic.classify(A, B, Cq, D, E, Ff)
  elseif map.foci then
    local P = pointlist(map.foci)
    local F1, F2 = P[1], P[2]
    local cx, cy = (F1[1]+F2[1])/2, (F1[2]+F2[2])/2
    local c = sqrt((F2[1]-F1[1])^2 + (F2[2]-F1[2])^2) / 2
    local ang = atan2(F2[2]-F1[2], F2[1]-F1[1])
    local a = num(map.a, nil)
    if not a then
      local e = num(map.e, 0.5)
      a = c / e
      if not kind then kind = e < 1 and "ellipse" or "hyperbola" end
    end
    kind = kind or "ellipse"
    if kind == "hyperbola" then
      if a >= c then return nil, "a >= c" end
      return conic.new("hyperbola", cx, cy, ang, a, sqrt(c*c - a*a))
    else
      if a <= c then return nil, "a <= c" end
      return conic.new("ellipse", cx, cy, ang, a, sqrt(a*a - c*c))
    end
  end
  kind = kind or "ellipse"
  local ctr = point(map.center) or point(map.vertex) or { 0, 0 }
  if kind == "circle" then
    local r = num(map.radius or map.r or map.a, 1)
    return conic.new("ellipse", ctr[1], ctr[2], rot, r, r)
  elseif kind == "ellipse" or kind == "hyperbola" then
    local a = num(map.a, nil)
    local b = num(map.b, nil)
    local c = num(map.c, nil)
    local e = num(map.e, nil)
    if not c and e and a then c = a*e end
    if a and not b and c then b = (kind == "ellipse") and sqrt(math.max(a*a - c*c, 1e-12)) or sqrt(c*c + a*a) end
    if not a and b and c then a = (kind == "ellipse") and sqrt(b*b + c*c) or sqrt(math.max(c*c - b*b, 1e-12)) end
    if not a and b and e then
      if kind == "ellipse" then a = b / sqrt(1 - e*e) else a = b / sqrt(e*e - 1) end
    end
    a = a or 2; b = b or (kind == "ellipse" and 1 or 1)
    if kind == "hyperbola" and map.b == nil and map.c == nil and map.e == nil then b = a end
    return conic.new(kind, ctr[1], ctr[2], rot, a, b)
  elseif kind == "parabola" then
    local p = num(map.p, nil)
    if not p and map.f then p = 2*num(map.f, 0.5) end
    return conic.new("parabola", ctr[1], ctr[2], rot, nil, nil, p or 1)
  end
  return nil, "unknown type " .. kind
end
C.conic_from_opts = conic_from_opts

local typenames = {
  secant = { "secant", "Sekante" }, tangent = { "tangent", "Tangente" }, passing = { "passing line", "Passante" },
  ellipse = { "ellipse", "Ellipse" }, circle = { "circle", "Kreis" },
  hyperbola = { "hyperbola", "Hyperbel" }, parabola = { "parabola", "Parabel" },
  lines = { "pair of lines", "Geradenpaar" }, parallel = { "parallel lines", "Parallelenpaar" },
  point = { "point", "Punkt" }, imaginary = { "empty", "leer" }, none = { "empty", "leer" },
}
local function kindname(K)
  if K.kind == "ellipse" and K.circle then return "circle" end
  return K.kind
end

-- Normalform als LaTeX-Text
local function normalform(K)
  local function q(x)
    local s = fmt(x)
    return s
  end
  if K.kind == "ellipse" then
    if K.circle then return "x^2+y^2=" .. q(K.a^2) end
    return "\\frac{x^2}{" .. q(K.a^2) .. "}+\\frac{y^2}{" .. q(K.b^2) .. "}=1"
  elseif K.kind == "hyperbola" then
    return "\\frac{x^2}{" .. q(K.a^2) .. "}-\\frac{y^2}{" .. q(K.b^2) .. "}=1"
  else
    return "y^2=" .. q(2*K.p) .. "\\,x"
  end
end

local function generalform(K)
  local A, B, Cq, D, E, F = K:general()
  -- schoener: so skalieren, dass x^2 bzw. y^2 den Faktor 1 hat
  local s = abs(A) > 1e-9 and A or (abs(Cq) > 1e-9 and Cq or 1)
  local c = { A/s, B/s, Cq/s, D/s, E/s, F/s }
  local names = { "x^2", "xy", "y^2", "x", "y", "" }
  local res = ""
  for i = 1, 6 do
    if abs(c[i]) > 1e-9 then
      local v = c[i]
      local sgn = v < 0 and "-" or (res == "" and "" or "+")
      local av = abs(v)
      local coef = (abs(av - 1) < 1e-9 and names[i] ~= "") and "" or fmt(av)
      res = res .. sgn .. coef .. names[i]
    end
  end
  if res == "" then res = "0" end
  return res .. "=0"
end

local function set_conic_values(name, K)
  local kn = kindname(K)
  setvalue(name, "type", typenames[kn][1])
  setvalue(name, "typ", typenames[kn][2])
  setvalue(name, "a", fmt(K.a or 0))
  setvalue(name, "b", fmt(K.b or 0))
  setvalue(name, "c", fmt(K.c or 0))
  setvalue(name, "e", fmt(K.e))
  setvalue(name, "p", fmt(K.p or ((K.kind ~= "parabola") and K.b^2/K.a or 0)))
  setvalue(name, "cx", fmt(K.cx)); setvalue(name, "cy", fmt(K.cy))
  setvalue(name, "angle", fmt(deg(K.ang)))
  setvalue(name, "normalform", normalform(K))
  setvalue(name, "equation", generalform(K))
  if K.kind == "ellipse" then
    setvalue(name, "area", fmt(pi*K.a*K.b))
    -- Umfang numerisch
    local L, n, prev = 0, 2000, K:point(0)
    for i = 1, n do local q = K:point(360*i/n); L = L + sqrt((q[1]-prev[1])^2 + (q[2]-prev[2])^2); prev = q end
    setvalue(name, "perimeter", fmt(L))
  end
end
C.set_conic_values = set_conic_values

------------------------------------------------------------------------
-- 4. 2D-Befehle
------------------------------------------------------------------------
-- Parameterbereiche der Aeste und lokale Ausdehnung
function Conic:ranges(tr, which, box)
  local branches, xmax = {}, nil
  tr = tr or {}
  if self.kind == "ellipse" then
    local t1, t2 = tr[1] or 0, tr[2] or 360
    branches[1] = { t1, t2, closed = (abs(t2 - t1 - 360) < 1e-9) }
    xmax = self.a
  elseif self.kind == "hyperbola" then
    local dflt = box and 86 or 65
    local t1, t2 = tr[1] or -dflt, tr[2] or dflt
    which = which or "both"
    if which == "both" or which == "right" then branches[#branches+1] = { t1, t2 } end
    if which == "both" or which == "left" then branches[#branches+1] = { t1 + 180, t2 + 180 } end
    xmax = self.a / cos(rad(math.max(abs(t1), abs(t2))))
  else
    local T = 2.5 * self.p
    if box then T = 2*math.max(abs(box[1]-self.cx), abs(box[3]-self.cx), abs(box[2]-self.cy), abs(box[4]-self.cy)) + self.p end
    local t1, t2 = tr[1] or -T, tr[2] or T
    branches[1] = { t1, t2 }
    xmax = math.max(t1*t1, t2*t2) / (2*self.p)
  end
  return branches, xmax
end
local curbox                              -- clip des laufenden Befehls: Punkte ausserhalb entfallen
local function clipbox(v)
  if not v then return nil end
  local P = pointlist(v)
  if #P < 2 then warn("clip: zwei Punkte noetig"); return nil end
  curbox = { math.min(P[1][1],P[2][1]), math.min(P[1][2],P[2][2]), math.max(P[1][1],P[2][1]), math.max(P[1][2],P[2][2]) }
  return curbox
end

local function xy(p) return "(" .. fmt(p[1]) .. "," .. fmt(p[2]) .. ")" end

local function emit_path(style, pts, closed)
  if #pts < 2 then return end
  local parts = {}
  for i, p in ipairs(pts) do parts[#parts+1] = xy(p) end
  emit("\\path[" .. style .. "] " .. table.concat(parts, "--") .. (closed and "--cycle" or "") .. ";")
end
local function emit_line(style, p, q) emit("\\path[" .. style .. "] " .. xy(p) .. "--" .. xy(q) .. ";") end
local function toofar(p) return abs(p[1]) > 500 or abs(p[2]) > 500 end     -- TeX: Dimension too large
-- pos und dist des laufenden Befehls; Beschriftungen heissen wie ihr Text oder wie name
local placing
local function place(m)
  placing = Pl.read(m.pos, m.dist, function(s) warn(s) end)
end
local function placewarn()
  for _, n in ipairs(placing and placing:unused() or {}) do warn("pos/dist: eine Beschriftung " .. n .. " gibt es hier nicht") end
  placing = nil
end
local function placed(label, name) return placing and placing:label(label, name) or nil end
local function emit_dot(style, p, label, pos, name)
  if toofar(p) then return end
  local B, eps = curbox, 1e-6
  if B and (p[1] < B[1]-eps or p[1] > B[3]+eps or p[2] < B[2]-eps or p[2] > B[4]+eps) then return end
  local s = "\\path " .. xy(p) .. " node[conic dot," .. style .. "]{}"
  if label and label ~= "" then s = s .. " node[conic label," .. Pl.tikz(placed(label, name), pos or "below") .. "]{" .. label .. "}" end
  emit(s .. ";")
end
local function emit_coord(name, p) if toofar(p) then return end emit("\\path[overlay] coordinate (" .. name .. ") at " .. xy(p) .. ";") end
local function sty(base, extra) if extra and extra ~= "" then return base .. "," .. extra end return base end

local conic_keys = {
  ["type"]=1, a=1, b=1, c=1, e=1, p=1, f=1, r=1, radius=1, center=1, vertex=1, rotate=1,
  equation=1, through=1, focus=1, directrix=1, foci=1, name=1,
  ["t range"]=1, range=1, branches=1, branch=1, samples=1, clip=1,
  ["show foci"]=1, ["show center"]=1, vertices=1, ["co-vertices"]=1, axes=1, directrices=1,
  asymptotes=1, circles=1, rectangle=1, ["latus rectum"]=1, labels=1, evolute=1,
  ["point at"]=1, ["tangent at"]=1, ["normal at"]=1, ["focal radii at"]=1,
  ["string at"]=1, ["osculating circle at"]=1, ["directrix distance at"]=1,
  ["tangents from"]=1, ["polar of"]=1, ["tangent length"]=1, ["line length"]=1,
  ["point names"]=1, ["focus labels"]=1, ["dot"]=1, ["curve"]=1, ["auxiliary"]=1,
  ["center label"]=1, ["vertex labels"]=1, ["evolute range"]=1,
  of=1, centered=1, ["tangent to"]=1, solution=1,
}

local function passthrough(O, known)
  local st = {}
  for _, it in ipairs(O.order) do
    if not known[it.k] and it.k ~= "pos" and it.k ~= "dist" then st[#st+1] = it.raw end
  end
  return table.concat(st, ",")
end

local function cmd_conic(spec)
  local O = parse_opts(spec.opts)
  local m = O.map
  -- 'foci' ist sowohl Eingabe (foci={(..)(..)}) als auch Anzeige (foci)
  local showfoci = m["show foci"]
  if m.foci == true or m.foci == "true" or m.foci == "false" then showfoci = m.foci; m.foci = nil
  elseif m.foci and not m.foci:find("%(") then showfoci = m.foci; m.foci = nil end
  local showcenter = m["show center"]
  if m.center == true or (m.center and not m.center:find("%(")) then showcenter = m.center; m.center = nil end
  local name = m.name and trim(m.name) or "conic"
  local K, why, coef = conic_from_opts(m)
  if m.name then
    if K then register(name, K, numlist(m["t range"] or m.range), m.branches and trim(m.branches))
    elseif coef then register(name, matrix(coef)) end
  end
  if not K then
    if coef and (why == "lines" or why == "parallel" or why == "point") then
      if not (m.solution and bool(m.solution, true) and not C.solutions) then
        C.loadlib("algebra")
        C.h.drawentry(sty("conic curve", passthrough(O, conic_keys)), { Q = matrix(coef) }, clipbox(m.clip))
      end
    else warn("Kegelschnitt " .. name .. ": " .. tostring(why)) end
    setvalue(name, "type", typenames[why] and typenames[why][1] or why)
    setvalue(name, "typ", typenames[why] and typenames[why][2] or why)
    return
  end
  set_conic_values(name, K)
  if m.solution and bool(m.solution, true) and not C.solutions then return end
  local style = passthrough(O, conic_keys)
  local labels = bool(m.labels, false)
  local n = math.floor(num(m.samples, m.clip and 500 or 200))
  local box = clipbox(m.clip)
  local f = K:fn()
  local scale = K.kind == "parabola" and K.p or math.max(K.a, K.b)
  -- Kurve
  local tr = numlist(m["t range"] or m.range)
  local branches, xmax = K:ranges(tr, m.branches and trim(m.branches) or nil, box)
  local LL = num(m["line length"], nil)
  local curvestyle = sty("conic curve", style)
  for _, br in ipairs(bool(m.curve, true) and branches or {}) do
    local pts = curves.sample(f, br[1], br[2], n)
    if box then
      for _, r in ipairs(curves.clip_box(pts, box)) do emit_path(curvestyle, r, false) end
    else
      emit_path(curvestyle, br.closed and { table.unpack(pts, 1, #pts-1) } or pts, br.closed)
    end
  end
  -- mit clip entfallen Punkte ausserhalb des Rechtecks
  local emit_dot = not box and emit_dot or function(st, p, ...)
    if p[1] >= box[1] - 1e-6 and p[1] <= box[3] + 1e-6 and p[2] >= box[2] - 1e-6 and p[2] <= box[4] + 1e-6 then emit_dot(st, p, ...) end end
  local function seg(p, d, l1, l2) return { p[1]+d[1]*l1, p[2]+d[2]*l1 }, { p[1]+d[1]*l2, p[2]+d[2]*l2 } end
  local function line(stylename, extra, p, q)
    if box then
      for _, r in ipairs(curves.clip_box({ p, q }, box)) do emit_line(sty(stylename, extra), r[1], r[2]) end
    else emit_line(sty(stylename, extra), p, q) end
  end
  local ex = { K.ca, K.sa }; local ey = { -K.sa, K.ca }
  local M = { K.cx, K.cy }
  -- Brennpunkte, Scheitel usw.
  local F = {}
  if K.kind == "parabola" then F[1] = K:toworld(K.p/2, 0)
  elseif not K.circle then F[1] = K:toworld(-K.c, 0); F[2] = K:toworld(K.c, 0) end
  if K.circle then F[1] = M end
  local V = {}
  if K.kind == "parabola" then V[1] = M else V[1] = K:toworld(-K.a, 0); V[2] = K:toworld(K.a, 0) end
  -- Achsen
  local s = showopt(m.axes)
  if s then
    if K.kind == "parabola" then
      line("conic axis", s, K:toworld(-0.25*xmax, 0), K:toworld(1.1*xmax, 0))
      line("conic axis", s, K:toworld(0, -0.4*xmax - K.p), K:toworld(0, 0.4*xmax + K.p))
    else
      local l = 1.2 * xmax
      line("conic axis", s, K:toworld(-l, 0), K:toworld(l, 0))
      local lb = K.kind == "ellipse" and 1.2*K.b or 1.2*math.max(K.b, K.b*xmax/K.a)
      line("conic axis", s, K:toworld(0, -lb), K:toworld(0, lb))
    end
  end
  -- Asymptoten
  s = showopt(m.asymptotes)
  if s and K.kind == "hyperbola" then
    local l = 1.1 * xmax
    line("conic asymptote", s, K:toworld(-l, -K.b*l/K.a), K:toworld(l, K.b*l/K.a))
    line("conic asymptote", s, K:toworld(-l, K.b*l/K.a), K:toworld(l, -K.b*l/K.a))
  end
  -- Rechteck
  s = showopt(m.rectangle)
  if s and K.kind ~= "parabola" then
    emit_path(sty("conic auxiliary", s), { K:toworld(-K.a,-K.b), K:toworld(K.a,-K.b), K:toworld(K.a,K.b), K:toworld(-K.a,K.b) }, true)
  end
  -- Haupt- und Nebenkreis
  s = showopt(m.circles)
  if s and K.kind ~= "parabola" then
    emit("\\path[" .. sty("conic auxiliary", s) .. "] " .. xy(M) .. " circle[radius=" .. fmt(K.a) .. "];")
    if K.kind == "ellipse" and not K.circle then
      emit("\\path[" .. sty("conic auxiliary", s) .. "] " .. xy(M) .. " circle[radius=" .. fmt(K.b) .. "];")
    end
  end
  -- Leitlinien
  local Dl = {}
  if K.kind == "parabola" then Dl[1] = { -K.p/2, F[1] }
  elseif K.kind == "hyperbola" or (K.kind == "ellipse" and not K.circle) then
    Dl[1] = { -K.a*K.a/K.c, F[1] }; Dl[2] = { K.a*K.a/K.c, F[2] } end
  s = showopt(m.directrices)
  if s then
    local l = LL or (K.kind == "parabola" and 2*math.max(abs(tr[1] or 2.5*K.p), abs(tr[2] or 2.5*K.p)) or 2.4*math.max(K.a, K.b))
    for i, d in ipairs(Dl) do
      line("conic directrix", s, K:toworld(d[1], -l/2), K:toworld(d[1], l/2))
      emit_coord(name .. "-d" .. i, K:toworld(d[1], 0))
    end
  end
  -- Brennpunktsehne
  s = showopt(m["latus rectum"])
  if s then
    local hl = K.kind == "parabola" and K.p or K.b*K.b/K.a
    for _, Fi in ipairs(F) do
      local x = K:tolocal(Fi[1], Fi[2])
      line("conic latus rectum", s, K:toworld(x, -hl), K:toworld(x, hl))
    end
  end
  -- Evolute
  s = showopt(m.evolute)
  if s and not K.circle then
    for _, br in ipairs(branches) do
      local er = numlist(m["evolute range"])
      local t1, t2 = er[1] or br[1], er[2] or br[2]
      if #branches > 1 and br[1] > 90 and er[1] then t1, t2 = er[1] + 180, er[2] + 180 end
      local pts = curves.evolute(f, t1, t2, 3*n, K:h())
      for _, r in ipairs(box and curves.clip_box(pts, box) or curves.runs(pts)) do
        emit_path(sty("conic evolute", s), r, false) end
    end
  end
  -- Punkte auf der Kurve
  local tl = numlist(m["point at"])
  local pn = {}
  if m["point names"] then for _, x in ipairs(split_top(strip_braces(m["point names"]))) do pn[#pn+1] = trim(x) end end
  local function plabel(i, cnt)
    if pn[i] then return pn[i] end
    if cnt == 1 then return "$P$" end
    return "$P_{" .. i .. "}$"
  end
  local function tangent_line(t, stylename, st, normal)
    local p, d = curves.tangent(f, t, K:h())
    if normal then d = { -d[2], d[1] } end
    local l = num(m["tangent length"], 1.2*scale)
    local a, b = seg(p, d, -l/2, l/2)
    line(stylename, st, a, b)
    return p
  end
  for _, key in ipairs({ "tangent at", "normal at" }) do
    local v = m[key]
    if v then
      local list = split_top(strip_braces(v))
      for _, item in ipairs(list) do
        item = trim(item)
        local tt, st = item:match("^(.-)%s*/%s*(.*)$")
        if not tt then tt, st = item, "" end
        if tt ~= "" then tangent_line(num(tt, 0), key == "tangent at" and "conic tangent" or "conic normal", st, key == "normal at") end
      end
    end
  end
  -- Brennstrahlen / Faden / Leitlinienabstand / Schmiegkreis
  local function eachparam(key, fn)
    local v = m[key]
    if not v then return end
    for _, item in ipairs(split_top(strip_braces(v))) do
      item = trim(item)
      local tt, st = item:match("^(.-)%s*/%s*(.*)$")
      if not tt then tt, st = item, "" end
      if tt ~= "" then fn(num(tt, 0), st) end
    end
  end
  eachparam("focal radii at", function(t, st)
    local p = f(t)
    for _, Fi in ipairs(F) do line("conic focal radius", st, Fi, p) end
  end)
  eachparam("string at", function(t, st)
    local p = f(t)
    if #F == 2 then emit_path(sty("conic string", st), { F[1], p, F[2] }, false) end
    for _, Fi in ipairs(F) do emit_dot("conic pin", Fi) end
  end)
  eachparam("directrix distance at", function(t, st)
    local p = f(t)
    local x, y = K:tolocal(p[1], p[2])
    -- zugehoerige Leitlinie: die naeher liegende
    local best, bd = nil, huge
    for i, d in ipairs(Dl) do if abs(x - d[1]) < bd then best, bd = i, abs(x - d[1]) end end
    if best then
      local foot = K:toworld(Dl[best][1], y)
      line("conic directrix distance", st, p, foot)
      line("conic focal radius", st, Dl[best][2], p)
    end
  end)
  eachparam("osculating circle at", function(t, st)
    local p, k, c = curves.curvature(f, t, K:h())
    if c then
      emit("\\path[" .. sty("conic osculating", st) .. "] " .. xy(c) .. " circle[radius=" .. fmt(1/abs(k)) .. "];")
      emit_dot("conic center dot", c)
    end
  end)
  -- Tangenten von einem aeusseren Punkt
  local TP = {}
  if m["tangents from"] then
    local P = point(m["tangents from"])
    local l = K:polar(P)
    -- Gerade l1 x + l2 y + l3 = 0 parametrisieren
    local nn = l[1]^2 + l[2]^2
    if nn > 1e-14 then
      local P0 = { -l[1]*l[3]/nn, -l[2]*l[3]/nn }
      local d = { -l[2]/sqrt(nn), l[1]/sqrt(nn) }
      local ss = K:intersect_line(P0, d)
      for i, sv in ipairs(ss) do
        local T = { P0[1] + sv*d[1], P0[2] + sv*d[2] }
        TP[#TP+1] = T
        local a = { P[1] + 1.25*(T[1]-P[1]), P[2] + 1.25*(T[2]-P[2]) }
        line("conic tangent", "", P, a)
        emit_coord(name .. "-T" .. i, T)
        emit_dot("conic point", T, labels and ("$T_{" .. i .. "}$") or nil, "above left", "T" .. i)
      end
      if #ss == 0 then warn(name .. ": Punkt liegt innerhalb, keine Tangenten") end
    end
    emit_coord(name .. "-Q", P)
    emit_dot("conic point", P, labels and "$Q$" or nil, "below", "Q")
  end
  if m["polar of"] then
    local P = point(m["polar of"])
    local l = K:polar(P)
    local nn = l[1]^2 + l[2]^2
    if nn > 1e-14 then
      local P0 = { -l[1]*l[3]/nn, -l[2]*l[3]/nn }
      local d = { -l[2]/sqrt(nn), l[1]/sqrt(nn) }
      local ss = K:intersect_line(P0, d)
      local mid = 0
      if #ss == 2 then mid = (ss[1] + ss[2]) / 2 else
        -- Fusspunkt des Mittelpunkts
        mid = (M[1]-P0[1])*d[1] + (M[2]-P0[2])*d[2] end
      local l2 = (LL or 2.4*scale) / 2
      if #ss == 2 then l2 = math.max(l2, abs(ss[2]-ss[1])/2 * 1.3) end
      line("conic polar", "", { P0[1]+(mid-l2)*d[1], P0[2]+(mid-l2)*d[2] }, { P0[1]+(mid+l2)*d[1], P0[2]+(mid+l2)*d[2] })
    end
    emit_coord(name .. "-Pol", P)
    emit_dot("conic point", P, labels and "$P$" or nil, "below", "Pol")
  end
  -- Punkte (zuletzt, damit sie oben liegen)
  s = showopt(showcenter)
  if s and K.kind ~= "parabola" then emit_dot(sty("conic center", s), M, labels and (m["center label"] or "$M$") or nil, "below", "M") end
  s = showopt(m.vertices)
  if s then
    local vl = {}
    if m["vertex labels"] then for _, x in ipairs(split_top(strip_braces(m["vertex labels"]))) do vl[#vl+1] = trim(x) end end
    for i, Vi in ipairs(V) do
      local lab = vl[i] or (#V == 1 and "$S$" or ("$S_{" .. i .. "}$"))
      local x = K:tolocal(Vi[1], Vi[2])
      local pos = (#V == 1) and "below right" or (i == 1 and "above left" or "above right")
      emit_dot(sty("conic vertex", s), Vi, labels and lab or nil, pos, #V == 1 and "S" or "S" .. i)
    end
    if m["co-vertices"] and K.kind == "ellipse" then
      emit_dot(sty("conic vertex", s), K:toworld(0, K.b)); emit_dot(sty("conic vertex", s), K:toworld(0, -K.b))
    end
  end
  s = showopt(showfoci)
  if s then
    local fl = {}
    if m["focus labels"] then for _, x in ipairs(split_top(strip_braces(m["focus labels"]))) do fl[#fl+1] = trim(x) end end
    for i, Fi in ipairs(F) do
      local lab = fl[i] or (#F == 1 and "$F$" or ("$F_{" .. i .. "}$"))
      emit_dot(sty("conic focus", s), Fi, labels and lab or nil, "below", #F == 1 and "F" or "F" .. i)
    end
  end
  for i, t in ipairs(tl) do
    local p = f(t)
    emit_coord(name .. "-P" .. i, p)
    emit_dot("conic point", p, labels and plabel(i, #tl) or nil, "above right", #tl == 1 and "P" or "P" .. i)
  end
  -- benannte Koordinaten
  emit_coord(name .. "-M", M)
  for i, Fi in ipairs(F) do emit_coord(name .. "-F" .. i, Fi) end
  for i, Vi in ipairs(V) do emit_coord(name .. "-S" .. i, Vi) end
  if K.kind == "ellipse" then emit_coord(name .. "-B1", K:toworld(0, K.b)); emit_coord(name .. "-B2", K:toworld(0, -K.b)) end
end

------------------------------------------------------------------------
-- Dandelin-Geometrie (fuer 2D-Schnittbild und 3D)
--   Kegel: Spitze im Ursprung, Achse z, halber Oeffnungswinkel alpha
--   Ebene: z = h + x tan(beta)  (Neigung beta um die y-Achse)
------------------------------------------------------------------------
local function dandelin_geometry(alpha, beta, h)
  local sa, ca = sin(rad(alpha)), cos(rad(alpha))
  local cb, sb = cos(rad(beta)), sin(rad(beta))
  local G = { alpha = alpha, beta = beta, h = h, sa = sa, ca = ca, sb = sb, cb = cb }
  -- Kugeln: Mittelpunkt (0,0,z0), Radius |z0| sin(alpha) = |z0 - h| cos(beta)
  G.spheres = {}
  for _, sg in ipairs({ { 1, -1 }, { 1, 1 }, { -1, -1 }, { -1, 1 } }) do
    local s1, s2 = sg[1], sg[2]
    -- s1 z0 sa = s2 (z0 - h) cb  ->  z0 (s1 sa - s2 cb) = -s2 h cb
    local den = s1*sa - s2*cb
    if abs(den) > 1e-9 then
      local z0 = -s2*h*cb / den
      if (z0 > 1e-9 and s1 > 0 or z0 < -1e-9 and s1 < 0) and ((z0 - h) * s2 > 1e-9) then
        local r = abs(z0) * sa
        local dup = false
        for _, S in ipairs(G.spheres) do if abs(S.z0 - z0) < 1e-9 then dup = true end end
        if not dup then G.spheres[#G.spheres+1] = { z0 = z0, r = r } end
      end
    end
  end
  table.sort(G.spheres, function(a, b) return a.z0 < b.z0 end)
  -- Ebene: Normale n, Punkt (0,0,h)
  G.n = { -sb, 0, cb }
  G.P0 = { 0, 0, h }
  for _, S in ipairs(G.spheres) do
    local Cs = { 0, 0, S.z0 }
    local dist = dot(sub(Cs, G.P0), G.n)
    S.F = sub(Cs, mul(G.n, dist))              -- Brennpunkt (Beruehrpunkt mit Ebene)
    S.zc = S.z0 * ca * ca                      -- Hoehe des Beruehrkreises
    S.rho = abs(S.z0) * sa * ca                -- Radius des Beruehrkreises
    -- Leitlinie: Ebene geschnitten mit z = zc  ->  x = (zc - h)/tan(beta)
    if abs(sb) > 1e-9 then S.dx = (S.zc - h) * cb / sb end
  end
  local e = sb / ca
  G.e = e
  if abs(beta) < 1e-9 then G.kind = "circle"
  elseif abs(e - 1) < 1e-9 then G.kind = "parabola"
  elseif e < 1 then G.kind = "ellipse" else G.kind = "hyperbola" end
  -- Schnittkurve in Ebenenkoordinaten (u = y-Achse, v = (cb,0,sb))
  G.u = { 0, 1, 0 }; G.v = { cb, 0, sb }
  -- Kegel: x^2 + y^2 - tan^2(alpha) z^2 = 0 ; Punkt = (v cb, s, h + v sb)
  local t2 = (sa/ca)^2
  -- s^2 + v^2 cb^2 - t2 (h + v sb)^2
  local A = 1                     -- s^2
  local Cq = cb*cb - t2*sb*sb     -- v^2
  local E = -2*t2*h*sb            -- v
  local F = -t2*h*h
  local K = conic.classify(A, 0, Cq, 0, E, F)
  G.K = K
  return G
end
C.dandelin_geometry = dandelin_geometry

local function cmd_dandelinsection(spec)
  local O = parse_opts(spec.opts)
  local m = O.map
  local alpha, beta, h = num(m.angle, 30), num(m.tilt, 20), num(m.height, 3)
  local name = m.name and trim(m.name) or "D"
  local G = dandelin_geometry(alpha, beta, h)
  local labels = bool(m.labels, true)
  local ta = math.tan(rad(alpha))
  -- Hoehenbereich
  local zmax, zmin = 0, 0
  for _, S in ipairs(G.spheres) do zmax = math.max(zmax, S.z0 + S.r); zmin = math.min(zmin, S.z0 - S.r) end
  zmax = math.max(zmax, h) * 1.15 + 0.3
  if G.kind == "hyperbola" then zmin = math.min(zmin * 1.15 - 0.3, -0.6*zmax) else zmin = 0 end
  local H = num(m["cone height"], nil)
  if H then zmax = H; if G.kind == "hyperbola" then zmin = -H end end
  -- Kegelmantellinien
  local cst = showopt(m.cone) or ""
  if bool(m.cone, true) then
    for _, sg in ipairs({ -1, 1 }) do
      emit_line(sty("dandelin cone line", cst), { sg*ta*zmin, zmin }, { sg*ta*zmax, zmax })
    end
  end
  if bool(m.axis, true) then emit_line("dandelin axis", { 0, zmin - 0.2 }, { 0, zmax + 0.2 }) end
  -- Ebene als Gerade z = h + x tan(beta), begrenzt auf den Kegelbereich
  local tb = math.tan(rad(beta))
  local xr = ta * math.max(abs(zmax), abs(zmin)) * 1.1
  local function zx(x) return h + x*tb end
  local x1, x2 = -xr, xr
  if abs(tb) > 1e-9 then
    -- auf z-Bereich beschraenken
    local xa, xb = (zmin - h)/tb, (zmax - h)/tb
    if xa > xb then xa, xb = xb, xa end
    x1, x2 = math.max(x1, xa), math.min(x2, xb)
  end
  if G.kind == "ellipse" or G.kind == "circle" then
    local xa, xb = h*ta/(-1 - ta*tb) , h*ta/(1 - ta*tb)
    if xa > xb then xa, xb = xb, xa end
    local mg = 0.3*(xb - xa) + 0.3
    x1, x2 = math.max(x1, xa - mg), math.min(x2, xb + mg)
  end
  if bool(m.plane, true) then emit_line(sty("dandelin plane line", showopt(m.plane) or ""), { x1, zx(x1) }, { x2, zx(x2) }) end
  -- Kugeln
  for i, S in ipairs(G.spheres) do
    if bool(m.spheres, true) then
      emit("\\path[" .. sty("dandelin sphere 2d", showopt(m.spheres) or "") .. "] " .. xy({ 0, S.z0 }) .. " circle[radius=" .. fmt(S.r) .. "];")
      emit_dot("conic center", { 0, S.z0 })
    end
    if bool(m.circles, true) then
      emit_line("dandelin contact line", { -S.rho, S.zc }, { S.rho, S.zc })
    end
    local Fp = { S.F[1], S.F[3] }
    emit_coord(name .. "-F" .. i, Fp)
    emit_coord(name .. "-M" .. i, { 0, S.z0 })
    if bool(m.foci, true) then emit_dot("conic focus", Fp, labels and ("$F_{" .. i .. "}$") or nil, (G.kind=="hyperbola") and "right" or "below right") end
    if bool(m.directrices, false) and S.dx then
      emit_dot("conic point", { S.dx, S.zc }, labels and ("$d_{" .. i .. "}$") or nil, "left")
      emit_line("dandelin contact line", { S.rho, S.zc }, { S.dx, S.zc })
    end
  end
  -- Scheitel = Schnitt der Ebenengeraden mit den Mantellinien
  local Vs = {}
  for _, sg in ipairs({ -1, 1 }) do
    -- x = sg ta z ; z = h + x tb -> z (1 - sg ta tb) = h
    local den = 1 - sg*ta*tb
    if abs(den) > 1e-9 then
      local z = h / den
      if z >= zmin - 1e-9 and z <= zmax + 1e-9 then Vs[#Vs+1] = { sg*ta*z, z } end
    end
  end
  for i, Vv in ipairs(Vs) do
    emit_coord(name .. "-S" .. i, Vv)
    if bool(m.vertices, true) then emit_dot("conic vertex", Vv, labels and ("$S_{" .. i .. "}$") or nil, Vv[1] < 0 and "left" or "right") end
  end
  emit_coord(name .. "-apex", { 0, 0 })
  setvalue(name, "type", typenames[G.kind][1]); setvalue(name, "typ", typenames[G.kind][2])
  setvalue(name, "e", fmt(G.e))
end

------------------------------------------------------------------------
-- 5. 3D-Szene
------------------------------------------------------------------------
local Scene = {}
Scene.__index = Scene

local quadric_types = {
  -- Diagonale D, lineares Glied g (nur z), Konstante k:  F = sum D_i x_i^2 + g z + k
  ellipsoid   = function(a,b,c) return { 1/a^2, 1/b^2, 1/c^2 }, 0, -1 end,
  sphere      = function(a,b,c) return { 1/a^2, 1/b^2, 1/c^2 }, 0, -1 end,
  hyperboloid = function(a,b,c) return { 1/a^2, 1/b^2, -1/c^2 }, 0, -1 end,
  ["hyperboloid2"] = function(a,b,c) return { -1/a^2, -1/b^2, 1/c^2 }, 0, -1 end,
  cone        = function(a,b,c) return { 1/a^2, 1/b^2, -1/c^2 }, 0, 0 end,
  paraboloid  = function(a,b,c) return { 1/a^2, 1/b^2, 0 }, -1/c, 0 end,
  saddle      = function(a,b,c) return { 1/a^2, -1/b^2, 0 }, -1/c, 0 end,
  cylinder    = function(a,b,c) return { 1/a^2, 1/b^2, 0 }, 0, -1 end,
  -- x^2/a^2 - y^2/b^2 = 1 (Erzeugende parallel z), z = c x^2/a^2 (Erzeugende parallel y)
  ["hyperbolic cylinder"] = function(a,b,c) return { 1/a^2, -1/b^2, 0 }, 0, -1 end,
  ["parabolic cylinder"]  = function(a,b,c) return { 1/a^2, 0, 0 }, -1/c, 0 end,
}
local type_alias = {
  ["one-sheet hyperboloid"] = "hyperboloid", ["hyperboloid one sheet"] = "hyperboloid",
  ["hyperboloid1"] = "hyperboloid",
  ["two-sheet hyperboloid"] = "hyperboloid2", ["hyperboloid two sheets"] = "hyperboloid2",
  ["hyperbolic paraboloid"] = "saddle", ["elliptic paraboloid"] = "paraboloid",
  ["elliptic cone"] = "cone", ["elliptic cylinder"] = "cylinder",
}
C.quadric_types = quadric_types

function C.new_scene(sopts)
  local O = parse_opts(sopts)
  local m = O.map
  local S = setmetatable({}, Scene)
  S.az, S.el = View.angles(m.view, 30, 20)                  -- view={az}{el}
  S.d, S.e1, S.e2 = View.frame(S.az, S.el)                   -- zum Betrachter, rechts, oben
  S.unit = num(m.unit, 28.45274) * num(m.scale, 1)            -- pt je Einheit
  local L = numlist(m.light)
  if #L >= 2 then
    local la, le = rad(L[1]), rad(L[2])
    S.light = { cos(le)*cos(la), cos(le)*sin(la), sin(le) }
  else
    S.light = unit(add(add(mul(S.e1, -0.45), mul(S.e2, 0.65)), mul(S.d, 0.75)))
  end
  S.ambient = num(m.ambient, 0.42)
  local hm = m.hidden and trim(tostring(m.hidden)) or "dashed"
  if hm == "true" then hm = "dashed" elseif hm == "false" then hm = "none" end
  S.hiddenmode = hm
  S.hidden = (hm ~= "show")
  S.objects, S.named = {}, {}
  S.faces, S.curves, S.dots, S.coords = {}, {}, {}, {}
  S.colors, S.ncol = {}, 0
  S.occluders = {}
  return S
end

function Scene:proj(p)
  return dot(p, self.e1) * self.unit, dot(p, self.e2) * self.unit, dot(p, self.d)
end
function Scene:pt(p)
  local X, Y = self:proj(p)
  return "(" .. fmt3(X) .. "pt," .. fmt3(Y) .. "pt)"
end
function Scene:color(expr)
  expr = trim(expr)
  if self.colors[expr] then return self.colors[expr] end
  self.ncol = self.ncol + 1
  local nm = "cqc" .. self.ncol
  self.colors[expr] = nm
  emit("\\cq@defcolor{" .. nm .. "}{" .. expr .. "}")
  return nm
end

---------------------------------------------------------------- Quadrik
local Quad = {}
Quad.__index = Quad

local function in_angle(a, a1, a2)
  -- liegt Winkel a (Grad) im Bereich [a1,a2]?
  if a2 - a1 >= 360 - 1e-9 then return true end
  local x = (a - a1) % 360
  return x <= (a2 - a1) + 1e-7
end

function Scene:make_quadric(m, defaults)
  local q = setmetatable({}, Quad)
  local axes                                     -- Drehmatrix der Hauptachsentransformation
  if m.equation then
    C.loadlib("quadrics")
    local P = C.h.principal(numlist(m.equation))
    if P.type and quadric_types[P.type] then
      for k, v in pairs(P.opts) do m[k] = v end
      axes = P.R
    else
      if not P.planes then warn("Quadrik: Gleichung ergibt '" .. tostring(P.name[2]) .. "', nichts zu zeichnen") end
      m.surface = "false"; m.type = "sphere"
    end
    q.principal = P
  end
  local tp = trim(m.type or "ellipsoid")
  tp = type_alias[tp] or tp
  if not quadric_types[tp] then warn("unbekannter Typ " .. tp); tp = "ellipsoid" end
  q.type = tp
  local a, b, c
  if tp == "sphere" then local r = num(m.radius or m.r or m.a, 1); a, b, c = r, r, r
  else a, b, c = num(m.a, 2), num(m.b, nil), num(m.c, nil); b = b or a; c = c or (tp == "ellipsoid" and a or 1) end
  q.h = num(m.height, nil)
  -- Fadenmodell des einschaligen Hyperboloids (wie pst-hyperboloid)
  if tp == "hyperboloid" and m.twist then
    local R = num(m.radius or m.r, 3); local H = num(m.height, 6); local th = num(m.twist, 150)
    local w = R * abs(cos(rad(th/2)))
    a, b = w, w
    c = (H/2) * w / sqrt(math.max(R*R - w*w, 1e-12))
    q.zr = { -H/2, H/2 }
    q.twist = th; q.R = R
  end
  if tp == "cone" and m.angle then
    -- halber Oeffnungswinkel
    c = 1; a = math.tan(rad(num(m.angle, 30))); b = a
  end
  q.a, q.b, q.c = a, b, c
  q.D, q.g, q.k = quadric_types[tp](a, b, c)
  if tp == "hyperboloid2" then q.flip = true end
  q.center = point(m.center) or { 0, 0, 0 }
  local r = numlist(m.rotate)
  q.R = axes or rotmatrix(r[1] or 0, r[2] or 0, r[3] or 0)
  q.RT = transpose(q.R)
  -- Bereiche
  local ur = numlist(m["u range"])
  q.u1, q.u2 = ur[1] or 0, ur[2] or 360
  local H = q.h or 2
  if tp == "ellipsoid" or tp == "sphere" then
    local vr = numlist(m["v range"]); q.v1, q.v2 = vr[1] or -90, vr[2] or 90
  elseif tp == "hyperboloid" or tp == "cone" or tp == "cylinder" then
    local zr = numlist(m["z range"])
    if not q.zr then q.zr = { zr[1] or -H, zr[2] or H } end
    if zr[1] then q.zr = { zr[1], zr[2] } end
    if tp == "cone" and m.nappe then
      local n = trim(m.nappe)
      if n == "upper" then q.zr[1] = math.max(q.zr[1], 0) elseif n == "lower" then q.zr[2] = math.min(q.zr[2], 0) end
    end
  elseif tp == "hyperboloid2" then
    q.hmax = H
    q.sheets = m.sheets and trim(m.sheets) or "both"
  elseif tp == "paraboloid" then
    local zr = numlist(m["z range"]); q.zr = { zr[1] or 0, zr[2] or H }
  elseif tp == "saddle" then
    q.size = num(m.size, 1)
  elseif tp == "hyperbolic cylinder" then
    local zr = numlist(m["z range"]); q.zr = { zr[1] or -H, zr[2] or H }
    q.size = num(m.size, 1.3)                       -- |t| <= size, x = a cosh t
  elseif tp == "parabolic cylinder" then
    local yr = numlist(m["y range"]); q.yr = { yr[1] or -H, yr[2] or H }
    q.size = num(m.size, 1.3)                       -- |x/a| <= size
  end
  -- Schnittebenen: cut={a,b,c,d} behaelt a x + b y + c z <= d ; mehrere: cuts={{..},{..}}
  q.cuts = {}
  local function addcut(v, keep)
    local l = numlist(v)
    if #l >= 4 then q.cuts[#q.cuts+1] = { n = { l[1], l[2], l[3] }, d = l[4], s = keep } end
  end
  if m.cut then addcut(m.cut, 1) end
  if m["cut above"] then addcut(m["cut above"], -1) end
  if m.cuts then for _, it in ipairs(split_top(strip_braces(m.cuts))) do if trim(it) ~= "" then addcut(it, 1) end end end
  if m["keep between"] then
    -- keep between={a,b,c,d1,d2}: d1 <= a x + b y + c z <= d2
    local l = numlist(m["keep between"])
    q.cuts[#q.cuts+1] = { n = { l[1], l[2], l[3] }, d = l[5], s = 1 }
    q.cuts[#q.cuts+1] = { n = { l[1], l[2], l[3] }, d = l[4], s = -1 }
  end
  if m["remove between"] then
    local l = numlist(m["remove between"])
    q.gap = { n = { l[1], l[2], l[3] }, d1 = l[4], d2 = l[5] }
  end
  return q
end

function Quad:tolocal(p) return matvec(self.RT, sub(p, self.center)) end
function Quad:toworld(p) return add(matvec(self.R, p), self.center) end
function Quad:F(pl)
  return self.D[1]*pl[1]^2 + self.D[2]*pl[2]^2 + self.D[3]*pl[3]^2 + self.g*pl[3] + self.k
end
function Quad:grad_world(p)
  local pl = self:tolocal(p)
  local gl = { 2*self.D[1]*pl[1], 2*self.D[2]*pl[2], 2*self.D[3]*pl[3] + self.g }
  if self.flip then gl = mul(gl, -1) end
  return unit(matvec(self.R, gl))
end
function Quad:passcuts(p)
  for _, ct in ipairs(self.cuts) do
    if ct.s * (dot(ct.n, p) - ct.d) > 1e-9 then return false end
  end
  if self.gap then
    local v = dot(self.gap.n, p)
    if v > self.gap.d1 + 1e-9 and v < self.gap.d2 - 1e-9 then return false end
  end
  return true
end
-- liegt der Flaechenpunkt (Welt) im gezeichneten Bereich?
function Quad:indomain(p, tol)
  tol = tol or 1e-7
  if not self:passcuts(p) then return false end
  local x = self:tolocal(p)
  local t = self.type
  local ang = deg(atan2(x[2]/self.b, x[1]/self.a))
  if t == "saddle" then
    local s = self.size
    return abs(x[1]/self.a) <= s + tol and abs(x[2]/self.b) <= s + tol
  elseif t == "hyperbolic cylinder" then
    local sh = (math.exp(self.size) - math.exp(-self.size))/2
    return abs(x[2]/self.b) <= sh + tol and x[3] >= self.zr[1] - tol and x[3] <= self.zr[2] + tol
  elseif t == "parabolic cylinder" then
    return abs(x[1]/self.a) <= self.size + tol and x[2] >= self.yr[1] - tol and x[2] <= self.yr[2] + tol
  end
  if not in_angle(ang, self.u1, self.u2) then return false end
  if t == "ellipsoid" or t == "sphere" then
    local v = deg(math.asin(math.max(-1, math.min(1, x[3]/self.c))))
    return v >= self.v1 - 1e-6 and v <= self.v2 + 1e-6
  elseif t == "hyperboloid2" then
    if abs(x[3]) > self.hmax + tol then return false end
    if self.sheets == "upper" and x[3] < 0 then return false end
    if self.sheets == "lower" and x[3] > 0 then return false end
    return true
  else
    return x[3] >= self.zr[1] - tol and x[3] <= self.zr[2] + tol
  end
end

-- Parametrisierung (u in Grad, v je nach Typ)
function Quad:param(u, v)
  local a, b, c = self.a, self.b, self.c
  local cu, su = cos(rad(u)), sin(rad(u))
  local t = self.type
  local p
  if t == "ellipsoid" or t == "sphere" then
    local cv, sv = cos(rad(v)), sin(rad(v))
    p = { a*cu*cv, b*su*cv, c*sv }
  elseif t == "hyperboloid" then
    local r = sqrt(1 + (v/c)^2); p = { a*cu*r, b*su*r, v }
  elseif t == "cone" then
    local r = v/c; p = { a*cu*r, b*su*r, v }
  elseif t == "cylinder" then
    p = { a*cu, b*su, v }
  elseif t == "paraboloid" then
    local r = sqrt(math.max(v/c, 0)); p = { a*cu*r, b*su*r, v }
  elseif t == "hyperboloid2" then
    -- v = signierte Hoehe, |v| >= c
    local r = sqrt(math.max((v/c)^2 - 1, 0)); p = { a*cu*r, b*su*r, v }
  elseif t == "saddle" then
    -- u, v hier als Rechteckkoordinaten in [-size,size]
    p = { a*u, b*v, c*(u*u - v*v) }
  elseif t == "hyperbolic cylinder" then
    -- u in [-size,size]; Netz: zweiter Ast mit u -> u + 1000
    local sg = 1
    if u > 500 then sg = -1; u = u - 1000 end
    p = { sg*a*(math.exp(u) + math.exp(-u))/2, b*(math.exp(u) - math.exp(-u))/2, v }
  elseif t == "parabolic cylinder" then
    p = { a*u, v, c*u*u }
  end
  return self:toworld(p)
end

-- Netz: Liste von Vierecken {p1,p2,p3,p4, i, j}
function Quad:mesh(nu, nv)
  local F = {}
  local t = self.type
  local function grid(us, vs, flipij)
    for i = 1, #us - 1 do for j = 1, #vs - 1 do
      F[#F+1] = { self:param(us[i], vs[j]), self:param(us[i+1], vs[j]),
                  self:param(us[i+1], vs[j+1]), self:param(us[i], vs[j+1]), i = i, j = j,
                  uv = { us[i], vs[j], us[i+1], vs[j+1] } }
    end end
  end
  local function lin(a1, a2, n) local l = {} for i = 0, n do l[#l+1] = a1 + (a2-a1)*i/n end return l end
  local us = lin(self.u1, self.u2, nu)
  if t == "ellipsoid" or t == "sphere" then grid(us, lin(self.v1, self.v2, nv))
  elseif t == "hyperboloid" or t == "cylinder" then grid(us, lin(self.zr[1], self.zr[2], nv))
  elseif t == "cone" then
    local z1, z2 = self.zr[1], self.zr[2]
    if z1 < 0 and z2 > 0 then
      local n1 = math.max(2, math.floor(nv * (-z1)/(z2 - z1) + 0.5))
      grid(us, lin(z1, 0, n1)); grid(us, lin(0, z2, math.max(2, nv - n1)))
    else grid(us, lin(z1, z2, nv)) end
  elseif t == "paraboloid" then
    -- gleichmaessig im Radius: z = c r^2
    local r1, r2 = sqrt(math.max(self.zr[1]/self.c, 0)), sqrt(math.max(self.zr[2]/self.c, 0))
    local vs = {}
    for i = 0, nv do local r = r1 + (r2 - r1)*i/nv; vs[#vs+1] = self.c*r*r end
    grid(us, vs)
  elseif t == "hyperboloid2" then
    local c = self.c
    local rmax = sqrt(math.max((self.hmax/c)^2 - 1, 0))
    for _, sg in ipairs({ 1, -1 }) do
      if self.sheets == "both" or (self.sheets == "upper" and sg > 0) or (self.sheets == "lower" and sg < 0) then
        local vs = {}
        for i = 0, nv do local r = rmax*i/nv; vs[#vs+1] = sg*c*sqrt(1 + r*r) end
        grid(us, vs)
      end
    end
  elseif t == "saddle" then
    local s = self.size
    grid(lin(-s, s, nu), lin(-s, s, nv))
  elseif t == "hyperbolic cylinder" then
    local s, vs = self.size, lin(self.zr[1], self.zr[2], nv)
    grid(lin(-s, s, nu), vs); grid(lin(1000 - s, 1000 + s, nu), vs)
  elseif t == "parabolic cylinder" then
    grid(lin(-self.size, self.size, nu), lin(self.yr[1], self.yr[2], nv))
  end
  return F
end

-- Strahl p + t d: erster Schnitt mit t > eps im gezeichneten Bereich?
function Quad:hits(p, d, eps)
  local o = self:tolocal(p); local dl = matvec(self.RT, d)
  local D, g = self.D, self.g
  local A = D[1]*dl[1]^2 + D[2]*dl[2]^2 + D[3]*dl[3]^2
  local B = 2*(D[1]*o[1]*dl[1] + D[2]*o[2]*dl[2] + D[3]*o[3]*dl[3]) + g*dl[3]
  local Cc = self:F(o)
  local roots = {}
  if abs(A) < 1e-12 then
    if abs(B) > 1e-12 then roots[1] = -Cc/B end
  else
    local disc = B*B - 4*A*Cc
    if disc >= 0 then
      local sd = sqrt(disc)
      roots[1] = (-B - sd)/(2*A); roots[2] = (-B + sd)/(2*A)
    end
  end
  for _, t in ipairs(roots) do
    if t > eps then
      local q = add(p, mul(d, t))
      if self:indomain(q, 1e-6) then return true end
    end
  end
  return false
end

---------------------------------------------------------------- Ebene
local Plane = {}
Plane.__index = Plane
local function plane_frame(n)
  n = unit(n)
  local ref = abs(n[3]) < 0.9 and { 0, 0, 1 } or { 1, 0, 0 }
  local u = unit(cross(n, ref))
  if abs(n[3]) < 0.9 then u = unit(cross(ref, n)) end
  local v = cross(n, u)
  return n, u, v
end
function Scene:parse_plane(str)
  str = trim(str)
  if self.named[str] and self.named[str].kind == "plane" then return self.named[str] end
  local l = numlist(str)
  local n = { l[1] or 0, l[2] or 0, l[3] or 1 }
  local nn = norm(n)
  local pl = setmetatable({ kind = "plane" }, Plane)
  pl.n, pl.u, pl.v = plane_frame(n)
  pl.d = (l[4] or 0) / nn
  pl.P0 = mul(pl.n, pl.d)
  return pl
end

local function make_plane(n, d)
  local nn = norm(n)
  local pl = setmetatable({ kind = "plane" }, Plane)
  pl.n, pl.u, pl.v = plane_frame(n)
  pl.d = d / nn
  pl.P0 = mul(pl.n, pl.d)
  return pl
end

function Plane:hits(p, dvec, eps)
  local den = dot(self.n, dvec)
  if abs(den) < 1e-12 then return false end
  local t = (self.d - dot(self.n, p)) / den
  if t <= eps then return false end
  local q = add(p, mul(dvec, t))
  local r = sub(q, self.C)
  return abs(dot(r, self.u)) <= self.w/2 + 1e-9 and abs(dot(r, self.v)) <= self.hh/2 + 1e-9
end

---------------------------------------------------------------- Sichtbarkeit
function Scene:visibility(p)
  local res = "visible"
  for _, oc in ipairs(self.occluders) do
    if oc:hits(p, self.d, self.eps) then
      if (oc.opacity or 1) >= 0.99 then return "hidden" end
      res = "behind"
    end
  end
  return res
end

-- Polylinie (3D) nach Sichtbarkeit zerlegen und als Kurve speichern
function Scene:add_curve(pts, style, opts)
  opts = opts or {}
  self.curves[#self.curves+1] = { pts = pts, style = style, arrow = opts.arrow, closed = opts.closed, nohide = opts.nohide }
end

function Scene:add_dot(p, style, label, pos, name, key)
  -- key=true: Beschriftung an einer Kurve, pos ist schon fertig
  if key ~= true and label and label ~= true and label ~= "" then pos = Pl.tikz(placed(label, key), pos) end
  self.dots[#self.dots+1] = { p = p, style = style, label = label, pos = pos }
  if name then self.coords[#self.coords+1] = { name, p } end
end

---------------------------------------------------------------- Flaechen
function Scene:shade(colname, n, view_n, opacity)
  -- n: zum Betrachter gedrehte Normale
  local l = math.max(0, dot(n, self.light))
  local f = self.ambient + (1 - self.ambient) * l
  local spec = math.max(0, dot(unit(add(self.light, self.d)), n))^20 * 0.35
  -- Farbe = Grundfarbe * a/1000 + b/1000 (b = Glanzlicht)
  return math.floor(1000*f*(1-spec) + 0.5), math.floor(1000*spec + 0.5)
end

local function clip_poly(poly, n, d, s)
  -- behaelt s*(n.p - d) <= 0
  local res = {}
  local m = #poly
  for i = 1, m do
    local P, Q = poly[i], poly[i % m + 1]
    local fp, fq = s*(dot(n, P) - d), s*(dot(n, Q) - d)
    if fp <= 0 then res[#res+1] = P end
    if (fp < 0 and fq > 0) or (fp > 0 and fq < 0) then
      res[#res+1] = lerp(P, Q, fp/(fp - fq))
    end
  end
  return res
end

function Scene:add_face(poly, info)
  if #poly < 3 then return end
  -- Newell-Normale und Schwerpunkt
  local nrm, cen = { 0, 0, 0 }, { 0, 0, 0 }
  for i = 1, #poly do
    local P, Q = poly[i], poly[i % #poly + 1]
    nrm[1] = nrm[1] + (P[2] - Q[2]) * (P[3] + Q[3])
    nrm[2] = nrm[2] + (P[3] - Q[3]) * (P[1] + Q[1])
    nrm[3] = nrm[3] + (P[1] - Q[1]) * (P[2] + Q[2])
    cen = add(cen, P)
  end
  cen = mul(cen, 1/#poly)
  local n = unit(info.normal and info.normal(cen) or nrm)
  if norm(n) < 0.5 then n = unit(nrm) end
  local outside = dot(n, self.d) >= 0
  local nv = outside and n or mul(n, -1)
  local col = outside and info.outer or info.inner
  if info.checker and info.ij then
    if (info.ij % 2) == 1 then col = outside and info.checker or (info.checkerin or info.checker) end
  end
  local fa, fb = 1000, 0
  if not info.flat then fa, fb = self:shade(col, nv, nil, info.opacity) end
  local _, _, depth = self:proj(cen)
  if info.minmax and (info.opacity or 1) < 0.99 then
    -- durchscheinende Flaechen: Vorderseiten moeglichst spaet, Rueckseiten frueh
    local dmin, dmax = huge, -huge
    for _, P in ipairs(poly) do local _, _, dz = self:proj(P); dmin = math.min(dmin, dz); dmax = math.max(dmax, dz) end
    depth = outside and dmax or dmin
  end
  self.faces[#self.faces+1] = { poly = poly, depth = depth + (info.bias or 0), color = col, fa = fa, fb = fb,
    opacity = info.opacity, mesh = info.mesh, meshwidth = info.meshwidth }
end

function Scene:add_quadric(q, m)
  local ng = numlist(m.mesh)
  local nu, nv = math.floor(ng[1] or 48), math.floor(ng[2] or ng[1] or 24)
  if q.type == "saddle" and not ng[2] then nv = nu end
  local fillc = self:color(m.fill or m.color or "conicblue!60!white")
  local innerc = m["inner color"] and self:color(m["inner color"]) or self:color(fillc .. "!55!white")
  local checker = m.checker and self:color(strip_braces(m.checker)) or nil
  local checkerin = checker and self:color(checker .. "!55!white") or nil
  local op = num(m.opacity, 1)
  local mesh = showopt(m["mesh lines"])
  local meshc = mesh and self:color(mesh ~= "" and mesh or "black!45") or nil
  q.opacity = op
  local info = { outer = fillc, inner = innerc, opacity = op, checker = checker, checkerin = checkerin,
    mesh = meshc, meshwidth = num(m["mesh width"], 0.2), flat = bool(m.flat, false), minmax = true,
    normal = function(c) return q:grad_world(c) end }
  if bool(m.surface, true) then
    for _, f in ipairs(q:mesh(nu, nv)) do
      local poly = { f[1], f[2], f[3], f[4] }
      for _, ct in ipairs(q.cuts) do poly = clip_poly(poly, ct.n, ct.d, ct.s) if #poly < 3 then break end end
      if q.gap and #poly >= 3 then
        local p1 = clip_poly(poly, q.gap.n, q.gap.d1, 1)
        local p2 = clip_poly(poly, q.gap.n, q.gap.d2, -1)
        info.ij = f.i + f.j
        self:add_face(p1, info); self:add_face(p2, info)
        poly = {}
      end
      if #poly >= 3 then info.ij = f.i + f.j; self:add_face(poly, info) end
    end
    self.occluders[#self.occluders+1] = q
  end
end

function Scene:add_plane(pl, m)
  local sz = numlist(m.size)
  pl.w = sz[1] or 4; pl.hh = sz[2] or pl.w
  local at = point(m.at)
  local C0 = at and add(at, mul(pl.n, pl.d - dot(pl.n, at))) or pl.P0
  local off = numlist(m.offset)
  pl.C = add(C0, add(mul(pl.u, off[1] or 0), mul(pl.v, off[2] or 0)))
  local rot = num(m["rotate patch"], 0)
  if rot ~= 0 then
    local cr, sr = cos(rad(rot)), sin(rad(rot))
    pl.u, pl.v = add(mul(pl.u, cr), mul(pl.v, sr)), add(mul(pl.u, -sr), mul(pl.v, cr))
  end
  local ng = numlist(m.mesh)
  local nu, nv = math.floor(ng[1] or 14), math.floor(ng[2] or ng[1] or 14)
  local fillc = self:color(m.fill or m.color or "black!20")
  local op = num(m.opacity, 0.5)
  pl.opacity = op
  local mesh = showopt(m["mesh lines"])
  local info = { outer = fillc, inner = fillc, opacity = op, flat = not bool(m.shade, false),
    mesh = mesh and self:color(mesh ~= "" and mesh or "black!40") or nil, meshwidth = 0.2, bias = num(m.bias, 0),
    normal = function() return pl.n end }
  local cuts = {}
  if m.cut then local l = numlist(m.cut); cuts[1] = { n = { l[1], l[2], l[3] }, d = l[4], s = 1 } end
  for i = 0, nu - 1 do for j = 0, nv - 1 do
    local function P(a, b) return add(pl.C, add(mul(pl.u, (a/nu - 0.5)*pl.w), mul(pl.v, (b/nv - 0.5)*pl.hh))) end
    local poly = { P(i, j), P(i+1, j), P(i+1, j+1), P(i, j+1) }
    for _, ct in ipairs(cuts) do poly = clip_poly(poly, ct.n, ct.d, ct.s) end
    self:add_face(poly, info)
  end end
  if bool(m.border, true) then
    local function P(a, b) return add(pl.C, add(mul(pl.u, a*pl.w/2), mul(pl.v, b*pl.hh/2))) end
    self:add_curve({ P(-1,-1), P(1,-1), P(1,1), P(-1,1), P(-1,-1) }, sty("quadric plane border", showopt(m.border) or ""), { nohide = false })
  end
  self.occluders[#self.occluders+1] = pl
end

---------------------------------------------------------------- Schnitte
-- Ebene -> Kegelschnitt in Ebenenkoordinaten (s,t) bezueglich Quadrik q
local function section_conic(q, pl)
  local L0 = q:tolocal(pl.P0)
  local Lu = matvec(q.RT, pl.u); local Lv = matvec(q.RT, pl.v)
  local D, g = q.D, q.g
  local A = D[1]*Lu[1]^2 + D[2]*Lu[2]^2 + D[3]*Lu[3]^2
  local B = 2*(D[1]*Lu[1]*Lv[1] + D[2]*Lu[2]*Lv[2] + D[3]*Lu[3]*Lv[3])
  local Cq = D[1]*Lv[1]^2 + D[2]*Lv[2]^2 + D[3]*Lv[3]^2
  local Dd = 2*(D[1]*L0[1]*Lu[1] + D[2]*L0[2]*Lu[2] + D[3]*L0[3]*Lu[3]) + g*Lu[3]
  local E = 2*(D[1]*L0[1]*Lv[1] + D[2]*L0[2]*Lv[2] + D[3]*L0[3]*Lv[3]) + g*Lv[3]
  local F = q:F(L0)
  return A, B, Cq, Dd, E, F
end

-- Begrenzung: Ausdehnung der Quadrik (Netzpunkte) in Ebenenkoordinaten
local function quad_extent(q, pl)
  local smin, smax, tmin, tmax = huge, -huge, huge, -huge
  for _, f in ipairs(q:mesh(24, 16)) do
    for k = 1, 4 do
      local r = sub(f[k], pl.P0)
      local s, t = dot(r, pl.u), dot(r, pl.v)
      smin, smax = math.min(smin, s), math.max(smax, s)
      tmin, tmax = math.min(tmin, t), math.max(tmax, t)
    end
  end
  return smin, smax, tmin, tmax
end

-- Polylinie mit Bereichspruefung zerlegen (Grenzen per Bisektion verfeinert)
local function clip_by(pts, inside)
  local res, cur = {}, nil
  local prev, previn
  for _, p in ipairs(pts) do
    local pin = inside(p)
    if prev then
      if pin ~= previn then
        local a, b = prev, p
        for _ = 1, 30 do
          local mid = lerp(a, b, 0.5)
          if inside(mid) == previn then a = mid else b = mid end
        end
        local edge = previn and a or b
        if previn then cur[#cur+1] = edge; cur = nil
        else cur = { edge }; res[#res+1] = cur end
      end
    end
    if pin then
      if not cur then cur = {}; res[#res+1] = cur end
      cur[#cur+1] = p
    end
    prev, previn = p, pin
  end
  local out2 = {}
  for _, r in ipairs(res) do if #r >= 2 then out2[#out2+1] = r end end
  return out2
end

-- Marching Squares fuer entartete Faelle
local function marching(fn, s1, s2, t1, t2, N)
  local vals = {}
  local ds, dt = (s2-s1)/N, (t2-t1)/N
  for i = 0, N do vals[i] = {} for j = 0, N do vals[i][j] = fn(s1 + i*ds, t1 + j*dt) end end
  local segs = {}
  local function ip(i1, j1, i2, j2)
    local a, b = vals[i1][j1], vals[i2][j2]
    local r = a / (a - b)
    return { s1 + (i1 + (i2-i1)*r)*ds, t1 + (j1 + (j2-j1)*r)*dt }
  end
  for i = 0, N-1 do for j = 0, N-1 do
    local e = {}
    local c = { {i,j}, {i+1,j}, {i+1,j+1}, {i,j+1} }
    for k = 1, 4 do
      local p, q = c[k], c[k % 4 + 1]
      local a, b = vals[p[1]][p[2]], vals[q[1]][q[2]]
      if (a < 0) ~= (b < 0) then e[#e+1] = ip(p[1], p[2], q[1], q[2]) end
    end
    if #e == 2 then segs[#segs+1] = { e[1], e[2] }
    elseif #e == 4 then segs[#segs+1] = { e[1], e[2] }; segs[#segs+1] = { e[3], e[4] } end
  end end
  return segs
end

function Scene:section_curves(q, pl, samples)
  local A, B, Cq, D, E, F = section_conic(q, pl)
  local K, why = conic.classify(A, B, Cq, D, E, F)
  local smin, smax, tmin, tmax = quad_extent(q, pl)
  local lines3 = {}
  local function to3(st) return add(pl.P0, add(mul(pl.u, st[1]), mul(pl.v, st[2]))) end
  local inside = function(p) return q:indomain(p, 1e-6) end
  local function inrange(st) return st[1] >= smin - 1e-6 and st[1] <= smax + 1e-6 and st[2] >= tmin - 1e-6 and st[2] <= tmax + 1e-6 end
  if K then
    local params = {}
    if K.kind == "ellipse" then
      local pts = {}
      for i = 0, samples do pts[#pts+1] = to3(K:point(360*i/samples)) end
      params[1] = pts
    elseif K.kind == "hyperbola" then
      for _, off in ipairs({ 0, 180 }) do
        local pts = {}
        for i = 0, 4*samples do
          local t = off - 89.9 + 179.8*i/(4*samples)
          local st = K:point(t)
          pts[#pts+1] = inrange(st) and to3(st) or false
        end
        params[#params+1] = pts
      end
    else
      local diag = sqrt((smax-smin)^2 + (tmax-tmin)^2) + 1
      local T = math.max(diag, sqrt(2*K.p*diag)) * 1.5
      local pts = {}
      for i = 0, 4*samples do
        local st = K:point(-T + 2*T*i/(4*samples))
        pts[#pts+1] = inrange(st) and to3(st) or false
      end
      params[1] = pts
    end
    for _, pts in ipairs(params) do
      for _, run in ipairs(curves.runs(pts)) do
        for _, r in ipairs(clip_by(run, inside)) do lines3[#lines3+1] = r end
      end
    end
  else
    -- entartet: Marching Squares
    local fn = function(s, t) return A*s*s + B*s*t + Cq*t*t + D*s + E*t + F end
    local segs = marching(fn, smin, smax, tmin, tmax, 160)
    for _, sg in ipairs(segs) do
      local p, r = to3(sg[1]), to3(sg[2])
      if inside(p) and inside(r) then lines3[#lines3+1] = { p, r } end
    end
    -- Segmente verketten
    local chains = {}
    local used = {}
    local function key(p) return string.format("%.6f,%.6f,%.6f", p[1], p[2], p[3]) end
    local ends = {}
    for i, l in ipairs(lines3) do
      for k = 1, 2 do local kk = key(l[k]); ends[kk] = ends[kk] or {}; table.insert(ends[kk], i) end
    end
    for i, l in ipairs(lines3) do
      if not used[i] then
        used[i] = true
        local chain = { l[1], l[2] }
        local function grow(front)
          while true do
            local p = front and chain[1] or chain[#chain]
            local nxt
            for _, j in ipairs(ends[key(p)] or {}) do if not used[j] then nxt = j break end end
            if not nxt then return end
            used[nxt] = true
            local L = lines3[nxt]
            local other = key(L[1]) == key(p) and L[2] or L[1]
            if front then table.insert(chain, 1, other) else chain[#chain+1] = other end
          end
        end
        grow(false); grow(true)
        chains[#chains+1] = chain
      end
    end
    lines3 = chains
  end
  return lines3, K, why
end

---------------------------------------------------------------- Objekte
local function lname(m, def) return m.name and trim(m.name) or def end

local quad_keys = { ["type"]=1, a=1, b=1, c=1, r=1, radius=1, height=1, twist=1, angle=1, center=1,
  rotate=1, ["u range"]=1, ["v range"]=1, ["z range"]=1, nappe=1, sheets=1, size=1, cut=1,
  ["cut above"]=1, cuts=1, ["keep between"]=1, ["remove between"]=1, mesh=1, fill=1, color=1,
  ["inner color"]=1, checker=1, opacity=1, ["mesh lines"]=1, ["mesh width"]=1, flat=1, name=1,
  equation=1, ["principal axes"]=1, rulings=1, ["ruling families"]=1, ["ruling style"]=1, umbilics=1, ["circular sections"]=1,
  ["section style"]=1, surface=1, outline=1, labels=1, ["axis length"]=1, ["y range"]=1 }

function Scene:obj_quadric(m, O)
  local name = lname(m, "Q")
  local q = self:make_quadric(m)
  q.name = name
  if q.principal and q.principal.planes then        -- zerfallende Quadrik: Ebenen zeichnen
    for i, e in ipairs(q.principal.planes) do
      local pl = make_plane(e[1], e[2])
      self.named[name .. i] = pl
      m.at = m.at or string.format("(%.12g,%.12g,%.12g)", table.unpack(q.principal.center))
      m.fill = m.fill or m.color or "conicblue!45!white"
      self:add_plane(pl, m)
    end
    C.h.principalvalues(name, q.principal)
    return
  end
  self.named[name] = q
  self:add_quadric(q, m)
  -- Erzeugende
  local nr = num(m.rulings, nil)
  if nr and nr > 0 then
    local st = sty("quadric ruling", m["ruling style"] or "")
    local fam = m["ruling families"] and trim(m["ruling families"]) or "both"
    local a, b, c = q.a, q.b, q.c
    local lines = {}
    if q.type == "hyperboloid" then
      for k = 0, nr - 1 do
        local ph = 360*k/nr
        local W = { a*cos(rad(ph)), b*sin(rad(ph)), 0 }
        for fi, sg in ipairs({ 1, -1 }) do
          if fam == "both" or tonumber(fam) == fi then
            local dvec = { -a*sin(rad(ph)), b*cos(rad(ph)), sg*c }
            local s1, s2 = q.zr[1]/c*sg, q.zr[2]/c*sg
            if s1 > s2 then s1, s2 = s2, s1 end
            local pts = {}
            for i = 0, 40 do pts[#pts+1] = q:toworld(add(W, mul(dvec, s1 + (s2-s1)*i/40))) end
            lines[#lines+1] = pts
          end
        end
      end
    elseif q.type == "cone" then
      for k = 0, nr - 1 do
        local ph = 360*k/nr
        local pts = {}
        for i = 0, 40 do
          local z = q.zr[1] + (q.zr[2]-q.zr[1])*i/40
          pts[#pts+1] = q:toworld({ a*cos(rad(ph))*z/c, b*sin(rad(ph))*z/c, z })
        end
        lines[#lines+1] = pts
      end
    elseif q.type == "cylinder" then
      for k = 0, nr - 1 do
        local ph = 360*k/nr
        lines[#lines+1] = { q:toworld({ a*cos(rad(ph)), b*sin(rad(ph)), q.zr[1] }), q:toworld({ a*cos(rad(ph)), b*sin(rad(ph)), q.zr[2] }) }
      end
    elseif q.type == "saddle" then
      local s = q.size
      for k = 0, nr do
        local kk = -2*s + 4*s*k/nr
        for fi = 1, 2 do
          if fam == "both" or tonumber(fam) == fi then
            local pts = {}
            for i = 0, 60 do
              local Y = -2*s + 4*s*i/60
              local X, z
              if fi == 1 then X = Y + kk; z = c*kk*(2*Y + kk) else X = kk - Y; z = c*kk*(kk - 2*Y) end
              pts[#pts+1] = q:toworld({ a*X, b*Y, z })
            end
            lines[#lines+1] = pts
          end
        end
      end
    end
    for _, pts in ipairs(lines) do
      for _, r in ipairs(clip_by(pts, function(p) return q:indomain(p, 1e-6) end)) do self:add_curve(r, st) end
    end
  end
  -- Umrisslinien (Rand der Parameterbereiche)
  local ol = showopt(m.outline)
  if ol then
    local st = sty("quadric outline", ol)
    local function ring(fz)
      local pts = {}
      for i = 0, 180 do pts[#pts+1] = fz(q.u1 + (q.u2-q.u1)*i/180) end
      for _, r in ipairs(clip_by(pts, function(p) return q:passcuts(p) end)) do self:add_curve(r, st) end
    end
    if q.zr and q.type ~= "saddle" then
      for _, z in ipairs(q.zr) do if not (q.type == "cone" and abs(z) < 1e-9) and not (q.type == "paraboloid" and abs(z) < 1e-9) then ring(function(u) return q:param(u, z) end) end end
    elseif q.type == "hyperboloid2" then
      for _, sg in ipairs({ 1, -1 }) do ring(function(u) return q:param(u, sg*q.hmax) end) end
    end
  end
  -- Nabelpunkte und Kreisschnitte des Ellipsoids (pst-ellipsoid)
  if (m.umbilics or m["circular sections"]) and (q.type == "ellipsoid") then
    -- Achsen sortieren: a > b > c vorausgesetzt (lokal x,y,z)
    local a, b, c = q.a, q.b, q.c
    if not (a > b and b > c) then warn("Nabelpunkte: a > b > c noetig") else
      local xu = a*sqrt((a*a - b*b)/(a*a - c*c))
      local zu = c*sqrt((b*b - c*c)/(a*a - c*c))
      local U = { { xu, 0, zu }, { -xu, 0, zu }, { -xu, 0, -zu }, { xu, 0, -zu } }
      setvalue(name, "umbilic x", fmt(xu)); setvalue(name, "umbilic z", fmt(zu))
      if m.umbilics then
        local lab = bool(m.labels, true)
        for i, Ul in ipairs(U) do
          self:add_dot(q:toworld(Ul), "quadric umbilic", lab and ("$N_{" .. i .. "}$") or nil, "above", name .. "-N" .. i)
        end
      end
      if m["circular sections"] then
        -- Ebenen parallel zur Tangentialebene in N1: Normale ~ (xu/a^2, 0, zu/c^2)
        local nl = { xu/(a*a), 0, zu/(c*c) }
        local dmax = dot(nl, U[1])
        local nw = matvec(q.R, nl)
        local fams = { 1 }
        local st = sty("quadric section", m["section style"] or "")
        for _, f in ipairs(numlist(m["circular sections"])) do
          local dloc = f * dmax
          local dw = dloc + dot(nw, q.center)
          local pl = make_plane(nw, dw)
          local lines = self:section_curves(q, pl, 360)
          for _, r in ipairs(lines) do self:add_curve(r, st) end
        end
      end
    end
  end
  setvalue(name, "a", fmt(q.a)); setvalue(name, "b", fmt(q.b)); setvalue(name, "c", fmt(q.c))
  if q.principal then C.h.principalvalues(name, q.principal) end
  -- Hauptachsen durch den Mittelpunkt bzw. Scheitel
  local pa = showopt(m["principal axes"])
  if pa then
    local len = numlist(m["axis length"])
    local h = q.h or 2
    local ext = { len[1] or 1.35*q.a, len[2] or len[1] or 1.35*q.b,
      len[3] or len[1] or 1.25*((q.type == "ellipsoid" or q.type == "sphere") and q.c or h) }
    for i = 1, 3 do
      local e = { 0, 0, 0 }; e[i] = ext[i]
      self:add_curve({ q:toworld(mul(e, -1)), q:toworld(e) }, sty("quadric principal axis", pa), { arrow = "-latex" })
      if bool(m.labels, true) then self:add_dot(q:toworld(e), "quadric label only", ({ "$\\xi$", "$\\eta$", "$\\zeta$" })[i], "above", nil, "axis" .. i) end
      self.coords[#self.coords+1] = { name .. "-axis" .. i, q:toworld(e) }
    end
    self.coords[#self.coords+1] = { name .. "-M", q.center }
  end
end

function Scene:obj_plane(m, args)
  local pl
  if m.through then
    local P = pointlist(m.through)
    local n = cross(sub(P[2], P[1]), sub(P[3], P[1]))
    pl = make_plane(n, dot(n, P[1]))
    if not m.at then m.at = "(" .. fmt(P[1][1]) .. "," .. fmt(P[1][2]) .. "," .. fmt(P[1][3]) .. ")" end
  else
    pl = self:parse_plane(args[1] or "0,0,1,0")
  end
  local name = lname(m, "E")
  self.named[name] = pl
  self:add_plane(pl, m)
end

function Scene:obj_section(m, args, O)
  local q = self.named[trim(args[1] or "Q")]
  if q and not q.D and q.section then return q:section(self, m, args, O) end
  if not q or not q.D then warn("Schnitt: Quadrik '" .. tostring(args[1]) .. "' unbekannt"); return end
  local pl = self:parse_plane(args[2] or "0,0,1,0")
  local lines, K, why = self:section_curves(q, pl, math.floor(num(m.samples, 360)))
  local st = sty("quadric section", passthrough(O, { name=1, samples=1, label=1, }))
  for _, r in ipairs(lines) do self:add_curve(r, st) end
  local name = lname(m, "s")
  if K then set_conic_values(name, K); register(name, K)
  else
    local w = why or "none"
    if #lines == 0 then w = "none" end
    setvalue(name, "type", typenames[w] and typenames[w][1] or w)
    setvalue(name, "typ", typenames[w] and typenames[w][2] or w)
  end
  if m.label and #lines > 0 then
    local r = lines[1]
    local a = placed(m.label, name)
    local f = a and a.at or 0.5
    local p = r[math.max(1, math.min(#r, math.floor(f*(#r-1)) + 1))]
    self:add_dot(p, "quadric label only", m.label, Pl.tikz(a, "right", true), nil, true)
  end
end

function Scene:obj_point(m, args, O)
  local name = trim(args[1] or "")
  local p = point(args[2])
  local st = sty("quadric dot", passthrough(O, { label=1 }))
  self:add_dot(p, st, m.label, "above right", name ~= "" and name or nil, name)
end

function Scene:obj_line(m, args, O)
  local P = pointlist(args[1])
  local st = sty("quadric line", passthrough(O, { arrow=1, closed=1, smooth=1 }))
  if bool(m.closed, false) and #P > 1 then P[#P+1] = P[1] end
  self:add_curve(P, st, { arrow = m.arrow and (m.arrow == true and "-latex" or m.arrow) })
end

function Scene:obj_circle(m, args, O)
  local Cc = point(args[1]); local n = unit(point(args[2])); local r = num(args[3], 1)
  local _, u, v = plane_frame(n)
  local ar = numlist(m.range)
  local a1, a2 = ar[1] or 0, ar[2] or 360
  local pts = {}
  for i = 0, 180 do local t = rad(a1 + (a2-a1)*i/180)
    pts[#pts+1] = add(Cc, add(mul(u, r*cos(t)), mul(v, r*sin(t)))) end
  self:add_curve(pts, sty("quadric circle", passthrough(O, { range=1 })))
end

function Scene:obj_curve(m, args, O)
  local env = setmetatable({}, { __index = mathenv })
  local f = load("return function(t) return " .. args[1] .. "," .. args[2] .. "," .. args[3] .. " end", "curve", "t", env)
  if not f then warn("Kurve: Ausdruck fehlerhaft"); return end
  local fn = f()
  local dm = numlist(m.domain)
  local t1, t2 = dm[1] or 0, dm[2] or 360
  local n = math.floor(num(m.samples, m.clip and 500 or 200))
  local pts = {}
  for i = 0, n do local ok, x, y, z = pcall(fn, t1 + (t2-t1)*i/n); if ok then pts[#pts+1] = { x, y, z } end end
  self:add_curve(pts, sty("quadric curve", passthrough(O, { domain=1, samples=1 })))
end

function Scene:obj_axes(m)
  local L = numlist(m.length)
  local lx, ly, lz = L[1] or 3, L[2] or L[1] or 3, L[3] or L[1] or 3
  local from = bool(m.full, false) and -1 or 0
  local labs = { "$x$", "$y$", "$z$" }
  if m.labels and m.labels ~= true then
    local l = split_top(strip_braces(m.labels)); for i = 1, 3 do labs[i] = trim(l[i] or "") end
  end
  local st = sty("quadric axis", m.style or "")
  for i, ax in ipairs({ { lx, 0, 0 }, { 0, ly, 0 }, { 0, 0, lz } }) do
    local a = mul(ax, from)
    self:add_curve({ a, ax }, st, { arrow = "-latex" })
    local pos = ({ "below left", "right", "above" })[i]
    self:add_dot(ax, "quadric label only", labs[i], pos, nil, ({ "x", "y", "z" })[i])
  end
end

-- Dandelin-Kugeln in 3D
function Scene:obj_dandelin(m)
  local alpha, beta, h = num(m.angle, 30), num(m.tilt, 20), num(m.height, 3)
  local name = lname(m, "D")
  local G = dandelin_geometry(alpha, beta, h)
  local K = G.K
  local labels = bool(m.labels, true)
  local ta = math.tan(rad(alpha))
  -- Hoehen
  local zmax, zmin = h, 0
  for _, S in ipairs(G.spheres) do zmax = math.max(zmax, S.z0 + S.r); zmin = math.min(zmin, S.z0 - S.r) end
  -- Schnittkurve begrenzen
  local function sp(st) return add(G.P0, add(mul(G.u, st[1]), mul(G.v, st[2]))) end
  if K and K.kind == "ellipse" then
    for i = 0, 72 do local p = sp(K:point(5*i)); zmax = math.max(zmax, p[3]); zmin = math.min(zmin, p[3]) end
  end
  zmax = zmax * 1.05 + 0.15
  local hyper = G.kind == "hyperbola"
  if hyper then zmin = math.min(zmin*1.12 - 0.2, -0.75*zmax) else zmin = 0 end
  local H = num(m["cone height"], nil)
  if H then zmax = H; if hyper then zmin = -H end end
  local Hl = num(m["lower height"], nil)
  if Hl and hyper then zmin = -Hl end
  -- Kegel
  if bool(m.cone, true) then
    local cm = { type = "cone", angle = tostring(alpha), ["z range"] = fmt(zmin) .. "," .. fmt(zmax),
      fill = m["cone color"] or "conicblue!50!white", opacity = m["cone opacity"] or "0.35",
      mesh = m["cone mesh"] or "48,16", name = name .. "-cone" }
    if m["cone mesh lines"] then cm["mesh lines"] = m["cone mesh lines"] end
    local q = self:make_quadric(cm)
    self.named[name .. "-cone"] = q
    self:add_quadric(q, cm)
    if bool(m.outline, true) then
      for _, z in ipairs({ zmin, zmax }) do
        if abs(z) > 1e-9 then
          local pts = {}
          for i = 0, 120 do local t = rad(3*i); pts[#pts+1] = { ta*abs(z)*cos(t), ta*abs(z)*sin(t), z } end
          self:add_curve(pts, "quadric outline")
        end
      end
    end
  end
  -- Ebene
  local zr = { zmin, zmax }
  if bool(m.plane, true) then
    -- Ausdehnung: u (= y) und v (in xz)
    local vmin, vmax, umax
    if K and K.kind == "ellipse" then
      vmin, vmax, umax = huge, -huge, 0
      for i = 0, 72 do local st = K:point(5*i); vmin = math.min(vmin, st[2]); vmax = math.max(vmax, st[2]); umax = math.max(umax, abs(st[1])) end
      local mv = 0.3*(vmax - vmin) + 0.3; vmin, vmax = vmin - mv, vmax + mv; umax = umax*1.6 + 0.4
    else
      -- im Kegelbereich: z in [zmin,zmax], |x| <= ta*max|z|
      local xr = ta*math.max(abs(zmin), abs(zmax))
      vmin, vmax = -huge, huge
      if abs(G.sb) > 1e-9 then
        local v1, v2 = (zmin - h)/G.sb, (zmax - h)/G.sb
        if v1 > v2 then v1, v2 = v2, v1 end
        vmin, vmax = v1, v2
      end
      if abs(G.cb) > 1e-9 then
        local w1, w2 = -xr/G.cb, xr/G.cb
        vmin, vmax = math.max(vmin, w1), math.min(vmax, w2)
      end
      umax = xr
    end
    local pm = { size = fmt(2*umax) .. "," .. fmt(vmax - vmin),
      at = "(" .. fmt(G.v[1]*(vmin+vmax)/2) .. ",0," .. fmt(h + G.v[3]*(vmin+vmax)/2) .. ")",
      fill = m["plane color"] or "black!25", opacity = m["plane opacity"] or "0.45",
      mesh = m["plane mesh"] or "16,16", border = m["plane border"] or "true" }
    local pl = make_plane(G.n, h*G.cb)
    -- gleiche Orientierung wie in der Geometrie
    pl.u, pl.v = G.u, G.v
    self.named[name .. "-plane"] = pl
    self:add_plane(pl, pm)
  end
  -- Kugeln
  for i, S in ipairs(G.spheres) do
    if bool(m.spheres, true) then
      local col = (i == 1) and (m["sphere color"] or "orange!80!yellow") or (m["sphere color 2"] or m["sphere color"] or "orange!80!yellow")
      local smm = { type = "sphere", r = tostring(S.r), center = "(0,0," .. string.format("%.10f", S.z0) .. ")",
        fill = col, opacity = m["sphere opacity"] or "1", mesh = m["sphere mesh"] or "48,24", name = name .. "-sphere" .. i }
      local q = self:make_quadric(smm)
      self.named[name .. "-sphere" .. i] = q
      self:add_quadric(q, smm)
    end
    if bool(m.circles, true) then
      local pts = {}
      for k = 0, 180 do local t = rad(2*k); pts[#pts+1] = { S.rho*cos(t), S.rho*sin(t), S.zc } end
      self:add_curve(pts, "dandelin contact circle")
    end
    if bool(m.foci, true) then self:add_dot(S.F, "conic focus", labels and ("$F_{" .. i .. "}$") or nil, "below right", name .. "-F" .. i) end
    self.coords[#self.coords+1] = { name .. "-M" .. i, { 0, 0, S.z0 } }
    if bool(m.centers, false) then self:add_dot({ 0, 0, S.z0 }, "conic center", labels and ("$M_{" .. i .. "}$") or nil, "right") end
    if bool(m.directrices, false) and S.dx then
      local ext = 2.5
      local pts = {}
      local p0 = { S.dx, 0, S.zc }
      for k = 0, 40 do pts[#pts+1] = { S.dx, -ext + 2*ext*k/40, S.zc } end
      self:add_curve(pts, "dandelin directrix")
    end
  end
  -- Schnittkurve
  local cone = self.named[name .. "-cone"] or self:make_quadric({ type = "cone", angle = tostring(alpha), ["z range"] = fmt(zmin) .. "," .. fmt(zmax) })
  local pl0 = make_plane(G.n, h*G.cb)
  pl0.u, pl0.v, pl0.P0 = G.u, G.v, G.P0
  if bool(m.section, true) then
    local lines = self:section_curves(cone, pl0, 360)
    for _, r in ipairs(lines) do self:add_curve(r, sty("quadric section", m["section style"] or "")) end
  end
  if K then set_conic_values(name, K) end
  setvalue(name, "type", typenames[G.kind][1]); setvalue(name, "typ", typenames[G.kind][2])
  setvalue(name, "e", fmt(G.e))
  -- Punkt P mit Mantellinie
  if m.point and K then
    local t = num(m.point, 60)
    local P = sp(K:point(t))
    if not cone:indomain(P, 1e-6) then warn("Dandelin: Punkt P liegt ausserhalb des Kegelstuecks") end
    local lam = { 0, 1 }
    local Q = {}
    for i, S in ipairs(G.spheres) do
      if abs(P[3]) > 1e-9 then
        local l = S.zc / P[3]
        Q[i] = mul(P, l); lam[#lam+1] = l
      end
    end
    if bool(m.generator, true) then
      local l1, l2 = math.min(table.unpack(lam)), math.max(table.unpack(lam))
      local ext = 0.12*(l2 - l1)
      self:add_curve({ mul(P, l1 - ext), mul(P, l2 + ext) }, "dandelin generator")
    end
    for i, S in ipairs(G.spheres) do
      if bool(m["focal lines"], true) then self:add_curve({ P, S.F }, "dandelin focal line") end
      if Q[i] and bool(m["tangent lines"], true) then self:add_curve({ P, Q[i] }, "dandelin tangent line") end
      if Q[i] then self:add_dot(Q[i], "conic point", labels and ("$Q_{" .. i .. "}$") or nil, "left", name .. "-Q" .. i) end
      setvalue(name, "PF" .. i, fmt(norm(sub(P, S.F))))
    end
    if #G.spheres == 2 then
      local d1, d2 = norm(sub(P, G.spheres[1].F)), norm(sub(P, G.spheres[2].F))
      setvalue(name, "sum", fmt(d1 + d2)); setvalue(name, "difference", fmt(abs(d1 - d2)))
    end
    self:add_dot(P, "conic point", labels and "$P$" or nil, "right", name .. "-P")
  end
  if bool(m.apex, true) and bool(m.cone, true) then self:add_dot({ 0, 0, 0 }, "conic point", labels and "$S$" or nil, "left", name .. "-S") end
end

---------------------------------------------------------------- Rendern
-- Douglas-Peucker fuer 2D-Polylinien
local function simplify(P, tol)
  if #P <= 2 then return P end
  local keep = { [1] = true, [#P] = true }
  local stack = { { 1, #P } }
  while #stack > 0 do
    local seg = table.remove(stack)
    local i1, i2 = seg[1], seg[2]
    local A, B = P[i1], P[i2]
    local dx, dy = B[1]-A[1], B[2]-A[2]
    local L = sqrt(dx*dx + dy*dy)
    local best, bi = -1, nil
    for i = i1 + 1, i2 - 1 do
      local d
      if L < 1e-12 then d = sqrt((P[i][1]-A[1])^2 + (P[i][2]-A[2])^2)
      else d = abs((P[i][1]-A[1])*dy - (P[i][2]-A[2])*dx) / L end
      if d > best then best, bi = d, i end
    end
    if bi and best > tol then
      keep[bi] = true
      stack[#stack+1] = { i1, bi }; stack[#stack+1] = { bi, i2 }
    end
  end
  local R = {}
  for i = 1, #P do if keep[i] then R[#R+1] = P[i] end end
  return R
end

function Scene:render()
  -- Groesse fuer Toleranzen
  local bb = { huge, -huge }
  local function grow(p) for k = 1, 3 do bb[1] = math.min(bb[1], p[k]); bb[2] = math.max(bb[2], p[k]) end end
  for _, f in ipairs(self.faces) do for _, p in ipairs(f.poly) do grow(p) end end
  for _, c in ipairs(self.curves) do for _, p in ipairs(c.pts) do if p then grow(p) end end end
  if bb[1] > bb[2] then bb = { 0, 1 } end
  self.size = math.max(bb[2] - bb[1], 1e-6)
  self.eps = 1e-5 * self.size
  -- Flaechen: Maleralgorithmus
  table.sort(self.faces, function(a, b) return a.depth < b.depth end)
  for _, f in ipairs(self.faces) do
    local parts = {}
    for i, p in ipairs(f.poly) do
      local X, Y = self:proj(p)
      parts[#parts+1] = (i == 1 and "\\cqM{" or "\\cqL{") .. fmt3(X) .. "}{" .. fmt3(Y) .. "}"
    end
    local strokec, w = "", "0"
    if f.mesh then strokec, w = f.mesh, fmt(f.meshwidth)
    elseif f.opacity >= 0.99 then strokec, w = "=", "0.15" end
    emit("\\cqF{" .. f.color .. "}{" .. f.fa .. "}{" .. f.fb .. "}{" .. fmt(f.opacity) .. "}{" .. strokec .. "}{" .. w .. "}{" .. table.concat(parts) .. "}")
  end
  -- Kurven mit Sichtbarkeit (vorher fein unterteilen)
  local maxlen = self.size / 150
  for _, c in ipairs(self.curves) do
    local fine, pts = {}, c.pts
    for i, p in ipairs(pts) do
      if i > 1 and pts[i-1] and p then
        local q = pts[i-1]
        local k = math.min(60, math.floor(norm(sub(p, q)) / maxlen))
        for j = 1, k do fine[#fine+1] = lerp(q, p, j/(k+1)) end
      end
      fine[#fine+1] = p
    end
    c.pts = fine
  end
  for _, c in ipairs(self.curves) do
    local runs = {}
    local cur, curcls
    for i, p in ipairs(c.pts) do
      if not p then cur = nil
      else
        local cls = (c.nohide or not self.hidden) and "visible" or self:visibility(p)
        if cur and cls == curcls then cur.pts[#cur.pts+1] = p
        else
          local start = cur and cur.pts[#cur.pts] or nil
          cur = { cls = cls, pts = {} }
          if start then
            -- Grenze ungefaehr in die Mitte legen
            local mid = lerp(start, p, 0.5)
            runs[#runs].pts[#runs[#runs].pts+1] = mid
            cur.pts[1] = mid
          end
          cur.pts[#cur.pts+1] = p
          runs[#runs+1] = cur
          curcls = cls
        end
      end
    end
    for ri, r in ipairs(runs) do
      if #r.pts >= 2 then
        -- projizieren und vereinfachen (Douglas-Peucker, 0.1pt)
        local P2 = {}
        for _, p in ipairs(r.pts) do local X, Y = self:proj(p); P2[#P2+1] = { X, Y } end
        P2 = simplify(P2, 0.1)
        local parts = {}
        for i, p in ipairs(P2) do parts[#parts+1] = (i == 1 and "\\cqM{" or "\\cqL{") .. fmt3(p[1]) .. "}{" .. fmt3(p[2]) .. "}" end
        local st = c.style
        if r.cls == "hidden" then st = st .. ",quadric hidden"
        elseif r.cls == "behind" then st = st .. ",quadric behind" end
        if c.arrow and ri == #runs then st = st .. "," .. c.arrow end
        if r.cls ~= "hidden" or self.hiddenmode == "dashed" then
          emit("\\cqC{" .. st .. "}{" .. table.concat(parts) .. "}")
        end
      end
    end
  end
  -- Punkte
  for _, d in ipairs(self.dots) do
    local cls = self.hidden and self:visibility(d.p) or "visible"
    local labelonly = (d.style == "quadric label only")
    local st = d.style
    if not (cls == "hidden" and self.hiddenmode == "none") then
      if cls == "hidden" then st = st .. ",quadric hidden dot" elseif cls == "behind" then st = st .. ",quadric behind" end
      local s = "\\path " .. self:pt(d.p)
      if not labelonly then s = s .. " node[" .. sty("conic dot", st) .. "]{}" end
      if d.label and d.label ~= true and d.label ~= "" then s = s .. " node[conic label," .. d.pos .. "]{" .. d.label .. "}" end
      emit(s .. ";")
    end
  end
  for _, c in ipairs(self.coords) do emit("\\path[overlay] coordinate (" .. c[1] .. ") at " .. self:pt(c[2]) .. ";") end
  -- Achsenvektoren fuer TikZ-Koordinaten (x,y,z)
  local u = self.unit
  emit("\\cq@setvectors{" .. fmt3(self.e1[1]*u) .. "pt}{" .. fmt3(self.e2[1]*u) .. "pt}{"
    .. fmt3(self.e1[2]*u) .. "pt}{" .. fmt3(self.e2[2]*u) .. "pt}{"
    .. fmt3(self.e1[3]*u) .. "pt}{" .. fmt3(self.e2[3]*u) .. "pt}")
end

local function cmd_scene(spec)
  for _, ob in ipairs(spec.objs or {}) do if ob.lib then C.loadlib(ob.lib) end end
  local S = C.new_scene(spec.scene)
  -- zuerst alle Flaechen/Objekte anlegen; Kurven brauchen spaeter die Groesse
  S.size = 10
  for _, ob in ipairs(spec.objs or {}) do
    local O = parse_opts(ob.opts)
    local m = O.map
    local k = ob.kind
    place(m)
    if k == "quadric" then S:obj_quadric(m, O)
    elseif k == "plane" then S:obj_plane(m, ob.args or {})
    elseif k == "section" then S:obj_section(m, ob.args or {}, O)
    elseif k == "point" then S:obj_point(m, ob.args or {}, O)
    elseif k == "line" then S:obj_line(m, ob.args or {}, O)
    elseif k == "circle" then S:obj_circle(m, ob.args or {}, O)
    elseif k == "curve" then S:obj_curve(m, ob.args or {}, O)
    elseif k == "axes" then S:obj_axes(m)
    elseif k == "dandelin" then S:obj_dandelin(m)
    elseif S["obj_" .. k] then S["obj_" .. k](S, m, ob.args or {}, O)
    else warn("unbekanntes Szenenobjekt " .. k)
    end
    placewarn()
  end
  -- Kurven feiner unterteilen braucht die Szenengroesse: nachtraeglich
  local bb = { huge, -huge }
  for _, f in ipairs(S.faces) do for _, p in ipairs(f.poly) do for kk = 1, 3 do bb[1] = math.min(bb[1], p[kk]); bb[2] = math.max(bb[2], p[kk]) end end end
  S:render()
end

------------------------------------------------------------------------
-- 6. Bibliotheken
------------------------------------------------------------------------
C.cmds = { conic = cmd_conic, dandelinsection = cmd_dandelinsection, scene = cmd_scene }
C.h = {
  warn = warn, num = num, numlist = numlist, point = point, pointlist = pointlist, bool = bool,
  showopt = showopt, fmt = fmt, fmt3 = fmt3, trim = trim, splittop = split_top, strip = strip_braces,
  parse = parse_opts, mathenv = mathenv, emit = emit, setvalue = setvalue, passthrough = passthrough,
  add = add, sub = sub, mul = mul, dot = dot, cross = cross, norm = norm, unit = unit, lerp = lerp,
  matmul = matmul, transpose = transpose, matvec = matvec, det3 = det3, v3 = v3,
  conic = conic, coeffs = coeffs, matrix = matrix, adjugate = adjugate, through5 = through5,
  joinline = joinline, normline = normline, getconic = getconic, register = register, entry = entry,
  typenames = typenames, kindname = kindname, normalform = normalform, generalform = generalform,
  setconic = set_conic_values, clipbox = clipbox, xy = xy, sty = sty, path = emit_path,
  line = emit_line, dot2 = emit_dot, coord = emit_coord, curves = curves,
  Scene = Scene, Quad = Quad, Plane = Plane, make_plane = make_plane, plane_frame = plane_frame,
  clip_poly = clip_poly, section_conic = section_conic, clip_by = clip_by, simplify = simplify, dandelin = dandelin_geometry,
}
local loaded = {}
function C.loadlib(name)
  if loaded[name] then return end
  loaded[name] = true
  require("hhgym-conics-" .. name)(C, C.h)
end

------------------------------------------------------------------------
-- Einstieg
------------------------------------------------------------------------
function C.run(spec)
  out, curbox = {}, nil
  for i = #warnings, 1, -1 do warnings[i] = nil end
  registry = spec.defs or {}
  C.solutions = spec.solutions
  C.lang = spec.lang or "de"
  emit("\\hhgymcachedhash{" .. (spec.hash or "") .. "}")
  local ok, err = pcall(function()
    if spec.lib then C.loadlib(spec.lib) end
    local f = C.cmds[spec.cmd]
    if f then
      place(parse_opts(spec.opts).map)
      f(spec)
      placewarn()
    else warn("unbekannter Befehl " .. tostring(spec.cmd)) end
  end)
  if not ok then warn("Lua-Fehler: " .. tostring(err)) end
  for _, w in ipairs(warnings) do
    emit("\\cq@warn{" .. w:gsub("[\\{}%%#&$_^~]", "") .. "}")
  end
  local f = io.open(spec.outfile, "w")
  f:write(table.concat(out, "\n"), "\n")
  f:close()
end

return C
