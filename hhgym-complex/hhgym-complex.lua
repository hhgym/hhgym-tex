-- hhgym-complex.lua -- Rechenkern von hhgym-complex (komplexe Zahlen im Bild)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Aufrufe aus TeX:
--   T.run{cmd=, opts=, args={..}, defs={{name, zahl}, ..}, scene=, lang=, solutions=, hash=, outfile=}
--                                               schreibt ein Bild
--   T.text(cmd, opts, args, defs, lang, solutions, step, highlight)   Text;  T.raw(zahl, groesse, opts, defs)   rohe Zahl
-- Genau gerechnet wird in hhgym-cas-gaussian.lua.
-- Teile: -plane (Zahlenebene, Punkte, Zeiger), -forms (Umrechnung, Werte), -operations (Rechenarten), -expression (Terme),
-- -roots (Gleichungen), -geometry (Ortsmengen, Abbildungen),
-- -euclidean (Geometrie rechnen, Inversion, Saetze), -mappings (Abbildungen, Moebius),
-- -coloring (Farbbilder, Nullstellen, Betragsgebirge), -sphere (Zahlenkugel), -analysis (Reihen, Integrale),
-- -phasors (Wechselstrom), -iteration (Iteration z^2 + c). Ein Teil ergaenzt
-- T.cmd.<Befehl>(q, m, C, args), T.known.<Befehl> und T.texts.<Befehl>, T.textknown.<Befehl>.
-- Gezeichnet wird in cm; C.o rechnet in Einheiten der Zahlenebene um (C.V.u: cm je Einheit).
local T = {}
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local B = require("hhgym-base-table")
local G = require("hhgym-cas-gaussian")
local Pl = require("hhgym-base-place")
local R = D.reader("hhgym-complex")
local warn, trim, max, min, floor = R.warn, K.trim, math.max, math.min, math.floor
T.K, T.D, T.B, T.G, T.Pl, T.R, T.warn = K, D, B, G, Pl, R, warn
T.cmd, T.known, T.texts, T.textknown = {}, {}, {}, {}
local format = "digits;format;angle unit;angle range"      -- Optionen aller Befehle
T.formatkeys = format

------------------------------------------------------------------------
-- Zahlen und Namen
------------------------------------------------------------------------
local greek = {}
for w in ("alpha beta gamma delta epsilon varepsilon zeta eta theta vartheta iota kappa lambda mu nu xi rho sigma tau phi varphi chi psi omega"):gmatch("%a+") do greek[w] = true end
-- z1, z_1, w', alpha -> Formel
function T.nametex(s)
  local head, rest = s:match("^(%a+)(.*)$")
  if not head then return s end
  local a, sub = head:match("^(%a)(%a*)$")
  local h = greek[head] and "\\" .. head or #head == 1 and head or a .. "_{\\mathrm{" .. sub .. "}}"
  local i, prime = rest:match("^_?([%w]*)('*)$")
  if not i then return h end
  return h .. (i ~= "" and "_{" .. i .. "}" or "") .. prime
end
-- gespeicherte Zahlen der Reihe nach ausrechnen; spaetere duerfen fruehere benutzen
function T.names(defs)
  local N = {}
  for _, d in ipairs(defs or {}) do
    local n = trim(d[1])
    if not n:match("^%a+_?%w*'*$") or G.reserved[n] then warn("\\cplxNumber: '" .. n .. "' geht nicht als Name")
    else
      local z, err = G.parse(d[2], N)
      if z then N[n] = z else warn(err) end
    end
  end
  return N
end
-- Zahl z mit z.name (gespeichert) und z.src
function T.number(s, N)
  s = trim(K.stripbraces(tostring(s)))
  local z, err = G.parse(s, N)
  if not z then warn(err) return nil end
  z.src = s
  if N[s] then z.name, z.dec = s, N[s].dec end
  return z
