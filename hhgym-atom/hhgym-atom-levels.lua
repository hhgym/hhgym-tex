-- hhgym-atom-levels.lua -- einfaches Niveauschema: \atomLevels (ein Elektron oder eigene Energien)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   T.levelarrow(C, t, kind, nm, dE, x, y1, y2, o)  Uebergang im Schema mit Photon oder Stoss
return function(T)
  local V, Lv, B = T.V, T.Lv, T.B
  local max, min, floor, abs, huge = math.max, math.min, math.floor, math.abs, math.huge
  T.greek = { "\\alpha", "\\beta", "\\gamma", "\\delta", "\\varepsilon", "\\zeta", "\\eta", "\\vartheta", "\\iota", "\\kappa" }

  T.known.atomLevels = { "energies;names;limit;series;lines;nmax;scale;height;width;axis;zero;energy unit;labels;continuum;dense;grid;slots;transitions;" ..
    "series names;stages;caption;" .. T.transitionkeys }

  -- Pfeil im Schema: x, y1 (Anfang), y2 (Ende); ein Photon laeuft waagerecht
  function T.levelarrow(C, t, kind, nm, dE, x, y1, y2, x0)
    local o, tm = C.o, t.m
    local out = kind == "emission" or kind == "recombination"
    local up = y2 > y1
    local region, col = T.light(nm)
    local style = "atom transition, atom " .. (up and "excitation" or "decay") .. " arrow, atom " .. region .. " line" ..
      ((kind:find("coll") or kind == "deexcitation") and ", atom collision arrow" or ", draw=" .. (tm.color or col)) .. t.hot .. (tm.style and "," .. tm.style or "")
    o:line(style, { x0 or x, y1 }, { x, y2 })
    if t.first and tm.dots ~= "false" then o:node("atom electron ghost" .. t.hot, { x0 or x, y1 }, "") end
    if t.last then T.electron(C, { x, y2 }, t.hot, C.name .. "-t" .. t.k .. "-" .. t.j) end
    local L, ym = T.num(tm.length, 1.1), (y1 + y2) / 2
    local xm = ((x0 or x) + x) / 2
    local label = T.photonlabel(C, tm, nm, dE)
    if kind:find("collision") then
      -- Elektron kommt schnell an und fliegt langsamer weiter
      local d = min(0.35, abs(y2 - y1) / 2.5)
      o:line("atom collision electron" .. t.hot, { xm - L, ym + d }, { xm - 0.1, ym })
      T.electron(C, { xm - L, ym + d }, t.hot)
      o:line("atom collision electron, atom slow electron" .. t.hot, { xm - 0.1, ym }, { xm - 0.65 * L, ym - d })
      if label and tm.label and tm.label ~= "wavelength" then o:node("atom transition label, anchor=east" .. t.hot, { xm - L - 0.08, ym + d }, label) end
      return
    end
    if kind == "deexcitation" then return end
    if tm.photon == "false" then
      if label then o:node("atom transition label, anchor=" .. (tm.side == "left" and "east" or "west") .. t.hot, { xm + (tm.side == "left" and -0.08 or 0.08), ym }, label) end
      return
    end
    local sg = (out and 1 or -1) * (tm.side == "left" and out and -1 or tm.side == "right" and not out and -1 or 1)
    local far, near = { xm + sg * L, ym }, { xm + sg * 0.07, ym }
    T.photon(C, out and near or far, out and far or near, nm, t.hot, tm.color)
    -- Beschriftung ueber der Welle, damit das Schema schmal bleibt
    if label then o:node("atom transition label, anchor=south " .. (sg > 0 and "west" or "east") .. t.hot, { xm + sg * 0.06, ym + 0.1 }, label) end
  end

  local units = { eV = { 1, "\\mathrm{eV}" }, aJ = { 0.1602176634, "\\mathrm{aJ}" }, J = { 1.602176634e-19, "\\mathrm{J}" },
    ["cm-1"] = { nil, "\\mathrm{cm^{-1}}" }, zJ = { 160.2176634, "\\mathrm{zJ}" } }
  function T.energyunit(m)
    local u = m["energy unit"] or "eV"
    if not units[u] then T.warn("energy unit=" .. u .. " unbekannt (eV, aJ, J, zJ, cm-1)") u = "eV" end
    return units[u][1] or 1 / (V.hc * 1e-7), units[u][2], u
  end

  -- Niveaus und Lage
  local function layout(m, name)
    local G = { h = T.num(m.height, m.series and 8 or 7), L = {}, custom = m.energies ~= nil }
    if G.custom then
      local en = T.numbers(m.energies)
      local names = T.list(m.names)
      for i, e in ipairs(en) do G.L[i] = { n = i, e = e, name = names[i] or "E_{" .. (i - 1) .. "}" } end
      G.limit = T.num(m.limit, nil)
      local lo, hi = en[1], G.limit or en[#en]
      G.base, G.top = lo, hi
      if hi == lo then hi = lo + 1 end
      if m.scale == "even" then
        local n = #en + (G.limit and 1 or 0)
        for i, l in ipairs(G.L) do l.y = G.h * (i - 1) / max(1, n - 1) end
        G.yinf = G.h
      else
        G.scale = function(e) return G.h * (e - lo) / (hi - lo) end
        for _, l in ipairs(G.L) do l.y = G.scale(l.e) end
        G.yinf = G.limit and G.h
      end
      return G
    end
    local s = T.species(name)
    if s.electrons ~= 1 then
      if s.charge == 0 and s.z > 1 then T.warn("\\atomLevels zeichnet Atome mit einem Elektron oder energies={..}; fuer " .. s.e.sym .. " gibt es \\atomTerms (Bibliothek terms)")
        s = T.species("H")
      elseif s.electrons ~= 1 then T.warn("\\atomLevels: " .. name .. " hat nicht genau ein Elektron") s = T.species("H") end
    end
    G.s = s
    local n = T.int(m.nmax, 7, 1, 30)
    G.e1 = V.bohr(s.z, 1, s.a)
    G.limit, G.base, G.top = 0, G.e1, 0
    local p = m.scale == "stretched" and 1 or 2
    if m.scale and m.scale ~= "energy" and m.scale ~= "stretched" and m.scale ~= "even" then T.warn("scale=" .. m.scale .. " unbekannt (energy, stretched, even)") end
    if m.scale ~= "even" then G.scale = function(e) return G.h * (1 - (e / G.e1) ^ (p / 2)) end end
    for i = 1, n do
      local e = V.bohr(s.z, i, s.a)
      G.L[i] = { n = i, e = e, name = "n=" .. i, y = G.scale and G.scale(e) or G.h * (i - 1) / n }
    end
    G.yinf = G.h
    return G
  end
  local function seriesof(m) return m.series and T.numbers(m.series) or {} end
  local function width(m, segs)
    local ser = seriesof(m)
    if #ser > 0 then
      local k = T.int(m.lines, 4, 1, 12)
      local d = 0.36
      local block = k * d + 0.75
      return T.num(m.width, #ser * block), ser, k, block, d
    end
    local slots = T.num(m.slots, max(segs, 3))
    return T.num(m.width, max(3.5, slots * 1.7 + 0.4)), ser, slots
  end
  T.hosts.atomLevels = function(C, m, args)
    local list = T.transitions(m.transitions)
    local segs = #T.segments(list)
    local G = layout(m, args[1])
    local W, ser, slots = width(m, segs)
    local H = { G = G, W = W, ser = ser }
    function H.energy(n) return n == "inf" and G.limit or G.L[n] and G.L[n].e or not G.custom and type(n) == "number" and V.bohr(G.s.z, n, G.s.a) or nil end
    function H.order(n)
      if n == "inf" then return G.limit and 1e9 end
      return type(n) == "number" and (G.L[n] or not G.custom) and n or nil
    end
    local function y(n)
      if n == "inf" then return G.yinf + 0.4 end
      return G.L[n] and G.L[n].y or G.scale and G.scale(V.bohr(G.s.z, n, G.s.a)) or G.h
    end
    H.y = y
    local step = #ser == 0 and (W - 0.4) / max(slots, 1) or 1.2
    local function place(t, kind, i)
      local out = kind == "emission" or kind == "recombination"
      return t.m.x and T.num(t.m.x, 0) or 0.2 + step * (i - 0.5) + (out and -0.45 or 0.45) * min(1, step / 1.6)
    end
    function H.spot(t, kind, i, _, which) return { place(t, kind, i), y(t[which]) } end
    function H.draw(t, kind, nm, dE, i)
      T.levelarrow(C, t, kind, nm, dE, place(t, kind, i), y(t.from), y(t.to))
    end
    return H
  end

  function T.cmd.atomLevels(q, m, C, args)
    local o = C.o
    local H = T.hosts.atomLevels(C, m, args)
    local G, W = H.G, H.W
    local f, unit, uname = T.energyunit(m)
    C.staged = T.flag(m.stages, true)
    local zero = m.zero == "ground" and G.base or 0
    if m.zero and m.zero ~= "ground" and m.zero ~= "ionisation" then T.warn("zero=" .. m.zero .. " unbekannt (ground, ionisation)") end
    -- Kontinuum
    if G.limit and m.continuum ~= "false" then
      o:rect("atom continuum", 0, G.yinf, W, G.yinf + 0.7)
      o:line("atom limit", { 0, G.yinf }, { W, G.yinf })
    end
    if not G.custom and m.dense ~= "false" and m.scale ~= "even" then
      local y0 = G.L[#G.L].y
      for n = #G.L + 1, 60 do
        local y = H.y(n)
        if y - y0 < 0.035 or G.h - y < 0.02 then break end
        o:line("atom level dense", { 0, y }, { W, y })
        y0 = y
      end
    end
    for _, l in ipairs(G.L) do
      o:line("atom level", { 0, l.y }, { W, l.y })
      o:coordinate(C.name .. "-" .. l.n, { W, l.y })
      o:coordinate(C.name .. "-" .. l.n .. "-left", { 0, l.y })
    end
    -- Beschriftung
    local axis = m.axis or "none"
    if axis == true then axis = "energy" end
    local labels = m.labels or (axis == "none" and "both" or "n")
    local digits = T.int(m.digits, 4, 1, 10)
    local left, right = {}, {}
    -- Zahl eigener Energien wie angegeben, berechnete mit fester Stellenzahl
    local function number(e) return G.custom and not m.digits and f == 1 and T.dec(C, ("%.8g"):format(e)) or T.sig(C, e * f, digits) end
    local ylast = -1
    for i, l in ipairs(G.L) do
      if l.y - ylast < 0.13 or G.limit and G.yinf - l.y < 0.13 and i > 1 or ylast == huge then ylast = huge goto skip end
      ylast = l.y
      if labels == "both" or labels == "n" or labels == "name" then left[#left + 1] = { y = l.y, text = T.math(l.name) } end
      if labels == "both" or labels == "energy" then
        right[#right + 1] = { y = l.y, text = T.math(number(l.e - zero) .. "\\," .. unit) }
      end
      ::skip::
    end
    if G.limit and labels ~= "none" then
      if labels ~= "energy" then left[#left + 1] = { y = G.yinf, text = T.math(G.custom and "E_\\infty" or "n=\\infty") } end
      if labels == "both" or labels == "energy" then right[#right + 1] = { y = G.yinf, text = T.math((G.limit == zero and "0" or number(G.limit - zero)) .. "\\," .. unit) } end
    end
    local gap = 0.36
    Lv.label(o, { items = left, x = 0, side = "left", gap = gap, style = "atom level label", line = "atom label line", lead = 0.2 })
    Lv.label(o, { items = right, x = W, side = "right", gap = gap, style = "atom level label", line = "atom label line", lead = 0.2 })
    -- Achsen
    local ya, yb = 0, (G.limit and G.yinf or G.h) + 0.7
    if G.scale and axis ~= "none" then
      local function make(side, factor, title, scale)
        local lo, hi = (G.base - zero) * factor, (G.top - zero) * factor
        local st = T.num(m["tick step"], nil) or B.nice(hi - lo, max(2, floor(G.h / 0.9)))
        if m.scale == "stretched" then st = st * 2 end
        Lv.axis(o, { style = "atom", side = side, x = side == "left" and (#left > 0 and -1.25 or -0.25) or W + (#right > 0 and 1.9 or 0.25), y1 = ya, y2 = yb, from = lo, to = hi, step = st,
          scale = function(v) return G.scale(v / factor + zero) end, grid = T.flag(m.grid) and side == "left" and { 0, W } or nil,
          tick = function(v) return T.math(T.dec(C, ("%.6g"):format(v)):gsub("e%+?(%-?)0*(%d+)", "\\cdot10^{%1%2}")) end, title = title })
      end
      local inword = T.say(C, "in", "in")
      local wn = 1 / (V.hc * 1e-7) / 1000
      local E = T.math("E") .. " " .. inword .. " " .. T.math(unit)
      local nu = "$\\tilde\\nu$ " .. inword .. " $10^3\\,\\mathrm{cm^{-1}}$"
      if axis == "both" then make("left", wn, nu) make("right", f, E)
      elseif axis == "wavenumber" then make("left", wn, nu)
      elseif axis == "energy" or axis == "eV" then make("left", f, E)
      else T.warn("axis=" .. tostring(axis) .. " unbekannt (energy, wavenumber, both, none)") end
    elseif axis ~= "none" then T.warn("axis braucht scale=energy oder stretched") end
    -- Serien
    local _, ser, k, block, d = width(m, 0)
    if #ser > 0 then
      local own = T.list(m["series names"])
      for i, n in ipairs(ser) do
        n = floor(n + 0.5)
        local hot = C.staged and T.stage(C, 1 + i) or ""
        local x0 = (i - 1) * block + 0.25
        local yn = H.y(n)
        local w0 = block / (W / #ser) if W ~= #ser * block then x0 = (i - 1) * W / #ser + 0.25 end
        for j = 1, k do
          local nu = n + j
          local tight = n > 1 and yn - H.y(n - 1) < 0.35
          local e1, e2 = H.energy(nu), H.energy(n)
          if e1 and e2 then
            local nm = V.wavelength(e1 - e2)
            local region, col = T.light(nm)
            local x, yt = x0 + (j - 1) * d, H.y(nu)
            o:line("atom transition, atom series arrow, atom " .. region .. " line, draw=" .. col .. hot, { x, yt }, { x, yn })
            local lab = m.label or "greek"
            if (lab == "greek" or lab == "both") and T.greek[j] and not tight then o:node("atom series letter, anchor=north" .. hot, { x, yn - 0.03 }, T.math(T.greek[j])) end
            if (lab == "wavelength" or lab == "both") and yt - yn > 1.5 then
              o:node("atom line label, rotate=90" .. hot, { x, (yn + yt) / 2 }, T.math(T.length(C, T.shown(m, nm), T.int(m.digits, 4, 1, 10), m.unit)))
            end
          end
        end
        if G.limit then o:line("atom transition, atom series limit" .. hot, { x0 + k * d, G.yinf }, { x0 + k * d, yn }) end
        local name = own[i] or V.series[n]
        if name and m["series names"] ~= "none" then
          o:node("atom series label, fill=white, anchor=north" .. hot, { x0 + k * d / 2, yn - ((m.label == "none" or m.label == "wavelength" or n > 1 and yn - H.y(n - 1) < 0.35) and 0.06 or 0.36) }, name)
        end
      end
      C.stagebase = 1 + #ser
    end
    if m.caption and m.caption ~= "none" then
      local t = m.caption == true and (G.s and T.math(T.symbol(G.s, { mass = false, number = false })) or "") or T.K.stripbraces(m.caption)
      o:stage(1) o:node("atom caption, anchor=north", { W / 2, -0.2 }, t)
    end
    T.drawtransitions(C, H, T.transitions(m.transitions))
  end
end
