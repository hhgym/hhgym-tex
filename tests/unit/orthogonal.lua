local T = ...
local O, Q = T.load("orthogonal"), T.load("rational")
local function q(L) local r = {} for i, v in ipairs(L) do r[i] = Q.new(v) end return r end
local L = O.gramschmidt({ q { 1, 1, 0 }, q { 1, 0, 1 }, q { 0, 1, 1 } }, O.vdot)
for i = 1, 3 do for j = 1, i - 1 do T.ok(Q.iszero(O.vdot(L[i].u, L[j].u)), "genau orthogonal") end end
local a, b = O.loss(8) T.ok(a > b, "klassisch verliert mehr als modifiziert")
for _, name in ipairs(O.names) do
  local ok, B = pcall(O.basis, name, {})
  if ok and B and B.nodes and not B.discrete then
    for i = B.first, B.first + 2 do for j = B.first, i do
      local d = O.dot(B, function(x) return B.f(i, x) end, function(x) return B.f(j, x) end)
      if i ~= j then T.near(d, 0, 1e-6, name .. " " .. i .. "," .. j) else T.near(d / B.norm(i), 1, 1e-6, name .. " Laenge " .. i) end
    end end
  end
end
local B = O.basis("legendre", {}) T.near(B.f(2, 0.5), -0.125) T.near(B.f(3, 0.5), -0.4375) T.near(O.basis("hermite", {}).f(3, 1), -4)
local s = 0 for _, p in ipairs(O.panels(0, 2, 4)) do s = s + p[2] * p[1] ^ 3 end T.near(s, 4)
