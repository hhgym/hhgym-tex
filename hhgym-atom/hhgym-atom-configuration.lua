-- hhgym-atom-configuration.lua -- Kaestchenschema, Besetzungsreihenfolge, Periodensystem, Ionisierungsenergien
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local E, B, D, K, V = T.E, T.B, T.D, T.K, T.V
  local max, min, floor, abs = math.max, math.min, math.floor, math.abs
  local order = {}
  for i, x in ipairs(E.order) do order[x.n * 10 + x.l] = i end

  ----------------------------------------------------------------------
  -- Kaestchenschema
  ----------------------------------------------------------------------
  T.known.atomBoxes = { "arrangement;subshells;labels;box;gap;wrong;source;magnetic;stages;caption;highlight subshell;spacing;blank" }
  function T.cmd.atomBoxes(q, m, C, args)
    local o = C.o
    local s = T.species(args[1])
    local L = m.source == "madelung" and E.madelung(s.electrons) or E.configuration(s.z, s.electrons)
    local how = m.subshells or "all"
    local by = m.arrangement or "row"
    if by ~= "row" and by ~= "energy" then T.warn("arrangement=" .. by .. " unbekannt (row, energy)") by = "row" end
    -- angefangene p-, d-Unterschalen vollstaendig zeigen, Rumpf auf Wunsch weglassen
    local core = 0
    if how ~= "all" and how ~= "noble" and how ~= "valence" then
      local want = D.set(table.concat(T.list(how), ";"))
      local Q = {}
      for _, x in ipairs(L) do if want[x.n .. E.letter[x.l]] then Q[#Q + 1] = x want[x.n .. E.letter[x.l]] = nil end end
      for k in pairs(want) do local n, l = k:match("^(%d)([spdf])$") if n then Q[#Q + 1] = { n = tonumber(n), l = E.lnum[l], count = 0 } else T.warn("subshells: " .. k .. " nicht lesbar") end end
      L = Q
    elseif how ~= "all" then
      core = E.noble(s.electrons)
      local C0 = {}
      for _, x in ipairs(core > 0 and E.configuration(core) or {}) do C0[x.n * 10 + x.l] = x.count end
      local Q = {}
      for _, x in ipairs(L) do if C0[x.n * 10 + x.l] ~= x.count then Q[#Q + 1] = x end end
      if #Q > 0 then L = Q else core = 0 end
    end
    table.sort(L, function(a, b) return order[a.n * 10 + a.l] < order[b.n * 10 + b.l] end)
    if by == "row" and m.source ~= "madelung" and m.spacing ~= "filling" then L = E.sorted(L) end
    local a, gap = T.num(m.box, 0.45), T.num(m.gap, 0.3)
    C.staged = T.flag(m.stages, true)
    local blank = T.flag(m.blank, false)
    local x = 0
    if how == "noble" and core > 0 and by == "row" then o:node("atom text, anchor=west", { -0.1, a / 2 }, T.math("[\\mathrm{" .. E.list[core].sym .. "}]")) x = 0.75 end
    local hot = {}
    for _, k in ipairs(T.list(m["highlight subshell"])) do hot[k] = true end
    local lx = { [0] = 0, 1.0, 1.0 + 3 * a + 0.55, 1.0 + 8 * a + 1.1 }
    for i, u in ipairs(L) do
      if C.staged then o:stage(i) end
      local k = 2 * u.l + 1
      local x0, y0 = x, 0
      if by == "energy" then x0, y0 = lx[u.l], (i - 1) * (a + T.num(m.spacing, 0.12)) end
      local id = u.n .. E.letter[u.l]
      for j = 1, k do o:rect("atom box" .. (hot[id] and ", atom highlighted box" or ""), x0 + (j - 1) * a, y0, x0 + j * a, y0 + a) end
      -- Hund: erst jedes Kaestchen einfach; wrong=hund paart zu frueh, wrong=pauli stellt Spins gleich
      if not blank or C.solutions then
        local up, down = {}, {}
        for e = 1, u.count do
          local partial = u.count < E.cap(u.l) and u.count > 1
          if m.wrong == "hund" and partial then local j = (e + 1) // 2 if e % 2 == 1 then up[j] = true else down[j] = true end
          elseif e <= k then up[e] = true else down[e - k] = true end
        end
        for j = 1, k do
          local xm = x0 + (j - 0.5) * a
          local st = "atom spin arrow" .. (blank and ", atom solution arrow" or "")
          if up[j] then o:line(st, { down[j] and xm - 0.17 * a or xm, y0 + 0.13 * a }, { down[j] and xm - 0.17 * a or xm, y0 + 0.87 * a }) end
          if down[j] then
            local flip = m.wrong == "pauli" and i == #L or m.wrong == "pauli" and u.count == E.cap(u.l) and i == #L
            local y1, y2 = y0 + 0.87 * a, y0 + 0.13 * a
            if flip then y1, y2 = y2, y1 end
            o:line(st, { xm + 0.17 * a, y1 }, { xm + 0.17 * a, y2 })
          end
        end
      end
      if m.labels ~= "none" then
        local text = T.math(u.n .. "\\mathrm{" .. E.letter[u.l] .. "}" .. (m.labels == "count" and "^{" .. u.count .. "}" or ""))
        if by == "row" then o:node("atom box label, anchor=north", { x0 + k * a / 2, -0.06 }, text)
        else o:node("atom box label, anchor=west", { x0 + k * a + 0.05, y0 + a / 2 }, text) end
      end
      if T.flag(m.magnetic) then for j = 1, k do o:node("atom tick label, anchor=south, font=\\tiny", { x0 + (j - 0.5) * a, y0 + a + 0.02 }, T.math(tostring(j - 1 - u.l))) end end
      x = x + k * a + gap
    end
    if by == "energy" then
      o:stage(1)
      o:line("atom axis, atom axis arrow", { -0.35, 0 }, { -0.35, #L * (a + T.num(m.spacing, 0.12)) + 0.3 })
      o:node("atom axis label, anchor=south", { -0.35, #L * (a + T.num(m.spacing, 0.12)) + 0.3 }, T.math("E"))
    end
    if m.caption and m.caption ~= "none" then
      o:stage(1)
      o:node("atom caption, anchor=east", { by == "energy" and -0.6 or -0.25, a / 2 }, m.caption == true and T.math("\\mathrm{" .. s.e.sym .. "}") or m.caption == "name" and (C.lang == "de" and s.e.de or s.e.en) or K.stripbraces(m.caption))
    end
  end

  ----------------------------------------------------------------------
  -- Reihenfolge der Besetzung nach Madelung
  ----------------------------------------------------------------------
  T.known.atomFillingOrder = { "nmax;size;stages;arrows;numbers" }
  function T.cmd.atomFillingOrder(q, m, C, args)
    local o = C.o
    local n = T.int(m.nmax, 7, 1, 8)
    local dx, dy = T.num(m.size, 1.0), 0.7 * T.num(m.size, 1.0)
    local have = {}
    local s = args[1] ~= "" and T.species(args[1])
    if s then for _, u in ipairs(E.configuration(s.z, s.electrons)) do have[u.n * 10 + u.l] = u.count end end
    C.staged = T.flag(m.stages, true)
    for i = 1, n do
      for l = 0, min(i - 1, 3) do
        if i + l <= 8 then
          local c = have[i * 10 + l]
          local k = (i + l)
          if C.staged then o:stage(k) end
          local st = "atom order cell" .. (c and (c == E.cap(l) and ", atom full cell" or ", atom partial cell") or "")
          o:node(st, { l * dx, -(i - 1) * dy }, T.math(i .. "\\mathrm{" .. E.letter[l] .. "}" .. (c and "^{" .. c .. "}" or m.numbers == "capacity" and "^{" .. E.cap(l) .. "}" or "")))
        end
      end
    end
    if m.arrows ~= "false" then
      for k = 1, 8 do
        if C.staged then o:stage(k) end
        local l1, l2 = min((k - 1) // 2, 3), max(0, k - n)
        if l2 <= l1 then o:line("atom order arrow", { (l1 + 0.62) * dx, -(k - l1 - 1.62) * dy }, { (l2 - 0.62) * dx, -(k - l2 - 0.38) * dy }) end
      end
    end
  end

  ----------------------------------------------------------------------
  -- Periodensystem
  ----------------------------------------------------------------------
  T.known.atomPeriodicTable = { "show;periods;groups;cell;content;legend;numbers;f block;stages;blank;only" }
  local function block(e)
    if e.sym == "He" then return "s" end
    if not e.group or e.z >= 57 and e.z <= 70 or e.z >= 89 and e.z <= 102 then return "f" end
    return e.group <= 2 and "s" or e.group >= 13 and "p" or "d"
  end
  local function heat(t) t = max(0, min(1, t)) return ("atomheathigh!%.0f!atomheatlow"):format(100 * t) end
  local quantities = {
    electronegativity = { function(e) return e.en_pauling end, 0.7, 4, 1, "Elektronegativität", "electronegativity" },
    ionisation = { function(e) return e.ion[1] end, 3.9, 24.6, 1, "Ionisierungsenergie in eV", "ionisation energy in eV" },
    mass = { function(e) return e.mass end, 1, 295, 1, "Masse in u", "mass in u" },
    valence = { function(e) return E.valence(e.z) end, 1, 8, 0, "Außenelektronen", "outer electrons" },
  }
  function T.cmd.atomPeriodicTable(q, m, C, args)
    local o = C.o
    local a = T.num(m.cell, 0.72)
    local show = m.show or "block"
    local qn = quantities[show]
    if not qn and show ~= "block" and show ~= "none" then T.warn("show=" .. show .. " unbekannt (block, electronegativity, ionisation, mass, valence, none)") end
    local p1, p2 = T.span(m.periods, 1, 7)
    local g1, g2 = T.span(m.groups, 1, 18)
    local hot = {}
    for _, n in ipairs(T.list("{" .. args[1] .. "}")) do local e = E.get(n) if e then hot[e.z] = true else T.warn("Element '" .. n .. "' unbekannt") end end
    local onlyhot = T.flag(m.only)
    local blank = T.flag(m.blank, false)
    C.staged = T.flag(m.stages, true)
    local content = m.content or (a >= 0.95 and "number,symbol,mass") or "number,symbol"
    local fshow = m["f block"] ~= "false" and p2 >= 6 and g1 <= 3 and g2 >= 3
    local function cell(e, x, y)
      if C.staged then o:stage(show == "block" and ({ s = 1, p = 2, d = 3, f = 4 })[block(e)] or e.period) end
      local st = "atom element cell"
      if show == "block" then st = st .. ", atom " .. block(e) .. " block"
      elseif qn then local v = qn[1](e) if v then st = st .. ", fill=" .. heat((v - qn[2]) / (qn[3] - qn[2])) end end
      if hot[e.z] then st = st .. ", atom highlighted cell" end
      o:rect(st, x, y, x + a, y + a)
      if hot[e.z] then C.frames[#C.frames + 1] = { x, y } end
      local hide = blank and (next(hot) == nil or hot[e.z])
      local t = {}
      local sol = hide and ", atom solution" or ""
      if hide and not C.solutions then return end
      if content:find("symbol") then o:node("atom element symbol" .. sol, { x + a / 2, y + a * (qn and 0.55 or 0.5) }, e.sym) end
      if content:find("number") then o:node("atom element number, anchor=north west" .. sol, { x, y + a }, e.z) end
      local low
      if qn then low = qn[1](e) and T.math(T.fixed(C, qn[1](e), qn[4])) else low = content:find("mass") and T.math(T.fixed(C, e.mass, 1)) or
        content:find("shells") and T.math(table.concat(E.shells(E.configuration(e.z)), "{,}")) or nil end
      if low then o:node("atom element number, anchor=south" .. sol, { x + a / 2, y }, low) end
    end
    C.frames = {}
    for _, e in ipairs(E.list) do
      if e.period >= p1 and e.period <= p2 and (not onlyhot or hot[e.z]) then
        local f = e.z >= 57 and e.z <= 70 or e.z >= 89 and e.z <= 102
        if f then
          if fshow then cell(e, (e.z - (e.period == 6 and 57 or 89) + 2 - (g1 - 1)) * a, -(p2 - p1 + 1 + 0.35 + (e.period - 6)) * a - (p2 == 6 and 0 or 0)) end
        elseif e.group and e.group >= g1 and e.group <= g2 then cell(e, (e.group - g1) * a, -(e.period - p1) * a) end
      end
    end
    o:stage(1)
    for _, f in ipairs(C.frames) do o:rect("atom highlighted frame", f[1], f[2], f[1] + a, f[2] + a) end
    if m.numbers ~= "false" then
      for p = p1, p2 do o:node("atom element number, anchor=east", { -0.05, -(p - p1) * a + a / 2 }, T.math(tostring(floor(p)))) end
      for g = g1, g2 do
        local top = (g == 1 or g == 18) and 1 or (g == 2 or g >= 13) and 2 or 4
        o:node("atom element number, anchor=south", { (g - g1 + 0.5) * a, -(max(top, p1) - p1) * a + a + 0.02 }, T.math(tostring(floor(g))))
      end
    end
    if m.legend ~= "false" and p1 <= 1 and p2 >= 3 and g1 <= 3 and g2 >= 12 then
      local y = -0.3 * a
      if show == "block" then
        for i, b in ipairs { "s", "p", "d", "f" } do
          local x = (2.6 + (i - 1) * 2.2) * a
          o:rect("atom element cell, atom " .. b .. " block", x, y, x + 0.45 * a, y + 0.45 * a)
          o:node("atom element number, anchor=west", { x + 0.5 * a, y + 0.22 * a }, T.math("\\mathrm " .. b) .. T.say(C, "-Block", " block"))
        end
      elseif qn then
        for i = 0, 19 do o:rect("draw=none, fill=" .. heat(i / 19), (3 + i * 0.35) * a, y, (3 + (i + 1.05) * 0.35) * a, y + 0.35 * a) end
        o:node("atom element number, anchor=south", { 6.5 * a, y + 0.35 * a }, T.say(C, qn[5], qn[6]))
        o:node("atom element number, anchor=east", { 2.95 * a, y + 0.17 * a }, T.math(T.fixed(C, qn[2], qn[4])))
        o:node("atom element number, anchor=west", { 10.1 * a, y + 0.17 * a }, T.math(T.fixed(C, qn[3], qn[4])))
      end
    end
  end

  ----------------------------------------------------------------------
  -- Ionisierungsenergien
  ----------------------------------------------------------------------
  T.known.atomIonisation = { "width;height;from;to;labels;scale;grid;stages;shells" }
  function T.cmd.atomIonisation(q, m, C, args)
    local o = C.o
    local w, h = T.num(m.width, 9), T.num(m.height, 4.5)
    if args[1] == "" or args[1] == "all" then
      local z1, z2 = T.int(m.from, 1, 1, 118), T.int(m.to, 88, 2, 118)
      local px, py = T.axes(C, { x1 = z1 == 1 and 0 or z1 - 1, x2 = z2 + 1, y1 = 0, y2 = 26, w = w, h = h, ystep = 5, x = T.math("Z"), y = T.math("E_\\mathrm{ion}") .. " in eV", grid = T.flag(m.grid) })
      local pts = {}
      for z = z1, z2 do local e = E.list[z] if e.ion[1] then pts[#pts + 1] = { px(z), py(e.ion[1]), e = e } end end
      o:poly("atom curve", pts)
      for _, p in ipairs(pts) do
        o:node("atom data point", p, "")
        local g = p.e.group
        if m.labels == "all" or m.labels ~= "none" and (g == 18 or g == 1) then o:node("atom term label, anchor=" .. (g == 1 and "north" or "south"), { p[1], p[2] + (g == 1 and -0.06 or 0.06) }, p.e.sym) end
      end
      return
    end
    local s = T.species(args[1])
    local I = s.e.ion
    local n = min(#I, T.int(m.to, 99, 1, 118))
    local lg = m.scale ~= "linear"
    local function f(x) return lg and math.log(x, 10) or x end
    local lo, hi = lg and floor(f(I[1])) or 0, lg and math.ceil(f(I[n]) - 1e-9) or I[n] * 1.05
    C.staged = T.flag(m.stages, true)
    local px, py = T.axes(C, { x1 = 0, x2 = n + 0.6, y1 = lo, y2 = hi, w = w, h = h, xstep = n <= 20 and 1 or nil, ystep = lg and 1 or nil, grid = T.flag(m.grid), x = T.say(C, "Nummer des Elektrons", "number of the electron"),
      y = T.math("E_\\mathrm{ion}") .. " in eV", ytick = lg and function(v) return T.math("10^{" .. floor(v + 0.5) .. "}") end or nil })
    -- Schale, aus der das k-te Elektron kommt
    local prev
    local groups = {}
    for k = 1, n do
      local a, b = E.shells(E.configuration(s.z, s.z - k + 1)), E.shells(E.configuration(s.z, s.z - k))
      local sh = 1
      for i, c in ipairs(a) do if c > (b[i] or 0) then sh = i end end
      if C.staged then o:stage(k) end
      local p = { px(k), py(f(I[k])) }
      if prev then o:line("atom curve" .. (prev.sh ~= sh and ", atom jump" or ""), prev, p) end
      o:node("atom data point, atom shell point " .. ((sh - 1) % 5 + 1), p, "")
      if groups[#groups] and groups[#groups].sh == sh then groups[#groups].x2 = p[1] groups[#groups].y = max(groups[#groups].y, p[2]) else groups[#groups + 1] = { sh = sh, x1 = p[1], x2 = p[1], y = p[2] } end
      p.sh = sh
      prev = p
    end
    if m.shells ~= "false" then
      o:stage(C.staged and n + 1 or 1)
      for _, g in ipairs(groups) do o:node("atom term label, anchor=south", { (g.x1 + g.x2) / 2, g.y + 0.1 }, T.math("\\mathrm{" .. T.shellletters[g.sh] .. "}") .. T.say(C, "-Schale", " shell")) end
    end
  end
end
