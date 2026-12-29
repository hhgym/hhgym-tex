-- hhgym-sets-calc-numbersets.lua -- Zahlen den Zahlenbereichen N, Z, Q, R, C, H zuordnen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local Z = require('hhgym-sets-calc-numbersets')
--   k, tex, v = Z.classify(s, zero)  k = 1 (N), 2 (Z), 3 (Q), 4 (R), 5 (C), 6 (H, Quaternionen)
--        oder nil, Grund; v = Wert der reellen Zahlen
--        s wie -3, 1/2, 0.5, {0,5}, sqrt(2), pi, 2+3i, 1+2i-j+k oder in LaTeX: \frac{1}{2},
--        \sqrt[3]{8}, 0.\overline{3}; zero = false: 0 gehoert nicht zu N
--        tex: Schreibweise ohne $; Dezimaltrenner ist \setsdot
--   Z.level = { N = 1, Z = 2, Q = 3, R = 4, C = 5, H = 6 }
local Z = { level = { N = 1, Z = 2, Q = 3, R = 4, C = 5, H = 6 } }
local K = require("hhgym-base")
local abs, floor = math.abs, math.floor

local function braces(s, i)          -- Inhalt der Klammer ab i, Stelle danach
  local depth = 0
  for k = i, #s do
    local c = s:sub(k, k)
    if c == "{" then depth = depth + 1 elseif c == "}" then
      depth = depth - 1
      if depth == 0 then return s:sub(i + 1, k - 1), k + 1 end
    end
  end
end
-- Argument eines Makros: {...} oder ein Zeichen
local function arg(s, i)
  i = s:find("%S", i)
  if not i then return "", #s + 1 end
  if s:sub(i, i) == "{" then
    local a, j = braces(s, i)
    return a or "", j or #s + 1
  end
  return s:sub(i, i), i + 1
end
local function plain(s)
  s = s:gsub("\\left", ""):gsub("\\right", ""):gsub("\\[,;:! ]", ""):gsub("\\[dt]frac", "\\frac")
  s = s:gsub("\\cdot", "*"):gsub("\\times", "*"):gsub("\\pi", " pi "):gsub("π", " pi "):gsub("−", "-")
  s = s:gsub("\\mathrm%s*{?%s*([eijk])%s*}?", " %1 "):gsub("{,}", "."):gsub("(%d),(%d)", "%1.%2")
  s = s:gsub("√%s*(%d+)", "sqrt(%1)"):gsub("√", "sqrt")
  while true do
    local i, j = s:find("\\frac")
    if not i then break end
    local a, b, k
    a, k = arg(s, j + 1); b, k = arg(s, k)
    s = s:sub(1, i - 1) .. "((" .. a .. ")/(" .. b .. "))" .. s:sub(k)
  end
  while true do
    local i, j = s:find("\\sqrt")
    if not i then break end
    local n, k = s:match("^%s*%[([^%]]*)%]()", j + 1)
    local a
    a, k = arg(s, k or j + 1)
    s = s:sub(1, i - 1) .. (n and "root(" .. a .. "," .. n .. ")" or "sqrt(" .. a .. ")") .. s:sub(k)
  end
  s = s:gsub("[{]", "("):gsub("[}]", ")")
  s = s:gsub("([%d%)])%s*(%a)", "%1*%2"):gsub("([%d%)])%s*(%()", "%1*%2")
  return s
end
-- 3*e nicht mit Exponentialschreibweise verwechseln: 1e3 -> 1*e3 waere falsch
local function guard(s) return (s:gsub("(%d)%*e([%+%-]?%d)", "%1e%2")) end

