-- hhgym-lux-calc-optics.lua -- Rechenkern der geometrischen Optik (2D)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local O = require('hhgym-lux-calc-optics')
-- Stoffe
--   O.material(spec)              -> { name=, n=function(nm) }  oder nil, Fehlertext
--                                    spec: Name, Zahl, 'nd/Vd' oder Cauchy 'A,B,C' (Mikrometer)
--   O.dispersed(mat, k)           -> Stoff mit k-facher Dispersion (nur zur Veranschaulichung)
--   O.abbe(mat)                   -> Abbe-Zahl
-- Grundformeln (Winkel im Bogenmass)
--   O.snell(a, n1, n2)            -> Brechungswinkel oder nil (Totalreflexion)
--   O.critical(n1, n2), O.brewster(n1, n2), O.mindeviation(A, n)
--   O.fresnel(a, n1, n2)          -> Rs, Rp (Reflexionsgrade)
--   O.refract(d, nv, n1, n2)      -> Richtung oder nil;  O.reflect(d, nv)
-- Matrizenoptik (y, u) mit u = Steigung
--   O.mul, O.space(d), O.thin(f), O.surface(R, n1, n2), O.cardinal(M, n1, n2)
--   O.thicklens(R1, R2, d, n, n0) -> f, H, H'  (ab erstem bzw. zweitem Scheitel)
--   O.lensradii(f, shape, d, n, n0, R1) -> R1, R2
--   O.image(f, g)                 -> b (Schulkonvention; math.huge, wenn g = f)
-- Strahlverfolgung
--   O.world{ n0=mat }, W:add(element), O.trace(W, p, d, nm, opts) -> Weg
-- Element: { surfaces = {...}, inside = function(x, y), mat = Stoff }
-- Flaeche: { t='seg', a=, b= } | { t='circle', c=, r= } |
--          { t='conic', o=Scheitel, u=Achse, c=Kruemmung, k=Kegelkonstante, h=halbe Hoehe
--            [, h0=halbe Hoehe eines Lochs in der Mitte] }
--   beim Kreis begrenzen a1, a2 (Grad, a1 < a2) den Bogen
--   dazu act = 'refract' | 'mirror' | 'absorb' | 'thinlens' | 'thinmirror',
--   front = Normale der spiegelnden Seite, f = Brennweite der idealen Elemente
-- Beugung und duenne Schichten (Laengen in m, s = sin(Winkel))
--   O.slits(N, b, d, lam), O.airy(D, lam) -> Funktion s -> I/I0 im Fernfeld
--   O.nearfield(open, lam, L)     -> Funktion x -> I/I0 (Fresnel-Integrale)
--   O.grating(m, g, lam, a)       -> Winkel der Ordnung m oder nil
--   O.film(n0, n1, n2, d, a, lam) -> Rs, Rp mit allen Mehrfachreflexionen
-- Regenbogen und Medien mit stetiger Brechzahl
--   O.dropangle(b, n, k)          -> Winkel zum Gegenpunkt der Sonne (Stossparameter b, k Reflexionen)
--   O.rainbow(n, k)               -> Regenbogenwinkel, Stossparameter b
--   O.grin(nf, dnf, p, d, ds, stop) -> Punkte, Richtung (n haengt nur von y ab)
-- Brechungsindizes: refractiveindex.info-Datenbank (CC0), Quellen je Eintrag.
local O = {}
local K = require('hhgym-base')
local sqrt, abs, sin, cos, asin, acos, tan, atan = math.sqrt, math.abs, math.sin, math.cos,
  math.asin, math.acos, math.tan, math.atan
local pi, huge = math.pi, math.huge

------------------------------------------------------------------------
-- Stoffe
------------------------------------------------------------------------
local function sellmeier(co)      -- n^2 = 1 + sum B L^2/(L^2 - C)
  return function(nm)
    local L2, s = (nm / 1000) ^ 2, 1
    for i = 1, #co, 2 do s = s + co[i] * L2 / (L2 - co[i+1]) end
    return sqrt(s)
  end
