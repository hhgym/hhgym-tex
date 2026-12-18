-- tikz-spirograph.lua -- Rechenkern von tikz-spirograph
-- Copyright (C) 2026. LaTeX Project Public License 1.3c oder spaeter.
--
-- Wird von tikz-spirograph.sty ueber \hhgym@luacall (hhgym-base) aufgerufen:
-- LuaLaTeX direkt, pdfLaTeX ueber texlua (-shell-escape) mit Cache.
-- Jede Funktion bekommt alle Angaben als Argumente und liefert eine Zeile
-- Text (pgf-Pfadbefehle oder Zahlen). Winkel im Bogenmass.
--
-- Geometrie des Rades in Abhaengigkeit vom Parameter t:
--   inside : C = (R-r) e^{it},  psi = -(R-r)/r t,  Basis 0
--   outside: C = (R+r) e^{it},  psi =  (R+r)/r t,  Basis pi
--   rack   : C = (t, r),        psi = -t/r,        Basis -pi/2
local M = {}
local cos, sin, tan, pi, abs, max, min, ceil, floor =
  math.cos, math.sin, math.tan, math.pi, math.abs, math.max, math.min, math.ceil, math.floor
local fmt, concat = string.format, table.concat

-- Zahl fuer pgf (4 Nachkommastellen)
local function num(x)
  local s = fmt("%.4f", x)
  s = s:gsub("0+$", ""):gsub("%.$", "")
  if s == "-0" then s = "0" end
  return s
end
local function pt(x, y) return "\\pgfqpointxy{" .. num(x) .. "}{" .. num(y) .. "}" end
local function moveto(x, y) return "\\pgfpathmoveto{" .. pt(x, y) .. "}" end
local function lineto(x, y) return "\\pgfpathlineto{" .. pt(x, y) .. "}" end
local function circle(cx, cy, r)
  return "\\pgfpathellipse{" .. pt(cx, cy) .. "}{\\pgfqpointxy{" .. num(r)
    .. "}{0}}{\\pgfqpointxy{0}{" .. num(r) .. "}}"
end
local function b(v) return v == true or v == "true" end

-- --------------------------------------------------------------- Geometrie
local function rate(mode, R, r)
  if mode == "inside" then return -(R - r) / r, 0
  elseif mode == "outside" then return (R + r) / r, pi
  else return -1 / r, -pi / 2 end
end
-- Mittelpunkt und Koerperwinkel des Rades
local function wheel(mode, R, r, t)
  local k, base = rate(mode, R, r)
  local cx, cy
  if mode == "inside" then cx, cy = (R - r) * cos(t), (R - r) * sin(t)
  elseif mode == "outside" then cx, cy = (R + r) * cos(t), (R + r) * sin(t)
  else cx, cy = t, r end
  return cx, cy, k * t + base
end
-- Stiftloch k (0 = aussen ... n-1 = innen): Abstand, Winkel im Rad
local function hole(r, m, n, k)
  return 0.85 * (r - 1.25 * m) * (1 - k / (n + 0.5)), -k * 40 * pi / 180
end
local function holer(r, m, n)
  return min(0.05 * r, 0.4 * hole(r, m, n, 0) / n + 0.02)
end

-- "d,alpha" des Stifts im Loch k (Zusatzwinkel pa)
function M.pen(r, m, n, k, pa)
  local d, a = hole(r, m, n, k)
  return fmt("%.10f,%.10f", d, a + pa)
end
-- Mittelpunktsbahn: |C(0)|
function M.centerradius(mode, R, r)
  local cx = wheel(mode, R, r, 0)
  return fmt("%.10f", abs(cx))
end

