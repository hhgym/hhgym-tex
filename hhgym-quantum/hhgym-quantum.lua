-- hhgym-quantum.lua -- Rechenkern von hhgym-quantum (Quantenobjekte, Potentiale, Versuche mit einzelnen Quanten)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Aufrufe aus TeX (T.run, T.text, T.raw), Zahlen, Achsen und Rechenwege: siehe hhgym-base-figure.lua.
-- Teile: -parts (Bauteile fuer Versuche), -potential (Potentiale und Zustaende), -values (Werte, Rechenwege) und je Bibliothek
-- einer: -photons, -matter, -interferometer, -packets, -tunnelling, -spin, -qubits, -entanglement, -precision, -statistics,
-- -bands, -worksheet. Rechnung ohne Zeichnung: hhgym-quantum-calc-*.lua und hhgym-cas-schroedinger.lua.
-- T.A ist der Kern von hhgym-atom: Photonen in der wahren Farbe, Pfeile in Niveauschemata, Elemente.
--
--   T.q(v, einheit, default)     Zahl mit Einheit -> Wert in dieser Einheit ("54 V", "0.5" gilt in <einheit>)
--   T.object(name, m)            Quantenobjekt mit Angaben -> Zustand (hhgym-quantum-calc-objects), Objekt
--   T.many(C, ob, n)             "Elektron", "Elektronen"
local T = require("hhgym-base-figure").new { prefix = "quant", package = "hhgym-quantum",
  options = "quantDraw;quantPhotocell;quantDiffractionTube;quantBragg;quantDavissonGermer;quantDoubleSlit;quantUncertainty;quantEvolution;" ..
    "quantBarrier;quantTransmission;quantAlphaDecay;quantBloch;quantMeasure;quantBell;quantDistribution;quantLevels" }
local A = require("hhgym-atom")
local U = require("hhgym-base-units")
local O = require("hhgym-quantum-calc-objects")
T.A, T.U, T.O, T.V = A, U, O, A.V
local warn = T.warn

local run = T.run
function T.run(q) A.bw = q.bw return run(q) end


function T.q(v, unit, default)
  if v == nil or v == true or v == "" then return default end
  if type(v) == "number" then return v end
  v = T.K.stripbraces(v)
  local x = tonumber(v) or T.K.eval(v)
  if x then return x end
  if unit == "1" then warn("'" .. v .. "' ist keine Zahl") return default end
  local ok, r = pcall(U.need, v, unit, unit)
  if not ok then warn(tostring(r)) return default end
  return r / U.parse(unit).f
end
function T.object(name, m, default)
  local ob = O.find(name)
  if not ob then warn("Quantenobjekt '" .. name .. "' unbekannt, es gilt electron") ob = O.find("electron") end
  if m.mass then ob = setmetatable({ m = T.q(m.mass, "u", 1) * U.const.u.value }, { __index = ob }) end
  local s, err = O.state(ob, m)
  if not s and default then s, err = O.state(ob, default) end
  if not s then warn((name or "") .. ": " .. err) s = O.fromE(ob, 100) end
  return s, ob
end
O.keys = "wavelength;energy;voltage;speed;momentum;frequency;temperature;mass"
function T.many(C, ob, n)
  if n == 1 then return C.lang == "de" and ob.de or ob.en end
  return C.lang == "de" and ob.pde or ob.pen
end
function T.meters(C, m, p) return T.length(C, m * 1e9, p) end
-- Zahl mit Zehnerpotenz und Einheit
function T.si(C, x, unit, p) return T.sig(C, x, p or 3) .. "\\,\\mathrm{" .. unit .. "}" end

T.load("parts,potential,values")
return T
