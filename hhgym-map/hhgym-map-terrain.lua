-- hhgym-map-terrain.lua -- Bibliothek terrain von hhgym-map: Hoehen, Hoehenprofile,
-- Sichtlinien, Gelaendebild mit Schummerung, Hoehenlinien
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Wird von hhgym-map.lua bei Bedarf geladen: return function(G, I, OPS).
-- Raster lesen: hhgym-map-calc-dem.lua; mitgelieferte Raster: hhgym-map-dem-<name>.dat.
return function(G, I, OPS)
local D = require('hhgym-map-calc-dem')
local PL = require('hhgym-base-place')
local floor, ceil, abs, max, min, sin, cos, rad, sqrt = math.floor, math.ceil, math.abs, math.max, math.min, math.sin, math.cos, math.rad, math.sqrt
local fmt = string.format
local num, PT = I.num, I.PT
local R = I.EARTH * 1000                                  -- m
local function L(de, en) return I.S().lang == 'en' and en or de end
local function length(s, def)
  if not s then return def end
  local v = PL.length(s)
  return v and v * PT or def
end

---------------------------------------------------------------------------
-- Raster
---------------------------------------------------------------------------
-- Rand und Maschenweite (Grad) der mitgelieferten Raster, fein vor grob
local GRIDS = {
  { 'harz', 10.35, 51.65, 10.95, 51.95 }, { 'zugspitze', 10.85, 47.35, 11.25, 47.60 },
  { 'berlin', 13.05, 52.35, 13.80, 52.70 }, { 'matterhorn', 7.50, 45.85, 7.95, 46.10 },
  { 'elbe', 13.95, 50.80, 14.40, 51.05 }, { 'centraleurope', 5, 45.5, 16, 55.5 },
  { 'europe', -25, 34, 45, 72 }, { 'world', -180, -90, 180, 90 } }
local open = {}
local function grid(name)
  if open[name] == nil then
    local file = name
    for _, g in ipairs(GRIDS) do if g[1] == name then file = 'hhgym-map-dem-' .. name .. '.dat' end end
    local ok, g, err = pcall(D.open, file)
    if not ok or not g then
      I.warn(L('Höhenraster ', 'elevation grid ') .. name .. L(' nicht lesbar', ' cannot be read') .. (err and (': ' .. tostring(err)) or ''))
      g = false
    end
    open[name] = g
  end
  return open[name] or nil
