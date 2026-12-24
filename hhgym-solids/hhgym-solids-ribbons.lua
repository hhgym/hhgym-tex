-- hhgym-solids-ribbons.lua -- Baender auf Flaechen (Bibliothek ribbons)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(S)
  local v = S.vec
  local num, numlist, bool = S.num, S.numlist, S.bool
  local trim = require("hhgym-base").trim
  local floor, sqrt = math.floor, math.sqrt
  local M = S.CSG.point
  local r = math.pi / 180
  local function s(x) return math.sin(x * r) end
  local function c(x) return math.cos(x * r) end

  -- Band der Breite w (Laenge auf der Flaeche) laengs u(t), v(t); F(u,v) -> Punkt.
  -- Der Rand liegt quer zur Kurve in der Tangentialebene (vertical: in v-Richtung).
  function S.band(F, fu, fv, t1, t2, w, nt, vertical, lift)
    local h = 1e-3
    local rows = {}
    for i = 0, nt do
      local t = t1 + (t2 - t1) * i / nt
      local a, b = fu(t), fv(t)
      local p = F(a, b)
      local pu = v.mul(1 / (2 * h), v.sub(F(a + h, b), F(a - h, b)))
      local pv = v.mul(1 / (2 * h), v.sub(F(a, b + h), F(a, b - h)))
      local lu, lv = v.norm(pu), v.norm(pv)
      local du, dv = (fu(t + h) - fu(t - h)) / (2 * h), (fv(t + h) - fv(t - h)) / (2 * h)
      local n = v.unit(v.cross(pu, pv))
      local a1, b1, a2, b2
      if vertical or lu < 1e-6 then
        a1, b1, a2, b2 = a, b - w / 2 / lv, a, b + w / 2 / lv
      else
        -- Querrichtung in Laengen: senkrecht zu (du*lu, dv*lv) (u- und v-Linien rechtwinklig)
        local x, y = du * lu, dv * lv
        local l = sqrt(x * x + y * y)
        if l < 1e-12 then x, y, l = 1, 0, 1 end
        a1, b1 = a + y / l * w / 2 / lu, b - x / l * w / 2 / lv
        a2, b2 = a - y / l * w / 2 / lu, b + x / l * w / 2 / lv
      end
      rows[i] = {}
      local m = 4
      for k = 0, m do
        rows[i][k] = v.add(F(a1 + (a2 - a1) * k / m, b1 + (b2 - b1) * k / m), v.mul(lift, n))
      end
    end
    local P = S.gridsurface(function(i, k) return rows[floor(i + 0.5)][floor(k + 0.5)] end, 0, nt, 0, 4, nt, 4)
    P.uv, P.map, P.dom = nil, nil, nil
    return S.weld(P)
  end
  local function look(info) info.smooth = true; info.open = true; info.contour = true; info.crease = 75; info.layer = 1; return info end

  -- Koerperart ribbon[on=cylinder|cone|sphere|torus, turns=, width=, start=, ...]
  S.addkind({ "ribbon", "band", "schleife" }, function(o, info)
    local on = o.on and trim(o.on) or "cylinder"
    local n, w, u0 = num(o.turns, 3), num(o.width, 0.35), num(o.start, 0)
    local q, h = num(o.r, 1), num(o.h, 2.5)
    local F, fv, fu
    fu = function(t) return u0 + 360 * n * t end
    if on == "cylinder" then
      F = function(a, b) return M(q * c(a), q * s(a), b) end
      fv = function(t) return h * t end
    elseif on == "cone" then
      F = function(a, b) local x = q * (1 - b / h) return M(x * c(a), x * s(a), b) end
      local e = num(o["end"], 0.92)
      fv = function(t) return h * e * t end
    elseif on == "sphere" then
      F = function(a, b) return M(q * c(b) * c(a), q * c(b) * s(a), q * s(b)) end
      local e = num(o["end"], 80)
      fv = function(t) return -e + 2 * e * t end
    elseif on == "torus" then
      local R, z = num(o.R, 1.6), num(o.r, 0.55)
      F = function(a, b) return M((R + z * c(b)) * c(a), (R + z * c(b)) * s(a), z * s(b)) end
      -- turns Windungen um den Schlauch bei around Umlaeufen um die Achse
      local k = num(o.around, 1)
      fu = function(t) return u0 + 360 * k * t end
      fv = function(t) return 360 * n * t end
    else error("hhgym-solids: ribbon: unknown surface '" .. on .. "'") end
    local nt = floor(num(o.n, math.max(60, 36 * n)))
    return S.band(F, fu, fv, 0, 1, w, nt, bool(o.vertical, false), num(o.lift, 0)), look(info)
  end)
  -- Doppelhelix: zwei Baender und Sprossen
  S.addkind({ "double helix", "doppelhelix", "dna" }, function(o, info)
    local q, h, n, w = num(o.r, 0.8), num(o.h, 3.6), num(o.turns, 1.5), num(o.width, 0.3)
    local ph = num(o.phase, 140)
    local A = { vertices = {}, facets = {}, tag = {} }
    local function put(P, tag)
      local b = #A.vertices
      for _, p in ipairs(P.vertices) do A.vertices[#A.vertices + 1] = p end
      for _, f in ipairs(P.facets) do
        local g = {}
        for i, k in ipairs(f) do g[i] = k + b end
        A.facets[#A.facets + 1] = g; A.tag[#A.facets] = tag
      end
    end
    local F = function(a, b) return M(q * c(a), q * s(a), b) end
    local cols = { "solidcolor!65!white", "orange!85!yellow" }
    for i = 0, 1 do
      put(S.band(F, function(t) return 360 * n * t + i * ph end, function(t) return h * t end, 0, 1, w, floor(48 * n), true, 0),
        { smooth = true, crease = 75, fill = cols[i + 1] })
    end
    local m = floor(num(o.rungs, 10 * n))
    local rung = { "red!60!white", "green!55!black!60!white", "yellow!80!orange", "violet!55!white" }
    local pair = { { 1, 2 }, { 3, 4 }, { 2, 1 }, { 4, 3 } }
    for k = 1, m do
      local t = (k - 0.5) / m
      local a, b = F(360 * n * t, h * t), F(360 * n * t + ph, h * t)
      local mid = v.mul(0.5, v.add(a, b))
      local pr = pair[(k * k + 3 * k) % 4 + 1]
      for i, e in ipairs({ a, b }) do
        local d = v.sub(mid, e)
        local Z = S.revolve({ { 0.05, 0 }, { 0.05, v.norm(d) } }, 8, true, true)
        Z.uv = nil
        local order = S.parsekeys("")
        order.__order = { "axis" }; order.axis = string.format("%f,%f,%f", d.x, d.y, d.z)
        order.shift = string.format("%f,%f,%f", e.x, e.y, e.z)
        put((S.place(Z, order)), { smooth = true, crease = 60, fill = rung[pr[i]] })
      end
    end
    info.open = true
    return A, info
  end)

  -- \solidRibbon[width=, t range=, vertical, <Koerperoptionen>]{K}{u(t), v(t)}
  S.objects.ribbon = function(sc, obj, op, B)
    local K = S.getsolid(obj.args[1])
    local e = S.splitlist(S.stripbraces(obj.args[2]))
    local fu, fv = S.compile(e[1] or "t", "t"), S.compile(e[2] or "0", "t")
    local tr = numlist(op["t range"] or "0,360")
    local P = S.band(function(a, b) return S.surfacepoint(K, a, b) end, fu, fv, tr[1], tr[2], num(op.width, 0.3),
      floor(num(op.samples, 120)), bool(op.vertical, false), num(op.lift, 0.03))
    op.width = nil
    if not op.fill then op.fill = "orange!85!yellow" end
    local name = op.name and trim(op.name) or ("solid" .. (#sc.order + 1))
    local sol = { P = P, info = look({ kind = "ribbon" }), o = op, name = name, kind = "ribbon" }
    sc.solids[name] = sol; S.registry[name] = sol; sc.order[#sc.order + 1] = sol
    B.push({ kind = "solid", sol = sol })
    for _, p in ipairs(P.vertices) do B.track(p, sol) end
    S.storevalues(name, P)
  end
end
