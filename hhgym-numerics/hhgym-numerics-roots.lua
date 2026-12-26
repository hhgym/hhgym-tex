-- hhgym-numerics-roots.lua -- Nullstellenverfahren: Bild, Tabelle, Rechenweg, Werte, Vergleich
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D, M, B, R, warn = T.K, T.D, T.M, T.B, T.R, T.warn
local max, min, abs, floor = math.max, math.min, math.abs, math.floor
local m_ = T.math
local function finite(x) return type(x) == "number" and x == x and abs(x) < math.huge end

------------------------------------------------------------------------
-- Werte
------------------------------------------------------------------------
local function entry(P, n)
  if not n then return P.r.x[#P.r.x] end
  for _, e in ipairs(P.r.x) do if e.n == n then return e end end
end
-- Groesse als Zahl; zweiter Wert: fertiger Text statt einer Zahl
function T.quantity(spec, what, C)
  local P = T.problem(spec, "numValue")
  local r = P.r
  local name, n = K.trim(what):match("^([%a ]-)%s*(%d*)$")
  n = tonumber(n)
  if name == "f" or name == "x" or name == "error" or name == "digits" then
    local e = entry(P, n)
    if not e then warn("numValue: Schritt " .. tostring(n) .. " gibt es nicht") return 0 end
    if name == "x" then return e.x elseif name == "f" then return e.f end
    if not r.root then warn("numValue: keine Nullstelle gefunden, kein Fehler") return 0 end
    return name == "error" and abs(e.x - r.root) or T.agree(e.x, r.root)
  elseif name == "steps" then return #r.x > 0 and r.x[#r.x].n or 0
  elseif name == "root" then
    if not r.root then warn("numValue: keine Nullstelle gefunden") end
    return r.root or 0
  elseif name == "status" then return 0, T.result(P, C, C.digits or 6)
  elseif name == "a" or name == "b" or name == "width" or name == "interval" then
    if not r.a then warn("numValue: '" .. what .. "' gibt es nur bei Intervallverfahren") return 0 end
    local a, b = r.a, r.b
    if n then
      local e = r.rec[n + 1]
      if n == 0 then a, b = r.a0, r.b0 elseif e then a, b = e.a, e.b elseif n > #r.rec then warn("numValue: Schritt " .. n .. " gibt es nicht") end
    end
    if name == "interval" then return 0, C.lang and "\\ensuremath{" .. T.interval(C, (T.short(a, C.digits or 6, C.lang)), (T.short(b, C.digits or 6, C.lang))) .. "}" or "0" end
    return name == "a" and a or name == "b" and b or b - a
  end
  warn("numValue: Groesse '" .. what .. "' unbekannt")
  return 0
end
T.textknown.numValue = "digits"
T.texts.numValue = function(a, m, C)
  C.digits = T.int(m.digits, 6, 0, 14)
  local v, s = T.quantity(a[1], a[2], C)
  return s or "\\ensuremath{" .. T.short(v, C.digits, C.lang) .. "}"
end

------------------------------------------------------------------------
-- Formeln
------------------------------------------------------------------------
-- allgemeine Formel; mit Term, wenn f bekannt ist
local function formula(P, C, general)
  local x, new = "x_n", "x_{n+1}"
  local function F(k, v)
    if general then return "f" .. ("'"):rep(k) .. "(" .. v .. ")" end
    local t = k == 0 and P.t or k == 1 and P.dt or P.ddt
    return M.tex(t, { lang = C.lang, var = v })
  end
  local function par(s) return general and s or "\\left(" .. s .. "\\right)" end
  local w = P.method
  if w == "fixed point" then return new .. "=" .. (general and "g(x_n)" or M.tex(P.tg, { lang = C.lang, var = x })) end
  if w == "steffensen" then return new .. "=x_n-\\frac{(g(x_n)-x_n)^2}{g(g(x_n))-2\\,g(x_n)+x_n}" end
  if P.heron then return new .. "=\\frac{1}{2}\\left(x_n+\\frac{" .. (T.short(P.heron, 6, C.lang)) .. "}{x_n}\\right)" end
  if w == "newton" then return new .. "=" .. x .. "-\\frac{" .. F(0, x) .. "}{" .. F(1, x) .. "}" end
  if w == "simplified newton" then
    return new .. "=" .. x .. "-\\frac{" .. F(0, x) .. "}{" .. (general and "f'(x_0)" or F(1, "x_0")) .. "}" end
  if w == "halley" then
    return new .. "=" .. x .. "-\\frac{2\\," .. par(F(0, x)) .. "\\," .. par(F(1, x)) .. "}{2\\," .. (general and "f'(x_n)^2" or par(F(1, x)) .. "^2") .. "-" .. par(F(0, x)) .. "\\," .. par(F(2, x)) .. "}" end
  if w == "secant" then return new .. "=" .. x .. "-f(x_n)\\cdot\\frac{x_n-x_{n-1}}{f(x_n)-f(x_{n-1})}" end
  if w == "bisection" then return "m_n=\\frac{a_n+b_n}{2}" end
  if w == "illinois" then return "x_n=a_n-A_n\\cdot\\frac{b_n-a_n}{B_n-A_n}" end
  if w == "brent" then return nil end
  return "x_n=a_n-f(a_n)\\cdot\\frac{b_n-a_n}{f(b_n)-f(a_n)}"
end
T.textknown.numFormula = "general;display"
T.texts.numFormula = function(a, m, C)
  local map = K.parse(a[1]).map
  local has = map.f ~= nil or map.g ~= nil or map.a ~= nil
  local P = T.problem(has and a[1] or a[1] .. ", f=x^2-2, g=cos(x)", "numFormula")
  local s = formula(P, C, K.bool(m.general, not has))
  if not s then warn("numFormula: fuer brent gibt es keine einzelne Formel") return "" end
  return "\\ensuremath{" .. (K.bool(m.display, true) and "\\displaystyle " or "") .. s .. "}"
end

------------------------------------------------------------------------
-- Rechenweg
------------------------------------------------------------------------
T.textknown.numSteps = "digits;formula;substitute;function;blank;gaps;seed;step;highlight;statement"
T.texts.numSteps = function(a, m, C)
  local P = T.problem(a[1], "numSteps")
  local r, d = P.r, T.int(m.digits, P.round or 4, 0, 12)
  local lines = {}
  local exact
  local function num(v)
    local s, e = T.short(v, d, C.lang)
    exact = exact and e
    return s
  end
  local function neg(v) local s = num(v) return v < 0 and "(" .. s .. ")" or s end
  local count, G = 0, nil
  local function ask(s)                                      -- Ergebnis, vielleicht als Luecke
    count = count + 1
    return { count, s }
  end
  local sub = K.bool(m.substitute, true)
  local function put(left, mid, v, more)
    local val = num(v)
    lines[#lines + 1] = { left, mid and sub and mid or nil, exact and "=" or "\\approx ", ask(val), more }
  end
  if r.family == "bracket" then
    for i, e in ipairs(r.rec) do
      exact = true
      local mid
      if P.method == "bisection" then mid = "\\frac{" .. num(e.a) .. "+" .. neg(e.b) .. "}{2}"
      elseif P.method ~= "brent" then
        mid = num(e.a) .. "-" .. neg(e.wa) .. "\\cdot\\frac{" .. num(e.b) .. "-" .. neg(e.a) .. "}{" .. num(e.wb) .. "-" .. neg(e.wa) .. "}"
      end
      local u, w = e.a, e.b
      if e.f ~= 0 then if e.left then w = e.x else u = e.x end end
      local fs, fe = T.short(e.f, d, C.lang)
      local more = "f(" .. T.xname(P, e.n) .. ")" .. (fe and "=" or "\\approx ") .. fs
      if e.f ~= 0 then more = more .. (e.f > 0 and ">0" or "<0") .. "\\;\\Rightarrow\\;" .. T.interval(C, (T.short(u, d, C.lang)), (T.short(w, d, C.lang))) end
      put(T.xname(P, e.n), mid, e.x, more)
    end
  else
    for i = r.family == "secant" and 3 or 2, #r.x do
      local e, p, q = r.x[i], r.x[i - 1], r.x[i - 2]
      exact = true
      local mid
      if P.heron then mid = "\\frac{1}{2}\\left(" .. num(p.x) .. "+\\frac{" .. num(P.heron) .. "}{" .. num(p.x) .. "}\\right)"
      elseif P.method == "fixed point" then
        num(p.x)
        mid = M.tex(P.tg, { lang = C.lang, var = neg(p.x), dot = true })
      elseif P.method == "steffensen" then
        local y = p.f + p.x
        mid = num(p.x) .. "-\\frac{(" .. num(y) .. "-" .. neg(p.x) .. ")^2}{" .. num(P.g(y)) .. "-2\\cdot" .. neg(y) .. "+" .. neg(p.x) .. "}"
      elseif P.method == "newton" or P.method == "simplified newton" then
        mid = num(p.x) .. "-\\frac{" .. num(p.f) .. "}{" .. num(P.method == "newton" and p.df or r.x[1].df) .. "}"
      elseif P.method == "halley" then
        mid = num(p.x) .. "-\\frac{2\\cdot" .. neg(p.f) .. "\\cdot" .. neg(p.df) .. "}{2\\cdot" .. neg(p.df) .. "^2-" .. neg(p.f) .. "\\cdot" .. neg(p.ddf) .. "}"
      else mid = num(p.x) .. "-" .. neg(p.f) .. "\\cdot\\frac{" .. num(p.x) .. "-" .. neg(q.x) .. "}{" .. num(p.f) .. "-" .. neg(q.f) .. "}" end
      put(T.xname(P, e.n), mid, e.x)
    end
  end
  G = K.bool(m.blank, false) and B.pick("all", 1, count) or m.gaps and B.gaps(m.gaps, R.num(m.seed, 1), count, warn) or {}
  local at = m.step and T.int(m.step, 1, 0, 99)
  local out = {}
  local general = K.bool(m["function"], false) and { P.tg and "g(x)" or "f(x)", "&=" .. M.tex(P.tg or P.t, { lang = C.lang }) }
  if general then
    out[1] = general[1] .. general[2]
    if r.family == "open" and not P.heron then out[#out + 1] = "f'(x)&=" .. M.tex(P.dt, { lang = C.lang }) end
    if P.method == "halley" then out[#out + 1] = "f''(x)&=" .. M.tex(P.ddt, { lang = C.lang }) end
  end
  if K.bool(m.formula, true) then
    local f = formula(P, C, true)
    if f then out[#out + 1] = (f:gsub("=", "&=", 1)) end
  end
  for i, l in ipairs(lines) do
    local cover = at and i > at
    local now = at and i == at and K.bool(m.highlight, false)
    local val = l[4][2]
    if G[l[4][1]] then val = "\\numgap{$" .. val .. "$}" end
    local right = (l[2] and "=" .. l[2] or "") .. l[3] .. val
    local cells = { l[1], "{}" .. right }
    if l[5] then cells[3], cells[4] = "", l[5] end
    for k, c in ipairs(cells) do
      if c ~= "" and (cover or now) then cells[k] = (cover and "\\phantom{" or "\\numCurrent{") .. c .. "}" end
    end
    if l[5] then cells[4] = "\\quad " .. cells[4] end
    out[#out + 1] = table.concat(cells, "&")
  end
  if #out == 0 then return T.result(P, C, d) end
  local s = "\\ensuremath{\\begin{aligned}" .. table.concat(out, "\\\\[\\numlineskip]") .. "\\end{aligned}}"
  if K.bool(m.statement, false) and not (at and at < #lines) then s = s .. "\\par\\smallskip\\noindent " .. T.result(P, C, d) end
  return s
end

------------------------------------------------------------------------
-- Tabelle
------------------------------------------------------------------------
local defaults = { ["fixed point"] = "n,x,g", steffensen = "n,x,g", newton = "n,x,f,df", ["simplified newton"] = "n,x,f", halley = "n,x,f,df,ddf", secant = "n,x,f",
  bisection = "n,a,b,x,f", ["regula falsi"] = "n,a,b,x,f", illinois = "n,a,b,x,f", brent = "n,a,b,x,f,kind" }
T.known.numTable = "columns;digits;correct;blank;gaps;seed;statement;gap;row height"
T.cmd.numTable = function(_, m, C, a)
  local o = C.o
  local P = T.problem(a[1], "numTable")
  local r, d = P.r, T.int(m.digits, P.round or 6, 0, 14)
  local bracket = r.family == "bracket"
  local X = P.method == "bisection" and "m_n" or "x_n"
  local kinds = { bisection = { "Halbieren", "bisection" }, secant = { "Sekante", "secant" }, interpolation = { "Interpolation", "interpolation" } }
  local function correct(x, s)
    if not K.bool(m.correct, false) or not r.root or not finite(x) or abs(x) >= 1e6 then return s end
    local u, w = string.format("%." .. d .. "f", x), string.format("%.15f", r.root)
    local k = 0
    while k < #u and u:sub(k + 1, k + 1) == w:sub(k + 1, k + 1) do k = k + 1 end
    if tonumber(u) == tonumber(string.format("%." .. d .. "f", r.root)) then k = #u end
    if k == 0 or u:sub(1, k) == "-" then return s end
    local function c(z) return C.lang == "en" and z or (z:gsub("%.", function() return "{,}" end)) end
    return "\\underline{" .. c(u:sub(1, k)) .. "}" .. c(u:sub(k + 1))
  end
  local function fx(v) return finite(v) and T.fixed(v, d, C.lang, true) or "\\text{--}" end
  local Z = type(m.columns) == "string" and (m.columns:find("prior") or m.columns:find("posterior")) and T.contraction(P, "numTable")
  local columns = {
    n = { "$n$", function(e) return m_(e.n) end },
    x = { "$" .. X .. "$", function(e) return m_(correct(e.x, T.fixed(e.x, d, C.lang))) end },
    g = { "$g(x_n)$", function(e) return m_(fx(P.g(e.x))) end },
    prior = { T.say(C, "a priori", "a priori"), function(e) return Z and e.n > 0 and m_(fx(Z.prior(e.n))) or "" end },
    posterior = { T.say(C, "a posteriori", "a posteriori"), function(e) return Z and e.n > 0 and m_(fx(Z.posterior(e.n))) or "" end },
    f = { P.g and "$g(x_n)-x_n$" or "$f(" .. X .. ")$", function(e) return m_(fx(e.f)) end },
    df = { "$f'(" .. X .. ")$", function(e) return m_(fx(e.df or P.df(e.x))) end },
    ddf = { "$f''(" .. X .. ")$", function(e) return m_(fx(e.ddf or P.ddf(e.x))) end },
    error = { "$|" .. X .. "-x^*|$", function(e) return r.root and m_(fx(abs(e.x - r.root))) or "" end },
    digits = { T.say(C, "genaue Nachkommastellen", "correct decimals"), function(e) return r.root and m_(T.agree(e.x, r.root)) or "" end },
    a = { "$a_n$", function(e) return m_(T.fixed(e.a, d, C.lang)) end },
    b = { "$b_n$", function(e) return m_(T.fixed(e.b, d, C.lang)) end },
    fa = { "$f(a_n)$", function(e) return m_(fx(e.fa)) end },
    fb = { "$f(b_n)$", function(e) return m_(fx(e.fb)) end },
    width = { "$b_n-a_n$", function(e) return m_(fx(e.b - e.a)) end },
    kind = { T.say(C, "Schritt", "step"), function(e) return kinds[e.kind or "bisection"][C.lang == "de" and 1 or 2] end },
  }
  local cols, names, head = {}, {}, {}
  for _, c in ipairs(K.splittop(K.stripbraces(type(m.columns) == "string" and m.columns or defaults[P.method]))) do
    c = K.trim(c)
    local only = c == "a" or c == "b" or c == "fa" or c == "fb" or c == "width" or c == "kind"
    local fixed = c == "g" or c == "prior" or c == "posterior"
    if not columns[c] or only and not bracket or fixed and not P.g then warn("numTable: Spalte '" .. c .. "' gibt es hier nicht")
    else cols[#cols + 1], names[#names + 1], head[#head + 1] = columns[c], c, columns[c][1] end
  end
  local L = bracket and #r.rec > 0 and r.rec or r.x
  if #L == 0 or #cols == 0 or bracket and #r.rec == 0 then
    o:node("num text, anchor=north west", { 0, 0 }, T.result(P, C, d))
    return
  end
  local rows, id, n = {}, {}, 0
  for i, e in ipairs(L) do
    rows[i], id[i] = {}, {}
    for c, col in ipairs(cols) do
      rows[i][c] = col[2](e)
      local given = names[c] == "n" or e.n == 0 and names[c] == "x" or i <= 2 and r.family == "secant" and names[c] == "x" or i == 1 and (names[c] == "a" or names[c] == "b")
      if not given and rows[i][c] ~= "" then n = n + 1 id[i][c] = n end
    end
  end
  local G = K.bool(m.blank, false) and B.pick("all", 1, n) or m.gaps and B.gaps(m.gaps, R.num(m.seed, 1), n, warn) or {}
  local h = R.num(m["row height"], 0.6)
  local _, low = B.draw(o, { style = "num", head = head, rows = rows, h = h, sol = C.sol,
    stage = function(i) return i end, hide = function(i, c) return id[i][c] and G[id[i][c]] end })
  local gap = K.bool(m.gap, false)
  if K.bool(m.statement, gap) then
    o:stage(#rows + 1)
    local s = T.result(P, C, d)
    if gap then s = s:gsub("%$(.-)(\\approx )(.-)%$$", "$%1%2$\\numgap{$%3$}"):gsub("%$([^$]-=)([^$]-)%$$", "$%1$\\numgap{$%2$}") end
    o:node("num text, anchor=north west", { 0, low - 0.15 }, s)
    o:track(3, low - 0.7)
  end
end

------------------------------------------------------------------------
-- Bild
------------------------------------------------------------------------
local sides = { above = { 0, 1, "south" }, below = { 0, -1, "north" }, left = { -1, 0, "east" }, right = { 1, 0, "west" },
  ["above left"] = { -0.7, 0.7, "south east" }, ["above right"] = { 0.7, 0.7, "south west" },
  ["below left"] = { -0.7, -0.7, "north east" }, ["below right"] = { 0.7, -0.7, "north west" } }
local function cm(s)
  if s == nil then return nil end
  local v, u = tostring(s):match("^%s*([%d%.%-]+)%s*(%a*)%s*$")
  v = tonumber(v)
  if not v then warn("dist: '" .. tostring(s) .. "' ist keine Laenge") return nil end
  return v * (u == "mm" and 0.1 or u == "pt" and 0.03515 or 1)
end
local function map(v) return type(v) == "string" and K.parse(K.stripbraces(v)).map or {} end
T.map, T.cm, T.sides = map, cm, sides

T.known.numPlot = "domain;range;width;height;ticks;y ticks;grid;labels;digits;lines;drops;points;intervals;root;zoom;zoom width;zoom height;graph label;pos;dist;statement"
T.cmd.numPlot = function(_, m, C, a)
  local o = C.o
  local P = T.problem(a[1], "numPlot")
  local r, f = P.r, P.f
  if P.family == "fixed" then warn("numPlot: Fixpunkte zeichnet \\numCobweb (Bibliothek iteration)") return end
  local bracket = r.family == "bracket"
  local d = T.int(m.digits, 3, 0, 12)
  local pos, dist = map(m.pos), map(m.dist)
  -- Fenster
  local lo, hi, bottom, top = math.huge, -math.huge, 0, 0
  local function seex(x) if finite(x) then lo, hi = min(lo, x), max(hi, x) end end
  local function seey(y) if finite(y) then bottom, top = min(bottom, y), max(top, y) end end
  if bracket then seex(r.a0) seex(r.b0) seey(f(r.a0)) seey(f(r.b0)) end
  for _, e in ipairs(r.x) do seex(e.x) seey(e.f) end
  if not bracket then seex(r.root) end
  if lo == hi or lo == math.huge then lo, hi = (lo == math.huge and 0 or lo) - 1, (hi == -math.huge and 0 or hi) + 1 end
  local pad = 0.14 * (hi - lo)
  local x1, x2 = R.range(m.domain, function(s, z) return T.number(s, z) end)
  if not x1 then x1, x2 = lo - pad, hi + pad end
  if x1 == x2 then x2 = x1 + 1 end
  if x1 > x2 then x1, x2 = x2, x1 end
  local y1, y2 = R.range(m.range, function(s, z) return T.number(s, z) end)
  if not y1 then
    for i = 0, 40 do                                     -- auch den Graphen beruecksichtigen, aber nicht jeden Pol
      local y = f(x1 + (x2 - x1) * i / 40)
      if finite(y) then
        local s = max(top - bottom, 1e-9)
        if y > top and y < top + 0.35 * s then top = y elseif y < bottom and y > bottom - 0.35 * s then bottom = y end
      end
    end
    local s = top - bottom
    if s == 0 then s, bottom, top = 2, -1, 1 end
    y1, y2 = min(bottom - 0.08 * s, -0.16 * s), max(top + 0.08 * s, 0.16 * s)
  end
  if y1 == y2 then y2 = y1 + 1 end
  if y1 > y2 then y1, y2 = y2, y1 end
  local w, h = max(1, R.num(m.width, 8)), max(1, R.num(m.height, 5))
  local V = T.view(x1, x2, y1, y2, 0, 0, w, h)

  local lines = m.lines == nil and "segment" or m.lines == true and "segment" or m.lines
  if lines == "false" then lines = "none" elseif lines == "true" then lines = "segment" end
  local drops, points = K.bool(m.drops, true), K.bool(m.points, true)
  local labels = m.labels == nil and "names" or m.labels == true and "names" or m.labels
  if labels == "false" then labels = "none" end
  local s0 = r.family == "secant" and 2 or 1               -- Zahl der Startwerte

  -- alles, was zum Verfahren gehoert, in einem Fenster zeichnen (Hauptbild oder Lupe)
  local function drop(v, e)
    if drops and finite(e.f) then o:line("num drop", v:p(e.x, 0), v:p(e.x, e.f)) end
  end
  local function dot(v, e) if points and finite(e.f) and v:inside(e.x, e.f, 0.01) then o:node("num point", v:p(e.x, e.f)) end end
  local function mark(v, x, style) if v:inside(x, 0, 0.01) then o:node(style or "num iterate", v:p(x, 0)) end end
  local function through(v, x0, y0, u0, w0, X)            -- Gerade durch zwei Punkte, bis X auf der Achse
    if lines == "none" then return end
    local xa, ya, xb, yb = x0, y0, u0, w0
    if lines == "full" or not X then
      if x0 == u0 then return end
      local k = (w0 - y0) / (u0 - x0)
      xa, xb = v.x1, v.x2
      ya, yb = y0 + k * (xa - x0), y0 + k * (xb - x0)
      if abs(k) * v.sy > 20 * v.sx and k ~= 0 then ya, yb = v.y1, v.y2; xa, xb = x0 + (ya - y0) / k, x0 + (yb - y0) / k end
    else                                                    -- von den aeussersten der Punkte ein Stueck weiter
      local pts = { { x0, y0 }, { u0, w0 }, { X, 0 } }
      table.sort(pts, function(p, q) return p[1] < q[1] end)
      local p, q = v:p(pts[1][1], pts[1][2]), v:p(pts[3][1], pts[3][2])
      local L = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
      if L < 1e-6 then return end
      local e = 0.3 / L
      o:line("num line", { p[1] - e * (q[1] - p[1]), p[2] - e * (q[2] - p[2]) }, { q[1] + e * (q[1] - p[1]), q[2] + e * (q[2] - p[2]) })
      return
    end
    o:line("num line", v:p(xa, ya), v:p(xb, yb))
  end
  local function scene(v)
    T.clip(C, v, function()
      if bracket then
        for i, e in ipairs({ { x = r.a0, f = f(r.a0) }, { x = r.b0, f = f(r.b0) } }) do o:stage(1) drop(v, e) end
        for _, e in ipairs(r.rec) do
          o:stage(2 * e.n)
          if P.method == "regula falsi" or P.method == "illinois" then through(v, e.a, e.wa, e.b, e.wb, e.x) end
          o:stage(P.method == "bisection" and 2 * e.n or 2 * e.n + 1)
          drop(v, e)
        end
      else
        for i, e in ipairs(r.x) do
          local k = max(1, i - s0 + 1)                      -- Schritt, in dem x_i entsteht
          local nxt = r.x[i + 1]
          o:stage(k == 1 and i < s0 and 1 or 2 * k)
          if nxt or r.status == "flat" or r.family == "secant" and i <= s0 then drop(v, e) end
          if i >= s0 and (nxt or r.status == "flat") then
            o:stage(2 * k + 1)
            local X = nxt and nxt.x
            if r.family == "secant" then local q = r.x[i - 1] through(v, q.x, q.f, e.x, e.f, X)
            elseif P.method == "halley" and X then
              local q = e.ddf / (2 * e.df)
              if lines ~= "none" then T.graph(C, v, function(x)
                local t = x - e.x
                local n = 1 - q * t
                if n <= 0.02 then return 0 / 0 end
                if lines == "segment" and (x < min(X, e.x) - 0.06 * (v.x2 - v.x1) or x > max(X, e.x) + 0.06 * (v.x2 - v.x1)) then return 0 / 0 end
                return e.f + e.df * t / n end, "num line") end
            else
              local k2 = P.method == "newton" and e.df or r.x[1].df
              if X then through(v, e.x, e.f, X, 0, X) else through(v, e.x, e.f, e.x + 1, e.f + k2) end
            end
          end
        end
      end
    end)
    -- Punkte ueber den Linien, ohne Beschneiden
    if bracket then
      for _, x in ipairs { r.a0, r.b0 } do o:stage(1) dot(v, { x = x, f = f(x) }) mark(v, x, "num iterate,num end") end
      for _, e in ipairs(r.rec) do
        o:stage(2 * e.n) mark(v, e.x)
        o:stage(P.method == "bisection" and 2 * e.n or 2 * e.n + 1) dot(v, e)
      end
    else
      for i, e in ipairs(r.x) do
        local k = max(1, i - s0 + 1)
        o:stage(k == 1 and 1 or 2 * k - 1) mark(v, e.x)
        o:stage(k == 1 and i < s0 and 1 or 2 * k)
        if r.x[i + 1] or r.status == "flat" then dot(v, e) end
      end
    end
  end
  -- Beschriftungen auf der Achse
  local function names(v, free, need)
    local L = {}
    local function add(x, s, key, y, stage) if v:inside(x) and v:inside(v.x1, 0) then L[#L + 1] = { x, s, key, y, stage } end end
    if K.bool(m.root, false) and r.root then add(r.root, "x^*", "root", 0, 1) end
    if labels ~= "none" then
      if bracket then add(r.a0, "a", "a", f(r.a0), 1) add(r.b0, "b", "b", f(r.b0), 1) end
      for i, e in ipairs(r.x) do
        local k = max(1, i - s0 + 1)
        add(e.x, (P.method == "bisection" and "m" or "x") .. "_{" .. e.n .. "}", "x" .. e.n, e.f, bracket and 2 * e.n or k == 1 and 1 or 2 * k - 1)
      end
    end
    for _, l in ipairs(L) do
      local p = v:p(l[1], 0)
      local s = l[2]
      if labels == "values" and l[3] ~= "root" then s = T.short(l[1], d, C.lang)
      elseif labels == "both" and l[3] ~= "root" then
        local z, e = T.short(l[1], d, C.lang)
        s = s .. (e and "=" or "\\approx ") .. z
      end
      local side = sides[pos[l[3]] or ""]
      if pos[l[3]] and not side then warn("pos: '" .. tostring(pos[l[3]]) .. "' ist keine Lage") end
      local width = B.width(s) * ((labels == "names" or l[3] == "root") and 0.85 or 1) + 0.12
      local up = not (finite(l[4]) and l[4] > 0)
      if side then up = side[2] > 0 end
      local ok = free[up and 1 or 2](p[1], width)
      if ok or side then
        local axis = v:inside(0) and v:p(0, 0)[1] or nil          -- neben die y-Achse
        local by = axis and abs(p[1] - axis) < 0.15 and v:inside(0, 0) and " left" or ""
        side = side or sides[(up and "above" or "below") .. by]
        local g = 0.12 + (cm(dist[l[3]]) or 0)
        o:stage(l[5])
        o:node("num iterate label, anchor=" .. side[3], { p[1] + side[1] * g, p[2] + side[2] * g }, "$" .. s .. "$")
      end
    end
    o:stage(1)
  end
  -- Lupe: Bereich um die letzten Naeherungen
  local Z
  if m.zoom and m.zoom ~= "false" and (r.root or #r.x > 0) then
    local c = r.root or r.x[#r.x].x
    local zw, zh = R.num(m["zoom width"], 0.6 * w), R.num(m["zoom height"], h)
    local u1, u2 = R.range(m.zoom, function(s, z) return T.number(s, z) end)
    if not u1 then
      local k, half = m.zoom ~= true and tonumber(m.zoom) or nil, nil
      if k and k > 1 then half = zw / (2 * k * V.sx)
      else
        half = 0
        local far = {}
        for _, e in ipairs(r.x) do far[#far + 1] = abs(e.x - c) end
        table.sort(far, function(p, q) return p > q end)
        for _, z in ipairs(far) do if z < 0.12 * (x2 - x1) and z > 0 then half = 1.35 * z break end end
        if half < 1e-6 * (x2 - x1) then half = 0.06 * (x2 - x1) end
      end
      u1, u2 = c - half, c + half
    end
    local v1, v2 = 0, 0
    for i = 0, 20 do local y = f(u1 + (u2 - u1) * i / 20) if finite(y) then v1, v2 = min(v1, y), max(v2, y) end end
    local s = v2 - v1
    if s <= 0 then s = 1e-6 end
    v1, v2 = min(v1, -0.12 * s) - 0.05 * s, max(v2, 0.12 * s) + 0.05 * s
    Z = T.view(u1, u2, v1, v2, w + 1.3, (h - zh) / 2, zw, zh)
  end

  -- zeichnen
  o:stage(1)
  if Z then o:rect("num zoom panel", Z.X, Z.Y, Z.X + Z.w, Z.Y + Z.h) end
  local function panel(v, main)
    o:stage(1)
    local free = { T.slots(), T.slots() }
    -- Plaetze der Namen vormerken, damit keine Zahl darunter liegt
    local mine = {}
    if labels ~= "none" then
      for _, e in ipairs(r.x) do if finite(e.f) and e.f > 0 and v:inside(e.x) then mine[#mine + 1] = v:p(e.x, 0)[1] end end
      if bracket then for _, x in ipairs { r.a0, r.b0 } do if f(x) > 0 and v:inside(x) then mine[#mine + 1] = v:p(x, 0)[1] end end end
    end
    local under = {}
    if drops then
      for _, e in ipairs(r.x) do if finite(e.f) and e.f < 0 and v:inside(e.x) then under[#under + 1] = v:p(e.x, 0)[1] end end
      if bracket then for _, x in ipairs { r.a0, r.b0 } do if f(x) < 0 and v:inside(x) then under[#under + 1] = v:p(x, 0)[1] end end end
    end
    local wide = labels == "names" and 0.5 or labels == "values" and 0.75 or 1
    T.axes(C, v, { xticks = m.ticks, yticks = m["y ticks"], grid = K.bool(m.grid, false) and main, yaxis = main or v:inside(0), arrows = main,
      free = v:inside(v.x1, 0) and function(x)
        if not main then return false end
        for _, z in ipairs(mine) do if abs(z - x) < wide then return false end end
        for _, z in ipairs(under) do if abs(z - x) < 0.3 then return false end end          -- Lot nach unten
        return true
      end or nil })
    T.clip(C, v, function() T.graph(C, v, f, "num graph") end)
    scene(v)
    names(v, free)
    if r.root and v:inside(r.root, 0) and K.bool(m.root, false) then o:stage(1) o:node("num root", v:p(r.root, 0)) end
  end
  panel(V, true)
  local low = 0
  if Z then
    panel(Z, false)
    o:stage(1)
    local p, q = V:p(Z.x1, Z.y1), V:p(Z.x2, Z.y2)
    if q[1] - p[1] < 0.12 then local c = (p[1] + q[1]) / 2 p[1], q[1] = c - 0.06, c + 0.06 end
    if q[2] - p[2] < 0.12 then local c = (p[2] + q[2]) / 2 p[2], q[2] = c - 0.06, c + 0.06 end
    o:rect("num zoom area", p[1], p[2], q[1], q[2])
    o:line("num zoom line", { q[1], q[2] }, { Z.X, Z.Y + Z.h })
    o:line("num zoom line", { q[1], p[2] }, { Z.X, Z.Y })
    o:rect("num zoom frame", Z.X, Z.Y, Z.X + Z.w, Z.Y + Z.h)
    -- Raender des Ausschnitts
    local dz = max(0, math.ceil(-math.log(Z.x2 - Z.x1, 10)) + 2)
    o:node("num tick label, anchor=north", { Z.X, Z.Y - 0.08 }, m_(T.fixed(Z.x1, dz, C.lang)))
    o:node("num tick label, anchor=north", { Z.X + Z.w, Z.Y - 0.08 }, m_(T.fixed(Z.x2, dz, C.lang)))
  end
  -- Name des Graphen
  if m["graph label"] ~= nil and m["graph label"] ~= "none" and m["graph label"] ~= "false" then
    local s = m["graph label"]
    if s == true or s == "auto" then s = "$f(x)=" .. M.tex(P.t, { lang = C.lang }) .. "$" else s = K.stripbraces(s) end
    T.graphlabel(C, V, f, s, pos.f, dist.f)
  end
  -- Intervallschachtelung unter dem Bild
  if bracket and K.bool(m.intervals, P.method == "bisection" or P.method == "brent") and #r.rec > 0 then
    local y = V.Y - (y1 >= 0 and 0.6 or 0.35)
    local all = {}
    for i, e in ipairs(r.rec) do all[i] = { e.a, e.b, i == 1 and 1 or 2 * i - 1 } end
    if r.a ~= r.b then all[#all + 1] = { r.a, r.b, 2 * #r.rec + 1 } end
    for i, e in ipairs(all) do
      local yy = y - (i - 1) * 0.36
      local p, q = V:p(e[1], 0)[1], V:p(e[2], 0)[1]
      o:stage(e[3])
      o:line("num interval", { p, yy }, { q, yy })
      o:line("num interval end", { p, yy - 0.09 }, { p, yy + 0.09 })
      o:line("num interval end", { q, yy - 0.09 }, { q, yy + 0.09 })
      o:node("num interval label, anchor=east", { V:p(r.a0, 0)[1] - 0.15, yy }, "$[a_{" .. i .. "}" .. (C.lang == "en" and "," or ";") .. "b_{" .. i .. "}]$")
      low = min(low, yy - 0.2)
    end
  elseif y1 >= 0 then low = -0.45 end
  if Z then low = min(low, Z.Y - 0.45) end
  -- Namen fuer eigene Zusaetze
  o:stage(1)
  local function co(name, x, y) if V:inside(x, y, 1e-6) then o:coordinate(C.name .. "-" .. name, V:p(x, y)) end end
  for _, e in ipairs(r.x) do co("x" .. e.n, e.x, 0) if finite(e.f) then co("P" .. e.n, e.x, e.f) end end
  if bracket then co("a", r.a0, 0) co("b", r.b0, 0) end
  if r.root then co("root", r.root, 0) end
  if K.bool(m.statement, false) then
    o:stage(2 * (#r.x + 2) + 1)
    o:node("num text, anchor=north west", { 0, low - 0.15 }, T.result(P, C, T.int(m.digits, 6, 0, 12)))
    o:track(min(w, 4), low - 0.65)
  end
end

------------------------------------------------------------------------
-- Vergleich
------------------------------------------------------------------------
local titles = { newton = { "Newton", "Newton" }, ["simplified newton"] = { "vereinf. Newton", "simplified Newton" }, halley = { "Halley", "Halley" },
  secant = { "Sekanten", "secant" }, bisection = { "Bisektion", "bisection" }, ["regula falsi"] = { "Regula falsi", "false position" },
  ["fixed point"] = { "Fixpunkt", "fixed point" }, steffensen = { "Steffensen", "Steffensen" },
  illinois = { "Illinois", "Illinois" }, brent = { "Brent", "Brent" } }
T.titles = titles
local function several(a, C, m, what)
  local L = {}
  local given = type(m.names) == "string" and K.splittop(K.stripbraces(m.names)) or {}
  for i, s in ipairs(K.splittop(a[1])) do
    s = K.stripbraces(K.trim(s))
    if s ~= "" then
      local P = T.problem(a[2] .. (K.trim(a[2]) ~= "" and "," or "") .. s, what)
      L[#L + 1] = { P = P, name = given[i] and K.trim(given[i]) or (P.heron and { "Heron", "Heron" } or titles[P.method])[C.lang == "de" and 1 or 2] }
    end
  end
  return L
end
T.known.numCompare = "show;digits;names;blank;gaps;seed;row height"
T.cmd.numCompare = function(_, m, C, a)
  local o = C.o
  local L = several(a, C, m, "numCompare")
  if #L == 0 then warn("numCompare: keine Verfahren angegeben") return end
  local d = T.int(m.digits, 6, 0, 14)
  local show = m.show or "error"
  if show ~= "error" and show ~= "x" and show ~= "digits" then warn("numCompare: show='" .. tostring(show) .. "' unbekannt") show = "error" end
  local first, last = 0, 0
  local all = true
  for _, l in ipairs(L) do
    for _, e in ipairs(l.P.r.x) do last = max(last, e.n) if e.n == 0 then all = false end end
  end
  if all then first = 1 end
  local head, rows, id, n = { "$n$" }, {}, {}, 0
  for c, l in ipairs(L) do head[c + 1] = l.name end
  for k = first, last do
    local row, ids = { m_(k) }, {}
    for c, l in ipairs(L) do
      local e, r = entry(l.P, k), l.P.r
      local s = ""
      if e and finite(e.x) then
        if show == "x" then s = m_(T.fixed(e.x, d, C.lang))
        elseif r.root then s = m_(show == "digits" and T.agree(e.x, r.root) or (abs(e.x - r.root) < 1e-15 * max(1, abs(e.x)) and "0" or T.sci(abs(e.x - r.root), 1, C.lang))) end
      end
      row[c + 1] = s
      if s ~= "" then n = n + 1 ids[c + 1] = n end
    end
    rows[#rows + 1], id[#id + 1] = row, ids
  end
  local G = K.bool(m.blank, false) and B.pick("all", 1, n) or m.gaps and B.gaps(m.gaps, R.num(m.seed, 1), n, warn) or {}
  B.draw(o, { style = "num", head = head, rows = rows, h = R.num(m["row height"], 0.6), sol = C.sol,
    stage = function(i) return i end, hide = function(i, c) return id[i][c] and G[id[i][c]] end })
end

T.known.numComparePlot = "names;width;height;steps;smallest;grid;labels"
T.cmd.numComparePlot = function(_, m, C, a)
  local o = C.o
  local L = several(a, C, m, "numComparePlot")
  local w, h = R.num(m.width, 7), R.num(m.height, 5)
  local least = -T.int(m.smallest, 12, 1, 15)
  local last, hi, lo = 1, -99, 0
  for _, l in ipairs(L) do
    l.pts = {}
    if not l.P.r.root then warn("numComparePlot: " .. l.name .. " findet keine Nullstelle") else
      for _, e in ipairs(l.P.r.x) do
        local v = abs(e.x - l.P.r.root)
        local g = v > 0 and math.log(v, 10) or -99
        l.pts[#l.pts + 1] = { e.n, g }
        last, hi = max(last, e.n), max(hi, g)
        if g > least then lo = min(lo, g) end
      end
    end
  end
  hi, lo = math.ceil(max(hi, 0) + 1e-9), floor(lo - 1e-9)
  if m.smallest then lo = least end
  for _, l in ipairs(L) do for _, p in ipairs(l.pts) do if p[2] < lo then lo = max(least, floor(max(p[2], least))) end end end
  local V = T.view(0, last, lo, hi, 0, 0, w, h)
  local st = max(1, math.ceil((hi - lo) / 8))
  local grid = K.bool(m.grid, true)
  for y = lo, hi, st do
    local p = V:p(0, y)
    if grid then o:line("num grid", p, V:p(last, y)) end
    o:line("num tick", { p[1] - 0.07, p[2] }, { p[1] + 0.07, p[2] })
    o:node("num tick label, anchor=east", { p[1] - 0.1, p[2] }, y == 0 and "$1$" or "$10^{" .. y .. "}$")
  end
  local sx = max(1, math.ceil(last / 12))
  for x = 0, last, sx do
    local p = V:p(x, lo)
    if grid then o:line("num grid", p, V:p(x, hi)) end
    o:line("num tick", { p[1], p[2] - 0.07 }, { p[1], p[2] + 0.07 })
    o:node("num tick label, anchor=north", { p[1], p[2] - 0.1 }, m_(x))
  end
  o:line("num axis,num axis arrow", { 0, 0 }, { w + 0.4, 0 })
  o:line("num axis,num axis arrow", { 0, 0 }, { 0, h + 0.4 })
  o:node("num axis label, anchor=west", { w + 0.4, 0 }, "$n$")
  o:node("num axis label, anchor=south", { 0, h + 0.4 }, "$|x_n-x^*|$")
  for i, l in ipairs(L) do
    local c = (i - 1) % 6 + 1
    o:stage(i)
    local Q = {}
    for _, p in ipairs(l.pts) do
      if p[2] >= lo then Q[#Q + 1] = V:p(p[1], p[2])
      else                                                  -- Fehler unter dem Rand: Linie bis zum Rand
        Q[#Q + 1] = V:p(p[1], lo) Q.cut = true
        break
      end
    end
    if #Q > 1 then o:poly("num compare,num compare " .. c, Q) end
    for k, p in ipairs(Q) do if not (Q.cut and k == #Q) then o:node("num compare mark,num compare mark " .. c, p) end end
    if K.bool(m.labels, true) then                          -- Legende rechts
      local y = h - 0.2 - (i - 1) * 0.55
      o:line("num compare,num compare " .. c, { w + 1, y }, { w + 1.7, y })
      o:node("num compare mark,num compare mark " .. c, { w + 1.35, y })
      o:node("num compare label, anchor=west", { w + 1.8, y }, l.name)
    end
  end
end

------------------------------------------------------------------------
-- Suche nach Startintervallen
------------------------------------------------------------------------
T.known.numSearch = "digits;vertical;blank;gaps;seed;statement;marks;row height"
T.cmd.numSearch = function(_, m, C, a)
  local o = C.o
  local p = K.parse(a[1])
  local ok = D.set("f;from;to;step")
  for _, it in ipairs(p.order) do if not ok[it.k] then warn("numSearch: Angabe '" .. it.raw .. "' unbekannt") end end
  local t = T.function_of(p.map, "numSearch")
  local f = M.compile(t)
  local u, w = T.number(p.map.from, -3), T.number(p.map.to, 3)
  local st = abs(T.number(p.map.step, 1))
  if u > w then u, w = w, u end
  if st == 0 or (w - u) / st > 200 then warn("numSearch: step passt nicht zum Bereich") st = (w - u) / 10 end
  local d = T.int(m.digits, 3, 0, 12)
  local xs, ys, found = {}, {}, {}
  for i = 0, floor((w - u) / st + 1e-9) do
    local x = floor((u + i * st) * 1e10 + 0.5) / 1e10
    xs[#xs + 1], ys[#ys + 1] = x, f(x)
  end
  local mark, list, zeros = {}, {}, {}
  local function sx(x) return (T.short(x, 6, C.lang)) end
  for i, y in ipairs(ys) do
    if y == 0 then mark[i] = "num zero" zeros[#zeros + 1] = "$x=" .. sx(xs[i]) .. "$" end
    local z = ys[i + 1]
    if z and finite(y) and finite(z) and y * z < 0 then
      mark[i], mark[i + 1] = "num sign change", "num sign change"
      list[#list + 1] = m_(T.interval(C, sx(xs[i]), sx(xs[i + 1])))
    end
  end
  local function val(y) return finite(y) and m_((T.short(y, d, C.lang))) or "--" end
  local vertical = K.bool(m.vertical, false)
  local G = K.bool(m.blank, false) and B.pick("all", 1, #xs) or m.gaps and B.gaps(m.gaps, R.num(m.seed, 1), #xs, warn) or {}
  local rows = {}
  if vertical then for i, x in ipairs(xs) do rows[i] = { m_(sx(x)), val(ys[i]) } end
  else
    rows = { { "$x$" }, { "$f(x)$" } }
    for i, x in ipairs(xs) do rows[1][i + 1], rows[2][i + 1] = m_(sx(x)), val(ys[i]) end
  end
  local function at(i, c) if vertical then return c == 2 and i or nil end return i == 2 and c > 1 and c - 1 or nil end
  local marks = K.bool(m.marks, true)
  local _, low = B.draw(o, { style = "num", head = vertical and { "$x$", "$f(x)$" } or nil, side = not vertical, rows = rows, h = R.num(m["row height"], 0.6), min = 0.7, sol = C.sol,
    stage = function(i, c) local k = at(i, c) return k and k + 1 or 1 end,
    hide = function(i, c) local k = at(i, c) return k and G[k] end,
    back = marks and function(i, c, X1, Y1, X2, Y2)
      local k = at(i, c)
      if k and mark[k] and (not G[k] or C.sol) then
        local s = o.at
        if mark[k] == "num sign change" and ys[k] * (ys[k + 1] or 0) < 0 then o:stage(s + 1) end
        o:rect(mark[k], X1, Y1, X2, Y2)
        o:stage(s)
      end
    end })
  if K.bool(m.statement, false) then
    o:stage(#xs + 2)
    local s = {}
    if #zeros > 0 then s[1] = T.say(C, #zeros > 1 and "Nullstellen: " or "Nullstelle: ", #zeros > 1 and "Roots: " or "Root: ") .. table.concat(zeros, ", ") .. "." end
    if #list > 0 then s[#s + 1] = T.say(C, "Vorzeichenwechsel in ", "Sign change in ") .. (#list > 1 and table.concat(list, ", ", 1, #list - 1) .. T.say(C, " und ", " and ") or "") .. list[#list] .. "." end
    if #s == 0 then s[1] = T.say(C, "Kein Vorzeichenwechsel gefunden.", "No sign change found.") end
    o:node("num text, anchor=north west", { 0, low - 0.15 }, table.concat(s, " "))
    o:track(3, low - 0.7)
  end
end
end
