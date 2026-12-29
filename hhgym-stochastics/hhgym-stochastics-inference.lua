-- hhgym-stochastics-inference.lua -- Bibliothek inference: Tests und Intervalle
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Rechnung in hhgym-cas-inference.lua. Diagramme werden als pgfplots-Achse ausgegeben.
-- q wie in hhgym-stochastics.lua, dazu
--   tests = { {name=, text=}, ... }   mit \stochHypothesis angegebene Tests
--   testcurrent                       Name des zuletzt angegebenen
local F = {}
local M = require("hhgym-stochastics")
local L = require("hhgym-stochastics-distributions")
local K = require("hhgym-base")
local Q = require("hhgym-cas-rational")
local P = require("hhgym-stochastics-calc-probability")
local V = require("hhgym-cas-distributions")
local I = require("hhgym-cas-inference")
local D = require("hhgym-base-draw")
local G = require("hhgym-base-plot")
local U = L.tools
local warn, hue = M.warn, M.hue
local max, min, abs, floor, ceil, sqrt, inf = math.max, math.min, math.abs, math.floor, math.ceil, math.sqrt, math.huge
local strip, trim, list, decimal, bool, fmt = K.stripbraces, K.trim, P.list, M.decimal, K.bool, K.fmt
local prob, amount, rel, num = U.prob, U.amount, U.rel, G.num

------------------------------------------------------------------------
-- 1. Optionen
------------------------------------------------------------------------
local testkeys = D.set("n;p0;p1;mu0;mu1;sigma;sd;alpha;beta;side;critical;method;correction;observed;mean;data;"
  .. "counts;probabilities;estimated;alternative")
local known = D.set("test;show;style;layout;legend;labels;colors;format;digits;range;name;decision;mark;bar width;"
  .. "level;z;k;h;p;length;relative;rows;columns;sums;cell width;cell height;notation;complement;level labels;names")
