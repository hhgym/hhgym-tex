-- hhgym-complex-roots.lua -- Bibliothek roots: Potenzen, Wurzeln, Gleichungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   T.polynomial(text, namen, variable) -> P        "z^2-4z+13", "z^3=8i", "(z-1)^2(z+i)"
--     P[i] ist der Koeffizient von z^(i-1) (genaue Zahl aus hhgym-base-gaussian); P.dec: Dezimalzahlen
--   T.solve(P) -> { {z = Zahl, m = Vielfachheit}, .. }   genau, soweit es geht: Quadratwurzeln, z^n = a,
--     rationale Nullstellen und Faktoren; der Rest nach Durand-Kerner
-- Bilder: cplxPowers, cplxUnitRoots, cplxRoots, cplxQuadratic, cplxPolynomial;  Text: cplxSolve
return function(T)
local K, R, G, Pl, warn = T.K, T.R, T.G, T.Pl, T.warn
local Q = require("hhgym-base-rational")
local N = require("hhgym-base-rootfinding")
local E = T.parts
local pt, at, helper, arc, hide = E.pt, E.at, E.helper, E.arc, E.hide
local abs, min, max, cos, sin, rad, floor, sqrt = math.abs, math.min, math.max, math.cos, math.sin, math.rad, math.floor, math.sqrt
local new, value = G.new, G.rvalue

