-- hhgym-quantum-entanglement.lua -- Bibliothek entanglement: Bell-Zustaende, Korrelationen, CHSH, Teleportation
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local cos, sin, rad, abs, max, pi, sqrt = math.cos, math.sin, math.rad, math.abs, math.max, math.pi, math.sqrt
  local states = { ["phi+"] = { "\\Phi^+", "00", "+", "11" }, ["phi-"] = { "\\Phi^-", "00", "-", "11" }, ["psi+"] = { "\\Psi^+", "01", "+", "10" }, ["psi-"] = { "\\Psi^-", "01", "-", "10" } }
  -- Korrelation E(a, b) linear polarisierter Photonen
  function T.bell(s, a, b)
    if s == "phi+" then return cos(rad(2 * (a - b))) elseif s == "phi-" then return cos(rad(2 * (a + b)))
    elseif s == "psi+" then return -cos(rad(2 * (a + b))) end
    return -cos(rad(2 * (a - b)))
  end
  local function state(name)
    if name == "" then name = "phi+" end
    if not states[name] then T.warn("Bell-Zustand '" .. name .. "' unbekannt (phi+, phi-, psi+, psi-)") name = "phi+" end
    return name, states[name]
  end
  local function formula(s, hv)
    local function k(x) return hv and x:gsub("0", "\\mathrm H"):gsub("1", "\\mathrm V") or x end
    return "|" .. s[1] .. "\\rangle=\\tfrac1{\\sqrt2}\\bigl(|" .. k(s[2]) .. "\\rangle" .. s[3] .. "|" .. k(s[4]) .. "\\rangle\\bigr)"
  end

  T.known.quantBell = { "angles;labels;probabilities" }
  function T.cmd.quantBell(q, m, C, args)
    local o = C.o
    local name, s = state(args[1])
    local A = T.numbers(m.angles or "0,22.5")
    local a, b = A[1] or 0, A[2] or 0
    local e = T.bell(name, a, b)
    o:rect("quant block", -0.75, -0.45, 0.75, 0.45)
    o:node("quant label", { 0, 0 }, T.say(C, "Paar-\\\\quelle", "pair\\\\source"))
    T.lab(C, "quant label, anchor=south", { 0, 0.95 }, T.math(formula(s, true)))
    for i, sg in ipairs { -1, 1 } do
      local ang = i == 1 and a or b
      T.beam(C, { { sg * 0.75, 0 }, { sg * 2.4, 0 } }) T.beam(C, { { sg * 2.7, 0.12 }, { sg * 3.9, 0.75 } }) T.beam(C, { { sg * 2.7, -0.12 }, { sg * 3.9, -0.75 } })
      o:rect("quant analyser", sg * 2.4, -0.38, sg * 2.75, 0.38)
      local c, d = 0.26 * cos(rad(ang)), 0.26 * sin(rad(ang))
      o:line("quant analyser axis", { sg * 2.575 - d * 0.6, -c }, { sg * 2.575 + d * 0.6, c })
      T.lab(C, "quant label, anchor=south", { sg * 2.575, 0.4 }, T.math((i == 1 and "\\alpha=" or "\\beta=") .. T.degrees(C, ang)))
      T.detector(C, { sg * 3.9, 0.75 }, sg > 0 and 0 or 180, "$+$") T.detector(C, { sg * 3.9, -0.75 }, sg > 0 and 0 or 180, "$-$")
      T.lab(C, "quant label, anchor=north", { sg * 2.575, -0.45 }, i == 1 and "Alice" or "Bob")
    end
    if m.probabilities ~= "false" then
      local p, r = (1 + e) / 4, (1 - e) / 4
      T.lab(C, "quant label, anchor=north", { 0, -1.35 }, T.math("P_{++}=P_{--}=" .. T.fixed(C, 100 * p, 1) .. "\\,\\%,\\quad P_{+-}=P_{-+}=" .. T.fixed(C, 100 * r, 1) .. "\\,\\%,\\quad E=" .. T.fixed(C, e, 3)))
    end
  end

  T.known.quantCorrelation = { "view;state;labels;width;height;grid;size;local" }
  function T.cmd.quantCorrelation(q, m, C, args)
    local o = C.o
    local name = state(m.state or "")
    local L = T.numbers(args[1])
    if m.view == "chsh" or not m.view and #L == 4 then
      if #L < 4 then L = { 0, 45, 22.5, 67.5 } end
      local r = T.num(m.size, 1.9)
      o:emit(("\\draw[quant grid] (0,0) circle[radius=%.3f];"):format(r))
      o:track(-r, -r) o:track(r, r)
      for i, w in ipairs { "a", "a'", "b", "b'" } do
        local f = T.fan({ 0, 0 }, 90 - L[i])
        o:line(i < 3 and "quant alice" or "quant bob", f(-r, 0), f(r, 0))
        T.lab(C, "quant label", f(r + 0.25, 0), T.math(w))
      end
      local function E(i, j) return T.bell(name, L[i], L[j]) end
      local e = { E(1, 3), E(1, 4), E(2, 3), E(2, 4) }
      local S = e[1] - e[2] + e[3] + e[4]
      local t = {}
      for i, w in ipairs { "E(a,b)", "E(a,b')", "E(a',b)", "E(a',b')" } do t[i] = T.math(w .. "=" .. T.fixed(C, e[i], 3)) end
      T.lab(C, "quant label, anchor=west, align=left", { r + 0.7, 0 }, table.concat(t, "\\\\") .. "\\\\[4pt]" .. T.math("S=E(a,b)-E(a,b')+E(a',b)+E(a',b')=" .. T.fixed(C, S, 3)) .. "\\\\" ..
        (abs(S) > 2 + 1e-9 and T.say(C, "$|S|>2$: mit lokalen verborgenen Variablen nicht möglich", "$|S|>2$: impossible with local hidden variables") or T.say(C, "$|S|\\le2$: auch klassisch möglich", "$|S|\\le2$: possible classically, too")))
      return
    elseif m.view and m.view ~= "curve" then T.warn("view=" .. m.view .. " unbekannt (curve, chsh)") end
    local X = T.plane(C, { x1 = 0, x2 = 180, y1 = -1, y2 = 1, w = T.num(m.width, 7), h = T.num(m.height, 4), xstep = 45, ystep = 0.5, grid = T.flag(m.grid), xtick = function(v) return T.math(("%d^\\circ"):format(v)) end, x = "$\\beta-\\alpha$", y = "$E$" })
    local sg = T.bell(name, 0, 0)
    X.plot("quant curve", function(x) return T.bell(name, 0, x) end)
    local G = { { "quant curve", T.say(C, "Quantenphysik", "quantum physics") } }
    if m["local"] ~= "false" then
      X.plot("quant second curve", function(x) return sg * (1 - 2 * (x <= 90 and x or 180 - x) / 90) end, 0, 180, 180)
      G[2] = { "quant second curve", T.say(C, "lokales Modell", "local model") }
    end
    for _, x in ipairs(L) do o:node("quant point", { X.px(x), X.py(T.bell(name, 0, x)) }, "") end
    T.legend(C, X.w + 0.5, X.h - 0.2, G)
  end

  T.known.quantTeleport = { "labels" }
  function T.cmd.quantTeleport(q, m, C, args)
    local o = C.o
    C.staged = true
    local psi = args[1] ~= "" and T.K.stripbraces(args[1]) or "\\psi"
    -- Zeit laeuft nach oben
    T.stage(C, 1)
    o:rect("quant block", 1.7, -0.35, 4.3, 0.35) o:node("quant label", { 3, 0 }, T.say(C, "verschränktes Paar", "entangled pair"))
    o:line("quant arrow, quant beam", { 2.6, 0.35 }, { 1.3, 1.75 }) o:line("quant arrow, quant beam", { 3.4, 0.35 }, { 5.0, 3.35 })
    T.lab(C, "quant label, anchor=west", { 2.1, 1.05 }, "2") T.lab(C, "quant label, anchor=east", { 4.1, 1.75 }, "3")
    T.stage(C, 2)
    o:line("quant arrow, quant beam", { -0.6, 0 }, { 0.3, 1.75 })
    T.lab(C, "quant label, anchor=north", { -0.6, -0.05 }, T.math("|" .. psi .. "\\rangle")) T.lab(C, "quant label, anchor=east", { -0.25, 0.95 }, "1")
    o:rect("quant block", -0.2, 1.75, 1.9, 2.55) o:node("quant label", { 0.85, 2.15 }, T.say(C, "Bell-Messung", "Bell measurement"))
    T.stage(C, 3)
    o:poly("quant arrow, quant classical channel", { { 0.85, 2.55 }, { 0.85, 3.75 }, { 4.1, 3.75 } })
    T.lab(C, "quant label, anchor=south", { 2.4, 3.8 }, T.say(C, "2 klassische Bits", "2 classical bits"))
    T.stage(C, 4)
    o:rect("quant block", 4.1, 3.35, 5.9, 4.15) o:node("quant label", { 5, 3.75 }, "$\\mathbf 1, X, Z, XZ$")
    T.stage(C, 5)
    o:line("quant arrow, quant beam", { 5, 4.15 }, { 5, 5.0 })
    T.lab(C, "quant label, anchor=west", { 5.1, 4.85 }, T.math("|" .. psi .. "\\rangle"))
    o:stage(1)
    T.lab(C, "quant text, anchor=south", { -0.9, 2.0 }, "Alice") T.lab(C, "quant text, anchor=west", { 6.05, 3.75 }, "Bob")
    o:line("quant axis, quant axis arrow", { -1.9, -0.3 }, { -1.9, 4.8 }) T.lab(C, "quant label, anchor=south", { -1.9, 4.8 }, "$t$")
  end
end
