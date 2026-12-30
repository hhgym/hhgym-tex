-- hhgym-numerics.lua -- Rechenkern von hhgym-numerics (numerische Verfahren Schritt fuer Schritt)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Aufrufe aus TeX:
--   T.run{cmd=, opts=, args={..}, lang=, solutions=, hash=, outfile=}   schreibt ein Bild
--   T.text(cmd, opts, args, lang, solutions)   Text;  T.raw(spec, groesse)   rohe Zahl
-- Das Argument eines Befehls ist die Angabe eines Verfahrens, z. B. "newton, f=x^2-2, start=2".
-- Gerechnet wird in hhgym-cas-rootfinding.lua, Terme liest hhgym-cas-term.lua.
-- Teile: -plot (Koordinatensysteme), -roots (Nullstellen), -polynomial (Horner-Schema, alle
-- Nullstellen), -iteration (Fixpunkte, Konvergenz), -euclidean (euklidischer Algorithmus),
-- -integration (Integrale), -interpolation (Kurven durch Punkte), -errors (Ableitungen, Rundungsfehler),
-- -ode (Differentialgleichungen), -linear (Gleichungssysteme, Eigenwerte), -determinants. Ein Teil ergaenzt T.cmd.<Befehl>(q, m, C, args), T.known.<Befehl> und T.texts.<Befehl>.
local T = {}
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local M = require("hhgym-cas-term")
local S = require("hhgym-cas-rootfinding")
local B = require("hhgym-base-table")
local N = require("hhgym-cas-num")
local R = D.reader("hhgym-numerics")
local warn, trim, fmt, max, min, floor, abs = R.warn, K.trim, K.fmt, math.max, math.min, math.floor, math.abs
T.K, T.D, T.M, T.S, T.B, T.R, T.N, T.warn = K, D, M, S, B, R, N, warn
T.cmd, T.known, T.texts, T.textknown = {}, {}, {}, {}
local common = "name;step;highlight"                    -- Optionen aller Bilder

------------------------------------------------------------------------
-- Zahlen
------------------------------------------------------------------------
-- Zahl oder Term ohne Variable, Winkel im Bogenmass
function T.number(s, default)
  if s == nil or s == true then return default end
  local x = tonumber(s)
  if x then return x + 0.0 end
  local t, err = M.parse(s)
  if not t or not M.constant(t) then warn(err or "'" .. s .. "' ist keine Zahl") return default end
  return M.compile(t)(0)
end
function T.int(s, default, lo, hi)
  local v = T.number(s, default)
  if not v then return nil end
  return floor(max(lo or 0, min(hi or 60, v)) + 0.5)
end
local function comma(lang, s) return lang == "en" and s or (s:gsub("%.", function() return "{,}" end)) end
local function sci(x, d, lang)
  local e = floor(math.log(abs(x), 10) + 1e-12)
  local a = string.format("%." .. d .. "f", x / 10.0 ^ e)
  if abs(tonumber(a)) >= 10 then e = e + 1; a = string.format("%." .. d .. "f", x / 10.0 ^ e) end
  return comma(lang, a) .. "\\cdot 10^{" .. e .. "}"
end
T.sci = sci
-- feste Stellenzahl; sehr grosse Zahlen und (mit small) kleine mit Zehnerpotenz
function T.fixed(x, d, lang, small)
  if x ~= x then return "\\text{--}" end
  if x == 0 then return comma(lang, string.format("%." .. d .. "f", 0)) end
  local s = string.format("%." .. d .. "f", x)
  if abs(x) >= 1e6 or small and abs(x) < 5 * 10.0 ^ -d and abs(tonumber(s) - x) > 1e-12 then return sci(x, 1, lang) end
  if tonumber(s) == 0 then s = s:gsub("^%-", "") end
  return comma(lang, s)
end
-- kurz: ohne Nullen am Ende; zweiter Wert: ist die Zahl genau?
function T.short(x, d, lang)
  if x == 0 then return "0", true end
  if abs(x) >= 1e6 or abs(x) < 5 * 10.0 ^ -d then return sci(x, 2, lang), false end
  local s = string.format("%." .. d .. "f", x)
  local exact = abs(tonumber(s) - x) <= 1e-12 * max(1, abs(x))
  if exact and s:find("%.") then s = s:gsub("0+$", ""):gsub("%.$", "") end
  return comma(lang, s), exact
