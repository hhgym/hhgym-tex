-- hhgym-quantum-statistics.lua -- Bibliothek statistics: Teilchen auf Niveaus, Fermi- und Bose-Verteilung, Kondensation, zwei gleiche Photonen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local exp, sqrt, max, min, abs, pi, floor = math.exp, math.sqrt, math.max, math.min, math.abs, math.pi, math.floor
  -- Fermi-Energien in eV (freies Elektronengas, Ashcroft und Mermin)
  T.fermi = { Li = 4.74, Na = 3.24, K = 2.12, Rb = 1.85, Cs = 1.59, Cu = 7.00, Ag = 5.49, Au = 5.53, Be = 14.3, Mg = 7.08, Ca = 4.69, Al = 11.7, Zn = 9.47, Fe = 11.1, Sn = 10.2, Pb = 9.47 }
  local kB = T.O.kB
  -- alle Verteilungen von n Teilchen auf k Niveaus: Listen der Niveaus (0..k-1) je Teilchen
  function T.microstates(kind, n, k, E)
    local r = {}
    local function go(L, sum)
      if #L == n then if not E or sum == E then r[#r + 1] = { table.unpack(L) } end return end
      local a = kind == "distinguishable" and 0 or #L == 0 and 0 or L[#L] + (kind == "fermions" and 1 or 0)
      for i = a, k - 1 do L[#L + 1] = i go(L, sum + i) L[#L] = nil end
    end
    go({}, 0)
    return r
  end
  T.known.quantOccupation = { "levels;energy;kind;labels;columns;size;count" }
  function T.cmd.quantOccupation(q, m, C, args)
    local o = C.o
    local n = T.int(args[1] ~= "" and args[1] or "2", 2, 1, 5)
    local k = T.int(m.levels, 3, 1, 8)
    local E = m.energy and T.num(m.energy)
    local kinds = T.list(m.kind or "distinguishable,bosons,fermions")
    local names = { distinguishable = { "unterscheidbar", "distinguishable" }, bosons = { "Bosonen", "bosons" }, fermions = { "Fermionen", "fermions" } }
    local cols = T.int(m.columns, 10, 1, 30)
    local u = T.num(m.size, 0.38)
    local w, y0 = max(0.75, 0.2 * n + 0.32), 0
    for i, s in ipairs(kinds) do
      if not names[s] then T.warn("kind=" .. s .. " unbekannt (distinguishable, bosons, fermions)")
      else
        T.stage(C, i)
        local L = T.microstates(s, n, k, E)
        if #L > 120 then T.warn("\\quantOccupation: " .. #L .. " Verteilungen, gezeichnet werden 120") end
        T.lab(C, "quant label, anchor=east, align=right", { -0.25, y0 - (k - 1) * u / 2 }, T.say(C, names[s][1], names[s][2]) .. (m.count ~= "false" and "\\\\" .. T.math(tostring(#L)) or ""))
        for j = 1, min(120, #L) do
          local x, y = ((j - 1) % cols) * (w + 0.22), y0 - ((j - 1) // cols) * (k * u + 0.35) - (k - 1) * u
          for l = 0, k - 1 do
            o:line("quant level", { x, y + l * u }, { x + w, y + l * u })
            local P = {}
            for p, z in ipairs(L[j]) do if z == l then P[#P + 1] = p end end
            for c, p in ipairs(P) do
              local at = { x + w / 2 + (c - (#P + 1) / 2) * 0.2, y + l * u + 0.01 }
              if s == "distinguishable" then o:node("quant ball, quant ball " .. ((p - 1) % 5 + 1), at, "") else o:node("quant ball, quant " .. (s == "bosons" and "boson" or "fermion"), at, "") end
            end
          end
        end
        y0 = y0 - max(1, math.ceil(min(120, #L) / cols)) * (k * u + 0.35) - 0.25
      end
    end
  end

  T.known.quantDistribution = { "temperatures;metal;energy;labels;width;height;grid;from;to;states" }
  local dist = { fermi = function(x) return 1 / (exp(min(x, 600)) + 1) end, bose = function(x) return x > 0 and 1 / (exp(min(x, 600)) - 1) or 1e9 end, boltzmann = function(x) return exp(-x) end }
  T.distributions = dist
  function T.cmd.quantDistribution(q, m, C, args)
    local o = C.o
    local k = args[1] ~= "" and args[1] or "compare"
    if k == "compare" then
      local X = T.plane(C, { x1 = T.num(m.from, -3), x2 = T.num(m.to, 4), y1 = 0, y2 = 2.5, w = T.num(m.width, 7), h = T.num(m.height, 4), xstep = 1, ystep = 0.5, grid = T.flag(m.grid), x = "$(E-\\mu)/(k_\\mathrm BT)$", y = "$\\langle n\\rangle$" })
      local G = {}
      for i, s in ipairs { { "fermi", "Fermi-Dirac" }, { "bose", "Bose-Einstein" }, { "boltzmann", "Boltzmann" } } do
        local lo = s[1] == "bose" and math.log(1 + 1 / 2.5) or s[1] == "boltzmann" and -math.log(2.5) or X and nil
        X.plot("quant curve, " .. T.series(i), dist[s[1]], lo, nil, 240)
        G[i] = { "quant curve, " .. T.series(i), s[2] }
      end
      T.legend(C, X.w - 2.2, X.h - 0.1, G)
      return
    end
    if not dist[k] then T.warn("Verteilung '" .. k .. "' unbekannt (compare, fermi, bose, boltzmann)") k = "fermi" end
    local Ts = {}
    for i, s in ipairs(T.list(m.temperatures or (k == "fermi" and "0,1000,3000,10000" or "300,600,1200"))) do Ts[i] = T.q(s, "K", 300) end
    local EF = k == "fermi" and (m.energy and T.q(m.energy, "eV", 5) or m.metal and T.fermi[m.metal]) or 0
    if k == "fermi" and not EF or EF == 0 and k == "fermi" then if m.metal then T.warn("Fermi-Energie von '" .. m.metal .. "' unbekannt") end EF = 5 end
    local e2 = T.q(m.to, "eV", k == "fermi" and 1.6 * EF or 0.3)
    local dos = T.flag(m.states)
    local X = T.plane(C, { x1 = 0, x2 = e2, y1 = 0, y2 = k == "fermi" and 1.1 * (dos and sqrt(1.1) or 1) or k == "bose" and 3 or 1.05, w = T.num(m.width, 7), h = T.num(m.height, 3.6), grid = T.flag(m.grid),
      ystep = k == "bose" and 1 or 0.5, yticks = not dos, x = "$E$ in eV", y = dos and "$D(E)\\,f(E)$" or k == "fermi" and "$f(E)$" or "$\\langle n\\rangle$" })
    local G = {}
    for i, t in ipairs(Ts) do
      local st = "quant curve, " .. T.series(i)
      local function f(e) local v if t < 1 then v = e < EF and 1 or 0 else v = dist[k]((e - EF) / (kB * t)) end return v * (dos and sqrt(e / EF) or 1) end
      if t < 1 and k == "fermi" then
        if dos then X.fill("quant area", f, 0, EF, 100) end
        X.plot(st, f, 0, EF * (1 - 1e-9), 100) o:line(st, { X.px(EF), X.py(dos and 1 or 1) }, { X.px(EF), 0 }) if not dos then o:line(st, { X.px(EF), 0 }, { X.w, 0 }) end
      else X.plot(st, f, k == "bose" and kB * t * math.log(4 / 3) or 0, e2, 400) end
      G[i] = { st, T.math("T=" .. T.dec(C, ("%g"):format(t)) .. "\\,\\mathrm K") }
    end
    T.legend(C, X.w - 1.2, X.h - 0.1, G)
    if k == "fermi" then T.lab(C, "quant label, anchor=south east", { X.px(EF) - 0.03, 0.03 }, T.math("E_\\mathrm F") .. (m.metal and " (" .. m.metal .. ")" or "")) end
  end

  T.known.quantCondensate = { "view;labels;width;height;grid;trap" }
  function T.cmd.quantCondensate(q, m, C, args)
    local o = C.o
    local L = T.numbers(args[1] ~= "" and args[1] or "1.2,0.8,0.3")
    local pw = T.flag(m.trap) and 3 or 1.5
    local function N0(t) return t < 1 and 1 - t ^ pw or 0 end
    if m.view == "fraction" then
      local X = T.plane(C, { x1 = 0, x2 = 1.5, y1 = 0, y2 = 1, w = T.num(m.width, 6), h = T.num(m.height, 3.6), xstep = 0.5, ystep = 0.5, grid = T.flag(m.grid), x = "$T/T_\\mathrm c$", y = "$N_0/N$" })
      X.plot("quant curve", N0, nil, nil, 300)
      if args[1] ~= "" then for _, t in ipairs(L) do o:node("quant point", { X.px(t), X.py(N0(t)) }, "") end end
      return
    elseif m.view and m.view ~= "momentum" then T.warn("view=" .. m.view .. " unbekannt (momentum, fraction)") end
    local w, h = T.num(m.width, 3), T.num(m.height, 3)
    for i, t in ipairs(L) do
      local x0 = (i - 1) * (w + 0.5)
      local c = N0(t)
      local s = 0.24 * w * sqrt(max(t, 0.05))
      local function thermal(x) return 0.3 * (1 - c) / max(t, 0.05) ^ 0.5 * exp(-x * x / (2 * s * s)) end
      local A, B = { { x0, 0 } }, { { x0, 0 } }
      for j = 0, 200 do
        local x = -w / 2 + w * j / 200
        local a = thermal(x)
        A[#A + 1] = { x0 + w * j / 200, h * a } B[#B + 1] = { x0 + w * j / 200, h * (a + 0.75 * c * exp(-x * x / (2 * (0.035 * w) ^ 2))) }
      end
      A[#A + 1], B[#B + 1] = { x0 + w, 0 }, { x0 + w, 0 }
      if c > 0 then o:poly("quant condensate", B, true) end
      o:poly("quant thermal", A, true)
      o:line("quant axis, quant axis arrow", { x0, 0 }, { x0 + w + 0.2, 0 })
      T.lab(C, "quant label, anchor=north", { x0 + w / 2, -0.05 }, T.math("T=" .. T.dec(C, ("%g"):format(t)) .. "\\,T_\\mathrm c") .. "\\\\" .. T.math("N_0/N=" .. T.fixed(C, 100 * c, 0) .. "\\,\\%"))
      if i == #L then T.lab(C, "quant label, anchor=west", { x0 + w + 0.2, 0 }, "$p$") end
    end
  end

  T.known.quantHongOuMandel = { "view;labels;width;height;grid;visibility" }
  function T.cmd.quantHongOuMandel(q, m, C, args)
    local o = C.o
    if m.view == "dip" then
      local V = T.num(m.visibility, 1)
      local X = T.plane(C, { x1 = -3, x2 = 3, y1 = 0, y2 = 0.6, w = T.num(m.width, 6), h = T.num(m.height, 3.4), xticks = false, ystep = 0.25, grid = T.flag(m.grid), x = T.say(C, "Verzögerung $\\tau$", "delay $\\tau$"), y = T.say(C, "$P$(Koinzidenz)", "$P$(coincidence)") })
      X.plot("quant curve", function(x) return 0.5 * (1 - V * exp(-x * x)) end)
      X.plot("quant second curve", function() return 0.5 end, nil, nil, 1)
      return
    elseif m.view and m.view ~= "paths" then T.warn("view=" .. m.view .. " unbekannt (paths, dip)") end
    -- vier Moeglichkeiten; beide durchgelassen und beide reflektiert heben sich auf
    local sg = { "+", "-", "+", "+" }
    for i = 1, 4 do
      local c = { (i - 1) * 2.9, 0 }
      local function at(x, y) return { c[1] + x, c[2] + y } end
      local cancel = i <= 2
      T.stage(C, 1)
      o:line("quant splitter", at(-0.62, 0), at(0.62, 0))
      -- Photon 1 von links oben, 2 von links unten; t: gerade weiter, r: gespiegelt
      local t1, t2 = i == 1 or i == 3, i == 1 or i == 4
      for j, z in ipairs { { 1, t1, "quant first photon" }, { -1, t2, "quant second photon" } } do
        local e = cancel and ", quant cancelled" or ""
        local s = 0.05 * z[1]
        o:line("quant beam, " .. z[3] .. e, at(-0.95, 0.85 * z[1]), at(s, 0)) o:line("quant beam, quant beam arrow, " .. z[3] .. e, at(s, 0), at(0.95, (z[2] and -0.85 or 0.85) * z[1] + (cancel and 0 or 0.09 * z[1])))
        o:node("quant photon ball, " .. z[3], at(-0.95, 0.85 * z[1]), "")
      end
      T.lab(C, "quant label, anchor=north", at(0, -1.0), i == 1 and T.say(C, "beide durchgelassen", "both transmitted") or i == 2 and T.say(C, "beide reflektiert", "both reflected") or i == 3 and T.say(C, "beide unten", "both below") or T.say(C, "beide oben", "both above"))
      if i > 1 then o:node("quant sign", at(-1.45, 0), T.math(sg[i])) end
    end
    T.lab(C, "quant label, anchor=north", { 1.45, -1.45 }, T.say(C, "heben sich auf", "cancel")) T.lab(C, "quant label, anchor=north", { 7.25, -1.45 }, T.say(C, "je 50\\,\\%", "50\\,\\% each"))
  end

  -- \quantSteps[quantity=condensation]{Rb}{1e20}: kritische Temperatur eines freien Bose-Gases (Teilchen je m^3)
  function T.stepkinds.condensation(C, spec, what, p)
    local ob = T.O.find((T.subject(spec))) or T.O.find("Rb")
    local n = tonumber(what) or 1e20
    local t = 2 * pi * T.O.hbar ^ 2 / (ob.m * T.U.const.kB.value) * (n / 2.6123753) ^ (2 / 3)
    return { { "T_\\mathrm c", "\\dfrac{2\\pi\\hbar^2}{m\\,k_\\mathrm B}\\left(\\dfrac{n}{2{,}612}\\right)^{2/3}", T.sig(C, t >= 1 and t or t >= 1e-3 and t * 1e3 or t >= 1e-6 and t * 1e6 or t * 1e9, p) .. (t >= 1 and "\\,\\mathrm K" or t >= 1e-3 and "\\,\\mathrm{mK}" or t >= 1e-6 and "\\,\\mathrm{\\mu K}" or "\\,\\mathrm{nK}") } }
  end
end
