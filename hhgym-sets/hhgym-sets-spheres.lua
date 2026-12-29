-- hhgym-sets-spheres.lua -- Bibliothek spheres: Mengen als Kugeln im Raum
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Rechnung: hhgym-sets-calc-spheres.lua. Die Flaechen werden als PNG-Bild berechnet, alle
-- Linien und Texte darueber sind Vektoren.
local N = {}
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local B = require("hhgym-sets-calc-spheres")
local PNG = require("hhgym-base-png")
local S = require("hhgym-sets-calc-sets")
local View = require("hhgym-base-view")
local T = require("hhgym-sets")
local items, set_names = T.tools.items, T.tools.names
local warn = K.warner("hhgym-sets")
local fmt = K.fmt
local sqrt, abs, min, max, huge, floor = math.sqrt, math.abs, math.min, math.max, math.huge, math.floor
local out

local function num(v, default, what)
  if v == nil or v == true then return default end
  local x = K.eval(v)
  if not x then warn(what .. "=" .. v .. " ist keine Zahl") end
  return x or default
end

-- Kugeln aus den Optionen
local function spheres(m, n)
  local r0 = num(m.radius, 1.5, "radius")
  local P, r = B.layout(min(n, 4), r0, num(m.distance, 1.27 * r0, "distance"))
  for i = 5, n do P[i], r[i] = { 0, 0, 0 }, r0 end
  for i, e in ipairs(items(m.radii)) do if i <= n then r[i] = num(e, r0, "radii") end end
  for i, e in ipairs(items(m.positions)) do
    local p = K.splittop(e:match("^%((.*)%)$") or e)
    local q = { K.eval(p[1]), K.eval(p[2]), K.eval(p[3]) }
    if i <= n and q[1] and q[2] and q[3] then P[i] = q
    elseif i <= n then warn("positions: '" .. e .. "' ist kein Punkt (x,y,z)") end
  end
  return P, r
end
-- "z=0.3" oder "0.3" -> Achse, Wert
local function plane(v, what)
  local a, x = tostring(v):match("^%s*([xyz])%s*=(.*)$")
  x = K.eval(x or v)
  if not x then warn(what .. "=" .. tostring(v) .. ": z=<Zahl> erwartet") return end
  return a or "z", x
end

-- ebener Schnitt fuer setsscene: Mittelpunkte und Radien in die Szene eintragen
function N.section(C, m, n)
  local axis, value = plane(m.section, "section")
  if not axis then return end
  local P, r = spheres(m, n)
  local L = B.section(P, r, axis, value)
  local pos, rad = {}, {}
  C.missing = {}
  local bb = { huge, huge, -huge, -huge }
  for i, c in ipairs(L) do
    pos[i] = ("{(%.6f,%.6f)}"):format(c[1], c[2])
    rad[i] = ("%.6f"):format(c[3] or 0)
    if not c[3] then C.missing[i] = true end
    bb = { min(bb[1], c[1] - r[i]), min(bb[2], c[2] - r[i]), max(bb[3], c[1] + r[i]), max(bb[4], c[2] + r[i]) }
  end
  m.positions, m.radii = table.concat(pos, ","), table.concat(rad, ",")
  -- Rahmen fuer alle Schnitte in dieser Richtung gleich gross
  m.frame = m.frame or ("{(%f,%f)},{(%f,%f)}"):format(bb[1] - 0.6, bb[2] - 0.6, bb[3] + 0.6, bb[4] + 0.6)
end

------------------------------------------------------------------------
-- Bild
------------------------------------------------------------------------
local known = D.set("sets;names;show names;view;radius;distance;positions;radii;color;colored;colors;opacity;shells;explode;cut;labels;resolution;solution;blank;edges;rgb")
local light
do local l = { -0.45, 0.6, 0.85 }; local q = sqrt(l[1] ^ 2 + l[2] ^ 2 + l[3] ^ 2); light = { l[1] / q, l[2] / q, l[3] / q } end

local function shade(c, nx, ny, nz, inner)
  local d = nx * light[1] + ny * light[2] + nz * light[3]
  local k = 0.6 + 0.42 * max(d, 0) - 0.14 * max(-d, 0)
  if inner then k = 0.82 * k end
  -- Glanz: Halbvektor zwischen Licht und Blick
  local hz = light[3] + 1
  local q = sqrt(light[1] ^ 2 + light[2] ^ 2 + hz * hz)
  local g = max((nx * light[1] + ny * light[2] + nz * hz) / q, 0) ^ 40 * (inner and 0.12 or 0.3)
  return min(1, c[1] * k + g), min(1, c[2] * k + g), min(1, c[3] * k + g)
end