end
function T.numbers(s, N)
  local L = {}
  for _, e in ipairs(K.splittop(K.stripbraces(s))) do
    if trim(e) ~= "" then L[#L + 1] = T.number(e, N) end
  end
  return L
end
-- Schreibweise fuer G.tex usw. aus den Optionen
function T.style(m, C)
  local o = { lang = C.lang, digits = floor(max(0, min(12, R.num(m.digits, 2)))), unit = m["angle unit"] == "rad" and "rad" or "deg",
    positive = m["angle range"] ~= "symmetric", format = m.format ~= "auto" and m.format or nil }
  if o.format and o.format ~= "fraction" and o.format ~= "decimal" then warn("format: fraction, decimal oder auto, nicht " .. tostring(m.format)) o.format = nil end
  return o
end
local forms = { cartesian = G.tex, polar = G.polartex, exponential = G.exptex }
function T.form(z, o, form)
  local f = forms[form or "cartesian"]
  if not f then warn("Form '" .. tostring(form) .. "' gibt es nicht: cartesian, polar oder exponential") f = G.tex end
  return f(z, o)
end
function T.eq(ok) return ok and "=" or "\\approx " end
function T.say(C, de, en) return C.lang == "de" and de or en end

-- Beschriftung nach der Option v: name (oder ohne Wert), value, both, none, sonst eigener Text
function T.caption(v, name, value, exact)
  if v == nil or v == "none" or v == "false" then return nil end
  if (v == true or v == "true" or v == "name" or v == "both") and not name then v = "value" end
  if v == true or v == "true" or v == "name" then return "$" .. name .. "$" end
  if v == "value" then return "$" .. value .. "$" end
  if v == "both" then return "$" .. name .. T.eq(exact) .. value .. "$" end
  return K.stripbraces(v)
end

------------------------------------------------------------------------
-- Luecken und Rechenwege
------------------------------------------------------------------------
function T.gapset(m, n) return B.gapset(m, n, R.num(m.seed, 1), warn) end
-- mehrzeilige Rechnung; L: { {links, rechts mit {k, text}-Teilen fuer Luecken}, .. }, count: Zahl der Luecken
-- S: Auswahl der Luecken, wenn sie schon feststeht
function T.lines(m, L, count, S)
  S = S or T.gapset(m, count)
  local at = m.step and floor(R.num(m.step, 1))
  T.count = #L
  local out = {}
  for i, l in ipairs(L) do
    local s = ""
    for j = 2, #l do
      local t = l[j]
      s = s .. (type(t) == "table" and (S[t[1]] and "\\cplxgap{$" .. t[2] .. "$}" or t[2]) or t)
    end
    local u, w = l[1], "{}" .. s
    local pre = at and i > at and "\\phantom{" or at == i and K.bool(m.highlight, false) and "\\cplxCurrent{"
    if pre then u, w = u ~= "" and pre .. u .. "}" or "", pre .. w .. "}" end
    out[i] = u .. "&" .. w
  end
  return "\\ensuremath{\\begin{aligned}" .. table.concat(out, "\\\\[\\cplxlineskip]") .. "\\end{aligned}}"
end

-- Klammern um eine Formel, gross bei Bruechen
function T.bracket(s) return s:find("\\frac") and "\\left(" .. s .. "\\right)" or "(" .. s .. ")" end

require("hhgym-complex-plane")(T)
require("hhgym-complex-forms")(T)
require("hhgym-complex-operations")(T)
require("hhgym-complex-expression")(T)
require("hhgym-complex-roots")(T)
require("hhgym-complex-geometry")(T)
require("hhgym-complex-euclidean")(T)
require("hhgym-complex-mappings")(T)
require("hhgym-complex-coloring")(T)
require("hhgym-complex-sphere")(T)
require("hhgym-complex-analysis")(T)
require("hhgym-complex-phasors")(T)
require("hhgym-complex-iteration")(T)

------------------------------------------------------------------------
-- Bild und Text
------------------------------------------------------------------------
function T.run(q)
  local m, rest = D.split(q.opts, D.set(format .. ";name;step;highlight;" .. (T.known[q.cmd] or "")))
  local o = D.output("cplx")
  local C = { o = o, q = q, m = m, lang = q.lang, sol = q.solutions, names = T.names(q.defs),
    name = type(m.name) == "string" and m.name or "cplx", rest = rest }
  C.st = T.style(m, C)
  T.cmd[q.cmd](q, m, C, q.args)
  for _, k in ipairs(m.places and m.places:unused() or {}) do warn(q.cmd .. ": pos/dist: Beschriftung " .. k .. " gibt es hier nicht") end
  local at = m.step and R.num(m.step)
  if at and K.bool(m.highlight, false) and at > 1 then        -- was im Schritt neu ist, hervorheben
    local now = o:stageat(at, true)
    for i, l in ipairs(o.L) do
      if now and o.S[i] == now then
        if l:sub(1, 5) == "\\node" then o.L[i] = "\\begin{scope}[cplx current]" .. l .. "\\end{scope}"
        else o.L[i] = l:gsub("^\\cplxPath{([^{}]*)}", "\\cplxPath{%1,cplx current line}") end
      end
    end
  end
  local n = o:reveal(at, "cplx covered", true)
  if C.V and not q.scene then                                 -- eigene Zahlenebene
    table.insert(o.L, 1, ("\\begin{scope}[%s,%s]"):format(C.V.vectors, rest))
    o:emit("\\end{scope}")
  elseif rest ~= "" then
    table.insert(o.L, 1, "\\begin{scope}[" .. rest .. "]")
    o:emit("\\end{scope}")
  end
  if q.cmd == "complexplane" then
    o:emit("\\gdef\\cplx@newplane{" .. C.V.code .. "}%")
    o:emit("\\gdef\\cplx@newkeys{" .. rest .. "," .. C.V.vectors .. "}%")
  end
  o:emit("\\cplxStepCount{" .. n .. "}%")
  o:write(q)
end
function T.text(cmd, opts, args, defs, lang, solutions, step, highlight)
  local m, rest = D.split(opts, D.set(format .. ";" .. (T.textknown[cmd] or "")))
  if rest ~= "" then warn("\\" .. cmd .. ": Option '" .. rest .. "' unbekannt") end
  local C = { lang = lang, sol = solutions, m = m, names = T.names(defs) }
  C.st = T.style(m, C)
  if step and not m.step then m.step, m.highlight = tostring(step), highlight and "true" or m.highlight end
  T.count = 1
  local s = T.texts[cmd](args, m, C)
  return T.count > 1 and "\\cplxStepCount{" .. T.count .. "}" .. s or s   -- Zahl der Schritte fuer Bildfolgen
end

return T
