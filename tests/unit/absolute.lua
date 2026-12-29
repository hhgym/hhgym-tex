local T = ...
local B, E = T.load("absolute"), T.load("expression")
local XY = { "x", "y" }
local function sol(eqs, soll, o, names)
  local L, err = B.solve(eqs, names or XY, o)
  T.eq(L and B.tex(L, names or XY, o) or err, soll, table.concat(eqs, "; "))
end
sol({ "|x|+y=3", "x-y=1" }, "x=2,\\; y=1")
sol({ "|x|+|y|=2", "x+2y=1" }, "x=-1,\\; y=1\\;\\text{oder}\\;x=\\frac{5}{3},\\; y=-\\frac{1}{3}")
sol({ "|x|+|y|=1", "x+y=1" }, "x=1-t,\\; y=t\\;\\text{mit}\\; 0\\leq t\\leq 1")
sol({ "|x|+1=0", "y=1" }, "\\text{no solution}", { lang = "en" })
sol({ "|x+y|=x+y" }, "x=t,\\; y=s\\;\\text{mit}\\; s+t\\geq 0")
sol({ "|x-1|+|x+2|=k" }, "\\left\\{\\begin{array}{@{}l@{\\quad}l@{}}-2\\leq x\\leq 1 & \\text{für }k=3\\\\[2pt]x=-\\frac{1}{2}k-\\frac{1}{2}\\;\\text{oder}\\;x=\\frac{1}{2}k-\\frac{1}{2} & \\text{für }k>3\\\\[2pt]\\text{keine Lösung} & \\text{für }k<3\\end{array}\\right.", nil, { "x" })
sol({ "|x|=a" }, "\\left\\{\\begin{array}{@{}l@{\\quad}l@{}}x=-a\\;\\text{oder}\\;x=a & \\text{für }a>0\\end{array}\\right.", { positive = { "a" } }, { "x" })
T.ok(B.applies({ "|x|=1", "y=2" }, XY)) T.ok(not B.applies({ "|k|x=1", "y=2" }, XY))
T.fails(function() return B.solve({ "x|x|=1", "y=1" }, XY) end) T.fails(function() return B.solve({ "x|y|=1", "y=1" }, XY) end)
-- Probe ohne Umweg ueber die Faelle: jeder Punkt der Loesung erfuellt das System, und auf einem Gitter fehlt keiner.
-- Bei zwei Gleichungen liegt jede Loesung in einer Zelle der Vorzeichen; dort wird mit Cramer nachgerechnet.
local function rows(eqs, env)
  local R = {}
  for i, s in ipairs(eqs) do
    local l, r = s:match("^(.-)=(.*)$")
    l, r = E.new(l), E.new(r)
    R[i] = function(x, y) local e = setmetatable({ x = x, y = y }, { __index = env }) return E.value(l, e) - E.value(r, e) end
  end
  return R
