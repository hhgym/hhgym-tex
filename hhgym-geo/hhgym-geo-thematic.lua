-- hhgym-geo-thematic.lua -- Themenkarten fuer hhgym-geo: Flaechenfaerbung
-- (Choroplethen), Legenden, Kreis- und Balkendiagramme, Mengensymbole.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Wird von hhgym-geo.lua geladen: return function(G, I, OPS).

return function(G, I, OPS)
local sqrt, abs, floor, log, exp, max, min = math.sqrt, math.abs, math.floor, math.log,
  math.exp, math.max, math.min
local fmt = string.format

---------------------------------------------------------------------------
-- Farbverlaeufe
---------------------------------------------------------------------------
local RAMPS = {
  blues = {{0.94, 0.95, 1}, {0.62, 0.79, 0.88}, {0.26, 0.57, 0.78}, {0.03, 0.27, 0.58}},
  greens = {{0.97, 0.99, 0.96}, {0.63, 0.85, 0.61}, {0.25, 0.67, 0.36}, {0, 0.35, 0.16}},
  reds = {{1, 0.96, 0.94}, {0.99, 0.68, 0.57}, {0.94, 0.23, 0.17}, {0.6, 0, 0.05}},
  oranges = {{1, 0.96, 0.92}, {0.99, 0.75, 0.52}, {0.95, 0.41, 0.07}, {0.5, 0.15, 0.02}},
  purples = {{0.99, 0.98, 0.99}, {0.74, 0.74, 0.86}, {0.5, 0.45, 0.7}, {0.25, 0, 0.49}},
  greys = {{0.97, 0.97, 0.97}, {0.74, 0.74, 0.74}, {0.45, 0.45, 0.45}, {0.15, 0.15, 0.15}},
  ylorrd = {{1, 1, 0.8}, {0.99, 0.8, 0.36}, {0.99, 0.45, 0.2}, {0.74, 0, 0.15}},
  ylgnbu = {{1, 1, 0.85}, {0.5, 0.8, 0.73}, {0.11, 0.57, 0.75}, {0.03, 0.11, 0.35}},
  viridis = {{0.27, 0, 0.33}, {0.23, 0.32, 0.55}, {0.13, 0.57, 0.55}, {0.37, 0.79, 0.38}, {0.99, 0.91, 0.14}},
  rdbu = {{0.7, 0.09, 0.17}, {0.96, 0.65, 0.51}, {0.97, 0.97, 0.97}, {0.57, 0.77, 0.87}, {0.13, 0.4, 0.67}},
  brbg = {{0.55, 0.32, 0.04}, {0.87, 0.76, 0.49}, {0.96, 0.96, 0.96}, {0.5, 0.8, 0.76}, {0, 0.4, 0.37}},
  rdylgn = {{0.84, 0.19, 0.15}, {0.99, 0.68, 0.38}, {1, 1, 0.75}, {0.65, 0.85, 0.42}, {0.1, 0.6, 0.31}},
  hhgym = {{0.92, 0.96, 0.98}, {0.55, 0.77, 0.86}, {0.08, 0.47, 0.63}, {0.02, 0.2, 0.3}},
}
-- qualitative Farben (Okabe-Ito)
local QUAL = {{0.9, 0.62, 0}, {0.34, 0.71, 0.91}, {0, 0.62, 0.45}, {0.94, 0.89, 0.26},
  {0, 0.45, 0.7}, {0.84, 0.37, 0}, {0.8, 0.47, 0.65}, {0.6, 0.6, 0.6}}
