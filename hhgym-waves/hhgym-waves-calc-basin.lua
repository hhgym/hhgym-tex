-- hhgym-waves-calc-basin.lua -- Wellen in einem beliebigen Becken (Differenzenverfahren)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Loest u_tt + 2 s u_t = div(c^2 grad u) auf einem quadratischen Raster. Das ist die
-- Gleichung langer Wasserwellen mit c^2 = g h: Hindernisse und Waende werfen die Welle
-- ohne Phasensprung zurueck, bei abnehmender Tiefe wird sie kuerzer, langsamer und hoeher.
--
--   B.solve{ box={x1,x2,y1,y2}, lam=, c=, A=, sources={{x=,y=,A=,phi=},...} | plane={dir=,A=,phi=},
--            medium=f(x,y) (Verhaeltnis c^2/c0^2; <= 0: Land), solid=f(x,y) (Hindernis),
--            edges={links, rechts, unten, oben} ("open" oder "wall"), loss=, points= }
--     -> o.U(x,y) = re, im (ohne Zeitfaktor, exp(-iwt) wie in hhgym-waves-calc-waves), o.info
--   mit start=true (nur Quellen; pulse=true: kurzer Wellenzug): o.at(t) -> f(x,y)
--
-- Offene Raender: daempfender Saum ausserhalb des Beckens. Eine ebene Welle laeuft als
-- bekannte Bezugsloesung ein (eindimensional fuer das Tiefenprofil am unteren und oberen
-- Rand, mit den dort durchlaufenden Waenden); gerechnet wird nur die Abweichung davon.
-- Hindernisse und Tiefen am Rand setzen sich deshalb nach aussen unveraendert fort.
-- Die Rasterdispersion ist fuer eine mittlere Laufrichtung ausgeglichen.
local B = {}
local sin, cos, sqrt, abs, pi = math.sin, math.cos, math.sqrt, math.abs, math.pi
local floor, ceil, max, min, exp = math.floor, math.ceil, math.max, math.min, math.exp

-- komplexe Exponentialfunktion exp(i z) fuer z = a + i b
local function cis(a, b) local e = exp(-(b or 0)) return e * cos(a), e * sin(a) end

