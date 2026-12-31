-- hhgym-quantum-parts.lua -- Bauteile fuer Versuchsbilder und Schaubilder
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   T.lab(C, stil, p, text)                    Beschriftung, entfaellt bei labels=none
--   T.plane(C, t)                              wie T.axes, liefert X mit px, py, X.plot(stil, f, a, b, n), X.fill(stil, f, a, b, n, y0),
--                                              X.curve(stil, punkte)
--   T.fan(p, w)                                f(a, b): Punkt a laengs und b links der Richtung w (Grad) ab p
--   T.source, T.detector, T.mirror, T.splitter, T.glass, T.block(C, p, w, ...)   Bauteile, w = Strahlrichtung
--   T.beam(C, punkte, zusatz, pfeil)           Strahlweg mit Pfeil in der Mitte jedes Stuecks
--   T.dots(C, stil, punkte)                    viele Punkte in einem Pfad
--   T.bar(C, x, y, w, h, stil)                 Balken
return function(T)
  local rad, cos, sin, sqrt, max, min = math.rad, math.cos, math.sin, math.sqrt, math.max, math.min
  function T.lab(C, style, p, text)
    if C.m.labels ~= "none" and C.m.labels ~= "false" then C.o:node(style, p, text) end
  end
  function T.plane(C, t)
    local px, py = T.axes(C, t)
    local X = { px = px, py = py, w = t.w, h = t.h }
    local function run(f, a, b, n)
      local r = {}
      n = n or 160
      for i = 0, n do
        local x = a + (b - a) * i / n
        local y = f(x)
        if y == y then r[#r + 1] = { px(x), py(max(t.y1, min(t.y2, y))) } end
      end
      return r
    end
    function X.plot(style, f, a, b, n) C.o:poly(style, run(f, a or t.x1, b or t.x2, n)) end
    function X.fill(style, f, a, b, n, y0)
      a, b = a or t.x1, b or t.x2
      local r = run(f, a, b, n)
      table.insert(r, 1, { px(a), py(y0 or max(0, t.y1)) })
      r[#r + 1] = { px(b), py(y0 or max(0, t.y1)) }
      C.o:poly(style, r, true)
    end
    function X.curve(style, L) local r = {} for i, p in ipairs(L) do r[i] = { px(p[1]), py(p[2]) } end C.o:poly(style, r) end
    return X
  end
  function T.fan(p, w)
    local c, s = cos(rad(w)), sin(rad(w))
    return function(a, b) return { p[1] + a * c - b * s, p[2] + a * s + b * c } end
  end
  function T.source(C, p, w, text, side)
    local f = T.fan(p, w)
    C.o:poly("quant source", { f(-0.75, 0.24), f(0, 0.24), f(0, -0.24), f(-0.75, -0.24) }, true)
    if text then T.lab(C, "quant label, anchor=" .. (side or "north"), f(-0.375, side == "south" and 0.28 or -0.28), text) end
  end
  function T.detector(C, p, w, text, on, anchor)
    local f = T.fan(p, w)
    local L = { f(0, 0.28) }
    for i = 1, 12 do local a = math.pi * i / 12 L[#L + 1] = f(0.36 * sin(a), 0.28 * cos(a)) end
    C.o:poly("quant detector" .. (on and ", quant detector on" or ""), L, true)
    if text then
      local h = (w % 360 + 360) % 360
      local a = anchor or (h < 45 or h > 315) and "west" or h < 135 and "south" or h < 225 and "east" or "north"
      T.lab(C, "quant label, anchor=" .. a, f(0.42, 0), text)
    end
  end
  -- w = Winkel der Flaeche
  function T.mirror(C, p, w)
    local f = T.fan(p, w)
    C.o:line("quant mirror", f(-0.36, 0), f(0.36, 0))
  end
  function T.splitter(C, p, w, off)
    local f = T.fan(p, w)
    C.o:line("quant splitter" .. (off and ", quant removed" or ""), f(-0.38, 0), f(0.38, 0))
  end
  function T.glass(C, p, w, text, style)
    local f = T.fan(p, w)
    C.o:poly(style or "quant glass", { f(-0.09, 0.3), f(0.09, 0.3), f(0.09, -0.3), f(-0.09, -0.3) }, true)
    if text then T.lab(C, "quant label, anchor=south", { p[1], p[2] + 0.36 }, text) end
  end
  function T.block(C, x1, y1, x2, y2, text, style)
    C.o:rect(style or "quant block", x1, y1, x2, y2)
    if text then C.o:node("quant label", { (x1 + x2) / 2, (y1 + y2) / 2 }, text) end
  end
  function T.beam(C, L, extra, arrow)
    local e = extra and extra ~= "" and ", " .. extra or ""
    C.o:poly("quant beam" .. e, L)
    if arrow == false then return end
    for i = 1, #L - 1 do
      local a, b = L[i], L[i + 1]
      local d = sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
      if d > 0.7 then
        local m = 0.5 + 0.09 / d
        C.o:line("quant beam, quant beam arrow" .. e, { a[1] + (m - 0.05 / d) * (b[1] - a[1]), a[2] + (m - 0.05 / d) * (b[2] - a[2]) }, { a[1] + m * (b[1] - a[1]), a[2] + m * (b[2] - a[2]) })
      end
    end
  end
  function T.dots(C, style, P)
    local o = C.o
    for i = 1, #P, 400 do
      local s = {}
      for j = i, min(#P, i + 399) do
        local p = P[j]
        s[#s + 1] = o.p .. "M" .. o:xy(p[1], p[2]) .. o.p .. "L" .. o:xy(p[1] + 0.001, p[2])
      end
      o:path(style, table.concat(s, "%\n"))
    end
  end
  function T.bar(C, x, y, w, h, style) C.o:rect("quant bar" .. (style and ", " .. style or ""), x, y, x + w, y + max(h, 0.001)) end
  function T.percent(C, p, d) return T.math(T.fixed(C, 100 * p, d or 0) .. "\\,\\%") end
  function T.degrees(C, a) return T.dec(C, ("%.4g"):format(a)) .. "^\\circ" end
  -- Beschriftungen am Rand, die sich nicht ueberdecken: L = { {y=, text=, style=}, .. }
  function T.side(C, x, L, side, gap)
    if C.m.labels == "none" then return end
    require("hhgym-base-levels").label(C.o, { items = L, x = x, side = side or "right", gap = gap or 0.34, style = "quant label", line = "quant label line", lead = 0.12 })
  end
  -- Legende: L = { {stil, text}, .. }, von oben nach unten
  function T.legend(C, x, y, L)
    if C.m.labels == "none" then return end
    for i, l in ipairs(L) do
      local z = y - 0.38 * (i - 1)
      C.o:line(l[1], { x, z }, { x + 0.45, z })
      C.o:node("quant label, anchor=west", { x + 0.5, z }, l[2])
    end
  end
  -- Farbe k einer Reihe von Kurven
  function T.series(k) return "quant series " .. ((k - 1) % 5 + 1) end
end