local function picture(q, o, G)
  local W, P, r, n = G.W, G.P, G.r, G.n
  local bb = { huge, huge, -huge, -huge }
  local function add(x1, y1, x2, y2) bb = { min(bb[1], x1), min(bb[2], y1), max(bb[3], x2), max(bb[4], y2) } end
  for _, b in ipairs(W.bodies) do if b.box[1] < b.box[3] then add(table.unpack(b.box)) end end
  if G.glass then for i = 1, n do add(P[i][1] - r[i], P[i][2] - r[i], P[i][1] + r[i], P[i][2] + r[i]) end end
  if bb[1] > bb[3] then return end
  local res = min(max(num(o.resolution, 220, "resolution"), 30), 600) / 2.54
  local nx, ny = math.ceil((bb[3] - bb[1]) * res), math.ceil((bb[4] - bb[2]) * res)
  local hx, hy = (bb[3] - bb[1]) / nx, (bb[4] - bb[2]) / ny
  local rows, char, byte = {}, string.char, PNG.byte
  local op, shell = G.opacity, G.shell
  local gray = q.bw
  local clear = char(255, 255, 255, 0)
  -- Kennzahl der Flaeche an jedem 3. Punkt, fuer den Platz der Beschriftung
  local map, step = {}, 3
  local lz, li = {}, {}
  for j = 1, ny do
    local y = bb[4] - (j - 0.5) * hy
    local row, mrow = {}, j % step == 0 and {} or nil
    for i = 1, nx do
      local x = bb[1] + (i - 0.5) * hx
      local z, k, s, c, vx, vy, vz = W:hit(x, y)
      local R, Gr, Bl, A = 0, 0, 0, 0
      if G.glass then      -- Glaskugeln vor dem Koerper, von vorn nach hinten
        local m = 0
        for a = 1, n do
          local p = P[a]
          local dx, dy = x - p[1], y - p[2]
          local t = r[a] * r[a] - dx * dx - dy * dy
          if t > 0 then
            t = sqrt(t)
            for e = 1, 2 do
              local w = e == 1 and p[3] + t or p[3] - t
              if not z or w > z + 1e-6 then
                local b = m
                while b > 0 and lz[b] < w do lz[b + 1], li[b + 1] = lz[b], li[b]; b = b - 1 end
                lz[b + 1], li[b + 1] = w, a
                m = m + 1
              end
            end
          end
        end
        for b = 1, m do
          local a = li[b]
          local p, h = P[a], abs(lz[b] - P[a][3]) / r[a]
          local al = op * (0.45 + 0.55 * (1 - h) ^ 2)
          local u, v, w = (x - p[1]) / r[a], (y - p[2]) / r[a], h
          local cr, cg, cb
          if lz[b] > p[3] then cr, cg, cb = shade(shell[a], u, v, w) else cr, cg, cb = shell[a][1], shell[a][2], shell[a][3] end
          local f = (1 - A) * al
          R, Gr, Bl, A = R + f * cr, Gr + f * cg, Bl + f * cb, A + f
        end
      end
      if z then
        local cr, cg, cb = shade(G.color(k, s, c), vx, vy, vz, s < 0)
        if s == 0 then local e = G.color(k, s, c); cr, cg, cb = e[1], e[2], e[3] end
        local f = 1 - A
        R, Gr, Bl, A = R + f * cr, Gr + f * cg, Bl + f * cb, 1
      end
      if A < 0.004 then row[i] = clear
      else
        R, Gr, Bl = R / A, Gr / A, Bl / A
        if gray then R = 0.3 * R + 0.59 * Gr + 0.11 * Bl; Gr, Bl = R, R end
        row[i] = char(byte(R), byte(Gr), byte(Bl), byte(A))
      end
      if mrow and i % step == 0 then mrow[i // step] = z and (G.cut and (s == 0 and c or 0) or k) or 0 end
    end
    rows[j] = table.concat(row)
    if mrow then map[j // step] = mrow end
  end
  local file = q.outfile:gsub("%.tex$", "") .. ".png"
  PNG.write(file, nx, ny, rows, { alpha = true })
  out:track(bb[1], bb[2]); out:track(bb[3], bb[4])
  out:emit("\\setsImage{" .. file .. "}" .. ("{%s}{%s}{%s}{%s}"):format(fmt(bb[1], 5), fmt(bb[2], 5), fmt(bb[3], 5), fmt(bb[4], 5)))
  -- freieste Stelle jeder Flaeche: Abstand zum Rand in zwei Durchlaeufen
  local best, d = {}, {}
  local mx, my = nx // step, ny // step
  for j = 0, my + 1 do d[j] = {} for i = 0, mx + 1 do d[j][i] = 0 end end
  for j = 1, my do for i = 1, mx do
    local v = map[j][i]
    if v ~= 0 then
      local a, b = map[j - 1], 0
      if a and a[i] == v and map[j][i - 1] == v and a[i - 1] == v and a[i + 1] == v then b = min(d[j - 1][i], d[j][i - 1], d[j - 1][i - 1] + 0.4, d[j - 1][i + 1] + 0.4) end
      d[j][i] = b + 1
    end
  end end
  for j = my, 1, -1 do for i = mx, 1, -1 do
    local v = map[j][i]
    if v ~= 0 then
      local a, b = map[j + 1], 0
      if a and a[i] == v and map[j][i + 1] == v and a[i - 1] == v and a[i + 1] == v then b = min(d[j + 1][i], d[j][i + 1], d[j + 1][i - 1] + 0.4, d[j + 1][i + 1] + 0.4) end
      d[j][i] = min(d[j][i], b + 1)
      if not best[v] or d[j][i] > best[v].d then best[v] = { d = d[j][i], bb[1] + i * step * hx, bb[4] - j * step * hy } end
    end
  end end
  for _, e in pairs(best) do e.d = e.d * step * hx end      -- in cm
  return best
end

local function curve(style, e)
  out:param(style, e.P, e.dP, e.a, e.b, max(1, math.ceil((e.b - e.a) / (math.pi / 4) - 1e-9)))
end
local function regiontext(tex, n, c)
  local L = {}
  for i = 1, n do if c >> (i - 1) & 1 == 1 then L[#L + 1] = tex[i] end end
  return "$" .. table.concat(L, #table.concat(L) > n and "\\,{\\cap}\\," or "") .. "$"
end

local function draw(q)
  local o, rest = D.split(q.opts, known)
  if o.sets == nil then o.sets = "A,B,C,D" end
  local sets, names, tex = set_names(o)
  local n = #sets
  if n > 5 then warn("Kugeln: hoechstens 5 Mengen"); n = 5; for i = 6, #sets do sets[i] = nil end end
  if n == 5 and not o.positions then warn("fuenf Kugeln brauchen positions={..}; die fuenfte liegt in der Mitte") end
  local P0, r = spheres(o, n)
  local rgb = {}
  for t in (o.rgb or ""):gmatch("[^;]+") do
    local a, b, c = t:match("([%d%.eE%-]+),([%d%.eE%-]+),([%d%.eE%-]+)")
    rgb[#rgb + 1] = { tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 0 }
  end
  local color = rgb[1] or { 0.3, 0.6, 0.8 }
  local own = {}
  for i = 1, n do own[i] = rgb[i + 1] or color end
  -- Ausdruck
  local expr = K.trim(q.args[1])
  local whole = expr == ""
  local f = {}
  if whole then for c = 1, (1 << n) - 1 do f[c] = true end
  else
    local ast, err, hint = S.parse(expr, sets)
    if not ast then warn("Ausdruck '" .. expr .. "': " .. err) return end
    if hint then warn("Ausdruck '" .. expr .. "' mischt Verknuepfungen ohne Klammern; gelesen als " .. S.tex(ast, sets)) end
    local t = S.codes(ast, n)
    if t[0] then warn("Ausdruck '" .. expr .. "': das Aeussere der Kugeln wird nicht gezeichnet") end
    for c = 1, (1 << n) - 1 do f[c] = t[c] or nil end
  end
  -- Ansicht
  local az, el = View.angles(o.view, 20, 22)
  local V = View.new({ az = az, el = el })
  local function turn(p) local x, y = V.proj(p) return { x, y, V.depth(p) } end
  local P = {}
  for i = 1, n do P[i] = turn(P0[i]) end
  local cells = B.cells(P0, r, 56)
  local lost = {}
  for c = 1, (1 << n) - 1 do
    if not cells[c] then
      if f[c] then lost[#lost + 1] = T.cellname({ n = n, sets = sets }, c) end
      f[c] = nil
    end
  end
  if #lost > 0 then warn((whole and "Diese Kugeln zeigen nur %d von %d Bereichen; es fehlen: %s" or "leer sind (%d von %d Bereichen vorhanden): %s"):format(
    (function() local k = 1 for _ in pairs(cells) do k = k + 1 end return k end)(), 1 << n, table.concat(lost, "; "))) end

  local G = { P = P, r = r, n = n }
  local empty = K.bool(o.blank, false) or K.bool(o.solution, false) and not q.solutions
  local cut
  if o.cut then
    local axis, value = plane(o.cut, "cut")
    if axis then
      local a = turn({ axis == "x" and 1 or 0, axis == "y" and 1 or 0, axis == "z" and 1 or 0 })
      cut = { n = a, d = value }
      if a[3] < 0 then cut = { n = { -a[1], -a[2], -a[3] }, d = -value } end
    end
  end
  G.cut = cut
  local explode = num(o.explode, 0, "explode")
  if o.explode == true then explode = 1 end
  local bodies = {}
  if not empty then
    if explode > 0 then
      for c = 1, (1 << n) - 1 do
        if f[c] then
          -- vom gemeinsamen Schwerpunkt der Mittelpunkte weg
          local m, s = { 0, 0, 0 }, {}
          for i = 1, n do for k = 1, 3 do m[k] = m[k] + P0[i][k] / n end end
          for k = 1, 3 do s[k] = explode * (cells[c][k] - m[k]) end
          bodies[#bodies + 1] = { f = { [c] = true }, code = c, shift = turn(s) }
        end
      end
    elseif not (whole and not cut) then bodies[1] = { f = f } end
  end
  G.W = B.world(P, r, bodies, cut)
  G.glass = K.bool(o.shells, explode == 0 and not cut)
  if #bodies == 0 and explode == 0 then G.glass = true end
  local plain = not K.bool(o.colored, (whole or explode > 0 or cut ~= nil) and o.color == nil)
  G.opacity = num(o.opacity, whole and 0.34 or 0.16, "opacity")
  G.shell = own
  local mixed = {}
  function G.color(k, s, c)
    if plain then
      if s ~= 0 then return color end
      return { 0.6 * color[1] + 0.4, 0.6 * color[2] + 0.4, 0.6 * color[3] + 0.4 }
    end
    if s ~= 0 then return own[abs(s)] end
    if not mixed[c] then      -- Schnittflaeche: Mischfarbe, dunkler bei mehr Mengen
      local e, m = { 0, 0, 0 }, 0
      for i = 1, n do if c >> (i - 1) & 1 == 1 then m = m + 1; for h = 1, 3 do e[h] = e[h] + own[i][h] end end end
      local w = 0.62 - 0.14 * (m - 1)
      for h = 1, 3 do e[h] = (1 - w) * e[h] / m + w end
      mixed[c] = e
    end
    return mixed[c]
  end

  out:open(rest)
  local best = picture(q, o, G) or {}
  if G.glass then
    for _, e in ipairs(G.W:circles()) do
      curve(e.kind == "outline" and "sets sphere outline" or e.hidden and "sets sphere hidden" or "sets sphere circle", e)
    end
  end
  if K.bool(o.edges, true) then
    for _, e in ipairs(G.W:edges(plain)) do curve(e.kind == "cut" and "sets body cut" or e.kind == "outline" and "sets body outline" or "sets body edge", e) end
  end
  -- Namen am Umriss, von der Bildmitte weg
  if K.bool(o["show names"], G.glass) then
    local mx, my = 0, 0
    for i = 1, n do mx, my = mx + P[i][1] / n, my + P[i][2] / n end
    for i = 1, n do
      local dx, dy = P[i][1] - mx, P[i][2] - my
      local l = sqrt(dx * dx + dy * dy)
      if n == 1 then dx, dy, l = -1, 1, sqrt(2) elseif l < 0.15 * r[i] then dx, dy, l = 0, 1, 1 end
      dx, dy = dx / l, dy / l
      local a = floor(math.deg(math.atan(dy, dx)) / 45 + 0.5) % 8 + 1
      local anchor = ({ "west", "south west", "south", "south east", "east", "north east", "north", "north west" })[a]
      out:node("sets name,sets name " .. i .. ",anchor=" .. anchor, { P[i][1] + r[i] * dx, P[i][2] + r[i] * dy }, names[i])
    end
  end
  if K.bool(o.labels, whole and not G.glass) and not empty then
    for k, e in pairs(best) do
      local c = cut and k or bodies[k].code
      if c then
        local s = regiontext(tex, n, c)
        if e.d > 0.09 + 0.02 * #s:gsub("\\%a+", ""):gsub("[%${}\\,]", "") then e.text, e.w = s, 0.08 + 0.1 * #s:gsub("\\%a+", "x"):gsub("[%${}\\,]", "") end
      end
    end
    local L = {}
    for _, e in pairs(best) do if e.text then L[#L + 1] = e end end
    table.sort(L, function(a, b) return a.d > b.d end)
    -- grosse Flaechen zuerst; was sich ueberdecken wuerde, bleibt weg
    for k, e in ipairs(L) do
      for h = 1, k - 1 do
        local g = L[h]
        if not g.off and abs(g[1] - e[1]) < g.w + e.w and abs(g[2] - e[2]) < 0.3 then e.off = true end
      end
      if not e.off then out:node("sets sphere label", e, e.text) end
    end
  end
  out:close()
end

function N.run(q)
  out = D.output("sets")
  local ok, err = xpcall(function() draw(q) end, debug.traceback)
  if not ok then warn("interner Fehler bei " .. q.cmd .. ": " .. tostring(err)); out = D.output("sets") end
  out:write(q)
end

return N