G.RAMPS, G.QUAL = RAMPS, QUAL
local function ramp(name, n)
  local R = RAMPS[name] or RAMPS.blues
  local out = {}
  for i = 1, n do
    local t = (n == 1) and 1 or (i - 1) / (n - 1)
    if n > 1 and not (name == 'rdbu' or name == 'brbg' or name == 'rdylgn' or name == 'viridis') then
      t = 0.08 + 0.92 * t
    end
    local s = t * (#R - 1)
    local k = min(floor(s), #R - 2)
    local u = s - k
    local a, b = R[k + 1], R[k + 2]
    out[i] = {a[1] + u * (b[1] - a[1]), a[2] + u * (b[2] - a[2]), a[3] + u * (b[3] - a[3])}
  end
  return out
end
-- Liste von Fuellangaben fuer n Klassen
local function colors(o, n, qual)
  local res = {}
  if o.colors then
    for _, c in ipairs(I.list(o.colors)) do res[#res + 1] = 'fill=' .. c end
    while #res < n do res[#res + 1] = res[#res] or 'fill=gray' end
    return res
  end
  if qual or o.palette == 'qualitative' then
    for i = 1, n do res[i] = 'fill=' .. I.rgb(QUAL[(i - 1) % #QUAL + 1]) end
    return res
  end
  for i, c in ipairs(ramp(o.palette or 'hhgym', n)) do res[i] = 'fill=' .. I.rgb(c) end
  if I.bool(o.reverse) then
    local r2 = {}
    for i = #res, 1, -1 do r2[#r2 + 1] = res[i] end
    res = r2
  end
  return res
end
G.colors = colors

---------------------------------------------------------------------------
-- Daten
---------------------------------------------------------------------------
local INCOME = {de = {'hohes Einkommen (OECD)', 'hohes Einkommen', 'oberes mittleres Einkommen',
  'unteres mittleres Einkommen', 'niedriges Einkommen'},
  en = {'high income (OECD)', 'high income (non-OECD)', 'upper middle income',
  'lower middle income', 'low income'}}
local ECONOMY = {de = {'Industrieland (G7)', 'Industrieland', 'Schwellenland (BRIC)',
  'Schwellenland (MIKT)', 'Schwellenland (G20)', 'Entwicklungsland', 'am wenigsten entwickelt'},
  en = {'developed (G7)', 'developed', 'emerging (BRIC)', 'emerging (MIKT)', 'emerging (G20)',
  'developing', 'least developed'}}
local function stats() return I.data('stats') end
local function statkey(c)
  local st = stats()
  return st[c.iso] or (c.iso2 and nil) or nil
end
-- Wert eines Landes fuer ein Stichwort
local KEYS = {
  population = function(s) return s.pop end,
  density = function(s) return (s.area > 0) and s.pop / s.area or nil end,
  gdp = function(s) return s.gdp end,
  ['gdp per capita'] = function(s) return (s.pop > 0) and s.gdp * 1e6 / s.pop or nil end,
  area = function(s) return s.area end,
  income = function(s) return s.income end,
  economy = function(s) return s.economy end,
}
KEYS.pop = KEYS.population
KEYS.gdppc = KEYS['gdp per capita']
local KEYNAME = {
  population = {de = 'Einwohner', en = 'Population'},
  density = {de = 'Einwohner je km$^2$', en = 'Inhabitants per km$^2$'},
  gdp = {de = 'BIP (Mio. US-\\$)', en = 'GDP (million US-\\$)'},
  ['gdp per capita'] = {de = 'BIP je Einwohner (US-\\$)', en = 'GDP per capita (US-\\$)'},
  area = {de = 'Fläche (km$^2$)', en = 'Area (km$^2$)'},
  income = {de = 'Einkommensgruppe', en = 'Income group'},
  economy = {de = 'Entwicklungsstand', en = 'Economy'}}
-- Daten "A=1, B=2" oder Datei
local function readpairs(o)
  local t, order = {}, {}
  local function add(k, v)
    k = I.trim(k)
    local x = tonumber((I.trim(v):gsub(',', '.')))
    if k ~= '' and x then
      if t[k] == nil then order[#order + 1] = k end
      t[k] = x
    end
  end
  if o.file then
    local path = o.file
    if kpse and kpse.find_file then path = kpse.find_file(o.file) or o.file end
    local f = io.open(path, 'r')
    if not f then I.warn('Datei ' .. o.file .. ' nicht gefunden') return t, order end
    for line in f:lines() do
      local a, b = line:match('^%s*"?([^,;"]+)"?%s*[,;]%s*"?([^,;"]+)')
      if a and tonumber((b:gsub(',', '.'))) then add(a, b) end
    end
    f:close()
  end
  if o.data and not KEYS[o.data] then
    for _, item in ipairs(I.list(o.data)) do
      local k, v = item:match('^(.-)%s*=%s*(.-)$')
      if k then add(k, v) end
    end
  end
  return t, order
end
local function matchcountry(c, k)
  local kl = I.lower(k)
  return kl == I.lower(c.iso) or kl == I.lower(c.iso2 or '') or kl == I.lower(c.en or '')
    or kl == I.lower(c.de or '')
end

---------------------------------------------------------------------------
-- Klasseneinteilung
---------------------------------------------------------------------------
local function quantiles(v, n)
  local s = {}
  for i, x in ipairs(v) do s[i] = x end
  table.sort(s)
  local b = {}
  for i = 1, n - 1 do
    local p = i / n * (#s - 1) + 1
    local k = floor(p)
    local u = p - k
    b[i] = s[k] + u * ((s[k + 1] or s[k]) - s[k])
  end
  return b
end
local function jenks(v, n)
  local s = {}
  for i, x in ipairs(v) do s[i] = x end
  table.sort(s)
  local m = #s
  if m <= n then return quantiles(v, n) end
  local L, V = {}, {}
  for i = 0, m do L[i], V[i] = {}, {} for j = 0, n do L[i][j], V[i][j] = 0, math.huge end end
  for j = 1, n do L[1][j], V[1][j] = 1, 0 end
  for l = 2, m do
    local s1, s2, w = 0, 0, 0
    for k = 1, l do
      local i3 = l - k + 1
      local val = s[i3]
      s2 = s2 + val * val s1 = s1 + val w = w + 1
      local var = s2 - s1 * s1 / w
      local i4 = i3 - 1
      if i4 ~= 0 then
        for j = 2, n do
          if V[l][j] >= var + V[i4][j - 1] then L[l][j] = i3 V[l][j] = var + V[i4][j - 1] end
        end
      end
    end
    L[l][1] = 1 V[l][1] = s2 - s1 * s1 / w
  end
  local b = {}
  local k = m
  for j = n, 2, -1 do
    local id = L[k][j] - 1
    b[j - 1] = (s[id] + s[id + 1]) / 2
    k = id
  end
  return b
end
local function nicebreaks(b)
  -- auf zwei geltende Ziffern runden
  for i, x in ipairs(b) do
    if x ~= 0 then
      local e = 10 ^ (floor(log(abs(x), 10)) - 1)
      b[i] = floor(x / e + 0.5) * e
    end
  end
  return b
end
local function classify(vals, o)
  if o.breaks then return I.numlist(o.breaks) end
  local n = tonumber(o.classes) or 5
  local method = o.method or 'quantile'
  local lo, hi = math.huge, -math.huge
  for _, x in ipairs(vals) do lo, hi = min(lo, x), max(hi, x) end
  local b = {}
  if method == 'equal' then
    for i = 1, n - 1 do b[i] = lo + (hi - lo) * i / n end
  elseif method == 'log' and lo > 0 then
    for i = 1, n - 1 do b[i] = exp(log(lo) + (log(hi) - log(lo)) * i / n) end
  elseif method == 'jenks' or method == 'natural' then
    b = jenks(vals, n)
  else
    b = quantiles(vals, n)
  end
  if not I.bool(o.exact) then b = nicebreaks(b) end
  return b
end
local function classof(x, b)
  local i = 1
  while i <= #b and x >= b[i] do i = i + 1 end
  return i
end
-- Zahl fuer die Legende
local function lnum(x, o)
  local f = tonumber(o.factor) or 1
  x = x / f
  local d = tonumber(o.digits)
  if not d then
    local a = abs(x)
    if a >= 100 or a == floor(a) then d = 0 elseif a >= 1 then d = 1 else d = 2 end
  end
  return I.numtext(x, d)
end
local function legendtexts(b, o)
  local t = {}
  local u = o.unit and ('\\,' .. o.unit) or ''
  for i = 1, #b + 1 do
    local lo, hi = b[i - 1], b[i]
    if not lo then t[i] = '$<$\\,' .. lnum(hi, o) .. u
    elseif not hi then t[i] = '$\\ge$\\,' .. lnum(lo, o) .. u
    else t[i] = lnum(lo, o) .. '\\,--\\,' .. lnum(hi, o) .. u end
  end
  return t
end

---------------------------------------------------------------------------
-- Flaechenfaerbung
---------------------------------------------------------------------------
OPS.choropleth = function(o)
  local S = I.S()
  local L = S.lang
  local key = o.data and KEYS[o.data] and o.data
  if o.data == 'pop' then key = 'population' elseif o.data == 'gdppc' then key = 'gdp per capita' end
  local pairs_, order = readpairs(o)
  local level = o.level or 'countries'
  local items = {}   -- {poly=..., value=...}
  local nodata = {}
  if level == 'states' then
    local list = {}
    for _, st in ipairs(I.data('states').states or {}) do list[#list + 1] = st end
    local cs = o.country and I.splitnames(o.country) or nil
    local need = cs == nil
    if cs then for _, c in ipairs(cs) do
      local found = false
      for _, st in ipairs(list) do if I.lower(st.iso) == I.lower(c) then found = true break end end
      if not found then need = true end
    end end
    if need then for _, st in ipairs(I.data('admin1').states or {}) do list[#list + 1] = st end end
    for _, st in ipairs(list) do
      local ok = true
      if cs then
        ok = false
        for _, c in ipairs(cs) do if I.lower(c) == I.lower(st.iso) then ok = true end end
      end
      if ok then
        local v
        for k, x in pairs(pairs_) do
          local kl = I.lower(k)
          if kl == I.lower(st.name) or kl == I.lower(st.code) or kl == I.lower(st.en or '')
            or kl == I.lower(st.iso .. '-' .. (st.code or '')) then v = x end
        end
        local it = {poly = I.polys_of(st.poly, 1000), value = v, lx = st.lx, ly = st.ly, name = st.name}
        if v then items[#items + 1] = it else nodata[#nodata + 1] = it end
      end
    end
  else
    local d = I.data(S.res)
    local st = stats()
    for _, c in ipairs(d.countries or {}) do
      local v
      if key then
        local s = st[c.iso]
        if s then v = KEYS[key](s) end
      else
        for k, x in pairs(pairs_) do if matchcountry(c, k) then v = x end end
      end
      local ok = true
      if o.only then
        ok = false
        for _, k in ipairs(I.splitnames(o.only)) do
          if matchcountry(c, k) or I.lower(k) == I.lower(c.cont or '') then ok = true end
        end
      end
      if ok then
        local it = {poly = I.polys_of(c.poly, d.scale), value = v, lx = c.lx, ly = c.ly,
          name = (L == 'de') and c.de or c.en}
        if v then items[#items + 1] = it else nodata[#nodata + 1] = it end
      end
    end
  end
  local categorical = (key == 'income' or key == 'economy') or I.bool(o.categories)
  local fills, texts, idx = {}, {}, {}
  if categorical then
    local names = (key == 'income') and INCOME[L] or (key == 'economy') and ECONOMY[L] or nil
    local cats = {}
    for _, it in ipairs(items) do cats[it.value] = true end
    local list = {}
    for c in pairs(cats) do list[#list + 1] = c end
    table.sort(list)
    local n = names and #names or #list
    local cols
    if key == 'income' and not o.palette and not o.colors then
      cols = colors({palette = 'rdylgn', reverse = 'true'}, 5)
    else
      cols = colors(o, n, not o.palette)
    end
    for i = 1, n do fills[i] = cols[i] texts[i] = names and names[i] or lnum(list[i], o) end
    for _, it in ipairs(items) do
      idx[it] = names and it.value or 0
      if not names then for i, c in ipairs(list) do if c == it.value then idx[it] = i end end end
    end
  else
    local vals = {}
    for _, it in ipairs(items) do vals[#vals + 1] = it.value end
    if #vals == 0 then I.warn('keine Daten fuer die Flaechenfaerbung') return end
    local b = classify(vals, o)
    fills = colors(o, #b + 1)
    texts = legendtexts(b, o)
    for _, it in ipairs(items) do idx[it] = classof(it.value, b) end
  end
  -- zeichnen, je Klasse ein Pfad
  local byc = {}
  for _, it in ipairs(items) do
    local k = idx[it]
    byc[k] = byc[k] or {}
    for _, p in ipairs(it.poly) do table.insert(byc[k], p) end
  end
  for k = 1, #fills do
    if byc[k] then I.polygons(byc[k], o.style, fills[k]) end
  end
  if #nodata > 0 and not I.bool(o.nomissing) then
    local all = {}
    for _, it in ipairs(nodata) do for _, p in ipairs(it.poly) do all[#all + 1] = p end end
    I.polygons(all, o.missing or o.style, 'map no data')
  end
  if o.outline then
    local all = {}
    for _, it in ipairs(items) do for _, p in ipairs(it.poly) do
      for _, r in ipairs(p) do all[#all + 1] = r end
    end end
    for _, it in ipairs(nodata) do for _, p in ipairs(it.poly) do
      for _, r in ipairs(p) do all[#all + 1] = r end
    end end
    I.lines(all, o.outline, true)
  end
  if o.labels then
    for _, it in ipairs(items) do
      local x, y, vis = I.projpoint(it.lx, it.ly)
      if vis and I.inframe(x, y) then
        local t = (o.labels == 'values') and lnum(it.value, o) or it.name
        I.node(x, y, o.lstyle, t)
      end
    end
  end
  local entries = {}
  for i = 1, #fills do entries[i] = {kind = 'box', style = fills[i], text = texts[i]} end
  if #nodata > 0 and not I.bool(o.nomissing) and not I.bool(o.nolegendmissing) then
    entries[#entries + 1] = {kind = 'box', style = 'map no data', text = (L == 'en') and 'no data' or 'keine Daten'}
  end
  local title = o.title or (key and KEYNAME[key] and KEYNAME[key][L]) or nil
  S.legend = {title = title, entries = entries}
end

---------------------------------------------------------------------------
-- Legende
---------------------------------------------------------------------------
local ANCH = {['south west'] = {1, 2, 'south west'}, ['south east'] = {3, 2, 'south east'},
  ['north west'] = {1, 4, 'north west'}, ['north east'] = {3, 4, 'north east'}}
OPS.legend = function(o)
  local S = I.S()
  local lg = S.legend or {entries = {}}
  local entries = {}
  if not I.bool(o.noauto) then for _, e in ipairs(lg.entries or {}) do entries[#entries + 1] = e end end
  if o.entries then
    for _, item in ipairs(I.list(o.entries)) do
      local st, t = item:match('^(.-)/(.*)$')
      if st then
        local kind = 'box'
        local k2, st2 = st:match('^(%a+):(.*)$')
        if k2 == 'line' or k2 == 'arrow' or k2 == 'dot' or k2 == 'box' then kind, st = k2, st2 end
        st = I.trim(st):gsub('^{(.*)}$', '%1')
        local style = st
        -- erstes Glied ohne '=' ist die Farbe
        local first, rest = st:match('^([^,]*)(.*)$')
        if not first:find('=') then
          local key = (kind == 'line' or kind == 'arrow') and 'draw=' or 'fill='
          style = key .. I.trim(first) .. rest
        end
        entries[#entries + 1] = {kind = kind, style = style, text = I.trim(t)}
      end
    end
  end
  if #entries == 0 then return end
  local title = o.title or lg.title
  local cols = tonumber(o.columns) or 1
  local rows = math.ceil(#entries / cols)
  local pos = o.position or 'south west'
  local A = ANCH[pos] or ANCH['south west']
  local F = S.frame
  local at
  if o.at and o.at ~= '' then at = o.at
  else at = fmt('(%spt,%spt)', I.num(F[A[1]] + ((A[1] == 1) and 4 or -4)), I.num(F[A[2]] + ((A[2] == 2) and 4 or -4))) end
  local colw = tonumber(o.colw) or 0
  I.emit('\\node[map legend, anchor=' .. A[3] .. (o.lstyle and (',' .. I.stylename(o.lstyle)) or '') ..
    '] at ' .. at .. ' {%\n')
  I.emit('\\begin{tabular}{@{}' .. string.rep('l@{\\,}l@{\\quad}', cols - 1) .. 'l@{\\,}l@{}}\n')
  if title and title ~= '' then
    I.emit('\\multicolumn{' .. (2 * cols) .. '}{@{}l@{}}{\\mapLegendTitle{' .. title .. '}}\\\\[1pt]\n')
  end
  for r = 1, rows do
    local cells = {}
    for c = 1, cols do
      local e = entries[(c - 1) * rows + r]
      if e then
        local sym
        if e.kind == 'line' then sym = '\\tikz[baseline=-0.6ex]\\draw[map legend line,' .. e.style .. '] (0,0) -- (1.6em,0);'
        elseif e.kind == 'arrow' then sym = '\\tikz[baseline=-0.6ex]\\draw[map legend line,->,' .. e.style .. '] (0,0) -- (1.6em,0);'
        elseif e.kind == 'dot' then sym = '\\tikz[baseline=-0.6ex]\\path[' .. e.style .. '] (0.5em,0) circle (2pt);'
        elseif e.kind == 'circle' then sym = '\\tikz[baseline=-0.6ex]\\path[' .. e.style .. ']' .. e.sym .. ';'
        else sym = '\\tikz[baseline=-0.6ex]\\path[map legend box,' .. e.style .. '] (0,-0.45ex) rectangle (1.3em,0.95ex);' end
        cells[#cells + 1] = sym .. ' & \\mapLegendText{' .. e.text .. '}'
      else
        cells[#cells + 1] = ' & '
      end
    end
    I.emit(table.concat(cells, ' & ') .. '\\\\\n')
  end
  I.emit('\\end{tabular}};\n')
end

---------------------------------------------------------------------------
-- Diagramme auf der Karte
---------------------------------------------------------------------------
local function parselen(s, def)
  if not s then return def end
  s = tostring(s)
  local v, u = s:match('^%s*([%-%d%.]+)%s*(%a*)%s*$')
  v = tonumber(v)
  if not v then return def end
  if u == 'pt' then return v elseif u == 'mm' then return v * I.PT / 10
  elseif u == 'em' then return v * 10 else return v * I.PT end
end
G.parselen = parselen
local function at_of(o)
  local q = I.getpoint(o.at)
  if not q then return nil end
  local x, y, vis = I.projpoint(q[1], q[2])
  if not vis or not I.inframe(x, y) then return nil end
  return x, y, q
end
OPS.pie = function(o)
  local x, y = at_of(o)
  if not x then return end
  local v = I.numlist(o.values)
  local sum = 0
  for _, a in ipairs(v) do sum = sum + a end
  if sum <= 0 then return end
  local r = parselen(o.r, 0.3 * I.PT)
  if o.scale then r = parselen(o.scale, 0.1 * I.PT) * sqrt(sum) end
  local fills = colors(o, #v, not o.palette)
  local a0 = tonumber(o.start) or 90
  for i, a in ipairs(v) do
    local a1 = a0 - 360 * a / sum
    if a > 0 then
      if abs(a - sum) < 1e-12 then
        I.emit(fmt('\\path[map pie,%s%s] (%spt,%spt) circle (%spt);\n', fills[i],
          o.style and (',' .. I.stylename(o.style)) or '', I.num(x), I.num(y), I.num(r)))
      else
        I.emit(fmt('\\path[map pie,%s%s] (%spt,%spt) -- ++(%s:%spt) arc[start angle=%s, end angle=%s, radius=%spt] -- cycle;\n',
          fills[i], o.style and (',' .. I.stylename(o.style)) or '', I.num(x), I.num(y), I.num(a0), I.num(r),
          I.num(a0), I.num(a1), I.num(r)))
      end
      if I.bool(o.percent) then
        local m = math.rad((a0 + a1) / 2)
        I.emit(fmt('\\node[map pie label] at (%spt,%spt) {%s\\,\\%%};\n', I.num(x + 1.35 * r * math.cos(m)),
          I.num(y + 1.35 * r * math.sin(m)), I.numtext(100 * a / sum, 0)))
      end
    end
    a0 = a1
  end
  if o.text then
    I.emit(fmt('\\node[map chart label, anchor=north] at (%spt,%spt) {%s};\n', I.num(x), I.num(y - r), o.text))
  end
end
OPS.bars = function(o)
  local x, y = at_of(o)
  if not x then return end
  local v = I.numlist(o.values)
  local k = parselen(o.scale, 0.1 * I.PT)
  local w = parselen(o.barwidth, 3)
  local fills = colors(o, #v, not o.palette)
  local x0 = x - #v * w / 2
  for i, a in ipairs(v) do
    I.emit(fmt('\\path[map bar,%s%s] (%spt,%spt) rectangle (%spt,%spt);\n', fills[i],
      o.style and (',' .. I.stylename(o.style)) or '', I.num(x0 + (i - 1) * w), I.num(y),
      I.num(x0 + i * w), I.num(y + a * k)))
  end
  I.emit(fmt('\\draw[map bar axis] (%spt,%spt) -- (%spt,%spt);\n', I.num(x0 - 1), I.num(y), I.num(x0 + #v * w + 1), I.num(y)))
  if o.text then
    I.emit(fmt('\\node[map chart label, anchor=north] at (%spt,%spt) {%s};\n', I.num(x), I.num(y), o.text))
  end
end
-- Mengensymbole: Kreisflaeche proportional zum Wert
OPS.symbols = function(o)
  local S = I.S()
  local L = S.lang
  local key = o.data and KEYS[o.data] and o.data
  local pts = {}
  if key then
    local d = I.data(S.res)
    local st = stats()
    for _, c in ipairs(d.countries or {}) do
      local s = st[c.iso]
      local v = s and KEYS[key](s)
      local ok = true
      if o.only then
        ok = false
        for _, k in ipairs(I.splitnames(o.only)) do
          if matchcountry(c, k) or I.lower(k) == I.lower(c.cont or '') then ok = true end
        end
      end
      if ok and v and v > 0 then pts[#pts + 1] = {c.lx, c.ly, v} end
    end
  else
    local t, order = readpairs(o)
    local d = I.data(S.res)
    for _, k in ipairs(order) do
      local v = t[k]
      local found
      for _, c in ipairs(d.countries or {}) do
        if matchcountry(c, k) then found = {c.lx, c.ly} break end
      end
      if not found then
        local q = I.getpoint(k)
        if q then found = {q[1], q[2]} end
      end
      if found and v > 0 then pts[#pts + 1] = {found[1], found[2], v} end
    end
  end
  if #pts == 0 then return end
  local vmax = 0
  for _, p in ipairs(pts) do vmax = max(vmax, p[3]) end
  if o.maxvalue then vmax = tonumber(o.maxvalue) or vmax end
  local rmax = parselen(o.r, 0.5 * I.PT)
  table.sort(pts, function(a, b) return a[3] > b[3] end)
  local fill = o.fill
  for _, p in ipairs(pts) do
    local x, y, vis = I.projpoint(p[1], p[2])
    if vis and I.inframe(x, y) then
      local r = rmax * sqrt(p[3] / vmax)
      I.emit(fmt('\\path[map symbol%s] (%spt,%spt) circle (%spt);\n',
        o.style and (',' .. I.stylename(o.style)) or '', I.num(x), I.num(y), I.num(r)))
    end
  end
  -- Legende: drei Referenzkreise
  local refs = I.numlist(o.legendvalues or '')
  if #refs == 0 then
    local e = 10 ^ floor(log(vmax, 10))
    local top = floor(vmax / e) * e
    refs = {top, top / 4, top / 16}
  end
  local entries = {}
  for _, v in ipairs(refs) do
    local r = rmax * sqrt(v / vmax)
    entries[#entries + 1] = {kind = 'circle', style = 'map symbol' .. (o.style and (',' .. I.stylename(o.style)) or ''),
      sym = fmt(' (%spt,0) circle (%spt)', I.num(rmax), I.num(r)), text = lnum(v, o) .. (o.unit and ('\\,' .. o.unit) or '')}
  end
  S.legend = {title = o.title or (key and KEYNAME[key] and KEYNAME[key][L]), entries = entries}
end
end
