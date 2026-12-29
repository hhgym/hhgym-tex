-- hhgym-complex-iteration.lua -- Bibliothek iteration: Bahnen, Julia- und Mandelbrot-Menge
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Bilder: cplxIterate (Bahn), cplxParameter (Werte von c). Text: cplxIterateTable
return function(T)
local K, B, R, G, Pl, warn = T.K, T.B, T.R, T.G, T.Pl, T.warn
local It, Dc = require("hhgym-complex-calc-iteration"), require("hhgym-complex-calc-domaincolor")
local X, S0, Co = T.geo, T.maps, T.colors
local at = T.parts.at
local abs, min, max, floor, sqrt, deg, atan, pi, cos, sin = math.abs, math.min, math.max, math.floor, math.sqrt, math.deg, math.atan, math.pi, math.cos, math.sin
local new = G.new
local function fail(s) error({ s }, 0) end
local function hypot(x, y) return sqrt(x * x + y * y) end

-- Farbe zur Zahl der Schritte: aussen hell, am Rand dunkel, innen getoent
local function shade(k, bw)
  if not k then
    if bw then return 0.8, 0.8, 0.8 end
    return 1, 0.90, 0.66
  end
  local t = min(1, sqrt(k / 45))
  if bw then local g = 1 - 0.75 * t return g, g, g end
  return 1 - 0.9 * t, 1 - 0.68 * t, 1 - 0.45 * t
end
local function picture(C, m, w, g)                              -- Farbbild hinter die Achsen legen
  local o = C.o
  local i = #o.L + 1
  T.plane(C, m, {})
  local v = C.V
  local px = max(5, min(400, R.num(m.resolution, 60)))
  local file = Co.pngname(C)
  if g then
    local bw = C.q.bw
    Dc.paint(file, function(x, y) return shade(g(x, y), bw) end, w, max(8, floor((w[2] - w[1]) * v.u * px)), max(8, floor((w[4] - w[3]) * v.u * px)))
    Co.put(C, file, w[1], w[3], w[2], w[4])
    local l, s = table.remove(o.L), table.remove(o.S)
    table.insert(o.L, i, l) table.insert(o.S, i, s)
  end
  o:track(w[1], w[3]) o:track(w[2], w[4])
end
local function frame(m, w, V, default)
  m.domain, m.range = ("%.10g:%.10g"):format(w[1], w[2]), ("%.10g:%.10g"):format(w[3], w[4])
  m["axis names"] = m["axis names"] or ("$\\operatorname{Re}%s$,$\\operatorname{Im}%s$"):format(T.nametex(V), T.nametex(V))
  if not m.width and not m.unit then m.width = default end
end
local function span(m, w)                                       -- domain und range, sonst Vorgabe
  for i, k in ipairs { "domain", "range" } do
    if m[k] then
      local a, b = R.range(m[k])
      if a and a < b then w[2 * i - 1], w[2 * i] = a, b else warn(k .. ": Bereich wie -2:2 erwartet, nicht " .. tostring(m[k])) end
    end
  end
  return w
end
local function decimal(s) return s:find("%d{,}%d") or s:find("%d%.%d") end
-- Bahnpunkt: Bruch nur, wenn er kurz ist
local function short(x, y, st)
  local s, good = Co.label({ x = x, y = y }, st)
  if s:find("\\frac") and (s:find("%d%d%d") or decimal(s)) then
    return G.tex(new(x + 0.0, y + 0.0), st)
  end
  return s, good
end
local function quadratic(t)                                     -- c, wenn der Term z^2+c ist
  local p, q = S0.rational(t)
  if not p or #q ~= 1 or #p ~= 3 then return nil end
  for i, c in ipairs(p) do p[i] = G.div(c, q[1]) end
  if G.iszero(p[2]) and G.iszero(G.sub(p[3], new(1))) then return p[1] end
