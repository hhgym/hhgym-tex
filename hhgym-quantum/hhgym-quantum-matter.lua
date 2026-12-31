-- hhgym-quantum-matter.lua -- Bibliothek matter: Elektronenbeugung, Bragg-Bedingung, Doppelspalt mit einzelnen Teilchen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local A, O = T.A, T.O
  local N = require("hhgym-cas-num")
  local max, min, exp, cos, sin, rad, deg, pi, abs, asin, tan, floor = math.max, math.min, math.exp, math.cos, math.sin, math.rad, math.deg, math.pi, math.abs, math.asin, math.tan, math.floor
  local function wave(q, m, name, default) return T.object(name ~= "" and name or "electron", m, default) end
  local function caption(C, s, ob, m)
    if m.voltage then return T.math("U=" .. T.sig(C, T.q(m.voltage, "V") >= 1000 and T.q(m.voltage, "V") / 1000 or T.q(m.voltage, "V"), 3) .. "\\,\\mathrm{" .. (T.q(m.voltage, "V") >= 1000 and "kV" or "V") .. "},\\;\\lambda=" .. T.meters(C, s.lambda, 3)) end
    return T.math("\\lambda=" .. T.meters(C, s.lambda, 3))
  end

  ----------------------------------------------------------------------
  -- Elektronenbeugungsroehre: Graphit mit zwei Netzebenenabstaenden
  ----------------------------------------------------------------------
  T.known.quantDiffractionTube = { O.keys .. ";view;length;spacings;labels;orders" }
  function T.cmd.quantDiffractionTube(q, m, C, args)
    local o = C.o
    local s, ob = wave(q, m, args[1], { voltage = "4 kV" })
    if not m.voltage and not m.energy and not m.wavelength and not m.speed and not m.momentum then m.voltage = "4 kV" end
    local Z = T.q(m.length, "cm", 13.5)
    local D = T.numbers(m.spacings or "213,123")                    -- pm
    local v = m.view or "both"
    if v ~= "both" and v ~= "tube" and v ~= "screen" then T.warn("view=" .. v .. " unbekannt (both, tube, screen)") v = "both" end
    local R = {}
    for i, d in ipairs(D) do
      for n = 1, T.int(m.orders, 1, 1, 4) do
        local z = n * s.lambda * 1e12 / (2 * d)
        if z < 0.5 then R[#R + 1] = { r = Z * tan(2 * asin(z)), d = d, n = n, i = i } end
      end
    end
    local Rs = 2.0                                                   -- Schirmradius in cm der Zeichnung
    local real = 5.0                                                 -- wirklicher Schirmradius in cm
    local k = Rs / real
    local x0 = 0
    if v ~= "screen" then
      o:poly("quant tube outline", { { -2.6, 0.45 }, { -0.2, 0.45 }, { 0.6, 0.7 }, { 3.2, Rs }, { 3.2, -Rs }, { 0.6, -0.7 }, { -0.2, -0.45 }, { -2.6, -0.45 } }, true)
      o:rect("quant block", -2.45, -0.18, -2.15, 0.18)
      T.lab(C, "quant label, anchor=north", { -2.3, -0.5 }, T.say(C, "Kathode", "cathode"))
      o:line("quant anode plate", { -1.2, 0.08 }, { -1.2, 0.38 }) o:line("quant anode plate", { -1.2, -0.08 }, { -1.2, -0.38 })
      T.lab(C, "quant label, anchor=north", { -1.1, -0.5 }, T.say(C, "Anode", "anode"))
      T.beam(C, { { -2.15, 0 }, { 0, 0 } }, "quant matter beam")
      o:line("quant foil", { 0, -0.32 }, { 0, 0.32 })
      T.lab(C, "quant label, anchor=south", { 0, 0.55 }, T.say(C, "Graphitfolie", "graphite foil"))
      T.beam(C, { { 0, 0 }, { 3.2, 0 } }, "quant matter beam")
      for _, r in ipairs(R) do if r.r < real then for sg = -1, 1, 2 do T.beam(C, { { 0, 0 }, { 3.2, sg * r.r * k } }, "quant matter beam, quant weak beam", false) end end end
      o:line("quant phosphor", { 3.2, -Rs }, { 3.2, Rs })
      T.lab(C, "quant label, anchor=north", { 2.9, -Rs - 0.05 }, T.say(C, "Leuchtschirm", "screen"))
      T.lab(C, "quant label, anchor=south", { -1.3, 1.25 }, caption(C, s, ob, m))
      x0 = 3.2 + 0.7 + Rs
    end
    if v ~= "tube" then
      local c = o:co { x0, 0 }
      o:track(x0 - Rs, -Rs) o:track(x0 + Rs, Rs)
      o:emit("\\draw[quant screen disc] " .. c .. (" circle[radius=%.3f];"):format(Rs))
      for _, r in ipairs(R) do
        if r.r < real then
          for j, w in ipairs { { 7, 0.18 }, { 4, 0.35 }, { 1.6, 0.8 } } do
            o:emit(("\\draw[quant ring, line width=%.2gpt, draw opacity=%.2g] %s circle[radius=%.4f];"):format(w[1], w[2] / r.n, c, r.r * k))
          end
        end
      end
      o:emit("\\fill[quant ring spot] " .. c .. " circle[radius=0.11];")
      for i, r in ipairs(R) do
        if r.r < real and r.n == 1 and i <= 2 then
          local a = i == 1 and 35 or -35
          local y = i == 1 and 0.55 or -0.55
          T.lab(C, "quant label, anchor=west", { x0 + Rs + 0.1, y }, T.math("r_" .. i .. "=" .. T.sig(C, r.r, 3) .. "\\,\\mathrm{cm}"))
          o:line("quant label line", { x0 + r.r * k * cos(rad(a)), r.r * k * sin(rad(a)) }, { x0 + Rs + 0.08, y })
        end
      end
      if v == "screen" then T.lab(C, "quant label, anchor=north", { x0, -Rs - 0.08 }, caption(C, s, ob, m)) end
    end
  end

  ----------------------------------------------------------------------
  -- Bragg-Bedingung
  ----------------------------------------------------------------------
  T.known.quantBragg = { O.keys .. ";spacing;order;angle;labels;planes;width;size" }
  function T.cmd.quantBragg(q, m, C, args)
    local o = C.o
    local s = wave(q, m, args[1], { voltage = "54 V" })
    local d, n = T.q(m.spacing, "pm", 213), T.int(m.order, 1, 1, 9)
    local z = n * s.lambda * 1e12 / (2 * d)
    if z >= 1 then T.warn("Bragg-Bedingung nicht erfuellbar: n*lambda > 2d") return end
    local th = asin(z)
    local a = m.angle and rad(T.num(m.angle, 30)) or max(rad(12), min(rad(65), th))   -- gezeichneter Winkel
    local W, dy, np = T.num(m.width, 6), T.num(m.size, 1.15), T.int(m.planes, 3, 2, 6)
    local step = dy
    for j = 0, np - 1 do
      o:line("quant plane", { -W / 2, -j * dy }, { W / 2, -j * dy })
      for i = -floor(W / 2 / step), floor(W / 2 / step) do o:node("quant lattice atom", { i * step, -j * dy }, "") end
    end
    local l = 2.6
    local function ray(y, len)
      T.beam(C, { { -len * cos(a), y + len * sin(a) }, { 0, y } }, "quant matter beam")
      T.beam(C, { { 0, y }, { len * cos(a), y + len * sin(a) } }, "quant matter beam")
    end
    ray(0, l) ray(-dy, l + dy * sin(a))
    -- Lote auf die Strahlen: Gangunterschied
    local p = dy * sin(a)
    for sg = -1, 1, 2 do
      local f = { sg * p * cos(a), -dy + p * sin(a) }
      o:line("quant guide", { 0, 0 }, f)
      o:line("quant path difference", { 0, -dy }, f)
    end
    o:emit(("\\draw[quant angle] (-0.95,0) arc[start angle=180, end angle=%.4g, radius=0.95];"):format(180 - deg(a)))
    T.lab(C, "quant label", { -1.3 * cos(a / 2), 1.3 * sin(a / 2) }, "$\\vartheta$")
    o:line("quant measure", { W / 2 + 0.25, 0 }, { W / 2 + 0.25, -dy })
    T.lab(C, "quant label, anchor=west", { W / 2 + 0.3, -dy / 2 }, "$d$")
    T.lab(C, "quant label, anchor=north", { 0, -(np - 1) * dy - 0.2 }, T.math("2d\\sin\\vartheta=" .. (n > 1 and n or "") .. "\\lambda,\\quad \\lambda=" .. T.meters(C, s.lambda, 3) .. ",\\; d=" .. T.sig(C, d, 3) .. "\\,\\mathrm{pm}\\;\\Rightarrow\\;\\vartheta=" .. T.fixed(C, deg(th), 1) .. "^\\circ"))
  end

  ----------------------------------------------------------------------
  -- Davisson und Germer: Richtungsverteilung am Nickelkristall
  ----------------------------------------------------------------------
  T.known.quantDavissonGermer = { O.keys .. ";spacing;labels;size" }
  function T.cmd.quantDavissonGermer(q, m, C, args)
    local o = C.o
    local s, ob = wave(q, m, args[1], { voltage = "54 V" })
    local d = T.q(m.spacing, "pm", 215)
    local z = s.lambda * 1e12 / d
    local th = z < 1 and asin(z) or nil                             -- Maximum: d sin(theta) = lambda
    local r = T.num(m.size, 3.2)
    -- Kristall unten, Strahl von oben; theta wird vom einfallenden Strahl aus gemessen
    o:rect("quant metal block", -1.1, -0.5, 1.1, 0)
    for i = -3, 3 do o:node("quant lattice atom", { 0.32 * i, -0.13 }, "") end
    T.lab(C, "quant label, anchor=north", { 0, -0.55 }, T.say(C, "Nickelkristall", "nickel crystal"))
    T.beam(C, { { 0, r + 0.6 }, { 0, 0.02 } }, "quant matter beam")
    T.lab(C, "quant label, anchor=south", { 0, r + 0.65 }, T.many(C, ob, 2))
    for t = 0, 90, 15 do
      local f = T.fan({ 0, 0 }, 90 - t)
      o:line("quant grid", { 0, 0 }, f(r, 0))
      if t > 0 then o:node("quant tick label", f(r + 0.25, 0), T.math(t .. "^\\circ")) end
    end
    o:emit(("\\draw[quant grid] (0,%.3f) arc[start angle=90, end angle=0, radius=%.3f];"):format(r, r))
    local L = {}
    for i = 0, 180 do
      local t = i / 2
      local y = 0.62 * exp(-(t / 24) ^ 2) + 0.05 * cos(rad(t))
      if th then y = y + 0.55 * exp(-((t - deg(th)) / 7) ^ 2) end
      L[#L + 1] = T.fan({ 0, 0 }, 90 - t)(r * y, 0)
    end
    L[#L + 1] = { 0, 0 }
    o:poly("quant density", L, true)
    if th then
      local f = T.fan({ 0, 0 }, 90 - deg(th))
      o:line("quant guide", { 0, 0 }, f(r, 0))
      T.detector(C, f(r + 0.5, 0), 90 - deg(th), T.math("\\vartheta=" .. T.fixed(C, deg(th), 1) .. "^\\circ"))
    else T.lab(C, "quant label, anchor=west", { 1, r + 0.4 }, T.say(C, "$\\lambda>d$: kein Maximum", "$\\lambda>d$: no maximum")) end
    T.lab(C, "quant label, anchor=south east", { -0.4, 0.4 }, caption(C, s, ob, m))
  end

  ----------------------------------------------------------------------
  -- Doppelspalt mit einzelnen Teilchen
  ----------------------------------------------------------------------
  T.known.quantDoubleSlit = { O.keys .. ";view;hits;slits;path;distance;slit;screen;seed;size;width;height;labels;curve;bins;columns" }
  function T.cmd.quantDoubleSlit(q, m, C, args)
    local o = C.o
    if not (m.wavelength or m.energy or m.voltage or m.speed or m.momentum or m.frequency or m.temperature) then
      m.wavelength = (args[1] == "" or args[1] == "photon") and "600 nm" or nil
      if not m.wavelength then m.voltage = args[1] == "electron" and "50 kV" or nil if not m.voltage then m.speed = "200 m/s" end end
    end
    local s, ob = wave(q, m, args[1] ~= "" and args[1] or "photon")
    local ph = ob.m == 0
    local g = T.q(m.distance, "um", ph and 200 or 0.2) * 1e-6       -- Spaltabstand
    local b = T.q(m.slit, "um", g * 1e6 / 4) * 1e-6
    local Z = T.q(m.screen, "m", 1)
    local fr = s.lambda * Z / g                                     -- Streifenabstand auf dem Schirm
    local path, one = T.flag(m.path), m.slits == "1"
    local X = 4.6 * fr                                              -- gezeigte halbe Breite
    local function single(x) local u = pi * b * x / (s.lambda * Z) return abs(u) < 1e-9 and 1 or (sin(u) / u) ^ 2 end
    local function I(x) return single(x) * ((path or one) and 0.5 or cos(pi * x / fr) ^ 2) end
    local v = m.view or "setup"
    if v ~= "setup" and v ~= "screen" and v ~= "histogram" then T.warn("view=" .. v .. " unbekannt (setup, screen, histogram)") v = "setup" end
    local H = T.numbers(m.hits or (v == "setup" and "300" or "20,200,2000"))
    local function sample(n, seed)
      local r, L = N.rng(seed), {}
      while #L < n do
        local x = r.uniform(-X, X)
        if r.uniform() < I(x) then L[#L + 1] = { x, r.uniform() } end
      end
      return L
    end
    local seed = T.int(m.seed, 1, 0, 1e9)
    local w, h = T.num(m.width, 5), T.num(m.height, v == "histogram" and 2.2 or 1.3)
    local function text(n) return T.math(tostring(floor(n)) .. "\\," .. "\\text{" .. T.many(C, ob, n) .. "}") end
    if v == "setup" then
      -- von oben gesehen: Quelle, Blende, Schirm mit Treffern (schraeg angesetzt) und Verteilung
      local hh = T.num(m.size, 2.2)
      local x1, x2 = 2.4, 5.6
      T.source(C, { 0, 0 }, 0, T.say(C, "Quelle für einzelne\\\\", "source of single\\\\") .. T.many(C, ob, 2))
      local gap, sl = 0.42, 0.13
      if one then
        o:rect("quant screen", x1, sl / 2, x1 + 0.12, hh) o:rect("quant screen", x1, -hh, x1 + 0.12, -sl / 2)
      else
        o:rect("quant screen", x1, gap + sl / 2, x1 + 0.12, hh) o:rect("quant screen", x1, -hh, x1 + 0.12, -gap - sl / 2) o:rect("quant screen", x1, -gap + sl / 2, x1 + 0.12, gap - sl / 2)
      end
      T.lab(C, "quant label, anchor=north", { x1, -hh - 0.05 }, one and T.say(C, "Einzelspalt", "single slit") or T.say(C, "Doppelspalt", "double slit"))
      for i, sg in ipairs(one and { 0 } or { 1, -1 }) do
        o:line("quant guide", { 0.05, 0 }, { x1, sg * gap })
        o:emit(("\\begin{scope}\\clip (%.3f,%.3f) rectangle (%.3f,%.3f);"):format(x1 + 0.13, -hh, x2, hh))
        for k = 1, 9 do o:emit(("\\draw[quant wavefront] (%.3f,%.3f) circle[radius=%.3f];"):format(x1 + 0.06, sg * gap, 0.36 * k)) end
        o:emit("\\end{scope}")
        if path and not one then T.detector(C, { x1 + 0.35, sg * gap + sg * 0.3 }, sg * 90, nil, i == 1) end
      end
      if path and not one then T.lab(C, "quant label, anchor=south", { x1 + 0.5, hh + 0.02 }, T.say(C, "Weg wird gemessen", "path is measured")) end
      o:rect("quant screen", x2, -hh, x2 + 1.1, hh)
      local P = sample(H[1] or 300, seed)
      for _, p in ipairs(P) do p[1], p[2] = x2 + 0.06 + 0.98 * p[2], p[1] / X * hh end
      T.dots(C, "quant hit", P)
      T.lab(C, "quant label, anchor=north", { x2 + 0.55, -hh - 0.05 }, text(H[1] or 300))
      if m.curve ~= "false" then
        local L = { { x2 + 1.3, -hh } }
        for i = 0, 240 do local y = -1 + i / 120 L[#L + 1] = { x2 + 1.3 + 1.5 * I(y * X), y * hh } end
        L[#L + 1] = { x2 + 1.3, hh }
        o:poly("quant density", L, true)
        T.lab(C, "quant label, anchor=north", { x2 + 2.0, -hh - 0.05 }, "$|\\psi|^2$")
      end
      return
    end
    local cols = T.int(m.columns, 1, 1, 6)
    for k, n in ipairs(H) do
      local x0, y0 = ((k - 1) % cols) * (w + 0.8), -((k - 1) // cols) * (h + 0.65)
      local P = sample(n, seed)
      if v == "screen" then
        o:rect("quant screen", x0, y0, x0 + w, y0 + h)
        for _, p in ipairs(P) do p[1], p[2] = x0 + w * (0.5 + p[1] / X / 2.02), y0 + 0.05 + (h - 0.1) * p[2] end
        T.dots(C, "quant hit" .. (n > 600 and ", quant fine hit" or ""), P)
      else
        local nb = T.int(m.bins, 45, 5, 120)
        local c, top = {}, 0
        for i = 1, nb do c[i] = 0 end
        for _, p in ipairs(P) do local i = min(nb, 1 + floor((p[1] + X) / (2 * X) * nb)) c[i] = c[i] + 1 end
        local norm = 0
        for i = 1, nb do norm = norm + I(-X + (i - 0.5) * 2 * X / nb) top = max(top, c[i]) end
        top = max(top, n / norm * 1.02 * ((path or one) and 0.5 or 1))
        for i = 1, nb do if c[i] > 0 then T.bar(C, x0 + (i - 1) * w / nb, y0, w / nb, 0.95 * h * c[i] / top) end end
        if m.curve ~= "false" then
          local L = {}
          for i = 0, 240 do local x = -1 + i / 120 L[#L + 1] = { x0 + w * (x + 1) / 2, y0 + 0.95 * h * n / norm * I(x * X) / top } end
          o:poly("quant curve, quant series 2", L)
        end
        o:line("quant axis", { x0, y0 }, { x0 + w, y0 })
      end
      T.lab(C, "quant label, anchor=north", { x0 + w / 2, y0 - 0.03 }, text(n))
    end
  end

  -- Streifenabstand am Doppelspalt: \quantSteps[quantity=fringes]{electron, voltage=50 kV}{0.2 um, 1 m}
  function T.stepkinds.fringes(C, spec, what, p)
    local name, m = T.readsubject(spec)
    local s = T.object(name, m)
    local L = T.list(what)
    local g, Z = T.q(L[1], "um", 200) * 1e-6, T.q(L[2], "m", 1)
    return { { "\\lambda", T.meters(C, s.lambda, p) }, { "a", "\\dfrac{\\lambda\\cdot\\ell}{d}=\\dfrac{" .. T.meters(C, s.lambda, 4) .. "\\cdot" .. T.meters(C, Z, 3) .. "}{" .. T.meters(C, g, 3) .. "}", T.meters(C, s.lambda * Z / g, p) } }
  end
  -- Beugungsroehre: Ringradius; what = Netzebenenabstand in pm
  function T.stepkinds.rings(C, spec, what, p)
    local name, m = T.readsubject(spec)
    local s = T.object(name, m)
    local d = tonumber(what) or 213
    local th = asin(s.lambda * 1e12 / 2 / d)
    return { { "\\lambda", T.meters(C, s.lambda, p) }, { "\\sin\\vartheta", "\\dfrac{\\lambda}{2d}", T.sig(C, sin(th), p) }, { "\\vartheta", T.fixed(C, deg(th), 2) .. "^\\circ" },
      { "r", "\\ell\\cdot\\tan 2\\vartheta=13{,}5\\,\\mathrm{cm}\\cdot\\tan" .. T.fixed(C, 2 * deg(th), 2) .. "^\\circ", T.sig(C, 13.5 * tan(2 * th), max(2, p - 1)) .. "\\,\\mathrm{cm}" } }
  end
end
