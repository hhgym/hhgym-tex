-- hhgym-base-joint.lua -- zwei Zufallsgroessen: gemeinsame Verteilung, Raender, Kovarianz, Funktionen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local J = require('hhgym-base-joint')
--   j = J.pairs({ {x, y, p}, .. }, "X", "Y")     Werte und Wahrscheinlichkeiten als hhgym-base-rational
--   j = J.independent(d1, d2, "X", "Y")          zwei Verteilungen aus hhgym-base-distributions
--   j = J.normal(mu1, mu2, s1, s2, rho, "X", "Y") zweidimensionale Normalverteilung
--   j.xs, j.ys, j.P[i][k]                        Werte (Brueche) und Tabelle (nur diskret)
--   j:marginal(1|2), j:func("X+Y")               Verteilung wie aus V.new
--   j:given(E, "Y")                              Verteilung eines Ausdrucks unter der Bedingung E
--   j:event("X+Y<=3 and X>1"), j:prob(E), j:meet(E, F)
--   j:mean("X*Y"), j:cov("X", "Y"), j:var("X+Y"), j:corr(), j:independent()
--   j.cut                                        weggelassene Wahrscheinlichkeit unendlicher Traeger
local J = {}
local K = require("hhgym-base")
local Q = require("hhgym-base-rational")
local V = require("hhgym-base-distributions")
local abs, floor, sqrt, exp, pi, max, min, inf = math.abs, math.floor, math.sqrt, math.exp, math.pi, math.max, math.min, math.huge
local mt = {}
mt.__index = mt

------------------------------------------------------------------------
-- 1. Terme in zwei Variablen
------------------------------------------------------------------------
local function qmax(...) local r for _, a in ipairs { ... } do if not r or Q.cmp(a, r) > 0 then r = Q.lift(a) end end return r end
local function qmin(...) local r for _, a in ipairs { ... } do if not r or Q.cmp(a, r) < 0 then r = Q.lift(a) end end return r end
local qenv = K.mathenv("deg", { max = qmax, min = qmin, abs = function(a) return Q.cmp(a, 0) < 0 and -Q.lift(a) or Q.lift(a) end })
local fenv = K.mathenv("deg")
local function rename(s, name, to)
  local hit = false
  s = (" " .. s .. " "):gsub("%f[%w_]" .. name:gsub("%p", "%%%0") .. "%f[^%w_]", function() hit = true return "(" .. to .. ")" end)
  return K.trim(s), hit
end
-- Text -> { f(x, y) als Zahl, q(xq, yq) als Bruch, usex, usey }
function mt:term(text)
  self.terms = self.terms or {}
  if self.terms[text] then return self.terms[text] end
  local s = K.stripbraces(V.normalize(text)):gsub("(%d)%s*%f[%a]", "%1*")
  s = s:gsub("|([^|]+)|", "abs(%1)")
  local ux, uy
  s, ux = rename(s, self.a, "XX")
  s, uy = rename(s, self.b, "YY")
  local function compile(base)
    local env = setmetatable({}, { __index = base })
    local fn = load("return " .. s, "Ausdruck", "t", env)
    if not fn then error("'" .. text .. "' nicht lesbar", 0) end
    return function(x, y) env.XX, env.YY = x, y return pcall(fn) end
  end
  local F, G = compile(fenv), compile(qenv)
  local t = { usex = ux, usey = uy, text = text }
  function t.f(x, y)
    local ok, v = F(x, y)
    if not ok or type(v) ~= "number" then error("'" .. text .. "' nicht lesbar", 0) end
    return v
  end
  function t.q(x, y)
    local v = t.f(Q.value(x), Q.value(y))
    if Q.exact(x) and Q.exact(y) then
      local ok, w = G(x, y)
      if ok and w then w = Q.lift(w) if abs(Q.value(w) - v) <= 1e-9 * max(1, abs(v)) then return w end end
    end
    return Q.lift(v)
  end
  self.terms[text] = t
  return t
