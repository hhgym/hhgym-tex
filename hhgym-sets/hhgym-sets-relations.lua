-- hhgym-sets-relations.lua -- Bibliothek relations: Produkte, Relationen, Abbildungen,
-- Hasse-Diagramme, Potenzmenge, Intervalle (Zeichnen und Texte)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Rechnung: hhgym-base-relations.lua
local N = {}
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local M = require("hhgym-base-relations")
local S = require("hhgym-base-sets")
local T = require("hhgym-sets")
local items, mathy, filled = T.tools.items, T.tools.mathy, T.tools.filled
local warn = K.warner("hhgym-sets")
local trim, fmt = K.trim, K.fmt
local min, max, abs, floor, huge = math.min, math.max, math.abs, math.floor, math.huge
local out

------------------------------------------------------------------------
-- 1. Eingaben
------------------------------------------------------------------------
-- "A={1,2,3}, B=[0,1)" -> Liste {name=, raw=}; Klammern wie ]1;5] stoeren nicht
local function assignments(str)
  local L, pos = {}, {}
  str = str or ""
  local depth = 0
  local i = 1
  local start = true
  while i <= #str do
    local c = str:sub(i, i)
    if c == "{" then depth = depth + 1; start = false
    elseif c == "}" then depth = depth - 1; start = false
    elseif depth == 0 and (i == 1 or c == ",") then
      local a, name, b = str:match("^,?%s*()([%a\\][%w_\\{}']*)%s*=()", i)
      if a then pos[#pos + 1] = { from = i, name = name, value = b }; i = b - 1 end
    end
    i = i + 1
  end
  if #pos == 0 and trim(str) ~= "" then return { { name = "A", raw = trim(str), unnamed = true } } end
  for k, p in ipairs(pos) do
    L[k] = { name = p.name, raw = trim(str:sub(p.value, (pos[k + 1] and pos[k + 1].from or #str + 1) - 1)) }
  end
  return L
end
local function elements(raw)
  local d = raw:match("^{?%s*divisors%s*%(%s*(%d+)%s*%)%s*}?$") or raw:match("^{?%s*Teiler%s*%(%s*(%d+)%s*%)%s*}?$")
  if d then
    local L = {}
    for k = 1, tonumber(d) do if tonumber(d) % k == 0 then L[#L + 1] = tostring(k) end end
    return L
  end
  raw = raw:gsub("^\\{(.*)\\}$", "%1")
  local L, seen = {}, {}
  for _, e in ipairs(filled(items(K.stripbraces(raw)))) do
    if not seen[e] then seen[e] = true; L[#L + 1] = e end
  end
  return L
end
local function finite(str)
  local L = assignments(str)
  for _, s in ipairs(L) do s.items = elements(s.raw); s.n = #s.items end
  return L
end
local function shown(name) return name:match("^%a$") and "$" .. name .. "$" or name:match("^\\") and "$" .. name .. "$" or mathy(name) end
local function inner(s) local t = mathy(s) return t:match("^%$(.*)%$$") or (s:match("^\\") or s:match("[%^_]")) and s or "\\text{" .. s .. "}" end
-- geschaetzte Breite in cm
local function width(s)
  local t = s:gsub("\\[{}]", "x"):gsub("\\%a+%s*", "x"):gsub("[%${}\\,]", "")
  return 0.19 * (utf8.len(t) or #t)
end

local words = {
  de = { reflexive = "reflexiv", irreflexive = "irreflexiv", symmetric = "symmetrisch", antisymmetric = "antisymmetrisch",
    asymmetric = "asymmetrisch", transitive = "transitiv", total = "total", equivalence = "Äquivalenzrelation",
    order = "Ordnungsrelation", linear = "lineare Ordnung", strictorder = "strenge Ordnung",
    mapping = "Abbildung", injective = "injektiv", surjective = "surjektiv", bijective = "bijektiv",
    lefttotal = "linkstotal", unique = "rechtseindeutig", ["not"] = "nicht ", none = "keine ", sep = ";" },
  en = { reflexive = "reflexive", irreflexive = "irreflexive", symmetric = "symmetric", antisymmetric = "antisymmetric",
    asymmetric = "asymmetric", transitive = "transitive", total = "total", equivalence = "equivalence relation",
    order = "partial order", linear = "total order", strictorder = "strict order",
    mapping = "function", injective = "injective", surjective = "surjective", bijective = "bijective",
    lefttotal = "left-total", unique = "right-unique", ["not"] = "not ", none = "not a ", sep = "," },
}
local noun = { equivalence = true, order = true, linear = true, strictorder = true, mapping = true }
local alias = { reflexiv = "reflexive", irreflexiv = "irreflexive", symmetrisch = "symmetric", antisymmetrisch = "antisymmetric",
  asymmetrisch = "asymmetric", transitiv = "transitive", injektiv = "injective", surjektiv = "surjective", bijektiv = "bijective",
  ["function"] = "mapping", Abbildung = "mapping", equivalent = "equivalence" }
local homog = { reflexive = 1, irreflexive = 1, symmetric = 1, antisymmetric = 1, asymmetric = 1, transitive = 1, total = 1,
  equivalence = 1, order = 1, linear = 1, strictorder = 1 }
local mapp = { mapping = 1, injective = 1, surjective = 1, bijective = 1, lefttotal = 1, unique = 1 }
local function word(lg, k, yes)
  local w = words[lg] or words.en
  if yes then return w[k] end
  if noun[k] and lg == "en" then return (w[k]:match("^[aeiou]") and "not an " or "not a ") .. w[k] end
  return (noun[k] and w.none or w["not"]) .. w[k]
end

-- Relation(en) zu den Mengen lesen: "f ; g" ergibt eine Kette
local function chain(sets, rel)
  local L = finite(sets)
  if #L == 0 then return nil, "keine Menge angegeben" end
  local P = K.splittop(rel, ";")
  if #P == 1 and #L == 1 then L[2] = L[1] end
  while #L < #P + 1 do L[#L + 1] = L[#L] end
  local R = {}
  for k, p in ipairs(P) do
    local r, err = M.read(p, L[k].items, L[k + 1].items)
    if not r then return nil, err end
    R[k] = r
  end
  while #L > #R + 1 do L[#L] = nil end
  return L, R
end
-- Verkettung oder Umkehrung
local function modify(L, R, o)
  if o.compose then
    while #R > 1 do
      R[1] = M.compose(R[1], R[2], L[1].n, L[2].n, L[3].n)
      table.remove(R, 2); table.remove(L, 2)
    end
  end
  if o.inverse then
    local A, B = {}, {}
    for k = #L, 1, -1 do A[#A + 1] = L[k] end
    for k = #R, 1, -1 do B[#B + 1] = M.inverse(R[k], L[k].n, L[k + 1].n) end
    L, R = A, B
  end
  return L, R
end
local function same(A, B)
  if A == B then return true end
  if A.n ~= B.n then return false end
  for i, e in ipairs(A.items) do if B.items[i] ~= e then return false end end
  return true
end

------------------------------------------------------------------------
-- 2. Pruefen: was fehlt, was stoert
------------------------------------------------------------------------
-- -> ja/nein, add[i][j] (fehlende Paare), bad[i][j] (stoerende), badA[i], badB[j]
local function check(kind, r, n, m)
  local V = { add = M.empty(n), bad = M.empty(n), badA = {}, badB = {} }
  if homog[kind] then
    if n ~= m then return nil end
    local ok = M.properties(r, n)[kind]
    if ok then return true, V end
    if kind == "reflexive" or kind == "equivalence" or kind == "order" or kind == "linear" then
      for i = 1, n do if not r[i][i] then V.add[i][i] = true end end
    end
    if kind == "irreflexive" or kind == "asymmetric" or kind == "strictorder" then
      for i = 1, n do if r[i][i] then V.bad[i][i] = true end end
    end
    for i = 1, n do
      for j = 1, n do
        if (kind == "symmetric" or kind == "equivalence") and r[i][j] and not r[j][i] then V.add[j][i] = true end
        if (kind == "antisymmetric" or kind == "asymmetric" or kind == "order" or kind == "linear") and i ~= j and r[i][j] and r[j][i] then
          V.bad[i][j] = true
        end
        if (kind == "total" or kind == "linear") and i <= j and not r[i][j] and not r[j][i] then V.badA[i], V.badA[j] = true, true end
        if (kind == "transitive" or kind == "equivalence" or kind == "order" or kind == "linear" or kind == "strictorder") and r[i][j] then
          for k = 1, n do if r[j][k] and not r[i][k] then V.add[i][k] = true end end
        end
      end
    end
    return false, V
  elseif mapp[kind] then
    local p = M.mapping(r, n, m)
    if p[kind] then return true, V end
    for i = 1, n do
      local k = 0
      for j = 1, m do if r[i][j] then k = k + 1 end end
      if k == 0 and kind ~= "unique" then V.badA[i] = true end
      if k > 1 and kind ~= "lefttotal" then
        V.badA[i] = true
        for j = 1, m do if r[i][j] then V.bad[i][j] = true end end
      end
    end
    if p.mapping then
      for j = 1, m do
        if p.hits[j] == 0 and kind ~= "injective" then V.badB[j] = true end
        if p.hits[j] > 1 and kind ~= "surjective" then
          V.badB[j] = true
          for i = 1, n do if r[i][j] then V.bad[i][j] = true end end
        end
      end
    end
    return false, V
  end
end

------------------------------------------------------------------------
-- 3. Bilder von Relationen
------------------------------------------------------------------------
local known = D.set("display;check;text;closure;classes;inverse;compose;maps;blank;solution;entries;names;spacing;separation;pairs;mark;radius;labels;tree")
local function options(q)
  local o, rest = D.split(q.opts, known)
  for _, k in ipairs({ "inverse", "compose", "classes", "blank", "labels", "pairs", "solution" }) do o[k] = K.bool(o[k], false) end
  o.text = K.bool(o.text, true)
  o.lg = q.args[#q.args]
  o.empty = o.blank or o.solution and not q.solutions
  if o.empty and o.blank and not o.solution then o.check = nil end
  return o, rest
end
local function number(v, default) return v and v ~= true and K.eval(v) or default end
local function cat(...)      -- nil und false auslassen
  local t = {}
  for i = 1, select("#", ...) do local s = select(i, ...) if s and s ~= "" then t[#t + 1] = s end end
  return table.concat(t, ",")
end
-- Elemente nach Klassen faerben
local function classstyle(o, r, n, homogeneous)
  local st = {}
  if o.classes and homogeneous then
    if M.properties(r, n).equivalence then
      for c, L in ipairs(M.classes(r, n)) do for _, i in ipairs(L) do st[i] = "sets class,sets class " .. ((c - 1) % 7 + 1) end end
    else warn("classes: keine Aequivalenzrelation") end
  end
  return st
end
local function arrowstyle(V, r, i, j)
  if r[i][j] then return V and V.bad[i][j] and "sets arrow,sets wrong" or "sets arrow" end
  if V and V.add[i][j] then return "sets arrow,sets missing" end
end

local draw = {}
-- Pfeilbild: Mengen als Ovale nebeneinander
function draw.arrows(o, L, R, V)
  local h, gap = number(o.spacing, 0.7), number(o.separation, 2)
  local maxn = 0
  for _, s in ipairs(L) do maxn = max(maxn, s.n) end
  local x, X, A, ry = 0, {}, {}, {}
  for k, s in ipairs(L) do
    local w = 0
    for _, e in ipairs(s.items) do w = max(w, width(e)) end
    local lone = k > 1 and k < #L
    A[k] = lone and max(0.55, w / 2 + 0.3) or max(0.55, w / 2 + 0.5)
    ry[k] = (max(s.n, 1) - 1) * h / 2 * 1.12 + 0.62
    if k > 1 then x = x + A[k - 1] + gap + A[k] end
    X[k] = x
  end
  local tops = 0
  for k = 1, #L do tops = max(tops, ry[k]) end
  local names = o.names and items(o.names) or {}
  local function y(k, i) return (L[k].n - 1) * h / 2 - (i - 1) * h end
  -- Punkt: bei der ersten Menge rechts, bei der letzten links vom Namen
  local function dot(k) return X[k] + (k == 1 and #L > 1 and 0.22 or k == #L and #L > 1 and -0.22 or 0) end
  for k, s in ipairs(L) do
    out:emit("\\path[sets domain,sets domain " .. k .. "] " .. out:co({ X[k], 0 }) .. " ellipse[x radius=" .. fmt(A[k]) .. ",y radius=" .. fmt(ry[k]) .. "];")
    out:track(X[k] - A[k], -ry[k]); out:track(X[k] + A[k], ry[k])
    out:node("sets domain name", { X[k], ry[k] }, names[k] and mathy(names[k]) or shown(s.name))
  end
  if not o.empty then
    for k, r in ipairs(R) do
      for i = 1, L[k].n do
        for j = 1, L[k + 1].n do
          local st = arrowstyle(k == 1 and V or nil, r, i, j)
          if st then out:line(st, { dot(k), y(k, i) }, { dot(k + 1), y(k + 1, j) }) end
        end
      end
    end
  end
  local maps = o.maps and items(o.maps) or {}
  for k = 1, #R do
    if maps[k] then out:node("sets map name", { (X[k] + A[k] + X[k + 1] - A[k + 1]) / 2, min(tops, max(ry[k], ry[k + 1]) - 0.1) }, maps[k]:find("[\\^_]") and not maps[k]:find("%$") and "$" .. maps[k] .. "$" or mathy(maps[k])) end
  end
  for k, s in ipairs(L) do
    local st = k == 1 and classstyle(o, R[1], s.n, #R == 1 and same(L[1], L[2])) or {}
    for i, e in ipairs(s.items) do
      local bad = V and (k == 1 and V.badA[i] or k == 2 and V.badB[i]) and not o.empty
      local p = { dot(k), y(k, i) }
      out:node(cat("sets dot", bad and "sets wrong dot"), p)
      out:node(cat("sets item", k > 1 and k < #L and "above" or k == 1 and "left" or "right", bad and "sets wrong text", st[i]), p, mathy(e))
    end
  end
end

-- gerichteter Graph auf einer Menge
function draw.graph(o, L, R, V)
  local r, n = R[1], L[1].n
  if #R > 1 or not same(L[1], L[2]) then warn("display=graph braucht eine Relation auf einer Menge"); return draw.arrows(o, L, R, V) end
  local w = 0
  for _, e in ipairs(L[1].items) do w = max(w, width(e)) end
  local rad = number(o.radius, n == 1 and 0 or max(1.1, (max(w, 0.35) + 0.75) / 2 / math.sin(math.pi / max(n, 2))))
  local st = classstyle(o, r, n, true)
  local P, ang = {}, {}
  for i = 1, n do
    ang[i] = 90 - 360 * (i - 1) / n
    P[i] = { rad * math.cos(math.rad(ang[i])), rad * math.sin(math.rad(ang[i])) }
    out:node(cat("sets node", st[i], V and V.badA[i] and not o.empty and "sets wrong text"), P[i], mathy(L[1].items[i]))
    out.L[#out.L] = out.L[#out.L]:gsub("^\\node", function() return "\\node (sets-" .. i .. ")" end)
  end
  if o.empty then return end
  for i = 1, n do
    for j = 1, n do
      local s = arrowstyle(V, r, i, j)
      if s and i == j then
        out:emit("\\path[" .. s .. "] (sets-" .. i .. ") to[out=" .. fmt(ang[i] + 28) .. ",in=" .. fmt(ang[i] - 28) .. ",looseness=6] (sets-" .. i .. ");")
      elseif s then
        local both = arrowstyle(V, r, j, i)
        out:emit("\\path[" .. s .. "] (sets-" .. i .. ") to" .. (both and "[bend left=14]" or "") .. " (sets-" .. j .. ");")
      end
    end
  end
end

-- Matrix aus 0 und 1
function draw.matrix(o, L, R, V)
  local r, n, m = R[1], L[1].n, L[2].n
  local w = 0
  for _, e in ipairs(L[2].items) do w = max(w, width(e)) end
  local cw, h = max(0.55, w + 0.2), 0.55
  local mode = o.entries or "01"
  local st = classstyle(o, r, n, same(L[1], L[2]))
  local color = {}
  if next(st) then for i = 1, n do for j = 1, m do if r[i][j] then color[i * 1000 + j] = st[i] end end end end
  for i = 1, n do
    for j = 1, m do
      local x, y = (j - 1) * cw, -(i - 1) * h
      local bad, miss = V and V.bad[i][j] and not o.empty, V and V.add[i][j] and not o.empty
      if color[i * 1000 + j] and not o.empty then out:rect(color[i * 1000 + j], x, y - h, x + cw, y) end
      if bad or miss then out:rect("sets wrong cell", x, y - h, x + cw, y) end
      if not o.empty then
        local t = r[i][j] and (mode == "cross" and "$\\times$" or "$1$") or mode == "01" and "$0$" or nil
        if t then out:node(cat("sets entry", bad or miss and "sets wrong text" or nil), { x + cw / 2, y - h / 2 }, t) end
      end
    end
  end
  for i = 0, n do out:line("sets matrix grid", { 0, -i * h }, { m * cw, -i * h }) end
  for j = 0, m do out:line("sets matrix grid", { j * cw, 0 }, { j * cw, -n * h }) end
  for i = 1, n do out:node("sets item,left", { 0, -(i - 0.5) * h }, mathy(L[1].items[i])) end
  for j = 1, m do out:node("sets item,above", { (j - 0.5) * cw, 0 }, mathy(L[2].items[j])) end
end

-- Gitter: A waagerecht, B senkrecht
function draw.grid(o, L, R, V)
  local r, n, m = R[1], L[1].n, L[2].n
  local w = 0
  for i, e in ipairs(L[1].items) do w = max(w, width(e)) end
  local wb = 0
  for j, e in ipairs(L[2].items) do wb = max(wb, width(e)) end
  local sx, sy = max(0.7, w + 0.25), 0.7
  if o.pairs then sx = max(sx, w + wb + 0.75) end
  sx, sy = number(o.spacing, sx), number(o.spacing, sy)
  local names = o.names and items(o.names) or {}
  local st = classstyle(o, r, n, same(L[1], L[2]))
  for i = 1, n do out:line("sets grid line", { i * sx, 0 }, { i * sx, m * sy + 0.35 }) end
  for j = 1, m do out:line("sets grid line", { 0, j * sy }, { n * sx + 0.35, j * sy }) end
  out:line("sets axis", { 0, 0 }, { n * sx + 0.7, 0 })
  out:line("sets axis", { 0, 0 }, { 0, m * sy + 0.7 })
  for i, e in ipairs(L[1].items) do out:node("sets item,below", { i * sx, 0 }, mathy(e)) end
  for j, e in ipairs(L[2].items) do out:node("sets item,left", { 0, j * sy }, mathy(e)) end
  out:node("sets axis name,right", { n * sx + 0.7, 0 }, names[1] and mathy(names[1]) or shown(L[1].name))
  out:node("sets axis name,above", { 0, m * sy + 0.7 }, names[2] and mathy(names[2]) or shown(L[2].name))
  for i = 1, n do
    for j = 1, m do
      local p = { i * sx, j * sy }
      local bad, miss = V and V.bad[i][j], V and V.add[i][j]
      if o.empty or not r[i][j] and not miss then out:node("sets pair empty", p)
      else out:node(cat("sets pair", bad and "sets wrong dot", miss and "sets missing dot", st[i] and "sets class dot " .. st[i]:match("%d")), p) end
      if o.pairs and not o.empty and r[i][j] then
        out:node("sets pair label", p, "$(" .. inner(L[1].items[i]) .. "," .. inner(L[2].items[j]) .. ")$")
      end
    end
  end
end

local function relation(q, default)
  local o, rest = options(q)
  local L, R = chain(q.args[1], q.args[2])
  out:open(rest)
  if not L then
    warn(R); out:node("text=red,font=\\small", { 0, 0 }, "??"); out:close(); return
  end
  L, R = modify(L, R, o)
  local homogeneous = #R == 1 and same(L[1], L[2])
  local V
  if o.closure and homogeneous then
    local c = M.closure(R[1], L[1].n, o.closure)
    V = { add = M.empty(L[1].n), bad = M.empty(L[1].n), badA = {}, badB = {}, closure = true }
    for i = 1, L[1].n do for j = 1, L[1].n do if c[i][j] and not R[1][i][j] then V.add[i][j] = true end end end
  elseif o.closure then warn("closure braucht eine Relation auf einer Menge") end
  local text
  if o.check and o.check ~= true then
    local T0, all = {}, nil
    for _, k in ipairs(items(o.check)) do
      k = alias[k] or k
      local ok, v
      if words.en[k] and #R == 1 then ok, v = check(k, R[1], L[1].n, L[2].n) end
      if ok == nil then warn("check=" .. k .. " ist hier nicht moeglich")
      else
        T0[#T0 + 1] = word(o.lg, k, ok)
        if not all then all = v
        else
          for i = 1, L[1].n do
            for j = 1, L[2].n do all.add[i][j] = all.add[i][j] or v.add[i][j]; all.bad[i][j] = all.bad[i][j] or v.bad[i][j] end
            all.badA[i] = all.badA[i] or v.badA[i]
          end
          for j = 1, L[2].n do all.badB[j] = all.badB[j] or v.badB[j] end
        end
      end
    end
    V = all or V
    if o.text and #T0 > 0 then text = table.concat(T0, ", ") end
  end
  local kind = o.display or default or homogeneous and "graph" or "arrows"
  if not draw[kind] then warn("display=" .. tostring(kind) .. " unbekannt"); kind = "arrows" end
  if #R > 1 and kind ~= "arrows" then warn("eine Kette gibt es nur als Pfeilbild"); kind = "arrows" end
  -- V.closure: neue Pfeile nicht als Fehler zeigen
  if V and V.closure then out:emit("\\tikzset{sets missing/.style={sets added},sets missing dot/.style={sets added dot},sets wrong cell/.style={sets added cell},sets wrong text/.style={sets added text}}") end
  out:open("local bounding box=sets-box")
  draw[kind](o, L, R, V)
  out:close()
  if text and not o.empty then
    out:emit("\\node[sets caption] at (sets-box.south) {" .. text .. "};")
  end
  out:close()
end

------------------------------------------------------------------------
-- 4. Hasse-Diagramme
------------------------------------------------------------------------
-- Reihenfolge in den Stufen: wenig Kreuzungen, keine Linie durch einen Knoten
local function arrange(n, E, level, size)
  local rows, top = {}, 0
  for i = 1, n do local l = level[i]; rows[l] = rows[l] or {}; table.insert(rows[l], i); top = max(top, l) end
  local X = {}
  local function place(l) local r = rows[l] for k, i in ipairs(r) do X[i] = (k - (#r + 1) / 2) * size end end
  for l = 0, top do place(l) end
  local function through(e, i)
    local a, b = e[1], e[2]
    if level[i] <= level[a] or level[i] >= level[b] then return false end
    local x = X[a] + (X[b] - X[a]) * (level[i] - level[a]) / (level[b] - level[a])
    return abs(x - X[i]) < 0.32 * size
  end
  local function cost()
    local c = 0
    for k, e in ipairs(E) do
      c = c + 0.05 * abs(X[e[1]] - X[e[2]]) / size
      for i = 1, n do if through(e, i) then c = c + 5 end end
      for h = k + 1, #E do
        local f = E[h]
        local lo, hi = max(level[e[1]], level[f[1]]), min(level[e[2]], level[f[2]])
        if lo < hi then
          local function at(g, l) return X[g[1]] + (X[g[2]] - X[g[1]]) * (l - level[g[1]]) / (level[g[2]] - level[g[1]]) end
          local d1, d2 = at(e, lo) - at(f, lo), at(e, hi) - at(f, hi)
          if d1 * d2 < -1e-9 then c = c + 1 elseif abs(d1) + abs(d2) < 1e-9 then c = c + 5 end
        end
      end
    end
    return c
  end
  if n <= 40 then
    local best = cost()
    for _ = 1, 12 do
      local better = false
      for l = 0, top do
        local r = rows[l]
        for a = 1, #r do
          for b = a + 1, #r do
            r[a], r[b] = r[b], r[a]; place(l)
            local c = cost()
            if c < best - 1e-9 then best, better = c, true else r[a], r[b] = r[b], r[a]; place(l) end
          end
        end
      end
      if not better then break end
    end
  end
  return X, through, top
end
local function subsets(L)
  local n, t = #L, {}
  for c = 0, (1 << n) - 1 do
    local e = {}
    for i = 1, n do if c >> (i - 1) & 1 == 1 then e[#e + 1] = L[i] end end
    t[#t + 1] = { code = c, e = e }
  end
  -- nach Anzahl, dann wie im Woerterbuch
  table.sort(t, function(a, b)
    if #a.e ~= #b.e then return #a.e < #b.e end
    for i = 1, n do
      local p, q = a.code >> (i - 1) & 1, b.code >> (i - 1) & 1
      if p ~= q then return p > q end
    end
    return false
  end)
  return t
end
local function settex(e)
  if #e == 0 then return "\\emptyset" end
  local t = {}
  for i, x in ipairs(e) do t[i] = inner(x) end
  return "\\{" .. table.concat(t, ",") .. "\\}"
end
local function plain(s) return (s:gsub("[%s\\{}]", "")) end
local function hasse(o, names, texts, r, order)
  local n = #texts
  local E, level = M.hasse(r, n)
  local w = 0
  for _, t in ipairs(texts) do w = max(w, width(t)) end
  local size, h = number(o.separation, max(1, w + 0.45)), number(o.spacing, 1.1)
  local X, through = nil, nil
  if order then     -- Potenzmenge: Reihenfolge steht fest
    X = {}
    local cnt, at = {}, {}
    for i = 1, n do cnt[level[i]] = (cnt[level[i]] or 0) + 1 end
    for i = 1, n do local l = level[i]; at[l] = (at[l] or 0) + 1; X[i] = (at[l] - (cnt[l] + 1) / 2) * size end
  else X, through = arrange(n, E, level, size) end
  local marked = {}
  for _, e in ipairs(items(o.mark)) do marked[plain(e)] = true end
  for i = 1, n do
    out:node(cat("sets node", "sets hasse node", marked[plain(names[i])] and not o.empty and "sets marked", o.empty and "sets blank node"), { X[i], level[i] * h }, o.empty and "\\phantom{" .. texts[i] .. "}" or texts[i])
    out.L[#out.L] = out.L[#out.L]:gsub("^\\node", function() return "\\node (sets-" .. i .. ")" end)
  end
  for _, e in ipairs(E) do
    local bend = ""
    if through then for i = 1, n do if through(e, i) then bend = X[e[2]] >= X[e[1]] and "[bend left=30]" or "[bend right=30]" end end end
    out:emit("\\path[sets hasse line] (sets-" .. e[1] .. ") to" .. bend .. " (sets-" .. e[2] .. ");")
  end
end

local cmd = {}
function cmd.relation(q) relation(q) end
function cmd.mapping(q) relation(q, "arrows") end
function cmd.hasse(q)
  local o, rest = options(q)
  local L, R = chain(q.args[1], q.args[2])
  out:open(rest)
  if not L then warn(R); out:node("text=red,font=\\small", { 0, 0 }, "??"); out:close(); return end
  local n = L[1].n
  -- auch Nachbarpaare oder strenge Ordnungen duerfen angegeben werden
  local r = M.closure(R[1], n, "order")
  if not M.properties(r, n).order then
    warn("setsHasse: keine Ordnung (Kreis)"); out:node("text=red,font=\\small", { 0, 0 }, "??"); out:close(); return
  end
  local t = {}
  for i, e in ipairs(L[1].items) do t[i] = mathy(e) end
  hasse(o, L[1].items, t, r)
  out:close()
end
function cmd.powerset(q)
  local o, rest = options(q)
  local L = finite(q.args[1])[1] or { items = {}, n = 0 }
  out:open(rest)
  local e = L.items
  if #e > 5 then warn("Potenzmenge: hoechstens 5 Elemente im Bild"); e = { e[1], e[2], e[3], e[4], e[5] } end
  local t = subsets(e)
  local r, names, texts = M.empty(#t), {}, {}
  for i, a in ipairs(t) do
    for j, b in ipairs(t) do if a.code & b.code == a.code then r[i][j] = true end end
    names[i], texts[i] = table.concat(a.e, ","), "$" .. settex(a.e) .. "$"
    if #a.e == 0 then names[i] = "emptyset" end
  end
  hasse(o, names, texts, r, true)
  out:close()
end

------------------------------------------------------------------------
-- 5. Produkte
------------------------------------------------------------------------
local function isinterval(raw) return raw:match("^[%[%]%(]") or raw:match("^\\left") or raw:match("^\\mathbb") or raw == "R" end
local function pieces(raw)
  if isinterval(raw) then return M.interval(raw) end
  return M.interval("{" .. table.concat(elements(raw), ",") .. "}")
end
local function label(x, text)
  if text then return "$" .. text:gsub("%f[%a\\]sqrt(%b())", function(a) return "\\sqrt{" .. a:sub(2, -2) .. "}" end)
    :gsub("%f[%a\\]pi%f[%A]", "\\pi "):gsub("%*", "\\cdot ") .. "$" end
  return "$" .. fmt(x, 4) .. "$"
end
function cmd.product(q)
  local L = assignments(q.args[1])
  if #L == 1 then L[2] = L[1] end
  if #L < 2 then warn("setsProduct braucht zwei Mengen"); return end
  if not (isinterval(L[1].raw) or isinterval(L[2].raw)) then
    q.args[2] = "true"
    -- ganzes Produkt: jedes Paar
    local o, rest = options(q)
    local F = finite(q.args[1])
    if #F == 1 then F[2] = F[1] end
    local r = M.empty(F[1].n)
    for i = 1, F[1].n do for j = 1, F[2].n do r[i][j] = true end end
    local kind = o.display or "grid"
    if kind == "graph" or not draw[kind] then warn("setsProduct: display=" .. tostring(kind) .. " unbekannt"); kind = "grid" end
    out:open(rest); draw[kind](o, { F[1], F[2] }, { r }); out:close()
    return
  end
  -- mit Intervallen: Rechtecke, Strecken und Punkte im Achsenkreuz
  local o, rest = options(q)
  local I, lo, hi, err = {}, {}, {}, nil
  for k = 1, 2 do
    I[k], err = pieces(L[k].raw)
    if not I[k] then warn(err); return end
    lo[k], hi[k] = 0, 0
    for _, p in ipairs(I[k]) do
      if p.a > -huge then lo[k] = min(lo[k], p.a); hi[k] = max(hi[k], p.a) end
      if p.b < huge then lo[k] = min(lo[k], p.b); hi[k] = max(hi[k], p.b) end
    end
    for _, p in ipairs(I[k]) do
      if p.a == -huge then lo[k] = lo[k] - 1 end
      if p.b == huge then hi[k] = hi[k] + 1 end
    end
  end
  out:open(rest)
  local f = number(o.spacing, min(1, 5 / max(hi[1] - lo[1], hi[2] - lo[2], 1)))
  local g = 0.45
  local function cut(k, v) return v == -huge and lo[k] * f - g or v == huge and hi[k] * f + g or v * f end
  if not o.empty then
    for _, p in ipairs(I[1]) do
      for _, s in ipairs(I[2]) do
        local x1, x2, y1, y2 = cut(1, p.a), cut(1, p.b), cut(2, s.a), cut(2, s.b)
        local px, py = p.a == p.b, s.a == s.b
        if px and py then out:node("sets pair", { x1, y1 })
        elseif px or py then
          out:line("sets product edge", { x1, y1 }, { x2, y2 })
          for _, e in ipairs({ { x1, y1, px and s.a or p.a, px and s.ca or py and p.ca }, { x2, y2, px and s.b or p.b, px and s.cb or py and p.cb } }) do
            if abs(e[3]) < huge then out:node(e[4] and "color=setscolor,sets end closed" or "color=setscolor,sets end open", { e[1], e[2] }) end
          end
        else
          out:rect("sets product", x1, y1, x2, y2)
          if p.a > -huge then out:line(p.ca and "sets product edge" or "sets product open", { x1, y1 }, { x1, y2 }) end
          if p.b < huge then out:line(p.cb and "sets product edge" or "sets product open", { x2, y1 }, { x2, y2 }) end
          if s.a > -huge then out:line(s.ca and "sets product edge" or "sets product open", { x1, y1 }, { x2, y1 }) end
          if s.b < huge then out:line(s.cb and "sets product edge" or "sets product open", { x1, y2 }, { x2, y2 }) end
        end
      end
    end
  end
  local names = o.names and items(o.names) or {}
  out:line("sets axis", { lo[1] * f - 0.6, 0 }, { hi[1] * f + 0.8, 0 })
  out:line("sets axis", { 0, lo[2] * f - 0.6 }, { 0, hi[2] * f + 0.8 })
  out:node("sets axis name,right", { hi[1] * f + 0.8, 0 }, names[1] and mathy(names[1]) or shown(L[1].name))
  out:node("sets axis name,above", { 0, hi[2] * f + 0.8 }, names[2] and mathy(names[2]) or shown(L[2].name))
  for k = 1, 2 do
    local seen = {}
    for _, p in ipairs(I[k]) do
      for _, e in ipairs({ { p.a, p.ta }, { p.b, p.tb } }) do
        if abs(e[1]) < huge and not seen[e[1]] then
          seen[e[1]] = true
          local v = e[1] * f
          if k == 1 then
            out:line("sets tick", { v, -0.08 }, { v, 0.08 })
            out:node("sets item," .. (v == 0 and "below left" or "below"), { v, 0 }, label(e[1], e[2]))
          elseif not (v == 0 and lo[1] <= 0 and (function() for _, z in ipairs(I[1]) do if z.a == 0 or z.b == 0 then return true end end end)()) then
            out:line("sets tick", { -0.08, v }, { 0.08, v })
            out:node("sets item,left", { 0, v }, label(e[1], e[2]))
          end
        end
      end
    end
  end
  out:close()
end

------------------------------------------------------------------------
-- 6. Intervalle auf der Zahlengeraden
------------------------------------------------------------------------
local function readall(str)
  local L, names, list = assignments(str), {}, {}
  for k, s in ipairs(L) do
    local I, err = pieces(s.raw)
    if not I then return nil, err end
    names[k], list[k] = s.name, I
  end
  if #L == 0 then return nil, "kein Intervall angegeben" end
  return L, names, list
end
local function evaluate(names, Z, expr)
  local ast, err = S.parse(expr, names)
  if not ast then warn(err or expr) return nil end
  return M.combine(Z, function(c) return S.holds(ast, c) end), ast
end
local function interval_tex(P, text, o)
  if #P == 0 then return "\\emptyset" end
  local sep = o.sep
  local t, pts = {}, {}
  local function flush() if #pts > 0 then t[#t + 1] = "\\{" .. table.concat(pts, sep .. "\\,") .. "\\}"; pts = {} end end
  local function num(x)
    if x == huge then return "\\infty" elseif x == -huge then return "-\\infty" end
    return label(x, text[x]):sub(2, -2)
  end
  local round = o.brackets ~= "outward"
  if #P == 1 and P[1].a == -huge and P[1].b == huge then return "\\mathbb{R}" end
  for _, p in ipairs(P) do
    if p.a == p.b then pts[#pts + 1] = num(p.a)
    else
      flush()
      t[#t + 1] = "\\mathopen{" .. (p.ca and "[" or round and "(" or "]") .. "}" .. num(p.a) .. sep .. "\\," .. num(p.b) ..
        "\\mathclose{" .. (p.cb and "]" or round and ")" or "[") .. "}"
    end
  end
  flush()
  return table.concat(t, "\\cup ")
end
local iknown = D.set("show;domain;ends;brackets;separator;spacing;blank;solution;labels;ticks;unit;text;axis")
local function istyle(o, lg)
  return { brackets = o.brackets, sep = o.separator == "comma" and "," or o.separator == "semicolon" and ";" or (lg == "de" and ";" or ",") }
end
function cmd.interval(q)
  local o, rest = D.split(q.opts, iknown)
  local lg = q.args[#q.args]
  local L, names, list = readall(q.args[1])
  out:open(rest)
  if not L then warn(names); out:node("text=red", { 0, 0 }, "??"); out:close(); return end
  local empty = K.bool(o.blank, false) or K.bool(o.solution, false) and not q.solutions
  local Z = M.line(list)
  local st = istyle(o, lg)
  local rows = {}
  for k, I in ipairs(list) do
    rows[k] = { P = M.combine(Z, function(c) return c >> (k - 1) & 1 == 1 end), name = L[k].unnamed and "" or shown(names[k]), color = "sets interval " .. ((k - 1) % 7 + 1) }
  end
  for _, e in ipairs(K.splittop(o.show or "")) do
    e = K.stripbraces(e)
    if e ~= "" then
      local P, ast = evaluate(names, Z, e)
      if P then
        rows[#rows + 1] = { P = P, name = "$" .. S.tex(ast, names, q.args[2]) .. "$", color = "sets interval result", result = true }
      end
    end
  end
  -- Ausschnitt
  local a, b = Z.P[1] or 0, Z.P[#Z.P] or 0
  if o.domain then
    local p = K.splittop(o.domain, ":")
    a, b = K.eval(p[1]) or a, K.eval(p[2]) or b
  else local d = max(b - a, 1); a, b = a - 0.18 * d, b + 0.18 * d end
  local f = number(o.unit, 7 / (b - a))
  local h = number(o.spacing, 0.55)
  local x1, x2 = a * f, b * f
  local n = #rows
  local ends = o.ends or "dots"
  -- Hilfslinien an den Grenzen
  if n > 1 and not empty then
    for _, x in ipairs(Z.P) do if x > a and x < b then out:line("sets interval guide", { x * f, 0 }, { x * f, n * h }) end end
  end
  out:line("sets number line", { x1, 0 }, { x2 + 0.2, 0 })
  for k, w in ipairs(rows) do
    local y = (n - k + 1) * h
    if n == 1 then y = 0 end
    if w.name ~= "" then out:node("sets interval name", { x1 - 0.1, y }, w.name) end
    if not (empty and (w.result or K.bool(o.blank, false))) then
      if #w.P == 0 then out:node("sets interval empty", { (x1 + x2) / 2, y }, "$\\emptyset$") end
      for _, p in ipairs(w.P) do
        local u, v = max(p.a, a) * f, min(p.b, b) * f
        if v > u then
          -- offene Enden: Linie laeuft ueber den Ausschnitt hinaus
          out:line("sets interval," .. w.color .. (p.a == -huge and p.b == huge and ",sets interval both" or p.a == -huge and ",sets interval left" or p.b == huge and ",sets interval right" or ""), { u, y }, { v, y })
        end
        for _, e in ipairs({ { p.a, p.ca, true }, { p.b, p.cb, false } }) do
          if e[1] >= a and e[1] <= b and (p.a < p.b or e[3]) then
            if ends == "brackets" and p.a < p.b then
              local round = o.brackets ~= "outward"
              local c = e[2] and (e[3] and "[" or "]") or round and (e[3] and "(" or ")") or (e[3] and "]" or "[")
              out:node(w.color .. ",sets bracket", { e[1] * f, y }, "$" .. c .. "$")
            else out:node(w.color .. (e[2] and ",sets end closed" or ",sets end open"), { e[1] * f, y }) end
          end
        end
      end
    elseif n > 1 then out:line("sets interval blank", { x1, y }, { x2, y }) end
  end
  -- Beschriftung der Achse
  if o.ticks then
    for _, t in ipairs(filled(items(o.ticks))) do
      local x = K.eval(t)
      if x and x >= a and x <= b then out:line("sets tick", { x * f, -0.08 }, { x * f, 0.08 }); out:node("sets item,below=2pt", { x * f, 0 }, label(x, t)) end
    end
  elseif not K.bool(o.blank, false) then
    for _, x in ipairs(Z.P) do
      if x >= a and x <= b then out:line("sets tick", { x * f, -0.08 }, { x * f, 0.08 }); out:node("sets item,below=2pt", { x * f, 0 }, label(x, Z.text[x])) end
    end
  end
  out:close()
end

------------------------------------------------------------------------
-- 7. Aufruf und Texte
------------------------------------------------------------------------
function N.run(q)
  out = D.output("sets")
  local ok, err = xpcall(function() cmd[q.cmd:sub(5)](q) end, debug.traceback)
  if not ok then warn("interner Fehler bei " .. q.cmd .. ": " .. tostring(err)); out = D.output("sets") end
  out:write(q)
end

local function fail(err) warn(err) return "\\text{??}" end
-- Paare einer Relation bzw. Tupel des Produkts als Text
function N.pairs(sets, rel)
  local t = {}
  if trim(rel) == "" then
    local L = finite(sets)
    if #L == 1 then L[2] = L[1] end
    local total = 1
    for _, s in ipairs(L) do total = total * s.n end
    if total > 1000 then return fail("setsPairs: mehr als 1000 Paare") end
    local function go(k, s)
      if k > #L then t[#t + 1] = "(" .. s .. ")" return end
      for _, e in ipairs(L[k].items) do go(k + 1, s .. (k > 1 and "," or "") .. inner(e)) end
    end
    if #L > 0 then go(1, "") end
  else
    local L, R = chain(sets, rel)
    if not L then return fail(R) end
    L, R = modify(L, R, { compose = true })
    for i = 1, L[1].n do for j = 1, L[2].n do if R[1][i][j] then t[#t + 1] = "(" .. inner(L[1].items[i]) .. "," .. inner(L[2].items[j]) .. ")" end end end
  end
  return #t == 0 and "\\emptyset" or "\\{" .. table.concat(t, ",\\allowbreak ") .. "\\}"
end
function N.count(sets, rel)
  if trim(rel) == "" then
    local L, t = finite(sets), 1
    for _, s in ipairs(L) do t = t * s.n end
    return tostring(#L == 1 and t * t or t)
  end
  local L, R = chain(sets, rel)
  if not L then return fail(R) end
  L, R = modify(L, R, { compose = true })
  local t = 0
  for i = 1, L[1].n do for _ in pairs(R[1][i]) do t = t + 1 end end
  return tostring(t)
end
function N.classes(sets, rel)
  local L, R = chain(sets, rel)
  if not L then return fail(R) end
  if not same(L[1], L[2]) or not M.properties(R[1], L[1].n).equivalence then return fail("setsClasses: keine Aequivalenzrelation") end
  local t = {}
  for _, c in ipairs(M.classes(R[1], L[1].n)) do
    local e = {}
    for i, k in ipairs(c) do e[i] = L[1].items[k] end
    t[#t + 1] = settex(e)
  end
  return "\\{" .. table.concat(t, ",\\allowbreak ") .. "\\}"
end
function N.powerset(set)
  local L = finite(set)[1]
  local e = L and L.items or {}
  if #e > 7 then return fail("setsPowersetList: hoechstens 7 Elemente") end
  local t = {}
  for _, s in ipairs(subsets(e)) do t[#t + 1] = settex(s.e) end
  return "\\{" .. table.concat(t, ",\\allowbreak ") .. "\\}"
end
-- alle zutreffenden Eigenschaften
function N.properties(sets, rel, lg)
  local L, R = chain(sets, rel)
  if not L then return fail(R) end
  L, R = modify(L, R, { compose = true })
  local t = {}
  local function add(p, keys) for _, k in ipairs(keys) do if p[k] then t[#t + 1] = word(lg, k, true) end end end
  if same(L[1], L[2]) then
    add(M.properties(R[1], L[1].n), { "reflexive", "irreflexive", "symmetric", "antisymmetric", "transitive", "total", "equivalence", "order", "strictorder" })
  end
  add(M.mapping(R[1], L[1].n, L[2].n), { "mapping", "injective", "surjective", "bijective" })
  return #t == 0 and "--" or table.concat(t, ", ")
end
function N.has(prop, sets, rel)
  local L, R = chain(sets, rel)
  if not L then fail(R) return "0" end
  L, R = modify(L, R, { compose = true })
  prop = trim(prop)
  prop = alias[prop] or prop
  local p
  if homog[prop] then p = same(L[1], L[2]) and M.properties(R[1], L[1].n) or {}
  elseif mapp[prop] then p = M.mapping(R[1], L[1].n, L[2].n)
  else warn("Eigenschaft '" .. prop .. "' unbekannt") p = {} end
  return p[prop] and "1" or "0"
end
function N.interval(sets, expr, opts, lg)
  local L, names, list = readall(sets)
  if not L then return fail(names) end
  local Z = M.line(list)
  if trim(expr) == "" then expr = names[1] end
  local P = evaluate(names, Z, expr)
  if not P then return "\\text{??}" end
  return interval_tex(P, Z.text, istyle(K.parse(opts).map, lg))
end

return N
