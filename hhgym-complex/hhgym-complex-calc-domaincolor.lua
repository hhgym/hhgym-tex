-- hhgym-complex-calc-domaincolor.lua -- Farbbilder komplexer Funktionen (domain coloring)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local Dc = require("hhgym-complex-calc-domaincolor")
--   Dc.color(u, v, art, grau) -> r, g, b (0..1)    Farbe des Werts u+iv: Farbton = Winkel (0 rot, 120 gruen, 240 blau)
--       art: phase     nur der Winkel
--            smooth    dazu der Betrag: 0 schwarz, unendlich weiss
--            modulus   Helligkeit springt, wenn sich |f| verdoppelt
--            lines     Helligkeit springt alle 30 Grad
--            grid      beides
--            tiles     Schachbrett aus den Einheitsquadraten der Bildebene
--       grau = true: Winkel als Helligkeit, dunkel bei -180 Grad bis hell bei 180 Grad
--   Dc.kinds                                       Namen der Arten
--   Dc.image(datei, f, fenster, nx, ny, art, grau)   PNG von f(x, y) -> u, v auf {x1, x2, y1, y2}
--   Dc.paint(datei, f, fenster, nx, ny)            PNG aus einer Farbfunktion f(x, y) -> r, g, b
--   Dc.disk(datei, n, art, grau, groesse)          Farbkreis mit n x n Punkten
--   Dc.ball(datei, n, f, ansicht, lift, art, grau)  Kugel von aussen, n x n Punkte
--   Dc.surface(datei, q) -> x1, x2, y1, y2         Betragsgebirge als PNG mit durchsichtigem Grund;
--       q: f, window, height, scale (Hoehe je |f|), n, view (hhgym-base-view), pixels (je Einheit), kind (art), gray (grau)
--   Dc.mesh(datei, F, ansicht, pixel) -> x1, x2, y1, y2   Flaeche aus Vierecken { {x,y,z}, .. 4 Ecken, r, g, b }
local M = {}
local PNG = require("hhgym-base-png")
local atan, floor, log, sqrt, min, max, abs, pi, char = math.atan, math.floor, math.log, math.sqrt, math.min, math.max, math.abs, math.pi, string.char
M.kinds = { "phase", "smooth", "modulus", "lines", "grid", "tiles" }

function M.color(u, v, kind, gray)
  if u ~= u or v ~= v then return 1, 1, 1 end
  local s = sqrt(u * u + v * v)
  local h = (s == 0 or s == math.huge) and 0 or atan(v, u) / (2 * pi)
  local r, g, b
  if gray then
    r = 0.3 + 0.65 * (h + 0.5)
    g, b = r, r
  else
    local x = 6 * (h % 1)
    r = min(1, max(0, abs(x - 3) - 1))
    g = min(1, max(0, 2 - abs(x - 2)))
    b = min(1, max(0, 2 - abs(x - 4)))
  end
  if kind == "smooth" then
    local a = s == math.huge and 1 or sqrt(s) / (1 + sqrt(s))
    if a < 0.5 then
      local k = (2 * a) ^ 0.8
      return r * k, g * k, b * k
    end
    local k = (2 * a - 1) ^ 1.2
    return r + (1 - r) * k, g + (1 - g) * k, b + (1 - b) * k
  elseif kind == "tiles" then
    if s < 1e15 and (floor(u) + floor(v)) % 2 == 1 then return 0.35 + 0.65 * r, 0.35 + 0.65 * g, 0.35 + 0.65 * b end
    return 0.85 * r, 0.85 * g, 0.85 * b
  end
  local k = 1
  if (kind == "modulus" or kind == "grid") and s > 0 and s < math.huge then
    local e = log(s, 2)
    k = 0.65 + 0.35 * (e - floor(e))
  end
  if kind == "lines" or kind == "grid" then
    local e = 12 * (h % 1)
    k = k * (0.7 + 0.3 * (e - floor(e)))
  end
  return k * r, k * g, k * b
end

local function byte(x) return x <= 0 and 0 or x >= 1 and 255 or floor(255 * x + 0.5) end
-- Zeile mit dem Filter "Differenz zum linken Nachbarn": Farbverlaeufe werden so viel kleiner
local function filter(row, k)
  local out = { "\1" }
  for i = #row, k + 1, -1 do row[i] = (row[i] - row[i - k]) % 256 end
  for i = 1, #row, 180 do out[#out + 1] = char(table.unpack(row, i, min(i + 179, #row))) end
  return table.concat(out)
end
function M.image(file, f, w, nx, ny, kind, gray)
  local rows = {}
  local hx, hy = (w[2] - w[1]) / nx, (w[4] - w[3]) / ny
  for j = 1, ny do
    local y, row, n = w[4] - (j - 0.5) * hy, {}, 0
    for i = 1, nx do
      local u, v = f(w[1] + (i - 0.5) * hx, y)
      local r, g, b = M.color(u, v, kind, gray)
      row[n + 1], row[n + 2], row[n + 3] = byte(r), byte(g), byte(b)
      n = n + 3
    end
    rows[j] = filter(row, 3)
  end
  PNG.write(file, nx, ny, rows, { filtered = true })
