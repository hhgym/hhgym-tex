-- hhgym-numerics-euclidean.lua -- euklidischer Algorithmus, Vielfachsumme, Kettenbrueche
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Gerechnet und gezeichnet wird zum grossen Teil in hhgym-base-euclidean.lua.
return function(T)
local K, M, B, R, warn = T.K, T.M, T.B, T.R, T.warn
local E, Q = require("hhgym-base-euclidean"), require("hhgym-base-rational")
local max, min, abs, floor = math.max, math.min, math.abs, math.floor
local m_ = T.math
local function tex(n) return tostring(n) end
local function box(s) return "\\numgap{" .. s .. "}" end

-- "48;18", "48,18" oder "48/18" -> zwei natuerliche Zahlen
local function pair(s, what)
  local a, b = tostring(K.stripbraces(K.trim(s or ""))):match("^%s*(%d+)%s*[;,/:]%s*(%d+)%s*$")
  a, b = math.tointeger(tonumber(a)), math.tointeger(tonumber(b))
  if not a or not b or a < 1 or b < 1 then warn(what .. ": erwartet werden zwei natuerliche Zahlen wie 48;18") return 48, 18 end
  return a, b
end
local function gcd(C, a, b) return T.say(C, "\\operatorname{ggT}", "\\gcd") .. "(" .. a .. (C.lang == "en" and "," or ";") .. b .. ")" end
local function ending(C, stage, low, s, value, gap)
  T.sentence(C, low, stage, "$" .. s .. "={}$" .. (gap and box(m_(value)) or m_(value)))
end

