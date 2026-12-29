-- hhgym-sets-upset.lua -- Bibliothek upset: Schnittgroessen vieler Mengen als Balken
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Rechnung: hhgym-sets-calc-upset.lua
local X = {}
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local U = require("hhgym-sets-calc-upset")
local warn = K.warner("hhgym-sets")
local R = D.reader("hhgym-sets")
local floor, max, min = math.floor, math.max, math.min

local known = D.set("counts;file;columns;separator;names;sort;sort sets;min;n;degree;empty;none;percent;total;numbers;sizes;" ..
  "axis;height;size width;name width;spacing;row spacing;highlight;title;size title;solution;blank;hide")
local function text(v) return v and v ~= true and K.stripbraces(v) or nil end
local function data(m, src)
  local d, err
  if text(m.file) then d, err = U.file(text(m.file), { columns = text(m.columns), sep = text(m.separator) })
  else d, err = U.read(src, text(m.counts)) end
  if not d then warn("setsUpset: " .. err) return end
  for _, n in ipairs(d.notes) do warn("setsUpset: " .. n) end
  return d
end
-- schoene Teilung der Achse
local function step(top)
  local p = 10 ^ floor(math.log(top / 4, 10) + 1e-9)
  for _, k in ipairs({ 1, 2, 5, 10 }) do if top / (k * p) <= 5 then return max(1, k * p) end end
  return 10 * p
end
local function label(n, given)      -- einzelne Buchstaben als Formel, Woerter als Text
  if given then return given end
  if n:match("^%a$") or n:match("^%a_") or n:match("^\\") then return "$" .. n .. "$" end
  return (n:gsub("[_%%#&]", "\\%0"))
