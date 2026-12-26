-- hhgym-descriptive.lua -- Darstellende Geometrie mit TikZ (Lua-Kern)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Mehrtafelprojektion mit Seitenrissen, Axonometrie, schiefe
-- Parallelprojektion, Zentralprojektion, kotierte Projektion (Dach-
-- ausmittlung, Gelaendeschnitt), Schatten.  Exakte Sichtbarkeit der Kanten
-- (Zerlegung an allen Bildschnittpunkten), Flaechen nach Tiefe geordnet.
-- Die TeX-Seite (hhgym-descriptive.sty) reicht Optionen als Zeichenketten
-- durch; dieses Modul schreibt fertigen TikZ-Code.

local DG = {version = '0.2'}
-- Erweiterungspunkte der Bibliotheken (hhgym-descriptive-<name>.lua)
DG.kinds = {}       -- Objektart -> function(sc, oo, args, st): beim Aufbau der Szene
DG.solidkinds = {}  -- Koerperart -> function(sc, o): Koerper
DG.viewhooks = {}   -- function(sc, view, out, pre): nach dem Zeichnen jeder Ansicht
DG.segmenthooks = {} -- function(sc, view) -> zusaetzliche Strecken einer Ansicht
DG.backhooks = {}   -- function(sc, view, out): vor den Koerpern
DG.posthooks = {}   -- function(sc, out, pre): nach allen Ansichten
DG.valuehooks = {}  -- Groesse -> function(sc, args, P, L)
DG.files = {"hhgym-base-place.lua", 'hhgym-descriptive.lua'}
local sqrt, abs, floor, cos, sin, atan, pi = math.sqrt, math.abs, math.floor, math.cos, math.sin, math.atan, math.pi
local min, max = math.min, math.max
local unpack = table.unpack or unpack
local function atan2(y, x) return math.atan(y, x) end

DG.points = {}      -- benannte Punkte der letzten Szene
DG.values = {}      -- Werte der letzten Szene
DG.solutions = false
DG.lang = 'de'

local warn = require("hhgym-base").warner("hhgym-descriptive", "warning")
DG.warn = warn

----------------------------------------------------------------------------
-- Vektoren (Tabellen {x,y,z} bzw. {x,y})
----------------------------------------------------------------------------
local Vec = require("hhgym-base-vec")
local View = require("hhgym-base-view")
local vadd, vsub, vmul, vdot, vcross, vnorm = Vec.add, Vec.sub, Vec.scale, Vec.dot, Vec.cross, Vec.norm
local vunit, vcopy, vlerp, newell, centroid3 = Vec.unit0, Vec.copy, Vec.lerp, Vec.newell, Vec.centroid
DG.vec = {add = vadd, sub = vsub, mul = vmul, dot = vdot, cross = vcross, norm = vnorm, unit = vunit}

