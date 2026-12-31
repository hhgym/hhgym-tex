-- hhgym-quantum-calc-objects.lua -- Quantenobjekte: Masse, Energie, Impuls, Wellenlaenge (immer relativistisch)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local O = require('hhgym-quantum-calc-objects')
--   O.find(name)            { m = Masse in kg, q = Ladung in e, sym =, de =, en = } oder nil; auch Elemente und Ionen (He, Na, U-238)
--   O.state(ob, given)      given = { wavelength|energy|voltage|speed|momentum|frequency|temperature = "54 V" } (genau eine Angabe)
--                           -> { m, lambda, p, E (kinetisch, Photon: ganz), Etot, E0, v, beta, gamma, k, f } in SI; sonst nil, Text
--   O.fromE(ob, eV)         dasselbe aus der Energie in eV
--   O.h, O.hbar, O.c, O.e, O.me, O.hc (eV nm), O.kB (eV/K)
local O = {}
local U = require("hhgym-base-units")
local E = require("hhgym-atom-calc-elements")
local sqrt = math.sqrt
O.h, O.hbar, O.c, O.e, O.me = U.const.h.value, U.const.hbar.value, U.const.c.value, U.const.e.value, U.const.me.value
O.hc, O.kB = O.h * O.c / O.e * 1e9, U.const.kB.value / O.e
local u = U.const.u.value
local L = {
  photon = { m = 0, q = 0, sym = "\\gamma", de = "Photon", en = "photon", pde = "Photonen", pen = "photons" },
  electron = { m = O.me, q = -1, sym = "\\mathrm e^-", de = "Elektron", en = "electron", pde = "Elektronen", pen = "electrons" },
  positron = { m = O.me, q = 1, sym = "\\mathrm e^+", de = "Positron", en = "positron", pde = "Positronen", pen = "positrons" },
  proton = { m = U.const.mp.value, q = 1, sym = "\\mathrm p", de = "Proton", en = "proton", pde = "Protonen", pen = "protons" },
  neutron = { m = U.const.mn.value, q = 0, sym = "\\mathrm n", de = "Neutron", en = "neutron", pde = "Neutronen", pen = "neutrons" },
  alpha = { m = 6.6446573357e-27, q = 2, sym = "\\alpha", de = "$\\alpha$-Teilchen", en = "$\\alpha$ particle", pde = "$\\alpha$-Teilchen", pen = "$\\alpha$ particles" },
  C60 = { m = 60 * 12.011 * u, q = 0, sym = "\\mathrm C_{60}", de = "Fulleren C$_{60}$", en = "fullerene C$_{60}$", pde = "C$_{60}$-Moleküle", pen = "C$_{60}$ molecules" },
}
O.list = L
function O.find(name)
  if L[name] then return L[name] end
  local s = E.species(name)
  if not s then return nil end
  local sym = "\\mathrm{" .. s.e.sym .. "}" .. (s.charge == 0 and "" or "^{" .. (math.abs(s.charge) > 1 and math.abs(s.charge) or "") .. (s.charge > 0 and "+" or "-") .. "}")
  return { m = s.e.mass * u, q = s.charge, sym = sym, de = s.e.de, en = s.e.en:lower(), pde = s.e.de .. "-Atome", pen = s.e.en:lower() .. " atoms", element = s }
end

local function finish(ob, p)
  local c, m = O.c, ob.m
  local E0, Et = m * c * c, 0
  Et = sqrt((p * c) ^ 2 + E0 * E0)
  local r = { ob = ob, m = m, p = p, lambda = O.h / p, k = p / O.hbar, E0 = E0, Etot = Et }
  r.E = m == 0 and Et or (p * c) ^ 2 / (Et + E0)                  -- ohne Ausloeschung bei kleinen Geschwindigkeiten
  r.beta = p * c / Et
  r.v, r.gamma, r.f = r.beta * c, m > 0 and Et / E0 or nil, Et / O.h
  return r
end
function O.fromE(ob, eV)
  local T, E0 = eV * O.e, ob.m * O.c ^ 2
  if T <= 0 then return nil, "die Energie muss positiv sein" end
  return finish(ob, sqrt(T * (T + 2 * E0)) / O.c)
end
O.given = { "wavelength", "energy", "voltage", "speed", "momentum", "frequency", "temperature" }
function O.state(ob, g)
  local key, n = nil, 0
  for _, k in ipairs(O.given) do if g[k] then key, n = k, n + 1 end end
  if n ~= 1 then return nil, n == 0 and "es fehlt energy, voltage, wavelength, speed, momentum, frequency oder temperature" or "nur eine Angabe zu Energie oder Wellenlaenge ist moeglich" end
  local function need(d, w) return U.need(g[key], d, w) end
  local ok, x = pcall(function()
    if key == "wavelength" then return need("nm", "m") end
    if key == "energy" then return need("eV", "J") end
    if key == "voltage" then return need("V", "V") end
    if key == "speed" then return tostring(g.speed):match("^%s*[%d%.]+%s*c%s*$") and tonumber(tostring(g.speed):match("[%d%.]+")) * O.c or need("m/s", "m/s") end
    if key == "momentum" then return need("kg m/s", "kg m/s") end
    if key == "frequency" then return need("Hz", "Hz") end
    return need("K", "K")
  end)
  if not ok then return nil, tostring(x) end
  if x <= 0 then return nil, key .. " muss positiv sein" end
  if key == "wavelength" then return finish(ob, O.h / x) end
  if key == "momentum" then return finish(ob, x) end
  if key == "energy" then return O.fromE(ob, x / O.e) end
  if key == "voltage" then
    if ob.q == 0 then return nil, "voltage beschleunigt nur geladene Teilchen" end
    return O.fromE(ob, x * math.abs(ob.q))
  end
  if key == "frequency" then
    if ob.m > 0 then return nil, "frequency gibt es nur beim Photon" end
    return O.fromE(ob, O.h * x / O.e)
  end
  if key == "temperature" then return O.fromE(ob, 1.5 * O.kB * x) end          -- mittlere kinetische Energie 3/2 kT
  if ob.m == 0 then return nil, "ein Photon hat immer die Geschwindigkeit c" end
  local b = x / O.c
  if b >= 1 then return nil, "die Geschwindigkeit muss unter c liegen" end
  return finish(ob, ob.m * x / sqrt(1 - b * b))
end
return O
