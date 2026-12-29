-- hhgym-relativity-calc-relativity.lua -- Spezielle Relativitaetstheorie: Formeln ohne Zeichnung
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Einheiten mit c = 1: Geschwindigkeiten als Bruchteil von c, Zeiten als Laengen c*t.
-- Ereignisse {x, t}. Ein Bezugssystem ist { v =, x0 =, t0 = }: Geschwindigkeit und
-- Ursprung im Grundsystem.
--
--   local R = require('hhgym-relativity-calc-relativity')
--   R.gamma(v), R.add(u, v), R.relative(u, v) (u aus Sicht von v), R.rapidity(v),
--   R.doppler(v)            Faktor k der Empfangsabstaende, v > 0: Entfernung
--   R.boost(e, v)           Lorentz-Transformation in ein System mit Geschwindigkeit v
--   R.tosys(F, e), R.fromsys(F, e)   Grundsystem -> F und zurueck
--   R.compose(F, v, x0, t0) System, das sich in F mit v bewegt (Ursprung in F-Koordinaten)
--   R.interval(a, b)        s^2 = dt^2 - dx^2, dazu 'time', 'space' oder 'light'
--   R.tilt(u)               Steigung der x-Achse eines Systems mit Geschwindigkeit u
--   R.armtime(b, a, contraction)  Laufzeit hin und zurueck in einem Interferometerarm der
--                           Laenge 1 nach der Aethertheorie; b: Geschwindigkeit, a: Winkel
--                           zwischen Arm und Bewegung (Bogenmass), auch mit Lorentz-Kontraktion
--   R.drag(n, v)            Geschwindigkeit von Licht in stroemendem Wasser (Brechzahl n)
--   R.shift(v, a)           Dopplerfaktor f_E/f_S einer mit v bewegten Quelle fuer Licht, das im
--                           System des Empfaengers im Winkel a zur Bewegung ausgesandt wird
--   R.aberrate(a, v)        Winkel a einer Lichtrichtung in einem System, das sich mit v in
--                           Richtung a = 0 bewegt
--   R.seen(x, d, v)         Ort, an dem ein mit v bewegter Punkt gesehen wird: x sein Ort jetzt,
--                           d der Abstand seiner Bahn vom Beobachter (bei x = 0)
--   R.kinspeed(T)           Geschwindigkeit zur kinetischen Energie T (in Einheiten m c^2)
--   R.particle(m, v)        { m =, p =, E = } mit c = 1; R.combine(...) Summe mehrerer Teilchen,
--                           m ist dann die invariante Masse; R.move(q, v) dasselbe Teilchen in
--                           einem System mit der Geschwindigkeit v
--   R.elastic(a, b)         gerader elastischer Stoss, R.split(q, m1, m2) Zerfall in zwei Teile
--   R.compton(e, a)         Energie nach Compton-Streuung um a (Einheiten m c^2), Rueckstosswinkel
--   R.accelerated(a, s)     x, t, v nach der Eigenzeit s bei der Eigenbeschleunigung a
--   R.galilei               dieselben Funktionen fuer die Galilei-Transformation
--                           (absolute Zeit, Geschwindigkeiten addieren sich)
local R = {}
local sqrt, abs, log = math.sqrt, math.abs, math.log

function R.gamma(v) return 1 / sqrt(1 - v * v) end
function R.add(u, v) return (u + v) / (1 + u * v) end
function R.relative(u, v) return (u - v) / (1 - u * v) end
function R.rapidity(v) return 0.5 * log((1 + v) / (1 - v)) end
function R.doppler(v) return sqrt((1 + v) / (1 - v)) end
function R.boost(e, v)
  local g = R.gamma(v)
  return { g * (e[1] - v * e[2]), g * (e[2] - v * e[1]) }
end
function R.tosys(F, e) return R.boost({ e[1] - F.x0, e[2] - F.t0 }, F.v) end
function R.fromsys(F, e)
  local p = R.boost(e, -F.v)
  return { p[1] + F.x0, p[2] + F.t0 }
end
function R.compose(F, v, x0, t0)
  local o = R.fromsys(F, { x0 or 0, t0 or 0 })
  return { v = R.add(v, F.v), x0 = o[1], t0 = o[2] }
