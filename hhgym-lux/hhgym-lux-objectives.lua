-- hhgym-lux-objectives.lua -- Bibliothek objectives: Objektive aus echten Linsen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Eintraege T.cmd.<name> wie in hhgym-lux.lua, Kennwerte in e.values. Vorschriften und
-- Strahlen im Raum stehen in hhgym-base-lens. Ein Objektiv besteht aus T.part-Linsen, ist
-- also auch fuer \luxRay und \luxBeam da; fuer \luxImage ist es eine dicke Linse.
return function(T)
local K, O, C = T.K, T.O, T.C
local LS = require("hhgym-base-lens")
local cmd, set, num, on, list, warn = T.cmd, T.set, T.num, T.on, T.list, T.warn
local V, U = T.vec, T.out
local add, sub, dir = V.add, V.sub, V.dir
local path, opts, node, f4, P = U.path, U.opts, U.node, U.f4, U.P
local abs, sqrt, max, min, huge = math.abs, math.sqrt, math.max, math.min, math.huge
local rad, deg, sin, cos, tan, pi = math.rad, math.deg, math.sin, math.cos, math.tan, math.pi
local floor, ceil = math.floor, math.ceil
local trim, length = K.trim, T.length

local function word(W, de, en) return W.lang == "de" and de or en end
local function text(m, key, i, default)
  local g = type(m[key]) == "string" and T.groups(m[key]) or {}
  return g[i] or default
end
local function N_(x, p) return "\\pgfmathprintnumber[fixed,precision=" .. (p or 2) .. "]{" .. K.fmt(x, 5) .. "}" end
local function start(W, m, arg, kind, rest)
  local n
  if m.name and m.name ~= true then n = trim(K.stripbraces(m.name))
  else W.count = (W.count or 0) + 1; n = "lux-" .. kind .. "-" .. W.count end
  local e = { kind = kind, name = n, m = m, rest = rest, o = T.point(W, arg, { 0, 0 }), values = {} }
  T.setpt(W, e, "", e.o)
  function e.p(x, y) return { e.o[1] + x, e.o[2] + (y or 0) } end
  return e
end

