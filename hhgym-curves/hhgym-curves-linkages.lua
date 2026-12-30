-- hhgym-curves-linkages.lua -- Gelenkgetriebe und Koppelkurven (Bibliothek linkages)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Jedes Getriebe liefert solve(phi, g) -> { P = Koppelpunkt, bars = {{style, p, q, ...}}, joints, pivots, sliders }
-- phi: Kurbelwinkel in Grad, g = +1/-1: Montage (Schnittpunkt der Kreise)
return function(T)
  local Cu, K = T.Cu, T.K
  if T.kinds.linkage then return end
  local function P2(a, r) a = math.rad(a) return { r*math.cos(a), r*math.sin(a) } end
  -- Schnittpunkt der Kreise (A, r), (B, s) links (g = 1) bzw. rechts von AB
  local function meet(A, r, B, s, g)
    local dx, dy = B[1]-A[1], B[2]-A[2]
    local d2 = dx*dx + dy*dy
    local d = math.sqrt(d2)
    if d < 1e-12 then return nil end
    local a = (r*r - s*s + d2) / (2*d)
    local h2 = r*r - a*a
    if h2 < -1e-9 then return nil end
    local h = g * math.sqrt(math.max(0, h2))
    return { A[1] + (a*dx - h*dy)/d, A[2] + (a*dy + h*dx)/d }
  end
  -- Punkt (u, v) im System der Strecke A -> B (u entlang, v links)
  local function onbar(A, B, u, v)
    local dx, dy = B[1]-A[1], B[2]-A[2]
    local d = math.sqrt(dx*dx + dy*dy)
    dx, dy = dx/d, dy/d
    return { A[1] + u*dx - v*dy, A[2] + u*dy + v*dx }
  end
  local types = {}
  -- Viergelenk: Gestell d, Kurbel a, Koppel b, Schwinge c, Koppelpunkt point=(u,v)
  local function fourbar(p, pt)
    return function(phi, g)
      local O, Q, A = { 0, 0 }, { p.d, 0 }, P2(phi, p.a)
      local B = meet(A, p.b, Q, p.c, g)
      if not B then return nil end
      local X = onbar(A, B, pt[1], pt[2])
      return { P = X, bars = { { "linkage ground", O, Q }, { "linkage crank", O, A }, { "linkage bar", Q, B },
        { "linkage coupler", A, B, X } }, joints = { A, B }, pivots = { O, Q } }
    end
  end
  types.fourbar = { par = { a = 1, b = 3, c = 2.5, d = 3 }, point = { 1.5, 1 }, make = fourbar, g = 1 }
  types.chebyshev = { branch = "both", first = -1, par = { a = 2.5, b = 1, c = 2.5, d = 2 }, point = { 0.5, 0 }, make = fourbar, g = 1, range = true }
  types.hoeken = { par = { a = 1, b = 2.5, c = 2.5, d = 2 }, point = { 5, 0 }, make = fourbar, g = 1 }
  types.watt = { par = { a = 2, b = 1.2, c = 2, d = 4.1762 }, point = { 0.6, 0 }, make = fourbar, both = true, g = 1 }
  -- Schubkurbel: Kurbel a, Pleuel b, Versatz e der Schubgeraden
  types.slider = { par = { a = 1, b = 3, e = 0 }, point = { 1.5, 0 }, g = 1, make = function(p, pt)
    return function(phi, g)
      local O, A = { 0, 0 }, P2(phi, p.a)
      local h = p.b^2 - (A[2] - p.e)^2
      if h < 0 then return nil end
      local B = { A[1] + g*math.sqrt(h), p.e }
      local X = onbar(A, B, pt[1], pt[2])
      return { P = X, bars = { { "linkage guide", { p.b - p.a - 0.5, p.e }, { p.b + p.a + 0.5, p.e } },
        { "linkage crank", O, A }, { "linkage coupler", A, B, X } }, joints = { A }, pivots = { O }, sliders = { { B, 0 } } }
    end
  end }
  -- Peaucellier: Arme l, Raute s, Kurbel d (Abstand der festen Punkte = d): Gerade
  types.peaucellier = { par = { l = 3, s = 1.2, d = 1 }, point = { 0, 0 }, range = true, g = 1, make = function(p)
    return function(phi)
      local O, M = { 0, 0 }, { p.d, 0 }
      local C = { p.d + p.d*math.cos(math.rad(phi)), p.d*math.sin(math.rad(phi)) }
      local r = math.sqrt(C[1]^2 + C[2]^2)
      if r < 1e-6 or r < p.l - p.s or r > p.l + p.s then return nil end
      local A, B = meet(O, p.l, C, p.s, 1), meet(O, p.l, C, p.s, -1)
      if not (A and B) then return nil end
      local X = { A[1] + B[1] - C[1], A[2] + B[2] - C[2] }
      return { P = X, bars = { { "linkage ground", O, M }, { "linkage crank", M, C }, { "linkage bar", O, A },
        { "linkage bar", O, B }, { "linkage bar", C, A, X, B, close = true } }, joints = { A, B, C }, pivots = { O, M } }
    end
  end }
  -- Ellipsenzirkel: Stab gleitet mit A auf der x- und B auf der y-Achse; |PA| = b, |PB| = a
  types.trammel = { par = { a = 2.6, b = 1.2 }, point = { 0, 0 }, g = 1, make = function(p)
    return function(phi)
      local c, s = math.cos(math.rad(phi)), math.sin(math.rad(phi))
      local A, B, X = { (p.a-p.b)*c, 0 }, { 0, -(p.a-p.b)*s }, { p.a*c, p.b*s }
      local w = math.abs(p.a - p.b) + 0.4
      return { P = X, bars = { { "linkage guide", { -w, 0 }, { w, 0 } }, { "linkage guide", { 0, -w }, { 0, w } },
        { "linkage bar", B, X } }, joints = {}, pivots = {}, sliders = { { A, 0 }, { B, 90 } } }
    end
  end }
  T.linkage_types = types

  -- linkage=<Art>, a=, b=, c=, d=, ..., point=(u,v), branch=open|crossed|both
  function T.kinds.linkage(ctx)
    local m, env = ctx.m, ctx.env
    local ty = types[m.linkage]
    if not ty then return nil, "Getriebe '" .. tostring(m.linkage) .. "' unbekannt" end
    local p = {}
    for k, v in pairs(ty.par) do p[k] = T.num(m[k], v, env) end
    local pt = T.point(m.point, env) or ty.point
    local solve = ty.make(p, pt)
    local branch = m.branch or ty.branch or (ty.both and "both" or "open")
    local gs = branch == "both" and { ty.first or 1, -(ty.first or 1) } or { branch == "crossed" and -1 or 1 }
    local C = { pieces = {}, link = {} }
    local a, b = T.range(m.domain, env)
    for _, g in ipairs(gs) do
      local f = function(t) local s = solve(t, g) return s and s.P end
      if a then
        C.pieces[#C.pieces+1] = Cu.piece(f, a, b); C.link[#C.pieces] = g
      else
        -- Bereiche des Kurbelwinkels, in denen sich das Getriebe schliessen laesst
        local n, ok, first = 720, {}, nil
        for i = 0, n - 1 do
          ok[i] = f(i*360/n - 180 + 1e-4) ~= nil
          if not ok[i] then first = first or i end
        end
        if not first then
          C.pieces[#C.pieces+1] = Cu.piece(f, 0, 360, { closed = true }); C.link[#C.pieces] = g
        else
          local function edge(x, y)      -- x geht nicht, y geht
            for _ = 1, 45 do local z = (x+y)/2; if f(z) then y = z else x = z end end
            return y
          end
          local start
          for j = 1, n do
            local i, prev = first + j, first + j - 1
            local good, was = ok[i % n], ok[prev % n]
            local ti, tp = i*360/n - 180 + 1e-4, prev*360/n - 180 + 1e-4
            if good and not was then start = edge(tp, ti)
            elseif was and not good and start then
              local e = edge(ti, tp)
              local shift = (start > 180 - 1e-6) and 360 or 0
              -- an den Umkehrlagen laeuft die Kurve wie sqrt: Parameter glaetten
              local s0, e0 = start - shift, e - shift
              C.pieces[#C.pieces+1] = Cu.piece(f, s0 + 1e-9, e0 - 1e-9); C.link[#C.pieces] = g
              start = nil
            end
          end
        end
      end
    end
    C.solve = solve
    return C
  end

  function T.cmd.drawlinkage(q)
    local C = T.get(q)
    if not C then return end
    if not C.solve then T.warn("\\curveLinkage braucht eine Kurve der Art linkage") return end
    local m, rest = T.split_opts(q.opts, T.set("branch;labels;name;solution;ground"))
    local base = C.map or function(p) return p end
    for i, w in ipairs(T.places(C, q.args[2])) do
      local g = m.branch == "crossed" and -1 or (m.branch == "open" and 1) or C.link[1]
      local s = C.solve(w[2], g)
      if not s then T.warn("Getriebe laesst sich bei " .. K.fmt(w[2], 2) .. " Grad nicht schliessen")
      else
        for _, b in ipairs(s.bars) do
          if b[1] ~= "linkage ground" or K.bool(m.ground, true) then
            local l = {}
            for j = 2, #b do l[#l+1] = base(b[j]) end
            l.close = b.close or (b[1] == "linkage coupler" and #l > 2)
            T.lines(T.sty(b[1], rest), { l })
          end
        end
        for _, x in ipairs(s.sliders or {}) do
          local c = base(x[1])
          local dir = base({ x[1][1] + math.cos(math.rad(x[2])), x[1][2] + math.sin(math.rad(x[2])) })
          local a = math.deg(math.atan(dir[2] - c[2], dir[1] - c[1]))
          T.emit("\\node[linkage slider,minimum width=11pt,minimum height=6pt,inner sep=0pt,rotate=" .. K.fmt(a, 2) .. "] at "
            .. T.co(c) .. " {};")
          T.dot("linkage joint,minimum size=3pt", c)
        end
        for _, x in ipairs(s.joints) do T.dot("linkage joint", base(x)) end
        for _, x in ipairs(s.pivots) do T.dot("linkage pivot", base(x)) end
        T.dot("linkage tracer", base(s.P))
        if m.name then T.coordinate(i > 1 and m.name .. "-" .. i or m.name, base(s.P)) end
      end
    end
  end
end
