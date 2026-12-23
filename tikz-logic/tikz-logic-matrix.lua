-- tikz-logic-matrix.lua -- Aussage ueber ein zweistelliges Praedikat als Matrix (Bibliothek predicates)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Spalte = erstes, Zeile = zweites Argument des Praedikats; columns = Name der Variablen,
-- die in die Spalten gehoert, vertauscht beides bei Bedarf.
local K = require("hhgym-base")
local Q = require("hhgym-predicates")
local M = require("tikz-logic")
local P = require("tikz-logic-predicates")
local width = require("tikz-logic-tree").width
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
  local n = #D
  if n > 10 then return stop("hoechstens 10 Elemente") end
  -- Praedikat und Variablen
  local pred, seen = nil, { {}, {} }
  for _, x in ipairs(Q.atoms(a)) do
    if #x.args ~= 2 then return stop("Das Praedikat " .. x.name .. " braucht zwei Argumente") end
    if pred and pred ~= x.name then return stop("nur ein Praedikat ist moeglich, nicht " .. pred .. " und " .. x.name) end
    pred = x.name
    for k = 1, 2 do if not seen[k][x.args[k]] then seen[k][x.args[k]] = true; seen[k][#seen[k] + 1] = x.args[k] end end
  end
  if not pred then return stop("Die Aussage enthaelt kein Praedikat wie H(s,k)") end
  local turn = type(m.columns) == "string" and seen[2][m.columns] and not seen[1][m.columns]
    or type(m.rows) == "string" and seen[1][m.rows] and not seen[2][m.rows]
  local first, second = 1, 2
  if turn then first, second = 2, 1 end
  -- Fuellung F[(i-1)*n+j]: i erstes, j zweites Argument
  local F, wrong
  if type(m.fill) == "string" then
    local T = P.tuples(m.fill, D)
    if not T then return stop() end
    F = {}
    for _, x in pairs(T) do
      if #x ~= 2 then return stop("fill braucht Paare wie (a,b)") end
      F[(x[1] - 1) * n + x[2]] = true
    end
    local function rel(x, y) return F[(x - 1) * n + y] or false end
    local ok, err = Q.holds(a, D, { [pred] = rel })
    if ok == nil then return stop(err) end
    if not ok then
      wrong = true
      local why = ""
      if a.op == "forall" and not a.set then      -- ein Element, das die Aussage verletzt
        for i, x in ipairs(D) do
          local b = { op = "forall", v = a.v, cond = { op = "cmp", rel = "=", a.v, x }, a.cond and { op = "imp", a.cond, a[1] } or a[1] }
          if Q.holds(b, D, { [pred] = rel }) == false then why = ", etwa bei " .. a.v .. " = " .. D[i] break end
        end
      end
      warn("logicMatrix: Die Aussage '" .. q.expr .. "' ist bei dieser Fuellung falsch" .. why)
    end
  else
    local L, k, sure = Q.minimal(a, pred, D, n <= 6 and 300 or 60, 7)
    if not L then
      if k then return stop(k) end
      return stop("Keine Matrix erfuellt die Aussage '" .. q.expr .. "'")
    end
    if not sure then warn("logicMatrix: Suche abgebrochen, vielleicht genuegen weniger als " .. k .. " Felder") end
    F = typical(L, n, tonumber(m.variant) or 1, D)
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

  local c = tonumber(m.size) or 0.42
  local side = n * c
  out:coordinate("logic matrix", { side / 2, -side / 2 })     -- Grundlinie des Bildes
  local function cell(i, j, style) out:rect(style, (i - 1) * c, -(j - 1) * c, i * c, -j * c) end
  if K.bool(m.diagonal, false) then for i = 1, n do cell(i, i, "logic matrix diagonal") end end
  if not hidden.matrix then
    for i = 1, n do
      for j = 1, n do
        if F[(i - 1) * n + j] then
          if turn then cell(j, i, "logic matrix filled") else cell(i, j, "logic matrix filled") end
        end
      end
    end
  end
  for i = 0, n do
    out:line("logic matrix grid", { i * c, 0 }, { i * c, -side })
    out:line("logic matrix grid", { 0, -i * c }, { side, -i * c })
  end
  -- Namen der Elemente auf gemeinsamer Grundlinie
  local names, wide = M.list(m.names), 0
  for i, x in ipairs(D) do
    local s = names[i] or x
    wide = math.max(wide, width(s))
    out:node("logic matrix header, anchor=base", { (i - 0.5) * c, 0.12 }, "\\strut " .. s)
    out:node("logic matrix header, anchor=east", { -0.02, -(i - 0.5) * c }, "\\strut " .. s)
  end
  local function label(v, k)
    if v == "" or v == "none" then return end
    local var = #seen[k] == 1 and not (seen[1][1] == seen[2][1]) and "$" .. seen[k][1] .. "$" or nil
    if type(v) == "string" then return v .. (var and " (" .. var .. ")" or "") end
    return var
  end
  local top, left = label(m["column label"], first), label(m["row label"], second)
  if top then out:node("logic matrix label, anchor=base", { side / 2, 0.58 }, top); out:track(0, 0.85) end
  if left then
    out:node("logic matrix label, anchor=base, rotate=90", { -0.3 - wide, -side / 2 }, left)
    out:track(-0.6 - wide, 0)
  end
  -- Texte darunter
  local y = -side - 0.45
  if m.caption ~= nil then
    out:node("logic matrix caption, anchor=base", { side / 2, y }, hidden.caption and "\\ldots" or m.caption == true and "" or m.caption)
    y = y - 0.55
  else y = y - 0.05 end
  local ruled = K.bool(m.lines, hidden.formula or hidden.description or false)
  local reach = math.max(side / 2 + 0.15, 1.25)
  local function text(kind, s)
    if not wants[kind] then return end
    if not hidden[kind] and s then out:node("logic matrix text", { side / 2, y }, s) end
    if ruled then out:line("logic matrix line", { side / 2 - reach, y - 0.13 }, { side / 2 + reach, y - 0.13 }) end
    out:track(side / 2, y - 0.15)
    y = y - (ruled and 0.62 or 0.5)
  end
  local f = Q.tex(a):gsub("\\colon%f[%A]", "\\logiccolon")
  text("formula", "$" .. (wrong and "\\logicwrong{" .. f .. "}" or f) .. "$")
  if wants.description then
    local s = m.description
    if s == nil then
      s = P.describe(function(rel, R)
        return Q.holds(a, R, { [pred] = turn and function(x, z) return rel(z, x) end or rel })
      end, q.language)
      if not s and not hidden.description then warn("logicMatrix: keine Beschreibung bekannt; description={..} angeben") end
    end
    text("description", s and wrong and "\\logicwrong{" .. s .. "}" or s)
  end
end
return matrix
