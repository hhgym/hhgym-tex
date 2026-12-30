-- hhgym-atom-shells.lua -- Bohrsches Atommodell und Schalenmodell: \atomDraw
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   T.nucleus(C, s, p, kind, R)     Kern zeichnen, kind = point, charge, particles, symbol, none; liefert den Radius
--   T.cluster(z, n)                 Lage der Kernteilchen: { {x, y, proton}, .. } in Teilchenradien, Radius des Kerns
--   T.electron(C, p, style, name)   Elektron
--   T.models.<name>(q, m, C, args)  weitere Modelle der Bibliotheken fuer \atomDraw[model=<name>]
return function(T)
  local E, V, Lv = T.E, T.V, T.Lv
  local max, min, floor, abs, cos, sin, rad, sqrt, pi = math.max, math.min, math.floor, math.abs, math.cos, math.sin, math.rad, math.sqrt, math.pi
  T.models = {}
  T.modellibs = { democritus = "history", dalton = "history", thomson = "history", rutherford = "history", sommerfeld = "history",
    nagaoka = "history", cloud = "history", orbital = "orbitals", wave = "quantum" }
  local function pol(r, w) return { r * cos(rad(w)), r * sin(rad(w)) } end
  T.pol = pol

  function T.electron(C, p, style, name)
    C.o:node("atom electron" .. (style or ""), p, C.signs and "\\atomMinus" or "")
    if name then C.o:coordinate(name, p) end
  end

  local fixed = { [1] = { { 0, 0 } }, [2] = { { -0.8, 0 }, { 0.8, 0 } }, [3] = { { 0, 0.95 }, { -0.82, -0.47 }, { 0.82, -0.47 } },
    [4] = { { 0, 1.1 }, { -1.05, 0 }, { 1.05, 0 }, { 0, -1.0 } } }
  local memo = {}
  function T.cluster(z, n)
    local key = z .. "/" .. n
    if memo[key] then return table.unpack(memo[key]) end
    local a, P, R = z + n, {}, 0
    if fixed[a] then
      for i, p in ipairs(fixed[a]) do P[i] = { p[1], p[2] } R = max(R, sqrt(p[1] ^ 2 + p[2] ^ 2) + 1) end
    else
      -- Sonnenblumenmuster, von aussen nach innen gezeichnet wirkt es wie eine Kugel
      local f = a > 60 and 0.66 or 0.7
      for i = a, 1, -1 do
        local r, w = f * 1.12 * sqrt(i - 0.5), i * 2.39996323
        P[#P + 1] = { r * cos(w), r * sin(w) }
      end
      R = f * 1.12 * sqrt(a - 0.5) + 1
    end
    -- Protonen und Neutronen mischen
    local rng = require("hhgym-cas-num").rng(7 * z + n)
    local order = {}
    for i = 1, a do order[i] = i end
    if a > 4 then for i = a, 2, -1 do local j = rng.int(1, i) order[i], order[j] = order[j], order[i] end
    else order = ({ { 1 }, { 1, 2 }, { 1, 2, 3 }, { 1, 4, 2, 3 } })[a] end
    for i, j in ipairs(order) do P[j][3] = i <= z end
    memo[key] = { P, R }
    return P, R
  end
  function T.nucleus(C, s, p, kind, R)
    local o, m = C.o, C.m
    if kind == "none" then return 0 end
    if kind == "point" then o:node("atom nucleus point", p, "") return 0.08 end
    if kind == "charge" or kind == "symbol" then
      R = R or 0.36
      local text = kind == "charge" and T.math(s.z .. "+") or T.math("\\mathrm{" .. s.e.sym .. "}")
      o:node("atom nucleus, minimum size=" .. ("%.3f"):format(2 * R) .. "cm", p, text)
      return R
    end
    if kind ~= "particles" then T.warn("nucleus=" .. tostring(kind) .. " unbekannt (point, charge, symbol, particles, none)") return T.nucleus(C, s, p, "charge", R) end
    local P, big = T.cluster(s.z, s.n)
    local r = R and R / big or min(0.13, 0.95 / big)
    for _, t in ipairs(P) do
      local sign = r > 0.115 and t[3] and T.flag(m["nucleus signs"], true) and "+" or nil
      o:node((t[3] and "atom proton" or "atom neutron") .. ", minimum size=" .. ("%.3f"):format(2 * r) .. "cm", { p[1] + r * t[1], p[2] + r * t[2] },
        sign and "\\atomPlus{" .. ("%.2f"):format(r * 28.45 * 1.5) .. "}" or "")
    end
    return r * big
  end

  -- Besetzung: occupation={2,8,1} oder aus dem Element; shells=5 ergaenzt leere Schalen
  local letters = { "K", "L", "M", "N", "O", "P", "Q", "R" }
  T.shellletters = letters
  function T.occupation(m, s)
    if m.occupation then
      local r = {}
      for i, x in ipairs(T.list(m.occupation)) do r[i] = T.int(x, 0, 0, 200) end
      return r
    end
    return E.shells(E.configuration(s.z, s.electrons))
  end
  -- Radien und Zahl der Schalen
  local function geometry(m, s, need)
    local occ = T.occupation(m, s)
    local n = max(#occ, need or 1, m.shells and T.int(m.shells, 1, 1, 12) or 1)
    if m.shells and not need then n = max(1, T.int(m.shells, 1, 1, 12)) end
    local kind = m.nucleus or (s.electrons <= 1 and s.z <= 2 and "charge" or "charge")
    local R
    if m["nucleus radius"] then R = T.num(m["nucleus radius"], 0.36)
    elseif kind == "particles" then local _, big = T.cluster(s.z, s.n) R = min(0.13, 0.95 / big) * big
    else R = kind == "point" and 0.08 or kind == "none" and 0 or 0.36 end
    local r = {}
    if m.radii == "square" then
      local f = T.num(m.first, max(min(0.32, 2.7 / (n * n)), kind == "point" and 0.14 or R + 0.1))
      local size = T.num(m.size, nil)
      if size then f = size / (n * n) end
      for i = 1, n do r[i] = f * i * i end
    else
      if m.radii and m.radii ~= "equal" and not m.radii:find("[%d]") then T.warn("radii=" .. m.radii .. " unbekannt (equal, square oder eine Liste)") end
      local own = m.radii and m.radii:find("%d") and T.R.list(m.radii)
      local d = T.num(m.spacing, 0.45)
      local f = T.num(m.first, R + 0.4)
      if m.size and n > 1 then d = (T.num(m.size, 3) - f) / (n - 1) end
      for i = 1, n do r[i] = own and own[i] or (own and #own > 0 and own[#own] + (i - #own) * d) or f + (i - 1) * d end
    end
    return { occ = occ, n = n, r = r, R = R, kind = kind, rmax = r[n] }
  end
  local function angles(k, count, arrange, start)
    local a = {}
    if arrange == "pairs" then
      local groups = floor((count + 1) / 2)
      local sites = max(4, groups)
      if count <= 4 then for i = 1, count do a[i] = start + (i - 1) * 90 end
        if k == 1 and count == 2 then a = { start - 7, start + 7 } a.tight = true end
      else
        for i = 1, sites do
          local w = start + (i - 1) * 360 / sites
          local c = i <= count - sites and 2 or 1
          if c == 2 then a[#a + 1], a[#a + 2] = w - 1, w + 1 a.pair = a.pair or {} a.pair[#a - 1], a.pair[#a] = w, w else a[#a + 1] = w end
        end
      end
      return a
    end
    local shift = arrange == "aligned" and 0 or (k - 1) * 17
    for i = 1, count do a[i] = start + shift + (i - 1) * 360 / count end
    return a
  end

  T.known.atomDraw = { "blank;model;tilt;quantum numbers;seed;nucleus;nucleus radius;nucleus signs;radii;first;spacing;size;shells;occupation;holes;electrons;arrange;start;signs;" ..
    "labels;label angle;caption;valence;transitions;stages;" .. T.transitionkeys }
  local function maxshell(list)
    local n
    for _, s in ipairs(T.segments(list)) do
      for _, x in ipairs { s.from, s.to } do if type(x) == "number" then n = max(n or 1, x) end end
    end
    return n
  end

  -- Traeger fuer Uebergaenge im Atombild
  T.hosts.atomDraw = function(C, m, args)
    local s = T.species(args[1])
    local list = T.transitions(m.transitions)
    local G = geometry(m, s, not m.shells and maxshell(list) or nil)
    C.signs = T.flag(m.signs, false)
    local hydrogen = s.electrons == 1 or s.electrons == 0
    local H = { G = G, s = s }
    function H.energy(n)
      if hydrogen then return n == "inf" and 0 or type(n) == "number" and V.bohr(s.z, n, s.a) or nil end
      -- innere Schalen schwerer Atome: gemessene Roentgenkanten
      local x = s.e.edges
      if s.z >= 11 and x and x.K then
        if n == "inf" then return 0 elseif n == 1 then return -x.K
        elseif n == 2 and s.e.xray.ka1 then return s.e.xray.ka1 - x.K
        elseif n == 3 and s.e.xray.kb1 then return s.e.xray.kb1 - x.K end
      end
      return nil
    end
    function H.order(n) return n == "inf" and 1e9 or type(n) == "number" and n >= 1 and n or nil end
    local function radius(n) return n == "inf" and G.rmax + 0.8 or G.r[n] or G.rmax + 0.45 * (n - G.n) end
    H.full = s.electrons > 1
    local function direction(t, i, n) return t.m.angle and T.num(t.m.angle, 60) - (t.j - 1) * 32 or 60 - (i - 1) * (n > 6 and 360 / n or 48) end
    function H.spot(t, _, i, n, which) return pol(radius(t[which]), direction(t, i, n)) end
    function H.draw(t, kind, nm, dE, i, n)
      local o, tm = C.o, t.m
      local w = direction(t, i, n)
      local a, b = radius(t.from), radius(t.to)
      local pa, pb = pol(a, w), pol(b, w)
      if t.first then o:node("atom electron ghost" .. t.hot, pa, "")
      else                                                  -- auf der Bahn weiter bis zur neuen Stelle
        o:param("atom orbit move", function(x) return a * cos(x), a * sin(x) end, function(x) return -a * sin(x), a * cos(x) end, rad(w + 32), rad(w), 4)
        o:node("atom electron ghost" .. t.hot, pa, "")
      end
      local sg = b > a and 1 or -1
      local pa2, pb2 = pol(a + sg * 0.09, w), pol(b - sg * 0.1, w)
      o:line("atom transition, atom " .. (sg > 0 and "excitation" or "decay") .. " arrow" .. t.hot .. (tm.style and "," .. tm.style or ""), pa2, pb2)
      if t.last or t.to == "inf" then T.electron(C, pb, t.hot, C.name .. "-t" .. i) end
      if tm.photon == "false" then return end
      local L = T.num(tm.length, 1.0)
      local mid = (max(a, b) + min(a, b)) / 2
      if t.from == "inf" or t.to == "inf" then mid = (radius(G.n) + min(a, b)) / 2 end
      local turn = tm.side == "left" and 1 or -1
      local far, near = pol(max(G.rmax, mid) + L, w + turn * 24), pol(mid, w + turn * min(8, 5 / mid))
      local label = T.photonlabel(C, tm, nm, dE)
      local out = kind == "emission" or kind == "recombination"
      local lw = w + turn * 24
      if kind:find("collision") then
        o:line("atom collision electron" .. t.hot, far, near)
        T.electron(C, far, t.hot)
        o:line("atom collision electron" .. t.hot, near, pol(G.rmax + 0.7, w + turn * 52))
        label = tm.label and tm.label ~= "wavelength" and label or T.math("\\mathrm e^-")
        if tm.label == "none" then label = nil end
      elseif kind == "deexcitation" then label = nil
      else T.photon(C, out and near or far, out and far or near, nm, t.hot, tm.color) end
      if label then
        local x = ((lw + 180) % 360 - 180)
        local anchor = abs(x) < 40 and "west" or abs(x) > 140 and "east" or x > 0 and (abs(x) < 90 and "south west" or "south east") or (abs(x) < 90 and "north west" or "north east")
        o:node("atom transition label, anchor=" .. anchor .. t.hot, pol(max(G.rmax, mid) + L + 0.05, lw), label)
      end
    end
    return H
  end

  local function shellmodel(filled)
    return function(q, m, C, args)
      local s, o = T.species(args[1]), C.o
      C.name = type(m.name) == "string" and m.name or "atom"
      local H = T.hosts.atomDraw(C, m, args)
      local G = H.G
      local list = T.transitions(m.transitions)
      local start = T.num(m.start, 90)
      C.staged = T.flag(m.stages, true)
      -- Schalen
      if C.staged then T.stage(C, 1) end
      if filled then
        for i = G.n, 1, -1 do
          o:emit("\\path[atom shell " .. ((i - 1) % 7 + 1) .. ", atom shell] " .. o:co { 0, 0 } .. " circle[radius=" .. ("%.4f"):format(G.r[i]) .. "];")
        end
      end
      for i = G.n, 1, -1 do
        o:track(G.r[i], G.r[i]) o:track(-G.r[i], -G.r[i])
        if not filled then
          o:emit("\\draw[atom orbit] (0,0) circle[radius=" .. ("%.4f"):format(G.r[i]) .. "];")
        end
      end
      T.nucleus(C, s, { 0, 0 }, G.kind, m["nucleus radius"] and G.R or nil)
      o:coordinate(C.name .. "-nucleus", { 0, 0 })
      -- Elektronen; Atome mit einem Elektron und Uebergaengen zeigen nur das springende
      local show = m.electrons or (#list > 0 and s.electrons == 1 and "none" or "all")
      if T.flag(m.blank, false) and not C.solutions then show = "none" end
      local arrange = m.arrange or "even"
      local holes = {}
      for _, x in ipairs(T.list(m.holes)) do holes[tonumber(x) or 0] = (holes[tonumber(x) or 0] or 0) + 1 end
      local spots = {}
      local last = 0
      for i, c in ipairs(G.occ) do if c > 0 then last = i end end
      for i = 1, G.n do
        local hs = holes[i] or 0
        local c = (G.occ[i] or 0)
        local r = G.r[i]
        spots[i] = {}
        if show ~= "none" and (show ~= "valence" or i == last) and c > 0 then
          if C.staged then T.stage(C, 1 + i) end
          local A = angles(i, c, arrange, start)
          for j, w in ipairs(A) do
            if A.pair and A.pair[j] then w = A.pair[j] + (w - A.pair[j]) * math.deg(0.1 / r) elseif A.tight then w = start + (j * 2 - 3) * math.deg(0.1 / r) end
            spots[i][j] = w
            local p = pol(r, w)
            if j > c - hs then o:node("atom hole", p, "") o:coordinate(C.name .. "-" .. i .. "-" .. j, p)
            else T.electron(C, p, i == last and T.flag(m.valence, false) and ", atom valence electron" or "", C.name .. "-" .. i .. "-" .. j) end
          end
        end
      end
      -- Beschriftung der Schalen an einer freien Stelle
      local kind = m.labels
      if kind and kind ~= "none" and kind ~= "false" then
        if kind == true then kind = "letters" end
        for i = 1, G.n do
          local text = kind == "letters" and T.math("\\mathrm{" .. (letters[i] or i) .. "}") or kind == "n" and T.math("n=" .. i) or kind == "occupation" and T.math(tostring(G.occ[i] or 0)) or
            kind == "count" and T.math((G.occ[i] or 0) .. "\\,\\mathrm e^-") or kind == "radius" and T.math(T.length(C, V.radius(s.z, i, s.a) / 1000, 3))
          if not text then
            local own = T.list(kind)
            text = own[i]
            if #own <= 1 and i == 1 and not kind:find(",") then T.warn("labels=" .. kind .. " unbekannt (letters, n, occupation, count, radius, none)") end
          end
          if text and text ~= "" then
            if C.staged then T.stage(C, 1 + i) end
            local base = T.num(m["label angle"], -45)
            local best, bw = -1, base
            for _, d in ipairs { 0, -8, 8, -16, 16, -24, 24 } do
              local clear = 1e9
              for _, w in ipairs(spots[i]) do local x = abs((w - base - d + 180) % 360 - 180) clear = min(clear, rad(x) * G.r[i]) end
              if clear > 0.3 then clear = 0.3 end
              if clear > best + 1e-6 then best, bw = clear, base + d end
            end
            local r = G.r[i]
            if filled then r = (r + (G.r[i - 1] or G.R)) / 2 end
            o:node("atom shell label", pol(r, bw), text)
          end
        end
      end
      if m.caption and m.caption ~= "none" then
        if C.staged then o:stage(1) end
        local c = m.caption
        local name = C.lang == "de" and s.e.de or s.e.en
        local text = (c == true or c == "symbol") and T.math(T.symbol(s)) or c == "name" and name or c == "both" and name .. " " .. T.math(T.symbol(s)) or T.K.stripbraces(c)
        o:node("atom caption, anchor=north", { 0, -G.rmax - 0.18 }, text)
      end
      if #list > 0 then C.stagebase = C.staged and show ~= "none" and #G.occ + 1 or 1 T.drawtransitions(C, H, list) end
    end
  end
  T.models.bohr = shellmodel(false)
  T.models.shell = shellmodel(true)
  function T.cmd.atomDraw(q, m, C, args)
    local model = m.model or "bohr"
    local f = T.models[model]
    if not f then
      if T.modellibs[model] then T.warn("model=" .. model .. " braucht die Bibliothek " .. T.modellibs[model] .. ": \\hhgymuselibrary{atom}{" .. T.modellibs[model] .. "}")
      else T.warn("model=" .. tostring(model) .. " unbekannt") end
      f = T.models.bohr
    end
    f(q, m, C, args)
  end
end
