-- hhgym-logic-karnaugh.lua -- Karnaugh-Tafel (Bibliothek karnaugh)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local K = require("hhgym-base")
local L = require("hhgym-base-logic")
local fmt = K.fmt

local gray = { [0] = { 0 }, { 0, 1 }, { 0, 1, 3, 2 } }
local function binary(x, k) local s = "" for i = k - 1, 0, -1 do s = s .. ((x >> i) & 1) end return s end

return function(q, out, M)
  local e = q.expr
  local m, rest = M.options(q)
  local style = function(s) return (s:gsub("%f[%w]logic ", q.prefix .. " ")) end
  local names = M.variables(m, { e })
  local n = #names
  if n < 1 or n > 6 then M.warn("Karnaugh-Tafel: 1 bis 6 Variablen, hier " .. n .. " (fuer mehr gibt es das Paket tikz-karnaugh)") return end
  local t = M.read(e, names, m.implicit)
  if not t then return end
  local f = M.free(m, names)
  local tex = M.shown(m, names)
  local h = K.eval(m.size or "0.8") or 0.8
  local nl = math.max(0, n - 4)           -- Variablen der Teiltafeln
  local nr = (n - nl) // 2                -- Variablen der Zeilen
  local nc = n - nl - nr
  local rows, cols = gray[nr], gray[nc]
  local w, H = #cols * h, #rows * h
  local hide = M.hidden(m, q)
  local P = {}
  if not hide then
    if m.groups == "all" then P = L.primes(m.form == "cnf" and M.negated(t, f) or t, f, n)
    elseif K.bool(m.groups, true) then P = M.blocks(m, t, f, names) end
  end
  local upto, steps = M.upto(m, q, #P)
  if steps ~= "" then out:emit(steps) end
  local bars = m.labels == "bars"
  -- Teiltafeln: benachbarte unterscheiden sich in einer Variablen
  local count = 1 << nl
  local per = math.max(1, math.min(count, math.floor(tonumber(m.columns) or 2)))
  local order = gray[nl]
  if nl == 2 and per == 2 then order = { 0, 1, 2, 3 } end
  local gap = m.gap and K.eval(m.gap) or 0.4
  local dx, dy = w + (bars and 1.2 or 0.9) + gap, H + (bars and 1.9 or 1.7) + gap
  if rest ~= "" then out:open(rest) end
  for part = 1, count do
    local layer = order[part]
    local where = {}                      -- code -> Zeile, Spalte (ab 0)
    for i, r in ipairs(rows) do
      for j, s in ipairs(cols) do where[L.code(layer << nr + nc | r << nc | s, n)] = { i - 1, j - 1 } end
    end
    if nl > 0 then
      out:open(("shift={(%s,%s)}"):format(fmt((part - 1) % per * dx), fmt(-((part - 1) // per) * dy)))
      out:node(style("logic layer"), { w / 2, bars and 0.62 or 0.72 }, "$" .. table.concat(tex, "\\,", 1, nl) .. "=" .. binary(layer, nl) .. "$")
    end
    for i, p in ipairs(P) do
      local rs, cs = {}, {}
      for c, z in pairs(where) do if L.covers(p, c) then rs[z[1]], cs[z[2]] = true, true end end
      if next(rs) and i <= upto then
        -- zusammenhaengende Stuecke; ueber den Rand laufende werden dort offen gezeichnet
        local function runs(s, k)
          local first, len = nil, 0
          for a = 0, k - 1 do if s[a] then len = len + 1 if not s[(a - 1) % k] then first = first or a end end end
          if len == k then return { { 0, k, false, false } } end
          if first + len <= k then return { { first, first + len, false, false } } end
          return { { first, k, false, true }, { 0, first + len - k, true, false } }
        end
        local d = h * (0.07 + 0.055 * ((i - 1) % 5))
        local o = 0.16 * h
        local look = style((i > 7 and "dashed," or "") .. "logic group,logic group " .. (i - 1) % 7 + 1)
        out:open("")
        local g = h * 0.12
        out:emit(("\\clip (%s,%s) rectangle (%s,%s);"):format(fmt(-g), fmt(-H - g), fmt(w + g), fmt(g)))
        for _, a in ipairs(runs(rs, #rows)) do
          for _, b in ipairs(runs(cs, #cols)) do
            local x1 = b[3] and -4 * o or b[1] * h + d
            local x2 = b[4] and w + 4 * o or b[2] * h - d
            local y1 = a[3] and 4 * o or -a[1] * h - d
            local y2 = a[4] and -H - 4 * o or -a[2] * h + d
            out:rect(look, x1, y1, x2, y2)
          end
        end
        out:close()
      end
    end
    -- Gitter und Eintraege
    for i = 0, #rows do out:line(style("logic grid"), { 0, -i * h }, { w, -i * h }) end
    for j = 0, #cols do out:line(style("logic grid"), { j * h, 0 }, { j * h, -H }) end
    local zeros = K.bool(m.zeros, true)
    for i = 0, #rows - 1 do
      for j = 0, #cols - 1 do
        local c = L.code(layer << nr + nc | rows[i + 1] << nc | cols[j + 1], n)
        local s = f[c] and "-" or t[c] and "1" or zeros and "0"
        if s and not hide then out:node(style("logic cell"), { (j + 0.5) * h, -(i + 0.5) * h }, "$" .. s .. "$") end
        if K.bool(m.numbers, false) then out:node(style("logic cell number"), { (j + 1) * h, -(i + 1) * h }, tostring(L.index(c, n))) end
      end
    end
    -- Beschriftung
    if m.labels == "bars" then
      local function strokes(codes, k, base, horizontal)
        for b = 0, k - 1 do
          local first, last
          for a, x in ipairs(codes) do if (x >> (k - 1 - b)) & 1 == 1 then first = first or a; last = a end end
          local v = base + b
          -- zweite Variable auf der anderen Seite
          local far = b == 1
          if horizontal then
            local y = far and -H - 0.18 or 0.18
            out:line(style("logic bar"), { (first - 1) * h, y }, { last * h, y })
            out:node(style("logic variable,anchor=") .. (far and "north" or "south"), { (first - 1 + last) * h / 2, y }, "$" .. tex[v] .. "$")
          else
            local x = far and w + 0.18 or -0.18
            out:line(style("logic bar"), { x, -(first - 1) * h }, { x, -last * h })
            out:node(style("logic variable,anchor=") .. (far and "west" or "east"), { x, -(first - 1 + last) * h / 2 }, "$" .. tex[v] .. "$")
          end
        end
      end
      strokes(cols, nc, nl + nr + 1, true)
      if nr > 0 then strokes(rows, nr, nl + 1, false) end
    else
      for j, x in ipairs(cols) do out:node(style("logic code,anchor=south"), { (j - 0.5) * h, 0.05 }, binary(x, nc)) end
      local top = table.concat(tex, "\\,", nl + nr + 1, n)
      if nr > 0 then
        for i, x in ipairs(rows) do out:node(style("logic code,anchor=east"), { -0.05, -(i - 0.5) * h }, binary(x, nr)) end
        out:line(style("logic grid"), { 0, 0 }, { -0.62, 0.62 })
        out:node(style("logic variable,anchor=south west"), { -0.36, 0.36 }, "$" .. top .. "$")
        out:node(style("logic variable,anchor=north east"), { -0.28, 0.42 }, "$" .. table.concat(tex, "\\,", nl + 1, nl + nr) .. "$")
      else out:node(style("logic variable,anchor=east"), { -0.05, 0.25 }, "$" .. top .. "$") end
    end
    if nl > 0 then out:close() end
  end
  if rest ~= "" then out:close() end
end
