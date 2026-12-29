-- hhgym-astro-calc-calendar.lua -- Kalenderrechnung: Kalender verschiedener Kulturen, Wochentag,
-- Kalenderwoche, Osterdatum, Feiertage
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Tage als Julianische Tageszahl des Mittags (ganze Zahl; 1. Januar 2000 = 2451545).
--   local C = require('hhgym-astro-calc-calendar')
--   C.calendars[name].from(n)    Jahr, Monat, Tag (und weitere Angaben)
--   C.calendars[name].to(y, m, d)  Tageszahl
--       gregorian, julian, islamic (tabellarisch, buergerlich), hebrew, persian (33-Jahre-Zyklus),
--       coptic, ethiopic, indian, republican (franzoesisch, Regel nach Romme), maya, roman
--   C.weekday(n)                 0 = Sonntag .. 6 = Samstag
--   C.isoweek(n)                 Jahr, Woche, Wochentag (1 = Montag)
--   C.easter(y), C.easterjulian(y)  Ostersonntag als Tageszahl
--   C.holidays(y, land)          Feiertage in Deutschland { [n] = {de, en} }; land wie BE, BY, "" = bundesweit
--   C.monthlength(name, y, m)
-- Quellen: J. Meeus, Astronomical Algorithms, Kap. 7 bis 9; E. M. Reingold und
-- N. Dershowitz, Calendrical Calculations; Feiertagsgesetze der Laender (Stand 2026).
local C = { calendars = {} }
local floor = math.floor
local function mod(a, b) return a - b * floor(a / b) end

local function def(name, from, to, months) C.calendars[name] = { from = from, to = to, months = months, name = name } end

-- Gregorianisch und Julianisch (astronomische Jahreszaehlung, 0 = 1 v. Chr.)
local function g2n(y, m, d, jul)
  if m <= 2 then y, m = y - 1, m + 12 end
  local b = jul and 0 or 2 - floor(y / 100) + floor(floor(y / 100) / 4)
  return floor(365.25 * (y + 4716)) + floor(30.6001 * (m + 1)) + d + b - 1524
end
local function n2g(n, jul)
  local a = n
  if not jul then local al = floor((n - 1867216.25) / 36524.25) a = n + 1 + al - floor(al / 4) end
  local b = a + 1524
  local c = floor((b - 122.1) / 365.25)
  local d = floor(365.25 * c)
  local e = floor((b - d) / 30.6001)
  local m = e < 14 and e - 1 or e - 13
  return m > 2 and c - 4716 or c - 4715, m, b - d - floor(30.6001 * e)
