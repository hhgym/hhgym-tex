-- hhgym-fieldlines-induction.lua
-- Induktion: magnetischer Fluss durch eine bewegte oder gedrehte
-- Leiterschleife, induzierte Spannung, Strom und Kraft; gleitender Stab.
-- Teil des LaTeX-Pakets hhgym-fieldlines.  LPPL 1.3c oder spaeter.
--
-- Homogene Felder und Feldbereiche: Flaeche der abgeschnittenen Schleife
-- (exakt). Andere Quellen: Mittelpunktsregel ueber die Schleifenflaeche.
-- U = -N dPhi/dt (zentraler Differenzenquotient), I = U/R ohne Selbstinduktion.
return function(M, X)
local H, pt3, norm3, cross, basis = X.H, X.pt3, X.norm3, X.cross, X.basis
local V3 = require("hhgym-cas-vec")
local sqrt, abs, pi, cos, sin, max, floor =
  math.sqrt, math.abs, math.pi, math.cos, math.sin, math.max, math.floor

-- Lage der Schleife zur Zeit t: Mittelpunkt, Normale, Achsen e1, e2
local function pose(R, dim, t)
  local x, y, z = pt3(R.p)
  local vx, vy, vz = pt3(R.v)
  local n = V3.unit({ pt3(R.axis) })
  local e1
  if dim == 2 and abs(n[3]) < 1e-9 then e1 = { -n[2], n[1], 0 }
  elseif abs(n[3]) > 0.999 then e1 = { 1, 0, 0 }
  else e1 = V3.unit(V3.cross({ 0, 0, 1 }, n)) end
  local e2 = V3.cross(n, e1)
  if (R.angle or 0) ~= 0 then e1, e2 = V3.rotate(e1, n, R.angle), V3.rotate(e2, n, R.angle) end
  local w = (R.omega or 0) * t + (R.phase or 0)
  if w ~= 0 then
    local a = V3.unit({ pt3(R.rotaxis or { 0, 1, 0 }) })
    n, e1, e2 = V3.rotate(n, a, w), V3.rotate(e1, a, w), V3.rotate(e2, a, w)
  end
  return { x + vx * t, y + vy * t, z + vz * t }, n, e1, e2
end

