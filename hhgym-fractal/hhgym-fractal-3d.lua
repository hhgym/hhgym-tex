-- hhgym-fractal-3d.lua -- Bibliothek 3d: Wuerfel-Fraktale (Menger-Schwamm),
-- Sierpinski-Koerper, raeumliche Hilbert-Kurve, raeumliche L-Systeme
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Sichtbarkeit: Die Teilkoerper werden von hinten nach vorn gezeichnet. Bei
-- Wuerfeln eines Gitters genuegt die Tiefe der Mittelpunkte; bei den
-- Sierpinski-Koerpern trennt die Ebene durch die gemeinsame Ecke je zwei
-- Teile, deshalb werden auf jeder Stufe die Teile nach der Tiefe ihrer Ecke
-- sortiert. mode=image rechnet stattdessen mit Tiefenpuffer ein Pixelbild.
return function(H)
local M = {}
local View = require('hhgym-base-view')
local floor, max, min, abs, sqrt = math.floor, math.max, math.min, math.abs, math.sqrt
local sin, cos, pi = math.sin, math.cos, math.pi
local fmt, concat = string.format, table.concat
local num, int, bool, pair, point = H.num, H.int, H.bool, H.pair, H.point
local warn, setvalue, w = H.warn, H.setvalue, H.w
local rad = pi / 180
local function dot(a, b) return a[1]*b[1] + a[2]*b[2] + a[3]*b[3] end
local function cross(a, b)
  return {a[2]*b[3] - a[3]*b[2], a[3]*b[1] - a[1]*b[3], a[1]*b[2] - a[2]*b[1]}
end
local function unit(a) local l = sqrt(dot(a, a)); return {a[1]/l, a[2]/l, a[3]/l} end

