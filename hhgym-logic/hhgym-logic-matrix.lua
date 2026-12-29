-- hhgym-logic-matrix.lua -- Aussage ueber ein Praedikat mit zwei bis vier Stellen als Matrix (Bibliothek predicates)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Spalte = erstes, Zeile = zweites Argument des Praedikats, das dritte zaehlt die Matrizen (nebeneinander
-- oder mit layout=stack uebereinander), das vierte die Blockzeilen. columns, rows und layers nennen
-- die Variablen der Achsen und aendern so die Reihenfolge.
local K = require("hhgym-base")
local Q = require("hhgym-logic-calc-predicates")
local M = require("hhgym-logic")
local P = require("hhgym-logic-predicates")
local width = require("hhgym-logic-tree").width
local warn = M.warn

local parts = { matrix = true, formula = true, description = true, caption = true }

-- typische unter den kleinsten Belegungen: moeglichst wenige staerkere Aussagen zufaellig wahr
local function typical(L, n, variant, D)
  local T = {}
  for i, m in ipairs(L) do
    local score = 0
    local function f(x, y) return m[(x - 1) * n + y] end
    for k = 1, 8 do
      local e = P.catalog[k]
      e.ast = e.ast or Q.parse(e[1])
      if Q.holds(e.ast, D, { H = f }) then score = score + 1 end
    end
    T[i] = { m = m, score = score, i = i }
  end
  table.sort(T, function(a, b) if a.score ~= b.score then return a.score < b.score end return a.i < b.i end)
  return T[(variant - 1) % #T + 1].m
end

-- drei und vier Stellen: moeglichst verschiedene Werte auf jeder Achse, wenig auf der Diagonale
local function spread(L, variant, arity, n)
  local T = {}
  for i, m in ipairs(L) do
    local seen, score = {}, 0
    for key in pairs(m) do
      local k, X = key - 1, {}
      for p = arity, 1, -1 do
        X[p] = k % n
        k = k // n
        if not seen[p .. ":" .. X[p]] then seen[p .. ":" .. X[p]] = true; score = score - 1 end
      end
      if X[1] == X[2] then score = score + 1 end
    end
    T[i] = { m = m, score = score, i = i }
  end
  table.sort(T, function(a, b) if a.score ~= b.score then return a.score < b.score end return a.i < b.i end)
  return T[(variant - 1) % #T + 1].m
end

local function matrix(q, out)
  local m = M.options(q, true)
  local function stop(t)
    if t then warn("logicMatrix: " .. t) end
    out:coordinate("logic matrix", { 0, 0 })
    out:node("red", { 0, 0 }, "??")
  end
  local a = P.parse(q.expr)
  if not a then return stop() end
  local D = P.domain(m)
  local U, index = Q.universe(D)
  local n = #U
  -- Praedikat und Variablen; seen[k]: Eintraege der Stelle k
  local pred, arity, seen = nil, nil, {}
  for _, x in ipairs(Q.atoms(a)) do
    if #x.args < 2 or #x.args > 4 then return stop("Das Praedikat " .. x.name .. " braucht zwei bis vier Argumente") end
    if pred and (pred ~= x.name or arity ~= #x.args) then return stop("nur ein Praedikat ist moeglich, nicht " .. pred .. " und " .. x.name) end
    pred, arity = x.name, #x.args
    for k = 1, arity do
      seen[k] = seen[k] or {}
      if not seen[k][x.args[k]] then seen[k][x.args[k]] = true; seen[k][#seen[k] + 1] = x.args[k] end
    end
  end
  if not pred then return stop("Die Aussage enthaelt kein Praedikat wie H(s,k)") end
  -- order[Achse] = Stelle; Achsen: Spalte, Zeile, Matrix (Blockspalte), Blockzeile
  local order, taken = {}, {}
  for k, o in ipairs({ "columns", "rows", "layers" }) do
    if type(m[o]) == "string" and k <= arity then
      for p = 1, arity do if seen[p][m[o]] and not order[k] and not taken[p] then order[k] = p; taken[p] = true end end
      if not order[k] then warn("logicMatrix: " .. o .. "=" .. m[o] .. " kommt in der Aussage nicht vor") end
    end
  end
  for k = 1, arity do
    if not order[k] then for p = 1, arity do if not taken[p] then order[k] = p; taken[p] = true break end end end
  end
  -- Bereich jeder Achse: Bereiche der Variablen und feste Elemente
  local ranges = {}
  local function collect(x)
    if x.v then ranges[x.v] = Q.range(D, x) or D end
    if x.cond then collect(x.cond) end
    if x.op ~= "cmp" and x.op ~= "atom" then for i = 1, 2 do if x[i] then collect(x[i]) end end end
  end
  collect(a)
  local axis = {}
  for k = 1, arity do
    local L, have = {}, {}
    local function add(x) if not have[x] then L[#L + 1] = x; have[x] = true end end
    for _, v in ipairs(seen[order[k]]) do if ranges[v] then for _, x in ipairs(ranges[v]) do add(x) end end end
    for _, v in ipairs(seen[order[k]]) do
      if not ranges[v] then
        if D.of or not index[v] then add(v) else for _, x in ipairs(D) do add(x) end end
      end
    end
    axis[k] = L
    if #L > 10 then return stop("hoechstens 10 Elemente") end
  end
  -- Fuellung F[Q.key(n, Stellen)]
  local F, wrong
  if type(m.fill) == "string" then
    local T = P.tuples(m.fill, D)
    if not T then return stop() end
    F = {}
    for _, x in pairs(T) do
      if #x ~= arity then return stop(arity == 2 and "fill braucht Paare wie (a,b)" or "fill braucht Eintraege mit " .. arity .. " Stellen") end
      F[Q.key(n, x)] = true
    end
    local rel = { [pred] = function(...) return F[Q.key(n, { ... })] or false end }
    local ok, err = Q.holds(a, D, rel)
    if ok == nil then return stop(err) end
    if not ok then
      wrong = true
      local why = ""
      if a.op == "forall" and ranges[a.v] then      -- ein Element, das die Aussage verletzt
        for _, x in ipairs(ranges[a.v]) do
          local b = { op = "forall", v = a.v, set = a.set, cond = { op = "cmp", rel = "=", a.v, x }, a.cond and { op = "imp", a.cond, a[1] } or a[1] }
          if Q.holds(b, D, rel) == false then why = ", etwa bei " .. a.v .. " = " .. x break end
        end
      end
      warn("logicMatrix: Die Aussage '" .. q.expr .. "' ist bei dieser Fuellung falsch" .. why)
    end
  else
    local L, k, sure = Q.minimal(a, pred, D, (arity == 2 and n <= 6) and 300 or 60, 7)
    if not L then
      if k then return stop(k) end
      return stop("Keine Matrix erfuellt die Aussage '" .. q.expr .. "'")
    end
    if not sure then warn("logicMatrix: Suche abgebrochen, vielleicht genuegen weniger als " .. k .. " Felder") end
    local variant = tonumber(m.variant) or 1
    if arity == 2 and not D.of then F = typical(L, n, variant, D)
    else
      for seed = 8, sure and k <= 40 and 13 or 7 do      -- mehr Auswahl
        for _, x in ipairs(Q.minimal(a, pred, D, 20, seed) or {}) do L[#L + 1] = x end
      end
      F = spread(L, variant, arity, n)
    end
  end
  -- was bleibt leer?
  local hidden = {}
  local list = type(m.blank) == "string" and m.blank ~= "true" and m.blank ~= "false" and M.list(m.blank)
  if list then
    for _, x in ipairs(list) do
      if parts[x] then hidden[x] = true else warn("blank=" .. x .. " unbekannt; moeglich: matrix, formula, description, caption") end
    end
  elseif K.bool(m.blank, false) or K.bool(m.solution, false) then hidden = { matrix = true, formula = true, description = true } end
  if K.bool(m.solution, false) and q.solutions then hidden = {} end
  local show, wants = M.list(m.show), {}
  if m.show == nil then show = { "formula", "description" } end
  for _, x in ipairs(show) do
    if x == "formula" or x == "description" then wants[x] = true
    elseif x ~= "none" then warn("show=" .. x .. " unbekannt; moeglich: formula, description, none") end
  end

  local c = tonumber(m.size) or (arity == 2 and 0.42 or 0.36)
  local nx, ny = #axis[1], #axis[2]
  local w, h = nx * c, ny * c
  local names = M.list(m.names)
  local function shown(x) return index[x] <= #D and names[index[x]] or x end
  local head = { {}, {} }
  local wide = 0
  for k = 1, 2 do for i, x in ipairs(axis[k]) do head[k][i] = shown(x); if k == 2 then wide = math.max(wide, width(shown(x))) end end end
  local function filled(i, j, l, b)
    local T = {}
    T[order[1]], T[order[2]] = index[axis[1][i]], index[axis[2][j]]
    if arity > 2 then T[order[3]] = index[axis[3][l]] end
    if arity > 3 then T[order[4]] = index[axis[4][b]] end
    return F[Q.key(n, T)]
  end
  -- Matrix l, b; put(i, j): Ecke des Gitters
  local function panel(put, l, b)
    local function cell(i, j, style) out:poly(style, { put(i - 1, j - 1), put(i, j - 1), put(i, j), put(i - 1, j) }, true) end
    if K.bool(m.diagonal, false) then
      for i, x in ipairs(axis[1]) do for j, y in ipairs(axis[2]) do if x == y then cell(i, j, "logic matrix diagonal") end end end
    end
    if not hidden.matrix then
      for i = 1, nx do for j = 1, ny do if filled(i, j, l, b) then cell(i, j, "logic matrix filled") end end end
    end
    for i = 0, nx do out:line("logic matrix grid", put(i, 0), put(i, ny)) end
    for j = 0, ny do out:line("logic matrix grid", put(0, j), put(nx, j)) end
  end
  -- Namen der Elemente auf gemeinsamer Grundlinie
  local function columnnames(x0, y0)
    for i, s in ipairs(head[1]) do out:node("logic matrix header, anchor=base", { x0 + (i - 0.5) * c, y0 + 0.12 }, "\\strut " .. s) end
  end
  local function rownames(x0, y0)
    for j, s in ipairs(head[2]) do out:node("logic matrix header, anchor=east", { x0 - 0.02, y0 - (j - 0.5) * c }, "\\strut " .. s) end
  end
  local function single(k)      -- einzige Variable der Achse
    local S = seen[order[k]]
    if #S ~= 1 then return end
    for i = 1, arity do if i ~= order[k] and seen[i][1] == S[1] then return end end
    return S[1]
  end
  local function label(v, k)
    if v == "" or v == "none" then return end
    local var = single(k)
    if type(v) == "string" then return v .. (var and " ($" .. var .. "$)" or "") end
    return var and "$" .. var .. "$"
  end
  -- Name einer Matrix: "g = Buch" oder "Geschenk: Buch"
  local function title(v, k, x)
    if v == "none" or v == "" then return shown(x) end
    if type(v) == "string" then return v .. ": " .. shown(x) end
    local var = single(k)
    return var and ranges[var] and "$" .. var .. "={}$" .. shown(x) or shown(x)
  end
  local top, left = label(m["column label"], 1), label(m["row label"], 2)
  local function lefttext(x, y, s) out:node("logic matrix label, anchor=base, rotate=90", { x, y }, s) end
  local X1, X2, bottom = 0, w, -h                       -- Umriss aller Matrizen
  local layout = m.layout or "row"
  if layout ~= "row" and layout ~= "stack" then warn("layout=" .. layout .. " unbekannt; moeglich: row, stack"); layout = "row" end
  if arity == 4 and layout == "stack" then warn("layout=stack zeigt nur drei Variablen; vier stehen als Raster"); layout = "row" end
  if arity == 2 then
    panel(function(i, j) return { i * c, -j * c } end)
    columnnames(0, 0) rownames(0, 0)
    if top then out:node("logic matrix label, anchor=base", { w / 2, 0.58 }, top); out:track(0, 0.85) end
    if left then lefttext(-0.3 - wide, -h / 2, left); out:track(-0.6 - wide, 0) end
  elseif layout == "stack" then
    -- schraege Ebenen uebereinander, oberste zuerst genannt
    local sx, sy = 0.5, 0.5
    local pitch = h * sy + math.max(0.45, c)
    local L = #axis[3]
    local function put(l) return function(i, j) return { (i - j * sx) * c, -(l - 1) * pitch - j * c * sy } end end
    X1 = -h * sx
    bottom = -(L - 1) * pitch - h * sy
    if L > 1 then
      for _, e in ipairs({ { 0, 0 }, { nx, 0 }, { nx, ny }, { 0, ny } }) do out:line("logic matrix edge", put(1)(e[1], e[2]), put(L)(e[1], e[2])) end
    end
    for l = L, 1, -1 do
      local p = put(l)
      out:poly("logic matrix layer", { p(0, 0), p(nx, 0), p(nx, ny), p(0, ny) }, true)
      panel(p, l)
      local r = p(nx, ny / 2)
      out:node("logic matrix header, anchor=west", { r[1] + 0.15 + h * sx / 2, r[2] }, title(m["layer label"], 3, axis[3][l]))
      for j, s in ipairs(head[2]) do
        local e = p(0, j - 0.5)
        out:node("logic matrix header, anchor=east, font=\\scriptsize", { e[1] - 0.02, e[2] }, "\\strut " .. s)
      end
    end
    columnnames(0, 0)
    if top then out:node("logic matrix label, anchor=base", { w / 2, 0.58 }, top); out:track(0, 0.85) end
    if left then lefttext(X1 - 0.35 - wide, bottom / 2, left); out:track(X1 - 0.65 - wide, 0) end
  else
    local L, B = #axis[3], arity == 4 and #axis[4] or 1
    local per = arity == 4 and L or math.max(1, math.min(L, math.floor(tonumber(m.wrap) or L)))
    local tw = 0
    for _, x in ipairs(axis[3]) do
      tw = math.max(tw, width(shown(x)) + (type(m["layer label"]) == "string" and width(m["layer label"]) + 0.2 or 0.6))
    end
    local gap, down = math.max(arity == 4 and 0.3 or wide + 0.45, tw + 0.2 - w), arity == 4 and 0.3 or 1.05
    local rows = arity == 4 and B or (L + per - 1) // per
    X2 = per * w + (per - 1) * gap
    bottom = -rows * h - (rows - 1) * down
    for i = 1, L * B do
      local l, b = (i - 1) % L + 1, (i - 1) // L + 1
      local u, v = l, b
      if arity == 3 then u, v = (l - 1) % per + 1, (l - 1) // per + 1 end
      local x0, y0 = (u - 1) * (w + gap), -(v - 1) * (h + down)
      panel(function(i2, j2) return { x0 + i2 * c, y0 - j2 * c } end, l, b)
      if arity == 3 then
        columnnames(x0, y0) rownames(x0, y0)
        out:node("logic matrix header, anchor=base", { x0 + w / 2, y0 - h - 0.42 }, title(m["layer label"], 3, axis[3][l]))
      else
        if v == 1 then
          columnnames(x0, y0)
          out:node("logic matrix header, anchor=base", { x0 + w / 2, 0.58 }, title(m["layer label"], 3, axis[3][l]))
        end
        if u == 1 then
          rownames(x0, y0)
          lefttext(-0.3 - wide, y0 - h / 2, "\\small " .. title(m["block label"], 4, axis[4][b]))
        end
      end
    end
    local up, out1 = arity == 4 and 1.06 or 0.58, arity == 4 and -0.78 - wide or -0.3 - wide
    if top then out:node("logic matrix label, anchor=base", { X2 / 2, up }, top); out:track(0, up + 0.27) end
    if left then lefttext(out1, bottom / 2, left); out:track(out1 - 0.3, 0) end
    if arity == 3 then bottom = bottom - 0.5 end
  end
  local mid = (X1 + X2) / 2
  out:coordinate("logic matrix", { mid, bottom / 2 })     -- Grundlinie des Bildes
  -- Texte darunter
  local y = bottom - 0.45
  if m.caption ~= nil then
    out:node("logic matrix caption, anchor=base", { mid, y }, hidden.caption and "\\ldots" or m.caption == true and "" or m.caption)
    y = y - 0.55
  else y = y - 0.05 end
  local ruled = K.bool(m.lines, hidden.formula or hidden.description or false)
  local reach = math.min(math.max((X2 - X1) / 2 + 0.15, 1.25), 4)
  local function text(kind, s)
    if not wants[kind] then return end
    if not hidden[kind] and s then out:node("logic matrix text", { mid, y }, s) end
    if ruled then out:line("logic matrix line", { mid - reach, y - 0.13 }, { mid + reach, y - 0.13 }) end
    out:track(mid, y - 0.15)
    y = y - (ruled and 0.62 or 0.5)
  end
  local f = Q.tex(a):gsub("\\colon%f[%A]", "\\logiccolon")
  text("formula", "$" .. (wrong and "\\logicwrong{" .. f .. "}" or f) .. "$")
  if wants.description then
    local s = m.description
    if s == nil then
      if arity > 2 then s = P.describemany(a, order, q.language)
      else
        s = P.describe(function(rel, R)
          if D.of then R = setmetatable({ of = setmetatable({}, { __index = function() return R end }) }, { __index = R, __len = function() return #R end }) end
          return Q.holds(a, R, { [pred] = order[1] == 2 and function(x, z) return rel(z, x) end or rel })
        end, q.language)
      end
      if not s and not hidden.description then warn("logicMatrix: keine Beschreibung bekannt; description={..} angeben") end
    end
    text("description", s and wrong and "\\logicwrong{" .. s .. "}" or s)
  end
end
return matrix
