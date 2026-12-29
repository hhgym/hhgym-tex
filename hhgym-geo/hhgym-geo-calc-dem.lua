-- hhgym-geo-calc-dem.lua -- Hoehenraster lesen: Hoehe an einem Punkt, eigene Dateien, Hoehenlinien
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Laengen und Breiten in Grad, Hoehen in m ueber dem Meeresspiegel.
--   local D = require('hhgym-geo-calc-dem')
--   g = D.open(datei)           Raster aus einer Datei; das Format zeigt die Endung:
--                               .dat   Raster dieser Sammlung (siehe unten)
--                               .hgt, .hgt.gz   SRTM, Name mit der Suedwestecke (N51E010.hgt)
--                               .tif   GeoTIFF in Laenge/Breite (z. B. Copernicus GLO-90, GLO-30),
--                                      unkomprimiert oder Deflate, auch in Kacheln
--                               .asc   ESRI-ASCII-Raster in Laenge/Breite
--       g.w, g.s, g.e, g.n      Rand, g.dx, g.dy Maschenweite (Grad), g.nx, g.ny Knoten
--       g.min, g.max            erst nach g:range()
--   g:z(lon, lat)               Hoehe (bilinear), nil ausserhalb oder ohne Wert
--   g:node(i, j)                Wert am Knoten (Spalte i, Zeile j ab 0, von Nordwest)
--   g:covers(lon, lat)
--   D.track(datei)              Weg aus GPX oder CSV: { {lon, lat, ele}, .. } bzw. { {d=km, ele=m}, .. }
--   D.contours(f, nx, ny, level)  Hoehenlinien des Feldes f(i, j), i = 0..nx, j = 0..ny:
--                               Streckenzuege { {x, y}, .., closed = true|nil }
-- Format .dat: Zeile "HHDEM1 west nord schritt nx ny", Zeile mit der Quelle, danach mit zlib
-- gepackt je Zeile nx niederwertige und nx hoeherwertige Bytes der Zickzack-kodierten Differenzen
-- zum linken Nachbarn (erster Wert: zu 0).
local D = {}
local floor, abs, min, max = math.floor, math.abs, math.min, math.max
local byte, sub, unpack = string.byte, string.sub, string.unpack

local function find(name)
  if kpse and kpse.find_file then
    for _, t in ipairs({ "tex", "lua" }) do
      local ok, p = pcall(kpse.find_file, name, t)
      if ok and p then return p end
    end
  end
  return name
end
local function slurp(name)
  local f = io.open(find(name), "rb")
  if not f then return nil end
  local s = f:read("a")
  f:close()
  return s
end
local function inflate(s, raw)
  local z = zlib or require("zlib")
  return (z.decompress(s, raw))
end
local function gunzip(s)
  -- gzip-Kopf ueberlesen, dann reines Deflate
  local flg = byte(s, 4)
  local p = 11
  if flg & 4 ~= 0 then p = p + 2 + unpack("<I2", s, p) end
  if flg & 8 ~= 0 then p = s:find("\0", p, true) + 1 end
  if flg & 16 ~= 0 then p = s:find("\0", p, true) + 1 end
  if flg & 2 ~= 0 then p = p + 2 end
  return inflate(sub(s, p, -9), -15)
end

local M = {}
M.__index = M
function M:node(i, j)
  if j < 0 or j >= self.ny then return nil end
  if self.wrap then i = i % (self.nx - 1) end
  if i < 0 or i >= self.nx then return nil end
  local r = self.rows[j]
  if not r then r = self:row(j) self.rows[j] = r end
  local v = r[i + 1]
  if v and v > -12000 and v < 9000 then return v end
  return nil
end
function M:covers(lon, lat)
  if self.wrap then return lat >= self.s - 1e-9 and lat <= self.n + 1e-9 end
  return lon >= self.w - 1e-9 and lon <= self.e + 1e-9 and lat >= self.s - 1e-9 and lat <= self.n + 1e-9
