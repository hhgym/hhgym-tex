-- hhgym-logic-diagram.lua -- Syntaxbaum, Entscheidungsbaum, Entscheidungsdiagramm (Bibliothek diagrams)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Entscheidungsdiagramm: gleiche Teildiagramme nur einmal, ueberfluessige Fragen fallen weg.
-- Jede Variable hat eine Zeile; eine Kante, die Zeilen ueberspringt, bekommt dort einen Platz.
local K = require("hhgym-base")
local S = require("hhgym-base-expr")
local M = require("hhgym-logic")
local tree = require("hhgym-logic-tree")
local max, abs = math.max, math.abs

local radius = 0.28

-- signals={A=1,B=0} -> Belegung c | nil
local function given(m, names)
  if type(m.signals) ~= "string" then return nil end
  local T, c = K.parse(m.signals).map, 0
  for i, s in ipairs(names) do
    if T[s] == nil then M.warn("signals: Wert von " .. s .. " fehlt") return nil end
    if T[s] == "1" or T[s] == true or T[s] == "w" or T[s] == "true" then c = c | 1 << (i - 1) end
  end
  return c
end

------------------------------------------------------------------------
-- 1. Syntaxbaum
------------------------------------------------------------------------
local function syntax(d, out)
  local m = d.m
  local subterms = K.bool(m.subterms, false)
  local signs = S.symbols[type(d.sym) == "table" and d.sym.base or d.sym]
  local function sign(o)
    local s = type(d.sym) == "table" and d.sym[o] or signs[o]
    if o == "not" then return s or "\\neg" end
    if s == "\\," then return "\\cdot" end
    return s or S.symbols.logic[o] or "\\setminus"
  end
  local function build(a)
    local leaf = not a[1]
    local s, w
    if leaf or subterms then
      s = S.tex(a, d.tex, d.nota, d.sym)
      w = tree.width(s) + 0.15
    else s, w = sign(a.op), 2 * radius end
    local style = leaf and "logic syntax variable" or subterms and "logic syntax subterm" or "logic syntax operator"
    if d.hide and not leaf then s = "" end
    local t = { lines = { { text = s, w = w, style = style } }, drop = 0.95 }
    if d.code and not d.hide then t.value = S.holds(a, d.code) and 1 or 0; t.lines[1].w = w + 0.4 end
    if a[1] then t.kids = { build(a[1]), a[2] and build(a[2]) } end
    if t.kids then for _, k in ipairs(t.kids) do if t.value then k.edge = k.value == 1 and "logic tree branch, logic edge on" or nil end end end
    return t
  end
  local t = build(d.ast)
  tree.place(t)
  tree.draw(out, t, 0, 0, -1, "")
  if d.code then
    local function values(k, x, y)
      if k.value then out:node("logic value", { x + k.lines[1].w / 2 - 0.08, y + 0.16 }, k.value) end
      for _, z in ipairs(k.kids or {}) do values(z, x + z.dx, y - 0.95) end
    end
    values(t, 0, 0)
  end
end

------------------------------------------------------------------------
-- 2. Entscheidungsbaum
------------------------------------------------------------------------
local function result(d, v) return d.hide and "" or v and "1" or "0" end
local function full(d, out)
  local n = #d.names
  local function build(i, c, on)
    if i > n then return { lines = { { text = result(d, d.t[c]), w = 0.5, style = "logic decision result" } } } end
    local t = { lines = { { text = d.tex[i], w = 2 * radius, style = "logic decision node" } }, drop = 1.05 }
    local bit = 1 << (i - 1)
    local on0, on1 = on and d.code & bit == 0, on and d.code & bit ~= 0
    t.kids = { build(i + 1, c, on0), build(i + 1, c | bit, on1) }
    t.kids[1].edge = "logic edge 0" .. (on0 and ", logic edge on" or "")
    t.kids[2].edge = "logic edge 1" .. (on1 and ", logic edge on" or "")
    if d.labels then t.kids[1].label, t.kids[2].label = "0", "1" end
    return t
  end
  local t = build(1, 0, d.code ~= nil)
  tree.place(t)
  tree.draw(out, t, 0, 0, -1, "")
end

