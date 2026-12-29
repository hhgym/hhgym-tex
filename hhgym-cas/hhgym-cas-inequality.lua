-- hhgym-cas-inequality.lua -- Ungleichungen mit einer Variablen loesen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local U = require('hhgym-cas-inequality')
--   L = U.solve("x^2-5x+6>0", "x", o)       Liste von Faellen; nil, Fehlertext
--       Fall: { conditions = {..}, set = { { a =, b =, ca =, cb = }, .. }, table = {..} }
--       set: Intervalle von links nach rechts; a, b Endpunkte { t = Term } oder { x = gerundete Zahl }, nil = unendlich;
--       ca, cb: Endpunkt gehoert dazu; ein Punkt ist ein Intervall mit a = b. Leere Liste: keine Loesung
--       table (ohne Parameter): Stellen und Vorzeichen { points = {..}, at = {..}, between = {..} }, siehe U.tabletex
--   Vergleiche: < <= > >= = ~= auch als Kette 1 <= 2x-3 < 7.  o.from, o.to (Terme): nur Loesungen in diesem Bereich,
--   bei Winkelfunktionen noetig. o.positive wie bei E.parse
--   U.relations(s)                          { Seite, .. }, { Zeichen, .. };  keine Zeichen: nur ein Term
--   U.solutiontex(L, "x", o)                Formel; o.form = "interval": Intervallschreibweise
--   U.tabletex(T, "x", o)                   Vorzeichentabelle
-- Verfahren: Nullstellen, Polstellen und Raender des Definitionsbereichs teilen die Zahlengerade. Dazwischen hat der Term
-- ein festes Vorzeichen, das an einer Bruchzahl abgelesen wird. Mit Parametern: Grad 1 und 2, Faelle nach Vorzeichen.
local U = {}
local E = require("hhgym-cas-expression")
local S = require("hhgym-cas-equation")
local M = require("hhgym-cas-multipoly")
local F = require("hhgym-cas-factor")
local G = require("hhgym-cas-gaussian")
local R = require("hhgym-cas-reader")
local say = require("hhgym-cas-text").word
local kernel, has = E.kernel, E.has
local function fail(s) error({ s }, 0) end
local function term(p) return E.new(p) end

