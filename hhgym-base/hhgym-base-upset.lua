-- hhgym-base-upset.lua -- Schnittgroessen vieler Mengen (UpSet-Diagramme)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local U = require('hhgym-base-upset')
--   d, err = U.read(text, modus)    "A&B=3, C=2, none=4"        genau diese Mengen (exclusive)
--                                   "A=12, B=9, A \cap B=5"      Schnitte (inclusive)
--                                   "A={1,2,3}, B={2,3}"         Elemente
--   d, err = U.file(pfad, o)        Umfrage als CSV-Datei, je Person eine Zeile, je Menge eine
--                                   Spalte mit 1/0, x, ja/nein; o = {columns=, sep=}
--   d = {names=, cell={[maske]=anzahl}, notes={hinweise}}; Bit i-1 der Maske = Menge i
--   U.total(d [, test])  U.size(d, i)  U.degree(maske)
--   U.expr(d, ausdruck) -> test(maske)        U.mask(d, "A&C") -> maske
--   U.columns(d, o) -> Masken; o = {sort=size|degree|sets, min=, n=, degree={von,bis}, empty=, none=}
--   U.order(d, "size") -> Reihenfolge der Mengen
local U = {}
local K = require("hhgym-base")
local trim = K.trim
local MAXSETS = 30

function U.degree(m) local n = 0 while m > 0 do n = n + (m & 1); m = m >> 1 end return n end
function U.total(d, test)
  local s = 0
  for m, v in pairs(d.cell) do if not test or test(m) then s = s + v end end
  return s
end
function U.size(d, i) return U.total(d, function(m) return m >> (i - 1) & 1 == 1 end) end

