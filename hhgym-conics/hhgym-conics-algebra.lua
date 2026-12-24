-- hhgym-conics-algebra.lua -- projektive Rechnung mit Kegelschnitten (fuer die Bibliotheken)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Punkte und Geraden homogen {x, y, w}; ein Eintrag E (siehe Kern) hat die
-- Matrix E.Q und, wenn nicht entartet, den Kegelschnitt E.K.
--   H.quartic(c)            reelle Nullstellen (mit Vielfachheit) von c4 s^4 + ... + c0
--   H.ratparam(K)           Matrix M: P(s) = M (s^2, s, 1) durchlaeuft K
--   H.split(Q)              entarteter Kegelschnitt -> Geraden (1 oder 2) oder Punkt
--   H.intersect(E1, E2)     Schnittpunkte {x, y, mult}, Anzahl nichtreeller Punkte,
--                           Anzahl unendlich ferner Punkte
--   H.commontangents(E1, E2) gemeinsame Tangenten {l1, l2, l3, mult}
--   H.lineconic(l, E)       Schnittpunkte Gerade/Kegelschnitt
--   H.degenerate(Q1, Q2)    entartete Mitglieder des Bueschels
--   H.drawentry, H.drawline, H.meet  Zeichenhilfen
local sqrt, abs, huge, pi = math.sqrt, math.abs, math.huge, math.pi
return function(C, H)
local dot, cross, matvec, mul = H.dot, H.cross, H.matvec, H.mul

