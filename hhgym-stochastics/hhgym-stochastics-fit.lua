-- hhgym-stochastics-fit.lua -- Bibliothek fit: Verteilungen an Daten anpassen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Schaetzer und Tests in hhgym-cas-fit.lua, Daten wie in hhgym-stochastics-data.lua.
local Y = {}
local M = require("hhgym-stochastics")
local L = require("hhgym-stochastics-distributions")
local F = require("hhgym-stochastics-inference")
local X = require("hhgym-stochastics-data")
local K = require("hhgym-base")
local P = require("hhgym-stochastics-calc-probability")
local Q = require("hhgym-cas-rational")
local V = require("hhgym-cas-distributions")
local A = require("hhgym-cas-fit")
local D = require("hhgym-base-draw")
local G = require("hhgym-base-plot")
local U, T, W = L.tools, F.tools, X.tools
local warn = M.warn
local max, min, abs, floor, ceil, sqrt, inf = math.max, math.min, math.abs, math.floor, math.ceil, math.sqrt, math.huge
local strip, trim, list, bool, num, decimal = K.stripbraces, K.trim, P.list, K.bool, G.num, M.decimal
local N, nr, plain = W.N, W.nr, W.plain
local function stop(s) error(s, 0) end

------------------------------------------------------------------------
-- 1. Angaben
------------------------------------------------------------------------
local extra = D.set("fit;method;least;trials;band;line;estimated;terms;level")
local names = {
  de = { normal = "Normalverteilung", exponential = "Exponentialverteilung", poisson = "Poisson-Verteilung", geometric = "geometrische Verteilung", bernoulli = "Bernoulli-Verteilung",
    binomial = "Binomialverteilung", uniform = "diskrete Gleichverteilung", ["continuous uniform"] = "Gleichverteilung", lognormal = "Lognormalverteilung", laplace = "Laplace-Verteilung",
    rayleigh = "Rayleigh-Verteilung", maxwell = "Maxwell-Verteilung", pareto = "Pareto-Verteilung", gamma = "Gammaverteilung", weibull = "Weibull-Verteilung", gumbel = "Gumbel-Verteilung",
    logistic = "logistische Verteilung", cauchy = "Cauchy-Verteilung", beta = "Beta-Verteilung", student = "t-Verteilung", ["chi squared"] = "Chi-Quadrat-Verteilung" },
  en = { normal = "normal", exponential = "exponential", poisson = "Poisson", geometric = "geometric", bernoulli = "Bernoulli", binomial = "binomial", uniform = "discrete uniform",
    ["continuous uniform"] = "uniform", lognormal = "log-normal", laplace = "Laplace", rayleigh = "Rayleigh", maxwell = "Maxwell", pareto = "Pareto", gamma = "gamma", weibull = "Weibull",
    gumbel = "Gumbel", logistic = "logistic", cauchy = "Cauchy", beta = "beta", student = "t", ["chi squared"] = "chi-squared" },
}
local function called(n, m) return names[m.de and "de" or "en"][n] or n end
local symbol = { mu = "\\mu", sigma = "\\sigma", lambda = "\\lambda", beta = "\\beta", shape = "k", scale = "\\theta", min = "x_{\\min}", t = "t_0" }
local function sym(r, p) if r.name == "weibull" and p == "scale" then return "\\lambda" end return symbol[p] or p end
local function read(q)
  local E, m = W.read(q, extra)
  local d = W.one(E, "die Anpassung")
  local s = W.sample(d, "die Anpassung")
  local R = {}
  for _, it in ipairs(K.parse(type(m.fit) == "string" and strip(m.fit) or "normal").order) do
    local n, v = trim(it.k), it.v
    if not V.names[n] then stop("fit=" .. n .. " unbekannt") end
    local r
    local map = K.parse(type(v) == "string" and strip(v) or "").map
    if v == nil or n == "binomial" and map.n and not map.p then
      local o = { method = m.method and trim(m.method) or nil, fixed = { n = map.n and plain(map.n) } }
      r = A.fit(n, s, o)
      r.o = o
    else
      local z = V.new(n, v, stop)
      r = A.given(z, s)
    end
    r.title = called(n, m)
    R[#R + 1] = r
  end
  m.seed = m.seed and plain(m.seed) or 1
  return d, s, R, m
end
local function level(m, k, default)
  local x = type(m[k]) == "string" and plain(m[k]) or default
  if not x or x <= 0 or x >= 1 then stop(k .. " muss zwischen 0 und 1 liegen") end
  return x
end
local function ptext(p, m) local s, cut = U.prob(Q.float(p), { format = m.format, digits = m.digits, de = m.de }) return s, cut end
local function chi(r, d, s, m)
  local o = { k = m.estimated and plain(m.estimated) or r.k, least = m.least and plain(m.least) or 5 }
  local c = type(m.classes) == "string" and plain(m.classes)
  if c then
    if c < 2 or c ~= floor(c) then stop("classes braucht mindestens 2 Klassen") end
    o.count = c
  elseif m.classes or m["width of classes"] then
    o.edges = {}
    for i, e in ipairs(W.classes(d, m)) do if i == 1 then o.edges[1] = e.lo end o.edges[i + 1] = e.hi end
  end
  return A.chi(r.d, s, o)
end
local function ksp(r, s, m)
  if not r.fitted then
    if r.d.discrete then stop("der P-Wert des Kolmogorow-Smirnow-Tests gilt nur fuer stetige Verteilungen") end
    return A.kolmogorov((A.ks(r.d, s)), s.n)
  end
  local t = m.trials and plain(m.trials) or 500
  if not t or t < 20 or t > 20000 then stop("trials: 20 bis 20000") end
  return (A.bootstrap(r, s, floor(t), require("hhgym-cas-num").rng(m.seed), r.o))
end
local function params(r, m)
  local t = {}
  for i, p in ipairs(r.params) do t[i] = "\\hat{" .. sym(r, p[1]) .. "}" .. (select(2, nr(p[2], m, 4)) and "\\approx " or "=") .. N(p[2], m, 4) end
  -- x_min mit Dach nur ueber dem x
  return (table.concat(t, m.de and ";\\ " or ",\\ "):gsub("\\hat{x_{\\min}}", "\\hat{x}_{\\min}"))
end

------------------------------------------------------------------------
-- 2. Bilder
------------------------------------------------------------------------
-- Daten mit angepassten Dichten, bei ganzzahligen Verteilungen Punkte ueber den Saeulen
function Y.draw_plot(d, s, R, m, o)
  local show = m.show or (R[1].d.discrete and "relative" or "density")
  local disc = R[1].d.discrete
  for _, r in ipairs(R) do if r.d.discrete ~= disc then stop("fit: entweder nur diskrete oder nur stetige Verteilungen") end end
  local fills = m.fills
  local function col(i) return fills[i + 1] or M.hue(i + 1) end
  m.legend = m.legend == nil and "true" or m.legend
  local cum = show == "cumulative"
  m.show = not cum and show or nil
  m.overlay = function(add, a, b, top, f)
    for i, r in ipairs(R) do
      local C = {}
      if disc and not cum then
        for k = ceil(max(a, r.d.lo)), floor(b) do local y = r.d:f(k) * f C[#C + 1] = { k, y } top = max(top, y) end
        add("stoch fitted point, " .. col(i), "coordinates {" .. U.coords(C) .. "}", r.title)
      elseif disc then
        local last = 0
        for k = ceil(a), floor(b) do local y = r.d:cdf(k) * f C[#C + 1] = { k, last } C[#C + 1] = { k, y } last = y end
        add("stoch curve, line join=miter, " .. col(i), "coordinates {" .. U.coords(C) .. "}", r.title)
      else
        local w = b - a
        local u, v = max(a - 0.04 * w, r.d.lo), min(b + 0.04 * w, r.d.hi)
        if r.d.lo > -inf and u == r.d.lo then u = u + 1e-9 * w end
        if r.d.hi < inf and v == r.d.hi then v = v - 1e-9 * w end
        for _, p in ipairs(G.sample(function(x) return f * (cum and r.d:cdf(x) or r.d:f(x)) end, u, v, { n = 240, poles = false })) do
          if p then
            if not cum then p[2] = min(p[2], 1.6 * top) end
            C[#C + 1] = p
          end
        end
        if not cum then for _, p in ipairs(C) do if p[1] >= a and p[1] <= b then top = max(top, min(p[2], 1.3 * top)) end end end
        add("stoch curve, " .. col(i), "coordinates {" .. U.coords(C) .. "}", r.title)
      end
    end
    return top
  end
  if cum then X.draw_cumulative({ d }, m, o)
  elseif disc then
    X.draw_dataplot({ d }, m, o)
  else X.draw_histogram({ d }, m, o) end
end

-- Quantil-Quantil- oder P-P-Diagramm
function Y.draw_qq(d, s, R, m, o)
  local style = m.style or "qq"
  if style ~= "qq" and style ~= "pp" then stop("style=" .. style .. " unbekannt (qq, pp)") end
  local pp = style == "pp"
  local Z, n = A.points(s), s.n
  local add, B
  B, add = T.plotter(m)
  local x1, x2, y1, y2 = inf, -inf, inf, -inf
  local lv = m.band and level(m, "band", 0.95)
  if lv and (#R > 1 or R[1].d.discrete) then stop("band geht nur mit einer stetigen Verteilung") end
  local many = #R > 1
  local pts = {}
  for i, r in ipairs(R) do
    local C = {}
    for k, z in ipairs(Z) do
      local p = (k - 0.5) / n
      local x, y
      if pp then x, y = p, r.d:cdf(z) else x, y = r.d:quantile(p), z end
      C[k] = { x, y }
      x1, x2, y1, y2 = min(x1, x), max(x2, x), min(y1, y), max(y2, y)
    end
    pts[i] = C
  end
  if pp then x1, x2, y1, y2 = 0, 1, 0, 1 end
  if lv then
    local C, H = {}, {}
    local step = max(1, floor(n / 60))
    for k = 1, n do if k <= 5 or k > n - 5 or k % step == 0 then
      local u, v = A.band(k, n, lv)
      local x = pts[1][k][1]
      if not pp then u, v = R[1].d:quantile(u), R[1].d:quantile(v) end
      C[#C + 1], H[#H + 1] = { x, u }, { x, v }
      y1, y2 = min(y1, max(u, y1 - 0.3 * (y2 - y1))), max(y2, min(v, y2 + 0.3 * (y2 - y1)))
    end end
    for i = #H, 1, -1 do C[#C + 1] = H[i] end
    if #C > 2 then add("stoch band, area legend, fill=" .. T.color(m, 1), "coordinates {" .. U.coords(C) .. "} \\closedcycle", "$" .. T.level(lv, m) .. "$") end
  end
  local a, b = min(x1, y1), max(x2, y2)
  if bool(m.line, true) then add("stoch fit line", "coordinates {" .. U.coords { { a - (b - a), a - (b - a) }, { b + (b - a), b + (b - a) } } .. "}") end
  for i, C in ipairs(pts) do add("stoch qq point, " .. T.color(m, i), "coordinates {" .. U.coords(C) .. "}", many and R[i].title or nil) end
  local w, h = pp and 0 or 0.05 * max(x2 - x1, 1e-9), pp and 0 or 0.05 * max(y2 - y1, 1e-9)
  local opt = { "stoch axis", "axis lines=box", "axis line style={-}", "tick pos=left", "xlabel style={at={(axis description cs:0.5,-0.11)}, anchor=north}", "ylabel style={at={(axis description cs:0,1)}, rotate=-90, anchor=south west}",
    "width=8cm", "height=7cm", "xmin=" .. num(x1 - w), "xmax=" .. num(x2 + w), "ymin=" .. num(y1 - h), "ymax=" .. num(y2 + h) }
  T.ticks(opt, m, "x", x1 - w, x2 + w, 6)
  T.ticks(opt, m, "y", y1 - h, y2 + h, 6)
  if pp then opt[#opt + 1] = m.de and "xlabel={Anteil der Daten}, ylabel={$F(x)$}" or "xlabel={share of the data}, ylabel={$F(x)$}"
  else opt[#opt + 1] = m.de and "xlabel={Quantile der " .. (many and "Verteilung" or R[1].title) .. "}, ylabel={Daten}" or "xlabel={" .. (many and "" or R[1].title .. " ") .. "quantiles}, ylabel={data}" end
  T.axis(o, opt, B, m)
end

-- Vergleich der Anpassungen oder beobachtete und erwartete Anzahlen
function Y.draw_table(d, s, R, m, o)
  local show = type(m.show) == "string" and list(m.show) or { "parameters", "loglik", "aic", "D" }
  if show[1] == "classes" then
    local c = chi(R[1], d, s, m)
    local de = m.de
    local Z = { { R[1].d.discrete and "k" or de and "\\text{Klasse}" or "\\text{class}", "O", "E", "\\frac{(O-E)^2}{E}" } }
    Z[1][4] = "(O-E)^2/E"
    local gaps = M.gapper(m)
    local so, se = 0, 0
    for i, e in ipairs(c.cells) do
      local t
      if R[1].d.discrete and not m.classes then
        t = e.lo == -inf and "\\le " .. W.raw(e.hi, m) or (e.hi == inf or i == #c.cells and e.hi ~= e.lo) and "\\ge " .. W.raw(e.lo, m) or e.lo == e.hi and W.raw(e.lo, m) or W.raw(e.lo, m) .. "\\text{--}" .. W.raw(e.hi, m)
      else
        t = e.lo == -inf and "<" .. N(e.hi, m) or e.hi == inf and "\\ge " .. N(e.lo, m) or "[" .. N(e.lo, m) .. (de and ";\\," or ",\\,") .. N(e.hi, m) .. ")"
      end
      so, se = so + e.o, se + e.e
      Z[i + 1] = { t, W.raw(e.o, m), gaps.slot(N(e.e, m), false), gaps.slot(N((e.o - e.e) ^ 2 / e.e, m, 3), false) }
    end
    Z[#Z + 1] = { de and "\\text{Summe}" or "\\text{sum}", W.raw(so, m), N(se, m), gaps.slot(N(c.x, m, 3), false) }
    gaps.choose()
    for _, r in ipairs(Z) do for j, v in ipairs(r) do if type(v) == "function" then r[j] = v() end end end
    U.gridtable(Z, m, o, { even = false, breaks = { [#Z] = true } })
    return
  end
  local head = { parameters = m.de and "\\text{Parameter}" or "\\text{parameters}", loglik = "\\ln L", aic = "\\text{AIC}", bic = "\\text{BIC}", D = "D", chi = "\\chi^2", df = "\\text{df}", p = "p", ["p D"] = "p_D", mean = "E(X)", sd = "\\sigma(X)" }
  local Z, marks = { { "" } }, {}
  for j, w in ipairs(show) do Z[1][j + 1] = head[w] or stop("show: '" .. w .. "' unbekannt (parameters, loglik, aic, bic, D, chi, df, p, p D, mean, sd, classes)") end
  local best = {}
  for i, r in ipairs(R) do
    local z = { "\\text{" .. r.title .. "}" }
    for j, w in ipairs(show) do
      local ok, v, t = pcall(function()
        if w == "parameters" then return nil, r.fitted and params(r, m) or "\\text{" .. (m.de and "vorgegeben" or "given") .. "}" end
        local x = Y.number(r, d, s, m, w)
        return x, (w == "p" or w == "p D") and (ptext(x, m)) or w == "df" and W.raw(x, m) or N(x, m, w == "D" and 4 or 2)
      end)
      if not ok then warn(tostring(v)) end
      z[j + 1] = ok and t or "\\text{--}"
      if ok and v and (w == "aic" or w == "bic") and (not best[w] or v < best[w][1]) then best[w] = { v, i, j } end
    end
    Z[i + 1] = z
  end
  if #R > 1 and bool(m.mark, true) then
    for _, b in pairs(best) do marks[b[2] + 1] = marks[b[2] + 1] or {} marks[b[2] + 1][b[3] + 1] = T.color(m, 1) end
  end
  U.gridtable(Z, m, o, { even = false, marks = marks })
end

function Y.run(q)
  D.movable(q, warn)
  local o = D.output("stoch")
  local ok, why = pcall(function()
    local d, s, R, m = read(q)
    o.name = type(m.name) == "string" and m.name or "stoch"
    local free = q.cmd == "table"
    if free then o:emit("\\begin{scope}[" .. m.rest .. "]") end
    Y["draw_" .. q.cmd](d, s, R, m, o)
    if free then o:emit("\\end{scope}") end
  end)
  if not ok then
    warn(tostring(why))
    o = D.output("stoch")
    o:emit("\\node[red] at (0,0) {??};")
  end
  o:write(q)
end

------------------------------------------------------------------------
-- 3. Werte und Rechnungen im Text
------------------------------------------------------------------------
function Y.number(r, d, s, m, w)
  for _, p in ipairs(r.params) do if p[1] == w then return p[2] end end
  if w == "loglik" or w == "aic" or w == "bic" or w == "n" then return r[w] end
  if w == "D" then return (A.ks(r.d, s)) end
  if w == "p D" then return ksp(r, s, m) end
  if w == "chi" or w == "chi squared" then return chi(r, d, s, m).x end
  if w == "df" then return chi(r, d, s, m).df end
  if w == "p" or w == "p-value" then return chi(r, d, s, m).p end
  if w == "mean" then return r.d.mean end
  if w == "sd" then return r.d.var and sqrt(r.d.var) end
  if w:match("^P%s*%(") or w:match("^quantile") then
    local e = w:match("^P%s*%((.*)%)$")
    if e then
      local E, err = V.event(e, r.d, "X")
      if not E then stop(err) end
      return Q.value(V.prob(r.d, E))
    end
    local p = plain(w:match("^quantile%s+(.+)$") or "")
    if not p or p <= 0 or p >= 1 then stop("quantile braucht einen Anteil zwischen 0 und 1") end
    return r.d:quantile(p)
  end
  stop("'" .. w .. "' unbekannt (Parameter der Verteilung, loglik, aic, bic, D, p D, chi, df, p, mean, sd, quantile 0.9, P(X<=5))")
end
local function answer(q, f)
  local ok, s = pcall(function()
    local d, s, R, m = read(q)
    if m.rest ~= "" then warn("unbekannte Option: " .. m.rest) end
    if #R ~= 1 then stop("der Befehl braucht genau eine Verteilung") end
    return f(R[1], d, s, m, trim(strip(q.expr or "")))
  end)
  if not ok then warn(tostring(s)) return q.raw and "0" or "\\text{??}" end
  return s
end
local function show(r, d, s, m, w)
  local x = Y.number(r, d, s, m, w)
  if not x then return "\\text{--}" end
  if w == "p" or w == "p-value" or w == "p D" or w:match("^P%s*%(") then return ptext(x, m) end
  return nr(x, m, (w == "loglik" or w == "aic" or w == "bic") and 2 or 4)
end
function Y.value(q)
  return answer(q, function(r, d, s, m, w)
    if w == "parameters" then return params(r, m) end
    if w == "distribution" then return "\\text{" .. r.title .. "}" end
    if q.raw then return string.format("%.15g", Y.number(r, d, s, m, w) or stop("'" .. w .. "' gibt es nicht")) end
    return (show(r, d, s, m, w))
  end)
end
-- Angabe fuer \stochVariable
function Y.variable(q)
  return answer(q, function(r) if not r.fitted then stop("\\stochFitVariable braucht eine Verteilung ohne Angaben") end return r.name .. "={" .. r.text .. "}" end)
end
local function power(r) return r == 2 and "x_i^2" or "x_i" end
local rule = {        -- Schaetzer nach der groessten Wahrscheinlichkeit: Formel und eingesetzter Wert
  normal = { mu = "\\overline{x}", sigma = "\\sqrt{\\frac{1}{n}\\sum (x_i-\\overline{x})^2}" },
  exponential = { lambda = function(s, m) return "\\frac{1}{\\overline{x}}", "\\frac{1}{" .. N(s.mean, m, 4) .. "}" end },
  poisson = { lambda = "\\overline{x}" }, bernoulli = { p = "\\overline{x}" },
  geometric = { p = function(s, m) if s.min < 1 then return "\\frac{1}{1+\\overline{x}}", "\\frac{1}{1+" .. N(s.mean, m, 4) .. "}" end return "\\frac{1}{\\overline{x}}", "\\frac{1}{" .. N(s.mean, m, 4) .. "}" end },
  binomial = { p = function(s, m, r) return "\\frac{\\overline{x}}{n}", "\\frac{" .. N(s.mean, m, 4) .. "}{" .. r.extra:match("%d+") .. "}" end },
  uniform = { a = "x_{\\min}", b = "x_{\\max}" }, ["continuous uniform"] = { a = "x_{\\min}", b = "x_{\\max}" },
  lognormal = { mu = "\\frac{1}{n}\\sum\\ln x_i", sigma = "\\sqrt{\\frac{1}{n}\\sum (\\ln x_i-\\hat\\mu)^2}" },
  laplace = { mu = "\\tilde{x}", s = "\\frac{1}{n}\\sum |x_i-\\tilde{x}|" },
  rayleigh = { sigma = "\\sqrt{\\frac{1}{2n}\\sum x_i^2}" }, maxwell = { sigma = "\\sqrt{\\frac{1}{3n}\\sum x_i^2}" },
  pareto = { min = "x_{\\min}", shape = "\\frac{n}{\\sum\\ln(x_i/x_{\\min})}" },
  gamma = { scale = "\\frac{\\overline{x}}{\\hat{k}}" }, weibull = { scale = "\\Bigl(\\frac{1}{n}\\sum x_i^{\\hat{k}}\\Bigr)^{1/\\hat{k}}" },
}
function Y.formula(q)
  return answer(q, function(r, d, s, m, w)
    if w == "chi" or w == "chi squared" then
      local c = chi(r, d, s, m)
      local t = {}
      for i, e in ipairs(c.cells) do t[i] = "\\frac{(" .. W.raw(e.o, m) .. "-" .. N(e.e, m) .. ")^2}{" .. N(e.e, m) .. "}" end
      return "\\chi^2=\\sum\\frac{(O_i-E_i)^2}{E_i}\\approx " .. W.dotted(t, "+", m.terms and plain(m.terms) or 5) .. "\\approx " .. N(c.x, m, 3)
    elseif w == "df" then
      local c = chi(r, d, s, m)
      return "\\text{df}=" .. #c.cells .. "-1-" .. #c.cells - 1 - c.df .. "=" .. c.df
    elseif w == "p" or w == "p-value" then
      local c = chi(r, d, s, m)
      local v, cut = ptext(c.p, m)
      return "p=P(\\chi^2_{" .. c.df .. "}\\ge " .. N(c.x, m, 3) .. ")" .. W.rel(cut) .. v
    elseif w == "aic" then return "\\text{AIC}=2k-2\\ln L\\approx 2\\cdot " .. r.k .. "-2\\cdot " .. W.neg(N(r.loglik, m)) .. "\\approx " .. N(r.aic, m)
    elseif w == "D" then
      local D0, at = A.ks(r.d, s)
      return "D=\\max_x|F_n(x)-F(x)|\\approx " .. N(D0, m, 4) .. "\\text{ " .. (m.de and "bei" or "at") .. " }x=" .. N(at, m)
    end
    for _, p in ipairs(r.params) do if p[1] == w then
      local a, b = rule[r.name] and rule[r.name][w], nil
      if m.method and trim(m.method) == "moments" and r.name ~= "normal" then a = nil end
      if type(a) == "function" then a, b = a(s, m, r) end
      local v, cut = nr(p[2], m, 4)
      local h = ("\\hat{" .. sym(r, w) .. "}"):gsub("\\hat{x_{\\min}}", "\\hat{x}_{\\min}")
      return h .. (a and "=" .. a or "") .. (b and (select(2, nr(s.mean, m, 4)) and "\\approx " or "=") .. b or "") .. W.rel(cut) .. v
    end end
    if w == "parameters" then return params(r, m) end
    local v, cut = show(r, d, s, m, w)
    local t = ({ loglik = "\\ln L", bic = "\\text{BIC}", ["p D"] = "p", mean = "E(X)", sd = "\\sigma(X)", n = "n" })[w] or w:match("^P") and w:gsub("<=", "\\le "):gsub(">=", "\\ge ") or w:match("^quantile") and "x_{" .. W.raw(plain(w:match("%s(.+)$")), m) .. "}" or w
    return t .. W.rel(cut) .. v
  end)
end
return Y