------------------------------------------------------------------------
-- Eingabe
------------------------------------------------------------------------
function U.relations(s)
  s = R.prepare(s)
  local sides, rels, depth, from, i = {}, {}, 0, 1, 1
  while i <= #s do
    local c, two = s:sub(i, i), s:sub(i, i + 1)
    if c == "(" or c == "{" then depth = depth + 1 elseif c == ")" or c == "}" then depth = depth - 1 end
    local r = depth == 0 and (({ ["<="] = "<=", [">="] = ">=", ["~="] = "~=", ["!="] = "~=", ["=="] = "==" })[two] or ({ ["<"] = "<", [">"] = ">", ["="] = "==" })[c])
    if r then
      sides[#sides + 1] = s:sub(from, i - 1)
      rels[#rels + 1] = r
      i = i + (({ ["<="] = 1, [">="] = 1, ["~="] = 1, ["!="] = 1, ["=="] = 1 })[two] and 2 or 1)
      from = i
    else i = i + 1 end
  end
  sides[#sides + 1] = s:sub(from)
  return sides, rels
end
local truth = {
  ["<"] = function(s) return s < 0 end, ["<="] = function(s) return s <= 0 end, [">"] = function(s) return s > 0 end,
  [">="] = function(s) return s >= 0 end, ["=="] = function(s) return s == 0 end, ["~="] = function(s) return s ~= 0 end,
}
local flip = { ["<"] = ">", ["<="] = ">=", [">"] = "<", [">="] = "<=", ["=="] = "==", ["~="] = "~=" }
U.flip = flip

------------------------------------------------------------------------
-- Vorzeichen an einer Stelle
------------------------------------------------------------------------
local function sign(t, x, p)                -- -1, 0, 1; nil: nicht definiert
  local v
  if p.t then
    local ok, u = pcall(E.subst, t, { [x] = p.t })
    if not ok then if type(u) ~= "table" then error(u, 0) end return nil end
    if u:iszero() then return 0 end
    v = E.value(u)
  else v = E.value(t, { [x] = p.x }) end
  if v ~= v then return nil end
  if math.abs(v) < (p.t and 1e-11 or 1e-7) then return 0 end
  return v > 0 and 1 or -1
end
local function value(p) return p.x or E.value(p.t) end

------------------------------------------------------------------------
-- Ohne Parameter: Zahlengerade zerlegen
------------------------------------------------------------------------
-- alle Stellen, an denen t (Zaehler oder Nenner) 0 werden kann; lieber zu viele als zu wenige
local function splitpoints(list, x, range)
  local P, seen = {}, {}
  local function add(p)
    p.v = value(p)
    if p.v ~= p.v or range.a and p.v < range.a.v - 1e-9 or range.b and p.v > range.b.v + 1e-9 then return end
    for _, q in ipairs(P) do if math.abs(q.v - p.v) <= 1e-9 * math.max(1, math.abs(q.v)) then if not q.t then q.t, q.x = p.t, p.x end return end end
    P[#P + 1] = p
  end
  local function periodic(s)
    if not range.a or not range.b then fail("bei Winkelfunktionen braucht die Ungleichung einen Bereich: from=.., to=..") end
    local function at(n) return E.value(s.t, { [s.integer] = n }) end
    local u, d = at(0), at(1) - at(0)
    if d == 0 or math.abs(at(5) - u - 5 * d) > 1e-6 then fail("diese Ungleichung ist nicht genau lösbar") end
    local lo, hi = (range.a.v - u) / d, (range.b.v - u) / d
    if lo > hi then lo, hi = hi, lo end
    if hi - lo > 500 then fail("im Bereich liegen zu viele Nullstellen") end
    for n = math.ceil(lo - 1e-9), math.floor(hi + 1e-9) do add { t = E.subst(s.t, { [s.integer] = E.new(n) }) } end
  end
  local visit
  local function zeros(p)                   -- p Polynom in Bausteinen
    local A = {}
    for _, v in ipairs(p:vars()) do if kernel[v] and kernel[v].fn == "abs" and has(kernel[v].a, x) then A[#A + 1] = v end end
    if #A > 6 then fail("zu viele Beträge") end
    local q = p
    for i, v in ipairs(A) do q = q:subst(v, M.var("?b" .. i)) end
    for mask = 0, 2 ^ #A - 1 do             -- jeden Betrag durch +a oder -a ersetzen
      local env = {}
      for i, v in ipairs(A) do env["?b" .. i] = math.floor(mask / 2 ^ (i - 1)) % 2 == 0 and kernel[v].a or -kernel[v].a end
      local t = #A > 0 and E.subst(term(q), env) or term(q)
      if has(t, x) then
        local L, err = S.solve(t, x)
        if not L then fail(err) end
        for _, c in ipairs(L) do
          if c.kind == "open" then fail("diese Ungleichung ist nicht genau lösbar") end
          for _, s in ipairs(c.solutions) do
            if s.integer then periodic(s) elseif s.t then add { t = s.t } else add { x = s.x } end
          end
        end
      end
    end
  end
  function visit(t)
    local name = E.text(t)
    if seen[name] or not has(t, x) then return end
    seen[name] = true
    zeros(t.num) zeros(t.den)
    local function parts(p) for _, v in ipairs(p:vars()) do
      local k = kernel[v]
      if k then
        if E.is(k.a) then
          visit(k.a)
          if k.fn == "asin" or k.fn == "acos" then visit(k.a - 1) visit(k.a + 1) end
        end
        if E.is(k.b) then visit(k.b) end
      end
    end end
    parts(t.num) parts(t.den)
  end
  for _, t in ipairs(list) do visit(t) end
  if range.a then add(range.a) end
  if range.b then add(range.b) end
  table.sort(P, function(a, b) return a.v < b.v end)
  return P
end
local function between(a, b)                -- einfache Bruchzahl zwischen a und b (nil: unendlich)
  if not a and not b then return { t = E.new(0) } end
  if not a then return { t = E.new(math.floor(b) - 1) } end
  if not b then return { t = E.new(math.ceil(a) + 1) } end
  for k = 0, 12 do
    local d = 10 ^ k
    local n = math.floor((a + b) / 2 * d + 0.5)
    if n / d > a and n / d < b and math.min(n / d - a, b - n / d) > (b - a) / 10 then return { t = E.new(math.tointeger(n)) / E.new(math.tointeger(d)) } end
  end
  return { x = (a + b) / 2 }
end
-- Bedingungen { t =, rel =, C = } (alle sollen gelten) -> Intervalle, Tabelle
local function decide(list, x, range)
  local all = {}
  for _, c in ipairs(list) do all[#all + 1] = c.t for _, d in ipairs(c.C) do all[#all + 1] = d.t end end
  local P = splitpoints(all, x, range)
  local function holds(p)
    local first
    for i, c in ipairs(list) do
      for _, d in ipairs(c.C) do
        local s = sign(d.t, x, p)
        if not s or not truth[d.rel](s) then return false end
      end
      local s = sign(c.t, x, p)
      if not s then return false end
      if i == 1 then first = s end
      if not truth[c.rel](s) then return false, first end
    end
    return true, first
  end
  local n = #P
  local at, gap, T = {}, {}, { points = P, at = {}, between = {} }
  for i = 1, n do at[i], T.at[i] = holds(P[i]) end
  for i = 0, n do
    if i == 0 and range.a or i == n and range.b then gap[i] = false
    else gap[i], T.between[i] = holds(between(P[i] and P[i].v, P[i + 1] and P[i + 1].v)) end
  end
  -- Tabelle ohne Stellen, an denen sich nichts aendert
  local K = { points = {}, at = {}, between = { [0] = T.between[0] }, left = range.a ~= nil, right = range.b ~= nil }
  for i = 1, n do
    local s = T.at[i]
    if s == 0 or T.between[i - 1] ~= s or T.between[i] ~= s then
      local k = #K.points + 1
      K.points[k], K.at[k], K.between[k] = P[i], s, T.between[i]
    end
  end
  local set, open = {}, nil
  if gap[0] then open = { ca = false } end
  for i = 1, n do
    if at[i] and not open then open = { a = P[i], ca = true } end
    if open and not (at[i] and gap[i]) then open.b, open.cb = P[i], at[i] set[#set + 1] = open open = nil end
    if gap[i] and not open then open = { a = P[i], ca = at[i] } end
  end
  if open then open.cb = false set[#set + 1] = open end
  return set, K
end

------------------------------------------------------------------------
-- Mit Parametern: Grad 1 und 2
------------------------------------------------------------------------
local everything = { {} }
local function letters(o) local r = {} for _, v in ipairs(o.positive or {}) do r[v] = true end return r end
-- koennen die Bedingungen zusammen gelten? Nur bei einem einzigen Parameter entschieden, sonst true
local function possible(conds, o)
  local V, list = {}, {}
  for _, c in ipairs(conds) do
    local t = c.t or c.left - c.right
    for _, v in ipairs(E.symbols(t)) do V[v] = true end
    list[#list + 1] = { t = t, rel = c.rel, C = {} }
  end
  local v = next(V)
  if not v then for _, c in ipairs(list) do local s = sign(c.t, "?", { t = E.new(0) }) if not s or not truth[c.rel](s) then return false end end return true end
  if next(V, v) then return true end
  if letters(o)[v] then list[#list + 1] = { t = E.var(v), rel = ">", C = {} } end
  local ok, set = pcall(decide, list, v, {})
  if not ok then if type(set) ~= "table" then error(set, 0) end return true end
  return #set > 0
end
local function plus(conds, c) local r = { table.unpack(conds) } r[#r + 1] = c return r end
-- Parameter eingesetzt: Bedingungen, die dadurch feststehen, fallen weg
local function inserted(conds, env)
  local D = {}
  for _, c in ipairs(conds) do
    if c.rel == "==" then D[#D + 1] = { left = c.left, right = E.subst(c.right, env), rel = "==" }
    else local u = E.subst(c.t, env) if #E.symbols(u) > 0 then D[#D + 1] = { t = u, rel = c.rel } end end
  end
  for v, t in pairs(env) do D[#D + 1] = { left = E.var(v), right = t, rel = "==" } end
  return D
end
-- f(Vorzeichen, Bedingungen) fuer jedes moegliche Vorzeichen von t; zero(Ersetzung, Bedingungen) fuer t = 0
local function signs(t, conds, o, f, zero)
  if #E.symbols(t) == 0 then
    if t:iszero() then return zero({}, conds) end
    return f(E.value(t) > 0 and 1 or -1, conds)
  end
  local c0, Z = F.factor(t.num)
  local factor = #Z == 1 and t.den:const() and Z[1].m % 2 == 0 and term(Z[1].p)      -- Zahl mal Quadrat
  if factor then
    local c = plus(conds, { t = factor, rel = "~=" })
    if possible(c, o) then f(E.value(E.new(c0)) > 0 and 1 or -1, c) end
  else
    for _, s in ipairs { 1, -1 } do
      if possible(plus(conds, { t = t, rel = s > 0 and "<=" or ">=" }), o) then
        local c = plus(conds, { t = t, rel = s > 0 and ">" or "<" })
        if possible(c, o) then f(s, c) end
      elseif possible(conds, o) then return f(s, conds) end   -- Vorzeichen steht schon fest
    end
  end
  t = factor or t
  if not possible(plus(conds, { t = t, rel = "==" }), o) then return end
  local best
  for _, v in ipairs(E.symbols(t)) do
    local K, n = E.poly(t, v)
    if K and (n == 1 and K[1]:rational() or #E.symbols(t) == 1) and (not best or n < best.n) then best = { v = v, n = n } end
  end
  local no = "mit diesen Parametern ist die Ungleichung nicht lösbar"
  if not best then fail(no) end
  for _, c in ipairs(S.solve(t, best.v, o) or fail(no)) do
    if c.kind == "open" then fail(no) end
    for _, s in ipairs(c.solutions) do
      if not s.t then fail(no) end
      if possible(plus(conds, { left = E.var(best.v), right = s.t, rel = "==" }), o) then
        local env = { [best.v] = s.t }
        zero(env, inserted(conds, env))
      end
    end
  end
end
local function parametric(t, rel, x, o)
  local out = {}
  local function done(conds, set) out[#out + 1] = { conditions = conds, set = set } end
  local run
  function run(t, conds)
    if #out > 40 then fail("zu viele Fälle") end
    if not has(t, x) then
      return signs(t, conds, o, function(s, c) done(c, truth[rel](s) and everything or {}) end, function(_, c) done(c, truth[rel](0) and everything or {}) end)
    end
    local K, n = E.poly(t, x)
    if not K or n > 2 or has(term(t.den), x) then fail("mit Parametern gehen nur lineare und quadratische Ungleichungen") end
    signs(K[n], conds, o, function(s, c)
      if n == 1 then
        local p, r = { t = -K[0] / K[1] }, s > 0 and rel or flip[rel]
        local closed = truth[r](0)
        if r == "==" then done(c, { { a = p, b = p, ca = true, cb = true } })
        elseif r == "~=" then done(c, { { b = p }, { a = p } })
        elseif r:sub(1, 1) == "<" then done(c, { { b = p, cb = closed } })
        else done(c, { { a = p, ca = closed } }) end
        return
      end
      local D = K[1] * K[1] - 4 * K[2] * K[0]
      local outer, inner, on = truth[rel](s), truth[rel](-s), truth[rel](0)
      signs(D, c, o, function(d, c)
        if d < 0 then return done(c, outer and everything or {}) end
        local r = E.apply("sqrt", D)
        local a, b = { t = (-K[1] - r) / (K[2] * 2) }, { t = (-K[1] + r) / (K[2] * 2) }
        if s < 0 then a, b = b, a end
        local set = {}
        if outer then set = { { b = a, cb = on }, { a = b, ca = on } }
        elseif inner then set = { { a = a, b = b, ca = on, cb = on } }
        elseif on then set = { { a = a, b = a, ca = true, cb = true }, { a = b, b = b, ca = true, cb = true } } end
        done(c, set)
      end, function(env, c)
        local p = { t = E.subst(-K[1] / (K[2] * 2), env) }
        if outer and on then done(c, everything)
        elseif outer then done(c, { { b = p }, { a = p } })
        elseif on then done(c, { { a = p, b = p, ca = true, cb = true } })
        else done(c, {}) end
      end)
    end, function(env, c) run(E.subst(t, env), c) end)
  end
  run(t, {})
  return out
end

function U.solve(src, x, o)
  o = o or {}
  local ok, L = pcall(function()
    local sides, rels = U.relations(src)
    if #rels == 0 then fail("ein Vergleichszeichen fehlt") end
    local list, params = {}, false
    for i, r in ipairs(rels) do
      local _, _, t, C = S.read({ sides[i], sides[i + 1] }, o)
      list[i] = { t = t, rel = r, C = C }
      for _, v in ipairs(E.symbols(t)) do params = params or v ~= x end
      for _, c in ipairs(C) do for _, v in ipairs(E.symbols(c.t)) do params = params or v ~= x end end
    end
    if params then
      if #list > 1 or o.from or o.to then fail("mit Parametern gehen nur einzelne Ungleichungen ohne Bereich") end
      for _, c in ipairs(list[1].C) do if has(c.t, x) then fail("mit Parametern gehen nur lineare und quadratische Ungleichungen") end end
      return parametric(list[1].t, list[1].rel, x, o)
    end
    local range = {}
    for k, s in pairs { a = o.from or false, b = o.to or false } do
      if s then
        local t, err = E.parse(s, o)
        if not t then fail(err) end
        if #E.symbols(t) == 0 then range[k] = { t = t, v = E.value(t) } elseif not tostring(s):find("inf") then fail("from und to müssen Zahlen sein") end
      end
    end
    if range.a and range.b and range.a.v > range.b.v then fail("from ist größer als to") end
    local set, T = decide(list, x, range)
    return { { conditions = {}, set = set, table = #list == 1 and T or nil } }
  end)
  if ok then return L end
  if type(L) ~= "table" then error(L, 0) end
  return nil, L[1]
end

------------------------------------------------------------------------
-- Formeln
------------------------------------------------------------------------
local function pointtex(p, o)
  if p.t then return (E.tex(p.t, o)) end
  return (G.tex(G.new(p.x), { digits = o.digits or 4, lang = o.lang }))
end
U.pointtex = pointtex
local function settex(set, name, o)
  if #set == 0 then return say(o, "keine Lösung", "no solution") end
  local rounded = false
  local function pt(p) rounded = rounded or not p.t return pointtex(p, o) end
  local out = {}
  if o.form == "interval" then
    local sep = o.lang == "en" and ",\\," or ";\\,"
    for i, s in ipairs(set) do
      if s.a and s.a == s.b then out[i] = "\\left\\{" .. pt(s.a) .. "\\right\\}"
      else
        out[i] = "\\left" .. (s.ca and "[" or "(") .. (s.a and pt(s.a) or "-\\infty") .. sep .. (s.b and pt(s.b) or "\\infty") .. "\\right" .. (s.cb and "]" or ")")
      end
    end
    out = name .. "\\in " .. (#set == 1 and not set[1].a and not set[1].b and "\\mathbb{R}" or table.concat(out, "\\cup "))
  else
    -- Luecken aus einzelnen Punkten: x ~= 2
    local i = 1
    while i <= #set do
      local s, holes = set[i], {}
      local a, ca = s.a, s.ca
      while set[i + 1] and s.b and set[i + 1].a == s.b do holes[#holes + 1] = name .. "\\neq " .. pt(s.b) i = i + 1 s = set[i] end
      local w
      if a and a == s.b then w = name .. "=" .. pt(a)
      elseif a and s.b then w = pt(a) .. (ca and "\\leq " or "<") .. name .. (s.cb and "\\leq " or "<") .. pt(s.b)
      elseif a then w = name .. (ca and "\\geq " or ">") .. pt(a)
      elseif s.b then w = name .. (s.cb and "\\leq " or "<") .. pt(s.b)
      elseif #holes == 0 then w = name .. "\\in\\mathbb{R}" end
      if w then table.insert(holes, 1, w) end
      out[#out + 1] = table.concat(holes, o.logic and "\\;\\land\\;" or ",\\; ")
      i = i + 1
    end
    out = table.concat(out, o.logic and "\\;\\lor\\;" or "\\;" .. say(o, "oder", "or") .. "\\;")
  end
  return out .. (rounded and "\\;" .. say(o, "(gerundet)", "(rounded)") or "")
end
U.points, U.between, U.settex, U.truth = splitpoints, between, settex, truth     -- fuer hhgym-cas-absolute
function U.solutiontex(L, x, o)
  o = o or {}
  local name = E.tex(E.var(x), o)
  if #L == 1 and #L[1].conditions == 0 then return settex(L[1].set, name, o) end
  local T = {}
  for i, c in ipairs(L) do
    local s
    if #c.conditions > 1 then              -- ein Parameter: 0 < k < 1 statt k > 0, k < 1
      local list, V = {}, {}
      for j, d in ipairs(c.conditions) do list[j] = { t = d.t or d.left - d.right, rel = d.rel, C = {} } for _, v in ipairs(E.symbols(list[j].t)) do V[v] = true end end
      local v = next(V)
      if v and not next(V, v) then
        local ok, set = pcall(decide, list, v, {})
        if ok and #set > 0 then s = settex(set, E.tex(E.var(v), o), setmetatable({ form = "" }, { __index = o })) end
      end
    end
    T[i] = settex(c.set, name, o) .. " & " .. say(o, "für ", "for ") .. (s or E.conditiontex(c.conditions, o))
  end
  return "\\begin{cases}" .. table.concat(T, "\\\\") .. "\\end{cases}"
end
function U.tabletex(T, x, o)
  o = o or {}
  local none = say(o, "n.\\,d.", "undef.")
  local function show(s) return s == nil and none or s > 0 and "+" or s < 0 and "-" or "0" end
  local top, low = { (E.tex(E.var(x), o)) }, { say(o, "Vorzeichen", "sign") }
  for i = 0, #T.points do
    if i > 0 then top[#top + 1], low[#low + 1] = pointtex(T.points[i], o), show(T.at[i]) end
    if not (i == 0 and T.left or i == #T.points and T.right) then top[#top + 1], low[#low + 1] = "", show(T.between[i]) end
  end
  return "\\begin{array}{c|" .. ("c"):rep(#top - 1) .. "}" .. table.concat(top, "&") .. "\\\\[2pt]\\hline\\rule{0pt}{2.6ex}" .. table.concat(low, "&") .. "\\end{array}"
end
return U
