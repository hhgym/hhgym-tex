-- hhgym-cas-vec.lua -- Vektoren und 3x3-Matrizen fuer die hhgym-tex-Pakete
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Vektoren sind Tabellen {x, y, z}; fehlt z, wird mit 0 gerechnet.
-- Matrizen sind Tabellen von Zeilen {{a11,a12,a13}, ...}.
--   local V = require('hhgym-cas-vec')
local V = {}
local sqrt, sin, cos, abs = math.sqrt, math.sin, math.cos, math.abs
local rad = math.pi / 180

function V.new(x, y, z) return { x or 0, y or 0, z or 0 } end
function V.copy(a) return { a[1], a[2], a[3] } end
function V.add(a, b) return { a[1] + b[1], a[2] + b[2], (a[3] or 0) + (b[3] or 0) } end
function V.sub(a, b) return { a[1] - b[1], a[2] - b[2], (a[3] or 0) - (b[3] or 0) } end
function V.scale(s, a) return { s * a[1], s * a[2], s * (a[3] or 0) } end
function V.lin(s, a, t, b)
  return { s * a[1] + t * b[1], s * a[2] + t * b[2], s * (a[3] or 0) + t * (b[3] or 0) }
end
function V.dot(a, b) return a[1] * b[1] + a[2] * b[2] + (a[3] or 0) * (b[3] or 0) end
function V.cross(a, b)
  return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end
function V.norm(a) return sqrt(V.dot(a, a)) end
-- Einheitsvektor; bei (fast) Nullvektor nil
function V.unit(a, eps)
  local n = V.norm(a)
  if n < (eps or 1e-15) then return nil end
  return { a[1] / n, a[2] / n, (a[3] or 0) / n }
end
-- Einheitsvektor; bei (fast) Nullvektor der Nullvektor
function V.unit0(a, eps) return V.unit(a, eps) or { 0, 0, 0 } end
function V.lerp(a, b, t)
  return { a[1] + t * (b[1] - a[1]), a[2] + t * (b[2] - a[2]), (a[3] or 0) + t * ((b[3] or 0) - (a[3] or 0)) }
end
function V.dist(a, b) return V.norm(V.sub(a, b)) end
-- Winkel zwischen a und b in Grad
function V.angle(a, b)
  local c = V.dot(a, b) / (V.norm(a) * V.norm(b))
  if c > 1 then c = 1 elseif c < -1 then c = -1 end
  return math.acos(c) * (180 / math.pi)
end
-- ein Einheitsvektor senkrecht zu a
function V.perp(a)
  local t = abs(a[1]) < 0.9 and { 1, 0, 0 } or { 0, 1, 0 }
  return V.unit(V.sub(t, V.scale(V.dot(t, a), a)))
end
-- Drehung von a um die Einheitsachse k um t Grad (Rodrigues)
function V.rotate(a, k, t)
  local c, s = cos(t * rad), sin(t * rad)
  local kxa = V.cross(k, a)
  return V.add(V.add(V.scale(c, a), V.scale(s, kxa)), V.scale(V.dot(k, a) * (1 - c), k))
end
-- Normale eines (ebenen) Polygons nach Newell (nicht normiert)
function V.newell(L)
  local n = { 0, 0, 0 }
  for i = 1, #L do
    local a, b = L[i], L[i % #L + 1]
    n[1] = n[1] + (a[2] - b[2]) * (a[3] + b[3])
    n[2] = n[2] + (a[3] - b[3]) * (a[1] + b[1])
    n[3] = n[3] + (a[1] - b[1]) * (a[2] + b[2])
  end
  return n
end
function V.centroid(L)
  local c = { 0, 0, 0 }
  for _, p in ipairs(L) do c[1] = c[1] + p[1]; c[2] = c[2] + p[2]; c[3] = c[3] + (p[3] or 0) end
  local n = #L
  return { c[1] / n, c[2] / n, c[3] / n }
end

-- liegt (x, y) im Vieleck L? (auch nicht konvex; Punkte auf dem Rand: innen oder aussen)
function V.inside(L, x, y)
  local c, j = false, #L
  for i = 1, #L do
    local a, b = L[i], L[j]
    if (a[2] > y) ~= (b[2] > y) and x < (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2]) + a[1] then c = not c end
    j = i
  end
  return c
end
-- konvexe Huelle ebener Punkte, gegen den Uhrzeigersinn
function V.hull(L)
  local P, H = { table.unpack(L) }, {}
  table.sort(P, function(a, b) return a[1] < b[1] or a[1] == b[1] and a[2] < b[2] end)
  local function half(from, to, by)
    local base = #H
    for i = from, to, by do
      while #H >= base + 2 do
        local a, b, c = H[#H - 1], H[#H], P[i]
        if (b[1] - a[1]) * (c[2] - a[2]) - (b[2] - a[2]) * (c[1] - a[1]) > 1e-12 then break end
        H[#H] = nil
      end
      H[#H + 1] = P[i]
    end
    H[#H] = nil
  end
  half(1, #P, 1)
  half(#P, 1, -1)
  return H
end

-- 3x3-Matrizen
function V.matmul(A, B)
  local R = {}
  for i = 1, 3 do
    R[i] = {}
    for j = 1, 3 do
      local s = 0
      for k = 1, 3 do s = s + A[i][k] * B[k][j] end
      R[i][j] = s
    end
  end
  return R
end
function V.transpose(A)
  return { { A[1][1], A[2][1], A[3][1] }, { A[1][2], A[2][2], A[3][2] }, { A[1][3], A[2][3], A[3][3] } }
end
function V.matvec(A, v)
  return { A[1][1] * v[1] + A[1][2] * v[2] + A[1][3] * v[3],
           A[2][1] * v[1] + A[2][2] * v[2] + A[2][3] * v[3],
           A[3][1] * v[1] + A[3][2] * v[2] + A[3][3] * v[3] }
end
function V.det(A)
  return A[1][1] * (A[2][2] * A[3][3] - A[2][3] * A[3][2])
       - A[1][2] * (A[2][1] * A[3][3] - A[2][3] * A[3][1])
       + A[1][3] * (A[2][1] * A[3][2] - A[2][2] * A[3][1])
end
-- Drehungen um die Koordinatenachsen (Grad)
function V.rotx(t) local c, s = cos(t * rad), sin(t * rad) return { { 1, 0, 0 }, { 0, c, -s }, { 0, s, c } } end
function V.roty(t) local c, s = cos(t * rad), sin(t * rad) return { { c, 0, s }, { 0, 1, 0 }, { -s, 0, c } } end
function V.rotz(t) local c, s = cos(t * rad), sin(t * rad) return { { c, -s, 0 }, { s, c, 0 }, { 0, 0, 1 } } end
-- erst um x, dann y, dann z drehen
function V.rotxyz(rx, ry, rz) return V.matmul(V.rotz(rz), V.matmul(V.roty(ry), V.rotx(rx))) end

return V
