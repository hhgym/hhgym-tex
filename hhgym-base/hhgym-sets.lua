-- hhgym-sets.lua -- Mengenausdruecke, Anzahlen und Elemente
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local S = require('hhgym-sets')
--   ast, fehler, hinweis = S.parse("(A \\cap B) \\setminus C", {"A","B","C"})
--        LaTeX (\cap \cup \setminus \triangle \overline{..} \complement, ^c, '),
--        Woerter (and or minus xor not, und oder ohne nicht) oder Zeichen (∩ ∪ ∖ △ ¬);
--        Bindung: Komplement, Schnitt, dann alle uebrigen von links nach rechts,
--        zuletzt Folgerung (\to, =>, implies; rechts zuerst) und Aequivalenz (<=>, iff)
--   S.variables(str)          Namen, die in einem Ausdruck vorkommen, alphabetisch
--   t = S.codes(ast, n)       t[c] = true/false fuer c = 0 .. 2^n-1; Bit i-1 von c
--                             gibt an, ob der Punkt in Menge i liegt
--   S.tex(ast, namen, notation, zeichen)   Ausdruck in LaTeX; notation = overline|prime|c|neg,
--                             zeichen = sets|logic|algebra
--   Anzahlen: Y = S.system(n); Y:add(t, wert, name) -> true | false, Grund
--             Y:value(t) -> Zahl | nil (unbestimmt); Y:close() nutzt "Summe 0"
--   Elemente: S.sort({{name=, items={..}}, ..}, n) -> cell[c] = {elemente}
local S = {}
local K = require("hhgym-base")
local trim, abs = K.trim, math.abs

------------------------------------------------------------------------
-- 1. Ausdruecke
------------------------------------------------------------------------
local ops = {
  ["\\cap"] = "and", ["\\land"] = "and", ["\\wedge"] = "and", ["and"] = "and", ["und"] = "and", ["∩"] = "and", ["∧"] = "and", ["&"] = "and",
  ["\\cup"] = "or", ["\\lor"] = "or", ["\\vee"] = "or", ["or"] = "or", ["oder"] = "or", ["∪"] = "or", ["∨"] = "or", ["|"] = "or",
  ["\\setminus"] = "minus", ["\\smallsetminus"] = "minus", ["\\backslash"] = "minus", ["minus"] = "minus", ["without"] = "minus",
  ["ohne"] = "minus", ["∖"] = "minus", ["-"] = "minus",
  ["\\triangle"] = "xor", ["\\bigtriangleup"] = "xor", ["\\Delta"] = "xor", ["\\oplus"] = "xor", ["xor"] = "xor", ["△"] = "xor", ["∆"] = "xor", ["Δ"] = "xor", ["⊕"] = "xor",
  ["\\overline"] = "not", ["\\bar"] = "not", ["\\complement"] = "not", ["\\neg"] = "not", ["\\lnot"] = "not",
  ["not"] = "not", ["nicht"] = "not", ["¬"] = "not", ["∁"] = "not", ["!"] = "not",
  ["\\to"] = "imp", ["\\rightarrow"] = "imp", ["\\Rightarrow"] = "imp", ["\\implies"] = "imp", ["implies"] = "imp",
  ["->"] = "imp", ["=>"] = "imp", ["→"] = "imp", ["⇒"] = "imp",
  ["\\leftrightarrow"] = "iff", ["\\Leftrightarrow"] = "iff", ["\\iff"] = "iff", ["iff"] = "iff",
  ["<->"] = "iff", ["<=>"] = "iff", ["↔"] = "iff", ["⇔"] = "iff",
  ["\\cdot"] = "and", ["·"] = "and", ["*"] = "and", ["+"] = "or",
  ["\\top"] = "all", ["true"] = "all", ["wahr"] = "all", ["1"] = "all",
  ["\\bot"] = "empty", ["false"] = "empty", ["falsch"] = "empty", ["0"] = "empty",
  ["\\emptyset"] = "empty", ["\\varnothing"] = "empty", ["empty"] = "empty", ["∅"] = "empty",
  ["all"] = "all", ["universe"] = "all", ["\\Omega"] = "all", ["Ω"] = "all",
  ["\\left"] = "", ["\\right"] = "", ["\\bigl"] = "", ["\\bigr"] = "", ["\\big"] = "", ["\\quad"] = "",
  ["\\,"] = "", ["\\;"] = "", ["\\:"] = "", ["\\!"] = "", ["\\ "] = "", ["$"] = "",
  ["("] = "(", ["{"] = "(", ["["] = "(", [")"] = ")", ["}"] = ")", ["]"] = ")",
  ["'"] = "post", ["′"] = "post", ["^c"] = "post", ["^C"] = "post", ["^{c}"] = "post", ["^{C}"] = "post",
  ["^\\complement"] = "post", ["^{\\complement}"] = "post",
}
local opnames = {}
for k in pairs(ops) do opnames[#opnames + 1] = k end
table.sort(opnames, function(a, b) if #a ~= #b then return #a > #b end return a < b end)

-- steht s an Stelle i? Woerter und Makronamen nicht mitten im Wort
local function at(str, i, s)
  if str:sub(i, i + #s - 1) ~= s then return false end
  if s:match("%w$") and str:sub(i + #s, i + #s):match(s:match("^\\") and "%a" or "[%w_]") then return false end
  return true
end

local function tokens(str, names)
  local order = {}
  for i, n in ipairs(names) do order[#order + 1] = { n = n, i = i } end
  table.sort(order, function(a, b) return #a.n > #b.n end)
  local T, i = {}, 1
  while i <= #str do
    local hit
    if str:sub(i, i):match("%s") or str:sub(i, i) == "~" then i = i + 1
    else
      for _, o in ipairs(order) do
        if at(str, i, o.n) then T[#T + 1] = { "set", o.i }; i = i + #o.n; hit = true break end
      end
      if not hit then
        for _, o in ipairs(opnames) do
          if at(str, i, o) then
            if ops[o] ~= "" then T[#T + 1] = { ops[o] } end
            i = i + #o; hit = true break
          end
        end
      end
      if not hit then
        local rest = str:sub(i)
        return nil, "'" .. (rest:match("^\\%a+") or rest:match("^[%w_]+") or rest:match("^[%z\1-\127\194-\244][\128-\191]*") or rest) .. "' unbekannt"
      end
    end
  end
  return T
end

function S.variables(str)
  local L, seen, i = {}, {}, 1
  while i <= #str do
    local hit
    for _, o in ipairs(opnames) do if at(str, i, o) then i = i + #o; hit = true break end end
    if not hit then
      local w = str:match("^%a_{%w+}", i) or str:match("^%a_%w", i) or str:match("^%a%w*", i) or str:match("^\\%a+", i)
      if w then
        if not seen[w] and w:sub(1, 1) ~= "\\" then seen[w] = true; L[#L + 1] = w end
        i = i + #w
      else i = i + 1 end
    end
  end
  table.sort(L)
  return L
end

function S.parse(str, names)
  local T, err = tokens(str, names)
  if not T then return nil, err end
  local p, hint = 1, nil
  local expr
  local function atom()
    local t = T[p]
    if not t then error("Ausdruck endet zu frueh", 0) end
    p = p + 1
    local a
    if t[1] == "set" then a = { op = "set", i = t[2] }
    elseif t[1] == "all" or t[1] == "empty" then a = { op = t[1] }
    elseif t[1] == "not" then return { op = "not", atom() }
    elseif t[1] == "(" then
      a = expr()
      if not T[p] or T[p][1] ~= ")" then error("Klammer nicht geschlossen", 0) end
      p = p + 1
      if a.op ~= "set" then a.paren = true end
    else error("Menge oder Klammer erwartet", 0) end
    while T[p] and T[p][1] == "post" do p = p + 1; a = { op = "not", a } end
    return a
  end
  local function meet()
    local a = atom()
    while T[p] and T[p][1] == "and" do p = p + 1; a = { op = "and", a, atom() } end
    return a
  end
  local function join()
    local a, first = meet(), nil
    while T[p] and (T[p][1] == "or" or T[p][1] == "minus" or T[p][1] == "xor") do
      local o = T[p][1]
      if first and first ~= o then hint = true end
      first = first or o
      p = p + 1
      a = { op = o, a, meet() }
    end
    return a
  end
  local function imply()
    local a = join()
    if T[p] and T[p][1] == "imp" then p = p + 1; return { op = "imp", a, imply() } end
    return a
  end
  function expr()
    local a = imply()
    while T[p] and T[p][1] == "iff" do p = p + 1; a = { op = "iff", a, imply() } end
    return a
  end
  local ok, r = pcall(expr)
  if not ok then return nil, r end
  if p <= #T then return nil, T[p][1] == ")" and "Klammer zu viel" or "Verknuepfung fehlt" end
  return r, nil, hint
end

local function holds(a, c)
  local o = a.op
  if o == "set" then return (c >> (a.i - 1)) & 1 == 1
  elseif o == "all" then return true
  elseif o == "empty" then return false
  elseif o == "not" then return not holds(a[1], c) end
  local x, y = holds(a[1], c), holds(a[2], c)
  if o == "and" then return x and y elseif o == "or" then return x or y
  elseif o == "minus" then return x and not y
  elseif o == "imp" then return not x or y elseif o == "iff" then return x == y
  else return x ~= y end
end
S.holds = holds
function S.codes(ast, n)
  local t = {}
  for c = 0, (1 << n) - 1 do t[c] = holds(ast, c) end
  return t
end

local symbols = {
  sets = { ["and"] = "\\cap ", ["or"] = "\\cup ", minus = "\\setminus ", xor = "\\mathbin{\\triangle}" },
  logic = { ["and"] = "\\land ", ["or"] = "\\lor ", xor = "\\oplus " },
  algebra = { ["and"] = "\\,", ["or"] = "+", xor = "\\oplus " },
}
for _, s in pairs(symbols) do s.imp, s.iff = "\\rightarrow ", "\\leftrightarrow " end
function S.tex(a, names, notation, zeichen)
  notation = notation or "overline"
  local sym = symbols[zeichen] or symbols.sets
  local function w(x, up)
    local o = x.op
    if o == "minus" and not sym.minus then return w({ op = "and", x[1], { op = "not", x[2] } }) end
    if o == "set" then return names[x.i]
    elseif o == "all" then return sym.minus and (names.all or "\\Omega") or "1"
    elseif o == "empty" then return sym.minus and "\\emptyset" or "0"
    elseif o == "not" then
      if notation == "overline" then return "\\overline{" .. w(x[1]) .. "}" end
      local simple = x[1].op == "set" or x[1].op == "all" or x[1].op == "empty"
      local s = simple and w(x[1]) or "(" .. w(x[1]) .. ")"
      if notation == "prime" then return "{" .. s .. "}'" elseif notation == "c" then return "{" .. s .. "}^{\\mathsf c}" end
      return "\\neg " .. s
    end
    -- links dieselbe Verknuepfung ohne Klammern; sonst Klammern, wo es verschiedene sind
    local function side(y)
      local s = w(y)
      if zeichen == "algebra" and y.op == "and" and o ~= "and" then return s end
      if y[2] and (y.op ~= o or o == "imp" or o == "minus") then return "(" .. s .. ")" end
      return s
    end
    return side(x[1]) .. sym[o] .. side(x[2])
  end
  return w(a)
end

------------------------------------------------------------------------
-- 2. Anzahlen: lineares Gleichungssystem fuer die 2^n Grundbereiche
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
-- 3. Elemente einsortieren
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
