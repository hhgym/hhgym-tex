-- hhgym-quantum-values.lua -- Werte und Rechenwege: \quantValue, \quantRawValue, \quantSteps
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local A, O, K, P = T.A, T.O, T.K, T.P
  local abs, floor, max, pi, sqrt = math.abs, math.floor, math.max, math.pi, math.sqrt
  local optset = T.D.set(O.keys .. ";" .. T.potentialkeys)
  local function read(spec)
    local name, more = T.subject(spec)
    local m, rest = T.D.split(more, optset)
    if K.trim(rest) ~= "" then T.warn("'" .. spec .. "': Option unbekannt: " .. rest) end
    return name, m
  end
  T.readsubject = read
  local function pair(R, arg)
    local a, b = (arg or ""):match("^(%d+)%s*>%s*(%d+)$")
    a, b = R.S[(tonumber(a) or -9) - R.first + 1], R.S[(tonumber(b) or -9) - R.first + 1]
    return a and b and a.E - b.E
  end
  -- Zahl und Einheit
  function T.value(spec, what)
    local name, m = read(spec)
    local key, arg = K.trim(what):match("^(%a[%a%- ]-)%s+(%d.*)$")
    key = key or K.trim(what)
    if T.potentialkinds[name] then
      local n = tonumber((arg or ""):match("^%d+$"))
      if key == "absorption" then m.levels = nil                       -- alle besetzten Zustaende und den naechsten
      else m.levels = m.levels or tostring(max(n or 0, tonumber((arg or ""):match(">%s*(%d+)")) or 0, tonumber((arg or ""):match("^%d+")) or 0) + 2) end
      if key == "states" and m.depth then m.levels = "40" end
      local R = T.problem(name, m)
      if key == "states" then return #R.S, "" end
      if key == "length" then return R.t.width, "nm" end
      if key == "electrons" then return R.electrons, "" end
      if key == "absorption" then local k = R.electrons // 2 return O.hc / (R.S[k + 1].E - R.S[k].E), "nm" end
      if key == "energy" and n then local s = R.S[n - R.first + 1] return s and s.E, "eV" end
      local dE = pair(R, arg)
      if dE then
        dE = abs(dE)
        if key == "energy" then return dE, "eV" elseif key == "wavelength" then return O.hc / dE, "nm" elseif key == "frequency" then return dE * O.e / O.h, "Hz" end
      end
      return nil
    end
    if key == "mass" or key == "rest energy" then
      local ob = O.find(name) or O.find("electron")
      if key == "mass" then return ob.m, "kg" end
      return ob.m * O.c ^ 2 / O.e, "eV"
    end
    local s = T.object(name, m)
    if key == "wavelength" then return s.lambda * 1e9, "nm" end
    if key == "energy" then return s.E / O.e, "eV" end
    if key == "total energy" then return s.Etot / O.e, "eV" end
    if key == "momentum" then return s.p, "kg\\,m/s" end
    if key == "speed" then return s.v, "m/s" end
    if key == "wavenumber" then return s.k, "m^{-1}" end
    if key == "beta" or key == "gamma" then return s[key], "" end
    if key == "frequency" and s.m == 0 then return s.f, "Hz" end
  end
  function T.raw(spec, what)
    local v = T.value(spec, what)
    if not v then T.warn("Wert '" .. what .. "' fuer '" .. spec .. "' gibt es nicht") return "0" end
    return v == floor(v) and abs(v) < 1e15 and ("%d"):format(v) or ("%.10g"):format(v)
  end
  function T.energytext(C, eV, p)
    if abs(eV) >= 1e9 then return T.sig(C, eV / 1e9, p) .. "\\,\\mathrm{GeV}" end
    if abs(eV) >= 1e6 then return T.sig(C, eV / 1e6, p) .. "\\,\\mathrm{MeV}" end
    if abs(eV) < 0.1 and abs(eV) >= 1e-4 then return T.sig(C, eV * 1e3, p) .. "\\,\\mathrm{meV}" end
    return T.electronvolt(C, eV, p)
  end
  function T.show(C, v, u, p)
    if u == "" then return v == floor(v) and tostring(floor(v)) or T.sig(C, v, p) end
    if u == "nm" then return T.length(C, v, p) end
    if u == "eV" then return T.energytext(C, v, p) end
    if u == "Hz" then return T.hertz(C, v, p) end
    return T.si(C, v, u, p)
  end
  T.textknown.quantValue = "digits"
  function T.texts.quantValue(m, C, args)
    local spec, what = args[1], K.trim(args[2])
    if what == "name" or what == "plural" or what == "symbol" then
      local ob = O.find((read(spec)))
      if not ob then T.warn("'" .. spec .. "' unbekannt") return "?" end
      if what == "symbol" then return T.math(ob.sym) end
      return T.many(C, ob, what == "name" and 1 or 2)
    end
    local v, u = T.value(spec, what)
    if not v then T.warn("Wert '" .. what .. "' fuer '" .. spec .. "' gibt es nicht") return "?" end
    return T.math(T.show(C, v, u, T.int(m.digits, 4, 1, 12)))
  end

  ----------------------------------------------------------------------
  -- Rechenwege
  ----------------------------------------------------------------------
  local S = {}
  T.stepkinds = S
  local function J(C, x) return T.si(C, x, "J", 4) end
  local hs = "6{,}6261\\cdot10^{-34}\\,\\mathrm{Js}"
  local cs = "2{,}9979\\cdot10^8\\,\\mathrm{m/s}"
  -- Wellenlaenge eines Teilchens aus Energie oder Spannung
  function S.wavelength(C, spec, what, p)
    local name, m = read(spec)
    local s, ob = T.object(name, m)
    if ob.m == 0 then return S.photon(C, spec, what, p) end
    local ek, msym = T.si(C, s.E, "J", 4), "m"
    local L = {}
    if m.voltage then L[1] = { "E", "q\\cdot U=" .. (abs(ob.q) > 1 and abs(ob.q) .. "\\cdot " or "") .. "1{,}6022\\cdot10^{-19}\\,\\mathrm C\\cdot " .. T.sig(C, T.q(m.voltage, "V"), 4) .. "\\,\\mathrm V", ek } end
    if s.gamma < 1.01 then
      L[#L + 1] = m.speed and { "p", "m\\cdot v=" .. T.si(C, s.m, "kg", 4) .. "\\cdot " .. T.si(C, s.v, "m/s", 4), T.si(C, s.p, "kg\\,m/s", p) }
        or { "p", "\\sqrt{2" .. msym .. "E}=\\sqrt{2\\cdot " .. T.si(C, s.m, "kg", 4) .. "\\cdot " .. ek .. "}", T.si(C, s.p, "kg\\,m/s", p) }
    else
      L[#L + 1] = { "p", "\\dfrac1c\\sqrt{E^2+2Emc^2}=\\dfrac{\\sqrt{(" .. ek .. ")^2+2\\cdot" .. ek .. "\\cdot" .. J(C, s.E0) .. "}}{" .. cs .. "}", T.si(C, s.p, "kg\\,m/s", p) }
    end
    L[#L + 1] = { "\\lambda", "\\dfrac hp=\\dfrac{" .. hs .. "}{" .. T.si(C, s.p, "kg\\,m/s", 4) .. "}", T.meters(C, s.lambda, p) }
    return L
  end
  function S.photon(C, spec, what, p)
    local name, m = read(spec)
    local s = T.object("photon", m)
    if m.energy then
      return { { "\\lambda", "\\dfrac{h\\cdot c}{E}=\\dfrac{" .. hs .. "\\cdot" .. cs .. "}{" .. J(C, s.E) .. "}", T.meters(C, s.lambda, p) },
        { "p", "\\dfrac{E}{c}", T.si(C, s.p, "kg\\,m/s", p) } }
    end
    return { { "f", "\\dfrac{c}{\\lambda}=\\dfrac{" .. cs .. "}{" .. T.meters(C, s.lambda, 4) .. "}", T.hertz(C, s.f, p) },
      { "E", "h\\cdot f", J(C, s.E) }, { "", T.electronvolt(C, s.E / O.e, p), rel = "\\approx" }, { "p", "\\dfrac{h}{\\lambda}", T.si(C, s.p, "kg\\,m/s", p) } }
  end
  -- Energie im unendlich tiefen Topf
  function S.energy(C, spec, what, p)
    local name, m = read(spec)
    if T.potentialkinds[name] == "harmonic" then
      local n, w = tonumber(what) or 0, T.q(m.quantum, "eV", 1)
      return { { "E_{" .. n .. "}", "\\hbar\\omega\\left(n+\\tfrac12\\right)=" .. T.electronvolt(C, w, 4) .. "\\cdot" .. T.dec(C, tostring(n + 0.5)), T.electronvolt(C, w * (n + 0.5), p), rel2 = "=" } }
    end
    if not T.potentialkinds[name] or T.potentialkinds[name] ~= "well" and T.potentialkinds[name] ~= "dye" or m.depth then T.warn("\\quantSteps: Rechnung nur fuer well ohne depth, dye und harmonic") end
    local n = tonumber(what) or 1
    m.levels = tostring(n)
    m.depth = nil
    local R = T.problem(name, m)
    local mass, E = R.t.mass * O.me, P.box(n, R.t.width, R.t.mass)
    return { { "E_{" .. n .. "}", "\\dfrac{h^2\\cdot n^2}{8mL^2}=\\dfrac{(" .. hs .. ")^2\\cdot" .. n .. "^2}{8\\cdot" .. T.si(C, mass, "kg", 5) .. "\\cdot(" .. T.si(C, R.t.width * 1e-9, "m", 4) .. ")^2}",
      J(C, E * O.e) }, { "", T.energytext(C, E, p), rel = "\\approx" } }
  end
  function S.transition(C, spec, what, p)
    local name, m = read(spec)
    if not what:find(">") then
      local R = T.problem(name, m)
      what = R.electrons // 2 + 1 .. ">" .. R.electrons // 2
    end
    local a, b = what:match("^(%d+)%s*>%s*(%d+)$")
    if tonumber(a) < tonumber(b) then a, b = b, a end
    local dE = T.value(spec, "energy " .. a .. ">" .. b)
    if not dE then T.warn("Uebergang " .. what .. " unbekannt") return {} end
    return { { "\\Delta E", "E_{" .. a .. "}-E_{" .. b .. "}=" .. T.energytext(C, T.value(spec, "energy " .. a), 4) .. "-" .. T.energytext(C, T.value(spec, "energy " .. b), 4), T.energytext(C, dE, p) },
      { "\\lambda", "\\dfrac{h\\cdot c}{\\Delta E}=\\dfrac{" .. hs .. "\\cdot" .. cs .. "}{" .. J(C, dE * O.e) .. "}", T.length(C, O.hc / dE, p) } }
  end
  -- Farbstoff: laengste Wellenlaenge
  function S.dye(C, spec, what, p)
    local name, m = read(spec)
    local c = T.int(m.chain, 5, 1, 21)
    local L, N, lam = P.dye(c)
    return { { "L", "(" .. c .. "+3)\\cdot0{,}139\\,\\mathrm{nm}", T.length(C, L, p), rel2 = "=" }, { "N", c .. "+3=" .. N },
      { "\\Delta E", "\\dfrac{h^2}{8m_\\mathrm eL^2}(N+1)", T.electronvolt(C, O.hc / lam, p) },
      { "\\lambda", "\\dfrac{h\\cdot c}{\\Delta E}=\\dfrac{8m_\\mathrm ec}{h}\\cdot\\dfrac{L^2}{N+1}", T.length(C, lam, p) } }
  end
  T.textknown.quantSteps = "quantity;digits"
  function T.texts.quantSteps(m, C, args)
    local spec, what = args[1], K.trim(args[2] or "")
    local name = T.subject(spec)
    local k = m.quantity
    if not k then
      if T.potentialkinds[name] then k = (what:find(">") and "transition") or (name == "dye" and what == "") and "dye" or "energy"
      else k = name == "photon" and "photon" or "wavelength" end
    end
    if not S[k] then T.warn("quantity=" .. k .. " unbekannt") k = T.potentialkinds[name] and "energy" or "wavelength" end
    local s = T.steps(C, S[k](C, spec, what, T.int(m.digits, 4, 2, 10), m))
    return C.lang == "de" and s or (s:gsub("(%d){,}(%d)", "%1.%2"))
  end
end
