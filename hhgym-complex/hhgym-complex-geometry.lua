-- hhgym-complex-geometry.lua -- Bibliothek geometry: Ortsmengen, Gebiete, Figuren, Abbildungen az+b
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   T.condition(text, C) -> Liste von Bedingungen { rel, L, R, shape=, g= }   "1<=|z-i|<2" ergibt zwei
--     rel: "=", "<", "<=";  L - R < 0 heisst erfuellt;  c.f(x, y) = Wert von L - R (arg: siehe wedge)
--     shape: { kind="circle", c=, r= }, "line" (px+qy=d), "ray" (a, w), "point", "empty", "plane",
--            "conic" (Brennpunkte a, b), "arc" (arg eines Quotienten), "curve" (nur als Zahlenwerte)
-- Bilder: cplxLocus, cplxRegion, cplxFigure, cplxTransform;  Text: cplxDescribe
-- Figuren sind Listen wie "A=0, B=3, 1+2i" oder die Woerter square, triangle, flag, F
return function(T)
local K, D, R, G, Pl, warn = T.K, T.D, T.R, T.G, T.Pl, T.warn
local E = T.parts
local pt, at, hide = E.pt, E.at, E.hide
local abs, min, max, cos, sin, rad, floor, ceil, sqrt = math.abs, math.min, math.max, math.cos, math.sin, math.rad, math.floor, math.ceil, math.sqrt
local value, new = G.rvalue, G.new
local function fail(s) error({ s }, 0) end
local function guarded(cmd, f)
  local ok, v, w = pcall(f)
  if ok then return v, w end
  if type(v) ~= "table" then error(v, 0) end
  warn("\\" .. cmd .. ": " .. v[1])
end

------------------------------------------------------------------------
-- Terme auswerten
------------------------------------------------------------------------
-- a z + b genau, oder nil (auch a conj(z) + b: dritter Wert true)
local function linear(t)
  if t.op == "num" then return new(0), t.z end
  if t.op == "var" then return new(1), new(0) end
  if t.op == "fun" then
    if t[1] ~= "conj" then return nil end
    local a, b, c = linear(t[2])
    if not a then return nil end
    if G.iszero(a) then return a, G.conj(b) end
    return G.conj(a), G.conj(b), not c
  end
  if t.op == "pow" then
    local a, b, c = linear(t[1])
    if a and t[2] == 1 then return a, b, c end
    if a and G.iszero(a) then return a, G.pow(b, t[2]) end
    return nil
  end
  local a, b, c
  for i, e in ipairs(t) do
    local u, v, w = linear(e[2])
    if not u then return nil end
    if t.op == "sum" then
      if e[1] < 0 then u, v = G.neg(u), G.neg(v) end
      if not a then a, b, c = u, v, w
      else
        if not G.iszero(a) and not G.iszero(u) and (c or false) ~= (w or false) then return nil end
        if G.iszero(a) then c = w end
        a, b = G.add(a, u), G.add(b, v)
      end
    elseif not a then a, b, c = u, v, w
    elseif e[1] then
      if not G.iszero(u) then return nil end
      if G.iszero(v) then fail("Division durch 0") end
      a, b = G.div(a, v), G.div(b, v)
    else
      if not G.iszero(a) and not G.iszero(u) then return nil end
      if G.iszero(a) then a, b, c = G.mul(b, u), G.mul(b, v), w else a, b = G.mul(a, v), G.mul(b, v) end
    end
  end
  return a, b, c
end
-- Funktion (x, y) -> Realteil, Imaginaerteil
local function compile(t)
  if t.op == "num" then local a, b = G.xy(t.z) return function() return a, b end end
  if t.op == "var" then return function(x, y) return x, y end end
  if t.op == "fun" then
    local f, k = compile(t[2]), t[1]
    if k == "arg" then fail("arg steht allein auf einer Seite, wie arg(z-1)=60") end
    if k == "conj" then return function(x, y) local a, b = f(x, y) return a, -b end end
    if k == "abs" then return function(x, y) local a, b = f(x, y) return sqrt(a * a + b * b), 0 end end
    if k == "re" then return function(x, y) return (f(x, y)), 0 end end
    if T.cfun[k] then local g, n = T.cfun[k], t.n return function(x, y) local a, b = f(x, y) return g(a, b, n) end end
    return function(x, y) local _, b = f(x, y) return b, 0 end
  end
  local function inv(a, b) local q = max(a * a + b * b, 1e-300) return a / q, -b / q end
  if t.op == "pow" then
    local f, n = compile(t[1]), abs(t[2])
    return function(x, y)
      local a, b = f(x, y)
      local u, v = 1, 0
      for _ = 1, n do u, v = u * a - v * b, u * b + v * a end
      if t[2] < 0 then return inv(u, v) end
      return u, v
    end
  end
  local F = {}
  for i, e in ipairs(t) do F[i] = { e[1], compile(e[2]) } end
  if t.op == "sum" then
    return function(x, y)
      local u, v = 0, 0
      for i = 1, #F do local a, b = F[i][2](x, y) u, v = u + F[i][1] * a, v + F[i][1] * b end
      return u, v
    end
  end
  return function(x, y)
    local u, v = 1, 0
    for i = 1, #F do
      local a, b = F[i][2](x, y)
      if F[i][1] then a, b = inv(a, b) end
      u, v = u * a - v * b, u * b + v * a
    end
    return u, v
  end
end
local function hasarg(t)
  if t.op == "fun" and t[1] == "arg" then return true end
  if t.op == "fun" then return hasarg(t[2]) end
  if t.op == "pow" then return hasarg(t[1]) end
  if t.op == "sum" or t.op == "prod" then for _, e in ipairs(t) do if hasarg(e[2]) then return true end end end
  return false
end

