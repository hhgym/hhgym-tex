-- hhgym-numerics-bezier.lua -- Bezier- und B-Spline-Kurven (Bibliothek bezier)
-- Erweitert den Rechenkern hhgym-curves.lua, der dieses Modul bei Bedarf laedt.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local Cu, K = T.Cu, T.K
  if T.kinds.bezier then return end
  local lerp = Cu.lerp
  -- alle Stufen des Verfahrens von de Casteljau; levels[1] = Kontrollpunkte
  local function casteljau(p, t)
    local L = { p }
    while #L[#L] > 1 do
      local a, b = L[#L], {}
      for i = 1, #a - 1 do b[i] = lerp(a[i], a[i+1], t) end
      L[#L+1] = b
    end
    return L
  end
  local function lift(p, w)      -- homogene Koordinaten
    local r = {}
    for i = 1, #p do
      local q = {}
      for j = 1, #p[i] do q[j] = p[i][j] * w[i] end
      q[#q+1] = w[i]; r[i] = q
    end
    return r
  end
  local function drop(q)
    local r, n = {}, #q
    for j = 1, n - 1 do r[j] = q[j] / q[n] end
    return r
  end
  local function weights(ctx, n)
    if not ctx.m.weights then return nil end
    local w = T.numlist(ctx.m.weights, ctx.env)
    for i = 1, n do w[i] = w[i] or 1 end
    return w
  end
  -- bezier={(..)(..)...}, weights={..} (rational)
  function T.kinds.bezier(ctx)
    local p = T.points(ctx.m.bezier, ctx.env)
    if #p < 2 then return nil, "bezier braucht mindestens zwei Kontrollpunkte" end
    local w = weights(ctx, #p)
    local h = w and lift(p, w)
    local a, b = T.range(ctx.m.domain, ctx.env)
    local f = function(t)
      local L = casteljau(h or p, t)
      local q = L[#L][1]
      return w and drop(q) or q
    end
    return { space = #p[1] == 3, control = p, weights = w, degree = #p - 1,
      pieces = { Cu.piece(f, a or 0, b or 1) } }
  end

  -- B-Spline-Basis (Cox-de Boor); U = Knoten U[1..], i ab 1, Grad k
  local function basis(U, i, k, t, last)
    if k == 0 then
      if (t >= U[i] and t < U[i+1]) or (last and t >= last and U[i] < last and U[i+1] == last) then return 1 end
      return 0
    end
    local s = 0
    local d1, d2 = U[i+k] - U[i], U[i+k+1] - U[i+1]
    if d1 > 0 then s = s + (t - U[i])/d1 * basis(U, i, k-1, t, last) end
    if d2 > 0 then s = s + (U[i+k+1] - t)/d2 * basis(U, i+1, k-1, t, last) end
    return s
  end
  -- de Boor
  local function deboor(p, U, k, t)
    local n = #p
    local j = k + 1
    while j < n and t >= U[j+1] do j = j + 1 end
    local d = {}
    for r = 0, k do d[r] = p[j - k + r] end
    for r = 1, k do
      for i = k, r, -1 do
        local u0, u1 = U[j - k + i], U[j + 1 + i - r]
        d[i] = lerp(d[i-1], d[i], u1 > u0 and (t - u0)/(u1 - u0) or 0)
      end
    end
    return d[k]
  end
  local function knots(n, k, m, env)
    local U = m.knots and T.numlist(m.knots, env)
    if U and #U == n + k + 1 then return U end
    if U then T.warn("knots: " .. (n + k + 1) .. " Knoten noetig, " .. #U .. " angegeben") end
    U = {}
    if m.uniform then for i = 1, n + k + 1 do U[i] = i - 1 - k end
    else
      for i = 1, n + k + 1 do U[i] = math.max(0, math.min(n - k, i - k - 1)) end
    end
    return U
  end
  -- bspline={(..)...}, degree=3, knots={..} | uniform | closed, weights={..} (NURBS)
  function T.kinds.bspline(ctx)
    local m = ctx.m
    local p = T.points(m.bspline, ctx.env)
    local k = math.floor(T.num(m.degree, 3, ctx.env))
    if #p < k + 1 then return nil, "bspline braucht mindestens degree+1 Kontrollpunkte" end
    local ctl, cl = p, T.on(m.closed)
    local w = weights(ctx, #p)
    local q = w and lift(p, w) or p
    local U
    if cl then
      local r = {}
      for i = 1, #q + k do r[i] = q[(i - 1) % #q + 1] end
      q = r
      U = knots(#q, k, { uniform = true })
    else U = knots(#q, k, m, ctx.env) end
    local a, b = U[k+1], U[#q+1]
    local C = { space = #p[1] == 3, control = ctl, weights = w, degree = k, knots = U, closedpoly = cl, pieces = {} }
    C.at = function(t) local x = deboor(q, U, k, t) return w and drop(x) or x end
    -- an den Knoten ist die Kurve nur endlich oft differenzierbar: enge Schrittweite
    C.pieces[1] = Cu.piece(C.at, a, b, { closed = cl, h = (b - a)/20000 })
    C.range = { a, b }
    return C
  end

  local palette = { "orange!90!black", "green!55!black", "violet!80!black", "cyan!70!black", "brown!80!black", "magenta!80!black" }
  local function color(i) return palette[(i - 1) % #palette + 1] end
  local function need(q)
    local C = T.get(q)
    if C and not C.control then T.warn("Befehl braucht eine Kurve der Art bezier oder bspline"); return nil end
    return C
  end
  local function map(C, l)
    if not C.map then return l end
    local r = {}
    for i, p in ipairs(l) do r[i] = C.map(p) end
    return r
  end
  local function hull(p)
    local q = {}
    for i, x in ipairs(p) do q[i] = x end
    table.sort(q, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
    local function half(from, to, st)
      local h = {}
      for i = from, to, st do
        while #h >= 2 and (h[#h][1]-h[#h-1][1])*(q[i][2]-h[#h-1][2]) - (h[#h][2]-h[#h-1][2])*(q[i][1]-h[#h-1][1]) <= 0 do
          h[#h] = nil end
        h[#h+1] = q[i]
      end
      h[#h] = nil
      return h
    end
    local h = half(1, #q, 1)
    for _, x in ipairs(half(#q, 1, -1)) do h[#h+1] = x end
    return h
  end
  local function polygon(C, m, rest)
    local p = map(C, C.control)
    if m.hull and not C.space then local h = hull(p); h.close = true; T.lines("bezier hull", { h }) end
    local l = { table.unpack(p) }
    l.close = C.closedpoly
    T.lines(T.sty("bezier polygon", rest), { l })
    for _, x in ipairs(p) do T.dot("bezier control", x) end
    if m.labels then
      local ls = m.labels ~= true and K.splittop(K.stripbraces(m.labels))
      -- Beschriftung vom Schwerpunkt weg
      local sx, sy = 0, 0
      for _, x in ipairs(p) do sx, sy = sx + x[1]/#p, sy + x[2]/#p end
      for i, x in ipairs(p) do
        local a = math.deg(math.atan(x[2] - sy, x[1] - sx))
        T.label(ls and ls[i] or "$P_{" .. (i-1) .. "}$", x, "anchor=" .. K.fmt(a + 180, 1), "P" .. (i-1))
      end
    end
  end
  function T.cmd.bezierpolygon(q)
    local C = need(q)
    if not C then return end
    local m, rest = T.split_opts(q.opts, T.set("hull;labels;knots;solution"))
    polygon(C, m, rest)
    if m.knots and C.knots then
      local last
      for _, u in ipairs(C.knots) do
        if u >= C.range[1] and u <= C.range[2] and u ~= last then
          local x = C.at(u); T.dot("bezier knot", C.map and C.map(x) or x); last = u
        end
      end
    end
  end
  function T.cmd.bezierconstruction(q)
    local C = need(q)
    if not C then return end
    if C.knots or C.weights then T.warn("\\bezierConstruction: nur fuer (nicht rationale) Bezierkurven") return end
    local m, rest = T.split_opts(q.opts, T.set("polygon;labels;hull;name;levels;solution"))
    if K.bool(m.polygon, true) then polygon(C, m, "") end
    for _, w in ipairs(T.places(C, q.args[2])) do
      local L = casteljau(map(C, C.control), w[2])
      local top = m.levels and math.min(#L, T.num(m.levels, #L) + 1) or #L
      for i = 2, top do
        if #L[i] > 1 then T.lines(T.sty("bezier step,draw=" .. color(i-1), rest), { L[i] }) end
        for _, x in ipairs(L[i]) do
          T.dot(i == #L and "bezier result" or "bezier step dot,fill=" .. color(i-1), x)
        end
      end
      if m.name and top == #L then T.coordinate(m.name, L[#L][1]) end
    end
  end
  local function draw_control(style, p, i)
    T.path(style .. ",draw=" .. color(i), Cu.bezfit(Cu.piece(function(t)
      local L = casteljau(p, t) return L[#L][1] end, 0, 1), 0, 1, { n = 12 }))
    T.lines("bezier polygon,draw=" .. color(i) .. "!60", { p })
    for _, x in ipairs(p) do T.dot("bezier control,draw=" .. color(i), x) end
  end
  function T.cmd.beziersplit(q)
    local C = need(q)
    if not C or C.knots or C.weights then return end
    local _, rest = T.split_opts(q.opts, T.set("solution"))
    local w = T.places(C, q.args[2])[1]
    if not w then return end
    local L = casteljau(map(C, C.control), w[2])
    local a, b = {}, {}
    for i = 1, #L do a[i] = L[i][1]; b[#L - i + 1] = L[i][#L[i]] end
    draw_control(T.sty("bezier part", rest), a, 1)
    draw_control(T.sty("bezier part", rest), b, 2)
  end
  -- Graderhoehung um n Stufen
  function T.cmd.bezierelevate(q)
    local C = need(q)
    if not C or C.knots or C.weights then return end
    local _, rest = T.split_opts(q.opts, T.set("solution"))
    local p = map(C, C.control)
    for s = 1, math.floor(T.num(q.args[2], 1)) do
      local n, r = #p, { p[1] }
      for i = 1, n - 1 do r[i+1] = lerp(p[i+1], p[i], i/n) end
      r[n+1] = p[n]
      p = r
      T.lines(T.sty("bezier polygon,draw=" .. color(s), rest), { p })
      for _, x in ipairs(p) do T.dot("bezier control,draw=" .. color(s), x) end
    end
  end
  function T.cmd.bezierhodograph(q)
    local C = need(q)
    if not C or C.knots or C.weights then return end
    local m, rest = T.split_opts(q.opts, T.set("scale;at;vectors;solution"))
    local p, s, d = C.control, T.num(m.scale, 1), {}
    for i = 1, #p - 1 do d[i] = Cu.lerp({ 0, 0 }, { p[i+1][1]-p[i][1], p[i+1][2]-p[i][2] }, s*(#p - 1)) end
    if m.vectors then for _, x in ipairs(d) do T.lines("bezier polygon,->", { { { 0, 0 }, x } }) end end
    T.lines("bezier polygon", { d })
    for _, x in ipairs(d) do T.dot("bezier control", x) end
    local f = function(t) local L = casteljau(d, t) return L[#L][1] end
    T.path(T.sty("curve line", rest), Cu.bezfit(Cu.piece(f, 0, 1), 0, 1, { n = 12 }))
    if m.at then for _, w in ipairs(T.places(C, m.at)) do
      T.lines("curve tangent,->", { { { 0, 0 }, f(w[2]) } }); T.dot("bezier result", f(w[2])) end end
  end
  -- Kurve desselben Grades durch die Kontrollpunkte, selbst als Bezierkurve
  function T.cmd.bezierinterpolant(q)
    local C = need(q)
    if not C then return end
    local m, rest = T.split_opts(q.opts, T.set("parameter;polygon;solution"))
    local p = map(C, C.control)
    local n = #p - 1
    if n > 12 then T.warn("\\bezierInterpolant: hoechstens 13 Punkte") return end
    local t = { 0 }
    for i = 1, n do t[i+1] = t[i] + (m.parameter == "chordal" and Cu.dist(p[i], p[i+1]) or 1) end
    if m.parameter and m.parameter ~= "chordal" and m.parameter ~= "uniform" then T.warn("parameter: kennt uniform und chordal") end
    if t[n+1] == 0 then return end
    local A = {}
    for i = 1, n + 1 do                          -- Bernsteinpolynome an den Stellen t_i
      local u, c = t[i]/t[n+1], 1
      A[i] = {}
      for j = 0, n do
        A[i][j+1] = c * (j == 0 and 1 or u^j) * (j == n and 1 or (1 - u)^(n - j))
        c = c * (n - j)/(j + 1)
      end
    end
    local I = require("hhgym-base-interpolation")
    local r = {}
    for i = 1, n + 1 do r[i] = {} end
    for k = 1, #p[1] do
      local b = {}
      for i = 1, n + 1 do b[i] = p[i][k] end
      local x = I.solve(A, b)
      if not x then T.warn("\\bezierInterpolant: zwei gleiche Punkte hintereinander, parameter=uniform verwenden") return end
      for i = 1, n + 1 do r[i][k] = x[i] end
    end
    T.path(T.sty("bezier interpolant", rest), Cu.bezfit(Cu.piece(function(u)
      local L = casteljau(r, u) return L[#L][1] end, 0, 1), 0, 1, { n = 8 * n }))
    if K.bool(m.polygon, false) then
      T.lines("bezier interpolant polygon", { r })
      for _, x in ipairs(r) do T.dot("bezier interpolant control", x) end
    end
  end
  -- Basisfunktionen: Argument Grad (Bernstein) oder B-Spline-Kurve
  function T.cmd.bezierbasis(q)
    local m, rest = T.split_opts(q.opts, T.set("width;height;labels;at;solution;axes"))
    local W, H = T.num(m.width, 5), T.num(m.height, 3)
    local n = tonumber(q.args[1])
    local fs, a, b, U = {}, 0, 1, nil
    if n then
      for i = 0, n do
        local c = 1
        for j = 1, i do c = c * (n - j + 1)/j end
        fs[#fs+1] = function(t) return c * (i == 0 and 1 or t^i) * (n == i and 1 or (1 - t)^(n - i)) end
      end
    else
      local C = need(q)
      if not C or not C.knots then T.warn("\\bezierBasis braucht einen Grad oder eine bspline-Kurve") return end
      U, a, b = C.knots, C.range[1], C.range[2]
      for i = 1, #U - C.degree - 1 do fs[i] = function(t) return basis(U, i, C.degree, t, b) end end
    end
    local function X(t) return (t - a)/(b - a)*W end
    if K.bool(m.axes, true) then
      T.lines("bezier axes", { { { 0, 0 }, { W + 0.5, 0 } } }); T.lines("bezier axes", { { { 0, 0 }, { 0, H + 0.4 } } })
      T.label("$t$", { W + 0.5, 0 }, "below", false); T.label("$1$", { 0, H }, "left", false); T.label("$0$", { 0, 0 }, "below left", false)
      local last
      for _, u in ipairs(U or { 0, 1 }) do
        if u ~= last and u > a - 1e-9 and u < b + 1e-9 then
          T.lines("curve tick", { { { X(u), -0.06 }, { X(u), 0.06 } } })
          if u ~= 0 then T.label("$" .. K.fmt(u, 2) .. "$", { X(u), 0 }, "below", false) end
        end
        last = u
      end
      T.lines("curve tick", { { { -0.06, H }, { 0.06, H } } })
    end
    for i, f in ipairs(fs) do
      local bw = {}
      -- stueckweise zwischen den Knoten, damit Knicke erhalten bleiben
      local ks = U or { 0, 1 }
      for j = 1, #ks - 1 do
        local u, v = math.max(a, ks[j]), math.min(b, ks[j+1])
        if v - u > 1e-9 then
          local P = Cu.piece(function(t) return { X(t), H*f(math.min(t, v - 1e-12*(v-u))) } end, u, v)
          local nz = f((u + v)/2) ~= 0
          if nz then for _, r in ipairs(Cu.bezfit(P, u, v, { n = 8 })) do bw[#bw+1] = r end end
        end
      end
      T.path(T.sty("bezier basis,draw=" .. color(i), rest), bw)
      if m.labels then
        local bt, bv = a, -1
        for j = 0, 200 do local t = a + (b-a)*j/200; if f(t) > bv + 1e-9 then bt, bv = t, f(t) end end
        T.label(n and "$B_{" .. (i-1) .. "}^{" .. n .. "}$" or "$N_{" .. (i-1) .. "}$", { X(bt), H*bv }, (bt < a + 0.03*(b-a) and "right" or "above") .. ",text=" .. color(i), (n and "B" or "N") .. (i-1))
      end
    end
    for _, t in ipairs(m.at and T.numlist(m.at) or {}) do
      T.lines("curve construction", { { { X(t), 0 }, { X(t), H } } })
      for i, f in ipairs(fs) do if f(t) > 0 then T.dot("bezier step dot,fill=" .. color(i), { X(t), H*f(t) }) end end
    end
  end
end