end

-- beliebige Farbfunktion f(x, y) -> r, g, b
function M.paint(file, f, w, nx, ny)
  local rows = {}
  local hx, hy = (w[2] - w[1]) / nx, (w[4] - w[3]) / ny
  for j = 1, ny do
    local y, row, n = w[4] - (j - 0.5) * hy, {}, 0
    for i = 1, nx do
      local r, g, b = f(w[1] + (i - 0.5) * hx, y)
      row[n + 1], row[n + 2], row[n + 3] = byte(r), byte(g), byte(b)
      n = n + 3
    end
    rows[j] = filter(row, 3)
  end
  PNG.write(file, nx, ny, rows, { filtered = true })
end

-- Farbkreis: Werte mit |w| <= size (smooth: aussen unendlich), aussen durchsichtig
function M.disk(file, n, kind, gray, size)
  local rows = {}
  for j = 1, n do
    local row, k = {}, 0
    for i = 1, n do
      local x, y = (2 * i - 1) / n - 1, 1 - (2 * j - 1) / n
      local s = sqrt(x * x + y * y)
      local f = kind == "smooth" and s / max(1e-9, 1 - min(s, 1)) ^ 2 or size   -- Helligkeit waechst gleichmaessig nach aussen
      local r, g, b = M.color(x * f, y * f, kind, gray)
      row[k + 1], row[k + 2], row[k + 3], row[k + 4] = byte(r), byte(g), byte(b), byte((1 - s) * n / 2 + 0.5)
      k = k + 4
    end
    rows[j] = filter(row, 4)
  end
  PNG.write(file, n, n, rows, { filtered = true, alpha = true })
end

-- Kugel von aussen: Farbe von f in dem Punkt, dessen Bild man sieht; lift(X, Y, Z) -> x, y rechnet auf die Ebene um
function M.ball(file, n, f, V, lift, kind, gray)
  local rows = {}
  for j = 1, n do
    local row, k = {}, 0
    for i = 1, n do
      local x, y = (2 * i - 1) / n - 1, 1 - (2 * j - 1) / n
      local s = sqrt(x * x + y * y)
      local z = sqrt(max(0, 1 - s * s))
      if s > 1 then x, y = x / s, y / s end
      local a, b = lift(x * V.r[1] + y * V.u[1] + z * V.v[1], x * V.r[2] + y * V.u[2] + z * V.v[2], x * V.r[3] + y * V.u[3] + z * V.v[3])
      local r, g, c = 1, 1, 1
      if s <= 1 + 4 / n then r, g, c = M.color(a and f(a, b) or 0 / 0, a and select(2, f(a, b)) or 0 / 0, kind, gray) end
      local light = 0.7 + 0.3 * max(0, min(1, z * 0.8 - x * 0.35 + y * 0.5))
      row[k + 1], row[k + 2], row[k + 3], row[k + 4] = byte(r * light), byte(g * light), byte(c * light), byte((1 - s) * n / 2 + 0.5)
      k = k + 4
    end
    rows[j] = filter(row, 4)
  end
  PNG.write(file, n, n, rows, { filtered = true, alpha = true })
end