-- --------------------------------------------------------------- Zahnraeder
-- Kontur: Z Zaehne, Teilkreis rp, Mitte (cx,cy), Drehung rot, innen?, Modul m,
-- Eingriffswinkel ap (Grad); teeth = false: nur Teilkreis
local function gear(Z, rp, cx, cy, rot, internal, m, ap, teeth)
  if not b(teeth) then return circle(cx, cy, rp) end
  local ra, rf
  if b(internal) then ra, rf = rp - m, rp + 1.25 * m else ra, rf = rp + m, rp - 1.25 * m end
  local ta = tan(ap * pi / 180)
  local ga = max(0.08 * m, pi * m / 4 - m * ta) / ra
  local gb = min(pi * m / 2 * 0.98, pi * m / 4 + 1.25 * m * ta) / rf
  local buf = {}
  for j = 0, Z - 1 do
    local c = rot + 2 * pi * j / Z
    local x, y = cx + rf * cos(c - gb), cy + rf * sin(c - gb)
    buf[#buf + 1] = (j == 0 and moveto(x, y) or lineto(x, y))
      .. lineto(cx + ra * cos(c - ga), cy + ra * sin(c - ga))
      .. lineto(cx + ra * cos(c + ga), cy + ra * sin(c + ga))
      .. lineto(cx + rf * cos(c + gb), cy + rf * sin(c + gb))
  end
  buf[#buf + 1] = "\\pgfpathclose"
  return concat(buf)
end
-- Zahnstange: Teilgerade y = 0, Zaehne nach oben, Zahn bei x = 0
local function rack(m, r, xa, xb, ap)
  local p = pi * m
  local ta = tan(ap * pi / 180)
  local ga = max(0.08 * m, p / 4 - m * ta)
  local gb = min(0.49 * p, p / 4 + 1.25 * m * ta)
  local ja, jb = floor(xa / p), ceil(xb / p)
  local th = max(4 * m, 0.4 * r)
  local buf = { moveto((ja - 0.5) * p, -1.25 * m - th) }
  for j = ja, jb do
    buf[#buf + 1] = lineto(j * p - p / 2, -1.25 * m) .. lineto(j * p - gb, -1.25 * m)
      .. lineto(j * p - ga, m) .. lineto(j * p + ga, m) .. lineto(j * p + gb, -1.25 * m)
  end
  buf[#buf + 1] = lineto((jb + 0.5) * p, -1.25 * m) .. lineto((jb + 0.5) * p, -1.25 * m - th)
    .. "\\pgfpathclose"
  return concat(buf)
end
local function holes(cx, cy, phi, r, m, n)
  local buf, hr = {}, holer(r, m, n)
  for k = 0, n - 1 do
    local d, a = hole(r, m, n, k)
    buf[#buf + 1] = circle(cx + d * cos(phi + a), cy + d * sin(phi + a), hr)
  end
  return concat(buf)
end

-- Zahnkranz, Grundrad oder Zahnstange
function M.ring(mode, Z, R, m, ap, teeth, r, xa, xb)
  if mode == "inside" then
    return gear(Z, R, 0, 0, 0, true, m, ap, teeth) .. circle(0, 0, R + max(4 * m, 0.12 * R))
  elseif mode == "outside" then
    return gear(Z, R, 0, 0, 0, false, m, ap, teeth) .. circle(0, 0, 0.12 * R)
  end
  return rack(m, r, xa, xb, ap)
end
-- Rad an der Stelle t mit Loechern
function M.wheel(mode, R, r, m, z, ap, teeth, t, showholes, n)
  local cx, cy, phi = wheel(mode, R, r, t)
  local s = gear(z, r, cx, cy, phi + pi / z, false, m, ap, teeth)
  if b(showholes) then s = s .. holes(cx, cy, phi, r, m, n) end
  return s
end
-- Stift an der Stelle t: Arm und Loch, durch ';' getrennt
function M.penarm(mode, R, r, m, n, t, d, alpha)
  local cx, cy, phi = wheel(mode, R, r, t)
  local x, y = cx + d * cos(phi + alpha), cy + d * sin(phi + alpha)
  return moveto(cx, cy) .. lineto(x, y) .. ";" .. circle(x, y, holer(r, m, n) * 1.15)
end
-- Hilfskreise: Teilkreise und Bahn des Radmittelpunkts
function M.circles(mode, R, r, t, xa, xb)
  local s
  if mode == "rack" then
    s = moveto(xa, 0) .. lineto(xb, 0) .. moveto(xa, r) .. lineto(xb, r)
  else
    s = circle(0, 0, R) .. circle(0, 0, abs(wheel(mode, R, r, 0)))
  end
  local cx, cy = wheel(mode, R, r, t)
  return s .. circle(cx, cy, r)
end
-- einzelnes Zahnrad (\spirogear): Drehung rot, innen?, Loecher?
function M.gear(z, r, m, ap, teeth, rot, internal, showholes, n)
  local s = gear(z, r, 0, 0, rot, internal, m, ap, teeth)
  if b(internal) then
    s = s .. circle(0, 0, r + max(4 * m, 0.12 * r))
  elseif b(showholes) then
    s = s .. holes(0, 0, rot, r, m, n)
  end
  return s
end

-- --------------------------------------------------------------- Kurve
-- P = {mode, R, r, d, alpha, t0, len, rot, samples, nseg}
-- Punkte i = 0..n; Abschnitt s (1..nseg) hat die Punkte a..b.
local CHUNK = 400
local function curvesetup(P)
  local k, base = rate(P.mode, P.R, P.r)
  local n = max(24, ceil(abs(P.len) * (1 + abs(k)) * 180 / pi * P.samples / 8))
  return n, max(1, min(P.nseg, n)), k, base
end
-- Zahl der Abschnitte (Regenbogen)
function M.segments(P)
  local _, nseg = curvesetup(P)
  return tostring(nseg)
end
-- Stueck c (1, 2, ...) des Abschnitts s; leer, wenn es kein Stueck c mehr gibt
function M.curve(P, s, c)
  local n, nseg, k, base = curvesetup(P)
  local a, e = floor((s - 1) * n / nseg), floor(s * n / nseg)
  local i0 = a + (c - 1) * CHUNK
  if i0 > e then return "" end
  local i1 = min(e, i0 + CHUNK - 1)
  local cr, sr = cos(P.rot), sin(P.rot)
  local buf = {}
  for i = i0, i1 do
    local cx, cy, phi = wheel(P.mode, P.R, P.r, P.t0 + P.len * i / n)
    local x, y = cx + P.d * cos(phi + P.alpha), cy + P.d * sin(phi + P.alpha)
    x, y = cr * x - sr * y, sr * x + cr * y
    buf[#buf + 1] = (i == a and moveto(x, y) or lineto(x, y))
  end
  return concat(buf)
end

return M
