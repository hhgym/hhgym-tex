-- hhgym-quantum-tunnelling.lua -- Bibliothek tunnelling: Stufe, Barriere, Durchlassgrad, Rastertunnelmikroskop, Alphazerfall
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local S = require("hhgym-cas-schroedinger")
  local HB = T.P.hbar2m
  local max, min, exp, cos, sqrt, pi, abs, log, floor, acos = math.max, math.min, math.exp, math.cos, math.sqrt, math.pi, math.abs, math.log, math.floor, math.acos
  local common = "energy;potential;thickness;gap;mass;particle;labels;width;height"
  local function setup(m, kind)
    if kind == "" then kind = "barrier" end
    if kind ~= "barrier" and kind ~= "step" and kind ~= "double" then T.warn("'" .. kind .. "' unbekannt (barrier, step, double)") kind = "barrier" end
    local U, d, g = T.q(m.potential, "eV", 2), T.q(m.thickness, "nm", kind == "double" and 0.3 or 0.4), T.q(m.gap, "nm", 1)
    local mass = T.q(m.mass, "1", 1)
    if m.particle then local ob = T.O.find(m.particle) if ob and ob.m > 0 then mass = ob.m / T.O.me end end
    local function pot(t)
      t = t or d
      if kind == "step" then return { { V = 0 }, { x = 0, V = U } }, 0 end
      if kind == "double" then return { { V = 0 }, { x = 0, V = U }, { x = t, V = 0 }, { x = t + g, V = U }, { x = 2 * t + g, V = 0 } }, 2 * t + g end
      return { { V = 0 }, { x = 0, V = U }, { x = t, V = 0 } }, t
    end
    return kind, U, d, HB / mass, pot
  end
  T.barrier = setup
  T.known.quantBarrier = { common .. ";show;amplitude;margin" }
  function T.cmd.quantBarrier(q, m, C, args)
    local o = C.o
    local kind, U, d, a, pot = setup(m, args[1])
    local E = T.q(m.energy, "eV", kind == "step" and 1.3 * U or 0.6 * U)
    if E <= 0 then T.warn("energy muss positiv sein") E = 0.6 * U end
    local P, L = pot()
    local tr, re, u = S.transfer(P, E, a)
    local mg = T.q(m.margin, "nm", max(1.6 * 2 * pi / sqrt(E / a), 0.8 * L))
    local w, h = T.num(m.width, 8), T.num(m.height, 4)
    local xa, xb = -mg, L + mg
    local function px(x) return w * (x - xa) / (xb - xa) end
    local top = max(U, E) * 1.35
    local function py(e) return h * e / top end
    local O = { { 0, 0 } }
    for i, p in ipairs(P) do
      if i > 1 then O[#O + 1] = { px(p.x), py(P[i - 1].V) } O[#O + 1] = { px(p.x), py(p.V) } end
    end
    O[#O + 1] = { w, py(P[#P].V) }
    local F = {} for i, p in ipairs(O) do F[i] = p end F[#F + 1] = { w, 0 }
    o:poly("quant wall", F, true)
    o:poly("quant potential", O)
    o:line("quant level", { 0, py(E) }, { w, py(E) })
    local A = T.num(m.amplitude, min(0.9, 0.9 * (h - py(E)), 0.9 * py(E))) / 2
    local show = m.show or "wave"
    if show == "density" or show == "both" then
      local R = { { 0, py(E) } }
      for i = 0, 400 do local x = xa + (xb - xa) * i / 400 local r, s = u(x) R[#R + 1] = { px(x), py(E) + A / 2 * (r * r + s * s) } end
      R[#R + 1] = { w, py(E) }
      o:poly("quant density", R, true)
    end
    if show ~= "density" and show ~= "none" then
      local R = {}
      for i = 0, 500 do local x = xa + (xb - xa) * i / 500 local r = u(x) R[#R + 1] = { px(x), py(E) + A * r } end
      o:poly("quant wave", R)
    end
    T.lab(C, "quant label, anchor=east", { -0.05, py(E) }, T.math("E=" .. T.electronvolt(C, E, 3)))
    T.lab(C, "quant label, anchor=west", { px(kind == "step" and xb or L) + 0.05, py(U) + (kind == "step" and 0 or 0.02) }, T.math("V_0=" .. T.electronvolt(C, U, 3)))
    if kind ~= "step" then
      o:line("quant measure", { px(0), -0.18 }, { px(d), -0.18 })
      T.lab(C, "quant label, anchor=north", { px(d / 2), -0.22 }, T.math("d=" .. T.length(C, d, 3)))
    end
    T.lab(C, "quant label, anchor=north east", { w, -0.1 }, T.math("T=" .. (tr > 0 and tr < 0.001 and T.sig(C, tr, 2) or T.fixed(C, 100 * tr, tr > 0.1 and 1 or 2) .. "\\,\\%")))
    if kind == "step" then T.lab(C, "quant label, anchor=north west", { 0, -0.1 }, T.math("R=" .. T.fixed(C, 100 * re, 1) .. "\\,\\%")) end
  end

  T.known.quantTransmission = { common .. ";to;logarithmic;grid;classical;point" }
  function T.cmd.quantTransmission(q, m, C, args)
    local o = C.o
    local ds = T.list(m.thickness or "")
    if #ds > 1 then m.thickness = nil end
    local kind, U, d, a, pot = setup(m, args[1])
    local D = {}
    if #ds > 1 then for i, s in ipairs(ds) do D[i] = T.q(s, "nm", d) end else D[1] = d end
    local e2 = T.q(m.to, "eV", kind == "double" and 1.2 * U or 3 * U)
    local lg = T.flag(m.logarithmic)
    local X = T.plane(C, { x1 = 0, x2 = e2, y1 = lg and -6 or 0, y2 = lg and 0.001 or 1.05, w = T.num(m.width, 7), h = T.num(m.height, 4), ystep = lg and 2 or 0.5, x = "$E$ in eV", y = "$T$",
      bottom = true, ytick = lg and function(v) return T.math("10^{" .. ("%d"):format(v) .. "}") end or nil, grid = T.flag(m.grid) })
    if m.classical ~= "false" then
      if lg then o:line("quant guide", { X.px(U), 0 }, { X.px(U), X.h })
      else o:poly("quant second curve", { { 0, 0 }, { X.px(U), 0 }, { X.px(U), X.py(1) }, { X.w, X.py(1) } }) end
    end
    T.lab(C, "quant label, anchor=south", { X.px(U), X.h - (lg and 0 or 0.05) }, "$V_0$")
    local G = {}
    for i, t in ipairs(D) do
      local P = pot(t)
      X.plot("quant curve, " .. T.series(i), function(e) local z = S.transfer(P, e, a) return lg and log(max(z, 1e-12), 10) or z end, e2 / 2000, e2, kind == "double" and 1600 or 400)
      G[i] = { "quant curve, " .. T.series(i), T.math("d=" .. T.length(C, t, 3)) }
      if m.point then local e = T.q(m.point, "eV") local z = S.transfer(P, e, a) o:node("quant point", { X.px(e), X.py(lg and log(z, 10) or z) }, "") end
    end
    if #G > 1 then T.legend(C, X.w - 1.7, 0.35 + 0.38 * #G, G) end
  end

  ----------------------------------------------------------------------
  -- Rastertunnelmikroskop
  ----------------------------------------------------------------------
  T.known.quantSTM = { "view;distance;work;labels;width;height;position;path" }
  function T.cmd.quantSTM(q, m, C, args)
    local o = C.o
    local W = T.q(m.work, "eV", T.q(args[1] ~= "" and args[1] or nil, "eV", 4.5))
    local kap = sqrt(W / HB)
    if m.view == "current" then
      local X = T.plane(C, { x1 = 0.3, x2 = 1, y1 = -6.5, y2 = 0.001, w = T.num(m.width, 6), h = T.num(m.height, 4), xstep = 0.1, ystep = 1, x = "$d$ in nm", y = "$I/I_0$", bottom = true, ytick = function(v) return T.math("10^{" .. ("%d"):format(v) .. "}") end, grid = true })
      X.plot("quant curve", function(d) return -2 * kap * (d - 0.3) / log(10) end)
      T.lab(C, "quant label, anchor=north east", { X.w, X.h - 0.05 }, T.say(C, "je 0,1\\,nm: Faktor ", "per 0.1\\,nm: factor ") .. T.math(T.sig(C, exp(-0.2 * kap), 2)))
      return
    elseif m.view and m.view ~= "tip" then T.warn("view=" .. m.view .. " unbekannt (tip, current)") end
    local w = T.num(m.width, 7)
    local n = floor(w)
    local r = w / n / 2
    for j = 0, 1 do for i = 1, n do if j == 0 or i < n then o:emit(("\\path[quant surface atom] (%.3f,%.3f) circle[radius=%.3f];"):format((2 * i - 1 + j) * r, -1.7 * j * r, r)) end end end
    o:track(0, -2.7 * r) o:track(w, 0)
    -- Bahn der Spitze bei festem Strom
    local d = T.num(m.distance, 0.75)
    local function path(x) return r + d + 0.13 * cos(pi * (x / r - 1)) end
    local x0 = T.num(m.position, 0.5) * w
    if m.path ~= "false" then
      local L = {} for i = 0, 200 do local x = w * i / 200 L[#L + 1] = { x, path(x) } end
      o:poly("quant curve, quant tip path", L)
      T.lab(C, "quant label, anchor=west", { w + 0.05, path(w) }, T.say(C, "Bahn der Spitze\\\\($I$ konstant)", "path of the tip\\\\(constant $I$)"))
    end
    local y0 = path(x0) + r
    for _, p in ipairs { { 0, 0 }, { -1, 1.7 }, { 1, 1.7 }, { -2, 3.4 }, { 0, 3.4 }, { 2, 3.4 } } do o:emit(("\\path[quant tip atom] (%.3f,%.3f) circle[radius=%.3f];"):format(x0 + p[1] * r, y0 + p[2] * r, r)) end
    o:track(x0, y0 + 4.4 * r)
    for i = -1, 1 do o:line("quant tunnel current", { x0 + 0.1 * i, y0 - r + 0.02 }, { x0 + 0.13 * i, r + 0.02 }) end
    o:line("quant measure", { x0 + 1.3 * r, r }, { x0 + 1.3 * r, y0 - r })
    T.lab(C, "quant label, anchor=west", { x0 + 1.35 * r, r + 0.5 * (y0 - 2 * r) }, "$d$")
    T.lab(C, "quant label, anchor=west", { x0 + 3.2 * r, y0 + 3.2 * r }, T.say(C, "Spitze", "tip"))
    T.lab(C, "quant label, anchor=west", { w + 0.05, -0.2 }, T.say(C, "Probe", "sample"))
  end

  ----------------------------------------------------------------------
  -- Alphazerfall (nur als Beispiel fuer den Tunneleffekt): Q-Wert in MeV, Halbwertszeit in s
  ----------------------------------------------------------------------
  local y, day = 365.25 * 86400, 86400
  T.alpha = { ["Po-212"] = { 84, 8.954, 2.99e-7 }, ["Po-214"] = { 84, 7.833, 1.64e-4 }, ["Po-216"] = { 84, 6.906, 0.145 }, ["Po-218"] = { 84, 6.115, 186 }, ["Po-210"] = { 84, 5.407, 138.4 * day },
    ["Rn-220"] = { 86, 6.405, 55.6 }, ["Rn-222"] = { 86, 5.590, 3.82 * day }, ["Ra-224"] = { 88, 5.789, 3.63 * day }, ["Ra-226"] = { 88, 4.871, 1600 * y }, ["Th-228"] = { 90, 5.520, 1.91 * y },
    ["Th-230"] = { 90, 4.770, 7.54e4 * y }, ["Th-232"] = { 90, 4.082, 1.40e10 * y }, ["U-234"] = { 92, 4.858, 2.455e5 * y }, ["U-238"] = { 92, 4.270, 4.468e9 * y }, ["Pu-238"] = { 94, 5.593, 87.7 * y } }
  local function duration(C, t)
    if t < 1e-3 then return T.sig(C, t * 1e6, 3) .. "\\,\\mathrm{\\mu s}" end
    if t < 100 then return T.sig(C, t, 3) .. "\\,\\mathrm s" end
    if t < 7200 then return T.sig(C, t / 60, 3) .. "\\,\\mathrm{min}" end
    if t < y then return T.sig(C, t / day, 3) .. "\\,\\mathrm d" end
    return T.sig(C, t / y, 3) .. "\\,\\mathrm a"
  end
  local function nuclide(s) local a, b = s:match("^(%a+)%-(%d+)$") return "{}^{" .. b .. "}\\mathrm{" .. a .. "}" end
  T.known.quantAlphaDecay = { "view;energy;labels;width;height;grid" }
  function T.cmd.quantAlphaDecay(q, m, C, args)
    local o = C.o
    if m.view == "geiger" then
      -- Geiger-Nuttall: die Isotope eines Elements liegen auf einer Linie
      local want = {}
      for _, s in ipairs(args[1] ~= "" and args[1] ~= "all" and T.list(args[1]) or { "Po", "Rn", "Ra", "Th", "U" }) do want[#want + 1] = s:match("^%a+") end
      local X = T.plane(C, { x1 = 4, x2 = 9.2, y1 = -8, y2 = 19, w = T.num(m.width, 7), h = T.num(m.height, 5), xstep = 1, ystep = 5, bottom = true, x = "$E_\\alpha$ in MeV", y = "$T_{1/2}$ in s",
        ytick = function(v) return T.math("10^{" .. ("%d"):format(v) .. "}") end, grid = T.flag(m.grid, true) })
      local G = {}
      for i, w in ipairs(want) do
        local L = {}
        for s, r in pairs(T.alpha) do if s:match("^%a+") == w then L[#L + 1] = { r[2], log(r[3], 10) } end end
        if #L == 0 then T.warn("view=geiger: kein Isotop von '" .. w .. "' in der Tabelle") end
        table.sort(L, function(p, z) return p[1] < z[1] end)
        X.curve("quant curve, " .. T.series(i), L)
        for _, p in ipairs(L) do o:node("quant point", { X.px(p[1]), X.py(p[2]) }, "") end
        G[i] = { "quant curve, " .. T.series(i), w }
      end
      T.legend(C, X.w - 1.2, X.h - 0.3, G)
      return
    end
    local s = args[1] ~= "" and args[1] or "Po-212"
    local r = T.alpha[s]
    if not r then T.warn("Nuklid '" .. s .. "' nicht in der Tabelle, es gilt Po-212") s = "Po-212" r = T.alpha[s] end
    local E = T.q(m.energy, "MeV", r[2])
    local Z = r[1] - 2
    local R = 1.2 * (tonumber(s:match("%d+$")) - 4) ^ (1 / 3) + 1.9   -- Kernradius in fm (mit Alphateilchen)
    local K = 2 * Z * 1.43996448
    local b = K / E
    local w, h = T.num(m.width, 8), T.num(m.height, 5)
    local x2, top, lo = max(1.35 * b, 40), K / R * 1.1, -12
    local function px(x) return w * x / x2 end
    local function py(e) return h * (e - lo) / (top - lo) end
    local L = { { 0, py(lo * 0.75) }, { px(R), py(lo * 0.75) }, { px(R), py(K / R) } }
    for i = 1, 120 do local x = R + (x2 - R) * (i / 120) ^ 1.5 L[#L + 1] = { px(x), py(K / x) } end
    -- Tunnelbereich
    local F = { { px(R), py(E) }, { px(R), py(K / R) } }
    for i = 1, 60 do local x = R + (b - R) * i / 60 F[#F + 1] = { px(x), py(K / x) } end
    o:poly("quant wall", F, true)
    o:line("quant axis, quant axis arrow", { 0, py(0) }, { w + 0.4, py(0) }) o:line("quant axis, quant axis arrow", { 0, 0 }, { 0, h + 0.3 })
    o:node("quant axis label, anchor=north east", { w + 0.45, py(0) - 0.05 }, "$r$") o:node("quant axis label, anchor=south", { 0, h + 0.3 }, "$V(r)$")
    o:poly("quant potential", L)
    o:line("quant level", { 0, py(E) }, { w, py(E) })
    -- Welle nur als Skizze: innen gross, aussen klein
    local Q = {}
    for i = 0, 600 do
      local x = x2 * i / 600
      local a
      if x < R then a = 0.42 * math.sin(3.25 * pi * x / R)
      elseif x < b then a = 0.42 * math.sin(3.25 * pi) * 1 * exp(-3 * (x - R) / (b - R)) else a = -0.0211 * cos((x - b) / x2 * 60) * 1.9 end
      Q[#Q + 1] = { px(x), py(E) + a }
    end
    o:poly("quant wave", Q)
    local kap = 0.21873 * sqrt(4 * (1 - 4 / tonumber(s:match("%d+$"))) )  -- sqrt(2 m)/hbar in 1/(fm sqrt(MeV)) je Nukleon
    local z = R / b
    local G = 2 * kap * sqrt(E) * b * (acos(sqrt(z)) - sqrt(z * (1 - z)))
    T.lab(C, "quant label, anchor=south east", { w, py(E) + 0.08 }, T.math("E_\\alpha=" .. T.sig(C, E, 3) .. "\\,\\mathrm{MeV}"))
    T.lab(C, "quant label, anchor=north west", { px(R) + 0.5, h }, T.math(nuclide(s)) .. ": " .. T.math("V(R)=" .. T.sig(C, K / R, 3) .. "\\,\\mathrm{MeV}") .. "\\\\" .. T.math("T_{1/2}=" .. duration(C, r[3])) .. "\\\\" .. T.math("T\\approx10^{" .. ("%d"):format(floor(-G / log(10) + 0.5)) .. "}"))
    T.lab(C, "quant label, anchor=north", { px(R), py(lo * 0.75) - 0.05 }, "$R$")
    o:line("quant guide", { px(b), py(E) }, { px(b), py(0) })
    T.lab(C, "quant label, anchor=north", { px(b), py(0) - 0.03 }, T.math(T.sig(C, b, 2) .. "\\,\\mathrm{fm}"))
  end

  -- \quantSteps[quantity=tunnelling]{electron}{1 eV, 2 eV, 0.4 nm}: Naeherung T = exp(-2 kappa d)
  function T.stepkinds.tunnelling(C, spec, what, p)
    local ob = T.O.find((T.subject(spec))) or T.O.find("electron")
    local L = T.list(what)
    local E, U, d = T.q(L[1], "eV", 1), T.q(L[2], "eV", 2), T.q(L[3], "nm", 0.4)
    if E >= U then T.warn("\\quantSteps: die Energie muss unter der Barriere liegen") return {} end
    local k = sqrt(2 * ob.m * (U - E) * T.O.e) / T.O.hbar
    return { { "\\kappa", "\\dfrac{\\sqrt{2m(V_0-E)}}{\\hbar}=\\dfrac{\\sqrt{2\\cdot " .. T.si(C, ob.m, "kg", 4) .. "\\cdot " .. T.si(C, (U - E) * T.O.e, "J", 4) .. "}}{1{,}0546\\cdot10^{-34}\\,\\mathrm{Js}}", T.si(C, k, "m^{-1}", p) },
      { "T", "e^{-2\\kappa d}=e^{-" .. T.sig(C, 2 * k * d * 1e-9, p) .. "}", T.sig(C, exp(-2 * k * d * 1e-9), max(2, p - 2)), rel = "\\approx" } }
  end
end
