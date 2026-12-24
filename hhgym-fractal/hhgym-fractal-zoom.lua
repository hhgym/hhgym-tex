-- hhgym-fractal-zoom.lua -- Bibliothek zoom: Zoomfolgen, Mandelbrot neben Julia
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(H)
local M = {}
local floor, max, min = math.floor, math.max, math.min
local fmt, concat = string.format, table.concat
local num, int, bool, pair, point = H.num, H.int, H.bool, H.pair, H.point
local w, c4, warn, setvalue = H.w, H.c4, H.warn, H.setvalue

local function img(P, k, nx, ny, rows, X0, Y0, X1, Y1)
  local file = P.pngbase .. '-' .. k .. '.png'
  H.writepng(file, nx, ny, rows, false)
  w(fmt('\\tfImage{%s}{%s}{%s}{%s}{%s}', file, c4(X0), c4(Y0), c4(X1), c4(Y1)))
end
local function box(style, name, X0, Y0, X1, Y1)
  w(fmt('\\draw[%s] (%s,%s) rectangle (%s,%s);', style, c4(X0), c4(Y0), c4(X1), c4(Y1)))
  if name then
    w(fmt('\\path (%s,%s) rectangle node[inner sep=0pt, outer sep=0pt, minimum width=0pt] (%s) {} (%s,%s);',
      c4(X0), c4(Y0), name, c4(X1), c4(Y1)))
  end
end

-- Faktor als kurze Zahl: 512, 4096, 1.7e7
local function facttext(f)
  if f < 99999.5 then return fmt('\\tf@num{%.4g}', f) end
  return fmt('\\tf@num[sci]{%.3g}', f)
end

function M.zoom(P)
  if P.normalize == nil and P.coloring == nil then P.normalize = 'true' end
  local S = H.escapesetup(P)
  local dx0, dy0, dx1, dy1 = H.escapedomain(S)
  local x0, y0 = point(P, 1, dx0, dy0)
  local x1, y1 = point(P, 2, dx1, dy1)
  if x1 < x0 then x0, x1 = x1, x0 end
  if y1 < y0 then y0, y1 = y1, y0 end
  local tx, ty = pair(P.target, -0.743643887, 0.131825904)
  local factor = num(P.factor, 8)
  if factor <= 1 then warn('factor muss groesser als 1 sein'); factor = 8 end
  local frames = max(1, int(P.frames, 4))
  local columns = max(1, int(P.columns, min(frames, 4)))
  local wd = num(P.width, 3.2)
  local ht = wd * (y1 - y0) / (x1 - x0)
  local gap = num(P.gap, 0.5)
  local ox, oy = pair(P.at, 0, 0)
  local nx = max(2, int(P.pixels, 250))
  local ny = max(2, floor(nx * ht / wd + 0.5))
  local cr, ci = pair(P.c, -0.8, 0.156)
  local growth = num(P.growth, 2)
  local base = S.maxit
  local labels = P.label or 'factor'
  local pos = {}
  for k = 1, frames do
    local col, row = (k - 1) % columns, (k - 1) // columns
    pos[k] = {ox + col * (wd + gap), oy - row * (ht + gap + (labels ~= 'none' and 0.35 or 0)), col = col}
  end
  -- Ausschnitt k: erst das ganze Rechteck, dann um target verkleinert; ab dem
  -- zweiten Bild liegt target in der Mitte
  local function section(k)
    if k == 1 then return x0, y0, x1, y1 end
    local f = factor ^ (k - 1)
    local hw, hh = (x1 - x0) / 2 / f, (y1 - y0) / 2 / f
    return tx - hw, ty - hh, tx + hw, ty + hh
  end
  local maxit
  for k = 1, frames do
    local a0, b0, a1, b1 = section(k)
    S.maxit = floor(base * growth ^ (k - 1) + 0.5)
    maxit = S.maxit
    local rows = H.escaperender(P, S, a0, b0, a1, b1, nx, ny, cr, ci)
    local X, Y = pos[k][1], pos[k][2]
    img(P, k, nx, ny, rows, X, Y, X + wd, Y + ht)
    box('fractal zoom image', 'zoom-' .. k, X, Y, X + wd, Y + ht)
    if labels ~= 'none' then
      w(fmt('\\node[fractal zoom label] at (%s,%s) {%s};', c4(X + wd / 2), c4(Y),
        labels == 'factor' and '$' .. facttext(factor ^ (k - 1)) .. '\\times$'
        or labels == 'width' and fmt('$\\tf@num[sci]{%.3g}$', a1 - a0) or tostring(k)))
    end
  end
  for k = 1, frames - 1 do
    local a0, b0, a1, b1 = section(k)
    local c0, d0, c1, d1 = section(k + 1)
    local X, Y = pos[k][1], pos[k][2]
    local s, t = wd / (a1 - a0), ht / (b1 - b0)
    local u0, v0, u1, v1 = X + (c0 - a0) * s, Y + (d0 - b0) * t, X + (c1 - a0) * s, Y + (d1 - b0) * t
    if bool(P.frame, true) then box('fractal zoom frame', nil, u0, v0, u1, v1) end
    if bool(P.connect, true) and pos[k + 1].col == pos[k].col + 1 then
      local X2 = pos[k + 1][1]
      w(fmt('\\draw[fractal zoom line] (%s,%s) -- (%s,%s) (%s,%s) -- (%s,%s);',
        c4(u1), c4(v1), c4(X2), c4(Y + ht), c4(u1), c4(v0), c4(X2), c4(Y)))
    end
  end
  setvalue('factor', factor ^ (frames - 1))
  setvalue('section', (x1 - x0) / factor ^ (frames - 1), 15)
  setvalue('iterations', maxit)
end

