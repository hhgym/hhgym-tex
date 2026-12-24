-- hhgym-base-plot.lua -- Bruecke Lua -> pgfplots fuer die hhgym-tex-Pakete
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local P = require('hhgym-base-plot')
--   P.num(x)                     -> Zahl als Text fuer pgfplots ("nan" fuer Luecken)
--   P.sample(f, a, b, opts)      -> Punkte {{x,y},...}; Luecken als false
--        opts: n (200), xlog (logarithmisch abtasten), ylog (y <= 0 ist Luecke),
--              jump (Sprungfaktor fuer Pole, 1e3), refine (true: Knicke verfeinern)
--   P.coordinates(pts)           -> "(x,y) (x,y) (nan,nan) ..."
--   P.addplot(opts, pts, legend) -> "\addplot+[...] coordinates {...};" (+ Legende)
--   P.errorplot(opts, rows, legend) rows = {x,y,ex-,ex+,ey-,ey+}
--   P.readcsv(path, opts)        -> { names = {...}, cols = {name = {...}}, n = Zeilen }
--   P.readxy(path, opts)         -> x, y: zwei Spalten einer Messdatei, nach x sortiert
--   P.writecsv(path, names, rows)
local P = {}

local abs, log, exp = math.abs, math.log, math.exp
local function finite(x) return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge end
P.finite = finite

function P.num(x)
  if not finite(x) then return "nan" end
  if x == 0 then return "0" end
  local s = string.format("%.10g", x)
  if s == "-0" then s = "0" end
  return s
end