------------------------------------------------------------------------
-- Objektiv
------------------------------------------------------------------------
local function custom(m)                            -- surfaces={{R}{d}{Glas}{halbe Hoehe}, ...}
  local t = {}
  for _, s in ipairs(list(m.surfaces)) do
    local g = T.groups(s)
    local R = num(g[1], huge)
    t[#t+1] = { R == 0 and huge or R, num(g[2], 0), g[3] and g[3] ~= "" and g[3] or nil, g[4] and num(g[4], nil) or nil }
  end
  t.stop = { floor(num(m["stop after"], 0)), num(m["stop distance"], 0) }
  return t
end
-- halbe Hoehe eines Glieds: nicht groesser als die Stelle, an der sich die Flaechen treffen
local function fitheight(a, b, d, h)
  for i = 0, 200 do
    local q = h * (1 - i / 200)
    local s1 = O.sag(abs(a) == huge and 0 or 1 / a, 0, q)
    local s2 = O.sag(abs(b) == huge and 0 or 1 / b, 0, q)
    if s1 and s2 and d + s2 - s1 >= 0 then return q * (i > 0 and 0.995 or 1) end
  end
  return h
end
cmd.objective = { opts = set("type,f,fnumber,surfaces,stop after,stop distance,opening,height,field,rays,fill,lead,length,"
  .. "image plane,planes,pupils,axis,housing,iris,labels,blocked,focal points") }
function cmd.objective.build(W, m, args, rest)
  local e = start(W, m, args[1], "objective", rest)
  local ty = trim(tostring(m.type or "triplet"))
  local spec
  if m.surfaces then
    spec = custom(m)
    if #spec < 2 then warn("\\luxObjective: surfaces braucht zwei oder mehr Flaechen"); return nil end
  else
    spec = LS.catalog[ty]
    if not spec then warn("\\luxObjective: type=" .. ty .. " unbekannt"); spec = LS.catalog.triplet end
  end
  local S, err = LS.new(spec, W.nm)
  if not S then warn(err); return nil end
  local f0 = S:cardinal()
  if m.f or not m.surfaces then spec = LS.scale(spec, num(m.f, 4) / abs(f0)) end
  local hh = m.height and num(m.height, 3) / 2
  -- Kittgruppen bekommen eine gemeinsame Hoehe
  local i = 1
  while i <= #spec do
    if spec[i][3] then
      local j = i
      while spec[j] and spec[j][3] do j = j + 1 end
      local h = huge
      for q = i, min(j, #spec) do h = min(h, spec[q][4] or hh or 1) end
      if hh and not m.surfaces then h = min(h, hh) end
      for q = i, j - 1 do if spec[q+1] then h = min(h, fitheight(spec[q][1], spec[q+1][1], spec[q][2], h)) end end
      for q = i, min(j, #spec) do spec[q][4] = h end
      i = j + 1
    else i = i + 1 end
  end
  for _, s in ipairs(spec) do s[3] = s[3] and T.material(W, s[3]) or nil end
  S = LS.new(spec, W.nm)
  e.S, e.spec = S, spec
  local f, H, H2, F, F2 = S:cardinal()
  e.kind, e.f, e.h1, e.h2, e.H = "lens", f, H, H2, spec[1][4] or 1
  e.F = T.frame(W, {}, P(e.o))
  -- Blende: aus der Blendenzahl, der Oeffnung oder so gross wie moeglich
  local k = S:pupils(1).r
  local most = spec.maxstop
  if not most then
    most = huge
    for _, s in ipairs(spec) do most = min(most, s[4] or huge) end
  end
  local r = m.fnumber and abs(f) / (2 * num(m.fnumber, 4) * k) or m.opening and num(m.opening, 1) / 2 or most
  if r > most * 1.0001 then
    warn(e.name .. ": Blendenzahl zu klein, groesste Oeffnung ist f/" .. f4(abs(f) / (2 * most * k)))
    r = most
  end
  e.r = r
  local en, ex = S:pupils(r)
  e.en, e.ex, e.f1, e.f2 = en, ex, F, F2
  -- Teile fuer die Strahlverfolgung der Szene
  local c = 0
  for q = 1, #spec - 1 do
    local s, t = spec[q], spec[q+1]
    if s[3] then
      c = c + 1
      local function R(x) return abs(x) == huge and "inf" or string.format("%.9g", x) end
      local x = (S.x[q] + S.x[q+1]) / 2
      local str = "name=" .. e.name .. "-L" .. c .. ",R1=" .. R(s[1]) .. ",R2=" .. R(W.sign == "cartesian" and t[1] or -t[1])
        .. ",thickness=" .. string.format("%.9g", s[2]) .. ",height=" .. string.format("%.9g", 2 * s[4]) .. ",glass=BK7"
      local L = T.part(W, e, "lens", str, { "(" .. string.format("%.9g,%.9g", e.o[1] + x, e.o[2]) .. ")" })
      if L then L.mat, L.rest = s[3], rest end
    end
  end
  local hs = 0
  for _, s in ipairs(spec) do hs = max(hs, s[4] or 0) end
  e.hmax = hs
  T.part(W, e, "aperture", "name=" .. e.name .. "-stop,opening=" .. string.format("%.9g", 2 * r) .. ",height="
    .. string.format("%.9g", 2 * max(1.25 * most ~= huge and 1.25 * most or r, r + 0.12)),
    { "(" .. string.format("%.9g,%.9g", e.o[1] + S.stop.x, e.o[2]) .. ")" }, not on(m.iris, true))
  T.setpt(W, e, "H", e.p(H)); T.setpt(W, e, "H'", e.p(H2))
  T.setpt(W, e, "F", e.p(F)); T.setpt(W, e, "F'", e.p(F2))
  T.setpt(W, e, "EP", e.p(en.x)); T.setpt(W, e, "AP", e.p(ex.x)); T.setpt(W, e, "end", e.p(S.length))
  T.setpt(W, e, "north", e.p(S.length / 2, hs)); T.setpt(W, e, "south", e.p(S.length / 2, -hs))
  local v = e.values
  v.fnumber, v["entrance pupil"], v["exit pupil"], v["stop diameter"] = abs(f) / (2 * en.r), 2 * en.r, 2 * ex.r, 2 * r
  v["back focus"], v.length, v["total length"] = F2 - S.length, S.length, F2
  v["maximum opening"] = abs(f) / (2 * most * k)
  setmetatable(v, { __index = function(_, key)
    local a, w = tostring(key):match("^(%a+) ([%d%.]+)$")
    w = tonumber(w)
    if not w then return nil end
    if a == "open" then return (e.open(w)) end
    if a == "falloff" then return e.falloff(w) end
  end })
  local cache = {}
  function e.open(w, n)
    if not cache[w] or n then cache[w] = { S:open(rad(w), r, nil, n) } end
    return cache[w][1], cache[w][2]
  end
  function e.falloff(w)                             -- Vignettierung mal cos^4
    local a = e.open(0)
    return a > 0 and e.open(w) / a * cos(rad(w)) ^ 4 or 0
  end
  return e
end

function cmd.objective.draw(W, e, out)
  local m, S, r = e.m, e.S, e.r
  local xi = e.f2                                   -- Bildebene
  local top = e.hmax
  if on(m.axis, true) then
    local a = num(m.lead, 1.5)
    path(out, opts("lux axis"), { e.p(-a - 0.2), e.p(max(xi, S.length) + 0.4) })
  end
  if on(m.housing, false) then
    local h = top + 0.12
    for _, s in ipairs{ 1, -1 } do
      path(out, opts("lux barrel"), { e.p(-0.1, s * h), e.p(S.length + 0.1, s * h), e.p(S.length + 0.1, s * (h + 0.16)), e.p(-0.1, s * (h + 0.16)) }, true)
    end
    local function bar(x, a) for _, s in ipairs{ 1, -1 } do path(out, opts("lux mount"), { e.p(x, s * a), e.p(x, s * h) }) end end
    for q, s in ipairs(e.spec) do
      if s[3] and not (q > 1 and e.spec[q-1][3]) then bar((S.x[q] + S.x[q+1]) / 2, s[4]) end
    end
  end
  -- Strahlen
  local n = m.rays and floor(num(m.rays, 5)) or (m.field and 5 or 0)
  local ymax = 0
  if n > 0 then
    local fields = list(m.field or "0")
    for q, w in ipairs(fields) do
      local a = rad(num(w, 0))
      local st = "lux field beam " .. ((q - 1) % 4 + 1)
      local free, cut = {}, {}
      for i = 1, n do
        local u = n == 1 and 0 or (-1 + 2 * (i - 1) / (n - 1)) * 0.995
        local p, d = S:start(a, u, 0, r, nil, num(m.lead, 1.5))
        local ok, z, pts = S:trace(p, d, nil, r)
        local t = {}
        for j, x in ipairs(pts) do t[j] = e.p(x[1], x[2]) end
        if ok then
          local l = (xi + num(m.length, 0) - ok[1]) / z[1]
          t[#t+1] = e.p(ok[1] + l * z[1], ok[2] + l * z[2])
          free[#free+1] = t
          ymax = max(ymax, abs(t[#t][2] - e.o[2]))
        else cut[#cut+1] = t end
      end
      if on(m.fill, false) and #free > 1 then
        local A, B = free[1], free[#free]
        for j = 1, #A - 1 do path(out, opts("lux beam", st, "lux field fill"), { A[j], A[j+1], B[j+1], B[j] }, true) end
      end
      for _, t in ipairs(free) do path(out, opts("lux ray", st), t) end
      if on(m.blocked, true) then
        for _, t in ipairs(cut) do if #t > 1 then path(out, opts("lux ray", st, "lux blocked ray"), t) end end
      end
    end
  end
  T.drawparts(W, e, out)
  if on(m["image plane"], n > 0) then
    local h = max(ymax + 0.25, 0.8)
    path(out, opts("lux image plane"), { e.p(xi, -h), e.p(xi, h) })
  end
  local function plane(x, h, st, l, below)
    path(out, opts(st), { e.p(x, -h), e.p(x, h) })
    if on(m.labels, true) then node(out, opts("lux tick label", below and "below" or "above"), e.p(x, below and -h or h), l) end
  end
  if on(m.planes, false) then
    plane(e.h1, top + 0.5, "lux principal plane", text(m, "labels", 1, "$H$"))
    plane(e.h2, top + 0.5, "lux principal plane", text(m, "labels", 2, "$H'$"))
  end
  if on(m.pupils, false) then
    for i, q in ipairs{ e.en, e.ex } do
      path(out, opts("lux pupil"), { e.p(q.x, -q.r), e.p(q.x, q.r) })
      path(out, opts("lux pupil edge"), { e.p(q.x - 0.08, q.r), e.p(q.x + 0.08, q.r) })
      path(out, opts("lux pupil edge"), { e.p(q.x - 0.08, -q.r), e.p(q.x + 0.08, -q.r) })
      if on(m.labels, true) then
        node(out, opts("lux tick label", "lux pupil label", "below"), e.p(q.x, -top - 0.15 - (i - 1) * 0.32),
          text(m, "labels", i + 2, i == 1 and word(W, "EP", "EnP") or word(W, "AP", "ExP")))
      end
    end
  end
  if on(m["focal points"], false) then
    for _, q in ipairs{ { e.f1, "$F$" }, { e.f2, "$F'$" } } do
      out[#out+1] = "\\node" .. opts("lux focus") .. " at " .. P(e.p(q[1])) .. " {};"
      node(out, opts("lux label", "below"), e.p(q[1]), q[2])
    end
  end
  T.label(out, m, e.p(S.length / 2, top + (on(m.housing, false) and 0.3 or 0)))
end

------------------------------------------------------------------------
-- Diagramme zu einem Objektiv
------------------------------------------------------------------------
local function nice(w, n)
  local q = w / n
  local p = 10 ^ floor(math.log(q, 10))
  for _, f in ipairs{ 1, 2, 5, 10 } do if f * p >= q * 0.999 then return f * p end end
end
local shades = { { 486.13, "F" }, { 587.56, "d" }, { 656.27, "C" } }
-- Treffer in der Ebene x fuer ein Raster der Pupille
local function spots(e, w, x, nm, n)
  local t = {}
  for i = 1, n do
    for j = 1, n do
      local u, v = -1 + 2 * (i - 0.5) / n, -1 + 2 * (j - 0.5) / n
      if u * u + v * v <= 1 then
        local p, d = e.S:start(rad(w), u, v, e.r, nil, 1)
        local q, z = e.S:trace(p, d, nm, e.r)
        if q then local l = (x - q[1]) / z[1]; t[#t+1] = { q[2] + l * z[2], q[3] + l * z[3] } end
      end
    end
  end
  return t
end
local function spread(t, c)
  local y, z, s = 0, 0, 0
  for _, q in ipairs(t) do y, z = y + q[1] / #t, z + q[2] / #t end
  if c then y, z = c[1], c[2] end
  for _, q in ipairs(t) do s = s + ((q[1] - y) ^ 2 + (q[2] - z) ^ 2) / #t end
  return sqrt(s), { y, z }
end
cmd.lensplot = { opts = set("show,field,width,height,n,focal length,focus,spacing,size,labels,max field,range") }
function cmd.lensplot.build(W, m, args, rest)
  local L = W.ent[trim(tostring(args[1]))]
  if not L or not L.S then warn("\\luxLensPlot: Objektiv '" .. tostring(args[1]) .. "' unbekannt"); return nil end
  local e = start(W, m, args[2], "lensplot", rest)
  e.L, e.show = L, trim(tostring(m.show or "spot"))
  if not ({ spot = 1, pupil = 1, falloff = 1, aberration = 1 })[e.show] then
    warn("\\luxLensPlot: show=" .. e.show .. " unbekannt"); e.show = "spot" end
  e.fields = {}
  for _, w in ipairs(list(m.field or (e.show == "spot" and "0,10" or "0,10,20"))) do e.fields[#e.fields+1] = num(w, 0) end
  if e.show == "spot" then
    -- beste Ebene auf der Achse
    local k = length(m["focal length"], "mm", 0.05) * 1e6 / L.f    -- Mikrometer je Zeichen-cm
    local bx, best = L.f2, huge
    if m.focus == nil or trim(tostring(m.focus)) == "best" then
      for i = -40, 40 do
        local x = L.f2 + i / 40 * 0.02 * L.f
        local s = spread(spots(L, 0, x, nil, 9))
        if s < best then best, bx = s, x end
      end
    else bx = L.f2 + num(m.focus, 0) / (k * 1e-3) end                -- in mm
    e.k = k
    e.spots = {}
    local n = floor(num(m.n, 13))
    local R = 0
    for i, w in ipairs(e.fields) do
      local all, sets = {}, {}
      for j, q in ipairs(shades) do
        sets[j] = spots(L, w, bx, q[1], n)
        for _, p in ipairs(sets[j]) do all[#all+1] = p end
      end
      if #all == 0 then warn(e.name .. ": kein Strahl kommt unter " .. w .. " Grad durch"); all[1] = { 0, 0 } end
      local s, c = spread(all)
      e.spots[i] = { sets = sets, c = c }
      e.values["spot " .. K.fmt(w, 2)] = s * k
      for _, p in ipairs(all) do R = max(R, abs(p[1] - c[1]), abs(p[2] - c[2])) end
    end
    e.airy = 1.2196698912665 * W.nm * 1e-3 * L.values.fnumber         -- Mikrometer
    e.values.airy = e.airy
    e.R = max(R * k, e.airy) * 1.1                                     -- halbe Breite in Mikrometer
  end
  return e
end
function cmd.lensplot.draw(W, e, out)
  local m, L = e.m, e.L
  local show = e.show
  if show == "spot" then
    local a = num(m.size, 2.2) / 2
    local st = nice(2 * e.R, 3)
    for i, s in ipairs(e.spots) do
      local c = e.p((i - 1) * (2 * a + num(m.spacing, 0.4)), 0)
      path(out, opts("lux plot frame"), { add(c, { -a, -a }), add(c, { a, -a }), add(c, { a, a }), add(c, { -a, a }) }, true)
      for j, t in ipairs(s.sets) do
        for _, p in ipairs(t) do
          local q = add(c, { (p[2] - s.c[2]) * e.k / e.R * a, (p[1] - s.c[1]) * e.k / e.R * a })
          out[#out+1] = "\\fill" .. opts("lux spot dot", "fill=" .. T.wlcolor(W, shades[j][1])) .. " " .. P(q) .. " circle[radius=0.022];"
        end
      end
      out[#out+1] = "\\path" .. opts("lux airy") .. " " .. P(c) .. " circle[radius=" .. f4(e.airy / e.R * a) .. "];"
      if on(m.labels, true) then
        node(out, opts("lux tick label", "above"), add(c, { 0, a }), "$\\luxdeg{" .. K.fmt(e.fields[i], 2) .. "}$")
      end
    end
    if on(m.labels, true) then
      local l = st / e.R * a
      path(out, opts("lux dim"), { e.p(-a, -a - 0.2), e.p(-a + l, -a - 0.2) })
      node(out, opts("lux tick label", "right"), e.p(-a + l, -a - 0.2), "$" .. N_(st) .. "\\,\\text{\\textmu}\\mathrm m$")
    end
  elseif show == "pupil" then
    local a = num(m.size, 2) / 2
    for i, w in ipairs(e.fields) do
      local c = e.p((i - 1) * (2 * a + num(m.spacing, 0.5)), 0)
      out[#out+1] = "\\path" .. opts("lux pupil disc") .. " " .. P(c) .. " circle[radius=" .. f4(a) .. "];"
      local share, grid = L.open(w)
      local n, cu, cv, z = 41, 0, 0, 0
      for u, r in pairs(grid) do for v in pairs(r) do cu, cv, z = cu + u, cv + v, z + 1 end end
      if z > 0 then
        cu, cv = -1 + 2 * (cu / z - 0.5) / n, -1 + 2 * (cv / z - 0.5) / n
        local t = {}
        for q = 0, 71 do                             -- Rand je Richtung durch Halbieren
          local d = dir(5 * q)
          local lo, hi = 0, 2
          for _ = 1, 12 do
            local s = (lo + hi) / 2
            local u, v = cu + s * d[1], cv + s * d[2]
            local ok = u * u + v * v <= 1
            if ok then local p, dd = L.S:start(rad(w), u, v, L.r, nil, 1); ok = L.S:trace(p, dd) end
            if ok then lo = s else hi = s end
          end
          t[#t+1] = add(c, { (cv + lo * d[2]) * a, (cu + lo * d[1]) * a })
        end
        path(out, opts("lux pupil open", e.rest), t, true)
      end
      if on(m.labels, true) then
        node(out, opts("lux tick label", "above"), add(c, { 0, a + 0.05 }), "$\\luxdeg{" .. K.fmt(w, 2) .. "}$")
        node(out, opts("lux tick label", "below"), add(c, { 0, -a - 0.05 }), "$" .. N_(100 * share, 0) .. "\\,\\%$")
      end
    end
  else
    local w, h = num(m.width, show == "falloff" and 5 or 2.6), num(m.height, 3)
    local function axis(a, b, s, t, xl, yl, q0)       -- a..b waagrecht, s..t senkrecht
      local X = function(x) return (x - a) / (b - a) * w end
      local Y = function(y) return (y - s) / (t - s) * h end
      path(out, opts("lux graph axis"), { e.p(0, 0), e.p(w, 0) })
      path(out, opts("lux graph axis"), { e.p(X(q0 or a), 0), e.p(X(q0 or a), h) })
      local st = nice(b - a, 4)
      for i = ceil(a / st - 1e-6), floor(b / st + 1e-6) do
        path(out, opts("lux graph axis"), { e.p(X(i * st), 0), e.p(X(i * st), -0.08) })
        node(out, opts("lux tick label", "below"), e.p(X(i * st), -0.08), "$" .. N_(i * st) .. "$")
      end
      node(out, opts("lux tick label", "below"), e.p(w / 2, -0.45), xl)
      node(out, opts("lux tick label", "above"), e.p(X(q0 or a), h), yl)
      return X, Y
    end
    if show == "falloff" then
      local b = num(m["max field"], 25)
      local X, Y = axis(0, b, 0, 1, "$w\\,/\\,{}^\\circ$", "$E/E_0$")
      for _, q in ipairs{ 0.5, 1 } do
        path(out, opts("lux graph axis"), { e.p(0, Y(q)), e.p(-0.08, Y(q)) })
        node(out, opts("lux tick label", "left"), e.p(-0.08, Y(q)), "$" .. N_(q) .. "$")
      end
      local A, B = {}, {}
      for i = 0, 25 do
        local x = b * i / 25
        A[#A+1], B[#B+1] = e.p(X(x), Y(min(1, L.falloff(x)))), e.p(X(x), Y(cos(rad(x)) ^ 4))
      end
      path(out, opts("lux falloff natural"), B)
      path(out, opts("lux falloff", e.rest), A)
    else                                              -- Oeffnungsfehler: Schnittweite ueber der Hoehe
      local k = length(m["focal length"], "mm", 0.05) * 1e3 / L.f       -- mm je Zeichen-cm
      local curves, R = {}, 1e-6
      for j, q in ipairs(shades) do
        local t = {}
        for i = 1, 30 do
          local u = i / 30
          local p, d = L.S:start(0, u, 0, L.r, nil, 1)
          local a, z = L.S:trace(p, d, q[1], L.r)
          if a then local x = a[1] - a[2] * z[1] / z[2] - L.f2; t[#t+1] = { x * k, u }; R = max(R, abs(x * k)) end
        end
        if #t > 0 then table.insert(t, 1, { t[1][1], 0 }) end
        curves[j] = t
      end
      R = num(m.range, R * 1.1)
      local X, Y = axis(-R, R, 0, 1, "$\\Delta s'\\,/\\,\\mathrm{mm}$", "$h/h_{\\max}$", 0)
      for j, t in ipairs(curves) do
        local s = {}
        for _, q in ipairs(t) do if abs(q[1]) <= R * 1.001 then s[#s+1] = e.p(X(q[1]), Y(q[2])) end end
        if #s > 1 then path(out, opts("lux aberration curve", T.wlstyle(W, shades[j][1]), e.rest), s) end
      end
    end
  end
  T.label(out, m, e.p(0, num(m.height, 2.6)))
end

------------------------------------------------------------------------
-- Schaerfentiefe
------------------------------------------------------------------------
cmd.dof = { opts = set("f,fnumber,distance,circle,show,compare,width,opening,labels,max distance,bar height") }
function cmd.dof.build(W, m, args, rest)
  local e = start(W, m, args[1], "dof", rest)
  e.fr, e.N, e.g, e.c = length(m.f, "mm", 0.05), num(m.fnumber, 4), length(m.distance, "m", 3), length(m.circle, "mm", 3e-5)
  if e.g <= e.fr then warn(e.name .. ": distance muss groesser als f sein"); e.g = 2 * e.fr end
  e.near, e.far, e.hyper = LS.dof(e.fr, e.N, e.g, e.c)
  local v = e.values
  v.near, v.far, v.hyperfocal, v.depth = e.near, e.far, e.hyper, e.far - e.near
  v["image distance"], v.opening = O.image(e.fr, e.g) * 1e3, e.fr / e.N * 1e3
  local t = {}
  for _, k in ipairs(list(m.show or "sketch")) do t[k] = true end
  e.show = t
  return e
end
function cmd.dof.draw(W, e, out)
  local m = e.m
  local lab = on(m.labels, true)
  local base = 0
  if e.show.sketch then                              -- schematisch, aber in sich richtig
    local f, g, D, c = 1.7, 5.2, num(m.opening, 2.4), 0.34
    local b = O.image(f, g)
    local b1, b2 = b * D / (D - c), b * D / (D + c)
    local g1, g2 = O.image(f, b1), O.image(f, b2)
    path(out, opts("lux sharp zone"), { e.p(-g2, -0.9), e.p(-g1, -0.9), e.p(-g1, 0.9), e.p(-g2, 0.9) }, true)
    path(out, opts("lux axis"), { e.p(-g2 - 0.5), e.p(b1 + 0.7) })
    for i, q in ipairs{ { g2, b2 }, { g1, b1 }, { g, b } } do
      local st = ({ "lux far ray", "lux near ray", "lux focus ray" })[i]
      for _, s in ipairs{ 1, -1 } do
        local h = s * D / 2
        local x = q[2] > b and q[2] or b               -- bis zum Schnittpunkt oder bis zum Sensor
        path(out, opts("lux ray", st), { e.p(-q[1]), e.p(0, h), e.p(x, h * (1 - x / q[2])) })
      end
      out[#out+1] = "\\node" .. opts("lux focus") .. " at " .. P(e.p(-q[1])) .. " {};"
    end
    local L = T.part(W, e, "lens", "f=" .. f .. ",height=" .. (D + 0.3), { P(e.o) })
    cmd.lens.draw(W, L, out)
    for _, s in ipairs{ 1, -1 } do path(out, opts("lux aperture"), { e.p(0.32, s * D / 2 * (1 - 0.32 / b2) + s * 0.03), e.p(0.32, s * (D / 2 + 0.35)) }) end
    path(out, opts("lux image plane"), { e.p(b, -1), e.p(b, 1) })
    path(out, opts("lux blur"), { e.p(b, -c / 2), e.p(b, c / 2) })
    if lab then
      local names = { word(W, "Fernpunkt", "far point"), word(W, "Nahpunkt", "near point") }
      node(out, opts("lux tick label", "above"), e.p(-g2, 0.95), text(m, "labels", 1, names[1]))
      node(out, opts("lux tick label", "above"), e.p(-g1, 0.95), text(m, "labels", 2, names[2]))
      node(out, opts("lux tick label", "below", "align=center"), e.p(-(g1 + g2) / 2, -0.95), text(m, "labels", 3, word(W, "Schärfentiefe", "depth of field")))
      node(out, opts("lux tick label", "above"), e.p(b, 1), text(m, "labels", 4, word(W, "Sensor", "sensor")))
      node(out, opts("lux tick label", "right"), e.p(b + 0.75, 0.32), text(m, "labels", 5, "$c$"))
      path(out, opts("lux dim line"), { e.p(b + 0.05, c / 2 - 0.05), e.p(b + 0.75, 0.32) })
    end
    base = -2.4
  end
  if e.show.scale then
    local Ns = {}
    for _, q in ipairs(list(m.compare or tostring(e.N))) do Ns[#Ns+1] = num(q, 4) end
    local w = num(m.width, 8)
    local G = m["max distance"] and length(m["max distance"], "m", 10)
    if not G then
      G = 1.6 * e.g
      for _, n in ipairs(Ns) do local _, b = LS.dof(e.fr, n, e.g, e.c); if b < 4 * e.g then G = max(G, 1.1 * b) end end
    end
    local X = function(x) return x / G * w end
    local bh = num(m["bar height"], 0.42)
    local y0 = base - #Ns * (bh + 0.16)
    for i, n in ipairs(Ns) do
      local a, b = LS.dof(e.fr, n, e.g, e.c)
      local y = base - i * (bh + 0.16) + 0.16
      local inf = b > G
      local x2 = inf and w + 0.3 or X(b)
      if inf then path(out, opts("lux sharp bar", e.rest), { e.p(X(a), y), e.p(w, y), e.p(x2, y + bh / 2), e.p(w, y + bh), e.p(X(a), y + bh) }, true)
      else path(out, opts("lux sharp bar", e.rest), { e.p(X(a), y), e.p(x2, y), e.p(x2, y + bh), e.p(X(a), y + bh) }, true) end
      if lab then node(out, opts("lux tick label", "left"), e.p(-0.05, y + bh / 2), "$f/" .. N_(n, 1) .. "$") end
    end
    path(out, opts("lux focus line"), { e.p(X(e.g), y0), e.p(X(e.g), base + 0.1) })
    path(out, opts("lux graph axis"), { e.p(0, y0), e.p(w, y0) })
    local a, u = 1, "m"
    if G < 0.5 then a, u = 1e-2, "cm" end
    local st = nice(G / a, 8)
    for i = 0, floor(G / a / st + 1e-6) do
      local x = X(i * st * a)
      path(out, opts("lux graph axis"), { e.p(x, y0), e.p(x, y0 - 0.08) })
      node(out, opts("lux tick label", "below"), e.p(x, y0 - 0.08), "$" .. N_(i * st) .. "$")
    end
    node(out, opts("lux tick label", "right"), e.p(w + 0.05, y0 - 0.25), "$g\\,/\\,\\mathrm{" .. u .. "}$")
  end
  T.label(out, m, e.p(0, 1.6))
end

------------------------------------------------------------------------
-- Formeln fuer \luxCalc: near, far (m), hyperfocal (m)
------------------------------------------------------------------------
local function dof(m)
  return LS.dof(length(m.f, "mm", 0.05), num(m.fnumber, 4), length(m.distance, "m", 3), length(m.circle, "mm", 3e-5))
end
T.calcs["near point"] = function(m) return (dof(m)) end
T.calcs["far point"] = function(m) return (select(2, dof(m))) end
T.calcs["hyperfocal distance"] = function(m) return (select(3, dof(m))) end
end
