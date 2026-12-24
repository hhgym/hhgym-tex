-- hhgym-base-markov.lua -- Markow-Ketten mit endlich vielen Zustaenden
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local C = Markov.new(T)      T[i][j] = P(i -> j), Brueche (hhgym-base-rational) oder Zahlen;
--                                nil und Meldung, wenn eine Zeile nicht die Summe 1 hat
--   C:power(n)                   Matrix der n-Schritt-Wahrscheinlichkeiten
--   C:after(v, n)                Verteilung nach n Schritten, v = Startverteilung
--   C.classes                    Klassen { {Zustaende}, closed=, period= };  C.class[i] = Nummer
--   C:stationary()               Liste: zu jeder abgeschlossenen Klasse ihre stationaere Verteilung
--   C:limit(v)                   Grenzverteilung, nil wenn es keine gibt
--   C:hit(H)                     h[i] = Wahrscheinlichkeit, H (Menge {[j]=true}) von i aus zu erreichen
--   C:steps(H)                   mittlere Schrittzahl bis H (false = unendlich)
--   C:within(H, n)               Wahrscheinlichkeit, H in hoechstens n Schritten zu erreichen
--   C:visits(H)                  Fundamentalmatrix (I-Q)^-1 der Zustaende ausserhalb H, ihre Liste
-- Gerechnet wird exakt, solange Zaehler und Nenner in 64 Bit passen, sonst mit Gleitkommazahlen.
local Mk = {}
local Q = require("hhgym-base-rational")
local C = {}
C.__index = C
local zero, one = Q.new(0), Q.new(1)
local val, abs = Q.value, math.abs

-- a*x = b (b mit mehreren Spalten); nil, wenn a singulaer ist
local function solve(a, b)
  local n, A = #a, {}
  local w = #b[1]
  for i = 1, n do
    A[i] = {}
    for j = 1, n do A[i][j] = a[i][j] end
    for j = 1, w do A[i][n + j] = b[i][j] end
  end
  for k = 1, n do
    local p = k
    for i = k + 1, n do if abs(val(A[i][k])) > abs(val(A[p][k])) then p = i end end
    if abs(val(A[p][k])) < 1e-13 then return nil end
    A[k], A[p] = A[p], A[k]
    local d = A[k][k]
    for j = k, n + w do A[k][j] = A[k][j] / d end
    for i = 1, n do
      if i ~= k and not (Q.exact(A[i][k]) and A[i][k].n == 0) then
        local f = A[i][k]
        for j = k, n + w do A[i][j] = A[i][j] - f * A[k][j] end
      end
    end
  end
  local X = {}
  for i = 1, n do X[i] = {} for j = 1, w do X[i][j] = A[i][n + j] end end
  return X
end
Mk.solve = solve
local function mul(a, b)
  local n, c = #a, {}
  for i = 1, n do
    c[i] = {}
    for j = 1, n do
      local s = zero
      for k = 1, n do if val(a[i][k]) ~= 0 and val(b[k][j]) ~= 0 then s = s + a[i][k] * b[k][j] end end
      c[i][j] = s
    end
  end
  return c
end

