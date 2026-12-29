-- hhgym-sets-calc-sets.lua -- Mengenausdruecke, Anzahlen und Elemente
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local S = require('hhgym-sets-calc-sets')
--   Ausdruecke: parse, variables, codes, holds, tex aus hhgym-cas-expr.lua
--   Anzahlen: Y = S.system(n); Y:add(t, wert, name) -> true | false, Grund
--             Y:value(t) -> Zahl | nil (unbestimmt); Y:close() nutzt "Summe 0"
--   Elemente: S.sort({{name=, items={..}}, ..}, n) -> cell[c] = {elemente}
local S = {}
for k, v in pairs(require("hhgym-cas-expr")) do S[k] = v end
local abs = math.abs

------------------------------------------------------------------------
-- 1. Anzahlen: lineares Gleichungssystem fuer die 2^n Grundbereiche
------------------------------------------------------------------------
local Y = {}
Y.__index = Y
function S.system(n) return setmetatable({ n = n, m = 1 << n, rows = {} }, Y) end
local eps = 1e-7
-- Zeile mit den vorhandenen Stufenzeilen verkleinern
local function reduce(self, r)
  for _, q in ipairs(self.rows) do
    local f = r[q.p]
    if abs(f) > eps then
      for c = 0, self.m do r[c] = r[c] - f * q[c] end
      r[q.p] = 0
    end
  end
  return r
end
function Y:add(t, v)
  local r = { [self.m] = v }          -- Spalte m = rechte Seite
  for c = 0, self.m - 1 do r[c] = t[c] and 1 or 0 end
  reduce(self, r)
  local p
  for c = 0, self.m - 1 do if abs(r[c]) > eps then p = c break end end
  if not p then return abs(r[self.m]) < eps * math.max(1, abs(v)), abs(r[self.m]) < eps * math.max(1, abs(v)) and "bekannt" or "widerspruch" end
  local f = r[p]
  for c = 0, self.m do r[c] = r[c] / f end
  r.p = p
  for _, q in ipairs(self.rows) do
    local g = q[p]
    if abs(g) > eps then for c = 0, self.m do q[c] = q[c] - g * r[c] end end
  end
  self.rows[#self.rows + 1] = r
  return true
end
function Y:value(t)
  local r = { [self.m] = 0 }
  for c = 0, self.m - 1 do r[c] = t[c] and 1 or 0 end
  reduce(self, r)
  for c = 0, self.m - 1 do if abs(r[c]) > eps then return nil end end
  local v = -r[self.m]
  local k = math.floor(v + 0.5)
  return abs(v - k) < 1e-6 and k or v
end
-- Anzahlen sind nie negativ: ist eine Summe mit lauter gleichen Vorzeichen 0,
-- sind alle ihre Bereiche leer
function Y:close()
  repeat
    local again = false
    for _, q in ipairs(self.rows) do
      if abs(q[self.m]) < eps then
        local pos, cs = true, {}
        for c = 0, self.m - 1 do
          if q[c] < -eps then pos = false elseif q[c] > eps then cs[#cs + 1] = c end
        end
        if pos and #cs > 1 then
          for _, c in ipairs(cs) do self:add({ [c] = true }, 0) end
          again = true break
        end
      end
    end
  until not again
end

------------------------------------------------------------------------
-- 2. Elemente einsortieren
------------------------------------------------------------------------
-- lists = { {i = Nummer der Menge | 0 (Grundmenge), items = {..}} }
function S.sort(lists)
  local code, order = {}, {}
  for _, l in ipairs(lists) do
    for _, e in ipairs(l.items) do
      if not code[e] then code[e] = 0; order[#order + 1] = e end
      if l.i > 0 then code[e] = code[e] | (1 << (l.i - 1)) end
    end
  end
  local cell = {}
  for _, e in ipairs(order) do
    local c = code[e]
    cell[c] = cell[c] or {}
    cell[c][#cell[c] + 1] = e
  end
  return cell, order, code
end

return S
