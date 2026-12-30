-- hhgym-atom.lua -- Rechenkern von hhgym-atom (Atommodelle, Uebergaenge, Termschemata, Orbitale)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Aufrufe aus TeX:
--   T.run{cmd=, opts=, args={..}, lang=, solutions=, hash=, outfile=}   schreibt ein Bild
--   T.text(cmd, opts, args, lang, solutions, step, highlight)   Text;  T.raw(gegenstand, groesse)   rohe Zahl
-- Teile: -shells (Bohr- und Schalenmodell), -transition (Uebergaenge, Photonen), -levels (Niveauschema),
-- -values (Werte, Konfigurationen, Rechenwege) sowie je Bibliothek einer: -terms, -spectra, -history, -reactions,
-- -configuration, -quantum, -orbitals. Ein Teil ergaenzt T.cmd.<Befehl>(q, m, C, args), T.known.<Befehl>,
-- T.texts.<Befehl>(m, C, args) und T.textknown.<Befehl>. Daten: hhgym-atom-calc-elements, -calc-levels.
local T = {}
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local B = require("hhgym-base-table")
local E = require("hhgym-atom-calc-elements")
local V = require("hhgym-atom-calc-levels")
local Col = require("hhgym-lux-calc-color")
local R = D.reader("hhgym-atom")
local warn, trim, max, min, floor, abs = R.warn, K.trim, math.max, math.min, math.floor, math.abs
T.K, T.D, T.B, T.E, T.V, T.R, T.Col, T.warn = K, D, B, E, V, R, Col, warn
T.cmd, T.known, T.texts, T.textknown, T.rawtexts = {}, {}, {}, {}, {}
local common = "name;step;highlight"

------------------------------------------------------------------------
-- Zahlen und Texte
------------------------------------------------------------------------
function T.num(v, default) return R.num(v, default) end
function T.int(v, default, lo, hi)
  local x = R.num(v, default)
  return x and floor(max(lo or 0, min(hi or 100, x)) + 0.5)
end
function T.flag(v, default) if v == nil then return default end return v == true or v == "true" end
function T.say(C, de, en) return C.lang == "de" and de or en end
function T.dec(C, s) return C.lang == "de" and (s:gsub("%.", "{,}")) or s end
-- d Stellen nach dem Komma
function T.fixed(C, x, d) local s = ("%." .. d .. "f"):format(x) if tonumber(s) == 0 then s = s:gsub("^%-", "") end return T.dec(C, s) end
-- p geltende Stellen; grosse und kleine Zahlen mit Zehnerpotenz
function T.sig(C, x, p)
  if x == 0 then return "0" end
  local a, e = ("%." .. p - 1 .. "e"):format(x):match("^(.-)e(.*)$")
  e = tonumber(e)
  if e < -3 or e >= max(p, 5) then return T.dec(C, a) .. "\\cdot 10^{" .. e .. "}" end
  return T.fixed(C, x, max(0, p - 1 - e))
