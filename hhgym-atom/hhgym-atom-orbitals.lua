-- hhgym-atom-orbitals.lua -- Orbitale: \atomOrbital, \atomHybrid, \atomDraw[model=orbital]
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local V, E, D, K = T.V, T.E, T.D, T.K
  local W = require("hhgym-atom-calc-wave")
  local G = require("hhgym-atom-calc-render")
  local max, min, floor, abs, sqrt = math.max, math.min, math.floor, math.abs, math.sqrt
  local count = 0
  local function file(C) C.nfile = (C.nfile or 0) + 1 return (C.q.outfile:gsub("%.tex$", "")) .. (C.nfile > 1 and "-" .. C.nfile or "") .. ".png" end
  local function rgb(v, d)
    local r = {}
    if type(v) == "string" then for x in v:gmatch("[%d%.]+") do r[#r + 1] = tonumber(x) end end
    if #r ~= 3 then
      if not T.bw then return d end                        -- Schwarzweissdruck: das Vorzeichen als hell und dunkel
      local g = d[1] > 0.5 and 0.28 or 0.82
      return d[1] < 0.1 and { 0.2, 0.2, 0.2 } or { g, g, g }
    end
    if max(r[1], r[2], r[3]) > 1 then for i = 1, 3 do r[i] = r[i] / 255 end end
    return r
  end
  local function image(C, f, S) C.o:track(-S, -S) C.o:track(S, S) C.o:emit(("\\atomImage{%s}{%.4f}{%.4f}{%.4f}{%.4f}"):format(f, -S, -S, S, S)) end
  local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end

  -- Achsen: erst die verdeckten Teile hinter dem Bild, danach die sichtbaren darueber
  local axisnames = { "x", "y", "z" }
  local function axes(C, View, S, R, hidden, front)
    local o, len = C.o, 1.12
    for i = 1, 3 do
      local d = { 0, 0, 0 } d[i] = 1
      local a, b = dot(d, View.r), dot(d, View.u)
      if sqrt(a * a + b * b) > 0.08 then
        if not front then o:line("atom orbital axis", { -len * 0.95 * S * a, -len * 0.95 * S * b }, { len * S * a, len * S * b })
        else
          local run, n = nil, 80
          for k = -n, n do
            local t = len * k / n
            local vis = not hidden({ d[1] * t * R, d[2] * t * R, d[3] * t * R })
            if vis then run = run or { k } run[2] = k end
            if run and (not vis or k == n) then
              if run[2] > run[1] then
                local t1, t2 = max(-0.95 * len, len * run[1] / n), len * run[2] / n
                o:line("atom orbital axis, " .. (run[2] == n and "atom axis arrow" or "-"), { t1 * S * a, t1 * S * b }, { t2 * S * a, t2 * S * b })
              end
              run = nil
            end
          end
          o:node("atom axis label", { (len * S + 0.16) * a / max(0.35, sqrt(a * a + b * b)) * sqrt(a * a + b * b) ^ 0.0 * max(0.35, sqrt(a * a + b * b)), (len * S + 0.16) * b }, T.math(axisnames[i]))
        end
      end
    end
  end
  local cuts = {
    octant = function(V0) -- das Achtel, das zum Betrachter zeigt
      local s = { V0.w[1] >= 0 and 1 or -1, V0.w[2] >= 0 and 1 or -1, V0.w[3] >= 0 and 1 or -1 }
      return function(x, y, z) return x * s[1] > 0 and y * s[2] > 0 and z * s[3] > 0 end
    end,
    quarter = function(V0) local a, b = V0.w[1] >= 0 and 1 or -1, V0.w[2] >= 0 and 1 or -1 return function(x, y) return x * a > 0 and y * b > 0 end end,
    half = function(V0)
      if abs(V0.w[1]) > abs(V0.w[2]) then local a = V0.w[1] >= 0 and 1 or -1 return function(x) return x * a > 0 end end
      local b = V0.w[2] >= 0 and 1 or -1 return function(_, y) return y * b > 0 end
    end,
  }
  local views = { surface = true, dots = true, density = true, contour = true }
  local known = "show;view;probability;size;range;resolution;points;seed;axes;cut;plane;nodes;labels;z;gamma;plus;minus;caption;scale;frame;signs"
  T.known.atomOrbital = { known }
  T.known.atomHybrid = { known .. ";only" }
  local function setup(C, m)
    local v = m.view and T.R.list((m.view:gsub("[{},]+", ","):gsub("^,", ""):gsub(",$", ""))) or {}
    C.nfile = 0
    return G.view(v[1] or 35, v[2] or 22), { rgb(m.plus, { 0.86, 0.22, 0.16 }), rgb(m.minus, { 0.12, 0.42, 0.78 }) }
  end

  function T.cmd.atomOrbital(q, m, C, args)
    local o = C.o
    local Z = T.num(m.z, 1)
    local O = W.orbital(args[1], Z)
    if not O then T.warn("Orbital '" .. args[1] .. "' gibt es nicht; Beispiele: 1s, 2px, 3dz2, 3dx2-y2, 4fxyz") O = W.orbital("1s", Z) end
    local View, col = setup(C, m)
    local show = m.show or "surface"
    if not views[show] then T.warn("show=" .. show .. " unbekannt (surface, dots, density, contour)") show = "surface" end
    local S = T.num(m.size, 3.2) / 2
    local p = T.num(m.probability, 90)
    if p > 1 then p = p / 100 end
    p = max(0.05, min(0.99, p))
    local one = T.flag(m.signs, true) and col or { col[1], col[1] }
    if show == "surface" then
      local c = W.level(O, p)
      -- Ausdehnung der Flaeche
      local R = T.num(m.range, nil)
      if not R then
        R = 0
        for i = 0, 40 do for j = 0, 24 do
          local t, f = math.pi * i / 40, 2 * math.pi * j / 24
          local x, y, z = math.sin(t) * math.cos(f + 1e-3), math.sin(t) * math.sin(f + 1e-3), math.cos(t)
          for k = 60, 1, -1 do local r = O.bound * 1.5 * k / 60 if r <= R then break end if O.psi(r * x, r * y, r * z) ^ 2 > c then R = r break end end
        end end
        R = R * 1.06
      end
      local cut = m.cut and m.cut ~= "false" and (cuts[m.cut == true and "octant" or m.cut] or cuts.octant)(View) or nil
      if m.axes ~= "false" then axes(C, View, S, R, nil, false) end
      local f = file(C)
      local hidden = G.surface(f, { O }, c, R, View, { size = T.int(m.resolution, 300, 40, 1200), colors = one, cut = cut, steps = 60 + 25 * O.n })
      image(C, f, S)
      if m.axes ~= "false" then axes(C, View, S, R, hidden, true) end
    else
      local R = T.num(m.range, O.bound * (O.l == 0 and 0.95 or 0.9))
      local plane = m.plane or (O.Y(0.6, 0, 0.8) == 0 and O.Y(0.8, 0, 0.6) == 0 and (abs(O.Y(0.6, 0.8, 0)) > 1e-6 and "xy" or "yz")) or "xz"
      if plane ~= "xz" and plane ~= "xy" and plane ~= "yz" then T.warn("plane=" .. plane .. " unbekannt (xz, xy, yz)") plane = "xz" end
      local at = { xz = function(a, b) return a, 0, b end, xy = function(a, b) return a, b, 0 end, yz = function(a, b) return 0, a, b end }
      local function f(a, b) return O.psi(at[plane](a, b)) end
      if show == "dots" then
        local n = file(C)
        if m.axes ~= "false" then axes(C, View, S, R, nil, false) end
        G.cloud(n, O, R, View, { size = 500, points = T.int(m.points, 3000, 10, 30000), seed = T.int(m.seed, 1, 0, 1e9), colors = one })
        image(C, n, S)
        if m.axes ~= "false" then for i = 1, 3 do local d = { 0, 0, 0 } d[i] = 1 local a, b = dot(d, View.r), dot(d, View.u) o:node("atom axis label", { (1.12 * S + 0.16) * a, (1.12 * S + 0.16) * b }, T.math(axisnames[i])) end end
      else
        if show == "density" then
          local n = file(C)
          -- die Spitze am Kern darf das uebrige Bild nicht verblassen lassen
          G.section(n, f, R, { size = T.int(m.resolution, 260, 40, 1200), colors = one, gamma = T.num(m.gamma, 0.4) })
          image(C, n, S)
        else
          local tops = 0
          for i = -60, 60 do for j = -60, 60 do tops = max(tops, abs(f(R * i / 60 + 1e-4, R * j / 60 + 1e-4))) end end
          for k = 1, 6 do
            for s = 1, -1, -2 do
              local c = s * tops * 0.72 ^ (2 * k - 1)
              for _, l in ipairs(D.contour(function(a, b) return f(a, b) - c end, -R, R, -R, R, 90, 90)) do
                local P = {}
                for i, t in ipairs(l) do P[i] = { t[1] / R * S, t[2] / R * S } end
                o:poly("atom orbital contour, atom " .. (s > 0 and "plus" or "minus") .. " contour", P, l.closed)
              end
            end
          end
          o:track(-S, -S) o:track(S, S)
        end
        if m.nodes and m.nodes ~= "false" then
          for _, r in ipairs(W.zeros(O.R, R * 1e-3, R * 1.42, 500)) do
            if r < R then o:emit(("\\draw[atom orbital node] (0,0) circle[radius=%.4f];"):format(r / R * S)) end
          end
          -- Knotenflaechen durch den Kern: Nullstellen des Winkelanteils
          local function g(w) return (O.Y(at[plane](math.cos(w), math.sin(w)))) end
          for _, w in ipairs(W.zeros(g, 0.013, math.pi + 0.013, 360)) do
            local a = min(S / max(abs(math.cos(w)), 1e-9), S / max(abs(math.sin(w)), 1e-9))
            o:line("atom orbital node", { -a * math.cos(w), -a * math.sin(w) }, { a * math.cos(w), a * math.sin(w) })
          end
        end
        if m.axes ~= "false" then
          o:line("atom orbital axis, atom axis arrow", { -S, 0 }, { 1.12 * S, 0 }) o:line("atom orbital axis, atom axis arrow", { 0, -S }, { 0, 1.12 * S })
          o:node("atom axis label, anchor=west", { 1.12 * S, 0 }, T.math(plane:sub(1, 1))) o:node("atom axis label, anchor=south", { 0, 1.12 * S }, T.math(plane:sub(2, 2)))
        end
      end
      if T.flag(m.scale) then
        local st = T.B.nice(2 * R, 5)
        o:line("atom measure", { S - st / R * S, -S - 0.15 }, { S, -S - 0.15 })
        o:node("atom term label, anchor=north", { S - st / R * S / 2, -S - 0.18 }, T.math(T.dec(C, ("%g"):format(st)) .. "\\,a_0"))
      end
    end
    if m.caption and m.caption ~= "none" then
      o:node("atom caption, anchor=north", { 0, -S - (T.flag(m.scale) and 0.55 or 0.12) }, m.caption == true and T.math(O.tex) or K.stripbraces(m.caption))
    end
  end

  function T.cmd.atomHybrid(q, m, C, args)
    local o = C.o
    local H = W.hybrid(args[1], T.num(m.z, 1))
    if not H then T.warn("Hybrid '" .. args[1] .. "' gibt es nicht (sp, sp2, sp3)") H = W.hybrid("sp3", 1) args[1] = "sp3" end
    local View, col = setup(C, m)
    local c0 = { { 0.86, 0.22, 0.16 }, { 0.12, 0.42, 0.78 }, { 0.16, 0.6, 0.3 }, { 0.93, 0.6, 0.1 } }
    local S = T.num(m.size, 3.4) / 2
    local list, colors = {}, {}
    local only = m.only and D.set(table.concat(T.list(m.only), ";"))
    for i, h in ipairs(H) do
      if not only or only[tostring(i)] then
        list[#list + 1] = h
        if T.bw then local g = 0.05 + 0.2 * i c0[i] = { g, g, g } end
        local c = (only or m.plus) and #H > 0 and m.plus and col[1] or c0[i]
        colors[#colors + 1] = c
        colors[#colors + 1] = { 0.75 * c[1] + 0.2, 0.75 * c[2] + 0.2, 0.75 * c[3] + 0.2 }
      end
    end
    if #list == 0 then list = H end
    local p = T.num(m.probability, 50)
    if p > 1 then p = p / 100 end
    local c = W.level(H[1], p)
    local R = 0
    for k = 200, 1, -1 do local r, d = H[1].bound * 1.4 * k / 200, H[1].dir if H[1].psi(r * d[1], r * d[2], r * d[3]) ^ 2 > c then R = r * 1.12 break end end
    R = T.num(m.range, R)
    if m.axes == "true" or m.axes == true then axes(C, View, S, R, nil, false) end
    local f = file(C)
    local hidden = G.surface(f, list, c, R, View, { size = T.int(m.resolution, 300, 40, 1200), colors = colors, steps = 80 })
    image(C, f, S)
    if m.axes == "true" or m.axes == true then axes(C, View, S, R, hidden, true) end
    if m.caption and m.caption ~= "none" then
      o:node("atom caption, anchor=north", { 0, -S - 0.05 }, m.caption == true and T.math("\\mathrm{" .. args[1]:gsub("sp(%d)", "sp}^%1{") .. "}") or K.stripbraces(m.caption))
    end
  end

  -- Orbitalmodell eines ganzen Atoms: Elektronendichte aus Wasserstoff-Funktionen mit Slater-Ladung
  T.models.orbital = function(q, m, C, args)
    local s = T.species(args[1])
    C.name = type(m.name) == "string" and m.name or "atom"
    C.q = q C.nfile = C.nfile or 0
    local L = E.configuration(s.z, s.electrons)
    local S = T.num(m.size, 1.5)
    local F, R = {}, 1
    for i, x in ipairs(L) do
      local z = max(1, E.slater(s.z, L, x.n, x.l))
      F[i] = { x.count, W.radial(x.n, x.l, z) }
      R = max(R, W.rmax(x.n, x.l, z, 0.9))
    end
    -- r^2-Gewicht: so werden die Schalen sichtbar
    local tab = {}
    for i = 0, 800 do local r, d = R * 1.5 * i / 800 + 1e-6, 0 for _, x in ipairs(F) do d = d + x[1] * (x[2](r) * r) ^ 2 end tab[i] = sqrt(d) end
    local f = file(C)
    G.section(f, function(a, b) local r = sqrt(a * a + b * b) if r > R then return tab[min(800, floor(r / R / 1.5 * 800))] * max(0, 1 - (r / R - 1) * 6) end return tab[floor(r / R / 1.5 * 800)] end, R * 1.12,
      { size = 240, gamma = 0.55, colors = { rgb(m.color, { 0.08, 0.42, 0.62 }), { 0, 0, 0 } } })
    image(C, f, S)
    T.nucleus(C, s, { 0, 0 }, m.nucleus or "point")
    if m.caption and m.caption ~= "none" then C.o:node("atom caption, anchor=north", { 0, -S - 0.1 }, m.caption == true and T.math(T.symbol(s)) or K.stripbraces(m.caption)) end
  end
end
