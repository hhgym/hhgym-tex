-- hhgym-stochastics-distributions.lua -- Bibliothek distributions: Zufallsgroessen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Rechnung in hhgym-base-distributions.lua. Diagramme werden als pgfplots-Achse ausgegeben,
-- Tabellen als TikZ-Raster. q wie in hhgym-stochastics.lua, dazu
--   vars = { {name=, text=, spec=}, ... }   mit \stochVariable angegebene Zufallsgroessen
--   current                                 Name der zuletzt angegebenen
--   last = "var" | "model"                  was zuletzt angegeben wurde
local L = {}
local M = require("hhgym-stochastics")
local K = require("hhgym-base")
local Q = require("hhgym-base-rational")
local P = require("hhgym-base-probability")
local V = require("hhgym-base-distributions")
local C = require("hhgym-base-characteristics")
local D = require("hhgym-base-draw")
local G = require("hhgym-base-plot")
local warn = M.warn
local R = D.reader("hhgym-stochastics")
local max, min, abs, floor, sqrt, fmt, inf = math.max, math.min, math.abs, math.floor, math.sqrt, K.fmt, math.huge
local strip, trim, list, decimal, width, hue = K.stripbraces, K.trim, P.list, M.decimal, M.width, M.hue
local close = function(a, b) return a == b or abs(a) ~= inf and abs(b) ~= inf and abs(a - b) < 1e-9 * max(1, abs(a), abs(b)) end

------------------------------------------------------------------------
-- 1. Zufallsgroessen lesen
------------------------------------------------------------------------
local own = { values = true, density = true, of = true, gain = true, multinomial = true, ["function"] = true, joint = true, given = true }
for k in pairs(V.names) do own[k] = true end
local experiment = D.set(P.keys .. ";model")
local known = D.set("variable;domain;show;style;mark;range;mean;sigma;approximation;correction;standardized;"
  .. "numbers;legend;labels;colors;bar width;format;digits;notation;complement;name;terms;symbols;"
  .. "orientation;sums;gaps;seed;highlight;cell width;cell height;head width;"
  .. "n;p;cumulative;levels;distribution;df;formula;successes;tail;formulas;header")

-- Bruch und Text eines Wertes wie 2, -1.5, 1/3
local function number(s)
  local v, style = Q.parse(strip(s))
  if v then return v, style end
  local x = K.eval(s)
  if x then return Q.lift(x), "decimal" end
