-- hhgym-atom.lua -- Rechenkern von hhgym-atom (Atommodelle, Uebergaenge, Termschemata, Orbitale)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Aufrufe aus TeX:
--   T.run{cmd=, opts=, args={..}, lang=, solutions=, hash=, outfile=}   schreibt ein Bild
--   T.text(cmd, opts, args, lang, solutions, step, highlight)   Text;  T.raw(gegenstand, groesse)   rohe Zahl
-- Teile: -shells (Bohr- und Schalenmodell), -transition (Uebergaenge, Photonen), -levels (Niveauschema),
-- -values (Werte, Konfigurationen, Rechenwege) sowie je Bibliothek einer: -terms, -spectra, -history, -reactions,
-- -configuration, -waves, -radial, -orbitals, -molecules. Ein Teil ergaenzt T.cmd.<Befehl>(q, m, C, args), T.known.<Befehl>,
-- T.texts.<Befehl>(m, C, args) und T.textknown.<Befehl>. Daten: hhgym-atom-calc-elements, -calc-levels.
-- Zahlen, Achsen, Rechenwege und die Aufrufe stehen in hhgym-base-figure.lua.
local T = require("hhgym-base-figure").new { prefix = "atom", package = "hhgym-atom", options = "atomDraw;atomLevels" }
local K, warn, trim = T.K, T.warn, T.K.trim
local max, abs = math.max, math.abs
local E = require("hhgym-atom-calc-elements")
local V = require("hhgym-atom-calc-levels")
local Col = require("hhgym-lux-calc-color")
T.E, T.V, T.Col = E, V, Col

------------------------------------------------------------------------
-- Teilchen und Photonen
------------------------------------------------------------------------
-- Bereich einer Wellenlaenge und Farbe
function T.light(nm)
  local region, col = T.spectral(nm)
  return region, T.bw and "black" or col
end
function T.spectral(nm)
  if not nm then return "unknown", "atomphoton" end
  if nm < 10 then return "xray", "atomxray" end
  if nm < 380 then return "ultraviolet", "atomultraviolet" end
  if nm > 1e6 then return "radio", "atomradio" end
  if nm > 780 then return "infrared", "atominfrared" end
  return "visible", Col.rgbspec(Col.wl_rgb(nm))
end
-- Symbol eines Nuklids oder Ions
function T.symbol(s, o)
  o = o or {}
  local a, z = o.mass ~= false and s.a or "", o.number ~= false and s.z or ""
  local up = s.charge == 0 and "" or "^{" .. (abs(s.charge) > 1 and abs(s.charge) or "") .. (s.charge > 0 and "+" or "-") .. "}"
  local pre = (a ~= "" or z ~= "") and "{}^{" .. (a ~= "" and ("\\hphantom{%s}"):format(("0"):rep(max(0, #tostring(z) - #tostring(a)))) or "") .. a ..
    "}_{" .. ("\\hphantom{%s}"):format(z == "" and "" or ("0"):rep(max(0, #tostring(a) - #tostring(z)))) .. z .. "}" or ""
  return pre:gsub("\\hphantom{}", "") .. "\\mathrm{" .. s.e.sym .. "}" .. up
end

------------------------------------------------------------------------
-- Gegenstand eines Befehls: Element, Ion, Isotop oder beruehmte Linie, dazu eigene Optionen
------------------------------------------------------------------------
function T.species(name, quiet)
  local s, err = E.species(name)
  if not s and name and name:find(",") then s = E.species((T.subject(name))) end   -- Optionen aus \atomDefine
  if s then return s end
  if not quiet then warn(err .. ", es gilt H") end
  return not quiet and E.species("H") or nil
end
-- Uebergang "3>2", "1>3>2>1", "inf>2", "3p>3s" -> Liste der Stationen
function T.stations(s)
  local r = {}
  s = trim(K.stripbraces(s)):gsub("%->", ">")
  for w in s:gmatch("[^>]+") do r[#r + 1] = trim(w) end
  if #r < 2 then warn("Uebergang '" .. s .. "' nicht lesbar, erwartet z. B. 3>2") return nil end
  for i, w in ipairs(r) do
    if w == "inf" or w == "infinity" or w == "free" or w == "oo" then r[i] = "inf" else r[i] = tonumber(w) or w end
  end
  return r
end
-- Liste von Uebergaengen mit eigenen Optionen: {3>2, {4>2, label=none}}
function T.transitions(v)
  local L = {}
  local pieces = K.splittop(K.stripbraces(type(v) == "string" and v or ""))
  -- ein einziger Weg mit Optionen: {{1>3, by=collision}} hat seine inneren Klammern schon verloren
  if #pieces > 1 and pieces[1]:find(">") and trim(pieces[2]):find("^%a[%a ]*=") then pieces = { table.concat(pieces, ",") } end
  for _, s in ipairs(pieces) do
    s = K.stripbraces(trim(s))
    if s ~= "" then
      local first, rest = T.subject(s)
      L[#L + 1] = { path = first, opts = rest }
    end
  end
  return L
end

T.load("transition,shells,levels,values")
return T