------------------------------------------------------------------------
-- Polynome lesen
------------------------------------------------------------------------
local function clean(P) while #P > 1 and G.iszero(P[#P]) do P[#P] = nil end return P end
local function padd(A, B, sign)
  local P = {}
  for i = 1, max(#A, #B) do
    local a, b = A[i] or new(0), B[i] or new(0)
    P[i] = sign < 0 and G.sub(a, b) or G.add(a, b)
  end
  return P
end
local function pmul(A, B)
  local P = {}
  for i = 1, #A + #B - 1 do P[i] = new(0) end
  for i, a in ipairs(A) do
    for j, b in ipairs(B) do
      if not G.iszero(a) and not G.iszero(b) then P[i + j - 1] = G.add(P[i + j - 1], G.mul(a, b)) end
    end
  end
  return P
end
-- Division mit Rest
local function pdiv(A, B)
  local r, q = {}, {}
  for i, a in ipairs(A) do r[i] = a end
  for i = #A - #B + 1, 1, -1 do
    local c = G.div(r[i + #B - 1], B[#B])
    q[i] = c
    for j, b in ipairs(B) do r[i + j - 1] = G.sub(r[i + j - 1], G.mul(c, b)) end
  end
  local zero = true
  for i = 1, #B - 1 do zero = zero and G.iszero(r[i]) end
  return q, zero
end

local function fail(s) error({ s }, 0) end
-- steht an der Stelle i die Variable V? davor duerfen i, j, pi und gespeicherte Namen stehen: 3iz
local function isvar(t, i, X, V)
  if t:sub(i, i + #V - 1) ~= V or t:sub(i + #V):find("^%a") then return false end
  local w = t:sub(1, i - 1):match("%a+$")
  return not w or w == "i" or w == "j" or w == "pi" or X.names[w] ~= nil
end
local function hasvar(t, X, V)
  for i = 1, #t do if isvar(t, i, X, V) then return true end end
  return false
end
local function readsum(s, X, V)
  s = K.trim(s)
  -- Summanden auf der obersten Ebene
  local parts, depth, from, sign = {}, 0, 1, 1
  local prev = ""
  for i = 1, #s + 1 do
    local c = s:sub(i, i)
    if c == "(" or c == "{" then depth = depth + 1 elseif c == ")" or c == "}" then depth = depth - 1 end
    if i > #s or depth == 0 and (c == "+" or c == "-") and prev ~= "^" and prev ~= "*" and prev ~= "/" then
      local t = K.trim(s:sub(from, i - 1))
      if t ~= "" then parts[#parts + 1] = { sign, t } elseif i > #s then fail("Term endet zu frueh") end
      if c == "-" then sign = t == "" and from > 1 and -sign or -1 elseif c == "+" then sign = 1 end
      from = i + 1
    end
    if c:find("%S") then prev = c end
  end
  local P = { new(0) }
  for _, p in ipairs(parts) do
    local t, F, coef = p[2], { new(1) }, ""
    -- Faktoren: (..)^k mit der Variablen, z^k, der Rest ist der Koeffizient
    local i = 1
    while i <= #t do
      local g = t:match("^%b()", i)
      if g and hasvar(g, X, V) then
        if t:sub(1, i - 1):find("/%s*$") then fail("die Variable steht im Nenner") end
        local A = readsum(g:sub(2, -2), X, V)
        i = i + #g
        local h = t:match("^%s*%^%s*{?%d+}?", i)
        local k = h and tonumber(h:match("%d+")) or 1
        if h then i = i + #h end
        if k > 40 then fail("Hochzahl " .. k .. " ist zu gross") end
        for _ = 1, k do F = pmul(F, A) end
        i = t:match("^%s*%*?%s*()", i)
      elseif g then coef = coef .. g i = i + #g
      elseif isvar(t, i, X, V) then
        if coef:find("/%s*$") then fail("die Variable steht im Nenner") end
        i = i + #V
        local h = t:match("^%s*%^%s*{?%d+}?", i)
        local k = h and tonumber(h:match("%d+")) or 1
        if h then i = i + #h end
        if k > 40 then fail("Hochzahl " .. k .. " ist zu gross") end
        local A = {}
        for j = 1, k do A[j] = new(0) end
        A[k + 1] = new(1)
        F = pmul(F, A)
        local d = t:match("^%s*/%s*()", i)                      -- z^2/4
        if d then coef = coef .. (K.trim(coef) == "" and "1" or "") .. "/" i = d
        else i = t:match("^%s*%*?%s*()", i) end
      else coef = coef .. t:sub(i, i) i = i + 1 end
    end
    coef = K.trim(coef):gsub("%*%s*$", "")
    local c = new(1)
    if coef ~= "" then
      local err
      c, err = G.parse(coef, X.names)
      if not c then fail(err) end
      if c.dec then X.dec = true end
    end
    P = padd(P, pmul(F, { c }), p[1])
  end
  return P
end
function T.polynomial(s, names, V)
  V = V or "z"
  local X = { names = {} }
  for k, v in pairs(names or {}) do if k ~= V then X.names[k] = v end end
  s = K.stripbraces(tostring(s)):gsub("\\cplxi%f[%A]", "i"):gsub("\\left%f[%A]", ""):gsub("\\right%f[%A]", ""):gsub("\\cdot%f[%A]", "*")
  s = T.signs(s:gsub("([%+%-]%s*)%((%-?[%d%.]+)%)%f[^%)%^]", "%1%2"))     -- x^2+(-4) wie x^2-4
  local ok, P = pcall(function()
    local l, r = s:match("^([^=]*)=([^=]*)$")
    local A = readsum(l or s, X, V)
    if not r then return A end
    local B = readsum(r, X, V)
    X.right = #A > 1 and #clean(B) == 1 and B[1] or nil
    return padd(A, B, -1)
  end)
  if not ok then warn("Polynom '" .. s .. "': " .. (type(P) == "table" and P[1] or tostring(P))) return nil end
  clean(P)
  P.dec = X.dec
  if P.dec then for _, c in ipairs(P) do c.dec = true end end
  return P
end

------------------------------------------------------------------------
-- Loesen
------------------------------------------------------------------------
local function iroot(n, k)
  local x = floor(n ^ (1 / k) + 0.5)
  for y = max(0, x - 1), x + 1 do
    local p = 1
    for _ = 1, k do p = p * y if p > n then break end end
    if p == n then return y end
  end
end
-- k-te Wurzel einer reellen Zahl >= 0
local function rroot(a, k)
  if k == 1 then return a end
  local q = G.rational(a)
  if q and q.n then
    local n, d = iroot(q.n, k), iroot(q.d, k)
    if n and d then return G.real(Q.new(n, d)) end
    if k % 2 == 0 then
      local s = G.rsqrt(a)
      if k == 2 or G.rational(s) then return rroot(s, k // 2) end
    end
  elseif k == 2 then return G.rsqrt(a) end
  return G.real(value(a) ^ (1 / k) + 0.0)
end
-- alle Loesungen von z^n = a, bei der mit dem kleinsten Winkel beginnend
local function nthroots(a, n, st)
  if G.iszero(a) then return { new(0) } end
  local r, w = G.polar(a)
  w = G.angle(w, not st or st.positive)
  local s = rroot(r, n)
  local L = {}
  for k = 0, n - 1 do
    L[k + 1] = G.cis(s, G.rdiv(G.radd(w, G.real(360 * k)), G.real(n)))
    L[k + 1].dec = a.dec
  end
  return L, s, w
end
local function realnumber(z) return G.riszero(z.im) end
local function allreal(P) for _, c in ipairs(P) do if not realnumber(c) then return false end end return true end
local function csqrt(D)
  if realnumber(D) then
    if value(D.re) >= 0 then return new(G.rsqrt(D.re)) end
    return new(0, G.rsqrt(G.rneg(D.re)))
  end
  return G.pow(D, Q.new(1, 2))
end
local function near(a, b, eps)
  local x, y = G.xy(a)
  local u, v = G.xy(b)
  return abs(x - u) < eps and abs(y - v) < eps
end
local function rationals(x, eps)                  -- Brueche nahe x mit kleinem Nenner
  local L = {}
  for d = 1, 60 do
    local n = floor(x * d + 0.5)
    if abs(x - n / d) < eps and Q.gcd(n, d) == 1 then L[#L + 1] = Q.new(n, d) end
  end
  return L
end
local function numeric(P)
  local c = {}
  for i, a in ipairs(P) do c[i] = { G.xy(a) } end
  local L = N.durandkerner(c, 400)
  local Z, real = {}, allreal(P)
  for _, p in ipairs(L[#L]) do
    for _, q in ipairs(Z) do                                  -- mehrfache Nullstellen liegen dicht beisammen
      if abs(p[1] - q[1] / q.m) + abs(p[2] - q[2] / q.m) < 1e-3 * max(1, abs(p[1]) + abs(p[2])) then
        q[1], q[2], q.m = q[1] + p[1], q[2] + p[2], q.m + 1
        goto next
      end
    end
    Z[#Z + 1] = { p[1], p[2], m = 1 }
    ::next::
  end
  local out = {}
  for i, q in ipairs(Z) do
    local x, y = q[1] / q.m, q[2] / q.m
    if real and abs(y) < 1e-7 * max(1, abs(x)) then y = 0 end
    if abs(x) < 1e-12 then x = 0 end
    out[i] = { z = new(x, y), m = q.m }
  end
  return out
end
local solve
local function deflate(P)                         -- genaue Teiler suchen
  for _, c in ipairs(P) do if not G.exact(c) then return nil end end
  local Z = numeric(P)
  for _, q in ipairs(Z) do
    local x, y = G.xy(q.z)
    for _, a in ipairs(rationals(x, 1e-4)) do
      for _, b in ipairs(rationals(y, 1e-4)) do
        local F = { G.neg(new(a, b)), new(1) }
        local p, ok = pdiv(P, F)
        if ok then return p, F end
      end
    end
  end
  if #P > 14 then return nil, nil, Z end
  for i, q in ipairs(Z) do                                    -- quadratische Faktoren
    for j = i + 1, #Z do
      local a, b = G.xy(q.z)
      local c, d = G.xy(Z[j].z)
      if abs(b + d) < 1e-4 and abs(a * d + b * c) < 1e-4 then
        for _, s in ipairs(rationals(a + c, 1e-6)) do
          for _, t in ipairs(rationals(a * c - b * d, 1e-6)) do
            local F = { new(t), new(-s), new(1) }
            local p, ok = pdiv(P, F)
            if ok then return p, F end
          end
        end
      end
    end
  end
  return nil, nil, Z
end
local function merge(L, M, k)
  for _, q in ipairs(M) do
    local known
    for _, p in ipairs(L) do if near(p.z, q.z, 1e-9) then known = p end end
    if known then known.m = known.m + q.m * (k or 1) else L[#L + 1] = { z = q.z, m = q.m * (k or 1) } end
  end
  return L
end
function solve(P, st)
  local n = #P - 1
  if n < 1 then return {} end
  local low = 1
  while G.iszero(P[low]) do low = low + 1 end
  if low > 1 then
    local A = {}
    for i = low, #P do A[#A + 1] = P[i] end
    return merge({ { z = new(0), m = low - 1 } }, solve(A, st))
  end
  if n == 1 then return { { z = G.neg(G.div(P[1], P[2])), m = 1 } } end
  local k = 0
  for i = 2, #P do if not G.iszero(P[i]) then k = Q.gcd(k, i - 1) end end
  if k > 1 and (n > 2 or not allreal(P)) then                  -- Polynom in z^k
    local A = {}
    for i = 1, #P, k do A[#A + 1] = P[i] end
    local L = {}
    for _, w in ipairs(solve(A, st)) do
      for _, z in ipairs(nthroots(w.z, k, st)) do L[#L + 1] = { z = z, m = w.m } end
    end
    return L
  end
  if n == 2 then
    local a, b, c = P[3], P[2], P[1]
    local D = G.sub(G.mul(b, b), G.mul(new(4), G.mul(a, c)))
    local h = G.div(new(1), G.mul(new(2), a))
    if G.iszero(D) then return { { z = G.neg(G.mul(b, h)), m = 2 } } end
    local s = csqrt(D)
    return { { z = G.mul(G.add(G.neg(b), s), h), m = 1 }, { z = G.mul(G.sub(G.neg(b), s), h), m = 1 } }
  end
  local p, F, Z = deflate(P)
  if p then return merge(solve(F, st), solve(p, st)) end
  return Z or numeric(P)
end
-- nummeriert: q.from, q.to; Reihenfolge: reelle zuerst, dann konjugierte Paare
function T.solve(P, st)
  local L = solve(P, st)
  local binomial = #P > 2
  for i = 2, #P - 1 do binomial = binomial and G.iszero(P[i]) end
  if not (binomial and not G.iszero(P[1])) or #P == 3 then
    for _, q in ipairs(L) do q.x, q.y = G.xy(q.z) if abs(q.y) < 1e-12 then q.y = 0 end end
    table.sort(L, function(a, b)
      if (a.y == 0) ~= (b.y == 0) then return a.y == 0 end
      if abs(a.x - b.x) > 1e-9 then return a.x < b.x end
      if abs(abs(a.y) - abs(b.y)) > 1e-9 then return abs(a.y) < abs(b.y) end
      return a.y > b.y
    end)
    local n = 1
    for _, q in ipairs(L) do q.from, q.to = n, n + q.m - 1 n = n + q.m end
  else for i, q in ipairs(L) do q.from, q.to = i - 1, i - 1 end end
  for _, q in ipairs(L) do q.z.dec = P.dec end
  return L, binomial
end
local function rootname(V, q)
  local n = q.m and q.m > 1 and (q.m == 2 and q.from .. "," .. q.to or q.from .. "\\text{--}" .. q.to) or tostring(q.from)
  return V .. "_{" .. n .. "}"
end

------------------------------------------------------------------------
-- Formeln
------------------------------------------------------------------------
local function bracket(s) return s:find("\\frac") and "\\left(" .. s .. "\\right)" or "(" .. s .. ")" end
local function sum(s) return s:sub(2):find("[%+%-]") ~= nil and not s:find("^%-?\\frac%b{}%b{}$") end
local function factor(s) return (s:sub(1, 1) == "-" or sum(s)) and bracket(s) or s end
local function square(s) return (s:find("^[%d%.{},]+$") and s or bracket(s)) .. "^2" end
local function plus(s) return (s:sub(1, 1) == "-" and "" or "+") .. s end
local function polytex(P, V, st)
  local s = ""
  for i = #P, 1, -1 do
    local c = P[i]
    if not G.iszero(c) then
      local k = i - 1
      local v = k == 0 and "" or k == 1 and V or V .. "^{" .. k .. "}"
      local t = G.tex(c, st)
      if k > 0 then
        if sum(t) then t = bracket(t) .. "\\," .. v
        elseif t == "1" or t == "-1" then t = t:sub(1, -2) .. v
        else t = t .. (t:find("[}i]$") and "\\," or "") .. v end
      elseif sum(t) and s ~= "" and t:sub(1, 1) == "-" then t = bracket(t) end
      s = s .. (s == "" and "" or plus(""):sub(1, 0) .. (t:sub(1, 1) == "-" and "" or "+")) .. t
    end
  end
  return s == "" and "0" or s
end

------------------------------------------------------------------------
-- Bilder
------------------------------------------------------------------------
local shared = T.planekeys .. ";label;form;pos;dist;blank;pointers"
-- Beschriftung an einem Punkt auf einer Achse: schraeg daneben
local function aside(w)
  w = w % 360
  if abs(w) < 1 or abs(w - 360) < 1 or abs(w - 90) < 1 then return 45 end
  if abs(w - 180) < 1 then return 135 end
  if abs(w - 270) < 1 then return -45 end
  return w
end
-- eine Loesung als Punkt oder Zeiger; a: stage, k, name, keys, coord, dir
local function mark(S, z, a)
  local C, o = S.C, S.C.o
  local e = at(S, pt(z))
  local color = "cplx series " .. a.k
  o:stage(a.stage)
  if a.pointer and not G.iszero(z) then o:line("cplx pointer," .. color, { 0, 0 }, e) end
  if not a.pointer or G.iszero(z) then o:node("cplx point," .. color, e, "") end
  local v, ok = T.form(z, C.st, S.m.form)
  local s = S.m.label
  if s == nil then s = true end
  s = T.caption(s, a.name, v, ok)
  if s and not a.nolabel then
    local x, y = G.xy(z)
    T.placed(C, "cplx label," .. color, e, S.place(s, table.unpack(a.keys)), a.dir or G.iszero(z) and 135 or aside(math.deg(math.atan(y, x))), 0.12, s)
  end
  if a.coord then o:coordinate(C.name .. "-" .. a.coord, e) end
end
local function scene(C, m, pts)
  T.plane(C, m, pts)
  return { C = C, m = m, place = T.places(m), u = C.V.u }
end
local function count(v, cmd, lo, hi)
  local n = R.num(v)
  if not n or n ~= floor(n) or n < lo or n > hi then warn("\\" .. cmd .. ": ganze Zahl von " .. lo .. " bis " .. hi .. " erwartet, nicht " .. tostring(v)) return nil end
  return math.tointeger(n)
end

T.known.cplxPowers = shared .. ";from;spiral;triangles"
T.cmd.cplxPowers = function(_, m, C, a)
  local z, n = T.number(a[1], C.names), count(a[2], "cplxPowers", 1, 60)
  local k0 = m.from and count(m.from, "cplxPowers", -60, 59) or 0
  if z and G.iszero(z) then warn("\\cplxPowers: Potenzen von 0 haben kein Bild") z = nil end
  if not z or not n or k0 >= n then T.plane(C, m) return end
  local L, pts = {}, {}
  for k = k0, n do
    L[#L + 1] = G.pow(z, k)
    L[#L].dec = z.dec
    pts[#pts + 1] = pt(L[#L])
  end
  local S = scene(C, m, pts)
  local o, name = C.o, z.name and T.nametex(z.name)
  local r, w = G.polar(z)
  r, w = value(r), rad(value(w))
  local g, tri = math.log(r), K.bool(m.triangles, false)
  for i, p in ipairs(L) do
    local k = k0 + i - 1
    if i > 1 and tri then
      o:stage(i)
      o:poly("cplx triangle,cplx series " .. (i % 2 == 0 and 2 or 3), { { 0, 0 }, at(S, pts[i - 1]), at(S, pts[i]) }, true)
    end
    if i > 1 and K.bool(m.spiral, not tri) then
      o:stage(i)
      local function P(t) local q = r ^ t * S.u return q * cos(w * t), q * sin(w * t) end
      o:param("cplx spiral", P, function(t) local x, y = P(t) return g * x - w * y, g * y + w * x end, k - 1, k, max(2, math.ceil(abs(w) / 0.6)))
    end
    mark(S, p, { stage = i, k = 1, pointer = K.bool(m.pointers, true), name = name and (k == 1 and name or name .. "^{" .. k .. "}"),
      keys = { tostring(k), (z.name or "z") .. "^" .. k }, coord = k })
  end
  hide(S, 1)
end

-- Loesungen von z^n = a auf ihrem Kreis
local function circleroots(m, C, a, n, symbol, unit)
  local L, s, w = nthroots(a, n, C.st)
  local r = value(s)
  local pts = { { r, r }, { -r, -r } }
  if K.bool(m.radicand, false) then pts[3] = pt(a) end
  local S = scene(C, m, pts)
  local o, q = C.o, r * S.u
  o:stage(1)
  o:param("cplx root circle", function(t) return q * cos(t), q * sin(t) end, function(t) return -q * sin(t), q * cos(t) end, 0, 2 * math.pi, 12)
  if pts[3] then
    mark(S, a, { stage = 1, k = 3, pointer = K.bool(m.pointers, true), name = a.name and T.nametex(a.name), keys = { "radicand" }, coord = "radicand" })
  end
  if K.bool(m.polygon, n > 2) and n > 1 then
    local P = {}
    for i, z in ipairs(L) do P[i] = at(S, pt(z)) end
    o:stage(4)
    o:poly("cplx polygon", P, n > 2)
  end
  if m.star then                                               -- jede k-te Ecke verbinden
    local k = count(m.star, "cplxUnitRoots", 1, n)
    if k then
      local P, i = {}, 0
      repeat P[#P + 1] = at(S, pt(L[i + 1])) i = (i + k) % n until i == 0
      o:stage(5)
      o:poly("cplx star", P, #P > 2)
    end
  end
  local prim = K.bool(m.primitive, false)
  local pointer = K.bool(m.pointers, n <= 12)
  local seen = {}
  for i, z in ipairs(L) do
    local k = i - 1
    seen[i] = prim and Q.gcd(k, n) ~= 1 and 6 or prim and 2 or 1
    mark(S, z, { stage = i == 1 and 2 or 3, k = seen[i], pointer = pointer, name = symbol .. "_{" .. k .. "}", keys = { tostring(k) }, coord = k })
  end
  if m.angle and m.angle ~= "false" then
    local R1 = min(0.75, 0.45 * q)
    local function text(x, name) local t, e = G.angletex(x, C.st) return T.caption(m.angle, name, t, e) end
    local first = G.rdiv(w, G.real(n))
    local f = value(first)
    if abs(f) > 0.01 then
      o:stage(2)
      arc(S, 0, f, R1, 2, "phi", text(first, "\\frac{\\varphi}{" .. n .. "}"))
    end
    if n > 1 then
      local d = G.real(Q.new(360, n))
      o:stage(3)
      arc(S, f, f + 360 / n, abs(f) > 0.01 and min(R1 + 0.35, 0.75 * q) or R1, 3, "step",
        text(d, C.st.unit == "rad" and "\\frac{2\\pi}{" .. n .. "}" or "\\frac{360^\\circ}{" .. n .. "}"))
    end
  end
  hide(S, 1)
end
T.known.cplxUnitRoots = shared .. ";polygon;star;primitive;angle;symbol"
T.cmd.cplxUnitRoots = function(_, m, C, a)
  local n = count(a[1], "cplxUnitRoots", 1, 60)
  if not n then T.plane(C, m) return end
  circleroots(m, C, new(1), n, m.symbol and K.stripbraces(m.symbol) or "\\zeta", true)
end
T.known.cplxRoots = shared .. ";polygon;angle;symbol;radicand"
T.cmd.cplxRoots = function(_, m, C, a)
  local z, n = T.number(a[1], C.names), count(a[2], "cplxRoots", 1, 60)
  if z and G.iszero(z) then warn("\\cplxRoots: 0 hat nur die Wurzel 0") z = nil end
  if not z or not n then T.plane(C, m) return end
  circleroots(m, C, z, n, m.symbol and K.stripbraces(m.symbol) or "z")
end

local function variable(m) return m.variable and K.trim(K.stripbraces(m.variable)) or "z" end
local function degree(P, cmd, lo, hi)
  if not P then return false end
  local n = #P - 1
  if n < lo or n > hi then
    warn("\\" .. cmd .. ": Grad " .. (lo == hi and lo or lo .. " bis " .. hi) .. " erwartet, nicht " .. n)
    return false
  end
  return true
end

T.known.cplxQuadratic = shared .. ";variable;parabola;construction"
T.cmd.cplxQuadratic = function(_, m, C, a)
  local V = variable(m)
  local P = T.polynomial(a[1], C.names, V)
  if not degree(P, "cplxQuadratic", 2, 2) then T.plane(C, m) return end
  local L = T.solve(P, C.st)
  local pts = { { 0, 0 } }
  for _, q in ipairs(L) do pts[#pts + 1] = pt(q.z) end
  local real, show = allreal(P), K.bool(m.parabola, true)
  if show and not real then
    if m.parabola then warn("\\cplxQuadratic: eine Parabel gibt es nur bei reellen Koeffizienten") end
    show = false
  end
  local A, p, top, h, twisted
  if show then
    A = value(P[3].re)
    p = -value(P[2].re) / (2 * A)
    top = value(P[1].re) - A * p * p                             -- Scheitel (p, top)
    twisted = top / A > 1e-12                                    -- keine reellen Nullstellen
    h = sqrt(abs(top / A))
    local x = twisted and h or max(h, 1)
    pts[#pts + 1] = { p + x, 0 }
    pts[#pts + 1] = { p - x, 0 }
    -- ein Stueck ueber den Scheitel hinaus
    pts[#pts + 1] = { p, twisted and top * 1.5 or top }
    if not twisted then pts[#pts + 1] = { p, (A > 0 and 1 or -1) * max(1, 0.5 * abs(top)) } end
  end
  local S = scene(C, m, pts)
  local o, v, u = C.o, C.V, S.u
  if show then
    local function curve(style, b)
      local far = (b > 0 and v.y2 or v.y1) - top
      if far / b <= 0 then return end
      local d = sqrt(far / b)
      local x1, x2 = max(v.x1, p - d), min(v.x2, p + d)
      if x2 > x1 then
        o:param(style, function(x) return x * u, (top + b * (x - p) ^ 2) * u end, function(x) return u, 2 * b * (x - p) * u end, x1, x2, 8)
      end
    end
    o:stage(1)
    curve("cplx parabola", A)
    if twisted and K.bool(m.construction, true) then
      o:stage(2)
      curve("cplx mirrored parabola", -A)
      for i, s in ipairs { 1, -1 } do
        local X = (p + s * h) * u
        o:stage(2)
        o:node("cplx mirrored point", { X, 0 }, "")
        o:stage(3)
        o:param("cplx turn", function(t) return p * u + h * u * cos(t), h * u * sin(t) end, function(t) return -h * u * sin(t), h * u * cos(t) end,
          i == 1 and 0 or math.pi, i == 1 and math.pi / 2 or 1.5 * math.pi, 2)
      end
    end
  end
  for _, q in ipairs(L) do
    local _, y = G.xy(q.z)
    local dir
    if show then dir = y > 1e-12 and (p < 0 and 135 or 45) or y < -1e-12 and (p < 0 and 225 or -45) or A > 0 and 60 or -60 end
    mark(S, q.z, { stage = 4, k = 2, pointer = K.bool(m.pointers, false), name = rootname(V, q), keys = { tostring(q.from) }, coord = q.from, dir = dir })
  end
  hide(S, 1)
end

-- konvexe Huelle
local function hull(P)
  table.sort(P, function(a, b) return a[1] < b[1] or a[1] == b[1] and a[2] < b[2] end)
  local H = {}
  local function half(from, to, by)
    local base = #H
    for i = from, to, by do
      while #H >= base + 2 do
        local a, b, c = H[#H - 1], H[#H], P[i]
        if (b[1] - a[1]) * (c[2] - a[2]) - (b[2] - a[2]) * (c[1] - a[1]) > 1e-9 then break end
        H[#H] = nil
      end
      H[#H + 1] = P[i]
    end
    H[#H] = nil
  end
  half(1, #P, 1)
  half(#P, 1, -1)
  return H
end
T.known.cplxPolynomial = shared .. ";variable;pairs;derivative"
T.cmd.cplxPolynomial = function(_, m, C, a)
  local V = variable(m)
  local P = T.polynomial(a[1], C.names, V)
  if not degree(P, "cplxPolynomial", 1, 40) then T.plane(C, m) return end
  local L = T.solve(P, C.st)
  local pts = { { 0, 0 } }
  for _, q in ipairs(L) do pts[#pts + 1] = pt(q.z) end
  local S = scene(C, m, pts)
  local o = C.o
  if K.bool(m.derivative, false) and #P > 2 then
    local Dp, H = { dec = P.dec }, {}
    for i = 2, #P do Dp[i - 1] = G.mul(P[i], new(i - 1)) end
    for i, q in ipairs(L) do H[i] = at(S, pt(q.z)) end
    if #H > 1 then
      H = hull(H)
      o:stage(2)
      o:poly("cplx hull", H, #H > 2)
    end
    for i, q in ipairs(T.solve(Dp, C.st)) do
      local e = at(S, pt(q.z))
      o:stage(3)
      o:node("cplx critical point", e, "")
      o:coordinate(C.name .. "-critical" .. i, e)
    end
  end
  if K.bool(m.pairs, true) and allreal(P) then
    o:stage(1)
    for _, q in ipairs(L) do
      local x, y = G.xy(q.z)
      if y > 1e-9 then helper(S, { x, y }, { x, -y }) end
    end
  end
  for _, q in ipairs(L) do
    mark(S, q.z, { stage = 1, k = 1, pointer = K.bool(m.pointers, false), name = rootname(V, q), keys = { tostring(q.from) }, coord = q.from })
  end
  hide(S, 0)
end

------------------------------------------------------------------------
-- Rechenweg
------------------------------------------------------------------------
T.textknown.cplxSolve = "variable;method;form;factor;blank;gaps;seed;step;highlight"
T.texts.cplxSolve = function(a, m, C)
  local st, V = C.st, variable(m)
  local P = T.polynomial(a[1], C.names, V)
  if not degree(P, "cplxSolve", 1, 40) then return "?" end
  local n = #P - 1
  local sols, binomial = T.solve(P, st)
  local L, count_ = {}, 0
  local function gap(s) count_ = count_ + 1 return { count_, s } end
  local function line(l, ...) L[#L + 1] = { l, ... } end
  local function tex(z) z.dec = z.dec or P.dec return G.tex(z, st) end
  local method = m.method
  if method ~= nil and not ({ pq = 1, abc = 1, square = 1, polar = 1 })[method] then
    warn("\\cplxSolve: method=" .. tostring(method) .. " gibt es nicht: pq, abc, square oder polar") method = nil
  end
  local form = m.form or "cartesian"
  -- Loesungen hinschreiben; more: Polarform davor
  local function solutions(more)
    for _, q in ipairs(sols) do
      local s, ok = T.form(q.z, st, form)
      local t = { rootname(V, q) }
      if more and form == "cartesian" then
        local p, e = G.polartex(q.z, st)
        t[2], t[3] = T.eq(e) .. p, T.eq(ok and e)
      else t[2] = T.eq(ok) end
      t[#t + 1] = gap(s)
      L[#L + 1] = t
    end
  end
  line(polytex(P, V, st), "=0")
  local lead = P[n + 1]
  local one = near(lead, new(1), 1e-13)

  if (binomial or n == 2 and G.iszero(P[2])) and (n > 2 or method == "polar") and not G.iszero(P[1]) then      -- z^n = a
    local b = G.neg(G.div(P[1], lead))
    b.dec = P.dec
    local bs, bk = tex(b)
    L[1] = { V .. "^{" .. n .. "}", T.eq(bk) .. bs }
    local _, s, w = nthroots(b, n, st)
    if n == 2 then                                              -- Reihenfolge und Nummern wie bei z^n = a
      sols = {}
      for i, z in ipairs((nthroots(b, n, st))) do sols[i] = { z = z, m = 1, from = i - 1 } end
    end
    local r = G.polar(b)
    local rs, re = G.rtex(r, st, P.dec)
    local ws, we = G.angletex(w, st)
    line("\\left|" .. V .. "^{" .. n .. "}\\right|", T.eq(re), gap(rs))
    line("\\arg(" .. V .. "^{" .. n .. "})", T.eq(we), gap(ws))
    local ss, se = G.rtex(s, st, P.dec)
    line("|" .. V .. "|", n == 2 and ss == "\\sqrt{" .. rs .. "}" and "" or T.eq(re) .. (n == 2 and "\\sqrt{" or "\\sqrt[" .. n .. "]{") .. rs .. "}", T.eq(se), gap(ss))
    local turn = st.unit == "rad" and "2\\pi" or "360^\\circ"
    local f, fe = G.angletex(G.rdiv(w, G.real(n)), st)
    local d, de = G.angletex(G.real(Q.new(360, n)), st)
    if n == 1 then d = turn end
    line("\\arg(" .. V .. "_k)", T.eq(we) .. "\\frac{" .. (value(w) == 0 and "" or ws .. "+") .. "k\\cdot " .. turn .. "}{" .. n .. "}", T.eq(fe and de),
      gap((value(w) == 0 and "" or f .. "+") .. "k\\cdot " .. d), "\\quad(k=0," .. (n > 3 and "\\dots," or n == 3 and "1," or "") .. (n - 1) .. ")")
    solutions(true)
  elseif n == 2 then
    if method == "polar" then warn("\\cplxSolve: method=polar passt nur zu Gleichungen der Form z^n = a") method = nil end
    method = method or (G.iszero(P[2]) and "square" or C.lang == "de" and "pq" or "abc")
    local a2, b, c = P[3], P[2], P[1]
    local two = V .. "_{1,2}"
    local double = #sols == 1
    -- Wurzel aus D als Text; reelles D < 0: i davor
    local function root(D)
      local s, ok = tex(csqrt(D))
      return sum(s) and bracket(s) or s, ok
    end
    if method == "abc" then
      local D = G.sub(G.mul(b, b), G.mul(new(4), G.mul(a2, c)))
      local as, bs, cs = tex(a2), tex(b), tex(c)
      local ds, dk = tex(D)
      line("D", "=b^2-4ac=" .. square(bs) .. "-4\\cdot " .. factor(as) .. "\\cdot " .. factor(cs), T.eq(dk), gap(ds))
      local ms = tex(G.neg(b))
      if ms == "0" then ms = "" end
      line(two, "=\\frac{-b\\pm\\sqrt{D}}{2a}=\\frac{" .. ms .. "\\pm\\sqrt{" .. ds .. "}}{2\\cdot " .. factor(as) .. "}")
      if not double then
        local rs, rk = root(D)
        local t = tex(G.mul(new(2), a2))
        if t == "1" then line("", T.eq(rk), gap(ms .. "\\pm " .. rs))
        else line("", T.eq(rk), gap("\\frac{" .. ms .. "\\pm " .. rs .. "}{" .. t .. "}")) end
      end
    else
      local p, q = G.div(b, a2), G.div(c, a2)
      p.dec, q.dec = P.dec, P.dec
      if not one then line(polytex({ q, p, new(1) }, V, st), "=0") end
      local h = G.div(p, new(2))                                  -- p/2
      h.dec = P.dec
      local D = G.sub(G.mul(h, h), q)
      local ds, dk = tex(D)
      local hs, qs = tex(h), tex(q)
      local neg = tex(G.neg(h))
      local flat = G.iszero(h)
      if method == "square" then
        if not flat then
          local sq = tex(G.mul(h, h))
          local mq = tex(G.neg(q))
          line(polytex({ new(0), p, new(1) }, V, st), "=" .. mq)
          line(polytex({ new(0), p, new(1) }, V, st) .. "+" .. square(hs), "=" .. mq .. "+" .. square(hs))
          line("\\left(" .. V .. (sum(hs) and "+" .. bracket(hs) or plus(hs)) .. "\\right)^2", T.eq(dk), gap(ds))
          if sq == "0" then L[#L] = nil end
        else L = { { V .. "^2", T.eq(dk), ds } } end
        if not double then
          local rs, rk = root(D)
          if flat then line(two, T.eq(dk) .. "\\pm\\sqrt{" .. ds .. "}") end
          line(flat and "" or V .. (sum(hs) and "+" .. bracket(hs) or plus(hs)), T.eq(rk) .. "\\pm ", gap(rs))
        end
      else
        line(two, "=-\\frac{p}{2}\\pm\\sqrt{\\left(\\frac{p}{2}\\right)^2-q}")
        if not flat then
          line("", "=" .. neg .. "\\pm\\sqrt{" .. square(hs) .. (sum(qs) and "-" .. bracket(qs) or qs:sub(1, 1) == "-" and "+" .. qs:sub(2) or "-" .. qs) .. "}")
        end
        line("", T.eq(dk) .. (flat and "" or neg) .. "\\pm\\sqrt{", ds, "}")
        if not double then
          local rs, rk = root(D)
          line("", T.eq(rk), gap((flat and "" or neg) .. "\\pm " .. rs))
        end
      end
    end
    solutions(false)
  else
    solutions(false)
  end
  -- Zerlegung
  local kind = m.factor
  if kind and kind ~= "false" then
    if kind ~= true and kind ~= "true" and kind ~= "linear" and kind ~= "real" then warn("\\cplxSolve: factor: linear oder real") kind = "linear" end
    if kind == "real" and not allreal(P) then warn("\\cplxSolve: factor=real gibt es nur bei reellen Koeffizienten") kind = "linear" end
    local s, ok = "", true
    if not one then
      s = tex(lead)
      s = s == "-1" and "-" or sum(s) and bracket(s) or s
    end
    local function put(t, e, k)
      s = s .. (t == V and k == 1 and s == "" and V or t == V and V or "\\left(" .. t .. "\\right)") .. (k > 1 and "^{" .. k .. "}" or "")
      ok = ok and e
    end
    local order = {}                                            -- der Faktor z zuerst
    for _, q in ipairs(sols) do table.insert(order, G.iszero(q.z) and 1 or #order + 1, q) end
    for _, q in ipairs(order) do
      local _, y = G.xy(q.z)
      if kind == "real" and abs(y) > 1e-9 then
        if y > 0 then
          local b, c = G.new(G.rmul(G.real(-2), q.z.re)), new(G.radd(G.rmul(q.z.re, q.z.re), G.rmul(q.z.im, q.z.im)))
          b.dec, c.dec = P.dec, P.dec
          local _, e1 = G.tex(b, st)
          local _, e2 = G.tex(c, st)
          put(polytex({ c, b, new(1) }, V, st), e1 and e2, q.m)
        end
      else
        local t, e = tex(q.z)
        if G.iszero(q.z) then put(V, true, q.m)
        else
          local w = tex(G.neg(q.z))
          put(V .. (sum(t) and "-" .. bracket(t) or plus(w)), e, q.m)
        end
      end
    end
    line(polytex(P, V, st), T.eq(ok), gap(s))
  end
  return T.lines(m, L, count_)
end
end
