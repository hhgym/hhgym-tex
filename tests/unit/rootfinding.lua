local T = ...
local S = T.load("rootfinding")
local function f(x) return x * x - 2 end
local function df(x) return 2 * x end
local r2 = math.sqrt(2)
for _, m in ipairs { "newton", "halley", "simplified newton" } do
  local r = S.run { method = m, f = f, df = df, ddf = function() return 2 end, x0 = 1.5, steps = 60, tol = 1e-13 } T.near(r.x[#r.x].x, r2, 1e-10, m)
end
local r = S.run { method = "newton", f = f, df = df, x0 = 1, steps = 2 } T.near(r.x[2].x, 1.5) T.near(r.x[3].x, 17 / 12) T.near(r.root, r2)
r = S.run { method = "secant", f = f, x0 = 1, x1 = 2, steps = 20, tol = 1e-13 } T.near(r.x[#r.x].x, r2, 1e-10)
r = S.run { method = "secant", f = f, x0 = 1, x1 = 2, steps = 1 } T.near(r.x[3].x, 4 / 3)
for _, m in ipairs { "bisection", "regula falsi", "illinois", "brent" } do
  r = S.run { method = m, f = f, a = 1, b = 2, steps = 80, tol = 1e-13 } T.near(r.rec[#r.rec].x, r2, 1e-9, m)
end
T.eq(S.run { method = "bisection", f = f, a = 2, b = 3, steps = 5 }.status, "no sign change")
T.eq(S.run { method = "newton", f = f, df = df, x0 = 0, steps = 5 }.status, "flat")
r = S.run { method = "newton", f = function(x) return x ^ 3 - 2 * x + 2 end, df = function(x) return 3 * x * x - 2 end, x0 = 0, steps = 20 } T.eq(r.status, "cycle") T.eq(r.period, 2)
local D = S.durandkerner({ -6, 11, -6, 1 }, 80) local L = {} for i, z in ipairs(D[#D]) do L[i] = z[1] T.near(z[2], 0, 1e-9) end table.sort(L)
for i = 1, 3 do T.near(L[i], i, 1e-9, "(x-1)(x-2)(x-3)") end
r = S.system { f = function(x, y) return x * x + y * y - 5 end, g = function(x, y) return x * y - 2 end, fx = function(x) return 2 * x end, fy = function(_, y) return 2 * y end,
  gx = function(_, y) return y end, gy = function(x) return x end, x = 2.5, y = 0.5, steps = 30, tol = 1e-12 }
T.near(r.x[#r.x].x, 2, 1e-9) T.near(r.x[#r.x].y, 1, 1e-9)
local a = S.aitken { 1, 1.5, 1.75, 1.875 } T.near(a[1], 2, "Aitken") T.eq(#a, 2)
