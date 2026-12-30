-- hhgym-atom-reactions.lua -- atomare Prozesse Schritt fuer Schritt: \atomReaction
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Ein Prozess ist eine Besetzung der Schalen und eine Liste von Schritten. Ein Schritt ist eine Liste von
-- Bewegungen "von>nach" mit Schalennummern, in (freies Elektron kommt), out (Elektron fliegt weg) sowie
-- "photon in" und "photon out".
return function(T)
  local V, E, D, K = T.V, T.E, T.D, T.K
  local max, min, floor, abs, cos, sin, rad, sqrt = math.max, math.min, math.floor, math.abs, math.cos, math.sin, math.rad, math.sqrt
  local P, alias, names = {}, {}, {}
  T.reactions, T.reactionnames = P, names
  local function def(name, short, de, en, occ, shells, steps, tde, ten)
    P[name] = { name = name, short = short, de = de, en = en, occ = occ, shells = shells, steps = steps, tde = tde, ten = ten }
    names[#names + 1] = name
    if short then alias[short] = name end
  end
  def("direct ionisation", "DI", "Direkte Stoßionisation", "Direct ionisation", { 2, 2 }, 2, { "in>out, 2>out" }, { "Stoß" }, { "collision" })
  def("collision excitation", "CE", "Stoßanregung", "Collisional excitation", { 2, 1 }, 3, { "in>out, 2>3", "3>2, photon out" }, { "Stoß regt an", "Emission" }, { "collision excites", "emission" })
  def("multiple ionisation", "MI", "Mehrfachionisation", "Multiple ionisation", { 2, 3 }, 2, { "in>out, 2>out, 2>out" }, { "Stoß" }, { "collision" })
  def("excitation autoionisation", "EA", "Anregung mit Autoionisation", "Excitation-autoionisation", { 2, 1 }, 3, { "in>out, 1>3", "2>1, 3>out" },
    { "innere Anregung", "Autoionisation" }, { "inner excitation", "autoionisation" })
  def("resonant excitation double autoionisation", "REDA", "Resonante Anregung mit doppelter Autoionisation", "Resonant excitation, double autoionisation", { 2, 2, 1 }, 4,
    { "in>4, 1>4", "2>1, 4>out", "3>2, 4>out" }, { "Einfang und Anregung", "1. Autoionisation", "2. Autoionisation" }, { "capture and excitation", "1st autoionisation", "2nd autoionisation" })
  def("resonant excitation auto double ionisation", "READI", "Resonante Anregung mit gleichzeitiger Doppelionisation", "Resonant excitation, auto-double ionisation", { 2, 2, 1 }, 4,
    { "in>4, 1>4", "3>1, 4>out, 4>out" }, { "Einfang und Anregung", "Doppelionisation" }, { "capture and excitation", "double ionisation" })
  def("inner ionisation autoionisation", "IA", "Innere Ionisation mit Autoionisation", "Inner-shell ionisation, autoionisation", { 2, 2, 1 }, 3, { "in>out, 1>out", "2>1, 3>out" },
    { "Stoß trifft innen", "Autoionisation" }, { "inner-shell collision", "autoionisation" })
  def("dielectronic recombination", "DR", "Dielektronische Rekombination", "Dielectronic recombination", { 2 }, 3, { "in>3, 1>2", "2>1, photon out" },
    { "Einfang und Anregung", "Emission" }, { "capture and excitation", "emission" })
  def("trielectronic recombination", "TR", "Trielektronische Rekombination", "Trielectronic recombination", { 2 }, 3, { "in>3, 1>2, 1>2", "2>1, photon out", "2>1, photon out" },
    { "Einfang, zwei angeregt", "Emission", "Emission" }, { "capture, two excited", "emission", "emission" })
  def("radiative recombination", "RR", "Strahlungsrekombination", "Radiative recombination", { 2 }, 2, { "in>2, photon out" }, { "Einfang" }, { "capture" })
  def("three body recombination", "TBR", "Dreikörperrekombination", "Three-body recombination", { 2 }, 2, { "in>2, in>out" }, { "Einfang im Stoß" }, { "capture in a collision" })
  def("resonant excitation", "RE", "Resonante Anregung", "Resonant excitation", { 2 }, 3, { "in>3, 1>3", "3>2, 3>out", "2>1, photon out" },
    { "Einfang und Anregung", "Autoionisation", "Emission" }, { "capture and excitation", "autoionisation", "emission" })
  def("resonant scattering", "RES", "Resonante elastische Streuung", "Resonant elastic scattering", { 2 }, 3, { "in>3, 1>3", "3>1, 3>out" },
    { "Einfang und Anregung", "Autoionisation" }, { "capture and excitation", "autoionisation" })
  def("photoexcitation", "PE", "Anregung durch Licht", "Photoexcitation", { 2, 1 }, 3, { "photon in, 2>3", "3>2, photon out" }, { "Absorption", "Emission" }, { "absorption", "emission" })
  def("photoionisation", "PI", "Photoionisation", "Photoionisation", { 2, 2 }, 2, { "photon in, 2>out" }, { "Absorption" }, { "absorption" })
  def("auger effect", "AE", "Auger-Effekt", "Auger effect", { 2, 4 }, 2, { "photon in, 1>out", "2>1, 2>out" }, { "innere Photoionisation", "Auger-Elektron" }, { "inner photoionisation", "Auger electron" })
  def("x-ray fluorescence", "XRF", "Röntgenfluoreszenz", "X-ray fluorescence", { 2, 4 }, 2, { "photon in, 1>out", "2>1, photon out" }, { "innere Photoionisation", "$\\mathrm K_\\alpha$-Photon" }, { "inner photoionisation", "$\\mathrm K_\\alpha$ photon" })
  def("x-ray emission", "XE", "Charakteristische Röntgenstrahlung", "Characteristic X-rays", { 2, 4 }, 2, { "in>out, 1>out", "2>1, photon out" }, { "Stoß trifft innen", "$\\mathrm K_\\alpha$-Photon" }, { "inner-shell collision", "$\\mathrm K_\\alpha$ photon" })
  def("stimulated emission", "SE", "Stimulierte Emission", "Stimulated emission", { 2, 0, 1 }, 3, { "photon in, 3>2, photon out, photon out" }, { "Photon löst Emission aus" }, { "photon triggers emission" })
  for _, k in ipairs { { "auger", "auger effect" }, { "Auger effect", "auger effect" }, { "X-ray fluorescence", "x-ray fluorescence" }, { "excitation", "collision excitation" },
    { "ionisation", "direct ionisation" }, { "direct ionization", "direct ionisation" } } do alias[k[1]] = k[2] end

  T.known.atomReaction = { "view;size;gap;titles;title;final;shells;occupation;nucleus;only;stages;arrows;numbers;columns;atom" }
  local function parse(s)
    local r = {}
    for _, w in ipairs(K.splittop(K.stripbraces(s))) do
      w = K.trim(w)
      if w:find("^photon") then r[#r + 1] = { photon = w:find("out") and "out" or "in" }
      elseif w ~= "" then
        local a, b = w:match("^(%w+)%s*>%s*(%w+)$")
        if not a then T.warn("Bewegung '" .. w .. "' nicht lesbar, erwartet z. B. in>3, 2>1, 1>out, photon out")
        else r[#r + 1] = { from = tonumber(a) or a, to = tonumber(b) or b } end
      end
    end
    return r
  end
  local function own(text)
    local m = D.split(text, D.set("occupation;shells;steps;titles;title"))
    local R = { occ = T.numbers(m.occupation or "{2,1}"), steps = {}, tde = T.list(m.titles), de = m.title and K.stripbraces(m.title) or "", shells = T.int(m.shells, nil) }
    for i, s in ipairs(K.splittop(K.stripbraces(m.steps or ""))) do R.steps[i] = K.stripbraces(K.trim(s)) end
    R.ten, R.en = R.tde, R.de
    R.shells = R.shells or #R.occ
    return R
  end

  function T.cmd.atomReaction(q, m, C, args)
    local o = C.o
    local R = args[2] and args[2] ~= "" and own(args[2]) or P[args[1]] or P[alias[args[1]] or ""]
    if not R then
      T.warn("Prozess '" .. args[1] .. "' unbekannt; es gibt " .. table.concat(names, ", ") .. " und eigene mit \\atomDefineReaction")
      R = P["direct ionisation"]
    end
    local occ = m.occupation and T.numbers(m.occupation) or R.occ
    local n = T.int(m.shells, max(R.shells or 1, #occ), 1, 8)
    for _, s in ipairs(R.steps) do for _, w in ipairs(parse(s)) do for _, x in ipairs { w.from, w.to } do if type(x) == "number" then n = max(n, x) end end end end
    local size = T.num(m.size, 1.25)
    local levels = m.view == "levels"
    if m.view and m.view ~= "levels" and m.view ~= "atom" then T.warn("view=" .. m.view .. " unbekannt (atom, levels)") end
    -- Plaetze der Elektronen
    local slots, S = {}, {}
    for i = 1, n do slots[i] = i == 1 and 2 or max(levels and 4 or 8, occ[i] or 0) S[i] = {} end
    local function radius(i) return n == 1 and size or 0.42 * size + (size - 0.42 * size) * (i - 1) / (n - 1) end
    local function spot(i, k)
      if levels then
        local y = 2.4 * size * (1 - 1 / i ^ 1.15) / (1 - 1 / (n + 1) ^ 1.15) - size
        local w = 1.5 * size
        return { -w / 2 + w * (k - 0.5) / slots[i], y }
      end
      return T.pol(radius(i), (i == 1 and 90 or 22.5 + 45 * 0) + (k - 1) * 360 / slots[i] + (i - 2) * 11)
    end
    for i = 1, n do
      local c = occ[i] or 0
      -- gleichmaessig verteilt
      for j = 1, c do local k = levels and j or floor((j - 1) * slots[i] / c) + 1 S[i][k] = true end
    end
    local function free(i, near)
      local best, bd
      for k = 1, slots[i] do
        if not S[i][k] then local p = spot(i, k) local d = near and (p[1] - near[1]) ^ 2 + (p[2] - near[2]) ^ 2 or k if not bd or d < bd - 1e-9 then best, bd = k, d end end
      end
      return best
    end
    local function full(i, near)
      local best, bd
      for k = 1, slots[i] do
        if S[i][k] == true then local p = spot(i, k) local d = near and (p[1] - near[1]) ^ 2 + (p[2] - near[2]) ^ 2 or k if not bd or d < bd - 1e-9 then best, bd = k, d end end
      end
      return best
    end
    -- Richtung, in der ein Elektron davonfliegt: von seinem Platz weg, unten seitlich
    local function side(p, k)
      local w = math.deg(math.atan(p[2], p[1]))
      if w < -25 and w >= -100 then w = -22 elseif abs(w) > 145 or w < -100 then w = 145 end
      return w - 26 * k
    end
    local s = m.atom and T.species(m.atom) or nil
    C.staged = T.flag(m.stages, true)
    local reach = size + 0.75
    local step = 2 * reach + T.num(m.gap, 0.35)
    local steps = R.steps
    local total = #steps + (m.final == "false" and 0 or 1)
    local cols = T.int(m.columns, 99, 1, 99)
    local tt = m.titles == "none" and {} or m.titles and T.list(m.titles) or (C.lang == "de" and R.tde or R.ten) or {}
    local shown = 0
    for i = 1, total do
      local moves = steps[i] and parse(steps[i]) or {}
      local visible = not m.only or T.int(m.only, 1, 1, 99) == i
      local x, y = shown % cols * step, -floor(shown / cols) * (2 * reach + 0.7)
      if visible then
        if C.staged then o:stage(shown + 1) end
        if shown > 0 and m.arrows ~= "false" and shown % cols > 0 then o:line("atom reaction arrow", { x - step / 2 - 0.22, y }, { x - step / 2 + 0.22, y }) end
        shown = shown + 1
        o:open(("shift={(%.3f,%.3f)}"):format(x, y))
        for k = n, 1, -1 do
          if levels then local a = spot(k, 1) o:line("atom level", { -0.8 * size, a[2] - 0.0 }, { 0.8 * size, a[2] })
          else o:emit(("\\draw[atom orbit] (0,0) circle[radius=%.4f];"):format(radius(k))) end
        end
        o:track(-reach, -size) o:track(reach, size)
        if not levels then
          local kind = m.nucleus or (s and "symbol" or "point")
          if s then T.nucleus(C, s, { 0, 0 }, kind, 0.24 * size) else o:node("atom nucleus point", { 0, 0 }, "") end
        end
      end
      -- Bewegungen festlegen
      local arrows, hit, down, coming = {}, nil, nil, 0
      local taken = {}
      for _, w in ipairs(moves) do
        if type(w.from) == "number" then
          if not S[w.from] then T.warn("Schale " .. w.from .. " gibt es nicht") else
            local near = w.to == "out" and { size, size * 0.4 } or { size * 0.6, -size * 0.3 }
            local k = full(w.from, near)
            if not k then T.warn("Schale " .. w.from .. " hat kein Elektron mehr")
            else
              S[w.from][k] = "moving"
              local p = spot(w.from, k)
              w.p, w.k = p, k
              if w.to == "out" then
                local out = #taken
                taken[#taken + 1] = true
                w.q = levels and { p[1] + 0.25 * size, size + 0.95 } or T.pol(reach, side(p, out))
              elseif type(w.to) == "number" then
                local j = free(w.to, p)
                if not j then T.warn("Schale " .. w.to .. " ist voll") else S[w.to][j] = "new" w.q, w.j = spot(w.to, j), j end
              end
              hit = hit or p
              if type(w.to) == "number" and w.to < w.from and w.q then down = { (p[1] + w.q[1]) / 2, (p[2] + w.q[2]) / 2 } end
              arrows[#arrows + 1] = w
            end
          end
        end
      end
      for _, w in ipairs(moves) do
        if w.from == "in" then
          local a = { -reach, (levels and size + 0.85 or 0.35 * size) - 0.45 * size * coming }
          coming = coming + 1
          if w.to == "out" then
            local h = hit or { -0.3 * size, 0.2 * size }
            w.p, w.via, w.q = a, { h[1] - 0.14, h[2] + 0.12 }, levels and { reach, size + 0.45 } or T.pol(reach, 62)
          elseif type(w.to) == "number" then
            local j = free(w.to, a)
            if not j then T.warn("Schale " .. w.to .. " ist voll") else
              S[w.to][j] = "new" w.p, w.q, w.j = a, spot(w.to, j), j
              if w.to and not down then down = { (a[1] + w.q[1]) / 2, (a[2] + w.q[2]) / 2 } end
            end
          end
          if w.p and w.q then arrows[#arrows + 1] = w end
        end
      end
      if visible then
        -- Elektronen
        for k = 1, n do for j = 1, slots[k] do
          local v = S[k][j]
          if v == true or v == "moving" then T.electron(C, spot(k, j), v == "moving" and ", atom moving electron" or "")
          elseif v == "new" then o:node("atom electron ghost", spot(k, j), "") end
        end end
        local function short(p, q, a, b)
          local d = sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
          if d < 0.3 then return p, q end
          local ux, uy = (q[1] - p[1]) / d, (q[2] - p[2]) / d
          return { p[1] + a * ux, p[2] + a * uy }, { q[1] - b * ux, q[2] - b * uy }
        end
        for _, w in ipairs(arrows) do
          if w.q then
            if w.via then
              local a, b = short(w.p, w.via, 0.09, 0)
              o:line("atom reaction electron, -", a, b)
              o:line("atom reaction electron", w.via, w.q)
              T.electron(C, w.p)
            else
              local a, b = short(w.p, w.q, 0.09, w.to == "out" and 0 or 0.1)
              local style = w.from == "in" and "atom reaction electron" or w.to == "out" and "atom reaction electron" or "atom transition, atom " .. (w.to > w.from and "excitation" or "decay") .. " arrow"
              o:line(style, a, b)
              if w.from == "in" then T.electron(C, w.p) end
            end
            if w.to == "out" then T.electron(C, w.q) end
          end
        end
        local nout, instim = 0, nil
        for _, w in ipairs(moves) do
          if w.photon == "in" then
            local h = hit or { 0, 0 }
            local a = levels and { -reach, h[2] + 0.4 * size } or { -reach, 0.55 * size }
            if #moves > 2 then h = down or h end
            local a2, b2 = short(a, h, 0, 0.12)
            T.photon(C, a2, b2, nil)
          elseif w.photon == "out" then
            local p = down or { 0, 0 }
            nout = nout + 1
            local z = levels and { reach, p[2] + 0.3 - 0.45 * (nout - 1) } or T.pol(reach, -28 + 24 * (nout - 1))
            local a2, b2 = short(p, z, 0.08, 0)
            T.photon(C, a2, b2, nil)
          end
        end
        o:close()
        local text = steps[i] and tt[i] or not steps[i] and T.say(C, "Ergebnis", "result") or nil
        if m.titles == "none" then text = nil end
        if text and m.numbers == "true" and steps[i] then text = i .. ". " .. text end
        if text then o:node("atom reaction title, anchor=north, text width=" .. ("%.2f"):format(step - 0.15) .. "cm", { x, y - size - 0.22 }, text) end
      end
      -- Zustand nach dem Schritt
      for k = 1, n do for j = 1, slots[k] do
        if S[k][j] == "moving" then S[k][j] = nil elseif S[k][j] == "new" then S[k][j] = true end
      end end
    end
    if m.title and m.title ~= "none" then
      o:stage(1)
      local t = m.title == true and (C.lang == "de" and R.de or R.en) or K.stripbraces(m.title)
      o:node("atom reaction heading, anchor=south", { (min(shown, cols) - 1) * step / 2, levels and size + 1.15 or size + 0.35 }, t)
    end
  end
end