-- 2D
local function cross2(ax, ay, bx, by) return ax * by - ay * bx end
local function area2(P)
  local s = 0
  for i = 1, #P do
    local a, b = P[i], P[i % #P + 1]
    s = s + a[1] * b[2] - a[2] * b[1]
  end
  return s / 2
end
local function inpoly(x, y, P)
  local inside = false
  local n = #P
  local j = n
  for i = 1, n do
    local xi, yi, xj, yj = P[i][1], P[i][2], P[j][1], P[j][2]
    if ((yi > y) ~= (yj > y)) and (x < (xj - xi) * (y - yi) / (yj - yi) + xi) then
      inside = not inside
    end
    j = i
  end
  return inside
end
-- Abstand Punkt-Rand eines Polygons
local function edgedist(x, y, P)
  local d = math.huge
  for i = 1, #P do
    local a, b = P[i], P[i % #P + 1]
    local ex, ey = b[1] - a[1], b[2] - a[2]
    local L2 = ex * ex + ey * ey
    local t = 0
    if L2 > 0 then t = max(0, min(1, ((x - a[1]) * ex + (y - a[2]) * ey) / L2)) end
    local dx, dy = a[1] + t * ex - x, a[2] + t * ey - y
    d = min(d, dx * dx + dy * dy)
  end
  return sqrt(d)
end
-- konvexes Polygon P an konvexem Polygon C abschneiden (beide beliebig orientiert)
local function clipconvex(P, C)
  local orient = area2(C) >= 0 and 1 or -1
  local out = P
  for i = 1, #C do
    if #out == 0 then break end
    local a, b = C[i], C[i % #C + 1]
    local function side(p) return orient * cross2(b[1] - a[1], b[2] - a[2], p[1] - a[1], p[2] - a[2]) end
    local inp = out
    out = {}
    for j = 1, #inp do
      local p, q = inp[j], inp[j % #inp + 1]
      local sp, sq = side(p), side(q)
      if sp >= 0 then out[#out + 1] = p end
      if (sp >= 0) ~= (sq >= 0) then
        local t = sp / (sp - sq)
        local r = {}
        for k = 1, #p do r[k] = p[k] + t * (q[k] - p[k]) end
        out[#out + 1] = r
      end
    end
  end
  return out
end
-- Polygon (3D) an Halbraum n.p >= c abschneiden
local function clipplane(P, n, c)
  local out = {}
  for j = 1, #P do
    local p, q = P[j], P[j % #P + 1]
    local sp, sq = vdot(n, p) - c, vdot(n, q) - c
    if sp >= 0 then out[#out + 1] = p end
    if (sp >= 0) ~= (sq >= 0) then out[#out + 1] = vlerp(p, q, sp / (sp - sq)) end
  end
  return out
end

-- Ohrenschneiden: Polygon (2D-Koordinaten L) -> Dreiecke (Indizes)
local function triangulate(L)
  local n = #L
  local idx = {}
  local s = area2(L) >= 0 and 1 or -1
  for i = 1, n do idx[i] = i end
  local tris = {}
  local guard = 0
  while #idx > 3 and guard < 10000 do
    guard = guard + 1
    local found = false
    for k = 1, #idx do
      local i0, i1, i2 = idx[(k - 2) % #idx + 1], idx[k], idx[k % #idx + 1]
      local a, b, c = L[i0], L[i1], L[i2]
      local cr = s * cross2(b[1] - a[1], b[2] - a[2], c[1] - b[1], c[2] - b[2])
      if cr > 1e-12 then
        local ok = true
        for _, j in ipairs(idx) do
          if j ~= i0 and j ~= i1 and j ~= i2 then
            local p = L[j]
            local d1 = s * cross2(b[1] - a[1], b[2] - a[2], p[1] - a[1], p[2] - a[2])
            local d2 = s * cross2(c[1] - b[1], c[2] - b[2], p[1] - b[1], p[2] - b[2])
            local d3 = s * cross2(a[1] - c[1], a[2] - c[2], p[1] - c[1], p[2] - c[2])
            if d1 >= -1e-12 and d2 >= -1e-12 and d3 >= -1e-12 then ok = false; break end
          end
        end
        if ok then
          tris[#tris + 1] = {i0, i1, i2}
          table.remove(idx, k)
          found = true
          break
        end
      end
    end
    if not found then break end
  end
  if #idx == 3 then tris[#tris + 1] = {idx[1], idx[2], idx[3]} end
  return tris
end
local function isconvex2(L)
  local s = 0
  for i = 1, #L do
    local a, b, c = L[i], L[i % #L + 1], L[(i + 1) % #L + 1]
    local cr = cross2(b[1] - a[1], b[2] - a[2], c[1] - b[1], c[2] - b[2])
    if abs(cr) > 1e-12 then
      if s == 0 then s = cr > 0 and 1 or -1
      elseif (cr > 0 and 1 or -1) ~= s then return false end
    end
  end
  return true
end
-- Koordinaten eines ebenen 3D-Polygons in seiner Ebene
local function planecoords(P, N)
  local ax = {abs(N[1]), abs(N[2]), abs(N[3])}
  local i, j
  if ax[3] >= ax[1] and ax[3] >= ax[2] then i, j = 1, 2
  elseif ax[1] >= ax[2] then i, j = 2, 3 else i, j = 3, 1 end
  local L = {}
  for k, p in ipairs(P) do L[k] = {p[i], p[j]} end
  return L, i, j
end

----------------------------------------------------------------------------
-- Zeichenketten, Schluessel, Zahlen
----------------------------------------------------------------------------
local K = require("hhgym-base")
local Pl = require("hhgym-base-place")
local trim, splittop, stripbraces = K.trim, K.splittop, K.stripbraces
DG.stripbraces = stripbraces
local function normkey(k) return (trim(k):gsub("%s+", " ")) end
local function parsekeys(s, o)
  o = o or {}
  o.__order = o.__order or {}
  for _, item in ipairs(splittop(s or "", ',')) do
    item = trim(item)
    if item ~= "" then
      local depth, eq = 0, nil
      for i = 1, #item do
        local c = item:sub(i, i)
        if c == '{' or c == '(' then depth = depth + 1
        elseif c == '}' or c == ')' then depth = depth - 1
        elseif c == '=' and depth == 0 then eq = i; break end
      end
      local k, v
      if eq then k, v = normkey(item:sub(1, eq - 1)), stripbraces(item:sub(eq + 1))
      else k, v = normkey(stripbraces(item)), true end
      o[k] = v
      o.__order[#o.__order + 1] = k
    end
  end
  return o
end
DG.parsekeys = parsekeys

-- Ausdruecke: Winkelfunktionen in Grad wie in allen hhgym-Paketen (rad/deg rechnen um)
local mathenv = setmetatable(K.mathenv("deg"), { __index = math })

local function num(v, default)
  if v == nil or v == true then return default end
  local r = K.eval(v, mathenv)
  if r then return r end
  warn("cannot read number '" .. tostring(v) .. "'")
  return default
end
DG.num = num
local function bool(v, default)
  if v == nil then return default end
  if v == true then return true end
  v = trim(tostring(v))
  if v == "true" or v == "yes" or v == "on" or v == "1" then return true end
  if v == "false" or v == "no" or v == "off" or v == "0" or v == "none" then return false end
  return default
end
local function numlist(s)
  local L = {}
  if s == nil or s == true then return L end
  s = stripbraces(s)
  s = s:gsub("^%(", ""):gsub("%)$", "")
  for _, x in ipairs(splittop(s, ',')) do
    if trim(x) ~= "" then L[#L + 1] = num(x, 0) end
  end
  return L
end
local function namelist(s)
  local L = {}
  if s == nil or s == true then return L end
  for _, x in ipairs(splittop(stripbraces(s), ',')) do
    x = trim(x)
    if x ~= "" then L[#L + 1] = x end
  end
  return L
end
local fmt = K.fmt
DG.fmt = fmt

-- Punktlisten: "(1,2) (3,4)" oder "1,2; 3,4" oder "{1,2},{3,4}"
local function groups(s)
  s = stripbraces(s or "")
  local G = {}
  if s:find("%(") then
    for g in s:gmatch("%b()") do G[#G + 1] = g:sub(2, -2) end
  elseif s:find(";") then
    for _, g in ipairs(splittop(s, ';')) do if trim(g) ~= "" then G[#G + 1] = g end end
  else
    for _, g in ipairs(splittop(s, ',')) do
      g = trim(g)
      if g ~= "" then G[#G + 1] = stripbraces(g) end
    end
  end
  return G
end

----------------------------------------------------------------------------
-- Szene
----------------------------------------------------------------------------
local Scene = {}
Scene.__index = Scene
DG.Scene = Scene

function DG.begin_scene(opts)
  local sc = setmetatable({rawopts = opts or "", objs = {}}, Scene)
  DG.scene = sc
  return sc
end
function Scene:add(kind, opts, ...)
  self.objs[#self.objs + 1] = {kind = kind, opts = opts or "", args = {...}}
end

-- Punkt aus Name oder Koordinaten
function Scene:point(s)
  s = stripbraces(s)
  local q = s:gsub("^%((.*)%)$", "%1")
  q = trim(q)
  if self.pts and self.pts[q] then return vcopy(self.pts[q]) end
  -- Summe: A+(1,2,3)
  local a, b = q:match("^([%w'_]+)%s*%+%s*(%b())$")
  if a and self.pts[a] then
    local d = self:point(b)
    return vadd(self.pts[a], d)
  end
  -- Mittelpunkt mid(A,B)
  local m1, m2 = q:match("^mid%s*%(%s*([^,]+)%s*,%s*([^,]+)%s*%)$")
  if m1 then return vlerp(self:point(m1), self:point(m2), 0.5) end
  local L = {}
  for _, x in ipairs(splittop(q, ',')) do L[#L + 1] = num(x, 0) end
  if #L == 1 and not tonumber(q) then warn("unknown point '" .. q .. "'") end
  return {L[1] or 0, L[2] or 0, L[3] or 0}
end
function Scene:point2(s)
  local p = self:point(s)
  return {p[1], p[2]}
end

----------------------------------------------------------------------------
-- Koerperbau
----------------------------------------------------------------------------
-- Koerper: {V={{x,y,z}}, F={{i,j,k,..}}, group={[f]=g}}
local function regpoly(n, r, phase)
  local L = {}
  phase = phase or 0
  for i = 0, n - 1 do
    local a = phase + 2 * pi * i / n
    L[#L + 1] = {r * cos(a), r * sin(a)}
  end
  return L
end
local function prism(base, h, shift, topscale, smooth)
  if area2(base) < 0 then
    local R = {}
    for i = #base, 1, -1 do R[#R + 1] = base[i] end
    base = R
  end
  local n = #base
  local S = {V = {}, F = {}, group = {}}
  shift = shift or {0, 0}
  topscale = topscale or 1
  local cx, cy = 0, 0
  for _, p in ipairs(base) do cx = cx + p[1] / n; cy = cy + p[2] / n end
  for i, p in ipairs(base) do S.V[i] = {p[1], p[2], 0} end
  for i, p in ipairs(base) do
    S.V[n + i] = {cx + topscale * (p[1] - cx) + shift[1], cy + topscale * (p[2] - cy) + shift[2], h}
  end
  local bottom, top = {}, {}
  for i = n, 1, -1 do bottom[#bottom + 1] = i end
  for i = 1, n do top[i] = n + i end
  S.F[#S.F + 1] = bottom
  S.F[#S.F + 1] = top
  for i = 1, n do
    local j = i % n + 1
    S.F[#S.F + 1] = {i, j, n + j, n + i}
    if smooth then S.group[#S.F] = 1 end
  end
  S.lateral = {}
  for i = 1, n do S.lateral[i] = 2 + i end
  return S
end
local function pyramid(base, h, apex, smooth)
  if area2(base) < 0 then
    local R = {}
    for i = #base, 1, -1 do R[#R + 1] = base[i] end
    base = R
  end
  local n = #base
  local S = {V = {}, F = {}, group = {}}
  local cx, cy = 0, 0
  for _, p in ipairs(base) do cx = cx + p[1] / n; cy = cy + p[2] / n end
  for i, p in ipairs(base) do S.V[i] = {p[1], p[2], 0} end
  apex = apex or {cx, cy}
  S.V[n + 1] = {apex[1], apex[2], h}
  local bottom = {}
  for i = n, 1, -1 do bottom[#bottom + 1] = i end
  S.F[1] = bottom
  for i = 1, n do
    S.F[#S.F + 1] = {i, i % n + 1, n + 1}
    if smooth then S.group[#S.F] = 1 end
  end
  S.lateral = {}
  for i = 1, n do S.lateral[i] = 1 + i end
  return S
end
local function sphere(r, n)
  local m = floor(n / 2)
  local S = {V = {}, F = {}, group = {}}
  S.V[1] = {0, 0, -r}
  for j = 1, m - 1 do
    local th = -pi / 2 + pi * j / m
    for i = 0, n - 1 do
      local ph = 2 * pi * i / n
      S.V[#S.V + 1] = {r * cos(th) * cos(ph), r * cos(th) * sin(ph), r * sin(th)}
    end
  end
  S.V[#S.V + 1] = {0, 0, r}
  local top = #S.V
  local function id(j, i) return 1 + (j - 1) * n + (i % n) + 1 end
  for i = 0, n - 1 do S.F[#S.F + 1] = {1, id(1, i + 1), id(1, i)} end
  for j = 1, m - 2 do
    for i = 0, n - 1 do S.F[#S.F + 1] = {id(j, i), id(j, i + 1), id(j + 1, i + 1), id(j + 1, i)} end
  end
  for i = 0, n - 1 do S.F[#S.F + 1] = {id(m - 1, i), id(m - 1, i + 1), top} end
  for f = 1, #S.F do S.group[f] = 1 end
  return S
end

-- gerades Skelett (Dachausmittlung) --------------------------------------
-- poly: Grundriss (2D, beliebige Orientierung), speeds[i] = cot(Neigung) der
-- Kante i (von poly[i] nach poly[i+1]); Ergebnis: Dachflaechenstuecke je
-- Kante, Gratlinien (3D, Hoehe ab Traufe), Knoten
local function skeleton(poly, speeds)
  local n = #poly
  if area2(poly) < 0 then
    local R, Sp = {}, {}
    for i = n, 1, -1 do R[#R + 1] = poly[i] end
    -- Kante i (R[i]->R[i+1]) entspricht alter Kante n-i
    for i = 1, n do Sp[i] = speeds[((n - i - 1) % n) + 1] end
    poly, speeds = R, Sp
  end
  local size = 0
  for _, p in ipairs(poly) do size = max(size, abs(p[1]), abs(p[2])) end
  local eps = 1e-7 * max(size, 1)
  local E = {}
  for i = 1, n do
    local a, b = poly[i], poly[i % n + 1]
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local L = sqrt(dx * dx + dy * dy)
    E[i] = {a = a, t = {dx / L, dy / L}, n = {-dy / L, dx / L}, s = speeds[i]}
  end
  local function vel(ep, en)
    local A, B = E[ep], E[en]
    local det = A.n[1] * B.n[2] - A.n[2] * B.n[1]
    if abs(det) < 1e-9 then
      return {A.n[1] * A.s, A.n[2] * A.s}
    end
    return {(A.s * B.n[2] - B.s * A.n[2]) / det, (A.n[1] * B.s - B.n[1] * A.s) / det}
  end
  local cyc = {}
  for i = 1, n do
    cyc[i] = {p = {poly[i][1], poly[i][2]}, ep = (i - 2) % n + 1, en = i}
  end
  local cycles = {cyc}
  local pieces = {}
  for i = 1, n do pieces[i] = {} end
  local arcs = {}
  local nodes = {}
  local T = 0
  local function setvel(C)
    for _, v in ipairs(C) do v.v = vel(v.ep, v.en) end
  end
  local function reflex(v)
    local A, B = E[v.ep], E[v.en]
    return cross2(A.t[1], A.t[2], B.t[1], B.t[2]) < -1e-9
  end
  local function d2(a, b) local dx, dy = a[1] - b[1], a[2] - b[2]; return sqrt(dx * dx + dy * dy) end
  setvel(cyc)
  local iter = 0
  while #cycles > 0 and iter < 2000 do
    iter = iter + 1
    -- naechstes Ereignis
    local tau = math.huge
    for _, C in ipairs(cycles) do
      local m = #C
      for k = 1, m do
        local A, B = C[k], C[k % m + 1]
        local t = E[A.en].t
        local rel = (B.p[1] - A.p[1]) * t[1] + (B.p[2] - A.p[2]) * t[2]
        local rate = (B.v[1] - A.v[1]) * t[1] + (B.v[2] - A.v[2]) * t[2]
        if rate < -1e-12 then
          local tt = -rel / rate
          if tt > -eps and tt < tau then tau = max(tt, 0) end
        end
      end
      for k = 1, m do
        local V = C[k]
        if reflex(V) then
          for j = 1, m do
            local A, B = C[j], C[j % m + 1]
            if A ~= V and B ~= V then
              local e = E[A.en]
              local dist = (V.p[1] - A.p[1]) * e.n[1] + (V.p[2] - A.p[2]) * e.n[2]
              local den = V.v[1] * e.n[1] + V.v[2] * e.n[2] - e.s
              if den < -1e-12 and dist > -eps then
                local tt = -dist / den
                if tt < tau then
                  local X = {V.p[1] + V.v[1] * tt, V.p[2] + V.v[2] * tt}
                  local Ap = {A.p[1] + A.v[1] * tt, A.p[2] + A.v[2] * tt}
                  local Bp = {B.p[1] + B.v[1] * tt, B.p[2] + B.v[2] * tt}
                  local u1 = (X[1] - Ap[1]) * e.t[1] + (X[2] - Ap[2]) * e.t[2]
                  local u2 = (X[1] - Bp[1]) * e.t[1] + (X[2] - Bp[2]) * e.t[2]
                  if u1 >= -eps and u2 <= eps then tau = max(tt, 0) end
                end
              end
            end
          end
        end
      end
    end
    if tau == math.huge then break end
    -- vorruecken
    for _, C in ipairs(cycles) do
      local m = #C
      for k = 1, m do
        local A, B = C[k], C[k % m + 1]
        local A2 = {A.p[1] + A.v[1] * tau, A.p[2] + A.v[2] * tau}
        local B2 = {B.p[1] + B.v[1] * tau, B.p[2] + B.v[2] * tau}
        local Q = {{A.p[1], A.p[2], T}, {B.p[1], B.p[2], T}, {B2[1], B2[2], T + tau}, {A2[1], A2[2], T + tau}}
        local R = {}
        for _, q in ipairs(Q) do
          local last = R[#R]
          if not last or d2(last, q) > eps or abs(last[3] - q[3]) > eps then R[#R + 1] = q end
        end
        if #R > 1 and d2(R[1], R[#R]) <= eps and abs(R[1][3] - R[#R][3]) <= eps then R[#R] = nil end
        if #R >= 3 and tau > eps then table.insert(pieces[A.en], R) end
      end
      for k = 1, m do
        local A = C[k]
        local A2 = {A.p[1] + A.v[1] * tau, A.p[2] + A.v[2] * tau}
        if tau > eps and (d2(A.p, A2) > eps) then
          arcs[#arcs + 1] = {{A.p[1], A.p[2], T}, {A2[1], A2[2], T + tau}}
        end
        A.p = A2
      end
    end
    T = T + tau
    -- Teilungen: spitze Ecke trifft Kante
    local changed = true
    local guard = 0
    while changed and guard < 500 do
      changed = false
      guard = guard + 1
      for ci, C in ipairs(cycles) do
        local m = #C
        for k = 1, m do
          local V = C[k]
          if reflex(V) then
            for j = 1, m do
              local A, B = C[j], C[j % m + 1]
              if A ~= V and B ~= V and d2(A.p, V.p) > eps * 10 and d2(B.p, V.p) > eps * 10 then
                local e = E[A.en]
                local dist = (V.p[1] - A.p[1]) * e.n[1] + (V.p[2] - A.p[2]) * e.n[2]
                local u1 = (V.p[1] - A.p[1]) * e.t[1] + (V.p[2] - A.p[2]) * e.t[2]
                local u2 = (V.p[1] - B.p[1]) * e.t[1] + (V.p[2] - B.p[2]) * e.t[2]
                if abs(dist) < eps * 100 and u1 > 0 and u2 < 0 then
                  table.insert(C, j + 1, {p = {V.p[1], V.p[2]}, ep = A.en, en = A.en})
                  changed = true
                  break
                end
              end
            end
          end
          if changed then break end
        end
        if changed then break end
      end
      -- zusammenfallende Ecken
      local again = true
      while again do
        again = false
        for ci, C in ipairs(cycles) do
          local m = #C
          for i = 1, m do
            for j = i + 1, m do
              if d2(C[i].p, C[j].p) < eps * 100 then
                nodes[#nodes + 1] = {C[i].p[1], C[i].p[2], T}
                if j == i + 1 then
                  C[i] = {p = C[i].p, ep = C[i].ep, en = C[j].en}
                  table.remove(C, j)
                elseif i == 1 and j == m then
                  C[j] = {p = C[j].p, ep = C[j].ep, en = C[i].en}
                  table.remove(C, i)
                else
                  local Vi, Vj = C[i], C[j]
                  local c1 = {{p = {Vi.p[1], Vi.p[2]}, ep = Vj.ep, en = Vi.en}}
                  for k = i + 1, j - 1 do c1[#c1 + 1] = C[k] end
                  local c2 = {{p = {Vj.p[1], Vj.p[2]}, ep = Vi.ep, en = Vj.en}}
                  for k = j + 1, m do c2[#c2 + 1] = C[k] end
                  for k = 1, i - 1 do c2[#c2 + 1] = C[k] end
                  table.remove(cycles, ci)
                  cycles[#cycles + 1] = c1
                  cycles[#cycles + 1] = c2
                end
                again = true
                changed = true
                break
              end
            end
            if again then break end
          end
          if again then break end
        end
      end
    end
    -- entartete Zyklen entfernen (Firstlinien)
    local keep = {}
    for _, C in ipairs(cycles) do
      local P2 = {}
      for _, v in ipairs(C) do P2[#P2 + 1] = v.p end
      if #C <= 2 or abs(area2(P2)) < eps * 10 * max(size, 1) then
        for k = 1, #C do
          local a, b = C[k].p, C[k % #C + 1].p
          if d2(a, b) > eps * 10 then
            local dup = false
            for _, ar in ipairs(arcs) do
              if abs(ar[1][3] - T) < eps and abs(ar[2][3] - T) < eps and
                ((d2(ar[1], a) < eps * 10 and d2(ar[2], b) < eps * 10) or (d2(ar[1], b) < eps * 10 and d2(ar[2], a) < eps * 10)) then dup = true end
            end
            if not dup then arcs[#arcs + 1] = {{a[1], a[2], T}, {b[1], b[2], T}} end
          end
          nodes[#nodes + 1] = {a[1], a[2], T}
        end
      else
        setvel(C)
        keep[#keep + 1] = C
      end
    end
    cycles = keep
  end
  return {pieces = pieces, arcs = arcs, nodes = nodes, height = T, poly = poly, speeds = speeds}
end
DG.skeleton = skeleton

-- Dach + Waende als Koerper
local function roofsolid(outline, pitches, h0, o)
  local n = #outline
  local speeds = {}
  for i = 1, n do
    local a = pitches[i] or pitches[#pitches] or 45
    if a >= 89.999 then speeds[i] = 0 else speeds[i] = 1 / math.tan(a * pi / 180) end
  end
  local sk = skeleton(outline, speeds)
  local base = sk.poly
  local S = {V = {}, F = {}, group = {}, facets = {}}
  -- Waende und Boden als Punktlisten
  local F = {}
  local bottom = {}
  for i = #base, 1, -1 do bottom[#bottom + 1] = {base[i][1], base[i][2], 0} end
  if h0 > 1e-9 then
    F[#F + 1] = bottom
    for i = 1, #base do
      local a, b = base[i], base[i % #base + 1]
      F[#F + 1] = {{a[1], a[2], 0}, {b[1], b[2], 0}, {b[1], b[2], h0}, {a[1], a[2], h0}}
    end
  end
  for e = 1, #base do
    for _, P in ipairs(sk.pieces[e]) do
      local Q = {}
      for k, p in ipairs(P) do Q[k] = {p[1], p[2], h0 + p[3]} end
      F[#F + 1] = Q
    end
  end
  if h0 <= 1e-9 then F[#F + 1] = bottom end
  S.facets = F
  S.skel = sk
  S.h0 = h0
  return S
end

-- Facettenliste -> Ecken/Flaechen
local function facets2solid(F, eps)
  eps = eps or 1e-7
  local V, idx, faces = {}, {}, {}
  local function key(p) return string.format("%d;%d;%d", floor(p[1] / eps + 0.5), floor(p[2] / eps + 0.5), floor(p[3] / eps + 0.5)) end
  for _, f in ipairs(F) do
    local face, last = {}, nil
    for _, p in ipairs(f) do
      local k = key(p)
      local i = idx[k]
      if not i then V[#V + 1] = {p[1], p[2], p[3]}; i = #V; idx[k] = i end
      if i ~= last then face[#face + 1] = i; last = i end
    end
    if #face > 1 and face[1] == face[#face] then table.remove(face) end
    if #face >= 3 then faces[#faces + 1] = face end
  end
  return {V = V, F = faces, group = {}}
end

-- Koerper aus hhgym-solids (falls geladen)
local function from_tsolids(kind, optstr)
  if not tsolids or not tsolids.make then return nil end
  local o = tsolids.parsekeys(optstr or "")
  local ok, P = pcall(tsolids.make, kind, o)
  if not ok or not P then warn("hhgym-solids could not build '" .. kind .. "'"); return nil end
  local S = {V = {}, F = {}, group = {}}
  for i, v in ipairs(P.vertices) do S.V[i] = {v.x, v.y, v.z} end
  for i, f in ipairs(P.facets) do
    local g = {}
    for j, k in ipairs(f) do g[j] = k end
    S.F[i] = g
  end
  S.tag = P.tag   -- zusammengesetzte Koerper: Herkunft jeder Flaeche
  S.crease = 12
  return S
end

local function basepoly(sc, o, defn, defr)
  if o.base then
    local B = {}
    for _, g in ipairs(groups(o.base)) do local p = sc:point(g); B[#B + 1] = {p[1], p[2]} end
    return B
  end
  local nn = floor(num(o.n, defn) + 0.5)
  local r = num(o.r, defr)
  if o.a and not o.r then r = num(o.a, 1) / (2 * sin(pi / nn)) end
  local phase = num(o.phase, nn == 4 and 45 or 90) * pi / 180
  return regpoly(nn, r, phase)
end

local function build_solid(sc, kind, o, optstr)
  kind = trim(kind)
  local S
  if kind == "cube" then
    local a = num(o.a, 2)
    S = prism({{0, 0}, {a, 0}, {a, a}, {0, a}}, a)
  elseif kind == "cuboid" or kind == "box" then
    local a, b, c = num(o.a, 3), num(o.b, 2), num(o.c, 1.5)
    if o.size then local L = numlist(o.size); a, b, c = L[1] or a, L[2] or b, L[3] or c end
    S = prism({{0, 0}, {a, 0}, {a, b}, {0, b}}, c)
  elseif kind == "prism" or kind == "extrusion" then
    local B = basepoly(sc, o, 6, 1)
    local sh = o["top shift"] and numlist(o["top shift"]) or {0, 0}
    S = prism(B, num(o.h, 2), sh, 1)
  elseif kind == "pyramid" then
    local B = basepoly(sc, o, 4, 1.2)
    local ts = num(o["top scale"], 0)
    if ts > 0 then S = prism(B, num(o.h, 2), o.apex and numlist(o.apex) or {0, 0}, ts)
    else S = pyramid(B, num(o.h, 2), o.apex and numlist(o.apex)) end
  elseif kind == "frustum" then
    local B = basepoly(sc, o, 4, 1.2)
    S = prism(B, num(o.h, 1.5), {0, 0}, num(o["top scale"], 0.5))
  elseif kind == "cylinder" then
    local n = floor(num(o.n, 48))
    local r = num(o.r, 1)
    local r2 = num(o.r2, r)
    S = prism(regpoly(n, r, 0), num(o.h, 2), o["top shift"] and numlist(o["top shift"]) or {0, 0}, r2 / r, true)
    local sh = o["top shift"] and numlist(o["top shift"]) or {0, 0}
    S.round = {type = "cone", pts = {{0, 0, 0}, {r, 0, 0}, {0, r, 0}, {sh[1], sh[2] or 0, num(o.h, 2)}}, k = r2 / r}
  elseif kind == "cone" then
    local n = floor(num(o.n, 48))
    local r = num(o.r, 1)
    if o.r2 and num(o.r2, 0) > 0 then
      S = prism(regpoly(n, r, 0), num(o.h, 2), {0, 0}, num(o.r2, 0) / r, true)
      S.round = {type = "cone", pts = {{0, 0, 0}, {r, 0, 0}, {0, r, 0}, {0, 0, num(o.h, 2)}}, k = num(o.r2, 0) / r}
    else
      S = pyramid(regpoly(n, r, 0), num(o.h, 2), o.apex and numlist(o.apex), true)
      local ap = o.apex and numlist(o.apex) or {0, 0}
      S.round = {type = "cone", pts = {{0, 0, 0}, {r, 0, 0}, {0, r, 0}, {ap[1], ap[2] or 0, num(o.h, 2)}}, k = 0}
    end
  elseif kind == "sphere" then
    S = sphere(num(o.r, 1), floor(num(o.n, 36)))
    S.round = {type = "sphere", pts = {{0, 0, 0}, {num(o.r, 1), 0, 0}}}
  elseif kind == "wedge" or kind == "ramp" then
    local a, b, c = num(o.a, 3), num(o.b, 2), num(o.c, 1.5)
    -- Dreieck in der x-z-Ebene, entlang y verschoben
    local F = {
      {{0, 0, 0}, {0, 0, c}, {a, 0, 0}},
      {{0, b, 0}, {a, b, 0}, {0, b, c}},
      {{0, 0, 0}, {a, 0, 0}, {a, b, 0}, {0, b, 0}},
      {{0, 0, 0}, {0, b, 0}, {0, b, c}, {0, 0, c}},
      {{a, 0, 0}, {0, 0, c}, {0, b, c}, {a, b, 0}},
    }
    S = facets2solid(F)
  elseif kind == "house" then
    local a, b, h = num(o.a, 4), num(o.b, 3), num(o.h, 2)
    local roof = o.roof or "gable"
    local pitch = num(o.pitch, 45)
    local ridge = o.ridge or "x"
    if o["ridge height"] then
      local H = num(o["ridge height"], h + 1) - h
      local half = (ridge == "x") and b / 2 or a / 2
      if roof == "hip" then half = min(a, b) / 2 end
      pitch = atan(H / half) * 180 / pi
    end
    local P
    if roof == "flat" then
      S = prism({{0, 0}, {a, 0}, {a, b}, {0, b}}, h)
    else
      if roof == "hip" then P = {pitch, pitch, pitch, pitch}
      elseif ridge == "x" then P = {pitch, 90, pitch, 90}
      else P = {90, pitch, 90, pitch} end
      local R = roofsolid({{0, 0}, {a, 0}, {a, b}, {0, b}}, P, h, o)
      S = facets2solid(R.facets)
      S.skel, S.h0 = R.skel, R.h0
    end
  elseif kind == "roof" then
    local B = {}
    for _, g in ipairs(groups(o.base or o.outline or "")) do local p = sc:point(g); B[#B + 1] = {p[1], p[2]} end
    local P = numlist(o.pitch or o.pitches or "45")
    if #P == 0 then P = {45} end
    if #P == 1 then for i = 2, #B do P[i] = P[1] end end
    if DG.roofhook then S = DG.roofhook(sc, o, B, P) end
    if not S then
      local R = roofsolid(B, P, num(o.h, 0), o)
      S = facets2solid(R.facets)
      S.skel, S.h0 = R.skel, R.h0
    end
  elseif kind == "polyhedron" then
    local V = {}
    for _, g in ipairs(groups(o.vertices or "")) do V[#V + 1] = sc:point(g) end
    local F = {}
    for _, g in ipairs(splittop(stripbraces(o.faces or ""), ',')) do
      g = stripbraces(g)
      if g ~= "" then
        local f = {}
        for _, x in ipairs(splittop(g, ',')) do
          x = trim(x)
          if x ~= "" then f[#f + 1] = floor(num(x, 1) + 0.5) end
        end
        if #f >= 3 then F[#F + 1] = f end
      end
    end
    S = {V = V, F = F, group = {}}
  elseif DG.solidkinds[kind] then
    S = DG.solidkinds[kind](sc, o)
  else
    S = from_tsolids(kind, optstr)
    if not S then
      warn("unknown solid '" .. kind .. "' (load hhgym-solids for more types)")
      S = prism({{0, 0}, {1, 0}, {1, 1}, {0, 1}}, 1)
    end
  end
  return S
end

-- Lage: Drehungen, Verschiebung in gegebener Reihenfolge
local function transform(S, o, sc)
  local function each(f) for i, p in ipairs(S.V) do S.V[i] = f(p) end end
  local function deg(x) return num(x, 0) * pi / 180 end
  local skf = {}
  for _, key in ipairs(o.__order or {}) do
    if key == "rotate z" or key == "rotate" then
      local a = deg(o[key]); local c, s = cos(a), sin(a)
      each(function(p) return {c * p[1] - s * p[2], s * p[1] + c * p[2], p[3]} end)
      skf[#skf + 1] = function(p) return {c * p[1] - s * p[2], s * p[1] + c * p[2], p[3]} end
    elseif key == "rotate x" then
      local a = deg(o[key]); local c, s = cos(a), sin(a)
      each(function(p) return {p[1], c * p[2] - s * p[3], s * p[2] + c * p[3]} end)
      skf[#skf + 1] = function(p) return {p[1], c * p[2] - s * p[3], s * p[2] + c * p[3]} end
    elseif key == "rotate y" then
      local a = deg(o[key]); local c, s = cos(a), sin(a)
      each(function(p) return {c * p[1] + s * p[3], p[2], -s * p[1] + c * p[3]} end)
      skf[#skf + 1] = function(p) return {c * p[1] + s * p[3], p[2], -s * p[1] + c * p[3]} end
    elseif key == "scale" then
      local k = num(o[key], 1)
      each(function(p) return vmul(k, p) end)
      skf[#skf + 1] = function(p) return vmul(k, p) end
    elseif key == "at" or key == "shift" then
      local d = sc:point(o[key])
      each(function(p) return vadd(p, d) end)
      skf[#skf + 1] = function(p) return vadd(p, d) end
    end
  end
  S.tf = function(p)
    for _, f in ipairs(skf) do p = f(p) end
    return p
  end
  if S.round then
    for i, p in ipairs(S.round.pts) do S.round.pts[i] = S.tf(p) end
  end
end

-- Flaechen nach aussen orientieren (Vorzeichen des Volumens)
local function orient(S)
  local vol = 0
  for _, f in ipairs(S.F) do
    local a = S.V[f[1]]
    for k = 2, #f - 1 do
      local b, c = S.V[f[k]], S.V[f[k + 1]]
      vol = vol + vdot(a, vcross(b, c))
    end
  end
  if vol < 0 then
    for i, f in ipairs(S.F) do
      local g = {}
      for k = #f, 1, -1 do g[#g + 1] = f[k] end
      S.F[i] = g
    end
  end
  return vol / 6
end

----------------------------------------------------------------------------
-- Projektionen
----------------------------------------------------------------------------
-- Parallelprojektion: Bild = M p + o (2x3), Tiefe = n.p/|n|^2, n zum Betrachter
local function parallel(M, o, n, extra)
  local nn = vdot(n, n)
  local P = {kind = 'parallel', M = M, o = o or {0, 0}, n = n, nn = nn}
  function P.map(p)
    return M[1][1] * p[1] + M[1][2] * p[2] + M[1][3] * p[3] + P.o[1],
           M[2][1] * p[1] + M[2][2] * p[2] + M[2][3] * p[3] + P.o[2],
           (n[1] * p[1] + n[2] * p[2] + n[3] * p[3]) / nn
  end
  function P.front(N, p) return vdot(N, n) > 1e-9 * vnorm(N) end
  function P.lin(d) -- Bild einer Richtung
    return M[1][1] * d[1] + M[1][2] * d[2] + M[1][3] * d[3], M[2][1] * d[1] + M[2][2] * d[2] + M[2][3] * d[3]
  end
  if extra then for k, v in pairs(extra) do P[k] = v end end
  return P
end
local function kernel(M) return vcross(M[1], M[2]) end

-- orthogonale Ansicht aus Betrachterrichtung v (zum Betrachter)
local function orthoview(v)
  v = vunit(v)
  local r = vcross({0, 0, 1}, v)
  if vnorm(r) < 1e-9 then r = {1, 0, 0} end
  r = vunit(r)
  local u = vcross(v, r)
  return {r, u}, v
end

-- Zentralprojektion: Auge E, Hauptsehstrahl w, Distanz d
local function central(E, w, d, rollup)
  w = vunit(w)
  local r = vcross(w, {0, 0, 1})
  if vnorm(r) < 1e-9 then r = {1, 0, 0} end
  r = vunit(r)
  local u = vcross(r, w)
  local P = {kind = 'central', E = E, w = w, r = r, u = u, d = d}
  function P.map(p)
    local q = {p[1] - E[1], p[2] - E[2], p[3] - E[3]}
    local z = vdot(q, w)
    if z < 1e-6 then z = 1e-6 end
    return d * vdot(q, r) / z, d * vdot(q, u) / z, 1 / z
  end
  function P.front(N, p) return vdot(N, vsub(E, p)) > 1e-9 * vnorm(N) end
  function P.vp(D) -- Fluchtpunkt einer Richtung
    local z = vdot(D, w)
    if abs(z) < 1e-9 then return nil end
    return d * vdot(D, r) / z, d * vdot(D, u) / z
  end
  return P
end
DG.parallel, DG.central, DG.orthoview = parallel, central, orthoview

----------------------------------------------------------------------------
-- pos und dist: am Objekt oder an der Szene
----------------------------------------------------------------------------
local function placing(oo)
  if oo.__place == nil then
    oo.__place = Pl.read(oo.pos, oo.dist, warn) or false
    if oo.__place then DG.places[#DG.places + 1] = oo.__place end
  end
  return oo.__place
end
-- Angaben zu einer Beschriftung mit diesem Text oder einem der weiteren Namen
local function placed(oo, ...)
  local p, s = oo and placing(oo), placing(DG.scene.o)
  local b = s and s:label(...)
  return p and p:label(...) or b or nil
end
local function labelopt(oo, anchor, ...) return Pl.tikz(placed(oo, ...), "anchor=" .. anchor) end
-- Optionen fuer Teilobjekte: Loesung, pos und dist des Befehls und die Angaben t
local function part(oo, t)
  local r = {solution = oo.solution, __place = placing(oo)}
  for k, v in pairs(t or {}) do r[k] = v end
  return r
end

----------------------------------------------------------------------------
-- Szene aufbauen
----------------------------------------------------------------------------
local function tikzstyle(o, base)
  local s = base or ""
  if o.style then s = s .. (s ~= "" and ", " or "") .. stripbraces(o.style) end
  return s
end

-- Hilfen fuer Bibliotheken: Strecke, Streckenzug, Punkt hinzufuegen
function Scene:addline(A, B, oo, st, style)
  local l = {a = A, b = B, o = oo, step = st, show = self.shown(oo, st), xs = self.extrastyle(oo, st),
    style = tikzstyle(oo, style or "dg line"), hidden = oo.hidden, occlude = bool(oo.occlude, true)}
  self.lines[#self.lines + 1] = l
  return l
end
function Scene:addpath(P, oo, st, style, closed)
  for i = 1, #P - 1 + (closed and 1 or 0) do self:addline(P[i], P[i % #P + 1], oo, st, style) end
end
-- Kreis: [r=, normal=x|y|z|(..), from=, to=, construction, name=]{Mitte}
function Scene:addcircle(oo, center, st)
  local c, r = self:point(center), num(oo.r or oo.radius, 1)
  local ns = trim(tostring(oo.normal or "z"))
  local n = ({x = {1, 0, 0}, y = {0, -1, 0}, z = {0, 0, 1}})[ns] or self:point(ns)
  n = vunit(n)
  local u = vcross({0, 0, 1}, n)
  if vnorm(u) < 1e-9 then u = {1, 0, 0} end
  u = vunit(u)
  local v = vcross(n, u)
  local function at(a, k) return vadd(c, vadd(vmul((k or 1) * r * cos(a), u), vmul((k or 1) * r * sin(a), v))) end
  local a0, a1 = num(oo.from, 0) * pi / 180, num(oo.to, 360) * pi / 180
  local m = max(8, math.ceil(72 * abs(a1 - a0) / (2 * pi)))
  local P = {}
  for i = 0, m do P[#P + 1] = at(a0 + (a1 - a0) * i / m) end
  if abs(abs(a1 - a0) - 2 * pi) < 1e-9 then P[#P] = P[1] end
  local fst = #self.lines + 1
  self:addpath(P, oo, st, "dg line")
  local a = oo.label and oo.label ~= true and placed(oo, stripbraces(oo.label))
  local k = fst + min(m - 1, floor(m * (a and a.at or 0.125)))
  for i = fst, #self.lines do self.lines[i].nolabel, self.lines[i].t = i ~= k, 0.5 end
  if oo.name then self.setpoint(trim(oo.name), c) end
  if bool(oo.construction, false) then
    -- umschriebenes Quadrat, Mittellinien, Diagonalen: acht Punkte mit Tangenten
    local h = {views = oo.views, solution = oo.solution, step = oo.step}
    local q = sqrt(2)
    local Q = {at(pi / 4, q), at(3 * pi / 4, q), at(5 * pi / 4, q), at(7 * pi / 4, q)}
    self:addpath(Q, h, st, "dg construction", true)
    self:addline(Q[1], Q[3], h, st, "dg construction")
    self:addline(Q[2], Q[4], h, st, "dg construction")
    self:addline(at(0), at(pi), h, st, "dg construction")
    self:addline(at(pi / 2), at(-pi / 2), h, st, "dg construction")
    for i = 0, 7 do
      local d = self:adddot("dgcircle" .. #self.dots, at(i * pi / 4), {label = "false", views = oo.views, solution = oo.solution}, st)
    end
  end
end
function Scene:adddot(name, p, oo, st)
  self.setpoint(name, p)
  local d = {name = name, p = p, o = oo, step = st, show = self.shown(oo, st), xs = self.extrastyle(oo, st)}
  self.dots[#self.dots + 1] = d
  return d
end
-- Zeichnung in Bildkoordinaten einer Ansicht: f(view, out)
function Scene:addviewdraw(oo, st, f)
  self.viewdraws[#self.viewdraws + 1] = {o = oo, show = self.shown(oo, st), xs = self.extrastyle(oo, st), f = f}
end
-- Schluessel views={front,2,...}: gilt das Objekt in dieser Ansicht?
local function inview(oo, view)
  local vs = oo and oo.views
  if not vs or vs == true or not view then return true end
  for _, n in ipairs(namelist(vs)) do
    if n == view.name or n == tostring(view.k) then return true end
  end
  return false
end
DG.inview = inview
-- nur durch step ausgeblendet: behaelt seinen Platz im Bild
function Scene:reserved(x)
  return x.show or not (bool(x.o and x.o.solution, false) and not self.solutions)
end
-- Lage der Bildebenen fuer Konstruktionen mit Spuren festhalten: z von pi1, y von pi2
function Scene:planes()
  local o = self.o
  if not (o.pi1 and o.pi2) then
    local third = (o.arrangement == "american" or o.arrangement == "third angle")
    local gap = num(o.gap, 1)
    local y0, y1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
    for _, p in ipairs(self:allpoints()) do
      y0, y1, z0, z1 = min(y0, p[2]), max(y1, p[2]), min(z0, p[3]), max(z1, p[3])
    end
    for _, p in pairs(self.pts) do
      y0, y1, z0, z1 = min(y0, p[2]), max(y1, p[2]), min(z0, p[3]), max(z1, p[3])
    end
    if not o.pi1 then o.pi1 = string.format("%.10f", third and z1 + gap or z0 - gap) end
    if not o.pi2 then o.pi2 = string.format("%.10f", third and y0 - gap or y1 + gap) end
  end
  return num(o.pi1, 0), num(o.pi2, 0)
end

function Scene:build()
  local o = parsekeys(DG.defaults or "")
  parsekeys(self.rawopts, o)
  self.o = o
  self.solutions = bool(o.solutions, DG.solutions)
  self.showstep = o.step and num(o.step, nil) or nil
  self.pts = {}
  self.ptorder = {}
  self.solids = {}
  self.lines = {}
  self.dots = {}
  self.auxviews = {}
  self.projectors = {}
  self.vps = {}
  self.terrains = {}
  self.profiles = {}
  self.grads = {}
  self.planecont = {}
  self.tikz = {}
  self.shadowpts = {}
  self.labels = {}
  self.axes = nil
  self.solidname = {}
  self.sections = {}
  self.viewdraws = {}
  self.maxstep = 0
  self.labelboxes = nil
  local cur = 0
  local function stepof(oo)
    local st = oo.step and num(oo.step, 0) or cur
    self.maxstep = max(self.maxstep, st)
    return st
  end
  self.stepof = stepof
  local function shown(oo, st)
    local yes = not (bool(oo.solution, false) and not self.solutions or self.showstep and st > self.showstep)
    if not yes then self.partly = true end
    return yes
  end
  local function extrastyle(oo, st)
    local s = ""
    if bool(oo.solution, false) then s = s .. ", dg solution" end
    if self.showstep and st == self.showstep and bool(o["highlight step"], true) and st > 0 then s = s .. ", dg current" end
    return s
  end
  self.shown, self.extrastyle = shown, extrastyle
  local function setpoint(name, p)
    if not self.pts[name] then self.ptorder[#self.ptorder + 1] = name end
    self.pts[name] = p
  end
  self.setpoint = setpoint
  for _, obj in ipairs(self.objs) do
    local oo = parsekeys(obj.opts)
    local a = obj.args
    if obj.kind == "step" then
      cur = num(a[1], 0)
      self.maxstep = max(self.maxstep, cur)
    elseif obj.kind == "solid" or obj.kind == "roof" then
      local kind = obj.kind == "roof" and "roof" or a[1]
      local soo = parsekeys(DG.soliddefaults or "")
      parsekeys(obj.opts, soo)
      oo = soo
      if obj.kind == "roof" then oo.base = a[1] end
      local S = build_solid(self, kind, oo, obj.opts)
      transform(S, oo, self)
      S.vol = orient(S)
      S.o = oo
      S.name = oo.name
      S.step = stepof(oo)
      S.show = shown(oo, S.step)
      S.xs = extrastyle(oo, S.step)
      S.closed = not bool(oo.open, false)
      S.crease = num(oo.crease, S.crease or 2)
      -- Eckennamen
      local names = oo.names
      S.vnames = {}
      if names then
        local L
        if names == "auto" or names == true then
          L = {}
          local alpha = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
          for i = 1, #S.V do
            if i <= 26 then L[i] = alpha:sub(i, i) else L[i] = alpha:sub((i - 1) % 26 + 1, (i - 1) % 26 + 1) .. floor((i - 1) / 26) end
          end
        else L = namelist(names) end
        for i, nm in ipairs(L) do
          if S.V[i] and nm ~= "-" and nm ~= "" then
            S.vnames[i] = nm
            setpoint(nm, vcopy(S.V[i]))
          end
        end
      end
      self.solids[#self.solids + 1] = S
      if S.name then self.solidname[S.name] = S end
    elseif obj.kind == "point" then
      local p = self:point(a[2])
      local nm = trim(a[1])
      setpoint(nm, p)
      local st = stepof(oo)
      self.dots[#self.dots + 1] = {name = nm, p = p, o = oo, step = st, show = shown(oo, st), xs = extrastyle(oo, st)}
    elseif obj.kind == "line" or obj.kind == "polygon" then
      local P = {}
      local list = a[1]
      for _, g in ipairs(splittop(stripbraces(list), ',')) do
        g = trim(g)
        if g ~= "" then
          if g:find("^%(") then P[#P + 1] = self:point(g)
          else P[#P + 1] = self:point(g) end
        end
      end
      -- Koordinatentripel ohne Klammern zusammenfassen
      local st = stepof(oo)
      if obj.kind == "line" then
        local closed = bool(oo.cycle, false)
        local ext = oo.extend and numlist(oo.extend) or nil
        for i = 1, #P - 1 + (closed and 1 or 0) do
          local A, B = P[i], P[i % #P + 1]
          if ext and #P == 2 then
            local d = vsub(B, A)
            local L = vnorm(d)
            if L > 0 then
              local e1, e2 = ext[1] or 0, ext[2] or ext[1] or 0
              A = vsub(A, vmul(e1 / L, d)); B = vadd(B, vmul(e2 / L, d))
            end
          end
          self.lines[#self.lines + 1] = {a = A, b = B, o = oo, step = st, show = shown(oo, st), xs = extrastyle(oo, st),
            style = tikzstyle(oo, "dg line"), hidden = oo.hidden, occlude = bool(oo.occlude, true)}
        end
      else
        -- ebenes Vieleck als offener Koerper
        local S = {V = P, F = {}, group = {}, o = oo, closed = false, crease = 2, vnames = {}}
        local f = {}
        for i = 1, #P do f[i] = i end
        S.F[1] = f
        S.tf = function(p) return p end
        S.step = st
        S.show = shown(oo, st)
        S.xs = extrastyle(oo, st)
        S.polygon = true
        S.name = oo.name
        self.solids[#self.solids + 1] = S
        if S.name then self.solidname[S.name] = S end
      end
    elseif obj.kind == "intersection" then
      -- Durchstosspunkt Gerade AB mit Ebene PQR
      local nm = trim(a[1])
      local L = namelist(a[2])
      local E = namelist(a[3])
      local A, B = self:point(L[1]), self:point(L[2])
      local P, Q, R = self:point(E[1]), self:point(E[2]), self:point(E[3])
      local N = vcross(vsub(Q, P), vsub(R, P))
      local den = vdot(N, vsub(B, A))
      if abs(den) < 1e-12 then warn("line parallel to plane") else
        local t = vdot(N, vsub(P, A)) / den
        local X = vlerp(A, B, t)
        setpoint(nm, X)
        local st = stepof(oo)
        if bool(oo.draw, true) then
          self.dots[#self.dots + 1] = {name = nm, p = X, o = oo, step = st, show = shown(oo, st), xs = extrastyle(oo, st)}
        end
      end
    elseif obj.kind == "auxview" then
      local st = stepof(oo)
      self.auxviews[#self.auxviews + 1] = {o = oo, step = st, show = shown(oo, st), xs = extrastyle(oo, st)}
    elseif obj.kind == "projector" then
      local st = stepof(oo)
      self.projectors[#self.projectors + 1] = {names = namelist(a[1]), o = oo, step = st, show = shown(oo, st), xs = extrastyle(oo, st)}
    elseif obj.kind == "vanishing" then
      local st = stepof(oo)
      self.vps[#self.vps + 1] = {dir = self:point(a[1]), o = oo, step = st, show = shown(oo, st), xs = extrastyle(oo, st)}
    elseif obj.kind == "shadowpoint" then
      local st = stepof(oo)
      self.shadowpts[#self.shadowpts + 1] = {names = namelist(a[1]), o = oo, step = st, show = shown(oo, st), xs = extrastyle(oo, st)}
    elseif obj.kind == "terrain" then
      local st = stepof(oo)
      local T = {o = oo, step = st, show = shown(oo, st), xs = extrastyle(oo, st), contours = {}, name = oo.name or "terrain"}
      for _, part in ipairs(splittop(stripbraces(a[1]), ';')) do
        part = trim(part)
        if part ~= "" then
          local h, rest = part:match("^([^:]+):(.*)$")
          if h then
            local pts = {}
            local closed = false
            for _, g in ipairs(groups(rest)) do local p = self:point(g); pts[#pts + 1] = {p[1], p[2]} end
            if rest:find("cycle") then closed = true end
            T.contours[#T.contours + 1] = {h = num(h, 0), pts = pts, closed = closed}
          end
        end
      end
      -- glatte Linien abtasten (Catmull-Rom)
      local smooth = bool(oo.smooth, true)
      for _, c in ipairs(T.contours) do
        if smooth and #c.pts >= 3 then
          local P, n = c.pts, #c.pts
          local S = {}
          local function get(i)
            if c.closed then return P[(i - 1) % n + 1] end
            return P[max(1, min(n, i))]
          end
          local last = c.closed and n or n - 1
          for i = 1, last do
            local p0, p1, p2, p3 = get(i - 1), get(i), get(i + 1), get(i + 2)
            for k = 0, 9 do
              local t = k / 10
              local t2, t3 = t * t, t * t * t
              local function cr(a0, a1, a2, a3)
                return 0.5 * ((2 * a1) + (-a0 + a2) * t + (2 * a0 - 5 * a1 + 4 * a2 - a3) * t2 + (-a0 + 3 * a1 - 3 * a2 + a3) * t3)
              end
              S[#S + 1] = {cr(p0[1], p1[1], p2[1], p3[1]), cr(p0[2], p1[2], p2[2], p3[2])}
            end
          end
          if not c.closed then S[#S + 1] = P[n] end
          c.samples = S
        else
          c.samples = c.pts
        end
      end
      self.terrains[#self.terrains + 1] = T
    elseif obj.kind == "profile" then
      local st = stepof(oo)
      self.profiles[#self.profiles + 1] = {a = self:point2(a[1]), b = self:point2(a[2]), o = oo, step = st, show = shown(oo, st), xs = extrastyle(oo, st)}
    elseif obj.kind == "graduate" then
      local st = stepof(oo)
      local L = namelist(a[1])
      self.grads[#self.grads + 1] = {a = self:point(L[1]), b = self:point(L[2]), na = L[1], nb = L[2], o = oo, step = st, show = shown(oo, st), xs = extrastyle(oo, st)}
    elseif obj.kind == "planecontours" then
      local st = stepof(oo)
      local L = namelist(a[1])
      local P = {}
      for _, nm in ipairs(L) do P[#P + 1] = self:point(nm) end
      self.planecont[#self.planecont + 1] = {P = P, o = oo, step = st, show = shown(oo, st), xs = extrastyle(oo, st)}
    elseif obj.kind == "axes" then
      local st = stepof(oo)
      self.axes = {o = oo, step = st, show = shown(oo, st), xs = extrastyle(oo, st)}
    elseif obj.kind == "label" then
      local st = stepof(oo)
      self.labels[#self.labels + 1] = {p = self:point(a[1]), text = a[2], o = oo, step = st, show = shown(oo, st), xs = extrastyle(oo, st)}
    elseif obj.kind == "tikz" then
      local st = stepof(oo)
      self.tikz[#self.tikz + 1] = {code = a[1], o = oo, step = st, show = shown(oo, st)}
    elseif obj.kind == "circle" then
      self:addcircle(oo, a[1], stepof(oo))
    elseif DG.kinds[obj.kind] then
      DG.kinds[obj.kind](self, oo, a, stepof(oo))
    else
      warn("unknown object '" .. tostring(obj.kind) .. "' (library missing?)")
    end
  end
  -- Schattenpunkte (brauchen die Koerper)
  self:setup_light()
  for _, sp in ipairs(self.shadowpts) do
    sp.items = {}
    for _, nm in ipairs(sp.names) do
      local p = self.pts[nm]
      if p then
        local X = self:shadow_of_point(p)
        if X then
          local sn = (sp.o.name and #sp.names == 1) and sp.o.name or (nm .. "s")
          setpoint(sn, X)
          sp.items[#sp.items + 1] = {from = p, to = X, name = sn, src = nm}
        end
      end
    end
  end
  self:collect()
  -- Werte
  DG.points = self.pts
  for k, v in pairs(self.pts) do DG.allpoints[k] = v end
  DG.lastscene = self
end

----------------------------------------------------------------------------
-- Flaechen und Kanten einsammeln
----------------------------------------------------------------------------
function Scene:collect()
  local faces, edges = {}, {}
  local ext = {math.huge, math.huge, math.huge, -math.huge, -math.huge, -math.huge}
  for si, S in ipairs(self.solids) do
    S.fidx = {}
    local fo = S.o
    local fillc = fo.fill or fo.color
    local smoothset = {}
    for fi, f in ipairs(S.F) do
      local P = {}
      for k, vi in ipairs(f) do P[k] = S.V[vi] end
      local N = newell(P)
      local L = vnorm(N)
      if L > 1e-14 then
        N = vmul(1 / L, N)
        local F = {P = P, N = N, c = vdot(N, P[1]), solid = S, si = si, fi = fi, vidx = f,
          fill = (S.attr and S.attr[fi] and S.attr[fi].fill) or fillc, show = S.show, open = not S.closed,
          group = S.group[fi], origin = S.attr and S.attr[fi] and (S.attr[fi].tag or S.attr[fi].root) or S.tag and S.tag[fi], pct = S.attr and S.attr[fi] and S.attr[fi].pct}
        -- konvexe Teile (fuer das Malerverfahren und Schatten)
        local L2 = planecoords(P, N)
        if #P > 3 and not isconvex2(L2) then
          local T = triangulate(L2)
          F.pieces = {}
          for _, t in ipairs(T) do F.pieces[#F.pieces + 1] = {P[t[1]], P[t[2]], P[t[3]]} end
        else
          F.pieces = {P}
        end
        faces[#faces + 1] = F
        S.fidx[fi] = #faces
      end
    end
    -- Kanten
    local emap = {}
    for fi, f in ipairs(S.F) do
      local gf = S.fidx[fi]
      if gf then
        for k = 1, #f do
          local a, b = f[k], f[k % #f + 1]
          local key = a < b and (a .. ":" .. b) or (b .. ":" .. a)
          local e = emap[key]
          if not e then
            e = {a = S.V[a], b = S.V[b], ia = a, ib = b, faces = {}, solid = S, si = si}
            emap[key] = e
            edges[#edges + 1] = e
          end
          e.faces[#e.faces + 1] = gf
        end
      end
    end
    local crease = cos(S.crease * pi / 180)
    for _, e in pairs(emap) do
      if #e.faces == 2 then
        local f1, f2 = faces[e.faces[1]], faces[e.faces[2]]
        local d = vdot(f1.N, f2.N)
        if f1.origin ~= f2.origin then
          -- Schnittkante zweier Koerper: nur bei gleicher Ebene unsichtbar
          if d > 1 - 1e-9 then e.smooth, e.flat = true, true else e.curve = true end
        elseif S.alledges then e.smooth = false
        elseif (f1.group and f1.group == f2.group) or d > crease then e.smooth = true end
      elseif #e.faces == 1 and S.csg and vnorm(vsub(e.a, e.b)) < 1e-3 * (S.csg or 1) then
        e.smooth, e.flat = true, true
      end
    end
    for _, p in ipairs(S.V) do
      for k = 1, 3 do ext[k] = min(ext[k], p[k]); ext[k + 3] = max(ext[k + 3], p[k]) end
    end
  end
  for _, l in ipairs(self.lines) do
    for _, p in ipairs({l.a, l.b}) do
      for k = 1, 3 do ext[k] = min(ext[k], p[k]); ext[k + 3] = max(ext[k + 3], p[k]) end
    end
  end
  for _, d in ipairs(self.dots) do
    for k = 1, 3 do ext[k] = min(ext[k], d.p[k]); ext[k + 3] = max(ext[k + 3], d.p[k]) end
  end
  if ext[1] == math.huge then ext = {0, 0, 0, 1, 1, 1} end
  self.faces, self.edges, self.ext = faces, edges, ext
  self.size = max(ext[4] - ext[1], ext[5] - ext[2], ext[6] - ext[3], 1)
  -- Schatten
  if self.shadows then self:smooth_terminator(); self:compute_shadows() end
end

-- glatte Eigenschattengrenze auf gekruemmten Flaechen: Facetten einer glatten
-- Gruppe an der Nullstelle von n.l (Eckennormalen) teilen
function Scene:smooth_terminator()
  for _, S in ipairs(self.solids) do
    if S.show and next(S.group) and not S.polygon then
      local nv = {}
      for fi, f in ipairs(S.F) do
        local gf, g = S.fidx[fi], S.group[fi]
        if g and gf then
          local F = self.faces[gf]
          local w = 1
          for _, vi in ipairs(f) do
            local key = g .. ":" .. vi
            nv[key] = vadd(nv[key] or {0, 0, 0}, vmul(w, F.N))
          end
        end
      end
      for fi, f in ipairs(S.F) do
        local gf, g = S.fidx[fi], S.group[fi]
        if g and gf then
          local F = self.faces[gf]
          local sh, any, all = {}, false, true
          for k, vi in ipairs(f) do
            local p = S.V[vi]
            sh[k] = vdot(nv[g .. ":" .. vi], self:ldir(p))
            if sh[k] > 0 then any = true else all = false end
          end
          F.smoothlit = true
          if all then F.selfpart = F.P
          elseif any then
            local Q = {}
            for k = 1, #f do
              local j = k % #f + 1
              if sh[k] > 0 then Q[#Q + 1] = F.P[k] end
              if (sh[k] > 0) ~= (sh[j] > 0) then Q[#Q + 1] = vlerp(F.P[k], F.P[j], sh[k] / (sh[k] - sh[j])) end
            end
            if #Q >= 3 then F.selfpart = Q end
          end
        end
      end
    end
  end
end

----------------------------------------------------------------------------
-- Licht und Schatten
----------------------------------------------------------------------------
function Scene:setup_light()
  local o = self.o
  self.shadows = bool(o.shadows, false)
  if o["light point"] then
    self.lightpoint = self:point(o["light point"])
  else
    local L = o.light and numlist(o.light) or {1, 1, -1}
    if #L < 3 then L = {1, 1, -1} end
    self.lightdir = vunit(L)
  end
  local zmin = math.huge
  for _, S in ipairs(self.solids) do for _, p in ipairs(S.V) do zmin = min(zmin, p[3]) end end
  if zmin == math.huge then zmin = 0 end
  self.ground = num(o.ground, zmin)
  self.groundshadow = bool(o["ground shadow"], true)
  self.wall = o.wall and num(o.wall, nil) or nil
end
-- Lichtrichtung an einem Punkt (Ausbreitungsrichtung)
function Scene:ldir(p)
  if self.lightpoint then return vunit(vsub(p, self.lightpoint)) end
  return self.lightdir
end
function Scene:lit(F)
  local c = centroid3(F.P)
  local d = self:ldir(c)
  return vdot(F.N, d) < -1e-9
end
-- Schatten eines Punktes: erster Treffer hinter p (Flaeche oder Boden)
function Scene:shadow_of_point(p)
  local d = self:ldir(p)
  local best, bx = math.huge, nil
  for _, S in ipairs(self.solids) do
    for fi, f in ipairs(S.F) do
      local P = {}
      for k, vi in ipairs(f) do P[k] = S.V[vi] end
      local N = vunit(newell(P))
      local den = vdot(N, d)
      if den < -1e-12 or (den > 1e-12 and not S.closed) then
        local t = (vdot(N, P[1]) - vdot(N, p)) / den
        if t > 1e-6 * (self.size or 1) and t < best then
          local X = vadd(p, vmul(t, d))
          local L2, i, j = planecoords(P, N)
          if inpoly(X[i], X[j], L2) then best, bx = t, X end
        end
      end
    end
  end
  -- Boden
  if abs(d[3]) > 1e-12 then
    local t = (self.ground - p[3]) / d[3]
    if t > 1e-9 and t < best then
      local X = vadd(p, vmul(t, d))
      if not self.wall or X[2] <= self.wall + 1e-9 then best, bx = t, X end
    end
  end
  -- Wand
  if self.wall and abs(d[2]) > 1e-12 then
    local t = (self.wall - p[2]) / d[2]
    if t > 1e-9 and t < best then
      local X = vadd(p, vmul(t, d))
      if X[3] >= self.ground - 1e-9 then best, bx = t, X end
    end
  end
  return bx
end

-- Schlagschatten als Abziehbilder auf Flaechen und Boden
function Scene:compute_shadows()
  local faces = self.faces
  local lit = {}
  for i, F in ipairs(faces) do
    if F.show then
      lit[i] = self:lit(F)
      F.lit = lit[i]
    end
  end
  local casters = {}
  for i, F in ipairs(faces) do
    if F.show and F.solid.o.shadow ~= "false" and (lit[i] or F.open) then casters[#casters + 1] = i end
  end
  local function project_onto(P, N, c)
    local Q = {}
    for k, p in ipairs(P) do
      local d = self:ldir(p)
      local den = vdot(N, d)
      if abs(den) < 1e-12 then return nil end
      local t = (c - vdot(N, p)) / den
      Q[k] = vadd(p, vmul(t, d))
    end
    return Q
  end
  local eps = 1e-7 * self.size
  -- Flaechen
  for i, F in ipairs(faces) do
    if F.show and lit[i] and F.solid.o["receive shadow"] ~= "false" then
      F.decals = {}
      local N, c = F.N, F.c
      for _, j in ipairs(casters) do
        if j ~= i then
          local G = faces[j]
          if not (abs(vdot(G.N, N) - 1) < 1e-9 and abs(G.c - c) < eps) then
            -- Teil von G vor F (lichtseitig)
            local Pg = clipplane(G.P, N, c + eps * 10)
            if self.lightpoint and #Pg >= 3 then
              Pg = clipplane(Pg, vmul(-1, N), -(vdot(N, self.lightpoint) - eps))
            end
            if #Pg >= 3 then
              local Q = project_onto(Pg, N, c)
              if Q then
                local L2q, a, b = planecoords(Q, N)
                for _, piece in ipairs(F.pieces) do
                  local L2p = {}
                  for k, p in ipairs(piece) do L2p[k] = {p[a], p[b], k} end
                  -- Clip in Ebenenkoordinaten, 3D zurueck ueber Ebene
                  local sub = {}
                  for k, q in ipairs(Q) do sub[k] = {q[a], q[b], q[1], q[2], q[3]} end
                  if area2(sub) ~= 0 then
                    local R = clipconvex(sub, L2p)
                    if #R >= 3 and abs(area2(R)) > eps * eps * 100 then
                      local D = {}
                      for k, r in ipairs(R) do D[k] = {r[3], r[4], r[5]} end
                      F.decals[#F.decals + 1] = D
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  -- Boden (und Wand y = wall)
  self.groundshadows = {}
  local recv = {}
  if self.groundshadow then recv[#recv + 1] = {N = {0, 0, 1}, c = self.ground} end
  if self.wall then recv[#recv + 1] = {N = {0, -1, 0}, c = -self.wall, wall = true} end
  for _, R in ipairs(recv) do
    local N, c = R.N, R.c
    for _, j in ipairs(casters) do
      local G = faces[j]
      if not (abs(vdot(G.N, N) - 1) < 1e-9 and abs(G.c - c) < eps) then
        local Pg = clipplane(G.P, N, c + eps)
        if self.lightpoint and #Pg >= 3 then Pg = clipplane(Pg, vmul(-1, N), -(vdot(N, self.lightpoint) - eps)) end
        if #Pg >= 3 then
          local Q = project_onto(Pg, N, c)
          if Q then
            -- Boden nur vor der Wand, Wand nur ueber dem Boden
            if self.wall and not R.wall then Q = clipplane(Q, {0, -1, 0}, -self.wall) end
            if R.wall then Q = clipplane(Q, {0, 0, 1}, self.ground) end
            if #Q >= 3 then
              local L2 = planecoords(Q, N)
              if abs(area2(L2)) > eps * eps then self.groundshadows[#self.groundshadows + 1] = Q end
            end
          end
        end
      end
    end
  end
end

-- genauer Umriss eines runden Koerpers: Liste von Streckenzuegen (3D)
function DG.outline(R, proj)
  local central = proj.kind == "central"
  if R.type == "sphere" then
    local c, r = R.pts[1], vnorm(vsub(R.pts[2], R.pts[1]))
    local n = central and vsub(proj.E, c) or proj.n
    if central then
      local D = vnorm(n)
      if D <= r then return {} end
      c = vadd(c, vmul(r * r / (D * D), n))
      r = r * sqrt(1 - r * r / (D * D))
    end
    n = vunit(n)
    local u = Vec.perp(n)
    local v = vcross(n, u)
    local C = {}
    for i = 0, 72 do
      local a = 2 * pi * (i % 72) / 72
      C[#C + 1] = vadd(c, vadd(vmul(r * cos(a), u), vmul(r * sin(a), v)))
    end
    return {C}
  end
  -- Zylinder/Kegel: Kreis c0 + u cos f + v sin f und Deckkreis c1 + k(...)
  local c0, c1, k = R.pts[1], R.pts[4], R.k
  local u, v, w = vsub(R.pts[2], c0), vsub(R.pts[3], c0), vsub(c1, c0)
  local uv = vcross(u, v)
  local d = central and vsub(proj.E, c0) or proj.n
  local A, B = vdot(vcross(v, w), d), vdot(vcross(u, w), d)
  local C = (k - 1) * vdot(uv, d) + (central and vdot(uv, w) or 0)
  local H = sqrt(A * A + B * B)
  if H < 1e-12 or abs(C / H) >= 1 - 1e-12 then return {} end
  local del, th = atan2(B, A), math.acos(C / H)
  local L = {}
  for _, f in ipairs({th - del, -th - del}) do
    local e = vadd(vmul(cos(f), u), vmul(sin(f), v))
    L[#L + 1] = {vadd(c0, e), vadd(c1, vmul(k, e))}
  end
  return L
end

----------------------------------------------------------------------------
-- Zeichnen einer Ansicht (Sichtbarkeit, Flaechen, Kanten)
----------------------------------------------------------------------------
local Out = {}
Out.__index = Out
local function newout()
  return setmetatable({lines = {}, bb = {math.huge, math.huge, -math.huge, -math.huge}}, Out)
end
function Out:add(s) self.lines[#self.lines + 1] = s end
function Out:pt(x, y)
  if x < self.bb[1] then self.bb[1] = x end
  if y < self.bb[2] then self.bb[2] = y end
  if x > self.bb[3] then self.bb[3] = x end
  if y > self.bb[4] then self.bb[4] = y end
  return "(" .. fmt(x) .. "," .. fmt(y) .. ")"
end
function Out:path(L)
  local s = {}
  for i, p in ipairs(L) do s[i] = self:pt(p[1], p[2]) end
  return table.concat(s, "--")
end

local function bbox(L)
  local x1, y1, x2, y2 = math.huge, math.huge, -math.huge, -math.huge
  for _, p in ipairs(L) do
    if p[1] < x1 then x1 = p[1] end
    if p[2] < y1 then y1 = p[2] end
    if p[1] > x2 then x2 = p[1] end
    if p[2] > y2 then y2 = p[2] end
  end
  return {x1, y1, x2, y2}
end
local function screenplane(sp)
  -- dz = a x + b y + c durch drei Punkte mit groesster Flaeche
  local best, bi, bj, bk = 0, 1, 2, 3
  local n = #sp
  local p1 = sp[1]
  for j = 2, n - 1 do
    for k = j + 1, n do
      local ar = abs(cross2(sp[j][1] - p1[1], sp[j][2] - p1[2], sp[k][1] - p1[1], sp[k][2] - p1[2]))
      if ar > best then best, bj, bk = ar, j, k end
    end
  end
  if best < 1e-12 then return nil end
  local a1, a2, a3 = sp[1], sp[bj], sp[bk]
  local x1, y1, z1 = a1[1], a1[2], a1[3]
  local x2, y2, z2 = a2[1] - x1, a2[2] - y1, a2[3] - z1
  local x3, y3, z3 = a3[1] - x1, a3[2] - y1, a3[3] - z1
  local det = x2 * y3 - x3 * y2
  if abs(det) < 1e-14 then return nil end
  local a = (z2 * y3 - z3 * y2) / det
  local b = (x2 * z3 - x3 * z2) / det
  return {a, b, z1 - a * x1 - b * y1}
end

-- view: {proj=, name=, index=}
function Scene:render_view(view, out, opt)
  local proj = view.proj
  local faces, edges = self.faces, self.edges
  local o = self.o
  local VF = {}
  -- Koerper mit views= nur dort, mit notin (Vollschnitt in einem Riss) dort nicht
  local function sshow(S)
    return S.show and inview(S.o, view) and not (S.notin and view.name and inview({views = S.notin}, view))
  end
  local zr = {math.huge, -math.huge}
  -- Flaechen projizieren
  for i, F in ipairs(faces) do
    local sp = {}
    for k, p in ipairs(F.P) do
      local x, y, z = proj.map(p)
      sp[k] = {x, y, z}
      if z < zr[1] then zr[1] = z end
      if z > zr[2] then zr[2] = z end
    end
    local front = proj.front(F.N, F.P[1])
    local vf = {F = F, sp = sp, bb = bbox(sp), front = front, i = i}
    vf.occl = sshow(F.solid) and (front or F.open) and bool(F.solid.o.occlude, true)
    if vf.occl then
      vf.pl = screenplane(sp)
      if not vf.pl then vf.occl = false end
    end
    VF[i] = vf
  end
  local zt = 1e-6 * max(abs(zr[2] - zr[1]), 1e-9) + 1e-12
  if proj.kind == 'central' then zt = 1e-5 * max(abs(zr[2] - zr[1]), 1e-9) end
  local occl = {}
  for i, vf in ipairs(VF) do if vf.occl then occl[#occl + 1] = vf end end
  local scale = 1
  do
    local b = {math.huge, math.huge, -math.huge, -math.huge}
    for _, vf in ipairs(VF) do
      b[1] = min(b[1], vf.bb[1]); b[2] = min(b[2], vf.bb[2]); b[3] = max(b[3], vf.bb[3]); b[4] = max(b[4], vf.bb[4])
    end
    if b[1] < math.huge then scale = max(b[3] - b[1], b[4] - b[2], 1e-3) end
  end
  local peps = 1e-7 * scale

  local function hidden_at(x, y, z, skip)
    for _, vf in ipairs(occl) do
      local b = vf.bb
      if x > b[1] - peps and x < b[3] + peps and y > b[2] - peps and y < b[4] + peps and not skip[vf.i] then
        local pl = vf.pl
        local zf = pl[1] * x + pl[2] * y + pl[3]
        if zf > z + zt then
          if inpoly(x, y, vf.sp) and edgedist(x, y, vf.sp) > 1e-5 * scale then return true end
        end
      end
    end
    return false
  end
  view.hidden_at = hidden_at

  -- Kanten auswaehlen
  local segs = {}
  for _, e in ipairs(edges) do
    local S = e.solid
    if sshow(S) then
      local draw
      if #e.faces == 1 then draw = true
      elseif e.smooth then
        local f1, f2 = VF[e.faces[1]], VF[e.faces[2]]
        draw = (f1.front ~= f2.front) and not S.round and not e.flat
        if S.polygon then draw = false end
      else draw = true end
      if draw and S.o.edges ~= "none" then
        local ax, ay, az = proj.map(e.a)
        local bx, by, bz = proj.map(e.b)
        local skip = {}
        for _, fi in ipairs(e.faces) do skip[fi] = true end
        segs[#segs + 1] = {a = e.a, b = e.b, s = {ax, ay, az}, t = {bx, by, bz}, skip = skip,
          style = tikzstyle(S.o, e.curve and "dg intersection curve" or ""), xs = S.xs, hidden = S.o.hidden, solid = S}
        if e.smooth and S.contourstyle then segs[#segs].style = segs[#segs].style .. (segs[#segs].style ~= "" and ", " or "") .. S.contourstyle end
        if e.curve and S.o["curve style"] then segs[#segs].style = segs[#segs].style .. (segs[#segs].style ~= "" and ", " or "") .. stripbraces(S.o["curve style"]) end
      end
    end
  end
  -- genaue Umrisse von Kugel, Zylinder und Kegel
  for _, S in ipairs(self.solids) do
    if sshow(S) and S.round and S.o.edges ~= "none" then
      local skip, first = {}, nil
      for _, gf in pairs(S.fidx) do skip[gf] = true end
      for _, C in ipairs(DG.outline(S.round, proj)) do
        for i = 1, #C - 1 do
          local ax, ay, az = proj.map(C[i])
          local bx, by, bz = proj.map(C[i + 1])
          segs[#segs + 1] = {a = C[i], b = C[i + 1], s = {ax, ay, az}, t = {bx, by, bz}, skip = skip,
            style = tikzstyle(S.o, ""), xs = S.xs, hidden = S.o.hidden, solid = S}
        end
        if S.round.type == "sphere" then
          first = {}
          for i = 1, #C - 1 do local x, y = proj.map(C[i]); first[i] = {x, y} end
        end
      end
      S.under = first
    end
  end
  for _, l in ipairs(self.lines) do
    if l.show and not l.noview and inview(l.o, view) then
      local ax, ay, az = proj.map(l.a)
      local bx, by, bz = proj.map(l.b)
      segs[#segs + 1] = {a = l.a, b = l.b, s = {ax, ay, az}, t = {bx, by, bz}, skip = {}, style = l.style, xs = l.xs,
        hidden = l.hidden, isline = true, occlude = l.occlude, arrow = l.o.arrow}
    end
  end
  local extrasegs = {}
  for _, l in ipairs(opt and opt.extrasegs or {}) do extrasegs[#extrasegs + 1] = l end
  for _, h in ipairs(DG.segmenthooks) do
    for _, l in ipairs(h(self, view, VF) or {}) do extrasegs[#extrasegs + 1] = l end
  end
  do
    for _, l in ipairs(extrasegs) do
      local ax, ay, az = proj.map(l.a)
      local bx, by, bz = proj.map(l.b)
      segs[#segs + 1] = {a = l.a, b = l.b, s = {ax, ay, az}, t = {bx, by, bz}, skip = l.skip or {}, style = l.style, xs = l.xs or "",
        hidden = l.hidden, isline = true, occlude = l.occlude ~= false, arrow = l.arrow}
    end
  end

  -- Sichtbarkeit je Kante
  local hidmode = o.hidden or "dashed"
  local vis, hid = {}, {}
  for _, s in ipairs(segs) do
    local ax, ay, bx, by = s.s[1], s.s[2], s.t[1], s.t[2]
    local dx, dy = bx - ax, by - ay
    local L2 = dx * dx + dy * dy
    local cuts = {0, 1}
    if L2 > peps * peps then
      local sx1, sy1, sx2, sy2 = min(ax, bx), min(ay, by), max(ax, bx), max(ay, by)
      for _, s2 in ipairs(segs) do
        if s2 ~= s then
          local cx, cy, ex, ey = s2.s[1], s2.s[2], s2.t[1], s2.t[2]
          if max(cx, ex) >= sx1 - peps and min(cx, ex) <= sx2 + peps and max(cy, ey) >= sy1 - peps and min(cy, ey) <= sy2 + peps then
            local fx, fy = ex - cx, ey - cy
            local den = cross2(dx, dy, fx, fy)
            if abs(den) > 1e-12 * L2 then
              local t = cross2(cx - ax, cy - ay, fx, fy) / den
              local u = cross2(cx - ax, cy - ay, dx, dy) / den
              if t > 1e-9 and t < 1 - 1e-9 and u > -1e-9 and u < 1 + 1e-9 then cuts[#cuts + 1] = t end
            else
              -- kollinear?
              local d0 = abs(cross2(dx, dy, cx - ax, cy - ay)) / sqrt(L2)
              if d0 < peps * 10 then
                for _, q in ipairs({{cx, cy}, {ex, ey}}) do
                  local t = ((q[1] - ax) * dx + (q[2] - ay) * dy) / L2
                  if t > 1e-9 and t < 1 - 1e-9 then cuts[#cuts + 1] = t end
                end
              end
            end
          end
        end
      end
      -- Durchstosspunkte
      for _, vf in ipairs(occl) do
        if not s.skip[vf.i] then
          local F = vf.F
          local sa, sb = vdot(F.N, s.a) - F.c, vdot(F.N, s.b) - F.c
          if sa * sb < 0 then
            local t3 = sa / (sa - sb)
            local X = vlerp(s.a, s.b, t3)
            local L2f, i, j = planecoords(F.P, F.N)
            if inpoly(X[i], X[j], L2f) then
              local x, y = proj.map(X)
              local t = ((x - ax) * dx + (y - ay) * dy) / L2
              if t > 1e-9 and t < 1 - 1e-9 then cuts[#cuts + 1] = t end
            end
          end
        end
      end
      table.sort(cuts)
      local runs = {}
      for k = 1, #cuts - 1 do
        local t0, t1 = cuts[k], cuts[k + 1]
        if t1 - t0 > 1e-9 then
          local tm = (t0 + t1) / 2
          local x, y = ax + tm * dx, ay + tm * dy
          local z = s.s[3] + tm * (s.t[3] - s.s[3])
          local h = s.occlude ~= false and hidden_at(x, y, z, s.skip)
          local last = runs[#runs]
          if last and last.h == h then last.t1 = t1 else runs[#runs + 1] = {t0 = t0, t1 = t1, h = h} end
        end
      end
      for _, r in ipairs(runs) do
        local P = {{ax + r.t0 * dx, ay + r.t0 * dy}, {ax + r.t1 * dx, ay + r.t1 * dy}}
        local item = {P = P, s = s, full = (r.t0 == 0 and r.t1 == 1), t0 = r.t0, t1 = r.t1}
        if r.h then hid[#hid + 1] = item else vis[#vis + 1] = item end
      end
    end
  end

  -- Flaechen fuellen (Malerverfahren)
  local dofill = opt and opt.fill
  local dshadow = self.shadows and (opt == nil or opt.shadows ~= false)
  if dofill then
    local list = {}
    for _, vf in ipairs(VF) do
      if vf.occl or (sshow(vf.F.solid) and vf.F.open and vf.pl) then list[#list + 1] = vf end
    end
    -- Teile im Bild
    for _, vf in ipairs(list) do
      vf.spieces = {}
      for _, piece in ipairs(vf.F.pieces) do
        local sp = {}
        for k, p in ipairs(piece) do local x, y, z = proj.map(p); sp[k] = {x, y, z} end
        vf.spieces[#vf.spieces + 1] = sp
      end
    end
    local n = #list
    local after = {}  -- after[i] = Flaechen, die nach i kommen
    local indeg = {}
    for i = 1, n do after[i] = {}; indeg[i] = 0 end
    local byx = {}
    for i = 1, n do byx[i] = i end
    table.sort(byx, function(a, b)
      if list[a].bb[1] ~= list[b].bb[1] then return list[a].bb[1] < list[b].bb[1] end
      return a < b
    end)
    for ii = 1, n - 1 do
      local i = byx[ii]
      local A = list[i]
      for jj = ii + 1, n do
        local j = byx[jj]
        local B = list[j]
        local ba, bb = A.bb, B.bb
        if bb[1] >= ba[3] - peps then break end
        if ba[1] < bb[3] - peps and bb[1] < ba[3] - peps and ba[2] < bb[4] - peps and bb[2] < ba[4] - peps then
          -- Ueberlappung suchen
          local rel = 0
          for _, pa in ipairs(A.spieces) do
            for _, pb in ipairs(B.spieces) do
              local R = clipconvex(pa, pb)
              if #R >= 3 then
                local ar = area2(R)
                if abs(ar) > 1e-8 * scale * scale then
                  local cx, cy = 0, 0
                  for _, r in ipairs(R) do cx = cx + r[1]; cy = cy + r[2] end
                  cx, cy = cx / #R, cy / #R
                  local za = A.pl[1] * cx + A.pl[2] * cy + A.pl[3]
                  local zb = B.pl[1] * cx + B.pl[2] * cy + B.pl[3]
                  if za > zb + zt then rel = 1 elseif zb > za + zt then rel = -1 end
                  if rel ~= 0 then break end
                end
              end
            end
            if rel ~= 0 then break end
          end
          if rel == 1 then
            after[j][#after[j] + 1] = i; indeg[i] = indeg[i] + 1
          elseif rel == -1 then
            after[i][#after[i] + 1] = j; indeg[j] = indeg[j] + 1
          end
        end
      end
    end
    -- mittlere Tiefe fuer Zyklen
    local depth = {}
    for i, vf in ipairs(list) do
      local z = 0
      for _, p in ipairs(vf.sp) do z = z + p[3] end
      depth[i] = z / #vf.sp
    end
    local done, order = {}, {}
    local ready = {}
    -- ready ist nach fallender Tiefe geordnet, die hinterste Flaeche steht am Ende
    local function push(i)
      local lo, hi = 1, #ready + 1
      while lo < hi do
        local m = (lo + hi) // 2
        if depth[ready[m]] > depth[i] then lo = m + 1 else hi = m end
      end
      table.insert(ready, lo, i)
    end
    for i = 1, n do if indeg[i] == 0 then push(i) end end
    while #order < n do
      if #ready == 0 then
        local bi, bz = nil, math.huge
        for i = 1, n do if not done[i] and depth[i] < bz then bi, bz = i, depth[i] end end
        ready[1] = bi
      end
      local i = table.remove(ready)
      if not done[i] then
        done[i] = true
        order[#order + 1] = i
        for _, j in ipairs(after[i]) do
          indeg[j] = indeg[j] - 1
          if indeg[j] == 0 and not done[j] then push(j) end
        end
      end
    end
    -- Bodenschatten zuerst
    if dshadow and self.groundshadows then
      for _, Q in ipairs(self.groundshadows) do
        local sp = {}
        for k, p in ipairs(Q) do local x, y = proj.map(p); sp[k] = {x, y} end
        if abs(area2(sp)) > 1e-10 * scale * scale then
          out:add("\\fill[dg cast shadow] " .. out:path(sp) .. "--cycle;")
        end
      end
    end
    local undone = {}
    for _, i in ipairs(order) do
      local S = list[i].F.solid
      if S.under and not undone[S] then undone[S] = true; list[i].under = S.under end
    end
    local shading = bool(o.shading, false)
    local Ldir = self.lightdir or {1, 1, -1}
    for _, i in ipairs(order) do
      local vf = list[i]
      local F = vf.F
      local col = F.fill or (opt.facecolor or "white")
      local sp2 = {}
      for k, p in ipairs(vf.sp) do sp2[k] = p end
      local path = out:path(sp2) .. "--cycle"
      local op = F.solid.o["fill opacity"] or F.solid.o.opacity
      local ops = op and (", fill opacity=" .. op) or ""
      if vf.under then out:add("\\dgFace{" .. col .. "}{100}{dg face" .. ops .. "}{" .. out:path(vf.under) .. "--cycle}") end
      if dshadow and not F.lit and not F.open and not F.smoothlit then
        out:add("\\dgFace{" .. col .. "}{100}{dg self shadow" .. ops .. "}{" .. path .. "}")
      else
        local pct = F.pct or 100
        if shading and not F.pct then
          local N = F.N
          if not vf.front then N = vmul(-1, N) end
          local lam = max(0, -vdot(N, self:ldir(F.P[1])))
          pct = floor(100 * (num(o.ambient, 0.55) + (1 - num(o.ambient, 0.55)) * lam) + 0.5)
        end
        out:add("\\dgFace{" .. col .. "}{" .. pct .. "}{dg face" .. ops .. "}{" .. path .. "}")
      end
      if dshadow and F.selfpart and not F.open then
        local sp = {}
        for k, p in ipairs(F.selfpart) do local x, y = proj.map(p); sp[k] = {x, y} end
        out:add("\\fill[dg self shadow, line width=0.4pt" .. ops .. "] " .. out:path(sp) .. "--cycle;")
      end
      if dshadow and F.decals and not (F.smoothlit and F.selfpart == F.P) then
        for _, D in ipairs(F.decals) do
          local sp = {}
          for k, p in ipairs(D) do local x, y = proj.map(p); sp[k] = {x, y} end
          if abs(area2(sp)) > 1e-10 * scale * scale then
            out:add("\\fill[dg cast shadow] " .. out:path(sp) .. "--cycle;")
          end
        end
      end
    end
  end

  -- Kanten ausgeben: verdeckt, dann sichtbar
  local function emit(item, hiddenpart)
    local s = item.s
    local hm = s.hidden or hidmode
    if hiddenpart and (hm == "none" or hm == false) then return end
    local st
    if hiddenpart then
      st = (hm == "solid") and "dg visible" or "dg hidden"
      if s.isline then st = st .. ", dg hidden line" end
    else
      st = s.isline and "dg line" or "dg visible"
    end
    if s.style ~= "" then st = st .. ", " .. s.style end
    st = st .. (s.xs or "")
    if s.arrow and not hiddenpart and item.t1 > 1 - 1e-9 then st = st .. ", -{Stealth[length=4pt]}" end
    out:add("\\draw[" .. st .. "] " .. out:path(item.P) .. ";")
  end
  -- aneinanderstossende Stuecke desselben Koerpers zu Kurven verbinden,
  -- damit Strichelungen ueber Kreise und Schnittkurven durchlaufen
  local function join(list)
    local tol = 1e-6 * scale
    local ends = {}
    local function key(it, p)
      local s = it.s
      return tostring(s.solid or s.xs) .. "|" .. s.style .. (s.xs or "") .. "|" .. floor(p[1] / tol / 10 + 0.5) .. "|" .. floor(p[2] / tol / 10 + 0.5)
    end
    for i, it in ipairs(list) do
      if not it.s.arrow then
        for e = 1, 2 do
          local k = key(it, it.P[e])
          ends[k] = ends[k] or {}
          table.insert(ends[k], {i, e})
        end
      end
    end
    local function dir(it, e)
      local a, b = it.P[e], it.P[3 - e]
      local dx, dy = b[1] - a[1], b[2] - a[2]
      local l = sqrt(dx * dx + dy * dy)
      return dx / l, dy / l
    end
    local used, res = {}, {}
    local function nextof(i, e)
      -- Nachbar am Ende e von i, falls eindeutig und fast geradeaus
      local L = ends[key(list[i], list[i].P[e])]
      if not L or #L < 2 or #L > 4 then return nil end
      local ux, uy = dir(list[i], e)
      local bj, be, bc = nil, nil, -cos(25 * pi / 180)
      for _, q in ipairs(L) do
        if q[1] ~= i then
          local vx, vy = dir(list[q[1]], q[2])
          local c = ux * vx + uy * vy
          if c < bc then bj, be, bc = q[1], q[2], c end
        end
      end
      if bj and not used[bj] then return bj, 3 - be end
    end
    for i, it in ipairs(list) do
      if not used[i] then
        used[i] = true
        if it.s.arrow then res[#res + 1] = it else
          local P = {it.P[1], it.P[2]}
          local j, e = nextof(i, 2)
          while j do
            used[j] = true
            P[#P + 1] = list[j].P[e]
            j, e = nextof(j, e)
          end
          j, e = nextof(i, 1)
          while j do
            used[j] = true
            table.insert(P, 1, list[j].P[e])
            j, e = nextof(j, e)
          end
          res[#res + 1] = {P = P, s = it.s, t0 = it.t0, t1 = it.t1}
        end
      end
    end
    return res
  end
  view.vissegs, view.hidsegs = vis, hid
  for _, it in ipairs(join(hid)) do emit(it, true) end
  for _, it in ipairs(join(vis)) do emit(it, false) end
  view.VF = VF
end

----------------------------------------------------------------------------
-- Beschriftung
----------------------------------------------------------------------------
local anchors = {
  {0, "west"}, {45, "south west"}, {90, "south"}, {135, "south east"},
  {180, "east"}, {225, "north east"}, {270, "north"}, {315, "north west"}, {360, "west"}}
local function anchor_for(dx, dy)
  local a = atan2(dy, dx) * 180 / pi
  if a < 0 then a = a + 360 end
  local best, bd = "west", 1e9
  for _, p in ipairs(anchors) do
    local d = abs(a - p[1])
    if d < bd then best, bd = p[2], d end
  end
  return best
end

-- Name -> Beschriftungstext in Ansicht k
local function viewlabel(name, k, style)
  local base = name
  local sub = ""
  -- Name wie A1 oder P_1: Index
  local b, n = name:match("^(%a+)_?(%d+)$")
  if b and #name > 1 then base, sub = b, n end
  local function wrap(s) return "$" .. s .. "$" end
  local bs = base .. (sub ~= "" and ("_{" .. sub .. "}") or "")
  if not k then return wrap(bs) end
  if style == "indices" then
    if sub ~= "" then return wrap(base .. "_{" .. sub .. "," .. k .. "}") end
    return wrap(base .. "_{" .. k .. "}")
  end
  if k <= 3 then return wrap(bs .. string.rep("'", k)) end
  local roman = {"I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"}
  return wrap(bs .. "^{\\mathrm{" .. (roman[k] or tostring(k)) .. "}}")
end
DG.viewlabel = viewlabel

----------------------------------------------------------------------------
-- Szene ausgeben
----------------------------------------------------------------------------
local function axisof(M, o)
  return {M = M, o = o}
end

-- affine Ansicht (fuer Mehrtafel): M (2x3), o (2), w (3, Abstand zur Bildebene), c, d (Blickrichtung)
local function mkview(M, off, w, c, d, k)
  local V = {M = M, off = off, w = w, c = c, d = d, k = k}
  V.proj = parallel(M, off, vmul(-1, d))
  function V.L(p) return M[1][1] * p[1] + M[1][2] * p[2] + M[1][3] * p[3] + off[1], M[2][1] * p[1] + M[2][2] * p[2] + M[2][3] * p[3] + off[2] end
  function V.dist(p) return vdot(w, p) + c end
  return V
end
-- Seitenriss von V: Rissachse durch F0 mit Richtung t, Normale nrm (weg von V)
local function auxof(V, F0, t, nrm, sign, k)
  local M = V.M
  -- t^T M und n^T M
  local tM = {t[1] * M[1][1] + t[2] * M[2][1], t[1] * M[1][2] + t[2] * M[2][2], t[1] * M[1][3] + t[2] * M[2][3]}
  local nM = {nrm[1] * M[1][1] + nrm[2] * M[2][1], nrm[1] * M[1][2] + nrm[2] * M[2][2], nrm[1] * M[1][3] + nrm[2] * M[2][3]}
  local w = V.w
  local M2 = {
    {t[1] * tM[1] + nrm[1] * w[1], t[1] * tM[2] + nrm[1] * w[2], t[1] * tM[3] + nrm[1] * w[3]},
    {t[2] * tM[1] + nrm[2] * w[1], t[2] * tM[2] + nrm[2] * w[2], t[2] * tM[3] + nrm[2] * w[3]}}
  local of = V.off
  local s0 = t[1] * (of[1] - F0[1]) + t[2] * (of[2] - F0[2])
  local off2 = {F0[1] + t[1] * s0 + nrm[1] * V.c, F0[2] + t[2] * s0 + nrm[2] * V.c}
  local w2 = vmul(-1, nM)
  local c2 = nrm[1] * (F0[1] - of[1]) + nrm[2] * (F0[2] - of[2])
  local d2 = vmul(sign, nM)
  local A = mkview(M2, off2, w2, c2, vunit(d2), k)
  A.parent = V
  A.F0, A.t, A.nrm = F0, t, nrm
  return A
end

function Scene:allpoints()
  -- alle Punkte fuer Ausdehnung
  local L = {}
  for _, S in ipairs(self.solids) do if self:reserved(S) then for _, p in ipairs(S.V) do L[#L + 1] = p end end end
  for _, l in ipairs(self.lines) do if self:reserved(l) and not l.o.views then L[#L + 1] = l.a; L[#L + 1] = l.b end end
  for _, d in ipairs(self.dots) do if self:reserved(d) and not d.o.views then L[#L + 1] = d.p end end
  for _, sp in ipairs(self.shadowpts) do if sp.show then for _, it in ipairs(sp.items) do L[#L + 1] = it.to end end end
  if #L == 0 then L = {{0, 0, 0}} end
  return L
end

-- Punkte, Beschriftungen, Koordinaten einer Ansicht
function Scene:points_out(view, out, k, suffix)
  local proj = view.proj
  local o = self.o
  local lstyle = o["label style"] or "primes"
  local showlabels = bool(o.labels, true)
  -- Mittelpunkt im Bild
  local cx, cy, n = 0, 0, 0
  for _, p in ipairs(self:allpoints()) do local x, y = proj.map(p); cx = cx + x; cy = cy + y; n = n + 1 end
  cx, cy = cx / n, cy / n
  local done = {}
  local pending = {}
  local place
  local function label(name, p, oo, xs, center, force)
    local x, y, z = proj.map(p)
    local cname = name .. (suffix or "")
    out:add("\\coordinate (" .. cname .. ") at " .. out:pt(x, y) .. ";")
    if done[cname] then return end
    done[cname] = true
    if not showlabels and not force then return end
    if oo and bool(oo.label, true) == false then return end
    local dx, dy = x - (center and center[1] or cx), y - (center and center[2] or cy)
    local at = placed(oo, name, cname)
    local fixed = false
    if at and (at.side or at.at) then
      local w = at.side and Pl.angles[at.side] or at.at
      dx, dy, fixed = cos(w * pi / 180), sin(w * pi / 180), true
    end
    if dx * dx + dy * dy < 1e-12 then dx, dy = 1, 1 end
    local txt = (oo and oo.text) or viewlabel(name, k, lstyle)
    if self.cotated and bool(o.heights, true) then
      txt = txt:gsub("%$$", "") .. "\\,(\\dgHeight{" .. fmt(p[3]) .. "})$"
      if not txt:find("^%$") then txt = "$" .. txt end
    end
    pending[#pending + 1] = {x = x, y = y, z = z, dx = dx, dy = dy, txt = txt, xs = xs or "", cname = cname, fixed = fixed, at = at}
  end
  -- Beschriftung ohne Ueberdeckung: acht Lagen bewerten (Kanten, andere Namen)
  local auto = o["label placement"] ~= "radial"
  local sc = num(o.scale, 1)
  local boxes = self.labelboxes or {}
  self.labelboxes = boxes
  local function textwidth(t)
    t = t:gsub("\\dgHeight", ""):gsub("\\mathrm", ""):gsub("\\%a+", "x"):gsub("[%${}_^\\]", "")
    local w = 0
    for ch in t:gmatch("[%z\1-\127\194-\244][\128-\191]*") do w = w + ((ch == "'" or ch == "," or ch == "." or ch == "I") and 0.07 or 0.17) end
    return w
  end
  local function inbox(b, x1, y1, x2, y2) -- Laenge der Strecke im Rechteck
    local t0, t1 = 0, 1
    local dx, dy = x2 - x1, y2 - y1
    for _, q in ipairs({{-dx, x1 - b[1]}, {dx, b[3] - x1}, {-dy, y1 - b[2]}, {dy, b[4] - y1}}) do
      if abs(q[1]) < 1e-12 then if q[2] < 0 then return 0 end
      else
        local r = q[2] / q[1]
        if q[1] < 0 then t0 = max(t0, r) else t1 = min(t1, r) end
      end
    end
    if t0 >= t1 then return 0 end
    return (t1 - t0) * sqrt(dx * dx + dy * dy)
  end
  local function boxof(x, y, dx, dy, w, h)
    local g = 0.07 / sc
    local l = sqrt(dx * dx + dy * dy)
    dx, dy = dx / l, dy / l
    local sx = abs(dx) > 0.38 and (dx > 0 and 1 or -1) or 0
    local sy = abs(dy) > 0.38 and (dy > 0 and 1 or -1) or 0
    local cx, cy = x + sx * (w / 2 + g), y + sy * (h / 2 + g)
    return {cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2}
  end
  function place(x, y, f, txt)
    local w, h = textwidth(txt) / sc, 0.26 / sc
    if not auto or f.fixed then
      boxes[#boxes + 1] = boxof(x, y, f.dx, f.dy, w, h)
      return f.dx, f.dy
    end
    local a0 = floor(atan2(f.dy, f.dx) * 4 / pi + 0.5)
    local best, bc, bb
    for _, k in ipairs({0, 1, -1, 2, -2, 3, -3, 4}) do
      local a = (a0 + k) * pi / 4
      local b = boxof(x, y, cos(a), sin(a), w, h)
      local cost = 0.12 * abs(k) / sc
      for _, q in ipairs(boxes) do
        local ox, oy = min(b[3], q[3]) - max(b[1], q[1]), min(b[4], q[4]) - max(b[2], q[2])
        if ox > 0 and oy > 0 then cost = cost + 1.5 / sc + ox end
      end
      for _, it in ipairs(view.vissegs or {}) do cost = cost + inbox(b, it.P[1][1], it.P[1][2], it.P[2][1], it.P[2][2]) * 1.6 end
      for _, it in ipairs(view.hidsegs or {}) do cost = cost + inbox(b, it.P[1][1], it.P[1][2], it.P[2][1], it.P[2][2]) * 0.8 end
      if not bc or cost < bc - 1e-9 then best, bc, bb = a, cost, b end
    end
    boxes[#boxes + 1] = bb
    return cos(best), sin(best)
  end
  local function flush()
    -- zusammenfallende Bildpunkte: eine Beschriftung A''=D''
    local used = {}
    local tol = 1e-6 * max(self.size, 1)
    for i, a in ipairs(pending) do
      if not used[i] then
        local grp = {a}
        for j = i + 1, #pending do
          local b = pending[j]
          if not used[j] and abs(a.x - b.x) < tol and abs(a.y - b.y) < tol then grp[#grp + 1] = b; used[j] = true end
        end
        table.sort(grp, function(p, q) return p.z > q.z + 1e-9 end)
        local parts = {}
        for _, g in ipairs(grp) do parts[#parts + 1] = g.txt:gsub("^%$", ""):gsub("%$$", "") end
        local txt = "$" .. table.concat(parts, "=") .. "$"
        local f = grp[1]
        for _, g in ipairs(grp) do if g.fixed or g.at and not f.fixed then f = g end end
        local dx, dy = place(a.x, a.y, f, txt)
        out:add("\\node[dg label, " .. Pl.tikz(f.at, "anchor=" .. anchor_for(dx, dy)) .. f.xs .. "] at (" .. a.cname .. ") {" .. txt .. "};")
      end
    end
    pending = {}
  end
  -- Ecken
  for _, S in ipairs(self.solids) do
    if S.show and inview(S.o, view) and not (S.notin and view.name and inview({views = S.notin}, view)) then
      local scx, scy, m = 0, 0, 0
      for _, p in ipairs(S.V) do local x, y = proj.map(p); scx = scx + x; scy = scy + y; m = m + 1 end
      local cen = {scx / m, scy / m}
      for i, nm in pairs(S.vnames) do
        local oo = part(S.o)
        if S.o.labels == "false" then oo.label = "false" end
        label(nm, S.V[i], oo, S.xs, cen)
      end
    end
  end
  -- Punkte
  for _, d in ipairs(self.dots) do
    if d.show and inview(d.o, view) then
      local x, y, z = proj.map(d.p)
      local hid = view.hidden_at and view.hidden_at(x, y, z, {}) or false
      if bool(d.o.dot, true) then
        out:add("\\fill[dg point" .. (hid and ", dg hidden point" or "") .. (d.o.style and (", " .. d.o.style) or "") .. d.xs .. "] " .. out:pt(x, y) .. " circle[radius=\\dgPointRadius];")
      end
      label(d.name, d.p, d.o, d.xs)
    end
  end
  -- Schattenpunkte
  for _, sp in ipairs(self.shadowpts) do
    if sp.show then
      for _, it in ipairs(sp.items) do
        local x, y = proj.map(it.to)
        out:add("\\fill[dg point, dg shadow point" .. sp.xs .. "] " .. out:pt(x, y) .. " circle[radius=\\dgPointRadius];")
        local oo = part(sp.o)
        local base = viewlabel(it.src, k, lstyle):gsub("%$", "")
        local txt
        if base:find("'$") or base:find("}$") then txt = "$" .. base .. "_{s}$"
        else txt = "$" .. base .. "^{s}$" end
        if k == nil then txt = "$" .. it.src .. "^{s}$" end
        oo.text = txt
        label(it.name, it.to, oo, sp.xs)
      end
    end
  end
  flush()
  -- weitere benannte Punkte nur als Koordinaten
  for _, nm in ipairs(self.ptorder) do
    local cname = nm .. (suffix or "")
    if not done[cname] then
      local x, y = proj.map(self.pts[nm])
      out:add("\\coordinate (" .. cname .. ") at " .. out:pt(x, y) .. ";")
    end
  end
  -- Namen von Geraden (Schluessel label)
  for _, l in ipairs(self.lines) do
    if l.show and l.o.label and l.o.label ~= true and inview(l.o, view) and not l.nolabel then
      local txt = stripbraces(l.o.label)
      local at = placed(l.o, txt)
      local t = l.t or at and at.at or l.o.t or 0.5
      local x1, y1 = proj.map(l.a)
      local x2, y2 = proj.map(l.b)
      local d = sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
      if d > 1e-9 then
        local nx, ny = -(y2 - y1) / d, (x2 - x1) / d
        if ny < -1e-9 or (abs(ny) <= 1e-9 and nx > 0) then nx, ny = -nx, -ny end
        if not txt:find("%$") then txt = viewlabel(txt, k, lstyle) end
        out:add("\\node[dg label, " .. Pl.tikz(at, "anchor=" .. (at and at.dist and fmt(atan2(-ny, -nx) * 180 / pi) or anchor_for(nx, ny)), true) .. l.xs .. "] at " .. out:pt(x1 + t * (x2 - x1), y1 + t * (y2 - y1)) .. " {" .. txt .. "};")
      end
    end
  end
  -- freie Beschriftungen
  for _, lb in ipairs(self.labels) do
    if lb.show and inview(lb.o, view) then
      local x, y = proj.map(lb.p)
      local pos = Pl.tikz(placed(lb.o, lb.text), "")
      if pos ~= "" then pos = ", " .. pos end
      out:add("\\node[dg free label" .. pos .. (lb.o.style and (", " .. lb.o.style) or "") .. lb.xs .. "] at " .. out:pt(x, y) .. " {" .. lb.text .. "};")
    end
  end
end

-- Lichtstrahlen zu Schattenpunkten (als Strecken)
function Scene:rayseg()
  local L = {}
  for _, sp in ipairs(self.shadowpts) do
    if sp.show and bool(sp.o.ray, true) then
      for _, it in ipairs(sp.items) do
        local from = it.from
        if self.lightpoint and bool(sp.o["from light"], false) then from = self.lightpoint end
        L[#L + 1] = {a = from, b = it.to, style = "dg light ray" .. (sp.o.style and (", " .. sp.o.style) or ""), xs = sp.xs, hidden = "none", occlude = true, arrow = true}
      end
    end
  end
  return L
end

-- Achsen
function Scene:axessegs()
  local L = {}
  local ax = self.axes
  if ax and ax.show then
    local len = numlist(ax.o.length or "")
    if #len == 0 then len = {self.ext[4] + 1, self.ext[5] + 1, self.ext[6] + 1} end
    if #len == 1 then len = {len[1], len[1], len[1]} end
    local O = ax.o.origin and self:point(ax.o.origin) or {0, 0, 0}
    local dirs = {{1, 0, 0}, {0, 1, 0}, {0, 0, 1}}
    for i = 1, 3 do
      L[#L + 1] = {a = O, b = vadd(O, vmul(len[i], dirs[i])), style = "dg axis", xs = ax.xs, hidden = ax.o.hidden or "dashed", occlude = true, arrow = true, axislabel = ({"x", "y", "z"})[i]}
    end
  end
  return L
end

-- Papier (Kaestchen, Isopapier, Punkte)
local function paper(out, kind, bb, step, proj)
  local x1, y1, x2, y2 = bb[1], bb[2], bb[3], bb[4]
  local L = {}
  if kind == "grid" then
    local s = step or 0.5
    local a, b = floor(x1 / s) * s, floor(y1 / s) * s
    L[#L + 1] = "\\draw[dg paper] (" .. fmt(a) .. "," .. fmt(b) .. ") grid[step=" .. fmt(s) .. "] (" .. fmt(x2 + s) .. "," .. fmt(y2 + s) .. ");"
  elseif kind == "iso" or kind == "isodots" or kind == "dots" then
    -- Gitter der Bilder der Einheitsvektoren x, y
    local ex = {proj.lin({1, 0, 0})}
    local ey = {proj.lin({0, 1, 0})}
    local ox, oy = proj.map({0, 0, 0})
    if kind == "dots" then ex, ey = {step or 0.5, 0}, {0, step or 0.5}; ox, oy = 0, 0 end
    local det = ex[1] * ey[2] - ex[2] * ey[1]
    if abs(det) < 1e-9 then return L end
    local function coords(x, y)
      local dx, dy = x - ox, y - oy
      return (dx * ey[2] - dy * ey[1]) / det, (ex[1] * dy - ex[2] * dx) / det
    end
    local imin, imax, jmin, jmax = math.huge, -math.huge, math.huge, -math.huge
    for _, c in ipairs({{x1, y1}, {x2, y1}, {x1, y2}, {x2, y2}}) do
      local i, j = coords(c[1], c[2])
      imin, imax, jmin, jmax = min(imin, i), max(imax, i), min(jmin, j), max(jmax, j)
    end
    imin, imax, jmin, jmax = floor(imin) - 1, floor(imax) + 1, floor(jmin) - 1, floor(jmax) + 1
    if (imax - imin) * (jmax - jmin) > 40000 then return L end
    if kind == "iso" then
      -- Linien in drei Richtungen, auf den Rahmen beschnitten
      L[#L + 1] = "\\begin{scope}\\clip (" .. fmt(x1) .. "," .. fmt(y1) .. ") rectangle (" .. fmt(x2) .. "," .. fmt(y2) .. ");"
      for i = imin, imax do
        local a = {ox + i * ex[1] + jmin * ey[1], oy + i * ex[2] + jmin * ey[2]}
        local b = {ox + i * ex[1] + jmax * ey[1], oy + i * ex[2] + jmax * ey[2]}
        L[#L + 1] = "\\draw[dg paper] (" .. fmt(a[1]) .. "," .. fmt(a[2]) .. ")--(" .. fmt(b[1]) .. "," .. fmt(b[2]) .. ");"
      end
      for j = jmin, jmax do
        local a = {ox + imin * ex[1] + j * ey[1], oy + imin * ex[2] + j * ey[2]}
        local b = {ox + imax * ex[1] + j * ey[1], oy + imax * ex[2] + j * ey[2]}
        L[#L + 1] = "\\draw[dg paper] (" .. fmt(a[1]) .. "," .. fmt(a[2]) .. ")--(" .. fmt(b[1]) .. "," .. fmt(b[2]) .. ");"
      end
      -- dritte Richtung (ey - ex)
      for k = imin + jmin, imax + jmax do
        -- Punkte i + j = k
        local a = {ox + (k - jmin) * ex[1] + jmin * ey[1], oy + (k - jmin) * ex[2] + jmin * ey[2]}
        local b = {ox + (k - jmax) * ex[1] + jmax * ey[1], oy + (k - jmax) * ex[2] + jmax * ey[2]}
        L[#L + 1] = "\\draw[dg paper] (" .. fmt(a[1]) .. "," .. fmt(a[2]) .. ")--(" .. fmt(b[1]) .. "," .. fmt(b[2]) .. ");"
      end
      L[#L + 1] = "\\end{scope}"
    else
      for i = imin, imax do
        for j = jmin, jmax do
          local x, y = ox + i * ex[1] + j * ey[1], oy + i * ex[2] + j * ey[2]
          if x >= x1 and x <= x2 and y >= y1 and y <= y2 then
            L[#L + 1] = "\\fill[dg paper dot] (" .. fmt(x) .. "," .. fmt(y) .. ") circle[radius=0.6pt];"
          end
        end
      end
    end
  end
  return L
end

-- Projektion einer Einzelansicht aus den Optionen
function Scene:make_projection()
  local o = self.o
  local pr = trim(o.projection or "isometric")
  local P
  local normalized = bool(o.normalized, true)
  if pr == "isometric" then
    local M, v = orthoview({1, -1, 1})
    if normalized then local k = 1 / sqrt(2 / 3); M = {vmul(k, M[1]), vmul(k, M[2])} end
    P = parallel(M, {0, 0}, kernel(M))
  elseif pr == "dimetric" then
    local M, v = orthoview({1 / 3, -sqrt(7) / 3, 1 / 3})
    if normalized then local k = 1 / sqrt(8 / 9); M = {vmul(k, M[1]), vmul(k, M[2])} end
    P = parallel(M, {0, 0}, kernel(M))
  elseif pr == "trimetric" or pr == "orthographic" or pr == "view" then
    local az, el = View.angles(o.view, pr == "trimetric" and -30 or -60, pr == "trimetric" and 25 or 30)
    az, el = az * pi / 180, el * pi / 180
    local M = orthoview({cos(el) * cos(az), cos(el) * sin(az), sin(el)})
    P = parallel(M, {0, 0}, kernel(M))
  elseif pr == "cavalier" or pr == "cabinet" or pr == "oblique" then
    local ang = num(o.angle, 45) * pi / 180
    local q = num(o.factor, pr == "cavalier" and 1 or 0.5)
    local M = {{1, q * cos(ang), 0}, {0, q * sin(ang), 1}}
    P = parallel(M, {0, 0}, kernel(M))
  elseif pr == "military" or pr == "planometric" then
    local ang = num(o.angle, 30) * pi / 180
    local q = num(o.factor, 1)
    -- Grundriss unverzerrt gedreht, Hoehen senkrecht
    local M = {{cos(ang), -sin(ang), 0}, {sin(ang), cos(ang), q}}
    -- x nach rechts unten, y nach rechts oben
    M = {{cos(-ang), cos(pi / 2 - ang), 0}, {sin(-ang), sin(pi / 2 - ang), q}}
    P = parallel(M, {0, 0}, kernel(M))
  elseif pr == "pohlke" or pr == "axonometric" then
    local G = groups(o.axes or "(1,0) (0.5,0.4) (0,1)")
    local ex, ey, ez = numlist(G[1]), numlist(G[2]), numlist(G[3])
    local M = {{ex[1], ey[1], ez[1]}, {ex[2], ey[2], ez[2]}}
    local n = kernel(M)
    if bool(o["from below"], false) then n = vmul(-1, n) end
    P = parallel(M, {0, 0}, n)
  elseif pr == "cotated" or pr == "top" then
    local M = {{1, 0, 0}, {0, 1, 0}}
    P = parallel(M, {0, 0}, {0, 0, 1})
    self.cotated = (pr == "cotated")
  elseif pr == "none" then
    P = parallel({{1, 0, 0}, {0, 1, 0}}, {0, 0}, {0, 0, 1})
  elseif pr == "front" then
    P = parallel({{1, 0, 0}, {0, 0, 1}}, {0, 0}, {0, -1, 0})
  elseif pr == "perspective" or pr == "central" then
    local E = self:point(o.eye or "6,-9,4")
    local Tg
    if o.target then Tg = self:point(o.target) else
      local x = self.ext
      Tg = {(x[1] + x[4]) / 2, (x[2] + x[5]) / 2, (x[3] + x[6]) / 2}
    end
    local w = vsub(Tg, E)
    if bool(o["vertical picture"], true) then w[3] = 0 end
    if vnorm(w) < 1e-9 then w = {0, 1, 0} end
    local d = num(o.distance, vnorm(vsub(Tg, E)))
    P = central(E, w, d)
  else
    warn("unknown projection '" .. pr .. "'")
    local M = orthoview({1, -1, 1})
    P = parallel(M, {0, 0}, kernel(M))
  end
  P.name = pr
  return P
end

-- Perspektive: Horizont, Hauptpunkt, Distanzpunkte, Fluchtpunkte
function Scene:perspective_extras(proj, out, pre)
  local o = self.o
  local bb = out.bb
  local lab = DG.lang == "en" and {H = "P", D = "D", F = "V", h = "h"} or {H = "H", D = "D", F = "F", h = "h"}
  local res = {}
  local function horizonline()
    local w = proj.w
    local wh = {w[1], w[2], 0}
    if vnorm(wh) < 1e-9 then return nil end
    wh = vunit(wh)
    local x1, y1 = proj.vp(wh)
    local c, s = cos(0.5), sin(0.5)
    local w2 = {c * wh[1] - s * wh[2], s * wh[1] + c * wh[2], 0}
    local x2, y2 = proj.vp(w2)
    if not x1 or not x2 then return nil end
    return {x1, y1}, {x2 - x1, y2 - y1}
  end
  local L = {}
  -- Fluchtpunkte der Kantenrichtungen
  local vpl = {}
  local function on(k) return o[k] ~= nil and o[k] ~= "false" and o[k] ~= "none" end
  if on("vanishing points") or on("vanishing lines") then
    local dirs = {}
    for _, e in ipairs(self.edges) do
      if e.solid.show and not e.smooth then
        local d = vunit(vsub(e.b, e.a))
        local z = vdot(d, proj.w)
        if z < 0 then d = vmul(-1, d); z = -z end
        local axisonly = (o["vanishing points"] == "axes" or o["vanishing lines"] == "axes")
        local isaxis = max(abs(d[1]), abs(d[2]), abs(d[3])) > 1 - 1e-9
        if z > num(o["vanishing min"], 0.05) and (isaxis or not axisonly) then
          local found
          for _, D in ipairs(dirs) do if vdot(D.d, d) > 1 - 1e-6 then found = D end end
          if not found then found = {d = d, edges = {}}; dirs[#dirs + 1] = found end
          found.edges[#found.edges + 1] = e
        end
      end
    end
    local lim = num(o["vanishing limit"], 4) * self.size * proj.d / max(vnorm(vsub(proj.E, {(self.ext[1] + self.ext[4]) / 2, (self.ext[2] + self.ext[5]) / 2, (self.ext[3] + self.ext[6]) / 2})), 1e-9)
    for _, D in ipairs(dirs) do
      local x, y = proj.vp(D.d)
      if x and abs(x) < lim and abs(y) < lim then
        vpl[#vpl + 1] = {x = x, y = y, D = D}
      end
    end
  end
  for _, v in ipairs(self.vps) do
    if v.show then
      local x, y = proj.vp(v.dir)
      if x then vpl[#vpl + 1] = {x = x, y = y, name = v.o.name, xs = v.xs, D = {edges = {}}, o = v.o} end
    end
  end
  if on("vanishing lines") then
    for _, v in ipairs(vpl) do
      for _, e in ipairs(v.D.edges or {}) do
        local ax, ay = proj.map(e.a)
        local bx, by = proj.map(e.b)
        local da = (ax - v.x) ^ 2 + (ay - v.y) ^ 2
        local db = (bx - v.x) ^ 2 + (by - v.y) ^ 2
        local px, py = ax, ay
        if db > da then px, py = bx, by end
        pre[#pre + 1] = "\\draw[dg vanishing line] " .. out:pt(px, py) .. "--" .. out:pt(v.x, v.y) .. ";"
      end
    end
  end
  for i, v in ipairs(vpl) do
    out:add("\\fill[dg vanishing point" .. (v.xs or "") .. "] " .. out:pt(v.x, v.y) .. " circle[radius=1.4pt];")
    local nm = v.name or ("$" .. lab.F .. "_{" .. i .. "}$")
    out:add("\\node[dg label, " .. labelopt(v.o, v.y < -1e-6 and "north" or "south", nm, "V" .. i) .. "] at (" .. fmt(v.x) .. "," .. fmt(v.y) .. ") {" .. nm .. "};")
    out:add("\\coordinate (dg-V" .. i .. ") at (" .. fmt(v.x) .. "," .. fmt(v.y) .. ");")
  end
  -- Hauptpunkt
  local hx, hy = 0, 0
  out:add("\\coordinate (dg-H) at (0,0);")
  if bool(o["principal point"], false) or bool(o["distance points"], false) then
    out:add("\\fill[dg vanishing point] " .. out:pt(0, 0) .. " circle[radius=1.4pt];")
    out:add("\\node[dg label, " .. labelopt(nil, "south", lab.H, "H") .. "] at (0,0) {$" .. lab.H .. "$};")
  end
  if bool(o["distance points"], false) or bool(o["distance circle"], false) then
    local d = proj.d
    if bool(o["distance points"], false) then
      for i, sx in ipairs({-1, 1}) do
        out:add("\\fill[dg vanishing point] " .. out:pt(sx * d, 0) .. " circle[radius=1.4pt];")
        out:add("\\node[dg label, " .. labelopt(nil, "south", lab.D .. i, "D" .. i) .. "] at (" .. fmt(sx * d) .. ",0) {$" .. lab.D .. "_{" .. i .. "}$};")
        out:add("\\coordinate (dg-D" .. i .. ") at (" .. fmt(sx * d) .. ",0);")
      end
    end
    if bool(o["distance circle"], false) then
      out:add("\\draw[dg horizon] (0,0) circle[radius=" .. fmt(d) .. "];")
    end
  end
  if bool(o.horizon, false) then
    local p, dd = horizonline()
    if p then
      local len = sqrt(dd[1] ^ 2 + dd[2] ^ 2)
      dd = {dd[1] / len, dd[2] / len}
      -- ueber das ganze Bild
      local b = out.bb
      local m = 0.6
      local tmin, tmax = math.huge, -math.huge
      for _, c in ipairs({{b[1] - m, b[2] - m}, {b[3] + m, b[2] - m}, {b[1] - m, b[4] + m}, {b[3] + m, b[4] + m}}) do
        local t = (c[1] - p[1]) * dd[1] + (c[2] - p[2]) * dd[2]
        tmin, tmax = min(tmin, t), max(tmax, t)
      end
      local a1 = {p[1] + tmin * dd[1], p[2] + tmin * dd[2]}
      local a2 = {p[1] + tmax * dd[1], p[2] + tmax * dd[2]}
      pre[#pre + 1] = "\\draw[dg horizon] (" .. fmt(a1[1]) .. "," .. fmt(a1[2]) .. ")--(" .. fmt(a2[1]) .. "," .. fmt(a2[2]) .. ") node[dg label, " .. labelopt(nil, "south east", lab.h, "h") .. "] {$" .. lab.h .. "$};"
    end
  end
  if bool(o["ground line"], false) then
    -- Bild der Bodenebene in der Bildebene (Grundlinie)
    local w = proj.w
    local E = proj.E
    local g = self.ground or 0
    -- Punkt der Bildebene mit Hoehe g: E + d*w + t*u, Hoehe = E.z + d*w.z + t*u.z
    local u = proj.u
    if abs(u[3]) > 1e-9 then
      local t = (g - E[3] - proj.d * w[3]) / u[3]
      local y = t
      local b = out.bb
      pre[#pre + 1] = "\\draw[dg horizon] (" .. fmt(b[1] - 0.6) .. "," .. fmt(y) .. ")--(" .. fmt(b[3] + 0.6) .. "," .. fmt(y) .. ") node[dg label, " .. labelopt(nil, "south east", "g") .. "] {$g$};"
    end
  end
end

-- Kotierte Projektion: Gelaende, Profile, Graduierung, Hoehenlinien von Ebenen
function Scene:cotated_extras(out, proj)
  local o = self.o
  for _, T in ipairs(self.terrains) do
    if T.show then
      for _, c in ipairs(T.contours) do
        local S = c.samples
        local st = "dg contour" .. (T.o.style and (", " .. T.o.style) or "") .. T.xs
        local major = T.o.major and num(T.o.major, 0) or 0
        if major > 0 and abs(c.h / major - floor(c.h / major + 0.5)) < 1e-9 then st = st .. ", dg contour major" end
        out:add("\\draw[" .. st .. "] " .. out:path(S) .. (c.closed and "--cycle" or "") .. ";")
        if bool(T.o["contour labels"], true) then
          local m = S[floor(#S / 2) + 1]
          local m2 = S[min(#S, floor(#S / 2) + 2)]
          local ang = atan2(m2[2] - m[2], m2[1] - m[1]) * 180 / pi
          if ang > 90 then ang = ang - 180 elseif ang < -90 then ang = ang + 180 end
          out:add("\\node[dg contour label, rotate=" .. fmt(ang) .. "] at " .. out:pt(m[1], m[2]) .. " {\\dgHeight{" .. fmt(c.h) .. "}};")
        end
      end
    end
  end
  for _, Pf in ipairs(self.profiles) do
    if Pf.show then
      local A, B = Pf.a, Pf.b
      local dx, dy = B[1] - A[1], B[2] - A[2]
      local L = sqrt(dx * dx + dy * dy)
      local t = {dx / L, dy / L}
      local nr = {t[2], -t[1]}   -- rechts von A->B
      if Pf.o.side == "left" then nr = {-t[2], t[1]} end
      -- Schnittpunkte
      local pts = {}
      local terr = self.terrains
      for _, T in ipairs(terr) do
        if (not Pf.o.of) or Pf.o.of == T.name then
          for _, c in ipairs(T.contours) do
            local S = c.samples
            local m = #S
            local last = c.closed and m or m - 1
            for i = 1, last do
              local p, q = S[i], S[i % m + 1]
              local fx, fy = q[1] - p[1], q[2] - p[2]
              local den = cross2(dx, dy, fx, fy)
              if abs(den) > 1e-12 then
                local s = cross2(p[1] - A[1], p[2] - A[2], fx, fy) / den
                local u = cross2(p[1] - A[1], p[2] - A[2], dx, dy) / den
                if s >= 0 and s <= 1 and u >= 0 and u < 1 then
                  pts[#pts + 1] = {s = s * L, h = c.h, x = A[1] + s * dx, y = A[2] + s * dy}
                end
              end
            end
          end
        end
      end
      table.sort(pts, function(a, b) return a.s < b.s end)
      -- Lage des Profils
      local maxoff = 0
      for _, T in ipairs(terr) do
        for _, c in ipairs(T.contours) do
          for _, p in ipairs(c.samples) do
            maxoff = max(maxoff, (p[1] - A[1]) * nr[1] + (p[2] - A[2]) * nr[2])
          end
        end
      end
      local off = num(Pf.o.offset, maxoff + 0.8)
      local ex = num(Pf.o.exaggeration, 1) * num(Pf.o["vertical scale"], 1)
      local hmin, hmax = math.huge, -math.huge
      for _, p in ipairs(pts) do hmin, hmax = min(hmin, p.h), max(hmax, p.h) end
      if hmin == math.huge then hmin, hmax = 0, 1 end
      local base = num(Pf.o.base, hmin)
      local top = max(hmax, base)
      -- Profil steht auf seiner Grundlinie, die Hoehen zeigen zum Plan hin
      local function P2(s, h)
        local k = off + (top - h) * ex
        return {A[1] + t[1] * s + nr[1] * k, A[2] + t[2] * s + nr[2] * k}
      end
      local xs = Pf.xs
      -- Schnittlinie im Plan
      out:add("\\draw[dg section line" .. xs .. "] " .. out:pt(A[1], A[2]) .. "--" .. out:pt(B[1], B[2]) .. ";")
      local na, nb = Pf.o.names and namelist(Pf.o.names)[1] or nil, Pf.o.names and namelist(Pf.o.names)[2] or nil
      if na then
        out:add("\\node[dg label, " .. labelopt(Pf.o, anchor_for(-t[1], -t[2]), na) .. "] at " .. out:pt(A[1], A[2]) .. " {$" .. na .. "$};")
        out:add("\\node[dg label, " .. labelopt(Pf.o, anchor_for(t[1], t[2]), nb) .. "] at " .. out:pt(B[1], B[2]) .. " {$" .. nb .. "$};")
      end
      -- Hoehenlinien des Profils
      local levels = {}
      local seen = {}
      for _, p in ipairs(pts) do if not seen[p.h] then seen[p.h] = true; levels[#levels + 1] = p.h end end
      table.sort(levels)
      if not seen[base] then table.insert(levels, 1, base) end
      for _, h in ipairs(levels) do
        local a, b = P2(0, h), P2(L, h)
        out:add("\\draw[dg profile grid" .. xs .. "] " .. out:pt(a[1], a[2]) .. "--" .. out:pt(b[1], b[2]) .. ";")
        out:add("\\node[dg contour label, anchor=" .. anchor_for(-t[1], -t[2]) .. "] at " .. out:pt(a[1], a[2]) .. " {\\dgHeight{" .. fmt(h) .. "}};")
      end
      -- Ordnungslinien
      if bool(Pf.o.projectors, true) then
        for _, p in ipairs(pts) do
          local q = P2(p.s, p.h)
          out:add("\\draw[dg projector" .. xs .. "] " .. out:pt(p.x, p.y) .. "--" .. out:pt(q[1], q[2]) .. ";")
        end
      end
      -- Profil
      if #pts >= 2 then
        local Q = {}
        for _, p in ipairs(pts) do local q = P2(p.s, p.h); Q[#Q + 1] = "(" .. fmt(q[1]) .. "," .. fmt(q[2]) .. ")"; out:pt(q[1], q[2]) end
        local smooth = bool(Pf.o.smooth, true)
        if bool(Pf.o.fill, true) then
          local a, b = P2(pts[1].s, base), P2(pts[#pts].s, base)
          if smooth then
            out:add("\\fill[dg profile fill" .. xs .. "] (" .. fmt(a[1]) .. "," .. fmt(a[2]) .. ")--plot[smooth, tension=0.5] coordinates {" .. table.concat(Q, " ") .. "}--(" .. fmt(b[1]) .. "," .. fmt(b[2]) .. ")--cycle;")
          else
            out:add("\\fill[dg profile fill" .. xs .. "] (" .. fmt(a[1]) .. "," .. fmt(a[2]) .. ")--" .. table.concat(Q, "--") .. "--(" .. fmt(b[1]) .. "," .. fmt(b[2]) .. ")--cycle;")
          end
        end
        if smooth then
          out:add("\\draw[dg profile" .. xs .. "] plot[smooth, tension=0.5] coordinates {" .. table.concat(Q, " ") .. "};")
        else
          out:add("\\draw[dg profile" .. xs .. "] " .. table.concat(Q, "--") .. ";")
        end
        for _, p in ipairs(pts) do
          local q = P2(p.s, p.h)
          out:add("\\fill[dg point" .. xs .. "] " .. out:pt(q[1], q[2]) .. " circle[radius=0.9pt];")
        end
      end
      -- Werte
      DG.values["profile"] = pts
    end
  end
  for _, G in ipairs(self.grads) do
    if G.show then
      local A, B = G.a, G.b
      local step = num(G.o.step, 1)
      local xs = G.xs
      out:add("\\draw[dg line" .. xs .. "] " .. out:pt(A[1], A[2]) .. "--" .. out:pt(B[1], B[2]) .. ";")
      local h1, h2 = A[3], B[3]
      if abs(h2 - h1) > 1e-9 then
        local lo, hi = min(h1, h2), max(h1, h2)
        local k = math.ceil(lo / step - 1e-9)
        local dx, dy = B[1] - A[1], B[2] - A[2]
        local L = sqrt(dx * dx + dy * dy)
        local nx, ny = -dy / L, dx / L
        while k * step <= hi + 1e-9 do
          local h = k * step
          local t = (h - h1) / (h2 - h1)
          local x, y = A[1] + t * dx, A[2] + t * dy
          out:add("\\draw[dg tick" .. xs .. "] " .. out:pt(x - 0.08 * nx, y - 0.08 * ny) .. "--" .. out:pt(x + 0.08 * nx, y + 0.08 * ny) .. ";")
          if bool(G.o.labels, true) then
            out:add("\\node[dg contour label, anchor=" .. anchor_for(nx, ny) .. "] at " .. out:pt(x + 0.08 * nx, y + 0.08 * ny) .. " {\\dgHeight{" .. fmt(h) .. "}};")
          end
          k = k + 1
        end
        -- Intervall (Abstand zweier Hoehenmarken) und Neigung
        local interval = step * L / abs(h2 - h1)
        DG.values["interval"] = interval
        DG.values["slope angle"] = atan(abs(h2 - h1) / L) * 180 / pi
      end
    end
  end
  for _, Pc in ipairs(self.planecont) do
    if Pc.show then
      local P = Pc.P
      local step = num(Pc.o.step, 1)
      local xs = Pc.xs
      local N = vcross(vsub(P[2], P[1]), vsub(P[3], P[1]))
      if abs(N[3]) > 1e-12 then
        -- Bereich: Vieleck der gegebenen Punkte
        local lo, hi = math.huge, -math.huge
        for _, p in ipairs(P) do lo, hi = min(lo, p[3]), max(hi, p[3]) end
        out:add("\\draw[dg line" .. xs .. "] " .. out:path(P) .. "--cycle;")
        local k = math.ceil(lo / step - 1e-9)
        while k * step <= hi + 1e-9 do
          local h = k * step
          local X = {}
          for i = 1, #P do
            local a, b = P[i], P[i % #P + 1]
            if (a[3] - h) * (b[3] - h) <= 0 and abs(b[3] - a[3]) > 1e-12 then
              local t = (h - a[3]) / (b[3] - a[3])
              local q = vlerp(a, b, t)
              local dup = false
              for _, x in ipairs(X) do if abs(x[1] - q[1]) < 1e-9 and abs(x[2] - q[2]) < 1e-9 then dup = true end end
              if not dup then X[#X + 1] = q end
            end
          end
          if #X >= 2 then
            out:add("\\draw[dg contour" .. xs .. "] " .. out:pt(X[1][1], X[1][2]) .. "--" .. out:pt(X[2][1], X[2][2]) .. " node[dg contour label, pos=1, anchor=west] {\\dgHeight{" .. fmt(h) .. "}};")
          end
          k = k + 1
        end
        -- Falllinie durch den Schwerpunkt
        if bool(Pc.o["slope line"], true) then
          local C = centroid3(P)
          local g = {-N[1] / N[3], -N[2] / N[3]}   -- Gradient der Hoehe
          local gl = sqrt(g[1] ^ 2 + g[2] ^ 2)
          if gl > 1e-12 then
            local u = {g[1] / gl, g[2] / gl}
            local len = num(Pc.o["slope length"], 0.8)
            local a = {C[1] - u[1] * len / 2, C[2] - u[2] * len / 2}
            local b = {C[1] + u[1] * len / 2, C[2] + u[2] * len / 2}
            out:add("\\draw[dg slope line" .. xs .. "] " .. out:pt(a[1], a[2]) .. "--" .. out:pt(b[1], b[2]) .. ";")
            DG.values["plane slope"] = atan(gl) * 180 / pi
            DG.values["plane interval"] = step / gl
          end
        end
      end
    end
  end
end

-- Roof heights in cotated view
function Scene:roof_heights(out, proj)
  for _, S in ipairs(self.solids) do
    if S.show and S.skel and bool(S.o.heights, false) then
      local seen = {}
      local tf = S.tf or function(p) return p end
      for _, ar in ipairs(S.skel.arcs) do
        for _, q in ipairs({ar[1], ar[2]}) do
          local p = tf({q[1], q[2], q[3] + S.h0})
          local key = string.format("%.4f;%.4f", p[1], p[2])
          if q[3] < 1e-9 and not bool(S.o["eave heights"], false) then seen[key] = true end
          if not seen[key] and S.skelclip and not inpoly(q[1], q[2], S.skelclip) then seen[key] = true end
          if not seen[key] then
            seen[key] = true
            local x, y = proj.map(p)
            out:add("\\node[dg height label" .. S.xs .. "] at " .. out:pt(x, y) .. " {\\dgHeight{" .. fmt(p[3]) .. "}};")
          end
        end
      end
    end
  end
end

-- Zeichnungen der Bibliotheken in einer Ansicht
function Scene:view_extras(view, out, pre)
  for _, d in ipairs(self.viewdraws) do
    if d.show and inview(d.o, view) then d.f(view, out, d.xs, pre) end
  end
  for _, h in ipairs(DG.viewhooks) do h(self, view, out, pre) end
end

-- alle Schritte als Folge von Bildern gleicher Groesse
function Scene:render_steps()
  self:build()
  local n = self.maxstep
  local mode = trim(tostring(self.o.steps))
  local first = num(self.o["first step"], n > 0 and 1 or 0)
  if n < 1 then return self:render() end
  local T, bb = {}, {math.huge, math.huge, -math.huge, -math.huge}
  for k = first, n do
    local sc = setmetatable({rawopts = self.rawopts .. ",step=" .. k, objs = self.objs}, Scene)
    sc:build()
    T[#T + 1] = {k, sc:render()}
    for i = 1, 2 do bb[i] = min(bb[i], sc.bb[i]); bb[i + 2] = max(bb[i + 2], sc.bb[i + 2]) end
    self.mainproj, self.views = sc.mainproj, sc.views
  end
  local m = 0.4 / num(self.o.scale, 1)
  local box = "\\path[use as bounding box] (" .. fmt(bb[1] - m) .. "," .. fmt(bb[2] - m) .. ") rectangle (" .. fmt(bb[3] + m) .. "," .. fmt(bb[4] + m) .. ");\n\\end{tikzpicture}"
  local R = {}
  for i, t in ipairs(T) do
    local body = t[2]:gsub("\\end{tikzpicture}$", function() return box end)
    R[i] = "\\dgStepFrame{" .. t[1] .. "}{" .. n .. "}{%\n" .. body .. "}%"
  end
  if mode == "beamer" then return "\\dgStepsBeamer\n" .. table.concat(R, "\n") end
  return table.concat(R, "\n")
end

-- Hauptfunktion: Szene zeichnen
function Scene:render()
  local o = self.o
  local out = newout()
  local pre = {}
  local pr = trim(o.projection or "isometric")
  local fillopt = o.fill
  local views = {}
  self.cotated = false
  if pr == "multiview" or pr == "monge" then
    -- Mehrtafelprojektion
    local third = (o.arrangement == "american" or o.arrangement == "third angle")
    local sign = third and -1 or 1
    local gap = num(o.gap, 1)
    local pts = self:allpoints()
    local x0, x1, y0, y1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge
    for _, p in ipairs(pts) do
      x0, x1 = min(x0, p[1]), max(x1, p[1]); y0, y1 = min(y0, p[2]), max(y1, p[2]); z0, z1 = min(z0, p[3]), max(z1, p[3])
    end
    local gx, gy, gz = gap, gap, gap
    if o.gaps then local G = numlist(o.gaps); gx, gy, gz = G[1] or gap, G[2] or gap, G[3] or gap end
    local zp = third and (z1 + gz) or (z0 - gz)
    local yp = third and (y0 - gy) or (y1 + gy)
    if o["pi1"] then zp = num(o["pi1"], zp) end
    if o["pi2"] then yp = num(o["pi2"], yp) end
    local front = mkview({{1, 0, 0}, {0, 0, 1}}, {0, -zp}, third and {0, 1, 0} or {0, -1, 0}, third and -yp or yp, {0, 1, 0}, 2)
    front.name = "front"
    local vlist = namelist(o.views or (third and "front,top,right" or "front,top,left"))
    local byname = {front = front}
    local xside = third and (x1 + gx) or (x1 + gx)
    for _, vn in ipairs(vlist) do
      if vn ~= "front" then
        local V
        if vn == "top" then
          V = auxof(front, {0, 0}, {1, 0}, {0, third and 1 or -1}, sign, 1)
        elseif vn == "bottom" then
          V = auxof(front, {0, 0}, {1, 0}, {0, third and -1 or 1}, sign, 5)
        elseif vn == "left" then
          if third then V = auxof(front, {x0 - gx, 0}, {0, 1}, {-1, 0}, sign, 3)
          else V = auxof(front, {x1 + gx, 0}, {0, 1}, {1, 0}, sign, 3) end
        elseif vn == "right" then
          if third then V = auxof(front, {x1 + gx, 0}, {0, 1}, {1, 0}, sign, 3)
          else V = auxof(front, {x0 - gx, 0}, {0, 1}, {-1, 0}, sign, 3) end
        end
        if V then V.name = vn; byname[vn] = V end
      end
    end
    -- Reihenfolge: front zuerst
    local ordered = {front}
    for _, vn in ipairs(vlist) do if vn ~= "front" and byname[vn] then ordered[#ordered + 1] = byname[vn] end end
    -- Seitenrisse
    local nextk = 4
    for _, A in ipairs(self.auxviews) do
      local oo = A.o
      local function makeaux(baseV, mode, arg, k)
        local tdir, nd
        if mode == "parallel" or mode == "perpendicular" then
          local L = namelist(arg)
          local p1, p2 = self:point(L[1]), self:point(L[2])
          local ax, ay = baseV.L(p1)
          local bx, by = baseV.L(p2)
          local dx, dy = bx - ax, by - ay
          local l = sqrt(dx * dx + dy * dy)
          if l < 1e-9 then warn("auxiliary view: points coincide in base view"); return nil end
          dx, dy = dx / l, dy / l
          if mode == "parallel" then tdir = {dx, dy} else tdir = {-dy, dx} end
        elseif mode == "edge view" then
          local L = namelist(arg)
          local P1, P2, P3 = self:point(L[1]), self:point(L[2]), self:point(L[3])
          local N = vcross(vsub(P2, P1), vsub(P3, P1))
          local h = vcross(N, baseV.d)   -- Hauptlinie: in der Ebene und parallel zur Bildebene
          local hx = baseV.M[1][1] * h[1] + baseV.M[1][2] * h[2] + baseV.M[1][3] * h[3]
          local hy = baseV.M[2][1] * h[1] + baseV.M[2][2] * h[2] + baseV.M[2][3] * h[3]
          local l = sqrt(hx * hx + hy * hy)
          if l < 1e-9 then warn("auxiliary view: plane already appears as a line"); return nil end
          tdir = {-hy / l, hx / l}
        else
          local a = num(arg, 0) * pi / 180
          tdir = {cos(a), sin(a)}
        end
        local nrm = {-tdir[2], tdir[1]}
        -- Seite: weg von der Mitte aller bisherigen Ansichten
        local bx, by, nb = 0, 0, 0
        for _, p in ipairs(pts) do local x, y = baseV.L(p); bx = bx + x; by = by + y; nb = nb + 1 end
        bx, by = bx / nb, by / nb
        local gxs, gys, ng = 0, 0, 0
        for _, V in ipairs(ordered) do
          for _, p in ipairs(pts) do local x, y = V.L(p); gxs = gxs + x; gys = gys + y; ng = ng + 1 end
        end
        gxs, gys = gxs / ng, gys / ng
        local side = oo.side and num(oo.side, 1) or nil
        if side then
          if side < 0 then nrm = {-nrm[1], -nrm[2]} end
        elseif (bx - gxs) * nrm[1] + (by - gys) * nrm[2] < 0 then
          nrm = {-nrm[1], -nrm[2]}
        end
        if (oo.side == nil) and abs((bx - gxs) * nrm[1] + (by - gys) * nrm[2]) < 1e-9 then
          -- keine Vorzugsrichtung: nach rechts/unten
          if nrm[1] + (-nrm[2]) * 0.5 < 0 then nrm = {-nrm[1], -nrm[2]} end
        end
        tdir = {nrm[2], -nrm[1]}
        local mx = -math.huge
        for _, p in ipairs(pts) do local x, y = baseV.L(p); mx = max(mx, x * nrm[1] + y * nrm[2]) end
        local dist = num(oo.distance, gap)
        local s = mx + dist
        local F0 = {nrm[1] * s, nrm[2] * s}
        local V = auxof(baseV, F0, tdir, nrm, sign, k)
        return V
      end
      local base = byname[trim(oo.of or "top")]
      if not base then warn("auxiliary view: unknown base view '" .. tostring(oo.of) .. "'") else
        local mode, arg
        for _, m in ipairs({"parallel", "perpendicular", "edge view", "angle", "true shape", "true length"}) do
          if oo[m] then mode, arg = m, oo[m] end
        end
        if mode == "true length" then mode = "parallel" end
        if mode == "true shape" then
          local k1 = floor(num(oo.name, nextk))
          local V1 = makeaux(base, "edge view", arg, k1)
          if V1 then
            V1.name = tostring(k1); byname[tostring(k1)] = V1; V1.aux = A; ordered[#ordered + 1] = V1
            -- zweiter Riss parallel zum Bild der Ebene
            local L = namelist(arg)
            local best, bi, bj = -1, 1, 2
            for i = 1, #L do
              for j = i + 1, #L do
                local ax, ay = V1.L(self:point(L[i]))
                local bx, by = V1.L(self:point(L[j]))
                local d = (ax - bx) ^ 2 + (ay - by) ^ 2
                if d > best then best, bi, bj = d, i, j end
              end
            end
            local V2 = makeaux(V1, "parallel", L[bi] .. "," .. L[bj], k1 + 1)
            if V2 then V2.name = tostring(k1 + 1); byname[V2.name] = V2; V2.aux = A; ordered[#ordered + 1] = V2 end
            nextk = k1 + 2
          end
        else
          local k = floor(num(oo.name, nextk))
          local V = makeaux(base, mode or "angle", arg or "0", k)
          if V then
            V.name = tostring(k); byname[V.name] = V; V.aux = A; ordered[#ordered + 1] = V
            nextk = max(nextk, k + 1)
          end
        end
      end
    end
    -- Loesungsansichten
    local solv = {}
    for _, vn in ipairs(namelist(o["solution views"] or "")) do solv[vn] = true end
    local hidev = {}
    for _, vn in ipairs(namelist(o["hide views"] or "")) do hidev[vn] = true end
    -- Zeichnen
    local fill = bool(fillopt, false) or self.shadows
    local extras = {}
    for _, l in ipairs(self:rayseg()) do extras[#extras + 1] = l end
    for _, l in ipairs(self:axessegs()) do extras[#extras + 1] = l end
    local foldstyle = "dg fold"
    for _, V in ipairs(ordered) do
      local isSol = solv[V.name] or solv[tostring(V.k)]
      local show = not hidev[V.name] and not hidev[tostring(V.k)]
      if V.aux and not V.aux.show then show = false end
      if isSol and not self.solutions then show = false end
      if show then
        local sub = newout()
        for _, h in ipairs(DG.backhooks) do h(self, V, sub) end
        self:render_view(V, sub, {fill = fill, facecolor = "white", extrasegs = extras})
        self:view_extras(V, sub, pre)
        local xs = isSol and ", dg solution" or ""
        if V.aux then xs = xs .. V.aux.xs end
        if xs ~= "" then
          out:add("\\begin{scope}[every path/.append style={" .. xs:sub(3) .. "}]")
        end
        for _, l in ipairs(sub.lines) do out.lines[#out.lines + 1] = l end
        for k = 1, 4 do
          if k <= 2 then out.bb[k] = min(out.bb[k], sub.bb[k]) else out.bb[k] = max(out.bb[k], sub.bb[k]) end
        end
        local sufx = (o["coordinate names"] == "plain" and V.k == 2) and "" or ("-" .. V.k)
        local lsub = newout()
        self:points_out(V, lsub, V.k, sufx)
        for _, l in ipairs(lsub.lines) do out.lines[#out.lines + 1] = l end
        if xs ~= "" then out:add("\\end{scope}") end
        V.shown = true
      end
      V.solution = isSol
    end
    -- Rissachsen
    local showfold = bool(o["fold lines"], true)
    local foldlab = bool(o["fold labels"], true)
    local margin = num(o["fold margin"], 0.5)
    local function extent_along(V, t, F0)
      local lo, hi = math.huge, -math.huge
      for _, p in ipairs(pts) do
        local x, y = V.L(p)
        local s = (x - F0[1]) * t[1] + (y - F0[2]) * t[2]
        lo, hi = min(lo, s), max(hi, s)
      end
      return lo, hi
    end
    local corner = nil
    for _, V in ipairs(ordered) do
      if V.parent and (V.shown or V.solution) then
        local lo1, hi1 = extent_along(V, V.t, V.F0)
        local lo2, hi2 = extent_along(V.parent, V.t, V.F0)
        local lo, hi = min(lo1, lo2) - margin, max(hi1, hi2) + margin
        -- Hauptrisse: Achsen bis zur Ecke verlaengern
        if V.parent == front and not V.aux then
          if abs(V.t[2]) < 1e-9 then
            for _, W in ipairs(ordered) do
              if W.parent == front and not W.aux and abs(W.t[1]) < 1e-9 then
                local s = (W.F0[1] - V.F0[1]) * V.t[1]
                lo, hi = min(lo, s), max(hi, s)
              end
            end
          else
            for _, W in ipairs(ordered) do
              if W.parent == front and not W.aux and abs(W.t[2]) < 1e-9 then
                local s = (W.F0[2] - V.F0[2]) * V.t[2]
                lo, hi = min(lo, s), max(hi, s)
              end
            end
          end
        end
        local a = {V.F0[1] + lo * V.t[1], V.F0[2] + lo * V.t[2]}
        local b = {V.F0[1] + hi * V.t[1], V.F0[2] + hi * V.t[2]}
        V.foldA, V.foldB = a, b
        if showfold then
          local k1, k2 = min(V.k, V.parent.k), max(V.k, V.parent.k)
          local lbl = ""
          if foldlab then
            -- Beschriftung an dem Ende, das weiter links/oben liegt
            local e, other = a, b
            if b[1] < a[1] - 1e-9 or (abs(b[1] - a[1]) < 1e-9 and b[2] > a[2]) then e, other = b, a end
            local txt = "$x_{" .. k1 .. k2 .. "}$"
            if o["fold label"] then txt = o["fold label"] end
            -- Ueberdeckung mit Punktnamen: anderes Ende nehmen
            local function clash(q)
              local w, h = 0.5 / num(o.scale, 1), 0.35 / num(o.scale, 1)
              local hor = abs(a[2] - b[2]) < 1e-9
              local x1, x2 = hor and q[1] or q[1] - w, hor and q[1] + w or q[1]
              for _, bx in ipairs(self.labelboxes or {}) do
                if min(x2, bx[3]) > max(x1, bx[1]) and min(q[2] + h, bx[4]) > max(q[2], bx[2]) then return true end
              end
            end
            if clash(e) and not clash(other) then e, other = other, e end
            local dx, dy = e[1] - other[1], e[2] - other[2]
            -- Beschriftung oberhalb/links des Endes
            local anc = abs(dy) < 1e-9 and "south west" or "south east"
            lbl = "\\node[dg fold label, " .. labelopt(nil, anc, txt) .. "] at " .. out:pt(e[1], e[2]) .. " {" .. txt .. "};"
          end
          pre[#pre + 1] = "\\draw[" .. foldstyle .. "] " .. out:pt(a[1], a[2]) .. "--" .. out:pt(b[1], b[2]) .. ";"
          if lbl ~= "" then pre[#pre + 1] = lbl end
        end
      end
    end
    -- Ordnungslinien
    local projsel = {}
    local projall = o.projectors
    if projall and projall ~= "none" and projall ~= "false" then
      local L = (projall == "all" or projall == true) and self.ptorder or namelist(projall)
      projsel[#projsel + 1] = {names = L, xs = "", o = {}}
    end
    for _, pj in ipairs(self.projectors) do if pj.show then projsel[#projsel + 1] = pj end end
    local miter = o.miter or "line"
    for _, pj in ipairs(projsel) do
      local xs = pj.xs or ""
      local names = pj.names
      if #names == 1 and names[1] == "all" then names = self.ptorder end
      local only = pj.o and pj.o.views and namelist(pj.o.views) or nil
      local function wanted(V)
        if not only then return true end
        for _, n in ipairs(only) do if n == V.name or n == tostring(V.k) then return true end end
        return false
      end
      for _, nm in ipairs(names) do
        local p = self.pts[nm]
        if p then
          for _, V in ipairs(ordered) do
            if V.parent and V.shown and V.parent.shown and wanted(V) then
              local ax, ay = V.parent.L(p)
              local bx, by = V.L(p)
              pre[#pre + 1] = "\\draw[dg projector" .. xs .. "] " .. out:pt(ax, ay) .. "--" .. out:pt(bx, by) .. ";"
            end
          end
          -- Grundriss <-> Seitenriss ueber die 45-Grad-Linie
          local T, Sd = byname.top or byname.bottom, byname.left or byname.right
          if T and Sd and T.shown and Sd.shown and miter ~= "none" and (not only or wanted(Sd)) then
            local corner = {Sd.F0[1], T.F0[2]}
            local dist = front.dist(p)
            local q1 = {T.L(p)}
            local mpt = {corner[1] + T.nrm[1] * dist + Sd.nrm[1] * dist, corner[2] + T.nrm[2] * dist + Sd.nrm[2] * dist}
            local q3 = {Sd.L(p)}
            if miter == "arc" then
              local a1 = {corner[1] + T.nrm[1] * dist, corner[2] + T.nrm[2] * dist}
              local a2 = {corner[1] + Sd.nrm[1] * dist, corner[2] + Sd.nrm[2] * dist}
              local ang1 = atan2(a1[2] - corner[2], a1[1] - corner[1]) * 180 / pi
              local ang2 = atan2(a2[2] - corner[2], a2[1] - corner[1]) * 180 / pi
              if ang2 - ang1 > 180 then ang2 = ang2 - 360 elseif ang1 - ang2 > 180 then ang2 = ang2 + 360 end
              pre[#pre + 1] = "\\draw[dg projector" .. xs .. "] " .. out:pt(q1[1], q1[2]) .. "--" .. out:pt(a1[1], a1[2]) ..
                " arc[start angle=" .. fmt(ang1) .. ", end angle=" .. fmt(ang2) .. ", radius=" .. fmt(abs(dist)) .. "]--" .. out:pt(q3[1], q3[2]) .. ";"
            else
              pre[#pre + 1] = "\\draw[dg projector" .. xs .. "] " .. out:pt(q1[1], q1[2]) .. "--" .. out:pt(mpt[1], mpt[2]) .. "--" .. out:pt(q3[1], q3[2]) .. ";"
            end
          end
        end
      end
    end
    -- 45-Grad-Linie
    do
      local T, Sd = byname.top or byname.bottom, byname.left or byname.right
      if T and Sd and T.shown and Sd.shown and miter == "line" and (bool(o["miter line"], false) or #projsel > 0) then
        local corner = {Sd.F0[1], T.F0[2]}
        local dmax = 0
        for _, p in ipairs(pts) do dmax = max(dmax, abs(front.dist(p))) end
        dmax = dmax + margin
        local e = {corner[1] + (T.nrm[1] + Sd.nrm[1]) * dmax, corner[2] + (T.nrm[2] + Sd.nrm[2]) * dmax}
        pre[#pre + 1] = "\\draw[dg miter] " .. out:pt(corner[1], corner[2]) .. "--" .. out:pt(e[1], e[2]) .. ";"
      end
    end
    -- Namen der Risse
    if bool(o["view names"], false) then
      for _, V in ipairs(ordered) do
        if V.shown then
          local x1b, y1b, x2b, y2b = math.huge, math.huge, -math.huge, -math.huge
          for _, p in ipairs(pts) do local x, y = V.L(p); x1b, y1b, x2b, y2b = min(x1b, x), min(y1b, y), max(x2b, x), max(y2b, y) end
          local nm = "\\dgViewName{" .. (V.name or "") .. "}{" .. V.k .. "}"
          out:add("\\node[dg view name, anchor=north] at " .. out:pt((x1b + x2b) / 2, y1b - 0.35) .. " {" .. nm .. "};")
        end
      end
    end
    self.views = byname
    self.mainproj = front.proj
  else
    -- Einzelansicht
    local proj = self:make_projection()
    self.mainproj = proj
    local view = {proj = proj}
    local single = not (pr == "cotated" or pr == "top" or pr == "front")
    local fill
    if fillopt == nil then fill = single else fill = bool(fillopt, single) end
    if self.shadows then fill = true end
    local extras = {}
    for _, l in ipairs(self:rayseg()) do extras[#extras + 1] = l end
    local axs = self:axessegs()
    for _, l in ipairs(axs) do extras[#extras + 1] = l end
    if pr ~= "none" then
    for _, h in ipairs(DG.backhooks) do h(self, view, out) end
    self:render_view(view, out, {fill = fill, facecolor = o["face color"] or "white", extrasegs = extras})
    end
    -- Achsenbeschriftung
    for _, l in ipairs(axs) do
      local x, y = proj.map(l.b)
      local ox, oy = proj.map(l.a)
      out:add("\\node[dg axis label, " .. labelopt(self.axes and self.axes.o, anchor_for(x - ox, y - oy), l.axislabel) .. "] at " .. out:pt(x, y) .. " {$" .. l.axislabel .. "$};")
    end
    if pr == "perspective" or pr == "central" then
      local post = {}
      self:perspective_extras(proj, out, pre)
    end
    if self.cotated or pr == "top" then
      self:cotated_extras(out, proj)
      self:roof_heights(out, proj)
    end
    if pr ~= "none" then self:view_extras(view, out, pre) end
    local lsub = newout()
    if pr ~= "none" then self:points_out(view, lsub, nil, "") end
    for _, l in ipairs(lsub.lines) do out.lines[#out.lines + 1] = l end
    for k = 1, 4 do
      if k <= 2 then out.bb[k] = min(out.bb[k], lsub.bb[k]) else out.bb[k] = max(out.bb[k], lsub.bb[k]) end
    end
    self.views = {main = view}
  end
  if out.bb[1] == math.huge then out.bb = {0, 0, 0, 0} end
  for _, h in ipairs(DG.posthooks) do h(self, out, pre) end
  self.bb = out.bb
  -- Benutzer-TikZ
  local post = {}
  for _, t in ipairs(self.tikz) do
    if t.show then post[#post + 1] = t.code end
  end
  -- Papier
  local head = {}
  local tikzopts = o.tikz and stripbraces(o.tikz) or ""
  local sc = o.scale and ("scale=" .. o.scale) or ""
  local popts = "dg picture" .. (sc ~= "" and (", " .. sc) or "") .. (tikzopts ~= "" and (", " .. tikzopts) or "")
  head[#head + 1] = "\\begin{tikzpicture}[" .. popts .. "]"
  if o.paper and o.paper ~= "none" then
    local m = num(o["paper margin"], 0.5)
    local bb = {out.bb[1] - m, out.bb[2] - m, out.bb[3] + m, out.bb[4] + m}
    if o["paper size"] then
      local L = numlist(o["paper size"])
      bb = {L[1], L[2], L[3], L[4]}
    end
    local proj = self.mainproj
    if trim(o.paper) == "iso" or trim(o.paper) == "isodots" then
      -- Isopapier braucht die isometrische Abbildung
      local M = orthoview({1, -1, 1})
      local k = 1 / sqrt(2 / 3)
      M = {vmul(k, M[1]), vmul(k, M[2])}
      local pp = parallel(M, {0, 0}, kernel(M))
      if proj.kind == "parallel" and (o.projection == "isometric" or o.projection == nil) then pp = proj end
      for _, l in ipairs(paper(out, trim(o.paper), bb, num(o["paper step"], 1), pp)) do head[#head + 1] = l end
    else
      for _, l in ipairs(paper(out, trim(o.paper), bb, num(o["paper step"], 0.5), proj)) do head[#head + 1] = l end
    end
  end
  for _, l in ipairs(pre) do head[#head + 1] = l end
  for _, l in ipairs(out.lines) do head[#head + 1] = l end
  for _, l in ipairs(post) do head[#head + 1] = l end
  head[#head + 1] = "\\end{tikzpicture}"
  return table.concat(head, "\n")
end

----------------------------------------------------------------------------
-- Abschluss mit Zwischenspeicher
----------------------------------------------------------------------------
function DG.finish(file, force)
  local sc = DG.scene
  if not sc then return end
  if not DG.codehash then
    local T = {DG.version}
    for _, name in ipairs(DG.files) do
      local path = kpse and kpse.find_file and kpse.find_file(name, "lua") or nil
      local fh = path and io.open(path, "rb")
      if fh then T[#T + 1] = fh:read("*a"); fh:close() end
    end
    DG.codehash = md5.sumhexa(table.concat(T))
  end
  -- geladene Koerperarten von hhgym-solids (Bibliotheken) gehoeren zum Stand
  local nk = 0
  for _ in pairs(tsolids and tsolids.kinds or {}) do nk = nk + 1 end
  local parts = {tostring(nk), DG.version, DG.codehash, DG.defaults or "", DG.soliddefaults or "", tostring(DG.solutions), DG.lang, sc.rawopts}
  for _, obj in ipairs(sc.objs) do
    parts[#parts + 1] = obj.kind .. "\1" .. obj.opts .. "\1" .. table.concat(obj.args, "\2")
  end
  local h = md5.sumhexa(table.concat(parts, "\0"))
  local head = "% hhgym-descriptive " .. h
  local cached = false
  if not force then
    local fh = io.open(file, "r")
    if fh then
      local l = fh:read("*l"); fh:close()
      cached = (l == head)
    end
  end
  local t0 = os.clock()
  DG.places = {}
  sc:build()
  if not cached then
    local steps = sc.o.steps and trim(tostring(sc.o.steps)) or "none"
    local body
    if steps ~= "none" and steps ~= "false" then body = sc:render_steps() else body = sc:render() end
    -- Namen in pos und dist, die nirgends stehen; bei ausgeblendeten Teilen nicht pruefbar
    for _, p in ipairs(sc.partly and {} or DG.places) do
      for _, n in ipairs(p:unused()) do warn("pos/dist: there is no label " .. n .. " in this picture") end
    end
    local fh = io.open(file, "w")
    fh:write(head .. "\n" .. body .. "\n")
    fh:close()
    if texio then texio.write_nl("log", string.format("hhgym-descriptive: %s computed in %.2f s", file, os.clock() - t0)) end
  end
  if cached and not sc.mainproj then
    local pr = trim(sc.o.projection or "isometric")
    if pr ~= "multiview" and pr ~= "monge" then sc.mainproj = sc:make_projection() end
  end
  DG.store_values(sc)
  if tex and tex.sprint then tex.sprint("\\begingroup\\csname hhgym@stdcatcodes\\endcsname\\input{" .. file .. "}\\endgroup") end
end

function DG.setlang(name)
  name = trim(name or "")
  if name == "de" or name:find("german") or name:find("austrian") then DG.lang = 'de'
  else
    DG.lang = 'en'
    if tex and tex.sprint then tex.sprint("\\csname tdg@english\\endcsname") end
  end
end
DG.allpoints = {}

-- Werte
function DG.store_values(sc)
  local P = sc.mainproj
  DG.values.proj = P
end
function DG.value(what, args)
  what = trim(what)
  local sc = DG.lastscene
  if not sc then return "0" end
  local L = namelist(args or "")
  local function P(i)
    local nm = trim(L[i] or "")
    if sc.pts[nm] then return vcopy(sc.pts[nm]) end
    if DG.allpoints[nm] then return vcopy(DG.allpoints[nm]) end
    return sc:point(nm)
  end
  local r = 0
  if what == "length" or what == "distance" then r = vnorm(vsub(P(2), P(1)))
  elseif what == "x" then r = P(1)[1]
  elseif what == "y" then r = P(1)[2]
  elseif what == "z" or what == "height" then r = P(1)[3]
  elseif what == "slope" then
    local d = vsub(P(2), P(1))
    r = atan(abs(d[3]) / max(sqrt(d[1] ^ 2 + d[2] ^ 2), 1e-12)) * 180 / pi
  elseif what == "angle" then
    local a, b, c = P(1), P(2), P(3)
    local u, v = vunit(vsub(a, b)), vunit(vsub(c, b))
    r = math.acos(max(-1, min(1, vdot(u, v)))) * 180 / pi
  elseif what == "area" then
    local Q = {}
    for i = 1, #L do Q[i] = P(i) end
    r = vnorm(newell(Q)) / 2
  elseif what == "image length" then
    local pr = sc.mainproj
    if sc.views and L[3] and sc.views[L[3]] then pr = sc.views[L[3]].proj end
    if not pr then return "0" end
    local ax, ay = pr.map(P(1))
    local bx, by = pr.map(P(2))
    r = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
  elseif what == "axis angle" or what == "axis ratio" then
    local pr = sc.mainproj
    local d = ({x = {1, 0, 0}, y = {0, 1, 0}, z = {0, 0, 1}})[trim(args or "x")] or {1, 0, 0}
    if pr and pr.lin then
      local x, y = pr.lin(d)
      if what == "axis angle" then r = atan2(y, x) * 180 / pi else r = sqrt(x * x + y * y) end
    end
  elseif what == "interval" or what == "slope angle" or what == "plane slope" or what == "plane interval" then
    r = DG.values[what] or 0
  elseif what == "volume" then
    for _, S in ipairs(sc.solids) do if S.name == trim(args) then r = abs(S.vol or 0) end end
  elseif what == "roof height" then
    for _, S in ipairs(sc.solids) do if S.name == trim(args) and S.skel then r = S.skel.height end end
  elseif DG.valuehooks[what] then r = DG.valuehooks[what](sc, trim(args or ""), P, L) or 0
  else
    warn("unknown value '" .. what .. "'")
  end
  if r ~= r then r = 0 end
  return fmt(r)
end

----------------------------------------------------------------------------
-- pdfLaTeX: Wert einer Szene, deren Aufbau in einer Datei steht
----------------------------------------------------------------------------
function DG.filevalue(file, _, what, args)
  tdg, tdg_values = DG, true
  dofile(file)
  DG.scene:build()
  local pr = trim(DG.scene.o.projection or "isometric")
  if pr == "multiview" or pr == "monge" or pr == "cotated" then DG.scene:render()
  else DG.scene.mainproj = DG.scene:make_projection() end
  DG.store_values(DG.scene)
  return DG.value(what, args)
end

----------------------------------------------------------------------------
-- Bibliotheken
----------------------------------------------------------------------------
DG.internal = {
  cross2 = cross2, area2 = area2, inpoly = inpoly, clipconvex = clipconvex, clipplane = clipplane,
  triangulate = triangulate, isconvex2 = isconvex2, planecoords = planecoords, num = num, bool = bool,
  numlist = numlist, namelist = namelist, groups = groups, parsekeys = parsekeys, trim = trim,
  splittop = splittop, stripbraces = stripbraces, fmt = fmt, warn = warn, regpoly = regpoly, prism = prism,
  pyramid = pyramid, skeleton = skeleton, facets2solid = facets2solid, transform = transform, orient = orient,
  build_solid = build_solid, tikzstyle = tikzstyle, anchor_for = anchor_for, placed = placed, labelopt = labelopt, part = part,
  viewlabel = viewlabel, newout = newout, mkview = mkview, auxof = auxof, inview = inview, mathenv = mathenv,
  parallel = parallel, kernel = kernel, atan2 = atan2, roofsolid = roofsolid}
function DG.library(name)
  local file = "hhgym-descriptive-" .. name
  if DG.libs and DG.libs[name] then return end
  DG.libs = DG.libs or {}
  DG.libs[name] = true
  DG.files[#DG.files + 1] = file .. ".lua"
  require(file)(DG)
end

return DG
