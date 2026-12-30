-- hhgym-atom-values.lua -- Werte, Symbole, Elektronenkonfigurationen und Rechenwege
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   T.raw(gegenstand, groesse)   rohe Zahl; T.energies(name) -> f(station) Energie in eV, Schema
return function(T)
  local E, V, K = T.E, T.V, T.K
  local U = require("hhgym-base-units")
  local abs, floor, max = math.abs, math.floor, math.max
  local h, c, qe = U.const.h.value, U.const.c.value, U.const.e.value

  -- Energie einer Station: Hauptquantenzahl, Niveau eines Termschemas, Roentgenschale
  function T.energies(name)
    local s = T.species(name, true)
    local S = V.scheme(name)
    if not s and not S then T.warn("'" .. name .. "' unbekannt, es gilt H") s = T.species("H") end
    return function(x)
      if s and s.electrons == 1 then
        if x == "inf" then return 0 end
        if type(x) == "number" then return V.bohr(s.z, x, s.a) end
      end
      if s and type(x) == "number" and s.e.xray.ka1 and s.e.edges and s.e.edges.K then
        local K1 = s.e.edges.K
        return x == 1 and -K1 or x == 2 and s.e.xray.ka1 - K1 or x == 3 and s.e.xray.kb1 and s.e.xray.kb1 - K1 or nil
      end
      if S then
        if x == "inf" then return S.limit end
        local L = V.find(S, tostring(x))
        return L[1] and L[1].e
      end
    end, S, s
  end
  local function transition(name, what)
    local F = V.line(name)
    if F then
      local P = V.resolve(V.scheme(F.scheme), F.parts)
      local i = tonumber(what or "") or 1
      return P[i] and P[i].dE
    end
    local st = what and T.stations(what)
    if not st then return nil end
    local f = T.energies(name)
    local a, b = f(st[1]), f(st[#st])
    return a and b and a - b
  end
  T.transitionenergy = transition

  local simple = {
    Z = function(s) return s.z end, A = function(s) return s.a end, N = function(s) return s.n end, charge = function(s) return s.charge end,
    electrons = function(s) return s.electrons end, mass = function(s) return s.e.mass end, period = function(s) return s.e.period end,
    group = function(s) return s.e.group end, electronegativity = function(s) return s.e.en_pauling end, valence = function(s) return E.valence(s.z) end,
    shells = function(s) return #E.shells(E.configuration(s.z, s.electrons)) end,
  }
  local text = { name = true, symbol = true, series = true, region = true, configuration = true }
  local aliases = { protons = "Z", neutrons = "N", nucleons = "A", ["ionisation energy"] = "ionisation", ["ionization"] = "ionisation" }
  -- Groesse als Zahl und Art der Einheit
  function T.value(name, what)
    what = K.trim(what)
    local key, arg = what:match("^(%a[%a%-]*)%s+(.+)$")
    if aliases[what] then key, arg = aliases[what], nil elseif not key then key = what else key = aliases[key] or key end
    if simple[what] or simple[key] and not arg then
      local s = T.species(name)
      return simple[simple[what] and what or key](s), what == "mass" and "u" or ""
    end
    if key == "ionisation" then local s = T.species(name) return s.e.ion[tonumber(arg or "") or s.charge + 1], "eV" end
    if key == "edge" then local s = T.species(name) return s.e.edges and s.e.edges[arg or "K"], "eV" end
    if key == "subshell" then
      local s, n, l = T.species(name), (arg or ""):match("^(%d)([spdf])$")
      for _, x in ipairs(E.configuration(s.z, s.electrons)) do if x.n == tonumber(n) and E.letter[x.l] == l then return x.count, "" end end
      return 0, ""
    end
    if key == "shell" then local s = T.species(name) return E.shells(E.configuration(s.z, s.electrons))[tonumber(arg) or 1] or 0, "" end
    if key == "slater" then
      local s, n, l = T.species(name), (arg or ""):match("^(%d)([spdf])$")
      if n then return E.slater(s.z, E.configuration(s.z, s.electrons), tonumber(n), E.lnum[l]), "" end
    end
    if key == "radius" or key == "velocity" or key == "energy" and arg and not arg:find(">") then
      local s, n = T.species(name), tonumber(arg or "") or arg or 1
      if key == "energy" then local e = T.energies(name)(n) return e, "eV" end
      if s.electrons ~= 1 then T.warn(key .. " gibt es nur fuer Atome mit einem Elektron") return nil end
      if key == "radius" then return V.radius(s.z, n, s.a), "pm" end
      return V.velocity(s.z, n), "m/s"
    end
    local dE = (key == "wavelength" or key == "frequency" or key == "energy" or key == "wavenumber") and transition(name, arg)
    if dE then
      dE = abs(dE)
      if key == "wavelength" then return V.wavelength(dE), "nm" end
      if key == "frequency" then return V.frequency(dE), "Hz" end
      if key == "wavenumber" then return V.wavenumber(dE), "cm-1" end
      return dE, "eV"
    end
    return nil
  end
  local function unknown(name, what) T.warn("Wert '" .. what .. "' fuer '" .. name .. "' gibt es nicht") end
  function T.raw(name, what)
    local v = T.value(name, what)
    if not v then unknown(name, what) return "0" end
    return (v == floor(v) and abs(v) < 1e15) and ("%d"):format(v) or ("%.10g"):format(v)
  end

  T.textknown.atomValue = "digits;medium;unit"
  function T.texts.atomValue(m, C, args)
    local name, what = args[1], K.trim(args[2])
    local p = T.int(m.digits, 4, 1, 12)
    if text[what:match("^%a+")] then
      local w = what:match("^%a+")
      local arg = what:match("^%a+%s+(.+)$")
      if w == "name" then local s = T.species(name) return C.lang == "de" and s.e.de or s.e.en end
      if w == "symbol" then return T.math(T.symbol(T.species(name))) end
      if w == "configuration" then return T.texts.atomConfiguration({}, C, { name }) end
      if w == "series" then local st = T.stations(arg or "3>2") local n = st and T.K.join and st[#st] return V.series[n] and (C.lang == "de" and V.series[n] .. "-Serie" or V.series[n] .. " series") or "" end
      local dE = transition(name, arg)
      if not dE then unknown(name, what) return "?" end
      local r = T.light(V.wavelength(dE))
      local W = { xray = { "Röntgenstrahlung", "X-rays" }, ultraviolet = { "Ultraviolett", "ultraviolet" }, visible = { "sichtbares Licht", "visible light" },
        infrared = { "Infrarot", "infrared" }, radio = { "Radiowellen", "radio waves" } }
      return T.say(C, W[r][1], W[r][2])
    end
    local v, u = T.value(name, what)
    if not v then unknown(name, what) return "?" end
    if u == "" then return T.math(v == floor(v) and tostring(floor(v)) or T.sig(C, v, p)) end
    if u == "u" then return T.math(T.sig(C, v, max(p, m.digits and 1 or 5)) .. "\\,\\mathrm u") end
    if u == "eV" then return T.math(T.electronvolt(C, v, p)) end
    if u == "pm" then return T.math(T.sig(C, v, p) .. "\\,\\mathrm{pm}") end
    if u == "nm" then return T.math(T.length(C, T.shown(m, v), p, m.unit)) end
    if u == "Hz" then return T.math(T.hertz(C, v, p)) end
    if u == "cm-1" then return T.math(T.sig(C, v, p) .. "\\,\\mathrm{cm^{-1}}") end
    return T.math(T.sig(C, v, p) .. "\\,\\mathrm{m/s}")
  end

  T.textknown.atomSymbol = "mass;number"
  function T.texts.atomSymbol(m, C, args)
    return T.math(T.symbol(T.species(args[1]), { mass = T.flag(m.mass, true), number = T.flag(m.number, true) }))
  end

  -- Elektronenkonfiguration als Text
  T.textknown.atomConfiguration = "form;order"
  function T.configurationtex(s, form, order)
    local L = E.configuration(s.z, s.electrons)
    if order ~= "energy" then L = E.sorted(L) end
    local r = {}
    if form == "noble" then
      local g = E.noble(s.electrons <= s.z and s.electrons + (s.charge == 0 and 0 or 1) or s.electrons + 1)
      if g > 0 and s.electrons >= g then
        local core = {}
        for _, x in ipairs(E.configuration(g)) do core[x.n * 10 + x.l] = x.count end
        local ok = true
        local have = {}
        for _, x in ipairs(L) do have[x.n * 10 + x.l] = x.count end
        for k, v in pairs(core) do if have[k] ~= v then ok = false end end
        if ok then
          r[1] = "[\\mathrm{" .. E.list[g].sym .. "}]"
          local Q = {}
          for _, x in ipairs(L) do if not core[x.n * 10 + x.l] then Q[#Q + 1] = x end end
          L = Q
        end
      end
    end
    for _, x in ipairs(L) do r[#r + 1] = x.n .. "\\mathrm{" .. E.letter[x.l] .. "}^{" .. x.count .. "}" end
    return table.concat(r, "\\,")
  end
  function T.texts.atomConfiguration(m, C, args)
    local s = T.species(args[1])
    local form = m.form or "full"
    if form == "shells" then
      local r = {}
      for i, x in ipairs(E.shells(E.configuration(s.z, s.electrons))) do r[i] = "\\mathrm{" .. T.shellletters[i] .. "}^{" .. x .. "}" end
      return T.math(table.concat(r, "\\,"))
    elseif form == "numbers" then return T.math(table.concat(E.shells(E.configuration(s.z, s.electrons)), C.lang == "de" and ";\\," or ",\\,"))
    elseif form ~= "full" and form ~= "noble" then T.warn("form=" .. form .. " unbekannt (full, noble, shells, numbers)") end
    return T.math(T.configurationtex(s, form, m.order))
  end

  -- Rechenwege
  T.textknown.atomSteps = "quantity;digits;energy unit"
  T.stepkinds = {}
  local S = T.stepkinds
  local function one(name)
    local s = T.species(name)
    if s.electrons ~= 1 then T.warn("Dieser Rechenweg gilt nur fuer Atome mit einem Elektron") end
    return s
  end
  -- Grundzustandsenergie eines Wasserstoffatoms mit dieser Kernmasse
  local function ground(s) return -V.bohr(s.z, 1, s.a) / s.z ^ 2 end
  function S.energy(C, name, what, p)
    local s, n = one(name), tonumber(what) or 1
    local g = "-" .. T.electronvolt(C, ground(s), 6)
    return { { "E_{" .. n .. "}", g .. "\\cdot\\dfrac{Z^2}{n^2}" }, { "", g .. "\\cdot\\dfrac{" .. s.z .. "^2}{" .. n .. "^2}", T.electronvolt(C, V.bohr(s.z, n, s.a), p) } }
  end
  function S.radius(C, name, what, p)
    local s, n = one(name), tonumber(what) or 1
    return { { "r_{" .. n .. "}", "\\dfrac{\\varepsilon_0\\,h^2}{\\pi\\,m_\\mathrm e\\,e^2}\\cdot\\dfrac{n^2}{Z}=a_0\\cdot\\dfrac{n^2}{Z}" },
      { "", "52{,}918\\,\\mathrm{pm}\\cdot\\dfrac{" .. n .. "^2}{" .. s.z .. "}", T.sig(C, V.radius(s.z, n, math.huge), p) .. "\\,\\mathrm{pm}" } }
  end
  function S.velocity(C, name, what, p)
    local s, n = one(name), tonumber(what) or 1
    return { { "v_{" .. n .. "}", "\\dfrac{e^2}{2\\,\\varepsilon_0\\,h}\\cdot\\dfrac{Z}{n}" },
      { "", T.sig(C, V.velocity(1, 1), 5) .. "\\,\\mathrm{\\tfrac ms}\\cdot\\dfrac{" .. s.z .. "}{" .. n .. "}", T.sig(C, V.velocity(s.z, n), p) .. "\\,\\mathrm{\\tfrac ms}" } }
  end
  function S.rydberg(C, name, what, p)
    local s, st = one(name), T.stations(what) or { 3, 2 }
    local a, b = max(st[1], st[2]), math.min(st[1], st[2])
    local R = V.wavenumber(V.rydberg) * 100
    local k = R * s.z ^ 2 * (1 / b ^ 2 - 1 / a ^ 2)
    local z = s.z > 1 and "\\cdot " .. s.z .. "^2" or ""
    return { { "\\dfrac1\\lambda", "R_\\infty\\cdot Z^2\\cdot\\left(\\dfrac1{m^2}-\\dfrac1{n^2}\\right)" },
      { "", T.sig(C, R, 6) .. "\\,\\mathrm{m^{-1}}" .. z .. "\\cdot\\left(\\dfrac1{" .. b .. "^2}-\\dfrac1{" .. a .. "^2}\\right)", T.sig(C, k, p + 1) .. "\\,\\mathrm{m^{-1}}" },
      { "\\lambda", "\\dfrac1{" .. T.sig(C, k, p + 1) .. "\\,\\mathrm{m^{-1}}}", T.length(C, 1e9 / k, p) } }
  end
  function S.transition(C, name, what, p)
    local F = V.line(name)
    local a, b, na, nb
    local L = {}
    if F then
      local P = V.resolve(V.scheme(F.scheme), F.parts)
      local x = P[tonumber(what or "") or 1]
      a, b = x.from.e, x.to.e
      na, nb = "2", "1"
    else
      local st = T.stations(what) or { 3, 2 }
      local f = T.energies(name)
      a, b = f(st[1]), f(st[#st])
      if not a or not b then T.warn("Uebergang '" .. what .. "' unbekannt") a, b = 1, 0 end
      if type(st[1]) == "number" or type(st[2]) == "number" then
        na, nb = st[1] == "inf" and "\\infty" or st[1], st[#st] == "inf" and "\\infty" or st[#st]
        local s = T.species(name)
        if s.electrons == 1 then
          for _, x in ipairs { { na, st[1] }, { nb, st[#st] } } do
            if x[2] ~= "inf" then L[#L + 1] = { "E_{" .. x[1] .. "}", "-" .. T.electronvolt(C, ground(s), 6) .. "\\cdot\\dfrac{" .. s.z .. "^2}{" .. x[2] .. "^2}", T.electronvolt(C, f(x[2]), p + 1) }
            else L[#L + 1] = { "E_\\infty", "0" } end
          end
        end
      else na, nb = "\\mathrm{a}", "\\mathrm{b}" L = {} end
    end
    local dE = abs(a - b)
    local hi, lo = math.max(a, b), math.min(a, b)
    local nhi, nlo = a > b and na or nb, a > b and nb or na
    local function par(x) local t = T.electronvolt(C, x, p + 1) return x < 0 and "(" .. t .. ")" or t end
    local q = p + 1
    L[#L + 1] = { "\\Delta E", "|E_{" .. nhi .. "}-E_{" .. nlo .. "}|=" .. T.electronvolt(C, hi, q) .. "-" .. par(lo), T.electronvolt(C, dE, q) }
    L[#L + 1] = { "", T.sig(C, dE, q) .. "\\cdot 1{,}6022\\cdot10^{-19}\\,\\mathrm J", T.sig(C, dE * qe, q) .. "\\,\\mathrm J" }
    L[#L + 1] = { "f", "\\dfrac{\\Delta E}{h}=\\dfrac{" .. T.sig(C, dE * qe, q) .. "\\,\\mathrm J}{6{,}6261\\cdot10^{-34}\\,\\mathrm{Js}}", T.hertz(C, V.frequency(dE), p) }
    L[#L + 1] = { "\\lambda", "\\dfrac{h\\cdot c}{\\Delta E}=\\dfrac{6{,}6261\\cdot10^{-34}\\,\\mathrm{Js}\\cdot2{,}9979\\cdot10^8\\,\\mathrm{\\tfrac ms}}{" .. T.sig(C, dE * qe, q) .. "\\,\\mathrm J}", T.length(C, V.wavelength(dE), p) }
    return L
  end
  function S.ionisation(C, name, what, p)
    local s, n = one(name), tonumber(what) or 1
    return { { "E_\\mathrm{ion}", "E_\\infty-E_{" .. n .. "}=0-(-" .. T.electronvolt(C, ground(s), 6) .. ")\\cdot\\dfrac{" .. s.z .. "^2}{" .. n .. "^2}", T.electronvolt(C, -V.bohr(s.z, n, s.a), p) } }
  end
  function S.particles(C, name)
    local s = T.species(name)
    local L = { { "Z", tostring(s.z) .. "\\quad\\text{" .. T.say(C, "Protonen", "protons") .. "}" },
      { "N", "A-Z=" .. s.a .. "-" .. s.z .. "=" .. T.gap(C, tostring(s.n)) .. "\\quad\\text{" .. T.say(C, "Neutronen", "neutrons") .. "}" } }
    local q = s.charge == 0 and "Z" or "Z" .. (s.charge > 0 and "-" or "+") .. abs(s.charge)
    L[3] = { "N_\\mathrm e", q .. "=" .. T.gap(C, tostring(s.electrons)) .. "\\quad\\text{" .. T.say(C, "Elektronen", "electrons") .. "}" }
    return L
  end
  function T.texts.atomSteps(m, C, args)
    local k = m.quantity or (args[2] and args[2]:find(">") and "transition" or args[2] == "" and "particles" or "energy")
    if not S[k] then T.warn("quantity=" .. k .. " unbekannt") k = "energy" end
    local L = S[k](C, args[1], K.trim(args[2] or ""), T.int(m.digits, 4, 2, 10), m)
    local s = T.steps(C, L)
    return C.lang == "de" and s or (s:gsub("(%d){,}(%d)", "%1.%2"))
  end
end
