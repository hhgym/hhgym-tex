-- hhgym-complex-coloring.lua -- Bibliothek coloring: Farbbilder, Nullstellen und Pole, Argumentprinzip
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Bilder: cplxDomain (Farbbild), cplxColorWheel (Farbkreis), cplxWinding (Kurve und Bildkurve), cplxLandscape
-- Texte: cplxZeros (Tabelle), cplxWindingSteps (Argumentprinzip)
-- Die Farbbilder sind PNG-Dateien neben der Ergebnisdatei (\jobname-cplx<n>.png).
return function(T)
local K, B, D, R, G, Pl, warn = T.K, T.B, T.D, T.R, T.G, T.Pl, T.warn
local Cf, Dc, View = require("hhgym-base-conformal"), require("hhgym-base-domaincolor"), require("hhgym-base-view")
local Q = require("hhgym-base-rational")
local X, S0 = T.geo, T.maps
local abs, min, max, cos, sin, rad, deg, floor, ceil, pi = math.abs, math.min, math.max, math.cos, math.sin, math.rad, math.deg, math.floor, math.ceil, math.pi
local value, new = G.rvalue, G.new
local function fail(s) error({ s }, 0) end
local function fmt(x) return K.fmt(x, 5) end

------------------------------------------------------------------------
-- Nullstellen und Pole
------------------------------------------------------------------------
-- Gleitkommazahl -> Bruch mit kleinem Nenner, Vielfaches von pi oder nil; dazu die Formel
local function nice(x, st)
  if abs(x) < 1e-6 then return 0, nil, true end
  for d = 1, 12 do
    local n = floor(x * d + 0.5)
    if abs(x - n / d) < 1e-7 * max(1, abs(x)) and (d < 7 or d == 8 or d == 10) then return n / d, (G.rtex(G.real(Q.new(n, d)), st)), true end
  end
  for _, d in ipairs { 1, 2, 3, 4, 6 } do
    local n = floor(x / pi * d + 0.5)
    if n ~= 0 and abs(x - n * pi / d) < 1e-7 * max(1, abs(x)) then
      local g = Q.new(n, d)
      local s = (abs(g.n) == 1 and "" or tostring(abs(g.n))) .. "\\pi"
      if g.d > 1 then s = "\\frac{" .. s .. "}{" .. g.d .. "}" end
      return n * pi / d, (n < 0 and "-" or "") .. s, true
    end
  end
  return x, (G.rtex(G.real(x), st)), false
end
local function label(q, st)                                     -- Formel, genau?
  if q.exact then return G.tex(q.z, st) end
  local a, s, g = nice(q.x, st)
  local b, t, h = nice(q.y, st)
  if not s and not t then return "0", true end
  if not t then return s, g end
  if t == "1" then t = "" elseif t == "-1" then t = "-" end
  t = t .. "\\cplxi "
  if not s then return t, h end
  return s .. (t:sub(1, 1) == "-" and "" or "+") .. t, g and h
end
local function smooth(t)                                        -- komplex differenzierbar aufgebaut?
  if t.op == "fun" then
    local k = t[1]
    return k ~= "conj" and k ~= "re" and k ~= "im" and k ~= "abs" and k ~= "arg" and smooth(t[2])
  end
  if t.op == "pow" then return smooth(t[1]) end
  if t.op == "sum" or t.op == "prod" then for _, e in ipairs(t) do if not smooth(e[2]) then return false end end end
  return true