end
function T.math(s) return "$" .. s .. "$" end
function T.interval(C, a, b) return "[" .. a .. (C.lang == "en" and "," or ";") .. b .. "]" end
-- Text in der Sprache des Dokuments
function T.say(C, de, en) return C.lang == "de" and de or en end
-- Listen, endliche Zahlen, Schreibweisen
T.finite = require("hhgym-cas-real").finite
function T.list(v)
  local L = {}
  for _, s in ipairs(K.splittop(K.stripbraces(type(v) == "string" and v or ""))) do s = trim(s) if s ~= "" then L[#L + 1] = K.stripbraces(s) end end
  return L
end
function T.numbers(v) return R.list("{" .. K.stripbraces(type(v) == "string" and v or "") .. "}", T.number) end
function T.eq(exact) return exact and "=" or "\\approx " end
-- Zahl kurz, negative in Klammern
function T.par(v, d, lang) local s = T.short(v, d, lang) return v < 0 and "(" .. s .. ")" or s end
-- Fehler mit zwei geltenden Stellen, sehr kleine und grosse mit Zehnerpotenz
function T.errtex(e, lang, zero)
  if not T.finite(e) then return "\\text{--}" end
  if e < (zero or 1e-13) then return "0" end
  return e >= 0.01 and e < 1e4 and comma(lang, ("%." .. max(0, 1 - floor(math.log(e, 10) + 1e-9)) .. "f"):format(e)) or T.sci(e, 1, lang)
end
-- p geltende Stellen, ohne Nullen am Ende
function T.sig(v, p, lang)
  if v == 0 then return "0" end
  if not T.finite(v) then return "\\text{--}" end
  local s, e = ("%." .. p - 1 .. "e"):format(v):match("^(.-)e(.*)$")
  e = tonumber(e)
  local function strip(z) return z:find("%.") and z:gsub("0+$", ""):gsub("%.$", "") or z end
  if e < -4 or e >= 7 then return comma(lang, (strip(s))) .. "\\cdot 10^{" .. e .. "}" end
  return comma(lang, (strip(("%." .. max(0, p - 1 - e) .. "f"):format(tonumber(s .. "e" .. e)))))
end
-- Breite einer Formel mit Funktionsnamen, Wurzeln und Bruechen in cm
function T.texwidth(s)
  s = s:gsub("%$", "")
  local w = 0
  s = s:gsub("\\frac(%b{})(%b{})", function(a, b) w = w + 0.72 * max(T.texwidth(a), T.texwidth(b)) + 0.08 return "" end)
  s = s:gsub("%^(%b{})", function(a) w = w + 0.7 * T.texwidth(a) return "" end)
  s = s:gsub("\\sqrt", function() w = w + 0.3 return "" end)
  s = s:gsub("\\([a-z][a-z]+)", function(a) if #a <= 6 and a ~= "left" and a ~= "right" and a ~= "mathrm" then w = w + 0.17 * #a + 0.08 end return "" end)
  return w + B.width(s) + select(2, s:gsub("%-", "")) * 0.2 + select(2, s:gsub("%+", "")) * 0.2
end
-- Zahl der Stellen nach dem Komma, auf die x mit y uebereinstimmt (gerundet)
function T.agree(x, y)
  if x == y then return 15 end
  return max(0, min(15, floor(-math.log(2 * abs(x - y), 10) + 1e-9)))
end

------------------------------------------------------------------------
-- Angabe eines Verfahrens lesen und rechnen
------------------------------------------------------------------------
local alias = { ["false position"] = "regula falsi", falsi = "regula falsi", bisect = "bisection", simplified = "simplified newton", ["fixed"] = "fixed point" }
local keys = D.set("f;df;ddf;g;dg;a;start;start 2;from;to;steps;tolerance;f tolerance;round;method;name")
T.methods = S.family
function T.function_of(m, what)
  local t, err = M.parse(m.f == nil and "x^2-2" or m.f)
  if m.f == nil then warn(what .. ": f=... fehlt, es gilt f=x^2-2") end
  if not t then warn(err) t = M.parse("x^2-2") end
  return t
end
-- Vorzeichenwechsel in der Naehe des Nullpunkts, wenn kein Intervall angegeben ist
local function look(f)
  for k = 1, 20 do
    for _, a in ipairs { k - 1, -k } do
      local u, v = f(a), f(a + 1)
      if u == u and v == v and u * v < 0 then return a, a + 1 end
    end
  end
end
local memo = {}
function T.problem(spec, what)
  local key = spec
  if memo[key] then return memo[key] end
  local p = K.parse(spec)
  local m, method = p.map, nil
  for _, it in ipairs(p.order) do
    local w = alias[it.k] or it.k
    if it.v == nil and S.family[w] then method = w
    elseif it.v == nil and w == "heron" then method = "newton" m.heron = true
    elseif it.k == "method" then method = alias[it.v] or it.v
    elseif not keys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end
  end
  if method and not S.family[method] then warn(what .. ": Verfahren '" .. method .. "' gibt es nicht") method = nil end
  method = method or "newton"
  local P = { method = method, family = S.family[method], m = m }
  local function derivative(v, t)
    if v == nil then return M.diff(t) end
    local d, err = M.parse(v)
    if not d then warn(err) end
    return d or M.diff(t)
  end
  if P.family == "fixed" then                                -- f = g(x) - x
    if m.g == nil then warn(what .. ": g=... fehlt, es gilt g=cos(x)") end
    local g, err = M.parse(m.g == nil and "cos(x)" or m.g)
    if not g then warn(err) g = M.parse("cos(x)") end
    P.tg, P.dtg = g, derivative(m.dg, g)
    P.g, P.dg = M.compile(P.tg), M.compile(P.dtg)
    P.t = M.sub(g, M.var)
    m = setmetatable({ df = false, ddf = false }, { __index = m })
    P.dt = M.sub(P.dtg, M.num(1))
    P.ddt = M.diff(P.dtg)
  else
    if m.heron then                                          -- Newton fuer x^2 - a
      P.heron = T.number(m.a, 2)
      if P.heron <= 0 then warn(what .. ": a muss positiv sein") P.heron = 2 end
      P.t = M.sub(M.parse("x^2"), M.num(P.heron))
      if m.start == nil then m.start = tostring(floor(math.sqrt(P.heron)) + 1) end
    else P.t = T.function_of(m, what) end
    P.dt = derivative(m.df, P.t)
    P.ddt = derivative(m.ddf, P.dt)
  end
  P.f, P.df, P.ddf = M.compile(P.t), M.compile(P.dt), M.compile(P.ddt)
  P.round = m.round and T.int(m.round, 4, 0, 12) or nil
  local o = { method = method, f = P.f, df = P.df, ddf = P.ddf, g = P.g, round = P.round,
    steps = m.steps and T.int(m.steps, 4, 1, 60) or nil, tol = T.number(m.tolerance), ftol = T.number(m["f tolerance"]) }
  local a, b = T.number(m.from), T.number(m.to)
  if P.family == "bracket" then
    if not a or not b then
      local u, v = look(P.f)
      if not u then warn(what .. ": from und to angeben, ein Vorzeichenwechsel wurde nicht gefunden") u, v = 0, 1 end
      a, b = a or u, b or v
      if a == b then b = a + 1 end
    end
    o.a, o.b = a, b
  elseif P.family == "secant" then
    o.x0 = T.number(m.start, a or 1)
    o.x1 = T.number(m["start 2"], m.start == nil and b or o.x0 + 1)
    if o.x0 == o.x1 then warn(what .. ": die beiden Startwerte sind gleich") o.x1 = o.x0 + 1 end
  else o.x0 = T.number(m.start, a or 1) end
  -- eine Naeherung aus der vorigen, soweit sie nur von ihr abhaengt
  if method == "newton" then P.map = function(x) return x - P.f(x) / P.df(x) end
  elseif method == "halley" then P.map = function(x) local u, v = P.f(x), P.df(x) return x - 2 * u * v / (2 * v * v - u * P.ddf(x)) end
  elseif method == "fixed point" then P.map = P.g
  elseif method == "steffensen" then
    P.map = function(x)
      local y = P.g(x)
      local v = P.g(y) - 2 * y + x
      return v == 0 and y or x - (y - x) ^ 2 / v
    end
  end
  P.o, P.r = o, S.run(o)
  local r = P.r
  if r.status == "no sign change" then
    warn(what .. ": f hat an beiden Enden des Intervalls dasselbe Vorzeichen, " .. method .. " kann nicht beginnen")
  elseif r.status == "flat" then warn(what .. ": Nenner null, das Verfahren endet hier")
  elseif r.status == "undefined" then warn(what .. ": f ist an einer Naeherung nicht definiert, das Verfahren endet hier") end
  memo[key] = P
  return P
end
-- Bezeichnung der n-ten Naeherung
function T.xname(P, n, sub) return (P.method == "bisection" and "m" or "x") .. "_{" .. n .. "}" end
-- Satz zum Ergebnis
function T.result(P, C, d)
  local r = P.r
  local L = r.x[#r.x]
  local say = function(de, en) return T.say(C, de, en) end
  if r.status == "no sign change" then
    return say("$f$ hat an beiden Enden des Intervalls dasselbe Vorzeichen.", "$f$ has the same sign at both ends of the interval.") end
  if not L then return say("$f$ ist am Rand nicht definiert.", "$f$ is not defined at the boundary.") end
  local x = T.xname(P, L.n)
  if r.status == "flat" and P.family == "fixed" then return say("Der Nenner ist null: kein weiterer Schritt möglich.", "The denominator is zero: no further step possible.")
  elseif r.status == "flat" then
    return P.family == "secant" and say("Die Sekante ist waagerecht: kein weiterer Schritt möglich.", "The secant is horizontal: no further step possible.")
      or say("Die Tangente bei $" .. x .. "$ ist waagerecht: kein weiterer Schritt möglich.", "The tangent at $" .. x .. "$ is horizontal: no further step possible.")
  elseif r.status == "undefined" then
    local f = P.family == "fixed" and "$g$" or "$f$"
    return say(f .. " ist bei $" .. x .. "=" .. T.short(L.x, d, C.lang) .. "$ nicht definiert.", f .. " is not defined at $" .. x .. "=" .. T.short(L.x, d, C.lang) .. "$.")
  elseif r.status == "cycle" then
    return say("Die Werte wiederholen sich: $" .. x .. "=" .. T.xname(P, L.n - r.period) .. "$.", "The values repeat: $" .. x .. "=" .. T.xname(P, L.n - r.period) .. "$.")
  elseif r.status == "diverges" then
    if P.family == "fixed" then return say("Die Werte laufen vom Fixpunkt weg.", "The values move away from the fixed point.") end
    return say("Die Werte laufen von der Nullstelle weg.", "The values move away from the root.")
  end
  local s, exact = T.short(L.x, d, C.lang)
  if r.status == "exact" then return (P.family == "fixed" and say("Fixpunkt: ", "Fixed point: ") or say("Nullstelle: ", "Root: ")) .. "$" .. x .. (exact and "=" or "\\approx ") .. s .. "$" end
  return say("Näherung: ", "Approximation: ") .. "$" .. x .. (exact and "=" or "\\approx ") .. s .. "$"
end

-- Luecken: blank (alles) oder gaps (Anzahl, all, Nummern)
function T.gapset(m, n) return B.gapset(m, n, R.num(m.seed, 1), warn) end
function T.gapper(m, n)                    -- function(i, s): Teil i der Rechnung, als Luecke oder nicht
  local G = T.gapset(m, n)
  return function(i, s) return G[i] and "\\numGap{$" .. s .. "$}" or s end
end
-- Angaben spec und dazu die Aenderungen aus with; read(spec, what) liest eine Angabe
function T.several(read, m, spec, what)
  local L = { read(spec, what) }
  for _, s in ipairs(T.list(m.with)) do L[#L + 1] = read(spec .. "," .. s, what) end
  return L
end
-- Tabelle, in der alles ausser given(i, c) eine Luecke sein kann; liefert rechten und unteren Rand
function T.table(C, m, head, rows, given, more)
  local id, n = {}, 0
  for i, r in ipairs(rows) do
    id[i] = {}
    for c, s in ipairs(r) do if s ~= "" and not given(i, c) then n = n + 1 id[i][c] = n end end
  end
  local G = T.gapset(m, n)
  local t = { style = "num", head = head, rows = rows, h = R.num(m["row height"], 0.6), sol = C.sol,
    stage = function(i) return i end, hide = function(i, c) return id[i][c] and G[id[i][c]] end }
  for k, v in pairs(more or {}) do t[k] = v end
  return B.draw(C.o, t)
end
-- mehrzeilige Rechnung; L: { {links, rechts mit {k, text}-Teilen fuer Luecken}, .. }, count: Zahl der Luecken
function T.lines(m, L, count)
  local G = T.gapset(m, count)
  local at = m.step and T.int(m.step, 1, 0, 99)
  T.count = #L
  local out = {}
  for i, l in ipairs(L) do
    local s = ""
    for j = 2, #l do
      local t = l[j]
      s = s .. (type(t) == "table" and (G[t[1]] and "\\numGap{$" .. t[2] .. "$}" or t[2]) or t)
    end
    local u, w = l[1], "{}" .. s
    local pre = at and i > at and "\\phantom{" or at == i and K.bool(m.highlight, false) and "\\numCurrent{"
    if pre then u, w = u ~= "" and pre .. u .. "}" or "", pre .. w .. "}" end
    out[i] = u .. "&" .. w
  end
  return "\\ensuremath{\\begin{aligned}" .. table.concat(out, "\\\\[\\numlineskip]") .. "\\end{aligned}}"
end
-- Satz unter einem Bild oder einer Tabelle
function T.sentence(C, low, stage, s, x)
  C.o:stage(stage)
  C.o:node("num text, anchor=north west", { x or 0, low - 0.15 }, s)
  C.o:track((x or 0) + 3, low - 0.7)
end

require("hhgym-numerics-plot")(T)
require("hhgym-numerics-roots")(T)
require("hhgym-numerics-polynomial")(T)
require("hhgym-numerics-iteration")(T)
require("hhgym-numerics-euclidean")(T)
require("hhgym-numerics-integration")(T)
require("hhgym-numerics-interpolation")(T)
require("hhgym-numerics-errors")(T)
require("hhgym-numerics-ode")(T)
require("hhgym-numerics-linear")(T)
require("hhgym-numerics-determinants")(T)
require("hhgym-numerics-orthogonal")(T)
require("hhgym-numerics-optimize")(T)
require("hhgym-numerics-functions")(T)
require("hhgym-numerics-pde")(T)
require("hhgym-numerics-freeform")(T)

------------------------------------------------------------------------
-- Bild und Text
------------------------------------------------------------------------
function T.run(q)
  local m, rest = D.split(q.opts, D.set(common .. ";" .. (T.known[q.cmd] or "")))
  local o = D.output("num")
  local C = { o = o, q = q, m = m, lang = q.lang, sol = q.solutions, name = type(m.name) == "string" and m.name or "num" }
  if rest ~= "" then o:emit("\\begin{scope}[" .. rest .. "]") end
  T.cmd[q.cmd](q, m, C, q.args)
  for _, k in ipairs(m.places and m.places:unused() or {}) do warn(q.cmd .. ": pos/dist: Beschriftung " .. k .. " gibt es hier nicht") end
  local at = m.step and R.num(m.step)
  if at and at > 1 and K.bool(m.highlight, false) then    -- was im Schritt neu ist, hervorheben
    local now = o:stageat(at, true)
    for i, l in ipairs(o.L) do
      if now and o.S[i] == now then
        if l:sub(1, 5) == "\\node" then o.L[i] = "\\begin{scope}[num current]" .. l .. "\\end{scope}"
        else o.L[i] = l:gsub("^\\numPath{([^{}]*)}", "\\numPath{%1,num current line}") end
      end
    end
  end
  local n = o:reveal(at, "num covered", true)
  if rest ~= "" then o:emit("\\end{scope}") end
  o:emit("\\numStepCount{" .. n .. "}%")
  o:write(q)
end
function T.text(cmd, opts, args, lang, solutions, step, highlight)
  local m, rest = D.split(opts, D.set(T.textknown[cmd] or ""))
  if rest ~= "" then warn("\\" .. cmd .. ": Option '" .. rest .. "' unbekannt") end
  local C = { lang = lang, sol = solutions, m = m }
  if step and not m.step then m.step, m.highlight = tostring(step), highlight and "true" or m.highlight end
  T.count = 1
  local s = T.texts[cmd](args, m, C)
  return T.count > 1 and "\\numStepCount{" .. T.count .. "}" .. s or s -- Zahl der Schritte fuer Bildfolgen
end
function T.raw(spec, what) return string.format("%.15g", T.quantity(spec, what, {}) or 0) end

return T
