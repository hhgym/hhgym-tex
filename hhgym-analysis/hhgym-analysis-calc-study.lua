-- hhgym-analysis-calc-study.lua -- Eigenschaften einer Funktion genau bestimmen: Kurvendiskussion ohne Text
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local D = require('hhgym-analysis-calc-study')
--   f: Funktion aus hhgym-analysis-calc-function; o.from, o.to (Zahl oder Term): nur dieser Bereich (beide Raender gehoeren dazu)
--   D.domain(f, o)        Intervalle { { a =, b =, ca =, cb = }, .. }, R hat ein Intervall ohne a und b; zweiter Wert: Bedingungen
--                         { { t = Term, rel = "~=" }, .. }
--   D.solve(g, f, o)      Nullstellen von g im Definitionsbereich von f: Liste { t = Term oder nil, x = Zahl, m = Vielfachheit },
--                         aufsteigend; L.general = { { t = Term, integer = "k" } } bei unendlich vielen (die Liste nennt dann die
--                         Stellen im Bereich o.from bis o.to, Vorgabe -7 bis 7); L.all = true: ueberall null; L.numeric: gerundet
--   D.zeros(f, o)         D.solve(f, f, o)
--   D.extrema(f, o)       Liste { t =, x =, y =, yt =, kind = "max"|"min"|"saddle", second = f''(x), corner = true bei Knick }
--   D.inflections(f, o)   Liste { t =, x =, y =, yt =, slope =, kind = "lr" (links-rechts) | "rl" | "flat" (kein Wechsel), saddle = }
--   D.boundary(f, o)      { { at = Ende, side = "+"|"-", closed =, limit = r wie bei C.limit, y = Wert, yt = }, .. } von links nach rechts
--   D.global(f, o)        max, min: { y =, yt =, at = { Stellen } } oder { sup = Zahl } (nicht angenommen);  D.range(f, o): Intervall
--   D.asymptotes(f, o)    { vertical = { { t =, x =, left =, right = } }, right = { m =, b =, t = Term } , left = .. }
--   D.gaps(f, o)          Luecken: { t =, x =, kind = "removable" | "pole" | "jump", limit =, left =, right = }
--   D.symmetry(f)         "even", "odd" oder nil, dazu Mittelpunkt { x =, y = } oder Achse { x = } bei kubischen und quadratischen Funktionen
--   D.period(f)           Term der Periode oder nil
--   D.signs(g, L, set)    Vorzeichen von g zwischen den Stellen L in den Intervallen set: { { a =, b =, s = 1|-1|0 }, .. }
--   D.monotony(f, o), D.curvature(f, o)     dasselbe fuer f' und f''
--   D.common(f, g, o)     Schnittstellen zweier Funktionen mit y-Werten
--   D.window(f, o)        Ausschnitt x1, x2, y1, y2 fuer eine Zeichnung
local D = {}
local A = require("hhgym-analysis-calc-function")
local E = require("hhgym-cas-expression")
local C = require("hhgym-cas-calculus")
local S = require("hhgym-cas-equation")
local U = require("hhgym-cas-inequality")
local R = require("hhgym-cas-reader")
local abs, huge, min, max, floor = math.abs, math.huge, math.min, math.max, math.floor
local endpoint = A.endpoint

local function opts(f, o)
  local q = {}
  for _, k in ipairs { "positive", "values", "sample" } do q[k] = f.o and f.o[k] end
  for k, v in pairs(o or {}) do q[k] = v end
  q.sample = q.sample or f.sample or {}
  return q
end
local function val(t, o) return E.value(t, o.sample or {}) end
local function bound(v, o)
  if v == nil then return nil end
  if type(v) == "number" then if abs(v) == huge then return nil end return { t = E.new(v), x = v } end
  local t = A.term(v, o)
  if t == "inf" or t == "-inf" or not t then return nil end
  return { t = t, x = val(t, o) }
end
local function limits(o) return bound(o.from, o), bound(o.to, o) end
D.limits = limits

