-- hhgym-geo-physical.lua -- Physische und thematische Grundkarten fuer hhgym-geo:
-- Relief (Hoehen- und Tiefenschichten), Gipfel und Namen, Klimazonen
-- (Koeppen-Geiger, Beleuchtungszonen), Zeitzonen, Meeresstroemungen,
-- Windguertel, historische Grenzen, Sonnenstand.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Wird von hhgym-geo.lua geladen: return function(G, I, OPS).

return function(G, I, OPS)
local sin, cos, sqrt, abs, floor, max, min = math.sin, math.cos, math.sqrt, math.abs,
  math.floor, math.max, math.min
local rad, deg = math.rad, math.deg
local fmt = string.format

local function lstyle(o) return o.lstyle end

---------------------------------------------------------------------------
-- Relief
---------------------------------------------------------------------------
local HEIGHTS = {0, 200, 500, 1000, 2000, 3000, 4000, 5000}
local HCOL = {{0.52, 0.73, 0.45}, {0.72, 0.84, 0.52}, {0.93, 0.91, 0.62}, {0.9, 0.77, 0.52},
  {0.8, 0.62, 0.42}, {0.68, 0.5, 0.4}, {0.58, 0.46, 0.44}, {0.95, 0.95, 0.95}}
local DEPTHS = {0, 200, 1000, 2000, 3000, 4000, 5000, 6000}
local DCOL = {{0.78, 0.9, 0.97}, {0.64, 0.82, 0.94}, {0.52, 0.73, 0.9}, {0.42, 0.64, 0.86},
  {0.34, 0.56, 0.81}, {0.26, 0.48, 0.75}, {0.19, 0.4, 0.68}, {0.12, 0.31, 0.6}}