------------------------------------------------------------------------
-- Welche Menge ist es?
------------------------------------------------------------------------
-- reeller Term als p x + q y + d + Summe k |z - a|, alles genau; sonst nil
local function realform(t, f, F)
  local function plus(z) F.d = G.radd(F.d, G.rmul(f, z)) end
  if t.op == "num" then
    if not G.riszero(t.z.im) then return false end
    plus(t.z.re)
    return true
  elseif t.op == "fun" then
    local a, b, c = linear(t[2])
    if not a then return false end
    if t[1] == "abs" then
      local r = G.polar(a)
      if G.iszero(a) then plus((G.polar(b))) return true end
      local s = G.neg(G.div(b, a))
      if c then s = G.conj(s) end
      local k = G.rmul(f, r)
      for _, e in ipairs(F) do                                  -- gleiche Betraege zusammenfassen
        local x, y = G.xy(G.sub(e.a, s))
        if abs(x) + abs(y) < 1e-12 then e.k = G.radd(e.k, k) return true end
      end
      F[#F + 1] = { k = k, a = s }
      return true
    elseif t[1] == "re" or t[1] == "im" then
      -- Re(a z) = ax x - ay y, Im(a z) = ay x + ax y; bei conj(z) mit -y
      local p, q = a.re, G.rneg(a.im)
      if t[1] == "im" then p, q = a.im, a.re end
      if c then q = G.rneg(q) end
      F.p, F.q = G.radd(F.p, G.rmul(f, p)), G.radd(F.q, G.rmul(f, q))
      plus(t[1] == "re" and b.re or b.im)
      return true
    end
    return false
  elseif t.op == "sum" then
    for _, e in ipairs(t) do if not realform(e[2], e[1] < 0 and G.rneg(f) or f, F) then return false end end
    return true
  elseif t.op == "prod" then
    local rest
    for _, e in ipairs(t) do
      local a, b = linear(e[2])
      if a and G.iszero(a) and G.riszero(b.im) then
        if e[1] and G.iszero(b) then fail("Division durch 0") end
        f = e[1] and G.rdiv(f, b.re) or G.rmul(f, b.re)
      elseif rest or e[1] then return false
      else rest = e[2] end
    end
    if rest then return realform(rest, f, F) end
    plus(G.real(1))
    return true
  end
  return false
end
local function shape(t)
  local F = { p = G.real(0), q = G.real(0), d = G.real(0) }
  if not realform(t, G.real(1), F) then return { kind = "curve" } end
  local L = {}
  for _, e in ipairs(F) do if not G.riszero(e.k) then L[#L + 1] = e end end
  local flat = G.riszero(F.p) and G.riszero(F.q)
  if #L == 0 then
    if flat then return { kind = G.riszero(F.d) and "plane" or "empty" } end
    return { kind = "line", p = F.p, q = F.q, d = G.rneg(F.d) }
  elseif #L == 1 and flat then
    local r = G.rneg(G.rdiv(F.d, L[1].k))
    if G.riszero(r) then return { kind = "point", c = L[1].a } end
    if value(r) < 0 then return { kind = "empty" } end
    return { kind = "circle", c = L[1].a, r = r, sign = value(L[1].k) > 0 and 1 or -1 }
  elseif #L == 1 then
    return { kind = "conic", a = L[1].a }
  elseif #L == 2 and flat then
    local a, b = L[1], L[2]
    local ka, kb = value(a.k), value(b.k)
    if G.riszero(F.d) then
      if ka * kb > 0 then return { kind = "empty" } end
      local q = G.rneg(G.rdiv(b.k, a.k))                        -- |z-a| = q |z-b|
      local s = G.rmul(q, q)
      if G.riszero(G.rsub(s, G.real(1))) then                   -- Mittelsenkrechte
        local d = G.sub(b.a, a.a)
        local function sq(z) return G.radd(G.rmul(z.re, z.re), G.rmul(z.im, z.im)) end
        return { kind = "line", p = d.re, q = d.im, d = G.rmul(G.rsub(sq(b.a), sq(a.a)), G.rdiv(G.real(1), G.real(2))), a = a.a, b = b.a }
      end
      local n = new(G.rsub(G.real(1), s))
      local c = G.div(G.sub(a.a, G.mul(new(s), b.a)), n)
      local r = G.rdiv(G.rmul(q, (G.polar(G.sub(a.a, b.a)))), n.re)
      if value(r) < 0 then r = G.rneg(r) end
      return { kind = "circle", c = c, r = r, a = a.a, b = b.a, sign = (value(s) < 1 and 1 or -1) * (ka > 0 and 1 or -1) }
    end
    local dist = value((G.polar(G.sub(a.a, b.a))))
    if abs(ka - kb) < 1e-12 then                                -- |z-a| + |z-b| = s
      local s = -value(F.d) / ka
      if s < dist - 1e-12 then return { kind = "empty" } end
      if s < dist + 1e-12 then return { kind = "curve" } end
      return { kind = "conic", a = a.a, b = b.a, s = G.rneg(G.rdiv(F.d, a.k)), name = "ellipse" }
    elseif abs(ka + kb) < 1e-12 then
      local s = -value(F.d) / ka
      if abs(s) > dist + 1e-12 then return { kind = "empty" } end
      return { kind = "conic", a = a.a, b = b.a, s = G.rneg(G.rdiv(F.d, a.k)), name = "hyperbola" }
    end
  end
  return { kind = "curve" }
end

------------------------------------------------------------------------
-- Bedingungen lesen
------------------------------------------------------------------------
local function normal(s)
  s = s:gsub("\\leqslant%f[%A]", "<="):gsub("\\leq?%f[%A]", "<="):gsub("\\geqslant%f[%A]", ">="):gsub("\\geq?%f[%A]", ">=")
    :gsub("\\lt%f[%A]", "<"):gsub("\\gt%f[%A]", ">"):gsub("≤", "<="):gsub("≥", ">=")
  return s
end
local function angleof(s, C)                                    -- 60, 60°, pi/3 -> genauer Winkel in Grad
  local t = G.prepare(s)
  local deg = t:find("°") or t:find("pi") or t:find("π") or C.st.unit ~= "rad"
  local sign = K.trim(t):match("^%-[%d%.]+$") and -1 or 1
  local z, err = G.parse(deg and "cis(" .. t .. ")" or t, C.names)
  if not z then fail(err) end
  if deg and t:find("^%s*%-?[%d%.]+%s*$") then z = G.parse(t, C.names) return z.re end   -- auch 360
  if not deg then return G.real(math.deg(value(z.re))) end
  local w = select(2, G.polar(z)) or G.real(0)
  if K.trim(t):sub(1, 1) == "-" and value(w) > 0 then w = G.rsub(w, G.real(360)) end
  return w
end
-- arg-Seite: arg(u) oder arg(u)-arg(v) -> Term u oder u/v
local function argument(t)
  if t.op == "fun" and t[1] == "arg" then return t[2] end
  if t.op == "sum" and #t == 2 and t[1][1] > 0 and t[2][1] < 0 then
    local a, b = argument(t[1][2]), argument(t[2][2])
    if a and b then return { op = "prod", { false, a }, { true, b } } end
  end
  fail("arg gibt es nur wie in arg(z-1)=60 oder arg(z-1)-arg(z+1)=90")
end
local function condition(src, C, V)
  local s = normal(src)
  local parts, rels, from = {}, {}, 1
  local p = 1
  while true do
    local a, b, r = s:find("([<>=]=?)", p)
    if not a then break end
    parts[#parts + 1], rels[#rels + 1] = s:sub(from, a - 1), r == "==" and "=" or r == "=<" and "<=" or r
    from, p = b + 1, b + 1
  end
  parts[#parts + 1] = s:sub(from)
  if #rels == 0 then fail("'" .. K.trim(src) .. "': Gleichung oder Ungleichung erwartet, wie |z-1|=2") end
  local isarg, trees = false, {}
  for i, u in ipairs(parts) do
    local t, err = T.tree(u, C.names, V)
    if not t and not u:find("[°π]") then fail(err) end
    trees[i] = t
    if t and hasarg(t) then isarg = true end
  end
  local out = {}
  for i, r in ipairs(rels) do
    local a, b, ta, tb = trees[i], trees[i + 1], parts[i], parts[i + 1]
    if r:sub(1, 1) == ">" then a, b, ta, tb, r = b, a, tb, ta, r:gsub(">", "<") end
    local c = { rel = r, src = K.trim(src) }
    if isarg then
      local left = a and hasarg(a)
      local right = b and hasarg(b)
      local u = left and right and { op = "prod", { false, argument(a) }, { true, argument(b) } } or argument(left and a or b)
      local w = left and right and G.real(0) or angleof(left and tb or ta, C)
      local lo = C.st.positive and 0 or -180
      if not C.st.positive and value(w) > 180 + 1e-9 or C.st.positive and (value(w) < 0 or value(w) > 360) then
        if r == "=" then w = G.angle(w, C.st.positive) else fail("Winkel ausserhalb von " .. (C.st.positive and "0 bis 360" or "-180 bis 180") .. " Grad: " .. src) end
      end
      c.arg, c.u, c.w, c.below = true, compile(u), value(w), left or r == "="       -- below: arg < w
      if left and right and r ~= "=" then fail("arg auf beiden Seiten geht nur bei Gleichungen") end
      local la, lb, lc = linear(u)
      if la and G.iszero(la) then fail("'" .. src .. "' enthaelt kein " .. V) end
      if la and not lc then
        c.shape = { kind = "ray", a = G.neg(G.div(lb, la)), w = G.angle(G.rsub(w, select(2, G.polar(la))), C.st.positive), turn = value(select(2, G.polar(la))) }
      else c.shape = { kind = "arc" } end
      -- Winkelfeld von f1 bis f2 als Schnitt oder Vereinigung zweier Halbebenen; innen negativ
      if r ~= "=" then
        local f1, f2 = c.below and lo or c.w, c.below and c.w or lo + 360
        c.f1, c.f2 = f1, f2
        local c1, s1, c2, s2 = cos(rad(f1)), sin(rad(f1)), cos(rad(f2)), sin(rad(f2))
        local wide = f2 - f1 > 180
        c.f = function(x, y)
          local p1, q1 = c.u(x, y)
          local g1, g2 = -(q1 * c1 - p1 * s1), q1 * c2 - p1 * s2
          return wide and min(g1, g2) or max(g1, g2)
        end
      end
    else
      if not a or not b then fail("'" .. src .. "' ist nicht zu lesen") end
      local t = { op = "sum", { 1, a }, { -1, b } }
      local f, g = compile(a), compile(b)
      -- Vergleiche brauchen reelle Seiten
      for _, h in ipairs { f, g } do
        for _, q in ipairs { { 0.37, 1.21 }, { -1.13, 0.71 } } do
          local _, y = h(q[1], q[2])
          if abs(y) > 1e-9 then
            fail("'" .. K.trim(src) .. "': beide Seiten muessen reell sein, zum Beispiel |z|, re(z), im(z) oder arg(z)")
          end
        end
      end
      c.f = function(x, y) return f(x, y) - g(x, y) end
      c.shape = shape(t)
    end
    out[#out + 1] = c
  end
  return out
end
-- Formel der Bedingung
local function condtex(src, C, V)
  local s = normal(src)
  local st = {}
  for k, v in pairs(C.st) do st[k] = v end
  st.var = T.nametex(V)
  local out, from = "", 1
  local isarg = s:find("arg") ~= nil
  local function side(u)
    local t = T.tree(u, C.names, V)
    if isarg and not (t and hasarg(t)) then return (G.angletex(angleof(u, C), setmetatable({ raw = true }, { __index = st }))) end
    return t and (T.treetex(t, st)) or u
  end
  for a, r, b in s:gmatch("()([<>=]=?)()") do
    out = out .. side(s:sub(from, a - 1)) .. (({ ["<="] = "\\leq ", [">="] = "\\geq " })[r] or r:sub(1, 1))
    from = b
  end
  return out .. side(s:sub(from))
end
local function conditions(src, C, m)
  local V = type(m.variable) == "string" and m.variable or "z"
  local L, all = {}, {}
  for _, s in ipairs(K.splittop(K.stripbraces(src))) do
    if K.trim(s) ~= "" then
      local e = condition(s, C, V)
      e.tex = condtex(s, C, V)
      e.src = K.trim(s)
      L[#L + 1] = e
      for _, c in ipairs(e) do all[#all + 1] = c end
    end
  end
  if #L == 0 then fail("keine Bedingung angegeben") end
  return L, all
end
T.condition = conditions

------------------------------------------------------------------------
-- Ausschnitt und Kurven
------------------------------------------------------------------------
local function windowpoints(all, pts)
  local bounded
  for _, c in ipairs(all) do
    local s = c.shape
    if s.kind == "circle" then
      local x, y = G.xy(s.c)
      local r = value(s.r)
      for _, p in ipairs { { x - r, y - r }, { x + r, y + r } } do pts[#pts + 1] = p end
      bounded = true
    elseif s.kind == "point" then pts[#pts + 1] = pt(s.c)
    elseif s.kind == "conic" then
      local p, q = pt(s.a), s.b and pt(s.b) or pt(s.a)
      local e = s.name == "ellipse" and value(s.s) / 2 or max(1, sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2))
      local x, y = (p[1] + q[1]) / 2, (p[2] + q[2]) / 2
      pts[#pts + 1], pts[#pts + 2] = { x - e, y - e }, { x + e, y + e }
      bounded = true
    elseif s.kind == "line" then
      local p, q, d = value(s.p), value(s.q), value(s.d)
      local n = p * p + q * q
      pts[#pts + 1] = { p * d / n, q * d / n }
      for _, z in ipairs { s.a or false, s.b or false } do if z then pts[#pts + 1] = pt(z) end end
    elseif s.kind == "ray" then
      pts[#pts + 1] = pt(s.a)
    end
  end
  -- nur Geraden und Strahlen: genug Platz ringsum
  if not bounded then
    local r = 2
    for _, p in ipairs(pts) do r = max(r, 1.5 * abs(p[1]), 1.5 * abs(p[2])) end
    pts[#pts + 1], pts[#pts + 2] = { -r, -r }, { r, r }
  end
  return pts
end
-- Gerade durch p mit Richtung w (Grad) im Ausschnitt; ray: nur vorwaerts
local function through(V, p, w, ray)
  local dx, dy = cos(rad(w)), sin(rad(w))
  local lo, hi = ray and 0 or -math.huge, math.huge
  for _, e in ipairs { { p[1], dx, V.x1, V.x2 }, { p[2], dy, V.y1, V.y2 } } do
    if abs(e[2]) < 1e-12 then
      if e[1] < e[3] - 1e-9 or e[1] > e[4] + 1e-9 then return nil end
    else
      local s, t = (e[3] - e[1]) / e[2], (e[4] - e[1]) / e[2]
      lo, hi = max(lo, min(s, t)), min(hi, max(s, t))
    end
  end
  if hi - lo < 1e-9 then return nil end
  local L = {}
  for i = 0, 120 do local t = lo + (hi - lo) * i / 120 L[#L + 1] = { p[1] + t * dx, p[2] + t * dy } end
  L.straight = true
  return L
end
local function raster(V)
  local h = max(V.x2 - V.x1, V.y2 - V.y1) / 150
  return ceil((V.x2 - V.x1) / h - 1e-6), ceil((V.y2 - V.y1) / h - 1e-6)
end
-- Linienzuege der Kurve L = R; bei arg der Strahl zum Winkel w
local function curves(c, V, w)
  local s = c.shape
  if s.kind == "circle" then
    local x, y = G.xy(s.c)
    local r = value(s.r)
    local L = { closed = true }
    for i = 0, 240 do L[i + 1] = { x + r * cos(i * math.pi / 120), y + r * sin(i * math.pi / 120) } end
    return { L }
  elseif s.kind == "line" then
    local p, q, d = value(s.p), value(s.q), value(s.d)
    local n = p * p + q * q
    return { through(V, { p * d / n, q * d / n }, math.deg(math.atan(p, -q))) }
  elseif s.kind == "ray" then
    return { through(V, pt(s.a), (w or c.w) - s.turn, true) }
  elseif s.kind == "point" or s.kind == "empty" or s.kind == "plane" then return {}
  end
  local nx, ny = raster(V)
  local f, keep = c.f, nil
  if c.arg then
    local c1, s1 = cos(rad(w or c.w)), sin(rad(w or c.w))
    f = function(x, y) local a, b = c.u(x, y) return b * c1 - a * s1, a * c1 + b * s1 end
    keep = function(e) return e > 0 end
  end
  -- leicht verschobenes Raster: Pole und Symmetrieachsen liegen nicht auf Gitterpunkten
  local ex, ey = (V.x2 - V.x1) * 1.7e-5, (V.y2 - V.y1) * 2.3e-5
  local L = D.contour(f, V.x1 - ex, V.x2 + 2 * ex, V.y1 - 2 * ey, V.y2 + ey, nx, ny, keep)
  for _, l in ipairs(L) do if l.closed then l[#l + 1] = l[1] end end
  return L
end
local function draw(S, style, L)
  local P = {}
  if L.straight then P = { at(S, L[1]), at(S, L[#L]) } else for i, p in ipairs(L) do P[i] = at(S, p) end end
  S.C.o:poly(style, P)
end
-- Mittelpunkt, Radius, Brennpunkte
local function marks(S, s, k, stage, n)
  local C, o, m = S.C, S.C.o, S.m
  local function dot(z, key, side)
    local p = pt(z)
    if p[1] < C.V.x1 - 1e-9 or p[1] > C.V.x2 + 1e-9 or p[2] < C.V.y1 - 1e-9 or p[2] > C.V.y2 + 1e-9 then return end
    o:node("cplx center,cplx series " .. k, at(S, p), "")
    o:coordinate(C.name .. "-" .. key .. n, at(S, p))
    if abs(p[1]) + abs(p[2]) > 1e-9 then
      local t = "$" .. G.tex(z, C.st) .. "$"
      T.placed(C, "cplx label,cplx series " .. k, at(S, p), S.place(t, key .. n), side or p[2] < 0 and "below right" or "above right", 0.08, t)
    end
  end
  if not K.bool(m.center, true) then return end
  o:stage(stage)
  if s.kind == "circle" then
    dot(s.c, "center", K.bool(m.radius, false) and "below" or nil)
    if s.a then dot(s.a, "a") dot(s.b, "b") end
    if m.radius and m.radius ~= "false" then
      local p, r = pt(s.c), value(s.r)
      local w = rad(50 + 35 * (n - 1))
      local q = { p[1] + r * cos(w), p[2] + r * sin(w) }
      o:line("cplx radius,cplx series " .. k, at(S, p), at(S, q))
      local v, ok = G.rtex(s.r, C.st)
      local t = T.caption(m.radius, "r", v, ok)
      if t then T.along(C, "cplx label,cplx series " .. k, at(S, p), at(S, q), S.place(t, "radius" .. n), "above left", 0.05, t) end
    end
  elseif s.a and s.kind ~= "ray" then
    dot(s.a, "a")
    if s.b then dot(s.b, "b") end
  end
end

------------------------------------------------------------------------
-- \cplxLocus
------------------------------------------------------------------------
local shared = ";variable;label;center;radius;blank;pos;dist"
T.known.cplxLocus = T.planekeys .. shared
T.cmd.cplxLocus = function(_, m, C, a)
  local L, all = guarded("cplxLocus", function() return conditions(a[1], C, m) end)
  if not L then T.plane(C, m) return end
  T.plane(C, m, windowpoints(all, { { 0, 0 } }))
  local S = { C = C, m = m, place = T.places(m), u = C.V.u }
  local o, V = C.o, C.V
  if not (K.bool(m.blank, false) and not C.sol) then
    for i, e in ipairs(L) do
      local k = (i - 1) % 6 + 1
      local c = e[1]
      if #e > 1 or c.rel ~= "=" then warn("\\cplxLocus: '" .. e.src .. "' ist eine Ungleichung; dafuer gibt es \\cplxRegion") end
      local s = c.shape
      if s.kind == "empty" then warn("\\cplxLocus: '" .. e.src .. "' hat keine Loesung") end
      if s.kind == "plane" then warn("\\cplxLocus: '" .. e.src .. "' gilt fuer jede Zahl") end
      o:stage(2 * i)
      local best
      T.clip(C, function()
        o:stage(2 * i)
        for _, l in ipairs(curves(c, V)) do
          draw(S, "cplx locus,cplx series " .. k, l)
          if not best or #l > #best then best = l end
        end
      end)
      o:stage(2 * i)
      if s.kind == "ray" then
        o:node("cplx series " .. k .. ",cplx open point", at(S, pt(s.a)), "")
        o:coordinate(C.name .. "-start" .. i, at(S, pt(s.a)))
      elseif s.kind == "point" then o:node("cplx point,cplx series " .. k, at(S, pt(s.c)), "") end
      local v = m.label
      if v == nil and #L > 1 then v = "equation" end
      if v == "name" or v == "true" then v = "equation" end
      if v == true then v = "equation" end
      if v and v ~= "none" and v ~= "false" and (best or s.kind == "point") then
        local t = v == "equation" and "$" .. e.tex .. "$" or K.stripbraces(v)
        local P = {}
        for j, p in ipairs(best or { pt(s.c), pt(s.c) }) do P[j] = at(S, p) end
        local pl = S.place(t, tostring(i), e.src)
        if s.kind == "circle" then                              -- aussen am Kreis
          local x, y = G.xy(s.c)
          local w = 315 - 90 * (i - 1)
          local r = value(s.r)
          if pl and pl.at then T.along(C, "cplx label,cplx series " .. k, P[1], P[1], pl, w, 0.08, t)
          else T.placed(C, "cplx label,cplx series " .. k, at(S, { x + r * cos(rad(w)), y + r * sin(rad(w)) }), pl, w, 0.05, t) end
        else
          local n, anchor = Pl.curve(pl, P, 0.8, nil, 0.1)
          o:node("cplx label,cplx series " .. k .. ", anchor=" .. anchor, n, t)
        end
      end
      marks(S, s, k, 2 * i + 1, i)
    end
  end
end

------------------------------------------------------------------------
-- \cplxRegion
------------------------------------------------------------------------
-- konvexes Vieleck {x, y, ..} auf f <= 0 beschraenken (Werte in den Ecken, linear)
local function cutpoly(P, f)
  local out, n = {}, #P
  local v = {}
  for i = 1, n do v[i] = f(P[i][1], P[i][2]) end
  for i = 1, n do
    local j = i % n + 1
    if v[i] <= 0 then out[#out + 1] = P[i] end
    if (v[i] <= 0) ~= (v[j] <= 0) then
      local s = v[i] / (v[i] - v[j])
      out[#out + 1] = { P[i][1] + s * (P[j][1] - P[i][1]), P[i][2] + s * (P[j][2] - P[i][2]) }
    end
  end
  return out
end
-- Flaeche als ein Pfad: volle Zeilenstuecke und zugeschnittene Randzellen
local function area(S, conds, body)
  local V, o = S.C.V, S.C.o
  local nx, ny = raster(V)
  local hx, hy = (V.x2 - V.x1) / nx, (V.y2 - V.y1) / ny
  local val = {}
  for q, c in ipairs(conds) do
    val[q] = {}
    for j = 0, ny do for i = 0, nx do val[q][j * (nx + 1) + i] = c.f(V.x1 + i * hx, V.y1 + j * hy) <= 0 end end
  end
  local function put(P)
    if #P < 3 then return end
    local L = {}
    for i, p in ipairs(P) do L[i] = at(S, p) end
    body[#body + 1] = o:runstr(L) .. "\\cplxZ%\n"
  end
  for j = 0, ny - 1 do
    local y1, y2 = V.y1 + j * hy, V.y1 + (j + 1) * hy
    local from
    local function flush(i)
      if from then put { { V.x1 + from * hx, y1 }, { V.x1 + i * hx, y1 }, { V.x1 + i * hx, y2 }, { V.x1 + from * hx, y2 } } end
      from = nil
    end
    for i = 0, nx - 1 do
      local full, none = true, false
      local w = j * (nx + 1) + i
      for q = 1, #conds do
        local t = val[q]
        local a, b, c, d = t[w], t[w + 1], t[w + nx + 1], t[w + nx + 2]
        if not (a and b and c and d) then full = false end
        if not (a or b or c or d) then none = true break end
      end
      if full then from = from or i
      else
        flush(i)
        if not none then
          local x1, x2 = V.x1 + i * hx, V.x1 + (i + 1) * hx
          local P = { { x1, y1 }, { x2, y1 }, { x2, y2 }, { x1, y2 } }
          for _, c in ipairs(conds) do P = cutpoly(P, c.f) if #P < 3 then break end end
          put(P)
        end
      end
    end
    flush(nx)
  end
end
-- Teile des Zugs l, fuer die ok(x, y) gilt; Enden halbiert
local function pieces(l, ok)
  local out, cur = {}, nil
  local function edge(p, q)                                     -- ok(p), nicht ok(q)
    for _ = 1, 30 do
      local h = { (p[1] + q[1]) / 2, (p[2] + q[2]) / 2 }
      if ok(h[1], h[2]) then p = h else q = h end
    end
    return p
  end
  local last
  for _, p in ipairs(l) do
    local now = ok(p[1], p[2])
    if now then
      if not cur then cur = {} out[#out + 1] = cur if last then cur[1] = edge(p, last) end end
      cur[#cur + 1] = p
    elseif cur then cur[#cur + 1] = edge(cur[#cur], p) cur = nil end
    last = p
  end
  for _, c in ipairs(out) do c.straight = l.straight end
  return out
end
T.known.cplxRegion = T.planekeys .. shared .. ";union;boundary"
T.cmd.cplxRegion = function(_, m, C, a)
  local L, all = guarded("cplxRegion", function() return conditions(a[1], C, m) end)
  if not L then T.plane(C, m) return end
  T.plane(C, m, windowpoints(all, { { 0, 0 } }))
  local S = { C = C, m = m, place = T.places(m), u = C.V.u }
  local o, V = C.o, C.V
  local union = K.bool(m.union, false)
  if K.bool(m.blank, false) and not C.sol then return end
  for _, c in ipairs(all) do
    if c.rel == "=" then warn("\\cplxRegion: '" .. c.src .. "' ist eine Gleichung; dafuer gibt es \\cplxLocus") return end
  end
  local groups = union and L or { all }
  T.clip(C, function()
    o:stage(2)
    local body = {}
    for _, g in ipairs(groups) do area(S, g, body) end
    if #body > 0 then o:path("cplx region,cplx series 1", table.concat(body)) end
    if not K.bool(m.boundary, true) then return end
    o:stage(3)
    local eps = 1e-7 * max(V.x2 - V.x1, V.y2 - V.y1)
    for gi, g in ipairs(groups) do
      for ci, c in ipairs(g) do
        local function ok(x, y)
          for i, d in ipairs(g) do if i ~= ci and d.f(x, y) > eps then return false end end
          if union then                                         -- nicht im Inneren der anderen Gebiete
            for i, h in ipairs(groups) do
              if i ~= gi then
                local inside = true
                for _, d in ipairs(h) do if d.f(x, y) > -eps then inside = false break end end
                if inside then return false end
              end
            end
          end
          return true
        end
        local function edge(solid, w, nudge)                    -- nudge: ein wenig ins Winkelfeld hinein pruefen
          local test = ok
          if nudge and c.shape.kind == "ray" then
            local p, u, v = pt(c.shape.a), cos(nudge * 1e-4), sin(nudge * 1e-4)
            test = function(x, y)
              x, y = x - p[1], y - p[2]
              return ok(p[1] + x * u - y * v, p[2] + x * v + y * u)
            end
          end
          for _, l in ipairs(curves(c, V, w)) do
            for _, q in ipairs(pieces(l, test)) do
              if #q > 1 then draw(S, (solid and "cplx boundary" or "cplx open boundary") .. ",cplx series 1", q) end
            end
          end
        end
        if c.arg then
          -- die Seite zum Winkel w und die Seite, an der die Winkel beginnen
          local positive = C.st.positive
          if c.w > c.f1 + 1e-9 or not c.below then edge(c.rel == "<=", c.w) end
          local other = c.below and c.f1 or c.f2
          if abs(other - c.w) % 360 > 1e-9 then edge((c.below and positive) or (not c.below and not positive), other, c.below and 1 or -1) end
        else edge(c.rel == "<=") end
      end
    end
  end)
  local n = 0
  for _, c in ipairs(all) do n = n + 1 marks(S, c.shape, 1, 4, n) end
  local v = m.label
  if v and v ~= "none" and v ~= "false" then
    local t = v
    if v == true or v == "true" or v == "name" or v == "equation" then
      t = {}
      for i, e in ipairs(L) do t[i] = e.tex end
      t = "$" .. table.concat(t, union and "\\ \\vee\\ " or "\\ \\wedge\\ ") .. "$"
    else t = K.stripbraces(v) end
    o:stage(4)
    T.placed(C, "cplx label,cplx series 1", { V.x1 * V.u, V.y2 * V.u }, S.place(t, "region"), "below right", 0.1, t)
  end
end

------------------------------------------------------------------------
-- \cplxDescribe: die Menge in Worten
------------------------------------------------------------------------
-- Menge einer Gleichung
local function words(s, C)
  local st = C.st
  local function M(s) return "\\ensuremath{" .. s .. "}" end
  local function z(x) return M((G.tex(x, st))) end
  local function r(x) return M((G.rtex(x, st))) end
  local function say(de, en) return C.lang == "de" and de or en end
  local t
  if s.kind == "circle" then
    t = say("Kreis um " .. z(s.c) .. " mit Radius " .. r(s.r), "circle about " .. z(s.c) .. " with radius " .. r(s.r))
    if s.a then t = t .. say(" (Apolloniuskreis zu " .. z(s.a) .. " und " .. z(s.b) .. ")", " (circle of Apollonius of " .. z(s.a) .. " and " .. z(s.b) .. ")") end
  elseif s.kind == "line" and s.a then t = say("Mittelsenkrechte der Strecke von " .. z(s.a) .. " nach " .. z(s.b), "perpendicular bisector of the segment from " .. z(s.a) .. " to " .. z(s.b))
  elseif s.kind == "line" then
    local v = value(s.p) ~= 0 and value(s.q) ~= 0
    if v then
      local w = G.div(new(s.d), new(s.p))                   -- Schnitt mit der reellen Achse
      local dir = select(2, G.polar(new(G.rneg(s.q), s.p)))
      if value(dir) >= 180 then dir = G.rsub(dir, G.real(180)) end
      t = say("Gerade durch " .. z(w) .. " mit dem Steigungswinkel " .. M((G.angletex(dir, st))), "line through " .. z(w) .. " with inclination " .. M((G.angletex(dir, st))))
    elseif value(s.q) == 0 then t = say("Parallele zur imaginären Achse durch ", "parallel to the imaginary axis through ") .. z(new(G.rdiv(s.d, s.p)))
    else t = say("Parallele zur reellen Achse durch ", "parallel to the real axis through ") .. z(new(0, G.rdiv(s.d, s.q))) end
    if G.riszero(s.d) and value(s.q) == 0 then t = say("imaginäre Achse", "imaginary axis") elseif G.riszero(s.d) and value(s.p) == 0 then t = say("reelle Achse", "real axis") end
  elseif s.kind == "ray" then
    t = say("Strahl von " .. z(s.a) .. " aus unter dem Winkel " .. M((G.angletex(s.w, st))) .. ", ohne den Anfangspunkt",
      "ray from " .. z(s.a) .. " at the angle " .. M((G.angletex(s.w, st))) .. ", without its starting point")
  elseif s.kind == "point" then t = say("nur der Punkt ", "only the point ") .. z(s.c)
  elseif s.kind == "empty" then t = say("leere Menge", "empty set")
  elseif s.kind == "plane" then t = say("ganze Zahlenebene", "whole complex plane")
  elseif s.name == "ellipse" then t = say("Ellipse mit den Brennpunkten " .. z(s.a) .. " und " .. z(s.b) .. " und der Hauptachse " .. r(s.s), "ellipse with foci " .. z(s.a) .. " and " .. z(s.b) .. " and major axis " .. r(s.s))
  elseif s.name == "hyperbola" then
    t = say("Hyperbelast mit den Brennpunkten " .. z(s.a) .. " und " .. z(s.b), "branch of a hyperbola with foci " .. z(s.a) .. " and " .. z(s.b))
  end
  return t
end
T.textknown.cplxDescribe = "variable"
T.texts.cplxDescribe = function(a, m, C)
  local L = guarded("cplxDescribe", function() return conditions(a[1], C, m) end)
  if not L then return "?" end
  local st = C.st
  local function M(s) return "\\ensuremath{" .. s .. "}" end
  local function z(x) return M((G.tex(x, st))) end
  local function r(x) return M((G.rtex(x, st))) end
  local function say(de, en) return C.lang == "de" and de or en end
  local out = {}
  for _, e in ipairs(L) do
    local c, d = e[1], e[2]
    local s = c.shape
    local t
    if d and s.kind == "circle" and d.shape.kind == "circle" and s.sign ~= d.shape.sign and s.r.t and G.iszero(G.sub(s.c, d.shape.c)) then
      if s.sign > 0 then c, d = d, c end                        -- c innen, d aussen
      s = c.shape
      t = say("Kreisring um " .. z(s.c) .. " zwischen den Radien " .. r(s.r) .. " und " .. r(d.shape.r),
        "annulus about " .. z(s.c) .. " between the radii " .. r(s.r) .. " and " .. r(d.shape.r))
      t = t .. say(c.rel == "<=" and ", innerer Rand gehört dazu" or ", ohne inneren Rand", c.rel == "<=" and ", inner boundary included" or ", without the inner boundary")
        .. say(d.rel == "<=" and ", äußerer Rand gehört dazu" or ", ohne äußeren Rand", d.rel == "<=" and ", outer boundary included" or ", without the outer boundary")
    elseif d then warn("\\cplxDescribe: '" .. e.src .. "' kann das Paket nicht in Worte fassen") t = "?"
    elseif c.rel == "=" then
      t = words(s, C)
    elseif s.kind == "circle" then
      t = (s.sign > 0) and say("Kreisscheibe um ", "disc about ") or say("Äußeres des Kreises um ", "exterior of the circle about ")
      t = t .. z(s.c) .. say(" mit Radius ", " with radius ") .. r(s.r) .. (c.rel == "<=" and say(", mit Rand", ", boundary included") or say(", ohne Rand", ", without its boundary"))
    elseif s.kind == "line" and (value(s.p) == 0 or value(s.q) == 0) then
      local v = value(s.q) == 0
      local k = v and s.p or s.q
      local w = z(v and new(G.rdiv(s.d, s.p)) or new(0, G.rdiv(s.d, s.q)))
      local less = value(k) > 0
      t = v and (less and say("Halbebene links von ", "half-plane to the left of ") or say("Halbebene rechts von ", "half-plane to the right of "))
        or (less and say("Halbebene unterhalb von ", "half-plane below ") or say("Halbebene oberhalb von ", "half-plane above "))
      t = t .. w .. (c.rel == "<=" and say(", mit Rand", ", boundary included") or say(", ohne Rand", ", without its boundary"))
    end
    if not t then warn("\\cplxDescribe: '" .. e.src .. "' kann das Paket nicht in Worte fassen") t = "?" end
    out[#out + 1] = t
  end
  return table.concat(out, "; ")
end

------------------------------------------------------------------------
-- Figuren
------------------------------------------------------------------------
local ready = { square = "A=0, B=1, C=1+i, D=i", triangle = "A=0, B=2, C=i", flag = "0, 2i, 1+1.5i, i", F = "0, 2i, 1.2+2i, 1.2+1.6i, 0.4+1.6i, 0.4+1.2i, 1+1.2i, 1+0.8i, 0.4+0.8i, 0.4" }
local function figure(src, C, letters)
  src = K.trim(K.stripbraces(src))
  local L = { ready = ready[src] ~= nil }
  for _, s in ipairs(K.splittop(ready[src] or src)) do
    s = K.trim(s)
    if s ~= "" then
      local n, v = s:match("^(%a[%w_']*)%s*=%s*(.+)$")
      local z = T.number(v or s, C.names)
      if not z then return nil end
      z.vertex = n or letters and letters:sub(#L + 1, #L + 1) or z.name
      L[#L + 1] = z
    end
  end
  if #L == 0 then warn("Figur ohne Ecken") return nil end
  return L
end
local function middle(P)
  local x, y = 0, 0
  for _, p in ipairs(P) do x, y = x + p[1], y + p[2] end
  return { x / #P, y / #P }
end
-- Vieleck mit Ecken; suffix: Zusatz an den Namen
local function polygon(S, Z, k, stage, suffix, noname)
  local C, o = S.C, S.C.o
  local P, Q = {}, {}
  for i, z in ipairs(Z) do P[i] = pt(z) Q[i] = at(S, P[i]) end
  local M = middle(P)
  o:stage(stage)
  if #Z > 1 then o:poly("cplx figure,cplx series " .. k, Q, #Z > 2) end
  for i, z in ipairs(Z) do
    local n = z.vertex or not noname and nil
    if not Z.ready or n then o:node("cplx point,cplx series " .. k, Q[i], "") end
    o:coordinate(C.name .. "-" .. (n and n .. suffix or suffix .. i), Q[i])
    local v = S.m.label
    if v == nil then v = n and true or "none" end
    local s, ok = T.form(z, C.st, S.m.form)
    local t = T.caption(v, n and T.nametex(n) .. suffix, s, ok)
    if t and v == "both" and n then t = "$" .. T.nametex(n) .. suffix .. "(" .. s .. ")$" end
    if t then
      local d = { P[i][1] - M[1], P[i][2] - M[2] }
      local w = abs(d[1]) + abs(d[2]) < 1e-9 and 45 or math.deg(math.atan(d[2], d[1]))
      T.placed(C, "cplx label,cplx series " .. k, Q[i], S.place(t, n and n .. suffix or suffix .. i, i), w, 0.12, t)
    end
  end
  return P, M
end

T.known.cplxFigure = T.planekeys .. ";label;form;sides;angles;vectors;centroid;circumcircle;blank;pos;dist"
T.cmd.cplxFigure = function(_, m, C, a)
  local angles = m.angles                                       -- hier die Innenwinkel, nicht das Gitter
  m.angles = nil
  local Z = figure(a[1], C)
  if not Z then T.plane(C, m) return end
  local pts = { { 0, 0 } }
  for _, z in ipairs(Z) do pts[#pts + 1] = pt(z) end
  local c, q                                                    -- Umkreis eines Dreiecks
  if K.bool(m.circumcircle, false) then
    if #Z ~= 3 then warn("\\cplxFigure: den Umkreis gibt es nur beim Dreieck")
    else
      local p1, p2, p3 = pts[2], pts[3], pts[4]
      local d = 2 * (p1[1] * (p2[2] - p3[2]) + p2[1] * (p3[2] - p1[2]) + p3[1] * (p1[2] - p2[2]))
      if abs(d) < 1e-9 then warn("\\cplxFigure: die Ecken liegen auf einer Geraden")
      else
        local function n(p) return p[1] * p[1] + p[2] * p[2] end
        c = { (n(p1) * (p2[2] - p3[2]) + n(p2) * (p3[2] - p1[2]) + n(p3) * (p1[2] - p2[2])) / d,
          (n(p1) * (p3[1] - p2[1]) + n(p2) * (p1[1] - p3[1]) + n(p3) * (p2[1] - p1[1])) / d }
        q = sqrt((c[1] - p1[1]) ^ 2 + (c[2] - p1[2]) ^ 2)
        pts[#pts + 1], pts[#pts + 2] = { c[1] - q, c[2] - q }, { c[1] + q, c[2] + q }
      end
    end
  end
  T.plane(C, m, pts)
  local S = { C = C, m = m, place = T.places(m), u = C.V.u }
  local o, st = C.o, C.st
  local P, M = polygon(S, Z, 1, 1, "")
  local n = #Z
  local function nm(i) return Z[i].vertex and T.nametex(Z[i].vertex) or "z_{" .. i .. "}" end
  local function id(i) return Z[i].vertex or tostring(i) end
  local signed = 0
  for i = 1, n do local b = P[i % n + 1] signed = signed + P[i][1] * b[2] - b[1] * P[i][2] end
  if n > 2 and m.sides and m.sides ~= "false" or K.bool(m.vectors, false) then
    o:stage(2)
    for i = 1, n > 2 and n or n - 1 do
      local j = i % n + 1
      local d = G.sub(Z[j], Z[i])
      local mx, my = (P[i][1] + P[j][1]) / 2 - M[1], (P[i][2] + P[j][2]) / 2 - M[2]
      local side = Pl.side(math.deg(math.atan(my, mx)))
      if n < 3 then side = nil end
      local t
      if K.bool(m.vectors, false) then
        o:line("cplx pointer,cplx series 2,cplx partial", at(S, P[i]), at(S, P[j]))
        local s, ok = T.form(d, st, m.form)
        t = T.caption(m.sides or true, nm(j) .. "-" .. nm(i), s, ok)
      else
        local s, ok = G.rtex((G.polar(d)), st, d.dec)
        t = T.caption(m.sides == true and "value" or m.sides, "\\left|" .. nm(j) .. "-" .. nm(i) .. "\\right|", s, ok)
      end
      if t then T.along(C, "cplx label,cplx series 2", at(S, P[i]), at(S, P[j]), S.place(t, id(i) .. "-" .. id(j), "side" .. i), side, 0.1, t) end
    end
  end
  if n > 2 and angles and angles ~= "false" then                -- Innenwinkel arg((c-a)/(b-a))
    o:stage(3)
    for i = 1, n do
      local j, k = i % n + 1, (i - 2) % n + 1
      if signed < 0 then j, k = k, j end
      local u, v = G.sub(Z[j], Z[i]), G.sub(Z[k], Z[i])
      if not G.iszero(u) and not G.iszero(v) then
        local w = G.angle(select(2, G.polar(G.div(v, u))), true)
        local a0, b = E.angle(u, { positive = true }), value(w)
        local r = min(0.55, 0.35 * S.u * min(value((G.polar(u))), value((G.polar(v)))))
        local A = at(S, P[i])
        o:param("cplx angle,-,cplx series 3", function(t) return A[1] + r * cos(t), A[2] + r * sin(t) end,
          function(t) return -r * sin(t), r * cos(t) end, rad(a0), rad(a0 + b), max(2, ceil(b / 45)))
        local s, ok = G.angletex(w, st)
        local t = T.caption(angles == true and "value" or angles, "\\varphi_{" .. nm(i) .. "}", s, ok)
        local h = rad(a0 + b / 2)
        if t then T.placed(C, "cplx label,cplx series 3", { A[1] + r * cos(h), A[2] + r * sin(h) }, S.place(t, "angle " .. id(i), "angle" .. i), a0 + b / 2, 0.06, t) end
      end
    end
  end
  if K.bool(m.centroid, false) then
    local s = new(0)
    for _, z in ipairs(Z) do s = G.add(s, z) end
    s = G.div(s, new(n))
    o:stage(4)
    o:node("cplx point,cplx series 4", at(S, pt(s)), "")
    o:coordinate(C.name .. "-centroid", at(S, pt(s)))
    local v, ok = T.form(s, st, m.form)
    local t = T.caption(m.label == nil or m.label, "S", v, ok)
    if t then T.placed(C, "cplx label,cplx series 4", at(S, pt(s)), S.place(t, "centroid"), "above right", 0.08, t) end
  end
  if c then
    o:stage(5)
    local A, r = at(S, c), q * S.u
    o:param("cplx circumcircle", function(t) return A[1] + r * cos(t), A[2] + r * sin(t) end, function(t) return -r * sin(t), r * cos(t) end, 0, 2 * math.pi, 12)
    o:node("cplx center", A, "")
    o:coordinate(C.name .. "-circumcenter", A)
  end
  hide(S, 1)
end

------------------------------------------------------------------------
-- \cplxTransform: z -> a z + b und z -> a conj(z) + b
------------------------------------------------------------------------
T.known.cplxTransform = T.planekeys .. ";variable;label;form;method;fixed point;angle;blank;pos;dist"
T.cmd.cplxTransform = function(_, m, C, arg)
  local V = type(m.variable) == "string" and m.variable or "z"
  local a, b, c
  local ok = guarded("cplxTransform", function()
    local t, err = T.tree(arg[1], C.names, V)
    if not t then fail(err) end
    a, b, c = linear(t)
    if not a then fail("'" .. arg[1] .. "' hat nicht die Form a" .. V .. "+b oder a*conj(" .. V .. ")+b") end
    if G.iszero(a) then fail("'" .. arg[1] .. "' bildet alles auf einen Punkt ab") end
    return true
  end)
  local Z = figure(arg[2], C)
  if not ok or not Z then T.plane(C, m) return end
  local method = E.choice(m, "cplxTransform", "steps", "steps", "direct", "fixed point")
  local function map(f)
    local L = { ready = Z.ready }
    for i, z in ipairs(Z) do L[i] = f(z) L[i].vertex = z.vertex L[i].dec = z.dec end
    return L
  end
  local r, w = G.polar(a)
  w = G.angle(w, C.st.positive)
  local turned = G.cis(1, w)
  local mirrored = map(function(z) return c and G.conj(z) or z end)
  local Z1 = map(function(z) return G.mul(turned, c and G.conj(z) or z) end)
  local Z2 = map(function(z) return G.mul(a, c and G.conj(z) or z) end)
  local W = map(function(z) return G.add(G.mul(a, c and G.conj(z) or z), b) end)
  local isturn, isscale, isshift = abs(value(w)) > 1e-9, abs(value(r) - 1) > 1e-9, not G.iszero(b)
  -- Fixpunkt z = a z + b, bei Spiegelungen z = (a conj(b) + b)/(1 - |a|^2)
  local fix
  if not c then fix = not G.iszero(G.sub(a, new(1))) and G.div(b, G.sub(new(1), a)) or nil
  elseif isscale then fix = G.div(G.add(G.mul(a, G.conj(b)), b), new(G.rsub(G.real(1), G.rmul(r, r)))) end
  local showfix = method == "fixed point" or m["fixed point"] ~= nil and m["fixed point"] ~= "false"
  if showfix and not fix then
    warn("\\cplxTransform: " .. (c and "keinen einzelnen Fixpunkt" or "eine Verschiebung hat keinen Fixpunkt"))
    showfix = false
    if method == "fixed point" then method = "direct" end
  end
  local pts = { { 0, 0 } }
  local function add(L) for _, z in ipairs(L) do pts[#pts + 1] = pt(z) end end
  add(Z) add(W)
  if method == "steps" then
    if c then add(mirrored) end
    if isturn and (isscale or isshift) then add(Z1) end
    if isscale and isshift then add(Z2) end
  end
  if showfix then pts[#pts + 1] = pt(fix) end
  T.plane(C, m, pts)
  local S = { C = C, m = m, place = T.places(m), u = C.V.u }
  local o, st = C.o, C.st
  local function ghost(L, stage, key)
    local Q = {}
    for i, z in ipairs(L) do Q[i] = at(S, pt(z)) end
    o:stage(stage)
    if #Q > 1 then o:poly("cplx intermediate figure", Q, #Q > 2) else o:node("cplx point,cplx series 6", Q[1], "") end
    for i, z in ipairs(L) do o:coordinate(C.name .. "-" .. key .. (z.vertex or i), Q[i]) end
  end
  -- Ecke, an der Drehung und Verschiebung gezeigt werden: am weitesten vom Drehpunkt
  local function far(L, q)
    local best, d = 1, -1
    for i, z in ipairs(L) do
      local p = pt(z)
      local e = (p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2
      if e > d + 1e-9 then best, d = i, e end
    end
    return best, sqrt(d)
  end
  local function swing(q, L, stage)                             -- Bogen um q
    local i, d = far(L, q)
    if d < 1e-9 or not isturn then return end
    local p = pt(L[i])
    local a0, e = math.atan(p[2] - q[2], p[1] - q[1]), rad(value(w))
    local O, ru = at(S, q), d * S.u
    o:stage(stage)
    o:line("cplx component", O, at(S, p))
    o:line("cplx component", O, { O[1] + ru * cos(a0 + e), O[2] + ru * sin(a0 + e) })
    local h = max(0.4, 0.45 * ru)
    o:param("cplx angle,cplx series 2", function(t) return O[1] + h * cos(t), O[2] + h * sin(t) end,
      function(t) return -h * sin(t), h * cos(t) end, a0, a0 + e, max(2, ceil(abs(value(w)) / 45)))
    local s, good = G.angletex(w, st)
    local t = T.caption(m.angle == nil and "value" or m.angle, "\\varphi", s, good)
    local g = a0 + e / 2
    if t then T.placed(C, "cplx label,cplx series 2", { O[1] + h * cos(g), O[2] + h * sin(g) }, S.place(t, "angle"), math.deg(g), 0.06, t) end
  end
  polygon(S, Z, 1, 1, "")
  if method == "steps" then
    local cur = Z
    if c then if isturn or isscale or isshift then ghost(mirrored, 2, "mirrored-") end cur = mirrored end
    if isturn then
      swing({ 0, 0 }, cur, 3)
      if isscale or isshift then ghost(Z1, 3, "turned-") end
    end
    if isscale and isshift then ghost(Z2, 4, "scaled-") end
    if isshift then
      local i = far(Z2, { 0, 0 })
      o:stage(5)
      local p, q = at(S, pt(Z2[i])), at(S, pt(W[i]))
      o:line("cplx shift", p, q)
      local s, good = G.tex(b, st)
      local t = T.caption(m.label == "none" and "none" or "value", nil, s, good)
      if t then T.along(C, "cplx label", p, q, S.place(t, "shift"), nil, 0.08, t) end
    end
  elseif method == "fixed point" then
    swing(pt(fix), c and mirrored or Z, 3)
  end
  polygon(S, W, 3, 6, "'")
  if showfix then
    o:stage(2)
    o:node("cplx fixed point", at(S, pt(fix)), "")
    o:coordinate(C.name .. "-fixed", at(S, pt(fix)))
    local s, good = G.tex(fix, st)
    local v = m["fixed point"]
    if v == nil then v = true end
    local t = T.caption(v == true and m.label == "none" and "none" or v, "z_{0}", s, good)
    if t then T.placed(C, "cplx label", at(S, pt(fix)), S.place(t, "fixed"), "below left", 0.12, t) end
  end
  hide(S, 1)
end

-- fuer weitere Bibliotheken
T.geo = { figure = figure, polygon = polygon, through = through, draw = draw, conditions = conditions, windowpoints = windowpoints,
  curves = curves, words = words, guarded = guarded, middle = middle, compile = compile }
end
