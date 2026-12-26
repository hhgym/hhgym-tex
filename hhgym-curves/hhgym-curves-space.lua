-- hhgym-curves-space.lua -- Raumkurven (Bibliothek space)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local V = require("hhgym-base-vec")
local View = require("hhgym-base-view")
local S = {}
-- Vektoren der TikZ-Achsen zu view={az}{el} als Optionen fuer einen scope
function S.vectors(view, scale)
  local _, r, u = View.frame(View.angles(view, 30, 25))
  local s, t = scale or 1, {}
  for i, n in ipairs({ "x", "y", "z" }) do
    t[i] = string.format("%s={(%.6fcm,%.6fcm)}", n, s*r[i], s*u[i])
  end
  return table.concat(t, ",")
end
local function install(T)
  local Cu, K = T.Cu, T.K
  if T.cmd.frame then return end
  local function vdir() local v = View.frame(View.angles(T.view, 30, 25)) return v end
  local function get(q)
    local C = T.get(q)
    if C and not C.space then T.warn("Befehl braucht eine Raumkurve") return nil end
    return C
  end
  -- Kurve mit Unterbrechungen an verdeckten Kreuzungen: Kreuzungen des Bildes suchen,
  -- den hinteren Zug dort auf halo (Vorgabe 0.12) beiderseits aussparen
  function T.space_halo(C, a, b, style, m)
    local v, r, u = View.frame(View.angles(T.view, 30, 25))
    local g = T.num(m.halo, 0.12)
    local gaps, flat = {}, {}
    for i, P in ipairs(C.pieces) do
      gaps[i] = {}
      flat[i] = Cu.piece(function(t) local p = P:p(t) return p and { V.dot(p, r), V.dot(p, u) } end,
        P.a, P.b, { closed = P.closed, h = P.h })
    end
    for i = 1, #flat do for j = i, #flat do
      for _, s in ipairs(Cu.intersect(flat[i], flat[j], 600)) do
        local d1, d2 = V.dot(C.pieces[i]:p(s[1]), v), V.dot(C.pieces[j]:p(s[2]), v)
        if math.abs(d1 - d2) > 1e-6 then
          local k, t = i, s[1]
          if d2 < d1 then k, t = j, s[2] end
          local _, x = flat[i]:tangent(s[1])
          local _, y = flat[j]:tangent(s[2])
          local w = g / (math.max(flat[k]:speed(t), 0.5*C.pieces[k]:speed(t)) * math.max(0.3, math.abs(x[1]*y[2] - x[2]*y[1])))
          table.insert(gaps[k], { t - w, t + w })
        end
      end
    end end
    for i, P in ipairs(C.pieces) do
      local lo, hi, per = a or P.a, b or P.b, P.b - P.a
      local G = {}
      for _, q in ipairs(gaps[i]) do
        G[#G+1] = q
        if P.closed then G[#G+1] = { q[1] - per, q[2] - per }; G[#G+1] = { q[1] + per, q[2] + per } end
      end
      table.sort(G, function(x, y) return x[1] < y[1] end)
      -- geschlossene Kurve in der ersten Luecke beginnen, damit keine Naht bleibt
      if P.closed and not a and #gaps[i] > 0 then
        for _, q in ipairs(G) do if q[2] >= P.a then lo, hi = q[2], q[2] + per; break end end
      end
      local t = lo
      for _, q in ipairs(G) do
        if q[2] > t and q[1] < hi then
          if q[1] > t then T.path(style, Cu.bezfit(P, t, q[1], { n = 12 })) end
          t = math.max(t, q[2])
        end
      end
      if t < hi - 1e-9 then
        local runs, cl = T.runs_of(C, P, t, hi)
        T.path(style, runs, cl)
      end
    end
  end
  function T.cmd.frame(q)
    local C = get(q)
    if not C then return end
    local m, rest = T.split_opts(q.opts, T.set("length;vectors;labels;name;point;solution"))
    local l = T.num(m.length, 1)
    local which = m.vectors or "TNB"
    for i, w in ipairs(T.places(C, q.args[2])) do
      local F = Cu.frenet(w[1], w[2])
      if F then
        for _, d in ipairs({ { "T", "tangent" }, { "N", "normal" }, { "B", "binormal" } }) do
          if F[d[1]] and which:find(d[1]) then
            local e = T.along(F.p, F[d[1]], l)
            T.lines(T.sty("curve " .. d[2] .. " vector", rest), { { F.p, e } })
            if m.labels then T.label("$\\vec{" .. d[1] .. "}$", T.along(F.p, F[d[1]], l + 0.25), "anchor=center,inner sep=1pt", d[1]) end
          end
        end
        if K.bool(m.point, true) then T.dot("curve point", F.p) end
        if m.name then T.coordinate(i > 1 and m.name .. "-" .. i or m.name, F.p) end
      end
    end
  end
  -- Ebenen des begleitenden Dreibeins
  function T.cmd.spaceplane(q)
    local C = get(q)
    if not C then return end
    local m, rest = T.split_opts(q.opts, T.set("type;size;solution"))
    local s = T.num(m.size, 1)
    for _, w in ipairs(T.places(C, q.args[2])) do
      local F = Cu.frenet(w[1], w[2])
      if F and F.N then
        local a, b = F.T, F.N
        if m.type == "normal" then a, b = F.N, F.B elseif m.type == "rectifying" then a, b = F.T, F.B end
        local function c(x, y) return T.along(T.along(F.p, a, x*s), b, y*s) end
        T.lines(T.sty("curve plane", rest), { { c(-1,-1), c(1,-1), c(1,1), c(-1,1), close = true } })
      end
    end
  end
  function T.cmd.spaceprojection(q)
    local C = get(q)
    if not C then return end
    local m, rest = T.split_opts(q.opts, T.set("plane;offset;domain;solution"))
    local env = C.ctx.env
    local a, b = T.range(m.domain, env)
    local off = T.num(m.offset, 0, env)
    local ax = ({ xy = 3, xz = 2, yz = 1 })[m.plane or "xy"] or 3
    for _, P in ipairs(C.pieces) do
      local Q = Cu.piece(function(t)
        local p = P:p(t)
        if not p then return nil end
        local r = { p[1], p[2], p[3] }
        r[ax] = off
        return r
      end, a or P.a, b or P.b, { closed = P.closed and not a })
      local runs, cl = T.runs_of(C, Q, Q.a, Q.b)
      T.path(T.sty("curve shadow", rest), runs, cl)
    end
  end
  function T.cmd.spaceaxes(q)
    local m, rest = T.split_opts(q.opts, T.set("length;labels;origin;solution"))
    local l = T.numlist(m.length or "2")
    local o = T.point(m.origin) or { 0, 0, 0 }
    local names = m.labels and m.labels ~= true and K.splittop(K.stripbraces(m.labels)) or { "$x$", "$y$", "$z$" }
    for i = 1, 3 do
      local e = { o[1], o[2], o[3] }
      e[i] = e[i] + (l[i] or l[1] or 2)
      T.lines(T.sty("curve axes", rest), { { o, e } })
      if K.bool(m.labels, true) then T.label(names[i], e, i == 3 and "above,inner sep=1pt" or "below,inner sep=2pt", ({ "x", "y", "z" })[i]) end
    end
  end
  -- Flaechenstuecke nach Tiefe sortiert, Helligkeit aus der Normalen
  local function patches(Q, color, rest)
    local v = vdir()
    local _, r, u = View.frame(View.angles(T.view, 30, 25))
    local light = V.unit(V.add(V.add(V.scale(0.75, v), V.scale(-0.35, r)), V.scale(0.55, u)))
    for _, q in ipairs(Q) do
      local c = V.centroid(q)
      q.d = V.dot(c, v)
      local n = V.newell(q)
      local l = V.norm(n)
      local s = l > 1e-14 and math.abs(V.dot(n, light))/l or 0.5
      q.s = 0.35 + 0.65*s
      q.hi = s > 0.93 and (s - 0.93)/0.07 or 0
    end
    table.sort(Q, function(x, y) return x.d < y.d end)
    T.emit("\\colorlet{cv@surface}{" .. color .. "}%")
    for _, q in ipairs(Q) do
      local col = "cv@surface!" .. math.floor(100*q.s + 0.5) .. "!black!" .. math.floor(100 - 45*q.hi + 0.5) .. "!white"
      local l = { q[1], q[2], q[3], q[4], close = true }
      T.lines(T.sty("curve surface,fill=" .. col .. ",draw=" .. col, rest), { l })
    end
  end
  -- Regelflaechen laengs der Kurve: Tangenten-, Hauptnormalen-, Binormalenflaeche, Kegel
  function T.cmd.spacesurface(q)
    local C = get(q)
    if not C then return end
    local m, rest = T.split_opts(q.opts, T.set("type;from;to;n;m;color;domain;point;solution"))
    local env = C.ctx.env
    local s0, s1 = T.num(m.from, 0, env), T.num(m.to, 1.5, env)
    local n, k = T.num(m.n, 72), T.num(m.m, 6)
    local a, b = T.range(m.domain, env)
    local dir = ({ tangent = "T", normal = "N", binormal = "B" })[m.type or "tangent"]
    local apex = T.point(m.point, env) or { 0, 0, 0 }
    local Q = {}
    for _, P in ipairs(C.pieces) do
      local G = {}
      for i = 0, n do
        local t = (a or P.a) + ((b or P.b) - (a or P.a))*i/n
        local F = Cu.frenet(P, t)
        G[i] = {}
        for j = 0, k do
          local s = s0 + (s1 - s0)*j/k
          if m.type == "cone" then G[i][j] = F and Cu.lerp(F.p, apex, j/k)
          else G[i][j] = F and F[dir] and T.along(F.p, F[dir], s) end
        end
      end
      for i = 1, n do for j = 1, k do
        local x, y, z, w = G[i-1][j-1], G[i][j-1], G[i][j], G[i-1][j]
        if x and y and z and w then Q[#Q+1] = { x, y, z, w } end
      end end
    end
    patches(Q, m.color or "yellow!70!orange", rest)
  end
  -- Schlauch um die Kurve (drehungsarmer Rahmen, bei geschlossenen Kurven ausgeglichen)
  function T.cmd.spacetube(q)
    local C = get(q)
    if not C then return end
    local m, rest = T.split_opts(q.opts, T.set("radius;n;m;color;domain;stripe;solution"))
    local env = C.ctx.env
    local r, n, k = T.num(m.radius, 0.2, env), T.num(m.n, 140), T.num(m.m, 14)
    local a, b = T.range(m.domain, env)
    local v = vdir()
    local Q = {}
    for _, P in ipairs(C.pieces) do
      local ta, tb = a or P.a, b or P.b
      local cl = P.closed and not a
      local pts, fr, u = {}, {}, nil
      for i = 0, n do
        local p, t = P:tangent(ta + (tb - ta)*i/n)
        if not (p and t) then return end
        if not u then u = V.unit(V.perp(t))
        else u = V.unit(V.sub(u, V.scale(V.dot(u, t), t))) end
        pts[i], fr[i] = p, { u, V.cross(t, u) }
      end
      local twist = 0
      if cl then twist = math.atan(V.dot(fr[n][1], fr[0][2]), V.dot(fr[n][1], fr[0][1])) end
      local ring = {}
      for i = 0, n do
        ring[i] = {}
        for j = 0, k - 1 do
          local w = 2*math.pi*j/k - twist*i/n
          ring[i][j] = T.along(T.along(pts[i], fr[i][1], r*math.cos(w)), fr[i][2], r*math.sin(w))
        end
      end
      for i = 1, n do for j = 0, k - 1 do
        local q4 = { ring[i-1][j], ring[i][j], ring[i][(j+1) % k], ring[i-1][(j+1) % k] }
        local c = V.centroid(q4)
        local mid = Cu.lerp(pts[i-1], pts[i], 0.5)
        -- nur die dem Betrachter zugewandte Haelfte
        if V.dot(V.sub(c, mid), v) > -0.02*r then Q[#Q+1] = q4 end
      end end
    end
    patches(Q, m.color or "curvecolor", "fill opacity=1," .. rest)
  end
end
return setmetatable(S, { __call = function(_, T) install(T) end })
