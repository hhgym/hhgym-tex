-- hhgym-atom-history.lua -- historische Atommodelle, Streuversuch, Vergleich und Zeitleiste
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   T.plum(n)   Gleichgewicht von n Elektronen in einer positiven Kugel nach Thomson (eben): { {x, y}, .. } in Kugelradien
return function(T)
  local V, E, B, D, K = T.V, T.E, T.B, T.D, T.K
  local max, min, floor, abs, cos, sin, rad, deg, sqrt, pi = math.max, math.min, math.floor, math.abs, math.cos, math.sin, math.rad, math.deg, math.sqrt, math.pi
  local M = T.models
  local f3 = function(x) return ("%.3f"):format(x) end

  local function finish(C, m, s, R, y)
    if m.caption and m.caption ~= "none" then
      local c = m.caption
      local name = C.lang == "de" and s.e.de or s.e.en
      C.o:node("atom caption, anchor=north", { 0, -(y or R) - 0.18 }, (c == true or c == "symbol") and T.math(T.symbol(s)) or c == "name" and name or c == "both" and name .. " " .. T.math(T.symbol(s)) or K.stripbraces(c))
    end
  end
  local function setup(q, m, C, args)
    C.name = type(m.name) == "string" and m.name or "atom"
    C.signs = T.flag(m.signs, false)
    if m.transitions then T.warn("transitions gibt es in den Modellen bohr und shell") end
    return T.species(args[1]), T.num(m.size, 1.4)
  end
  local function ball(o, style, p, R) o:track(p[1] - R, p[2] - R) o:track(p[1] + R, p[2] + R) o:emit("\\path[" .. style .. "] " .. o:co(p) .. " circle[radius=" .. f3(R) .. "];") end

  -- Demokrit: unteilbares Teilchen; Dalton: Kugel mit elementeigener Groesse
  function M.democritus(q, m, C, args)
    local s, R = setup(q, m, C, args)
    ball(C.o, "atom solid ball", { 0, 0 }, R)
    finish(C, m, s, R)
  end
  function M.dalton(q, m, C, args)
    local s, R = setup(q, m, C, args)
    if not m.size then R = 0.55 + 0.16 * s.e.mass ^ (1 / 3) end
    ball(C.o, "atom solid ball, atom dalton ball", { 0, 0 }, R)
    if m.labels ~= "none" then C.o:node("atom dalton label", { 0, 0 }, T.math("\\mathrm{" .. s.e.sym .. "}")) end
    finish(C, m, s, R)
  end

  -- Thomson: Energie r^2/2 je Elektron (positive Ladung n in der Einheitskugel) und 1/r untereinander
  local memo = {}
  function T.plum(n)
    if memo[n] then return memo[n] end
    if n == 1 then return { { 0, 0 } } end
    local best, bestE
    for try = 1, n > 30 and 2 or 6 do
      local rng = require("hhgym-cas-num").rng(17 * n + try)
      local P = {}
      for i = 1, n do local r, w = 0.75 * sqrt(rng.uniform()), 2 * pi * rng.uniform() P[i] = { r * cos(w), r * sin(w) } end
      local step, En = 0.25, nil
      local function energy(P)
        local s = 0
        for i = 1, n do
          s = s + n * (P[i][1] ^ 2 + P[i][2] ^ 2) / 2
          for j = i + 1, n do s = s + 1 / sqrt((P[i][1] - P[j][1]) ^ 2 + (P[i][2] - P[j][2]) ^ 2 + 1e-9) end
        end
        return s
      end
      En = energy(P)
      for _ = 1, n > 30 and 150 or 400 do
        local G, big = {}, 1e-9
        for i = 1, n do
          local gx, gy = -n * P[i][1], -n * P[i][2]
          for j = 1, n do
            if j ~= i then
              local dx, dy = P[i][1] - P[j][1], P[i][2] - P[j][2]
              local d = (dx * dx + dy * dy + 1e-9) ^ 1.5
              gx, gy = gx + dx / d, gy + dy / d
            end
          end
          G[i] = { gx, gy }
          big = max(big, sqrt(gx * gx + gy * gy))
        end
        local Q = {}
        for i = 1, n do Q[i] = { P[i][1] + step * G[i][1] / big, P[i][2] + step * G[i][2] / big } end
        local e = energy(Q)
        if e < En then P, En, step = Q, e, step * 1.2 else step = step * 0.5 end
        if step < 1e-7 then break end
      end
      if not bestE or En < bestE then best, bestE = P, En end
    end
    -- groesste Ausdehnung hoechstens 0.86 der Kugel
    local r = 0
    for _, p in ipairs(best) do r = max(r, sqrt(p[1] ^ 2 + p[2] ^ 2)) end
    if r > 0.86 then for _, p in ipairs(best) do p[1], p[2] = p[1] * 0.86 / r, p[2] * 0.86 / r end end
    memo[n] = best
    return best
  end
  function M.thomson(q, m, C, args)
    local s, R = setup(q, m, C, args)
    ball(C.o, "atom positive matter", { 0, 0 }, R)
    for i, p in ipairs(s.electrons > 0 and T.plum(s.electrons) or {}) do T.electron(C, { p[1] * R, p[2] * R }, "", C.name .. "-" .. i) end
    finish(C, m, s, R)
  end

  -- Rutherford: winziger Kern, Elektronen auf beliebig geneigten Bahnen
  local function ellipse(o, style, a, b, w, x0, y0)
    x0, y0 = x0 or 0, y0 or 0
    local c, s = cos(rad(w)), sin(rad(w))
    o:param(style, function(t) return x0 + a * cos(t) * c - b * sin(t) * s, y0 + a * cos(t) * s + b * sin(t) * c end,
      function(t) return -a * sin(t) * c - b * cos(t) * s, -a * sin(t) * s + b * cos(t) * c end, 0, 2 * pi, 16)
  end
  local function onellipse(a, b, w, t) local c, s = cos(rad(w)), sin(rad(w)) return { a * cos(t) * c - b * sin(t) * s, a * cos(t) * s + b * sin(t) * c } end
  function M.rutherford(q, m, C, args)
    local s, R = setup(q, m, C, args)
    local n = s.electrons
    local shown = min(n, T.int(m.electrons, 12, 0, 60))
    local rings = shown <= 1 and 1 or min(5, max(2, math.ceil(shown / 2.5)))
    for i = 1, rings do ellipse(C.o, "atom orbit", R, R * (0.28 + 0.1 * ((i * 2) % 3)), 180 * (i - 1) / rings + 20) end
    T.nucleus(C, s, { 0, 0 }, m.nucleus or "point")
    for i = 1, shown do
      local k = (i - 1) % rings + 1
      T.electron(C, onellipse(R, R * (0.28 + 0.1 * ((k * 2) % 3)), 180 * (k - 1) / rings + 20, 0.6 + 2 * pi * floor((i - 1) / rings) / math.ceil(shown / rings) + 0.9 * k), "", C.name .. "-" .. i)
    end
    finish(C, m, s, R)
  end
  -- Nagaoka 1904: Elektronenring wie bei Saturn
  function M.nagaoka(q, m, C, args)
    local s, R = setup(q, m, C, args)
    local o, n = C.o, min(max(s.electrons, 1), 60)
    local function half(from, to)
      o:param("atom orbit", function(t) return R * cos(t), 0.32 * R * sin(t) end, function(t) return -R * sin(t), 0.32 * R * cos(t) end, from, to, 8)
      for i = 0, n - 1 do local t = 2 * pi * (i + 0.3) / n if (t < pi) == (from == 0) then T.electron(C, { R * cos(t), 0.32 * R * sin(t) }) end end
    end
    half(0, pi)
    ball(o, "atom positive ball", { 0, 0 }, 0.4 * R)
    half(pi, 2 * pi)
    o:node("atom text", { 0, 0 }, T.math(s.z .. "+"))
    finish(C, m, s, R, 0.45 * R)
  end
  -- Sommerfeld: Ellipsen mit dem Kern im Brennpunkt, grosse Halbachse n^2, kleine n*k
  function M.sommerfeld(q, m, C, args)
    local s, R = setup(q, m, C, args)
    if not m.size then R = 2 end
    local o = C.o
    local occ = T.occupation(m, s)
    local nmax = m.shells and T.int(m.shells, 3, 1, 6) or max(1, #occ)
    local list = {}
    if m["quantum numbers"] then
      for _, x in ipairs(T.list(m["quantum numbers"])) do local a, b = x:match("(%d+)%D+(%d+)") if a then list[#list + 1] = { tonumber(a), tonumber(b) } end end
    else for n = 1, nmax do for k = 1, n do list[#list + 1] = { n, k } end end end
    local top = 1
    for _, x in ipairs(list) do top = max(top, x[1]) end
    local f = R / (top * top)
    if m.radii == "equal" then f = nil end
    for i, x in ipairs(list) do
      local n, k = x[1], x[2]
      if k > n or k < 1 then T.warn("quantum numbers: k geht von 1 bis n") k = max(1, min(n, k)) end
      local a = f and f * n * n or R * n / top
      local b = a * k / n
      local c = sqrt(a * a - b * b)
      local w = T.num(m.tilt, 0) * (i - 1)
      o:open(("rotate=%.2f"):format(w))
      ellipse(o, "atom orbit, atom ellipse " .. ((k - 1) % 5 + 1), a, b, 0, -c, 0)
      if m.electrons ~= "none" then T.electron(C, { -c + a * cos(1 + i), b * sin(1 + i) }) end
      if m.labels and m.labels ~= "none" then o:node("atom shell label", { -c - a * cos(0.5 + 0.35 * k), b * sin(0.5 + 0.35 * k) }, T.math(n .. "_" .. k)) end
      o:close()
    end
    T.nucleus(C, s, { 0, 0 }, m.nucleus or "point")
    finish(C, m, s, R)
  end
  -- Elektronenhuelle als Wolke ohne Bahnen (Schema)
  function M.cloud(q, m, C, args)
    local s, R = setup(q, m, C, args)
    ball(C.o, "atom cloud", { 0, 0 }, R)
    T.nucleus(C, s, { 0, 0 }, m.nucleus or "point")
    finish(C, m, s, R)
  end

  ----------------------------------------------------------------------
  -- Streuversuch
  ----------------------------------------------------------------------
  T.known.atomScattering = { "energy;impact;range;width;height;model;view;labels;asymptotes;stages;closest;grid;marks" }
  -- Streuwinkel in Grad und kleinster Abstand in fm; E in MeV, b in fm
  function T.scatter(z, En, b)
    local d = 2 * z * 1.43996448 / En
    if b == 0 then return 180, d end
    return deg(2 * math.atan(d / (2 * abs(b)))), d / 2 + sqrt(d * d / 4 + b * b)
  end
  local function path(z, En, b, R, n)
    -- 1/r = sin(phi)/b + d/(2b^2) (cos(phi) - 1), phi vom Einlauf her gemessen
    local d = 2 * z * 1.43996448 / En
    local r, sg = {}, b < 0 and -1 or 1
    b = abs(b)
    if b < 1e-9 then return { { -R, 0 }, { -d, 0 }, back = true } end
    local last = 2 * math.atan(2 * b / d)
    for i = 0, n do
      local x = last * (0.5 - 0.5 * cos(pi * i / n))
      local u = sin(x) / b + d / (2 * b * b) * (cos(x) - 1)
      if u > 1 / (3 * R) then r[#r + 1] = { -cos(x) / u, sg * sin(x) / u } end
    end
    return r
  end
  local function clip(P, X, Y)
    local r = {}
    local function inside(p) return abs(p[1]) <= X and abs(p[2]) <= Y end
    for i, p in ipairs(P) do
      local a = P[i - 1]
      if a and inside(a) ~= inside(p) then
        local u, v = a, p
        for _ = 1, 30 do local m = { (u[1] + v[1]) / 2, (u[2] + v[2]) / 2 } if inside(m) == inside(a) then u = m else v = m end end
        r[#r + 1] = u
      end
      if inside(p) then r[#r + 1] = p end
    end
    return r
  end
  T.views = {}
  function T.views.nucleus(m, C, s)
    local o = C.o
    local En = T.num(m.energy, 5.5)
    local d = 2 * s.z * 1.43996448 / En
    local w, h = T.num(m.width, 8), T.num(m.height, 6)
    local X = T.num(m.range, 3.2 * d)                        -- halbe Breite in fm
    local f = w / 2 / X
    local Y = h / 2 / f
    local bs = m.impact and T.numbers(m.impact) or nil
    if not bs then bs = {} for _, x in ipairs { -1.6, -1.05, -0.6, -0.28, -0.08, 0.08, 0.28, 0.6, 1.05, 1.6 } do bs[#bs + 1] = x * d end end
    C.staged = T.flag(m.stages, true)
    if m.model == "thomson" then
      ball(o, "atom positive matter", { 0, 0 }, 0.42 * h)
      for _, p in ipairs(T.plum(min(s.electrons, 40))) do T.electron(C, { p[1] * 0.42 * h, p[2] * 0.42 * h }) end
      for i, b in ipairs(bs) do
        local y = b * f
        if abs(y) < h / 2 then
          if C.staged then T.stage(C, 1 + i) end
          local bend = 0.02 * y
          o:run("atom alpha path", { { -w / 2, y }, { -w / 6, y, w / 6, y + bend, w / 2, y + 3 * bend } })
          ball(o, "atom alpha", { -w / 2, y }, 0.09)
        end
      end
      return
    end
    for i, b in ipairs(bs) do
      if C.staged then T.stage(C, 1 + i) end
      local P = clip(path(s.z, En, b, X * 1.5, 90), X, Y)
      local L = {}
      for j, p in ipairs(P) do L[j] = { p[1] * f, p[2] * f } end
      if #L > 1 then
        o:poly("atom alpha path" .. (P.back and "" or ""), L)
        ball(o, "atom alpha", L[1], 0.09)
        if abs(b) < 1e-9 then o:line("atom alpha path", { -d * f, 0.05 }, { -X * f, 0.05 }) end
      end
      local th = T.scatter(s.z, En, b)
      if m.asymptotes == b or T.flag(m.asymptotes) and (#bs == 1) then
        local x0 = (d / 2) and 0
        local a = rad(b < 0 and -th or th)
        o:line("atom help line", { -w / 2, b * f }, { w / 2, b * f })
        -- zweite Asymptote im selben Abstand vom Kern
        local nx, ny = -sin(a) * b * f, cos(a) * b * f
        o:line("atom help line", { nx - 1.2 * cos(a), ny - 1.2 * sin(a) }, { nx + 0.45 * h * cos(a), ny + 0.45 * h * sin(a) })
        -- Schnittpunkt der Asymptoten
        local t = (b * f - ny) / sin(a)
        local ix = nx + t * cos(a)
        o:param("atom angle mark", function(x) return ix + 0.9 * cos(x), b * f + 0.9 * sin(x) end, function(x) return -0.9 * sin(x), 0.9 * cos(x) end, 0, a, 4)
        o:node("atom term label", { ix + 1.15 * cos(a / 2), b * f + 1.15 * sin(a / 2) }, T.math("\\vartheta"))
        o:line("atom help line", { -w / 2 + 0.4, 0 }, { 0, 0 })
        o:line("atom measure", { -w / 2 + 0.6, 0 }, { -w / 2 + 0.6, b * f })
        o:node("atom term label, anchor=east", { -w / 2 + 0.55, b * f / 2 }, T.math("b"))
      end
      if m.labels == "angle" or m.labels == "impact" then
        local p = L[#L]
        if p then
          local t = m.labels == "angle" and T.math(T.sig(C, th, 3) .. "^\\circ") or T.math("b=" .. T.sig(C, abs(b), 3) .. "\\,\\mathrm{fm}")
          local side = abs(p[1]) > abs(p[2]) * w / h and (p[1] > 0 and "west" or "east") or (p[2] > 0 and "south" or "north")
          o:node("atom term label, anchor=" .. side, { p[1] * 1.02, p[2] * 1.02 }, t)
        end
      end
    end
    if C.staged then T.stage(C, 1) end
    ball(o, "atom nucleus ball", { 0, 0 }, max(0.09, 1.25 * s.a ^ (1 / 3) * f))
    if T.flag(m.closest) then
      o:emit("\\draw[atom help line] (0,0) circle[radius=" .. f3(d * f) .. "];")
      o:node("atom term label, anchor=north", { 0, -d * f - 0.03 }, T.math("d=" .. T.sig(C, d, 3) .. "\\,\\mathrm{fm}"))
    end
  end
  -- Folie: viele Atome, wenige Rueckstreuungen
  function T.views.foil(m, C, s)
    local o = C.o
    local w, h = T.num(m.width, 8), T.num(m.height, 5)
    local d, cols = 0.95, 4
    local rows = floor(h / (d * 0.87) + 0.5)
    local x0 = -(cols - 1) * d / 2
    for j = 1, cols do for i = 1, rows do
      local x, y = x0 + (j - 1) * d, (i - (rows + 1) / 2) * d + (j % 2 == 0 and d / 2 or 0)
      if abs(y) < h / 2 then ball(o, "atom foil atom", { x, y }, d * 0.48) ball(o, "atom nucleus ball", { x, y }, 0.035) end
    end end
    local n = 9
    for i = 1, n do
      local y = -h / 2 + h * (i - 0.5) / n
      ball(o, "atom alpha", { -w / 2, y }, 0.07)
      if i == 6 then o:poly("atom alpha path", { { -w / 2, y }, { x0 + d - 0.02, y }, { -w / 2 + 0.5, y + 1.5 } })
      elseif i == 3 then o:poly("atom alpha path", { { -w / 2, y }, { x0 + 2 * d, y }, { w / 2 - 0.4, y - 1.2 } })
      else o:line("atom alpha path", { -w / 2, y }, { w / 2, y }) end
    end
    if m.labels ~= "none" then
      o:node("atom text, anchor=south", { 0, h / 2 + 0.15 }, T.say(C, "Goldfolie", "gold foil"))
      o:node("atom text, anchor=south west", { -w / 2 - 0.1, h / 2 + 0.15 }, T.math("\\alpha") .. T.say(C, "-Teilchen", "~particles"))
    end
  end
  function T.views.setup(m, C, s)
    local o = C.o
    local R = T.num(m.height, 5) / 2
    o:emit("\\draw[atom screen] " .. o:co(T.pol(R, 172)) .. " arc[start angle=172, end angle=-172, radius=" .. f3(R) .. "];") o:track(R, R) o:track(-R, -R)
    o:rect("atom source", -R - 1.5, -0.35, -R - 0.7, 0.35)
    o:rect("atom source hole", -R - 1.15, -0.05, -R - 0.7, 0.05)
    o:line("atom alpha path, -", { -R - 0.95, 0 }, { 0, 0 })
    o:rect("atom foil", -0.04, -0.55, 0.04, 0.55)
    for _, w in ipairs { 0, 3, -3, 9, -8, 35, -60, 145 } do
      o:line("atom alpha path" .. (abs(w) > 20 and ", atom rare path" or ""), { 0, 0 }, T.pol(R - 0.05, w))
      ball(o, "atom flash", T.pol(R - 0.02, w), 0.06)
    end
    if m.labels ~= "none" then
      o:node("atom text, anchor=north", { -R - 1.1, -0.4 }, T.say(C, "Quelle", "source"))
      o:node("atom text, anchor=north", { 0, -0.6 }, T.say(C, "Goldfolie", "gold foil"))
      o:node("atom text, anchor=south", { 0, R + 0.08 }, T.say(C, "Leuchtschirm", "fluorescent screen"))
    end
  end
  function T.views.distribution(m, C, s)
    local o = C.o
    local w, h = T.num(m.width, 8), T.num(m.height, 5)
    local function f(x) return math.log(1 / sin(rad(x) / 2) ^ 4, 10) end
    local top = f(10)
    local px, py = T.axes(C, { x1 = 0, x2 = 180, y1 = 0, y2 = math.ceil(top), w = w, h = h, xstep = 30, ystep = 1, x = T.math("\\vartheta") .. " in Grad", y = T.math("N(\\vartheta)/N(180^\\circ)"),
      ytick = function(v) return T.math("10^{" .. floor(v + 0.5) .. "}") end, grid = T.flag(m.grid) })
    if C.lang ~= "de" then for i, l in ipairs(o.L) do o.L[i] = l:gsub("in Grad", "in degrees") end end
    local run = D.graph(f, 10, 180, 4)
    for _, r in ipairs(run) do for i = 1, #r, 2 do r[i], r[i + 1] = px(r[i]), py(r[i + 1]) end end
    o:run("atom curve", run)
    -- Messwerte von Geiger und Marsden 1913 (Gold), auf 150 Grad bezogen
    if m.marks ~= "none" and s.z == 79 then
      for _, t in ipairs { { 150, 33.1 }, { 135, 43.0 }, { 120, 51.9 }, { 105, 69.5 }, { 75, 211 }, { 60, 477 }, { 45, 1435 }, { 37.5, 3300 }, { 30, 7800 }, { 22.5, 27300 }, { 15, 132000 } } do
        o:node("atom data point, fill=red!75!black", { px(t[1]), py(math.log(t[2] / 33.1, 10) + f(150)) }, "")
      end
    end
  end
  function T.cmd.atomScattering(q, m, C, args)
    local v = m.view or "nucleus"
    if not T.views[v] then T.warn("view=" .. v .. " unbekannt (nucleus, foil, setup, distribution)") v = "nucleus" end
    T.views[v](m, C, T.species(args[1] ~= "" and args[1] or "Au"))
  end

  ----------------------------------------------------------------------
  -- Vergleich und Zeitleiste
  ----------------------------------------------------------------------
  T.epochs = {
    democritus = { "um 400 v.\\,Chr.", "c.\\ 400 BC", "Demokrit", "Democritus", "unteilbare Teilchen", "indivisible particles" },
    dalton = { "1803", "1803", "Dalton", "Dalton", "Kugeln, je Element gleich", "spheres, alike for each element" },
    thomson = { "1904", "1904", "Thomson", "Thomson", "Elektronen in positiver Masse", "electrons in positive matter" },
    nagaoka = { "1904", "1904", "Nagaoka", "Nagaoka", "Elektronenring", "ring of electrons" },
    rutherford = { "1911", "1911", "Rutherford", "Rutherford", "kleiner Kern, leere Hülle", "tiny nucleus, empty shell" },
    bohr = { "1913", "1913", "Bohr", "Bohr", "feste Bahnen", "fixed orbits" },
    sommerfeld = { "1916", "1916", "Sommerfeld", "Sommerfeld", "Ellipsenbahnen", "elliptical orbits" },
    shell = { "ab 1916", "from 1916", "Schalenmodell", "shell model", "Kossel, Lewis, Langmuir", "Kossel, Lewis, Langmuir" },
    wave = { "1924", "1924", "de Broglie", "de Broglie", "stehende Wellen", "standing waves" },
    cloud = { "1926", "1926", "Schrödinger", "Schrödinger", "Wahrscheinlichkeitswolke", "cloud of probability" },
  }
  T.known.atomCompare = { "models;size;gap;years;titles;descriptions;text width;columns;stages;nucleus;electrons" }
  T.known.atomTimeline = { T.known.atomCompare[1] }
  local function row(q, m, C, args, timeline)
    local o = C.o
    local s = T.species(args[1] ~= "" and args[1] or "Na")
    local L = m.models and T.list(m.models) or timeline and { "democritus", "dalton", "thomson", "rutherford", "bohr", "sommerfeld", "cloud" } or { "dalton", "thomson", "rutherford", "bohr", "cloud" }
    local R = T.num(m.size, timeline and 0.85 or 1.1)
    local step = 2 * R + T.num(m.gap, 0.5)
    C.staged = T.flag(m.stages, true)
    local tw = T.num(m["text width"], step - 0.1)
    if timeline then o:line("atom time axis", { -step / 2, 0 }, { #L * step - step / 2 + 0.2, 0 }) end
    for i, k in ipairs(L) do
      local f, ep = T.models[k], T.epochs[k] or {}
      if not f then T.warn("Modell " .. k .. " unbekannt oder Bibliothek " .. tostring(T.modellibs[k]) .. " nicht geladen")
      else
        if C.staged then T.stage(C, i) end
        local cols = T.int(m.columns, 99, 1, 99)
        local x, y = ((i - 1) % cols) * step, -floor((i - 1) / cols) * (2 * R + 1.6)
        o:open(("shift={(%.3f,%.3f)}"):format(x, timeline and R + 0.45 or y))
        local mm = { size = k == "dalton" and tostring(0.8 * R) or tostring(R), nucleus = k == "bohr" and (m.nucleus or "point") or m.nucleus, electrons = m.electrons }
        if (k == "bohr" or k == "shell") then local n = #T.occupation(mm, s) mm.first = tostring(R / max(n, 1) * (n > 1 and 0.7 or 1)) mm.nucleus = "point" end
        local old = C.name
        f(q, setmetatable(mm, { __index = function(_, key) return key == "name" and "atom-" .. k or nil end }), C, { args[1] ~= "" and args[1] or "Na" })
        C.name = old
        o:close()
        local z = C.lang == "de" and 0 or 1
        if C.staged then o:stage(i) end
        if timeline then
          o:line("atom time tick", { x, 0.1 }, { x, -0.1 })
          if m.years ~= "false" then o:node("atom text, anchor=north, font=\\small\\bfseries", { x, -0.14 }, ep[1 + z] or "") end
          y = -0.5
        else y = y - R - 0.12 end
        local t = {}
        if m.titles ~= "false" then t[#t + 1] = (ep[3 + z] or k) .. ((not timeline and m.years ~= "false" and ep[1 + z]) and "\\\\" .. ep[1 + z] or "") end
        if T.flag(m.descriptions, timeline) and ep[5] then t[#t + 1] = "\\scriptsize " .. ep[5 + z] end
        if #t > 0 then o:node("atom text, anchor=north, align=center, text width=" .. f3(tw) .. "cm", { x, y }, table.concat(t, "\\\\")) end
      end
    end
  end
  function T.cmd.atomCompare(q, m, C, args) row(q, m, C, args, false) end
  function T.cmd.atomTimeline(q, m, C, args) row(q, m, C, args, true) end

  local S = T.stepkinds
  function S.scattering(C, name, what, p, m)
    local s = T.species(name)
    local a, b = (what or ""):match("^([%d%.]+)%s*[,;/ ]%s*([%d%.]+)$")
    local En = tonumber(a or what) or 5.5
    local d = 2 * s.z * 1.43996448 / En
    local L = { { "d", "\\dfrac{1}{4\\pi\\varepsilon_0}\\cdot\\dfrac{2\\,Z\\,e^2}{E}=1{,}440\\,\\mathrm{MeV\\,fm}\\cdot\\dfrac{2\\cdot" .. s.z .. "}{" .. T.sig(C, En, 3) .. "\\,\\mathrm{MeV}}", T.sig(C, d, p) .. "\\,\\mathrm{fm}" } }
    if b then
      b = tonumber(b)
      L[2] = { "\\tan\\dfrac\\vartheta2", "\\dfrac d{2b}=\\dfrac{" .. T.sig(C, d, p) .. "\\,\\mathrm{fm}}{2\\cdot" .. T.sig(C, b, 3) .. "\\,\\mathrm{fm}}", T.sig(C, d / 2 / b, p) }
      L[3] = { "\\vartheta", "2\\arctan(" .. T.sig(C, d / 2 / b, p) .. ")", T.sig(C, T.scatter(s.z, En, b), p) .. "^\\circ" }
    end
    return L
  end
end
