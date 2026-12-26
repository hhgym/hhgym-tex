-- hhgym-geo-cartography.lua -- Bibliothek cartography von hhgym-geo: Koordinaten, Missweisung,
-- UTM, Nordrichtungen, Windrose, Antipoden, wahre Groesse, Horizont, Massstab
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Wird von hhgym-geo.lua bei Bedarf geladen: return function(G, I, OPS).
-- Rechnung: hhgym-base-geodesy.lua (UTM, MGRS, World Magnetic Model WMM2025).
return function(G, I, OPS)
local GD = require('hhgym-base-geodesy')
local floor, ceil, abs, max, min, sin, cos, rad, deg, sqrt = math.floor, math.ceil, math.abs, math.max, math.min, math.sin, math.cos, math.rad, math.deg, math.sqrt
local fmt = string.format
local num, PT = I.num, I.PT
local function L(de, en) return I.S().lang == 'en' and en or de end
local function length(s, def)
  if not s then return def end
  local v = require('hhgym-base-place').length(s)
  return v and v * PT or def
end
-- Jahr als Dezimalzahl aus date/year
local function year(o)
  if o.year then return tonumber(o.year) or 2027 end
  local A = I.Astro
  local jd = A.parsejd(o.date or I.S().today, '', 0)
  local y = A.caldate(jd)
  return y + (jd - A.jd(y, 1, 1)) / 365.25
end
local function nice(x)
  local e = 10 ^ floor(math.log(x, 10) + 1e-9)
  for _, m in ipairs({ 1, 2, 5, 10 }) do if m * e >= x * (1 - 1e-9) then return m * e end end
end
local function angle(v, digits) return I.numtext(v, digits or 1) .. '^\\circ' end
-- Winkel mit Richtung: 4,5 Grad O
local function eastwest(v, digits)
  return angle(abs(v), digits) .. '\\,' .. (v >= 0 and '\\text{' .. L('O', 'E') .. '}' or '\\text{W}')
end
local function place(s)
  local q = I.getpoint(I.trim(s))
  if q then q.label = q.name or (q.city and I.cityname(q.city)) or (s:match('^[%s%-%d%.]+,') and '' or I.trim(s:match('^([^=]+)=') or s)) end
  return q
end

---------------------------------------------------------------------------
-- Werte eines Ortes
---------------------------------------------------------------------------
OPS.coordinates = function(o)
  local q = place(o.at)
  if not q then return end
  local n, lo, la = o.name, I.wrap180(q[1]), q[2]
  I.setvalue(n, I.dms(la, 'lat') .. ', ' .. I.dms(lo, 'lon'), '0')
  I.setvalue(n .. '-lat', I.dms(la, 'lat'), fmt('%.6f', la))
  I.setvalue(n .. '-lon', I.dms(lo, 'lon'), fmt('%.6f', lo))
  I.setvalue(n .. '-decimal', '$' .. angle(la, 4) .. ',\\; ' .. angle(lo, 4) .. '$', '0')
  local alat, alon = -la, I.wrap180(lo + 180)
  I.setvalue(n .. '-antipode', I.dms(alat, 'lat') .. ', ' .. I.dms(alon, 'lon'), '0')
  local m = GD.magnetic(lo, la, 0, year(o))
  I.setvalue(n .. '-declination', '$' .. eastwest(m.D) .. '$', fmt('%.4f', m.D))
  I.setvalue(n .. '-inclination', '$' .. angle(m.I) .. '$', fmt('%.4f', m.I))
  I.setvalue(n .. '-intensity', I.numtext(m.F / 1000, 1) .. '\\,\\textmu T', fmt('%.4f', m.F / 1000))
  if la > -80 and la < 84 then
    local u = GD.utm(lo, la)
    I.setvalue(n .. '-zone', u.zone .. (u.band or ''), u.zone)
    I.setvalue(n .. '-easting', fmt('%.0f', u.e) .. '\\,m', fmt('%.3f', u.e))
    I.setvalue(n .. '-northing', fmt('%.0f', u.n) .. '\\,m', fmt('%.3f', u.n))
    I.setvalue(n .. '-utm', u.zone .. (u.band or '') .. ' ' .. fmt('%.0f', u.e) .. ' ' .. fmt('%.0f', u.n), '0')
    I.setvalue(n .. '-mgrs', GD.mgrs(u, tonumber(o.digits) or 5), '0')
    I.setvalue(n .. '-convergence', '$' .. eastwest(u.conv, 2) .. '$', fmt('%.5f', u.conv))
    I.setvalue(n .. '-scale', I.numtext(u.k, 5), fmt('%.7f', u.k))
    I.setvalue(n .. '-grid-angle', '$' .. eastwest(m.D - u.conv) .. '$', fmt('%.4f', m.D - u.conv))
  end
