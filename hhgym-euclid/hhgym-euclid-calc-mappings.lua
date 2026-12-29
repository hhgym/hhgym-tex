-- hhgym-euclid-calc-mappings.lua -- Abbildungen der Ebene verketten und erkennen, Symmetrien von Vielecken
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local I = require('hhgym-euclid-calc-mappings')
--   Eine Abbildung f ist z -> a z + b oder, mit f.m = true, z -> a conj(z) + b; a und b sind Paare {re, im}.
--   I.reflection(p, q)   I.rotation(p, w)   I.translation({x, y})   I.glide(p, q, s)   I.dilation(p, k)
--                        p, q = {x, y}; w in Grad; s: Verschiebung in Richtung q - p
--   I.apply(f, p)        Bildpunkt;  I.compose(f, g)  erst f, dann g
--   I.classify(f)        { kind =, center =, angle = (-180, 180], factor =, vector =, axis = { Punkt, Punkt } }
--                        kind: identity translation rotation "point reflection" reflection glide dilation spiral
--                        "dilative reflection"
--   I.symmetries(P)      P = { {x, y}, .. } Ecken der Reihe nach: { center =, order = (1: keine), axes = { { p, q }, .. } }
local I = {}
local sqrt, cos, sin, atan, pi, abs, max = math.sqrt, math.cos, math.sin, math.atan, math.pi, math.abs, math.max
local eps = 1e-7
local function add(a, b) return { a[1] + b[1], a[2] + b[2] } end
local function sub(a, b) return { a[1] - b[1], a[2] - b[2] } end
local function mul(a, b) return { a[1] * b[1] - a[2] * b[2], a[1] * b[2] + a[2] * b[1] } end
local function conj(a) return { a[1], -a[2] } end
local function norm(a) return sqrt(a[1] ^ 2 + a[2] ^ 2) end
local function div(a, b) local n = b[1] ^ 2 + b[2] ^ 2 local r = mul(a, conj(b)) return { r[1] / n, r[2] / n } end
local function unit(w) return { cos(w), sin(w) } end
local function about(p, a, m)              -- Fixpunkt p
  return { a = a, b = sub(p, mul(a, m and conj(p) or p)), m = m or nil }
end
function I.rotation(p, w) return about(p, unit(w * pi / 180)) end
function I.dilation(p, k) return about(p, { k, 0 }) end
function I.translation(v) return { a = { 1, 0 }, b = { v[1], v[2] } } end
function I.reflection(p, q) local d = sub(q, p) return about(p, unit(2 * atan(d[2], d[1])), true) end
function I.glide(p, q, s)
  local f, d = I.reflection(p, q), sub(q, p)
  local n = norm(d)
  f.b = add(f.b, { d[1] / n * s, d[2] / n * s })
  return f
end
function I.apply(f, p) return add(mul(f.a, f.m and conj(p) or p), f.b) end
function I.compose(f, g)
  local a, b = f.a, f.b
  if g.m then a, b = conj(a), conj(b) end
  return { a = mul(g.a, a), b = add(mul(g.a, b), g.b), m = (f.m ~= g.m) or nil }
end
function I.classify(f)
  local k, w = norm(f.a), atan(f.a[2], f.a[1])
  if not f.m then
    if norm(sub(f.a, { 1, 0 })) < eps then
      if norm(f.b) < eps then return { kind = "identity" } end
      return { kind = "translation", vector = f.b }
    end
    local r = { center = div(f.b, sub({ 1, 0 }, f.a)), angle = w * 180 / pi, factor = k }
    if r.angle < -180 + 1e-5 then r.angle = 180 end
    local half = abs(r.angle - 180) < 1e-5
    if abs(k - 1) < eps then r.kind = half and "point reflection" or "rotation"
    elseif abs(r.angle) < 1e-5 or half then r.kind = "dilation" if half then r.factor = -k end
    else r.kind = "spiral" end
    return r
  end
  local u = unit(w / 2)
  if abs(k - 1) < eps then
    local s = f.b[1] * u[1] + f.b[2] * u[2]
    local p = { (f.b[1] - s * u[1]) / 2, (f.b[2] - s * u[2]) / 2 }
    if abs(s) < eps then return { kind = "reflection", axis = { p, add(p, u) } } end
    return { kind = "glide", axis = { p, add(p, u) }, factor = s, vector = { s * u[1], s * u[2] } }
  end
  local c = add(mul(f.a, conj(f.b)), f.b)
  c = { c[1] / (1 - k * k), c[2] / (1 - k * k) }
  return { kind = "dilative reflection", center = c, factor = k, axis = { c, add(c, u) } }
end

function I.symmetries(P)
  local n, c = #P, { 0, 0 }
  for _, p in ipairs(P) do c = add(c, p) end
  c = { c[1] / n, c[2] / n }
  local V, size, first = {}, 0, nil
  for i, p in ipairs(P) do V[i] = sub(p, c) size = max(size, norm(V[i])) end
  for i = 1, n do if norm(V[i]) > 1e-3 * size then first = first or i end end
  local S = { center = c, order = 1, axes = {}, size = size }
  if not first then return S end
  local tol = 1e-4 * size
  local function at(i) return V[(i - 1) % n + 1] end
  local function fits(a, map, m)
    if abs(norm(a) - 1) > 1e-4 then return false end
    for i = 1, n do if norm(sub(mul(a, m and conj(V[i]) or V[i]), at(map(i)))) > tol then return false end end
    return true
  end
  for k = 1, n - 1 do
    local a = div(at(first + k), V[first])
    if fits(a, function(i) return i + k end) then S.order = S.order + 1 end
  end
  for k = 0, n - 1 do
    local a = div(at(k - first), conj(V[first]))
    if fits(a, function(i) return k - i end, true) then S.axes[#S.axes + 1] = atan(a[2], a[1]) / 2 end
  end
  for i, w in ipairs(S.axes) do S.axes[i] = w % pi if S.axes[i] > pi - 1e-6 then S.axes[i] = 0 end end
  table.sort(S.axes)
  for i, w in ipairs(S.axes) do local u = unit(w) S.axes[i] = { sub(c, u), add(c, u) } end
  return S
end
return I