end
local function fromvalues(text, name)
  local T, open, style, rest = {}, nil, nil, Q.new(1)
  for _, it in ipairs(K.parse(text).order) do
    local x = number(it.k)
    if not x then warn(name .. ": Wert '" .. it.k .. "' ist keine Zahl") return nil end
    local e = { x = Q.value(x), xq = x, text = it.k }
    if it.v then
      local p, st = number(it.v)
      if not p then warn(name .. ": Wahrscheinlichkeit '" .. it.v .. "' nicht lesbar") return nil end
      if st ~= "integer" then style = style or st end
      e.p, rest = p, rest - p
    elseif open then warn(name .. ": nur eine Wahrscheinlichkeit darf fehlen") return nil
    else open = e end
    T[#T + 1] = e
  end
  if #T == 0 then warn(name .. ": values ist leer") return nil end
  if open then open.p = rest end
  if Q.cmp(rest, 0) < 0 or not open and abs(Q.value(rest)) > 1e-9 then
    warn(name .. ": die Wahrscheinlichkeiten ergeben zusammen nicht 1")
  end
  return V.custom(T, style or "fraction")
end
-- Zufallsgroesse aus einem mehrstufigen Experiment: of=sum|max|min|count r, gain={{r=2}=5,else=-1}
-- Wert eines Blatts nach of oder gain: Funktion (Blatt) -> Bruch oder nil; "draw 2" = Wert der 2. Stufe
local function leafvalue(model, map, name)
  local rules, other = {}, nil
  if map.gain then
    for _, it in ipairs(K.parse(strip(map.gain)).order) do
      local x = it.v and number(it.v)
      if not x then warn(name .. ": gain erwartet {Ereignis}=Betrag") return nil end
      if it.k == "else" then other = x
      else
        local E = model:event(strip(it.k))
        if not E then return nil end
        rules[#rules + 1] = { E, x }
      end
    end
    return function(l)
      for _, r in ipairs(rules) do if model:holds(r[1], l) then return r[2] end end
      return other or Q.new(0)
    end
  end
  local kind, what = strip(map.of):match("^(%a+)%s*(.-)$")
  return function(l)
    if kind == "count" then
      local k = 0
      for _, s in ipairs(l.path) do if s == what then k = k + 1 end end
      return Q.new(k)
    end
    local x
    for i, s in ipairs(kind == "draw" and { l.path[tonumber(what) or 1] or "?" } or l.path) do
      local v = number(s)
      if not v then warn(name .. ": of=" .. tostring(kind) .. " braucht Zahlen als Ausgaenge") return nil end
      if not x then x = v
      elseif kind == "sum" then x = x + v
      elseif kind == "max" then if Q.cmp(v, x) > 0 then x = v end
      elseif kind == "min" then if Q.cmp(v, x) < 0 then x = v end
      elseif kind == "product" then x = x * v
      elseif kind == "difference" then x = x - v if Q.cmp(x, 0) < 0 and #l.path == 2 then x = -x end
      else warn(name .. ": of=" .. tostring(kind) .. " unbekannt (sum, product, difference, max, min, count r, draw 1)") return nil end
    end
    return x
  end
end
-- Schreibweise der Wahrscheinlichkeiten eines Experiments
local function leafstyle(model)
  for _, l in ipairs(model.leaves) do
    local n = l.node
    while n and n.parent do if n.style then return n.style end n = n.parent end
  end
end
local function fromexperiment(map, spec, q, name)
  local model = P.model(spec, { warn = warn, language = q.language })
  if not model or model.kind ~= "tree" then
    warn(name .. ": of und gain brauchen ein mehrstufiges Experiment (urn, outcomes, bernoulli, ..)") return nil
  end
  local T, f = {}, leafvalue(model, map, name)
  if not f then return nil end
  for _, l in ipairs(model.leaves) do
    if not l.P then warn(name .. ": die Wahrscheinlichkeiten sind keine Zahlen") return nil end
    local x = f(l)
    if not x then return nil end
    T[#T + 1] = { x = Q.value(x), xq = x, p = l.P }
  end
  return V.custom(T, leafstyle(model) or "fraction")
end
local function build(name, text, spec, q)
  local map = K.parse(text).map
  local d
  if map["function"] then
    -- Funktion zweier Zufallsgroessen: \stochJoint, Bibliothek joint
    local ok, e = pcall(function() return require("hhgym-stochastics-joint").derive(map, q, name) end)
    if ok then d = e else warn("Zufallsgroesse " .. name .. ": " .. tostring(e)) return nil end
  elseif map.values then d = fromvalues(map.values, name)
  elseif map.of or map.gain then
    local set = {}
    for _, it in ipairs(K.parse(text).order) do if experiment[it.k] and it.k ~= "model" then set[#set + 1] = it.raw end end
    d = fromexperiment(map, #set > 0 and table.concat(set, ",") or spec or "", q, name)
  elseif map.density then
    local a, b = strip(map.domain or ""):match("^%s*(.-)%s*%.%.%s*(.-)%s*$")
    local function lim(s)
      if not s or s == "" then return nil end
      if s:match("inf") then return s:match("^%-") and -inf or inf end
      return K.eval(s)
    end
    a, b = lim(a), lim(b)
    if not a or not b or a >= b then warn(name .. ": density braucht domain={a..b}") return nil end
    d = V.density(R.fun(map.density, "x", K.radenv), a, b, warn)
    d.expr = strip(map.density)
  else
    for _, it in ipairs(K.parse(text).order) do
      if V.names[it.k] then d = V.new(it.k, it.v or "", function(s) warn("Zufallsgroesse " .. name .. ": " .. s) end) end
    end
    if not d and not map.multinomial then warn("Zufallsgroesse " .. name .. ": keine Verteilung angegeben") end
  end
  if d then d.var_name = name end
  return d
end

local function findvar(q, name)
  for _, v in ipairs(q.vars or {}) do if v.name == name then return v end end
end
-- Optionen lesen: m und Liste der Zufallsgroessen
local function read(q, wanted)
  for _, k in ipairs { "spec", "opts", "expr" } do q[k] = M.clean(q[k]) end
  local m, rest, mine, set = {}, {}, false, {}
  for _, it in ipairs(K.parse(q.opts or "").order) do
    if own[it.k] then mine = true set[#set + 1] = it.raw
    elseif experiment[it.k] then set[#set + 1] = it.raw
    elseif known[it.k] then m[it.k] = it.v == nil and true or it.v
      if it.k == "domain" then set[#set + 1] = it.raw end
    else rest[#rest + 1] = it.raw end
  end
  m.rest = table.concat(rest, ",")
  m.de = q.language ~= "en"
  local names = wanted and { wanted } or list(type(m.variable) == "string" and m.variable or nil)
  local vars = {}
  if mine then
    local d = build(names[1] or "X", table.concat(set, ","), q.spec, q)
    if d then vars[1] = d end
  else
    if #names == 0 then names = { q.current } end
    for _, n in ipairs(names) do
      local v = findvar(q, n)
      if not v then
        if n == "" or not n then warn("keine Zufallsgroesse: \\stochVariable oder Optionen wie binomial={n=10,p=0.5}")
        else warn("Zufallsgroesse '" .. n .. "' ist nicht angegeben (\\stochVariable)") end
      else
        local d = build(n, M.clean(v.text), M.clean(v.spec), q)
        if d then vars[#vars + 1] = d end
      end
    end
  end
  m.digits = math.tointeger(tonumber(m.digits or q.digits))
  m.auto = (m.format or q.format or "auto") == "auto"
  m.format = m.format or q.format or "auto"
  local d = vars[1]
  if m.auto then m.format = d and d.style or "decimal" end
  m.notation = m.notation or q.notation or "auto"
  if m.notation == "auto" then m.notation = m.de and "index" or "bar" end
  m.solutions = q.solutions
  m.fills = {}
  for i, c in ipairs(list(type(m.colors) == "string" and m.colors or nil)) do m.fills[i] = strip(c) end
  return vars, m
end

------------------------------------------------------------------------
-- 2. Zahlen und Ereignisse setzen
------------------------------------------------------------------------
-- Wahrscheinlichkeit; automatisch gewaehlte Brueche nur mit handlichem Nenner
local function prob(v, m, digits)
  local f = m.format
  if f == "integer" or f == "fraction" and (not Q.exact(v) or m.auto and v.d > 99999) then f = "decimal" end
  return M.number(v, { format = f, digits = digits or m.digits, de = m.de, reduce = true, small = 1e-300 })
end
-- Wert einer Groesse (nicht in Prozent)
local function amount(v, m, digits)
  if v == nil then return "\\text{" .. (m.de and "existiert nicht" or "does not exist") .. "}" end
  if type(v) == "number" then v = Q.lift(v) end
  if v.n and v.d == 1 then return (decimal(v.n, 0, m.de)) end
  if m.format == "fraction" and Q.exact(v) and not (m.auto and v.d > 99999) then
    return (v.n < 0 and "-" or "") .. "\\stochfrac{" .. abs(v.n) .. "}{" .. v.d .. "}"
  end
  local x = Q.value(v)
  if x == inf then return "\\infty" elseif x == -inf then return "-\\infty" end
  return decimal(x, digits or m.digits or 4, m.de)
end
local function neg(s) return s:match("^%-") and "(" .. s .. ")" or s end
local function rel(cut) return cut and " \\approx " or " = " end
local function eventtex(text, m)
  local s = V.normalize(text)
  s = s:gsub("(%d)%.(%d)", m.de and "%1{,}%2" or "%1.%2")
  s = s:gsub("<=", "\\le "):gsub(">=", "\\ge "):gsub("~=", "\\ne "):gsub("%*", "\\cdot ")
  s = s:gsub("%f[%a\\]mu%f[%A]", "\\mu "):gsub("%f[%a\\]sigma%f[%A]", "\\sigma ")
    :gsub("%f[%a\\]lambda%f[%A]", "\\lambda "):gsub("%f[%a\\]sqrt(%b())", "\\sqrt{%1}")
  for w, t in pairs(m.de and { ["and"] = " und ", ["or"] = " oder ", ["not"] = "nicht " } or { ["and"] = " and ", ["or"] = " or ", ["not"] = "not " }) do
    s = s:gsub("%s*%f[%a\\]" .. w .. "%f[%A]%s*", "\\text{" .. t .. "}")
  end
  return trim(s)
end
local function Ptex(a, b, m)
  if not b then return "P(" .. a .. ")" end
  if m.notation == "bar" then return "P(" .. a .. " \\mid " .. b .. ")" end
  return "P_{" .. b .. "}(" .. a .. ")"
end
-- mark: "15..25", "<=20", "20", "|X-mu|>=5"
local function region(s, d, m)
  local X = d.var_name
  s = strip(s)
  local a, b = s:match("^(.-)%.%.(.+)$")
  local t = V.normalize(s)
  if a then t = trim(a) .. "<=" .. X .. "<=" .. trim(b)
  elseif t:match("^%s*[<>=~]") then t = X .. t
  elseif not t:find("[<>=]") then t = X .. "=" .. t
  else t = s end
  local E, err = V.event(t, d, X)
  if not E then warn("mark: " .. err) return nil end
  E.tex = eventtex(t, m)
  return E
end
local function regions(d, m, key)
  local T = {}
  for _, s in ipairs(list(type(m[key]) == "string" and m[key] or nil)) do
    local E = region(s, d, m)
    if E then T[#T + 1] = E end
  end
  return T
end

------------------------------------------------------------------------
-- 3. Diagramme
------------------------------------------------------------------------
local function nice(span, n)
  local s = span / n
  local e = 10 ^ floor(math.log(s, 10))
  for _, f in ipairs { 1, 2, 2.5, 5, 10 } do if f * e >= s * 0.999 then return f * e end end
  return 10 * e
end
local function bounds(m, vars)
  local a, b = inf, -inf
  for _, d in ipairs(vars) do
    local u, v = d:range()
    a, b = min(a, u), max(b, v)
  end
  if type(m.range) == "string" then
    local u, v = strip(m.range):match("^%s*(.-)%s*%.%.%s*(.-)%s*$")
    u, v = u and V.number(u, vars[1]), v and V.number(v, vars[1])
    if u and v and u < v then return u, v, true end
    warn("range={a..b} nicht lesbar")
  end
  return a, b
end
-- Werte einer diskreten Zufallsgroesse zwischen a und b
local function support(d, a, b)
  if d.points then return V.values(d, { a, b, true, true }) end
  local T = {}
  local u, v = V.integers(d, { a, b, true, true })
  if v - u > 3000 then warn("Bereich mit mehr als 3000 Werten ist zu gross") v = u + 3000 end
  for k = u, v do T[#T + 1] = floor(k) end
  return T
end
local function coords(T) return G.coordinates(T) end

function L.draw_plot(vars, m, o)
  local d1 = vars[1]
  local disc = d1.discrete
  for _, d in ipairs(vars) do
    if (d.discrete or false) ~= (disc or false) then warn("diskrete und stetige Zufallsgroessen nicht in einem Bild") return end
  end
  local show = list(m.show)[1] or "probabilities"
  if show == "density" then show = "probabilities" end
  if show ~= "probabilities" and show ~= "cumulative" then warn("show=" .. show .. " unbekannt (probabilities, density, cumulative)") show = "probabilities" end
  local cum = show == "cumulative"
  local std = K.bool(m.standardized, false)
  if std and (#vars > 1 or not d1.var or d1.var <= 0) then warn("standardized braucht genau eine Zufallsgroesse mit Streuung") std = false end
  local mu, sg = d1.mean, d1.var and sqrt(d1.var)
  local a, b, fixed = bounds(m, vars)
  local function tx(x) return std and (x - mu) / sg or x end
  local function ty(y) return std and not cum and y * sg or y end
  local style = type(m.style) == "string" and m.style or not disc and "line" or cum and "steps" or std and "histogram" or "columns"
  local A, legend, top = {}, {}, 0
  local function add(opt, body, text)
    A[#A + 1] = "\\addplot[" .. opt .. (text and "" or ", forget plot") .. "] " .. body .. ";"
    if text then A[#A + 1] = "\\addlegendentry{" .. text .. "}" end
  end
  local approx = {}
  for _, w in ipairs(list(m.approximation == true and "normal" or m.approximation)) do approx[#approx + 1] = w end
  local leg = m.legend
  if leg == nil then leg = #vars > 1 or #approx > 0 end
  if leg == "false" then leg = false end
  local texts = type(leg) == "string" and leg ~= "true" and list(leg) or {}
  if m.labels and leg then for i, t in ipairs(list(m.labels)) do texts[i] = t end end
  local entries = 0
  local function entry(auto)
    if not leg then return nil end
    entries = entries + 1
    return texts[entries] and strip(texts[entries]) or auto
  end
  local function color(i) return m.fills[i] or hue(i) end
  local E = regions(d1, m, "mark")
  for _, e in ipairs(E) do
    local v, cut = prob(V.prob(d1, e), m)
    e.legend = "$" .. Ptex(e.tex, nil, m) .. rel(cut) .. v .. "$"
  end
  local numbers = K.bool(m.numbers, false)
  local ticks
  local xmin, xmax
  if disc then
    -- kleinster Abstand der Werte
    local gap = 1
    for _, d in ipairs(vars) do
      if d.points then for i = 2, #d.points do gap = min(gap, d.points[i] - d.points[i - 1]) end end
    end
    if d1.points and #vars == 1 and #d1.points > 1 then
      gap = inf
      for i = 2, #d1.points do gap = min(gap, d1.points[i] - d1.points[i - 1]) end
    end
    local bw = R.num(m["bar width"], style == "histogram" and 1 or 0.8) * gap
    xmin, xmax = a - 0.75 * gap, b + 0.75 * gap
    local w = bw / (cum and 1 or #vars)
    for i, d in ipairs(vars) do
      local Xs = support(d, a, b)
      local shift = (style == "columns" or style == "histogram") and not cum and (i - (#vars + 1) / 2) * w or 0
      local c = color(i)
      local parts = { { set = {}, c = c, text = "$" .. d.var_name .. "$" } }
      for k, e in ipairs(i == 1 and E or {}) do parts[k + 1] = { set = {}, c = m.fills[#vars + k] or hue(#vars + k), text = e.legend } end
      local all = {}
      for _, x in ipairs(Xs) do
        local y = cum and d:cdf(x) or d:f(x)
        top = max(top, ty(y))
        local at = 1
        for k = 2, #parts do if E[k - 1].holds(x) then at = k end end
        local p = { tx(x + shift), ty(y), x }
        all[#all + 1] = p
        local s = parts[at].set
        s[#s + 1] = p
      end
      if style == "polygon" or style == "steps" then
        local T = all
        if style == "steps" then
          T = { { tx(xmin), d:cdf(xmin) } }
          for _, p in ipairs(all) do
            T[#T + 1] = { p[1], T[#T][2] }
            T[#T + 1] = false
            T[#T + 1] = { p[1], p[2] }
          end
          T[#T + 1] = { tx(xmax), T[#T][2] }
        end
        add("stoch curve, draw=" .. c .. ", unbounded coords=jump", "coordinates {" .. coords(T) .. "}", entry(parts[1].text))
        parts[1].text = nil
        parts[1].silent = true
      end
      for k, p in ipairs(parts) do
        if #p.set > 0 or k > 1 then
          local opt, T = nil, coords(p.set)
          if style == "columns" or style == "histogram" then
            opt = "stoch bar, ybar, bar shift=0pt, bar width=" .. fmt(std and w / sg or w, 6) .. ", fill=" .. p.c .. (style == "histogram" and ", stoch histogram bar" or "")
            opt = opt .. ", area legend"
          elseif style == "sticks" then opt = "stoch stick, ycomb, draw=" .. p.c .. ", mark=*, mark options={fill=" .. p.c .. ", draw=" .. p.c .. "}"
          elseif style == "points" or style == "polygon" or style == "steps" then
            opt = "stoch point, only marks, mark=*, mark options={fill=" .. p.c .. ", draw=" .. p.c .. "}"
          else warn("style=" .. style .. " unbekannt (columns, histogram, sticks, points, polygon, steps)") style = "columns" return L.draw_plot(vars, setmetatable({ style = "columns" }, { __index = m }), o) end
          local t = not p.silent and entry(p.text) or nil
          if #p.set > 0 then add(opt, "coordinates {" .. T .. "}", t) end
        end
      end
      if numbers then
        for _, p in ipairs(all) do
          A[#A + 1] = "\\node[stoch number] at (axis cs:" .. G.num(p[1]) .. "," .. G.num(p[2]) .. ") {$" .. prob(Q.lift(cum and d:cdf(p[3]) or (d:exact(p[3]) or d:f(p[3]))), m, m.digits or (m.format == "percent" and 1 or 3)) .. "$};"
        end
      end
    end
    if not std then
      local Xs = {}
      local seen = {}
      for _, d in ipairs(vars) do
        for _, x in ipairs(support(d, a, b)) do if not seen[x] then seen[x] = true Xs[#Xs + 1] = x end end
      end
      table.sort(Xs)
      if #Xs > 16 then
        local s = max(1, floor(nice(b - a, 9) + 0.5))
        Xs = {}
        for x = math.ceil(a / s) * s, b, s do Xs[#Xs + 1] = x end
      end
      ticks = Xs
    end
  else
    local w = b - a
    xmin, xmax = a, b
    if not fixed then
      for _, d in ipairs(vars) do
        if d.lo == a then xmin = a - 0.12 * w end
        if d.hi == b then xmax = b + 0.12 * w end
      end
    end
    local lines = {}
    for i, d in ipairs(vars) do
      local F = cum and function(x) return d:cdf(x) end or function(x) return d:f(x) end
      -- Abschnitte zwischen den Spruengen der Dichte
      local cuts = { xmin }
      for _, x in ipairs({ d.lo, d.hi }) do if x > xmin and x < xmax and not cum then cuts[#cuts + 1] = x end end
      cuts[#cuts + 1] = xmax
      local T = {}
      for k = 2, #cuts do
        local u, v = cuts[k - 1], cuts[k]
        local h = (v - u) * 1e-9
        for _, p in ipairs(G.sample(function(x) return ty(F(min(max(x, u + h), v - h))) end, u, v, { n = 240, poles = false })) do
          if p then T[#T + 1] = { tx(p[1]), p[2] } end
        end
      end
      lines[i] = { T = T, d = d, F = F }
      -- Pole: Hoehe begrenzen
      if d.pole and not cum then
        local H = {}
        for _, p in ipairs(T) do H[#H + 1] = p[2] end
        table.sort(H)
        top = max(top, 1.6 * (H[max(1, floor(#H * 0.93))] or 1))
      else for _, p in ipairs(T) do top = max(top, p[2]) end end
    end
    for k, e in ipairs(E) do
      local l, first = lines[1], true
      for _, I in ipairs(V.intervals(e)) do
        local u, v = max(I[1], xmin), min(I[2], xmax)
        if v > u then
          local h = (v - u) * 1e-9
          local S = { { tx(u), 0 } }
          for _, p in ipairs(G.sample(function(x) return ty(l.F(min(max(x, u + h), v - h))) end, u, v, { n = 120, poles = false })) do
            if p then S[#S + 1] = { tx(p[1]), min(p[2], 3 * top) } end
          end
          S[#S + 1] = { tx(v), 0 }
          add("stoch region, draw=none, fill=" .. (m.fills[#vars + k] or hue(#vars + k)) .. ", area legend", "coordinates {" .. coords(S) .. "} \\closedcycle", first and entry(e.legend) or nil)
          first = false
        end
      end
    end
    for i, l in ipairs(lines) do
      for _, p in ipairs(l.T) do p[2] = min(p[2], 3 * top) end
      add("stoch curve, draw=" .. color(i), "coordinates {" .. coords(l.T) .. "}", entry("$" .. l.d.var_name .. "$"))
    end
  end
  -- Naeherungen
  for k, w in ipairs(approx) do
    local c = m.fills[#vars + #E + k] or hue(#vars + #E + k)
    if w == "normal" and sg and sg > 0 then
      local N = V.new("normal", "mu=" .. string.format("%.15g", mu) .. ",sigma=" .. string.format("%.15g", sg))
      local T = {}
      for _, p in ipairs(G.sample(function(x) return ty(cum and N:cdf(x + (disc and 0.5 or 0)) or N:f(x)) end, xmin, xmax, { n = 200 })) do
        T[#T + 1] = { tx(p[1]), p[2] }
        top = max(top, p[2])
      end
      add("stoch curve, draw=" .. c, "coordinates {" .. coords(T) .. "}", entry(std and (cum and "$\\Phi$" or "$\\varphi$") or m.de and "Normalverteilung" or "normal distribution"))
    elseif w == "poisson" and disc then
      local N = V.new("poisson", "lambda=" .. string.format("%.15g", mu))
      local T = {}
      for _, x in ipairs(support(N, a, b)) do
        T[#T + 1] = { tx(x), ty(cum and N:cdf(x) or N:f(x)) }
        top = max(top, T[#T][2])
      end
      add("stoch point, only marks, mark=*, mark options={fill=" .. c .. ", draw=" .. c .. "}", "coordinates {" .. coords(T) .. "}", entry(m.de and "Poissonverteilung" or "Poisson distribution"))
    else warn("approximation=" .. w .. " geht hier nicht (normal, poisson)") end
  end
  if top <= 0 then top = 1 end
  -- Erwartungswert und Sigma-Umgebungen
  local sig = {}
  for _, s in ipairs(list(type(m.sigma) == "string" and m.sigma or m.sigma and "1" or nil)) do sig[#sig + 1] = K.eval(s) end
  local lines = K.bool(m.mean, false) or #sig > 0
  local ymax = top * (lines and 1.2 or numbers and 1.15 or 1.08)
  if cum and not lines and not numbers then ymax = 1.08 end
  local function vertical(x, text, st)
    if x and tx(x) >= tx(xmin) and tx(x) <= tx(xmax) then
      local X = G.num(tx(x))
      A[#A + 1] = "\\draw[" .. st .. "] (axis cs:" .. X .. ",0) -- (axis cs:" .. X .. "," .. G.num(top * 1.1) .. ") node[stoch line label] {$" .. text .. "$};"
    end
  end
  if lines and not mu then warn("diese Zufallsgroesse hat keinen Erwartungswert") lines = false end
  if lines then
    vertical(mu, std and "0" or "\\mu", "stoch mean line")
    for _, s in ipairs(sig) do
      if sg then
        local t = (close(s, 1) and not std) and "" or (decimal(s, 2, m.de))
        vertical(mu - s * sg, std and "-" .. t or "\\mu-" .. t .. "\\sigma", "stoch sigma line")
        vertical(mu + s * sg, std and t or "\\mu+" .. t .. "\\sigma", "stoch sigma line")
      end
    end
  end
  -- Achsen
  local opt = { "stoch axis", "xmin=" .. G.num(tx(xmin)), "xmax=" .. G.num(tx(xmax)), "ymin=0", "ymax=" .. G.num(ymax) }
  local rest = K.parse(m.rest).map
  if ticks and not rest.xtick then
    -- schmale Bilder: ganze Zahlen ausduennen, damit sich die Beschriftung nicht ueberdeckt
    local wide = type(rest.width) == "string" and tonumber(rest.width:match("^%s*([%d.]+)%s*cm%s*$"))
    local whole, digits = true, 1
    for _, x in ipairs(ticks) do whole = whole and x == floor(x) digits = max(digits, #fmt(x)) end
    if wide and whole and #ticks > 2 then
      local per = max(0.5, wide - 1.7) / (tx(xmax) - tx(xmin))
      local s = 1
      for _, k in ipairs{ 1, 2, 5, 10, 20, 50, 100, 200, 500, 1000 } do s = k if k * per >= 0.17 * digits + 0.08 then break end end
      if ticks[2] - ticks[1] < s then
        local Y = {}
        for x = math.ceil(ticks[1] / s) * s, ticks[#ticks], s do Y[#Y + 1] = floor(x) end
        if #Y > 1 then ticks = Y end
      end
    end
    local X, T = {}, {}
    for _, x in ipairs(ticks) do
      X[#X + 1] = G.num(x)
      local t
      for _, e in ipairs(d1.points and d1.table or {}) do if close(e.x, x) then t = amount(e.xq, m) end end
      T[#T + 1] = "{$" .. (t or decimal(x, 4, m.de)) .. "$}"
    end
    opt[#opt + 1] = "xtick={" .. table.concat(X, ",") .. "}"
    if not rest.xticklabels then opt[#opt + 1] = "xticklabels={" .. table.concat(T, ",") .. "}" end
  end
  if not rest.ytick then
    local s = nice(cum and 1 or top, 5)
    local Y, T = {}, {}
    for i = 0, 20 do
      local y = i * s
      if y > (cum and 1.0001 or min(ymax, lines and top * 1.05 or ymax)) then break end
      Y[#Y + 1] = G.num(y)
      T[#T + 1] = "{$" .. (m.format == "percent" and disc and not std and fmt(y * 100, 4):gsub("%.", m.de and "{,}" or ".") .. "\\stochpercent " or (decimal(y, 6, m.de))) .. "$}"
    end
    opt[#opt + 1] = "ytick={" .. table.concat(Y, ",") .. "}"
    if not rest.yticklabels then opt[#opt + 1] = "yticklabels={" .. table.concat(T, ",") .. "}" end
  end
  local X = #vars == 1 and d1.var_name or nil
  local k = disc and not d1.points and "k" or "x"
  if std then k = "z" end
  local yl
  if std then yl = cum and "P(Z\\le z)" or disc and "\\sigma\\cdot P(" .. X .. "=" .. (d1.points and "x" or "k") .. ")" or "\\varphi(z)"
  elseif cum then yl = "P(" .. (X or "X") .. "\\le " .. k .. ")"
  elseif disc then yl = "P(" .. (X or "X") .. "=" .. k .. ")" else yl = "f(x)" end
  opt[#opt + 1] = "xlabel={$" .. k .. "$}, ylabel={$" .. yl .. "$}"
  if m.rest ~= "" then opt[#opt + 1] = m.rest end
  o:emit("\\begin{axis}[" .. table.concat(opt, ", ") .. "]")
  for _, s in ipairs(A) do o:emit(s) end
  o:emit("\\end{axis}")
end

------------------------------------------------------------------------
-- 4. Tabellen
------------------------------------------------------------------------
-- Raster: T[i][j] Text, hr/hc Zahl der Kopfzeilen und -spalten, o.marks[i][j] Farbe
local function gridtable(T, m, o, c)
  local hr, hc = c.hr or 1, c.hc or 1
  local W, X, Y = {}, { 0 }, { 0 }
  local nr, nc = #T, 0
  for i, r in ipairs(T) do
    nc = max(nc, #r)
    for j, s in ipairs(r) do W[j] = max(W[j] or 0, width(s)) end
  end
  local body = 0
  for j = hc + 1, nc do body = max(body, W[j]) end
  for j = 1, nc do
    local w = j <= hc and max(0.7, W[j] + 0.35) or (c.even ~= false and body or W[j]) + 0.35
    if j > hc then w = R.num(m["cell width"], max(0.75, w)) else w = R.num(m["head width"], w) end
    X[j + 1] = X[j] + w
  end
  for i, r in ipairs(T) do
    local tall
    for _, s in ipairs(r) do if s:find("\\stochfrac") then tall = true end end
    Y[i + 1] = Y[i] - R.num(i > hr and m["cell height"] or nil, tall and 0.85 or c.tight and i > hr and 0.46 or 0.6)
  end
  for i = 1, nr do
    for j = 1, nc do
      local h = c.marks and c.marks[i] and c.marks[i][j]
      if h then
        o:emit("\\path[stoch highlight cell, fill=" .. h .. "] " .. o:co({ X[j] + 0.05, Y[i] - 0.05 }) .. " rectangle " .. o:co({ X[j + 1] - 0.05, Y[i + 1] + 0.05 }) .. ";")
      end
    end
  end
  for i, r in ipairs(T) do
    for j, s in ipairs(r) do
      o:node((i <= hr or j <= hc) and "stoch head, name=" .. o.name .. "-" .. (i - hr) .. "-" .. (j - hc) or "stoch cell, name=" .. o.name .. "-" .. (i - hr) .. "-" .. (j - hc),
        { (X[j] + X[j + 1]) / 2, (Y[i] + Y[i + 1]) / 2 }, s ~= "" and "$" .. s .. "$" or "")
    end
  end
  for j = 2, nc do if j ~= hc + 1 then o:line("stoch table line", { X[j], 0 }, { X[j], Y[nr + 1] }) end end
  for i = 2, nr do
    if i ~= hr + 1 and not (c.tight and i > hr and not (c.breaks and c.breaks[i])) then
      o:line((c.breaks and c.breaks[i]) and "stoch table rule" or "stoch table line", { 0, Y[i] }, { X[nc + 1], Y[i] })
    end
  end
  o:line("stoch table rule", { X[hc + 1], 0 }, { X[hc + 1], Y[nr + 1] })
  o:line("stoch table rule", { 0, Y[hr + 1] }, { X[nc + 1], Y[hr + 1] })
  o:rect("stoch table frame", 0, 0, X[nc + 1], Y[nr + 1])
end

function L.draw_dtable(vars, m, o)
  local d = vars[1]
  if not d.discrete then warn("eine Wertetabelle gibt es fuer diskrete Zufallsgroessen") return end
  local a, b = bounds(m, { d })
  local X = support(d, a, b)
  local name = d.var_name
  local kinds = list(m.show)
  if #kinds == 0 then kinds = { "probabilities" } end
  local gaps = M.gapper(m)
  local full = a <= d.lo and b >= d.hi
  local mu = d.meanq or Q.lift(d.mean or 0)
  local heads, C = { d.points and "x" or "k" }, {}
  for i, k in ipairs(kinds) do
    if k == "probabilities" then heads[i + 1] = "P(" .. name .. "=" .. heads[1] .. ")"
    elseif k == "cumulative" then heads[i + 1] = "P(" .. name .. "\\le " .. heads[1] .. ")"
    elseif k == "products" then heads[i + 1] = heads[1] .. "\\cdot P(" .. name .. "=" .. heads[1] .. ")"
    elseif k == "deviations" then heads[i + 1] = "(" .. heads[1] .. "-\\mu)^2\\cdot P(" .. name .. "=" .. heads[1] .. ")"
    else warn("show=" .. k .. " unbekannt (probabilities, cumulative, products, deviations)") heads[i + 1] = "?" end
  end
  local E = regions(d, m, "mark")
  local sum, total = K.bool(m.sums, false), {}
  for i, x in ipairs(X) do
    local e
    for _, t in ipairs(d.points and d.table or {}) do if close(t.x, x) then e = t end end
    local xq = e and e.xq or Q.lift(x)
    local p = d:exact(x) or Q.float(d:f(x))
    local r = { (amount(xq, m)) }
    for j, k in ipairs(kinds) do
      local v
      if k == "probabilities" then v = p
      elseif k == "cumulative" then v = V.prob(d, { holds = function(y) return y <= x + 1e-9 end, at = { x } })
      elseif k == "products" then v = xq * p
      elseif k == "deviations" then v = (xq - mu) * (xq - mu) * p
      else v = Q.new(0) end
      if k ~= "cumulative" then total[j] = (total[j] or Q.new(0)) + v end
      r[j + 1] = gaps.slot((k == "probabilities" or k == "cumulative") and (prob(v, m)) or (amount(v, m)), false)
    end
    C[i] = r
  end
  if sum and full then
    local r = { "\\text{" .. (m.de and "Summe" or "Total") .. "}" }
    for j, k in ipairs(kinds) do
      local v = total[j]
      r[j + 1] = gaps.slot(k == "cumulative" and "" or k == "probabilities" and (prob(v, m)) or (k == "products" and "E(" .. name .. ")=" or "V(" .. name .. ")=") .. amount(v, m), false)
    end
    r.sum = true
    C[#C + 1] = r
  elseif sum then warn("sums braucht alle Werte; range weglassen") end
  gaps.choose()
  for _, r in ipairs(C) do for j = 2, #r do r[j] = r[j]() end end
  local down = m.orientation == "vertical" or m.orientation ~= "horizontal" and #X > 10
  local T, marks, breaks = { heads }, {}, {}
  for i, r in ipairs(C) do
    T[i + 1] = r
    for k, e in ipairs(E) do
      if not r.sum and e.holds(X[i]) then
        marks[i + 1] = {}
        for j = 1, #r do marks[i + 1][j] = m.fills[k] or hue(k) end
      end
    end
    if r.sum then breaks[i + 1] = true end
  end
  if not down then
    local S, N = {}, {}
    for j = 1, #heads do
      S[j], N[j] = {}, {}
      for i = 1, #T do S[j][i] = T[i][j] N[j][i] = marks[i] and marks[i][j] end
    end
    gridtable(S, m, o, { marks = N, even = not sum })
  else gridtable(T, m, o, { marks = marks, breaks = breaks, even = false }) end
end

-- Liste aus Zahlen: {5,10}, {0.1,0.2,...,0.5}, {0..20}
local function numbers(s, default)
  local T = {}
  if s == true or s == nil then s = default end
  local A = list(s)
  for i, e in ipairs(A) do
    local a, b = e:match("^(.-)%.%.([^%.].*)$")
    if (e == "..." or e == "\\dots" or e == "\\ldots") and #T >= 2 and A[i + 1] then
      local st, stop = Q.lift(T[#T]) - T[#T - 1], number(A[i + 1])
      while #T < 500 and Q.cmp(T[#T] + st, stop) < 0 do T[#T + 1] = T[#T] + st end
    elseif a and number(a) and number(b) then
      for x = floor(Q.value(number(a))), floor(Q.value(number(b))) do T[#T + 1] = Q.new(x) end
    else
      local x = number(e)
      if x then T[#T + 1] = x else warn("Zahl '" .. e .. "' nicht lesbar") end
    end
  end
  return T
end
local function fixed(x, n, m)
  local s = string.format("%." .. n .. "f", x + (x < 0 and -1e-13 or 1e-13))
  return m.de and (s:gsub("%.", "{,}")) or s
end
-- true, wenn der Bruch keine abbrechende Dezimalzahl ist
local function periodic(p)
  if not Q.exact(p) then return false end
  local d = p.d
  while d % 2 == 0 do d = d // 2 end
  while d % 5 == 0 do d = d // 5 end
  return d ~= 1
end
function L.draw_binomialtable(m, o)
  local N, Ps = numbers(m.n, "10"), numbers(m.p, "{0.1,0.2,...,0.5}")
  local cum = K.bool(m.cumulative, false)
  local dg = m.digits or 4
  local T, breaks, marks = { { "n", "k" } }, {}, {}
  for _, p in ipairs(Ps) do table.insert(T[1], (amount(p, { de = m.de, format = periodic(p) and "fraction" or "decimal", digits = 6 }))) end
  for i, nq in ipairs(N) do
    local n = floor(Q.value(nq))
    local a, b = 0, n
    if type(m.range) == "string" then
      local u, v = strip(m.range):match("^(.-)%.%.(.+)$")
      a, b = max(0, K.eval(u) or 0), min(n, K.eval(v) or n)
    end
    local ds = {}
    for j, p in ipairs(Ps) do ds[j] = V.new("binomial", "n=" .. n .. ",p=" .. tostring(p), warn) end
    for k = floor(a), floor(b) do
      local r = { k == a and tostring(n) or "", tostring(k) }
      if k == a and i > 1 then breaks[#T + 1] = true end
      for j, d in ipairs(ds) do r[j + 2] = fixed(cum and d:cdf(k) or d:f(k), dg, m) end
      T[#T + 1] = r
      for c, s in ipairs(list(type(m.mark) == "string" and m.mark or nil)) do
        if K.eval(s) == k then
          marks[#T] = {}
          for j = 3, #r do marks[#T][j] = hue(c) end
        end
      end
    end
  end
  if #T > 400 then warn("Tabelle mit mehr als 400 Zeilen; range benutzen") return end
  gridtable(T, m, o, { hc = 2, tight = true, breaks = breaks, marks = marks })
end
function L.draw_normaltable(m, o)
  local a, b = 0, 3
  if type(m.range) == "string" then
    local u, v = strip(m.range):match("^(.-)%.%.(.+)$")
    a, b = u and K.eval(u) or 0, v and K.eval(v) or 3
  end
  local T = { { "z" } }
  for j = 0, 9 do T[1][j + 2] = fixed(j / 100, 2, m) end
  local marks = {}
  for i = floor(a * 10 + 0.5), floor(b * 10 + 0.5) do
    local r = { fixed(i / 10, 1, m) }
    for j = 0, 9 do
      local z = i / 10 + j / 100
      r[j + 2] = fixed((V.phi(z)), m.digits or 4, m)
      for c, s in ipairs(list(type(m.mark) == "string" and m.mark or nil)) do
        local x = K.eval(s)
        if x and abs(x - z) < 0.0049 then marks[#T + 1] = marks[#T + 1] or {} marks[#T + 1][j + 2] = hue(c) end
      end
    end
    T[#T + 1] = r
  end
  gridtable(T, m, o, { tight = true, marks = marks })
end
function L.draw_quantiletable(m, o)
  local kind = type(m.distribution) == "string" and m.distribution or "student"
  if kind == "chi" then kind = "chi squared" end
  if kind ~= "student" and kind ~= "chi squared" and kind ~= "normal" then warn("distribution=" .. kind .. " unbekannt (student, chi squared, normal)") return end
  local lv = numbers(m.levels, "{0.9,0.95,0.975,0.99,0.995}")
  local T = { { kind == "normal" and "p" or "n" } }
  for j, p in ipairs(lv) do T[1][j + 1] = (decimal(Q.value(p), 6, m.de)) end
  for _, n in ipairs(kind == "normal" and { Q.new(0) } or numbers(m.df, "{1..10}")) do
    local d = V.new(kind, kind == "normal" and "" or "df=" .. tostring(n), warn)
    if not d then return end
    local r = { kind == "normal" and "z_p" or (decimal(Q.value(n), 2, m.de)) }
    for j, p in ipairs(lv) do r[j + 1] = fixed(d:quantile(Q.value(p)), m.digits or 3, m) end
    T[#T + 1] = r
  end
  gridtable(T, m, o, { tight = kind ~= "normal" })
end

------------------------------------------------------------------------
-- 4b. Kenngroessen: Tabelle und erzeugende Funktionen im Bild
------------------------------------------------------------------------
-- Schluessel -> Art, Name deutsch, Name englisch, Name im Formelsatz
local props = {
  point = { "sym" }, cdf = { "sym" }, mgf = { "fun" }, pgf = { "fun" }, cf = { "fun" },
  mean = { "num", "Erwartungswert", "expected value" }, var = { "num", "Varianz", "variance" },
  sd = { "num", "Standardabweichung", "standard deviation" }, cv = { "num", "Variationskoeffizient", "coefficient of variation" },
  skewness = { "num", "Schiefe", "skewness" }, kurtosis = { "num", "Wölbung", "kurtosis" }, excess = { "num", "Exzess", "excess kurtosis" },
  mode = { "num", "Modus", "mode" }, median = { "num", "Median", "median" }, quartiles = { "num", "Quartile", "quartiles" },
  entropy = { "num", "Entropie", "entropy" },
}
props.point[2], props.point[3] = "Wahrscheinlichkeit", "probability"
props.cdf[2], props.cdf[3] = "Verteilungsfunktion", "distribution function"
props.mgf[2], props.mgf[3] = "momenterzeugende Funktion", "moment generating function"
props.pgf[2], props.pgf[3] = "wahrscheinlichkeitserz. Funktion", "probability gen. function"
props.cf[2], props.cf[3] = "charakteristische Funktion", "characteristic function"
local alias = { variance = "var", expectation = "mean", sigma = "sd", density = "point", probability = "point", formula = "point", quantiles = "quartiles" }
local everything = { "point", "cdf", "mean", "var", "sd", "cv", "skewness", "kurtosis", "excess", "mode", "median", "entropy", "mgf", "pgf", "cf" }
local standard = { "mean", "var", "sd", "cv", "skewness", "kurtosis", "mode", "median" }
local functions = { mgf = "M", pgf = "G", cf = "\\varphi" }
-- Zeichen vor dem Gleichheitszeichen
local function head(k, X, arg, m)
  local de = m.de
  if functions[k] then return functions[k] .. "_{" .. X .. "}(" .. (arg or k == "pgf" and "z" or "t") .. ")" end
  if k == "mean" then return "E(" .. X .. ")" elseif k == "var" then return "V(" .. X .. ")" elseif k == "sd" then return "\\sigma(" .. X .. ")" end
  if k == "cdf" then return "F(" .. (arg or "x") .. ")" end
  return "\\text{" .. ({ cv = de and "VarK" or "CV", skewness = de and "Schiefe" or "Skew", kurtosis = de and "Wölbung" or "Kurt", excess = de and "Exzess" or "Excess",
    mode = de and "Modus" or "mode", median = de and "Median" or "median", entropy = "H" })[k] .. "}(" .. X .. ")"
end
local function modetex(d, m)
  local v = C.mode(d)
  if v then return amount(v, m) end
  return "\\text{" .. (m.de and "nicht eindeutig" or "not unique") .. "}"
end
local function measure(d, k)
  if k == "mean" then return d.meanq or C.mean(d) elseif k == "var" then return d.varq or C.var(d) end
  if k == "median" then return d:quantile(0.5) end
  return C[k](d)
end
-- wo die Funktion existiert
local function where(d, k, m)
  if k == "cf" then return m.de and "alle $t$" or "all $t$" end
  local b = C.domain(d)
  if k == "pgf" then
    if not b or b == inf then return m.de and "alle $z$" or "all $z$" end
    return "$|z|" .. (b > 0 and "<" or "\\le ") .. (amount(b > 0 and math.exp(b) or 1, m)) .. "$"
  end
  if b == -1 then return m.de and "existiert nicht" or "does not exist" end
  if not b then return "" end
  if b == inf then return m.de and "alle $t$" or "all $t$" end
  return b == 0 and "$t\\le 0$" or (d.name == "logistic" or d.name == "laplace") and "$|t|<" .. (amount(b, m)) .. "$" or "$t<" .. (amount(b, m)) .. "$"
end
function L.draw_properties(vars, m, o)
  local show = list(m.show)
  if #show == 0 then show = standard elseif show[1] == "all" then show = everything end
  local single = #vars == 1
  local formulas = K.bool(m.formulas, single)
  local values = K.bool(m.values, true)
  if formulas and not single then warn("formulas geht nur mit einer Zufallsgroesse") formulas = false end
  local gaps = M.gapper(m)
  local rows = {}
  local S = formulas and C.symbols(vars[1]) or {}
  for _, k in ipairs(show) do
    k = alias[k] or k
    local e = props[k]
    if not e then warn("\\stochProperties: show=" .. k .. " unbekannt (" .. table.concat(everything, ", ") .. ", quartiles, all)")
    else
      local d = vars[1]
      local X = d.var_name
      local name = m.de and e[2] or e[3]
      if k == "point" and not d.discrete then name = m.de and "Dichte" or "density" end
      local r, some = { name }, false
      if formulas then
        local f = S[k]
        if k == "sd" then f = "\\sqrt{V(" .. X .. ")}" end
        if k ~= "point" and k ~= "cdf" and e[1] == "num" and not f then f = nil end
        if k == "point" and d.expr then f = nil end
        local l = k == "point" and (d.discrete and "P(" .. X .. "=k)" or "f(x)") or k == "quartiles" and "Q_1,Q_2,Q_3" or head(k, single and X or "X", nil, m)
        r[2] = "$\\displaystyle " .. l .. (f and "=" .. f or "") .. "$"
        some = f ~= nil
      end
      if values then
        for _, v in ipairs(vars) do
          local s = ""
          if e[1] == "num" then
            some = true
            if k == "mode" then s = "$" .. modetex(v, m) .. "$"
            elseif k == "quartiles" then
              local T = {}
              for i = 1, 3 do T[i] = amount(v:quantile(i / 4), m) end
              s = "$" .. table.concat(T, m.de and ";\\ " or ",\\ ") .. "$"
            else s = "$" .. amount(measure(v, k), m) .. "$" end
            s = gaps.slot(s, false)
          elseif e[1] == "fun" then
            if k ~= "pgf" or v.discrete and v.lo >= 0 then s = where(v, k, m) some = some or not formulas else some = false end
          end
          r[#r + 1] = s
        end
      end
      if some then rows[#rows + 1] = r end
    end
  end
  gaps.choose()
  local out = {}
  if #vars > 1 or m.header == true or m.header == "true" then
    local r = { "" }
    if formulas then r[2] = m.de and "Formel" or "formula" end
    if values then for i, v in ipairs(vars) do
      local t = type(m.labels) == "string" and list(m.labels)[i]
      r[#r + 1] = t and strip(t) or "$" .. v.var_name .. "$"
    end end
    out[1] = table.concat(r, "&") .. "\\\\\\hline"
  end
  for i, r in ipairs(rows) do
    for j = 1, #r do if type(r[j]) == "function" then r[j] = r[j]() end end
    local all = table.concat(r)
    local tall = all:find("\\[d]?frac") or all:find("stochfrac") or all:find("\\sum") or all:find("\\int") or all:find("\\begin{cases}")
    out[#out + 1] = table.concat(r, "&") .. (all:find("\\begin{cases}") and "\\rule[-4.6ex]{0pt}{10.2ex}" or (all:find("\\sum") or all:find("\\frac{\\binom")) and "\\rule[-3.6ex]{0pt}{8.4ex}" or tall and "\\rule[-2.8ex]{0pt}{6.8ex}" or "\\rule[-1.1ex]{0pt}{3.7ex}") .. "\\\\" .. (i < #rows and "\\hline" or "")
  end
  local cols = "l" .. (formulas and "|l" or "") .. (values and string.rep("|" .. (single and "l" or "c"), #vars) or "")
  o:emit("\\node[stoch properties] (" .. o.name .. ") at (0,0) {\\begin{tabular}{|" .. cols .. "|}\\hline " .. table.concat(out, " ") .. "\\hline\\end{tabular}};")
end

-- show=mgf, pgf, cf im Diagramm
local function draw_generating(vars, m, o, kind)
  local A = {}
  local function add(opt, T, text)
    A[#A + 1] = "\\addplot[" .. opt .. (text and "" or ", forget plot") .. "] coordinates {" .. coords(T) .. "};"
    if text then A[#A + 1] = "\\addlegendentry{" .. text .. "}" end
  end
  local a, b
  if type(m.range) == "string" then
    local u, v = strip(m.range):match("^%s*(.-)%s*%.%.%s*(.-)%s*$")
    a, b = u and K.eval(u), v and K.eval(v)
    if not a or not b or a >= b then warn("range={a..b} nicht lesbar") a, b = nil, nil end
  end
  if not a then
    local s = 0
    for _, d in ipairs(vars) do s = max(s, 1 / max(1e-9, min(d.var and d.var > 0 and sqrt(d.var) or inf, (d:quantile(0.75) - d:quantile(0.25)) / 1.35 > 0 and (d:quantile(0.75) - d:quantile(0.25)) / 1.35 or inf))) end
    if s == 0 or s > 1e8 then s = 1 end
    if kind == "pgf" then a, b = 0, 1
    elseif kind == "cf" then a, b = -4 * s, 4 * s
    else
      a, b = -1.5 * s, 1.5 * s
      for _, d in ipairs(vars) do local t = C.domain(d) if t and t < inf then b = min(b, max(0, 0.9 * t)) end end
    end
  end
  local texts = type(m.legend) == "string" and m.legend ~= "true" and m.legend ~= "false" and list(m.legend) or {}
  local leg = m.legend
  if leg == nil then leg = #vars > 1 or kind == "cf" end
  if leg == "false" then leg = false end
  local lo, hi, count = 0, 0, 0
  local function color(i) return m.fills[i] or hue(i) end
  local Y = {}
  for i, d in ipairs(vars) do
    local h = head(kind, d.var_name, nil, m)
    local P1, P2 = {}, {}
    for j = 0, 120 do
      local x = a + (b - a) * j / 120
      local u, v
      if kind == "cf" then u, v = C.cf(d, x) else u = C[kind](d, x) end
      if u and u < inf then P1[#P1 + 1] = { x, u } Y[#Y + 1] = u if kind == "cf" then P2[#P2 + 1] = { x, v } lo = min(lo, u, v) end hi = max(hi, u) end
    end
    if #P1 < 2 then warn(kind .. " existiert fuer " .. d.var_name .. " im gezeigten Bereich nicht") else
      local function text(auto) count = count + 1 return leg and (texts[count] and strip(texts[count]) or auto) or nil end
      if kind == "cf" then
        add("stoch curve, draw=" .. color(2 * i - 1), P1, text("$\\operatorname{Re}" .. h .. "$"))
        add("stoch curve, stoch imaginary, draw=" .. color(2 * i), P2, text("$\\operatorname{Im}" .. h .. "$"))
      else add("stoch curve, draw=" .. color(i), P1, text("$" .. h .. "$")) end
    end
  end
  if #A == 0 then o:emit("\\node[red] at (0,0) {??};") return end
  local v = kind == "pgf" and "z" or "t"
  local opt = { "stoch axis", "xmin=" .. G.num(a), "xmax=" .. G.num(b), "ymin=" .. G.num(kind == "cf" and lo * 1.1 or 0), "ymax=" .. G.num(hi * 1.1) }
  if kind == "cf" then opt[#opt + 1] = "axis x line=middle, axis y line=middle, xlabel style={at={(ticklabel* cs:1)}, anchor=south east, yshift=4pt}, ylabel style={at={(ticklabel* cs:1)}, anchor=west}" end
  opt[#opt + 1] = "xlabel={$" .. v .. "$}, ylabel={$" .. head(kind, #vars == 1 and vars[1].var_name or "X", nil, m) .. "$}"
  if m.rest ~= "" then opt[#opt + 1] = m.rest end
  o:emit("\\begin{axis}[" .. table.concat(opt, ", ") .. "]")
  for _, s in ipairs(A) do o:emit(s) end
  o:emit("\\end{axis}")
end
local plain = L.draw_plot
function L.draw_plot(vars, m, o)
  local k = list(m.show)[1]
  k = ({ ["moment generating"] = "mgf", ["probability generating"] = "pgf", characteristic = "cf" })[k] or k
  if functions[k] then
    if k == "pgf" then for _, d in ipairs(vars) do if not d.discrete or d.lo < 0 then warn("eine wahrscheinlichkeitserzeugende Funktion gibt es nur fuer Zufallsgroessen mit den Werten 0, 1, 2, ..") return end end end
    return draw_generating(vars, m, o, k)
  end
  return plain(vars, m, o)
end

function L.run(q)
  D.movable(q, warn)
  local o = D.output("stoch")
  local free = q.cmd ~= "plot" and q.cmd ~= "dtable" and q.cmd ~= "properties"
  local vars, m
  if free then
    -- Tafeln ohne Zufallsgroesse
    local s, r = D.split(M.clean(q.opts or ""), known)
    m = s
    m.rest, m.de, m.digits = r, q.language ~= "en", math.tointeger(tonumber(m.digits or q.digits))
  else vars, m = read(q) end
  o.name = type(m.name) == "string" and m.name or "stoch"
  if free or #vars > 0 then
    if q.cmd ~= "plot" then o:emit("\\begin{scope}[" .. m.rest .. "]") end
    if free then L["draw_" .. q.cmd](m, o) else L["draw_" .. q.cmd](vars, m, o) end
    if q.cmd ~= "plot" then o:emit("\\end{scope}") end
  else o:emit("\\node[red] at (0,0) {??};") end
  o:write(q)
end

------------------------------------------------------------------------
-- 5. Werte und Rechnungen
------------------------------------------------------------------------
local moments = { E = "mean", V = "var", Var = "var", sigma = "sd", median = "median", mode = "mode", quantile = "quantile", density = "density",
  skewness = "skewness", kurtosis = "kurtosis", excess = "excess", cv = "cv", VarK = "cv", CV = "cv", entropy = "entropy",
  cdf = "cdf", mgf = "mgf", pgf = "pgf", cf = "cf" }
-- Gehoert der Ausdruck zu einer Zufallsgroesse? -> Name
local function mentions(q)
  local e = " " .. M.clean(q.expr or "") .. " "
  local opts = K.parse(q.opts or "").map
  for k in pairs(own) do if opts[k] then return type(opts.variable) == "string" and strip(opts.variable) or "X" end end
  for k in pairs(experiment) do if opts[k] then return nil end end
  for _, it in ipairs(K.parse(q.opts or "").order) do if it.v and P.split(it.k) then return nil end end
  -- ein Ereignis einer Zufallsgroesse enthaelt immer einen Vergleich, P(S|G) meint also das Modell
  if e:find("^%s*P") and not e:find("[=<>]") and not e:find("\\[lgn]e") and not e:find("\\in%f[%A]") then return nil end
  local hit
  for _, v in ipairs(q.vars or {}) do
    if e:find("%f[%w_\\]" .. v.name:gsub("%p", "%%%0") .. "%f[^%w_]") and (not hit or #v.name > #hit) then hit = v.name end
  end
  if not hit then return nil end
  -- X steht in Bernoulli-Ketten fuer die Trefferzahl: das zuletzt Angegebene gilt
  if q.last == "model" and (q.spec or ""):find("bernoulli") and hit == "X" then return nil end
  return hit
end
-- P(A|B): der Strich, neben dem beide Seiten lesbar sind
local function splitgiven(s, d, X)
  s = s:gsub("\\mid%f[%A]", "|"):gsub("\\given%f[%A]", "|")
  local E, err = V.event(s, d, X)
  if E then return E, nil, s end
  for i = 1, #s do
    if s:sub(i, i) == "|" then
      local a, b = trim(s:sub(1, i - 1)), trim(s:sub(i + 1))
      local A = a ~= "" and V.event(a, d, X)
      local B = b ~= "" and V.event(b, d, X)
      if A and B then return A, B, a, b end
    end
  end
  return nil, err
end
-- Frage lesen: Art und Teile
local function question(q, d)
  local X = d.var_name
  local s = trim(strip(q.expr))
  s = s:gsub("^\\sigma", "sigma"):gsub("^\\mathrm%s*{(%a+)}", "%1"):gsub("^\\operatorname%s*{(%a+)}", "%1")
  local f, arg = s:match("^(%a+)%s*(%b())$")
  if f and moments[f] then
    local A = K.splittop(arg:sub(2, -2))
    if trim(A[1]) == X then return { kind = moments[f], arg = A[2] and V.number(A[2], d), raw = A[2] and trim(A[2]),
      symbol = not A[2] and (f == "mgf" or f == "pgf" or f == "cf" or f == "cdf") } end
    local base, k = trim(A[1]):match("^(.-)%s*%^%s*{?(%d)}?$")
    if moments[f] == "mean" and base == X then return { kind = "moment", arg = tonumber(k) } end
  end
  local cond, ev = s:match("^P%s*_%s*(%b{})%s*(%b())$")
  if cond then s = ev:sub(2, -2) .. "|" .. cond:sub(2, -2)
  else
    local inner = s:match("^P%s*(%b())$")
    if inner then s = inner:sub(2, -2) end
  end
  local A, B, a, b = splitgiven(s, d, X)
  if not A then warn("Ereignis '" .. s .. "': " .. tostring(B)) return nil end
  return { kind = "event", A = A, B = B, a = a, b = b }
end
-- Wert als Bruch; zweites Ergebnis: Wahrscheinlichkeit?
local function answer(d, w)
  local k = w.kind
  if k == "event" then
    if not w.B then return V.prob(d, w.A), true end
    local y = V.prob(d, w.B)
    if Q.value(y) == 0 then warn("die Bedingung hat die Wahrscheinlichkeit 0") return nil, true end
    return V.prob(d, V.meet(w.A, w.B)) / y, true
  elseif k == "mean" then return d.meanq or C.mean(d)
  elseif k == "var" then return d.varq or C.var(d)
  elseif k == "moment" then
    if w.arg == 1 and d.meanq then return d.meanq elseif w.arg == 2 and d.meanq and d.varq then return d.varq + d.meanq * d.meanq end
    local v, why = C.moment(d, w.arg)
    if why then warn("E(X^k): " .. why) end
    return v
  elseif k == "cdf" then return w.arg and Q.lift(d:cdf(w.arg)), true
  elseif k == "mgf" or k == "pgf" then return w.arg and C[k](d, w.arg)
  elseif k == "cf" then
    if not w.arg then return nil end
    local a, b = C.cf(d, w.arg)
    return a, false, b
  elseif k == "mode" then return C.mode(d)
  elseif C[k] and k ~= "median" and k ~= "quantile" and k ~= "density" then return C[k](d)
  elseif k == "median" then return Q.lift(d:quantile(0.5))
  elseif k == "quantile" then
    local x = w.arg and d:quantile(w.arg)
    if not x then warn("quantile(X,p) braucht p zwischen 0 und 1") return nil end
    return Q.lift(x)
  elseif k == "density" then return w.arg and Q.lift(d:f(w.arg)) end
end
local function multinomial(q)
  local opts = K.parse(M.clean(q.opts or "")).map
  if not opts.multinomial then return nil end
  local o = K.parse(strip(opts.multinomial)).map
  local n, ps, ks = K.eval(o.n), {}, {}
  for i, s in ipairs(list(o.p)) do ps[i] = number(s) end
  for i, s in ipairs(K.splittop(((q.expr:match("^%s*P%s*(%b())%s*$") or q.expr):gsub("[%(%)%s]", "")))) do ks[i] = math.tointeger(tonumber(s)) end
  local sum = 0
  for _, k in ipairs(ks) do sum = sum + k end
  if #ks ~= #ps or sum ~= n then warn("multinomial: die Anzahlen (..) muessen zu p passen und n ergeben") return false end
  local v, rest = Q.new(1), n
  for i, k in ipairs(ks) do v = v * V.choose(rest, k) * ps[i] ^ k rest = rest - k end
  local vars, m = read(setmetatable({ opts = "values={0=1}" .. (opts.format and ",format=" .. opts.format or "") .. (opts.digits and ",digits=" .. opts.digits or "") }, { __index = q }))
  if m.auto then m.format = "fraction" for _, s in ipairs(list(o.p)) do local _, st = number(s) if st ~= "integer" then m.format = st end end end
  return v, m, ks, ps, n
end

-- a + b i
local function complex(a, b, m)
  local x, c1 = amount(a, m)
  local y, c2 = amount(abs(b), m)
  if abs(b) < 1e-14 then return x, c1 end
  return x .. (b < 0 and " - " or " + ") .. y .. "\\,i", c1 or c2
end
function L.value(q)
  local mv, mm = multinomial(q)
  if mv then return q.raw and string.format("%.12g", Q.value(mv)) or (prob(mv, mm)) elseif mv == false then return q.raw and "0" or "\\text{??}" end
  local X = mentions(q)
  if not X then return M.value(q) end
  local vars, m = read(q, X)
  local d = vars[1]
  local w = d and question(q, d)
  if not w then return q.raw and "0" or "\\text{??}" end
  if w.symbol and not q.raw then return C.symbols(d)[w.kind] or "\\text{??}" end
  local v, isprob, im = answer(d, w)
  if q.raw then
    if not v then return "0" end
    local s = fmt(Q.value(Q.lift(v)), 12)
    return s
  end
  if isprob then return v and (prob(v, m)) or "\\text{??}" end
  if w.kind == "mode" then return modetex(d, m) end
  if im then return (complex(v, im, m)) end
  return (amount(v, m))
end

-- Potenz, Klammern um Brueche
local function power(p, m, k)
  local s = prob(p, m, 8)
  if k == "1" then return s end
  if s:find("frac") then s = "\\left(" .. s .. "\\right)" elseif s:find("percent") then s = "(" .. s .. ")" end
  return s .. "^{" .. k .. "}"
end
local function times(...)
  local T = {}
  for _, s in ipairs { ... } do if s ~= "" then T[#T + 1] = s end end
  return table.concat(T, " \\cdot ")
end
-- P(X=k) ausgeschrieben; k Zahl oder Buchstabe
local function pointtex(d, m, k)
  local num = type(k) == "number"
  local ks = num and fmt(k, 0) or k
  if d.name == "binomial" then
    if num and (k == 0 or k == d.n) then return power(k == 0 and 1 - d.pq or d.pq, m, tostring(d.n)) end
    return times("\\binom{" .. d.n .. "}{" .. ks .. "}", power(d.pq, m, ks), power(1 - d.pq, m, num and fmt(d.n - k, 0) or d.n .. "-" .. ks))
  elseif d.name == "hypergeometric" then
    return "\\frac{\\binom{" .. d.M .. "}{" .. ks .. "}\\cdot\\binom{" .. d.N - d.M .. "}{" .. (num and fmt(d.n - k, 0) or d.n .. "-" .. ks) .. "}}{\\binom{" .. d.N .. "}{" .. d.n .. "}}"
  elseif d.name == "poisson" then
    local l = amount(d.lambda, m, 8)
    return times("\\frac{" .. l .. "^{" .. ks .. "}}{" .. ks .. "!}", "e^{-" .. l .. "}")
  elseif (d.name == "geometric" or d.name == "negative binomial") then
    local n = num and k + d.shift or nil              -- Zahl der Versuche
    local nt = d.shift == 0 and ks or ks .. "+" .. d.shift
    local miss = num and fmt(n - d.r, 0) or d.shift > 0 and ks or ks .. "-" .. d.r
    local c = d.r == 1 and "" or "\\binom{" .. (num and fmt(n - 1, 0) or nt .. "-1") .. "}{" .. d.r - 1 .. "}"
    return times(c, power(d.pq, m, tostring(d.r)), (num and n == d.r) and "" or power(1 - d.pq, m, miss))
  end
end
local function counted(d) return d.discrete and pointtex(d, { format = "decimal", de = true }, "i") ~= nil end

-- P(X in I): Umformung und Zahlen; nil, wenn nichts zu schreiben ist
local function chain(d, m, I)
  local X = d.var_name
  if d.points then
    local T = {}
    for _, x in ipairs(V.values(d, I)) do T[#T + 1] = (prob(d.pmfq(x), m, 8)) end
    if #T < 2 or #T > (tonumber(m.terms) or 8) then return {} end
    return { table.concat(T, " + ") }
  elseif d.discrete then
    local a, b = V.integers(d, I)
    if b < a then return {} end
    local lo, hi = d.lo, d.hi
    if a <= lo and b >= hi then return {} end
    if a == b then local t = pointtex(d, m, a) return t and { t } or {}
    elseif a <= lo then
      local t = counted(d) and pointtex(d, m, "i")
      if t and b - lo <= 2 then
        local T = {}
        for k = floor(lo), floor(b) do T[#T + 1] = pointtex(d, m, k) end
        return { table.concat(T, " + ") }
      end
      return t and { "\\sum_{i=" .. fmt(lo, 0) .. "}^{" .. fmt(b, 0) .. "} " .. t } or {}
    elseif b >= hi then
      if hi ~= inf and hi - a <= 1 then
        local T = {}
        for k = floor(a), floor(hi) do T[#T + 1] = pointtex(d, m, k) end
        if #T > 0 then return { table.concat(T, " + ") } end
      end
      local one = a - 1 == lo
      local v, cut = prob(Q.float(d:cdf(a - 1)), { format = m.format == "fraction" and "decimal" or m.format, digits = m.digits, de = m.de })
      local w = V.prob(d, { holds = function(x) return x < a - 0.5 end, at = { a - 0.5 } })
      v, cut = prob(w, m)
      return { "1 - P(" .. X .. (one and "=" or "\\le ") .. fmt(a - 1, 0) .. ")", one and pointtex(d, m, lo) and "1 - " .. pointtex(d, m, lo) or { "1 - " .. v, cut } }
    end
    local u = V.prob(d, { holds = function(x) return x < b + 0.5 end, at = { b + 0.5 } })
    local v = V.prob(d, { holds = function(x) return x < a - 0.5 end, at = { a - 0.5 } })
    local s, c1 = prob(u, m)
    local t, c2 = prob(v, m)
    return { "P(" .. X .. "\\le " .. fmt(b, 0) .. ") - P(" .. X .. "\\le " .. fmt(a - 1, 0) .. ")", { s .. " - " .. t, c1 or c2 } }
  end
  -- stetig
  local a, b = max(I[1], d.lo), min(I[2], d.hi)
  if a <= d.lo and b >= d.hi or b <= a then return {} end
  local function pr(x) return prob(Q.float(x), m) end
  if d.name == "normal" then
    local function z(x) return (x - d.mu) / d.sigma end
    local function frac(x)
      local t = amount(x, m, 6)
      if d.mu == 0 and d.sigma == 1 then return "\\Phi(" .. t .. ")" end
      return "\\Phi\\left(\\frac{" .. (d.mu == 0 and t or t .. " - " .. neg((amount(d.mu, m, 6)))) .. "}{" .. amount(d.sigma, m, 6) .. "}\\right)"
    end
    local function short(x) local t, c = amount(z(x), m, 4) return "\\Phi(" .. t .. ")", c end
    local plain = d.mu == 0 and d.sigma == 1
    local F, S, N, c, c0
    if a == -inf then F, S, c0 = frac(b), short(b)
      return plain and {} or { F, { S, c0 } }
    elseif b == inf then
      F = "1 - " .. frac(a)
      local s, e = short(a)
      local n, e2 = pr(d:cdf(a))
      return { F, plain and { "1 - " .. n, e2 } or { "1 - " .. s, e }, not plain and { "1 - " .. n, e2 } or nil }
    end
    local s, e = short(b)
    local t, f = short(a)
    local n1, g = pr(d:cdf(b))
    local n2, h = pr(d:cdf(a))
    local T = { frac(b) .. " - " .. frac(a) }
    if not plain then T[2] = { s .. " - " .. t, e or f } end
    T[#T + 1] = { n1 .. " - " .. n2, g or h }
    return T
  elseif d.name == "exponential" then
    local l = d.lambda
    local function ex(x) return "e^{-" .. times((amount(l, m, 8)), (amount(x, m, 8))) .. "}" end
    if a <= 0 then return { "1 - " .. ex(b) } elseif b == inf then return { ex(a) } end
    return { ex(a) .. " - " .. ex(b) }
  elseif d.name == "continuous uniform" then
    return { "\\frac{" .. (amount(b, m, 6)) .. " - " .. neg((amount(a, m, 6))) .. "}{" .. (amount(d.hi, m, 6)) .. " - " .. neg((amount(d.lo, m, 6))) .. "}" }
  end
  return { "\\int_{" .. (amount(a, m, 6)) .. "}^{" .. (amount(b, m, 6)) .. "} f(x)\\,dx" }
end

function L.formula(q)
  local mv, mm, ks, ps, n = multinomial(q)
  if mv == false then return "\\text{??}" end
  if mv then
    local a, b = {}, {}
    for i, k in ipairs(ks) do a[i] = k .. "!" b[i] = k > 0 and power(ps[i], mm, tostring(k)) or "" end
    local s, cut = prob(mv, mm)
    return "P(" .. table.concat(ks, ";") .. ") = \\frac{" .. n .. "!}{" .. table.concat(a, "\\cdot ") .. "} \\cdot " .. times(table.unpack(b)) .. rel(cut) .. s
  end
  local X = mentions(q)
  if not X then return M.formula(q) end
  local vars, m = read(q, X)
  local d = vars[1]
  local w = d and question(q, d)
  if not w then return "\\text{??}" end
  if m.rest ~= "" then warn("unbekannte Option: " .. m.rest) end
  local v, isprob, im = answer(d, w)
  local out = {}
  local function add(s, cut) out[#out + 1] = (#out > 0 and rel(cut) or "") .. s end
  if w.kind ~= "event" then
    local de = m.de
    local function num(x) return (amount(x, m, 8)) end
    local k, nm = w.kind, d.name
    local S = C.symbols(d)
    if k == "moment" then add("E(" .. X .. "^" .. fmt(w.arg, 0) .. ")") add((amount(v, m)), select(2, amount(v, m))) return table.concat(out) end
    if props[k] and k ~= "mean" and k ~= "var" and k ~= "sd" then
      add(head(k, X, w.arg and num(w.arg), m))
      local f = S[k]
      if w.symbol then add(f or "\\text{??}") return table.concat(out) end
      if f and not functions[k] and k ~= "cdf" and v and (Q.value(Q.lift(v)) ~= inf) then
        if tostring(f):match("^%-?%d+$") then add(f) return table.concat(out) end
        add(f)
      end
      if k == "mode" then add(modetex(d, m)) return table.concat(out) end
      local s, cut
      if k == "cdf" then s, cut = prob(v, m) elseif im then s, cut = complex(v, im, m) else s, cut = amount(v, m) end
      if not v then return table.concat(out) .. "\\text{ }" .. s end
      add(s, cut)
      return table.concat(out)
    end
    if k == "mean" or k == "var" or k == "sd" then
      if k == "sd" then add("\\sigma(" .. X .. ")") add("\\sqrt{V(" .. X .. ")}")
        local s, c = amount(d.varq or d.var, m)
        if d.var then add("\\sqrt{" .. s .. "}", c) end
      else
        add((k == "mean" and "E(" or "V(") .. X .. ")")
        local x1 = k == "mean"
        if d.points or nm == "uniform" and d.m <= 12 then
          local T = {}
          local Xs = d.points and d.table or {}
          if not d.points then for i = d.lo, d.hi do Xs[#Xs + 1] = { x = i, xq = Q.lift(i), p = d.pmfq(i) } end end
          for _, e in ipairs(Xs) do
            local x = neg((amount(e.xq, m, 8)))
            T[#T + 1] = (x1 and x or "(" .. (amount(e.xq, m, 8)) .. " - " .. neg((amount(d.meanq, m, 6))) .. ")^2") .. " \\cdot " .. prob(e.p, m, 8)
          end
          local lim = tonumber(m.terms) or 8
          if #T > lim then T = { table.unpack(T, 1, lim - 2) } T[#T + 1] = "\\dots" local e = Xs[#Xs]
            T[#T + 1] = (x1 and neg((amount(e.xq, m, 8))) or "(" .. (amount(e.xq, m, 8)) .. " - " .. neg((amount(d.meanq, m, 6))) .. ")^2") .. " \\cdot " .. prob(e.p, m, 8) end
          add(table.concat(T, " + "))
        elseif nm == "binomial" then add("n \\cdot p" .. (x1 and "" or " \\cdot (1-p)")) add(times(tostring(d.n), (prob(d.pq, m, 8)), x1 and "" or (prob(1 - d.pq, m, 8))))
        elseif nm == "hypergeometric" then
          add("n \\cdot \\frac{M}{N}" .. (x1 and "" or " \\cdot \\left(1-\\frac{M}{N}\\right) \\cdot \\frac{N-n}{N-1}"))
          add(d.n .. " \\cdot \\frac{" .. d.M .. "}{" .. d.N .. "}" .. (x1 and "" or " \\cdot \\frac{" .. d.N - d.M .. "}{" .. d.N .. "} \\cdot \\frac{" .. d.N - d.n .. "}{" .. d.N - 1 .. "}"))
        elseif (nm == "geometric" or nm == "negative binomial") and d.shift == 0 then
          add(x1 and "\\frac{" .. (d.r == 1 and "1" or "r") .. "}{p}" or "\\frac{" .. (d.r == 1 and "" or "r\\cdot(") .. "1-p" .. (d.r == 1 and "" or ")") .. "}{p^2}")
        elseif nm == "poisson" then add("\\lambda")
        elseif nm == "exponential" then add(x1 and "\\frac{1}{\\lambda}" or "\\frac{1}{\\lambda^2}")
        elseif nm == "normal" then add(x1 and "\\mu" or "\\sigma^2")
        elseif nm == "continuous uniform" then add(x1 and "\\frac{a+b}{2}" or "\\frac{(b-a)^2}{12}")
        elseif S[k] and v and v ~= inf then if not S[k]:match("^%d+$") then add(S[k]) end
        elseif not d.discrete and v and v ~= inf then
          add("\\int_{" .. (d.lo == -inf and "-\\infty" or num(d.lo)) .. "}^{" .. (d.hi == inf and "\\infty" or num(d.hi)) .. "} " .. (x1 and "x" or "(x-\\mu)^2") .. "\\cdot f(x)\\,dx")
        end
      end
    elseif k == "quantile" then add("x_{" .. (amount(w.arg, m, 8)) .. "}")
    elseif k == "density" then add("f(" .. (amount(w.arg, m, 8)) .. ")")
    else add("\\text{" .. (k == "median" and "Median" or de and "Modus" or "mode"):gsub("^M", de and "M" or "m") .. "}(" .. X .. ")") end
    local s, cut = amount(v, m)
    if not v then return table.concat(out) .. "\\text{ }" .. s end
    add(s, cut)
    return table.concat(out)
  end
  add(type(m.name) == "string" and "P(" .. m.name .. ")" or Ptex(eventtex(w.a, m), w.b and eventtex(w.b, m), m))
  if w.B then
    local J = V.meet(w.A, w.B)
    add("\\frac{" .. Ptex(eventtex(w.a, m) .. " \\cap " .. eventtex(w.b, m), nil, m) .. "}{" .. Ptex(eventtex(w.b, m), nil, m) .. "}")
    local s, c1 = prob(V.prob(d, J), m)
    local t, c2 = prob(V.prob(d, w.B), m)
    add((m.format == "fraction" and "\\dfrac" or "\\frac") .. "{" .. s .. "}{" .. t .. "}", c1 or c2)
  else
    local I = V.intervals(w.A)
    if d.discrete and not d.points then      -- leere Stuecke zwischen ganzen Zahlen weglassen
      local J = {}
      for _, i in ipairs(I) do local a, b = V.integers(d, i) if b >= a then J[#J + 1] = i end end
      I = J
    end
    if m.approximation == "normal" or m.approximation == true then
      if not d.var or #I ~= 1 then warn("approximation=normal braucht ein einzelnes Intervall")
      else
        local N = V.new("normal", "mu=" .. string.format("%.15g", d.mean) .. ",sigma=" .. string.format("%.15g", sqrt(d.var)))
        N.var_name = X
        local a, b = I[1][1], I[1][2]
        if d.discrete then
          a, b = V.integers(d, I[1])
          local h = K.bool(m.correction, true) and 0.5 or 0
          a, b = a <= d.lo and -inf or a - h, b >= d.hi and inf or b + h
        end
        m.format = m.format == "percent" and "percent" or "decimal"
        for i, s in ipairs(chain(N, m, { a, b })) do
          if type(s) == "table" then add(s[1], s[2]) else add(s, i == 1) end
        end
        local s = prob(Q.float((b == inf and 1 or N:cdf(b)) - (a == -inf and 0 or N:cdf(a))), m)
        add(s, true)
        return table.concat(out)
      end
    end
    if #I == 1 then
      for _, s in ipairs(chain(d, m, I[1])) do if type(s) == "table" then add(s[1], s[2]) else add(s) end end
    elseif #I > 1 and #I <= 4 and not d.points then
      local T, N, cut = {}, {}, false
      for i, J in ipairs(I) do
        local a, b, ge, le = J[1], J[2], "\\ge ", "\\le "
        if d.discrete then a, b = V.integers(d, J) if a <= d.lo then a = -inf end if b >= d.hi then b = inf end end
        local A, B = (amount(a, m, 6)), (amount(b, m, 6))
        T[i] = "P(" .. (a == b and X .. "=" .. A or a == -inf and X .. le .. B or b == inf and X .. ge .. A or A .. le .. X .. le .. B) .. ")"
        local s, c = prob(V.prob(d, { holds = function(x) return x >= a - 1e-9 and x <= b + 1e-9 end, at = a == -inf and { b } or b == inf and { a } or a == b and { a } or { a, b } }), m)
        N[i], cut = s, cut or c
      end
      add(table.concat(T, " + "))
      add(table.concat(N, " + "), cut)
    elseif d.points then
      local T = {}
      for _, J in ipairs(I) do for _, x in ipairs(V.values(d, J)) do T[#T + 1] = (prob(d.pmfq(x), m, 8)) end end
      if #T > 1 and #T <= (tonumber(m.terms) or 8) then add(table.concat(T, " + ")) end
    end
  end
  if not v then return table.concat(out) end
  local s, cut = prob(v, m)
  add(s, cut or not Q.exact(v) and (Q.value(v) == 1 or Q.value(v) == 0))
  return table.concat(out)
end

-- Mindestanzahl der Versuche fuer mindestens k Treffer mit Wahrscheinlichkeit c
function L.trials(q)
  local m = D.split(M.clean(q.opts or ""), known)
  m.de = q.language ~= "en"
  local p, style = number(m.p or "")
  local k = math.tointeger(K.eval(m.successes or 1))
  local c = number(M.clean(q.expr))
  if not p or not k or k < 1 or not c then warn("\\stochTrials[p=..,successes=..]{Mindestwahrscheinlichkeit} nicht lesbar") return "\\text{??}" end
  local n = V.trials(Q.value(p), k, Q.value(c))
  if not n then warn("\\stochTrials: keine Anzahl genuegt") return "\\text{??}" end
  if not K.bool(m.formula, false) then return tostring(n) end
  m.auto, m.format = false, style == "integer" and "decimal" or style
  local cm = { de = m.de, format = select(2, number(M.clean(q.expr))) == "fraction" and "fraction" or "decimal", digits = 8 }
  local w = prob(1 - p, m, 8)
  local cs = prob(c, cm, 8)
  if k > 1 then
    local d1, d0 = V.new("binomial", "n=" .. n .. ",p=" .. tostring(p), warn), n > k and V.new("binomial", "n=" .. n - 1 .. ",p=" .. tostring(p), warn)
    local function line(d, i) local x, e = decimal(d:sf(k - 1), 4, m.de) return "n = " .. i .. "\\colon\\ P(X \\ge " .. k .. ")" .. rel(e) .. x end
    return (d0 and line(d0, n - 1) .. " < " .. cs .. ", \\quad " or "") .. line(d1, n) .. " \\ge " .. cs
  end
  local base = w:find("frac") and "\\left(" .. w .. "\\right)" or w:find("percent") and "(" .. w .. ")" or w
  local x, cut = decimal(math.log(1 - Q.value(c)) / math.log(1 - Q.value(p)), 2, m.de)
  return "1 - " .. base .. "^n \\ge " .. cs .. " \\iff n \\ge \\frac{\\ln(" .. prob(1 - c, cm, 8) .. ")}{\\ln" .. (w:find("frac") and base or "(" .. w .. ")") .. "}" .. rel(cut) .. x .. "\\text{" .. (m.de and ", also " or ", hence ") .. "} n = " .. n
end
L.independence = M.independence

-- Bausteine fuer weitere Bibliotheken (inference)
L.tools = { number = number, prob = prob, amount = amount, rel = rel, neg = neg, chain = chain, support = support,
  gridtable = gridtable, nice = nice, coords = coords, close = close, numbers = numbers, fixed = fixed,
  read = read, own = own, experiment = experiment, build = build, leafvalue = leafvalue, leafstyle = leafstyle,
  eventtex = eventtex, symbols = moments }

return L
