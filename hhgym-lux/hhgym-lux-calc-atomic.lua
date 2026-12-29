-- hhgym-lux-calc-atomic.lua: Resonanzlinien fuer Absorptionsspektren, Saeulendichten,
-- Voigt-Optiktiefe, Aequivalentbreite, Wachstumskurve, interstellare Baender
-- und Staubroetung. Teil von hhgym-base (LPPL 1.3c).
--
-- Atomdaten: Vakuumwellenlaenge (Angstrom), Oszillatorstaerke f und
-- Daempfungskonstante Gamma (1/s) der staerksten Resonanzlinien, nach
-- D. C. Morton (2003), ApJS 149, 205 (gerundet). Werte fuer den Unterricht;
-- fuer Forschungszwecke die Originaltabelle verwenden.

local N = require('hhgym-cas-num')

local exp, log, sqrt, pi, abs = math.exp, math.log, math.sqrt, math.pi, math.abs
local c = 299792458

local A = {}

-- { lambda_A, f, Gamma }
A.ions = {
  ["H I"] = {
    { 1215.6701, 0.4164, 6.265e8 }, { 1025.7223, 0.07912, 1.897e8 },
    { 972.5368, 0.02900, 8.127e7 }, { 949.7431, 0.01394, 4.204e7 },
    { 937.8035, 0.007799, 2.450e7 }, { 930.7483, 0.004814, 1.236e7 },
    { 926.2257, 0.003183, 8.255e6 }, { 923.1504, 0.002216, 5.785e6 },
  },
  ["C II"]   = { { 1334.5323, 0.1278, 2.880e8 }, { 1036.3367, 0.1231, 7.580e8 } },
  ["C III"]  = { { 977.0200, 0.7570, 1.767e9 } },
  ["C IV"]   = { { 1548.2040, 0.1899, 2.642e8 }, { 1550.7810, 0.09475, 2.628e8 } },
  ["N V"]    = { { 1238.8210, 0.1560, 3.400e8 }, { 1242.8040, 0.0777, 3.370e8 } },
  ["O I"]    = { { 1302.1685, 0.0480, 5.650e8 } },
  ["O VI"]   = { { 1031.9261, 0.1325, 4.160e8 }, { 1037.6167, 0.0658, 4.090e8 } },
  ["Na I"]   = { { 5891.5833, 0.6408, 6.160e7 }, { 5897.5581, 0.3201, 6.140e7 } },
  ["Mg I"]   = { { 2852.9631, 1.83, 4.910e8 } },
  ["Mg II"]  = { { 2796.3543, 0.6155, 2.625e8 }, { 2803.5315, 0.3058, 2.595e8 } },
  ["Al II"]  = { { 1670.7886, 1.74, 1.390e9 } },
  ["Al III"] = { { 1854.7183, 0.559, 5.420e8 }, { 1862.7910, 0.278, 5.330e8 } },
  ["Si II"]  = { { 1260.4221, 1.18, 2.950e9 }, { 1304.3702, 0.0863, 1.010e9 },
                 { 1526.7070, 0.133, 1.130e9 }, { 1808.0129, 0.00208, 2.540e6 } },
  ["Si III"] = { { 1206.5000, 1.63, 2.480e9 } },
  ["Si IV"]  = { { 1393.7602, 0.513, 8.800e8 }, { 1402.7729, 0.254, 8.630e8 } },
  ["S II"]   = { { 1250.5780, 0.00543, 4.600e7 }, { 1253.8050, 0.0109, 4.600e7 },
                 { 1259.5180, 0.0166, 4.600e7 } },
  ["K I"]    = { { 7667.0089, 0.6820, 3.800e7 }, { 7701.0835, 0.3390, 3.750e7 } },
  ["Ca II"]  = { { 3934.7750, 0.6267, 1.444e8 }, { 3969.5901, 0.3116, 1.409e8 } },
  ["Ti II"]  = { { 3384.7300, 0.358, 1.390e8 } },
  ["Cr II"]  = { { 2056.2569, 0.103, 4.070e8 }, { 2062.2361, 0.0759, 4.060e8 },
                 { 2066.1640, 0.0512, 4.170e8 } },
  ["Fe II"]  = { { 2382.7652, 0.320, 3.130e8 }, { 2600.1729, 0.2394, 2.350e8 },
                 { 2344.2139, 0.114, 2.680e8 }, { 2586.6500, 0.0691, 2.720e8 },
                 { 2374.4612, 0.0313, 3.090e8 }, { 1608.4508, 0.0577, 2.740e8 } },
  ["Ni II"]  = { { 1741.5531, 0.0427, 1.000e8 }, { 1709.6042, 0.0324, 1.000e8 } },
  ["Zn II"]  = { { 2026.1370, 0.501, 4.070e8 }, { 2062.6600, 0.246, 3.860e8 } },
}
A.ion_order = { "H I", "C II", "C III", "C IV", "N V", "O I", "O VI", "Na I", "Mg I", "Mg II",
  "Al II", "Al III", "Si II", "Si III", "Si IV", "S II", "K I", "Ca II", "Ti II", "Cr II",
  "Fe II", "Ni II", "Zn II" }