end
-- { {x=, y=, z=, m=, exact=}, .. }; m < 0: Pol. window = nil: alle, nur bei Quotienten von Polynomen (sonst nil)
local function zeros(t, F, st, window)
  local p, q = S0.rational(t)
  local L = {}
  if p then
    if #p == 0 then return {} end
    local u, v = p, q
    while #v > 0 do local _, r = S0.pdiv(u, v) u, v = v, r end
    p, q = S0.pdiv(p, u), (S0.pdiv(q, u))
    for s, P in pairs { [1] = p, [-1] = q } do
      if #P > 1 then
        for _, e in ipairs(T.solve(P, st)) do
          local x, y = G.xy(e.z)
          L[#L + 1] = { x = x, y = y, z = e.z, m = s * (e.m or 1), exact = G.exact(e.z) }
        end
      end
    end
  elseif not smooth(t) then return {}
  elseif not window then return nil
  else
    L = Cf.zeros(F, window)
    for _, e in ipairs(L) do
      e.x, e.y = nice(e.x, st), (nice(e.y, st))
      e.z = new(e.x + 0.0, e.y + 0.0)
    end
  end
  local out = {}
  for _, e in ipairs(L) do
    if not window or e.x > window[1] - 1e-9 and e.x < window[2] + 1e-9 and e.y > window[3] - 1e-9 and e.y < window[4] + 1e-9 then out[#out + 1] = e end
  end
  table.sort(out, function(a, b)
    if (a.m > 0) ~= (b.m > 0) then return a.m > 0 end
    if abs(a.x - b.x) > 1e-9 then return a.x < b.x end
    return a.y > b.y
  end)
  return out
end
local function region(m, L)                                     -- Ausschnitt aus domain, range oder um die Stellen
  local e = 0
  for _, q in ipairs(L or {}) do e = max(e, abs(q.x), abs(q.y)) end
  local r = 2
  if L and e > 0 then
    local st = B.nice(1.6 * e, 4)
    r = st * ceil(1.6 * e / st - 1e-9)
  elseif not L then r = 4 end
  local function span(v)
    if v then
      local a, b = R.range(v)
      if a and a < b then return a, b end
      warn("Bereich wie -2:5 erwartet, nicht " .. tostring(v))
    end
    return nil
  end
  local a, b = span(m.domain)
  local c, d = span(m.range)
  if a and not c then
    local h = (b - a) / 2
    c, d = -h, h
  elseif c and not a then
    local h = (d - c) / 2
    a, b = -h, h
  end
  return { a or -r, b or r, c or -r, d or r }
end
local function coloring(m, cmd, default)
  local v = m.coloring
  if v == nil then return default end
  for _, n in ipairs(Dc.kinds) do if v == n then return v end end
  warn("\\" .. cmd .. ": coloring=" .. tostring(v) .. " gibt es nicht: " .. table.concat(Dc.kinds, ", "))
  return default
end
local function pngname(C, i) return (C.q.outfile:gsub("%.tex$", "")) .. (i and "-" .. i or "") .. ".png" end
local function put(C, file, x1, y1, x2, y2)
  C.o:emit(("\\cplxImage{%s}{%s}{%s}{%s}{%s}%%"):format(file, fmt(x1), fmt(y1), fmt(x2), fmt(y2)))
end
-- Zeichen fuer Nullstellen und Pole, dazu Beschriftung nach label
local function marks(C, m, L, P, place)                         -- P(q) -> Punkt in cm
  local n, k = 0, 0
  for _, q in ipairs(L) do
    local name
    if q.m > 0 then n = n + 1 name = "z" .. n else k = k + 1 name = "p" .. k end
    local p = P(q)
    C.o:node(q.m > 0 and "cplx zero" or "cplx pole mark", p, "")
    C.o:coordinate(C.name .. "-" .. name, p)
    local v = m.label or "none"
    local s, ok = label(q, C.st)
    local t
    if v == "order" then t = "$" .. abs(q.m) .. "$" else t = T.caption(v == "true" and true or v, name:sub(1, 1) .. "_{" .. name:sub(2) .. "}", s, ok) end
    if t then T.placed(C, "cplx label,cplx map text" .. (v == "order" and ",cplx order" or ""), p, place(t, name), "above right", 0.08, t) end
  end
end

------------------------------------------------------------------------
-- Farbkreis
------------------------------------------------------------------------
local function wheel(C, cx, cy, r, kind, file, gray, labels, px)
  local size = kind == "tiles" and 4 or 2
  local n = max(16, floor(2 * r * px))
  Dc.disk(file, n, kind, gray, size)
  put(C, file, cx - r, cy - r, cx + r, cy + r)
  C.o:param("cplx wheel", function(t) return cx + r * cos(t), cy + r * sin(t) end, function(t) return -r * sin(t), r * cos(t) end, 0, 2 * pi, 12)
  if labels then
    for w = 0, 359, labels do
      local a, b = cos(rad(w)), sin(rad(w))
      C.o:line("cplx tick", { cx + r * a, cy + r * b }, { cx + (r + 0.08) * a, cy + (r + 0.08) * b })
      local x = w
      if not C.st.positive and w > 180 then x = w - 360 end
      T.placed(C, "cplx tick label", { cx + (r + 0.08) * a, cy + (r + 0.08) * b }, nil, w, 0.05, "$" .. G.angletex(G.real(math.tointeger(x) or x), C.st) .. "$")
    end
  end
end
T.known.cplxColorWheel = "coloring;radius;angles;resolution;labels"
T.cmd.cplxColorWheel = function(q, m, C)
  local r = m.radius and Pl.length(m.radius) or 1.5
  local w = R.num(m.angles, 45)
  if w <= 0 then w = 45 end
  if r <= 0 then warn("\\cplxColorWheel: radius muss positiv sein") r = 1.5 end
  wheel(C, 0, 0, r, coloring(m, "cplxColorWheel", "smooth"), pngname(C), q.bw, K.bool(m.labels, true) and w, max(10, R.num(m.resolution, 80)))
end

------------------------------------------------------------------------
-- Farbbild
------------------------------------------------------------------------
T.known.cplxDomain = T.planekeys .. ";coloring;resolution;zeros;legend;label;variable;pos;dist"
T.cmd.cplxDomain = function(q, m, C, a)
  local ok = X.guarded("cplxDomain", function()
    local t = S0.read(a[1], C, S0.variable(m))
    local F = X.compile(t)
    local mark = K.bool(m.zeros, true)
    local kind = coloring(m, "cplxDomain", "smooth")
    local o = C.o
    local w
    local place = T.places(m)
    if q.scene then T.plane(C, m, nil) local v = C.V w = { v.x1, v.x2, v.y1, v.y2 }
    else
      w = region(m, zeros(t, F, C.st))
      if m.axes == nil or m.axes == "true" then m.axes = "frame" end
      m.domain, m.range = ("%.10g:%.10g"):format(w[1], w[2]), ("%.10g:%.10g"):format(w[3], w[4])
      m["axis names"] = m["axis names"] or ("$\\operatorname{Re}%s$,$\\operatorname{Im}%s$"):format(T.nametex(S0.variable(m)), T.nametex(S0.variable(m)))
      if not m.width and not m.unit then m.width = "5" end
    end
    local at = #o.L + 1
    local grid = m.grid
    if not q.scene then T.plane(C, m, {}) end
    local v = C.V
    local px = max(5, min(400, R.num(m.resolution, 60)))
    local file = pngname(C)
    Dc.image(file, F, w, max(8, floor((w[2] - w[1]) * v.u * px)), max(8, floor((w[4] - w[3]) * v.u * px)), kind, q.bw)
    local n = #o.L
    if q.scene then o:emit("\\begin{scope}[on background layer]") end
    put(C, file, w[1], w[3], w[2], w[4])
    if q.scene then o:emit("\\end{scope}")
    else
      local l, s = table.remove(o.L), table.remove(o.S)
      table.insert(o.L, at, l) table.insert(o.S, at, s)
    end
    o:track(w[1], w[3]) o:track(w[2], w[4])
    if mark then
      o:stage(2)
      marks(C, m, zeros(t, F, C.st, w), function(z) return v:p(z.x, z.y) end, place)
      o:stage(1)
    end
    if K.bool(m.legend, false) then
      local r = 0.7
      local b = v:p(w[2], w[4])
      -- Farbkreis rechts daneben, in cm
      o:emit("\\begin{scope}[x=1cm,y=1cm]")
      local co, xy = o.co, o.xy
      o.co, o.xy = nil, nil
      wheel(C, b[1] + r + 0.95, b[2] - r - 0.4, r, kind, pngname(C, "wheel"), q.bw, 90, 80)
      o.co, o.xy = co, xy
      o:emit("\\end{scope}")
    end
    return true
  end)
  if not ok and not C.V then T.plane(C, {}) end
end

------------------------------------------------------------------------
-- Tabelle der Nullstellen und Pole
------------------------------------------------------------------------
T.textknown.cplxZeros = "variable;domain;range;blank;gaps;seed"
T.texts.cplxZeros = function(a, m, C)
  local out
  local ok = X.guarded("cplxZeros", function()
    local t = S0.read(a[1], C, S0.variable(m))
    local F = X.compile(t)
    if not smooth(t) then fail("der Term mit conj, re, im, abs oder arg hat keine Pole und keine Ordnung") end
    local w = (m.domain or m.range or not S0.rational(t)) and region(m) or nil
    local L = zeros(t, F, C.st, w)
    local v = T.nametex(S0.variable(m))
    if #L == 0 then out = "\\ensuremath{\\text{" .. T.say(C, "keine Nullstellen und Pole", "no zeros and poles") .. "}}" return true end
    if #L > 16 then warn("\\cplxZeros: " .. #L .. " Stellen gefunden, die Tabelle zeigt 16; domain und range verkleinern") end
    local S = T.gapset(m, 3 * min(#L, 16))
    local function gap(i, s) return S[i] and "\\cplxgap{$" .. s .. "$}" or s end
    local rows = {}
    for i = 1, min(#L, 16) do
      local s, good = label(L[i], C.st)
      rows[i] = gap(3 * i - 2, (good and "" or "\\approx ") .. s) .. "&" .. gap(3 * i - 1, "\\text{" .. (L[i].m > 0 and T.say(C, "Nullstelle", "zero") or T.say(C, "Pol", "pole")) .. "}") .. "&" .. gap(3 * i, tostring(abs(L[i].m)))
    end
    out = "\\ensuremath{\\renewcommand\\arraystretch{1.35}\\begin{array}{c|c|c}" .. v .. "&\\text{" .. T.say(C, "Art", "type") .. "}&\\text{" .. T.say(C, "Ordnung", "order") .. "}\\\\\\hline "
      .. table.concat(rows, "\\\\") .. "\\end{array}}"
    return true
  end)
  return ok and out or "?"
end

------------------------------------------------------------------------
-- Argumentprinzip
------------------------------------------------------------------------
-- Kurve (Kreis oder Vieleck), Stellen darin und Umlaufzahl
local function contour(a, m, C)
  local t = S0.read(a[1], C, S0.variable(m))
  if not smooth(t) then fail("conj, re, im, abs und arg gehen hier nicht") end
  local F = X.compile(t)
  local Z, shapes = S0.parsefigure("cplxWinding", a[2], C, m)
  local c, inner, box
  if Z and #Z > 2 and #shapes == 0 then
    c = S0.polycurve(Z)
    local P, area = {}, 0
    for i, z in ipairs(Z) do P[i] = { G.xy(z) } end
    for i, p in ipairs(P) do local q = P[i % #P + 1] area = area + p[1] * q[2] - p[2] * q[1] end
    if area < 0 then local f, b = c.P, c.b c.P = function(s) return f(b - s) end end   -- gegen den Uhrzeigersinn
    function inner(x, y)
      local odd = false
      for i, p in ipairs(P) do
        local q = P[i % #P + 1]
        if (p[2] > y) ~= (q[2] > y) and x < p[1] + (y - p[2]) / (q[2] - p[2]) * (q[1] - p[1]) then odd = not odd end
      end
      return odd
    end
    box = { math.huge, -math.huge, math.huge, -math.huge }
    for _, p in ipairs(P) do box = { min(box[1], p[1]), max(box[2], p[1]), min(box[3], p[2]), max(box[4], p[2]) } end
  elseif not Z and #shapes == 1 and shapes[1].kind == "circle" then
    c = S0.shapecurve(shapes[1])
    local x, y = G.xy(shapes[1].c)
    local r = value(shapes[1].r)
    c.a, c.b = 0, 2 * pi
    function inner(u, v) return (u - x) ^ 2 + (v - y) ^ 2 < r * r end
    box = { x - r, x + r, y - r, y + r }
  else fail("die Kurve muss ein Kreis wie |z|=2 oder ein Vieleck aus mindestens drei Punkten sein") end
  local w = Cf.winding(function(s) return F(c.P(s)) end, c.a, c.b)
  if not w then fail("auf der Kurve liegt eine Nullstelle, ein Pol oder ein Verzweigungsschnitt") end
  local L = {}
  for _, q in ipairs(zeros(t, F, C.st, box)) do if inner(q.x, q.y) then L[#L + 1] = q end end
  return t, F, c, floor(w / (2 * pi) + 0.5), L, box
end
T.known.cplxWinding = S0.base:gsub("grid;", ""):gsub("grid step;", ""):gsub("angles;", "") .. ";grid;grid step;angles;arrows"
T.cmd.cplxWinding = function(_, m, C, a)
  local ok = X.guarded("cplxWinding", function()
    local t, F, c, n, L, box = contour(a, m, C)
    local e = 0.15 * max(box[2] - box[1], box[4] - box[3])
    local pre, img = { { box[1] - e, box[3] - e }, { box[2] + e, box[4] + e } }, {}
    S0.sample(c, F, img)
    local k = max(1, min(24, floor(R.num(m.arrows, 4))))
    local function arrows(S, f, style)
      for i = 1, k do
        local s = c.a + (c.b - c.a) * (i - 0.5) / k
        local x, y = f(s)
        local d = 1e-4 * (c.b - c.a)
        local u, v = f(s - d)
        local r = math.sqrt((x - u) ^ 2 + (y - v) ^ 2)
        if r > 0 and S0.inside(S.C.V, { x, y }) then
          local g = 0.12 / S.u / r
          C.o:line(style, T.parts.at(S, { x - g * (x - u), y - g * (y - v) }), T.parts.at(S, { x, y }))
        end
      end
    end
    local function image(s) return F(c.P(s)) end
    -- langer Weg: feiner abtasten
    c.n = max(48, 24 * (abs(n) + 1))
    S0.scene("cplxWinding", C, m, { f = t, dom = m.domain, ran = m.range, pre = pre, image = img, width = 3.9,
      under = T.caption(m.label == "none" and "none" or "value", nil, T.say(C, "\\text{Umläufe: }", "\\text{turns: }") .. n, true),
      left = function(S)
        C.o:stage(1)
        S0.trace(S, c, nil, "cplx loop,cplx series 1")
        arrows(S, c.P, "cplx loop arrow,cplx series 1")
        marks(C, m, L, function(q) return T.parts.at(S, { q.x, q.y }) end, S.place)
      end,
      right = function(S)
        C.o:stage(2)
        T.clip(C, function()
          C.o:stage(2)
          S0.trace(S, c, F, "cplx loop,cplx series 2")
          arrows(S, image, "cplx loop arrow,cplx series 2")
        end)
        C.o:node("cplx point", T.parts.at(S, { 0, 0 }), "")
      end })
    return true
  end)
  if not ok and not C.V then T.plane(C, {}) end
end
T.textknown.cplxWindingSteps = "variable;blank;gaps;seed;step;highlight"
T.texts.cplxWindingSteps = function(a, m, C)
  local L, count = {}, 0
  local function gap(s) count = count + 1 return { count, s } end
  local ok = X.guarded("cplxWindingSteps", function()
    local _, _, _, n, Z = contour(a, m, C)
    local v = T.nametex(S0.variable(m))
    local N, P = {}, {}
    local function row(list, sign, words)
      local sum, terms, places, good = 0, {}, {}, true
      for _, q in ipairs(Z) do
        if q.m * sign > 0 then
          sum = sum + abs(q.m)
          terms[#terms + 1] = tostring(abs(q.m))
          local s, g = label(q, C.st)
          places[#places + 1], good = s, good and g
        end
      end
      L[#L + 1] = { "\\text{" .. words .. "}", "\\;", gap(#places > 0 and (good and "" or "\\approx ") .. table.concat(places, ",\\;") or "\\text{" .. T.say(C, "keine", "none") .. "}") }
      L[#L + 1] = { sign > 0 and "N" or "P", "=", gap((#terms > 1 and table.concat(terms, "+") .. "=" or "") .. sum) }
      return sum
    end
    local x = row(N, 1, T.say(C, "Nullstellen innen:", "zeros inside:"))
    local y = row(P, -1, T.say(C, "Pole innen:", "poles inside:"))
    if x - y ~= n then warn("\\cplxWindingSteps: nicht alle Nullstellen und Pole im Inneren gefunden") end
    L[#L + 1] = { "\\frac{1}{2\\pi\\cplxi}\\oint\\frac{f'(" .. v .. ")}{f(" .. v .. ")}\\,\\mathrm{d}" .. v, "=N-P=" .. x .. "-" .. y .. "=", gap(tostring(n)) }
    local de = n == 0 and "das Bild umläuft $0$ nicht" or "das Bild umläuft $0$ " .. (abs(n) == 1 and "einmal" or "$" .. abs(n) .. "$-mal") .. (n < 0 and " rechtsherum" or " linksherum")
    local en = n == 0 and "the image does not wind around $0$" or "the image winds around $0$ " .. (abs(n) == 1 and "once" or "$" .. abs(n) .. "$ times") .. (n < 0 and " clockwise" or " counterclockwise")
    L[#L + 1] = { "", "\\Rightarrow\\quad ", gap("\\text{" .. T.say(C, de, en) .. "}") }
    return true
  end)
  if not ok then return "?" end
  return T.lines(m, L, count)
end

------------------------------------------------------------------------
-- Betragsgebirge
------------------------------------------------------------------------
T.known.cplxLandscape = "domain;range;height;width;ratio;view;coloring;resolution;samples;axes;axis names;ticks;zeros;label;variable;pos;dist"
T.cmd.cplxLandscape = function(q, m, C, a)
  X.guarded("cplxLandscape", function()
    if q.scene then fail("das Betragsgebirge ist raeumlich und passt nicht in die Umgebung complexplane") end
    local t = S0.read(a[1], C, S0.variable(m))
    local F = X.compile(t)
    local place = T.places(m)
    local w = region(m, zeros(t, F, C.st))
    local lx, ly = w[2] - w[1], w[4] - w[3]
    local H = R.num(m.height, 0)
    if H <= 0 then                                              -- Hoehe: die meisten Werte passen hinein
      local V = {}
      for i = 0, 24 do for j = 0, 24 do
        local u, v = F(w[1] + (i + 0.5) / 25 * lx, w[3] + (j + 0.5) / 25 * ly)
        local s = math.sqrt(u * u + v * v)
        if s == s and s < 1e9 then V[#V + 1] = s end
      end end
      table.sort(V)
      H = max(1e-9, #V > 0 and V[ceil(0.93 * #V)] or 1)
      local st = B.nice(H, 4)
      H = st * ceil(H / st - 1e-9)
    end
    local az, el = View.angles(m.view, -60, 32)
    el = max(5, min(85, el))
    local V = View.new { az = az, el = el }
    local ratio = R.num(m.ratio, 0.6)
    if ratio <= 0 then ratio = 0.6 end
    local scale = ratio * max(lx, ly) / H                       -- Hoehe relativ zur Grundflaeche
    -- Groesse aus der Breite des Quaders
    local lo, hi = math.huge, -math.huge
    for _, x in ipairs { -lx / 2, lx / 2 } do for _, y in ipairs { -ly / 2, ly / 2 } do local u = V.proj { x, y, 0 } lo, hi = min(lo, u), max(hi, u) end end
    local u = (Pl.length(m.width or "6.5") or 6.5) / (hi - lo)
    V = View.new { az = az, el = el, scale = u }
    local px = max(10, min(300, R.num(m.resolution, 70)))
    local file = pngname(C)
    local n = floor(max(20, min(500, R.num(m.samples, 240))))
    local x1, x2, y1, y2 = Dc.surface(file, { f = F, window = w, height = H, scale = scale, view = V, n = n, pixels = px, kind = coloring(m, "cplxLandscape", "phase"), gray = q.bw })
    local o = C.o
    local cx, cy = (w[1] + w[2]) / 2, (w[3] + w[4]) / 2
    local function P(x, y, z) local a, b = V.proj { x - cx, y - cy, (z or 0) * scale } return { a, b } end
    -- vordere Ecke und die beiden Kanten dort
    local fx, fy = V.v[1] >= 0 and w[2] or w[1], V.v[2] >= 0 and w[4] or w[3]
    local bx, by = w[1] + w[2] - fx, w[3] + w[4] - fy
    local axes = K.bool(m.axes, true)
    if axes then
      -- Rueckwaende: Kanten hinter dem Gebirge
      o:poly("cplx box", { P(fx, by), P(bx, by), P(bx, fy) })
      o:line("cplx box", P(bx, by), P(bx, by, H))
      o:line("cplx box", P(fx, by), P(fx, by, H))
      o:line("cplx box", P(bx, fy), P(bx, fy, H))
      o:poly("cplx box", { P(fx, by, H), P(bx, by, H), P(bx, fy, H) })
    end
    put(C, file, x1, y1, x2, y2)
    o:track(x1, y1) o:track(x2, y2)
    if axes then
      local names = { "$\\operatorname{Re}" .. T.nametex(S0.variable(m)) .. "$", "$\\operatorname{Im}" .. T.nametex(S0.variable(m)) .. "$", "$|f(" .. T.nametex(S0.variable(m)) .. ")|$" }
      if type(m["axis names"]) == "string" then
        names = {}
        if m["axis names"] ~= "none" then for i, s in ipairs(K.splittop(K.stripbraces(m["axis names"]))) do names[i] = K.stripbraces(s) end end
      end
      o:line("cplx axis", P(w[1], fy), P(w[2], fy))
      o:line("cplx axis", P(fx, w[3]), P(fx, w[4]))
      -- Hochachse an der linken der beiden seitlichen Ecken
      local e1, e2 = { fx, by }, { bx, fy }
      local side = P(e1[1], e1[2])[1] < P(e2[1], e2[2])[1] and e1 or e2
      o:line("cplx axis", P(side[1], side[2]), P(side[1], side[2], H))
      local function ticks(lo, hi, len, point, dir, name, key, im)
        local st = m.ticks == "none" and nil or R.num(m.ticks, B.nice(0.9 / len * (hi - lo), 1))
        local l = math.sqrt(dir[1] ^ 2 + dir[2] ^ 2)
        local d = { dir[1] / l, dir[2] / l }
        local g = deg(math.atan(d[2], d[1]))
        for _, x in ipairs(st and st > 0 and T.multiples(lo, hi, st) or {}) do
          local p = point(x)
          o:line("cplx tick", p, { p[1] + 0.1 * d[1], p[2] + 0.1 * d[2] })
          local s = im and T.imtick(x, st, C.lang) or T.ticktext(x, st, C.lang)
          T.placed(C, "cplx tick label", { p[1] + 0.1 * d[1], p[2] + 0.1 * d[2] }, nil, g, 0.04, "$" .. s .. "$")
        end
        if name then
          local p = point((lo + hi) / 2)
          T.placed(C, "cplx axis label", { p[1] + 0.55 * d[1], p[2] + 0.55 * d[2] }, place(name, key), g, 0.05, name)
        end
      end
      local function len(p, r) return math.sqrt((p[1] - r[1]) ^ 2 + (p[2] - r[2]) ^ 2) end
      local ox, oy = P(fx, fy), P(fx, by)
      ticks(w[1], w[2], len(P(w[1], fy), P(w[2], fy)), function(x) return P(x, fy) end, { ox[1] - oy[1], ox[2] - oy[2] }, names[1], "re")
      oy = P(bx, fy)
      ticks(w[3], w[4], len(P(fx, w[3]), P(fx, w[4])), function(y) return P(fx, y) end, { ox[1] - oy[1], ox[2] - oy[2] }, names[2], "im", true)
      ticks(0, H, len(P(0, 0, 0), P(0, 0, H)), function(z) return P(side[1], side[2], z) end, { -1, 0 }, names[3], "f")
    end
    return true
  end)
end
T.colors = { zeros = zeros, label = label, nice = nice, smooth = smooth, region = region, coloring = coloring, pngname = pngname, put = put, contour = contour }
end
