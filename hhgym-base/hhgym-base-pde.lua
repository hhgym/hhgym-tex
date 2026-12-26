-- hhgym-base-pde.lua -- Waermeleitung, Laplace-Gleichung und finite Elemente auf Gittern
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local W = require('hhgym-base-pde')
--   W.tridiagonal(a, b, c, d)       Loesung x von a[i] x[i-1] + b[i] x[i] + c[i] x[i+1] = d[i]
--   W.heat(u, r, steps, o)          u: Anfangswerte u[1..n+1]; r = alpha dt / dx^2; o.method explicit, implicit,
--                                   crank nicolson; o.left, o.right: feste Werte oder "insulated" -> Zeilen U[0..steps]
--   W.plate(o)                      o: nx, ny (Felder), left, right, bottom, top (Funktionen), fixed (x,y,i,j) -> Wert oder nil,
--                                   source(i, j), start, method jacobi, gauss seidel, sor; omega, steps oder tolerance
--                                   -> u[j][i] (j = 0 unten), change = groesste Aenderung, n = Schritte
--   W.fem(x, f, left, right)        -u'' = f mit linearen Elementen auf den Knoten x: Werte, Matrix, rechte Seite
local W = {}
local abs, max, cos, pi = math.abs, math.max, math.cos, math.pi

function W.tridiagonal(a, b, c, d)
  local n, p, q, x = #b, {}, {}, {}
  p[1], q[1] = (c[1] or 0) / b[1], d[1] / b[1]
  for i = 2, n do
    local m = b[i] - a[i] * p[i - 1]
    p[i], q[i] = (c[i] or 0) / m, (d[i] - a[i] * q[i - 1]) / m
  end
  x[n] = q[n]
  for i = n - 1, 1, -1 do x[i] = q[i] - p[i] * x[i + 1] end
  return x
end
function W.heat(u, r, steps, o)
  local n = #u
  local iso1, iso2 = o.left == "insulated", o.right == "insulated"
  local v = { table.unpack(u) }
  if not iso1 then v[1] = o.left end
  if not iso2 then v[n] = o.right end
  local U = { [0] = v }
  local th = o.method == "implicit" and 1 or o.method == "crank nicolson" and 0.5 or 0
  local function lap(w, i)                                   -- isolierter Rand: gespiegelter Nachbar
    if i == 1 then return iso1 and 2 * (w[2] - w[1]) or 0 end
    if i == n then return iso2 and 2 * (w[n - 1] - w[n]) or 0 end
    return w[i - 1] - 2 * w[i] + w[i + 1]
  end
  for s = 1, steps do
    local d = {}
    for i = 1, n do d[i] = v[i] + (1 - th) * r * lap(v, i) end
    if th > 0 then
      local a, b, c, k = {}, {}, {}, th * r
      for i = 1, n do a[i], b[i], c[i] = -k, 1 + 2 * k, -k end
      if iso1 then c[1] = -2 * k else b[1], c[1] = 1, 0 end
      if iso2 then a[n] = -2 * k else a[n], b[n] = 0, 1 end
      d = W.tridiagonal(a, b, c, d)
    end
    v = d
    U[s] = v
  end
  return U
end
function W.plate(o)
  local nx, ny = o.nx, o.ny
  local u, F = {}, {}
  for j = 0, ny do
    u[j], F[j] = {}, {}
    for i = 0, nx do
      local v
      if j == 0 then v = o.bottom(i / nx) elseif j == ny then v = o.top(i / nx) elseif i == 0 then v = o.left(j / ny) elseif i == nx then v = o.right(j / ny) end
      if v and (i == 0 or i == nx) and (j == 0 or j == ny) then -- Ecke: Mittel der beiden Raender
        v = (v + (i == 0 and o.left(j / ny) or o.right(j / ny))) / 2
      end
      if not v and o.fixed then v = o.fixed(i, j) end
      F[j][i] = v ~= nil
      u[j][i] = v or o.start or 0
    end
  end
  local n, change = 0, 0
  local method = o.method or "sor"
  local w = method == "sor" and (o.omega or 2 / (1 + math.sin(pi / max(nx, ny)))) or 1
  for s = 1, o.steps or 20000 do
    change = 0
    local v = u
    if method == "jacobi" then v = {} for j = 0, ny do v[j] = {} for i = 0, nx do v[j][i] = u[j][i] end end end
    for j = 1, ny - 1 do
      for i = 1, nx - 1 do
        if not F[j][i] then
          local z = (v[j][i - 1] + v[j][i + 1] + v[j - 1][i] + v[j + 1][i] + (o.source and o.source(i, j) or 0)) / 4
          local t = u[j][i] + w * (z - u[j][i])
          change = max(change, abs(t - u[j][i]))
          u[j][i] = t
        end
      end
    end
    n = s
    if not o.steps and change < (o.tolerance or 1e-9) then break end
  end
  return u, change, n, F
end
local gx, gw = { -math.sqrt(0.6), 0, math.sqrt(0.6) }, { 5 / 9, 8 / 9, 5 / 9 }
function W.fem(x, f, left, right)
  local n = #x
  local a, b, c, d = {}, {}, {}, {}
  for i = 1, n do a[i], b[i], c[i], d[i] = 0, 0, 0, 0 end
  for e = 1, n - 1 do
    local h = x[e + 1] - x[e]
    b[e], b[e + 1], c[e], a[e + 1] = b[e] + 1 / h, b[e + 1] + 1 / h, c[e] - 1 / h, a[e + 1] - 1 / h
    for k = 1, 3 do
      local t = (1 + gx[k]) / 2
      local z = f(x[e] + t * h) * gw[k] * h / 2
      d[e], d[e + 1] = d[e] + z * (1 - t), d[e + 1] + z * t
    end
  end
  local A, B = {}, {}                                        -- System fuer die inneren Knoten
  for i = 2, n - 1 do
    A[i - 1] = {}
    for j = 2, n - 1 do A[i - 1][j - 1] = i == j and b[i] or j == i - 1 and a[i] or j == i + 1 and c[i] or 0 end
    B[i - 1] = d[i] - (i == 2 and a[2] * left or 0) - (i == n - 1 and c[n - 1] * right or 0)
  end
  b[1], c[1], d[1], a[n], b[n], d[n] = 1, 0, left, 0, 1, right
  return W.tridiagonal(a, b, c, d), A, B
end
return W
