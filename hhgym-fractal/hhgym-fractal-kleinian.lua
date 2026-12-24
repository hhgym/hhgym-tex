-- hhgym-fractal-kleinian.lua -- Bibliothek kleinian: Kreisspiegelungen,
-- Schottky-Gruppen, Grenzmengen von Gruppen mit zwei Erzeugenden (nach
-- Mumford, Series, Wright: Indra's Pearls), hyperbolische Dreiecksgruppen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(H)
local M = {}
local floor, max, min, abs, sqrt = math.floor, math.max, math.min, math.abs, math.sqrt
local sin, cos, tan, pi, atan = math.sin, math.cos, math.tan, math.pi, math.atan
local fmt, concat = string.format, table.concat
local num, int, bool, pair, point = H.num, H.int, H.bool, H.pair, H.point
local warn, setvalue = H.warn, H.setvalue
local rad = pi / 180

---------------------------------------------------------------------------
-- Moebius-Abbildungen als 8 reelle Zahlen: a, b, c, d komplex
---------------------------------------------------------------------------
local function mul(A, B)
  local a1, a2, b1, b2, c1, c2, d1, d2 = A[1], A[2], A[3], A[4], A[5], A[6], A[7], A[8]
  local e1, e2, f1, f2, g1, g2, h1, h2 = B[1], B[2], B[3], B[4], B[5], B[6], B[7], B[8]
  return {a1*e1 - a2*e2 + b1*g1 - b2*g2, a1*e2 + a2*e1 + b1*g2 + b2*g1,
          a1*f1 - a2*f2 + b1*h1 - b2*h2, a1*f2 + a2*f1 + b1*h2 + b2*h1,
          c1*e1 - c2*e2 + d1*g1 - d2*g2, c1*e2 + c2*e1 + d1*g2 + d2*g1,
          c1*f1 - c2*f2 + d1*h1 - d2*h2, c1*f2 + c2*f1 + d1*h2 + d2*h1}
end
local function inverse(A) -- det = 1
  return {A[7], A[8], -A[3], -A[4], -A[5], -A[6], A[1], A[2]}
end
local function apply(A, x, y)
  local nr, ni = A[1]*x - A[2]*y + A[3], A[1]*y + A[2]*x + A[4]
  local dr, di = A[5]*x - A[6]*y + A[7], A[5]*y + A[6]*x + A[8]
  local q = dr*dr + di*di
  if q < 1e-300 then return 1e150, 0 end
  return (nr*dr + ni*di)/q, (ni*dr - nr*di)/q
end
local Cx = require('hhgym-base-complex')
local C = Cx.num
local function csqrt(z) local r = Cx.sqrt({z[1], z[2]}); return C(r[1], r[2]) end
local function mat(a, b, c, d) return {a[1], a[2], b[1], b[2], c[1], c[2], d[1], d[2]} end
-- anziehender Fixpunkt
local function fix(A)
  local a, b, c, d = C(A[1], A[2]), C(A[3], A[4]), C(A[5], A[6]), C(A[7], A[8])
  local q = csqrt((a - d) * (a - d) + 4 * b * c)
  if Cx.abs(c) < 1e-12 then return b[1] / 1e-12, 0 end
  local best, bx, by = -1, 0, 0
  for s = -1, 1, 2 do
    local z = (a - d + s * q) / (2 * c)
    local m = Cx.abs(c * z + d)
    if m > best then best, bx, by = m, z[1], z[2] end
  end
  return bx, by
end

---------------------------------------------------------------------------
-- Lage: Punkte in Gruppenkoordinaten -> Bild (Verschiebung oder Einpassen)
---------------------------------------------------------------------------
local function placer(P, x0, y0, x1, y1)
  if P.pts and P.pts[2] then
    local X0, Y0 = point(P, 1, 0, 0)
    local X1, Y1 = point(P, 2, 4, 4)
    local s = min(abs(X1 - X0) / max(x1 - x0, 1e-9), abs(Y1 - Y0) / max(y1 - y0, 1e-9))
    return s, (X0 + X1) / 2 - s * (x0 + x1) / 2, (Y0 + Y1) / 2 - s * (y0 + y1) / 2
  end
  local s = num(P.radius, 1)
  local X0, Y0 = point(P, 1, 0, 0)
  return s, X0, Y0
end

---------------------------------------------------------------------------
-- Grenzmenge einer Gruppe <a, b> mit parabolischem Kommutator
---------------------------------------------------------------------------
local LIMIT = {
  gasket = {ta = {2, 0}, tb = {2, 0}},
  pearls = {ta = {1.87, 0.1}, tb = {1.87, -0.1}},
  spirals = {ta = {1.95, 0.03}, tb = {2, 0}},
  lace = {ta = {1.958591030, -0.011278560}, tb = {2, 0}},
  crown = {ta = {2.2, 0}, tb = {2.2, 0}},
  circle = {ta = {2 * sqrt(2), 0}, tb = {2 * sqrt(2), 0}},
  swirls = {ta = {1.91, 0.05}, tb = {3, 0}},
}
M.limitpresets = LIMIT

local function grandma(ta, tb)
  local ta2, tb2 = ta * ta, tb * tb
  local tab = (ta * tb - csqrt(ta2 * tb2 - 4 * (ta2 + tb2))) / 2
  local i = C(0, 1)
  local z0 = ((tab - 2) * tb) / (tb * tab - 2 * ta + 2 * i * tab)
  local a = mat(ta / 2, (ta * tab - 2 * tb + 4 * i) / ((2 * tab + 4) * z0),
                ((ta * tab - 2 * tb - 4 * i) * z0) / (2 * tab - 4), ta / 2)
  local b = mat((tb - 2 * i) / 2, tb / 2, tb / 2, (tb + 2 * i) / 2)
  return a, b
end

function M.limitset(P)
  local def = LIMIT[P.preset or 'pearls']
  if not def then warn('unbekannte Gruppe ' .. tostring(P.preset)); def = LIMIT.pearls end
  local ta, tb = {pair(P.ta, def.ta[1], def.ta[2])}, {pair(P.tb, def.tb[1], def.tb[2])}
  if P.mu and P.mu ~= '' then -- Maskit-Schnitt: ta = -i mu, tb = 2
    local m = {pair(P.mu, 0, 2)}
    ta, tb = {m[2], -m[1]}, {2, 0}
  end
  local a, b = grandma(C(ta[1], ta[2]), C(tb[1], tb[2]))
  local g = {a, b, inverse(a), inverse(b)} -- 1=a 2=b 3=A 4=B
  local function word(s)
    local W
    for ch in s:gmatch('.') do
      local m = g[({a = 1, b = 2, A = 3, B = 4})[ch]]
      W = W and mul(W, m) or m
    end
    return {fix(W)}
  end
  -- Fixpunkte der Wiederholungen, die auf den jeweils letzten Buchstaben folgen
  local ends = {
    {word('bABa'), word('a'), word('BAba')}, {word('ABab'), word('b'), word('aBAb')},
    {word('BabA'), word('A'), word('baBA')}, {word('abAB'), word('B'), word('AbaB')},
  }
  local eps = num(P.epsilon, 0.02)
  local maxdepth = int(P.depth, 40)
  local maxpts = int(P.points, 60000)
  local pts, first = {}, {}
  local n, full = 0, false
  local function dfs(W, tag, level, f)
    if full then return end
    local e = ends[tag]
    local x1, y1 = apply(W, e[1][1], e[1][2])
    local x2, y2 = apply(W, e[2][1], e[2][2])
    local x3, y3 = apply(W, e[3][1], e[3][2])
    if level >= maxdepth or ((x1 - x2) ^ 2 + (y1 - y2) ^ 2 < eps * eps
        and (x2 - x3) ^ 2 + (y2 - y3) ^ 2 < eps * eps) then
      for _, q in ipairs({{x1, y1}, {x2, y2}, {x3, y3}}) do
        if n == 0 or abs(q[1] - pts[2 * n - 1]) + abs(q[2] - pts[2 * n]) > 1e-9 then
          n = n + 1
          pts[2 * n - 1], pts[2 * n], first[n] = q[1], q[2], f
        end
      end
      if n >= maxpts then full = true end
      return
    end
    for k = 1, -1, -1 do
      local t = (tag - 1 + k) % 4 + 1
      dfs(mul(W, g[t]), t, level + 1, f)
    end
  end
  for _, t in ipairs({1, 4, 3, 2}) do dfs(g[t], t, 1, t) end
  if full then warn('Grenzmenge nach ' .. maxpts .. ' Punkten abgebrochen (epsilon groesser waehlen)') end
  local x0, y0, x1, y1 = 1e300, 1e300, -1e300, -1e300
  for i = 1, n do
    x0, x1 = min(x0, pts[2 * i - 1]), max(x1, pts[2 * i - 1])
    y0, y1 = min(y0, pts[2 * i]), max(y1, pts[2 * i])
  end
  local s, tx, ty = placer(P, x0, y0, x1, y1)
  for i = 1, n do pts[2 * i - 1], pts[2 * i] = tx + s * pts[2 * i - 1], ty + s * pts[2 * i] end
  local cols = H.colors(P)
  local styles = 'fractal limit set, tf@user'
  if #cols > 1 and P.colorby == 'generator' then
    for k = 1, 4 do
      local t = {}
      for i = 1, n do
        if first[i] == k then t[#t + 1] = pts[2 * i - 1]; t[#t + 1] = pts[2 * i] end
      end
      local gr = H.newgroup(#cols >= 4 and cols[k] or H.palette(cols, (k - 1) / 3), nil, styles)
      if #t > 2 then gr:poly(t) end
      gr:flush()
    end
  else
    if #cols > 1 then pts[#pts + 1] = pts[1]; pts[#pts + 1] = pts[2] end
    H.gradpath(pts, cols, styles, #cols == 1)
  end
  setvalue('points', n)
  setvalue('ta', fmt('%.6g%+.6gi', ta[1], ta[2]))
  setvalue('tb', fmt('%.6g%+.6gi', tb[1], tb[2]))
end

---------------------------------------------------------------------------
-- Kreise unter Moebius-Abbildungen und Spiegelungen
---------------------------------------------------------------------------
-- Bild des Kreises (x,y,r) unter A
local function mapcircle(A, c)
  local x, y, r = c[1], c[2], c[3]
  -- z = P - r^2/conj(d/c + P): Spiegelpunkt des Pols
  local cr, ci, dr, di = A[5], A[6], A[7], A[8]
  local q = cr*cr + ci*ci
  local zx, zy
  if q < 1e-24 then zx, zy = x, y
  else
    local ex, ey = (dr*cr + di*ci)/q + x, (di*cr - dr*ci)/q + y
    local m = ex*ex + ey*ey
    if m < 1e-24 then zx, zy = 1e150, 0 else zx, zy = x - r*r*ex/m, y - r*r*ey/m end
  end
  local X, Y = apply(A, zx, zy)
  if abs(zx) > 1e100 then
    X, Y = (A[1]*cr + A[2]*ci)/q, (A[2]*cr - A[1]*ci)/q
  end
  local U, V = apply(A, x + r, y)
  return {X, Y, sqrt((U - X)^2 + (V - Y)^2)}
end
local function invcircle(c, d) -- Spiegelung von d am Kreis c
  local dx, dy = d[1] - c[1], d[2] - c[2]
  local q = dx*dx + dy*dy - d[3]*d[3]
  if abs(q) < 1e-14 then return nil end
  local s = c[3]*c[3]/q
  return {c[1] + s*dx, c[2] + s*dy, abs(s)*d[3]}
end

local function drawcircles(P, list, depth, extent)
  local cols = H.colors(P)
  local s, tx, ty = placer(P, extent[1], extent[2], extent[3], extent[4])
  local gs = H.groupset('fractal pearl, tf@user')
  table.sort(list, function(p, q) return p.l < q.l end)
  for _, c in ipairs(list) do
    gs.get(c.l, H.levelcolor(cols, c.l, depth)):circle(tx + s*c[1], ty + s*c[2], s*c[3])
  end
  gs.flush()
  setvalue('circles', #list)
end

-- Schottky-Gruppe mit vier Kreisen +-1/cos(t), +-i/cos(t), Radius tan(t)
function M.schottky(P)
  local t = num(P.angle, 45) * rad
  if t <= 0 or t > pi / 4 + 1e-9 then warn('angle: 0 bis 45 Grad'); t = pi / 4 end
  local s, c = sin(t), cos(t)
  local a = {1/s, 0, 0, c/s, 0, -c/s, 1/s, 0}
  local b = {1/s, 0, c/s, 0, c/s, 0, 1/s, 0}
  local g = {a, b, inverse(a), inverse(b)}
  local R, d = tan(t), 1 / c
  local D = {{0, d, R}, {d, 0, R}, {0, -d, R}, {-d, 0, R}}
  local depth, minr = int(P.depth, 5), num(P.minradius, 0.004)
  local list = {}
  local function rec(W, tag, level)
    -- Kreise D_g(neu) unter dem bisherigen Wort
    for k = 1, 4 do
      if not tag or k ~= (tag + 1) % 4 + 1 then
        local e = W and mapcircle(W, D[k]) or {D[k][1], D[k][2], D[k][3]}
        if e[3] >= minr and #list < 60000 then
          e.l = level
          list[#list + 1] = e
          if level < depth then rec(W and mul(W, g[k]) or g[k], k, level + 1) end
        end
      end
    end
  end
  rec(nil, nil, 0)
  drawcircles(P, list, depth, {-d - R, -d - R, d + R, d + R})
end

local function circlelist(P)
  local L = {}
  if P.circles and P.circles ~= '' then
    for part in tostring(P.circles):gmatch('[^;]+') do
      local q = H.numlist(part)
      if #q >= 3 then L[#L + 1] = {q[1], q[2], q[3]} end
    end
  end
  if #L == 0 then
    local kind, n = tostring(P.preset or 'flower'), int(P.n, 4)
    n = max(3, n)
    if kind == 'ring' then -- senkrecht zum Einheitskreis, benachbarte beruehren sich
      for k = 0, n - 1 do
        local al = (90 + 360 * k / n) * rad
        L[#L + 1] = {cos(al) / cos(pi / n), sin(al) / cos(pi / n), tan(pi / n)}
      end
    else -- Kranz mit Mittelkreis, alle beruehren sich
      if kind ~= 'flower' then warn('preset: ring oder flower') end
      local r = sin(pi / n)
      for k = 0, n - 1 do
        local al = (90 + 360 * k / n) * rad
        L[#L + 1] = {cos(al), sin(al), r}
      end
      if 1 - r > 1e-6 then L[#L + 1] = {0, 0, 1 - r} end
    end
  end
  return L
end

function M.inversion(P)
  local L = circlelist(P)
  local mode = P.mode or 'circles'
  local x0, y0, x1, y1 = 1e300, 1e300, -1e300, -1e300
  for _, c in ipairs(L) do
    x0, x1 = min(x0, c[1] - c[3]), max(x1, c[1] + c[3])
    y0, y1 = min(y0, c[2] - c[3]), max(y1, c[2] + c[3])
  end
  local n = #L
  if mode == 'circles' then
    local depth, minr = int(P.depth, 5), num(P.minradius, 0.003)
    for i = 1, n do for k = i + 1, n do
      if sqrt((L[i][1] - L[k][1])^2 + (L[i][2] - L[k][2])^2) < L[i][3] + L[k][3] - 1e-6 then
        warn('Kreise ueberlappen: mode=image benutzen'); i = n; break
      end
    end end
    local list, cur = {}, {}
    for i = 1, n do
      local e = {L[i][1], L[i][2], L[i][3], l = 0, i = i}
      cur[i] = e; list[i] = e
    end
    for lev = 1, depth do
      local nxt = {}
      for _, e in ipairs(cur) do
        for i = 1, n do
          if i ~= e.i then
            local q = invcircle(L[i], e)
            if q and q[3] >= minr and #list < 60000 then
              q.l, q.i = lev, i
              nxt[#nxt + 1] = q; list[#list + 1] = q
            end
          end
        end
      end
      cur = nxt
    end
    drawcircles(P, list, depth, {x0, y0, x1, y1})
  elseif mode == 'limit' then -- Chaosspiel mit den Spiegelungen
    local N = int(P.points, 15000)
    local rnd = H.newrand(int(P.seed, 1))
    local cols = H.colors(P)
    local s, tx, ty = placer(P, x0, y0, x1, y1)
    local gs = H.groupset('fractal dot, tf@user', 'dot')
    local x, y, last = L[1][1] + 0.3 * L[1][3], L[1][2] + 0.1 * L[1][3], 0
    for k = 1, N + 30 do
      local i = floor(rnd:next() * n) + 1
      if i == last then i = i % n + 1 end
      last = i
      local c = L[i]
      local dx, dy = x - c[1], y - c[2]
      local q = dx*dx + dy*dy
      if q < 1e-20 then q = 1e-20 end
      x, y = c[1] + c[3]^2 * dx / q, c[2] + c[3]^2 * dy / q
      if k > 30 then
        gs.get(#cols == 1 and 1 or i, #cols >= n and cols[i]
          or H.palette(cols, n > 1 and (i - 1) / (n - 1) or 0)):dot(tx + s*x, ty + s*y)
      end
    end
    gs.flush()
    setvalue('points', N)
  else
    M._image(P, L, {x0, y0, x1, y1}, nil)
  end
end

-- Pixelbild: so lange spiegeln, bis der Punkt in keinem Kreis (und auf der
-- richtigen Seite der Geraden) liegt; Farbe nach Zahl der Spiegelungen.
-- lines: {nx, ny} (Halbebene nx x + ny y >= 0), pre: Bildpunkt -> Punkt | nil
function M._image(P, L, ext, tri)
  local lines, pre = tri and tri.lines or {}, tri and tri.pre
  local outside = tri and tri.outside
  local n, nl = #L, #lines
  local nx = max(2, int(P.pixels, 400))
  local ny = max(2, floor(nx * (ext[4] - ext[2]) / (ext[3] - ext[1]) + 0.5))
  local ss = max(1, int(P.antialias, 2))
  local maxit = int(P.iterations, 60)
  local two = (P.coloring or (tri and 'parity' or 'count')) == 'parity'
  local cols = H.colors(P, two and {{1, 1, 1}, {0.0784, 0.4706, 0.6275}}
    or {{0.0118, 0.0706, 0.0941}, {0.0784, 0.4706, 0.6275}, {0.86, 0.92, 0.94}, {1, 0.5, 0}, {0.5, 0, 0}})
  local levels = int(P.depth, 12)
  local lut = {}
  for k = 0, maxit do
    lut[k] = two and (k % 2 == 0 and cols[1] or cols[#cols]) or H.palette(cols, min(1, k / levels))
  end
  local char, inv = string.char, 1 / (ss * ss)
  local rows = {}
  for j = 0, ny - 1 do
    local row = {}
    for i = 0, nx - 1 do
      local r, g, b, al = 0, 0, 0, 0
      for sj = 0, ss - 1 do for si = 0, ss - 1 do
        local x = ext[1] + (i + (si + 0.5) / ss) / nx * (ext[3] - ext[1])
        local y = ext[4] - (j + (sj + 0.5) / ss) / ny * (ext[4] - ext[2])
        if pre then x, y = pre(x, y) end
        if x then
          local k, again = 0, true
          while again and k < maxit do
            again = false
            for q = 1, nl do
              local e = lines[q]
              local d = e[1]*x + e[2]*y
              if d < 0 then x, y = x - 2*d*e[1], y - 2*d*e[2]; k = k + 1; again = true end
            end
            for q = 1, n do
              local c = L[q]
              local dx, dy = x - c[1], y - c[2]
              local m = dx*dx + dy*dy
              if m < c[3]*c[3] then
                if m < 1e-20 then k = maxit; break end
                local s = c[3]*c[3]/m
                x, y = c[1] + s*dx, c[2] + s*dy
                k = k + 1; again = true
              end
            end
          end
          local c = lut[min(k, maxit)]
          r, g, b, al = r + c[1], g + c[2], b + c[3], al + 1
        end
      end end
      if al == 0 then row[i + 1] = '\0\0\0\0'
      else
        row[i + 1] = char(H.to255(r / al), H.to255(g / al), H.to255(b / al), H.to255(al * inv))
      end
    end
    rows[j + 1] = concat(row)
  end
  local s, tx, ty = placer(P, ext[1], ext[2], ext[3], ext[4])
  local file = P.pngbase .. '.png'
  H.writepng(file, nx, ny, rows, true)
  H.w(fmt('\\tfImage{%s}{%s}{%s}{%s}{%s}', file, H.c4(tx + s*ext[1]), H.c4(ty + s*ext[2]),
    H.c4(tx + s*ext[3]), H.c4(ty + s*ext[4])))
end

---------------------------------------------------------------------------
-- Hyperbolische Dreiecksgruppe (p,q,r)
---------------------------------------------------------------------------
function M.triangle(P)
  local t = {}
  for s in tostring(P.triangle or '2,3,7'):gmatch('[^,%s]+') do
    t[#t + 1] = (s == 'inf' or s == 'oo') and math.huge or num(s, 3)
  end
  table.sort(t)
  local p, q, r = t[1] or 2, t[2] or 3, t[3] or 7
  if p == math.huge then warn('triangle: hoechstens zwei Winkel duerfen inf sein'); p = 3 end
  if 1/p + 1/q + 1/r >= 1 - 1e-9 then
    warn('triangle: 1/p + 1/q + 1/r < 1 noetig'); p, q, r = 2, 3, 7
  end
  -- Ecke mit pi/r in der Mitte (falls endlich), damit viele Spiegelachsen dort liegen
  local ce, a2, a3 = r, p, q
  if r == math.huge then ce, a2, a3 = p, q, r end
  local al = pi / ce
  local cy = cos(pi / a2)
  local cxx = (cos(pi / a3) + cos(pi / a2) * cos(al)) / sin(al)
  local R = 1 / sqrt(cxx*cxx + cy*cy - 1)
  local L = {{cxx * R, cy * R, R}}
  local lines = {{0, 1}, {sin(al), -cos(al)}}
  local model = P.model or 'poincare'
  local ext, pre = {-1, -1, 1, 1}, nil
  if model == 'poincare' then
    pre = function(x, y) if x*x + y*y >= 0.99999 then return nil end return x, y end
  elseif model == 'klein' then
    pre = function(x, y)
      local m = x*x + y*y
      if m >= 0.99999 then return nil end
      local k = 1 + sqrt(1 - m)
      return x / k, y / k
    end
  elseif model == 'halfplane' then
    local a, b = pair(P.window, 4, 3)
    ext = {-a / 2, 0, a / 2, b}
    pre = function(x, y) -- w = (z - i)/(z + i), gedreht: i -> 0
      if y <= 1e-6 then return nil end
      local m = x*x + (y + 1)^2
      return (x*x + y*y - 1) / m, -2*x / m
    end
  else warn('model: poincare, klein oder halfplane') end
  M._image(P, L, ext, {lines = lines, pre = pre})
  setvalue('defect', 180 * (1 - 1/p - 1/q - 1/r), 4)
end

return M
end
