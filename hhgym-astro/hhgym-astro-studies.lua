-- hhgym-astro-studies.lua -- Bibliotheken data und studies von hhgym-astro:
-- Datensaetze zeigen und mit Diagramm, Kennzahlen und Deutung untersuchen.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Eine Untersuchung ist eine Tabelle aus Vorgaben (Schluessel wie in \astroStudy) und Texten.
-- Fertige Untersuchungen stehen in hhgym-astro-calc-studies.lua. Ablauf von A.study:
--   1. Optionen ueber die Vorgaben legen   2. Daten waehlen (hhgym-base-dataset), in Gruppen teilen
--   3. Diagramm nach kind zeichnen         4. Kennzahlen, Text, Fragen, Quelle ausgeben
local K = require("hhgym-base")
local D = require("hhgym-astro-calc-data")
local W = require("hhgym-base-dataset")
local G = require("hhgym-base-plot")
local S = require("hhgym-cas-statistics")
local Pa = require("hhgym-astro-parts")
local trim, strip, items = K.trim, K.stripbraces, K.splittop
local floor, max, min, abs, huge = math.floor, math.max, math.min, math.abs, math.huge
local function lg(x) return math.log(x, 10) end
local function stop(s) error(s, 0) end
local num = G.num

return function(A, H)
  local guard = Pa.guard(H.err)
  local L = Pa.L
  local function text(v) return v ~= nil and v ~= true and trim(strip(tostring(v))) or nil end
  local function pair(t, lang) return type(t) == "table" and t[lang == "de" and 1 or 2] or t end
  local function escape(s) return s:find("%$") and s or (s:gsub("([%%&#_])", "\\%1")) end
  -- Zahl fuer den Text: drei bis vier gueltige Ziffern, grosse und kleine Zahlen als Zehnerpotenz
  local function show(x, lang, digits)
    if x == nil or x ~= x then return "\\text{--}" end
    if digits then return Pa.fmtnum(x, digits, lang) end
    local a = abs(x)
    if x == floor(x) and a < 1e6 then return Pa.fmtnum(x, 0, lang) end
    if a >= 1e5 or a < 1e-3 then
      local e = floor(lg(a))
      return Pa.fmtnum(x / 10.0 ^ e, 2, lang) .. "\\cdot 10^{" .. e .. "}"
    end
    return Pa.fmtnum(x, max(0, 2 - floor(lg(a))), lang)
  end

  ---------------------------------------------------------------------------
  -- Datensaetze zeigen
  ---------------------------------------------------------------------------
  local function source(info, lang, notelang)
    return (notelang or L(lang, "Daten: ", "Data: ")) .. escape(info.source) .. ", " .. "\\url{" .. info.url .. "}" .. " (" .. pair(info.license, lang) .. ")"
  end
  A.datasets = guard(function(lang)
    local R = {}
    for _, n in ipairs(D.order) do
      local s = D.sets[n]
      local ok, T = pcall(D.open, n, nil, lang)
      R[#R + 1] = "\\astroDataRow{" .. n .. "}{" .. pair(s.title, lang) .. "}{" .. (ok and T.n or "--") .. "}{" .. pair(s.license, lang) .. "}"
    end
    return "\\astroDataTableBegin{lp{0.42\\linewidth}rp{0.28\\linewidth}}\\astroDataHead{" .. L(lang, "Name}{Inhalt}{Zeilen}{Lizenz}", "Name}{Contents}{Rows}{Licence}")
      .. table.concat(R) .. "\\astroDataTableEnd"
  end)
  A.datasetinfo = guard(function(name, lang)
    name = trim(name)
    local s = D.sets[name] or stop("Datensatz '" .. name .. "' gibt es nicht")
    local R = {}
    for _, c in ipairs(s.columns) do
      local t, sym, u = D.column(s, c[1], lang)
      R[#R + 1] = "\\astroDataRow{" .. c[1] .. "}{" .. t .. "}{" .. (sym and "$" .. sym .. "$" or "") .. "}{" .. (u or "") .. "}"
    end
    return "\\astroDataTableBegin{llll}\\astroDataHead{" .. L(lang, "Spalte}{Bedeutung}{Zeichen}{Einheit}", "Column}{Meaning}{Symbol}{Unit}") .. table.concat(R)
      .. "\\astroDataTableEnd\\astroStudySource{" .. source(s, lang) .. "}"
  end)
  -- Daten zum Selbstherunterladen
  A.downloads = guard(function(lang)
    local R = {}
    for i, d in ipairs(D.downloads) do
      R[i] = "\\astroDownload{" .. pair(d[1], lang) .. "}{\\url{" .. d[2] .. "}}{" .. pair(d[3], lang) .. "}{" .. pair(d[4], lang) .. "}"
    end
    return "\\astroDownloadsBegin " .. table.concat(R) .. "\\astroDownloadsEnd "
  end)
  A.datasource = guard(function(name, lang)
    return source(D.sets[trim(name)] or stop("Datensatz '" .. trim(name) .. "' gibt es nicht"), lang)
  end)
  A.datarows = guard(function(name, spec, lang)
    local m = K.parse(spec).map
    local T, s = D.open(trim(name), text(m.file), lang)
    m.first = m.first or (not m.sample and "10")
    local I = W.select(T, m)
    local C, head, fmt = {}, {}, {}
    for _, c in ipairs(items(text(m.columns) or table.concat(T.names, ",", 1, min(5, #T.names)))) do
      local f, n = W.column(T, c)
      local t, sym, u = D.column(s, n, lang)
      C[#C + 1] = f
      head[#head + 1] = t and (t .. (u and " (" .. u .. ")" or "")) or escape(n)
      fmt[#fmt + 1] = type(I[1] and f(I[1])) == "string" and "l" or "r"
    end
    local R = {}
    for r, i in ipairs(I) do
      local z = {}
      for k, f in ipairs(C) do
        local v = f(i)
        z[k] = type(v) == "number" and "$" .. (v == floor(v) and abs(v) < 1e6 and tostring(floor(v)) or abs(v) >= 1e-3 and abs(v) < 1e6 and (string.format("%.5g", v):gsub("%.", lang == "de" and "{,}" or ".")) or show(v, lang)) .. "$" or escape(v or "")
      end
      R[r] = table.concat(z, "&") .. "\\\\"
    end
    return "\\astroDataTableBegin{" .. table.concat(fmt) .. "}\\hline " .. table.concat(head, "&") .. "\\\\\\hline " .. table.concat(R) .. "\\astroDataTableEnd"
  end)

  ---------------------------------------------------------------------------
  -- Untersuchungen
  ---------------------------------------------------------------------------
  local colors = { "astro-blue", "astro-vermillion", "astro-green", "astro-orange", "astro-purple", "astro-sky" }
  local own = {}
  for _, k in ipairs(items("data,file,where,sort,first,sample,seed,x,y,column,group,groups,kind,log,fit,classes,reference,mark,labels,colors,"
    .. "show,gaps,width,height,title,axis,points,residuals,normalize,test,xlabel,ylabel,reverse,legend,cumulative,range,values,questions,text,turnoff,offset,band")) do own[k] = true end

  -- Gruppen: groups={Name=Bedingung oder {where=..,sort=..,first=..}, ..}, group=Spalte oder eine Gruppe
  local function split(T, m, lang)
    local base = { where = m.where, sort = m.sort, first = m.first, sample = m.sample, seed = m.seed }
    local R = {}
    if m.groups then
      for _, it in ipairs(K.parse(strip(m.groups)).order) do
        local v, o = text(it.v) or "", {}
        for k, x in pairs(base) do o[k] = x end
        local sub = K.parse(v).map
        local selecting
        for k in pairs(sub) do if W.keys[k] and sub[k] ~= true then selecting = true end end
        if selecting then
          for k in pairs(W.keys) do if sub[k] and k ~= "where" then o[k] = sub[k] end end
          v = text(sub.where) or ""
        end
        o.where = (text(m.where) or "") .. (m.where and v ~= "" and "," or "") .. v
        R[#R + 1] = { name = trim(it.k), I = W.select(T, o) }
      end
    elseif m.group then
      local f, B = W.column(T, m.group), {}
      for _, i in ipairs(W.select(T, base)) do
        local v = f(i)
        if v ~= nil then
          v = tostring(v)
          if not B[v] then B[v] = { name = v, I = {} } R[#R + 1] = B[v] end
          table.insert(B[v].I, i)
        end
      end
      table.sort(R, function(a, b) return #a.I > #b.I or #a.I == #b.I and a.name < b.name end)
      for i = #R, 7, -1 do R[i] = nil end
    else R[1] = { I = W.select(T, base) } end
    for _, g in ipairs(R) do if #g.I == 0 then stop("keine Daten" .. (g.name and " in der Gruppe '" .. g.name .. "'" or "") .. ": Bedingungen pruefen") end end
    return R
  end
  local function values(T, g, col)
    local f, V = W.column(T, col), {}
    for _, i in ipairs(g.I) do local v = f(i) if type(v) == "number" then V[#V + 1] = v end end
    return V
  end

  local function fitted(kind, X, Y, R)
    local r = S.regression(X, Y, kind)
    r.kind = kind
    return r
  end
  local function equation(r, lang)
    local c = r.c
    local function sg(x) return x < 0 and " - " or " + " end
    if r.kind == "power" then return "y = " .. show(c[1], lang) .. "\\cdot x^{" .. show(c[2], lang, 3) .. "}"
    elseif r.kind == "exponential" then return "y = " .. show(c[1], lang) .. "\\cdot 10^{" .. show(lg(c[2]), lang, 3) .. "\\,x}"
    elseif r.kind == "logarithmic" then return "y = " .. show(c[1], lang) .. sg(c[2]) .. show(abs(c[2]), lang) .. "\\ln x"
    elseif r.kind == "proportional" then return "y = " .. show(c[2], lang) .. "\\,x" end
    local s
    for i = #c, 1, -1 do
      local t = show(abs(c[i]), lang) .. (i == 1 and "" or i == 2 and "\\,x" or "\\,x^{" .. i - 1 .. "}")
      s = s and s .. sg(c[i]) .. t or (c[i] < 0 and "-" or "") .. t
    end
    return "y = " .. s
  end

  local function axisopts(m, lang, a, extra)
    local lx, ly = a.lx, a.ly
    local o = { "astro axis, width=" .. (text(m.width) or "11cm") .. ", height=" .. (text(m.height) or "7cm"), "xlabel={" .. (text(m.xlabel) or a.xlabel) .. "}", "ylabel={" .. (text(m.ylabel) or a.ylabel) .. "}" }
    if lx then o[#o + 1] = "xmode=log" end
    if ly then o[#o + 1] = "ymode=log" end
    if not ly and m.kind ~= "spectrum" then o[#o + 1] = "scaled y ticks=false, y tick label style={/pgf/number format/fixed}" end
    if lang == "de" then o[#o + 1] = "/pgf/number format/use comma" end
    o[#o + 1] = "/pgf/number format/1000 sep={}"
    local rev = text(m.reverse) or ""
    if rev:find("x") then o[#o + 1] = "x dir=reverse" end
    if rev:find("y") then o[#o + 1] = "y dir=reverse" end
    if extra then o[#o + 1] = extra end
    if a.legend then o[#o + 1] = "legend style={at={(0.5,0)}, yshift=-1.25cm, anchor=north, legend columns=3, /tikz/every even column/.append style={column sep=8pt}, font=\\footnotesize}" end
    if m.rest ~= "" then o[#o + 1] = m.rest end
    if m.axis then o[#o + 1] = strip(m.axis) end
    return "\\begin{axis}[" .. table.concat(o, ", ") .. "]"
  end
  local function logs(m)
    local s = text(m.log) or ""
    if s ~= "" and s ~= "x" and s ~= "y" and s ~= "xy" and s ~= "false" then stop("log=" .. s .. " unbekannt (x, y, xy)") end
    if s == "false" then s = "" end
    return s:find("x") ~= nil, s:find("y") ~= nil
  end
  local function coords(P, limit)
    local t, n, step = {}, #P, 1
    if limit and n > limit then step = n / limit end
    local k = 1.0
    while floor(k) <= n do local p = P[floor(k)] t[#t + 1] = "(" .. num(p[1]) .. "," .. num(p[2]) .. ")" k = k + step end
    return table.concat(t, " ")
  end
  local function bounds(P, lx, ly)
    local a, b, c, d = huge, -huge, huge, -huge
    for _, p in ipairs(P) do a, b, c, d = min(a, p[1]), max(b, p[1]), min(c, p[2]), max(d, p[2]) end
    return a, b, c, d
  end
  local function curve(f, a, b, lx)
    local t = {}
    for i = 0, 100 do
      local x = lx and 10 ^ (lg(a) + i / 100 * (lg(b) - lg(a))) or a + i / 100 * (b - a)
      local y = f(x)
      if y and y == y and abs(y) < huge then t[#t + 1] = { x, y } end
    end
    return t
  end

  local draw = {}
  -- Punkte (auch line = Linienzug), Anpassung, Vergleichsgerade, Residuen
  function draw.scatter(T, info, B, m, R, lang, a)
    local out, all = {}, {}
    local lx, ly = a.lx, a.ly
    local fx, nx = W.column(T, m.x or stop("x fehlt"))
    local fy, ny = W.column(T, m.y or stop("y fehlt"))
    a.xlabel, a.ylabel = D.label(info, nx, lang), D.label(info, ny, lang)
    local fl = m.labels and W.column(T, text(m.labels) or "name")
    a.legend = #B > 1 and text(m.legend) ~= "false"
    local limit = tonumber(text(m.points) or 3000)
    for k, g in ipairs(B) do
      g.P, g.X, g.Y = {}, {}, {}
      for _, i in ipairs(g.I) do
        local x, y = fx(i), fy(i)
        if type(x) == "number" and type(y) == "number" and (not lx or x > 0) and (not ly or y > 0) then
          g.P[#g.P + 1] = { x, y, i } g.X[#g.X + 1], g.Y[#g.Y + 1] = x, y all[#all + 1] = { x, y }
        end
      end
      if #g.P == 0 then stop("keine Wertepaare fuer x=" .. nx .. ", y=" .. ny) end
      g.n = #g.P
    end
    local kind = text(m.fit)
    if kind == "false" or kind == "none" then kind = nil end
    local perGroup = kind and #B > 1
    for k, g in ipairs(B) do if kind and #g.X > 2 then g.fit = fitted(kind, g.X, g.Y) end end
    R.fit = B[1].fit
    if m.residuals and m.residuals ~= "false" and kind then
      a.ylabel = L(lang, "Residuum", "residual") .. (ly and " ($\\lg y$)" or "")
      a.ly = false
      for _, g in ipairs(B) do for _, p in ipairs(g.P) do p[2] = ly and lg(p[2]) - lg(g.fit.f(p[1])) or p[2] - g.fit.f(p[1]) end end
      out[#out + 1] = "\\draw[astro study guide] ({rel axis cs:0,0}|-{axis cs:" .. num(B[1].P[1][1]) .. ",0}) -- ({rel axis cs:1,0}|-{axis cs:" .. num(B[1].P[1][1]) .. ",0});"
      ly, kind = false, nil
    end
    local x1, x2 = bounds(all)
    for k, g in ipairs(B) do
      local line = m.kind == "line"
      if line then table.sort(g.P, function(p, q) return p[1] < q[1] end) end
      local size = #g.P > 1500 and "0.35pt" or #g.P > 300 and "0.7pt" or "1.6pt"
      out[#out + 1] = "\\addplot[" .. (line and "astro study line" or "astro study point, mark size=" .. size) .. ", color=" .. R.color(k) .. "] coordinates {" .. coords(g.P, limit) .. "};"
      if a.legend then out[#out + 1] = "\\addlegendimage{astro study legend, color=" .. R.color(k) .. "}" end
      if a.legend then out[#out] = nil out[#out + 1] = "\\addlegendentry{" .. escape(g.name) .. "}" end
      if fl then for _, p in ipairs(g.P) do local t = fl(p[3]) if t then out[#out + 1] = "\\node[astro study label] at (axis cs:" .. num(p[1]) .. "," .. num(p[2]) .. ") {" .. escape(tostring(t)) .. "};" end end end
    end
    if kind then
      for k, g in ipairs(B) do
        if g.fit then
          local u, v = bounds(g.P)
          out[#out + 1] = "\\addplot[astro study fit, color=" .. (perGroup and R.color(k) or "astro-vermillion") .. ", forget plot] coordinates {" .. coords(curve(g.fit.f, u, v, lx)) .. "};"
        end
      end
    end
    if m.reference and not (m.residuals and m.residuals ~= "false") then
      for _, r in ipairs(items(strip(m.reference))) do
        local f = W.column({ names = { "x" }, cols = { x = setmetatable({}, { __index = function(_, i) return i end }) }, n = 0 }, r)
        out[#out + 1] = "\\addplot[astro study reference, forget plot] coordinates {" .. coords(curve(f, x1, x2, lx)) .. "};"
      end
    end
    return out
  end
  draw.line = draw.scatter

  -- Haeufigkeiten; cumulative: Anzahl der Werte bis x; bei log=y mit Ausgleichsgerade
  function draw.histogram(T, info, B, m, R, lang, a)
    local out = {}
    local col = m.column or m.x or stop("column fehlt")
    local _, name = W.column(T, col)
    a.xlabel = D.label(info, name, lang)
    a.legend = #B > 1 and text(m.legend) ~= "false"
    local all = {}
    for _, g in ipairs(B) do g.X = values(T, g, col) g.n = #g.X if g.n == 0 then stop("keine Zahlen in der Spalte " .. name) end for _, x in ipairs(g.X) do all[#all + 1] = x end end
    if a.lx then for i = #all, 1, -1 do if all[i] <= 0 then table.remove(all, i) end end end
    local rel = m.normalize and m.normalize ~= "false"
    a.ylabel = m.cumulative and L(lang, "Anzahl bis $x$", "number up to $x$") or rel and L(lang, "relative Häufigkeit", "relative frequency") or L(lang, "Anzahl", "number")
    local lo, hi = huge, -huge
    if m.range then
      local u, v = strip(m.range):match("^(.-)%.%.(.-)$")
      lo, hi = tonumber(u) or stop("range={a..b}"), tonumber(v) or stop("range={a..b}")
    else for _, x in ipairs(all) do lo, hi = min(lo, x), max(hi, x) end end
    if m.cumulative then
      for k, g in ipairs(B) do
        table.sort(g.X)
        local P = {}
        for i, x in ipairs(g.X) do if g.X[i + 1] ~= x then P[#P + 1] = { x, i } end end
        out[#out + 1] = "\\addplot[astro study step, color=" .. R.color(k) .. "] coordinates {" .. coords(P, 1500) .. "};"
        if a.legend then out[#out + 1] = "\\addlegendentry{" .. escape(g.name) .. "}" end
        if m.fit then
          -- Gerade an gleichmaessig verteilte Stellen, damit volle Klassen nicht staerker zaehlen
          local X, Y = {}, {}
          for j = 0, 20 do
            local x, h = lo + (hi - lo) * j / 20, 0
            for i, v in ipairs(g.X) do if v <= x then h = i end end
            if h > 0 then X[#X + 1], Y[#Y + 1] = x, h end
          end
          g.fit = fitted(text(m.fit) or "exponential", X, Y)
          R.fit = R.fit or g.fit
          out[#out + 1] = "\\addplot[astro study fit, forget plot] coordinates {" .. coords(curve(g.fit.f, lo, min(g.X[#g.X], hi + (hi - lo)), a.lx)) .. "};"
        end
      end
      return out
    end
    local E = {}
    local c = text(m.classes)
    if c and c:find(",") then for i, v in ipairs(items(c)) do E[i] = tonumber(v) or stop("classes: Zahlen erwartet") end
    else
      local s = S.new((function() local V = {} for i, x in ipairs(all) do V[i] = a.lx and lg(x) or x end return V end)())
      if m.range and not a.lx then local n = tonumber(c) or 20 for i = 0, n do E[i + 1] = lo + (hi - lo) * i / n end
      else E = S.edges(s, { count = tonumber(c) or min(40, max(8, floor(2 * (#all) ^ (1 / 3) + 0.5))) }) end
      if a.lx then for i, e in ipairs(E) do E[i] = 10 ^ e end end
    end
    R.classes = {}
    for k, g in ipairs(B) do
      local H1 = {}
      for i = 1, #E - 1 do H1[i] = 0 end
      for _, x in ipairs(g.X) do
        for i = 1, #E - 1 do if x >= E[i] and (x < E[i + 1] or i == #E - 1 and x == E[i + 1]) then H1[i] = H1[i] + 1 break end end
      end
      local P = {}
      for i = 1, #E - 1 do P[i] = { E[i], rel and H1[i] / g.n or H1[i] } end
      P[#E] = { E[#E], P[#E - 1][2] }
      R.classes[k] = H1
      if a.ly then for i = 1, #P do if P[i][2] == 0 then P[i][2] = 0.5 / (rel and g.n or 1) end end end
      out[#out + 1] = "\\addplot[area legend, astro study bar" .. (#B > 1 and ", fill opacity=0.4" or "") .. ", color=" .. R.color(k) .. ", fill=" .. R.color(k) .. "] coordinates {" .. coords(P) .. "} \\closedcycle;"
      if a.legend then out[#out + 1] = "\\addlegendentry{" .. escape(g.name) .. "}" end
    end
    a.extra = not a.ly and "ymin=0" or nil
    return out
  end

  function draw.boxplot(T, info, B, m, R, lang, a)
    local out, ticks, names = {}, {}, {}
    local col = m.column or m.x or stop("column fehlt")
    local _, name = W.column(T, col)
    a.xlabel, a.ylabel = D.label(info, name, lang), ""
    for k, g in ipairs(B) do
      g.X = values(T, g, col)
      if a.lx then for i = #g.X, 1, -1 do if g.X[i] <= 0 then table.remove(g.X, i) end end end
      g.n = #g.X
      if g.n == 0 then stop("keine Zahlen in der Spalte " .. name) end
      local s = S.new(g.X)
      local q1, q2, q3 = s:quartiles("rank")
      local y = #B + 1 - k
      local function at(x, d) return "(axis cs:" .. num(x) .. "," .. num(y + d) .. ")" end
      out[#out + 1] = "\\draw[astro study whisker] " .. at(s.min, 0) .. " -- " .. at(q1, 0) .. " " .. at(q3, 0) .. " -- " .. at(s.max, 0) .. " " .. at(s.min, -0.15) .. " -- " .. at(s.min, 0.15) .. " " .. at(s.max, -0.15) .. " -- " .. at(s.max, 0.15) .. ";"
      out[#out + 1] = "\\draw[astro study box, fill=" .. R.color(k) .. "!45] " .. at(q1, -0.3) .. " rectangle " .. at(q3, 0.3) .. ";\\draw[astro study median] " .. at(q2, -0.3) .. " -- " .. at(q2, 0.3) .. ";"
      out[#out + 1] = "\\addplot[draw=none, mark=none, forget plot] coordinates {(" .. num(s.min) .. "," .. y .. ") (" .. num(s.max) .. "," .. y .. ")};"
      ticks[k], names[k] = tostring(y), "{" .. escape(g.name or "") .. "}"
    end
    a.extra = "ymin=0.4, ymax=" .. #B + 0.6 .. ", ytick={" .. table.concat(ticks, ",") .. "}, yticklabels={" .. table.concat(names, ",") .. "}, clip=false"
    return out
  end

  -- Anzahlen der Auspraegungen eines Merkmals
  function draw.bars(T, info, B, m, R, lang, a)
    local f, name = W.column(T, m.column or m.x or stop("column fehlt"))
    local C, O = {}, {}
    for _, i in ipairs(B[1].I) do local v = f(i) if v ~= nil then v = tostring(v) if not C[v] then C[v] = 0 O[#O + 1] = v end C[v] = C[v] + 1 end end
    table.sort(O, function(p, q) return C[p] > C[q] or C[p] == C[q] and p < q end)
    local k = tonumber(text(m.classes) or 8)
    local P, names, n = {}, {}, 0
    for i, v in ipairs(O) do n = n + C[v] if i <= k then P[i] = "(" .. i .. "," .. C[v] .. ")" names[i] = "{" .. escape(v) .. "}" end end
    B[1].n, R.counts, R.order = n, C, O
    a.xlabel, a.ylabel = D.label(info, name, lang), L(lang, "Anzahl", "number")
    local t = {}
    for i = 1, #P do t[i] = i end
    a.extra = "ybar, bar width=0.65cm, enlarge x limits={abs=0.6cm}, " .. (a.ly and "" or "ymin=0, ") .. "xtick={" .. table.concat(t, ",") .. "}, xticklabels={" .. table.concat(names, ",") .. "}, x tick label style={rotate=30, anchor=north east}, nodes near coords, nodes near coords style={font=\\scriptsize}"
    return { "\\addplot[fill=" .. R.color(1) .. "!60, draw=" .. R.color(1) .. "] coordinates {" .. table.concat(P, " ") .. "};" }
  end

  -- Spektren: y = eine oder mehrere Spalten, untereinander versetzt; band = Farbband aus den Messwerten
  function draw.spectrum(T, info, B, m, R, lang, a)
    local RA = require("hhgym-lux-calc-radiation")
    local out = {}
    local fx, nx = W.column(T, m.x or "wavelength")
    local ys = items(strip(m.y or T.names[2]))
    local off = tonumber(text(m.offset) or (#ys > 1 and 1.1 or 0)) or stop("offset braucht eine Zahl")
    a.xlabel = D.label(info, nx, lang)
    a.ylabel = #ys > 1 and L(lang, "Fluss (jeweils Maximum 1, versetzt)", "flux (maximum 1 each, shifted)") or D.label(info, trim(ys[1]), lang)
    local lo, hi = -huge, huge
    if m.range then
      local u, v = strip(m.range):match("^(.-)%.%.(.-)$")
      lo, hi = tonumber(u) or stop("range={a..b}"), tonumber(v) or stop("range={a..b}")
    end
    B[1].S = {}
    local x1, x2, limit = huge, -huge, tonumber(text(m.points) or 2500)
    for k, c in ipairs(ys) do
      local f, name = W.column(T, c)
      local P, top = {}, 0
      for _, i in ipairs(B[1].I) do
        local x, y = fx(i), f(i)
        if type(x) == "number" and type(y) == "number" and x >= lo and x <= hi then P[#P + 1] = { x, y } top = max(top, y) x1, x2 = min(x1, x), max(x2, x) end
      end
      if #P < 2 then stop("Spektrum " .. name .. ": keine Werte") end
      B[1].S[k], B[1].n = { name = name, P = P, top = top }, #P
      local shift = (#ys - k) * off
      -- hoechstens limit Punkte: in jedem Stueck kleinster und groesster Wert, damit schmale Linien bleiben
      local Q, w = {}, max(1, math.ceil(2 * #P / limit))
      for i = 1, #P, w do
        local p, q = P[i], P[i]
        for j = i, min(#P, i + w - 1) do if P[j][2] < p[2] then p = P[j] end if P[j][2] > q[2] then q = P[j] end end
        if p[1] > q[1] then p, q = q, p end
        Q[#Q + 1] = p
        if q ~= p then Q[#Q + 1] = q end
      end
      local g = {}
      for i, p in ipairs(Q) do g[i] = { p[1], (#ys > 1 and p[2] / top or p[2]) + shift } end
      out[#out + 1] = "\\addplot[astro study spectrum, color=" .. R.color(k) .. "] coordinates {" .. coords(g) .. "};"
      if #ys > 1 then
        local t = #name > 2 and D.column(info, name, lang) or name
        out[#out + 1] = "\\node[astro study spectrum label, text=" .. R.color(k) .. "] at (axis cs:" .. num(g[#g][1]) .. "," .. num(g[#g][2]) .. ") {" .. escape(t or name) .. "};"
      end
    end
    a.extra = "enlarge x limits=false, clip mode=individual" .. (#ys > 1 and ", ytick=\\empty, ymin=0" or ", ymin=0")
    a.span = x2 - x1
    if m.band and m.band ~= "false" then
      -- Farbstreifen ueber dem Diagramm: Helligkeit = Messwert durch gleitendes Kontinuum
      local P = B[1].S[1].P
      local u, v = max(380, x1), min(750, x2)
      if v > u then
        local n, N = 370, {}
        local j = 1
        for i = 0, n - 1 do
          local p, q, low = u + i * (v - u) / n, u + (i + 1) * (v - u) / n, nil
          while j <= #P and P[j][1] < p do j = j + 1 end
          local e = j
          while e <= #P and P[e][1] < q do low = min(low or huge, P[e][2]) e = e + 1 end
          N[i] = low or N[i - 1] or 0
        end
        for i = 0, n - 1 do
          local c = 0
          for t = max(0, i - 12), min(n - 1, i + 12) do c = max(c, N[t]) end
          local cr, cg, cb = RA.wl_rgb(u + (i + 0.5) * (v - u) / n)
          local h = c > 0 and N[i] / c or 0
          local function at(x, y) return "({axis cs:" .. num(x) .. ",0}|-{rel axis cs:0," .. y .. "})" end
          out[#out + 1] = "\\fill[color=" .. RA.rgbspec(cr * h, cg * h, cb * h) .. "] " .. at(u + i * (v - u) / n, "1.03") .. " rectangle " .. at(u + (i + 1.03) * (v - u) / n, "1.13") .. ";"
        end
        a.markshift = "1.13"
      end
    end
    return out
  end

  local ready
  A.study = guard(function(name, spec, lang, solutions, what)
    ready = ready or require("hhgym-astro-calc-studies")
    name = trim(name)
    local study = name ~= "" and (ready[name] or stop("Untersuchung '" .. name .. "' gibt es nicht (vorhanden: " .. table.concat(ready.order, ", ") .. ")")) or {}
    -- Optionen: eigene ueber den Vorgaben
    local m, rest, changed = {}, {}, false
    for _, it in ipairs(K.parse(pair(study.options, lang) or "").order) do m[it.k] = it.v == nil and true or it.v end
    for _, it in ipairs(K.parse(spec).order) do
      if own[it.k] then
        local v = it.v == nil and true or it.v
        if (it.k == "data" or it.k == "x" or it.k == "y" or it.k == "column" or it.k == "kind") and text(m[it.k]) ~= text(v) then changed = true end
        if it.k == "where" and m.where and v ~= true then v = strip(m.where) .. "," .. strip(v) end
        if it.k == "group" then m.groups = nil elseif it.k == "groups" then m.group = nil end
        m[it.k] = v
      else rest[#rest + 1] = it.raw end
    end
    m.rest = table.concat(rest, ",")
    local T, info
    if m.data then T, info = D.open(text(m.data), text(m.file), lang)
    elseif m.file then
      local e
      T, e = G.readcsv(text(m.file), {})
      if not T then stop(e) end
    else stop("data=Datensatz oder file=Datei fehlt") end
    m.kind = text(m.kind) or (m.y and "scatter" or "histogram")
    if not draw[m.kind] then stop("kind=" .. m.kind .. " unbekannt (scatter, line, histogram, boxplot, bars, spectrum)") end
    local C = m.colors and items(strip(m.colors)) or colors
    local R = { color = function(k) return trim(C[(k - 1) % #C + 1]) end, lang = lang, m = m, T = T, info = info }
    local B = split(T, m, lang)
    R.B = B
    local a = {}
    a.lx, a.ly = logs(m)
    local plot = draw[m.kind](T, info, B, m, R, lang, a)
    R.plot, R.axis = plot, a
    R.curve = function(P, style) plot[#plot + 1] = "\\addplot[" .. style .. ", forget plot] coordinates {" .. coords(P) .. "};" end
    if study.compute and not changed then study.compute(R, { S = S, W = W, D = D, lg = lg }) end
    -- senkrechte Marken mark={3.3={5:2}, ..}
    if m.mark then
      a.extra = (a.extra and a.extra .. ", " or "") .. "clip mode=individual"
      local M = K.parse(strip(m.mark)).order
      for i, it in ipairs(M) do
        local x = tonumber(it.k) or stop("mark braucht Stellen wie 2.5=Text")
        -- dicht stehende Marken in Spektren: Beschriftungen nach aussen ziehen
        local side = ""
        local function close(j) local y = M[j] and tonumber(M[j].k) return y and a.span and abs(y - x) < 0.045 * a.span end
        if close(i + 1) and not close(i - 1) then side = ", anchor=south east, inner xsep=0pt" elseif close(i - 1) and not close(i + 1) then side = ", anchor=south west, inner xsep=0pt" end
        plot[#plot + 1] = "\\draw[astro study mark] ({axis cs:" .. num(x) .. (a.ly and ",1" or ",0") .. "}|-{rel axis cs:0,0}) -- ({axis cs:" .. num(x) .. (a.ly and ",1" or ",0") .. "}|-{rel axis cs:0," .. (a.markshift or "1") .. "}) node[astro study mark label" .. side .. "] {" .. (text(it.v) or "") .. "};"
      end
    end
    -- Kennzahlen: { {Text, Formel}, ... }
    local V = {}
    local function add(t, v) V[#V + 1] = { t, v } end
    if study.values and not changed then study.values(R, function(de, en, v, d) add(L(lang, de, en), type(v) == "number" and show(v, lang, d) or v) end, lang, show)
    else
      for _, g in ipairs(B) do
        local pre = g.name and escape(g.name) .. ": " or ""
        add(pre .. L(lang, "Anzahl", "number"), show(g.n, lang))
        if g.fit then
          add(pre .. L(lang, "Ausgleichskurve", "fitted curve"), equation(g.fit, lang))
          if not m.cumulative then
            local lx, ly = logs(m)
            local X, Y = {}, {}
            for i, x in ipairs(g.X) do X[i], Y[i] = lx and lg(x) or x, ly and lg(g.Y[i]) or g.Y[i] end
            add(pre .. L(lang, "Korrelation", "correlation") .. ((lx or ly) and L(lang, " (logarithmiert)", " (of the logarithms)") or ""), show(S.pair(X, Y).r, lang, 3))
          end
        elseif g.X and not g.Y and #g.X > 0 then
          local s = S.new(g.X)
          local _, q = s:quartiles("rank")
          add(pre .. L(lang, "Median", "median"), show(q, lang))
          if m.kind == "histogram" then add(pre .. L(lang, "Mittelwert", "mean"), show(s.mean, lang)) end
        end
      end
    end
    local test = text(m.test)
    if test then
      if #B ~= 2 or not B[1].X or B[1].Y then stop("test braucht zwei Gruppen und eine Spalte (column)") end
      local t = require("hhgym-cas-samples").test(test, { B[1].X, B[2].X }, {})
      add(L(lang, "Testgröße (", "test statistic (") .. test .. ")", show(t.x, lang))
      add(L(lang, "$p$-Wert", "$p$ value"), t.pvalue < 1e-6 and "< 10^{-6}" or show(t.pvalue, lang))
      R.test = t
    end
    if what then                              -- \astroStudyValue: Kennzahl als Zahl
      what = trim(what)
      local f = R.fit
      local v
      if what == "slope" then v = f and (f.kind == "exponential" and lg(f.c[2]) or f.c[2])
      elseif what == "intercept" then v = f and f.c[1]
      elseif what == "n" then v = B[1].n
      elseif what == "p" then v = R.test and R.test.pvalue
      elseif what == "median" or what == "mean" then
        local s = B[1].X and S.new(B[1].X)
        if s then v = s.mean if what == "median" then _, v = s:quartiles("rank") end end
      elseif R.results then v = R.results[what] end
      if not v then stop("Kennzahl '" .. what .. "' gibt es bei dieser Untersuchung nicht") end
      return "\\ensuremath{" .. show(v, lang) .. "}"
    end
    -- Ausgabe
    local parts, out, on = items(text(m.show) or "plot,values,text,source"), {}, {}
    for _, p in ipairs(parts) do
      p = trim(p)
      if p == "worksheet" then on.plot, on.values, on.questions, on.source, on.gaps = true, true, true, true, true
      elseif p == "all" then on.plot, on.values, on.text, on.questions, on.source = true, true, true, true, true
      elseif p == "plot" or p == "values" or p == "text" or p == "questions" or p == "source" then on[p] = true
      else stop("show=" .. p .. " unbekannt (plot, values, text, questions, source, worksheet, all)") end
    end
    if m.gaps ~= nil then on.gaps = m.gaps ~= "false" end
    local title = text(m.title) or (m.title ~= "false" and pair(study.title, lang))
    if title and title ~= "false" and #parts > 1 or on.gaps and title and title ~= "false" then out[#out + 1] = "\\astroStudyTitle{" .. title .. "}" end
    if on.plot then
      if not info then info = { columns = {} } end
      local cycle = "\\begin{tikzpicture}" .. axisopts(m, lang, a, a.extra) .. table.concat(plot) .. "\\end{axis}\\end{tikzpicture}"
      out[#out + 1] = #parts == 1 and not on.gaps and cycle or "\\astroStudyPlot{" .. cycle .. "}"
    end
    if on.values and #V > 0 then
      local t = {}
      for i, v in ipairs(V) do t[i] = "\\astroStudyRow{" .. v[1] .. "}{" .. (on.gaps and "\\astroStudyGap{" .. v[2] .. "}" or "$" .. v[2] .. "$") .. "}" end
      out[#out + 1] = "\\astroStudyValues{" .. table.concat(t) .. "}"
    end
    if on.text then
      local t = text(m.text) or not changed and study.text and pair(study.text, lang)
      if type(t) == "function" then t = t(R, function(x, d) return "$" .. show(x, lang, d) .. "$" end) end
      if t then out[#out + 1] = "\\astroStudyText{" .. t .. "}" end
    end
    if on.questions then
      local Q = {}
      if m.questions and m.questions ~= true then for _, q in ipairs(items(strip(m.questions))) do Q[#Q + 1] = { strip(trim(q)) } end
      elseif not changed then Q = study.questions and pair(study.questions, lang) or {} end
      local t = {}
      for i, q in ipairs(Q) do t[i] = "\\astroStudyQuestion{" .. q[1] .. "}{" .. (solutions and q[2] or "") .. "}" end
      if #t > 0 then out[#out + 1] = "\\astroStudyQuestions{" .. table.concat(t) .. "}" end
    end
    if on.source and info and info.source then out[#out + 1] = "\\astroStudySource{" .. source(info, lang) .. "}" end
    return table.concat(out)
  end)
  A.studies = guard(function(lang)
    ready = ready or require("hhgym-astro-calc-studies")
    local t = {}
    for i, n in ipairs(ready.order) do t[i] = "\\astroStudyName{" .. n .. "}{" .. pair(ready[n].title, lang) .. "}{" .. (K.parse(pair(ready[n].options, lang)).map.data or "") .. "}" end
    return "\\astroDataTableBegin{lp{0.5\\linewidth}l}\\astroStudyHead{" .. L(lang, "Name}{Frage}{Daten}", "Name}{Question}{Data}") .. table.concat(t) .. "\\astroDataTableEnd"
  end)
end