end
function T.unit(s) return "\\," .. s end
function T.math(s) return "$" .. s .. "$" end
function T.list(v)
  local L = {}
  for _, s in ipairs(K.splittop(K.stripbraces(type(v) == "string" and v or ""))) do s = trim(s) if s ~= "" then L[#L + 1] = K.stripbraces(s) end end
  return L
end
-- Zahlenliste, auch {1,...,5}
function T.numbers(v)
  local r, L = {}, T.list(type(v) == "string" and v:gsub("\\l?dots%s*", "...") or v)
  for i, s in ipairs(L) do
    if s == "..." then
      local a, b = r[#r] or 0, tonumber(L[i + 1]) or 0
      local st = #r > 1 and r[#r] - r[#r - 1] or 1
      for x = a + st, b - st + 1e-9, st do r[#r + 1] = x end
    else r[#r + 1] = R.num(s, 0) end
  end
  return r
end
-- Wellenlaenge in nm als Formel mit passender Einheit
function T.length(C, nm, p, unit)
  p = p or 4
  if unit == "A" or unit == "angstrom" then return T.sig(C, nm * 10, p) .. T.unit "\\text{\\AA}" end
  if unit == "nm" then return T.sig(C, nm, p) .. T.unit "\\mathrm{nm}" end
  if nm < 1 then return T.sig(C, nm * 1e3, p) .. T.unit "\\mathrm{pm}" end
  if nm < 2000 then return T.sig(C, nm, p) .. T.unit "\\mathrm{nm}" end
  if nm < 1e6 then return T.sig(C, nm / 1e3, p) .. T.unit "\\mathrm{\\mu m}" end
  if nm < 1e7 then return T.sig(C, nm / 1e6, p) .. T.unit "\\mathrm{mm}" end
  return T.sig(C, nm / 1e7, p) .. T.unit "\\mathrm{cm}"
end
function T.electronvolt(C, dE, p)
  local a = abs(dE)
  if a >= 1000 then return T.sig(C, dE / 1000, p or 4) .. T.unit "\\mathrm{keV}" end
  if a > 0 and a < 1e-4 then return T.sig(C, dE * 1e6, p or 4) .. T.unit "\\mathrm{\\mu eV}" end
  return T.sig(C, dE, p or 4) .. T.unit "\\mathrm{eV}"
end
function T.hertz(C, f, p)
  if f >= 1e6 and f < 1e9 then return T.sig(C, f / 1e6, p or 4) .. T.unit "\\mathrm{MHz}" end
  if f >= 1e9 and f < 1e12 then return T.sig(C, f / 1e9, p or 4) .. T.unit "\\mathrm{GHz}" end
  if f >= 1e12 and f < 1e15 then return T.sig(C, f / 1e12, p or 4) .. T.unit "\\mathrm{THz}" end
  return T.sig(C, f, p or 4) .. T.unit "\\mathrm{Hz}"
end
-- Luecke in Rechenwegen
function T.gap(C, s) return C.blank and "\\atomGap{" .. T.math("\\displaystyle " .. s) .. "}" or s end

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
-- Zeilen- oder Spaltenbereich: 1:4, {1,...,4} oder eine einzelne Zahl
function T.span(v, a, b)
  if not v then return a, b end
  local x, y = R.range(tostring(v))
  if x then return x, y end
  local L = T.numbers(tostring(v))
  if #L == 0 then return a, b end
  return math.min(table.unpack(L)), math.max(table.unpack(L))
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
-- "Na-23, nucleus=particles" -> "Na-23", { {k=, v=, raw=}, .. }
function T.subject(arg)
  local L = K.splittop(arg or "")
  local first = trim(K.stripbraces(trim(L[1] or "")))
  table.remove(L, 1)
  return first, table.concat(L, ",")
end
function T.species(name, quiet)
  local s, err = E.species(name)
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

------------------------------------------------------------------------
-- Aufrufe
------------------------------------------------------------------------
function T.need(cmd, lib)
  error("\\" .. cmd .. " braucht die Bibliothek " .. lib)
end
local parts = {}
function T.load(list)
  for w in (list or ""):gmatch("[^,]+") do
    if not parts[w] then parts[w] = true require("hhgym-atom-" .. w)(T) end
  end
end
T.load("transition,shells,levels,values")
function T.context(q, m, rest)
  return { q = q, lang = q.lang == "en" and "en" or "de", solutions = q.solutions, m = m, rest = rest }
end
function T.run(q)
  T.bw = q.bw
  T.load(q.libs)
  D.movable(q, warn)
  local known = T.known[q.cmd]
  if not known.set then known = { set = D.set(common .. ";" .. known[1]) } T.known[q.cmd] = known end
  local args = q.args or {}
  if T.withoptions[q.cmd] then
    local first, more = T.subject(args[1])
    args = { first, table.unpack(args, 2) }
    q.opts = more ~= "" and more .. "," .. q.opts or q.opts
  end
  local m, rest = D.split(q.opts, known.set)
  local C = T.context(q, m, rest)
  local o = D.output("atom")
  C.o, C.name = o, type(m.name) == "string" and m.name or "atom"
  if rest ~= "" then o:open(rest) end
  T.cmd[q.cmd](q, m, C, args)
  if rest ~= "" then o:close() end
  local n = o:reveal(tonumber(m.step), "atom covered", true)
  q.tail = "\\atomStepCount{" .. n .. "}%\n"
  o:write(q)
end
-- Schritt k; bei highlight wird der neueste hervorgehoben: liefert den Zusatzstil
function T.stage(C, k)
  C.o:stage(k)
  return C.m.highlight and tonumber(C.m.step) == k and ", atom current" or ""
end
T.withoptions = D.set("atomDraw;atomLevels")
function T.text(cmd, opts, args, lang, solutions, step, highlight, libs)
  T.load(libs)
  if T.rawtexts[cmd] then
    local L = {}
    T.rawtexts[cmd]({ opts = opts, args = args, lang = lang, solutions = solutions }, { emit = function(_, s) L[#L + 1] = s end })
    return table.concat(L)
  end
  local m, rest = D.split(opts, D.set(T.textknown[cmd] .. ";blank"))
  if trim(rest) ~= "" then warn("\\" .. cmd .. ": Option unbekannt: " .. rest) end
  local C = T.context({ lang = lang, solutions = solutions }, m, rest)
  C.step, C.highlight, C.blank = step, highlight, T.flag(m.blank)
  return T.texts[cmd](m, C, args)
end
-- Koordinatensystem mit x- und y-Achse: t = { x1, x2, y1, y2 (Werte), w, h (cm), x, y (Titel), xstep, ystep, xtick, ytick (Texte),
-- noy = true ohne Teilung der y-Achse, grid }; liefert px(x), py(y)
function T.axes(C, t)
  local o = C.o
  local function px(x) return t.w * (x - t.x1) / (t.x2 - t.x1) end
  local function py(y) return t.h * (y - t.y1) / (t.y2 - t.y1) end
  local y0 = t.y1 < 0 and t.y2 > 0 and py(0) or 0
  local function text(v) return T.math(T.dec(C, ("%.6g"):format(abs(v) < 1e-12 and 0 or v))) end
  if t.xticks ~= false then
    local st = t.xstep or B.nice(t.x2 - t.x1, max(2, floor(t.w / 1.1)))
    for k = math.ceil(t.x1 / st - 1e-9), floor(t.x2 / st + 1e-9) do
      local x = px(k * st)
      if t.grid then o:line("atom grid", { x, 0 }, { x, t.h }) end
      o:line("atom tick", { x, y0 }, { x, y0 - 0.1 })
      if not (y0 > 0 and k == 0) then o:node("atom tick label, anchor=north", { x, y0 - 0.12 }, (t.xtick or text)(k * st)) end
    end
  end
  if t.yticks ~= false then
    local st = t.ystep or B.nice(t.y2 - t.y1, max(2, floor(t.h / 0.9)))
    for k = math.ceil(t.y1 / st - 1e-9), floor(t.y2 / st + 1e-9) do
      local y = py(k * st)
      if t.grid then o:line("atom grid", { 0, y }, { t.w, y }) end
      o:line("atom tick", { 0, y }, { -0.1, y })
      o:node("atom tick label, anchor=east", { -0.13, y }, (t.ytick or text)(k * st))
    end
  end
  o:line("atom axis, atom axis arrow", { 0, y0 }, { t.w + 0.35, y0 })
  o:line("atom axis, atom axis arrow", { 0, 0 }, { 0, t.h + 0.35 })
  if t.x then o:node("atom axis label, anchor=" .. (t.w > 5 and "north east" or "north east"), { t.w + 0.4, y0 - (t.xticks == false and 0.05 or 0.42) }, t.x) end
  if t.y then o:node("atom axis label, anchor=south", { 0, t.h + 0.35 }, t.y) end
  return px, py
end
-- Rechenweg aus Zeilen {links, rechts, ergebnis}: ausgerichtet, mit step nur die ersten
function T.steps(C, L)
  local r = {}
  for i, x in ipairs(L) do
    if not C.step or i <= C.step then
      local s = x[1] .. " &" .. (x.rel or "=") .. " " .. x[2] .. (x[3] and (x.rel2 or "\\approx") .. " " .. T.gap(C, x[3]) or "")
      if C.highlight and i == C.step then s = "\\color{atomcurrent}" .. s:gsub(" &", " &\\color{atomcurrent}", 1) end
      r[#r + 1] = s
    end
  end
  return "\\atomStepCount{" .. #L .. "}\\[\\begin{aligned}" .. table.concat(r, "\\\\[\\atomlineskip]") .. "\\end{aligned}\\]"
end
return T