end

------------------------------------------------------------------------
-- 2. Ereignisse
------------------------------------------------------------------------
local rels = { ["<="] = true, [">="] = true, ["~="] = true, ["<"] = true, [">"] = true, ["="] = true }
local function compare(d, op)          -- d = links - rechts
  local eq = abs(d) <= 1e-9
  if op == "=" then return eq elseif op == "~=" then return not eq
  elseif op == "<=" then return eq or d < 0 elseif op == ">=" then return eq or d > 0
  elseif op == "<" then return not eq and d < 0 end
  return not eq and d > 0
end
local function find(s, word)
  local depth = 0
  for i = 1, #s do
    local c = s:sub(i, i)
    if c == "(" or c == "{" then depth = depth + 1 elseif c == ")" or c == "}" then depth = depth - 1 end
    if depth == 0 and s:sub(i, i + #word - 1) == word and (word == "," or not s:sub(i - 1, i - 1):match("[%w_]") and not s:sub(i + #word, i + #word):match("[%w_]")) then return i end
  end
end
function mt:event(text)
  local lines = {}
  local parse
  local function chain(s)
    local parts, ops, cur, depth, i = {}, {}, "", 0, 1
    while i <= #s do
      local c, two = s:sub(i, i), s:sub(i, i + 1)
      if c == "(" or c == "{" then depth = depth + 1 elseif c == ")" or c == "}" then depth = depth - 1 end
      local op = depth == 0 and (rels[two] and two or rels[c] and c)
      if op then parts[#parts + 1], ops[#ops + 1], cur = cur, op, "" i = i + #op
      else cur = cur .. c i = i + 1 end
    end
    parts[#parts + 1] = cur
    if #ops == 0 then error("'" .. s .. "' enthaelt keinen Vergleich", 0) end
    local T = {}
    for k, p in ipairs(parts) do
      if select(2, p:gsub("|", "")) % 2 == 1 then error("'" .. s .. "' nicht lesbar", 0) end
      T[k] = self:term(p)
      T[k].f(0.5, 0.25)
    end
    for k = 1, #ops do lines[#lines + 1] = { T[k], T[k + 1] } end
    return function(x, y)
      for k, op in ipairs(ops) do if not compare(T[k].f(x, y) - T[k + 1].f(x, y), op) then return false end end
      return true
    end
  end
  function parse(s)
    s = K.trim(s)
    for _, w in ipairs { "or", "and", "," } do
      local i = find(s, w)
      if i then
        local a, b = parse(s:sub(1, i - 1)), parse(s:sub(i + #w))
        if w == "or" then return function(x, y) return a(x, y) or b(x, y) end end
        return function(x, y) return a(x, y) and b(x, y) end
      end
    end
    if s:match("^not%f[%W]") then local a = parse(s:sub(4)) return function(x, y) return not a(x, y) end end
    if s:match("^%b()$") and s:find("[<>=]") then return parse(s:sub(2, -2)) end
    return chain(s)
  end
  local ok, f = pcall(parse, K.stripbraces(V.normalize(text)))
  if not ok then return nil, f end
  return { holds = f, lines = lines, text = text }
end
function mt:meet(E, F)
  local L = {}
  for _, l in ipairs(E.lines) do L[#L + 1] = l end
  for _, l in ipairs(F.lines) do L[#L + 1] = l end
  return { holds = function(x, y) return E.holds(x, y) and F.holds(x, y) end, lines = L }
end

------------------------------------------------------------------------
-- 3. Tabelle
------------------------------------------------------------------------
local function sorted(T)
  table.sort(T, function(a, b) return Q.value(a) < Q.value(b) end)
  local L = {}
  for _, x in ipairs(T) do if not L[1] or abs(Q.value(L[#L]) - Q.value(x)) > 1e-12 then L[#L + 1] = x end end
  return L
end
local function index(L, x)
  local v = Q.value(x)
  for i, y in ipairs(L) do if abs(Q.value(y) - v) <= 1e-12 then return i end end
end
function J.pairs(L, a, b)
  local X, Y = {}, {}
  for i, e in ipairs(L) do X[i], Y[i] = e[1], e[2] end
  local j = setmetatable({ a = a or "X", b = b or "Y", xs = sorted(X), ys = sorted(Y), P = {} }, mt)
  for i = 1, #j.xs do j.P[i] = {} for k = 1, #j.ys do j.P[i][k] = Q.new(0) end end
  for _, e in ipairs(L) do
    local i, k = index(j.xs, e[1]), index(j.ys, e[2])
    j.P[i][k] = j.P[i][k] + e[3]
  end
  return j
end
-- Werte mit Wahrscheinlichkeiten; unendliche Traeger bis auf 1e-13 abgeschnitten
local function values(d)
  local T = {}
  if d.points then
    for _, e in ipairs(d.table or {}) do T[#T + 1] = { e.xq, e.p } end
    return T, 0
  end
  if not d.discrete then error("beide Zufallsgroessen muessen diskret oder beide normalverteilt sein", 0) end
  local hi, lo = d.hi, d.lo
  if lo == -inf then lo = d:quantile(1e-13) end
  if hi == inf then hi = d:quantile(1 - 1e-13) end
  if hi - lo > 400 then error("eine Zufallsgroesse hat mehr als 400 Werte", 0) end
  for k = floor(lo), floor(hi) do T[#T + 1] = { Q.new(k), d:exact(k) or Q.float(d:f(k)) } end
  return T, d.hi == inf and d:sf(hi) or 0
end
function J.independent(d1, d2, a, b)
  if d1.name == "normal" and d2.name == "normal" then
    local j = J.normal(d1.mu, d2.mu, d1.sigma, d2.sigma, 0, a, b)
    return j
  end
  local A, c1 = values(d1)
  local B, c2 = values(d2)
  if #A * #B > 40000 then error("die gemeinsame Verteilung hat mehr als 40000 Wertepaare", 0) end
  local L = {}
  for _, u in ipairs(A) do for _, v in ipairs(B) do L[#L + 1] = { u[1], v[1], u[2] * v[2] } end end
  local j = J.pairs(L, a, b)
  j.cut, j.given_independent = c1 + c2, true
  return j
end

------------------------------------------------------------------------
-- 4. Zweidimensionale Normalverteilung
------------------------------------------------------------------------
function J.normal(m1, m2, s1, s2, r, a, b)
  if not (s1 > 0 and s2 > 0) then error("die Standardabweichungen muessen positiv sein", 0) end
  if abs(r) >= 1 then error("rho muss zwischen -1 und 1 liegen", 0) end
  return setmetatable({ a = a or "X", b = b or "Y", normal = true, m1 = m1, m2 = m2, s1 = s1, s2 = s2, rho = r }, mt)
end
function mt:density(x, y)
  local u, v, r = (x - self.m1) / self.s1, (y - self.m2) / self.s2, self.rho
  return exp(-(u * u - 2 * r * u * v + v * v) / (2 * (1 - r * r))) / (2 * pi * self.s1 * self.s2 * sqrt(1 - r * r))
end
-- a + b x + c y oder nil
local function linear(t)
  local a = t.f(0, 0)
  local b, c = t.f(1, 0) - a, t.f(0, 1) - a
  for _, p in ipairs { { 2, 3 }, { -1.5, 0.7 }, { 0.3, -4 }, { -2, -3 } } do
    if abs(t.f(p[1], p[2]) - a - b * p[1] - c * p[2]) > 1e-8 * (1 + abs(a) + abs(b) + abs(c)) then return nil end
  end
  return a, b, c
end
local function normald(m, v)
  return V.new("normal", ("mu=%.15g,sigma=%.15g"):format(m, sqrt(v)))
end
local X8 = { 0.1834346424956498, 0.5255324099163290, 0.7966664774136267, 0.9602898564975363 }
local W8 = { 0.3626837833783620, 0.3137066458778873, 0.2223810344533745, 0.1012285362903763 }
-- Geraden, an denen sich ein Ereignis aendert
local function borders(self, E)
  local G = {}
  local function add(a, b, c) if abs(b) + abs(c) > 1e-12 then G[#G + 1] = { a, b, c } end end
  for _, l in ipairs(E.lines) do
    local done
    local a, b, c = linear(l[1])
    local d, e, f = linear(l[2])
    if a and d then add(a - d, b - e, c - f) done = true end
    for k = 1, 2 do
      local t, o = l[k], k == 1 and d or a
      local inner = K.trim(V.normalize(t.text)):match("^|([^|]+)|$") or K.trim(V.normalize(t.text)):match("^abs(%b())$")
      local op = l[3 - k]
      local oa, ob, oc = linear(op)
      if not done and inner and oa then
        local ia, ib, ic = linear(self:term(inner))
        if ia then add(ia - oa, ib - ob, ic - oc) add(ia + oa, ib + ob, ic + oc) done = true end
      end
    end
    if not done then error("Ereignisse der Normalverteilung muessen linear in " .. self.a .. " und " .. self.b .. " sein", 0) end
  end
  return G
end
local function normalprob(self, E)
  local G = borders(self, E)
  -- standardisieren: x = m1 + s1 u, y = m2 + s2 (r u + w v) mit unabhaengigen u, v
  local r, w = self.rho, sqrt(1 - self.rho ^ 2)
  local L = {}
  for i, g in ipairs(G) do
    L[i] = { g[1] + g[2] * self.m1 + g[3] * self.m2, g[2] * self.s1 + g[3] * self.s2 * r, g[3] * self.s2 * w }
  end
  local B = { -9, 9 }
  local function add(u) if u > -9 and u < 9 then B[#B + 1] = u end end
  for i, g in ipairs(L) do
    if abs(g[3]) < 1e-12 then if abs(g[2]) > 1e-12 then add(-g[1] / g[2]) end
    else for k = 1, i - 1 do
      local h = L[k]
      local det = g[2] * h[3] - h[2] * g[3]
      if abs(det) > 1e-12 then add((-g[1] * h[3] + h[1] * g[3]) / det) end
    end end
  end
  for u = -8, 8 do B[#B + 1] = u end
  -- steile Grenzen: um ihre Nullstelle feiner teilen
  for _, g in ipairs(L) do
    if abs(g[3]) > 1e-12 and abs(g[2]) > 4 * abs(g[3]) then
      local u0, h = -g[1] / g[2], abs(g[3] / g[2])
      for _, k in ipairs { -8, -4, -2, 0, 2, 4, 8 } do add(u0 + k * h) end
    end
  end
  table.sort(B)
  local function slice(u)
    local C = {}
    for _, g in ipairs(L) do if abs(g[3]) > 1e-12 then C[#C + 1] = -(g[1] + g[2] * u) / g[3] end end
    table.sort(C)
    local s, last = 0, -inf
    C[#C + 1] = inf
    for _, c in ipairs(C) do
      if c > last then
        local v = last == -inf and (c == inf and 0 or c - 1) or c == inf and last + 1 or (last + c) / 2
        if E.holds(self.m1 + self.s1 * u, self.m2 + self.s2 * (r * u + w * v)) then
          -- im rechten Teil ueber die Gegenseite, damit kleine Werte genau bleiben
          if last > 0 then s = s + V.phi(-last) - (c == inf and 0 or V.phi(-c))
          else s = s + (c == inf and 1 or V.phi(c)) - (last == -inf and 0 or V.phi(last)) end
        end
        last = c
      end
    end
    return s
  end
  local s = 0
  for i = 1, #B - 1 do
    local a, b = B[i], B[i + 1]
    if b - a > 1e-13 then
      local n = max(1, math.ceil((b - a) * 2))
      for k = 1, n do
        local c, h = a + (b - a) * (k - 0.5) / n, (b - a) / n / 2
        for q = 1, 4 do
          for _, sg in ipairs { -1, 1 } do
            local u = c + sg * h * X8[q]
            s = s + W8[q] * h * exp(-u * u / 2) * slice(u)
          end
        end
      end
    end
  end
  return s / sqrt(2 * pi)
end

------------------------------------------------------------------------
-- 5. Wahrscheinlichkeiten, Verteilungen, Kennzahlen
------------------------------------------------------------------------
function mt:prob(E)
  if self.normal then return Q.float(max(0, min(1, normalprob(self, E)))) end
  local s = Q.new(0)
  for i, x in ipairs(self.xs) do
    for k, y in ipairs(self.ys) do if E.holds(Q.value(x), Q.value(y)) then s = s + self.P[i][k] end end
  end
  return s
end
local function line(self, text)
  local a, b, c = linear(self:term(text))
  if not a then error("bei der Normalverteilung sind nur lineare Ausdruecke moeglich: " .. text, 0) end
  return a, b, c
end
-- Verteilung eines Ausdrucks, auch unter einer Bedingung
function mt:given(E, text)
  if self.normal then
    -- Bedingung der Form a X + b Y = c
    if E then
      local l = #E.lines == 1 and E.lines[1]
      local function on(d) return E.holds(self.m1 + d, self.m2 + 2 * d) end
      if not l or on(0.123) and on(0.456) then error("hier geht nur eine Bedingung wie " .. self.a .. "=1", 0) end
      local a1, b1, c1 = line(self, l[1].text)
      local a2, b2, c2 = line(self, l[2].text)
      local w, p, q = a2 - a1, b1 - b2, c1 - c2          -- p X + q Y = w
      if not E.text:find("=") or E.text:find("[<>~]") or E.text:find("\\[lgn]e") then error("hier geht nur eine Bedingung wie " .. self.a .. "=1", 0) end
      local a, b, c = line(self, text)
      local s11, s22, s12 = self.s1 ^ 2, self.s2 ^ 2, self.rho * self.s1 * self.s2
      local vw = p * p * s11 + q * q * s22 + 2 * p * q * s12
      local vz = b * b * s11 + c * c * s22 + 2 * b * c * s12
      local cz = b * p * s11 + c * q * s22 + (b * q + c * p) * s12
      return normald(a + b * self.m1 + c * self.m2 + cz / vw * (w - p * self.m1 - q * self.m2), max(1e-300, vz - cz * cz / vw))
    end
    local a, b, c = line(self, text)
    local v = b * b * self.s1 ^ 2 + c * c * self.s2 ^ 2 + 2 * b * c * self.rho * self.s1 * self.s2
    if v <= 0 then error("'" .. text .. "' ist keine Zufallsgroesse", 0) end
    return normald(a + b * self.m1 + c * self.m2, v)
  end
  local t = self:term(text)
  local T, all = {}, E and self:prob(E) or Q.new(1)
  if Q.value(all) == 0 then error("die Bedingung hat die Wahrscheinlichkeit 0", 0) end
  local seen = {}
  for i, x in ipairs(self.xs) do
    for k, y in ipairs(self.ys) do
      local p = self.P[i][k]
      if (not E or E.holds(Q.value(x), Q.value(y))) and Q.value(p) > 0 then
        local v = t.q(x, y)
        local key = ("%.10g"):format(Q.value(v))
        if seen[key] then seen[key].p = seen[key].p + p else
          seen[key] = { x = Q.value(v), xq = v, p = p }
          T[#T + 1] = seen[key]
        end
      end
    end
  end
  if E then for _, e in ipairs(T) do e.p = e.p / all end end
  return V.custom(T, self.style)
end
function mt:func(text) return self:given(nil, text) end
function mt:marginal(i) return self:func(i == 1 and self.a or self.b) end
-- Zeile (i=1) oder Spalte (i=2) der Tabelle zusammenzaehlen
function mt:sum(i, k)
  local s = Q.new(0)
  if i == 1 then for q = 1, #self.ys do s = s + self.P[k][q] end else for q = 1, #self.xs do s = s + self.P[q][k] end end
  return s
end
function mt:mean(text, E)
  if self.normal then
    if E then return Q.float(self:given(E, text).mean) end
    local t = self:term(text)
    local ok, a, b, c = pcall(line, self, text)
    if ok then return Q.float(a + b * self.m1 + c * self.m2) end
    -- quadratische Ausdruecke: ueber die zweiten Momente
    local f = t.f
    local a0 = f(0, 0)
    local bx, by = (f(1, 0) - f(-1, 0)) / 2, (f(0, 1) - f(0, -1)) / 2
    local cx, cy = (f(1, 0) + f(-1, 0)) / 2 - a0, (f(0, 1) + f(0, -1)) / 2 - a0
    local d = f(1, 1) - a0 - bx - by - cx - cy
    for _, p in ipairs { { 2, 3 }, { -1.5, 0.7 }, { 0.3, -4 } } do
      local x, y = p[1], p[2]
      if abs(f(x, y) - a0 - bx * x - by * y - cx * x * x - cy * y * y - d * x * y) > 1e-7 then error("Erwartungswert von '" .. text .. "' geht nur fuer hoechstens quadratische Ausdruecke", 0) end
    end
    return Q.float(a0 + bx * self.m1 + by * self.m2 + cx * (self.s1 ^ 2 + self.m1 ^ 2) + cy * (self.s2 ^ 2 + self.m2 ^ 2)
      + d * (self.rho * self.s1 * self.s2 + self.m1 * self.m2))
  end
  local t = self:term(text)
  local s, w = Q.new(0), Q.new(0)
  for i, x in ipairs(self.xs) do
    for k, y in ipairs(self.ys) do
      local p = self.P[i][k]
      if (not E or E.holds(Q.value(x), Q.value(y))) and Q.value(p) > 0 then s = s + t.q(x, y) * p w = w + p end
    end
  end
  if E then
    if Q.value(w) == 0 then error("die Bedingung hat die Wahrscheinlichkeit 0", 0) end
    return s / w
  end
  return s
end
function mt:cov(u, v, E)
  u, v = u or self.a, v or self.b
  if self.normal then
    local a1, b1, c1 = line(self, u)
    local a2, b2, c2 = line(self, v)
    if E then
      if u ~= v then error("eine bedingte Kovarianz gibt es hier nicht", 0) end
      return Q.float(self:given(E, u).var)
    end
    return Q.float(b1 * b2 * self.s1 ^ 2 + c1 * c2 * self.s2 ^ 2 + (b1 * c2 + b2 * c1) * self.rho * self.s1 * self.s2)
  end
  return self:mean("(" .. u .. ")*(" .. v .. ")", E) - self:mean(u, E) * self:mean(v, E)
end
function mt:var(u, E) return self:cov(u, u, E) end
function mt:corr(u, v, E)
  u, v = u or self.a, v or self.b
  local a, b = Q.value(self:var(u, E)), Q.value(self:var(v, E))
  if a <= 1e-14 or b <= 1e-14 then return nil end
  local c = self:cov(u, v, E)
  if Q.value(c) == 0 then return Q.new(0) end
  return Q.float(max(-1, min(1, Q.value(c) / sqrt(a * b))))
end
-- unabhaengig? sonst Indizes des ersten Paars mit P(x,y) ~= P(x) P(y)
function mt:independent()
  if self.normal then return self.rho == 0 end
  local A, B = {}, {}
  for i = 1, #self.xs do A[i] = self:sum(1, i) end
  for k = 1, #self.ys do B[k] = self:sum(2, k) end
  for i = 1, #self.xs do for k = 1, #self.ys do
    if Q.cmp(self.P[i][k], A[i] * B[k]) ~= 0 then return false, i, k end
  end end
  return true
end
return J
