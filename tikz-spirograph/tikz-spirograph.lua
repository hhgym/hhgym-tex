-- tikz-spirograph.lua -- schneller Rechenweg fuer tikz-spirograph unter LuaTeX
-- Copyright (C) 2026. LaTeX Project Public License 1.3c oder spaeter.
-- Dieselben Formeln wie im l3fp-Teil von tikz-spirograph.sty.
tikzspiro = tikzspiro or {}
local M = tikzspiro
local cos, sin, pi, abs, max, min, ceil, floor =
  math.cos, math.sin, math.pi, math.abs, math.max, math.min, math.ceil, math.floor
local fmt = string.format

local cct = luatexbase and luatexbase.registernumber
            and luatexbase.registernumber("catcodetable@latex") or nil

local function num(x)
  local s = fmt("%.4f", x)
  s = s:gsub("0+$", ""):gsub("%.$", "")
  if s == "-0" then s = "0" end
  return s
end
local function pt(x, y) return "\\pgfqpointxy{" .. num(x) .. "}{" .. num(y) .. "}" end

local function set(name, str)
  if cct then token.set_macro(cct, name, str) else token.set_macro(name, str) end
end

-- Parameter wie im TeX-Teil; legt die Abschnitte in M.segs ab
function M.curve(mode, R, r, d, alpha, t0, len, rot, samples, nseg)
  local rate, base
  if mode == "inside" then rate, base = -(R - r) / r, 0
  elseif mode == "outside" then rate, base = (R + r) / r, pi
  else rate, base = -1 / r, -pi / 2 end
  local n = max(24, ceil(abs(len) * (1 + abs(rate)) * 180 / pi * samples / 8))
  local cr, sr = cos(rot), sin(rot)
  local function point(t)
    local cx, cy
    if mode == "inside" then cx, cy = (R - r) * cos(t), (R - r) * sin(t)
    elseif mode == "outside" then cx, cy = (R + r) * cos(t), (R + r) * sin(t)
    else cx, cy = t, r end
    local p = rate * t + base + alpha
    local x, y = cx + d * cos(p), cy + d * sin(p)
    return cr * x - sr * y, sr * x + cr * y
  end
  nseg = max(1, min(nseg, n))
  M.segs = {}
  for s = 1, nseg do
    local a = floor((s - 1) * n / nseg)
    local b = floor(s * n / nseg)
    local buf = {}
    for i = a, b do
      local x, y = point(t0 + len * i / n)
      buf[#buf + 1] = (i == a and "\\pgfpathmoveto{" or "\\pgfpathlineto{") .. pt(x, y) .. "}"
    end
    M.segs[s] = table.concat(buf)
  end
  return #M.segs
end

function M.segment(i, name)
  set(name, M.segs[i] or "")
end

-- Zahnrad: Z Zaehne, Teilkreis rp, Mitte (cx,cy), Drehung rot, innen?, Modul m,
-- Eingriffswinkel ap (Grad). Kontur in Makro name.
function M.gear(Z, rp, cx, cy, rot, internal, m, ap, name)
  local ra, rf
  if internal then ra, rf = rp - m, rp + 1.25 * m else ra, rf = rp + m, rp - 1.25 * m end
  local ta = math.tan(ap * pi / 180)
  local ga = max(0.08 * m, pi * m / 4 - m * ta) / ra
  local gb = min(pi * m / 2 * 0.98, pi * m / 4 + 1.25 * m * ta) / rf
  local buf = {}
  for j = 0, Z - 1 do
    local c = rot + 2 * pi * j / Z
    buf[#buf + 1] = (j == 0 and "\\pgfpathmoveto{" or "\\pgfpathlineto{")
      .. pt(cx + rf * cos(c - gb), cy + rf * sin(c - gb)) .. "}"
      .. "\\pgfpathlineto{" .. pt(cx + ra * cos(c - ga), cy + ra * sin(c - ga)) .. "}"
      .. "\\pgfpathlineto{" .. pt(cx + ra * cos(c + ga), cy + ra * sin(c + ga)) .. "}"
      .. "\\pgfpathlineto{" .. pt(cx + rf * cos(c + gb), cy + rf * sin(c + gb)) .. "}"
  end
  buf[#buf + 1] = "\\pgfpathclose"
  set(name, table.concat(buf))
end

return M
