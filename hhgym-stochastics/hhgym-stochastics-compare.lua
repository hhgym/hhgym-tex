-- hhgym-stochastics-compare.lua -- Bibliothek compare: Stichproben vergleichen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Tests in hhgym-base-samples.lua, Daten wie in hhgym-stochastics-data.lua, Bild ueber F.testplot.
local Y = {}
local M = require("hhgym-stochastics")
local L = require("hhgym-stochastics-distributions")
local F = require("hhgym-stochastics-inference")
local X = require("hhgym-stochastics-data")
local K = require("hhgym-base")
local P = require("hhgym-base-probability")
local Q = require("hhgym-base-rational")
local C = require("hhgym-base-samples")
local D = require("hhgym-base-draw")
local G = require("hhgym-base-plot")
local U, T, W = L.tools, F.tools, X.tools
local warn = M.warn
local max, min, abs, floor, sqrt, inf = math.max, math.min, math.abs, math.floor, math.sqrt, math.huge
local strip, trim, list, bool, num = K.stripbraces, K.trim, P.list, K.bool, G.num
local N, nr, plain, raw, rel, neg = W.N, W.nr, W.plain, W.raw, W.rel, W.neg
local function stop(s) error(s, 0) end
local function tx(s) return "\\text{" .. s .. "}" end

------------------------------------------------------------------------
-- 1. Angaben
------------------------------------------------------------------------
local extra = D.set("test;side;alpha;difference;method;correction;sigma;samples;n;mean;sd;k;decision;bar width;level;connect;level labels;grand")
-- ohne Datensaetze: samples={{..},{..}} oder Kennzahlen n, mean, sd, k
extra.free = function(m) return m.samples or type(m.n) == "string" end
local function values(s, what)
  local V = {}
  for i, e in ipairs(list(s)) do V[i] = plain(e) or stop(what .. ": '" .. e .. "' ist keine Zahl") end
  return V