-- Nullstellen (Durand-Kerner), c = {c0, c1, ..}; doppelte werden zusammengefasst.
-- Ergebnis: Liste {s, mult}; s = huge steht fuer den Punkt s = unendlich
function H.polyroots(c)
  local n, m = #c - 1, 0
  for i = 1, #c do m = math.max(m, abs(c[i])) end
  if m == 0 then return nil, 0 end
  local a, res = {}, {}
  for i = 1, #c do a[i] = c[i]/m end
  local inf = 0
  while n > 0 and abs(a[n+1]) < 1e-10 do inf = inf + 1; n = n - 1 end
  if inf > 0 then res[1] = { huge, inf } end
  if n == 0 then return res, 0 end
  local R = 0
  for i = 1, n do a[i] = a[i]/a[n+1]; R = math.max(R, abs(a[i])^(1/(n+1-i))) end
  a[n+1] = 1
  local zr, zi = {}, {}
  for i = 1, n do local w = 2*pi*i/n + 0.4; zr[i], zi[i] = R*math.cos(w) + 1e-9, R*math.sin(w) end
  for _ = 1, 400 do
    local d = 0
    for i = 1, n do
      local pr, pim = 1, 0
      for k = n, 1, -1 do pr, pim = pr*zr[i] - pim*zi[i] + a[k], pr*zi[i] + pim*zr[i] end
      local qr, qi = 1, 0
      for j = 1, n do if j ~= i then
        local dr, di = zr[i] - zr[j], zi[i] - zi[j]
        qr, qi = qr*dr - qi*di, qr*di + qi*dr
      end end
      local q2 = qr*qr + qi*qi
      if q2 > 1e-300 then
        local er, ei = (pr*qr + pim*qi)/q2, (pim*qr - pr*qi)/q2
        zr[i], zi[i] = zr[i] - er, zi[i] - ei
        d = math.max(d, abs(er) + abs(ei))
      end
    end
    if d < 1e-15*(1 + R) then break end
  end
  -- Haufen bilden: Mittelwert eines Haufens ist viel genauer als die Einzelwerte
  local used, complex = {}, 0
  for i = 1, n do if not used[i] then
    local sr, si, k = zr[i], zi[i], 1
    used[i] = true
    for j = i+1, n do
      if not used[j] and abs(zr[j]-zr[i]) + abs(zi[j]-zi[i]) < 2e-4*(1 + abs(zr[i])) then
        used[j] = true; sr, si, k = sr + zr[j], si + zi[j], k + 1
      end
    end
    if abs(si/k) < 1e-7*(1 + abs(sr/k)) then res[#res+1] = { sr/k, k } else complex = complex + k end
  end end
  table.sort(res, function(x, y) return x[1] < y[1] end)
  return res, complex
end

function H.ratparam(K)
  local M
  if K.kind == "ellipse" then M = { { -K.a, 0, K.a }, { 0, 2*K.b, 0 }, { 1, 0, 1 } }
  elseif K.kind == "hyperbola" then M = { { K.a, 0, K.a }, { 0, 2*K.b, 0 }, { -1, 0, 1 } }
  else M = { { 1, 0, 0 }, { 0, 2*K.p, 0 }, { 0, 0, 2*K.p } } end
  return H.matmul({ { K.ca, -K.sa, K.cx }, { K.sa, K.ca, K.cy }, { 0, 0, 1 } }, M)
end
local function at(M, s)
  if s == huge or abs(s) > 1e8 then return { M[1][1], M[2][1], M[3][1] } end
  return matvec(M, { s*s, s, 1 })
end
-- Q(P(s)) als Polynom 4. Grades
local function substitute(Q, M)
  local G = H.matmul(H.transpose(M), H.matmul(Q, M))
  return { G[3][3], 2*G[2][3], 2*G[1][3] + G[2][2], 2*G[1][2], G[1][1] }
end

-- endlicher Punkt oder nil
local function finite(P)
  local m = math.max(abs(P[1]), abs(P[2]), abs(P[3]))
  if abs(P[3]) < 1e-9*m then return nil end
  return { P[1]/P[3], P[2]/P[3] }
end
H.finite = finite
function H.meet(l, k) return finite(cross(l, k)) end

-- entarteter Kegelschnitt: { l, m } oder { l } (Doppelgerade) oder nil, Punkt
function H.split(Q)
  local B = H.adjugate(Q)
  local best, bi = 0, 1
  for i = 1, 3 do if abs(B[i][i]) > abs(best) then best, bi = B[i][i], i end end
  local G = { {Q[1][1],Q[1][2],Q[1][3]}, {Q[2][1],Q[2][2],Q[2][3]}, {Q[3][1],Q[3][2],Q[3][3]} }
  local double = abs(best) < 1e-9
  if not double then
    if best > 0 then return nil, finite({ B[1][bi], B[2][bi], B[3][bi] }) end
    local s = sqrt(-best)
    local p = { B[1][bi]/s, B[2][bi]/s, B[3][bi]/s }
    G[1][2] = G[1][2] - p[3]; G[2][1] = G[2][1] + p[3]
    G[1][3] = G[1][3] + p[2]; G[3][1] = G[3][1] - p[2]
    G[2][3] = G[2][3] - p[1]; G[3][2] = G[3][2] + p[1]
  end
  local gm, gi, gj = 0, 1, 1
  for i = 1, 3 do for j = 1, 3 do if abs(G[i][j]) > gm then gm, gi, gj = abs(G[i][j]), i, j end end end
  local l, m = { G[gi][1], G[gi][2], G[gi][3] }, { G[1][gj], G[2][gj], G[3][gj] }
  local res = {}
  for _, g in ipairs(double and { l } or { l, m }) do
    if g[1]^2 + g[2]^2 > 1e-16*g[3]^2 then res[#res+1] = H.normline(g) end   -- nicht die Ferngerade
  end
  return res
end

-- Schnittpunkte zu einer homogenen Geraden
function H.lineconic(l, E)
  local n2 = l[1]^2 + l[2]^2
  if n2 < 1e-20 then return {}, 0 end
  local P0 = { -l[1]*l[3]/n2, -l[2]*l[3]/n2, 1 }
  local d = { -l[2]/sqrt(n2), l[1]/sqrt(n2), 0 }
  local Q = E.Q
  local r, cplx = H.polyroots({ dot(P0, matvec(Q, P0)), 2*dot(P0, matvec(Q, d)), dot(d, matvec(Q, d)) })
  if not r then return {}, 0, 0, true end
  local res, inf = {}, 0
  for _, s in ipairs(r) do
    if s[1] == huge then inf = inf + s[2]
    else res[#res+1] = { P0[1] + s[1]*d[1], P0[2] + s[1]*d[2], mult = s[2], s = s[1] } end
  end
  return res, cplx, inf
end

local function addpoint(res, P, mult)
  for _, R in ipairs(res) do
    if abs(R[1]-P[1]) + abs(R[2]-P[2]) < 1e-6*(1 + abs(P[1]) + abs(P[2])) then R.mult = R.mult + mult; return end
  end
  res[#res+1] = { P[1], P[2], mult = mult }
end

function H.intersect(E1, E2)
  if not E1.K and E2.K then E1, E2 = E2, E1 end
  local res, inf = {}, 0
  if E1.K then
    local M = H.ratparam(E1.K)
    local r, cplx = H.polyroots(substitute(E2.Q, M))
    if not r then return {}, 0, 0, true end          -- derselbe Kegelschnitt
    for _, s in ipairs(r) do
      local P = finite(at(M, s[1]))
      if P then addpoint(res, P, s[2]) else inf = inf + s[2] end
    end
    return res, cplx, inf
  end
  local cplx = 0
  local L = H.split(E1.Q)
  for _, l in ipairs(L or {}) do
    local ps, c, i = H.lineconic(l, E2)
    cplx, inf = cplx + c, inf + (i or 0)
    for _, P in ipairs(ps) do addpoint(res, P, P.mult) end
  end
  return res, cplx, inf
end

-- gemeinsame Tangenten: Tangente von K1 im Punkt P(s) ist Q1 P(s); sie beruehrt
-- K2, wenn sie auf dem dualen Kegelschnitt adj(Q2) liegt
function H.commontangents(E1, E2)
  if not (E1.K and E2.K) then return {} end
  local M = H.matmul(E1.Q, H.ratparam(E1.K))
  local r = H.polyroots(substitute(H.adjugate(E2.Q), M))
  local res = {}
  for _, s in ipairs(r or {}) do
    local l = at(M, s[1])
    if l[1]^2 + l[2]^2 > 1e-16*l[3]^2 then l = H.normline(l); l.mult = s[2]; res[#res+1] = l end
  end
  return res
end
-- Beruehrpunkt einer Tangente
function H.touch(l, E) return finite(matvec(H.adjugate(E.Q), l)) end

-- entartete Mitglieder cos(w) Q1 + sin(w) Q2: Liste { w (Grad), Q }
function H.combine(Q1, Q2, w)
  local c, s, R = math.cos(math.rad(w)), math.sin(math.rad(w)), {}
  for i = 1, 3 do R[i] = {} for j = 1, 3 do R[i][j] = c*Q1[i][j] + s*Q2[i][j] end end
  return R
end
function H.degenerate(Q1, Q2)
  -- det(Q1 + m Q2) = d0 + d1 m + d2 m^2 + d3 m^3
  local function tr(A, B) local t = 0 for i = 1, 3 do for j = 1, 3 do t = t + A[i][j]*B[j][i] end end return t end
  local A1, A2 = H.adjugate(Q1), H.adjugate(Q2)
  local r = H.polyroots({ H.det3(Q1), tr(A1, Q2), tr(A2, Q1), H.det3(Q2) })
  local res = {}
  for _, s in ipairs(r or {}) do
    local w = s[1] == huge and 90 or math.deg(math.atan(s[1]))
    res[#res+1] = { w = w, Q = H.combine(Q1, Q2, w), mult = s[2] }
  end
  return res
end

-------------------------------------------------------------- Zeichenhilfen
-- Stueck der Geraden l im Rechteck box
function H.lineinbox(l, box)
  local n2 = l[1]^2 + l[2]^2
  local P = { -l[1]*l[3]/n2, -l[2]*l[3]/n2 }
  local d = { -l[2], l[1] }
  local s1, s2 = -huge, huge
  for k = 1, 2 do
    if abs(d[k]) < 1e-12 then
      if P[k] < box[k] or P[k] > box[k+2] then return nil end
    else
      local a, b = (box[k]-P[k])/d[k], (box[k+2]-P[k])/d[k]
      if a > b then a, b = b, a end
      s1, s2 = math.max(s1, a), math.min(s2, b)
    end
  end
  if s1 >= s2 then return nil end
  return { P[1]+s1*d[1], P[2]+s1*d[2] }, { P[1]+s2*d[1], P[2]+s2*d[2] }
end
-- Gerade l zeichnen: im Rechteck oder ueber die Punkte pts hinaus (um ext)
function H.drawline(style, l, box, pts, ext)
  local A, B
  if box then A, B = H.lineinbox(l, box)
  else
    local d, lo, hi = { -l[2], l[1] }, huge, -huge
    local O
    for _, P in ipairs(pts or {}) do if P then
      O = O or P
      local s = (P[1]-O[1])*d[1] + (P[2]-O[2])*d[2]
      lo, hi = math.min(lo, s), math.max(hi, s)
    end end
    if not O then return end
    ext = ext or math.max(0.5, 0.15*(hi - lo))
    -- O auf die Gerade projizieren
    local e = l[1]*O[1] + l[2]*O[2] + l[3]
    O = { O[1] - e*l[1], O[2] - e*l[2] }
    A, B = { O[1]+(lo-ext)*d[1], O[2]+(lo-ext)*d[2] }, { O[1]+(hi+ext)*d[1], O[2]+(hi+ext)*d[2] }
  end
  if A and H.norm(H.sub(A, B)) > 1e-6 then H.line(style, A, B) end
end
-- Kurvenzuege eines Kegelschnitts; im Rechteck adaptiv, auch fuer riesige Halbachsen
function H.runs(K, box, tr, br, n)
  local res = {}
  local f = K:fn()
  for _, b in ipairs((K:ranges(tr, br, box))) do
    if not box then
      local pts = H.curves.sample(f, b[1], b[2], n or 200)
      if b.closed then pts[#pts] = nil end
      res[#res+1] = { pts = pts, closed = b.closed }
    else
      local diag = sqrt((box[3]-box[1])^2 + (box[4]-box[2])^2)
      local pts = {}
      local function near(p, q)
        local g = abs(p[1]-q[1]) + abs(p[2]-q[2])
        return math.max(p[1],q[1]) + g > box[1] and math.min(p[1],q[1]) - g < box[3]
          and math.max(p[2],q[2]) + g > box[2] and math.min(p[2],q[2]) - g < box[4]
      end
      local function go(t1, p, t2, q, depth)
        if depth < 14 and abs(p[1]-q[1]) + abs(p[2]-q[2]) > diag/60 and near(p, q) then
          local tm = (t1+t2)/2
          local m = f(tm)
          go(t1, p, tm, m, depth+1); go(tm, m, t2, q, depth+1)
        else pts[#pts+1] = q end
      end
      local N = 200
      local tp, pp = b[1], f(b[1])
      pts[1] = pp
      for i = 1, N do
        local t = b[1] + (b[2]-b[1])*i/N
        local p = f(t)
        go(tp, pp, t, p, 0); tp, pp = t, p
      end
      for _, r in ipairs(H.curves.clip_box(pts, box)) do res[#res+1] = { pts = r } end
    end
  end
  return res
end
-- Eintrag zeichnen: Kegelschnitt oder Geraden (dann ist box noetig)
function H.drawentry(style, E, box)
  if E.K then
    for _, r in ipairs(H.runs(E.K, box, E.tr, E.br)) do H.path(style, r.pts, r.closed) end
  else
    local L, P = H.split(E.Q)
    for _, l in ipairs(L or {}) do H.drawline(style, l, box, { { 0, 0 } }, 3) end
    if P then H.dot2("conic point", P) end
  end
end
-- Mitte und Groesse fuer Vorgaben
function H.extent(K)
  if K.kind == "parabola" then return K:toworld(K.p, 0), 3*K.p end
  return { K.cx, K.cy }, 1.4*math.max(K.a, K.b)
end
-- Geradengleichung als Text, groesster Koeffizient von x bzw. y ist 1
function H.lineequation(l)
  local s = abs(l[1]) >= abs(l[2]) and l[1] or l[2]
  local t = ""
  for i, n in ipairs({ "x", "y", "" }) do
    local v = l[i]/s
    if abs(v) > 1e-6 then
      t = t .. (v < 0 and "-" or (t == "" and "" or "+")) .. ((n ~= "" and abs(abs(v)-1) < 1e-6) and "" or H.fmt(abs(v))) .. n
    end
  end
  return t .. "=0"
end
-- eigene Beschriftungen "A,B,C" oder Vorgabe
function H.labels(v, def)
  if v == nil or v == true or v == "true" then return def end
  if not H.bool(v, true) then return {} end
  local t = {}
  for i, x in ipairs(H.split_list(v)) do t[i] = x end
  return t
end
function H.split_list(v)
  local t = {}
  for _, x in ipairs(H.splittop(H.strip(v))) do t[#t+1] = H.trim(x) end
  return t
end
end
