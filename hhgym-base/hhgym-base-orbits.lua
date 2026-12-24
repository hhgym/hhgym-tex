-- hhgym-base-orbits.lua -- Himmelsmechanik der hhgym-tex-Pakete (SI-Einheiten)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local O = require('hhgym-base-orbits')   (registriert Modelle in hhgym-base-model)
--   O.orbit{a=, e=, mu=, omega=}        -> Bahn (Ellipse, Parabel, Hyperbel)
--   O.from_rv(mu, r, v, gamma)          -> Bahn aus Abstand, Geschwindigkeit, Bahnwinkel
--   O.kepler_E(M, e)                    -> exzentrische (bzw. hyperbolische) Anomalie
--   O.state(orb, t) / O.state_nu(orb, nu) -> x, y, vx, vy, r, nu
--   O.hohmann(mu, r1, r2)               -> dv1, dv2, Zeit, a des Transfers
--   O.lagrange(mu)                      -> L1..L5 (Einheiten des Abstands, Schwerpunkt im Ursprung)
--   O.roche(x, y, mu)                   -> Jacobi-/Roche-Potential im mitrotierenden System
--   O.eggleton(q)                       -> Radius des Roche-Volumens / Abstand (Eggleton 1983)
--   O.contours(f, box, n, levels)       -> Hoehenlinien (marching squares) als Polylinien
--   O.integrate(bodies, x0, v0, t, opts)-> Bahn eines Probekoerpers im Feld fester Massen
local U = require('hhgym-base-units')
local N = require('hhgym-base-num')
local Mo = require('hhgym-base-model')
local O = {}

local pi, sqrt, sin, cos, abs, atan2 = math.pi, math.sqrt, math.sin, math.cos, math.abs, math.atan
local exp, log = math.exp, math.log
local G = U.const.G.value
local GMsun = G * U.const.Msun.value
O.G = G

local function sinh(x) return (exp(x) - exp(-x)) / 2 end
local function cosh(x) return (exp(x) + exp(-x)) / 2 end
local function atanh(x) return 0.5 * log((1 + x) / (1 - x)) end

-----------------------------------------------------------------------------
-- Keplerbahn
-----------------------------------------------------------------------------
-- p (Halbparameter), e, mu, omega (Drehung der Apsidenlinie, rad)
function O.orbit(t)
  local o = { mu = t.mu or GMsun, e = t.e or 0, omega = t.omega or 0 }
  local e = o.e
  if t.p then o.p = t.p
  elseif t.rp then o.p = t.rp * (1 + e)
  elseif t.a then o.p = t.a * (1 - e * e) end
  if not o.p then error("Bahn: a, rp oder p fehlt", 0) end
  if abs(e - 1) < 1e-12 then o.kind = "parabola"; o.a = math.huge
  else o.a = o.p / (1 - e * e); o.kind = e < 1 and "ellipse" or "hyperbola" end
  if e == 0 then o.kind = "circle" end
  o.rp = o.p / (1 + e)
  o.ra = e < 1 and o.p / (1 - e) or math.huge
  o.b = e < 1 and o.a * sqrt(1 - e * e) or (e > 1 and -o.a * sqrt(e * e - 1) or nil)
  o.h = sqrt(o.mu * o.p)                         -- spezifischer Drehimpuls
  o.energy = e ~= 1 and -o.mu / (2 * o.a) or 0   -- spezifische Energie
  if e < 1 then
    o.n = sqrt(o.mu / o.a ^ 3)
    o.T = 2 * pi / o.n
  elseif e > 1 then
    o.n = sqrt(o.mu / (-o.a) ^ 3)
  else
    o.n = 2 * sqrt(o.mu / o.p ^ 3)
  end
  o.vp = o.h / o.rp
  o.va = e < 1 and o.h / o.ra or nil
  o.vinf = e > 1 and sqrt(-o.mu / o.a) or (e == 1 and 0 or nil)
  o.nu_max = e >= 1 and math.acos(-1 / e) or pi   -- Grenzwinkel der Asymptoten
  return o
end

