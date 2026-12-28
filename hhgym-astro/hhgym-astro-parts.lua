-- hhgym-astro-parts.lua -- gemeinsame Hilfen der Module von hhgym-astro
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local P = require('hhgym-astro-parts')
--   P.guard(err)                      -> guard(f): Fehler in f werden zur Meldung err(text)
--   P.guardspace(guard)               -> wie guard, dazu ~ als \nobreakspace (feste Kategoriecodes)
--   P.L(lang, de, en), P.fmtnum(x, digits, lang), P.f3(x), P.point(x, y)
--   P.quantity(s, unit, d)            Groesse als Zahl in unit; ohne Einheit die Zahl selbst
--   P.numbers(s, d)                   Liste von Zahlen, getrennt durch , oder ;
--   P.tikzrest(O, known), P.opt(base, rest)   unbekannte Schluessel als TikZ-Optionen
--   P.head(m, opts)                   Beginn einer Achse mit width, height, title, axis aus m
--   P.sample(f, a, b, n, logx)        Punkte einer Kurve fuer coordinates {..}
--   P.dataplots(A, sep)               -> dataplots(out, reg, m, spec, style, lang): Messreihen aus m.data
local K = require('hhgym-base')
local U = require('hhgym-base-units')
local log10 = math.log10
local P = {}

function P.guard(err)
  return function(f)
    return function(...)
      local ok, r = pcall(f, ...)
      if ok then return r end
      return err(tostring(r))
    end
  end
end
function P.guardspace(guard)
  return function(f)
    return guard(function(...) return (f(...):gsub("~", "\\nobreakspace{}")) end)
  end
end

function P.L(lang, de, en) return lang == "de" and de or en end
function P.fmtnum(x, digits, lang)
  local s = string.format("%." .. (digits or 1) .. "f", x)
  if s:match("^%-0%.?0*$") then s = s:sub(2) end
  if lang == "de" then s = s:gsub("%.", "{,}") end
  return s
end
function P.f3(x)
  local s = string.format("%.3f", x)
  return s == "-0.000" and "0.000" or s
end
function P.point(x, y) return "(" .. P.f3(x) .. "," .. P.f3(y) .. ")" end
local function f5(x) return string.format("%.5g", x) end

function P.quantity(s, unit, d)
  if s == nil then return d end
  s = K.trim(tostring(s))
  return K.eval(s) or U.need(s, unit, unit) / U.parse(unit).f
end
function P.numbers(s, d)
  s = K.stripbraces(tostring(s or d))
  if s == "" then s = d end
  local out = {}
  for _, x in ipairs(K.items(s, ",;")) do out[#out + 1] = K.eval(x) end
  return out
end

function P.tikzrest(O, known)
  local t = {}
  for _, it in ipairs(O.order) do
    if not known[it.k] then t[#t + 1] = it.raw end
  end
  return table.concat(t, ",")
end
function P.opt(base, rest) return "[" .. K.join(base, rest) .. "]" end

function P.head(m, opts)
  opts = "astro axis, width=" .. (m.width or "11cm") .. ", height=" .. (m.height or "7cm") .. ", " .. opts
  if m.title then opts = opts .. ", title={" .. K.stripbraces(tostring(m.title)) .. "}" end
  if m.axis then opts = opts .. "," .. K.stripbraces(tostring(m.axis)) end
  return "\\begin{axis}[" .. opts .. "]"
end
function P.sample(f, a, b, n, logx)
  local pts = {}
  for k = 0, n do
    local x = logx and 10 ^ (log10(a) + k / n * (log10(b) - log10(a))) or a + k / n * (b - a)
    local y = f(x)
    if y and y == y and y ~= math.huge and y ~= -math.huge then
      pts[#pts + 1] = "(" .. f5(x) .. "," .. f5(y) .. ")"
    end
  end
  return table.concat(pts, " ")
end
function P.dataplots(A, sep)
  return function(out, reg, m, spec, style, lang)
    if not m.data then return end
    for _, nm in ipairs(K.items(K.stripbraces(tostring(m.data)), sep)) do
      out[#out + 1] = A.data(reg, nm, spec, style, lang)
    end
  end
end

return P
