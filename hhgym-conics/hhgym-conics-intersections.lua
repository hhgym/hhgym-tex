-- hhgym-conics-intersections.lua -- Schnittpunkte, gemeinsame Tangenten, Kegelschnittbueschel
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local sqrt, abs, huge = math.sqrt, math.abs, math.huge
return function(C, H)
C.loadlib("algebra")
local fmt, trim, bool, sty = H.fmt, H.trim, H.bool, H.sty

local common = { name=1, labels=1, clip=1, points=1 }
local function keys(t) for k in pairs(common) do t[k] = 1 end return t end

local function points(name, res, m, letter)
  if not bool(m.points, true) then
    for i, P in ipairs(res) do H.coord(name .. "-" .. i, P) end
    return
  end
  local lab = {}
  if m.labels ~= nil then
    local def = {}
    for i = 1, #res do def[i] = #res == 1 and "$" .. letter .. "$" or ("$" .. letter .. "_{" .. i .. "}$") end
    lab = H.labels(m.labels, def)
  end
  for i, P in ipairs(res) do
    H.coord(name .. "-" .. i, P)
    H.dot2(sty("conic intersection", H.showopt(m.points) or ""), P, lab[i], "above right", #res == 1 and letter or letter .. i)
  end
end

-- \conicLine[..]{K}{(A)(B)}: Gerade und Kegelschnitt
function C.cmds.line(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "line")
  local E = H.getconic(spec.args[1])
  local P = H.pointlist(spec.args[2])
  if not E or #P < 2 then return end
  local l = H.joinline(P[1], P[2])
  local res, cplx = H.lineconic(l, E)
  table.sort(res, function(a, b)
    local function s(q) return (q[1]-P[1][1])*(P[2][1]-P[1][1]) + (q[2]-P[1][2])*(P[2][2]-P[1][2]) end
    return s(a) < s(b) end)
  local pts = { P[1], P[2] }
  for _, q in ipairs(res) do pts[#pts+1] = q end
  local box = H.clipbox(m.clip)
  H.drawline(sty("conic line", H.passthrough(O, keys({ chord=1 }))), l, box, pts)
  if m.chord and #res == 2 and bool(m.chord, true) then
    H.line(sty("conic chord", H.showopt(m.chord) or ""), res[1], res[2])
    H.coord(name .. "-M", { (res[1][1]+res[2][1])/2, (res[1][2]+res[2][2])/2 })
    H.setvalue(name, "chord", fmt(H.norm(H.sub(res[1], res[2]))))
  end
  points(name, res, m, "P")
  local kind = (#res == 1 and res[1].mult == 2) and "tangent" or (#res == 0 and "passing" or "secant")
  H.setvalue(name, "type", H.typenames[kind][1]); H.setvalue(name, "typ", H.typenames[kind][2])
  H.setvalue(name, "count", #res)
  for i, q in ipairs(res) do H.setvalue(name, "x" .. i, fmt(q[1])); H.setvalue(name, "y" .. i, fmt(q[2])) end
end

local function sorted(res)
  if #res < 3 then
    table.sort(res, function(a, b) return a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]) end)
    return res
  end
  -- Reihenfolge gegen den Uhrzeigersinn um den Schwerpunkt
  local cx, cy = 0, 0
  for _, p in ipairs(res) do cx, cy = cx + p[1]/#res, cy + p[2]/#res end
  table.sort(res, function(a, b)
    return math.atan(a[2]-cy, a[1]-cx) < math.atan(b[2]-cy, b[1]-cx) end)
  return res
end

-- \conicIntersection[..]{K1}{K2}
function C.cmds.intersection(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "S")
  local E1, E2 = H.getconic(spec.args[1]), H.getconic(spec.args[2])
  if not (E1 and E2) then return end
  local res, cplx, inf, same = H.intersect(E1, E2)
  if same then H.warn(name .. ": beide Kegelschnitte sind gleich") end
  sorted(res)
  local box = H.clipbox(m.clip)
  local extra = H.passthrough(O, keys({ chords=1, tangents=1, ["touch points"]=1, ["diagonal triangle"]=1 }))
  -- Verbindungsgeraden der Schnittpunkte = entartete Mitglieder des Bueschels
  local ch = H.showopt(m.chords)
  if ch then
    for i = 1, #res do for j = i+1, #res do
      H.drawline(sty("conic chord line", ch), H.joinline(res[i], res[j]), box, { res[i], res[j] })
    end end
  end
  -- Diagonaldreieck = gemeinsames Polardreieck
  local dt = H.showopt(m["diagonal triangle"])
  if dt and #res == 4 then
    local a, b, c, d = res[1], res[2], res[3], res[4]
    local T = { H.meet(H.joinline(a, b), H.joinline(c, d)), H.meet(H.joinline(b, c), H.joinline(d, a)),
      H.meet(H.joinline(a, c), H.joinline(b, d)) }
    local list = {}
    for i = 1, 3 do if T[i] then list[#list+1] = T[i]; H.coord(name .. "-D" .. i, T[i]) end end
    if #list == 3 then H.path(sty("conic polar triangle", dt), list, true) end
    for _, p in ipairs(list) do H.dot2("conic pole", p) end
  end
  -- gemeinsame Tangenten
  local ts = H.showopt(m.tangents)
  local tl = H.commontangents(E1, E2)
  if ts then
    for i, l in ipairs(tl) do
      local A, B = H.touch(l, E1), H.touch(l, E2)
      H.drawline(sty("conic tangent", ts), l, box, { A, B })
      for k, q in ipairs({ A or false, B or false }) do if q then
        H.coord(name .. "-T" .. i .. (k == 1 and "a" or "b"), q)
        if m["touch points"] and bool(m["touch points"], true) then H.dot2("conic touch point", q) end
      end end
    end
  end
  points(name, res, m, "S")
  H.setvalue(name, "count", #res)
  local mu = {}
  for i, p in ipairs(res) do
    mu[i] = p.mult
    H.setvalue(name, "x" .. i, fmt(p[1])); H.setvalue(name, "y" .. i, fmt(p[2]))
  end
  H.setvalue(name, "multiplicities", table.concat(mu, ","))
  H.setvalue(name, "complex", cplx or 0)
  H.setvalue(name, "infinite", inf or 0)
  H.setvalue(name, "tangents", #tl)
end

-- \conicPencil[..]{K1}{K2}: cos(w) K1 + sin(w) K2
function C.cmds.pencil(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "pencil")
  local E1, E2
  local a1 = trim(spec.args[1])
  if a1:match("^%(") then
    -- vier Grundpunkte: zwei Geradenpaare
    local P = H.pointlist(a1)
    if #P < 4 then H.warn(name .. ": vier Grundpunkte noetig"); return end
    local function pair(a, b, c, d)
      local l, k, Q = H.joinline(a, b), H.joinline(c, d), {}
      for i = 1, 3 do Q[i] = {} for j = 1, 3 do Q[i][j] = (l[i]*k[j] + l[j]*k[i])/2 end end
      return { Q = Q }
    end
    E1, E2 = pair(P[1], P[2], P[3], P[4]), pair(P[2], P[3], P[4], P[1])
  else
    E1, E2 = H.getconic(a1), H.getconic(spec.args[2])
  end
  if not (E1 and E2) then return end
  -- gleiche Groessenordnung der Matrizen
  local function norm(Q) return H.matrix(H.coeffs(Q)) end
  local Q1, Q2 = norm(E1.Q), norm(E2.Q)
  local box = H.clipbox(m.clip)
  local base = sorted((H.intersect(E1, E2)))
  if not box then
    local x1, y1, x2, y2 = huge, huge, -huge, -huge
    local function grow(p, r) x1, y1 = math.min(x1, p[1]-r), math.min(y1, p[2]-r); x2, y2 = math.max(x2, p[1]+r), math.max(y2, p[2]+r) end
    for _, p in ipairs(base) do grow(p, 1.5) end
    for _, E in ipairs({ E1, E2 }) do if E.K then local c, r = H.extent(E.K); grow(c, r) end end
    if x1 == huge then x1, y1, x2, y2 = -3, -3, 3, 3 end
    box = { x1, y1, x2, y2 }
  end
  local style = sty("conic pencil", H.passthrough(O, keys({ n=1, angles=1, lambda=1, through=1,
    degenerate=1, ["base points"]=1, ["through style"]=1, register=1, members=1 })))
  local list = {}
  if m.angles then for _, w in ipairs(H.numlist(m.angles)) do list[#list+1] = w end
  elseif m.lambda then for _, x in ipairs(H.numlist(m.lambda)) do list[#list+1] = math.deg(math.atan(x)) end
  elseif bool(m.members, true) then
    local n = math.floor(H.num(m.n, 12))
    for i = 0, n-1 do list[#list+1] = 180*i/n end
  end
  local function member(w) local Q = H.combine(Q1, Q2, w) return H.entry(H.coeffs(Q)) end
  for i, w in ipairs(list) do
    local E = member(w)
    if E.why ~= "imaginary" then H.drawentry(style, E, box) end
    if m.register then H.register(name .. "-" .. i, E.K or E.Q) end
  end
  -- entartete Mitglieder
  local deg = H.degenerate(Q1, Q2)
  local ds = H.showopt(m.degenerate)
  local nd = 0
  for i, d in ipairs(deg) do
    local L = H.split(d.Q)
    if L then nd = nd + 1 end
    if ds then for _, l in ipairs(L or {}) do H.drawline(sty("conic pencil degenerate", ds), l, box) end end
    H.setvalue(name, "degenerate " .. i, fmt(d.w))
  end
  H.setvalue(name, "degenerate", nd)
  -- Mitglied durch einen Punkt
  if m.through then
    for i, P in ipairs(H.pointlist(m.through)) do
      local v = { P[1], P[2], 1 }
      local w = math.deg(math.atan(-H.dot(v, H.matvec(Q1, v)), H.dot(v, H.matvec(Q2, v))))
      local E = member(w)
      H.drawentry(sty("conic pencil member", m["through style"] or ""), E, box)
      H.dot2("conic point", P)
      H.register(name .. "-through" .. i, E.K or E.Q)
      if E.K then H.setconic(name .. "-through" .. i, E.K) end
    end
  end
  local bs = H.showopt(m["base points"] == nil and true or m["base points"])
  for i, p in ipairs(base) do
    H.coord(name .. "-B" .. i, p)
    if bs then H.dot2(sty("conic intersection", bs), p) end
  end
  H.setvalue(name, "base points", #base)
end
end