function Mk.new(T)
  local n = #T
  local c = setmetatable({ T = {}, n = n }, C)
  for i = 1, n do
    c.T[i] = {}
    local s = zero
    for j = 1, n do
      local p = Q.lift(T[i][j] or 0)
      if val(p) < -1e-15 or val(p) > 1 + 1e-12 then return nil, i, "range" end
      c.T[i][j] = p
      s = s + p
    end
    if Q.cmp(s, 1) ~= 0 and abs(val(s) - 1) > 1e-9 then return nil, i, val(s) end
  end
  -- Erreichbarkeit, Klassen, Perioden
  local R = {}
  for i = 1, n do
    R[i] = { [i] = true }
    local stack = { i }
    while #stack > 0 do
      local k = table.remove(stack)
      for j = 1, n do if val(c.T[k][j]) > 0 and not R[i][j] then R[i][j] = true stack[#stack + 1] = j end end
    end
  end
  c.reach, c.classes, c.class = R, {}, {}
  for i = 1, n do
    if not c.class[i] then
      local S = { closed = true }
      for j = i, n do if R[i][j] and R[j][i] then S[#S + 1] = j c.class[j] = #c.classes + 1 end end
      for j = 1, n do if R[i][j] and not R[j][i] then S.closed = false end end
      local level, g, queue = { [i] = 0 }, 0, { i }
      local head = 1
      while queue[head] do
        local k = queue[head]
        head = head + 1
        for _, j in ipairs(S) do
          if val(c.T[k][j]) > 0 then
            if level[j] then g = Q.gcd(g, level[k] + 1 - level[j]) else level[j] = level[k] + 1 queue[#queue + 1] = j end
          end
        end
      end
      S.period = g
      c.classes[#c.classes + 1] = S
    end
  end
  return c
end

function C:power(n)
  local r, b = {}, self.T
  for i = 1, self.n do r[i] = {} for j = 1, self.n do r[i][j] = i == j and one or zero end end
  while n > 0 do
    if n % 2 == 1 then r = mul(r, b) end
    n = n // 2
    if n > 0 then b = mul(b, b) end
  end
  return r
end
function C:step(v)
  local w = {}
  for j = 1, self.n do
    local s = zero
    for i = 1, self.n do if val(v[i]) ~= 0 and val(self.T[i][j]) ~= 0 then s = s + v[i] * self.T[i][j] end end
    w[j] = s
  end
  return w
end
function C:after(v, n)
  if n <= 64 then for _ = 1, n do v = self:step(v) end return v end
  local P, w = self:power(n), {}
  for j = 1, self.n do w[j] = zero for i = 1, self.n do w[j] = w[j] + v[i] * P[i][j] end end
  return w
end

function C:stationary()
  local L = {}
  for _, S in ipairs(self.classes) do
    if S.closed then
      -- pi(T-I)=0, letzte Gleichung durch die Summe 1 ersetzt
      local m, a, b = #S, {}, {}
      for r = 1, m do
        a[r], b[r] = {}, { r == m and one or zero }
        for s = 1, m do a[r][s] = r == m and one or self.T[S[s]][S[r]] - (r == s and 1 or 0) end
      end
      local x, v = solve(a, b), {}
      for i = 1, self.n do v[i] = zero end
      for s = 1, m do v[S[s]] = x[s][1] end
      L[#L + 1] = v
    end
  end
  return L
end

-- lineares System fuer die Zustaende ausserhalb H, von denen aus H erreichbar ist
local function outside(self, H)
  local I = {}
  for i = 1, self.n do
    if not H[i] then for j in pairs(H) do if self.reach[i][j] then I[#I + 1] = i break end end end
  end
  local a = {}
  for r, i in ipairs(I) do a[r] = {} for s, j in ipairs(I) do a[r][s] = (r == s and one or zero) - self.T[i][j] end end
  return I, a
end
function C:hit(H)
  local I, a = outside(self, H)
  local h, b = {}, {}
  for i = 1, self.n do h[i] = H[i] and one or zero end
  if #I == 0 then return h end
  for r, i in ipairs(I) do b[r] = { zero } for j in pairs(H) do b[r][1] = b[r][1] + self.T[i][j] end end
  -- Zustaende ausserhalb I erreichen H nie; ihr Anteil faellt weg
  local x = solve(a, b)
  for r, i in ipairs(I) do h[i] = x[r][1] end
  return h
end
function C:steps(H)
  local h, k = self:hit(H), {}
  local I, A, b = {}, {}, {}
  for i = 1, self.n do
    if H[i] then k[i] = zero elseif Q.cmp(h[i], 1) ~= 0 then k[i] = false else I[#I + 1] = i end
  end
  if #I == 0 then return k end
  for r, i in ipairs(I) do A[r], b[r] = {}, { one } for s, j in ipairs(I) do A[r][s] = (r == s and one or zero) - self.T[i][j] end end
  local x = solve(A, b)
  for r, i in ipairs(I) do k[i] = x[r][1] end
  return k
end
function C:within(H, n)
  local T = {}
  for i = 1, self.n do T[i] = {} for j = 1, self.n do T[i][j] = H[i] and (i == j and one or zero) or self.T[i][j] end end
  local P, h = Mk.new(T):power(n), {}
  for i = 1, self.n do h[i] = zero for j in pairs(H) do h[i] = h[i] + P[i][j] end end
  return h
end
function C:visits(H)
  local I, A, b = {}, {}, {}
  for i = 1, self.n do if not H[i] then I[#I + 1] = i end end
  if #I == 0 then return {}, I end
  for r, i in ipairs(I) do
    A[r], b[r] = {}, {}
    for s, j in ipairs(I) do A[r][s] = (r == s and one or zero) - self.T[i][j] b[r][s] = r == s and one or zero end
  end
  return solve(A, b), I
end
-- rekurrente Zustaende als Menge
function C:closed()
  local H = {}
  for _, S in ipairs(self.classes) do if S.closed then for _, i in ipairs(S) do H[i] = true end end end
  return H
end
function C:limit(v)
  local L, w, k = self:stationary(), {}, 0
  for i = 1, self.n do w[i] = zero end
  for _, S in ipairs(self.classes) do
    if S.closed then
      k = k + 1
      local H, p = {}, zero
      for _, i in ipairs(S) do H[i] = true end
      local h = self:hit(H)
      for i = 1, self.n do p = p + v[i] * h[i] end
      if S.period > 1 and Q.cmp(p, 0) ~= 0 then
        -- periodische Klasse: nur dann ein Grenzwert, wenn der Start schon passt
        local a, b = self:after(v, 5040), self:after(v, 5041)
        for i = 1, self.n do if abs(val(a[i]) - val(b[i])) > 1e-9 then return nil end end
      end
      for i = 1, self.n do w[i] = w[i] + p * L[k][i] end
    end
  end
  return w
end
return Mk
