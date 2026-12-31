-- hhgym-quantum-spin.lua -- Bibliothek spin: Stern-Gerlach-Versuch, Richtungsquantelung, Zeeman-Effekt, Rabi-Oszillation
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local cos, sin, sqrt, rad, pi, abs, max, min, floor, exp = math.cos, math.sin, math.sqrt, math.rad, math.pi, math.abs, math.max, math.min, math.floor, math.exp
  local muB = 5.7883818060e-5                                      -- eV/T
  T.muB = muB
  local function half(s)                                           -- "1/2", "1", "3/2"
    local a, b = tostring(s):match("^%s*(%d+)%s*/%s*2%s*$")
    local v = a and tonumber(a) / 2 or tonumber(s)
    if not v or v < 0 or (2 * v) % 1 ~= 0 then T.warn("Drehimpulszahl '" .. tostring(s) .. "' nicht lesbar (0, 1/2, 1, 3/2, ...)") return 0.5 end
    return min(v, 6)
  end
  local function frac(m, sign)
    local s = m < 0 and "-" or sign and m > 0 and "+" or ""
    m = abs(m)
    return s .. (m % 1 == 0 and ("%d"):format(m) or "\\tfrac{" .. ("%d"):format(2 * m) .. "}{2}")
  end

  T.known.quantSternGerlach = { "view;labels;pass;classical;spin" }
  function T.cmd.quantSternGerlach(q, m, C, args)
    local o = C.o
    local L = T.list(args[1] ~= "" and args[1] or "z")
    local v = m.view or (#L > 1 and "series" or "magnet")
    if v == "magnet" then
      local s = half(m.spin or "1/2")
      T.lab(C, "quant label, anchor=north", { -2.35, -0.35 }, T.say(C, "Ofen", "oven"))
      o:rect("quant block", -2.7, -0.3, -2, 0.3)
      o:rect("quant screen", -1.3, 0.1, -1.2, 0.8) o:rect("quant screen", -1.3, -0.8, -1.2, -0.1)
      T.lab(C, "quant label, anchor=south", { -1.25, 0.82 }, T.say(C, "Blende", "slit"))
      T.beam(C, { { -2, 0 }, { 0, 0 } }, "quant atom beam")
      -- Polschuhe: oben Schneide, unten Rinne
      o:poly("quant pole", { { 0, 1.5 }, { 2.6, 1.5 }, { 2.6, 0.75 }, { 2.35, 0.45 }, { 0.25, 0.45 }, { 0, 0.75 } }, true)
      o:poly("quant pole, quant south pole", { { 0, -1.5 }, { 2.6, -1.5 }, { 2.6, -0.6 }, { 0, -0.6 } }, true)
      o:node("quant pole label", { 1.3, 1.0 }, "N") o:node("quant pole label", { 1.3, -1.05 }, "S")
      local n = floor(2 * s + 1.5)
      for i = 1, n do
        local a = n == 1 and 0 or 1 - 2 * (i - 1) / (n - 1)
        local P = {}
        for j = 0, 20 do local t = j / 20 P[#P + 1] = { 2.6 * t, 0.32 * a * t * t } end
        P[#P + 1] = { 5, 0.32 * a + 0.32 * a * 2 * 2.4 / 2.6 }
        o:poly("quant beam, quant atom beam", P)
        local y = P[#P][2]
        o:node("quant spot", { 5.0, y }, "")
        T.lab(C, "quant label, anchor=west", { T.flag(m.classical) and 5.7 or 5.2, y }, T.math("m_s=" .. frac(-s + (n - i), true)))
      end
      o:line("quant phosphor line", { 5.05, -1.3 }, { 5.05, 1.3 })
      if T.flag(m.classical) then
        local F = { { 5.1, -1 } }
        for i = 0, 40 do local y = -1 + i / 20 F[#F + 1] = { 5.1 - 0.0 + 0.45 * sqrt(max(0, 1 - y * y)), y * 0.95 } end
        o:poly("quant classical", F, true)
        T.lab(C, "quant label, anchor=north", { 5.05, -1.35 }, T.say(C, "klassisch erwartet: Fläche", "classically expected: area"))
      else T.lab(C, "quant label, anchor=north", { 5.05, -1.35 }, T.say(C, "Schirm", "screen")) end
      return
    elseif v ~= "series" then T.warn("view=" .. v .. " unbekannt (magnet, series)") end
    -- Reihe: der Zustand ist nach jeder Messung eine Richtung (Winkel zur z-Achse in der xz-Ebene)
    local pass = T.list(m.pass or "")
    local x, frc, dir = 0, 1, nil
    local function angle(s) return s == "z" and 0 or s == "x" and 90 or s == "-z" and 180 or s == "-x" and 270 or T.num(s, 0) end
    T.beam(C, { { x, 0 }, { x + 1, 0 } }, "quant atom beam")
    T.lab(C, "quant label, anchor=south", { x + 0.35, 0.08 }, "100\\,\\%")
    x = 1
    for i, s in ipairs(L) do
      local a = angle(s)
      local p = dir and cos(rad(a - dir) / 2) ^ 2 or 0.5
      if p < 1e-12 then p = 0 end
      o:rect("quant block", x, -0.55, x + 1.15, 0.55)
      o:node("quant label", { x + 0.5, 0 }, tonumber(s) and T.math(T.degrees(C, a)) or T.math("\\mathrm{SG}_" .. s:gsub("-", "")))
      o:node("quant tick label", { x + 1.0, 0.33 }, "$+$") o:node("quant tick label", { x + 1.0, -0.33 }, "$-$")
      local use = pass[i] or "+"
      local last = i == #L
      for k, sg in ipairs { 1, -1 } do
        local pr = frc * (sg > 0 and p or 1 - p)
        local y = 0.33 * sg
        local go = not last and ((sg > 0) == (use ~= "-"))
        local txt = T.percent(C, pr, (100 * pr) % 1 > 0.01 and (100 * pr) % 1 < 0.99 and 1 or 0)
        if pr > 1e-9 then
          if go then T.beam(C, { { x + 1.15, y }, { x + 1.6, y }, { x + 1.9, 0 }, { x + 2.5, 0 } }, "quant atom beam", false)
          else T.beam(C, { { x + 1.15, y }, { x + 1.9, y } }, "quant atom beam", false) end
        end
        if not go and not last and pr > 1e-9 then o:rect("quant obstacle", x + 1.9, y - 0.16, x + 2.0, y + 0.16) end
        T.lab(C, last and "quant label, anchor=west" or "quant label, anchor=" .. (sg > 0 and "south" or "north") .. " west", { x + (last and 1.95 or 1.2), y + (last and 0 or 0.06 * sg) }, txt)
        if go then frc = pr end
      end
      frc = frc
      dir = a + (use == "-" and 180 or 0)
      x = x + 2.5
    end
  end

  -- Richtungsquantelung und Praezession
  T.known.quantSpin = { "view;labels;size;cones;angle" }
  function T.cmd.quantSpin(q, m, C, args)
    local o = C.o
    local l = half(args[1] ~= "" and args[1] or "1/2")
    local letter = l % 1 == 0 and "\\ell" or "s"
    local r = T.num(m.size, 2.2)
    if m.view == "precession" then
      local len = sqrt(l * (l + 1))
      local a = math.acos(l / len)
      local h, b = r * 1.1 * cos(a), r * 1.1 * sin(a)
      o:line("quant axis, quant axis arrow", { 0, -0.3 }, { 0, r * 1.35 })
      T.lab(C, "quant label, anchor=west", { 0.05, r * 1.35 }, "$\\vec B$")
      o:emit(("\\draw[quant cone] (0,%.3f) ellipse[x radius=%.3f, y radius=%.3f];"):format(h, b, 0.25 * b))
      local t = rad(T.num(m.angle, -30))
      local p = { b * cos(t), h + 0.25 * b * sin(t) }
      o:line("quant guide", { 0, 0 }, { b, h }) o:line("quant guide", { 0, 0 }, { -b, h })
      o:line("quant vector", { 0, 0 }, p)
      T.lab(C, "quant label, anchor=west", { p[1] + 0.05, p[2] }, l % 1 == 0 and "$\\vec L$" or "$\\vec S$")
      o:emit(("\\draw[quant arrow] (%.3f,%.3f) arc[start angle=200, end angle=250, x radius=%.3f, y radius=%.3f];"):format(1.0 * b * cos(rad(200)), h + 0.25 * b * sin(rad(200)), b, 0.25 * b))
      T.lab(C, "quant label, anchor=north", { 0, -0.35 }, T.math("\\omega_\\mathrm L=" .. (l % 1 == 0 and "\\dfrac{e}{2m_\\mathrm e}B" or "\\dfrac{g\\mu_\\mathrm B}{\\hbar}B")))
      return
    elseif m.view and m.view ~= "directions" then T.warn("view=" .. m.view .. " unbekannt (directions, precession)") end
    local len = sqrt(l * (l + 1))
    local u = r / len
    o:line("quant axis, quant axis arrow", { 0, -r - 0.3 }, { 0, r + 0.45 })
    o:node("quant axis label, anchor=west", { 0.03, r + 0.45 }, l % 1 == 0 and "$L_z$" or "$S_z$")
    o:emit(("\\draw[quant guide] (0,%.3f) arc[start angle=-90, end angle=90, radius=%.3f];"):format(-r, r))
    for k = floor(2 * l + 0.5), 0, -1 do
      local mz = -l + k
      local z = mz * u
      local x = sqrt(max(0, r * r - z * z))
      if T.flag(m.cones, l < 1) then
        if abs(mz) > 0 then o:emit(("\\draw[quant cone] (0,%.3f) ellipse[x radius=%.3f, y radius=%.3f];"):format(z, x, 0.16 * x)) o:line("quant guide", { 0, 0 }, { -x, z }) end
      end
      o:line("quant guide", { 0, z }, { x, z })
      o:line("quant vector", { 0, 0 }, { x, z })
      T.lab(C, "quant label, anchor=east", { T.flag(m.cones, l < 1) and -x - 0.08 or -0.08, z }, T.math(mz == 0 and "0" or frac(mz, true) .. "\\hbar"))
    end
    T.lab(C, "quant label, anchor=west", { r * 0.75 + 0.2, r * 0.8 }, T.math("|\\vec " .. (l % 1 == 0 and "L" or "S") .. "|=\\sqrt{" .. frac(l) .. "(" .. frac(l) .. "+1)}\\,\\hbar"))
  end

  -- Zeeman-Effekt
  T.known.quantZeeman = { "view;field;wavelength;labels;width;height;split;grid;to;factor" }
  function T.cmd.quantZeeman(q, m, C, args)
    local o = C.o
    local a, b = (args[1] ~= "" and args[1] or "2>1"):match("^%s*([^>]+)>?%s*([^>]*)$")
    local lu, ll = half(a), b ~= "" and half(b) or nil
    local w = T.num(m.width, 6)
    local g = T.num(m.factor, lu % 1 == 0 and 1 or 2.0023)
    if m.view == "field" then
      local B = T.q(m.to, "T", 5)
      local e = lu * g * muB * B * 1e3
      local X = T.plane(C, { x1 = 0, x2 = B, y1 = -1.2 * e, y2 = 1.2 * e, w = w, h = T.num(m.height, 4), x = "$B$ in T", y = "$\\Delta E$ in meV", grid = T.flag(m.grid) })
      local R = {}
      for k = 0, floor(2 * lu + 0.5) do
        local mz = -lu + k
        X.plot("quant curve", function(x) return mz * g * muB * x * 1e3 end, 0, B, 1)
        R[#R + 1] = { y = X.py(mz * g * muB * B * 1e3), text = T.math("m=" .. frac(mz, true)) }
      end
      T.side(C, X.w, R)
      return
    elseif m.view and m.view ~= "levels" then T.warn("view=" .. m.view .. " unbekannt (levels, field)") end
    if not ll then ll = max(0, lu - 1) end
    local d = T.num(m.split, 0.36)
    local y0, y1 = 0, T.num(m.height, 4.5)
    local x1, x2 = 1.6, 2.6
    local function set(y, l)
      o:line("quant level", { 0, y }, { x1, y })
      T.lab(C, "quant level label, anchor=east", { -0.08, y }, T.math("\\ell=" .. frac(l)))
      for k = 0, floor(2 * l + 0.5) do
        local mz = -l + k
        o:line("quant label line", { x1, y }, { x2, y + mz * d })
        o:line("quant level", { x2, y + mz * d }, { w, y + mz * d })
        T.lab(C, "quant level label, anchor=west", { w + 0.08, y + mz * d }, T.math("m=" .. frac(mz, true)))
      end
    end
    set(y0, ll) set(y1, lu)
    local L = {}
    for dm = 1, -1, -1 do                                          -- Ausgang mu, Ende ml = mu - dm ... Lage nach Delta E geordnet
      for k = 0, floor(2 * ll + 0.5) do
        local ml = -ll + k
        if abs(ml + dm) <= lu then L[#L + 1] = { ml + dm, ml, dm } end
      end
    end
    local n = #L
    for i, t in ipairs(L) do
      local x = x2 + 0.15 + (w - x2 - 0.3) * (i - 0.5) / n
      o:line("quant arrow, quant zeeman " .. (t[3] == 0 and "pi" or t[3] > 0 and "plus" or "minus"), { x, y1 + t[1] * d }, { x, y0 + t[2] * d })
    end
    o:line("quant arrow", { x1 / 2, y1 }, { x1 / 2, y0 })
    -- Spektrum darunter: links ohne, rechts mit Feld
    local y = y0 - ll * d - 1.1
    o:line("quant line", { x1 / 2, y }, { x1 / 2, y + 0.5 })
    T.lab(C, "quant label, anchor=north", { x1 / 2, y - 0.05 }, "$B=0$")
    local c = (x2 + w) / 2
    for _, t in ipairs { { -1, "minus", "\\sigma^-" }, { 0, "pi", "\\pi" }, { 1, "plus", "\\sigma^+" } } do
      if t[1] ~= 0 or true then
        o:line("quant line, quant zeeman " .. t[2], { c + 0.9 * t[1], y }, { c + 0.9 * t[1], y + 0.5 })
        T.lab(C, "quant label, anchor=south", { c + 0.9 * t[1], y + 0.5 }, T.math(t[3]))
      end
    end
    local B = T.q(m.field, "T", 1)
    T.lab(C, "quant label, anchor=north", { c, y - 0.05 }, T.math("B=" .. T.sig(C, B, 3) .. "\\,\\mathrm T,\\;\\Delta E=\\mu_\\mathrm BB=" .. T.electronvolt(C, muB * B, 3)))
    if m.wavelength then
      local nm = T.q(m.wavelength, "nm", 643.8)
      T.lab(C, "quant label, anchor=north", { c, y - 0.5 }, T.math("\\lambda=" .. T.length(C, nm, 4) .. ",\\;\\Delta\\lambda=" .. T.length(C, nm * nm * muB * B / T.O.hc, 3)))
    end
  end

  -- Rabi-Oszillation: Zeit in Perioden der Resonanz, Verstimmung in Einheiten der Rabi-Frequenz
  T.known.quantRabi = { "to;width;height;labels;grid;damping" }
  function T.cmd.quantRabi(q, m, C, args)
    local D = T.numbers(args[1] ~= "" and args[1] or "0,1,2")
    local t2 = T.num(m.to, 3)
    local k = T.num(m.damping, 0)
    local X = T.plane(C, { x1 = 0, x2 = t2, y1 = 0, y2 = 1, w = T.num(m.width, 7), h = T.num(m.height, 3.2), ystep = 0.5, grid = T.flag(m.grid), x = "$t/T_\\mathrm R$", y = "$P_{\\uparrow}$" })
    local G = {}
    for i, d in ipairs(D) do
      X.plot("quant curve, " .. T.series(i), function(t) return 1 / (1 + d * d) * (0.5 - 0.5 * exp(-k * t) * cos(2 * pi * sqrt(1 + d * d) * t)) end, nil, nil, 300)
      G[i] = { "quant curve, " .. T.series(i), T.math("\\Delta=" .. (d == 0 and "0" or T.dec(C, ("%g"):format(d)) .. "\\,\\Omega")) }
    end
    if #D > 1 or D[1] ~= 0 then T.legend(C, X.w + 0.3, X.h - 0.2, G) end
  end

  -- \quantSteps[quantity=zeeman]{electron}{1 T};  quantity=resonance: Umklappen des Elektronenspins
  function T.stepkinds.zeeman(C, spec, what, p)
    local B = T.q(what, "T", 1)
    local E = muB * B
    return { { "\\Delta E", "\\mu_\\mathrm B\\cdot B=5{,}788\\cdot10^{-5}\\,\\mathrm{\\tfrac{eV}{T}}\\cdot " .. T.sig(C, B, 3) .. "\\,\\mathrm T", T.electronvolt(C, E, p) },
      { "\\Delta f", "\\dfrac{\\Delta E}{h}", T.hertz(C, E * T.O.e / T.O.h, p) } }
  end
  function T.stepkinds.resonance(C, spec, what, p)
    local B = T.q(what, "T", 0.35)
    local E = 2.00231930436 * muB * B
    return { { "\\Delta E", "g\\,\\mu_\\mathrm B\\cdot B=2{,}0023\\cdot5{,}788\\cdot10^{-5}\\,\\mathrm{\\tfrac{eV}{T}}\\cdot " .. T.sig(C, B, 3) .. "\\,\\mathrm T", T.electronvolt(C, E, p) },
      { "f", "\\dfrac{\\Delta E}{h}", T.hertz(C, E * T.O.e / T.O.h, p) } }
  end
end
