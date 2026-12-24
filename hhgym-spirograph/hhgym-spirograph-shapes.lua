-- hhgym-spirograph-shapes.lua -- Bibliothek shapes: unrunde Kraenze und Raeder
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Jede Form hat den vorgegebenen Umfang L (= Zaehne mal Teilung), Mittelpunkt im
-- Ursprung und beginnt auf der positiven x-Achse.  get(<Schluessel>, <Vorgabe>)
-- liest eine Zahl aus der Option.
local cos, sin, pi, abs, max, min, floor, sqrt, atan =
  math.cos, math.sin, math.pi, math.abs, math.max, math.min, math.floor, math.sqrt, math.atan

return function(H)
  -- Form aus Boegen und Strecken: parts = { {Laenge, Kruemmung}, ... }, geschlossen;
  -- Start (x0, 0) mit Tangente nach oben
  local function arcs(L, x0, parts, rin)
    local S, x, y, th, s = {}, x0, 0, pi / 2, 0
    local breaks = {}
    for i, p in ipairs(parts) do
      S[i] = { s, x, y, th, p[2] }
      local l, k = p[1], p[2]
      if abs(k) > 1e-12 then
        x, y = x + (sin(th + k * l) - sin(th)) / k, y - (cos(th + k * l) - cos(th)) / k
      else x, y = x + l * cos(th), y + l * sin(th) end
      th, s = th + k * l, s + l
      if i < #parts then breaks[i] = s end
    end
    return { L = L, r = L / (2 * pi), rin = rin, breaks = breaks, fine = 4 * #parts,
      at = function(u)
        local n = floor(u / L)
        u = u - n * L
        local i = 1
        while S[i + 1] and S[i + 1][1] <= u do i = i + 1 end
        local q = S[i]
        local l, k, t = u - q[1], q[5], q[4]
        local a = t + k * l
        if abs(k) > 1e-12 then
          return q[2] + (sin(a) - sin(t)) / k, q[3] - (cos(a) - cos(t)) / k, a + 2 * pi * n, k
        end
        return q[2] + l * cos(t), q[3] + l * sin(t), a + 2 * pi * n, k
      end }
  end
  -- n Ecken mit Eckradius rho, gerade Seiten
  local function polygon(L, n, rho)
    local side = (L - 2 * pi * rho) / n
    local c = side / (2 * sin(pi / n))
    local parts = { { rho * pi / n, 1 / rho } }
    for i = 1, n do
      parts[#parts + 1] = { side, 0 }
      parts[#parts + 1] = { rho * pi / n * (i < n and 2 or 1), 1 / rho }
    end
    return arcs(L, c + rho, parts, c * cos(pi / n) + rho)
  end
  local function rounding(get, L, default)
    return max(0.02, min(0.999, get("rounding", default))) * L / (2 * pi)
  end
  function H.shapes.stadium(L, get)
    local q = max(1.0001, get("ratio", 2))
    return polygon(L, 2, L / (2 * pi + 4 * (q - 1)))
  end
  function H.shapes.polygon(L, get)
    return polygon(L, max(3, floor(get("sides", 3) + 0.5)), rounding(get, L, 0.4))
  end
  function H.shapes.triangle(L, get) return polygon(L, 3, rounding(get, L, 0.4)) end
  function H.shapes.square(L, get) return polygon(L, 4, rounding(get, L, 0.4)) end
  -- Gleichdick: n (ungerade) Ecken mit Radius rho, Gegenseiten Radius w - rho
  function H.shapes.reuleaux(L, get)
    local n = max(3, 2 * floor(get("sides", 3) / 2) + 1)
    local w = L / pi
    local rho = min(rounding(get, L, 0.3), 0.499 * w)
    local B = w - rho
    local c = (B - rho) / (2 * cos(pi / (2 * n)))      -- Mitte bis Eckmittelpunkt
    local parts = { { rho * pi / (2 * n), 1 / rho } }
    for i = 1, n do
      parts[#parts + 1] = { B * pi / n, 1 / B }
      parts[#parts + 1] = { rho * pi / n * (i < n and 1 or 0.5), 1 / rho }
    end
    return arcs(L, c + rho, parts, w - c - rho)
  end

  -- glatte Form aus f(t) -> x, y, x', y', x'', y''  (t in 0..2pi), auf Umfang L
  local function smooth(L, f, rin)
    -- Bogenlaenge: Tabelle mit Simpson, Umkehrung mit Newton
    local N, tab = 720, { [0] = 0 }
    local function v(t) local _, _, u, w = f(t) return sqrt(u * u + w * w) end
    local h = 2 * pi / N
    for i = 1, N do
      local a = (i - 1) * h
      tab[i] = tab[i - 1] + h / 6 * (v(a) + 4 * v(a + h / 2) + v(a + h))
    end
    local k = L / tab[N]
    return { L = L, r = L / (2 * pi), rin = rin * k, breaks = {}, fine = 60,
      at = function(s)
        local n = floor(s / L)
        local u = (s - n * L) / k
        local lo, hi = 0, N
        while hi - lo > 1 do
          local m = (lo + hi) // 2
          if tab[m] <= u then lo = m else hi = m end
        end
        local a = lo * h
        local t = a + (u - tab[lo]) / v(a)
        for _ = 1, 3 do
          local d = tab[lo] + (t - a) / 6 * (v(a) + 4 * v((a + t) / 2) + v(t)) - u
          t = t - d / v(t)
        end
        local x, y, x1, y1, x2, y2 = f(t)
        local th = atan(y1, x1)
        -- Tangentenwinkel stetig: liegt nahe t + pi/2
        th = th + 2 * pi * floor((t + pi / 2 - th) / (2 * pi) + 0.5)
        return k * x, k * y, th + 2 * pi * n, (x1 * y2 - y1 * x2) / (x1 * x1 + y1 * y1) ^ 1.5 / k
      end }
  end
  function H.shapes.ellipse(L, get)
    local a = get("ratio", 1.5)
    return smooth(L, function(t)
      local c, s = cos(t), sin(t)
      return a * c, s, -a * s, c, -a * c, -s
    end, min(a, 1))
  end
  H.shapes.oval = H.shapes.ellipse
  -- Kurvenscheibe r = 1 + a cos(n t)
  function H.shapes.wave(L, get)
    local n, a = max(1, floor(get("lobes", 3) + 0.5)), get("amplitude", 0.08)
    return smooth(L, function(t)
      local c, s = cos(t), sin(t)
      local r, r1, r2 = 1 + a * cos(n * t), -a * n * sin(n * t), -a * n * n * cos(n * t)
      return r * c, r * s, r1 * c - r * s, r1 * s + r * c,
        r2 * c - 2 * r1 * s - r * c, r2 * s + 2 * r1 * c - r * s
    end, 1 - abs(a))
  end
end
