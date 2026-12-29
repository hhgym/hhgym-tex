local T = ...
local I = T.load("hhgym-euclid-calc-mappings")
local function same(p, q, s) T.near(p[1], q[1], 1e-7, s) T.near(p[2], q[2], 1e-7, s) end
local function check(f, kind) local c = I.classify(f) T.eq(c.kind, kind) return c end
same(I.apply(I.reflection({ 0, 0 }, { 1, 1 }), { 3, 1 }), { 1, 3 }) same(I.apply(I.rotation({ 1, 1 }, 90), { 3, 1 }), { 1, 3 }) same(I.apply(I.dilation({ 1, 1 }, -2), { 2, 1 }), { -1, 1 })
same(I.apply(I.glide({ 0, 0 }, { 2, 0 }, 3), { 1, 1 }), { 4, -1 })
-- zwei Spiegelungen: doppelter Winkel um den Schnittpunkt, doppelter Abstand bei parallelen Achsen
local r = check(I.compose(I.reflection({ 1, 2 }, { 2, 2 }), I.reflection({ 1, 2 }, { 1 + math.cos(math.rad(35)), 2 + math.sin(math.rad(35)) })), "rotation")
T.near(r.angle, 70, 1e-7) same(r.center, { 1, 2 })
same(check(I.compose(I.reflection({ 1, 0 }, { 1, 1 }), I.reflection({ 3, 0 }, { 3, 1 })), "translation").vector, { 4, 0 })
check(I.compose(I.reflection({ 1, 0 }, { 1, 1 }), I.reflection({ 1, 5 }, { 1, 7 })), "identity")
check(I.compose(I.reflection({ 1, 0 }, { 1, 1 }), I.reflection({ 1, 5 }, { 3, 5 })), "point reflection")
check(I.compose(I.rotation({ 0, 0 }, 50), I.rotation({ 3, 1 }, -50)), "translation") T.near(check(I.compose(I.rotation({ 0, 0 }, 50), I.rotation({ 3, 1 }, 70)), "rotation").angle, 120, 1e-7)
T.near(check(I.compose(I.dilation({ 0, 0 }, 2), I.dilation({ 3, 1 }, -3)), "dilation").factor, -6, 1e-9) check(I.compose(I.dilation({ 0, 0 }, 2), I.dilation({ 3, 1 }, 0.5)), "translation")
check(I.compose(I.dilation({ 0, 0 }, 2), I.rotation({ 3, 1 }, 40)), "spiral") check(I.compose(I.dilation({ 0, 0 }, 2), I.reflection({ 3, 1 }, { 4, 4 })), "dilative reflection")
check(I.compose(I.reflection({ 0, 0 }, { 1, 0 }), I.translation({ 0, 3 })), "reflection") T.near(math.abs(check(I.compose(I.reflection({ 0, 0 }, { 1, 0 }), I.translation({ 2, 3 })), "glide").factor), 2, 1e-9)
-- zufaellige Ketten: erst f, dann g, und die erkannte Abbildung wirkt genauso
math.randomseed(7)
local function x() return math.random() * 8 - 4 end
local function p() return { x(), x() } end
local make = { function() return I.reflection(p(), p()) end, function() return I.rotation(p(), 40 * x()) end, function() return I.translation(p()) end, function() return I.glide(p(), p(), x()) end, function() return I.dilation(p(), x()) end }
for _ = 1, 200 do
  local f, g, q = make[math.random(5)](), make[math.random(5)](), p()
  local h = I.compose(f, g)
  same(I.apply(h, q), I.apply(g, I.apply(f, q)))
  local c, k = I.classify(h), nil
  if c.kind == "translation" then k = I.translation(c.vector)
  elseif c.kind == "rotation" then k = I.rotation(c.center, c.angle) elseif c.kind == "point reflection" then k = I.rotation(c.center, 180)
  elseif c.kind == "dilation" then k = I.dilation(c.center, c.factor) elseif c.kind == "spiral" then k = I.compose(I.rotation(c.center, c.angle), I.dilation(c.center, c.factor))
  elseif c.kind == "reflection" then k = I.reflection(c.axis[1], c.axis[2]) elseif c.kind == "glide" then k = I.glide(c.axis[1], c.axis[2], c.factor)
  elseif c.kind == "dilative reflection" then k = I.compose(I.reflection(c.axis[1], c.axis[2]), I.dilation(c.center, c.factor)) end
  same(I.apply(k, q), I.apply(h, q), c.kind)
end
-- Symmetrien
local function regular(n) local P = {} for i = 1, n do P[i] = { 2 + 3 * math.cos(2 * math.pi * i / n + 0.3), 1 + 3 * math.sin(2 * math.pi * i / n + 0.3) } end return P end
for n = 3, 9 do local S = I.symmetries(regular(n)) T.eq(S.order, n) T.eq(#S.axes, n) end
for _, g in ipairs {
  { { { 0, 0 }, { 4, 0 }, { 4, 2 }, { 0, 2 } }, 2, 2 }, { { { 0, 0 }, { 4, 0 }, { 5, 2 }, { 1, 2 } }, 2, 0 }, { { { 0, 0 }, { 4, 0 }, { 3, 2 }, { 1, 2 } }, 1, 1 }, { { { 0, 0 }, { 4, 0 }, { 1, 2 } }, 1, 0 },
  { { { 0, 0 }, { 2, -1 }, { 5, 0 }, { 2, 1 } }, 1, 1 }, { { { 0, 0 }, { 2, -1 }, { 4, 0 }, { 2, 1 } }, 2, 2 } } do
  local S = I.symmetries(g[1]) T.eq(S.order, g[2]) T.eq(#S.axes, g[3])
end
