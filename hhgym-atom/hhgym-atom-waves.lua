-- hhgym-atom-waves.lua -- stehende Elektronenwellen: \atomStandingWave, \atomDraw[model=wave] (Bibliothek history)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local V, D = T.V, T.D
  local max, min, floor, abs, cos, sin, pi, rad = math.max, math.min, math.floor, math.abs, math.cos, math.sin, math.pi, math.rad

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

  local S = T.stepkinds
  S["de broglie"] = function(C, name, what, p)
    local s, n = T.species(name), tonumber(what) or 1
    local v, r = V.velocity(s.z, n), V.radius(s.z, n, math.huge)
    local lam = 6.62607015e-34 / (9.1093837015e-31 * v) * 1e12
    return { { "\\lambda", "\\dfrac{h}{m_\\mathrm e\\,v_{" .. n .. "}}=\\dfrac{6{,}6261\\cdot10^{-34}\\,\\mathrm{Js}}{9{,}1094\\cdot10^{-31}\\,\\mathrm{kg}\\cdot" .. T.sig(C, v, p) .. "\\,\\mathrm{\\tfrac ms}}", T.sig(C, lam, p) .. "\\,\\mathrm{pm}" },
      { "\\dfrac{2\\pi\\,r_{" .. n .. "}}{\\lambda}", "\\dfrac{2\\pi\\cdot" .. T.sig(C, r, p) .. "\\,\\mathrm{pm}}{" .. T.sig(C, lam, p) .. "\\,\\mathrm{pm}}", tostring(n) } }
  end
end
