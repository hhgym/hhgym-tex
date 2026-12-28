-- hhgym-cas-text.lua -- Eingaben zerlegen und Zahlen ausgeben
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local S = require('hhgym-cas-text')
--   S.trim(s)               ohne Leerzeichen am Rand
--   S.splittop(s, sep)      an Trennzeichen der obersten Ebene trennen
--   S.stripbraces(s)        ohne aeussere Klammern {..}
--   S.fmt(x, digits)        feste Nachkommastellen (Vorgabe 4), Nullen am Ende weg
--   S.word(o, de, en)       Text in einer Formel, Englisch bei o.lang == "en"
local S = {}

function S.trim(s) return (tostring(s):gsub("^%s+", ""):gsub("%s+$", "")) end
local trim = S.trim

-- an Trennzeichen der obersten Ebene trennen ({}, (), [] werden beachtet;
-- der TeX-Abstand \, trennt nicht)
function S.splittop(s, sep)
  sep = sep or ","
  s = s or ""
  local out, depth, cur = {}, 0, {}
  for i = 1, #s do
    local ch = s:sub(i, i)
    if ch == "{" or ch == "(" or ch == "[" then depth = depth + 1
    elseif ch == "}" or ch == ")" or ch == "]" then depth = depth - 1 end
    local thin = ch == "," and s:sub(i - 1, i - 1) == "\\" and s:sub(i - 2, i - 2) ~= "\\"
    if ch == sep and depth == 0 and not thin then
      out[#out + 1] = table.concat(cur); cur = {}
    else cur[#cur + 1] = ch end
  end
  out[#out + 1] = table.concat(cur)
  return out
end

-- aeussere, zusammengehoerende Klammern {..} entfernen
function S.stripbraces(s)
  s = trim(s or "")
  while s:sub(1, 1) == "{" and s:sub(-1) == "}" do
    local depth, ok = 0, true
    for i = 1, #s do
      local ch = s:sub(i, i)
      if ch == "{" then depth = depth + 1 elseif ch == "}" then depth = depth - 1 end
      if depth == 0 and i < #s then ok = false; break end
    end
    if not ok then break end
    s = trim(s:sub(2, -2))
  end
  return s
end

-- feste Nachkommastellen, Nullen am Ende weg, nie "-0", nan -> 0
function S.fmt(x, digits)
  if x ~= x then x = 0 end
  local s = string.format("%." .. (digits or 4) .. "f", x)
  if s:find("%.") then s = s:gsub("0+$", ""):gsub("%.$", "") end
  if s == "-0" then s = "0" end
  return s
end

function S.word(o, de, en) return "\\text{" .. (o.lang == "en" and en or de) .. "}" end

return S