end
local function brute(R, starts)                 -- Newton mit Differenzen von vielen Stellen aus, stueckweise linear: endet nach wenigen Schritten
  local out = {}
  for _, p in ipairs(starts) do
    local x, y = p[1], p[2]
    for _ = 1, 12 do
      local h = 1e-6
      local f, g = R[1](x, y), R[2](x, y)
      if f ~= f or g ~= g then break end
      if math.abs(f) + math.abs(g) < 1e-8 then
        out[#out + 1] = { x, y }
        break
      end
      local a, b = (R[1](x + h, y) - R[1](x - h, y)) / 2 / h, (R[1](x, y + h) - R[1](x, y - h)) / 2 / h
      local c, d = (R[2](x + h, y) - R[2](x - h, y)) / 2 / h, (R[2](x, y + h) - R[2](x, y - h)) / 2 / h
      local D = a * d - b * c
      if math.abs(D) < 1e-5 then break end
      x, y = x - (f * d - b * g) / D, y - (a * g - f * c) / D
    end
  end
  return out
end
local starts = {}
for i = -6, 6 do for j = -6, 6 do starts[#starts + 1] = { i * 1.37 + 0.11, j * 1.21 - 0.07 } end end
local function inside(set, k) for _, s in ipairs(set) do
  local a, b = s.a and E.value(s.a.t) or -math.huge, s.b and E.value(s.b.t) or math.huge
  if k > a + 1e-12 and k < b - 1e-12 or math.abs(k - a) < 1e-12 and s.ca or math.abs(k - b) < 1e-12 and s.cb then return true end
end return false end
local function fits(d, env) local v = d.t and E.value(d.t, env) or E.value(d.left, env) - E.value(d.right, env)
  return d.rel == ">" and v > 1e-9 or d.rel == ">=" and v > -1e-9 or d.rel == "==" and math.abs(v) < 1e-9 or d.rel == "~=" and math.abs(v) > 1e-9 end
local function probe(eqs, env)
  env = env or {}
  local name = table.concat(eqs, "; ")
  for k, v in pairs(env) do name = name .. " " .. k .. "=" .. v end
  local L, err = B.solve(eqs, XY)
  if not L then T.ok(false, name .. ": " .. err) return end
  local list, hits = {}, 0
  if L.list then for _, R in ipairs(L.list) do
    local good = true
    for _, d in ipairs(R.conditions) do if #R.basis == 0 then good = good and fits(d, env) end end
    if good and #R.basis == 0 then list[#list + 1] = R end
  end else for _, c in ipairs(L.cases) do if not c.set or inside(c.set, env[L.parameter]) then hits = hits + 1 list = c.solutions end end T.eq(hits, 1, name .. " genau ein Fall") end
  local R = rows(eqs, env)
  local bad
  local lines = false
  for _, s in ipairs(list) do
    if #s.basis > 1 then return end
    lines = lines or #s.basis == 1
    local x, y = E.value(s.x[1], env), E.value(s.x[2], env)
    local P = { { x, y } }
    if s.basis[1] then
      local a, b = s.lo and E.value(s.lo, env), s.hi and E.value(s.hi, env)
      a, b = a or (b or 5) - 5, b or (a or -5) + 5
      T.ok(a < b, name .. " Strecke")
      for i, f in ipairs { 0, 0.3, 0.8, 1 } do local t = a + f * (b - a) P[i] = { x + t * E.value(s.basis[1][1], env), y + t * E.value(s.basis[1][2], env) } end
    end
    for _, p in ipairs(P) do for _, f in ipairs(R) do if not (math.abs(f(p[1], p[2])) < 1e-8) then bad = bad or ("falsch (" .. p[1] .. ", " .. p[2] .. ")") end end end
  end
  if #R == 2 then for _, p in ipairs(brute(R, starts)) do
    local found = false
    for _, s in ipairs(list) do
      local x, y = p[1] - E.value(s.x[1], env), p[2] - E.value(s.x[2], env)
      if s.basis[1] then
        local u, v = E.value(s.basis[1][1], env), E.value(s.basis[1][2], env)
        local t = (x * u + y * v) / (u * u + v * v)
        found = found or math.abs(x * v - y * u) < 1e-6 and (not s.lo or t > E.value(s.lo, env) - 1e-6) and (not s.hi or t < E.value(s.hi, env) + 1e-6)
      else found = found or math.abs(x) + math.abs(y) < 1e-6 end
    end
    if not found then bad = bad or ("fehlt (" .. p[1] .. ", " .. p[2] .. ")") end
  end end
  T.eq(bad, nil, name)
end
for _, q in ipairs { { "|x|+y=3", "x-y=1" }, { "|x-1|+|y+2|=4", "x-2y=3" }, { "||x|-2|+y=3", "|y|=2" }, { "|x+y|=3", "|x-y|=1" }, { "|2x-y|+x=5", "|x|-|y|=1" }, { "3|x|-2|y-1|=1", "|x+y|=4" }, { "|x|+|y|=1" } } do probe(q) end
for _, q in ipairs { { "|x|+y=k", "x-y=1" }, { "|x|+|y|=k", "x+y=1" }, { "|x|+k y=1", "x+y=2" }, { "|x-k|+y=2", "x+|y|=1" }, { "|x+y|=k", "|x-y|=2" }, { "k|x|+y=1", "x-|y|=k" }, { "|x|=|k|", "y=k|x|" },
  { "|k x-1|=2", "y=x" }, { "|x|+|y|=2", "y=k x+1" }, { "|x|+|y|=k" } } do
  for _, k in ipairs { -3, -1.7, -1, -0.5, 0, 0.3, 0.5, 1, 1.5, 2, 3, 7 } do probe(q, { k = k }) end
end
for _, a in ipairs { -2, 0, 1, 3 } do for _, b in ipairs { -1, 0, 2, 3 } do probe({ "|x|+y=a", "x-y=b" }, { a = a, b = b }) probe({ "|x|+|y|=a", "x+2y=b" }, { a = a, b = b }) end end
