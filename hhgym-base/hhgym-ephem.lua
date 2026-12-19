-- hhgym-ephem.lua -- Mond, Finsternisse, Ereignisse und Monde der Planeten
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Baut auf hhgym-astro auf; Winkel in Grad, Zeiten als Julianisches Datum
-- (UT und TT werden nicht unterschieden: Fehler um eine Minute).
--   local E = require('hhgym-ephem')
--   E.moon(jd)                    geozentrisch: Laenge, Breite (Aequinoktium des Datums), Abstand (km)
--   E.sun(jd)                     geozentrisch: Laenge, Breite, Abstand (AE), aus hhgym-astro
--   E.geo(key, jd)                Planet/Kleinkoerper geozentrisch mit Lichtlaufzeit: Laenge, Breite, Abstand (AE)
--   E.moonphase(jd)               Elongation (0..360, zunehmend < 180), beleuchteter Anteil, Phasenwinkel
--   E.moonphases(jd0, jd1)        Liste {jd, kind = new|first|full|last}
--   E.eclipses(jd0, jd1, which)   Liste {jd, kind = solar|lunar, type, magnitude}
--   E.events(key, jd0, jd1)       Oppositionen, Konjunktionen, groesste Elongationen, Durchgaenge
--   E.galilean(jd)                Io, Europa, Ganymed, Kallisto: X, Y in Jupiterradien (X > 0: West)
--   E.saturnrings(jd)             Oeffnung B der Saturnringe (Grad, > 0: Nordseite sichtbar)
-- Quellen: J. Meeus, Astronomical Algorithms (2. Aufl. 1998), Kap. 44 (Jupitermonde,
-- niedrige Genauigkeit), 45 (Saturnringe), 47 (Mond, die groessten Terme).
local A = require("hhgym-astro")
local E = {}
local sin, cos, asin, atan, sqrt, abs, floor = math.sin, math.cos, math.asin, math.atan, math.sqrt, math.abs, math.floor
local rad, deg = math.rad, math.deg
local function sd(x) return sin(rad(x)) end
local function cd(x) return cos(rad(x)) end
local function norm(x) return x % 360 end
local function wrap180(x) return (x + 180) % 360 - 180 end