T.known.numEuclid = "extended;arrows;blank;gaps;seed;gap;statement;row height"
T.cmd.numEuclid = function(_, m, C, a)
  local x, y = pair(a[1], "numEuclid")
  if x < y then x, y = y, x end
  local L, g = E.steps(x, y)
  local blank, gap = K.bool(m.blank, false), K.bool(m.gap, false)
  local G = m.gaps and T.gapset({ gaps = m.gaps, seed = m.seed }, 2 * #L) or {}
  local h = R.num(m["row height"], 0.7)
  local ext = K.bool(m.extended, false)
  local opt = { style = "num euclid", solution = "num solution", tex = tex, width = B.width, sol = C.sol, arrows = K.bool(m.arrows, false), height = h, blank = blank, box = box,
    hide = function(i, k) return blank or G[2 * i - 1] and k == "q" or G[2 * i] and k == "r" end }
  local right, low = E.draw(C.o, L, opt)
  if ext then E.drawback(C.o, L, g, right + 1.2, 0, opt) low = min(low, -(max(1, #L - 1) - 1) * h) end
  if K.bool(m.statement, gap) then ending(C, #L + (ext and max(1, #L - 1) or 0) + 1, low - 0.15, gcd(C, x, y), g, gap or blank) end
end
T.known.numEuclidSquares = "width;labels;blank;gap;statement"
T.cmd.numEuclidSquares = function(_, m, C, a)
  local x, y = pair(a[1], "numEuclidSquares")
  local g, _, count = E.count(x, y)
  if count > 2000 then warn("numEuclidSquares: zu viele Quadrate") x, y, g = 48, 18, 6 end
  local blank, gap = K.bool(m.blank, false), K.bool(m.gap, false)
  local _, _, n = E.drawsquares(C.o, x, y, { style = "num euclid", solution = "num solution", tex = tex, width = B.width, width_cm = R.num(m.width, 8), sol = C.sol,
    labels = K.bool(m.labels, true), blank = blank, gap = false, box = box })
  if K.bool(m.statement, gap) then ending(C, n + 1, 0, gcd(C, x, y), g, gap or blank) end
end

-- erweiterter Algorithmus vorwaerts
T.known.numEuclidTable = "blank;gaps;seed;gap;statement;row height"
T.cmd.numEuclidTable = function(_, m, C, a)
  local x, y = pair(a[1], "numEuclidTable")
  if x < y then x, y = y, x end
  local L, z = E.table(x, y)
  local rows = {}
  for i, e in ipairs(L) do rows[i] = { m_(i - 1), m_(e.r), e.q and m_(e.q) or "", m_(e.s), m_(e.t) } end
  local _, low = T.table(C, m, { "$i$", "$r_i$", "$q_i$", "$s_i$", "$t_i$" }, rows, function(i, c) return c == 1 or i <= 2 and c ~= 3 end,
    { back = function(i, _, x1, y1, x2, y2) if L[i] == z and (C.sol or not K.bool(m.blank, false)) then C.o:rect("num euclid result", x1, y1, x2, y2) end end })
  local gap = K.bool(m.gap, false)
  if K.bool(m.statement, gap) then
    local s = (z.s < 0 and "-" or "") .. abs(z.s) .. "\\cdot " .. x .. (z.t < 0 and "-" or "+") .. abs(z.t) .. "\\cdot " .. y
    ending(C, #rows + 1, low, z.r, s, gap)
  end
end

-- wiederholtes Abziehen als Kette von Paaren
T.textknown.numEuclidSubtract = "blank;gaps;seed;step;highlight"
T.texts.numEuclidSubtract = function(a, m, C)
  local L = E.subtractions(pair(a[1], "numEuclidSubtract"))
  if #L > 200 then warn("numEuclidSubtract: mehr als 200 Schritte") end
  local G = T.gapset(m, #L - 1)
  local at = m.step and T.int(m.step, 1, 0, 999)
  T.count = #L - 1
  local s = {}
  for i = 1, min(#L, at and at + 1 or 201) do
    local p = "(" .. L[i][1] .. (C.lang == "en" and "," or ";") .. L[i][2] .. ")"
    p = i > 1 and G[i - 1] and box(m_(p)) or "\\ensuremath{" .. p .. "}"
    if at and i == at + 1 and K.bool(m.highlight, false) then p = "\\numCurrent{" .. p .. "}" end
    s[i] = (i > 1 and "\\ensuremath{{}\\to{}}\\allowbreak " or "") .. p
  end
  return table.concat(s)
end

-- Zahl der Schritte
T.known.numEuclidCount = "blank;gaps;seed;row height"
T.cmd.numEuclidCount = function(_, m, C, a)
  local L = {}
  for _, s in ipairs(K.splittop(a[1])) do
    s = K.trim(s)
    local n = tonumber(s:match("^fibonacci%s*=%s*(%d+)$"))
    if n then
      local u, v = 1, 2
      for _ = 1, min(n, 60) do L[#L + 1] = { v, u } u, v = v, u + v end
    elseif s ~= "" then L[#L + 1] = { pair(s, "numEuclidCount") } end
  end
  if #L == 0 then warn("numEuclidCount: keine Zahlen angegeben") return end
  local rows = {}
  for i, p in ipairs(L) do
    local g, n, k = E.count(p[1], p[2])
    rows[i] = { m_(p[1]), m_(p[2]), m_(g), m_(n), m_(k) }
  end
  T.table(C, m, { "$a$", "$b$", T.say(C, "ggT", "gcd"), T.say(C, "Divisionen", "divisions"), T.say(C, "Subtraktionen", "subtractions") }, rows, function(_, c) return c <= 2 end)
end
T.known.numEuclidMap = "width;labels;legend;numbers"
T.cmd.numEuclidMap = function(_, m, C, a)
  local o = C.o
  local n = T.int(a[1], 20, 2, 100)
  local w = max(1, R.num(m.width, 7))
  local c, top = w / n, 1
  local numbers = K.bool(m.numbers, c >= 0.45)
  local function level(k) return "num euclid level,num euclid level " .. min(k, 8) end
  for x = 1, n do
    for y = 1, n do
      local _, k = E.count(x, y)
      top = max(top, k)
      o:stage(k)
      o:rect(level(k), (x - 1) * c, (y - 1) * c, x * c, y * c)
      if numbers then o:node("num euclid count" .. (k > 4 and ",num euclid count dark" or ""), { (x - 0.5) * c, (y - 0.5) * c }, m_(k)) end
    end
  end
  o:stage(1)
  o:rect("num euclid outline", 0, 0, w, w)
  if K.bool(m.labels, true) then
    local st = max(1, floor(B.nice(n, min(n, floor(w / 0.6)))))
    for i = st, n, st do
      o:node("num tick label, anchor=north", { (i - 0.5) * c, -0.08 }, m_(i))
      o:node("num tick label, anchor=east", { -0.08, (i - 0.5) * c }, m_(i))
    end
    o:node("num axis label, anchor=west", { w + 0.05, -0.2 }, "$a$")
    o:node("num axis label, anchor=south", { -0.25, w }, "$b$")
  end
  if K.bool(m.legend, true) then
    o:node("num compare label, anchor=west", { w + 0.6, w - 0.2 }, T.say(C, "Divisionen", "divisions"))
    for k = 1, min(top, 8) do
      local y = w - 0.3 - k * 0.5
      o:rect(level(k), w + 0.7, y - 0.16, w + 1.02, y + 0.16)
      o:node("num compare label, anchor=west", { w + 1.15, y }, m_((k == 8 and top > 8 and "\\ge " or "") .. k))
    end
  end
end

------------------------------------------------------------------------
-- Kettenbrueche
------------------------------------------------------------------------
-- liefert Glieder, Wert, Periode, Formel der Zahl, "genau"
local function continued(s, m, what)
  s = K.trim(K.stripbraces(s))
  local k = m.terms and T.int(m.terms, 6, 1, 25)
  local u, v = s:match("^(%d+)%s*[;:/]%s*(%d+)$")
  if not u then
    local n = tonumber(s:match("^sqrt%(?%s*(%d+)%s*%)?$"))
    if n and n > 0 and n < 1e12 then
      local c, p = E.root(math.tointeger(n), k or 6)
      return c, math.sqrt(n), p > 0 and p or nil, "\\sqrt{" .. s:match("%d+") .. "}", p == 0
    end
    local q = Q.parse(s)
    if q and Q.exact(q) and Q.cmp(q, 0) > 0 then u, v = q.n, q.d end
  end
  if u then
    u, v = math.tointeger(tonumber(u)), math.tointeger(tonumber(v))
    if v == 0 then warn(what .. ": der Nenner ist 0") u, v = 48, 18 end
    local c = E.fraction(u, v)
    local all = #c
    if k then for i = #c, k + 1, -1 do c[i] = nil end end
    return c, u / v, nil, s:find("%.") and s or v == 1 and tostring(u) or "\\frac{" .. u .. "}{" .. v .. "}", #c == all
  end
  local t, err = M.parse(s)
  if not t or not M.constant(t) then warn(err or what .. ": '" .. s .. "' ist keine Zahl") return E.fraction(48, 18), 48 / 18, nil, "\\frac{48}{18}", true end
  local x = M.compile(t)(0)
  if x < 0 then warn(what .. ": die Zahl muss positiv sein") x = -x end
  local want = k or 6
  local c = E.real(x, want)
  if k and #c < k then warn(what .. ": weitere Glieder sind mit Rechnergenauigkeit nicht sicher") end
  return c, x, nil, (M.tex(t, { lang = "en" }):gsub("%^{1}$", "")), false
end
T.textknown.numContinuedFraction = "terms;format;equation;gap;step"
T.texts.numContinuedFraction = function(a, m, C)
  local c, _, period, name, all = continued(a[1], m, "numContinuedFraction")
  if C.lang == "de" then name = name:gsub("%.", "{,}") end
  local n = m.step and min(#c, T.int(m.step, 1, 1, 99)) or #c
  T.count = #c
  local open = n < #c or not all
  local function nested()
    local s = open and tostring(c[n]) .. "+\\cdots" or tostring(c[n])
    for i = n - 1, 1, -1 do s = c[i] .. "+\\cfrac{1}{" .. s .. "}" end
    return s
  end
  local function list()
    local s = "[" .. c[1]
    if period and n > period then return s .. ";\\overline{" .. table.concat(c, ",", 2, period + 1) .. "}]" end
    if n > 1 then s = s .. ";" .. table.concat(c, ",", 2, n) end
    return s .. (open and (n > 1 and "," or ";") .. "\\dots" or "") .. "]"
  end
  local f = m.format or "both"
  local s = f == "nested" and nested() or f == "list" and list() or nested() .. "=" .. list()
  if K.bool(m.gap, false) then s = "\\numgap{$" .. s .. "$}" end
  return "\\ensuremath{" .. (K.bool(m.equation, true) and name .. "=" or "") .. s .. "}"
end
T.known.numConvergents = "terms;digits;error;blank;gaps;seed;statement;row height"
T.cmd.numConvergents = function(_, m, C, a)
  local c, x = continued(a[1], m, "numConvergents")
  local d = T.int(m.digits, 6, 0, 14)
  local err = K.bool(m.error, true)
  local rows, L = {}, E.convergents(c)
  for i, e in ipairs(L) do
    local v = e.p / e.q
    rows[i] = { m_(i - 1), m_(c[i]), m_(e.q == 1 and e.p or "\\tfrac{" .. e.p .. "}{" .. e.q .. "}"), m_(T.fixed(v, d, C.lang)) }
    if err then rows[i][5] = abs(v - x) < 1e-15 * x and "$0$" or m_(T.sci(v - x, 1, C.lang)) end
  end
  local head = { "$k$", "$a_k$", T.say(C, "Näherungsbruch", "convergent"), T.say(C, "Dezimalzahl", "decimal") }
  if err then head[5] = T.say(C, "Fehler", "error") end
  local mm = setmetatable({ ["row height"] = m["row height"] or "0.75" }, { __index = m })
  local _, low = T.table(C, mm, head, rows, function(_, k) return k <= 2 end)
  if K.bool(m.statement, false) then T.sentence(C, low, #rows + 1, "$p_k=a_k\\,p_{k-1}+p_{k-2},\\quad q_k=a_k\\,q_{k-1}+q_{k-2}$") end
end

-- einzelne Werte
T.texts.numEuclidValue = function(a, _, C) return "\\ensuremath{" .. T.euclidvalue(a[1], a[2]) .. "}" end
T.textknown.numEuclidValue = ""
function T.euclidvalue(s, what)
  local x, y = pair(s, "numEuclidValue")
  local g, n, k = E.count(x, y)
  what = K.trim(what)
  if what == "gcd" then return g elseif what == "lcm" then return x // g * y elseif what == "steps" then return n elseif what == "subtractions" then return k end
  local s1, t1
  if x >= y then _, s1, t1 = E.bezout(x, y) else _, t1, s1 = E.bezout(y, x) end
  if what == "s" then return s1 elseif what == "t" then return t1 end
  warn("numEuclidValue: Groesse '" .. what .. "' unbekannt")
  return 0
end
end
