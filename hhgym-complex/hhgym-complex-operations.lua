-- hhgym-complex-operations.lua -- Bibliothek operations: Rechenarten im Bild und als Rechenweg
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Bilder: cplxAdd, cplxSubtract, cplxMultiply, cplxDivide, cplxConjugate, cplxInverse
--   picture(name, options, points, draw)   gemeinsamer Ablauf: Zahlen lesen, Ebene, zeichnen
--   S = Zustand eines Bildes: S.C, S.m, S.place, S.u (cm je Einheit)
-- Text: cplxCalculate mit einer Rechnung: z*w, (3+4i)/(1-2i), z^3, ..; mehrere: hhgym-complex-expression.lua
return function(T)
local K, R, G, Pl, warn = T.K, T.R, T.G, T.Pl, T.warn
local abs, min, max, cos, sin, rad, floor, ceil = math.abs, math.min, math.max, math.cos, math.sin, math.rad, math.floor, math.ceil

------------------------------------------------------------------------
-- Bausteine der Bilder
------------------------------------------------------------------------
local function pt(z) return { G.xy(z) } end
local function angle(z, st) local _, w = G.polar(z) return w and G.rvalue(G.angle(w, st.positive)) or 0 end
local function length(z) return G.rvalue((G.polar(z))) end
local function at(S, p) return { p[1] * S.u, p[2] * S.u } end
-- Zeiger der Zahl z ab der Stelle from; a: stage, k (Farbe), name (Formel), keys (Namen fuer pos),
-- coord, from, style, nolabel
local function arrow(S, z, a)
  local C, o = S.C, S.C.o
  local p, f = pt(z), a.from or { 0, 0 }
  local A, E = at(S, f), at(S, { f[1] + p[1], f[2] + p[2] })
  local color = "cplx series " .. a.k
  o:stage(a.stage)
  if G.iszero(z) then o:node("cplx point," .. color, E, "")
  else o:line("cplx pointer,cplx pointer " .. a.k .. "," .. color .. (a.style and "," .. a.style or ""), A, E) end
  if not a.nolabel then
    local value, ok = T.form(z, C.st, S.m.form)
    local v = S.m.label
    if v == nil then v = true end
    local s = T.caption(v, a.name, value, ok)
    if s then
      T.placed(C, "cplx label," .. color, E, S.place(s, table.unpack(a.keys)), G.iszero(z) and "below left" or a.tip or angle(z, C.st), 0.12, s)
    end
    v = S.m.modulus
    if v and v ~= "false" and not G.iszero(z) then
      local r, e = G.rtex((G.polar(z)), C.st, z.dec)
      s = T.caption(v, a.name and "\\left|" .. a.name .. "\\right|", r, e)
      if s then T.along(C, "cplx label," .. color, A, E, S.place(s, a.keys[1] .. "-r"), Pl.side(angle(z, C.st) + (a.side or 90)), 0.1, s) end
    end
  end
  if a.coord then o:coordinate(C.name .. "-" .. a.coord, E) end
end
-- die beiden gegebenen Zahlen
local function operand(S, z, i, stage, turned, tip)
  arrow(S, z, { stage = stage or i, side = turned, tip = tip, k = i, name = z.name and T.nametex(z.name), keys = { z.name or tostring(i), z.src, tostring(i) }, coord = z.name or i })
end
local function result(S, z, name, stage, side, tip)
  arrow(S, z, { stage = stage, side = side, tip = tip, k = 3, name = name, keys = { "result" }, coord = "result" })
end
local function helper(S, a, b, style) S.C.o:line(style or "cplx component", at(S, a), at(S, b)) end
-- Winkelbogen um den Nullpunkt von u nach w (Grad), Radius q in cm
local function arc(S, u, w, q, k, key, text, below)
  if abs(w - u) < 0.01 then return end
  local C = S.C
  C.o:param("cplx angle,cplx series " .. k, function(t) return q * cos(t), q * sin(t) end,
    function(t) return -q * sin(t), q * cos(t) end, rad(u), rad(w), max(2, ceil(abs(w - u) / 45)))
  if text then
    local h = (u + w) / 2
    if u == 0 and w < 0 and w >= -90 and not below then                       -- knapp unter der Achse stehen deren Zahlen
      T.placed(C, "cplx label,cplx series " .. k, { q, 0 }, S.place(text, key), 45, 0.08, text)
      return
    end
    if abs(w - u) > 30 and abs((h + 45) % 90 - 45) < 5 then h = h - (w > u and 15 or -15) end   -- nicht auf eine Achse
    T.placed(C, "cplx label,cplx series " .. k, { q * cos(rad(h)), q * sin(rad(h)) }, S.place(text, key), h, 0.08, text)
  end