local function outline(R, c, e1, e2, m)
  local pts = {}
  if R.shape == "rectangle" then
    local a, b = R.w / 2, R.h / 2
    for _, q in ipairs({ { -a, -b }, { a, -b }, { a, b }, { -a, b } }) do
      pts[#pts + 1] = V3.add(c, V3.lin(q[1], e1, q[2], e2))
    end
  else
    for k = 0, m - 1 do
      local t = 2 * pi * k / m
      pts[#pts + 1] = V3.add(c, V3.lin(R.r * cos(t), e1, R.r * sin(t), e2))
    end
  end
  return pts
end

local function field_parts(C)
  local flat, other = {}, false
  for _, e in ipairs(C.by.B) do
    if e.kind == "uniform" or e.kind == "region" then flat[#flat + 1] = e
    else other = true end
  end
  return flat, other
end

local function flux(C, R, dim, t)
  local c, n, e1, e2 = pose(R, dim, t)
  local flat, other = field_parts(C)
  local phi = 0
  if #flat > 0 then
    local m = 240
    local pts = outline(R, c, e1, e2, m)
    local corr = (R.shape == "rectangle") and 1 or (2 * pi / m) / sin(2 * pi / m)
    for _, e in ipairs(flat) do
      local p = pts
      if e.kind == "region" then
        for _, h in ipairs({ { e.x1, 0, -1, 0 }, { e.x2, 0, 1, 0 }, { 0, e.y1, 0, -1 }, { 0, e.y2, 0, 1 } }) do
          if #p > 2 then p = X.clippoly(p, h[1], h[2], 0, h[3], h[4], 0) end
        end
      end
      if #p > 2 then
        local a = V3.newell(p)             -- doppelter Flaechenvektor
        phi = phi + corr / 2 * (a[1] * e.ux + a[2] * e.uy + a[3] * e.uz)
      end
    end
  end
  if other then
    local function Bn(p)
      local bx, by, bz = C.F.B(p[1], p[2], p[3])
      for _, e in ipairs(flat) do
        local a, b, d = e:F(p[1], p[2], p[3])
        bx, by, bz = bx - a, by - b, bz - d
      end
      return bx * n[1] + by * n[2] + bz * n[3]
    end
    if R.shape == "rectangle" then
      local m = 14
      for i = 1, m do
        for j = 1, m do
          phi = phi + R.w * R.h / (m * m) *
            Bn(V3.add(c, V3.lin(R.w * ((i - 0.5) / m - 0.5), e1, R.h * ((j - 0.5) / m - 0.5), e2)))
        end
      end
    else
      local mr, ma = 8, 16
      for i = 1, mr do
        local r = R.r * (i - 0.5) / mr
        for j = 1, ma do
          local a = 2 * pi * (j - 0.5) / ma
          phi = phi + r * (R.r / mr) * (2 * pi / ma) *
            Bn(V3.add(c, V3.lin(r * cos(a), e1, r * sin(a), e2)))
        end
      end
    end
  end
  return phi
end

local function state(C, R, dim, t, h)
  local N = R.turns or 1
  local phi = N * flux(C, R, dim, t)
  local U = -N * (flux(C, R, dim, t + h) - flux(C, R, dim, t - h)) / (2 * h)
  if abs(U) < 1e-7 * (abs(phi) + 1e-3) then U = 0 end
  return phi, U, U / (R.res or 1)
end

-- Kraft auf die Schleife: I * Integral dl x B
local function force(C, R, dim, t, I)
  local c, _, e1, e2 = pose(R, dim, t)
  local pts = outline(R, c, e1, e2, 48)
  local f = { 0, 0, 0 }
  local sub = (R.shape == "rectangle") and 40 or 1
  for i = 1, #pts do
    local a, b = pts[i], pts[i % #pts + 1]
    local dl = V3.scale(1 / sub, V3.sub(b, a))
    for k = 1, sub do
      local m = V3.lerp(a, b, (k - 0.5) / sub)
      f = V3.add(f, V3.cross(dl, { C.F.B(m[1], m[2], m[3]) }))
    end
  end
  return V3.scale(I * (R.turns or 1), f)
end

-- Pfeil mit Beschriftung
local function vector(o, style, p, d, len, label)
  local u = V3.unit(d)
  if not u then return end
  local q = V3.add(p, V3.scale(len, u))
  local X0, Y0, D = o:proj(p[1], p[2], p[3])
  local X1, Y1, D1 = o:proj(q[1], q[2], q[3])
  D = max(D, D1) + 1e-3
  o:add(D, "\\flpath{" .. style .. "}{" .. o:coord(p[1], p[2], p[3]) .. "--" .. o:coord(q[1], q[2], q[3]) .. "}")
  if label and label ~= "" then
    local an = floor(math.atan(Y1 - Y0, X1 - X0) * 180 / pi + 180.5) % 360
    o:add(D + 1e-4, "\\flnode{fl vector label,anchor=" .. an .. "}{" .. o:coord(q[1], q[2], q[3]) .. "}{" .. label .. "}")
  end
end

local function graph_points(list, scale)
  local out = {}
  for i, p in ipairs(list) do
    local a, b = list[i - 1], list[i + 1]
    -- Punkte auf einer Geraden weglassen
    if not a or not b or abs((p[2] - a[2]) - (b[2] - p[2])) > 1e-6 * scale then
      out[#out + 1] = string.format("(%.4f,%.4f)", p[1], p[2] / scale)
    end
  end
  return table.concat(out, "--")
end

function H.induction(o, C, P, R)
  if #C.by.B == 0 then error("hhgym-fieldlines: \\fieldInductionLoop braucht ein Magnetfeld in der Szene") end
  local dim, t = P.dim, R.time or 0
  local range = R.graph
  local h = 1e-4 * (range and abs(range[2] - range[1]) / 4 or 1)
  local phi, U, I = state(C, R, dim, t, h)
  local F = force(C, R, dim, t, I)
  for k = 1, 3 do if abs(F[k]) < 1e-9 then F[k] = 0 end end
  if not o then return { flux = phi, voltage = U, current = I, force = F } end
  if R.name and R.name ~= "" then
    X.export(o, R.name, { flux = phi, voltage = U, current = I, force = V3.norm(F),
      ["force x"] = F[1], ["force y"] = F[2], ["force z"] = F[3], power = U * I })
    if range then
      local n = 200
      local L = { flux = {}, voltage = {}, current = {} }
      local hi = { flux = 0, voltage = 0, current = 0 }
      for i = 0, n do
        local s = i / n
        local a, b, c = state(C, R, dim, range[1] + s * (range[2] - range[1]), h)
        for q, v in pairs({ flux = a, voltage = b, current = c }) do
          table.insert(L[q], { s, v })
          hi[q] = max(hi[q], abs(v))
        end
      end
      local ex = { ["t from"] = range[1], ["t to"] = range[2], ["t mark"] = t }
      for q, l in pairs(L) do
        ex["graph " .. q] = graph_points(l, hi[q] > 0 and hi[q] or 1)
        ex["max " .. q] = hi[q]
      end
      X.export(o, R.name, ex)
    end
  end
  -- Zeichnung
  local c, n, e1, e2 = pose(R, dim, t)
  local st = R.styleid
  local dir = (I > 0) and 1 or ((I < 0) and -1 or 0)
  if R.hide then dir = 0 end
  if dim == 2 and abs(n[3]) < 0.02 then    -- Schnitt: zwei Leiterquerschnitte
    local a = (R.shape == "rectangle") and R.w / 2 or R.r
    local p1, p2 = V3.add(c, V3.scale(a, e1)), V3.add(c, V3.scale(-a, e1))
    o:add(0, "\\flpath{" .. st .. ",fl loop section}{" .. o:coord(p1[1], p1[2], 0) .. "--" .. o:coord(p2[1], p2[2], 0) .. "}")
    for k, p in ipairs({ p1, p2 }) do
      o:add(0.1, "\\flwire{fl loop wire}{fl loop mark}{" .. o:coord(p[1], p[2], 0) .. "}{" .. o:len(0.09) ..
        "}{" .. ((k == 1) and dir or -dir) .. "}")
    end
  else
    local pts = outline(R, c, e1, e2, 72)
    if dim == 2 then
      o:add(0, "\\flpath{" .. st .. "}{" .. X.polystr(o, pts) .. "}")
    else
      local fine = {}
      for i = 1, #pts do
        local a, b = pts[i], pts[i % #pts + 1]
        local m = (R.shape == "rectangle") and 24 or 1
        for k = 0, m - 1 do fine[#fine + 1] = V3.lerp(a, b, k / m) end
      end
      fine[#fine + 1] = fine[1]
      o:polyline(st, o:screen(fine), false)
    end
    if dir ~= 0 then
      local L = 0.02 * C.size
      local spots = {}
      if R.shape == "rectangle" then
        spots = { { 0, -R.h / 2, 1, 0 }, { 0, R.h / 2, -1, 0 } }
      else
        spots = { { 0, -R.r, 1, 0 }, { 0, R.r, -1, 0 } }
      end
      for _, s in ipairs(spots) do
        local p = V3.add(c, V3.lin(s[1], e1, s[2], e2))
        local d = V3.scale(dir, V3.lin(s[3], e1, s[4], e2))
        o:arrow(st .. ",fl current,fl induced current", p[1], p[2], p[3], d[1], d[2], d[3], L)
      end
    end
  end
  local len = R.len or 1
  if R.showv then vector(o, "fl velocity", c, { pt3(R.v) }, len, "\\fieldVelocityLabel") end
  if R.showf and V3.norm(F) > 0 and not R.hide then
    vector(o, "fl force", c, F, len, "\\fieldForceLabel")
  end
  return { flux = phi, voltage = U, current = I, force = F }
end

-- Stab auf zwei Schienen im homogenen Feld B senkrecht zur Ebene
function H.slidingrod(o, C, P, R)
  if P.dim ~= 2 then error("hhgym-fieldlines: \\fieldSlidingRod gibt es nur in 2D") end
  local x, y = pt3(R.p)
  local l, w, s = R.h, R.w, R.x
  -- Normale +z, Umlauf gegen den Uhrzeigersinn; Phi = B l s, U = -B l v
  local U = -R.B * l * R.speed
  local I = U / (R.res or 1)
  local F = R.B * I * l                    -- Kraft auf den Stab in x-Richtung
  if not o then return U, I, F end
  if R.name and R.name ~= "" then
    X.export(o, R.name, { flux = R.B * l * s, voltage = U, current = I, force = abs(F),
      ["force x"] = F, power = U * I })
  end
  local function c(a, b) return o:coord(x + a, y + b, 0) end
  o:add(0, "\\flpath{fl rail}{" .. c(w, -l / 2) .. "--" .. c(0, -l / 2) .. "--" .. c(0, -0.3 * l) .. "}")
  o:add(0, "\\flpath{fl rail}{" .. c(w, l / 2) .. "--" .. c(0, l / 2) .. "--" .. c(0, 0.3 * l) .. "}")
  o:add(0, "\\flpath{fl resistor}{" .. c(-0.09 * l, -0.3 * l) .. " rectangle " .. c(0.09 * l, 0.3 * l) .. "}")
  o:add(0, "\\flnode{fl vector label,anchor=east}{" .. c(-0.1 * l, 0) .. "}{\\fieldResistorLabel}")
  o:add(0.2, "\\flpath{" .. R.styleid .. "}{" .. c(s, -0.56 * l) .. "--" .. c(s, 0.56 * l) .. "}")
  if I ~= 0 and not R.hide then
    local d = (I > 0) and 1 or -1
    o:arrow("fl rail,fl current,fl induced current", x + s / 2, y - l / 2, 0, d, 0, 0, 0.02 * C.size)
    o:arrow("fl rail,fl current,fl induced current", x + s / 2, y + l / 2, 0, -d, 0, 0, 0.02 * C.size)
    o:add(0.3, "\\flnode{fl vector label,anchor=north}{" .. c(s / 2, -l / 2 - 0.02 * C.size) .. "}{\\fieldCurrentLabel}")
  end
  if R.showv and R.speed ~= 0 then
    vector(o, "fl velocity", { x + s, y + 0.15 * l, 0 }, { R.speed, 0, 0 }, R.len, "\\fieldVelocityLabel")
  end
  if R.showf and F ~= 0 and not R.hide then
    vector(o, "fl force", { x + s, y - 0.15 * l, 0 }, { F, 0, 0 }, R.len, "\\fieldForceLabel")
  end
end

X.vector = vector
end
