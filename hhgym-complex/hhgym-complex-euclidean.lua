-- hhgym-complex-euclidean.lua -- Bibliothek euclidean: euklidische Geometrie mit komplexen Zahlen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Je zwei Befehle: Bild und Rechenweg
--   cplxCheck, cplxCheckSteps           collinear, parallel, perpendicular, concyclic, equilateral, similar
--   cplxConstruct, cplxConstructSteps   foot, reflection, intersection, division, rotation
--   cplxTriangle, cplxTriangleSteps     Umkreismittelpunkt, Schwerpunkt, Hoehenschnittpunkt, Neunpunktekreis
--   cplxInversion, cplxInversionSteps   Punkte, Geraden, Kreise, Vielecke, Gitter
--   cplxTheorem, cplxTheoremProof       Saetze und ihre Beweise
-- Punkte heissen A, B, ..; ihre Zahlen in den Formeln a, b, ..
return function(T)
local K, R, G, Pl, warn = T.K, T.R, T.G, T.Pl, T.warn
local E, X = T.parts, T.geo
local pt, at, hide = E.pt, E.at, E.hide
local abs, min, max, cos, sin, rad, deg, atan, floor, ceil, sqrt = math.abs, math.min, math.max, math.cos, math.sin, math.rad, math.deg, math.atan, math.floor, math.ceil, math.sqrt
local value, new, real = G.rvalue, G.new, G.real
local function fail(s) error({ s }, 0) end

------------------------------------------------------------------------
-- Zahlen und Formeln
------------------------------------------------------------------------
local function size(z) local x, y = G.xy(z) return sqrt(x * x + y * y) end
local function isreal(z) return abs(select(2, G.xy(z))) < 1e-9 * (1 + size(z)) end
local function isimaginary(z) return abs((G.xy(z))) < 1e-9 * (1 + size(z)) end
local function near(a, b) return size(G.sub(a, b)) < 1e-9 * (1 + size(a) + size(b)) end
local function scale(z, r) return G.mul(z, new(r)) end
local function sum(...) local s for _, z in ipairs { ... } do s = s and G.add(s, z) or z end return s end
local function bracket(s) return s:find("\\frac") and "\\left(" .. s .. "\\right)" or "(" .. s .. ")" end
local function M(s) return "\\ensuremath{" .. s .. "}" end
local function up(z) return T.nametex(z.vertex) end
local function low(z) return T.nametex((z.vertex:gsub("^%u", string.lower))) end
-- Zahl als Formel; f: mit Klammern, wo ein Faktor steht;  s: .. wo etwas abgezogen wird
local function tex(z, st) return (G.tex(z, st)) end
local function factor(z, st) local s, r = T.numbertex(z, st) return r < 2 and bracket(s) or s end
local function minus(a, b, st)
  return tex(a, st) .. "-" .. factor(b, st)
end
local function distinct(a, b, what) if near(a, b) then fail(what .. ": zwei Punkte fallen zusammen") end end

