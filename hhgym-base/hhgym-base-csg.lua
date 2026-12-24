-- hhgym-base-csg.lua -- Boolesche Operationen mit Polyedern
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Eigenstaendiges Rechenmodul (braucht weder TeX noch luadraw):
--   local CSG = require('hhgym-base-csg')
--   R = CSG.op(A, B, 'union' | 'intersection' | 'difference')
--   curves = CSG.curves(A, B)          -- Durchdringungskurven
--   above, below = CSG.halves(A, p, n) -- Teile auf der Seite von n / Gegenseite
--   R = CSG.halfspace(A, {nx,ny,nz}, c) -- Teil mit n.p <= c, Schnittflaeche src = 0,
--                                      -- R.section = ihre Gebiete (regions)
--   P = CSG.hull(points)               -- konvexe Huelle (ebene Flaechen zusammengefasst)
--   P = CSG.outer(A[, center])         -- aeussere Flaeche eines sternfoermigen Koerpers,
--                                      -- dessen Flaechen sich durchdringen (Sternkoerper)
--   list = CSG.convexparts(points)     -- ebenes Vieleck in konvexe Stuecke
-- Polyeder: {vertices = {{x=,y=,z=},...}, facets = {{i,j,k,...},...}}, Flaechen
-- nach aussen orientiert, eben, einfach (duerfen nicht konvex sein).
-- Ergebnis R: vertices, facets (geschnittene Flaechen in konvexen Stuecken,
-- unberuehrte unveraendert; jede Kante hat genau zwei Flaechen), src[f] (1/2),
-- face[f] (Nummer der Flaeche im Ausgangskoerper), edges = {{i,j,f1,f2},...}
-- (ohne Teilungslinien in ebenen Flaechen), regions = {{facets=, normal=,
-- area=, loops=}} (zusammenhaengende ebene Flaechen).
--
-- Verfahren: je Paar von Flaechen die Schnittstrecke; in jeder Flaeche teilen
-- diese Strecken und der Rand sie in Gebiete; jedes Gebiet liegt ganz innen,
-- aussen oder auf dem Rand des anderen Koerpers (Raumwinkelsumme) und wird
-- danach uebernommen, umgedreht oder verworfen.
local CSG = {}

local abs, sqrt, floor, atan, huge = math.abs, math.sqrt, math.floor, math.atan, math.huge
local pi = math.pi

-- Punkte erzeugen; der Aufrufer kann eine eigene Funktion setzen
CSG.point = function(x, y, z) return { x = x, y = y, z = z } end

local function sub(a, b) return { x = a.x - b.x, y = a.y - b.y, z = a.z - b.z } end
local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end
local function cross(a, b)
  return { x = a.y * b.z - a.z * b.y, y = a.z * b.x - a.x * b.z, z = a.x * b.y - a.y * b.x }
end
local function newell(L)
  local x, y, z, n = 0, 0, 0, #L
  for i = 1, n do
    local a, b = L[i], L[i % n + 1]
    x = x + (a.y - b.y) * (a.z + b.z)
    y = y + (a.z - b.z) * (a.x + b.x)
    z = z + (a.x - b.x) * (a.y + b.y)
  end
  return { x = x, y = y, z = z }
end
local function unit(a)
  local l = sqrt(dot(a, a))
  if l < 1e-300 then return { x = 0, y = 0, z = 0 } end
  return { x = a.x / l, y = a.y / l, z = a.z / l }
end

----------------------------------------------------------------------------
-- Ebene Vielecke (Punkte {u, v, ...})
----------------------------------------------------------------------------
local function area2(L)
  local s, n = 0, #L
  for i = 1, n do
    local a, b = L[i], L[i % n + 1]
    s = s + a[1] * b[2] - a[2] * b[1]
  end
  return s / 2
end
local function turn(a, b, c) return (b[1] - a[1]) * (c[2] - a[2]) - (b[2] - a[2]) * (c[1] - a[1]) end
-- 1 innen, 0 auf dem Rand (Abstand < e), -1 aussen
local function inpoly(L, x, y, e)
  local c, n = false, #L
  local j = n
  for i = 1, n do
    local a, b = L[i], L[j]
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local l2 = dx * dx + dy * dy
    if e then
      local t = l2 > 0 and ((x - a[1]) * dx + (y - a[2]) * dy) / l2 or 0
      if t < 0 then t = 0 elseif t > 1 then t = 1 end
      local px, py = x - a[1] - t * dx, y - a[2] - t * dy
      if px * px + py * py < e * e then return 0 end
    end
    if (a[2] > y) ~= (b[2] > y) and x < dx * (y - a[2]) / dy + a[1] then c = not c end
    j = i
  end
  return c and 1 or -1
end

local function isconvex(L)
  local n = #L
  for i = 1, n do
    local a, b, c = L[i], L[i % n + 1], L[(i + 1) % n + 1]
    local l = (abs(b[1] - a[1]) + abs(b[2] - a[2])) * (abs(c[1] - b[1]) + abs(c[2] - b[2]))
    if turn(a, b, c) < -1e-9 * l then return false end
  end
  return true
end