-- --------------------------------------------------------------- Mond
-- Terme (D, M, M', F, Sigma l [1e-6 Grad], Sigma r [m])
local LR = {
  {0,0,1,0,6288774,-20905355}, {2,0,-1,0,1274027,-3699111}, {2,0,0,0,658314,-2955968},
  {0,0,2,0,213618,-569925}, {0,1,0,0,-185116,48888}, {0,0,0,2,-114332,-3149},
  {2,0,-2,0,58793,246158}, {2,-1,-1,0,57066,-152138}, {2,0,1,0,53322,-170733},
  {2,-1,0,0,45758,-204586}, {0,1,-1,0,-40923,-129620}, {1,0,0,0,-34720,108743},
  {0,1,1,0,-30383,104755}, {2,0,0,-2,15327,10321}, {0,0,1,2,-12528,0},
  {0,0,1,-2,10980,79661}, {4,0,-1,0,10675,-34782}, {0,0,3,0,10034,-23210},
  {4,0,-2,0,8548,-21636}, {2,1,-1,0,-7888,24208}, {2,1,0,0,-6766,30824},
  {1,0,-1,0,-5163,-8379}, {1,1,0,0,4987,-16675}, {2,-1,1,0,4036,-12831},
  {2,0,2,0,3994,-10445}, {4,0,0,0,3861,-11650}, {2,0,-3,0,3665,14403},
  {0,1,-2,0,-2689,-7003}, {2,0,-1,2,-2602,0}, {2,-1,-2,0,2390,10056},
  {1,0,1,0,-2348,6322}, {2,-2,0,0,2236,-9884},
}
local B = {
  {0,0,0,1,5128122}, {0,0,1,1,280602}, {0,0,1,-1,277693}, {2,0,0,-1,173237},
  {2,0,-1,1,55413}, {2,0,-1,-1,46271}, {2,0,0,1,32573}, {0,0,2,1,17198},
  {2,0,1,-1,9266}, {0,0,2,-1,8822}, {2,-1,0,-1,8216}, {2,0,-2,-1,4324},
  {2,0,1,1,4200}, {2,1,0,-1,-3359}, {2,-1,-1,1,2463}, {2,-1,0,1,2211},
  {2,-1,-1,-1,2065}, {0,1,-1,-1,-1870}, {4,0,-1,-1,1828}, {0,1,0,1,-1794},
}
function E.moon(jd)
  local T = (jd - 2451545) / 36525
  local Lp = 218.3164477 + 481267.88123421 * T - 0.0015786 * T * T
  local D  = 297.8501921 + 445267.1114034 * T - 0.0018819 * T * T
  local M  = 357.5291092 + 35999.0502909 * T - 0.0001536 * T * T
  local Mp = 134.9633964 + 477198.8675055 * T + 0.0087414 * T * T
  local F  = 93.2720950 + 483202.0175233 * T - 0.0036539 * T * T
  local A1 = 119.75 + 131.849 * T
  local A2 = 53.09 + 479264.290 * T
  local A3 = 313.45 + 481266.484 * T
  local Ee = 1 - 0.002516 * T - 0.0000074 * T * T
  local sl, sr, sb = 0, 0, 0
  for _, t in ipairs(LR) do
    local arg = t[1] * D + t[2] * M + t[3] * Mp + t[4] * F
    local f = abs(t[2]) == 1 and Ee or (abs(t[2]) == 2 and Ee * Ee or 1)
    sl = sl + f * t[5] * sd(arg)
    sr = sr + f * t[6] * cd(arg)
  end
  for _, t in ipairs(B) do
    local arg = t[1] * D + t[2] * M + t[3] * Mp + t[4] * F
    local f = abs(t[2]) == 1 and Ee or (abs(t[2]) == 2 and Ee * Ee or 1)
    sb = sb + f * t[5] * sd(arg)
  end
  sl = sl + 3958 * sd(A1) + 1962 * sd(Lp - F) + 318 * sd(A2)
  sb = sb - 2235 * sd(Lp) + 382 * sd(A3) + 175 * sd(A1 - F) + 175 * sd(A1 + F)
    + 127 * sd(Lp - Mp) - 115 * sd(Lp + Mp)
  return norm(Lp + sl / 1e6), sb / 1e6, 385000.56 + sr / 1000
end

-- Sonne geozentrisch (aus der Erdbahn von hhgym-astro, Aequinoktium des Datums)
function E.sun(jd)
  local x, y, z = A.helio("earth", jd, true)
  local r = sqrt(x * x + y * y + z * z)
  -- Aberration: -20,5"
  return norm(deg(atan(-y, -x)) - 20.4898 / 3600 / r), deg(asin(-z / r)), r
end

-- Planet oder Kleinkoerper geozentrisch mit Lichtlaufzeit (Aequinoktium des Datums)
local LT = 0.0057755183   -- Tage je AE
function E.geo(key, jd)
  local ex, ey, ez = A.helio("earth", jd, true)
  local dist, x, y, z = 0
  for _ = 1, 3 do
    local bx, by, bz = A.helio(key, jd - dist * LT, true)
    x, y, z = bx - ex, by - ey, bz - ez
    dist = sqrt(x * x + y * y + z * z)
  end
  return norm(deg(atan(y, x))), deg(asin(z / dist)), dist
end

-- Winkelabstand zweier Orte (Laenge, Breite)
local function sep(l1, b1, l2, b2)
  local c = sd(b1) * sd(b2) + cd(b1) * cd(b2) * cd(l1 - l2)
  return deg(math.acos(math.max(-1, math.min(1, c))))
end
E.separation = sep

function E.moonphase(jd)
  local lm, bm, rm = E.moon(jd)
  local ls, bs, rs = E.sun(jd)
  local el = norm(lm - ls)
  local psi = sep(lm, bm, ls, bs)
  local R = rs * 149597870.7
  local i = deg(atan(R * sd(psi), rm - R * cd(psi)))
  return el, (1 + cd(i)) / 2, i
end

-- --------------------------------------------------------------- Nullstellen
local function bisect(f, a, b)
  local fa = f(a)
  for _ = 1, 60 do
    local m = (a + b) / 2
    local fm = f(m)
    if (fm < 0) == (fa < 0) then a, fa = m, fm else b = m end
    if b - a < 1e-6 then break end
  end
  return (a + b) / 2
end
-- alle Nulldurchgaenge von f (stetig bis auf Spruenge um 360) in [jd0, jd1]
local function crossings(f, jd0, jd1, step, up)
  local out = {}
  local t, v = jd0, f(jd0)
  while t < jd1 do
    local t2 = math.min(t + step, jd1)
    local v2 = f(t2)
    if (v < 0) ~= (v2 < 0) and abs(v - v2) < 180 then
      if up == nil or (up and v2 > v) or (up == false and v2 < v) then
        out[#out + 1] = bisect(f, t, t2)
      end
    end
    t, v = t2, v2
  end
  return out
end
-- Minimum von f in [a, b] (Goldener Schnitt)
local function golden(f, a, b)
  local g = (sqrt(5) - 1) / 2
  local c, d = b - g * (b - a), a + g * (b - a)
  local fc, fd = f(c), f(d)
  for _ = 1, 60 do
    if fc < fd then b, d, fd = d, c, fc; c = b - g * (b - a); fc = f(c)
    else a, c, fc = c, d, fd; d = a + g * (b - a); fd = f(d) end
    if b - a < 1e-6 then break end
  end
  return (a + b) / 2, f((a + b) / 2)
end
E.golden = golden

-- --------------------------------------------------------------- Mondphasen
local phasekinds = { [0] = "new", [90] = "first", [180] = "full", [270] = "last" }
function E.moonphases(jd0, jd1, only)
  local list = {}
  for target, kind in pairs(phasekinds) do
    if not only or only[kind] then
      local f = function(t)
        local lm = E.moon(t)
        local ls = E.sun(t)
        return wrap180(lm - ls - target)
      end
      for _, t in ipairs(crossings(f, jd0, jd1, 2, true)) do
        list[#list + 1] = { jd = t, kind = kind }
      end
    end
  end
  table.sort(list, function(a, b) return a.jd < b.jd end)
  return list
end

-- --------------------------------------------------------------- Finsternisse
-- Erdradius (km), Mondradius (km), Sonnenradius (km), AE (km)
local RE, RM, RS, AU = 6378.14, 1737.4, 696000, 149597870.7
-- Mondfinsternis zur Zeit des Vollmonds t: Typ, Groesse (Kernschatten), Zeitpunkt der Mitte
local function lunar(t)
  local function s(x)
    local lm, bm = E.moon(x)
    local ls, bs = E.sun(x)
    return sep(lm, bm, ls + 180, -bs)
  end
  local tm, d = golden(s, t - 0.3, t + 0.3)
  local _, _, rm = E.moon(tm)
  local _, _, rs = E.sun(tm)
  local pim = deg(asin(RE / rm))
  local pis = deg(asin(RE / (rs * AU)))
  local ss = deg(asin(RS / (rs * AU)))
  local sm = deg(asin(RM / rm))
  local rhou = 1.02 * (pim + pis - ss)
  local rhop = 1.02 * (pim + pis + ss)
  local mu = (rhou + sm - d) / (2 * sm)
  local mp = (rhop + sm - d) / (2 * sm)
  if mp <= 0 then return nil end
  local typ = mu >= 1 and "total" or (mu > 0 and "partial" or "penumbral")
  return { jd = tm, kind = "lunar", type = typ, magnitude = mu > 0 and mu or mp, sep = d }
end
-- Sonnenfinsternis zur Zeit des Neumonds t (geozentrisch)
local function solar(t)
  local function s(x)
    local lm, bm = E.moon(x)
    local ls, bs = E.sun(x)
    return sep(lm, bm, ls, bs)
  end
  local tm, d = golden(s, t - 0.3, t + 0.3)
  local _, _, rm = E.moon(tm)
  local _, _, rs = E.sun(tm)
  local pim = deg(asin(RE / rm))
  local pis = deg(asin(RE / (rs * AU)))
  local ss = deg(asin(RS / (rs * AU)))
  local sm = deg(asin(RM / rm))
  if d >= pim - pis + sm + ss then return nil end
  local typ
  if d < pim - pis - 0.003 then
    -- zentral: Mond (vom Erdboden aus etwas groesser) gegen Sonne
    local smt = deg(asin(RM / (rm - RE)))
    if smt > ss * 1.0005 then typ = "total"
    elseif sm < ss then typ = "annular" else typ = "hybrid" end
  else
    typ = "partial"
  end
  local mag = (pim - pis + sm + ss - d) / (2 * ss)
  return { jd = tm, kind = "solar", type = typ, magnitude = math.min(mag, sm / ss), sep = d }
end
function E.eclipses(jd0, jd1, which)
  local only = {}
  if which ~= "lunar" then only.new = true end
  if which ~= "solar" then only.full = true end
  local out = {}
  for _, p in ipairs(E.moonphases(jd0 - 1, jd1 + 1, only)) do
    local _, bm = E.moon(p.jd)
    if abs(bm) < 1.6 then
      local ev = p.kind == "full" and lunar(p.jd) or solar(p.jd)
      if ev and ev.jd >= jd0 and ev.jd <= jd1 then out[#out + 1] = ev end
    end
  end
  return out
end

-- --------------------------------------------------------------- Ereignisse
local inner = { mercury = true, venus = true }
function E.events(key, jd0, jd1)
  local out = {}
  local function d(t)
    local l = E.geo(key, t)
    local ls = E.sun(t)
    return wrap180(l - ls)
  end
  local step = inner[key] and 2 or 5
  -- Konjunktionen (und Opposition)
  for _, t in ipairs(crossings(d, jd0, jd1, step)) do
    local _, b, r = E.geo(key, t)
    local _, _, rs = E.sun(t)
    if inner[key] then
      local inf = r < rs
      local ev = { jd = t, kind = inf and "inferior conjunction" or "superior conjunction", lat = b }
      out[#out + 1] = ev
      if inf then
        local ss = deg(asin(RS / (rs * AU)))
        -- kleinster Abstand von der Sonnenmitte
        local tm, dm = golden(function(x)
          local l1, b1 = E.geo(key, x)
          local l2, b2 = E.sun(x)
          return sep(l1, b1, l2, b2)
        end, t - 0.5, t + 0.5)
        if dm < ss then out[#out + 1] = { jd = tm, kind = "transit", sep = dm } end
      end
    else
      out[#out + 1] = { jd = t, kind = "conjunction", lat = b }
    end
  end
  if not inner[key] then
    local function o(t) return wrap180(d(t) + 180) end
    for _, t in ipairs(crossings(o, jd0, jd1, step)) do
      local _, _, r = E.geo(key, t)
      out[#out + 1] = { jd = t, kind = "opposition", dist = r }
    end
  else
    -- groesste Elongationen: Extrema von d
    local function slope(t) return wrap180(d(t + 0.5) - d(t - 0.5)) end
    for _, t in ipairs(crossings(slope, jd0, jd1, step)) do
      local v = d(t)
      if abs(v) > 10 then
        local l, b = E.geo(key, t)
        local ls, bs = E.sun(t)
        out[#out + 1] = { jd = t, kind = v > 0 and "greatest elongation east" or "greatest elongation west",
                          elong = sep(l, b, ls, bs) }
      end
    end
  end
  table.sort(out, function(a, b) return a.jd < b.jd end)
  return out
end

-- --------------------------------------------------------------- Jupitermonde
-- Meeus Kap. 44, niedrige Genauigkeit; X > 0 westlich, Y > 0 noerdlich (Jupiterradien)
function E.galilean(jd)
  local d = jd - 2451545.0
  local V = 172.74 + 0.00111588 * d
  local M = 357.529 + 0.9856003 * d
  local N = 20.020 + 0.0830853 * d + 0.329 * sd(V)
  local J = 66.115 + 0.9025179 * d - 0.329 * sd(V)
  local Aa = 1.915 * sd(M) + 0.020 * sd(2 * M)
  local Bb = 5.555 * sd(N) + 0.168 * sd(2 * N)
  local K = J + Aa - Bb
  local R = 1.00014 - 0.01671 * cd(M) - 0.00014 * cd(2 * M)
  local r = 5.20872 - 0.25208 * cd(N) - 0.00611 * cd(2 * N)
  local Delta = sqrt(r * r + R * R - 2 * r * R * cd(K))
  local psi = deg(asin(R / Delta * sd(K)))
  local lam = 34.35 + 0.083091 * d + 0.329 * sd(V) + Bb
  local DS = 3.12 * sd(lam + 42.8)
  local DE = DS - 2.22 * sd(psi) * cd(lam + 22) - 1.30 * (r - Delta) / Delta * sd(lam - 100.5)
  local dd = d - Delta / 173
  local u1 = 163.8069 + 203.4058646 * dd + psi - Bb
  local u2 = 358.4140 + 101.2916335 * dd + psi - Bb
  local u3 = 5.7176 + 50.2345180 * dd + psi - Bb
  local u4 = 224.8092 + 21.4879800 * dd + psi - Bb
  local G = 331.18 + 50.310482 * dd
  local H = 87.45 + 21.569231 * dd
  local c1, c2 = 0.473 * sd(2 * (u1 - u2)), 1.065 * sd(2 * (u2 - u3))
  local c3, c4 = 0.165 * sd(G), 0.843 * sd(H)
  local r1 = 5.9057 - 0.0244 * cd(2 * (u1 - u2))
  local r2 = 9.3966 - 0.0882 * cd(2 * (u2 - u3))
  local r3 = 14.9883 - 0.0216 * cd(G)
  local r4 = 26.3627 - 0.1939 * cd(H)
  local out = {}
  for i, m in ipairs({ { u1 + c1, r1 }, { u2 + c2, r2 }, { u3 + c3, r3 }, { u4 + c4, r4 } }) do
    -- z > 0: Mond vor Jupiter (naeher an der Erde)
    out[i] = { x = m[2] * sd(m[1]), y = -m[2] * cd(m[1]) * sd(DE), z = m[2] * cd(m[1]), r = m[2] }
  end
  return out, DE
end
E.galilean_names = { "io", "europa", "ganymede", "callisto" }

-- --------------------------------------------------------------- Saturnringe
function E.saturnrings(jd)
  local T = (jd - 2451545) / 36525
  local i = 28.075216 - 0.012998 * T + 0.000004 * T * T
  local O = 169.508470 + 1.394681 * T + 0.000412 * T * T
  local l, b = E.geo("saturn", jd)
  local sB = sd(i) * cd(b) * sd(l - O) - cd(i) * sd(b)
  return deg(asin(sB))
end

-- Saturnmonde (Kreisbahnen; Radien in Saturnradien, Umlaufzeiten in Tagen)
E.saturnmoons = {
  { "mimas", 3.08, 0.942 }, { "enceladus", 3.95, 1.370 }, { "tethys", 4.89, 1.888 },
  { "dione", 6.26, 2.737 }, { "rhea", 8.74, 4.518 }, { "titan", 20.27, 15.945 },
  { "iapetus", 59.09, 79.33 },
}

return E