---------------------------------------------------------------------------
-- Szene: Ansicht, Farben, Ausgabe der Flaechen
---------------------------------------------------------------------------
local function scene(P, az0, el0)
  local S = {faces = {}, P = P}
  local az, el = View.angles(P.view, az0 or 30, el0 or 25)
  S.v, S.r, S.u = View.frame(az, el)
  S.size = num(P.size, 4)
  S.ox, S.oy = point(P, 1, 0, 0)
  S.cols = H.colors(P)
  -- Licht von links oben vorn (bezogen auf die Ansicht)
  local v, r, u = S.v, S.r, S.u
  local l = {}
  for i = 1, 3 do l[i] = 0.55 * v[i] - 0.45 * r[i] + 0.75 * u[i] end
  S.light = unit(l)
  S.contrast = num(P.shade, 0.55)
  function S.xy(p) return S.ox + S.size * dot(p, S.r), S.oy + S.size * dot(p, S.u) end
  -- Farbe zu Hoehe t (0..1) und Normale
  function S.color(t, n, base)
    local c = base or (#S.cols == 1 and S.cols[1] or H.palette(S.cols, t))
    local f = 1 - S.contrast * (1 - max(0, dot(n, S.light)))
    -- helle Seiten zusaetzlich etwas aufhellen
    local h = max(0, f - 0.8)
    return {c[1]*f + (1 - c[1])*h, c[2]*f + (1 - c[2])*h, c[3]*f + (1 - c[3])*h}
  end
  function S.face(poly, n, t, base)
    if dot(n, S.v) > 1e-9 then S.faces[#S.faces + 1] = {poly, S.color(t, n, base)} end
  end
  return S
end

local function flushvector(S)
  local x0, y0, x1, y1 = 1e300, 1e300, -1e300, -1e300
  w('\\tfSolidBegin')
  for _, f in ipairs(S.faces) do
    local b = {}
    for i, p in ipairs(f[1]) do
      local X, Y = H.tp(S.xy(p))
      x0, y0, x1, y1 = min(x0, X), min(y0, Y), max(x1, X), max(y1, Y)
      b[i] = (i == 1 and '\\tfM ' or '\\tfL ') .. H.c3(X) .. ' ' .. H.c3(Y) .. ' '
    end
    w(fmt('\\tfF{%s}{%s}', H.rgbstr(f[2]), concat(b)))
  end
  if #S.faces > 0 then w(fmt('\\tfB %s %s %s %s ', H.c3(x0), H.c3(y0), H.c3(x1), H.c3(y1))) end
  w('\\tfSolidEnd')
end

-- Tiefenpuffer: konvexe Polygone zeilenweise
local function flushimage(S)
  local P = S.P
  local x0, y0, x1, y1 = 1e300, 1e300, -1e300, -1e300
  local R, U, V = S.r, S.u, S.v
  local proj = {}
  for k, f in ipairs(S.faces) do
    local q = {}
    for i, p in ipairs(f[1]) do
      local a, b = dot(p, R), dot(p, U)
      q[i] = {a, b, dot(p, V)}
      x0, y0, x1, y1 = min(x0, a), min(y0, b), max(x1, a), max(y1, b)
    end
    proj[k] = q
  end
  if #proj == 0 then return end
  local ss = max(1, int(P.antialias, 2))
  local nx = max(2, int(P.pixels, 600))
  local ny = max(2, floor(nx * (y1 - y0) / (x1 - x0) + 0.5))
  local NX, NY = nx * ss, ny * ss
  local kx, ky = NX / (x1 - x0), NY / (y1 - y0)
  local zb, cb = {}, {}
  for k, q in ipairs(proj) do
    local n = #q
    for i = 1, n do q[i][1], q[i][2] = (q[i][1] - x0) * kx, (y1 - q[i][2]) * ky end
    -- Tiefe z = A x + B y + C
    local a, b, c = q[1], q[2], q[3]
    local e1, e2, f1, f2 = b[1]-a[1], b[2]-a[2], c[1]-a[1], c[2]-a[2]
    local det = e1*f2 - e2*f1
    if abs(det) > 1e-12 then
      local A = ((b[3]-a[3])*f2 - (c[3]-a[3])*e2) / det
      local B = ((c[3]-a[3])*e1 - (b[3]-a[3])*f1) / det
      local lo, hi = 1e300, -1e300
      for i = 1, n do lo, hi = min(lo, q[i][2]), max(hi, q[i][2]) end
      for y = max(0, floor(lo)), min(NY - 1, floor(hi)) do
        local yc = y + 0.5
        local xa, xb = 1e300, -1e300
        for i = 1, n do
          local s, t = q[i], q[i % n + 1]
          if (s[2] <= yc) ~= (t[2] <= yc) then
            local x = s[1] + (yc - s[2]) / (t[2] - s[2]) * (t[1] - s[1])
            xa, xb = min(xa, x), max(xb, x)
          end
        end
        if xb > xa then
          for x = max(0, floor(xa + 0.5)), min(NX - 1, floor(xb - 0.5)) do
            local z = a[3] + A * (x + 0.5 - a[1]) + B * (yc - a[2])
            local key = y * NX + x
            local old = zb[key]
            if not old or z > old then zb[key] = z; cb[key] = k end
          end
        end
      end
    end
  end
  local rows, char, inv = {}, string.char, 1 / (ss * ss)
  for j = 0, ny - 1 do
    local row = {}
    for i = 0, nx - 1 do
      local r, g, b, al = 0, 0, 0, 0
      for sj = 0, ss - 1 do for si = 0, ss - 1 do
        local k = cb[(j*ss + sj) * NX + i*ss + si]
        if k then
          local c = S.faces[k][2]
          r, g, b, al = r + c[1], g + c[2], b + c[3], al + 1
        end
      end end
      if al == 0 then row[i + 1] = '\0\0\0\0'
      else row[i + 1] = char(H.to255(r/al), H.to255(g/al), H.to255(b/al), H.to255(al*inv)) end
    end
    rows[j + 1] = concat(row)
  end
  local file = P.pngbase .. '.png'
  H.writepng(file, nx, ny, rows, true)
  local s = S.size
  w(fmt('\\tfImage{%s}{%s}{%s}{%s}{%s}', file, H.c4(S.ox + s*x0), H.c4(S.oy + s*y0),
    H.c4(S.ox + s*x1), H.c4(S.oy + s*y1)))
end

local function flush(S, limit)
  local mode = S.P.mode or 'auto'
  if mode == 'image' or (mode == 'auto' and #S.faces > limit) then flushimage(S)
  else flushvector(S) end
  setvalue('faces', #S.faces)
end

-- benannte Eckpunkte (Bildkoordinaten) fuer eigene Beschriftungen
local function anchors(S, list)
  for name, p in pairs(list) do
    local X, Y = S.xy(p)
    list[name] = fmt('\\coordinate (%s) at (%s,%s);', name, H.c4(X), H.c4(Y))
  end
  local t = {}
  for _, s in pairs(list) do t[#t + 1] = s end
  table.sort(t)
  for _, s in ipairs(t) do w(s) end
end

---------------------------------------------------------------------------
-- Wuerfel-Fraktale
---------------------------------------------------------------------------
local MASKS = {
  menger = '111101111,101000101,111101111',
  cross = '000010000,010111010,000010000',              -- 7 Wuerfel, Kreuz
  corners = '101000101,000000000,101000101',            -- Cantor-Staub
  vicsek = '101000101,000010000,101000101',             -- Ecken und Mitte
  mosely = '010111010,111101111,010111010',             -- Mosely-Schneeflocke (leicht)
}
function M.cubes(P)
  local S = scene(P, 30, 25)
  local spec = P.mask or MASKS[P.type or 'menger']
  if not spec then warn('unbekannter Typ ' .. tostring(P.type)); spec = MASKS.menger end
  -- Trennzeichen sind frei, entscheidend ist die Zahl der Ziffern (n^3)
  local digits = spec:gsub('[^01]', '')
  local n = floor((#digits) ^ (1 / 3) + 0.5)
  if n < 2 or n ^ 3 ~= #digits then
    warn('mask: n Schichten mit je n*n Zeichen 0/1 erwartet')
    digits, n = MASKS.menger:gsub('[^01]', ''), 3
  end
  local layers = {}
  for k = 0, n - 1 do layers[k + 1] = digits:sub(k * n * n + 1, (k + 1) * n * n) end
  -- Schicht 1 = unten, Zeile 1 = hinten (grosses y), wie die Maske beim Teppich
  local keep, nk = {}, 0
  for k = 0, n - 1 do for j = 0, n - 1 do for i = 0, n - 1 do
    if layers[k + 1]:sub(j * n + i + 1, j * n + i + 1) == '1' then
      keep[i + n * ((n - 1 - j) + n * k)] = true; nk = nk + 1
    end
  end end end
  local depth = max(0, int(P.depth, 2))
  while nk ^ depth > 170000 do depth = depth - 1; warn('Tiefe begrenzt auf ' .. depth) end
  local N = n ^ depth // 1 | 0
  local function filled(i, j, k)
    if i < 0 or j < 0 or k < 0 or i >= N or j >= N or k >= N then return false end
    for _ = 1, depth do
      if not keep[i % n + n * (j % n + n * (k % n))] then return false end
      i, j, k = i // n, j // n, k // n
    end
    return true
  end
  -- Schnittebene a x + b y + c z = d, behalten wird die Seite <= d
  local cut, ccol
  if P.cut and P.cut ~= '' and P.cut ~= 'none' then
    if P.cut == 'diagonal' then cut = {1, 1, 1, 1.5}
    else
      cut = H.numlist(P.cut)
      if #cut ~= 4 then warn('cut: diagonal oder {a,b,c,d}'); cut = nil end
    end
    ccol = P.cutcolor or {1, 0.6, 0.1}
    if P.bw then ccol = H.togray(ccol) end
  end
  local v = S.v
  local function range(s) -- von hinten nach vorn
    if s >= 0 then return 0, N - 1, 1 end
    return N - 1, 0, -1
  end
  local h = 1 / N
  local sg = {v[1] >= 0 and 1 or -1, v[2] >= 0 and 1 or -1, v[3] >= 0 and 1 or -1}
  local function side(p) return cut[1]*p[1] + cut[2]*p[2] + cut[3]*p[3] - cut[4] end
  local function clip(poly)
    local out = {}
    for i = 1, #poly do
      local a, b = poly[i], poly[i % #poly + 1]
      local da, db = side(a), side(b)
      if da <= 1e-12 then out[#out + 1] = a end
      if (da > 1e-12 and db < -1e-12) or (da < -1e-12 and db > 1e-12) then
        local t = da / (da - db)
        out[#out + 1] = {a[1] + t*(b[1]-a[1]), a[2] + t*(b[2]-a[2]), a[3] + t*(b[3]-a[3])}
      end
    end
    return #out >= 3 and out or nil
  end
  local cn = cut and unit(cut)
  local pieces = 0
  local C = 0.5 -- Wuerfelmitte in den Ursprung
  local function shift(poly)
    local t = {}
    for i, p in ipairs(poly) do t[i] = {p[1] - C, p[2] - C, p[3] - C} end
    return t
  end
  local a0, a1, as = range(v[1])
  local b0, b1, bs = range(v[2])
  local c0, c1, cs = range(v[3])
  for k = c0, c1, cs do for j = b0, b1, bs do for i = a0, a1, as do
    if filled(i, j, k) then
      local x, y, z = i*h, j*h, k*h
      local state = 0 -- 0 ganz, 1 geschnitten, 2 weg
      if cut then
        local lo, hi = 1e300, -1e300
        for q = 0, 7 do
          local d = side({x + (q & 1)*h, y + (q >> 1 & 1)*h, z + (q >> 2)*h})
          lo, hi = min(lo, d), max(hi, d)
        end
        if lo >= -1e-12 then state = 2 elseif hi > 1e-12 then state = 1 end
      end
      if state < 2 then
        pieces = pieces + 1
        local t = (k + 0.5) / N
        for ax = 1, 3 do
          local s = sg[ax]
          local di, dj, dk = ax == 1 and s or 0, ax == 2 and s or 0, ax == 3 and s or 0
          if not filled(i + di, j + dj, k + dk) then
            local X, Y, Z = x + (di > 0 and h or 0), y + (dj > 0 and h or 0), z + (dk > 0 and h or 0)
            local poly
            if ax == 1 then poly = {{X, y, z}, {X, y+h, z}, {X, y+h, z+h}, {X, y, z+h}}
            elseif ax == 2 then poly = {{x, Y, z}, {x+h, Y, z}, {x+h, Y, z+h}, {x, Y, z+h}}
            else poly = {{x, y, Z}, {x+h, y, Z}, {x+h, y+h, Z}, {x, y+h, Z}} end
            if state == 1 then poly = clip(poly) end
            if poly then S.face(shift(poly), {di, dj, dk}, t) end
          end
        end
        if state == 1 then
          -- Schnittflaeche: Schnittpunkte der 12 Kanten, nach Winkel geordnet
          local pts = {}
          local function add(p)
            for _, q in ipairs(pts) do
              if abs(q[1]-p[1]) + abs(q[2]-p[2]) + abs(q[3]-p[3]) < 1e-9 then return end
            end
            pts[#pts + 1] = p
          end
          for ax = 1, 3 do for q = 0, 3 do
            local A, B = {x, y, z}, nil
            local o1, o2 = ax % 3 + 1, (ax + 1) % 3 + 1
            A[o1] = A[o1] + (q & 1) * h; A[o2] = A[o2] + (q >> 1) * h
            B = {A[1], A[2], A[3]}; B[ax] = B[ax] + h
            local da, db = side(A), side(B)
            if abs(da) < 1e-12 then add(A) end
            if abs(db) < 1e-12 then add(B) end
            if da * db < 0 and abs(da) >= 1e-12 and abs(db) >= 1e-12 then
              local t_ = da / (da - db)
              A[ax] = A[ax] + t_ * h
              add(A)
            end
          end end
          if #pts >= 3 then
            local m = {0, 0, 0}
            for _, p in ipairs(pts) do for q = 1, 3 do m[q] = m[q] + p[q] / #pts end end
            local e1 = unit({pts[1][1]-m[1], pts[1][2]-m[2], pts[1][3]-m[3]})
            local e2 = cross(cn, e1)
            for _, p in ipairs(pts) do
              local d = {p[1]-m[1], p[2]-m[2], p[3]-m[3]}
              p.a = math.atan(dot(d, e2), dot(d, e1))
            end
            table.sort(pts, function(p, q) return p.a < q.a end)
            S.face(shift(pts), cn, t, ccol)
          end
        end
      end
    end
  end end end
  flush(S, 12000)
  setvalue('dimension', math.log(nk) / math.log(n), 4)
  setvalue('pieces', cut and pieces or nk ^ depth)
  setvalue('volume', (nk / n^3) ^ depth, 6)
  -- Oberflaeche: freie Seitenflaechen zaehlen (ohne Schnitt)
  if not cut and N <= 27 then
    local f = 0
    for k = 0, N - 1 do for j = 0, N - 1 do for i = 0, N - 1 do
      if filled(i, j, k) then
        for ax = 1, 3 do for s = -1, 1, 2 do
          if not filled(i + (ax == 1 and s or 0), j + (ax == 2 and s or 0), k + (ax == 3 and s or 0)) then
            f = f + 1
          end
        end end
      end
    end end end
    setvalue('surface', f * h * h, 6)
  end
end

---------------------------------------------------------------------------
-- Sierpinski-Koerper: Kopien im Massstab 1/2 an den Ecken
---------------------------------------------------------------------------
local s2, s3 = sqrt(2), sqrt(3)
local BODY = {
  tetrahedron = {v = {{1/s3, 0, -s2/s3/4}, {-1/(2*s3), 0.5, -s2/s3/4}, {-1/(2*s3), -0.5, -s2/s3/4},
      {0, 0, 3*s2/s3/4}},
    f = {{1, 2, 4}, {2, 3, 4}, {3, 1, 4}, {1, 3, 2}}},
  pyramid = {v = {{0.5, 0.5, -s2/8}, {-0.5, 0.5, -s2/8}, {-0.5, -0.5, -s2/8}, {0.5, -0.5, -s2/8}, {0, 0, 3*s2/8}},
    f = {{1, 2, 5}, {2, 3, 5}, {3, 4, 5}, {4, 1, 5}, {4, 3, 2, 1}}},
  octahedron = {v = {{s2/2, 0, 0}, {0, s2/2, 0}, {-s2/2, 0, 0}, {0, -s2/2, 0}, {0, 0, s2/2}, {0, 0, -s2/2}},
    f = {{1, 2, 5}, {2, 3, 5}, {3, 4, 5}, {4, 1, 5}, {2, 1, 6}, {3, 2, 6}, {4, 3, 6}, {1, 4, 6}}},
}
function M.sierpinski(P)
  local S = scene(P, 25, 20)
  local B = BODY[P.type or 'tetrahedron']
  if not B then warn('type: tetrahedron, pyramid oder octahedron'); B = BODY.tetrahedron end
  local nv = #B.v
  local depth = max(0, int(P.depth, 4))
  while nv ^ depth * 3 > 150000 do depth = depth - 1; warn('Tiefe begrenzt auf ' .. depth) end
  local V, order = {}, {}
  local z0, z1 = 1e300, -1e300
  for i, p in ipairs(B.v) do
    V[i] = p; order[i] = i
    z0, z1 = min(z0, p[3]), max(z1, p[3])
  end
  table.sort(order, function(a, b)
    local da, db = dot(V[a], S.v), dot(V[b], S.v)
    if abs(da - db) > 1e-12 then return da < db end
    return a < b
  end)
  local norm = {}
  for k, f in ipairs(B.f) do
    local a, b, c = V[f[1]], V[f[2]], V[f[3]]
    local n = unit(cross({b[1]-a[1], b[2]-a[2], b[3]-a[3]}, {c[1]-a[1], c[2]-a[2], c[3]-a[3]}))
    if dot(n, a) < 0 then n = {-n[1], -n[2], -n[3]} end
    norm[k] = n
  end
  local part = P.colorby == 'part' -- Farbe nach der Ecke der ersten Stufe
  local function rec(x, y, z, s, k, first)
    if k == 0 then
      local t = (z - z0 * (1 - s)) / max(1e-9, (z1 - z0) * (1 - s))
      if s == 1 then t = 0.5 end
      local base = part and (S.cols[(first - 1) % #S.cols + 1]) or nil
      for q, f in ipairs(B.f) do
        if dot(norm[q], S.v) > 1e-9 then
          local poly = {}
          for i, e in ipairs(f) do poly[i] = {x + s*V[e][1], y + s*V[e][2], z + s*V[e][3]} end
          S.face(poly, norm[q], t, base)
        end
      end
      return
    end
    for _, i in ipairs(order) do
      local h = s / 2
      rec(x + h*V[i][1], y + h*V[i][2], z + h*V[i][3], h, k - 1, first or i)
    end
  end
  rec(0, 0, 0, 1, depth, nil)
  flush(S, 15000)
  local names = {}
  for i, p in ipairs(V) do names['fractal-' .. i] = p end
  anchors(S, names)
  setvalue('dimension', math.log(nv) / math.log(2), 4)
  setvalue('pieces', nv ^ depth)
  setvalue('volume', (nv / 8) ^ depth, 6)
  setvalue('surface', (nv / 4) ^ depth, 6)
end

---------------------------------------------------------------------------
-- Raumkurven und raeumliche L-Systeme: Strecken nach Tiefe sortiert
---------------------------------------------------------------------------
-- segs: {a, b, Farbe, Breite pt, kontur?}
local function drawsegments(S, segs, styles, casing)
  for _, s in ipairs(segs) do
    s.d = dot(s[1], S.v) + dot(s[2], S.v)
  end
  table.sort(segs, function(p, q) return p.d < q.d end)
  for _, s in ipairs(segs) do
    local x1, y1 = S.xy(s[1])
    if s.leaf then
      local q = {}
      for i, p in ipairs(s.leaf) do q[2*i - 1], q[2*i] = S.xy(p) end
      local g = H.newgroup(s[3], nil, 'fractal leaf'); g:poly(q, true); g:flush()
    else
      local x2, y2 = S.xy(s[2])
      if casing > 0 then
        local g = H.newgroup({1, 1, 1}, s[4] + 2 * casing, 'fractal casing')
        g:poly({x1, y1, x2, y2}); g:flush()
      end
      local g = H.newgroup(s[3], s[4], styles)
      g:poly({x1, y1, x2, y2}); g:flush()
    end
  end
end
local function depthfade(S, segs, fade)
  if fade <= 0 then return end
  local lo, hi = 1e300, -1e300
  for _, s in ipairs(segs) do
    s.d = dot(s[1], S.v) + dot(s[2], S.v)
    lo, hi = min(lo, s.d), max(hi, s.d)
  end
  for _, s in ipairs(segs) do
    local f = fade * (hi - s.d) / max(1e-9, hi - lo)
    local c = s[3]
    s[3] = {c[1] + (1 - c[1])*f, c[2] + (1 - c[2])*f, c[3] + (1 - c[3])*f}
  end
end

-- Hilbert-Kurve im Wuerfel (Verfahren von Skilling, 2004)
local function hilbert3(k, bits)
  local X = {0, 0, 0}
  for b = 0, 3 * bits - 1 do
    if k >> (3 * bits - 1 - b) & 1 == 1 then
      local i = b % 3 + 1
      X[i] = X[i] | 1 << (bits - 1 - b // 3)
    end
  end
  local t = X[3] >> 1
  X[3] = X[3] ~ X[2]; X[2] = X[2] ~ X[1]; X[1] = X[1] ~ t
  local q = 2
  while q ~= 1 << bits do
    local p = q - 1
    for i = 3, 1, -1 do
      if X[i] & q ~= 0 then X[1] = X[1] ~ p
      else
        local u = (X[1] ~ X[i]) & p
        X[1] = X[1] ~ u; X[i] = X[i] ~ u
      end
    end
    q = q << 1
  end
  return X[1], X[2], X[3]
end
function M.hilbert(P)
  local S = scene(P, 25, 20)
  local bits = max(1, min(4, int(P.depth, 2)))
  local N = 1 << bits
  local cols = H.colors(P)
  local n = N^3 // 1 | 0
  local pts = {}
  for k = 0, n - 1 do
    local x, y, z = hilbert3(k, bits)
    pts[k + 1] = {(x + 0.5) / N - 0.5, (y + 0.5) / N - 0.5, (z + 0.5) / N - 0.5}
  end
  local lw = num(P.trunk, 26 * S.size / 4 / N)
  local segs = {}
  for k = 1, n - 1 do
    segs[k] = {pts[k], pts[k + 1], H.palette(cols, (k - 1) / max(1, n - 2)), lw}
  end
  depthfade(S, segs, num(P.fade, 0.35))
  drawsegments(S, segs, 'fractal tube, tf@user', num(P.casing, 0.6))
  setvalue('cells', n); setvalue('length', n - 1); setvalue('dimension', 3)
end

local LS3 = {
  tree = {axiom = 'FA', rules = {A = 'F[&AL]>>>>>[&AL]>>>>>>>[&AL]'}, angle = 25.7, depth = 5,
    ratio = 0.8, trunk = 5, widthratio = 0.62, leaf = 'L'},
  bush = {axiom = 'A', rules = {A = '[&FLA]>>>>>[&FLA]>>>>>>>[&FLA]', F = 'S>>>>>F', S = 'FL'},
    angle = 22.5, depth = 5, ratio = 0.92, trunk = 3, widthratio = 0.72, leaf = 'L'},
  conifer = {axiom = 'FT', rules = {T = 'F[&&&&B]>>>[&&&&B]>>>[&&&&B]>>>[&&&&B]>>>[&&&&B]>T',
    B = 'F[+L][-L]F[+L][-L]F[+L][-L]FL'}, angle = 22.5, depth = 11, ratio = 0.8, trunk = 3,
    widthratio = 0.4, leaf = 'L', taper = 0.9},
  ['random tree'] = {axiom = 'FA', rules = {A = {{'F[&AL]>>>>>[&AL]>>>>>>>[&AL]', 3},
    {'F[&AL]>>>>>>>[&AL]', 2}, {'F>>[&AL]FA', 1}}}, angle = 26, depth = 6, ratio = 0.82,
    trunk = 5, widthratio = 0.62, random = 0.3, leaf = 'L'},
  ['pythagoras cross'] = {axiom = 'FA', rules = {A = '[+FA][-FA][&FA][^FA]'}, angle = 90, depth = 4,
    ratio = 0.5, trunk = 3, widthratio = 0.6},
}
M.lsystems = LS3
function M.lsystem(P)
  local S = scene(P, 30, 12)
  local def = LS3[P.preset or 'tree']
  if P.preset and not def then warn('unbekanntes L-System ' .. P.preset); def = LS3.tree end
  local rules = def.rules
  if P.rules and P.rules ~= '' then
    rules = H.parserules(P.rules)
    def = {axiom = 'F', rules = rules, angle = 90, depth = 3, ratio = 1, trunk = 1, widthratio = 0.7}
  end
  local rnd = H.newrand(int(P.seed, 1))
  local s = P.axiom or def.axiom
  for _ = 1, int(P.depth, def.depth) do
    local t = {}
    for ch in s:gmatch('.') do
      local r = rules[ch]
      if type(r) == 'table' then
        local sum = 0
        for _, e in ipairs(r) do sum = sum + e[2] end
        local u = rnd:next() * sum
        for _, e in ipairs(r) do u = u - e[2]; if u < 0 or e == r[#r] then r = e[1]; break end end
      end
      t[#t + 1] = r or ch
    end
    local ns = concat(t)
    if #ns > 300000 then warn('L-System zu lang, Tiefe begrenzt'); break end
    s = ns
  end
  local angle = num(P.angle, def.angle) * rad
  local jitter = num(P.random, def.random or 0)
  local ratio, taper = num(P.ratio, def.ratio), num(P.taper, def.taper or 1)
  local trunk, wr = num(P.trunk, def.trunk), num(P.widthratio, def.widthratio)
  local draw = {}
  for ch in (P.draw or 'FG'):gmatch('%S') do draw[ch] = true end
  local leaf = {}
  for ch in (P.leafsymbols or def.leaf or ''):gmatch('%S') do leaf[ch] = true end
  local X, D, L, U = {0, 0, 0}, {0, 0, 1}, {0, 1, 0}, {-1, 0, 0}
  local len, level, wd, maxlevel = 1, 0, trunk, 0
  local stack, segs, leaves = {}, {}, {}
  local function rot(a, b, t) -- a -> a cos + b sin, b -> b cos - a sin
    local c, q = cos(t), sin(t)
    return {a[1]*c + b[1]*q, a[2]*c + b[2]*q, a[3]*c + b[3]*q},
           {b[1]*c - a[1]*q, b[2]*c - a[2]*q, b[3]*c - a[3]*q}
  end
  local function ang() return angle * (1 + jitter * rnd:sym()) end
  for ch in s:gmatch('.') do
    if leaf[ch] then leaves[#leaves + 1] = {X, D, L, len, level}
    elseif draw[ch] or ch == 'f' then
      local Y = {X[1] + len*D[1], X[2] + len*D[2], X[3] + len*D[3]}
      if ch ~= 'f' then segs[#segs + 1] = {X, Y, level, wd} end
      X = Y
      len = len * (level == 0 and taper or 1)
    elseif ch == '+' then D, L = rot(D, L, ang())
    elseif ch == '-' then D, L = rot(D, L, -ang())
    elseif ch == '^' or ch == 'u' then D, U = rot(D, U, ang())
    elseif ch == '&' or ch == 'd' then D, U = rot(D, U, -ang())
    elseif ch == '>' or ch == '/' then L, U = rot(L, U, ang())
    elseif ch == '<' or ch == '\\' then L, U = rot(L, U, -ang())
    elseif ch == '|' then D, L = rot(D, L, pi)
    elseif ch == '!' then wd = wd * wr
    elseif ch == '[' then
      stack[#stack + 1] = {X, D, L, U, len, wd}
      level = level + 1; len = len * ratio; wd = wd * wr
      maxlevel = max(maxlevel, level)
    elseif ch == ']' then
      local t = table.remove(stack)
      if t then X, D, L, U, len, wd = t[1], t[2], t[3], t[4], t[5], t[6]; level = level - 1 end
    end
  end
  if #segs == 0 then warn('L-System zeichnet nichts'); return end
  if #segs > 40000 then warn('sehr viele Strecken (' .. #segs .. ')') end
  -- groesste Ausdehnung = size, Fusspunkt = (x,y)
  local lo, hi = {1e300, 1e300, 1e300}, {-1e300, -1e300, -1e300}
  for _, q in ipairs(segs) do for i = 1, 3 do
    lo[i] = min(lo[i], q[1][i], q[2][i]); hi[i] = max(hi[i], q[1][i], q[2][i])
  end end
  local k = 1 / max(hi[1] - lo[1], hi[2] - lo[2], hi[3] - lo[3], 1e-9)
  local cols = P.colors and #P.colors > 0 and S.cols
    or H.colors({bw = P.bw, colors = {{0.36, 0.24, 0.14}, {0.45, 0.33, 0.2}, {0.4, 0.5, 0.2}}})
  local lc = P.leafcolor or (P.colors and #P.colors > 1 and cols[#cols]) or {0.35, 0.6, 0.2}
  if P.bw then lc = H.togray(lc) end
  for _, q in ipairs(segs) do
    q[1] = {k*q[1][1], k*q[1][2], k*q[1][3]}; q[2] = {k*q[2][1], k*q[2][2], k*q[2][3]}
    q[3] = H.levelcolor(cols, q[3], maxlevel)
  end
  local ls = num(P.leafsize, 0.04)
  if bool(P.leaves, true) then
    for _, e in ipairs(leaves) do
      local X_, D_, L_ = e[1], e[2], e[3]
      local function at(a, b)
        return {k*X_[1] + ls*(a*D_[1] + b*L_[1]), k*X_[2] + ls*(a*D_[2] + b*L_[2]), k*X_[3] + ls*(a*D_[3] + b*L_[3])}
      end
      segs[#segs + 1] = {at(0, 0), at(1, 0), lc, 0,
        leaf = {at(0, 0), at(0.3, 0.28), at(0.65, 0.2), at(1, 0), at(0.65, -0.2), at(0.3, -0.28)}}
    end
  end
  depthfade(S, segs, num(P.fade, 0.25))
  drawsegments(S, segs, 'fractal branch, tf@user', num(P.casing, 0))
  setvalue('segments', #segs - (bool(P.leaves, true) and #leaves or 0))
  setvalue('leaves', #leaves)
  setvalue('symbols', #s)
end

return M
end
