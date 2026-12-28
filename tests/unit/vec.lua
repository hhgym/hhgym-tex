local T = ...
local V = T.load("vec")
local function is(a, x, y, z, t) T.near(a[1], x, t) T.near(a[2], y, t) T.near(a[3] or 0, z, t) end
local a, b = { 1, 2, 3 }, { 4, -5, 6 }
is(V.add(a, b), 5, -3, 9) is(V.sub(a, b), -3, 7, -3) is(V.scale(2, a), 2, 4, 6) is(V.lin(2, a, -1, b), -2, 9, 0)
T.near(V.dot(a, b), 12) is(V.cross(a, b), 27, 6, -13) T.near(V.dot(V.cross(a, b), a), 0)
T.near(V.norm { 2, 3, 6 }, 7) is(V.unit { 0, 3, 4 }, 0, 0.6, 0.8) T.near(V.dist({ 1, 1, 1 }, { 3, 4, 7 }), 7)
is(V.lerp(a, b, 0.5), 2.5, -1.5, 4.5) is(V.centroid { { 0, 0, 0 }, { 3, 0, 0 }, { 0, 3, 3 } }, 1, 1, 1)
local w = V.angle({ 1, 0, 0 }, { 1, 1, 0 }) T.ok(math.abs(w - 45) < 1e-9 or math.abs(w - math.pi / 4) < 1e-9, "Winkel")
local e = V.unit(a) T.near(V.dot(V.perp(e), e), 0, "perp erwartet einen Einheitsvektor")
local M = { { 2, 0, 1 }, { 1, 3, 0 }, { 0, 1, 4 } }
T.near(V.det(M), 25) is(V.matvec(M, { 1, 1, 1 }), 3, 4, 5) T.near(V.transpose(M)[1][2], 1)
for _, R in ipairs { V.rotx(0.7), V.roty(0.7), V.rotz(0.7), V.rotxyz(0.3, 0.4, 0.5) } do
  local I = V.matmul(R, V.transpose(R))
  T.near(V.det(R), 1) for i = 1, 3 do for j = 1, 3 do T.near(I[i][j], i == j and 1 or 0, "Drehmatrix") end end
end
local r = V.newell { { 0, 0, 0 }, { 1, 0, 0 }, { 1, 1, 0 }, { 0, 1, 0 } }
T.near(r[1], 0) T.near(r[2], 0) T.ok(r[3] > 0, "Normale")

local H = V.hull { { 0, 0 }, { 2, 0 }, { 1, 1 }, { 2, 2 }, { 0, 2 }, { 1, 0 }, { 0.3, 1.2 } }
T.eq(#H, 4) local s = 0 for i = 1, 4 do local a, b = H[i], H[i % 4 + 1] s = s + (a[1] * b[2] - a[2] * b[1]) / 2 end T.near(s, 4, "Huelle gegen den Uhrzeigersinn")
local L = { { 0, 0 }, { 4, 0 }, { 4, 4 }, { 2, 1 }, { 0, 4 } }
T.ok(V.inside(L, 1, 1) and V.inside(L, 3.5, 3) and not V.inside(L, 2, 2) and not V.inside(L, 5, 1) and not V.inside({}, 0, 0), "Punkt im Vieleck")