local function newdata() return { names = {}, at = {}, cell = {}, notes = {} } end
local function setindex(d, name)
  if not d.at[name] then d.names[#d.names + 1] = name; d.at[name] = #d.names end
  return d.at[name]
end
local function finish(d)
  if #d.names == 0 then return nil, "keine Mengen gefunden" end
  if #d.names > MAXSETS then return nil, "hoechstens " .. MAXSETS .. " Mengen" end
  for m, v in pairs(d.cell) do if v == 0 then d.cell[m] = nil end end
  return d
end
-- "A&B", "A \cap B" -> Namen
local function parts(key)
  local L = {}
  key = key:gsub("\\cap%f[%A]", "&"):gsub("\\land%f[%A]", "&"):gsub("∩", "&"):gsub("\\&", "&")
  for w in (key .. "&"):gmatch("(.-)&") do w = trim(K.stripbraces(trim(w))) if w ~= "" then L[#L + 1] = w end end
  return L
end
local function add(d, m, v) d.cell[m] = (d.cell[m] or 0) + v end

function U.read(text, mode)
  local d, items = newdata(), K.parse(text).order
  if mode and mode ~= "exclusive" and mode ~= "inclusive" then return nil, "counts=" .. tostring(mode) .. ": exclusive oder inclusive" end
  -- Elemente?
  local lists = 0
  for _, it in ipairs(items) do if it.raw:match("=%s*{.*}%s*$") then lists = lists + 1 end end
  if lists > 0 then
    if lists < #items then return nil, "entweder ueberall Elemente in Klammern oder ueberall Anzahlen" end
    local where, order = {}, {}
    for _, it in ipairs(items) do
      local all = it.k == "all" or it.k == "universe"
      local bit = not all and 1 << (setindex(d, it.k) - 1) or 0
      for _, e in ipairs(K.splittop(it.v)) do
        e = trim(K.stripbraces(trim(e)))
        if e ~= "" then
          if not where[e] then order[#order + 1] = e end
          where[e] = (where[e] or 0) | bit
        end
      end
    end
    for _, e in ipairs(order) do add(d, where[e], 1) end
    return finish(d)
  end
  if not mode then
    mode = "exclusive"
    for _, it in ipairs(items) do if it.k:find("\\cap") or it.k:find("∩") then mode = "inclusive" end end
  end
  local given, list, all = {}, {}, nil
  for _, it in ipairs(items) do
    local v = it.v and K.eval(it.v)
    if not v then return nil, "Anzahl fehlt bei '" .. it.raw .. "'" end
    if v < 0 then return nil, "negative Anzahl bei '" .. it.raw .. "'" end
    if it.k == "none" then add(d, 0, v)
    elseif it.k == "all" or it.k == "universe" then all = v
    else
      local m = 0
      for _, w in ipairs(parts(it.k)) do m = m | 1 << (setindex(d, w) - 1) end
      if given[m] then return nil, "'" .. it.k .. "' kommt doppelt vor" end
      given[m] = v
      list[#list + 1] = m
    end
  end
  if #d.names > MAXSETS then return finish(d) end
  if mode == "exclusive" then for m, v in pairs(given) do add(d, m, v) end
  else
    -- von den groessten Schnitten aus abziehen, was schon verteilt ist
    table.sort(list, function(a, b) local x, y = U.degree(a), U.degree(b) if x ~= y then return x > y end return a < b end)
    for _, m in ipairs(list) do
      local used = 0
      for s, v in pairs(d.cell) do if s ~= m and s & m == m then used = used + v end end
      if used > given[m] + 1e-9 then return nil, "Anzahlen widersprechen sich bei '" .. U.name(d, m, " \\cap ") .. "'" end
      if given[m] > used then d.cell[m] = given[m] - used end
      -- jeder Teilschnitt muss angegeben sein, sonst fehlt eine Zahl
      if given[m] > 0 then
        for i = 1, #d.names do
          local bit = 1 << (i - 1)
          if m & bit ~= 0 and m ~= bit and not given[m & ~bit] then return nil, "Anzahl fehlt fuer '" .. U.name(d, m & ~bit, " \\cap ") .. "'" end
        end
      end
    end
  end
  if all then
    local s = U.total(d)
    if s > all + 1e-9 then return nil, "all=" .. K.fmt(all) .. " ist kleiner als die Summe " .. K.fmt(s) end
    add(d, 0, all - s)
  end
  return finish(d)
end
function U.name(d, m, sep)
  local L = {}
  for i, n in ipairs(d.names) do if m >> (i - 1) & 1 == 1 then L[#L + 1] = n end end
  return table.concat(L, sep or "&")
end

local yes, no = {}, {}
for w in ("1 x ja j yes y true wahr"):gmatch("%S+") do yes[w] = true end
for w in ("0 - nein n no false falsch"):gmatch("%S+") do no[w] = true end
no[""] = true
function U.file(path, o)
  o = o or {}
  local T, err = require("hhgym-base-plot").readcsv(path, { sep = o.sep, header = true })
  if not T then return nil, err end
  local d = newdata()
  if T.names[1] then T.names[1] = T.names[1]:gsub("^\239\187\191", "") end
  local want
  if o.columns then want = {} for _, w in ipairs(K.splittop(o.columns)) do want[trim(K.stripbraces(trim(w)))] = true end end
  local cols = {}
  for k, name in ipairs(T.names) do
    name = trim(name)
    local C, ok, bad = T.cols[k] or {}, true, nil
    for r = 1, T.n do
      local v = trim(tostring(C[r] == nil and "" or C[r])):lower()
      if not yes[v] and not no[v] then ok = false; bad = bad or v end
    end
    if want and want[name] or not want and ok then
      if not ok then return nil, "Spalte '" .. name .. "': '" .. bad .. "' ist weder ja noch nein" end
      if d.at[name] then return nil, "Spalte '" .. name .. "' doppelt" end
      cols[setindex(d, name)] = C
    elseif not want then d.notes[#d.notes + 1] = "Spalte '" .. name .. "' uebersprungen" end
    if want then want[name] = nil end
  end
  if want and next(want) then return nil, "Spalte '" .. next(want) .. "' gibt es nicht" end
  if #cols > MAXSETS then return finish(d) end
  for r = 1, T.n do
    local m = 0
    for i, C in ipairs(cols) do if yes[trim(tostring(C[r] == nil and "" or C[r])):lower()] then m = m | 1 << (i - 1) end end
    add(d, m, 1)
  end
  return finish(d)
end

function U.mask(d, key)
  local m = 0
  for _, w in ipairs(parts(key)) do
    if not d.at[w] then return nil, "Menge '" .. w .. "' unbekannt" end
    m = m | 1 << (d.at[w] - 1)
  end
  return m
end
-- Mengenausdruck; die Namen duerfen beliebige Woerter sein
function U.expr(d, str)
  local S = require("hhgym-base-expr")
  local L, short = {}, {}
  for i, n in ipairs(d.names) do L[i] = n; short[i] = ("Mz%dz"):format(i) end
  table.sort(L, function(a, b) return #a > #b end)
  local out, i = {}, 1
  while i <= #str do
    local w = str:match("^\\%a+", i)
    if not w then
      for _, n in ipairs(L) do
        if str:sub(i, i + #n - 1) == n and not (n:match("[%w\128-\255]$") and str:match("^[%w\128-\255]", i + #n)) then
          out[#out + 1] = " " .. short[d.at[n]] .. " "
          i, w = i + #n, ""
          break
        end
      end
      if not w then w = str:match("^[%w\128-\255]+", i) or str:sub(i, i) end
    end
    if w ~= "" then out[#out + 1] = w; i = i + #w end
  end
  local a, err = S.parse(table.concat(out), short)
  if not a then return nil, err end
  return function(m) return S.holds(a, m) end
end

function U.order(d, how)
  local P, size = {}, {}
  for i = 1, #d.names do P[i] = i; size[i] = U.size(d, i) end
  if how == "size" then table.sort(P, function(a, b) if size[a] ~= size[b] then return size[a] > size[b] end return a < b end)
  elseif how == "name" then table.sort(P, function(a, b) return d.names[a] < d.names[b] end) end
  return P
end
-- order = Reihenfolge der Mengen (oben zuerst)
function U.columns(d, o, order)
  order = order or U.order(d)
  local L, rank = {}, {}
  local function key(m)            -- wie Woerter: erste Menge zuerst
    local s = {}
    for k, i in ipairs(order) do if m >> (i - 1) & 1 == 1 then s[#s + 1] = string.char(k) end end
    return table.concat(s)
  end
  local function take(m)
    local v, g = d.cell[m] or 0, U.degree(m)
    if m == 0 and o.none == false then return end
    if o.degree and (g < o.degree[1] or g > o.degree[2]) then return end
    if v < (o.min or 0) then return end
    L[#L + 1], rank[m] = m, key(m)
  end
  if o.empty then for m = 0, (1 << #d.names) - 1 do if m > 0 or d.cell[0] then take(m) end end
  else for m in pairs(d.cell) do take(m) end end
  local how = o.sort or "size"
  table.sort(L, function(a, b)
    local x, y = d.cell[a] or 0, d.cell[b] or 0
    local g, h = U.degree(a), U.degree(b)
    if how == "size" and x ~= y then return x > y end
    if how ~= "sets" and g ~= h then return g < h end
    return rank[a] < rank[b]
  end)
  local left = 0
  if o.n then for i = #L, o.n + 1, -1 do left = left + 1; L[i] = nil end end
  return L, left
end
return U
