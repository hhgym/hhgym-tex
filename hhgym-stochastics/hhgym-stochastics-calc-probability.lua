-- hhgym-stochastics-calc-probability.lua -- Zufallsexperimente: Modelle, Ereignisse, Wahrscheinlichkeiten
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local P = require('hhgym-stochastics-calc-probability')
--   m = P.model(text, {warn=.., language="de"})   text = Optionen eines Modells:
--     Ereignisse (m.kind = "cells"): Angaben P(K)=1\%, P(T|K)=0.95 oder P_K(T)=0.95,
--       P(A \cap B)=1/5, n(A)=30, total=200, independent={A,B},
--       events={K, {M_1,M_2,M_3}} (Reihenfolge; Klammern: Zerlegung in mehr als zwei Teile).
--       Jede Angabe ist eine lineare Gleichung fuer die Grundbereiche; alles, was daraus
--       folgt, ist abrufbar, das uebrige ergibt nil.
--     Baeume (m.kind = "tree"): urn={r=3,b=2}, draws=2, replace=false, merge={r} |
--       outcomes={1,...,6}, draws=2 | stages={{Z,W},{1,...,6}} |
--       bernoulli={n=3,p=1/3}, success=T, failure=N | tree={A:1/3[C:1/2, D], B[C, D:0.2]}
--   v, art = m:query("P(K|T)")   auch P_T(K), n(A), A \cap B, A|B; v = Bruch oder nil
--   E = m:event("r>=2")          m:prob(E), m:cond(E, F), m:count(E), m:holds(E, blatt)
--     Ereignisse in Baeumen: r (kommt vor), r=1, r>=2 (Anzahl), (r,b) und (r,*) (Reihenfolge),
--     1:r (Stufe 1), same, distinct, X=2 (Erfolge), sum=7, max=6, min>1; verknuepft wie Mengen
--   t = m:tree(order)            Wurzel; Knoten: label, p (bedingt), raw = {z,n} ungekuerzt, text,
--                                kids, P (Pfad), leaf (Blatt bzw. Liste), depth
--   m:independent("A", "B")      true | false | nil
--   P.split("P(A|B)")            art, "A", "B"
local P = {}
local K = require("hhgym-base")
local Q = require("hhgym-cas-rational")
local S = require("hhgym-cas-expr")
local trim, strip, splittop = K.trim, K.stripbraces, K.splittop

