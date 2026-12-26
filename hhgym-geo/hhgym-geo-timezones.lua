-- hhgym-geo-timezones.lua -- Bibliothek timezones von hhgym-geo: Ortszeiten, Weltuhr,
-- Zeitbaender, Sommerzeit, Datumsgrenze, Abweichung von der Sonnenzeit
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Wird von hhgym-geo.lua bei Bedarf geladen: return function(G, I, OPS).
-- Regeln der Zonen: hhgym-base-timezone.lua (IANA 2026f); Zone der Staedte:
-- hhgym-geo-data-iana.lua; Flaechen: hhgym-geo-data-timezones.lua.
return function(G, I, OPS)
local TZ = require('hhgym-base-timezone')
local A = I.Astro
local floor, abs, max, min, sin, cos, rad = math.floor, math.abs, math.max, math.min, math.sin, math.cos, math.rad
local fmt = string.format
local num = I.num
local PT = I.PT

local function L(de, en) return I.S().lang == 'en' and en or de end
local DAYS = { de = { [0] = 'Sonntag', 'Montag', 'Dienstag', 'Mittwoch', 'Donnerstag', 'Freitag', 'Samstag' },
  en = { [0] = 'Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday' } }
local MON = { de = { 'Jan', 'Feb', 'Mär', 'Apr', 'Mai', 'Jun', 'Jul', 'Aug', 'Sep', 'Okt', 'Nov', 'Dez' },
  en = { 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec' } }
local function lang() return I.S().lang == 'en' and 'en' or 'de' end
local function weekday(jdl) return floor(jdl + 1.5 + 1e-9) % 7 end
local function dayname(jdl, short)
  local n = DAYS[lang()][weekday(jdl)]
  return short and n:sub(1, lang() == 'de' and 2 or 3) or n
end
local function datetext(jdl, noyear)
  local y, m, d = A.caldate(jdl + 1e-9)
  d = floor(d)
  if lang() == 'de' then return fmt('%d.\\,%d.', d, m) .. (noyear and '' or '\\,' .. y) end
  return d .. '~' .. MON.en[m] .. (noyear and '' or '~' .. y)
end
local function clocktext(h)                                -- h in Stunden, auch ueber 24
  local t = floor(h * 60 + 0.5) % 1440
  return fmt('%d:%02d', t // 60, t % 60)
end
local function duration(h)
  local t = floor(abs(h) * 60 + 0.5)
  return fmt('%d\\,h', t // 60) .. (t % 60 > 0 and fmt(' %d\\,min', t % 60) or '')
end
local function difftext(h)
  local a = abs(h)
  if a < 1e-6 then return '0\\,h' end
  local s = a % 1 < 1e-6 and fmt('%d', a) or fmt('%d:%02d', floor(a), floor(a % 1 * 60 + 0.5))
  return (h < 0 and '$-$' or '+') .. s .. '\\,h'
end
local function hours(s)
  if not s or s == '' then return nil end
  s = tostring(s)
  local h, m = s:match('^%s*(%d+):(%d+)')
  if h then return tonumber(h) + tonumber(m) / 60 end
  return tonumber(s)
end

---------------------------------------------------------------------------
-- Zone eines Ortes
---------------------------------------------------------------------------
local function inpoly(p, q)
  local inside = false
  for _, r in ipairs(p) do
    local j = #r
    for i = 1, #r do
      local xi, yi, xj, yj = r[i][1], r[i][2], r[j][1], r[j][2]
      if ((yi > q[2]) ~= (yj > q[2])) and (q[1] < (xj - xi) * (q[2] - yi) / (yj - yi) + xi) then inside = not inside end
      j = i
    end
  end
  return inside
end
local function areaoffset(q)
  local w = { I.wrap180(q[1]), q[2] }
  for _, z in ipairs(I.data('timezones').zones or {}) do
    for _, p in ipairs(I.polys_of(z.poly, 1000)) do if inpoly(p, w) then return z.zone end end
  end
  return floor(w[1] / 15 + 0.5)
end
local cityzone
local function zones()
  if not cityzone then
    cityzone = {}
    local d = I.data('iana')
    for i, c in ipairs(I.cities()) do cityzone[c] = (d.names or {})[(d.places or {})[i]] end
  end
  return cityzone
end
-- Punkt ohne Stadt: Regel der naechsten Stadt mit demselben Normalzeit-Abstand
local function zoneof(q)
  local cz = zones()
  if q.city and cz[q.city] then return TZ.zone(cz[q.city]) end
  local h = areaoffset(q)
  local best, bd = nil, 15
  for c, id in pairs(cz) do
    if abs(c[5] - q[2]) < bd then
      local d = I.gcdist(q, { c[4], c[5] })
      if d < bd and abs(TZ.zone(id).std - h) < 1e-6 then best, bd = id, d end
    end
  end
  return best and TZ.zone(best) or TZ.zone(tostring(h))
end
-- Ort oder Zone aus Text: { name, z, q }
local function place(s)
  s = I.trim(s)
  local label, spec = s:match('^([^=]+)=(.+)$')
  spec = spec and I.trim(spec) or s
  -- Zonen ("Europe/Berlin", "UTC+3") gehen vor
  if spec:find('/') or spec:upper():match('^UTC') or spec:upper():match('^GMT') then
    local z = TZ.zone(spec)
    if z then return { name = label and I.trim(label) or (spec:gsub('_', ' ')), z = z } end
  end
  local q = I.getpoint(s)
  if not q then return nil end
  return { name = q.name or (q.city and I.cityname(q.city)) or s, z = zoneof(q), q = q }
end
local function places(list)
  local r = {}
  for _, s in ipairs(I.splitplaces(list or '')) do r[#r + 1] = place(s) end
  return r
end
-- Zeitpunkt aus date, time und at (Bezugsort der Uhrzeit, Vorgabe Weltzeit) -> jd (UT), Bezug
local function moment(o)
  local ref = o.ref and place(o.ref) or { name = 'UTC', z = TZ.zone('UTC') }
  local j0 = A.parsejd(o.date or I.S().today, '', 0)
  return TZ.toUT(ref.z, j0 + (hours(o.time) or 12) / 24), ref
end
-- Ortszeit: Stunden 0..24, Tagesanfang (jd), Verschiebung gegen das Datum des Bezugs
local function localtime(z, jd)
  local off, dst, short = TZ.offset(z, jd)
  local jl = jd + off / 24 + 1e-9
  local d0 = floor(jl + 0.5) - 0.5
  return (jl - d0) * 24, d0, off, dst, short
end

---------------------------------------------------------------------------
-- Werte
---------------------------------------------------------------------------
OPS.localtime = function(o)
  local p = place(o.at)
  if not p then return end
  local jd, ref = moment(o)
  local h, d0, off, dst, short = localtime(p.z, jd)
  local _, r0, roff = localtime(ref.z, jd)
  local nm = o.name
  I.setvalue(nm, clocktext(h), fmt('%.4f', h))
  I.setvalue(nm .. '-date', datetext(d0), fmt('%.1f', d0))
  I.setvalue(nm .. '-day', dayname(d0), weekday(d0))
  I.setvalue(nm .. '-shift', d0 > r0 and L('+1 Tag', '+1 day') or (d0 < r0 and L('$-$1 Tag', '$-$1 day') or L('gleicher Tag', 'same day')),
    fmt('%d', d0 - r0))
  I.setvalue(nm .. '-offset', TZ.text(off), fmt('%.4f', off))
  I.setvalue(nm .. '-standard', TZ.text(p.z.std), fmt('%.4f', p.z.std))
  I.setvalue(nm .. '-difference', difftext(off - roff), fmt('%.4f', off - roff))
  I.setvalue(nm .. '-dst', dst and L('ja', 'yes') or L('nein', 'no'), dst and '1' or '0')
  I.setvalue(nm .. '-abbreviation', short:match('^[%+%-]?%d') and TZ.text(off) or short, '0')
  I.setvalue(nm .. '-zone', tostring(p.z.id or ''):gsub('_', '\\_'), '0')
  if p.q then
    -- mittlere und wahre Ortszeit
    local m = jd + p.q[1] / 360
    local sl = I.subsolar(jd)
    local w = 12 + I.wrap180(p.q[1] - sl) / 15
    local mh = (m + 0.5) % 1 * 24
    I.setvalue(nm .. '-mean', clocktext(mh), fmt('%.4f', mh))
    I.setvalue(nm .. '-solar', clocktext(w), fmt('%.4f', w))
    I.setvalue(nm .. '-noon', clocktext((h + 12 - w) % 24), fmt('%.4f', (h + 12 - w) % 24))
  end
end
-- Naechste Umstellungen eines Jahres: <name>-start, <name>-end
OPS.summertime = function(o)
  local p = place(o.at)
  if not p then return end
  local y = tonumber(o.year) or tonumber(tostring(I.S().today):match('^%d+'))
  local c = TZ.changes(p.z, y)
  for i = 1, 2 do
    local q = c[i]
    local on = q and q[3] > q[2]
    local key = q and (on and '-start' or '-end') or (i == 1 and '-start' or '-end')
    I.setvalue(o.name .. key, q and datetext(q[1] + q[2] / 24) or '--', q and fmt('%.4f', q[1]) or '0')
    I.setvalue(o.name .. key .. '-clock', q and (clocktext(((q[1] + q[2] / 24 + 0.5) % 1) * 24) .. '\\,→\\,' ..
      clocktext(((q[1] + q[3] / 24 + 0.5) % 1) * 24)):gsub('→', '$\\to$') or '--', '0')
  end
end
-- Tabellenzeilen: Ort, Zone, Datum, Uhrzeit, Unterschied
OPS.timetable = function(o)
  local jd, ref = moment(o)
  local _, _, roff = localtime(ref.z, jd)
  local rows = {}
  local blank = I.bool(o.blank)
  local function gap(t)
    if not blank then return t end
    return I.S().solutions and '\\mapQuizSolution{' .. t .. '}' or '\\rule{3.2em}{0.4pt}'
  end
  for _, p in ipairs(places(o.list)) do
    local h, d0, off, dst = localtime(p.z, jd)
    rows[#rows + 1] = p.name .. ' & ' .. TZ.text(off) .. (dst and '\\,*' or '') .. ' & ' .. difftext(off - roff) .. ' & ' ..
      gap(clocktext(h)) .. ' & ' .. gap(dayname(d0, true) .. ', ' .. datetext(d0, true))
  end
  I.setvalue(o.name, table.concat(rows, '\\\\ '), #rows)
end

---------------------------------------------------------------------------
-- Uhren
---------------------------------------------------------------------------
-- Zifferblatt an (x, y) in pt, Radius r; nohands: ohne Zeiger
local function face(x, y, r, h, night, hands, sty)
  local st = night and 'map clock night' or 'map clock day'
  I.emit(fmt('\\path[map clock,%s%s] (%s,%s) circle[radius=%spt];\n', st, sty or '', num(x) .. 'pt', num(y) .. 'pt', num(r)))
  for k = 0, 11 do
    local a = rad(90 - 30 * k)
    local r1 = r * (k % 3 == 0 and 0.74 or 0.84)
    I.emit(fmt('\\draw[map clock tick,%s tick] (%spt,%spt) -- (%spt,%spt);\n', st, num(x + r1 * cos(a)), num(y + r1 * sin(a)),
      num(x + 0.93 * r * cos(a)), num(y + 0.93 * r * sin(a))))
  end
  if hands then
    local extra = hands == 'solution' and ',map clock solution' or ''
    local function hand(style, ang, len)
      local a = rad(90 - ang)
      I.emit(fmt('\\draw[%s,%s tick%s] (%spt,%spt) -- (%spt,%spt);\n', style, st, extra, num(x), num(y), num(x + len * r * cos(a)), num(y + len * r * sin(a))))
    end
    hand('map clock hour hand', 30 * (h % 12), 0.52)
    hand('map clock minute hand', 360 * (h % 1), 0.8)
  end
  I.emit(fmt('\\fill[%s dot] (%spt,%spt) circle[radius=%spt];\n', st, num(x), num(y), num(0.06 * r)))
end
local function isnight(p, jd, h)
  if p.q then
    local lo, la = I.subsolar(jd)
    return I.gcdist(p.q, { lo, la }) > 90.83
  end
  return h < 6 or h >= 18
end
local function length(s, def)
  if not s then return def end
  local v = require('hhgym-base-place').length(s)
  return v and v * PT or def
end
local function blankmode(o)
  if not I.bool(o.blank) then return true, function(t) return t end end
  if I.S().solutions then
    return 'solution', function(t) return '\\mapQuizSolution{' .. t .. '}' end
  end
  return nil, function() return '\\rule{2.4em}{0.4pt}' end
end
OPS.worldclock = function(o)
  local jd, ref = moment(o)
  local _, r0 = localtime(ref.z, jd)
  local ps = places(o.list)
  local cols = tonumber(o.columns) or max(1, min(#ps, 6))
  local r = length(o.radius, 0.8 * PT)
  local dx, dy = length(o.colsep, max(2.9 * r, 2.4 * PT)), length(o.rowsep, 2 * r + 1.6 * PT)
  local hands, show = blankmode(o)
  for i, p in ipairs(ps) do
    local x, y = (i - 1) % cols * dx, -((i - 1) // cols) * dy
    local h, d0, off, dst = localtime(p.z, jd)
    face(x, y, r, h, isnight(p, jd, h), hands)
    local yy = y - r - 3
    I.emit(fmt('\\node[map clock name,anchor=north] at (%spt,%spt) {%s};\n', num(x), num(yy), p.name))
    if o.digital ~= 'false' then
      I.emit(fmt('\\node[map clock time,anchor=north] at (%spt,%spt) {%s};\n', num(x), num(yy - 10), show(clocktext(h))))
      local t = dayname(d0, true) .. ', ' .. datetext(d0, true)
      if o.offsets ~= 'false' then t = TZ.text(off) .. (dst and '\\,*' or '') .. '\\\\ ' .. show(t) else t = show(t) end
      I.emit(fmt('\\node[map clock date,anchor=north] at (%spt,%spt) {%s};\n', num(x), num(yy - 20.5), t))
    end
  end
end
OPS.clocks = function(o)
  local jd = moment(o)
  local r = length(o.radius, 0.28 * PT)
  local hands, show = blankmode(o)
  for _, p in ipairs(places(o.list)) do
    if p.q then
      local x, y, vis = I.projpoint(p.q[1], p.q[2])
      if vis and I.inframe(x, y) then
        local h, d0 = localtime(p.z, jd)
        if o.point ~= 'false' then I.emit(fmt('\\fill[map clock point] (%spt,%spt) circle[radius=1.1pt];\n', num(x), num(y))) end
        if o.digital == 'only' then
          I.node(x, y, o.lstyle, (o.names ~= 'false' and p.name .. '\\\\ ' or '') .. show(clocktext(h)), 'map clock label, anchor=north')
        else
          local cy = y + r + 3
          I.emit(fmt('\\draw[map clock leader] (%spt,%spt) -- (%spt,%spt);\n', num(x), num(y), num(x), num(y + 3)))
          face(x, cy, r, h, isnight(p, jd, h), hands)
          local t = o.names ~= 'false' and p.name or ''
          if o.digital ~= 'false' then t = t .. (t ~= '' and '\\\\ ' or '') .. show(clocktext(h)) end
          if t ~= '' then I.node(x, y, o.lstyle, t, 'map clock label, anchor=north') end
        end
      end
    end
  end
end

---------------------------------------------------------------------------
-- Karten
---------------------------------------------------------------------------
-- Uhrzeit je Stundenzone am Rand (Normalzeit)
OPS.zonetimes = function(o)
  local S = I.S()
  local jd = moment(o)
  local la = tonumber(o.labelat) or ((S.latmax or 90) > 80 and 75 or S.latmax - 3)
  local _, r0 = localtime(TZ.zone('UTC'), jd)
  for h = -11, 12 do
    local x, y, vis = I.projpoint(h * 15, la)
    if vis and I.inframe(x, y) then
      local jl = jd + h / 24 + 1e-9
      local d0 = floor(jl + 0.5) - 0.5
      local t = clocktext((jl - d0) * 24)
      if I.bool(o.short) then t = t:gsub(':00$', '') end
      local s = d0 > r0 and '+1' or (d0 < r0 and '$-$1' or '')
      I.node(x, y, o.lstyle, t .. (s ~= '' and '\\rlap{\\textsuperscript{' .. s .. '}}' or ''))
    end
  end
end
OPS.dateline = function(o)
  local d = I.data('timezones')
  I.lines(I.lines_of(d.dateline or {}, 1000), o.style)
  if o.labels then
    local S = I.S()
    local jd = moment(o)
    for _, q in ipairs({ { 160, 11.99 }, { -158, -11.99 } }) do
      local x, y, vis = I.projpoint(q[1], tonumber(o.labelat) or 25)
      if vis and I.inframe(x, y) then
        local jl = floor(jd + q[2] / 24 + 0.5) - 0.5
        I.node(x, y, o.lstyle, dayname(jl) .. '\\\\ ' .. datetext(jl, true), 'align=center')
      end
    end
  end
end
-- Zonenflaechen: Kalendertag zum Zeitpunkt
OPS.datezones = function(o)
  local jd = moment(o)
  local cols = I.list(o.colors or '')
  local def = { 'map-date-1', 'map-date-2', 'map-date-3' }
  local seen, days = {}, {}
  local z = I.data('timezones').zones or {}
  local function day(h) return floor(jd + h / 24 + 1e-9 + 0.5) - 0.5 end
  for _, q in ipairs(z) do local d = day(q.zone) if not seen[d] then seen[d] = true days[#days + 1] = d end end
  table.sort(days)
  local entries = {}
  for i, d in ipairs(days) do
    seen[d] = cols[i] or def[i]
    entries[i] = { kind = 'box', style = 'fill=' .. seen[d], text = dayname(d) .. ', ' .. datetext(d) }
  end
  for _, q in ipairs(z) do I.polygons(I.polys_of(q.poly, 1000), o.style, 'fill=' .. seen[day(q.zone)]) end
  I.S().legend = { title = o.title or L('Datum', 'Date'), entries = entries }
end
-- Nautische Zonen: Streifen von 15 Grad, Buchstaben
local LET = 'ABCDEFGHIKLM'
local LETW = 'NOPQRSTUVWXY'
OPS.nauticalzones = function(o)
  local S = I.S()
  local cols = I.list(o.colors or '')
  local la = tonumber(o.labelat) or ((S.latmax or 90) > 80 and 72 or S.latmax - 4)
  local a, b = max(-90, S.latmin or -90), min(90, S.latmax or 90)
  for h = -12, 12 do
    local w, e = h * 15 - 7.5, h * 15 + 7.5
    if h == -12 then w = -180 elseif h == 12 then e = 180 end
    local ring = {}
    local st = 2.5
    for y = a, b, st do ring[#ring + 1] = { e, y } end
    ring[#ring + 1] = { e, b }
    ring[#ring + 1] = { w, b }
    for y = b, a, -st do ring[#ring + 1] = { w, y } end
    ring[#ring + 1] = { w, a }
    I.polygons({ { ring } }, o.style, 'fill=' .. (h % 2 == 0 and (cols[1] or 'map-tz-1') or (cols[2] or 'map-tz-2')))
    if I.bool(o.marks) then I.lines({ I.meridianline(h * 15) }, o.outline or o.style) end
    if o.labels then
      local x, y, vis = I.projpoint(abs(h) == 12 and h * 14.75 or h * 15, la)
      if vis and I.inframe(x, y) then
        local letter = h == 0 and 'Z' or (h > 0 and LET:sub(h, h) or LETW:sub(-h, -h))
        local t = (h > 0 and '+' or (h < 0 and '$-$' or '')) .. abs(h)
        if o.labels == 'letters' then t = letter elseif o.labels == 'both' then t = letter .. '\\\\ ' .. t end
        I.node(x, y, o.lstyle, t, 'align=center')
      end
    end
  end
end
-- Abweichung der Zonenzeit (Normalzeit) von der mittleren Sonnenzeit in Stunden
OPS.zonedeviation = function(o)
  local br = o.breaks and I.numlist(o.breaks) or { -2, -1.5, -1, -0.5, 0.5, 1, 1.5, 2 }
  local cols = I.list(o.colors or '')
  local pal = { '{rgb,255:red,33;green,102;blue,172}', '{rgb,255:red,83;green,146;blue,196}', '{rgb,255:red,146;green,191;blue,220}',
    '{rgb,255:red,204;green,224;blue,238}', '{rgb,255:red,247;green,247;blue,240}', '{rgb,255:red,253;green,219;blue,199}',
    '{rgb,255:red,244;green,165;blue,130}', '{rgb,255:red,214;green,96;blue,77}', '{rgb,255:red,178;green,24;blue,43}' }
  local n = #br + 1
  local function col(i)
    if cols[i] then return cols[i] end
    return pal[n == 9 and i or max(1, min(9, floor((i - 1) / max(1, n - 1) * 8 + 1.5)))]
  end
  for _, z in ipairs(I.data('timezones').zones or {}) do
    for _, p in ipairs(I.polys_of(z.poly, 1000)) do
      local x0, x1 = 1e9, -1e9
      for _, q in ipairs(p[1]) do x0, x1 = min(x0, q[1]), max(x1, q[1]) end
      for k = -1, 1 do
        for i = 1, n do
          -- Abweichung d = Zone - lon/15 zwischen br[i-1] und br[i]
          local lo = i == n and -1e4 or 15 * (z.zone - br[i])
          local hi = i == 1 and 1e4 or 15 * (z.zone - br[i - 1])
          lo, hi = lo + 360 * k, hi + 360 * k
          -- nur die naechstliegende Wiederholung
          lo, hi = max(lo, 15 * z.zone - 180 + 360 * k), min(hi, 15 * z.zone + 180 + 360 * k)
          if hi > x0 and lo < x1 and lo < hi then
            local rs = {}
            for _, r in ipairs(p) do
              local q = I.shclip(I.shclip(r, 1, lo, 1), 1, hi, -1)
              if #q >= 3 then rs[#rs + 1] = q end
            end
            if #rs > 0 then I.polygons({ rs }, o.style, 'fill=' .. col(i)) end
          end
        end
      end
    end
  end
  local e = {}
  local function f(v) return (v > 0 and '+' or (v < 0 and '$-$' or '')) .. I.numtext(abs(v), v % 1 == 0 and 0 or 1) end
  for i = n, 1, -1 do
    local t
    if i == 1 then t = L('unter ', 'below ') .. f(br[1]) elseif i == n then t = L('über ', 'above ') .. f(br[n - 1])
    else t = f(br[i - 1]) .. L(' bis ', ' to ') .. f(br[i]) end
    e[#e + 1] = { kind = 'box', style = 'fill=' .. col(i), text = t .. '\\,h' }
  end
  I.S().legend = { title = o.title or L('Uhr minus Sonne', 'clock minus Sun'), entries = e }
end
-- Laender mit Sommerzeit (nach der Mehrheit der Staedte, gewichtet mit den Einwohnern)
OPS.summertimemap = function(o)
  local S = I.S()
  local cols = I.list(o.colors or '')
  local c1, c2, c3 = cols[1] or 'map-dst-north', cols[2] or 'map-dst-south', cols[3] or 'map-dst-none'
  local w = {}
  local cz = zones()
  for c, id in pairs(cz) do
    local z = TZ.zone(id)
    local k = z.dst and (z.from.m < z.to.m and 1 or 2) or 3
    w[c[3]] = w[c[3]] or { 0, 0, 0 }
    w[c[3]][k] = w[c[3]][k] + c[7] + 1
  end
  local d = I.data(S.res)
  for _, c in ipairs(d.countries or {}) do
    local v = w[c.iso]
    local k = 3
    if v then if v[1] > v[2] and v[1] > v[3] then k = 1 elseif v[2] > v[1] and v[2] > v[3] then k = 2 end end
    I.polygons(I.polys_of(c.poly, d.scale), o.style, 'fill=' .. ({ c1, c2, c3 })[k])
  end
  S.legend = { title = o.title or L('Sommerzeit', 'Daylight saving time'), entries = {
    { kind = 'box', style = 'fill=' .. c1, text = L('im Nordsommer', 'in northern summer') },
    { kind = 'box', style = 'fill=' .. c2, text = L('im Südsommer', 'in southern summer') },
    { kind = 'box', style = 'fill=' .. c3, text = L('keine', 'none') } } }
end

---------------------------------------------------------------------------
-- Zeitbaender: je Ort eine Zeile mit 24 Stunden, ausgerichtet am ersten Ort
---------------------------------------------------------------------------
local function interval(s, a, b)
  local x, y = tostring(s or ''):match('^%s*([%d:%.]+)%s*%-+%s*([%d:%.]+)%s*$')
  if not x then return a, b end
  return hours(x), hours(y)
end
OPS.timebands = function(o)
  local ps = places(o.list)
  if #ps == 0 then return end
  local w = length(o.width, 11 * PT)
  local rh = length(o.rowheight, 0.55 * PT)
  local gap = length(o.rowsep, 0.12 * PT)
  local w0, w1 = interval(o.work, 8, 17)
  local n0, n1 = interval(o.nighttime, 22, 6)
  local ref = ps[1]
  local j0 = A.parsejd(o.date or I.S().today, '', 0)
  local ju = TZ.toUT(ref.z, j0)
  local cw = w / 24
  local _, show = blankmode(o)
  local common = {}
  for i = 1, 96 do common[i] = true end
  for i, p in ipairs(ps) do
    local y = -(i - 1) * (rh + gap)
    local off = TZ.offset(p.z, ju + 0.5)
    local roff = TZ.offset(ref.z, ju + 0.5)
    local d = off - roff
    I.emit(fmt('\\node[map band name,anchor=east] at (-4pt,%spt) {%s};\n', num(y - rh / 2), p.name))
    if o.offsets ~= 'false' then
      I.emit(fmt('\\node[map band offset,anchor=west] at (%spt,%spt) {%s};\n', num(w + 4), num(y - rh / 2), i == 1 and TZ.text(off) or difftext(d)))
    end
    -- Zellen: volle Ortsstunden
    local h = floor(d)
    while h < d + 24 - 1e-9 do
      local x0, x1 = max(0, (h - d)) * cw, min(24, h - d + 1) * cw
      if x1 > x0 + 0.01 then
        local hh = h % 24
        local st = 'map band awake'
        if hh >= w0 and hh < w1 then st = 'map band work'
        elseif (n0 > n1 and (hh >= n0 or hh < n1)) or (n0 <= n1 and hh >= n0 and hh < n1) then st = 'map band night' end
        I.emit(fmt('\\path[map band cell,%s] (%spt,%spt) rectangle (%spt,%spt);\n', st, num(x0), num(y), num(x1), num(y - rh)))
        if x1 - x0 > 0.6 * cw then
          local t = fmt('%d', hh)
          I.emit(fmt('\\node[map band number,%s number] at (%spt,%spt) {%s};\n', st, num((x0 + x1) / 2), num(y - rh / 2), (i == 1 or not I.bool(o.blank)) and t or show(t):gsub('2%.4em', '0.7em')))
        end
      end
      h = h + 1
    end
    for k = 1, 96 do
      local t = ((k - 0.5) / 4 + d) % 24
      if not (t >= w0 and t < w1) then common[k] = false end
    end
    -- Tageswechsel
    local m = (-d) % 24
    if m > 1e-6 and m < 24 then
      I.emit(fmt('\\draw[map band midnight] (%spt,%spt) -- (%spt,%spt);\n', num(m * cw), num(y + gap / 2), num(m * cw), num(y - rh - gap / 2)))
    end
  end
  local yb = -(#ps) * (rh + gap) + gap
  if o.common ~= 'false' then
    local k = 1
    while k <= 96 do
      if common[k] then
        local e = k
        while e < 96 and common[e + 1] do e = e + 1 end
        I.emit(fmt('\\draw[map band common] (%spt,%spt) rectangle (%spt,%spt);\n', num((k - 1) / 4 * cw), num(2), num(e / 4 * cw), num(yb - 2)))
        k = e + 1
      else k = k + 1 end
    end
  end
  if o.mark then
    local x = hours(o.mark) * cw
    I.emit(fmt('\\draw[map band mark] (%spt,%spt) -- (%spt,%spt);\n', num(x), num(5), num(x), num(yb - 5)))
  end
end

---------------------------------------------------------------------------
-- Sommerzeit ueber das Jahr: ein Balken je Ort
---------------------------------------------------------------------------
OPS.summerbars = function(o)
  local y0 = tonumber(o.year) or tonumber(tostring(I.S().today):match('^%d+'))
  local ps = places(o.list)
  local w, rh, gap = length(o.width, 10 * PT), length(o.rowheight, 0.42 * PT), length(o.rowsep, 0.16 * PT)
  local a, b = A.jd(y0, 1, 1), A.jd(y0 + 1, 1, 1)
  local function X(j) return (j - a) / (b - a) * w end
  local yb = -(#ps) * (rh + gap)
  for m = 1, 12 do
    local x0, x1 = X(A.jd(y0, m, 1)), m < 12 and X(A.jd(y0, m + 1, 1)) or w
    I.emit(fmt('\\draw[map summer grid] (%spt,2pt) -- (%spt,%spt);\n', num(x0), num(x0), num(yb)))
    I.emit(fmt('\\node[map summer month,anchor=south] at (%spt,2pt) {%s};\n', num((x0 + x1) / 2), MON[lang()][m]))
  end
  I.emit(fmt('\\draw[map summer grid] (%spt,2pt) -- (%spt,%spt);\n', num(w), num(w), num(yb)))
  for i, p in ipairs(ps) do
    local y = -(i - 1) * (rh + gap) - gap / 2
    I.emit(fmt('\\node[map band name,anchor=east] at (-4pt,%spt) {%s};\n', num(y - rh / 2), p.name))
    I.emit(fmt('\\path[map summer winter] (0,%spt) rectangle (%spt,%spt);\n', num(y), num(w), num(y - rh)))
    local c = TZ.changes(p.z, y0)
    local seg = {}
    if #c == 2 then
      if c[1][3] > c[1][2] then seg = { { c[1][1], c[2][1] } } else seg = { { a, c[1][1] }, { c[2][1], b } } end
    end
    for _, s in ipairs(seg) do
      I.emit(fmt('\\path[map summer bar] (%spt,%spt) rectangle (%spt,%spt);\n', num(X(s[1])), num(y), num(X(s[2])), num(y - rh)))
    end
    if o.dates ~= 'false' then
      for _, q in ipairs(c) do
        local x = X(q[1])
        local left = q[3] < q[2]                       -- Ende der Sommerzeit: Datum innen links
        I.emit(fmt('\\node[map summer date,anchor=%s] at (%spt,%spt) {%s};\n', left and 'east' or 'west', num(x), num(y - rh / 2),
          datetext(q[1] + q[2] / 24, true)))
      end
    end
    I.emit(fmt('\\node[map band offset,anchor=west] at (%spt,%spt) {%s};\n', num(w + 4), num(y - rh / 2),
      TZ.text(p.z.std) .. (p.z.dst and '\\,/\\,' .. TZ.text(p.z.dst):gsub('UTC', '') or '')))
  end
end

---------------------------------------------------------------------------
-- Flug: zwei Zeitachsen (Ortszeit am Start und am Ziel) und die Fluglinie
---------------------------------------------------------------------------
OPS.flight = function(o)
  local p, q = place(o.a), place(o.b)
  if not (p and q) then return end
  local j0 = A.parsejd(o.date or I.S().today, '', 0)
  local dep = TZ.toUT(p.z, j0 + (hours(o.time) or 12) / 24)
  local dur = hours(o.duration)
  local km = p.q and q.q and rad(I.gcdist(p.q, q.q)) * I.EARTH
  if not dur then dur = floor(((km or 0) / 850 + 0.5) * 12 + 0.5) / 12 end
  local arr = dep + dur / 24
  local h1, d1, o1 = localtime(p.z, dep)
  local h2, d2, o2 = localtime(q.z, arr)
  local d0 = floor(dep + o1 / 24 + 0.5) - 0.5
  local nm = o.name or 'flight'
  I.setvalue(nm .. '-arrival', clocktext(h2), fmt('%.4f', h2))
  I.setvalue(nm .. '-arrival-date', datetext(d2), fmt('%.1f', d2))
  I.setvalue(nm .. '-duration', duration(dur), fmt('%.4f', dur))
  I.setvalue(nm .. '-difference', difftext(o2 - o1), fmt('%.4f', o2 - o1))
  if km then I.setvalue(nm .. '-distance', I.numtext(km, 0) .. '\\,km', fmt('%.3f', km)) end
  if o.nodraw then return end
  local w, dist = length(o.width, 11 * PT), length(o.height, 1.9 * PT)
  local t0, t1 = floor(h1 - 1.5), math.ceil(h1 + dur + 1.5)
  local cw = w / (t1 - t0)
  local st = 1
  for _, k in ipairs({ 1, 2, 3, 4, 6 }) do st = k if cw * k > 0.75 * PT then break end end
  local hands, show = blankmode(o)
  local function axis(y, diff, z, name, above)
    I.emit(fmt('\\draw[map flight axis] (0,%spt) -- (%spt,%spt);\n', num(y), num(w), num(y)))
    I.emit(fmt('\\node[map band name,anchor=east] at (-4pt,%spt) {%s};\n', num(y), name))
    for k = math.ceil(t0 + diff), floor(t1 + diff) do
      local x = (k - diff - t0) * cw
      if x >= -0.01 and x <= w + 0.01 then
        local big = k % st == 0
        I.emit(fmt('\\draw[map flight axis] (%spt,%spt) -- +(0,%spt);\n', num(x), num(y), num((above and 1 or -1) * (big and 4 or 2.5))))
        if big then
          I.emit(fmt('\\node[map flight hour,anchor=%s] at (%spt,%spt) {%d};\n', above and 'south' or 'north', num(x), num(y + (above and 4 or -4)), k % 24))
        end
        if k % 24 == 0 then
          I.emit(fmt('\\draw[map band midnight] (%spt,%spt) -- +(0,%spt);\n', num(x), num(y - 5), num(10)))
          I.emit(fmt('\\node[map flight date,anchor=%s west] at (%spt,%spt) {%s};\n', above and 'south' or 'north', num(x), num(y + (above and 14 or -14)),
            datetext(d0 + k / 24 + 0.01, true)))
        end
      end
    end
  end
  axis(0, 0, p.z, p.name, true)
  axis(-dist, o2 - o1, q.z, q.name, false)
  local x1, x2 = (h1 - t0) * cw, (h1 + dur - t0) * cw
  I.emit(fmt('\\draw[map flight line] (%spt,0) -- node[map flight label,sloped,above] {%s} (%spt,%spt);\n', num(x1), show(duration(dur)), num(x2), num(-dist)))
  I.emit(fmt('\\fill[map flight point] (%spt,0) circle[radius=1.6pt] (%spt,%spt) circle[radius=1.6pt];\n', num(x1), num(x2), num(-dist)))
  I.emit(fmt('\\node[map flight time,anchor=north east] at (%spt,-2pt) {%s};\n', num(x1), clocktext(h1)))
  I.emit(fmt('\\node[map flight time,anchor=south west] at (%spt,%spt) {%s};\n', num(x2), num(-dist + 2), show(clocktext(h2))))
end
end
