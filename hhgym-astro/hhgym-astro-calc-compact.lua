-- hhgym-astro-calc-compact.lua -- Kompakte Objekte und Gravitation: Gravitationslinsen
-- (Punktmasse, singulaere isotherme Kugel, Mikrolinsen nach Paczynski),
-- Gravitationswellen (Chirp, schematische Verschmelzung), Masse-Radius-Beziehung
-- Weisser Zwerge (Nauenberg) und Neutronensterne (TOV mit stueckweisen
-- Polytropen nach Read et al. 2009), effektives Potential der Schwarzschild-Metrik.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local X = require('hhgym-astro-calc-compact')   (registriert Modelle in hhgym-base-model)
--   X.thetaE(M, Dl, Ds)          -> Einstein-Radius in Bogenmillisekunden (M in Msun, D in kpc)
--   X.images(beta, kind)         -> Bildpositionen und Verstaerkungen (Einheiten theta_E)
--   X.paczynski(t, t0, tE, u0)   -> Verstaerkung A(t)
--   X.chirp(m1, m2, D, opts)     -> Liste {t, h, f} einer Verschmelzung (schematisch nach dem Inspiral)
--   X.wd_radius(M, mue)          -> Radius eines Weissen Zwergs in km (Nauenberg 1972)
--   X.ns_curve(eos)              -> Liste {R (km), M (Msun), rhoc}; X.eos[name]
--   X.veff(x, l, kind)           -> effektives Potential (Schwarzschild, x = r/r_s)
local K = require('hhgym-base')
local U = require('hhgym-base-units')
local N = require('hhgym-cas-num')
local Mo = require('hhgym-base-model')
local X = {}

local sqrt, log, log10, exp, pi, cos, sin, abs = math.sqrt, math.log, math.log10, math.exp, math.pi,
  math.cos, math.sin, math.abs
local G = U.const.G.value
local c = U.const.c.value
local Msun = U.const.Msun.value
local kpc = 3.0856775814913673e19
local Mpc = kpc * 1000
local mas = pi / 180 / 3600 / 1000

-----------------------------------------------------------------------------
-- Gravitationslinsen
-----------------------------------------------------------------------------
-- Einstein-Radius (mas) einer Punktmasse M (Msun) bei Dl, Ds (kpc), Dls = Ds - Dl (flach, nah)
function X.thetaE(M, Dl, Ds, Dls)
  Dls = Dls or (Ds - Dl)
  return sqrt(4 * G * M * Msun / (c * c) * Dls / (Dl * Ds * kpc)) / mas
end
-- Einstein-Radius einer SIS (Bogensekunden), sigma in km/s
function X.thetaE_sis(sigma, Dls_over_Ds)
  return 4 * pi * (sigma * 1000 / c) ^ 2 * (Dls_over_Ds or 0.5) / (pi / 180 / 3600)
end
-- Bilder einer Quelle bei beta (in theta_E): Liste {theta, mu}
function X.images(beta, kind)
  kind = kind or "point"
  local b = abs(beta)
  local sgn = beta >= 0 and 1 or -1
  if kind == "sis" then
    local out = { { sgn * (b + 1), (b + 1) / math.max(b, 1e-12) } }
    if b < 1 then out[2] = { sgn * (b - 1), -(1 - b) / math.max(b, 1e-12) } end
    return out
  end
  local r = sqrt(b * b + 4)
  local tp, tm = (b + r) / 2, (b - r) / 2
  local u = math.max(b, 1e-12)
  local mup = (u * u + 2) / (2 * u * sqrt(u * u + 4)) + 0.5
  local mum = (u * u + 2) / (2 * u * sqrt(u * u + 4)) - 0.5
  return { { sgn * tp, mup }, { sgn * tm, -mum } }
end
function X.magnification(u, kind)
  if kind == "sis" then
    if u < 1 then return 2 / u end
    return 1 + 1 / u
  end
  return (u * u + 2) / (u * sqrt(u * u + 4))
