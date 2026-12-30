-- hhgym-fieldlines-hertz.lua
-- Hertzscher Dipol raeumlich, Magnetfeld, Energiestrom, Nah- und Fernzone,
-- Strahlungsdiagramme von Dipolen und Gruppenstrahlern.
-- Teil des LaTeX-Pakets hhgym-fieldlines.  LPPL 1.3c oder spaeter.
--
-- Mit u = kr - phi:  B_phi ~ sin(theta)/r (cos u + sin u/(kr)); das ist die
-- Zeitableitung der Flussfunktion Psi, deren Hoehenlinien die E-Linien sind.
return function(M, X)
local H, pt3, norm3, basis = X.H, X.pt3, X.norm3, X.basis
local V3 = require("hhgym-cas-vec")
local sqrt, abs, pi, cos, sin, max, min, floor, ceil =
  math.sqrt, math.abs, math.pi, math.cos, math.sin, math.max, math.min, math.floor, math.ceil
local LEVELS = { -3, -1.5, -0.9, -0.6, -0.3, -0.1, 0.1, 0.3, 0.6, 0.9, 1.5, 3 }

local function setup(P, R)
  local x0, y0, z0 = pt3(R.p)
  local a = (R.angle or 90) * pi / 180
  local lam = R.wavelength or 2
  return { x = x0, y = y0, z = z0, ax = cos(a), ay = sin(a), k = 2 * pi / lam, lam = lam,
           ph = (R.phase or 0) * pi / 180, rmin = 0.03 * lam }
end
-- r * B_phi an einem Punkt der Zeichenebene (Vorzeichen: + aus der Ebene heraus)
local function rB(S, x, y)
  local dx, dy = x - S.x, y - S.y
  local r = max(sqrt(dx * dx + dy * dy), S.rmin)
  local s = (S.ax * dy - S.ay * dx) / r
  local u = S.k * r - S.ph
  return s * (cos(u) + sin(u) / (S.k * r)), r
end
-- Betrag von E (gleiche Einheit wie B im Fernfeld)
local function absE(S, x, y)
  local dx, dy = x - S.x, y - S.y
  local r = max(sqrt(dx * dx + dy * dy), S.rmin)
  local c = (dx * S.ax + dy * S.ay) / r
  local s2 = max(0, 1 - c * c)
  local kr = S.k * r
  local u = kr - S.ph
  local Er = 2 * c * (cos(u) / (kr * kr) - sin(u) / kr) / r
  local Et = sqrt(s2) * (cos(u) * (1 / (kr * kr) - 1) - sin(u) / kr) / r
  return sqrt(Er * Er + Et * Et)
end