end
-- Seite der Strecke p-q, auf der die Gerade vom Nullpunkt zu e nicht liegt
local function outside(p, q, e)
  local mx, my = (p[1] + q[1]) / 2, (p[2] + q[2]) / 2
  local nx, ny = p[2] - q[2], q[1] - p[1]
  local s = e[1] * my - e[2] * mx >= 0 and 1 or -1
  local c = (e[1] * ny - e[2] * nx) * s
  if abs(c) < 1e-9 then c = nx * mx + ny * my end               -- senkrecht zum Ergebnis: vom Nullpunkt weg
  if c < 0 then nx, ny = -nx, -ny end
  return Pl.side(math.deg(math.atan(ny, nx)))
end
-- Beschriftung des Drehwinkels, Vorgabe: Name
local function turntext(S, z, w, neg)
  local v = S.m.angle
  if v == nil then v = true end
  local s, e = G.angletex(w, S.C.st)
  local n = z.name and "\\varphi_{" .. T.nametex(z.name) .. "}" or "\\varphi"
  return T.caption(v, (neg and "-" or "") .. n, s, e)
end

local planekeys = T.planekeys
local shared = ";label;form;modulus;pos;dist;blank"
-- points(zahlen, m) -> Liste von Punkten fuer den Ausschnitt, dazu Ergebnisse fuer draw
local function picture(cmd, count, options, prepare, draw)
  T.known[cmd] = planekeys .. shared .. ";" .. options
  T.cmd[cmd] = function(_, m, C, a)
    local Z = {}
    for i = 1, count do
      Z[i] = T.number(a[i], C.names)
      if not Z[i] then T.plane(C, m) return end
    end
    local r, pts = prepare(Z, m, C)
    if not r then T.plane(C, m) return end
    pts[#pts + 1] = { 0, 0 }
    for _, z in ipairs(Z) do pts[#pts + 1] = pt(z) end
    T.plane(C, m, pts)
    draw({ C = C, m = m, place = T.places(m), u = C.V.u }, Z, r)
  end
end
-- blank: nur die gegebenen Zahlen (Schritte bis k), der Rest erst mit solutions
local function hide(S, k)
  if not K.bool(S.m.blank, false) or S.C.sol then return end
  local o = S.C.o
  for i = #o.L, 1, -1 do
    if type(o.S[i]) == "number" and o.S[i] > k and not o.L[i]:find("^\\%a+{scope}") then table.remove(o.L, i) table.remove(o.S, i) end
  end
end
local function choice(m, cmd, default, ...)
  local v = m.method
  if v == nil then return default end
  local names = { ... }
  for _, n in ipairs(names) do if v == n then return v end end
  warn("\\" .. cmd .. ": method=" .. tostring(v) .. " gibt es nicht: " .. table.concat(names, ", "))
  return default
end

-- fuer weitere Bibliotheken
T.parts = { pt = pt, angle = angle, length = length, at = at, arrow = arrow, helper = helper, arc = arc, hide = hide, choice = choice, outside = outside }

------------------------------------------------------------------------
-- Namen der Ergebnisse
------------------------------------------------------------------------
-- Name eines Operanden; reelle ganze Zahlen stehen fuer sich selbst (1/z, 2z)
local function called(z)
  if z.name then return T.nametex(z.name) end
  local q = G.riszero(z.im) and G.rational(z.re)
  return q and q.d == 1 and q.n >= 0 and tostring(q.n) or nil
end
local joined = {
  ["+"] = function(a, b) return a .. "+" .. b end,
  ["-"] = function(a, b) return a .. "-" .. b end,
  ["*"] = function(a, b) return a .. "\\cdot " .. b end,
  ["/"] = function(a, b) return "\\frac{" .. a .. "}{" .. b .. "}" end,
}
local function named(op, z, w)
  local a, b = called(z), called(w)
  return (z.name or w.name) and a and b and joined[op](a, b) or nil
end

------------------------------------------------------------------------
-- Addition und Subtraktion
------------------------------------------------------------------------
local function add(p, q) return { p[1] + q[1], p[2] + q[2] } end
local function neg(p) return { -p[1], -p[2] } end

T.known.cplxAdd = planekeys .. shared .. ";method"
T.cmd.cplxAdd = function(_, m, C, a)
  local Z = { T.number(a[1], C.names) }
  for _, z in ipairs(T.numbers(a[2], C.names)) do Z[#Z + 1] = z end
  if #Z < 2 then warn("\\cplxAdd: mindestens zwei Zahlen erwartet") T.plane(C, m) return end
  local method = choice(m, "cplxAdd", #Z == 2 and "parallelogram" or "chain", "parallelogram", "chain")
  if #Z > 2 and method ~= "chain" then warn("\\cplxAdd: das Parallelogramm gibt es nur fuer zwei Summanden") method = "chain" end
  local sum, name, pts, P = nil, nil, { { 0, 0 } }, { { 0, 0 } }
  for i, z in ipairs(Z) do
    sum = sum and G.add(sum, z) or z
    P[i + 1] = pt(sum)
    pts[#pts + 1] = P[i + 1]
    if method ~= "chain" then pts[#pts + 1] = pt(z) end
    local n = z.name and T.nametex(z.name)
    if i == 1 then name = n else name = name and n and name .. "+" .. n end
  end
  T.plane(C, m, pts)
  local S = { C = C, m = m, place = T.places(m), u = C.V.u }
  if method == "chain" then
    for i, z in ipairs(Z) do
      local k = i < 3 and i or i % 6 + 1                        -- Farbe 3 gehoert dem Ergebnis
      local A, E = at(S, P[i]), at(S, P[i + 1])
      local last = i == #Z
      arrow(S, z, { stage = i, k = k, from = P[i], nolabel = true })
      local s = S.m.label
      if s == nil then s = true end
      local value, ok = T.form(z, C.st, m.form)
      s = T.caption(s, z.name and T.nametex(z.name), value, ok)
      -- Beschriftung neben dem Zeiger, vom Ergebnis weg
      if s and not G.iszero(z) then T.along(C, "cplx label,cplx series " .. k, A, E, S.place(s, z.name or tostring(i), z.src, tostring(i)), outside(P[i], P[i + 1], pt(sum)), 0.1, s) end
      C.o:coordinate(C.name .. "-" .. (z.name or i), E)
      if last then result(S, sum, name, i + 1) end
    end
  else
    operand(S, Z[1], 1)
    operand(S, Z[2], 2)
    C.o:stage(3)
    helper(S, pts[3], P[3], "cplx parallelogram")
    helper(S, pt(Z[2]), P[3], "cplx parallelogram")
    result(S, sum, name, 4)
  end
  hide(S, method == "chain" and 1 or 2)
end

picture("cplxSubtract", 2, "method", function(Z, m)
  local d = G.sub(Z[1], Z[2])
  local method = choice(m, "cplxSubtract", "difference", "difference", "opposite")
  return { z = d, method = method }, { pt(d), method == "opposite" and neg(pt(Z[2])) or { 0, 0 } }
end, function(S, Z, r)
  local z, w = pt(Z[1]), pt(Z[2])
  local name = named("-", Z[1], Z[2])
  operand(S, Z[1], 1)
  operand(S, Z[2], 2)
  local d = pt(r.z)
  if r.method == "opposite" then
    local o = G.neg(Z[2])
    arrow(S, o, { stage = 3, k = 2, style = "cplx intermediate", name = Z[2].name and "-" .. T.nametex(Z[2].name), keys = { "opposite" }, coord = "opposite" })
    S.C.o:stage(4)
    helper(S, z, d, "cplx parallelogram")
    helper(S, neg(w), d, "cplx parallelogram")
    result(S, r.z, name, 5)
  else
    arrow(S, r.z, { stage = 3, k = 3, from = w, nolabel = true })
    S.C.o:stage(4)
    helper(S, z, d, "cplx parallelogram")
    result(S, r.z, name, 4)
  end
  hide(S, 2)
end)

------------------------------------------------------------------------
-- Multiplikation und Division
------------------------------------------------------------------------
local function turn(op)
  local cmd = op == "*" and "cplxMultiply" or "cplxDivide"
  local methods = op == "*" and { "rotation", "triangles", "components" } or { "rotation", "triangles" }
  picture(cmd, 2, "method;angle", function(Z, m)
    local z, w = Z[1], Z[2]
    local p = op == "*" and G.mul(z, w) or G.div(z, w)
    if not p then warn("\\cplxDivide: Division durch 0") return nil end
    p.dec = z.dec or w.dec
    local method = choice(m, cmd, "rotation", table.unpack(methods))
    local r = { z = p, method = method }
    local pts = { pt(p) }
    local lz, lp = length(z), length(p)
    if method == "triangles" then pts[2] = { 1, 0 }
    elseif method == "components" then
      local a, b = G.xy(z)
      local x, y = G.xy(w)
      r.a, r.joint = a, { a * x, a * y }
      pts[2] = r.joint
    elseif lp > 1e-12 and abs(lz / lp - 1) > 1e-9 then         -- gedreht, noch nicht gestreckt
      local x, y = G.xy(p)
      r.turned = { x * lz / lp, y * lz / lp }
      pts[2] = r.turned
    end
    return r, pts
  end, function(S, Z, r)
    local C, o, st = S.C, S.C.o, S.C.st
    local z, w, p = Z[1], Z[2], r.z
    local name = named(op, z, w)
    local zero = G.iszero(z) or G.iszero(w)
    if r.method == "triangles" and not zero then               -- Flaechen unter den Zeigern
      local n = at(S, { 0, 0 })
      o:stage(3)
      o:poly("cplx triangle,cplx series 2", { n, at(S, { 1, 0 }), at(S, pt(w)) }, true)
      o:stage(4)
      o:poly("cplx triangle,cplx series 3", { n, at(S, pt(op == "*" and z or p)), at(S, pt(op == "*" and p or z)) }, true)
    end
    local sign = op == "*" and 1 or -1
    local flat = r.method == "components" and not zero
    operand(S, z, 1, 1, -90 * sign)
    if not flat then operand(S, w, 2) end
    if zero then result(S, p, name, 3) hide(S, 2) return end
    if r.method == "triangles" then
      o:stage(3)
      o:node("cplx point,cplx series 2", at(S, { 1, 0 }), "")
      o:coordinate(C.name .. "-one", at(S, { 1, 0 }))
      result(S, p, name, 4)
    elseif r.method == "components" then
      local x, y = G.xy(z)
      local wn = w.name and T.nametex(w.name) or "(" .. G.tex(w, st) .. ")"
      local function part(v, i, from, stage, key)               -- a w oder b i w
        if G.riszero(v) then return end
        local q = G.mul(i and G.new(0, v) or G.new(v), w)
        local e = add(from, pt(q))
        arrow(S, q, { stage = stage, k = 4, from = from, nolabel = true })
        local s = G.tex(i and G.new(0, v) or G.new(v), st)
        s = "$" .. (s == "1" and "" or s == "-1" and "-" or s .. "\\,") .. wn .. "$"
        local d = math.deg(math.atan(e[2] - from[2], e[1] - from[1]))
        if S.m.label ~= "none" then
          T.along(C, "cplx label,cplx series 4", at(S, from), at(S, e), S.place(s, key), outside(from, e, pt(p)), 0.1, s)
        end
        return d
      end
      local u = part(z.re, false, { 0, 0 }, 3, "real")
      local v = part(z.im, true, r.joint, 4, "imaginary")
      if u and v then                                           -- rechter Winkel
        local q, J = 0.22, at(S, r.joint)
        local a, b = rad(u + 180), rad(v)
        o:poly("cplx right angle", { { J[1] + q * cos(a), J[2] + q * sin(a) }, { J[1] + q * (cos(a) + cos(b)), J[2] + q * (sin(a) + sin(b)) },
          { J[1] + q * cos(b), J[2] + q * sin(b) } })
      end
      -- w liegt auf a w: zuletzt zeichnen, Beschriftung daneben
      operand(S, w, 2, 2, nil, angle(w, st) + ((G.xy(z)) * select(2, G.xy(z)) >= 0 and 90 or -90))
      result(S, p, name, 5)
    else
      local a, b = angle(z, st), angle(w, st)
      local _, dw = G.polar(w)
      local q = min(0.65, 0.45 * length(w) * S.u)
      o:stage(2)
      arc(S, 0, b, q, 2, "phi", turntext(S, w, dw))
      o:stage(3)
      -- der zweite Bogen liegt weiter aussen, wenn dort Platz ist
      local outer, lw, lz = max(0.3, min(q + 0.75, 0.8 * length(z) * S.u)), length(w) * S.u, length(z) * S.u
      if abs(a + sign * b / 2 - b) < 30 and abs(outer - lw) < 0.55 then     -- nicht auf die Beschriftung von w
        outer = lw + 0.6 < 0.9 * lz and lw + 0.6 or max(0.3, lw - 0.55)
      end
      arc(S, a, a + sign * b, outer, 3, "turn", turntext(S, w, sign == 1 and dw or G.rneg(dw), sign == -1))
      -- ragt der gedrehte Zeiger ueber das Ergebnis hinaus, steht die Beschriftung daneben
      result(S, p, name, 4, 90 * sign, r.turned and length(z) > length(p) and angle(p, st) + 90 * sign or nil)
      o:stage(3)                                                -- gestrichelt ueber dem Ergebnis
      if r.turned and abs(b) > 0.01 then
        o:line("cplx pointer,cplx series 1,cplx intermediate", { 0, 0 }, at(S, r.turned))
        o:coordinate(C.name .. "-turned", at(S, r.turned))
      end
    end
    hide(S, 2)
  end)
end
turn("*")
turn("/")

------------------------------------------------------------------------
-- Konjugieren und Kehrwert
------------------------------------------------------------------------
picture("cplxConjugate", 1, "angle", function(Z)
  local c = G.conj(Z[1])
  return { z = c }, { pt(c) }
end, function(S, Z, r)
  local C, o, z = S.C, S.C.o, Z[1]
  local name = z.name and "\\overline{" .. T.nametex(z.name) .. "}"
  local p, V = pt(z), C.V
  o:stage(2)
  helper(S, { V.x1, 0 }, { V.x2, 0 }, "cplx mirror")
  operand(S, z, 1)
  o:stage(2)
  if abs(p[2]) > 1e-12 then helper(S, p, { p[1], -p[2] }) end
  arrow(S, r.z, { stage = 3, k = 3, name = name, keys = { "result" }, coord = "result" })
  if S.m.angle and S.m.angle ~= "false" and not G.iszero(z) then
    local _, d = G.polar(z)
    local w = G.rvalue(d)
    local q = min(0.7, 0.45 * length(z) * S.u)
    local st = {}
    for k, v in pairs(C.st) do st[k] = v end
    st.positive = false
    for i, t in ipairs { d, G.rneg(d) } do
      local s, e = G.angletex(t, st)
      if G.rvalue(d) < 180 then
        o:stage(i == 1 and 1 or 3)
        arc(S, 0, i == 1 and w or -w, q, i == 1 and 1 or 3, i == 1 and "phi" or "turn", T.caption(S.m.angle, i == 1 and "\\varphi" or "-\\varphi", s, e), true)
      end
    end
  end
  hide(S, 1)
end)

picture("cplxInverse", 1, "construction", function(Z, m)
  local z = Z[1]
  local c = G.inv(z)
  if not c then warn("\\cplxInverse: 0 hat keinen Kehrwert") return nil end
  m["unit circle"] = nil                                        -- zeichnet der Befehl selbst
  local x, y = G.xy(c)
  return { z = c, image = { x, -y } }, { pt(c), { x, -y }, { 1, 1 }, { -1, -1 } }
end, function(S, Z, r)
  local C, o, z = S.C, S.C.o, Z[1]
  local l = length(z)
  local aside = angle(z, C.st)                                  -- quer zum Strahl, von der reellen Achse weg
  aside = aside + (cos(rad(aside)) * (pt(z)[2] >= 0 and 1 or -1) >= 0 and 90 or -90)
  o:stage(1)
  T.unitcircle(C)
  operand(S, z, 1, 1, nil, l < 1 and aside or nil)
  local n = z.name and T.nametex(z.name)
  local p, q = pt(z), r.image
  if K.bool(S.m.construction, false) then                       -- Tangenten vom aeusseren Punkt, Sehne durch den inneren
    if abs(l - 1) < 1e-9 then warn("\\cplxInverse: |z| = 1, die Konstruktion entfaellt")
    else
      local out, inn, i = l > 1 and p or q, l > 1 and q or p, min(l, 1 / l)
      local h = math.sqrt(1 - i * i)
      local ex, ey = p[1] / l, p[2] / l
      local a, b = { inn[1] - h * ey, inn[2] + h * ex }, { inn[1] + h * ey, inn[2] - h * ex }
      o:stage(l > 1 and 2 or 3)
      helper(S, out, a, "cplx construction")
      helper(S, out, b, "cplx construction")
      o:stage(l > 1 and 3 or 2)
      helper(S, a, b, "cplx construction")
    end
  end
  o:stage(4)
  if l < 1 then helper(S, p, q) end
  local E = at(S, q)
  o:node("cplx point,cplx series 2", E, "")
  if S.m.label ~= "none" then
    local s = T.caption(S.m.label == nil or S.m.label, n and "\\frac{1}{\\overline{" .. n .. "}}", G.tex(G.conj(r.z), C.st), G.exact(r.z))
    if s then T.placed(C, "cplx label,cplx series 2", E, S.place(s, "image"), aside, 0.12, s) end
  end
  o:coordinate(C.name .. "-image", E)
  o:stage(5)
  if abs(q[2]) > 1e-12 then helper(S, q, pt(r.z)) end
  arrow(S, r.z, { stage = 5, k = 3, name = n and "\\frac{1}{" .. n .. "}", keys = { "result" }, coord = "result" })
  hide(S, 1)
end)

------------------------------------------------------------------------
-- Rechenweg
------------------------------------------------------------------------
local function bracket(s) return s:find("\\frac") and "\\left(" .. s .. "\\right)" or "(" .. s .. ")" end
local function sum(s) return s:sub(2):find("[%+%-]") ~= nil and not s:find("^\\frac%b{}%b{}$") end
-- Zahl als Faktor: Summen und Negatives in Klammern
local function factor(s) return (s:sub(1, 1) == "-" or sum(s)) and bracket(s) or s end
local function shape(z, st) return factor((G.tex(z, st))) end

-- "z*w" -> links, Zeichen, rechts
local function operation(s, N)
  s = K.trim(K.stripbraces(s)):gsub("\\left%f[%A]", ""):gsub("\\right%f[%A]", ""):gsub("\\cdot%f[%A]%s*", "*"):gsub("\\times%f[%A]%s*", "*")
  local a, b = s:match("^\\[dt]?frac%s*(%b{})%s*(%b{})$")
  if a then return a:sub(2, -2), "/", b:sub(2, -2) end
  local function take(p)
    local t = s:match("^%b()", p)
    if t then return t:sub(2, -2), p + #t end
    t = s:match("^\\?%a+%b()", p)
    if t and not N[t:match("^%a+")] then return t, p + #t end
    t = s:match("^\\?[%w%._]+'*", p)
    if t then return t, p + #t end
  end
  local l, p = take(1)
  if not l then return nil end
  p = s:find("%S", p)
  if not p then return nil end
  local op = s:match("^[%+%-%*/%^]", p)
  p = op and s:find("%S", p + 1) or p
  op = op or "*"
  local t = p and (op == "^" and (s:match("^%b{}$", p) or s:match("^%b()$", p) or s:match("^%-?%d+$", p)))
  if t then return l, op, (t:gsub("^[{(](.*)[)}]$", "%1")) end
  if op == "^" or not p then return nil end
  local r, e = take(p)
  if not r or s:find("%S", e) then return nil end
  return l, op, r
end

T.textknown.cplxCalculate = "form;rule;blank;gaps;seed;step;highlight"
T.texts.cplxCalculate = function(a, m, C)
  local st = C.st
  local l, op, r = operation(a[1], C.names)
  local t, err = T.tree(a[1], C.names)
  local mixed = t and t.op == "fun"                             -- steckt in einem Operanden noch eine Rechnung?
  for _, e in ipairs(t and t.op ~= "num" and t.op ~= "fun" and t or {}) do
    local k = type(e) == "table" and (e.op and e or e[2])
    if k and k.op ~= "num" then mixed = true end
  end
  if not l or mixed then                                    -- mehrere Zahlen, gemischte Rechnungen
    if not t then warn("\\cplxCalculate: " .. err) return "?" end
    return T.expressiontext(t, m, C)
  end
  local z = T.number(l, C.names)
  local w, n
  if op == "^" then
    n = math.tointeger(tonumber(r))
    if not n or abs(n) > 200 then warn("\\cplxCalculate: Hochzahl " .. r .. " ist keine ganze Zahl bis 200") return "?" end
  else w = T.number(r, C.names) end
  if not z or not n and not w then return "?" end
  local form = m.form or "cartesian"
  if not ({ cartesian = 1, polar = 1, exponential = 1 })[form] then
    warn("\\cplxCalculate: form=" .. tostring(form) .. " gibt es nicht: cartesian, polar oder exponential") form = "cartesian"
  end
  if form ~= "cartesian" and (op == "+" or op == "-") then warn("\\cplxCalculate: addiert wird in kartesischer Form") form = "cartesian" end
  if form ~= "cartesian" and (G.iszero(z) or w and G.iszero(w)) then form = "cartesian" end
  if op == "/" and G.iszero(w) or n and n < 0 and G.iszero(z) then warn("\\cplxCalculate: Division durch 0") return "?" end
  if n and form == "cartesian" and (n < 2 or n > 8) then
    if G.iszero(z) then warn("\\cplxCalculate: 0 hoch " .. n .. " hat keinen Rechenweg") return "?" end
    warn("\\cplxCalculate: kartesisch gibt es den Rechenweg fuer die Hochzahlen 2 bis 8; gerechnet wird in Polarform") form = "polar"
  end
  local L, count = {}, 0
  local function gap(s) count = count + 1 return { count, s } end
  local res = n and G.pow(z, n) or op == "+" and G.add(z, w) or op == "-" and G.sub(z, w) or op == "*" and G.mul(z, w) or G.div(z, w)
  res.dec = z.dec or w and w.dec
  local zn = z.name and T.nametex(z.name)
  local name
  if n then name = zn and zn .. "^{" .. n .. "}" else name = named(op, z, w) end
  -- erste Zeile: Name = Rechnung oder nur die Rechnung
  local function first(s, ok)
    if name then L[#L + 1] = { name, T.eq(ok ~= false) .. s } else L[#L + 1] = { "", "\\hphantom{{}={}}" .. s } end
  end
  local function line(...) L[#L + 1] = { "", ... } end
  local rtex = function(x) return (G.rtex(x, st, res.dec)) end
  local ratom = function(x) return factor(rtex(x)) end

  if form == "cartesian" then
    local value, ok = G.tex(res, st)
    local I = "\\cplxi"
    if K.bool(m.rule, false) then
      local A, B = "(a+b\\,\\cplxi)", "(c+d\\,\\cplxi)"
      local function general(l, r) L[1] = name and { l, r } or { "", "\\hphantom{{}={}}" .. l .. r } end
      if op == "+" or op == "-" then general(A .. op .. B, "=(a" .. op .. "c)+(b" .. op .. "d)\\,\\cplxi")
      elseif op == "*" then general(A .. "\\cdot " .. B, "=(ac-bd)+(ad+bc)\\,\\cplxi")
      elseif op == "/" then general("\\frac{a+b\\,\\cplxi}{c+d\\,\\cplxi}", "=\\frac{(a+b\\,\\cplxi)\\cdot(c-d\\,\\cplxi)}{c^2+d^2}")
      elseif n == 2 then L[1] = { "(a+b\\,\\cplxi)^2", "=a^2-b^2+2ab\\,\\cplxi" } end
    end
    local zs, zok = G.tex(z, st)
    local ws, wok = "", true
    if w then ws, wok = G.tex(w, st) end
    local good = zok and wok
    if op == "+" or op == "-" then
      first((op == "+" and sum(zs) and bracket(zs) or factor(zs)) .. op .. factor(ws), good)
      if not (G.riszero(z.im) and G.riszero(w.im)) then
        local x, y = rtex(z.re) .. op .. ratom(w.re), rtex(z.im) .. op .. ratom(w.im)
        local big = (x .. y):find("\\frac")
        local o, c = big and "\\left(" or "(", big and "\\right)" or ")"
        line("=" .. o, gap(x), c .. "+" .. o, gap(y), c .. "\\," .. I)
      end
      line(T.eq(ok), gap(value))
    elseif op == "*" or n then
      local function part(x, i)                                 -- x oder x i, Dezimalzahlen wie in der Eingabe
        local q = i and G.new(0, x) or G.new(x)
        q.dec = res.dec
        return (G.tex(q, st))
      end
      -- ein Produkt; Zwischenschritte nach und nach ausmultipliziert
      local function multiply(u, v, last)
        local uv = G.mul(u, v)
        uv.dec = res.dec
        local parts = {}                                        -- { Faktoren, Wert, Potenz von i }
        for _, x in ipairs { { u.re, 0 }, { u.im, 1 } } do
          for _, y in ipairs { { v.re, 0 }, { v.im, 1 } } do
            if not G.riszero(x[1]) and not G.riszero(y[1]) then
              local f = part(x[1], x[2] == 1)
              local g = part(y[1], y[2] == 1)
              parts[#parts + 1] = { f, factor(g), G.rmul(x[1], y[1]), x[2] + y[2] }
            end
          end
        end
        if #parts > 1 then
          local s, t = "", ""
          for i, q in ipairs(parts) do
            s = s .. (i == 1 and "" or q[1]:sub(1, 1) == "-" and "" or "+") .. q[1] .. "\\cdot " .. q[2]
            local e = part(q[3], q[4] > 0)
            if q[4] == 2 then e = e .. "^2" end
            t = t .. (i == 1 and "" or e:sub(1, 1) == "-" and "" or "+") .. e
          end
          line("=" .. s)
          if #parts == 4 then
            line("=", gap(t))
            local function two(x, y) y = rtex(y) return rtex(x) .. (y:sub(1, 1) == "-" and "" or "+") .. y end
            line("=" .. bracket(two(parts[1][3], G.rneg(parts[4][3]))) .. "+" .. bracket(two(parts[2][3], parts[3][3])) .. "\\," .. I)
          end
        end
        local s, e = G.tex(uv, st)
        line(T.eq(e and good), gap(s))
        return uv
      end
      if n then
        local power = z
        for k = 2, n do
          local head = zn and zn .. "^{" .. k .. "}" or shape(z, st) .. "^{" .. k .. "}"
          L[#L + 1] = { head, T.eq(good) .. (k == 2 and shape(z, st) or shape(power, st)) .. "\\cdot " .. shape(z, st) }
          power = multiply(power, z)
        end
      else
        first(shape(z, st) .. "\\cdot " .. shape(w, st), good)
        multiply(z, w)
      end
    else
      first("\\frac{" .. zs .. "}{" .. ws .. "}", good)
      if not G.riszero(w.im) then
        local c = G.conj(w)
        local cs = shape(c, st)
        line("=\\frac{" .. shape(z, st) .. "\\cdot " .. cs .. "}{" .. factor(ws) .. "\\cdot " .. cs .. "}")
        local top = G.mul(z, c)
        top.dec = res.dec
        local sq = G.radd(G.rmul(w.re, w.re), G.rmul(w.im, w.im))
        local function square(x) local s = rtex(x) return (s:find("^[%d%.{},]+$") and s or bracket(s)) .. "^2" end
        local ts, te = G.tex(top, st)
        local ss, se = G.rtex(sq, st, res.dec)
        if not G.riszero(w.re) then line(T.eq(te) .. "\\frac{" .. ts .. "}{" .. square(w.re) .. "+" .. square(w.im) .. "}") end
        if ss ~= "1" then
          local f = "\\frac{" .. ts .. "}{" .. ss .. "}"
          if f ~= value then line(T.eq(te and se), gap(f)) end
        end
      end
      if value ~= L[#L][2] then line(T.eq(ok), gap(value)) end
    end
    return T.lines(m, L, count)
  end

  -- Polarform und Exponentialform
  local rz, dz = G.polar(z)
  dz = G.angle(dz, st.positive)
  local rw, dw
  if w then rw, dw = G.polar(w); dw = G.angle(dw, st.positive) end
  local raw = {}
  for k, v in pairs(st) do raw[k] = v end
  raw.raw = true
  local function deg(x) return (G.angletex(x, raw)) end
  local rr = n and G.polar(res) or op == "*" and G.rmul(rz, rw) or G.rdiv(rz, rw)
  local full = n and G.rmul(G.real(n), dz) or op == "*" and G.radd(dz, dw) or G.rsub(dz, dw)
  local final = G.angle(full, st.positive)
  local shown = G.cis(rr, full)                                 -- Betrag und Winkel wie im Rechenweg
  shown.dec = res.dec
  local rs, e1 = G.rtex(rr, st, res.dec)
  local fs, e2 = G.angletex(full, raw)
  local rough = G.rtex(rz, st, z.dec)
  local moduli = n and (rough:find("\\") and bracket(rough) or factor(rough)) .. "^{" .. n .. "}" or op == "*" and factor(rough) .. "\\cdot " .. factor((G.rtex(rw, st, w.dec)))
    or "\\frac{" .. rough .. "}{" .. G.rtex(rw, st, w.dec) .. "}"
  local angles = n and factor(tostring(n)) .. "\\cdot " .. factor(deg(dz)) or deg(dz) .. (op == "*" and "+" or "-") .. factor(deg(dw))
  local value, ok = T.form(shown, st, form)
  if form == "exponential" then
    local zs, zok = G.exptex(z, st)
    if n then first((sum(zs) or zs:find("e")) and "\\left(" .. zs .. "\\right)^{" .. n .. "}" or zs .. "^{" .. n .. "}", zok)
    else
      local ws, wok = G.exptex(w, st)
      first(op == "*" and zs .. "\\cdot " .. ws or "\\frac{" .. zs .. "}{" .. ws .. "}", zok and wok)
    end
    line("=" .. moduli .. "\\cdot\\mathrm{e}^{\\cplxi" .. (n and "\\cdot " .. angles or "\\left(" .. angles .. "\\right)") .. "}")
    line(T.eq(ok), gap(value))
    return T.lines(m, L, count)
  end
  zn = zn or "z"
  local wn = w and (w.name and T.nametex(w.name) or zn == "w" and "v" or "w")
  local s, e = G.polartex(z, st)
  L[1] = { zn, T.eq(e) .. s }
  if w then
    s, e = G.polartex(w, st)
    L[2] = { wn, T.eq(e) .. s }
  end
  name = n and zn .. "^{" .. n .. "}" or joined[op](zn, wn)
  L[#L + 1] = { "\\left|" .. name .. "\\right|", moduli ~= rs and "=" .. moduli or "", T.eq(e1), gap(rs) }
  local turned = G.rvalue(G.rsub(full, final)) / 360
  local t = { "\\arg" .. (op == "/" and "\\left(" .. name .. "\\right)" or "(" .. name .. ")"), T.eq(select(2, G.angletex(dz, raw)) and (not dw or select(2, G.angletex(dw, raw)))) .. angles, T.eq(e2), gap(fs) }
  L[#L + 1] = t
  turned = floor(turned + 0.5)
  if turned ~= 0 then                                           -- volle Drehungen weglassen
    local f, ef = G.angletex(final, st)
    local k = abs(turned)
    L[#L + 1] = { "", "=" .. fs .. (turned > 0 and "-" or "+") .. (k > 1 and k .. "\\cdot " or "") .. (st.unit == "rad" and "2\\pi" or "360^\\circ"), T.eq(ef), gap(f) }
    -- Winkel, die sich um volle Drehungen unterscheiden, sind nicht gleich: eigene Zeile mit "entspricht"
    L[#L][2] = "\\mathrel{\\widehat{=}}" .. L[#L][2]:sub(2)
  end
  L[#L + 1] = { name, T.eq(ok), gap(value) }
  return T.lines(m, L, count)
end
end
