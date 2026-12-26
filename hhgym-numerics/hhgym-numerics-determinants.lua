-- hhgym-numerics-determinants.lua -- Determinanten berechnen und veranschaulichen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Gerechnet wird in hhgym-base-matrix.lua; Matrizen wie in hhgym-numerics-linear.lua. Bei Sarrus, Laplace,
-- Leibniz und den Unterdeterminanten duerfen die Eintraege auch Buchstaben sein: "a,b;c,d".
return function(T)
local K, D, B, R, warn = T.K, T.D, T.B, T.R, T.warn
local X = require("hhgym-base-matrix")
local Q = require("hhgym-base-rational")
local max, min, abs, floor = math.max, math.min, math.abs, math.floor
local m_, conv, numbers, eq = T.math, T.number, T.numbers, T.eq

-- quadratische Matrix aus Zahlen oder, wenn das nicht geht, aus Texten
local function read(s, what)
  local A, err = X.parse(s)
  local letters = false
  if not A then
    if s:find("%a") then
      A, letters = {}, true
      for _, z in ipairs(K.splittop(K.stripbraces(K.trim(s)), ";")) do
        if K.trim(z) ~= "" then local r = {} for j, c in ipairs(K.splittop(z)) do r[j] = K.stripbraces(K.trim(c)) end A[#A + 1] = r end
      end
    else warn(what .. ": " .. err) return nil end
  end
  for _, r in ipairs(A) do if #r ~= #A then warn(what .. ": die Matrix muss quadratisch sein") return nil end end
  return A, letters
end
local function neg(v) return type(v) == "string" and v:sub(1, 1) == "-" or type(v) ~= "string" and Q.value(v) < 0 end
-- Produkt mehrerer Eintraege als Text
local function product(L, C, d, dec)
  local s, digits = "", false
  for i, v in ipairs(L) do
    local z = i == 1 and T.entry(v, d, C.lang, dec) or T.entrypar(v, d, C.lang, dec)
    local letter = type(v) == "string" and v:find("^[%a\\]")
    s = s .. (i > 1 and (letter and not digits and "\\,"  or "\\cdot ") or "") .. z
    digits = not letter
  end
  return s
end
local function times(L) local p = L[1] for i = 2, #L do p = L[i] * p end return p end
local function gapper(m, count) local G = T.gapset(m, count) return function(i, s) return G[i] and "\\numgap{$" .. s .. "$}" or s end end
local function det(A, C, d, dec, cell) return T.matrix(A, C, d, { decimals = dec, kind = "det", cell = cell }) end

------------------------------------------------------------------------
-- Rechnung
------------------------------------------------------------------------
local function sarrus(A)
  if #A == 2 then return { { { A[1][1], A[2][2] }, 1 }, { { A[1][2], A[2][1] }, -1 } } end
  local L = {}
  for s = 0, 2 do local p = {} for i = 1, 3 do p[i] = A[i][(i + s - 1) % 3 + 1] end L[#L + 1] = { p, 1 } end
  for s = 0, 2 do local p = {} for i = 1, 3 do p[i] = A[4 - i][(i + s - 1) % 3 + 1] end L[#L + 1] = { p, -1 } end
  return L
end
local function leibniz(A)
  local L = {}
  for k, q in ipairs(X.permutations(#A)) do
    local p = {}
    for i = 1, #A do p[i] = A[i][q[1][i]] end
    L[k] = { p, q[2], q[1] }
  end
  return L
end
local function laplace_line(A, m, what)
  local n = #A
  local r, c = m.row and T.int(m.row, 1, 1, n), m.column and T.int(m.column, 1, 1, n)
  if not r and not c then                                    -- Reihe mit den meisten Nullen
    local best = -1
    for k = 1, n do
      local u, v = 0, 0
      for j = 1, n do
        if type(A[1][1]) ~= "string" then u = u + (X.iszero(A[k][j]) and 1 or 0) v = v + (X.iszero(A[j][k]) and 1 or 0) end
      end
      if u > best then best, r, c = u, k, nil end
      if v > best then best, r, c = v, nil, k end
    end
  end
  local L = {}
  for k = 1, n do
    local i, j = r or k, r and k or c
    L[k] = { v = A[i][j], s = (i + j) % 2 == 0 and 1 or -1, M = X.minor(A, i, j), i = i, j = j }
  end
  return L, r, c
end
T.textknown.numDeterminant = "method;row;column;pivot;decimals;digits;blank;gaps;seed;step;highlight"
T.texts.numDeterminant = function(a, m, C)
  local A, letters = read(a[1], "numDeterminant")
  if not A then return "" end
  local n, d, dec = #A, T.int(m.digits, 4, 0, 10), K.bool(m.decimals, false)
  local w = m.method or n <= 3 and "sarrus" or "gauss"
  if w == "sarrus" and n ~= 2 and n ~= 3 then warn("numDeterminant: die Regel von Sarrus gilt nur fuer 3x3-Matrizen, es gilt gauss") w = "gauss" end
  if letters and w == "gauss" then warn("numDeterminant: gauss braucht Zahlen") return "" end
  if w == "leibniz" and n > 4 then warn("numDeterminant: leibniz hoechstens fuer 4x4-Matrizen") return "" end
  if n == 1 then return "\\ensuremath{" .. T.entry(A[1][1], d, C.lang, dec) .. "}" end
  local L = {}
  local function val(v) return T.entry(v, d, C.lang, dec) end
  local left = det(A, C, d, dec)
  if w == "sarrus" or w == "leibniz" then
    local P = w == "sarrus" and sarrus(A) or leibniz(A)
    local parts, line, len = {}, "", 0
    for i, p in ipairs(P) do
      local t = (p[2] < 0 and "-" or i > 1 and "+" or "") .. product(p[1], C, d, dec)
      if #p[1] > 0 and neg(p[1][1]) and (i > 1 or p[2] < 0) then
        t = (p[2] < 0 and "-" or "+") .. T.entrypar(p[1][1], d, C.lang, dec) .. product(p[1], C, d, dec):sub(#T.entry(p[1][1], d, C.lang, dec) + 1)
      end
      line = line .. t
      if i % (n == 4 and 4 or 6) == 0 and i < #P then parts[#parts + 1] = line line = "" end
    end
    parts[#parts + 1] = line
    for i, p in ipairs(parts) do L[#L + 1] = { i == 1 and left or "", (i == 1 and "=" or "\\phantom{=}") .. p } end
    if letters then return T.stacked(m, L) end
    local g = gapper(m, #P + 1)
    local s, all = "", nil
    for i, p in ipairs(P) do
      local v = times(p[1])
      s = s .. (p[2] < 0 and "-" or i > 1 and "+" or "") .. g(i, (i > 1 or p[2] < 0) and T.entrypar(v, d, C.lang, dec) or val(v))
      all = all and all + p[2] * v or p[2] * v
    end
    L[#L + 1] = { "", "=" .. s }
    L[#L + 1] = { "", "=" .. g(#P + 1, val(all)) }
    return T.stacked(m, L)
  elseif w == "laplace" then
    local Z, r, c = laplace_line(A, m)
    local s, t, count = "", "", 0
    local vals, any = {}, false
    for k, e in ipairs(Z) do
      local zero = not letters and X.iszero(e.v)
      if not zero then
        any = true
        count = count + 1
        s = s .. (e.s < 0 and "-" or s ~= "" and "+" or "") .. T.entrypar(e.v, d, C.lang, dec) .. "\\cdot" .. det(e.M, C, d, dec)
        vals[#vals + 1] = e
      end
    end
    if not any then return "\\ensuremath{" .. left .. "=0}" end
    L[1] = { left, "=" .. s }
    if letters then
      if n == 3 then
        for i, e in ipairs(vals) do
          local p = sarrus(e.M)
          t = t .. (e.s < 0 and "-" or i > 1 and "+" or "") .. e.v .. "\\left(" .. product(p[1][1], C, d) .. "-" .. product(p[2][1], C, d) .. "\\right)"
        end
        L[2] = { "", "=" .. t }
      end
      return T.stacked(m, L)
    end
    local g = gapper(m, #vals + 1)
    for i, e in ipairs(vals) do t = t .. (e.s < 0 and "-" or i > 1 and "+" or "") .. T.entrypar(e.v, d, C.lang, dec) .. "\\cdot " .. g(i, T.entrypar(X.det(e.M), d, C.lang, dec)) end
    L[2] = { "", "=" .. t }
    L[3] = { "", "=" .. g(#vals + 1, val(X.det(A))) }
    return T.stacked(m, L)
  elseif w == "gauss" then
    local S = X.eliminate(A, { pivot = m.pivot == "largest" and "partial" or nil })
    local groups, sign = {}, 1
    for _, s in ipairs(S) do                                 -- Umformungen mit derselben Zeile zusammen
      local g = groups[#groups]
      if s.op == "swap" then sign = -sign end
      if not g or s.op == "swap" or g.op ~= s.op or g.j ~= s.j then groups[#groups + 1] = { op = s.op, j = s.j, M = s.M, sign = sign } else g.M = s.M end
    end
    local count = #groups * n * n + 1
    local g, at = gapper(m, count), 0
    if #groups == 0 then L[1] = { left, "" } end
    for i, z in ipairs(groups) do
      L[i] = { i == 1 and left or "", "=" .. (z.sign < 0 and "-" or "") .. det(z.M, C, d, dec, function(_, _, t) at = at + 1 return g(at, t) end) }
    end
    local p = {}
    for i = 1, n do p[i] = S.last[i][i] end
    local v = X.det(A)
    L[#L + 1] = { "", "=" .. (sign < 0 and "-" or "") .. (sign < 0 and neg(p[1]) and T.entrypar(p[1], d, C.lang, dec) .. product(p, C, d, dec):sub(#T.entry(p[1], d, C.lang, dec) + 1) or product(p, C, d, dec)) .. "=" .. g(count, val(v)) }
    return T.stacked(m, L, "6pt")
  end
  warn("numDeterminant: method kennt sarrus, laplace, gauss und leibniz")
  return ""
end

------------------------------------------------------------------------
-- Bilder zum Rechenschema
------------------------------------------------------------------------
local function grid(C, A, d, cw, ch, cols)                   -- Eintraege, liefert die Lage eines Eintrags
  local function p(i, j) return { (j - 0.5) * cw, -(i - 0.5) * ch } end
  return p
end
local function cellsize(m, A, C, d, dec)
  local w = 0.8
  for _, r in ipairs(A) do for _, v in ipairs(r) do w = max(w, T.texwidth(T.entry(v, d, C.lang, dec)) + 0.4) end end
  return R.num(m["cell width"], w), R.num(m["cell height"], 0.8)
end
T.known.numSarrus = "cell width;cell height;products;diagonals;decimals;digits;blank;gaps;seed"
T.cmd.numSarrus = function(_, m, C, a)
  local A, letters = read(a[1], "numSarrus")
  if not A or #A ~= 2 and #A ~= 3 then warn("numSarrus: eine 2x2- oder 3x3-Matrix angeben") return end
  local n, o, d, dec = #A, C.o, T.int(m.digits, 4, 0, 10), K.bool(m.decimals, false)
  local cw, ch = cellsize(m, A, C, d, dec)
  local extra = n == 3 and 2 or 0
  local p = grid(C, A, d, cw, ch)
  local L = sarrus(A)
  local products = K.bool(m.products, true)
  local G = T.gapset(m, #L)
  o:stage(1)
  if extra > 0 then o:rect("num repeated", n * cw, 0, (n + 2) * cw, -n * ch) end
  for i, z in ipairs(L) do
    local down = z[2] > 0
    local s = down and i or i - #L / 2
    local e = 0.42
    local x1, x2 = (s - 0.5 - e) * cw, (s + n - 1.5 + e) * cw
    local y1, y2 = -(0.5 - e) * ch, -(n - 0.5 + e) * ch
    local q = { (s + n - 1.5 + 0.8) * cw, down and -(n - 0.5 + 0.8) * ch or 0.3 * ch }
    o:stage(i + 1)
    if K.bool(m.diagonals, true) then
      o:line(down and "num diagonal plus" or "num diagonal minus", { x1, down and y1 or y2 }, { x2, down and y2 or y1 })
    end
    if products then
      local v = letters and product(z[1], C, d) or T.entrypar(times(z[1]), d, C.lang, dec)
      local shift = letters and 0.1 or 0
      if not G[i] or C.sol then
        o:node("num product label" .. (G[i] and ",num solution" or "") .. ", anchor=" .. (letters and (down and "north" or "south") or "center"), { q[1], q[2] + (letters and (down and 0.2 or -0.2) or 0) }, "$" .. (down and "+" or "-") .. v .. "$")
      else o:node("num product label", q, "$" .. (down and "+" or "-") .. "\\,\\ldots$") end
    end
  end
  o:stage(1)
  for i = 1, n do for j = 1, n + extra do o:node("num number" .. (j > n and ",num repeated number" or ""), p(i, j), m_(T.entry(A[i][(j - 1) % n + 1], d, C.lang, dec))) end end
  o:line("num bar", { 0, 0 }, { 0, -n * ch })
  o:line("num bar", { n * cw, 0 }, { n * cw, -n * ch })
end
T.known.numMinor = "row;column;cell width;cell height;signs;result;decimals;digits"
T.cmd.numMinor = function(_, m, C, a)
  local A = read(a[1], "numMinor")
  if not A or #A < 2 then return end
  local n, o, d, dec = #A, C.o, T.int(m.digits, 4, 0, 10), K.bool(m.decimals, false)
  local r, c = T.int(m.row, 1, 1, n), T.int(m.column, 1, 1, n)
  local cw, ch = cellsize(m, A, C, d, dec)
  local signs = K.bool(m.signs, true)
  o:stage(1)
  if signs then
    for i = 1, n do for j = 1, n do
      local plus = (i + j) % 2 == 0
      o:rect(plus and "num sign plus" or "num sign minus", (j - 1) * cw, -(i - 1) * ch, j * cw, -i * ch)
      o:node("num sign label, anchor=north east", { j * cw - 0.03, -(i - 1) * ch - 0.03 }, plus and "$+$" or "$-$")
    end end
  end
  o:stage(2)
  o:node("num number,num minor entry", { (c - 0.5) * cw, -(r - 0.5) * ch }, "\\phantom{" .. m_(T.entry(A[r][c], d, C.lang, dec)) .. "}")
  o:line("num strike", { 0.08, -(r - 0.5) * ch }, { n * cw - 0.08, -(r - 0.5) * ch })
  o:line("num strike", { (c - 0.5) * cw, -0.08 }, { (c - 0.5) * cw, -n * ch + 0.08 })
  o:stage(1)
  for i = 1, n do for j = 1, n do o:node("num number", { (j - 0.5) * cw, -(i - 0.5) * ch }, m_(T.entry(A[i][j], d, C.lang, dec))) end end
  o:line("num bar", { 0, 0 }, { 0, -n * ch })
  o:line("num bar", { n * cw, 0 }, { n * cw, -n * ch })
  if K.bool(m.result, true) then                             -- daneben Vorzeichen mal Eintrag mal Unterdeterminante
    o:stage(3)
    o:node("num text, anchor=west", { n * cw + 0.4, -n * ch / 2 }, "$\\longrightarrow\\quad " .. ((r + c) % 2 == 0 and "+" or "-") .. T.entrypar(A[r][c], d, C.lang, dec) .. "\\cdot " .. det(X.minor(A, r, c), C, d, dec) .. "$")
    o:track(n * cw + 3 + n * 0.7, -n * ch)
  end
end
T.known.numLeibnizTable = "decimals;digits;blank;gaps;seed;statement;row height"
T.cmd.numLeibnizTable = function(_, m, C, a)
  local A, letters = read(a[1], "numLeibnizTable")
  if not A then return end
  if #A > 4 then warn("numLeibnizTable: hoechstens fuer 4x4-Matrizen") return end
  local d, dec, rows, sum = T.int(m.digits, 4, 0, 10), K.bool(m.decimals, false), {}, nil
  for k, p in ipairs(leibniz(A)) do
    local bad = 0
    for i = 1, #A do for j = i + 1, #A do if p[3][i] > p[3][j] then bad = bad + 1 end end end
    local f = {}
    for i = 1, #A do f[i] = "a_{" .. i .. p[3][i] .. "}" end
    rows[k] = { m_(table.concat(p[3], "\\;")), m_(bad), p[2] > 0 and "$+$" or "$-$", m_(table.concat(f, "\\,")), m_((letters and (p[2] < 0 and "-" or "") .. product(p[1], C, d) or T.entry(p[2] * times(p[1]), d, C.lang, dec))) }
    if not letters then sum = sum and sum + p[2] * times(p[1]) or p[2] * times(p[1]) end
  end
  local w = 0
  for _, r in ipairs(rows) do w = max(w, T.texwidth(r[5]) + 0.4) end
  local _, low = T.table(C, m, { T.say(C, "Permutation", "permutation"), T.say(C, "Fehlstände", "inversions"), T.say(C, "Vorzeichen", "sign"), T.say(C, "Produkt", "product"), T.say(C, "Wert", "value") }, rows,
    function(_, c) return c == 1 end, { widths = { [4] = #A * 0.55 + 0.3, [5] = w } })
  if K.bool(m.statement, false) and sum then T.sentence(C, low, #rows + 1, T.say(C, "Summe: $", "Sum: $") .. T.entry(sum, d, C.lang, dec) .. "$") end
end

------------------------------------------------------------------------
-- Bedeutung: Flaeche und Rauminhalt
------------------------------------------------------------------------
local function columns(A) A = X.floats(A) local L = {} for j = 1, #A do L[j] = {} for i = 1, #A do L[j][i] = A[i][j] end end return L end
local function area(C, m, V, u, v, k, labels, place, names)
  local o = C.o
  local dt = u[1] * v[2] - u[2] * v[1]
  local O, S = { 0, 0 }, { u[1] + v[1], u[2] + v[2] }
  o:poly(dt < 0 and "num area negative" or "num area positive", { V:p(0, 0), V:p(u[1], u[2]), V:p(S[1], S[2]), V:p(v[1], v[2]) }, true)
  if K.bool(m.orientation, false) and abs(dt) > 1e-9 then    -- Drehsinn von a nach b
    local s, t = math.atan(u[2], u[1]), math.atan(v[2], v[1])
    local w = t - s
    if w > math.pi then w = w - 2 * math.pi elseif w < -math.pi then w = w + 2 * math.pi end
    local l = 0.35 * min(math.sqrt(u[1] ^ 2 + u[2] ^ 2), math.sqrt(v[1] ^ 2 + v[2] ^ 2))
    local P = {}
    for i = 0, 30 do P[i + 1] = { l * math.cos(s + w * i / 30), l * math.sin(s + w * i / 30) } end
    T.curve(C, V, "num rotation", P)
  end
  T.vector(C, V, "num compare 1", O, u)
  T.vector(C, V, "num compare 2", O, v)
  if labels then
    T.vectorlabel(C, V, u, place and place(names[1]), "$\\vec " .. names[1] .. "$")
    T.vectorlabel(C, V, v, place and place(names[2]), "$\\vec " .. names[2] .. "$")
  end
  return dt, S
end
T.known.numDetArea = "domain;range;width;height;ticks;y ticks;grid;labels;area label;orientation;box;pos;dist;digits;statement"
T.cmd.numDetArea = function(_, m, C, a)
  local A, letters = read(a[1], "numDetArea")
  if not A or #A ~= 2 or letters then warn("numDetArea: eine 2x2-Matrix aus Zahlen angeben") return end
  local L = columns(A)
  local u, v = L[1], L[2]
  local V, place = T.plane(C, m, { u, v, { u[1] + v[1], u[2] + v[2] } }), T.places(m)
  local o, d = C.o, T.int(m.digits, 3, 0, 10)
  if K.bool(m.box, false) then                               -- umschriebenes Rechteck
    local xs, ys = { 0, u[1], v[1], u[1] + v[1] }, { 0, u[2], v[2], u[2] + v[2] }
    local p, q = V:p(min(table.unpack(xs)), min(table.unpack(ys))), V:p(max(table.unpack(xs)), max(table.unpack(ys)))
    o:rect("num enclosing box", p[1], p[2], q[1], q[2])
  end
  o:stage(2)
  local dt, S = area(C, m, V, u, v, 1, K.bool(m.labels, true), place, { "a", "b" })
  o:coordinate(C.name .. "-a", V:p(u[1], u[2]))
  o:coordinate(C.name .. "-b", V:p(v[1], v[2]))
  local det_ = T.entry(X.det(A), d, C.lang)
  if K.bool(m["area label"], true) and abs(dt) > 1e-9 then o:stage(3) o:node("num area label", V:p(S[1] / 2, S[2] / 2), m_((T.entry(X.det(A), d, C.lang):gsub("^%-", "")))) end
  if K.bool(m.statement, false) then
    T.sentence(C, V.low, 3, "$\\det(\\vec a,\\vec b)=" .. det_ .. "$" .. (abs(dt) < 1e-9 and T.say(C, ": Die Vektoren liegen auf einer Geraden.", ": the vectors lie on a line.")
      or T.say(C, ", Flächeninhalt ", ", area ") .. m_((det_:gsub("^%-", "")))))
  end
end
-- Schraegbild: x nach vorn links, y nach rechts, z nach oben
T.known.numDetVolume = "width;view;labels;axes;pos;dist;digits;statement"
T.cmd.numDetVolume = function(_, m, C, a)
  local A, letters = read(a[1], "numDetVolume")
  if not A or #A ~= 3 or letters then warn("numDetVolume: eine 3x3-Matrix aus Zahlen angeben") return end
  local L, o, place = columns(A), C.o, T.places(m)
  local az, el = 30, 20
  if m.view then
    local s = tostring(m.view)
    local x, y = s:match("^{(.-)}%s*{(.-)}$")
    az, el = conv(x, 30), conv(y, 20)
  end
  local ca, sa, ce, se = math.cos(math.rad(az)), math.sin(math.rad(az)), math.cos(math.rad(el)), math.sin(math.rad(el))
  local function flat(p) return -sa * p[1] + ca * p[2], -se * ca * p[1] - se * sa * p[2] + ce * p[3] end
  local eye = { ce * ca, ce * sa, se }
  local P = {}
  for i = 0, 7 do
    local p = { 0, 0, 0 }
    for k = 1, 3 do if floor(i / 2 ^ (k - 1)) % 2 == 1 then for c = 1, 3 do p[c] = p[c] + L[k][c] end end end
    P[i] = p
  end
  local x1, x2, y1, y2 = 0, 0, 0, 0
  for i = 0, 7 do local x, y = flat(P[i]) x1, x2, y1, y2 = min(x1, x), max(x2, x), min(y1, y), max(y2, y) end
  local axis = 0
  for i = 0, 7 do for c = 1, 3 do axis = max(axis, P[i][c]) end end
  local axes = K.bool(m.axes, true)
  if axes then for c = 1, 3 do local e = { 0, 0, 0 } e[c] = axis * 1.1 local x, y = flat(e) x1, x2, y1, y2 = min(x1, x), max(x2, x), min(y1, y), max(y2, y) end end
  local u = max(1, R.num(m.width, 6)) / max(x2 - x1, y2 - y1, 1e-9)
  local function p2(p) local x, y = flat(p) return { x * u, y * u } end
  o:stage(1)
  if axes then
    for c = 1, 3 do
      local e = { 0, 0, 0 }
      e[c] = axis * 1.15
      o:line("num axis,num axis arrow", { 0, 0 }, p2(e))
      o:node("num axis label, anchor=" .. (c == 3 and "south" or c == 2 and "west" or "north east"), p2(e), "$" .. ({ "x", "y", "z" })[c] .. "$")
    end
  end
  local dt = Q.value(X.det(A))
  -- Flaechen: erst die hinteren
  local function cross(p, q) return { p[2] * q[3] - p[3] * q[2], p[3] * q[1] - p[1] * q[3], p[1] * q[2] - p[2] * q[1] } end
  local F, hidden = {}, {}
  for k = 1, 3 do
    local i, j = k % 3 + 1, (k + 1) % 3 + 1
    local n = cross(L[i], L[j])
    local s = X.dot(n, L[k])
    if s < 0 then n = { -n[1], -n[2], -n[3] } end
    local facing = X.dot(n, eye) > 0
    local bi, bj, bk = 2 ^ (i - 1), 2 ^ (j - 1), 2 ^ (k - 1)
    for side = 0, 1 do
      local b = side * bk
      local f = { idx = { b, b + bi, b + bi + bj, b + bj }, front = (side == 1) == facing }
      F[#F + 1] = f
    end
  end
  local seen = {}
  local function edges(f) for e = 1, 4 do local s, t = floor(f.idx[e] + 0.5), floor(f.idx[e % 4 + 1] + 0.5) local key = min(s, t) * 10 + max(s, t) if f.front then seen[key] = true end f[e] = { s, t, key } end end
  for _, f in ipairs(F) do edges(f) end
  o:stage(3)
  local drawn = {}
  for _, f in ipairs(F) do
    for e = 1, 4 do local g = f[e] if not seen[g[3]] and not drawn[g[3]] then drawn[g[3]] = true o:line("num hidden edge", p2(P[g[1]]), p2(P[g[2]])) end end
  end
  for _, f in ipairs(F) do
    if f.front and abs(dt) > 1e-9 then
      local q = {}
      for e = 1, 4 do q[e] = p2(P[floor(f.idx[e] + 0.5)]) end
      o:poly(dt < 0 and "num volume negative" or "num volume positive", q, true)
    end
  end
  o:stage(2)
  for k = 1, 3 do
    local q = p2(L[k])
    o:line("num vector,num compare " .. k, { 0, 0 }, q)
    o:coordinate(C.name .. "-" .. ({ "a", "b", "c" })[k], q)
    if K.bool(m.labels, true) then
      local nm = ({ "a", "b", "c" })[k]
      T.placed(C, "num vector label", q, place(nm), abs(q[1]) > abs(q[2]) and (q[1] > 0 and "right" or "left") or q[2] > 0 and "above" or "below", 0.1, "$\\vec " .. nm .. "$")
    end
  end
  if K.bool(m.statement, false) then
    local s = T.entry(X.det(A), T.int(m.digits, 3, 0, 10), C.lang)
    T.sentence(C, y1 * u - (axes and 0.3 or 0), 4, "$\\det(\\vec a,\\vec b,\\vec c)=" .. s .. "$" .. (abs(dt) < 1e-9 and T.say(C, ": Die Vektoren liegen in einer Ebene.", ": the vectors lie in a plane.") or T.say(C, ", Volumen ", ", volume ") .. m_((s:gsub("^%-", "")))), x1 * u)
  end
end

------------------------------------------------------------------------
-- Rechenregeln: Bild vorher und nachher
------------------------------------------------------------------------
T.known.numDetRule = "rule;factor;with;width;labels;orientation;grid;ticks;y ticks;digits;statement"
T.cmd.numDetRule = function(_, m, C, a)
  local A, letters = read(a[1], "numDetRule")
  if not A or #A ~= 2 or letters then warn("numDetRule: eine 2x2-Matrix aus Zahlen angeben") return end
  local rule = m.rule or "swap"
  local f = Q.parse(m.factor or "2") or Q.new(2)
  local d = T.int(m.digits, 3, 0, 10)
  local E, name
  local fs = T.entry(f, d, C.lang)
  local v, w = T.entry(X.det(A), d, C.lang), nil
  if rule == "swap" then E = { { 0, 1 }, { 1, 0 } }
  elseif rule == "scale" then E = { { f, 0 }, { 0, 1 } }
  elseif rule == "add" then E = { { 1, f }, { 0, 1 } }
  elseif rule == "product" then E = read(m.with or "0,-1;1,1", "numDetRule")
    if not E or #E ~= 2 then warn("numDetRule: with={..} braucht eine 2x2-Matrix") return end
  else warn("numDetRule: rule kennt swap, scale, add und product") return end
  local one = {}
  for i = 1, 2 do one[i] = {} for j = 1, 2 do one[i][j] = Q.lift(E[i][j]) end end
  local Z = rule == "product" and X.mul(one, A) or X.mul(A, X.transpose(rule == "add" and { { one[1][1], one[2][1] }, { one[1][2], one[2][2] } } or one))
  if rule == "add" then Z = { { A[1][1], A[1][2] + f * A[1][1] }, { A[2][1], A[2][2] + f * A[2][1] } } end
  w = T.entry(X.det(Z), d, C.lang)
  local P, S = columns(A), columns(Z)
  local pts = {}
  for _, L in ipairs { P, S } do pts[#pts + 1] = L[1] pts[#pts + 1] = L[2] pts[#pts + 1] = { L[1][1] + L[2][1], L[1][2] + L[2][2] } end
  local lo, hi, bo, to = 0, 0, 0, 0
  for _, p in ipairs(pts) do lo, hi, bo, to = min(lo, p[1]), max(hi, p[1]), min(bo, p[2]), max(to, p[2]) end
  local pad = 0.12 * max(hi - lo, to - bo, 1e-9)
  local width = R.num(m.width, 5)
  local low = 0
  local names = { swap = { "Spalten vertauscht", "columns swapped" }, scale = { "erste Spalte mal $" .. fs .. "$", "first column times $" .. fs .. "$" },
    add = { "zweite Spalte plus " .. (fs == "1" and "" or "$" .. fs .. "\\cdot$ ") .. "erste Spalte", "second column plus " .. (fs == "1" and "" or "$" .. fs .. "\\cdot$ ") .. "first column" }, product = { "mit $B$ multipliziert", "multiplied by $B$" } }
  for i, L in ipairs { P, S } do
    local V = T.frame(C, { range = (bo - pad) .. ":" .. (to + pad), ticks = m.ticks, ["y ticks"] = m["y ticks"], grid = m.grid }, lo - pad, hi + pad, {}, { w = width, square = true, X = (i - 1) * (width + 1.3) })
    C.o:stage(i)
    area(C, setmetatable({ orientation = m.orientation or "true" }, { __index = m }), V, L[1], L[2], 1, K.bool(m.labels, true), nil, i == 1 and { "a", "b" } or { "a", "b" })
    if K.bool(m.statement, true) then
      T.sentence(C, V.low, i, (i == 1 and T.say(C, "vorher", "before") or names[rule][C.lang == "de" and 1 or 2]) .. ": $" .. (rule == "product" and i == 2 and "\\det B\\cdot\\det A=" .. T.entrypar(X.det(one), d, C.lang) .. "\\cdot " .. T.entrypar(X.det(A), d, C.lang) .. "=" or "\\det=") .. (i == 1 and v or w) .. "$", V.X)
    end
  end
end

------------------------------------------------------------------------
-- Cramersche Regel, inverse Matrix, Rechenaufwand
------------------------------------------------------------------------
T.textknown.numCramer = "variables;decimals;digits;blank;gaps;seed;step;highlight"
T.texts.numCramer = function(a, m, C)
  local F, bar = T.readmatrix(a[1], "numCramer")
  if not F or bar ~= #F or #F[1] ~= bar + 1 or bar > 5 then warn("numCramer: ein eindeutiges System aus hoechstens 5 Gleichungen mit rechter Seite angeben") return "" end
  local n, d, dec = bar, T.int(m.digits, 4, 0, 10), K.bool(m.decimals, false)
  local names, A = T.list(m.variables), {}
  for i = 1, n do A[i] = {} for j = 1, n do A[i][j] = F[i][j] end end
  local dt = X.det(A)
  local g = gapper(m, 2 * n + 1)
  local L = { { "\\det A", "=" .. det(A, C, d, dec) .. "=" .. g(1, T.entry(dt, d, C.lang, dec)) } }
  if X.iszero(dt) then
    return T.stacked(m, L) .. "\\par\\smallskip\\noindent " .. T.say(C, "Die Determinante ist null, die Regel lässt sich nicht anwenden.", "The determinant is zero, the rule cannot be applied.")
  end
  for j = 1, n do
    local M = X.copy(A)
    for i = 1, n do M[i][j] = F[i][n + 1] end
    local v = X.det(M)
    local x = names[j] or n <= 3 and ({ "x", "y", "z" })[j] or "x_{" .. j .. "}"
    L[#L + 1] = { x, "=\\frac{1}{" .. T.entry(dt, d, C.lang, dec) .. "}" .. det(M, C, d, dec, function(_, c, s) return c == j and "\\numOperation{" .. s .. "}" or s end) .. "=\\frac{" .. g(2 * j, T.entry(v, d, C.lang, dec)) .. "}{" .. T.entry(dt, d, C.lang, dec) .. "}=" .. g(2 * j + 1, T.entry(v / dt, d, C.lang, dec)) }
  end
  return T.stacked(m, L, "6pt")
end
T.textknown.numInverse = "decimals;digits;check;blank;gaps;seed;step;highlight"
T.texts.numInverse = function(a, m, C)
  local A = T.readmatrix(a[1], "numInverse", true)
  if not A or #A > 5 or #A < 2 then warn("numInverse: 2 bis 5 Zeilen") return "" end
  local n, d, dec = #A, T.int(m.digits, 4, 0, 10), K.bool(m.decimals, false)
  local dt, N, V = X.det(A), {}, {}
  for i = 1, n do N[i] = {} for j = 1, n do N[i][j] = ((i + j) % 2 == 0 and 1 or -1) * X.det(X.minor(A, j, i)) end end
  local g, at = gapper(m, 1 + 2 * n * n), 1
  local L = { { "\\det A", "=" .. g(1, T.entry(dt, d, C.lang, dec)) } }
  local function cell(_, _, s) at = at + 1 return g(at, s) end
  L[2] = { "\\operatorname{adj}A", "=" .. T.matrix(N, C, d, { decimals = dec, cell = cell }) }
  if X.iszero(dt) then return T.stacked(m, L, "6pt") .. "\\par\\smallskip\\noindent " .. T.say(C, "Die Determinante ist null, es gibt keine inverse Matrix.", "The determinant is zero, there is no inverse matrix.") end
  for i = 1, n do V[i] = {} for j = 1, n do V[i][j] = N[i][j] / dt end end
  L[3] = { "A^{-1}", "=\\frac{1}{" .. T.entry(dt, d, C.lang, dec) .. "}\\operatorname{adj}A=" .. T.matrix(V, C, d, { decimals = dec, cell = cell }) }
  if K.bool(m.check, false) then L[4] = { "A\\cdot A^{-1}", "=" .. T.matrix(X.mul(A, V), C, d) } end
  return T.stacked(m, L, "6pt")
end
-- Zahl der Multiplikationen und Divisionen
local function cost(n)
  local l, g = 0.0, n - 1.0
  for k = 2, n do l = k * (l + 1) end
  for k = 1, n - 1 do g = g + (n - k) * (n - k + 1) end
  return l, g
end
local function big(v, C) if v < 1e6 then return tostring(floor(v)) end return T.sci(v, 1, C.lang) end
T.known.numDetCost = "speed;blank;gaps;seed;row height"
T.cmd.numDetCost = function(_, m, C, a)
  local rows, speed = {}, m.speed and conv(m.speed)
  local function time(v)
    local s = v / speed
    local L = { { 31557600, "Jahre", "years" }, { 86400, "Tage", "days" }, { 3600, "Stunden", "hours" }, { 60, "Minuten", "minutes" }, { 0, "s", "s" } }
    for _, u in ipairs(L) do
      if s >= 2 * u[1] then
        local z = u[1] > 0 and s / u[1] or s
        return m_((z >= 1e4 and T.sci(z, 1, C.lang) or z < 0.01 and T.sci(z, 1, C.lang) or T.sig(z, 2, C.lang)) .. "\\,\\text{" .. (C.lang == "de" and u[2] or u[3]) .. "}")
      end
    end
  end
  for i, n in ipairs(numbers(a[1])) do
    n = floor(max(1, min(60, n)))
    local l, g = cost(n)
    rows[i] = { m_(n), m_(big(l, C)), m_(big(g, C)) }
    if speed then rows[i][4], rows[i][5] = time(l), time(g) end
  end
  if #rows == 0 then warn("numDetCost: Groessen angeben, zum Beispiel {3,5,10}") return end
  local head = { "$n$", T.say(C, "Entwicklung", "expansion"), T.say(C, "Gauß", "Gauss") }
  if speed then head[4], head[5] = T.say(C, "Zeit (Entwicklung)", "time (expansion)"), T.say(C, "Zeit (Gauß)", "time (Gauss)") end
  T.table(C, m, head, rows, function(_, c) return c == 1 end, { widths = speed and { [4] = 2.8, [5] = 2.2 } or nil })
end
T.known.numDetCostPlot = "names;width;height;smallest;grid;labels"
T.cmd.numDetCostPlot = function(_, m, C, a)
  local n, nm = T.int(a[1], 12, 3, 60), T.list(m.names)
  local L = { { name = nm[1] or T.say(C, "Entwicklung", "expansion"), pts = {} }, { name = nm[2] or T.say(C, "Gauß", "Gauss"), pts = {} } }
  local hi = 0
  for k = 2, n do
    local l, g = cost(k)
    L[1].pts[k - 1], L[2].pts[k - 1] = { k, math.log(l, 10) }, { k, math.log(g, 10) }
    hi = max(hi, math.log(l, 10))
  end
  T.errorplot(C, m, L, { hi = hi, lo = 0, least = -1, x1 = 2, x2 = n, xname = "$n$", yname = T.say(C, "Rechnungen", "operations") })
end
end
