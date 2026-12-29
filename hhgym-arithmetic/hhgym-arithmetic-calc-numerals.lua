-- hhgym-arithmetic-calc-numerals.lua -- Zahlen Ziffer fuer Ziffer: lesen, runden, umwandeln, schreiben
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local N = require('hhgym-arithmetic-calc-numerals')
--   z = N.parse("30472")    auch "-5.08", "5,08", "0.1(6)", "0.\\overline{3}", "3/4", "1 3/4",
--                           "25\\%", "30 472" und Terme wie "3/4+1/2"; nil, Fehlertext
--       z.kind = integer | decimal | fraction | mixed | percent
--       z.neg, z.int, z.frac, z.rep   Ziffernfolgen (rep = Periode), beliebig lang
--       z.q                           Bruch (hhgym-cas-rational); z.raw = {Zaehler, Nenner}
--   N.split(text)           Liste von Zahlen: mit ';' getrennt (dann ist ',' das Komma), sonst mit ','
--   N.fromq(q [, kind])     Zahl zu einem Bruch, mit Periode
--   N.digit(z, k)           Ziffer an der Stelle 10^k oder nil (ausserhalb der Zahl)
--   N.round(z, k)           auf ein Vielfaches von 10^k runden (ab 5 aufwaerts, vom Nullpunkt weg)
--   N.shift(z, k)           mal 10^k (Verschieben der Ziffern)
--   N.place("0.01")         -2; nil, wenn keine Zehnerpotenz
--   N.tex(z, o)             Formel; o = {lang=, format=auto|fraction|mixed|decimal|percent,
--                           group=auto|none|space|comma, reduce=true|false}
--   N.words(z, lang)        Zahlwort;  N.roman(n), N.fromroman(s), N.romanparts(n)
--   N.terms(z)              {{ziffer, k}, ...} fuer die Stellenwertsumme
local N = {}
local K = require("hhgym-base")
local Q = require("hhgym-cas-rational")
local trim, rep = K.trim, string.rep

local function clean(int, frac)
  int = int:gsub("^0+", "")
  return int == "" and "0" or int, frac or ""
end

