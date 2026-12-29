-- hhgym-base.lua -- Grundfunktionen der hhgym-tex-Pakete: Optionen, Zahlen, Ausgabe
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local K = require('hhgym-base')
--   K.trim(s), K.splittop(s, sep), K.stripbraces(s)
--   K.parse(s)              -> { map = {schluessel = wert|true}, order = {{k,v,raw}} }
--   K.mathenv('deg'|'rad')  -> Umgebung fuer Ausdruecke (Winkel in Grad oder Bogenmass)
--   K.eval(s, env)          -> Zahl oder nil, Fehlertext
--   K.compile(s, "x, y", env) -> Funktion f(x, y) oder nil, Fehlertext; Schreibweise siehe hhgym-cas-reader
--   K.bool(v, default), K.fmt(x, digits), K.warner(paket)
--   K.text(v, default)      -> Text ohne Klammern; Vorgabe, wenn v fehlt oder nur ein Schalter ist
--   K.items(s, sep)         -> Teile zwischen den Zeichen sep (Vorgabe ";"), ohne leere
--   K.groups(v)             -> Inhalte der Gruppen {a}{b}
--   K.join(...)             -> Optionen mit Komma verbinden, leere und nil weglassen
--   K.concat(...)           -> Listen aneinanderhaengen;  K.strings(L) -> Liste aus Texten
--   K.multiples(a, b, st)   -> Vielfache von st in [a, b] (hoechstens 400)
local K = {}

local floor, ceil, log = math.floor, math.ceil, math.log

-- Text und Zahlausgabe wie im Rechenpaket hhgym-cas
local S = require("hhgym-cas-text")
K.trim, K.splittop, K.stripbraces, K.fmt = S.trim, S.splittop, S.stripbraces, S.fmt
local trim = K.trim

-- Optionen und Ausdruecke: hhgym-cas-input
local I = require("hhgym-cas-input")
K.findeq, K.parse, K.mathenv, K.degenv, K.radenv, K.eval = I.findeq, I.parse, I.mathenv, I.degenv, I.radenv, I.eval
K.compile = require("hhgym-cas-reader").compile

function K.bool(v, default)
  if v == nil then return default end
  if v == true or v == false then return v end
  local s = trim(tostring(v)):lower()
  if s == "false" or s == "none" or s == "no" or s == "0" or s == "off" then return false end
  return true
end

-- Hilfen fuer Texte und Listen
function K.text(v, default)
  if v == nil or v == true then return default end
  return trim(K.stripbraces(tostring(v)))
end
function K.items(s, sep)
  local L = {}
  for x in tostring(s or ""):gmatch("[^" .. (sep or ";") .. "]+") do
    x = trim(x)
    if x ~= "" then L[#L + 1] = x end
  end
  return L
end
function K.groups(v)
  local L = {}
  if type(v) == "string" then for g in v:gmatch("%b{}") do L[#L + 1] = trim(g:sub(2, -2)) end end
  return L
end
function K.join(...)
  local t = {}
  for i = 1, select("#", ...) do
    local s = select(i, ...)
    if s and s ~= "" then t[#t + 1] = s end
  end
  return table.concat(t, ",")
end
function K.concat(...)
  local r = {}
  for _, L in ipairs { ... } do for _, x in ipairs(L) do r[#r + 1] = x end end
  return r
end
function K.strings(L) local t = {} for i, x in ipairs(L) do t[i] = tostring(x) end return t end
function K.multiples(a, b, st)
  local L = {}
  if st and st > 0 and (b - a) / st < 400 then
    for i = ceil(a / st - 1e-9), floor(b / st + 1e-9) do L[#L + 1] = i * st end
  end
  return L
end

-- Warnungen ins Log (unter texlua auf stderr); label Vorgabe "Warnung"
function K.warner(pkg, label)
  local head = pkg .. " " .. (label or "Warnung") .. ": "
  return function(msg)
    if texio and texio.write_nl then
      texio.write_nl("term and log", head .. msg)
    else
      io.stderr:write(head .. msg .. "\n")
    end
  end
end

-- Kopfzeile jeder Ergebnisdatei (siehe hhgym-base.sty)
function K.cachehead(hash) return "\\hhgymcachedhash{" .. (hash or "") .. "}%" end

return K
