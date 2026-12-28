-- hhgym-base-table.lua -- Textbreiten, Luecken und gezeichnete Tabellen fuer Rechenkerne
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local B = require('hhgym-base-table')
--   B.width(s)                    geschaetzte Breite einer Formel in cm bei 10 pt
--   B.pick(v, seed, n)            Auswahl von Luecken: Zahl der Luecken mit Startzahl oder "all"
--   B.gaps(v, seed, n, warn)      wie pick, dazu eine Liste von Nummern: "2,5"
--   B.nice(top, n, slack)         runde Teilung 1, 2, 5 mal Zehnerpotenz fuer etwa n Teile; slack: um diesen
--                                 Anteil darf der Schritt zu klein sein (Vorgabe 1e-9)
--   B.gapset(m, n, seed, warn)    Luecken aus den Optionen blank (alle) und gaps
--   right, low = B.draw(o, t)     Tabelle in die Ausgabe o aus hhgym-base-draw zeichnen
--     t.style   Vorsilbe der Stile: "<style> head", "head label", "number", "table", "table frame",
--               "solution"
--     t.head    Kopfzeile (Liste) oder nil;  t.side = true: erste Spalte ist der Kopf
--     t.headheight  Hoehe der Kopfzeile, sonst t.h
--     t.rows    Zeilen aus fertigen Texten;  t.h Zeilenhoehe;  t.min kleinste Spaltenbreite;  t.widths = {[c]=..} einzelner Spalten
--     t.stage(r, c)  Schritt der Zelle;  t.hide(r, c) -> Zelle bleibt leer;  t.sol Loesungen zeigen
--     t.back(r, c, x1, y1, x2, y2)   Hintergrund einer Zelle;  t.cell(r, c) -> weitere TikZ-Optionen
local B = {}
local K = require("hhgym-base")
local floor, max, min = math.floor, math.max, math.min

function B.width(s)
  local w = 0
  s = s:gsub("\\frac{(%w+)}{(%w+)}", function(a, b) w = w + 0.13 * max(#a, #b) + 0.05 return "" end)
  s = s:gsub("\\,", "'"):gsub("\\%a+", ""):gsub("[{}$\\%-]", function(c) return c == "-" and "+" or "" end)
  for c in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    w = w + (c:find("[%.,'%s:;iIl|]") and 0.09 or c == "=" and 0.45 or c:find("[%+<>A-Zmw]") and 0.27 or 0.18)
  end
  return w
end
function B.pick(v, seed, n)
  if v == true or v == "all" then
    local S = {}
    for i = 1, n do S[i] = true end
    return S
  end
  local k = tonumber(v)
  if not k then return nil end
  local r = require("hhgym-cas-num").rng(floor(seed or 1))
  local L, S = {}, {}
  for i = 1, n do L[i] = i end
  for i = 1, min(k, n) do
    local j = i + floor(r.uniform() * (n - i + 1))
    L[i], L[j] = L[j], L[i]
    S[L[i]] = true
  end
  return S
end
function B.gaps(v, seed, n, warn)
  if type(v) ~= "string" or not v:find("[,;]") then return B.pick(v, seed, n) end
  local S = {}
  for x in K.stripbraces(v):gmatch("[^,;]+") do
    local i = math.tointeger(tonumber(K.trim(x)))
    if i and i >= 1 and i <= n then S[i] = true else warn("gaps: '" .. K.trim(x) .. "' liegt nicht zwischen 1 und " .. n) end
  end
  return S
end
function B.gapset(m, n, seed, warn)
  if K.bool(m.blank, false) then return B.pick("all", 1, n) end
  return m.gaps and B.gaps(m.gaps, seed, n, warn) or {}
end
function B.nice(top, n, slack)
  local r = top / n
  local p = 10 ^ floor(math.log(r, 10) + 1e-9)
  for _, f in ipairs { 1, 2, 5, 10 } do if f * p >= r * (1 - (slack or 1e-9)) then return f * p end end
end

function B.draw(o, t)
  local st, h = t.style, t.h or 0.6
  local rows, head = t.rows, t.head
  local n, m = #rows, #rows[1]
  local X = { 0 }
  for c = 1, m do
    local v = max(t.min or 0, t.widths and t.widths[c] or 0, head and B.width(head[c]) + 0.35 or 0)
    for _, r in ipairs(rows) do v = max(v, B.width(r[c]) + 0.4) end
    X[c + 1] = X[c] + v
  end
  local hh = t.headheight or h
  local right, top, low = X[m + 1], head and hh or 0, -n * h
  o:stage(1)
  if head then
    o:rect(st .. " head", 0, 0, right, hh)
    for c = 1, m do o:node(st .. " head label", { (X[c] + X[c + 1]) / 2, hh / 2 }, head[c]) end
  end
  if t.side then o:rect(st .. " head", 0, low, X[2], top) end
  for r, row in ipairs(rows) do
    for c, s in ipairs(row) do
      o:stage(t.stage and t.stage(r, c) or 1)
      if t.back then t.back(r, c, X[c], -r * h, X[c + 1], -(r - 1) * h) end
      local hide = t.hide and t.hide(r, c)
      if s ~= "" and (not hide or t.sol) then
        local more = t.cell and t.cell(r, c)
        o:node(st .. (t.side and c == 1 and " head label" or " number") .. (more and "," .. more or "") .. (hide and "," .. st .. " solution" or ""),
          { (X[c] + X[c + 1]) / 2, -(r - 0.5) * h }, s)
      end
    end
  end
  o:stage(1)
  for r = 1, n - 1 do o:line(st .. " table", { 0, -r * h }, { right, -r * h }) end
  for c = 2, m do o:line(st .. " table", { X[c], top }, { X[c], low }) end
  if head then o:line(st .. " table frame", { 0, 0 }, { right, 0 }) end
  o:rect(st .. " table frame", 0, top, right, low)
  return right, low
end
return B
