-- hhgym-algebra-plot.lua -- Funktionen im Koordinatensystem: Ausschnitt waehlen, Graphen und Punkte
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   X = T.plane(C, t)      t = { funcs = { f, .. }, xs = wichtige Stellen, ys = wichtige Werte, x =, y = Titel }; Optionen aus
--                          C.m: x, y (Bereich a:b), width, height, grid, equal
--                          X.px, X.py, X.x1 .. X.y2, X.curve(stil, f), X.dot(x, y, offen), X.label(x, y, text, seite)
--   f = T.fun(t, "x")      Term als Lua-Funktion
return function(T)
  local E, D = T.E, T.D
  local max, min, abs, huge = math.max, math.min, math.abs, math.huge
  T.plotkeys = "x;y;width;height;grid;equal;labels"
  function T.fun(t, x)
    return function(v) local y = E.value(t, { [x] = v }) if y ~= y or abs(y) == huge then return nil end return y end
  end
  function T.plane(C, t)
    local m, o = C.m, C.o
    local w, h = T.num(m.width, t.w or 6), T.num(m.height, t.h or 4.5)
    local x1, x2 = T.R.range(type(m.x) == "string" and m.x or nil)
    if not x1 then
      local lo, hi = huge, -huge
      for _, v in ipairs(t.xs or {}) do lo, hi = min(lo, v), max(hi, v) end
      if lo > hi then lo, hi = 0, 0 end
      local pad = max(2, (hi - lo) * 0.45)
      x1, x2 = min(lo - pad, -0.5), max(hi + pad, 0.5)
      if lo > 20 then x1 = lo - pad end
      if t.from then x1 = max(x1, t.from) end
      x1, x2 = math.floor(x1 * 2) / 2, math.ceil(x2 * 2) / 2
    end
    local y1, y2 = T.R.range(type(m.y) == "string" and m.y or nil)
    if not y1 then
      local lo, hi = min(0, table.unpack(#(t.ys or {}) > 0 and t.ys or { 0 })), max(0, table.unpack(#(t.ys or {}) > 0 and t.ys or { 0 }))
      local L = {}
      for _, f in ipairs(t.funcs or {}) do for i = 0, 60 do local v = f(x1 + (x2 - x1) * i / 60) if v then L[#L + 1] = v end end end
      table.sort(L)
      if #L > 0 then
        local a, b = L[max(1, math.floor(#L * 0.06))], L[math.ceil(#L * 0.94)]
        local core = max(hi - lo, 3)
        lo, hi = max(min(lo, a), lo - 1.6 * core), min(max(hi, b), hi + 1.6 * core)
      end
      local pad = (hi - lo) * 0.08
      y1, y2 = lo - (lo < 0 and pad or (hi - lo) * 0.06), hi + pad
      if y2 - y1 < 1e-9 then y1, y2 = -1, 1 end
    end
    if T.flag(m.equal) then
      local u = min(w / (x2 - x1), h / (y2 - y1))
      w, h = u * (x2 - x1), u * (y2 - y1)
    end
    local A = { x1 = x1, x2 = x2, y1 = y1, y2 = y2, w = w, h = h, x = t.x and "$" .. t.x .. "$", grid = T.flag(m.grid), xticks = t.xticks }
    -- y-Achse an der Stelle x = 0
    local function px(x) return w * (x - x1) / (x2 - x1) end
    local function py(y) return h * (y - y1) / (y2 - y1) end
    local X = { x1 = x1, x2 = x2, y1 = y1, y2 = y2, w = w, h = h, px = px, py = py }
    local xa, ya = px(max(x1, min(0, x2))), py(max(y1, min(0, y2)))
    local function text(v) return "$" .. T.dec(C, ("%.6g"):format(abs(v) < 1e-12 and 0 or v)) .. "$" end
    local function step(a, b, n) return T.B.nice(b - a, max(2, n)) end
    local sx, sy = t.xstep or step(x1, x2, math.floor(w / 0.9)), step(y1, y2, math.floor(h / 0.8))
    for k = math.ceil(x1 / sx - 1e-9), math.floor(x2 / sx + 1e-9) do
      local v = px(k * sx)
      if A.grid then o:line("alg grid", { v, 0 }, { v, h }) end
    end
    for k = math.ceil(y1 / sy - 1e-9), math.floor(y2 / sy + 1e-9) do if A.grid then o:line("alg grid", { 0, py(k * sy) }, { w, py(k * sy) }) end end
    for k = math.ceil(x1 / sx - 1e-9), math.floor(x2 / sx + 1e-9) do
      local v = px(k * sx)
      if k ~= 0 and v < w - 0.15 then
        o:line("alg tick", { v, ya - 0.06 }, { v, ya + 0.06 })
        o:node("alg tick label, anchor=north", { v, ya - 0.1 }, (t.xtick or text)(k * sx))
      end
    end
    for k = math.ceil(y1 / sy - 1e-9), math.floor(y2 / sy + 1e-9) do
      local v = py(k * sy)
      if k ~= 0 and v < h - 0.1 then
        o:line("alg tick", { xa - 0.06, v }, { xa + 0.06, v })
        o:node("alg tick label, anchor=east", { xa - 0.1, v }, text(k * sy))
      end
    end
    -- Stelle x = p unter der Achse, nicht ueber der Beschriftung eines Teilstrichs
    function X.sitelabel(p, st)
      local v = px(p.x)
      local tick, y = false, ya - 0.1
      for k = math.ceil(x1 / sx - 1e-9), math.floor(x2 / sx + 1e-9) do
        if k ~= 0 and abs(px(k * sx) - v) < 0.55 then y = ya - 0.42 tick = tick or abs(k * sx - p.x) < 1e-9 end
      end
      local s = "$" .. (T.pointtex(C, p)) .. "$"
      if tick and not T.flag(C.m.blank) then return end
      o:node("alg label, anchor=north, fill=white, inner sep=1pt, text=algcolor" .. (st or ""), { v, y }, T.hidden(C, s))
    end
    o:line("alg axis, alg axis arrow", { 0, ya }, { w + 0.3, ya })
    o:line("alg axis, alg axis arrow", { xa, 0 }, { xa, h + 0.3 })
    o:node("alg axis label, anchor=north", { w + 0.25, ya - 0.05 }, "$" .. (t.x or "x") .. "$")
    o:node("alg axis label, anchor=east", { xa, h + 0.25 }, "$" .. (t.y or "y") .. "$")
    -- Punktliste in Zuege innerhalb des Ausschnitts
    function X.line(style, P)
      local run = {}
      local function flush() if #run > 1 then o:poly(style, run) end run = {} end
      local function inside(p) return p and p[2] >= y1 - 1e-9 and p[2] <= y2 + 1e-9 and p[1] >= x1 - 1e-9 and p[1] <= x2 + 1e-9 end
      local function cut(p, q)                                 -- p innen, q aussen
        local s = 1
        for _, c in ipairs { { p[2], q[2], y1, y2 }, { p[1], q[1], x1, x2 } } do
          if c[2] > c[4] then s = min(s, (c[4] - c[1]) / (c[2] - c[1])) elseif c[2] < c[3] then s = min(s, (c[3] - c[1]) / (c[2] - c[1])) end
        end
        return { p[1] + s * (q[1] - p[1]), p[2] + s * (q[2] - p[2]) }
      end
      local function add(p) run[#run + 1] = { px(p[1]), py(p[2]) } end
      local last
      for _, p in ipairs(P) do
        if not p then flush() last = nil
        else
          if inside(p) then
            if last and not inside(last) then add(cut(p, last)) end
            add(p)
          elseif last and inside(last) then add(cut(last, p)) flush()
          elseif last and not inside(last) and (last[2] - y1) * (p[2] - y2) < 0 and false then flush() end
          last = p
        end
      end
      flush()
    end
    function X.curve(style, f, a, b)
      a, b = max(a or x1, x1), min(b or x2, x2)
      local P, n = {}, 240
      for i = 0, n do
        local x = a + (b - a) * i / n
        local y = f(x)
        local last = P[#P]
        if y and last and abs(y - last[2]) > 2 * (y2 - y1) and (y - y1) * (last[2] - y1) < 0 then P[#P + 1] = false end      -- Polstelle
        P[#P + 1] = y and { x, y } or false
      end
      X.line(style, P)
    end
    function X.dot(x, y, style) if y >= y1 and y <= y2 and x >= x1 and x <= x2 then o:node(style or "alg point", { px(x), py(y) }, "") end end
    function X.inside(x, y) return y >= y1 and y <= y2 and x >= x1 and x <= x2 end
    function X.label(x, y, s, anchor) o:node("alg label, anchor=" .. (anchor or "south west"), { px(x), py(y) }, s) end
    return X
  end
  -- gerundete Zahl oder genauer Wert
  function T.pointtex(C, p)
    if p.t then local s = E.tex(p.t, { lang = C.lang }) if #s < 16 then return s, true end end
    local v = p.x or E.value(p.t)
    return T.dec(C, ("%.3g"):format(v)), false
  end
end