end
local WEST = {
  de = { "Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember" },
  en = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" } }
def("gregorian", function(n) return n2g(n) end, function(y, m, d) return g2n(y, m, d) end, WEST)
def("julian", function(n) return n2g(n, true) end, function(y, m, d) return g2n(y, m, d, true) end, WEST)
function C.gleap(y) return y % 4 == 0 and (y % 100 ~= 0 or y % 400 == 0) end
function C.jleap(y) return y % 4 == 0 end

-- Islamisch, tabellarisch (30 Jahre, Schaltjahre 2 5 7 10 13 16 18 21 24 26 29), Epoche 16. Juli 622 (jul.)
local IE = 1948440
local function isl(y, m, d) return d + math.ceil(29.5 * (m - 1)) + (y - 1) * 354 + floor((3 + 11 * y) / 30) + IE - 1 end
def("islamic", function(n)
  local y = floor((30 * (n - IE) + 10646) / 10631)
  local m = math.min(12, math.ceil((n - (29 + isl(y, 1, 1))) / 29.5) + 1)
  if m < 1 then m = 1 end
  return y, m, n - isl(y, m, 1) + 1
end, isl, {
  de = { "Muharram", "Safar", "Rabi al-awwal", "Rabi ath-thani", "Dschumada l-ula", "Dschumada th-thaniya", "Radschab", "Schaban", "Ramadan", "Schawwal", "Dhu l-qada", "Dhu l-hiddscha" },
  en = { "Muharram", "Safar", "Rabi al-Awwal", "Rabi al-Thani", "Jumada al-Ula", "Jumada al-Thani", "Rajab", "Shaban", "Ramadan", "Shawwal", "Dhu al-Qadah", "Dhu al-Hijjah" } })

-- Hebraeisch: Monate ab Nisan = 1, Tischri = 7
local function hleap(y) return mod(7 * y + 1, 19) < 7 end
local function hmonths(y) return hleap(y) and 13 or 12 end
local HE = 347999                                           -- so gewaehlt, dass hnew(1) = 347998 (7. Oktober 3761 v. Chr., jul.)
local function helapsed(y)
  local mo = floor((235 * y - 234) / 19)
  local parts = 12084 + 13753 * mo
  local day = 29 * mo + floor(parts / 25920)
  if mod(3 * (day + 1), 7) < 3 then day = day + 1 end
  return day
end
local function hnew(y)
  local a, b, c = helapsed(y - 1), helapsed(y), helapsed(y + 1)
  local corr = (c - b == 356) and 2 or ((b - a == 382) and 1 or 0)
  return HE + b + corr - 1
end
local function hlen(y) return hnew(y + 1) - hnew(y) end
local function hmlen(y, m)
  if m == 2 or m == 4 or m == 6 or m == 10 or m == 13 then return 29 end
  if m == 12 and not hleap(y) then return 29 end
  if m == 8 and mod(hlen(y), 10) ~= 5 then return 29 end
  if m == 9 and mod(hlen(y), 10) == 3 then return 29 end
  return 30
end
local function h2n(y, m, d)
  local n = hnew(y) + d - 1
  if m < 7 then
    for k = 7, hmonths(y) do n = n + hmlen(y, k) end
    for k = 1, m - 1 do n = n + hmlen(y, k) end
  else for k = 7, m - 1 do n = n + hmlen(y, k) end end
  return n
end
def("hebrew", function(n)
  local y = floor((n - HE) * 98496 / 35975351) + 1
  while hnew(y + 1) <= n do y = y + 1 end
  while hnew(y) > n do y = y - 1 end
  local m = n < h2n(y, 1, 1) and 7 or 1
  while n > h2n(y, m, hmlen(y, m)) do m = m + 1 end
  return y, m, n - h2n(y, m, 1) + 1
end, h2n, {
  de = { "Nisan", "Ijjar", "Siwan", "Tammus", "Aw", "Elul", "Tischri", "Cheschwan", "Kislew", "Tewet", "Schwat", "Adar", "Adar II" },
  en = { "Nisan", "Iyar", "Sivan", "Tammuz", "Av", "Elul", "Tishrei", "Cheshvan", "Kislev", "Tevet", "Shevat", "Adar", "Adar II" } })
C.hleap = hleap

-- Persisch (Sonnen-Hidschra), arithmetisch mit Schaltjahren im 33-Jahre-Zyklus; in den Jahren 1277
-- bis 1502 (1898 bis 2123) geprueft gegen den 2820-Jahre-Zyklus, davor und danach vereinzelt ein Tag Unterschied
local function pleaps(y)                                    -- Schaltjahre 1..y
  local q, r = floor(y / 33), mod(y, 33)
  local k = 0
  for _, a in ipairs({ 1, 5, 9, 13, 17, 22, 26, 30 }) do if r >= a then k = k + 1 end end
  return 8 * q + k
end
local function pers(y, m, d)
  return 1948319 + 365 * (y - 1) + pleaps(y - 1) + (m <= 7 and 31 * (m - 1) or 30 * (m - 1) + 6) + d
end
def("persian", function(n)
  local y = floor((n - 1948320) / 365.2424) + 1
  while pers(y + 1, 1, 1) <= n do y = y + 1 end
  while pers(y, 1, 1) > n do y = y - 1 end
  local k = n - pers(y, 1, 1)
  local m = k < 186 and floor(k / 31) + 1 or floor((k - 186) / 30) + 7
  return y, m, n - pers(y, m, 1) + 1
end, pers, {
  de = { "Farwardin", "Ordibehescht", "Chordad", "Tir", "Mordad", "Schahriwar", "Mehr", "Aban", "Asar", "Dey", "Bahman", "Esfand" },
  en = { "Farvardin", "Ordibehesht", "Khordad", "Tir", "Mordad", "Shahrivar", "Mehr", "Aban", "Azar", "Dey", "Bahman", "Esfand" } })

-- Koptisch und aethiopisch: 12 Monate zu 30 Tagen und 5 oder 6 Zusatztage
local function copt(name, epoch, months)
  local function to(y, m, d) return epoch - 1 + 365 * (y - 1) + floor(y / 4) + 30 * (m - 1) + d end
  def(name, function(n)
    local y = floor((4 * (n - epoch) + 1463) / 1461)
    local m = floor((n - to(y, 1, 1)) / 30) + 1
    return y, m, n - to(y, m, 1) + 1
  end, to, months)
end
copt("coptic", 1825030, {
  de = { "Thout", "Paopi", "Hathor", "Koiak", "Tobi", "Meschir", "Paremhat", "Paremoude", "Paschons", "Paoni", "Epip", "Mesori", "Epagomenen" },
  en = { "Thout", "Paopi", "Hathor", "Koiak", "Tobi", "Meshir", "Paremhat", "Paremoude", "Pashons", "Paoni", "Epip", "Mesori", "Epagomenal days" } })
copt("ethiopic", 1724221, {
  de = { "Mäskäräm", "Tekemt", "Hedar", "Tahsas", "Ter", "Yäkatit", "Mägabit", "Miyazya", "Genbot", "Säne", "Hamle", "Nähase", "Pagumen" },
  en = { "Meskerem", "Tekemt", "Hedar", "Tahsas", "Ter", "Yekatit", "Megabit", "Miazia", "Genbot", "Sene", "Hamle", "Nehase", "Pagumen" } })

-- Indischer Nationalkalender (Saka)
local function ind(y, m, d)
  local g = y + 78
  local n = g2n(g, 3, C.gleap(g) and 21 or 22)
  if m == 1 then return n + d - 1 end
  n = n + (C.gleap(g) and 31 or 30) + 31 * math.min(m - 2, 5)
  if m >= 8 then n = n + 30 * (m - 7) end
  return n + d - 1
end
def("indian", function(n)
  local y = n2g(n) - 78
  if ind(y, 1, 1) > n then y = y - 1 end
  local m = 1
  while m < 12 and ind(y, m + 1, 1) <= n do m = m + 1 end
  return y, m, n - ind(y, m, 1) + 1
end, ind, {
  de = { "Tschaitra", "Waischakha", "Dschjeschtha", "Aschadha", "Schrawana", "Bhadra", "Aschwina", "Karttika", "Agrahajana", "Pauscha", "Magha", "Phalguna" },
  en = { "Chaitra", "Vaishakha", "Jyeshtha", "Ashadha", "Shravana", "Bhadra", "Ashvina", "Kartika", "Agrahayana", "Pausha", "Magha", "Phalguna" } })

-- Franzoesischer Revolutionskalender: Jahre 1 bis 14 historisch (Schaltjahre 3, 7, 11), danach wie Romme
local function rleap(y) if y < 15 then return y % 4 == 3 end return C.gleap(y) end
local function rep(y, m, d)
  local n = 2375840                                         -- 22. September 1792
  if y > 15 then
    -- Schaltjahre 16, 20, ... nach der gregorianischen Regel
    local function k(x) return floor(x / 4) - floor(x / 100) + floor(x / 400) end
    n = n + 365 * (y - 1) + 3 + k(y - 1) - k(15)
  else for k = 1, y - 1 do n = n + (rleap(k) and 366 or 365) end end
  return n + 30 * (m - 1) + d - 1
end
def("republican", function(n)
  local y = math.max(1, floor((n - 2375840) / 365.2425) - 1)
  if n < 2375840 then return nil end
  while rep(y + 1, 1, 1) <= n do y = y + 1 end
  local m = floor((n - rep(y, 1, 1)) / 30) + 1
  return y, m, n - rep(y, m, 1) + 1
end, rep, {
  de = { "Vendémiaire", "Brumaire", "Frimaire", "Nivôse", "Pluviôse", "Ventôse", "Germinal", "Floréal", "Prairial", "Messidor", "Thermidor", "Fructidor", "Sansculottide" },
  en = { "Vendémiaire", "Brumaire", "Frimaire", "Nivôse", "Pluviôse", "Ventôse", "Germinal", "Floréal", "Prairial", "Messidor", "Thermidor", "Fructidor", "Sansculottide" } })

-- Maya: lange Zaehlung, Tzolkin, Haab (Korrelation 584283)
local TZO = { "Imix", "Ik", "Akbal", "Kan", "Chicchan", "Cimi", "Manik", "Lamat", "Muluc", "Oc", "Chuen", "Eb", "Ben", "Ix", "Men", "Cib", "Caban", "Etznab", "Cauac", "Ahau" }
local HAA = { "Pop", "Uo", "Zip", "Zotz", "Tzec", "Xul", "Yaxkin", "Mol", "Chen", "Yax", "Zac", "Ceh", "Mac", "Kankin", "Muan", "Pax", "Kayab", "Cumku", "Uayeb" }
function C.maya(n)
  local k = n - 584283
  local r = {}
  local x = k
  for i, b in ipairs({ 144000, 7200, 360, 20, 1 }) do r[i] = floor(x / b) x = x - b * r[i] end
  local h = mod(k + 348, 365)
  return table.concat(r, "."), mod(k + 3, 13) + 1 .. " " .. TZO[mod(k + 19, 20) + 1], h % 20 .. " " .. HAA[floor(h / 20) + 1]
end

function C.monthlength(name, y, m)
  local c = C.calendars[name]
  local last = name == "hebrew" and hmonths(y) or ((name == "coptic" or name == "ethiopic" or name == "republican") and 13 or 12)
  if name == "hebrew" then return hmlen(y, m) end
  if m == last then return c.to(y + 1, 1, 1) - c.to(y, m, 1) end
  return c.to(y, m + 1, 1) - c.to(y, m, 1)
end

---------------------------------------------------------------------------
-- Woche, Ostern, Feiertage
---------------------------------------------------------------------------
function C.weekday(n) return mod(n + 1, 7) end
function C.isoweek(n)
  local w = mod(n, 7) + 1                                   -- Montag = 1
  local th = n - w + 4                                      -- Donnerstag der Woche
  local y = n2g(th)
  return y, floor((th - g2n(y, 1, 1)) / 7) + 1, w
end
-- Schritte der Osterformel (Butcher, Meeus Kap. 8)
function C.eastersteps(y)
  local a, b, c = y % 19, y // 100, y % 100
  local d, e = b // 4, b % 4
  local f = (b + 8) // 25
  local g = (b - f + 1) // 3
  local h = (19 * a + b - d - g + 15) % 30
  local i, k = c // 4, c % 4
  local l = (32 + 2 * e + 2 * i - h - k) % 7
  local m = (a + 11 * h + 22 * l) // 451
  local p = h + l - 7 * m + 114
  return { a = a, b = b, c = c, d = d, e = e, f = f, g = g, h = h, i = i, k = k, l = l, m = m, month = p // 31, day = p % 31 + 1 }
end
function C.easter(y)
  local s = C.eastersteps(y)
  return g2n(y, s.month, s.day)
end
function C.easterjulian(y)
  local a, b, c = y % 4, y % 7, y % 19
  local d = (19 * c + 15) % 30
  local e = (2 * a + 4 * b - d + 34) % 7
  local p = d + e + 114
  return g2n(y, p // 31, p % 31 + 1, true)
end
-- bewegliche Tage: Abstand zum Ostersonntag
C.movable = {
  { "Rosenmontag", "Carnival Monday", -48 }, { "Aschermittwoch", "Ash Wednesday", -46 }, { "Palmsonntag", "Palm Sunday", -7 },
  { "Gründonnerstag", "Maundy Thursday", -3 }, { "Karfreitag", "Good Friday", -2 }, { "Ostersonntag", "Easter Sunday", 0 },
  { "Ostermontag", "Easter Monday", 1 }, { "Christi Himmelfahrt", "Ascension Day", 39 }, { "Pfingstsonntag", "Whit Sunday", 49 },
  { "Pfingstmontag", "Whit Monday", 50 }, { "Fronleichnam", "Corpus Christi", 60 } }
-- Laender: BW BY BE BB HB HH HE MV NI NW RP SL SN ST SH TH
function C.holidays(y, land)
  land = (land or ""):upper()
  local function is(s) return s:find(land, 1, true) ~= nil and land ~= "" end
  local r = {}
  local function add(n, de, en) r[n] = { de, en } end
  local e = C.easter(y)
  add(g2n(y, 1, 1), "Neujahr", "New Year's Day")
  if is("BW BY ST") then add(g2n(y, 1, 6), "Heilige Drei Könige", "Epiphany") end
  if is("BE") or is("MV") then add(g2n(y, 3, 8), "Frauentag", "Women's Day") end
  add(e - 2, "Karfreitag", "Good Friday")
  if is("BB") then add(e, "Ostersonntag", "Easter Sunday") add(e + 49, "Pfingstsonntag", "Whit Sunday") end
  add(e + 1, "Ostermontag", "Easter Monday")
  add(g2n(y, 5, 1), "Tag der Arbeit", "Labour Day")
  add(e + 39, "Christi Himmelfahrt", "Ascension Day")
  add(e + 50, "Pfingstmontag", "Whit Monday")
  if is("BW BY HE NW RP SL") then add(e + 60, "Fronleichnam", "Corpus Christi") end
  if is("SL") then add(g2n(y, 8, 15), "Mariä Himmelfahrt", "Assumption Day") end
  if is("TH") then add(g2n(y, 9, 20), "Weltkindertag", "World Children's Day") end
  add(g2n(y, 10, 3), "Tag der Deutschen Einheit", "German Unity Day")
  if is("BB HB HH MV NI SN ST SH TH") then add(g2n(y, 10, 31), "Reformationstag", "Reformation Day") end
  if is("BW BY NW RP SL") then add(g2n(y, 11, 1), "Allerheiligen", "All Saints' Day") end
  if is("SN") then
    local n = g2n(y, 11, 22)
    add(n - mod(C.weekday(n) - 3, 7), "Buß- und Bettag", "Day of Repentance")
  end
  add(g2n(y, 12, 25), "1. Weihnachtstag", "Christmas Day")
  add(g2n(y, 12, 26), "2. Weihnachtstag", "Boxing Day")
  return r
end
return C
