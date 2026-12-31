-- hhgym-quantum-photons.lua -- Bibliothek photons: Photoeffekt, Photozelle, h aus Leuchtdioden, Compton-Effekt
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local A, O, K = T.A, T.O, T.K
  local max, min, exp, cos, sin, rad, pi, abs = math.max, math.min, math.exp, math.cos, math.sin, math.rad, math.pi, math.abs
  -- Austrittsarbeiten in eV (gerundete Handbuchwerte fuer blanke Metalle; Literaturwerte streuen um einige Zehntel)
  T.work = { Cs = 2.14, Rb = 2.26, K = 2.29, Na = 2.36, Ba = 2.7, Ca = 2.87, Li = 2.9, Mg = 3.66, Al = 4.2, Ag = 4.3, Zn = 4.3, W = 4.5, Cu = 4.65, Fe = 4.7, Au = 5.1, Pt = 5.7 }
  function T.workfunction(name, m)
    local W = T.q(m.work, "eV") or T.work[name]
    if not W then T.warn("Austrittsarbeit von '" .. name .. "' unbekannt, bitte work angeben") W = 4.3 end
    return W
  end
  local function photon(m, default)
    local s = T.O.state(O.list.photon, m)
    if not s then s = O.state(O.list.photon, { wavelength = default }) end
    return s, s.lambda * 1e9, s.E / O.e
  end
  local keys = "wavelength;energy;frequency;work;labels;width;height;digits"

  local view = {}
  T.known.quantPhotoeffect = { keys .. ";view;grid;points;charge;glass;number;to" }
  function T.cmd.quantPhotoeffect(q, m, C, args)
    local v = m.view or "line"
    if not view[v] then T.warn("view=" .. v .. " unbekannt (line, energy, surface, hallwachs)") v = "line" end
    view[v](C, m, T.list(args[1] ~= "" and args[1] or v == "hallwachs" and "Zn" or "Na"))
  end
  -- Einstein-Gerade: Energie der Elektronen ueber der Frequenz
  function view.line(C, m, L)
    local W, top = {}, 0
    for i, s in ipairs(L) do W[i] = T.workfunction(s, m) top = max(top, W[i]) end
    local s, nm, ph = photon(m, "300")
    local f = O.e / O.h * 1e-14                                      -- 10^14 Hz je eV
    local x2 = T.num(m.to, max(12, math.ceil((top + 1.5) * f)))
    local y2 = max(1.5, x2 / f - min(table.unpack(W)))
    local X = T.plane(C, { x1 = 0, x2 = x2, y1 = -top - 0.4, y2 = y2, w = T.num(m.width, 7), h = T.num(m.height, 5.5), grid = T.flag(m.grid),
      x = "$f$ " .. T.say(C, "in", "in") .. " $10^{14}\\,\\mathrm{Hz}$", y = "$E_\\mathrm{kin}$ in eV" })
    local left, right = {}, {}
    for i, w in ipairs(W) do
      local st = T.series(i)
      C.o:poly("quant second curve, " .. st, { { X.px(0), X.py(-w) }, { X.px(w * f), X.py(0) } })
      C.o:poly("quant curve, " .. st, { { X.px(w * f), X.py(0) }, { X.px(x2), X.py(x2 / f - w) } })
      left[i], right[i] = { y = X.py(-w), text = "$-W_\\mathrm{" .. L[i] .. "}$" }, { y = X.py(x2 / f - w), text = L[i] }
      for _, p in ipairs(T.numbers(m.points or "")) do
        local g = O.hc / p
        if g > w then C.o:node("quant point", { X.px(g * f), X.py(g - w) }, "") end
      end
    end
    T.side(C, X.w, right)
    T.side(C, -0.55, left, "left")
  end
  -- Energieschema: Metall, Vakuumniveau, Photon
  function view.energy(C, m, L)
    local o, w = C.o, T.workfunction(L[1], m)
    local s, nm, E = photon(m, "300")
    local h = T.num(m.height, 4.5)
    local u = h / max(E, w) / 1.25
    local W, base = T.num(m.width, 6), 1
    o:rect("quant sea", 0, 0, 0.5 * W, base)
    o:poly("quant potential", { { 0, 0 }, { 0.5 * W, 0 }, { 0.5 * W, base + w * u }, { W, base + w * u } })
    T.lab(C, "quant label", { 0.25 * W, 0.45 }, T.say(C, "Elektronen im Metall", "electrons in the metal"))
    o:line("quant guide", { 0.5 * W, base }, { W, base })
    local x = 0.33 * W
    o:line("quant arrow", { x, base }, { x, base + E * u })
    A.electron(C, { x, base }, "")
    local far = { x - 1.7, base + 0.5 * E * u }
    A.photon(C, far, { x - 0.07, base + 0.5 * E * u }, nm)
    T.lab(C, "quant label, anchor=south west", { far[1] - 0.2, far[2] + 0.1 }, T.math("hf=" .. T.electronvolt(C, E, 3)))
    local x1 = 0.72 * W
    o:line("quant measure", { x1, base }, { x1, base + w * u })
    T.lab(C, "quant label, anchor=west", { x1, base + 0.5 * w * u }, T.math("W=" .. T.electronvolt(C, w, 3)))
    if E > w then
      o:line("quant guide", { x, base + E * u }, { W, base + E * u })
      o:line("quant measure", { x1, base + w * u }, { x1, base + E * u })
      T.lab(C, "quant label, anchor=west", { x1, base + 0.5 * (w + E) * u }, T.math("E_\\mathrm{kin}=" .. T.electronvolt(C, E - w, 3)))
    end
  end
  function view.surface(C, m, L)
    local o, w = C.o, T.workfunction(L[1], m)
    local s, nm, E = photon(m, "300")
    local W = T.num(m.width, 5)
    o:rect("quant metal", 0, -0.7, W, 0)
    T.lab(C, "quant label", { W - 0.5, -0.38 }, L[1])
    local n = T.int(m.number, 3, 1, 9)
    for i = 1, n do
      local x = W * (i - 0.4) / (n + 0.6)
      A.photon(C, { x - 0.8, 1.9 }, { x, 0.06 }, nm)
      if E > w then
        local l = 0.55 + 0.4 * (E - w)
        A.electron(C, { x + 0.1, 0.12 }, "")
        o:line("quant arrow, draw=atomelectron", { x + 0.13, 0.17 }, { x + 0.13 + l * 0.35, 0.17 + l })
      else A.electron(C, { x + 0.05, -0.2 }, "") end
    end
    T.lab(C, "quant label, anchor=south west", { -0.3, 1.95 }, T.math("\\lambda=" .. T.length(C, nm, 3) .. ",\\; hf=" .. T.electronvolt(C, E, 3)))
    T.lab(C, "quant label, anchor=north west", { 0, -0.75 }, E > w and T.math("E_\\mathrm{kin}=hf-W=" .. T.electronvolt(C, E - w, 3)) or T.math("hf<W=" .. T.electronvolt(C, w, 3)))
  end
  -- Versuch von Hallwachs mit einem Elektroskop
  function view.hallwachs(C, m, L)
    local o, w = C.o, T.workfunction(L[1], m)
    local s, nm, E = photon(m, "254")
    local ch = m.charge or "-"
    local glass = T.flag(m.glass)
    local works = E > w and ch == "-" and not (glass and nm < 330)
    o:rect("quant metal", -0.75, 2.6, 0.75, 2.75)
    o:line("quant rod", { 0, 0.55 }, { 0, 2.6 })
    o:emit("\\draw[quant electroscope] (0,1.05) circle[radius=0.95];")
    o:line("quant wire", { -0.45, -0.25 }, { 0.45, -0.25 }) o:line("quant wire", { 0, -0.25 }, { 0, 0.1 })
    local a = works and 14 or 38
    local f = T.fan({ 0, 1.05 }, 90 - a)
    if works then local g = T.fan({ 0, 1.05 }, 90 - 38) o:line("quant needle, quant covered needle", g(-0.62, 0), g(0.62, 0)) end
    o:line("quant needle", f(-0.62, 0), f(0.62, 0))
    for i = -2, 2 do T.lab(C, "quant label", { 0.3 * i, 2.47 }, ch == "-" and "$-$" or "$+$") end
    T.lab(C, "quant label, anchor=west", { 0.8, 2.66 }, L[1])
    T.source(C, { -2.2, 4.1 }, -30, nil)
    T.lab(C, "quant label, anchor=south west", { -2.3, 4.4 }, T.math("\\lambda=" .. T.length(C, nm, 3)))
    for i = -1, 1 do
      local p, r = { -2.1 + 0.12 * i, 4.0 + 0.2 * i }, { 0.33 * i, 2.8 }
      if glass and nm < 330 then r = { -1.2 + 0.2 * i, 3.42 + 0.17 * i } end
      A.photon(C, p, r, nm)
    end
    if glass then local g = T.fan({ -1.1, 3.45 }, -33) o:poly("quant glass", { g(-0.06, 0.6), g(0.06, 0.6), g(0.06, -0.6), g(-0.06, -0.6) }, true) T.lab(C, "quant label, anchor=west", g(0.1, 0.62), T.say(C, "Glas", "glass")) end
    if works then
      for i = 0, 1 do A.electron(C, { 0.35 + 0.3 * i, 2.95 }, "") o:line("quant arrow, draw=atomelectron", { 0.38 + 0.3 * i, 3.0 }, { 0.75 + 0.35 * i, 3.65 }) end
    end
    T.lab(C, "quant label, anchor=north", { 0, -0.3 }, works and T.say(C, "der Ausschlag geht zurück", "the deflection decreases") or T.say(C, "der Ausschlag bleibt", "the deflection remains"))
  end

  ----------------------------------------------------------------------
  -- Photozelle: Schaltung und Kennlinien
  ----------------------------------------------------------------------
  T.known.quantPhotocell = { keys .. ";view;grid;wavelengths;intensities;voltage" }
  function T.cmd.quantPhotocell(q, m, C, args)
    local o = C.o
    local name = args[1] ~= "" and args[1] or "Cs"
    local W = T.workfunction(name, m)
    local s, nm, E = photon(m, "436")
    if m.view and m.view ~= "circuit" and m.view ~= "curve" then T.warn("view=" .. m.view .. " unbekannt (circuit, curve)") end
    if m.view == "curve" then
      local L = {}
      if m.wavelengths then for _, x in ipairs(T.numbers(m.wavelengths)) do L[#L + 1] = { nm = x, I = 1 } end
      else for _, x in ipairs(T.numbers(m.intensities or "1")) do L[#L + 1] = { nm = nm, I = x } end end
      local U0, top = 0, 0
      for _, l in ipairs(L) do l.U = max(0, O.hc / l.nm - W) U0, top = max(U0, l.U), max(top, l.I) end
      local x1 = -math.ceil((U0 + 0.3) * 2) / 2
      local X = T.plane(C, { x1 = x1, x2 = 2.5, y1 = 0, y2 = 1.15 * top, w = T.num(m.width, 7), h = T.num(m.height, 4), x = "$U$ in V", y = "$I$", yticks = false, grid = T.flag(m.grid) })
      o:line("quant axis", { X.px(0), 0 }, { X.px(0), X.h })
      local G = {}
      for i, l in ipairs(L) do
        if l.U > 0 then
          X.plot("quant curve, " .. T.series(i), function(u) local z = u + l.U return z <= 0 and 0 or l.I * (1 - exp(-(z / 0.8) ^ 1.6)) end, x1, 2.5, 240)
          if not m.wavelengths and #L > 1 then T.lab(C, "quant label, anchor=south east", { X.px(2.5), X.py(l.I) }, T.math(T.dec(C, ("%g"):format(l.I)) .. "\\,\\Phi_0")) end
          G[#G + 1] = { "quant curve, " .. T.series(i), T.math(T.length(C, l.nm, 3)) }
          if m.wavelengths or i == 1 then
            o:line("quant tick", { X.px(-l.U), 0.1 }, { X.px(-l.U), -0.1 })
            T.lab(C, "quant label, anchor=south east", { X.px(-l.U) + 0.1, 0.1 + 0.33 * ((i - 1) % 3) }, T.math("-" .. T.fixed(C, l.U, 2) .. "\\,\\mathrm V"))
          end
        end
      end
      if m.wavelengths then T.legend(C, X.w - 1.9, 0.32 + 0.38 * #G, G) end
      return
    end
    -- Schaltung: Roehre oben, Spannungsmesser, regelbare Quelle, Strommesser
    local U = T.q(m.voltage, "V", 0)
    o:rect("quant tube", 0, 2.2, 3.4, 4.0)
    o:emit("\\draw[quant cathode] (0.75,2.5) arc[start angle=240, end angle=120, radius=0.69];")
    o:line("quant anode", { 2.7, 2.6 }, { 2.7, 3.6 })
    T.lab(C, "quant label, anchor=north", { 0.75, 2.52 }, name)
    o:track(-1.2, 0)
    A.photon(C, { 2.3, 4.7 }, { 0.62, 3.2 }, nm)
    T.lab(C, "quant label, anchor=west", { 2.4, 4.7 }, T.math("\\lambda=" .. T.length(C, nm, 3)))
    local e = E - W
    if e > 0 then
      A.electron(C, { 0.75, 3.1 }, "")
      local far = U <= e
      o:line("quant arrow, draw=atomelectron", { 0.82, 3.1 }, { far and 2.6 or 0.82 + 1.8 * e / U * 0.8, 3.1 })
    end
    o:poly("quant wire", { { 0.4, 3.1 }, { -0.8, 3.1 }, { -0.8, 0 }, { 4.2, 0 }, { 4.2, 3.1 }, { 2.7, 3.1 } })
    o:poly("quant wire", { { -0.8, 1.2 }, { 4.2, 1.2 } })
    o:node("quant meter", { 1.7, 1.2 }, "V")
    o:node("quant meter", { 4.2, 2.1 }, "A")
    o:rect("quant gapfill", 1.45, -0.2, 1.95, 0.2)
    o:line("quant wire", { 1.45, -0.32 }, { 1.45, 0.32 })
    o:line("quant wire, line width=1.6pt", { 1.95, -0.18 }, { 1.95, 0.18 })
    T.lab(C, "quant label", { 1.2, 0.27 }, "$+$") T.lab(C, "quant label", { 2.2, 0.27 }, "$-$")
    T.lab(C, "quant label, anchor=north", { 1.7, -0.4 }, m.voltage and T.math("U=" .. T.sig(C, U, 3) .. "\\,\\mathrm V") or T.say(C, "Gegenspannung $U$", "stopping voltage $U$"))
  end

  ----------------------------------------------------------------------
  -- Leuchtdioden: Bestimmung von h
  ----------------------------------------------------------------------
  T.known.quantLED = { "view;width;height;labels;grid;fit;digits;resistance" }
  function T.cmd.quantLED(q, m, C, args)
    local o = C.o
    if m.view == "circuit" then
      o:poly("quant wire", { { 0, 0 }, { 0, 2.4 }, { 5, 2.4 }, { 5, 0 }, { 0, 0 } })
      o:rect("quant gapfill", -0.3, 1.0, 0.3, 1.4)
      o:line("quant wire", { -0.32, 1.4 }, { 0.32, 1.4 }) o:line("quant wire, line width=1.6pt", { -0.18, 1.0 }, { 0.18, 1.0 })
      T.lab(C, "quant label, anchor=east", { -0.35, 1.45 }, "$+$")
      o:rect("quant resistor", 1.1, 2.25, 2.1, 2.55)
      T.lab(C, "quant label, anchor=south", { 1.6, 2.6 }, m.resistance and T.K.stripbraces(m.resistance) or "$R$")
      o:rect("quant gapfill", 3.3, 2.1, 3.8, 2.7)
      o:poly("quant diode", { { 3.3, 2.68 }, { 3.3, 2.12 }, { 3.8, 2.4 } }, true)
      o:line("quant wire, line width=1.4pt", { 3.8, 2.12 }, { 3.8, 2.68 })
      local nm = T.numbers(args[1] or "")[1] or 630
      for i = 0, 1 do A.photon(C, { 3.5 + 0.25 * i, 2.8 }, { 3.9 + 0.3 * i, 3.5 }, nm) end
      o:poly("quant wire", { { 2.8, 2.4 }, { 2.8, 1.4 }, { 4.3, 1.4 }, { 4.3, 2.4 } })
      o:node("quant meter", { 3.55, 1.4 }, "V") o:node("quant meter", { 5, 1.2 }, "A")
      return
    end
    -- Messwerte lambda/U; Vorgabe: Beispielwerte
    local P, xs, ys = {}, {}, {}
    for i, s in ipairs(T.list(args[1] ~= "" and args[1] or "640/1.91,590/2.13,525/2.33,470/2.66,405/3.05")) do
      local a, b = s:match("^%s*([%d%.]+)%s*/%s*([%d%.]+)%s*$")
      if a then P[#P + 1] = { nm = tonumber(a), U = tonumber(b), f = O.c / tonumber(a) * 1e-5 } xs[#xs + 1], ys[#ys + 1] = P[#P].f, P[#P].U
      else T.warn("Messwert '" .. s .. "' nicht lesbar, erwartet Wellenlaenge/Spannung, etwa 640/1.91") end
    end
    if #P < 2 then T.warn("\\quantLED braucht mindestens zwei Messwerte") return end
    local n, sx, sy, sxx, sxy = #P, 0, 0, 0, 0
    for i = 1, n do sx, sy, sxx, sxy = sx + xs[i], sy + ys[i], sxx + xs[i] ^ 2, sxy + xs[i] * ys[i] end
    local a = (n * sxy - sx * sy) / (n * sxx - sx * sx)
    local b = (sy - a * sx) / n
    if m.fit == "origin" then a, b = sxy / sxx, 0 end
    local x2, y2 = max(table.unpack(xs)) * 1.12, max(table.unpack(ys)) * 1.15
    local X = T.plane(C, { x1 = 0, x2 = x2, y1 = 0, y2 = y2, w = T.num(m.width, 7), h = T.num(m.height, 4.8), grid = T.flag(m.grid), x = "$f$ in $10^{14}\\,\\mathrm{Hz}$", y = "$e\\cdot U$ in eV" })
    if m.fit ~= "none" then
      local x0 = max(0, -b / a)
      o:line("quant curve", { X.px(x0), X.py(a * x0 + b) }, { X.px(x2), X.py(min(y2 * 1.05, a * x2 + b)) })
      T.lab(C, "quant label, anchor=north west", { X.px(0.42 * x2), X.py(0.32 * y2) }, T.math("h=" .. T.sig(C, a * 1e-14 * O.e, T.int(m.digits, 3, 2, 6)) .. "\\,\\mathrm{Js}"))
    end
    for _, p in ipairs(P) do
      local _, col = A.light(p.nm)
      o:node("quant measurement, fill=" .. col, { X.px(p.f), X.py(p.U) }, "")
    end
  end

  ----------------------------------------------------------------------
  -- Compton-Effekt: Spektren unter mehreren Winkeln
  ----------------------------------------------------------------------
  T.comptonlength = O.h / (O.me * O.c) * 1e12                       -- pm
  T.known.quantCompton = { "wavelength;energy;view;width;height;labels;resolution" }
  function T.cmd.quantCompton(q, m, C, args)
    local o = C.o
    local s = photon(m, "71.1 pm")
    local l0 = s.lambda * 1e12
    local L = T.numbers(args[1] ~= "" and args[1] or "0,45,90,135")
    local function shift(a) return T.comptonlength * (1 - cos(rad(a))) end
    if m.view == "setup" then
      local a = L[1] == 0 and L[2] or L[1] or 90
      T.source(C, { -2.6, 0 }, 0, T.say(C, "Röntgenröhre", "X-ray tube"))
      A.photon(C, { -2.5, 0 }, { -0.35, 0 }, l0 / 1000)
      o:rect("quant block", -0.3, -0.4, 0.3, 0.4)
      T.lab(C, "quant label, anchor=north", { 0, -0.45 }, T.say(C, "Graphit", "graphite"))
      o:line("quant guide", { 0.3, 0 }, { 3, 0 })
      local f = T.fan({ 0, 0 }, a)
      A.photon(C, f(0.5, 0), f(2.4, 0), (l0 + shift(a)) / 1000)
      T.detector(C, f(2.55, 0), a, T.say(C, "Detektor", "detector"))
      o:emit(("\\draw[quant angle] (1.3,0) arc[start angle=0, end angle=%.4g, radius=1.3];"):format(a))
      local g = T.fan({ 0, 0 }, a / 2)
      T.lab(C, "quant label", g(1.65, 0), T.math("\\vartheta=" .. T.degrees(C, a)))
      return
    elseif m.view and m.view ~= "spectrum" then T.warn("view=" .. m.view .. " unbekannt (spectrum, setup)") end
    local w, h = T.num(m.width, 7), T.num(m.height, 1.7)
    local x1, x2 = math.floor(l0 - 1.5), math.ceil(l0 + 2 * T.comptonlength + 1.2)
    local r = T.num(m.resolution, 0.35)
    local function px(x) return w * (x - x1) / (x2 - x1) end
    for i, a in ipairs(L) do
      local y0 = -(i - 1) * (h + 0.25)
      local d = shift(a)
      local pts = { { 0, y0 } }
      for k = 0, 240 do
        local x = x1 + (x2 - x1) * k / 240
        local z = exp(-((x - l0) / r) ^ 2 / 2) * (d < 0.05 and 1 or 0.62) + (d < 0.05 and 0 or exp(-((x - l0 - d) / r / 1.25) ^ 2 / 2) * 0.9)
        pts[#pts + 1] = { px(x), y0 + 0.82 * h * min(1, z) }
      end
      pts[#pts + 1] = { w, y0 }
      o:poly("quant area", pts, true) table.remove(pts, 1) pts[#pts] = nil o:poly("quant curve", pts)
      o:line("quant axis, quant axis arrow", { 0, y0 }, { w + 0.3, y0 })
      T.lab(C, "quant label, anchor=north west", { 0.05, y0 + h }, T.math("\\vartheta=" .. T.degrees(C, a)))
      if d > 0.05 then T.lab(C, "quant label, anchor=north east", { w, y0 + h }, T.math("\\Delta\\lambda=" .. T.sig(C, d, 3) .. "\\,\\mathrm{pm}")) end
      for x = math.ceil(x1), x2 do o:line("quant tick", { px(x), y0 }, { px(x), y0 - 0.07 }) end
    end
    local y0 = -(#L - 1) * (h + 0.25)
    for x = math.ceil(x1), x2 - 1 do o:node("quant tick label, anchor=north", { px(x), y0 - 0.1 }, T.math(tostring(x))) end
    o:node("quant axis label, anchor=north east", { w + 0.4, y0 - 0.4 }, "$\\lambda$ in pm")
    o:line("quant guide", { px(l0), y0 }, { px(l0), h })
  end

  local S = T.stepkinds
  -- Photoeffekt: Metall und Wellenlaenge in nm
  function S.photoeffect(C, spec, what, p)
    local W = T.workfunction(T.subject(spec), {})
    local nm = T.q(what, "nm", 300)
    local E = O.hc / nm
    local e = E - W
    local L = { { "E_\\mathrm{Ph}", "\\dfrac{h\\cdot c}{\\lambda}=\\dfrac{1239{,}8\\,\\mathrm{eV\\,nm}}{" .. T.length(C, nm, 4, "nm") .. "}", T.electronvolt(C, E, p) } }
    if e <= 0 then L[2] = { "E_\\mathrm{Ph}", "W=" .. T.electronvolt(C, W, 3), rel = "<" } return L end
    L[2] = { "E_\\mathrm{kin}", "E_\\mathrm{Ph}-W=" .. T.electronvolt(C, E, p) .. "-" .. T.electronvolt(C, W, 3), T.electronvolt(C, e, max(2, p - 1)) }
    L[3] = { "U_0", "\\dfrac{E_\\mathrm{kin}}{e}", T.sig(C, e, max(2, p - 1)) .. "\\,\\mathrm V" }
    L[4] = { "\\lambda_\\mathrm{max}", "\\dfrac{h\\cdot c}{W}", T.length(C, O.hc / W, 3) }
    return L
  end
  -- Compton-Effekt: Wellenlaenge und Winkel
  function S.compton(C, spec, what, p)
    local _, m = T.readsubject(spec)
    local s = photon(m, "71.1 pm")
    local a = tonumber(what) or 90
    local d = T.comptonlength * (1 - cos(rad(a)))
    local l = s.lambda * 1e12
    return { { "\\Delta\\lambda", "\\dfrac{h}{m_\\mathrm ec}(1-\\cos\\vartheta)=2{,}426\\,\\mathrm{pm}\\cdot(1-\\cos " .. T.sig(C, a, 3) .. "^\\circ)", T.sig(C, d, p) .. "\\,\\mathrm{pm}" },
      { "\\lambda'", "\\lambda+\\Delta\\lambda", T.sig(C, l + d, p) .. "\\,\\mathrm{pm}" },
      { "E_\\mathrm e", "\\dfrac{hc}{\\lambda}-\\dfrac{hc}{\\lambda'}", T.electronvolt(C, O.hc * 1000 * (1 / l - 1 / (l + d)), p) } }
  end
end