-- Schreibweisen: "Mg II", "MgII", "Mg 2", "Mg+" -> "Mg II"
local roman = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII" }
function A.ionname(s)
  s = tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local el, st = s:match("^(%u%l?)%s*([IVX]+)$")
  if el then return el .. " " .. st end
  el, st = s:match("^(%u%l?)%s*(%d+)$")
  if el then return el .. " " .. (roman[tonumber(st)] or st) end
  el, st = s:match("^(%u%l?)(%+*)$")
  if el then return el .. " " .. roman[#st + 1] end
  return s
end
-- TeX-Form "Mg\,\textsc{ii}"
function A.ionlabel(name)
  local el, st = name:match("^(%S+)%s+(%S+)$")
  if not el then return name end
  return el .. "\\,\\textsc{" .. st:lower() .. "}"
end

-- Linienzentrum der Optiktiefe:
-- tau0 = sqrt(pi) e^2/(m_e c) * f * lambda * N / b
--      = 1.4974e-15 * N[cm^-2] * f * lambda[A] / b[km/s]
function A.tau0(Ncm, f, lamA, bkms) return 1.4974e-15 * Ncm * f * lamA / bkms end
-- Voigt-Funktion H(a,x) (H(0,0)=1)
function A.H(a, x)
  if a <= 0 then return exp(-x * x) end
  local re = N.faddeeva(x, a)
  return re
end
-- Daempfungsparameter a = Gamma lambda / (4 pi b)
function A.a(gam, lamA, bkms) return gam * lamA * 1e-10 / (4 * pi * bkms * 1e3) end

-- Optiktiefe einer Linie bei Wellenlaenge lam (SI), Linie bei lam0 (SI, beobachtet)
-- t0 = tau0, a = Daempfung, b in m/s
function A.line_tau(lam, lam0, t0, a, b)
  local x = (lam / lam0 - 1) * c / b
  return t0 * A.H(a, x)
end
-- Reichweite in x, ausserhalb derer tau < eps
function A.reach(t0, a, eps)
  eps = eps or 1e-4
  local xg = t0 > eps and sqrt(log(t0 / eps)) or 0
  local xl = a > 0 and sqrt(t0 * a / (sqrt(pi) * eps)) or 0
  return math.max(4, xg + 1, math.min(xl, 1e5))
end

-- Aequivalentbreite (in Einheiten von lambda0, also W/lambda) einer Linie
function A.ew_rel(Ncm, f, lamA, gam, bkms)
  local t0 = A.tau0(Ncm, f, lamA, bkms)
  local a = A.a(gam, lamA, bkms)
  local X = A.reach(t0, a, 1e-7)
  local g = function(x) return 1 - exp(-t0 * A.H(a, x)) end
  -- Integral ueber x (symmetrisch), dann W/lambda = (b/c) * Integral
  local I = 0
  local edges = { 0, 1, 2, 3, 5, 8, 15, 40, 120, 400, 2000, 1e4, 1e5 }
  for i = 1, #edges - 1 do
    local lo, hi = edges[i], math.min(edges[i + 1], X)
    if lo >= X then break end
    I = I + N.integrate(g, lo, hi, 1e-9, 20)
  end
  return 2 * I * bkms * 1e3 / c
end
-- Saeulendichte aus Aequivalentbreite (Wachstumskurve invertiert)
function A.column_from_ew(Wrel, f, lamA, gam, bkms)
  local F = function(lg) return A.ew_rel(10 ^ lg, f, lamA, gam, bkms) - Wrel end
  local lo, hi = 6, 23
  if F(lo) > 0 or F(hi) < 0 then return nil end
  local r = N.brent(F, lo, hi, 1e-8)
  return r and 10 ^ r or nil
end

-- Photoionisation an der Lyman-Kante: sigma = 6.30e-18 cm^2 (lambda/912)^3
A.LYLIM_A = 911.7536
function A.tau_lyman_limit(Ncm, lamA_rest)
  if lamA_rest > A.LYLIM_A then return 0 end
  return Ncm * 6.30e-18 * (lamA_rest / A.LYLIM_A) ^ 3
end

-- Diffuse interstellare Baender: Zentrum (A, Vakuum), FWHM (A), W/E(B-V) (A).
-- Richtwerte nach Herbig (1995, ARA&A 33, 19) und Friedman et al. (2011, ApJ 727, 33)
A.dibs = {
  { 4429.3, 22.0, 1.80, "4428" },
  { 5781.6, 2.1, 0.50, "5780" },
  { 5798.7, 0.9, 0.17, "5797" },
  { 6285.7, 4.6, 0.90, "6284" },
  { 6615.6, 1.0, 0.22, "6614" },
}
-- Mittlere Saeulendichten fuer eine Sichtlinie durch die Milchstrasse,
-- skaliert mit E(B-V) (Richtwerte; log N bei E(B-V) = 0.1)
A.ism_standard = {
  { "Na I", 12.3, 3 }, { "Ca II", 12.4, 5 }, { "K I", 11.2, 2 },
}

-- Staubroetung A_lambda / E(B-V); lam in m
-- mw: Cardelli, Clayton & Mathis (1989, ApJ 345, 245), R_V = 3.1
-- smc: A_lambda/E(B-V) = 1.39 (lambda/um)^-1.2 (Prevot et al. 1984; Richards et al. 2003)
function A.extinction(lam, law, RV)
  RV = RV or 3.1
  local x = 1e-6 / lam
  if law == "smc" then return 1.39 * x ^ 1.2 end
  local a, b
  if x < 0.3 then x = 0.3 end
  if x > 10 then x = 10 end
  if x <= 1.1 then
    a, b = 0.574 * x ^ 1.61, -0.527 * x ^ 1.61
  elseif x <= 3.3 then
    local y = x - 1.82
    a = 1 + 0.17699 * y - 0.50447 * y ^ 2 - 0.02427 * y ^ 3 + 0.72085 * y ^ 4
      + 0.01979 * y ^ 5 - 0.77530 * y ^ 6 + 0.32999 * y ^ 7
    b = 1.41338 * y + 2.28305 * y ^ 2 + 1.07233 * y ^ 3 - 5.38434 * y ^ 4
      - 0.62251 * y ^ 5 + 5.30260 * y ^ 6 - 2.09002 * y ^ 7
  elseif x <= 8 then
    local Fa, Fb = 0, 0
    if x > 5.9 then
      local d = x - 5.9
      Fa, Fb = -0.04473 * d ^ 2 - 0.009779 * d ^ 3, 0.2130 * d ^ 2 + 0.1207 * d ^ 3
    end
    a = 1.752 - 0.316 * x - 0.104 / ((x - 4.67) ^ 2 + 0.341) + Fa
    b = -3.090 + 1.825 * x + 1.206 / ((x - 4.62) ^ 2 + 0.263) + Fb
  else
    local d = x - 8
    a = -1.073 - 0.628 * d + 0.137 * d ^ 2 - 0.070 * d ^ 3
    b = 13.670 + 4.257 * d - 0.420 * d ^ 2 + 0.374 * d ^ 3
  end
  return (a + b / RV) * RV
end

-- Mittlere Lyman-alpha-Optiktiefe des IGM (Gunn-Peterson, effektiv),
-- tau_eff = 0.0018 (1+z)^3.92 (Fan et al. 2006, AJ 132, 117)
function A.tau_eff_lya(z) return 0.0018 * (1 + z) ^ 3.92 end

return A
