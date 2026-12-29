-- hhgym-cas-latex-data.lua -- Befehle aus hhgym-cas.sty zu Verteilungen, Statistik, Markow-Ketten, Logik und Kettenbruechen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Wird von hhgym-cas-latex geladen:  require("hhgym-cas-latex-data")(def, h)
--   def: Tabelle der Befehle, h: Hilfen zum Lesen und Setzen (fail, check, whole, matrix, vector, number, equal, ..)
-- Optionen dazu: sample, model, method, form, notation, rule, order (Zahl der Glieder), siehe Dokumentation
local E = require("hhgym-cas-expression")
local Q = require("hhgym-cas-rational")
local L = require("hhgym-cas-linalg")
local S = require("hhgym-cas-text")
local X = require("hhgym-cas-matrix")
local function lazy(name) return function() return require("hhgym-cas-" .. name) end end
local distributions, characteristics, statistics, inference = lazy("distributions"), lazy("characteristics"), lazy("statistics"), lazy("inference")
local samples, fit, markov, expr, logic, euclidean = lazy("samples"), lazy("fit"), lazy("markov"), lazy("expr"), lazy("logic"), lazy("euclidean")
local huge = math.huge

return function(def, h)
local fail, check, trim, say, scope, whole = h.fail, h.check, S.trim, S.word, h.scope, h.whole
local number, equal, numeric = h.number, h.equal, h.numeric

------------------------------------------------------------------------
-- Zahlen lesen und setzen
------------------------------------------------------------------------
local function sep(o) return o.lang == "en" and ",\\," or ";\\," end
-- Zahl oder Bruch -> Formel, genau?   Brueche mit grossem Nenner erscheinen als Dezimalzahl
local function valuetex(v, o)
  if v == nil then return say(o, "existiert nicht", "does not exist"), true end
  if type(v) == "table" then
    if Q.exact(v) and v.d <= 10000 then return L.number(v, o), true end
    v = Q.value(v)
  end
  if v == huge then return "\\infty ", true elseif v == -huge then return "-\\infty ", true end
  if v ~= v then return say(o, "existiert nicht", "does not exist"), true end
  local p = 10 ^ (o.digits or 4)
  return number(v, o), math.abs(v * p - math.floor(v * p + 0.5)) < 1e-9 * math.max(1, math.abs(v))
end
-- gerundetes Ergebnis zum Speichern: Bruch mit 15 Nachkommastellen
local function kept(v) return v == v and math.abs(v) < 1e15 and Q.parse(("%.15f"):format(v)) or nil end
local function sign(exact) return exact and "=" or "\\approx " end
local function float(v) if E.is(v) then local r = v:rational() if r then return Q.value(r) end return E.value(v) end return type(v) == "table" and Q.value(v) or v end
local function result(left, v, o)
  local w, exact = valuetex(v, o)
  local missing = w:find("^\\text")
  if v ~= nil and not (type(v) == "table" and Q.precise(v)) then v = kept(float(v)) end
  if o.equation and missing then return left .. "\\;" .. w end
  return equal(left, w, o, sign(exact)), v
end
-- "3, 5, 2", "3:4, 5:2" (Wert:Anzahl) oder ein gespeicherter Vektor
local function data(s, o)
  s = S.stripbraces(trim(s))
  if s == "" then fail("die Datenreihe ist leer") end
  if s:find(":", 1, true) then
    local V, H = {}, {}
    for i, e in ipairs(S.splittop(s, ",")) do
      local v, n = e:match("^(.-):(.+)$")
      if not v then fail("bei Anzahlen gehört zu jedem Wert eine: 3:4, 5:2") end
      V[i], H[i] = numeric(v, o), whole(n, "Als Anzahl")
      if H[i] < 0 or H[i] > 1e6 then fail("die Anzahlen liegen zwischen 0 und 1000000") end
    end
    return V, H
  end
  local V = {}
  for i, v in ipairs(h.vector(s, scope(o))) do
    V[i] = float(v)
    if type(V[i]) ~= "number" or V[i] ~= V[i] or math.abs(V[i]) == huge then fail("die Datenreihe darf nur Zahlen enthalten") end
  end
  return V