-- Dipol im Raum: E-Linien in mehreren Halbebenen durch die Achse
function X.hertz3d(o, C, P, R)
  local S = setup(P, R)
  local c = { S.x, S.y, S.z }
  local n = V3.unit({ pt3(R.axis or { 0, 0, 1 }) })
  local e1x, e1y, e1z, e2x, e2y, e2z = basis(n[1], n[2], n[3])
  local e1, e2 = { e1x, e1y, e1z }, { e2x, e2y, e2z }
  local b = P.box
  local D = 0
  for i = 1, 2 do for j = 3, 4 do for k = 5, 6 do D = max(D, V3.dist({ b[i], b[j], b[k] }, c)) end end end
  D = min(D, R.r3 or 0.55 * C.size)
  local levels = R.values
  if not levels or #levels == 0 then levels = { -0.7, -0.25, 0.25, 0.7 } end
  local m = max(1, floor((R.planes or 4) + 0.5))
  local out = {}
  local function none() return false end
  local cs
  for j = 0, m - 1 do
    local a = 2 * pi * j / m + 0.3
    local e = V3.lin(cos(a), e1, sin(a), e2)
    -- Hoehenlinien nur einmal rechnen, dann drehen
    if not cs then
      local function id(u, v) return u, v, 0 end
      cs = X.contours(function(u, v)
        local r = max(sqrt(u * u + v * v), S.rmin)
        local q = S.k * r - S.ph
        if r > D then return 0 end
        return (u / r) ^ 2 * (cos(q) / (S.k * r) - sin(q))
      end, id, 0, D, -D, D, C.size / 150, levels)
    end
    for _, l in ipairs(cs) do
      local pts = {}
      for i, p in ipairs(l.pts) do pts[i] = V3.add(c, V3.lin(p[1], e, p[2], n)) end
      if l.closed then pts[#pts + 1] = pts[1] end
      for _, pc in ipairs(X.pieces(P, pts, none)) do out[#out + 1] = pc end
    end
  end
  if o then
    for _, pc in ipairs(out) do o:polyline(R.styleid, X.simplify(o:screen(pc), 2 * P.tol * o.s), false) end
    if R.showB ~= false then
      -- Magnetfeld: Kreise um die Achse an den Maxima von |r B|
      local prev, last
      for i = 1, 400 do
        local r = D * i / 400
        local q = S.k * r - S.ph
        local v = cos(q) + sin(q) / (S.k * r)
        if prev and last and abs(prev) > abs(last) and abs(prev) > abs(v) and abs(prev) > 0.5 then
          local pts = {}
          local rr = D * (i - 1) / 400
          local sg = (prev > 0) and 1 or -1
          for t = 0, 72 do
            local a = sg * 2 * pi * t / 72
            pts[#pts + 1] = V3.add(c, V3.lin(rr * cos(a), e1, rr * sin(a), e2))
          end
          for _, pc in ipairs(X.pieces(P, pts, none)) do
            o:polyline("fl hertz B", o:screen(pc), false)
          end
          for _, a in ipairs({ 1.2, 1.2 + pi }) do
            local p = V3.add(c, V3.lin(rr * cos(a), e1, rr * sin(a), e2))
            local d = V3.scale(sg, V3.lin(-sin(a), e1, cos(a), e2))
            if p[1] > b[1] and p[1] < b[2] and p[2] > b[3] and p[2] < b[4] and p[3] >= b[5] and p[3] <= b[6] then
              o:arrow("fl hertz B,fl arrow", p[1], p[2], p[3], d[1], d[2], d[3], 0.004 * C.size)
            end
          end
        end
        last, prev = prev, v
      end
    end
    local L = (R.len or 0.4) / 2
    local sg = cos(S.ph) >= 0 and 1 or -1
    local p, q = V3.add(c, V3.scale(L, n)), V3.add(c, V3.scale(-L, n))
    local _, _, d = o:proj(c[1], c[2], c[3])
    o:add(d, "\\flpath{fl dipole}{" .. o:coord(q[1], q[2], q[3]) .. "--" .. o:coord(p[1], p[2], p[3]) .. "}")
    for _, it in ipairs({ { p, sg }, { q, -sg } }) do
      local w = it[1]
      local _, _, dd = o:proj(w[1], w[2], w[3])
      o:add(dd, "\\flball{" .. X.style_sign("charge", it[2]) .. "}{" .. o:coord(w[1], w[2], w[3]) ..
        "}{" .. o:len(0.06) .. "}{}")
    end
  end
  return out
end

-- Magnetfeld als Punkte und Kreuze; Groesse nach r B
function H.hertzmagnetic(o, C, P, R)
  if P.dim ~= 2 then error("hhgym-fieldlines: \\fieldHertzMagnetic gibt es nur in 2D") end
  local S, b, g = setup(P, R), P.box, R.grid
  local nx, ny = floor((b[2] - b[1]) / g + 1e-6), floor((b[4] - b[3]) / g + 1e-6)
  local ox, oy = b[1] + ((b[2] - b[1]) - nx * g) / 2, b[3] + ((b[4] - b[3]) - ny * g) / 2
  for i = 0, nx do
    for j = 0, ny do
      local x, y = ox + i * g, oy + j * g
      local v, r = rB(S, x, y)
      if r > 0.6 * g and abs(v) > 0.08 and o then
        o:add(0, "\\flwire{" .. R.styleid .. "}{fl hertz mark}{" .. o:coord(x, y, 0) .. "}{" ..
          o:len(0.36 * g * min(1, abs(v)) ^ 0.7) .. "}{" .. ((v > 0) and 1 or -1) .. "}")
      end
    end
  end
end

-- Farbbild: magnetic (mit Vorzeichen), electric (Betrag), energy (r^2 S, Mittel)
function H.hertzmap(o, C, P, R)
  if P.dim ~= 2 then error("hhgym-fieldlines: \\fieldHertzMap gibt es nur in 2D") end
  local S = setup(P, R)
  local func, key
  local q = R.quantity
  if q == "magnetic" then func, key = function(x, y) return (rB(S, x, y)) end, "E"
  elseif q == "electric" then
    func, key = function(x, y)
      local r = max(sqrt((x - S.x) ^ 2 + (y - S.y) ^ 2), S.rmin)
      return r * absE(S, x, y)
    end, "magnitude"
    if not tonumber(R.vmax) then R.vmin, R.vmax = 0, 1.4 end
  else
    func, key = function(x, y)            -- zeitlich gemittelter Energiestrom ~ sin^2/r^2
      local dx, dy = x - S.x, y - S.y
      local r2 = max(dx * dx + dy * dy, (0.12 * S.lam) ^ 2)
      return ((S.ax * dy - S.ay * dx) ^ 2 / max(dx * dx + dy * dy, 1e-9)) / r2
    end, "energy"
  end
  if q == "energy" and R.gamma == 1 then R.gamma = 0.4 end
  if R.colormap == "auto" then R.colormap = (q == "magnetic") and "bwr" or "viridis" end
  return X.mapimage(o, C, P, R, func, key)
end

-- Grenzen von Nah- und Fernzone
function H.hertzzones(o, C, P, R)
  local S = setup(P, R)
  if not o or P.dim ~= 2 then return end
  local r1, r2 = S.lam / (2 * pi), (R.far or 2) * S.lam
  local L = R.labels or {}
  for i, r in ipairs({ r1, r2 }) do
    o:add(0, "\\flpath{" .. R.styleid .. "}{" .. o:coord(S.x, S.y, 0) .. " circle[radius=" .. o:len(r) .. "]}")
    if L[i] and L[i] ~= "" then
      o:add(1, "\\flnode{fl zone label,anchor=" .. ((i == 1) and "north" or "south") .. "}{" .. o:coord(S.x, S.y + ((i == 1) and -1 or 1) * r, 0) .. "}{" .. L[i] .. "}")
    end
  end
end

---------------------------------------------------------------------------
-- Strahlungsdiagramme
---------------------------------------------------------------------------
-- Feldstaerke in Richtung d (Einheitsvektor), Dipolachse a, Gruppenrichtung g
local function pattern(R)
  local l = R.dlen or 0
  local n, d, delta = max(1, floor((R.elements or 1) + 0.5)), R.dist or 0.5, (R.shift or 0) * pi / 180
  local kl = pi * l
  local function element(c)
    local s = sqrt(max(0, 1 - c * c))
    if R.isotropic then return 1 end
    if s < 1e-6 then return 0 end
    if l < 0.02 then return s end
    return abs(cos(kl * c) - cos(kl)) / s
  end
  local function array(c)
    if n == 1 then return 1 end
    local psi = (2 * pi * d * c + delta) / 2
    local s = sin(psi)
    if abs(s) < 1e-9 then return 1 end
    return abs(sin(n * psi) / (n * s))
  end
  return function(dir, a, g) return element(V3.dot(dir, a)) * array(V3.dot(dir, g)) end
end

function H.pattern(o, C, P, R)
  local c = { pt3(R.p) }
  local a = V3.unit({ pt3(R.axis) })
  local g = V3.unit({ pt3(R.array) })
  local F = pattern(R)
  local pow = (R.quantity == "field") and 1 or 2
  -- Maximum und Mittel ueber die Kugel -> Richtfaktor
  local umax, usum, wsum = 0, 0, 0
  local e1x, e1y, e1z, e2x, e2y, e2z = basis(a[1], a[2], a[3])
  local e1, e2 = { e1x, e1y, e1z }, { e2x, e2y, e2z }
  local N = 90
  for i = 1, N do
    local th = pi * (i - 0.5) / N
    for j = 1, 2 * N do
      local ph = 2 * pi * (j - 0.5) / (2 * N)
      local d = V3.add(V3.scale(cos(th), a), V3.lin(sin(th) * cos(ph), e1, sin(th) * sin(ph), e2))
      local u = F(d, a, g) ^ 2
      umax, usum, wsum = max(umax, u), usum + u * sin(th), wsum + sin(th)
    end
  end
  local fmax = sqrt(umax)
  if fmax < 1e-12 then fmax = 1 end
  if o and R.name and R.name ~= "" then
    X.export(o, R.name, { directivity = umax / (usum / wsum),
      gain = 10 * math.log(umax / (usum / wsum)) / math.log(10) })
  end
  if not o then return umax / (usum / wsum) end
  local rad = R.r or 2
  if P.dim == 2 then
    local _, _, dep = 0, 0, 0
    if R.gridlines ~= false then
      for _, f in ipairs({ 0.25, 0.5, 0.75, 1 }) do
        o:add(-2, "\\flpath{fl pattern grid}{" .. o:coord(c[1], c[2], 0) .. " circle[radius=" .. o:len(f * rad) .. "]}")
      end
      for k = 0, 11 do
        local t = k * pi / 6
        o:add(-2, "\\flpath{fl pattern grid}{" .. o:coord(c[1], c[2], 0) .. "--" ..
          o:coord(c[1] + rad * cos(t), c[2] + rad * sin(t), 0) .. "}")
        if k % 3 == 0 and R.showlabel ~= false then
          o:add(-1, "\\flnode{fl pattern label,anchor=" .. (30 * k + 180) % 360 .. "}{" ..
            o:coord(c[1] + rad * cos(t), c[2] + rad * sin(t), 0) .. "}{$" .. 30 * k .. "^\\circ$}")
        end
      end
    end
    local pts = {}
    for k = 0, 359 do
      local t = (k + 0.5) * pi / 180
      local d = { cos(t), sin(t), 0 }
      local v = min(1, F(d, a, g) / fmax) ^ pow
      pts[#pts + 1] = { c[1] + rad * v * d[1], c[2] + rad * v * d[2], 0 }
    end
    o:add(0, "\\flpath{" .. R.styleid .. "}{" .. X.polystr(o, pts) .. "}")
    -- Strahler
    local ne = max(1, floor((R.elements or 1) + 0.5))
    local h = 0.09 * rad
    for i = 1, ne do
      local s = (i - (ne + 1) / 2) * 0.16 * rad
      local p = { c[1] + s * g[1], c[2] + s * g[2], 0 }
      if abs(a[3]) > 0.5 then
        o:add(1, "\\flwire{fl antenna mark}{black}{" .. o:coord(p[1], p[2], 0) .. "}{" .. o:len(0.035 * rad) .. "}{1}")
      else
        o:add(1, "\\flpath{fl dipole}{" .. o:coord(p[1] - h * a[1], p[2] - h * a[2], 0) .. "--" ..
          o:coord(p[1] + h * a[1], p[2] + h * a[2], 0) .. "}")
      end
    end
  else
    local nt, np = 36, 60
    local cut = (R.cut or 0) * pi / 180
    local function vert(i, j)
      local th, ph = pi * i / nt, cut / 2 + (2 * pi - cut) * j / np + (R.cutpos or 0) * pi / 180
      local d = V3.add(V3.scale(cos(th), a), V3.lin(sin(th) * cos(ph), e1, sin(th) * sin(ph), e2))
      local v = min(1, F(d, a, g) / fmax) ^ pow
      return V3.add(c, V3.scale(rad * v, d)), v
    end
    local G, W = {}, {}
    for i = 0, nt do
      G[i], W[i] = {}, {}
      for j = 0, np do G[i][j], W[i][j] = vert(i, j) end
    end
    for i = 0, nt - 1 do
      for j = 0, np - 1 do
        local q = { G[i][j], G[i + 1][j], G[i + 1][j + 1], G[i][j + 1] }
        local v = (W[i][j] + W[i + 1][j] + W[i + 1][j + 1] + W[i][j + 1]) / 4
        if v > 1e-4 then
          local dsum = 0
          for k = 1, 4 do
            local _, _, dd = o:proj(q[k][1], q[k][2], q[k][3])
            dsum = dsum + dd / 4
          end
          local r, gg, b = X.cmap(R.colormap, v)
          o:add(dsum, "\\flpath{" .. R.styleid .. ",fill=" .. X.rgbstyle(r, gg, b) .. "}{" .. X.polystr(o, q) .. "}")
        end
      end
    end
  end
  return umax / (usum / wsum)
end
end