local function list(v)
  local T = {}
  if type(v) == "string" then
    for _, e in ipairs(splittop(strip(v))) do e = trim(e) if e ~= "" then T[#T + 1] = e end end
  end
  return T
end
P.list = list
-- {1,...,6} auffuellen
local function expand(L)
  local T = {}
  for i, e in ipairs(L) do
    if (e == "..." or e == "\\dots" or e == "\\ldots" or e == "…") and T[#T] and tonumber(T[#T]) and tonumber(L[i + 1]) then
      local a, b = math.tointeger(tonumber(T[#T])), math.tointeger(tonumber(L[i + 1]))
      if a and b then for j = a + 1, math.min(b - 1, a + 1000) do T[#T + 1] = tostring(j) end end
    else T[#T + 1] = e end
  end
  return T
end

------------------------------------------------------------------------
-- 1. Fragen lesen
------------------------------------------------------------------------
-- an einem | (oder \mid) der obersten Ebene trennen
local function bar(s)
  s = s:gsub("\\mid%f[%A]", "|"):gsub("\\vert%f[%A]", "|"):gsub("\\given%f[%A]", "|")
  local T = splittop(s, "|")
  if #T == 2 and trim(T[1]) ~= "" and trim(T[2]) ~= "" then return trim(T[1]), trim(T[2]) end
  return trim(s)
end
function P.split(s)
  s = trim(s)
  local kind, rest = s:match("^([Pnh])%s*(%b())$")
  if kind then
    return kind, bar(rest:sub(2, -2))
  end
  local cond, ev = s:match("^P%s*_%s*(%b{})%s*(%b())$")
  if not cond then cond, ev = s:match("^P%s*_%s*(\\?%w+)%s*(%b())$") end
  if not cond then cond, ev = s:match("^P%s*_%s*(\\overline%s*%b{})%s*(%b())$") end
  if cond then return "P", trim(ev:sub(2, -2)), strip(cond) end
  local a, b = bar(s)
  return nil, a, b
end

------------------------------------------------------------------------
-- 2. Modell aus Ereignissen: lineares Gleichungssystem fuer die Grundbereiche
------------------------------------------------------------------------
local C = {}
C.__index = C

local function vector(self, test)
  local v = { [0] = Q.new(0) }
  for i, c in ipairs(self.cells) do v[i] = Q.new(test(c) and 1 or 0) end
  return v
end
-- v auf die freien Unbekannten zurueckfuehren; v[0] ist danach der feste Anteil
local function reduce(self, v)
  for _, r in ipairs(self.rows) do
    local f = v[r.pivot]
    if not Q.iszero(f) then
      for i = 1, #self.cells do v[i] = v[i] - f * r[i] end
      v[0] = v[0] + f * r[0]
    end
  end
  return v
end
-- Gleichung sum v[i] x_i = b; Ergebnis false bei Widerspruch
local function equation(self, v, b)
  v[0] = Q.new(0)
  reduce(self, v)
  local rhs = b - v[0]
  local p
  for i = 1, #self.cells do if not Q.iszero(v[i]) then p = i break end end
  if not p then return Q.iszero(rhs) end
  local f = v[p]
  for i = 1, #self.cells do v[i] = v[i] / f end
  v[0], v.pivot = rhs / f, p
  for _, r in ipairs(self.rows) do
    local g = r[p]
    if not Q.iszero(g) then
      for i = 0, #self.cells do r[i] = r[i] - g * v[i] end
    end
  end
  self.rows[#self.rows + 1] = v
  return true
end
local function combine(a, f, b)      -- a - f b
  local v = {}
  for i = 0, #a do v[i] = a[i] - f * b[i] end
  return v
end

function C:event(str)
  if type(str) == "table" then return str end
  local a, err = S.parse(str, self.names)
  if not a then self.warn("Ereignis '" .. str .. "': " .. err) return nil end
  return { ast = a, raw = str }
end
function C:holds(E, c) return S.holds(E.ast, c) end
local function meet(E, F) return { ast = { op = "and", E.ast, F.ast } } end
function C:meet(E, F) return meet(E, F) end
function C:vec(E) return vector(self, function(c) return S.holds(E.ast, c) end) end
-- x(E)/x(F), falls es durch die Angaben bestimmt ist
function C:cond(E, F)
  local a, b = reduce(self, self:vec(meet(E, F))), reduce(self, self:vec(F))
  local x
  for i = 0, #self.cells do
    if not Q.iszero(b[i]) then x = a[i] / b[i] break end
  end
  if not x then return nil end
  for i = 0, #self.cells do if not Q.iszero(a[i] - x * b[i]) then return nil end end
  return x
end
local all = { ast = { op = "all" } }
function C:prob(E) return self:cond(E, all) end
function C:count(E)
  local v = reduce(self, self:vec(E))
  for i = 1, #self.cells do if not Q.iszero(v[i]) then return nil end end
  if Q.iszero(v[0]) and not self.scaled then return nil end
  if not self.scaled then return nil end
  return v[0]
end
function C:literal(i, j)      -- Ereignis zum j-ten Wert des Merkmals i
  local a = self.attributes[i]
  if a.binary then
    local s = { op = "set", i = a[1] }
    return { ast = j == 1 and s or { op = "not", s } }
  end
  return { ast = { op = "set", i = a[j] } }
end
function C:attribute(name)
  for i, a in ipairs(self.attributes) do
    for j, k in ipairs(a) do if self.names[k] == name then return i, j end end
  end
end
-- Reihenfolge der Merkmale aus Namen; fehlende werden weggelassen, wenn only gesetzt ist
function C:order(names, only)
  local L, seen = {}, {}
  for _, s in ipairs(names or {}) do
    local i = self:attribute(strip(s)) or self:attribute(splittop(strip(s))[1])
    if not i then self.warn("order: '" .. s .. "' ist kein Ereignis des Modells")
    elseif not seen[i] then seen[i] = true; L[#L + 1] = i end
  end
  if #L == 0 or not only then
    for i = 1, #self.attributes do if not seen[i] then L[#L + 1] = i end end
  end
  return L
end
function C:tree(order)
  local function grow(node, k)
    if not order[k] then return end
    local a = self.attributes[order[k]]
    node.kids = {}
    for j = 1, a.binary and 2 or #a do
      local E = self:literal(order[k], j)
      local F = node.event and meet(node.event, E) or E
      local kid = { event = F, literal = E, depth = k, parent = node, index = j, attribute = order[k] }
      kid.p = node.event and self:cond(E, node.event) or not node.event and self:prob(E) or nil
      kid.P = self:prob(F)
      kid.n = self:count(F)
      node.kids[j] = kid
      grow(kid, k + 1)
    end
  end
  local root = { depth = 0, P = Q.new(1), n = self:count(all) }
  grow(root, 1)
  return root
end
-- Anteil des Ereignisses an einem Knoten: true (ganz enthalten), false (nicht) oder "part"
function C:covers(E, node)
  local yes, no
  for _, c in ipairs(self.cells) do
    if not node.event or S.holds(node.event.ast, c) then
      if S.holds(E.ast, c) then yes = true else no = true end
    end
  end
  return yes and (no and "part" or true) or false
end
function C:independent(a, b)
  local E, F = self:event(a), self:event(b)
  if not E or not F then return nil end
  local x, y, z = self:prob(E), self:prob(F), self:prob(meet(E, F))
  if not (x and y and z) then return nil end
  return x * y == z, x, y, z
end

local function eventmodel(M, o, givens)
  local self = setmetatable({ kind = "cells", rows = {}, warn = o.warn, givens = givens }, C)
  -- Merkmale: aus events oder in der Reihenfolge, in der die Namen in den Angaben stehen
  local names, attributes = {}, {}
  local known = {}
  local function add(L)
    local a = { binary = #L == 1 }
    for _, s in ipairs(L) do
      if not known[s] then
        names[#names + 1] = s; known[s] = #names
        a[#a + 1] = #names
      end
    end
    if #a > 0 then attributes[#attributes + 1] = a end
  end
  for _, e in ipairs(list(M.map.events)) do add(list(e)) end
  for _, g in ipairs(givens) do
    for _, s in ipairs { g.b or "", g.a } do
      local V = S.variables(s)
      table.sort(V, function(x, y) return (s:find(x, 1, true) or 0) < (s:find(y, 1, true) or 0) end)
      for _, v in ipairs(V) do add { v } end
    end
  end
  for _, v in ipairs(list(M.map.independent)) do add { v } end
  if #names == 0 then return nil end
  self.names, self.attributes = names, attributes
  local cells = { 0 }
  for _, a in ipairs(attributes) do
    local T = {}
    for _, c in ipairs(cells) do
      for _, k in ipairs(a) do T[#T + 1] = c | (1 << (k - 1)) end
      if a.binary then T[#T + 1] = c end
    end
    cells = T
  end
  if #cells > 256 then o.warn("zu viele Ereignisse (" .. #cells .. " Grundbereiche)") return nil end
  self.cells = cells
  local total = M.map.total and Q.parse(M.map.total)
  self.scaled = total ~= nil
  for _, g in ipairs(givens) do if g.kind == "n" then self.scaled = true end end
  local function use(v, b, what)
    if not equation(self, v, b) then o.warn("'" .. what .. "' widerspricht den uebrigen Angaben") self.bad = true end
  end
  local whole = self:vec(all)
  if total then use(self:vec(all), total, "total=" .. tostring(total)) end
  if not self.scaled then use(self:vec(all), Q.new(1), "Summe 1") end
  for _, g in ipairs(givens) do
    local E, F = self:event(g.a), g.b and self:event(g.b)
    if E and (F or not g.b) then
      g.E, g.F = E, F
      if g.kind == "n" then use(self:vec(E), g.value, g.raw)
      elseif F then use(combine(self:vec(meet(E, F)), g.value, self:vec(F)), Q.new(0), g.raw)
      else use(combine(self:vec(E), g.value, whole), Q.new(0), g.raw) end
    end
  end
  -- Unabhaengigkeit: fuer jede Auswahl P(a und Rest) = P(a) P(Rest)
  local I = list(M.map.independent)
  for mask = 1, (1 << #I) - 1 do
    local A = {}
    for i = 1, #I do if mask >> (i - 1) & 1 == 1 then A[#A + 1] = self:event(I[i]) end end
    if #A > 1 then
      local done
      for i, E in ipairs(A) do
        local p = self:prob(E)
        if p then
          local R
          for j, F in ipairs(A) do if j ~= i then R = R and meet(R, F) or F end end
          use(combine(self:vec(meet(E, R)), p, self:vec(R)), Q.new(0), "independent")
          done = true
          break
        end
      end
      if not done then o.warn("independent: keine der Wahrscheinlichkeiten ist bekannt") end
    end
  end
  for i, c in ipairs(cells) do
    local v = reduce(self, vector(self, function(x) return x == c end))
    local fixed = true
    for j = 1, #cells do if not Q.iszero(v[j]) then fixed = false break end end
    if fixed and v[0] < 0 and not self.bad then
      o.warn("die Angaben ergeben eine negative Wahrscheinlichkeit") self.bad = true
    end
  end
  return self
end

------------------------------------------------------------------------
-- 3. Modell als Baum
------------------------------------------------------------------------
local T = {}
T.__index = T

local function complement(s) return "\\overline{" .. s .. "}" end
local maxleaves = 4096

-- Blaetter einsammeln; jedes Blatt hat path = {labels}, P
local function finish(self)
  local L, labels, seen, depth = {}, {}, {}, nil
  local function walk(node, path, p)
    node.P = p
    if not node.kids then
      L[#L + 1] = { path = path, P = p, node = node }
      node.leaf = L[#L]
      if depth == nil then depth = #path elseif depth ~= #path then depth = false end
      return
    end
    for i, k in ipairs(node.kids) do
      k.parent, k.index, k.depth = node, i, node.depth + 1
      if not seen[k.label] then seen[k.label] = true; labels[#labels + 1] = k.label end
      local q = { table.unpack(path) }
      q[#q + 1] = k.label
      walk(k, q, p and k.p and p * k.p or nil)
    end
  end
  self.root.depth = 0
  walk(self.root, {}, Q.new(1))
  self.leaves, self.labels, self.stagecount = L, labels, depth
  if self.success then
    for _, l in ipairs(L) do
      l.x = 0
      for _, s in ipairs(l.path) do if s == self.success then l.x = l.x + 1 end end
    end
  end
  return self
end

-- Ausgaenge {A=1/2, B, C}: Liste {label, p, raw, text}
local function outcomes(v, warn)
  local O, open, sum, plain = {}, 0, Q.new(0), true
  for _, e in ipairs(expand(list(v))) do
    local eq = K.findeq(e)
    local o = { label = strip(eq and e:sub(1, eq - 1) or e) }
    if eq then
      local t = trim(e:sub(eq + 1))
      plain = false
      o.p, o.style, o.raw = Q.parse(t)
      if o.p then sum = sum + o.p else o.text = strip(t) end
    else open = open + 1 end
    O[#O + 1] = o
  end
  for _, o in ipairs(O) do
    if not o.p and not o.text then
      o.p = (Q.new(1) - sum) / open
      if plain then o.raw = { 1, #O } o.style = "fraction" end
    end
  end
  return O
end
local function checksum(kids, warn, where)
  local s = Q.new(0)
  for _, k in ipairs(kids) do
    if not k.p then return end
    if k.p < 0 or k.p > 1 then warn("Wahrscheinlichkeit " .. tostring(k.p) .. " bei " .. k.label .. " liegt nicht zwischen 0 und 1") end
    s = s + k.p
  end
  if s ~= Q.new(1) then warn("Wahrscheinlichkeiten " .. where .. " ergeben zusammen " .. tostring(s) .. " statt 1") end
end

local function urnmodel(M, o)
  local urn = {}
  local keep = {}
  for _, s in ipairs(list(M.map.merge)) do keep[s] = true end
  local rest
  for _, e in ipairs(list(M.map.urn)) do
    local eq = K.findeq(e)
    local l = strip(eq and e:sub(1, eq - 1) or e)
    local n = eq and math.tointeger(tonumber(strip(e:sub(eq + 1)))) or 1
    if not n or n < 0 then o.warn("urn: Anzahl bei " .. l .. " nicht lesbar") n = 0 end
    if next(keep) and not keep[l] then
      if not rest then rest = { n = 0 }; urn[#urn + 1] = rest end
      rest.n, rest.first = rest.n + n, rest.first or l
    else urn[#urn + 1] = { label = l, n = n } end
  end
  if rest then
    local k, more = next(keep)
    rest.label = next(keep, k) and complement(table.concat(list(M.map.merge), more and "" or "\\cup ")) or complement(k)
  end
  local draws = math.tointeger(tonumber(M.map.draws or 1)) or 1
  local back = K.bool(M.map.replace, true)
  local size, count = 0, 0
  for _, u in ipairs(urn) do size = size + u.n end
  if not back and draws > size then o.warn("draws: mehr Zuege als Kugeln") draws = size end
  local root = {}
  local function grow(node, left, total, k)
    if k > draws then
      count = count + 1
      if count > maxleaves then error("zu viele Pfade", 0) end
      return
    end
    node.kids = {}
    for i, u in ipairs(urn) do
      if left[i] > 0 then
        local kid = { label = u.label, p = Q.new(left[i], total), raw = { left[i], total } }
        node.kids[#node.kids + 1] = kid
        local l = { table.unpack(left) }
        if not back then l[i] = l[i] - 1 end
        grow(kid, l, back and total or total - 1, k + 1)
      end
    end
  end
  local n = {}
  for i, u in ipairs(urn) do n[i] = u.n end
  grow(root, n, size, 1)
  return { root = root, style = "fraction", merging = true, urn = urn }
end

local function stagemodel(stages, o)
  local count = 1
  for _, s in ipairs(stages) do count = count * #s end
  if count > maxleaves then error("zu viele Pfade", 0) end
  local style
  for i, s in ipairs(stages) do
    checksum(s, o.warn, "in Stufe " .. i)
    for _, x in ipairs(s) do if x.style and x.style ~= "integer" then style = style or x.style end end
  end
  local function grow(node, k)
    if not stages[k] then return end
    node.kids = {}
    for i, x in ipairs(stages[k]) do
      local kid = { label = x.label, p = x.p, raw = x.raw, text = x.text }
      node.kids[i] = kid
      grow(kid, k + 1)
    end
  end
  local root = {}
  grow(root, 1)
  return { root = root, style = style or "fraction" }
end

local function bernoulli(M, o)
  local b = K.parse(strip(M.map.bernoulli)).map
  local n = math.tointeger(tonumber(b.n or 1)) or 1
  if n < 1 or n > 12 then o.warn("bernoulli: n muss zwischen 1 und 12 liegen") n = math.max(1, math.min(12, n)) end
  local win = strip(M.map.success or (o.language == "en" and "S" or "T"))
  local lose = strip(M.map.failure or complement(win))
  local t = strip(b.p or "$p$")
  local p, style, raw = Q.parse(t)
  local bare = t:match("^%$(.*)%$$") or t
  local other = b.q and strip(b.q) or "$1-" .. bare .. "$"
  local stage = { { label = win, p = p, raw = raw, style = style, text = not p and "$" .. bare .. "$" or nil },
    { label = lose, p = p and Q.new(1) - p, raw = raw and { raw[2] - raw[1], raw[2] }, text = not p and other or nil } }
  local stages = {}
  for i = 1, n do stages[i] = stage end
  local m = stagemodel(stages, o)
  m.success, m.trials, m.success_p, m.merging = win, n, p, true
  return m
end

local function handmade(M, o)
  local style, exact
  local function kids(str, where)
    local L, open, sum, known = {}, {}, Q.new(0), true
    for _, e in ipairs(list(str)) do
      local head, sub = e:match("^(.-)%s*(%b[])$")
      head = head or e
      local parts = splittop(head, ":")
      local k = { label = strip(parts[1]) }
      if parts[2] and trim(parts[2]) ~= "" then
        local t = trim(table.concat(parts, ":", 2))
        local st
        k.p, st, k.raw = Q.parse(t)
        if k.p then
          sum = sum + k.p
          if st ~= "integer" then style = style or st end
        else k.text, known = t ~= "?" and strip(t) or "", false end
      else open[#open + 1] = k end
      if sub then k.kids = kids(sub:sub(2, -2), "nach " .. k.label) end
      L[#L + 1] = k
    end
    if #open == 1 and known and #L > 1 then
      open[1].p = Q.new(1) - sum
      local d
      for _, k in ipairs(L) do
        if k ~= open[1] then d = k.raw and (d == nil or d == k.raw[2]) and k.raw[2] or false end
      end
      if d and open[1].p.n then open[1].raw = { open[1].p.n * (d // open[1].p.d), d } end
    end
    checksum(L, o.warn, where)
    return L
  end
  return { root = { kids = kids(M.map.tree, "am Anfang") }, style = style or "fraction" }
end

local ops = { ["="] = function(a, b) return a == b end, ["<="] = function(a, b) return a <= b end,
  [">="] = function(a, b) return a >= b end, ["<"] = function(a, b) return a < b end,
  [">"] = function(a, b) return a > b end, ["~="] = function(a, b) return a ~= b end }

-- Ereignis: Teilaussagen durch Namen ersetzen, den Rest liest hhgym-cas-expr
function T:event(str)
  if type(str) == "table" then return str end
  local atoms = {}
  local function atom(f) atoms[#atoms + 1] = f return " Zq" .. #atoms .. "z " end
  local isl = {}
  for _, l in ipairs(self.labels) do isl[l] = true end
  local bad
  local function sequence(s)
    local W = splittop(s)
    for i, w in ipairs(W) do
      W[i] = strip(w)
      if W[i] ~= "*" and not isl[W[i]] then bad = "'" .. W[i] .. "' unbekannt" end
    end
    return atom(function(l)
      if #W ~= #l.path then return false end
      for i, w in ipairs(W) do if w ~= "*" and w ~= l.path[i] then return false end end
      return true
    end)
  end
  local function number(name)      -- Groesse zu einem Blatt
    if isl[name] then
      return function(l) local n = 0 for _, s in ipairs(l.path) do if s == name then n = n + 1 end end return n end
    elseif name == "X" and self.success then return function(l) return l.x end
    elseif name == "sum" or name == "max" or name == "min" then
      return function(l)
        local r
        for _, s in ipairs(l.path) do
          local v = tonumber(s)
          if not v then return nil end
          r = not r and v or name == "sum" and r + v or name == "max" and math.max(r, v) or name == "min" and math.min(r, v)
        end
        return r
      end
    end
  end
  local s = str:gsub("\\leq?%f[%A]", "<="):gsub("\\geq?%f[%A]", ">="):gsub("\\neq?%f[%A]", "~="):gsub("≤", "<="):gsub("≥", ">="):gsub("!=", "~=")
  local function inner(t)
    t = t:gsub("%b()", function(g)
      if #splittop(g:sub(2, -2)) > 1 then return sequence(g:sub(2, -2)) end
      return "(" .. inner(g:sub(2, -2)) .. ")"
    end)
    t = t:gsub("([^%s%(%)<>=~&|,]+)%s*([<>~]?=?)%s*(%-?%d+%.?%d*)%s*(%.?%.?)%s*(%-?%d*)", function(name, op, x, dots, y)
      if op == "" or op == "~" then return end
      local f = number(name)
      if not f then bad = "'" .. name .. "' unbekannt" return end
      x = tonumber((x:gsub("%.$", "")))
      if y ~= "" then
        y = tonumber(y)
        return atom(function(l) local v = f(l) return v and v >= x and v <= y end)
      end
      return atom(function(l) local v = f(l) return v and ops[op](v, x) end)
    end)
    t = t:gsub("(%d+)%s*:%s*([^%s%(%)&|]+)", function(i, w)
      i, w = tonumber(i), strip(w)
      if not isl[w] then bad = "'" .. w .. "' unbekannt" end
      return atom(function(l) return l.path[i] == w end)
    end)
    t = t:gsub("%f[%a]same%f[%A]", function()
      return atom(function(l) for _, x in ipairs(l.path) do if x ~= l.path[1] then return false end end return true end)
    end)
    t = t:gsub("%f[%a]distinct%f[%A]", function()
      return atom(function(l)
        local seen = {}
        for _, x in ipairs(l.path) do if seen[x] then return false end seen[x] = true end
        return true
      end)
    end)
    return t
  end
  s = inner(s)
  if bad then self.warn("Ereignis '" .. str .. "': " .. bad) return nil end
  local names = {}
  for i = 1, #atoms do names[i] = "Zq" .. i .. "z" end
  for _, l in ipairs(self.labels) do
    names[#names + 1] = l
    atoms[#atoms + 1] = function(p) for _, x in ipairs(p.path) do if x == l then return true end end return false end
  end
  if #names > 60 then self.warn("zu viele verschiedene Ausgaenge") return nil end
  local a, err = S.parse(s, names)
  if not a then self.warn("Ereignis '" .. str .. "': " .. err) return nil end
  local set = {}
  for _, l in ipairs(self.leaves) do
    local c = 0
    for i, f in ipairs(atoms) do if f(l) then c = c | (1 << (i - 1)) end end
    set[l] = S.holds(a, c)
  end
  return { set = set, raw = str }
end
function T:holds(E, l) return E.set[l] end
function T:meet(E, F)
  local s = {}
  for _, l in ipairs(self.leaves) do s[l] = E.set[l] and F.set[l] end
  return { set = s }
end
function T:prob(E)
  local s = Q.new(0)
  for _, l in ipairs(self.leaves) do
    if E.set[l] then if not l.P then return nil end s = s + l.P end
  end
  return s
end
function T:cond(E, F)
  local a, b = self:prob(self:meet(E, F)), self:prob(F)
  if not a or not b or Q.iszero(b) then return nil end
  return a / b
end
function T:count(E)
  local p = self:prob(E)
  return p and self.total and p * self.total or nil
end
function T:independent(a, b)
  local E, F = self:event(a), self:event(b)
  if not E or not F then return nil end
  local x, y, z = self:prob(E), self:prob(F), self:prob(self:meet(E, F))
  if not (x and y and z) then return nil end
  return x * y == z, x, y, z
end
-- order: Liste der Stufen, z. B. {2,1}; nil laesst den Baum, wie er ist
function T:order(names)
  local L, seen = {}, {}
  for _, s in ipairs(names or {}) do
    local i = math.tointeger(tonumber(s))
    if not i then
      for _, l in ipairs(self.leaves) do
        for k, x in ipairs(l.path) do if x == s and not i then i = k end end
      end
    end
    if not i or i < 1 or i > (self.stagecount or 0) then self.warn("order: '" .. s .. "' ist keine Stufe des Baums")
    elseif not seen[i] then seen[i] = true; L[#L + 1] = i end
  end
  for i = 1, self.stagecount or 0 do if not seen[i] then L[#L + 1] = i end end
  return L
end
function T:tree(order)
  local plain = true
  for i, k in ipairs(order or {}) do if i ~= k then plain = false end end
  local function counts(node)
    node.n = node.P and self.total and node.P * self.total or nil
    for _, k in ipairs(node.kids or {}) do counts(k) end
  end
  if plain then counts(self.root) return self.root end
  if not self.stagecount then
    self.warn("umkehren geht nur, wenn alle Pfade gleich lang sind")
    counts(self.root)
    return self.root
  end
  local root = { depth = 0, leaves = {}, P = Q.new(0) }
  for _, l in ipairs(self.leaves) do
    local node = root
    root.P = l.P and root.P and root.P + l.P
    for k, i in ipairs(order) do
      local s = l.path[i]
      node.kids, node.find = node.kids or {}, node.find or {}
      local kid = node.find[s]
      if not kid then
        kid = { label = s, P = Q.new(0), depth = k, parent = node, index = #node.kids + 1 }
        node.kids[#node.kids + 1], node.find[s] = kid, kid
      end
      kid.P = l.P and kid.P and kid.P + l.P or nil
      node = kid
    end
    node.leaf = l
  end
  local function ratios(node)
    for _, k in ipairs(node.kids or {}) do
      if k.P and node.P and not Q.iszero(node.P) then k.p = k.P / node.P end
      if not k.p and k.P == nil then k.text = "" end
      ratios(k)
    end
  end
  ratios(root)
  counts(root)
  return root
end
function T:covers(E, node)
  if node.leaf then return E.set[node.leaf] and true or false end
  local yes, no
  for _, k in ipairs(node.kids or {}) do
    local c = self:covers(E, k)
    if c then yes = true end
    if c ~= true then no = true end
  end
  return yes and (no and "part" or true) or false
end

------------------------------------------------------------------------
-- 4. Modell lesen
------------------------------------------------------------------------
P.keys = "events;independent;total;urn;draws;replace;merge;outcomes;stages;bernoulli;success;failure;tree"
function P.model(text, o)
  local M = K.parse(text)
  local givens, style = {}, nil
  for _, it in ipairs(M.order) do
    local kind, a, b = P.split(it.k)
    if kind and it.v then
      local v, st = Q.parse(it.v)
      if not v then o.warn("Angabe '" .. it.raw .. "' nicht lesbar")
      else
        kind = kind == "h" and "P" or kind
        givens[#givens + 1] = { kind = kind, a = a, b = b, value = v, raw = it.raw, style = st }
        if kind == "P" and st ~= "integer" then style = style or st end
      end
    end
  end
  local ok, m = pcall(function()
    if M.map.urn then return urnmodel(M, o)
    elseif M.map.outcomes then
      local s, L = outcomes(M.map.outcomes, o.warn), {}
      if not K.bool(M.map.replace, true) then   -- ohne Zuruecklegen: wie eine Urne mit lauter einzelnen Kugeln
        for i, x in ipairs(s) do
          if x.p ~= s[1].p then error("replace=false: die Ergebnisse von outcomes muessen gleich wahrscheinlich sein", 0) end
          L[i] = "{" .. x.label .. "}=1"
        end
        M.map.urn = "{" .. table.concat(L, ",") .. "}"
        return urnmodel(M, o)
      end
      for i = 1, math.tointeger(tonumber(M.map.draws or 1)) or 1 do L[i] = s end
      local r = stagemodel(L, o)
      r.merging = true
      return r
    elseif M.map.stages then
      local L = {}
      for i, s in ipairs(list(M.map.stages)) do L[i] = outcomes(s, o.warn) end
      return stagemodel(L, o)
    elseif M.map.bernoulli then return bernoulli(M, o)
    elseif M.map.tree then return handmade(M, o)
    end
  end)
  if not ok then
    if type(m) ~= "string" or m:find("%.lua:%d") then error(m, 0) end
    o.warn(m)
    return nil
  end
  if m then
    m.kind, m.warn = "tree", o.warn
    m.total = M.map.total and Q.parse(M.map.total) or nil
    return finish(setmetatable(m, T))
  end
  if #givens > 0 or M.map.events then
    m = eventmodel(M, o, givens)
    if m then m.style = style end
    return m
  end
  return nil
end

local function query(self, str)
  local kind, a, b = P.split(str)
  local E = self:event(a)
  local F = b and self:event(b)
  if not E or b and not F then return nil end
  if kind == "n" then return self:count(F and self:meet(E, F) or E), "n", E, F end
  return F and self:cond(E, F) or not F and self:prob(E) or nil, "P", E, F
end
C.query, T.query = query, query

return P
