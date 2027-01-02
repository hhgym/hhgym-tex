-- hhgym-base-pascal.lua -- Pascalsches Dreieck zeichnen (fuer mehrere Pakete)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   P.draw(o, {rows=, show="numbers"|"binomials"|"none", mark={["5:2"]=farbe}, add={{5,2}}, sums=,
--              modulo=, frame=, style="stoch pascal", name=, warn=, number=f(v), color=f(rest),
--              rowtext=f(i), stages=})
--              pattern={name=, row=, pos=, names={..}}: symmetry, diagonals, hockey, fibonacci oder star;
--              names: Beschriftung der Diagonalen; Linien im Stil <style> axis und <style> diagonal
--   o ist eine Ausgabe von hhgym-base-draw; Stile: <style>, <style> frame, mark, tile, sum, arrow, plus.
--   P.pattern(m, warn, de)   Optionen pattern und at zu dieser Tabelle
--   P.pairs(text, warn)   liest "4:2,5" zu {{4,2},{5,0},...,{5,5}}
local P = {}
local C = require("hhgym-cas-combinatorics")
local K = require("hhgym-base")
local max, floor = math.max, math.floor

function P.pairs(s, warn)
  local T = {}
  if type(s) ~= "string" then return T end
  for _, e in ipairs(K.splittop(K.stripbraces(s))) do
    local a, b = e:match("^%s*(%d+)%s*:%s*(%d+)%s*$")
    if a then T[#T + 1] = { math.tointeger(tonumber(a)), math.tointeger(tonumber(b)) }
    else
      a = e:match("^%s*(%d+)%s*$")
      if a then for j = 0, tonumber(a) do T[#T + 1] = { math.tointeger(tonumber(a)), j } end
      else warn("Pascalsches Dreieck: '" .. e .. "' nicht lesbar (Zeile:Stelle)") end
    end
  end
  return T
end

-- Muster: Farben der Eintraege, Zusaetze (nach den Zahlen zu zeichnen) und eine Rechnung darunter
P.patterns = {}
function P.patterns.symmetry(a, paint)
  local r = a.pattern.row or a.rows
  for j = 0, r do paint(r, j, math.min(j, r - j) + 1) end
  return function(o, at)
    local p, q = at(0, 0), at(a.rows, 0)
    o:line(a.style .. " axis", { 0, p[2] + 0.35 }, { 0, p[2] + 0.75 })      -- nicht durch die Zahlen
    o:line(a.style .. " axis", { 0, q[2] - 0.35 }, { 0, q[2] - 0.75 })
  end
end
function P.patterns.diagonals(a, paint)
  local d = a.pattern.row or 3
  for j = 0, d do for i = j, a.rows do paint(i, j, j + 1) end end
  return function(o, at, dx)
    for j = 0, math.min(d, a.rows) do
      local p = at(j, j)
      if a.pattern.names and a.pattern.names[j + 1] then o:node(a.style .. " sum, anchor=west", { p[1] + 0.55 * dx, p[2] }, a.pattern.names[j + 1]) end
    end
  end
end
function P.patterns.hockey(a, paint)           -- Summe laengs einer Diagonalen
  local i = a.pattern.row or a.rows
  local j = a.pattern.pos or math.min(2, i)
  if i < 1 or j < 1 or j > i or i > a.rows then error("pattern=hockey braucht eine Zahl im Inneren oder am rechten Rand: at={Zeile:Stelle}", 0) end
  local T = {}
  for r = j - 1, i - 1 do paint(r, j - 1, 1) T[#T + 1] = a.number(C.binomial(r, j - 1)):gsub("^%$(.*)%$$", "%1") end
  paint(i, j, 2)
  return nil, "$" .. table.concat(T, "+") .. "=" .. a.number(C.binomial(i, j)):gsub("^%$(.*)%$$", "%1") .. "$"
end
function P.patterns.fibonacci(a, paint)
  for s = 0, a.rows do for j = 0, s // 2 do paint(s - j, j, s + 1) end end
  return function(o, at)
    for s = 0, a.rows do
      local e, h = s // 2, 0.75
      local p, q = at(s, 0), at(s - e, e)
      local u = at(s - 1, 1)                                  -- Richtung der Linie
      local x, y = u[1] - p[1], u[2] - p[2]
      if s > 1 then o:line(a.style .. " diagonal", p, q) end
      o:node(a.style .. " sum", { p[1] - h * x, p[2] - h * y }, (a.number(C.fibonacci(s + 1))))
    end
  end
end
function P.patterns.star(a, paint)             -- sechs Nachbarn: gleiche Produkte
  local i, j = a.pattern.row or 4, a.pattern.pos or 2
  if i < 2 or j < 1 or j > i - 1 or i >= a.rows then error("pattern=star braucht eine Zahl im Inneren mit einer Zeile darunter: at={Zeile:Stelle}", 0) end
  local T = { {}, {} }
  for k, e in ipairs { { i - 1, j - 1 }, { i - 1, j }, { i, j + 1 }, { i + 1, j + 1 }, { i + 1, j }, { i, j - 1 } } do
    local c = (k - 1) % 2 + 1
    paint(e[1], e[2], c)
    T[c][#T[c] + 1] = a.number(C.binomial(e[1], e[2])):gsub("^%$(.*)%$$", "%1")
  end
  return nil, "$" .. table.concat(T[1], "\\cdot ") .. "=" .. table.concat(T[2], "\\cdot ") .. "$"
end

-- Optionen pattern=, at=Zeile:Stelle (bei symmetry und diagonals nur eine Zahl) lesen
function P.pattern(m, warn, de)
  if type(m.pattern) ~= "string" then return nil end
  local s = type(m.at) == "string" and K.stripbraces(m.at) or ""
  local i, j = s:match("^%s*(%d+)%s*:?%s*(%d*)%s*$")
  if s ~= "" and not i then warn("at=" .. s .. " nicht lesbar (Zeile:Stelle)") end
  return { name = K.trim(m.pattern), row = math.tointeger(tonumber(i)), pos = math.tointeger(tonumber(j)),
    names = de and { "Einsen", "natürliche Zahlen", "Dreieckszahlen", "Tetraederzahlen" } or { "ones", "natural numbers", "triangular numbers", "tetrahedral numbers" } }
end

function P.draw(o, a)
  local extra, caption
  if a.pattern then
    local f = P.patterns[a.pattern.name]
    if not f then error("pattern=" .. tostring(a.pattern.name) .. " unbekannt (symmetry, diagonals, hockey, fibonacci, star)", 0) end
    extra, caption = f(a, function(i, j, c) if i <= a.rows and not a.mark[i .. ":" .. j] then a.mark[i .. ":" .. j] = a.color(c) end end)
  end
  local n, show, mod, st = a.rows, a.show, a.modulo, a.style
  local big = #tostring(C.binomial(n, n // 2))
  local dx = show == "none" and 0.3 or show == "binomials" and 1 or max(0.8, 0.19 * big + 0.35)
  local dy = show == "none" and 0.27 or show == "binomials" and 0.85 or #a.add > 0 and 0.95 or 0.62
  local function at(i, j) return { (j - i / 2) * dx, -i * dy } end
  if extra and a.pattern.name == "fibonacci" and show ~= "none" then extra(o, at, dx) extra = nil end      -- unter den Zahlen
  for i = 0, n do
    if a.stages then o:stage(i + 1) end
    for j = 0, i do
      local p = at(i, j)
      local v = C.binomial(i, j)
      local c = a.mark[i .. ":" .. j]
      if mod then
        local r = 0
        for d in tostring(v):gmatch("%d") do r = (r * 10 + tonumber(d)) % mod end
        if r ~= 0 then c = a.color(floor(r)) end
      end
      if show == "none" then
        if c then
          local w = dx / 2
          o:rect(st .. " tile, fill=" .. c, p[1] - w, p[2] - dy / 2, p[1] + w, p[2] + dy / 2)
        else o:co(p) end
      else
        o:node(st .. (a.frame and ", " .. st .. " frame" or "") .. (c and ", " .. st .. " mark, fill=" .. c .. "!35" or "") .. ", name=" .. a.name .. "-" .. i .. "-" .. j, p,
          show == "binomials" and "$\\binom{" .. i .. "}{" .. j .. "}$" or a.number(v, i, j))
      end
    end
    if a.sums and show ~= "none" then
      o:node(st .. " sum, anchor=west", { n * dx / 2 + 0.6, -i * dy }, "$" .. (i == 0 and "1" or "2^{" .. i .. "}=" .. (a.power(i))) .. "$")
    end
    if a.rowtext and show ~= "none" then
      o:node(st .. " sum, anchor=west", { n * dx / 2 + (a.sums and 2.4 or 0.6), -i * dy }, a.rowtext(i))
    end
  end
  if show ~= "none" then
    if a.stages and (extra or caption) then o:stage(n + 2) end
    if extra then extra(o, at, dx) end
    if caption then o:node(st .. " sum, anchor=north", { 0, -n * dy - 0.45 }, caption) end
    for _, e in ipairs(a.add) do
      local i, j = e[1], e[2]
      if a.stages then o:stage(i + 1) end
      if i >= 1 and i <= n and j >= 1 and j <= i - 1 then
        o:emit("\\draw[" .. st .. " arrow] (" .. a.name .. "-" .. i - 1 .. "-" .. j - 1 .. ") -- (" .. a.name .. "-" .. i .. "-" .. j .. ");")
        o:emit("\\draw[" .. st .. " arrow] (" .. a.name .. "-" .. i - 1 .. "-" .. j .. ") -- (" .. a.name .. "-" .. i .. "-" .. j .. ");")
        local p, q = at(i - 1, j - 1), at(i - 1, j)
        o:node(st .. " plus", { (p[1] + q[1]) / 2, p[2] }, "$+$")
      else a.warn("add={" .. i .. ":" .. j .. "}: hier wird nichts addiert") end
    end
  end
end
return P
