-- hhgym-sets-calc-spheres.lua -- Koerper aus Kugeln: Schnitt, Vereinigung, Differenz im Bild
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local B = require('hhgym-sets-calc-spheres')
--   P, r = B.layout(n, radius, abstand)     1 bis 4 gleiche Kugeln (4: Tetraeder), Mitte im Ursprung
--   Alle folgenden Angaben in Bildkoordinaten {x, y, z}, z zum Betrachter:
--   W = B.world(P, r, koerper, schnitt)
--        koerper = { {f = {[code] = true}, shift = {x,y,z}}, .. }  Bit i-1 von code: in Kugel i
--        schnitt = {n = {x,y,z}, d = zahl}: es bleibt n*p <= d (n[3] >= 0)
--   W:hit(x, y) -> z, koerper, flaeche, normale, code   erste Flaeche von vorn; flaeche = 0:
--                                      Schnittebene, i: Kugel i, -i: Kugel i von innen gesehen
--   W:edges(joined) -> sichtbare Kanten {kind="edge"|"outline"|"cut", P=, dP=, a=, b=}
--                                      (P(t), dP(t): ebene Kurve, Winkel a bis b); joined = true:
--                                      keine Linien zwischen Teilen in der Schnittflaeche
--   W:circles() -> Umriss- und Schnittkreise der ganzen Kugeln {.., hidden = verdeckt}
--   B.cells(P, r, N) -> {[code] = {anteil=, x, y, z}}   Volumen und Schwerpunkt (Raster)
--   B.section(P, r, achse, wert) -> {{x, y, radius | nil}, ..}   ebener Schnitt
local B = {}
local sqrt, abs, min, max, pi = math.sqrt, math.abs, math.min, math.max, math.pi
local sin, cos, huge = math.sin, math.cos, math.huge

function B.layout(n, r, d)
  local P, R = {}, {}
  if n == 1 then P = { { 0, 0, 0 } }
  elseif n == 2 then P = { { 0, -d / 2, 0 }, { 0, d / 2, 0 } }
  else
    local q, h = d / sqrt(3), n > 3 and d * sqrt(2 / 3) or 0
    for i = 0, 2 do
      local a = pi * (7 / 6 + 2 * i / 3)
      P[i + 1] = { -q * sin(a), q * cos(a), -h / 4 }      -- A links vorn, B rechts vorn, C hinten
    end
    if n > 3 then P[4] = { 0, 0, 3 * h / 4 } end
  end
  for i = 1, n do R[i] = r end
  return P, R
end

