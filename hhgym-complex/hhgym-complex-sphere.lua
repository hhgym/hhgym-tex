-- hhgym-complex-sphere.lua -- Bibliothek sphere: Riemannsche Zahlenkugel
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Bilder: cplxSphere, cplxProject, cplxSphereCircle (Kugel mit Ebene), cplxSphereMap (zwei Kugeln), cplxSphereDomain
-- Text: cplxProjectSteps. Raumpunkte sind Listen {X, Y, Z}; verdeckte Linien kommen vor der Kugelflaeche.
return function(T)
local K, R, G, Pl, warn = T.K, T.R, T.G, T.Pl, T.warn
local St, View, Dc = require("hhgym-complex-calc-stereographic"), require("hhgym-base-view"), require("hhgym-complex-calc-domaincolor")
local X, S0, Co = T.geo, T.maps, T.colors
local inf = require("hhgym-complex-calc-moebius").inf
local abs, min, max, cos, sin, tan, rad, deg, floor, ceil, sqrt, pi = math.abs, math.min, math.max, math.cos, math.sin, math.tan, math.rad, math.deg, math.floor, math.ceil, math.sqrt, math.pi
local function fail(s) error({ s }, 0) end

------------------------------------------------------------------------
-- Szene: eine Kugel, auf Wunsch mit Ebene
------------------------------------------------------------------------
-- { "A=1+i", "inf", .. } -> Zahlen mit z.vertex oder z.inf
local function points(src, C)
  local L, n = {}, 0
  for _, s in ipairs(K.splittop(K.stripbraces(src))) do
    s = K.trim(s)
    if s ~= "" then
      local name, v = s:match("^(%a%w*'*)%s*=%s*(.+)$")
      local z
      if (v or s) == "inf" or (v or s) == "\\infty" then z = { inf = true }
      else
        z = T.number(v or s, C.names)
        if not z then fail("'" .. s .. "' ist keine Zahl") end
      end
      n = n + 1
      z.tag = name or z.name or tostring(n)
      z.letter = name or z.name
      L[#L + 1] = z
    end
  end
  return L
end
local function xy(z) if z.inf then return nil end return G.xy(z) end
local function form(z, C, m) if z.inf then return "\\infty", true end return T.form(z, C.st, m.form) end

-- S: Ansicht V, Kugel B, p(P) -> Bildpunkt, Listen back/front
local function scene(C, m, width, shift)
  local model = m.model or "equator"
  if model ~= "equator" and model ~= "tangent" then warn("model: equator oder tangent, nicht " .. tostring(model)) model = "equator" end
  local az, el = View.angles(m.view, -65, 22)
  el = max(-85, min(85, el))
  local S = { C = C, m = m, o = C.o, B = St.new(model), V = View.new { az = az, el = el }, items = {}, place = m.placing, dx = shift or 0 }
  S.u = width
  function S.p(P)
    local x, y = S.V.proj(P)
    return { x * S.u + S.dx, y * S.u }
  end
  return S
end
local function hides(S) return function(P) return S.B.hidden(P, S.V.v) end end
local function curve(S, stage, style, P, a, b, inside, n)
  for _, r in ipairs(St.runs(P, a, b, hides(S), inside, n)) do
    local Q = {}
    for i, p in ipairs(r) do Q[i] = S.p(p) end
    S.items[#S.items + 1] = { stage = stage, back = r.hidden, draw = function(o) o:poly(style .. (r.hidden and ",cplx hidden" or ""), Q) end }
  end
end
local function segment(S, stage, style, A, E)
  curve(S, stage, style, function(t) return { A[1] + t * (E[1] - A[1]), A[2] + t * (E[2] - A[2]), A[3] + t * (E[3] - A[3]) } end, 0, 1, nil, 24)
end
local function on(S, stage, f) S.items[#S.items + 1] = { stage = stage, last = true, draw = f } end
local function dot(S, stage, P, name, style, text, keys, side)
  local hidden = S.B.hidden(P, S.V.v)
  on(S, stage, function(o)
    local p = S.p(P)
    o:node("cplx point," .. style .. (hidden and ",opacity=0.45" or ""), p, "")
    o:coordinate(S.C.name .. "-" .. name, p)
    if text then
      local c = S.p(S.B.c)
      local w = side or (abs(p[1] - c[1]) + abs(p[2] - c[2]) < 1e-6 and 45 or deg(math.atan(p[2] - c[2], p[1] - c[1])))
      T.placed(S.C, "cplx label," .. style .. ",cplx map text", p, S.place(text, table.unpack(keys)), w, 0.12, text)
    end
  end)
end
local function finish(S, plain)                                 -- hinten, Kugel, vorn, Punkte
  local o = S.o
  local function pass(test) for _, e in ipairs(S.items) do if test(e) then o:stage(e.stage) e.draw(o) end end end
  pass(function(e) return e.back and not e.last end)
  o:stage(1)
  local c, r = S.p(S.B.c), S.B.r * S.u
  local function circle(style) o:param(style, function(t) return c[1] + r * cos(t), c[2] + r * sin(t) end, function(t) return -r * sin(t), r * cos(t) end, 0, 2 * pi, 12) end
  if not plain then circle("cplx sphere") end
  circle("cplx sphere outline")
  pass(function(e) return not e.back and not e.last end)
  pass(function(e) return e.last end)
  o:coordinate(S.C.name .. "-center", c)
  T.parts.hide({ C = S.C, m = S.m }, 1)
end
local function net(S, stage, style1, style2, F, st)             -- Laengen- und Breitenkreise, Abstand st Grad
  local B = S.B
  local function lift(x, y)
    if F then
      if not x then return nil end
      x, y = F(x, y)
    end
    return B.up(x, y)
  end
  for w = 0, 359, st do
    local c, s = cos(rad(w)), sin(rad(w))
    if abs(c) < 1e-15 then c = 0 end
    if abs(s) < 1e-15 then s = 0 end
    curve(S, stage, style1, function(t) local q = tan(t) return lift(q * c, q * s) end, 1e-7, pi / 2 - 1e-7, nil, 24)
  end
  for w = -90 + st, 89, st do
    local q = tan(rad(45 + w / 2))
    curve(S, stage, style2, function(t) return lift(q * cos(t), q * sin(t)) end, -pi + 1e-9, pi, nil, 48)
  end
end
local function gridstep(S, default)
  local v = S.m.grid
  if v == nil then v = default end
  if v == false or v == "false" or v == "none" then return nil end
  local n = v == true and 30 or v == "true" and 30 or floor(R.num(v, 30))
  if n < 5 or n > 90 then warn("grid: Winkel von 5 bis 90 Grad erwartet") n = 30 end
  return n
end
-- Ebene: Rand, Achsen, Einheiten; e: halbe Seitenlaenge
local function plane(S, e)
  local m, B = S.m, S.B
  local Q = { { -e, -e, 0 }, { e, -e, 0 }, { e, e, 0 }, { -e, e, 0 } }
  for i = 1, 4 do segment(S, 1, "cplx plane", Q[i], Q[i % 4 + 1]) end
  if not K.bool(m.axes, true) then return end
  segment(S, 1, "cplx axis", { -e, 0, 0 }, { e, 0, 0 })
  segment(S, 1, "cplx axis", { 0, -e, 0 }, { 0, e, 0 })
  on(S, 1, function(o)
    local function name(s, A, D, key)
      local p, q = S.p(A), S.p(D)
      T.placed(S.C, "cplx axis label", p, S.place(s, key), deg(math.atan(p[2] - q[2], p[1] - q[1])), 0.1, s)
    end
    name("$\\operatorname{Re}$", { e, 0, 0 }, { 0, 0, 0 }, "re")
    name("$\\operatorname{Im}$", { 0, e, 0 }, { 0, 0, 0 }, "im")
    if m.ticks == "none" or m.ticks == "false" then return end
    local st = R.num(m.ticks, max(1, T.B.nice(e / 3, 1)))
    if st <= 0 then return end
    for i = -floor(e / st - 0.05), floor(e / st - 0.05) do
      local x = i * st
      for k = 1, 2 do
        local P = k == 1 and { x, 0, 0 } or { 0, x, 0 }
        if i ~= 0 and not B.hidden(P, S.V.v) then
          local d = 0.05 * e
          o:line("cplx tick", S.p(k == 1 and { x, -d / 2, 0 } or { -d / 2, x, 0 }), S.p(k == 1 and { x, d / 2, 0 } or { d / 2, x, 0 }))
          o:node("cplx tick label, anchor=north", { S.p(P)[1], S.p(P)[2] - 0.08 }, "$" .. (k == 1 and T.ticktext(x, st, S.C.lang) or T.imtick(x, st, S.C.lang)) .. "$")
        end
      end
    end
  end)
end
local function extent(m, list)
  if m.extent then
    local e = R.num(m.extent, 2)
    if e > 0 then return e end
    warn("extent muss positiv sein")
  end
  local e = 1.6
  for _, x in ipairs(list) do if abs(x) < 6 then e = max(e, 1.2 * abs(x)) end end
  return e
end
local function setwidth(S, e)                                   -- cm je Einheit aus der Breite des Bildes
  local w = Pl.length(S.m.width or "") or 8
  local lo, hi = -S.B.r, S.B.r
  if e then for _, x in ipairs { -e, e } do for _, y in ipairs { -e, e } do local a = S.V.proj { x, y, 0 } lo, hi = min(lo, a), max(hi, a) end end end
  S.u = max(0.05, w / (hi - lo))
end
local function north(S, stage)
  if not K.bool(S.m.north, true) then return end
  local s = S.m.label == "none" and nil or "$\\infty$"
  dot(S, stage, S.B.north, "N", "black", s, { "infinity", "N" }, 90)
end
local known = "model;view;width;grid;plane;axes;ticks;extent;north;label;form;blank;pos;dist"
local function guard(cmd, m, C, f)
  X.guarded(cmd, function()
    if C.q.scene then fail("die Kugel ist raeumlich und passt nicht in die Umgebung complexplane") end
    m.placing = T.places(m)
    return f() or true
  end)
end
local function caption(z, C, m, prime)
  local s, ok = form(z, C, m)
  local n = z.letter and T.nametex(z.letter) .. (prime and "'" or "")
  local v = m.label
  if v == nil then v = true end
  return T.caption(v, n, s, ok)
end

------------------------------------------------------------------------
-- Punkte und Projektion
------------------------------------------------------------------------
local function project(cmd, rays)
  T.known[cmd] = known
  T.cmd[cmd] = function(_, m, C, a)
    guard(cmd, m, C, function()
      local L = points(a[1] or "", C)
      local S = scene(C, m, 1)
      local flat = K.bool(m.plane, rays)
      local far = {}
      for _, z in ipairs(L) do local x, y = xy(z) if x then far[#far + 1], far[#far + 2] = x, y end end
      local e = flat and extent(m, far)
      setwidth(S, e)
      local st = gridstep(S, not rays)
      if st then net(S, 1, "cplx sphere grid", "cplx sphere grid", nil, st) end
      if S.B.r == 1 and rays and not st then curve(S, 1, "cplx sphere grid", function(t) return { cos(t), sin(t), 0 } end, 0, 2 * pi) end
      if flat then plane(S, e) end
      north(S, 1)
      for i, z in ipairs(L) do
        local x, y = xy(z)
        local k = "cplx series " .. (i - 1) % 6 + 1
        local P = S.B.up(x, y)
        if rays and x then
          local inside = max(abs(x), abs(y)) <= e
          -- der Strahl reicht vom Nordpol bis zum entfernteren der beiden Punkte
          local E = P[3] < 0 and P or { x, y, 0 }
          if not inside then warn("\\" .. cmd .. ": " .. z.tag .. " liegt ausserhalb der gezeichneten Ebene; extent vergroessern") end
          segment(S, 2, "cplx ray", S.B.north, E)
          dot(S, 1, { x, y, 0 }, z.tag, k, caption(z, C, m), { z.letter or tostring(i), tostring(i) }, -60)
        end
        if x or not K.bool(m.north, true) then
          local text = caption(z, C, m, rays)
          if rays and not z.letter then text = nil end
          if rays and m.label == "value" then text = nil end
          dot(S, rays and 3 or 2, P, z.tag .. (rays and "'" or ""), k, text, { (z.letter or tostring(i)) .. (rays and "'" or ""), tostring(i) })
        end
      end
      finish(S)
    end)
  end
end
project("cplxSphere", false)
project("cplxProject", true)

T.textknown.cplxProjectSteps = "model;blank;gaps;seed;step;highlight"
T.texts.cplxProjectSteps = function(a, m, C)
  local L, count = {}, 0
  local function gap(s) count = count + 1 return { count, s } end
  local ok = X.guarded("cplxProjectSteps", function()
    local z = points(a[1], C)[1]
    if not z then fail("eine Zahl erwartet") end
    local st, flat = C.st, m.model == "tangent"
    local n = z.letter and T.nametex(z.letter) or "z"
    if z.inf then
      L[1] = { n, "=\\infty" }
      L[2] = { "P", "=", gap("(0\\,|\\,0\\,|\\,1)") }
      return true
    end
    local x, y = z.re, z.im
    local s = G.radd(G.rmul(x, x), G.rmul(y, y))
    local one, two = G.real(1), G.real(2)
    local d = G.radd(s, one)
    local function tex(r) return (G.rtex(r, st, z.dec)) end
    local exact = G.rexact(s)
    L[1] = { n, "=" .. G.tex(z, st) .. (exact and "" or "") }
    L[2] = { "|" .. n .. "|^2", T.eq(exact), gap(tex(s)) }
    local f = flat and "\\frac{\\operatorname{Re}%s}{|%s|^2+1}" or "\\frac{2\\operatorname{Re}%s}{|%s|^2+1}"
    local k = flat and one or two
    local u, v, w = G.rdiv(G.rmul(k, x), d), G.rdiv(G.rmul(k, y), d), G.rdiv(flat and s or G.rsub(s, one), d)
    L[3] = { "X", "=" .. f:format(n, n) .. T.eq(exact), gap(tex(u)) }
    L[4] = { "Y", "=" .. f:gsub("Re", "Im"):format(n, n) .. T.eq(exact), gap(tex(v)) }
    L[5] = { "Z", "=" .. (flat and "\\frac{|%s|^2}{|%s|^2+1}" or "\\frac{|%s|^2-1}{|%s|^2+1}"):format(n, n) .. T.eq(exact), gap(tex(w)) }
    -- geographische Lage auf der Kugel
    local zz = G.rvalue(w)
    if flat then zz = 2 * zz - 1 end
    local lat = deg(math.asin(max(-1, min(1, zz))))
    local function angle(q)
      local r = floor(q + 0.5)
      local whole = abs(q - r) < 1e-9
      local t = G.angletex(whole and G.real(r) or { x = abs(q) }, st)
      return (not whole and q < 0 and "-" or "") .. t, whole
    end
    local positive = st.positive
    st.positive = false
    local t, g = angle(lat)
    L[6] = { "\\text{" .. T.say(C, "Breite", "latitude") .. "}", T.eq(g), gap(t) }
    if not G.iszero(z) then
      local _, q = G.polar(z)
      local t2, g2 = G.angletex(G.angle(q, false), st)
      L[7] = { "\\text{" .. T.say(C, "Länge", "longitude") .. "}", "=\\arg " .. n .. T.eq(g2), gap(t2) }
    end
    st.positive = positive
    return true
  end)
  if not ok then return "?" end
  return T.lines(m, L, count)
end

------------------------------------------------------------------------
-- Kreise und Geraden
------------------------------------------------------------------------
T.known.cplxSphereCircle = known .. ";variable;rays"
T.cmd.cplxSphereCircle = function(_, m, C, a)
  guard("cplxSphereCircle", m, C, function()
    local E = X.conditions(a[1], C, m)
    local far, shapes = {}, {}
    for _, e in ipairs(E) do
      local k = e[1]
      if k.rel ~= "=" or not k.shape or not ({ circle = 1, line = 1, ray = 1 })[k.shape.kind] then fail("'" .. e.src .. "' ist weder Kreis noch Gerade noch Strahl") end
      shapes[#shapes + 1] = k.shape
      if k.shape.kind == "circle" then
        local x, y = G.xy(k.shape.c)
        local r = G.rvalue(k.shape.r)
        for _, v in ipairs { x - r, x + r, y - r, y + r } do far[#far + 1] = v end
      end
    end
    local S = scene(C, m, 1)
    local flat = K.bool(m.plane, true)
    local e = flat and extent(m, far)
    setwidth(S, e)
    local st = gridstep(S, false)
    if st then net(S, 1, "cplx sphere grid", "cplx sphere grid", nil, st)
    elseif S.B.r == 1 then curve(S, 1, "cplx sphere grid", function(t) return { cos(t), sin(t), 0 } end, 0, 2 * pi) end
    if flat then plane(S, e) end
    north(S, 1)
    local n = max(0, min(36, floor(R.num(m.rays, 0))))
    for i, s in ipairs(shapes) do
      local c = S0.shapecurve(s, { x1 = -2, x2 = 2, y1 = -2, y2 = 2 })
      local k = "cplx series " .. (i - 1) % 6 + 1
      if flat then
        curve(S, 1, "cplx plane curve," .. k, function(t) local x, y = c.P(t) return { x, y, 0 } end, c.a, c.b, function(p) return max(abs(p[1]), abs(p[2])) <= e + 1e-9 end, 96)
      end
      curve(S, 3, "cplx sphere curve," .. k, function(t) return S.B.up(c.P(t)) end, c.a, c.b)
      for j = 0, n - 1 do
        local x, y = c.P(c.a + (c.b - c.a) * (j + 0.5) / n)
        local P = S.B.up(x, y)
        if not flat or max(abs(x), abs(y)) <= e then segment(S, 2, "cplx ray", S.B.north, P[3] < 0 and P or { x, y, 0 }) end
      end
      if m.label ~= "none" then
        -- Gleichung an einer sichtbaren Stelle der Kugelkurve
        local best, q, N = -math.huge, nil, S.p(S.B.north)
        for j = 0, 60 do
          local P = S.B.up(c.P(c.a + (c.b - c.a) * j / 60))
          if P and not S.B.hidden(P, S.V.v) then
            local p, o = S.p(P), S.p(S.B.c)
            local d = (p[1] - o[1]) ^ 2 + (p[2] - o[2]) ^ 2 - ((p[1] - N[1]) ^ 2 + (p[2] - N[2]) ^ 2 < 0.8 and 1e3 or 0)
            if d > best then best, q = d, P end
          end
        end
        if q then
          local text = "$" .. E[i].tex .. "$"
          on(S, 3, function()
            local p, o = S.p(q), S.p(S.B.c)
            T.placed(C, "cplx label," .. k .. ",cplx map text", p, S.place(text, E[i].src, tostring(i)), deg(math.atan(p[2] - o[2], p[1] - o[1])), 0.12, text)
          end)
        end
      end
    end
    finish(S)
  end)
end

------------------------------------------------------------------------
-- Abbildungen: zwei Kugeln
------------------------------------------------------------------------
T.known.cplxSphereMap = "model;view;width;grid;north;label;form;blank;pos;dist;variable;points;formula;gap"
T.cmd.cplxSphereMap = function(_, m, C, a)
  guard("cplxSphereMap", m, C, function()
    local V = S0.variable(m)
    local t = S0.read(a[1], C, V)
    local F = X.compile(t)
    local w = Pl.length(m.width or "") or 4.2
    if w <= 0 then fail("width muss positiv sein") end
    local s = m.formula
    if s == nil or s == true or s == "true" then s = "$w=" .. T.treetex(t, C.st) .. "$" elseif s == "none" or s == "false" then s = nil else s = K.stripbraces(s) end
    local gap = Pl.length(m.gap or "") or 3
    local L = type(m.points) == "string" and points(m.points, C) or {}
    local st
    m.model = m.model or "equator"
    for i = 1, 2 do
      local S = scene(C, m, 1, i == 2 and w + gap or 0)
      S.u = w / 2 / S.B.r
      st = st or gridstep(S, true)
      if st then net(S, i, "cplx map line,cplx series 1", "cplx map line,cplx series 2", i == 2 and F or nil, st) end
      north(S, 1)
      for j, z in ipairs(L) do
        local v = z
        if i == 2 then
          local x, y = xy(z)
          if not z.inf then v = S0.calculate(t, z) else
            local P = S.B.up(F(1e9, 0.7e9))
            if P then x, y = S.B.down(P) v = x and G.new(floor(x * 1e6 + 0.5) / 1e6 + 0.0, floor(y * 1e6 + 0.5) / 1e6 + 0.0) or inf end
          end
          if v == inf then v = { inf = true } elseif v then v = G.new(v.re, v.im) end
          if v then v.letter, v.tag = z.letter, z.tag end
        end
        if v then
          dot(S, i == 1 and 1 or 3, S.B.up(xy(v)), z.tag .. (i == 2 and "'" or ""), "cplx series 3", caption(v, C, m, i == 2), { (z.letter or tostring(j)) .. (i == 2 and "'" or ""), tostring(j) })
        end
      end
      local plain = m.blank
      m.blank = nil
      finish(S)
      m.blank = plain
      if i == 1 then
        local A, E = { w / 2 + 0.35, 0 }, { w / 2 + gap - 0.35, 0 }
        C.o:stage(1)
        C.o:line("cplx map arrow", A, E)
        if s then T.along(C, "cplx map label", A, E, S.place(s, "formula"), "above", 0.02, s) end
      end
    end
    T.parts.hide({ C = C, m = m }, 1)
  end)
end

------------------------------------------------------------------------
-- Farbbild auf der Kugel
------------------------------------------------------------------------
T.known.cplxSphereDomain = "view;width;grid;north;label;pos;dist;variable;coloring;resolution;zeros"
T.cmd.cplxSphereDomain = function(q, m, C, a)
  guard("cplxSphereDomain", m, C, function()
    local t = S0.read(a[1], C, S0.variable(m))
    local F = X.compile(t)
    local S = scene(C, m, 1)
    setwidth(S)
    if not m.width then S.u = 2.5 end
    local file = Co.pngname(C)
    local n = max(16, floor(2 * S.u * max(5, min(400, R.num(m.resolution, 60)))))
    Dc.ball(file, n, F, S.V, function(x, y, z) return S.B.down { x, y, z } end, Co.coloring(m, "cplxSphereDomain", "smooth"), q.bw)
    C.o:stage(1)
    Co.put(C, file, -S.u, -S.u, S.u, S.u)
    local st = gridstep(S, false)
    if st then net(S, 1, "cplx sphere grid", "cplx sphere grid", nil, st) end
    for i = #S.items, 1, -1 do if S.items[i].back then table.remove(S.items, i) end end
    if not S.B.hidden(S.B.north, S.V.v) then north(S, 2) end
    if K.bool(m.zeros, true) then
      local n1, n2 = 0, 0
      for _, e in ipairs(Co.zeros(t, F, C.st, not S0.rational(t) and { -8, 8, -8, 8 } or nil)) do
        local P = S.B.up(e.x, e.y)
        local name
        if e.m > 0 then n1 = n1 + 1 name = "z" .. n1 else n2 = n2 + 1 name = "p" .. n2 end
        if not S.B.hidden(P, S.V.v) then
          on(S, 2, function(o)
            local p = S.p(P)
            o:node(e.m > 0 and "cplx zero" or "cplx pole mark", p, "")
            o:coordinate(C.name .. "-" .. name, p)
            local s = m.label
            if s and s ~= "none" then
              local v, good = Co.label(e, C.st)
              local text = s == "order" and "$" .. abs(e.m) .. "$" or T.caption(s, name:sub(1, 1) .. "_{" .. name:sub(2) .. "}", v, good)
              T.placed(C, "cplx label,cplx map text", p, S.place(text, name), "above right", 0.08, text)
            end
          end)
        end
      end
    end
    finish(S, true)
  end)
end
end