-- Dreiecke mit Tiefenspeicher zeichnen; X, Y, Z: Bildkoordinaten und Tiefe der Ecken
local function canvas(X, Y, Z, x1, x2, y1, y2, pixels)
  local S = 2 * pixels                                          -- doppelt so fein, danach gemittelt
  local nx, ny = floor((x2 - x1) * pixels) + 2, floor((y2 - y1) * pixels) + 2
  local N = 2 * nx
  local D, C = {}, {}
  local function triangle(a, b, c, color)
    local ax, ay, bx, by, px, py = (X[a] - x1) * S, (Y[a] - y1) * S, (X[b] - x1) * S, (Y[b] - y1) * S, (X[c] - x1) * S, (Y[c] - y1) * S
    local det = (bx - ax) * (py - ay) - (px - ax) * (by - ay)
    if abs(det) < 1e-12 then return end
    local za, zb, zc = Z[a], Z[b], Z[c]
    for j = max(0, floor(min(ay, by, py))), min(2 * ny - 1, floor(max(ay, by, py))) do
      local y = j + 0.5
      for i = max(0, floor(min(ax, bx, px))), min(N - 1, floor(max(ax, bx, px))) do
        local x = i + 0.5
        local s = ((x - ax) * (py - ay) - (px - ax) * (y - ay)) / det
        local t = ((bx - ax) * (y - ay) - (x - ax) * (by - ay)) / det
        if s >= -1e-6 and t >= -1e-6 and s + t <= 1 + 1e-6 then
          local z, k = za + s * (zb - za) + t * (zc - za), j * N + i
          if not D[k] or z > D[k] then D[k], C[k] = z, color end
        end
      end
    end
  end
  local function write(file)
    local rows = {}
    for j = ny - 1, 0, -1 do
      local row, m = {}, 0
      for i = 0, nx - 1 do
        local r, g, b, c = 0, 0, 0, 0
        for t = 0, 1 do for s = 0, 1 do
          local e = C[(2 * j + t) * N + 2 * i + s]
          if e then r, g, b, c = r + e[1], g + e[2], b + e[3], c + 1 end
        end end
        if c > 0 then r, g, b = r / c, g / c, b / c end
        row[m + 1], row[m + 2], row[m + 3], row[m + 4] = byte(r), byte(g), byte(b), byte(c / 4)
        m = m + 4
      end
      rows[#rows + 1] = filter(row, 4)
    end
    PNG.write(file, nx, ny, rows, { filtered = true, alpha = true })
    return x1, x1 + nx / pixels, y1, y1 + ny / pixels
  end
  return triangle, write
end
local function lamp(V)                                          -- Licht von links oben vorn
  local lx, ly, lz = V.v[1] * 0.4 - V.r[1] * 0.5, V.v[2] * 0.4 - V.r[2] * 0.5, 0.9
  return lx, ly, lz, sqrt(lx * lx + ly * ly + lz * lz)
end

function M.surface(file, q)
  local f, w, V, n = q.f, q.window, q.view, q.n or 240
  local hx, hy = (w[2] - w[1]) / n, (w[4] - w[3]) / n
  local cx, cy = (w[1] + w[2]) / 2, (w[3] + w[4]) / 2
  -- Hoehen an den Ecken, in der Zeichnung um den Mittelpunkt des Fensters
  local X, Y, Z, H = {}, {}, {}, {}
  local x1, x2, y1, y2 = math.huge, -math.huge, math.huge, -math.huge
  for j = 0, n do
    for i = 0, n do
      local x, y = w[1] + i * hx, w[3] + j * hy
      local u, v = f(x, y)
      local s = sqrt(u * u + v * v)
      if not (s < q.height) then s = q.height end
      local k = j * (n + 1) + i
      local p = { x - cx, y - cy, s * q.scale }
      X[k], Y[k] = V.proj(p)
      Z[k], H[k] = V.depth(p), p[3]
      x1, x2, y1, y2 = min(x1, X[k]), max(x2, X[k]), min(y1, Y[k]), max(y2, Y[k])
    end
  end
  local triangle, write = canvas(X, Y, Z, x1, x2, y1, y2, q.pixels)
  local lx, ly, lz, ll = lamp(V)
  for j = 0, n - 1 do
    for i = 0, n - 1 do
      local k = j * (n + 1) + i
      local a, b, c, d = k, k + 1, k + n + 2, k + n + 1
      local gx, gy = (H[b] + H[c] - H[a] - H[d]) / (2 * hx), (H[d] + H[c] - H[a] - H[b]) / (2 * hy)
      local light = (-gx * lx - gy * ly + lz) / (ll * sqrt(1 + gx * gx + gy * gy))
      light = 0.62 + 0.38 * max(0, light)
      local u, v = f(w[1] + (i + 0.5) * hx, w[3] + (j + 0.5) * hy)
      local r, g, e = M.color(u, v, q.kind, q.gray)
      local color = { r * light, g * light, e * light }
      triangle(a, b, c, color)
      triangle(a, c, d, color)
    end
  end
  return write(file)
end
-- Beliebige Flaeche aus Vierecken
function M.mesh(file, faces, V, pixels)
  local X, Y, Z = {}, {}, {}
  local x1, x2, y1, y2 = math.huge, -math.huge, math.huge, -math.huge
  local n = 0
  for _, f in ipairs(faces) do
    for i = 1, 4 do
      n = n + 1
      X[n], Y[n] = V.proj(f[i])
      Z[n] = V.depth(f[i])
      x1, x2, y1, y2 = min(x1, X[n]), max(x2, X[n]), min(y1, Y[n]), max(y2, Y[n])
    end
  end
  local triangle, write = canvas(X, Y, Z, x1, x2, y1, y2, pixels)
  local lx, ly, lz, ll = lamp(V)
  for k, f in ipairs(faces) do
    local a, b, c, d = f[1], f[2], f[3], f[4]
    local ux, uy, uz, vx, vy, vz = c[1] - a[1], c[2] - a[2], c[3] - a[3], d[1] - b[1], d[2] - b[2], d[3] - b[3]
    local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
    local s = sqrt(nx * nx + ny * ny + nz * nz)
    local light = s > 0 and abs(nx * lx + ny * ly + nz * lz) / (s * ll) or 0
    light = 0.55 + 0.45 * light
    local color = { f[5] * light, f[6] * light, f[7] * light }
    local i = 4 * k - 3
    triangle(i, i + 1, i + 2, color)
    triangle(i, i + 2, i + 3, color)
  end
  return write(file)
end
return M
