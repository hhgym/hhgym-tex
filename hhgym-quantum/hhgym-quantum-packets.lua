-- hhgym-quantum-packets.lua -- Bibliothek packets: Wellenpakete, Unbestimmtheit am Spalt, Zeitentwicklung
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local S = require("hhgym-cas-schroedinger")
  local max, min, exp, cos, sin, sqrt, pi, rad, deg, abs, floor = math.max, math.min, math.exp, math.cos, math.sin, math.sqrt, math.pi, math.rad, math.deg, math.abs, math.floor

  -- Laengen in einer freien Einheit a, k in 1/a
  T.known.quantPacket = { "view;k;show;width;height;labels;waves;spacing;times;speed;grid" }
  function T.cmd.quantPacket(q, m, C, args)
    local o = C.o
    local s, k = T.num(args[1], 1), T.num(m.k, 6)
    if s <= 0 then T.warn("die Breite des Pakets muss positiv sein") s = 1 end
    local v = m.view or "both"
    local w, h = T.num(m.width, 5.5), T.num(m.height, 3)
    local function position(y0)
      local b = 4 * max(s, 1)
      local X = T.plane(C, { x1 = -b, x2 = b, y1 = -1.1, y2 = 1.1, w = w, h = h, x = "$x$", y = "$\\psi(x)$", yticks = false, grid = T.flag(m.grid) })
      if m.show ~= "wave" then X.fill("quant density", function(x) return exp(-x * x / (2 * s * s)) end) end
      if m.show ~= "density" then X.plot("quant wave", function(x) return exp(-x * x / (4 * s * s)) * cos(k * x) end, nil, nil, max(200, floor(b * k * 8))) end
      local yy = X.py(exp(-0.5))
      o:line("quant measure", { X.px(0), X.py(-0.95) }, { X.px(s), X.py(-0.95) })
      o:line("quant guide", { X.px(s), X.py(-0.95) }, { X.px(s), yy })
      T.lab(C, "quant label, anchor=west", { X.px(s) + 0.05, X.py(-0.93) }, T.math("\\Delta x=" .. T.sig(C, s, 3)))
    end
    local function momentum()
      local d = 1 / (2 * s)
      local x1, x2 = min(0, k - 4 * d), k + 4 * max(d, 0.5)
      local X = T.plane(C, { x1 = x1, x2 = x2, y1 = 0, y2 = 1.1, w = w, h = h, x = "$k=p/\\hbar$", y = "$|\\tilde\\psi(k)|^2$", yticks = false, grid = T.flag(m.grid) })
      X.fill("quant density", function(x) return exp(-(x - k) ^ 2 / (2 * d * d)) end, nil, nil, 300)
      local y = exp(-0.5)
      o:line("quant measure", { X.px(k), X.py(y) }, { X.px(k + d), X.py(y) })
      T.lab(C, "quant label, anchor=west", { X.px(k + d) + 0.08, X.py(y) + 0.1 }, T.math("\\Delta k=" .. T.sig(C, d, 3)))
    end
    if v == "position" then position() elseif v == "momentum" then momentum()
    elseif v == "both" then
      position()
      o:emit("\\begin{scope}[shift={(" .. ("%.3f"):format(w + 1.6) .. ",0)}]") momentum() o:emit("\\end{scope}")
      o:track(2 * w + 1.9, 0)
    elseif v == "waves" then
      -- Ueberlagerung ebener Wellen
      local n = T.int(m.waves, 5, 2, 15)
      local dk = T.num(m.spacing, 1 / s / 2)
      local b = min(4 * max(s, 1), pi / dk)
      local g, tot = {}, 0
      for i = 1, n do local c = k + (i - (n + 1) / 2) * dk g[i] = { k = c, a = exp(-((c - k) * s) ^ 2) } tot = tot + g[i].a end
      local dy = 0.62
      for i, z in ipairs(g) do
        local y0 = (n - i) * dy
        local L = {}
        for j = 0, 260 do local x = -b + 2 * b * j / 260 L[#L + 1] = { w * j / 260, y0 + 0.25 * z.a * cos(z.k * x) } end
        o:poly("quant curve, quant partial wave", L)
        T.lab(C, "quant label, anchor=east", { -0.1, y0 }, T.math("k=" .. T.sig(C, z.k, 3)))
      end
      local y0 = -1.3
      local L, E1, E2 = {}, {}, {}
      for j = 0, 400 do
        local x, r, c, d = -b + 2 * b * j / 400, 0, 0, 0
        for _, z in ipairs(g) do r, c, d = r + z.a * cos(z.k * x), c + z.a * cos((z.k - k) * x), d + z.a * sin((z.k - k) * x) end
        L[#L + 1] = { w * j / 400, y0 + 0.8 * r / tot }
        local e = sqrt(c * c + d * d) / tot
        E1[#E1 + 1], E2[#E2 + 1] = { w * j / 400, y0 + 0.8 * e }, { w * j / 400, y0 - 0.8 * e }
      end
      o:line("quant axis", { 0, -0.36 }, { w, -0.36 })
      o:poly("quant guide", E1) o:poly("quant guide", E2) o:poly("quant wave", L)
      T.lab(C, "quant label, anchor=east", { -0.1, y0 }, T.say(C, "Summe", "sum"))
    elseif v == "spreading" then
      -- hbar/m = 1: sigma(t) = sigma sqrt(1 + (t/(2 sigma^2))^2)
      local t = T.numbers(m.times or "0,2,4")
      local c = T.num(m.speed, 3)
      local st, x1, x2 = {}, 0, 0
      for i, u in ipairs(t) do st[i] = s * sqrt(1 + (u / 2 / s ^ 2) ^ 2) x1, x2 = min(x1, c * u - 3 * st[i]), max(x2, c * u + 3 * st[i]) end
      local X = T.plane(C, { x1 = x1, x2 = x2, y1 = 0, y2 = 1.15, w = T.num(m.width, 9), h = h, x = "$x$", y = "$|\\psi|^2$", yticks = false })
      for i, u in ipairs(t) do
        X.fill("quant density", function(x) return s / st[i] * exp(-(x - c * u) ^ 2 / 2 / st[i] ^ 2) end, nil, nil, 300)
        T.lab(C, "quant label, anchor=south", { X.px(c * u), X.py(s / st[i]) }, T.math("t=" .. T.sig(C, u, 2)))
      end
    else T.warn("view=" .. v .. " unbekannt (both, position, momentum, waves, spreading)") end
  end

  -- Unbestimmtheit am Einzelspalt
  T.known.quantUncertainty = { T.O.keys .. ";slit;labels;height" }
  function T.cmd.quantUncertainty(q, m, C, args)
    local o = C.o
    local name = args[1] ~= "" and args[1] or "electron"
    local s, ob = T.object(name, m, name == "photon" and { wavelength = "600 nm" } or { voltage = "100 V" })
    local b = T.q(m.slit, "nm", name == "photon" and 2000 or 1) * 1e-9
    local z = s.lambda / b
    if z >= 1 then T.warn("\\quantUncertainty: der Spalt ist schmaler als die Wellenlaenge, es gibt kein Minimum") z = 0.99 end
    local a = max(rad(6), min(rad(40), math.asin(z)))               -- gezeichneter Winkel
    local H, l = T.num(m.height, 2.6), 4.2
    local g = max(0.2, min(1.1, 0.13 / math.tan(a) ))
    T.beam(C, { { -2, 0 }, { 0, 0 } }, ob.m > 0 and "quant matter colour" or nil)
    for i = 1, 6 do o:line("quant wave plane", { -2 + 0.3 * i, -0.8 }, { -2 + 0.3 * i, 0.8 }) end
    o:rect("quant screen", 0, g / 2, 0.12, H) o:rect("quant screen", 0, -H, 0.12, -g / 2)
    o:line("quant measure", { -0.14, -g / 2 }, { -0.14, g / 2 })
    T.lab(C, "quant label, anchor=south east", { -0.12, g / 2 + 0.02 }, "$\\Delta x$")
    local x = l + 0.1
    o:line("quant wire", { x, -H }, { x, H })
    local u0 = math.tan(a) * l
    local L = { { x, -H } }
    for i = 0, 300 do
      local y = -H + 2 * H * i / 300
      local u = pi * y / u0
      L[#L + 1] = { x + 1.5 * (abs(u) < 1e-9 and 1 or (sin(u) / u) ^ 2), y }
    end
    L[#L + 1] = { x, H }
    o:poly("quant density", L, true)
    o:line("quant guide", { 0.1, 0 }, { x, 0 }) o:line("quant guide", { 0.1, 0 }, { x, min(H, u0) })
    -- Impulsdreieck
    local px = 2.6
    local py = px * math.tan(a)
    o:line("quant arrow", { 0.1, 0 }, { 0.1 + px, 0 }) o:line("quant arrow", { 0.1 + px, 0 }, { 0.1 + px, py }) o:line("quant arrow, quant sum arrow", { 0.1, 0 }, { 0.1 + px, py })
    T.lab(C, "quant label, anchor=north", { 1.5, -0.05 }, "$p$") T.lab(C, "quant label, anchor=west", { 2.75, py / 2 }, "$\\Delta p$")
    T.lab(C, "quant label, anchor=north west", { -2, -H - 0.1 }, "$\\Delta x=" .. T.meters(C, b, 3) .. ",\\quad\\sin\\alpha=\\lambda/\\Delta x=" .. T.sig(C, z, 3) .. ",\\quad\\Delta p=p\\sin\\alpha=" .. T.si(C, s.p * z, "kg\\,m/s", 3) .. "$\\\\$\\Delta x\\cdot\\Delta p=h$")
  end

  -- Zeitentwicklung: hbar = 1, 2m = 1; Paket mit Impuls k, Energie k^2
  T.known.quantEvolution = { "times;time;k;sigma;start;potential height;thickness;frequency;width;height;labels;columns;potential;show" }
  local kinds = { free = true, barrier = true, step = true, harmonic = true, well = true, ["double barrier"] = true, term = true }
  function T.cmd.quantEvolution(q, m, C, args)
    local o = C.o
    local kind = args[1] ~= "" and args[1] or "barrier"
    if not kinds[kind] then T.warn("Potential '" .. kind .. "' unbekannt (free, barrier, double barrier, step, well, harmonic, term)") kind = "barrier" end
    local hm = kind == "harmonic"
    local k = T.num(m.k, hm and 0 or 2)
    local om = T.num(m.frequency, 0.5)
    local s = T.num(m.sigma, hm and 1 / sqrt(om) or 1.6)
    local x0 = T.num(m.start, hm and -6 or -8)
    local U = T.num(m["potential height"], 1) * k * k                -- in Einheiten der Energie des Pakets
    local d = T.num(m.thickness, kind == "well" and 3 or kind == "double barrier" and 0.5 or 0.8)
    local V
    if kind == "barrier" then V = function(x) return abs(x) <= d / 2 and U or 0 end
    elseif kind == "double barrier" then V = function(x) return abs(abs(x) - 1.25) <= d / 2 and U or 0 end
    elseif kind == "step" then V = function(x) return x >= 0 and U or 0 end
    elseif kind == "well" then V = function(x) return abs(x) <= d / 2 and -U or 0 end
    elseif hm then V = function(x) return om * om * x * x / 4 end
    elseif kind == "term" then V = T.R.fun(m.potential or "0", "x")
    else V = function() return 0 end end
    local B, b, h = 40, 16, 0.08
    if hm then B, b = 24, 11 end
    local N = floor(2 * B / h)
    local re, im, P = {}, {}, {}
    local a = (2 * pi * s * s) ^ -0.25
    for i = 1, N - 1 do
      local x = -B + i * h
      local g = a * exp(-(x - x0) ^ 2 / (4 * s * s))
      re[i], im[i], P[i] = g * cos(k * x), g * sin(k * x), V(x)
    end
    local times = m.time and { T.num(m.time, 0) } or T.numbers(m.times or (hm and ("0," .. pi / om / 2 .. "," .. pi / om) or "0,1.5,2.4,4"))
    local w, H, cols = T.num(m.width, 6), T.num(m.height, 1.7), T.int(m.columns, 2, 1, 6)
    if #times == 1 then cols = 1 end
    local dt, now, peak = 0.004, 0, a * a
    local vtop = 0
    for i = 1, N - 1 do local x = -B + i * h if abs(x) <= b then vtop = max(vtop, abs(P[i])) end end
    if hm then vtop = om * om * x0 * x0 / 4 * 1.6 end
    for j, t in ipairs(times) do
      local n = max(0, floor((t - now) / dt + 0.5))
      if n > 0 then S.evolve(re, im, P, h, (t - now) / n, 1, n) now = t end
      local ox, oy = ((j - 1) % cols) * (w + 0.7), -((j - 1) // cols) * (H + 0.95)
      local function px(x) return ox + w * (x + b) / (2 * b) end
      if vtop > 0 then
        local L, neg = { { px(-b), oy } }, kind == "well"
        for i = 0, 640 do local x = -b + 2 * b * i / 640 L[#L + 1] = { px(x), oy + 0.62 * H * max(-0.4, min(1.45, V(x) / vtop)) } end
        L[#L + 1] = { px(b), oy }
        o:poly("quant wall", L, true) table.remove(L, 1) L[#L] = nil o:poly("quant potential, quant thin", L)
      end
      local L, left, right = { { px(-b), oy } }, 0, 0
      local R = {}
      for i = 1, N - 1 do
        local x = -B + i * h
        local p = re[i] ^ 2 + im[i] ^ 2
        if x > 0 then right = right + p * h else left = left + p * h end
        if abs(x) <= b then
          L[#L + 1] = { px(x), oy + 0.9 * H * p / peak }
          R[#R + 1] = { px(x), oy + 0.42 * H * re[i] / sqrt(peak) }
        end
      end
      L[#L + 1] = { px(b), oy }
      o:poly("quant density", L, true)
      if m.show == "both" then o:poly("quant wave, quant thin", R) end
      o:line("quant axis, quant axis arrow", { ox, oy }, { ox + w + 0.25, oy })
      T.lab(C, "quant label, anchor=south west", { ox, oy + 0.95 * H }, T.math("t=" .. T.sig(C, t, 3)))
      if t > 0 and (kind == "barrier" or kind == "step" or kind == "double barrier") then
        T.lab(C, "quant label, anchor=north", { px(b / 2), oy - 0.05 }, T.percent(C, right))
        T.lab(C, "quant label, anchor=north", { px(-b / 2), oy - 0.05 }, T.percent(C, left))
      end
    end
  end

  -- \quantSteps[quantity=uncertainty]{electron}{0.1 nm}: Mindestwerte fuer Impuls und Geschwindigkeit
  function T.stepkinds.uncertainty(C, spec, what, p)
    local ob = T.O.find((T.subject(spec))) or T.O.find("electron")
    local d = T.q(what, "nm", 0.1) * 1e-9
    local q = T.O.hbar / 2 / d
    local r = { { "\\Delta p", "\\dfrac{\\hbar}{2\\Delta x}=\\dfrac{1{,}0546\\cdot10^{-34}\\,\\mathrm{Js}}{2\\cdot " .. T.si(C, d, "m", 3) .. "}", T.si(C, q, "kg\\,m/s", p), rel = "\\ge" } }
    if ob.m > 0 then
      r[2] = { "\\Delta v", "\\dfrac{\\Delta p}{m}", T.si(C, q / ob.m, "m/s", p), rel = "=" }
      r[3] = { "E", "\\dfrac{(\\Delta p)^2}{2m}", T.energytext(C, q * q / 2 / ob.m / T.O.e, p), rel = "\\ge" }
    end
    return r
  end
end
