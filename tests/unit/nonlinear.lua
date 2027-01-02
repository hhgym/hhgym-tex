-- nichtlineare Systeme, Parameter, Formeln umstellen, neue Gleichungstypen
local T = ...
local N, R, S, So, E = T.load("nonlinear"), T.load("rearrange"), T.load("equation"), T.load("solution"), T.load("expression")
local V = { "x", "y" }
local function count(a, b) local r, e = N.solve({ a, b }, V, {}) return r and #r.solutions or e end
T.eq(count("x^2+y^2=25", "x+y=7"), 2) T.eq(count("x y=12", "x^2+y^2=25"), 4) T.eq(count("x^2+y^2=1", "x+y=5"), 0)
T.eq(count("x^2+y=3", "x+y^2=5"), 4)
T.eq(#N.parameter({ "x+k y=1", "k x+y=1" }, V, {}).cases, 3)
T.ok(N.linear({ "x+y=1" }, V, {})) T.ok(not N.linear({ "x y=1" }, V, {}))
local function re(f, x, soll) local r, e = R.steps(f, x, {}) T.ok(r and E.equal(r.t, E.parse(soll)), f .. " nach " .. x .. " " .. tostring(e)) end
re("s=v t", "v", "s/t") re("V=1/3 pi r^2 h", "h", "3V/(pi r^2)") re("1/f=1/b+1/g", "b", "f g/(g-f)")
local function sol(s, n) local L, e = S.solve(s, "x", {}) T.eq(L and #(L[1].solutions or {}) or e, n, s) T.ok(So.equation(s, "x", {}), "Rechenweg " .. s) end
sol("lg(x)+lg(x+3)=1", 1) sol("2^(x+1)=3^x", 1) sol("sqrt(x+2)=x", 1) sol("sqrt(2x+1)-sqrt(x)=1", 2) sol("2^x+2^(-x)=5/2", 2)
sol("log(2,x)+log(2,x-2)=3", 1)
for _, s in ipairs { "sin(x)^2-sin(x)=0", "sin(x)+cos(x)=1", "2cos(x)^2+sin(x)=1", "sin(2x)=cos(x)", "tan(x)=1" } do
  local L = S.solve(s, "x", {})
  T.ok(L and L[1].solutions and #L[1].solutions > 0, s)
  for _, z in ipairs(L[1].solutions) do
    local a, b = s:match("^(.-)=(.*)$")
    local v = E.value(z.t, z.integer and { [z.integer] = 2 } or nil)
    T.near(E.value(E.parse(a), { x = v }), E.value(E.parse(b), { x = v }), 1e-9, s)
  end
end