-- Bahn aus Abstand r, Geschwindigkeit v und Bahnwinkel gamma (gegen die Senkrechte
-- zum Fahrstrahl, 0 = Geschwindigkeit senkrecht zu r)
function O.from_rv(mu, r, v, gamma, omega)
  gamma = gamma or 0
  local h = r * v * cos(gamma)
  local en = v * v / 2 - mu / r
  local e = sqrt(math.max(0, 1 + 2 * en * h * h / (mu * mu)))
  local p = h * h / mu
  -- wahre Anomalie am Startpunkt
  local nu = 0
  if e > 1e-10 then
    local cnu = (p / r - 1) / e
    cnu = math.max(-1, math.min(1, cnu))
    nu = math.acos(cnu)
    if sin(gamma) < 0 then nu = -nu end
  end
  local o = O.orbit { p = p, e = e, mu = mu, omega = (omega or 0) - nu }
  o.nu0 = nu
  return o
end

-- Keplergleichung: Ellipse M = E - e sin E, Hyperbel M = e sinh H - H, Parabel (Barker)
function O.kepler_E(M, e)
  if e < 1 then
    M = M - 2 * pi * math.floor((M + pi) / (2 * pi))
    local E = e < 0.8 and M or pi * (M >= 0 and 1 or -1)
    for _ = 1, 60 do
      local d = (E - e * sin(E) - M) / (1 - e * cos(E))
      E = E - d
      if abs(d) < 1e-14 then break end
    end
    return E
  elseif e > 1 then
    local H = M >= 0 and log(2 * abs(M) / e + 1.8) or -log(2 * abs(M) / e + 1.8)
    for _ = 1, 80 do
      local d = (e * sinh(H) - H - M) / (e * cosh(H) - 1)
      H = H - d
      if abs(d) < 1e-14 then break end
    end
    return H
  end
  -- Parabel: M = D + D^3/3 mit D = tan(nu/2)
  local s = 1.5 * M
  local w = (s + sqrt(s * s + 1)) ^ (1 / 3)
  return w - 1 / w
end

-- Zustand zur wahren Anomalie nu (Perizentrum bei nu = 0), Ebene der Bahn
function O.state_nu(o, nu)
  local r = o.p / (1 + o.e * cos(nu))
  local th = nu + o.omega
  local x, y = r * cos(th), r * sin(th)
  local k = sqrt(o.mu / o.p)
  local vr, vt = k * o.e * sin(nu), k * (1 + o.e * cos(nu))
  local vx = vr * cos(th) - vt * sin(th)
  local vy = vr * sin(th) + vt * cos(th)
  return x, y, vx, vy, r, nu
end
-- wahre Anomalie zur Zeit t seit dem Perizentrumsdurchgang
function O.nu_of_t(o, t)
  local e = o.e
  if e < 1 then
    local E = O.kepler_E(o.n * t, e)
    return 2 * atan2(sqrt(1 + e) * sin(E / 2), sqrt(1 - e) * cos(E / 2))
  elseif e > 1 then
    local H = O.kepler_E(o.n * t, e)
    return 2 * atan2(sqrt(e + 1) * sinh(H / 2), sqrt(e - 1) * cosh(H / 2))
  end
  local D = O.kepler_E(o.n * t / 2 * 2, 1)
  return 2 * atan2(D, 1)
end
function O.state(o, t) return O.state_nu(o, O.nu_of_t(o, t)) end
-- Zeit seit dem Perizentrum zur wahren Anomalie
function O.t_of_nu(o, nu)
  local e = o.e
  if e < 1 then
    local E = 2 * atan2(sqrt(1 - e) * sin(nu / 2), sqrt(1 + e) * cos(nu / 2))
    return (E - e * sin(E)) / o.n
  elseif e > 1 then
    local H = 2 * atanh(sqrt((e - 1) / (e + 1)) * math.tan(nu / 2))
    return (e * sinh(H) - H) / o.n
  end
  local D = math.tan(nu / 2)
  return (D + D ^ 3 / 3) / o.n
end
function O.vis_viva(mu, r, a)
  if a == math.huge then return sqrt(2 * mu / r) end
  return sqrt(mu * (2 / r - 1 / a))
end