end
-- Massstab der Karte an einem Ort (Vorgabe Kartenmitte), Papierlaenge gegen Natur
local function scaleat(q)
  local S = I.S()
  local lo, la
  if q then lo, la = q[1], q[2]
  elseif S.region then lo, la = (S.region[1] + S.region[2]) / 2, (S.region[3] + S.region[4]) / 2
  else lo, la = S.lon0 or 0, S.lat0 or 0 end
  local x1, y1 = I.projpoint(lo - 0.01, la)
  local x2, y2 = I.projpoint(lo + 0.01, la)
  local m = rad(0.02) * cos(rad(la)) * I.EARTH * 1000     -- m
  local p = sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) / PT / 100 -- m Papier
  return m / p, lo, la
end
OPS.scalevalue = function(o)
  local s = scaleat(o.place and place(o.place))
  local e = 10 ^ (floor(math.log(s, 10)) - 1)
  local t = I.numtext(floor(s / e + 0.5) * e, 0)
  I.setvalue(o.name, '1\\,:\\,' .. t, fmt('%.0f', s))
end

---------------------------------------------------------------------------
-- Windrose und Nordpfeil
---------------------------------------------------------------------------
OPS.compass = function(o)
  local S = I.S()
  local F = S.frame
  local r = length(o.radius, 0.75 * PT)
  local at = o.at and o.at ~= '' and o.at
  local q = o.place and place(o.place)
  local x, y
  if q then x, y = I.projpoint(q[1], q[2])
  else
    local kx, ky = F[3] - r - 12, F[4] - r - 14
    if o.corner then
      if o.corner:find('left') then kx = F[1] + r + 12 end
      if o.corner:find('bottom') then ky = F[2] + r + 12 end
    end
    x, y = kx, ky
  end
  -- Nordrichtung an der Stelle q bzw. in der Kartenmitte
  local lo, la
  if q then lo, la = q[1], q[2]
  elseif S.region then lo, la = (S.region[1] + S.region[2]) / 2, (S.region[3] + S.region[4]) / 2
  else lo, la = S.lon0 or 0, S.lat0 or 0 end
  local a1, b1 = I.projpoint(lo, la - 0.005)
  local a2, b2 = I.projpoint(lo, la + 0.005)
  local turn = deg(math.atan(b2 - b1, a2 - a1)) - 90
  I.emit(fmt('\\begin{scope}[shift={%s},rotate=%s]\n', at or fmt('(%spt,%spt)', num(x), num(y)), num(turn)))
  local function P(a, d) return fmt('(%spt,%spt)', num(d * r * sin(rad(a))), num(d * r * cos(rad(a)))) end
  local kind = o.kind or 'rose'
  local E = L('O', 'E')
  if kind == 'arrow' then
    I.emit('\\path[map compass dark] ' .. P(0, 1) .. ' -- ' .. P(155, 0.75) .. ' -- ' .. P(180, 0.35) .. ' -- cycle;\n')
    I.emit('\\path[map compass light] ' .. P(0, 1) .. ' -- ' .. P(205, 0.75) .. ' -- ' .. P(180, 0.35) .. ' -- cycle;\n')
    I.emit(fmt('\\node[map compass label,anchor=center] at %s {N};\n', P(0, 1.28)))
  else
    if kind == 'degrees' then
      I.emit(fmt('\\draw[map compass ring] (0,0) circle[radius=%spt] circle[radius=%spt];\n', num(r), num(0.86 * r)))
      for a = 0, 350, 10 do I.emit('\\draw[map compass ring] ' .. P(a, a % 30 == 0 and 0.86 or 0.93) .. ' -- ' .. P(a, 1) .. ';\n') end
      for a = 30, 330, 30 do
        if a % 90 ~= 0 then I.emit(fmt('\\node[map compass degree,rotate=%d] at %s {%d};\n', -a, P(a, 1.13), a)) end
      end
    end
    local s = kind == 'degrees' and 0.8 or 1
    for _, set in ipairs({ { 45, 0.62, 0.17 }, { 0, 1, 0.2 } }) do
      for a = set[1], set[1] + 270, 90 do
        I.emit('\\path[map compass dark] (0,0) -- ' .. P(a, set[2] * s) .. ' -- ' .. P(a + 45, set[3] * s) .. ' -- cycle;\n')
        I.emit('\\path[map compass light] (0,0) -- ' .. P(a, set[2] * s) .. ' -- ' .. P(a - 45, set[3] * s) .. ' -- cycle;\n')
      end
    end
    for a, t in pairs({ [0] = 'N', [90] = E, [180] = 'S', [270] = 'W' }) do
      I.emit(fmt('\\node[map compass label] at %s {%s};\n', P(a, 1.24), t))
    end
    if o.magnetic then
      local D = GD.magnetic(lo, la, 0, year(o)).D
      I.emit('\\draw[map compass needle] ' .. P(D + 180, 0.8 * s) .. ' -- ' .. P(D, 0.95 * s) .. ';\n')
    end
  end
  I.emit('\\end{scope}\n')
