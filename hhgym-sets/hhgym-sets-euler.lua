-- hhgym-sets-euler.lua -- Euler-Diagramme fuer hhgym-sets (Bibliothek euler)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Eigene Formen, Zahlenbereiche und flaechentreue Diagramme. Die Szene enthaelt
--   shape A = {path: <Rahmen> <Pfad>} | {ellipse: x y a b winkel} | {blob: x y r seed wobble}
--   shape name A, shape at A, shape color A, shape style A
--   domains = {N,Z,Q^+,Q,R}, shape = rounded|rectangle|ellipse|circle, zero = false
--   subsets = {R \setminus Q, C \setminus R=Text}   Teilmengen beschriften
--   fit = {<Anzahlen>} mit proportional = circles|ellipses oder empty = {<Ausdruecke>}
-- Flaechen: hhgym-base-euler.lua, Zahlen: hhgym-base-numbersets.lua, Bereiche: hhgym-base-regions.lua
local X = {}
local K = require("hhgym-base")
local R = require("hhgym-base-regions")
local S = require("hhgym-base-sets")
local warn = K.warner("hhgym-sets")
local min, max, abs, sin, cos, pi, huge = math.min, math.max, math.abs, math.sin, math.cos, math.pi, math.huge

local function items(v)
  local L = {}
  if v and v ~= true then
    for _, e in ipairs(K.splittop(v)) do e = K.stripbraces(e); if e ~= "" then L[#L + 1] = e end end
  end
  return L
end

------------------------------------------------------------------------
-- 1. Formen
------------------------------------------------------------------------
local shape = {}
-- "ox oy ax ay bx by" (Bilder von (0,0), (1,0), (0,1) in pt), dann der Pfad in pt
function shape.path(str)
  local W = {}
  for w in str:gsub("pt", " "):gmatch("%S+") do W[#W + 1] = tonumber(w) or w end
  local ox, oy, ax, ay, bx, by = table.unpack(W, 1, 6)
  ax, ay, bx, by = ax - ox, ay - oy, bx - ox, by - oy
  local det = ax * by - ay * bx
  -- auf 1e-4 gerundet, damit gemeinsame Kanten zusammenfallen
  local function round(v) return math.floor(v * 1e4 + 0.5) / 1e4 end
  local function P(i)
    local u, v = W[i] - ox, W[i + 1] - oy
    return round((u * by - v * bx) / det), round((v * ax - u * ay) / det)
  end
  local loops, cur, x, y, sx, sy = {}, nil, 0, 0, 0, 0
  local function line(a, b)
    cur[#cur + 1] = { x, y, (2 * x + a) / 3, (2 * y + b) / 3, (x + 2 * a) / 3, (y + 2 * b) / 3, a, b, line = true }
    x, y = a, b
  end
  local function move(a, b)
    cur = {}; loops[#loops + 1] = cur
    x, y, sx, sy = a, b, a, b
  end
  local i = 7
  while i <= #W do
    local c = W[i]
    if c == "M" then move(P(i + 1)); i = i + 3
    elseif c == "L" then line(P(i + 1)); i = i + 3
    elseif c == "C" then
      local x1, y1 = P(i + 1)
      local x2, y2 = P(i + 3)
      local x3, y3 = P(i + 5)
      cur[#cur + 1] = { x, y, x1, y1, x2, y2, x3, y3 }
      x, y = x3, y3
      i = i + 7
    elseif c == "R" then                -- Rechteck: Ecke, Breite und Hoehe
      local u, v, w, h = W[i + 1], W[i + 2], W[i + 3], W[i + 4]
      local Q = { u, v, u + w, v, u + w, v + h, u, v + h }
      table.move(Q, 1, 8, #W + 1, W)
      local k = #W - 7
      local q = {}
      for j = 0, 3 do q[j + 1] = { P(k + 2 * j) } end
      for _ = 1, 8 do W[#W] = nil end
      move(q[1][1], q[1][2])
      for j = 2, 5 do line(q[(j - 1) % 4 + 1][1], q[(j - 1) % 4 + 1][2]) end
      i = i + 5
    elseif c == "Z" then
      if cur and (abs(x - sx) + abs(y - sy) > 1e-9) then line(sx, sy) end
      i = i + 1
    else i = i + 1 end
  end
  local L = {}
  for _, l in ipairs(loops) do
    if #l > 0 then
      local c = R.path(l)
      if #c > 1 and c.area then c.free = true; L[#L + 1] = c end
    end
  end
  if #L == 0 then return end
  return R.join(L)
end
local function numbers(str)
  local W = {}
  for w in str:gmatch("%S+") do W[#W + 1] = K.eval(w) or 0 end
  return W
end
function shape.ellipse(str)
  local W = numbers(str)
  return R.ellipse(W[1], W[2], W[3], W[4], W[5])
end
-- zufaellige glatte Form mit dem Flaecheninhalt pi r^2
function shape.blob(str)
  local W = numbers(str)
  local x, y, r, seed, wobble = W[1], W[2], W[3], W[4], max(0, min(0.8, W[5]))
  local g = require("hhgym-base-num").rng(math.floor(seed) * 7919 + 13)
  for _ = 1, 5 do g.uniform() end
  local n, P = 8, {}
  for i = 1, n do
    local a = 2 * pi * (i - 1 + 0.5 * (g.uniform() - 0.5)) / n
    local s = 1 + wobble * (2 * g.uniform() - 1)
    P[i] = { s * cos(a), s * sin(a) }
  end
  local q = r * math.sqrt(pi / R.smooth(P, 0.33).area)
  for i = 1, n do P[i] = { x + q * P[i][1], y + q * P[i][2] } end
  return R.smooth(P, 0.33)
end

------------------------------------------------------------------------
-- 2. Zahlenbereiche: ineinanderliegende Formen, innen der kleinste Bereich
------------------------------------------------------------------------
-- \mathbb{Q}^{+} -> Q^+
function X.plain(e)
  e = e:gsub("\\protect%s*", ""):gsub("\\mathbb%s*{?%s*(%a)%s*}?", "%1"):gsub("\\mathbf%s*{?%s*(%a)%s*}?", "%1"):gsub("\\setsdomain%s*{(%a)}", "%1")
  return (e:gsub("(%u)%s*%^%s*{%s*([%+%-])%s*}", "%1^%2"):gsub("(%u)%s*%^%s*([%+%-])", "%1^%2"))
end
-- Teil einer Form rechts (s = 1) oder links (s = -1) der Geraden x = 0, ohne den
-- Streifen |x| < g der innersten Form
local function half(c, s, g, inmost)
  local b = R.bbox(c)
  local far = s * (b[3] - b[1] + 9)
  local L = { c, R.rect(0, b[2] - 1, far, b[4] + 1) }
  if g > 0 then L[3], L[4] = R.rect(-g, b[2] - 2, g, b[4] + 2), inmost end
  local G = R.arrange(L):region(function(k) return k & 3 == 3 and k & 12 ~= 12 end)
  return R.path(G.loops[1])
end
local dkinds = { rounded = true, rectangle = true, ellipse = true, circle = true }
local function domains(C, m)
  local Z = require("hhgym-base-numbersets")
  local D, seen, signed = {}, {}, false
  for _, d in ipairs(items(m.domains)) do
    d = X.plain(d:gsub("[%$ ]", "")):gsub("(%u)([%+%-])$", "%1^%2")
    local name, sign = d:match("^(%u)%^?([%+%-]?)$")
    local l = name and Z.level[name]
    if not l or (sign ~= "" and (l < 2 or l > 4)) then
      warn("domains: '" .. d .. "' unbekannt (N, Z, Q, R, C, H; mit Vorzeichen Z^+, Z^-, Q^+, Q^-, R^+, R^-)")
    elseif not seen[d] then
      seen[d] = true
      local v = sign == "+" and 1 or sign == "-" and -1 or 0
      if v ~= 0 then signed = true end
      D[#D + 1] = { d, l, v, name }
    end
  end
  if #D == 0 then D = { { "N", 1, 0, "N" }, { "Z", 2, 0, "Z" }, { "Q", 3, 0, "Q" }, { "R", 4, 0, "R" } } end
  local rank = { [1] = 0, [-1] = 1, [0] = 2 }
  table.sort(D, function(a, b) if a[2] ~= b[2] then return a[2] < b[2] end return rank[a[3]] < rank[b[3]] end)
  local kind = m.shape or "rounded"
  if not dkinds[kind] then warn("shape=" .. kind .. " unbekannt (rounded, rectangle, ellipse, circle)"); kind = "rounded" end
  local round = kind == "ellipse" or kind == "circle"
  local shown = items(m.names)
  local sets, names = {}, {}
  C.level, C.sign, C.zero, C.shape, C.given = {}, {}, K.bool(m.zero, true), {}, {}
  -- Stelle fuer einen Namen innen am Rand einer Ellipse, t in Grad
  local function inner(x, y, a, b, t)
    t = math.rad(t)
    local rx, ry = a * cos(t), b * sin(t)
    local h = math.sqrt((rx / a ^ 2) ^ 2 + (ry / b ^ 2) ^ 2)
    return x + rx - 0.3 * rx / a ^ 2 / h, y + ry - 0.3 * ry / b ^ 2 / h
  end
  local minus, plus, has2 = false, false, false
  for _, d in ipairs(D) do
    if d[3] < 0 then minus = true elseif d[3] > 0 then plus = true end
    if d[2] == 2 then has2 = true end
  end
  -- ohne 0 in N bleibt zwischen den Vorzeichen ein Streifen fuer die Null
  local g = signed and minus and not C.zero and (plus or (seen.N and has2)) and 0.35 or 0
  local ring = seen.N and not has2 and 1 or 0
  local lowest
  local base = {}                      -- mit Vorzeichen: Form der Stufe l
  if signed then
    local j = ring
    for l = 2, 6 do
      local here = false
      for _, d in ipairs(D) do if d[2] == l then here = true end end
      if here then
        local B
        if round then
          local a, b = 2.1 + 1.1 * j, 1.15 + 0.72 * j
          if kind == "circle" then a = 1.7 + 0.9 * j; b = a end
          if l == 6 then a = a + 0.8; b = kind == "circle" and a or b end   -- lange Zahlen
          B = { a = a, b = b, c = R.ellipse(0, 0, a, b) }
        else
          B = { x = 1.75 + 1.25 * j + (l == 6 and 1 or 0), y = 1.5 + 0.8 * j }
          B.c = R.rect(-B.x, -0.25 * j, B.x, B.y, kind == "rectangle" and 0 or 0.35)
        end
        base[l] = B
        lowest = lowest or B
        j = j + 1
      end
    end
  end
  for k, d in ipairs(D) do
    local name = "\\setsdomain{" .. d[4] .. "}" .. (d[3] > 0 and "^{+}" or d[3] < 0 and "^{-}" or "")
    if d[1] == "N" and seen["Z^+"] then name = name .. "=\\setsdomain{Z}^{+}" end
    sets[k], names[k] = d[1], shown[k] or "$" .. name .. "$"
    C.level[k], C.sign[k] = d[2], d[3]
    local w = names[k]:match("^%$") and 0.3 or 0.1 * (utf8.len(names[k]) or #names[k]) + 0.1
    local j, c, t = k - 1, nil, nil
    if signed then
      local s, B = d[3], base[d[2]]
      if d[2] == 1 then s, B = 1, base[2] end
      if not B then                    -- N ohne ganze Zahlen: eigene Form rechts der Mitte
        if round then
          local a = kind == "circle" and 0.95 or 1.2
          local b = kind == "circle" and a or 0.8
          c = R.ellipse(a + 0.2 + g, 0, a, b)
          local x, y = inner(a + 0.2 + g, 0, a, b, 110)
          t = { x, y, anchor = "center", x = x, y = y, w = w }
        else
          c = R.rect(g + 0.25, 0, g + 2, 1.3, kind == "rectangle" and 0 or 0.35)
          t = { g + 0.33, 1.22, anchor = "north west" }
        end
      else
        c = s == 0 and B.c or half(B.c, s, g, lowest.c)
        local g = B == lowest and g or 0
        if round then
          local x, y
          if s == 0 then x, y = inner(0, 0, B.a, B.b, seen[d[4] .. "^-"] and 150 or 125)
          else x = s * (g + 0.35); y = B.b * math.sqrt(1 - (x / B.a) ^ 2) - 0.3 end
          t = { x, y, anchor = "center", x = x, y = y, w = w }
        elseif s == 0 then t = { -B.x + 0.08, B.y - 0.08, anchor = "north west" }
        elseif s > 0 then t = { g + 0.06, B.y - 0.08, anchor = "north west" }
        else t = { -g - 0.06, B.y - 0.08, anchor = "north east" } end
      end
    elseif round then
      local a, b = 1.45 + 0.95 * j, 0.95 + 0.62 * j
      local x = 0.6 * j
      if kind == "circle" then a = 1.1 + 0.75 * j; b = a; x = 0.45 * j end
      if d[2] == 6 then a = a + 0.5; x = x + 0.5; b = kind == "circle" and a or b end
      c = R.ellipse(x, 0, a, b)
      local tx, ty = inner(x, 0, a, b, kind == "circle" and 70 or 62)
      t = { tx, ty, anchor = "center", x = tx, y = ty, w = w }
    else
      local x1, y1, x2, y2 = -0.25 * j, -0.25 * j, 2.4 + 1.75 * j + (d[2] == 6 and 0.9 or 0), 1.7 + 0.75 * j
      c = R.rect(x1, y1, x2, y2, kind == "rectangle" and 0 or 0.35)
      t = { x1 + 0.08, y2 - 0.08, anchor = "north west" }
    end
    if d[1] == "Z^+" and seen.N then names[k] = "$ $" end   -- fallen zusammen
    if d[1] == "N" and seen["Z^+"] then w = 0.65 end
    if not t.x then t.x, t.y, t.w = t[1] + (t.anchor == "north east" and -w or w), t[2] - 0.28, w end
    C.shape[k], C.given[k] = c, t
  end
  m.sets = table.concat(sets, ",")
  for i, v in ipairs(names) do names[i] = "{" .. v .. "}" end
  m.names = table.concat(names, ",")
  if m.universe == nil then m.universe = "false" end
end
-- Zahlen in den kleinsten passenden Bereich
function X.numbers(C, L, lists, quiet)
  local Z = require("hhgym-base-numbersets")
  for i = 1, #C.level do lists[#lists + 1] = { i = i, items = {} } end
  local base = #lists - #C.level
  lists[#lists + 1] = { i = 0, items = {} }
  for _, s in ipairs(L) do
    local k, tex, v = Z.classify(s, C.zero)
    if not k then
      if not quiet then warn("Zahl '" .. s .. "' nicht erkannt: " .. tostring(tex) .. "; mit elements={...} von Hand einordnen") end
    else
      local found
      for i, l in ipairs(C.level) do
        local g = C.sign[i]
        if l >= k and (g == 0 or (k <= 4 and (g * v > 0 or (v == 0 and g > 0 and C.zero)))) then table.insert(lists[base + i].items, "$" .. tex .. "$"); found = true end
      end
      if not found then
        if not quiet then warn("Zahl '" .. s .. "' liegt in keinem der Bereiche") end
        if C.m.universe ~= "false" then table.insert(lists[#lists].items, "$" .. tex .. "$") end
      end
    end
  end
end

------------------------------------------------------------------------
-- 3. Szene
------------------------------------------------------------------------
-- vor der Auswertung von sets= und names=
function X.prepare(C, m, order)
  if m.domains then return domains(C, m) end
  local byname, L = {}, {}
  for _, it in ipairs(order) do
    local n = it.k:match("^shape%s+(%S.*)$")
    if n and not n:match("^name ") and not n:match("^at ") and not n:match("^color ") and not n:match("^style ") then
      if not byname[n] then L[#L + 1] = n end
      local kind, data = K.stripbraces(it.v or ""):match("^(%a+):%s*(.*)$")
      local c = kind and shape[kind] and shape[kind](data)
      if c then byname[n] = c else warn("Form der Menge '" .. n .. "' ist leer oder nicht geschlossen"); byname[n] = R.ellipse(0, 0, 1) end
    end
  end
  if #L == 0 then return end
  if m.sets == nil then m.sets = "{" .. table.concat(L, "},{") .. "}" end
  C.shape, C.want, C.styles = {}, {}, {}
  local shown, sets = items(m.names), items(m.sets)
  local known, col, any = {}, items(m.colors), false
  for i, s in ipairs(sets) do
    known[s] = true
    C.shape[i] = byname[s]
    C.want[i] = m["shape at " .. s]
    C.styles[i] = m["shape style " .. s]
    if m["shape name " .. s] then shown[i] = m["shape name " .. s]; any = true end
    if m["shape color " .. s] then C.color = C.color or {}; C.color[i] = m["shape color " .. s] end
  end
  for _, s in ipairs(L) do if not known[s] then warn("Menge '" .. s .. "' steht nicht in sets=") end end
  if any then
    local t = {}
    for i = 1, #sets do t[i] = "{" .. (shown[i] or (sets[i]:match("^%a$") and "$" .. sets[i] .. "$" or sets[i])) .. "}" end
    m.names = table.concat(t, ",")
  end
end

local anchors = { "west", "south west", "south", "south east", "east", "north east", "north", "north west" }
-- groesster Abstand des Randes in Richtung a, von (x, y) aus
local function ray(P, x, y, a)
  local u, v, best = cos(a), sin(a), 0
  for _, Q in ipairs(P) do
    for i = 1, #Q do
      local p, q = Q[i], Q[i % #Q + 1]
      local e = (p[1] - x) * v - (p[2] - y) * u
      local f = (q[1] - x) * v - (q[2] - y) * u
      if (e > 0) ~= (f > 0) then
        local t = e / (e - f)
        local d = (p[1] + t * (q[1] - p[1]) - x) * u + (p[2] + t * (q[2] - p[2]) - y) * v
        if d > best then best = d end
      end
    end
  end
  return best
end
local function flat(c)
  local L = {}
  for i, l in ipairs(c.parts or { c }) do
    L[i] = {}
    for _, b in ipairs(l) do
      for k = 0, 7 do L[i][#L[i] + 1] = { R.point(b, k / 8) } end
    end
  end
  return L
end
-- nach den Kreisen des Kerns: Kurven, Mittelpunkte und Plaetze der Namen
function X.place(C, bb)
  if not C.shape then return end
  local n = C.n
  local F = {}
  for i = 1, n do
    if C.shape[i] then
      C.curves[i] = C.shape[i]
      local b = R.bbox(C.curves[i])
      C.P[i] = { (b[1] + b[3]) / 2, (b[2] + b[4]) / 2 }
    end
    R.bbox(C.curves[i], bb)
    F[i] = flat(C.curves[i])
    if C.color and C.color[i] then C.colors[i] = C.color[i] end
  end
  C.tip = C.given or {}
  if not C.given then
    local at = items(C.m["names at"])
    local function clear(x, y, skip)       -- Abstand zu allen Linien
      local d = huge
      for i, L in ipairs(F) do
        for _, Q in ipairs(L) do
          for _, p in ipairs(Q) do d = min(d, (p[1] - x) ^ 2 + (p[2] - y) ^ 2) end
        end
      end
      d = math.sqrt(d)
      for k = 1, skip - 1 do
        local t = C.avoid[k]
        d = min(d, math.sqrt((t[1] - x) ^ 2 + (t[2] - y) ^ 2) - 0.3)
      end
      return d
    end
    for i = 1, n do
      local x, y = C.P[i][1], C.P[i][2]
      local w = C.names[i]:match("^%$") and 0.2 or 0.09 * (utf8.len(C.names[i]) or #C.names[i]) + 0.05
      local want = C.want[i] or at[i]
      local function spot(a)
        local d = ray(F[i], x, y, a)
        local tx, ty = x + d * cos(a), y + d * sin(a)
        return tx, ty, tx + (0.08 + w) * cos(a), ty + 0.27 * sin(a)
      end
      local a
      if want and want:find(",") then
        local p = K.splittop(want:match("^%((.*)%)$") or want)
        local px, py = K.eval(p[1]), K.eval(p[2])
        if px and py then C.tip[i] = { px, py, anchor = "center" }; C.avoid[i] = { px, py, w } end
      elseif want then a = K.eval(want) end
      if not C.tip[i] then
        if not a then
          local best = -huge
          for k = 0, 23 do
            local t = 135 - 15 * k
            local _, _, lx, ly = spot(math.rad(t))
            -- Abstand nur zur eigenen Linie ist immer klein: Enden des Namens pruefen
            local s = min(clear(lx, ly, i), clear(lx + w * 0.8, ly, i), clear(lx - w * 0.8, ly, i), 0.24)
            local inside = 0
            for j = 1, n do if j ~= i and ray(F[j], lx, ly, 0.3) > 0 and ray(F[j], lx, ly, 0.3 + pi) > 0 then inside = inside + 1 end end
            s = s - 0.05 * inside + 0.02 * cos(math.rad(t - 135)) + (math.sin(math.rad(t)) > 0 and 0.01 or 0)
            if s > best + 1e-9 then best, a = s, t end
          end
        end
        local tx, ty, lx, ly = spot(math.rad(a))
        C.tip[i] = { tx, ty, anchor = anchors[math.floor(a / 45 + 0.5) % 8 + 1] }
        C.avoid[i] = { lx, ly, w }
        if not C.m.margin then
          bb[1], bb[3] = min(bb[1], lx - w + 0.3), max(bb[3], lx + w - 0.3)
        end
      end
    end
  else
    for i, t in ipairs(C.given) do C.avoid[i] = { t.x, t.y, t.w } end
  end
end

-- Teilmengen mit ihrem Ausdruck oder einem Text beschriften; Zahlen weichen aus
function X.subsets(C, L, codes, region, mathy)
  C.sub = {}
  for _, e in ipairs(L) do
    local expr, text = e:match("^(.-)%s*=%s*(.*)$")
    expr = expr or e
    local t = codes(C, expr)
    local G = t and region(C, t)
    if G and #G.pieces == 0 then warn("Bereich '" .. expr .. "' ist leer")
    elseif G then
      if text then text = K.stripbraces(text) end
      local w = text and not text:find("%$") and 0.09 * (utf8.len(text) or #text) + 0.05 or 0.5
      local p = G.pieces[1]
      p.avoid = {}
      for i, a in ipairs(C.avoid) do p.avoid[i] = { a[1], a[2], a[3] + w - 0.2 } end
      local x, y = R.pole(p, 1, 3, max(1, min(3, w / 0.25)))
      C.sub[#C.sub + 1] = { x, y, text = text and mathy(text) or "$" .. S.tex((S.parse(C.level and X.plain(expr) or expr, C.sets)), C.tex) .. "$" }
      C.avoid[#C.avoid + 1] = { x, y, w }
    end
  end
end

------------------------------------------------------------------------
-- 4. Flaechentreue Diagramme
------------------------------------------------------------------------
function X.fit(scene, system, str)
  local C = scene(str)
  local m, n = C.m, C.n
  local E = require("hhgym-base-euler")
  local w = {}
  local form = m.proportional or "circles"
  if form == "true" or form == true then form = "circles" end
  if form ~= "circles" and form ~= "ellipses" then warn("proportional=" .. form .. " unbekannt (circles, ellipses)"); form = "circles" end
  local topo = m.empty ~= nil
  if topo then
    for c = 1, (1 << n) - 1 do w[c] = 1 end
    for _, e in ipairs(items(m.empty)) do
      local a, err = S.parse(e, C.sets)
      if a then for c, v in pairs(S.codes(a, n)) do if v and c > 0 then w[c] = 0 end end
      else warn("Ausdruck '" .. e .. "': " .. err) end
    end
  else
    local Y = system(C, K.stripbraces(m.fit), true)
    local open = false
    for c = 1, (1 << n) - 1 do
      w[c] = Y:value({ [c] = true })
      if not w[c] then w[c] = 0; open = true end
      if w[c] < 0 then w[c] = 0 end
    end
    if open then warn("proportional: nicht alle Anzahlen sind bestimmt; unbekannte gelten als 0") end
  end
  local F
  if topo then
    local ok = {}
    for c, v in ipairs(w) do ok[c] = v > 0 end
    F = E.layout(n, ok, m.proportional and { form })
  else F = E.fit(n, w, form) end
  if not F then
    warn(topo and "empty: es bleibt kein Bereich uebrig" or "proportional: keine Anzahlen angegeben (counts={...} als Option der Szene)")
    return "", "0"
  end
  E.align(F, C.P)
  local r, r0 = 0, C.r[1]
  for i = 1, n do r = max(r, math.sqrt(F.shapes[i][3] * F.shapes[i][4])); r0 = max(r0, C.r[i]) end
  local q, L = r0 / r, {}
  for i, s in ipairs(F.shapes) do
    L[i] = ("shape %s={ellipse: %.6f %.6f %.6f %.6f %.5f}"):format(C.sets[i], q * s[1], q * s[2], q * s[3], q * s[4], s[5])
  end
  if topo then
    if not F.good then warn("empty: mit Kreisen und Ellipsen laesst sich die gewuenschte Lage nicht genau erreichen; eigene Formen mit \\setsShape zeichnen") end
  elseif F.error > 0.005 then
    warn(("proportional=%s: die Flaechenanteile weichen um bis zu %.1f Prozentpunkte von den Anzahlen ab%s"):format(form,
      100 * F.error, form == "circles" and "; proportional=ellipses ist genauer" or ""))
  end
  return table.concat(L, ",") .. ",", K.fmt(100 * F.error, 3)
end

return X