-----------------------------------------------------------------------------
-- Hohmann-Transfer
-----------------------------------------------------------------------------
function O.hohmann(mu, r1, r2)
  local at = (r1 + r2) / 2
  local v1, v2 = sqrt(mu / r1), sqrt(mu / r2)
  local vp, va = sqrt(mu * (2 / r1 - 1 / at)), sqrt(mu * (2 / r2 - 1 / at))
  local dv1, dv2 = vp - v1, v2 - va
  return { dv1 = dv1, dv2 = dv2, dv = abs(dv1) + abs(dv2), time = pi * sqrt(at ^ 3 / mu),
    a = at, v1 = v1, v2 = v2, vp = vp, va = va, e = abs(r2 - r1) / (r1 + r2),
    synodic = 2 * pi / abs(sqrt(mu / r1 ^ 3) - sqrt(mu / r2 ^ 3)),
    phase = pi - sqrt(mu / r2 ^ 3) * pi * sqrt(at ^ 3 / mu) }
end

-----------------------------------------------------------------------------
-- Eingeschraenktes Dreikoerperproblem (mitrotierend, Abstand 1, Schwerpunkt 0)
-- mu = m2/(m1+m2); m1 bei x = -mu, m2 bei x = 1-mu
-----------------------------------------------------------------------------
function O.roche(x, y, mu)
  local r1 = sqrt((x + mu) ^ 2 + y * y)
  local r2 = sqrt((x - 1 + mu) ^ 2 + y * y)
  if r1 < 1e-9 or r2 < 1e-9 then return -1e9 end
  return -(1 - mu) / r1 - mu / r2 - 0.5 * (x * x + y * y)
end
function O.roche_dx(x, mu)
  local d1, d2 = x + mu, x - 1 + mu
  return (1 - mu) * d1 / abs(d1) ^ 3 + mu * d2 / abs(d2) ^ 3 - x
end
function O.lagrange(mu)
  local f = function(x) return O.roche_dx(x, mu) end
  local eps = 1e-9
  local L1 = N.brent(f, -mu + eps, 1 - mu - eps, 1e-13)
  local L2 = N.brent(f, 1 - mu + eps, 3, 1e-13)
  local L3 = N.brent(f, -3, -mu - eps, 1e-13)
  return {
    { L1, 0 }, { L2, 0 }, { L3, 0 },
    { 0.5 - mu, sqrt(3) / 2 }, { 0.5 - mu, -sqrt(3) / 2 },
  }
end
-- Eggleton (1983): r_L/a fuer den Koerper mit q = M_Koerper / M_anderer
function O.eggleton(q)
  local q3 = q ^ (1 / 3)
  return 0.49 * q3 * q3 / (0.6 * q3 * q3 + log(1 + q3))
end

