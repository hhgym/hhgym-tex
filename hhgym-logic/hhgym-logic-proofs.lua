-- hhgym-logic-proofs.lua -- Umformungen, Resolution, natuerliches Schliessen (Bibliothek proofs)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- steps(q), resolution(q), proof(q): Mathematik ohne $
-- P.read(q) -> { left = {ast..}, right = ast | nil, .. }  "A, B \vdash C"
-- P.refute(d) -> Klauseln und kuerzeste gefundene Widerlegung (auch fuer hhgym-logic-tree.lua)
local P = {}
local K = require("hhgym-base")
local S = require("hhgym-cas-expr")
local W = require("hhgym-logic-calc-laws")
local L = require("hhgym-cas-logic")
local Q = require("hhgym-logic-calc-predicates")
local M = require("hhgym-logic")
local warn, trim = M.warn, K.trim

local word = {
  de = { premise = "Voraussetzung", negated = "Schluss verneint", from = "aus %d und %d", assume = "Annahme", copy = "Wiederholung",
    raa = "Widerspruchsbeweis", cp = "indirekter Beweis", contra = "Kontraposition", fix = "beliebig", lem = "$A \\lor \\neg A$", none = "keine neue Klausel, kein Widerspruch" },
  en = { premise = "premise", negated = "negated conclusion", from = "from %d and %d", assume = "assumption", copy = "reiteration",
    raa = "proof by contradiction", cp = "indirect proof", contra = "contraposition", fix = "arbitrary", lem = "$A \\lor \\neg A$", none = "no new clause, no contradiction" },
}
P.word = word
local function neg(x) return { op = "not", x } end

-- Zeichen eines Beweises: \bot und \top statt 0 und 1
function P.look(m, q, expr)
  local nota, sym = M.look(m, q, expr)
  if type(sym) ~= "table" then sym = { base = sym } end
  sym.tight = true
  sym.empty, sym.all = sym.empty or "\\bot", sym.all or "\\top"
  return nota, sym
end
local function parse(e, names, m)
  local a, err, hint = S.parse(e, names, m.implicit)
  if not a then warn("Ausdruck '" .. e .. "': " .. err) return end
  if hint then warn("Ausdruck '" .. e .. "' mischt Verknuepfungen ohne Klammern; gelesen als " .. S.tex(a, names, "neg", "logic")) end
  return a
end

