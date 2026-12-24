-- hhgym-base-seismic.lua -- Erdbebenwellen in einer Erde aus Schalen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Geschwindigkeiten nach PREM (Dziewonski und Anderson 1981, isotrop, Ozean durch Kruste
-- ersetzt). Radien in km, Zeiten in s, Winkel im Bogenmass; Herd an der Oberflaeche.
--   E.speed(r, "P"|"S")       Geschwindigkeit in km/s (S im aeusseren Kern: 0)
--   E.ray(phase, p[, path])   Strahl mit dem Parameter p in s/rad -> Entfernung, Laufzeit, Weg
--                             (Weg: Liste {r, winkel}), nil, wenn es ihn nicht gibt
--   E.table(phase)            Liste {p, Entfernung, Laufzeit}
--   E.arrival(phase, winkel)  frueheste Ankunft -> Laufzeit, p (oder nil)
--   E.phases                  P PcP PKP PKIKP S ScS SKS
--   E.R, E.cmb, E.icb         Radien von Erde, Kern und innerem Kern
local E = {}
local acos, sqrt, max, min, floor, ceil = math.acos, math.sqrt, math.max, math.min, math.floor, math.ceil
E.R, E.cmb, E.icb = 6371, 3480, 1221.5

-- Schalen von innen nach aussen: Oberrand, Polynome in x = r/R
local S = {
  { 1221.5, { 11.2622, 0, -6.3640 }, { 3.6678, 0, -4.4475 } },
  { 3480, { 11.0487, -4.0362, 4.8023, -13.5732 }, { 0 } },
  { 3630, { 15.3891, -5.3181, 5.5242, -2.5514 }, { 6.9254, 1.4672, -2.0834, 0.9783 } },
  { 5600, { 24.9520, -40.4673, 51.4832, -26.6419 }, { 11.1671, -13.7818, 17.4575, -9.2777 } },
  { 5701, { 29.2766, -23.6027, 5.5242, -2.5514 }, { 22.3459, -17.2473, -2.0834, 0.9783 } },
  { 5771, { 19.0957, -9.8672 }, { 9.9839, -4.9324 } },
  { 5971, { 39.7027, -32.6166 }, { 22.3512, -18.5856 } },
  { 6151, { 20.3926, -12.2569 }, { 8.9496, -4.4597 } },
  { 6346.6, { 4.1875, 3.9382 }, { 2.1519, 2.3481 } },
  { 6356, { 6.8 }, { 3.9 } },
  { 6371, { 5.8 }, { 3.2 } },
}
local function poly(c, x) local s = 0 for i = #c, 1, -1 do s = s * x + c[i] end return s end
function E.speed(r, kind)
  for _, l in ipairs(S) do
    if r <= l[1] then return poly(kind == "S" and l[3] or l[2], r / E.R) end
  end
  return 0
end

-- duenne Schalen {aussen, innen, vP, vS}, von aussen nach innen; jede mit einer Geschwindigkeit
local shells = {}
do
  local top = E.R
  for i = #S, 1, -1 do
    local low = i > 1 and S[i - 1][1] or 0
    local n = max(1, ceil((top - low) / 12))
    for j = 0, n - 1 do
      local a, b = top - (top - low) * j / n, top - (top - low) * (j + 1) / n
      local x = (a + b) / 2 / E.R
      shells[#shells + 1] = { a, b, poly(S[i][2], x), poly(S[i][3], x), i == 1 and "I" or i == 2 and "K" or "M" }
    end
    top = low
  end
end

-- Mantel, aeusserer Kern, innerer Kern; Ende: turn (Umkehr) oder reflect
E.phases = {
  P = { M = "P", stop = "M" }, S = { M = "S", stop = "M" },
  PcP = { M = "P", stop = "M", reflect = true }, ScS = { M = "S", stop = "M", reflect = true },
  PKP = { M = "P", K = "P", stop = "K" }, SKS = { M = "S", K = "P", stop = "K" },
  PKIKP = { M = "P", K = "P", I = "P", stop = "I" },
}
local order = { M = 1, K = 2, I = 3 }
function E.ray(phase, p, path)
  local q = E.phases[phase]
  local d, t = 0, 0
  local L = path and { { E.R, 0 } }
  local turned = false
  for _, s in ipairs(shells) do
    if order[s[5]] > order[q.stop] then break end
    local kind = q[s[5]]
    local v = kind == "S" and s[4] or s[3]
    local z = p * v
    if z >= s[1] then                      -- schon an der Schalengrenze total reflektiert
      if s[5] ~= q.stop then return nil end
      turned = true break
    end
    local low = max(z, s[2])
    d = d + acos(z / s[1]) - (z >= s[2] and 0 or acos(z / s[2]))
    t = t + (sqrt(s[1] ^ 2 - z * z) - (z >= s[2] and 0 or sqrt(s[2] ^ 2 - z * z))) / v
    if path then L[#L + 1] = { low, d } end
    if z >= s[2] then
      if s[5] ~= q.stop then return nil end
      turned = true break
    end
  end
  if q.reflect == turned and q.reflect then return nil end       -- PcP braucht den Kernrand
  if not q.reflect and not turned and p > 1e-9 then return nil end
  if path then
    for i = #L - 1, 1, -1 do L[#L + 1] = { L[i][1], 2 * d - L[i][2] } end
  end
  return 2 * d, 2 * t, L
end

local tabs = {}
function E.table(phase)
  if tabs[phase] then return tabs[phase] end
  local L = {}
  local top = E.R / E.speed(E.R, phase:sub(1, 1))
  local n = 3000
  for i = 0, n do
    local p = top * (1 - i / n) + 1e-6
    local d, t = E.ray(phase, p)
    if d then L[#L + 1] = { p, d, t } end
  end
  tabs[phase] = L
  return L
end
function E.arrival(phase, a)
  local L, best, bp = E.table(phase), nil, nil
  for i = 2, #L do
    local u, v = L[i - 1], L[i]
    if (u[2] - a) * (v[2] - a) <= 0 and u[2] ~= v[2] and math.abs(u[2] - v[2]) < 0.2 then
      local s = (a - u[2]) / (v[2] - u[2])
      local t = u[3] + s * (v[3] - u[3])
      if not best or t < best then best, bp = t, u[1] + s * (v[1] - u[1]) end
    end
  end
  return best, bp
end

return E
