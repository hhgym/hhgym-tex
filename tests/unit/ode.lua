local T = ...
local O = T.load("ode")
local function F(_, y) return { y[1] } end
local function osc(_, y) return { y[2], -y[1] } end
for name, m in pairs(O.methods) do
  if not m.symplectic then
    local function err(n) local L = O.run(F, name, 0, { 1 }, 1 / n, n) return math.abs(L[#L].y[1] - math.exp(1)) end
    local e1, e2 = err(20), err(40)
    T.near(math.log(e1 / e2, 2), m.order, 0.35 / m.order, "Ordnung von " .. name)
  else
    local L = O.run(osc, name, 0, { 1, 0 }, 0.01, 628) T.near(L[#L].y[1], math.cos(6.28), 0.02, name)
  end
end
local L = O.run(F, "euler", 0, { 1 }, 0.5, 2) T.near(L[3].y[1], 2.25)
T.near(O.reference(F, 0, { 1 }, 2)(1.5)[1] or 0, math.exp(1.5), 1e-7)
local A = O.adaptive(F, 0, { 1 }, 1, { tol = 1e-5, h = 0.1 }) T.near(A[#A].x, 1, 1e-9) T.near(A[#A].y[1], math.exp(1), 1e-2)
T.near(O.gain("euler", -1, 0), 0) T.near(O.gain("euler", 0, 1), math.sqrt(2)) T.near(O.gain("implicit euler", -1, 0), 0.5)
local _, s = O.shoot(function(_, y) return { y[2], -y[1] } end, 0, math.pi / 2, 0, 1, 0.5, 2, 200) T.near(s, 1, 1e-6, "Schiessverfahren")