-- Funktion abtasten; f bekommt x und liefert y (oder nil/nan fuer "nicht definiert")
function P.sample(f, a, b, opts)
  opts = opts or {}
  local n = opts.n or 200
  local xlog = opts.xlog and a > 0 and b > 0
  local jump = opts.jump or 1e3
  local function X(i)
    local t = i / n
    if xlog then return exp(log(a) + t * (log(b) - log(a))) end
    return a + t * (b - a)
  end
  local function Y(x)
    local ok, y = pcall(f, x)
    if not ok or not finite(y) then return nil end
    if opts.ylog and y <= 0 then return nil end
    return y
  end
  local raw = {}
  for i = 0, n do
    local x = X(i)
    raw[#raw + 1] = { x, Y(x) }
  end
  -- Knicke und steile Stellen verfeinern (eine Stufe)
  if opts.refine ~= false then
    local fine = { raw[1] }
    for i = 2, #raw do
      local p0, p1 = raw[i - 1], raw[i]
      if p0[2] and p1[2] and i < #raw and raw[i + 1][2] then
        local p2 = raw[i + 1]
        local s1 = (p1[2] - p0[2]) / (p1[1] - p0[1])
        local s2 = (p2[2] - p1[2]) / (p2[1] - p1[1])
        local big = math.max(abs(s1), abs(s2), 1e-300)
        if abs(s1 - s2) > 0.5 * big then
          for k = 1, 3 do
            local x = p0[1] + k / 4 * (p1[1] - p0[1])
            fine[#fine + 1] = { x, Y(x) }
          end
        end
      end
      fine[#fine + 1] = p1
    end
    raw = fine
  end
  -- Luecken an Polen: Vorzeichenwechsel mit sehr grossen Werten
  local pts = {}
  for i = 1, #raw do
    local p = raw[i]
    if not p[2] then
      if #pts > 0 and pts[#pts] ~= false then pts[#pts + 1] = false end
    else
      local q = pts[#pts]
      if q and q ~= false and opts.poles ~= false then
        local y0, y1 = q[2], p[2]
        local m = math.max(abs(y0), abs(y1))
        if y0 * y1 < 0 and m > jump * math.max(math.min(abs(y0), abs(y1)), 1e-300) and m > 1e3 then
          pts[#pts + 1] = false
        end
      end
      pts[#pts + 1] = p
    end
  end
  while pts[#pts] == false do pts[#pts] = nil end
  return pts
end

function P.coordinates(pts)
  local t = {}
  for _, p in ipairs(pts) do
    if p == false then t[#t + 1] = "(nan,nan)"
    else t[#t + 1] = "(" .. P.num(p[1]) .. "," .. P.num(p[2]) .. ")" end
  end
  return table.concat(t, " ")
end

function P.addplot(opts, pts, legend, plus)
  local o = "unbounded coords=jump"
  if opts and opts ~= "" then o = o .. "," .. opts end
  local s = "\\addplot" .. (plus == false and "" or "+") .. "[" .. o .. "] coordinates {" ..
    P.coordinates(pts) .. "};"
  if legend and legend ~= "" then s = s .. "\\addlegendentry{" .. legend .. "}" end
  return s
end

-- Messpunkte mit Fehlerbalken: rows = { {x, y, exm, exp, eym, eyp}, ... }
function P.errorplot(opts, rows, legend, plus)
  local hasx, hasy = false, false
  for _, r in ipairs(rows) do
    if (r[3] or 0) ~= 0 or (r[4] or 0) ~= 0 then hasx = true end
    if (r[5] or 0) ~= 0 or (r[6] or 0) ~= 0 then hasy = true end
  end
  local o = "only marks"
  if hasx or hasy then
    o = o .. ",error bars/.cd" ..
      (hasx and ",x dir=both,x explicit" or "") ..
      (hasy and ",y dir=both,y explicit" or "") .. ",/pgfplots/.cd"
  end
  if opts and opts ~= "" then o = o .. "," .. opts end
  local t = {}
  for _, r in ipairs(rows) do
    local s = "(" .. P.num(r[1]) .. "," .. P.num(r[2]) .. ")"
    if hasx or hasy then
      s = s .. " -= (" .. P.num(r[3] or 0) .. "," .. P.num(r[5] or 0) .. ")" ..
        " += (" .. P.num(r[4] or 0) .. "," .. P.num(r[6] or 0) .. ")"
    end
    t[#t + 1] = s
  end
  local s = "\\addplot" .. (plus == false and "" or "+") .. "[" .. o .. "] coordinates {" ..
    table.concat(t, " ") .. "};"
  if legend and legend ~= "" then s = s .. "\\addlegendentry{" .. legend .. "}" end
  return s
end

-----------------------------------------------------------------------------
-- CSV
-----------------------------------------------------------------------------
local function splitline(line, sep)
  local out, cur, q = {}, {}, false
  local i = 1
  while i <= #line do
    local ch = line:sub(i, i)
    if q then
      if ch == '"' then
        if line:sub(i + 1, i + 1) == '"' then cur[#cur + 1] = '"'; i = i + 1 else q = false end
      else cur[#cur + 1] = ch end
    elseif ch == '"' then q = true
    elseif (sep == " " and ch:match("%s")) or ch == sep then
      if not (sep == " " and #cur == 0) then out[#out + 1] = table.concat(cur) end
      cur = {}
      if sep == " " then while line:sub(i + 1, i + 1):match("^%s$") do i = i + 1 end end
    else cur[#cur + 1] = ch end
    i = i + 1
  end
  if not (sep == " " and #cur == 0) then out[#out + 1] = table.concat(cur) end
  for k, v in ipairs(out) do out[k] = v:gsub("^%s+", ""):gsub("%s+$", "") end
  return out
end
P.splitline = splitline

local function findfile(path)
  local f = io.open(path, "r")
  if f then f:close() return path end
  if kpse and kpse.find_file then
    local p = kpse.find_file(path, "tex") or kpse.find_file(path)
    if p then return p end
  end
  return nil
end
P.findfile = findfile

-- opts: sep (auto: ; , Tab oder Leerzeichen), comment ('#'), header (true),
--       decimal (',' fuer Dezimalkomma; nur sinnvoll mit sep=';' oder Tab), skip (Zeilen)
function P.readcsv(path, opts)
  opts = opts or {}
  local file = findfile(path)
  if not file then return nil, "Datei '" .. path .. "' nicht gefunden" end
  local fh = io.open(file, "r")
  local lines = {}
  for line in fh:lines() do lines[#lines + 1] = (line:gsub("\r$", "")) end
  fh:close()
  local comment = opts.comment or "#"
  local skip = opts.skip or 0
  local body = {}
  for i, line in ipairs(lines) do
    if i > skip and line:match("%S") and (comment == "" or line:sub(1, #comment) ~= comment) then
      body[#body + 1] = line
    end
  end
  if #body == 0 then return nil, "Datei '" .. path .. "' enthaelt keine Daten" end
  local sep = opts.sep
  if not sep or sep == "auto" then
    local first = body[1]
    if first:find(";") then sep = ";"
    elseif first:find("\t") then sep = "\t"
    elseif first:find(",") then sep = ","
    else sep = " " end
  elseif sep == "tab" then sep = "\t"
  elseif sep == "space" then sep = " "
  elseif sep == "semicolon" then sep = ";"
  elseif sep == "comma" then sep = "," end
  local names, start = {}, 1
  local header = opts.header
  if header == nil then
    -- Kopfzeile, wenn das erste Feld keine Zahl ist
    local f1 = splitline(body[1], sep)[1] or ""
    header = tonumber((f1:gsub(",", "."))) == nil
  end
  if header then names = splitline(body[1], sep); start = 2 end
  local cols, n = {}, 0
  for i = start, #body do
    local fields = splitline(body[i], sep)
    n = n + 1
    for k, v in ipairs(fields) do
      if opts.decimal == "," then v = v:gsub(",", ".") end
      local name = names[k] or tostring(k)
      if not names[k] then names[k] = name end
      cols[name] = cols[name] or {}
      cols[name][n] = tonumber(v) or v
      cols[k] = cols[name]
    end
  end
  return { names = names, cols = cols, n = n, file = file }
end

-- Messdatei mit Spalten x und y: Trennzeichen, Dezimalkomma und Textzeilen
-- (Kopf, Einheiten, Geraeteangaben) werden erkannt. opts.column: Nummer der
-- y-Spalte oder Name aus einer Textzeile vor den Zahlen (Vorgabe 2)
function P.readxy(path, opts)
  opts = opts or {}
  local file = findfile(path)
  if not file then return nil, "Datei '" .. path .. "' nicht gefunden" end
  local fh = io.open(file, "r")
  local rows, heads = {}, {}
  local col = tonumber(opts.column or 2)
  local function numbers(line, sep, comma)
    local t = splitline(line, sep)
    if #t < 2 then return nil end
    for k, v in ipairs(t) do t[k] = tonumber((comma and v:gsub(",", ".") or v)) or v end
    return type(t[1]) == "number" and t or nil, t
  end
  for line in fh:lines() do
    line = line:gsub("[\r%s]+$", ""):gsub("^\239\187\191", ""):gsub("^%s+", "")
    if line ~= "" and line:sub(1, 1) ~= "#" then
      local t, raw
      local sep = line:find(";") and ";" or line:find("\t") and "\t"
      if sep then t, raw = numbers(line, sep, true)
      else
        t, raw = numbers(line, " ", true)          -- "400,5 0,12" oder "400.5 0.12"
        if not t or type(t[2]) ~= "number" then
          local a, b = numbers(line, ",", false)   -- "400.5, 0.12"
          if a or not t then t, raw = a, b end
        end
      end
      if t then rows[#rows + 1] = t elseif #rows == 0 and raw then heads[#heads + 1] = raw end
    end
  end
  fh:close()
  if not col then
    for _, h in ipairs(heads) do
      for k, v in ipairs(h) do if v == opts.column then col = k end end
    end
    if not col then return nil, "Datei '" .. path .. "': Spalte '" .. opts.column .. "' nicht gefunden" end
  end
  local pts = {}
  for _, r in ipairs(rows) do
    if type(r[col]) == "number" then pts[#pts + 1] = { r[1], r[col] } end
  end
  if #pts < 2 then return nil, "Datei '" .. path .. "' enthaelt keine zwei Zahlenspalten" end
  table.sort(pts, function(a, b) return a[1] < b[1] end)
  local x, y, i = {}, {}, 1
  while i <= #pts do                               -- gleiche x-Werte mitteln
    local s, k = 0, i
    while pts[k] and pts[k][1] == pts[i][1] do s = s + pts[k][2]; k = k + 1 end
    x[#x + 1], y[#y + 1] = pts[i][1], s / (k - i)
    i = k
  end
  return x, y
end

function P.writecsv(path, names, rows)
  local fh = io.open(path, "w")
  if not fh then return nil, "Datei '" .. path .. "' kann nicht geschrieben werden" end
  fh:write(table.concat(names, ","), "\n")
  for _, r in ipairs(rows) do
    local t = {}
    for k = 1, #names do t[k] = type(r[k]) == "number" and P.num(r[k]) or tostring(r[k] or "") end
    fh:write(table.concat(t, ","), "\n")
  end
  fh:close()
  return true
end

return P