local function split(q)
  for _, k in ipairs { "opts", "expr", "spec" } do q[k] = M.clean(q[k]) end
  local t, m, rest = {}, {}, {}
  for _, it in ipairs(K.parse(q.opts or "").order) do
    local v = it.v == nil and true or it.v
    if testkeys[it.k] then t[it.k] = v elseif known[it.k] then m[it.k] = v else rest[#rest + 1] = it.raw end
  end
  m.rest = table.concat(rest, ",")
  m.de = q.language ~= "en"
  m.digits = math.tointeger(tonumber(m.digits or q.digits))
  m.format = m.format or q.format or "auto"
  m.auto = m.format == "auto"
  if m.auto or m.format == "fraction" then m.format = "decimal" end
  m.notation = "index"
  m.fills = {}
  for i, c in ipairs(list(type(m.colors) == "string" and m.colors or nil)) do m.fills[i] = strip(c) end
  return t, m
end
local function value(s, key)
  if s == nil then return nil end
  local v = U.number(tostring(s))
  if not v then error(key .. "=" .. tostring(s) .. " ist keine Zahl", 0) end
  return Q.value(v), v
end
local function values(s)
  local T = {}
  for i, x in ipairs(list(s)) do T[i] = value(x, "Liste") end
  return T
end
-- Mittelwert und Standardabweichung (n-1) einer Messreihe
local function sample(t)
  if type(t.data) ~= "string" then return end
  local X, s, r = values(t.data), 0, 0
  if #X < 2 then error("data braucht mindestens zwei Werte", 0) end
  for _, x in ipairs(X) do s = s + x end
  local mu = s / #X
  for _, x in ipairs(X) do r = r + (x - mu) ^ 2 end
  t.n, t.mean = t.n or #X, t.mean or string.format("%.15g", mu)
  if not t.sigma then t.sd = t.sd or string.format("%.15g", sqrt(r / (#X - 1))) end
end
-- Angaben des Tests: gespeicherter Test, ergaenzt um die Optionen
local function gather(q, t, m)
  if not (t.p0 or t.mu0 or t.counts) then
    local want = type(m.test) == "string" and strip(m.test) or q.testcurrent
    local hit
    for _, h in ipairs(q.tests or {}) do if h.name == want then hit = h end end
    if not hit then error(want and want ~= "" and "Test '" .. want .. "' ist nicht angegeben (\\stochHypothesis)"
      or "kein Test: \\stochHypothesis oder Optionen wie n=100,p0=0.5", 0) end
    for _, it in ipairs(K.parse(M.clean(hit.text)).order) do
      local v = it.v == nil and true or it.v
      if testkeys[it.k] then if t[it.k] == nil then t[it.k] = v end else warn("unbekannte Angabe im Test: " .. it.k) end
    end
  end
  return t
end
local function counts(s)
  local T = {}
  for i, r in ipairs(list(s)) do
    r = trim(r)
    if r:sub(1, 1) == "{" then T[i] = values(r) else T[i] = value(r, "counts") end
  end
  return T
end
local function maketest(t, n)
  sample(t)
  local o = { side = t.side, method = t.method, alternative = t.alternative }
  for _, k in ipairs { "n", "observed", "mean", "alpha", "estimated" } do o[k] = value(t[k], k) end
  if n then o.n = n end
  for _, k in ipairs { "p0", "p1", "mu0", "mu1", "sigma", "sd" } do
    local x, v = value(t[k], k)
    if x then F.keepfraction(x, v) o[k] = Q.exact(v) and tostring(v) or string.format("%.15g", x) end
  end
  if t.critical and not n then
    if t.critical == "optimal" then o.critical = "optimal"
    else
      local c = values(tostring(t.critical))
      o.critical = #c > 1 and c or c[1]
    end
  end
  o.correction = bool(t.correction, false)
  if type(t.counts) == "string" then o.counts = counts(t.counts) end
  if type(t.probabilities) == "string" then o.probabilities = values(t.probabilities) end
  local T = I.test(o)
  T.simple = bool(t.alternative, false) or t.critical == "optimal"
  T.o = o
  return T
end

------------------------------------------------------------------------
-- 2. Texte
------------------------------------------------------------------------
local function P1(x, m) return prob(Q.float(x), m) end        -- Wahrscheinlichkeit und "gerundet?"
local function N(x, m, d) return (amount(x, m, d)) end
local function level(x, m)                                    -- Sicherheitswahrscheinlichkeit, z. B. 95 %
  return (M.number(Q.lift(x), { format = "percent", digits = 2, de = m.de }))
end
local fractions = {}          -- p0=1/6 bleibt ein Bruch: Zahl -> Text
local function keepfraction(x, v)
  if not Q.exact(v) or v.d > 999 then return end
  local e = v.d
  while e % 2 == 0 do e = e // 2 end
  while e % 5 == 0 do e = e // 5 end
  if e > 1 then fractions[x] = (v.n < 0 and "-" or "") .. "\\stochfrac{" .. abs(v.n) .. "}{" .. v.d .. "}" end
end
F.keepfraction = keepfraction
local function ptext(p, m)
  if fractions[p] then return fractions[p] end
  return N(p, m, m.digits and max(4, m.digits) or 4)
end
local function words(s) return "\\text{" .. s .. "}" end
local function interval(a, b, m, d) return "[" .. N(a, m, d) .. (m.de and ";\\," or ",\\,") .. N(b, m, d) .. "]" end
local sym = function(T) return T.kind == "binomial" and "p" or "\\mu" end
local vname = function(T) return T.kind == "binomial" and "X" or T.kind == "normal" and "\\bar X" or T.kind == "student" and "T" or "\\chi^2" end
local function hypotheses(T, m)
  if T.kind == "chi" then
    if T.table then return words(m.de and "$H_0$: Die Merkmale sind unabhängig." or "$H_0$: The attributes are independent.") end
    return words(m.de and "$H_0$: Die Verteilung stimmt." or "$H_0$: The distribution is correct.")
  end
  local s, a = sym(T), ptext(T.v0, m)
  local r0, r1 = "=", "\\ne "
  if T.side == "right" then r0, r1 = "\\le ", ">" elseif T.side == "left" then r0, r1 = "\\ge ", "<" end
  local b = a
  if T.simple and T.v1 then r0, r1, b = "=", "=", ptext(T.v1, m) end
  return "H_0\\colon " .. s .. r0 .. a .. ",\\quad H_1\\colon " .. s .. r1 .. b
end
-- Bereich als Menge oder Intervall
local function seq(a, b)
  if b < a then return nil end
  if b - a <= 2 then local T = {} for k = a, b do T[#T + 1] = fmt(k, 0) end return table.concat(T, ";") end
  return fmt(a, 0) .. ";\\dots;" .. fmt(b, 0)
end
local function regiontex(T, m, keep)
  if T.kind == "binomial" then
    local n, R = T.n, {}
    if keep then R[1] = seq((T.lo or -1) + 1, (T.hi or n + 1) - 1)
    else
      if T.lo then R[1] = seq(0, T.lo) end
      if T.hi then R[#R + 1] = seq(T.hi, n) end
    end
    if #R == 0 then return "\\emptyset" end
    local s = {}
    for i, r in ipairs(R) do s[i] = "\\{" .. (m.de and r or r:gsub(";", ",")) .. "\\}" end
    return table.concat(s, "\\cup")
  end
  local sep = m.de and ";\\," or ",\\,"
  local a, b = T.lo and N(T.lo, m, 4), T.hi and N(T.hi, m, 4)
  local bot = T.kind == "chi" and "[0" or "(-\\infty"
  if keep then return (a and "(" .. a or bot) .. sep .. (b and b .. ")" or "\\infty)") end
  local R = {}
  if a then R[1] = "(-\\infty" .. sep .. a .. "]" end
  if b then R[#R + 1] = "[" .. b .. sep .. "\\infty)" end
  return table.concat(R, "\\cup")
end
local function condition(T, m, keep)          -- X >= 59
  local x = vname(T)
  local disc = T.kind == "binomial"
  local a, b = T.lo and N(keep and disc and T.lo + 1 or T.lo, m, 4), T.hi and N(keep and disc and T.hi - 1 or T.hi, m, 4)
  if keep then
    local le = disc and "\\le " or "<"
    if a and b then return a .. le .. x .. le .. b end
    return a and x .. (disc and "\\ge " or ">") .. a or b and x .. le .. b or x .. "\\ge 0"
  end
  if a and b then return x .. "\\le " .. a .. words(m.de and " oder " or " or ") .. x .. "\\ge " .. b end
  return a and x .. "\\le " .. a or b and x .. "\\ge " .. b or nil
end
local function under(T, v, e, m)              -- P_{p=0,5}(X>=59)
  if T.kind == "chi" or T.kind == "student" and v == T.v0 then return "P(" .. e .. ")" end
  return "P_{" .. sym(T) .. "=" .. ptext(v, m) .. "}(" .. e .. ")"
end
local function joined(parts)
  local out = {}
  for i, s in ipairs(parts) do
    if type(s) ~= "table" then s = { s } end
    out[i] = (i > 1 and rel(s[2]) or "") .. s[1]
  end
  return table.concat(out)
end
local function ev(d, name, text)
  d.var_name = name
  local E, err = V.event((text:gsub("\\bar X", "X")), d, "X")
  return assert(E, err)
end
-- Wahrscheinlichkeit des Ablehnungs- (oder Annahme-)bereichs mit Zwischenschritten
local function errorformula(T, d, v, m, keep, name)
  local out = { name }
  local c = condition(T, m, keep)
  out[#out + 1] = under(T, v, c or "\\emptyset", m)
  if c and T.kind ~= "student" and T.kind ~= "chi" then
    local disc = d.discrete
    local a, b = T.lo or -inf, T.hi or inf
    local R = {}
    if keep then R[1] = disc and { a == -inf and a or a + 1, b == inf and b or b - 1, true, true } or { a, b }
    else
      if T.lo then R[1] = { -inf, a, false, true } end
      if T.hi then R[#R + 1] = { b, inf, true, false } end
    end
    d.var_name = vname(T)
    if not disc then       -- mit den gerundeten kritischen Werten weiterschreiben
      for _, i in ipairs(R) do for j = 1, 2 do if abs(i[j]) ~= inf then i[j] = floor(i[j] * 1e4 + 0.5) / 1e4 end end end
    end
    if #R == 1 then
      for _, s in ipairs(U.chain(d, m, R[1])) do out[#out + 1] = s end
    else
      local S, cut = {}, false
      for i, r in ipairs(R) do
        local x, e = P1(i == 1 and d:cdf(r[2]) or (disc and d:sf(r[1] - 1) or d:sf(r[1])), m)
        S[i], cut = x, cut or e
      end
      out[#out + 1] = { table.concat(S, " + "), cut }
    end
  end
  out[#out + 1] = { P1(keep and T.beta or T.alpha, m) }
  if not keep and v ~= T.v0 then out[#out] = { P1(T.power(v), m) } end
  if T.kind == "normal" then out[#out][2] = true end
  return joined(out)
end
local function decision(T, m)
  if T.rejected == nil then return nil end
  if m.de then return T.rejected and "$H_0$ wird verworfen." or "$H_0$ wird nicht verworfen." end
  return T.rejected and "$H_0$ is rejected." or "$H_0$ is not rejected."
end
local function need(x, s) if x == nil then error(s, 0) end return x end
local needx = "ohne Beobachtung (observed, mean oder data) nicht zu berechnen"
local needp = "braucht p1 bzw. mu1"

local what = {}
function what.hypotheses(T, m) return hypotheses(T, m) end
function what.region(T, m) return regiontex(T, m) end
function what.acceptance(T, m) return regiontex(T, m, true) end
function what.critical(T, m)
  local a, b = T.lo and N(T.lo, m), T.hi and N(T.hi, m)
  return a and b and a .. (m.de and ";\\ " or ",\\ ") .. b or a or b or "\\emptyset", T.hi or T.lo
end
function what.alpha(T, m) return (P1(T.alpha, m)), T.alpha end
function what.beta(T, m) need(T.beta, "beta " .. needp) return (P1(T.beta, m)), T.beta end
function what.power(T, m) need(T.beta, "power " .. needp) return (P1(1 - T.beta, m)), 1 - T.beta end
what["p-value"] = function(T, m) need(T.pvalue, needx) return (P1(T.pvalue, m)), T.pvalue end
function what.statistic(T, m) need(T.x, needx) return N(T.x, m), T.x end
function what.df(T, m) need(T.df, "df gibt es beim t- und beim Chi-Quadrat-Test") return N(T.df, m), T.df end
function what.n(T, m) return N(T.n, m), T.n end
function what.decision(T, m) return words(need(decision(T, m), needx)), T.rejected and 1 or 0 end
function what.rule(T, m)
  local c = condition(T, m)
  if not c then return words(m.de and "$H_0$ wird nie verworfen." or "$H_0$ is never rejected.") end
  return words(m.de and "Verwirf $H_0$, wenn $" .. c .. "$." or "Reject $H_0$ if $" .. c .. "$.")
end

local function report(s) warn(tostring(s)) end
function F.testtext(q)
  local ok, s, x = pcall(function()
    local t, m = split(q)
    local T = maketest(gather(q, t, m))
    local w = trim(strip(q.expr))
    local f = what[w]
    if not f then error("\\stochTestText: '" .. w .. "' unbekannt (hypotheses, region, acceptance, critical, alpha, beta, power, "
      .. "p-value, statistic, df, n, decision, rule)", 0) end
    return f(T, m)
  end)
  if not ok then report(s) return q.raw and "0" or "\\text{??}" end
  if q.raw then
    if not x then warn("'" .. q.expr .. "' ist keine Zahl") return "0" end
    return fmt(x, 12)
  end
  return s
end

-- Rechnungen
local formula = {}
function formula.alpha(T, m) return errorformula(T, T.null, T.v0, m, false, "\\alpha") end
function formula.beta(T, m) need(T.beta, "beta " .. needp) return errorformula(T, T.alt, T.v1, m, true, "\\beta") end
function formula.power(T, m) need(T.beta, "power " .. needp) return errorformula(T, T.alt, T.v1, m, false, "1-\\beta") end
formula["p-value"] = function(T, m)
  need(T.pvalue, needx)
  local x, k, d = vname(T), N(T.x, m), T.null
  local l, u = d:cdf(T.x), d.discrete and d:sf(T.x - 1) or d:sf(T.x)
  local up = T.side == "right" or T.side == "two" and u <= l
  local e = under(T, T.v0, x .. (up and "\\ge " or "\\le ") .. k, m)
  local v, cut = P1(T.pvalue, m)
  local out = { "p" .. words(m.de and "-Wert" or "-value"), (T.side == "two" and "2\\cdot " or "") .. e }
  if T.side == "two" then out[3] = { "2\\cdot " .. (P1(up and u or l, m)), true } end
  out[#out + 1] = { v, cut or T.side == "two" }
  local a = (P1(T.level, m))
  return joined(out) .. (T.rejected and T.pvalue <= T.level * (1 + 1e-9) and "\\le " or ">") .. a
end
-- kritischer Wert: die beiden Nachbarn vergleichen
function formula.critical(T, m)
  local two = T.side == "two"
  local a = two and T.level / 2 or T.level
  local as = (P1(a, m))
  local d, x, R = T.null, vname(T), {}
  if T.kind == "binomial" and T.border then
    local mu, sg, z = N(d.mean, m), N(sqrt(d.var), m), N(T.z, m, 3)
    local h = T.o.correction and "0.5" or nil
    h = h and N(0.5, m)
    if T.border.lo then R[1] = "\\mu - " .. z .. "\\,\\sigma" .. (h and " - " .. h or "") .. rel(true) .. mu .. " - " .. z .. "\\cdot " .. sg .. (h and " - " .. h or "") .. rel(true) .. N(T.border.lo, m, 2) end
    if T.border.hi then R[#R + 1] = "\\mu + " .. z .. "\\,\\sigma" .. (h and " + " .. h or "") .. rel(true) .. mu .. " + " .. z .. "\\cdot " .. sg .. (h and " + " .. h or "") .. rel(true) .. N(T.border.hi, m, 2) end
    return table.concat(R, ",\\quad ")
  elseif T.kind == "binomial" then
    local function P0(e, v) local s, c = P1(v, m) return under(T, T.v0, x .. e, m) .. rel(c) .. s end
    if type(T.o.critical) == "nil" then
      if T.side ~= "right" then
        local c = T.lo or -1
        R[1] = (T.lo and P0("\\le " .. c, d:cdf(c)) .. "\\le " .. as .. ",\\quad " or "") .. P0("\\le " .. c + 1, d:cdf(c + 1)) .. ">" .. as
      end
      if T.side ~= "left" then
        local c = T.hi or T.n + 1
        R[#R + 1] = P0("\\ge " .. c - 1, d:sf(c - 2)) .. ">" .. as .. (T.hi and ",\\quad " .. P0("\\ge " .. c, d:sf(c - 1)) .. "\\le " .. as or "")
      end
      if #R == 1 then return R[1] end
      return "\\begin{aligned}&" .. R[1] .. "\\\\&" .. R[2] .. "\\end{aligned}"
    end
    return "K = " .. regiontex(T, m)
  elseif T.kind == "normal" then
    local z = N(V.new("normal", "mu=0,sigma=1"):quantile(1 - a), m, 3)
    local s = N(T.sigma, m, 6)
    local r = "\\cdot \\frac{" .. s .. "}{\\sqrt{" .. N(T.n, m) .. "}}"
    if T.lo then R[1] = ptext(T.v0, m) .. " - " .. z .. r .. rel(true) .. N(T.lo, m) end
    if T.hi then R[#R + 1] = ptext(T.v0, m) .. " + " .. z .. r .. rel(true) .. N(T.hi, m) end
    return table.concat(R, ",\\quad ")
  end
  local nm = T.kind == "student" and "t" or "\\chi^2"
  return nm .. "_{" .. N(T.df, m) .. (m.de and ";\\," or ",\\,") .. N(1 - a, m) .. "}" .. rel(true) .. N(T.hi or -T.lo, m)
end
function formula.statistic(T, m)
  need(T.x, needx)
  if T.kind == "student" then
    return joined { "t", "\\frac{\\bar x - \\mu_0}{s/\\sqrt{n}}", { "\\frac{" .. N(T.mean, m) .. " - " .. U.neg(ptext(T.v0, m)) .. "}{" .. N(T.sd, m) .. "/\\sqrt{" .. N(T.n, m) .. "}}", true }, { N(T.x, m), true } }
  elseif T.kind == "chi" then
    local S, cut = {}, false
    local function add(o, e) local s, c = amount(e, m, 2) cut = cut or c S[#S + 1] = "\\frac{(" .. N(o, m) .. "-" .. s .. ")^2}{" .. s .. "}" end
    for i, r in ipairs(T.counts) do if T.table then for j, o in ipairs(r) do add(o, T.expected[i][j]) end else add(r, T.expected[i]) end end
    local lim = tonumber(m.terms) or 6
    if #S > lim then S = { S[1], S[2], "\\dots", S[#S] } end
    return joined { "\\chi^2", { table.concat(S, " + "), cut }, { select(1, amount(T.x, m)), true } }
  end
  return joined { vname(T):lower(), N(T.x, m) }
end
function F.testformula(q)
  local ok, s = pcall(function()
    local t, m = split(q)
    local T = maketest(gather(q, t, m))
    local w = trim(strip(q.expr))
    if not formula[w] then error("\\stochTestFormula: '" .. w .. "' unbekannt (alpha, beta, power, critical, p-value, statistic)", 0) end
    return formula[w](T, m)
  end)
  if not ok then report(s) return "\\text{??}" end
  return s
end

------------------------------------------------------------------------
-- 3. Intervalle im Text
------------------------------------------------------------------------
local function readinterval(t, m, method, k)
  sample(t)
  local o = { method = method or t.method, level = value(m.level, "level"), z = value(m.z, "z") }
  for _, x in ipairs { "n", "mean", "sigma", "sd" } do o[x] = value(t[x], x) end
  o.k, o.h = k or value(m.k, "k"), value(m.h, "h")
  if not (o.k or o.h or o.mean) then
    if not m.p then error("Prognoseintervall: n und p, Konfidenzintervall: n mit k, h oder mean", 0) end
    local x, v = value(m.p, "p")
    o.p = Q.exact(v) and tostring(v) or string.format("%.15g", x)
    local r = I.prognosis(o)
    r.p = x
    return r
  end
  return I.confidence(o)
end
local function zt(r, m) return N(r.z, m, r.kind == "mean" and r.method == "student" and 3 or 2) end
function F.interval(q)
  local ok, s, x = pcall(function()
    local t, m = split(q)
    local r = readinterval(t, m)
    local w = trim(strip(q.expr or ""))
    if w == "" then w = "interval" end
    local prog = r.kind == "prognosis"
    local relative = prog and bool(m.relative, false)
    local s = relative and 1 / r.n or 1
    local lo, hi = r.lo * s, r.hi * s
    local dg = m.digits or prog and not relative and 2 or 4
    if w == "interval" then
      if prog and r.method == "exact" and not relative then return "\\{" .. (m.de and seq(r.a, r.b) or seq(r.a, r.b):gsub(";", ",")) .. "\\}" end
      return interval(lo, hi, m, dg)
    elseif w == "lower" then return N(lo, m, dg), lo
    elseif w == "upper" then return N(hi, m, dg), hi
    elseif w == "length" then return N(hi - lo, m, dg), hi - lo
    elseif w == "center" then return N(prog and r.mu * s or r.center, m, dg), prog and r.mu * s or r.center
    elseif w == "integers" and prog then
      return r.b < r.a and "\\emptyset" or "\\{" .. (m.de and seq(r.a, r.b) or seq(r.a, r.b):gsub(";", ",")) .. "\\}"
    elseif w == "probability" and prog then return (P1(r.prob, m)), r.prob
    elseif w == "formula" then
      local z = zt(r, m)
      if prog then
        if r.method == "exact" then
          return "P(" .. fmt(r.a, 0) .. "\\le X\\le " .. fmt(r.b, 0) .. ")" .. rel(select(2, P1(r.prob, m))) .. (P1(r.prob, m)) .. "\\ge " .. (P1(r.level, m))
        elseif relative then
          return joined { "p \\pm " .. z .. "\\cdot\\sqrt{\\frac{p(1-p)}{n}}",
            { N(r.p, m, 6) .. " \\pm " .. z .. "\\cdot\\sqrt{\\frac{" .. N(r.p, m, 6) .. "\\cdot " .. N(1 - r.p, m, 6) .. "}{" .. N(r.n, m) .. "}}" },
            { N(r.p, m, 6) .. " \\pm " .. N((hi - lo) / 2, m, dg), true } }
        end
        local sg, cut = amount(r.sigma, m, dg)
        return joined { "\\mu \\pm " .. z .. "\\,\\sigma", { N(r.mu, m, dg) .. " \\pm " .. z .. "\\cdot " .. sg, cut }, { N(r.mu, m, dg) .. " \\pm " .. N((hi - lo) / 2, m, dg), true } }
      elseif r.kind == "mean" then
        local c = r.method == "student" and "t" or "z"
        return joined { "\\bar x \\pm " .. c .. "\\cdot\\frac{" .. (r.method == "student" and "s" or "\\sigma") .. "}{\\sqrt{n}}",
          { N(r.center, m) .. " \\pm " .. z .. "\\cdot\\frac{" .. N(r.s, m) .. "}{\\sqrt{" .. N(r.n, m) .. "}}", true }, { N(r.center, m) .. " \\pm " .. N((hi - lo) / 2, m, dg), true } }
      end
      local h, hc = amount(r.center, m, dg)
      local I0 = interval(lo, hi, m, dg)
      if r.method == "wald" then
        return joined { "h \\pm " .. z .. "\\cdot\\sqrt{\\frac{h(1-h)}{n}}",
          { h .. " \\pm " .. z .. "\\cdot\\sqrt{\\frac{" .. h .. "\\cdot " .. N(1 - r.center, m, dg) .. "}{" .. N(r.n, m) .. "}}", hc }, { h .. " \\pm " .. N((hi - lo) / 2, m, dg), true } }
      elseif r.method == "wilson" then
        return "|" .. h .. "-p| \\le " .. z .. "\\cdot\\sqrt{\\frac{p(1-p)}{" .. N(r.n, m) .. "}} \\iff p\\in " .. I0
      end
      local a = (P1((1 - r.level) / 2, m))
      local T = {}
      if r.k > 0 then T[1] = "P_{p=" .. N(lo, m, dg) .. "}(X\\ge " .. fmt(r.k, 0) .. ")\\approx " .. a end
      if r.k < r.n then T[#T + 1] = "P_{p=" .. N(hi, m, dg) .. "}(X\\le " .. fmt(r.k, 0) .. ")\\approx " .. a end
      return table.concat(T, ",\\quad ")
    end
    error("\\stochInterval: '" .. w .. "' unbekannt (interval, lower, upper, length, center, integers, probability, formula)", 0)
  end)
  if not ok then report(s) return q.raw and "0" or "\\text{??}" end
  if q.raw then
    if not x then warn("'" .. q.expr .. "' ist keine Zahl") return "0" end
    return fmt(x, 12)
  end
  return s
end
function F.samplesize(q)
  local ok, s = pcall(function()
    local t, m = split(q)
    local form = trim(strip(q.expr or "")) == "formula"
    if m.length then
      local r = I.lengthsize { length = value(m.length, "length"), level = value(m.level, "level"), z = value(m.z, "z"),
        p = value(m.p, "p"), sigma = value(t.sigma, "sigma") }
      if not form then return fmt(r.n, 0), r.n end
      local z = N(r.z, m, 2)
      local l = N(r.length, m, 8)
      if t.sigma then return "n \\ge \\left(\\frac{2\\cdot " .. z .. "\\cdot " .. N(r.s, m) .. "}{" .. l .. "}\\right)^2\\approx " .. N(r.exact, m, 2) .. words(m.de and ", also " or ", hence ") .. "n=" .. N(r.n, m) end
      return "n \\ge \\left(\\frac{2\\cdot " .. z .. "}{" .. l .. "}\\right)^2\\cdot " .. N(r.p, m, 6) .. "\\cdot " .. N(1 - r.p, m, 6) .. "\\approx " .. N(r.exact, m, 2) .. words(m.de and ", also " or ", hence ") .. "n=" .. N(r.n, m)
    end
    t = gather(q, t, m)
    local o = { side = t.side, alpha = value(t.alpha, "alpha") or 0.05, beta = value(t.beta, "beta") }
    for _, k in ipairs { "p0", "p1", "mu0", "mu1" } do local x, v = value(t[k], k) if x then o[k] = Q.exact(v) and tostring(v) or string.format("%.15g", x) end end
    o.sigma = value(t.sigma, "sigma")
    local r = I.testsize(o)
    if not form then return fmt(r.n, 0), r.n end
    if r.test then
      local T = r.test
      return "n=" .. fmt(r.n, 0) .. "\\colon\\ K=" .. regiontex(T, m) .. ",\\quad \\alpha\\approx " .. (P1(T.alpha, m)) .. ",\\quad \\beta\\approx " .. (P1(T.beta, m))
    end
    return "n \\ge \\left(\\frac{(" .. N(r.za, m, 3) .. "+" .. N(r.zb, m, 3) .. ")\\cdot " .. N(o.sigma, m) .. "}{" .. ptext(I.value(o.mu1), m) .. "-" .. U.neg(ptext(I.value(o.mu0), m)) .. "}\\right)^2\\approx " .. N(r.exact, m, 2) .. words(m.de and ", also " or ", hence ") .. "n=" .. N(r.n, m)
  end)
  if not ok then report(s) return "\\text{??}" end
  return s
end

------------------------------------------------------------------------
-- 4. Diagramme
------------------------------------------------------------------------
local function axis(o, opt, A, m)
  if m.rest ~= "" then opt[#opt + 1] = m.rest end
  o:emit("\\begin{axis}[" .. table.concat(opt, ", ") .. "]")
  for _, s in ipairs(A) do o:emit(s) end
  o:emit("\\end{axis}")
end
local function ticks(opt, m, key, a, b, n, percent)
  local rest = K.parse(m.rest).map
  if rest[key .. "tick"] then return end
  local s = U.nice(b - a, n)
  local X, T = {}, {}
  for i = ceil(a / s - 1e-9), floor(b / s + 1e-9) do
    X[#X + 1] = num(i * s)
    T[#T + 1] = "{$" .. (percent and (decimal(i * s * 100, 4, m.de)) .. "\\stochpercent " or (decimal(i * s, 6, m.de))) .. "$}"
  end
  opt[#opt + 1] = key .. "tick={" .. table.concat(X, ",") .. "}"
  if not rest[key .. "ticklabels"] then opt[#opt + 1] = key .. "ticklabels={" .. table.concat(T, ",") .. "}" end
end
local function plotter(m)
  local A = {}
  local leg = m.legend
  local on = leg == nil or leg == true or leg ~= "false"
  local texts = type(leg) == "string" and leg ~= "true" and leg ~= "false" and list(leg) or {}
  local k = 0
  local function add(opt, body, text)
    local t
    if text and on then k = k + 1 t = texts[k] and strip(texts[k]) or text end
    A[#A + 1] = "\\addplot[" .. opt .. (t and "" or ", forget plot") .. "] " .. body .. ";"
    if t then A[#A + 1] = "\\addlegendentry{" .. t .. "}" end
  end
  return A, add
end
local function color(m, i) return m.fills[i] or hue(i) end
local function percent(m) return m.format == "percent" end
F.tools = { axis = axis, ticks = ticks, plotter = plotter, color = color, percent = percent, level = level, ptext = ptext, value = value, joined = joined, decision = decision, words = words }

function F.draw_test(q, t, m, o) F.testplot(maketest(gather(q, t, m)), m, o) end
-- Verteilung der Pruefgroesse mit Ablehnungsbereich; T.symbol und T.legend fuer andere Tests (Bibliothek compare)
function F.testplot(T, m, o)
  local d, e = T.null, T.alt
  local disc = d.discrete
  local step = 1                         -- Abstand der Werte, bei Rangsummen auch 1/2
  if d.points then for i = 2, #d.points do step = min(step, d.points[i] - d.points[i - 1]) end end
  -- gezeigter Bereich
  local a, b = d:range()
  if e then local u, v = e:range() a, b = min(a, u), max(b, v) end
  if T.x then a, b = min(a, T.x), max(b, T.x) end
  if T.lo then a = min(a, T.lo) end
  if T.hi then b = max(b, T.hi) end
  if type(m.range) == "string" then
    local u, v = strip(m.range):match("^%s*(.-)%s*%.%.%s*(.-)%s*$")
    a, b = value(u, "range") or a, value(v, "range") or b
  else
    -- Platz fuer die Beschriftung des Ablehnungsbereichs
    if bool(m.decision, true) then
      for _ = 1, 3 do
        local w = b - a
        if T.lo and T.lo - a < 0.2 * w and T.kind ~= "chi" and d.lo ~= 0 then a = T.lo - 0.24 * w end
        if T.hi and b - T.hi < 0.2 * w then b = T.hi + 0.24 * w end
      end
    end
    if disc then a, b = floor(a), ceil(b) end
  end
  if T.kind == "chi" or d.lo == 0 and not disc then a = 0 end
  local xmin, xmax = disc and a - 0.75 or a, disc and b + 0.75 or b
  local A, add = plotter(m)
  local c0, c1 = color(m, 1), color(m, 2)
  local top = 0
  local s = (T.kind == "chi" or T.legend) and "" or sym(T)
  local n0 = T.legend or T.kind == "chi" and "$\\chi^2_{" .. fmt(T.df, 0) .. "}$" or T.kind == "student" and "$t_{" .. N(T.df, m) .. "}$" or "$H_0\\colon " .. s .. "=" .. ptext(T.v0, m) .. "$"
  local n1 = e and "$H_1\\colon " .. s .. "=" .. ptext(T.v1, m) .. "$"
  local va, ca = P1(T.alpha, m)
  local na = "$\\alpha" .. rel(ca) .. va .. "$"
  local vb, cb if e then vb, cb = P1(T.beta, m) end
  local nb = e and "$\\beta" .. rel(cb) .. vb .. "$"
  if disc then
    local bw = value(m["bar width"], "bar width") or step
    local function split2(f)
      local R, S = {}, {}
      for _, k in ipairs(U.support(f, max(f.lo, a), min(f.hi, b))) do
        local y = f:f(k)
        top = max(top, y)
        if T.rejects(k) then R[#R + 1] = { k, y } else S[#S + 1] = { k, y } end
      end
      return R, S
    end
    local R0, S0 = split2(d)
    local R1, S1
    if e then R1, S1 = split2(e) end
    local function bars(st, c, X, text)
      if #X == 0 then if text then add("draw=none, area legend, " .. st .. ", fill=" .. c, "coordinates {(" .. num(xmin) .. ",-1)}", text) end return end
      add(st .. ", ybar, bar shift=0pt, bar width=" .. fmt(bw, 4) .. ", fill=" .. c .. ", area legend", "coordinates {" .. U.coords(X) .. "}", text)
    end
    bars("stoch null", c0, S0, n0)
    if e then bars("stoch alternative", c1, R1, n1) bars("stoch beta", c1, S1, nb) end
    bars("stoch alpha", c0, R0, na)
    if e then     -- Umriss von H0 ueber der Flaeche beta sichtbar halten
      local X = {}
      for _, p in ipairs(S0) do X[#X + 1] = p end
      if #X > 0 then add("stoch outline, ybar, bar shift=0pt, bar width=" .. fmt(bw, 4) .. ", draw=" .. c0, "coordinates {" .. U.coords(X) .. "}") end
    end
  else
    local function curve(f, u, v)
      local X = {}
      for _, p in ipairs(G.sample(function(x) return f:f(x) end, u, v, { n = 200, poles = false })) do if p then X[#X + 1] = p end end
      return X
    end
    local C0, C1 = curve(d, xmin, xmax), e and curve(e, xmin, xmax)
    local H = {}
    for _, C in ipairs { C0, C1 or {} } do for _, p in ipairs(C) do H[#H + 1] = p[2] end end
    table.sort(H)
    top = H[#H]
    if (T.kind == "chi" or d.lo == 0) and (T.df or 3) < 3 then top = min(top, 2 * H[floor(#H * 0.9)]) end
    local function area(st, c, f, u, v, text)
      u, v = max(u, xmin), min(v, xmax)
      if v <= u then return end
      local X = { { u, 0 } }
      for _, p in ipairs(curve(f, u, v)) do X[#X + 1] = { p[1], min(p[2], 3 * top) } end
      X[#X + 1] = { v, 0 }
      add(st .. ", draw=none, fill=" .. c .. ", area legend", "coordinates {" .. U.coords(X) .. "} \\closedcycle", text)
    end
    if e then area("stoch beta", c1, e, T.lo or -inf, T.hi or inf, nb) end
    if T.lo then area("stoch alpha", c0, d, -inf, T.lo, na) na = nil end
    if T.hi then area("stoch alpha", c0, d, T.hi, inf, na) end
    for _, p in ipairs(C0) do p[2] = min(p[2], 3 * top) end
    add("stoch curve, draw=" .. c0, "coordinates {" .. U.coords(C0) .. "}", n0)
    if e then add("stoch curve, draw=" .. c1, "coordinates {" .. U.coords(C1) .. "}", n1) end
  end
  if top <= 0 then top = 1 end
  -- kritische Werte und Entscheidung
  local h = disc and step / 2 or 0
  local cuts = {}
  if T.lo then cuts[1] = T.lo + h end
  if T.hi then cuts[#cuts + 1] = T.hi - h end
  for _, x in ipairs(cuts) do
    A[#A + 1] = "\\draw[stoch critical line] (axis cs:" .. num(x) .. ",0) -- (axis cs:" .. num(x) .. "," .. num(top * 1.22) .. ");"
  end
  if bool(m.decision, true) and #cuts > 0 then
    local keep = m.de and "$H_0$ beibehalten" or "keep $H_0$"
    local rej = m.de and "$H_0$ verwerfen" or "reject $H_0$"
    local y = num(top * 1.16)
    local function put(st, x, s) A[#A + 1] = "\\node[stoch decision, " .. st .. "] at (axis cs:" .. num(x) .. "," .. y .. ") {" .. s .. "};" end
    -- schmaler Bereich am Rand: Beschriftung zweizeilig, damit sie nicht in die Legende ragt
    local function side(st, x, w)
      if w >= 0.36 * (xmax - xmin) then return put("anchor=" .. st, x, rej) end
      A[#A + 1] = "\\node[stoch decision, align=center, inner xsep=2pt, anchor=north " .. st .. "] at (axis cs:" .. num(x) .. "," .. num(top * 1.22) .. ") {" .. (rej:gsub(" ", "\\\\", 1)) .. "};"
    end
    if T.lo then side("east", T.lo + h, T.lo + h - xmin) end
    if T.hi then side("west", T.hi - h, xmax - T.hi + h) end
    if T.lo and T.hi then put("anchor=center", (T.lo + T.hi) / 2, keep)
    elseif T.hi then put("anchor=east", T.hi - h, keep) else put("anchor=west", T.lo + h, keep) end
  end
  if T.x then
    A[#A + 1] = "\\draw[stoch observed line] (axis cs:" .. num(T.x) .. "," .. num(top * 0.94) .. ") -- (axis cs:" .. num(T.x) .. ",0);"
    A[#A + 1] = "\\node[stoch observed] at (axis cs:" .. num(T.x) .. "," .. num(top * 0.94) .. ") {$" .. N(T.x, m, m.digits or 3) .. "$};"
  end
  local ymax = top * (#cuts > 0 and 1.25 or 1.08)
  local opt = { "stoch axis", "xmin=" .. num(xmin), "xmax=" .. num(xmax), "ymin=0", "ymax=" .. num(ymax) }
  if disc and b - a <= 16 then
    ticks(opt, m, "x", a, b, b - a)
  else ticks(opt, m, "x", xmin, xmax, 8) end
  ticks(opt, m, "y", 0, top, 5, percent(m) and disc)
  local xl = T.symbol or disc and "k" or T.kind == "normal" and "\\bar x" or T.kind == "student" and "t" or "\\chi^2"
  opt[#opt + 1] = "xlabel={$" .. xl .. "$}, ylabel={$" .. (disc and (T.symbol and "P(" .. (T.variable or T.symbol:upper()) .. "=" .. T.symbol .. ")" or "P(X=k)") or T.kind == "normal" and "f(\\bar x)" or "f(" .. xl .. ")") .. "$}"
  axis(o, opt, A, m)
end

-- Guetefunktion, Fehler 2. Art oder Operationscharakteristik
function F.draw_power(q, t, m, o)
  t = gather(q, t, m)
  local ns = type(t.n) == "string" and list(t.n) or { t.n }
  local show = list(m.show)[1] or "power"
  if show ~= "power" and show ~= "operating" and show ~= "error" then error("show=" .. show .. " unbekannt (power, operating, error)", 0) end
  local Ts = {}
  for i, n in ipairs(ns) do
    local c = K.parse("").map
    for k, v in pairs(t) do c[k] = v end
    c.n = n
    Ts[i] = maketest(c)
    if not Ts[i].power then error("eine Guetefunktion gibt es beim Binomialtest, beim Gauss-Test und beim t-Test", 0) end
  end
  local T1 = Ts[1]
  local a, b
  if T1.kind == "binomial" then a, b = 0, 1
  else
    local w = 0
    for _, T in ipairs(Ts) do w = max(w, T.se) end
    a, b = T1.v0 - 4.5 * w, T1.v0 + 4.5 * w
    if T1.side == "right" then a = T1.v0 - 2 * w elseif T1.side == "left" then b = T1.v0 + 2 * w end
  end
  if type(m.range) == "string" then
    local u, v = strip(m.range):match("^%s*(.-)%s*%.%.%s*(.-)%s*$")
    a, b = value(u, "range") or a, value(v, "range") or b
  end
  if m.legend == nil then m.legend = #Ts > 1 and "true" or "false" end
  local A, add = plotter(m)
  local function val(T, v)
    local r = T.power(v)
    if show == "power" then return r end
    if show == "operating" then return 1 - r end
    -- Fehlerwahrscheinlichkeit: 1. Art, solange H0 stimmt, sonst 2. Art
    local h0 = T.side == "right" and v <= T.v0 or T.side == "left" and v >= T.v0 or T.side == "two" and v == T.v0
    if h0 then return r end
    return 1 - r
  end
  for i, T in ipairs(Ts) do
    local X = {}
    local cutsat = show == "error" and T.v0 > a and T.v0 < b and T.side ~= "two" and { a, T.v0, b } or { a, b }
    for k = 2, #cutsat do
      if k > 2 then X[#X + 1] = false end
      local u, v = cutsat[k - 1], cutsat[k]
      for j = 0, 120 do
        local x = u + (v - u) * j / 120
        local y
        if show == "error" and #cutsat > 2 then
          local first = (k == 2) == (T.side == "right")
          y = T.power(x)
          if not first then y = 1 - y end
        elseif show == "error" then y = 1 - T.power(x)
        else y = val(T, x) end
        X[#X + 1] = { x, y }
      end
    end
    add("stoch curve, unbounded coords=jump, draw=" .. color(m, i), "coordinates {" .. U.coords(X) .. "}", "$n=" .. N(T.n, m) .. "$")
  end
  if show ~= "operating" then
    A[#A + 1] = "\\draw[stoch level line] (axis cs:" .. num(a) .. "," .. num(T1.level) .. ") -- (axis cs:" .. num(b) .. "," .. num(T1.level) .. ");"
  end
  A[#A + 1] = "\\draw[stoch critical line] (axis cs:" .. num(T1.v0) .. ",0) -- (axis cs:" .. num(T1.v0) .. ",1.04);"
  A[#A + 1] = "\\node[stoch line label] at (axis cs:" .. num(T1.v0) .. ",1.04) {$" .. sym(T1) .. "_0$};"
  local marks = values(m.mark)
  if #marks == 0 and T1.v1 then marks = { T1.v1 } end
  for _, x in ipairs(marks) do
    for i, T in ipairs(Ts) do
      local y = val(T, x)
      A[#A + 1] = "\\draw[stoch guide] (axis cs:" .. num(x) .. ",0) |- (axis cs:" .. num(a) .. "," .. num(y) .. ");"
      A[#A + 1] = "\\fill[" .. color(m, i) .. "] (axis cs:" .. num(x) .. "," .. num(y) .. ") circle[radius=1.6pt] node[stoch value, anchor=" .. (y > 0.9 and "north west" or x > (a + b) / 2 and "west" or "south east") .. "] {$" .. (P1(y, m)) .. "$};"
    end
  end
  local opt = { "stoch axis", "xmin=" .. num(a), "xmax=" .. num(b + 0.06 * (b - a)), "ymin=0", "ymax=1.15" }
  ticks(opt, m, "x", a, b, 10)
  ticks(opt, m, "y", 0, 1, 5, percent(m))
  local yl = show == "power" and words(m.de and "Güte" or "power") or show == "operating" and words(m.de and "OC" or "OC") or words(m.de and "Fehler" or "error")
  opt[#opt + 1] = "xlabel={$" .. sym(T1) .. "$}, ylabel={$" .. yl .. "(" .. sym(T1) .. ")$}"
  axis(o, opt, A, m)
end

-- Konfidenzintervalle als Balken: mehrere Verfahren oder mehrere Stichproben
function F.draw_confidence(q, t, m, o)
  local B = {}
  local ks = type(m.k) == "string" and list(m.k) or {}
  local ms = type(t.method) == "string" and list(t.method) or {}
  local de = m.de
  local mname = { wilson = "Wilson", wald = "Wald", exact = de and "exakt" or "exact" }
  local truth = m.p and value(m.p, "p") or t.mu0 and value(t.mu0, "mu0")
  local p0 = m.p
  m.p = nil
  if #ks > 1 then
    for i, k in ipairs(ks) do B[i] = { r = readinterval(t, m, ms[1], value(k, "k")), t = "$k=" .. N(value(k, "k"), m) .. "$" } end
  elseif #ms > 1 then
    for i, x in ipairs(ms) do B[i] = { r = readinterval(t, m, x), t = mname[x] or x } end
  elseif type(m.level) == "string" and #list(m.level) > 1 then
    local all = m.level
    for i, l in ipairs(list(all)) do m.level = l B[i] = { r = readinterval(t, m), t = "$" .. level(value(l, "level"), m) .. "$" } end
  else
    B[1] = { r = readinterval(t, m), t = "" }
    B[1].t = "$" .. level(B[1].r.level, m) .. "$"
  end
  m.p = p0
  local names = type(m.names) == "string" and list(m.names) or {}
  local a, b = inf, -inf
  for _, x in ipairs(B) do a, b = min(a, x.r.lo), max(b, x.r.hi) end
  if truth then a, b = min(a, truth), max(b, truth) end
  local w = b - a
  a, b = a - 0.12 * w, b + 0.12 * w
  local prop = B[1].r.kind == "proportion"
  if type(m.range) == "string" then
    local u, v = strip(m.range):match("^%s*(.-)%s*%.%.%s*(.-)%s*$")
    a, b = value(u, "range") or a, value(v, "range") or b
  end
  local A = {}
  local n = #B
  if truth then
    A[#A + 1] = "\\draw[stoch true line] (axis cs:" .. num(truth) .. ",0.4) -- (axis cs:" .. num(truth) .. "," .. n + 0.6 .. ") node[stoch line label] {$" .. (prop and "p" or "\\mu") .. "=" .. ptext(truth, m) .. "$};"
  end
  local labels = bool(m.labels, n <= 8)
  local yt, yl = {}, {}
  for i, x in ipairs(B) do
    local y, r = n + 1 - i, x.r
    local miss = truth and (truth < r.lo or truth > r.hi)
    local c = miss and color(m, 2) or color(m, 1)
    A[#A + 1] = "\\draw[stoch interval, draw=" .. c .. "] (axis cs:" .. num(r.lo) .. "," .. y .. ") -- (axis cs:" .. num(r.hi) .. "," .. y .. ");"
    A[#A + 1] = "\\fill[" .. c .. "] (axis cs:" .. num(r.center) .. "," .. y .. ") circle[radius=1.8pt];"
    if labels then
      A[#A + 1] = "\\node[stoch bound, anchor=south west] at (axis cs:" .. num(r.lo) .. "," .. y .. ") {$" .. N(r.lo, m, m.digits or prop and 3 or 2) .. "$};"
      A[#A + 1] = "\\node[stoch bound, anchor=south east] at (axis cs:" .. num(r.hi) .. "," .. y .. ") {$" .. N(r.hi, m, m.digits or prop and 3 or 2) .. "$};"
    end
    yt[i], yl[i] = y, "{" .. (names[i] and strip(names[i]) or x.t) .. "}"
  end
  local opt = { "stoch axis", "axis y line=left", "y axis line style={draw=none}", "tick style={draw=black!60}", "ytick style={draw=none}",
    "height=" .. fmt(2.1 + 0.62 * n, 2) .. "cm", "xmin=" .. num(a), "xmax=" .. num(b), "ymin=0.4", "ymax=" .. n + (truth and 1.15 or 0.8),
    "ytick={" .. table.concat(yt, ",") .. "}", "yticklabels={" .. table.concat(yl, ",") .. "}" }
  ticks(opt, m, "x", a, b, 8)
  opt[#opt + 1] = "xlabel={$" .. (prop and "p" or "\\mu") .. "$}"
  axis(o, opt, A, m)
end

-- Prognoseintervall: Verteilung mit markiertem Bereich
function F.draw_prognosis(q, t, m, o)
  t.k, m.k, m.h, t.mean, t.data = nil, nil, nil, nil, nil
  local r = readinterval(t, m)
  local d = r.dist
  local a, b = d:range()
  a, b = max(0, min(a, r.a - 2)), min(r.n, max(b, r.b + 2))
  local S, R, top = {}, {}, 0
  for k = a, b do
    local y = d:f(k)
    top = max(top, y)
    local X = k >= r.a and k <= r.b and R or S
    X[#X + 1] = { k, y }
  end
  local A, add = plotter(m)
  local v, cut = P1(r.prob, m)
  add("stoch bar, ybar, bar shift=0pt, bar width=1, area legend, fill=" .. color(m, 1), "coordinates {" .. U.coords(R) .. "}",
    "$P(" .. fmt(r.a, 0) .. "\\le X\\le " .. fmt(r.b, 0) .. ")" .. rel(cut) .. v .. "$")
  if #S > 0 then add("stoch outside, ybar, bar shift=0pt, bar width=1, area legend, fill=" .. color(m, 2), "coordinates {" .. U.coords(S) .. "}") end
  local mu = num(r.mu)
  A[#A + 1] = "\\draw[stoch mean line] (axis cs:" .. mu .. ",0) -- (axis cs:" .. mu .. "," .. num(top * 1.1) .. ") node[stoch line label] {$\\mu$};"
  if r.method == "sigma" then
    local z = N(r.z, m, 2)
    if z == "1" then z = "" end
    for _, e in ipairs { { r.lo, "-" }, { r.hi, "+" } } do
      A[#A + 1] = "\\draw[stoch sigma line] (axis cs:" .. num(e[1]) .. ",0) -- (axis cs:" .. num(e[1]) .. "," .. num(top * 1.1) .. ") node[stoch line label] {$\\mu" .. e[2] .. z .. "\\sigma$};"
    end
  end
  local s = bool(m.relative, false)
  local opt = { "stoch axis", "xmin=" .. num(a - 0.75), "xmax=" .. num(b + 0.75), "ymin=0", "ymax=" .. num(top * 1.2) }
  if s and not K.parse(m.rest).map.xtick then
    local st = U.nice((b - a) / r.n, 8)
    local X, T = {}, {}
    for i = ceil(a / r.n / st), floor(b / r.n / st) do X[#X + 1] = num(i * st * r.n) T[#T + 1] = "{$" .. (decimal(i * st, 6, m.de)) .. "$}" end
    opt[#opt + 1] = "xtick={" .. table.concat(X, ",") .. "}, xticklabels={" .. table.concat(T, ",") .. "}"
  else ticks(opt, m, "x", a, b, b - a <= 16 and b - a or 8) end
  ticks(opt, m, "y", 0, top, 5, percent(m))
  opt[#opt + 1] = s and "xlabel={$h$}, ylabel={$P(X=h\\cdot n)$}" or "xlabel={$k$}, ylabel={$P(X=k)$}"
  axis(o, opt, A, m)
end

-- Trichter: Prognoseintervalle der relativen Haeufigkeit ueber n
function F.draw_funnel(q, t, m, o)
  local p = value(m.p, "p") or error("p fehlt", 0)
  local a, b = 10, 1000
  if type(m.range) == "string" then
    local u, v = strip(m.range):match("^%s*(.-)%s*%.%.%s*(.-)%s*$")
    a, b = value(u, "range") or a, value(v, "range") or b
  end
  a = max(1, a)
  local A, add = plotter(m)
  local lv = type(m.level) == "string" and list(m.level) or { "0.95" }
  local E = {}
  for i, l in ipairs(lv) do local x = value(l, "level") E[i] = { level = x, z = I.z(x) } end
  if m.z then local z = value(m.z, "z") E = { { z = z, level = 1 - 2 * V.new("normal", "mu=0,sigma=1"):sf(z) } } end
  table.sort(E, function(x, y) return x.z > y.z end)
  local s, lo, hi = sqrt(p * (1 - p)), 1, 0
  for i, e in ipairs(E) do
    local X, Y = {}, {}
    for j = 0, 160 do
      local n = (sqrt(a) + (sqrt(b) - sqrt(a)) * (j / 160)) ^ 2
      local w = e.z * s / sqrt(n)
      X[#X + 1] = { n, min(1, p + w) }
      table.insert(Y, 1, { n, max(0, p - w) })
      lo, hi = min(lo, max(0, p - w)), max(hi, min(1, p + w))
    end
    for _, x in ipairs(Y) do X[#X + 1] = x end
    add("stoch funnel, fill=" .. color(m, i) .. ", draw=" .. color(m, i) .. ", area legend", "coordinates {" .. U.coords(X) .. "} \\closedcycle", "$" .. level(e.level, m) .. "$")
  end
  A[#A + 1] = "\\draw[stoch true line] (axis cs:" .. num(a) .. "," .. num(p) .. ") -- (axis cs:" .. num(b) .. "," .. num(p) .. ");"
  for _, s0 in ipairs(list(type(m.mark) == "string" and m.mark or nil)) do
    local c = values(strip(trim(s0)):gsub("^%((.*)%)$", "%1"))
    if c[1] and c[2] then A[#A + 1] = "\\fill[stoch sample] (axis cs:" .. num(c[1]) .. "," .. num(c[2]) .. ") circle[radius=1.8pt];" end
  end
  local w = hi - lo
  local opt = { "stoch axis", "xmin=" .. num(a), "xmax=" .. num(b + 0.05 * (b - a)), "ymin=" .. num(max(0, lo - 0.05 * w)), "ymax=" .. num(min(1, hi + 0.05 * w)) }
  ticks(opt, m, "x", a, b, 8)
  ticks(opt, m, "y", max(0, lo - 0.05 * w), min(1, hi + 0.05 * w), 6, percent(m))
  opt[#opt + 1] = "xlabel={$n$}, ylabel={$h$}"
  axis(o, opt, A, m)
end

-- Konfidenzellipse: |h-p| = z sqrt(p(1-p)/n)
function F.draw_ellipse(q, t, m, o)
  local n = value(t.n, "n") or error("n fehlt", 0)
  local h = value(m.h, "h") or m.k and value(m.k, "k") / n
  local p = value(m.p, "p")
  local z, lv = value(m.z, "z"), value(m.level, "level")
  z = z or I.z(lv or 0.95)
  local A, add = plotter(setmetatable({ legend = m.legend or "false" }, { __index = m }))
  local X = {}
  for j = 0, 240 do
    local u = math.pi * j / 120
    local x = (1 - math.cos(u)) / 2
    local w = z * sqrt(max(0, x * (1 - x)) / n)
    X[#X + 1] = { x, x + (j <= 120 and w or -w) }
  end
  add("stoch ellipse, draw=" .. color(m, 1) .. ", fill=" .. color(m, 1) .. ", area legend", "coordinates {" .. U.coords(X) .. "} \\closedcycle", "$n=" .. N(n, m) .. "$")
  local lo, hi, ylo, yhi = 0, 1, 0, 1
  for _, x in ipairs(X) do ylo, yhi = min(ylo, x[2]), max(yhi, x[2]) end
  local function line(st, x1, y1, x2, y2) A[#A + 1] = "\\draw[" .. st .. "] (axis cs:" .. num(x1) .. "," .. num(y1) .. ") -- (axis cs:" .. num(x2) .. "," .. num(y2) .. ");" end
  local a, b, c, d = 0, 1, ylo, yhi
  if type(m.range) == "string" then
    local u, v = strip(m.range):match("^%s*(.-)%s*%.%.%s*(.-)%s*$")
    a, b = value(u, "range") or a, value(v, "range") or b
    c, d = a, b
  end
  line("stoch guide", a, a, b, b)
  if h then
    local r = I.confidence { n = n, h = h, z = z }
    local c1 = color(m, 2)
    line("stoch guide, draw=" .. c1, a, h, r.hi, h)
    line("stoch guide, draw=" .. c1, r.lo, h, r.lo, c)
    line("stoch guide, draw=" .. c1, r.hi, h, r.hi, c)
    line("stoch interval, draw=" .. c1, r.lo, h, r.hi, h)
    line("stoch interval, draw=" .. c1, r.lo, c, r.hi, c)
    A[#A + 1] = "\\node[stoch value, anchor=south east] at (axis cs:" .. num(r.lo) .. "," .. num(h) .. ") {$h=" .. N(h, m) .. "$};"
    A[#A + 1] = "\\node[stoch value, anchor=south east] at (axis cs:" .. num(r.lo) .. "," .. num(c) .. ") {$" .. N(r.lo, m, m.digits or 3) .. "$};"
    A[#A + 1] = "\\node[stoch value, anchor=south west] at (axis cs:" .. num(r.hi) .. "," .. num(c) .. ") {$" .. N(r.hi, m, m.digits or 3) .. "$};"
  end
  if p then
    local w = z * sqrt(p * (1 - p) / n)
    local c1 = color(m, 3)
    line("stoch guide, draw=" .. c1, p, c, p, p + w)
    line("stoch interval, draw=" .. c1, p, p - w, p, p + w)
    A[#A + 1] = "\\node[stoch value, anchor=south west] at (axis cs:" .. num(p) .. "," .. num(c + 0.07 * (d - c)) .. ") {$p=" .. N(p, m) .. "$};"
  end
  local opt = { "stoch axis", "width=8cm, height=8cm", "xmin=" .. num(a), "xmax=" .. num(b + 0.07 * (b - a)), "ymin=" .. num(c), "ymax=" .. num(d + 0.07 * (d - c)) }
  ticks(opt, m, "x", a, b, 5)
  ticks(opt, m, "y", max(0, c), min(1, d), 5)
  opt[#opt + 1] = "xlabel={$p$}, ylabel={$h$}"
  axis(o, opt, A, m)
end

------------------------------------------------------------------------
-- 5. Tabellen
------------------------------------------------------------------------
function F.draw_errors(q, t, m, o)
  local T = maketest(gather(q, t, m))
  local de = m.de
  local W, H, w0, h0 = value(m["cell width"], "cell width") or 3.7, value(m["cell height"], "cell height") or 1.25, 2.9, 0.85
  local s = T.kind ~= "chi" and sym(T)
  local simple = T.simple and T.v1
  local head = { de and "$H_0$ ist wahr" or "$H_0$ is true", de and "$H_1$ ist wahr" or "$H_1$ is true" }
  if s then head[1] = head[1] .. "\\\\$" .. s .. "=" .. ptext(T.v0, m) .. "$" if T.v1 then head[2] = head[2] .. "\\\\$" .. s .. "=" .. ptext(T.v1, m) .. "$" end h0 = 1.15 end
  local rows = { de and "$H_0$ beibehalten" or "keep $H_0$", de and "$H_0$ verwerfen" or "reject $H_0$" }
  local function pr(name, v) if not v then return "$" .. name .. "$" end local x, c = P1(v, m) return "$" .. name .. rel(c) .. x .. "$" end
  local good = de and "richtig" or "correct"
  local C = { { good .. "\\\\" .. pr("1-\\alpha", 1 - T.alpha), (de and "Fehler 2. Art" or "type II error") .. "\\\\" .. pr("\\beta", T.beta) },
    { (de and "Fehler 1. Art" or "type I error") .. "\\\\" .. pr("\\alpha", T.alpha), good .. "\\\\" .. pr("1-\\beta", T.beta and 1 - T.beta) } }
  if T.rejected ~= nil and bool(m.decision, false) then
    local y = -h0 - (T.rejected and H or 0)
    o:emit("\\path[stoch highlight cell, fill=" .. color(m, 3) .. "] " .. o:co { 0.05, y - 0.05 } .. " rectangle " .. o:co { w0 - 0.05, y - H + 0.05 } .. ";")
  end
  for i = 1, 2 do
    o:node("stoch head, align=center", { w0 + (i - 0.5) * W, -h0 / 2 }, head[i])
    o:node("stoch head", { w0 / 2, -h0 - (i - 0.5) * H }, rows[i])
    for j = 1, 2 do
      if i ~= j then
        local x, y = w0 + (j - 1) * W, -h0 - (i - 1) * H
        o:emit("\\path[stoch error cell, fill=" .. color(m, i == 2 and 1 or 2) .. "] " .. o:co { x + 0.05, y - 0.05 } .. " rectangle " .. o:co { x + W - 0.05, y - H + 0.05 } .. ";")
      end
      o:node("stoch cell, name=" .. o.name .. "-" .. i .. "-" .. j, { w0 + (j - 0.5) * W, -h0 - (i - 0.5) * H }, C[i][j])
    end
  end
  o:line("stoch table line", { w0 + W, 0 }, { w0 + W, -h0 - 2 * H })
  o:line("stoch table line", { 0, -h0 - H }, { w0 + 2 * W, -h0 - H })
  o:line("stoch table rule", { w0, 0 }, { w0, -h0 - 2 * H })
  o:line("stoch table rule", { 0, -h0 }, { w0 + 2 * W, -h0 })
  o:rect("stoch table frame", 0, 0, w0 + 2 * W, -h0 - 2 * H)
end

-- beobachtete und erwartete Haeufigkeiten des Chi-Quadrat-Tests
function F.draw_counts(q, t, m, o)
  local T = maketest(gather(q, t, m))
  if T.kind ~= "chi" then error("diese Tabelle gehoert zum Chi-Quadrat-Test (counts)", 0) end
  local de = m.de
  local show = list(m.show)
  if #show == 0 then show = { "observed", "expected" } end
  local title = { observed = de and "beobachtet" or "observed", expected = de and "erwartet" or "expected", contributions = de and "Beitrag" or "contribution" }
  for _, s in ipairs(show) do if not title[s] then error("show=" .. s .. " unbekannt (observed, expected, contributions)", 0) end end
  local function names(s, n, d)
    local L0 = type(s) == "string" and list(s) or {}
    local R = {}
    for i = 1, n do R[i] = L0[i] and "\\text{" .. strip(L0[i]) .. "}" or d(i) end
    return R
  end
  local sum = words(de and "Summe" or "Total")
  local dg = m.digits or 2
  local R = {}
  if T.table then
    local rn = names(m.rows, #T.rows, function(i) return "A_{" .. i .. "}" end)
    local cn = names(m.columns, #T.columns, function(i) return "B_{" .. i .. "}" end)
    R[1] = { "", table.unpack(cn) }
    R[1][#cn + 2] = sum
    for i, r in ipairs(T.counts) do
      local L0 = { rn[i] }
      for j, v in ipairs(r) do
        local P0 = {}
        for _, s in ipairs(show) do
          local x = s == "observed" and v or s == "expected" and T.expected[i][j] or T.parts[i][j]
          x = N(x, m, dg)
          P0[#P0 + 1] = s == "expected" and "(" .. x .. ")" or s == "contributions" and #show > 1 and "[" .. x .. "]" or x
        end
        L0[j + 1] = table.concat(P0, "\\;")
      end
      L0[#cn + 2] = N(T.rows[i], m)
      R[#R + 1] = L0
    end
    local L0 = { sum }
    for j, v in ipairs(T.columns) do L0[j + 1] = N(v, m) end
    L0[#L0 + 1] = N(T.n, m)
    R[#R + 1] = L0
    U.gridtable(R, m, o, { marks = {}, breaks = { [#R] = true }, even = false })
    return
  end
  local cn = names(m.columns, #T.counts, function(i) return fmt(i, 0) end)
  R[1] = { "", table.unpack(cn) }
  R[1][#cn + 2] = sum
  for _, s in ipairs(show) do
    local L0, z = { words(title[s]) }, 0
    for i in ipairs(T.counts) do
      local x = s == "observed" and T.counts[i] or s == "expected" and T.expected[i] or T.parts[i]
      z = z + x
      L0[i + 1] = N(x, m, dg)
    end
    L0[#L0 + 1] = N(z, m, dg)
    R[#R + 1] = L0
  end
  U.gridtable(R, m, o, {})
end

local tables = { errors = true, counts = true }
function F.run(q)
  D.movable(q, warn)
  local o = D.output("stoch")
  local ok, why = pcall(function()
    local t, m = split(q)
    o.name = type(m.name) == "string" and m.name or "stoch"
    if tables[q.cmd] then o:emit("\\begin{scope}[" .. m.rest .. "]") end
    F["draw_" .. q.cmd](q, t, m, o)
    if tables[q.cmd] then o:emit("\\end{scope}") end
  end)
  if not ok then
    warn(tostring(why))
    o = D.output("stoch")
    o:emit("\\node[red] at (0,0) {??};")
  end
  o:write(q)
end

return F
