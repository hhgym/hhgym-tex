-- hhgym-descriptive-perspective.lua -- Bibliothek perspective von
-- hhgym-descriptive: Verfahren der Zentralprojektion Schritt fuer Schritt
-- (Durchschnitt-, Architekten-, Messpunktverfahren), Spiegelungen.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(DG)
local I = DG.internal
local Vec = require("hhgym-base-vec")
local num, bool, trim, fmt, warn, namelist, stripbraces = I.num, I.bool, I.trim, I.fmt, I.warn, I.namelist, I.stripbraces
local vadd, vsub, vmul, vdot, vcross, vnorm, vunit, vlerp =
  Vec.add, Vec.sub, Vec.scale, Vec.dot, Vec.cross, Vec.norm, Vec.unit0, Vec.lerp
local sqrt, abs, floor, pi, min, max = math.sqrt, math.abs, math.floor, math.pi, math.min, math.max

----------------------------------------------------------------------------
-- Konstruktion: \dgPerspective[method=architect|intersection|measuring,
--   points=, gap=]{Koerper}
----------------------------------------------------------------------------
-- Schritte (ab dem laufenden Schritt k): k Grundriss, Bildtafel, Auge;
-- k+1 Fluchtpunkte (Durchschnittverfahren: Seitenriss); k+2 Spurpunkte und
-- wahre Hoehen (Messpunkte); k+3 Linien zu den Fluchtpunkten; k+4 Sehstrahlen
DG.kinds.perspconstruction = function(sc, oo, a, st)
  local S = sc.solidname[trim(a[1])]
  if not S then warn("unknown solid '" .. a[1] .. "'"); return end
  if sc.o.fill == nil and not sc.o.shadows then sc.o.fill = "false" end
  local method = trim(tostring(oo.method or "architect"))
  sc.maxstep = max(sc.maxstep, st > 0 and st + 4 or 0)
  local function sh(k) return sc.shown(oo, st > 0 and st + k or 0) end
  local function xs(k) return sc.extrastyle(oo, st > 0 and st + k or 0) end
  sc:addviewdraw({solution = oo.solution}, st, function(V, out, _, pre)
    local P = V.proj
    if P.kind ~= "central" or abs(P.w[3]) > 1e-9 then
      warn("construction needs projection=perspective with a vertical picture plane"); return
    end
    local lab = DG.lang == "en" and {pp = "picture plane", S = "O", F = "V", h = "h", g = "g", M = "M"}
      or {pp = "Bildtafel", S = "O", F = "F", h = "h", g = "g", M = "M"}
    local E, d = P.E, P.d
    local function pl(p) local q = vsub(p, E); return vdot(q, P.r), vdot(q, P.w) end  -- Grundriss: quer, tief
    -- Grundflaeche und Hoehen
    local z0, z1 = math.huge, -math.huge
    for _, p in ipairs(S.V) do z0, z1 = min(z0, p[3]), max(z1, p[3]) end
    local ground = z0
    local yg = ground - E[3]                -- Grundlinie im Bild (Bildtafel, wahre Groesse)
    -- Bildbereich
    local top, bot, left, right = 0, yg, 0, 0
    for _, p in ipairs(S.V) do local x, y = P.map(p); top, bot, left, right = max(top, y), min(bot, y), min(left, x), max(right, x) end
    local gap = num(oo.gap, 1)
    local Y0 = oo["plan at"] and num(oo["plan at"], 0) or top + gap + d
    local X0 = right + gap + d
    local function Pl(p) local x, w = pl(p); return {x, Y0 + w - d} end
    local eye = {0, Y0 - d}
    local L = {}
    local function draw(k, s, ...)
      if not sh(k) then return end
      pre[#pre + 1] = "\\draw[" .. s .. xs(k) .. "] " .. out:path({...}) .. ";"
    end
    local function dot(k, p, txt, anchor)
      if not sh(k) then return end
      out:add("\\fill[dg vanishing point" .. xs(k) .. "] " .. out:pt(p[1], p[2]) .. " circle[radius=1.2pt];")
      if txt then out:add("\\node[dg label, " .. I.labelopt(oo, anchor or "south", txt) .. xs(k) .. "] at " .. out:pt(p[1], p[2]) .. " {$" .. txt .. "$};") end
    end
    -- Grundriss: Kanten der Grundflaeche und Umriss
    local seen, dirs, corners = {}, {}, {}
    for _, e in ipairs(sc.edges) do
      if e.solid == S and not e.smooth then
        local A, B = Pl(e.a), Pl(e.b)
        if (A[1] - B[1]) ^ 2 + (A[2] - B[2]) ^ 2 > 1e-12 then
          local k1, k2 = fmt(A[1]) .. ";" .. fmt(A[2]), fmt(B[1]) .. ";" .. fmt(B[2])
          local key = k1 < k2 and k1 .. k2 or k2 .. k1
          if not seen[key] then seen[key] = true; draw(0, "dg plan", A, B) end
          if abs(e.a[3] - z0) < 1e-9 and abs(e.b[3] - z0) < 1e-9 then
            local D = vunit(vsub(e.b, e.a))
            if vdot(D, P.w) < 0 then D = vmul(-1, D) end
            if vdot(D, P.w) > 0.02 then
              local f
              for _, Q in ipairs(dirs) do if vdot(Q.D, D) > 1 - 1e-6 then f = Q end end
              if not f then f = {D = D, edges = {}}; dirs[#dirs + 1] = f end
              f.edges[#f.edges + 1] = e
            end
          end
        end
      end
    end
    -- Ecken der Grundflaeche, deren Sehstrahlen gezeichnet werden
    local pts = {}
    if oo.points then for _, n in ipairs(namelist(oo.points)) do pts[#pts + 1] = sc:point(n) end
    else
      for _, p in ipairs(S.V) do if abs(p[3] - z0) < 1e-9 then pts[#pts + 1] = p end end
    end
    local bl, br = left, right
    for _, p in ipairs(S.V) do local x = pl(p); bl, br = min(bl, x), max(br, x) end
    -- Fluchtpunkte im Grundriss und im Bild
    for _, Q in ipairs(dirs) do
      local x = P.vp(Q.D)
      Q.x = x
      if x and method ~= "intersection" then bl, br = min(bl, x), max(br, x) end
    end
    if method == "intersection" then br = max(br, right) end
    local m = 0.9
    draw(0, "dg picture plane", {bl - m, Y0}, {br + m, Y0})
    if sh(0) then
      pre[#pre + 1] = "\\node[dg label, " .. I.labelopt(oo, "north east", lab.pp) .. xs(0) .. "] at " .. out:pt(br + m, Y0) .. " {" .. lab.pp .. "};"
    end
    dot(0, eye, lab.S .. "'", "north")
    draw(0, "dg horizon", {bl - m, 0}, {br + m, 0})
    draw(0, "dg horizon", {bl - m, yg}, {br + m, yg})
    if sh(0) then
      out:add("\\node[dg label, " .. I.labelopt(oo, "south west", lab.h, "h") .. "] at " .. out:pt(bl - m, 0) .. " {$" .. lab.h .. "$};")
      out:add("\\node[dg label, " .. I.labelopt(oo, "north west", lab.g, "g") .. "] at " .. out:pt(bl - m, yg) .. " {$" .. lab.g .. "$};")
    end
    -- naechste Ecke
    local near, nd = nil, math.huge
    for _, p in ipairs(pts) do local _, w = pl(p); if w < nd then near, nd = p, w end end
    if method == "intersection" then
      -- Seitenriss rechts: waagrecht die Tiefe, senkrecht die Hoehe
      local function Sd(p) local _, w = pl(p); return {X0 + w - d, p[3] - E[3]} end
      local eye2 = {X0 - d, 0}
      local s2 = {}
      for _, e in ipairs(sc.edges) do
        if e.solid == S and not e.smooth then
          local A, B = Sd(e.a), Sd(e.b)
          if (A[1] - B[1]) ^ 2 + (A[2] - B[2]) ^ 2 > 1e-12 then
            local k1, k2 = fmt(A[1]) .. ";" .. fmt(A[2]), fmt(B[1]) .. ";" .. fmt(B[2])
            local key = k1 < k2 and k1 .. k2 or k2 .. k1
            if not s2[key] then s2[key] = true; draw(1, "dg plan", A, B) end
          end
        end
      end
      draw(1, "dg picture plane", {X0, min(yg, 0) - m}, {X0, max(top, z1 - E[3]) + m})
      dot(1, eye2, lab.S .. "''", "north")
      local all = {}
      for _, p in ipairs(S.V) do
        local use = not oo.points
        for _, q in ipairs(pts) do if vnorm(vsub(p, q)) < 1e-9 then use = true end end
        if use then all[#all + 1] = p end
      end
      for _, p in ipairs(all) do
        local x, y = P.map(p)
        local q, r = Pl(p), Sd(p)
        draw(2, "dg sight ray", eye, q)
        draw(3, "dg sight ray", eye2, r)
        draw(4, "dg projector", {x, Y0}, {x, y})
        draw(4, "dg projector", {X0, y}, {x, y})
      end
      return
    end
    for i, Q in ipairs(dirs) do
      if Q.x then
        local n = #dirs > 1 and "_{" .. i .. "}" or ""
        draw(1, "dg vanishing line", eye, {Q.x, Y0})
        draw(1, "dg projector", {Q.x, Y0}, {Q.x, 0})
        dot(1, {Q.x, Y0}, lab.F .. n .. "'", "south")
        dot(1, {Q.x, 0}, lab.F .. n, "south")
        Q.n = n
      end
    end
    -- Kante der Richtung Q durch die naechste Ecke bis zur Bildtafel
    local h = z1 - z0
    for _, Q in ipairs(dirs) do
      local e0
      for _, e in ipairs(Q.edges) do
        if vnorm(vsub(e.a, near)) < 1e-9 or vnorm(vsub(e.b, near)) < 1e-9 then e0 = e end
      end
      if e0 and Q.x then
        local x, w = pl(near)
        local dx, dw = vdot(Q.D, P.r), vdot(Q.D, P.w)
        local t = (d - w) / dw
        local tx = x + t * dx           -- Spurpunkt
        local far = vnorm(vsub(e0.a, near)) < 1e-9 and e0.b or e0.a
        draw(2, "dg vanishing line", Pl(near), {tx, Y0})
        draw(2, "dg projector", {tx, Y0}, {tx, yg})
        dot(2, {tx, yg}, "T" .. (Q.n or ""), "north")
        if method == "measuring" then
          -- Messpunkt: |F M| = |F O| auf der Bildtafel, dann auf den Horizont
          local s = sqrt(Q.x ^ 2 + d ^ 2)
          local mx = Q.x > 0 and Q.x - s or Q.x + s
          if sh(1) then
            local a0 = I.atan2(-d, -Q.x) * 180 / pi
            local a1 = Q.x > 0 and -180 or 0
            pre[#pre + 1] = "\\draw[dg construction" .. xs(1) .. "] " .. out:pt(0, Y0 - d) .. " arc[start angle=" .. fmt(a0) .. ", end angle=" .. fmt(a1) .. ", radius=" .. fmt(s) .. "];"
            out:pt(mx, Y0)
          end
          draw(1, "dg projector", {mx, Y0}, {mx, 0})
          dot(1, {mx, 0}, lab.M .. (Q.n or ""), "north")
          draw(3, "dg vanishing line", {tx, yg}, {Q.x, 0})
          -- wahre Strecken auf der Grundlinie abtragen
          local sg = Q.x > 0 and 1 or -1
          for _, p in ipairs({near, far}) do
            local px, pw = pl(p)
            local dist = (pw - d) / dw
            local gx = tx + sg * dist
            if abs(dist) > 1e-9 then
              draw(2, "dg construction", {tx, yg}, {gx, yg})
              if sh(2) then out:add("\\draw[dg tick" .. xs(2) .. "] " .. out:pt(gx, yg - 0.08) .. "--" .. out:pt(gx, yg + 0.08) .. ";") end
              draw(3, "dg measuring line", {gx, yg}, {mx, 0})
            end
            local ix, iy = P.map(p)
            dot(4, {ix, iy})
          end
        else
          draw(2, "dg true height", {tx, yg}, {tx, yg + h})
          draw(3, "dg vanishing line", {tx, yg}, {Q.x, 0})
          draw(3, "dg vanishing line", {tx, yg + h}, {Q.x, 0})
        end
      end
    end
    if method ~= "measuring" then
      for _, p in ipairs(pts) do
        local x, y = P.map(p)
        draw(4, "dg sight ray", eye, Pl(p))
        draw(4, "dg projector", {x, Y0}, {x, y})
      end
    end
  end)
end

----------------------------------------------------------------------------
-- Spiegelung: \dgMirror[of=, points=, fill=, edges]{z=0 | A,B,C,..}
----------------------------------------------------------------------------
DG.kinds.mirror = function(sc, oo, a, st)
  local spec = trim(stripbraces(a[1]))
  local n, c, poly
  local k, v = spec:match("^([xyz])%s*=%s*(.+)$")
  if k then
    n = ({x = {1, 0, 0}, y = {0, 1, 0}, z = {0, 0, 1}})[k]
    c = num(v, 0)
  else
    poly = {}
    for i, g in ipairs(namelist(spec)) do poly[i] = sc:point(g) end
    n = vunit(Vec.newell(poly))
    c = vdot(n, poly[1])
  end
  if oo.window then
    poly = {}
    for i, g in ipairs(namelist(oo.window)) do poly[i] = sc:point(g) end
  end
  sc.mirrors = sc.mirrors or {}
  local M = {n = n, c = c, poly = poly, o = oo, show = sc.shown(oo, st), xs = sc.extrastyle(oo, st), of = oo.of and namelist(oo.of) or nil}
  sc.mirrors[#sc.mirrors + 1] = M
  local function mir(p) return vadd(p, vmul(2 * (c - vdot(n, p)), n)) end
  M.map = mir
  if poly and bool(oo.edges, true) then
    sc:addpath(poly, {solution = oo.solution, style = oo.style}, st, "dg mirror edge", true)
  end
  for _, q in ipairs(oo.points and namelist(oo.points) or {}) do
    local p = sc:point(q)
    local r = mir(p)
    sc:adddot(q .. "m", r, {solution = oo.solution, text = I.viewlabel(q, nil):gsub("%$$", function() return "^{*}$" end)}, st)
    local f = vlerp(p, r, 0.5)
    sc:addline(p, r, {solution = oo.solution, occlude = "false"}, st, "dg construction")
    sc:adddot(q .. "f", f, {solution = oo.solution, label = "false", style = "dg cover point"}, st)
  end
end
table.insert(DG.backhooks, function(sc, view, out)
  for _, M in ipairs(sc.mirrors or {}) do
    if M.show and DG.inview(M.o, view) then
      local proj = view.proj
      local s2 = setmetatable({}, {__index = sc})
      s2.solids, s2.lines, s2.dots, s2.shadows = {}, {}, {}, false
      s2.innercaps, s2.shadowlines = {}, {}
      local o = {}
      for k, v in pairs(sc.o) do o[k] = v end
      if not bool(M.o.hidden, false) then o.hidden = "none" end
      s2.o = o
      -- Seite des Betrachters: nur was davor liegt, spiegelt sich
      local side = proj.kind == "central" and vdot(M.n, proj.E) - M.c or vdot(M.n, proj.n)
      local function wanted(nm)
        if not M.of then return true end
        for _, x in ipairs(M.of) do if x == nm then return true end end
        return false
      end
      for _, S in ipairs(sc.solids) do
        local cs = 0
        for _, p in ipairs(S.V) do cs = cs + vdot(M.n, p) - M.c end
        if S.show and wanted(S.name) and cs * side > 0 then
          local T = {}
          for k, v in pairs(S) do T[k] = v end
          T.V, T.F, T.vnames, T.fidx = {}, {}, {}, nil
          for i, p in ipairs(S.V) do T.V[i] = M.map(p) end
          for i, f in ipairs(S.F) do
            local g = {}
            for j = #f, 1, -1 do g[#g + 1] = f[j] end
            T.F[i] = g
          end
          if S.round then
            T.round = {type = S.round.type, k = S.round.k, pts = {}}
            for i, p in ipairs(S.round.pts) do T.round.pts[i] = M.map(p) end
          end
          s2.solids[#s2.solids + 1] = T
        end
      end
      if not M.of then
        for _, l in ipairs(sc.lines) do
          if l.show and not l.style:find("dg mirror edge") and not l.style:find("dg construction") then
            local t = {}
            for k, v in pairs(l) do t[k] = v end
            t.a, t.b, t.nolabel = M.map(l.a), M.map(l.b), true
            s2.lines[#s2.lines + 1] = t
          end
        end
      end
      if #s2.solids + #s2.lines > 0 then
        s2:collect()
        local v2 = {}
        for k, v in pairs(view) do v2[k] = v end
        out:add("\\begin{scope}")
        if M.poly then
          local W = {}
          for i, p in ipairs(M.poly) do local x, y = proj.map(p); W[i] = {x, y} end
          out:add("\\fill[dg mirror" .. M.xs .. "] " .. out:path(W) .. "--cycle;")
          out:add("\\clip " .. out:path(W) .. "--cycle;")
        end
        out:add("\\begin{scope}[transparency group, dg reflection" .. (M.o["reflection style"] and (", " .. stripbraces(M.o["reflection style"])) or "") .. "]")
        -- Ausdehnung nur ohne Fenster uebernehmen
        local sub = I.newout()
        s2:render_view(v2, sub, {fill = bool(sc.o.fill, proj.kind == "central" or view.name == nil), facecolor = sc.o["face color"] or "white"})
        for _, l in ipairs(sub.lines) do out:add(l) end
        if not M.poly then
          for i = 1, 2 do out.bb[i] = min(out.bb[i], sub.bb[i]); out.bb[i + 2] = max(out.bb[i + 2], sub.bb[i + 2]) end
        end
        out:add("\\end{scope}\\end{scope}")
      end
    end
  end
end)
end
