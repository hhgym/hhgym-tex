-- hhgym-solids-polyhedra.lua -- weitere Polyeder (Bibliothek polyhedra)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Johnson-Koerper J1-J92, catalanische Koerper, Kepler-Poinsot-Koerper, Durchdringungen
-- (Compounds), Zonoeder, konvexe Huellen, Wuerfelgebaeude und einzelne besondere Polyeder
return function(S)
  local CSG, v = S.CSG, S.vec
  local num, numlist, bool, splitlist, strip = S.num, S.numlist, S.bool, S.splitlist, S.stripbraces
  local trim = require("hhgym-base").trim
  local M = CSG.point
  local pi, sin, cos, sqrt, floor = math.pi, math.sin, math.cos, math.sqrt, math.floor
  local phi = (1 + sqrt(5)) / 2
  local add, sub, mul, dot, norm, unit = v.add, v.sub, v.mul, v.dot, v.norm, v.unit
  local centroid, newell = v.centroid, v.newell

  local function pts(P, f) local L = {} for i, k in ipairs(f) do L[i] = P.vertices[k] end return L end
  local function map(P, f) for i, p in ipairs(P.vertices) do P.vertices[i] = f(p) end return P end
  local function make(kind, spec)
    local o, order = S.parsekeys(spec or "")
    o.__order = order
    return (S.make(kind, o))
  end
  -- groesster Eckenabstand r (Vorgabe) bzw. Kantenlaenge a
  local function sized(P, o, r0)
    local C, r = centroid(P.vertices), 0
    map(P, function(p) return sub(p, C) end)
    for _, p in ipairs(P.vertices) do r = math.max(r, norm(p)) end
    local k = num(o.r, r0 or 1.6) / r
    return map(P, function(p) return mul(k, p) end)
  end

  ----------------------------------------------------------------------------
  -- Johnson-Koerper: Ecken aus Ringen und Aufsaetzen, Flaechen aus der Huelle
  ----------------------------------------------------------------------------
  local function R(n) return 1 / (2 * sin(pi / n)) end
  -- n-Eck mit Kante 1 in Hoehe z; Kantenmitte im Winkel w (Vielfache von 2 pi/n)
  local function ring(L, n, z, w, r)
    r = r or R(n)
    for k = 0, n - 1 do
      local t = (w or 0) + pi / n + 2 * pi * k / n
      L[#L + 1] = M(r * cos(t), r * sin(t), z)
    end
    return L
  end
  local function hpyr(n) return sqrt(1 - R(n) ^ 2) end
  local function hcup(n) return sqrt(1 - (R(2 * n) - 0) ^ 2 - R(n) ^ 2 + 2 * R(2 * n) * R(n) * cos(pi / (2 * n))) end
  local function hanti(n) return sqrt(1 - 2 * R(n) ^ 2 * (1 - cos(pi / n))) end
  -- Aufsatz in Richtung s = 1 (oben) oder -1 (unten) auf den Ring in Hoehe z
  local function pyr(L, n, z, s) L[#L + 1] = M(0, 0, z + s * hpyr(n)) return L end
  local function cup(L, n, z, s, w) return ring(L, n, z + s * hcup(n), w) end
  local function rot(L, z, s, w)
    -- halbes Ikosidodekaeder: Fuenfeck oben, mittlerer Fuenferring
    local r5 = R(5)
    ring(L, 5, z + s * sqrt(phi ^ 2 - r5 ^ 2), w)
    return ring(L, 5, z + s * sqrt(phi ^ 2 - (phi * r5) ^ 2), w + pi / 5, phi * r5)
  end
  -- Pyramide bzw. Kuppel auf die Flaeche f von P (Kuppel: n = halbe Eckenzahl)
  local function augment(L, P, f, twist)
    local Q = pts(P, f)
    local n, C = unit(newell(Q)), centroid(Q)
    if #Q <= 5 then L[#L + 1] = add(C, mul(hpyr(#Q), n))
    else
      local m = #Q / 2
      for k = 1, #Q, 2 do
        -- Kante k, k+1: dort sitzt ein Quadrat
        local a, b = Q[(k + (twist or 0) - 1) % #Q + 1], Q[(k + (twist or 0)) % #Q + 1]
        local e = unit(sub(mul(0.5, add(a, b)), C))
        local e2 = unit(sub(b, a))
        local rm = R(m) * cos(pi / m)
        L[#L + 1] = add(add(add(C, mul(hcup(m), n)), mul(rm, e)), mul(-0.5, e2))
        L[#L + 1] = add(add(add(C, mul(hcup(m), n)), mul(rm, e)), mul(0.5, e2))
      end
    end
    return L
  end
  local function copy(L) local T = {} for i, p in ipairs(L) do T[i] = p end return T end
  local function faces(P, n)
    local F = {}
    for _, f in ipairs(P.facets) do if #f == n then F[#F + 1] = f end end
    return F
  end
  -- Winkelabstand (Grad) der Flaechen f, g vom Mittelpunkt aus
  local function angle(P, f, g)
    local C = centroid(P.vertices)
    local a, b = unit(sub(centroid(pts(P, f)), C)), unit(sub(centroid(pts(P, g)), C))
    return math.deg(math.acos(math.max(-1, math.min(1, dot(a, b)))))
  end
  -- k Flaechen aus F: "para" gegenueber, "meta" weder benachbart noch gegenueber, "tri" drei davon
  local function choose(P, F, how, adj)
    local function meta(f, g) local w = angle(P, f, g) return w > adj + 1 and w < 179 end
    if how == "one" then return { F[1] } end
    for i = 2, #F do
      if how == "para" and angle(P, F[1], F[i]) > 179 then return { F[1], F[i] } end
      if how ~= "para" and meta(F[1], F[i]) then
        if how == "meta" then return { F[1], F[i] } end
        for j = i + 1, #F do if meta(F[1], F[j]) and meta(F[i], F[j]) then return { F[1], F[i], F[j] } end end
      end
    end
  end
  local function base(kind, spec) return make(kind, spec or "a=1") end
  local function augmented(P, F, how, adj, twist)
    local L = copy(P.vertices)
    for _, f in ipairs(choose(P, F, how, adj)) do augment(L, P, f, twist) end
    return L
  end
  -- Kuppel richtig herum: nur eine der beiden Stellungen ist konvex mit regelmaessigen Flaechen
  local function regular(P)
    for _, f in ipairs(P.facets) do
      local Q = pts(P, f)
      local C, r = centroid(Q), R(#Q)
      for i = 1, #Q do
        if math.abs(norm(sub(Q[i % #Q + 1], Q[i])) - 1) > 1e-6 or math.abs(norm(sub(Q[i], C)) - r) > 1e-6 then return false end
      end
    end
    return true
  end
  local function xyz(list)
    -- Punkte (x,y,z) mit allen Vorzeichen von x und y; "t" vertauscht x, y und kehrt z um
    local L, seen = {}, {}
    for _, q in ipairs(list) do
      for _, sx in ipairs({ 1, -1 }) do for _, sy in ipairs({ 1, -1 }) do
        local p = { sx * q[1], sy * q[2], q[3] }
        for s = 0, q.t and 1 or 0 do
          if s == 1 then p = { p[2], p[1], -p[3] } end
          local k = string.format("%.9f;%.9f;%.9f", p[1] + 0, p[2] + 0, p[3] + 0):gsub("%-0%.0+;", "0.000000000;")
          if not seen[k] then seen[k] = true; L[#L + 1] = M(p[1], p[2], p[3]) end
        end
      end end
    end
    return L
  end
  -- Stapel: Ring n mit Hoehe 0, dazwischen Prisma (h=1), Antiprisma oder nichts
  local J = {}
  for i, n in ipairs({ 4, 5 }) do J[i] = function() return pyr(ring({}, n, 0), n, 0, 1) end end
  for i, n in ipairs({ 3, 4, 5 }) do
    J[2 + i] = function() return cup(ring({}, 2 * n, 0), n, 0, 1, 0) end                 -- Kuppel
    J[6 + i] = function() return pyr(ring(ring({}, n, 0), n, 1), n, 1, 1) end           -- verlaengerte Pyramide
    J[13 + i] = function() return pyr(pyr(ring(ring({}, n, 0), n, 1), n, 1, 1), n, 0, -1) end
    J[17 + i] = function() return cup(ring(ring({}, 2 * n, 0), 2 * n, 1), n, 1, 1, 0) end
    J[21 + i] = function() local h = hanti(2 * n)
      return cup(ring(ring({}, 2 * n, -h, pi / (2 * n)), 2 * n, 0), n, 0, 1, 0) end
  end
  for i, n in ipairs({ 3, 5 }) do J[11 + i] = function() return pyr(pyr(ring({}, n, 0), n, 0, 1), n, 0, -1) end end
  J[6] = function() return rot(ring({}, 10, 0), 0, 1, 0) end
  for i, n in ipairs({ 4, 5 }) do
    J[9 + i] = function() local h = hanti(n) return pyr(ring(ring({}, n, 0), n, h, pi / n), n, h, 1) end
  end
  J[17] = function() local h = hanti(4) return pyr(pyr(ring(ring({}, 4, 0), 4, h, pi / 4), 4, h, 1), 4, 0, -1) end
  J[21] = function() return rot(ring(ring({}, 10, 0), 10, 1), 1, 1, 0) end
  J[25] = function() return rot(ring(ring({}, 10, -hanti(10), pi / 10), 10, 0), 0, 1, 0) end
  J[26] = function()
    local h = sqrt(3) / 2
    return { M(.5, .5, 0), M(-.5, .5, 0), M(.5, -.5, 0), M(-.5, -.5, 0), M(.5, 0, h), M(-.5, 0, h), M(0, .5, -h), M(0, -.5, -h) }
  end
  J[27] = function() return cup(cup(ring({}, 6, 0), 3, 0, 1, 0), 3, 0, -1, 0) end
  for i, n in ipairs({ 4, 5 }) do for g = 0, 1 do
    J[26 + 2 * i + g] = function() return cup(cup(ring({}, 2 * n, 0), n, 0, 1, 0), n, 0, -1, g * pi / n) end
  end end
  for g = 0, 1 do
    J[32 + g] = function() return rot(cup(ring({}, 10, 0), 5, 0, 1, 0), 0, -1, g * pi / 5) end
    J[35 + g] = function() return cup(cup(ring(ring({}, 6, 0), 6, 1), 3, 1, 1, 0), 3, 0, -1, g * pi / 3) end
    J[38 + g] = function() return cup(cup(ring(ring({}, 10, 0), 10, 1), 5, 1, 1, 0), 5, 0, -1, g * pi / 5) end
    J[40 + g] = function() return rot(cup(ring(ring({}, 10, 0), 10, 1), 5, 1, 1, 0), 0, -1, g * pi / 5) end
    J[42 + g] = function() return rot(rot(ring(ring({}, 10, 0), 10, 1), 1, 1, 0), 0, -1, g * pi / 5) end
  end
  J[34] = function() return rot(rot(ring({}, 10, 0), 0, 1, 0), 0, -1, 0) end
  J[37] = function() return cup(cup(ring(ring({}, 8, 0), 8, 1), 4, 1, 1, 0), 4, 0, -1, pi / 4) end
  for i, n in ipairs({ 3, 4, 5 }) do
    J[43 + i] = function() local h, w = hanti(2 * n), pi / (2 * n)
      return cup(cup(ring(ring({}, 2 * n, 0), 2 * n, h, w), n, h, 1, w), n, 0, -1, 0) end
  end
  J[47] = function() local h, w = hanti(10), pi / 10
    return rot(cup(ring(ring({}, 10, 0), 10, h, w), 5, h, 1, w), 0, -1, 0) end
  J[48] = function() local h, w = hanti(10), pi / 10
    return rot(rot(ring(ring({}, 10, 0), 10, h, w), h, 1, w), 0, -1, 0) end
  local function prismaug(n, list)
    return function()
      local P = CSG.hull(ring(ring({}, n, 0), n, 1))
      local F = faces(P, 4)
      table.sort(F, function(a, b)
        local p, q = centroid(pts(P, a)), centroid(pts(P, b))
        return math.atan(p.y, p.x) < math.atan(q.y, q.x)
      end)
      local L = copy(P.vertices)
      for _, k in ipairs(list) do augment(L, P, F[k]) end
      return L
    end
  end
  J[49], J[50], J[51] = prismaug(3, { 1 }), prismaug(3, { 1, 2 }), prismaug(3, { 1, 2, 3 })
  J[52], J[53] = prismaug(5, { 1 }), prismaug(5, { 1, 3 })
  J[54], J[55], J[56], J[57] = prismaug(6, { 1 }), prismaug(6, { 1, 4 }), prismaug(6, { 1, 3 }), prismaug(6, { 1, 3, 5 })
  for i, how in ipairs({ "one", "para", "meta", "tri" }) do
    J[57 + i] = function() local P = base("dodecahedron") return augmented(P, P.facets, how, 64) end
    J[67 + i] = function(t) local P = base("truncated dodecahedron") return augmented(P, faces(P, 10), how, 64, t) end
  end
  local function dimico(n)
    -- n nicht benachbarte Ecken des Ikosaeders entfernen (nicht gegenueber)
    local P = base("icosahedron")
    local del = { 1 }
    for i = 2, #P.vertices do
      local ok = #del < n
      for _, k in ipairs(del) do
        local d = norm(sub(P.vertices[i], P.vertices[k]))
        if d < 1.1 or d > 1.8 then ok = false end
      end
      if ok then del[#del + 1] = i end
    end
    local x, L = {}, {}
    for _, k in ipairs(del) do x[k] = true end
    for i, p in ipairs(P.vertices) do if not x[i] then L[#L + 1] = p end end
    return L
  end
  J[62] = function() return dimico(2) end
  J[63] = function() return dimico(3) end
  J[64] = function()
    local P = CSG.hull(dimico(3))
    -- Dreieck, das an drei Fuenfecke grenzt
    for _, f in ipairs(faces(P, 3)) do
      local n = 0
      for _, g in ipairs(faces(P, 5)) do
        local c = 0
        for _, a in ipairs(f) do for _, b in ipairs(g) do if a == b then c = c + 1 end end end
        if c == 2 then n = n + 1 end
      end
      if n == 3 then return augment(copy(P.vertices), P, f) end
    end
  end
  J[65] = function(t) local P = base("truncated tetrahedron") return augmented(P, faces(P, 6), "one", 0, t) end
  J[66] = function(t) local P = base("truncated cube") return augmented(P, faces(P, 8), "one", 0, t) end
  J[67] = function(t) local P = base("truncated cube") return augmented(P, faces(P, 8), "para", 0, t) end
  -- Rhombenikosidodekaeder-Familie: {gedreht, entfernt, Lage}
  local rids = { [72] = { 1, 0, "one" }, [73] = { 2, 0, "para" }, [74] = { 2, 0, "meta" }, [75] = { 3, 0, "tri" },
    [76] = { 0, 1, "one" }, [77] = { 1, 1, "para" }, [78] = { 1, 1, "meta" }, [79] = { 2, 1, "tri" },
    [80] = { 0, 2, "para" }, [81] = { 0, 2, "meta" }, [82] = { 1, 2, "tri" }, [83] = { 0, 3, "tri" } }
  for k, q in pairs(rids) do
    J[k] = function()
      local P = base("rhombicosidodecahedron")
      local cap = choose(P, faces(P, 5), q[3], 64)
      local C = centroid(P.vertices)
      local top, L = {}, {}
      for i, f in ipairs(cap) do for _, m in ipairs(f) do top[m] = i end end
      for m, p in ipairs(P.vertices) do
        local i = top[m]
        if not i then L[#L + 1] = p
        elseif i <= q[1] then
          L[#L + 1] = add(C, S.rotaxis(sub(p, C), unit(sub(centroid(pts(P, cap[i])), C)), pi / 5))
        end
      end
      return L
    end
  end
  -- die letzten neun: Lage aus Kantenlaenge 1 und Symmetrie numerisch bestimmt
  J[84] = function() return xyz({ { .5, 0, .783930924232564, t = 1 }, { 0, .644584273224155, .20556156585326, t = 1 } }) end
  J[85] = function()
    local L, r = {}, 1.213205545866313
    ring(L, 4, .676868509031356, 0); ring(L, 4, -.676868509031356, pi / 4)
    ring(L, 4, .18560702128218, pi / 4, r); return ring(L, 4, -.18560702128218, 0, r)
  end
  local j86 = { { 0, .5, .522356928683638 }, { .852726942846417, .5, 0 }, { 0, .789427626660872, -.434842971507254 }, { .5, 0, -.790938495579916 } }
  J[86] = function() return xyz(j86) end
  J[87] = function()
    local P = CSG.hull(xyz(j86))
    return augment(copy(P.vertices), P, faces(P, 4)[1])
  end
  J[88] = function() return xyz({ { 0, .5, .803997012528282 }, { .594633335632639, .5, 0 }, { 0, 1.283102338831269, .182104154459469 },
    { .5, 0, -.860839434381953 }, { 0, .854743082488965, -.721504360056562 } }) end
  J[89] = function() return xyz({ { .5, .5, .9762060878207 }, { .716844815713457, .5, 0 }, { 0, 1.101296042047278, .352954076337161 },
    { .5, 0, -.838438027464283 }, { 0, .835659071722367, -.611119053667302 } }) end
  J[90] = function() return xyz({ { .5, 0, 1.104437942079934, t = 1 }, { .5, .767131113983462, .462947603915365, t = 1 },
    { 1.12648314707898, 0, .32500297594997, t = 1 } }) end
  J[91] = function() return xyz({ { phi / 2, .5, .5 }, { phi / 2, .5, -.5 }, { .5, 0, phi ^ 2 / 2 }, { .5, 0, -phi ^ 2 / 2 }, { 0, phi / 2, 0 } }) end
  J[92] = function()
    -- oberer Teil des Ikosidodekaeders um eine Dreiecksachse, darunter ein Sechseck
    local P = base("icosidodecahedron")
    local n = unit(centroid(pts(P, faces(P, 3)[1])))
    local L, H = {}, {}
    for _, p in ipairs(P.vertices) do H[#H + 1] = { dot(p, n), p } end
    table.sort(H, function(a, b) return a[1] > b[1] end)
    for i = 1, 12 do L[i] = H[i][2] end
    local z = H[5][1]
    local q, e
    for i = 4, 9 do for j = i + 1, 9 do
      local d = sub(H[i][2], H[j][2])
      if not e and math.abs(norm(d) - 1) < 1e-6 then e, q = d, mul(0.5, add(H[i][2], H[j][2])) end
    end end
    local m = sub(q, mul(z, n))
    local rho = norm(m)
    local h = z - sqrt(1 - (rho - sqrt(3) / 2) ^ 2)
    for k = 0, 5 do L[#L + 1] = add(mul(h, n), S.rotaxis(unit(m), n, pi / 6 + k * pi / 3)) end
    return L
  end
  S.johnson = J
  S.johnsonnames = { "square pyramid", "pentagonal pyramid", "triangular cupola", "square cupola", "pentagonal cupola",
    "pentagonal rotunda", "elongated triangular pyramid", "elongated square pyramid", "elongated pentagonal pyramid",
    "gyroelongated square pyramid", "gyroelongated pentagonal pyramid", "triangular bipyramid", "pentagonal bipyramid",
    "elongated triangular bipyramid", "elongated square bipyramid", "elongated pentagonal bipyramid",
    "gyroelongated square bipyramid", "elongated triangular cupola", "elongated square cupola", "elongated pentagonal cupola",
    "elongated pentagonal rotunda", "gyroelongated triangular cupola", "gyroelongated square cupola",
    "gyroelongated pentagonal cupola", "gyroelongated pentagonal rotunda", "gyrobifastigium", "triangular orthobicupola",
    "square orthobicupola", "square gyrobicupola", "pentagonal orthobicupola", "pentagonal gyrobicupola",
    "pentagonal orthocupolarotunda", "pentagonal gyrocupolarotunda", "pentagonal orthobirotunda",
    "elongated triangular orthobicupola", "elongated triangular gyrobicupola", "elongated square gyrobicupola",
    "elongated pentagonal orthobicupola", "elongated pentagonal gyrobicupola", "elongated pentagonal orthocupolarotunda",
    "elongated pentagonal gyrocupolarotunda", "elongated pentagonal orthobirotunda", "elongated pentagonal gyrobirotunda",
    "gyroelongated triangular bicupola", "gyroelongated square bicupola", "gyroelongated pentagonal bicupola",
    "gyroelongated pentagonal cupolarotunda", "gyroelongated pentagonal birotunda", "augmented triangular prism",
    "biaugmented triangular prism", "triaugmented triangular prism", "augmented pentagonal prism", "biaugmented pentagonal prism",
    "augmented hexagonal prism", "parabiaugmented hexagonal prism", "metabiaugmented hexagonal prism",
    "triaugmented hexagonal prism", "augmented dodecahedron", "parabiaugmented dodecahedron", "metabiaugmented dodecahedron",
    "triaugmented dodecahedron", "metabidiminished icosahedron", "tridiminished icosahedron",
    "augmented tridiminished icosahedron", "augmented truncated tetrahedron", "augmented truncated cube",
    "biaugmented truncated cube", "augmented truncated dodecahedron", "parabiaugmented truncated dodecahedron",
    "metabiaugmented truncated dodecahedron", "triaugmented truncated dodecahedron", "gyrate rhombicosidodecahedron",
    "parabigyrate rhombicosidodecahedron", "metabigyrate rhombicosidodecahedron", "trigyrate rhombicosidodecahedron",
    "diminished rhombicosidodecahedron", "paragyrate diminished rhombicosidodecahedron",
    "metagyrate diminished rhombicosidodecahedron", "bigyrate diminished rhombicosidodecahedron",
    "parabidiminished rhombicosidodecahedron", "metabidiminished rhombicosidodecahedron",
    "gyrate bidiminished rhombicosidodecahedron", "tridiminished rhombicosidodecahedron", "snub disphenoid",
    "snub square antiprism", "sphenocorona", "augmented sphenocorona", "sphenomegacorona", "hebesphenomegacorona",
    "disphenocingulum", "bilunabirotunda", "triangular hebesphenorotunda" }
  function S.johnsonsolid(k)
    if not J[k] then error("Johnson solid J" .. tostring(k) .. ": number must be 1 to 92") end
    local P = CSG.hull(J[k](0))
    if not regular(P) then P = CSG.hull(J[k](1)) end
    return P
  end
  local function johnson(k, o)
    local P = S.johnsonsolid(k)
    local a = num(o.a, 1.4)
    local C = centroid(P.vertices)
    return map(P, function(p) return mul(a, sub(p, C)) end)
  end
  S.addkind("johnson", function(o, info) return johnson(floor(num(o.number, num(o.n, 1))), o), info end)
  for k, name in ipairs(S.johnsonnames) do
    S.addkind({ "j" .. k, name }, function(o, info) return johnson(k, o), info end)
  end

  ----------------------------------------------------------------------------
  -- Catalanische Koerper: Duale der archimedischen
  ----------------------------------------------------------------------------
  for name, k in pairs({
    ["triakis tetrahedron"] = "truncated tetrahedron", ["rhombic dodecahedron"] = "cuboctahedron",
    ["triakis octahedron"] = "truncated cube", ["tetrakis hexahedron"] = "truncated octahedron",
    ["deltoidal icositetrahedron"] = "rhombicuboctahedron", ["disdyakis dodecahedron"] = "truncated cuboctahedron",
    ["pentagonal icositetrahedron"] = "snub cube", ["rhombic triacontahedron"] = "icosidodecahedron",
    ["triakis icosahedron"] = "truncated dodecahedron", ["pentakis dodecahedron"] = "truncated icosahedron",
    ["deltoidal hexecontahedron"] = "rhombicosidodecahedron", ["disdyakis triacontahedron"] = "truncated icosidodecahedron",
    ["pentagonal hexecontahedron"] = "snub dodecahedron" }) do
    S.addkind(name, function(o, info) return sized(S.dual(make(k, "a=1")), o), info end)
  end
  S.addkind({ "rhombendodekaeder" }, function(o, info) return S.build("rhombic dodecahedron", o) end)
  S.addkind({ "rhombentriakontaeder" }, function(o, info) return S.build("rhombic triacontahedron", o) end)

  ----------------------------------------------------------------------------
  -- Sternkoerper; jede Flaeche merkt sich, zu welcher grossen Flaeche sie gehoert
  ----------------------------------------------------------------------------
  local palette = { "solidcolor!65!white", "orange!85!yellow", "green!55!black!65!white", "red!65!white", "violet!55!white",
    "yellow!85!orange", "cyan!55!white", "brown!65!white", "magenta!45!white", "black!35", "teal!60!white", "blue!45!white" }
  S.palette = palette
  -- Faerbung nach Teilen: gleiche Ebene = gleiche Farbe
  local function planetags(P)
    local seen, n = {}, 0
    P.tag = {}
    for i, f in ipairs(P.facets) do
      local Q = pts(P, f)
      local m = unit(newell(Q))
      local d = dot(m, Q[1])
      local t
      for _, s in ipairs(seen) do if norm(sub(s.n, m)) < 1e-5 and math.abs(s.d - d) < 1e-5 then t = s.t end end
      if not t then n = n + 1; t = { fill = palette[(n - 1) % #palette + 1], part = n }; seen[#seen + 1] = { n = m, d = d, t = t } end
      P.tag[i] = t
    end
    return P
  end
  local function star(P, o, info)
    info.star = true
    return sized(planetags(P), o), info
  end
  S.addkind({ "small stellated dodecahedron", "kleines sterndodekaeder" }, function(o, info)
    local r5 = R(5)
    return star(S.kis(make("dodecahedron", "a=1"), sqrt(phi ^ 2 - r5 ^ 2)), o, info)
  end)
  S.addkind({ "great stellated dodecahedron", "grosses sterndodekaeder", "großes sterndodekaeder" }, function(o, info)
    return star(S.kis(make("icosahedron", "a=1"), sqrt(phi ^ 2 - 1 / 3)), o, info)
  end)
  S.addkind({ "great dodecahedron", "grosses dodekaeder", "großes dodekaeder" }, function(o, info)
    return star(S.kis(make("icosahedron", "a=1"), -sqrt(1 / phi ^ 2 - 1 / 3)), o, info)
  end)
  local function byangle(P, d, n)
    -- alle n-Ecke (n = 3) aus Ecken mit Abstand d
    local F, V = {}, P.vertices
    local function near(i, j) return math.abs(norm(sub(V[i], V[j])) - d) < 1e-6 end
    for i = 1, #V do for j = i + 1, #V do if near(i, j) then
      for k = j + 1, #V do if near(i, k) and near(j, k) then F[#F + 1] = { i, j, k } end end
    end end end
    return { vertices = V, facets = F }
  end
  S.addkind({ "great icosahedron", "grosses ikosaeder", "großes ikosaeder" }, function(o, info)
    local P = byangle(make("icosahedron", "a=1"), phi)
    S.orient_outward(P)
    return star(CSG.outer(P, M(0, 0, 0)), o, info)
  end)

  ----------------------------------------------------------------------------
  -- Durchdringungen mehrerer Koerper um denselben Mittelpunkt (jeder Teil eine Farbe)
  ----------------------------------------------------------------------------
  local function compound(list, o, info)
    local A = { vertices = {}, facets = {} }
    local part = {}
    for i, P in ipairs(list) do
      local b = #A.vertices
      for _, p in ipairs(P.vertices) do A.vertices[#A.vertices + 1] = p end
      for _, f in ipairs(P.facets) do
        local g = {}
        for k, x in ipairs(f) do g[k] = x + b end
        A.facets[#A.facets + 1] = g; part[#A.facets] = i
      end
    end
    local Q = CSG.outer(A, M(0, 0, 0))
    local tags = {}
    for i = 1, #list do tags[i] = { fill = palette[(i - 1) % #palette + 1], part = i } end
    Q.tag = {}
    for f, k in ipairs(Q.face) do Q.tag[f] = tags[part[k]] end
    info.star = true
    return sized(Q, o), info
  end
  local axis5 = { x = 0, y = 1, z = phi }
  local function turned(P, k)
    local Q = S.copypoly(P)
    return map(Q, function(p) return S.rotaxis(p, axis5, 2 * pi * k / 5) end)
  end
  local function tetra(s)
    local P = { vertices = { M(s, s, s), M(s, -s, -s), M(-s, s, -s), M(-s, -s, s) }, facets = { { 1, 2, 3 }, { 1, 3, 4 }, { 1, 4, 2 }, { 2, 4, 3 } } }
    return S.orient_outward(P, M(0, 0, 0))
  end
  local function cubec() return make("cube", "a=2,center") end
  local function octac(r) return make("octahedron", "a=" .. r * sqrt(2)) end
  local function five(f) local L = {} for k = 0, 4 do L[#L + 1] = turned(f(), k) end return L end
  S.addkind({ "stella octangula", "stellated octahedron", "two tetrahedra" }, function(o, info)
    return compound({ tetra(1), tetra(-1) }, o, info) end)
  S.addkind({ "five tetrahedra", "fuenf tetraeder", "fünf tetraeder" }, function(o, info)
    return compound(five(function() return tetra(1) end), o, info) end)
  S.addkind({ "ten tetrahedra", "zehn tetraeder" }, function(o, info)
    local L = five(function() return tetra(1) end)
    for _, P in ipairs(five(function() return tetra(-1) end)) do L[#L + 1] = P end
    return compound(L, o, info) end)
  S.addkind({ "five cubes", "fuenf wuerfel", "fünf würfel" }, function(o, info) return compound(five(cubec), o, info) end)
  S.addkind({ "five octahedra", "fuenf oktaeder", "fünf oktaeder" }, function(o, info)
    return compound(five(function() return octac(2) end), o, info) end)
  S.addkind({ "cube and octahedron" }, function(o, info) return compound({ cubec(), octac(2) }, o, info) end)
  S.addkind({ "dodecahedron and icosahedron" }, function(o, info)
    local P = make("dodecahedron", "a=1")
    return compound({ P, S.dual(P) }, o, info) end)

  ----------------------------------------------------------------------------
  -- Zonoeder: Minkowski-Summe von Strecken
  ----------------------------------------------------------------------------
  function S.zonohedron(G)
    local L = { M(0, 0, 0) }
    for _, g in ipairs(G) do
      local N = {}
      for _, p in ipairs(L) do N[#N + 1] = add(p, mul(0.5, g)); N[#N + 1] = sub(p, mul(0.5, g)) end
      -- innere Punkte frueh verwerfen
      if #N > 200 then N = CSG.hull(N).vertices end
      L = N
    end
    return CSG.hull(L)
  end
  local function vecs(s)
    local G = {}
    for _, it in ipairs(splitlist(strip(s))) do local l = numlist(it); G[#G + 1] = M(l[1] or 0, l[2] or 0, l[3] or 0) end
    return G
  end
  S.addkind({ "zonohedron", "zonoeder" }, function(o, info)
    local P = S.zonohedron(vecs(o.vectors or "{1,0,0},{0,1,0},{0,0,1},{1,1,1}"))
    if o.r then P = sized(P, o) end
    return P, info
  end)
  S.addkind({ "polar zonohedron", "polares zonoeder" }, function(o, info)
    local n, G = floor(num(o.n, 7)), {}
    local w = num(o.pitch, 35.264) * pi / 180
    for k = 0, n - 1 do G[k + 1] = M(cos(w) * cos(2 * pi * k / n), cos(w) * sin(2 * pi * k / n), sin(w)) end
    return sized(S.zonohedron(G), o), info
  end)
  local function rhombic(list) return function(o, info)
    local G = {}
    for i, k in ipairs(list) do
      G[i] = ({ M(0, 1, phi), M(0, -1, phi), M(1, phi, 0), M(-1, phi, 0), M(phi, 0, 1), M(phi, 0, -1) })[k]
    end
    return sized(S.zonohedron(G), o), info end
  end
  S.addkind({ "rhombic icosahedron", "rhombenikosaeder" }, rhombic({ 1, 2, 3, 4, 5 }))
  S.addkind({ "bilinski dodecahedron", "bilinski-dodekaeder" }, rhombic({ 1, 2, 3, 4 }))
  S.addkind({ "elongated dodecahedron" }, function(o, info)
    return sized(S.zonohedron({ M(1, 1, 1), M(1, -1, 1), M(-1, 1, 1), M(-1, -1, 1), M(0, 0, 2) }), o), info end)
  S.addkind({ "rhombohedron", "rhomboeder" }, function(o, info)
    -- alle Kanten a, Winkel an der Spitze angle
    local a, w = num(o.a, 2), num(o.angle, 70) * pi / 180
    local s = sin(w / 2) * 2 / sqrt(3)
    local G = {}
    for k = 0, 2 do G[k + 1] = M(a * s * cos(2 * pi * k / 3), a * s * sin(2 * pi * k / 3), a * sqrt(1 - s * s)) end
    return S.zonohedron(G), info end)

  ----------------------------------------------------------------------------
  -- Einzelne besondere Koerper
  ----------------------------------------------------------------------------
  S.addkind({ "hull", "convex hull", "konvexe huelle", "konvexe hülle" }, function(o, info)
    return CSG.hull(vecs(o.points or o.vertices or "")), info end)
  S.addkind({ "trapezohedron", "trapezoeder" }, function(o, info)
    return sized(S.dual(make("antiprism", "a=1,n=" .. floor(num(o.n, 5)))), o), info end)
  S.addkind({ "stellated rhombic dodecahedron", "eschers solid" }, function(o, info)
    return sized(S.stellate(make("rhombic dodecahedron", "r=1")), o), info end)
  S.addkind({ "triambic icosahedron", "small triambic icosahedron" }, function(o, info)
    return sized(S.stellate(make("icosahedron", "a=1")), o), info end)
  S.addkind({ "csaszar polyhedron", "császár polyhedron", "csaszar", "császár" }, function(o, info)
    local P = { vertices = {}, facets = { {7,1,6},{1,4,5},{4,6,3},{6,5,2},{5,3,7},{3,2,1},{2,7,4},{7,6,4},{1,5,6},{4,3,5},{6,2,3},{5,7,2},{3,1,7},{2,4,1} } }
    for i, p in ipairs({ {3,-3,0},{-3,3,0},{-3,-3,1},{3,3,1},{-1,-2,3},{1,2,3},{0,0,15} }) do P.vertices[i] = M(p[1], p[2], p[3]) end
    return sized(P, o), info end)
  S.addkind({ "szilassi polyhedron", "szilassi" }, function(o, info)
    local P = { vertices = {}, facets = { {1,2,14,9,8,5},{14,12,10,13,11,9},{2,6,3,4,12,14},{4,5,8,7,10,12},{1,5,4,3,11,13},{3,6,7,8,9,11},{13,10,7,6,2,1} } }
    for i, p in ipairs({ {12,0,12},{-12,0,12},{0,12.6,-12},{0,-12.6,-12},{2,-5,-8},{-2,5,-8},{3.75,3.75,-3},{-3.75,-3.75,-3},
      {4.5,-2.5,2},{-4.5,2.5,2},{7,0,2},{-7,0,2},{7,2.5,2},{-7,-2.5,2} }) do P.vertices[i] = M(p[1], p[2], p[3]) end
    return sized(P, o), info end)
  S.addkind({ "schoenhardt polyhedron", "schönhardt polyhedron" }, function(o, info)
    -- Dreiecksprisma, oben um 30 Grad verdreht, mit einspringenden Kanten
    local r, h, t = num(o.r, 1.4), num(o.h, 2), num(o.twist, 30) * pi / 180
    local V = {}
    for k = 0, 2 do V[k + 1] = M(r * cos(2 * pi * k / 3), r * sin(2 * pi * k / 3), 0) end
    for k = 0, 2 do V[k + 4] = M(r * cos(2 * pi * k / 3 + t), r * sin(2 * pi * k / 3 + t), h) end
    local F = { { 3, 2, 1 }, { 4, 5, 6 } }
    for k = 1, 3 do
      local j = k % 3 + 1
      F[#F + 1] = { k, j, k + 3 }; F[#F + 1] = { j, j + 3, k + 3 }
    end
    return { vertices = V, facets = F }, info end)
  -- Wuerfelgebaeude: heights={{hintere Reihe},...,{vordere Reihe}}, a = Kantenlaenge
  S.addkind({ "cubes", "cube building", "wuerfelgebaeude", "würfelgebäude" }, function(o, info)
    local a = num(o.a, 1)
    local H, rows = {}, splitlist(strip(o.heights or "{2,1},{1,0}"))
    local nx = 0
    for j, r in ipairs(rows) do
      H[#rows + 1 - j] = numlist(r)
      nx = math.max(nx, #H[#rows + 1 - j])
    end
    local function h(i, j) return H[j] and H[j][i] or 0 end
    local F = {}
    local function face(p, q, r, s) F[#F + 1] = { mul(a, p), mul(a, q), mul(a, r), mul(a, s) } end
    local count = 0
    for j = 1, #rows do for i = 1, nx do
      local x, y = i - 1, j - 1
      for k = 0, h(i, j) - 1 do
        count = count + 1
        if k == 0 then face(M(x, y, 0), M(x, y + 1, 0), M(x + 1, y + 1, 0), M(x + 1, y, 0)) end
        if k == h(i, j) - 1 then face(M(x, y, k + 1), M(x + 1, y, k + 1), M(x + 1, y + 1, k + 1), M(x, y + 1, k + 1)) end
        if h(i, j - 1) <= k then face(M(x, y, k), M(x + 1, y, k), M(x + 1, y, k + 1), M(x, y, k + 1)) end
        if h(i, j + 1) <= k then face(M(x + 1, y + 1, k), M(x, y + 1, k), M(x, y + 1, k + 1), M(x + 1, y + 1, k + 1)) end
        if h(i - 1, j) <= k then face(M(x, y + 1, k), M(x, y, k), M(x, y, k + 1), M(x, y + 1, k + 1)) end
        if h(i + 1, j) <= k then face(M(x + 1, y, k), M(x + 1, y + 1, k), M(x + 1, y + 1, k + 1), M(x + 1, y, k + 1)) end
      end
    end end
    info.gridlines = true; info.cubes = count
    return S.facets2poly(F, 1e-7), info
  end)
end
