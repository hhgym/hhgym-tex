-- hhgym-sets-logic.lua -- Venn-Bilder zu Aussagen, Gesetze, Syllogismen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter. Rechnung: hhgym-cas-logic.lua, Tafel und Tabelle: hhgym-logic.lua.
local M = {}
local K = require("hhgym-base")
local S = require("hhgym-sets-calc-sets")
local L = require("hhgym-cas-logic")
local D = require("hhgym-base-draw")
local warn = K.warner("hhgym-sets")

-- Optionen, Variablen, Ausdruecke, Zeichen: wie in hhgym-logic
local G = require("hhgym-logic")
local list, variables, shown, free, blocks, look = G.list, G.variables, G.shown, G.free, G.blocks, G.look

-- TeX-Aufrufe fuer Venn-Bilder: Mengen und Fuellungen
local function scenehead(m, names)
  return "\\setslogicscene{" .. table.concat(names, ",") .. "}{" .. (type(m.names) == "string" and m.names or "") .. "}"
end
function M.venn(q)
  local m = G.options(q)
  local names = variables(m, { q.expr })
  local n = #names
  if n == 0 or n > 7 then warn("Venn-Diagramm: 1 bis 7 Variablen") return "" end
  local t, a = G.read(q.expr, names, m.implicit)
  if not t then return "" end
  -- Zeilennummern und AB ohne Zeichen versteht \setsFill nicht
  local plain = (not a or m.implicit) and S.tex(a or L.dnf(L.minimize(t, nil, n), n), names, "overline", "sets") or q.expr
  local R = {}
  if K.bool(m.groups, true) and n <= 6 then
    local P, cnf = blocks(m, t, free(m, names), names)
    for i, p in ipairs(P) do
      R[#R + 1] = "\\setslogicfill{" .. (i - 1) % 7 + 1 .. "}{" .. S.tex(L.term(p, n), names, "overline", "sets") .. "}"
    end
    if cnf then R = { "\\setslogicfill{1}{" .. S.tex(L.dnf(L.minimize(t, nil, n), n), names, "overline", "sets") .. "}" } end
  else R[1] = "\\setslogicfill{1}{" .. plain .. "}" end
  local s = scenehead(m, names) .. "{" .. table.concat(R) .. "}"
  return q.small and "\\setslogicsmall{" .. n .. "}{" .. s .. "}" or s
end
-- Gesetz: \setslawrow{Bilder links}{Zeichen}{Bilder rechts}
function M.law(q)
  local m = G.options(q)
  local names = variables(m, { q.left, q.right })
  local s, a = G.read(q.left, names, m.implicit)
  local t, b = G.read(q.right, names, m.implicit)
  if not (a and b) or #names == 0 or #names > 7 then return "\\text{??}" end
  local equal = true
  local more, less = {}, {}
  for c = 0, (1 << #names) - 1 do if s[c] ~= t[c] then equal = false end end
  local tex = shown(m, names)
  local nota, sym = look(m, q, q.left .. q.right)
  -- blank: leere Bilder; solution: Fuellung und Ergebnis nur mit eingeschalteten Loesungen
  local blank = K.bool(m.blank, false) or K.bool(m.solution, false) and not q.solutions
  local function pics(x, own, other)
    local T = {}
    local steps = K.bool(m.steps, false) and L.steps(x) or { x }
    for i, y in ipairs(steps) do
      local plain = S.tex(y, names, "overline", "sets")
      local extra = ""
      if i == #steps and not equal and not blank then
        local P = {}
        for c = 0, (1 << #names) - 1 do P[c] = own[c] and not other[c] end
        local u = L.minimize(P, nil, #names)
        if #u > 0 then extra = "\\setsFill[sets difference]{" .. S.tex(L.dnf(u, #names), names, "overline", "sets") .. "}" end
      end
      local fill = false
      for _, v in pairs(S.codes(y, #names)) do fill = fill or v end
      T[i] = "\\setslawpic{" .. (i == #steps and "result" or "step") .. "}{" .. scenehead(m, names) .. "{"
        .. (fill and not blank and "\\setsFill{" .. plain .. "}" or "") .. extra .. "}}{" .. S.tex(y, tex, nota, sym) .. "}"
    end
    return table.concat(T)
  end
  local s = "\\setslawrow{" .. pics(a, s, t) .. "}{" .. (blank and "\\overset{?}{=}" or equal and "=" or "\\neq") .. "}{" .. pics(b, t, s) .. "}"
  return "\\setslogicsmall{" .. #names .. "}{" .. (K.bool(m.steps, false) and "\\csname sets@stepstrue\\endcsname " or "") .. s .. "}"
end

------------------------------------------------------------------------
-- Syllogismen
------------------------------------------------------------------------
local function statements(str)
  local T = {}
  for _, s in ipairs(list(str)) do
    local a, err = L.statement(s)
    if a then T[#T + 1] = a else warn("Aussage '" .. s .. "': " .. err) end
  end
  return T
end
local words = {
  de = { all = "Alle %s sind %s", no = "Keine %s sind %s", some = "Einige %s sind %s", somenot = "Einige %s sind nicht %s",
    yes = "gültig", no_ = "nicht gültig", bad = "Die Voraussetzungen widersprechen sich" },
  en = { all = "All %s are %s", no = "No %s are %s", some = "Some %s are %s", somenot = "Some %s are not %s",
    yes = "valid", no_ = "not valid", bad = "The premises contradict each other" },
}
-- Aussage als Satz, by: Kurzname -> Bezeichnung
function M.sentence(str, by, lang)
  local A, err = L.statement(str)
  if not A then warn("Aussage '" .. str .. "': " .. err) return "??" end
  return words[lang][A.q]:format(by[A[1]] or A[1], by[A[2]] or A[2])
end
-- Mengen: erst die Begriffe des Schlusses, dann die uebrigen
local function terms(P, Z)
  local names, seen = {}, {}
  local function add(A) for i = 1, 2 do if not seen[A[i]] then seen[A[i]] = true; names[#names + 1] = A[i] end end end
  if Z then add(Z) end
  for _, A in ipairs(P) do add(A) end
  return names
end
function M.verdict(prem, concl, nonempty)
  local P, Z = statements(prem), statements(concl)[1]
  return L.follows(P, Z, terms(P, Z), nonempty == "true") and "1" or "0"
end
function M.syllogism(q)
  local P, Z = statements(q.premises), statements(q.conclusion)[1]
  local names = terms(P, Z)
  if #names < 2 or #names > 5 then warn("Syllogismus: 2 bis 5 Begriffe") return "\\text{??}" end
  local W = words[q.language] or words.en
  local given = K.parse(q.terms or "").map
  local label = {}
  for i, s in ipairs(names) do label[i] = given[s] and K.stripbraces(given[s]) or #s == 1 and "$" .. s .. "$" or s end
  local by = {}
  for i, s in ipairs(names) do by[s] = label[i] end
  local function say(A) return "\\setspremise{" .. W[A.q]:format(by[A[1]], by[A[2]]) .. "}" end
  local T = {}
  for _, A in ipairs(P) do T[#T + 1] = say(A) end
  local text = table.concat(T, "")
  if Z then
    local ok, why = L.follows(P, Z, names, q.nonempty == "true")
    text = text .. "\\setsconclusion{" .. W[Z.q]:format(by[Z[1]], by[Z[2]]) .. "}{"
      .. (why == "widerspruch" and W.bad or ok and W.yes or W.no_) .. "}"
  end
  return "\\setssyllogismpic{" .. table.concat(names, ",") .. "}{{" .. table.concat(label, "},{") .. "}}{" .. text .. "}"
end

-- \setsPremises in einer Szene: leere Bereiche schraffieren, bewohnte ankreuzen
local kprem = D.set("nonempty;marks;solution")
function M.premises(q, C, out, T)
  local m, rest = D.split(q.opts, kprem)
  local carroll = C.many == "carroll"
  local counters = (m.marks or (carroll and "counters" or "shading")) == "counters"
  local empty, some = {}, {}
  for _, A in ipairs(statements(q.args[1])) do
    local t, e = L.cells(A, C.sets)
    if not t then warn("Aussage: " .. e)
    elseif e then for c, v in pairs(t) do if v then empty[c] = true end end
    else some[#some + 1] = t end
  end
  if K.bool(m.nonempty, false) then
    for i = 0, C.n - 1 do
      local t = {}
      for c = 0, C.all - 1 do t[c] = (c >> i) & 1 == 1 end
      some[#some + 1] = t
    end
  end
  local function spot(c)
    local G = T.region(C, { [c] = true })
    if #G.pieces == 0 then return end
    local x, y = T.place(C, G.pieces[1])
    return { x, y }
  end
  if next(empty) then
    if counters then
      for c = 0, C.all - 1 do
        local p = empty[c] and spot(c)
        if p then out:node("sets counter,sets counter empty", p, "0") end
      end
    else T.loops(rest ~= "" and "sets empty," .. rest or "sets empty", T.region(C, empty).loops) end
  end
  -- was schon durch ein einzelnes Kreuz erfuellt ist, braucht keine Kette
  local todo, sure = {}, {}
  for _, t in ipairs(some) do
    local F = {}
    for c = 0, C.all - 1 do if t[c] and not empty[c] then F[#F + 1] = c end end
    if #F == 0 then warn("Die Aussagen widersprechen sich")
    else todo[#todo + 1] = F; if #F == 1 then sure[F[1]] = true end end
  end
  local done = {}
  for _, F in ipairs(todo) do
    local skip = false
    if #F > 1 then for _, c in ipairs(F) do skip = skip or sure[c] end
    elseif done[F[1]] then skip = true end
    if not skip then
      local Q = {}
      for _, c in ipairs(F) do Q[#Q + 1] = spot(c) end
      if #F == 1 then done[F[1]] = true end
      -- kurze Kette: vom ersten Punkt immer zum naechsten
      for i = 2, #Q do
        local b, d = i, math.huge
        for j = i, #Q do
          local e = (Q[j][1] - Q[i - 1][1]) ^ 2 + (Q[j][2] - Q[i - 1][2]) ^ 2
          if e < d - 1e-9 then b, d = j, e end
        end
        Q[i], Q[b] = Q[b], Q[i]
        out:line("sets chain", Q[i - 1], Q[i])
      end
      for _, p in ipairs(Q) do
        if counters then out:node("sets counter,sets counter some", p, #Q > 1 and "?" or "1")
        else out:node("sets cross", p, "") end
      end
    end
  end
end

return M
