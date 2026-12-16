-- tikz-solarsystem.lua -- schneller Rechenkern fuer LuaLaTeX
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Dieselben Formeln wie der l3fp-Kern in tikz-solarsystem.sty.
local M = {}
M.el = {}
local rad, sin, cos, sqrt, floor = math.rad, math.sin, math.cos, math.sqrt, math.floor

local function fmt(v)
  if math.abs(v) < 1e-14 then return "0" end
  return string.format("%.14f", v)
end

-- heliozentrischer Ort; eqdate = true: Aequinoktium des Datums
function M.body(key, jd, eqdate)
  if key == "sun" then return 0, 0, 0 end
  local e = M.el[key]
  local T = (jd - 2451545) / 36525
  local a  = e[1] + e[2] * T
  local ec = e[3] + e[4] * T
  local I  = rad(e[5] + e[6] * T)
  local L  = e[7] + e[8] * T
  local w  = e[9] + e[10] * T
  local O  = e[11] + e[12] * T
  local p  = 0
  if eqdate then p = 1.396971 * T + 0.0003086 * T * T end
  local om = rad(w - O)
  O = rad(O + p)
  local Mn = L - w
  Mn = rad(Mn - 360 * floor(Mn / 360 + 0.5))
  local E = Mn + ec * sin(Mn) * (1 + ec * cos(Mn))
  for _ = 1, 6 do
    E = E - (E - ec * sin(E) - Mn) / (1 - ec * cos(E))
  end
  local xp = a * (cos(E) - ec)
  local yp = a * sqrt(1 - ec * ec) * sin(E)
  local co, so, cO, sO, cI, sI = cos(om), sin(om), cos(O), sin(O), cos(I), sin(I)
  local x = (co * cO - so * sO * cI) * xp - (so * cO + co * sO * cI) * yp
  local y = (co * sO + so * cO * cI) * xp + (co * cO * cI - so * sO) * yp
  local z = (so * xp + co * yp) * sI
  return x, y, z
end

function M.set(key, jd, eqdate)
  local x, y, z = M.body(key, tonumber(jd), eqdate)
  token.set_macro("l__solar_lx_tl", fmt(x))
  token.set_macro("l__solar_ly_tl", fmt(y))
  token.set_macro("l__solar_lz_tl", fmt(z))
end


-- Ansicht und Massstab
local V = {caz = 1, saz = 0, cel = 0, sel = 1, unit = 1, scale = "linear"}
function M.setview(caz, saz, cel, sel, unit, scale)
  V.caz, V.saz, V.cel, V.sel = tonumber(caz), tonumber(saz), tonumber(cel), tonumber(sel)
  V.unit, V.scale = tonumber(unit), scale
end
local function project(x, y, z)
  local r = sqrt(x * x + y * y + z * z)
  local k = 0
  if r > 1e-12 then
    if V.scale == "sqrt" then k = V.unit / sqrt(r)
    elseif V.scale == "log" then k = V.unit * math.log(1 + r) / math.log(2) / r
    else k = V.unit end
  end
  local X = k * (x * V.caz - y * V.saz)
  local Y = k * ((x * V.saz + y * V.caz) * V.sel + z * V.cel)
  return X, Y
end
local function xy(X, Y)
  return string.format("(%.4f,%.4f)", X, Y)
end

-- Bahnstueck: Argument der Breite von u0 bis u1 (Grad), n Schritte
function M.orbitarc(key, jd, eqdate, u0, u1, n, cx, cy, cz)
  jd, u0, u1, n = tonumber(jd), tonumber(u0), tonumber(u1), tonumber(n)
  cx, cy, cz = tonumber(cx), tonumber(cy), tonumber(cz)
  local e = M.el[key]
  local T = (jd - 2451545) / 36525
  local a  = e[1] + e[2] * T
  local ec = e[3] + e[4] * T
  local I  = rad(e[5] + e[6] * T)
  local w  = e[9] + e[10] * T
  local O  = e[11] + e[12] * T
  local p  = 0
  if eqdate then p = 1.396971 * T + 0.0003086 * T * T end
  local om = w - O
  O = rad(O + p)
  local cO, sO, cI, sI = cos(O), sin(O), cos(I), sin(I)
  local t = {}
  for i = 0, n do
    local u = u0 + (u1 - u0) * i / n
    local r = a * (1 - ec * ec) / (1 + ec * cos(rad(u - om)))
    local cu, su = cos(rad(u)), sin(rad(u))
    local x = r * (cO * cu - sO * su * cI) - cx
    local y = r * (sO * cu + cO * su * cI) - cy
    local z = r * su * sI - cz
    t[#t + 1] = xy(project(x, y, z))
  end
  token.set_macro("l__solar_path_tl", table.concat(t, " -- "))
end

-- Weg eines Koerpers relativ zum Zentrum
function M.path(key, center, jda, step, n, eqdate)
  jda, step, n = tonumber(jda), tonumber(step), tonumber(n)
  local t = {}
  for i = 0, n do
    local jd = jda + i * step
    local x, y, z = M.body(key, jd, eqdate)
    local cx, cy, cz = M.body(center, jd, eqdate)
    t[#t + 1] = xy(project(x - cx, y - cy, z - cz))
  end
  token.set_macro("l__solar_path_tl", table.concat(t, " -- "))
end

return M
