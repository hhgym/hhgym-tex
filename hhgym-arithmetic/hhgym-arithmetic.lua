-- hhgym-arithmetic.lua -- Rechenkern von hhgym-arithmetic (Zahlen und Rechnen im Bild)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Aufrufe aus TeX:
--   T.run{cmd=, opts=, args={..}, lang=, group=, solutions=, hash=, outfile=}   schreibt ein Bild
--   T.text(cmd, opts, args, lang, group)   Text;  T.raw(term)   rohe Zahl
-- Zahlen liest und schreibt hhgym-arithmetic-calc-numerals.lua, Pfade gibt hhgym-base-draw.lua aus.
-- Teile: hhgym-arithmetic-line.lua (Zahlenstrahl), hhgym-arithmetic-places.lua (Stellenwerttafel).
-- Ein Teil ergaenzt T.cmd.<Befehl>(q, m, C, args) und T.known.<Befehl>.
local T = {}
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local N = require("hhgym-arithmetic-calc-numerals")
local Q = require("hhgym-cas-rational")
local R = D.reader("hhgym-arithmetic")
local warn, trim, fmt, max, min, floor = R.warn, K.trim, K.fmt, math.max, math.min, math.floor
T.K, T.D, T.N, T.Q, T.R, T.warn = K, D, N, Q, R, warn
T.cmd, T.known = {}, {}
local common = "name;grid;grid step;step;highlight"      -- Optionen aller Bilder

-- Zahl lesen, bei Fehlern Hinweis und Ersatz
function T.number(s, default)
  if s == nil or s == true then return default and N.parse(default) end
  local z, err = N.parse(s)
  if not z then warn(err) return N.parse(default or "0") end
  return z