-- "A \to B, A \vdash B"
function P.read(q)
  local m = M.options(q, true)
  local s = q.expr
  local i, j = s:find("\\vdash%f[%A]")
  if not i then i, j = s:find("⊢", 1, true) end
  if not i then i, j = s:find("|-", 1, true) end
  local E = M.list(i and s:sub(1, i - 1) or s)
  local right = i and trim(s:sub(j + 1)) or nil
  local d = { m = m, left = {}, n = #E }
  local all = { table.unpack(E) }
  if right then all[#all + 1] = right end
  local names = M.variables(m, all)
  if #names > 16 then warn("hoechstens 16 Variablen") return end
  for k, e in ipairs(E) do d.left[k] = parse(e, names, m); if not d.left[k] then return end end
  if right then d.right = parse(right, names, m); if not d.right then return end end
  if #all == 0 then warn("keine Aussage angegeben") return end
  d.names, d.tex = names, M.shown(m, names)
  d.nota, d.sym = P.look(m, q, s)
  function d.show(a) return S.tex(a, d.tex, d.nota, d.sym) end
  return d
end

------------------------------------------------------------------------
-- 1. Eigene Umformungen
------------------------------------------------------------------------
-- Zeilen "Ausdruck : Grund", getrennt durch \\
-- whole(e): e ist fuer sich eine Aussage, der Rest also ein Grund
local function lines(s, whole)
  local T, i = {}, 1
  while true do
    local a, b = s:find("\\\\", i, true)
    local l = trim(s:sub(i, (a or 0) - 1))
    if l ~= "" then
      local e, r = l:match("^(.*):(.*)$")
      if e and whole and not whole(e) then e, r = nil, nil end
      T[#T + 1] = { expr = trim(e or l), reason = r and trim(r) or nil }
    end
    if not a then return T end
    i = b + 1
  end
end
function P.steps(q)
  local m = M.options(q, true)
  local T = lines(q.expr)
  local E = {}
  for i, l in ipairs(T) do E[i] = l.expr end
  if #E == 0 then warn("logicSteps: keine Aussage angegeben") return "\\text{??}" end
  local names = M.variables(m, E)
  local n = #names
  if n > 16 then warn("hoechstens 16 Variablen") return "\\text{??}" end
  local tex = M.shown(m, names)
  local nota, sym = M.look(m, q, q.expr)
  if type(sym) ~= "table" then sym = { base = sym } end
  sym.tight = true
  local first, prev, before
  local out = {}
  for i, l in ipairs(T) do
    local a = parse(l.expr, names, m)
    if not a then return "\\text{??}" end
    local t = S.codes(a, n)
    if i == 1 then first = S.tex(a, tex, nota, sym)
    else
      local s = { ast = a, text = l.reason }
      for k = 0, (1 << n) - 1 do
        local c = L.code(k, n)
        if t[c] ~= before[c] then
          s.wrong = true
          local B = {}
          for v = 1, n do B[v] = names[v] .. "=" .. ((c >> (v - 1)) & 1) end
          warn("Schritt " .. (i - 1) .. " ('" .. l.expr .. "') ist nicht gleichwertig, etwa bei " .. table.concat(B, ", "))
          break
        end
      end
      if not s.wrong and not s.text then
        s.law = W.law(prev, a)
        s.text = not s.law and "" or nil     -- Schritt auch ohne bekanntes Gesetz zeigen
      end
      out[#out + 1] = s
    end
    prev, before = a, t
  end
  for _, s in ipairs(out) do if s.law then s.text = (W.names[q.language] or W.names.en)[s.law] end end
  return M.chain(q, m, first, out, tex, nota, sym)
end

------------------------------------------------------------------------
-- 2. Resolution
------------------------------------------------------------------------
-- Klausel { pos=, neg= } als Bitmengen
local function size(c)
  local x, k = c.pos | c.neg << 16, 0
  while x > 0 do k = k + (x & 1); x = x >> 1 end
  return k
end
local function id(c) return c.pos | c.neg << 16 end
local function within(a, b) return a.pos & b.pos == a.pos and a.neg & b.neg == a.neg end

-- strategy 1: kleine zuerst; 2: der Reihe nach; 3: vom verneinten Schluss aus, kleine zuerst
local function saturate(C, strategy)
  local done, open, seen = {}, {}, {}
  for i, c in ipairs(C) do
    open[i] = { pos = c.pos, neg = c.neg, input = i, goal = c.goal, order = i }
    seen[id(c)] = true
  end
  local count = #C
  local any = false
  for _, c in ipairs(C) do any = any or c.goal end
  while #open > 0 do
    local best = 1
    local function rank(c)
      if strategy == 2 then return c.order end
      return size(c) * 10000 + c.order - (strategy == 3 and any and not c.goal and c.input and 1e7 or 0)
    end
    for i, c in ipairs(open) do if rank(c) < rank(open[best]) then best = i end end
    local c = table.remove(open, best)
    if c.pos | c.neg == 0 then return c, done end
    local drop
    if not c.input then for _, x in ipairs(done) do if within(x, c) then drop = true break end end end
    if not drop then
      done[#done + 1] = c
      for _, x in ipairs(done) do
        local clash = (c.pos & x.neg) | (c.neg & x.pos)
        if clash ~= 0 and clash & (clash - 1) == 0 and not (strategy == 3 and any and c.input and x.input and not c.goal and not x.goal) then
          local r = { pos = (c.pos | x.pos) & ~clash, neg = (c.neg | x.neg) & ~clash, var = clash, x, c, goal = c.goal or x.goal }
          if not seen[id(r)] then
            seen[id(r)] = true
            count = count + 1
            r.order = count
            if r.pos | r.neg == 0 then return r, done end
            open[#open + 1] = r
          end
        end
      end
      if count > 3000 then return nil, done, true end
    end
  end
  return nil, done
end
-- alle Klauseln in Lesereihenfolge: Eingaben, dann Resolventen nach ihren Vorgaengern
local function collect(root, C, all)
  local T, has = {}, {}
  local function visit(c)
    if has[c] then return end
    has[c] = true
    for _, x in ipairs(c) do visit(x) end
    if not c.input then T[#T + 1] = c end
  end
  for _, c in ipairs(all or { root }) do visit(c) end
  local R, byinput = {}, {}
  for c in pairs(has) do if c.input then byinput[c.input] = c end end
  for i, c in ipairs(C) do
    R[i] = byinput[i] or { pos = c.pos, neg = c.neg, input = i }
    R[i].source = c.source
    R[i].used = byinput[i] ~= nil
  end
  for _, c in ipairs(T) do R[#R + 1] = c end
  for i, c in ipairs(R) do c.number = i end
  return R
end
-- { rows = Klauseln, root = leere Klausel | nil }
function P.refute(d)
  local C, seen = {}, {}
  local n = #d.names
  local F = { table.unpack(d.left) }
  if d.right then F[#F + 1] = neg(d.right) end
  for k, a in ipairs(F) do
    local steps, err = W.normalform(a, n, true, false)
    if not steps then warn("Resolution: " .. err) return end
    local z = W.flat(#steps > 0 and steps[#steps].ast or a)
    for _, t in ipairs(W.terms(z, true)) do
      local c = { pos = t.mask & ~t.value, neg = t.value, source = d.right and k == #F and "negated" or k, goal = d.right and k == #F }
      if not seen[id(c)] and c.pos & c.neg == 0 then seen[id(c)] = true; C[#C + 1] = c end
    end
  end
  local best, rest
  for strategy = 1, 3 do
    local root, done, stopped = saturate(C, strategy)
    if stopped then warn("Resolution: Suche abgebrochen") return end
    if root then
      local R = collect(root, C)
      if not best or #R < #best.rows then best = { rows = R, root = root } end
    elseif not rest and strategy < 3 then
      rest = { rows = collect(nil, C, done) }
    end
  end
  return best or rest
end
function P.clause(d, c)
  if c.pos | c.neg == 0 then return "\\logicemptyclause" end
  local T = {}
  for i = 1, #d.names do
    local b = 1 << (i - 1)
    local a = { op = "set", i = i }
    if c.pos & b ~= 0 then T[#T + 1] = d.show(a) end
    if c.neg & b ~= 0 then T[#T + 1] = d.show(neg(a)) end
  end
  local style = d.m.clauses or "sets"
  if style ~= "sets" and style ~= "or" then warn("clauses=" .. tostring(style) .. " unbekannt; moeglich: sets, or"); d.m.clauses = "sets" end
  if style == "or" then return table.concat(T, d.sym["or"] or S.symbols[d.sym.base]["or"]) end
  return "\\{" .. table.concat(T, ",") .. "\\}"
end
function P.resolution(q)
  local d = P.read(q)
  local r = d and P.refute(d)
  if not r then return "\\text{??}" end
  local w = word[q.language] or word.en
  local hide = M.hidden(d.m, q)
  local T, inputs = {}, 0
  for _, c in ipairs(r.rows) do if c.input then inputs = inputs + 1 end end
  local upto, count = M.upto(d.m, q, #r.rows - inputs + (r.root and 0 or 1))
  for i, c in ipairs(r.rows) do
    local s, why = P.clause(d, c), nil
    if c.input then why = c.source == "negated" and w.negated or w.premise .. (d.n > 1 and " " .. c.source or "")
    else
      local x, y = c[1].number, c[2].number
      local v = 1
      while 1 << (v - 1) ~= c.var do v = v + 1 end
      why = w.from:format(math.min(x, y), math.max(x, y)) .. " ($" .. d.tex[v] .. "$)"
      if hide then s, why = "\\phantom{" .. s .. "}", "" end
    end
    why = why ~= "" and "\\logicreason{" .. why .. "}" or ""
    T[i] = i - inputs > upto and "\\phantom{" .. i .. "} & \\phantom{" .. s .. "} & \\phantom{" .. why .. "}" or i .. " & " .. s .. " & " .. why
  end
  if not r.root and not hide then T[#T + 1] = " & \\multicolumn{2}{l@{}}{" .. (#r.rows - inputs + 1 > upto and "\\phantom" or "") .. "{\\logicreason{" .. w.none .. "}}}" end
  return count .. "\\begin{array}{@{}r@{\\quad}l@{\\qquad}l@{}}" .. table.concat(T, " \\\\[\\logicstepsep] ") .. "\\end{array}"
end

------------------------------------------------------------------------
-- 3. Natuerliches Schliessen
------------------------------------------------------------------------
-- eindeutiger Schluessel einer Aussage, auch mit Quantoren; <- wird als -> gelesen
local key = Q.code
P.key = key
local function norm(a)
  if a.op == "rep" then return { op = "imp", a[2], a[1] } end
  if a.op == "xnor" then return { op = "iff", a[1], a[2] } end
  return a
end
local bottom = { op = "empty" }
local function same(a, b) return a ~= nil and b ~= nil and key(a) == key(b) end
local function no(a, b) return same(a, neg(b)) end        -- a ist die Verneinung von b
local function opposite(a, b) return no(a, b) or no(b, a) end

-- Quantoren: Aussage body mit einem Term fuer v ergibt f? Zweites Ergebnis: der Term
local function terms_of(a, T, seen)
  local function add(t) t = trim(t); if not seen[t] then seen[t] = true; T[#T + 1] = t end end
  if a.op == "atom" then for _, x in ipairs(a.args) do add(x) end
  elseif a.op == "cmp" then add(a[1]); add(a[2]) end
  if a.cond then terms_of(a.cond, T, seen) end
  for i = 1, 2 do if type(a[i]) == "table" then terms_of(a[i], T, seen) end end
  return T
end
-- pairs = { {Muster, Aussage}, .. }; good(t) prueft den Term
local function instance(v, pairs, good)
  local T, seen = {}, {}
  for _, p in ipairs(pairs) do terms_of(p[2], T, seen); for n in next, Q.free(p[2]) do if not seen[n] then seen[n] = true; T[#T + 1] = n end end end
  if #T == 0 then T[1] = v end
  for _, t in ipairs(T) do
    local ok = not good or good(t)
    for _, p in ipairs(pairs) do ok = ok and key(Q.subst(p[1], v, t)) == key(p[2]) end
    if ok then return true end
  end
  return false
end
-- offene Annahmen und Voraussetzungen der gerade geprueften Zeile (setzt P.check)
local open = {}
-- c ist ein Name, ueber den nichts vorausgesetzt ist
local function arbitrary(c, ...)
  if Q.name(c, 1) ~= c then return false end
  for _, a in ipairs({ ... }) do if Q.free(a)[c] then return false end end
  for _, a in ipairs(open) do if a.op == "fix" and a.v == c or a.op ~= "fix" and Q.free(a)[c] then return false end end
  return true
end
local function quantified(a, op) return a.op == op and Q.bare(a) or nil end

-- Regeln: { Name, Muster der Belege (l = Zeile, s = Teilbeweis), Pruefung, Anzeige }
-- ein Teilbeweis hat die Annahme a und die letzte Aussage z
local rules = {
  { "copy", "l", function(f, x) return same(f, x) end },
  { "andI", "ll", function(f, x, y) return f.op == "and" and same(f[1], x) and same(f[2], y) end, "$\\land$I" },
  { "andE", "l", function(f, x) return x.op == "and" and (same(f, x[1]) or same(f, x[2])) end, "$\\land$E" },
  { "orI", "l", function(f, x) return f.op == "or" and (same(f[1], x) or same(f[2], x)) end, "$\\lor$I" },
  { "impE", "ll", function(f, x, y) return x.op == "imp" and same(x[1], y) and same(x[2], f) end, "$\\rightarrow$E" },
  { "iffE", "ll", function(f, x, y) return x.op == "iff" and (same(x[1], y) and same(x[2], f) or same(x[2], y) and same(x[1], f)) end, "$\\leftrightarrow$E" },
  { "notE", "ll", function(f, x, y) return f.op == "empty" and no(x, y) end, "$\\neg$E" },
  { "dnE", "l", function(f, x) return no(x, neg(f)) end, "$\\neg\\neg$E" },
  { "dnI", "l", function(f, x) return no(f, neg(x)) end, "$\\neg\\neg$I" },
  { "botE", "l", function(_, x) return x.op == "empty" end, "$\\bot$E" },
  { "mt", "ll", function(f, x, y) return x.op == "imp" and no(y, x[2]) and no(f, x[1]) end, "MT" },
  { "ds", "ll", function(f, x, y) return x.op == "or" and (no(y, x[1]) and same(f, x[2]) or no(y, x[2]) and same(f, x[1])) end, "DS" },
  { "impI", "s", function(f, s) return f.op == "imp" and same(f[1], s.a) and same(f[2], s.z) end, "$\\rightarrow$I" },
  { "allI", "s", function(f, s)
      if f.op ~= "forall" then return false end
      if s.a.op == "fix" then
        local b = Q.bare(f)
        return arbitrary(s.a.v, f) and same(Q.subst(b[1], b.v, s.a.v), s.z)
      end
      local c = Q.guard(f)
      return c ~= nil and instance(f.v, { { c, s.a }, { f[1], s.z } }, function(t) return arbitrary(t, f) end)
    end, "$\\forall$I" },
  { "exE", "ls", function(f, x, s)
      x = quantified(x, "exists")
      return x ~= nil and same(f, s.z) and s.a.op ~= "fix" and instance(x.v, { { x[1], s.a } }, function(t) return arbitrary(t, f, x) end)
    end, "$\\exists$E" },
  { "allE", "l", function(f, x) x = quantified(x, "forall"); return x ~= nil and instance(x.v, { { x[1], f } }) end, "$\\forall$E" },
  { "allE", "ll", function(f, x, y)
      local c = x.op == "forall" and Q.guard(x)
      return c and instance(x.v, { { c, y }, { x[1], f } }) or false
    end, "$\\forall$E" },
  { "exI", "l", function(f, x) f = quantified(f, "exists"); return f ~= nil and instance(f.v, { { f[1], x } }) end, "$\\exists$I" },
  { "exI", "ll", function(f, x, y)
      if f.op ~= "exists" then return false end
      local c = Q.guard(f) or f[1].op == "and" and f[1][1]
      return c and instance(f.v, { { c, x }, { Q.guard(f) and f[1] or f[1][2], y } }) or false
    end, "$\\exists$I" },
  { "uniqueE", "l", function(f, x) return x.op == "unique" and same(f, Q.expand(x)) end, "$\\exists!$E" },
  { "uniqueI", "l", function(f, x) return f.op == "unique" and same(x, Q.expand(f)) end, "$\\exists!$I" },
  { "qn", "l", function(f, x)      -- Verneinung eines Quantors
      local function step(p, q) return p.op == "not" and (p[1].op == "forall" or p[1].op == "exists") and same(Q.inward(p[1]), q) end
      return step(x, f) or step(f, x)
    end, "$\\neg\\forall\\exists$" },
  { "eqI", "", function(f) return f.op == "cmp" and f.rel == "=" and same(f, { op = "cmp", rel = "=", f[1], f[1] }) end, "$=$I" },
  { "eqE", "ll", function(f, x, y)
      if x.op ~= "cmp" or x.rel ~= "=" then return false end
      for i = 1, 2 do
        local s, t = x[i], x[3 - i]
        if Q.name(s, 1) == s and key(Q.subst(y, s, t)) == key(Q.subst(f, s, t)) then return true end
      end
      return false
    end, "$=$E" },
  { "allI", "l", function(f, x)      -- ohne Teilbeweis: der Name kommt in keiner offenen Annahme vor
      if f.op ~= "forall" then return false end
      local b = Q.bare(f)
      return instance(b.v, { { b[1], x } }, function(t) return arbitrary(t, f) end)
    end, "$\\forall$I" },
  { "notI", "s", function(f, s) return s.z.op == "empty" and no(f, s.a) end, "$\\neg$I" },
  { "raa", "s", function(f, s) return s.z.op == "empty" and no(s.a, f) end },
  -- indirekter Beweis: aus nicht B folgt nicht A; Widerspruch: aus A und nicht B
  { "cp", "s", function(f, s) return f.op == "imp" and opposite(s.a, f[2]) and opposite(s.z, f[1]) end },
  { "raa", "s", function(f, s) return s.z.op == "empty" and f.op == "imp" and s.a.op == "and" and same(s.a[1], f[1]) and opposite(s.a[2], f[2]) end },
  { "contra", "l", function(f, x) return f.op == "imp" and x.op == "imp"
      and opposite(x[1], f[2]) and opposite(x[2], f[1]) end },
  { "iffI", "ss", function(f, s, t) return f.op == "iff" and same(f[1], s.a) and same(f[2], s.z) and same(f[2], t.a) and same(f[1], t.z) end, "$\\leftrightarrow$I" },
  { "iffI", "ll", function(f, x, y) return f.op == "iff" and x.op == "imp" and y.op == "imp" and same(f[1], x[1]) and same(f[2], x[2])
      and same(f[2], y[1]) and same(f[1], y[2]) end, "$\\leftrightarrow$I" },
  { "orE", "lss", function(f, x, s, t) return x.op == "or" and same(x[1], s.a) and same(x[2], t.a) and same(f, s.z) and same(f, t.z) end, "$\\lor$E" },
  { "lem", "", function(f) return f.op == "or" and (no(f[2], f[1]) or no(f[1], f[2])) end },
}
P.rules = rules
local synonyms = { voraussetzung = "premise", v = "premise", premise = "premise", ["prämisse"] = "premise",
  annahme = "assume", assumption = "assume", assume = "assume", a = "assume", wiederholung = "copy", copy = "copy", reiteration = "copy", r = "copy",
  mp = "impE", mt = "mt", ds = "ds", raa = "raa", ip = "raa", widerspruch = "raa", tnd = "lem", lem = "lem", exfalso = "botE", efq = "botE",
  dne = "dnE", dni = "dnI", fix = "fix", beliebig = "fix", arbitrary = "fix", indirekt = "cp", indirect = "cp", indirekterbeweis = "cp",
  widerspruchsbeweis = "raa", contradiction = "raa", kontraposition = "contra", contraposition = "contra", contrapositive = "contra" }
local signs = { { "\\leftrightarrow", "iff" }, { "\\Leftrightarrow", "iff" }, { "<->", "iff" }, { "↔", "iff" }, { "\\rightarrow", "imp" }, { "\\Rightarrow", "imp" },
  { "\\to", "imp" }, { "->", "imp" }, { "→", "imp" }, { "\\land", "and" }, { "\\wedge", "and" }, { "∧", "and" }, { "\\lor", "or" }, { "\\vee", "or" }, { "∨", "or" },
  { "\\forall", "all" }, { "∀", "all" }, { "\\exists!", "unique" }, { "∃!", "unique" }, { "\\exists", "ex" }, { "∃", "ex" }, { "=", "eq" },
  { "\\neg", "not" }, { "\\lnot", "not" }, { "¬", "not" }, { "!", "not" }, { "\\bot", "bot" }, { "⊥", "bot" } }
for _, r in ipairs(rules) do synonyms[r[1]:lower()] = r[1] end
-- Grund -> Regelname | nil, Belege { {von, bis} | {zeile}, .. }
local function reason(s)
  local refs = {}
  local name, tail = s:match("^(.-)([%d%s,%-]*)$")
  -- "1, 2" sind zwei Zeilen, "3-5" ist ein Teilbeweis
  for item in tail:gmatch("[^,]+") do
    local x, y = item:match("(%d+)%s*%-+%s*(%d+)")
    if x then refs[#refs + 1] = { tonumber(x), tonumber(y) }
    else for z in item:gmatch("%d+") do refs[#refs + 1] = { tonumber(z) } end end
  end
  name = name:gsub("%$", "")
  for _, p in ipairs(signs) do
    local i, j = name:find(p[1], 1, true)
    while i do name = name:sub(1, i - 1) .. p[2] .. name:sub(j + 1); i, j = name:find(p[1], 1, true) end
  end
  name = name:gsub("[%s,]", ""):gsub("notnot", "dn"):lower()
  return name ~= "" and (synonyms[name] or false) or nil, refs
end
P.reason = reason

-- Beweis pruefen: rows = { {ast=, depth=, reason=} }; ergaenzt rule, refs, wrong
function P.check(R)
  local stack = {}           -- offene Teilbeweise { from = }
  local boxes = {}           -- abgeschlossene { from=, to=, path= }
  local function path(depth) local T = {} for i = 1, depth do T[i] = stack[i].from end return table.concat(T, "/") end
  local function close(depth, at)
    while #stack > depth do
      local b = stack[#stack]
      stack[#stack] = nil
      boxes[#boxes + 1] = { from = b.from, to = at, path = path(#stack), a = R[b.from].f, z = R[at].f }
    end
  end
  -- sichtbar ist, was in einem noch offenen Teilbeweis steht
  local function visible(p) local here = path(#stack) return p == here or here:sub(1, #p + 1) == p .. "/" or p == "" end
  for i, r in ipairs(R) do
    r.f = norm(r.ast)
    if r.fix then r.f = { op = "fix", v = r.fix } end
    local name, refs = nil, {}
    if r.reason then name, refs = reason(r.reason) end
    r.name, r.given = name, refs
    local opens = r.depth > #stack or name == "assume" or name == "fix"
    if r.depth > #stack + 1 then r.wrong = "ein Teilbeweis beginnt um mehr als eine Stufe tiefer" end
    if opens and r.depth == 0 then r.wrong = "eine Annahme steht in einem Teilbeweis (> davor)" end
    if opens and r.depth > 0 then
      close(r.depth - 1, i - 1)
      while #stack < r.depth do stack[#stack + 1] = { from = i } end
      r.start, r.rule = true, r.fix and "fix" or "assume"
      if name == "fix" and not r.fix then r.wrong = "fix braucht einen Namen" end
      if name ~= nil and name ~= "assume" and name ~= "fix" then r.wrong = "ein Teilbeweis beginnt mit einer Annahme" end
    else
      close(r.depth, i - 1)
      open = {}
      for k = 1, i - 1 do if R[k].rule == "premise" then open[#open + 1] = R[k].f end end
      for _, s in ipairs(stack) do open[#open + 1] = R[s.from].f end
      if name == "premise" then
        r.rule = "premise"
        if r.depth > 0 then r.wrong = "Voraussetzungen stehen nicht in einem Teilbeweis" end
      elseif name == false then r.wrong = "Regel '" .. r.reason .. "' unbekannt"
      elseif not r.wrong then
        local pool = { l = {}, s = {} }
        for k = i - 1, 1, -1 do if not R[k].fix and visible(R[k].path) then table.insert(pool.l, { k }) end end
        for k = #boxes, 1, -1 do local b = boxes[k]; if visible(b.path) then table.insert(pool.s, { b.from, b.to, box = b }) end end
        local given = #refs > 0 and refs or nil
        if given then
          local G = { l = {}, s = {} }
          for _, g in ipairs(given) do
            local kind, hit = g[2] and "s" or "l", nil
            for _, x in ipairs(pool[kind]) do if x[1] == g[1] and x[2] == g[2] then hit = x end end
            if not hit then r.wrong = r.wrong or (g[2] and "Teilbeweis " .. g[1] .. "-" .. g[2] or "Zeile " .. g[1]) .. " ist hier nicht verfuegbar" end
            table.insert(G[kind], hit)
          end
          pool = G
        end
        -- direkt nach einem Teilbeweis zuerst die Regeln, die ihn benutzen
        local ended = #boxes > 0 and boxes[#boxes].to == i - 1
        if not r.wrong then
          for pass = 1, 2 do for _, rule in ipairs(rules) do
            if not r.rule and (rule[2]:find("s") ~= nil and ended) == (pass == 1) and (name == nil or name == rule[1]) and (not given or #given == #rule[2]) then
              local pick, args = {}, {}
              local function try(k)
                if k > #rule[2] then return rule[3](r.f, table.unpack(args)) end
                local kind = rule[2]:sub(k, k)
                for _, x in ipairs(pool[kind]) do
                  pick[k], args[k] = x, x.box or R[x[1]].f
                  local twice
                  for j = 1, k - 1 do twice = twice or given and pick[j] == x end
                  if not twice and try(k + 1) then return true end
                end
                return false
              end
              if try(1) then
                r.rule, r.show = rule[1], rule[4]
                r.refs = {}
                for k = 1, #rule[2] do r.refs[k] = pick[k] end
              end
            end
          end end
          if not r.rule then r.wrong = name and "folgt nicht mit dieser Regel" .. (given and " aus diesen Zeilen" or "") or "keine Regel passt" end
        end
      end
    end
    r.path = path(#stack)
  end
  return #stack == 0
end
-- Regel mit Zeilennummern: "I, 3--5"
local function cite(name, refs)
  local N = { name ~= "" and name or nil }
  for _, x in ipairs(refs or {}) do N[#N + 1] = x[2] and x[1] .. "--" .. x[2] or tostring(x[1]) end
  return table.concat(N, ", ")
end
-- kommen Quantoren oder Praedikate P(x) vor?
local function predicate(s)
  for _, w in ipairs({ "\\forall", "\\exists", "∀", "∃" }) do if s:find(w, 1, true) then return true end end
  for i, w in s:gmatch("()(%a[%w_']*)%(") do
    if not S.ops[w] and s:sub(i - 1, i - 1) ~= "\\" and not s:sub(1, i - 1):match("\\%a+$") then return true end
  end
  return false
end
P.predicate = predicate
function P.proof(q)
  local m = M.options(q, true)
  local first = predicate(q.expr)
  -- der Doppelpunkt nach einem Quantor trennt keinen Grund ab
  local R, E = lines(q.expr, first and function(e) return Q.parse((e:gsub("^[>%s]*", ""))) ~= nil end), {}
  for i, r in ipairs(R) do
    local marks, e = r.expr:match("^([>%s]*)(.*)$")
    r.depth = select(2, marks:gsub(">", ""))
    r.expr, E[i] = e, e
  end
  if #R == 0 then warn("logicProof: keine Zeile angegeben") return "\\text{??}" end
  local names = first and {} or M.variables(m, E)
  local depth = 0
  for _, r in ipairs(R) do
    if first then
      local err
      r.ast, err = Q.parse(r.expr)
      if not r.ast then warn("Aussage '" .. r.expr .. "': " .. err) return "\\text{??}" end
      -- ein Teilbeweis, der mit einem kleinen Buchstaben beginnt, fuehrt einen beliebigen Namen ein
      local why = r.reason and reason(r.reason)
      if r.ast.op == "atom" and #r.ast.args == 0 and (why == "fix" or not r.reason and r.depth > depth and r.expr:match("^[%l\\]")) then r.fix = r.ast.name end
      depth = r.depth
    else r.ast = parse(r.expr, names, m); if not r.ast then return "\\text{??}" end end
  end
  local tex = M.shown(m, names)
  local nota, sym = P.look(m, q, q.expr)
  if not P.check(R) then warn("logicProof: Der Beweis endet in einem Teilbeweis") end
  local w = word[q.language] or word.en
  local hide = M.hidden(m, q)
  local premises = 0
  while R[premises + 1] and R[premises + 1].rule == "premise" do premises = premises + 1 end
  local T = {}
  local upto, count = M.upto(m, q, #R - premises)
  for i, r in ipairs(R) do
    local f = first and Q.tex(r.ast) or S.tex(r.ast, tex, nota, sym)
    local why
    if r.wrong then
      warn("logicProof, Zeile " .. i .. ": " .. r.wrong)
      if not hide then f = "\\logicwrong{" .. f .. "}" end
      why = r.name and w[r.name] or ""
      for _, rule in ipairs(rules) do if rule[1] == r.name then why = rule[4] or why end end
      why = "\\logicwrong{\\text{\\small " .. cite(why, r.given) .. " ?}}"
    else why = "\\logicreason{" .. cite(r.show or w[r.rule], r.refs) .. "}" end
    if hide and r.rule ~= "premise" and r.rule ~= "assume" and r.rule ~= "fix" then why = "" end
    if r.start or i == premises then f = "\\logicassumed{" .. f .. "}" end
    local bars = {}
    for d = 0, r.depth do bars[#bars + 1] = "\\logicbar{" .. ((r.start and d == r.depth) and 1 or 0) .. "}" end
    f = table.concat(bars) .. f
    T[i] = i - premises > upto and "\\phantom{" .. i .. "} & \\phantom{" .. f .. "} & \\phantom{" .. why .. "}" or i .. " & " .. f .. " & " .. why
  end
  return count .. "\\begin{array}{@{}r@{\\quad}l@{\\qquad}l@{}}" .. table.concat(T, " \\\\ ") .. "\\end{array}"
end

return P