end
local function series(s, o) local V, H = data(s, o) return statistics().new(V, H) end
local function pairsof(a, o)
  local x, y = data(a[1], o), data(a[2], o)
  if #x ~= #y then fail("beide Datenreihen müssen gleich lang sein") end
  if #x < 2 then fail("dazu braucht man mindestens zwei Wertepaare") end
  return x, y
end
-- "n=100, p0=1/2, side=right" -> Tabelle; Woerter bleiben Text
local words = { side = true, method = true, kind = true, critical = true }
local lists = { data = true, groups = true, counts = true, probabilities = true, sigmas = true }
local known = {}
for k in ("n k h mean sd sigma level z p p0 p1 mu0 mu1 alpha observed delta estimated"):gmatch("%S+") do known[k] = true end
local function specification(s, o)
  local r = {}
  for _, e in ipairs(S.splittop(s, ",")) do
    if trim(e) ~= "" then
      local k, v = e:match("^%s*(%w+)%s*=%s*(.-)%s*$")
      if not k then fail("'" .. trim(e) .. "' hat nicht die Form name=wert") end
      if words[k] then r[k] = S.stripbraces(v)
      elseif lists[k] then
        local rows = {}
        for i, z in ipairs(S.splittop(S.stripbraces(v), ";")) do rows[i] = data(z, o) end
        r[k] = (k == "groups" or #rows > 1) and rows or rows[1]
      elseif known[k] then r[k] = numeric(v, o)
      else fail("die Angabe " .. k .. " ist unbekannt") end
    end
  end
  if r.critical and r.critical ~= "optimal" then r.critical = numeric(r.critical, o) end
  if r.data then
    local g = samples().stats(r.data)
    r.n, r.mean = g.n, g.mean
    if not r.sigma then r.sd = g.sd end
  end
  return r
end

------------------------------------------------------------------------
-- Verteilungen
------------------------------------------------------------------------
local function distribution(s)
  local name, rest = trim(s):match("^([%a ]+)%s*,?(.*)$")
  name = trim(name or "")
  if not distributions().names[name] then fail("die Verteilung '" .. name .. "' ist unbekannt") end
  local why
  local d = distributions().new(name, trim(rest), function(t) why = t end)
  return check(d, why)
end
local function eventtex(s, o)
  s = trim(s):gsub("%s+", " "):gsub("\\[lg]eq?%f[%A]", { ["\\le"] = "<=", ["\\leq"] = "<=", ["\\ge"] = ">=", ["\\geq"] = ">=" })
  s = s:gsub("<=", "\\leq "):gsub(">=", "\\geq "):gsub("[!~]=", "\\neq "):gsub("==", "="):gsub("%*", "\\cdot ")
  s = s:gsub("%f[%a\\]mu%f[%A]", "\\mu "):gsub("%f[%a\\]sigma%f[%A]", "\\sigma ")
  for w, t in pairs { ["and"] = { " und ", " and " }, ["or"] = { " oder ", " or " }, ["not"] = { "nicht ", "not " } } do
    s = s:gsub(" ?%f[%a]" .. w .. "%f[%A] ?", function() return "\\text{" .. t[o.lang == "en" and 2 or 1] .. "}" end)
  end
  if o.lang ~= "en" then s = s:gsub("(%d)%.(%d)", "%1{,}%2") end
  return s
end
def.Prob = function(a, o)
  local d = distribution(a[1])
  local v = distributions().prob(d, check(distributions().event(a[2], d, "X")))
  return result("P\\left(" .. eventtex(a[2], o) .. "\\right)", v, o)
end
def.Quantile = function(a, o)
  local d, p = distribution(a[1]), numeric(a[2], o)
  if p <= 0 or p >= 1 then fail("der Anteil liegt zwischen 0 und 1") end
  return result("x_{" .. number(p, o) .. "}", d:quantile(p), o)
end
local features = {
  mean = "\\operatorname{E}(X)", var = "\\operatorname{Var}(X)", sd = "\\sigma(X)", cv = "\\operatorname{v}(X)", skewness = "\\gamma_{1}", excess = "\\gamma_{2}",
  kurtosis = "\\beta_{2}", entropy = "H(X)", mode = { "x_{\\text{mod}}", "x_{\\text{mod}}" }, median = "x_{0{,}5}",
}
local function keylist(T) local K = {} for k in pairs(T) do K[#K + 1] = k end table.sort(K) return table.concat(K, ", ") end
def.Characteristic = function(a, o)
  local d, k = distribution(a[1]), trim(a[2])
  local left = features[k]
  if not left then fail("die Kenngröße '" .. k .. "' ist unbekannt; möglich sind " .. keylist(features)) end
  if type(left) == "table" then left = left[1] end
  if k == "median" and o.lang == "en" then left = "x_{0.5}" end
  local C = characteristics()
  local v
  if k == "median" then v = d:quantile(0.5)
  elseif k == "mean" and d.meanq and Q.exact(d.meanq) then v = d.meanq
  elseif k == "var" and d.varq and Q.exact(d.varq) then v = d.varq
  else v = C[k](d) end
  if o.steps then o = setmetatable({ equation = true }, { __index = o }) end
  local formula = o.steps and v and C.symbols(d)[k == "sd" and "var" or k]
  if formula then
    local w, exact = valuetex(v, o)
    if k == "sd" then formula = "\\sqrt{" .. formula .. "}" end
    if not tonumber(formula) then return left .. "=" .. formula .. sign(exact) .. w, type(v) == "table" and v or kept(v) end
  end
  return result(left, v, o)
end

------------------------------------------------------------------------
-- Daten
------------------------------------------------------------------------
local quartile = { rank = true, halves = true, hinges = true, linear = true }
local function quartiles(s, o)
  local r = o.rule or "rank"
  if not quartile[r] then fail("für Quartile gibt es rule=rank, halves, hinges oder linear") end
  return { s:quartiles(r) }
end
local function divisor(s, o)
  if o.sample and s.n < 2 then fail("mit sample braucht man mindestens zwei Werte") end
  return o.sample and 1 or 0
end
local measures = {
  n = { "n", function(s) return s.n end }, sum = { "\\sum x_{i}", function(s) return s.sum end },
  mean = { "\\bar{x}", function(s) return s.mean end }, median = { "\\tilde{x}", function(s, o) return quartiles(s, o)[2] end },
  q1 = { "Q_{1}", function(s, o) return quartiles(s, o)[1] end }, q3 = { "Q_{3}", function(s, o) return quartiles(s, o)[3] end },
  iqr = { "Q_{3}-Q_{1}", function(s, o) local q = quartiles(s, o) return q[3] - q[1] end },
  min = { "x_{\\min}", function(s) return s.min end }, max = { "x_{\\max}", function(s) return s.max end },
  range = { "x_{\\max}-x_{\\min}", function(s) return s.max - s.min end },
  var = { "s^{2}", function(s, o) return s:variance(divisor(s, o)) end }, sd = { "s", function(s, o) return s:sd(divisor(s, o)) end },
  deviation = { "\\frac{1}{n}\\sum\\left|x_{i}-\\bar{x}\\right|", function(s) return s:deviation() end },
  mad = { "\\operatorname{MAD}", function(s) return s:mad() end },
  skewness = { "\\gamma_{1}", function(s) return s:skewness() end }, excess = { "\\gamma_{2}", function(s) return s:kurtosis() end },
  geometric = { "\\bar{x}_{\\text{geom}}", function(s) return s:geometric() end }, harmonic = { "\\bar{x}_{\\text{harm}}", function(s) return s:harmonic() end },
}
local function shortsum(T) return #T <= 8 and table.concat(T, "+") or table.concat(T, "+", 1, 4) .. "+\\dots+" .. T[#T] end
def.Statistic = function(a, o)
  local s, k = series(a[1], o), trim(a[2])
  if k == "mode" then
    local M = s:modes()
    local T = {}
    for i, v in ipairs(M) do T[i] = number(v, o) end
    return equal("x_{\\text{mod}}", #T == 1 and T[1] or "\\left\\{" .. table.concat(T, sep(o)) .. "\\right\\}", o), #M == 1 and kept(M[1]) or nil
  end
  local m = measures[k]
  if not m then fail("die Kennzahl '" .. k .. "' ist unbekannt; möglich sind mode, " .. keylist(measures)) end
  local v = m[2](s, o)
  if o.steps and (k == "mean" or k == "var" or k == "sd") then
    local center, exact = valuetex(s.mean, o)
    local T = {}
    for i, x in ipairs(s.x) do
      local n, w = s.h[i], number(x, o)
      local c = n > 1 and math.tointeger(n) .. "\\cdot " or ""
      if k == "mean" then T[i] = c .. (x < 0 and "(" .. w .. ")" or w)
      else T[i] = c .. "(" .. w .. (s.mean < 0 and "+" .. number(-s.mean, o) or "-" .. center) .. ")^{2}" end
    end
    local n = math.tointeger(s.n) - (k == "mean" and 0 or divisor(s, o))
    local f = "\\frac{" .. shortsum(T) .. "}{" .. n .. "}"
    if k == "sd" then f = "\\sqrt{" .. f .. "}" end
    local w, good = valuetex(v, o)
    return m[1] .. sign(k == "mean" or exact) .. f .. sign(good) .. w, kept(v)
  end
  return result(m[1], v, o)
end
def.Correlation = function(a, o)
  local x, y = pairsof(a, o)
  if o.method and o.method ~= "pearson" and o.method ~= "spearman" then fail("für die Korrelation gibt es method=pearson oder spearman") end
  local rank = o.method == "spearman"
  local r = rank and statistics().spearman(x, y) or not rank and statistics().pair(x, y).r
  if not r or r ~= r then fail("die Korrelation ist nicht bestimmt, eine Reihe ist konstant") end
  return result(rank and "r_{\\text{S}}" or "r", r, o)
end
def.Regression = function(a, o)
  local x, y = pairsof(a, o)
  local model = o.model or "linear"
  local r = statistics().regression(x, y, model)
  local c, all = r.c, true
  local function put(v, exact) local w, e = valuetex(v, o) all = all and (e or exact) return w end
  local function full(v) return ("(%.15f)"):format(v) end
  local w, store = "", nil
  if model == "exponential" then w, store = put(c[1]) .. "\\cdot " .. put(c[2]) .. "^{x}", full(c[1]) .. "*" .. full(c[2]) .. "^x"
  elseif model == "power" then w = put(c[1]) .. "\\cdot x^{" .. put(c[2]) .. "}"
  elseif model == "logarithmic" then
    w = put(c[1]) .. (c[2] < 0 and "-" or "+") .. put(math.abs(c[2])) .. "\\ln x"
    store = full(c[1]) .. "+" .. full(c[2]) .. "*ln(x)"
  else
    local T, U = {}, {}
    for i = #c, 1, -1 do
      local v, p = c[i], i == 1 and "" or i == 2 and "x" or "x^{" .. i - 1 .. "}"
      local s = put(math.abs(v))
      if s ~= "0" then
        if s == "1" and p ~= "" then s = "" end
        T[#T + 1] = (v < 0 and "-" or #T > 0 and "+" or "") .. s .. p
      end
      U[#U + 1] = full(v) .. (i == 1 and "" or "*x^" .. i - 1)
    end
    w, store = #T > 0 and table.concat(T) or "0", table.concat(U, "+")
  end
  local left = equal("y", w, o, sign(all))
  local t = o.store and store and check(E.parse(store, {})) or nil
  if o.steps then
    local q, e = valuetex(r.r2, o)
    return { left, "R^{2}" .. sign(e) .. q }, t
  end
  return left, t
end
local greek = { mu = "\\mu", sigma = "\\sigma", lambda = "\\lambda", alpha = "\\alpha", beta = "\\beta" }
def.Fit = function(a, o)
  local name, rest = a[1]:match("^([^,]*),?(.*)$")
  name = trim(name)
  local fixed = {}
  for _, e in ipairs(S.splittop(rest, ",")) do
    local k, v = e:match("^%s*(%a+)%s*=(.+)$")
    if k then fixed[k] = numeric(v, o) elseif trim(e) ~= "" then fail("'" .. trim(e) .. "' hat nicht die Form n=10") end
  end
  if name == "binomial" and not fixed.n then fail("die Binomialverteilung braucht die Versuchszahl: binomial, n=10") end
  if not fit().names[name] then fail("die Verteilung '" .. name .. "' lässt sich nicht anpassen; möglich sind " .. keylist(fit().names)) end
  local r = fit().fit(name, series(a[2], o), { method = o.method, fixed = fixed })
  local T = {}
  for i, p in ipairs(r.params) do
    local w, e = valuetex(p[2], o)
    T[i] = (greek[p[1]] or #p[1] == 1 and p[1] or "\\text{" .. p[1] .. "}") .. sign(e) .. w
  end
  return table.concat(T, ",\\;")
end

------------------------------------------------------------------------
-- Intervalle und Tests
------------------------------------------------------------------------
def.Confidence = function(a, o)
  local r = inference().confidence(specification(a[1], o))
  local lo, hi = valuetex(r.lo, o), valuetex(r.hi, o)
  return equal(r.kind == "mean" and "\\mu" or "p", "\\left[" .. lo .. sep(o) .. hi .. "\\right]", o, "\\in ")
end
local symbol = { binomial = "X", normal = "\\bar{x}", student = "t", chi = "\\chi^{2}", z = "z", t = "t", welch = "t", paired = "t", correlation = "t",
  variance = "F", anova = "F", proportions = "z", sign = "V", wilcoxon = "W", mannwhitney = "U", kruskal = "H" }
def.Test = function(a, o)
  local p = specification(a[1], o)
  local T
  if p.kind then
    if not samples().kinds[p.kind] then fail("kind=" .. p.kind .. " ist unbekannt; möglich sind " .. keylist(samples().kinds)) end
    if not p.groups then fail("mit kind braucht der Test die Stichproben: groups={1,2,3;4,5,6}") end
    p.sigma = p.sigmas
    T = samples().test(p.kind, p.groups, p)
  else T = inference().test(p) end
  local x = symbol[T.kind] or "x"
  if (p.kind == "wilcoxon" or p.kind == "mannwhitney") and not T.exact then x = "z" end
  local whole = T.kind == "binomial" or T.kind == "sign"
  -- Ablehnungsbereich
  local R = {}
  if whole then
    local function set(u, v)
      if v - u < 3 then local W = {} for i = u, v do W[#W + 1] = math.tointeger(i) end return "\\left\\{" .. table.concat(W, sep(o)) .. "\\right\\}" end
      return "\\left\\{" .. math.tointeger(u) .. sep(o) .. "\\dots" .. sep(o) .. math.tointeger(v) .. "\\right\\}"
    end
    if T.lo then R[#R + 1] = set(0, math.floor(T.lo)) end
    if T.hi then R[#R + 1] = set(math.ceil(T.hi), T.n) end
  else
    if T.lo then R[#R + 1] = x .. "\\leq " .. valuetex(T.lo, o) end
    if T.hi then R[#R + 1] = x .. "\\geq " .. valuetex(T.hi, o) end
  end
  local region = #R == 0 and say(o, "nie", "never") or table.concat(R, whole and "\\cup " or say(o, " oder ", " or "))
  local verdict = T.x and (T.rejected and say(o, "$H_0$ wird verworfen", "$H_0$ is rejected") or say(o, "$H_0$ wird nicht verworfen", "$H_0$ is not rejected"))
  if not o.steps and not T.x then return region end
  local function line(l, v) local w, e = valuetex(v, o) return l .. sign(e) .. w end
  local pname = say(o, "P-Wert", "p-value")
  local pvalue = T.x and (T.pvalue > 0 and T.pvalue < 0.5 * 10 ^ -(o.digits or 4) and pname .. "<10^{-" .. (o.digits or 4) .. "}" or line(pname, T.pvalue))
  if not o.steps then return pvalue .. ",\\;" .. verdict end
  local out = {}
  if T.df and T.kind ~= "binomial" then out[1] = line("\\mathit{df}", T.df) .. (T.df2 and ",\\;" .. line("\\mathit{df}_{2}", T.df2) or "") end
  out[#out + 1] = say(o, "$H_0$ verwerfen: ", "reject $H_0$: ") .. (whole and #R > 0 and x .. "\\in " or "") .. region
  out[#out + 1] = line("\\alpha", T.alpha) .. (T.beta and ",\\;" .. line("\\beta", T.beta) or "")
  if T.x then
    out[#out + 1] = line(x, T.x) .. ",\\;" .. pvalue
    out[#out + 1] = verdict
  end
  return out
end

------------------------------------------------------------------------
-- Markow-Ketten: Zeile i der Matrix enthaelt die Wahrscheinlichkeiten von Zustand i aus
------------------------------------------------------------------------
local function chain(s, o)
  local A = h.matrix(s, scope(o))
  if #A ~= #A[1] then fail("die Übergangsmatrix ist nicht quadratisch") end
  local T = {}
  for i, r in ipairs(A) do
    T[i] = {}
    for j, v in ipairs(r) do
      if E.is(v) then
        if #E.symbols(v) > 0 then fail("die Übergangsmatrix darf keine Variablen enthalten") end
        v = v:rational() or Q.float(E.value(v))
      end
      T[i][j] = v
    end
  end
  local ok, C, row = pcall(markov().new, T)
  if not ok then fail("die Übergangsmatrix darf nur reelle Zahlen enthalten") end
  if not C then fail("Zeile " .. row .. " der Übergangsmatrix ist keine Verteilung; jede Zeile hat Einträge von 0 bis 1 mit der Summe 1") end
  return C
end
local function row(v, o)
  local T, all, plain = {}, true, {}
  for i, x in ipairs(v) do
    local e
    if x == false then T[i], e = "\\infty ", true plain = nil else T[i], e = valuetex(x, o) if plain then plain[i] = x end end
    all = all and e
  end
  return "\\left(" .. table.concat(T, o.lang == "en" and ",\\;" or ";\\;") .. "\\right)", all, plain and { plain } or nil
end
local function states(s, C)
  local H = {}
  for _, e in ipairs(S.splittop(s, ",")) do
    local i = whole(e, "Als Zustand")
    if i < 1 or i > C.n then fail("den Zustand " .. i .. " gibt es nicht") end
    H[i] = true
  end
  return H
end
def.MarkovAfter = function(a, o)
  local C = chain(a[1], o)
  local v = {}
  local start = h.vector(a[2], scope(o))
  if #start == 1 and C.n > 1 then
    local H = states(a[2], C)
    for i = 1, C.n do v[i] = Q.new(H[i] and 1 or 0) end
  else
    if #start ~= C.n then fail("die Startverteilung braucht " .. C.n .. " Zahlen") end
    local sum = 0
    for i, x in ipairs(start) do
      v[i] = E.is(x) and (x:rational() or Q.float(E.value(x))) or x
      local y = float(v[i])
      if type(y) ~= "number" or not (y >= 0) then fail("die Startverteilung darf nur Zahlen ab 0 enthalten") end
      sum = sum + y
    end
    if math.abs(sum - 1) > 1e-9 then fail("die Startverteilung hat nicht die Summe 1") end
  end
  local n = trim(a[3]):gsub("^\\", "")
  local r
  if n == "inf" or n == "infty" then
    n, r = "\\infty", C:limit(v)
    if not r then return say(o, "keine Grenzverteilung", "no limiting distribution") end
  else
    n = whole(n, "Als Schrittzahl")
    if n < 0 or n > 1e6 then fail("die Schrittzahl liegt zwischen 0 und 1000000") end
    r = C:after(v, n)
  end
  local w, e, m = row(r, o)
  return equal("v_{" .. n .. "}", w, o, sign(e)), m
end
def.MarkovStationary = function(a, o)
  local R, all, first = {}, true, nil
  local V = chain(a[1], o):stationary()
  for i, v in ipairs(V) do local e, m R[i], e, m = row(v, o) all, first = all and e, first or m end
  return equal("\\pi", table.concat(R, say(o, " oder ", " or ")), o, sign(all)), #V == 1 and first or nil
end
local function reach(f, left)
  return function(a, o)
    local C = chain(a[1], o)
    local w, e, m = row(C[f](C, states(a[2], C)), o)
    return equal(left, w, o, sign(e)), m
  end
end
def.MarkovHit, def.MarkovTime = reach("hit", "h"), reach("steps", "k")

------------------------------------------------------------------------
-- Aussagenlogik
------------------------------------------------------------------------
local signs = { logic = "neg", sets = "overline", algebra = "overline" }
local function statement(list, o, most)
  local P = expr()
  local seen, N = {}, {}
  for _, s in ipairs(list) do for _, v in ipairs(P.variables(s)) do if not seen[v] then seen[v] = true N[#N + 1] = v end end end
  table.sort(N)
  if #N > most then fail("das geht mit höchstens " .. most .. " Variablen") end
  local T = {}
  for i, s in ipairs(list) do T[i] = check(P.parse(s, N)) end
  local kind = o.notation or "logic"
  if not signs[kind] then fail("notation ist logic, sets oder algebra") end
  return T, N, function(ast) return P.tex(ast, N, signs[kind], kind) end
end
local function negated(t) local r = {} for c, v in pairs(t) do r[c] = not v end return r end
def.Logic = function(a, o)
  local T, N, tex = statement({ a[1] }, o, 8)
  local P, n = logic(), #N
  local t = expr().codes(T[1], n)
  local form = o.form or "dnf"
  local r
  if form == "dnf" then r = P.dnf(P.minimize(t, {}, n), n)
  elseif form == "cnf" then r = P.cnf(P.minimize(negated(t), {}, n), n)
  elseif form == "full dnf" then r = P.dnf(P.canonical(t, n), n)
  elseif form == "full cnf" then r = P.cnf(P.canonical(negated(t), n), n)
  else fail("form ist dnf, cnf, full dnf oder full cnf") end
  return equal(tex(T[1]), tex(r), o, o.notation and o.notation ~= "logic" and "=" or "\\;\\equiv\\;")
end
def.Equivalent = function(a, o)
  local T, N, tex = statement({ a[1], a[2] }, o, 12)
  local s, t = expr().codes(T[1], #N), expr().codes(T[2], #N)
  local at
  for i = 0, (1 << #N) - 1 do local c = logic().code(i, #N) if s[c] ~= t[c] then at = c break end end
  local w = at and say(o, "nicht äquivalent", "not equivalent") or say(o, "äquivalent", "equivalent")
  if o.steps and at then
    local V = {}
    for i, v in ipairs(N) do V[i] = v .. "=" .. (at >> (i - 1) & 1) end
    w = w .. "\\;\\left(" .. table.concat(V, ",\\,") .. "\\right)"
  end
  if o.equation then return tex(T[1]) .. (at and "\\;\\not\\equiv\\;" or "\\;\\equiv\\;") .. tex(T[2]) end
  return w
end
def.TruthTable = function(a, o)
  local T, N, tex = statement({ a[1] }, o, 6)
  local cols = o.steps and logic().steps(T[1]) or { T[1] }
  local head, body = {}, {}
  for i, v in ipairs(N) do head[i] = v end
  for _, c in ipairs(cols) do head[#head + 1] = tex(c) end
  for i = 0, (1 << #N) - 1 do
    local c, R = logic().code(i, #N), {}
    for k = 1, #N do R[k] = c >> (k - 1) & 1 end
    for _, x in ipairs(cols) do R[#R + 1] = expr().holds(x, c) and 1 or 0 end
    body[#body + 1] = table.concat(R, "&")
  end
  return "\\begin{array}{" .. ("c"):rep(#N) .. (#N > 0 and "|" or "") .. ("c"):rep(#cols) .. "}" .. table.concat(head, "&") .. "\\\\\\hline "
    .. table.concat(body, "\\\\") .. "\\end{array}"
end

------------------------------------------------------------------------
-- Euklidischer Algorithmus, Kettenbrueche, geltende Stellen
------------------------------------------------------------------------
local function two(a)
  local m, n = whole(a[1]), whole(a[2])
  if m < 1 or n < 1 then fail("hier stehen natürliche Zahlen größer als 0") end
  return m, n
end
local function factor(k) return k < 0 and "(" .. k .. ")" or tostring(k) end
def.Euclid = function(a, o)
  local m, n = two(a)
  local steps, g = euclidean().steps(m, n)
  local T = {}
  for i, s in ipairs(steps) do T[i] = s.a .. "=" .. s.q .. "\\cdot " .. s.b .. "+" .. s.r end
  T[#T + 1] = "\\operatorname{" .. (o.lang == "en" and "gcd" or "ggT") .. "}(" .. m .. sep(o) .. n .. ")=" .. g
  return T, Q.new(g)
end
def.Bezout = function(a, o)
  local m, n = two(a)
  local steps, g = euclidean().steps(m, n)
  local function line(e) local s = steps[e.i] return g .. "=" .. e.s .. "\\cdot " .. s.a .. "+" .. factor(e.t) .. "\\cdot " .. s.b end
  local T = {}
  for i, e in ipairs(euclidean().back(steps)) do T[i] = line(e) end
  if o.steps then return T end
  return T[#T]
end
local function continued(s, o)
  local k = o.order or 6
  if k < 1 or k > 40 then fail("die Zahl der Glieder (order) liegt zwischen 1 und 40") end
  local x, t = numeric(s, o)
  local q = t:rational()
  if q and Q.exact(q) then return euclidean().fraction(q.n, q.d), 0, true end
  local n = (t * t):rational()
  if n and Q.exact(n) and n.d == 1 and n.n < 1e12 and x > 0 then
    local c, p = euclidean().root(n.n, k)
    return c, p, false, euclidean().root(n.n, 1)
  end
  return euclidean().real(x, k), nil, false
end
def.ContFrac = function(a, o)
  local c, period, finite = continued(a[1], o)
  local w
  if period and period > 0 and period <= 30 then
    local n = (select(2, numeric(a[1], o)))
    local all = euclidean().root((n * n):rational().n, period + 1)
    w = all[1] .. ";\\,\\overline{" .. table.concat(all, ",\\,", 2) .. "}"
  else
    w = tostring(c[1])
    if #c > 1 then w = w .. ";\\," .. table.concat(c, ",\\,", 2) end
    if not finite then w = w .. ",\\,\\dots" end
  end
  return equal(h.inputtex(a[1], o), "\\left[" .. w .. "\\right]", o)
end
def.Convergents = function(a, o)
  local T = {}
  for i, c in ipairs(euclidean().convergents((continued(a[1], o)))) do T[i] = L.number(Q.new(c.p, c.q), o) end
  return table.concat(T, ",\\;")
end
def.Round = function(a, o)
  local x, p = numeric(a[1], o), whole(a[2], "Als Zahl der geltenden Stellen")
  if p < 1 or p > 15 then fail("die Zahl der geltenden Stellen liegt zwischen 1 und 15") end
  local r = require("hhgym-cas-floating").round(x, p)
  local d = r == 0 and 0 or math.max(0, p - 1 - math.floor(math.log(math.abs(r), 10) + 1e-12))
  local w = ("%." .. d .. "f"):format(r)
  if o.lang ~= "en" then w = w:gsub("%.", "{,}") end
  local plain = trim(a[1]):match("^%-?%d+%.%d+$")
  if plain and o.lang ~= "en" then plain = plain:gsub("%.", "{,}") end
  return equal(plain or h.inputtex(a[1], o), w, o, math.abs(r - x) <= 1e-14 * math.abs(x) and "=" or "\\approx "), Q.parse(("%." .. d .. "f"):format(r))
end
end
