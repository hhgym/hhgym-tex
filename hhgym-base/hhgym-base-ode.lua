-- hhgym-base-ode.lua -- gewoehnliche Differentialgleichungen Schritt fuer Schritt
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local O = require('hhgym-base-ode')
--   y ist immer eine Liste von Zahlen, F(x, y) liefert die Liste der Ableitungen.
--   O.methods                     Name -> { order=, stages=, implicit=, symplectic=, multistep= }
--   L = O.run(F, name, x0, y0, h, n)   Liste { {x=, y=, h=, k={{x=, y=, d=}, ..}}, .. }; k gehoert zum
--                                      Schritt, der zu diesem Eintrag fuehrt (Stelle, Wert, Steigung)
--                                 euler cromer und leapfrog: y = {Ort, Geschwindigkeit}
--   L, R = O.adaptive(F, x0, y0, x1, {tol=, h=})  Heun-Euler-Paar mit Schrittweitensteuerung; Eintraege
--                                 mit err, R: verworfene Versuche {x=, h=, y=, err=}
--   O.reference(F, x0, y0, x1)    Funktion x -> y mit sehr kleinem Fehler (Dormand-Prince)
--   O.gain(name, a, b)            |R(z)| fuer z = a + bi: Faktor eines Schritts bei y' = z y, h = 1
--   L, s = O.shoot(F, a, b, ya, yb, s1, s2, n)    y'' = f als System, y(a) = ya, y(b) = yb: Versuche
--                                 {s=, y=} mit dem Sekantenverfahren, s = Anfangssteigung
local O = {}
local N = require("hhgym-base-num")
local C = require("hhgym-base-complex")
local abs, max, min = math.abs, math.max, math.min
local function finite(v) return v == v and abs(v) < 1e300 end

local tableau = {
  euler = { c = { 0 }, a = { {} }, b = { 1 } },
  heun = { c = { 0, 1 }, a = { {}, { 1 } }, b = { 1 / 2, 1 / 2 } },
  midpoint = { c = { 0, 1 / 2 }, a = { {}, { 1 / 2 } }, b = { 0, 1 } },
  rk4 = { c = { 0, 1 / 2, 1 / 2, 1 }, a = { {}, { 1 / 2 }, { 0, 1 / 2 }, { 0, 0, 1 } }, b = { 1 / 6, 1 / 3, 1 / 3, 1 / 6 } },
}
O.tableau = tableau
O.methods = {
  euler = { order = 1, stages = 1 }, heun = { order = 2, stages = 2 }, midpoint = { order = 2, stages = 2 }, rk4 = { order = 4, stages = 4 },
  ["implicit euler"] = { order = 1, stages = 1, implicit = true }, trapezoidal = { order = 2, stages = 2, implicit = true },
  ["adams bashforth"] = { order = 2, stages = 1, multistep = true },
  ["euler cromer"] = { order = 1, stages = 1, symplectic = true }, leapfrog = { order = 2, stages = 1, symplectic = true },
}
local function shift(y, h, k, c)                             -- y + h * Summe c_j k_j
  local z = {}
  for i = 1, #y do
    local s = 0
    for j = 1, #k do s = s + (c[j] or 0) * k[j].d[i] end
    z[i] = y[i] + h * s
  end
  return z
end
local function explicit(F, t, x, y, h)
  local k = {}
  for s = 1, #t.b do
    local u, v = x + t.c[s] * h, shift(y, h, k, t.a[s])
    k[s] = { x = u, y = v, d = F(u, v) }
  end
  return shift(y, h, k, t.b), k
end
-- z = base + h*w*F(x, z) loesen: Newton-Verfahren mit genaeherter Jacobi-Matrix
local function solve(F, x, base, h, w, z)
  local n = #base
  for _ = 1, 30 do
    local d = F(x, z)
    local r, A, size = {}, {}, 0
    for i = 1, n do r[i] = base[i] + h * w * d[i] - z[i] size = max(size, abs(r[i]) / max(1, abs(z[i]))) end
    if size < 1e-14 then break end
    for i = 1, n do A[i] = {} end
    for j = 1, n do
      local e = 1e-7 * max(1, abs(z[j]))
      local u = {}
      for i = 1, n do u[i] = z[i] end
      u[j] = u[j] + e
      local g = F(x, u)
      for i = 1, n do A[i][j] = (i == j and 1 or 0) - h * w * (g[i] - d[i]) / e end
    end
    local step
    if n == 1 then step = { r[1] / A[1][1] }
    else
      local D = A[1][1] * A[2][2] - A[1][2] * A[2][1]
      step = { (r[1] * A[2][2] - r[2] * A[1][2]) / D, (A[1][1] * r[2] - A[2][1] * r[1]) / D }
    end
    local new = {}
    for i = 1, n do new[i] = z[i] + step[i] end
    z = new
  end
  return z