------------------------------------------------------------------------
-- Definitionsbereich
------------------------------------------------------------------------
-- Schnitt zweier Mengen aus Intervallen
local function intersect(P, Q)
  local L = {}
  for _, p in ipairs(P) do
    for _, q in ipairs(Q) do
      local pa, qa, pb, qb = endpoint(p.a, -huge), endpoint(q.a, -huge), endpoint(p.b, huge), endpoint(q.b, huge)
      local a, ca, b, cb
      if pa > qa or pa == qa and not p.ca then a, ca = p.a, p.ca else a, ca = q.a, q.ca end
      if pb < qb or pb == qb and not p.cb then b, cb = p.b, p.cb else b, cb = q.b, q.cb end
      local x, y = endpoint(a, -huge), endpoint(b, huge)
      if x < y or x == y and ca and cb then L[#L + 1] = { a = a, b = b, ca = ca, cb = cb } end
    end
  end
  table.sort(L, function(p, q) return endpoint(p.a, -huge) < endpoint(q.a, -huge) end)
  return L
end
D.intersect = intersect
-- Bedingungen aus dem eingegebenen Term
local needs = { ln = ">", lg = ">", lb = ">", sqrt = ">=" }
local function conditions(tree, var, o)
  local L, seen = {}, {}
  local function add(n, rel, rhs)
    local ok, t = E.run(o, function() return E.build(n, o) end)
    if not ok then return end
    if o.values then t = A.term(t, o) end
    if rhs then t = t - rhs end
    if E.has(t, var) then
      local key = E.text(t) .. rel
      if not seen[key] then seen[key] = true L[#L + 1] = { t = t, rel = rel } end
    end
  end
  local function walk(n)
    if type(n) ~= "table" then return end
    for _, v in pairs(n) do walk(v) end
    if n.op == "div" then add(n.b, "~=")
    elseif n.op == "call" then
      local a = n.args[#n.args]
      if n.name == "log" then add(a, ">") elseif needs[n.name] then add(a, needs[n.name])
      elseif n.name == "root" then
        local k = tonumber(n.args[2] and n.args[2].s)
        if not k or k % 2 == 0 then add(n.args[1], ">=") end
      elseif n.name == "tan" or n.name == "sec" then add({ op = "call", name = "cos", args = { a } }, "~=")
      elseif n.name == "cot" or n.name == "csc" then add({ op = "call", name = "sin", args = { a } }, "~=")
      elseif n.name == "asin" or n.name == "acos" or n.name == "arcsin" or n.name == "arccos" then
        add({ op = "sub", a = { op = "num", s = "1" }, b = { op = "pow", a = a, b = { op = "num", s = "2" } } }, ">=")
      end
    elseif n.op == "pow" and not (n.a.op == "name" and n.a.name == "e") then
      local ok, k = E.run(o, function() return E.build(n.b, o) end)
      if ok and E.has(k, var) then add(n.a, ">")
      elseif ok and k:rational() then
        local q = val(k, {})
        if q < 0 then add(n.a, "~=") end
        if q ~= floor(q) then
          local d = 1 while d < 60 and abs(q * d - floor(q * d + 0.5)) > 1e-9 do d = d + 1 end
          if d % 2 == 0 then add(n.a, ">=") end
        end
      elseif ok then add(n.a, ">") end
    end
  end
  walk(tree)
  return L
end
local all = { {} }
local function solveset(t, rel, var, o)
  local src = E.text(t)
  local q = { positive = o.positive, from = o.from, to = o.to }
  local L = U.solve(src .. rel .. "0", var, { positive = o.positive })
  if not L then
    local a, b = limits(o)
    L = U.solve(src .. rel .. "0", var, { positive = o.positive, from = a and a.t or E.new(-7), to = b and b.t or E.new(7) })
    if L and #L == 1 and not (a and b) then L[1].cut = true end
  end
  if L then
    for _, c in ipairs(L) do                  -- mit Parametern: der Fall, der zu den Probewerten passt
      local good = true
      for _, k in ipairs(c.conditions) do
        local x = k.t and val(k.t, o) or val(k.left - k.right, o)
        local r = k.rel
        good = good and (r == ">" and x > 0 or r == "<" and x < 0 or r == ">=" and x >= 0 or r == "<=" and x <= 0 or r == "==" and x == 0 or r == "~=" and x ~= 0)
      end
      if good then return c.set, L.cut or c.cut end
    end
  end
end
function D.domain(f, o)
  o = opts(f, o)
  f.domains = f.domains or {}
  local key = tostring(o.from) .. ":" .. tostring(o.to)
  if not f.domains[key] then
    local out, cond, cut = {}, {}, nil
    local base = f.base or f
    for i, p in ipairs(f.pieces) do
      local set = p.set or all
      local trees = { p.tree }
      if base ~= f and base.pieces[i] and #base.pieces == #f.pieces then trees[2] = base.pieces[i].tree end
      for _, tree in ipairs(trees) do
        for _, c in ipairs(conditions(tree, f.var, o)) do
          local s, k = solveset(c.t, c.rel, f.var, o)
          if s then
            if k then
              cut = true
              local L = A.complement(s)                -- ausserhalb des untersuchten Bereichs nichts ausschliessen
              local inner = {}
              for _, v in ipairs(L) do if v.a and v.b then inner[#inner + 1] = v end end
              s = A.complement(inner)
            end
            set = intersect(set, s)
          end
          local dup
          for _, d in ipairs(cond) do dup = dup or E.text(d.t) == E.text(c.t) and d.rel == c.rel end
          if not dup then cond[#cond + 1] = c end
        end
      end
      for _, v in ipairs(set) do out[#out + 1] = v end
    end
    local a, b = limits(o)
    if a or b then out = intersect(out, { { a = a, ca = true, b = b, cb = true } }) end
    out = A.union { out }
    for _, v in ipairs(out) do                -- Parameter: Zahl zum Vergleichen merken
      for _, e in ipairs { v.a or false, v.b or false } do if e and e.t and not e.x then e.x = val(e.t, o) end end
    end
    f.domains[key] = { out, cond, cut }
  end
  local r = f.domains[key]
  return r[1], r[2], r[3]
end

------------------------------------------------------------------------
-- Nullstellen
------------------------------------------------------------------------
-- Nullstellen von g zwischen a und b durch Vorzeichenwechsel und Beruehrstellen
local function scan(g, a, b, n)
  local L = {}
  n = n or 2000
  local function bisect(p, q, h)
    local s = h(p) > 0
    for _ = 1, 100 do local m = (p + q) / 2 if (h(m) > 0) == s then p = m else q = m end end
    return (p + q) / 2
  end
  local x0, y0, big = a, g(a), 0
  for i = 0, 50 do local y = g(a + (b - a) * i / 50) if y == y then big = max(big, abs(y)) end end
  local function add(x) if #L == 0 or abs(L[#L].x - x) > 1e-7 * (b - a) then L[#L + 1] = { x = x, m = 1 } end end
  local xm, ym
  for i = 1, n do
    local x = a + (b - a) * (i + 0.137) / (n + 0.274)
    local y = g(x)
    if y == y and y0 == y0 then
      if (y > 0) ~= (y0 > 0) then
        local z = bisect(x0, x, g)
        if abs(g(z)) < 1e-3 * (abs(y) + abs(y0)) + 1e-9 then add(z) end
      elseif ym and ym == ym and abs(y0) < abs(y) and abs(y0) < abs(ym) and abs(y0) < 1e-3 * big then
        local p, q = xm, x                     -- Beruehrstelle: kleinster Betrag
        for _ = 1, 100 do local u, v = p + 0.382 * (q - p), p + 0.618 * (q - p) if abs(g(u)) < abs(g(v)) then q = v else p = u end end
        local z = (p + q) / 2
        local n = #L
        if abs(g(z)) < 1e-9 * max(1, big) then add(z) if #L > n then L[#L].m = 2 end end
      end
    end
    xm, ym, x0, y0 = x0, y0, x, y
  end
  return L
end
D.scan = scan
local function snap(x)                          -- gerundete Zahl als Bruch oder nil
  for d = 1, 60 do local k = x * d if abs(k - floor(k + 0.5)) < 1e-9 * d then return E.new(floor(k + 0.5)) / E.new(d) end end
end
function D.solve(g, f, o)
  o = opts(f, o)
  local set = D.domain(f, o)
  local L = {}
  local a, b = limits(o)
  local lo, hi = a and a.x or -7, b and b.x or 7
  if not a and b and b.x < -5 then lo = b.x - 14 end
  if not b and a and a.x > 5 then hi = a.x + 14 end
  local function add(t, x, m)
    if x ~= x or not A.inset(x, set) or a and x < a.x - 1e-12 or b and x > b.x + 1e-12 then return end
    for _, p in ipairs(L) do if abs(p.x - x) < 1e-9 * max(1, abs(x)) then return end end
    L[#L + 1] = { t = t, x = x == 0 and 0.0 or x, m = m or 1 }
  end
  for _, p in ipairs(g.pieces) do
    local before = #L
    local done
    if p.t:iszero() then L.all = true done = true
    elseif not E.has(p.t, g.var) then done = true
    else
      local R0 = S.solve(E.text(p.t) .. "=0", g.var, { positive = o.positive })
      local case
      for _, c in ipairs(R0 or {}) do
        local good = true
        for _, k in ipairs(c.conditions or {}) do
          local x = k.t and val(k.t, o) or val(k.left - k.right, o)
          local r = k.rel
          good = good and (r == ">" and x > 0 or r == "<" and x < 0 or r == ">=" and x >= 0 or r == "<=" and x <= 0 or r == "==" and x == 0 or r == "~=" and x ~= 0)
        end
        if good then case = c break end
      end
      if case and case.kind == "all" then L.all, done = true, true
      elseif case and case.kind == "none" then done = true
      elseif case and case.kind == "finite" then
        done = true
        for _, s in ipairs(case.solutions) do
          if s.integer then
            L.general = L.general or {}
            L.general[#L.general + 1] = s
            local function at(k) return E.value(s.t, setmetatable({ [s.integer] = k }, { __index = o.sample })) end
            local x0, step = at(0), at(1) - at(0)
            local k1, k2 = (lo - x0) / step, (hi - x0) / step
            if k1 > k2 then k1, k2 = k2, k1 end
            for k = math.ceil(k1 - 1e-9), floor(k2 + 1e-9) do
              if p.set == nil or A.inset(at(k), p.set) then add(E.subst(s.t, { [s.integer] = E.new(k) }), at(k), s.m) end
            end
          else
            local x = s.t and val(s.t, o) or s.x
            if p.set == nil or A.inset(x, p.set) then
              if s.t then add(s.t, x, s.m) else add(nil, x, s.m) L.numeric = true end
            end
          end
        end
      end
    end
    if not done and #g.params == 0 then
      L.numeric = true
      for i = #L, before + 1, -1 do L[i] = nil end
      for _, v in ipairs(p.set and intersect(p.set, set) or set) do
        local u, w = max(endpoint(v.a, -huge), lo - 13), min(endpoint(v.b, huge), hi + 13)
        if u < w then
          for _, q in ipairs(scan(g, u, w)) do
            local t = snap(q.x)
            local y = t and f and E.value(p.t, setmetatable({ [g.var] = val(t, {}) }, { __index = o.sample }))
            if y and y == 0 then add(t, val(t, {}), q.m) else add(nil, q.x, q.m) end
          end
        end
      end
    end
  end
  table.sort(L, function(p, q) return p.x < q.x end)
  return L
end
function D.zeros(f, o) return D.solve(f, f, o) end

------------------------------------------------------------------------
-- Vorzeichen, Extrem- und Wendestellen
------------------------------------------------------------------------
local function between(a, b)
  if a == -huge and b == huge then return 0.137 elseif a == -huge then return b - 1 - abs(b) * 0.1 elseif b == huge then return a + 1 + abs(a) * 0.1 end
  return a + (b - a) * 0.4921
end
function D.signs(g, L, set)
  local out = {}
  for _, v in ipairs(set) do
    local a, b = endpoint(v.a, -huge), endpoint(v.b, huge)
    local last = { p = v.a, x = a }
    local function put(p, x)
      if x > last.x then
        local y = g(between(last.x, x))
        out[#out + 1] = { a = last.p, b = p, xa = last.x, xb = x, s = y ~= y and 0 or abs(y) < 1e-13 and 0 or y > 0 and 1 or -1 }
      end
      last = { p = p, x = x }
    end
    for _, p in ipairs(L) do if p.x > a and p.x < b then put(p, p.x) end end
    put(v.b, b)
  end
  return out
end
local function change(g, x, L, set)             -- Vorzeichen links und rechts von x
  local d = 1
  for _, p in ipairs(L) do if p.x ~= x then d = min(d, abs(p.x - x)) end end
  for _, v in ipairs(set) do for _, e in ipairs { v.a or false, v.b or false } do if e and endpoint(e) ~= x then d = min(d, abs(endpoint(e) - x)) end end end
  local function s(h) local y = g(x + h) return y ~= y and 0 or y > 0 and 1 or y < 0 and -1 or 0 end
  return s(-d * 0.3), s(d * 0.3)
end
local function point(f, p, o)
  p.yt = p.t and f:at(p.t) or nil
  p.y = f(p.x)
  if p.y ~= p.y and p.yt then p.y = val(p.yt, o) end
  return p
end
-- Knicke: Stellen, an denen f stetig ist, aber f' springt
local function corners(f, o, set)
  local L = {}
  local function try(t, x)
    local h = 1e-6 * max(1, abs(x))
    local y = f(x)
    if y ~= y then return end
    local l, r = (y - f(x - h)) / h, (f(x + h) - y) / h
    if l == l and r == r and abs(l - r) > 1e-3 * (1 + abs(l)) and abs(f(x + h) - f(x - h)) < 1e-4 * (1 + abs(y)) then L[#L + 1] = { t = t, x = x, corner = true, l = l, r = r } end
  end
  for _, x in ipairs(f:breaks()) do try(snap(x), x) end
  for _, p in ipairs(f.pieces) do              -- Nullstellen in Betraegen und Wurzeln
    local function walk(n)
      if type(n) ~= "table" then return end
      if n.op == "call" and (n.name == "abs" or n.name == "cbrt" or n.name == "root" or n.name == "sqrt") or n.op == "pow" and n.b.op ~= "num" then
        local ok, t = E.run(o, function() return E.build(n.op == "pow" and n.a or n.args[1], o) end)
        if ok and E.has(t, f.var) then
          local g = A.fromterm(A.term(t, o), nil, f.var, f.o)
          for _, z in ipairs(D.solve(g, f, o)) do if p.set == nil or A.inset(z.x, p.set) then try(z.t, z.x) end end
        end
      end
      for _, v in pairs(n) do walk(v) end
    end
    walk(p.tree)
  end
  return L
end
D.corners = corners
local function critical(f, o)
  o = opts(f, o)
  local set = D.domain(f, o)
  local d = f:diff()
  local L = D.solve(d, f, o)
  for _, c in ipairs(corners(f, o, set)) do
    local dup
    for _, p in ipairs(L) do dup = dup or abs(p.x - c.x) < 1e-9 end
    if not dup then L[#L + 1] = c end
  end
  table.sort(L, function(p, q) return p.x < q.x end)
  return L, d, set, o
end
function D.extrema(f, o)
  local L, d, set
  L, d, set, o = critical(f, o)
  local out = { general = L.general, numeric = L.numeric, all = L.all }
  if L.all then return out end
  local d2 = d:diff()
  for _, p in ipairs(L) do
    local inside
    for _, v in ipairs(set) do inside = inside or p.x > endpoint(v.a, -huge) and p.x < endpoint(v.b, huge) end
    if inside then
      local l, r = change(d, p.x, L, set)
      point(f, p, o)
      p.kind = l > 0 and r < 0 and "max" or l < 0 and r > 0 and "min" or "saddle"
      p.second, p.secondx = d2 and p.t and not p.corner and d2:at(p.t) or nil, d2 and d2(p.x)
      p.before, p.after = l, r
      out[#out + 1] = p
    end
  end
  return out
end
function D.inflections(f, o)
  o = opts(f, o)
  local set = D.domain(f, o)
  local d = f:diff()
  local d2 = d and d:diff()
  if not d2 then return {} end
  local L = D.solve(d2, f, o)
  local out = { general = L.general, numeric = L.numeric, all = L.all }
  if L.all then return out end
  local d3 = d2:diff()
  for _, p in ipairs(L) do
    local inside
    for _, v in ipairs(set) do inside = inside or p.x > endpoint(v.a, -huge) and p.x < endpoint(v.b, huge) end
    if inside and d(p.x) == d(p.x) then
      local l, r = change(d2, p.x, L, set)
      point(f, p, o)
      p.kind = l > 0 and r < 0 and "lr" or l < 0 and r > 0 and "rl" or "flat"
      p.slope, p.slopet = d(p.x), p.t and d:at(p.t)
      p.saddle = abs(p.slope) < 1e-9 and p.kind ~= "flat"
      p.third = d3 and p.t and d3:at(p.t) or nil
      out[#out + 1] = p
    end
  end
  return out
end
function D.withbreaks(f, L)
  local B = {}
  for i, p in ipairs(L) do B[i] = p end
  for _, x in ipairs(f:breaks()) do
    local dup
    for _, p in ipairs(L) do dup = dup or abs(p.x - x) < 1e-12 end
    if not dup then B[#B + 1] = { x = x, t = snap(x), seam = true } end
  end
  table.sort(B, function(p, q) return p.x < q.x end)
  return B
end
function D.monotony(f, o)
  local L, d, set = critical(f, o)
  return D.signs(d, D.withbreaks(f, L), set), L
end
function D.curvature(f, o)
  o = opts(f, o)
  local set = D.domain(f, o)
  local d2 = f:diff(2)
  if not d2 then return {}, {} end
  local L = D.solve(d2, f, o)
  for _, c in ipairs(corners(f, o, set)) do L[#L + 1] = c end
  table.sort(L, function(p, q) return p.x < q.x end)
  return D.signs(d2, D.withbreaks(f, L), set), L
end

------------------------------------------------------------------------
-- Verhalten an den Raendern
------------------------------------------------------------------------
local function limit(f, at, side, o)
  local x = at == "inf" and 1e6 or at == "-inf" and -1e6 or endpoint(at) + (side == "+" and 1e-7 or -1e-7)
  local p
  if type(at) == "string" then
    for _, q in ipairs(f.pieces) do if not q.set or at == "inf" and not q.set[#q.set].b or at == "-inf" and not q.set[1].a then p = q end end
  else p = f:piece(x) end
  if not p then return { kind = "undefined" } end
  if type(at) ~= "string" and not at.t then
    local y = f(x)
    return abs(y) > 1e5 and { kind = y > 0 and "inf" or "-inf" } or { kind = "finite", x = y }
  end
  local ok, r = pcall(C.limit, p.t, f.var, type(at) == "string" and at or at.t, side, { positive = o.positive })
  if not ok or not r then return { kind = "open" } end
  if r.kind == "finite" then r.x = val(r.t, o) end
  return r
end
D.limit = limit
function D.boundary(f, o)
  o = opts(f, o)
  local set = D.domain(f, o)
  local L = {}
  for _, v in ipairs(set) do
    if not (v.a and v.b and endpoint(v.a) == endpoint(v.b)) then
      for i = 1, 2 do
        local e, c = i == 1 and v.a or i == 2 and v.b, i == 1 and v.ca or i == 2 and v.cb
        local side = i == 1 and "+" or "-"
        local r = { at = e or (i == 1 and "-inf" or "inf"), side = side, closed = e and c, first = i == 1 }
        if e and c then r.y, r.yt = f(endpoint(e)), e.t and f:at(e.t)
        else r.limit = limit(f, r.at, e and side or nil, o) end
        L[#L + 1] = r
      end
    end
  end
  return L
end
function D.gaps(f, o)
  o = opts(f, o)
  local set = D.domain(f, o)
  local L = {}
  local function look(e, x)
    for _, g in ipairs(L) do if abs(g.x - x) < 1e-12 then return end end
    local l, r = limit(f, e, "-", o), limit(f, e, "+", o)
    local y = f(x)
    local g = { t = e.t, x = x, left = l, right = r, value = y == y and y or nil }
    local function inf(q) return q.kind == "inf" or q.kind == "-inf" end
    if inf(l) or inf(r) then g.kind = "pole"
    elseif l.kind == "finite" and r.kind == "finite" and abs(l.x - r.x) < 1e-7 * (1 + abs(l.x)) then
      if y == y and abs(y - l.x) < 1e-7 * (1 + abs(l.x)) then return end
      g.kind, g.limit = "removable", l
    elseif l.kind == "finite" and r.kind == "finite" then g.kind = "jump" else return end
    L[#L + 1] = g
  end
  for i, v in ipairs(set) do
    if v.a and not v.ca then look(v.a, endpoint(v.a)) end
    if v.b and not v.cb then look(v.b, endpoint(v.b)) end
  end
  for _, x in ipairs(f:breaks()) do
    if x > endpoint(set[1] and set[1].a, -huge) and x < endpoint(set[#set] and set[#set].b, huge) then look({ t = snap(x), x = x }, x) end
  end
  table.sort(L, function(p, q) return p.x < q.x end)
  return L
end
function D.asymptotes(f, o)
  o = opts(f, o)
  local out = { vertical = {} }
  for _, g in ipairs(D.gaps(f, o)) do if g.kind == "pole" then out.vertical[#out.vertical + 1] = g end end
  local a, b = limits(o)
  local set = D.domain(f, o)
  for _, side in ipairs { "left", "right" } do
    local at = side == "left" and "-inf" or "inf"
    local open
    if side == "left" then open = not a and set[1] and not set[1].a else open = not b and #set > 0 and not set[#set].b end
    if open then
      local p
      for _, q in ipairs(f.pieces) do if not q.set or at == "inf" and not q.set[#q.set].b or at == "-inf" and not q.set[1].a then p = q end end
      if p and E.poly(p.t, f.var) == nil then
        local lim = { positive = o.positive }
        local ok, m = pcall(C.limit, p.t / E.var(f.var), f.var, at, nil, lim)
        if ok and m and m.kind == "finite" then
          local ok2, c = pcall(C.limit, p.t - m.t * E.var(f.var), f.var, at, nil, lim)
          if ok2 and c and c.kind == "finite" then
            out[side] = { m = m.t, b = c.t, t = m.t * E.var(f.var) + c.t, xm = val(m.t, o), xb = val(c.t, o) }
          end
        elseif ok and m and (m.kind == "inf" or m.kind == "-inf") then   -- ganzrationaler Anteil als Naeherungskurve
          local ok3, L = pcall(E.apart, p.t, f.var)
          local sum
          for _, q in ipairs(ok3 and L or {}) do if E.poly(q, f.var) then sum = sum and sum + q or q end end
          if sum and E.has(sum, f.var) then out[side] = { t = sum, curve = true } end
        end
      end
    end
  end
  return out
end
function D.global(f, o)
  o = opts(f, o)
  local hi, lo = { y = -huge, at = {} }, { y = huge, at = {} }
  local function take(r, better, y, yt, p, open)
    if y ~= y then return end
    if better(y, r.y) and abs(y - r.y) > 1e-9 * max(1, abs(y)) then r.y, r.yt, r.at, r.open = y, yt, p and { p } or {}, open
    elseif abs(y - r.y) <= 1e-9 * max(1, abs(y)) and p then if r.open then r.at, r.open = {}, false end r.at[#r.at + 1] = p r.yt = r.yt or yt end
  end
  local up, down = function(a, b) return a > b end, function(a, b) return a < b end
  local function both(y, yt, p, open) take(hi, up, y, yt, p, open) take(lo, down, y, yt, p, open) end
  for _, p in ipairs(D.extrema(f, o)) do both(p.y, p.yt, p) end
  for _, b in ipairs(D.boundary(f, o)) do
    if b.closed then both(b.y, b.yt, { t = b.at.t, x = endpoint(b.at), y = b.y, yt = b.yt, edge = true })
    elseif b.limit.kind == "finite" then both(b.limit.x, b.limit.t, nil, true)
    elseif b.limit.kind == "inf" then hi = { y = huge, at = {} , open = true }
    elseif b.limit.kind == "-inf" then lo = { y = -huge, at = {}, open = true } end
  end
  for _, x in ipairs(f:breaks()) do both(f(x), nil, { x = x, t = snap(x) }) end
  return hi, lo
end
function D.range(f, o)
  if not f.piecewise and not E.has(f.t, f.var) then local y = { t = f.t, x = f(0) } return { { a = y, b = y, ca = true, cb = true } } end
  local hi, lo = D.global(f, o)
  local function e(r) return abs(r.y) < huge and { t = r.yt, x = r.y } or nil end
  local whole = { { a = e(lo), ca = #lo.at > 0, b = e(hi), cb = #hi.at > 0 } }
  -- Polstellen und Luecken: jedes Teilintervall fuer sich, dann vereinigen
  local set = D.domain(f, o)
  if #set < 2 or #set > 6 or f.piecewise then return whole end
  local B, X, all = D.boundary(f, o), D.extrema(f, o), nil
  if #B ~= 2 * #set then return whole end
  for i, v in ipairs(set) do
    local lo1, hi1 = { x = huge }, { x = -huge }
    local function take(x, t, closed)
      if x ~= x then return end
      if x < lo1.x - 1e-9 then lo1 = { x = x, t = t, c = closed } elseif abs(x - lo1.x) < 1e-9 then lo1.c = lo1.c or closed end
      if x > hi1.x + 1e-9 then hi1 = { x = x, t = t, c = closed } elseif abs(x - hi1.x) < 1e-9 then hi1.c = hi1.c or closed end
    end
    for _, p in ipairs(X) do if A.inset(p.x, { v }) then take(p.y, p.yt, true) end end
    for k = 2 * i - 1, 2 * i do
      local b = B[k]
      if b.closed then take(b.y, b.yt, true)
      elseif b.limit.kind == "finite" then take(b.limit.x, b.limit.t, false)
      elseif b.limit.kind == "inf" then take(huge) elseif b.limit.kind == "-inf" then take(-huge) else return whole end
    end
    local part = { { a = abs(lo1.x) < huge and lo1 or nil, ca = lo1.c, b = abs(hi1.x) < huge and hi1 or nil, cb = hi1.c } }
    all = all and A.union({ all, part }) or part
  end
  return all
end

------------------------------------------------------------------------
-- Symmetrie, Periode, Schnittpunkte
------------------------------------------------------------------------
function D.symmetry(f)
  if f.piecewise then
    local even, odd = true, true
    for i = 1, 40 do
      local x = i * 0.173
      local p, q = f(x), f(-x)
      if (p == p) ~= (q == q) then even, odd = false, false elseif p == p then even, odd = even and abs(p - q) < 1e-9, odd and abs(p + q) < 1e-9 end
    end
    return even and "even" or odd and "odd" or nil
  end
  local m = E.subst(f.t, { [f.var] = -E.var(f.var) })
  if E.equal(m, f.t) then return "even" end
  if E.equal(m, -f.t) then return "odd" end
  local P, n = E.poly(f.t, f.var)
  if P and n == 2 then return nil, { axis = true, t = -P[1] / (E.new(2) * P[2]) } end
  if P and n == 3 then
    local t = -P[2] / (E.new(3) * P[3])
    return nil, { t = t, yt = E.subst(f.t, { [f.var] = t }) }
  end
  return nil
end
function D.period(f)
  if f.piecewise then return nil end
  local best
  local function lcm(a, b)                      -- Perioden p*pi bzw. Terme: kleinstes gemeinsames Vielfaches ueber Bruch a/b
    local q = (a / b):rational()
    if not q then return nil end
    local x = E.value(a / b, {})
    for d = 1, 60 do local k = x * d if abs(k - floor(k + 0.5)) < 1e-9 then return a * E.new(d) end end
  end
  local bad
  local function walk(n)
    if type(n) ~= "table" or bad then return end
    if n.op == "call" and (n.name == "sin" or n.name == "cos" or n.name == "tan" or n.name == "cot") then
      local ok, t = E.run(f.o or {}, function() return E.build(n.args[1], f.o or {}) end)
      if ok then
        t = A.term(t, f.o)
        local P, k = E.poly(t, f.var)
        if P and k == 1 then
          local b = P[1]
          if E.value(b, f.sample or {}) < 0 then b = -b end
          local p = E.var("pi") * E.new((n.name == "sin" or n.name == "cos") and 2 or 1) / b
          best = best and lcm(best, p) or p
          if not best then bad = true end
          return
        elseif P and k == 0 then return end
      end
      bad = true
      return
    end
    if n.op == "name" and n.name == f.var then bad = true return end
    for _, v in pairs(n) do walk(v) end
  end
  walk(f.pieces[1].tree)
  if bad or not best then return nil end
  -- sin^2(x) hat die halbe Periode
  local x = E.value(best, f.sample or {})
  for _, k in ipairs { 6, 4, 3, 2 } do
    local ok = true
    for i = 1, 30 do local u = i * 0.311 local p, q = f(u), f(u + x / k) if p == p and q == q and abs(p - q) > 1e-8 * (1 + abs(p)) then ok = false break end end
    if ok then return best / E.new(k) end
  end
  return best
end
function D.common(f, g, o)
  local pieces = {}
  local h
  if f.piecewise or g.piecewise then
    h = setmetatable({ pieces = {}, var = f.var, params = {}, o = f.o, eval = function(x) return f(x) - g(x) end }, getmetatable(f))
    for _, p in ipairs(f.pieces) do
      for _, q in ipairs(g.pieces) do
        local set = intersect(p.set or all, q.set or all)
        if #set > 0 then h.pieces[#h.pieces + 1] = { t = p.t - E.subst(q.t, { [g.var] = E.var(f.var) }), set = set } end
      end
    end
  else h = A.fromterm(f.t - E.subst(g.t, { [g.var] = E.var(f.var) }), nil, f.var, f.o) end
  h.sample = h.sample or f.sample or g.sample
  local set = intersect(D.domain(f, o), D.domain(g, o))
  local q = opts(f, o)
  local L = {}
  local R0 = D.solve(h, f, q)
  for k, v in pairs(R0) do if type(k) ~= "number" then L[k] = v end end
  for _, p in ipairs(R0) do if A.inset(p.x, set) then L[#L + 1] = point(f, p, q) end end
  L.difference = h
  return L
end

------------------------------------------------------------------------
-- Ausschnitt
------------------------------------------------------------------------
function D.window(f, o)
  o = opts(f, o)
  local X, Y = {}, {}
  local a, b = limits(o)
  local set = D.domain(f, o)
  if not a then a = set[1] and set[1].a end
  if not b then b = #set > 0 and set[#set].b or nil end
  local period = D.period(f)
  local d = f:diff()
  local trig = false
  if period and not (limits(o)) then
    local p = E.value(period, f.sample or {})
    local w = max(p, 2)
    local x1, x2 = -0.25 * p, 2.1 * p
    if p < 3 then x2 = x1 + math.ceil(6 / p) * p end
    X = { x1, x2 }
    trig = E.text(period):find("pi") ~= nil
    a, b = { x = x1 }, { x = x2 }
  else
    local function collect(L) for _, p in ipairs(L) do X[#X + 1] = p.x if p.y and p.y == p.y then Y[#Y + 1] = p.y end end end
    local q = {} for k, v in pairs(o) do q[k] = v end
    if f.params[1] == nil or next(o.sample) then
      for _, g in ipairs(D.gaps(f, q)) do X[#X + 1] = g.x if g.limit and g.limit.x then Y[#Y + 1] = g.limit.x end end
      for _, h in ipairs { D.zeros, D.extrema, D.inflections } do
        local L = h(f, q)
        if #L <= 8 then collect(L) end
      end
      for _, x in ipairs(f:breaks()) do X[#X + 1] = x end
    end
  end
  for _, e in ipairs { a or false, b or false } do if e then X[#X + 1] = endpoint(e) local y = f(endpoint(e)) if y == y then Y[#Y + 1] = y end end end
  local x1, x2 = huge, -huge
  for _, x in ipairs(X) do x1, x2 = min(x1, x), max(x2, x) end
  if x1 == huge then x1, x2 = 0, 0 end
  local far = max(x2 - x1, 4)
  if x1 > 0 and x1 < 1.5 * far then x1 = 0 elseif x2 < 0 and -x2 < 1.5 * far then x2 = 0 end
  local w = x2 - x1
  local pad = max(0.3 * w, (6 - w) / 2, 0.5)
  local closed1, closed2 = a and endpoint(a) <= x1 + 1e-9, b and endpoint(b) >= x2 - 1e-9
  if trig and period then x1, x2 = X[1], X[2]
  else
    local low, high = pad, pad
    if closed1 then low = 0.08 * max(w, 2) end
    if closed2 then high = 0.08 * max(w, 2) end
    if closed1 and not closed2 and w < 1 then high = 6 end
    x1, x2 = x1 - low, x2 + high
  end
  for _, e in ipairs { f(0) } do if e == e and x1 <= 0 and x2 >= 0 then Y[#Y + 1] = e end end
  local V = {}
  for i = 0, 200 do local y = f(x1 + (x2 - x1) * i / 200) if y == y and abs(y) < huge then V[#V + 1] = y end end
  table.sort(V)
  if #V == 0 then return x1, x2, -3, 3, trig end
  local y1, y2 = 0, 0
  for _, y in ipairs(Y) do y1, y2 = min(y1, y), max(y2, y) end
  local hull = y2 - y1
  local q1, q2 = V[max(1, floor(#V * 0.05))], V[math.ceil(#V * 0.95)]
  local cap = hull > 1e-9 and max(hull * 0.35, 0.25 * min(hull, q2 - q1)) or huge
  if hull > 0.02 * (q2 - q1) and hull > 1e-9 then
    local more = max(0.6 * hull, 0.35 * (x2 - x1))
    y1, y2 = max(min(q1, y1), y1 - more), min(max(q2, y2), y2 + more)
  else
    local span = (x2 - x1) * 0.8
    y1, y2 = max(min(q1, 0), y1 - (q1 < 0 and q2 > 0 and span / 2 or span)), min(max(q2, 0), y2 + (q1 < 0 and q2 > 0 and span / 2 or span))
  end
  if y2 - y1 < 1e-9 then y1, y2 = y1 - 1, y2 + 1 end
  local h = y2 - y1
  return x1, x2, y1 - 0.12 * h, y2 + 0.12 * h, trig
end
return D
