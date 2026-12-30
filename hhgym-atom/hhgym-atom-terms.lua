-- hhgym-atom-terms.lua -- Termschemata: \atomTerms, \atomHyperfine, \atomLines
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local V, Lv, B, D, K = T.V, T.Lv, T.B, T.D, T.K
  local max, min, floor, abs = math.max, math.min, math.floor, math.abs
  local CM = V.hc * 1e-7
  T.known.atomTerms = { "columns;split;nmax;height;column width;axis;zero;energy unit;from;to;labels;level names;transitions;highlight;zoom;zoom at;zoom size;" ..
    "lifetimes;headings;continuum;grid;caption;forbidden;pale;stages;" .. T.transitionkeys }

  local function termtex(mult, L, J) return "{}^{" .. mult .. "}\\mathrm{" .. L .. "}" .. (J and "_{" .. V.half(J) .. "}" or "") end
  local function numbered(id) return id:gsub("^(%d)(%u)(%d*/?%d*)$", function(a, b, c) return "{}^{" .. a .. "}\\mathrm{" .. b .. "}" .. (c ~= "" and "_{" .. c .. "}" or "") end) end

  -- Niveaus zu Zeilen zusammenfassen (Feinstruktur) und Spalten bestimmen
  local function layout(C, m, name, def)
    local S
    if def and def ~= "" then S = V.parse(name, D.split(def, D.set("unit;limit;columns;levels;symbol")), K, T.warn)
    else S = V.scheme(name) end
    if not S then
      T.warn("kein Termschema fuer '" .. name .. "'; es gibt " .. table.concat(V.schemes, ", ") .. " und eigene mit \\atomDefineTerms")
      S = V.scheme("Na")
    end
    local G = { S = S, split = T.flag(m.split, false) and not S.grouped, h = T.num(m.height, S.solid and 6 or 7.5), rows = {}, cols = {}, at = {} }
    local nmax = T.int(m.nmax, S.alkali and (S.hydrogen and 5 or 6) or 99, 1, 99)
    if m.nmax == nil and S.alkali and not S.hydrogen then nmax = S.levels[1].n + 3 end
    local cw = T.num(m["column width"], S.wide or (S.solid and 1.9) or (G.split and 1.4) or (#S.columns <= 4 and 1.7) or 1.45)
    local want = m.columns and D.set(table.concat(T.list(m.columns), ";"))
    local index = {}
    local function column(id, tex, head)
      if not index[id] then G.cols[#G.cols + 1] = { id = id, tex = tex, head = head, x = (#G.cols + 0.5) * cw } index[id] = G.cols[#G.cols] end
      return index[id]
    end
    -- Spalten in der Reihenfolge des Schemas
    for _, c in ipairs(S.columns) do
      if not want or want[c.id] then
        if G.split then
          local Js, seen = {}, {}
          for _, l in ipairs(S.levels) do
            if l.col == c.id and l.J and not seen[l.J] and not (l.n and l.n > nmax) then seen[l.J] = true Js[#Js + 1] = l.J end
          end
          table.sort(Js)
          -- D und F: beide J in einer Spalte wie in vielen Buechern
          if S.alkali and (c.id == "D" or c.id == "F") and m.split ~= "all" then
            local col = Js[1] and column(c.id, "{}^2\\mathrm{" .. c.id .. "}_{" .. (function() local t = {} for i, j in ipairs(Js) do t[i] = V.half(j) end return table.concat(t, ",\\,") end)() .. "}", 2)
            for _, j in ipairs(Js) do index[c.id .. j] = col end
          else
            for _, j in ipairs(Js) do local mu = c.id:match("^%d") or "2" column(c.id .. j, termtex(mu, c.id:match("%u"), j), tonumber(mu)) end
          end
        else
          local mu, l = c.id:match("^(%d)(%u)$")
          local alk = S.alkali and c.id:match("^%u$")
          column(c.id, c.tex and "\\mathrm{" .. c.tex:gsub(" ", "\\ "):gsub("(%d[spdf])(%d+)$", "%1^%2") .. "}" or alk and (S.hydrogen and "\\mathrm{" .. c.id:lower() .. "}\\;(l=" .. T.E.lnum[c.id:lower()] .. ")" or "{}^2\\mathrm{" .. c.id .. "}") or
            mu and termtex(mu, l) or (numbered(c.id)), tonumber(mu))
        end
      end
    end
    if S.solid then for _, c in ipairs(G.cols) do c.tex = numbered(c.id) end end
    G.w = #G.cols * cw
    G.cw, G.lw = cw, cw * (G.split and 0.62 or 0.55)
    -- Hoehen; ein weit entfernter Grundzustand kommt unter eine Unterbrechung
    local lo = m.from and T.num(m.from, 0) or S.base or 0
    local hi = m.to and T.num(m.to, 0) or S.top or S.limit
    if not hi then hi = 0 for _, l in ipairs(S.levels) do hi = max(hi, l.e) end hi = hi * 1.08 end
    local y0 = lo > 0 and 1.0 or 0
    G.lo, G.hi, G.y0 = lo, hi, y0
    function G.y(e) return e < lo and 0 or y0 + (G.h - y0) * (e - lo) / (hi - lo) end
    for _, l in ipairs(S.levels) do
      local c = index[G.split and l.J and l.col .. l.J or l.col]
      if c and not (l.n and l.n > nmax) and l.e <= hi * 1.0001 and (l.e >= lo or l.e == 0) then
        local key = c.id .. "/" .. (S.grouped and l.id or l.conf) .. (((G.split or S.lone) and l.J) or "")
        local r = G.at[key]
        if not r then r = { c = c, x = c.x, conf = l.conf, tex = l.tex, list = {}, id = l.id, full = S.lone and "\\mathrm{" .. l.tex .. "}\\," .. termtex(l.mult, l.L, l.J) } G.at[key] = r G.rows[#G.rows + 1] = r end
        r.list[#r.list + 1] = l
        r.life = r.life or l.life
        G.at[l] = r
      end
    end
    for _, r in ipairs(G.rows) do
      local s = 0
      for _, l in ipairs(r.list) do s = s + l.e end
      r.e = s / #r.list
      r.y = G.y(r.e)
    end
    return G
  end

  -- Uebergaenge der ueblichen Darstellung: zu den tiefsten Niveaus jeder Spalte
  local function main(G, S)
    local r, low = {}, {}
    if S.default then
      for _, d in ipairs(S.default) do
        local a, b = V.find(S, d[1])[1], V.find(S, d[2])[1]
        if a and b then r[#r + 1] = { from = a, to = b, what = d[3], kind = V.allowed(a, b) } end
      end
      return r
    end
    if S.grouped then return r end
    for _, l in ipairs(S.levels) do
      if G.at[l] then
        local c = l.col
        low[c] = low[c] or {}
        low[c][l.conf] = true
      end
    end
    local first = {}
    for _, l in ipairs(S.levels) do if G.at[l] and (not first[l.col] or l.e < first[l.col].e) then first[l.col] = l end end
    for _, t in ipairs(V.transitions(S)) do
      if G.at[t.from] and G.at[t.to] and first[t.to.col] and first[t.to.col].conf == t.to.conf then r[#r + 1] = t end
    end
    return r
  end

  local colours = { collision = "atomelectron", transfer = "atomcurrent", wall = "black!60", nonradiative = "black!60" }
  -- Linie zwischen zwei Niveaus; opt: pale, label, shift, hot, strong
  local function draw(C, G, t, opt)
    local o, a, b = C.o, G.at[t.from], G.at[t.to]
    if not a or not b then return end
    local up = t.what == "pump" or t.what == "collision" or opt.up
    local dE = abs(t.from.e - t.to.e)
    local nm = dE > 0 and V.wavelength(dE) or nil
    local region, col = T.light(nm)
    local s, lw = opt.shift or 0, G.lw / 2
    local ax, bx, ay, by = a.x, b.x, a.y, b.y
    if a.c == b.c then ax, bx = a.x + s, b.x + s
    elseif t.what == "transfer" then ax, bx = a.x + lw, b.x - lw
    else
      local sg = b.x > a.x and 1 or -1
      ax, bx = a.x + sg * lw * 0.55 + s, b.x - sg * lw * 0.55 + s
    end
    if t.band then ay = ay end
    local style = "atom transition, atom " .. region .. " line"
    if opt.pale then style = "atom pale line"
    elseif colours[t.what] then style = "atom transition, atom " .. t.what .. " line, draw=" .. colours[t.what]
    else style = style .. ", draw=" .. (opt.color or col) end
    if t.kind == "forbidden" and not t.what then style = style .. ", atom forbidden line" elseif t.kind == "intercombination" and not t.what then style = style .. ", atom intercombination line" end
    if opt.arrow ~= "false" and not opt.pale then style = style .. ", atom term arrow" end
    if opt.strong then style = style .. ", atom strong line" end
    if t.what == "laser" then style = style .. ", atom laser line" end
    if opt.style then style = style .. "," .. opt.style end
    o:line(style .. (opt.hot or ""), { ax, ay }, { bx, by })
    if opt.label then
      local w = math.deg(math.atan(by - ay, bx - ax))
      if w > 90 then w = w - 180 elseif w <= -90 then w = w + 180 end
      local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
      local f = opt.at or 0.5
      local st = "atom line label"
      if opt.beside and len >= 1.5 and len < 4.2 then
        st, f = st .. (", fill=none, anchor=%s, rotate=%.1f"):format(((opt.beside < 0) == (w > 0)) and "south" or "north", w), 0.5
      elseif len < 1.5 then st = st .. ", anchor=" .. (bx >= ax and "west" or "east") else st = st .. (", rotate=%.1f"):format(w) end
      o:node(st .. (opt.hot or ""), { ax + f * (bx - ax) + (len < 1.5 and 0.12 or 0), ay + f * (by - ay) }, opt.label)
    end
    return { ax, ay }, { bx, by }
  end

  local function find(S, G, id)
    local r = {}
    for _, l in ipairs(V.find(S, tostring(id))) do if G.at[l] then r[#r + 1] = l end end
    return r
  end
  T.hosts.atomTerms = function(C, m, args)
    local G = layout(C, m, args[1], args[2])
    local H = { G = G, S = G.S }
    function H.energy(x)
      if x == "inf" then return G.S.limit end
      local l = find(G.S, G, x)[1]
      return l and l.e
    end
    H.order = H.energy
    function H.draw(t, kind, nm, dE, i)
      local tm = t.m
      if t.from == "inf" or t.to == "inf" then
        local r = G.at[find(G.S, G, t.from == "inf" and t.to or t.from)[1]]
        local y = G.y(G.S.limit) + 0.3
        T.levelarrow(C, t, kind, nm, dE, r.x, t.from == "inf" and y or r.y, t.from == "inf" and r.y or y)
        return
      end
      local A, Bb = find(G.S, G, t.from), find(G.S, G, t.to)
      local n = 0
      for _, a in ipairs(A) do for _, b in ipairs(Bb) do
        local k = V.allowed(a, b)
        if k == "allowed" or #A * #Bb == 1 or t.m.label then
          n = n + 1
          draw(C, G, { from = a, to = b, kind = V.allowed(a, b), what = kind == "collision" and "collision" or nil },
            { label = n == 1 and T.photonlabel(C, tm, a.e ~= b.e and V.wavelength(a.e - b.e), a.e - b.e), hot = t.hot, color = tm.color, style = tm.style, arrow = tm.arrow, shift = (n - 1) * 0.09 })
        end
      end end
    end
    return H
  end

  function T.cmd.atomTerms(q, m, C, args)
    local o = C.o
    local H = T.hosts.atomTerms(C, m, args)
    local G, S = H.G, H.S
    local f, unit = T.energyunit(m)
    C.staged = T.flag(m.stages, true)
    local lines = type(m.highlight) == "string" and m.highlight ~= "true" and T.list(m.highlight) or {}
    local lw = G.lw / 2
    -- Ionisierungsgrenze
    if S.limit and G.hi >= S.limit * 0.9999 and m.continuum ~= "false" then
      local y = G.y(S.limit)
      o:rect("atom continuum", 0, y, G.w, y + 0.45)
      o:line("atom limit", { 0, y }, { G.w, y })
    end
    local ytop = G.h + (S.limit and G.hi >= S.limit * 0.9999 and 0.5 or 0.25)
    -- Uebergaenge im Hintergrund
    local Fl = {}
    for _, n in ipairs(lines) do
      local F = V.line(n)
      if F then
        local P = V.resolve(S, F.parts)
        local any
        for i, p in ipairs(P) do
          if G.at[p.from] and G.at[p.to] then any = true Fl[#Fl + 1] = { from = p.from, to = p.to, kind = p.kind, label = p.label, name = n, i = i, n = #P, F = F } end
        end
        if not any then T.warn("highlight=" .. n .. " gehoert zu " .. F.scheme .. ", nicht zu " .. S.name) end
      elseif n:find(">") then
        local st = T.stations(n)
        for _, a in ipairs(find(S, G, st[1])) do for _, b in ipairs(find(S, G, st[2])) do
          Fl[#Fl + 1] = { from = a, to = b, kind = V.allowed(a, b), name = n, i = 1, n = 1 } end end
      else T.warn("highlight=" .. n .. " unbekannt; es gibt " .. table.concat(V.lines, ", ")) end
    end
    local tr = m.transitions or (#Fl > 0 and not S.default and "main") or (S.default and #Fl == 0 and "main") or (S.grouped and "none") or "main"
    local pale = #Fl > 0 and m.pale ~= "false"
    local marked = {}
    for _, t in ipairs(Fl) do marked[t.from.id .. ">" .. t.to.id] = true end
    if tr == "main" or tr == "all" then
      local L = tr == "main" and main(G, S) or V.transitions(S)
      local done = {}
      if T.flag(m.forbidden) then
        for _, a in ipairs(S.levels) do for _, b in ipairs(S.levels) do
          if a.e > b.e and V.allowed(a, b) ~= "allowed" and not (S.alkali and a.conf == b.conf) then L[#L + 1] = { from = a, to = b, kind = V.allowed(a, b) } end end end
      end
      for i, t in ipairs(L) do
        local a, b = G.at[t.from], G.at[t.to]
        if a and b and a ~= b then
          local key = tostring(a) .. tostring(b)
          if not done[key] and not marked[t.from.id .. ">" .. t.to.id] then
            done[key] = true
            local text
            if S.default then
              text = (t.what == "laser" or t.what == "pump") and t.from.e ~= t.to.e and not t.from.band and not t.to.band and m.label ~= "none" and T.photonlabel(C, m, V.wavelength(t.from.e - t.to.e), t.from.e - t.to.e) or
                t.what == "transfer" and m.label ~= "none" and T.say(C, "Stoß", "collision") or t.what == "pump" and m.label ~= "none" and T.say(C, "Pumplicht", "pump light") or nil
            elseif m.label and m.label ~= "none" and not pale then text = T.photonlabel(C, m, V.wavelength(t.from.e - t.to.e), t.from.e - t.to.e) end
            local hot = C.staged and S.default and T.stage(C, 1 + i) or C.staged and T.stage(C, 2) or ""
            draw(C, G, t, { pale = pale, label = text, hot = hot, arrow = m.arrow, at = S.default and (t.what == "pump" and (i % 2 == 1 and 0.3 or 0.6) or 0.5) or 0.35 + 0.3 * ((i * 0.618) % 1) })
          end
        end
      end
    end
    o:stage(1)
    -- Niveaus
    local names = m["level names"]
    for _, r in ipairs(G.rows) do
      local l = r.list[1]
      if l.band then
        local y1, y2 = G.y(l.e - l.band), G.y(l.e + l.band)
        o:rect("atom band", r.x - lw, y1, r.x + lw, y2)
      end
      o:line("atom level", { r.x - lw, r.y }, { r.x + lw, r.y })
      local nm = (C.name .. "-" .. r.id:gsub("[%s/:]", ""))
      if not S.grouped and not G.split then nm = C.name .. "-" .. (r.conf .. r.c.id):gsub("[%s/:]", "") end
      o:coordinate(nm, { r.x, r.y })
    end
    local labels = m.labels
    if labels ~= "none" then
      local by = {}
      for _, r in ipairs(G.rows) do by[r.c.id] = by[r.c.id] or {} table.insert(by[r.c.id], r) end
      for _, c in ipairs(G.cols) do
        local items, last = {}, {}
        table.sort(by[c.id] or {}, function(a, b) return a.y < b.y end)
        for _, r in ipairs(by[c.id] or {}) do
          local text
          if labels == "energy" then text = T.math(T.sig(C, (r.e - (m.zero == "ionisation" and S.limit or 0)) * f, T.int(m.digits, 4)))
          elseif S.grouped then
            if S.name == "Ne" or S.name == "Kr" or S.name == "HeNe" then text = names and T.math("\\mathrm{" .. r.id .. "}") or nil end
          elseif r.full then text = T.math(r.full)
          else text = r.tex ~= "" and T.math("\\mathrm{" .. r.tex:gsub("^(%d)([spdf])(%d)$", "%1%2^%3") .. "}") or nil end
          if text and T.flag(m.lifetimes) and r.life then
            local v, u = r.life:match("^([%d%.]+)(%a+)$")
            text = text .. " ($\\tau\\approx" .. T.dec(C, v) .. "\\,\\mathrm{" .. u .. "}$)"
          elseif not text and T.flag(m.lifetimes) and r.life then text = r.life end
          if text and not (last.y and r.y - last.y < 0.02 and last.text == text) then items[#items + 1] = { y = r.y, text = text } last = { y = r.y, text = text } end
        end
        Lv.label(o, { items = items, x = c.x + lw, side = "right", gap = 0.24, style = "atom term label", line = "atom label line", lead = 0.08 })
      end
    end
    -- Koepfe
    if m.headings ~= "none" then
      local groups = {}
      for _, c in ipairs(G.cols) do
        o:node("atom term heading, anchor=base", { c.x, ytop + 0.12 }, T.math(c.tex or c.id))
        if c.head and not S.grouped then
          local g = groups[#groups]
          if g and g.h == c.head then g.x2 = c.x else groups[#groups + 1] = { h = c.head, x1 = c.x, x2 = c.x } end
        end
      end
      if #groups > 1 then
        for _, g in ipairs(groups) do
          if V.multiplicity(g.h, C.lang) then
            o:line("atom heading line", { g.x1 - lw, ytop + 0.5 }, { g.x2 + lw, ytop + 0.5 })
            o:node("atom term heading, anchor=south", { (g.x1 + g.x2) / 2, ytop + 0.5 }, V.multiplicity(g.h, C.lang))
          end
        end
      end
    end
    -- Achsen
    local axis = m.axis or "energy"
    local zero = m.zero == "ionisation" and S.limit or 0
    if axis ~= "none" and G.hi > G.lo then
      local function make(side, factor, title)
        local lo, hi = (G.lo - zero) * factor, (G.hi - zero) * factor
        Lv.axis(o, { style = "atom", side = side, x = side == "left" and -0.5 or G.w + 0.5, y1 = G.y0 > 0 and G.y0 - 0.25 or 0, y2 = G.h + 0.55, from = lo, to = hi,
          step = B.nice(hi - lo, max(2, floor((G.h - G.y0) / 0.9))), grid = T.flag(m.grid) and side == "left" and { 0, G.w } or nil,
          scale = function(v) return G.y(v / factor + zero + 1e-9) end, tick = function(v) return T.math(T.dec(C, ("%.6g"):format(v))) end, title = title })
        if G.y0 > 0 then
          local x = side == "left" and -0.5 or G.w + 0.5
          o:line("atom axis", { x, 0 }, { x, G.y0 - 0.45 })
          for _, y in ipairs { G.y0 - 0.45, G.y0 - 0.25 } do o:line("atom axis", { x - 0.09, y - 0.05 }, { x + 0.09, y + 0.05 }) end
          o:line("atom tick", { x, 0 }, { x + (side == "left" and -0.1 or 0.1), 0 })
          o:node("atom tick label, anchor=" .. (side == "left" and "east" or "west"), { x + (side == "left" and -0.14 or 0.14), 0 }, T.math(zero == 0 and "0" or T.sig(C, -zero * factor, 4)))
        end
      end
      local e, n = T.math("E") .. " in " .. T.math(unit), "$\\tilde\\nu$ in $10^3\\,\\mathrm{cm^{-1}}$"
      if axis == "both" then make("left", f, e) make("right", 1 / CM / 1000, n)
      elseif axis == "wavenumber" then make("left", 1 / CM / 1000, n)
      elseif axis == "energy" or axis == true then make("left", f, e)
      else T.warn("axis=" .. axis .. " unbekannt (energy, wavenumber, both, none)") end
    end
    -- hervorgehobene Linien
    local perline = {}
    for i, t in ipairs(Fl) do
      local w = t.from.e - t.to.e
      local lam = m.label ~= "none" and T.photonlabel(C, { label = m.label, digits = m.digits or 4, unit = m.unit, medium = m.medium }, V.wavelength(w), w) or nil
      local nm = t.label
      -- Linien zwischen denselben Niveaustrichen laufen nebeneinander
      local n, k = 0, 0
      for j, u in ipairs(Fl) do if G.at[u.from] == G.at[t.from] and G.at[u.to] == G.at[t.to] then n = n + 1 if j <= i then k = n end end end
      local text = lam and (nm and nm .. ": " or "") .. lam or nm
      if t.F and t.F.merge and k > 1 then text = nil end
      perline[#perline + 1] = { t = t, text = text }
      local shift = (k - (n + 1) / 2) * 0.17
      draw(C, G, t, { label = text, strong = true, shift = shift, hot = C.staged and T.stage(C, 2 + i) or "", arrow = m.arrow, color = m.color,
        beside = n == 2 and text and shift or nil, at = n > 1 and (n - k + 0.6) / (n + 0.2) or 0.5 })
    end
    -- Lupe fuer die Feinstruktur
    if m.zoom and m.zoom ~= "false" then
      local target
      if m.zoom ~= true and m.zoom ~= "true" then local x = find(S, G, m.zoom)[1] target = x and G.at[x]
      elseif Fl[1] then target = G.at[Fl[1].from] end
      if not target or #target.list < 2 then T.warn("zoom braucht ein aufgespaltenes Niveau, z. B. zoom=3p, und split=false")
      else
        o:stage(C.staged and 3 + #Fl or 1)
        local sz = T.R.list(m["zoom size"] or "3.4,2.9")
        local at = T.R.point(m["zoom at"]) or { G.w + (axis == "both" and 1.6 or 0.6), max(0, target.y - 1.6) }
        local x1, y1, x2, y2 = at[1], at[2], at[1] + sz[1], at[2] + (sz[2] or sz[1])
        Lv.zoom(o, { style = "atom", at = { target.x, target.y }, r = 0.22, box = { x1, y1, x2, y2 } })
        local lo, hi = 1e9, -1e9
        for _, l in ipairs(target.list) do lo, hi = min(lo, l.e), max(hi, l.e) end
        local ya, yb = y1 + 0.58 * (y2 - y1), y2 - 0.35
        local function yy(e) return ya + (yb - ya) * (e - lo) / (hi - lo) end
        for _, l in ipairs(target.list) do
          o:line("atom level", { x1 + 0.2, yy(l.e) }, { x2 - 1.1, yy(l.e) })
          o:node("atom term label, anchor=west", { x2 - 1.08, yy(l.e) }, T.math("\\mathrm{" .. l.conf .. "}\\," .. termtex(l.mult or 2, l.L or "?", l.J)))
        end
        o:line("atom measure", { x1 + 0.3, ya }, { x1 + 0.3, yb })
        o:node("atom term label, anchor=west", { x1 + 0.33, (ya + yb) / 2 }, T.math(T.sig(C, (hi - lo) * 1000, 3) .. "\\,\\mathrm{meV}"))
        local k = 0
        for _, p in ipairs(perline) do
          if G.at[p.t.from] == target then
            k = k + 1
            local x = x1 + 0.45 + (k - 1) * 0.62 + 0.75
            local nm = V.wavelength(p.t.from.e - p.t.to.e)
            local _, col = T.light(nm)
            o:line("atom transition, atom strong line, atom term arrow, draw=" .. col, { x, yy(p.t.from.e) }, { x, y1 + 0.12 })
            if p.t.label then o:node("atom line label, anchor=south west", { x + 0.02, y1 + 0.1 }, p.t.label) end
          end
        end
      end
    end
    if m.caption and m.caption ~= "none" then
      o:stage(1)
      local e = T.E.get(S.sym)
      o:node("atom caption, anchor=north", { G.w / 2, -0.2 }, m.caption == true and T.math("\\mathrm{" .. (S.tex or S.sym) .. "}") or m.caption == "name" and e and (C.lang == "de" and e.de or e.en) or K.stripbraces(m.caption))
    end
    if type(m.transitions) == "string" and m.transitions ~= "main" and m.transitions ~= "all" and m.transitions ~= "none" then
      C.stagebase = 1
      T.drawtransitions(C, H, T.transitions(m.transitions))
    end
  end

  -- Hyperfeinstruktur: Kernspin und Elektronenspin gleich- oder gegensinnig
  T.known.atomHyperfine = { "height;width;spins;label;digits;stages;photon;length;caption;medium;unit" }
  function T.cmd.atomHyperfine(q, m, C, args)
    local o = C.o
    local name = args[1]:gsub("%-?%d+$", "")
    local X = V.hyperfine[name]
    if not X then T.warn("Hyperfeinstruktur gibt es fuer H, D, Rb und Cs, nicht fuer '" .. args[1] .. "'") X = V.hyperfine.H end
    C.staged = T.flag(m.stages, true)
    local h, w = T.num(m.height, 2.6), T.num(m.width, 2.2)
    o:line("atom level", { 0, h * 0.6 }, { w * 0.8, h * 0.6 })
    o:node("atom term label, anchor=south", { w * 0.4, h * 0.6 + 0.04 }, T.math(X.term .. "\\;{}^2\\mathrm S_{1/2}"))
    T.stage(C, C.staged and 2 or 1)
    local x1 = w * 0.8 + 0.8
    for i, y in ipairs { 0, h } do
      o:line("atom label line, densely dashed", { w * 0.8, h * 0.6 }, { x1, y })
      o:line("atom level", { x1, y }, { x1 + w, y })
      o:node("atom term label, anchor=south west", { x1 + 0.05, y + 0.03 }, T.math("F=" .. (i == 1 and X.low or X.high)))
    end
    if m.spins ~= "false" then
      for i, y in ipairs { 0, h } do
        local x = x1 + w + 0.55
        o:node("atom spin particle, fill=atomproton", { x, y }, "")
        o:line("atom spin, draw=atomproton", { x, y - 0.42 }, { x, y + 0.42 })
        o:node("atom spin particle, atom spin electron, fill=atomelectron", { x + 0.6, y }, "")
        o:line("atom spin, draw=atomelectron", { x + 0.6, i == 1 and y + 0.34 or y - 0.34 }, { x + 0.6, i == 1 and y - 0.34 or y + 0.34 })
      end
      o:node("atom term label", { x1 + w + 0.55, h + 0.66 }, T.say(C, "Kern", "nucleus"))
      o:node("atom term label, anchor=west", { x1 + w + 0.95, h + 0.66 }, T.say(C, "Elektron", "electron"))
    end
    local hot = T.stage(C, C.staged and 3 or 1)
    local dE = X.f * 6.62607015e-34 / 1.602176634e-19
    local nm = 299792458 / X.f * 1e9
    local xm = x1 + 0.62 * w
    o:line("atom transition, atom radio line, atom decay arrow, draw=atomradio" .. hot, { xm, h }, { xm, 0 })
    if m.photon ~= "false" then T.photon(C, { xm + 0.08, h / 2 }, { xm + 0.08 + T.num(m.length, 1.7), h / 2 }, nm, hot) end
    local p = T.int(m.digits, 5, 1, 13)
    local l = m.label
    if l ~= "none" then
      local a, b = T.math(T.hertz(C, X.f, p)), T.math(T.length(C, nm, min(p, 6)))
      o:node("atom transition label, anchor=south west" .. hot, { xm + 0.1, h / 2 + 0.08 }, l == "frequency" and a or l == "wavelength" and b or (l and l ~= true and l ~= "both") and K.stripbraces(l) or a)
      if not l or l == true or l == "both" then o:node("atom transition label, anchor=north west" .. hot, { xm + 0.1, h / 2 - 0.08 }, b) end
    end
    if m.caption then o:stage(1) o:node("atom caption, anchor=north", { (x1 + w) / 2 + 0.6, -0.55 }, m.caption == true and T.say(C, X.de, X.en) or K.stripbraces(m.caption)) end
  end

  -- Tabelle der beruehmten Linien
  T.textknown.atomLines = "digits;medium;unit;columns;region"
  function T.texts.atomLines(m, C, args)
    local want = {}
    for _, s in ipairs(T.list(args[1])) do want[#want + 1] = s end
    local names = {}
    for _, n in ipairs(V.lines) do
      local F = V.line(n)
      local hit = #want == 0 or want[1] == "all"
      for _, w in ipairs(want) do if w == n or V.scheme(w) == V.scheme(F.scheme) then hit = true end end
      if hit then names[#names + 1] = n end
    end
    if #names == 0 then T.warn("\\atomLines: keine beruehmte Linie zu '" .. args[1] .. "'") return "" end
    local cols = m.columns and T.list(m.columns) or { "colour", "name", "element", "wavelength", "transition", "use" }
    local H = { colour = "", color = "", name = T.say(C, "Name", "Name"), element = T.say(C, "Atom", "Atom"), wavelength = T.say(C, "Wellenlänge", "Wavelength"),
      transition = T.say(C, "Übergang", "Transition"), use = T.say(C, "Bedeutung", "Meaning"), energy = T.say(C, "Energie", "Energy") }
    local r, spec = {}, {}
    for i, c in ipairs(cols) do if not H[c] then T.warn("columns=" .. c .. " unbekannt") H[c] = "" end spec[i] = (c == "use") and "l" or c == "wavelength" and "r" or "l" end
    local function lev(S, l)
      if S.grouped then
        return S.solid and numbered(l.id) or "\\mathrm{" .. l.id:gsub("^(%d%a)(%d+)b?$", "%1_{%2}") .. "}"
      end
      return "\\mathrm{" .. l.conf:gsub("^(%d%a)(%d)$", "%1^%2") .. "}\\," .. termtex(l.mult, l.L, l.J)
    end
    for _, n in ipairs(names) do
      local F = V.line(n)
      local S = V.scheme(F.scheme)
      local P = V.resolve(S, F.parts)
      for i, p in ipairs(P) do
        local dE = p.from.e - p.to.e
        local nm = V.wavelength(dE)
        local _, col = T.light(nm)
        local row = {}
        for k, c in ipairs(cols) do
          row[k] = (c == "colour" or c == "color") and (nm >= 380 and nm <= 780 and "\\atomSwatch{" .. col .. "}" or "") or c == "name" and (i == 1 and n or "") or
            c == "element" and (i == 1 and T.math("\\mathrm{" .. (S.tex or S.sym) .. "}") or "") or c == "wavelength" and T.math(T.length(C, T.shown(m, nm), T.int(m.digits, 4, 2, 9), m.unit)) or
            c == "energy" and T.math(T.electronvolt(C, dE, T.int(m.digits, 4, 2, 9))) or
            c == "transition" and T.math(lev(S, p.from) .. "\\to" .. lev(S, p.to)) or c == "use" and (i == 1 and T.say(C, F.de, F.en) or "") or ""
        end
        r[#r + 1] = table.concat(row, " & ")
      end
    end
    local head = {}
    for i, c in ipairs(cols) do head[i] = H[c] end
    return "\\begin{tabular}{" .. table.concat(spec) .. "}" .. table.concat(head, " & ") .. "\\\\\\hline " .. table.concat(r, "\\\\ ") .. "\\end{tabular}"
  end
end