end
-- Bildumrisse einer kreisfoermigen Quelle (Mittelpunkt bx, by, Radius rs; alles in theta_E)
-- Rueckgabe: Liste von Umrissen (je Liste {x, y}); Punktlinse: zwei Bilder
function X.imageoutlines(bx, by, rs, kind, n)
  n = n or 200
  local A, B = {}, {}
  for k = 0, n do
    local ph = 2 * pi * k / n
    local sx, sy = bx + rs * cos(ph), by + rs * sin(ph)
    local b = sqrt(sx * sx + sy * sy)
    local ex, ey = 1, 0
    if b > 1e-12 then ex, ey = sx / b, sy / b end
    local th1, th2
    if kind == "sis" then th1, th2 = b + 1, b - 1
    else
      local r = sqrt(b * b + 4)
      th1, th2 = (b + r) / 2, (b - r) / 2
    end
    A[#A + 1] = { th1 * ex, th1 * ey }
    B[#B + 1] = { th2 * ex, th2 * ey }
  end
  -- SIS: zweites Bild nur fuer Quellpunkte innerhalb des Kaustikkreises (b < 1)
  if kind == "sis" then
    local inside = true
    for k = 0, n do
      local ph = 2 * pi * k / n
      local sx, sy = bx + rs * cos(ph), by + rs * sin(ph)
      if sx * sx + sy * sy >= 1 then inside = false end
    end
    if not inside then
      -- Teilbild: Punkte mit b < 1 behalten (grobe Darstellung)
      local Bk = {}
      for k = 0, n do
        local ph = 2 * pi * k / n
        local sx, sy = bx + rs * cos(ph), by + rs * sin(ph)
        if sx * sx + sy * sy < 1 then Bk[#Bk + 1] = B[k + 1] end
      end
      B = #Bk > 2 and Bk or nil
    end
  end
  return { A, B }
end
-- Mikrolinsen-Lichtkurve (Paczynski 1986)
function X.paczynski(t, t0, tE, u0)
  local tau = (t - t0) / tE
  local u = sqrt(u0 * u0 + tau * tau)
  return X.magnification(u, "point")
end
-- Einstein-Zeit (Tage) aus M (Msun), Dl, Ds (kpc), v (km/s)
function X.tE(M, Dl, Ds, v)
  local thE = X.thetaE(M, Dl, Ds) * mas
  return thE * Dl * kpc / (v * 1000) / 86400
end

-----------------------------------------------------------------------------
-- Gravitationswellen: Inspiral in fuehrender Ordnung, danach schematisch
-- (Verschmelzung und Abklingen der Quasinormalmode)
-----------------------------------------------------------------------------
function X.chirpmass(m1, m2) return (m1 * m2) ^ 0.6 / (m1 + m2) ^ 0.2 end
function X.fisco(M) return c ^ 3 / (6 ^ 1.5 * pi * G * M * Msun) end
-- Frequenz der Grundwelle (Hz) tau Sekunden vor der Verschmelzung
function X.fgw(tau, Mc)
  local tc = G * Mc * Msun / c ^ 3
  return 1 / pi * (5 / (256 * tau)) ^ 0.375 * tc ^ -0.625
end
function X.chirp(m1, m2, D, o)
  o = o or {}
  local M = m1 + m2
  local Mc = X.chirpmass(m1, m2)
  local tc = G * Mc * Msun / c ^ 3
  local fi = X.fisco(M)
  -- Zeit bis zur Verschmelzung bei f_isco
  local tau_isco = 5 / 256 * (pi * fi) ^ (-8 / 3) * tc ^ (-5 / 3)
  local tstart = o.tstart or 0.2   -- Sekunden vor der Verschmelzung
  local dist = D * Mpc
  local amp = function(f) return 4 / dist * (G * Mc * Msun / c ^ 2) ^ (5 / 3) * (pi * f / c) ^ (2 / 3) end
  local out = {}
  local n = o.n or 2000
  -- Phase: Phi(tau) = -2 (5 tc)^(-5/8) tau^(5/8)
  local function phase(tau) return -2 * (5 * tc) ^ -0.625 * tau ^ 0.625 end
  local t_end_insp = -tau_isco
  local ph0 = phase(tau_isco)
  local hlast, flast
  for k = 0, n do
    local t = -tstart + (tstart - tau_isco) * k / n    -- t < 0, Verschmelzung bei t = 0
    local tau = -t
    if tau < tau_isco then tau = tau_isco end
    local f = X.fgw(tau, Mc)
    local h = amp(f) * cos(phase(tau) - ph0)
    out[#out + 1] = { t, h, f, "inspiral" }
    hlast, flast = amp(f), f
  end
  -- Ringdown des Endprodukts (Echeverria 1989, Berti et al. 2006), a ~ 0,69
  local a = o.spin or 0.69
  local Mf = (o.final or 0.95) * M
  local fq = c ^ 3 / (2 * pi * G * Mf * Msun) * (1.5251 - 1.1568 * (1 - a) ^ 0.1292)
  local Q = 0.7 + 1.4187 * (1 - a) ^ -0.4990
  local taud = Q / (pi * fq)
  -- Uebergang: Amplitude steigt bis zum Maximum, Frequenz geht von f_isco nach f_qnm
  local tm = o.merger or 3 / fq
  local phase_m = 0
  local nm = 200
  for k = 1, nm do
    local t = t_end_insp + (tm + tau_isco) * k / nm
    local s = k / nm
    local f = fi + (fq - fi) * s * s * (3 - 2 * s)
    phase_m = phase_m + 2 * pi * f * (tm + tau_isco) / nm
    local A = hlast * (1 + 0.6 * s * s * (3 - 2 * s))
    out[#out + 1] = { t, A * cos(phase_m), f, "merger" }
  end
  local Amax = hlast * 1.6
  local nr = 300
  local tr = 6 * taud
  for k = 1, nr do
    local dt = tr * k / nr
    phase_m = phase_m + 2 * pi * fq * tr / nr
    out[#out + 1] = { tm + dt, Amax * exp(-dt / taud) * cos(phase_m), fq, "ringdown" }
  end
  return out, { Mc = Mc, fisco = fi, fqnm = fq, tau = taud, tisco = tau_isco }
end

-----------------------------------------------------------------------------
-- Weisse Zwerge (Nauenberg 1972): R = 0,0112 R_sun mu_e^-1 ... vereinfacht fuer mu_e = 2
-----------------------------------------------------------------------------
function X.mch(mue) mue = mue or 2; return 5.836 / (mue * mue) end
function X.wd_radius(M, mue)
  mue = mue or 2
  local Mch = X.mch(mue)
  local x = M / Mch
  if x >= 1 then return 0 end
  local R = 0.0225 / mue * sqrt(x ^ (-2 / 3) - x ^ (2 / 3)) * U.const.Rsun.value / 1000
  return R   -- km
end

-----------------------------------------------------------------------------
-- Neutronensterne: TOV-Gleichung mit stueckweise polytroper Zustandsgleichung
-- (Read, Lackey, Owen & Friedman 2009); Kruste SLy (4 Stuecke), Kern 3 Stuecke.
-- p = K rho^Gamma c^2 (rho in g/cm^3), eps = (1+a) rho + K/(Gamma-1) rho^Gamma
-----------------------------------------------------------------------------
local cgs_c = 2.99792458e10
local cgs_G = 6.67430e-8
local cgs_Msun = 1.98841e33
local crust = {
  { K = 6.80110e-9, G = 1.58425, rho = 2.44034e7 },
  { K = 1.06186e-6, G = 1.28733, rho = 3.78358e11 },
  { K = 5.32697e1, G = 0.62223, rho = 2.62780e12 },
  { K = 3.99874e-8, G = 1.35692 },
}
X.eos = {
  SLy = { 34.384, 3.005, 2.988, 2.851 },
  APR4 = { 34.269, 2.830, 3.445, 3.348 },
  MPA1 = { 34.495, 3.446, 3.572, 2.887 },
  H4 = { 34.669, 2.909, 2.246, 2.144 },
  WFF1 = { 34.031, 2.519, 3.791, 3.660 },
  MS1 = { 34.858, 3.224, 3.033, 1.325 },
}
X.eosorder = { "SLy", "APR4", "MPA1", "H4", "WFF1", "MS1" }

local function makeeos(par)
  local rho1, rho2 = 10 ^ 14.7, 10 ^ 15
  local p1 = 10 ^ par[1] / (cgs_c * cgs_c)
  local G1, G2, G3 = par[2], par[3], par[4]
  local K1 = p1 / rho1 ^ G1
  local K2 = p1 / rho1 ^ G2
  local K3 = K2 * rho2 ^ G2 / rho2 ^ G3
  local cr4 = crust[4]
  local rhocc = (cr4.K / K1) ^ (1 / (G1 - cr4.G))
  local P = {}
  for i = 1, 3 do P[#P + 1] = { K = crust[i].K, G = crust[i].G, hi = crust[i].rho } end
  P[#P + 1] = { K = cr4.K, G = cr4.G, hi = rhocc }
  P[#P + 1] = { K = K1, G = G1, hi = rho1 }
  P[#P + 1] = { K = K2, G = G2, hi = rho2 }
  P[#P + 1] = { K = K3, G = G3, hi = math.huge }
  -- Konstanten a_i fuer die Energiedichte
  local lo = 0
  for i, q in ipairs(P) do
    q.lo = lo
    if i == 1 then q.a = 0
    else
      local pr = P[i - 1]
      local epsr = (1 + pr.a) * lo + pr.K / (pr.G - 1) * lo ^ pr.G
      q.a = epsr / lo - 1 - q.K / (q.G - 1) * lo ^ (q.G - 1)
    end
    q.plo = q.K * lo ^ q.G
    lo = q.hi
  end
  local E = {}
  function E.p(rho)
    for _, q in ipairs(P) do if rho <= q.hi then return q.K * rho ^ q.G end end
  end
  function E.rho(p)   -- p in g/cm^3 (p/c^2)
    for i = #P, 1, -1 do
      local q = P[i]
      if p >= q.plo then return (p / q.K) ^ (1 / q.G), q end
    end
    return (p / P[1].K) ^ (1 / P[1].G), P[1]
  end
  function E.eps(p)
    local rho, q = E.rho(p)
    return (1 + q.a) * rho + q.K / (q.G - 1) * rho ^ q.G
  end
  return E
end
X.makeeos = makeeos

-- Ein Stern: zentrale Dichte rhoc (g/cm^3) -> M (Msun), R (km)
function X.tov(E, rhoc)
  local pc = E.p(rhoc)
  local r = 1.0                       -- cm
  local eps0 = E.eps(pc)
  local m = 4 / 3 * pi * r ^ 3 * eps0
  local p = pc
  local G_c2 = cgs_G / (cgs_c * cgs_c)
  local function F(rr, y)
    local pp, mm = y[1], y[2]
    if pp <= 0 then return { 0, 0 } end
    local e = E.eps(pp)
    local dp = -G_c2 * (e + pp) * (mm + 4 * pi * rr ^ 3 * pp) / (rr * (rr - 2 * G_c2 * mm))
    local dm = 4 * pi * rr * rr * e
    return { dp, dm }
  end
  local h = 2000         -- cm
  local pmin = pc * 1e-12
  local y = { p, m }
  for _ = 1, 200000 do
    local k1 = F(r, y)
    local y2 = { y[1] + h / 2 * k1[1], y[2] + h / 2 * k1[2] }
    local k2 = F(r + h / 2, y2)
    local y3 = { y[1] + h / 2 * k2[1], y[2] + h / 2 * k2[2] }
    local k3 = F(r + h / 2, y3)
    local y4 = { y[1] + h * k3[1], y[2] + h * k3[2] }
    local k4 = F(r + h, y4)
    local yn = { y[1] + h / 6 * (k1[1] + 2 * k2[1] + 2 * k3[1] + k4[1]),
      y[2] + h / 6 * (k1[2] + 2 * k2[2] + 2 * k3[2] + k4[2]) }
    if yn[1] <= pmin then
      -- linear bis p = 0
      local frac = y[1] / (y[1] - yn[1])
      r = r + h * frac
      y[2] = y[2] + (yn[2] - y[2]) * frac
      break
    end
    y = yn
    r = r + h
    -- Schrittweite an die Druckskala anpassen (aeussere Kruste)
    local sc = abs(y[1] / F(r, y)[1])
    h = math.min(2000, math.max(5, 0.02 * sc))
  end
  return y[2] / cgs_Msun, r / 1e5
end
-- M-R-Kurve einer Zustandsgleichung (bis zum Maximum der Masse)
local nscache = {}
function X.ns_curve(name, n)
  n = n or 36
  local key = name .. n
  if nscache[key] then return nscache[key] end
  local par = X.eos[name] or error("Zustandsgleichung '" .. tostring(name) .. "' unbekannt", 0)
  local E = makeeos(par)
  local out = {}
  local best = 0
  for k = 0, n do
    local rhoc = 10 ^ (14.45 + k / n * (15.65 - 14.45))
    local M, R = X.tov(E, rhoc)
    out[#out + 1] = { R, M, rhoc }
    if M > best then best = M elseif M < best * 0.995 then break end
  end
  out.mmax = best
  nscache[key] = out
  return out
end
-- Radius zu einer Masse (interpoliert auf dem stabilen Ast)
function X.ns_radius(name, M)
  local cv = X.ns_curve(name)
  for i = 2, #cv do
    if cv[i - 1][2] <= M and cv[i][2] >= M then
      local f = (M - cv[i - 1][2]) / (cv[i][2] - cv[i - 1][2])
      return cv[i - 1][1] + f * (cv[i][1] - cv[i - 1][1])
    end
  end
  return nil
end
-- Gemessene Neutronensterne (NICER, Radiopulsare)
X.nsdata = {
  { "PSR J0740+6620", 2.08, 0.07, 12.35, 0.75, ref = "Miller et al. 2021" },
  { "PSR J0030+0451", 1.44, 0.15, 13.02, 1.15, ref = "Miller et al. 2019", anchor = "north west" },
  { "PSR J0437$-$4715", 1.418, 0.037, 11.36, 0.80, ref = "Choudhury et al. 2024", anchor = "north east" },
}
-- Weisse Zwerge mit Messwerten (Masse, Radius in km)
X.wddata = {
  { "Sirius B", 1.018, 0.011, 5850, 70 },
  { "40 Eri B", 0.573, 0.018, 9400, 300, anchor = "south east" },
  { "Procyon B", 0.592, 0.006, 8600, 200, anchor = "north west" },
}

-----------------------------------------------------------------------------
-- Effektives Potential (Schwarzschild), x = r/r_s, l = L/(m c r_s)
-----------------------------------------------------------------------------
function X.veff(x, l, kind)
  if kind == "photon" then return (1 - 1 / x) / (x * x) end
  if kind == "newton" then return -1 / (2 * x) + l * l / (2 * x * x) end
  -- V/(m c^2) im Sinne von E^2: (1 - 1/x)(1 + l^2/x^2); hier als Abweichung von 1, halbiert
  return 0.5 * ((1 - 1 / x) * (1 + l * l / (x * x)) - 1)
end
-- Extrema (Kreisbahnen) fuer gegebenes l: x = l^2 (1 +- sqrt(1 - 3/l^2))
function X.circular(l)
  if l * l < 3 then return nil end
  local s = sqrt(1 - 3 / (l * l))
  return l * l * (1 + s), l * l * (1 - s)
end

-----------------------------------------------------------------------------
-- Modelle
-----------------------------------------------------------------------------
Mo.register{
  name = "microlensing", kind = "exact",
  de = "Mikrolinsen-Lichtkurve (Paczyński)", en = "microlensing light curve (Paczyński)",
  x = { sym = "t", unit = "d", de = "Zeit", en = "time" },
  y = { sym = "A", unit = "1", de = "Verstärkung", en = "magnification" },
  params = { { "t0", "0 d", sym = "t_0", unit = "d", de = "Zeit der größten Annäherung", en = "time of closest approach" },
    { "tE", "20 d", sym = "t_E", unit = "d", de = "Einstein-Zeit", en = "Einstein time" },
    { "u0", "0.3", sym = "u_0", de = "Stoßparameter", en = "impact parameter" } },
  f = function(t, P) return X.paczynski(t, P.t0, P.tE, P.u0) end,
  formula = "A = \\frac{u^2+2}{u\\sqrt{u^2+4}},\\ u = \\sqrt{u_0^2 + (t-t_0)^2/t_E^2}", ref = "Paczyński (1986)",
}
Mo.register{
  name = "lens-magnification", kind = "exact",
  de = "Verstärkung einer Punktlinse", en = "magnification of a point lens",
  x = { sym = "u", unit = "1", de = "Abstand in Einstein-Radien", en = "separation in Einstein radii" },
  y = { sym = "A", unit = "1", de = "Verstärkung", en = "magnification" },
  params = {},
  f = function(u) return X.magnification(u, "point") end,
  valid = function(u) return u > 0 end,
  formula = "A = \\frac{u^2+2}{u\\sqrt{u^2+4}}", ref = "Einstein (1936)",
}
Mo.register{
  name = "wd-mass-radius", kind = "approx",
  de = "Masse-Radius-Beziehung Weißer Zwerge", en = "white-dwarf mass-radius relation",
  x = { sym = "M", unit = "Msun", de = "Masse", en = "mass" },
  y = { sym = "R", unit = "km", de = "Radius", en = "radius" },
  params = { { "mue", "2", sym = "\\mu_e", de = "Nukleonen je Elektron", en = "nucleons per electron" } },
  f = function(M, P) return X.wd_radius(M / Msun, P.mue) * 1000 end,
  valid = function(M, P) return M > 0 and M < X.mch(P.mue) * Msun end,
  formula = "R \\approx \\frac{0{,}0225\\,R_\\odot}{\\mu_e}\\sqrt{(M/M_\\mathrm{Ch})^{-2/3} - (M/M_\\mathrm{Ch})^{2/3}}",
  ref = "Nauenberg (1972)",
}
Mo.register{
  name = "gw-frequency", kind = "approx",
  de = "Frequenz der Gravitationswelle vor der Verschmelzung", en = "gravitational-wave frequency before merger",
  x = { sym = "\\tau", unit = "s", de = "Zeit bis zur Verschmelzung", en = "time to merger" },
  y = { sym = "f", unit = "Hz", de = "Frequenz", en = "frequency" },
  params = { { "Mc", "28 Msun", sym = "\\mathcal{M}", unit = "Msun", de = "Chirp-Masse", en = "chirp mass" } },
  f = function(tau, P) return X.fgw(tau, P.Mc / Msun) end,
  valid = function(tau) return tau > 0 end,
  formula = "f = \\frac{1}{\\pi}\\left(\\frac{5}{256\\,\\tau}\\right)^{3/8}\\left(\\frac{G\\mathcal{M}}{c^3}\\right)^{-5/8}",
  ref = "Peters \\& Mathews (1963)",
}
Mo.register{
  name = "schwarzschild-potential", kind = "exact",
  de = "effektives Potential der Schwarzschild-Metrik", en = "effective potential of the Schwarzschild metric",
  x = { sym = "r/r_s", unit = "1", de = "Radius in Schwarzschild-Radien", en = "radius in Schwarzschild radii" },
  y = { sym = "V", unit = "1", de = "effektives Potential", en = "effective potential" },
  params = { { "l", "2", sym = "\\ell", de = "Drehimpuls L/(m c r_s)", en = "angular momentum L/(m c r_s)" } },
  f = function(x, P) return X.veff(x, P.l) end,
  valid = function(x) return x > 1 end,
  formula = "V = \\tfrac12[(1 - r_s/r)(1 + \\ell^2 r_s^2/r^2) - 1]", ref = "Schwarzschild (1916)",
}

return X