-----------------------------------------------------------------------------
-- Hoehenlinien (marching squares): f(x,y), box = {x0,x1,y0,y1}, n = Gitter
-- Rueckgabe: { [level] = { {x1,y1,x2,y2,...}, ... } } (Polylinien)
-----------------------------------------------------------------------------
function O.contours(f, box, nx, ny, levels)
  local x0, x1, y0, y1 = box[1], box[2], box[3], box[4]
  local dx, dy = (x1 - x0) / nx, (y1 - y0) / ny
  local F = {}
  for i = 0, nx do
    F[i] = {}
    for j = 0, ny do F[i][j] = f(x0 + i * dx, y0 + j * dy) end
  end
  local out = {}
  for _, lev in ipairs(levels) do
    local segs = {}
    local function ip(xa, ya, fa, xb, yb, fb)
      local t = (lev - fa) / (fb - fa)
      return xa + t * (xb - xa), ya + t * (yb - ya)
    end
    for i = 0, nx - 1 do
      for j = 0, ny - 1 do
        local xa, xb, ya, yb = x0 + i * dx, x0 + (i + 1) * dx, y0 + j * dy, y0 + (j + 1) * dy
        local f00, f10, f11, f01 = F[i][j], F[i + 1][j], F[i + 1][j + 1], F[i][j + 1]
        -- Zellen mit undefinierten Werten (nil) auslassen
        if f00 == nil or f10 == nil or f11 == nil or f01 == nil then goto continue end
        local pts = {}
        local function edge(xa_, ya_, fa, xb_, yb_, fb)
          if xb_ < xa_ or (xb_ == xa_ and yb_ < ya_) then
            xa_, ya_, fa, xb_, yb_, fb = xb_, yb_, fb, xa_, ya_, fa
          end
          if (fa < lev) ~= (fb < lev) then
            local px, py = ip(xa_, ya_, fa, xb_, yb_, fb)
            pts[#pts + 1] = { px, py }
          end
        end
        edge(xa, ya, f00, xb, ya, f10)
        edge(xb, ya, f10, xb, yb, f11)
        edge(xb, yb, f11, xa, yb, f01)
        edge(xa, yb, f01, xa, ya, f00)
        if #pts == 2 then segs[#segs + 1] = { pts[1], pts[2] }
        elseif #pts == 4 then
          local c = (f00 + f10 + f11 + f01) / 4
          if (c < lev) == (f00 < lev) then
            segs[#segs + 1] = { pts[1], pts[2] }; segs[#segs + 1] = { pts[3], pts[4] }
          else
            segs[#segs + 1] = { pts[1], pts[4] }; segs[#segs + 1] = { pts[2], pts[3] }
          end
        end
        ::continue::
      end
    end
    -- Segmente zu Linien verbinden
    local key = function(p) return string.format("%.9g,%.9g", p[1], p[2]) end
    local ends = {}
    for k, s in ipairs(segs) do
      for e = 1, 2 do
        local kk = key(s[e])
        ends[kk] = ends[kk] or {}
        table.insert(ends[kk], { k, e })
      end
    end
    local used, lines = {}, {}
    local function nextseg(p, cur)
      for _, it in ipairs(ends[key(p)] or {}) do
        if not used[it[1]] and it[1] ~= cur then return it end
      end
    end
    for k, s in ipairs(segs) do
      if not used[k] then
        used[k] = true
        local line = { s[1], s[2] }
        -- vorwaerts
        local cur, p = k, s[2]
        while true do
          local it = nextseg(p, cur)
          if not it then break end
          used[it[1]] = true
          local q = segs[it[1]][3 - it[2]]
          line[#line + 1] = q; p = q; cur = it[1]
        end
        -- rueckwaerts
        cur, p = k, s[1]
        while true do
          local it = nextseg(p, cur)
          if not it then break end
          used[it[1]] = true
          local q = segs[it[1]][3 - it[2]]
          table.insert(line, 1, q); p = q; cur = it[1]
        end
        lines[#lines + 1] = line
      end
    end
    out[#out + 1] = { level = lev, lines = lines }
  end
  return out
end

-----------------------------------------------------------------------------
-- Probekoerper im Feld fester Massen: bodies = { {m=, x=, y=, R=}, ... }
-----------------------------------------------------------------------------
function O.integrate(bodies, x0, y0, vx0, vy0, tmax, opts)
  opts = opts or {}
  local F = function(_, s)
    local ax, ay = 0, 0
    for _, b in ipairs(bodies) do
      local dx, dy = b.x - s[1], b.y - s[2]
      local r = sqrt(dx * dx + dy * dy)
      local k = G * b.m / (r * r * r)
      ax, ay = ax + k * dx, ay + k * dy
    end
    return { s[3], s[4], ax, ay }
  end
  local stop = function(_, s)
    for _, b in ipairs(bodies) do
      if b.R and (s[1] - b.x) ^ 2 + (s[2] - b.y) ^ 2 < b.R * b.R then return true end
    end
    if opts.rmax and s[1] * s[1] + s[2] * s[2] > opts.rmax ^ 2 then return true end
    return false
  end
  local ts, ys = N.dopri(F, 0, { x0, y0, vx0, vy0 }, tmax,
    { rtol = 1e-10, atol = 1e-6, stop = stop, hmax = opts.hmax or tmax / 400 })
  return ts, ys
end

-----------------------------------------------------------------------------
-- Modelle fuer pgfplots
-----------------------------------------------------------------------------
local Mpar = { "mass", "1 Msun", sym = "M", objkey = "mass", de = "Zentralmasse", en = "central mass" }
local apar = { "a", "1 au", sym = "a", objkey = "semimajor", de = "große Halbachse", en = "semi-major axis" }
local epar = { "e", "0.5", sym = "e", objkey = "eccentricity", de = "Exzentrizität", en = "eccentricity" }

Mo.register{
  name = "vis-viva", kind = "exact",
  de = "Bahngeschwindigkeit (Vis-viva-Gleichung)", en = "orbital speed (vis-viva equation)",
  x = { sym = "r", unit = "au", de = "Abstand", en = "distance" },
  y = { sym = "v", unit = "km/s", de = "Geschwindigkeit", en = "speed" },
  params = { Mpar, apar },
  f = function(r, P) return sqrt(G * P.mass * (2 / r - 1 / P.a)) end,
  valid = function(r, P) return r < 2 * P.a end,
  validtext_de = "nur für $r < 2a$", validtext_en = "only for $r < 2a$",
  formula = "v = \\sqrt{GM\\left(\\frac{2}{r}-\\frac{1}{a}\\right)}", ref = "Newton (1687)",
}
local function hpar(P) return sqrt(G * P.mass * P.a * (1 - P.e * P.e)) end
Mo.register{
  name = "effective-potential", kind = "exact",
  de = "effektives Potential der Keplerbewegung (je Masse)", en = "effective potential of Kepler motion (per mass)",
  x = { sym = "r", unit = "au", de = "Abstand", en = "distance" },
  y = { sym = "V_\\mathrm{eff}", unit = "km^2/s^2", de = "effektives Potential", en = "effective potential" },
  params = { Mpar, apar, epar },
  f = function(r, P) local h = hpar(P) return -G * P.mass / r + h * h / (2 * r * r) end,
  formula = "V_\\mathrm{eff} = -\\frac{GM}{r} + \\frac{L^2}{2m^2r^2}", ref = "Newton (1687)",
}
Mo.register{
  name = "centrifugal-potential", kind = "exact",
  de = "Drehimpulsbarriere (je Masse)", en = "angular momentum barrier (per mass)",
  x = { sym = "r", unit = "au", de = "Abstand", en = "distance" },
  y = { sym = "V_\\mathrm{L}", unit = "km^2/s^2", de = "Potential", en = "potential" },
  params = { Mpar, apar, epar },
  f = function(r, P) local h = hpar(P) return h * h / (2 * r * r) end,
  formula = "V_\\mathrm{L} = \\frac{L^2}{2m^2r^2}", ref = "Newton (1687)",
}
Mo.register{
  name = "orbit-energy", kind = "exact",
  de = "Bahnenergie (je Masse)", en = "orbital energy (per mass)",
  x = { sym = "r", unit = "au", de = "Abstand", en = "distance" },
  y = { sym = "\\varepsilon", unit = "km^2/s^2", de = "Energie", en = "energy" },
  params = { Mpar, apar },
  f = function(_, P) return -G * P.mass / (2 * P.a) end,
  formula = "\\varepsilon = -\\frac{GM}{2a}", ref = "Newton (1687)",
}
Mo.register{
  name = "kepler-equation", kind = "numeric",
  de = "Keplergleichung: exzentrische Anomalie", en = "Kepler's equation: eccentric anomaly",
  x = { sym = "M", unit = "deg", de = "mittlere Anomalie", en = "mean anomaly" },
  y = { sym = "E", unit = "deg", de = "exzentrische Anomalie", en = "eccentric anomaly" },
  params = { epar },
  f = function(M, P)
    local E = O.kepler_E(M, P.e)
    return E + 2 * pi * math.floor((M + pi) / (2 * pi))
  end,
  formula = "M = E - e\\sin E", ref = "Kepler (1609)",
}
Mo.register{
  name = "true-anomaly", kind = "numeric",
  de = "wahre Anomalie über der Zeit", en = "true anomaly over time",
  x = { sym = "t", unit = "d", de = "Zeit seit dem Perihel", en = "time since perihelion" },
  y = { sym = "\\nu", unit = "deg", de = "wahre Anomalie", en = "true anomaly" },
  params = { Mpar, apar, epar },
  f = function(t, P)
    local o = O.orbit { a = P.a, e = P.e, mu = G * P.mass }
    local nu = O.nu_of_t(o, t)
    local k = math.floor(t / o.T + 0.5)
    if nu < 0 then nu = nu + 2 * pi end
    return nu + 2 * pi * math.floor(t / o.T)
  end,
  formula = "\\tan\\frac{\\nu}{2} = \\sqrt{\\frac{1+e}{1-e}}\\tan\\frac{E}{2}", ref = "Kepler (1609)",
}
Mo.register{
  name = "orbit-radius", kind = "numeric",
  de = "Abstand über der Zeit", en = "distance over time",
  x = { sym = "t", unit = "d", de = "Zeit seit dem Perihel", en = "time since perihelion" },
  y = { sym = "r", unit = "au", de = "Abstand", en = "distance" },
  params = { Mpar, apar, epar },
  f = function(t, P)
    local o = O.orbit { a = P.a, e = P.e, mu = G * P.mass }
    local E = O.kepler_E(o.n * t, P.e)
    return P.a * (1 - P.e * cos(E))
  end,
  formula = "r = a(1 - e\\cos E)", ref = "Kepler (1609)",
}
Mo.register{
  name = "orbit-speed", kind = "numeric",
  de = "Bahngeschwindigkeit über der Zeit", en = "orbital speed over time",
  x = { sym = "t", unit = "d", de = "Zeit seit dem Perihel", en = "time since perihelion" },
  y = { sym = "v", unit = "km/s", de = "Geschwindigkeit", en = "speed" },
  params = { Mpar, apar, epar },
  f = function(t, P)
    local o = O.orbit { a = P.a, e = P.e, mu = G * P.mass }
    local E = O.kepler_E(o.n * t, P.e)
    local r = P.a * (1 - P.e * cos(E))
    return sqrt(o.mu * (2 / r - 1 / P.a))
  end,
  formula = "v = \\sqrt{GM\\left(\\frac{2}{r}-\\frac{1}{a}\\right)}", ref = "Kepler (1609), Newton (1687)",
}
Mo.register{
  name = "hohmann-dv", kind = "exact",
  de = "Gesamtes $\\Delta v$ des Hohmann-Transfers", en = "total $\\Delta v$ of the Hohmann transfer",
  x = { sym = "r_2/r_1", unit = "1", de = "Bahnverhältnis", en = "orbit ratio" },
  y = { sym = "\\Delta v", unit = "km/s", de = "Geschwindigkeitsänderung", en = "change of velocity" },
  params = { Mpar, { "r1", "1 au", sym = "r_1", de = "Radius der Startbahn", en = "radius of the initial orbit" } },
  f = function(q, P) return O.hohmann(G * P.mass, P.r1, q * P.r1).dv end,
  formula = "\\Delta v = |v_\\mathrm{P}-v_1| + |v_2-v_\\mathrm{A}|", ref = "Hohmann (1925)",
}
Mo.register{
  name = "hohmann-time", kind = "exact",
  de = "Flugzeit des Hohmann-Transfers", en = "transfer time of the Hohmann transfer",
  x = { sym = "r_2", unit = "au", de = "Radius der Zielbahn", en = "radius of the target orbit" },
  y = { sym = "t_\\mathrm{H}", unit = "d", de = "Flugzeit", en = "transfer time" },
  params = { Mpar, { "r1", "1 au", sym = "r_1", de = "Radius der Startbahn", en = "radius of the initial orbit" } },
  f = function(r2, P) return O.hohmann(G * P.mass, P.r1, r2).time end,
  formula = "t_\\mathrm{H} = \\pi\\sqrt{\\frac{(r_1+r_2)^3}{8GM}}", ref = "Hohmann (1925)",
}
Mo.register{
  name = "roche-potential", kind = "exact",
  de = "Roche-Potential längs der Verbindungslinie (mitrotierend)", en = "Roche potential along the line of centres (corotating)",
  x = { sym = "x/d", unit = "1", de = "Ort in Einheiten des Abstands", en = "position in units of the separation" },
  y = { sym = "\\Phi", unit = "1", de = "Potential in $G(M_1+M_2)/d$", en = "potential in $G(M_1+M_2)/d$" },
  params = { { "q", "0.3", sym = "q", de = "Massenverhältnis $M_2/M_1$", en = "mass ratio $M_2/M_1$" } },
  f = function(x, P) local mu = P.q / (1 + P.q) return O.roche(x, 0, mu) end,
  formula = "\\Phi = -\\frac{1-\\mu}{r_1}-\\frac{\\mu}{r_2}-\\frac{x^2+y^2}{2}", ref = "Roche (1849)",
}
Mo.register{
  name = "roche-lobe", kind = "approx",
  de = "Radius des Roche-Volumens (Eggleton)", en = "Roche lobe radius (Eggleton)",
  x = { sym = "q", unit = "1", de = "Massenverhältnis $M_1/M_2$", en = "mass ratio $M_1/M_2$" },
  y = { sym = "r_\\mathrm{L}/d", unit = "1", de = "relativer Radius", en = "relative radius" },
  params = {},
  f = function(q) return O.eggleton(q) end,
  formula = "\\frac{r_\\mathrm{L}}{d} = \\frac{0{,}49\\,q^{2/3}}{0{,}6\\,q^{2/3}+\\ln(1+q^{1/3})}", ref = "Eggleton (1983)",
}

return O
