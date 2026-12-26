-- hhgym-descriptive-dimension.lua -- Bibliothek dimension von hhgym-descriptive
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Bemassung nach DIN 406 (Masslinien, Masshilfslinien, Durchmesser, Radius,
-- Winkel), Mittellinien, Schnittverlauf A-A.
return function(DG)
local I = DG.internal
local Vec = require("hhgym-base-vec")
local num, bool, trim, fmt, warn, namelist, numlist, stripbraces =
  I.num, I.bool, I.trim, I.fmt, I.warn, I.namelist, I.numlist, I.stripbraces
local vadd, vsub, vmul, vdot, vcross, vnorm, vunit, vlerp =
  Vec.add, Vec.sub, Vec.scale, Vec.dot, Vec.cross, Vec.norm, Vec.unit0, Vec.lerp
local sqrt, abs, floor, pi, min, max, cos, sin = math.sqrt, math.abs, math.floor, math.pi, math.min, math.max, math.cos, math.sin
local atan2 = I.atan2

local function multi(sc)
  local p = trim(sc.o.projection or "isometric")
  return p == "multiview" or p == "monge"
end
local function vopts(sc, oo, default)
  if multi(sc) then return {views = oo.view or oo.views or default or "front", solution = oo.solution} end
  return {solution = oo.solution}
end
-- Masszahl: Laenge mal dimension factor (10: cm -> mm)
local function text(sc, oo, value, prefix, suffix)
  if oo.text and oo.text ~= true then return stripbraces(oo.text) end
  return (prefix or "") .. "\\dgDimText{" .. fmt(value * (suffix and 1 or num(sc.o["dimension factor"], 10))) .. "}" .. (suffix or "")
end
-- Bildmasse: Papierlaengen durch den Massstab teilen
local function paper(sc, x) return x / num(sc.o.scale, 1) end
-- lesbar von unten oder rechts
local function readable(a)
  a = a % 360
  if a > 90 + 1e-6 and a <= 270 + 1e-6 then a = a - 180 end
  return a
end
local function style(oo, s, xs) return s .. xs .. (oo.style and (", " .. stripbraces(oo.style)) or "") end

-- Zahl auf der Masslinie p-q, mit ihr gedreht (a Grad); pos=0.3 below, dist=2mm
local function numbertext(sc, out, oo, xs, p, q, a, txt)
  local m = I.placed(oo, txt, "text")
  local t, d = m and m.at or 0.5, m and m.dist
  local down = m and m.side and m.side:find("below") and true or false
  if d and d < 0 then down, d = not down, -d end
  local w, s = a * pi / 180, d and paper(sc, d) * (down and -1 or 1) or 0
  out:add("\\node[" .. style(oo, "dg dimension text, anchor=" .. (down and "north" or "south") .. (d and ", inner sep=0pt" or "") .. ", rotate=" .. fmt(a), xs)
    .. "] at " .. out:pt(p[1] + t * (q[1] - p[1]) - s * math.sin(w), p[2] + t * (q[2] - p[2]) + s * math.cos(w)) .. " {" .. txt .. "};")
end
-- Masslinie zwischen den Bildpunkten p, q (Enden der Masslinie) mit Text
local function dimline(sc, out, oo, xs, p, q, txt)
  local dx, dy = q[1] - p[1], q[2] - p[2]
  local l = sqrt(dx * dx + dy * dy)
  if l < 1e-9 then return end
  local ux, uy = dx / l, dy / l
  local a = readable(atan2(dy, dx) * 180 / pi)
  local small = l < paper(sc, num(oo["small limit"], 0.75))
  if small then
    local e = paper(sc, 0.45)
    out:add("\\draw[" .. style(oo, "dg dimension, -{\\dgDimArrow}", xs) .. "] " .. out:pt(p[1] - e * ux, p[2] - e * uy) .. "--" .. out:pt(p[1], p[2]) .. ";")
    out:add("\\draw[" .. style(oo, "dg dimension, -{\\dgDimArrow}", xs) .. "] " .. out:pt(q[1] + e * ux, q[2] + e * uy) .. "--" .. out:pt(q[1], q[2]) .. ";")
    out:add("\\draw[" .. style(oo, "dg dimension", xs) .. "] " .. out:pt(p[1], p[2]) .. "--" .. out:pt(q[1], q[2]) .. ";")
  else
    out:add("\\draw[" .. style(oo, "dg dimension, {\\dgDimArrow}-{\\dgDimArrow}", xs) .. "] " .. out:pt(p[1], p[2]) .. "--" .. out:pt(q[1], q[2]) .. ";")
  end
  numbertext(sc, out, oo, xs, p, q, a, txt)