end
local function start(src, C)
  local z = T.number(src, C.names)
  if not z then fail("Startzahl erwartet") end
  return z
end

------------------------------------------------------------------------
-- Bahn
------------------------------------------------------------------------
T.known.cplxIterate = T.planekeys .. ";steps;background;construction;resolution;iterations;label;labels;variable;blank;pos;dist"
T.cmd.cplxIterate = function(q, m, C, a)
  local ok = X.guarded("cplxIterate", function()
    if q.scene then fail("dieses Bild geht nicht in der Umgebung complexplane") end
    local V = S0.variable(m)
    local t = S0.read(a[1], C, V)
    local z = start(a[2], C)
    local F = X.compile(t)
    local c = quadratic(t)
    local x, y = G.xy(z)
    local con = K.bool(m.construction, false)
    if con and not c then warn("\\cplxIterate: construction geht nur bei Termen der Form z^2+c") con = false end
    local n = max(0, min(2000, floor(R.num(m.steps, con and 4 or 30))))
    local P = It.orbit(F, x, y, n)
    local back = K.bool(m.background, true)
    -- Ausschnitt: Julia-Menge und der Teil der Bahn in der Naehe
    local r = 1.7
    if not c or not back then
      r = 0.5
      for _, p in ipairs(P) do local e = max(abs(p[1]), abs(p[2])) if e < max(3, 2 * hypot(x, y)) then r = max(r, 1.15 * e) end end
    else for _, p in ipairs(P) do local e = max(abs(p[1]), abs(p[2])) if e < 2.5 then r = max(r, 1.1 * e) end end end
    local st = B.nice(r, 4)
    r = c and back and r or st * math.ceil(r / st - 1e-9)
    if m.axes == nil or m.axes == "true" then m.axes = back and "frame" or nil end
    local w = span(m, { -r, r, -r, r })
    frame(m, w, V, "6")
    local g
    if back then
      local k = max(5, min(2000, floor(R.num(m.iterations, c and 120 or 50))))
      if c then g = It.julia(G.xy(c), select(2, G.xy(c)), k) else g = function(u, v) return It.escape(F, u, v, k) end end
    end
    picture(C, m, w, g)
    local S = { C = C, m = m, place = T.places(m), u = C.V.u }
    local o = C.o
    local shown = m.labels == nil and (con and #P or 4) or m.labels == "true" and #P or m.labels == "false" and 0 or floor(R.num(m.labels, 4))
    local letter = T.nametex(V)
    local mid = { 0, 0 }
    for _, p in ipairs(P) do if hypot(p[1], p[2]) < 20 then mid[1], mid[2] = mid[1] + p[1] / #P, mid[2] + p[2] / #P end end
    T.clip(C, function()
      for i = 2, #P do
        local A, E = at(S, P[i - 1]), at(S, P[i])
        o:stage(i)
        if con then
          -- erst quadrieren (Drehstreckung), dann um c verschieben
          local u, v = P[i - 1][1], P[i - 1][2]
          local s, f = hypot(u, v), atan(v, u)
          local M = at(S, { u * u - v * v, 2 * u * v })
          if s > 1e-9 then
            local Q = {}
            for j = 0, 24 do local h = 1 + j / 24 local e = s ^ h Q[j + 1] = at(S, { e * cos(h * f), e * sin(h * f) }) end
            if hypot(Q[1][1] - Q[25][1], Q[1][2] - Q[25][2]) > 0.05 then o:poly("cplx square", Q) end
          end
          if hypot(M[1] - E[1], M[2] - E[2]) > 0.05 then o:line("cplx shift", M, E) end
        elseif abs(E[1]) < 500 and abs(E[2]) < 500 then o:line("cplx orbit", A, E) end
      end
    end)
    for i, p in ipairs(P) do
      if S0.inside(C.V, p) then
        o:stage(i)
        local e = at(S, p)
        o:node("cplx orbit point", e, "")
        o:coordinate(C.name .. "-" .. (i - 1), e)
        if i <= shown and m.label ~= "none" then
          local val, good = Co.label({ x = p[1], y = p[2] }, C.st)
          local s = T.caption(m.label == nil and true or m.label, letter .. "_{" .. (i - 1) .. "}", val, good)
          if s then T.placed(C, "cplx orbit label", e, S.place(s, "z" .. (i - 1)), hypot(p[1] - mid[1], p[2] - mid[2]) > 1e-6 and deg(atan(p[2] - mid[2], p[1] - mid[1])) or 45, 0.09, s) end
        end
      end
    end
    T.parts.hide(S, 1)
    return true
  end)
  if not ok and not C.V then T.plane(C, {}) end
end

T.textknown.cplxIterateTable = "steps;variable;modulus;verdict;blank;gaps;seed"
T.texts.cplxIterateTable = function(a, m, C)
  local out
  local ok = X.guarded("cplxIterateTable", function()
    local V = S0.variable(m)
    local t = S0.read(a[1], C, V)
    local z = start(a[2], C)
    local F = X.compile(t)
    local n = max(1, min(30, floor(R.num(m.steps, 6))))
    local mod = K.bool(m.modulus, true)
    local verdict = K.bool(m.verdict, true)
    local cols = mod and 2 or 1
    local S = T.gapset(m, cols * n + (verdict and 1 or 0))
    local function gap(i, s) return S[i] and "\\cplxgap{$" .. s .. "$}" or s end
    local x, y = G.xy(z)
    local exact = new(z.re, z.im)
    local rows = {}
    for k = 0, n do
      local s, good, r, g2
      if exact then
        s, good = G.tex(exact, C.st)
        if #s:gsub("\\%a+", "x") > 22 or (s:find("frac") or decimal(s)) and s:find("%d%d%d") then exact = nil end
      end
      if not exact then s, good = short(x, y, C.st) end
      if exact and G.exact(exact) then r, g2 = G.rtex((G.polar(exact)), C.st) end
      if not r or (r:find("%d%d%d") or decimal(s)) and (r:find("frac") or r:find("sqrt")) then r, g2 = G.rtex(G.real(hypot(x, y) + 0.0), C.st) end
      s, r = (good and "" or "\\approx ") .. s, (g2 and "" or "\\approx ") .. r
      rows[k + 1] = k .. "&" .. (k > 0 and gap(cols * k - cols + 1, s) or s) .. (mod and "&" .. (k > 0 and gap(cols * k, r) or r) or "")
      if exact then exact = S0.calculate(t, exact) if exact and not exact.re then exact = nil end end
      x, y = F(x, y)
      if x ~= x or hypot(x, y) > 1e9 then break end
    end
    local v = T.nametex(V)
    out = "\\begin{array}{r|l" .. (mod and "|l" or "") .. "}n&" .. v .. "_{n}" .. (mod and "&\\left|" .. v .. "_{n}\\right|" or "") .. "\\\\\\hline " .. table.concat(rows, "\\\\") .. "\\end{array}"
    if verdict then
      local kind, p, P = It.fate(F, G.xy(z), select(2, G.xy(z)))
      local s
      if kind == "escape" then s = "\\text{" .. T.say(C, "Die Folge wächst über alle Grenzen.", "The sequence grows without bound.") .. "}"
      elseif kind == "cycle" and p == 1 then
        local w, g = Co.label({ x = P[1][1], y = P[1][2] }, C.st)
        s = "\\text{" .. T.say(C, "Die Folge strebt gegen den Fixpunkt ", "The sequence tends to the fixed point ") .. "}" .. (g and "" or "\\approx ") .. w .. "\\text{.}"
      elseif kind == "cycle" then s = "\\text{" .. T.say(C, "Die Folge nähert sich einem Zyklus der Länge $" .. p .. "$.", "The sequence approaches a cycle of length $" .. p .. "$.") .. "}"
      else s = "\\text{" .. T.say(C, "Die Folge bleibt beschränkt, ohne Zyklus bis zur Länge $64$.", "The sequence stays bounded, without a cycle up to length $64$.") .. "}" end
      out = "\\begin{array}{@{}l@{}}" .. out .. "\\\\[1ex]" .. gap(cols * n + 1, s) .. "\\end{array}"
    end
    out = "\\ensuremath{\\renewcommand\\arraystretch{1.3}" .. out .. "}"
    return true
  end)
  return ok and out or "?"
end

------------------------------------------------------------------------
-- Werte von c in der Mandelbrot-Menge
------------------------------------------------------------------------
T.known.cplxParameter = T.planekeys .. ";periods;resolution;iterations;label;pos;dist"
T.cmd.cplxParameter = function(q, m, C, a)
  local ok = X.guarded("cplxParameter", function()
    if q.scene then fail("dieses Bild geht nicht in der Umgebung complexplane") end
    local L, n = {}, 0
    for _, s in ipairs(K.splittop(K.stripbraces(a[1] or ""))) do
      s = K.trim(s)
      if s ~= "" then
        local name, v = s:match("^(%a[%w_]*'*)%s*=%s*(.+)$")
        local z = T.number(v or s, C.names)
        if not z then return true end
        n = n + 1
        L[n] = { z = z, name = name or z.name, xy = { G.xy(z) } }
      end
    end
    if m.axes == nil or m.axes == "true" then m.axes = "frame" end
    local w = span(m, { -2.2, 0.8, -1.25, 1.25 })
    frame(m, w, "c", "6.5")
    picture(C, m, w, It.mandelbrot(max(10, min(5000, floor(R.num(m.iterations, 200))))))
    local S = { C = C, m = m, place = T.places(m), u = C.V.u }
    local o = C.o
    if K.bool(m.periods, false) then                            -- Bereiche mit anziehendem Zyklus
      T.clip(C, function()
        local u = S.u
        o:param("cplx bulb", function(s) return u * (cos(s) / 2 - cos(2 * s) / 4), u * (sin(s) / 2 - sin(2 * s) / 4) end,
          function(s) return u * (-sin(s) / 2 + sin(2 * s) / 2), u * (cos(s) / 2 - cos(2 * s) / 2) end, 0, 2 * pi, 36)
        o:param("cplx bulb", function(s) return u * (-1 + cos(s) / 4), u * sin(s) / 4 end, function(s) return -u * sin(s) / 4, u * cos(s) / 4 end, 0, 2 * pi, 12)
      end)
      for _, e in ipairs { { -0.15, 0, 1 }, { -1, 0, 2 }, { -0.1226, 0.7449, 3 }, { -0.1226, -0.7449, 3 }, { -1.3107, 0, 4 }, { 0.2823, 0.5301, 4 }, { 0.2823, -0.5301, 4 } } do
        local r = ({ 1, 1, 0.09, 0.06 })[e[3]] * S.u
        if S0.inside(C.V, e) and r > 0.11 then o:node("cplx tick label", at(S, e), "$" .. e[3] .. "$") end
      end
    end
    for i, e in ipairs(L) do
      o:stage(i + 1)
      if S0.inside(C.V, e.xy) then
        local p = at(S, e.xy)
        o:node("cplx parameter", p, "")
        o:coordinate(C.name .. "-" .. (e.name or i), p)
        local s, good = T.form(e.z, C.st)
        local v = m.label
        if v == nil then v = true end
        local t = T.caption(v, e.name and T.nametex(e.name), s, good)
        if t then T.placed(C, "cplx label,cplx map text", p, S.place(t, e.name or tostring(i), tostring(i)), "above right", 0.08, t) end
      else warn("\\cplxParameter: " .. (e.name or i) .. " liegt ausserhalb des Ausschnitts") end
    end
    return true
  end)
  if not ok and not C.V then T.plane(C, {}) end
end
end
