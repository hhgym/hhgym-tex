-- hhgym-waves.lua -- Wellenrechnung ohne Bezug auf ein Medium (Seil, Wasser, Schall, Licht)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Vereinbarungen
--   * Komplexe Schreibweise psi = A*exp(i*(k*r - w*t + phi)); die Auslenkung ist
--     Im psi, also A*sin(k*x - w*t + phi). |psi| ist die Einhuellende, |psi|^2 die
--     Intensitaet (ohne Faktor 1/2).
--   * Winkel im Bogenmass, alle Laengen in einer Einheit, alle Zeiten in einer
--     Einheit; Umrechnen (nm, mm, Grad) ist Sache des Pakets. Keine Farben.
--
-- Eindimensional (Wellenobjekte)
--   W.harmonic{A,k,w,phi,dir,damp,tdamp,start,shape}  fortschreitende Welle
--   W.pulse{A,c,width,x0,dir,shape}                   Wellenberg
--   W.packet{A,k0,dk,omega=f(k),n,x0,phi}             Wellengruppe mit Dispersion
--   W.custom(f)                                       eigene Funktion f(x,t)
--   W.reflect(o, L, r)   Reflexion bei x = L mit dem Faktor r (-1 festes, 1 loses Ende)
--   W.sum{o1, o2, ...}   Ueberlagerung
--     Objekt o: o.f(x,t) Auslenkung, o.psi(x,t) -> re, im (oder nil),
--       o.breaksx(t,a,b), o.breakst(x,a,b) Knick- und Sprungstellen,
--       o.hx, o.ht Schrittweiten zum Abtasten, o.k, o.w, o.c, o.A, o.dir, o.members,
--       o.xmin, o.xmax Grenzen (Reflexionsstelle)
--   W.nodes(o, a, b, t)  Knoten und Baeuche der Einhuellenden
--   W.junction(c1, c2)   Reflexions- und Durchlassfaktor beim Wechsel des Traegers
--   W.resonance(L, c, ends, n)   Eigenschwingung ("fixed", "free", "mixed")
--   W.beat(f1, f2), W.dispersion(name, opts), W.groupspeed(omega, k)
-- Eben
--   W.field(sources, k, damp) -> U(x,y) = re, im (ohne Zeitfaktor)
--   W.at(re, im, wt)     Momentwert zur Zeit t
--   W.crests(k, phi, wt, rmax, trough)   Radien der Wellenberge einer Quelle
--   W.hyperbolas(s1, s2, k)   Orte der Verstaerkung und Ausloeschung zweier Quellen
--   W.huygens{point=, arrival=, a=, b=, speed=, t=, n=, side=}   Elementarwellen, Einhuellende
--   W.refract(alpha, c1, c2), W.trace(c, x, y, theta, t, n)   Brechung, Strahl bei c(x,y)
-- Bewegte Quelle
--   W.doppler(f, c, vs, vo), W.movingfronts{path=, c=, t=, dt=, n=}, W.mach(c, v)
local W = {}
local sin, cos, exp, sqrt, abs, pi, floor, ceil = math.sin, math.cos, math.exp, math.sqrt, math.abs,
  math.pi, math.floor, math.ceil
local min, max, atan, asin, huge = math.min, math.max, math.atan, math.asin, math.huge
local N = require("hhgym-num")