end

---------------------------------------------------------------------------
-- Erdmagnetfeld: Linien gleicher Missweisung, Inklination oder Staerke
---------------------------------------------------------------------------
OPS.isogonic = function(o)
  local Dm = require('hhgym-base-dem')
  local yr = year(o)
  local kind = o.kind or 'declination'
  local st = 3
  local nx, ny = 120, 58
  local F = {}
  for j = 0, ny do
    F[j] = {}
    local la = -87 + j * st
    for i = 0, nx do
      local m = i == nx and F[j][0] or GD.magnetic(-180 + i * st, la, 0, yr)
      F[j][i] = m
    end
  end
  local list = {}
  if o.levels then list = I.numlist(o.levels)
  else
    local a, b, s
    if kind == 'inclination' then a, b, s = -90, 90, 10 elseif kind == 'intensity' then a, b, s = 20, 70, 5 else a, b, s = -180, 180, 10 end
    s = tonumber(o.interval) or s
    for v = ceil(a / s) * s + (kind == 'declination' and s or 0), b, s do list[#list + 1] = v end
  end
  local labels = {}
  for _, v in ipairs(list) do
    local f
    if kind == 'inclination' then f = function(i, j) return F[j][i].I - v end
    elseif kind == 'intensity' then f = function(i, j) return F[j][i].F / 1000 - v end
    else f = function(i, j) return sin(rad(F[j][i].D - v)) end end
    local buf = {}
    for _, l in ipairs(Dm.contours(f, nx, ny, 0)) do
      local cur
      local function add(p)
        local lo, la = -180 + p[1] * st, -87 + p[2] * st
        local ok = abs(la) < 84
        if kind == 'declination' and ok then ok = abs(I.wrap180(GD.magnetic(lo, la, 0, yr).D - v)) < 60 end
        if ok then
          if not cur then cur = {} buf[#buf + 1] = cur end
          cur[#cur + 1] = { lo, la }
        else cur = nil end
      end
      for _, p in ipairs(l) do add(p) end
      if l.closed then add(l[1]) end
    end
    local k = v == 0 and o.zero or (v > 0 and o.style or o.neg)
    if kind == 'intensity' then k = o.style end
    I.lines(buf, k)
    if o.labels ~= 'false' then
      -- Beschriftung in der Mitte der laengsten Linie
      local best
      for _, l in ipairs(buf) do if #l > 12 and (not best or #l > #best) then best = l end end
      if best then
        for _, t in ipairs(#best > 60 and { 0.3, 0.75 } or { 0.5 }) do
          local p = best[max(1, floor(#best * t))]
          local x, y, vis = I.projpoint(p[1], p[2])
          for _, l in ipairs(labels) do if abs(l[1] - x) < 20 and abs(l[2] - y) < 9 then vis = false end end
          if vis and I.inframe(x, y) then
            labels[#labels + 1] = { x, y, kind == 'intensity' and I.numtext(v, 0) or '$' .. (v < 0 and kind == 'inclination' and '-' or '') .. I.numtext(abs(v), 0) .. '^\\circ' ..
              (kind == 'declination' and v ~= 0 and '\\,\\text{' .. (v > 0 and L('O', 'E') or 'W') .. '}' or '') .. '$' }
          end
        end
      end
    end
  end
  for _, l in ipairs(labels) do I.node(l[1], l[2], o.lstyle, l[3]) end
  if o.poles then
    -- Magnetpole: waagerechte Komponente null
    for _, s in ipairs({ { -140, 85, L('Nord', 'N') }, { 137, -64, L('Süd', 'S') } }) do
      local lo, la = s[1], s[2]
      local d = 2
      local best = GD.magnetic(lo, la, 0, yr).H
      while d > 0.005 do
        local moved = false
        for _, t in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
          local lo2, la2 = lo + t[1] * d / max(0.05, cos(rad(la))), la + t[2] * d
          if la2 < 89.9 and la2 > -89.9 then
            local h = GD.magnetic(lo2, la2, 0, yr).H
            if h < best then best, lo, la, moved = h, lo2, la2, true end
          end
        end
        if not moved then d = d / 2 end
      end
      lo = I.wrap180(lo)
      local key = s[2] > 0 and 'magnetic-north' or 'magnetic-south'
      I.setvalue(key, I.dms(la, 'lat') .. ', ' .. I.dms(lo, 'lon'), fmt('%.3f', la))
      local x, y, vis = I.projpoint(lo, la)
      if vis and I.inframe(x, y) then
        I.emit(fmt('\\path[map magnetic pole] (%spt,%spt) circle[radius=1.8pt];\n', num(x), num(y)))
      end
    end
  end
end

---------------------------------------------------------------------------
-- UTM
---------------------------------------------------------------------------
local BANDS = 'CDEFGHJKLMNPQRSTUVWX'
OPS.utmzones = function(o)
  local ls = {}
  local function seg(lo, a, b)
    local l = {}
    for t = 0, 24 do l[#l + 1] = { lo, a + (b - a) * t / 24 } end
    ls[#ls + 1] = l
  end
  for z = 1, 60 do
    local w = -180 + 6 * (z - 1)
    if z == 32 then seg(6, -80, 56) seg(3, 56, 64) seg(6, 64, 72)
    elseif z == 33 then seg(12, -80, 72) seg(9, 72, 84)
    elseif z == 34 then seg(18, -80, 72)
    elseif z == 35 then seg(24, -80, 72) seg(21, 72, 84)
    elseif z == 36 then seg(30, -80, 72)
    elseif z == 37 then seg(36, -80, 72) seg(33, 72, 84)
    elseif z == 38 then seg(42, -80, 84)
    else seg(w, -80, 84) end
  end
  for i = 0, 20 do
    local la = i == 20 and 84 or -80 + 8 * i
    if I.bool(o.bands) or i == 0 or i == 20 then
      local l = {}
      for lo = -180, 180, 3 do l[#l + 1] = { lo, la } end
      ls[#ls + 1] = l
    end
  end
  I.lines(ls, o.style)
  if o.labels then
    local S = I.S()
    local every = tonumber(o.labels) or 1
    local ll = tonumber(o.labelat) or (S.region and S.region[3] + 0.04 * (S.region[4] - S.region[3]) or 2)
    for z = 1, 60 do
      if z % every == 0 or every == 1 then
        local x, y, vis = I.projpoint(-183 + 6 * z, ll)
        if vis and I.inframe(x, y) then I.node(x, y, o.lstyle, z) end
      end
    end
    if I.bool(o.bands) then
      local lo = tonumber(o.labellon) or (S.region and S.region[1] + 0.02 * (S.region[2] - S.region[1]) or -177)
      for i = 1, 20 do
        local x, y, vis = I.projpoint(lo, i == 20 and 78 or -84 + 8 * i)
        if vis and I.inframe(x, y) then I.node(x, y, o.lstyle, BANDS:sub(i, i)) end
      end
    end
  end
end
OPS.utmgrid = function(o)
  local S = I.S()
  if not S.region then I.warn(L('\\mapUTMGrid braucht einen Kartenausschnitt (region)', '\\mapUTMGrid needs a map section (region)')) return end
  local r = S.region
  local clo, cla = (r[1] + r[2]) / 2, (r[3] + r[4]) / 2
  local zone = tonumber(o.zone) or GD.utm(clo, cla).zone
  local e0, e1, n0, n1 = 1e9, -1e9, 1e9, -1e9
  local south = cla < 0
  for i = 0, 10 do for j = 0, 10 do
    local u = GD.utm(r[1] + (r[2] - r[1]) * i / 10, r[3] + (r[4] - r[3]) * j / 10, zone)
    e0, e1, n0, n1 = min(e0, u.e), max(e1, u.e), min(n0, u.n), max(n1, u.n)
  end end
  local st = o.interval and tonumber(o.interval) * 1000 or nice((e1 - e0) / 8)
  local F = S.frame
  local lab = {}
  local function line(f, v, vert)
    local l, first = {}, nil
    for t = 0, 60 do
      local lo, la = f(t / 60)
      l[#l + 1] = { lo, la }
    end
    I.lines({ l }, o.style)
    -- Schnitt mit dem unteren bzw. linken Kartenrand
    for i = 2, #l do
      local x1, y1 = I.projpoint(l[i - 1][1], l[i - 1][2])
      local x2, y2 = I.projpoint(l[i][1], l[i][2])
      if vert and (y1 - F[2]) * (y2 - F[2]) <= 0 and y1 ~= y2 then
        local x = x1 + (x2 - x1) * (F[2] - y1) / (y2 - y1)
        if x > F[1] + 4 and x < F[3] - 4 then lab[#lab + 1] = { x, F[2] - 2, v, 'north' } end
      elseif not vert and (x1 - F[1]) * (x2 - F[1]) <= 0 and x1 ~= x2 then
        local y = y1 + (y2 - y1) * (F[1] - x1) / (x2 - x1)
        if y > F[2] + 3 and y < F[4] - 3 then lab[#lab + 1] = { F[1] - 2, y, v, 'east' } end
      end
    end
  end
  local de, dn = e1 - e0, n1 - n0
  for e = ceil(e0 / st) * st, e1, st do
    line(function(t) return GD.fromutm(zone, e, n0 - 0.1 * dn + 1.2 * dn * t, south) end, e, true)
  end
  for n = ceil(n0 / st) * st, n1, st do
    line(function(t) return GD.fromutm(zone, e0 - 0.1 * de + 1.2 * de * t, n, south) end, n)
  end
  if o.labels then
    for _, l in ipairs(lab) do
      I.node(l[1], l[2], o.lstyle, fmt(st < 1000 and '%.1f' or '%.0f', l[3] / 1000), 'anchor=' .. l[4])
    end
  end
  I.setvalue('utm-grid-interval', I.numtext(st / 1000, st < 1000 and 1 or 0) .. '\\,km', fmt('%g', st / 1000))
  I.setvalue('utm-grid-zone', zone, zone)
end

---------------------------------------------------------------------------
-- Antipoden, wahre Groesse, Horizont
---------------------------------------------------------------------------
OPS.antipodes = function(o)
  local d = I.data(I.S().res)
  local raw, sc = d.land or {}, d.scale
  local sel = {}
  if o.list and o.list ~= '' then
    local names = I.splitnames(o.list)
    for _, c in ipairs(d.countries or {}) do
      if I.matchcountry(c, names) then for _, p in ipairs(I.polys_of(c.poly, sc)) do sel[#sel + 1] = p end end
    end
  else sel = I.polys_of(raw, sc) end
  local out = {}
  for _, p in ipairs(sel) do
    local q = {}
    for _, r in ipairs(p) do
      local t = {}
      for i = #r, 1, -1 do t[#t + 1] = { r[i][1] + 180, -r[i][2] } end
      q[#q + 1] = t
    end
    out[#out + 1] = q
  end
  I.polygons(out, o.style)
end
-- Land laengentreu an eine andere Stelle der Kugel drehen
OPS.truesize = function(o)
  local t = place(o.at)
  if not t then return end
  local d = I.data(I.S().res)
  local names = I.splitnames(o.list)
  for _, c in ipairs(d.countries or {}) do
    if I.matchcountry(c, names) then
      local l1, p1, l2, p2 = c.lx, rad(c.ly), t[1], rad(t[2])
      local function move(q)
        local x, y, z = I.vec(q[1] - l1, q[2])
        x, z = x * cos(p1) + z * sin(p1), -x * sin(p1) + z * cos(p1)
        x, z = x * cos(p2) - z * sin(p2), x * sin(p2) + z * cos(p2)
        local lo, la = I.lonlat(x, y, z)
        return { lo + l2, la }
      end
      local out = {}
      for _, p in ipairs(I.polys_of(c.poly, d.scale)) do
        local q = {}
        for _, r in ipairs(p) do
          local s = {}
          for i, v in ipairs(r) do s[i] = move(v) end
          -- fortlaufende Laengen
          for i = 2, #s do s[i][1] = s[i][1] - 360 * floor((s[i][1] - s[i - 1][1]) / 360 + 0.5) end
          q[#q + 1] = s
        end
        out[#out + 1] = q
      end
      I.polygons(out, o.style)
      if o.labels then
        local x, y, vis = I.projpoint(t[1], t[2])
        if vis and I.inframe(x, y) then I.node(x, y, o.lstyle, I.S().lang == 'en' and c.en or c.de) end
      end
    end
  end
end
-- geodaetische Sichtweite: Hoehe h in m, Strahlenbrechung k
OPS.horizon = function(o)
  local q = place(o.at)
  local h = tonumber((tostring(o.r):gsub(',', '.')))
  if not q or not h then return end
  local k = tonumber(o.refraction) or 0.13
  local Re = I.EARTH * 1000 / (1 - k)
  local a = math.acos(Re / (Re + h)) * Re                 -- m
  local n = o.name or 'horizon'
  I.setvalue(n .. '-distance', I.numtext(a / 1000, a < 1e5 and 1 or 0) .. '\\,km', fmt('%.4f', a / 1000))
  I.setvalue(n .. '-dip', '$' .. angle(deg(math.acos(Re / (Re + h))), 2) .. '$', fmt('%.5f', deg(math.acos(Re / (Re + h)))))
  if o.nodraw then return end
  local ring = I.smallcircle(q[1], q[2], deg(a / (I.EARTH * 1000)))
  I.polygons({ { ring } }, o.style)
  local x, y, vis = I.projpoint(q[1], q[2])
  if vis and I.inframe(x, y) then I.emit(fmt('\\path[map horizon point] (%spt,%spt) circle[radius=1.3pt];\n', num(x), num(y))) end
end

---------------------------------------------------------------------------
-- Die drei Nordrichtungen eines Ortes und das UTM-Koordinatensystem
---------------------------------------------------------------------------
OPS.northdiagram = function(o)
  local q = place(o.at)
  if not q then return end
  local lo, la = I.wrap180(q[1]), q[2]
  local D = GD.magnetic(lo, la, 0, year(o)).D
  local g = GD.utm(lo, la).conv
  local h = length(o.height, 3.2 * PT)
  -- Winkel im Bild: hoechstens 32 Grad, kleine Winkel mindestens sichtbar
  local big = max(abs(D), abs(g), abs(D - g), 1e-3)
  local f = o.exaggeration and tonumber(o.exaggeration) or min(12, 26 / big)
  local function show(v) return v * f end
  local function P(a, r) return fmt('(%spt,%spt)', num(r * h * sin(rad(a))), num(r * h * cos(rad(a)))) end
  local rays = { { 0, 'true', L('GgN', 'TN') }, { show(g), 'grid', L('GiN', 'GN') }, { show(D), 'magnetic', L('MN', 'MN') } }
  for _, r in ipairs(rays) do
    I.emit(fmt('\\draw[map north %s] (0,0) -- %s;\n', r[2], P(r[1], 1)))
  end
  table.sort(rays, function(a, b) return a[1] < b[1] end)
  for i, r in ipairs(rays) do
    local lift = (i == 2 and rays[2][1] - rays[1][1] < 9 or (i == 3 and rays[3][1] - rays[2][1] < 9 and not (rays[2][1] - rays[1][1] < 9))) and 1.17 or 1.05
    I.emit(fmt('\\node[map north label] at %s {%s};\n', P(r[1], lift), r[3]))
  end
  local function arc(a, b, r, t, sty)
    if abs(a - b) < 0.8 then return end
    if a > b then a, b = b, a end
    I.emit(fmt('\\draw[map north arc,%s] %s arc[start angle=%s,end angle=%s,radius=%spt];\n', sty, P(a, r), num(90 - a), num(90 - b), num(r * h)))
    I.emit(fmt('\\node[map north value,anchor=west] at (%spt,%spt) {%s};\n', num(0.5 * h), num(t[1] * h), t[2]))
  end
  arc(0, show(D), 0.55, { 0.62, L('Missweisung ', 'declination ') .. '$' .. eastwest(D) .. '$' }, 'map north magnetic arc')
  arc(0, show(g), 0.78, { 0.44, L('Meridiankonvergenz ', 'convergence ') .. '$' .. eastwest(g, 2) .. '$' }, 'map north grid arc')
  arc(show(g), show(D), 0.32, { 0.26, L('Nadelabweichung ', 'grid magnetic angle ') .. '$' .. eastwest(D - g) .. '$' }, 'map north angle arc')
  if o.labels ~= 'false' then I.emit(fmt('\\node[map north label,anchor=north] at (0,-3pt) {%s};\n', q.label)) end
end
OPS.utmsketch = function(o)
  local q = place(o.at)
  if not q then return end
  local u = GD.utm(q[1], q[2])
  local south = q[2] < 0
  local h, w = length(o.height, 5.5 * PT), length(o.width, 4.2 * PT)
  -- schematisch: Zonenbreite am Aequator = 0.62 w, Hoehe bis 84 Grad
  local lo0 = u.cm
  local function X(lo, la) return (lo - lo0) / 6 * 0.62 * w * cos(rad(la)) end
  local function Y(la) return la / 90 * h * (south and 0.5 or 0.95) end
  local a, b = south and -80 or 0, south and 14 or 84
  local lw, rw = {}, {}
  for i = 0, 40 do
    local la = a + (b - a) * i / 40
    lw[#lw + 1] = fmt('(%spt,%spt)', num(X(lo0 - 3, la)), num(Y(la)))
    rw[#rw + 1] = fmt('(%spt,%spt)', num(X(lo0 + 3, la)), num(Y(la)))
  end
  local rev = {}
  for i = #rw, 1, -1 do rev[#rev + 1] = rw[i] end
  I.emit('\\path[map utm zone area] ' .. table.concat(lw, ' -- ') .. ' -- ' .. table.concat(rev, ' -- ') .. ' -- cycle;\n')
  local x0, y0 = -0.5 * w, 0
  I.emit(fmt('\\draw[map utm meridian] (0,%spt) -- (0,%spt) node[map utm label,above] {%s};\n', num(Y(a)), num(Y(b) + 6), L('Mittelmeridian ', 'central meridian ') .. I.dms(lo0, 'lon')))
  I.emit(fmt('\\draw[map utm equator] (%spt,0) -- (%spt,0) node[map utm label,anchor=%s east] {%s};\n', num(x0 - 6), num(0.62 * w), south and 'south' or 'north', L('Äquator', 'equator')))
  local px, py = X(q[1], q[2]), Y(q[2])
  local side = px >= 0
  I.emit(fmt('\\draw[map utm axis] (%spt,%spt) -- (%spt,%spt);\n', num(x0), num(min(0, Y(a))), num(x0), num(Y(b))))
  I.emit(fmt('\\draw[map utm dimension] (%spt,%spt) -- node[map utm label,above] {$E$} (%spt,%spt);\n', num(x0), num(py), num(px), num(py)))
  if south then
    I.emit(fmt('\\draw[map utm dimension] (%spt,%spt) -- node[map utm label,right] {$N$} (%spt,%spt);\n', num(px), num(Y(-80)), num(px), num(py)))
  else
    I.emit(fmt('\\draw[map utm dimension] (%spt,0) -- node[map utm label,right] {$N$} (%spt,%spt);\n', num(px), num(px), num(py)))
  end
  I.emit(fmt('\\draw[map utm dimension] (%spt,%spt) -- node[map utm label,below] {500\\,km} (0,%spt);\n', num(x0), num(south and Y(b) - 4 or -14), num(south and Y(b) - 4 or -14)))
  I.emit(fmt('\\fill[map utm point] (%spt,%spt) circle[radius=1.6pt] node[map utm label,anchor=south %s] {%s};\n', num(px), num(py), 'west', q.label))
  I.emit(fmt('\\node[map utm value,anchor=west,align=left] at (%spt,%spt) {%s};\n', num(0.62 * w + 6), num(Y((a + b) / 2)),
    'Zone ' .. u.zone .. (u.band or '') .. '\\\\ $E=' .. I.numtext(u.e, 0) .. '\\,\\text{m}$\\\\ $N=' .. I.numtext(u.n, 0) .. '\\,\\text{m}$\\\\ ' .. GD.mgrs(u)))
end
end