------------------------------------------------------------------------
-- 3. Reduziertes Diagramm
------------------------------------------------------------------------
-- order[k] = Nummer der Variablen in Zeile k; Knoten { row=, [0]=, [1]= }, Enden { value= }
local function reduce(t, order)
  local n = #order
  local ends = { [true] = { value = true, row = n + 1 }, [false] = { value = false, row = n + 1 } }
  local index, all = {}, {}
  local ids, count = {}, 0
  local function id(x) if not ids[x] then count = count + 1; ids[x] = count end return ids[x] end
  local function build(k, c)
    if k > n then return ends[t[c]] end
    local lo, hi = build(k + 1, c), build(k + 1, c | 1 << (order[k] - 1))
    if lo == hi then return lo end
    local s = k .. ":" .. id(lo) .. ":" .. id(hi)
    if not index[s] then index[s] = { row = k, [0] = lo, [1] = hi }; all[#all + 1] = index[s] end
    return index[s]
  end
  return build(1, 0), all
end
local function best(t, n)
  local order, small, keep = {}, math.huge, nil
  local used = {}
  local function go(k)
    if k > n then
      local _, all = reduce(t, order)
      if #all < small then small = #all; keep = { table.unpack(order) } end
      return
    end
    for i = 1, n do
      if not used[i] then used[i] = true; order[k] = i; go(k + 1); used[i] = nil end
    end
  end
  go(1)
  return keep
end

-- Plaetze: rows[k] = Liste aus Knoten und Durchgaengen, jeweils mit up/down
local function arrange(root, n)
  local rows, seen, edges = {}, {}, {}
  for k = 1, n + 1 do rows[k] = {} end
  local function visit(x)
    if seen[x] then return end
    seen[x] = true
    x.up, x.down, x.w = {}, {}, radius
    table.insert(rows[x.row], x)
    if x.value ~= nil then return end
    for b = 0, 1 do
      local y = x[b]
      visit(y)
      local e, last = { from = x, to = y, bit = b, via = {} }, x
      for k = x.row + 1, y.row - 1 do
        local p = { row = k, pass = true, up = { last }, down = {}, w = 0.08 }
        table.insert(rows[k], p)
        last.down[#last.down + 1] = p
        e.via[#e.via + 1] = p
        last = p
      end
      last.down[#last.down + 1] = y
      y.up[#y.up + 1] = last
      edges[#edges + 1] = e
    end
  end
  visit(root)
  -- leere Zeilen (Variable kommt nicht vor) fallen weg
  local R = {}
  for k = 1, n + 1 do
    local real = false
    for _, x in ipairs(rows[k]) do real = real or not x.pass end
    if real then R[#R + 1] = rows[k]
    else for _, e in ipairs(edges) do for i = #e.via, 1, -1 do if e.via[i].row == k then table.remove(e.via, i) end end end end
  end
  if #R < n + 1 then     -- Nachbarn neu bestimmen
    for _, r in ipairs(R) do for _, x in ipairs(r) do x.up, x.down = {}, {} end end
    for _, e in ipairs(edges) do
      local last = e.from
      for _, p in ipairs(e.via) do last.down[#last.down + 1] = p; p.up[1] = last; last = p end
      last.down[#last.down + 1] = e.to
      e.to.up[#e.to.up + 1] = last
    end
  end
  for k, r in ipairs(R) do for i, x in ipairs(r) do x.level, x.pos = k, i end end
  local function crossings()
    local c = 0
    for k = 1, #R - 1 do
      local L = {}
      for _, x in ipairs(R[k]) do for _, y in ipairs(x.down) do L[#L + 1] = { x.pos, y.pos } end end
      for i = 1, #L do for j = i + 1, #L do if (L[i][1] - L[j][1]) * (L[i][2] - L[j][2]) < 0 then c = c + 1 end end end
    end
    return c
  end
  local function sweep(r, side)
    for _, x in ipairs(r) do
      local s = 0
      for _, y in ipairs(x[side]) do s = s + y.pos end
      x.key = #x[side] > 0 and s / #x[side] or x.pos
    end
    table.sort(r, function(a, b) if a.key ~= b.key then return a.key < b.key end return a.pos < b.pos end)
    for i, x in ipairs(r) do x.pos = i end
  end
  local least, keep = crossings(), nil
  local function store() keep = {} for k, r in ipairs(R) do keep[k] = { table.unpack(r) } end end
  store()
  for round = 1, 12 do
    if round % 2 == 1 then for k = 2, #R do sweep(R[k], "up") end else for k = #R - 1, 1, -1 do sweep(R[k], "down") end end
    local c = crossings()
    if c < least then least = c; store() end
  end
  R = keep
  for _, r in ipairs(R) do for i, x in ipairs(r) do x.pos = i end end
  -- waagerechte Lage: Mittel der Nachbarn mit Mindestabstand
  for _, r in ipairs(R) do
    local x = 0
    for i, p in ipairs(r) do
      if i > 1 then x = x + r[i - 1].w + p.w + 0.34 end
      p.x = x
    end
    for _, p in ipairs(r) do p.x = p.x - x / 2 end
  end
  local function settle(r, sides)
    local B = {}         -- Bloecke { summe, zahl, versatz }
    local offset = 0
    for i, p in ipairs(r) do
      if i > 1 then offset = offset + r[i - 1].w + p.w + 0.34 end
      p.offset = offset
      local s, c = 0, 0
      for _, side in ipairs(sides) do for _, y in ipairs(p[side]) do s = s + y.x; c = c + 1 end end
      local g = p.pass and 2 or 1
      B[#B + 1] = { s = ((c > 0 and s / c or p.x) - offset) * g, g = g, n = 1 }
      while #B > 1 and B[#B - 1].s / B[#B - 1].g > B[#B].s / B[#B].g do
        local b = table.remove(B)
        local a = B[#B]
        a.s, a.g, a.n = a.s + b.s, a.g + b.g, a.n + b.n
      end
    end
    local i = 0
    for _, b in ipairs(B) do for _ = 1, b.n do i = i + 1; r[i].x = b.s / b.g + r[i].offset end end
  end
  for _ = 1, 6 do
    for k = 2, #R do settle(R[k], { "up" }) end
    for k = #R - 1, 1, -1 do settle(R[k], { "down" }) end
    for k = 1, #R do settle(R[k], { "up", "down" }) end
  end
  -- Zeilenabstand waechst mit der Schraege, damit keine Kante einen Nachbarknoten streift
  local y = 0
  for k, r in ipairs(R) do
    if k > 1 then
      local wide = 0
      for _, p in ipairs(r) do for _, u in ipairs(p.up) do wide = max(wide, abs(p.x - u.x)) end end
      y = y - max(1.05, 0.42 * wide + 0.35)
    end
    for _, p in ipairs(r) do p.y = y end
  end
  return R, edges
end

local function reduced(d, out)
  local n = #d.names
  local order = {}
  for i = 1, n do order[i] = i end
  if d.m.order == "auto" then
    if n <= 6 then order = best(d.t, n) else M.warn("order=auto: hoechstens 6 Variablen") end
  elseif d.m.order ~= nil then M.warn("order=" .. tostring(d.m.order) .. " unbekannt; moeglich: auto. Die Reihenfolge gibt variables vor") end
  local root = reduce(d.t, order)
  local R, edges = arrange(root, n)
  local on = {}
  if d.code then
    local x = root
    while x.value == nil do
      local b = (d.code >> (order[x.row] - 1)) & 1
      on[x] = b
      x = x[b]
    end
  end
  for pass = 0, 1 do         -- hervorgehobene Kanten zuletzt
    for _, e in ipairs(edges) do
      local lit = on[e.from] == e.bit
      if lit == (pass == 1) then
        local T = { { e.from.x, e.from.y } }
        for _, p in ipairs(e.via) do
          T[#T + 1] = { p.x, p.y + 0.3 }
          T[#T + 1] = { p.x, p.y - 0.3 }
        end
        T[#T + 1] = { e.to.x, e.to.y }
        out:emit("\\begin{scope}[rounded corners=3pt]")
        out:poly("logic edge " .. e.bit .. (lit and ", logic edge on" or ""), T)
        out:emit("\\end{scope}")
        e.line = T
      end
    end
  end
  if d.labels then
    for _, e in ipairs(edges) do
      local p, z = e.line[1], e.line[2]
      local dx, dy = z[1] - p[1], z[2] - p[2]
      local l = math.sqrt(dx * dx + dy * dy)
      local s = math.min(0.5, (radius + 0.17) / l)
      out:node("logic edge label", { p[1] + s * dx, p[2] + s * dy }, tostring(e.bit))
    end
  end
  for _, r in ipairs(R) do
    for _, x in ipairs(r) do
      if x.value ~= nil then out:node("logic decision result", { x.x, x.y }, "$" .. (x.value and 1 or 0) .. "$")
      elseif not x.pass then out:node("logic decision node", { x.x, x.y }, d.hide and "" or "$" .. d.tex[order[x.row]] .. "$") end
      if not x.pass then out:track(x.x - radius, x.y - radius); out:track(x.x + radius, x.y + radius) end
    end
  end
end

local function run(q, out)
  local m = M.options(q, true)
  local names = M.variables(m, { q.expr })
  local n = #names
  local function stop(t) if t then M.warn(t) end out:node("red", { 0, 0 }, "??") end
  local most = q.kind == "tree" and 5 or q.kind == "reduced" and 10 or 16
  if n > most then return stop("hoechstens " .. most .. " Variablen, hier " .. n) end
  local t, a = M.read(q.expr, names, m.implicit)
  if not t then return stop() end
  local d = { m = m, names = names, t = t, ast = a, tex = M.shown(m, names), hide = M.hidden(m, q), labels = K.bool(m.labels, true) }
  d.nota, d.sym = M.look(m, q, q.expr)
  d.code = given(m, names)
  if q.kind == "syntax" then
    if not a then return stop("Ein Syntaxbaum braucht einen Ausdruck, keine Zeilennummern") end
    return syntax(d, out)
  end
  if q.kind == "tree" then return full(d, out) end
  return reduced(d, out)
end
return setmetatable({ reduce = reduce, arrange = arrange, best = best }, { __call = function(_, q, out) return run(q, out) end })
