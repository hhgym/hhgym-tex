-- tikz-sets-logic.lua -- Wahrheitstabelle, Karnaugh-Tafel, Gesetze, Syllogismen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter. Rechnung: hhgym-logic.lua.
local M = {}
local K = require("hhgym-base")
local S = require("hhgym-sets")
local L = require("hhgym-logic")
local D = require("hhgym-draw")
local warn = K.warner("tikz-sets")
local fmt = K.fmt

local function list(v)
  local T = {}
  if type(v) == "string" then
    for _, e in ipairs(K.splittop(v)) do e = K.stripbraces(e); if e ~= "" then T[#T + 1] = e end end
  end
  return T
end
local known = D.set("variables;names;steps;values;first;blank;solution;form;dont care;labels;numbers;zeros;groups;size;"
  .. "notation;symbols;colored;show;layout")
local function options(str) return D.split(str or "", known) end

-- Variablen: angegeben oder aus den Ausdruecken; m(0,2,5) nennt Zeilennummern
local function numbers(e) return e:match("^%s*([mM])%s*%(([%d,%s]*)%)%s*$") end
local function variables(m, exprs)
  local names = list(m.variables)
  if #names == 0 then
    names = S.variables(table.concat(exprs, " , "))
    local top = -1
    for _, e in ipairs(exprs) do
      local _, l = numbers(e)
      for d in (l or ""):gmatch("%d+") do top = math.max(top, tonumber(d)) end
    end
    if top >= 0 then
      names = {}
      local n = 2
      while top >= 1 << n do n = n + 1 end
      for i = 1, n do names[i] = string.char(64 + i) end
    end
  end
  return names
end
local function shown(m, names)
  local T = list(m.names)
  for i, s in ipairs(names) do
    T[i] = T[i] and (T[i]:match("^%$(.*)%$$") or "\\text{" .. T[i] .. "}")
      or (s:match("^%a$") or s:match("^%a_")) and s or "\\text{" .. s .. "}"
  end
  return T
end
local function read(e, names)
  local kind, l = numbers(e)
  local n = #names
  if kind then
    local t, a = {}, nil
    for c = 0, (1 << n) - 1 do t[c] = kind == "M" end
    for d in l:gmatch("%d+") do
      d = tonumber(d)
      if d < 1 << n then t[L.code(d, n)] = kind == "m" else warn(e .. ": " .. d .. " ist zu gross fuer " .. n .. " Variablen") end
    end
    return t, a
  end
  local a, err, hint = S.parse(e, names)
  if not a then warn("Ausdruck '" .. e .. "': " .. err) return end
  if hint then warn("Ausdruck '" .. e .. "' mischt Verknuepfungen ohne Klammern; gelesen als " .. S.tex(a, names, "neg", "logic")) end
  return S.codes(a, n), a
end
-- beliebige Werte: Ausdruck oder Zeilennummern
local function free(m, names)
  local v = m["dont care"]
  if type(v) ~= "string" then return {} end
  if v:match("^[%d,%s]+$") then v = "m(" .. v .. ")" end
  return read(v, names) or {}
end
local function negated(t, f)
  local r = {}
  for c in pairs(t) do r[c] = not t[c] and not f[c] end
  return r
end
local function blocks(m, t, f, n)
  local cnf = m.form == "cnf"
  return L.minimize(cnf and negated(t, f) or t, f, n), cnf
end
-- Zeichen: auto richtet sich nach der Eingabe (\cap, \cup, \setminus: Mengen)
local function look(m, q, expr)
  local sym = m.symbols or q.symbols
  if sym == nil or sym == "auto" then
    sym = "logic"
    for _, w in ipairs({ "\\cap", "\\cup", "\\setminus", "\\triangle", "∩", "∪", "∖", "△" }) do
      if expr:find(w, 1, true) then sym = "sets" end
    end
  end
  return m.notation or (sym == "logic" and "neg" or sym == "algebra" and "overline" or q.notation), sym
end

------------------------------------------------------------------------
-- Texte
------------------------------------------------------------------------
function M.table(q)
  local m = options(q.opts)
  local exprs = list(q.expr)
  local names = variables(m, exprs)
  local n = #names
  if n > 6 then warn("Wahrheitstabelle: " .. n .. " Variablen sind zu viele (hoechstens 6)") return "\\text{??}" end
  local tex = shown(m, names)
  local nota, sym = look(m, q, q.expr)
  local v = list(m.values)
  local function upright(s) return s:match("^%a+$") and "\\mathrm{" .. s .. "}" or s end
  local val = { [false] = upright(v[1] or "0"), [true] = upright(v[2] or "1") }
  local f = free(m, names)
  local cols, groups, heads = {}, {}, {}
  for _, e in ipairs(exprs) do
    local t, a = read(e, names)
    if not t then return "\\text{??}" end
    local steps = a and K.bool(m.steps, false) and L.steps(a) or { a or false }
    for i, s in ipairs(steps) do
      cols[#cols + 1] = { t = s and S.codes(s, n) or t, last = i == #steps }
      heads[#heads + 1] = s and S.tex(s, tex, nota, sym) or "f"
    end
    groups[#groups + 1] = ("c"):rep(#steps)
  end
  local hide = K.bool(m.blank, false) or (K.bool(m.solution, false) and not q.solutions)
  local R = { "\\begin{array}{" .. ("c"):rep(n) .. "|" .. table.concat(groups, "|") .. "} " }
  local row = {}
  for i = 1, n do row[i] = tex[i] end
  for _, h in ipairs(heads) do row[#row + 1] = h end
  R[#R + 1] = table.concat(row, " & ") .. " \\\\ \\hline "
  local top = m.first == "1"
  for k = 0, (1 << n) - 1 do
    local c = L.code(top and (1 << n) - 1 - k or k, n)
    row = {}
    for i = 1, n do row[i] = "\\setstruth{" .. val[(c >> (i - 1)) & 1 == 1] .. "}" end
    for _, s in ipairs(cols) do
      local x = s.last and f[c] and "-" or val[s.t[c]]
      row[#row + 1] = hide and "\\phantom{" .. x .. "}" or (s.last and "\\setsresult{" or "\\setstruth{") .. x .. "}"
    end
    R[#R + 1] = table.concat(row, " & ") .. (k < (1 << n) - 1 and " \\\\ " or "")
  end
  return table.concat(R) .. "\\end{array}"
end

-- what = simple | canonical | plain
function M.formula(q)
  local m = options(q.opts)
  local names = variables(m, { q.expr })
  local n = #names
  if n > 6 then warn("Vereinfachen: hoechstens 6 Variablen") return "\\text{??}" end
  local t, a = read(q.expr, names)
  if not t then return "\\text{??}" end
  local tex = shown(m, names)
  local nota, sym = look(m, q, q.expr)
  if q.what == "plain" then return a and S.tex(a, tex, nota, sym) or "f" end
  local f = free(m, names)
  local P, cnf
  if q.what == "simple" then P, cnf = blocks(m, t, f, n)
  else cnf = m.form == "cnf"; P = L.canonical(cnf and negated(t, f) or t, n) end
  if K.bool(m.colored, false) and #P > 1 then
    local T = {}
    for i, p in ipairs(P) do
      local s = S.tex(cnf and L.cnf({ p }, n) or L.dnf({ p }, n), tex, nota, sym)
      local _, w = p.mask, 0
      for b = 0, n - 1 do w = w + ((p.mask >> b) & 1) end
      T[i] = "\\setsterm{" .. (i - 1) % 7 + 1 .. "}{" .. (w > 1 and (cnf or sym ~= "algebra") and "(" .. s .. ")" or s) .. "}"
    end
    local join = sym == "algebra" and (cnf and "\\," or "+") or sym == "sets" and (cnf and "\\cap " or "\\cup ") or (cnf and "\\land " or "\\lor ")
    return table.concat(T, join)
  end
  return S.tex((cnf and L.cnf or L.dnf)(P, n), tex, nota, sym)
end

-- gleichwertig? "1" oder "0"
function M.same(a, b)
  local names = S.variables(a .. " , " .. b)
  local s, t = read(a, names), read(b, names)
  if not (s and t) then return "0" end
  for c = 0, (1 << #names) - 1 do if s[c] ~= t[c] then return "0" end end
  return "1"
end

-- TeX-Aufrufe fuer Venn-Bilder: Mengen und Fuellungen
local function scenehead(m, names)
  return "\\setslogicscene{" .. table.concat(names, ",") .. "}{" .. (type(m.names) == "string" and m.names or "") .. "}"
end
function M.venn(q)
  local m = options(q.opts)
  local names = variables(m, { q.expr })
  local n = #names
  if n == 0 or n > 7 then warn("Venn-Diagramm: 1 bis 7 Variablen") return "" end
  local t = read(q.expr, names)
  if not t then return "" end
  local R = {}
  if K.bool(m.groups, true) and n <= 6 then
    local P, cnf = blocks(m, t, free(m, names), n)
    for i, p in ipairs(P) do
      R[#R + 1] = "\\setslogicfill{" .. (i - 1) % 7 + 1 .. "}{" .. S.tex(L.term(p, n), names, "overline", "sets") .. "}"
    end
    if cnf then R = { "\\setslogicfill{1}{" .. S.tex(L.dnf(L.minimize(t, nil, n), n), names, "overline", "sets") .. "}" } end
  else R[1] = "\\setslogicfill{1}{" .. q.expr .. "}" end
  local s = scenehead(m, names) .. "{" .. table.concat(R) .. "}"
  return q.small and "\\setslogicsmall{" .. n .. "}{" .. s .. "}" or s
end
-- Gesetz: \setslawrow{Bilder links}{Zeichen}{Bilder rechts}
function M.law(q)
  local m = options(q.opts)
  local names = variables(m, { q.left, q.right })
  local s, a = read(q.left, names)
  local t, b = read(q.right, names)
  if not (a and b) or #names == 0 or #names > 7 then return "\\text{??}" end
  local equal = true
  local more, less = {}, {}
  for c = 0, (1 << #names) - 1 do if s[c] ~= t[c] then equal = false end end
  local tex = shown(m, names)
  local nota, sym = look(m, q, q.left .. q.right)
  local function pics(x, own, other)
    local T = {}
    local steps = K.bool(m.steps, false) and L.steps(x) or { x }
    for i, y in ipairs(steps) do
      local plain = S.tex(y, names, "overline", "sets")
      local extra = ""
      if i == #steps and not equal then
        local P = {}
        for c = 0, (1 << #names) - 1 do P[c] = own[c] and not other[c] end
        local u = L.minimize(P, nil, #names)
        if #u > 0 then extra = "\\setsFill[sets difference]{" .. S.tex(L.dnf(u, #names), names, "overline", "sets") .. "}" end
      end
      local fill = false
      for _, v in pairs(S.codes(y, #names)) do fill = fill or v end
      T[i] = "\\setslawpic{" .. (i == #steps and "result" or "step") .. "}{" .. scenehead(m, names) .. "{"
        .. (fill and "\\setsFill{" .. plain .. "}" or "") .. extra .. "}}{" .. S.tex(y, tex, nota, sym) .. "}"
    end
    return table.concat(T)
  end
  local s = "\\setslawrow{" .. pics(a, s, t) .. "}{" .. (equal and "=" or "\\neq") .. "}{" .. pics(b, t, s) .. "}"
  return "\\setslogicsmall{" .. #names .. "}{" .. (K.bool(m.steps, false) and "\\csname sets@stepstrue\\endcsname " or "") .. s .. "}"
end

------------------------------------------------------------------------
-- Karnaugh-Tafel
------------------------------------------------------------------------
local gray = { [0] = { 0 }, { 0, 1 }, { 0, 1, 3, 2 } }
local function binary(x, k) local s = "" for i = k - 1, 0, -1 do s = s .. ((x >> i) & 1) end return s end

function M.karnaugh(q, C, out)
  local e = q.args[1]
  local m, rest = options(q.opts)
  local names = variables(m, { e })
  local n = #names
  if n < 1 or n > 4 then warn("Karnaugh-Tafel: 1 bis 4 Variablen, hier " .. n .. " (fuer mehr gibt es das Paket tikz-karnaugh)") return end
  local t = read(e, names)
  if not t then return end
  local f = free(m, names)
  local tex = shown(m, names)
  local h = K.eval(m.size or "0.8") or 0.8
  local nr = n // 2                       -- Variablen der Zeilen
  local nc = n - nr
  local rows, cols = gray[nr], gray[nc]
  local w, H = #cols * h, #rows * h
  local hide = K.bool(m.blank, false) or (K.bool(m.solution, false) and not q.solutions)
  local where = {}                        -- code -> Zeile, Spalte (ab 0)
  for i, r in ipairs(rows) do for j, s in ipairs(cols) do where[L.code(r << nc | s, n)] = { i - 1, j - 1 } end end
  if rest ~= "" then out:open(rest) end
  -- Bloecke
  if K.bool(m.groups, true) and not hide then
    local P = blocks(m, t, f, n)
    for i, p in ipairs(P) do
      local rs, cs = {}, {}
      for c, z in pairs(where) do if L.covers(p, c) then rs[z[1]], cs[z[2]] = true, true end end
      -- zusammenhaengende Stuecke; ueber den Rand laufende werden dort offen gezeichnet
      local function runs(s, k)
        local first, len = nil, 0
        for a = 0, k - 1 do if s[a] then len = len + 1 if not s[(a - 1) % k] then first = first or a end end end
        if len == k then return { { 0, k, false, false } } end
        if first + len <= k then return { { first, first + len, false, false } } end
        return { { first, k, false, true }, { 0, first + len - k, true, false } }
      end
      local d = h * (0.07 + 0.055 * ((i - 1) % 5))
      local o = 0.16 * h
      local style = "sets group,sets group " .. (i - 1) % 7 + 1
      out:open("")
      local g = h * 0.12
      out:emit(("\\clip (%s,%s) rectangle (%s,%s);"):format(fmt(-g), fmt(-H - g), fmt(w + g), fmt(g)))
      for _, a in ipairs(runs(rs, #rows)) do
        for _, b in ipairs(runs(cs, #cols)) do
          local x1 = b[3] and -4 * o or b[1] * h + d
          local x2 = b[4] and w + 4 * o or b[2] * h - d
          local y1 = a[3] and 4 * o or -a[1] * h - d
          local y2 = a[4] and -H - 4 * o or -a[2] * h + d
          out:rect(style, x1, y1, x2, y2)
        end
      end
      out:close()
    end
  end
  -- Gitter und Eintraege
  for i = 0, #rows do out:line("sets grid", { 0, -i * h }, { w, -i * h }) end
  for j = 0, #cols do out:line("sets grid", { j * h, 0 }, { j * h, -H }) end
  local zeros = K.bool(m.zeros, true)
  for i = 0, #rows - 1 do
    for j = 0, #cols - 1 do
      local c = L.code(rows[i + 1] << nc | cols[j + 1], n)
      local s = f[c] and "-" or t[c] and "1" or zeros and "0"
      if s and not hide then out:node("sets cell", { (j + 0.5) * h, -(i + 0.5) * h }, "$" .. s .. "$") end
      if K.bool(m.numbers, false) then out:node("sets cell number", { (j + 1) * h, -(i + 1) * h }, tostring(L.index(c, n))) end
    end
  end
  -- Beschriftung
  if m.labels == "bars" then
    local function bars(codes, k, base, horizontal)
      for b = 0, k - 1 do
        local first, last
        for a, x in ipairs(codes) do if (x >> (k - 1 - b)) & 1 == 1 then first = first or a; last = a end end
        local v = base + b
        -- zweite Variable auf der anderen Seite
        local far = b == 1
        if horizontal then
          local y = far and -H - 0.18 or 0.18
          out:line("sets bar", { (first - 1) * h, y }, { last * h, y })
          out:node("sets variable,anchor=" .. (far and "north" or "south"), { (first - 1 + last) * h / 2, y }, "$" .. tex[v] .. "$")
        else
          local x = far and w + 0.18 or -0.18
          out:line("sets bar", { x, -(first - 1) * h }, { x, -last * h })
          out:node("sets variable,anchor=" .. (far and "west" or "east"), { x, -(first - 1 + last) * h / 2 }, "$" .. tex[v] .. "$")
        end
      end
    end
    bars(cols, nc, nr + 1, true)
    if nr > 0 then bars(rows, nr, 1, false) end
  else
    for j, x in ipairs(cols) do out:node("sets code,anchor=south", { (j - 0.5) * h, 0.05 }, binary(x, nc)) end
    local top = table.concat(tex, "\\,", nr + 1, n)
    if nr > 0 then
      for i, x in ipairs(rows) do out:node("sets code,anchor=east", { -0.05, -(i - 0.5) * h }, binary(x, nr)) end
      out:line("sets grid", { 0, 0 }, { -0.62, 0.62 })
      out:node("sets variable,anchor=south west", { -0.36, 0.36 }, "$" .. top .. "$")
      out:node("sets variable,anchor=north east", { -0.28, 0.42 }, "$" .. table.concat(tex, "\\,", 1, nr) .. "$")
    else out:node("sets variable,anchor=east", { -0.05, 0.25 }, "$" .. top .. "$") end
  end
  if rest ~= "" then out:close() end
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