end
-- feinstes Raster, das alle Punkte enthaelt; data kann mehrere eigene Dateien nennen (a.tif;b.tif)
-- best: an jedem Punkt das feinste vorhandene Raster
local function gridfor(data, pts)
  if data == 'best' then
    local c = grid('world')
    return { dx = c.dx, dy = c.dy, z = function(_, lo, la)
      for _, b in ipairs(GRIDS) do
        if lo >= b[2] and lo <= b[4] and la >= b[3] and la <= b[5] then
          local g = grid(b[1])
          return g and g:z(lo, la)
        end
      end
    end }, 'best'
  end
  if data and data ~= '' and data ~= 'auto' then
    local gs = {}
    for f in tostring(data):gmatch('[^;]+') do gs[#gs + 1] = grid(I.trim(f)) end
    if #gs == 1 then return gs[1], data end
    if #gs > 1 then
      return { dx = gs[1].dx, dy = gs[1].dy, z = function(_, lo, la)
        for _, g in ipairs(gs) do if g:covers(lo, la) then return g:z(lo, la) end end
      end }, data
    end
    return nil
  end
  for _, b in ipairs(GRIDS) do
    local ok = true
    for _, p in ipairs(pts) do
      local lo = I.wrap180(p[1])
      if lo < b[2] or lo > b[4] or p[2] < b[3] or p[2] > b[5] then ok = false break end
    end
    if ok then return grid(b[1]), b[1] end
  end
end
local function nice(x, list)                              -- runde Zahl >= x
  if x <= 0 then return 1 end
  local e = 10 ^ floor(math.log(x, 10) + 1e-9)
  for _, m in ipairs(list or { 1, 2, 5, 10 }) do if m * e >= x * (1 - 1e-9) then return m * e end end
  return 10 * e
end
local function digits(st) return max(0, -floor(math.log(st, 10) + 1e-9)) end

---------------------------------------------------------------------------
-- Wege
---------------------------------------------------------------------------
local function between(a, b, t)
  local u, v = { I.vec(a[1], a[2]) }, { I.vec(b[1], b[2]) }
  local w = rad(I.gcdist(a, b))
  if w < 1e-9 then return { a[1], a[2] } end
  local p, q = sin((1 - t) * w) / sin(w), sin(t * w) / sin(w)
  local lo, la = I.lonlat(p * u[1] + q * v[1], p * u[2] + q * v[2], p * u[3] + q * v[3])
  return { lo, la }
end
-- Wegpunkte -> Stuetzpunkte { d (m), z, lon, lat }, Marken { d, name }, Gesamtlaenge
local function waypoints(list)
  local w = {}
  for _, s in ipairs(I.splitplaces(list or '')) do
    local q = I.getpoint(s)
    if q then
      q.label = q.name or (q.city and I.cityname(q.city)) or q.label or (s:match('^[%s%-%d%.]+,') and '' or I.trim(s:match('^([^=]+)=') or s))
      w[#w + 1] = q
    end
  end
  return w
end
local function route(o, n)
  local pts, marks = {}, {}
  if o.file then
    local t, err = D.track(o.file)
    if not t or #t < 2 then I.warn(tostring(err or L('kein Weg in ', 'no track in ') .. o.file)) return nil end
    local d = 0
    for i, p in ipairs(t) do
      if p.d then pts[i] = { p.d * 1000, p.ele }
      else
        if i > 1 then d = d + rad(I.gcdist(t[i - 1], p)) * R end
        pts[i] = { d, p[3], p[1], p[2] }
      end
    end
    -- fehlende Hoehen aus dem Raster
    local need = {}
    for _, p in ipairs(pts) do if not p[2] and p[3] then need[#need + 1] = { p[3], p[4] } end end
    if #need > 0 then
      local g, nm = gridfor(o.data, need)
      if not g then return nil end
      for _, p in ipairs(pts) do if not p[2] then p[2] = g:z(p[3], p[4]) or 0 end end
      pts.source = nm
    end
    -- Marken: Orte der Liste am naechsten Wegpunkt
    for _, w in ipairs(waypoints(o.list)) do
      local best, bd
      for _, p in ipairs(pts) do
        if p[3] then local e = I.gcdist(w, { p[3], p[4] }) if not bd or e < bd then best, bd = p, e end end
      end
      if best then marks[#marks + 1] = { best[1], w.label, best[2] } end
    end
    return pts, marks, pts[#pts][1]
  end
  local w = waypoints(o.list)
  if #w < 2 then return nil end
  local total, leg = 0, {}
  for i = 2, #w do leg[i] = rad(I.gcdist(w[i - 1], w[i])) * R total = total + leg[i] end
  local d = 0
  for i = 1, #w do
    if i > 1 then
      local k = max(2, ceil(n * leg[i] / total))
      for j = 1, k do
        local q = between(w[i - 1], w[i], j / k)
        pts[#pts + 1] = { d + leg[i] * j / k, nil, q[1], q[2] }
      end
      d = d + leg[i]
    else pts[1] = { 0, nil, w[1][1], w[1][2] } end
    marks[i] = { d, w[i].label }
  end
  local all = {}
  for i, p in ipairs(pts) do all[i] = { p[3], p[4] } end
  local g, nm = gridfor(o.data, all)
  if not g then return nil end
  for _, p in ipairs(pts) do p[2] = g:z(p[3], p[4]) or 0 end
  for _, m in ipairs(marks) do
    for _, p in ipairs(pts) do if abs(p[1] - m[1]) < 1e-3 then m[3] = p[2] end end
  end
  pts.source, pts.dx = nm, g.dx
  return pts, marks, total
end
-- Anstieg und Abstieg: Schwankungen unter der Schwelle zaehlen nicht
local function climb(pts, thr)
  local up, down = 0, 0
  local ref, dir = pts[1][2], 0
  local ext = ref
  for _, p in ipairs(pts) do
    local z = p[2]
    if dir == 0 then
      if z - ref >= thr then dir, ext = 1, z elseif ref - z >= thr then dir, ext = -1, z end
    elseif dir == 1 then
      if z > ext then ext = z elseif ext - z >= thr then up = up + ext - ref ref, ext, dir = ext, z, -1 end
    else
      if z < ext then ext = z elseif z - ext >= thr then down = down + ref - ext ref, ext, dir = ext, z, 1 end
    end
  end
  if dir == 1 then up = up + ext - ref elseif dir == -1 then down = down + ref - ext end
  return up, down
end
local function setheight(name, z) I.setvalue(name, I.numtext(z, 0) .. '\\,m', fmt('%.2f', z)) end
local function kmtext(m, dig)
  local km = m / 1000
  return I.numtext(km, dig or (km < 10 and 2 or (km < 100 and 1 or 0))) .. '\\,km'
end

OPS.elevation = function(o)
  local q = I.getpoint(o.at)
  if not q then return end
  local g, nm = gridfor(o.data, { q })
  local z = g and g:z(I.wrap180(q[1]), q[2])
  if not z then I.warn(L('keine Höhe für ', 'no elevation for ') .. o.at) return end
  setheight(o.name, z)
  I.setvalue(o.name .. '-data', nm, '0')
  local m = rad(g.dy or g.dx) * R
  I.setvalue(o.name .. '-spacing', m < 950 and I.numtext(m, 0) .. '\\,m' or I.numtext(m / 1000, 1) .. '\\,km', fmt('%.1f', m))
end

---------------------------------------------------------------------------
-- Diagramm: Achsen und Flaeche
---------------------------------------------------------------------------
local function solutionmode(o)
  if not I.bool(o.blank) then return true, '' end
  if I.S().solutions then return true, ',map profile solution' end
  return false, ''
end
-- f: { x, y, w, h, len (m), lo, hi }; zeichnet Gitter und Beschriftung
local function axes(f, o)
  local function X(d) return f.x + d / f.len * f.w end
  local function Y(z) return f.y + (z - f.lo) / (f.hi - f.lo) * f.h end
  f.X, f.Y = X, Y
  local dstep = o.dstep and tonumber(o.dstep) * 1000 or nice(f.len / max(2, f.w / (1.5 * PT)))
  local zstep = f.zstep
  if o.grid ~= 'false' then
    for z = ceil(f.lo / zstep - 1e-9) * zstep, f.hi + 1e-6, zstep do
      I.emit(fmt('\\draw[map profile grid] (%spt,%spt) -- (%spt,%spt);\n', num(f.x), num(Y(z)), num(f.x + f.w), num(Y(z))))
    end
  end
  for z = ceil(f.lo / zstep - 1e-9) * zstep, f.hi + 1e-6, zstep do
    I.emit(fmt('\\draw[map profile axis] (%spt,%spt) -- +(-3pt,0);\n\\node[map profile tick,anchor=east] at (%spt,%spt) {%s};\n',
      num(f.x), num(Y(z)), num(f.x - 4), num(Y(z)), I.numtext(z, digits(zstep))))
  end
  local dg = digits(dstep / 1000)
  for d = 0, f.len * 1.000001, dstep do
    I.emit(fmt('\\draw[map profile axis] (%spt,%spt) -- +(0,-3pt);\n\\node[map profile tick,anchor=north] at (%spt,%spt) {%s};\n',
      num(X(d)), num(f.y), num(X(d)), num(f.y - 4), I.numtext(d / 1000, dg)))
  end
  I.emit(fmt('\\draw[map profile axis] (%spt,%spt) -- (%spt,%spt) -- (%spt,%spt);\n', num(f.x), num(f.y + f.h), num(f.x), num(f.y), num(f.x + f.w), num(f.y)))
  if o.axes ~= 'false' then
    I.emit(fmt('\\node[map profile axis label,anchor=north] at (%spt,%spt) {%s};\n', num(f.x + f.w / 2), num(f.y - 13), L('Entfernung in km', 'Distance in km')))
    I.emit(fmt('\\node[map profile axis label,anchor=south,rotate=90] at (%spt,%spt) {%s};\n', num(f.x - 25), num(f.y + f.h / 2), L('Höhe in m', 'Elevation in m')))
  end
end
local function heightrange(o, lo, hi, h)
  if o.zrange then
    local a, b = tostring(o.zrange):match('^%s*(%-?[%d%.]+)%s*[:;,]%s*(%-?[%d%.]+)')
    if a then lo, hi = tonumber(a), tonumber(b) end
    return lo, hi, o.zstep and tonumber(o.zstep) or nice((hi - lo) / max(2, h / (0.7 * PT)))
  end
  local st = o.zstep and tonumber(o.zstep) or nice(max(1, hi - lo) / max(2, h / (0.7 * PT)))
  -- Nullhoehe zeigen, wenn sie nahe ist
  if lo > 0 and lo < 0.35 * hi then lo = 0 end
  lo, hi = floor(lo / st) * st, ceil((hi + 0.04 * (hi - lo)) / st) * st
  if hi <= lo then hi = lo + st end
  return lo, hi, st
end
local function curve(f, pts, i0, i1)
  local p = {}
  local lx
  for i = i0 or 1, i1 or #pts do
    local x, y = f.X(pts[i][1]), f.Y(pts[i][2])
    if not lx or x - lx > 0.35 or i == (i1 or #pts) then p[#p + 1] = fmt('(%spt,%spt)', num(x), num(y)) lx = x end
  end
  return p
end
local function joinlines(p)
  local t = {}
  for i = 1, #p do t[#t + 1] = p[i] .. (i % 6 == 0 and '\n' or '') end
  return table.concat(t, ' -- ')
end
local SLOPES = { 3, 6, 9, 12 }
local function drawground(f, pts, o, extra)
  local c = curve(f, pts)
  local a, b = fmt('(%spt,%spt)', num(f.X(pts[1][1])), num(f.y)), fmt('(%spt,%spt)', num(f.X(pts[#pts][1])), num(f.y))
  I.emit(fmt('\\begin{scope}\\clip (%spt,%spt) rectangle (%spt,%spt);\n', num(f.x), num(f.y), num(f.x + f.w), num(f.y + f.h)))
  -- Wasser: bis zur Hoehe 0
  if f.lo < 0 and o.sea ~= 'false' then
    I.emit(fmt('\\path[map profile water] (%spt,%spt) rectangle (%spt,%spt);\n', num(f.x), num(f.y), num(f.x + f.w), num(f.Y(0))))
  end
  if o.kind == 'slope' then
    -- Streifen gleicher Steigungsklasse (Steigung ueber Abschnitte von 1/60 der Laenge)
    local function z(d)
      local lo, hi = 1, #pts
      while hi - lo > 1 do local m = (lo + hi) // 2 if pts[m][1] <= d then lo = m else hi = m end end
      local p, q = pts[lo], pts[hi]
      return q[1] > p[1] and p[2] + (q[2] - p[2]) * (d - p[1]) / (q[1] - p[1]) or p[2]
    end
    local n = tonumber(o.sections) or 40
    for i = 0, n - 1 do
      local d0, d1 = f.len * i / n, f.len * (i + 1) / n
      local s = abs(z(d1) - z(d0)) / (d1 - d0) * 100
      local k = 1
      for j, v in ipairs(SLOPES) do if s >= v then k = j + 1 end end
      local seg = { fmt('(%spt,%spt)', num(f.X(d0)), num(f.y)), fmt('(%spt,%spt)', num(f.X(d0)), num(f.Y(z(d0)))) }
      for _, p in ipairs(pts) do if p[1] > d0 and p[1] < d1 then seg[#seg + 1] = fmt('(%spt,%spt)', num(f.X(p[1])), num(f.Y(p[2]))) end end
      seg[#seg + 1] = fmt('(%spt,%spt)', num(f.X(d1)), num(f.Y(z(d1))))
      seg[#seg + 1] = fmt('(%spt,%spt)', num(f.X(d1)), num(f.y))
      I.emit('\\path[map profile slope ' .. k .. '] ' .. joinlines(seg) .. ' -- cycle;\n')
    end
  elseif o.kind ~= 'line' then
    I.emit('\\path[' .. (extra == '' and 'map profile ground' or 'map profile solution ground') .. '] ' .. a .. ' -- ' .. joinlines(c) .. ' -- ' .. b .. ' -- cycle;\n')
  end
  I.emit('\\draw[map profile line' .. extra .. '] ' .. joinlines(c) .. ';\n\\end{scope}\n')
end
local function drawmarks(f, marks, o, show)
  if o.labels == 'false' then return end
  for i, m in ipairs(marks) do
    if m[2] and m[2] ~= '' then
      local x = f.X(m[1])
      local first, last = m[1] < 0.02 * f.len, m[1] > 0.98 * f.len
      I.emit(fmt('\\draw[map profile mark] (%spt,%spt) -- (%spt,%spt);\n', num(x), num(show and m[3] and f.Y(m[3]) or f.y), num(x), num(f.y + f.h + 3)))
      I.emit(fmt('\\node[map profile label,anchor=%s] at (%spt,%spt) {%s};\n', first and 'south west' or (last and 'south east' or 'south'),
        num(x + (first and -3 or (last and 3 or 0))), num(f.y + f.h + 3), m[2]))
      if show and m[3] and I.bool(o.heights) then
        I.emit(fmt('\\node[map profile height,anchor=%s] at (%spt,%spt) {%s};\n', last and 'south east' or 'south west', num(x), num(f.Y(m[3])), I.numtext(m[3], 0) .. '\\,m'))
      end
    end
  end
end

OPS.profile = function(o)
  local w, h = length(o.width, 11 * PT), length(o.height, 3.5 * PT)
  local pts, marks, len = route(o, tonumber(o.samples) or 400)
  if not pts then I.warn(L('Höhenprofil ohne Weg', 'elevation profile without a route')) return end
  local lo, hi, ilo, ihi = 1e9, -1e9, 1, 1
  for i, p in ipairs(pts) do
    if p[2] < lo then lo, ilo = p[2], i end
    if p[2] > hi then hi, ihi = p[2], i end
  end
  local a, b, st = heightrange(o, lo, hi, h)
  if o.exaggeration then h = (b - a) / len * w * tonumber(o.exaggeration) end
  local ex = (h / (b - a)) / (w / len)
  local nm = o.name or 'profile'
  local up, down = climb(pts, tonumber(o.threshold) or 10)
  I.setvalue(nm .. '-length', kmtext(len), fmt('%.4f', len / 1000))
  setheight(nm .. '-min', lo) setheight(nm .. '-max', hi)
  setheight(nm .. '-start', pts[1][2]) setheight(nm .. '-end', pts[#pts][2])
  setheight(nm .. '-ascent', up) setheight(nm .. '-descent', down)
  I.setvalue(nm .. '-slope', I.numtext((pts[#pts][2] - pts[1][2]) / len * 100, 1) .. '\\,\\%', fmt('%.4f', (pts[#pts][2] - pts[1][2]) / len * 100))
  I.setvalue(nm .. '-exaggeration', I.numtext(ex, ex < 10 and 1 or 0), fmt('%.4f', ex))
  I.setvalue(nm .. '-data', tostring(pts.source or 'file'), '0')
  if o.nodraw then return end
  local f = { x = 0, y = 0, w = w, h = h, len = len, lo = a, hi = b, zstep = st }
  local show, extra = solutionmode(o)
  f.X = function(d) return d / len * w end
  f.Y = function(z) return (z - a) / (b - a) * h end
  if show then drawground(f, pts, o, extra) end
  axes(f, o)
  drawmarks(f, marks, o, show)
  if show and I.bool(o.extremes) then
    for k, i in ipairs({ ihi, ilo }) do
      local p = pts[i]
      local x = f.X(p[1])
      local near = false
      if I.bool(o.heights) then for _, m in ipairs(marks) do near = near or abs(m[1] - p[1]) < 0.03 * len end end
      if not near then I.emit(fmt('\\fill[map profile extreme] (%spt,%spt) circle[radius=1.4pt] node[map profile height,anchor=%s %s] {%s};\n', num(x), num(f.Y(p[2])),
        k == 1 and 'south' or 'north', x > 0.7 * w and 'east' or 'west', I.numtext(p[2], 0) .. '\\,m')) end
    end
  end
  if I.bool(o.ratio) then
    I.emit(fmt('\\node[map profile tick,anchor=north east] at (%spt,%spt) {%s};\n', num(w), num(-13),
      L('überhöht ', 'exaggeration ') .. I.numtext(ex, ex < 10 and 1 or 0) .. L('-fach', '')))
  end
  if o.kind == 'slope' and o.legend ~= 'false' then
    local x, y = 0, -34
    for k = 1, 5 do
      if x + 46 > w then x, y = 0, y - 10 end
      local t = k == 1 and L('unter 3\\,\\%', 'below 3\\,\\%') or (k == 5 and L('ab 12\\,\\%', '12\\,\\% or more') or fmt('%d--%d\\,\\%%', SLOPES[k - 1], SLOPES[k]))
      I.emit(fmt('\\path[map profile slope %d] (%spt,%spt) rectangle +(8pt,6pt);\n\\node[map profile tick,anchor=west] at (%spt,%spt) {%s};\n',
        k, num(x), num(y), num(x + 10), num(y + 3), t))
      x = x + (k == 1 and 52 or 44)
    end
  end
end

---------------------------------------------------------------------------
-- Sichtlinie mit Erdkruemmung und Strahlenbrechung
---------------------------------------------------------------------------
OPS.sightline = function(o)
  local w, h = length(o.width, 11 * PT), length(o.height, 4 * PT)
  o.list = o.a .. ';' .. o.b
  local ww = waypoints(o.a) local wb = waypoints(o.b)
  if not (ww[1] and wb[1]) then return end
  -- eigene Liste, da die Orte schon gelesen sind
  local pts, len = {}, rad(I.gcdist(ww[1], wb[1])) * R
  local n = tonumber(o.samples) or 500
  local all = {}
  for i = 0, n do local q = between(ww[1], wb[1], i / n) pts[i + 1] = { len * i / n, nil, q[1], q[2] } all[i + 1] = q end
  local g, src = gridfor(o.data or 'best', all)
  if not g then return end
  for _, p in ipairs(pts) do p[2] = g:z(p[3], p[4]) or 0 if p[2] < 0 then p[2] = 0 end end
  local ha, hb = tonumber(o.ha) or 2, tonumber(o.hb) or 0
  local k = tonumber(o.refraction) or 0.13
  local curved = o.curvature ~= 'false'
  local Re = R / (1 - k)
  local function drop(d) return curved and d * d / (2 * Re) or 0 end
  -- Hoehen bezogen auf die Waagerechte am Standort
  local q = {}
  for i, p in ipairs(pts) do q[i] = { p[1], p[2] - drop(p[1]) } end
  local za, zb = pts[1][2] + ha, q[#q][2] + hb
  local vis, best = {}, -1e9
  for i = 2, #q do
    local s = (q[i][2] - za) / q[i][1]
    vis[i] = s >= best - 1e-12
    if i < #q and s > best then best = s end
  end
  vis[1] = true
  local seen = (zb - za) / len >= best - 1e-9
  local need = max(0, za + best * len - q[#q][2])
  local clear, ci = 1e9, 1
  for i = 2, #q - 1 do
    local c = za + (zb - za) * q[i][1] / len - q[i][2]
    if c < clear then clear, ci = c, i end
  end
  local nm = o.name or 'sight'
  I.setvalue(nm .. '-distance', kmtext(len), fmt('%.4f', len / 1000))
  I.setvalue(nm .. '-visible', seen and L('ja', 'yes') or L('nein', 'no'), seen and '1' or '0')
  setheight(nm .. '-clearance', clear)
  setheight(nm .. '-needed', need)
  setheight(nm .. '-drop', drop(len))
  I.setvalue(nm .. '-obstacle', kmtext(q[ci][1]), fmt('%.4f', q[ci][1] / 1000))
  I.setvalue(nm .. '-angle', I.numtext(math.deg(math.atan((zb - za) / len)), 2) .. '^\\circ', fmt('%.5f', math.deg(math.atan((zb - za) / len))))
  I.setvalue(nm .. '-data', tostring(src), '0')
  if o.nodraw then return end
  local lo, hi = min(za, zb), max(za, zb)
  for _, p in ipairs(q) do lo, hi = min(lo, p[2]), max(hi, p[2]) end
  local a, b, st = heightrange(o, lo, hi, h)
  local f = { x = 0, y = 0, w = w, h = h, len = len, lo = a, hi = b, zstep = st }
  f.X = function(d) return d / len * w end
  f.Y = function(z) return (z - a) / (b - a) * h end
  drawground(f, q, { kind = 'area', sea = 'false' }, '')
  axes(f, o)
  -- Meereshoehe als gekruemmte Linie
  if curved then
    local s = {}
    for i = 0, 40 do
      local d = len * i / 40
      if f.Y(-drop(d)) >= -0.01 then s[#s + 1] = fmt('(%spt,%spt)', num(f.X(d)), num(f.Y(-drop(d)))) end
    end
    if #s > 1 then I.emit('\\draw[map sight sea] ' .. joinlines(s) .. ';\n') end
  end
  local i = 1
  while i < #q do
    local e = i + 1
    while e < #q and vis[e + 1] == vis[i + 1] do e = e + 1 end
    I.emit(fmt('\\draw[map sight %s] ', vis[i + 1] and 'visible' or 'hidden') .. joinlines(curve(f, q, i, e)) .. ';\n')
    i = e
  end
  I.emit(fmt('\\draw[map sight line,%s] (0,%spt) -- (%spt,%spt);\n', seen and 'map sight free' or 'map sight blocked', num(f.Y(za)), num(w), num(f.Y(zb))))
  I.emit(fmt('\\draw[map sight pole] (0,%spt) -- (0,%spt) (%spt,%spt) -- (%spt,%spt);\n', num(f.Y(pts[1][2])), num(f.Y(za)), num(w), num(f.Y(q[#q][2])), num(w), num(f.Y(zb))))
  drawmarks(f, { { 0, ww[1].label, za }, { len, wb[1].label, zb } }, o, true)
end

---------------------------------------------------------------------------
-- Feld der Hoehen im Kartenbild: Umkehrung der Projektion auf einem groben Netz
---------------------------------------------------------------------------
local function inverse(x, y, p)
  local lo, la = p[1], p[2]
  for _ = 1, 25 do
    local u, v, vis = I.projpoint(lo, la)
    local dx, dy = x - u, y - v
    if abs(dx) + abs(dy) < 1e-4 then
      if vis then return { I.wrap180(lo), la } end
      return nil
    end
    local e = 1e-4
    local s = la > 0 and -1 or 1
    local a, c = I.projpoint(lo + e, la)
    local b, d = I.projpoint(lo, la + s * e)
    a, c, b, d = (a - u) / e, (c - v) / e, (b - u) / e * s, (d - v) / e * s
    local det = a * d - b * c
    if abs(det) < 1e-12 or det ~= det then return nil end
    local dl, dp = (d * dx - b * dy) / det, (a * dy - c * dx) / det
    local m = max(abs(dl) / 40, abs(dp) / 20, 1)
    lo, la = lo + dl / m, la + dp / m
    if la > 89.999 then la = 89.999 elseif la < -89.999 then la = -89.999 end
  end
end
-- liefert z(i, j) fuer 0 <= i <= nx, 0 <= j <= ny (von unten links) und die Schrittweite
local function field(o, step)
  local S = I.S()
  local F = S.frame
  local W, H = F[3] - F[1], F[4] - F[2]
  local nx, ny = max(2, floor(W / step + 0.5)), max(2, floor(H / step + 0.5))
  local sx, sy = W / nx, H / ny
  local c = max(1, floor(4 / step + 0.5))                 -- grobes Netz alle 4 pt
  local cx, cy = ceil(nx / c), ceil(ny / c)
  local start = {}
  if not S.region then
    for la = -80, 80, 10 do for lo = -175, 175, 10 do
      local x, y, vis = I.projpoint(lo, la)
      if vis then start[#start + 1] = { lo, la, x, y } end
    end end
  end
  local centre = S.region and { (S.region[1] + S.region[2]) / 2, (S.region[3] + S.region[4]) / 2 } or { S.lon0 or 0, S.lat0 or 0 }
  local N, all = {}, {}
  for j = 0, cy do
    N[j] = {}
    for i = 0, cx do
      local x, y = F[1] + i * c * sx, F[2] + j * c * sy
      local p = N[j][i - 1] or (j > 0 and N[j - 1][i])
      local q = p and inverse(x, y, p)
      if not q and #start > 0 then
        local b, bd
        for _, t in ipairs(start) do local d = (t[3] - x) ^ 2 + (t[4] - y) ^ 2 if not bd or d < bd then b, bd = t, d end end
        if bd < 900 then q = inverse(x, y, b) end
      elseif not q then q = inverse(x, y, centre) end
      if q then
        local u, v = I.projpoint(q[1], q[2])
        if abs(u - x) + abs(v - y) > 0.01 then q = nil end
      end
      N[j][i] = q
      if q then all[#all + 1] = q end
    end
  end
  local g, src = gridfor(o.data, all)
  if not g then return nil end
  local function lonlat(i, j)
    local a, b = i // c, j // c
    if a >= cx then a = cx - 1 end
    if b >= cy then b = cy - 1 end
    local p, q, r, s = N[b][a], N[b][a + 1], N[b + 1][a], N[b + 1][a + 1]
    if p and q and r and s then
      local u, v = i / c - a, j / c - b
      local l = p[1]
      local function un(m) return m - 360 * floor((m - l) / 360 + 0.5) end
      return (l * (1 - u) + un(q[1]) * u) * (1 - v) + (un(r[1]) * (1 - u) + un(s[1]) * u) * v,
        (p[2] * (1 - u) + q[2] * u) * (1 - v) + (r[2] * (1 - u) + s[2] * u) * v
    end
    local t = p or q or r or s
    if t then
      local w = inverse(F[1] + i * sx, F[2] + j * sy, t)
      if w then return w[1], w[2] end
    end
  end
  local Z = {}
  local lo, hi = 1e9, -1e9
  for j = 0, ny do
    local row = {}
    for i = 0, nx do
      local l, b = lonlat(i, j)
      local z = l and g:z(I.wrap180(l), b)
      row[i] = z
      if z then if z < lo then lo = z end if z > hi then hi = z end end
    end
    Z[j] = row
  end
  -- Meter je Punkt in der Kartenmitte (fuer die Schummerung)
  local x1, y1 = I.projpoint(centre[1], centre[2])
  local x2, y2 = I.projpoint(centre[1], centre[2] + (centre[2] > 0 and -0.01 or 0.01))
  local ptm = sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) / (rad(0.01) * R)
  return { Z = Z, nx = nx, ny = ny, sx = sx, sy = sy, lo = lo, hi = hi, src = src, mx = sx / ptm, my = sy / ptm, x = F[1], y = F[2] }
end

-- Farben nach der Hoehe (0..1 zwischen tiefstem und hoechstem Land), Meer nach der Tiefe
local TINTS = {
  land = { { 0, 172, 208, 165 }, { 0.12, 148, 191, 139 }, { 0.28, 209, 215, 171 }, { 0.45, 239, 235, 192 }, { 0.6, 222, 205, 160 }, { 0.75, 200, 171, 126 }, { 0.88, 186, 152, 118 }, { 1, 245, 244, 242 } },
  gray = { { 0, 235, 235, 235 }, { 1, 150, 150, 150 } },
  heat = { { 0, 255, 245, 215 }, { 0.5, 244, 165, 90 }, { 1, 150, 50, 30 } },
  none = { { 0, 255, 255, 255 }, { 1, 255, 255, 255 } } }
local SEA = { { 0, 113, 171, 216 }, { 0.5, 172, 219, 251 }, { 1, 216, 242, 254 } }
local function ramp(t, v)
  if v <= t[1][1] then return t[1][2], t[1][3], t[1][4] end
  for i = 2, #t do
    if v <= t[i][1] then
      local a, b = t[i - 1], t[i]
      local u = (v - a[1]) / (b[1] - a[1])
      return a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u, a[4] + (b[4] - a[4]) * u
    end
  end
  local e = t[#t]
  return e[2], e[3], e[4]
end
local images = 0
OPS.terrain = function(o)
  local S = I.S()
  local res = tonumber(o.resolution) or 50                -- Bildpunkte je cm
  local f = field(o, PT / res)
  if not f then return end
  local tint = TINTS[o.tint or 'land'] or TINTS.land
  local lo, hi = max(0, f.lo), max(1, f.hi)
  if f.lo < 0 then lo = 0 end
  if o.zrange then
    local a, b = tostring(o.zrange):match('^%s*(%-?[%d%.]+)%s*[:;,]%s*(%-?[%d%.]+)')
    if a then lo, hi = tonumber(a), tonumber(b) end
  end
  local deep = min(-1, f.lo)
  local sea = o.sea ~= 'false'
  local shade = o.shade == 'false' and 0 or tonumber(o.shade) or 0.6
  -- Ueberhoehung der Schummerung nach dem Massstab
  local ve = tonumber(o.exaggeration) or min(60, max(1, 0.35 * f.nx * f.mx / max(200, f.hi - max(f.lo, 0)) / 12))
  local az, el = rad(tonumber(o.azimuth) or 315), rad(45)
  local lx, ly, lz = sin(az) * cos(el), cos(az) * cos(el), sin(el)
  local rows, ch = {}, string.char
  for j = f.ny - 1, 0, -1 do
    local a, b, t = f.Z[j], f.Z[j + 1], {}
    for i = 0, f.nx - 1 do
      local p, q, r, s = a[i], a[i + 1], b[i], b[i + 1]
      if p and q and r and s then
        local z = (p + q + r + s) / 4
        local cr, cg, cb
        local water = sea and z < 0
        if water then cr, cg, cb = ramp(SEA, 1 - z / deep) else cr, cg, cb = ramp(tint, (z - lo) / (hi - lo)) end
        if shade > 0 and not (water and o.seafloor == 'false') then
          local gx, gy = ve * (q + s - p - r) / 2 / f.mx, ve * (r + s - p - q) / 2 / f.my
          local k = (-gx * lx - gy * ly + lz) / sqrt(1 + gx * gx + gy * gy)
          k = 1 + (water and 0.4 or 1) * shade * (k - lz) / lz
          if k < 0.25 then k = 0.25 end
          if k > 1 then
            local u = min(1, (k - 1) * 0.9)
            cr, cg, cb = cr + (255 - cr) * u, cg + (255 - cg) * u, cb + (255 - cb) * u
          else cr, cg, cb = cr * k, cg * k, cb * k end
        end
        t[#t + 1] = ch(floor(cr + 0.5), floor(cg + 0.5), floor(cb + 0.5), 255)
      else t[#t + 1] = '\0\0\0\0' end
    end
    rows[#rows + 1] = table.concat(t)
  end
  images = images + 1
  local name = tostring(S.texfile or 'map.tex'):gsub('%.tex$', '') .. '-terrain' .. images .. '.png'
  require('hhgym-base-png').write(name, f.nx, f.ny, rows, { alpha = true })
  I.emit(fmt('\\begin{scope}[map terrain%s]\\map@image{%s}{%s}{%s}{%s}{%s}\\end{scope}\n', o.opacity and ',opacity=' .. o.opacity or '',
    name, num(f.x), num(f.y), num(f.nx * f.sx), num(f.ny * f.sy)))
  -- Legende
  local e = {}
  local st = nice((hi - lo) / 6)
  for z = floor(hi / st) * st, lo - 1e-6, -st do
    local r, g, b = ramp(tint, (z - lo) / (hi - lo))
    e[#e + 1] = { kind = 'box', style = fmt('fill={rgb,255:red,%.0f;green,%.0f;blue,%.0f}', r, g, b), text = I.numtext(z, 0) .. '\\,m' }
  end
  if sea and f.lo < -5 then e[#e + 1] = { kind = 'box', style = 'fill={rgb,255:red,172;green,219;blue,251}', text = L('Meer', 'sea') } end
  S.legend = { title = o.title or L('Höhe', 'Elevation'), entries = e }
end

-- gerichtete Beschriftung einer Hoehenlinie in ihrer Mitte
local function contourlabel(P, text, sty)
  local n = #P
  local m = floor(n / 2)
  local a, b = P[max(1, m - 2)], P[min(n, m + 2)]
  local ang = math.deg(math.atan(b[2] - a[2], b[1] - a[1]))
  if ang > 90 then ang = ang - 180 elseif ang <= -90 then ang = ang + 180 end
  I.emit(fmt('\\node[map contour label%s,rotate=%s] at (%spt,%spt) {%s};\n', sty or '', num(ang), num(P[m][1]), num(P[m][2]), text))
end
local function isolines(f, o, x0, y0, st, idx, styles)
  local labels = {}
  for k = ceil(f.lo / st - 1e-9), floor(f.hi / st) do
    local z = k * st
    if not (z == 0 and o.zero == 'false') and not (z < 0 and o.sea == 'false') then
      local main = idx > 0 and k % idx == 0
      local buf, longest, ll = {}, nil, 0
      for _, l in ipairs(D.contours(function(i, j) return f.Z[j][i] end, f.nx, f.ny, z)) do
        local P, len, lp = {}, 0, nil
        for i, p in ipairs(l) do
          local q = { x0 + p[1] * f.sx, y0 + p[2] * f.sy }
          if lp then
            local d = sqrt((q[1] - lp[1]) ^ 2 + (q[2] - lp[2]) ^ 2)
            if d > 0.5 or i == #l then P[#P + 1] = q len = len + d lp = q end
          else P[1] = q lp = q end
        end
        if #P >= 2 and len > 5 then
          local t = {}
          for i, q in ipairs(P) do t[i] = fmt('(%spt,%spt)', num(q[1]), num(q[2])) end
          buf[#buf + 1] = joinlines(t) .. (l.closed and ' -- cycle' or '')
          if len > ll then longest, ll = P, len end
        end
      end
      if #buf > 0 then
        I.emit('\\draw[' .. (main and styles[2] or styles[1]) .. '] ' .. table.concat(buf, '\n') .. ';\n')
      end
      if main and longest and ll > 45 and o.labels ~= 'false' then labels[#labels + 1] = { longest, I.numtext(z, 0) } end
    end
  end
  for _, l in ipairs(labels) do contourlabel(l[1], l[2]) end
end
OPS.contours = function(o)
  local f = field(o, length(o.step, 1.6))
  if not f then return end
  local st = tonumber(o.interval) or nice((f.hi - f.lo) / 14)
  isolines(f, o, f.x, f.y, st, tonumber(o.index) or 5, { I.stylename(o.style), I.stylename(o.outline) })
  I.setvalue('map-contour-interval', I.numtext(st, st < 1 and 1 or 0) .. '\\,m', fmt('%g', st))
end

-- Weg des Profils in der Karte
OPS.profileline = function(o)
  local w = waypoints(o.list)
  local total, ln = 0, {}
  if o.file then
    local t = D.track(o.file) or {}
    for _, p in ipairs(t) do if p[1] then ln[#ln + 1] = { p[1], p[2] } end end
  else
    for i = 2, #w do
      for k = i == 2 and 0 or 1, 60 do ln[#ln + 1] = between(w[i - 1], w[i], k / 60) end
    end
  end
  if #ln < 2 then return end
  I.lines({ ln }, o.style)
  for i = 2, #ln do total = total + rad(I.gcdist(ln[i - 1], ln[i])) * R / 1000 end
  local st = o.marks and o.marks ~= 'false' and (tonumber(o.marks) or nice(total / 8))
  if st then
    local d, nxt = 0, st
    local at, c = {}, 0
    if not o.file then
      for i = 1, #w do if i > 1 then c = c + rad(I.gcdist(w[i - 1], w[i])) * R / 1000 end at[i] = c end
    end
    for i = 2, #ln do
      local e = rad(I.gcdist(ln[i - 1], ln[i])) * R / 1000
      while nxt <= d + e and nxt < total - 0.1 * st do
        local q = between(ln[i - 1], ln[i], (nxt - d) / e)
        local x1, y1 = I.projpoint(ln[i - 1][1], ln[i - 1][2])
        local x2, y2 = I.projpoint(ln[i][1], ln[i][2])
        local x, y, vis = I.projpoint(q[1], q[2])
        if vis then
          local u, v = y1 - y2, x2 - x1
          local m = sqrt(u * u + v * v)
          u, v = 2 * u / m, 2 * v / m
          I.emit(fmt('\\draw[%s] (%spt,%spt) -- (%spt,%spt);\n', I.stylename(o.style), num(x - u), num(y - v), num(x + u), num(y + v)))
          local near = false
          for _, c in ipairs(at) do near = near or abs(c - nxt) < 0.05 * total end
          if not near then I.node(x + 3.5 * u, y + 3.5 * v, o.lstyle, I.numtext(nxt, digits(st))) end
        end
        nxt = nxt + st
      end
      d = d + e
    end
  end
  if o.labels ~= 'false' then
    for i, q in ipairs(w) do
      local x, y, vis = I.projpoint(q[1], q[2])
      if vis then
        I.emit(fmt('\\fill[map profile extreme] (%spt,%spt) circle[radius=1.4pt];\n', num(x), num(y)))
        local a = o.labels == 'letters' and '$' .. string.char(64 + i) .. '$' or q.label
        I.node(x, y, o.lstyle, a, 'anchor=south')
      end
    end
  end
end

---------------------------------------------------------------------------
-- Vom Hoehenlinienbild zum Profil (Konstruktion fuer den Unterricht)
---------------------------------------------------------------------------
OPS.contoursection = function(o)
  local a, b = waypoints(o.a)[1], waypoints(o.b)[1]
  if not (a and b) then return end
  local w, hp = length(o.width, 11 * PT), length(o.height, 2.8 * PT)
  local across = length(o.across, 3.2 * PT)
  local gap = length(o.gap, 0.9 * PT)
  local len = rad(I.gcdist(a, b)) * R
  local m = len / w                                       -- m je pt
  local step = 1.6
  local nx, ny = floor(w / step + 0.5), 2 * floor(across / step / 2 + 0.5)
  local f = { nx = nx, ny = ny, sx = w / nx, sy = across / ny, lo = 1e9, hi = -1e9, Z = {} }
  -- Punkte quer zur Strecke: Grosskreis senkrecht dazu
  local A, B = { I.vec(a[1], a[2]) }, { I.vec(b[1], b[2]) }
  local N = { A[2] * B[3] - A[3] * B[2], A[3] * B[1] - A[1] * B[3], A[1] * B[2] - A[2] * B[1] }
  local nn = sqrt(N[1] ^ 2 + N[2] ^ 2 + N[3] ^ 2)
  local P, all = {}, {}
  for i = 0, nx do
    local q = between(a, b, i / nx)
    local Q = { I.vec(q[1], q[2]) }
    P[i] = {}
    for j = 0, ny do
      local e = (j / ny - 0.5) * across * m / R
      local lo, la = I.lonlat(cos(e) * Q[1] + sin(e) * N[1] / nn, cos(e) * Q[2] + sin(e) * N[2] / nn, cos(e) * Q[3] + sin(e) * N[3] / nn)
      P[i][j] = { lo, la }
      if i % 8 == 0 and j % 8 == 0 then all[#all + 1] = P[i][j] end
    end
  end
  local g = gridfor(o.data, all)
  if not g then return end
  for j = 0, ny do
    f.Z[j] = {}
    for i = 0, nx do
      local z = g:z(P[i][j][1], P[i][j][2])
      f.Z[j][i] = z
      if z then f.lo, f.hi = min(f.lo, z), max(f.hi, z) end
    end
  end
  local plo, phi = 1e9, -1e9
  local pts = {}
  for i = 0, 400 do
    local q = between(a, b, i / 400)
    local z = g:z(q[1], q[2]) or 0
    pts[i + 1] = { len * i / 400, z }
    plo, phi = min(plo, z), max(phi, z)
  end
  local st = tonumber(o.interval) or nice((phi - plo) / 8)
  local y0 = hp + gap
  I.emit(fmt('\\path[map section map] (0,%spt) rectangle (%spt,%spt);\n\\begin{scope}\\clip (0,%spt) rectangle (%spt,%spt);\n',
    num(y0), num(w), num(y0 + across), num(y0), num(w), num(y0 + across)))
  isolines(f, o, 0, y0, st, tonumber(o.index) or 5, { 'map contour', 'map index contour' })
  I.emit('\\end{scope}\n')
  local yl = y0 + across / 2
  -- Profil
  local pa, pb = floor(plo / st) * st, ceil(phi / st + 0.05) * st
  local F = { x = 0, y = 0, w = w, h = hp, len = len, lo = pa, hi = pb }
  F.zstep = (pb - pa) / st <= 9 and st or st * 2
  F.X = function(d) return d / len * w end
  F.Y = function(z) return (z - pa) / (pb - pa) * hp end
  local show, extra = solutionmode(o)
  if show then drawground(F, pts, {}, extra) end
  axes(F, o)
  -- Schnittpunkte der Strecke mit den Hoehenlinien
  local last = -1e9
  for i = 2, #pts do
    local u, v = pts[i - 1], pts[i]
    for k = ceil(min(u[2], v[2]) / st), floor(max(u[2], v[2]) / st) do
      local z = k * st
      if (u[2] - z) * (v[2] - z) <= 0 and u[2] ~= v[2] then
        local x = F.X(u[1] + (v[1] - u[1]) * (z - u[2]) / (v[2] - u[2]))
        if x - last > 1.2 then
          I.emit(fmt('\\fill[map section point] (%spt,%spt) circle[radius=0.9pt];\n', num(x), num(yl)))
          if show and o.projectors ~= 'false' then
            I.emit(fmt('\\draw[map section projector] (%spt,%spt) -- (%spt,%spt);\n\\fill[map section point] (%spt,%spt) circle[radius=0.9pt];\n',
              num(x), num(yl), num(x), num(F.Y(z)), num(x), num(F.Y(z))))
          end
          last = x
        end
      end
    end
  end
  I.emit(fmt('\\draw[map profile path] (0,%spt) -- (%spt,%spt);\n', num(yl), num(w), num(yl)))
  if o.labels ~= 'false' then
    I.emit(fmt('\\node[map profile label,anchor=east] at (-2pt,%spt) {%s};\n\\node[map profile label,anchor=west] at (%spt,%spt) {%s};\n',
      num(yl), a.label, num(w + 2), num(yl), b.label))
  end
  I.setvalue('section-interval', I.numtext(st, 0) .. '\\,m', fmt('%g', st))
  I.setvalue('section-length', kmtext(len), fmt('%.4f', len / 1000))
end
end
