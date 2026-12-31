-- hhgym-quantum-bands.lua -- Bibliothek bands: aus vielen Potentialtoepfen entstehen Energiebaender
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local HB = T.P.hbar2m
  local sqrt, cos, sin, exp, max, min, pi, acos, abs = math.sqrt, math.cos, math.sin, math.exp, math.max, math.min, math.pi, math.acos, math.abs
  -- Kronig-Penney-Modell: cos(k a) als Funktion der Energie (Topfbreite w, Barriere b, Hoehe U)
  function T.kronigpenney(E, w, b, U)
    local q = sqrt(E / HB)
    if E < U then
      local k = sqrt((U - E) / HB)
      local e, i = exp(k * b), exp(-k * b)
      return cos(q * w) * (e + i) / 2 + (k * k - q * q) / (2 * k * q) * sin(q * w) * (e - i) / 2
    end
    local p = sqrt(max(E - U, 1e-12) / HB)
    return cos(q * w) * cos(p * b) - (p * p + q * q) / (2 * p * q) * sin(q * w) * sin(p * b)
  end
  -- Baender bis zur Energie top: Liste {unten, oben}
  function T.bandedges(w, b, U, top)
    local r, open, n = {}, nil, 6000
    for i = 1, n do
      local E = top * i / n
      local inside = abs(T.kronigpenney(E, w, b, U)) <= 1
      if inside and not open then open = E elseif not inside and open then r[#r + 1] = { open, E } open = nil end
    end
    if open then r[#r + 1] = { open, top } end
    return r
  end
  local materials = { { "metal", "Leiter", "conductor", "Cu", 0 }, { "semiconductor", "Halbleiter", "semiconductor", "Si", 1.12 }, { "insulator", "Isolator", "insulator", "C (Diamant)", 5.5 } }
  T.gaps = { Si = 1.12, Ge = 0.66, GaAs = 1.42, GaN = 3.4, C = 5.5, SiO2 = 9 }

  T.known.quantBands = { "view;width;gap;depth;labels;height;size;bands;gaps;fill" }
  function T.cmd.quantBands(q, m, C, args)
    local o = C.o
    local h = T.num(m.height, 5)
    if m.view == "compare" then
      local G = T.list(m.gaps or "")
      local u = h / 9
      for i, x in ipairs(materials) do
        local g = G[i] and T.q(G[i], "eV", x[5]) or x[5]
        local x0, w = (i - 1) * 3.2, 1.9
        if g <= 0 then
          o:rect("quant band", x0, 0, x0 + w, 3.4 * u) o:rect("quant filled band", x0, 0, x0 + w, 1.8 * u)
          T.lab(C, "quant label", { x0 + w / 2, 0.9 * u }, T.say(C, "halb gefüllt", "half filled"))
          o:line("quant guide", { x0 - 0.1, 1.8 * u }, { x0 + w + 0.1, 1.8 * u }) T.lab(C, "quant label, anchor=west", { x0 + w + 0.1, 1.8 * u }, "$E_\\mathrm F$")
        else
          o:rect("quant filled band", x0, 0, x0 + w, 1.8 * u) o:rect("quant band", x0, (1.8 + g) * u, x0 + w, (1.8 + g + 1.6) * u)
          T.lab(C, "quant label", { x0 + w / 2, 0.9 * u }, T.say(C, "Valenzband", "valence band")) T.lab(C, "quant label", { x0 + w / 2, (2.6 + g) * u }, T.say(C, "Leitungsband", "conduction band"))
          o:line("quant measure", { x0 + w + 0.12, 1.8 * u }, { x0 + w + 0.12, (1.8 + g) * u })
          T.lab(C, "quant label, anchor=west", { x0 + w + 0.15, (1.8 + g / 2) * u }, T.math(T.sig(C, g, 3) .. "\\,\\mathrm{eV}"))
          if g < 2 then
            for k = 1, 2 do o:node("quant particle", { x0 + w * k / 3, (1.8 + g + 0.12) * u }, "") o:node("quant hole", { x0 + w * k / 3, 1.68 * u }, "") end
          end
        end
        T.lab(C, "quant label, anchor=north", { x0 + w / 2, -0.08 }, T.say(C, x[2], x[3]) .. (G[i] and "" or "\\\\" .. (i == 3 and T.say(C, "Diamant", "diamond") or x[4])))
      end
      return
    end
    local w, b, U = T.q(m.width, "nm", 0.3), T.q(m.gap, "nm", 0.1), T.q(m.depth, "eV", 15)
    if m.view == "dispersion" then
      local nb = T.int(m.bands, 3, 1, 6)
      local B = T.bandedges(w, b, U, 6 * U)
      nb = min(nb, #B)
      local top = B[nb][2] * 1.05
      local a = w + b
      local X = T.plane(C, { x1 = -1, x2 = 1, y1 = 0, y2 = top, w = T.num(m.size, 5), h = h, xstep = 1, xtick = function(v) return v == 0 and "$0$" or v < 0 and "$-\\pi/a$" or "$\\pi/a$" end, x = "$k$", y = "$E$ in eV" })
      for i = 1, nb do
        local e = B[i]
        o:rect("quant band", X.w + 0.5, X.py(e[1]), X.w + 1.6, X.py(e[2]))
        local L, R = {}, {}
        for j = 0, 120 do
          local E = e[1] + (e[2] - e[1]) * (0.5 - 0.5 * cos(pi * j / 120))
          local k = acos(max(-1, min(1, T.kronigpenney(E, w, b, U)))) / pi
          L[#L + 1], R[#R + 1] = { -k, E }, { k, E }
        end
        X.curve("quant curve", L) X.curve("quant curve", R)
        if i < nb then T.lab(C, "quant label, anchor=west", { X.w + 1.65, X.py((e[2] + B[i + 1][1]) / 2) }, T.say(C, "Lücke ", "gap ") .. T.math(T.sig(C, B[i + 1][1] - e[2], 3) .. "\\,\\mathrm{eV}")) end
      end
      return
    elseif m.view and m.view ~= "levels" then T.warn("view=" .. m.view .. " unbekannt (levels, compare, dispersion)") end
    -- Niveaus von N Toepfen nebeneinander
    local L = T.numbers(args[1] ~= "" and args[1] or "1,2,3,4,8")
    local nb = T.int(m.bands, 2, 1, 4)
    local cw = T.num(m.size, 1.0)
    local col, top = {}, 0
    for i, n in ipairs(L) do
      n = max(1, min(12, math.floor(n)))
      local R = T.P.solve({ kind = "chain", width = w, gap = b, depth = U, count = n }, nb * n)
      col[i] = { n = n, S = R.S }
      if R.S[1] then top = max(top, R.S[#R.S].E) end
    end
    local B = T.bandedges(w, b, U, U)
    for i = 1, min(nb, #B) do top = max(top, B[i][2]) end
    if top == 0 then T.warn("\\quantBands: die Toepfe binden keinen Zustand") return end
    local function py(e) return h * e / top / 1.04 end
    for i, c in ipairs(col) do
      local x = (i - 1) * (cw + 0.45) + 0.35
      if T.flag(m.fill, true) then T.stage(C, i) end
      for _, s in ipairs(c.S) do o:line("quant level", { x, py(s.E) }, { x + cw, py(s.E) }) end
      T.lab(C, "quant label, anchor=north", { x + cw / 2, -0.08 }, T.math("N=" .. c.n))
    end
    local x = #col * (cw + 0.45) + 0.35
    T.stage(C, #col + 1)
    for i = 1, min(nb, #B) do o:rect("quant band", x, py(B[i][1]), x + cw, py(B[i][2])) end
    T.lab(C, "quant label, anchor=north", { x + cw / 2, -0.08 }, "$N\\to\\infty$")
    o:stage(1)
    o:line("quant axis, quant axis arrow", { 0, 0 }, { 0, h + 0.3 })
    local st = T.B.nice(top, math.floor(h / 0.9))
    for k = 0, math.floor(top / st) do o:line("quant tick", { 0, py(k * st) }, { -0.1, py(k * st) }) o:node("quant tick label, anchor=east", { -0.13, py(k * st) }, T.math(T.dec(C, ("%g"):format(k * st)))) end
    o:node("quant axis label, anchor=south", { 0, h + 0.3 }, "$E$ in eV")
  end
end
