-- hhgym-base-pascal.lua -- Pascalsches Dreieck zeichnen (fuer mehrere Pakete)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   P.draw(o, {rows=, show="numbers"|"binomials"|"none", mark={["5:2"]=farbe}, add={{5,2}}, sums=,
--              modulo=, frame=, style="stoch pascal", name=, warn=, number=f(v), color=f(rest),
--              rowtext=f(i), stages=})
--   o ist eine Ausgabe von hhgym-base-draw; Stile: <style>, <style> frame, mark, tile, sum, arrow, plus.
--   P.pairs(text, warn)   liest "4:2,5" zu {{4,2},{5,0},...,{5,5}}
local P = {}
local C = require("hhgym-base-combinatorics")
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

function P.draw(o, a)
  local n, show, mod, st = a.rows, a.show, a.modulo, a.style
  local big = #tostring(C.binomial(n, n // 2))
  local dx = show == "none" and 0.3 or show == "binomials" and 1 or max(0.8, 0.19 * big + 0.35)
  local dy = show == "none" and 0.27 or show == "binomials" and 0.85 or #a.add > 0 and 0.95 or 0.62
  local function at(i, j) return { (j - i / 2) * dx, -i * dy } end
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
