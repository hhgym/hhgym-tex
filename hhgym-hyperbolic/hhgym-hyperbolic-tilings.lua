-- hhgym-hyperbolic-tilings.lua -- Rechenteil der Bibliothek tilings
-- Parkettierungen der Dreiecksgruppen (p,q,r) und Kacheln mit verformten Kanten.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local Z = require("hhgym-base-complex")
local cos, sin, pi, min, max = math.cos, math.sin, math.pi, math.min, math.max
local rad = pi / 180

return function(H, S)
  local Hd, V, out, num, warn = S.Hd, S.V, S.out, S.num, S.warn
  local apply, compose = H.apply, H.compose
  local INF = math.huge

  -- Grunddreieck mit Winkeln pi/p, pi/q, pi/r (inf: Ecke im Unendlichen).
  -- Die erste endliche Ecke liegt in der Mitte.
  local function basetriangle(m, phi0)
    local a = {}
    for i = 1, 3 do a[i] = m[i] == INF and 0 or pi / m[i] end
    if a[1] + a[2] + a[3] >= pi - 1e-9 then return nil end
    local T = {}
    local c
    for i = 1, 3 do if a[i] > 0 then c = i break end end
    if not c then
      for i = 1, 3 do T[i] = Z.expi(phi0 + pi / 2 + (i - 1) * 2 * pi / 3) end
      return T
    end
    local i, j = c % 3 + 1, (c + 1) % 3 + 1 -- Umlaufsinn erhalten
    local function side(x, y, z) -- Seite zwischen den Ecken mit Winkeln x, y (gegenueber z)
      if y == 0 then return INF end
      return H.acosh((cos(z) + cos(x) * cos(y)) / (sin(x) * sin(y)))
    end
    local function at(d, w)
      return Z.scale(d == INF and 1 or H.tanh(d / 2), Z.expi(phi0 + w))
    end
    T[c] = { 0, 0 }
    T[i] = at(side(a[c], a[i], a[j]), 0)
    T[j] = at(side(a[c], a[j], a[i]), a[c])
    return T
  end
  local function incenter(T) -- Inkreismittelpunkt, auch mit Fernpunkten: Schnitt zweier Halbierender
    local X = { 0, 0, 0 }
    -- Summe der Schalenvektoren, gewichtet mit sinh der Gegenseite; Fernpunkte
    -- werden durch nahe innere Punkte ersetzt (nur als Kennpunkt der Kachel noetig)
    for k = 1, 3 do
      local p = T[k]
      if H.isideal(p) then p = Z.scale(H.tanh(0.5), p) end
      local h = H.d2h(p)
      for i = 1, 3 do X[i] = X[i] + h[i] end
    end
    return H.h2d(X)
  end

  function Hd.tritiling(o)
    local m = { num(o.p), num(o.q), num(o.r) }
    local T = basetriangle(m, (num(o.rotate) or 0) * rad)
    if not T then
      warn("Dreiecksgruppe (" .. o.p .. "," .. o.q .. "," .. o.r .. "): 1/p + 1/q + 1/r < 1 noetig")
      return
    end
    local name = o.name or "T"
    for k = 1, 3 do S.setpt(name .. k, T[k]) end
    local gens = {}
    for k = 1, 3 do gens[k] = H.reflection(T[k % 3 + 1], T[(k + 1) % 3 + 1]) end -- Seite gegenueber Ecke k
    local c0 = incenter(T)
    S.setpt(name .. "0", c0)
    if o.motif then S.prepare(o.motif) end
    local auto = o.depth == "auto"
    local keep = S.keepfun(num(o.res) or 0.1, o.on)
    local list, seen, full = H.enumerate(gens, c0, { depth = not auto and num(o.depth) or nil,
      max = num(o.max) or 6000, keep = auto and function(g, c) return keep(c, T, g) end or nil })
    if full then warn("Parkettierung nach " .. #list .. " Dreiecken abgebrochen (max tiles)") end
    local fills = o.fills or {}
    local nf = #fills
    local cells -- Farbe der Zellen (alle Dreiecke um ein Bild der Ecke cell)
    if nf > 0 and o.colorby == "cell" then
      local k = math.floor(num(o.cell) or 1)
      local clist, cseen, more = {}, {}, 0
      for _, e in ipairs(list) do
        e.cell = H.key(apply(e.g, T[k]))
        if not cseen[e.cell] then
          cseen[e.cell] = { nb = {} }
          clist[#clist + 1] = cseen[e.cell]
        end
      end
      for _, e in ipairs(list) do
        local nb = seen[H.key(apply(compose(e.g, gens[k]), c0))]
        if nb and nb.cell ~= e.cell then cseen[e.cell].nb[nb.cell] = true end
      end
      for _, cl in ipairs(clist) do
        local used = {}
        for kk in pairs(cl.nb) do if cseen[kk].color then used[cseen[kk].color] = true end end
        local c = 1
        while used[c] do c = c + 1 end
        if c > nf then more = max(more, c) end
        cl.color = (c - 1) % nf + 1
      end
      if more > 0 then warn("Nachbarn teilweise gleich gefaerbt: " .. more .. " Farben waeren noetig") end
      cells = cseen
    end
    local co = S.copts(o)
    local drawn = {}
    for idx, e in ipairs(list) do
      local g = e.g
      local use = not (o.group == "rotation" and g[5])
      if nf > 0 then
        local w
        if cells then w = cells[e.cell].color
        elseif o.colorby == "level" then w = e.level % nf + 1
        else w = g[5] and 2 or 1 end
        if w <= nf then
          local P = { apply(g, T[1]), apply(g, T[2]), apply(g, T[3]) }
          out:fillring(S.ring(P, o.on), fills[w], { on = o.on, back = co.back })
        end
      end
      if o.motif and use then out.coarse = idx > 1; S.motif(o.motif, g); out.coarse = nil end
      if o.polygons then
        for k = 1, 3 do -- jede Seite nur einmal
          local nb = H.key(apply(compose(g, gens[k]), c0))
          if not drawn[nb] then
            local cc = S.copts(o)
            cc.weight, cc.tol, cc.maxlen, cc.n = 0.05, 0.01, 0.5, 1
            out:curve(H.fsegment(apply(g, T[k % 3 + 1]), apply(g, T[(k + 1) % 3 + 1])), 0, 1, cc)
          end
        end
        drawn[e.key] = true
      end
      if idx == 1 and o.base then
        for k = 1, 3 do
          local cc = S.copts(o); cc.style = o.basestyle; cc.layer = "dots"
          out:curve(H.fsegment(T[k % 3 + 1], T[(k + 1) % 3 + 1]), 0, 1, cc)
        end
      end
    end
  end

  -- Kacheln mit verformten Kanten: {p,q}, jede Kante punktsymmetrisch zu ihrer
  -- Mitte. o.edge: "(s,h) ..." zwischen Ecke (s=0) und Kantenmitte (s=1), h =
  -- Abstand von der Kante (positiv: aus der Grundkachel heraus)
  function Hd.shapetiling(o)
    local p, q = math.floor(num(o.p) + 0.5), math.floor(num(o.q) + 0.5)
    o.type = "midpoint"
    local ok, list, verts, mids, gens, seen = pcall(H.tiling, p, q, o, S.keepfun(num(o.res) or 0.1, o.on))
    if not ok then warn(tostring(list)); return end
    if o.name then
      for k = 1, p do S.setpt(o.name .. k, verts[k]) end
      S.setpt(o.name .. "0", { 0, 0 })
    end
    if o.motif then S.prepare(o.motif) end
    local half = {}
    local K = require("hhgym-base")
    for w in tostring(o.edge):gmatch("%b()") do
      local t = K.splittop(w:sub(2, -2), ",")
      half[#half + 1] = { num(t[1]), num(t[2]) }
    end
    -- Kante k als Kurve: Ecke, halbe Kante, Mitte, gedrehte halbe Kante, naechste Ecke
    local edges = {}
    for k = 1, p do
      local A, M, B = verts[k], mids[k], verts[k % p + 1]
      local d = H.dist(A, M)
      local u, v = H.ends(A, B)
      local mm = H.linemid(u, v)
      local th = Z.arg(apply(H.T(mm), v))
      local fromline = compose(H.Tinv(mm), H.rot(th))
      local inv = H.inverse(fromline)
      local a0 = 2 * H.atanh(apply(inv, A)[1])
      local pts = { A }
      for _, w in ipairs(half) do
        local x = H.tanh((a0 + w[1] * d) / 2)
        -- Verschiebung laengs der Kante, dann senkrecht nach aussen (rechts von A nach B)
        local g = compose(fromline, H.Tinv({ x, 0 }))
        pts[#pts + 1] = apply(g, { 0, -H.tanh(w[2] / 2) })
      end
      local turn = H.rotation(M, pi)
      local n = #pts
      pts[n + 1] = M
      for i = n, 2, -1 do pts[#pts + 1] = apply(turn, pts[i]) end
      pts[#pts + 1] = B
      local f, len
      if o.straight then
        len = #pts - 1
        f = function(t)
          local i = min(math.floor(t), len - 1)
          return H.fsegment(pts[i + 1], pts[i + 2])(t - i)
        end
      else f, len = H.fsmooth(pts, false) end
      edges[k] = { f = f, n = len, }
    end
    local fills = o.fills or {}
    local nf = #fills
    if nf > 0 and o.colorby == "neighbour" then H.neighbourcolors(list, seen, gens, nf) end
    local co = S.copts(o)
    local drawn = {}
    for idx, e in ipairs(list) do
      local g = e.g
      local coarse = idx > 1 and 1 or nil
      if nf > 0 then
        local ring = {}
        for k = 1, p do
          local ed = edges[k]
          local seg = out:sample(function(t) return apply(g, ed.f(t)) end, 0, ed.n,
            { n = ed.n, on = o.on, tol = 0.01, maxlen = 0.5 })
          for i = 1, #seg - 1 do ring[#ring + 1] = seg[i] end
        end
        local w = o.colorby == "neighbour" and e.color or e.level % nf + 1
        out:fillring(ring, fills[w], { on = o.on, back = co.back })
      end
      if o.motif then
        out.coarse = coarse and true
        for k = 1, o.once and 1 or p do S.motif(o.motif, compose(g, H.rot(2 * pi * (k - 1) / p))) end
        out.coarse = nil
      end
      if o.polygons then
        for k = 1, p do
          local nb = H.key(apply(compose(g, gens[k]), { 0, 0 }))
          if not drawn[nb] then
            local cc = S.copts(o)
            cc.weight, cc.tol, cc.maxlen, cc.n = 0.05, 0.01, 0.5, edges[k].n
            out:curve(function(t) return apply(g, edges[k].f(t)) end, 0, edges[k].n, cc)
          end
        end
        drawn[e.key] = true
      end
    end
  end
end
