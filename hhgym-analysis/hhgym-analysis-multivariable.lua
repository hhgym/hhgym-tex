-- hhgym-analysis-multivariable.lua -- Bibliothek multivariable: z = f(x,y)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--   g = T.read2(C, "f(x,y)=x^2+y^2"): g.t Term, g(x, y) Zahl, g.name, g:label(), g:d("x"), g.critical
return function(T)
  T.need("solids")
  local A, S, E, K, Cal, Eq = T.A, T.S, T.E, T.K, T.Cal, T.Eq
  local abs, max, min, huge = math.abs, math.max, math.min, math.huge
  local zero, one = E.new(0), E.new(1)
  local function term(C, s) local t, err = A.term(s, C.o) if not E.is(t) then T.fail(err or "'" .. tostring(s) .. "' ist keine Zahl") end return t end
  local function s(C, t) return A.short(t, C.o) end
  local function off(v) return v == "none" or v == "false" end
  local M = {}
  M.__index = M
  function M.__call(g, x, y) return E.value(g.t, { x = x, y = y }) end
  function M:label(a, b) return A.nametex(self.name) .. "(" .. (a or "x") .. "," .. (b or "y") .. ")" end
  function M:at(a, b) return E.subst(E.subst(self.t, { x = E.var("x_9"), y = E.var("y_9") }), { x_9 = a, y_9 = b }) end
  function M:d(v) return setmetatable({ t = Cal.diff(self.t, v, 1), name = self.name .. (self.name:find("_") and v or "_" .. v), C = self.C }, M) end
  function M:tex() return self.source or s(self.C, self.t) end
  function T.read2(C, text)
    local name, body = K.trim(text):match("^(%a[%w_]*)%(%s*x%s*,%s*y%s*%)%s*=%s*(.+)$")
    body = body or text
    local f, err = A.read((name or "f") .. "(x)=" .. body, setmetatable({ sample = { y = 1.3 } }, { __index = C.o }))
    if not f then T.fail(err) end
    for _, p in ipairs(f.params) do if p ~= "y" then T.fail("Parameter " .. p .. " braucht einen Wert (values={" .. p .. "=..})") end end
    local g = setmetatable({ t = f.t, name = name or "f", C = C, src = f.pieces[1].src, lua = f.lua }, M)
    local ok, tex = pcall(f.tex, f, C.o)
    g.source = ok and tex or nil
    return g
  end
  -- Schreibweise von hhgym-solids: Winkel in Grad
  local function solidexpr(t)
    local u = E.text(t)
    local function conv(u)
      local out, i = "", 1
      while i <= #u do
        local w = u:match("^[%a_][%w_]*", i)
        if w then
          local b = u:match("^%b()", i + #w)
          if b then
            local inner = b:sub(2, -2)
            if w == "pow" or w == "root" then local q = K.splittop(inner) out = out .. "((" .. conv(q[1]) .. ")^(" .. (w == "root" and "1/" or "") .. "(" .. conv(q[2]) .. ")))"
            elseif w == "sin" or w == "cos" or w == "tan" then out = out .. w .. "(deg(" .. conv(inner) .. "))"
            elseif w == "atan" or w == "asin" or w == "acos" then out = out .. "rad(" .. w .. "(" .. conv(inner) .. "))"
            else out = out .. w .. "(" .. conv(inner) .. ")" end
            i = i + #w + #b
          else out = out .. w i = i + #w end
        else out = out .. u:sub(i, i) i = i + 1 end
      end
      return out
    end
    return conv(u)
  end
  local function box(C, m, default)
    local a, b = T.range(C, m.x)
    local c, d = T.range(C, m.y)
    a, b = T.num(C, a) or -(default or 2), T.num(C, b) or default or 2
    c, d = T.num(C, c) or a, T.num(C, d) or b
    return a, b, c, d
  end
  local function p3(x, y, z) return "(" .. K.fmt(x, 4) .. "," .. K.fmt(y, 4) .. "," .. K.fmt(z, 4) .. ")" end

  ----------------------------------------------------------------------
  -- Flaeche im Raum
  ----------------------------------------------------------------------
  T.textknown.Surface = "x;y;z;zscale;view;scale;size;opacity;color;scene;show code;axes;samples;palette;edges;traces;contours;point;plane;gradient;levels;label"
  function T.texts.Surface(C, m, args)
    local f = T.read2(C, args[1])
    local a, b, c, d = box(C, m)
    local z1, z2 = T.range(C, m.z)
    z1, z2 = T.num(C, z1), T.num(C, z2)
    local lo, hi = huge, -huge
    for i = 0, 24 do for j = 0, 24 do local z = f(a + (b - a) * i / 24, c + (d - c) * j / 24) if z == z and abs(z) < 1e6 then lo, hi = min(lo, z), max(hi, z) end end end
    if lo == huge then T.fail("f ist im Bereich nicht definiert") end
    lo, hi = z1 or lo, z2 or hi
    local span = max(b - a, d - c)
    local k = T.num(C, m.zscale) or 1           -- Hoehe stauchen, damit das Bild nicht zu hoch wird
    if not m.zscale then local h = hi - lo if h > 1.1 * span then k = T.nice(1.1 * span / h, 1) if k > 1.1 * span / h then k = k / 2 end end if h > 1e-9 and h < 0.25 * span then k = T.nice(0.5 * span / h, 1) end end
    local L = {}
    local zz = zero + E.new(T.tidy(k)) * f.t
    local n = T.num(C, m.samples, 24)
    local function axes()
      if off(m.axes) then return end
      local top = max(hi, 0) * k + 0.15 * span
      L[#L + 1] = ("\\solidAxes[length={%s,%s,%s}, labels={$x$,$y$,$z$}%s]"):format(K.fmt(max(b, 0) + 0.18 * span, 3), K.fmt(max(d, 0) + 0.18 * span, 3), K.fmt(top, 3), (a < 0 or c < 0 or lo < 0) and "" or "")
    end
    axes()
    local clamp = solidexpr(zz)
    if z1 or z2 then clamp = "min(max(" .. clamp .. "," .. T.tidy(lo * k) .. ")," .. T.tidy(hi * k) .. ")" end
    local op = T.num(C, m.opacity, (m.plane or m.traces or m.point) and 0.75 or 1)
    L[#L + 1] = "\\solidDraw[f={" .. clamp .. "}, x range={" .. T.tidy(a) .. "," .. T.tidy(b) .. "}, y range={" .. T.tidy(c) .. "," .. T.tidy(d) .. "}, grid={" .. n .. "," .. n .. "}, "
      .. (m.color == nil and "color by=z, palette={" .. K.stripbraces(m.palette or "anacolor!80!black,anacolor!40,anasecond!25,anasecond!70") .. "}, " or "fill=" .. K.stripbraces(m.color) .. ", ")
      .. (T.flag(m.edges, false) and "grid lines, crease=0, " or "edges=false, ") .. (op < 1 and "opacity=" .. T.tidy(op) .. ", " or "") .. "hidden edges=none]{surface}"
    L[#L] = L[#L]:gsub("grid lines, ", "")
    local lift = 0.004 * span
    local function path(P, o) local q = {} for i, p in ipairs(P) do q[i] = p3(p[1], p[2], p[3]) end return "\\solidPath[" .. o .. "]{" .. table.concat(q, ",") .. "}" end
    for _, t in ipairs(T.list(m.traces)) do      -- Schnittkurven x=1, y=0
      local v, x0 = t:match("^%s*([xy])%s*=%s*(.+)$")
      if not v then T.fail("traces={x=1,y=0}") end
      x0 = T.num(C, x0)
      local P = {}
      for i = 0, 40 do local x, y if v == "x" then x, y = x0, c + (d - c) * i / 40 else x, y = a + (b - a) * i / 40, x0 end local z = f(x, y) if z == z and z >= lo - 1e-9 and z <= hi + 1e-9 then P[#P + 1] = { x, y, z * k + lift } end end
      if #P > 1 then L[#L + 1] = path(P, "color=anasecond, width=1.2, hidden=false") end
    end
    if m.contours then                           -- Hoehenlinien auf der Flaeche
      local G = require("hhgym-base-curves")
      local V = m.contours ~= true and T.numbers(C, m.contours) or nil
      if not V then V = {} local st = T.nice(hi - lo, 6) for j = math.ceil(lo / st), math.floor(hi / st) do V[#V + 1] = j * st end end
      for i, q in ipairs(G.contours(function(x, y) return f(x, y) end, { a, b, c, d }, 30, 30, V)) do
        for _, line in ipairs(q.lines or q) do local P = {} for j, p in ipairs(line) do if type(p) == "table" then P[#P + 1] = { p[1], p[2], (q.level or V[i]) * k + lift } end end if #P > 1 then L[#L + 1] = path(P, "color=black, width=0.5, hidden=false") end end
      end
    end
    if m.point or m.plane then
      local q = T.list(m.plane and m.plane ~= true and m.plane or m.point)
      local x0, y0 = T.num(C, q[1]), T.num(C, q[2])
      if not x0 or not y0 then T.fail("point={1,2}") end
      local z0 = f(x0, y0)
      if m.plane then
        local fx, fy = f:d("x")(x0, y0), f:d("y")(x0, y0)
        local r = 0.28 * span
        local P = {}
        for _, e in ipairs { { -r, -r }, { r, -r }, { r, r }, { -r, r } } do P[#P + 1] = { x0 + e[1], y0 + e[2], (z0 + fx * e[1] + fy * e[2]) * k } end
        local v = {} for i, p in ipairs(P) do v[i] = p3(p[1], p[2], p[3]) end
        L[#L + 1] = "\\solidDraw[vertices={" .. table.concat(v, ",") .. "}, faces={{1,2,3,4},{4,3,2,1}}, orient=false, fill=anathird!40, opacity=0.7]{custom}"
      end
      if not off(m.label) then L[#L + 1] = "\\solidPoint[label=$P$, pos=above]{P}{" .. p3(x0, y0, z0 * k + lift) .. "}" end
    end
    return T.space(C, m, L, max(span * 1.25, (hi - lo) * k), "{-60}{28}")
  end
  T.textknown.TangentPlane = T.textknown.Surface
  function T.texts.TangentPlane(C, m, args)
    m.plane = "{" .. args[2] .. "," .. args[3] .. "}"
    return T.texts.Surface(C, m, { args[1] })
  end

  ----------------------------------------------------------------------
  -- Hoehenlinien, Gradientenfeld
  ----------------------------------------------------------------------
  local critical
  local function window2(F, m)
    local a, b = T.range(F.C, F:scene().m.x or m.x)
    local c, d = T.range(F.C, F:scene().m.y or m.y)
    a, b = T.num(F.C, a) or -3, T.num(F.C, b) or 3
    c, d = T.num(F.C, c) or a, T.num(F.C, d) or b
    F:see(a, b, c, d)
    local sm = F:scene().m
    if sm.equal == nil then sm.equal = "true" if not sm.width and not m.width then sm.width = "5" end if not F:scene().m.height then sm.height = nil end end
    return a, b, c, d
  end
  T.known.Contours = "levels;label;critical;constraint;filled"
  function T.cmd.Contours(F, m, args)
    local C = F.C
    local f = T.read2(C, args[1])
    local a, b, c, d = window2(F, m)
    local V = m.levels and T.numbers(C, m.levels)
    if not V or #V == 1 and not tostring(m.levels):find("[%.,]") and V[1] >= 3 and V[1] == math.floor(V[1]) and not m.levels:match("^{") then
      local n = V and V[1] or 8
      local Z = {}
      for i = 0, 20 do for j = 0, 20 do local z = f(a + (b - a) * i / 20, c + (d - c) * j / 20) if z == z and abs(z) < 1e6 then Z[#Z + 1] = z end end end
      table.sort(Z)
      local lo, hi = Z[1], Z[math.floor(#Z * 0.92)]
      local st = T.nice(hi - lo, n)
      V = {}
      for j = math.ceil(lo / st - 1e-9), math.floor(hi / st + 1e-9) do V[#V + 1] = j * st end
    end
    return function()
      local lv = {}
      for i, v in ipairs(V) do lv[i] = T.tidy(v) end
      F:tex("\\tkzFnImplicit[" .. F:opt("ana contour", F.rest, "level={" .. table.concat(lv, ",") .. "}, samples=80") .. "]{" .. f.lua .. "}")
      if not off(m.label) then                   -- Zahlen entlang eines Strahls schraeg nach oben
        local x0, y0 = (a + b) / 2, (c + d) / 2
        for i, v in ipairs(V) do
          local done
          for _, w in ipairs { 50, 130, 230, 310, 20, 160, 90, 0, 180, 270 } do
            local old
            local w1 = math.rad(w + (i % 2) * 14)
            for r = 0, 1, 0.005 do
              local x, y = x0 + r * (b - a) * 0.62 * math.cos(w1), y0 + r * (d - c) * 0.62 * math.sin(w1)
              if x < a + 0.04 * (b - a) or x > b - 0.04 * (b - a) or y < c + 0.04 * (d - c) or y > d - 0.04 * (d - c) then break end
              local z = f(x, y) - v
              if old and old * z < 0 and r > 0.04 then
                local p = F:cm(x, y)
                local free = true
                for _, q in ipairs(F:scene().boxes) do if not q.soft and abs(q[1] - p[1]) < 0.42 and abs(q[2] - p[2]) < 0.26 then free = false end end
                if free then done = true F:tex("\\node[ana contour label] at " .. F:co(x, y) .. " {$" .. T.fixed(C, v, 2) .. "$};") local b0 = F:scene().boxes b0[#b0 + 1] = { p[1], p[2], 0.2, 0.13 } break end
              end
              old = z
            end
            if done then break end
          end
        end
      end
      if m.constraint and m.constraint ~= "false" then
        F:next()
        local l, r = K.stripbraces(m.constraint):match("^(.-)=(.*)$")
        local g = T.read2(C, r and "(" .. l .. ")-(" .. r .. ")" or m.constraint)
        F:tex("\\tkzFnImplicit[ana constraint, samples=100]{" .. g.lua .. "}")
      end
      if T.flag(m.critical) then
        F:next()
        local n = {}
        for _, p in ipairs(critical(C, f)) do
          F:point(p.x, p.y, "ana critical")
          F:label { text = T.math(({ max = C.lang == "de" and "H" or "M", min = C.lang == "de" and "T" or "m", saddle = "S" })[p.kind] or "P"), name = p.kind, x = p.x, y = p.y, style = "ana point label" }
        end
      end
    end
  end
  T.known.GradientField = "n;scale;unit"
  function T.cmd.GradientField(F, m, args)
    local C = F.C
    local f = T.read2(C, args[1])
    local a, b, c, d = window2(F, m)
    local fx, fy = f:d("x"), f:d("y")
    local n = T.num(C, m.n, 9)
    return function()
      local L, big = {}, 0
      for i = 0, n - 1 do for j = 0, n - 1 do
        local x, y = a + (b - a) * (i + 0.5) / n, c + (d - c) * (j + 0.5) / n
        local u, v = fx(x, y), fy(x, y)
        local l = math.sqrt(u * u + v * v)
        if l == l and l < 1e6 then L[#L + 1] = { x, y, u, v, l } big = max(big, l) end
      end end
      local h = (b - a) / n * 0.95 * T.num(C, m.scale, 1)
      for _, p in ipairs(L) do
        if p[5] > 1e-6 * big then
          local k = T.flag(m.unit) and h / p[5] or h * (p[5] / big) ^ 0.5 / p[5]   -- Laengen gestaucht, damit kleine sichtbar bleiben
          F:tex("\\draw[" .. F:opt("ana gradient", F.rest) .. "] " .. F:co(p[1] - k * p[3] / 2, p[2] - k * p[4] / 2) .. "--" .. F:co(p[1] + k * p[3] / 2, p[2] + k * p[4] / 2) .. ";")
        end
      end
    end
  end

  ----------------------------------------------------------------------
  -- Gleichungssysteme p(x,y)=0, q(x,y)=0
  ----------------------------------------------------------------------
  local function solve(t, v, C) local ok, L = pcall(Eq.solve, E.text(t) .. "=0", v, C.o) local R0, full = {}, ok and L ~= nil for _, c in ipairs(ok and L or {}) do if c.kind ~= "finite" and c.kind ~= "none" and c.kind ~= "all" then full = false end for _, z in ipairs(c.solutions or {}) do if z.t and not z.integer then R0[#R0 + 1] = z.t else full = false end end end return R0, full end
  local function system(C, p, q)
    local out, seen, complete = {}, {}, true
    local function add(x, y)
      local u, v = E.value(x, {}), E.value(y, {})
      if u ~= u or v ~= v then return end
      if abs(E.value(p, { x = u, y = v })) > 1e-7 or abs(E.value(q, { x = u, y = v })) > 1e-7 then return end
      local key = ("%.7f;%.7f"):format(u + 0.0, v + 0.0):gsub("%-0%.0000000", "0.0000000")
      if not seen[key] then seen[key] = true out[#out + 1] = { x = u, y = v, xt = x, yt = y } end
    end
    local function factors(t) local ok, L = pcall(E.factor, t) local R0 = {} if ok then for _, f in ipairs(L) do if f.m > 0 and (E.has(f.t, "x") or E.has(f.t, "y")) then R0[#R0 + 1] = f.t end end end return #R0 > 0 and R0 or { t } end
    for _, a in ipairs(factors(p)) do for _, b in ipairs(factors(q)) do
      local hit
      for _, e in ipairs { { a, b }, { b, a } } do
        for _, v in ipairs { "y", "x" } do
          if not hit and E.has(e[1], v) then
            local P, n = E.poly(e[1], v)
            if P and n <= 2 or not P then
              local L, full = solve(e[1], v, C)
              if #L > 0 and full then
                hit = true
                local w = v == "y" and "x" or "y"
                for _, t in ipairs(L) do
                  local rest = E.subst(e[2], { [v] = t })
                  if rest:iszero() then complete = false
                  elseif E.has(rest, w) then
                    local X, all = solve(rest, w, C)
                    complete = complete and all
                    for _, x in ipairs(X) do local y = E.subst(t, { [w] = x }) if v == "y" then add(x, y) else add(y, x) end end
                  end
                end
              end
            end
          end
        end
      end
      if not hit and not (E.has(a, "x") or E.has(a, "y")) then elseif not hit then complete = false end
    end end
    table.sort(out, function(g, h) return g.x < h.x - 1e-9 or abs(g.x - h.x) < 1e-9 and g.y < h.y end)
    return out, complete
  end
  function critical(C, f)
    local fx, fy = f:d("x"), f:d("y")
    local L, complete = system(C, fx.t, fy.t)
    for _, p in ipairs(L) do
      p.a, p.b, p.c = fx:d("x"):at(p.xt, p.yt), fx:d("y"):at(p.xt, p.yt), fy:d("y"):at(p.xt, p.yt)
      p.det = p.a * p.c - p.b * p.b
      local D, a = E.value(p.det, {}), E.value(p.a, {})
      p.kind = D > 1e-12 and (a > 0 and "min" or "max") or D < -1e-12 and "saddle" or "open"
      p.z = f:at(p.xt, p.yt)
    end
    L.complete = complete
    return L
  end
  T.critical2 = critical

  ----------------------------------------------------------------------
  -- Rechenwege
  ----------------------------------------------------------------------
  local function kind(name, long, fn)
    T.stepkinds[name .. "!"] = true
    for _, l in ipairs(long) do T.stepnames[l] = name end
    T.stepkinds[name] = function(C, w, text, rest, m) return fn(C, w, T.read2(C, text), rest, m) end
  end
  local function point(C, rest)
    local q = T.list((K.trim(rest):gsub("^at%s+", ""):gsub("%s+", ",")))
    if #q < 2 then T.fail("einen Punkt angeben, etwa 1 2") end
    return term(C, q[1]), term(C, q[2]), q
  end
  local function vec(C, a, b) return "\\begin{pmatrix}" .. s(C, a) .. "\\\\" .. s(C, b) .. "\\end{pmatrix}" end
  local function partials(C, w, f)
    local fx, fy = f:d("x"), f:d("y")
    w.math("\\begin{aligned}" .. fx:label() .. "&=" .. T.gap(C, s(C, fx.t)) .. "\\\\" .. fy:label() .. "&=" .. T.gap(C, s(C, fy.t)) .. "\\end{aligned}")
    return fx, fy
  end
  kind("partial", { "partial derivatives" }, function(C, w, f, rest)
    w.text("Partielle Ableitungen (die andere Variable gilt als Konstante):", "Partial derivatives (the other variable is treated as a constant):")
    local fx, fy = partials(C, w, f)
    if rest == "2" or rest == "second" then
      w.next()
      w.text("Zweite partielle Ableitungen:", "Second partial derivatives:")
      w.math("\\begin{aligned}" .. fx:d("x"):label() .. "&=" .. s(C, fx:d("x").t) .. "\\\\" .. fx:d("y"):label() .. "&=" .. fy:d("x"):label() .. "=" .. s(C, fx:d("y").t) .. "\\\\" .. fy:d("y"):label() .. "&=" .. s(C, fy:d("y").t) .. "\\end{aligned}")
    end
  end)
  kind("gradient", {}, function(C, w, f, rest)
    local fx, fy = f:d("x"), f:d("y")
    w.math("\\nabla " .. f:label() .. "=" .. vec(C, fx.t, fy.t))
    if rest ~= "" then
      w.next()
      local a, b = point(C, rest)
      local u, v = fx:at(a, b), fy:at(a, b)
      w.math("\\nabla " .. f:label(s(C, a), s(C, b)) .. "=" .. T.gap(C, vec(C, u, v)))
      local l = E.apply("sqrt", u * u + v * v)
      w.text("In diese Richtung steigt $" .. A.nametex(f.name) .. "$ am stärksten, mit der Steigung", "In this direction $" .. A.nametex(f.name) .. "$ increases fastest, with slope")
      w.math("\\left|\\nabla " .. f:label(s(C, a), s(C, b)) .. "\\right|=" .. s(C, l) .. (s(C, l):match("^%d+$") and "" or T.near(C, E.value(l, {}), C.digits or 3)))
    end
  end)
  kind("directional", { "directional derivative" }, function(C, w, f, rest)
    local p, d = rest:match("^(.-)%s+direction%s+(.+)$")
    if not p then T.fail("directional derivative 1 2 direction 3 4") end
    local a, b = point(C, p)
    local u, v = point(C, d)
    local l = E.apply("sqrt", u * u + v * v)
    w.text("Richtung normieren:", "Normalise the direction:")
    w.math("\\vec e=\\frac{1}{" .. s(C, l) .. "}" .. vec(C, u, v))
    w.next()
    local gx, gy = f:d("x"):at(a, b), f:d("y"):at(a, b)
    local r = (gx * u + gy * v) / l
    w.chain("\\frac{\\partial " .. A.nametex(f.name) .. "}{\\partial\\vec e}(" .. s(C, a) .. "," .. s(C, b) .. ")", { "=\\nabla " .. f:label(s(C, a), s(C, b)) .. "\\cdot\\vec e", "=" .. vec(C, gx, gy) .. "\\cdot\\frac{1}{" .. s(C, l) .. "}" .. vec(C, u, v), "=" .. s(C, r) .. (s(C, r):match("^%-?%d+$") and "" or T.near(C, E.value(r, {}), C.digits or 3)) })
  end)
  kind("tangentplane", { "tangent plane" }, function(C, w, f, rest)
    local a, b = point(C, rest)
    local z, u, v = f:at(a, b), f:d("x"):at(a, b), f:d("y"):at(a, b)
    partials(C, w, f)
    w.next()
    local pa, pb = s(C, a), s(C, b)
    w.math(f:label(pa, pb) .. "=" .. s(C, z) .. ",\\quad " .. f:d("x"):label(pa, pb) .. "=" .. s(C, u) .. ",\\quad " .. f:d("y"):label(pa, pb) .. "=" .. s(C, v))
    w.next()
    w.text("Tangentialebene:", "Tangent plane:")
    w.chain("z", { "=" .. f:label("x_0", "y_0") .. "+" .. f:d("x"):label("x_0", "y_0") .. "\\,(x-x_0)+" .. f:d("y"):label("x_0", "y_0") .. "\\,(y-y_0)", "=" .. s(C, z + u * (E.var("x") - a) + v * (E.var("y") - b)) })
  end)
  local function hessian(C, a, b, c) return "\\begin{pmatrix}" .. s(C, a) .. "&" .. s(C, b) .. "\\\\" .. s(C, b) .. "&" .. s(C, c) .. "\\end{pmatrix}" end
  kind("hessian", { "hesse", "hessian matrix" }, function(C, w, f, rest)
    local fx, fy = f:d("x"), f:d("y")
    w.math("H_" .. A.nametex(f.name) .. "(x,y)=" .. hessian(C, fx:d("x").t, fx:d("y").t, fy:d("y").t))
    if rest ~= "" then
      local a, b = point(C, rest)
      local p, q, r = fx:d("x"):at(a, b), fx:d("y"):at(a, b), fy:d("y"):at(a, b)
      w.math("H_" .. A.nametex(f.name) .. "(" .. s(C, a) .. "," .. s(C, b) .. ")=" .. hessian(C, p, q, r) .. ",\\qquad\\det H=" .. s(C, p * r - q * q))
    end
  end)
  kind("critical", { "critical points", "extrema of two variables" }, function(C, w, f)
    w.text("Notwendige Bedingung: $\\nabla " .. f:label() .. "=\\vec 0$", "Necessary condition: $\\nabla " .. f:label() .. "=\\vec 0$")
    local fx, fy = f:d("x"), f:d("y")
    w.math("\\begin{aligned}" .. s(C, fx.t) .. "&=0\\\\" .. s(C, fy.t) .. "&=0\\end{aligned}")
    local L = critical(C, f)
    if #L == 0 then w.text(L.complete and "Das System hat keine Lösung, es gibt keine lokalen Extrema." or "Das System wurde nicht gelöst.", L.complete and "The system has no solution, there are no local extrema." or "The system was not solved.") return end
    local P = {}
    for i, p in ipairs(L) do P[i] = (#L > 1 and "P_{" .. i .. "}" or "P") .. T.pair(C, s(C, p.xt), s(C, p.yt)) end
    w.math("\\Leftrightarrow\\quad " .. table.concat(P, ",\\;"))
    w.next()
    w.text("Hesse-Matrix:", "Hessian matrix:")
    w.math("H_" .. A.nametex(f.name) .. "(x,y)=" .. hessian(C, fx:d("x").t, fx:d("y").t, fy:d("y").t))
    local word = { max = { "lokales Maximum", "local maximum" }, min = { "lokales Minimum", "local minimum" }, saddle = { "Sattelpunkt", "saddle point" }, open = { "keine Entscheidung mit $H$", "no decision with $H$" } }
    for i, p in ipairs(L) do
      w.next()
      local n = #L > 1 and "P_{" .. i .. "}" or "P"
      local D = E.value(p.det, {})
      w.math("\\det H(" .. n .. ")=" .. s(C, p.a) .. "\\cdot" .. (s(C, p.c):match("^%-") and "\\left(" .. s(C, p.c) .. "\\right)" or s(C, p.c)) .. "-" .. (s(C, p.b):match("^%-") and "\\left(" .. s(C, p.b) .. "\\right)" or s(C, p.b)) .. "^2=" .. s(C, p.det) .. (D > 1e-12 and ">0" or D < -1e-12 and "<0" or "") .. (D > 1e-12 and ",\\quad " .. fx:d("x"):label():gsub("%(x,y%)", "(" .. n .. ")") .. "=" .. s(C, p.a) .. (E.value(p.a, {}) > 0 and ">0" or "<0") or ""))
      w.text("$" .. n .. "$: " .. word[p.kind][1] .. (p.kind ~= "open" and ", $z=" .. s(C, p.z) .. "$" or ""), "$" .. n .. "$: " .. word[p.kind][2] .. (p.kind ~= "open" and ", $z=" .. s(C, p.z) .. "$" or ""))
    end
  end)
  -- Extrema mit Nebenbedingung: lagrange x+y=10
  kind("lagrange", { "constraint" }, function(C, w, f, rest)
    local l, r = rest:match("^(.-)=(.*)$")
    if not l then T.fail("lagrange <Nebenbedingung>, etwa lagrange x+y=10") end
    local g = T.read2(C, "g(x,y)=(" .. l .. ")-(" .. r .. ")")
    g.source = nil
    w.text("Lagrange-Funktion zur Nebenbedingung $" .. g:label() .. "=" .. s(C, g.t) .. "=0$:", "Lagrange function for the constraint $" .. g:label() .. "=" .. s(C, g.t) .. "=0$:")
    w.math("L(x,y,\\lambda)=" .. f:label() .. "+\\lambda\\,g(x,y)=" .. s(C, f.t) .. "+\\lambda\\left(" .. s(C, g.t) .. "\\right)")
    w.next()
    local fx, fy, gx, gy = f:d("x"), f:d("y"), g:d("x"), g:d("y")
    local function la(t) local u = s(C, t) return u == "0" and "" or u == "1" and "+\\lambda" or u == "-1" and "-\\lambda" or T.issum(u) and "+\\lambda\\left(" .. u .. "\\right)" or T.signed(u) .. "\\,\\lambda" end
    w.math("\\begin{alignedat}{2}\\text{I}&\\quad&" .. s(C, fx.t) .. la(gx.t) .. "&=0\\\\\\text{II}&&" .. s(C, fy.t) .. la(gy.t) .. "&=0\\\\\\text{III}&&" .. s(C, g.t) .. "&=0\\end{alignedat}")
    w.next()
    local h = fx.t * gy.t - fy.t * gx.t
    w.text("$\\lambda$ aus I und II eliminieren:", "Eliminate $\\lambda$ from I and II:")
    w.math(s(C, h) .. "=0")
    local L = system(C, h, g.t)
    if #L == 0 then w.text("Keine Lösung gefunden.", "No solution found.") return end
    w.next()
    w.text("Mit III folgen die Kandidaten:", "Together with III the candidates are:")
    local R0 = {}
    local hi, lo = -huge, huge
    for _, p in ipairs(L) do p.z = f:at(p.xt, p.yt) p.v = E.value(p.z, {}) hi, lo = max(hi, p.v), min(lo, p.v) end
    for i, p in ipairs(L) do
      R0[i] = (#L > 1 and "P_{" .. i .. "}" or "P") .. T.pair(C, s(C, p.xt), s(C, p.yt)) .. "&\\qquad&" .. f:label(s(C, p.xt), s(C, p.yt)) .. "&=" .. s(C, p.z)
        .. (#L > 1 and hi > lo + 1e-12 and (abs(p.v - hi) < 1e-12 and "\\quad\\text{(" .. T.say(C, "größter Wert", "largest value") .. ")}" or abs(p.v - lo) < 1e-12 and "\\quad\\text{(" .. T.say(C, "kleinster Wert", "smallest value") .. ")}") or "")
    end
    w.math("\\begin{alignedat}{2}" .. table.concat(R0, "\\\\") .. "\\end{alignedat}")
  end)
  -- Doppelintegral ueber ein Rechteck: double integral 0 1, 0 2
  kind("doubleintegral", { "double integral", "volume under the surface" }, function(C, w, f, rest)
    local q = T.list((rest:gsub("%s*,%s*", ","):gsub("%s+", ",")))
    if #q ~= 4 then T.fail("double integral 0 1, 0 2 (x von 0 bis 1, y von 0 bis 2)") end
    local a, b, c, d = term(C, q[1]), term(C, q[2]), term(C, q[3]), term(C, q[4])
    local function int(t, v) local g = A.fromterm(t, nil, v, C.o) local I0 = T.primitive(C, g) return I0 and I0.t or T.fail("keine Stammfunktion gefunden") end
    local Y = int(f.t, "y")
    local inner = E.subst(Y, { y = d }) - E.subst(Y, { y = c })
    local X = int(inner, "x")
    local r = E.subst(X, { x = b }) - E.subst(X, { x = a })
    local function br(t) return T.issum(t) and "\\left(" .. t .. "\\right)" or t end
    local function lim2(u, v) return "_{" .. s(C, u) .. "}^{" .. s(C, v) .. "}" end
    w.chain("\\int" .. lim2(a, b) .. "\\int" .. lim2(c, d) .. f:label() .. "\\,\\mathrm{d}y\\,\\mathrm{d}x", {
      "=\\int" .. lim2(a, b) .. "\\left[" .. s(C, Y) .. "\\right]_{y=" .. s(C, c) .. "}^{y=" .. s(C, d) .. "}\\,\\mathrm{d}x", "=\\int" .. lim2(a, b) .. br(s(C, inner)) .. "\\,\\mathrm{d}x",
      "=\\left[" .. s(C, X) .. "\\right]" .. lim2(a, b), "=" .. s(C, r) .. (s(C, r):match("^%-?%d+$") and "" or T.near(C, E.value(r, {}), C.digits or 3)) })
  end)
end