end
function R.interval(a, b)
  local dx, dt = b[1] - a[1], b[2] - a[2]
  local s2 = dt * dt - dx * dx
  local eps = 1e-9 * (dt * dt + dx * dx)
  return s2, abs(s2) <= eps and "light" or (s2 > 0 and "time" or "space")
end
function R.tilt(u) return u end

local G = {}
R.galilei = G
function G.gamma() return 1 end
function G.add(u, v) return u + v end
function G.relative(u, v) return u - v end
function G.rapidity(v) return v end
function G.doppler(v) return 1 + v end        -- Empfaenger bewegt, Sender und Aether ruhen
function G.boost(e, v) return { e[1] - v * e[2], e[2] } end
function G.tosys(F, e) return G.boost({ e[1] - F.x0, e[2] - F.t0 }, F.v) end
function G.fromsys(F, e) return { e[1] + F.v * e[2] + F.x0, e[2] + F.t0 } end
function G.compose(F, v, x0, t0)
  local o = G.fromsys(F, { x0 or 0, t0 or 0 })
  return { v = v + F.v, x0 = o[1], t0 = o[2] }
end
function G.interval(a, b)
  local dt = b[2] - a[2]
  return dt * dt, "time"
end
function G.tilt() return 0 end

-- Aethertheorie: Licht hat nur im Aether nach allen Seiten die Geschwindigkeit 1
function R.armtime(b, a, contraction)
  if contraction then return 2 / sqrt(1 - b * b) end
  return 2 * sqrt(1 - (b * math.sin(a)) ^ 2) / (1 - b * b)
end
function R.drag(n, v) return R.add(1 / n, v) end

-- Licht bewegter Quellen und das Aussehen schneller Koerper
function R.shift(v, a) return sqrt(1 - v * v) / (1 - v * math.cos(a)) end
function R.aberrate(a, v)
  local c = math.cos(a)
  local r = math.acos(math.max(-1, math.min(1, (c - v) / (1 - v * c))))
  return math.sin(a) < 0 and -r or r
end
function R.seen(x, d, v)
  local g2 = 1 / (1 - v * v)
  return g2 * (x - v * sqrt(x * x + d * d / g2))
end

-- Energie, Impuls und Stoesse laengs einer Geraden (c = 1)
function R.kinspeed(T) return sqrt(T * (T + 2)) / (T + 1) end
function R.particle(m, v) local g = R.gamma(v) return { m = m, p = g * m * v, E = g * m } end
function R.combine(...)
  local p, E = 0, 0
  for _, q in ipairs{ ... } do p, E = p + q.p, E + q.E end
  return { m = sqrt(math.max(0, E * E - p * p)), p = p, E = E }
end
function R.move(q, v)
  local b = R.boost({ q.p, q.E }, v)
  return { m = q.m, p = b[1], E = b[2] }
end
function R.split(q, m1, m2)                   -- das erste Teil fliegt nach links
  local M = q.m
  local k = math.max(0, (M * M - (m1 + m2) ^ 2) * (M * M - (m1 - m2) ^ 2))
  k = sqrt(k) / (2 * M)
  local u = -q.p / q.E
  return R.move({ m = m1, p = -k, E = sqrt(m1 * m1 + k * k) }, u), R.move({ m = m2, p = k, E = sqrt(m2 * m2 + k * k) }, u)
end
function R.elastic(a, b)                      -- im Schwerpunktsystem kehren sich die Impulse um
  local s = R.combine(a, b)
  local w = s.p / s.E
  local x, y = R.move(a, w), R.move(b, w)
  x.p, y.p = -x.p, -y.p
  return R.move(x, -w), R.move(y, -w)
end
function R.compton(e, a)
  local s = e / (1 + e * (1 - math.cos(a)))
  return s, math.atan(s * math.sin(a), e - s * math.cos(a))
end

-- gleichmaessig beschleunigte Bewegung, Start in Ruhe bei x = t = 0
function R.accelerated(a, s)
  local e, i = math.exp(a * s), math.exp(-a * s)
  return ((e + i) / 2 - 1) / a, (e - i) / 2 / a, (e - i) / (e + i)
end

return R
