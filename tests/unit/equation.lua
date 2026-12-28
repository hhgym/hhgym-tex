local T = ...
local S, E = T.load("equation"), T.load("expression")
local function sol(s, soll, x, o)            -- soll: Terme mit ; oder all, none, open
  local L, err = S.solve(s, x or "x", o)
  if not L then T.eq(err, soll, s) return end
  T.eq(#L, 1, s .. " Faelle")
  local R = { L[1].kind == "finite" and "" or L[1].kind }
  if L[1].kind == "finite" then
    local W, n = {}, 0
    for w in soll:gmatch("[^;]+") do n = n + 1 W[n] = E.new(w) end
    if o and o.complex then n = 0 for w in soll:gmatch("[^;]+") do n = n + 1 W[n] = E.parse(w, o) end end
    T.eq(#L[1].solutions, n, s .. " Anzahl")
    for _, q in ipairs(L[1].solutions) do local hit = false for _, w in ipairs(W) do hit = hit or q.t and q.t == w end T.ok(hit, s .. ": " .. (q.t and E.text(q.t) or tostring(q.x))) end
  else T.eq(R[1], soll, s) end
end
sol("2x+3=7", "2") sol("x^2-5x+6=0", "2;3") sol("x^2=2", "sqrt(2);-sqrt(2)") sol("x^2+1=0", "none") sol("x^2+1=0", "i;-i", "x", { complex = true }) sol("x^3=8", "2") sol("x^4-5x^2+4=0", "-2;-1;1;2") sol("x=x", "all") sol("x+1=x", "none")
sol("(x-a)(x-b)=0", "a;b") sol("1/x+1/(x+1)=1", "(1+sqrt(5))/2;(1-sqrt(5))/2") sol("(x^2-1)/(x-1)=0", "-1") sol("(x-1)/(x-1)=0", "none")
sol("e^x=5", "ln(5)") sol("e^x=-1", "none") sol("e^(2x)-3e^x+2=0", "0;ln(2)") sol("2^x=8", "3") sol("2^x=3^(x-1)", "ln(3)/(ln(3)-ln(2))") sol("ln(x)=2", "e^2") sol("lg(x)=-2", "1/100") sol("ln(x)+ln(x-1)=ln(6)", "3") sol("log(2,x)=5", "32")
sol("sqrt(x+2)=x", "2") sol("sqrt(x)=-1", "none") sol("sqrt(x+1)+sqrt(x)=3", "16/9") sol("sqrt(x^2)=3", "3;-3") sol("|x-1|=3", "-2;4") sol("|x|=x+2", "-1") sol("|x|=-1", "none")
sol("sin(x)=0", "k pi") sol("sin(x)=1/2", "pi/6+2k pi;5pi/6+2k pi") sol("sin(x)=2", "none") sol("tan(x)=1", "pi/4+k pi") sol("sin(x)=x", "open")
-- Vielfachheit, gerundete Loesungen, ausgenommene Werte
T.eq(S.solve("(x-1)^2(x+2)=0", "x")[1].solutions[2].m, 2)
for _, q in ipairs(S.solve("x^3-3x+1=0", "x")[1].solutions) do T.near(q.x ^ 3 - 3 * q.x + 1, 0, 1e-9) T.eq(q.t, nil) end
T.eq(S.solve("(x^2-1)/(x-1)=x+1", "x")[1].except[1], E.new(1))
-- Parameter: jeder Fall wird mit Zahlen nachgerechnet
local function value(c, env) return c.t and E.value(c.t, env) or E.value(c.left, env) - E.value(c.right, env) end
local function active(C, env)
  for _, c in ipairs(C) do local v = value(c, env) if c.rel == "==" and math.abs(v) > 1e-9 or c.rel == "~=" and math.abs(v) < 1e-9 or c.rel == ">=" and v < -1e-9 or c.rel == ">" and v <= 0 then return false end end
  return true
end
local function case(L, env, text) local hit for _, c in ipairs(L) do if active(c.conditions, env) then T.ok(not hit, text .. " nur ein Fall") hit = c end end T.ok(hit, text .. " Fall fehlt") return hit or { solutions = {}, x = {}, basis = {} } end
local L = S.solve("a x=b", "x")
T.eq(case(L, { a = 2, b = 3 }, "ax=b").kind, "finite") T.eq(case(L, { a = 0, b = 3 }, "ax=b").kind, "none") T.eq(case(L, { a = 0, b = 0 }, "ax=b").kind, "all")
L = S.solve("k x^2+2x+1=0", "x")
for _, k in ipairs { -3, 0, 0.5, 1, 2 } do
  local c, n = case(L, { k = k }, "kx^2+2x+1"), 0
  for _, q in ipairs(c.solutions) do if active(q.conditions or {}, { k = k }) then n = n + 1 local x = E.value(q.t, { k = k }) T.near(k * x * x + 2 * x + 1, 0, 1e-9) end end
  T.eq(n > 0, k <= 1, "Loesbarkeit k=" .. k)
end
-- lineare Systeme
local function check(eqs, names, values)
  local L, N = S.system(eqs, names)
  if not L then T.ok(false, N) return end
  local X, A = T.load("matrix"), T.load("linalg")
  for _, k in ipairs(values) do
    local c = case(L, { k = k }, eqs[1] .. " k=" .. k)
    local sys = {}
    for i, s in ipairs(eqs) do
      sys[i] = {}
      local l, r = s:match("^(.-)=(.*)$")
      local t = E.subst(E.new("(" .. l .. ")-(" .. r .. ")"), { k = E.new(k) })
      for j, v in ipairs(N) do local C, n = E.poly(t, v) sys[i][j] = n == 1 and C[1]:rational() or 0 t = C[0] end
      sys[i][#N + 1] = -t:rational()
    end
    local kind = A.system(sys)
    T.eq(c.kind, kind.kind, eqs[1] .. " Art k=" .. k)
    if c.kind == "unique" then for j in ipairs(N) do T.near(E.value(c.x[j], { k = k }), E.value(E.new(kind.x[j])), 1e-9) end end
    if c.kind == "infinite" then T.eq(#c.basis, #kind.basis) end
  end
end
check({ "x+k y=1", "k x+y=1" }, { "x", "y" }, { -1, 0, 1, 2 }) check({ "k x+y+z=1", "x+k y+z=1", "x+y+k z=1" }, nil, { -2, -1, 0, 1, 3 }) check({ "x+2y=k", "2x+4y=6" }, nil, { 3, 4 })
check({ "x+y+z=2", "x+2y+k z=3", "2x+3y+(k+1)z=k" }, { "x", "y", "z" }, { 0, 1, 5, 6 }) check({ "k x=0" }, { "x" }, { 0, 1 }) check({ "x+y=3", "x-y=1" }, nil, { 0 })
T.eq(S.system { "x y=1" }, nil) T.eq(S.system({ "x^2=1" }, { "x" }), nil)
T.eq(table.concat(S.steps("x^2=5x-6", "x"), " ; "), "x^{2}=5x-6 ; x^{2}-5x+6=0 ; (x-3)(x-2)=0")
T.eq(S.solutiontex(S.solve("x^2-5x+6=0", "x"), "x"), "x_{1}=2,\\; x_{2}=3") T.eq(S.solve("x=1=2", "x"), nil) T.eq(S.solve("x+=2", "x"), nil)
