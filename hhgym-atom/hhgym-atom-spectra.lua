-- hhgym-atom-spectra.lua -- Spektren: \atomSpectrum, \atomFranckHertz, \atomXraySpectrum, \atomMoseley
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Gemessene Linien und Intensitaeten kommen ueber hhgym-lux-calc-radiation aus pgf-spectra (NIST).
return function(T)
  local V, E, B, D, K, Col = T.V, T.E, T.B, T.D, T.K, T.Col
  local max, min, floor, abs, exp, sqrt, pi = math.max, math.min, math.floor, math.abs, math.exp, math.sqrt, math.pi
  local function rgb(r, g, b) return Col.rgbspec(max(0, min(1, r)), max(0, min(1, g)), max(0, min(1, b))) end

  T.known.atomSpectrum = { "type;data;from;to;width;height;gap;axis;ticks;highlight;label;digits;medium;unit;minimum;zoom;zoom labels;names;line width;series;stages;pale" }
  -- Linien eines Atoms: { {nm (Luft), Staerke 0..1, name}, .. }
  local function linesof(m, s, S, a, b)
    local data = m.data or "measured"
    if s and s.electrons == 1 and data ~= "scheme" then
      local L = {}
      for n = 1, 6 do
        for k = n + 1, n + 25 do
          local nm = V.wavelength(V.bohr(s.z, k, s.a) - V.bohr(s.z, n, s.a))
          local l = T.shown(m, nm)
          if l >= a and l <= b then
            local sub = T.greek[k - n]
            local name = s.z == 1 and (n == 2 and sub and "\\mathrm H_" .. sub or n == 1 and sub and "\\mathrm{Ly}_" .. sub or n == 3 and sub and "\\mathrm{Pa}_" .. sub) or k .. "\\to" .. n
            L[#L + 1] = { l, max(0.12, (1 / (k - n)) ^ 0.8), name, k - n }
          end
        end
      end
      return L
    end
    if data == "scheme" or not s then
      if not S then return {} end
      local L = {}
      for _, t in ipairs(V.transitions(S)) do
        local l = T.shown(m, V.wavelength(t.dE))
        if l >= a and l <= b then L[#L + 1] = { l, 0.6 } end
      end
      return L
    end
    local R = require("hhgym-lux-calc-radiation")
    local L, err = R.element_lines(s.e.sym, { data = "NIST", charge = s.charge, from = a, to = b, imin = T.num(m.minimum, 0.003) })
    if not L then T.warn(err) return {} end
    local r = {}
    -- Staerke gestaucht, damit auch schwache Linien zu sehen sind
    for i, l in ipairs(L) do r[i] = { l[1], l[2] ^ 0.4 } end
    return r
  end
  local function famous(m, name, a, b)
    local r = {}
    for _, n in ipairs(type(m.highlight) == "string" and T.list(m.highlight) or {}) do
      local F = V.line(n)
      if F then
        if V.scheme(F.scheme) == V.scheme(name) then
          for _, p in ipairs(V.resolve(V.scheme(F.scheme), F.parts)) do
            local l = T.shown(m, V.wavelength(p.dE))
            if l >= a and l <= b then r[#r + 1] = { l, 1, p.label and p.label:gsub("%$", "") } end
          end
        end
      elseif tonumber(n) then r[#r + 1] = { tonumber(n), 1 }
      elseif n:find(">") then
        local dE = T.transitionenergy(name, n)
        if dE then r[#r + 1] = { T.shown(m, V.wavelength(dE)), 1 } end
      else T.warn("highlight=" .. n .. " unbekannt") end
    end
    return r
  end
  local function band(C, m, name, a, b, w, h, y, zoomed)
    local o = C.o
    local kind = m.type or "emission"
    if kind ~= "emission" and kind ~= "absorption" and kind ~= "continuous" then T.warn("type=" .. kind .. " unbekannt (emission, absorption, continuous)") kind = "emission" end
    local function x(l) return w * (l - a) / (b - a) end
    local s, S = T.species(name, true), V.scheme(name)
    if not s and not S then T.warn("'" .. name .. "' unbekannt") return end
    if kind == "emission" then o:rect("atom spectrum dark", 0, y, w, y + h)
    else
      local n = 60
      local st = {}
      for i = 0, n do
        local l = a + (b - a) * i / n
        local r, g, bl = Col.wl_rgb(l)
        st[i] = rgb(r, g, bl)
      end
      for i = 0, n - 1 do
        o:emit(("\\path[left color=%s, right color=%s] (%.4f,%.4f) rectangle (%.4f,%.4f);"):format(st[i], st[i + 1], w * i / n, y, w * (i + 1) / n + (i < n - 1 and 0.01 or 0), y + h))
      end
    end
    local hi = famous(m, name, a, b)
    if kind ~= "continuous" then
      local L = linesof(m, s, S, a, b)
      local lw = T.num(m["line width"], zoomed and 2.2 or 0.9)
      for _, l in ipairs(L) do
        local r, g, bl = Col.wl_rgb(l[1])
        if r + g + bl < 0.25 then r, g, bl = max(r, 0.45), max(g, 0.4), max(bl, 0.5) end
        local f = 0.25 + 0.75 * l[2]
        if #hi > 0 and m.pale ~= "false" then f = 0.4 * f end
        if kind == "absorption" then o:line(("atom spectrum absorption, line width=%.2fpt, opacity=%.2f"):format(lw, min(1, 0.3 + l[2])), { x(l[1]), y }, { x(l[1]), y + h })
        else o:line(("atom spectrum line, line width=%.2fpt, draw=%s"):format(lw, rgb(r * f, g * f, bl * f)), { x(l[1]), y }, { x(l[1]), y + h }) end
      end
      for _, l in ipairs(hi) do
        local r, g, bl = Col.wl_rgb(l[1])
        o:line(("atom spectrum line, line width=%.2fpt, draw=%s"):format(lw * 1.8, kind == "absorption" and "black" or rgb(r, g, bl)), { x(l[1]), y }, { x(l[1]), y + h })
      end
      return hi, x, L
    end
    return {}, x, {}
  end
  function T.cmd.atomSpectrum(q, m, C, args)
    local o = C.o
    local a, b = T.num(m.from, 380), T.num(m.to, 780)
    if b <= a then b = a + 100 end
    local w, h, gap = T.num(m.width, 10), T.num(m.height, 0.8), T.num(m.gap, 0.15)
    local names = T.list("{" .. args[1] .. "}")
    if #names == 0 then names = { "H" } end
    C.staged = T.flag(m.stages, true)
    local first, xf
    for i, n in ipairs(names) do
      if C.staged then T.stage(C, i) end
      local y = -(i - 1) * (h + gap)
      local hi, x, L = band(C, m, n, a, b, w, h, y)
      if hi then
        first, xf = first or L, x
        if #names > 1 or m.names and m.names ~= "none" then
          local s = T.species(n, true)
          local own = m.names and m.names ~= true and T.list(m.names)[i]
          o:node("atom spectrum label, anchor=east", { -0.12, y + h / 2 }, m.names == "name" and s and (C.lang == "de" and s.e.de or s.e.en) or own and m.names ~= "name" and own or
            s and T.math(T.symbol(s, { mass = false, number = false })) or n)
        end
        -- Beschriftung ueber dem obersten Band
        local items = {}
        if i == 1 and m.label ~= "none" then
          for _, l in ipairs(#hi > 0 and hi or {}) do
            local t = l[3]
            local lam = T.length(C, l[1], T.int(m.digits, 4, 2, 8), m.unit)
            items[#items + 1] = { x(l[1]), (m.label == "name" and t) and T.math(t) or T.math((t and t .. "{:}\\," or "") .. lam) }
          end
          local lastl = 0
          if #hi == 0 and m.label and L[1] and (L[1][3] or m.label == "wavelength") then
            for _, l in ipairs(L) do
              local lam = T.length(C, l[1], T.int(m.digits, 4, 2, 8), m.unit)
              if l[4] and l[4] <= 5 or not l[4] and l[2] > 0.35 and l[1] - lastl > 0.4 then
                lastl = l[1]
                items[#items + 1] = { x(l[1]), T.math(m.label == "wavelength" and lam or l[3]) }
              end
            end
          end
        end
        if #items > 0 then
          local xs = {}
          for k, t in ipairs(items) do xs[k] = t[1] end
          local tall = m.label ~= "name" and #hi == 0 and m.label == "wavelength" or #hi > 0 and m.label ~= "name"
          local at = T.Lv.spread(xs, tall and 0.36 or 0.5)
          for k, t in ipairs(items) do
            o:poly("atom label line", { { t[1], y + h }, { t[1], y + h + 0.08 }, { at[k], y + h + 0.24 } })
            o:node("atom spectrum label, " .. (tall and "rotate=90, anchor=west" or "anchor=south"), { at[k], y + h + 0.26 }, t[2])
          end
        end
      end
    end
    o:stage(1)
    local ylow = -(#names - 1) * (h + gap)
    local ya = ylow - 0.12
    if m.axis ~= "none" then
      o:line("atom axis", { 0, ya }, { w, ya })
      local st = T.num(m.ticks, nil) or B.nice(b - a, max(2, floor(w / 1.1)))
      for k = math.ceil(a / st - 1e-9), floor(b / st + 1e-9) do
        local x = w * (k * st - a) / (b - a)
        o:line("atom tick", { x, ya }, { x, ya - 0.1 })
        o:node("atom tick label, anchor=north", { x, ya - 0.12 }, T.math(T.dec(C, ("%.7g"):format(k * st))))
      end
      o:node("atom axis label, anchor=north east", { w, ya - 0.42 }, T.math("\\lambda") .. " in nm")
    end
    -- gespreizter Ausschnitt
    if m.zoom then
      local z1, z2 = T.R.range(m.zoom)
      local hi = famous(m, names[1], a, b)
      if not z1 and #hi > 0 then
        z1, z2 = 1e9, 0
        for _, l in ipairs(hi) do z1, z2 = min(z1, l[1]), max(z2, l[1]) end
        local d = max(0.3, z2 - z1) z1, z2 = z1 - d, z2 + d
      end
      if not z1 then T.warn("zoom braucht einen Bereich wie zoom=588:591 oder highlight") return end
      if C.staged then T.stage(C, #names + 1) end
      local y = ya - (m.axis ~= "none" and 1.0 or 0.4) - h
      local x1, x2 = w * (z1 - a) / (b - a), w * (z2 - a) / (b - a)
      for _, p in ipairs { { x1, 0 }, { x2, w } } do o:line("atom zoom line", { p[1], ylow }, { p[2], y + h }) end
      local hz, x = band(C, m, names[1], z1, z2, w, h, y, true)
      o:rect("atom zoom frame", 0, y, w, y + h)
      local st = B.nice(z2 - z1, max(2, floor(w / 1.5)))
      for k = math.ceil(z1 / st - 1e-9), floor(z2 / st + 1e-9) do
        o:line("atom tick", { x(k * st), y }, { x(k * st), y - 0.1 })
        o:node("atom tick label, anchor=north", { x(k * st), y - 0.12 }, T.math(T.dec(C, ("%.7g"):format(k * st))))
      end
      for _, l in ipairs(hz or {}) do if l[3] then o:node("atom spectrum label, text=white, anchor=west", { x(l[1]) + 0.06, y + h / 2 }, T.math(l[3])) end end
    end
  end

  ----------------------------------------------------------------------
  -- Franck-Hertz-Versuch
  ----------------------------------------------------------------------
  T.known.atomFranckHertz = { "to;width;height;counter voltage;contact voltage;width of drops;marks;view;grid;energy;stages;caption;tick step" }
  T.fh = { Hg = { 4.89, 32, 1.2 }, Ne = { 18.7, 80, 5 } }
  function T.franckhertz(dE, ug, sig, uk)
    local function raw(U)
      if U <= 0 then return 0 end
      local k = floor(U / dE)
      local r = (U - k * dE)
      return U ^ 1.5 * (k == 0 and min(1, max(0, (U - ug) / (dE - ug))) or 0.42 + 0.58 * max(0, min(1, (r - ug) / (dE - ug))))
    end
    return function(U)
      U = U - (uk or 0)
      local s, g = 0, 0
      for i = -30, 30 do
        local w = exp(-0.5 * (i / 12) ^ 2)
        s, g = s + w * raw(U + i / 12 * sig), g + w
      end
      return s / g
    end
  end
  local function tube(C, m, name, dE)
    local o = C.o
    local w, h = T.num(m.width, 7), 2.0
    o:emit("\\draw[atom tube] (0,0) rectangle (" .. w .. "," .. h .. ");") o:track(0, 0) o:track(w, h)
    o:line("atom electrode", { 0.5, 0.3 }, { 0.5, h - 0.3 })
    local xg, xa = w - 1.5, w - 0.5
    o:line("atom electrode, densely dashed", { xg, 0.3 }, { xg, h - 0.3 })
    o:line("atom electrode", { xa, 0.3 }, { xa, h - 0.3 })
    for _, t in ipairs { { 0.5, T.say(C, "Kathode", "cathode") }, { xg, T.say(C, "Gitter", "grid") }, { xa, T.say(C, "Anode", "anode") } } do
      o:node("atom text, anchor=south", { t[1], h + 0.05 }, t[2]) end
    local n = 2
    local L = xg - 0.5
    for i = 1, n do
      local x = 0.5 + L * i / (n + 0.55)
      o:line("atom collision electron", { i == 1 and 0.6 or 0.5 + L * (i - 1) / (n + 0.55) + 0.18, h / 2 }, { x - 0.16, h / 2 })
      o:node("atom nucleus, minimum size=0.32cm, font=\\tiny", { x, h / 2 }, "\\textup{" .. name .. "}")
      local nm = V.wavelength(dE)
      if name == "Hg" then T.photon(C, { x + 0.05, h / 2 + 0.2 }, { x + 0.4, h - 0.12 }, nm) else T.photon(C, { x + 0.05, h / 2 + 0.2 }, { x + 0.4, h - 0.12 }, 600) end
    end
    o:line("atom collision electron", { 0.5 + L * n / (n + 0.55) + 0.18, h / 2 }, { xa - 0.05, h / 2 })
    -- Spannungen
    for _, t in ipairs { { 0.5, xg, "U" }, { xg, xa, "U_\\mathrm g" } } do
      o:line("atom measure", { t[1], -0.25 }, { t[2], -0.25 })
      o:node("atom text, anchor=north", { (t[1] + t[2]) / 2, -0.3 }, T.math(t[3]))
    end
  end
  function T.cmd.atomFranckHertz(q, m, C, args)
    local name = args[1] ~= "" and args[1] or "Hg"
    local P = T.fh[name]
    if not P and not m.energy then T.warn("\\atomFranckHertz: Hg oder Ne, sonst energy=... angeben") P = T.fh.Hg end
    P = P or { 5, 32, 1.2 }
    local dE = T.num(m.energy, P[1])
    if m.view == "tube" then return tube(C, m, name, dE) end
    local o = C.o
    local U = T.num(m.to, m.energy and 6.5 * dE or P[2])
    local w, h = T.num(m.width, 8), T.num(m.height, 4.5)
    local uk = T.num(m["contact voltage"], 0)
    local f = T.franckhertz(dE, T.num(m["counter voltage"], P[3]), T.num(m["width of drops"], dE * 0.11), uk)
    C.staged = T.flag(m.stages, true)
    local top = 0
    local n = 260
    local Y = {}
    for i = 0, n do Y[i] = f(U * i / n) top = max(top, Y[i]) end
    local px, py = T.axes(C, { x1 = 0, x2 = U, y1 = 0, y2 = top * 1.05, w = w, h = h, x = T.math("U") .. " in V", y = T.math("I"), yticks = false, xstep = T.num(m["tick step"], nil), grid = T.flag(m.grid) })
    if C.staged then T.stage(C, 2) end
    local pts = {}
    for i = 0, n do pts[#pts + 1] = { px(U * i / n), py(Y[i]) } end
    o:poly("atom curve", pts)
    if m.marks ~= "none" and m.marks ~= "false" then
      local hot = C.staged and T.stage(C, 3) or ""
      local peaks = {}
      for i = 1, n - 1 do local r, ok = floor(0.22 * dE / U * n), Y[i] > Y[i - 1]
        for j = max(0, i - r), min(n, i + r) do if Y[j] > Y[i] then ok = false end end
        if ok and i < n - 1 then peaks[#peaks + 1] = i end end
      for k = 1, #peaks do
        local x = pts[peaks[k] + 1][1]
        o:line("atom help line" .. hot, { x, 0 }, { x, pts[peaks[k] + 1][2] })
        if k > 1 then
          local x0 = pts[peaks[k - 1] + 1][1]
          local y = pts[peaks[k - 1] + 1][2] + 0.18
          o:line("atom help line" .. hot, { x0, pts[peaks[k - 1] + 1][2] }, { x0, y + 0.1 })
          o:line("atom measure" .. hot, { x0, y }, { x, y })
          o:node("atom term label, anchor=south" .. hot, { (x0 + x) / 2, y + 0.02 }, T.math(T.sig(C, dE, dE > 10 and 3 or 2) .. "\\,\\mathrm V"))
        end
      end
    end
  end

  ----------------------------------------------------------------------
  -- Roentgenspektrum und Moseley-Gesetz
  ----------------------------------------------------------------------
  T.known.atomXraySpectrum = { "voltage;axis;from;to;width;height;labels;grid;lines;stages;digits" }
  function T.cmd.atomXraySpectrum(q, m, C, args)
    local o = C.o
    local s = T.species(args[1])
    local Us = T.numbers(m.voltage or "35")
    local byenergy = m.axis == "energy"
    local w, h = T.num(m.width, 8), T.num(m.height, 5)
    local Umax = 0 for _, u in ipairs(Us) do Umax = max(Umax, u) end
    local lmin = V.hc / (Umax * 1000) * 1000                 -- pm
    local X, ed = s.e.xray, s.e.edges or {}
    local a, b = T.num(m.from, 0), T.num(m.to, byenergy and Umax * 1.08 or max(4.5 * lmin, X.ka1 and ed.K and ed.K < Umax * 1000 and V.wavelength(X.ka1) * 1000 * 1.35 or 0))
    C.staged = T.flag(m.stages, true)
    local L = {}
    if m.lines ~= "false" and ed.K then
      for _, t in ipairs { { X.ka1, "\\mathrm K_\\alpha", 1, ed.K }, { X.kb1, "\\mathrm K_\\beta", 0.32, ed.K }, { X.la1, "\\mathrm L_\\alpha", 0.8, ed.L3 } } do
        if t[1] and t[4] then L[#L + 1] = t end
      end
    end
    local function curve(u)
      local lm = V.hc / u                                    -- pm bei u in kV
      return function(x)
        local l = byenergy and (x > 0 and V.hc / x or 1e9) or x
        local y = 0
        if l > lm then
          -- Kramers mit Filterung der weichen Strahlung in der Anode
          y = byenergy and max(0, u - x) * exp(-(4.0 / max(x, 0.01)) ^ 2.6) / Umax * 1.25 or (l / lm - 1) / l ^ 2 * lm ^ 2 * 4 * 0.38 * (u / Umax) ^ 2
        end
        for _, t in ipairs(L) do
          if u * 1000 > t[4] then
            local c = byenergy and t[1] / 1000 or V.wavelength(t[1]) * 1000
            local r = u * 1000 / t[4]
            y = y + 0.75 * t[3] * min(1.35, (r - 1) ^ 0.8) * (u / Umax) * exp(-0.5 * ((x - c) / ((b - a) * 0.0042)) ^ 2)
          end
        end
        return y
      end
    end
    local n = 700
    local top, data = 0, {}
    for i, u in ipairs(Us) do
      local f, P = curve(u), {}
      for j = 0, n do local x = a + (b - a) * j / n P[j] = f(x) top = max(top, P[j]) end
      data[i] = P
    end
    local px, py = T.axes(C, { x1 = a, x2 = b, y1 = 0, y2 = top * 1.12, w = w, h = h, yticks = false, grid = T.flag(m.grid),
      x = byenergy and T.math("E") .. " in keV" or T.math("\\lambda") .. " in pm", y = T.say(C, "Intensität", "intensity") })
    for i, u in ipairs(Us) do
      if C.staged then T.stage(C, 1 + i) end
      local pts = {}
      for j = 0, n do
        local P = data[i]
        -- nur Punkte behalten, die zur Form beitragen
        if j == 0 or j == n or abs(P[j + 1] - 2 * P[j] + P[j - 1]) > top * 2e-5 or j % 12 == 0 then pts[#pts + 1] = { px(a + (b - a) * j / n), py(P[j]) } end
      end
      o:poly("atom curve, atom curve " .. ((i - 1) % 4 + 1), pts)
      if #Us > 1 then
        local best = 0
        for j = 0, n do local x = a + (b - a) * j / n local near = false for _, t in ipairs(L) do if abs(x - (byenergy and t[1] / 1000 or V.wavelength(t[1]) * 1000)) < (b - a) * 0.03 then near = true end end
          if not near and data[i][j] > (data[i][best] or 0) then best = j end end
        o:node("atom term label, anchor=south", { px(a + (b - a) * best / n), py(data[i][best]) + 0.03 }, T.math(T.sig(C, u, 2) .. "\\,\\mathrm{kV}"))
      end
    end
    if m.labels ~= "none" then
      if C.staged then T.stage(C, 2 + #Us) end
      for _, t in ipairs(L) do
        local x = byenergy and t[1] / 1000 or V.wavelength(t[1]) * 1000
        if x > a and x < b and Umax * 1000 > t[4] then
          local j = floor((x - a) / (b - a) * n + 0.5)
          local y = 0 for d = -2, 2 do y = max(y, data[#Us][j + d] or 0) for i = 1, #Us do y = max(y, data[i][j + d] or 0) end end
          o:node("atom term label, anchor=south", { px(x), py(y) + 0.03 }, T.math(t[2]))
        end
      end
      local xm = byenergy and Umax or lmin
      if xm > a and xm < b then
        o:line("atom measure, -{Stealth[length=3pt]}", { px(xm), 0.75 }, { px(xm), 0.04 })
        o:node("atom term label, anchor=south", { px(xm), 0.77 }, T.math((byenergy and "E_\\mathrm{max}" or "\\lambda_\\mathrm{min}")))
      end
    end
  end

  T.known.atomMoseley = { "width;height;labels;fit;grid;from;to;stages;line" }
  function T.cmd.atomMoseley(q, m, C, args)
    local o = C.o
    local L = {}
    local k = (m.line == "L" or m.line == "la1") and "la1" or m.line == "Kb" and "kb1" or "ka1"
    if K.trim(args[1]) == "" or args[1] == "all" then
      for z = T.int(m.from, 11, 1, 118), T.int(m.to, 60, 1, 118) do if E.list[z].xray[k] then L[#L + 1] = E.list[z] end end
    else for _, n in ipairs(T.list("{" .. args[1] .. "}")) do local e = E.get(n) if e and e.xray[k] then L[#L + 1] = e else T.warn("keine Roentgenlinie fuer '" .. n .. "'") end end end
    if #L == 0 then return end
    table.sort(L, function(a, b) return a.z < b.z end)
    local function f(e) return sqrt(V.frequency(e.xray[k])) / 1e8 end
    local z2, y2 = L[#L].z, f(L[#L])
    local w, h = T.num(m.width, 8), T.num(m.height, 5)
    local px, py = T.axes(C, { x1 = 0, x2 = z2 * 1.06, y1 = 0, y2 = y2 * 1.08, w = w, h = h, x = T.math("Z"), y = "$\\sqrt f$ in $10^8\\,\\sqrt{\\mathrm{Hz}}$", grid = T.flag(m.grid) })
    if m.fit ~= "false" then
      local s, a = k == "ka1" and 0.75 or k == "kb1" and 8 / 9 or 5 / 36, k == "la1" and 7.4 or 1
      local c = sqrt(s * V.frequency(V.rydberg)) / 1e8
      o:line("atom fit line", { px(a), 0 }, { px(z2 * 1.04), py(c * (z2 * 1.04 - a)) })
    end
    for i, e in ipairs(L) do
      o:node("atom data point", { px(e.z), py(f(e)) }, "")
      if m.labels ~= "none" and (#L <= 14 or i % math.ceil(#L / 12) == 1 or i == #L) then
        o:node("atom term label, anchor=north west", { px(e.z) + 0.03, py(f(e)) }, T.math("\\mathrm{" .. e.sym .. "}")) end
    end
  end
  local S = T.stepkinds
  function S.moseley(C, name, what, p)
    local s = T.species(name)
    local cR = V.frequency(V.rydberg)
    local f = 0.75 * cR * (s.z - 1) ^ 2
    return { { "f", "\\dfrac34\\,c\\,R_\\infty\\cdot(Z-1)^2=\\dfrac34\\cdot" .. T.sig(C, cR, 5) .. "\\,\\mathrm{Hz}\\cdot(" .. s.z .. "-1)^2", T.hertz(C, f, p) },
      { "\\lambda", "\\dfrac cf=\\dfrac{2{,}9979\\cdot10^8\\,\\mathrm{\\tfrac ms}}{" .. T.hertz(C, f, p) .. "}", T.length(C, 299792458 / f * 1e9, p) } }
  end
  S["shortest wavelength"] = function(C, name, what, p)
    local u = tonumber(what) or 35
    return { { "\\lambda_\\mathrm{min}", "\\dfrac{h\\cdot c}{e\\cdot U}=\\dfrac{6{,}6261\\cdot10^{-34}\\,\\mathrm{Js}\\cdot2{,}9979\\cdot10^8\\,\\mathrm{\\tfrac ms}}{1{,}6022\\cdot10^{-19}\\,\\mathrm C\\cdot" ..
      T.sig(C, u * 1000, 3) .. "\\,\\mathrm V}", T.length(C, V.hc / (u * 1000), p) } }
  end
end