-- Mandelbrot-Menge mit markiertem c, daneben die Julia-Menge zu c
function M.pair(P)
  local wd = num(P.width, 5)
  local gap = num(P.gap, 1)
  local ox, oy = pair(P.at, 0, 0)
  local S = H.escapesetup(P)
  S.julia = false
  local dx0, dy0, dx1, dy1 = H.escapedomain(S)
  local x0, y0 = point(P, 1, dx0, dy0)
  local x1, y1 = point(P, 2, dx1, dy1)
  local ht = wd * (y1 - y0) / (x1 - x0)
  local nx = max(2, int(P.pixels, 300))
  local ny = max(2, floor(nx * ht / wd + 0.5))
  local cr, ci = pair(P.c, -0.12, 0.74)
  local rows = H.escaperender(P, S, x0, y0, x1, y1, nx, ny, 0, 0)
  img(P, 1, nx, ny, rows, ox, oy, ox + wd, oy + ht)
  box('fractal zoom image', 'mandelbrot', ox, oy, ox + wd, oy + ht)
  local SJ = H.escapesetup(P)
  SJ.julia = true
  SJ.maxit = int(P.juliaiterations, SJ.maxit)
  local hw = num(P.juliawidth, 3.3) / 2
  local hh = hw * ht / wd
  rows = H.escaperender(P, SJ, -hw, -hh, hw, hh, nx, ny, cr, ci)
  local jx = ox + wd + gap
  img(P, 2, nx, ny, rows, jx, oy, jx + wd, oy + ht)
  box('fractal zoom image', 'julia', jx, oy, jx + wd, oy + ht)
  local s = wd / (x1 - x0)
  local px, py = ox + (cr - x0) * s, oy + (ci - y0) * s
  -- Bahn des kritischen Punkts 0 in beiden Bildern
  local steps = int(P.orbit, 0)
  if steps > 0 then
    if S.kind ~= 'power' then warn('orbit: nur fuer z^d + c') else
      local f = H.commands.orbit
      for k = 1, 2 do
        local sx = k == 1 and s or wd / (2 * hw)
        local mx, my = k == 1 and ox - x0 * s or jx + wd / 2, k == 1 and oy - y0 * s or oy + ht / 2
        local zr, zi, pts = 0, 0, {mx, my}
        for _ = 1, steps do
          local m = (zr * zr + zi * zi) ^ (S.d / 2)
          local th = S.d * math.atan(zi, zr)
          zr, zi = m * math.cos(th) + cr, m * math.sin(th) + ci
          if zr * zr + zi * zi > 4 then break end
          pts[#pts + 1] = mx + sx * zr; pts[#pts + 1] = my + sx * zi
        end
        if #pts > 2 then
          local g = H.newgroup({1, 1, 1}, nil, 'fractal pair orbit'); g:poly(pts); g:flush()
          g = H.newgroup({1, 1, 1}, 2, 'fractal pair orbit, line cap=round')
          for i = 1, #pts, 2 do g:dot(pts[i], pts[i + 1]) end
          g:flush()
        end
      end
    end
  end
  w(fmt('\\path (%s,%s) node[fractal c point] (c) {};', c4(px), c4(py)))
  w(fmt('\\draw[fractal pair arrow] (c) to (%s,%s);', c4(jx), c4(oy + ht / 2)))
  if bool(P.labels, true) then
    w(fmt('\\node[fractal zoom label] at (%s,%s) {\\tfPairLabel{M}{}{}};', c4(ox + wd / 2), c4(oy)))
    w(fmt('\\node[fractal zoom label] at (%s,%s) {\\tfPairLabel{J}{%.6g}{%.6g}};', c4(jx + wd / 2), c4(oy), cr, ci))
  end
  -- liegt c in der Menge?
  local n
  if S.iter then
    local a, b = 0, 0
    if S.kind == 'lambda' then a = 0.5 end
    n = S.iter(a, b, cr, ci, max(1000, S.maxit), S.R * S.R)
    setvalue('connected', n >= max(1000, S.maxit) and 1 or 0)
    setvalue('escape', n)
  end
end

-- Atlas: Julia-Mengen auf einem Gitter von c-Werten
function M.map(P)
  local S = H.escapesetup(P)
  S.julia = false
  local dx0, dy0, dx1, dy1 = H.escapedomain(S)
  local x0, y0 = point(P, 1, dx0, dy0)
  local x1, y1 = point(P, 2, dx1, dy1)
  if x1 < x0 then x0, x1 = x1, x0 end
  if y1 < y0 then y0, y1 = y1, y0 end
  S.julia = true
  local nc = max(1, int(P.columns, 12))
  local nr = max(1, int(P.rows, floor(nc * (y1 - y0) / (x1 - x0) + 0.5)))
  local nx = max(4, floor(int(P.pixels, 600) / nc))
  local ny = max(4, floor(nx * (y1 - y0) / nr / ((x1 - x0) / nc) + 0.5))
  local hw = num(P.juliawidth, 3.4) / 2
  local hh = hw * ny / nx
  local all = {}
  for r = 0, nr - 1 do
    local strips = {}
    local ci = y1 - (r + 0.5) * (y1 - y0) / nr
    for c = 0, nc - 1 do
      strips[c + 1] = H.escaperender(P, S, -hw, -hh, hw, hh, nx, ny, x0 + (c + 0.5) * (x1 - x0) / nc, ci)
    end
    for j = 1, ny do
      local t = {}
      for c = 1, nc do t[c] = strips[c][j] end
      all[#all + 1] = concat(t)
    end
  end
  local file = P.pngbase .. '.png'
  H.writepng(file, nc * nx, nr * ny, all, false)
  H.image(P, file, x0, y0, x1, y1)
  setvalue('columns', nc); setvalue('rows', nr)
end

return M
end