end
local function helpline(sc, out, oo, xs, from, to)
  local dx, dy = to[1] - from[1], to[2] - from[2]
  local l = sqrt(dx * dx + dy * dy)
  if l < 1e-6 then return end
  local g, e = paper(sc, num(oo["extension gap"], 0.05)), paper(sc, 0.18)
  out:add("\\draw[" .. style(oo, "dg extension line", xs) .. "] " .. out:pt(from[1] + g * dx / l, from[2] + g * dy / l) .. "--" .. out:pt(to[1] + e * dx / l, to[2] + e * dy / l) .. ";")
end

-- \dgDimension[view=, direction=aligned|horizontal|vertical|x|y|z, offset=, text=]{A,B,...}
DG.kinds.dimension = function(sc, oo, a, st)
  local L = namelist(a[1])
  local P = {}
  for i, n in ipairs(L) do P[i] = sc:point(n) end
  local dir = trim(tostring(oo.direction or (multi(sc) and "aligned" or "aligned")))
  local base = bool(oo.baseline, false)   -- Bezugsbemassung statt Kette
  sc:addviewdraw(vopts(sc, oo), st, function(V, out, xs)
    local proj = V.proj
    local off = oo.offset and num(oo.offset, 0.8) or nil
    -- Mitte des Bildes, um nach aussen zu bemassen
    local cx, cy, n = 0, 0, 0
    for _, p in ipairs(sc:allpoints()) do local x, y = proj.map(p); cx, cy, n = cx + x, cy + y, n + 1 end
    cx, cy = cx / n, cy / n
    if multi(sc) or not proj.lin then
      -- eben im Riss
      local Q = {}
      for i, p in ipairs(P) do local x, y = proj.map(p); Q[i] = {x, y} end
      local ux, uy
      if dir == "horizontal" then ux, uy = 1, 0 elseif dir == "vertical" then ux, uy = 0, 1
      else
        ux, uy = Q[#Q][1] - Q[1][1], Q[#Q][2] - Q[1][2]
        local l = sqrt(ux * ux + uy * uy)
        if l < 1e-9 then warn("dimension: points coincide in this view"); return end
        ux, uy = ux / l, uy / l
      end
      local nx, ny = -uy, ux
      local mx, my = (Q[1][1] + Q[#Q][1]) / 2, (Q[1][2] + Q[#Q][2]) / 2
      local d = paper(sc, abs(off or 0.8))
      local s = (mx - cx) * nx + (my - cy) * ny
      if abs(s) < 1e-9 then s = (ny < 0 or (ny == 0 and nx < 0)) and 1 or -1 end
      if (off or 1) < 0 then s = -s end
      if s < 0 then nx, ny = -nx, -ny end
      -- aeusserste Lage der Punkte, davon d nach aussen
      local h = -math.huge
      for _, q in ipairs(Q) do h = max(h, q[1] * nx + q[2] * ny) end
      h = h + d
      local E = {}
      for i, q in ipairs(Q) do
        local t = h - (q[1] * nx + q[2] * ny)
        E[i] = {q[1] + t * nx, q[2] + t * ny}
      end
      table.sort(E, function(p, q) return p[1] * ux + p[2] * uy < q[1] * ux + q[2] * uy end)
      for i, q in ipairs(Q) do
        local t = h - (q[1] * nx + q[2] * ny)
        local top = {q[1] + t * nx, q[2] + t * ny}
        if base and #Q > 2 then top = {top[1] + paper(sc, 0.7) * max(0, #Q - 2) * nx, top[2] + paper(sc, 0.7) * max(0, #Q - 2) * ny} end
        helpline(sc, out, oo, xs, q, top)
      end
      for i = 1, #E - 1 do
        local p, q = E[i], E[i + 1]
        if base then
          local k = paper(sc, 0.7) * (i - 1)
          p = {E[1][1] + k * nx, E[1][2] + k * ny}
          q = {q[1] + k * nx, q[2] + k * ny}
        end
        dimline(sc, out, oo, xs, p, q, text(sc, oo, sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)))
      end
    else
      -- raeumlich in Axonometrie/Schraegbild: Hilfslinien parallel zu einer Achse
      for i = 1, #P - 1 do
        local A, B = P[i], P[i + 1]
        local ax = ({x = 1, y = 2, z = 3})[dir]
        local d = vsub(B, A)
        local e = ax and ({{1, 0, 0}, {0, 1, 0}, {0, 0, 1}})[ax] or vunit(d)
        local val = abs(vdot(d, e))
        local w
        if oo.along then
          w = ({x = {1, 0, 0}, y = {0, 1, 0}, z = {0, 0, 1}})[trim(oo.along)] or vunit(sc:point(oo.along))
        else
          -- Achse senkrecht zur Strecke, deren Bild am staerksten nach aussen zeigt
          local mx, my = proj.map(vlerp(A, B, 0.5))
          local best = -1
          for _, c in ipairs({{1, 0, 0}, {0, 1, 0}, {0, 0, 1}, {-1, 0, 0}, {0, -1, 0}, {0, 0, -1}}) do
            if abs(vdot(c, e)) < 0.1 then
              local x, y = proj.lin(c)
              local ex, ey = proj.lin(e)
              local l = sqrt(x * x + y * y)
              local s = l > 0.2 and abs(x * ey - y * ex) / l * ((mx - cx) * x + (my - cy) * y) / l or -1
              if s > best then best, w = s, c end
            end
          end
          w = w or {0, 0, -1}
        end
        local x, y = proj.lin(w)
        local k = paper(sc, off or 0.8) / max(sqrt(x * x + y * y), 0.3)
        local top = max(vdot(A, w), vdot(B, w)) + k
        local A1, B1 = vadd(A, vmul(top - vdot(A, w), w)), vadd(B, vmul(top - vdot(B, w), w))
        if ax then B1 = vadd(A1, vmul(vdot(d, e), e)) end
        local function im(p) local u, v = proj.map(p); return {u, v} end
        helpline(sc, out, oo, xs, im(A), im(A1))
        helpline(sc, out, oo, xs, im(B), im(B1))
        dimline(sc, out, oo, xs, im(A1), im(B1), text(sc, oo, val))
      end
    end
  end)
end

-- runder Koerper oder Bohrung: Mitte, Radius, Achse, Enden
local function roundof(sc, name)
  local S = sc.solidname[trim(name)]
  if S and not S.round and not S.axispts and S.attr then
    for _, at in ipairs(S.attr) do if at.root.round then S = at.root; break end end
  end
  if S and S.round then
    local R = S.round
    local c, r = R.pts[1], vnorm(vsub(R.pts[2], R.pts[1]))
    if R.type == "sphere" then return {c = c, r = r, sphere = true, a = c, b = c} end
    local b = S.axisends and S.axisends[2] or R.pts[4]
    local a = S.axisends and S.axisends[1] or c
    return {c = c, r = r, r2 = r * R.k, a = a, b = b, d = vunit(vsub(R.pts[4], c))}
  elseif S and S.axispts then
    local A, B = S.tf(S.axispts[1]), S.tf(S.axispts[2])
    return {c = A, r = vnorm(vsub(S.tf(S.axispts[3]), A)), a = A, b = B, d = vunit(vsub(B, A))}
  end
end
-- \dgDiameter[view=, angle=, r=, text=, inside]{Koerper oder Mitte}
local function circledim(sc, oo, a, st, diameter)
  local R = roundof(sc, a[1])
  local c = R and R.a or sc:point(a[1])
  local r = oo.r and num(oo.r, 1) or (R and R.r) or 1
  sc:addviewdraw(vopts(sc, oo, "top"), st, function(V, out, xs)
    local proj = V.proj
    local x, y = proj.map(c)
    local side = false
    if R and not R.sphere and proj.lin then
      local ex, ey = proj.lin(R.d)
      side = ex * ex + ey * ey > 1e-6 and multi(sc)
    end
    local txt = text(sc, oo, diameter and 2 * r or r, diameter and "\\dgDiameterSign" or "\\dgRadiusSign")
    if side then
      -- Seitenansicht: Durchmesser quer zur Achse
      local ex, ey = proj.lin(R.d)
      local l = sqrt(ex * ex + ey * ey)
      local ux, uy = -ey / l, ex / l
      local ax, ay = proj.map(R.a)
      local bx, by = proj.map(R.b)
      local e = bool(oo.top, false) and {bx, by} or {ax, ay}
      local f = bool(oo.top, false) and 1 or -1
      local d = paper(sc, num(oo.offset, 0.8))
      local p, q = {e[1] - r * ux, e[2] - r * uy}, {e[1] + r * ux, e[2] + r * uy}
      local p1, q1 = {p[1] + f * d * ex / l, p[2] + f * d * ey / l}, {q[1] + f * d * ex / l, q[2] + f * d * ey / l}
      helpline(sc, out, oo, xs, p, p1); helpline(sc, out, oo, xs, q, q1)
      if p1[1] > q1[1] + 1e-9 or (abs(p1[1] - q1[1]) < 1e-9 and p1[2] > q1[2]) then p1, q1 = q1, p1 end
      dimline(sc, out, oo, xs, p1, q1, txt)
      return
    end
    local w = num(oo.angle, 45) * pi / 180
    local ux, uy = cos(w), sin(w)
    local q = {x + r * ux, y + r * uy}
    local p = diameter and {x - r * ux, y - r * uy} or {x, y}
    if bool(oo.inside, r * num(sc.o.scale, 1) * (diameter and 2 or 1) > 1.2) then
      if diameter then dimline(sc, out, oo, xs, p, q, txt)
      else
        local ang = readable(w * 180 / pi)
        out:add("\\draw[" .. style(oo, "dg dimension, -{\\dgDimArrow}", xs) .. "] " .. out:pt(p[1], p[2]) .. "--" .. out:pt(q[1], q[2]) .. ";")
        numbertext(sc, out, oo, xs, p, q, ang, txt)
      end
    else
      -- Hinweislinie von aussen
      local e = paper(sc, num(oo.offset, 0.55))
      local o1 = {q[1] + e * ux, q[2] + e * uy}
      local s = ux >= -1e-9 and 1 or -1
      out:add("\\draw[" .. style(oo, "dg dimension, {\\dgDimArrow}-", xs) .. "] " .. out:pt(q[1], q[2]) .. "--" .. out:pt(o1[1], o1[2]) .. "--++(" .. fmt(s * paper(sc, 0.15)) .. ",0) node[dg dimension text, " .. I.labelopt(oo, s > 0 and "west" or "east", "text") .. "] {" .. txt .. "};")
      out:pt(o1[1] + s * paper(sc, 0.9), o1[2])
    end
  end)
end
DG.kinds.diameter = function(sc, oo, a, st) circledim(sc, oo, a, st, true) end
DG.kinds.radius = function(sc, oo, a, st) circledim(sc, oo, a, st, false) end

-- \dgAngle[view=, r=, text=, 3d]{A,S,B}: Winkel im Riss (Bildwinkel) oder true
DG.kinds.angledim = function(sc, oo, a, st)
  local L = namelist(a[1])
  local A, S, B = sc:point(L[1]), sc:point(L[2]), sc:point(L[3])
  local u, v = vunit(vsub(A, S)), vunit(vsub(B, S))
  local wtrue = math.acos(max(-1, min(1, vdot(u, v))))
  local r = num(oo.r or oo.radius, 0.7)
  sc:addviewdraw(vopts(sc, oo), st, function(V, out, xs)
    local proj = V.proj
    -- Bogen im Raum zwischen den Schenkeln
    local w = vunit(vsub(v, vmul(vdot(u, v), u)))
    local C = {}
    local n = 24
    for i = 0, n do
      local t = wtrue * i / n
      local x, y = proj.map(vadd(S, vadd(vmul(r * cos(t), u), vmul(r * sin(t), w))))
      C[#C + 1] = {x, y}
    end
    out:add("\\draw[" .. style(oo, "dg dimension, {\\dgDimArrow}-{\\dgDimArrow}", xs) .. "] " .. out:path(C) .. ";")
    local sx, sy = proj.map(S)
    local m = C[n / 2 + 1]
    out:add("\\node[" .. style(oo, "dg dimension text, " .. I.labelopt(oo, I.anchor_for(m[1] - sx, m[2] - sy), "text"), xs) .. "] at " .. out:pt(m[1], m[2]) .. " {" .. text(sc, oo, wtrue * 180 / pi, "", "\\textdegree") .. "};")
  end)
end

----------------------------------------------------------------------------
-- Mittellinien
----------------------------------------------------------------------------
-- \dgCenterLine[views=, extend=0.3]{A,B}
DG.kinds.centerline = function(sc, oo, a, st)
  local L = namelist(a[1])
  local A, B = sc:point(L[1]), sc:point(L[2])
  local d = vunit(vsub(B, A))
  local e = num(oo.extend, 0.3)
  sc:addline(vsub(A, vmul(e, d)), vadd(B, vmul(e, d)), {views = oo.view or oo.views, solution = oo.solution, occlude = "false", style = oo.style}, st, "dg center line")
end
-- \dgCenterLines[views=, extend=0.3]{Koerper,... | all}: Achse und Achsenkreuz
local function centerlines(sc, V, out, xs, R, ext, sty)
  local proj = V.proj
  if not proj.lin then
    local ax, ay = proj.map(vsub(R.a, vmul(ext, R.d or {0, 0, 1})))
    local bx, by = proj.map(vadd(R.b, vmul(ext, R.d or {0, 0, 1})))
    out:add("\\draw[dg center line" .. xs .. sty .. "] " .. out:pt(ax, ay) .. "--" .. out:pt(bx, by) .. ";")
    return
  end
  local function seg(p, q) out:add("\\draw[dg center line" .. xs .. sty .. "] " .. out:pt(p[1], p[2]) .. "--" .. out:pt(q[1], q[2]) .. ";") end
  local ax, ay = proj.map(R.a)
  local bx, by = proj.map(R.b)
  local l = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
  local flat = multi(sc) or proj.nn == nil or sc.o.projection == "front" or sc.o.projection == "top"
  if l > 1e-6 then
    local ux, uy = (bx - ax) / l, (by - ay) / l
    seg({ax - ext * ux, ay - ext * uy}, {bx + ext * ux, by + ext * uy})
  end
  if l <= 1e-6 or R.sphere then
    local h = max(R.r, R.r2 or 0) + ext
    seg({ax - h, ay}, {ax + h, ay})
    seg({ax, ay - h}, {ax, ay + h})
  elseif not flat then
    -- Axonometrie: Achsenkreuz auf der sichtbaren Deckflaeche
    local top = vdot(R.d, proj.n) > 0 and R.b or R.a
    local u = Vec.perp(R.d)
    if abs(R.d[3]) < 0.999 then u = vunit(vcross({0, 0, 1}, R.d)) else u = {1, 0, 0} end
    local v = vcross(R.d, u)
    local h = R.r + ext
    for _, w in ipairs({u, v}) do
      local x1, y1 = proj.map(vsub(top, vmul(h, w)))
      local x2, y2 = proj.map(vadd(top, vmul(h, w)))
      seg({x1, y1}, {x2, y2})
    end
  end
end
DG.kinds.centerlines = function(sc, oo, a, st)
  local names = namelist(a[1])
  local ext = num(oo.extend, 0.3)
  local sty = oo.style and (", " .. stripbraces(oo.style)) or ""
  local list = {}
  for _, nm in ipairs(names) do
    if nm == "all" then
      for _, S in ipairs(sc.solids) do if S.round or S.axispts then list[#list + 1] = S end end
      for _, T in ipairs(sc.drills or {}) do list[#list + 1] = T end
      for _, S in ipairs(sc.solids) do
        if S.attr then
          local seen = {}
          for _, at in ipairs(S.attr) do
            if at.root.round and not seen[at.root] and not at.root.axisends then seen[at.root] = true; list[#list + 1] = at.root end
          end
        end
      end
    else
      local S = sc.solidname[nm]
      if not S then warn("center lines: unknown solid '" .. nm .. "'") else
        if S.round or S.axispts then list[#list + 1] = S end
        for _, T in ipairs(sc.drills or {}) do if T.host == S.name and T ~= S then list[#list + 1] = T end end
        if S.attr then
          local seen = {}
          for _, at in ipairs(S.attr) do
            if at.root.round and not seen[at.root] and not at.root.axisends then seen[at.root] = true; list[#list + 1] = at.root end
          end
        end
      end
    end
  end
  local o2 = {views = oo.view or oo.views, solution = oo.solution}
  sc:addviewdraw(o2, st, function(V, out, xs)
    for _, S in ipairs(list) do
      local R = S.round and (function()
        local r = vnorm(vsub(S.round.pts[2], S.round.pts[1]))
        if S.round.type == "sphere" then return {a = S.round.pts[1], b = S.round.pts[1], r = r, sphere = true} end
        local A = S.axisends and S.axisends[1] or S.round.pts[1]
        local B = S.axisends and S.axisends[2] or S.round.pts[4]
        return {a = A, b = B, r = r, r2 = r * S.round.k, d = vunit(vsub(S.round.pts[4], S.round.pts[1]))}
      end)() or (function()
        local A, B = S.tf(S.axispts[1]), S.tf(S.axispts[2])
        return {a = A, b = B, r = vnorm(vsub(S.tf(S.axispts[3]), A)), d = vunit(vsub(B, A))}
      end)()
      centerlines(sc, V, out, xs, R, ext, sty)
    end
  end)
end

----------------------------------------------------------------------------
-- Schnittverlauf: \dgSectionLine[view=top, label=A, side=, title view=]{P,Q,...}
----------------------------------------------------------------------------
DG.kinds.sectionline = function(sc, oo, a, st)
  local L = namelist(a[1])
  local P = {}
  for i, n in ipairs(L) do P[i] = sc:point(n) end
  local lab = oo.label and stripbraces(oo.label) or "A"
  sc:addviewdraw(vopts(sc, oo, "top"), st, function(V, out, xs)
    local Q = {}
    for i, p in ipairs(P) do local x, y = V.proj.map(p); Q[i] = {x, y} end
    local thick = paper(sc, 0.35)
    out:add("\\draw[" .. style(oo, "dg cutting line", xs) .. "] " .. out:path(Q) .. ";")
    -- dicke Enden und Knicke
    for i, q in ipairs(Q) do
      for _, j in ipairs({i - 1, i + 1}) do
        if Q[j] then
          local dx, dy = Q[j][1] - q[1], Q[j][2] - q[2]
          local l = sqrt(dx * dx + dy * dy)
          local t = min(thick, l / 2)
          out:add("\\draw[" .. style(oo, "dg cutting end", xs) .. "] " .. out:pt(q[1], q[2]) .. "--" .. out:pt(q[1] + t * dx / l, q[2] + t * dy / l) .. ";")
        end
      end
    end
    -- Pfeile in Blickrichtung
    local dx, dy = Q[#Q][1] - Q[1][1], Q[#Q][2] - Q[1][2]
    local l = sqrt(dx * dx + dy * dy)
    local nx, ny = -dy / l, dx / l
    if ny < -1e-9 or (abs(ny) < 1e-9 and nx < 0) then nx, ny = -nx, -ny end
    if num(oo.side, 1) < 0 then nx, ny = -nx, -ny end
    local h = paper(sc, 0.5)
    for i, q in ipairs({Q[1], Q[#Q]}) do
      local s = i == 1 and 1 or -1
      local x, y = q[1] + s * paper(sc, 0.1) * dx / l, q[2] + s * paper(sc, 0.1) * dy / l
      out:add("\\draw[" .. style(oo, "dg dimension, -{\\dgDimArrow}", xs) .. "] " .. out:pt(x - h * nx, y - h * ny) .. "--" .. out:pt(x, y) .. ";")
      out:add("\\node[" .. style(oo, "dg section label, " .. I.labelopt(oo, I.anchor_for(-s * dx, -s * dy), lab), xs) .. "] at " .. out:pt(x - h * nx, y - h * ny) .. " {" .. lab .. "};")
    end
  end)
  local tv = oo["title view"]
  if tv == nil and multi(sc) then tv = "front" end
  if tv and tv ~= "none" and tv ~= "false" and tv ~= true then
    sc:addviewdraw({views = tv, solution = oo.solution}, st, function(V, out, xs)
      local x1, x2, y2 = math.huge, -math.huge, -math.huge
      for _, p in ipairs(sc:allpoints()) do
        local x, y = V.proj.map(p)
        x1, x2, y2 = min(x1, x), max(x2, x), max(y2, y)
      end
      out:add("\\node[dg section label, anchor=south" .. xs .. "] at " .. out:pt((x1 + x2) / 2, y2 + paper(sc, 0.25)) .. " {" .. lab .. "--" .. lab .. "};")
      out:pt((x1 + x2) / 2, y2 + paper(sc, 0.7))
    end)
  end
end
end