end
function T.numbers(s)
  local L = {}
  for _, x in ipairs(N.split(type(s) == "string" and s or "")) do L[#L + 1] = T.number(x) end
  return L
end
-- "A=1.25, 3/4" -> {{name="A", z=..}, {z=..}}
function T.named(s)
  local L = {}
  for _, x in ipairs(N.split(type(s) == "string" and s or "")) do
    local i = K.findeq(x)
    if i then L[#L + 1] = { name = trim(x:sub(1, i - 1)), z = T.number(x:sub(i + 1)) }
    else L[#L + 1] = { z = T.number(x) } end
  end
  return L
end
function T.place(s, default)
  if s == nil or s == true then return default end
  local k = N.place(s)
  if not k then warn("Stelle '" .. tostring(s) .. "': erwartet wird 1, 10, 100, 0.1 usw.") end
  return k or default or 0
end
function T.math(s) return "$" .. s .. "$" end
-- Rechnung s im Mathesatz, bei on als Luecke
function T.box(s, on) return on and "\\arithGap{" .. T.math(s) .. "}" or T.math(s) end
-- Bruch q (hhgym-cas-rational) bzw. Zahl n in der Schreibweise F = {lang=, group=}
function T.qtex(q, F) return N.tex(N.fromq(q), { lang = F.lang, group = F.group }) end
function T.ntex(n, F) return N.tex(N.parse(tostring(n)), { lang = F.lang, group = F.group }) end
-- Kreis samt Platz im Bild
function T.circle(o, style, x, y, r)
  o:emit(("\\path[%s] (%s,%s) circle[radius=%s];"):format(style, fmt(x), fmt(y), fmt(r)))
  o:track(x - r, y - r) o:track(x + r, y + r)
end
-- Name eines Punktes: einzelne Buchstaben als Formel
function T.nametext(s) return s:match("^%a'*$") and "$" .. s .. "$" or s end
-- geschaetzte Breite in cm und Auswahl der Luecken: gemeinsam in hhgym-base-table.lua
local B = require("hhgym-base-table")
T.width = B.width
function T.pickgaps(v, seed, n) return B.pick(v, R.num(seed, 1), n) end
function T.gapset(v, seed, n) return B.gaps(v, R.num(seed, 1), n, warn) end
-- runde Teilung: Schritt 1, 2, 5 mal Zehnerpotenz fuer etwa n Teile
function T.pow10(k) return k >= 0 and Q.new(math.tointeger(10 ^ k)) or Q.new(1, math.tointeger(10 ^ -k)) end
function T.nice(top, n)
  local r = top / n
  local k = floor(math.log(r, 10) + 1e-9)
  k = max(-9, min(12, k))
  for _, f in ipairs { 1, 2, 5, 10 } do
    local q = T.pow10(k) * f
    if Q.value(q) >= r * (1 - 1e-9) then return q end
  end
end
function T.set(s) local S = {} for _, x in ipairs(K.splittop(type(s) == "string" and s or "")) do S[trim(x)] = true end return S end

require("hhgym-arithmetic-line")(T)
require("hhgym-arithmetic-places")(T)

-- Befehle der Bibliotheken: ihr Rechenteil wird erst bei Bedarf geladen
local parts = { arithExpand = "binomial", arithAreaModel = "binomial", arithBinomialFormula = "binomial", arithPowerArea = "binomial",
  arithCube = "binomial", arithPascal = "binomial", arithPascalPyramid = "binomial",
  arithAdd = "written", arithSubtract = "written", arithMultiply = "written", arithDivide = "written", arithPartial = "written",
  arithCross = "written", arithEstimate = "written", arithHundredField = "fractions", arithExtend = "fractions", arithReduce = "fractions",
  arithRuleOfThree = "proportion", arithDoubleLine = "proportion", arithConvert = "units",
  arithClock = "units", arithTimeSpan = "units", arithRuler = "units", arithWeighing = "units", arithMeasuringCup = "units",
  arithDigitalClock = "units", arithJumpLine = "mental", arithTermTree = "mental", arithTermCalculate = "mental", arithNumberWall = "mental",
  arithNumberTriangle = "mental", arithMagicSquare = "mental", arithTimesTable = "mental", arithFactorize = "factors", arithGcd = "factors",
  arithLcm = "factors", arithFactorTree = "factors", arithDivisorPairs = "factors", arithNumberChart = "factors",
  arithDivisibility = "factors", arithEuclid = "factors", arithEuclidSquares = "factors",
  arithThermometer = "integers", arithElevation = "integers", arithAccount = "integers", arithIntegerArrows = "integers",
  arithCounters = "integers", arithSignPattern = "integers", arithSignCalculate = "integers", arithSolve = "equations",
  arithEquationScale = "equations", arithEquationBar = "equations", arithOperatorChain = "equations",
  arithHeron = "roots", arithHeronSquares = "roots", arithAbacus = "historic", arithCountingBoard = "historic", arithNapier = "historic",
  arithLattice = "historic", arithDoubling = "historic", arithSlideRule = "historic",
  arithNumeral = "historic", arithEgyptianFraction = "historic", arithContinued = "factors", arithContinuedSquares = "factors",
  arithFigurate = "patterns", arithGaussSum = "patterns", arithPattern = "patterns", arithSequence = "patterns", arithSequenceTerm = "patterns",
  arithPeriodCircle = "periodic", arithPeriodFraction = "periodic", arithPeriodTable = "periodic",
  arithInterest = "finance", arithCompound = "finance", arithEffectiveRate = "finance", arithInterestTable = "finance", arithSavings = "finance",
  arithRepayment = "finance", arithInterestChart = "finance", arithRepaymentChart = "finance" }
local loaded = {}
function T.load(p) if not loaded[p] then loaded[p] = true; require("hhgym-arithmetic-" .. p)(T) end end
local function need(cmd)
  local p = parts[cmd] or cmd:find("^arithBase") and "bases" or cmd:find("^arithFraction") and "fractions"
    or (cmd:find("^arithPercent") or cmd:find("^arithRelation")) and "proportion"
    or (cmd:find("^arithUnit") or cmd:find("^arithScale")) and "units"
  if p then T.load(p) end
end

function T.run(q)
  need(q.cmd)
  D.movable(q, warn)
  local f = T.cmd[q.cmd]
  local m, rest = D.split(q.opts, D.set(common .. ";" .. (T.known[q.cmd] or "")))
  local o = D.output("arith")
  local C = { o = o, q = q, m = m, lang = q.lang, sol = q.solutions, name = type(m.name) == "string" and m.name or "arith" }
  C.fmt = { lang = q.lang, group = q.group }
  if rest ~= "" then o:emit("\\begin{scope}[" .. rest .. "]") end
  local ok = f(q, m, C, q.args)
  local at = m.step and R.num(m.step)
  if at and at > 1 and K.bool(m.highlight, false) then    -- was im Schritt neu ist, hervorheben
    local now = o:stageat(at, true)
    if now then
      for i, l in ipairs(o.L) do
        if o.S[i] == now and l:sub(1, 5) == "\\node" then o.L[i] = "\\begin{scope}[arith current]" .. l .. "\\end{scope}" end
      end
    end
  end
  local n = o:reveal(at, "arith covered", true)
  if K.bool(m.grid, false) and o.bb[1] <= o.bb[3] then
    local s = R.num(m["grid step"], 0.5)
    local a, b = floor(o.bb[1] / s) * s, floor(o.bb[2] / s) * s
    local c, d = math.ceil(o.bb[3] / s) * s, math.ceil(o.bb[4] / s) * s
    table.insert(o.L, rest ~= "" and 2 or 1, ("\\draw[arith grid] (%s,%s) grid[step=%s] (%s,%s);"):format(fmt(a), fmt(b), fmt(s), fmt(c), fmt(d)))
  end
  if rest ~= "" then o:emit("\\end{scope}") end
  o:emit("\\arithStepCount{" .. n .. "}%")
  o:write(q)
end

------------------------------------------------------------------------
-- Texte
------------------------------------------------------------------------
local X = {}
T.texts, T.textknown = X, {}
local textkeys = D.set("format;group;reduce;digits;equation;gap;form;steps;descending;kind")
local function places(lang, k) return T.placeshort(lang, k) end

-- Ergebnis setzen, auf Wunsch als Luecke; lhs = linke Seite bei equation
local function result(m, s, lhs, rel)
  if K.bool(m.gap, false) then s = "\\arithGap{" .. s .. "}" end
  if lhs and K.bool(m.equation, false) then s = "\\ensuremath{" .. lhs .. (rel or "=") .. "{}}" .. s end
  return s
end
T.result = result
local function mathy(s) return "\\ensuremath{" .. s .. "}" end

function X.arithValue(a, m, F)
  local z = T.number(a[1])
  if m.digits then z = N.round(z, -floor(R.num(m.digits, 2))) end
  return result(m, mathy(N.tex(z, F)))
end
function X.arithRound(a, m, F)
  local z, k = T.number(a[1]), T.place(a[2], 0)
  local r = N.round(z, k)
  local same = z.rep == "" and Q.cmp(r.q, z.q) == 0
  return result(m, mathy(N.tex(r, F)), N.tex(z, F), same and "=" or "\\approx")
end
function X.arithExpanded(a, m, F, lang)
  local z = T.number(a[1])
  local form = type(m.form) == "string" and m.form or "products"
  local L = {}
  for _, t in ipairs(N.terms(z)) do
    local d, k = t[1], t[2]
    local one = N.shift(N.parse("1"), k)
    if form == "values" then L[#L + 1] = N.tex(N.shift(N.parse(tostring(d)), k), F)
    elseif form == "powers" then L[#L + 1] = d .. "\\cdot 10^{" .. k .. "}"
    elseif form == "places" then L[#L + 1] = d .. "\\,\\text{" .. places(lang, k) .. "}"
    else L[#L + 1] = d .. "\\cdot " .. N.tex(one, F) end
  end
  if #L == 0 then L[1] = "0" end
  if z.rep ~= "" then L[#L + 1] = "\\dots" end
  local s = table.concat(L, "+")
  if z.neg then s = "-(" .. s .. ")" end
  return result(m, mathy(s), N.tex(z, F))
end
function X.arithWords(a, m, F, lang)
  local z = T.number(a[1])
  local s = N.words(z, lang, type(m.kind) == "string" and m.kind or nil)
  if not s then warn("Zahl '" .. a[1] .. "' ist fuer ein Zahlwort zu gross") s = "?" end
  return result(m, s)
end
function X.arithRoman(a, m, F)
  local z = T.number(a[1])
  local n = z.kind == "integer" and not z.neg and tonumber(z.int)
  local L = n and N.romanparts(n)
  if not L then
    warn("Roemische Zahlen gibt es hier nur von 1 bis 3999, nicht fuer '" .. a[1] .. "'")
    return "?"
  end
  local s = "\\text{" .. N.roman(n) .. "}"
  if K.bool(m.steps, false) then
    local A, B = {}, {}
    for i, r in ipairs(L) do A[i], B[i] = "\\text{" .. r[1] .. "}", N.tex(N.parse(tostring(r[2])), F) end
    if #L > 1 then s = table.concat(B, "+") .. "=" .. table.concat(A, "\\,") .. "=" .. s end
  end
  return result(m, mathy(s), N.tex(z, F))
end
function X.arithFromRoman(a, m, F)
  local v, err = N.fromroman(a[1])
  if not v then warn(err) return "?" end
  local s = N.tex(N.parse(tostring(v)), F)
  if K.bool(m.steps, false) then
    local B = {}
    for i, r in ipairs(N.romanparts(v)) do B[i] = N.tex(N.parse(tostring(r[2])), F) end
    if #B > 1 then s = table.concat(B, "+") .. "=" .. s end
  end
  return result(m, mathy(s), "\\text{" .. trim(a[1]):upper() .. "}")
end
function X.arithCompare(a, m, F)
  local x, y = T.number(a[1]), T.number(a[2])
  local c = Q.cmp(x.q, y.q)
  local sign = c < 0 and "<" or c > 0 and ">" or "="
  sign = K.bool(m.gap, false) and "\\mathrel{\\arithGap{$" .. sign .. "$}}" or sign
  F.reduce = false
  return mathy(N.tex(x, F) .. sign .. N.tex(y, F))
end
function X.arithOrder(a, m, F)
  local L = T.numbers(a[1])
  local down = K.bool(m.descending, false)
  for i, z in ipairs(L) do z.i = i end
  table.sort(L, function(x, y)
    local c = Q.cmp(x.q, y.q)
    if c == 0 then return x.i < y.i end
    return (c < 0) ~= down end)
  F.reduce = false
  local s = {}
  for i, z in ipairs(L) do
    if i > 1 then s[#s + 1] = Q.cmp(L[i - 1].q, z.q) == 0 and "=" or down and ">" or "<" end
    s[#s + 1] = K.bool(m.gap, false) and "\\arithGap{$" .. N.tex(z, F) .. "$}" or N.tex(z, F)
  end
  return mathy(table.concat(s))
end

-- Zeilen eines mehrzeiligen Rechenwegs (aligned, auch geschachtelt): alles nach Zeile n bleibt leer
local function rows(s, n, mark)
  local count = 0
  local function cut(b)                 -- Zeilen { Zellen.., sep = } auf oberster Ebene
    local Z, z, i, from, depth = {}, {}, 1, 1, 0
    while i <= #b do
      local c = b:sub(i, i)
      if c == "\\" then
        local w = b:match("^\\%a+", i) or b:sub(i, i + 1)
        if w == "\\begin" then depth = depth + 1 elseif w == "\\end" then depth = depth - 1 end
        if w == "\\\\" and depth == 0 then
          z[#z + 1] = b:sub(from, i - 1)
          local opt = b:match("^%[[^%]]*%]", i + 2) or ""
          z.sep = w .. opt
          Z[#Z + 1], z = z, {}
          i = i + 2 + #opt
          from = i
        else i = i + #w end
      else
        if c == "{" then depth = depth + 1 elseif c == "}" then depth = depth - 1
        elseif c == "&" and depth == 0 then z[#z + 1] = b:sub(from, i - 1); from = i + 1 end
        i = i + 1
      end
    end
    z[#z + 1] = b:sub(from)
    Z[#Z + 1] = z
    return Z
  end
  local head, tail = "\\begin{aligned}[t]", "\\end{aligned}"
  local function walk(b)
    local out = {}
    for _, z in ipairs(cut(b)) do
      local nested
      for _, x in ipairs(z) do if x:sub(1, #head) == head and x:sub(-#tail) == tail then nested = true end end
      if nested then
        for i, x in ipairs(z) do if x ~= "" then z[i] = head .. walk(x:sub(#head + 1, -#tail - 1)) .. tail end end
      else
        count = count + 1
        if mark and count == n and n > 1 then for i, x in ipairs(z) do if x ~= "" then z[i] = "\\arithCurrent{" .. x .. "}" end end end
        if n and count > n then for i, x in ipairs(z) do if x ~= "" then z[i] = "\\phantom{{}" .. x .. "}" end end end
      end
      out[#out + 1] = table.concat(z, "&") .. (z.sep or "")
    end
    return table.concat(out)
  end
  local a, b = "\\ensuremath{" .. head, tail .. "}"
  if s:sub(1, #a) ~= a or s:sub(-#b) ~= b then return s, 1 end
  s = a .. walk(s:sub(#a + 1, -#b - 1)) .. b
  return s, count
end
local stepped = { arithSolve = true, arithTermCalculate = true, arithSignCalculate = true, arithPeriodFraction = true,
  arithEgyptianFraction = true, arithContinued = true }

function T.text(cmd, opts, args, lang, group, step, highlight)
  need(cmd)
  local m, rest = D.split(opts, T.textknown[cmd] or textkeys)
  if rest ~= "" then warn("\\" .. cmd .. ": Option '" .. rest .. "' unbekannt") end
  local F = { lang = lang, group = type(m.group) == "string" and m.group or group, format = m.format }
  if m.reduce then F.reduce = K.bool(m.reduce, true) end
  if step and not m.step and (T.textknown[cmd] or {}).step then m.step, m.highlight = tostring(step), highlight and "true" or m.highlight end
  local s = X[cmd](args, m, F, lang)
  if stepped[cmd] then
    local n
    s, n = rows(s, m.step and R.num(m.step), K.bool(m.highlight, false))
    if n > 1 then s = "\\arithStepCount{" .. n .. "}" .. s end
  end
  return s
end
function T.raw(s) return N.raw(T.number(s)) end

return T
