-- hhgym-logic.lua -- Rechenkern von hhgym-logic (Aussagenlogik)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Ausdruecke: hhgym-cas-expr.lua; Vereinfachen und Normalformen: hhgym-cas-logic.lua.
-- Die Funktionen bekommen eine Tabelle q: opts (Optionen als Text), prefix (Anfang der
-- Makros und Stile in der Ausgabe, logic oder sets), symbols, notation, setnotation,
-- implicit, solutions und die Ausdruecke. Sie geben LaTeX-Text zurueck.
-- M.run zeichnet (Bibliotheken) und schreibt eine Ergebnisdatei.
local M = {}
local K = require("hhgym-base")
local S = require("hhgym-cas-expr")
local L = require("hhgym-cas-logic")
local D = require("hhgym-base-draw")
local W = require("hhgym-logic-calc-laws")
local warn = K.warner("hhgym-logic")
M.warn = warn

local maxvars = 8            -- Wahrheitstabelle
local maxsimple = 6          -- Vereinfachen

------------------------------------------------------------------------
-- 1. Eingabe (auch fuer die Bibliotheken und hhgym-sets)
------------------------------------------------------------------------
function M.list(v)
  local T = {}
  if type(v) == "string" then
    for _, e in ipairs(K.splittop(v)) do e = K.stripbraces(e); if e ~= "" then T[#T + 1] = e end end
  end
  return T
end
local list = M.list
-- alle Optionen der Textbefehle; unbekannte meldet options() nur bei strict
local known = D.set("variables;names;steps;values;first;blank;solution;form;dont care;labels;numbers;zeros;groups;size;"
  .. "notation;symbols;colored;show;layout;implicit;index;simplified;rules;table;tblr;part;highlight;highlight columns;"
  .. "blocks;columns;gap;canonical;laws;gates;basis;negation;outputs;signals;subterms;fan in;clauses;"
  .. "domain;rows;column label;row label;caption;description;fill;relations;variant;diagonal;lines;order;domains;layers;layer label;block label;wrap;gaps;seed;max;upto;sentences;type;"
  .. "start;variable;condition;recursion;value;parts;count;fallen;missing;distance;thickness;height;arrows;push")
function M.options(q, strict)
  local m, rest = D.split(q.opts or "", known)
  if strict and rest ~= "" and not q.quiet then warn("unbekannte Option: " .. rest) end
  if m.implicit == nil then m.implicit = q.implicit end
  m.implicit = K.bool(m.implicit, false)
  return m, rest
end

-- Variablen: angegeben oder aus den Ausdruecken; m(0,2,5) nennt Zeilennummern
local function numbers(e) return e:match("^%s*([mM])%s*%(([%d,%s]*)%)%s*$") end
function M.variables(m, exprs)
  local names = list(m.variables)
  if #names == 0 then
    local plain, top = {}, -1
    for _, e in ipairs(exprs) do
      local _, l = numbers(e)
      if l then for d in l:gmatch("%d+") do top = math.max(top, tonumber(d)) end
      else plain[#plain + 1] = e end
    end
    names = S.variables(table.concat(plain, " , "), m.implicit)
    if #plain < #exprs and #names < 26 then
      local n = math.max(2, #names)
      while top >= 1 << n do n = n + 1 end
      local used = {}
      for _, s in ipairs(names) do used[s] = true end
      for i = 65, 90 do
        if #names >= n then break end
        if not used[string.char(i)] then names[#names + 1] = string.char(i) end
      end
      table.sort(names)
    end
  end
  return names
end
function M.shown(m, names)
  local T = list(m.names)
  for i, s in ipairs(names) do
    T[i] = T[i] and (T[i]:match("^%$(.*)%$$") or "\\text{" .. T[i] .. "}")
      or (s:match("^%a$") or s:match("^%a_")) and s or "\\text{" .. s .. "}"
  end
  return T
end
-- Tabelle t[code] und Term; nil nach einer Meldung
function M.read(e, names, implicit)
  local kind, l = numbers(e)
  local n = #names
  if kind then
    local t = {}
    for c = 0, (1 << n) - 1 do t[c] = kind == "M" end
    for d in l:gmatch("%d+") do
      d = tonumber(d)
      if d < 1 << n then t[L.code(d, n)] = kind == "m" else warn(e .. ": " .. d .. " ist zu gross fuer " .. n .. " Variablen") end
    end
    return t
  end
  local a, err, hint = S.parse(e, names, implicit)
  if not a then warn("Ausdruck '" .. e .. "': " .. err) return end
  if hint then warn("Ausdruck '" .. e .. "' mischt Verknuepfungen ohne Klammern; gelesen als " .. S.tex(a, names, "neg", "logic")) end
  return S.codes(a, n), a
end
local read = M.read
-- beliebige Werte: Ausdruck oder Zeilennummern
function M.free(m, names)
  local v = m["dont care"]
  if type(v) ~= "string" then return {} end
  if v:match("^[%d,%s]+$") then v = "m(" .. v .. ")" end
  return read(v, names, m.implicit) or {}
end
function M.negated(t, f)
  local r = {}
  for c in pairs(t) do r[c] = not t[c] and not f[c] end
  return r
end
-- eigene Bloecke: blocks={A \land B, m(0,2)}; bei cnf Oder-Terme oder Zeilennummern
local function chosen(m, z, f, names, cnf)
  local n, P = #names, {}
  local seen = {}
  for _, e in ipairs(list(m.blocks)) do
    local t = read(e, names, m.implicit)
    if t then
      if cnf and not numbers(e) then for c = 0, (1 << n) - 1 do t[c] = not t[c] end end
      local p, exact = L.hull(t, n)
      if not exact then
        warn("blocks: '" .. e .. "' ist kein Block aus 1, 2, 4, 8, .. Nachbarfeldern")
      else
        P[#P + 1] = p
        for c = 0, (1 << n) - 1 do
          if t[c] then
            seen[c] = true
            if not z[c] and not f[c] then
              warn("blocks: '" .. e .. "' enthaelt eine " .. (cnf and "Eins" or "Null") .. " (Zeile " .. L.index(c, n) .. ")") break
            end
          end
        end
      end
    end
  end
  local open = {}
  for i = 0, (1 << n) - 1 do local c = L.code(i, n); if z[c] and not f[c] and not seen[c] then open[#open + 1] = i end end
  if #open > 0 then warn("blocks: nicht erfasst sind die Zeilen " .. table.concat(open, ", ")) end
  return P
end
-- Bloecke der kuerzesten Form oder die eigenen; zweites Ergebnis: cnf?
function M.blocks(m, t, f, names)
  local cnf = m.form == "cnf"
  local z = cnf and M.negated(t, f) or t
  if type(m.blocks) == "string" then return chosen(m, z, f, names, cnf), cnf end
  local P, sure = L.minimize(z, f, #names)
  if not sure then warn("Vereinfachen: Suche abgebrochen, vielleicht gibt es eine kuerzere Form") end
  return P, cnf
end
-- Zeichen: auto richtet sich nach der Eingabe (\cap, \cup, \setminus: Mengen; implicit: algebra);
-- symbols={and=.., or=.., base=..} aendert einzelne
function M.look(m, q, expr)
  local sym, own = m.symbols or q.symbols, nil
  if type(sym) == "string" and sym:find("=", 1, true) then
    own = {}
    local class = { ["not"] = "\\mathord", ["and"] = "\\mathbin", ["or"] = "\\mathbin", xor = "\\mathbin",
      nand = "\\mathbin", nor = "\\mathbin", imp = "\\mathrel", rep = "\\mathrel", iff = "\\mathrel", xnor = "\\mathrel", base = "" }
    for k, v in pairs(K.parse(sym).map) do
      if not class[k] then warn("symbols: '" .. k .. "' unbekannt; moeglich: and, or, not, xor, nand, nor, xnor, imp, rep, iff, base")
      elseif k == "base" then own.base = v
      else own[k] = v == true and "" or class[k] .. "{" .. v .. "}" end
    end
    sym = own.base
  end
  if sym == nil or sym == "auto" then
    sym = m.implicit and "algebra" or "logic"
    for _, w in ipairs({ "\\cap", "\\cup", "\\setminus", "\\triangle", "∩", "∪", "∖", "△" }) do
      if expr:find(w, 1, true) then sym = "sets" end
    end
  end
  if not S.symbols[sym] then
    warn("symbols=" .. tostring(sym) .. " unbekannt; moeglich: auto, logic, sets, algebra")
    sym = "logic"
  end
  local nota = m.notation or q.notation or (sym == "logic" and "neg" or sym == "algebra" and "overline" or q.setnotation or "overline")
  if own then own.base = sym end
  return nota, own or sym
end
-- ausgeblendet? (Arbeitsblatt oder Loesung)
function M.hidden(m, q) return K.bool(m.blank, false) or (K.bool(m.solution, false) and not q.solutions) end

-- Schrittweise zeigen: upto = Zahl der gezeigten Schritte (auch aus der Bibliothek animation).
-- Ergebnis: Zahl (unendlich ohne upto) und Text, der die Zahl aller Schritte meldet
function M.upto(m, q, total)
  local k = m.upto or q.upto
  if k == nil then return math.huge, "" end
  k = tonumber(k)
  if not k then warn("upto: eine Zahl ab 0") return math.huge, "" end
  return math.floor(k + 0.5), "\\logicsteps{" .. total .. "}"
end

------------------------------------------------------------------------
-- 2. Wahrheitstabelle
------------------------------------------------------------------------
-- $..$ entfernen, einzelne Woerter aufrecht
local function upright(s)
  s = s:match("^%$(.*)%$$") or s
  return s:match("^%a+$") and "\\mathrm{" .. s .. "}" or s
end
local function truth(m)
  local v = list(m.values)
  return { [false] = upright(v[1] or "0"), [true] = upright(v[2] or "1") }
end

-- Kopf und Zeilen als Mathematik ohne $; nil nach einer Meldung
local function build(q, m)
  local exprs = list(q.expr)
  local names = M.variables(m, exprs)
  local n = #names
  if n > maxvars then warn("Wahrheitstabelle: " .. n .. " Variablen sind zu viele (hoechstens " .. maxvars .. ")") return end
  local tex = M.shown(m, names)
  local nota, sym = M.look(m, q, q.expr)
  local val, f = truth(m), M.free(m, names)
  local B = { head = {}, rows = {}, groups = {}, codes = {} }
  local head, cols = B.head, {}
  if K.bool(m.index, false) then
    local h = type(m.index) == "string" and m.index ~= "true" and m.index or "$i$"
    head[1] = h:match("^%$(.*)%$$") or "\\text{" .. h .. "}"
    B.groups[1] = 1
  end
  for i = 1, n do head[#head + 1] = tex[i] end
  if n > 0 then B.groups[#B.groups + 1] = n end
  local results = {}
  for _, e in ipairs(exprs) do
    local t, a = read(e, names, m.implicit)
    if not t then return end
    results[#results + 1] = t
    local steps = a and K.bool(m.steps, false) and L.steps(a) or { a or false }
    for i, s in ipairs(steps) do
      cols[#cols + 1] = { t = s and S.codes(s, n) or t, last = i == #steps }
      head[#head + 1] = s and S.tex(s, tex, nota, sym) or "f"
    end
    B.groups[#B.groups + 1] = #steps
    if K.bool(m.simplified, false) then
      if n > maxsimple then warn("simplified: hoechstens " .. maxsimple .. " Variablen")
      else
        local P, cnf = M.blocks(m, t, f, names)
        cols[#cols + 1] = { t = t, last = true }
        head[#head + 1] = S.tex((cnf and L.cnf or L.dnf)(P, n), tex, nota, sym)
        B.groups[#B.groups] = #steps + 1
      end
    end
  end
  local hide, p = M.hidden(m, q), "\\" .. q.prefix
  local top = m.first == "1"
  local upto
  upto, B.steps = M.upto(m, q, #cols)
  for k = 0, (1 << n) - 1 do
    local i = top and (1 << n) - 1 - k or k
    local c = L.code(i, n)
    local row = {}
    if K.bool(m.index, false) then row[1] = tostring(i) end
    for j = 1, n do row[#row + 1] = p .. "truth{" .. val[(c >> (j - 1)) & 1 == 1] .. "}" end
    for j, s in ipairs(cols) do
      local x = s.last and f[c] and "-" or val[s.t[c]]
      row[#row + 1] = (hide or j > upto) and "\\phantom{" .. x .. "}" or p .. (s.last and "result{" or "truth{") .. x .. "}"
    end
    B.rows[k + 1], B.codes[k + 1] = row, c
  end
  -- Lueckentabelle: gaps = Anzahl freier Eintraege, mit Loesungen farbig
  if m.gaps ~= nil and m.gaps ~= "false" then
    local C, w = {}, #B.rows[1]
    local from = K.bool(m.index, false) and 2 or 1
    for i = 1, #B.rows do for j = from, w do C[#C + 1] = { i, j } end end
    local rnd = require("hhgym-logic-calc-predicates").random(tonumber(m.seed) or 1)
    for i = #C, 2, -1 do local j = rnd(i); C[i], C[j] = C[j], C[i] end
    for i = 1, math.min(#C, tonumber(m.gaps) or #C // 3) do
      local r, j = B.rows[C[i][1]], C[i][2]
      r[j] = (q.solutions and "\\logicgapvalue{" or "\\phantom{") .. r[j] .. "}"
    end
  end
  -- hervorgehobene Zeilen und Spalten
  B.mark, B.markcol = {}, {}
  local h = not hide and m.highlight
  if type(h) == "string" and h ~= "false" then
    local t
    if h == "differences" then
      t = {}
      for c = 0, (1 << n) - 1 do
        for i = 2, #results do if results[i][c] ~= results[1][c] then t[c] = true end end
      end
    else
      if h:match("^[%d,%s]+$") then h = "m(" .. h .. ")" end
      t = read(h, names, m.implicit) or {}
    end
    for k, c in ipairs(B.codes) do if t[c] then B.mark[k] = true end end
  end
  if not hide then
    for d in tostring(m["highlight columns"] or ""):gmatch("%d+") do
      d = tonumber(d)
      if head[d] then B.markcol[d] = true else warn("highlight columns: Spalte " .. d .. " gibt es nicht") end
    end
  end
  return B
end

local function spec(B, bars)
  local G = {}
  for i, k in ipairs(B.groups) do G[i] = ("c"):rep(k) end
  return table.concat(G, bars and "|" or "")
end
local function dollars(row)
  local T = {}
  for i, x in ipairs(row) do T[i] = "$" .. x .. "$" end
  return T
end
local function join(row) return table.concat(row, " & ") end

function M.table(q)
  local m = M.options(q, true)
  local B = build(q, m)
  if not B then return "\\text{??}" end
  local kind = m.table or "array"
  local rules = m.rules or "lines"
  if kind ~= "array" and kind ~= "tabular" and kind ~= "longtable" and kind ~= "tblr" and kind ~= "longtblr" then
    warn("table=" .. kind .. " unbekannt; moeglich: array, tabular, longtable, tblr, longtblr"); kind = "array"
  end
  if rules ~= "lines" and rules ~= "booktabs" and rules ~= "none" then
    warn("rules=" .. rules .. " unbekannt; moeglich: lines, booktabs, none"); rules = "lines"
  end
  local need = { longtable = "longtable", tblr = "tabularray", longtblr = "tabularray" }
  if need[kind] and not q[need[kind]] then
    warn("table=" .. kind .. " braucht \\usepackage{" .. need[kind] .. "}"); kind = "array"
  end
  local isblr = kind == "tblr" or kind == "longtblr"
  if rules == "booktabs" and not isblr and not q.booktabs then
    warn("rules=booktabs braucht \\usepackage{booktabs}"); rules = "lines"
  end
  local ismath = kind == "array"
  local cells = ismath and function(r) return r end or dollars
  local head, rows = cells(B.head), {}
  for i, r in ipairs(B.rows) do rows[i] = cells(r) end
  -- Marken fuer \logicdrawmark
  local after = B.steps
  if next(B.mark) or next(B.markcol) then
    head = { table.unpack(head) }
    local ends = { [1] = "l", [#head] = "r" }
    for i = 1, #head do
      local s = head[i]
      if ends[i] == "l" or B.markcol[i] then s = "\\logicmark{l" .. i .. "}" .. s end
      if i == #head or B.markcol[i] then s = s .. "\\logicmark{r" .. i .. "}" end
      head[i] = s
    end
    for i, r in ipairs(rows) do
      if B.mark[i] or i == #rows then
        r[1] = "\\logicmark{z" .. i .. "}" .. r[1]
      end
      if B.mark[i] then after = after .. "\\logicdrawmark{row}{l1}{r" .. #head .. "}{z" .. i .. "}{z" .. i .. "}" end
    end
    for i = 1, #head do
      if B.markcol[i] then after = after .. "\\logicdrawmark{column}{l" .. i .. "}{r" .. i .. "}{l" .. i .. "}{z" .. #rows .. "}" end
    end
    after = B.steps .. "\\logicmarks{" .. after:sub(#B.steps + 1) .. "}"
  end
  local body = {}
  for i, r in ipairs(rows) do body[i] = join(r) end
  if isblr then
    local o = "colspec={" .. spec(B, rules == "lines") .. "}"
    if rules == "lines" then o = o .. ",hline{2}={solid}"
    elseif rules == "booktabs" then o = o .. ",hline{1,Z}={0.08em},hline{2}={0.05em}" end
    if kind == "longtblr" then o = o .. ",rowhead=1" end
    if type(m.tblr) == "string" and m.tblr ~= "" then o = o .. "," .. m.tblr end
    return "\\begin{" .. kind .. "}" .. (kind == "longtblr" and "[entry=none,label=none]" or "") .. "{" .. o .. "}"
      .. join(head) .. " \\\\ " .. table.concat(body, " \\\\ ") .. "\\end{" .. kind .. "}" .. after
  end
  local R = { "\\begin{" .. kind .. "}{" .. spec(B, rules == "lines") .. "} " }
  local mid = rules == "lines" and "\\hline " or rules == "booktabs" and "\\midrule " or ""
  if rules == "booktabs" then R[1] = R[1] .. "\\toprule " end
  R[#R + 1] = join(head) .. " \\\\ " .. mid
  if kind == "longtable" then R[#R + 1] = "\\endhead " end
  R[#R + 1] = table.concat(body, " \\\\ ")
  if rules == "booktabs" then R[#R + 1] = " \\\\ \\bottomrule" end
  R[#R + 1] = "\\end{" .. kind .. "}"
  local s = table.concat(R)
  return (ismath and "\\ensuremath{" .. s .. "}" or s) .. after
end

-- nur Zeilen, Eintraege in $..$: part = all | head | body
function M.rows(q)
  local m = M.options(q, true)
  local B = build(q, m)
  if not B then return "\\text{??}\\\\" end
  local R, part = {}, m.part or "all"
  if part ~= "body" then R[1] = join(dollars(B.head)) .. " \\\\ " end
  if part ~= "head" then for _, r in ipairs(B.rows) do R[#R + 1] = join(dollars(r)) .. " \\\\ " end end
  return table.concat(R)
end

------------------------------------------------------------------------
-- 3. Terme
------------------------------------------------------------------------
-- Umwandlung in eine Normalform: mit steps alle Schritte als array, sonst nur das Ergebnis
function M.convert(q, m, a, names, tex, nota, sym)
  local steps, err = W.normalform(a, #names, m.form == "cnf", K.bool(m.canonical, true))
  if not steps then warn("Normalform zu '" .. q.expr .. "': " .. err) return "\\text{??}" end
  local first = S.tex(a, tex, nota, sym)
  if not K.bool(m.steps, false) then return #steps > 0 and S.tex(steps[#steps].ast, tex, nota, sym) or first end
  return M.chain(q, m, first, steps, tex, nota, sym)
end
-- Umformungen untereinander; steps = { {ast= | tex=, law=, text=, wrong=}, .. }
function M.chain(q, m, first, steps, tex, nota, sym)
  local T, count = { first }, 0
  local laws = K.bool(m.laws, true)
  local hide = M.hidden(m, q)
  local sign = (type(sym) == "table" and sym.base or sym) == "logic" and "equiv" or "equal"
  local last = first
  local upto = M.upto(m, q, 0)
  for _, s in ipairs(steps) do
    local x = s.tex or S.tex(s.ast, tex, nota, sym)
    if x ~= last or s.text then   -- was gleich aussieht, ist kein Schritt (etwa NAND ohne eigenes Zeichen)
      last = x
      local law = s.text or s.law and (W.names[q.language] or W.names.en)[s.law] or ""
      law = laws and " & " .. (law ~= "" and "\\logiclaw{" .. law .. "}" or "") or ""
      count = count + 1
      if hide or count > upto then x, law = "\\phantom{" .. x .. "}", law ~= "" and " &" or ""
      elseif s.wrong then x = "\\logicwrong{" .. x .. "}" end
      T[#T + 1] = (count > upto and "\\phantom{\\logic" .. sign .. "}" or "\\logic" .. (s.wrong and not hide and "not" or "") .. sign) .. " & " .. x .. law
    end
  end
  return select(2, M.upto(m, q, count)) .. "\\begin{array}{@{}r@{\\;}l" .. (laws and "@{\\qquad}l" or "") .. "@{}} & " .. table.concat(T, " \\\\[\\logicstepsep] ") .. "\\end{array}"
end

-- what = simple | canonical | plain
function M.formula(q)
  local m = M.options(q, true)
  local names = M.variables(m, { q.expr })
  local n = #names
  if n > maxsimple and q.what ~= "plain" then warn("Vereinfachen: hoechstens " .. maxsimple .. " Variablen") return "\\text{??}" end
  local t, a = read(q.expr, names, m.implicit)
  if not t then return "\\text{??}" end
  local tex = M.shown(m, names)
  local nota, sym = M.look(m, q, q.expr)
  if q.what == "plain" then return a and S.tex(a, tex, nota, sym) or "f" end
  if q.what == "canonical" and (K.bool(m.steps, false) or not K.bool(m.canonical, true)) then
    if not a then warn("steps und canonical=false brauchen einen Ausdruck, keine Zeilennummern") return "\\text{??}" end
    if m["dont care"] then warn("dont care gilt nicht fuer steps und canonical=false") end
    return M.convert(q, m, a, names, tex, nota, sym)
  end
  local f = M.free(m, names)
  local P, cnf
  if q.what == "simple" and K.bool(m.steps, false) then
    if not a then warn("steps braucht einen Ausdruck, keine Zeilennummern") return "\\text{??}" end
    if m["dont care"] or m.blocks then warn("dont care und blocks gelten nicht fuer steps") end
    cnf = m.form == "cnf"
    P = L.minimize(cnf and M.negated(t, {}) or t, {}, n)
    local steps, err = W.simplify(a, n, cnf, P)
    if not steps then warn("Vereinfachen von '" .. q.expr .. "': " .. err) return "\\text{??}" end
    return M.chain(q, m, S.tex(a, tex, nota, sym), steps, tex, nota, sym)
  end
  if q.what == "simple" then P, cnf = M.blocks(m, t, f, names)
  else cnf = m.form == "cnf"; P = L.canonical(cnf and M.negated(t, f) or t, n) end
  if K.bool(m.colored, false) and #P > 1 then
    local T = {}
    local base = type(sym) == "table" and sym.base or sym
    for i, p in ipairs(P) do
      local s = S.tex(cnf and L.cnf({ p }, n) or L.dnf({ p }, n), tex, nota, sym)
      local w = 0
      for b = 0, n - 1 do w = w + ((p.mask >> b) & 1) end
      T[i] = "\\" .. q.prefix .. "term{" .. (i - 1) % 7 + 1 .. "}{" .. (w > 1 and (cnf or base ~= "algebra") and "(" .. s .. ")" or s) .. "}"
    end
    local signs = type(sym) == "table" and sym or S.symbols[sym]
    return table.concat(T, signs[cnf and "and" or "or"] or S.symbols[base][cnf and "and" or "or"])
  end
  return S.tex((cnf and L.cnf or L.dnf)(P, n), tex, nota, sym)
end

------------------------------------------------------------------------
-- 4. Pruefen
------------------------------------------------------------------------
-- erste Belegung (in der Reihenfolge der Tabelle), in der bad(c) gilt
local function first(m, n, bad)
  for i = 0, (1 << n) - 1 do
    local c = L.code(m.first == "1" and (1 << n) - 1 - i or i, n)
    if bad(c) then return c end
  end
end
-- left und right: gleichwertig? follows: aus der Liste left folgt right?
-- Ergebnis: Belegung c mit Widerspruch | nil; dazu Namen; false nach einem Fehler
local function compare(q, m, follows)
  local left = follows and list(q.left) or { q.left }
  local all = { q.right, table.unpack(left) }
  local names = M.variables(m, all)
  if #names > 16 then warn("hoechstens 16 Variablen") return false end
  local T = {}
  for i, e in ipairs(all) do T[i] = read(e, names, m.implicit); if not T[i] then return false end end
  return first(m, #names, function(c)
    if not follows then return T[1][c] ~= T[2][c] end
    if T[1][c] then return false end
    for i = 2, #T do if not T[i][c] then return false end end
    return true
  end), names
end
function M.same(q) return compare(q, M.options(q), false) == nil and "1" or "0" end
function M.follows(q) return compare(q, M.options(q), true) == nil and "1" or "0" end
function M.counterexample(q)
  local m = M.options(q, true)
  local c, names = compare(q, m, q.follows)
  if c == false then return "\\text{??}" end
  if not c then return "\\logicnone" end
  local tex, val, R = M.shown(m, names), truth(m), {}
  for i = 1, #names do R[i] = tex[i] .. "=" .. val[(c >> (i - 1)) & 1 == 1] end
  return "\\ensuremath{" .. table.concat(R, ",\\;") .. "}"
end
-- 2 = immer wahr, 0 = nie wahr, 1 = sonst, -1 = Fehler
function M.class(q)
  local m = M.options(q)
  local names = M.variables(m, { q.expr })
  local t = #names <= 16 and read(q.expr, names, m.implicit)
  if not t then return "-1" end
  local yes, no
  for c = 0, (1 << #names) - 1 do if t[c] then yes = true else no = true end end
  return not no and "2" or not yes and "0" or "1"
end
-- Wert bei einer Belegung "A=1, B=0"
function M.value(q)
  local m = M.options(q, true)
  local names = M.variables(m, { q.expr })
  local t = read(q.expr, names, m.implicit)
  if not t then return "\\text{??}" end
  local given, c = K.parse(q.left).map, 0
  local yes = { ["1"] = true, w = true, t = true, wahr = true, ["true"] = true }
  for i, s in ipairs(names) do
    local v = given[s]
    if v == nil then warn("Wert von " .. s .. " fehlt") return "\\text{??}" end
    if v == true or yes[v:lower()] then c = c | 1 << (i - 1) end
  end
  return q.raw and (t[c] and "1" or "0") or "\\ensuremath{" .. truth(m)[t[c]] .. "}"
end

------------------------------------------------------------------------
-- 5. Bilder der Bibliotheken: hhgym-logic-<cmd>.lua liefert function(q, out)
------------------------------------------------------------------------
function M.run(q)
  D.movable(q, warn)
  local out = D.output("logic")
  local ok, err = xpcall(function() require("hhgym-logic-" .. q.cmd)(q, out, M) end, debug.traceback)
  if not ok then warn("interner Fehler bei " .. q.cmd .. ": " .. tostring(err)); out = D.output("logic") end
  out:write(q)
end

return M