local function none() return {} end
local function merge(...)
  local r = {}
  for _, l in ipairs({ ... }) do for _, x in ipairs(l) do r[#r + 1] = x end end
  return r
end

-----------------------------------------------------------------------------
-- 1. Eindimensionale Wellen
-----------------------------------------------------------------------------
-- Wellenformen mit Periode 2 pi und Hoehe 1: Funktion und Knickstellen
local shapes = {
  sine = { sin, {} },
  square = { function(q) return q % (2 * pi) < pi and 1 or -1 end, { 0, pi } },
  triangle = { function(q)
    q = q % (2 * pi) / (pi / 2)
    if q < 1 then return q elseif q < 3 then return 2 - q end
    return q - 4 end, { pi / 2, 3 * pi / 2 } },
  sawtooth = { function(q) return ((q + pi) % (2 * pi)) / pi - 1 end, { pi } },
}
W.shapes = shapes

-- alle x in [a,b] mit u*x + v = q (mod 2 pi) fuer q in list
local function phases(list, u, v, a, b)
  local r = {}
  if u == 0 then return r end
  for _, q in ipairs(list) do
    local m1, m2 = (u * a + v - q) / (2 * pi), (u * b + v - q) / (2 * pi)
    if m1 > m2 then m1, m2 = m2, m1 end
    if m2 - m1 < 5000 then
      for m = ceil(m1), floor(m2) do r[#r + 1] = (q + 2 * pi * m - v) / u end
    end
  end
  return r
end

function W.harmonic(p)
  local A, k, w, phi, s = p.A or 1, p.k or 2 * pi, p.w or 2 * pi, p.phi or 0, p.dir or 1
  local g, gt, st, x0 = p.damp or 0, p.tdamp or 0, p.start, p.start or 0
  local c = w / k
  local shape = shapes[p.shape or "sine"] or shapes.sine
  local S = shape[1]
  local function amp(x, t)
    if st and s * (x - x0) > c * t + 1e-12 then return 0 end
    local e = A
    if g ~= 0 then e = e * exp(-g * s * (x - x0)) end
    if gt ~= 0 then e = e * exp(-gt * t) end
    return e
  end
  local o = { kind = "harmonic", A = A, k = k, w = w, phi = phi, dir = s, c = c, damp = g, tdamp = gt,
    shape = p.shape or "sine", hx = pi / 6 / k, ht = pi / 6 / w }
  function o.f(x, t) return amp(x, t) * S(k * x - s * w * t + phi) end
  if shape == shapes.sine then
    function o.psi(x, t)
      local e, q = amp(x, t), k * x - s * w * t + phi
      -- links laufend: sin q = Im(-exp(-i q)), damit der Zeitfaktor immer exp(-iwt) ist
      return s * e * cos(q), e * sin(q)
    end
  end
  function o.breaksx(t, a, b)
    return merge(phases(shape[2], k, phi - s * w * t, a, b), st and { x0 + s * c * t } or {})
  end
  function o.breakst(x, a, b)
    return merge(phases(shape[2], -s * w, k * x + phi, a, b), st and { s * (x - x0) / c } or {})
  end
  return o
end

-- Wellenberge: g(q), q in Einheiten der Breite, vorn = positiv
local pulses = {
  gauss = { function(q) return exp(-4 * math.log(2) * q * q) end, {} },
  ["half sine"] = { function(q) return abs(q) < 0.5 and cos(pi * q) or 0 end, { -0.5, 0.5 } },
  triangle = { function(q) return max(0, 1 - 2 * abs(q)) end, { -0.5, 0, 0.5 } },
  square = { function(q) return abs(q) < 0.5 and 1 or 0 end, { -0.5, 0.5 } },
  sawtooth = { function(q) return abs(q) < 0.5 and q + 0.5 or 0 end, { -0.5, 0.5 } },
  sine = { function(q) return abs(q) < 0.5 and -sin(2 * pi * q) or 0 end, { -0.5, 0.5 } },
}
W.pulses = pulses

function W.pulse(p)
  local A, c, b, x0, s = p.A or 1, p.c or 1, p.width or 1, p.x0 or 0, p.dir or 1
  local g = pulses[p.shape or "gauss"] or pulses.gauss
  local G, B = g[1], g[2]
  local o = { kind = "pulse", A = A, c = c, width = b, dir = s, hx = b / 14, ht = b / 14 / c }
  function o.f(x, t) return A * G((s * (x - x0) - c * t) / b) end
  function o.breaksx(t)
    local r = {}
    for i, q in ipairs(B) do r[i] = x0 + s * (q * b + c * t) end
    return r
  end
  function o.breakst(x)
    local r = {}
    for i, q in ipairs(B) do r[i] = (s * (x - x0) - q * b) / c end
    return r
  end
  return o
end

-- Wellengruppe: n Wellen mit gaussverteilten Wellenzahlen um k0 (Breite dk)
function W.packet(p)
  local k0, dk, n, x0 = p.k0, p.dk, p.n or 41, p.x0 or 0
  local om = p.omega or function(k) return k end
  local L, tot = {}, 0
  for i = 1, n do
    local z = -3 + 6 * (i - 1) / (n - 1)
    local k = k0 + z * dk
    if k > 1e-9 * k0 then
      local a = exp(-z * z / 2)
      tot = tot + a
      L[#L + 1] = { a, k, om(k) }
    end
  end
  local A, phi = (p.A or 1) / tot, p.phi or 0
  local w0 = om(k0)
  local o = { kind = "packet", A = p.A or 1, k = k0, w = w0, c = w0 / k0, dir = 1, hx = pi / 7 / k0,
    ht = pi / 7 / w0, breaksx = none, breakst = none }
  o.cg = W.groupspeed(om, k0)
  function o.psi(x, t)
    local re, im = 0, 0
    for _, q in ipairs(L) do
      local h = q[2] * (x - x0) - q[3] * t + phi
      re, im = re + q[1] * cos(h), im + q[1] * sin(h)
    end
    return A * re, A * im
  end
  function o.f(x, t) local _, y = o.psi(x, t) return y end
  return o
end

function W.custom(f, hx, ht)
  return { kind = "custom", f = f, hx = hx or 0.05, ht = ht or 0.05, breaksx = none, breakst = none }
end

-- Reflexion bei x = L: u'(x,t) = r u(2L - x, t)
function W.reflect(o, L, r)
  r = r or -1
  local q = { kind = "reflect", A = o.A and abs(r) * o.A, k = o.k, w = o.w, c = o.c, cg = o.cg, hx = o.hx, ht = o.ht,
    dir = -(o.dir or 1), damp = o.damp, tdamp = o.tdamp }
  if (o.dir or 1) > 0 then q.xmax = L else q.xmin = L end
  if o.phi and o.kind ~= "packet" then  -- u' = |r| A sin(k x + ... + phi')
    q.phi = (r < 0 and 0 or pi) - 2 * o.k * L - o.phi
    q.shape = o.shape
  end
  function q.f(x, t) return r * o.f(2 * L - x, t) end
  if o.psi then
    function q.psi(x, t) local a, b = o.psi(2 * L - x, t) return r * a, r * b end
  end
  function q.breaksx(t, a, b)
    local s = {}
    for i, x in ipairs(o.breaksx(t, 2 * L - b, 2 * L - a)) do s[i] = 2 * L - x end
    return s
  end
  function q.breakst(x, a, b) return o.breakst(2 * L - x, a, b) end
  if o.members then
    q.members = {}
    for i, m in ipairs(o.members) do q.members[i] = W.reflect(m, L, r) end
  end
  return q
end

function W.sum(L)
  local o = { kind = "sum", members = L, hx = huge, ht = huge }
  local psi = #L > 0
  for i, m in ipairs(L) do
    o.hx, o.ht = min(o.hx, m.hx), min(o.ht, m.ht)
    if not m.psi then psi = false end
    if m.xmax then o.xmax = min(o.xmax or huge, m.xmax) end
    if m.xmin then o.xmin = max(o.xmin or -huge, m.xmin) end
    for _, key in ipairs({ "k", "w", "c" }) do
      local v = m[key]
      if i == 1 then o[key] = v
      elseif not (v and o[key] and abs(v - o[key]) <= 1e-9 * abs(v)) then o[key] = false end
    end
  end
  for _, key in ipairs({ "k", "w", "c" }) do o[key] = o[key] or nil end
  if o.hx == huge then o.hx, o.ht = 1, 1 end
  function o.f(x, t)
    local s = 0
    for _, m in ipairs(L) do s = s + m.f(x, t) end
    return s
  end
  if psi then
    function o.psi(x, t)
      local a, b = 0, 0
      for _, m in ipairs(L) do
        local u, v = m.psi(x, t)
        a, b = a + u, b + v
      end
      return a, b
    end
  end
  function o.breaksx(t, a, b)
    local r = {}
    for _, m in ipairs(L) do r = merge(r, m.breaksx(t, a, b)) end
    return r
  end
  function o.breakst(x, a, b)
    local r = {}
    for _, m in ipairs(L) do r = merge(r, m.breakst(x, a, b)) end
    return r
  end
  return o
end

-- Einhuellende |psi|
function W.envelope(o, x, t)
  local a, b = o.psi(x, t)
  return sqrt(a * a + b * b)
end

-- Extremstellen der Einhuellenden in [a,b], Raender eingeschlossen.
-- Knoten: Minima; .y ist die Amplitude dort (0 bei vollstaendiger Ausloeschung)
function W.nodes(o, a, b, t)
  local e = o.hx
  local function h(x) local u, v = o.psi(x, t or 0) return u * u + v * v end
  local lo, hi = h(a), h(a)
  local n = max(8, ceil((b - a) / e * 2))
  for i = 0, n do local y = h(a + (b - a) * i / n) lo, hi = min(lo, y), max(hi, y) end
  local nodes, bellies = {}, {}
  if hi - lo < 1e-9 * hi or hi == 0 then return nodes, bellies end
  for _, q in ipairs(N.extrema(h, a - e, b + e, ceil((b - a + 2 * e) / e * 4))) do
    if q.x > a - 1e-5 * e and q.x < b + 1e-5 * e then
      local l = q.kind == "min" and nodes or bellies
      l[#l + 1] = { x = min(b, max(a, q.x)), y = sqrt(max(0, q.y)) }
    end
  end
  return nodes, bellies
end

-- Uebergang zwischen zwei Seilen gleicher Spannung (c1 -> c2)
function W.junction(c1, c2) return (c2 - c1) / (c2 + c1), 2 * c2 / (c1 + c2) end

-- n-te Eigenschwingung; mixed: ein festes, ein loses Ende (n = 1, 2, 3 ... -> 1, 3, 5 Viertel)
function W.resonance(L, c, ends, n)
  local q = ends == "mixed" and (2 * n - 1) or 2 * n     -- Laenge in Viertelwellen
  local lam = 4 * L / q
  local r = { lambda = lam, k = 2 * pi / lam, f = c / lam, nodes = {}, antinodes = {} }
  for i = 0, q do
    local node = (i % 2 == 0) == (ends ~= "free")
    local l = node and r.nodes or r.antinodes
    l[#l + 1] = i * lam / 4
  end
  return r
end

function W.beat(f1, f2)
  local d = abs(f1 - f2)
  return { mean = (f1 + f2) / 2, beat = d, period = d > 0 and 1 / d or huge }
end

-- Dispersionsbeziehungen w(k)
function W.dispersion(name, q)
  q = q or {}
  local c, g, h, sg = q.c or 1, q.g or 9.81, q.depth, q.tension or 0   -- tension = sigma/rho
  if name == "deep water" then return function(k) return sqrt(g * k) end end
  if name == "water" then
    return function(k)
      local e = h and exp(-2 * k * h) or 0
      return sqrt((g * k + sg * k ^ 3) * (1 - e) / (1 + e))
    end
  end
  if name == "capillary" then return function(k) return sqrt(sg * k ^ 3) end end
  return function(k) return c * k end
end
function W.groupspeed(om, k)
  local h = 1e-4 * k
  return (om(k + h) - om(k - h)) / (2 * h)
end

-----------------------------------------------------------------------------
-- 2. Ebene Wellenfelder
-----------------------------------------------------------------------------
-- Quelle: { x, y, A, phi, decay = 0 | 0.5 | 1, dir = Winkel (ebene Welle statt Punktquelle) }
--   decay: Amplitude ~ r^-decay (0.5 Wasserwelle, 1 Kugelwelle), A gilt bei r = 1
function W.field(S, k, damp)
  local g, r0 = damp or 0, 0.1 * 2 * pi / k
  return function(x, y)
    local re, im = 0, 0
    for _, s in ipairs(S) do
      local dx, dy = x - (s.x or 0), y - (s.y or 0)
      local a, r = s.A or 1, nil
      if s.dir then r = dx * cos(s.dir) + dy * sin(s.dir)
      else
        r = sqrt(dx * dx + dy * dy)
        local d = s.decay or 0
        if d ~= 0 then a = a * max(r, r0) ^ -d end
      end
      if g ~= 0 then a = a * exp(-g * r) end
      local q = k * r + (s.phi or 0)
      re, im = re + a * cos(q), im + a * sin(q)
    end
    return re, im
  end
end
function W.at(re, im, wt) return im * cos(wt) - re * sin(wt) end   -- Im(U exp(-iwt))

-- Radien der Wellenberge (trough: Wellentaeler); ohne vorauslaufende Welle bei r > w t/k,
-- falls started = true
function W.crests(k, phi, wt, rmax, trough, started)
  local q, r = (trough and 1.5 or 0.5) * pi, {}
  if started then rmax = min(rmax, wt / k) end
  local m = ceil((-wt + phi - q) / (2 * pi) - 1e-9)
  while true do
    local x = (q + 2 * pi * m + wt - phi) / k
    if x > rmax then return r end
    if x > 1e-9 then r[#r + 1] = x end
    m = m + 1
  end
end

-- Kurven r1 - r2 = d fester Phasendifferenz: kind = "max" (Verstaerkung) oder "min"
function W.hyperbolas(s1, s2, k)
  local ex, ey = s2.x - s1.x, s2.y - s1.y
  local d = sqrt(ex * ex + ey * ey)
  ex, ey = ex / d, ey / d
  local mx, my = (s1.x + s2.x) / 2, (s1.y + s2.y) / 2
  local lam, del = 2 * pi / k, ((s1.phi or 0) - (s2.phi or 0)) / (2 * pi)
  local out = {}
  for j = ceil(2 * (del - d / lam) - 1e-9), floor(2 * (del + d / lam) + 1e-9) do
    local D = max(-d, min(d, (j / 2 - del) * lam))
    local a, b = D / 2, sqrt(max(0, d * d - D * D)) / 2
    out[#out + 1] = { kind = j % 2 == 0 and "max" or "min", m = j / 2, diff = D, a = a, b = b,
      asymptote = atan(b, a),     -- Winkel zur Verbindungslinie s1 -> s2
      point = function(u)
        local p, q = a * (exp(u) + exp(-u)) / 2, b * (exp(u) - exp(-u)) / 2
        return mx + p * ex - q * ey, my + p * ey + q * ex
      end }
  end
  return out
end

-- Huygens: auf der Linie point(s) treffen Wellen zur Zeit arrival(s) ein; von dort laufen
-- Elementarwellen mit speed (Zahl oder Funktion von x, y). Einhuellende zur Zeit t:
--   P + c (t - T) n,  n = c T' e + side sqrt(1 - c^2 T'^2) m
-- (e Tangente, m Normale links davon, ' Ableitung nach der Bogenlaenge). Daraus folgen
-- Reflexions- und Brechungsgesetz; |c T'| > 1 heisst Totalreflexion (Punkt fehlt).
function W.huygens(q)
  local P, T, a, b = q.point, q.arrival or function() return 0 end, q.a or 0, q.b or 1
  local c, t, n, side = q.speed or 1, q.t, q.n or 9, q.side or 1
  local cf = type(c) == "function" and c or function() return c end
  local h = 1e-5 * (b - a)
  local wavelets, front = {}, {}
  local function at(s)
    local x, y = P(s)
    local x1, y1 = P(s - h)
    local x2, y2 = P(s + h)
    local dx, dy = x2 - x1, y2 - y1
    local l = sqrt(dx * dx + dy * dy)
    local ts = (T(s + h) - T(s - h)) / l
    local v, r = cf(x, y), nil
    r = v * (t - T(s))
    if r < 0 then return x, y, r end
    local u = v * ts
    if abs(u) > 1 then return x, y, r end
    local z = side * sqrt(1 - u * u)
    dx, dy = dx / l, dy / l
    local nx, ny = u * dx - z * dy, u * dy + z * dx
    return x, y, r, x + r * nx, y + r * ny, nx, ny
  end
  for i = 1, n do
    local x, y, r = at(n > 1 and a + (b - a) * (i - 1) / (n - 1) or a)
    if r > 0 then wavelets[#wavelets + 1] = { x = x, y = y, r = r } end
  end
  local m = q.samples or 100
  for i = 0, m do
    local _, _, _, u, v, nx, ny = at(a + (b - a) * i / m)
    if u then front[#front + 1] = { u, v, nx = nx, ny = ny } end
  end
  return wavelets, front
end

-- Brechungswinkel zum Lot; nil bei Totalreflexion
function W.refract(alpha, c1, c2)
  local s = sin(alpha) * c2 / c1
  if abs(s) > 1 then return nil end
  return asin(s)
end
-- Strahl in einem Medium mit stetig veraenderlicher Geschwindigkeit c(x,y), n Schritte (RK4);
-- Orte gleicher Laufzeit vieler Strahlen bilden die Wellenfront
function W.trace(c, x, y, th, t, n)
  n = n or 100
  local dt, h = t / n, 1e-4
  local function F(u, v, q)
    local cx, cy = (c(u + h, v) - c(u - h, v)) / (2 * h), (c(u, v + h) - c(u, v - h)) / (2 * h)
    local s, k, z = sin(q), cos(q), c(u, v)
    return z * k, z * s, cx * s - cy * k
  end
  local path = { { x, y, th = th } }
  for _ = 1, n do
    local a1, b1, d1 = F(x, y, th)
    local a2, b2, d2 = F(x + dt / 2 * a1, y + dt / 2 * b1, th + dt / 2 * d1)
    local a3, b3, d3 = F(x + dt / 2 * a2, y + dt / 2 * b2, th + dt / 2 * d2)
    local a4, b4, d4 = F(x + dt * a3, y + dt * b3, th + dt * d3)
    x, y = x + dt / 6 * (a1 + 2 * a2 + 2 * a3 + a4), y + dt / 6 * (b1 + 2 * b2 + 2 * b3 + b4)
    th = th + dt / 6 * (d1 + 2 * d2 + 2 * d3 + d4)
    path[#path + 1] = { x, y, th = th }
  end
  return path
end

-----------------------------------------------------------------------------
-- 3. Bewegte Quelle
-----------------------------------------------------------------------------
-- vs, vo > 0: Quelle bzw. Beobachter bewegt sich auf den anderen zu
function W.doppler(f, c, vs, vo)
  vs, vo = vs or 0, vo or 0
  if vs >= c then return nil end
  return f * (c + vo) / (c - vs)
end
-- Wellenfronten zur Zeit t, ausgesandt bei t0 = t, t - dt, ...: Mittelpunkt und Radius
function W.movingfronts(q)
  local out = {}
  for i = 0, (q.n or 10) do
    local t0 = q.t - i * q.dt
    if q.from and t0 < q.from - 1e-9 then break end
    local x, y = q.path(t0)
    out[#out + 1] = { x = x, y = y, r = q.c * (q.t - t0), t = t0 }
  end
  return out
end
-- halber Oeffnungswinkel des Mach-Kegels (nil unterhalb der Wellengeschwindigkeit)
function W.mach(c, v) if v > c then return asin(c / v) end end

return W
