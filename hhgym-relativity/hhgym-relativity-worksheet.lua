-- hhgym-relativity-worksheet.lua -- Bibliothek worksheet von hhgym-relativity:
-- Diagrammpapier, Massstabsstreifen und Tabellen mit Luecken
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
require("hhgym-relativity-exercises")(T)
local K, D, R = T.K, T.D, T.R
local cmd, str, join, num, warn, number = T.cmd, T.str, T.join, T.I.num, T.I.warn, T.number
local floor, ceil, sqrt, abs = math.floor, math.ceil, math.sqrt, math.abs

------------------------------------------------------------------------
-- \relPaper: Raster passend zu den Achsenzahlen (bei unit=1 genau 5 mm bzw. 1 mm)
------------------------------------------------------------------------
cmd.paper = { opts = D.set("kind;light"), build = function() return {} end }
function cmd.paper.scene() return "v=0.6,x=-1:9,t=-1:11,unit=1,ticks=1" end
function cmd.paper.draw(W, _, m, rest, o)
  local B, u = W.box, 1 / T.nice(0.6 / W.unit)
  local kind = str(m.kind, "square")
  local list = ({ square = { 0.5 }, millimeter = { 0.1, 0.5, 1 }, none = {} })[kind]
  if not list then warn("kind: square, millimeter oder none, nicht '" .. kind .. "'"); list = { 0.5 } end
  for i, s in ipairs(list) do
    local h, st = s / u, join(#list == 1 and "rel paper square" or "rel paper " .. i)
    for a = 1, 2 do
      for n = ceil(B[a] / h - 1e-6), floor(B[a + 2] / h + 1e-6) do
        -- Linien des naechstgroeberen Rasters nicht doppelt zeichnen
        if not (list[i + 1] and n % floor(list[i + 1] / s + 0.5) == 0) then
          if a == 1 then o:line(st, { n * h, B[2] }, { n * h, B[4] }) else o:line(st, { B[1], n * h }, { B[3], n * h }) end
        end end end end
  if m.light then                            -- Lichtstrahlen als Hilfslinien
    local h = num(m.light, 1)
    if h <= 0 then h = 1 end
    for _, s in ipairs{ 1, -1 } do
      local lo, hi = s > 0 and B[1] - B[4] or B[1] + B[2], s > 0 and B[3] - B[2] or B[3] + B[4]
      for n = ceil(lo / h), floor(hi / h) do
        local a, b = T.clip(B, { n * h - s * W.big, -W.big }, { n * h + s * W.big, W.big })
        if a then o:line("rel paper light", a, b) end
      end end end
end

------------------------------------------------------------------------
-- \relRuler: Streifen zum Ausschneiden mit der Einheit der Achsen von S'
------------------------------------------------------------------------
cmd.ruler = { opts = D.set("v;length;divisions;text"), build = function() return {} end }
function cmd.ruler.scene() return "frames={S},axes=none,ticks=none,unit=1" end
function cmd.ruler.draw(W, _, m, rest, o)
  local v = num(m.v, 0.6)
  if abs(v) >= 1 then warn("|v| muss kleiner als c sein"); v = 0.95 end
  local k = sqrt((1 + v * v) / (1 - v * v))
  local n, d = floor(num(m.length, 5)), math.max(1, floor(num(m.divisions, 10)))
  o:rect("rel ruler", -0.4, 0, n * k + 0.4, 1.1)
  for i = 0, n * d do
    local x = i * k / d
    local l = i % d == 0 and 0.4 or (d % 2 == 0 and i % (d / 2) == 0) and 0.28 or 0.16
    o:line("rel ruler tick", { x, 1.1 }, { x, 1.1 - l })
    if i % d == 0 then o:node("rel tick label,below", { x, 0.76 }, number(i / d)) end
  end
  local t = str(m.text) or "$v=\\relnum{" .. K.fmt(v, 6) .. "}\\,c$"
  if t ~= "none" and t ~= "" then o:node("rel tick label,anchor=south west", { -0.4, 0 }, t) end
end

------------------------------------------------------------------------
-- \relTable: Koordinaten von Ereignissen, teils als Luecke
------------------------------------------------------------------------
local K_table = D.set("frames;given;seed;solution")
function T.table(defs, scene, names, opts, lang, libs)
  local W = T.build(defs, scene, { lang = lang })
  local m = D.split(opts, K_table)
  local C = {}
  for _, F in ipairs(T.framelist(W, m.frames, "all")) do
    C[#C + 1] = { F = F, i = 1, t = F.xl, u = str(W.m["x unit"]) }
    C[#C + 1] = { F = F, i = 2, t = F.tl, u = str(W.m["t unit"]) }
  end
  local given = str(m.given, C[1] and C[1].F.name or "none")
  local fixed, dice = {}, nil
  if given == "random" then dice = require("hhgym-base-worksheet").dice(floor(num(m.seed, 1)), "table")
  else for _, F in ipairs(T.framelist(W, given, "none")) do fixed[F] = true end end
  local L, h = {}, {}
  for i, c in ipairs(C) do h[i] = c.t .. (c.u and " in " .. c.u or ""); L[i] = i end
  local r = { "\\reltablehead{" .. #C .. "}{" .. table.concat(h, "&") .. "}" }
  for _, n in ipairs(K.splittop(str(names, ""))) do
    n = K.trim(n)
    local e = T.event(W, n, W.ref)
    if e then
      local show = {}
      -- zwei beliebige Koordinaten legen ein Ereignis fest
      if dice then for _, i in ipairs(dice.some(L, 2)) do show[i] = true end end
      local q = {}
      for i, c in ipairs(C) do
        local x = T.R.tosys(c.F, e)[c.i] / (c.i == 2 and W.c or 1)
        if abs(x) < 5e-10 then x = 0 end
        q[i] = (dice and show[i] or not dice and fixed[c.F]) and number(x) or "\\relblank{" .. number(x) .. "}"
      end
      r[#r + 1] = T.autolabel(n) .. "&" .. table.concat(q, "&") .. "\\\\"
    end
  end
  return table.concat(r)
end
end