local function totex(s)
  if s:find("\\") or s:find("√") or s:find("π") then
    return (s:gsub("√%s*(%d+)", "\\sqrt{%1}"):gsub("π", "\\pi "):gsub("{,}", "\\setsdot "):gsub("(%d)[%.,](%d)", "%1\\setsdot %2")
      :gsub("(%d)[%.,](\\overline)", "%1\\setsdot %2"))
  end
  s = s:gsub("%s+", ""):gsub("%^(%b())", function(a) return "^{" .. a:sub(2, -2) .. "}" end)
  s = s:gsub("sqrt%(([^()]*)%)", "\\sqrt{%1}"):gsub("root%(([^(),]*),([^()]*)%)", "\\sqrt[%2]{%1}")
  s = s:gsub("%(([^()]*)%)/%(([^()]*)%)", "\\frac{%1}{%2}"):gsub("(\\sqrt%b{})/(%d+)", "\\frac{%1}{%2}")
  s = s:gsub("([%d%.]+)/([%d%.]+)", "\\frac{%1}{%2}")
  s = s:gsub("%*", "\\cdot "):gsub("%f[%a]pi%f[%A]", "\\pi "):gsub("%^(%-?%d+)", "^{%1}")
  s = s:gsub("(%d)[%.,](%d)", "%1\\setsdot %2"):gsub("%f[%a]([ijk])%f[%A]", "\\mathrm{%1}"):gsub("%f[%a]e%f[%A]", "\\mathrm{e}")
  return s
end

local function rational(v)
  for q = 1, 1000 do
    local p = v * q
    if abs(p - floor(p + 0.5)) < 1e-12 * math.max(1, abs(p)) * 4 then return q end
  end
end

function Z.classify(str, zero)
  local s = K.stripbraces(K.trim(str):gsub("^%$", ""):gsub("%$$", ""))
  local tex = totex(s)
  local function int(v) if v > 0 or (v == 0 and zero ~= false) then return 1 end return 2 end
  -- periodische Dezimalbrueche
  local sign, a, b, p = s:match("^([%-+]?)(%d+){?[%.,]}?(%d*)\\overline%s*{?(%d+)}?$")
  if p then
    local v = tonumber(a) + (tonumber("0." .. (b == "" and "0" or b))) + tonumber(p) / (10 ^ #p - 1) / 10 ^ #b
    if abs(v - floor(v + 0.5)) < 1e-12 then return int((sign == "-" and -1 or 1) * floor(v + 0.5)), tex, sign == "-" and -v or v end
    return 3, tex, sign == "-" and -v or v
  end
  local e = guard(plain(s))
  local env = function(i, j, k)
    return K.mathenv("deg", { i = i, j = j or 0, k = k or 0, root = function(x, n)
      if x < 0 and n % 2 == 1 then return -(-x) ^ (1 / n) end
      return x ^ (1 / n) end })
  end
  local v, err = K.eval(e, env(0))
  if not v then return nil, err or "keine Zahl" end
  if e:find("%f[%a][ijk]%f[%A]") then
    -- linear in den Einheiten? Beitraege von i, j, k einzeln und zusammen
    local function f(i, j, k) local x = K.eval(e, env(i, j, k)); return x and x - v or 0 / 0 end
    local di, dj, dk = f(1, 0, 0), f(0, 1, 0), f(0, 0, 1)
    local size = 1e-9 * (1 + abs(di) + abs(dj) + abs(dk))
    if not (abs(f(2, 2, 2) - 2 * (di + dj + dk)) < size and abs(f(1, 1, 1) - (di + dj + dk)) < size
      and abs(f(2, 0, 0) - 2 * di) < size and abs(f(0, 2, 0) - 2 * dj) < size) then
      return nil, "komplexe Zahl bitte als a+bi, Quaternion als a+bi+cj+dk angeben"
    end
    if abs(dj) + abs(dk) > 1e-12 then return 6, tex end
    if abs(di) > 1e-12 then return 5, tex end
  end
  if v ~= v then return 5, tex end                    -- Wurzel aus negativer Zahl
  if abs(v) == math.huge then return nil, "keine Zahl (Division durch 0)" end
  local r = floor(v + 0.5)
  if abs(v - r) < 1e-12 * math.max(1, abs(v)) then return int(r), tex, r end
  if not e:find("[%a^]") or e:find("^[%d%.]+e[%+%-]?%d+$") then return 3, tex, v end
  return rational(v) and 3 or 4, tex, v
end

return Z
