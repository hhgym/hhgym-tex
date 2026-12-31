-- hhgym-quantum-precision.lua -- Bibliothek precision: Feinstruktur, Lamb-Verschiebung und Zwei-Photonen-Uebergang im Wasserstoff
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Dirac-Energien mit reduzierter Masse; Lamb-Verschiebungen und Hyperfeinaufspaltungen als Messwerte:
-- 2s-2p1/2 1057,845 MHz, 1s 8172,84 MHz (Udem u. a., arXiv 0809.2985), 1s-2s 2466061413187035 Hz (Parthey u. a., arXiv 1107.3101),
-- Hyperfein 1s 1420,406, 2s 177,557, 2p1/2 59,17, 2p3/2 23,65 MHz.
return function(T)
  local O = T.O
  local sqrt, max, min, abs, exp = math.sqrt, math.max, math.min, math.abs, math.exp
  local alpha = 7.2973525693e-3
  local mr = O.me / (1 + O.me / T.U.const.mp.value) * O.c ^ 2 / O.h * 1e-6   -- MHz
  -- Dirac-Energie minus Bohr-Energie in MHz
  function T.dirac(n, j2)                                          -- j2 = 2j
    local k = (j2 + 1) / 2
    local a2 = alpha * alpha
    local d = a2 / (k + sqrt(k * k - a2))
    local x = a2 / (n - d) ^ 2
    -- (1+x)^(-1/2) - 1 + a2/(2n^2), ohne Ausloeschung entwickelt
    local s = -(x - a2 / n ^ 2) / 2 + 3 / 8 * x * x - 5 / 16 * x ^ 3
    return mr * s
  end
  T.lamb, T.lamb1s, T.f1s2s = 1057.845, 8172.84, 2466061413187035
  local letters = { [0] = "s", "p", "d", "f", "g" }
  local function megahertz(C, x, p) x = abs(x) return x >= 1000 and T.sig(C, x / 1000, p) .. "\\,\\mathrm{GHz}" or T.sig(C, x, p) .. "\\,\\mathrm{MHz}" end

  T.known.quantFineStructure = { "labels;height;width;columns" }
  function T.cmd.quantFineStructure(q, m, C, args)
    local o = C.o
    local n = T.int(args[1] ~= "" and args[1] or "2", 2, 1, 4)
    local h, w = T.num(m.height, 5), T.num(m.width, 2.1)
    local cw = 0.62 * w                                            -- Breite der Striche
    local J = {}
    for k = 1, n do J[k] = { j2 = 2 * k - 1, e = T.dirac(n, 2 * k - 1) } end
    local cols = T.int(m.columns, n <= 2 and 4 or 2, 1, 4)
    local lo = J[1].e
    local sc = 0.72 * h / abs(lo)
    local top = 0.86 * h
    local function y(e) return top + e * sc end
    local heads = { "Bohr", T.say(C, "Feinstruktur\\\\(Dirac)", "fine structure\\\\(Dirac)"), T.say(C, "Lamb-\\\\Verschiebung", "Lamb\\\\shift"), T.say(C, "Hyperfein-\\\\struktur", "hyperfine\\\\structure") }
    for c = 1, cols do o:stage(c) T.lab(C, "quant label, anchor=south", { (c - 1) * w + cw / 2, h }, heads[c]) end
    local function level(c, z) o:line("quant level", { (c - 1) * w, z }, { (c - 1) * w + cw, z }) end
    local function join(c, a, b) o:line("quant label line", { (c - 1) * w + cw, a }, { c * w, b }) end
    o:stage(1)
    level(1, top) T.lab(C, "quant level label, anchor=east", { -0.08, top }, T.math("n=" .. n))
    if cols < 2 then return end
    o:stage(2)
    for k, s in ipairs(J) do
      level(2, y(s.e)) join(1, top, y(s.e))
      if cols == 2 then
        local t = {}
        for l = k - 1, k do if l < n then t[#t + 1] = n .. "\\mathrm{" .. letters[l] .. "}_{" .. s.j2 .. "/2}" end end
        T.lab(C, "quant level label, anchor=west", { w + cw + 0.08, y(s.e) }, T.math(table.concat(t, ",\\;")) .. "\\quad " .. T.math("-" .. megahertz(C, s.e, 3)))
      else T.lab(C, "quant level label, anchor=south", { w + cw / 2, y(s.e) + 0.02 }, T.math("j=\\tfrac" .. s.j2 .. "2")) end
    end
    if cols < 3 then return end
    o:stage(3)
    -- weitere Stufen vergroessert gezeichnet
    local L
    if n == 1 then L = { { "1\\mathrm s_{1/2}", y(J[1].e), y(J[1].e) + 0.9, T.lamb1s, 1420.406, 1 } }
    elseif n == 2 then
      L = { { "2\\mathrm p_{1/2}", y(J[1].e), y(J[1].e) - 0.15, nil, 59.17, 0.5 }, { "2\\mathrm s_{1/2}", y(J[1].e), y(J[1].e) + 0.95, T.lamb, 177.557, 1 }, { "2\\mathrm p_{3/2}", y(J[2].e), y(J[2].e), nil, 23.65, 0.4 } }
    else T.warn("\\quantFineStructure: Lamb-Verschiebung und Hyperfeinstruktur nur fuer n = 1 und 2") return end
    for _, s in ipairs(L) do
      level(3, s[3]) join(2, s[2], s[3])
      T.lab(C, "quant level label, anchor=south", { 2 * w + cw / 2, s[3] + 0.02 }, T.math(s[1]))
    end
    if n == 2 then
      o:line("quant measure", { 2 * w + 0.88 * cw, L[1][3] }, { 2 * w + 0.88 * cw, L[2][3] })
      T.lab(C, "quant tick label, anchor=east", { 2 * w + 0.88 * cw - 0.02, (L[1][3] + L[2][3]) / 2 + 0.07 }, T.math(T.sig(C, T.lamb, 5) .. "\\,\\mathrm{MHz}"))
      o:line("quant measure", { w + 0.9 * cw, y(J[1].e) }, { w + 0.9 * cw, y(J[2].e) })
      T.lab(C, "quant tick label, anchor=east", { w + 0.9 * cw - 0.02, (y(J[1].e) + y(J[2].e)) / 2 }, T.math(megahertz(C, J[2].e - J[1].e, 4)))
    else T.lab(C, "quant tick label, anchor=north", { 2 * w + cw / 2, L[1][3] - 0.04 }, T.math("+" .. megahertz(C, T.lamb1s, 3))) end
    if cols < 4 then return end
    o:stage(4)
    for _, s in ipairs(L) do
      local d = 0.2 * s[6] + 0.1
      for i, sg in ipairs { 1, -1 } do
        level(4, s[3] + sg * d) join(3, s[3], s[3] + sg * d)
        local F = s[1]:find("3/2") and { 2, 1 } or { 1, 0 }
        T.lab(C, "quant tick label, anchor=west", { 3 * w + cw + 0.05, s[3] + sg * d }, "$F=" .. F[i] .. "$")
      end
      T.lab(C, "quant tick label, anchor=west", { 3 * w + cw + 0.95, s[3] }, T.math(T.sig(C, s[5], 4) .. "\\,\\mathrm{MHz}"))
    end
  end

  T.known.quantLambShift = { "view;labels;height;width" }
  function T.cmd.quantLambShift(q, m, C, args)
    local o = C.o
    if m.view == "experiment" then
      o:rect("quant block", 0, -0.4, 1, 0.4) o:node("quant label", { 0.5, 0 }, T.say(C, "Ofen", "oven") .. "\\\\H$_2$")
      T.beam(C, { { 1, 0 }, { 2.2, 0 } }, "quant matter colour") o:rect("quant block", 2.2, -0.45, 3.6, 0.45) o:node("quant label", { 2.9, 0 }, T.say(C, "Elektronen-\\\\stoß", "electron\\\\impact"))
      T.beam(C, { { 3.6, 0 }, { 4.6, 0 } }, "quant matter colour") T.lab(C, "quant label, anchor=south", { 4.1, 0.05 }, "$2\\mathrm s_{1/2}$")
      o:rect("quant field region", 4.6, -0.75, 6.8, 0.75) o:node("quant label", { 5.7, 0.4 }, T.say(C, "Mikrowellen", "microwaves")) o:node("quant label", { 5.7, -0.45 }, "$2\\mathrm s_{1/2}\\to2\\mathrm p$")
      T.beam(C, { { 4.6, 0 }, { 8, 0 } }, "quant matter colour")
      o:rect("quant metal target", 8, -0.5, 8.15, 0.5) T.lab(C, "quant label, anchor=north", { 8.1, -0.55 }, T.say(C, "Wolfram:\\\\Elektronen nur\\\\von $2\\mathrm s_{1/2}$", "tungsten:\\\\electrons only\\\\from $2\\mathrm s_{1/2}$"))
      return
    elseif m.view and m.view ~= "levels" then T.warn("view=" .. m.view .. " unbekannt (levels, experiment)") end
    local h, w = T.num(m.height, 4.5), T.num(m.width, 5)
    local fs = 10969.04                                             -- 2p3/2 - 2p1/2 in MHz
    local u = h / fs
    local y = { 0, T.lamb * u, h }
    o:line("quant level", { 0.55 * w, y[1] }, { w, y[1] }) o:line("quant level", { 0, y[2] }, { 0.45 * w, y[2] }) o:line("quant level", { 0.55 * w, y[3] }, { w, y[3] })
    T.lab(C, "quant level label, anchor=west", { w + 0.08, y[1] }, "$2\\mathrm p_{1/2}$") T.lab(C, "quant level label, anchor=east", { -0.08, y[2] }, "$2\\mathrm s_{1/2}$") T.lab(C, "quant level label, anchor=west", { w + 0.08, y[3] }, "$2\\mathrm p_{3/2}$")
    o:line("quant guide", { 0.45 * w, y[2] }, { w, y[2] })
    o:line("quant measure", { 0.85 * w, 0 }, { 0.85 * w, y[2] })
    T.lab(C, "quant label, anchor=south", { 0.8 * w, y[2] + 0.03 }, "$1057{,}8\\,\\mathrm{MHz}$")
    o:line("quant arrow", { 0.3 * w, y[2] }, { 0.6 * w, y[3] })
    T.lab(C, "quant label, anchor=east", { 0.42 * w, (y[2] + y[3]) / 2 }, "$" .. T.fixed(C, (fs - T.lamb) / 1000, 2) .. "\\,\\mathrm{GHz}$")
  end

  T.known.quantTwoPhoton = { "view;labels;height;width" }
  function T.cmd.quantTwoPhoton(q, m, C, args)
    local o, A = C.o, T.A
    local nm = 2 * O.c / T.f1s2s * 1e9
    if m.view == "doppler" then
      local X = T.plane(C, { x1 = -3, x2 = 3, y1 = 0, y2 = 1.1, w = T.num(m.width, 7), h = T.num(m.height, 3.4), x = "$2f-f_0$", y = T.say(C, "Signal", "signal"), xticks = false, yticks = false })
      X.plot("quant second curve", function(x) return 0.32 * exp(-x * x / 2) end)
      X.plot("quant curve", function(x) return 0.32 * exp(-x * x / 2) + 0.68 * 0.0025 / (x * x + 0.0025) end, nil, nil, 600)
      T.lab(C, "quant label, anchor=west", { X.px(0.25), X.py(0.8) }, T.say(C, "ein Photon aus jeder\\\\Richtung: scharf", "one photon from each\\\\direction: sharp"))
      T.lab(C, "quant label, anchor=west", { X.px(1.2), X.py(0.32) }, T.say(C, "beide aus derselben\\\\Richtung: Doppler-breit", "both from the same\\\\direction: Doppler broad"))
      return
    elseif m.view and m.view ~= "levels" then T.warn("view=" .. m.view .. " unbekannt (levels, doppler)") end
    local h, w = T.num(m.height, 4.4), T.num(m.width, 3)
    o:line("quant level", { 0, 0 }, { w, 0 }) o:line("quant level", { 0, h }, { w, h }) o:line("quant guide", { 0, h / 2 }, { w, h / 2 })
    T.lab(C, "quant level label, anchor=east", { -0.08, 0 }, "$1\\mathrm s$") T.lab(C, "quant level label, anchor=east", { -0.08, h }, "$2\\mathrm s$")
    T.lab(C, "quant level label, anchor=east", { -0.08, h / 2 }, T.say(C, "virtuell", "virtual"))
    o:line("quant arrow", { w / 2, 0 }, { w / 2, h / 2 }) o:line("quant arrow", { w / 2, h / 2 }, { w / 2, h })
    A.photon(C, { w / 2 - 2.0, h / 4 }, { w / 2 - 0.08, h / 4 }, nm) A.photon(C, { w / 2 + 2.0, 3 * h / 4 }, { w / 2 + 0.08, 3 * h / 4 }, nm)
    T.lab(C, "quant label, anchor=south west", { w / 2 + 0.3, 3 * h / 4 + 0.1 }, T.math(T.length(C, nm, 4)))
    T.lab(C, "quant label, anchor=south east", { w / 2 - 0.3, h / 4 + 0.1 }, T.math(T.length(C, nm, 4)))
    T.lab(C, "quant label, anchor=north", { w / 2, -0.25 }, "$f_{1\\mathrm s2\\mathrm s}=2\\,466\\,061\\,413\\,187\\,035\\,\\mathrm{Hz}$")
  end
end