-- Bruch als Dezimalzahl: Ziffern vor dem Komma, danach, Periode
local function expand(q)
  local n, d = math.abs(q.n), q.d
  local int, r = tostring(n // d), n % d
  local seen, L = {}, {}
  while r ~= 0 and not seen[r] and #L < 400 do
    if r > 9e17 then break end
    seen[r] = #L + 1
    r = r * 10
    L[#L + 1] = r // d
    r = r % d
  end
  local s = table.concat(L)
  if r ~= 0 and seen[r] then return int, s:sub(1, seen[r] - 1), s:sub(seen[r]) end
  return int, s, ""
end

function N.fromq(q, kind)
  if type(q) == "number" then q = Q.lift(q) end
  if q.x then      -- nicht mehr exakt: 12 geltende Stellen
    local z = N.parse(string.format("%.10f", q.x):gsub("0+$", ""):gsub("%.$", ""), true)
    z.inexact = true
    return z
  end
  local int, frac, per = expand(q)
  return { neg = q.n < 0, int = int, frac = frac, rep = per, q = q, raw = { math.abs(q.n), q.d },
    kind = kind or (q.d == 1 and "integer" or "decimal") }
end

local function decimalq(neg, int, frac)
  return (Q.parse((neg and "-" or "") .. int .. (frac ~= "" and "." .. frac or "")))
end

function N.parse(s, quiet)
  if type(s) == "table" then return s end
  local t = K.stripbraces(tostring(s)):gsub("^%$(.*)%$$", "%1"):gsub("\\[,;:!]", ""):gsub("~", " "):gsub("−", "-")
  t = trim((t:gsub("{,}", ","):gsub("\\overline%s*{(%d+)}", "(%1)"):gsub("\\%%", "%%"):gsub("%s*percent%s*$", "%%")))
  local neg = false
  local body = t
  local sg, rest = t:match("^([%+%-])%s*(.*)$")
  if sg then neg, body = sg == "-", rest end
  local pct = body:match("^(.-)%s*%%$")
  local u = pct or body
  if u:match("^%d%d?%d?[ ]%d%d%d") and not u:find("/") then u = u:gsub(" (%d%d%d)", "%1") end
  local z
  local a, b, c = u:match("^(%d*)[%.,]?(%d*)%((%d+)%)$")
  if a and u:find("[%.,]") then       -- Periode
    local int, frac = clean(a, b)
    if c:match("^0+$") then z = { int = int, frac = frac, rep = "" }
    elseif #b + #c <= 17 then
      local n = Q.parse(int .. (b ~= "" and "." .. b or "")) + Q.new(math.tointeger(tonumber(c)), math.tointeger(10 ^ #b) * (math.tointeger(10 ^ #c) - 1))
      z = N.fromq(n, "decimal")
      if n.x then z = nil end
    end
  else
    a, b = u:match("^(%d*)[%.,](%d+)$")
    if a then
      local int, frac = clean(a, b)
      z = { int = int, frac = frac, rep = "", kind = "decimal" }
    elseif u:match("^%d+$") then z = { int = (clean(u)), frac = "", rep = "", kind = "integer" }
    end
    if z then z.q = decimalq(neg, z.int, z.frac) end
  end
  if z then
    z.neg = neg and (z.int .. z.frac .. z.rep):find("[1-9]") ~= nil
    z.kind = z.kind or "decimal"
    if z.rep ~= "" or not z.q then z.q = z.q and (neg and -z.q or z.q) or decimalq(neg, z.int, z.frac) end
    if pct then
      z = N.fromq(z.q / 100, "percent")
    end
    return z
  end
  local w, n, d = u:match("^(%d+)%s+(%d+)%s*/%s*(%d+)$")
  if not w then w, n, d = u:match("^(%d+)%s*\\[dt]?frac%s*{(%d+)}%s*{(%d+)}$") end
  if w then
    w, n, d = math.tointeger(tonumber(w)), math.tointeger(tonumber(n)), math.tointeger(tonumber(d))
    if w and n and d and d ~= 0 then
      local q = Q.new(w) + Q.new(n, d)
      z = N.fromq(neg and -q or q, "mixed")
      z.raw = { w * d + n, d }
      return z
    end
  end
  n, d = u:match("^(%d+)%s*/%s*(%d+)$")
  if not n then n, d = u:match("^\\[dt]?frac%s*{(%d+)}%s*{(%d+)}$") end
  if n then
    n, d = math.tointeger(tonumber(n)), math.tointeger(tonumber(d))
    if n and d and d ~= 0 then
      z = N.fromq(neg and Q.new(-n, d) or Q.new(n, d), "fraction")
      z.raw = { n, d }
      return z
    end
  end
  local ok, q, kind = pcall(Q.parse, (t:gsub(",", "."):gsub("(%d)%s*:%s*(%d)", "%1/%2")))
  if ok and q then
    z = N.fromq(q, kind)
    return z
  end
  if quiet then return nil end
  return nil, "Zahl '" .. tostring(s) .. "' nicht lesbar"
end

function N.split(s)
  s = K.stripbraces(s or "")
  local L = {}
  local sep = #K.splittop(s, ";") > 1 and ";" or ","
  for _, x in ipairs(K.splittop(s, sep)) do if trim(x) ~= "" then L[#L + 1] = trim(x) end end
  return L
end

function N.digit(z, k)
  if k >= 0 then
    local i = #z.int - k
    return i >= 1 and tonumber(z.int:sub(i, i)) or nil
  end
  local i = -k
  if i <= #z.frac then return tonumber(z.frac:sub(i, i)) end
  if z.rep == "" then return nil end
  i = (i - #z.frac - 1) % #z.rep + 1
  return tonumber(z.rep:sub(i, i))
end

local function make(neg, int, frac, kind)
  int, frac = clean(int, frac)
  neg = neg and (int .. frac):find("[1-9]") ~= nil
  return { neg = neg, int = int, frac = frac, rep = "", q = decimalq(neg, int, frac),
    kind = kind or (frac == "" and "integer" or "decimal") }
end
N.make = make

-- Ziffern bis zur Stelle 10^k (abgeschnitten), dazu die naechste Ziffer
local function cut(z, k)
  local L = {}
  for i = math.max(#z.int - 1, k), k, -1 do L[#L + 1] = N.digit(z, i) or 0 end
  return L, N.digit(z, k - 1) or 0
end
local function digits(neg, L, k)       -- Ziffernliste, letzte Stelle 10^k
  local s = table.concat(L)
  if k >= 0 then return make(neg, s .. rep("0", k), "") end
  if #s <= -k then s = rep("0", 1 - k - #s) .. s end
  return make(neg, s:sub(1, #s + k), s:sub(#s + k + 1))
end
function N.round(z, k)
  local L, nxt = cut(z, k)
  if nxt >= 5 then
    local i = #L
    while i > 0 and L[i] == 9 do L[i] = 0; i = i - 1 end
    if i > 0 then L[i] = L[i] + 1 else table.insert(L, 1, 1) end
  end
  return digits(z.neg, L, k)
end
-- naechstes Vielfaches von 10^k unter- und oberhalb (echt), bei Vielfachen die Nachbarn;
-- dritter Wert: die Zahl ist selbst ein Vielfaches
function N.neighbours(z, k)
  local L = cut(z, k)
  local exact = z.rep == ""
  for i = k - 1, -#z.frac, -1 do if (N.digit(z, i) or 0) ~= 0 then exact = false end end
  local base = digits(false, L, k).q
  local st = k >= 0 and Q.new(math.tointeger(10 ^ k)) or Q.new(1, math.tointeger(10 ^ -k))
  local lo, hi = exact and base - st or base, base + st
  if z.neg then lo, hi = -hi, -lo end
  local function out(q)
    local r = N.fromq(q)
    if k < 0 and #r.frac < -k then r.frac = r.frac .. rep("0", -k - #r.frac); r.kind = "decimal" end
    return r
  end
  return out(lo), out(hi), exact
end
function N.shift(z, k)
  local int, frac = z.int, z.frac
  if k > 0 then
    if z.rep ~= "" then frac = frac .. rep(z.rep, k) end
    frac = frac .. rep("0", k - #frac)
    int, frac = int .. frac:sub(1, k), frac:sub(k + 1)
  elseif k < 0 then
    int = rep("0", 1 - k - #int) .. int
    int, frac = int:sub(1, #int + k), int:sub(#int + k + 1) .. frac
  end
  return make(z.neg, int, frac)
end
function N.place(s)
  local z = type(s) == "table" and s or N.parse(s, true)
  if not z or z.rep ~= "" or z.neg then return nil end
  local a = z.int:match("^1(0*)$")
  if a and not z.frac:find("[1-9]") then return #a end
  a = z.int == "0" and z.frac:match("^(0*)10*$")
  return a and -#a - 1 or nil
end

------------------------------------------------------------------------
-- Schreibweise
------------------------------------------------------------------------
local function group(int, o)
  local mode = o.group or "auto"
  if mode == "auto" then mode = o.lang == "en" and "comma" or "space" end
  if mode == "none" or #int < (mode == "comma" and 4 or 5) then return int end
  local sep = mode == "comma" and "{,}" or "\\,"
  local s = int:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", "")
  return (s:gsub(" ", function() return sep end))
end
function N.decimalsign(lang) return lang == "en" and "." or "{,}" end
function N.tex(z, o)
  o = o or {}
  local f = o.format
  if f == nil or f == true or f == "auto" then f = z.kind end
  local sg = z.neg and "-" or ""
  if (f == "fraction" or f == "mixed") and z.q and not z.q.x then
    local a, b = math.abs(z.q.n), z.q.d
    if o.reduce == false and z.raw then a, b = z.raw[1], z.raw[2] end
    if b == 1 then return sg .. group(tostring(a), o) end
    if f == "mixed" and a >= b then
      return sg .. a // b .. (a % b ~= 0 and "\\frac{" .. a % b .. "}{" .. b .. "}" or "")
    end
    return sg .. "\\frac{" .. a .. "}{" .. b .. "}"
  end
  if f == "percent" then
    local p = z.q and not z.q.x and N.fromq(z.q * 100) or N.shift(z, 2)
    return N.tex(p, { lang = o.lang, group = o.group, format = "decimal" }) .. "\\,\\%"
  end
  local s = sg .. group(z.int, o)
  if z.frac .. z.rep ~= "" then
    s = s .. N.decimalsign(o.lang) .. z.frac
    if z.rep ~= "" then s = s .. "\\overline{" .. z.rep .. "}" end
  end
  return s
end
-- reine Zahl zum Weiterrechnen
function N.raw(z, digits)
  if z.rep == "" and #z.frac <= (digits or 12) then
    return (z.neg and "-" or "") .. z.int .. (z.frac ~= "" and "." .. z.frac or "")
  end
  return K.fmt(Q.value(z.q), digits or 10)
end
function N.terms(z)
  local L = {}
  for k = #z.int - 1, -#z.frac, -1 do
    local d = N.digit(z, k)
    if d and d ~= 0 then L[#L + 1] = { d, k } end
  end
  return L
end

------------------------------------------------------------------------
-- Zahlwoerter
------------------------------------------------------------------------
local G = {
  ones = { [0] = "null", "eins", "zwei", "drei", "vier", "fünf", "sechs", "sieben", "acht", "neun", "zehn", "elf",
    "zwölf", "dreizehn", "vierzehn", "fünfzehn", "sechzehn", "siebzehn", "achtzehn", "neunzehn" },
  tens = { "zehn", "zwanzig", "dreißig", "vierzig", "fünfzig", "sechzig", "siebzig", "achtzig", "neunzig" },
}
local E = {
  ones = { [0] = "zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven",
    "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen" },
  tens = { "ten", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety" },
}
local big = { "M", "B", "Tr", "Quadr", "Quint", "Sext", "Sept", "Okt", "Non", "Dez" }
local bigen = { "thousand", "million", "billion", "trillion", "quadrillion", "quintillion", "sextillion", "septillion",
  "octillion", "nonillion", "decillion", "undecillion", "duodecillion", "tredecillion", "quattuordecillion",
  "quindecillion", "sexdecillion", "septendecillion", "octodecillion", "novemdecillion", "vigintillion" }
local hy = "\\-"       -- Trennstelle

-- 1..999; last: Endung der Eins ("eins", "ein", "eine")
local function de999(n, last)
  local s = ""
  local h, r = n // 100, n % 100
  if h > 0 then s = (h == 1 and "ein" or G.ones[h]) .. hy .. "hundert" .. (r > 0 and hy or "") end
  if r == 0 then return s end
  if r == 1 then return s .. last end
  if r < 20 then return s .. G.ones[r] end
  local t, o = r // 10, r % 10
  if o == 0 then return s .. G.tens[t] end
  return s .. (o == 1 and "ein" or G.ones[o]) .. hy .. "und" .. hy .. G.tens[t]
end
local function triples(int)
  local L = {}
  while #int > 0 do L[#L + 1] = tonumber(int:sub(-3)); int = int:sub(1, -4) end
  return L          -- L[1] = Einer
end
local function deint(int)
  if not int:find("[1-9]") then return G.ones[0] end
  local T, out = triples(int), {}
  if #T > 2 * #big + 2 then return nil end
  for i = #T, 3, -1 do
    if T[i] > 0 then
      local j = i - 3                       -- 0 Million, 1 Milliarde, 2 Billion ...
      local stem, odd = big[j // 2 + 1], j % 2 == 1
      local name = stem .. (odd and "illiarde" or "illion")
      out[#out + 1] = de999(T[i], "eine") .. " " .. name .. (T[i] > 1 and (odd and "n" or "en") or "")
    end
  end
  local s = ""
  if (T[2] or 0) > 0 then s = de999(T[2], "ein") .. hy .. "tausend" .. (T[1] > 0 and hy or "") end
  if T[1] > 0 then s = s .. de999(T[1], "eins") end
  if s ~= "" then out[#out + 1] = s end
  return table.concat(out, " ")
end
local function en999(n, conj)
  local h, r = n // 100, n % 100
  local s = h > 0 and E.ones[h] .. " hundred" or ""
  if r == 0 then return s end
  local w = r < 20 and E.ones[r] or E.tens[r // 10] .. (r % 10 > 0 and "-" .. E.ones[r % 10] or "")
  if h > 0 then return s .. " and " .. w end
  return (conj and "and " or "") .. w
end
local function enint(int)
  if not int:find("[1-9]") then return E.ones[0] end
  local T, out = triples(int), {}
  if #T > #bigen + 1 then return nil end
  for i = #T, 1, -1 do
    if T[i] > 0 then out[#out + 1] = en999(T[i], i == 1 and #out > 0) .. (i > 1 and " " .. bigen[i - 1] or "") end
  end
  return table.concat(out, " ")
end
local function upper(s) return (s:gsub("^%l", string.upper):gsub("^ü", "Ü")) end
local function depart(d)          -- Name des Bruchteils: Viertel, Hundertstel
  if d == 2 then return nil end
  local w = deint(tostring(d))
  local r = d % 100
  if r == 1 then w = w:gsub("eins$", "ein") .. "tel"
  elseif r == 3 then w = w:gsub("drei$", "drittel")
  elseif r == 7 then w = w:gsub("sieben$", "siebtel")
  elseif r == 8 then w = w .. "el"
  elseif r > 0 and r < 20 then w = w .. "tel"
  else w = w .. "stel" end
  if d % 1000 == 0 or d % 100 == 0 then w = w:gsub("^ein\\%-", "") end      -- Hundertstel, Tausendstel
  return upper(w)
end
local ordinal = { one = "first", two = "second", three = "third", five = "fifth", eight = "eighth", nine = "ninth", twelve = "twelfth" }
local function enpart(d, plural)
  if d == 2 then return plural and "halves" or "half" end
  if d == 4 then return plural and "quarters" or "quarter" end
  local w = enint(tostring(d)):gsub("^one ", "")
  local head, tail = w:match("^(.-)(%a+)$")
  tail = ordinal[tail] or (tail:gsub("y$", "ie") .. "th")
  return (head .. tail):gsub(" ", "-") .. (plural and "s" or "")
end
local function fraction(n, d, lang)
  if lang == "en" then return enint(tostring(n)) .. " " .. enpart(d, n ~= 1) end
  if d == 2 then return n == 1 and "ein halb" or deint(tostring(n)) .. " Halbe" end
  local a = deint(tostring(n)):gsub("eins$", "ein")
  return a .. " " .. depart(d)
end
function N.words(z, lang, kind)
  local en = lang == "en"
  local W = en and enint or deint
  local minus = z.neg and "minus " or ""
  kind = kind or z.kind
  if kind == "percent" then
    local p = N.fromq(z.q * 100)
    p.neg = false
    return minus .. N.words(p, lang) .. (en and " percent" or " Prozent")
  end
  if (kind == "fraction" or kind == "mixed") and z.raw and z.raw[2] ~= 1 then
    local a, b = z.raw[1], z.raw[2]
    if b >= 1000000 then return nil end
    if kind == "mixed" and a >= b then
      local w, r = a // b, a % b
      if r == 0 then return minus .. W(tostring(w)) end
      if en then return minus .. W(tostring(w)) .. " and " .. (r == 1 and b <= 4 and "a " .. enpart(b) or fraction(r, b, lang)) end
      return minus .. (w == 1 and "ein Ganzes" or W(tostring(w)) .. " Ganze") .. " und " .. fraction(r, b, lang)
    end
    return minus .. fraction(a, b, lang)
  end
  local s = W(z.int)
  if not s then return nil end
  if z.frac .. z.rep ~= "" then
    s = s .. (en and " point" or " Komma")
    local O = en and E.ones or G.ones
    for c in z.frac:gmatch("%d") do s = s .. " " .. O[tonumber(c)] end
    if z.rep ~= "" then
      s = s .. (en and "" or " Periode")
      for c in z.rep:gmatch("%d") do s = s .. " " .. O[tonumber(c)] end
      if en then s = s .. " recurring" end
    end
  end
  return minus .. s
end

------------------------------------------------------------------------
-- Roemische Zahlen
------------------------------------------------------------------------
local roman = { { "M", 1000 }, { "CM", 900 }, { "D", 500 }, { "CD", 400 }, { "C", 100 }, { "XC", 90 }, { "L", 50 },
  { "XL", 40 }, { "X", 10 }, { "IX", 9 }, { "V", 5 }, { "IV", 4 }, { "I", 1 } }
-- Bausteine: {{"M", 1000}, {"CM", 900}, ...}; nur 1 bis 3999
function N.romanparts(n)
  n = math.tointeger(n)
  if not n or n < 1 or n > 3999 then return nil end
  local L = {}
  for _, r in ipairs(roman) do
    while n >= r[2] do L[#L + 1] = r; n = n - r[2] end
  end
  return L
end
function N.roman(n)
  local L = N.romanparts(n)
  if not L then return nil end
  local s = {}
  for i, r in ipairs(L) do s[i] = r[1] end
  return table.concat(s)
end
-- Wert; nil bei falscher Schreibweise, dazu ein Hinweis
function N.fromroman(s)
  s = trim(s):upper()
  local v = { I = 1, V = 5, X = 10, L = 50, C = 100, D = 500, M = 1000 }
  local sum, last = 0, 0
  for c in s:reverse():gmatch(".") do
    local x = v[c]
    if not x then return nil, "'" .. s .. "' ist keine römische Zahl" end
    if x < last then sum = sum - x else sum = sum + x; last = x end
  end
  local right = N.roman(sum)
  if right ~= s then
    return nil, "'" .. s .. "' ist keine richtige römische Zahl" .. (right and ", gemeint ist wohl " .. right .. " = " .. sum or "")
  end
  return sum
end

return N
