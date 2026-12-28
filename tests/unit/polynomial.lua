local T = ...
local P, G, Q = T.load("polynomial"), T.load("gaussian"), T.load("rational")
local function eq(A, B, text) local D = P.clean(P.add(A, B, -1)) T.ok(#D == 1 and G.iszero(D[1]), text) end
local function roots(L) local r = {} for _, q in ipairs(L) do local x, y = G.xy(q.z) r[#r + 1] = { x, y, q.m } end table.sort(r, function(a, b) if math.abs(a[1] - b[1]) > 1e-9 then return a[1] < b[1] end return a[2] < b[2] end) return r end
local function product(...) local A = P.new { 1 } for _, B in ipairs { ... } do A = P.mul(A, P.new(B)) end return A end

-- Rechnen: (x-2)(x-3) = x^2 - 5x + 6, Division mit Rest, Ableitung, Wert
local A = P.new { 6, -5, 1 }
eq(product({ -2, 1 }, { -3, 1 }), A, "Produkt")
local q, fits, r = P.div(A, P.new { -2, 1 }) eq(q, P.new { -3, 1 }, "Quotient") T.ok(fits, "geht auf")
q, fits, r = P.div(P.new { 1, 0, 0, 1 }, P.new { 1, 0, 1 }) T.ok(not fits, "Rest") eq(q, P.new { 0, 1 }) eq(r, P.new { 1, -1 }, "x^3+1 = x(x^2+1) + 1-x")
eq(P.derive(A), P.new { -5, 2 }, "Ableitung") eq(P.derive(P.new { 7 }), P.new { 0 })
T.ok(G.iszero(P.eval(A, 2)) and G.iszero(P.eval(A, Q.new(3))), "Nullstellen einsetzen")
for n = 1, 6 do -- Division gegen Multiplikation
  local B, C = P.new { n, Q.new(1, n), -2, 1 }, P.new { 3, n }
  local q, _, r = P.div(B, C) eq(P.add(P.mul(q, C), r, 1), B, "q C + r")
end
-- groesster gemeinsamer Teiler
eq(P.gcd(product({ -1, 1 }, { 2, 1 }), product({ -1, 1 }, { 5, 3 })), P.new { -1, 1 }, "ggT") T.eq(#P.gcd(A, P.new { 1, 1 }), 1, "teilerfremd")
T.eq(P.gcd(P.new { 0.1, 1 }, A), nil, "gerundet")
-- Nullstellen: rational mit Vielfachheit, quadratisch, z^n = a, komplex, ohne Formel
local L = roots(P.solve(product({ -1, 1 }, { -1, 1 }, { -1, 2 }, { 3, 1 }), {}))
T.eq(#L, 3) T.near(L[1][1], -3) T.near(L[2][1], 0.5) T.near(L[3][1], 1) T.eq(L[3][3], 2, "doppelt")
for _, z in ipairs(P.solve(P.new { -1, -1, 1 }, {})) do T.ok(G.exact(z.z), "goldener Schnitt genau") T.ok(G.iszero(P.eval(P.new { -1, -1, 1 }, z.z)), "eingesetzt") end
L = roots(P.solve(P.new { 1, 0, 1 }, {})) T.eq(#L, 2) T.near(L[1][2], -1) T.near(L[2][2], 1)
L = P.solve(P.new { -8, 0, 0, 1 }, {}) T.eq(#L, 3) for _, z in ipairs(L) do T.ok(G.exact(z.z), "z^3 = 8 genau") end
L = roots(P.solve(P.new { 1, -3, 0, 1 }, {})) T.eq(#L, 3) for k, w in ipairs { 160, 80, 40 } do T.near(L[k][1], 2 * math.cos(math.rad(w)), 1e-12, "x^3-3x+1") end
-- mehrfache Nullstellen ohne Formel bleiben mehrfach und scharf
local C = P.new { 1, -3, 0, 1 }
L = roots(P.solve(P.mul(C, C), {})) T.eq(#L, 3) for k, w in ipairs { 160, 80, 40 } do T.near(L[k][1], 2 * math.cos(math.rad(w)), 1e-12) T.eq(L[k][3], 2) end
T.eq(#P.nthroots(G.new(16), 4, {}), 4) for _, z in ipairs((P.nthroots(G.new(16), 4, {}))) do T.ok(G.iszero(G.sub(G.pow(z, 4), G.new(16))), "z^4 = 16") end