local W = {}
W.__index = W
function B.world(P, r, bodies, cut)
  local w = setmetatable({ P = P, r = r, n = #P, bodies = bodies, cut = cut }, W)
  for _, b in ipairs(bodies) do
    b.shift = b.shift or { 0, 0, 0 }
    -- Rechteck, in dem der Koerper liegt: Vereinigung ueber die Codes
    local B4 = { huge, huge, -huge, -huge }
    for c, v in pairs(b.f) do
      if v and c > 0 then
        local e = { -huge, -huge, huge, huge }
        for i = 1, w.n do
          if c >> (i - 1) & 1 == 1 then
            e[1], e[2] = max(e[1], P[i][1] - r[i]), max(e[2], P[i][2] - r[i])
            e[3], e[4] = min(e[3], P[i][1] + r[i]), min(e[4], P[i][2] + r[i])
          end
        end
        B4[1], B4[2] = min(B4[1], e[1]), min(B4[2], e[2])
        B4[3], B4[4] = max(B4[3], e[3]), max(B4[4], e[4])
      end
    end
    local s = b.shift
    b.box = { B4[1] + s[1], B4[2] + s[2], B4[3] + s[1], B4[4] + s[2] }
  end
  return w
end

-- erste Flaeche eines Koerpers auf dem Sehstrahl durch (x, y), ohne Verschiebung
local ez, es = {}, {}
local function first(w, f, x, y)
  local P, r, m = w.P, w.r, 0
  for i = 1, w.n do
    local p = P[i]
    local dx, dy = x - p[1], y - p[2]
    local q = r[i] * r[i] - dx * dx - dy * dy
    if q > 0 then
      q = sqrt(q)
      for k = 1, 2 do
        local z = k == 1 and p[3] + q or p[3] - q
        local j = m
        while j > 0 and ez[j] < z do ez[j + 1], es[j + 1] = ez[j], es[j]; j = j - 1 end
        ez[j + 1], es[j + 1] = z, k == 1 and i or -i
        m = m + 1
      end
    end
  end
  if m == 0 then return end
  local c, j = 0, 1
  local cut = w.cut
  if cut then
    local a = cut.n
    local rest = cut.d - a[1] * x - a[2] * y
    if a[3] < 1e-6 then if rest < 0 then return end
    else
      local z = rest / a[3]
      while j <= m and ez[j] >= z do local s = es[j]; c = c ~ (1 << (abs(s) - 1)); j = j + 1 end
      if f[c] then return z, 0, c end
    end
  end
  for k = j, m do
    local s = es[k]
    c = c ~ (1 << (abs(s) - 1))
    if f[c] then return ez[k], s, c end
  end
end
function W:hit(x, y)
  local bz, bk, bs, bc = -huge, nil, nil, nil
  for k, b in ipairs(self.bodies) do
    local e = b.box
    if x > e[1] and x < e[3] and y > e[2] and y < e[4] then
      local s = b.shift
      local z, i, c = first(self, b.f, x - s[1], y - s[2])
      if z and z + s[3] > bz then bz, bk, bs, bc = z + s[3], k, i, c end
    end
  end
  if not bk then return end
  local nx, ny, nz
  if bs == 0 then nx, ny, nz = table.unpack(self.cut.n)
  else
    local i, s = abs(bs), self.bodies[bk].shift
    local p, q = self.P[i], (bs > 0 and 1 or -1) / self.r[i]
    nx, ny, nz = q * (x - s[1] - p[1]), q * (y - s[2] - p[2]), q * (bz - s[3] - p[3])
  end
  return bz, bk, bs, bc, nx, ny, nz
end

local function code(w, x, y, z, i, j)      -- ohne die Kugeln i und j
  local c = 0
  for k = 1, w.n do
    if k ~= i and k ~= j then
      local p = w.P[k]
      if (x - p[1]) ^ 2 + (y - p[2]) ^ 2 + (z - p[3]) ^ 2 < w.r[k] ^ 2 then c = c | (1 << (k - 1)) end
    end
  end
  return c
end
-- Kreis um m mit Radius rho senkrecht zu a (Einheitsvektor)
local function circle(m, rho, a)
  local h = abs(a[3]) < 0.9 and { 0, 0, 1 } or { 1, 0, 0 }
  local u = { a[2] * h[3] - a[3] * h[2], a[3] * h[1] - a[1] * h[3], a[1] * h[2] - a[2] * h[1] }
  local l = sqrt(u[1] ^ 2 + u[2] ^ 2 + u[3] ^ 2)
  for k = 1, 3 do u[k] = u[k] / l * rho end
  local v = { a[2] * u[3] - a[3] * u[2], a[3] * u[1] - a[1] * u[3], a[1] * u[2] - a[2] * u[1] }
  return function(t)
    local c, s = cos(t), sin(t)
    return m[1] + c * u[1] + s * v[1], m[2] + c * u[2] + s * v[2], m[3] + c * u[3] + s * v[3]
  end, function(t)
    local c, s = cos(t), sin(t)
    return c * v[1] - s * u[1], c * v[2] - s * u[2]
  end
end
local function pair(w, i, j)
  local p, q = w.P[i], w.P[j]
  local a = { q[1] - p[1], q[2] - p[2], q[3] - p[3] }
  local d = sqrt(a[1] ^ 2 + a[2] ^ 2 + a[3] ^ 2)
  if d < 1e-9 then return end
  for k = 1, 3 do a[k] = a[k] / d end
  local t = (d * d + w.r[i] ^ 2 - w.r[j] ^ 2) / (2 * d)
  local rho = w.r[i] ^ 2 - t * t
  if rho <= 1e-9 then return end
  return circle({ p[1] + t * a[1], p[2] + t * a[2], p[3] + t * a[3] }, sqrt(rho), a)
end
local function planar(w, i)
  local a, p = w.cut.n, w.P[i]
  local t = w.cut.d - a[1] * p[1] - a[2] * p[2] - a[3] * p[3]
  local rho = w.r[i] ^ 2 - t * t
  if rho <= 1e-9 then return end
  return circle({ p[1] + t * a[1], p[2] + t * a[2], p[3] + t * a[3] }, sqrt(rho), a)
end
-- Winkelbereiche, in denen test(t) denselben Wert hat
local function ranges(test, N)
  N = N or 180
  local L, at, val = {}, {}, {}
  for k = 0, N do val[k] = test(2 * pi * k / N) end
  for k = 1, N do
    if val[k] ~= val[k - 1] then
      local a, b = 2 * pi * (k - 1) / N, 2 * pi * k / N
      for _ = 1, 24 do
        local m = (a + b) / 2
        if test(m) == val[k - 1] then a = m else b = m end
      end
      at[#at + 1] = { (a + b) / 2, val[k] }
    end
  end
  if #at == 0 then return { { 0, 2 * pi, val[0] } } end
  for k, e in ipairs(at) do
    local nxt = at[k + 1]
    L[k] = { e[1], nxt and nxt[1] or at[1][1] + 2 * pi, e[2] }
  end
  return L
end

function W:edges(joined)
  local out = {}
  local eps = 0.004 * max(table.unpack(self.r))
  local function add(kind, k, P, dP, test)
    local s = self.bodies[k].shift
    for _, g in ipairs(ranges(test)) do
      if g[3] and g[2] - g[1] > 0.004 then
        out[#out + 1] = { kind = kind, body = k, a = g[1], b = g[2],
          P = function(t) local x, y = P(t) return x + s[1], y + s[2] end, dP = dP }
      end
    end
  end
  local cut = self.cut
  local function kept(x, y, z, tol) return not cut or cut.n[1] * x + cut.n[2] * y + cut.n[3] * z <= cut.d + (tol or 0) end
  for k, b in ipairs(self.bodies) do
    local f, s = b.f, b.shift
    local function free(x, y, z) local h = self:hit(x + s[1], y + s[2]) return not h or h <= z + s[3] + eps end
    for i = 1, self.n do
      local bi = 1 << (i - 1)
      -- Kanten zwischen zwei Kugeln
      for j = i + 1, self.n do
        local P, dP = pair(self, i, j)
        if P then
          local bj = 1 << (j - 1)
          add("edge", k, P, dP, function(t)
            local x, y, z = P(t)
            if not kept(x, y, z) then return false end
            local c = code(self, x, y, z, i, j)
            local o, a, d, e = f[c] or false, f[c | bi] or false, f[c | bj] or false, f[c | bi | bj] or false
            -- glatt, wenn nur eine der Kugeln zaehlt
            if o == a and d == e or o == d and a == e then return false end
            return free(x, y, z)
          end)
        end
      end
      -- Umriss
      local p = self.P[i]
      local P, dP = circle(p, self.r[i], { 0, 0, 1 })
      add("outline", k, P, dP, function(t)
        local x, y, z = P(t)
        if not kept(x, y, z) then return false end
        local c = code(self, x, y, z, i)
        if not f[c | bi] or f[c] then return false end
        local q = 1 + 0.002
        local h = self:hit(p[1] + q * (x - p[1]) + s[1], p[2] + q * (y - p[2]) + s[2])
        return not h or h < z + s[3]
      end)
      -- Rand der Schnittflaeche, auch zwischen zwei Teilen
      if cut then
        P, dP = planar(self, i)
        if P then
          add("cut", k, P, dP, function(t)
            local x, y, z = P(t)
            local c = code(self, x, y, z, i)
            local o, a = f[c] or false, f[c | bi] or false
            return (o or a) and not (joined and o == a) and free(x, y, z) or false
          end)
        end
      end
    end
  end
  return out
end

-- Linien der ganzen Kugeln; hidden = hinter einer Kugel, blocked = hinter einem Koerper
function W:circles()
  local out, all = {}, {}
  for c = 1, (1 << self.n) - 1 do all[c] = true end
  local whole = B.world(self.P, self.r, { { f = all } })
  local eps = 0.004 * max(table.unpack(self.r))
  local function add(kind, P, dP)
    local L = ranges(function(t)
      local x, y, z = P(t)
      local h = self:hit(x, y)
      if h and h > z + eps then return "blocked" end
      if kind == "outline" then return "front" end
      h = whole:hit(x, y)
      return h and h > z + eps and "hidden" or "front"
    end)
    for _, g in ipairs(L) do
      if g[3] ~= "blocked" and g[2] - g[1] > 0.004 then out[#out + 1] = { kind = kind, P = P, dP = dP, a = g[1], b = g[2], hidden = g[3] == "hidden" } end
    end
  end
  for i = 1, self.n do
    add("outline", circle(self.P[i], self.r[i], { 0, 0, 1 }))
    for j = i + 1, self.n do
      local P, dP = pair(self, i, j)
      if P then add("edge", P, dP) end
    end
  end
  return out
end

function B.cells(P, r, N)
  N = N or 60
  local a, b = { huge, huge, huge }, { -huge, -huge, -huge }
  for i, p in ipairs(P) do for k = 1, 3 do a[k], b[k] = min(a[k], p[k] - r[i]), max(b[k], p[k] + r[i]) end end
  local C, n = {}, #P
  local hx, hy, hz = (b[1] - a[1]) / N, (b[2] - a[2]) / N, (b[3] - a[3]) / N
  for u = 1, N do
    local x = a[1] + (u - 0.5) * hx
    for v = 1, N do
      local y = a[2] + (v - 0.5) * hy
      for w = 1, N do
        local z = a[3] + (w - 0.5) * hz
        local c = 0
        for i = 1, n do
          local p = P[i]
          if (x - p[1]) * (x - p[1]) + (y - p[2]) * (y - p[2]) + (z - p[3]) * (z - p[3]) < r[i] * r[i] then c = c | (1 << (i - 1)) end
        end
        if c > 0 then
          local e = C[c]
          if not e then e = { volume = 0, 0, 0, 0 }; C[c] = e end
          e.volume = e.volume + 1
          e[1], e[2], e[3] = e[1] + x, e[2] + y, e[3] + z
        end
      end
    end
  end
  for _, e in pairs(C) do
    for k = 1, 3 do e[k] = e[k] / e.volume end
    e.volume = e.volume * hx * hy * hz
  end
  return C
end

-- Schnitt mit x, y oder z = wert; Bildachsen (y,z), (x,z) oder (y,-x):
-- gesehen aus Richtung x, -y bzw. von oben mit y nach rechts, wie im raeumlichen Bild
function B.section(P, r, axis, value)
  local k = ({ x = 1, y = 2, z = 3 })[axis]
  local a, b, s = k == 2 and 1 or 2, k == 3 and 1 or 3, k == 3 and -1 or 1
  local L = {}
  for i, p in ipairs(P) do
    local q = r[i] ^ 2 - (p[k] - value) ^ 2
    L[i] = { p[a], s * p[b], q > 1e-9 and sqrt(q) or nil }
  end
  return L
end

return B
