-- hhgym-quantum-interferometer.lua -- Bibliothek interferometer: einzelne Photonen am Strahlteiler und im Mach-Zehnder-Interferometer
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local N = require("hhgym-cas-num")
  local cos, sin, rad, floor, max = math.cos, math.sin, math.rad, math.floor, math.max

  T.known.quantBeamSplitter = { "light;mean;seed;counts;labels;reflectivity" }
  function T.cmd.quantBeamSplitter(q, m, C, args)
    local o = C.o
    local n = T.int(args[1] ~= "" and args[1] or "1000", 1000, 1, 1e6)
    local light = m.light or "single"
    if light ~= "single" and light ~= "laser" then T.warn("light=" .. light .. " unbekannt (single, laser)") light = "single" end
    local R = T.num(m.reflectivity, 0.5)
    local mu = T.num(m.mean, 0.5)
    -- Zaehlen: Pulse mit genau einem Photon oder mit Poisson-verteilter Zahl
    local r = N.rng(T.int(m.seed, 1, 0, 1e9))
    local a, b, both = 0, 0, 0
    for _ = 1, n do
      local k = 1
      if light == "laser" then
        k = 0
        local p, u = math.exp(-mu), r.uniform()
        while u > p and k < 50 do u, k = u - p, k + 1 p = p * mu / k end
      end
      local x, y = false, false
      for _ = 1, k do if r.uniform() < R then y = true else x = true end end
      if x then a = a + 1 end if y then b = b + 1 end if x and y then both = both + 1 end
    end
    T.source(C, { 0, 0 }, 0, light == "single" and T.say(C, "Einzelphotonen-\\\\quelle", "single photon\\\\source") or T.say(C, "schwacher\\\\Laser", "weak\\\\laser"))
    T.beam(C, { { 0, 0 }, { 2, 0 }, { 4.2, 0 } }) T.beam(C, { { 2, 0 }, { 2, 2 } })
    T.splitter(C, { 2, 0 }, 45)
    T.lab(C, "quant label, anchor=north", { 2, -0.35 }, T.say(C, "Strahlteiler", "beam splitter"))
    T.detector(C, { 4.2, 0 }, 0, nil) T.detector(C, { 2, 2 }, 90, nil)
    -- Koinzidenzzaehler
    o:poly("quant wire", { { 4.56, 0 }, { 5.4, 0 }, { 5.4, 1.5 } }) o:poly("quant wire", { { 2, 2.36 }, { 2, 2.6 }, { 5.4, 2.6 }, { 5.4, 2.1 } })
    o:rect("quant block", 5.05, 1.5, 5.75, 2.1) o:node("quant label", { 5.4, 1.8 }, "$\\&$")
    if m.counts ~= "false" then
      T.lab(C, "quant label, anchor=north", { 4.4, -0.32 }, T.math("\\mathrm D_1\\colon\\; N_1=" .. a))
      T.lab(C, "quant label, anchor=east", { 1.65, 2.15 }, T.math("\\mathrm D_2\\colon\\; N_2=" .. b))
      local g = both * n / max(1, a * b)
      T.lab(C, "quant label, anchor=west", { 5.85, 1.8 }, "$N_{12}=" .. both .. "$\\\\$g^{(2)}=" .. T.fixed(C, g, both == 0 and 0 or 2) .. "$")
    end
  end

  -- Wahrscheinlichkeiten an D1 und D2, dazu absorbierter oder herausgefilterter Anteil
  function T.machzehnder(phase, m)
    local open, mark, erase, block = T.flag(m.open), T.flag(m.marker), T.flag(m.eraser), T.flag(m.block)
    if block then
      if open then return 0.5, 0, 0.5 end                          -- unterer Weg gesperrt: nur der obere erreicht D1
      return 0.25, 0.25, 0.5
    end
    if open then return 0.5, 0.5, 0 end
    local V = T.num(m.visibility, 1)
    if mark and not erase then V = 0 end
    local f = mark and erase and 0.5 or 1
    local c = V * cos(rad(phase))
    return f * (1 + c) / 2, f * (1 - c) / 2, 1 - f
  end
  T.known.quantInterferometer = { "phase;view;open;marker;eraser;block;visibility;labels;phasors;probabilities;width;height;grid" }
  function T.cmd.quantInterferometer(q, m, C, args)
    local o = C.o
    local ph = T.num(args[1] ~= "" and args[1] or m.phase, 0)
    if m.view == "curve" then
      local X = T.plane(C, { x1 = 0, x2 = 720, y1 = 0, y2 = 1, w = T.num(m.width, 7), h = T.num(m.height, 3), xstep = 180, ystep = 0.5, xtick = function(v) return T.math(("%d^\\circ"):format(v)) end,
        x = "$\\varphi$", y = T.say(C, "Wahrscheinlichkeit", "probability"), grid = T.flag(m.grid) })
      local G = {}
      for i = 1, 2 do
        X.plot("quant curve, quant series " .. i, function(x) return (select(i, T.machzehnder(x, m))) end)
        G[i] = { "quant curve, quant series " .. i, "D$_" .. i .. "$" }
      end
      T.legend(C, X.w + 0.3, X.h - 0.3, G)
      if args[1] ~= "" or m.phase then for i = 1, 2 do o:node("quant point", { X.px(ph), X.py((select(i, T.machzehnder(ph, m)))) }, "") end end
      return
    elseif m.view and m.view ~= "setup" then T.warn("view=" .. m.view .. " unbekannt (setup, curve)") end
    local x1, x2, y2 = 1.2, 5, 2.6
    local open, mark, erase, block = T.flag(m.open), T.flag(m.marker), T.flag(m.eraser), T.flag(m.block)
    local p1, p2, lost = T.machzehnder(ph, m)
    T.source(C, { 0, 0 }, 0, T.say(C, "einzelne\\\\Photonen", "single\\\\photons"))
    T.beam(C, { { 0, 0 }, { x1, 0 } })
    T.beam(C, { { x1, 0 }, { x1, y2 }, { x2, y2 } })
    if block then T.beam(C, { { x1, 0 }, { 0.5 * (x1 + x2), 0 } }) o:line("quant beam, quant dim beam", { 0.5 * (x1 + x2), 0 }, { x2, 0 }) o:line("quant beam, quant dim beam", { x2, 0 }, { x2, y2 })
    else T.beam(C, { { x1, 0 }, { x2, 0 }, { x2, y2 } }) end
    local dim1, dim2 = p1 < 1e-9, p2 < 1e-9
    T.beam(C, { { x2, y2 }, { x2 + 1.6, y2 } }, dim1 and "quant dim beam" or nil, not dim1)
    T.beam(C, { { x2, y2 }, { x2, y2 + 1.4 } }, dim2 and "quant dim beam" or nil, not dim2)
    T.splitter(C, { x1, 0 }, 45) T.splitter(C, { x2, y2 }, 45, open)
    T.mirror(C, { x1, y2 }, 45) T.mirror(C, { x2, 0 }, 45)
    T.detector(C, { x2 + 1.6, y2 }, 0, nil, p1 > 1 - 1e-9) T.detector(C, { x2, y2 + 1.4 }, 90, nil, p2 > 1 - 1e-9)
    local pr = m.probabilities ~= "false"
    T.lab(C, "quant label, anchor=west", { x2 + 2.0, y2 }, "D$_1$" .. (pr and ": " .. T.percent(C, p1, (p1 * 100) % 1 > 0.05 and (p1 * 100) % 1 < 0.95 and 1 or 0) or ""))
    T.lab(C, "quant label, anchor=west", { x2 + 0.35, y2 + 1.6 }, "D$_2$" .. (pr and ": " .. T.percent(C, p2, (p2 * 100) % 1 > 0.05 and (p2 * 100) % 1 < 0.95 and 1 or 0) or ""))
    if not (args[1] == "" and not m.phase) or not (open or mark or block) then
      T.glass(C, { 0.36 * x1 + 0.64 * x2, y2 }, 0, T.math("\\varphi=" .. T.degrees(C, ph)))
    end
    if block then
      o:rect("quant obstacle", 0.5 * (x1 + x2) - 0.02, -0.28, 0.5 * (x1 + x2) + 0.24, 0.28)
      T.lab(C, "quant label, anchor=north", { 0.5 * (x1 + x2) + 0.1, -0.35 }, T.say(C, "Hindernis", "obstacle") .. ": " .. T.percent(C, lost))
    end
    if mark then
      for _, z in ipairs { { { 0.68 * x1 + 0.32 * x2, y2 }, 90, "\\updownarrow" }, { { 0.68 * x1 + 0.32 * x2, 0 }, 0, "\\leftrightarrow" } } do
        T.glass(C, z[1], 0, nil, "quant polariser") T.lab(C, "quant label, anchor=south", { z[1][1], z[1][2] + 0.3 }, T.math(z[3]))
      end
      if erase then
        T.glass(C, { x2 + 0.95, y2 }, 0, nil, "quant polariser") T.glass(C, { x2, y2 + 0.85 }, 90, nil, "quant polariser")
        T.lab(C, "quant label, anchor=north", { x2 + 0.95, y2 - 0.32 }, "$45^\\circ$") T.lab(C, "quant label, anchor=east", { x2 - 0.32, y2 + 0.85 }, "$45^\\circ$")
      end
    end
    -- Zeiger der beiden Wege und ihre Summe an jedem Detektor
    if T.flag(m.phasors) and not (open or block) then
      for i, c in ipairs { { x2 + 1.9, y2 - 1.65 }, { x2 - 1.9, y2 + 2.1 } } do
        local a = rad(ph + (i == 2 and 180 or 0))
        local s = 0.6
        o:emit("\\draw[quant phasor circle] " .. o:co(c) .. (" circle[radius=%.3f];"):format(2 * s))
        o:track(c[1] - 2 * s, c[2] - 2 * s) o:track(c[1] + 2 * s, c[2] + 2 * s)
        local p, e = { c[1] + s, c[2] }, { c[1] + s + s * cos(a), c[2] + s * sin(a) }
        o:line("quant phasor", c, p) o:line("quant phasor, quant second phasor", p, e)
        if (1 + cos(a)) > 1e-6 then o:line("quant phasor sum", c, e) end
      end
    end
  end
end