G.HCOL, G.DCOL = HCOL, DCOL
local function sel(o, list)
  if not o.levels then return list end
  local want = {}
  for _, v in ipairs(I.numlist(o.levels)) do want[v] = true end
  local r = {0}
  for _, v in ipairs(list) do if v ~= 0 and want[v] then r[#r + 1] = v end end
  return r
end
local function idx(list, v) for i, x in ipairs(list) do if x == v then return i end end return 1 end
OPS.relief = function(o)
  local S = I.S()
  local L = S.lang
  local d = I.data('relief')
  local land = I.data(S.res)
  local landpolys = I.polys_of(land.land or {}, land.scale)
  local entries = {}
  local doh = o.heights ~= 'false'
  local dod = o.depths ~= 'false'
  local hs, ds = sel(o, HEIGHTS), sel(o, DEPTHS)
  local function hc(i) return 'fill=' .. I.rgb(HCOL[i]) end
  local function dc(i) return 'fill=' .. I.rgb(DCOL[i]) end
  if dod then
    -- Meer: Grundfarbe, dann die Tiefenschichten, auf das Meer beschraenkt
    I.emitpath(I.outline_rings(), true, o.style, dc(1) .. ',draw=none', false)
    local rings, eo = I.collect(landpolys)
    local orings = I.outline_rings()
    for _, r in ipairs(rings) do orings[#orings + 1] = r end
    I.emit('\\begin{scope}[even odd rule]\n')
    I.clipframe()
    I.emitpath(orings, true, nil, 'clip', true)
    for k = 2, #ds do
      local dv = ds[k]
      if d['d' .. dv] then I.polygons(I.polys_of(d['d' .. dv], 1000), o.style, dc(idx(DEPTHS, dv)) .. ',draw=none') end
    end
    I.emit('\\end{scope}\n')
  end
  if doh then
    I.polygons(landpolys, o.style, hc(1) .. ',draw=none')
    local rings, eo = I.collect(landpolys)
    I.emit(eo and '\\begin{scope}[even odd rule]\n' or '\\begin{scope}\n')
    I.clipframe()
    I.emitpath(rings, true, nil, 'clip', true)
    for k = 2, #hs do
      local hv = hs[k]
      if d['h' .. hv] then I.polygons(I.polys_of(d['h' .. hv], 1000), o.style, hc(idx(HEIGHTS, hv)) .. ',draw=none') end
    end
    I.emit('\\end{scope}\n')
  end
  local m = (L == 'en') and 'm' or 'm'
  if doh then
    for k = #hs, 1, -1 do
      local lo, hi = hs[k], hs[k + 1]
      local t = hi and (I.numtext(lo, 0) .. '\\,--\\,' .. I.numtext(hi, 0) .. '\\,' .. m)
        or ('$>$\\,' .. I.numtext(lo, 0) .. '\\,' .. m)
      entries[#entries + 1] = {kind = 'box', style = hc(idx(HEIGHTS, lo)), text = t}
    end
  end
  if dod then
    for k = 1, #ds do
      local lo, hi = ds[k], ds[k + 1]
      local t = hi and ('$-$' .. I.numtext(lo, 0) .. '\\,--\\,' .. I.numtext(hi, 0) .. '\\,' .. m)
        or ('$<-$' .. I.numtext(lo, 0) .. '\\,' .. m)
      if lo == 0 then t = '0\\,--\\,$-$' .. I.numtext(hi or 200, 0) .. '\\,' .. m end
      entries[#entries + 1] = {kind = 'box', style = dc(idx(DEPTHS, lo)), text = t}
    end
  end
  S.legend = {title = o.title or ((L == 'en') and 'Elevation and depth' or 'Höhen und Tiefen'), entries = entries}
end

---------------------------------------------------------------------------
-- Gipfel und Namen
---------------------------------------------------------------------------
OPS.peaks = function(o)
  local S = I.S()
  local d = I.data('names').peaks or {}
  local minel = tonumber(o.minelev) or 0
  local rank = tonumber(o.rank) or 10
  local list = {}
  local want
  if o.list and o.list ~= '' then
    want = {}
    for _, k in ipairs(I.splitnames(o.list)) do want[I.lower(k)] = true end
  end
  for _, p in ipairs(d) do
    local ok = p[5] >= minel and p[6] <= rank
    if want then ok = want[I.lower(p[1])] or want[I.lower(p[2])] end
    if ok then list[#list + 1] = p end
  end
  table.sort(list, function(a, b) return a[5] > b[5] end)
  local n = min(#list, tonumber(o.max) or #list)
  for i = 1, n do
    local p = list[i]
    local x, y, vis = I.projpoint(p[3], p[4])
    if vis and I.inframe(x, y) then
      I.emit(fmt('\\path[map peak%s] (%spt,%spt) ++(-2.2pt,-1.6pt) -- ++(4.4pt,0) -- ++(-2.2pt,3.8pt) -- cycle;\n',
        o.style and (',' .. I.stylename(o.style)) or '', I.num(x), I.num(y)))
      if o.labels ~= 'false' then
        local name = (S.lang == 'de') and p[2] or p[1]
        local t = name
        if o.elevation ~= 'false' then t = t .. ' (' .. I.numtext(p[5], 0) .. '\\,m)' end
        t = I.quiztext(o, t, name, p[3], p[4])
        if t then
          I.node(x, y + 1.5, o.lstyle, t, 'anchor=' .. I.anchorfor(o.pos or 'right'))
        end
      end
    end
  end
end
local TYPES = {ocean = {'ocean'}, sea = {'sea', 'gulf', 'bay', 'strait', 'channel', 'sound', 'lagoon', 'fjord', 'reef', 'inlet', 'generic'},
  range = {'range/mtn', 'range/mtns', 'mountains', 'range'}, desert = {'desert'}, plateau = {'plateau'},
  basin = {'basin'}, plain = {'plain', 'lowland'}, peninsula = {'peninsula', 'pen/cape'},
  island = {'island', 'island group', 'isthmus'}, continent = {'continent'}, depression = {'depression'},
  valley = {'valley'}, region = {'geoarea', 'tundra', 'wetlands', 'delta', 'gorge', 'coast', 'foothills', 'lake'}}
OPS.names = function(o)
  local S = I.S()
  local dn = I.data('names')
  local types = {}
  for _, t in ipairs(I.splitnames(o.type or 'ocean')) do
    for _, k in ipairs(TYPES[I.lower(t)] or {I.lower(t)}) do types[k] = true end
  end
  local rank = tonumber(o.rank) or 3
  local want
  if o.list and o.list ~= '' then
    want = {}
    for _, k in ipairs(I.splitnames(o.list)) do want[I.lower(k)] = true end
  end
  for _, src in ipairs({dn.marine or {}, dn.regions or {}}) do
    for _, p in ipairs(src) do
      local ok
      if want then ok = want[I.lower(p[1])] or want[I.lower(p[2])]
      else ok = types[p[5]] and p[6] <= rank end
      if ok then
        local x, y, vis = I.projpoint(p[3], p[4])
        if vis and I.inframe(x, y) then
          local name = (S.lang == 'de') and p[2] or p[1]
          local t = I.quiztext(o, name, name, p[3], p[4])
          local st = (p[5] == 'ocean' or TYPES.sea[1] == p[5] or p[5] == 'sea' or p[5] == 'gulf' or p[5] == 'bay'
            or p[5] == 'strait' or p[5] == 'channel' or p[5] == 'sound') and 'map water name' or 'map land name'
          if t then I.node(x, y, o.lstyle, t, st) end
        end
      end
    end
  end
end

---------------------------------------------------------------------------
-- Klimazonen
---------------------------------------------------------------------------
local KCOL = {Af = {0, 0, 255}, Am = {0, 120, 255}, As = {100, 190, 250}, Aw = {70, 170, 250},
  BWh = {255, 0, 0}, BWk = {255, 150, 150}, BSh = {245, 165, 0}, BSk = {255, 220, 100},
  Csa = {255, 255, 0}, Csb = {200, 200, 0}, Csc = {150, 150, 0}, Cwa = {150, 255, 150},
  Cwb = {100, 200, 100}, Cwc = {50, 150, 50}, Cfa = {200, 255, 80}, Cfb = {100, 255, 80},
  Cfc = {50, 200, 0}, Dsa = {255, 0, 255}, Dsb = {200, 0, 200}, Dsc = {150, 50, 150},
  Dsd = {150, 100, 150}, Dwa = {170, 175, 255}, Dwb = {90, 120, 220}, Dwc = {75, 80, 180},
  Dwd = {50, 0, 135}, Dfa = {0, 255, 255}, Dfb = {55, 200, 255}, Dfc = {0, 125, 125},
  Dfd = {0, 70, 95}, ET = {178, 178, 178}, EF = {102, 102, 102},
  A = {0, 110, 230}, B = {245, 160, 40}, C = {110, 205, 70}, D = {140, 110, 215}, E = {170, 170, 170}}
local KNAME = {
  de = {A = 'tropisch', B = 'trocken', C = 'warmgemäßigt', D = 'kontinental (schneereich)', E = 'polar',
    Af = 'Regenwald', Am = 'Monsun', As = 'Savanne, sommertrocken', Aw = 'Savanne, wintertrocken',
    BWh = 'heiße Wüste', BWk = 'kalte Wüste', BSh = 'heiße Steppe', BSk = 'kalte Steppe',
    ET = 'Tundra', EF = 'Eis'},
  en = {A = 'tropical', B = 'arid', C = 'temperate', D = 'continental (snow)', E = 'polar',
    Af = 'rainforest', Am = 'monsoon', As = 'savanna, dry summer', Aw = 'savanna, dry winter',
    BWh = 'hot desert', BWk = 'cold desert', BSh = 'hot steppe', BSk = 'cold steppe',
    ET = 'tundra', EF = 'ice cap'}}
local function kname(code, L)
  local N = KNAME[L]
  if N[code] then return N[code] end
  local a, b, c = code:sub(1, 1), code:sub(2, 2), code:sub(3, 3)
  local s
  if L == 'de' then
    s = ({s = 'sommertrocken', w = 'wintertrocken', f = 'feucht'})[b] or ''
    local t = ({a = 'heißer Sommer', b = 'warmer Sommer', c = 'kühler Sommer', d = 'sehr kalter Winter'})[c] or ''
    if a == 'C' and b == 's' then s = 'mediterran' end
    return s .. ', ' .. t
  else
    s = ({s = 'dry summer', w = 'dry winter', f = 'no dry season'})[b] or ''
    local t = ({a = 'hot summer', b = 'warm summer', c = 'cold summer', d = 'very cold winter'})[c] or ''
    if a == 'C' and b == 's' then s = 'Mediterranean' end
    return s .. ', ' .. t
  end
end
local function kfill(code)
  local c = KCOL[code] or {200, 200, 200}
  return 'fill=' .. I.rgb({c[1] / 255, c[2] / 255, c[3] / 255})
end
OPS.climate = function(o)
  local S = I.S()
  local L = S.lang
  local scheme = I.lower(o.scheme or 'koppen')
  local entries = {}
  if scheme == 'solar' or scheme == 'lighting' or scheme == 'math' then
    -- Beleuchtungszonen (mathematische Klimazonen)
    local e = 23.44
    local zones = {
      {-e, e, {0.98, 0.55, 0.3}, (L == 'en') and 'tropics' or 'Tropen'},
      {e, 90 - e, {0.98, 0.85, 0.45}, (L == 'en') and 'temperate zone' or 'gemäßigte Zone'},
      {-90 + e, -e, {0.98, 0.85, 0.45}, nil},
      {90 - e, 90, {0.7, 0.85, 0.97}, (L == 'en') and 'polar zone' or 'Polarzone'},
      {-90, -90 + e, {0.7, 0.85, 0.97}, nil}}
    for _, z in ipairs(zones) do
      local ring = {}
      local a, b = z[1], z[2]
      for lo = -180, 180, 2 do ring[#ring + 1] = {S.lon0 + lo, a} end
      for lo = 180, -180, -2 do ring[#ring + 1] = {S.lon0 + lo, b} end
      I.polygons({{ring}}, o.style, 'fill=' .. I.rgb(z[3]) .. ',draw=none')
      if z[4] then entries[#entries + 1] = {kind = 'box', style = 'fill=' .. I.rgb(z[3]), text = z[4]} end
    end
    S.legend = {title = o.title or ((L == 'en') and 'Solar climate zones' or 'Beleuchtungszonen'), entries = entries}
    return
  end
  local d = I.data('koppen')
  local groups = (scheme == 'groups' or scheme == 'koppen groups' or scheme == 'main')
  local list = groups and d.groups or d.classes
  local want
  if o.list and o.list ~= '' then
    want = {}
    for _, k in ipairs(I.splitnames(o.list)) do want[k] = true end
  end
  for _, c in ipairs(list or {}) do
    if not want or want[c.code] or want[c.code:sub(1, 1)] then
      local f = kfill(c.code)
      I.polygons(I.polys_of(c.poly, 1000), o.style, f .. ',draw=' .. f:sub(6) .. ',line width=0.15pt')
      local t = c.code .. ' ' .. kname(c.code, L)
      if groups then t = c.code .. ' ' .. kname(c.code, L) end
      entries[#entries + 1] = {kind = 'box', style = f, text = t}
    end
  end
  S.legend = {title = o.title or ((L == 'en') and 'Köppen-Geiger climate' or 'Klima nach Köppen-Geiger'),
    entries = entries}
end

---------------------------------------------------------------------------
-- Zeitzonen
---------------------------------------------------------------------------
OPS.timezones = function(o)
  local S = I.S()
  local L = S.lang
  local d = I.data('timezones')
  local cols = I.list(o.colors or '')
  local c1, c2, c3 = cols[1] or 'map-tz-1', cols[2] or 'map-tz-2', cols[3] or 'map-tz-3'
  local zones = d.zones or {}
  for _, z in ipairs(zones) do
    local f
    if z.zone ~= floor(z.zone) then f = c3
    elseif floor(z.zone) % 2 == 0 then f = c1 else f = c2 end
    I.polygons(I.polys_of(z.poly, 1000), o.style, 'fill=' .. f)
  end
  if o.outline then
    for _, z in ipairs(zones) do
      local rs = {}
      for _, p in ipairs(I.polys_of(z.poly, 1000)) do for _, r in ipairs(p) do rs[#rs + 1] = r end end
      I.lines(rs, o.outline, true)
    end
  end
  if o.labels ~= 'false' and o.labels then
    local la = tonumber(o.labelat) or ((S.latmax or 90) > 80 and 75 or (S.latmax - 3))
    for h = -12, 12 do
      local lon = h * 15
      local x, y, vis = I.projpoint(lon, la)
      if vis and I.inframe(x, y) then
        local t = (h > 0 and '+' or (h < 0 and '$-$' or '\\pm')) .. abs(h)
        if h == 0 then t = '0' end
        if o.utc then t = 'UTC' .. ((h ~= 0) and t or '') end
        I.node(x, y, o.lstyle, t)
      end
    end
  end
  S.legend = {title = o.title or ((L == 'en') and 'Time zones' or 'Zeitzonen'), entries = {
    {kind = 'box', style = 'fill=' .. c1, text = (L == 'en') and 'even offset' or 'gerade Stundenzahl'},
    {kind = 'box', style = 'fill=' .. c2, text = (L == 'en') and 'odd offset' or 'ungerade Stundenzahl'},
    {kind = 'box', style = 'fill=' .. c3, text = (L == 'en') and 'half or quarter hour' or 'halbe/viertel Stunde'}}}
  -- Zonenzeit eines Ortes
end
OPS.zonetime = function(o)
  local q = I.getpoint(o.at)
  if not q then return end
  local d = I.data('timezones')
  local found
  for _, z in ipairs(d.zones or {}) do
    for _, p in ipairs(I.polys_of(z.poly, 1000)) do
      -- Punkt im Polygon (gerade/ungerade, Laenge/Breite)
      local inside = false
      for ri, r in ipairs(p) do
        local n = #r
        local j = n
        for i = 1, n do
          local xi, yi, xj, yj = r[i][1], r[i][2], r[j][1], r[j][2]
          if ((yi > q[2]) ~= (yj > q[2])) and (q[1] < (xj - xi) * (q[2] - yi) / (yj - yi) + xi) then
            inside = not inside
          end
          j = i
        end
      end
      if inside then found = z.zone break end
    end
    if found then break end
  end
  if not found then found = floor(q[1] / 15 + 0.5) end
  local h = floor(abs(found))
  local m = floor((abs(found) - h) * 60 + 0.5)
  local t = 'UTC' .. ((found >= 0) and '+' or '$-$') .. h .. ((m > 0) and fmt(':%02d', m) or '')
  I.setvalue(o.name or 'zone', t, fmt('%.2f', found))
end

---------------------------------------------------------------------------
-- Meeresstroemungen
---------------------------------------------------------------------------
-- Catmull-Rom-Glaettung in Laenge/Breite
local function smooth(pts, k)
  k = k or 6
  local p = {}
  for i, q in ipairs(pts) do p[i] = {q[1], q[2]} end
  for i = 2, #p do
    while p[i][1] - p[i - 1][1] > 180 do p[i][1] = p[i][1] - 360 end
    while p[i][1] - p[i - 1][1] < -180 do p[i][1] = p[i][1] + 360 end
  end
  local n = #p
  if n < 3 then return p end
  local res = {}
  for i = 1, n - 1 do
    local p0 = p[max(1, i - 1)]
    local p1, p2 = p[i], p[i + 1]
    local p3 = p[min(n, i + 2)]
    for j = 0, k - 1 do
      local t = j / k
      local t2, t3 = t * t, t * t * t
      local function cr(a, b, c, d) return 0.5 * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3) end
      res[#res + 1] = {cr(p0[1], p1[1], p2[1], p3[1]), cr(p0[2], p1[2], p2[2], p3[2])}
    end
  end
  res[#res + 1] = p[n]
  return res
end
G.smooth = smooth
OPS.currents = function(o)
  local S = I.S()
  local L = S.lang
  local d = I.data('currents').currents or {}
  local which = o.which or 'all'
  local want
  if o.list and o.list ~= '' then
    want = {}
    for _, k in ipairs(I.splitnames(o.list)) do want[I.lower(k)] = true end
  end
  for _, c in ipairs(d) do
    local ok = (which == 'all') or (which == 'warm' and c.warm) or (which == 'cold' and not c.warm)
    if want then ok = want[I.lower(c.de)] or want[I.lower(c.en)] end
    if ok then
      local pts = smooth(c.pts)
      I.lines({pts}, c.warm and o.warm or o.cold)
      if o.labels then
        local m = c.pts[floor(#c.pts / 2) + 1]
        local name = (L == 'de') and c.de or c.en
        local t = I.quiztext(o, name, name, m[1], m[2])
        local x, y, vis = I.projpoint(m[1], m[2])
        if t and vis and I.inframe(x, y) then I.node(x, y, o.lstyle, t, c.warm and 'map warm label' or 'map cold label') end
      end
    end
  end
  local entries = {
    {kind = 'arrow', style = I.stylename(o.warm), text = (L == 'en') and 'warm current' or 'warme Meeresströmung'},
    {kind = 'arrow', style = I.stylename(o.cold), text = (L == 'en') and 'cold current' or 'kalte Meeresströmung'}}
  S.legend = {title = o.title or ((L == 'en') and 'Ocean currents' or 'Meeresströmungen'), entries = entries}
end

---------------------------------------------------------------------------
-- Planetarische Zirkulation: Druck- und Windguertel
---------------------------------------------------------------------------
OPS.winds = function(o)
  local S = I.S()
  local L = S.lang
  local season = I.lower(o.season or 'annual')
  local sh = 5
  if season == 'january' or season == 'januar' or season == 'jan' then sh = -3
  elseif season == 'july' or season == 'juli' or season == 'jul' then sh = 12 end
  if tonumber(o.shift) then sh = tonumber(o.shift) end
  local belts = {
    {sh, 'low', (L == 'en') and 'ITCZ' or 'ITC'},
    {30 + sh / 2, 'high'}, {-30 + sh / 2, 'high'},
    {60 + sh / 3, 'low'}, {-60 + sh / 3, 'low'},
    {88, 'high'}, {-88, 'high'}}
  local step = tonumber(o.lonstep) or 30
  -- Druckguertel
  if o.belts ~= 'false' then
    for _, b in ipairs(belts) do
      if abs(b[1]) < 85 then
        I.lines({I.parallelline(b[1])}, (b[2] == 'low') and o.low or o.high)
      end
      local letter = (b[2] == 'high') and 'H' or ((L == 'en') and 'L' or 'T')
      for lon = S.lon0 - 180 + step, S.lon0 + 180 - 1, step * 2 do
        local x, y, vis = I.projpoint(lon, b[1])
        if vis and I.inframe(x, y) then
          I.node(x, y, nil, letter, (b[2] == 'high') and 'map high label' or 'map low label')
        end
      end
    end
  end
  -- Winde: Mitte, Richtung (dlon, dlat)
  local function arrows(la0, la1, dl, dp)
    local mid = (la0 + la1) / 2
    for lon = S.lon0 - 180 + step / 2, S.lon0 + 180 - 1, step do
      local a = {lon - dl * 5, mid - dp * 3}
      local b = {lon + dl * 5, mid + dp * 3}
      local line = {}
      for i = 0, 8 do line[#line + 1] = {a[1] + (b[1] - a[1]) * i / 8, a[2] + (b[2] - a[2]) * i / 8} end
      I.lines({line}, o.wind)
    end
  end
  if o.arrows ~= 'false' then
    arrows(sh, 30 + sh / 2, -1, -1)            -- NO-Passat
    arrows(-30 + sh / 2, sh, -1, 1)            -- SO-Passat
    arrows(30 + sh / 2, 60 + sh / 3, 1, 1)     -- Westwinde N
    arrows(-60 + sh / 3, -30 + sh / 2, 1, -1)  -- Westwinde S
    arrows(60 + sh / 3, 85, -1, -1)            -- polare Ostwinde N
    arrows(-85, -60 + sh / 3, -1, 1)           -- polare Ostwinde S
  end
  if o.labels then
    local lab = (L == 'en') and {'NE trades', 'SE trades', 'westerlies', 'westerlies', 'polar easterlies', 'polar easterlies'}
      or {'Nordostpassat', 'Südostpassat', 'Westwinde', 'Westwinde', 'polare Ostwinde', 'polare Ostwinde'}
    local mids = {(sh + 30 + sh / 2) / 2, (-30 + sh / 2 + sh) / 2, (30 + sh / 2 + 60 + sh / 3) / 2,
      (-60 + sh / 3 - 30 + sh / 2) / 2, (60 + sh / 3 + 85) / 2, (-85 - 60 + sh / 3) / 2}
    local lon = tonumber(o.labellon) or S.lon0
    for i, m in ipairs(mids) do
      local t = I.quiztext(o, lab[i], lab[i], lon, m)
      local x, y, vis = I.projpoint(lon, m)
      if t and vis and I.inframe(x, y) then I.node(x, y, o.lstyle, t) end
    end
  end
  local entries = {
    {kind = 'arrow', style = I.stylename(o.wind), text = (L == 'en') and 'prevailing wind' or 'vorherrschender Wind'},
    {kind = 'line', style = I.stylename(o.low), text = (L == 'en') and 'low pressure belt' or 'Tiefdruckrinne'},
    {kind = 'line', style = I.stylename(o.high), text = (L == 'en') and 'high pressure belt' or 'Hochdruckgürtel'}}
  S.legend = {title = o.title or ((L == 'en') and 'Global circulation' or 'Planetarische Zirkulation'), entries = entries}
end

---------------------------------------------------------------------------
-- Historische Grenzen
---------------------------------------------------------------------------
-- Quellen der mitgelieferten Jahresstaende
local HIST = {
  cliopatria = {prefix = 'clio', years = {1, 500, 1000, 1200, 1400, 1500, 1600, 1700, 1789, 1815,
    1848, 1871, 1880, 1900, 1914, 1920, 1938, 1945, 1960, 1994}},
  ohm = {prefix = 'ohm', years = {1, 500, 1000, 1200, 1400, 1500, 1600, 1700, 1789, 1815,
    1848, 1871, 1880, 1900, 1914, 1920, 1938, 1945, 1960, 1994}},
}
HIST.clio = HIST.cliopatria
HIST.openhistoricalmap = HIST.ohm

-- kleiner JSON-Leser (fuer GeoJSON-Dateien der Nutzer)
local function json_decode(str)
  local pos = 1
  local find, sub, byte = string.find, string.sub, string.byte
  local function ws() pos = (find(str, '[^ \t\r\n]', pos)) or (#str + 1) end
  local value
  local function utf8c(c)
    if utf8 and utf8.char then return utf8.char(c) end
    if c < 128 then return string.char(c) end
    if c < 2048 then return string.char(192 + c // 64, 128 + c % 64) end
    return string.char(224 + c // 4096, 128 + (c // 64) % 64, 128 + c % 64)
  end
  local esc = {['"'] = '"', ['\\'] = '\\', ['/'] = '/', b = '\b', f = '\f', n = '\n', r = '\r', t = '\t'}
  local function jstring()
    pos = pos + 1
    local buf, s0 = {}, pos
    while true do
      local q = find(str, '["\\]', pos)
      if not q then error('JSON: Zeichenkette ohne Ende') end
      buf[#buf + 1] = sub(str, pos, q - 1)
      if sub(str, q, q) == '"' then pos = q + 1 break end
      local c = sub(str, q + 1, q + 1)
      if c == 'u' then
        local n = tonumber(sub(str, q + 2, q + 5), 16) or 63
        if n >= 0xD800 and n <= 0xDBFF and sub(str, q + 6, q + 7) == '\\u' then
          local lo = tonumber(sub(str, q + 8, q + 11), 16) or 0xDC00
          n = 0x10000 + (n - 0xD800) * 1024 + (lo - 0xDC00)
          pos = q + 12
        else
          pos = q + 6
        end
        buf[#buf + 1] = utf8c(n)
      else
        buf[#buf + 1] = esc[c] or c
        pos = q + 2
      end
    end
    return table.concat(buf)
  end
  value = function()
    ws()
    local c = sub(str, pos, pos)
    if c == '{' then
      local t = {}
      pos = pos + 1 ws()
      if sub(str, pos, pos) == '}' then pos = pos + 1 return t end
      while true do
        ws()
        local k = jstring()
        ws() pos = pos + 1 -- ':'
        t[k] = value()
        ws()
        local d = sub(str, pos, pos) pos = pos + 1
        if d == '}' then return t end
      end
    elseif c == '[' then
      local t = {}
      pos = pos + 1 ws()
      if sub(str, pos, pos) == ']' then pos = pos + 1 return t end
      while true do
        t[#t + 1] = value()
        ws()
        local d = sub(str, pos, pos) pos = pos + 1
        if d == ']' then return t end
      end
    elseif c == '"' then
      return jstring()
    elseif find(str, '^true', pos) then pos = pos + 4 return true
    elseif find(str, '^false', pos) then pos = pos + 5 return false
    elseif find(str, '^null', pos) then pos = pos + 4 return nil
    else
      local a, e = find(str, '^-?[%d.]+[eE]?[-+]?%d*', pos)
      if not a then error('JSON: unerwartetes Zeichen an Stelle ' .. pos) end
      pos = e + 1
      return tonumber(sub(str, a, e))
    end
  end
  return value()
end
I.json_decode = json_decode

local function prop(p, key, ...)
  if key and key ~= '' then return p[key] end
  for _, k in ipairs({...}) do if p[k] ~= nil and p[k] ~= '' then return p[k] end end
end
local function yearof(v, default)
  if type(v) == 'number' then return v end
  if type(v) ~= 'string' then return default end
  local y, m = v:match('^(-?%d+)%-?(%d?%d?)')
  if not y then return default end
  return tonumber(y) + ((tonumber(m) or 1) - 1) / 12
end
-- GeoJSON -> Datensatz wie die mitgelieferten Dateien (Grad, Massstab 1)
local geocache = {}
local function geojson(o)
  local path = o.file
  if kpse and kpse.find_file then path = kpse.find_file(o.file) or o.file end
  local key = path .. '|' .. (o.namekey or '') .. '|' .. (o.subkey or '')
  if geocache[key] then return geocache[key] end
  local f = io.open(path, 'r')
  if not f then I.warn('Datei ' .. o.file .. ' nicht gefunden') return {countries = {}} end
  local txt = f:read('a') f:close()
  local ok, j = pcall(json_decode, txt)
  if not ok or type(j) ~= 'table' then
    I.warn('Datei ' .. o.file .. ': kein lesbares GeoJSON (' .. tostring(j) .. ')')
    return {countries = {}}
  end
  local feats = j.features or (j.type == 'Feature' and {j}) or {}
  local res = {scale = 1, countries = {}}
  for _, ft in ipairs(feats) do
    local g, p = ft.geometry, ft.properties or {}
    if type(g) == 'table' and (g.type == 'Polygon' or g.type == 'MultiPolygon') then
      local polys = (g.type == 'Polygon') and {g.coordinates} or g.coordinates
      local out = {}
      local bx, ba, cx, cy = nil, -1, 0, 0
      for _, poly in ipairs(polys) do
        local pp = {}
        for ri, ring in ipairs(poly) do
          local r = {}
          for _, q in ipairs(ring) do r[#r + 1] = q[1] r[#r + 1] = q[2] end
          if #r >= 6 then
            if r[1] == r[#r - 1] and r[2] == r[#r] then r[#r] = nil r[#r] = nil end
            pp[#pp + 1] = r
            if ri == 1 then
              -- Flaeche und Schwerpunkt des groessten Teils fuer die Beschriftung
              local A, X, Y = 0, 0, 0
              for k = 1, #r - 1, 2 do
                local k2 = (k + 2 > #r) and 1 or k + 2
                local c = r[k] * r[k2 + 1] - r[k2] * r[k + 1]
                A, X, Y = A + c, X + (r[k] + r[k2]) * c, Y + (r[k + 1] + r[k2 + 1]) * c
              end
              if A ~= 0 and math.abs(A) > ba then ba, cx, cy = math.abs(A), X / (3 * A), Y / (3 * A) end
            end
          end
        end
        if #pp > 0 then out[#out + 1] = pp end
      end
      local name = prop(p, o.namekey, 'NAME', 'Name', 'name', 'name:en', 'NAME_EN', 'ADMIN')
      if #out > 0 and name then
        name = tostring(name)
        local s = prop(p, o.subkey, 'SUBJECTO', 'MemberOf', 'sovereign', 'SOVEREIGNT')
        s = s and tostring(s):gsub('^%((.*)%)$', '%1') or name
        res.countries[#res.countries + 1] = {name = name, sub = s, poly = out, lx = cx, ly = cy,
          from = yearof(prop(p, o.fromkey, 'FromYear', 'start_date', 'from'), nil),
          to = yearof(prop(p, o.tokey, 'ToYear', 'end_date', 'to'), nil)}
      end
    end
  end
  geocache[key] = res
  return res
end

OPS.historical = function(o)
  local S = I.S()
  local d, best
  if o.file then
    d = geojson(o)
    local y = tonumber(o.year)
    if y then
      local keep = {}
      for _, c in ipairs(d.countries) do
        if (not c.from or c.from <= y + 0.5) and (not c.to or y + 0.5 <= c.to + 1) then keep[#keep + 1] = c end
      end
      d = {scale = 1, countries = keep}
    end
    best = y or ''
  else
    local src = I.lower(o.source or S.histsource or 'cliopatria')
    local H = HIST[src]
    if not H then I.warn('historische Grenzen: unbekannte Quelle ' .. src) H = HIST.cliopatria end
    local y = tonumber(o.year) or 1914
    best = H.years[1]
    for _, v in ipairs(H.years) do if abs(v - y) < abs(best - y) then best = v end end
    if best ~= y then I.warn('historische Grenzen: nehme ' .. best .. ' statt ' .. y) end
    d = I.data(H.prefix .. best)
  end
  local SC = d.scale or 1000
  local sel = I.splitnames(o.list or 'all')
  local all = (#sel == 0) or (#sel == 1 and (I.lower(sel[1]) == 'all' or sel[1] == '*'))
  local found = {}
  for _, c in ipairs(d.countries or {}) do
    local ok = all
    if not ok then
      for _, k in ipairs(sel) do
        if I.lower(k) == I.lower(c.name) or I.lower(k) == I.lower(c.sub or '') then ok = true end
      end
    end
    if ok then found[#found + 1] = c end
  end
  -- Farben: gierig nach Nachbarschaft der Rechtecke
  local col = {}
  if o.political then
    local bb = {}
    for i, c in ipairs(found) do
      local a, b, cc, dd = math.huge, -math.huge, math.huge, -math.huge
      for _, p in ipairs(c.poly) do
        local r = p[1]
        for k = 1, #r - 1, 2 do
          a, b = min(a, r[k]), max(b, r[k]) cc, dd = min(cc, r[k + 1]), max(dd, r[k + 1])
        end
      end
      bb[i] = {a, b, cc, dd}
    end
    for i, c in ipairs(found) do
      local used = {}
      for j = 1, i - 1 do
        local A, B = bb[i], bb[j]
        if A[1] <= B[2] + 0.2 * SC and B[1] <= A[2] + 0.2 * SC and A[3] <= B[4] + 0.2 * SC and B[3] <= A[4] + 0.2 * SC then
          used[col[j]] = true
        end
      end
      local k = 1
      while used[k] and k < 7 do k = k + 1 end
      col[i] = k
    end
  end
  for i, c in ipairs(found) do
    local extra = o.political and ('map color ' .. col[i]) or nil
    I.polygons(I.polys_of(c.poly, SC), o.style, extra)
  end
  if o.outline then
    local rs = {}
    for _, c in ipairs(found) do
      for _, p in ipairs(I.polys_of(c.poly, SC)) do for _, r in ipairs(p) do rs[#rs + 1] = r end end
    end
    I.lines(rs, o.outline, true)
  end
  if o.labels then
    for _, c in ipairs(found) do
      local x, y, vis = I.projpoint(c.lx, c.ly)
      if vis and I.inframe(x, y) then
        local t = I.quiztext(o, c.name, c.name, c.lx, c.ly)
        if t then I.node(x, y, o.lstyle, t) end
      end
    end
  end
  I.setvalue((o.name or 'historical') .. '-year', tostring(best), tostring(best))
  I.setvalue((o.name or 'historical') .. '-count', tostring(#found), tostring(#found))
end

---------------------------------------------------------------------------
-- Sonne: Bahn des Bildpunkts, Sonnenstand an einem Ort
---------------------------------------------------------------------------
local Astro = I.Astro
OPS.subsolarpath = function(o)
  local S = I.S()
  local y = tonumber((o.date or S.today or '2026'):match('^(%d+)')) or 2026
  local t = o.time or '12:00'
  local pts = {}
  if o.mode == 'day' then
    local jd0 = I.parsedate(o.date or S.today, '00:00')
    for h = 0, 24, 0.25 do
      local lon, lat = I.subsolar(jd0 + h / 24)
      pts[#pts + 1] = {lon, lat}
    end
  else
    local jd0 = I.parsedate(y .. '-01-01', t)
    local step = tonumber(o.days) or 2
    for dd = 0, 366, step do
      local lon, lat = I.subsolar(jd0 + dd)
      pts[#pts + 1] = {lon, lat}
    end
  end
  -- Teile an der Datumsgrenze nicht verbinden: lines() macht das selbst
  I.lines({pts}, o.style)
  if o.marks then
    local jd0 = I.parsedate(y .. '-01-01', t)
    local L = S.lang
    local mon = (L == 'en') and {'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'}
      or {'Jan', 'Feb', 'Mär', 'Apr', 'Mai', 'Jun', 'Jul', 'Aug', 'Sep', 'Okt', 'Nov', 'Dez'}
    local P, ml = {}, 0
    for m = 1, 12 do
      local lon, lat = I.subsolar(I.parsedate(fmt('%d-%02d-21', y, m), t))
      P[m] = {lon, lat}; ml = ml + lon / 12
    end
    for m = 1, 12 do
      local x, yy, vis = I.projpoint(P[m][1], P[m][2])
      if vis and I.inframe(x, yy) then
        I.node(x, yy, nil, '', 'map dot')
        -- Beschriftung auf die Seite der Acht, auf der der Punkt liegt
        local anc = (P[m][1] >= ml) and 'anchor=west' or 'anchor=east'
        I.node(x, yy, o.lstyle, '21.\\,' .. mon[m], anc)
      end
    end
  end
end
OPS.sunpos = function(o)
  local S = I.S()
  local q = I.getpoint(o.at)
  if not q then return end
  local jd = I.parsedate(o.date or S.today, o.time)
  local _, ra, dec = Astro.sun(jd)
  local lst = Astro.gmst(jd) * 15 + q[1]
  local hdeg = Astro.hourangle(lst, ra)
  local az, alt = Astro.equ2hz(hdeg, dec, q[2])
  local nm = o.name or 'sun'
  I.setvalue(nm .. '-altitude', I.numtext(alt, 1) .. '$^\\circ$', fmt('%.4f', alt))
  I.setvalue(nm .. '-azimuth', I.numtext(az, 1) .. '$^\\circ$', fmt('%.4f', az))
  I.setvalue(nm .. '-declination', I.numtext(dec, 2) .. '$^\\circ$', fmt('%.4f', dec))
  I.setvalue(nm .. '-latitude', I.degtext(q[2], 'lat'), fmt('%.4f', q[2]))
  I.setvalue(nm .. '-longitude', I.degtext(q[1], 'lon'), fmt('%.4f', q[1]))
  -- Mittagshoehe
  local noon = 90 - abs(q[2] - dec)
  I.setvalue(nm .. '-noon', I.numtext(noon, 1) .. '$^\\circ$', fmt('%.4f', noon))
end
end