end
local function length(s) return utf8.len((s:gsub("\\%a+", "x"):gsub("[${}\\]", ""))) or #s end
-- hervorgehobene Spalten: "A&B" genau diese Mengen, sonst ein Mengenausdruck
local function marked(d, s)
  local tests = {}
  for _, e in ipairs(K.splittop(K.stripbraces(s))) do
    e = K.trim(K.stripbraces(K.trim(e)))
    local t, err
    if e == "none" then t = function(m) return m == 0 end
    elseif e:find("&") then
      local k
      k, err = U.mask(d, e)
      if k then t = function(m) return m == k end end
    elseif e ~= "" then t, err = U.expr(d, e) end
    if t then tests[#tests + 1] = t elseif e ~= "" then warn("setsUpset: highlight={" .. e .. "}: " .. tostring(err)) end
  end
  return function(m) for _, t in ipairs(tests) do if t(m) then return true end end return false end
end

local function draw(q, out)
  local m, rest = D.split(q.opts, known)
  local d = data(m, q.args[1])
  if not d then return end
  local en = q.args[3] == "en"
  local empty = K.bool(m.blank, false) or K.bool(m.solution, false) and not q.solutions
  local hide = text(m.hide) or "all"
  if hide ~= "all" and hide ~= "bars" and hide ~= "matrix" then warn("setsUpset: hide=" .. hide .. ": all, bars oder matrix"); hide = "all" end
  local nobars, nodots = empty and hide ~= "matrix", empty and hide ~= "bars"
  local how = text(m.sort) or "size"
  if not ({ size = 1, degree = 1, sets = 1 })[how] then warn("setsUpset: sort=" .. how .. ": size, degree oder sets"); how = "size" end
  local hs = text(m["sort sets"]) or "input"
  if not ({ size = 1, input = 1, name = 1 })[hs] then warn("setsUpset: sort sets=" .. hs .. ": input, size oder name"); hs = "input" end
  local order = U.order(d, hs)
  local o = { sort = how, min = R.num(m.min, nil), n = m.n and floor(R.num(m.n, 40)), empty = K.bool(m.empty, false), none = K.bool(m.none, true) }
  if o.empty and #d.names > 6 then warn("setsUpset: empty nur bis sechs Mengen"); o.empty = false end
  if text(m.degree) then
    local a, b = text(m.degree):match("^%s*(%d+)%s*%-%s*(%d+)%s*$")
    a = a or text(m.degree):match("^%s*(%d+)%s*$")
    if a then o.degree = { tonumber(a), tonumber(b or a) } else warn("setsUpset: degree=2 oder degree=2-3") end
  end
  local C, left = U.columns(d, o, order)
  if #C == 0 then warn("setsUpset: keine Schnitte zu zeichnen") return end
  if left > 0 then warn("setsUpset: " .. left .. " kleinere Schnitte nicht gezeichnet (n=" .. o.n .. ")") end
  local N, h = #d.names, R.num(m["row spacing"], 0.5)
  local H = R.num(m.height, 3)
  local total = U.total(d)
  local percent = K.bool(m.percent, false)
  local axis, numbers = K.bool(m.axis, true), K.bool(m.numbers, true)
  -- ueber den Saeulen steht das Prozentzeichen nur ohne Achse
  local function value(v, column)
    if percent then return "$\\setsupsetnum{" .. K.fmt(total > 0 and 100 * v / total or 0, 4) .. "}" .. (column and axis and "" or "\\,\\%") .. "$" end
    return "$\\setsupsetnum{" .. K.fmt(v, 4) .. "}$"
  end
  local hit = text(m.highlight) and not empty and marked(d, m.highlight) or function() return false end
  local names, given = {}, text(m.names) and K.splittop(text(m.names)) or {}
  local wide = 0
  for i = 1, N do
    names[i] = label(d.names[i], given[i] and K.trim(K.stripbraces(K.trim(given[i]))))
    wide = max(wide, length(names[i]))
  end
  local top = 0
  for _, c in ipairs(C) do top = max(top, d.cell[c] or 0) end
  if top == 0 then top = 1 end
  if nobars then top = top + 1 end                 -- die Achse verraet die groesste Saeule nicht
  local digits = percent and (axis and 4 or 6) or #K.fmt(top, 4) + (top >= 1000 and 1 or 0)
  local w = R.num(m.spacing, max(0.52, numbers and 0.15 * digits + 0.12 or 0))
  local nw = R.num(m["name width"], 0.185 * wide + 0.4)
  out:emit("\\providecommand\\setsupsetnum[1]{\\pgfmathprintnumber[fixed,precision=1]{#1}}%")
  out:open(rest)
  local function x(j) return (j - 0.5) * w end
  local function y(r) return -(r - 0.5) * h - 0.1 end
  local W = #C * w
  -- Zeilen, dann Balken der Schnitte
  for r = 1, N do if r % 2 == 1 then out:rect("sets upset row", -nw, y(r) - h / 2, W, y(r) + h / 2) end end
  if axis then
    local st = step(percent and total > 0 and 100 * top / total or top)
    local unit = percent and total > 0 and total / 100 or 1
    local v = 0
    while v * unit <= top + 1e-9 do
      local yy = v * unit / top * H
      if v > 0 then out:line("sets upset grid", { 0, yy }, { W, yy }) end
      out:line("sets upset axis", { -0.08, yy }, { 0, yy })
      out:node("sets upset number,anchor=east", { -0.1, yy }, "$\\setsupsetnum{" .. K.fmt(v, 4) .. "}$")
      v = v + st
    end
    out:line("sets upset axis", { 0, 0 }, { 0, H + 0.15 })
    local t = m.title == nil and (percent and (en and "share in \\%" or "Anteil in \\%") or en and "number" or "Anzahl") or text(m.title)
    if t then out:node("sets upset title,anchor=south,rotate=90", { -0.4 - 0.14 * (percent and 2 or digits), H / 2 }, t) end
  end
  out:line("sets upset axis", { 0, 0 }, { W, 0 })
  for j, c in ipairs(C) do
    local v = d.cell[c] or 0
    if not nobars then
      local yy = v / top * H
      if v > 0 then out:rect("sets upset bar" .. (hit(c) and ",sets upset highlight" or ""), x(j) - 0.32 * w, 0, x(j) + 0.32 * w, yy) end
      if numbers then out:node("sets upset number,anchor=south", { x(j), yy }, value(v, true)) end
    end
  end
  out:track(W, H + 0.3)
  out:emit(("\\path (%s,%s);%%bounds"):format(K.fmt(-nw), K.fmt(y(N) - h / 2)))
  -- Punkte
  for j, c in ipairs(C) do
    local a, b
    for r, i in ipairs(order) do if c >> (i - 1) & 1 == 1 then a = a or r; b = r end end
    local s = hit(c)
    if a and b > a and not nodots then out:line("sets upset line" .. (s and ",sets upset highlight line" or ""), { x(j), y(a) }, { x(j), y(b) }) end
    for r, i in ipairs(order) do
      local on = c >> (i - 1) & 1 == 1
      out:node(nodots and "sets upset blank dot" or on and "sets upset dot" .. (s and ",sets upset highlight dot" or "") or "sets upset empty dot", { x(j), y(r) })
    end
  end
  -- Namen und Groessen der Mengen
  for r, i in ipairs(order) do out:node("sets upset name,anchor=east", { -0.12, y(r) }, names[i]) end
  if K.bool(m.sizes, true) then
    local B, big = R.num(m["size width"], 2), 0
    for i = 1, N do big = max(big, U.size(d, i)) end
    if big == 0 then big = 1 end
    for r, i in ipairs(order) do
      local s = U.size(d, i)
      if not nobars then
        local l = s / big * B
        if s > 0 then out:rect("sets upset set bar", -nw - l, y(r) - 0.3 * h, -nw, y(r) + 0.3 * h) end
        -- Anteil der hervorgehobenen Schnitte
        local part = U.total(d, function(c) return c >> (i - 1) & 1 == 1 and hit(c) end)
        if part > 0 then out:rect("sets upset highlight", -nw - part / big * B, y(r) - 0.3 * h, -nw, y(r) + 0.3 * h) end
        if numbers then out:node("sets upset number,anchor=east", { -nw - l, y(r) }, value(s)) end
      else out:node("sets upset number,anchor=east", { -nw, y(r) }, "\\underline{\\hbox to 2em{\\vphantom{0}\\hfil}}") end
    end
    if not nobars then
      out:line("sets upset axis", { -nw, y(1) + h / 2 }, { -nw, y(N) - h / 2 })
      local t = m["size title"] == nil and (en and "size of the set" or "Größe der Menge") or text(m["size title"])
      if t then out:node("sets upset title,anchor=north", { -nw - B / 2, y(N) - h / 2 }, t) end
    end
  end
  if K.bool(m.total, false) and not empty then
    out:node("sets upset title,anchor=north", { W / 2, y(N) - h / 2 }, "$" .. (en and "N" or "n") .. "=\\setsupsetnum{" .. K.fmt(total, 4) .. "}$")
  end
  out:close()
end

function X.value(src, expr, opts)
  local m = K.parse(opts).map
  local d = data(m, src)
  if not d then return "\\textbf{??}" end
  local t, err
  expr = K.trim(expr)
  if expr == "all" then t = function() return true end
  elseif expr == "none" then t = function(c) return c == 0 end
  elseif expr:find("&") then
    local k
    k, err = U.mask(d, expr)
    t = k and function(c) return c == k end
  else t, err = U.expr(d, expr) end
  if not t then warn("setsUpsetValue: '" .. expr .. "': " .. tostring(err)) return "\\textbf{??}" end
  local v, all = U.total(d, t), U.total(d)
  if K.bool(m.percent, false) then return "\\setsnum{" .. K.fmt(all > 0 and 100 * v / all or 0, 4) .. "}\\,\\%" end
  return "\\setsnum{" .. K.fmt(v, 6) .. "}"
end

function X.run(q)
  local out = D.output("sets")
  local ok, err = xpcall(function() draw(q, out) end, debug.traceback)
  if not ok then warn("interner Fehler bei " .. q.cmd .. ": " .. tostring(err)); out = D.output("sets") end
  out:write(q)
end
return X