-- Vieleck (gegen den Uhrzeigersinn) mit Loechern (im Uhrzeigersinn) -> ein Zug
local function bridge(outer, holes)
  local L = {}
  for i, p in ipairs(outer) do L[i] = p end
  local H = {}
  for _, h in ipairs(holes) do
    local k = 1
    for i, p in ipairs(h) do if p[1] > h[k][1] then k = i end end
    H[#H + 1] = { h, k }
  end
  table.sort(H, function(a, b) return a[1][a[2]][1] > b[1][b[2]][1] end)
  for hi, hk in ipairs(H) do
    local h, k = hk[1], hk[2]
    local p = h[k]
    -- naechste Ecke von L, die von p aus sichtbar ist
    local cand = {}
    for i, q in ipairs(L) do cand[i] = { (q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2, i } end
    table.sort(cand, function(a, b) return a[1] < b[1] end)
    local function crosses(q, M, closed)
      for i = 1, #M do
        local a, b = M[i], M[i % #M + 1]
        if a ~= q and b ~= q and a ~= p and b ~= p then
          local t1, t2 = turn(p, q, a), turn(p, q, b)
          local t3, t4 = turn(a, b, p), turn(a, b, q)
          if t1 * t2 <= 0 and t3 * t4 <= 0 then return true end
        end
      end
      return false
    end
    local best
    for _, c in ipairs(cand) do
      local i = c[2]
      local q = L[i]
      local ok = not crosses(q, L)
      if ok then for j = hi, #H do if crosses(q, H[j][1]) then ok = false break end end end
      if ok then
        -- Sichtlinie muss im Inneren des Winkels bei q liegen (doppelte Ecken)
        local a, b = L[(i - 2) % #L + 1], L[i % #L + 1]
        if turn(a, q, b) > 0 then ok = turn(a, q, p) > 0 and turn(q, b, p) > 0
        else ok = turn(a, q, p) > 0 or turn(q, b, p) > 0 end
      end
      if ok then best = i break end
    end
    best = best or cand[1][2]
    local M = {}
    for i = 1, best do M[#M + 1] = L[i] end
    for i = 0, #h do M[#M + 1] = h[(k - 1 + i) % #h + 1] end
    for i = best, #L do M[#M + 1] = L[i] end
    L = M
  end
  return L
end

-- Dreiecke aus einem einfachen Zug (Ohrenabschneiden, bestes Ohr zuerst)
local function triangulate(L)
  local P, out = {}, {}
  for i, p in ipairs(L) do P[i] = p end
  local tot = abs(area2(L))
  while #P > 3 do
    local n, best, bq = #P, nil, -1
    for i = 1, n do
      local a, b, c = P[(i - 2) % n + 1], P[i], P[i % n + 1]
      local t = turn(a, b, c)
      if t > 1e-13 * tot then
        local lab = (b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2
        local lbc = (c[1] - b[1]) ^ 2 + (c[2] - b[2]) ^ 2
        local lca = (a[1] - c[1]) ^ 2 + (a[2] - c[2]) ^ 2
        local q = t / (lab + lbc + lca)
        if q > bq then
          local free = true
          for _, p in ipairs(P) do
            if p ~= a and p ~= b and p ~= c and turn(a, b, p) >= -1e-14 * tot
              and turn(b, c, p) >= -1e-14 * tot and turn(c, a, p) >= -1e-14 * tot then
              free = false break
            end
          end
          if free then best, bq = i, q end
        end
      end
    end
    if not best then
      -- entartet: flachste Ecke weglassen
      local m = huge
      for i = 1, n do
        local t = abs(turn(P[(i - 2) % n + 1], P[i], P[i % n + 1]))
        if t < m then m, best = t, i end
      end
    else
      local n1 = #P
      out[#out + 1] = { P[(best - 2) % n1 + 1], P[best], P[best % n1 + 1] }
    end
    table.remove(P, best)
  end
  if #P == 3 and turn(P[1], P[2], P[3]) > 1e-13 * tot then out[#out + 1] = P end
  return out
end

-- Dreiecke zu konvexen Vielecken zusammenfassen
local function mergeconvex(T)
  local alive = {}
  for i, t in ipairs(T) do alive[i] = t end
  local again = true
  while again do
    again = false
    local E = {}
    for i = 1, #T do
      local t = alive[i]
      if t then
        local n = #t
        local j = 1
        while j <= n do
          local a, b = t[j], t[j % n + 1]
          local o = E[b] and E[b][a]
          if o and o ~= i and alive[o] then
            local s = alive[o]
            local M = {}
            for k = 1, n do M[k] = t[(j + k - 1) % n + 1] end -- b ... a
            local k0
            for k = 1, #s do if s[k] == b and s[k % #s + 1] == a then k0 = k end end
            if k0 then
              for k = 2, #s - 1 do M[#M + 1] = s[(k0 + k - 1) % #s + 1] end
              if isconvex(M) and #M >= 3 then
                alive[i] = M; alive[o] = false
                t = M; n = #t; j = 0; again = true
              end
            end
          end
          j = j + 1
        end
        for k = 1, #t do
          local a, b = t[k], t[k % #t + 1]
          E[a] = E[a] or {}; E[a][b] = i
        end
      end
    end
  end
  local out = {}
  for i = 1, #T do if alive[i] then out[#out + 1] = alive[i] end end
  return out
end
CSG.poly2d = { area = area2, inside = inpoly, isconvex = isconvex, bridge = bridge,
  triangulate = triangulate, merge = mergeconvex }

local function basis(n)
  local a = abs(n.x) < 0.6 and { x = 1, y = 0, z = 0 } or { x = 0, y = 1, z = 0 }
  local u = unit(cross(a, n))
  return u, cross(n, u)
end

-- ebenes Vieleck im Raum in konvexe Stuecke (Liste von Punktlisten)
function CSG.convexparts(L)
  if #L == 3 then return { L } end
  local n = unit(newell(L))
  local u, v = basis(n)
  local Q = {}
  for i, p in ipairs(L) do Q[i] = { dot(p, u), dot(p, v), p } end
  if isconvex(Q) then return { L } end
  local out = {}
  for _, c in ipairs(mergeconvex(triangulate(Q))) do
    local g = {}
    for i, q in ipairs(c) do g[i] = q[3] end
    out[#out + 1] = g
  end
  return out
end

----------------------------------------------------------------------------
-- Vorbereitung
----------------------------------------------------------------------------
local function prepare(P)
  local S = { faces = {}, box = { huge, -huge, huge, -huge, huge, -huge } }
  for fi, f in ipairs(P.facets) do
    local L = {}
    for j, k in ipairs(f) do L[j] = P.vertices[k] end
    local n = newell(L)
    if dot(n, n) > 1e-24 then
      n = unit(n)
      local u, v = basis(n)
      local F = { id = fi, L = L, n = n, u = u, v = v, segs = {}, idx = f }
      local d = 0
      local q = {}
      local b = { huge, -huge, huge, -huge, huge, -huge }
      for j, p in ipairs(L) do
        d = d + dot(p, n)
        q[j] = { dot(p, u), dot(p, v), p }
        if p.x < b[1] then b[1] = p.x end; if p.x > b[2] then b[2] = p.x end
        if p.y < b[3] then b[3] = p.y end; if p.y > b[4] then b[4] = p.y end
        if p.z < b[5] then b[5] = p.z end; if p.z > b[6] then b[6] = p.z end
      end
      F.d, F.q, F.box = d / #L, q, b
      for k = 1, 5, 2 do
        if b[k] < S.box[k] then S.box[k] = b[k] end
        if b[k + 1] > S.box[k + 1] then S.box[k + 1] = b[k + 1] end
      end
      S.faces[#S.faces + 1] = F
    end
  end
  return S
end
local function boxsize(b) return math.max(b[2] - b[1], b[4] - b[3], b[6] - b[5]) end
local function overlap(a, b, e)
  return a[1] <= b[2] + e and b[1] <= a[2] + e and a[3] <= b[4] + e and b[3] <= a[4] + e
    and a[5] <= b[6] + e and b[5] <= a[6] + e
end

-- Schnitt eines Vielecks mit der Geraden p0 + t w (in seiner Ebene, d. h. auf
-- der anderen Ebene n, d): Liste von Parameterwerten und Test
local function lineparams(F, n, d, p0, w, e)
  local L, T = F.L, {}
  local m = #L
  local s = {}
  for i = 1, m do
    local h = dot(L[i], n) - d
    if abs(h) < e then h = 0 end
    s[i] = h
  end
  for i = 1, m do
    local j = i % m + 1
    if s[i] == 0 then T[#T + 1] = dot(sub(L[i], p0), w) end
    if s[i] * s[j] < 0 then
      local t = s[i] / (s[i] - s[j])
      local a, b = L[i], L[j]
      T[#T + 1] = (a.x + t * (b.x - a.x) - p0.x) * w.x + (a.y + t * (b.y - a.y) - p0.y) * w.y
        + (a.z + t * (b.z - a.z) - p0.z) * w.z
    end
  end
  return T
end

-- alle Schnittstrecken zwischen A und B eintragen; liefert auch die Liste
local function intersectfaces(A, B, e, coplanar)
  local list = {}
  for _, F in ipairs(A.faces) do
    if overlap(F.box, B.box, e) then
      for _, G in ipairs(B.faces) do
        if overlap(F.box, G.box, e) then
          local w = cross(F.n, G.n)
          local l2 = dot(w, w)
          if l2 < 1e-14 then
            if abs(dot(F.L[1], G.n) - G.d) < e and abs(dot(G.L[1], F.n) - F.d) < e and coplanar then
              for i = 1, #G.L do F.segs[#F.segs + 1] = { G.L[i], G.L[i % #G.L + 1] } end
              for i = 1, #F.L do G.segs[#G.segs + 1] = { F.L[i], F.L[i % #F.L + 1] } end
            end
          else
            -- Punkt auf beiden Ebenen
            local a, b = cross(G.n, w), cross(w, F.n)
            local p0 = { x = (F.d * a.x + G.d * b.x) / l2, y = (F.d * a.y + G.d * b.y) / l2, z = (F.d * a.z + G.d * b.z) / l2 }
            local l = sqrt(l2)
            w = { x = w.x / l, y = w.y / l, z = w.z / l }
            local T1 = lineparams(F, G.n, G.d, p0, w, e)
            local T2 = #T1 > 1 and lineparams(G, F.n, F.d, p0, w, e) or {}
            if #T2 > 1 then
              for _, t in ipairs(T2) do T1[#T1 + 1] = t end
              table.sort(T1)
              for i = 1, #T1 - 1 do
                local t1, t2 = T1[i], T1[i + 1]
                if t2 - t1 > e then
                  local tm = (t1 + t2) / 2
                  local m = { x = p0.x + tm * w.x, y = p0.y + tm * w.y, z = p0.z + tm * w.z }
                  if inpoly(F.q, dot(m, F.u), dot(m, F.v), e) >= 0 and inpoly(G.q, dot(m, G.u), dot(m, G.v), e) >= 0 then
                    local p = { x = p0.x + t1 * w.x, y = p0.y + t1 * w.y, z = p0.z + t1 * w.z }
                    local q = { x = p0.x + t2 * w.x, y = p0.y + t2 * w.y, z = p0.z + t2 * w.z }
                    local s = { p, q }
                    F.segs[#F.segs + 1] = s; G.segs[#G.segs + 1] = s
                    list[#list + 1] = s
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  return list
end

----------------------------------------------------------------------------
-- Gebiete einer Flaeche: Anordnung der Strecken in der Ebene
----------------------------------------------------------------------------
local function regions(F, e)
  if #F.segs == 0 then return { { outer = F.q, holes = {} } } end
  local V = {}
  local function vertex(x, y, p)
    for i, q in ipairs(V) do
      if abs(q[1] - x) < 2 * e and abs(q[2] - y) < 2 * e then return i end
    end
    local d = F.d
    V[#V + 1] = { x, y, p or { x = x * F.u.x + y * F.v.x + d * F.n.x, y = x * F.u.y + y * F.v.y + d * F.n.y,
      z = x * F.u.z + y * F.v.z + d * F.n.z } }
    return #V
  end
  local segs = {}
  local n = #F.q
  for i = 1, n do vertex(F.q[i][1], F.q[i][2], F.L[i]) end
  for i = 1, n do segs[i] = { i, i % n + 1 } end
  for _, s in ipairs(F.segs) do
    local a, b = s[1], s[2]
    local i = vertex(dot(a, F.u), dot(a, F.v), a)
    local j = vertex(dot(b, F.u), dot(b, F.v), b)
    if i ~= j then segs[#segs + 1] = { i, j } end
  end
  -- echte Kreuzungen als Punkte
  for i = 1, #segs do
    local a, b = V[segs[i][1]], V[segs[i][2]]
    for j = i + 1, #segs do
      local c, d = V[segs[j][1]], V[segs[j][2]]
      if math.max(a[1], b[1]) >= math.min(c[1], d[1]) - e and math.max(c[1], d[1]) >= math.min(a[1], b[1]) - e
        and math.max(a[2], b[2]) >= math.min(c[2], d[2]) - e and math.max(c[2], d[2]) >= math.min(a[2], b[2]) - e then
        local t1, t2, t3, t4 = turn(a, b, c), turn(a, b, d), turn(c, d, a), turn(c, d, b)
        if t1 * t2 < 0 and t3 * t4 < 0 then
          local t = t3 / (t3 - t4)
          vertex(a[1] + t * (b[1] - a[1]), a[2] + t * (b[2] - a[2]))
        end
      end
    end
  end
  -- Strecken an allen auf ihnen liegenden Punkten teilen
  local adj, seen = {}, {}
  for i = 1, #V do adj[i] = {} end
  for _, s in ipairs(segs) do
    local a, b = V[s[1]], V[s[2]]
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local l = sqrt(dx * dx + dy * dy)
    local on = {}
    for k, p in ipairs(V) do
      if k == s[1] then on[#on + 1] = { 0, k } elseif k == s[2] then on[#on + 1] = { l, k }
      else
        local px, py = p[1] - a[1], p[2] - a[2]
        local t = (px * dx + py * dy) / l
        if t > 0 and t < l and abs(px * dy - py * dx) / l < 2 * e then on[#on + 1] = { t, k } end
      end
    end
    table.sort(on, function(p, q) return p[1] < q[1] end)
    for k = 1, #on - 1 do
      local i, j = on[k][2], on[k + 1][2]
      if i ~= j and not (seen[i] and seen[i][j]) then
        seen[i] = seen[i] or {}; seen[j] = seen[j] or {}
        seen[i][j] = true; seen[j][i] = true
        adj[i][#adj[i] + 1] = j; adj[j][#adj[j] + 1] = i
      end
    end
  end
  -- lose Enden entfernen
  local stack = {}
  for i = 1, #V do if #adj[i] == 1 then stack[#stack + 1] = i end end
  while #stack > 0 do
    local i = table.remove(stack)
    if #adj[i] == 1 then
      local j = adj[i][1]
      adj[i] = {}
      for k, x in ipairs(adj[j]) do if x == i then table.remove(adj[j], k) break end end
      if #adj[j] == 1 then stack[#stack + 1] = j end
    end
  end
  -- Zusammenhangskomponenten
  local comp, nc = {}, 0
  for i = 1, #V do
    if not comp[i] and #adj[i] > 0 then
      nc = nc + 1
      local st = { i }; comp[i] = nc
      while #st > 0 do
        local k = table.remove(st)
        for _, j in ipairs(adj[k]) do if not comp[j] then comp[j] = nc; st[#st + 1] = j end end
      end
    end
  end
  -- Halbkanten nach Winkel ordnen, Umlaeufe verfolgen (Gebiet links)
  local pos = {}
  for i = 1, #V do
    local p = V[i]
    local ang = {}
    for _, j in ipairs(adj[i]) do ang[j] = atan(V[j][2] - p[2], V[j][1] - p[1]) end
    table.sort(adj[i], function(a, b) return ang[a] < ang[b] end)
    pos[i] = {}
    for k, j in ipairs(adj[i]) do pos[i][j] = k end
  end
  local done, plus, minus = {}, {}, {}
  for i = 1, #V do
    for _, j in ipairs(adj[i]) do
      if not (done[i] and done[i][j]) then
        local loop, a, b = {}, i, j
        repeat
          done[a] = done[a] or {}; done[a][b] = true
          loop[#loop + 1] = V[a]
          -- an b: im Uhrzeigersinn naechste Kante nach der Rueckrichtung
          local k = pos[b][a]
          local c = adj[b][(k - 2) % #adj[b] + 1]
          a, b = b, c
        until a == i and b == j
        local ar = area2(loop)
        if ar > e * e then plus[#plus + 1] = { outer = loop, holes = {}, area = ar, comp = comp[i] }
        elseif ar < -e * e then minus[#minus + 1] = { loop = loop, area = -ar, comp = comp[i] } end
      end
    end
  end
  for _, m in ipairs(minus) do
    local best
    local p = m.loop[1]
    for _, r in ipairs(plus) do
      if r.comp ~= m.comp and r.area > m.area and (not best or r.area < best.area)
        and inpoly(r.outer, p[1], p[2]) > 0 then best = r end
    end
    if best then best.holes[#best.holes + 1] = m.loop end
  end
  return plus
end

-- Gebiet in konvexe Stuecke, dazu ein innerer Punkt
local function pieces(r, F)
  local L = r.outer
  local T
  if #r.holes == 0 and isconvex(L) then
    T = { L }
    -- innerer Punkt: Schwerpunkt der Ecken
    local x, y = 0, 0
    for _, p in ipairs(L) do x = x + p[1]; y = y + p[2] end
    r.sample = { x / #L, y / #L }
    -- fast entartete Vielecke mit vielen Punkten auf einer Seite sind unkritisch
  else
    if #r.holes > 0 then L = bridge(L, r.holes) end
    local t = triangulate(L)
    local m, b = -1, nil
    for _, d in ipairs(t) do local a = area2(d); if a > m then m, b = a, d end end
    if not b then return {} end
    r.sample = { (b[1][1] + b[2][1] + b[3][1]) / 3, (b[1][2] + b[2][2] + b[3][2]) / 3 }
    -- unberuehrte Flaechen bleiben ganz, auch wenn sie nicht konvex sind
    T = (#F.segs == 0) and { r.outer } or mergeconvex(t)
  end
  return T
end

-- Lage eines Punktes: 'in', 'out', 'same', 'opp' (auf dem Rand mit gleicher /
-- entgegengesetzter Normale n)
local function classify(S, p, n, e)
  local b = S.box
  if p.x < b[1] - e or p.x > b[2] + e or p.y < b[3] - e or p.y > b[4] + e or p.z < b[5] - e or p.z > b[6] + e then
    return "out"
  end
  local w = 0
  for _, G in ipairs(S.faces) do
    local h = dot(p, G.n) - G.d
    if abs(h) < 4 * e then
      if inpoly(G.q, dot(p, G.u), dot(p, G.v), e) >= 0 then
        return dot(n, G.n) > 0 and "same" or "opp"
      end
    end
    if not G.tri then
      -- Faecher von der ersten Ecke (vorzeichenrichtig, auch nicht konvex)
      G.tri = true
    end
    local L = G.L
    local ax, ay, az = L[1].x - p.x, L[1].y - p.y, L[1].z - p.z
    local la = sqrt(ax * ax + ay * ay + az * az)
    local bx, by, bz = L[2].x - p.x, L[2].y - p.y, L[2].z - p.z
    local lb = sqrt(bx * bx + by * by + bz * bz)
    for i = 3, #L do
      local cx, cy, cz = L[i].x - p.x, L[i].y - p.y, L[i].z - p.z
      local lc = sqrt(cx * cx + cy * cy + cz * cz)
      local det = ax * (by * cz - bz * cy) + ay * (bz * cx - bx * cz) + az * (bx * cy - by * cx)
      local den = la * lb * lc + (ax * bx + ay * by + az * bz) * lc + (bx * cx + by * cy + bz * cz) * la
        + (cx * ax + cy * ay + cz * az) * lb
      w = w + 2 * atan(det, den)
      bx, by, bz, lb = cx, cy, cz, lc
    end
  end
  return w > 2 * pi and "in" or "out"
end

----------------------------------------------------------------------------
-- Ergebnis aufbauen
----------------------------------------------------------------------------
local function welder(e)
  local grid, V = {}, {}
  local s = 4 * e
  return V, function(p)
    local i, j, k = floor(p.x / s), floor(p.y / s), floor(p.z / s)
    for a = i - 1, i + 1 do for b = j - 1, j + 1 do for c = k - 1, k + 1 do
      local cell = grid[a .. ";" .. b .. ";" .. c]
      if cell then for _, id in ipairs(cell) do
        local q = V[id]
        if abs(q.x - p.x) < 3 * e and abs(q.y - p.y) < 3 * e and abs(q.z - p.z) < 3 * e then return id end
      end end
    end end end
    V[#V + 1] = CSG.point(p.x, p.y, p.z)
    local key = i .. ";" .. j .. ";" .. k
    grid[key] = grid[key] or {}
    table.insert(grid[key], #V)
    return #V
  end
end

local function edgetable(R)
  local E, order = {}, {}
  for fi, f in ipairs(R.facets) do
    local n = #f
    for j = 1, n do
      local a, b = f[j], f[j % n + 1]
      local lo, hi = a, b
      if lo > hi then lo, hi = hi, lo end
      E[lo] = E[lo] or {}
      local x = E[lo][hi]
      if not x then x = { lo, hi, faces = {} }; E[lo][hi] = x; order[#order + 1] = x end
      x.faces[#x.faces + 1] = fi
    end
  end
  return order
end

-- Punkte, die auf offenen Kanten anderer Stuecke liegen, dort einfuegen
local function fixjunctions(R, e)
  local open, pts, isp = {}, {}, {}
  for _, x in ipairs(edgetable(R)) do
    if #x.faces ~= 2 then
      open[#open + 1] = x
      for k = 1, 2 do if not isp[x[k]] then isp[x[k]] = true; pts[#pts + 1] = x[k] end end
    end
  end
  for _, x in ipairs(open) do
    local a, b = R.vertices[x[1]], R.vertices[x[2]]
    local d = sub(b, a)
    local l2 = dot(d, d)
    local on = {}
    for _, k in ipairs(pts) do
      if k ~= x[1] and k ~= x[2] then
        local p = sub(R.vertices[k], a)
        local t = dot(p, d) / l2
        if t > 0 and t < 1 then
          local q = { x = p.x - t * d.x, y = p.y - t * d.y, z = p.z - t * d.z }
          if dot(q, q) < 16 * e * e then on[#on + 1] = { t, k } end
        end
      end
    end
    if #on > 0 then
      table.sort(on, function(p, q) return p[1] < q[1] end)
      for _, fi in ipairs(x.faces) do
        local f = R.facets[fi]
        for j = 1, #f do
          local p, q = f[j], f[j % #f + 1]
          if p == x[1] and q == x[2] then
            for m = #on, 1, -1 do table.insert(f, j + 1, on[m][2]) end break
          elseif p == x[2] and q == x[1] then
            for m = 1, #on do table.insert(f, j + 1, on[m][2]) end break
          end
        end
      end
    end
  end
end

-- echte Kanten und zusammenhaengende ebene Gebiete
function CSG.analyse(R)
  local N = {}
  for fi, f in ipairs(R.facets) do
    local L = {}
    for j, k in ipairs(f) do L[j] = R.vertices[k] end
    N[fi] = newell(L)
  end
  local U = {}
  for fi in ipairs(R.facets) do U[fi] = unit(N[fi]) end
  local par = {}
  for i = 1, #R.facets do par[i] = i end
  local function find(i) while par[i] ~= i do par[i] = par[par[i]]; i = par[i] end return i end
  R.edges = {}
  local all = edgetable(R)
  R.closed = true
  for _, x in ipairs(all) do
    local f1, f2 = x.faces[1], x.faces[2]
    if #x.faces ~= 2 then R.closed = #x.faces % 2 == 0 and R.closed end
    if #x.faces == 2 and dot(U[f1], U[f2]) > 1 - 1e-8 then par[find(f1)] = find(f2)
    else R.edges[#R.edges + 1] = { x[1], x[2], f1, f2 } end
  end
  R.meshedges = #all
  local reg, id = {}, {}
  for fi in ipairs(R.facets) do
    local r = find(fi)
    if not id[r] then reg[#reg + 1] = { facets = {}, normal = U[fi], area = 0 }; id[r] = reg[#reg] end
    local g = id[r]
    g.facets[#g.facets + 1] = fi
    g.area = g.area + sqrt(dot(N[fi], N[fi])) / 2
  end
  -- Randzuege je Gebiet
  for _, g in ipairs(reg) do
    local nxt = {}
    local cnt = {}
    for _, fi in ipairs(g.facets) do
      local f = R.facets[fi]
      for j = 1, #f do
        local a, b = f[j], f[j % #f + 1]
        cnt[a] = cnt[a] or {}; cnt[a][b] = true
      end
    end
    local order = {}
    for _, fi in ipairs(g.facets) do
      local f = R.facets[fi]
      for j = 1, #f do
        local a, b = f[j], f[j % #f + 1]
        if not (cnt[b] and cnt[b][a]) then nxt[a] = nxt[a] or {}; table.insert(nxt[a], b); order[#order + 1] = a end
      end
    end
    g.loops = {}
    for _, s in ipairs(order) do
      while nxt[s] and #nxt[s] > 0 do
        local loop, a = {}, s
        repeat
          loop[#loop + 1] = a
          local b = table.remove(nxt[a])
          a = b
        until a == s or not nxt[a] or #nxt[a] == 0
        g.loops[#g.loops + 1] = loop
      end
    end
  end
  R.regions = reg
  return R
end

local rules = {
  union = { { out = 1, same = 1 }, { out = 1 } },
  intersection = { { ["in"] = 1, same = 1 }, { ["in"] = 1 } },
  difference = { { out = 1, opp = 1 }, { ["in"] = -1 } },
}

-- opt.open = true: A ist eine offene Flaeche; nur ihre Gebiete werden uebernommen
function CSG.op(P, Q, what, opt)
  opt = opt or {}
  local rule = rules[what] or error("hhgym-base-csg: unknown operation '" .. tostring(what) .. "'")
  local S = { prepare(P), prepare(Q) }
  local size = math.max(boxsize(S[1].box), boxsize(S[2].box), 1e-9)
  if size == huge then size = 1 end
  local e = (opt.eps or 1e-7) * size
  intersectfaces(S[1], S[2], e, true)
  local V, weld = welder(e)
  local R = { vertices = V, facets = {}, src = {}, face = {} }
  for s = 1, (opt.open and 1 or 2) do
    local X, O = S[s], S[3 - s]
    -- unberuehrte Nachbarflaechen haben dieselbe Lage
    local byedge, cls = {}, {}
    local par = {}
    for i = 1, #X.faces do par[i] = i end
    local function find(i) while par[i] ~= i do par[i] = par[par[i]]; i = par[i] end return i end
    for i, F in ipairs(X.faces) do
      if #F.segs == 0 then
        for j = 1, #F.idx do
          local a, b = F.idx[j], F.idx[j % #F.idx + 1]
          if a > b then a, b = b, a end
          local k = a .. ";" .. b
          if byedge[k] then par[find(i)] = find(byedge[k]) else byedge[k] = i end
        end
      end
    end
    for i, F in ipairs(X.faces) do
      for _, r in ipairs(regions(F, e)) do
        local T = pieces(r, F)
        if #T > 0 then
          local x, y = r.sample[1], r.sample[2]
          if #F.segs == 0 or inpoly(F.q, x, y, e) > 0 then
            local c
            local root = #F.segs == 0 and find(i)
            if root and cls[root] then c = cls[root]
            else
              local p = { x = x * F.u.x + y * F.v.x + F.d * F.n.x, y = x * F.u.y + y * F.v.y + F.d * F.n.y,
                z = x * F.u.z + y * F.v.z + F.d * F.n.z }
              c = classify(O, p, F.n, e)
              if root then cls[root] = c end
            end
            local k = rule[s][c]
            if k then
              for _, t in ipairs(T) do
                local f = {}
                for m = 1, #t do
                  local id = weld(t[k == 1 and m or #t + 1 - m][3])
                  if f[#f] ~= id then f[#f + 1] = id end
                end
                while #f > 1 and f[1] == f[#f] do f[#f] = nil end
                if #f >= 3 then
                  R.facets[#R.facets + 1] = f
                  R.src[#R.facets] = s
                  R.face[#R.facets] = F.id
                end
              end
            end
          end
        end
      end
    end
  end
  fixjunctions(R, e)
  return CSG.analyse(R)
end

-- Strecken zu Zuegen verketten
local function chain(list, e)
  local V, weld = welder(e)
  local adj, used = {}, {}
  local E = {}
  for _, s in ipairs(list) do
    local a, b = weld(s[1]), weld(s[2])
    if a ~= b then
      local lo, hi = math.min(a, b), math.max(a, b)
      local k = lo .. ";" .. hi
      if not used[k] then
        used[k] = true
        E[#E + 1] = { a, b }
        adj[a] = adj[a] or {}; adj[b] = adj[b] or {}
        table.insert(adj[a], { b, #E }); table.insert(adj[b], { a, #E })
      end
    end
  end
  local done, out = {}, {}
  -- geradeaus weiter: an Verzweigungen die Fortsetzung mit dem kleinsten Knick
  local function walk(a)
    local L, prev = { V[a] }, nil
    local start = a
    while true do
      local best, bc
      for _, x in ipairs(adj[a]) do
        if not done[x[2]] then
          local c = 0
          if prev then c = dot(unit(sub(V[a], V[prev])), unit(sub(V[x[1]], V[a]))) end
          if not best or c > bc then best, bc = x, c end
        end
      end
      if not best then break end
      done[best[2]] = true
      prev, a = a, best[1]
      if a == start then return L, true end
      L[#L + 1] = V[a]
    end
    return L, false
  end
  for a = 1, #V do
    if adj[a] and #adj[a] % 2 == 1 then
      while true do
        local L, c = walk(a)
        if #L < 2 then break end
        L.closed = c; out[#out + 1] = L
      end
    end
  end
  for a = 1, #V do
    while adj[a] do
      local L, c = walk(a)
      if #L < 2 then break end
      L.closed = c; out[#out + 1] = L
    end
  end
  return out
end
CSG.chain = chain

function CSG.curves(P, Q, opt)
  local A, B = prepare(P), prepare(Q)
  local e = ((opt or {}).eps or 1e-7) * math.max(boxsize(A.box), boxsize(B.box), 1e-9)
  return chain(intersectfaces(A, B, e, false), e)
end

-- aeussere Flaeche: alle Flaechen untereinander schneiden, vom Mittelpunkt aus nur
-- die jeweils aeussersten Gebiete behalten; face[f] = Nummer der Ausgangsflaeche
function CSG.outer(P, center, opt)
  local S = prepare(P)
  local b = S.box
  local size = boxsize(b)
  local e = ((opt or {}).eps or 1e-7) * size
  local c = center or { x = (b[1] + b[2]) / 2, y = (b[3] + b[4]) / 2, z = (b[5] + b[6]) / 2 }
  for i = 1, #S.faces do
    intersectfaces({ faces = { S.faces[i] } }, { faces = { table.unpack(S.faces, i + 1) }, box = b }, e, true)
  end
  local V, weld = welder(e)
  local R = { vertices = V, facets = {}, src = {}, face = {} }
  for i, F in ipairs(S.faces) do
    for _, r in ipairs(regions(F, e)) do
      local T = pieces(r, F)
      local x, y = r.sample and r.sample[1], r.sample and r.sample[2]
      if #T > 0 and inpoly(F.q, x, y, e) > 0 then
        local p = { x = x * F.u.x + y * F.v.x + F.d * F.n.x, y = x * F.u.y + y * F.v.y + F.d * F.n.y,
          z = x * F.u.z + y * F.v.z + F.d * F.n.z }
        local w = sub(p, c)
        local free = true
        for j, G in ipairs(S.faces) do
          if j ~= i then
            local dn = dot(w, G.n)
            if abs(dn) > 1e-12 * size then
              local t = (G.d - dot(c, G.n)) / dn
              -- weiter aussen, oder in derselben Ebene (dann zaehlt nur eine Flaeche)
              if t > 1 + 1e-6 or (j < i and t > 1 - 1e-6 and abs(dot(F.n, G.n)) > 1 - 1e-9) then
                local q = { x = c.x + t * w.x, y = c.y + t * w.y, z = c.z + t * w.z }
                if inpoly(G.q, dot(q, G.u), dot(q, G.v), e) >= 0 then free = false break end
              end
            end
          end
        end
        if free then
          local flip = dot(w, F.n) < 0
          for _, t in ipairs(T) do
            local f = {}
            for m = 1, #t do
              local id = weld(t[flip and #t + 1 - m or m][3])
              if f[#f] ~= id then f[#f + 1] = id end
            end
            while #f > 1 and f[1] == f[#f] do f[#f] = nil end
            if #f >= 3 then
              R.facets[#R.facets + 1] = f
              R.src[#R.facets] = 1; R.face[#R.facets] = F.id
            end
          end
        end
      end
    end
  end
  fixjunctions(R, e)
  return CSG.analyse(R)
end

-- konvexe Huelle: schrittweise mit leicht verschobenen Punkten (keine Sonderfaelle),
-- danach koplanare Dreiecke der echten Punkte zusammenfassen
function CSG.hull(pts, opt)
  local P = {}
  local b = { huge, -huge, huge, -huge, huge, -huge }
  for _, p in ipairs(pts) do
    b[1] = math.min(b[1], p.x); b[2] = math.max(b[2], p.x); b[3] = math.min(b[3], p.y)
    b[4] = math.max(b[4], p.y); b[5] = math.min(b[5], p.z); b[6] = math.max(b[6], p.z)
  end
  local size = boxsize(b)
  -- doppelte Punkte weglassen
  local V, weld = welder(1e-7 * size)
  for _, p in ipairs(pts) do weld(p) end
  local n = #V
  local seed = 12345
  local function rnd() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 - 0.5 end
  for i, p in ipairs(V) do
    local d = 2e-7 * size
    P[i] = { x = p.x + d * rnd(), y = p.y + d * rnd(), z = p.z + d * rnd() }
  end
  -- Anfangstetraeder
  local function far(f) local k, m = 1, -1; for i = 1, n do local h = f(P[i]); if h > m then k, m = i, h end end return k, m end
  local a = far(function(p) return -p.x end)
  local c = far(function(p) local d = sub(p, P[a]) return dot(d, d) end)
  local u = unit(sub(P[c], P[a]))
  local d = far(function(p) local w = cross(sub(p, P[a]), u) return dot(w, w) end)
  local nn = unit(cross(sub(P[c], P[a]), sub(P[d], P[a])))
  local g, h = far(function(p) return abs(dot(sub(p, P[a]), nn)) end)
  if h < 1e-5 * size then error("hhgym-base-csg: hull of coplanar points") end
  local F = {}
  local mid = { x = (P[a].x + P[c].x + P[d].x + P[g].x) / 4, y = (P[a].y + P[c].y + P[d].y + P[g].y) / 4,
    z = (P[a].z + P[c].z + P[d].z + P[g].z) / 4 }
  local function face(i, j, k)
    local m = cross(sub(P[j], P[i]), sub(P[k], P[i]))
    local o = dot(m, P[i])
    if dot(m, mid) > o then i, j = j, i; m = { x = -m.x, y = -m.y, z = -m.z }; o = -o end
    F[#F + 1] = { i, j, k, n = m, d = o }
  end
  face(a, c, d); face(a, c, g); face(a, d, g); face(c, d, g)
  for i = 1, n do
    if i ~= a and i ~= c and i ~= d and i ~= g then
      local keep, E, any = {}, {}, false
      for _, f in ipairs(F) do
        if dot(f.n, P[i]) > f.d then
          any = true
          for k = 1, 3 do E[f[k] * 1048576 + f[k % 3 + 1]] = { f[k], f[k % 3 + 1] } end
        else keep[#keep + 1] = f end
      end
      if any then
        F = keep
        local L = {}
        for k, x in pairs(E) do if not E[x[2] * 1048576 + x[1]] then L[#L + 1] = x end end
        table.sort(L, function(p, q) return p[1] < q[1] end)
        for _, x in ipairs(L) do face(x[1], x[2], i) end
      end
    end
  end
  -- zusammenfassen: Dreiecke, deren Punkte alle in der Ebene des groessten Nachbarn liegen
  local tol = (opt and opt.eps or 1e-5) * size
  table.sort(F, function(p, q) return dot(p.n, p.n) > dot(q.n, q.n) end)
  local byedge = {}
  for i, f in ipairs(F) do for k = 1, 3 do byedge[f[k] * 1048576 + f[k % 3 + 1]] = i end end
  local grp, facets = {}, {}
  for i, f in ipairs(F) do
    if not grp[i] then
      grp[i] = i
      local m = unit(cross(sub(V[f[2]], V[f[1]]), sub(V[f[3]], V[f[1]])))
      local o = dot(m, V[f[1]])
      local st, nxt = { i }, {}
      local mem = {}
      while #st > 0 do
        local j = table.remove(st)
        mem[#mem + 1] = j
        for k = 1, 3 do
          local q = byedge[F[j][k % 3 + 1] * 1048576 + F[j][k]]
          if q and not grp[q] then
            local ok = true
            for l = 1, 3 do if abs(dot(m, V[F[q][l]]) - o) > tol then ok = false end end
            if ok then grp[q] = i; st[#st + 1] = q end
          end
        end
      end
      for _, j in ipairs(mem) do for k = 1, 3 do
        local q = byedge[F[j][k % 3 + 1] * 1048576 + F[j][k]]
        if grp[q] ~= i then nxt[F[j][k]] = F[j][k % 3 + 1] end
      end end
      local s = next(nxt)
      for k in pairs(nxt) do if k < s then s = k end end
      local L, k = {}, s
      repeat L[#L + 1] = k; k = nxt[k] until k == s or not k or #L > n
      -- Punkte auf geraden Kanten weglassen
      local G = {}
      for q = 1, #L do
        local x, y, z = V[L[(q - 2) % #L + 1]], V[L[q]], V[L[q % #L + 1]]
        local w = cross(unit(sub(y, x)), unit(sub(z, y)))
        if dot(w, w) > 1e-10 then G[#G + 1] = L[q] end
      end
      if #G >= 3 then facets[#facets + 1] = G end
    end
  end
  -- nur benutzte Punkte
  local id, W = {}, {}
  for _, f in ipairs(facets) do for k, i in ipairs(f) do
    if not id[i] then W[#W + 1] = V[i]; id[i] = #W end
    f[k] = id[i]
  end end
  return { vertices = W, facets = facets }
end

-- Quader als Halbraum auf der Seite von n
local function halfspace(P, p, n)
  n = unit(n)
  local b = prepare(P).box
  local c = { x = (b[1] + b[2]) / 2, y = (b[3] + b[4]) / 2, z = (b[5] + b[6]) / 2 }
  local s = 1.37 * sqrt((b[2] - b[1]) ^ 2 + (b[4] - b[3]) ^ 2 + (b[6] - b[5]) ^ 2) + 1e-6
  local u, v = basis(n)
  local h = dot(sub(c, p), n)
  local o = { x = c.x - h * n.x, y = c.y - h * n.y, z = c.z - h * n.z }
  local V = {}
  local H = s + abs(h)
  for k = 0, 1 do
    for _, q in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
      V[#V + 1] = { x = o.x + s * (q[1] * u.x + q[2] * v.x) + k * H * n.x,
        y = o.y + s * (q[1] * u.y + q[2] * v.y) + k * H * n.y,
        z = o.z + s * (q[1] * u.z + q[2] * v.z) + k * H * n.z }
    end
  end
  return { vertices = V, facets = { { 4, 3, 2, 1 }, { 5, 6, 7, 8 }, { 1, 2, 6, 5 }, { 2, 3, 7, 6 }, { 3, 4, 8, 7 }, { 4, 1, 5, 8 } } }
end
-- Teile von P auf der Seite von n und auf der Gegenseite (src 2 = Schnittflaeche)
function CSG.halves(P, p, n, opt)
  local H = halfspace(P, p, n)
  return CSG.op(P, H, "intersection", opt), CSG.op(P, H, "difference", opt)
end

-- Teil von P mit n.p <= c; die Schnittflaeche hat src = 0 und face = 0
function CSG.halfspace(P, n, c, opt)
  local m = { x = n.x or n[1], y = n.y or n[2], z = n.z or n[3] }
  local k = c / dot(m, m)
  local R = CSG.op(P, halfspace(P, { x = k * m.x, y = k * m.y, z = k * m.z }, m), "difference", opt)
  for f, s in ipairs(R.src) do if s == 2 then R.src[f] = 0; R.face[f] = 0 end end
  R.section = {}
  for _, g in ipairs(R.regions) do
    if R.src[g.facets[1]] == 0 then R.section[#R.section + 1] = g end
  end
  return R
end

function CSG.volume(P)
  local v = 0
  for _, f in ipairs(P.facets) do
    local a = P.vertices[f[1]]
    for j = 2, #f - 1 do v = v + dot(a, cross(P.vertices[f[j]], P.vertices[f[j + 1]])) end
  end
  return v / 6
end

return CSG
