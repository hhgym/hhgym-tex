-- hhgym-numerics-errors.lua -- numerische Ableitungen und Rundungsfehler
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Gerechnet wird in hhgym-base-floating.lua. Eine Angabe heisst zum Beispiel "central, f=sin(x),
-- at=1, h=0.5" (Ableitung), "f=x^2, at=2, error=0.1" (Fehlerfortpflanzung) oder
-- "f=x^2-x, at=2.13, precision=3" (Rechnen mit gerundeten Zahlen).
return function(T)
local K, D, M, B, R, warn = T.K, T.D, T.M, T.B, T.R, T.warn
local F = require("hhgym-base-floating")
local max, min, abs, floor, huge = math.max, math.min, math.abs, math.floor, math.huge
local m_ = T.math
local function finite(x) return type(x) == "number" and x == x and abs(x) < huge end
local function conv(s, z) return T.number(s, z) end
local function list(v) local L = {} for _, s in ipairs(K.splittop(K.stripbraces(v))) do s = K.trim(s) if s ~= "" then L[#L + 1] = K.stripbraces(s) end end return L end
local function numbers(v) return R.list("{" .. K.stripbraces(v) .. "}", conv) end
local function log10(x) return math.log(x, 10) end
local function eq(exact) return exact and "=" or "\\approx " end
local function isnull(e, v) return e <= 2e-15 * max(1, abs(v)) end
-- Zahl kurz, negative in Klammern
local function par(v, d, lang) local s = T.short(v, d, lang) return v < 0 and "(" .. s .. ")" or s end
-- p geltende Stellen, ohne Nullen am Ende
local function sig(v, p, lang)
  if v == 0 then return "0" end
  if not finite(v) then return "\\text{--}" end
  local s, e = ("%." .. p - 1 .. "e"):format(v):match("^(.-)e(.*)$")
  e = tonumber(e)
  local function dot(z) return lang == "en" and z or (z:gsub("%.", function() return "{,}" end)) end
  local function strip(z) return z:find("%.") and z:gsub("0+$", ""):gsub("%.$", "") or z end
  if e < -4 or e >= 7 then return dot((strip(s))) .. "\\cdot 10^{" .. e .. "}" end
  return dot((strip(("%." .. max(0, p - 1 - e) .. "f"):format(tonumber(s .. "e" .. e)))))
end
local function error_tex(e, v, lang) return isnull(e, v) and "0" or T.sci(e, 1, lang) end

------------------------------------------------------------------------
-- Angabe lesen
------------------------------------------------------------------------
local kinds = { forward = { "vorwärts", "forward" }, backward = { "rückwärts", "backward" }, central = { "zentral", "central" },
  ["five point"] = { "Fünf-Punkte-Formel", "five-point formula" }, second = { "zweite Ableitung", "second derivative" } }
local keys = D.set("f;g;at;y;h;n;error;y error;relative;precision;values;order;method;from;to;parts")
local function title(P, C) return kinds[P.kind][C.lang == "de" and 1 or 2] end
function T.iserrors(spec)
  local p = K.parse(spec)
  if p.map.precision or p.map.error or p.map.h and p.map.h ~= true then return true end
  for _, it in ipairs(p.order) do if it.v == nil and kinds[it.k] then return true end end
  return false
end
local function read(spec, what, need)
  local p = K.parse(spec)
  local m, kind = p.map, nil
  for _, it in ipairs(p.order) do
    if it.v == nil and kinds[it.k] then kind = it.k
    elseif it.v == nil and (it.k == "kahan" or it.k == "sorted" or it.k == "plain") then m.method = it.k
    elseif not keys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end
  end
  local P = { m = m, kind = kind or "forward" }
  local function term(s, two)
    local t, err = M.parse(s, "x", two and "y" or nil)
    if not t then warn(err) t = M.parse("x^2") end
    return t
  end
  if need ~= false or m.f then
    if m.f == nil then warn(what .. ": f=... fehlt, es gilt f=x^2") end
    P.two = m.y ~= nil
    P.t = term(m.f or "x^2", P.two)
    P.f = M.compile(P.t)
    P.x, P.y = T.number(m.at, 1), T.number(m.y, 0)
  end
  P.precision = T.int(m.precision, 4, 1, 14)
  return P
end
local memo = {}
local function derivative(spec, what)
  local P = memo[spec]
  if P then return P end
  P = read(spec, what)
  P.h = abs(T.number(P.m.h, 0.5))
  if P.h == 0 then warn(what .. ": h darf nicht 0 sein") P.h = 0.5 end
  if P.m.precision then local f, k = P.f, P.precision P.plain = f P.f = function(x) return F.round(f(x), k) end end
  P.dt = M.diff(P.t)
  if P.kind == "second" then P.dt = M.diff(P.dt) end
  P.exact = M.compile(P.dt)(P.x)
  P.v = F.quotient[P.kind](P.f, P.x, P.h)
  if not finite(P.exact) then warn(what .. ": f ist an der Stelle at nicht ableitbar") end
  if not finite(P.v) then warn(what .. ": f ist an einer der Stellen nicht definiert") end
  memo[spec] = P
  return P
end
local function dname(P) return P.kind == "second" and "f''" or "f'" end

------------------------------------------------------------------------
-- Differenzenquotient: Bild
------------------------------------------------------------------------
local ends = { forward = { 0, 1 }, backward = { -1, 0 }, central = { -1, 1 } }
T.known.numDerivative = "domain;range;width;height;ticks;y ticks;grid;tangent;triangle;labels;drops;with;names;legend;graph label;pos;dist;digits;statement"
T.cmd.numDerivative = function(_, m, C, a)
  local P = derivative(a[1], "numDerivative")
  local L = { P }
  for _, s in ipairs(type(m.with) == "string" and list(m.with) or {}) do L[#L + 1] = derivative(a[1] .. "," .. s, "numDerivative") end
  for i = #L, 1, -1 do
    if not ends[L[i].kind] then warn("numDerivative: ein Bild gibt es zu forward, backward und central") table.remove(L, i) end
  end
  if #L == 0 then return end
  local f, x, h = P.plain or P.f, P.x, P.h
  local n, d, o = #L, T.int(m.digits, 3, 0, 12), C.o
  local place = T.places(m)
  -- Fenster
  local lo, hi = x, x
  for _, p in ipairs(L) do local e = ends[p.kind] lo, hi = min(lo, p.x + e[1] * p.h), max(hi, p.x + e[2] * p.h) end
  local pad = max(0.6 * (hi - lo), 1e-9)
  local x1, x2 = R.range(m.domain, conv)
  if not x1 or x1 == x2 then x1, x2 = lo - pad, hi + pad end
  local y1, y2 = R.range(m.range, conv)
  if not y1 or y1 == y2 then
    y1, y2 = huge, -huge
    for i = 0, 100 do local y = f(x1 + (x2 - x1) * i / 100) if finite(y) then y1, y2 = min(y1, y), max(y2, y) end end
    if y1 > y2 then y1, y2 = -1, 1 end
    if y1 == y2 then y1, y2 = y1 - 1, y2 + 1 end
    local q = 0.12 * (y2 - y1)
    if y1 > 0 and y1 < 0.6 * (y2 - y1) then y1 = 0 else y1 = y1 - q end
    if y2 < 0 and -y2 < 0.6 * (y2 - y1) then y2 = 0 else y2 = y2 + q end
  end
  local V = T.view(x1, x2, y1, y2, 0, 0, max(1, R.num(m.width, 8)), max(1, R.num(m.height, 5)))
  -- Beschriftung der Stellen auf der x-Achse, davor Platz bei den Zahlen
  local free, marks = T.slots(), {}
  local labels = K.bool(m.labels, true)
  local seen = {}
  local function mark(u, s) if not seen[s] then seen[s] = true marks[#marks + 1] = { u, s } end end
  mark(x, "x")
  for _, p in ipairs(L) do
    local e = ends[p.kind]
    if e[1] < 0 then mark(p.x - p.h, "x-h") end
    if e[2] > 0 then mark(p.x + p.h, "x+h") end
  end
  if labels then for _, q in ipairs(marks) do free(V:p(q[1], 0)[1], B.width(q[2]) + 0.15) end end
  local _, oy = T.axes(C, V, { xticks = m.ticks, yticks = m["y ticks"], grid = K.bool(m.grid, false), free = labels and function(X) return free(X, 0.35, true) end or nil })
  T.clip(C, V, function()
    T.graph(C, V, f, "num graph")
    if K.bool(m.tangent, true) and finite(P.exact) then
      local g = function(u) return f(x) + P.exact * (u - x) end
      o:line("num tangent", V:p(x1, g(x1)), V:p(x2, g(x2)))
    end
  end)
  if m["graph label"] then
    local s = m["graph label"]
    T.graphlabel(C, V, f, s == true and "$f$" or s, place("f"))
  end
  for i, p in ipairs(L) do
    local e = ends[p.kind]
    local u, w = p.x + e[1] * p.h, p.x + e[2] * p.h
    local fu, fw = p.f(u), p.f(w)
    if finite(fu) and finite(fw) then
      o:stage(i + 1)
      local q = (fw - fu) / (w - u)
      local style = n == 1 and "num line" or "num compare,num compare " .. (i - 1) % 6 + 1
      T.clip(C, V, function() o:line(style, V:p(x1, fu + q * (x1 - u)), V:p(x2, fu + q * (x2 - u))) end)
      if K.bool(m.triangle, false) and i == 1 then
        local A, Z = V:p(u, fu), V:p(w, fw)
        o:line("num triangle", A, { Z[1], A[2] })
        o:line("num triangle", { Z[1], A[2] }, Z)
        local up = Z[2] >= A[2]
        T.placed(C, "num triangle label", { (A[1] + Z[1]) / 2, A[2] }, place("h"), up and "below" or "above", 0.1, p.kind == "central" and "$2h$" or "$h$")
        local dy = p.kind == "forward" and "f(x+h)-f(x)" or p.kind == "backward" and "f(x)-f(x-h)" or "f(x+h)-f(x-h)"
        T.placed(C, "num triangle label", { Z[1], (A[2] + Z[2]) / 2 }, place("dy"), "right", 0.1, m_(dy))
      end
      for _, z in ipairs { { u, fu }, { w, fw } } do if V:inside(z[1], z[2]) then o:node(n == 1 and "num iterate" or "num compare mark,num compare mark " .. (i - 1) % 6 + 1, V:p(z[1], z[2])) end end
    end
    if K.bool(m.legend, n > 1) then
      local names = type(m.names) == "string" and list(m.names) or {}
      T.legend(C, { V.w + 0.9, V.h - 0.1 - (i - 1) * 0.55 }, n == 1 and "num line" or "num compare,num compare " .. (i - 1) % 6 + 1, names[i] or title(p, C))
    end
  end
  o:stage(1)
  for _, q in ipairs(marks) do
    local y = f(q[1])
    if V:inside(q[1]) then
      local p = V:p(q[1], oy)
      if finite(y) and K.bool(m.drops, true) and V:inside(q[1], y) then o:line("num drop", V:p(q[1], y), p) end
      if labels then T.placed(C, "num derivative label", p, place(q[2]), "below", 0.12, m_(q[2])) end
      if finite(y) then o:coordinate(C.name .. "-" .. (q[2] == "x" and "x" or q[2] == "x+h" and "right" or "left"), V:p(q[1], y)) end
    end
  end
  if finite(f(x)) then o:node("num point", V:p(x, f(x))) end
  if K.bool(m.statement, false) then
    local low = min(0, V:p(0, oy)[2]) - (labels and 0.35 or 0.1)
    for i, p in ipairs(L) do
      local s, e = T.short(p.v, d, C.lang)
      T.sentence(C, low, i + 1, (n > 1 and title(p, C):gsub("^%l", string.upper) .. ": " or "") .. "$f'(" .. T.short(x, d, C.lang) .. ")\\approx " .. s .. "$")
      low = low - 0.5
    end
    if finite(P.exact) then
      local s, e = T.short(P.exact, d, C.lang)
      T.sentence(C, low, n + 2, T.say(C, "Genau: ", "Exact: ") .. "$f'(" .. T.short(x, d, C.lang) .. ")" .. eq(e) .. s .. "$")
    end
  end
end

------------------------------------------------------------------------
-- Differenzenquotient: Rechenweg
------------------------------------------------------------------------
local formula = {
  forward = { "\\frac{f(x+h)-f(x)}{h}", { 1, 0 }, { 1, -1 }, "%s" }, backward = { "\\frac{f(x)-f(x-h)}{h}", { 0, -1 }, { 1, -1 }, "%s" },
  central = { "\\frac{f(x+h)-f(x-h)}{2h}", { 1, -1 }, { 1, -1 }, "2\\cdot %s" },
  ["five point"] = { "\\frac{f(x-2h)-8f(x-h)+8f(x+h)-f(x+2h)}{12h}", { -2, -1, 1, 2 }, { 1, -8, 8, -1 }, "12\\cdot %s" },
  second = { "\\frac{f(x+h)-2f(x)+f(x-h)}{h^2}", { 1, 0, -1 }, { 1, -2, 1 }, "%s^2" } }
T.textknown.numDerivativeSteps = "digits;formula;error;blank;gaps;seed;step;highlight"
T.texts.numDerivativeSteps = function(a, m, C)
  local P = derivative(a[1], "numDerivativeSteps")
  if not finite(P.v) then return "" end
  local w, d, count, L = formula[P.kind], T.int(m.digits, 5, 0, 12), 0, {}
  local function ask(s) count = count + 1 return { count, s } end
  local left = dname(P) .. "(x)"
  if K.bool(m.formula, true) then L[1] = { left, "\\approx " .. w[1] } end
  local up, all = "", true
  local xs, xe = T.short(P.x, d, C.lang)
  for i, k in ipairs(w[2]) do
    local v = P.f(P.x + k * P.h)
    local s, e = T.short(v, d, C.lang)
    all = all and e
    local u, ue = T.short(P.x + k * P.h, d, C.lang)
    L[#L + 1] = { "f(" .. u .. ")", eq(e), ask(s) }
    local c = w[3][i]
    up = up .. (c < 0 and "-" or i > 1 and "+" or "") .. (abs(c) ~= 1 and abs(c) .. "\\cdot " or "") .. (v < 0 and (i > 1 or c ~= 1) and "(" .. s .. ")" or s)
  end
  local hs = T.short(P.h, d, C.lang)
  local s = T.short(P.v, d, C.lang)
  L[#L + 1] = { dname(P) .. "(" .. xs .. ")", "\\approx \\frac{" .. up .. "}{" .. w[4]:format(hs) .. "}\\approx ", ask(s) }
  if K.bool(m.error, false) and finite(P.exact) then
    local t, e = T.short(P.exact, d, C.lang)
    L[#L + 1] = { dname(P) .. "(x)", "=" .. M.tex(P.dt, { lang = C.lang }) .. ",\\quad " .. dname(P) .. "(" .. xs .. ")" .. eq(e), ask(t) }
    L[#L + 1] = { "\\text{" .. T.say(C, "Fehler", "error") .. "}", "\\approx ", ask(error_tex(abs(P.v - P.exact), P.exact, C.lang)) }
  end
  return T.lines(m, L, count)
end

------------------------------------------------------------------------
-- Fehler und Schrittweite
------------------------------------------------------------------------
local function several(a, m, C, what)
  local L = {}
  local names = type(m.names) == "string" and list(m.names) or {}
  for i, s in ipairs(list(a[1])) do
    local P = derivative(a[2] .. "," .. s, what)
    L[#L + 1] = { P = P, name = names[i] or title(P, C) }
  end
  if #L == 0 then warn(what .. ": Verfahren angeben, zum Beispiel forward,central") end
  return L
end
T.known.numDerivativeTable = "show;digits;names;blank;gaps;seed;row height"
T.cmd.numDerivativeTable = function(_, m, C, a)
  local L = several(a, m, C, "numDerivativeTable")
  local H = numbers(a[3])
  if #L == 0 or #H == 0 then warn("numDerivativeTable: Schrittweiten angeben") return end
  local show = m.show or "value"
  if show ~= "value" and show ~= "error" and show ~= "both" then warn("numDerivativeTable: show kennt value, error und both") show = "value" end
  local d = T.int(m.digits, 6, 0, 15)
  local head, rows = { "$h$" }, {}
  for _, l in ipairs(L) do
    if show ~= "error" then head[#head + 1] = l.name end
    if show ~= "value" then head[#head + 1] = show == "both" and T.say(C, "Fehler", "error") or l.name end
  end
  for i, h in ipairs(H) do
    local row = { m_((sig(h, 4, C.lang))) }
    for _, l in ipairs(L) do
      local v = F.quotient[l.P.kind](l.P.f, l.P.x, h)
      if show ~= "error" then row[#row + 1] = m_(T.fixed(v, d, C.lang)) end
      if show ~= "value" then row[#row + 1] = finite(v) and m_(error_tex(abs(v - l.P.exact), l.P.exact, C.lang)) or "--" end
    end
    rows[i] = row
  end
  T.table(C, m, head, rows, function(_, c) return c == 1 end)
end
T.known.numDerivativePlot = "exponents;names;width;height;smallest;grid;labels"
T.cmd.numDerivativePlot = function(_, m, C, a)
  local L = several(a, m, C, "numDerivativePlot")
  if #L == 0 then return end
  local e1, e2 = R.range(m.exponents, conv)
  if not e1 then e1, e2 = -16, 0 end
  e1, e2 = floor(min(e1, e2)), floor(max(e1, e2))
  if e1 == e2 then e1 = e2 - 1 end
  local least, hi, lo = -T.int(m.smallest, 16, 1, 20), -99, 0
  for _, l in ipairs(L) do
    l.pts = {}
    for e = e1, e2 do
      local v = F.quotient[l.P.kind](l.P.f, l.P.x, 10.0 ^ e)
      local g = abs(v - l.P.exact)
      if finite(g) and g > 0 and log10(g) >= least then
        l.pts[#l.pts + 1] = { e, log10(g) }
        hi, lo = max(hi, log10(g)), min(lo, log10(g))
      end
    end
  end
  local X, st = {}, max(1, math.ceil((e2 - e1) * 0.75 / R.num(m.width, 8)))
  for e = e2, e1, -st do X[#X + 1] = { e, e == 0 and "1" or "10^{" .. e .. "}" } end
  T.errorplot(C, setmetatable({ width = m.width or "8" }, { __index = m }), L, { hi = hi, lo = lo, least = least, x1 = e1, x2 = e2, ticks = X, xname = "$h$", yname = T.say(C, "Fehler", "error") })
end

------------------------------------------------------------------------
-- Richardson-Extrapolation
------------------------------------------------------------------------
T.known.numRichardson = "digits;show;blank;gaps;seed;statement;row height"
T.cmd.numRichardson = function(_, m, C, a)
  local P = derivative(a[1], "numRichardson")
  local n, d = T.int(P.m.n, 3, 1, 10), T.int(m.digits, 6, 0, 14)
  local r = F.richardson(P.f, P.x, P.h, P.kind, n)
  local errors = m.show == "error"
  if m.show and not errors and m.show ~= "value" then warn("numRichardson: show kennt value und error") end
  local head, rows = { "$h_i$", "$D(h_i)$" }, {}
  for j = 1, n do head[j + 2] = "$k=" .. j .. "$" end
  for i = 0, n do
    rows[i + 1] = { m_((sig(P.h / 2 ^ i, 6, C.lang))) }
    for j = 0, n do
      local v = r[i][j]
      rows[i + 1][j + 2] = not v and "" or m_(errors and error_tex(abs(v - P.exact), P.exact, C.lang) or T.fixed(v, d, C.lang))
    end
  end
  local _, low = T.table(C, m, head, rows, function(_, j) return j == 1 end,
    { back = function(i, j, x1, y1, x2, y2) if i == n + 1 and j == n + 2 then C.o:rect("num best", x1, y1, x2, y2) end end })
  if K.bool(m.statement, false) then
    local s, e = T.short(P.exact, d, C.lang)
    T.sentence(C, low, n + 2, T.say(C, "Näherung: $", "Approximation: $") .. dname(P) .. "(" .. T.short(P.x, d, C.lang) .. ")\\approx " .. (T.short(r[n][n], d, C.lang)) .. "$, "
      .. T.say(C, "genauer Wert", "exact value") .. " $" .. (e and "" or "\\approx ") .. s .. "$")
  end
end

------------------------------------------------------------------------
-- Tabellen, die einen Term Schritt fuer Schritt auswerten
------------------------------------------------------------------------
-- Breite einer Formel mit Funktionsnamen, Wurzeln und Bruechen in cm
local width
function width(s)
  s = s:gsub("%$", "")
  local w = 0
  s = s:gsub("\\frac(%b{})(%b{})", function(a, b) w = w + 0.72 * max(width(a), width(b)) + 0.08 return "" end)
  s = s:gsub("%^(%b{})", function(a) w = w + 0.7 * width(a) return "" end)
  s = s:gsub("\\sqrt", function() w = w + 0.3 return "" end)
  s = s:gsub("\\([a-z][a-z]+)", function(a) if #a <= 6 and a ~= "left" and a ~= "right" and a ~= "mathrm" then w = w + 0.17 * #a + 0.08 end return "" end)
  return w + B.width(s) + select(2, s:gsub("%-", "")) * 0.2 + select(2, s:gsub("%+", "")) * 0.2
end
local function optable(C, m, head, L, row, more)
  local rows, tall, wide = {}, false, 0
  more = more or {}
  for i, l in ipairs(L) do
    local s = M.tex(l.t, { lang = C.lang })
    if s:find("\\frac", 1, true) then tall = true end
    wide = max(wide, width(s) + 0.4)
    rows[i] = { m_(s) }
    for _, c in ipairs(row(l)) do rows[i][#rows[i] + 1] = c end
  end
  more.widths, more.headheight = { wide }, 0.6
  if #rows == 0 then warn(C.q.cmd .. ": der Term enthaelt keine Rechnung") return end
  return T.table(C, setmetatable({ ["row height"] = m["row height"] or (tall and 0.85 or 0.6) }, { __index = m }), head, rows, function(_, c) return c == 1 end, more)
end
-- duale Zahlen: Wert und Ableitung zugleich
T.known.numDualTable = "digits;blank;gaps;seed;statement;row height"
T.cmd.numDualTable = function(_, m, C, a)
  local P = read(a[1], "numDualTable")
  local d = T.int(m.digits, 4, 0, 12)
  local v, L = F.trace(P.t, F.dual(), { x = { P.x, 1 }, y = { P.y, 0 } })
  table.insert(L, 1, { t = M.var, v = { P.x, 1 } })
  local _, low = optable(C, m, { T.say(C, "Term", "term"), T.say(C, "Wert", "value"), T.say(C, "Ableitung", "derivative") }, L,
    function(l) return { m_((T.short(l.v[1], d, C.lang))), m_((T.short(l.v[2], d, C.lang))) } end,
    { back = function(i, j, x1, y1, x2, y2) if i == #L and j > 1 then C.o:rect("num best", x1, y1, x2, y2) end end })
  if low and K.bool(m.statement, false) then
    local x, u, w = T.short(P.x, d, C.lang), { T.short(v[1], d, C.lang) }, { T.short(v[2], d, C.lang) }
    T.sentence(C, low, #L + 1, "$f(" .. x .. "+\\varepsilon)" .. eq(u[2] and w[2]) .. u[1] .. (v[2] < 0 and "" or "+") .. (w[1] == "1" and "" or w[1] == "-1" and "-" or w[1] .. "\\,") .. "\\varepsilon$")
  end
end
-- Rechnen mit gerundeten Zahlen
T.known.numRoundingTable = "digits;error;blank;gaps;seed;statement;row height"
T.cmd.numRoundingTable = function(_, m, C, a)
  local P = read(a[1], "numRoundingTable")
  local p, d = P.precision, T.int(m.digits, P.precision + 4, 1, 15)
  local A = F.rounded(p)
  local v, L = F.trace(P.t, A, { x = F.round(P.x, p), y = F.round(P.y, p) })
  local exact = {}
  local ideal = { num = function(x) return x end, neg = A.neg, fun = function(n, x, u) return M.compile({ op = "fun", name = n, a = M.var })(x) end,
    add = function(x, y) return x + y end, sub = function(x, y) return x - y end, mul = function(x, y) return x * y end, div = function(x, y) return x / y end, pow = function(x, y) return x ^ y end }
  local w, Z = F.trace(P.t, ideal, { x = P.x, y = P.y })
  for i, l in ipairs(Z) do exact[L[i]] = l.v end
  local errors = K.bool(m.error, true)
  local head = { T.say(C, "Term", "term"), T.say(C, "gerundet", "rounded"), T.say(C, "genau", "exact") }
  if errors then head[4] = T.say(C, "relativer Fehler", "relative error") end
  local function relative(u, z) return z == 0 and (u == 0 and "0" or "--") or m_(T.sci and (abs(u / z - 1) < 1e-13 and "0" or T.sci(abs(u / z - 1), 1, C.lang))) end
  local _, low = optable(C, m, head, L, function(l)
    return { m_(sig(l.v, p, C.lang)), m_(sig(exact[l], d, C.lang)), errors and relative(l.v, exact[l]) or nil } end)
  if low and K.bool(m.statement, false) then
    T.sentence(C, low, #L + 1, T.say(C, "Mit " .. p .. (p == 1 and " Stelle" or " Stellen") .. ": $", "With " .. p .. (p == 1 and " digit" or " digits") .. ": $") .. sig(v, p, C.lang) .. "$, "
      .. T.say(C, "genauer Wert", "exact value") .. " $" .. (abs(F.round(w, d) - w) > 1e-13 * abs(w) and "\\approx " or "") .. sig(w, d, C.lang) .. "$")
  end
end
-- zwei gleichwertige Terme mit gerundeten Zahlen
T.known.numCancellation = "digits;show;names;blank;gaps;seed;row height"
T.cmd.numCancellation = function(_, m, C, a)
  local P = read(a[1], "numCancellation")
  if P.m.g == nil then warn("numCancellation: g=... angeben, die guenstigere Schreibweise") return end
  local g, err = M.parse(P.m.g)
  if not g then warn(err) return end
  local X, p, d = numbers(a[2]), P.precision, T.int(m.digits, P.precision + 3, 1, 15)
  if #X == 0 then warn("numCancellation: Stellen angeben") return end
  local errors = m.show == "error"
  if m.show and not errors and m.show ~= "value" then warn("numCancellation: show kennt value und error") end
  local names = type(m.names) == "string" and list(m.names) or {}
  local rows, exact, A = {}, M.compile(g), F.rounded(p)
  local tf, tg = M.tex(P.t, { lang = C.lang }), M.tex(g, { lang = C.lang })
  local head = { "$x$", names[1] or m_(tf), names[2] or m_(tg), not errors and T.say(C, "genau", "exact") or nil }
  for i, x in ipairs(X) do
    local e = exact(x)
    rows[i] = { m_(sig(x, 8, C.lang)) }
    for _, t in ipairs { P.t, g } do
      local v = F.trace(t, A, { x = F.round(x, p), y = 0 })
      rows[i][#rows[i] + 1] = m_(errors and (e == 0 and "\\text{--}" or abs(v / e - 1) < 1e-13 and "0" or T.sci(abs(v / e - 1), 1, C.lang)) or sig(v, p, C.lang))
    end
    if not errors then rows[i][4] = m_(sig(e, d, C.lang)) end
  end
  T.table(C, m, head, rows, function(_, c) return c == 1 end, { widths = { 0, names[1] and 0 or width(tf) + 0.4, names[2] and 0 or width(tg) + 0.4 }, headheight = head[2]:find("\\frac", 1, true) and 1 or head[3]:find("\\frac", 1, true) and 1 or nil })
end

------------------------------------------------------------------------
-- Gleitkommazahlen
------------------------------------------------------------------------
local fkeys = D.set("base;digits;from;to;subnormal;negative")
T.known.numFloatLine = "width;labels;fractions;mark;height;digits;pos;dist"
T.cmd.numFloatLine = function(_, m, C, a)
  local q = K.parse(a[1])
  for _, it in ipairs(q.order) do if not fkeys[it.k] then warn("numFloatLine: Angabe '" .. it.raw .. "' unbekannt") end end
  local s = q.map
  local b, p, e1, e2 = T.int(s.base, 2, 2, 16), T.int(s.digits, 3, 1, 8), T.int(s.from, -1, -30, 30), T.int(s.to, 2, -30, 30)
  if e1 > e2 then e1, e2 = e2, e1 end
  if (b - 1) * b ^ (p - 1) * (e2 - e1 + 1) > 2000 then warn("numFloatLine: zu viele Zahlen") return end
  local L = F.list(b, p, e1, e2, K.bool(s.subnormal, false))
  local neg = K.bool(s.negative, false)
  local top = b ^ (e2 + 1)
  local w, h, o = max(2, R.num(m.width, 12)), R.num(m.height, 0.5), C.o
  local x0, u = neg and w / 2 or 0, (neg and w / 2 or w) / top
  local place = T.places(m)
  o:stage(1)
  o:line("num axis,num axis arrow", { neg and -0.3 or 0, 0 }, { w + 0.4, 0 })
  local function each(f) f(1) if neg then f(-1) end end
  local free = T.slots()
  local labels = K.bool(m.labels, true)
  local function text(v, k)                                  -- Potenz der Basis oder Zahl
    if K.bool(m.fractions, false) and k < 0 then return "\\frac{1}{" .. floor(b ^ -k + 0.5) .. "}" end
    return (T.short(v, 6, C.lang))
  end
  o:line("num float power", { x0, -h / 2 }, { x0, h / 2 })
  if labels then free(x0, 0.2) o:node("num tick label, anchor=north", { x0, -h / 2 - 0.08 }, "$0$") end
  for e = e2 + 1, e1, -1 do                                  -- von rechts, damit die grossen Zahlen Platz haben
    each(function(z)
      local v = z * b ^ e
      local X = x0 + v * u
      if e <= e2 then o:line("num float power", { X, -h / 2 }, { X, h / 2 }) end
      local t = (z < 0 and "-" or "") .. text(b ^ e, e)
      if labels and e <= e2 and free(X, B.width(t) + 0.1) then o:node("num tick label, anchor=north", { X, -h / 2 - 0.08 }, m_(t)) end
    end)
  end
  for _, l in ipairs(L) do
    if l.m ~= floor(b ^ (p - 1) + 0.5) or l.sub then
      each(function(z) local X = x0 + z * l.v * u o:line(l.sub and "num float subnormal" or "num float", { X, -h / 4 }, { X, h / 4 }) end)
    end
  end
  local d = T.int(m.digits, 4, 0, 12)
  if type(m.mark) == "string" then
    local Z = K.bool(s.subnormal, false) and L or L
    for i, x in ipairs(numbers(m.mark)) do
      o:stage(i + 1)
      local n = F.nearest(Z, abs(x))
      if abs(x) < Z[1].v / 2 then n = { v = 0, m = 0 } end
      local z = x < 0 and -1 or 1
      if abs(x) >= top or x < 0 and not neg then warn("numFloatLine: " .. x .. " liegt nicht auf dem Bild")
      else
        local X, N = x0 + x * u, x0 + z * n.v * u
        o:line("num float arrow", { X, h / 2 + 0.45 }, { N, h / 4 + 0.06 })
        o:node("num float mark", { X, h / 2 + 0.45 })
        T.placed(C, "num float label", { X, h / 2 + 0.45 }, place("x" .. i), "above", 0.1, m_((T.short(x, d, C.lang))))
        o:node("num float result", { N, 0 })
        o:coordinate(C.name .. "-x" .. i, { N, 0 })
      end
    end
  end
end
-- Bitmuster
T.known.numFloatBits = "format;width;labels;values;digits;statement;blank;gaps;seed"
T.cmd.numFloatBits = function(_, m, C, a)
  local x = T.number(K.trim(a[1]), 0)
  local f = m.format or "single"
  local w = F.formats[f]
  if not w then
    local e, k = tostring(f):match("^{?%s*(%d+)%s*[,;]%s*(%d+)%s*}?$")
    e, k = tonumber(e), tonumber(k)
    if e and e >= 2 and e <= 11 and k >= 1 and k <= 52 then w = { e = e, m = k }
    else warn("numFloatBits: format kennt half, single, double oder {Bits des Exponenten, Bits der Mantisse}") w = F.formats.single end
  end
  local r, o = F.encode(x, w.e, w.m), C.o
  local n = 1 + w.e + w.m
  local c = max(1, R.num(m.width, min(12.8, 0.4 * n))) / n
  local bits = { r.sign }
  for i = w.e - 1, 0, -1 do bits[#bits + 1] = floor(r.exponent / 2 ^ i) % 2 end
  for z in r.bits:gmatch("%d") do bits[#bits + 1] = z end
  local h = min(0.5, max(0.35, c * 1.2))
  local G = T.gapset(m, n)
  local groups = { { 1, 1, "sign" }, { 2, 1 + w.e, "exponent" }, { 2 + w.e, n, "mantissa" } }
  o:stage(1)
  for _, g in ipairs(groups) do o:rect("num bits " .. g[3], (g[1] - 1) * c, 0, g[2] * c, h) end
  for i = 1, n do
    if i > 1 then o:line("num table", { (i - 1) * c, 0 }, { (i - 1) * c, h }) end
    if not G[i] or C.sol then o:node((c < 0.22 and "num bit small" or "num bit") .. (G[i] and ",num solution" or ""), { (i - 0.5) * c, h / 2 }, "$" .. floor(bits[i]) .. "$") end
  end
  for _, g in ipairs(groups) do o:rect("num table frame", (g[1] - 1) * c, 0, g[2] * c, h) end
  if K.bool(m.labels, true) then
    o:node("num bits label, anchor=south east", { c, h + 0.08 }, T.say(C, "V", "S"))
    o:node("num bits label, anchor=south", { (1 + w.e / 2) * c, h + 0.08 }, T.say(C, "Exponent", "exponent"))
    o:node("num bits label, anchor=south", { (1 + w.e + w.m / 2) * c, h + 0.08 }, T.say(C, "Mantisse", "mantissa"))
  end
  local low = 0
  local bias = floor(2 ^ (w.e - 1) - 1)
  local d = T.int(m.digits, w.m > 23 and 20 or 10, 1, 40)
  if K.bool(m.values, false) and r.power then
    o:stage(2)
    o:node("num bits label, anchor=north", { (1 + w.e / 2) * c, -0.08 }, "$" .. r.exponent .. "-" .. bias .. "=" .. r.exponent - bias .. "$")
    o:node("num bits label, anchor=north", { (1 + w.e + w.m / 2) * c, -0.08 }, "$" .. sig(r.mantissa, min(d, 17), C.lang) .. "$")
    low = -0.45
  end
  if K.bool(m.statement, false) then
    local s
    if r.kind == "infinite" then s = "$" .. (r.sign == 1 and "-" or "") .. "\\infty$" .. T.say(C, ", zu groß für dieses Format", ", too large for this format")
    else
      s = T.say(C, "Gespeichert: $", "Stored: $") .. (r.kind ~= "zero" and (r.sign == 1 and "-" or "") .. sig(r.mantissa, min(d, 10), C.lang) .. "\\cdot 2^{" .. r.power .. "}" .. eq(r.value == x) or "")
        .. sig(r.value, d, C.lang) .. "$"
    end
    T.sentence(C, low, 3, s)
  end
end

------------------------------------------------------------------------
-- Fehlerfortpflanzung und Kondition
------------------------------------------------------------------------
local function propagation(spec, what)
  local P = read(spec, what)
  local rel = K.bool(P.m.relative, false)
  local function size(v, x) v = abs(T.number(v, 0.1)) return rel and v * abs(x) or v end
  P.dx = size(P.m.error, P.x)
  P.dt = P.two and M.partial(P.t, "x") or M.diff(P.t)
  P.fx = M.compile(P.dt)(P.x, P.y)
  P.v = P.f(P.x, P.y)
  P.dv = abs(P.fx) * P.dx
  if P.two then
    P.dy = P.m["y error"] and size(P.m["y error"], P.y) or 0
    P.dty = M.partial(P.t, "y")
    P.fy = M.compile(P.dty)(P.x, P.y)
    P.dv = P.dv + abs(P.fy) * P.dy
    P.quad = math.sqrt((P.fx * P.dx) ^ 2 + (P.fy * P.dy) ^ 2)
  else P.condition = abs(P.x * P.fx / P.v) end
  if not finite(P.v) or not finite(P.dv) then warn(what .. ": f ist an der Stelle at nicht ableitbar") P.bad = true end
  return P
end
T.known.numPropagation = "domain;range;width;height;ticks;y ticks;grid;tangent;estimate;labels;graph label;pos;dist;digits;statement"
T.cmd.numPropagation = function(_, m, C, a)
  local P = propagation(a[1], "numPropagation")
  if P.bad then return end
  if P.two then warn("numPropagation: das Bild gibt es nur mit einer Variablen, siehe numPropagationSteps") return end
  local f, x, dx, o = P.f, P.x, P.dx, C.o
  if dx == 0 then warn("numPropagation: error darf nicht 0 sein") return end
  local place = T.places(m)
  local ylo, yhi = huge, -huge                               -- wirklicher Bereich der Werte
  for i = 0, 200 do local y = f(x - dx + dx * i / 100) if finite(y) then ylo, yhi = min(ylo, y), max(yhi, y) end end
  local x1, x2 = R.range(m.domain, conv)
  if not x1 or x1 == x2 then
    x1, x2 = x - 5 * dx, x + 5 * dx
    if x > 0 and x1 > 0 and x1 < 0.6 * (x2 - x1) then x1 = 0 end
  end
  local y1, y2 = R.range(m.range, conv)
  if not y1 or y1 == y2 then
    y1, y2 = ylo, yhi
    for i = 0, 100 do local y = f(x1 + (x2 - x1) * i / 100) if finite(y) then y1, y2 = min(y1, y), max(y2, y) end end
    local cap = 12 * max(yhi - ylo, P.dv, 1e-9)              -- Pole nicht mitnehmen
    y1, y2 = max(y1, ylo - cap), min(y2, yhi + cap)
    if y1 == y2 then y1, y2 = y1 - 1, y2 + 1 end
    if y1 > 0 and y1 < 0.6 * (y2 - y1) then y1 = 0 else y1 = y1 - 0.08 * (y2 - y1) end
    y2 = y2 + 0.08 * (y2 - y1)
  end
  local V = T.view(x1, x2, y1, y2, 0, 0, max(1, R.num(m.width, 7)), max(1, R.num(m.height, 5)))
  local ox, oy = V:inside(0) and 0 or x1, (y1 <= 0 and y2 >= 0) and 0 or y1
  o:stage(1)
  local function band(style, u, w, lo, hi)
    local A, Z = V:p(u, lo), V:p(w, hi)
    o:rect(style, A[1], A[2], Z[1], Z[2])
  end
  T.clip(C, V, function()
    band("num input band", x - dx, x + dx, oy, x == x and (oy <= ylo and yhi or ylo))
    o:stage(2)
    band("num output band", ox, ox <= x and x + dx or x - dx, ylo, yhi)
  end)
  o:stage(1)
  local free = T.slots()
  local labels = K.bool(m.labels, true)
  local X = V:p(x, oy)
  if labels then free(X[1], 0.35) end
  T.axes(C, V, { xticks = m.ticks, yticks = m["y ticks"], grid = K.bool(m.grid, false), free = labels and function(z) return free(z, 0.35, true) end or nil })
  T.clip(C, V, function()
    T.graph(C, V, f, "num graph")
    o:stage(3)
    if K.bool(m.tangent, true) then local g = function(u) return P.v + P.fx * (u - x) end o:line("num tangent", V:p(x1, g(x1)), V:p(x2, g(x2))) end
  end)
  if m["graph label"] then o:stage(1) local s = m["graph label"] T.graphlabel(C, V, f, s == true and "$f$" or s, place("f")) end
  -- die beiden Abschnitte auf den Achsen
  local function bar(style, p, q, label, key, side)
    o:line(style, p, q)
    if labels then T.placed(C, "num band label", { (p[1] + q[1]) / 2, (p[2] + q[2]) / 2 }, place(key), side, side == "left" and m["y ticks"] ~= "none" and 0.6 or 0.12, label) end
  end
  bar("num input bar", V:p(x - dx, oy), V:p(x + dx, oy), "$x\\pm\\Delta x$", "x", "below")
  o:stage(2)
  bar("num output bar", V:p(ox, ylo), V:p(ox, yhi), "$f(x)\\pm\\Delta y$", "y", "left")
  if K.bool(m.estimate, false) then
    o:stage(3)
    local q = V:p(ox, P.v)
    o:line("num estimate bar", { q[1] + 0.18, V:p(ox, P.v - P.dv)[2] }, { q[1] + 0.18, V:p(ox, P.v + P.dv)[2] })
  end
  o:stage(1)
  o:node("num point", V:p(x, P.v))
  o:coordinate(C.name .. "-point", V:p(x, P.v))
  if K.bool(m.statement, false) then
    local d = T.int(m.digits, 3, 0, 12)
    local low = min(0, X[2] - (labels and 0.55 or 0.1))
    local s, e = T.short(P.dv, d, C.lang)
    T.sentence(C, low, 3, "$\\Delta y\\approx|f'(" .. T.short(x, d, C.lang) .. ")|\\cdot\\Delta x" .. eq(e) .. s .. "$")
    if finite(P.condition) then
      local t, g = T.short(P.condition, d, C.lang)
      T.sentence(C, low - 0.55, 3, T.say(C, "Kondition: $", "Condition number: $") .. "\\kappa" .. eq(g) .. t .. "$")
    end
  end
end
T.textknown.numPropagationSteps = "digits;relative;condition;quadratic;blank;gaps;seed;step;highlight"
T.texts.numPropagationSteps = function(a, m, C)
  local P = propagation(a[1], "numPropagationSteps")
  if P.bad then return "" end
  local d, lang, L, count = T.int(m.digits, 4, 0, 12), C.lang, {}, 0
  local function ask(v) local s, e = T.short(v, d, lang) count = count + 1 return eq(e), { count, s } end
  local function n(v) return (T.short(v, d, lang)) end
  local at = n(P.x) .. (P.two and (lang == "en" and "," or "\\,|\\,") .. n(P.y) or "")
  local function line(left, mid, v, tail) local e, g = ask(v) L[#L + 1] = { left, (mid and "=" .. mid or "") .. e, g, tail } end
  line("f(" .. at .. ")", nil, P.v)
  local function slope(name, t, v)
    line(name .. "(" .. (P.two and "x,y" or "x") .. ")", nil, v)
    L[#L][2], L[#L][3], L[#L][4] = "=" .. M.tex(t, { lang = lang }) .. ",\\quad " .. name .. "(" .. at .. ")" .. L[#L][2], L[#L][3], nil
  end
  if P.two then
    slope("f_x", P.dt, P.fx)
    slope("f_y", P.dty, P.fy)
    if K.bool(m.quadratic, false) then
      line("\\Delta f", "\\sqrt{\\left(f_x\\cdot\\Delta x\\right)^2+\\left(f_y\\cdot\\Delta y\\right)^2}=\\sqrt{\\left(" .. n(P.fx) .. "\\cdot " .. n(P.dx) .. "\\right)^2+\\left(" .. n(P.fy) .. "\\cdot " .. n(P.dy) .. "\\right)^2}", P.quad)
    else
      line("\\Delta f", "|f_x|\\cdot\\Delta x+|f_y|\\cdot\\Delta y=" .. n(abs(P.fx)) .. "\\cdot " .. n(P.dx) .. "+" .. n(abs(P.fy)) .. "\\cdot " .. n(P.dy), P.dv)
      L[#L][2] = L[#L][2]:gsub("^=", "\\approx ", 1)
    end
  else
    slope("f'", P.dt, P.fx)
    line("\\Delta y", "|f'(" .. at .. ")|\\cdot\\Delta x=" .. n(abs(P.fx)) .. "\\cdot " .. n(P.dx), P.dv)
    L[#L][2] = L[#L][2]:gsub("^=", "\\approx ", 1)
  end
  local dv = P.two and K.bool(m.quadratic, false) and P.quad or P.dv
  local sym = P.two and "\\Delta f" or "\\Delta y"
  if K.bool(m.relative, false) then
    if P.x ~= 0 then line("\\frac{\\Delta x}{|x|}", "\\frac{" .. n(P.dx) .. "}{" .. n(abs(P.x)) .. "}", P.dx / abs(P.x)) end
    if P.two and P.y ~= 0 then line("\\frac{\\Delta y}{|y|}", "\\frac{" .. n(P.dy) .. "}{" .. n(abs(P.y)) .. "}", P.dy / abs(P.y)) end
    if P.v ~= 0 then line("\\frac{" .. sym .. "}{|f|}", "\\frac{" .. n(dv) .. "}{" .. n(abs(P.v)) .. "}", dv / abs(P.v)) end
  end
  if K.bool(m.condition, false) then
    if P.two or not finite(P.condition) then warn("numPropagationSteps: die Kondition gibt es bei einer Variablen und f(x) ungleich 0")
    else line("\\kappa", "\\left|\\frac{x\\cdot f'(x)}{f(x)}\\right|=\\left|\\frac{" .. n(P.x) .. "\\cdot " .. par(P.fx, d, lang) .. "}{" .. n(P.v) .. "}\\right|", P.condition) end
  end
  return T.lines(m, L, count)
end

------------------------------------------------------------------------
-- Intervallrechnung
------------------------------------------------------------------------
local ikeys = D.set("f;x;y")
local function box(v, what, name)
  local L = type(v) == "string" and numbers(v) or {}
  if #L == 1 then L[2] = L[1] end
  if #L ~= 2 then warn(what .. ": " .. name .. "={unten, oben} angeben") L = { 0, 1 } end
  return { min(L[1], L[2]), max(L[1], L[2]) }
end
local function intervals(spec, what)
  local q = K.parse(spec)
  for _, it in ipairs(q.order) do if not ikeys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end end
  local s, P = q.map, {}
  local t, err = M.parse(s.f or "x^2-x", "x", s.y ~= nil and "y" or nil)
  if not s.f then warn(what .. ": f=... fehlt, es gilt f=x^2-x") end
  if not t then warn(err) t = M.parse("x^2-x") end
  P.t, P.f, P.x = t, M.compile(t), box(s.x, what, "x")
  if s.y ~= nil then P.y = box(s.y, what, "y") end
  P.v, P.L = F.trace(t, F.interval(), { x = P.x, y = P.y })
  return P
end
local function range(f, a, b)                                -- wirklicher Wertebereich
  local lo, hi, at, bt = huge, -huge, a, a
  local n = 400
  for i = 0, n do
    local x = a + (b - a) * i / n
    local y = f(x)
    if finite(y) then if y < lo then lo, at = y, x end if y > hi then hi, bt = y, x end end
  end
  local function polish(x, z)                                -- goldener Schnitt um das beste Gitterstueck
    local u, w, k = max(a, x - (b - a) / n), min(b, x + (b - a) / n), 0.6180339887498949
    for _ = 1, 60 do
      local p, q = w - k * (w - u), u + k * (w - u)
      if z * f(p) > z * f(q) then w = q else u = p end
    end
    return f((u + w) / 2)
  end
  local p, q = polish(at, -1), polish(bt, 1)
  local function neat(v) local r = tonumber(("%.9f"):format(v)) return abs(r - v) < 1e-11 and r or v end
  return neat(finite(p) and min(lo, p) or lo), neat(finite(q) and max(hi, q) or hi)
end
local function itex(C, v, d)
  if v[1] == -huge and v[2] == huge then return "\\mathbb{R}" end
  local function s(x) return x == huge and "\\infty" or x == -huge and "-\\infty" or (T.short(abs(x) < 1e-14 and 0 or x, d, C.lang)) end
  return T.interval(C, s(v[1]), s(v[2]))
end
T.known.numIntervalTable = "digits;blank;gaps;seed;statement;row height"
T.cmd.numIntervalTable = function(_, m, C, a)
  local P = intervals(a[1], "numIntervalTable")
  local d = T.int(m.digits, 4, 0, 12)
  local _, low = optable(C, m, { T.say(C, "Term", "term"), T.say(C, "Intervall", "interval") }, P.L, function(l) return { m_(itex(C, l.v, d)) } end)
  if low and K.bool(m.statement, false) then
    local s = T.say(C, "Berechnet: $", "Computed: $") .. itex(C, P.v, d) .. "$"
    if not P.y then s = s .. ", " .. T.say(C, "wirklich: $", "actual: $") .. itex(C, { range(P.f, P.x[1], P.x[2]) }, d) .. "$" end
    T.sentence(C, low, #P.L + 1, s)
  end
end
T.known.numIntervalPlot = "parts;range;width;height;ticks;y ticks;grid;hull;graph label;pos;dist;digits;statement"
T.cmd.numIntervalPlot = function(_, m, C, a)
  local P = intervals(a[1], "numIntervalPlot")
  if P.y then warn("numIntervalPlot: nur mit einer Variablen") return end
  local n, o = T.int(m.parts, 1, 1, 200), C.o
  local x1, x2 = P.x[1], P.x[2]
  if x1 == x2 then warn("numIntervalPlot: das Intervall ist leer") return end
  local boxes, lo, hi = {}, huge, -huge
  for i = 1, n do
    local u, w = x1 + (x2 - x1) * (i - 1) / n, x1 + (x2 - x1) * i / n
    local v = F.trace(P.t, F.interval(), { x = { u, w } })
    boxes[i] = { u, w, v[1], v[2] }
    lo, hi = min(lo, v[1]), max(hi, v[2])
  end
  if not finite(lo) or not finite(hi) then warn("numIntervalPlot: ein Teil liefert kein endliches Intervall") end
  local rl, rh = range(P.f, x1, x2)
  local y1, y2 = R.range(m.range, conv)
  if not y1 or y1 == y2 then
    y1, y2 = min(finite(lo) and lo or rl, 0), max(finite(hi) and hi or rh, 0)
    if y1 == y2 then y2 = y1 + 1 end
    local q = 0.06 * (y2 - y1)
    y1, y2 = y1 < 0 and y1 - q or y1, y2 > 0 and y2 + q or y2
  end
  local e = 0.06 * (x2 - x1)
  local V = T.view(x1 - (x1 == 0 and 0 or e), x2 + e, y1, y2, 0, 0, max(1, R.num(m.width, 7)), max(1, R.num(m.height, 5)))
  local place = T.places(m)
  T.clip(C, V, function()
    for i, b in ipairs(boxes) do
      o:stage(i)
      local A, Z = V:p(b[1], max(y1, b[3])), V:p(b[2], min(y2, b[4]))
      o:rect("num interval box", A[1], A[2], Z[1], Z[2])
    end
  end)
  T.clip(C, V, function() T.graph(C, V, function(x) if x < x1 - 1e-12 or x > x2 + 1e-12 then return nil end return P.f(x) end, "num graph") end)
  o:stage(1)
  T.axes(C, V, { xticks = m.ticks, yticks = m["y ticks"], grid = K.bool(m.grid, false) })
  if m["graph label"] then local s = m["graph label"] T.graphlabel(C, V, function(x) if x > x2 then return nil end return P.f(x) end, s == true and "$f$" or s, place("f")) end
  if K.bool(m.hull, false) and finite(lo) and finite(hi) then
    o:stage(n + 1)
    local X = V.w + 0.95
    o:line("num hull bar", { X, V:p(0, lo)[2] }, { X, V:p(0, hi)[2] })
    o:line("num range bar", { X + 0.25, V:p(0, rl)[2] }, { X + 0.25, V:p(0, rh)[2] })
  end
  if K.bool(m.statement, false) then
    local d = T.int(m.digits, 3, 0, 12)
    local oy = (y1 <= 0 and y2 >= 0) and 0 or y1
    T.sentence(C, min(0, V:p(0, oy)[2] - 0.45), n + 1, T.say(C, "Berechnet: $", "Computed: $") .. itex(C, { lo, hi }, d) .. "$, " .. T.say(C, "wirklich: $", "actual: $") .. itex(C, { rl, rh }, d) .. "$")
  end
end

------------------------------------------------------------------------
-- Summen mit begrenzter Stellenzahl
------------------------------------------------------------------------
local function summation(spec, what)
  local P = read(spec, what, false)
  local m, L = P.m, nil
  if type(m.values) == "string" then L = numbers(m.values)
  elseif P.f then
    L = {}
    for k = 1, T.int(m.n, 10, 1, 100000) do L[k] = P.f(k) end
  else warn(what .. ": values={..} oder f und n angeben") L = { 1 } end
  local order = m.order or "given"
  if order == "reverse" then local Z = {} for i = #L, 1, -1 do Z[#Z + 1] = L[i] end L = Z
  elseif order == "increasing" then table.sort(L, function(u, v) return abs(u) < abs(v) end)
  elseif order == "decreasing" then table.sort(L, function(u, v) return abs(u) > abs(v) end)
  elseif order ~= "given" then warn(what .. ": order kennt given, reverse, increasing und decreasing") end
  P.method = m.method or "plain"
  if P.method == "sorted" then P.method = "plain" table.sort(L, function(u, v) return abs(u) < abs(v) end) end
  if P.method ~= "plain" and P.method ~= "kahan" then warn(what .. ": Verfahren '" .. P.method .. "' gibt es nicht") P.method = "plain" end
  P.L = L
  P.sum, P.S = F.sum(L, P.precision, P.method == "kahan")
  P.exact = (F.sum(L, 15, true))
  return P
end
T.known.numSumTable = "digits;blank;gaps;seed;statement;row height"
T.cmd.numSumTable = function(_, m, C, a)
  local P = summation(a[1], "numSumTable")
  if #P.L > 40 then warn("numSumTable: hoechstens 40 Summanden, sonst numValue mit der Groesse sum") return end
  local p, kahan = P.precision, P.method == "kahan"
  local function s(v) return m_(sig(v, p, C.lang)) end
  local head = kahan and { "$k$", "$x_k$", "$y=x_k-c$", "$s$", "$c$" } or { "$k$", "$x_k$", "$s$" }
  local rows = {}
  for i, l in ipairs(P.S) do rows[i] = kahan and { m_(i), s(l.x), s(l.y), s(l.s), s(l.c) } or { m_(i), s(l.x), s(l.s) } end
  local _, low = T.table(C, m, head, rows, function(_, c) return c <= 2 end,
    { back = function(i, j, x1, y1, x2, y2) if i == #rows and j == (kahan and 4 or 3) then C.o:rect("num best", x1, y1, x2, y2) end end })
  if K.bool(m.statement, false) then
    local d = T.int(m.digits, p + 3, 1, 15)
    T.sentence(C, low, #rows + 1, T.say(C, "Mit " .. p .. " Stellen: $", "With " .. p .. " digits: $") .. sig(P.sum, p, C.lang) .. "$, " .. T.say(C, "genauer Wert", "exact value") .. " $" .. (abs(F.round(P.exact, d) - P.exact) > 1e-12 * abs(P.exact) and "\\approx " or "") .. sig(P.exact, d, C.lang) .. "$")
  end
end

------------------------------------------------------------------------
-- einzelne Werte
------------------------------------------------------------------------
function T.errorsquantity(spec, what, C)
  what = K.trim(what)
  local p = K.parse(spec).map
  local v, u
  if what == "sum" or what == "exact sum" or what == "sum error" then
    local P = summation(spec, "numValue")
    return what == "sum" and P.sum or what == "exact sum" and P.exact or abs(P.sum - P.exact)
  elseif what == "quotient" or what == "derivative" or what == "error" and not p.error then
    local P = derivative(spec, "numValue")
    return what == "quotient" and P.v or what == "derivative" and P.exact or abs(P.v - P.exact)
  elseif what == "rounded" or what == "rounding error" then
    local P = read(spec, "numValue")
    local k = P.precision
    local r = F.trace(P.t, F.rounded(k), { x = F.round(P.x, k), y = F.round(P.y, k) })
    return what == "rounded" and r or abs(r - P.f(P.x, P.y))
  elseif what == "condition" or what == "error" or what == "relative error" or what == "y" then
    local P = propagation(spec, "numValue")
    if what == "condition" then
      if P.two then warn("numValue: die Kondition gibt es nur bei einer Variablen") end
      return P.condition or 0
    end
    return what == "y" and P.v or what == "error" and P.dv or P.dv / abs(P.v)
  end
  warn("numValue: Groesse '" .. what .. "' unbekannt")
  return 0
end
end