-- Rechenweg: Zeilen mit Luecken
local function sheet(C)
  local S = { L = {}, count = 0, C = C, st = C.st }
  function S.gap(s) S.count = S.count + 1 return { S.count, s } end
  function S.row(...) S.L[#S.L + 1] = { ... } end
  -- links = (x-y)/(u-v) = .. = Wert
  function S.ratio(left, x, y, u, v)
    local st = S.st
    local d, e = G.sub(x, y), G.sub(u, v)
    local q = G.div(d, e)
    S.row(left, "=\\frac{" .. minus(x, y, st) .. "}{" .. minus(u, v, st) .. "}=\\frac{" .. tex(d, st) .. "}{" .. tex(e, st) .. "}", T.eq(select(2, G.tex(q, st))), S.gap(tex(q, st)))
    return q
  end
  function S.so(de, en) S.row("", "\\Rightarrow\\quad ", S.gap("\\text{" .. T.say(C, de, en) .. "}")) end
  return S
end
local function finish(S, m) return T.lines(m, S.L, S.count) end

local function points(cmd, src, C, n, letters, kind)
  local Z = X.figure(src, C, letters)
  if not Z then return nil end
  if type(n) == "number" and #Z ~= n or type(n) == "table" and #Z ~= n[1] and #Z ~= n[2] then
    warn("\\" .. cmd .. "{" .. kind .. "}: " .. (type(n) == "table" and n[1] .. " oder " .. n[2] or n) .. " Punkte erwartet, nicht " .. #Z)
    return nil
  end
  return Z
end
local function list(Z, C)
  local L = {}
  for i, z in ipairs(Z) do L[i] = M(up(z)) end
  local last = table.remove(L)
  return #L > 0 and table.concat(L, ", ") .. T.say(C, " und ", " and ") .. last or last
end

------------------------------------------------------------------------
-- Bausteine der Bilder
------------------------------------------------------------------------
local function begin(C, m, pts)
  T.plane(C, m, pts)
  return { C = C, m = m, place = T.places(m), u = C.V.u }
end
local function collect(...)
  local P = { { 0, 0 } }
  for _, L in ipairs { ... } do for _, z in ipairs(L) do P[#P + 1] = z.re and pt(z) or z end end
  return P
end
-- Punkte mit Namen, Beschriftung vom Schwerpunkt aller Punkte weg
local function dots(S, Z, k, around, side)
  local P = {}
  for i, z in ipairs(around or Z) do P[i] = z.re and pt(z) or z end
  local c = X.middle(P)
  for _, z in ipairs(Z) do
    local p = pt(z)
    S.C.o:node("cplx point,cplx series " .. k, at(S, p), "")
    S.C.o:coordinate(S.C.name .. "-" .. z.vertex, at(S, p))
    local v = S.m.label
    if v == nil then v = true end
    local s, ok = T.form(z, S.C.st, S.m.form)
    local n = up(z)
    local t = T.caption(v, n, s, ok)
    if v == "both" then t = "$" .. n .. "(" .. s .. ")$" end
    if t then
      local dx, dy = p[1] - c[1], p[2] - c[2]
      local w = z.side or side or abs(dx) + abs(dy) < 1e-9 and 45 or deg(atan(dy, dx))
      T.placed(S.C, "cplx label,cplx series " .. k, at(S, p), S.place(t, z.vertex), w, 0.12, t)
    end
  end
end
local function vertex(z, name, side) z.vertex, z.side = name, side return z end
local function segment(S, a, b, style) S.C.o:line(style, at(S, a.re and pt(a) or a), at(S, b.re and pt(b) or b)) end
-- Gerade durch zwei Punkte bis zum Rand
local function straight(S, a, b, style)
  local p, q = pt(a), pt(b)
  local l = X.through(S.C.V, p, deg(atan(q[2] - p[2], q[1] - p[1])))
  if l then S.C.o:line(style, at(S, l[1]), at(S, l[#l])) end
end
local function circle(S, c, r, style)
  local A, q = at(S, c.re and pt(c) or c), r * S.u
  S.C.o:param(style, function(t) return A[1] + q * cos(t), A[2] + q * sin(t) end, function(t) return -q * sin(t), q * cos(t) end, 0, 2 * math.pi, 12)
end
local function heading(a, b) local p, q = pt(a), pt(b) return deg(atan(q[2] - p[2], q[1] - p[1])) end
local function rightangle(S, p, u, v)                           -- im Punkt p zwischen den Richtungen u und v (Grad)
  local q, P = 0.2, at(S, pt(p))
  local a, b = rad(u), rad(v)
  S.C.o:poly("cplx right angle", { { P[1] + q * cos(a), P[2] + q * sin(a) }, { P[1] + q * (cos(a) + cos(b)), P[2] + q * (sin(a) + sin(b)) },
    { P[1] + q * cos(b), P[2] + q * sin(b) } })
end
local function arc(S, p, from, sweep, r, k, text, key)
  local A = at(S, pt(p))
  S.C.o:param("cplx angle,-,cplx series " .. k, function(t) return A[1] + r * cos(t), A[2] + r * sin(t) end,
    function(t) return -r * sin(t), r * cos(t) end, rad(from), rad(from + sweep), max(2, ceil(abs(sweep) / 45)))
  if text then
    local h = from + sweep / 2
    T.placed(S.C, "cplx label,cplx series " .. k, { A[1] + r * cos(rad(h)), A[2] + r * sin(rad(h)) }, S.place(text, key), h, 0.06, text)
  end
end
-- Mittelpunkt des Umkreises, genau
local function circumcenter(a, b, c)
  local function sq(z) return G.mul(z, G.conj(z)) end
  local top = sum(G.mul(sq(a), G.sub(b, c)), G.mul(sq(b), G.sub(c, a)), G.mul(sq(c), G.sub(a, b)))
  local bottom = sum(G.mul(G.conj(a), G.sub(b, c)), G.mul(G.conj(b), G.sub(c, a)), G.mul(G.conj(c), G.sub(a, b)))
  if size(bottom) < 1e-9 * (1 + size(a) + size(b) + size(c)) ^ 2 then return nil end
  return G.div(top, bottom)
end
local function counterclockwise(a, b, c) return select(2, G.xy(G.mul(G.conj(G.sub(b, a)), G.sub(c, a)))) >= 0 end
local function rounded(S, x) return (G.rtex({ x = x }, S.C.st, true)) end

local base = T.planekeys .. ";label;form;blank;pos;dist"

------------------------------------------------------------------------
-- Lage pruefen
------------------------------------------------------------------------
local omega = { new(real(-0.5), G.rdiv(G.rsqrt(real(3)), real(2))) }
omega[1] = new(G.rdiv(real(-1), real(2)), G.rdiv(G.rsqrt(real(3)), real(2)))
omega[2] = G.conj(omega[1])
local checks = {
  collinear = { 3, function(Z)
    distinct(Z[1], Z[2], "collinear")
    return isreal(G.div(G.sub(Z[3], Z[1]), G.sub(Z[2], Z[1])))
  end },
  parallel = { 4, function(Z)
    distinct(Z[1], Z[2], "parallel") distinct(Z[3], Z[4], "parallel")
    return isreal(G.div(G.sub(Z[4], Z[3]), G.sub(Z[2], Z[1])))
  end },
  perpendicular = { { 3, 4 }, function(Z)
    local c, d = Z[3], Z[4]
    if not d then c, d = Z[1], Z[3] end
    distinct(Z[1], Z[2], "perpendicular") distinct(c, d, "perpendicular")
    return isimaginary(G.div(G.sub(d, c), G.sub(Z[2], Z[1])))
  end },
  concyclic = { 4, function(Z)
    for i = 1, 4 do for j = i + 1, 4 do distinct(Z[i], Z[j], "concyclic") end end
    local a, b, c, d = Z[1], Z[2], Z[3], Z[4]
    return isreal(G.div(G.div(G.sub(a, c), G.sub(b, c)), G.div(G.sub(a, d), G.sub(b, d)))), circumcenter(a, b, c)
  end },
  equilateral = { 3, function(Z)
    distinct(Z[1], Z[2], "equilateral")
    local w = counterclockwise(Z[1], Z[2], Z[3]) and 1 or 2
    local s = sum(Z[1], G.mul(omega[w], Z[2]), G.mul(omega[3 - w], Z[3]))
    return size(s) < 1e-9 * (1 + size(Z[1]) + size(Z[2])), s, w
  end },
  similar = { 6, function(Z)
    distinct(Z[1], Z[2], "similar") distinct(Z[4], Z[5], "similar")
    local p = G.div(G.sub(Z[3], Z[1]), G.sub(Z[2], Z[1]))
    local q = G.div(G.sub(Z[6], Z[4]), G.sub(Z[5], Z[4]))
    local same, flipped = near(p, q), near(p, G.conj(q))
    return same or flipped, same
  end },
}
local function prepare(cmd, src, C, table_, letters)
  local kind = K.trim(src[1])
  local c = table_[kind]
  if not c then
    local L = {}
    for k in pairs(table_) do L[#L + 1] = k end
    table.sort(L)
    warn("\\" .. cmd .. ": '" .. kind .. "' gibt es nicht: " .. table.concat(L, ", "))
    return nil
  end
  local Z = points(cmd, src[2], C, c[1], letters[kind] or letters[1], kind)
  if not Z then return nil end
  return kind, Z, c
end
local letters = { "ABCDEF" }

T.textknown.cplxCheckSteps = "blank;gaps;seed;step;highlight"
T.texts.cplxCheckSteps = function(a, m, C)
  local kind, Z, c = prepare("cplxCheckSteps", a, C, checks, letters)
  if not kind then return "?" end
  local r = X.guarded("cplxCheckSteps", function() return { c[2](Z) } end)
  if not r then return "?" end
  local yes, st, S = r[1], C.st, sheet(C)
  local n = {}
  for i, z in ipairs(Z) do n[i] = low(z) end
  local function line(i, j) return M(up(Z[i]) .. up(Z[j])) end
  if kind == "collinear" then
    S.ratio("\\frac{" .. n[3] .. "-" .. n[1] .. "}{" .. n[2] .. "-" .. n[1] .. "}", Z[3], Z[1], Z[2], Z[1])
    if yes then S.so("reell, also liegen " .. list(Z, C) .. " auf einer Geraden", "real, so " .. list(Z, C) .. " lie on a line")
    else S.so("nicht reell, also liegen " .. list(Z, C) .. " nicht auf einer Geraden", "not real, so " .. list(Z, C) .. " do not lie on a line") end
  elseif kind == "parallel" or kind == "perpendicular" then
    local i, j = 3, 4
    if #Z == 3 then i, j = 1, 3 end
    S.ratio("\\frac{" .. n[j] .. "-" .. n[i] .. "}{" .. n[2] .. "-" .. n[1] .. "}", Z[j], Z[i], Z[2], Z[1])
    local g, h = line(1, 2), line(i, j)
    if kind == "parallel" then
      if yes then S.so("reell, also sind " .. g .. " und " .. h .. " parallel", "real, so " .. g .. " and " .. h .. " are parallel")
      else S.so("nicht reell, also sind " .. g .. " und " .. h .. " nicht parallel", "not real, so " .. g .. " and " .. h .. " are not parallel") end
    elseif yes then S.so("rein imaginär, also ist " .. g .. " senkrecht zu " .. h, "purely imaginary, so " .. g .. " is perpendicular to " .. h)
    else S.so("nicht rein imaginär, also ist " .. g .. " nicht senkrecht zu " .. h, "not purely imaginary, so " .. g .. " is not perpendicular to " .. h) end
  elseif kind == "concyclic" then
    local p = S.ratio("\\frac{" .. n[1] .. "-" .. n[3] .. "}{" .. n[2] .. "-" .. n[3] .. "}", Z[1], Z[3], Z[2], Z[3])
    local q = S.ratio("\\frac{" .. n[1] .. "-" .. n[4] .. "}{" .. n[2] .. "-" .. n[4] .. "}", Z[1], Z[4], Z[2], Z[4])
    local d = G.div(p, q)
    S.row(T.say(C, "\\text{Doppelverhältnis}", "\\text{cross-ratio}"), "=\\frac{" .. n[1] .. "-" .. n[3] .. "}{" .. n[2] .. "-" .. n[3] .. "}:\\frac{" .. n[1] .. "-" .. n[4] .. "}{" .. n[2] .. "-" .. n[4] .. "}",
      T.eq(select(2, G.tex(d, st))), S.gap(tex(d, st)))
    if yes and r[2] then S.so("reell, also liegen " .. list(Z, C) .. " auf einem Kreis", "real, so " .. list(Z, C) .. " lie on a circle")
    elseif yes then S.so("reell, und " .. list(Z, C) .. " liegen auf einer Geraden", "real, and " .. list(Z, C) .. " lie on a line")
    else S.so("nicht reell, also liegen " .. list(Z, C) .. " nicht auf einem Kreis", "not real, so " .. list(Z, C) .. " do not lie on a circle") end
  elseif kind == "equilateral" then
    local w = r[3]
    S.row("\\omega", "=\\cos120^\\circ+\\cplxi\\sin120^\\circ=" .. tex(omega[1], st))
    local left = w == 1 and n[1] .. "+\\omega " .. n[2] .. "+\\omega^2" .. n[3] or n[1] .. "+\\omega^2" .. n[2] .. "+\\omega " .. n[3]
    local s, ok = G.tex(r[2], st)
    S.row(left, "=" .. tex(Z[1], st) .. "+" .. factor(omega[w], st) .. "\\cdot " .. factor(Z[2], st) .. "+" .. factor(omega[3 - w], st) .. "\\cdot " .. factor(Z[3], st))
    S.row("", T.eq(ok), S.gap(yes and "0" or s))
    local t = M(up(Z[1]) .. up(Z[2]) .. up(Z[3]))
    if yes then S.so("null, also ist " .. t .. " gleichseitig", "zero, so " .. t .. " is equilateral")
    else S.so("nicht null, also ist " .. t .. " nicht gleichseitig", "not zero, so " .. t .. " is not equilateral") end
  else
    S.ratio("\\frac{" .. n[3] .. "-" .. n[1] .. "}{" .. n[2] .. "-" .. n[1] .. "}", Z[3], Z[1], Z[2], Z[1])
    S.ratio("\\frac{" .. n[6] .. "-" .. n[4] .. "}{" .. n[5] .. "-" .. n[4] .. "}", Z[6], Z[4], Z[5], Z[4])
    if yes and r[2] then S.so("gleich, also sind die Dreiecke gleichsinnig ähnlich", "equal, so the triangles are directly similar")
    elseif yes then S.so("konjugiert, also sind die Dreiecke gegensinnig ähnlich", "conjugate, so the triangles are oppositely similar")
    else S.so("weder gleich noch konjugiert, also nicht ähnlich (in dieser Reihenfolge der Ecken)", "neither equal nor conjugate, so not similar (in this order of the vertices)") end
  end
  return finish(S, m)
end

T.known.cplxCheck = base
T.cmd.cplxCheck = function(_, m, C, a)
  local kind, Z, c = prepare("cplxCheck", a, C, checks, letters)
  local r = kind and X.guarded("cplxCheck", function() return { c[2](Z) } end)
  if not r then T.plane(C, m) return end
  local yes = r[1]
  local extra = {}
  if kind == "concyclic" and r[2] then
    local p, q = pt(r[2]), size(G.sub(Z[1], r[2]))
    extra = { { p[1] - q, p[2] - q }, { p[1] + q, p[2] + q } }
  end
  local S = begin(C, m, collect(Z, extra))
  local o = C.o
  local col = "cplx series " .. (yes and 3 or 2)
  o:stage(2)
  if kind == "collinear" then straight(S, Z[1], Z[2], "cplx straight line," .. col)
  elseif kind == "parallel" or kind == "perpendicular" then
    local c1, d1 = Z[3], Z[4]
    if not d1 then c1, d1 = Z[1], Z[3] end
    straight(S, Z[1], Z[2], "cplx straight line,cplx series 1")
    straight(S, c1, d1, "cplx straight line," .. col)
    if kind == "perpendicular" and yes then
      local d, e = G.sub(Z[2], Z[1]), G.sub(d1, c1)
      local t = G.rdiv(G.div(G.sub(c1, Z[1]), e).im, G.div(d, e).im)
      local p = G.add(Z[1], scale(d, t))
      o:stage(3)
      rightangle(S, p, heading(Z[1], Z[2]), heading(c1, d1))
    end
  elseif kind == "concyclic" then
    if r[2] then circle(S, r[2], size(G.sub(Z[1], r[2])), "cplx straight line," .. col)
    else straight(S, Z[1], Z[2], "cplx straight line," .. col) end
  elseif kind == "equilateral" then
    local Q = {}
    for i, z in ipairs(Z) do Q[i] = at(S, pt(z)) end
    o:stage(1)
    o:poly("cplx figure,cplx series 1", Q, true)
    o:stage(2)
    for i = 1, 3 do                                             -- Seitenlaengen
      local u, v = Z[i], Z[i % 3 + 1]
      local d = G.sub(v, u)
      local s, ok = G.rtex((G.polar(d)), C.st)
      local n = X.middle { pt(Z[1]), pt(Z[2]), pt(Z[3]) }
      local p, q = pt(u), pt(v)
      local side = Pl.side(deg(atan((p[2] + q[2]) / 2 - n[2], (p[1] + q[1]) / 2 - n[1])))
      T.along(C, "cplx label," .. col, Q[i], Q[i % 3 + 1], S.place("$" .. s .. "$", "side" .. i), side, 0.1, "$" .. s .. "$")
    end
  elseif kind == "similar" then
    for t = 0, 1 do
      local Q = {}
      for i = 1, 3 do Q[i] = at(S, pt(Z[3 * t + i])) end
      o:stage(1)
      o:poly("cplx figure,cplx series " .. (t == 0 and 1 or yes and 3 or 2), Q, true)
    end
  end
  o:stage(1)
  if kind == "similar" then
    local U, W = { Z[1], Z[2], Z[3] }, { Z[4], Z[5], Z[6] }
    dots(S, U, 1) dots(S, W, yes and 3 or 2)
  elseif kind == "collinear" then
    local w = heading(Z[1], Z[2])
    dots(S, Z, 1, nil, w + 90)
  elseif kind == "concyclic" and r[2] then dots(S, Z, 1, { r[2] })
  elseif kind == "concyclic" and yes then dots(S, Z, 1, nil, heading(Z[1], Z[2]) + 90)
  else dots(S, Z, 1) end
  hide(S, 1)
end

------------------------------------------------------------------------
-- Punkte berechnen
------------------------------------------------------------------------
local function ratio_(m)
  local s = tostring(m.ratio or "1:1")
  local a, b = s:match("^%s*([^:]+):([^:]+)$")
  local p, q = G.parse(a or "", {}), G.parse(b or "", {})
  if not p or not q or not isreal(p) or not isreal(q) or near(G.add(p, q), new(0)) then fail("ratio=2:1 erwartet, nicht " .. s) end
  return p, q
end
local function turnangle(m)
  local s = tostring(m.angle or "90")
  local z = G.parse(s, {})
  if s:find("pi") or s:find("π") or s:find("°") then
    z = G.parse("cis(" .. s .. ")", {})
    if z then return select(2, G.polar(z)) or real(0) end
  end
  if not z or not isreal(z) then fail("angle=60 erwartet, nicht " .. s) end
  return z.re
end
local function meet(a, b, c, d)
  local e = G.sub(d, c)
  local q, p = G.div(G.sub(c, a), e), G.div(G.sub(b, a), e)
  if isreal(p) then fail("die Geraden sind parallel") end
  local t = G.rdiv(q.im, p.im)
  return G.add(a, scale(G.sub(b, a), t)), t, q, p
end
local builds = {
  foot = { 3, function(Z)
    distinct(Z[2], Z[3], "foot")
    local q = G.div(G.sub(Z[1], Z[2]), G.sub(Z[3], Z[2]))
    return G.add(Z[2], scale(G.sub(Z[3], Z[2]), q.re)), "F"
  end },
  reflection = { 3, function(Z)
    distinct(Z[2], Z[3], "reflection")
    local q = G.div(G.sub(Z[1], Z[2]), G.sub(Z[3], Z[2]))
    return G.add(Z[2], G.mul(G.conj(q), G.sub(Z[3], Z[2]))), Z[1].vertex .. "'"
  end },
  intersection = { 4, function(Z)
    distinct(Z[1], Z[2], "intersection") distinct(Z[3], Z[4], "intersection")
    return meet(Z[1], Z[2], Z[3], Z[4]), "S"
  end },
  division = { 2, function(Z, m)
    local p, q = ratio_(m)
    return G.div(G.add(G.mul(q, Z[1]), G.mul(p, Z[2])), G.add(p, q)), m.ratio and "T" or "M"
  end },
  rotation = { 2, function(Z, m)
    distinct(Z[1], Z[2], "rotation")
    return G.add(Z[2], G.mul(G.sub(Z[1], Z[2]), new((function(w) return G.cosd(w), G.sind(w) end)(turnangle(m))))), Z[1].vertex .. "'"
  end },
}
local bletters = { "ABCDEF", foot = "PAB", reflection = "PAB", rotation = "PA" }

T.textknown.cplxConstructSteps = "ratio;angle;blank;gaps;seed;step;highlight"
T.texts.cplxConstructSteps = function(a, m, C)
  local kind, Z, c = prepare("cplxConstructSteps", a, C, builds, bletters)
  local res, name = nil, nil
  if kind then res, name = X.guarded("cplxConstructSteps", function() return c[2](Z, m) end) end
  if not res then return "?" end
  if kind == "intersection" then name = "S" end
  local st, S, n = C.st, sheet(C), {}
  for i, z in ipairs(Z) do n[i] = low(z) end
  local f = T.nametex((name:gsub("^%u", string.lower)))
  local v, ok = G.tex(res, st)
  if kind == "foot" or kind == "reflection" then
    local q = S.ratio("q=\\frac{" .. n[1] .. "-" .. n[2] .. "}{" .. n[3] .. "-" .. n[2] .. "}", Z[1], Z[2], Z[3], Z[2])
    local h = kind == "foot" and new(q.re) or G.conj(q)
    S.row(f, "=" .. n[2] .. "+" .. (kind == "foot" and "\\operatorname{Re}(q)" or "\\overline{q}") .. "\\cdot(" .. n[3] .. "-" .. n[2] .. ")")
    S.row("", "=" .. tex(Z[2], st) .. "+" .. factor(h, st) .. "\\cdot " .. factor(G.sub(Z[3], Z[2]), st))
  elseif kind == "intersection" then
    local _, t, q, p = meet(Z[1], Z[2], Z[3], Z[4])
    S.ratio("p=\\frac{" .. n[2] .. "-" .. n[1] .. "}{" .. n[4] .. "-" .. n[3] .. "}", Z[2], Z[1], Z[4], Z[3])
    S.ratio("q=\\frac{" .. n[3] .. "-" .. n[1] .. "}{" .. n[4] .. "-" .. n[3] .. "}", Z[3], Z[1], Z[4], Z[3])
    local ts, e = G.rtex(t, st)
    S.row("t", "=\\frac{\\operatorname{Im}(q)}{\\operatorname{Im}(p)}", T.eq(e), S.gap(ts))
    S.row(f, "=" .. n[1] .. "+t\\cdot(" .. n[2] .. "-" .. n[1] .. ")=" .. tex(Z[1], st) .. "+" .. factor(new(t), st) .. "\\cdot " .. factor(G.sub(Z[2], Z[1]), st))
  elseif kind == "division" then
    local p, q = ratio_(m)
    local function mult(k, s) return tex(k, st) == "1" and s or factor(k, st) .. "\\cdot " .. s end
    S.row(f, "=\\frac{" .. (mult(q, n[1])) .. "+" .. mult(p, n[2]) .. "}{" .. tex(G.add(p, q), st) .. "}=\\frac{" .. mult(q, tex(q, st) == "1" and tex(Z[1], st) or factor(Z[1], st)) .. "+" .. mult(p, factor(Z[2], st)) .. "}{" .. tex(G.add(p, q), st) .. "}")
  else
    local w = turnangle(m)
    local raw = setmetatable({ raw = true }, { __index = st })
    local ws = G.angletex(w, raw)
    local d = G.sub(Z[1], Z[2])
    S.row(f, "=" .. n[2] .. "+(" .. n[1] .. "-" .. n[2] .. ")\\cdot(\\cos " .. bracket(ws):gsub("^%((%d[^%-]*)%)$", "%1") .. "+\\cplxi\\sin " .. bracket(ws):gsub("^%((%d[^%-]*)%)$", "%1") .. ")")
    S.row("", "=" .. tex(Z[2], st) .. "+" .. factor(d, st) .. "\\cdot " .. factor(new(G.cosd(w), G.sind(w)), st))
  end
  S.row("", T.eq(ok), S.gap(v))
  return finish(S, m)
end

T.known.cplxConstruct = base .. ";ratio;angle"
T.cmd.cplxConstruct = function(_, m, C, a)
  local kind, Z, c = prepare("cplxConstruct", a, C, builds, bletters)
  local res, name
  if kind then res, name = X.guarded("cplxConstruct", function() return c[2](Z, m) end) end
  if not res then T.plane(C, m) return end
  if kind == "intersection" then name = "S" end
  vertex(res, name)
  local S = begin(C, m, collect(Z, { res }))
  local o = C.o
  o:stage(1)
  if kind == "foot" or kind == "reflection" then
    straight(S, Z[2], Z[3], "cplx straight line,cplx series 1")
    local f = kind == "foot" and res or builds.foot[2](Z)
    o:stage(2)
    if not near(Z[1], f) then
      segment(S, Z[1], res, "cplx auxiliary")
      rightangle(S, f, heading(f, Z[1]), heading(Z[2], Z[3]))
    end
    o:stage(1)
    local w = near(Z[1], f) and 90 or heading(f, Z[1])
    Z[1].side = w
    Z[2].side, Z[3].side = w + 180, w + 180
    res.side = w + 180
  elseif kind == "intersection" then
    straight(S, Z[1], Z[2], "cplx straight line,cplx series 1")
    straight(S, Z[3], Z[4], "cplx straight line,cplx series 2")
    local u, v = heading(Z[1], Z[2]), heading(Z[3], Z[4])
    Z[1].side, Z[2].side, Z[3].side, Z[4].side = u + 90, u + 90, v - 90, v - 90
    local d = (v - u) % 180                                     -- in den groesseren Winkel
    res.side = d > 90 and u + d / 2 or u + d / 2 + 90
  elseif kind == "division" then
    segment(S, Z[1], Z[2], "cplx straight line,cplx series 1")
    local w = heading(Z[1], Z[2]) + 90
    Z[1].side, Z[2].side, res.side = w, w, w
  else
    o:stage(2)
    segment(S, Z[2], Z[1], "cplx auxiliary")
    segment(S, Z[2], res, "cplx auxiliary")
    local w = turnangle(m)
    local s = G.angletex(w, setmetatable({ raw = true }, { __index = C.st }))
    arc(S, Z[2], heading(Z[2], Z[1]), value(w), min(0.9, 0.4 * S.u * size(G.sub(Z[1], Z[2]))), 2, "$" .. s .. "$", "angle")
    Z[2].side = heading(Z[2], Z[1]) + value(w) / 2 + 180
    o:stage(1)
  end
  if kind == "intersection" then
    dots(S, { Z[1], Z[2] }, 1) dots(S, { Z[3], Z[4] }, 2)
  else dots(S, Z, 1, collect(Z, { res })) end
  o:stage(3)
  dots(S, { res }, 3, collect(Z))
  hide(S, 1)
end

------------------------------------------------------------------------
-- Besondere Punkte im Dreieck
------------------------------------------------------------------------
local function centers(cmd, src, C)
  local Z = points(cmd, src, C, 3, "ABC", "")
  if not Z then return nil end
  local u = circumcenter(Z[1], Z[2], Z[3])
  if not u then warn("\\" .. cmd .. ": die Ecken liegen auf einer Geraden") return nil end
  local s = sum(Z[1], Z[2], Z[3])
  local h = G.sub(s, scale(u, real(2)))
  return Z, { u = u, h = h, g = G.div(s, new(3)), n = G.div(G.add(u, h), new(2)), r = G.polar(G.sub(Z[1], u)) }
end
T.textknown.cplxTriangleSteps = "blank;gaps;seed;step;highlight"
T.texts.cplxTriangleSteps = function(arg, m, C)
  local Z, P = centers("cplxTriangleSteps", arg[1], C)
  if not Z then return "?" end
  local st, S = C.st, sheet(C)
  local a, b, c = low(Z[1]), low(Z[2]), low(Z[3])
  local function val(z) local s, ok = G.tex(z, st) return T.eq(ok), S.gap(s) end
  if G.iszero(P.u) then
    local r, e = G.rtex(P.r, st)
    S.row("\\left|" .. a .. "\\right|=\\left|" .. b .. "\\right|=\\left|" .. c .. "\\right|", T.eq(e), S.gap(r))
    S.row("u", "=", S.gap("0"))
  else
    local bar = function(x) return "\\overline{" .. x .. "}" end
    S.row("u", "=\\frac{" .. a .. bar(a) .. "(" .. b .. "-" .. c .. ")+" .. b .. bar(b) .. "(" .. c .. "-" .. a .. ")+" .. c .. bar(c) .. "(" .. a .. "-" .. b .. ")}{" ..
      bar(a) .. "(" .. b .. "-" .. c .. ")+" .. bar(b) .. "(" .. c .. "-" .. a .. ")+" .. bar(c) .. "(" .. a .. "-" .. b .. ")}", val(P.u))
  end
  local abc = tex(Z[1], st) .. "+" .. factor(Z[2], st) .. "+" .. factor(Z[3], st)
  if G.iszero(P.u) then S.row("h", "=" .. a .. "+" .. b .. "+" .. c .. "=" .. abc, val(P.h))
  else S.row("h", "=" .. a .. "+" .. b .. "+" .. c .. "-2u=" .. abc .. "-2\\cdot " .. factor(P.u, st), val(P.h)) end
  S.row("s", "=\\frac{" .. a .. "+" .. b .. "+" .. c .. "}{3}", val(P.g))
  S.row("n", "=\\frac{u+h}{2}", val(P.n))
  if not near(P.h, P.u) then
    local q = G.sub(P.h, P.u)
    S.row("h-u", "=" .. tex(q, st) .. "=3\\cdot " .. factor(G.sub(P.g, P.u), st) .. "=3\\,(s-u)")
    S.so(M("U") .. ", " .. M("S") .. " und " .. M("H") .. " liegen auf einer Geraden, der Eulergeraden",
      M("U") .. ", " .. M("S") .. " and " .. M("H") .. " lie on a line, the Euler line")
  end
  return finish(S, m)
end

T.known.cplxTriangle = base .. ";circumcircle;altitudes;euler line;nine point circle;vectors"
local function drawtriangle(cmd, m, C, src)
  local Z, P = centers(cmd, src, C)
  if not Z then T.plane(C, m) return end
  local nine = K.bool(m["nine point circle"], false)
  local vectors = K.bool(m.vectors, false)
  local altitudes, euler, around = K.bool(m.altitudes, not vectors), K.bool(m["euler line"], not vectors), K.bool(m.circumcircle, true)
  local pts = collect(Z, { P.h })
  local r, u = value(P.r), pt(P.u)
  if around then pts[#pts + 1] = { u[1] - r, u[2] - r }; pts[#pts + 1] = { u[1] + r, u[2] + r } end
  if vectors then pts[#pts + 1] = pt(G.add(P.u, sum(G.sub(Z[1], P.u), G.sub(Z[2], P.u)))) end
  local S = begin(C, m, pts)
  local o = C.o
  local Q, feet = {}, {}
  for i, z in ipairs(Z) do Q[i] = at(S, pt(z)) feet[i] = builds.foot[2] { z, Z[i % 3 + 1], Z[(i + 1) % 3 + 1] } end
  o:stage(1)
  o:poly("cplx figure,cplx series 1", Q, true)
  if around then o:stage(2) circle(S, P.u, r, "cplx circumcircle") end
  if altitudes then
    o:stage(3)
    for i, z in ipairs(Z) do
      local f = feet[i]
      local b, c = Z[i % 3 + 1], Z[(i + 1) % 3 + 1]
      -- Hoehe bis zum Fusspunkt und bis H; Seite verlaengern, wenn der Fusspunkt aussen liegt
      if not near(z, f) then
        segment(S, z, f, "cplx auxiliary")
        if size(G.sub(z, P.h)) > size(G.sub(z, f)) or size(G.sub(f, P.h)) > size(G.sub(z, f)) then segment(S, f, P.h, "cplx auxiliary") end
        rightangle(S, f, heading(f, z), near(f, c) and heading(f, b) or heading(f, c))
      end
      local t = value(G.div(G.sub(f, b), G.sub(c, b)).re)
      if t < -1e-9 then segment(S, b, f, "cplx auxiliary") elseif t > 1 + 1e-9 then segment(S, c, f, "cplx auxiliary") end
    end
  end
  if vectors then                                               -- h - u = (a-u) + (b-u) + (c-u)
    local from = P.u
    for i, z in ipairs(Z) do
      local d = G.sub(z, P.u)
      local k = ({ 1, 2, 4 })[i]
      E.arrow(S, d, { stage = 2 + i, k = k, from = pt(from), nolabel = true })
      if S.m.label ~= "none" then
        local s = "$" .. (G.iszero(P.u) and low(z) or low(z) .. "-u") .. "$"
        T.along(C, "cplx label,cplx series " .. k, at(S, pt(from)), at(S, pt(G.add(from, d))), S.place(s, "vector" .. i), nil, 0.1, s)
      end
      from = G.add(from, d)
    end
    E.arrow(S, G.sub(P.h, P.u), { stage = 6, k = 3, from = pt(P.u), nolabel = true })
  end
  if nine then
    o:stage(7)
    circle(S, P.n, r / 2, "cplx nine point circle")
    for i, z in ipairs(Z) do
      local mid = G.div(G.add(Z[i % 3 + 1], Z[(i + 1) % 3 + 1]), new(2))
      for _, q in ipairs { mid, feet[i], G.div(G.add(z, P.h), new(2)) } do o:node("cplx center,cplx series 3", at(S, pt(q)), "") end
    end
  end
  if euler and not near(P.u, P.h) then
    o:stage(8)
    straight(S, P.u, P.h, "cplx euler line")
  end
  o:stage(1)
  dots(S, Z, 1)
  o:stage(3)
  local w = near(P.u, P.h) and 45 or heading(P.u, P.h) + 90
  local L = { vertex(P.u, "U", w) }
  if not near(P.u, P.h) then
    if euler then L[#L + 1] = vertex(P.g, "S", w) end
    L[#L + 1] = vertex(P.h, "H", w)
    if nine then L[#L + 1] = vertex(P.n, "N", w + 180) end
  end
  for _, z in ipairs(L) do                                      -- H in einer Ecke: nicht doppelt beschriften
    for _, y in ipairs(Z) do if near(z, y) then z.side = w + 180 end end
  end
  dots(S, L, 2)
  hide(S, 1)
end
T.cmd.cplxTriangle = function(_, m, C, a) drawtriangle("cplxTriangle", m, C, a[1]) end

------------------------------------------------------------------------
-- Inversion am Kreis
------------------------------------------------------------------------
local function inversioncircle(cmd, m, C)
  local c = T.number(m.center or "0", C.names)
  local r = T.number(m.radius or "1", C.names)
  if not c or not r then return nil end
  if not isreal(r) or value(r.re) <= 0 then warn("\\" .. cmd .. ": radius muss positiv sein") return nil end
  return c, r.re, G.rmul(r.re, r.re)
end
local function invert(z, c, q) return G.add(c, G.div(new(q), G.conj(G.sub(z, c)))) end
-- "P=2+i, re(z)=2, |z-2|=1" -> Punkte und Gleichungen
local function objects(cmd, src, C, m)
  local P, L = {}, {}
  for _, s in ipairs(K.splittop(K.stripbraces(src))) do
    s = K.trim(s)
    if s ~= "" then
      if s:find("|") or s:find("%f[%a][RrIi][em]%f[%A]") or s:find("%f[%a]abs%f[%A]") then
        local e = X.guarded(cmd, function() return (X.conditions(s, C, m)) end)
        if not e then return nil end
        local k = e[1][1].shape.kind
        if k ~= "circle" and k ~= "line" or e[1][1].rel ~= "=" then warn("\\" .. cmd .. ": '" .. s .. "' ist weder ein Kreis noch eine Gerade") return nil end
        L[#L + 1] = { tex = e[1].tex, s = e[1][1].shape, c = e[1][1] }
      else P[#P + 1] = s end
    end
  end
  if #P > 0 then
    P = X.figure(table.concat(P, ","), C, #P == 1 and "P" or "ABCDEFGH")
    if not P then return nil end
  end
  return P, L
end
-- Kreis oder Gerade als A z zq + B z + Bq zq + D = 0 mit z vom Mittelpunkt aus; genau
local function equation(s, c)
  if s.kind == "circle" then
    local a = G.sub(s.c, c)
    return real(1), G.neg(G.conj(a)), G.rsub(G.radd(G.rmul(a.re, a.re), G.rmul(a.im, a.im)), G.rmul(s.r, s.r))
  end
  local d = G.rsub(s.d, G.radd(G.rmul(s.p, c.re), G.rmul(s.q, c.im)))
  return real(0), new(s.p, G.rneg(s.q)), G.rneg(G.radd(d, d))
end
local function image(s, c, q)                                   -- Bild als Kreis oder Gerade
  local A, B, D = equation(s, c)
  if abs(value(D)) < 1e-9 then                                  -- Gerade  2 Re(B q w) = -A q^2
    local p, t = B.re, G.rneg(B.im)
    local d = G.rneg(G.rdiv(G.rmul(A, q), real(2)))
    return { kind = "line", p = p, q = t, d = G.radd(d, G.radd(G.rmul(p, c.re), G.rmul(t, c.im))) }, A, B, D
  end
  local k = G.rdiv(q, D)
  local r2 = G.rsub(G.radd(G.rmul(B.re, B.re), G.rmul(B.im, B.im)), G.rmul(A, D))
  local r = G.rmul(G.rsqrt(r2), k)
  if value(r) < 0 then r = G.rneg(r) end
  return { kind = "circle", c = G.sub(c, scale(G.conj(B), k)), r = r, sign = 1 }, A, B, D
end

T.textknown.cplxInversionSteps = "center;radius;variable;blank;gaps;seed;step;highlight"
T.texts.cplxInversionSteps = function(a, m, C)
  local c, r, q = inversioncircle("cplxInversionSteps", m, C)
  if not c then return "?" end
  local P, L = objects("cplxInversionSteps", a[1], C, m)
  if not P then return "?" end
  if #P + #L ~= 1 then warn("\\cplxInversionSteps: genau ein Punkt, ein Kreis oder eine Gerade erwartet") return "?" end
  local st, S = C.st, sheet(C)
  local origin = G.iszero(c)
  local rs, qs = G.rtex(r, st), G.rtex(q, st)
  if P[1] then
    local z = P[1]
    if near(z, c) then warn("\\cplxInversionSteps: der Mittelpunkt hat kein Bild") return "?" end
    local n, w = low(z), invert(z, c, q)
    local d, e = G.sub(z, c), G.sub(w, c)
    local bar = G.conj(d)
    S.row(n .. "'", origin and "=\\frac{r^2}{\\overline{" .. n .. "}}" or "=m+\\frac{r^2}{\\overline{" .. n .. "}-\\overline{m}}")
    S.row("", "=" .. (origin and "" or tex(c, st) .. "+") .. "\\frac{" .. qs .. "}{" .. (origin and tex(bar, st) or tex(G.conj(z), st) .. "-" .. factor(G.conj(c), st)) .. "}")
    if not origin then S.row("", "=" .. tex(c, st) .. "+\\frac{" .. qs .. "}{" .. tex(bar, st) .. "}") end
    local s, ok = G.tex(w, st)
    S.row("", T.eq(ok), S.gap(s))
    local x, y = G.polar(d), G.polar(e)
    local xs, ex = G.rtex(x, st)
    local ys, ey = G.rtex(y, st)
    local function f(t) return t:find("[%+%-]") and bracket(t) or t end
    S.row(origin and "\\left|" .. n .. "\\right|\\cdot\\left|" .. n .. "'\\right|" or "\\left|" .. n .. "-m\\right|\\cdot\\left|" .. n .. "'-m\\right|", T.eq(ex and ey) .. f(xs) .. "\\cdot " .. f(ys) .. "=" .. qs .. "=r^2")
    return finish(S, m)
  end
  local s, A, B, D = image(L[1].s, c, q)
  local z, w = origin and "z" or "u", origin and "w" or "v"
  -- Koeffizient mal Ausdruck, mit Vorzeichen
  local function terms(...)
    local out = ""
    for _, t in ipairs { ... } do
      local k, x = t[1], t[2]
      if not G.iszero(k) then
        local e, rank = T.numbertex(k, st)
        local neg = false
        if x == "" then neg = e:sub(1, 1) == "-" e = neg and e:sub(2) or e
        elseif e == "1" then e = "" elseif e == "-1" then e, neg = "", true
        elseif rank < 2 then
          if e:sub(1, 1) == "-" and not e:sub(2):gsub("%b{}", ""):find("[%+%-]") then e, neg = e:sub(2), true else e = bracket(e) end
        end
        out = out .. (neg and "-" or out ~= "" and "+" or "") .. e .. (e ~= "" and x ~= "" and "\\," or "") .. x
      end
    end
    return out
  end
  local zb, wb = "\\overline{" .. z .. "}", "\\overline{" .. w .. "}"
  S.row("", L[1].tex)
  if not origin then S.row(z .. "=z-m:\\quad", "") end
  S.row("", terms({ new(A), z .. zb }, { B, z }, { G.conj(B), zb }, { new(D), "" }), "=0")
  S.row(z .. "=\\frac{r^2}{" .. wb .. "}:\\quad", terms({ new(A), "\\frac{r^4}{" .. w .. wb .. "}" }, { B, "\\frac{r^2}{" .. wb .. "}" }, { G.conj(B), "\\frac{r^2}{" .. w .. "}" }, { new(D), "" }), "=0")
  local Bq = scale(B, q)
  S.row("\\cdot\\," .. w .. wb .. ":\\quad", S.gap(terms({ new(D), w .. wb }, { Bq, w }, { G.conj(Bq), wb }, { new(G.rmul(A, G.rmul(q, q))), "" }) .. "=0"))
  local t = X.words(s, C)
  S.so("Bild: " .. t, "image: " .. t)
  return finish(S, m)
end

T.known.cplxInversion = base .. ";center;radius;variable;polygon;construction;image grid"
T.cmd.cplxInversion = function(_, m, C, a)
  local c, r, q = inversioncircle("cplxInversion", m, C)
  local P, L
  if c then P, L = objects("cplxInversion", a[1], C, m) end
  if not P then T.plane(C, m) return end
  m.center, m.radius = nil, nil
  local W, R0, cp, k = {}, value(r), pt(c), value(q)
  local pts = { { 0, 0 }, { cp[1] - R0, cp[2] - R0 }, { cp[1] + R0, cp[2] + R0 } }
  local Z = {}
  for _, z in ipairs(P) do
    if near(z, c) then warn("\\cplxInversion: der Mittelpunkt hat kein Bild")
    else
      Z[#Z + 1] = z
      W[#W + 1] = vertex(invert(z, c, q), z.vertex .. "'")
      pts[#pts + 1], pts[#pts + 2] = pt(z), pt(W[#W])
    end
  end
  for _, l in ipairs(L) do
    l.image = image(l.s, c, q)
    for _, s in ipairs { l.s, l.image } do
      if s.kind == "circle" and value(s.r) < 6 * R0 then
        local p, e = pt(s.c), value(s.r)
        pts[#pts + 1], pts[#pts + 2] = { p[1] - e, p[2] - e }, { p[1] + e, p[2] + e }
      elseif s.kind == "line" then
        local x, y, d = value(s.p), value(s.q), value(s.d)
        local e = (d - x * cp[1] - y * cp[2]) / (x * x + y * y)
        pts[#pts + 1] = { cp[1] + e * x, cp[2] + e * y }
      end
    end
  end
  local S = begin(C, m, pts)
  local o, V = C.o, C.V
  local polygon = K.bool(m.polygon, false)
  local function inv(p) local x, y = p[1] - cp[1], p[2] - cp[2] local n = x * x + y * y return { cp[1] + k * x / n, cp[2] + k * y / n } end
  T.clip(C, function()
    if m["image grid"] and m["image grid"] ~= "false" then      -- Bilder der Gitterlinien
      o:stage(3)
      local st = R.num(m["image grid"] == true and R0 / 2 or m["image grid"], R0 / 2)
      if st > 0 then
        for i = -8, 8 do
          for _, vertical in ipairs { true, false } do
            local e = i * st                                    -- Abstand der Geraden vom Mittelpunkt
            if i == 0 then
              local l = X.through(V, cp, vertical and 90 or 0)
              if l then X.draw(S, "cplx image grid", l) end
            else
              local h = k / (2 * e)
              local x, y = cp[1] + (vertical and h or 0), cp[2] + (vertical and 0 or h)
              circle(S, { x, y }, abs(h), "cplx image grid")
            end
          end
        end
      end
    end
    o:stage(1)
    circle(S, c, R0, "cplx inversion circle")
    for _, l in ipairs(L) do
      for i, s in ipairs { l.s, l.image } do
        o:stage(i == 1 and 1 or 4)
        local style = i == 1 and "cplx original,cplx series 1" or "cplx image,cplx series 3"
        if s.kind == "circle" then circle(S, s.c, value(s.r), style)
        else for _, x in ipairs(X.curves({ shape = s }, V)) do X.draw(S, style, x) end end
      end
    end
  end)
  if polygon and #Z > 1 then
    local Q, I = {}, {}
    for i, z in ipairs(Z) do
      local p, n = pt(z), pt(Z[i % #Z + 1])
      Q[i] = at(S, p)
      if i < #Z or #Z > 2 then
        for j = 0, 40 do
          local t = j / 40
          local x = { p[1] + t * (n[1] - p[1]), p[2] + t * (n[2] - p[2]) }
          if (x[1] - cp[1]) ^ 2 + (x[2] - cp[2]) ^ 2 > 1e-8 * k then I[#I + 1] = at(S, inv(x)) end
        end
      end
    end
    o:stage(1)
    o:poly("cplx figure,cplx series 1", Q, #Z > 2)
    o:stage(4)
    o:poly("cplx figure,cplx series 3", I, #Z > 2)
  elseif not polygon then
    for i, z in ipairs(Z) do                                    -- Strahl durch z und z'
      o:stage(2)
      local p, w = pt(z), pt(W[i])
      local far = size(G.sub(z, c)) > size(G.sub(W[i], c)) and p or w
      o:line("cplx auxiliary", at(S, cp), at(S, far))
      if K.bool(m.construction, false) then
        local near_ = far == p and w or p
        local d = sqrt((far[1] - cp[1]) ^ 2 + (far[2] - cp[2]) ^ 2)
        local e = R0 * R0 / d
        if d > R0 * (1 + 1e-9) then
          local h = sqrt(R0 * R0 - e * e)
          local ux, uy = (far[1] - cp[1]) / d, (far[2] - cp[2]) / d
          local t1, t2 = { near_[1] - h * uy, near_[2] + h * ux }, { near_[1] + h * uy, near_[2] - h * ux }
          o:stage(3)
          for _, t in ipairs { t1, t2 } do
            o:line("cplx construction", at(S, far), at(S, t))
            o:line("cplx construction", at(S, cp), at(S, t))
          end
          o:line("cplx construction", at(S, t1), at(S, t2))
        end
      end
    end
  end
  o:stage(1)
  local away = {}
  for i, z in ipairs(Z) do
    away[i] = heading(c, z)
    if not polygon then
      local s = (away[i] + 360) % 180 < 90 and 90 or -90
      z.side, W[i].side = away[i] + s, away[i] + s
    end
  end
  dots(S, Z, 1)
  if S.m.label ~= "none" then
    o:node("cplx center", at(S, cp), "")
    o:coordinate(C.name .. "-center", at(S, cp))
    if not G.iszero(c) then T.placed(C, "cplx label", at(S, cp), S.place("$M$", "center"), 225, 0.08, "$M$") end
  end
  o:stage(4)
  dots(S, W, 3)
  hide(S, 1)
end

------------------------------------------------------------------------
-- Saetze
------------------------------------------------------------------------
local half = G.rdiv(real(1), real(2))
local lambda = new(half, G.rneg(G.rdiv(G.rsqrt(real(3)), real(6))))   -- Mittelpunkt des gleichseitigen Dreiecks rechts der Strecke
local mu = new(half, G.rneg(half))                                    -- Mittelpunkt des Quadrats
local tip = new(half, G.rneg(G.rdiv(G.rsqrt(real(3)), real(2))))      -- dritte Ecke
local function shift(a, b, f) return G.add(a, G.mul(f, G.sub(b, a))) end
local theorems = {
  napoleon = { 3, "ABC", "A=0, B=4, C=1+3i" },
  ["van aubel"] = { 4, "ABCD", "A=0, B=5, C=4+3i, D=1+2i" },
  varignon = { 4, "ABCD", "A=0, B=5+i, C=3+4i, D=-1+3i" },
  ptolemy = { 4, "ABCD", "A=5, B=3+4i, C=-4+3i, D=-3-4i" },
  thales = { 3, "ABC", "A=-5, B=5, C=3+4i" },
  ["inscribed angle"] = { { 3, 4 }, "ABCD", "A=-4-3i, B=4-3i, C=3+4i, D=-3+4i" },
  orthocenter = { 3, "ABC", "A=1+7i, B=-5-5i, C=5-5i" },
  ["euler line"] = { 3, "ABC", "A=1+7i, B=-5-5i, C=5-5i" },
  ["nine point circle"] = { 3, "ABC", "A=1+7i, B=-5-5i, C=5-5i" },
}
local function theorem(cmd, a, m, C)
  local kind = K.trim(a[1])
  local t = theorems[kind]
  if not t then
    local L = {}
    for k in pairs(theorems) do L[#L + 1] = k end
    table.sort(L)
    warn("\\" .. cmd .. ": '" .. kind .. "' gibt es nicht: " .. table.concat(L, ", "))
    return nil
  end
  local src = type(m.points) == "string" and K.stripbraces(m.points) or t[3]
  local Z = points(cmd, src, C, t[1], t[2], kind)
  return Z and kind, Z, src
end
-- Mittelpunkte ueber den Seiten, nach aussen
local function outer(Z, f)
  local n, P, area = #Z, {}, 0
  for i = 1, n do
    local p, q = pt(Z[i]), pt(Z[i % n + 1])
    area = area + p[1] * q[2] - q[1] * p[2]
  end
  if area < 0 then f = G.conj(f) end
  for i = 1, n do P[i] = vertex(shift(Z[i], Z[i % n + 1], f), ("PQRS"):sub(i, i)) end
  return P, area < 0
end

T.known.cplxTheorem = base .. ";points;method;radius"
T.cmd.cplxTheorem = function(_, m, C, a)
  local kind, Z, src = theorem("cplxTheorem", a, m, C)
  if not kind then T.plane(C, m) return end
  local o = C.o
  local function poly(S, L, style, open) local Q = {} for i, z in ipairs(L) do Q[i] = at(S, pt(z)) end o:poly(style, Q, not open) end
  if kind == "orthocenter" or kind == "euler line" or kind == "nine point circle" then
    if kind == "orthocenter" and m["euler line"] == nil then m["euler line"] = "false" end
    if kind == "nine point circle" then m["nine point circle"], m["euler line"] = "true", "false" end
    return drawtriangle("cplxTheorem", m, C, src)
  elseif kind == "napoleon" then
    local P, flipped = outer(Z, lambda)
    local D = {}
    for i = 1, 3 do D[i] = shift(Z[i], Z[i % 3 + 1], flipped and G.conj(tip) or tip) end
    local S = begin(C, m, collect(Z, D))
    o:stage(1) poly(S, Z, "cplx figure,cplx series 1")
    o:stage(2)
    for i = 1, 3 do poly(S, { Z[i], D[i], Z[i % 3 + 1] }, "cplx intermediate figure", true) end
    o:stage(3) dots(S, P, 2)
    o:stage(4) poly(S, P, "cplx figure,cplx series 3")
    o:stage(1) dots(S, Z, 1)
    hide(S, 1)
  elseif kind == "van aubel" then
    local P, flipped = outer(Z, mu)
    local Q, all = {}, {}
    local turn = new(0, flipped and 1 or -1)
    for i = 1, 4 do
      local u, v = Z[i], Z[i % 4 + 1]
      local d = G.mul(turn, G.sub(v, u))
      Q[i] = { u, G.add(u, d), G.add(v, d), v }
      all[#all + 1], all[#all + 2] = Q[i][2], Q[i][3]
    end
    local S = begin(C, m, collect(Z, all))
    o:stage(1) poly(S, Z, "cplx figure,cplx series 1")
    o:stage(2) for i = 1, 4 do poly(S, Q[i], "cplx intermediate figure", true) end
    o:stage(3) dots(S, P, 2)
    o:stage(4)
    segment(S, P[1], P[3], "cplx image,cplx series 3")
    segment(S, P[2], P[4], "cplx image,cplx series 4")
    if not near(P[1], P[3]) then rightangle(S, (meet(P[1], P[3], P[2], P[4])), heading(P[1], P[3]), heading(P[2], P[4])) end
    o:stage(1) dots(S, Z, 1)
    hide(S, 1)
  elseif kind == "varignon" then
    local P = {}
    for i = 1, 4 do P[i] = vertex(G.div(G.add(Z[i], Z[i % 4 + 1]), new(2)), ("PQRS"):sub(i, i)) end
    local S = begin(C, m, collect(Z))
    o:stage(1) poly(S, Z, "cplx figure,cplx series 1")
    o:stage(2) segment(S, Z[1], Z[3], "cplx auxiliary") segment(S, Z[2], Z[4], "cplx auxiliary")
    o:stage(3) poly(S, P, "cplx figure,cplx series 3")
    dots(S, P, 3)
    o:stage(1) dots(S, Z, 1)
    hide(S, 1)
  elseif kind == "ptolemy" then
    local method = E.choice(m, "cplxTheorem", "sides", "sides", "inversion")
    local u = circumcenter(Z[1], Z[2], Z[3])
    local r = u and size(G.sub(Z[1], u))
    local extra = {}
    if u then local p = pt(u) extra = { { p[1] - r, p[2] - r }, { p[1] + r, p[2] + r } } end
    if method == "sides" then
      local S = begin(C, m, collect(Z, extra))
      o:stage(1) if u then circle(S, u, r, "cplx circumcircle") end
      for i = 1, 4 do segment(S, Z[i], Z[i % 4 + 1], "cplx straight line,cplx series " .. (i % 2 == 1 and 1 or 2)) end
      o:stage(2) segment(S, Z[1], Z[3], "cplx image,cplx series 3") segment(S, Z[2], Z[4], "cplx image,cplx series 3")
      o:stage(1) dots(S, Z, 1)
      hide(S, 1)
      return
    end
    -- Inversion mit Mittelpunkt A: der Umkreis wird zur Geraden durch B', C', D'
    local d = math.huge
    for i = 2, 4 do d = min(d, size(G.sub(Z[i], Z[1]))) end
    if d < 1e-9 then warn("\\cplxTheorem{ptolemy}: zwei Punkte fallen zusammen") T.plane(C, m) return end
    local q = R.num(m.radius, max(0.5, floor(2 * d) / 2))
    local W = {}
    for i = 2, 4 do W[#W + 1] = vertex(invert(Z[i], Z[1], real(q * q)), Z[i].vertex .. "'") end
    local p = pt(Z[1])
    local S = begin(C, m, collect(Z, W, extra, { { p[1] - q, p[2] - q }, { p[1] + q, p[2] + q } }))
    o:stage(1) if u then circle(S, u, r, "cplx straight line,cplx series 1") end
    o:stage(2) circle(S, Z[1], q, "cplx inversion circle")
    o:stage(3)
    for i = 2, 4 do
      local w = W[i - 1]
      segment(S, Z[1], size(G.sub(Z[i], Z[1])) > size(G.sub(w, Z[1])) and Z[i] or w, "cplx auxiliary")
    end
    o:stage(4)
    if isreal(G.div(G.sub(W[2], W[1]), G.sub(W[3], W[1]))) then straight(S, W[1], W[3], "cplx image,cplx series 3")
    else poly(S, W, "cplx image,cplx series 3") end
    o:stage(1) dots(S, Z, 1, u and { u } or nil)
    o:stage(4) dots(S, W, 3, { Z[1] }, heading(Z[1], W[2]) + 60)
    hide(S, 1)
  else
    local inscribed = kind == "inscribed angle"
    local u = circumcenter(Z[1], Z[2], Z[3])
    if not u then warn("\\cplxTheorem{" .. kind .. "}: die Punkte liegen auf einer Geraden") T.plane(C, m) return end
    local r, p = size(G.sub(Z[1], u)), pt(u)
    if not inscribed and not near(scale(u, real(2)), G.add(Z[1], Z[2])) then
      warn("\\cplxTheorem{thales}: " .. Z[3].vertex .. " liegt nicht auf dem Kreis mit dem Durchmesser " .. Z[1].vertex .. Z[2].vertex)
    end
    local S = begin(C, m, collect(Z, { { p[1] - r, p[2] - r }, { p[1] + r, p[2] + r } }))
    o:stage(1)
    circle(S, u, r, "cplx circumcircle")
    segment(S, Z[1], Z[2], "cplx straight line,cplx series 1")
    local function open(c, x, y)                                -- Winkel xcy: Anfang und Groesse
      local s = heading(c, x)
      local e = (heading(c, y) - s) % 360
      if e > 180 then return heading(c, y), 360 - e end
      return s, e
    end
    for i = 3, #Z do
      o:stage(i - 1)
      local k = i == 3 and 2 or 4
      segment(S, Z[1], Z[i], "cplx straight line,cplx series " .. k)
      segment(S, Z[2], Z[i], "cplx straight line,cplx series " .. k)
      if inscribed then
        local s, e = open(Z[i], Z[1], Z[2])
        arc(S, Z[i], s, e, 0.6, k, S.m.label ~= "none" and "$" .. rounded(S, e) .. "^\\circ$" or nil, "angle" .. i - 2)
      else rightangle(S, Z[i], heading(Z[i], Z[1]), heading(Z[i], Z[2])) end
    end
    if inscribed then
      o:stage(5)
      segment(S, u, Z[1], "cplx auxiliary") segment(S, u, Z[2], "cplx auxiliary")
      local s, e = open(u, Z[1], Z[2])
      local _, small = open(Z[3], Z[1], Z[2])
      if small > 90 then s, e = s + e, 360 - e end              -- stumpfer Umfangswinkel: ueberstumpfer Mittelpunktswinkel
      arc(S, u, s, e, 0.5, 3, S.m.label ~= "none" and "$" .. rounded(S, e) .. "^\\circ$" or nil, "center angle")
    end
    dots(S, { vertex(u, "M", 90) }, 3)
    o:stage(1) dots(S, Z, 1, { u })
    hide(S, 1)
  end
end

------------------------------------------------------------------------
-- Beweise
------------------------------------------------------------------------
T.textknown.cplxTheoremProof = "points;method;blank;gaps;seed"
T.texts.cplxTheoremProof = function(a, m, C)
  local kind, Z = theorem("cplxTheoremProof", a, m, C)
  if not kind then return "?" end
  local st, blocks, count = C.st, {}, 0
  local function say(de, en) blocks[#blocks + 1] = T.say(C, de, en) end
  local function gap(s) count = count + 1 return { count, s } end
  local function math_(...) blocks[#blocks + 1] = { ... } end
  local bar = function(x) return "\\overline{" .. x .. "}" end
  local i = "\\cplxi"
  if kind == "napoleon" then
    say("Über den Seiten eines Dreiecks " .. M("ABC") .. " stehen nach außen gleichseitige Dreiecke. Behauptung: Ihre Mittelpunkte " .. M("P,Q,R") .. " bilden ein gleichseitiges Dreieck. Die Ecken " .. M("A,B,C") .. " laufen gegen den Uhrzeigersinn.",
      "Equilateral triangles are erected outwards on the sides of a triangle " .. M("ABC") .. ". Claim: their centres " .. M("P,Q,R") .. " form an equilateral triangle. The vertices " .. M("A,B,C") .. " run counterclockwise.")
    say("Der Mittelpunkt über " .. M("AB") .. " entsteht aus " .. M("b-a") .. " durch Drehung um " .. M("-30^\\circ") .. " und Stauchung mit " .. M("\\frac{1}{\\sqrt3}") .. ":",
      "The centre on " .. M("AB") .. " results from " .. M("b-a") .. " by a rotation by " .. M("-30^\\circ") .. " and scaling by " .. M("\\frac{1}{\\sqrt3}") .. ":")
    math_({ "\\lambda", "=\\tfrac{1}{\\sqrt3}\\left(\\cos30^\\circ-" .. i .. "\\sin30^\\circ\\right)=\\tfrac12-\\tfrac{\\sqrt3}{6}\\," .. i .. ",\\qquad 1-\\lambda=" .. bar("\\lambda") },
      { "p", "=a+\\lambda(b-a)=", gap(bar("\\lambda") .. "a+\\lambda b") }, { "q", "=", gap(bar("\\lambda") .. "b+\\lambda c") }, { "r", "=", gap(bar("\\lambda") .. "c+\\lambda a") })
    say("Mit " .. M("\\omega=\\cos120^\\circ+" .. i .. "\\sin120^\\circ") .. " ist " .. M("\\lambda+\\omega" .. bar("\\lambda") .. "=0") .. ", weil " .. M(bar("\\lambda")) .. " um " .. M("60^\\circ") .. " weiter gedreht ist als " .. M("\\lambda") .. " und " .. M("60^\\circ+120^\\circ=180^\\circ") .. " gilt. Also:",
      "With " .. M("\\omega=\\cos120^\\circ+" .. i .. "\\sin120^\\circ") .. " we have " .. M("\\lambda+\\omega" .. bar("\\lambda") .. "=0") .. ", because " .. M(bar("\\lambda")) .. " is rotated by " .. M("60^\\circ") .. " relative to " .. M("\\lambda") .. " and " .. M("60^\\circ+120^\\circ=180^\\circ") .. ". So:")
    math_({ "p+\\omega q+\\omega^2r", "=(" .. bar("\\lambda") .. "+\\omega^2\\lambda)\\,a+(\\lambda+\\omega" .. bar("\\lambda") .. ")\\,b+\\omega(\\lambda+\\omega" .. bar("\\lambda") .. ")\\,c=", gap("0") })
    say("Denn auch " .. M(bar("\\lambda") .. "+\\omega^2\\lambda=\\omega^2(\\lambda+\\omega" .. bar("\\lambda") .. ")=0") .. ". Nach dem Kriterium für gleichseitige Dreiecke ist " .. M("PQR") .. " gleichseitig.",
      "Indeed " .. M(bar("\\lambda") .. "+\\omega^2\\lambda=\\omega^2(\\lambda+\\omega" .. bar("\\lambda") .. ")=0") .. ", too. By the criterion for equilateral triangles, " .. M("PQR") .. " is equilateral.")
  elseif kind == "van aubel" then
    say("Über den Seiten eines Vierecks " .. M("ABCD") .. " stehen nach außen Quadrate mit den Mittelpunkten " .. M("P,Q,R,S") .. ". Behauptung: " .. M("PR") .. " und " .. M("QS") .. " sind gleich lang und senkrecht zueinander.",
      "Squares with centres " .. M("P,Q,R,S") .. " are erected outwards on the sides of a quadrilateral " .. M("ABCD") .. ". Claim: " .. M("PR") .. " and " .. M("QS") .. " have equal length and are perpendicular.")
    say("Laufen die Ecken gegen den Uhrzeigersinn, erreicht man " .. M("P") .. " von " .. M("A") .. " aus mit " .. M("\\frac{1-" .. i .. "}{2}(b-a)") .. ":",
      "If the vertices run counterclockwise, " .. M("P") .. " is reached from " .. M("A") .. " by " .. M("\\frac{1-" .. i .. "}{2}(b-a)") .. ":")
    local function mid(x, y) return "\\tfrac12\\left((1+" .. i .. ")" .. x .. "+(1-" .. i .. ")" .. y .. "\\right)" end
    math_({ "p", "=a+\\tfrac{1-" .. i .. "}{2}(b-a)=", gap(mid("a", "b")) }, { "q", "=", gap(mid("b", "c")) }, { "r", "=", gap(mid("c", "d")) }, { "s", "=", gap(mid("d", "a")) })
    math_({ "r-p", "=\\tfrac12\\left((1+" .. i .. ")(c-a)+(1-" .. i .. ")(d-b)\\right)" }, { "s-q", "=\\tfrac12\\left((1+" .. i .. ")(d-b)-(1-" .. i .. ")(c-a)\\right)" },
      { i .. "\\,(r-p)", "=\\tfrac12\\left((" .. i .. "-1)(c-a)+(" .. i .. "+1)(d-b)\\right)=", gap("s-q") })
    say("Die Multiplikation mit " .. M(i) .. " dreht um " .. M("90^\\circ") .. " und ändert den Betrag nicht.", "Multiplication by " .. M(i) .. " rotates by " .. M("90^\\circ") .. " and keeps the modulus.")
  elseif kind == "varignon" then
    say("Behauptung: Die Seitenmitten " .. M("P,Q,R,S") .. " eines Vierecks " .. M("ABCD") .. " bilden ein Parallelogramm.", "Claim: the midpoints " .. M("P,Q,R,S") .. " of the sides of a quadrilateral " .. M("ABCD") .. " form a parallelogram.")
    math_({ "p", "=\\tfrac{a+b}{2},\\quad q=\\tfrac{b+c}{2},\\quad r=\\tfrac{c+d}{2},\\quad s=\\tfrac{d+a}{2}" }, { "q-p", "=", gap("\\tfrac{c-a}{2}") }, { "r-s", "=", gap("\\tfrac{c-a}{2}") })
    say("Die Seiten " .. M("PQ") .. " und " .. M("SR") .. " sind also dieselbe Zahl: Sie sind parallel und gleich lang, nämlich halb so lang wie die Diagonale " .. M("AC") .. ".",
      "So the sides " .. M("PQ") .. " and " .. M("SR") .. " are the same number: they are parallel and of equal length, half as long as the diagonal " .. M("AC") .. ".")
  elseif kind == "ptolemy" then
    local method = E.choice(m, "cplxTheoremProof", "sides", "sides", "inversion")
    local claim = "\\overline{AC}\\cdot\\overline{BD}=\\overline{AB}\\cdot\\overline{CD}+\\overline{BC}\\cdot\\overline{AD}"
    say("Behauptung: Liegen " .. M("A,B,C,D") .. " in dieser Reihenfolge auf einem Kreis, gilt " .. M(claim) .. ". Für andere Vierecke ist die linke Seite kleiner.",
      "Claim: if " .. M("A,B,C,D") .. " lie on a circle in this order, then " .. M(claim) .. ". For other quadrilaterals the left-hand side is smaller.")
    if method == "sides" then
      say("Durch Ausmultiplizieren sieht man, dass für alle vier Zahlen gilt:", "Expanding shows that for any four numbers:")
      math_({ "(a-b)(c-d)+(b-c)(a-d)", "=", gap("(a-c)(b-d)") })
      say("Die Dreiecksungleichung liefert", "The triangle inequality gives")
      math_({ "\\left|a-c\\right|\\left|b-d\\right|", "\\leq\\left|a-b\\right|\\left|c-d\\right|+\\left|b-c\\right|\\left|a-d\\right|" })
      say("Gleichheit gilt genau dann, wenn die beiden Summanden dieselbe Richtung haben, wenn also " .. M("\\frac{(a-b)(c-d)}{(b-c)(a-d)}") .. " reell und positiv ist. Dieser Quotient ist ein Doppelverhältnis. Er ist genau dann reell und positiv, wenn die Punkte in der Reihenfolge " .. M("A,B,C,D") .. " auf einem Kreis oder einer Geraden liegen.",
        "Equality holds exactly when both summands have the same direction, that is, when " .. M("\\frac{(a-b)(c-d)}{(b-c)(a-d)}") .. " is real and positive. This quotient is a cross-ratio. It is real and positive exactly when the points lie on a circle or a line in the order " .. M("A,B,C,D") .. ".")
    else
      say("Man spiegelt an einem Kreis um " .. M("A") .. " mit Radius " .. M("r") .. ". Der Umkreis geht durch " .. M("A") .. ", sein Bild ist deshalb eine Gerade. Auf ihr liegen " .. M("B',C',D'") .. " in dieser Reihenfolge:",
        "Invert in a circle about " .. M("A") .. " with radius " .. M("r") .. ". The circumcircle passes through " .. M("A") .. ", so its image is a line. It contains " .. M("B',C',D'") .. " in this order:")
      math_({ "\\left|b'-d'\\right|", "=\\left|b'-c'\\right|+\\left|c'-d'\\right|" })
      say("Abstände ändern sich bei der Inversion so:", "Distances change under the inversion as follows:")
      math_({ "\\left|b'-c'\\right|", "=\\left|\\frac{r^2}{" .. bar("b-a") .. "}-\\frac{r^2}{" .. bar("c-a") .. "}\\right|=", gap("\\frac{r^2\\left|b-c\\right|}{\\left|b-a\\right|\\left|c-a\\right|}") })
      say("Eingesetzt und mit " .. M("\\left|b-a\\right|\\left|c-a\\right|\\left|d-a\\right|") .. " multipliziert, durch " .. M("r^2") .. " geteilt:", "Substituting, multiplying by " .. M("\\left|b-a\\right|\\left|c-a\\right|\\left|d-a\\right|") .. " and dividing by " .. M("r^2") .. ":")
      math_({ "\\left|b-d\\right|\\left|c-a\\right|", "=", gap("\\left|b-c\\right|\\left|d-a\\right|+\\left|c-d\\right|\\left|b-a\\right|") })
      say("Liegen die vier Punkte nicht so auf einem Kreis oder einer Geraden, liegt " .. M("C'") .. " nicht auf der Strecke " .. M("B'D'") .. ". Dann steht in der ersten Zeile ein Kleinerzeichen und damit auch am Ende.",
        "If the four points do not lie like this on a circle or a line, " .. M("C'") .. " is not on the segment " .. M("B'D'") .. ". Then the first line has a less-than sign, and so has the last one.")
    end
  elseif kind == "thales" then
    say("Behauptung: Liegt " .. M("C") .. " auf dem Kreis mit dem Durchmesser " .. M("AB") .. ", ist der Winkel bei " .. M("C") .. " ein rechter. Der Mittelpunkt sei " .. M("0") .. ", also " .. M("a=-r") .. ", " .. M("b=r") .. " und " .. M("c" .. bar("c") .. "=r^2") .. ".",
      "Claim: if " .. M("C") .. " lies on the circle with diameter " .. M("AB") .. ", the angle at " .. M("C") .. " is a right angle. Let the centre be " .. M("0") .. ", so " .. M("a=-r") .. ", " .. M("b=r") .. " and " .. M("c" .. bar("c") .. "=r^2") .. ".")
    math_({ "\\frac{c-b}{c-a}", "=\\frac{(c-r)(" .. bar("c") .. "+r)}{(c+r)(" .. bar("c") .. "+r)}=\\frac{c" .. bar("c") .. "+r(c-" .. bar("c") .. ")-r^2}{\\left|c+r\\right|^2}=", gap("\\frac{2r\\operatorname{Im}(c)}{\\left|c+r\\right|^2}\\," .. i) })
    say("Der Quotient ist rein imaginär, also ist " .. M("CB") .. " senkrecht zu " .. M("CA") .. ".", "The quotient is purely imaginary, so " .. M("CB") .. " is perpendicular to " .. M("CA") .. ".")
  elseif kind == "inscribed angle" then
    say("Behauptung: Der Umfangswinkel bei " .. M("C") .. " über der Sehne " .. M("AB") .. " ist halb so groß wie der Mittelpunktswinkel und ändert sich nicht, wenn " .. M("C") .. " auf demselben Bogen wandert. Der Kreis sei der Einheitskreis, also " .. M(bar("a") .. "=\\frac1a") .. ", ebenso für " .. M("b") .. " und " .. M("c") .. ".",
      "Claim: the inscribed angle at " .. M("C") .. " over the chord " .. M("AB") .. " is half the central angle and does not change while " .. M("C") .. " moves on the same arc. Let the circle be the unit circle, so " .. M(bar("a") .. "=\\frac1a") .. ", and likewise for " .. M("b") .. " and " .. M("c") .. ".")
    math_({ "w", "=\\frac{b-c}{a-c}" }, { bar("w"), "=\\frac{\\frac1b-\\frac1c}{\\frac1a-\\frac1c}=\\frac{a\\,(b-c)}{b\\,(a-c)}=", gap("\\frac ab\\,w") }, { "\\frac{w}{" .. bar("w") .. "}", "=", gap("\\frac ba") })
    say("Links steht der Winkel " .. M("2\\arg w") .. ", rechts der Mittelpunktswinkel von " .. M("A") .. " nach " .. M("B") .. ". Bis auf volle Drehungen ist also " .. M("2\\arg w=\\arg\\frac ba") .. ".",
      "The left-hand side has the angle " .. M("2\\arg w") .. ", the right-hand side the central angle from " .. M("A") .. " to " .. M("B") .. ". So " .. M("2\\arg w=\\arg\\frac ba") .. " up to full turns.")
  else
    say("Der Umkreis sei der Einheitskreis, also " .. M("a" .. bar("a") .. "=b" .. bar("b") .. "=c" .. bar("c") .. "=1") .. ".", "Let the circumcircle be the unit circle, so " .. M("a" .. bar("a") .. "=b" .. bar("b") .. "=c" .. bar("c") .. "=1") .. ".")
    if kind == "orthocenter" then
      say("Behauptung: Die Höhen schneiden sich im Punkt " .. M("h=a+b+c") .. ".", "Claim: the altitudes meet in the point " .. M("h=a+b+c") .. ".")
      math_({ "w", "=\\frac{h-a}{b-c}=\\frac{b+c}{b-c}" }, { bar("w"), "=\\frac{\\frac1b+\\frac1c}{\\frac1b-\\frac1c}=\\frac{c+b}{c-b}=", gap("-w") })
      say("Damit ist " .. M("w") .. " rein imaginär und " .. M("AH") .. " senkrecht zu " .. M("BC") .. ". Weil " .. M("h") .. " in " .. M("a,b,c") .. " symmetrisch ist, gilt das für alle drei Höhen.",
        "So " .. M("w") .. " is purely imaginary and " .. M("AH") .. " is perpendicular to " .. M("BC") .. ". Since " .. M("h") .. " is symmetric in " .. M("a,b,c") .. ", this holds for all three altitudes.")
    elseif kind == "euler line" then
      say("Behauptung: Umkreismittelpunkt, Schwerpunkt und Höhenschnittpunkt liegen auf einer Geraden, und der Schwerpunkt teilt die Strecke im Verhältnis " .. M("1:2") .. ".", "Claim: circumcentre, centroid and orthocentre lie on a line, and the centroid divides the segment in the ratio " .. M("1:2") .. ".")
      math_({ "u", "=0" }, { "h", "=a+b+c" }, { "s", "=\\tfrac13(a+b+c)=", gap("\\tfrac13h") })
      say("Der Punkt " .. M("S") .. " liegt also auf der Strecke " .. M("UH") .. ", ein Drittel des Weges von " .. M("U") .. " entfernt.", "So " .. M("S") .. " lies on the segment " .. M("UH") .. ", one third of the way from " .. M("U") .. ".")
    else
      say("Behauptung: Seitenmitten, Höhenfußpunkte und die Mitten zwischen Ecken und Höhenschnittpunkt liegen auf dem Kreis um " .. M("n=\\frac h2") .. " mit Radius " .. M("\\frac12") .. ". Dabei ist " .. M("h=a+b+c") .. ".",
        "Claim: the midpoints of the sides, the feet of the altitudes and the midpoints between vertices and orthocentre lie on the circle about " .. M("n=\\frac h2") .. " with radius " .. M("\\frac12") .. ". Here " .. M("h=a+b+c") .. ".")
      math_({ "\\left|\\tfrac{a+b}{2}-n\\right|", "=\\left|\\tfrac{-c}{2}\\right|=", gap("\\tfrac12") }, { "\\left|\\tfrac{a+h}{2}-n\\right|", "=\\left|\\tfrac a2\\right|=", gap("\\tfrac12") },
        { "f", "=\\tfrac12\\left(a+b+c-\\tfrac{bc}{a}\\right)" }, { "\\left|f-n\\right|", "=\\left|\\tfrac{bc}{2a}\\right|=", gap("\\tfrac12") })
      say("Dabei ist " .. M("f") .. " der Fußpunkt der Höhe durch " .. M("A") .. ". Die anderen Punkte erhält man durch Vertauschen der Buchstaben.", "Here " .. M("f") .. " is the foot of the altitude through " .. M("A") .. ". The other points follow by exchanging the letters.")
    end
  end
  -- Probe mit Zahlen
  if m.points then
    local t = {}
    for j, z in ipairs(Z) do t[j] = up(z) .. "=" .. tex(z, st) end
    say("Probe mit " .. M(table.concat(t, ",\\;")) .. ":", "Check with " .. M(table.concat(t, ",\\;")) .. ":")
    local function line(l, z) local s, ok = G.tex(z, st) return { l, T.eq(ok), gap(s) } end
    local function length(l, z) local s, ok = G.rtex((G.polar(z)), st) return { l, T.eq(ok), gap(s) } end
    if kind == "napoleon" then
      local P = outer(Z, lambda)
      math_(line("p", P[1]), line("q", P[2]), line("r", P[3]), length("\\left|p-q\\right|", G.sub(P[1], P[2])), length("\\left|q-r\\right|", G.sub(P[2], P[3])), length("\\left|r-p\\right|", G.sub(P[3], P[1])))
    elseif kind == "van aubel" then
      local P = outer(Z, mu)
      math_(line("r-p", G.sub(P[3], P[1])), line("s-q", G.sub(P[4], P[2])))
    elseif kind == "varignon" then math_(line("q-p", G.div(G.sub(Z[3], Z[1]), new(2))), line("r-s", G.sub(G.div(G.add(Z[3], Z[4]), new(2)), G.div(G.add(Z[4], Z[1]), new(2)))))
    elseif kind == "ptolemy" then
      local function d(x, y) return (G.polar(G.sub(Z[x], Z[y]))) end
      math_(length("\\overline{AC}\\cdot\\overline{BD}", new(G.rmul(d(1, 3), d(2, 4)))), length("\\overline{AB}\\cdot\\overline{CD}+\\overline{BC}\\cdot\\overline{AD}", new(G.radd(G.rmul(d(1, 2), d(3, 4)), G.rmul(d(2, 3), d(1, 4))))))
    elseif kind == "thales" then distinct(Z[3], Z[1], "thales") math_(line("\\frac{c-b}{c-a}", G.div(G.sub(Z[3], Z[2]), G.sub(Z[3], Z[1]))))
    elseif kind == "inscribed angle" then
      local rows = {}
      for j = 3, #Z do
        local s, ok = G.angletex(select(2, G.polar(G.div(G.sub(Z[2], Z[j]), G.sub(Z[1], Z[j])))), st)
        rows[#rows + 1] = { "\\arg\\frac{b-" .. low(Z[j]) .. "}{a-" .. low(Z[j]) .. "}", T.eq(ok), gap(s) }
      end
      math_(table.unpack(rows))
    else
      local _, P = centers("cplxTheoremProof", m.points, C)
      if P then math_(line("u", P.u), line("s", P.g), line("h", P.h), line("n", P.n)) end
    end
  end
  local G_ = T.gapset(m, count)
  local out = {}
  for j, b in ipairs(blocks) do out[j] = type(b) == "table" and "\\quad " .. T.lines({}, b, 0, G_) or b end
  T.count = 1
  return "\\noindent " .. table.concat(out, "\\par\\smallskip\\noindent ") .. "\\par "
end
end
