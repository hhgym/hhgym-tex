-- hhgym-solids-surfaces.lua -- Flaechen und Kurven auf Flaechen (Bibliothek surfaces)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(S)
  local v = S.vec
  local num, numlist, bool = S.num, S.numlist, S.bool
  local trim = require("hhgym-base").trim
  local M = S.CSG.point
  local pi, floor, sqrt, abs = math.pi, math.floor, math.sqrt, math.abs
  local r = pi / 180
  local function s(x) return math.sin(x * r) end
  local function c(x) return math.cos(x * r) end
  local exp = math.exp
  local add, sub, mul, dot, cross, norm, unit = v.add, v.sub, v.mul, v.dot, v.cross, v.norm, v.unit

  -- Parameterflaeche als Koerperart: f(o) -> F(u,v), u1,u2,v1,v2, nu,nv, wrapu,wrapv, Optionen
  local function surf(names, f)
    S.addkind(names, function(o, info)
      local F, u1, u2, v1, v2, nu, nv, wu, wv, e = f(o)
      local g = o.grid and o.grid ~= true and numlist(o.grid) or {}
      local P = S.gridsurface(F, u1, u2, v1, v2, floor(g[1] or nu), floor(g[2] or nv), wu, wv)
      info.smooth = true; info.contour = true; info.crease = 75
      S.weld(P)
      e = e or {}
      if not e.closed then info.open = true end
      if e.closed then S.orient(P) end
      return P, info
    end)
  end
  function S.orient(P)
    -- geschlossene Flaeche nach aussen richten
    if S.CSG.volume(P) < 0 then
      for i, f in ipairs(P.facets) do
        local g, q = {}, {}
        for j = #f, 1, -1 do g[#g + 1] = f[j]; if P.uv then q[#q + 1] = P.uv[i][j] end end
        P.facets[i] = g; if P.uv then P.uv[i] = q end
      end
    end
    return P
  end
  local closed = { closed = true }
  -- Quadriken --------------------------------------------------------------
  surf({ "ellipsoid" }, function(o)
    local a, b, d = num(o.a, 2), num(o.b, 1.4), num(o.c, 1)
    return function(u, w) return M(a * c(w) * c(u), b * c(w) * s(u), d * s(w)) end, 0, 360, -90, 90, 36, 18, true, false, closed
  end)
  surf({ "hyperboloid", "one sheet hyperboloid", "einschaliges hyperboloid" }, function(o)
    local a, b, d, h = num(o.a, 0.8), num(o.b, num(o.a, 0.8)), num(o.c, 1), num(o.h, 3)
    return function(u, z) local q = sqrt(1 + z * z / d / d) return M(a * q * c(u), b * q * s(u), z) end, 0, 360, -h / 2, h / 2, 36, 16, true, false
  end)
  S.addkind({ "two sheet hyperboloid", "zweischaliges hyperboloid" }, function(o, info)
    local a, b, d, h = num(o.a, 0.8), num(o.b, num(o.a, 0.8)), num(o.c, 0.6), num(o.h, 1.6)
    local F = {}
    for _, sg in ipairs({ 1, -1 }) do
      local P = S.gridsurface(function(u, t)
        local z = d + (h - d) * t * t
        local q = sqrt(math.max(0, z * z / d / d - 1))
        return M(a * q * c(u), b * q * s(u) * sg, sg * z) end, 0, 360, 0, 1, 36, 8, true, false)
      for _, f in ipairs(S.poly2facets(P)) do F[#F + 1] = f end
    end
    info.smooth = true; info.open = true; info.contour = true
    return S.facets2poly(F, 1e-7), info
  end)
  surf({ "paraboloid", "elliptic paraboloid" }, function(o)
    local a, b, h = num(o.a, 1.4), num(o.b, num(o.a, 1.4)), num(o.h, 2)
    return function(u, t) return M(a * t * c(u), b * t * s(u), h * t * t) end, 0, 360, 0, 1, 36, 12, true, false
  end)
  surf({ "hyperbolic paraboloid", "sattelflaeche", "sattelfläche" }, function(o)
    local a, b, h = num(o.a, 1.5), num(o.b, num(o.a, 1.5)), num(o.h, 1)
    return function(x, y) return M(a * x, b * y, h * (x * x - y * y)) end, -1, 1, -1, 1, 18, 18
  end)
  surf({ "double cone", "doppelkegel" }, function(o)
    local q, h = num(o.r, 1.2), num(o.h, 3)
    return function(u, z) return M(2 * q * z / h * c(u), 2 * q * z / h * s(u), z) end, 0, 360, -h / 2, h / 2, 36, 12, true, false
  end)
  surf({ "elliptic cylinder", "elliptischer zylinder" }, function(o)
    local a, b, h = num(o.a, 1.5), num(o.b, 0.9), num(o.h, 2.4)
    return function(u, z) return M(a * c(u), b * s(u), z) end, 0, 360, 0, h, 48, 1, true, false
  end)
  -- weitere geschlossene Koerper -------------------------------------------
  local function pw(x, e) return x >= 0 and x ^ e or -((-x) ^ e) end
  surf({ "superellipsoid", "superquadric", "superellipse" }, function(o)
    -- |x/a|^p ... mit Exponenten p (senkrecht) und q (waagerecht); 2 = Ellipsoid, gross = Quader
    local a, b, d = num(o.a, 1.4), num(o.b, num(o.a, 1.4)), num(o.c, num(o.a, 1.4))
    local e1, e2 = 2 / num(o.p, 3), 2 / num(o.q, num(o.p, 3))
    return function(u, w) return M(a * pw(c(w), e1) * pw(c(u), e2), b * pw(c(w), e1) * pw(s(u), e2), d * pw(s(w), e1)) end,
      0, 360, -90, 90, 48, 24, true, false, closed
  end)
  S.addkind({ "capsule", "kapsel" }, function(o, info)
    local q, h, n, m = num(o.r, 0.7), num(o.h, 1.6), floor(num(o.n, 36)), floor(num(o.m, 8))
    local prof = {}
    for i = 0, m do local t = -90 + 90 * i / m; prof[#prof + 1] = { i == 0 and 0 or q * c(t), q * s(t) } end
    for i = 0, m do local t = 90 * i / m; prof[#prof + 1] = { i == m and 0 or q * c(t), h + q * s(t) } end
    info.smooth = true
    return S.revolve(prof, n, false, false), info
  end)
  -- Flaechen der Topologie und Differentialgeometrie ------------------------
  surf({ "moebius strip", "möbius strip", "moebiusband", "möbiusband", "mobius strip" }, function(o)
    local R, w, k = num(o.R, 1.5), num(o.width, 1) / 2, num(o.twists, 1)
    return function(u, t) local q = R + t * c(k * u / 2) return M(q * c(u), q * s(u), t * s(k * u / 2)) end, 0, 360, -w, w, 60, 6
  end)
  surf({ "klein bottle", "kleinsche flasche" }, function(o)
    local k = num(o.scale, 1) * 0.16
    return function(u, w)
      local q = 4 * (1 - c(u) / 2)
      local x, z
      if u < 180 then x = 6 * c(u) * (1 + s(u)) + q * c(u) * c(w); z = 16 * s(u) + q * s(u) * c(w)
      else x = 6 * c(u) * (1 + s(u)) + q * c(w + 180); z = 16 * s(u) end
      return M(k * x, k * q * s(w), k * z)
    end, 0, 360, 0, 360, 48, 24, false, true
  end)
  surf({ "figure eight klein bottle", "klein bagel" }, function(o)
    local R = num(o.R, 1.6)
    return function(u, w)
      local q = R + c(u / 2) * s(w) - s(u / 2) * s(2 * w)
      return M(q * c(u), q * s(u), s(u / 2) * s(w) + c(u / 2) * s(2 * w))
    end, 0, 360, 0, 360, 48, 30
  end)
  surf({ "helicoid", "wendelflaeche", "wendelfläche" }, function(o)
    local q, h, n = num(o.r, 1.4), num(o.h, 1.6), num(o.turns, 1.5)
    return function(u, t) return M(t * c(u), t * s(u), h * u / 360) end, 0, 360 * n, -q, q, floor(36 * n), 8
  end)
  surf({ "catenoid", "katenoid" }, function(o)
    local a, h = num(o.a, 0.7), num(o.h, 2.4)
    return function(u, z) local q = a * (exp(z / a) + exp(-z / a)) / 2 return M(q * c(u), q * s(u), z) end, 0, 360, -h / 2, h / 2, 36, 16, true, false
  end)
  surf({ "enneper surface", "enneper", "enneperflaeche" }, function(o)
    local k, a = num(o.size, 0.35), num(o.range, 1.9)
    return function(q, u) local x, y = q * c(u), q * s(u)
      return M(k * (x - x ^ 3 / 3 + x * y * y), k * (y - y ^ 3 / 3 + y * x * x), k * (x * x - y * y)) end, 0, a, 0, 360, 12, 60, false, true
  end)
  surf({ "pseudosphere", "pseudosphaere", "pseudosphäre", "tractroid" }, function(o)
    local a, t2 = num(o.a, 1.5), num(o.range, 2.6)
    return function(u, t) local h = (exp(t) + exp(-t)) / 2
      return M(a / h * c(u), a / h * s(u), a * (t - (exp(t) - exp(-t)) / 2 / h)) end, 0, 360, 0, t2, 40, 18, true, false
  end)
  surf({ "dini surface", "dini", "diniflaeche" }, function(o)
    local a, b, n = num(o.a, 1.2), num(o.b, 0.2), num(o.turns, 2)
    return function(u, w) return M(a * c(u) * s(w), a * s(u) * s(w), a * (c(w) + math.log(math.tan(w * r / 2))) + b * u * r) end,
      0, 360 * n, 4, 112, floor(40 * n), 14
  end)
  surf({ "roman surface", "steiner surface", "roemische flaeche" }, function(o)
    local a = num(o.a, 2.4)
    return function(u, w) return M(a * c(w) ^ 2 * s(2 * u) / 2 * 1, a * s(u) * s(2 * w) / 2, a * c(u) * s(2 * w) / 2) end, 0, 180, -90, 90, 40, 40
  end)
  surf({ "boy surface", "boysche flaeche", "boysche fläche" }, function(o)
    -- Bryant-Kusner-Parametrisierung
    local a = num(o.a, 1.3)
    local function cm(x, y) return { x[1] * y[1] - x[2] * y[2], x[1] * y[2] + x[2] * y[1] } end
    local function cd(x, y) local d = y[1] ^ 2 + y[2] ^ 2 return { (x[1] * y[1] + x[2] * y[2]) / d, (x[2] * y[1] - x[1] * y[2]) / d } end
    return function(q, u)
      local z = { q * c(u), q * s(u) }
      local z2 = cm(z, z); local z3 = cm(z2, z); local z4 = cm(z2, z2); local z6 = cm(z3, z3)
      local D = { z6[1] + sqrt(5) * z3[1] - 1, z6[2] + sqrt(5) * z3[2] }
      if D[1] ^ 2 + D[2] ^ 2 < 1e-12 then D[1] = 1e-6 end
      local g1 = -1.5 * cd(cm(z, { 1 - z4[1], -z4[2] }), D)[2]
      local g2 = -1.5 * cd(cm(z, { 1 + z4[1], z4[2] }), D)[1]
      local g3 = cd({ 1 + z6[1], z6[2] }, D)[2] - 0.5
      local g = g1 * g1 + g2 * g2 + g3 * g3
      return M(a * g1 / g, a * g2 / g, -a * g3 / g)
    end, 0.001, 1, 0, 360, 20, 72, false, true
  end)
  surf({ "monkey saddle", "affensattel" }, function(o)
    local a, k = num(o.a, 1.3), num(o.h, 0.35)
    return function(q, u) local x, y = q * c(u), q * s(u) return M(x, y, k * (x ^ 3 - 3 * x * y * y)) end, 0, a, 0, 360, 10, 48, false, true
  end)
  surf({ "scherk surface", "scherk" }, function(o)
    local a, k = num(o.a, 1.45), num(o.size, 1)
    return function(x, y) return M(k * x, k * y, k * math.log(math.cos(y) / math.cos(x))) end, -a, a, -a, a, 24, 24
  end)

  -- Schlauch um eine Raumkurve ---------------------------------------------
  -- F(t) -> Punkt; Rahmen wird verdrehungsarm mitgefuehrt
  function S.pipe(F, t1, t2, q, nt, nq, isclosed)
    local C, T, U, W = {}, {}, {}, {}
    for i = 0, nt do C[i] = F(t1 + (t2 - t1) * i / nt) end
    for i = 0, nt do
      local a, b = C[i - 1] or (isclosed and C[nt - 1]) or C[i], C[i + 1] or (isclosed and C[1]) or C[i]
      T[i] = unit(sub(b, a))
    end
    local h = abs(T[0].z) < 0.9 and M(0, 0, 1) or M(1, 0, 0)
    U[0] = unit(cross(h, T[0]))
    for i = 1, nt do
      U[i] = unit(sub(U[i - 1], mul(dot(U[i - 1], T[i]), T[i])))
    end
    -- Restdrehung bei geschlossenen Kurven gleichmaessig verteilen
    local tw = 0
    if isclosed then
      tw = math.atan(dot(cross(U[nt], U[0]), T[0]), dot(U[nt], U[0]))
    end
    for i = 0, nt do
      local a = tw * i / nt
      local w = cross(T[i], U[i])
      U[i], W[i] = add(mul(math.cos(a), U[i]), mul(math.sin(a), w)), add(mul(-math.sin(a), U[i]), mul(math.cos(a), w))
    end
    local P = { vertices = {}, facets = {} }
    local rows = isclosed and nt - 1 or nt
    for i = 0, rows do for k = 0, nq - 1 do
      local a = 2 * pi * k / nq
      P.vertices[#P.vertices + 1] = add(C[i], add(mul(q * math.cos(a), U[i]), mul(q * math.sin(a), W[i])))
    end end
    local function id(i, k) if isclosed then i = i % nt end return i * nq + k % nq + 1 end
    for i = 0, nt - 1 do for k = 0, nq - 1 do
      P.facets[#P.facets + 1] = { id(i, k), id(i, k + 1), id(i + 1, k + 1) }
      P.facets[#P.facets + 1] = { id(i, k), id(i + 1, k + 1), id(i + 1, k) }
    end end
    if not isclosed then
      local a, b = {}, {}
      for k = 0, nq - 1 do a[k + 1] = id(0, nq - 1 - k); b[k + 1] = id(nt, k) end
      P.facets[#P.facets + 1] = a; P.facets[#P.facets + 1] = b
    end
    return S.orient(P)
  end
  local function smoothinfo(info) info.smooth = true; info.contour = true; info.crease = info.crease or 60; return info end
  S.addkind({ "pipe", "schlauch", "rohrleitung" }, function(o, info)
    -- pipe[x=..,y=..,z=.. (in t), t range={0,1}, r=0.2, closed]
    local fx, fy, fz = S.compile(o.x or "t", "t"), S.compile(o.y or "0", "t"), S.compile(o.z or "0", "t")
    local tr = numlist(o["t range"] or "0,1")
    return S.pipe(function(t) return M(fx(t), fy(t), fz(t)) end, tr[1], tr[2], num(o.r, 0.2), floor(num(o.n, 80)), floor(num(o.m, 12)),
      bool(o.closed, false)), smoothinfo(info)
  end)
  local function catalog(name, o)
    local ok, C = pcall(require, "hhgym-curves-catalog")
    if not ok then error("hhgym-solids: the curve catalogue needs the package folder hhgym-curves") end
    local e = C.list[trim(name):lower()]
    if not e or not e.space then error("hhgym-solids: unknown space curve '" .. name .. "'") end
    local p = {}
    for _, d in ipairs(e.par) do p[d[1]] = num(o[d[1]], d[2]) end
    local f, a, b, cl = e.make(p)
    return function(t) local q = f(t) return M(q[1], q[2], q[3]) end, a, b, cl
  end
  S.addkind({ "knot", "knoten", "torus knot" }, function(o, info)
    local f, a, b, cl = catalog(o.curve and trim(o.curve) or "torus knot", o)
    return S.pipe(f, a, b, num(o.thickness, 0.25), floor(num(o.n, 120)), floor(num(o.m, 12)), cl), smoothinfo(info)
  end)
  S.addkind({ "spring", "coil", "schraubenfeder", "feder" }, function(o, info)
    local q, h, n = num(o.r, 1), num(o.h, 2.4), num(o.turns, 5)
    return S.pipe(function(t) return M(q * c(t), q * s(t), h * t / 360 / n) end, 0, 360 * n, num(o.thickness, 0.13),
      floor(24 * n), floor(num(o.m, 10)), false), smoothinfo(info)
  end)

  -- abwickelbare Koerper als konvexe Huellen -------------------------------
  S.addkind({ "oloid" }, function(o, info)
    local q, n, L = num(o.r, 1.2), floor(num(o.n, 60)), {}
    for k = 0, n - 1 do
      local t = 360 * k / n
      L[#L + 1] = M(q * c(t) - q / 2, q * s(t), 0); L[#L + 1] = M(q * c(t) + q / 2, 0, q * s(t))
    end
    info.crease = 12
    return S.CSG.hull(L), smoothinfo(info)
  end)
  S.addkind({ "sphericon" }, function(o, info)
    local q, n, L = num(o.r, 1.5), floor(num(o.n, 30)), {}
    for k = 0, n do
      local t = 180 * k / n
      L[#L + 1] = M(q * s(t), q * c(t), 0); L[#L + 1] = M(-q * s(t), 0, q * c(t))
    end
    info.crease = 30
    return S.CSG.hull(L), smoothinfo(info)
  end)

  ----------------------------------------------------------------------------
  -- Kurven auf Flaechen
  ----------------------------------------------------------------------------
  local function curveitem(B, pts, op, cl)
    local o = {}
    for k, x in pairs(op) do o[k] = x end
    if cl then o.cycle = true else o.cycle = nil end
    B.push({ kind = "path", pts = pts, op = o, lift = num(op.lift, 0.02) })
    for _, p in ipairs(pts) do B.track(p) end
  end
  -- \solidSurfaceCurve[t range=..]{K}{u(t), v(t)}
  S.objects.surfacecurve = function(sc, obj, op, B)
    local K = S.getsolid(obj.args[1])
    local e = S.splitlist(S.stripbraces(obj.args[2]))
    local fu, fv = S.compile(e[1] or "t", "t"), S.compile(e[2] or "0", "t")
    local tr = numlist(op["t range"] or op.domain or "0,360")
    local n, L = floor(num(op.samples, 160)), {}
    for i = 0, n do local t = tr[1] + (tr[2] - tr[1]) * i / n; L[#L + 1] = S.surfacepoint(K, fu(t), fv(t)) end
    local cl = norm(sub(L[1], L[#L])) < 1e-6
    if cl then L[#L] = nil end
    curveitem(B, L, op, cl)
  end
  -- \solidGraticule[step=30 | u step=, v step=]{K}
  S.objects.graticule = function(sc, obj, op, B)
    local K = S.getsolid(obj.args[1])
    local d = K.info.dom or error("hhgym-solids: this solid has no surface coordinates")
    if op.width == nil then op.width = "0.3" end
    local function steps(a, b, key)
      local st = op[key] or op.step
      if st then return num(st, 30), a end
      return (b - a) / 12, a
    end
    local function family(a, b, q1, q2, key, f)
      local st = steps(a, b, key)
      local k = math.ceil(a / st - 1e-9)
      while k * st <= b + 1e-9 do
        local x, L = k * st, {}
        for i = 0, 96 do L[#L + 1] = f(x, q1 + (q2 - q1) * i / 96) end
        local len = 0
        for i = 2, #L do len = len + norm(sub(L[i], L[i - 1])) end
        if len > 1e-6 then
          local cl = norm(sub(L[1], L[#L])) < 1e-6
          if cl then L[#L] = nil end
          curveitem(B, L, op, cl)
        end
        k = k + 1
      end
    end
    local full = abs(d[2] - d[1] - 360) < 1e-6
    family(d[1], d[2] - (full and 1e-3 or 0), d[3], d[4], "u step", function(x, t) return S.surfacepoint(K, x, t) end)
    family(d[3], d[4], d[1], d[2], "v step", function(x, t) return S.surfacepoint(K, t, x) end)
  end
  -- \solidGreatCircle[full]{K}{A}{B}: Grosskreisbogen auf der Kugel K
  S.objects.greatcircle = function(sc, obj, op, B)
    local K = S.getsolid(obj.args[1])
    local C = v.centroid(K.P.vertices)
    local p, q = sub(S.point(obj.args[2]), C), sub(S.point(obj.args[3]), C)
    local R = norm(p)
    local a = unit(p)
    local n = cross(p, q)
    if norm(n) < 1e-9 * R * R then error("hhgym-solids: great circle through antipodal or equal points") end
    local w = math.acos(math.max(-1, math.min(1, dot(p, q) / norm(p) / norm(q))))
    local b = unit(cross(n, p))
    local full = bool(op.full, false)
    local to = full and 2 * pi or bool(op.long, false) and w - 2 * pi or w
    local m, L = full and 96 or 60, {}
    for i = 0, full and m - 1 or m do
      local t = to * i / m
      L[#L + 1] = add(C, add(mul(R * math.cos(t), a), mul(R * math.sin(t), b)))
    end
    curveitem(B, L, op, full)
    if op.name then S.values[trim(op.name)] = { length = R * abs(to), angle = abs(to) / r } end
  end
  -- \solidSpaceCurve[Parameter]{Name aus hhgym-curves}
  S.objects.spacecurve = function(sc, obj, op, B)
    local f, a, b, cl = catalog(obj.args[1], op)
    local tr = op["t range"] and numlist(op["t range"]) or { a, b }
    if op["t range"] then cl = false end
    local n, L = floor(num(op.samples, 240)), {}
    for i = 0, cl and n - 1 or n do L[#L + 1] = f(tr[1] + (tr[2] - tr[1]) * i / n) end
    if op.at then local d = S.point("(" .. S.stripbraces(op.at) .. ")"); for i, p in ipairs(L) do L[i] = add(p, d) end end
    curveitem(B, L, op, cl)
  end
end
