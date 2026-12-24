-- hhgym-descriptive-terrain.lua -- Bibliothek terrain von hhgym-descriptive
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Gelaende als Flaeche (aus Hoehenlinien oder einer Funktion), Erdkoerper mit
-- Einschnitt und Damm, Daecher mit Ueberstand und verschiedenen Traufhoehen,
-- Gauben.
return function(DG)
local I = DG.internal
local CSG = require("hhgym-base-csg")
local K = require("hhgym-base")
local Vec = require("hhgym-base-vec")
local num, bool, trim, fmt, warn, namelist, numlist, stripbraces, groups =
  I.num, I.bool, I.trim, I.fmt, I.warn, I.namelist, I.numlist, I.stripbraces, I.groups
local vadd, vsub, vmul, vdot, vcross, vnorm, vunit, vlerp =
  Vec.add, Vec.sub, Vec.scale, Vec.dot, Vec.cross, Vec.norm, Vec.unit0, Vec.lerp
local sqrt, abs, floor, pi, min, max, tan, ceil = math.sqrt, math.abs, math.floor, math.pi, math.min, math.max, math.tan, math.ceil

----------------------------------------------------------------------------
-- Hoehenmodell
----------------------------------------------------------------------------
-- Duennplattenspline auf einem Gitter: kleinste Biegung, die Punkte der
-- Hoehenlinien als Beobachtungen; vom groben zum feinen Gitter, jeweils CG
local function fitgrid(pts, dom, N)
  local x0, y0, x1, y1 = dom[1], dom[2], dom[3], dom[4]
  local function solve(n, u)
    local obs = {}
    for _, p in ipairs(pts) do
      local fx, fy = (p[1] - x0) / (x1 - x0) * n, (p[2] - y0) / (y1 - y0) * n
      local i, j = min(n - 1, max(0, floor(fx))), min(n - 1, max(0, floor(fy)))
      local s, t = fx - i, fy - j
      local k = j * (n + 1) + i + 1
      obs[#obs + 1] = {k, (1 - s) * (1 - t), s * (1 - t), (1 - s) * t, s * t, p[3]}
    end
    local M = (n + 1) * (n + 1)
    local lam = 40 * n * n / max(#obs, 1)
    if lam > 60 then lam = 60 end
    local eps = 1e-4
    local w = n + 1
    local function apply(v)
      local r = {}
      for k = 1, M do r[k] = 0 end
      for j = 0, n do
        for i = 0, n do
          local k = j * w + i + 1
          if i > 0 and i < n then
            local e = v[k - 1] - 2 * v[k] + v[k + 1]
            r[k - 1] = r[k - 1] + e; r[k] = r[k] - 2 * e; r[k + 1] = r[k + 1] + e
          end
          if j > 0 and j < n then
            local e = v[k - w] - 2 * v[k] + v[k + w]
            r[k - w] = r[k - w] + e; r[k] = r[k] - 2 * e; r[k + w] = r[k + w] + e
          end
          if i < n and j < n then
            local e = 2 * (v[k] - v[k + 1] - v[k + w] + v[k + w + 1])
            r[k] = r[k] + e; r[k + 1] = r[k + 1] - e; r[k + w] = r[k + w] - e; r[k + w + 1] = r[k + w + 1] + e
          end
          if i < n then local e = eps * (v[k + 1] - v[k]); r[k + 1] = r[k + 1] + e; r[k] = r[k] - e end
          if j < n then local e = eps * (v[k + w] - v[k]); r[k + w] = r[k + w] + e; r[k] = r[k] - e end
        end
      end
      for _, o in ipairs(obs) do
        local k = o[1]
        local e = lam * (o[2] * v[k] + o[3] * v[k + 1] + o[4] * v[k + w] + o[5] * v[k + w + 1])
        r[k] = r[k] + e * o[2]; r[k + 1] = r[k + 1] + e * o[3]
        r[k + w] = r[k + w] + e * o[4]; r[k + w + 1] = r[k + w + 1] + e * o[5]
      end
      return r
    end
    local b = {}
    for k = 1, M do b[k] = 0 end
    for _, o in ipairs(obs) do
      local k, e = o[1], lam * o[6]
      b[k] = b[k] + e * o[2]; b[k + 1] = b[k + 1] + e * o[3]
      b[k + w] = b[k + w] + e * o[4]; b[k + w + 1] = b[k + w + 1] + e * o[5]
    end
    local Au = apply(u)
    local r, p, rr, bb = {}, {}, 0, 0
    for k = 1, M do r[k] = b[k] - Au[k]; p[k] = r[k]; rr = rr + r[k] * r[k]; bb = bb + b[k] * b[k] end
    for _ = 1, 250 do
      if rr < 1e-12 * bb then break end
      local Ap = apply(p)
      local pAp = 0
      for k = 1, M do pAp = pAp + p[k] * Ap[k] end
      local al = rr / pAp
      local r2 = 0
      for k = 1, M do u[k] = u[k] + al * p[k]; r[k] = r[k] - al * Ap[k]; r2 = r2 + r[k] * r[k] end
      local be = r2 / rr
      rr = r2
      for k = 1, M do p[k] = r[k] + be * p[k] end
    end
    return u
  end
  local function at(u, n, fx, fy)
    fx, fy = max(0, min(n, fx)), max(0, min(n, fy))
    local i, j = min(n - 1, floor(fx)), min(n - 1, floor(fy))
    local s, t = fx - i, fy - j
    local k = j * (n + 1) + i + 1
    return (1 - s) * (1 - t) * u[k] + s * (1 - t) * u[k + 1] + (1 - s) * t * u[k + n + 1] + s * t * u[k + n + 2]
  end
  local mean = 0
  for _, p in ipairs(pts) do mean = mean + p[3] / #pts end
  local n = 5
  local u = {}
  for k = 1, 36 do u[k] = mean end
  u = solve(n, u)
  while n < N do
    local m = min(2 * n, N)
    local v = {}
    for j = 0, m do for i = 0, m do v[j * (m + 1) + i + 1] = at(u, n, i * n / m, j * n / m) end end
    n = m
    u = solve(n, v)
  end
  return function(x, y) return at(u, n, (x - x0) / (x1 - x0) * n, (y - y0) / (y1 - y0) * n) end
end

-- Hoehenlinien einer Funktion (wandernde Quadrate), zu Linienzuegen verbunden
local function isolines(f, dom, n, level)
  local x0, y0, x1, y1 = dom[1], dom[2], dom[3], dom[4]
  local dx, dy = (x1 - x0) / n, (y1 - y0) / n
  local G = {}
  for j = 0, n do G[j] = {}; for i = 0, n do
    local v = f(x0 + i * dx, y0 + j * dy) - level
    if v == 0 then v = 1e-12 end
    G[j][i] = v end end
  local adj, pos = {}, {}
  local function link(a, pa, b, pb)
    pos[a], pos[b] = pa, pb
    adj[a] = adj[a] or {}; adj[b] = adj[b] or {}
    table.insert(adj[a], b); table.insert(adj[b], a)
  end
  for j = 0, n - 1 do
    for i = 0, n - 1 do
      local a, b, c, d = G[j][i], G[j][i + 1], G[j + 1][i + 1], G[j + 1][i]
      local X = {}
      local function cut(key, u, v, p, q)
        if (u > 0) ~= (v > 0) then
          local t = u / (u - v)
          X[#X + 1] = {key, {p[1] + t * (q[1] - p[1]), p[2] + t * (q[2] - p[2])}}
        end
      end
      local p00, p10 = {x0 + i * dx, y0 + j * dy}, {x0 + (i + 1) * dx, y0 + j * dy}
      local p11, p01 = {x0 + (i + 1) * dx, y0 + (j + 1) * dy}, {x0 + i * dx, y0 + (j + 1) * dy}
      cut("h" .. i .. ":" .. j, a, b, p00, p10)
      cut("v" .. (i + 1) .. ":" .. j, b, c, p10, p11)
      cut("h" .. i .. ":" .. (j + 1), d, c, p01, p11)
      cut("v" .. i .. ":" .. j, a, d, p00, p01)
      if #X == 2 then link(X[1][1], X[1][2], X[2][1], X[2][2])
      elseif #X == 4 then
        -- Sattel: Mittelwert entscheidet
        local m = (a + b + c + d) > 0
        if m == (a > 0) then
          link(X[1][1], X[1][2], X[2][1], X[2][2]); link(X[3][1], X[3][2], X[4][1], X[4][2])
        else
          link(X[1][1], X[1][2], X[4][1], X[4][2]); link(X[2][1], X[2][2], X[3][1], X[3][2])
        end
      end
    end
  end
  local used, L = {}, {}
  local keys = {}
  for k in pairs(adj) do keys[#keys + 1] = k end
  table.sort(keys)
  local function walk(k)
    local P = {pos[k]}
    used[k] = true
    local go = true
    while go do
      go = false
      for _, q in ipairs(adj[k]) do
        if not used[q] then used[q] = true; P[#P + 1] = pos[q]; k = q; go = true; break end
      end
    end
    return P, k
  end
  for _, k in ipairs(keys) do if not used[k] and #adj[k] == 1 then L[#L + 1] = {P = walk(k)} end end
  for _, k in ipairs(keys) do if not used[k] then L[#L + 1] = {P = walk(k), closed = true} end end
  return L
end

-- \dgTerrainFunction[domain={x0,y0,x1,y1}, step=1, name=, samples=]{Ausdruck in x,y}
DG.kinds.terrainfunction = function(sc, oo, a, st)
  local dom = numlist(oo.domain or "0,0,8,6")
  local env = setmetatable({}, {__index = I.mathenv})
  local chunk, err = load("return " .. stripbraces(a[1]), "terrain", "t", env)
  if not chunk then warn("terrain function: " .. tostring(err)); return end
  local function f(x, y) env.x, env.y = x, y; return chunk() end
  local T = {o = oo, step = st, show = sc.shown(oo, st), xs = sc.extrastyle(oo, st), contours = {},
    name = oo.name and trim(oo.name) or "terrain", f = f, dom = dom}
  local lo, hi = math.huge, -math.huge
  for i = 0, 40 do for j = 0, 40 do
    local z = f(dom[1] + (dom[3] - dom[1]) * i / 40, dom[2] + (dom[4] - dom[2]) * j / 40)
    lo, hi = min(lo, z), max(hi, z)
  end end
  local step = num(oo.step, 1)
  for k = ceil(lo / step - 1e-9), floor(hi / step + 1e-9) do
    for _, l in ipairs(isolines(f, dom, floor(num(oo.samples, 50)), k * step)) do
      if #l.P >= 4 then T.contours[#T.contours + 1] = {h = k * step, pts = l.P, samples = l.P, closed = l.closed} end
    end
  end
  sc.terrains[#sc.terrains + 1] = T
end

local function findterrain(sc, name)
  for _, T in ipairs(sc.terrains) do if not name or T.name == trim(name) then return T end end
  warn("no terrain defined")
end
-- Hoehe des Urgelaendes
local function heightof(sc, T, oo)
  if T.f then return T.f, T.dom end
  local pts = {}
  local dom = oo.domain and numlist(oo.domain)
  if not dom then
    dom = {math.huge, math.huge, -math.huge, -math.huge}
    for _, c in ipairs(T.contours) do
      for _, p in ipairs(c.samples) do
        dom = {min(dom[1], p[1]), min(dom[2], p[2]), max(dom[3], p[1]), max(dom[4], p[2])}
      end
    end
  end
  for _, c in ipairs(T.contours) do
    for i, p in ipairs(c.samples) do if i % 2 == 1 then pts[#pts + 1] = {p[1], p[2], c.h} end end
  end
  for _, g in ipairs(groups(T.o.spots or "")) do local q = numlist(g); pts[#pts + 1] = {q[1], q[2], q[3] or 0}; pts[#pts + 1] = pts[#pts] end
  T.dom = dom
  T.f = fitgrid(pts, dom, 32)
  return T.f, dom
end

----------------------------------------------------------------------------
-- Erdkoerper: \dgEarthwork[height=, cut=1, fill=1.5, step=, of=, name=,
--   hachures, contours]{(x,y) (x,y) ...}
----------------------------------------------------------------------------
local function edgesof(P)
  if I.area2(P) < 0 then local R = {}; for i = #P, 1, -1 do R[#R + 1] = P[i] end; P = R end
  local E, n = {}, #P
  for i = 1, n do
    local a, b = P[i], P[i % n + 1]
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local l = sqrt(dx * dx + dy * dy)
    E[i] = {a = a, b = b, l = l, t = {dx / l, dy / l}, n = {dy / l, -dx / l}}   -- n nach aussen
  end
  for i = 1, n do
    local e, f = E[i], E[i % n + 1]
    local cr, dt = e.t[1] * f.t[2] - e.t[2] * f.t[1], e.t[1] * f.t[1] + e.t[2] * f.t[2]
    local k = tan(math.atan(cr, dt) / 2)
    e.k1, f.k0 = k, k                 -- Gehrung: Laengenzuwachs je Abstand
  end
  return P, E
end
local function convex(E) for _, e in ipairs(E) do if e.k1 < -1e-9 then return false end end return true end
local function outdist(W, x, y)
  if I.inpoly(x, y, W.P) then return 0 end
  if W.convex then
    local d = 0
    for _, e in ipairs(W.E) do d = max(d, (x - e.a[1]) * e.n[1] + (y - e.a[2]) * e.n[2]) end
    return d
  end
  local d = math.huge
  for _, e in ipairs(W.E) do
    local s = max(0, min(e.l, (x - e.a[1]) * e.t[1] + (y - e.a[2]) * e.t[2]))
    d = min(d, sqrt((x - e.a[1] - s * e.t[1]) ^ 2 + (y - e.a[2] - s * e.t[2]) ^ 2))
  end
  return d
end
local function finalheight(T, f, x, y)
  local z = f(x, y)
  for _, W in ipairs(T.earth or {}) do
    local d = outdist(W, x, y)
    if d == 0 then z = W.H else z = max(min(z, W.H + d / W.mc), W.H - d / W.mf) end
  end
  return z
end
DG.kinds.earthwork = function(sc, oo, a, st)
  local T = findterrain(sc, oo.of)
  if not T then return end
  local f, dom = heightof(sc, T, oo)
  local P = {}
  for _, g in ipairs(groups(a[1])) do local p = sc:point(g); P[#P + 1] = {p[1], p[2]} end
  local P2, E = edgesof(P)
  local W = {P = P2, E = E, convex = convex(E), H = num(oo.height, 0), mc = num(oo.cut, 1), mf = num(oo.fill, 1.5),
    o = oo, show = sc.shown(oo, st), xs = sc.extrastyle(oo, st), T = T, name = oo.name and trim(oo.name) or "earthwork"}
  if W.show then T.earth = T.earth or {}; table.insert(T.earth, W) end
  -- Massen: Unterschied zwischen Urgelaende und fertiger Flaeche
  local cutv, fillv, n = 0, 0, 100
  local dx, dy = (dom[3] - dom[1]) / n, (dom[4] - dom[2]) / n
  local one = {earth = {W}}
  for i = 0, n - 1 do for j = 0, n - 1 do
    local x, y = dom[1] + (i + 0.5) * dx, dom[2] + (j + 0.5) * dy
    local z = f(x, y)
    local d = z - finalheight(one, f, x, y)
    if d > 0 then cutv = cutv + d * dx * dy else fillv = fillv - d * dx * dy end
  end end
  sc.earthvol = sc.earthvol or {}
  sc.earthvol[W.name] = {cutv, fillv}
  sc:addviewdraw({solution = oo.solution}, st, function(V, out, xs)
    if not sc.cotated then return end
    local size = max(dom[3] - dom[1], dom[4] - dom[2])
    local ds = size / 400
    -- Austritt der Boeschung entlang der Normalen bei u auf Kante e
    local function pt(e, u, d) return {e.a[1] + u * e.t[1] + d * e.n[1], e.a[2] + u * e.t[2] + d * e.n[2]} end
    local function day(e, u)
      local d0 = 0
      if u < 0 then d0 = -u / max(e.k0, 1e-9) elseif u > e.l then d0 = (u - e.l) / max(e.k1, 1e-9) end
      local lim = size
      if u >= 0 and u <= e.l then
        if e.k0 < 0 then lim = min(lim, u / -e.k0) end
        if e.k1 < 0 then lim = min(lim, (e.l - u) / -e.k1) end
      end
      local p = pt(e, u, d0)
      if p[1] < dom[1] or p[1] > dom[3] or p[2] < dom[2] or p[2] > dom[4] then return nil, nil, 1 end
      local s = f(p[1], p[2]) - W.H
      s = s >= 0 and 1 or -1
      local m = s > 0 and W.mc or W.mf
      local function g(d) local q = pt(e, u, d); return s * (f(q[1], q[2]) - (W.H + s * d / m)) end
      if g(d0) <= 1e-9 then return nil, nil, s end
      local d = d0
      while d < lim do
        local q = pt(e, u, d + ds)
        if q[1] < dom[1] or q[1] > dom[3] or q[2] < dom[2] or q[2] > dom[4] then return d0, d, s end
        if g(d + ds) <= 0 then
          local lo, hi = d, d + ds
          for _ = 1, 20 do local c = (lo + hi) / 2; if g(c) > 0 then lo = c else hi = c end end
          return d0, min(hi, lim), s
        end
        d = d + ds
      end
      return d0, lim, s
    end
    local step = num(oo.step, num(T.o.step, 1))
    local sp = num(oo["hachure distance"], 0.25)
    for _, e in ipairs(E) do
      -- Streifen gleichen Vorzeichens
      local reach = 0
      for i = 0, 20 do local _, d1 = day(e, e.l * i / 20); reach = max(reach, d1 or 0) end
      local ext = 1.6 * reach + 0.2
      local u0, u1 = -max(0, e.k0) * ext, e.l + max(0, e.k1) * ext
      local n = ceil((u1 - u0) / (size / 250))
      local runs, cur = {}, nil
      local us = {}
      for i = 0, n do us[#us + 1] = u0 + (u1 - u0) * i / n end
      us[#us + 1] = 0; us[#us + 1] = e.l
      table.sort(us)
      for _, u in ipairs(us) do
        local d0, d1, s = day(e, u)
        if d0 then
          if not cur or cur.s ~= s then cur = {s = s}; runs[#runs + 1] = cur end
          cur[#cur + 1] = {u, d0, d1}
        else cur = nil end
      end
      for _, R in ipairs(runs) do
        if #R >= 2 then
          local kind = R.s > 0 and "dg cut slope" or "dg fill slope"
          local m = R.s > 0 and W.mc or W.mf
          local A, B = {}, {}
          for _, r in ipairs(R) do A[#A + 1] = pt(e, r[1], r[2]); B[#B + 1] = pt(e, r[1], r[3]) end
          local C = {}
          for _, p in ipairs(A) do C[#C + 1] = p end
          for i = #B, 1, -1 do C[#C + 1] = B[i] end
          out:add("\\fill[" .. kind .. xs .. "] " .. out:path(C) .. "--cycle;")
          -- Hoehenlinien der Boeschung
          if bool(oo.contours, true) then
            local k = R.s > 0 and floor(W.H / step + 1e-9) + 1 or ceil(W.H / step - 1e-9) - 1
            for _ = 1, 100 do
              local d = abs(k * step - W.H) * m
              if d > reach * 1.6 + 1 then break end
              local seg
              for i = 1, #R + 1 do
                local r = R[i]
                if r and d >= r[2] - 1e-9 and d <= r[3] + 1e-9 then
                  if not seg then seg = {r[1], r[1]} else seg[2] = r[1] end
                elseif seg then
                  if seg[2] - seg[1] > ds then out:add("\\draw[dg slope contour" .. xs .. "] " .. out:path({pt(e, seg[1], d), pt(e, seg[2], d)}) .. ";") end
                  seg = nil
                end
              end
              k = k + R.s
            end
          end
          -- Boeschungsschraffen: abwechselnd lang und kurz, vom oberen Rand aus
          if bool(oo.hachures, true) then
            local k = 0
            local last = -math.huge
            for _, r in ipairs(R) do
              if r[1] - last >= sp and r[3] - r[2] > 0.02 then
                last = r[1]
                k = k + 1
                local p, q = pt(e, r[1], r[2]), pt(e, r[1], r[3])
                if R.s > 0 then p, q = q, p end
                if k % 2 == 0 then q = {p[1] + 0.45 * (q[1] - p[1]), p[2] + 0.45 * (q[2] - p[2])} end
                out:add("\\draw[dg hachure" .. xs .. "] " .. out:path({p, q}) .. ";")
              end
            end
          end
          out:add("\\draw[dg daylight line" .. xs .. "] " .. out:path(B) .. ";")
        end
      end
      -- Gehrungslinie an der Ecke b
      if e.k1 > 1e-9 then
        local dir = {e.t[1] * e.k1 + e.n[1], e.t[2] * e.k1 + e.n[2]}
        local z = f(e.b[1], e.b[2])
        local s = z >= W.H and 1 or -1
        local m = s > 0 and W.mc or W.mf
        local d = 0
        while d < size do
          local x0, y0 = e.b[1] + (d + ds) * dir[1], e.b[2] + (d + ds) * dir[2]
          if x0 < dom[1] or x0 > dom[3] or y0 < dom[2] or y0 > dom[4] then break end
          local x, y = e.b[1] + d * dir[1], e.b[2] + d * dir[2]
          if s * (f(x, y) - W.H - s * d / m) <= 0 then break end
          d = d + ds
        end
        if d > 2 * ds then out:add("\\draw[dg slope edge" .. xs .. "] " .. out:path({e.b, {e.b[1] + d * dir[1], e.b[2] + d * dir[2]}}) .. ";") end
      end
    end
    out:add("\\filldraw[dg platform" .. xs .. "] " .. out:path(P2) .. "--cycle;")
    local cx, cy = 0, 0
    for _, p in ipairs(P2) do cx, cy = cx + p[1] / #P2, cy + p[2] / #P2 end
    if bool(oo.label, true) then
      out:add("\\node[dg contour label" .. xs .. "] at " .. out:pt(cx, cy) .. " {\\dgHeight{" .. fmt(W.H) .. "}};")
    end
  end)
end
DG.valuehooks["cut volume"] = function(sc, n) local v = sc.earthvol and sc.earthvol[n ~= "" and n or "earthwork"]; return v and v[1] or 0 end
DG.valuehooks["fill volume"] = function(sc, n) local v = sc.earthvol and sc.earthvol[n ~= "" and n or "earthwork"]; return v and v[2] or 0 end
DG.valuehooks["terrain height"] = function(sc, args, P) local T = sc.terrains[1]; if not T then return 0 end
  local f = heightof(sc, T, {}); local p = P(1); return finalheight(T, f, p[1], p[2]) end

----------------------------------------------------------------------------
-- Gelaende als Flaeche: \dgTerrainSurface[grid=24, base=, exaggeration=1,
--   contours, fill=, colors={..}, of=]
----------------------------------------------------------------------------
DG.kinds.terrainsurface = function(sc, oo, a, st)
  local T = findterrain(sc, oo.of)
  if not T then return end
  local f, dom = heightof(sc, T, oo)
  if oo.domain then dom = numlist(oo.domain) end
  local n = floor(num(oo.grid, 22))
  local function axis(k)
    local L, lo, hi = {}, dom[k], dom[k + 2]
    for i = 0, n do L[#L + 1] = lo + (hi - lo) * i / n end
    -- Kanten der Erdkoerper ins Gitter aufnehmen
    for _, W in ipairs(T.earth or {}) do
      for _, p in ipairs(W.P) do if p[k] > lo and p[k] < hi then L[#L + 1] = p[k] end end
    end
    table.sort(L)
    local R = {L[1]}
    for i = 2, #L do
      if L[i] - R[#R] > 0.15 * (hi - lo) / n then R[#R + 1] = L[i] end
    end
    R[#R] = hi
    return R
  end
  local X, Y = axis(1), axis(2)
  local ex = num(oo.exaggeration, 1)
  local zmin, zmax = math.huge, -math.huge
  local Z = {}
  for j = 1, #Y do Z[j] = {}; for i = 1, #X do
    local z = finalheight(T, f, X[i], Y[j]); Z[j][i] = z
    zmin, zmax = min(zmin, z), max(zmax, z) end end
  local ref = num(oo.reference, 0)
  local S = {V = {}, F = {}, group = {}, attr = {}, vnames = {}, closed = false, crease = 2, tf = function(p) return p end}
  local w = #X
  for j = 1, #Y do for i = 1, w do S.V[#S.V + 1] = {X[i], Y[j], ref + ex * (Z[j][i] - ref)} end end
  local cols = oo.colors and namelist(oo.colors) or {oo.fill or "green!18"}
  local light = vunit({-0.5, 0.6, 1})
  local step = num(T.o.step, 1)
  local cuts = {}
  local levels, seen = {}, {}
  for _, c in ipairs(T.contours) do if not seen[c.h] then seen[c.h] = true; levels[#levels + 1] = ref + ex * (c.h - ref) end end
  local function tri(p, q, r)
    S.F[#S.F + 1] = {p, q, r}
    local fi = #S.F
    S.group[fi] = 1
    local A, B, C = S.V[p], S.V[q], S.V[r]
    local N = vunit(vcross(vsub(B, A), vsub(C, A)))
    local z = ((A[3] + B[3] + C[3]) / 3 - ref) / ex + ref
    local fc = "tdgterrain1"
    if #cols > 1 then
      local v = max(0, min(1, (z - zmin) / max(zmax - zmin, 1e-9))) * (#cols - 1)
      local ci = min(#cols - 2, floor(v))
      fc = "tdgterrain" .. (ci + 2) .. "!" .. fmt(100 * (v - ci)) .. "!tdgterrain" .. (ci + 1)
    end
    local pct = floor(100 * (0.62 + 0.38 * max(0, vdot(N, light))) + 0.5)
    S.attr[fi] = {root = S, rf = fi, group = 1, fill = fc, pct = pct}
    if bool(oo.contours, true) then
      for _, h in ipairs(levels) do
        local H = {}
        for _, e in ipairs({{A, B}, {B, C}, {C, A}}) do
          local u, v = e[1][3] - h, e[2][3] - h
          if (u > 0) ~= (v > 0) then H[#H + 1] = vlerp(e[1], e[2], u / (u - v)) end
        end
        if #H == 2 and vnorm(vsub(H[1], H[2])) > 1e-7 then cuts[#cuts + 1] = {H[1], H[2], fi} end
      end
    end
  end
  for j = 1, #Y - 1 do
    for i = 1, w - 1 do
      local p = (j - 1) * w + i
      -- Diagonale entlang der kleineren Hoehendifferenz
      if abs(S.V[p][3] - S.V[p + w + 1][3]) <= abs(S.V[p + 1][3] - S.V[p + w][3]) then
        tri(p, p + 1, p + w + 1); tri(p, p + w + 1, p + w)
      else tri(p, p + 1, p + w); tri(p + 1, p + w + 1, p + w) end
    end
  end
  if oo.base then
    -- Blockbild: Seitenwaende bis zur Hoehe base
    local b = ref + ex * (num(oo.base, 0) - ref)
    local h = #Y
    local sides = {}
    local s1, s2, s3, s4 = {}, {}, {}, {}
    for i = 1, w do s1[i] = i; s3[i] = (h - 1) * w + (w + 1 - i) end
    for j = 1, h do s2[j] = j * w; s4[j] = (h - j) * w + 1 end
    for k, s in ipairs({s1, s2, s3, s4}) do
      local p, q = S.V[s[1]], S.V[s[#s]]
      S.V[#S.V + 1] = {p[1], p[2], b}
      S.V[#S.V + 1] = {q[1], q[2], b}
      local F = {#S.V - 1, #S.V}
      for i = #s, 1, -1 do F[#F + 1] = s[i] end
      S.F[#S.F + 1] = F
      S.attr[#S.F] = {root = S, rf = #S.F, fill = oo["side fill"] or ("brown!" .. (k % 2 == 1 and 35 or 25))}
    end
  end
  S.o = {hidden = oo.hidden or "none", style = oo.style, occlude = oo.occlude}
  S.cuts, S.colors, S.contourstyle = cuts, cols, 'dg terrain outline'
  S.show, S.step, S.xs = sc.shown(oo, st), st, sc.extrastyle(oo, st)
  S.name = oo.name and trim(oo.name) or "surface"
  S.closed = false
  sc.solids[#sc.solids + 1] = S
  sc.solidname[S.name] = S
end
table.insert(DG.backhooks, function(sc, view, out)
  for _, S in ipairs(sc.solids) do
    for i, c in ipairs(S.colors or {}) do out:add("\\colorlet{tdgterrain" .. i .. "}{" .. c .. "}") end
  end
end)
table.insert(DG.segmenthooks, function(sc, view)
  local L = {}
  for _, S in ipairs(sc.solids) do
    if S.cuts and S.show then
      for _, c in ipairs(S.cuts) do
        L[#L + 1] = {a = c[1], b = c[2], style = "dg contour", xs = S.xs, hidden = "none", occlude = true, skip = {[S.fidx[c[3]] or 0] = true}}
      end
    end
  end
  return L
end)

----------------------------------------------------------------------------
-- Daecher mit Ueberstand und Traufhoehen: Schluessel overhang=, eaves={..}
----------------------------------------------------------------------------
local function offset(P, d)
  -- jede Kante i um d[i] nach aussen (P gegen den Uhrzeigersinn)
  local n, R = #P, {}
  local E = {}
  for i = 1, n do
    local a, b = P[i], P[i % n + 1]
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local l = sqrt(dx * dx + dy * dy)
    E[i] = {n = {dy / l, -dx / l}, c = (a[1] * dy - a[2] * dx) / l + d[i]}
  end
  for i = 1, n do
    local e, f = E[(i - 2) % n + 1], E[i]
    local det = e.n[1] * f.n[2] - e.n[2] * f.n[1]
    if abs(det) < 1e-9 then R[i] = {P[i][1] + d[i] * f.n[1], P[i][2] + d[i] * f.n[2]}
    else R[i] = {(e.c * f.n[2] - f.c * e.n[2]) / det, (e.n[1] * f.c - f.n[1] * e.c) / det} end
  end
  return R
end
local function wrap(S) S.vnames = S.vnames or {}; S.o = S.o or {}; S.crease = S.crease or 2; S.group = S.group or {}; I.orient(S); return S end
local function shiftz(S, z) for _, p in ipairs(S.V) do p[3] = p[3] + z end return S end
local function op(kind, A, B)
  local ok, R = pcall(CSG.op, DG.csg_to(wrap(A)), DG.csg_to(wrap(B)), kind)
  if not ok or #R.facets == 0 then warn("roof: " .. kind .. " failed" .. (ok and "" or (": " .. tostring(R)))); return A end
  -- Herkunft vergessen: ein einziger Koerper
  local S = {V = {}, F = {}, group = {}}
  for i, v in ipairs(R.vertices) do S.V[i] = {v.x, v.y, v.z} end
  for i, f in ipairs(R.facets) do S.F[i] = f end
  return S
end
DG.roofhook = function(sc, o, B, P)
  local n = #B
  local eav = o.eaves and numlist(o.eaves) or {}
  local h = num(o.h, 0)
  local pit = {}
  for i = 1, n do pit[i] = P[i] or P[#P] or 45; eav[i] = eav[i] or eav[#eav] or h end
  local rev = I.area2(B) < 0
  if rev then
    local Q, p2, e2 = {}, {}, {}
    for i = 1, n do Q[i] = B[n + 1 - i]; local k = (n - i - 1) % n + 1; p2[i], e2[i] = pit[k], eav[k] end
    B, pit, eav = Q, p2, e2
  end
  local ov, go = num(o.overhang, 0), num(o["gable overhang"], num(o.overhang, 0))
  local zb = math.huge
  for i = 1, n do if pit[i] < 89.999 then zb = min(zb, eav[i] - ov * tan(pit[i] * pi / 180)) end end
  if zb == math.huge then return nil end
  local D, O, plain = {}, {}, true
  for i = 1, n do
    if pit[i] >= 89.999 then D[i], O[i] = go, go
    else
      O[i] = ov
      D[i] = (eav[i] - zb) / tan(pit[i] * pi / 180)
      if abs(D[i] - ov) > 1e-6 then plain = false end
    end
  end
  local simple = plain and ov == 0 and go == 0
  local data = {n = n, B = B, pit = pit, eav = eav, rev = rev, edges = {}}
  local R, S
  if simple and not o.eaves then
    return nil, data
  end
  R = I.roofsolid(offset(B, D), pit, 0, o)
  S = shiftz(I.facets2solid(R.facets), zb)
  local top = 0
  for _, p in ipairs(S.V) do top = max(top, p[3]) end
  if not plain then
    S = op("intersection", S, shiftz(I.prism(offset(B, O), top - zb + 2), zb - 1))
    if ov > 0 then
      -- hoehere Traufen: Ueberstand unten bis zur Traufe wegnehmen
      for i = 1, n do
        local lowz = eav[i] - ov * tan(min(pit[i], 89) * pi / 180)
        if pit[i] < 89.999 and lowz - zb > 1e-6 then
          local a, b = B[i], B[i % n + 1]
          local dx, dy = b[1] - a[1], b[2] - a[2]
          local l = sqrt(dx * dx + dy * dy)
          local tx, ty, nx, ny = dx / l, dy / l, dy / l, -dx / l
          local m = 2 * ov
          local Q = {{a[1] - m * tx, a[2] - m * ty}, {a[1] - m * tx + m * nx, a[2] - m * ty + m * ny},
            {b[1] + m * tx + m * nx, b[2] + m * ty + m * ny}, {b[1] + m * tx, b[2] + m * ty}}
          S = op("difference", S, shiftz(I.prism(Q, lowz - zb + 1), zb - 1))
        end
      end
    end
  end
  if zb > 1e-6 then S = op("union", S, I.prism(B, zb)) end
  S.skel, S.h0, S.skelclip = R.skel, zb, offset(B, O)
  S.group = {}
  return S
end

-- \dgDormer[edge=1, at=0.5, width=1.2, height=0.9, inset=0.6, type=gable|flat|
--   shed|hip, pitch=45]{Dach}
DG.kinds.dormer = function(sc, oo, a, st)
  local S = DG.findsolid(sc, a[1])
  if not S then return end
  local o = S.o
  local B = {}
  for _, g in ipairs(groups(o.base or o.outline or "")) do local p = sc:point(g); B[#B + 1] = {p[1], p[2]} end
  if #B == 0 then
    local w, d = num(o.a, 4), num(o.b, 3)
    B = {{0, 0}, {w, 0}, {w, d}, {0, d}}
  end
  local P = numlist(o.pitch or o.pitches or "45")
  local k = floor(num(oo.edge, 1))
  local p = B[k]
  if not p then warn("dormer: no edge " .. k); return end
  local q = B[k % #B + 1]
  local ea = o.eaves and numlist(o.eaves) or {}
  local eave = ea[k] or ea[#ea] or num(o.h, #groups(o.base or "") > 0 and 0 or 2)
  local main = tan((P[k] or P[#P] or 45) * pi / 180)
  local dx, dy = q[1] - p[1], q[2] - p[2]
  local l = sqrt(dx * dx + dy * dy)
  local t = {dx / l, dy / l}
  local nin = I.area2(B) > 0 and {-t[2], t[1]} or {t[2], -t[1]}
  local at = num(oo.at, 0.5)
  if at <= 1 then at = at * l end
  local w, h, s = num(oo.width, 1.2), num(oo.height, 0.9), num(oo.inset, 0.6)
  local z0 = eave + s * main
  local z1 = z0 + h
  local zu = z0 - min(0.5 * s * main, 0.3)
  local ty = trim(tostring(oo.type or "gable"))
  local pitch = tan(num(oo.pitch, ty == "shed" and 15 or 45) * pi / 180)
  local function W(u, d, z) return {p[1] + (at + u) * t[1] + (s + d) * nin[1], p[2] + (at + u) * t[2] + (s + d) * nin[2], z} end
  local F = {}
  local function body(prof, depth)   -- Querschnitt (u, z), nach innen verschoben
    local V = {}
    for _, r in ipairs(prof) do V[#V + 1] = r end
    local m = #V
    local f, b = {}, {}
    for i = 1, m do f[i] = W(V[i][1], 0, V[i][2]); b[m + 1 - i] = W(V[i][1], depth, V[i][2]) end
    F = {f, b}
    for i = 1, m do
      local r, r2 = V[i], V[i % m + 1]
      F[#F + 1] = {W(r[1], 0, r[2]), W(r[1], depth, r[2]), W(r2[1], depth, r2[2]), W(r2[1], 0, r2[2])}
    end
  end
  if ty == "flat" or ty == "shed" then
    local ps = ty == "shed" and pitch or 0
    if ps >= main then warn("dormer: shed pitch must be smaller than the roof pitch"); return end
    local d = h / (main - ps) + 0.02
    local zt = z1 + d * ps
    local L = {{0, zu}, {0, z1}, {d, zt}, {d, zu}}
    local A, C = {}, {}
    for i, r in ipairs(L) do A[i] = W(-w / 2, r[1], r[2]); C[5 - i] = W(w / 2, r[1], r[2]) end
    F = {A, C}
    for i = 1, 4 do
      local r, r2 = L[i], L[i % 4 + 1]
      F[#F + 1] = {W(-w / 2, r[1], r[2]), W(w / 2, r[1], r[2]), W(w / 2, r2[1], r2[2]), W(-w / 2, r2[1], r2[2])}
    end
  else
    local z2 = z1 + w / 2 * pitch
    body({{-w / 2, zu}, {w / 2, zu}, {w / 2, z1}, {0, z2}, {-w / 2, z1}}, (z2 - z0) / main + 0.02)
  end
  local T = wrap(I.facets2solid(F))
  if ty == "hip" then
    local n = vunit({-nin[1] * pitch, -nin[2] * pitch, 1})
    local c = vdot(n, W(0, 0, z1))
    local ok, R = pcall(CSG.halfspace, DG.csg_to(T), n, c)
    if ok then
      T = {V = {}, F = {}}
      for i, v in ipairs(R.vertices) do T.V[i] = {v.x, v.y, v.z} end
      for i, f in ipairs(R.facets) do T.F[i] = f end
      wrap(T)
    end
  end
  if S.tf then for i, v in ipairs(T.V) do T.V[i] = S.tf(v) end; I.orient(T) end
  T.o = {fill = oo.fill or (S.o.fill or S.o.color)}
  local R = DG.boolean(sc, "union", S, T)
  if not R then return end
  for i, U in ipairs(sc.solids) do if U == S then table.remove(sc.solids, i) end end
  R.o, R.name, R.step, R.closed = S.o, S.name, S.step, true
  R.show, R.xs, R.skelclip = S.show, S.xs, S.skelclip
  -- Traufkanten verschiedener Teile normal zeichnen
  sc.solids[#sc.solids + 1] = R
  sc.solidname[R.name or ""] = R
end
end
