-- hhgym-base-oscillation.lua -- Schwingungen: Feder-, Fadenpendel, gekoppelte Schwinger
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Vereinbarungen: Winkel im Bogenmass, eine Laengen- und eine Zeiteinheit, keine Farben.
-- w0 = Eigenkreisfrequenz ohne Daempfung, d = Abklingkonstante (x'' + 2 d x' + ...).
-- Alle Loesungen gelten ab t = 0.
--
--   S.linear{w0,d,x0,v0,a,wd,phid}   x'' + 2d x' + w0^2 x = a cos(wd t + phid), geschlossen geloest
--   S.friction{w0,ar,x0}             trockene Reibung mit der Verzoegerung ar, aus der Ruhe
--   S.pendulum{w0,d,x0,v0,a,wd,phid} x'' + 2d x' + w0^2 sin x = a cos(wd t + phid)
--   S.numeric(acc, x0, v0, h)        x'' = acc(x, v, t), Runge-Kutta mit Schrittweite h
--     Ergebnis o: o.x(t), o.v(t); o.w Kreisfrequenz der Bewegung (oder nil),
--       o.psi(t) -> re, im mit Im psi = x und |psi| = Einhuellende (nur linear)
--   S.pendulumperiod(w0, x0, v0)     genaue Periode; bei Ueberschlag Zeit je Umlauf
--   S.response(w0, d, wd)            Amplitude je Erregerbeschleunigung, Phasenverzoegerung
--   S.resonance(w0, d)               Kreisfrequenz des Maximums (0, wenn keines)
--   S.eigen(M)                       Eigenwerte (steigend) und -vektoren einer symmetrischen Matrix
--   S.coupled{K, d, x0, v0}          x'' + 2d x' + K x = 0 (K symmetrisch): Liste der Schwinger
--       und Eigenschwingungen { w = ..., vec = {...} }
local S = {}
local N = require("hhgym-base-num")
local sin, cos, exp, sqrt, abs, pi = math.sin, math.cos, math.exp, math.sqrt, math.abs, math.pi

function S.response(w0, d, wd)
  local p, q = w0 * w0 - wd * wd, 2 * d * wd
  return 1 / sqrt(p * p + q * q), math.atan(q, p)
end
function S.resonance(w0, d)
  local q = w0 * w0 - 2 * d * d
  return q > 0 and sqrt(q) or 0
end

-- freie gedaempfte Schwingung; Rueckgabe x, v, psi, w
local function free(w0, d, x0, v0)
  local q = w0 * w0 - d * d
  if q > 1e-12 * w0 * w0 then
    local w = sqrt(q)
    local b = (v0 + d * x0) / w
    return function(t) return exp(-d * t) * (x0 * cos(w * t) + b * sin(w * t)) end,
      function(t)
        return exp(-d * t) * ((b * w - d * x0) * cos(w * t) - (x0 * w + d * b) * sin(w * t))
      end,
      -- x0 cos + b sin = R sin(wt + p); psi = -R exp(-i (wt + p))
      function(t)
        local e, c, s = exp(-d * t), cos(w * t), sin(w * t)
        return e * (x0 * s - b * c), e * (x0 * c + b * s)
      end, w
  elseif q >= -1e-12 * w0 * w0 then
    local b = v0 + d * x0
    return function(t) return exp(-d * t) * (x0 + b * t) end,
      function(t) return exp(-d * t) * (b - d * (x0 + b * t)) end
  end
  local k = sqrt(-q)
  local r1, r2 = -d + k, -d - k
  local A = (v0 - r2 * x0) / (r1 - r2)
  local B = x0 - A
  return function(t) return A * exp(r1 * t) + B * exp(r2 * t) end,
    function(t) return A * r1 * exp(r1 * t) + B * r2 * exp(r2 * t) end
end

function S.linear(p)
  local w0, d, x0, v0 = p.w0, p.d or 0, p.x0 or 0, p.v0 or 0
  local a, wd, ph = p.a or 0, p.wd or p.w0, p.phid or 0
  if a == 0 then
    local x, v, psi, w = free(w0, d, x0, v0)
    return { x = x, v = v, psi = psi, w = w }
  end
  local xs, vs, As, lag
  if d == 0 and abs(wd - w0) < 1e-9 * w0 then      -- ungedaempfte Resonanz: linear wachsend
    xs = function(t) return a * t / (2 * w0) * sin(w0 * t + ph) end
    vs = function(t) return a / (2 * w0) * (sin(w0 * t + ph) + w0 * t * cos(w0 * t + ph)) end
  else
    local r
    r, lag = S.response(w0, d, wd)
    As = a * r
    xs = function(t) return As * cos(wd * t + ph - lag) end
    vs = function(t) return -As * wd * sin(wd * t + ph - lag) end
  end
  local fx, fv = free(w0, d, x0 - xs(0), v0 - vs(0))
  return { x = function(t) return xs(t) + fx(t) end, v = function(t) return vs(t) + fv(t) end,
    w = wd, steady = xs, As = As, lag = lag }
end

function S.friction(p)
  local w, s, x0 = p.w0, p.ar / p.w0 ^ 2, p.x0
  local T2 = pi / w
  local sg, A = x0 < 0 and -1 or 1, abs(x0)
  -- Halbschwingung n um die Mitte sg*(-1)^n*s, Amplitude A - (2n+1)s
  local last = math.max(0, math.ceil((A - s) / (2 * s) - 1e-9))
  local function part(t)
    local n = math.floor(t / T2)
    if n >= last then return nil, sg * (last % 2 == 0 and 1 or -1) * (A - 2 * last * s) end
    return n, sg * (n % 2 == 0 and 1 or -1), A - (2 * n + 1) * s, t - n * T2
  end
  return { w = w, stop = last * T2,
    x = function(t)
      local n, e, R, u = part(t)
      if not n then return e end
      return e * (s + R * cos(w * u))
    end,
    v = function(t)
      local n, e, R, u = part(t)
      if not n then return 0 end
      return -e * R * w * sin(w * u)
    end,
    envelope = function(t) return math.max(A - 2 * s * t / T2, 0) end }
end

-- Bahn wird nach Bedarf verlaengert; dazwischen kubische Hermite-Interpolation
function S.numeric(acc, x0, v0, h)
  local X, V, A = { x0 }, { v0 }, { acc(x0, v0, 0) }
  local function upto(n)
    for i = #X, n do
      local t, x, v, a1 = (i - 1) * h, X[i], V[i], A[i]
      local v2 = v + h / 2 * a1
      local a2 = acc(x + h / 2 * v, v2, t + h / 2)
      local v3 = v + h / 2 * a2
      local a3 = acc(x + h / 2 * v2, v3, t + h / 2)
      local v4 = v + h * a3
      local a4 = acc(x + h * v3, v4, t + h)
      X[i + 1] = x + h / 6 * (v + 2 * v2 + 2 * v3 + v4)
      V[i + 1] = v + h / 6 * (a1 + 2 * a2 + 2 * a3 + a4)
      A[i + 1] = acc(X[i + 1], V[i + 1], t + h)
    end
  end
  local function hermite(P, D, t)
    t = math.max(t, 0)
    local i = math.floor(t / h) + 1
    if i > 2000000 then return 0 / 0 end
    if i + 1 > #X then upto(i + 1) end
    local u = t / h - (i - 1)
    local a, b = P[i], P[i + 1]
    local c, d = h * D[i], h * D[i + 1]
    return a + u * (c + u * (3 * (b - a) - 2 * c - d + u * (2 * (a - b) + c + d)))
  end
  return { x = function(t) return hermite(X, V, t) end, v = function(t) return hermite(V, A, t) end }
end

function S.pendulumperiod(w0, x0, v0)
  local m = sin(x0 / 2) ^ 2 + ((v0 or 0) / (2 * w0)) ^ 2
  if abs(m - 1) < 1e-12 then return math.huge end
  if m < 1 then return 4 / w0 * N.ellipK(m) end
  return 2 / (w0 * sqrt(m)) * N.ellipK(1 / m), true
end
function S.pendulum(p)
  local w0, d, a, wd, ph = p.w0, p.d or 0, p.a or 0, p.wd or p.w0, p.phid or 0
  local x0, v0 = p.x0 or 0, p.v0 or 0
  local o = S.numeric(function(x, v, t)
    return -w0 * w0 * sin(x) - 2 * d * v + (a ~= 0 and a * cos(wd * t + ph) or 0)
  end, x0, v0, 2 * pi / math.max(w0, a ~= 0 and wd or 0) / 240)
  if a ~= 0 then o.w = wd
  else
    local T = S.pendulumperiod(w0, x0, v0)
    o.w = T < math.huge and 2 * pi / T or nil
  end
  return o
end

-- Jacobi-Verfahren
function S.eigen(M)
  local n, A, V = #M, {}, {}
  for i = 1, n do
    A[i], V[i] = {}, {}
    for j = 1, n do A[i][j] = M[i][j]; V[i][j] = i == j and 1 or 0 end
  end
  for _ = 1, 100 do
    local off, dia = 0, 1e-300
    for i = 1, n do
      dia = dia + A[i][i] ^ 2
      for j = i + 1, n do off = off + A[i][j] ^ 2 end
    end
    if off <= 1e-30 * dia then break end
    for p = 1, n - 1 do
      for q = p + 1, n do
        if A[p][q] ~= 0 then
          local th = (A[q][q] - A[p][p]) / (2 * A[p][q])
          local t = (th >= 0 and 1 or -1) / (abs(th) + sqrt(th * th + 1))
          local c = 1 / sqrt(t * t + 1)
          local s = t * c
          for k = 1, n do
            local x, y = A[k][p], A[k][q]
            A[k][p], A[k][q] = c * x - s * y, s * x + c * y
          end
          for k = 1, n do
            local x, y = A[p][k], A[q][k]
            A[p][k], A[q][k] = c * x - s * y, s * x + c * y
          end
          for k = 1, n do
            local x, y = V[k][p], V[k][q]
            V[k][p], V[k][q] = c * x - s * y, s * x + c * y
          end
        end
      end
    end
  end
  local r = {}
  for j = 1, n do
    local v = {}
    for i = 1, n do v[i] = V[i][j] end
    -- Vorzeichen: erste nennenswerte Komponente positiv
    for i = 1, n do
      if abs(v[i]) > 1e-9 then
        if v[i] < 0 then for k = 1, n do v[k] = -v[k] end end
        break
      end
    end
    r[j] = { value = A[j][j], vec = v }
  end
  table.sort(r, function(a, b) return a.value < b.value end)
  return r
end

function S.coupled(p)
  local E, d, n = S.eigen(p.K), p.d or 0, #p.K
  local modes = {}
  for j, e in ipairs(E) do
    local q0, u0 = 0, 0
    for i = 1, n do
      q0 = q0 + e.vec[i] * (p.x0[i] or 0)
      u0 = u0 + e.vec[i] * (p.v0 and p.v0[i] or 0)
    end
    local x, v, psi, w = free(sqrt(math.max(e.value, 1e-300)), d, q0, u0)
    modes[j] = { w = sqrt(math.max(e.value, 0)), vec = e.vec, x = x, v = v, psi = psi, wd = w, weight = abs(q0) + abs(u0) }
  end
  local out = {}
  for i = 1, n do
    local function mix(key)
      return function(t)
        local s = 0
        for _, m in ipairs(modes) do s = s + m.vec[i] * m[key](t) end
        return s
      end
    end
    local ok = true
    for _, m in ipairs(modes) do ok = ok and m.psi ~= nil end
    out[i] = { x = mix("x"), v = mix("v"), psi = ok and function(t)
      local re, im = 0, 0
      for _, m in ipairs(modes) do
        local a, b = m.psi(t)
        re, im = re + m.vec[i] * a, im + m.vec[i] * b
      end
      return re, im
    end or nil }
  end
  return out, modes
end

return S
