-- hhgym-atom-molecules.lua -- Bibliothek molecules: Bindungen, Molekuelorbitale, Potentialkurve, Schwingung und Rotation, raeumlicher Bau
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Konstanten zweiatomiger Molekuele: omega_e, omega_e x_e, B_e, alpha_e in 1/cm (NIST CCCBDB, expdiatomicsx.asp), D_0 in eV
-- (Huber und Herzberg). Der Kernabstand r_e folgt aus B_e.
--   T.diatomic(name) -> { we, wx, B, ae, D0, De (eV), mu (kg), re (pm), a (1/pm, Morse), k (N/m) }
--   T.term(M, v, J)  Energie in 1/cm
return function(T)
  local D, E, V, U = T.D, T.E, T.V, require("hhgym-base-units")
  local View = require("hhgym-base-view")
  local sqrt, exp, abs, max, min, pi, cos, sin, rad, floor, acos, deg = math.sqrt, math.exp, math.abs, math.max, math.min, math.pi, math.cos, math.sin, math.rad, math.floor, math.acos, math.deg
  local cm = 1e-7 * V.hc                                           -- eV je 1/cm
  local h, c, e, u, kB = U.const.h.value, U.const.c.value, U.const.e.value, U.const.u.value, U.const.kB.value

  local const = {                                                 -- Atome, omega_e, omega_e x_e, B_e, alpha_e, D_0
    H2 = { "H", "H", 4401.213, 121.336, 60.853, 3.0622, 4.478 }, N2 = { "N", "N", 2358.57, 14.324, 1.998241, 0.017318, 9.759 },
    O2 = { "O", "O", 1580.161, 11.951, 1.44562, 0.01593, 5.116 }, CO = { "C", "O", 2169.756, 13.288, 1.931602, 0.017505, 11.09 },
    NO = { "N", "O", 1904.135, 14.088, 1.704888, 0.017542, 6.497 }, HF = { "H", "F", 4138.385, 89.943, 20.95371, 0.79337, 5.869 },
    HCl = { "H", "Cl", 2990.925, 52.800, 10.5933, 0.306999, 4.434 }, F2 = { "F", "F", 916.929, 11.322, 0.889294, 0.012595, 1.602 },
    Cl2 = { "Cl", "Cl", 559.751, 2.694, 0.24415, 0.001516, 2.479 }, I2 = { "I", "I", 214.502, 0.6147, 0.037372, 0.0001138, 1.542 },
    Li2 = { "Li", "Li", 351.407, 2.583, 0.67253, 0.007046, 1.046 }, Na2 = { "Na", "Na", 159.086, 0.7087, 0.154735, 0.000864, 0.720 } }
  -- Masse des haeufigsten Isotops genaehert durch die Massenzahl
  local main = { H = 1.00783, Li = 7.016, C = 12, N = 14.0031, O = 15.9949, F = 18.9984, Na = 22.9898, Cl = 34.9689, I = 126.9045 }
  function T.diatomic(name)
    local x = const[name]
    if not x then T.warn("Molekuel '" .. tostring(name) .. "' nicht in der Tabelle (H2, N2, O2, F2, Cl2, I2, Li2, Na2, CO, NO, HF, HCl)") x = const.H2 name = "H2" end
    local m1, m2 = main[x[1]], main[x[2]]
    local M = { name = name, A = x[1], C = x[2], we = x[3], wx = x[4], B = x[5], ae = x[6], D0 = x[7], mu = m1 * m2 / (m1 + m2) * u }
    M.De = M.D0 + cm * (M.we / 2 - M.wx / 4)
    M.re = sqrt(h / (8 * pi * pi * c * M.mu * M.B * 100)) * 1e12
    local w = 2 * pi * c * M.we * 100
    M.k = M.mu * w * w
    M.a = w * sqrt(M.mu / (2 * M.De * e)) * 1e-12
    return M
  end
  function T.term(M, v, J)
    return M.we * (v + 0.5) - M.wx * (v + 0.5) ^ 2 + (M.B - M.ae * (v + 0.5)) * J * (J + 1)
  end
  local function chem(s)                                          -- H2 -> \mathrm{H_2}
    local a, q = s:match("^(.-)([%+%-])$")
    if not a then a, q = s, "" end
    local b, n = a:match("^(%u%l?2)(%d)$")                          -- O22-: zweifach geladen
    if b and q ~= "" then a, q = b, n .. q end
    return "\\mathrm{" .. a:gsub("(%d+)", "_{%1}") .. "}" .. (q ~= "" and "^{" .. q .. "}" or "")
  end
  T.chem = chem
  local function lab(C, style, p, s) if C.m.labels ~= "none" and C.m.labels ~= "false" then C.o:node(style, p, s) end end

  ----------------------------------------------------------------------
  -- Bindungen: Ueberlagerung zweier Orbitale, Ionenbindung im Schalenmodell
  ----------------------------------------------------------------------
  local function orbital(kind, side)
    -- Slater-artige Orbitale; p-Lappen, der zum Partner zeigt, ist positiv
    if kind == "s" then return function(x, y) return exp(-1.1 * sqrt(x * x + y * y)) end end
    if kind == "p" then return function(x, y) return -side * 1.35 * x * exp(-1.25 * sqrt(x * x + y * y)) end end
    return function(x, y) return 1.35 * y * exp(-1.25 * sqrt(x * x + y * y)) end
  end
  T.known.atomBond = { "show;distance;labels;names;size" }
  function T.cmd.atomBond(q, m, C, args)
    local o = C.o
    local s = args[1] ~= "" and args[1] or "s-s"
    local A, B = s:match("^(%a+)%s*>%s*(%a+)$")
    if A then
      -- Ionenbindung: Atom A gibt seine Aussenelektronen an B ab
      local a, b = T.species(A), T.species(B)
      local na, nb = E.valence(a.z), 8 - E.valence(b.z)
      if na < 1 or na > 3 or nb < 1 or nb > 3 then T.warn("\\atomBond: " .. s .. " ist keine einfache Ionenbindung") return end
      if na % nb ~= 0 and nb % na ~= 0 then T.warn("\\atomBond: fuer " .. s .. " passen die Elektronenzahlen nicht zu einem Paar") end
      local n = min(na, nb)
      local function ion(name, k, sg) return name .. (k > 1 and k .. sg or sg) end
      local r = T.num(m.size, 1.3)
      local function put(x, name)
        o:emit(("\\begin{scope}[shift={(%.3f,0)}]"):format(x))
        local cm2 = { nucleus = "symbol", valence = "true", caption = "none", size = tostring(r), name = C.name .. "-" .. floor(x * 10) }
        local C2 = T.context(q, cm2, "")
        C2.o, C2.name = o, cm2.name
        T.cmd.atomDraw(q, cm2, C2, { name })
        o:emit("\\end{scope}")
        o:track(x - r, -r) o:track(x + r, r)
      end
      local d = 2 * r + 0.7
      put(0, A) put(d, B)
      o:emit(("\\draw[atom electron transfer] (%.3f,%.3f) to[bend left=35] (%.3f,%.3f);"):format(0.45 * r, r * 0.95, d - 0.45 * r, r * 0.95))
      lab(C, "atom text, anchor=south", { d / 2, r * 1.3 }, T.math(n .. "\\,\\mathrm e^-"))
      local x = d + r + 0.35
      o:line("atom bond arrow", { x, 0 }, { x + 0.9, 0 })
      x = x + 0.9 + 0.35 + r
      put(x, ion(A, n, "+")) put(x + 2 * r + 0.25, ion(B, n, "-"))
      for _, z in ipairs { { 0, A }, { d, B }, { x, ion(A, n, "+") }, { x + 2 * r + 0.25, ion(B, n, "-") } } do
        lab(C, "atom caption, anchor=north", { z[1], -r - 0.12 }, T.math(T.symbol(T.species(z[2]), { mass = false, number = false })))
      end
      return
    end
    local a, b = s:match("^(%a+)%-(%a+)$")
    local kinds = { s = "s", p = "p", pi = "pi" }
    if s == "pi" then a, b = "pi", "pi" end
    if not kinds[a or ""] or not kinds[b or ""] or (a == "pi") ~= (b == "pi") then T.warn("\\atomBond{" .. s .. "}: erwartet s-s, s-p, p-p, pi oder eine Ionenbindung wie Na>Cl") a, b = "s", "s" end
    local R = T.num(m.distance, (a == "s" and b == "s") and 1.6 or a == "pi" and 1.7 or 2.4) / 2
    local fa, fb = orbital(a, -1), orbital(b, 1)
    local k = T.num(m.size, 0.62)
    local level = 0.2
    local X, Y = R + 3.4, 3.2
    local function picture(x0, y0, f, node)
      for j = 1, 2 do
        local sg = j == 1 and 1 or -1
        for _, L in ipairs(D.contour(function(x, y) return sg * f(x, y) - level end, -X, X, -Y, Y, 90, 70)) do
          local P = {} for i, p in ipairs(L) do P[i] = { x0 + k * p[1], y0 + k * p[2] } end
          o:poly("atom lobe, atom " .. (sg > 0 and "plus" or "minus") .. " lobe", P, true)
        end
      end
      if node == "vertical" then o:line("atom orbital plane", { x0, y0 - 1.35 }, { x0, y0 + 1.35 }) end
      if node == "horizontal" then o:line("atom orbital plane", { x0 - k * (R + 1.6), y0 }, { x0 + k * (R + 1.6), y0 }) end
      for z = -1, 1, 2 do o:node("atom nucleus point", { x0 + z * k * R, y0 }, "") end
    end
    local show = m.show or "all"
    local anti = function(x, y) return 1.05 * (fa(x + R, y) - fb(x - R, y)) end
    local bond = function(x, y) return 0.72 * (fa(x + R, y) + fb(x - R, y)) end
    local sym = a == "pi" and "\\pi" or "\\sigma"
    local names = T.list(m.names)
    local w = k * (2 * R + 4.6)
    local function one(x, y, which)
      picture(x, y, which == "bonding" and bond or anti, which == "antibonding" and (a == b and "vertical" or "none") or a == "pi" and "horizontal" or nil)
      lab(C, "atom text, anchor=north", { x, y - 1.5 }, (which == "bonding" and (names[1] or T.math(sym) .. T.say(C, ", bindend", ", bonding")) or names[2] or T.math(sym .. "^*") .. T.say(C, ", antibindend", ", antibonding")))
    end
    if show == "bonding" or show == "antibonding" then one(0, 0, show) return end
    if show ~= "all" and show ~= "both" then T.warn("show=" .. show .. " unbekannt (all, both, bonding, antibonding)") end
    local x = 0
    if show == "all" then
      -- getrennte Orbitale: jedes fuer sich
      for z = -1, 1, 2 do
        local f, sd = z < 0 and fa or fb, z
        local x0 = z * k * (R + 1.0)
        for j = 1, 2 do
          local sg = j == 1 and 1 or -1
          for _, L in ipairs(D.contour(function(p, r) return sg * f(p, r) - level end, -3.2, 3.2, -3.2, 3.2, 70, 70)) do
            local P = {} for i, p in ipairs(L) do P[i] = { x0 + k * p[1], k * p[2] } end
            o:poly("atom lobe, atom " .. (sg > 0 and "plus" or "minus") .. " lobe", P, true)
          end
        end
        o:node("atom nucleus point", { x0, 0 }, "")
        lab(C, "atom text, anchor=north", { x0, -1.5 }, T.math("\\mathrm{" .. ((z < 0 and a or b) == "s" and "s" or "p") .. "}"))
      end
      o:line("atom bond arrow", { w / 2 + 0.5, 0.35 }, { w / 2 + 1.35, 1.0 }) o:line("atom bond arrow", { w / 2 + 0.5, -0.35 }, { w / 2 + 1.35, -1.0 })
      x = w + 1.6
    end
    one(x, 1.85, "antibonding") one(x, -1.85, "bonding")
  end

  ----------------------------------------------------------------------
  -- Molekuelorbital-Schema
  ----------------------------------------------------------------------
  -- Hoehen der Valenzorbitale (Skizze): Stoff -> linke Atomorbitale, rechte, MO {Name, Hoehe, Entartung, Art 1 bindend, -1 antibindend, 0}
  local valence = { H = 1, He = 2, Li = 1, Be = 2, B = 3, C = 4, N = 5, O = 6, F = 7, Ne = 8 }
  local function scheme(a, b)
    if (a == "H" or a == "He") and (b == "H" or b == "He") then
      return { { "1\\mathrm s", 0, 1 } }, { { "1\\mathrm s", 0, 1 } }, { { "\\sigma", -1, 1, 1 }, { "\\sigma^*", 1.15, 1, -1 } }
    end
    if a == "H" then                                              -- HF: s des Wasserstoffs mit p_z
      return { { "1\\mathrm s", 1.0, 1 } }, { { "2\\mathrm s", -2.2, 1 }, { "2\\mathrm p", 0, 3 } }, { { "2\\mathrm s", -2.2, 1, 0 }, { "\\sigma", -0.75, 1, 1 }, { "\\pi", 0, 2, 0 }, { "\\sigma^*", 1.9, 1, -1 } }
    end
    local shift = max(0, valence[b] - valence[a]) * 0.22
    local light = valence[a] + valence[b] <= 10                    -- bis N2 liegt sigma ueber pi
    local mo = { { "\\sigma_{\\mathrm s}", -2.9, 1, 1 }, { "\\sigma_{\\mathrm s}^*", -1.55, 1, -1 } }
    if light then mo[3], mo[4] = { "\\pi", -0.45, 2, 1 }, { "\\sigma_{\\mathrm p}", 0.15, 1, 1 } else mo[3], mo[4] = { "\\sigma_{\\mathrm p}", -0.55, 1, 1 }, { "\\pi", 0.05, 2, 1 } end
    mo[5], mo[6] = { "\\pi^*", 1.6, 2, -1 }, { "\\sigma_{\\mathrm p}^*", 2.5, 1, -1 }
    return { { "2\\mathrm s", -2.2, 1 }, { "2\\mathrm p", 0.8, 3 } }, { { "2\\mathrm s", -2.2 - shift, 1 }, { "2\\mathrm p", 0.8 - shift, 3 } }, mo
  end
  local function fill(L, n)                                        -- von unten, Hundsche Regel; liefert je Platz 0, 1, 2
    local r = {}
    for i, l in ipairs(L) do
      local g = l[3]
      local k = min(n, 2 * g)
      n = n - k
      r[i] = {}
      for j = 1, g do r[i][j] = (k >= j and 1 or 0) + (k >= g + j and 1 or 0) end
    end
    return r, n
  end
  -- "O2+", "CO", "HF", "He2" -> Atome, Ladung
  function T.moleculeparts(s)
    local base, q = s:match("^(.-)(%d?[%+%-])$")
    base = base or s
    local ch = 0
    if q then ch = (tonumber(q:match("%d")) or 1) * (q:find("-", 1, true) and -1 or 1) end
    if base:match("^%u%l?2%d?$") and s:match("^%u%l?2%d?[%+%-]$") and q and #q > 1 then base, ch = s:match("^(%u%l?2)"), ch end
    if q and not base:match("^%u%l?%u%l?$") and not base:match("2$") then base = base .. q:match("%d") ch = q:find("-", 1, true) and -1 or 1 end   -- O2+ : die 2 gehoert zur Formel
    local a = base:match("^(%u%l?)2$")
    if a then return a, a, ch end
    local x, y = base:match("^(%u%l?)(%u%l?)$")
    return x, y, ch
  end
  function T.bondorder(s)
    local a, b, ch = T.moleculeparts(s)
    if not a or not valence[a] or not valence[b] then return nil end
    if valence[a] > valence[b] and b ~= "H" or b == "H" and a ~= "H" then a, b = b, a end
    if a == "H" and b ~= "H" and b ~= "He" and valence[b] < 5 then return nil end   -- LiH, CH: anderes Schema
  local la, lb, mo = scheme(a, b)
    local n = valence[a] + valence[b] - ch
    local occ, rest = fill(mo, n)
    if rest > 0 then return nil end
    local z, single = 0, 0
    for i, l in ipairs(mo) do for _, x in ipairs(occ[i]) do z = z + x * l[4] if x == 1 then single = single + 1 end end end
    return z / 2, single, n
  end
  T.known.atomMolecularLevels = { "labels;height;width;blank;electrons;order;stages" }
  function T.cmd.atomMolecularLevels(q, m, C, args)
    local o = C.o
    local s = args[1] ~= "" and args[1] or "H2"
    local a, b, ch = T.moleculeparts(s)
    if not a or not valence[a] or not valence[b] or not T.bondorder(s) then T.warn("Molekuel '" .. s .. "' nicht moeglich (zwei Atome von H bis Ne, etwa H2, He2+, N2, O2, CO, NO, HF)") return end
    if valence[a] > valence[b] and b ~= "H" or b == "H" and a ~= "H" then a, b = b, a end
    local LA, LB, MO = scheme(a, b)
    local small = #MO == 2
    local w, hh = T.num(m.width, 7), T.num(m.height, small and 3.2 or 6)
    local span = small and 2.6 or 6.2
    local sc = hh / span
    local bw = 0.34
    local blank = T.flag(m.blank) and not C.solutions
    local red = T.flag(m.blank) and ", atom solution arrow" or ""
    C.staged = T.flag(m.stages, true)
    local pos = {}
    local function boxes(x, l, occ, style)
      local y, g = l[2] * sc, l[3]
      local x1 = x - g * bw / 2 - (g - 1) * 0.04
      for j = 1, g do
        local z = x1 + (j - 1) * (bw + 0.08)
        o:line(style, { z, y }, { z + bw, y })
        if m.electrons ~= "false" and not blank then
          for k = 1, occ[j] do
            local p = z + bw / 2 + (k == 1 and -0.07 or 0.07)
            local sg = k == 1 and 1 or -1
            o:line("atom level spin" .. red, { p, y - 0.17 * sg }, { p, y + 0.17 * sg })
          end
        end
      end
      return x1, x1 + g * bw + (g - 1) * 0.08, y
    end
    local xa, xm, xb = 0.12 * w, 0.5 * w, 0.88 * w
    local oa, ob = fill(LA, valence[a]), fill(LB, valence[b])
    local side = {}
    for i, z in ipairs { { xa, LA, oa, "east" }, { xb, LB, ob, "west" } } do
      if C.staged then T.stage(C, 1) end
      side[i] = {}
      for k, l in ipairs(z[2]) do
        local x1, x2, y = boxes(z[1], l, z[3][k], "atom level")
        side[i][k] = { x1, x2, y }
        lab(C, "atom level label, anchor=" .. z[4], { i == 1 and x1 - 0.1 or x2 + 0.1, y }, T.math(l[1]))
      end
    end
    local occ = fill(MO, valence[a] + valence[b] - ch)
    for k, l in ipairs(MO) do
      if C.staged then T.stage(C, k + 1) end
      local x1, x2, y = boxes(xm, l, occ[k], "atom level, atom " .. (l[4] > 0 and "bonding" or l[4] < 0 and "antibonding" or "nonbonding") .. " level")
      -- Verbindungslinien zu den beteiligten Atomorbitalen
      local ia = (small or k <= 2) and 1 or 2
      if a == "H" and not small then ia = l[4] ~= 0 and 1 or nil end
      local ib = small and 1 or a == "H" and (k == 1 and 1 or 2) or (k <= 2 and 1 or 2)
      if ia then o:line("atom correlation line", { side[1][ia][2], side[1][ia][3] }, { x1, y }) end
      if ib then o:line("atom correlation line", { side[2][ib][1], side[2][ib][3] }, { x2, y }) end
      lab(C, "atom level label, anchor=south", { xm, y + 0.17 }, T.math(l[1]))
    end
    o:stage(1)
    local top = MO[#MO][2] * sc + 0.75
    local lo = min(MO[1][2], LB[1][2]) * sc - 0.45
    lab(C, "atom text", { xa, top }, T.math("\\mathrm{" .. a .. "}")) lab(C, "atom text", { xb, top }, T.math("\\mathrm{" .. b .. "}")) lab(C, "atom text", { xm, top }, T.math(chem(s)))
    o:line("atom axis, atom axis arrow", { -0.75, lo }, { -0.75, top }) lab(C, "atom axis label, anchor=south", { -0.75, top }, "$E$")
    if m.order ~= "false" and not blank then
      local z, single = T.bondorder(s)
      lab(C, "atom text, anchor=north" .. (red ~= "" and ", atom solution" or ""), { xm, lo + 0.1 }, T.say(C, "Bindungsordnung ", "bond order ") .. T.math(T.dec(C, ("%g"):format(z))) .. (single > 0 and T.say(C, ", paramagnetisch", ", paramagnetic") or ""))
    end
  end

  ----------------------------------------------------------------------
  -- Potentialkurve, Schwingungen, Rotationen
  ----------------------------------------------------------------------
  T.known.atomMoleculeCurve = { "view;levels;rotation;temperature;labels;width;height;to;grid;harmonic" }
  function T.cmd.atomMoleculeCurve(q, m, C, args)
    local o = C.o
    local M = T.diatomic(args[1] ~= "" and args[1] or "H2")
    local v = m.view or "curve"
    if v == "curve" then
      local r2 = T.num(m.to, M.re * 1 + 5.2 / M.a)
      local r1 = M.re - 1.05 / M.a
      local function pot(r) return M.De * ((1 - exp(-M.a * (r - M.re))) ^ 2 - 1) end
      local X, Y = T.axes(C, { x1 = max(0, floor(r1 / 10) * 10), x2 = r2, y1 = -1.25 * M.De, y2 = 0.45 * M.De, w = T.num(m.width, 7), h = T.num(m.height, 5), bottom = true, grid = T.flag(m.grid), x = "$r$ in pm", y = "$E$ in eV" })
      local x0 = max(0, floor(r1 / 10) * 10)
      local w = X(r2)
      o:line("atom limit", { 0, Y(0) }, { w, Y(0) })
      local function curve(style, f)
        local L = {}
        for i = 0, 400 do local r = x0 + (r2 - x0) * i / 400 local z = f(r) if z <= 0.45 * M.De then L[#L + 1] = { X(r), Y(z) } end end
        o:poly(style, L)
      end
      if T.flag(m.harmonic) then curve("atom harmonic curve", function(r) return M.De * ((M.a * (r - M.re)) ^ 2 - 1) end) end
      curve("atom molecule curve", pot)
      -- Schwingungsniveaus zwischen den Umkehrpunkten
      local vmax = floor(M.we / 2 / M.wx - 0.5)
      local n = m.levels == "all" and vmax + 1 or T.int(m.levels, 5, 0, 200)
      for k = 0, min(n - 1, vmax) do
        T.stage(C, 2 + k)
        local G = cm * T.term(M, k, 0)
        if G < M.De then
          local g = sqrt(G / M.De)
          local a1, a2 = M.re - math.log(1 + g) / M.a, M.re - math.log(1 - g) / M.a
          o:line("atom level dense, atom vibration level", { X(a1), Y(G - M.De) }, { X(min(a2, r2)), Y(G - M.De) })
          if n <= 6 and (k == 0 or n > 1) and Y(cm * T.term(M, 1, 0)) - Y(cm * T.term(M, 0, 0)) > 0.24 then lab(C, "atom tick label, anchor=west", { X(a2) + 0.04, Y(G - M.De) }, T.math("v=" .. k)) end
        end
      end
      o:stage(1)
      o:line("atom label line", { X(M.re), 0 }, { X(M.re), Y(-M.De) })
      lab(C, "atom axis label, anchor=south west", { X(M.re) + 0.03, 0.02 }, T.math("r_\\mathrm e=" .. T.sig(C, M.re, 4) .. "\\,\\mathrm{pm}"))
      local xd = 0.86 * w
      local z0 = cm * T.term(M, 0, 0) - M.De
      o:line("atom extent", { X(M.re + 3.5 / M.a), Y(0) }, { X(M.re + 3.5 / M.a), Y(z0) })
      if n > 0 then o:line("atom label line", { X(M.re), Y(z0) }, { X(M.re + 3.6 / M.a), Y(z0) }) end
      lab(C, "atom axis label, anchor=west", { X(M.re + 3.5 / M.a) + 0.03, Y(0.55 * z0) }, T.math("D_0=" .. T.sig(C, M.D0, 3) .. "\\,\\mathrm{eV}"))
      lab(C, "atom text, anchor=north east", { w, Y(0.45 * M.De) }, T.math(chem(M.name)))
      return
    end
    local Jm = T.int(m.rotation, 4, 1, 12)
    if v == "levels" then
      -- Rotationsniveaus von v = 0 und v = 1 mit P- und R-Zweig
      local w, hh = T.num(m.width, 7.5), T.num(m.height, 6)
      local g = 0.36 * hh / (Jm * (Jm + 1))
      local base = { 0, 0.58 * hh }
      local function y(k, J) return base[k + 1] + g * J * (J + 1) end
      for k = 0, 1 do
        for J = 0, Jm do
          o:line("atom level", { 0, y(k, J) }, { w, y(k, J) })
          if J > 0 or true then lab(C, "atom tick label, anchor=west", { w + 0.06, y(k, J) + (J == 0 and -0.06 or J == 1 and 0.05 or 0) }, T.math("J=" .. J)) end
        end
        lab(C, "atom level label, anchor=east", { -0.1, y(k, Jm) * 0.5 + base[k + 1] * 0.5 }, T.math("v=" .. k))
      end
      local n = 2 * Jm
      local step = (w - 0.4) / n
      local i = 0
      for J = Jm, 1, -1 do i = i + 1 local x = 0.2 + step * (i - 0.5) o:line("atom transition, atom branch arrow, atom p branch", { x, y(0, J) }, { x, y(1, J - 1) }) end
      for J = 0, Jm - 1 do i = i + 1 local x = 0.2 + step * (i - 0.5) o:line("atom transition, atom branch arrow, atom r branch", { x, y(0, J) }, { x, y(1, J + 1) }) end
      lab(C, "atom text, anchor=north", { 0.2 + step * Jm / 2, -0.12 }, T.say(C, "P-Zweig", "P branch") .. " ($\\Delta J=-1$)")
      lab(C, "atom text, anchor=north", { 0.2 + step * Jm * 1.5, -0.12 }, T.say(C, "R-Zweig", "R branch") .. " ($\\Delta J=+1$)")
      return
    elseif v ~= "spectrum" then T.warn("view=" .. v .. " unbekannt (curve, levels, spectrum)") return end
    if M.A == M.C then T.warn("view=spectrum: " .. M.name .. " hat kein Dipolmoment und absorbiert kein Infrarot") return end
    -- Absorptionsbande 0 -> 1: Linien J -> J-1, J+1 mit Boltzmann-Besetzung
    local t = T.num(m.temperature, 300)
    local L, top, lo, hi = {}, 0, math.huge, 0
    local G0 = T.term(M, 0, 0)
    for J = 0, 40 do
      local N = (2 * J + 1) * exp(-(T.term(M, 0, J) - G0) * cm * e / (kB * t))
      for _, d in ipairs { -1, 1 } do
        if J + d >= 0 then
          local nu = T.term(M, 1, J + d) - T.term(M, 0, J)
          local I = N * (d < 0 and J or J + 1) / (2 * J + 1)
          L[#L + 1] = { nu, I, d, J } top = max(top, I)
        end
      end
    end
    for _, l in ipairs(L) do if l[2] > 0.015 * top then lo, hi = min(lo, l[1]), max(hi, l[1]) end end
    local pad = 0.06 * (hi - lo)
    local X, Y = T.axes(C, { x1 = lo - pad, x2 = hi + pad, y1 = 0, y2 = 1.1, w = T.num(m.width, 9), h = T.num(m.height, 3.5), yticks = false, x = "$\\tilde\\nu$ in $\\mathrm{cm^{-1}}$", y = T.say(C, "Absorption", "absorption") })
    for _, l in ipairs(L) do
      if l[2] > 0.015 * top then
        o:line("atom absorption line, atom " .. (l[3] < 0 and "p" or "r") .. " branch", { X(l[1]), 0 }, { X(l[1]), Y(l[2] / top) })
      end
    end
    lab(C, "atom text, anchor=south", { X(T.term(M, 1, 0) - G0 - (hi - lo) * 0.25), Y(1.02) }, "P") lab(C, "atom text, anchor=south", { X(T.term(M, 1, 0) - G0 + (hi - lo) * 0.25), Y(1.02) }, "R")
    lab(C, "atom text, anchor=south", { X(hi + pad) - 0.4, Y(0.9) }, T.math(chem(M.name)))
  end

  ----------------------------------------------------------------------
  -- raeumlicher Bau: Kugeln und Staebe
  ----------------------------------------------------------------------
  local t = 1 / sqrt(3)
  local function bent(a, l, x) a = rad(a / 2) return { { x, { l * sin(a), 0, -l * cos(a) } }, { x, { -l * sin(a), 0, -l * cos(a) } } } end
  local function pyramid(a, l, x)                                  -- drei Bindungen mit Winkel a
    local s = sin(rad(a / 2)) * 2 / sqrt(3)
    local z = sqrt(1 - s * s)
    local r = {}
    for i = 0, 2 do r[i + 1] = { x, { l * s * cos(rad(120 * i + 90)), l * s * sin(rad(120 * i + 90)), -l * z } } end
    return r
  end
  local tetra = { { 0, 0, 1 }, { sqrt(8 / 9), 0, -1 / 3 }, { -sqrt(2 / 9), sqrt(2 / 3), -1 / 3 }, { -sqrt(2 / 9), -sqrt(2 / 3), -1 / 3 } }
  -- Mitte, Bindungen {Atom, Lage in pm, Ordnung}, freie Elektronenpaare, Winkel (Text); Laengen gerundet
  local function build(name)
    local M = { C = {}, L = {} }
    local function star(center, list) M.C[1] = { center, { 0, 0, 0 } } for i, x in ipairs(list) do M.C[i + 1] = { x[1], x[2] } M.L[i] = { 1, i + 1, x[3] or 1 } end end
    if name == "CH4" or name == "CCl4" or name == "SiH4" or name == "NH4+" then
      local x = ({ CH4 = { "C", "H", 109 }, CCl4 = { "C", "Cl", 177 }, SiH4 = { "Si", "H", 148 }, ["NH4+"] = { "N", "H", 103 } })[name]
      local r = {} for i, p in ipairs(tetra) do r[i] = { x[2], { p[1] * x[3], p[2] * x[3], p[3] * x[3] } } end
      star(x[1], r) M.angle = { 1, 2, 109.5 }
    elseif name == "NH3" then star("N", pyramid(106.7, 101, "H")) M.angle = { 1, 2, 106.7 } M.pairs = { { 0, 0, 1 } }
    elseif name == "H2O" or name == "H2S" then
      local a, l = name == "H2O" and 104.5 or 92.1, name == "H2O" and 96 or 134
      star(name == "H2O" and "O" or "S", bent(a, l, "H")) M.angle = { 1, 2, a } M.pairs = { { 0, 0.82, 0.57 }, { 0, -0.82, 0.57 } } M.flat = true
    elseif name == "SO2" then star("S", bent(119.3, 143, "O")) M.L[1][3], M.L[2][3] = 2, 2 M.angle = { 1, 2, 119.3 } M.pairs = { { 0, 0, 1 } } M.flat = true
    elseif name == "CO2" then star("C", { { "O", { 116, 0, 0 }, 2 }, { "O", { -116, 0, 0 }, 2 } }) M.angle = { 1, 2, 180 } M.flat = true
    elseif name == "HCN" then star("C", { { "H", { -107, 0, 0 } }, { "N", { 116, 0, 0 }, 3 } }) M.angle = { 1, 2, 180 } M.flat = true
    elseif name == "BF3" then star("B", { { "F", { 0, 0, 131 } }, { "F", { 131 * 0.866, 0, -65.5 } }, { "F", { -131 * 0.866, 0, -65.5 } } }) M.angle = { 1, 2, 120 } M.flat = true
    elseif name == "PCl5" then star("P", { { "Cl", { 0, 0, 214 } }, { "Cl", { 0, 0, -214 } }, { "Cl", { 202, 0, 0 } }, { "Cl", { -101, 175, 0 } }, { "Cl", { -101, -175, 0 } } }) M.angle = { 1, 3, 90 }
    elseif name == "SF6" then star("S", { { "F", { 156, 0, 0 } }, { "F", { -156, 0, 0 } }, { "F", { 0, 156, 0 } }, { "F", { 0, -156, 0 } }, { "F", { 0, 0, 156 } }, { "F", { 0, 0, -156 } } }) M.angle = { 5, 3, 90 }
    elseif name == "C2H2" then M.C = { { "C", { -60, 0, 0 } }, { "C", { 60, 0, 0 } }, { "H", { -166, 0, 0 } }, { "H", { 166, 0, 0 } } } M.L = { { 1, 2, 3 }, { 1, 3, 1 }, { 2, 4, 1 } } M.flat = true
    elseif name == "C2H4" then
      M.C = { { "C", { -67, 0, 0 } }, { "C", { 67, 0, 0 } } } M.L = { { 1, 2, 2 } }
      for _, s in ipairs { -1, 1 } do for _, z in ipairs { -1, 1 } do M.C[#M.C + 1] = { "H", { s * (67 + 109 * cos(rad(58.6))), 0, z * 109 * sin(rad(58.6)) } } M.L[#M.L + 1] = { s < 0 and 1 or 2, #M.C, 1 } end end
      M.flat = true
    elseif name == "C2H6" then
      M.C = { { "C", { -77, 0, 0 } }, { "C", { 77, 0, 0 } } } M.L = { { 1, 2, 1 } }
      for i, s in ipairs { -1, 1 } do for k = 0, 2 do local w = rad(120 * k + 60 * i) M.C[#M.C + 1] = { "H", { s * (77 + 109 / 3), 109 * sqrt(8) / 3 * cos(w), 109 * sqrt(8) / 3 * sin(w) } } M.L[#M.L + 1] = { i, #M.C, 1 } end end
    elseif name == "C6H6" then
      for k = 0, 5 do local w = rad(60 * k) M.C[k + 1] = { "C", { 140 * cos(w), 0, 140 * sin(w) } } M.C[k + 7] = { "H", { 249 * cos(w), 0, 249 * sin(w) } } M.L[#M.L + 1] = { k + 1, (k + 1) % 6 + 1, k % 2 + 1 } M.L[#M.L + 1] = { k + 1, k + 7, 1 } end
      M.flat = true
    elseif const[name] then
      local x = const[name]
      local r = T.diatomic(name).re
      M.C = { { x[1], { -r / 2, 0, 0 } }, { x[2], { r / 2, 0, 0 } } } M.L = { { 1, 2, max(1, min(3, floor((T.bondorder(name) or 1)))) } } M.flat = true
    else return nil end
    return M
  end
  local radius = { H = 0.62, C = 1, N = 0.95, O = 0.92, F = 0.88, B = 1, Si = 1.2, P = 1.15, S = 1.15, Cl = 1.15, I = 1.5, Li = 1.3, Na = 1.45 }
  local vdw = { H = 110, C = 170, N = 155, O = 152, F = 147, B = 192, Si = 210, P = 180, S = 180, Cl = 175, I = 198, Li = 182, Na = 227 }
  T.known.atomMolecule = { "view;style;pairs;labels;angle;size;caption;symbols" }
  function T.cmd.atomMolecule(q, m, C, args)
    local o = C.o
    local name = args[1] ~= "" and args[1] or "H2O"
    local M = build(name)
    if not M then T.warn("Molekuel '" .. name .. "' unbekannt (H2O, NH3, CH4, CO2, SO2, H2S, HCN, BF3, PCl5, SF6, CCl4, SiH4, NH4+, C2H2, C2H4, C2H6, C6H6, zweiatomige)") return end
    -- Blick entlang der y-Achse; das Auge steht bei flachen Molekuelen genau davor
    local az, el = View.angles(m.view, (M.flat and not (T.flag(m.pairs) and #(M.pairs or {}) == 2)) and -90 or -62, M.flat and not T.flag(m.pairs) and 0 or 12)
    local W = View.new { az = az, el = el, scale = T.num(m.size, 1) * 0.013 }
    local st = m.style or "sticks"
    if st ~= "sticks" and st ~= "space" then T.warn("style=" .. st .. " unbekannt (sticks, space)") st = "sticks" end
    local L = {}
    local function P(p) local x, y = W.proj(p) return { x, y } end
    local rr = T.num(m.size, 1) * 0.27
    for i, a in ipairs(M.C) do L[#L + 1] = { d = W.depth(a[2]), atom = a, r = st == "space" and vdw[a[1]] * 0.013 * 0.62 * T.num(m.size, 1) or rr * radius[a[1]] } end
    if st == "sticks" then
      for _, b in ipairs(M.L) do
        local p, z = M.C[b[1]][2], M.C[b[2]][2]
        L[#L + 1] = { d = min(W.depth(p), W.depth(z)) + 0.01, bond = b, p = p, z = z }
      end
    end
    if T.flag(m.pairs) then for _, x in ipairs(M.pairs or {}) do L[#L + 1] = { d = W.depth { x[1] * 60, x[2] * 60, x[3] * 60 }, pair = x } end end
    table.sort(L, function(x, y) if x.d ~= y.d then return x.d < y.d end return x.bond and not y.bond or false end)
    for _, x in ipairs(L) do
      if x.atom then
        local p = P(x.atom[2])
        o:emit(("\\path[atom ball, atom ball %s] %s circle[radius=%.3f];"):format(x.atom[1], o:co(p), x.r))
        o:track(p[1] - x.r, p[2] - x.r) o:track(p[1] + x.r, p[2] + x.r)
        if m.symbols ~= "false" then o:node("atom ball symbol, atom ball symbol " .. x.atom[1], p, T.math("\\mathrm{" .. x.atom[1] .. "}")) end
      elseif x.bond then
        local a, b = P(x.p), P(x.z)
        local dx, dy = b[1] - a[1], b[2] - a[2]
        local l = sqrt(dx * dx + dy * dy)
        if l > 1e-6 then
          for k = 1, x.bond[3] do
            local s = (k - (x.bond[3] + 1) / 2) * 0.13 * T.num(m.size, 1)
            local u1, u2 = -dy / l * s, dx / l * s
            o:line("atom stick", { a[1] + u1, a[2] + u2 }, { b[1] + u1, b[2] + u2 })
          end
        end
      else
        local x1 = x.pair
        local a, b = P { 0, 0, 0 }, P { x1[1] * 85, x1[2] * 85, x1[3] * 85 }
        local w = deg(math.atan(b[2] - a[2], b[1] - a[1]))
        o:emit(("\\path[atom electron pair, rotate around={%.2f:%s}] %s ellipse[x radius=%.3f, y radius=%.3f];"):format(w, o:co(b), o:co(b), 0.42 * T.num(m.size, 1), 0.24 * T.num(m.size, 1)))
        o:track(b[1] - 0.45, b[2] - 0.45) o:track(b[1] + 0.45, b[2] + 0.45)
        for z = -1, 1, 2 do local f = rad(w + 90) o:node("atom electron", { b[1] + 0.09 * z * cos(f), b[2] + 0.09 * z * sin(f) }, "") end
      end
    end
    local below = 0
    -- Winkel zwischen zwei Bindungen, als Bogen auf der Ebene der Bindungen
    if M.angle and T.flag(m.angle, true) and st == "sticks" then
      local a, b = M.C[M.angle[1] + 1][2], M.C[M.angle[2] + 1][2]
      local function unit(p) local n = sqrt(p[1] ^ 2 + p[2] ^ 2 + p[3] ^ 2) return { p[1] / n, p[2] / n, p[3] / n } end
      a, b = unit(a), unit(b)
      local w = acos(max(-1, min(1, a[1] * b[1] + a[2] * b[2] + a[3] * b[3])))
      local z = w > 3.14 and { 0, 0, 1 } or nil
      local n = z or unit { b[1] - a[1] * cos(w), b[2] - a[2] * cos(w), b[3] - a[3] * cos(w) }
      local R, Q = 58, {}
      for i = 0, 24 do local f = w * i / 24 Q[#Q + 1] = P { R * (a[1] * cos(f) + n[1] * sin(f)), R * (a[2] * cos(f) + n[2] * sin(f)), R * (a[3] * cos(f) + n[3] * sin(f)) } end
      o:poly("atom bond angle", Q)
      local f = w / 2
      local r = R + 30
      local at = P { r * (a[1] * cos(f) + n[1] * sin(f)), r * (a[2] * cos(f) + n[2] * sin(f)), r * (a[3] * cos(f) + n[3] * sin(f)) }
      below = at[2] - 0.15
      lab(C, "atom angle label", at, T.math(T.dec(C, ("%g"):format(M.angle[3])) .. "^\\circ"))
    end
    if m.caption and m.caption ~= "none" then
      local lo = min(0, below)
      for _, x in ipairs(L) do if x.atom then lo = min(lo, P(x.atom[2])[2] - x.r) end end
      o:node("atom caption, anchor=north", { 0, lo - 0.12 }, m.caption == true and T.math(chem(name)) or T.K.stripbraces(m.caption))
    end
  end

  ----------------------------------------------------------------------
  -- Rechenwege
  ----------------------------------------------------------------------
  local S = T.stepkinds
  -- \atomSteps[quantity=bond order]{O2}{}
  S["bond order"] = function(C, name)
    local z = T.bondorder(name)
    if not z then T.warn("Molekuel '" .. name .. "' nicht moeglich") return {} end
    local a, b, ch = T.moleculeparts(name)
    if valence[a] > valence[b] and b ~= "H" or b == "H" and a ~= "H" then a, b = b, a end
    local _, _, mo = scheme(a, b)
    local occ = fill(mo, valence[a] + valence[b] - ch)
    local p, n = 0, 0
    for i, l in ipairs(mo) do for _, x in ipairs(occ[i]) do if l[4] > 0 then p = p + x elseif l[4] < 0 then n = n + x end end end
    return { { "\\text{BO}", "\\tfrac12(N_\\text{" .. T.say(C, "bindend", "bonding") .. "}-N_\\text{" .. T.say(C, "antibindend", "antibonding") .. "})=\\tfrac12(" .. p .. "-" .. n .. ")", T.dec(C, ("%g"):format(z)), rel2 = "=" } }
  end
  -- Kraftkonstante aus der Schwingung
  function S.vibration(C, name, what, p)
    local M = T.diatomic(name)
    return { { "\\mu", "\\dfrac{m_1m_2}{m_1+m_2}", T.sig(C, M.mu, p) .. "\\,\\mathrm{kg}" }, { "f", "c\\cdot\\tilde\\nu_\\mathrm e=c\\cdot" .. T.sig(C, M.we, 4) .. "\\,\\mathrm{cm^{-1}}", T.hertz(C, c * M.we * 100, p) },
      { "k", "\\mu\\,(2\\pi f)^2", T.sig(C, M.k, p) .. "\\,\\mathrm{N/m}" }, { "E_0", "\\tfrac12hf", T.electronvolt(C, cm * M.we / 2, p) } }
  end
  -- Bindungslaenge aus der Rotationskonstante
  function S.rotation(C, name, what, p)
    local M = T.diatomic(name)
    return { { "\\mu", "\\dfrac{m_1m_2}{m_1+m_2}", T.sig(C, M.mu, p) .. "\\,\\mathrm{kg}" }, { "r", "\\sqrt{\\dfrac{h}{8\\pi^2c\\,\\mu B}},\\quad B=" .. T.sig(C, M.B, 4) .. "\\,\\mathrm{cm^{-1}}", T.sig(C, M.re, p) .. "\\,\\mathrm{pm}" } }
  end
end
