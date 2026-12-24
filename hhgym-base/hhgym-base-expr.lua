-- hhgym-base-expr.lua -- Ausdruecke fuer Mengen und Aussagen lesen, auswerten, setzen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local S = require('hhgym-base-expr')
--   ast, fehler, hinweis = S.parse("(A \\cap B) \\setminus C", {"A","B","C"}, implizit)
--        LaTeX (\cap \cup \setminus \triangle \overline{..} \complement, ^c, '),
--        Woerter (and or minus xor nand nor xnor not, und oder ohne nicht) oder Zeichen
--        (∩ ∪ ∖ △ ¬); Bindung: Komplement, Schnitt (auch nand), dann alle uebrigen von
--        links nach rechts, dann Folgerung (\to, =>, implies; rechts zuerst; <-), zuletzt
--        Aequivalenz (<=>, iff, =). implizit = true: AB heisst A und B
--   S.variables(str, implizit)   Namen, die in einem Ausdruck vorkommen, alphabetisch
--   t = S.codes(ast, n)       t[c] = true/false fuer c = 0 .. 2^n-1; Bit i-1 von c
--                             gibt an, ob der Punkt in Menge i liegt
--   S.tex(ast, namen, notation, zeichen)   Ausdruck in LaTeX; notation = overline|prime|c|neg,
--                             zeichen = sets|logic|algebra oder Tabelle
local S = {}

local ops = {
  ["\\cap"] = "and", ["\\land"] = "and", ["\\wedge"] = "and", ["and"] = "and", ["und"] = "and", ["∩"] = "and", ["∧"] = "and", ["&"] = "and", ["&&"] = "and", ["/\\"] = "and",
  ["\\cup"] = "or", ["\\lor"] = "or", ["\\vee"] = "or", ["or"] = "or", ["oder"] = "or", ["∪"] = "or", ["∨"] = "or", ["|"] = "or", ["||"] = "or", ["\\/"] = "or",
  ["\\setminus"] = "minus", ["\\smallsetminus"] = "minus", ["\\backslash"] = "minus", ["minus"] = "minus", ["without"] = "minus",
  ["ohne"] = "minus", ["∖"] = "minus", ["-"] = "minus",
  ["\\triangle"] = "xor", ["\\bigtriangleup"] = "xor", ["\\Delta"] = "xor", ["\\oplus"] = "xor", ["xor"] = "xor", ["△"] = "xor", ["∆"] = "xor", ["Δ"] = "xor", ["⊕"] = "xor",
  ["\\uparrow"] = "nand", ["\\barwedge"] = "nand", ["\\nand"] = "nand", ["nand"] = "nand", ["↑"] = "nand", ["⊼"] = "nand",
  ["\\downarrow"] = "nor", ["\\nor"] = "nor", ["nor"] = "nor", ["↓"] = "nor", ["⊽"] = "nor",
  ["\\odot"] = "xnor", ["\\xnor"] = "xnor", ["xnor"] = "xnor", ["⊙"] = "xnor",
  ["\\veebar"] = "xor", ["⊻"] = "xor",
  ["\\overline"] = "not", ["\\bar"] = "not", ["\\complement"] = "not", ["\\neg"] = "not", ["\\lnot"] = "not",
  ["not"] = "not", ["nicht"] = "not", ["¬"] = "not", ["∁"] = "not", ["!"] = "not", ["~"] = "tilde",
  ["\\to"] = "imp", ["\\rightarrow"] = "imp", ["\\Rightarrow"] = "imp", ["\\implies"] = "imp", ["implies"] = "imp",
  ["->"] = "imp", ["=>"] = "imp", ["→"] = "imp", ["⇒"] = "imp",
  ["\\leftarrow"] = "rep", ["\\Leftarrow"] = "rep", ["<-"] = "rep", ["<="] = "rep", ["←"] = "rep", ["⇐"] = "rep",
  ["\\leftrightarrow"] = "iff", ["\\Leftrightarrow"] = "iff", ["\\iff"] = "iff", ["iff"] = "iff",
  ["<->"] = "iff", ["<=>"] = "iff", ["↔"] = "iff", ["⇔"] = "iff", ["\\equiv"] = "iff", ["≡"] = "iff", ["="] = "iff", ["=="] = "iff",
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

local function tokens(str, names, implicit)
  local order = {}
  for i, n in ipairs(names) do order[#order + 1] = { n = n, i = i } end
  table.sort(order, function(a, b) return #a.n > #b.n end)
  str = str:gsub("\\nobreakspace%s*{}", "~")
  local T, i = {}, 1
  while i <= #str do
    local hit
    if str:sub(i, i):match("%s") then i = i + 1
    else
      local function name()
        for _, o in ipairs(order) do
          if implicit and str:sub(i, i + #o.n - 1) == o.n or at(str, i, o.n) then
            T[#T + 1] = { "set", o.i }; i = i + #o.n; hit = true return
          end
        end
      end
      if not implicit then name() end
      if not hit then
        for _, o in ipairs(opnames) do
          if at(str, i, o) then
            if ops[o] ~= "" then T[#T + 1] = { ops[o] } end
            i = i + #o; hit = true break
          end
        end
      end
      if not hit and implicit then name() end
      if not hit then
        local rest = str:sub(i)
        return nil, "'" .. (rest:match("^\\%a+") or rest:match("^[%w_]+") or rest:match("^[%z\1-\127\194-\244][\128-\191]*") or rest) .. "' unbekannt"
      end
    end
  end
  -- ~ verneint; steht eine ~ hinter einem Wert, sind alle als Abstand gemeint (A~\cap~B)
  local space
  for k = 2, #T do
    local o = T[k - 1][1]
    if T[k][1] == "tilde" and (o == "set" or o == "all" or o == "empty" or o == ")" or o == "post") then space = true end
  end
  local out = {}
  for _, t in ipairs(T) do
    if t[1] ~= "tilde" then out[#out + 1] = t elseif not space then out[#out + 1] = { "not" } end
  end
  return out
end

function S.variables(str, implicit)
  str = str:gsub("\\nobreakspace%s*{}", "~")
  local L, seen, i = {}, {}, 1
  while i <= #str do
    local hit
    for _, o in ipairs(opnames) do if at(str, i, o) then i = i + #o; hit = true break end end
    if not hit then
      local w = str:match("^%a_{%w+}", i) or str:match("^%a_%w", i) or str:match(implicit and "^%a" or "^%a%w*", i) or str:match("^\\%a+", i)
      if w then
        if not seen[w] and w:sub(1, 1) ~= "\\" then seen[w] = true; L[#L + 1] = w end
        i = i + #w
      else i = i + 1 end
    end
  end
  table.sort(L)
  return L
end

-- faengt mit diesem Token ein Wert an? (Und ohne Zeichen)
local starts = { set = true, all = true, empty = true, ["not"] = true, ["("] = true }
function S.parse(str, names, implicit)
  local T, err = tokens(str, names, implicit)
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
    local a, first = atom(), nil
    while T[p] and (T[p][1] == "and" or T[p][1] == "nand" or implicit and starts[T[p][1]]) do
      local o = T[p][1] == "nand" and "nand" or "and"
      if first and (first ~= o or o == "nand") then hint = true end
      first = first or o
      if not starts[T[p][1]] then p = p + 1 end
      a = { op = o, a, atom() }
    end
    return a
  end
  local joins = { ["or"] = true, minus = true, xor = true, nor = true, xnor = true }
  local function join()
    local a, first = meet(), nil
    while T[p] and joins[T[p][1]] do
      local o = T[p][1]
      if first and (first ~= o or o == "nor") then hint = true end
      first = first or o
      p = p + 1
      a = { op = o, a, meet() }
    end
    return a
  end
  local function imply()
    local a = join()
    if T[p] and T[p][1] == "imp" then p = p + 1; return { op = "imp", a, imply() } end
    while T[p] and T[p][1] == "rep" do p = p + 1; a = { op = "rep", a, join() } end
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
  elseif o == "imp" then return not x or y elseif o == "rep" then return x or not y
  elseif o == "iff" or o == "xnor" then return x == y
  elseif o == "nand" then return not (x and y) elseif o == "nor" then return not (x or y)
  else return x ~= y end
end
S.holds = holds
function S.codes(ast, n)
  local t = {}
  for c = 0, (1 << n) - 1 do t[c] = holds(ast, c) end
  return t
end

-- mehrfach hintereinander nur mit Klammern
local alone = { imp = true, rep = true, minus = true, nand = true, nor = true }
local symbols = {
  sets = { ["and"] = "\\cap ", ["or"] = "\\cup ", minus = "\\setminus ", xor = "\\mathbin{\\triangle}" },
  logic = { ["and"] = "\\land ", ["or"] = "\\lor ", xor = "\\oplus ", nand = "\\mathbin{\\uparrow}", nor = "\\mathbin{\\downarrow}" },
  algebra = { ["and"] = "\\,", ["or"] = "+", xor = "\\oplus ", xnor = "\\odot " },
}
for _, s in pairs(symbols) do
  s.imp, s.rep, s.iff = "\\rightarrow ", "\\leftarrow ", "\\leftrightarrow "
  s.xnor = s.xnor or s.iff
end
S.symbols = symbols
S.ops, S.opnames, S.at = ops, opnames, at       -- fuer hhgym-base-predicates
-- zeichen darf auch eine Tabelle sein: { base = "logic", ["and"] = "\\cdot ", ["not"] = "\\sim " };
-- tight = true: doppelte Verneinung ohne Klammern
function S.tex(a, names, notation, zeichen)
  notation = notation or "overline"
  local sym = symbols[zeichen] or symbols.sets
  if type(zeichen) == "table" then
    sym = setmetatable(zeichen, { __index = symbols[zeichen.base] or symbols.logic })
    zeichen = zeichen.base
  end
  local function w(x, up)
    local o = x.op
    if (o == "nand" or o == "nor") and not sym[o] then
      return w({ op = "not", { op = o == "nand" and "and" or "or", x[1], x[2] } })
    end
    if o == "minus" and not sym.minus then return w({ op = "and", x[1], { op = "not", x[2] } }) end
    if o == "set" then return names[x.i]
    elseif o == "all" then return sym.all or sym.minus and (names.all or "\\Omega") or "1"
    elseif o == "empty" then return sym.empty or sym.minus and "\\emptyset" or "0"
    elseif o == "not" then
      if notation == "overline" and not sym["not"] then return "\\overline{" .. w(x[1]) .. "}" end
      local simple = x[1].op == "set" or x[1].op == "all" or x[1].op == "empty" or sym.tight and x[1].op == "not"
      local s = simple and w(x[1]) or "(" .. w(x[1]) .. ")"
      if sym["not"] then return sym["not"] .. s end
      if notation == "prime" then return "{" .. s .. "}'" elseif notation == "c" then return "{" .. s .. "}^{\\mathsf c}" end
      return "\\neg " .. s
    end
    -- links dieselbe Verknuepfung ohne Klammern; sonst Klammern, wo es verschiedene sind
    local function side(y)
      local s = w(y)
      if zeichen == "algebra" and y.op == "and" and o ~= "and" then return s end
      if y[2] and (y.op ~= o or alone[o]) then return "(" .. s .. ")" end
      return s
    end
    return side(x[1]) .. sym[o] .. side(x[2])
  end
  return w(a)
end

return S
