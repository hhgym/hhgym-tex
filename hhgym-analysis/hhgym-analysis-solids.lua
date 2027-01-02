-- hhgym-analysis-solids.lua -- Bibliothek solids: Rotationskoerper, Querschnitte, Bogenlaenge (gezeichnet mit hhgym-solids)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  T.need("integral")
  local A, S, E, K, Eq = T.A, T.S, T.E, T.K, T.Eq
  local abs, max, min, huge, sqrt, pi = math.abs, math.max, math.min, math.huge, math.sqrt, math.pi
  local sin, cos = math.sin, math.cos
  local one, PI = E.new(1), E.parse("pi")
  local function val(t, f) return E.value(t, f and f.sample or {}) end
  local function term(C, s) local t, err = A.term(s, C.o) if not E.is(t) then T.fail(err or "'" .. tostring(s) .. "' ist keine Zahl") end return t end
  local function bounds(C, rest)
    local q = T.list((K.trim(rest):gsub("%s+", ",")))
    if #q ~= 2 then T.fail("zwei Grenzen angeben, etwa 0 2") end
    local function one(s) if s == "inf" or s == "-inf" then return s end return term(C, s) end
    return one(q[1]), one(q[2])
  end
  ----------------------------------------------------------------------
  -- Szene im Raum: L = Zeilen fuer solidscene
  ----------------------------------------------------------------------
  local files = 0
  local spacekeys = "view;scale;size;opacity;color;scene;show code;axes"
  function T.space(C, m, L, extent, view)
    local s = T.num(C, m.scale) or T.num(C, m.size, 5) / max(extent, 1e-9)
    local head = "view=" .. (m.view and (m.view:match("^%b{}%b{}$") and m.view or "{" .. m.view:gsub("%s*,%s*", "}{") .. "}") or view or "{-60}{20}") .. ", scale=" .. T.tidy(s)
    if type(m.scene) == "string" then head = head .. ", " .. K.stripbraces(m.scene) end
    local code = "\\begin{solidscene}[" .. head .. "]\n  " .. table.concat(L, "\n  ") .. "\n\\end{solidscene}"
    local show = m["show code"]
    if show == nil or show == "false" then return (code:gsub("\n%s*", " ")) end
    files = files + 1
    local name = tex.jobname .. "-ana-space" .. files .. ".tex"
    local h = assert(io.open(name, "w")) h:write((code:gsub("[^\n]+", function(l)      -- lange Zeilen umbrechen
      local out, cur = {}, ""
      for w in l:gmatch("[^,]*,?") do if #cur + #w > 88 then out[#out + 1] = cur cur = "    " .. w:gsub("^ ", "") else cur = cur .. w end end
      out[#out + 1] = cur
      return table.concat(out, "\n")
    end)), "\n") h:close()
    return (show == "only" and "" or code:gsub("\n%s*", " ")) .. "\\anaCodeFile{" .. name .. "}"
  end
  local function p3(x, y, z) return "(" .. K.fmt(x, 4) .. "," .. K.fmt(y, 4) .. "," .. K.fmt(z, 4) .. ")" end
  -- Netz aus gedrehten Profilen: ring = { {x,r}, .. } geschlossen; to3(x, r, winkel) -> x,y,z; phi in Grad
  local function mesh(ring, to3, phi, M, caps)
    local N, full = #ring, phi >= 360 - 1e-9
    local V, F, index, P = {}, {}, {}, {}
    local function vertex(x, y, z)
      local k = p3(x + 0.0, y + 0.0, z + 0.0):gsub("%-0([,%)])", "0%1")
      if not index[k] then V[#V + 1] = k P[#V] = { x, y, z } index[k] = #V end
      return index[k]
    end
    local function face(...)
      local q = {}
      for _, v in ipairs { ... } do if q[#q] ~= v and q[1] ~= v then q[#q + 1] = v end end
      if #q > 2 then F[#F + 1] = q end
    end
    local id = {}
    for k = 1, N do id[k] = {} for j = 0, M do
      local w = math.rad(phi) * ((full and j == M) and 0 or j / M)
      id[k][j] = vertex(to3(ring[k][1], ring[k][2], w))
    end end
    local ri = to3(0, 1, 0) == 0 and select(3, to3(0, 1, 0)) == 1 and select(2, to3(0, 1, pi / 2)) == 1 and 2 or 1
    local function flat(k, l) return full and abs(ring[k][3 - ri] - ring[l][3 - ri]) < 1e-9 and abs(ring[l][ri]) < 1e-9 and abs(ring[k][ri]) > 1e-9 end
    for k = 1, N do local l = k % N + 1
      if flat(k, l) then local q = {} for j = M - 1, 0, -1 do q[#q + 1] = id[k][j] end face(table.unpack(q))   -- Deckkreis als eine Flaeche
      elseif flat(l, k) then local q = {} for j = 0, M - 1 do q[#q + 1] = id[l][j] end face(table.unpack(q))
      else for j = 0, M - 1 do face(id[k][j], id[l][j], id[l][j + 1], id[k][j + 1]) end end end
    if not full then
      for i = 1, N // 2 - 1 do
        local a, b, c, d = i, i + 1, N - i, N + 1 - i
        face(id[d][0], id[c][0], id[b][0], id[a][0])
        face(id[a][M], id[b][M], id[c][M], id[d][M])
      end
    end
    local v = 0
    for _, f in ipairs(F) do
      local a = P[f[1]]
      for i = 2, #f - 1 do local b, c = P[f[i]], P[f[i + 1]] v = v + a[1] * (b[2] * c[3] - b[3] * c[2]) + a[2] * (b[3] * c[1] - b[1] * c[3]) + a[3] * (b[1] * c[2] - b[2] * c[1]) end
    end
    local R0 = {}
    for i, f in ipairs(F) do
      if v < 0 then local g = {} for j = #f, 1, -1 do g[#g + 1] = f[j] end f = g end
      R0[i] = "{" .. table.concat(f, ",") .. "}"
    end
    return "vertices={" .. table.concat(V, ",") .. "}, faces={" .. table.concat(R0, ",") .. "}, orient=false"
  end
  local function axis1(x, r, w) return x, r * sin(w), r * cos(w) end     -- um die x-Achse
  local function axis2(x, r, w) return x * cos(w), x * sin(w), r end       -- um die y-Achse (senkrecht im Raum)
  local function profile(f, a, b, n)
    local L = {}
    for i = 0, n do
      local x = a + (b - a) * (1 - cos(pi * i / n)) / 2            -- an den Enden dichter: Kugeln
      local y = f(x)
      if y ~= y then y = f(a + (b - a) * (i == 0 and 1e-9 or 1 - 1e-9)) end
      L[#L + 1] = { x, y }
    end
    return L
  end
  local function heights(C, f, a, b, n, which)   -- Treppe: { {x1, x2, h}, .. }
    local L = {}
    for i = 1, n do
      local u, v = a + (b - a) * (i - 1) / n, a + (b - a) * i / n
      local h
      if which == "lower" or which == "upper" then
        h = which == "lower" and huge or -huge
        for j = 0, 20 do local y = f(u + (v - u) * j / 20) if y == y then h = which == "lower" and min(h, y) or which == "upper" and max(h, y) or h end end
      else h = f(which == "left" and u or which == "right" and v or (u + v) / 2) end
      L[i] = { u, v, abs(h) < 1e-9 and 1e-4 or h }
    end
    return L
  end
  local function axes(m, x, y, z, vertical)
    if m.axes == "false" or m.axes == "none" then return nil end
    return ("\\solidAxes[length={%s,%s,%s}, labels={%s}]"):format(K.fmt(x, 3), K.fmt(y, 3), K.fmt(z, 3), vertical or "$x$,$z$,$y$")
  end
  T.textknown.Revolution = spacekeys .. ";axis;inner;angle;discs;shells;sum;slice;curve;label;n"
  function T.texts.Revolution(C, m, args)
    local f = T.read(C, args[1])
    local a, b = val(term(C, args[2])), val(term(C, args[3]))
    local g = type(m.inner) == "string" and T.read(C, m.inner)
    local y = m.axis == "y"
    local phi = T.num(C, m.angle, 360)
    local n, disc, shell = math.floor(T.num(C, m.n, 20)), m.discs and math.floor(T.num(C, m.discs, 6) + 0.5), m.shells and math.floor(T.num(C, m.shells, 6) + 0.5)
    if y and a < -1e-9 then T.fail("bei axis=y muss 0 <= a < b sein") end
    local up, back = {}, {}
    if disc or shell then
      for _, q in ipairs(heights(C, f, a, b, disc or shell, m.sum or "mid")) do up[#up + 1] = { q[1], q[3] } up[#up + 1] = { q[2], q[3] } end
      if g then for _, q in ipairs(heights(C, g, a, b, disc or shell, m.sum or "mid")) do back[#back + 1] = { q[1], q[3] } back[#back + 1] = { q[2], q[3] } end end
    else
      up = profile(f, a, b, n)
      if g then back = profile(g, a, b, n) end
    end
    local ring, r, zmin, zmax = {}, 0, 0, 0
    for _, p in ipairs(up) do local h = y and p[2] or abs(p[2]) ring[#ring + 1] = { p[1], h } r = max(r, abs(h)) zmin, zmax = min(zmin, h), max(zmax, h) end
    for i = #up, 1, -1 do ring[#ring + 1] = { up[i][1], g and (y and back[i][2] or abs(back[i][2])) or 0 } end
    local col = m.color or "anasolid"
    local slice = T.num(C, m.slice)
    local L = {}
    if y then L[1] = axes(m, max(b * 1.25, b + 0.3), b * 1.25, max(zmax, 0) + 0.25 * max(r, b)) else L[1] = axes(m, max(b, 0) + 0.25 * max(r, b - a), r * 1.3, r * 1.35) end
    local opacity = T.num(C, m.opacity, slice and 0.45 or 1)
    local style = "fill=" .. col .. (opacity < 1 and ", opacity=" .. T.tidy(opacity) or "") .. ", crease=" .. ((disc or shell) and 20 or 35) .. ", hidden edges=none"
    if phi >= 360 and not g and (not y or a < 1e-9) and not (y and zmin < 0) then   -- volle Drehung: Rotationskoerper von hhgym-solids
      local q = {}
      for i, p in ipairs(up) do local u, v = y and p[1] or abs(p[2]), y and p[2] or p[1] q[i] = "(" .. K.fmt(u, 4) .. "," .. K.fmt(v, 4) .. ")" end
      if y then if up[#up][2] > 1e-9 then q[#q + 1] = "(" .. K.fmt(up[#up][1], 4) .. ",0)" end local r0 = {} for i = #q, 1, -1 do r0[#r0 + 1] = q[i] end q = r0 end
      L[#L + 1] = "\\solidDraw[profile={" .. table.concat(q, ",") .. "}, n=40" .. (y and "" or ", rotate y=90") .. ", " .. style .. "]{revolution}"
    else L[#L + 1] = "\\solidDraw[" .. mesh(ring, y and axis2 or axis1, phi, max(6, math.ceil(40 * phi / 360)), true) .. ", " .. style .. "]{custom}" end
    local function path(P, o) local q = {} for i, p in ipairs(P) do q[i] = p3(p[1], 0, p[2]) end return "\\solidPath[" .. o .. "]{" .. table.concat(q, ",") .. "}" end
    if slice then
      local h = abs(f(slice))
      local d = (b - a) / 40
      local R1 = { { slice - d, h }, { slice + d, h }, { slice + d, g and abs(g(slice)) or 0 }, { slice - d, g and abs(g(slice)) or 0 } }
      if y then R1 = { { slice - d, f(slice) }, { slice + d, f(slice) }, { slice + d, g and g(slice) or 0 }, { slice - d, g and g(slice) or 0 } } end
      L[#L + 1] = "\\solidDraw[" .. mesh(R1, y and axis2 or axis1, 360, 40) .. ", fill=anasecond!70, crease=35, hidden edges=none]{custom}"
      if not y then
        L[#L + 1] = path({ { slice, 0 }, { slice, h } }, "color=black, width=0.9")
        L[#L + 1] = "\\solidLabel[pos=right]{" .. p3(slice, 0, h / 2) .. "}{$" .. (f.name and f:label() or "r") .. "$}"
      end
    end
    if T.flag(m.curve, true) then
      local P = profile(f, a, b, 40)
      L[#L + 1] = path(P, "color=anasecond, width=1.2")
      if m.label ~= "none" and m.label ~= "false" then
        local p = P[math.floor(#P * 0.75)]
        L[#L + 1] = "\\solidLabel[pos=above, color=anasecond]{" .. p3(p[1], 0, p[2]) .. "}{$" .. (m.label and m.label ~= true and K.stripbraces(m.label):gsub("^%$(.*)%$$", "%1") or f:symbol()) .. "$}"
      end
    end
    return T.space(C, m, L, y and max(2.2 * b, zmax - zmin) or max(2 * r, b - a + 0.5 * r))
  end
  -- Querschnitte senkrecht zur x-Achse ueber der Flaeche zwischen f und der Achse (oder inner)
  T.textknown.CrossSections = spacekeys .. ";shape;inner;slices;label"
  local shapes = {
    square = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }, triangle = { { 0, 0 }, { 1, 0 }, { 0.5, sqrt(3) / 2 } },
    ["right triangle"] = { { 0, 0 }, { 1, 0 }, { 0, 1 } }, semicircle = {}, circle = {} }
  for i = 0, 18 do shapes.semicircle[#shapes.semicircle + 1] = { 0.5 + 0.5 * cos(pi * i / 18), 0.5 * sin(pi * i / 18) } end
  for i = 0, 35 do shapes.circle[#shapes.circle + 1] = { 0.5 + 0.5 * cos(pi * i / 18), 0.5 * sin(pi * i / 18) } end
  function T.texts.CrossSections(C, m, args)
    local f = T.read(C, args[1])
    local a, b = val(term(C, args[2])), val(term(C, args[3]))
    local g = type(m.inner) == "string" and T.read(C, m.inner)
    local Q = shapes[m.shape or "square"] or T.fail("shape: square, triangle, right triangle, semicircle oder circle")
    local n = m.slices and math.floor(T.num(C, m.slices, 6) + 0.5)
    local rows = {}                              -- { x, unten, Breite }
    if n then for i = 1, n do local x = a + (b - a) * (i - 0.5) / n local lo = g and g(x) or 0 for j = 0, 1 do rows[#rows + 1] = { a + (b - a) * (i - 1 + j) / n, lo, f(x) - lo } end end
    else for _, p in ipairs(profile(f, a, b, 24)) do local lo = g and g(p[1]) or 0 rows[#rows + 1] = { p[1], lo, p[2] - lo } end end
    local V, F, r, top = {}, {}, 0, 0
    for _, q in ipairs(rows) do for _, p in ipairs(Q) do
      V[#V + 1] = p3(q[1], q[2] + q[3] * p[1], abs(q[3]) * p[2])
      r, top = max(r, abs(q[2] + q[3] * p[1])), max(top, abs(q[3]) * p[2])
    end end
    local N = #Q
    for i = 1, #rows - 1 do for k = 1, N do local l = k % N + 1 F[#F + 1] = ("{%d,%d,%d,%d}"):format((i - 1) * N + k, (i - 1) * N + l, i * N + l, i * N + k) end end
    local c1, c2 = {}, {}
    for k = 1, N do c1[k] = N + 1 - k c2[k] = (#rows - 1) * N + k end
    F[#F + 1] = "{" .. table.concat(c1, ",") .. "}" F[#F + 1] = "{" .. table.concat(c2, ",") .. "}"
    local flip = f((a + b) / 2) - (g and g((a + b) / 2) or 0) > 0
    if flip then for i, s in ipairs(F) do local q = {} for v in s:gmatch("%d+") do table.insert(q, 1, v) end F[i] = "{" .. table.concat(q, ",") .. "}" end end
    local L = { axes(m, max(b, 0) + 0.25 * (b - a), r * 1.35, top * 1.35, "$x$,$y$,$z$") }
    L[#L + 1] = "\\solidDraw[vertices={" .. table.concat(V, ",") .. "}, faces={" .. table.concat(F, ",") .. "}, orient=false, fill=" .. (m.color or "anasolid") .. ", opacity=" .. T.tidy(T.num(C, m.opacity, 1)) .. ", crease=" .. (n and 5 or 35) .. ", hidden edges=none]{custom}"
    local q = {}
    for i, p in ipairs(profile(f, a, b, 40)) do q[i] = p3(p[1], p[2], 0) end
    L[#L + 1] = "\\solidPath[color=anasecond, width=1.2]{" .. table.concat(q, ",") .. "}"
    if m.label ~= "none" and m.label ~= "false" then local x = a + 0.7 * (b - a) L[#L + 1] = "\\solidLabel[pos=below, color=anasecond]{" .. p3(x, f(x), 0) .. "}{$" .. f:symbol() .. "$}" end
    return T.space(C, m, L, max(b - a, 2 * r, top), "{-35}{25}")
  end
  -- Bogenlaenge und Sehnenzug
  T.known.ArcLength = "n;label;points"
  function T.cmd.ArcLength(F, m, args)
    local C = F.C
    local f = F:read(args[1])
    local a, b = val(term(C, args[2])), val(term(C, args[3]))
    F:fit(f)
    F:see(a, b, 0, 0)
    for i = 0, 20 do local y = f(a + (b - a) * i / 20) if y == y and abs(y) < 1e6 then F:see(a, b, y, y) end end
    local n = m.n and math.floor(T.num(C, m.n, 4) + 0.5)
    local t, v = T.arclength(C, f, E.new(a), E.new(b))
    return function()
      F:graph(f, {})
      F:curve(f, { style = "ana arc", from = a, to = b })
      F:point(a, f(a)) F:point(b, f(b))
      local text = {}
      if n then
        F:next()
        local P, l = {}, 0
        for i = 0, n do local x = a + (b - a) * i / n P[#P + 1] = { x, f(x) } if i > 0 then l = l + sqrt((P[i + 1][1] - P[i][1]) ^ 2 + (P[i + 1][2] - P[i][2]) ^ 2) end end
        F:line("ana chord, draw=anathird", table.unpack(P))
        for _, p in ipairs(P) do F:point(p[1], p[2]) end
        text[1] = "L_{" .. T.tidy(n) .. "}" .. T.near(C, l, C.digits or 3)
      end
      text[#text + 1] = "L" .. T.near(C, v, C.digits or 3)
      if m.label ~= "none" and m.label ~= "false" then F:label { text = m.label and m.label ~= true and K.stripbraces(m.label) or T.math(table.concat(text, ",\\;")), name = "length", corner = true, style = "ana label" } end
    end
  end

  ----------------------------------------------------------------------
  -- Rechnen
  ----------------------------------------------------------------------
  local function s(C, t) return t == "inf" and "\\infty" or t == "-inf" and "-\\infty" or A.short(t, C.o) end
  local function int(body, C, f, a, b) return "\\int_{" .. s(C, a) .. "}^{" .. s(C, b) .. "}" .. (T.issum(body) and "\\left(" .. body .. "\\right)" or body) .. "\\,\\mathrm{d}" .. T.var(f) end
  local function expand(g) local P, n = E.poly(g.t, g.var) if P then return g end return g end
  -- k * Integral von g: fertige Zeilen
  local function finish(C, w, name, L, g, a, b, k, kt, unit)
    local t, v, r = T.integral(C, g, a, b)
    if r and r.kind == "divergent" then w.chain(name, L) w.text("Das Integral ist divergent.", "The integral diverges.") return end
    local F = t and T.primitive(C, g)
    local tail = unit and "\\;\\text{" .. T.say(C, unit == 3 and "VE" or unit == 2 and "FE" or "LE", unit == 3 and "cubic units" or unit == 2 and "square units" or "units") .. "}" or ""
    if t and F and E.is(a) and E.is(b) then
      L[#L + 1] = "=" .. kt .. "\\left[" .. A.short(F.t, C.o) .. "\\right]_{" .. s(C, a) .. "}^{" .. s(C, b) .. "}"
      local u, l = F:at(b), F:at(a)
      if not l:iszero() and kt ~= "" then L[#L + 1] = "=" .. kt .. "\\left(" .. s(C, u) .. (s(C, l):match("^%-") and not T.issum(s(C, l)) and "-\\left(" .. s(C, l) .. "\\right)" or T.issum(s(C, l)) and "-\\left(" .. s(C, l) .. "\\right)" or "-" .. s(C, l)) .. "\\right)" end
    end
    if t and F and not (E.is(a) and E.is(b)) then
      local inf = not E.is(b)
      L[#L + 1] = "=\\lim_{k\\to " .. (inf and "\\infty" or "-\\infty") .. "}" .. kt .. "\\left[" .. A.short(F.t, C.o) .. "\\right]_{" .. (inf and s(C, a) or "k") .. "}^{" .. (inf and "k" or s(C, b)) .. "}"
    end
    if t then
      local res = s(C, k * t)
      L[#L + 1] = "=" .. res .. (#g.params == 0 and not res:match("^%-?%d+$") and T.near(C, val(k * t), C.digits or 3) or "") .. (#g.params == 0 and tail or "")
    else
      L[#L + 1] = T.near(C, val(k) * v, C.digits or 3) .. tail
    end
    for i = #L, 2, -1 do if L[i] == L[i - 1] then table.remove(L, i) end end
    w.chain(name, L)
    if not t then w.text("Eine elementare Stammfunktion wurde nicht gefunden, der Wert ist numerisch berechnet.", "No elementary antiderivative was found, the value has been computed numerically.") end
  end
  local function new(t, f) return A.fromterm(t, nil, f.var, f.o) end
  local function expanded(t, var) local P, n = E.poly(t, var) if not P then return t end local q = E.new(0) for i = 0, n do if P[i] then q = q + P[i] * E.var(var) ^ i end end return q end
  function T.stepkinds.volume(C, w, f, rest)
    local ax, r = rest:match("^([xy])%s+(.*)$")
    if ax == "y" then return T.stepkinds.volumey(C, w, f, r) end
    rest = r or rest
    local gs, r2 = rest:match("^between%s+(.-)%s+from%s+(.*)$")
    if gs then
      local g = T.read(C, gs)
      local a, b = bounds(C, r2)
      w.text("Außen liegt der Graph von $" .. f:symbol() .. "$, innen der von $" .. g:symbol() .. "$:", "The graph of $" .. f:symbol() .. "$ is outside, that of $" .. g:symbol() .. "$ inside:")
      local d = new(expanded(f.t ^ 2 - E.subst(g.t, { [g.var] = E.var(f.var) }) ^ 2, f.var), f)
      finish(C, w, "V", { "=\\pi" .. int("(" .. f:label() .. ")^2-(" .. g:label() .. ")^2", C, f, a, b), "=\\pi" .. int(s(C, d.t), C, f, a, b) }, d, a, b, PI, "\\pi", 3)
      return
    end
    local a, b = bounds(C, rest)
    w.text("Drehung um die $" .. T.var(f) .. "$-Achse: Die Querschnitte sind Kreise mit dem Radius $|" .. f:label() .. "|$.", "Rotation about the $" .. T.var(f) .. "$-axis: the cross-sections are circles of radius $|" .. f:label() .. "|$.")
    local g = new(expanded(f.t ^ 2, f.var), f)
    local fs = s(C, f.t)
    local L = { "=\\pi" .. int("(" .. f:label() .. ")^2", C, f, a, b) }
    if s(C, g.t) ~= "(" .. fs .. ")^{2}" and not fs:match("^\\sqrt%b{}$") and #fs > 2 then L[2] = "=\\pi" .. int("\\left(" .. fs .. "\\right)^2", C, f, a, b) end
    L[#L + 1] = "=\\pi" .. int(s(C, g.t), C, f, a, b)
    finish(C, w, "V", L, g, a, b, PI, "\\pi", 3)
  end
  -- Drehung um die y-Achse, Koerper zwischen Graph und y-Achse: V = pi * Integral x^2 dy
  function T.stepkinds.volumey(C, w, f, rest)
    local a, b = bounds(C, rest)
    local c, d = f:at(a), f:at(b)
    if val(c, f) > val(d, f) then c, d = d, c end
    local x = T.var(f)
    w.text("Drehung um die $y$-Achse: $y=" .. f:label() .. "$ nach $" .. x .. "$ auflösen.", "Rotation about the $y$-axis: solve $y=" .. f:label() .. "$ for $" .. x .. "$.")
    local sol = Eq.solve(E.text(f.t) .. "=y", f.var, C.o)
    local t
    for _, q in ipairs(sol or {}) do for _, z in ipairs(q.solutions or {}) do if z.t then local m = (val(a) + val(b)) / 2 if abs(E.value(z.t, { y = f(m) }) - m) < 1e-6 then t = z.t end end end end
    if not t then T.fail("die Umkehrfunktion wurde nicht gefunden, mit 'shells' rechnen") end
    local g = A.fromterm(expanded(t ^ 2, "y"), nil, "y", C.o)
    w.math(x .. "=" .. s(C, t) .. "\\quad\\Rightarrow\\quad " .. x .. "^2=" .. s(C, g.t) .. ",\\qquad " .. s(C, c) .. "\\leq y\\leq " .. s(C, d))
    w.next()
    finish(C, w, "V", { "=\\pi" .. int(x .. "^2", C, g, c, d), "=\\pi" .. int(s(C, g.t), C, g, c, d) }, g, c, d, PI, "\\pi", 3)
  end
  function T.stepkinds.shells(C, w, f, rest)
    local a, b = bounds(C, rest)
    local x = T.var(f)
    w.text("Die Fläche unter dem Graphen dreht sich um die $y$-Achse. Eine Zylinderschale hat Umfang $2\\pi " .. x .. "$, Höhe $" .. f:label() .. "$ und Dicke $\\mathrm{d}" .. x .. "$.", "The area under the graph rotates about the $y$-axis. A cylindrical shell has circumference $2\\pi " .. x .. "$, height $" .. f:label() .. "$ and thickness $\\mathrm{d}" .. x .. "$.")
    local g = new(expanded(E.var(f.var) * f.t, f.var), f)
    finish(C, w, "V", { "=2\\pi" .. int(x .. "\\cdot " .. f:label(), C, f, a, b), "=2\\pi" .. int(s(C, g.t), C, f, a, b) }, g, a, b, 2 * PI, "2\\pi", 3)
  end
  T.stepnames["cross sections"] = "crosssections"
  local areas = { square = { one, "" }, semicircle = { PI / 8, "\\frac{\\pi}{8}" }, circle = { PI / 4, "\\frac{\\pi}{4}" }, triangle = { E.parse("sqrt(3)/4"), "\\frac{\\sqrt{3}}{4}" } }
  function T.stepkinds.crosssections(C, w, f, rest)
    local sh, r = rest:match("^(%a+)%s+(.*)$")
    local q = areas[sh] or T.fail("cross sections: square, semicircle, circle oder triangle angeben")
    local a, b = bounds(C, r)
    w.text("Flächeninhalt des Querschnitts an der Stelle $" .. T.var(f) .. "$:", "Area of the cross-section at $" .. T.var(f) .. "$:")
    w.math("A(" .. T.var(f) .. ")=" .. q[2] .. (q[2] ~= "" and "\\cdot" or "") .. "(" .. f:label() .. ")^2")
    w.next()
    local g = new(expanded(f.t ^ 2, f.var), f)
    finish(C, w, "V", { "=" .. int("A(" .. T.var(f) .. ")", C, f, a, b), "=" .. q[2] .. int(s(C, g.t), C, f, a, b) }, g, a, b, q[1], q[2], 3)
  end
  -- Wurzel(1 + f'^2), wenn moeglich ohne Wurzel
  local function element(f)
    local d = f:diff()
    local t = E.text(d.t)
    local arg = t:match("^sinh(%b())$")
    if arg then return E.parse("cosh" .. arg), true end
    -- f' = p - q mit 4pq = 1: 1 + f'^2 = (p + q)^2
    local x = E.var(f.var)
    local parts = K.splittop and nil
    local L, depth, cur = {}, 0, ""
    for c in t:gmatch(".") do
      if c == "(" then depth = depth + 1 elseif c == ")" then depth = depth - 1 end
      if depth == 0 and (c == "+" or c == "-") and cur ~= "" and not cur:match("[%^%*/]$") then L[#L + 1] = cur cur = c else cur = cur .. c end
    end
    L[#L + 1] = cur
    if #L ~= 2 and E.apart then local ok, q = pcall(E.apart, d.t, f.var) if ok and type(q) == "table" and #q == 2 and E.is(q[1]) then L = { E.text(q[1]), E.text(q[2]) } end end
    if #L == 2 then
      local p, q = E.parse((L[1]:gsub("^%+", ""))), E.parse((L[2]:gsub("^%+", "")))
      if E.is(p) and E.is(q) and E.equal(p * q, E.new(-1) / 4) then return val(p, setmetatable({}, { __index = { sample = { [f.var] = 1 } } })) > 0 and p - q or q - p, true end
    end
    return A.term("sqrt(" .. E.text(1 + d.t ^ 2) .. ")", f.o), false
  end
  function T.arclength(C, f, a, b)
    local t = element(f)
    return T.integral(C, new(t, f), a, b)
  end
  T.stepnames["arc length"] = "arclength"
  function T.stepkinds.arclength(C, w, f, rest)
    local a, b = bounds(C, rest)
    local d = f:diff()
    local t, free = element(f)
    w.math(d:label() .. "=" .. s(C, d.t) .. "\\quad\\Rightarrow\\quad 1+\\left(" .. d:label() .. "\\right)^2=" .. s(C, expanded(1 + d.t ^ 2, f.var)) .. (free and "=\\left(" .. s(C, t) .. "\\right)^2" or ""))
    w.next()
    finish(C, w, "L", { "=" .. int("\\sqrt{1+\\left(" .. d:label() .. "\\right)^2}", C, f, a, b), "=" .. int(s(C, t), C, f, a, b) }, new(t, f), a, b, one, "", 1)
  end
  function T.stepkinds.surface(C, w, f, rest)
    local a, b = bounds(C, rest)
    local d = f:diff()
    local t, free = element(f)
    w.text("Mantelfläche bei Drehung um die $" .. T.var(f) .. "$-Achse:", "Lateral surface for rotation about the $" .. T.var(f) .. "$-axis:")
    w.math(d:label() .. "=" .. s(C, d.t) .. "\\quad\\Rightarrow\\quad 1+\\left(" .. d:label() .. "\\right)^2=" .. s(C, expanded(1 + d.t ^ 2, f.var)) .. (free and "=\\left(" .. s(C, t) .. "\\right)^2" or ""))
    w.next()
    local g = new(f.t * t, f)
    finish(C, w, "M", { "=2\\pi" .. int(f:label() .. "\\sqrt{1+\\left(" .. d:label() .. "\\right)^2}", C, f, a, b), "=2\\pi" .. int(s(C, g.t), C, f, a, b) }, g, a, b, 2 * PI, "2\\pi", 2)
  end
  local function value(C, g, a, b, k) local t, v = T.integral(C, g, a, b) return t and k * t or v and val(k) * v or T.fail("Integral nicht bestimmt") end
  function T.values.volume(C, f, rest)
    local ax, r = rest:match("^([xy])%s+(.*)$")
    local a, b = bounds(C, r or rest)
    if ax == "y" then return value(C, new(E.var(f.var) * f.t, f), a, b, 2 * PI) end
    return value(C, new(expanded(f.t ^ 2, f.var), f), a, b, PI)
  end
  function T.values.surface(C, f, rest) local a, b = bounds(C, rest) return value(C, new(f.t * element(f), f), a, b, 2 * PI) end
  T.values["arc length"] = function(C, f, rest) local a, b = bounds(C, rest) return value(C, new(element(f), f), a, b, one) end
end