end
function M:z(lon, lat)
  if self.wrap then lon = self.w + (lon - self.w) % 360 end
  local x, y = (lon - self.w) / self.dx, (self.n - lat) / self.dy
  -- Rundung am Rand
  if x < 0 and x > -1e-6 then x = 0 end
  if y < 0 and y > -1e-6 then y = 0 end
  local i, j = floor(x), floor(y)
  if i == self.nx - 1 and x - i < 1e-6 then i = i - 1 end
  if j == self.ny - 1 and y - j < 1e-6 then j = j - 1 end
  local a, b, c, d = self:node(i, j), self:node(i + 1, j), self:node(i, j + 1), self:node(i + 1, j + 1)
  if not (a and b and c and d) then return a or b or c or d end
  local u, v = x - i, y - j
  return (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v
end
function M:range()
  if not self.min then
    local lo, hi = math.huge, -math.huge
    for j = 0, self.ny - 1 do
      for i = 0, self.nx - 1 do
        local v = self:node(i, j)
        if v then if v < lo then lo = v end if v > hi then hi = v end end
      end
    end
    self.min, self.max = lo, hi
  end
  return self.min, self.max
end
local function grid(g)
  g.rows = {}
  g.dy = g.dy or g.dx
  g.e = g.w + (g.nx - 1) * g.dx
  g.s = g.n - (g.ny - 1) * g.dy
  g.wrap = g.e - g.w > 359.99
  return setmetatable(g, M)
end

-- eigenes Format
local function readdat(s)
  local l1, l2, rest = s:match("^([^\n]*)\n([^\n]*)\n()")
  local w, n, dx, nx, ny = l1:match("^HHDEM1 (%S+) (%S+) (%S+) (%d+) (%d+)")
  if not w then return nil, "kein HHDEM1" end
  local body = inflate(sub(s, rest))
  nx, ny = tonumber(nx), tonumber(ny)
  return grid({ w = tonumber(w), n = tonumber(n), dx = tonumber(dx), nx = nx, ny = ny, source = l2,
    row = function(_, j)
      local o = 2 * nx * j
      local r, v = {}, 0
      for a = 1, nx, 4000 do
        local b = min(nx, a + 3999)
        local lo, hi = { byte(body, o + a, o + b) }, { byte(body, o + nx + a, o + nx + b) }
        for k = 1, b - a + 1 do
          local u = lo[k] + 256 * hi[k]
          v = v + ((u >> 1) ~ -(u & 1))
          r[a + k - 1] = v
        end
      end
      return r
    end })
end
-- SRTM
local function readhgt(s, name)
  local ns, la, ew, lo = name:match("([NSns])(%d+)([EWew])(%d+)[^/]*$")
  if not ns then return nil, "Name ohne Suedwestecke (N51E010.hgt)" end
  la, lo = tonumber(la), tonumber(lo)
  if ns:lower() == "s" then la = -la end
  if ew:lower() == "w" then lo = -lo end
  local n = floor(math.sqrt(#s / 2) + 0.5)
  return grid({ w = lo, n = la + 1, dx = 1 / (n - 1), nx = n, ny = n, source = "SRTM",
    row = function(_, j)
      local r = {}
      local o = 2 * n * j
      for i = 1, n do r[i] = unpack(">i2", s, o + 2 * i - 1) end
      return r
    end })
end
-- ESRI ASCII
local function readasc(s)
  local h, vals = {}, {}
  local pos = 1
  while true do
    local k, v, e = s:match("^%s*(%a[%w_]*)%s+(%S+)()", pos)
    if not k then break end
    h[k:lower()] = tonumber(v)
    pos = e
  end
  if not (h.ncols and h.nrows and h.cellsize) then return nil, "Kopf unvollstaendig" end
  for v in s:gmatch("%S+", pos) do vals[#vals + 1] = tonumber(v) or -99999 end
  local c = h.cellsize
  local w = h.xllcenter or (h.xllcorner + c / 2)
  local sy = h.yllcenter or (h.yllcorner + c / 2)
  return grid({ w = w, n = sy + (h.nrows - 1) * c, dx = c, nx = h.ncols, ny = h.nrows, source = "ASCII",
    row = function(_, j)
      local r = {}
      for i = 1, h.ncols do r[i] = vals[j * h.ncols + i] end
      return r
    end })
end
-- GeoTIFF
local TSIZE = { 1, 1, 2, 4, 8, 1, 1, 2, 4, 8, 4, 8, 4, 0, 0, 8, 8, 8 }
local function readtif(s)
  local en = sub(s, 1, 2) == "II" and "<" or ">"
  local magic = unpack(en .. "I2", s, 3)
  local big = magic == 43
  if magic ~= 42 and not big then return nil, "kein TIFF" end
  local T = {}
  local p = big and unpack(en .. "I8", s, 9) or unpack(en .. "I4", s, 5)
  local cnt = unpack(en .. (big and "I8" or "I2"), s, p + 1)
  p = p + (big and 9 or 3)
  local fm = { [1] = "B", [3] = "I2", [4] = "I4", [12] = "d", [11] = "f", [16] = "I8" }
  for _ = 1, cnt do
    local tag, typ, n = unpack(en .. "I2I2" .. (big and "I8" or "I4"), s, p)
    local vp = p + (big and 12 or 8)
    local size = (TSIZE[typ] or 1) * n
    if size > (big and 8 or 4) then vp = unpack(en .. (big and "I8" or "I4"), s, vp) + 1 end
    if fm[typ] then
      local v = {}
      for i = 1, n do v[i] = unpack(en .. fm[typ], s, vp + (i - 1) * TSIZE[typ]) end
      T[tag] = v
    elseif typ == 2 then T[tag] = sub(s, vp, vp + n - 2) end
    p = p + (big and 20 or 12)
  end
  local nx, ny = T[256][1], T[257][1]
  local bits, comp = T[258][1], (T[259] or { 1 })[1]
  local pred, sf = (T[317] or { 1 })[1], (T[339] or { 1 })[1]
  if comp ~= 1 and comp ~= 8 and comp ~= 32946 then return nil, "TIFF-Kompression " .. comp .. " nicht unterstuetzt" end
  if (T[277] or { 1 })[1] ~= 1 then return nil, "TIFF mit mehreren Kanaelen" end
  local ps, tp = T[33550], T[33922]
  if not (ps and tp) then return nil, "TIFF ohne Lage" end
  -- Schluessel: Raster als Flaeche oder Punkt, geographische Koordinaten?
  local point = false
  local gk = T[34735]
  if gk then
    for i = 5, #gk - 3, 4 do
      if gk[i] == 1025 then point = gk[i + 3] == 2 end
      if gk[i] == 1024 and gk[i + 3] ~= 2 then return nil, "TIFF nicht in Laenge und Breite" end
    end
  end
  local half = point and 0 or 0.5
  local bw = T[322] and T[322][1] or nx
  local bh = T[323] and T[323][1] or (T[278] or { ny })[1]
  local off, len = T[324] or T[273], T[325] or T[279]
  local across = math.ceil(nx / bw)
  local bps = bits // 8
  local f1 = en .. ((sf == 3) and (bps == 8 and "d" or "f") or ((sf == 2) and "i" or "I") .. bps)
  local blocks = {}
  local function block(k)
    if blocks[k] then return blocks[k] end
    local b = sub(s, off[k] + 1, off[k] + len[k])
    if comp ~= 1 then b = inflate(b) end
    blocks[k] = b
    return b
  end
  return grid({ w = tp[4] + (half - tp[1]) * ps[1], n = tp[5] - (half - tp[2]) * ps[2], dx = ps[1], dy = ps[2],
    nx = nx, ny = ny, source = "GeoTIFF",
    row = function(_, j)
      local r = {}
      local bj, y = j // bh, j % bh
      for bi = 0, across - 1 do
        local b = block(bj * across + bi + 1)
        local o = y * bw * bps
        local v = {}
        if pred == 3 then
          -- Gleitkomma-Vorhersage: Byteebenen, Differenzen je Byte
          local acc, t, n = 0, {}, bw * bps
          for a = 1, n, 4000 do
            local q = { byte(b, o + a, o + min(n, a + 3999)) }
            for k = 1, #q do acc = (acc + q[k]) & 255 t[a + k - 1] = acc end
          end
          for i = 1, bw do
            local c = {}
            for k = 1, bps do c[k] = string.char(t[(k - 1) * bw + i]) end
            v[i] = unpack(bps == 8 and ">d" or ">f", table.concat(c))
          end
        else
          local acc = 0
          local m = 1 << bits
          for i = 1, bw do
            local x = unpack(f1, b, o + (i - 1) * bps + 1)
            if pred == 2 then
              acc = (acc + x) % m
              x = (sf == 2 and acc >= m // 2) and acc - m or acc
            end
            v[i] = x
          end
        end
        for i = 1, min(bw, nx - bi * bw) do r[bi * bw + i] = v[i] end
      end
      return r
    end })
end

local opened = {}
function D.open(name)
  if opened[name] then return opened[name] end
  local s = slurp(name)
  if not s then return nil, "Datei " .. name .. " nicht gefunden" end
  local low = name:lower()
  local g, err
  if low:match("%.gz$") then s = gunzip(s) low = low:gsub("%.gz$", "") end
  if low:match("%.hgt$") then g, err = readhgt(s, name)
  elseif low:match("%.tiff?$") then g, err = readtif(s)
  elseif low:match("%.asc$") or low:match("%.txt$") then g, err = readasc(s)
  else g, err = readdat(s) end
  if not g then return nil, name .. ": " .. tostring(err) end
  g.name = name
  opened[name] = g
  return g
end

-- Wege: GPX (trkpt, rtept) oder CSV (lon,lat[,ele] oder km,m; Kopfzeile mit Namen erlaubt)
function D.track(name)
  local s = slurp(name)
  if not s then return nil, "Datei " .. name .. " nicht gefunden" end
  local out = {}
  if s:find("<gpx") then
    for tag, body in s:gmatch("<([tr][rt][ke]e?pt[^>]*)>(.-)</[tr][rt][ke]e?pt>") do
      local la, lo = tag:match('lat="([^"]+)"'), tag:match('lon="([^"]+)"')
      out[#out + 1] = { tonumber(lo), tonumber(la), tonumber(body:match("<ele>%s*([^<%s]+)")) }
    end
    if #out == 0 then
      for tag in s:gmatch("<[tr][rt][ke]e?pt([^>]*)/>") do
        out[#out + 1] = { tonumber(tag:match('lon="([^"]+)"')), tonumber(tag:match('lat="([^"]+)"')) }
      end
    end
    return out
  end
  local col
  for line in s:gmatch("[^\r\n]+") do
    if not line:match("^%s*[#%%]") and line:match("%S") then
      local sep = line:find(";") and ";" or (line:find("\t") and "\t" or ",")
      local c = {}
      for v in (line .. sep):gmatch("([^" .. sep .. "]*)" .. sep) do
        v = v:gsub("^%s+", ""):gsub("%s+$", ""):gsub('"', "")
        if sep == ";" then v = v:gsub(",", ".") end
        c[#c + 1] = v
      end
      if not col and not tonumber(c[1]) then
        col = {}
        for i, h in ipairs(c) do
          h = h:lower()
          if h:match("^lon") or h:match("^l.*nge") then col.lon = i
          elseif h:match("^lat") or h:match("breite") then col.lat = i
          elseif h:match("^ele") or h:match("^h") or h:match("^alt") then col.ele = i
          elseif h:match("km") or h:match("^d") or h:match("^s") then col.d = i end
        end
      else
        if not col then col = #c >= 3 and { lon = 1, lat = 2, ele = 3 } or { d = 1, ele = 2 } end
        if col.lon then out[#out + 1] = { tonumber(c[col.lon]), tonumber(c[col.lat]), col.ele and tonumber(c[col.ele]) }
        else out[#out + 1] = { d = tonumber(c[col.d or 1]), ele = tonumber(c[col.ele or 2]) } end
      end
    end
  end
  return out
end

-- Hoehenlinien (Marching Squares), zu langen Zuegen verkettet
function D.contours(f, nx, ny, level)
  local V = {}
  for j = 0, ny do
    local r = {}
    for i = 0, nx do
      local v = f(i, j) or -1e5
      if v == level then v = v + 1e-7 * (abs(level) + 1) end
      r[i] = v
    end
    V[j] = r
  end
  -- Kanten: waagerecht 2*(j*(nx+1)+i), senkrecht +1
  local function key(i, j, vert) return 2 * (j * (nx + 1) + i) + (vert and 1 or 0) end
  local P, nb = {}, {}
  local function pt(i, j, vert)
    local k = key(i, j, vert)
    if not P[k] then
      local a = V[j][i]
      local b = vert and V[j + 1][i] or V[j][i + 1]
      local t = (level - a) / (b - a)
      P[k] = vert and { i, j + t } or { i + t, j }
      nb[k] = {}
    end
    return k
  end
  local function join(a, b)
    local x, y = nb[a], nb[b]
    x[#x + 1] = b
    y[#y + 1] = a
  end
  for j = 0, ny - 1 do
    local r0, r1 = V[j], V[j + 1]
    for i = 0, nx - 1 do
      local a, b, c, d = r0[i] > level, r0[i + 1] > level, r1[i + 1] > level, r1[i] > level
      if not (a == b and b == c and c == d) then
        local e = {}
        if a ~= b then e[#e + 1] = pt(i, j) end
        if b ~= c then e[#e + 1] = pt(i + 1, j, true) end
        if c ~= d then e[#e + 1] = pt(i, j + 1) end
        if d ~= a then e[#e + 1] = pt(i, j, true) end
        if #e == 2 then join(e[1], e[2])
        else
          local m = (r0[i] + r0[i + 1] + r1[i] + r1[i + 1]) / 4 > level
          if m == a then join(e[1], e[2]) join(e[3], e[4])
          else join(e[4], e[1]) join(e[2], e[3]) end
        end
      end
    end
  end
  local out, seen = {}, {}
  local function walk(k)
    local l = {}
    local prev
    while k and not seen[k] do
      seen[k] = true
      l[#l + 1] = P[k]
      local nxt
      for _, q in ipairs(nb[k]) do if q ~= prev and not seen[q] then nxt = q break end end
      prev, k = k, nxt
    end
    return l
  end
  local ks = {}
  for k in pairs(P) do ks[#ks + 1] = k end
  table.sort(ks)
  for _, k in ipairs(ks) do if #nb[k] == 1 and not seen[k] then out[#out + 1] = walk(k) end end
  for _, k in ipairs(ks) do
    if not seen[k] then
      local l = walk(k)
      l.closed = true
      out[#out + 1] = l
    end
  end
  return out
end

return D