end
local function sellmeier1(co)     -- wie oben, C = Wellenlaenge (quadriert)
  local q = {}
  for i = 1, #co, 2 do q[i], q[i+1] = co[i], co[i+1] ^ 2 end
  return sellmeier(q)
end
local function cauchy(co)         -- n = A + B/L^2 + C/L^4
  return function(nm)
    local L2 = (nm / 1000) ^ 2
    return co[1] + (co[2] or 0) / L2 + (co[3] or 0) / (L2 * L2)
  end
end
local function const(n) return function() return n end end

O.materials = {}
local M = O.materials
local function def(names, f, de, en)
  local mat = { name = names[1], n = f, de = de, en = en or names[1] }
  for _, k in ipairs(names) do M[k:lower()] = mat end
end
def({ "vacuum", "vakuum" }, const(1), "Vakuum", "vacuum")
def({ "air", "luft" }, const(1.000277), "Luft", "air")                                  -- 589 nm, 15 Grad C
def({ "water", "wasser", "h2o" }, sellmeier{ 5.684027565E-1, 5.101829712E-3, 1.726177391E-1,
  1.821153936E-2, 2.086189578E-2, 2.620722293E-2, 1.130748688E-1, 1.069792721E1 }, "Wasser", "water")  -- Daimon, Masumura 2007, 20 Grad C
def({ "ethanol" }, cauchy{ 1.35265, 0.00306, 0.00002 }, "Ethanol", "ethanol")           -- Rheims 1997
def({ "glycerol", "glycerin" }, cauchy{ 1.45797, 0.00598, -0.00036 }, "Glycerin", "glycerol") -- Rheims 1997
def({ "silica", "quartz glass", "quarzglas" }, sellmeier1{ 0.6961663, 0.0684043, 0.4079426, 0.1162414,
  0.8974794, 9.896161 }, "Quarzglas", "fused silica")                                   -- Malitson 1965
def({ "diamond", "diamant" }, sellmeier1{ 0.3306, 0.1750, 4.3356, 0.1060 }, "Diamant", "diamond")  -- Peter 1923
def({ "sapphire", "saphir" }, sellmeier1{ 1.4313493, 0.0726631, 0.65054713, 0.1193242, 5.3414021,
  18.028251 }, "Saphir (ordentlich)", "sapphire (ordinary)")                            -- Malitson, Dodge 1972
