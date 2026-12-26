-- hhgym-solids-measure.lua -- Masse in der Szene (Bibliothek measure)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Laengen, Winkel, Flaechenwinkel, Hoehen, Diagonalen; Zahlen setzt \pgfmathprintnumber.
return function(S)
  local v = S.vec
  local num, numlist, bool, strip = S.num, S.numlist, S.bool, S.stripbraces
  local trim = require("hhgym-base").trim
  local Pl = require("hhgym-base-place")
  local add, sub, mul, dot, cross, norm, unit = v.add, v.sub, v.mul, v.dot, v.cross, v.norm, v.unit
  local deg = 180 / math.pi

  -- Text: label=... wie angegeben; symbol=a -> a = 3; ask: ? statt des Werts (ausser mit Loesungen)
  local function text(op, x, unitstr)
    if op.label and op.label ~= true then
      local l = strip(op.label)
      if l == "none" then return nil end
      return l
    end
    local val = string.format("\\pgfmathprintnumber[fixed,precision=%d]{%.8f}", math.floor(num(op.digits, 2)), x) .. unitstr
    if op.unit and op.unit ~= true then val = val .. "\\,\\mathrm{" .. strip(op.unit) .. "}" end
    if bool(op.ask, false) and not S.solutions then val = op.symbol and nil or "\\,?" end
    if op.symbol then return "$" .. strip(op.symbol) .. (val and (" = " .. val) or "") .. "$" end
    return "$" .. val .. "$"
  end
  local function save(op, x) if op.name then local n = trim(op.name); S.values[n] = S.values[n] or {}; S.values[n].value = x end end
  local function tikzopts(op, base)
    local t = { base }
    if op.color then t[#t + 1] = strip(op.color) end
    if op.tikz then t[#t + 1] = strip(op.tikz) end
    return table.concat(t, ",")
  end
  local function nodeopts(op, base)
    local t = { base }
    if op.color then t[#t + 1] = "text=" .. strip(op.color) end
    if op["label style"] then t[#t + 1] = strip(op["label style"]) end
    return table.concat(t, ",")
  end

  local LABEL
  -- Masslinie, im Bild um offset (cm) von der Strecke weg versetzt
  -- Zahlen bleiben auch ueber Kanten lesbar
  LABEL = "inner sep=1pt, fill=white, fill opacity=0.75, text opacity=1"
  S.emitters.dimension = function(it, D)
    local op = it.op
    local x1, y1 = D.p2(it.A); local x2, y2 = D.p2(it.B)
    local dx, dy = x2 - x1, y2 - y1
    local l = math.sqrt(dx * dx + dy * dy)
    if l < 1e-9 then return end
    local nx, ny = -dy / l, dx / l
    -- vom Koerper weg
    local cx, cy = 0, 0
    local n = 0
    for _, q in ipairs(D.items) do if q.kind == "solid" and not q.sol.hiddenall then
      local a, b = D.p2(v.centroid(q.sol.P.vertices)); cx = cx + a; cy = cy + b; n = n + 1
    end end
    if n > 0 then
      cx, cy = cx / n, cy / n
      if ((x1 + x2) / 2 - cx) * nx + ((y1 + y2) / 2 - cy) * ny < 0 then nx, ny = -nx, -ny end
    end
    if bool(op.swap, false) then nx, ny = -nx, -ny end
    local w = num(op.offset, 0.55) / D.scale
    local function at(p, k) return D.shifted(p, k * nx, k * ny) end
    local t = D.tikz2d
    local a = S.placed(op, "length")
    if math.abs(w) > 1e-6 then
      local e = 0.08 / D.scale * (w > 0 and 1 or -1)
      t[#t + 1] = "\\draw[" .. tikzopts(op, "solid extension line") .. "]" .. at(it.A, e) .. "--" .. at(it.A, w + e) ..
        " " .. at(it.B, e) .. "--" .. at(it.B, w + e) .. ";"
    end
    local turn = math.deg(math.atan(dy, dx))
    if turn > 90.01 then turn = turn - 180 elseif turn <= -89.99 then turn = turn + 180 end
    local s = text(op, it.value, "")
    t[#t + 1] = "\\draw[" .. tikzopts(op, "solid dimension line") .. "]" .. at(it.A, w) .. "--" .. (s and ("node[" ..
      nodeopts(op, "solid dimension label" .. (bool(op.sloped, true) and string.format(",rotate=%.2f", turn) or "") .. (a and a.at and ",pos=" .. a.at or "")
      .. (a and (a.side or a.dist) and "," .. Pl.tikz(a, "above", true) or "")) .. "]{" .. s .. "}") or "") .. at(it.B, w) .. ";"
  end
  -- \solidLength[offset=, symbol=, label=, ask]{A}{B}
  S.objects.length = function(sc, obj, op, B)
    local A, C = S.point(obj.args[1]), S.point(obj.args[2])
    local d = norm(sub(C, A))
    save(op, d)
    B.push({ kind = "dimension", A = A, B = C, value = d, op = op })
    B.track(A); B.track(C)
  end

  -- Winkelbogen um P von Richtung a nach b (Einheitsvektoren)
  local function arc(B, P, a, b, op, x)
    local w = math.acos(math.max(-1, math.min(1, dot(a, b))))
    local r = num(op.radius, 0.5)
    local e = unit(sub(b, mul(dot(a, b), a)))
    local pts, n = {}, 24
    for i = 0, n do
      local t = w * i / n
      pts[#pts + 1] = add(P, mul(r, add(mul(math.cos(t), a), mul(math.sin(t), e))))
    end
    local col = op.color or "red!75!black"
    if op.fill ~= "none" then
      local F = { P }
      for _, p in ipairs(pts) do F[#F + 1] = p end
      B.push({ kind = "path", pts = F, lift = 0.01, op = { fill = op.fill or "red!30!white", ["fill opacity"] = op["fill opacity"] or "0.7",
        width = "0.01", color = op.fill or "red!30!white", cycle = true, hidden = "none" } })
    end
    if math.abs(w - math.pi / 2) < 1e-6 and bool(op["right angle"], true) then
      -- rechter Winkel: Viertelbogen mit Punkt
      B.push({ kind = "path", pts = pts, lift = 0.012, op = { color = col, width = op.width or "0.8" } })
      B.push({ kind = "point", name = "", p = add(P, mul(0.5 * r, unit(add(a, b)))), op = { ["show label"] = "false", ["dot scale"] = "0.55", color = col } })
      if not (op.label or op.symbol) then return end
    else
      B.push({ kind = "path", pts = pts, lift = 0.012, op = { color = col, width = op.width or "0.8" } })
    end
    local s = text(op, x, "^\\circ")
    if s then
      -- pos: Anteil des Winkels von a nach b oder eine Richtung; dist: Abstand vom Scheitel
      local q = S.placed(op, s, "angle")
      local u = q and q.at and add(mul(math.cos(q.at * w), a), mul(math.sin(q.at * w), e)) or unit(add(a, b))
      local m = q and q.side and P or add(P, mul(q and q.dist and q.dist / num(S.scene and S.scene.opts and S.scene.opts.scale, 1) or 1.25 * r + 0.3, u))
      B.push({ kind = "label", p = m, text = s, at = q and q.side and q or nil, oncurve = true, op = { color = col, font = op.font or "\\footnotesize", node = LABEL } })
    end
  end
  -- \solidAngle[radius=, ...]{A}{B}{C}: Winkel ABC mit Scheitel B
  S.objects.pointangle = function(sc, obj, op, B)
    local A, P, C = S.point(obj.args[1]), S.point(obj.args[2]), S.point(obj.args[3])
    local a, b = unit(sub(A, P)), unit(sub(C, P))
    local x = math.acos(math.max(-1, math.min(1, dot(a, b)))) * deg
    save(op, x)
    arc(B, P, a, b, op, x)
  end
  -- \solidFaceAngle[at=0.5]{K}{A}{B}: Winkel der beiden Flaechen an der Kante AB
  S.objects.faceangle = function(sc, obj, op, B)
    local K = S.getsolid(obj.args[1])
    local A, C = S.point(obj.args[2]), S.point(obj.args[3])
    local u = unit(sub(C, A))
    local dirs = {}
    local V = K.P.vertices
    for _, f in ipairs(K.P.facets) do
      for i = 1, #f do
        local p, q = V[f[i]], V[f[i % #f + 1]]
        local function near(x, y) return norm(sub(x, y)) < 1e-6 end
        if (near(p, A) and near(q, C)) or (near(p, C) and near(q, A)) then
          local L = {}
          for j, k in ipairs(f) do L[j] = V[k] end
          -- in der Flaeche, senkrecht zur Kante, nach innen
          dirs[#dirs + 1] = unit(cross(unit(v.newell(L)), unit(sub(q, p))))
        end
      end
    end
    if #dirs ~= 2 then error("hhgym-solids: \\solidFaceAngle: " .. obj.args[2] .. obj.args[3] .. " is not an edge of " .. obj.args[1]) end
    local x = math.acos(math.max(-1, math.min(1, dot(dirs[1], dirs[2])))) * deg
    save(op, x)
    local P = add(A, mul(num(op.at, 0.5) * norm(sub(C, A)), u))
    local r = num(op.radius, 0.5)
    if bool(op.legs, true) then
      for _, d in ipairs(dirs) do
        B.push({ kind = "path", pts = { P, add(P, mul(1.25 * r, d)) }, lift = 0.012, op = { color = op.color or "red!75!black", width = "0.6" } })
      end
    end
    arc(B, P, dirs[1], dirs[2], op, x)
  end

  local function foot(P, pl)
    local n = unit(pl[2])
    return sub(P, mul(dot(sub(P, pl[1]), n), n)), n
  end
  -- Ebene aus {A,B,C}, Gleichung oder einer Flaeche K.f3
  local function plane(s)
    s = trim(strip(s))
    local k, i = s:match("^(.-)%.f(%d+)$")
    if k and not s:find(",") then
      local K = S.getsolid(k)
      local L = {}
      for j, q in ipairs(K.P.facets[tonumber(i)]) do L[j] = K.P.vertices[q] end
      return { L[1], v.newell(L) }
    end
    return S.plane(s)
  end
  -- \solidHeight[foot=F, ...]{S}{Ebene}: Lot von S auf die Ebene
  S.objects.height = function(sc, obj, op, B)
    local P = S.point(obj.args[1])
    local F, n = foot(P, plane(obj.args[2]))
    local d = norm(sub(P, F))
    save(op, d)
    local col = op.color or "red!75!black"
    B.push({ kind = "path", pts = { P, F }, op = { color = col, width = op.width or "0.9" } })
    B.track(P); B.track(F)
    if op.foot and op.foot ~= true then
      local f = trim(op.foot)
      S.points[f] = F
      B.push({ kind = "point", name = f, p = F, at = S.placed(op, f, "foot"), side = "S", op = { color = col } })
    end
    -- rechter Winkel am Lotfuss, Schenkel zu einem Punkt der Ebene
    if bool(op.mark, true) and d > 1e-9 then
      local t = op.towards and sub(S.point(op.towards), F) or cross(n, math.abs(n.x) < 0.9 and S.CSG.point(1, 0, 0) or S.CSG.point(0, 1, 0))
      t = unit(sub(t, mul(dot(t, n), n)))
      local q, h = num(op["mark size"], 0.22), unit(sub(P, F))
      B.push({ kind = "path", pts = { add(F, mul(q, t)), add(add(F, mul(q, t)), mul(q, h)), add(F, mul(q, h)) }, op = { color = col, width = "0.5" } })
    end
    local s = text(op, d, "")
    if s then
      local a = S.placed(op, s, "height")
      B.push({ kind = "label", p = add(P, mul(a and a.at or 0.5, sub(F, P))), text = s, at = a, side = "E", oncurve = true, op = { color = col, font = op.font, node = LABEL } })
    end
  end
  -- \solidInclination[..]{A}{B}{Ebene}: Winkel der Geraden AB gegen die Ebene, Scheitel A
  S.objects.inclination = function(sc, obj, op, B)
    local A, C = S.point(obj.args[1]), S.point(obj.args[2])
    local pl = plane(obj.args[3])
    local F = foot(C, pl)
    local G = foot(A, pl)
    -- Schenkel parallel zur Ebene durch A
    local a, b = unit(sub(C, A)), sub(F, G)
    if norm(b) < 1e-9 then error("hhgym-solids: \\solidInclination: line is perpendicular to the plane") end
    b = unit(b)
    local x = math.acos(math.max(-1, math.min(1, dot(a, b)))) * deg
    save(op, x)
    if bool(op.projection, true) then
      B.push({ kind = "path", pts = { A, add(A, sub(F, G)) }, op = { color = op.color or "red!75!black", width = "0.6" } })
    end
    arc(B, A, b, a, op, x)
  end
  -- \solidDiagonals[type=space|face|all, longest, label=none]{K}
  S.objects.diagonals = function(sc, obj, op, B)
    local K = S.getsolid(obj.args[1])
    local P = K.P
    local typ = op.type and trim(op.type) or "space"
    local shared = {}
    for _, f in ipairs(P.facets) do for i = 1, #f do for j = 1, #f do
      if i ~= j then
        shared[f[i]] = shared[f[i]] or {}
        local adj = (i % #f + 1 == j) or (j % #f + 1 == i)
        if adj then shared[f[i]][f[j]] = "edge" elseif not shared[f[i]][f[j]] then shared[f[i]][f[j]] = "face" end
      end
    end end end
    local L, max = {}, 0
    for i = 1, #P.vertices do for j = i + 1, #P.vertices do
      local k = shared[i] and shared[i][j] or "space"
      if k ~= "edge" and (typ == "all" or typ == k) then
        local d = norm(sub(P.vertices[i], P.vertices[j]))
        L[#L + 1] = { i, j, d }; max = math.max(max, d)
      end
    end end
    local n = 0
    for _, e in ipairs(L) do
      if not bool(op.longest, false) or e[3] > max - 1e-6 then
        n = n + 1
        B.push({ kind = "path", pts = { P.vertices[e[1]], P.vertices[e[2]] }, op = { color = op.color or "red!75!black", width = op.width or "0.7", hidden = op.hidden } })
      end
    end
    if op.name then S.values[trim(op.name)] = { number = n, longest = max } end
  end
  -- \solidEdgeLengths[only={..}, unique]{K}: Laengen an die Kanten schreiben
  S.objects.edgelengths = function(sc, obj, op, B)
    B.push({ kind = "edgelengths", K = S.getsolid(obj.args[1]), op = op })
  end
  S.emitters.edgelengths = function(it, D)
    local P, op = it.K.P, it.op
    local vis, dir = {}, {}
    for i, f in ipairs(P.facets) do
      local L = {}
      for j, k in ipairs(f) do L[j] = P.vertices[k] end
      vis[i] = dot(v.newell(L), D.viewdirAt(v.centroid(L))) > 1e-9
    end
    local cx, cy = D.p2(v.centroid(P.vertices))
    local seen = {}
    for _, e in ipairs(S.edgemap(P)) do
      local A, C = P.vertices[e[1]], P.vertices[e[2]]
      local d = norm(sub(C, A))
      local front = vis[e.faces[1]] or vis[e.faces[2]]
      local key = string.format("%.5f", d)
      if (front or bool(op.hidden, false)) and not (bool(op.unique, false) and seen[key]) then
        seen[key] = true
        local x1, y1 = D.p2(A); local x2, y2 = D.p2(C)
        local dx, dy = x2 - x1, y2 - y1
        local l = math.sqrt(dx * dx + dy * dy)
        if l > 1e-6 then
          local nx, ny = -dy / l, dx / l
          if ((x1 + x2) / 2 - cx) * nx + ((y1 + y2) / 2 - cy) * ny < 0 then nx, ny = -nx, -ny end
          local s = text(op, d, "") or ""
          local a = S.placed(op, s, "edge")
          local w = (a and a.dist or num(op.offset, 0.2)) / D.scale
          if a and a.side and Pl.angles[a.side] then
            local r = math.rad(Pl.angles[a.side])
            nx, ny = math.cos(r), math.sin(r)
          end
          D.tikz2d[#D.tikz2d + 1] = "\\node[" .. nodeopts(op, "solid edge length") .. "] at " ..
            D.shifted(add(A, mul(a and a.at or 0.5, sub(C, A))), w * nx, w * ny) .. "{" .. s .. "};"
        end
      end
    end
  end
end