end
local function one(F, name, x, y, h, last)
  if tableau[name] then return explicit(F, tableau[name], x, y, h) end
  if name == "implicit euler" then
    local z = solve(F, x + h, y, h, 1, (explicit(F, tableau.euler, x, y, h)))
    return z, { { x = x + h, y = z, d = F(x + h, z) } }
  elseif name == "trapezoidal" then
    local d = F(x, y)
    local z = solve(F, x + h, shift(y, h, { { d = d } }, { 0.5 }), h, 0.5, (explicit(F, tableau.euler, x, y, h)))
    return z, { { x = x, y = y, d = d }, { x = x + h, y = z, d = F(x + h, z) } }
  elseif name == "adams bashforth" then
    if not last then return explicit(F, tableau.heun, x, y, h) end
    local k = { { x = x, y = y, d = F(x, y) }, last }
    return shift(y, h, k, { 3 / 2, -1 / 2 }), k
  elseif name == "euler cromer" then
    local d = F(x, y)
    local v = y[2] + h * d[2]
    local e = F(x, { y[1], v })
    return { y[1] + h * e[1], v }, { { x = x, y = y, d = { e[1], d[2] } } }
  elseif name == "leapfrog" then
    local v = y[2] + h / 2 * F(x, y)[2]
    local q = y[1] + h * F(x, { y[1], v })[1]
    local d = F(x + h, { q, v })
    return { q, v + h / 2 * d[2] }, { { x = x, y = y, d = F(x, y) } }
  end
end
function O.run(F, name, x0, y0, h, n)
  local L, last = { { x = x0, y = y0 } }, nil
  for i = 1, n do
    local p = L[i]
    local y, k = one(F, name, p.x, p.y, h, last)
    for _, v in ipairs(y) do if not finite(v) then return L, "undefined" end end
    L[i + 1] = { x = x0 + i * h, y = y, h = h, k = k }
    last = { x = p.x, y = p.y, d = F(p.x, p.y) }
  end
  return L
end
function O.adaptive(F, x0, y0, x1, o)
  local tol, h = o.tol or 0.01, o.h or (x1 - x0) / 10
  local L, R = { { x = x0, y = y0 } }, {}
  local x, y = x0, y0
  while x < x1 - 1e-12 * max(1, abs(x1)) and #L + #R < 2000 do
    h = min(h, x1 - x)
    local z, k = explicit(F, tableau.heun, x, y, h)
    local e = 0
    for i = 1, #y do e = max(e, abs(h / 2 * (k[2].d[i] - k[1].d[i]))) end
    if not finite(e) then return L, R, "undefined" end
    if e <= tol then
      x, y = x + h, z
      L[#L + 1] = { x = x, y = y, h = h, k = k, err = e }
    else R[#R + 1] = { x = x, h = h, y = z, err = e, after = #L } end
    h = h * min(3, max(0.2, e > 0 and 0.9 * (tol / e) ^ 0.5 or 3))
    if h < 1e-10 * max(1, abs(x)) then return L, R, "undefined" end
  end
  return L, R
end
function O.reference(F, x0, y0, x1)
  local back = x1 < x0
  local X, Y = N.dopri(F, x0, y0, x1, { rtol = 1e-10, atol = 1e-12, hmax = abs(x1 - x0) / 200, maxsteps = 20000 })
  local D = {}
  for i = 1, #X do D[i] = F(X[i], Y[i]) end
  return function(x)
    local a, b = 1, #X
    if back and (x > X[1] + 1e-9 or x < X[b] - 1e-9) or not back and (x < X[1] - 1e-9 or x > X[b] + 1e-9) then return nil end
    while b - a > 1 do
      local m = (a + b) // 2
      if back and X[m] >= x or not back and X[m] <= x then a = m else b = m end
    end
    if a == b then return Y[a] end
    local h = X[b] - X[a]
    local t, r = (x - X[a]) / h, {}
    for i = 1, #y0 do
      r[i] = (1 + 2 * t) * (1 - t) ^ 2 * Y[a][i] + t * (1 - t) ^ 2 * h * D[a][i] + t * t * (3 - 2 * t) * Y[b][i] + t * t * (t - 1) * h * D[b][i]
    end
    return r
  end
end
function O.gain(name, a, b)
  local z = C.num(a, b)
  local function size(w) return C.abs(w) end
  local I = C.num(1, 0)
  if name == "euler" then return size(I + z) end
  if name == "heun" or name == "midpoint" then return size(I + z + z * z * 0.5) end
  if name == "rk4" then return size(I + z + z * z * 0.5 + z * z * z * (1 / 6) + z * z * z * z * (1 / 24)) end
  if name == "implicit euler" then return 1 / size(I - z) end
  if name == "trapezoidal" then return size(I + z * 0.5) / size(I - z * 0.5) end
  if name == "adams bashforth" then                          -- w^2 = w + z (3w - 1)/2
    local p = I + z * 1.5
    local r = C.sqrt(p * p - z * 2)
    local s = C.num(r[1], r[2])
    return max(size((p + s) * 0.5), size((p - s) * 0.5))
  end
end
function O.shoot(F, a, b, ya, yb, s1, s2, n)
  local L = {}
  local function try(s)
    local X, Y = N.dopri(F, a, { ya, s }, b, { rtol = 1e-9, atol = 1e-11, maxsteps = 5000 })
    local e = abs(X[#X] - b) < 1e-9 and Y[#Y][1] or 0 / 0
    L[#L + 1] = { s = s, y = e }
    return e
  end
  local e1, e2 = try(s1), try(s2)
  while #L < n and finite(e1) and finite(e2) and e1 ~= e2 and abs(e2 - yb) > 1e-10 * max(1, abs(yb)) do
    local s = s2 - (e2 - yb) * (s2 - s1) / (e2 - e1)
    s1, e1, s2 = s2, e2, s
    e2 = try(s)
  end
  return L, s2
end
return O