def({ "pmma", "acrylic", "plexiglas" }, sellmeier{ 1.1819, 0.011313 }, "Acrylglas", "acrylic glass") -- Sultanova 2009
def({ "polycarbonate", "polycarbonat" }, sellmeier{ 1.4182, 0.021304 }, "Polycarbonat", "polycarbonate") -- Sultanova 2009
-- optische Glaeser, Schott
for name, co in pairs{
  ["N-BK7"] = { 1.03961212, 0.00600069867, 0.231792344, 0.0200179144, 1.01046945, 103.560653 },
  ["N-K5"] = { 1.08511833, 0.00661099503, 0.199562005, 0.024110866, 0.930511663, 111.982777 },
  ["N-BAK4"] = { 1.28834642, 0.00779980626, 0.132817724, 0.0315631177, 0.945395373, 105.965875 },
  ["N-SK16"] = { 1.34317774, 0.00704687339, 0.241144399, 0.0229005, 0.994317969, 92.7508526 },
  ["F2"] = { 1.34533359, 0.00997743871, 0.209073176, 0.0470450767, 0.937357162, 111.886764 },
  ["SF10"] = { 1.61625977, 0.0127534559, 0.259229334, 0.0581983954, 1.07762317, 116.60768 },
  ["SF15"] = { 1.53925927, 0.0119307961, 0.247620926, 0.0556077536, 1.03816409, 116.416747 },
  ["N-SF5"] = { 1.52481889, 0.011254756, 0.187085527, 0.0588995392, 1.42729015, 129.141675 },
  ["N-SF11"] = { 1.73759695, 0.013188707, 0.313747346, 0.0623068142, 1.89878101, 155.23629 },
  ["N-LASF9"] = { 2.00029547, 0.0121426017, 0.298926886, 0.0538736236, 1.80691843, 156.530829 },
} do
  local alias = { name, (name:gsub("^N%-", "")) }
  if name == "N-BK7" then alias[#alias+1] = "crown"; alias[#alias+1] = "glass"; alias[#alias+1] = "glas" end
  if name == "F2" then alias[#alias+1] = "flint" end
  def(alias, sellmeier(co), name, name)
end
O.lines = { C = 656.2725, d = 587.5618, F = 486.1327, D = 589.3 }

function O.material(spec)
  if type(spec) == "table" then return spec end
  local s = K.trim(K.stripbraces(tostring(spec)))
  local x = tonumber(s)
  if x then return { name = s, n = const(x), de = "$n=" .. s .. "$", en = "$n=" .. s .. "$" } end
  if M[s:lower()] then return M[s:lower()] end
  local nd, V = s:match("^([%d%.]+)%s*/%s*([%d%.]+)$")
  if nd and tonumber(nd) and tonumber(V) then
    nd, V = tonumber(nd), tonumber(V)
    local function q(l) return (l / 1000) ^ -2 end
    local B = (nd - 1) / V / (q(O.lines.F) - q(O.lines.C))
    return { name = s, n = cauchy{ nd - B * q(O.lines.d), B }, de = s, en = s }
  end
  local co = {}
  for _, v in ipairs(K.splittop(s)) do co[#co+1] = tonumber(K.trim(v)) end
  if #co >= 2 and #co == #K.splittop(s) then return { name = s, n = cauchy(co), de = s, en = s } end
  return nil, "Stoff '" .. s .. "' unbekannt"
end
function O.dispersed(mat, k)
  if not k or k == 1 then return mat end
  local n0 = mat.n(O.lines.d)
  return setmetatable({ n = function(nm) return n0 + k * (mat.n(nm) - n0) end }, { __index = mat })
end
function O.abbe(mat)
  local dn = mat.n(O.lines.F) - mat.n(O.lines.C)
  if dn == 0 then return huge end
  return (mat.n(O.lines.d) - 1) / dn
end

------------------------------------------------------------------------
-- Grundformeln
------------------------------------------------------------------------
function O.snell(a, n1, n2)
  local s = n1 / n2 * sin(a)
  if abs(s) > 1 then return nil end
  return asin(s)
end
function O.critical(n1, n2) if n1 <= n2 then return nil end return asin(n2 / n1) end
function O.brewster(n1, n2) return atan(n2 / n1) end
function O.mindeviation(A, n)
  local s = n * sin(A / 2)
  if s > 1 then return nil end
  return 2 * asin(s) - A
end
function O.fresnel(a, n1, n2)
  local b = O.snell(a, n1, n2)
  if not b then return 1, 1 end
  local ca, cb = cos(a), cos(b)
  local rs = (n1 * ca - n2 * cb) / (n1 * ca + n2 * cb)
  local rp = (n2 * ca - n1 * cb) / (n2 * ca + n1 * cb)
  return rs * rs, rp * rp
end
function O.reflect(d, nv)
  local c = d[1] * nv[1] + d[2] * nv[2]
  return { d[1] - 2 * c * nv[1], d[2] - 2 * c * nv[2] }
end
-- nv zeigt dem Strahl entgegen
function O.refract(d, nv, n1, n2)
  local r, ci = n1 / n2, -(d[1] * nv[1] + d[2] * nv[2])
  local k = 1 - r * r * (1 - ci * ci)
  if k < 0 then return nil end
  local q = r * ci - sqrt(k)
  return { r * d[1] + q * nv[1], r * d[2] + q * nv[2] }
end

------------------------------------------------------------------------
-- Matrizenoptik: (y', u') = M (y, u)
------------------------------------------------------------------------
function O.mul(A, B)
  return { A[1]*B[1] + A[2]*B[3], A[1]*B[2] + A[2]*B[4], A[3]*B[1] + A[4]*B[3], A[3]*B[2] + A[4]*B[4] }
end
function O.space(d) return { 1, d, 0, 1 } end
function O.thin(f) return { 1, 0, -1 / f, 1 } end
function O.surface(R, n1, n2)
  if abs(R) == huge then return { 1, 0, 0, n1 / n2 } end
  return { 1, 0, (n1 - n2) / (R * n2), n1 / n2 }
end
-- f (bildseitig), Hauptebenen H ab Eingang, H' ab Ausgang (in Lichtrichtung positiv)
function O.cardinal(Q)
  local A, C, D = Q[1], Q[3], Q[4]
  if abs(C) < 1e-12 then return huge, 0, 0 end
  local det = Q[1] * Q[4] - Q[2] * Q[3]
  return -1 / C, (D - det) / C, (1 - A) / C
end
function O.thicklens(R1, R2, d, n, n0)
  n0 = n0 or 1
  local Q = O.mul(O.surface(R2, n, n0), O.mul(O.space(d), O.surface(R1, n0, n)))
  return O.cardinal(Q)
end
-- Radien (Vorzeichen der technischen Optik: Mittelpunkt in Lichtrichtung > 0)
function O.lensradii(f, shape, d, n, n0, R1)
  local m = n / (n0 or 1)
  if R1 then             -- R2 aus f und R1
    local P1 = abs(R1) == huge and 0 or (m - 1) / R1
    local q = 1 - P1 * d / m
    local P2 = (1 / f - P1) / q
    return R1, P2 == 0 and huge or (1 - m) / P2
  end
  if shape == "plano first" then return huge, -(m - 1) * f end
  if shape == "plano last" then return (m - 1) * f, huge end
  local u
  if d == 0 then u = 1 / (2 * (m - 1) * f)
  else
    local w = 1 - d / (m * f)
    if w < 0 then return nil end
    u = m * (1 - sqrt(w)) / ((m - 1) * d)
  end
  return 1 / u, -1 / u
end
function O.image(f, g)
  local p = 1 / f - 1 / g
  if abs(p) < 1e-12 then return huge end
  return 1 / p
end

------------------------------------------------------------------------
-- Flaechen
------------------------------------------------------------------------
-- Pfeilhoehe einer Kegelschnittflaeche
function O.sag(c, k, h)
  local w = 1 - (1 + k) * c * c * h * h
  if w < 0 then return nil end
  return c * h * h / (1 + sqrt(w))
end
local sag = O.sag
local EPS = 1e-7
local function unit(x, y) local l = sqrt(x*x + y*y) return { x / l, y / l } end
local hit = {}
function hit.seg(s, p, d)
  local ex, ey = s.b[1] - s.a[1], s.b[2] - s.a[2]
  local den = d[1] * ey - d[2] * ex
  if abs(den) < 1e-14 then return nil end
  local wx, wy = s.a[1] - p[1], s.a[2] - p[2]
  local t = (wx * ey - wy * ex) / den
  local v = (wx * d[2] - wy * d[1]) / den
  if t > EPS and v >= -1e-9 and v <= 1 + 1e-9 then return t, unit(-ey, ex) end
end
function hit.circle(s, p, d)
  local x, y = p[1] - s.c[1], p[2] - s.c[2]
  local b, c = x * d[1] + y * d[2], x * x + y * y - s.r * s.r
  local w = b * b - c
  if w < 0 then return nil end
  w = sqrt(w)
  for _, t in ipairs{ -b - w, -b + w } do
    if t > EPS then
      local nx, ny = (x + t * d[1]) / s.r, (y + t * d[2]) / s.r
      if not s.a1 or (math.deg(atan(ny, nx)) - s.a1 + 1e-7) % 360 <= s.a2 - s.a1 + 2e-7 then
        return t, { nx, ny }
      end
    end
  end
end
-- c (h^2 + (1+k) x^2) - 2 x = 0 in Koordinaten (x laengs u, h quer) ab dem Scheitel
function hit.conic(s, p, d)
  local u = s.u
  local px, py = p[1] - s.o[1], p[2] - s.o[2]
  local x, h = px * u[1] + py * u[2], -px * u[2] + py * u[1]
  local dx, dh = d[1] * u[1] + d[2] * u[2], -d[1] * u[2] + d[2] * u[1]
  local c, q = s.c, 1 + (s.k or 0)
  local A = c * (dh * dh + q * dx * dx)
  local B = c * (h * dh + q * x * dx) - dx
  local C = c * (h * h + q * x * x) - 2 * x
  local ts
  if abs(A) < 1e-13 then
    if abs(B) < 1e-14 then return nil end
    ts = { -C / (2 * B) }
  else
    local w = B * B - A * C
    if w < 0 then return nil end
    w = sqrt(w)
    ts = { (-B - w) / A, (-B + w) / A }
    if ts[1] > ts[2] then ts[1], ts[2] = ts[2], ts[1] end
  end
  for _, t in ipairs(ts) do
    if t > EPS then
      local X, H = x + t * dx, h + t * dh
      local z = abs(H) <= s.h + 1e-9 and abs(H) >= (s.h0 or 0) and sag(c, s.k or 0, H)
      if z and abs(z - X) < 1e-6 * (1 + abs(X)) then
        local nx, nh = c * q * X - 1, c * H     -- Gradient
        return t, unit(nx * u[1] - nh * u[2], nx * u[2] + nh * u[1])
      end
    end
  end
end
O.hit = hit

------------------------------------------------------------------------
-- Szene und Strahlverfolgung
------------------------------------------------------------------------
local World = {}
World.__index = World
function O.world(o) return setmetatable({ n0 = o and o.n0 or M.vacuum, elements = {} }, World) end
function World:add(e) self.elements[#self.elements+1] = e return e end
-- Stoff an einem Punkt: das zuletzt gesetzte Element gewinnt
function World:at(x, y)
  for i = #self.elements, 1, -1 do
    local e = self.elements[i]
    if e.mat and e.inside and e.inside(x, y) then return e.mat, e end
  end
  return self.n0
end
function World:first(p, d)
  local bt, bn, bs, be
  for _, e in ipairs(self.elements) do
    for _, s in ipairs(e.surfaces) do
      local t, n = hit[s.t](s, p, d)
      if t and (not bt or t < bt - 1e-9) then bt, bn, bs, be = t, n, s, e end
    end
  end
  return bt, bn, bs, be
end

-- ideale Linse / idealer Spiegel: Steigung aendert sich um -h/f
local function ideal(s, q, d)
  local ux, uy = -(s.b[2] - s.a[2]), s.b[1] - s.a[1]
  local u = unit(ux, uy)
  local v = { -u[2], u[1] }
  local mx, my = (s.a[1] + s.b[1]) / 2, (s.a[2] + s.b[2]) / 2
  local h = (q[1] - mx) * v[1] + (q[2] - my) * v[2]
  local dx, dh = d[1] * u[1] + d[2] * u[2], d[1] * v[1] + d[2] * v[2]
  local m = dh / abs(dx) - h / s.f
  local sg = dx > 0 and 1 or -1
  if s.act == "thinmirror" then sg = -sg end
  return unit(sg * u[1] + m * v[1], sg * u[2] + m * v[2])
end

-- Weg eines Strahls. opts: hits (Hoechstzahl, 60), partial (Teilreflexion),
--   min (kleinste Intensitaet, 0.02)
-- Weg: { points, hits = {{p=, n=, kind=, a=, b=, n1=, n2=, e=}}, d = letzte Richtung,
--        stopped = bool, I = Intensitaet, optical = optische Laenge, children = {Wege} }
function O.trace(W, p, d, nm, opts)
  opts = opts or {}
  local maxhits, minI = opts.hits or 60, opts.min or 0.02
  local function run(p0, d0, I, depth)
    local P = { points = { { p0[1], p0[2] } }, hits = {}, I = I, I0 = I, optical = 0, children = {}, d0 = d0 }
    local x, y, dir = p0[1], p0[2], unit(d0[1], d0[2])
    P.d0 = dir
    P.dirs = { dir }
    while true do
      if depth >= maxhits then P.limit = true; break end
      local t, nv, s, e = W:first({ x, y }, dir)
      if not t then break end
      local q = { x + t * dir[1], y + t * dir[2] }
      if dir[1] * nv[1] + dir[2] * nv[2] > 0 then nv = { -nv[1], -nv[2] } end
      local e1 = 1e-5
      local m1 = W:at(q[1] - e1 * dir[1], q[2] - e1 * dir[2])
      local m2 = W:at(q[1] + e1 * dir[1], q[2] + e1 * dir[2])
      local n1, n2 = m1.n(nm), m2.n(nm)
      local act = s.act or "refract"
      local ca = -(dir[1] * nv[1] + dir[2] * nv[2])
      local a = acos(math.min(1, ca))
      if (act == "mirror" or act == "thinmirror") and s.front
        and dir[1] * s.front[1] + dir[2] * s.front[2] > 0 then act = "absorb" end
      local h = { p = q, n = nv, a = a, n1 = n1, n2 = n2, e = e, d1 = dir }
      local new
      if act == "absorb" then h.kind = "absorb"
      elseif act == "mirror" then new = O.reflect(dir, nv); h.kind = "reflect"; h.b = a
      elseif act == "thinlens" or act == "thinmirror" then
        new = ideal(s, q, dir); h.kind = act
        h.b = acos(math.min(1, abs(new[1] * nv[1] + new[2] * nv[2])))
      elseif m1 == m2 then new = dir; h.kind = "pass"; h.b = a
      else
        new = O.refract(dir, nv, n1, n2)
        if new then
          h.kind = "refract"; h.b = O.snell(a, n1, n2)
          if opts.partial then
            local Rs, Rp = O.fresnel(a, n1, n2)
            local R = (Rs + Rp) / 2
            if I * R >= minI then
              P.children[#P.children+1] = run(q, O.reflect(dir, nv), I * R, depth + 1)
            end
            I = I * (1 - R)
          end
        else new = O.reflect(dir, nv); h.kind = "total"; h.b = a end
      end
      P.optical = P.optical + n1 * t
      depth = depth + 1
      if h.kind ~= "pass" then
        P.points[#P.points+1] = q
        P.hits[#P.hits+1] = h
        h.I = I
        if new then h.d2 = new; P.dirs[#P.dirs+1] = new end
      end
      if not new then P.stopped = true; break end
      if opts.partial and I < minI then P.stopped = true; break end
      x, y, dir = q[1], q[2], new
    end
    P.d, P.I = dir, I
    return P
  end
  return run(p, d, opts.I or 1, 0)
end

------------------------------------------------------------------------
-- Regenbogen
------------------------------------------------------------------------
-- Ablenkung im Tropfen: D = 2 (i - r) + k (pi - 2 r); der Bogen erscheint unter
-- |pi - D| (modulo 2 pi) um den Gegenpunkt der Sonne
function O.dropangle(b, n, k)
  k = k or 1
  local i, r = asin(b), asin(b / n)
  local D = (2 * (i - r) + k * (pi - 2 * r)) % (2 * pi)
  return abs(pi - D)
end
-- kleinste Ablenkung: cos^2 i = (n^2 - 1) / (k (k + 2))
function O.rainbow(n, k)
  k = k or 1
  local c2 = (n * n - 1) / (k * (k + 2))
  if c2 >= 1 or c2 <= 0 then return nil end
  local b = sqrt(1 - c2)
  return O.dropangle(b, n, k), b
end

------------------------------------------------------------------------
-- Geschichtetes Medium: d/ds (n dr/ds) = grad n, Runge-Kutta 4. Ordnung
------------------------------------------------------------------------
function O.grin(nf, dnf, p, d, ds, stop)
  local x, y = p[1], p[2]
  local u = unit(d[1], d[2])
  local n = nf(y)
  local px, py = n * u[1], n * u[2]             -- optischer Impuls, px bleibt erhalten
  local pts = { { x, y } }
  for _ = 1, 20000 do
    local function der(y_, py_)
      local m = nf(y_)
      return px / m, py_ / m, dnf(y_)
    end
    local ax, ay, ap = der(y, py)
    local bx, by, bp = der(y + ds / 2 * ay, py + ds / 2 * ap)
    local cx, cy, cp = der(y + ds / 2 * by, py + ds / 2 * bp)
    local ex, ey, ep = der(y + ds * cy, py + ds * cp)
    local x1 = x + ds / 6 * (ax + 2 * bx + 2 * cx + ex)
    local y1 = y + ds / 6 * (ay + 2 * by + 2 * cy + ey)
    py = py + ds / 6 * (ap + 2 * bp + 2 * cp + ep)
    local t = stop(x, y, x1, y1)                -- Anteil des letzten Schritts oder nil
    if t then
      pts[#pts+1] = { x + t * (x1 - x), y + t * (y1 - y) }
      return pts, unit(px, py), true
    end
    x, y = x1, y1
    pts[#pts+1] = { x, y }
  end
  return pts, unit(px, py), false
end

------------------------------------------------------------------------
-- Wellenoptik (alle Laengen in derselben Einheit)
------------------------------------------------------------------------
local N = require("hhgym-cas-num")
local function sinc(x) return abs(x) < 1e-9 and 1 or sin(x) / x end
-- Fernfeld (Fraunhofer) von n Spalten der Breite b im Abstand d, s = sin(Winkel):
-- Intensitaet und Huellkurve, beide im Maximum 1
function O.slits(n, b, d, lam)
  return function(s)
    local e = sinc(math.pi * b * s / lam) ^ 2
    if n == 1 then return e, e end
    local q = math.pi * d * s / lam
    local u = sin(q)
    local g = abs(u) < 1e-7 and 1 or sin(n * q) / (n * u)
    return e * g * g, e
  end
end
-- Lochblende mit Durchmesser D (Airy-Scheibchen); erstes Minimum bei O.airy1 * lam / D
O.airy1 = 1.2196698912665045
function O.airy(D, lam)
  return function(s)
    local u = math.pi * D * s / lam
    if abs(u) < 1e-6 then return 1 end
    return (2 * N.besselJ(1, u) / u) ^ 2
  end
end
-- Nahfeld (Fresnel) hinter Oeffnungen {{a, b}, ...} im Abstand L; 1 = Intensitaet ohne Hindernis
function O.nearfield(open, lam, L)
  local k = sqrt(2 / (lam * L))
  return function(x)
    local c, s = 0, 0
    for _, o in ipairs(open) do
      local c1, s1 = N.fresnel((o[1] - x) * k)
      local c2, s2 = N.fresnel((o[2] - x) * k)
      c, s = c + c2 - c1, s + s2 - s1
    end
    return (c * c + s * s) / 2
  end
end
-- Gitter: Winkel der Ordnung m bei Einfallswinkel a; nil, wenn es sie nicht gibt
function O.grating(m, g, lam, a)
  local s = sin(a or 0) + m * lam / g
  if abs(s) <= 1 then return asin(s) end
end
-- Schicht der Dicke d (n1) zwischen n0 und n2: reflektierter Anteil Rs, Rp mit allen
-- Mehrfachreflexionen
function O.film(n0, n1, n2, d, a, lam)
  local s0 = n0 * sin(a)
  if s0 >= n1 or s0 >= n2 then return 1, 1 end
  local c0, c1, c2 = cos(a), sqrt(1 - (s0 / n1) ^ 2), sqrt(1 - (s0 / n2) ^ 2)
  local q = 4 * math.pi * n1 * d * c1 / lam
  local function R(r, t)
    local z = 2 * r * t * cos(q)
    return (r * r + t * t + z) / (1 + r * r * t * t + z)
  end
  return R((n0 * c0 - n1 * c1) / (n0 * c0 + n1 * c1), (n1 * c1 - n2 * c2) / (n1 * c1 + n2 * c2)),
    R((n1 * c0 - n0 * c1) / (n1 * c0 + n0 * c1), (n2 * c1 - n1 * c2) / (n2 * c1 + n1 * c2))
end

return O
