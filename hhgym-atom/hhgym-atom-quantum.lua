-- hhgym-atom-quantum.lua -- stehende Wellen, Potentialtopf, Radialfunktionen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local V, D, K, B = T.V, T.D, T.K, T.B
  local W = require("hhgym-atom-calc-wave")
  T.W = W
  local max, min, floor, abs, cos, sin, sqrt, pi, rad = math.max, math.min, math.floor, math.abs, math.cos, math.sin, math.sqrt, math.pi, math.rad

  -- Welle um einen Kreis; n nicht ganzzahlig: sie schliesst sich nicht
  local function ring(o, style, R, a, n, phase, turns)
    local w = 2 * pi * (turns or 1)
    local function r(t) return R + a * sin(n * t + phase) end
    local function dr(t) return a * n * cos(n * t + phase) end
    o:param(style, function(t) return r(t) * cos(t), r(t) * sin(t) end,
      function(t) return dr(t) * cos(t) - r(t) * sin(t), dr(t) * sin(t) + r(t) * cos(t) end, 0, w, math.ceil(12 * max(1, n) * (turns or 1)))
  end
  T.known.atomStandingWave = { "radius;amplitude;envelope;nucleus;labels;turns;phase;stages;unrolled;width" }
  function T.cmd.atomStandingWave(q, m, C, args)
    local o = C.o
    local L = T.numbers("{" .. args[1] .. "}")
    if #L == 0 then L = { 3 } end
    local R, x = T.num(m.radius, 1.2), 0
    C.staged = T.flag(m.stages, true)
    for i, n in ipairs(L) do
      if C.staged then T.stage(C, i) end
      local whole = abs(n - floor(n + 0.5)) < 1e-6
      local a = T.num(m.amplitude, min(0.28 * R, 1.6 * R / max(n, 1)))
      local ph = rad(T.num(m.phase, 0))
      if T.flag(m.unrolled) then
        local w = T.num(m.width, 6)
        local y = -(i - 1) * (2.6 * a + 0.4)
        o:line("atom orbit", { 0, y }, { w, y })
        o:run("atom wave", D.graph(function(t) return y + a * sin(2 * pi * n * t / w + ph) end, 0, w, w / max(8, 12 * n)))
        if m.labels ~= "none" then
          o:line("atom measure", { 0, y + a + 0.15 }, { w / n, y + a + 0.15 })
          o:node("atom term label, anchor=south", { w / n / 2, y + a + 0.16 }, T.math("\\lambda"))
          o:node("atom term label, anchor=west", { w + 0.1, y }, T.math((whole and "2\\pi r=" .. floor(n + 0.5) or "2\\pi r=" .. T.dec(C, ("%g"):format(n))) .. "\\,\\lambda"))
        end
      else
        o:open(("shift={(%.3f,0)}"):format(x))
        o:track(-R - a, -R - a) o:track(R + a, R + a)
        o:emit(("\\draw[atom wave orbit] (0,0) circle[radius=%.4f];"):format(R))
        if whole and m.envelope ~= "false" then ring(o, "atom wave envelope", R, a, n, ph + pi) end
        ring(o, whole and "atom wave" or "atom wave, atom broken wave", R, a, n, ph, T.num(m.turns, whole and 1 or 2))
        if m.nucleus ~= "none" then o:node("atom nucleus point", { 0, 0 }, "") end
        if m.labels ~= "none" then o:node("atom caption, anchor=north", { 0, -R - a - 0.1 }, T.math("n=" .. T.dec(C, ("%g"):format(n)))) end
        o:close()
      end
      x = x + 2 * (R + 0.3 * R) + 0.5
    end
  end
  -- Atommodell mit stehenden Wellen auf den Bahnen
  T.models.wave = function(q, m, C, args)
    local s = T.species(args[1])
    local o = C.o
    local occ = T.occupation(m, s)
    local n = max(#occ, m.shells and T.int(m.shells, 1, 1, 8) or 1)
    local size = T.num(m.size, 0.5 + 0.55 * n)
    for i = 1, n do
      local R = size * i / n * (n == 1 and 0.8 or 1)
      o:emit(("\\draw[atom wave orbit] (0,0) circle[radius=%.4f];"):format(R)) o:track(R, R) o:track(-R, -R)
      if (occ[i] or 0) > 0 then ring(o, "atom wave envelope", R, 0.24 * size / n, i, pi) ring(o, "atom wave", R, 0.24 * size / n, i, 0) end
    end
    T.nucleus(C, s, { 0, 0 }, m.nucleus or "point")
  end

  ----------------------------------------------------------------------
  -- Potentialtopf
  ----------------------------------------------------------------------
  T.known.atomWell = { "length well;levels;show;depth;mass;electrons;transitions;width;height;labels;scale;axis;stages;energy unit;amplitude;" .. T.transitionkeys }
  function T.cmd.atomWell(q, m, C, args)
    local o = C.o
    local L = T.num(args[1] ~= "" and args[1] or m["length well"], 1)
    local mass = T.num(m.mass, 1)
    local depth = m.depth and T.num(m.depth, 10)
    local count = T.int(m.levels, m.electrons and max(3, math.ceil(T.int(m.electrons, 2, 0, 60) / 2) + 1) or 4, 1, 20)
    local w, h = T.num(m.width, 3.6), T.num(m.height, 6)
    local S = {}
    if depth then
      S = W.finite(depth, L, mass)
      if #S == 0 then T.warn("Topf ist zu flach") return end
      for i = #S, count + 1, -1 do if m.levels then S[i] = nil end end
    else for n = 1, count do S[n] = { E = W.box(n, L, mass), psi = function(x) return W.well(n, L, x) end } end end
    local top = depth or S[#S].E * 1.0
    local even = m.scale == "even"
    local function y(e, n) return even and 0.5 + (n - 1) * (h - 0.9) / max(1, #S - 1) or h * e / (depth and top or S[#S].E) * (depth and 0.94 or 0.88) end
    for n, s in ipairs(S) do s.y = y(s.E, n) end
    C.staged = T.flag(m.stages, true)
    -- Waende
    local side = depth and 1.0 or 0.3
    if depth then
      local yd = h * 0.94
      o:rect("atom wall", -side, 0, 0, yd) o:rect("atom wall", w, 0, w + side, yd)
      o:poly("atom potential", { { -side, yd }, { 0, yd }, { 0, 0 }, { w, 0 }, { w, yd }, { w + side, yd } })
    else
      o:rect("atom wall", -side, 0, 0, h + 0.35) o:rect("atom wall", w, 0, w + side, h + 0.35)
      o:poly("atom potential", { { 0, h + 0.35 }, { 0, 0 }, { w, 0 }, { w, h + 0.35 } })
    end
    local show = m.show or "wave"
    if show ~= "wave" and show ~= "density" and show ~= "none" and show ~= "both" then T.warn("show=" .. show .. " unbekannt (wave, density, both, none)") end
    local f, unit = T.energyunit(m)
    local ne = m.electrons and T.int(m.electrons, 0, 0, 60) or 0
    for n, s in ipairs(S) do
      if C.staged then T.stage(C, n) end
      local gap = min((S[n + 1] and S[n + 1].y or s.y + 2) - s.y, n == 1 and 9 or 9)
      local a = T.num(m.amplitude, min(0.42, 0.42 * gap))
      local x1, x2 = depth and -side or 0, depth and w + side or w
      o:line("atom level", { x1, s.y }, { x2, s.y })
      local peak = 0
      for i = 0, 200 do peak = max(peak, abs(s.psi(L * i / 200))) end
      if show == "density" or show == "both" then
        local run = D.graph(function(x) return s.y + 1.5 * a * (s.psi(x / w * L) / peak) ^ 2 end, x1, x2, w / (10 * n + 6))
        local R = { { x1, s.y } }
        for i, r in ipairs(run) do R[#R + 1] = r end
        R[#R + 1] = { x2, s.y }
        o:run("atom density curve", R)
      end
      if show == "wave" or show == "both" then
        o:run("atom wave", D.graph(function(x) return s.y + a * s.psi(x / w * L) / peak end, x1, x2, w / (8 * n + 6)))
      end
      if m.labels ~= "none" then
        o:node("atom level label, anchor=east", { -side - 0.08, s.y }, T.math("n=" .. n))
        o:node("atom level label, anchor=west", { w + side + 0.08, s.y }, T.math(T.sig(C, s.E * f, T.int(m.digits, 3, 1, 9)) .. "\\," .. unit))
      end
      for e = 1, min(2, ne - 2 * (n - 1)) do
        local x = w / 2 + (e == 1 and -0.12 or 0.12)
        o:line("atom spin, draw=atomelectron, line width=0.9pt", { x, s.y + (e == 1 and -0.17 or 0.17) }, { x, s.y + (e == 1 and 0.17 or -0.17) })
      end
    end
    if m.axis ~= "none" then
      o:stage(1)
      o:line("atom measure", { 0, -0.2 }, { w, -0.2 })
      o:node("atom term label, anchor=north", { w / 2, -0.24 }, T.math("L=" .. T.sig(C, L, 3) .. "\\,\\mathrm{nm}"))
    end
    local list = T.transitions(m.transitions)
    if #list > 0 then
      local H = {}
      function H.energy(n) return S[n] and S[n].E end
      H.order = function(n) return S[n] and n end
      function H.draw(t, kind, nm, dE, i, cnt)
        T.levelarrow(C, t, kind, nm, dE, w * (0.22 + 0.62 * (i - 0.5) / cnt), S[t.from].y, S[t.to].y)
      end
      C.stagebase = #S
      if C.m.medium == nil then C.m.medium = "vacuum" end
      T.drawtransitions(C, H, list)
    end
  end

  ----------------------------------------------------------------------
  -- Radialfunktionen
  ----------------------------------------------------------------------
  T.known.atomRadial = { "show;to;width;height;labels;maxima;nodes;unit;z;grid;stages" }
  function T.cmd.atomRadial(q, m, C, args)
    local o = C.o
    local L = T.list("{" .. args[1] .. "}")
    local Z = T.num(m.z, 1)
    local F, to = {}, 0
    for _, s in ipairs(L) do
      local n, l = s:match("^(%d)([spdf])")
      n, l = tonumber(n), T.E.lnum[l]
      if not n or n <= l then T.warn("Orbital '" .. s .. "' gibt es nicht") else
        F[#F + 1] = { n = n, l = l, f = W.radial(n, l, Z), name = n .. "\\mathrm{" .. T.E.letter[l] .. "}" }
        to = max(to, W.rmax(n, l, Z, 0.985))
      end
    end
    if #F == 0 then return end
    local pm = m.unit == "pm"
    local u = pm and V.bohr_radius or 1
    to = m.to and T.num(m.to, to) / u or to
    local show = m.show or "probability"
    local titles = { probability = { "4\\pi r^2\\,|\\psi|^2", "D(r)=r^2R^2" }, wave = { "R", "R(r)" }, density = { "R^2", "R(r)^2" } }
    if not titles[show] then T.warn("show=" .. show .. " unbekannt (probability, wave, density)") show = "probability" end
    local function g(f) return show == "probability" and function(r) return (r * f(r)) ^ 2 end or show == "density" and function(r) return f(r) ^ 2 end or f end
    local lo, hi = 0, 0
    for _, x in ipairs(F) do
      x.g = g(x.f)
      for i = 0, 400 do local v = x.g(to * i / 400 + 1e-9) lo, hi = min(lo, v), max(hi, v) end
    end
    if show ~= "probability" then                          -- s-Funktionen sind am Kern sehr gross
      local s = 0
      for _, x in ipairs(F) do for i = 8, 400 do s = max(s, abs(x.g(to * i / 400))) end end
      hi = min(hi, 2.2 * s)
    end
    local w, h = T.num(m.width, 8), T.num(m.height, 4.5)
    C.staged = T.flag(m.stages, true)
    local px, py = T.axes(C, { x1 = 0, x2 = to * u, y1 = lo * 1.1, y2 = hi * 1.08, w = w, h = h, yticks = false, grid = T.flag(m.grid),
      x = T.math("r") .. " in " .. (pm and "pm" or T.math("a_0")), y = T.math(titles[show][2]) })
    local spots = {}
    for i, x in ipairs(F) do
      if C.staged then T.stage(C, 1 + i) end
      local a = 0
      if show ~= "probability" and x.g(1e-9) > hi * 1.08 then
        local z = W.zeros(function(r) return x.g(r) - hi * 1.08 end, 1e-9, to, 400) a = z[1] or 0
      end
      local run = D.graph(x.g, a + 1e-9, to, to / 60)
      for _, r in ipairs(run) do for k = 1, #r, 2 do r[k], r[k + 1] = px(r[k] * u), py(r[k + 1]) end end
      o:run("atom curve, atom curve " .. ((i - 1) % 4 + 1), run)
      -- groesstes Maximum
      local best, bv = 0, -1
      for k = 1, 2000 do local r = to * k / 2000 local v = x.g(r) if v > bv and r > a then best, bv = r, v end end
      if T.flag(m.maxima) and show == "probability" then
        o:line("atom help line", { px(best * u), py(0) }, { px(best * u), py(bv) })
      end
      if T.flag(m.nodes) then
        for _, r in ipairs(W.zeros(x.f, to * 1e-3, to, 600)) do o:node("atom node point", { px(r * u), py(0) }, "") end
      end
      if m.labels ~= "none" then
        local r = show == "probability" and best or a + 0.12 * i * to
        local X, Yy, text = px(r * u), py(x.g(r)) + 0.03, x.name
        if show == "probability" then
          if T.flag(m.maxima) then text = text .. "{:}\\," .. T.sig(C, best * u, 3) .. (pm and "\\,\\mathrm{pm}" or "\\,a_0") end
          for _ = 1, 9 do for _, p in ipairs(spots) do if abs(p[1] - X) < (T.flag(m.maxima) and 1.9 or 0.6) and abs(p[2] - Yy) < 0.36 then Yy = p[2] + 0.37 end end end
          spots[#spots + 1] = { X, Yy }
        end
        o:node("atom curve label, anchor=" .. (show == "probability" and "south" or "south west"), { X, Yy }, T.math(text))
      end
    end
  end

  local S = T.stepkinds
  function S.well(C, name, what, p)
    local L, n = T.num(name, 1), tonumber(what) or 1
    return { { "E_{" .. n .. "}", "\\dfrac{h^2\\cdot n^2}{8\\,m_\\mathrm e\\,L^2}=\\dfrac{(6{,}6261\\cdot10^{-34}\\,\\mathrm{Js})^2\\cdot" .. n .. "^2}{8\\cdot9{,}1094\\cdot10^{-31}\\,\\mathrm{kg}\\cdot(" .. T.sig(C, L * 1e-9, 3) .. "\\,\\mathrm m)^2}",
      T.sig(C, W.box(n, L) * 1.602176634e-19, p) .. "\\,\\mathrm J" }, { "", nil, nil } }
  end
  local well = S.well
  function S.well(C, name, what, p)
    local r = well(C, name, what, p)
    r[2] = { "", T.electronvolt(C, W.box(tonumber(what) or 1, T.num(name, 1)), p), rel = "\\approx" }
    return r
  end
  S["de broglie"] = function(C, name, what, p)
    local s, n = T.species(name), tonumber(what) or 1
    local v, r = V.velocity(s.z, n), V.radius(s.z, n, math.huge)
    local lam = 6.62607015e-34 / (9.1093837015e-31 * v) * 1e12
    return { { "\\lambda", "\\dfrac{h}{m_\\mathrm e\\,v_{" .. n .. "}}=\\dfrac{6{,}6261\\cdot10^{-34}\\,\\mathrm{Js}}{9{,}1094\\cdot10^{-31}\\,\\mathrm{kg}\\cdot" .. T.sig(C, v, p) .. "\\,\\mathrm{\\tfrac ms}}", T.sig(C, lam, p) .. "\\,\\mathrm{pm}" },
      { "\\dfrac{2\\pi\\,r_{" .. n .. "}}{\\lambda}", "\\dfrac{2\\pi\\cdot" .. T.sig(C, r, p) .. "\\,\\mathrm{pm}}{" .. T.sig(C, lam, p) .. "\\,\\mathrm{pm}}", tostring(n) } }
  end
end