function B.solve(q)
  local x1, x2, y1, y2 = table.unpack(q.box)
  local lam, c0 = q.lam, q.c
  local k0, w = 2 * pi / lam, 2 * pi * c0 / lam
  local medium, solid = q.medium, q.solid
  local edges = q.edges or { "open", "open", "open", "open" }
  local rmin = 0.15       -- flacheres Wasser rechnet wie 15 % der Tiefe; dort bricht die Welle (Daempfung)
  local lo, hi = 1, 1
  if medium then
    for i = 0, 60 do for j = 0, 60 do
      local r = medium(x1 + (x2 - x1) * i / 60, y1 + (y2 - y1) * j / 60)
      if r > 0 then r = max(r, rmin) lo, hi = min(lo, r), max(hi, r) end
    end end
  end
  -- Raster: 12 Punkte je Wellenlaenge, im flachsten Wasser mindestens 7
  local h = min(lam / (q.points or 12), lam * sqrt(lo) / 7)
  local nx, ny = max(4, floor((x2 - x1) / h + 0.5)), max(4, floor((y2 - y1) / h + 0.5))
  h = max((x2 - x1) / nx, (y2 - y1) / ny)
  nx, ny = ceil((x2 - x1) / h - 1e-6), ceil((y2 - y1) / h - 1e-6)
  local pad = ceil(1.6 * lam * sqrt(hi) / h)
  local pl, pr = edges[1] == "open" and pad or 0, edges[2] == "open" and pad or 0
  local pb, pt = edges[3] == "open" and pad or 0, edges[4] == "open" and pad or 0
  local n, m = nx + pl + pr, ny + pb + pt
  if n * m > (q.limit or 250000) then
    return nil, "Becken zu gross fuer das Raster (" .. n .. " x " .. m .. " Punkte): Ausschnitt verkleinern"
  end
  local W = n + 2
  local ox, oy = (x1 + x2) / 2 - nx * h / 2 - (pl + 0.5) * h, (y1 + y2) / 2 - ny * h / 2 - (pb + 0.5) * h
  local function X(i) return ox + i * h end
  local function Y(j) return oy + j * h end

  -- Zeitschritt: durch 4 teilbare Zahl je Periode
  local nT = 4 * ceil(2 * pi / w * c0 * sqrt(hi) / (0.65 * h) / 4)
  local dt = 2 * pi / w / nT
  local wh2 = 4 * sin(w * dt / 2) ^ 2             -- mal dt^2
  local loss = q.loss or 0
  local lossim = 2 * dt * sin(w * dt)          -- mal Daempfung am Punkt
  local Lo = {}

  -- Beiwert c^2 dt^2/h^2 je Punkt (0 = Wand), Rasterdispersion bei 22,5 Grad ausgeglichen
  local c1, s1 = cos(pi / 8), sin(pi / 8)
  local a = {}
  local seen = {}
  local function coeff(r)
    if not seen[r] then
      local kh = k0 * h / sqrt(r) / 2
      seen[r] = wh2 / 4 / (sin(kh * c1) ^ 2 + sin(kh * s1) ^ 2)
    end
    return seen[r]
  end
  for j = 0, m + 1 do
    for i = 0, n + 1 do
      local v, s = 0, loss
      if i >= 1 and i <= n and j >= 1 and j <= m then
        local x, y = max(x1, min(x2, X(i))), max(y1, min(y2, Y(j)))
        if not (solid and solid(x, y)) then
          local r = medium and medium(x, y) or 1
          v = r > 0 and coeff(max(r, rmin)) or 0
          if r < rmin then s = s + 0.5 * w * (1 - max(r, 0) / rmin) end
        end
      end
      a[j * W + i], Lo[j * W + i] = v, s
    end
  end
  local function face(p, r) return a[p] > 0 and a[r] > 0 and (a[p] + a[r]) / 2 or 0 end
  local E, Nn = {}, {}
  for p = 0, (m + 1) * W - 1 do E[p] = face(p, p + 1); Nn[p] = face(p, p + W) end
  for p = (m + 1) * W, (m + 2) * W do E[p], Nn[p] = 0, 0 end

  -- Daempfung: Verlust im Becken und Saum
  local S1, S2 = {}, {}
  local smax = 11 * c0 * sqrt(hi) / (pad * h)
  local function depthin(i, j)
    local d = 0
    if pl > 0 then d = max(d, (pl + 0.5 - i) / pad) end
    if pr > 0 then d = max(d, (i - n + pr - 0.5) / pad) end
    if pb > 0 then d = max(d, (pb + 0.5 - j) / pad) end
    if pt > 0 then d = max(d, (j - m + pt - 0.5) / pad) end
    return d
  end
  -- Zeilenstuecke: gleichmaessiges Wasser (schnell) oder allgemein
  local parts = {}
  for j = 1, m do
    local cur
    for i = 1, n do
      local p = j * W + i
      if a[p] > 0 then
        local d = depthin(i, j)
        local s = (Lo[p] + smax * d * d * d) * dt
        local e = a[p]
        local fast = s == 0 and E[p] == e and E[p - 1] == e and Nn[p] == e and Nn[p - W] == e
        S1[p], S2[p] = (1 - s) / (1 + s), 1 / (1 + s)
        if cur and cur[2] == p - 1 and cur[3] == (fast and e) then cur[2] = p
        else cur = { p, p, fast and e }; parts[#parts + 1] = cur end
      else cur = nil end
    end
  end

  -- Bezugsloesung und Anregung F (komplex, schon mal dt^2)
  local Rr, Ri, F = {}, {}, {}
  local plane = q.plane
  if plane then
    local al = plane.dir or 0
    local ky = k0 * sin(al)
    local sy = 4 * sin(ky * h / 2) ^ 2
    local A0, ph = plane.A or 1, plane.phi or 0
    local function profile(j)
      -- tridiagonal, komplex: von rechts nach links eliminieren
      local row = j * W
      local function kx(e)             -- exp(i kx h) aus der Rasterdispersion
        local z = 1 - (wh2 / e - sy) / 2
        if z > 1 then return z - sqrt(z * z - 1), 0 end          -- klingt ab
        z = max(-1, z)
        return z, sqrt(1 - z * z)
      end
      local ur, ui = {}, {}
      local cr, ci = {}, {}            -- U_i = c_i U_{i-1} (rechts der Einstrahlung)
      for i = n, 1, -1 do
        local p = row + i
        local e, l = E[p], E[p - 1]
        local dr, di = wh2 - a[p] * sy - e - l, lossim * Lo[p]
        if i == n and pr > 0 and a[p] > 0 then
          local g, f = kx(a[p])
          dr, di = dr + a[p] * (g - 1), di + a[p] * f
        elseif i < n then dr, di = dr + e * cr[i + 1], di + e * ci[i + 1] end
        if a[p] == 0 then cr[i], ci[i] = 0, 0
        elseif i > 1 then
          local s = dr * dr + di * di
          if s < 1e-300 then s = 1e-300 end
          cr[i], ci[i] = -l * dr / s, l * di / s
        else
          -- links: U_0 = Ein_0 + (U_1 - Ein_1) exp(i kx h)
          local g, f = kx(a[p])
          dr, di = dr + a[p] * (g - 1), di + a[p] * f
          local th = math.atan(f, g)
          local p1 = th * (X(1) / h) + ph
          local e0r, e0i = cis(p1 - th)
          local e1r, e1i = cis(p1 + th)
          local br, bi = -a[p] * A0 * (e0r - e1r), -a[p] * A0 * (e0i - e1i)
          local s = dr * dr + di * di
          ur[1], ui[1] = (br * dr + bi * di) / s, (bi * dr - br * di) / s
        end
      end
      ur[1], ui[1] = ur[1] or 0, ui[1] or 0
      for i = 2, n do
        ur[i], ui[i] = cr[i] * ur[i - 1] - ci[i] * ui[i - 1], cr[i] * ui[i - 1] + ci[i] * ur[i - 1]
      end
      return ur, ui
    end
    local br, bi = profile(1)
    local tr, ti = profile(m)
    for j = 0, m + 1 do
      local g, f = cis(ky * Y(j))
      local pr_, pi_ = br, bi
      if j > (m + 1) / 2 then pr_, pi_ = tr, ti end
      for i = 0, n + 1 do
        local p = j * W + i
        if i >= 1 and i <= n then Rr[p], Ri[p] = pr_[i] * g - pi_[i] * f, pr_[i] * f + pi_[i] * g
        else Rr[p], Ri[p] = 0, 0 end
      end
    end
    -- Randwerte ausserhalb: links und rechts offen nach der Dispersion fortgesetzt
    for j = 1, m do
      for i = 1, n do
        local p = j * W + i
        if a[p] > 0 then
          local function lap(R, I)
            local e, l, o, u = E[p], E[p - 1], Nn[p], Nn[p - W]
            return e * (R[p + 1] - R[p]) + l * (R[p - 1] - R[p]) + o * (R[p + W] - R[p]) + u * (R[p - W] - R[p]) + wh2 * R[p] - lossim * Lo[p] * I[p]
          end
          -- am aeussersten offenen Rand erfuellt die Bezugsloesung die Gleichung
          local skip = (i == 1 and pl > 0) or (i == n and pr > 0) or (j == 1 and pb > 0) or (j == m and pt > 0)
          if not skip then
            local fr = lap(Rr, Ri)
            local fi
            do
              local e, l, o, u = E[p], E[p - 1], Nn[p], Nn[p - W]
              fi = e * (Ri[p + 1] - Ri[p]) + l * (Ri[p - 1] - Ri[p]) + o * (Ri[p + W] - Ri[p]) + u * (Ri[p - W] - Ri[p]) + wh2 * Ri[p] + lossim * Lo[p] * Rr[p]
            end
            if abs(fr) + abs(fi) > 1e-7 * A0 then F[#F + 1] = { p, fr, fi } end
          end
        end
      end
    end
  end
  -- Quellen: im Abstand einer Wellenlaenge Amplitude A; H0(kr) ~ sqrt(2/(pi kr)) exp(i(kr - pi/4))
  for _, s in ipairs(q.sources or {}) do
    local i, j = (s.x - ox) / h, (s.y - oy) / h
    local i0, j0 = floor(i), floor(j)
    local g = (s.A or 1) * 4 * pi                 -- 4/sqrt(2/(pi 2pi)) = 4 pi
    local ph = (s.phi or 0) - pi / 4              -- fern so wie A sin(k r - w t + phi)
    local L, sum = {}, 0
    for u = 0, 1 do for v = 0, 1 do
      local p = (j0 + v) * W + i0 + u
      local e = (u == 0 and 1 - (i - i0) or i - i0) * (v == 0 and 1 - (j - j0) or j - j0)
      if a[p] and a[p] > 0 and e > 0 then L[#L + 1] = { p, e } sum = sum + e end
    end end
    for _, l in ipairs(L) do
      local e = g * l[2] / sum * a[l[1]]          -- S dt^2/h^2 = 4 c^2 A/0.318 dt^2/h^2
      F[#F + 1] = { l[1], e * cos(ph), e * sin(ph) }
    end
  end

  -- Zeitschritte
  local u, v = {}, {}
  for p = 0, (m + 2) * W do u[p], v[p] = 0, 0 end
  local step, npart, nF = 0, #parts, #F
  local transient, pulse = q.start, q.pulse
  local function ramp(t)
    local z = t * w / (2 * pi)
    if pulse then return z < 2 and sin(pi * z / 2) ^ 2 or 0 end
    if transient then return min(1, 2 * z) end
    return z < 3 and sin(pi * z / 6) ^ 2 or 1
  end
  local function advance()
    for z = 1, npart do
      local part = parts[z]
      local p, r, e = part[1], part[2], part[3]
      local l, c = u[p - 1], u[p]
      if e then
        local k = 2 - 4 * e
        for i = p, r do
          local g = u[i + 1]
          v[i] = k * c + e * (l + g + u[i - W] + u[i + W]) - v[i]
          l, c = c, g
        end
      else
        for i = p, r do
          local g = u[i + 1]
          v[i] = S2[i] * (2 * c + E[i] * (g - c) + E[i - 1] * (l - c) + Nn[i] * (u[i + W] - c) + Nn[i - W] * (u[i - W] - c)) - S1[i] * v[i]
          l, c = c, g
        end
      end
    end
    local t = step * dt
    local g = ramp(t)
    if g ~= 0 then
      local cs, sn = g * cos(w * t), g * sin(w * t)
      for i = 1, nF do
        local f = F[i]
        v[f[1]] = v[f[1]] + S2[f[1]] * (f[3] * cs - f[2] * sn)
      end
    end
    u, v = v, u
    step = step + 1
  end

  -- Interpolation (kubisch, am Rand linear); Wandpunkte neben Wasser bekommen Nachbarwerte
  local wallring = {}
  do
    local done = {}
    for ring = 1, 2 do
      local new = {}
      for j = 0, m + 1 do for i = 0, n + 1 do
        local p = j * W + i
        if a[p] == 0 and not done[p] then
          local L = {}
          for dj = -1, 1 do for di = -1, 1 do
            local r = p + dj * W + di
            if i + di >= 0 and i + di <= n + 1 and j + dj >= 0 and j + dj <= m + 1 and (a[r] > 0 or done[r]) then L[#L + 1] = r end
          end end
          if #L > 0 then new[#new + 1] = { p, L } end
        end
      end end
      for _, e in ipairs(new) do done[e[1]] = true wallring[#wallring + 1] = e end
    end
  end
  local function fill(G)
    for _, e in ipairs(wallring) do
      local s = 0
      for _, r in ipairs(e[2]) do s = s + G[r] end
      G[e[1]] = s / #e[2]
    end
    return G
  end
  local function weights(z)
    local z2, z3 = z * z, z * z * z
    return (-z + 2 * z2 - z3) / 2, (2 - 5 * z2 + 3 * z3) / 2, (z + 4 * z2 - 3 * z3) / 2, (z3 - z2) / 2
  end
  local function interp(G, x, y)
    local i, j = (x - ox) / h, (y - oy) / h
    i, j = max(0, min(n + 0.999, i)), max(0, min(m + 0.999, j))
    local i0, j0 = floor(i), floor(j)
    local fx, fy = i - i0, j - j0
    local p = j0 * W + i0
    if i0 >= 1 and i0 < n and j0 >= 1 and j0 < m then
      local a1, a2, a3, a4 = weights(fx)
      local b1, b2, b3, b4 = weights(fy)
      local function row(r) return a1 * G[r - 1] + a2 * G[r] + a3 * G[r + 1] + a4 * G[r + 2] end
      return b1 * row(p - W) + b2 * row(p) + b3 * row(p + W) + b4 * row(p + 2 * W)
    end
    return (1 - fy) * ((1 - fx) * G[p] + fx * G[p + 1]) + fy * ((1 - fx) * G[p + W] + fx * G[p + W + 1])
  end

  local o = { info = { nx = n, ny = m, h = h, dt = dt, perperiod = nT } }
  local function dry(x, y)
    return solid and solid(x, y) or medium and medium(x, y) <= 0
  end
  if transient then
    local prev = {}
    function o.at(t)
      t = max(0, t)
      if step > 0 and t < (step - 1) * dt then
        for p = 0, (m + 2) * W do u[p], v[p] = 0, 0 end
        step = 0
      end
      while step * dt < t do advance() end
      local z = step == 0 and 0 or step - t / dt     -- u bei step, v einen Schritt frueher
      local G = {}
      for p = 0, (m + 2) * W do G[p] = u[p] + z * (v[p] - u[p]) end
      fill(G)
      return function(x, y) if dry(x, y) then return 0 end return interp(G, x, y) end
    end
    return o
  end

  local Ur, Ui = {}, {}
  local closed = pl + pr + pb + pt == 0
  local cross = (n + m) * h / (c0 * lo ^ 0.25) * w / (2 * pi)      -- Laufzeit in Perioden
  local least, most = ceil(3 + 0.7 * cross), q.periods or ceil(20 + 6 * cross + (closed and 60 or 0))
  most = max(least + 1, min(most, floor(1.2e8 / (n * m * nT))))
  local last
  local change = 1
  local snap
  for period = 1, nF == 0 and 0 or most do
    snap = {}
    for z = 0, 3 do
      local G = {}
      if period >= least then for p = 0, (m + 2) * W do G[p] = u[p] end end
      snap[z] = G
      for _ = 1, nT / 4 do advance() end
    end
    if period >= least then
      local s, d = 1e-12 , 0
      for p = 0, (m + 2) * W do
        if a[p] and a[p] > 0 then
          local g = snap[0][p]
          s = s + g * g
          if last then d = d + (g - last[p]) ^ 2 end
        end
      end
      if plane then s = s + n * m * (plane.A or 1) ^ 2 * 0.1 end
      change = last and sqrt(d / s) or 1
      last = snap[0]
      if change < 0.004 then o.info.periods = period break end
    end
  end
  if nF == 0 then snap = { [0] = u, u, u, u } end      -- die Bezugsloesung gilt ueberall
  o.info.periods, o.info.change = nF == 0 and 0 or o.info.periods or most, nF == 0 and 0 or change
  for p = 0, (m + 2) * W do
    -- u = Im U cos wt - Re U sin wt; halbe Periode dagegen: ohne Gleichanteil
    Ui[p] = (snap[0][p] - snap[2][p]) / 2 + (Ri[p] or 0)
    Ur[p] = (snap[3][p] - snap[1][p]) / 2 + (Rr[p] or 0)
    if a[p] == 0 then Ur[p], Ui[p] = 0, 0 end
  end
  fill(Ur) fill(Ui)
  function o.U(x, y)
    if dry(x, y) then return 0, 0 end
    return interp(Ur, x, y), interp(Ui, x, y)
  end
  return o
end

return B
