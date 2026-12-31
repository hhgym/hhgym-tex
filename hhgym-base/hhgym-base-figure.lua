-- hhgym-base-figure.lua -- gemeinsamer Rahmen fuer Rechenkerne, die einzelne Bilder und Texte liefern
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local T = require('hhgym-base-figure').new{ prefix = "atom", package = "hhgym-atom", options = "atomDraw;atomLevels" }
--   TeX-Seite: hhgym-base-figure.code.tex. options: Befehle, deren erstes Argument eigene Optionen tragen darf ({Na, neutrons=12}).
--   Aufrufe aus TeX:
--     T.run{cmd=, opts=, args={..}, lang=, solutions=, bw=, libs=, hash=, outfile=}   schreibt ein Bild
--     T.text(cmd, opts, args, lang, solutions, step, highlight, libs)   Text;  T.raw(gegenstand, groesse) gibt das Paket an
--   Ein Teil des Pakets ergaenzt T.cmd.<Befehl>(q, m, C, args), T.known.<Befehl> = { "option;option" },
--   T.texts.<Befehl>(m, C, args), T.textknown.<Befehl> oder T.rawtexts.<Befehl>(q, out).
--   Lesen:     T.num, T.int, T.flag, T.list, T.numbers, T.span, T.subject
--   Schreiben: T.say, T.dec, T.fixed, T.sig, T.unit, T.math, T.length, T.electronvolt, T.hertz, T.gap, T.steps
--   Zeichnen:  T.stage(C, k), T.axes(C, t)
local F = {}
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local B = require("hhgym-base-table")
local common = "name;step;highlight"
function F.new(cfg)
  local T = { prefix = cfg.prefix, package = cfg.package }
  local pre = cfg.prefix
  local R = D.reader(cfg.package)
  local warn, trim, max, min, floor, abs = R.warn, K.trim, math.max, math.min, math.floor, math.abs
  T.K, T.D, T.B, T.R, T.warn = K, D, B, R, warn
  T.cmd, T.known, T.texts, T.textknown, T.rawtexts = {}, {}, {}, {}, {}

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
  function T.gap(C, s) return C.blank and "\\" .. pre .. "Gap{" .. T.math("\\displaystyle " .. s) .. "}" or s end

  -- Zeilen- oder Spaltenbereich: 1:4, {1,...,4} oder eine einzelne Zahl
  function T.span(v, a, b)
    if not v then return a, b end
    local x, y = R.range(tostring(v))
    if x then return x, y end
    local L = T.numbers(tostring(v))
    if #L == 0 then return a, b end
    return math.min(table.unpack(L)), math.max(table.unpack(L))
  end
  -- "Na-23, nucleus=particles" -> "Na-23", { {k=, v=, raw=}, .. }
  function T.subject(arg)
    local L = K.splittop(arg or "")
    local first = trim(K.stripbraces(trim(L[1] or "")))
    table.remove(L, 1)
    return first, table.concat(L, ",")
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
      if not parts[w] then parts[w] = true require(cfg.package .. "-" .. w)(T) end
    end
  end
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
    local o = D.output(pre)
    C.o, C.name = o, type(m.name) == "string" and m.name or pre
    if rest ~= "" then o:open(rest) end
    T.cmd[q.cmd](q, m, C, args)
    if rest ~= "" then o:close() end
    local n = o:reveal(tonumber(m.step), pre .. " covered", true)
    q.tail = "\\" .. pre .. "StepCount{" .. n .. "}%\n"
    o:write(q)
  end
  -- Schritt k; bei highlight wird der neueste hervorgehoben: liefert den Zusatzstil
  function T.stage(C, k)
    C.o:stage(k)
    return C.m.highlight and tonumber(C.m.step) == k and ", " .. pre .. " current" or ""
  end
  T.withoptions = D.set(cfg.options or "")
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
  -- xticks, yticks = false ohne Teilung, grid, bottom = x-Achse immer unten }; liefert px(x), py(y)
  function T.axes(C, t)
    local o = C.o
    local function px(x) return t.w * (x - t.x1) / (t.x2 - t.x1) end
    local function py(y) return t.h * (y - t.y1) / (t.y2 - t.y1) end
    local y0 = not t.bottom and t.y1 < 0 and t.y2 > 0 and py(0) or 0
    local function text(v) return T.math(T.dec(C, ("%.6g"):format(abs(v) < 1e-12 and 0 or v))) end
    if t.xticks ~= false then
      local st = t.xstep or B.nice(t.x2 - t.x1, max(2, floor(t.w / 1.1)))
      for k = math.ceil(t.x1 / st - 1e-9), floor(t.x2 / st + 1e-9) do
        local x = px(k * st)
        if t.grid then o:line(pre .. " grid", { x, 0 }, { x, t.h }) end
        o:line(pre .. " tick", { x, y0 }, { x, y0 - 0.1 })
        if not (y0 > 0 and k == 0) then o:node(pre .. " tick label, anchor=north", { x, y0 - 0.12 }, (t.xtick or text)(k * st)) end
      end
    end
    if t.yticks ~= false then
      local st = t.ystep or B.nice(t.y2 - t.y1, max(2, floor(t.h / 0.9)))
      for k = math.ceil(t.y1 / st - 1e-9), floor(t.y2 / st + 1e-9) do
        local y = py(k * st)
        if t.grid then o:line(pre .. " grid", { 0, y }, { t.w, y }) end
        o:line(pre .. " tick", { 0, y }, { -0.1, y })
        o:node(pre .. " tick label, anchor=east", { -0.13, y }, (t.ytick or text)(k * st))
      end
    end
    o:line(pre .. " axis, " .. pre .. " axis arrow", { 0, y0 }, { t.w + 0.35, y0 })
    o:line(pre .. " axis, " .. pre .. " axis arrow", { 0, 0 }, { 0, t.h + 0.35 })
    if t.x then o:node(pre .. " axis label, anchor=" .. (t.w > 5 and "north east" or "north east"), { t.w + 0.4, y0 - (t.xticks == false and 0.05 or 0.42) }, t.x) end
    if t.y then o:node(pre .. " axis label, anchor=south", { 0, t.h + 0.35 }, t.y) end
    return px, py
  end
  -- Rechenweg aus Zeilen {links, rechts, ergebnis}: ausgerichtet, mit step nur die ersten
  function T.steps(C, L)
    local r = {}
    for i, x in ipairs(L) do
      if not C.step or i <= C.step then
        local s = x[1] .. " &" .. (x.rel or "=") .. " " .. x[2] .. (x[3] and (x.rel2 or "\\approx") .. " " .. T.gap(C, x[3]) or "")
        if C.highlight and i == C.step then s = "\\color{" .. pre .. "current}" .. s:gsub(" &", " &\\color{" .. pre .. "current}", 1) end
        r[#r + 1] = s
      end
    end
    return "\\" .. pre .. "StepCount{" .. #L .. "}\\[\\begin{aligned}" .. table.concat(r, "\\\\[\\" .. pre .. "lineskip]") .. "\\end{aligned}\\]"
  end
  return T
end
return F