end
local function letter(i) return string.char(64 + i) end
local function read(q)
  local E, m = W.read(q, extra)
  local S, name = {}, {}
  local want = type(m.names) == "string" and list(m.names) or {}
  if m.samples then
    for i, e in ipairs(list(strip(m.samples))) do S[i] = values(e, "samples") end
    if #S == 0 then stop("samples ist leer") end
  elseif extra.free(m) and #E == 0 then
    local n = values(m.n, "n")
    local a, b, c = type(m.mean) == "string" and values(m.mean, "mean"), type(m.sd) == "string" and values(m.sd, "sd"), type(m.k) == "string" and values(m.k, "k")
    for i, x in ipairs(n) do S[i] = { n = x, mean = a and a[i], sd = b and b[i], k = c and c[i] } end
  else
    for i, d in ipairs(E) do
      if d.kind == "pairs" then S[#S + 1], S[#S + 2] = d.PX, d.PY name[#S - 1], name[#S] = d.xname, d.yname
      elseif d.kind == "text" and d.X and #E == 1 then stop("der Vergleich braucht Zahlen")
      else
        local s = W.sample(d, "der Vergleich")
        if d.X then S[#S + 1] = d.X else S[#S + 1] = require("hhgym-base-fit").points(s) end
        name[#S] = d.name ~= "" and d.name or d.xname
      end
    end
  end
  for i in ipairs(S) do name[i] = want[i] and strip(want[i]) or name[i] or letter(i) end
  m.kind = m.test and trim(strip(m.test)) or #S > 2 and "anova" or "welch"
  if m.kind == "f" or m.kind == "F" then m.kind = "variance" end
  local function opt(k) if m[k] == nil then return nil end return plain(m[k]) or stop(k .. "=" .. tostring(m[k]) .. " ist keine Zahl") end
  local R = C.test(m.kind, S, { side = m.side and trim(m.side), alpha = opt("alpha"), delta = opt("difference"), method = m.method and trim(m.method),
    correction = m.correction == nil or bool(m.correction, true), sigma = type(m.sigma) == "string" and values(m.sigma, "sigma") or nil })
  R.S, R.names = S, name
  return R, m
end
local function pt(p, m) return U.prob(Q.float(p), { format = m.format, digits = m.digits, de = m.de }) end

------------------------------------------------------------------------
-- 2. Texte
------------------------------------------------------------------------
local symbol = { z = "z", t = "t", welch = "t", paired = "t", variance = "F", proportions = "z", correlation = "t", sign = "V", wilcoxon = "W", mannwhitney = "U", anova = "F", kruskal = "H" }
local function lead(R) return (R.exact == false) and "z" or symbol[R.kind] end
local function idx(R, i, s) return s .. "_{" .. tx(W.outside(R.names[i])) .. "}" end
local function hypotheses(R, m)
  local k, r0, r1 = R.kind, "=", "\\ne "
  if R.side == "right" then r0, r1 = "\\le ", ">" elseif R.side == "left" then r0, r1 = "\\ge ", "<" end
  local a, b
  local function pair(u, v) return "H_0\\colon " .. u .. r0 .. v .. ",\\quad H_1\\colon " .. u .. r1 .. v end
  local dl = N(R.delta, m)
  if k == "z" or k == "t" or k == "welch" then
    a, b = idx(R, 1, "\\mu"), idx(R, 2, "\\mu")
    if R.delta ~= 0 then return pair(a .. "-" .. b, dl) end
    return pair(a, b)
  elseif k == "paired" then return pair("\\mu_D", dl)
  elseif k == "variance" then return pair(idx(R, 1, "\\sigma^2"), idx(R, 2, "\\sigma^2"))
  elseif k == "proportions" then return pair(idx(R, 1, "p"), idx(R, 2, "p"))
  elseif k == "correlation" then return pair("\\varrho", "0")
  elseif k == "sign" or k == "wilcoxon" then return pair("\\tilde\\mu_D", dl)
  elseif k == "mannwhitney" then
    return R.side == "two" and tx(m.de and "$H_0$: Beide Verteilungen stimmen überein." or "$H_0$: Both distributions are equal.")
      or tx("$H_0$: " .. (m.de and "Werte aus " .. W.outside(R.names[1]) .. " sind nicht im Mittel " .. (R.side == "right" and "größer" or "kleiner") .. " als Werte aus " .. W.outside(R.names[2]) .. "."
        or "Values of " .. W.outside(R.names[1]) .. " do not tend to be " .. (R.side == "right" and "greater" or "smaller") .. " than values of " .. W.outside(R.names[2]) .. "."))
  end
  local t = {}
  if k == "anova" then
    for i = 1, #R.g do t[i] = idx(R, i, "\\mu") end
    if #t > 4 then t = { t[1], t[2], "\\dots", t[#t] } end
    return "H_0\\colon " .. table.concat(t, "=")
  end
  return tx(m.de and "$H_0$: Alle Verteilungen stimmen überein." or "$H_0$: All distributions are equal.")
end
local function reference(R, m)              -- Verteilung der Pruefgroesse unter H0
  local k = R.kind
  if R.exact == false or k == "z" or k == "proportions" then return "N(0;\\,1)" end
  if k == "sign" then return "B(" .. R.n .. ";\\," .. N(0.5, m) .. ")" end
  if k == "anova" or k == "variance" then return "F_{" .. raw(R.df, m) .. (m.de and ";\\," or ",\\,") .. raw(R.df2, m) .. "}" end
  if k == "kruskal" then return "\\chi^2_{" .. R.df .. "}" end
  if k == "wilcoxon" then return "W_{" .. R.n .. "}" end
  if k == "mannwhitney" then return "U_{" .. R.n1 .. (m.de and ";\\," or ",\\,") .. R.n2 .. "}" end
  return "t_{" .. N(R.df, m) .. "}"
end
local function region(R, m)
  local s, a, b = lead(R), R.lo and N(R.lo, m, 4), R.hi and N(R.hi, m, 4)
  if not a and not b then return nil end
  local o = tx(m.de and " oder " or " or ")
  return a and b and s .. "\\le " .. a .. o .. s .. "\\ge " .. b or a and s .. "\\le " .. a or s .. "\\ge " .. b
end

------------------------------------------------------------------------
-- 3. Bilder und Tabellen
------------------------------------------------------------------------
function Y.draw_test(R, m, o)
  local s = lead(R)
  R.symbol, R.variable = s:lower() == s and s or s:lower(), s
  R.legend = "$" .. reference(R, m) .. "$"
  F.testplot(R, m, o)
end
-- Mittelwerte mit Vertrauensbereichen, dazu die einzelnen Werte
function Y.draw_groups(R, m, o)
  local V = require("hhgym-base-distributions")
  local lv = m.level and plain(m.level) or 0.95
  if lv <= 0 or lv >= 1 then stop("level muss zwischen 0 und 1 liegen") end
  local A, a, b = {}, inf, -inf
  local mean, xt, xl = {}, {}, {}
  local points = bool(m.points, true)
  for i, S in ipairs(R.S) do
    local g = C.stats(S)
    if not g.mean or not g.sd then stop("\\stochComparePlot braucht Werte oder n, mean und sd") end
    local h = g.n > 1 and V.new("student", "df=" .. string.format("%.17g", g.n - 1), stop):quantile((1 + lv) / 2) * g.sd / sqrt(g.n) or 0
    a, b = min(a, g.mean - h), max(b, g.mean + h)
    local col = T.color(m, i)
    if points and #S > 0 then
      -- gleiche Werte nebeneinander
      local H = {}
      for _, x in ipairs(S) do
        local k = (H[x] or 0) + 1 H[x] = k
        A[#A + 1] = "\\fill[stoch group point, " .. col .. "] (axis cs:" .. num(i - 0.22 + (k % 2 == 0 and 1 or -1) * (k // 2) * 0.05) .. "," .. num(x) .. ") circle[radius=1.5pt];"
        a, b = min(a, x), max(b, x)
      end
    end
    A[#A + 1] = "\\draw[stoch group interval, " .. col .. "] (axis cs:" .. i .. "," .. num(g.mean - h) .. ") -- (axis cs:" .. i .. "," .. num(g.mean + h) .. ");"
    A[#A + 1] = "\\fill[stoch group mean, " .. col .. "] (axis cs:" .. i .. "," .. num(g.mean) .. ") circle[radius=2.4pt];"
    if bool(m.numbers, true) then A[#A + 1] = "\\node[stoch group number] at (axis cs:" .. i .. "," .. num(g.mean) .. ") {$" .. N(g.mean, m) .. "$};" end
    mean[i] = "(axis cs:" .. i .. "," .. num(g.mean) .. ")"
    xt[i], xl[i] = tostring(i), "{" .. W.outside(R.names[i]) .. "}"
  end
  if bool(m.connect, false) then table.insert(A, 1, "\\draw[stoch group line] " .. table.concat(mean, " -- ") .. ";") end
  if bool(m.grand, false) then
    local n, s = 0, 0
    for _, S in ipairs(R.S) do local g = C.stats(S) n, s = n + g.n, s + g.n * g.mean end
    table.insert(A, 1, "\\draw[stoch group line] (axis cs:0.4," .. num(s / n) .. ") -- (axis cs:" .. num(#R.S + 0.6) .. "," .. num(s / n) .. ") node[stoch group number, anchor=south east] {$" .. N(s / n, m) .. "$};")
  end
  local w = b > a and b - a or 1
  a, b = a - 0.08 * w, b + 0.08 * w
  local opt = { "stoch axis", "xmin=0.4", "xmax=" .. num(#R.S + 0.6), "ymin=" .. num(a), "ymax=" .. num(b), "width=" .. K.fmt(min(14, 2.5 + 2.2 * #R.S), 2) .. "cm",
    "x axis line style={-}", "xtick={" .. table.concat(xt, ",") .. "}", "xticklabels={" .. table.concat(xl, ",") .. "}", "xtick style={draw=none}", "ylabel={$x$}" }
  T.ticks(opt, m, "y", a, b, 6)
  T.axis(o, opt, A, m)
end
-- Tafel der Varianzanalyse, Raenge oder Unterschiede
function Y.draw_table(R, m, o)
  local de, k = m.de, R.kind
  local gaps = M.gapper(m)
  local Z, breaks = {}, {}
  local function g(s) return gaps.slot(s, false) end
  if k == "anova" then
    Z[1] = { "", "SS", "\\text{df}", "MS", "F", "p" }
    Z[2] = { tx(de and "zwischen den Gruppen" or "between groups"), g(N(R.ssb, m)), g(raw(R.df, m)), g(N(R.msb, m)), g(N(R.x, m, 4)), g((pt(R.pvalue, m))) }
    Z[3] = { tx(de and "innerhalb der Gruppen" or "within groups"), g(N(R.ssw, m)), g(raw(R.df2, m)), g(N(R.msw, m)), "", "" }
    Z[4] = { tx(de and "gesamt" or "total"), g(N(R.sst, m)), g(raw(R.df + R.df2, m)), "", "", "" }
    breaks[4] = true
  elseif k == "mannwhitney" or k == "kruskal" then
    local n = 0
    for i in ipairs(R.S) do
      local r1, r2 = { "x_{" .. tx(W.outside(R.names[i])) .. "}" }, { tx(de and "Rang" or "rank") }
      local I = {}
      for j = 1, #R.S[i] do I[j] = j end
      table.sort(I, function(a, b) return R.ranks[i][a] < R.ranks[i][b] or R.ranks[i][a] == R.ranks[i][b] and a < b end)
      for c, j in ipairs(I) do r1[c + 1], r2[c + 1] = raw(R.S[i][j], m), g(raw(R.ranks[i][j], m)) end
      n = max(n, #I)
      r2.sum = g(raw(R.R[i], m))
      Z[#Z + 1], Z[#Z + 2] = r1, r2
      if i > 1 then breaks[#Z - 1] = true end
    end
    for i, r in ipairs(Z) do for c = #r + 1, n + 1 do r[c] = "" end r[n + 2] = r.sum or i == 1 and tx(de and "Summe" or "sum") or "" end
  elseif R.D then
    local A, B = R.S[1], R.S[2]
    local a, b, d, r = { "x_{" .. tx(W.outside(R.names[1])) .. "}" }, B and { "x_{" .. tx(W.outside(R.names[2])) .. "}" }, { "d" }, k ~= "paired" and { k == "sign" and tx(de and "Vorzeichen" or "sign") or tx(de and "Rang von $|d|$" or "rank of $|d|$") }
    for i, x in ipairs(A) do
      a[i + 1] = raw(x, m)
      if b then b[i + 1] = raw(B[i], m) end
      d[i + 1] = g(raw(R.D[i], m))
      if r then
        local s = R.D[i] > 0 and "+" or "-"
        r[i + 1] = R.D[i] == 0 and tx("--") or k == "sign" and g(s) or g(raw(R.ranks[i], m) .. "\\,(" .. s .. ")")
      end
    end
    Z[1] = a
    if b then Z[2] = b end
    Z[#Z + 1] = d
    if r then Z[#Z + 1] = r end
  else
    -- Kennzahlen der Stichproben
    if k == "proportions" then
      Z[1] = { "", "n", "k", "h" }
      for i, e in ipairs(R.g) do Z[i + 1] = { tx(W.outside(R.names[i])), raw(e.n, m), raw(e.k, m), g((pt(e.k / e.n, m))) } end
    else
      Z[1] = { "", "n", "\\overline{x}", "s" }
      for i, S in ipairs(R.S) do local e = C.stats(S) Z[i + 1] = { tx(W.outside(R.names[i])), raw(e.n, m), e.mean and g(N(e.mean, m)) or tx("--"), e.sd and g(N(e.sd, m)) or tx("--") } end
    end
  end
  gaps.choose()
  for _, r in ipairs(Z) do for j, v in ipairs(r) do if type(v) == "function" then r[j] = v() end end end
  if m.orientation == "vertical" and k ~= "anova" then
    local H = {}
    for j = 1, #Z[1] do H[j] = {} for i = 1, #Z do H[j][i] = Z[i][j] end end
    Z, breaks = H, R.R and { [#H] = true } or {}
  end
  U.gridtable(Z, m, o, { even = k == "mannwhitney" or k == "kruskal" or R.D ~= nil and m.orientation ~= "vertical", breaks = breaks })
end
function Y.run(q)
  D.movable(q, warn)
  local o = D.output("stoch")
  local ok, why = pcall(function()
    local R, m = read(q)
    o.name = type(m.name) == "string" and m.name or "stoch"
    local free = q.cmd == "table"
    if free then o:emit("\\begin{scope}[" .. m.rest .. "]") end
    Y["draw_" .. q.cmd](R, m, o)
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
-- 4. Werte und Rechnungen
------------------------------------------------------------------------
local value = {
  statistic = function(R) return R.x end, ["p-value"] = function(R) return R.pvalue end, df = function(R) return R.df end, df2 = function(R) return R.df2 end,
  difference = function(R) return R.diff end, se = function(R) return R.se end, pooled = function(R) return R.pooled end, r = function(R) return R.r end,
  lower = function(R) return R.lo end, upper = function(R) return R.hi end, eta = function(R) return R.eta end, plus = function(R) return R.plus end, minus = function(R) return R.minus end,
  U1 = function(R) return R.u1 end, U2 = function(R) return R.u2 end, ssb = function(R) return R.ssb end, ssw = function(R) return R.ssw end, sst = function(R) return R.sst end,
  msb = function(R) return R.msb end, msw = function(R) return R.msw end, W = function(R) return R.kind == "wilcoxon" and R.w or nil end,
  d = function(R)                -- Effektstaerke nach Cohen
    if R.kind == "paired" then return R.diff / R.sd end
    local a, b = R.g and R.g[1], R.g and R.g[2]
    if #R.S ~= 2 or not a or not a.sd or not b.sd then return nil end
    return (a.mean - b.mean) / sqrt(((a.n - 1) * a.sd ^ 2 + (b.n - 1) * b.sd ^ 2) / (a.n + b.n - 2))
  end,
}
value.p = value["p-value"]
local function answer(q, f)
  local ok, s = pcall(function()
    local R, m = read(q)
    if m.rest ~= "" then warn("unbekannte Option: " .. m.rest) end
    return f(R, m, trim(strip(q.expr or "")))
  end)
  if not ok then warn(tostring(s)) return q.raw and "0" or "\\text{??}" end
  return s
end
local function text(R, m, w)
  if w == "hypotheses" then return hypotheses(R, m) end
  if w == "distribution" then return reference(R, m) end
  if w == "region" then return region(R, m) or "\\emptyset" end
  if w == "decision" then return tx(T.decision(R, m)) end
  if w == "interval" then
    local i = R.interval or stop("ein Vertrauensbereich gehoert zu z, t, welch, paired und proportions")
    return "[" .. N(i[1], m, 4) .. (m.de and ";\\," or ",\\,") .. N(i[2], m, 4) .. "]"
  end
end
function Y.value(q)
  return answer(q, function(R, m, w)
    local s = not q.raw and text(R, m, w)
    if s then return s end
    local f = value[w] or stop("'" .. w .. "' unbekannt (hypotheses, statistic, p-value, df, df2, region, decision, interval, distribution, difference, se, pooled, d, eta, r, plus, minus, U1, U2, ..)")
    local x = f(R) or stop("'" .. w .. "' gibt es bei test=" .. R.kind .. " nicht")
    if q.raw then return string.format("%.15g", x) end
    if w == "p" or w == "p-value" then return (pt(x, m)) end
    return N(x, m, x == floor(x) and 0 or 4)
  end)
end
local function statistic(R, m)
  local k, g = R.kind, R.g
  local function fin(s) local v, cut = nr(R.x, m, 4) return s .. rel(cut) .. v end
  local function sq(x) return neg(N(x, m, 4)) .. "^2" end
  local d0 = R.delta ~= 0 and "-" .. neg(N(R.delta, m)) or ""
  local function dm() return N(g[1].mean, m, 4) .. "-" .. neg(N(g[2].mean, m, 4)) .. d0 end
  local h0 = R.delta ~= 0 and "-\\delta_0" or ""
  if k == "z" then
    return fin("z=\\frac{\\overline{x}_1-\\overline{x}_2" .. h0 .. "}{\\sqrt{\\frac{\\sigma_1^2}{n_1}+\\frac{\\sigma_2^2}{n_2}}}\\approx\\frac{" .. dm() .. "}{\\sqrt{\\frac{" .. sq(R.s1) .. "}{" .. raw(g[1].n, m) .. "}+\\frac{" .. sq(R.s2) .. "}{" .. raw(g[2].n, m) .. "}}}")
  elseif k == "welch" then
    return fin("t=\\frac{\\overline{x}_1-\\overline{x}_2" .. h0 .. "}{\\sqrt{\\frac{s_1^2}{n_1}+\\frac{s_2^2}{n_2}}}\\approx\\frac{" .. dm() .. "}{\\sqrt{\\frac{" .. sq(g[1].sd) .. "}{" .. raw(g[1].n, m) .. "}+\\frac{" .. sq(g[2].sd) .. "}{" .. raw(g[2].n, m) .. "}}}")
  elseif k == "t" then
    return fin("t=\\frac{\\overline{x}_1-\\overline{x}_2" .. h0 .. "}{s_p\\sqrt{\\frac{1}{n_1}+\\frac{1}{n_2}}}\\approx\\frac{" .. dm() .. "}{" .. N(R.pooled, m, 4) .. "\\cdot\\sqrt{\\frac{1}{" .. raw(g[1].n, m) .. "}+\\frac{1}{" .. raw(g[2].n, m) .. "}}}")
  elseif k == "paired" then
    return fin("t=\\frac{\\overline{d}" .. h0 .. "}{s_D/\\sqrt{n}}\\approx\\frac{" .. N(R.diff, m, 4) .. d0 .. "}{" .. N(R.sd, m, 4) .. "/\\sqrt{" .. R.n .. "}}")
  elseif k == "variance" then return fin("F=\\frac{s_1^2}{s_2^2}\\approx\\frac{" .. sq(g[1].sd) .. "}{" .. sq(g[2].sd) .. "}")
  elseif k == "proportions" then
    local p = N(R.p, m, 4)
    return fin("z=\\frac{h_1-h_2}{\\sqrt{h(1-h)\\left(\\frac{1}{n_1}+\\frac{1}{n_2}\\right)}}\\approx\\frac{" .. N(R.p1, m, 4) .. "-" .. N(R.p2, m, 4) .. "}{\\sqrt{" .. p .. "\\cdot " .. N(1 - R.p, m, 4) .. "\\cdot\\left(\\frac{1}{" .. raw(g[1].n, m) .. "}+\\frac{1}{" .. raw(g[2].n, m) .. "}\\right)}}")
  elseif k == "correlation" then return fin("t=r\\sqrt{\\frac{n-2}{1-r^2}}\\approx " .. N(R.r, m, 4) .. "\\cdot\\sqrt{\\frac{" .. R.n - 2 .. "}{1-" .. sq(R.r) .. "}}")
  elseif k == "sign" then return "V=" .. R.plus .. tx(m.de and " positive von " or " positive out of ") .. R.n
  elseif k == "wilcoxon" then
    local t = {}
    for i, d in ipairs(R.D) do if d > 0 then t[#t + 1] = raw(R.ranks[i], m) end end
    local s = "W=" .. (#t > 1 and W.dotted(t, "+", m.terms and plain(m.terms) or 8) .. "=" or "") .. raw(R.w, m)
    if R.exact then return s end
    return s .. ",\\quad " .. fin("z=\\frac{W-\\frac{n(n+1)}{4}" .. "}{\\sigma_W}" .. (R.x ~= 0 and "\\approx\\frac{" .. raw(R.w, m) .. "-" .. raw(R.mu, m) .. (R.w ~= R.mu and abs(abs(R.x) * R.sd - abs(R.w - R.mu)) > 1e-9 and (R.w > R.mu and "-" or "+") .. N(0.5, m) or "") .. "}{" .. N(R.sd, m, 4) .. "}" or ""))
  elseif k == "mannwhitney" then
    local s = "U=R_1-\\frac{n_1(n_1+1)}{2}=" .. raw(R.R[1], m) .. "-\\frac{" .. R.n1 .. "\\cdot " .. R.n1 + 1 .. "}{2}=" .. raw(R.w, m)
    if R.exact then return s end
    return s .. ",\\quad " .. fin("z=\\frac{U-\\frac{n_1n_2}{2}}{\\sigma_U}" .. (R.x ~= 0 and "\\approx\\frac{" .. raw(R.w, m) .. "-" .. raw(R.mu, m) .. (abs(abs(R.x) * R.sd - abs(R.w - R.mu)) > 1e-9 and (R.w > R.mu and "-" or "+") .. N(0.5, m) or "") .. "}{" .. N(R.sd, m, 4) .. "}" or ""))
  elseif k == "anova" then
    return fin("F=\\frac{SS_Z/(k-1)}{SS_I/(n-k)}\\approx\\frac{" .. N(R.ssb, m) .. "/" .. R.df .. "}{" .. N(R.ssw, m) .. "/" .. R.df2 .. "}"):gsub("SS_Z", m.de and "SS_Z" or "SS_B"):gsub("SS_I", m.de and "SS_I" or "SS_W")
  end
  local t = {}
  for i, r in ipairs(R.R) do t[i] = "\\frac{" .. (raw(r, m)) .. "^2}{" .. #R.S[i] .. "}" end
  local s = "H=\\frac{12}{n(n+1)}\\sum\\frac{R_i^2}{n_i}-3(n+1)=\\frac{12}{" .. R.n .. "\\cdot " .. R.n + 1 .. "}\\left(" .. W.dotted(t, "+", m.terms and plain(m.terms) or 5) .. "\\right)-3\\cdot " .. R.n + 1
  if R.ties > 0 then
    return s .. "\\approx " .. N(R.raw, m, 4) .. ",\\quad " .. fin("H'=\\frac{H}{1-\\frac{\\sum(t^3-t)}{n^3-n}}\\approx\\frac{" .. N(R.raw, m, 4) .. "}{" .. N(R.correct, m, 4) .. "}")
  end
  return fin(s)
end
function Y.formula(q)
  return answer(q, function(R, m, w)
    if w == "statistic" then return (statistic(R, m)) end
    if w == "p" or w == "p-value" then
      local l = lead(R)
      local low, up = R.null:cdf(R.x), R.null.points and R.null:sf(R.x - 1e-6) or R.null.discrete and R.null:sf(R.x - 1) or R.null:sf(R.x)
      local right = R.side == "right" or R.side == "two" and up <= low
      local v, cut = pt(R.pvalue, m)
      return "p" .. tx(m.de and "-Wert" or "-value") .. "=" .. (R.side == "two" and "2\\cdot " or "") .. "P(" .. l:upper() .. (right and "\\ge " or "\\le ") .. N(R.x, m, 4) .. ")" .. (R.side == "two" and rel(cut) or rel(cut)) .. v
        .. (R.rejected and "\\le " or ">") .. (pt(R.level, m))
    elseif w == "pooled" then
      if R.kind ~= "t" then stop("pooled gehoert zu test=t") end
      local a, b = R.g[1], R.g[2]
      return "s_p=\\sqrt{\\frac{(n_1-1)s_1^2+(n_2-1)s_2^2}{n_1+n_2-2}}\\approx\\sqrt{\\frac{" .. raw(a.n - 1, m) .. "\\cdot " .. N(a.sd, m, 4) .. "^2+" .. raw(b.n - 1, m) .. "\\cdot " .. N(b.sd, m, 4) .. "^2}{" .. raw(a.n + b.n - 2, m) .. "}}\\approx " .. N(R.pooled, m, 4)
    elseif w == "interval" then
      local i = R.interval or stop("ein Vertrauensbereich gehoert zu z, t, welch, paired und proportions")
      local c = N((i[1] + i[2]) / 2, m, 4)
      return c .. "\\pm " .. N(i.q, m, 4) .. "\\cdot " .. N((i[2] - i[1]) / 2 / i.q, m, 4) .. "\\approx " .. text(R, m, w)
    elseif w == "df" and R.kind == "welch" then
      return "\\text{df}=\\frac{\\left(\\frac{s_1^2}{n_1}+\\frac{s_2^2}{n_2}\\right)^2}{\\frac{(s_1^2/n_1)^2}{n_1-1}+\\frac{(s_2^2/n_2)^2}{n_2-1}}\\approx " .. N(R.df, m)
    elseif w == "eta" then
      if not R.eta then stop("eta gehoert zu test=anova") end
      return "\\eta^2=\\frac{SS_" .. (m.de and "Z" or "B") .. "}{SS}\\approx\\frac{" .. N(R.ssb, m) .. "}{" .. N(R.sst, m) .. "}\\approx " .. N(R.eta, m, 4)
    end
    local s = text(R, m, w)
    if s then return s end
    local f = value[w] or stop("\\stochCompareFormula: '" .. w .. "' unbekannt (statistic, p-value, pooled, interval, df, eta, hypotheses, region, decision)")
    local x = f(R) or stop("'" .. w .. "' gibt es bei test=" .. R.kind .. " nicht")
    local v, cut = nr(x, m, x == floor(x) and 0 or 4)
    return (({ df = "\\text{df}", d = "d", r = "r" })[w] or tx(w)) .. rel(cut) .. v
  end)
end
return Y
