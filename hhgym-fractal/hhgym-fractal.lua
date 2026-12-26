-- hhgym-fractal.lua -- Rechenkern von hhgym-fractal
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Wird von hhgym-fractal.sty aufgerufen: unter LuaLaTeX direkt, unter
-- pdfLaTeX ueber texlua (-shell-escape). Jede Figur wird als TeX-Datei
-- (Pfadbausteine \tfM, \tfL, ...) und ggf. als PNG-Bild geschrieben.

local F = {}
F.version = '0.2'

local floor, ceil, sqrt, log, exp = math.floor, math.ceil, math.sqrt, math.log, math.exp
local abs, sin, cos, atan, pi = math.abs, math.sin, math.cos, math.atan, math.pi
local min, max = math.min, math.max
local fmt, concat = string.format, table.concat
local rad = pi / 180

---------------------------------------------------------------------------
-- Hilfsfunktionen
---------------------------------------------------------------------------
local warnings = {}
local function warn(s) warnings[#warnings + 1] = s end

local K = require('hhgym-base')
local Pl = require('hhgym-base-place')
local Z = require('hhgym-base-complex')
local PNG = require('hhgym-base-png')
local mathenv = setmetatable(K.mathenv('deg'), {__index = math})  -- Winkel in Grad wie ueberall

-- Zahl oder einfacher Ausdruck ('360/7', 'sqrt(2)/2')
local function num(v, d)
  if v == nil or v == '' then return d end
  local r = K.eval(v, mathenv)
  if r then return r end
  warn('Zahl erwartet: ' .. tostring(v))
  return d
end
local function int(v, d) return floor(num(v, d) + 0.5) end
local function bool(v, d)
  if v == nil or v == '' then return d end
  return v == true or v == 'true'
end
-- 'a,b' -> a, b
local function pair(v, dx, dy)
  if v == nil or v == '' then return dx, dy end
  if type(v) == 'table' then return num(v[1], dx), num(v[2], dy) end
  local a, b = v:match('^%s*(.-)%s*,%s*(.-)%s*$')
  if not a then return num(v, dx), dy end
  return num(a, dx), num(b, dy)
end
-- Liste 'a,b,c' oder 'a;b;c' -> Zahlen
local function numlist(v)
  local t = {}
  if v == nil or v == '' then return t end
  for s in tostring(v):gmatch('[^,;%s]+') do t[#t + 1] = num(s, 0) end
  return t
end
local function point(P, i, dx, dy)
  local p = P.pts and P.pts[i]
  if p then return num(p[1], dx), num(p[2], dy) end
  return dx, dy
end

-- eigener Zufallsgenerator (gleiche Folgen unter texlua und LuaLaTeX)
local Rand = {}
Rand.__index = Rand
local function newrand(seed)
  local s = floor(abs(seed or 1)) % 2147483646 + 1
  return setmetatable({s = s}, Rand)
end
function Rand:next() -- gleichverteilt in [0,1)
  self.s = (self.s * 48271) % 2147483647
  return (self.s - 1) / 2147483646
end
function Rand:sym() return 2 * self:next() - 1 end
function Rand:gauss()
  local u, v = self:next(), self:next()
  if u < 1e-12 then u = 1e-12 end
  return sqrt(-2 * log(u)) * cos(2 * pi * v)
end

---------------------------------------------------------------------------
-- Ausgabe
---------------------------------------------------------------------------
local out, values

local function c4(x)
  local s = fmt('%.4f', x)
  if s == '-0.0000' then s = '0.0000' end
  return s
end
local function w(s) out[#out + 1] = s end

local function setvalue(name, v, digits)
  local s
  if type(v) == 'number' then
    if v == floor(v) and abs(v) < 1e15 then s = fmt('%d', v)
    else
      s = fmt('%.' .. (digits or 6) .. 'f', v):gsub('0+$', ''):gsub('%.$', '')
    end
  else
    s = tostring(v)
  end
  values[#values + 1] = fmt('\\tf@setvalue{%s}{%s}', name, s)
end

local BWOUT = false
local function rgbstr(c)
  if BWOUT then
    local g = 0.3 * c[1] + 0.59 * c[2] + 0.11 * c[3]
    return fmt('%.4f,%.4f,%.4f', g, g, g)
  end
  return fmt('%.4f,%.4f,%.4f', c[1], c[2], c[3])
end

-- Transformation Benutzerkoordinaten -> pt (Leinwand des Bildes)
local TA, TB, TC, TD, TE, TF = 1, 0, 0, 1, 0, 0
local UXX, UXY, UYX, UYY = 28.45274, 0, 0, 28.45274
local function setupcm(P)
  local function d(v, def) if not v then return def end return num((tostring(v):gsub('pt', '')), def) end
  local t, u = P.tr or {}, P.units or {}
  TA, TB, TC, TD, TE, TF = d(t[1], 1), d(t[2], 0), d(t[3], 0), d(t[4], 1), d(t[5], 0), d(t[6], 0)
  UXX, UXY, UYX, UYY = d(u[1], 28.45274), d(u[2], 0), d(u[3], 0), d(u[4], 28.45274)
end
local BIG, bigwarned = 15000, false
local function clampbig(v)
  if v > BIG or v < -BIG or v ~= v then
    if not bigwarned then warn('Koordinaten ausserhalb des TeX-Bereichs abgeschnitten'); bigwarned = true end
    if v ~= v then return 0 end
    return v > 0 and BIG or -BIG
  end
  return v
end
local function tp(x, y)
  local px, py = x * UXX + y * UYX, x * UXY + y * UYY
  return clampbig(TA * px + TC * py + TE), clampbig(TB * px + TD * py + TF)
end
local function tv(x, y) -- Vektor (ohne Verschiebung)
  local px, py = x * UXX + y * UYX, x * UXY + y * UYY
  return TA * px + TC * py, TB * px + TD * py
end
local function c3(x)
  local s = fmt('%.3f', x)
  if s == '-0.000' then s = '0.000' end
  return s
end

-- Pfadgruppe: Farbe, Linienbreite (pt oder leer), TikZ-Stile, Pfad (in pt)
-- REC: ist es gesetzt, werden Pfade nicht ausgegeben, sondern aufgezeichnet
-- (REC.poly(pts, closed, stil), REC.dot(x, y), REC.mask(...)), z. B. fuers
-- Box-Counting; Koordinaten sind dann Benutzerkoordinaten.
local REC = nil
local GROUPMAX = 2000
local DOT = 0.25
local Group = {}
Group.__index = Group
local function newgroup(color, lw, styles)
  return setmetatable({color = color, lw = lw, styles = styles, n = 0, buf = {},
    x0 = 1e300, y0 = 1e300, x1 = -1e300, y1 = -1e300}, Group)
end
function Group:box(x, y)
  if x < self.x0 then self.x0 = x end
  if x > self.x1 then self.x1 = x end
  if y < self.y0 then self.y0 = y end
  if y > self.y1 then self.y1 = y end
end
function Group:flush()
  if self.n > 0 then
    w(fmt('\\tfG{%s}{%s}{%s}{%%', rgbstr(self.color),
      self.lw and fmt('%.3f', self.lw) or '', self.styles))
    w(fmt('\\tfB %s %s %s %s ', c3(self.x0), c3(self.y0), c3(self.x1), c3(self.y1)))
    w(concat(self.buf, '\n'))
    w('}')
  end
  self.buf, self.n = {}, 0
  self.x0, self.y0, self.x1, self.y1 = 1e300, 1e300, -1e300, -1e300
end
function Group:add(s)
  self.n = self.n + 1
  self.buf[#self.buf + 1] = s
  if self.n >= GROUPMAX then self:flush() end
end
function Group:poly(pts, closed)
  -- pts = {x1,y1,x2,y2,...} in Benutzerkoordinaten
  if REC then REC.poly(pts, closed, self.styles); return end
  local X, Y = tp(pts[1], pts[2])
  self:box(X, Y)
  local b = {'\\tfM ' .. c3(X) .. ' ' .. c3(Y) .. ' '}
  for i = 3, #pts - 1, 2 do
    X, Y = tp(pts[i], pts[i + 1])
    self:box(X, Y)
    b[#b + 1] = '\\tfL ' .. c3(X) .. ' ' .. c3(Y) .. ' '
  end
  if closed then b[#b + 1] = '\\tfZ' end
  if #b > 40 then
    local lines = {}
    for i = 1, #b, 40 do lines[#lines + 1] = concat(b, '', i, min(i + 39, #b)) end
    self:add(concat(lines, '\n'))
  else
    self:add(concat(b))
  end
end
function Group:circle(x, y, r)
  if REC then
    local t = {}
    for k = 0, 47 do t[#t + 1] = x + r * cos(k * pi / 24); t[#t + 1] = y + r * sin(k * pi / 24) end
    REC.poly(t, true, self.styles)
    return
  end
  local X, Y = tp(x, y)
  local ax, ay = tv(r, 0)
  local bx, by = tv(0, r)
  local ex, ey = sqrt(ax * ax + bx * bx), sqrt(ay * ay + by * by)
  self:box(X - ex, Y - ey); self:box(X + ex, Y + ey)
  self:add('\\tfO ' .. c3(X) .. ' ' .. c3(Y) .. ' ' .. c3(ax) .. ' ' .. c3(ay) .. ' '
    .. c3(bx) .. ' ' .. c3(by) .. ' ')
end
function Group:rect(x, y, wd, ht)
  self:poly({x, y, x + wd, y, x + wd, y + ht, x, y + ht}, true)
end
function Group:dot(x, y)
  if REC then REC.dot(x, y); return end
  local X, Y = tp(x, y)
  if abs(X) >= BIG or abs(Y) >= BIG then return end
  self:box(X - DOT, Y - DOT); self:box(X + DOT, Y + DOT)
  self:add('\\tfP ' .. c3(X) .. ' ' .. c3(Y) .. ' ')
end

-- viele Gruppen nach Farbschluessel
local function groupset(styles, lw)
  if lw == 'dot' then lw = 2 * DOT end
  local G, order = {}, {}
  return {
    get = function(key, color, lwi)
      local g = G[key]
      if not g then
        g = newgroup(color, lwi or lw, styles)
        G[key] = g
        order[#order + 1] = key
      end
      return g
    end,
    flush = function() for _, k in ipairs(order) do G[k]:flush() end end,
  }
end

---------------------------------------------------------------------------
-- Farben
---------------------------------------------------------------------------
local DEFAULTPAL = {{0.0118, 0.0706, 0.0941}, {0.0784, 0.4706, 0.6275}, {0.8618, 0.9206, 0.9441},
  {1, 0.5, 0}, {0.5, 0, 0}}
local function togray(c)
  local g = 0.3 * c[1] + 0.59 * c[2] + 0.11 * c[3]
  return {g, g, g, c[4]}
end
local function colors(P, default)
  local c = P.colors
  if not c or #c == 0 then c = default or {{20 / 255, 120 / 255, 160 / 255}} end
  if P.bw or P.reverse == 'true' then
    local t = {}
    for i, e in ipairs(c) do t[i] = P.bw and togray(e) or {e[1], e[2], e[3], e[4]} end
    if P.reverse == 'true' then
      local n, r = #t, {}
      for i = 1, n do
        r[i] = t[n + 1 - i]
        if r[i][4] then r[i][4] = 1 - r[i][4] end
      end
      t = r
    end
    c = t
  end
  -- Paletten mit Stuetzstellen: 4. Eintrag = Stelle in [0,1], Luecken linear
  local any = false
  for _, e in ipairs(c) do if e[4] then any = true end end
  if any then
    local n = #c
    c[1][4] = c[1][4] or 0
    c[n][4] = c[n][4] or 1
    local i = 1
    while i < n do
      local k = i + 1
      while not c[k][4] do k = k + 1 end
      for q = i + 1, k - 1 do c[q][4] = c[i][4] + (c[k][4] - c[i][4]) * (q - i) / (k - i) end
      i = k
    end
  end
  return c
end
-- t in [0,1]; cyclic: letzte Farbe geht wieder in die erste ueber
local function palette(cols, t, cyclic)
  local n = #cols
  if n == 1 then return cols[1] end
  local s, i
  if cols[1][4] then -- mit Stuetzstellen
    if cyclic then t = t % 1 end
    if t <= cols[1][4] then return cols[1] end
    for k = 2, n do
      local a, b = cols[k - 1], cols[k]
      if t <= b[4] then
        local f = b[4] > a[4] and (t - a[4]) / (b[4] - a[4]) or 1
        return {a[1] + f * (b[1] - a[1]), a[2] + f * (b[2] - a[2]), a[3] + f * (b[3] - a[3])}
      end
    end
    return cols[n]
  end
  if cyclic then
    t = t % 1
    s = t * n
  else
    if t <= 0 then return cols[1] end
    if t >= 1 then return cols[n] end
    s = t * (n - 1)
  end
  i = floor(s)
  local f = s - i
  local a, b = cols[i + 1], cols[(i + 1) % n + 1]
  if not cyclic and i + 2 > n then b = cols[n] end
  return {a[1] + f * (b[1] - a[1]), a[2] + f * (b[2] - a[2]), a[3] + f * (b[3] - a[3])}
end
local function levelcolor(cols, k, kmax)
  if #cols == 1 then return cols[1] end
  if #cols > kmax and kmax >= 0 and not cols[1][4] then return cols[k + 1] end -- Liste direkt
  return palette(cols, kmax > 0 and k / kmax or 0)
end

-- Streckenzug mit Farbverlauf (in Stuecken, jedes mit eigener Farbe)
local function gradpath(pts, cols, styles, closed, lw)
  if #cols == 1 then
    local g = newgroup(cols[1], lw, styles)
    g:poly(pts, closed); g:flush()
    return
  end
  local gs = groupset(styles, lw)
  local nl = #pts // 2 - 1
  local chunk = max(1, ceil(nl / 64))
  for i = 1, nl, chunk do
    local j = min(nl, i + chunk - 1)
    local part = {}
    for m = i, j + 1 do part[#part + 1] = pts[2 * m - 1]; part[#part + 1] = pts[2 * m] end
    gs.get(i, palette(cols, (i - 1) / max(1, nl - 1))):poly(part)
  end
  gs.flush()
end

---------------------------------------------------------------------------
-- PNG
---------------------------------------------------------------------------
local function writepng(fname, wd, ht, rows, alpha)
  if REC then return end
  PNG.write(fname, wd, ht, rows, {alpha = alpha})
end
local to255 = PNG.byte

local function image(P, file, x0, y0, x1, y1)
  if REC then return end
  if P.at and P.at ~= '' then
    local ax, ay = pair(P.at, 0, 0)
    local wd = num(P.width, x1 - x0)
    local ht = num(P.height, wd * (y1 - y0) / (x1 - x0))
    x1, y1 = ax + wd, ay + ht
    x0, y0 = ax, ay
  end
  w(fmt('\\tfImage{%s}{%s}{%s}{%s}{%s}', file, c4(x0), c4(y0), c4(x1), c4(y1)))
end

---------------------------------------------------------------------------
-- Komplexe Zahlen fuer eigene Formeln
---------------------------------------------------------------------------
local cx, tocx, cxenv = Z.num, Z.tonum, Z.env

---------------------------------------------------------------------------
-- Fluchtzeit-Fraktale (Mandelbrot, Julia, ...)
---------------------------------------------------------------------------
-- Der Iterationsschritt wird je Typ als Lua-Quelltext zusammengesetzt und
-- uebersetzt; so bleibt die innere Schleife fuer alle Typen gleich schnell.
-- PRE wirkt auf z, POST auf w = z^d (danach z = w + c).
local PRE = {
  ['burning ship'] = 'zr, zi = abs(zr), abs(zi)',
  tricorn = 'zi = -zi',
  perpendicular = 'zr, zi = abs(zr), -zi',
  ['perpendicular ship'] = 'zi = -abs(zi)',
}
local POST = {
  celtic = 'wr = abs(wr)',
  buffalo = 'wr, wi = abs(wr), abs(wi)',
}
local ESCTYPES = {power = true, phoenix = true, lambda = true, mcmullen = true}
for k in pairs(PRE) do ESCTYPES[k] = true end
for k in pairs(POST) do ESCTYPES[k] = true end
local ESCALIAS = {quadratic = 'power', mandelbrot = 'power', multibrot = 'power',
  mandelbar = 'tricorn', ['burning-ship'] = 'burning ship'}

-- Quelltext fuer w = z^d (Namen der Ergebnisse r, i)
local function powsource(d, r, i)
  if d == 2 then return fmt('local %s, %s = zr*zr - zi*zi, 2*zr*zi', r, i) end
  if d == floor(d) and d >= 1 and d <= 12 then
    local t = {fmt('local %s, %s = zr, zi', r, i)}
    for _ = 2, d do
      t[#t + 1] = fmt('%s, %s = %s*zr - %s*zi, %s*zi + %s*zr', r, i, r, i, r, i)
    end
    return concat(t, '\n')
  end
  return fmt([[local %s, %s = 0, 0
    if m2 ~= 0 then
      local q, th = m2 ^ (%.17g / 2), %.17g * atan(zi, zr)
      %s, %s = q * cos(th), q * sin(th)
    end]], r, i, d, d, r, i)
end

-- iter(zr, zi, ar, ai, maxit, R2) -> n, |z|^2, zr, zi, acc
local function escapeiter(P, kind, d)
  if kind == 'formula' then
    local src = P.formula or 'z^2+c'
    local f, err = load('return function(z,c) return ' .. src .. ' end', 'formel', 't', cxenv)
    if not f then
      warn('Formel fehlerhaft: ' .. tostring(err))
      f = load('return function(z,c) return z*z+c end')
    end
    local fn = f()
    return function(zr, zi, ar, ai, maxit, R2)
      local z, c = cx(zr, zi), cx(ar, ai)
      local n, m2 = 0, 0
      while n < maxit do
        m2 = z[1] * z[1] + z[2] * z[2]
        if m2 > R2 or m2 ~= m2 then break end
        local ok, r = pcall(fn, z, c)
        if not ok then return maxit, 0, 0, 0, 0 end
        z = tocx(r)
        n = n + 1
      end
      return n, m2, z[1], z[2], 0
    end
  end
  local init, step, acc = 'local acc = 0', nil, ''
  if kind == 'lambda' then
    step = 'local wr, wi = zr - zr*zr + zi*zi, zi - 2*zr*zi\nzr, zi = ar*wr - ai*wi, ar*wi + ai*wr'
  elseif kind == 'mcmullen' then
    local m = num(P.polepower, d)
    step = powsource(d, 'wr', 'wi') .. '\n' .. powsource(m, 'vr', 'vi') .. [[

      local q = vr*vr + vi*vi
      if q == 0 then return n, 2 * R2 + 4, 1e3, 0, acc end
      zr, zi = wr + (ar*vr + ai*vi)/q, wi + (ai*vr - ar*vi)/q]]
  elseif kind == 'phoenix' then
    local pr, pim = pair(P.p, -0.5, 0)
    init = init .. '\nlocal lr, li = 0, 0'
    step = powsource(d, 'wr', 'wi') .. fmt([[

      local qr, qi = zr, zi
      zr = wr + ar + (%.17g)*lr - (%.17g)*li
      zi = wi + ai + (%.17g)*li + (%.17g)*lr
      lr, li = qr, qi]], pr, pim, pr, pim)
  else
    step = (PRE[kind] or '') .. '\n' .. powsource(d, 'wr', 'wi') .. '\n'
      .. (POST[kind] or '') .. '\nzr, zi = wr + ar, wi + ai'
  end
  local col = P.coloring
  if col == 'trap' then
    local tx, ty = pair(P.trapcenter, 0, 0)
    local tr = num(P.trapradius, 0.5)
    local shape = P.trap or 'cross'
    local e = ({
      point = fmt('sqrt((zr-(%.17g))^2 + (zi-(%.17g))^2)', tx, ty),
      cross = fmt('min(abs(zr-(%.17g)), abs(zi-(%.17g)))', tx, ty),
      line = fmt('abs(zi-(%.17g))', ty),
      circle = fmt('abs(sqrt((zr-(%.17g))^2 + (zi-(%.17g))^2) - (%.17g))', tx, ty, tr),
    })[shape]
    if not e then warn('trap: point, cross, line oder circle erwartet'); e = 'abs(zi)' end
    init = init:gsub('acc = 0', 'acc = 1e300')
    acc = 'local e = ' .. e .. '\nif e < acc then acc = e end'
  elseif col == 'stripes' then
    init = init .. '\nlocal last = 0'
    acc = fmt('last = 0.5 + 0.5*sin(%.17g*atan(zi, zr))\nacc = acc + last', num(P.stripes, 5))
  end
  local src = [[
    local abs, min, sqrt, sin, cos, atan = math.abs, math.min, math.sqrt, math.sin, math.cos, math.atan
    return function(zr, zi, ar, ai, maxit, R2)
      local n, m2 = 0, zr*zr + zi*zi
      ]] .. init .. [[

      while n < maxit do
        m2 = zr*zr + zi*zi
        if m2 > R2 then break end
        ]] .. step .. '\n' .. acc .. [[

        n = n + 1
      end
      return n, m2, zr, zi, acc]] .. (col == 'stripes' and ', last' or '') .. [[

    end]]
  return assert(load(src, 'iteration', 't', {math = math}))()
end

-- alles, was nicht vom Ausschnitt abhaengt
local function escapesetup(P)
  local S = {julia = bool(P.julia, false)}
  local kind = P.type or 'power'
  kind = ESCALIAS[kind] or kind
  if not (ESCTYPES[kind] or kind == 'newton' or kind == 'formula') then
    warn('unbekannter Typ ' .. kind); kind = 'power'
  end
  S.kind = kind
  S.maxit = max(1, int(P.iterations, 100))
  S.d = num(P.power, kind == 'mcmullen' and 3 or 2)
  S.ss = max(1, int(P.antialias, 1))
  S.R = num(P.bailout, 100)
  S.coloring = P.coloring or 'smooth'
  S.cols = colors(P, DEFAULTPAL)
  S.inside = P.inside or {0, 0, 0}
  if P.bw then S.inside = togray(S.inside) end
  if kind ~= 'newton' then S.iter = escapeiter(P, kind, S.d) end
  return S
end

-- Vorgabe-Ausschnitt je Typ
local function escapedomain(S)
  local k, j = S.kind, S.julia
  if k == 'newton' then return -1.5, -1.5, 1.5, 1.5 end
  if k == 'burning ship' then return -2.2, -1.8, 1.4, 1 end
  if j then
    if k == 'power' then return -1.6, -1, 1.6, 1 end
    if k == 'lambda' then return -1, -1, 2, 1 end
    if k == 'mcmullen' then return -1.3, -1.3, 1.3, 1.3 end
    return -1.6, -1.3, 1.6, 1.3
  end
  if k == 'lambda' then return -2.4, -1.8, 4.4, 1.8 end
  if k == 'mcmullen' then return -0.3, -0.3, 0.3, 0.3 end
  if k == 'phoenix' then return -2, -1.5, 1.4, 1.5 end
  return -2.2, -1.3, 0.8, 1.3
end

-- Ausschnitt rechnen: Zeilen (RGB-Strings, oben zuerst), Zahl der Proben in
-- der Menge; mask (Tabelle) bekommt je Bildpunkt true, wenn er innen liegt
local function escaperender(P, S, x0, y0, x1, y1, nx, ny, cr, ci, mask)
  local maxit, d, ss, R, inside = S.maxit, S.d, S.ss, S.R, S.inside
  local kind, julia, iter, coloring, cols = S.kind, S.julia, S.iter, S.coloring, S.cols
  local R2 = R * R
  local cycle = num(P.cycle, 0)
  local cyclic = cycle > 0
  local gamma, offset = num(P.gamma, 1), num(P.paletteshift, 0)
  local logd = log(abs(d) > 1 and abs(d) or 2)
  local logR = log(R)
  local hx, hy = (x1 - x0) / nx, (y1 - y0) / ny
  if max(abs(x0), abs(x1), abs(y0), abs(y1)) * 2.3e-16 > hx * 0.3 then
    warn('Ausschnitt zu klein fuer die Rechengenauigkeit (etwa 1e-13)')
  end
  -- Farbtabelle
  local NL = 1024
  local lut = {}
  for i = 0, NL - 1 do
    local c = cyclic and palette(cols, i / NL, true) or palette(cols, i / (NL - 1))
    lut[i] = {c[1], c[2], c[3]}
  end
  local plain = gamma == 1 and offset == 0
  local function look(t)
    if not plain then
      if t < 0 then t = 0 end
      t = t ^ gamma + offset
      if offset ~= 0 then t = t % 1 end
    end
    local k = floor(t * (NL - 1) + 0.5)
    if k < 0 or k ~= k then k = 0 elseif k > NL - 1 then k = NL - 1 end
    return lut[k]
  end
  local lmax = log(1 + maxit)
  local function smoothmu(n, m2)
    local mu = n
    if m2 > 1 then
      local lz = 0.5 * log(m2)
      if lz > 0 then mu = n + 1 - log(lz / logR) / logd end
      if mu < 0 then mu = 0 end
    end
    return mu
  end
  -- Startwerte zu einem Bildpunkt
  local start
  if julia then start = function(px, py) return px, py, cr, ci end
  elseif kind == 'lambda' then start = function(px, py) return 0.5, 0, px, py end
  elseif kind == 'mcmullen' then
    local m = num(P.polepower, d) -- kritischer Punkt z^(d+m) = m c/d
    start = function(px, py)
      local r, th = sqrt(px * px + py * py) * m / d, atan(py, px)
      r = r ^ (1 / (d + m)); th = th / (d + m)
      return r * cos(th), r * sin(th), px, py
    end
  else start = function(px, py) return 0, 0, px, py end end
  local cardioid = kind == 'power' and d == 2 and not julia and coloring ~= 'trap'
  local twopass = coloring == 'histogram' or bool(P.normalize, false)
  local store, nstore = {}, 0

  local pixel
  if kind == 'newton' then
    local deg = floor(d + 0.5)
    if deg < 2 or deg > 12 or P.power == nil then deg = 3 end
    local roots = {}
    for k = 0, deg - 1 do roots[k + 1] = {cos(2 * pi * k / deg), sin(2 * pi * k / deg)} end
    local rc = {}
    for k = 1, deg do rc[k] = palette(cols, (k - 1) / deg, true) end
    if #cols >= deg then for k = 1, deg do rc[k] = cols[k] end end
    local shade = num(P.shade, 0.6)
    local ar, ai = pair(P.relaxation, 1, 0)
    local eps = 1e-6
    pixel = function(px, py)
      local zr, zi = px, py
      for n = 0, maxit - 1 do
        for k = 1, deg do
          local dr, di = zr - roots[k][1], zi - roots[k][2]
          if dr * dr + di * di < eps then
            local f = 1 - shade * min(1, (n / maxit) ^ 0.5 * 2.5)
            if f < 0 then f = 0 end
            local c = rc[k]
            return {c[1] * f, c[2] * f, c[3] * f}
          end
        end
        -- z^(deg-1)
        local pr, pi_ = 1, 0
        for _ = 1, deg - 1 do pr, pi_ = pr * zr - pi_ * zi, pr * zi + pi_ * zr end
        local fr = (pr * zr - pi_ * zi) - 1
        local fi = pr * zi + pi_ * zr
        local gr, gi = deg * pr, deg * pi_
        local den = gr * gr + gi * gi
        if den == 0 then return inside end
        local ur, ui = (fr * gr + fi * gi) / den, (fi * gr - fr * gi) / den
        zr, zi = zr - (ar * ur - ai * ui), zi - (ar * ui + ai * ur)
      end
      return inside
    end
  else
    local color
    if coloring == 'smooth' or coloring == 'bands' or coloring == 'histogram' then
      local smooth = coloring ~= 'bands'
      color = function(n, m2)
        local mu = smooth and smoothmu(n, m2) or n
        if cyclic then return look((mu / cycle) % 1) end
        return look(log(1 + mu) / lmax)
      end
      if twopass and not cyclic then
        color = function(n, m2)
          nstore = nstore + 1
          local e = {smooth and smoothmu(n, m2) or n}
          store[nstore] = e
          return e
        end
      end
    elseif coloring == 'zebra' then
      color = function(n) return look(n % 2 == 0 and 0 or 1) end
    elseif coloring == 'binary' then
      color = function(_, _, _, zi) return look(zi > 0 and 0 or 1) end
    elseif coloring == 'distance' then
      local e = hx * 1e-3
      local thick = num(P.thickness, 1.5) * hx
      color = function(n, m2, zr, zi, _, _, px, py)
        local a, b, c, dd = start(px + e, py)
        local _, _, ur, ui = iter(a, b, c, dd, n, 1e300)
        local dz = sqrt((ur - zr) ^ 2 + (ui - zi) ^ 2) / e
        if dz == 0 or dz ~= dz or m2 <= 1 then return look(1) end
        local m = sqrt(m2)
        return look(1 - exp(-m * log(m) / dz / thick))
      end
    elseif coloring == 'trap' then
      local size = num(P.trapsize, 0.5)
      color = function(_, _, _, _, acc) return look(min(1, acc / size) ^ 0.5) end
    elseif coloring == 'stripes' then
      color = function(n, m2, _, _, acc, last)
        if n < 1 then return look(0) end
        local a1 = acc / n
        local a0 = n > 1 and (acc - last) / (n - 1) or a1
        local f = smoothmu(n, m2) - n
        f = max(0, min(1, f))
        return look(a0 + f * (a1 - a0))
      end
    else
      warn('unbekannte Faerbung ' .. tostring(coloring))
      color = function(n, m2) return look(log(1 + smoothmu(n, m2)) / lmax) end
    end
    local trapin = coloring == 'trap' and P.inside == nil
    pixel = function(px, py)
      if cardioid then -- Hauptkardioide und Periode-2-Kreis
        local q = (px - 0.25) ^ 2 + py * py
        if q * (q + px - 0.25) <= 0.25 * py * py or (px + 1) ^ 2 + py * py <= 0.0625 then
          return inside
        end
      end
      local a, b, c, dd = start(px, py)
      local n, m2, zr, zi, acc, last = iter(a, b, c, dd, maxit, R2)
      if n >= maxit and not trapin then return inside end
      return color(n, m2, zr, zi, acc, last, px, py)
    end
  end

  local rows, inv, char, insidecount = {}, 1 / (ss * ss), string.char, 0
  local grid = twopass and {} or nil
  for j = 0, ny - 1 do
    local row = {}
    for i = 0, nx - 1 do
      local r, g, b, inn = 0, 0, 0, 0
      local cell = grid and {} or nil
      for sj = 0, ss - 1 do
        local py = y1 - (j + (sj + 0.5) / ss) * hy
        for si = 0, ss - 1 do
          local c = pixel(x0 + (i + (si + 0.5) / ss) * hx, py)
          if c == inside then inn = inn + 1 end
          if grid then cell[#cell + 1] = c
          else r, g, b = r + c[1], g + c[2], b + c[3] end
        end
      end
      insidecount = insidecount + inn
      if mask then mask[j * nx + i] = 2 * inn >= ss * ss end
      if grid then row[i + 1] = cell
      else row[i + 1] = char(to255(r * inv), to255(g * inv), to255(b * inv)) end
    end
    if grid then grid[j + 1] = row else rows[j + 1] = concat(row) end
  end
  if grid then
    -- zweiter Durchgang: Werte auf [0,1] verteilen
    if nstore > 0 then
      if coloring == 'histogram' then
        table.sort(store, function(p, q) return p[1] < q[1] end)
        local i = 1
        while i <= nstore do
          local k = i
          while k < nstore and store[k + 1][1] == store[i][1] do k = k + 1 end
          local t = nstore > 1 and ((i + k) / 2 - 1) / (nstore - 1) or 0
          for q = i, k do store[q].t = t end
          i = k + 1
        end
      else
        local lo, hi = 1e300, -1e300
        for i = 1, nstore do
          local v = log(1 + store[i][1])
          store[i].t = v
          lo, hi = min(lo, v), max(hi, v)
        end
        local w_ = hi > lo and hi - lo or 1
        for i = 1, nstore do store[i].t = (store[i].t - lo) / w_ end
      end
      for i = 1, nstore do
        local c = look(store[i].t)
        store[i][1], store[i][2], store[i][3] = c[1], c[2], c[3]
      end
    end
    for j = 1, ny do
      local row = grid[j]
      for i = 1, nx do
        local r, g, b = 0, 0, 0
        for _, c in ipairs(row[i]) do r, g, b = r + c[1], g + c[2], b + c[3] end
        row[i] = char(to255(r * inv), to255(g * inv), to255(b * inv))
      end
      rows[j] = concat(row)
    end
  end
  return rows, insidecount
end

local function escape(P)
  local S = escapesetup(P)
  local dx0, dy0, dx1, dy1 = escapedomain(S)
  local x0, y0 = point(P, 1, dx0, dy0)
  local x1, y1 = point(P, 2, dx1, dy1)
  if x1 < x0 then x0, x1 = x1, x0 end
  if y1 < y0 then y0, y1 = y1, y0 end
  local X0, Y0, X1, Y1 = x0, y0, x1, y1
  local zoom = num(P.zoom, 1)
  if zoom ~= 1 and zoom > 0 then -- Ausschnitt um target, Bild bleibt im Rechteck
    local tx, ty = pair(P.target, (x0 + x1) / 2, (y0 + y1) / 2)
    x0, y0, x1, y1 = tx + (x0 - tx) / zoom, ty + (y0 - ty) / zoom,
                     tx + (x1 - tx) / zoom, ty + (y1 - ty) / zoom
  end
  local nx = max(2, int(P.pixels, 400))
  local ny = max(2, floor(nx * (y1 - y0) / (x1 - x0) + 0.5))
  local cr, ci = pair(P.c, -0.8, 0.156)
  if S.kind == 'mcmullen' and not P.c then cr, ci = -0.01, 0 end
  local mask = REC and {} or nil
  local rows, insidecount = escaperender(P, S, x0, y0, x1, y1, nx, ny, cr, ci, mask)
  if REC then
    REC.mask(mask, nx, ny, x0, y0, x1, y1)
  else
    if bool(P.flipy, false) then
      local t = {}
      for j = 1, ny do t[j] = rows[ny + 1 - j] end
      rows = t
    end
    local file = P.pngbase .. '.png'
    writepng(file, nx, ny, rows, false)
    image(P, file, X0, Y0, X1, Y1)
  end
  local part = insidecount / (nx * ny * S.ss * S.ss)
  setvalue('pixels', nx * ny)
  setvalue('width', nx)
  setvalue('height', ny)
  setvalue('inside', part, 4)
  setvalue('area', part * (x1 - x0) * (y1 - y0), zoom == 1 and 4 or 15)
  if zoom ~= 1 then setvalue('section', x1 - x0, 15) end
end

---------------------------------------------------------------------------
-- Lyapunov-Fraktal: logistische Abbildung mit periodisch wechselndem r
---------------------------------------------------------------------------
local LYAPAL = {{0.05, 0.10, 0.25}, {0.0784, 0.4706, 0.6275}, {0.85, 0.75, 0.25}, {1, 0.97, 0.75}}
local function lyapunov(P)
  local x0, y0 = point(P, 1, 2, 2)
  local x1, y1 = point(P, 2, 4, 4)
  if x1 < x0 then x0, x1 = x1, x0 end
  if y1 < y0 then y0, y1 = y1, y0 end
  local seq = {}
  for ch in (P.sequence or 'AB'):upper():gmatch('[AB]') do seq[#seq + 1] = ch == 'A' end
  if #seq == 0 then warn('sequence: Folge aus A und B erwartet'); seq = {true, false} end
  local ns = #seq
  local nx = max(2, int(P.pixels, 300))
  local ny = max(2, floor(nx * (y1 - y0) / (x1 - x0) + 0.5))
  local ss = max(1, int(P.antialias, 1))
  local its, skip = max(1, int(P.iterations, 200)), int(P.transient, 60)
  local start = num(P.start, 0.5)
  local cols = colors(P, LYAPAL)
  local chaos = P.inside or {0.02, 0.02, 0.06}
  if P.bw then chaos = togray(chaos) end
  local scale = num(P.scalelambda, 1)
  local gamma = num(P.gamma, 1)
  local lut = {}
  for i = 0, 255 do lut[i] = palette(cols, i / 255) end
  local rs, ordered = {}, 0
  local function expo(a, b)
    for i = 1, ns do rs[i] = seq[i] and a or b end
    local x, i = start, 0
    for _ = 1, skip do
      i = i + 1; if i > ns then i = 1 end
      x = rs[i] * x * (1 - x)
    end
    local s, prod = 0, 1
    for n = 1, its do
      i = i + 1; if i > ns then i = 1 end
      local r = rs[i]
      x = r * x * (1 - x)
      prod = prod * abs(r * (1 - 2 * x))
      if n % 16 == 0 or prod < 1e-200 then
        if prod < 1e-200 then return -50 end
        s = s + log(prod); prod = 1
      end
      if x ~= x or abs(x) > 1e6 then return 50 end
    end
    if prod > 0 then s = s + log(prod) else return -50 end
    return s / its
  end
  local rows, char, inv = {}, string.char, 1 / (ss * ss)
  for j = 0, ny - 1 do
    local row = {}
    for i = 0, nx - 1 do
      local r, g, b = 0, 0, 0
      for sj = 0, ss - 1 do for si = 0, ss - 1 do
        local l = expo(x0 + (i + (si + 0.5) / ss) / nx * (x1 - x0),
                       y1 - (j + (sj + 0.5) / ss) / ny * (y1 - y0))
        local c = chaos
        if l <= 0 then
          ordered = ordered + 1
          c = lut[floor((1 - exp(l / scale)) ^ gamma * 255 + 0.5)]
        end
        r, g, b = r + c[1], g + c[2], b + c[3]
      end end
      row[i + 1] = char(to255(r * inv), to255(g * inv), to255(b * inv))
    end
    rows[j + 1] = concat(row)
  end
  local file = P.pngbase .. '.png'
  writepng(file, nx, ny, rows, false)
  image(P, file, x0, y0, x1, y1)
  setvalue('ordered', ordered / (nx * ny * ss * ss), 4)
end

---------------------------------------------------------------------------
-- Buddhabrot: Dichte der Bahnen, die ins Unendliche laufen
---------------------------------------------------------------------------
local function buddhabrot(P)
  local x0, y0 = point(P, 1, -2, -1.4)
  local x1, y1 = point(P, 2, 1.1, 1.4)
  local nx = max(2, int(P.pixels, 300))
  local ny = max(2, floor(nx * (y1 - y0) / (x1 - x0) + 0.5))
  local limits = numlist(P.iterations or '200')
  table.sort(limits, function(a, b) return a > b end)
  local nl = min(3, #limits)
  local maxit = limits[1]
  local rnd = newrand(int(P.seed, 1))
  local N = int(P.points, 200000)
  local anti = bool(P.anti, false)
  local H = {}
  for k = 1, nl do H[k] = {} end
  local ox, oy = {}, {}
  local kx, ky = nx / (x1 - x0), ny / (y1 - y0)
  for _ = 1, N do
    local a, b = -2 + 4 * rnd:next(), 2 * rnd:next()
    local q = (a - 0.25) ^ 2 + b * b
    local bulb = q * (q + a - 0.25) <= 0.25 * b * b or (a + 1) ^ 2 + b * b <= 0.0625
    if anti or not bulb then
      local zr, zi, n = 0, 0, 0
      while n < maxit do
        local r2, i2 = zr * zr, zi * zi
        if r2 + i2 > 16 then break end
        zi = 2 * zr * zi + b
        zr = r2 - i2 + a
        n = n + 1
        ox[n], oy[n] = zr, zi
      end
      if (n < maxit) ~= anti then
        for i = 1, n do
          local px = floor((ox[i] - x0) * kx)
          if px >= 0 and px < nx then
            for s = -1, 1, 2 do -- Symmetrie zur reellen Achse
              local py = floor((y1 - s * oy[i]) * ky)
              if py >= 0 and py < ny then
                local key = py * nx + px
                for k = 1, nl do
                  if anti or n < limits[k] then H[k][key] = (H[k][key] or 0) + 1 end
                end
              end
            end
          end
        end
      end
    end
  end
  local mx = {}
  for k = 1, nl do -- oberste 0,2 % abschneiden
    local t = {}
    for _, v in pairs(H[k]) do t[#t + 1] = v end
    table.sort(t)
    mx[k] = max(1, t[max(1, floor(#t * 0.998))] or 1)
  end
  local cols = colors(P, {{0.01, 0.02, 0.06}, {0.0784, 0.4706, 0.6275}, {0.75, 0.9, 1}, {1, 1, 1}})
  local gamma = num(P.gamma, 0.5)
  local rows, char = {}, string.char
  for j = 0, ny - 1 do
    local row = {}
    for i = 0, nx - 1 do
      local c = {}
      for k = 1, nl do c[k] = min(1, (H[k][j * nx + i] or 0) / mx[k]) ^ gamma end
      local p
      if nl == 1 then p = palette(cols, c[1])
      else p = {c[1], c[2], c[3] or 0}; if P.bw then p = togray(p) end end
      row[i + 1] = char(to255(p[1]), to255(p[2]), to255(p[3]))
    end
    rows[j + 1] = concat(row)
  end
  local file = P.pngbase .. '.png'
  writepng(file, nx, ny, rows, false)
  image(P, file, x0, y0, x1, y1)
end

-- Bahn einer Iteration z -> z^2 + c (bzw. z^d + c)
local function orbit(P)
  local zr, zi = point(P, 1, 0, 0)
  local cr, ci = pair(P.c, -0.8, 0.156)
  if bool(P.mandelbrot, false) then cr, ci = zr, zi; zr, zi = 0, 0 end
  local d = num(P.power, 2)
  local steps = int(P.steps, 20)
  local pts = {zr, zi}
  local R2 = num(P.bailout, 1000) ^ 2
  for _ = 1, steps do
    local m2 = zr * zr + zi * zi
    if m2 > R2 then break end
    if d == 2 then zr, zi = zr * zr - zi * zi + cr, 2 * zr * zi + ci
    else
      local r = m2 ^ (d / 2)
      local th = d * atan(zi, zr)
      zr, zi = r * cos(th) + cr, r * sin(th) + ci
    end
    pts[#pts + 1] = zr
    pts[#pts + 1] = zi
  end
  local cols = colors(P)
  local n = #pts // 2
  local g = newgroup(cols[1], nil, 'fractal orbit, tf@user')
  if #cols == 1 then g:poly(pts) ; g:flush()
  else
    for k = 1, n - 1 do
      local gk = newgroup(palette(cols, (k - 1) / max(1, n - 2)), nil, 'fractal orbit, tf@user')
      gk:poly({pts[2 * k - 1], pts[2 * k], pts[2 * k + 1], pts[2 * k + 2]})
      gk:flush()
    end
  end
  if bool(P.showpoints, true) then
    local gd = groupset('fractal orbit point', P.dotsize and 2 * DOT or 2.5)
    for k = 1, n do
      local c = levelcolor(cols, k - 1, n - 1)
      gd.get(#cols == 1 and 1 or k, c):dot(pts[2 * k - 1], pts[2 * k])
    end
    gd.flush()
  end
  setvalue('steps', n - 1)
  setvalue('x', pts[#pts - 1], 6)
  setvalue('y', pts[#pts], 6)
  setvalue('abs', sqrt(pts[#pts - 1] ^ 2 + pts[#pts] ^ 2), 6)
end

---------------------------------------------------------------------------
-- Logistische Abbildung: Feigenbaum-Diagramm und Spinnwebdiagramm
---------------------------------------------------------------------------
local function mapfunction(P)
  local src = P.func
  if not src or src == '' then return function(x, r) return r * x * (1 - x) end end
  local f, err = load('return function(x,r) return ' .. src .. ' end', 'funktion', 't', mathenv)
  if not f then warn('Funktion fehlerhaft: ' .. tostring(err)); return function(x, r) return r * x * (1 - x) end end
  return f()
end

local function bifurcation(P)
  local r0, x0 = point(P, 1, 2.8, 0)
  local r1, x1 = point(P, 2, 4, 1)
  if r1 < r0 then r0, r1 = r1, r0 end
  if x1 < x0 then x0, x1 = x1, x0 end
  local nx = max(2, int(P.pixels, 500))
  local aspect = (x1 - x0) / (r1 - r0)
  if P.at and P.width and P.height then aspect = num(P.height, 1) / num(P.width, 1) end
  local ny = max(2, int(P.vpixels, floor(nx * aspect + 0.5)))
  local skip = int(P.transient, 300)
  local its = int(P.iterations, 300)
  local ss = max(1, int(P.samples, 4))
  local start = num(P.start, 0.5)
  local f = mapfunction(P)
  local cols = colors(P, {{0, 0, 0}})
  local gain = num(P.intensity, 1)
  local rows = {}
  local grid = {}
  for j = 1, ny do grid[j] = {} end
  local colcol = {}
  for i = 0, nx - 1 do
    local c = palette(cols, nx > 1 and i / (nx - 1) or 0)
    colcol[i + 1] = {to255(c[1]), to255(c[2]), to255(c[3])}
    for s = 0, ss - 1 do
      local r = r0 + (i + (s + 0.5) / ss) / nx * (r1 - r0)
      local x = start
      for _ = 1, skip do x = f(x, r) end
      for _ = 1, its do
        x = f(x, r)
        if x ~= x or abs(x) > 1e10 then break end
        local j = floor((x1 - x) / (x1 - x0) * ny) + 1
        if j >= 1 and j <= ny then grid[j][i + 1] = (grid[j][i + 1] or 0) + 1 end
      end
    end
  end
  local char = string.char
  local k = 3 * gain * ny / (its * ss)
  for j = 1, ny do
    local row, g = {}, grid[j]
    for i = 1, nx do
      local h = g[i] or 0
      local a = 0
      if h > 0 then a = 1 - exp(-(0.35 + h * k)) end
      local c = colcol[i]
      row[i] = char(c[1], c[2], c[3], to255(a))
    end
    rows[j] = concat(row)
  end
  local file = P.pngbase .. '.png'
  writepng(file, nx, ny, rows, true)
  image(P, file, r0, x0, r1, x1)
end

local function cobweb(P)
  local f = mapfunction(P)
  local r = num(P.r, 3.2)
  local x = num(P.start, 0.2)
  local steps = int(P.steps, 30)
  local ox, oy = point(P, 1, 0, 0)
  local a, b = pair(P.domain and P.domain:gsub(':', ',') or nil, 0, 1)
  local cols = colors(P)
  -- Graph
  local gp = {}
  local N = 200
  for i = 0, N do
    local t = a + (b - a) * i / N
    gp[#gp + 1] = ox + t
    gp[#gp + 1] = oy + f(t, r)
  end
  local g = newgroup(cols[1], nil, 'fractal cobweb graph')
  g:poly(gp); g:flush()
  g = newgroup(cols[1], nil, 'fractal cobweb diagonal')
  g:poly({ox + a, oy + a, ox + b, oy + b}); g:flush()
  -- Spinnweb
  local pts = {ox + x, oy}
  for _ = 1, steps do
    local y = f(x, r)
    if y ~= y or abs(y) > 1e6 then break end
    pts[#pts + 1] = ox + x; pts[#pts + 1] = oy + y
    pts[#pts + 1] = ox + y; pts[#pts + 1] = oy + y
    x = y
  end
  local n = #pts // 2
  if #cols == 1 then
    g = newgroup(cols[1], nil, 'fractal cobweb path, tf@user'); g:poly(pts); g:flush()
  else
    for k = 1, n - 1 do
      g = newgroup(palette(cols, (k - 1) / max(1, n - 2)), nil, 'fractal cobweb path, tf@user')
      g:poly({pts[2 * k - 1], pts[2 * k], pts[2 * k + 1], pts[2 * k + 2]}); g:flush()
    end
  end
  setvalue('x', x, 6)
end

---------------------------------------------------------------------------
-- Iterierte Funktionensysteme (IFS)
---------------------------------------------------------------------------
local s3 = sqrt(3)
local IFS = {
  fern = {{0, 0, 0, 0.16, 0, 0, 0.01}, {0.85, 0.04, -0.04, 0.85, 0, 1.6, 0.85},
          {0.2, -0.26, 0.23, 0.22, 0, 1.6, 0.07}, {-0.15, 0.28, 0.26, 0.24, 0, 0.44, 0.07}},
  ['fern 2'] = {{0, 0, 0, 0.25, 0, -0.4, 0.02}, {0.95, 0.005, -0.005, 0.93, -0.002, 0.5, 0.84},
          {0.035, -0.2, 0.16, 0.04, -0.09, 0.02, 0.07}, {-0.04, 0.2, 0.16, 0.04, 0.083, 0.12, 0.07}},
  sierpinski = {{0.5, 0, 0, 0.5, 0, 0}, {0.5, 0, 0, 0.5, 0.5, 0}, {0.5, 0, 0, 0.5, 0.25, s3 / 4}},
  carpet = {}, vicsek = {}, ['cantor dust'] = {},
  dragon = {{0.5, -0.5, 0.5, 0.5, 0, 0}, {-0.5, -0.5, 0.5, -0.5, 1, 0}},
  ['twin dragon'] = {{0.5, -0.5, 0.5, 0.5, 0, 0}, {-0.5, 0.5, -0.5, -0.5, 1, 0}},
  levy = {{0.5, 0.5, -0.5, 0.5, 0, 0}, {0.5, -0.5, 0.5, 0.5, 0.5, -0.5}},
  koch = {{1 / 3, 0, 0, 1 / 3, 0, 0}, {1 / 6, -s3 / 6, s3 / 6, 1 / 6, 1 / 3, 0},
          {1 / 6, s3 / 6, -s3 / 6, 1 / 6, 0.5, s3 / 6}, {1 / 3, 0, 0, 1 / 3, 2 / 3, 0}},
  tree = {{0, 0, 0, 0.5, 0, 0, 0.05}, {0.42, -0.42, 0.42, 0.42, 0, 0.2, 0.4},
          {0.42, 0.42, -0.42, 0.42, 0, 0.2, 0.4}, {0.1, 0, 0, 0.1, 0, 0.2, 0.15}},
  spiral = {{0.787879, -0.424242, 0.242424, 0.859848, 1.758647, 1.408065, 0.9},
            {-0.121212, 0.257576, 0.151515, 0.053030, -6.721654, 1.377236, 0.05},
            {0.181818, -0.136364, 0.090909, 0.181818, 6.086107, 1.568035, 0.05}},
  pentaflake = {},
  crystal = {{0.696970, -0.481061, -0.393939, -0.662879, 2.147003, 10.310288, 0.75},
             {0.090909, -0.443182, 0.515152, -0.094697, 4.286558, 2.925762, 0.25}},
}
for i = 0, 2 do for j = 0, 2 do
  if not (i == 1 and j == 1) then
    IFS.carpet[#IFS.carpet + 1] = {1 / 3, 0, 0, 1 / 3, i / 3, j / 3}
  end
  if (i + j) % 2 == 0 then IFS.vicsek[#IFS.vicsek + 1] = {1 / 3, 0, 0, 1 / 3, i / 3, j / 3} end
end end
for i = 0, 1 do for j = 0, 1 do
  IFS['cantor dust'][#IFS['cantor dust'] + 1] = {1 / 3, 0, 0, 1 / 3, 2 * i / 3, 2 * j / 3}
end end
do
  local r = (3 - sqrt(5)) / 2
  for k = 0, 4 do
    local a = (90 + 72 * k) * rad
    IFS.pentaflake[#IFS.pentaflake + 1] = {r, 0, 0, r, (1 - r) * cos(a), (1 - r) * sin(a)}
  end
  -- Mitte: um 180 Grad gedreht
  IFS.pentaflake[6] = {-r, 0, 0, -r, 0, 0}
end
F.ifspresets = IFS

local function ifsmaps(P)
  local maps
  if P.maps and P.maps ~= '' then
    maps = {}
    for row in tostring(P.maps):gmatch('[^;]+') do
      local t = numlist(row)
      if #t >= 6 then maps[#maps + 1] = t end
    end
  else
    maps = IFS[P.preset or 'fern']
    if not maps then warn('unbekanntes IFS ' .. tostring(P.preset)); maps = IFS.fern end
  end
  -- Wahrscheinlichkeiten
  local sum = 0
  local probs = {}
  for k, m in ipairs(maps) do
    local p = m[7]
    if not p or p <= 0 then p = max(abs(m[1] * m[4] - m[2] * m[3]), 0.01) end
    probs[k] = p
    sum = sum + p
  end
  local acc = 0
  for k = 1, #maps do acc = acc + probs[k] / sum; probs[k] = acc end
  probs[#maps] = 1.0000001
  return maps, probs
end

-- Aehnlichkeitsdimension nach Moran (bei Aehnlichkeitsabbildungen exakt)
local function moran(ratios)
  local function s(D) local t = 0 for _, r in ipairs(ratios) do t = t + r ^ D end return t end
  if #ratios == 0 then return 0 end
  local lo, hi = 0, 10
  if s(hi) > 1 then return hi end
  for _ = 1, 100 do
    local mid = (lo + hi) / 2
    if s(mid) > 1 then lo = mid else hi = mid end
  end
  return (lo + hi) / 2
end
local function ifsdimension(maps)
  local ratios, exact = {}, true
  for k, m in ipairs(maps) do
    local a, b, c, d = m[1], m[2], m[3], m[4]
    local det = abs(a * d - b * c)
    ratios[k] = sqrt(det)
    local sim = (abs(a - d) < 1e-6 and abs(b + c) < 1e-6) or (abs(a + d) < 1e-6 and abs(b - c) < 1e-6)
    if not sim then exact = false end
  end
  return moran(ratios), exact
end

local function ifs(P)
  local maps, probs = ifsmaps(P)
  local ox, oy = point(P, 1, 0, 0)
  local N = int(P.points, 20000)
  local mode = P.mode or 'dots'
  local cols = colors(P)
  local bymap = #cols > 1 and P.colorby ~= 'none'
  local rnd = newrand(int(P.seed, 1))
  local nm = #maps
  local function pick()
    local u = rnd:next()
    for k = 1, nm do if u < probs[k] then return k end end
    return nm
  end
  local function apply(m, x, y) return m[1] * x + m[2] * y + m[5], m[3] * x + m[4] * y + m[6] end
  -- umschliessendes Rechteck des Attraktors
  local bx0, by0, bx1, by1 = 1e300, 1e300, -1e300, -1e300
  do
    local x, y = 0, 0
    local r2 = newrand(int(P.seed, 1) + 7)
    for i = 1, 8000 do
      local u, k = r2:next(), nm
      for j = 1, nm do if u < probs[j] then k = j; break end end
      x, y = apply(maps[k], x, y)
      if i > 30 then bx0, by0, bx1, by1 = min(bx0, x), min(by0, y), max(bx1, x), max(by1, y) end
    end
  end
  -- Lage: Verschiebung um (x,y) oder Einpassen in ein Rechteck
  local sc, tx, ty = 1, ox, oy
  if P.pts and P.pts[2] then
    local X0, Y0 = point(P, 1, 0, 0)
    local X1, Y1 = point(P, 2, 1, 1)
    sc = min(abs(X1 - X0) / max(bx1 - bx0, 1e-9), abs(Y1 - Y0) / max(by1 - by0, 1e-9))
    tx = (X0 + X1) / 2 - sc * (bx0 + bx1) / 2
    ty = (Y0 + Y1) / 2 - sc * (by0 + by1) / 2
  end
  local function place(x, y) return tx + sc * x, ty + sc * y end
  local dim, exact = ifsdimension(maps)
  setvalue('dimension', dim, 4)
  setvalue('exact', exact and 1 or 0)
  setvalue('maps', nm)
  if mode == 'copies' then
    -- Kopiermaschine: Startfigur (umschliessendes Rechteck) depth-mal abbilden
    local depth = int(P.depth, 4)
    local count = nm ^ depth
    if count > 60000 then
      depth = floor(log(60000) / log(nm))
      warn('copies: Tiefe auf ' .. depth .. ' begrenzt')
    end
    local shape = {bx0, by0, bx1, by0, bx1, by1, bx0, by1}
    if P.shape == 'square' then shape = {0, 0, 1, 0, 1, 1, 0, 1} end
    if P.shape == 'triangle' then shape = {0, 0, 1, 0, 0.5, s3 / 2} end
    local gs = groupset('fractal ifs copy, tf@user')
    local function rec(poly, level, first)
      if level == depth then
        local q = {}
        for i = 1, #poly, 2 do q[i], q[i + 1] = place(poly[i], poly[i + 1]) end
        local key = bymap and first or 1
        local c = bymap and palette(cols, nm > 1 and (first - 1) / (nm - 1) or 0) or cols[1]
        if #cols >= nm and bymap then c = cols[first] end
        gs.get(key, c):poly(q, true)
        return
      end
      for k = 1, nm do
        local q = {}
        for i = 1, #poly, 2 do q[i], q[i + 1] = apply(maps[k], poly[i], poly[i + 1]) end
        rec(q, level + 1, level == 0 and k or first)
      end
    end
    -- Bild der Kopie: aeussere Abbildung zuletzt anwenden -> rekursiv von innen
    -- (rec wendet die Abbildung des ersten Schritts auf die Figur an,
    --  die Gesamtfigur ist dieselbe Menge)
    rec(shape, 0, 1)
    gs.flush()
    setvalue('pieces', nm ^ depth)
    return
  end
  -- Chaosspiel
  local x, y = 0, 0
  for _ = 1, 30 do x, y = apply(maps[pick()], x, y) end
  if mode == 'image' then
    local pts, ks = {}, {}
    local bx0, by0, bx1, by1 = 1e300, 1e300, -1e300, -1e300
    for i = 1, N do
      local k = pick()
      x, y = apply(maps[k], x, y)
      pts[2 * i - 1], pts[2 * i], ks[i] = x, y, k
      bx0, by0, bx1, by1 = min(bx0, x), min(by0, y), max(bx1, x), max(by1, y)
    end
    local nx = max(2, int(P.pixels, 600))
    local wx, wy = bx1 - bx0, by1 - by0
    if wx <= 0 then wx = 1e-6 end
    if wy <= 0 then wy = 1e-6 end
    local ny = max(2, floor(nx * wy / wx + 0.5))
    local hits, cidx = {}, {}
    for i = 1, N do
      local px = min(nx - 1, floor((pts[2 * i - 1] - bx0) / wx * nx))
      local py = min(ny - 1, floor((by1 - pts[2 * i]) / wy * ny))
      local key = py * nx + px
      hits[key] = (hits[key] or 0) + 1
      cidx[key] = ks[i]
    end
    local gain = num(P.intensity, 1)
    local k = gain * nx * ny / N * 3
    local mc = {}
    for m = 1, nm do
      local c = bymap and palette(cols, nm > 1 and (m - 1) / (nm - 1) or 0) or cols[1]
      if bymap and #cols >= nm then c = cols[m] end
      mc[m] = {to255(c[1]), to255(c[2]), to255(c[3])}
    end
    local rows, char = {}, string.char
    for j = 0, ny - 1 do
      local row = {}
      for i = 0, nx - 1 do
        local h = hits[j * nx + i]
        if h then
          local c = mc[cidx[j * nx + i]]
          row[i + 1] = char(c[1], c[2], c[3], to255(1 - exp(-(0.8 + h * k))))
        else row[i + 1] = '\0\0\0\0' end
      end
      rows[j + 1] = concat(row)
    end
    local file = P.pngbase .. '.png'
    writepng(file, nx, ny, rows, true)
    local ix0, iy0 = place(bx0, by0)
    local ix1, iy1 = place(bx1, by1)
    image(P, file, ix0, iy0, ix1, iy1)
  else
    local gs = groupset('fractal dot, tf@user', 'dot')
    for _ = 1, N do
      local k = pick()
      x, y = apply(maps[k], x, y)
      local c, key = cols[1], 1
      if bymap then
        key = k
        c = palette(cols, nm > 1 and (k - 1) / (nm - 1) or 0)
        if #cols >= nm then c = cols[k] end
      end
      gs.get(key, c):dot(place(x, y))
    end
    gs.flush()
  end
  setvalue('points', N)
end

-- Hénon-Abbildungen
local DEFAULTSTARTS = '0.05,0.05;0.1,0.1;0.2,0.2;0.3,0.2;0.3,0.3;0.4,0.3;0.4,0.324;0.4,0.326;' ..
  '0.4,0.5;0.5,0.3;0.5,0.5;0.6,0.5;0.6,0.6;0.57,0.575;0.7,0.7;0.7,0.9'
local function henon(P)
  local ox, oy = point(P, 1, 0, 0)
  local cols = colors(P)
  local gs = groupset('fractal dot, tf@user', 'dot')
  local kind = P.type or 'attractor'
  if kind == 'attractor' then
    local a, b = num(P.a, 1.4), num(P.b, 0.3)
    local N = int(P.points, 10000)
    local x, y = pair(P.start, 0, 0)
    for _ = 1, 50 do x, y = 1 - a * x * x + y, b * x end
    for i = 1, N do
      x, y = 1 - a * x * x + y, b * x
      if abs(x) > 1e6 then warn('Henon: Bahn divergiert'); break end
      local key, c = 1, cols[1]
      if #cols > 1 then key = floor(16 * i / N); c = palette(cols, key / 16) end
      gs.get(key, c):dot(x + ox, y + oy)
    end
    setvalue('points', N)
  else
    local al = num(P.angle, 1.32837 / rad) * rad
    local ca, sa = cos(al), sin(al)
    local N = int(P.iterations, 500)
    local starts = {}
    for s in (P.starts or DEFAULTSTARTS):gmatch('[^;]+') do
      local t = numlist(s)
      if #t >= 2 then starts[#starts + 1] = t end
    end
    local defcols = {{1, 0, 0}, {1, 1, 0}, {0, 1, 0}, {0, 1, 1}, {0, 0, 1}, {1, 0, 1}}
    if not P.colors or #P.colors == 0 then cols = defcols end
    for k, s in ipairs(starts) do
      local x, y = s[1], s[2]
      local c = #cols == 1 and cols[1] or palette(cols, (k - 1) / #starts, #cols > 2)
      local g = gs.get(k, c)
      for _ = 1, N do
        x, y = x * ca - (y - x * x) * sa, x * sa + (y - x * x) * ca
        if abs(x) > 1.5 or abs(y) > 1.5 then break end
        g:dot(x + ox, y + oy)
      end
    end
    setvalue('orbits', #starts)
  end
  gs.flush()
end

---------------------------------------------------------------------------
-- Geometrische Fraktale
---------------------------------------------------------------------------
local function cantor(P)
  local x0, y0 = point(P, 1, 0, 0)
  local x1, y1 = point(P, 2, 10, -2)
  local depth = int(P.depth, 5)
  local gap = num(P.gap, 1 / 3)
  local bar = num(P.bar, 0.5)
  local cols = colors(P)
  local slot = (y0 - y1) / (depth + 1)
  local h = slot * bar
  local segs = {{x0, x1}}
  for k = 0, depth do
    local g = newgroup(levelcolor(cols, k, depth), nil, 'fractal fill, tf@user')
    local y = y0 - k * slot
    for _, s in ipairs(segs) do g:rect(s[1], y - h, s[2] - s[1], h) end
    g:flush()
    local nsegs = {}
    for _, s in ipairs(segs) do
      local l = (s[2] - s[1]) * (1 - gap) / 2
      nsegs[#nsegs + 1] = {s[1], s[1] + l}
      nsegs[#nsegs + 1] = {s[2] - l, s[2]}
    end
    segs = nsegs
  end
  local r = (1 - gap) / 2
  setvalue('dimension', log(2) / log(1 / r), 4)
  setvalue('pieces', 2 ^ depth)
  setvalue('length', (2 * r) ^ depth * (x1 - x0), 6)
end

local function sierpinski(P)
  local ax, ay = point(P, 1, 0, 0)
  local bx, by = point(P, 2, 4, 0)
  local cx_, cy = point(P, 3, 2, 2 * s3)
  local depth = int(P.depth, 5)
  local cols = colors(P)
  local gs = groupset('fractal fill, tf@user')
  local NB = 48
  local function rec(a1, a2, b1, b2, c1, c2, k)
    if k == 0 then
      local key, col = 1, cols[1]
      if #cols == 3 then
        -- baryzentrische Mischung der drei Eckfarben
        local mx, my = (a1 + b1 + c1) / 3, (a2 + b2 + c2) / 3
        local det = (by - cy) * (ax - cx_) + (cx_ - bx) * (ay - cy)
        local l1 = ((by - cy) * (mx - cx_) + (cx_ - bx) * (my - cy)) / det
        local l2 = ((cy - ay) * (mx - cx_) + (ax - cx_) * (my - cy)) / det
        local l3 = 1 - l1 - l2
        local q1, q2, q3 = floor(l1 * 12 + 0.5), floor(l2 * 12 + 0.5), floor(l3 * 12 + 0.5)
        key = q1 * 1000 + q2 * 30 + q3
        col = {}
        for i = 1, 3 do col[i] = l1 * cols[1][i] + l2 * cols[2][i] + l3 * cols[3][i] end
      elseif #cols > 1 then
        local t = ((a2 + b2 + c2) / 3 - min(ay, by, cy)) / (max(ay, by, cy) - min(ay, by, cy))
        key = floor(t * NB + 0.5)
        col = palette(cols, key / NB)
      end
      gs.get(key, col):poly({a1, a2, b1, b2, c1, c2}, true)
      return
    end
    local ab1, ab2 = (a1 + b1) / 2, (a2 + b2) / 2
    local bc1, bc2 = (b1 + c1) / 2, (b2 + c2) / 2
    local ca1, ca2 = (c1 + a1) / 2, (c2 + a2) / 2
    rec(a1, a2, ab1, ab2, ca1, ca2, k - 1)
    rec(ab1, ab2, b1, b2, bc1, bc2, k - 1)
    rec(ca1, ca2, bc1, bc2, c1, c2, k - 1)
  end
  rec(ax, ay, bx, by, cx_, cy, depth)
  gs.flush()
  local area = abs((bx - ax) * (cy - ay) - (cx_ - ax) * (by - ay)) / 2
  setvalue('dimension', log(3) / log(2), 4)
  setvalue('pieces', 3 ^ depth)
  setvalue('area', area * (3 / 4) ^ depth, 6)
end

local function carpet(P)
  local x0, y0 = point(P, 1, 0, 0)
  local x1, y1 = point(P, 2, 3, 3)
  local depth = int(P.depth, 4)
  local mask = (P.mask or '111101111'):gsub('[^01]', '')
  local n = floor(sqrt(#mask) + 0.5)
  if n * n ~= #mask or n < 2 then warn('mask: n*n Zeichen 0/1 erwartet'); mask, n = '111101111', 3 end
  local keep = {}
  for j = 0, n - 1 do for i = 0, n - 1 do
    -- Zeile 1 der Maske = oben
    if mask:sub(j * n + i + 1, j * n + i + 1) == '1' then keep[#keep + 1] = {i, n - 1 - j} end
  end end
  local nk = #keep
  local cols = colors(P)
  local leaves = #cols > 1 or bool(P.leaves, false) or REC ~= nil
  if nk ^ depth > 120000 then
    depth = floor(log(120000) / log(nk)); warn('Tiefe begrenzt auf ' .. depth)
  end
  if not leaves then
    -- Rechteck mit allen Loechern, Fuellregel even odd
    local g = newgroup(cols[1], nil, 'fractal fill, even odd rule, tf@user')
    g:rect(x0, y0, x1 - x0, y1 - y0)
    local function rec(ax, ay, wx, wy, k)
      if k == 0 then return end
      local sx, sy = wx / n, wy / n
      local isk = {}
      for _, c in ipairs(keep) do isk[c[1] * n + c[2]] = true end
      for i = 0, n - 1 do for j = 0, n - 1 do
        if isk[i * n + j] then rec(ax + i * sx, ay + j * sy, sx, sy, k - 1)
        else g:rect(ax + i * sx, ay + j * sy, sx, sy) end
      end end
    end
    rec(x0, y0, x1 - x0, y1 - y0, depth)
    g:flush()
  else
    local gs = groupset('fractal fill, tf@user')
    local NB = 48
    local function rec(ax, ay, wx, wy, k)
      if k == 0 then
        local t = ((ax + wx / 2 - x0) / (x1 - x0) + (ay + wy / 2 - y0) / (y1 - y0)) / 2
        local key = floor(t * NB + 0.5)
        gs.get(key, palette(cols, key / NB)):rect(ax, ay, wx, wy)
        return
      end
      local sx, sy = wx / n, wy / n
      for _, c in ipairs(keep) do rec(ax + c[1] * sx, ay + c[2] * sy, sx, sy, k - 1) end
    end
    rec(x0, y0, x1 - x0, y1 - y0, depth)
    gs.flush()
  end
  setvalue('dimension', log(nk) / log(n), 4)
  setvalue('pieces', nk ^ depth)
  setvalue('area', abs((x1 - x0) * (y1 - y0)) * (nk / (n * n)) ^ depth, 6)
end

-- Koch-Kurve (Cesàro-Variante mit Winkel)
local function kochpoints(ax, ay, bx, by, depth, theta, side)
  local pts = {ax, ay}
  local r = 1 / (2 + 2 * cos(theta))
  local h = r * sin(theta) * side
  local function rec(x1, y1, x2, y2, k)
    if k == 0 then pts[#pts + 1] = x2; pts[#pts + 1] = y2; return end
    local dx, dy = x2 - x1, y2 - y1
    local px, py = x1 + r * dx, y1 + r * dy
    local qx, qy = x1 + 0.5 * dx - h * dy, y1 + 0.5 * dy + h * dx
    local sx, sy = x2 - r * dx, y2 - r * dy
    rec(x1, y1, px, py, k - 1)
    rec(px, py, qx, qy, k - 1)
    rec(qx, qy, sx, sy, k - 1)
    rec(sx, sy, x2, y2, k - 1)
  end
  rec(ax, ay, bx, by, depth)
  return pts, r
end
local function polylength(pts, closed)
  local L = 0
  for i = 3, #pts - 1, 2 do L = L + sqrt((pts[i] - pts[i - 2]) ^ 2 + (pts[i + 1] - pts[i - 1]) ^ 2) end
  if closed then L = L + sqrt((pts[1] - pts[#pts - 1]) ^ 2 + (pts[2] - pts[#pts]) ^ 2) end
  return L
end
local function polyarea(pts)
  local A = 0
  local n = #pts
  for i = 1, n - 1, 2 do
    local j = (i + 1) % n + 1
    A = A + pts[i] * pts[j + 1] - pts[j] * pts[i + 1]
  end
  return abs(A) / 2
end

local function koch(P, snowflake)
  local depth = int(P.depth, 4)
  local theta = num(P.angle, 60) * rad
  local side = bool(P.flip, false) and -1 or 1
  local cols = colors(P)
  local levels = bool(P.levels, false)
  local closed = snowflake
  local function make(k)
    if snowflake then
      local mx, my = point(P, 1, 0, 0)
      local R = num(P.radius, 2)
      local inward = bool(P.anti, false)
      local s = inward and -1 or 1
      local V = {}
      for i = 0, 2 do
        local a = (90 - 120 * i) * rad -- im Uhrzeigersinn -> Zacken aussen
        V[i + 1] = {mx + R * cos(a), my + R * sin(a)}
      end
      local all = {}
      for i = 1, 3 do
        local A, B = V[i], V[i % 3 + 1]
        local p = kochpoints(A[1], A[2], B[1], B[2], k, theta, s)
        for j = 1, #p - 2 do all[#all + 1] = p[j] end
      end
      return all
    else
      local ax, ay = point(P, 1, 0, 0)
      local bx, by = point(P, 2, 6, 0)
      return (kochpoints(ax, ay, bx, by, k, theta, side))
    end
  end
  local pts
  if levels then
    for k = 0, depth do
      local p = make(k)
      local g = newgroup(levelcolor(cols, k, depth), nil, 'fractal line, tf@user')
      g:poly(p, closed); g:flush()
      pts = p
    end
  else
    pts = make(depth)
    local g = newgroup(cols[1], nil, 'fractal line, tf@user')
    g:poly(pts, closed); g:flush()
  end
  local r = 1 / (2 + 2 * cos(theta))
  setvalue('dimension', log(4) / log(1 / r), 4)
  setvalue('segments', (snowflake and 3 or 1) * 4 ^ depth)
  setvalue('length', polylength(pts, closed), 6)
  if snowflake then setvalue('area', polyarea(pts), 6) end
end

---------------------------------------------------------------------------
-- Lindenmayer-Systeme
---------------------------------------------------------------------------
local LS = {
  koch = {axiom = 'F', rules = {F = 'F+F--F+F'}, angle = 60, depth = 4},
  snowflake = {axiom = 'F--F--F', rules = {F = 'F+F--F+F'}, angle = 60, depth = 4},
  ['quadratic koch'] = {axiom = 'F+F+F+F', rules = {F = 'F+F-F-FF+F+F-F'}, angle = 90, depth = 3},
  minkowski = {axiom = 'F', rules = {F = 'F+F-F-FF+F+F-F'}, angle = 90, depth = 3},
  hilbert = {axiom = 'A', rules = {A = '+BF-AFA-FB+', B = '-AF+BFB+FA-'}, angle = 90, depth = 5},
  peano = {axiom = 'X', rules = {X = 'XFYFX+F+YFXFY-F-XFYFX', Y = 'YFXFY-F-XFYFX+F+YFXFY'},
           angle = 90, depth = 3},
  moore = {axiom = 'LFL+F+LFL', rules = {L = '-RF+LFL+FR-', R = '+LF-RFR-FL+'}, angle = 90, depth = 4},
  dragon = {axiom = 'FX', rules = {X = 'X+YF+', Y = '-FX-Y'}, angle = 90, depth = 10},
  ['twin dragon'] = {axiom = 'FX+FX+', rules = {X = 'X+YF+', Y = '-FX-Y'}, angle = 90, depth = 10},
  terdragon = {axiom = 'F', rules = {F = 'F+F-F'}, angle = 120, depth = 6},
  levy = {axiom = 'F', rules = {F = '+F--F+'}, angle = 45, depth = 10},
  ['sierpinski arrowhead'] = {axiom = 'A', rules = {A = 'B-A-B', B = 'A+B+A'}, angle = 60, depth = 6},
  ['sierpinski triangle'] = {axiom = 'F-G-G', rules = {F = 'F-G+F+G-F', G = 'GG'}, angle = 120, depth = 5},
  ['sierpinski curve'] = {axiom = 'F+XF+F+XF', rules = {X = 'XF-F+F-XF+F+XF-F+F-X'}, angle = 90, depth = 4},
  gosper = {axiom = 'A', rules = {A = 'A-B--B+A++AA+B-', B = '+A-AA--B-A+B+B'}, angle = 60, depth = 4},
  crystal = {axiom = 'F+F+F+F', rules = {F = 'FF+F++F+F'}, angle = 90, depth = 4},
  pentaplexity = {axiom = 'F++F++F++F++F', rules = {F = 'F++F++F|F-F++F'}, angle = 36, depth = 4},
  plant = {axiom = 'X', rules = {X = 'F+[[X]-X]-F[-FX]+X', F = 'FF'}, angle = 25, start = 65, depth = 6},
  bush = {axiom = 'F', rules = {F = 'FF+[+F-F-F]-[-F+F+F]'}, angle = 22.5, start = 90, depth = 4},
  weed = {axiom = 'X', rules = {X = 'F[+X]F[-X]+X', F = 'FF'}, angle = 20, start = 90, depth = 6},
  stick = {axiom = 'X', rules = {X = 'F[+X][-X]FX', F = 'FF'}, angle = 25.7, start = 90, depth = 6},
  cesaro = {axiom = 'F', rules = {F = 'F+F--F+F'}, angle = 85, depth = 5},
  tiles = {axiom = 'F+F+F+F', rules = {F = 'FF+F-F+F+FF'}, angle = 90, depth = 3},
  rings = {axiom = 'F+F+F+F', rules = {F = 'FF+F+F+F+F+F-F'}, angle = 90, depth = 3},
  anklets = {axiom = '-X--X', rules = {X = 'XFX--XFX'}, angle = 45, depth = 4, draw = 'F'},
  penrose = {axiom = '[7]++[7]++[7]++[7]++[7]', rules = {['6'] = '8F++9F----7F[-8F----6F]++',
    ['7'] = '+8F--9F[---6F--7F]+', ['8'] = '-6F++7F[+++8F++9F]-',
    ['9'] = '--8F++++6F[+9F++++7F]--7F', F = ''}, angle = 36, depth = 4, colorby = 'none'},
  -- Pflanzen: ' = duenner (width ratio), L = Blatt
  stem = {axiom = 'F', rules = {F = 'F[+F]F[-F]F'}, angle = 25.7, start = 90, depth = 4},
  grass = {axiom = 'F', rules = {F = 'F[+F]F[-F][F]'}, angle = 20, start = 90, depth = 5},
  ['random bush'] = {axiom = 'F', rules = {F = {{'F[+F]F[-F]F', 1}, {'F[+F]F', 1}, {'F[-F]F', 1}}},
    angle = 25.7, start = 90, depth = 5},
  twig = {axiom = 'X', rules = {X = 'F[+XL][-XL]FXL', F = 'FF'}, angle = 28, start = 90, depth = 5,
    leaf = 'L', trunk = 1.8, widthratio = 0.72},
  ['random tree'] = {axiom = 'X', rules = {X = {{'F[+XL]F[-XL]XL', 2}, {'F[-XL]F[+XL]XL', 2},
    {'F[+XL][-XL]', 1}}, F = {{'FF', 3}, {'F', 1}}}, angle = 27, start = 90, depth = 6,
    leaf = 'L', trunk = 2.4, widthratio = 0.72, random = 0.25},
}
F.lsystems = LS

-- 'F=FF, X(0.3)=F[X], X(0.7)=FX' -> Tabelle; Gewicht in Klammern: Zufallsregel
local function parserules(str)
  local rules = {}
  for part in tostring(str):gmatch('[^;,]+') do
    local k, wt, v = part:match('^%s*(%S)%s*%(([%d%.]+)%)%s*[=>]+%s*(.-)%s*$')
    if not k then k, v = part:match('^%s*(%S)%s*[=>]+%s*(.-)%s*$') end
    if k then
      v = v:gsub('%s', '')
      if wt then
        if type(rules[k]) ~= 'table' then rules[k] = {} end
        table.insert(rules[k], {v, tonumber(wt) or 1})
      else rules[k] = v end
    else warn('Regel nicht lesbar: ' .. part) end
  end
  return rules
end

local DRAW = {F = true, G = true, A = true, B = true, L = false, R = false}
local function lsystem(P)
  local preset = P.preset
  if preset == '' then preset = nil end
  local def = preset and LS[preset]
  if preset and not def then warn('unbekanntes L-System ' .. preset); def = LS.koch end
  def = def or {axiom = 'F', rules = {}, angle = 90, depth = 3}
  local axiom = P.axiom or def.axiom
  local rules = {}
  for k, v in pairs(def.rules) do rules[k] = v end
  if P.rules and P.rules ~= '' then
    rules = parserules(P.rules)
  end
  -- zufaellige Regeln: Liste {{Ersetzung, Gewicht}, ...}
  local rnd = newrand(int(P.seed, 1))
  local function rewrite(ch)
    local r = rules[ch]
    if type(r) ~= 'table' then return r or ch end
    local sum = 0
    for _, e in ipairs(r) do sum = sum + e[2] end
    local u = rnd:next() * sum
    for _, e in ipairs(r) do
      u = u - e[2]
      if u < 0 then return e[1] end
    end
    return r[#r][1]
  end
  local drawsym = {}
  for k, v in pairs(DRAW) do drawsym[k] = v end
  local drawstr = P.draw or def.draw
  if drawstr and drawstr ~= '' then
    drawsym = {}
    for ch in drawstr:gmatch('%S') do drawsym[ch] = true end
  end
  local leafsym, haveleaf = {}, false
  for ch in (P.leafsymbols or def.leaf or ''):gmatch('%S') do leafsym[ch] = true; haveleaf = true end
  local leaves = {}
  local jitter = num(P.random, def.random or 0)
  local trunk = num(P.trunk, def.trunk)
  local wratio = num(P.widthratio, def.widthratio or 0.7)
  local angle = num(P.angle, def.angle) * rad
  local depth = int(P.depth, def.depth)
  local s = axiom
  local maxlen = 600000
  for _ = 1, depth do
    local t = {}
    for ch in s:gmatch('.') do t[#t + 1] = rewrite(ch) end
    local ns = concat(t)
    if #ns > maxlen then warn('L-System zu lang, Tiefe begrenzt'); break end
    s = ns
  end
  -- Schildkroete
  local x, y = 0, 0
  local dir = num(P.start, def.start or 0) * rad
  local stack = {}
  local lines = {} -- Liste von Polylinien {pts=..., depth=...}
  local cur = nil
  local level = 0
  local nseg = 0
  local first = int(P.first, 0)
  local maxlevel = 0
  local function turn() return jitter == 0 and angle or angle * (1 + jitter * rnd:sym()) end
  for ch in s:gmatch('.') do
    if leafsym[ch] then leaves[#leaves + 1] = {x, y, dir}
    elseif drawsym[ch] or ch == 'f' then
      if first > 0 and nseg >= first then break end
      local nx_, ny_ = x + cos(dir), y + sin(dir)
      if ch == 'f' then cur = nil
      else
        if not cur then
          cur = {pts = {x, y}, depth = level}
          lines[#lines + 1] = cur
        end
        cur.pts[#cur.pts + 1] = nx_
        cur.pts[#cur.pts + 1] = ny_
        nseg = nseg + 1
      end
      x, y = nx_, ny_
    elseif ch == '+' then dir = dir + turn()
    elseif ch == '-' then dir = dir - turn()
    elseif ch == '|' then dir = dir + pi
    elseif ch == '[' then
      stack[#stack + 1] = {x, y, dir}
      level = level + 1
      if level > maxlevel then maxlevel = level end
      cur = nil
    elseif ch == ']' then
      local t = table.remove(stack)
      if t then x, y, dir = t[1], t[2], t[3] end
      level = level - 1
      cur = nil
    end
  end
  -- Lage: Startpunkt + Schrittweite oder Einpassen in ein Rechteck
  local bx0, by0, bx1, by1 = 1e300, 1e300, -1e300, -1e300
  for _, l in ipairs(lines) do
    for i = 1, #l.pts, 2 do
      bx0, bx1 = min(bx0, l.pts[i]), max(bx1, l.pts[i])
      by0, by1 = min(by0, l.pts[i + 1]), max(by1, l.pts[i + 1])
    end
  end
  if #lines == 0 then bx0, by0, bx1, by1 = 0, 0, 1, 1 end
  local sc, tx, ty
  if P.pts and P.pts[2] then
    local X0, Y0 = point(P, 1, 0, 0)
    local X1, Y1 = point(P, 2, 4, 4)
    local wx, wy = max(bx1 - bx0, 1e-9), max(by1 - by0, 1e-9)
    sc = min(abs(X1 - X0) / wx, abs(Y1 - Y0) / wy)
    tx = (X0 + X1) / 2 - sc * (bx0 + bx1) / 2
    ty = (Y0 + Y1) / 2 - sc * (by0 + by1) / 2
  else
    local X0, Y0 = point(P, 1, 0, 0)
    sc = num(P.step, 0.1)
    tx, ty = X0, Y0
  end
  local cols = colors(P)
  local colorby = P.colorby
  if not colorby or colorby == '' then colorby = def.colorby end
  if not colorby or colorby == '' then colorby = maxlevel > 0 and 'depth' or 'order' end
  local closed = bool(P.closed, false)
  local NB = 64
  local gs = groupset('fractal line, tf@user')
  local count = 0
  for _, l in ipairs(lines) do
    local q = {}
    for i = 1, #l.pts, 2 do q[i], q[i + 1] = tx + sc * l.pts[i], ty + sc * l.pts[i + 1] end
    if trunk then -- Aeste werden mit der Verzweigungstiefe duenner
      gs.get(l.depth, levelcolor(cols, l.depth, maxlevel), trunk * wratio ^ l.depth):poly(q)
    elseif #cols == 1 or colorby == 'none' then
      gs.get(1, cols[1]):poly(q, closed and #lines == 1)
    elseif colorby == 'depth' then
      gs.get(l.depth, levelcolor(cols, l.depth, maxlevel)):poly(q)
    else
      -- Farbverlauf entlang der Zeichenreihenfolge
      local nl = #q // 2 - 1
      local chunk = max(1, ceil(nseg / NB))
      local i = 1
      while i <= nl do
        local j = min(nl, i + chunk - 1 - (count + i - 1) % chunk)
        local key = floor((count + i - 1) / chunk)
        local part = {}
        for m = i, j + 1 do part[#part + 1] = q[2 * m - 1]; part[#part + 1] = q[2 * m] end
        gs.get(key, palette(cols, nseg > 1 and (count + i - 1) / (nseg - 1) or 0)):poly(part)
        i = j + 1
      end
      count = count + nl
    end
  end
  gs.flush()
  if haveleaf and bool(P.leaves, true) then
    -- Blaetter: Spindelform in Wuchsrichtung
    local c = P.leafcolor or (#cols > 1 and cols[#cols]) or {0.35, 0.6, 0.2}
    local g = newgroup(c, nil, 'fractal leaf')
    local ls = num(P.leafsize, 2) * sc
    if P.pts and P.pts[2] and not P.leafsize then ls = 0.018 * (by1 - by0) * sc end
    for _, l in ipairs(leaves) do
      local X, Y, u, v = tx + sc * l[1], ty + sc * l[2], cos(l[3]) * ls, sin(l[3]) * ls
      g:poly({X, Y, X + 0.3 * u - 0.28 * v, Y + 0.3 * v + 0.28 * u,
        X + 0.65 * u - 0.2 * v, Y + 0.65 * v + 0.2 * u, X + u, Y + v,
        X + 0.65 * u + 0.2 * v, Y + 0.65 * v - 0.2 * u,
        X + 0.3 * u + 0.28 * v, Y + 0.3 * v - 0.28 * u}, true)
    end
    g:flush()
    setvalue('leaves', #leaves)
  end
  if bool(P.showpoints, false) then
    local g = newgroup(cols[1], P.dotsize and 2 * DOT or 2, 'fractal point')
    for _, l in ipairs(lines) do
      for i = 1, #l.pts, 2 do g:dot(tx + sc * l.pts[i], ty + sc * l.pts[i + 1]) end
    end
    g:flush()
  end
  setvalue('segments', nseg)
  setvalue('symbols', #s)
  setvalue('step', sc, 6)
  if #s <= 2000 then setvalue('word', s) else setvalue('word', s:sub(1, 2000) .. '...') end
end

---------------------------------------------------------------------------
-- Raumfuellende Kurven durch die Mitten von n x n Gitterzellen
---------------------------------------------------------------------------
-- cells(k) -> Liste i1,j1,i2,j2,... (0 .. n-1), n
local SFC = {}
function SFC.hilbert(k)
  if k == 0 then return {0, 0}, 1 end
  local s, m = SFC.hilbert(k - 1)
  local t = {}
  for i = 1, #s, 2 do t[#t + 1] = s[i + 1]; t[#t + 1] = s[i] end
  for i = 1, #s, 2 do t[#t + 1] = s[i]; t[#t + 1] = s[i + 1] + m end
  for i = 1, #s, 2 do t[#t + 1] = s[i] + m; t[#t + 1] = s[i + 1] + m end
  for i = 1, #s, 2 do t[#t + 1] = 2 * m - 1 - s[i + 1]; t[#t + 1] = m - 1 - s[i] end
  return t, 2 * m
end
function SFC.moore(k)
  if k == 0 then return {0, 0}, 1 end
  local s, m = SFC.hilbert(k - 1)
  local t = {}
  for b = 0, 1 do for i = 1, #s, 2 do
    t[#t + 1] = m - 1 - s[i + 1]; t[#t + 1] = s[i] + b * m
  end end
  for b = 1, 0, -1 do for i = 1, #s, 2 do
    t[#t + 1] = m + s[i + 1]; t[#t + 1] = m - 1 - s[i] + b * m
  end end
  return t, 2 * m
end
function SFC.peano(k)
  if k == 0 then return {0, 0}, 1 end
  local s, m = SFC.peano(k - 1)
  local t = {}
  for a = 0, 2 do for q = 0, 2 do
    local b = a == 1 and 2 - q or q
    for i = 1, #s, 2 do
      local x, y = s[i], s[i + 1]
      if b == 1 then x = m - 1 - x end
      if a == 1 then y = m - 1 - y end
      t[#t + 1] = a * m + x; t[#t + 1] = b * m + y
    end
  end end
  return t, 3 * m
end
function SFC.zorder(k)
  if k == 0 then return {0, 0}, 1 end
  local s, m = SFC.zorder(k - 1)
  local t = {}
  for q = 0, 3 do for i = 1, #s, 2 do
    t[#t + 1] = s[i] + (q % 2) * m
    t[#t + 1] = s[i + 1] + (1 - q // 2) * m
  end end
  return t, 2 * m
end

local function spacefilling(P)
  local x0, y0 = point(P, 1, 0, 0)
  local x1, y1 = point(P, 2, x0 + 4, y0 + 4)
  local kind = P.type or 'hilbert'
  if kind == 'z' or kind == 'morton' then kind = 'zorder' end
  local gen = SFC[kind]
  if not gen then warn('unbekannte Kurve ' .. kind); gen = SFC.hilbert end
  local top = kind == 'peano' and 5 or 8
  local depth = max(0, int(P.depth, 3))
  if depth > top then warn('Tiefe auf ' .. top .. ' begrenzt'); depth = top end
  local cols = colors(P)
  local function centers(k)
    local s, n = gen(k)
    local hx, hy = (x1 - x0) / n, (y1 - y0) / n
    for i = 1, #s, 2 do
      s[i], s[i + 1] = x0 + (s[i] + 0.5) * hx, y0 + (s[i + 1] + 0.5) * hy
    end
    return s, n, hx, hy
  end
  local pts, n, hx, hy = centers(depth)
  local N = #pts // 2
  if REC then REC.poly(pts, false, 'fractal line'); setvalue('dimension', 2); return end
  if bool(P.cells, false) then
    local gs = groupset('fractal cell')
    local fc = P.colors and #cols > 1 and cols or {{0.85, 0.92, 0.95}, {0.0784, 0.4706, 0.6275}}
    for i = 1, N do
      local q = floor((i - 1) / max(1, N - 1) * 128 + 0.5)
      gs.get(q, palette(fc, q / 128)):rect(pts[2 * i - 1] - hx / 2, pts[2 * i] - hy / 2, hx, hy)
    end
    gs.flush()
  end
  if bool(P.grid, false) then
    local g = newgroup(cols[1], nil, 'fractal grid')
    for i = 0, n do
      g:poly({x0 + i * hx, y0, x0 + i * hx, y1})
      g:poly({x0, y0 + i * hy, x1, y0 + i * hy})
    end
    g:flush()
  end
  if bool(P.previous, false) and depth > 0 then
    local g = newgroup(cols[1], nil, 'fractal previous')
    g:poly((centers(depth - 1)), kind == 'moore'); g:flush()
  end
  local closed = bool(P.closed, kind == 'moore')
  if bool(P.curve, true) then
    if bool(P.cells, false) then cols = {P.linecolor or {0, 0, 0}} end
    if closed and #cols > 1 then pts[#pts + 1] = pts[1]; pts[#pts + 1] = pts[2] end
    gradpath(pts, cols, 'fractal line, tf@user', closed and #cols == 1)
  end
  if bool(P.showpoints, false) then
    local g = newgroup(cols[1], P.dotsize and 2 * DOT or 2, 'fractal point')
    for i = 1, N do g:dot(pts[2 * i - 1], pts[2 * i]) end
    g:flush()
  end
  if bool(P.numbers, false) then
    if N > 4096 then warn('numbers: zu viele Zellen') else
      for i = 1, N do
        w(fmt('\\node[fractal number] at (%s,%s) {%d};', c4(pts[2 * i - 1]), c4(pts[2 * i]), i))
      end
    end
  end
  setvalue('dimension', 2)
  setvalue('cells', N)
  setvalue('side', n)
  setvalue('length', polylength(pts, closed), 6)
end

---------------------------------------------------------------------------
-- Baeume
---------------------------------------------------------------------------
local function pythagoras(P)
  local ax, ay = point(P, 1, 0, 0)
  local bx, by = point(P, 2, 1, 0)
  local depth = int(P.depth, 8)
  local alpha = num(P.angle, 45) * rad
  local cols = colors(P)
  local tri = bool(P.triangles, false)
  local gs = groupset('fractal fill, tf@user')
  local gt = groupset('fractal triangle')
  local area = 0
  local function rec(x1, y1, x2, y2, k)
    local vx, vy = x2 - x1, y2 - y1
    local nx_, ny_ = -vy, vx
    local x3, y3 = x2 + nx_, y2 + ny_
    local x4, y4 = x1 + nx_, y1 + ny_
    local c = levelcolor(cols, depth - k, depth)
    gs.get(depth - k, c):poly({x1, y1, x2, y2, x3, y3, x4, y4}, true)
    area = area + vx * vx + vy * vy
    if k == 0 then return end
    -- Spitze des rechtwinkligen Dreiecks ueber x4-x3
    local ca, sa = cos(alpha), sin(alpha)
    local px = x4 + ca * (ca * vx - sa * vy)
    local py = y4 + ca * (sa * vx + ca * vy)
    if tri then gt.get(depth - k, c):poly({x4, y4, x3, y3, px, py}, true) end
    rec(x4, y4, px, py, k - 1)
    rec(px, py, x3, y3, k - 1)
  end
  rec(ax, ay, bx, by, depth)
  gs.flush(); gt.flush()
  setvalue('squares', 2 ^ (depth + 1) - 1)
  setvalue('area', area, 6)
end

local TREES = {
  binary = {angles = '-30,30', ratio = 0.7},
  ternary = {angles = '-40,0,40', ratio = 0.6},
  htree = {angles = '-90,90', ratio = sqrt(0.5)},
  arrow = {angles = '135,-135', ratio = 0.6},
  sympodial = {angles = '-20,45', ratios = '0.8,0.6'},
}
local function tree(P)
  local x, y = point(P, 1, 0, 0)
  local def = TREES[P.preset or 'binary'] or TREES.binary
  local angles = numlist(P.angles or def.angles)
  local ratios = numlist(P.ratios or def.ratios or tostring(num(P.ratio, def.ratio)))
  if P.ratio and not P.ratios then ratios = {num(P.ratio, 0.7)} end
  local depth = int(P.depth, 8)
  local L = num(P.length, 2)
  local dir0 = num(P.direction, 90)
  local w0 = num(P.trunk, 4)
  local wr = num(P.widthratio, 0.7)
  local jitter = num(P.random, 0)
  local rnd = newrand(int(P.seed, 1))
  local cols = colors(P)
  local leaves = bool(P.leaves, false)
  local gs = groupset('fractal branch, tf@user')
  local gl = groupset('fractal leaf')
  local nb = 0
  local function rec(x1, y1, dir, len, k)
    local d = dir * rad
    local x2, y2 = x1 + len * cos(d), y1 + len * sin(d)
    local lvl = depth - k
    gs.get(lvl, levelcolor(cols, lvl, depth), w0 * wr ^ lvl):poly({x1, y1, x2, y2})
    nb = nb + 1
    if k == 0 then
      if leaves then gl.get(1, cols[#cols]):circle(x2, y2, len * 0.35) end
      return
    end
    for i, a in ipairs(angles) do
      local r = ratios[(i - 1) % #ratios + 1]
      local aa = a * (1 + jitter * rnd:sym())
      local rr = r * (1 + 0.5 * jitter * rnd:sym())
      rec(x2, y2, dir + aa, len * rr, k - 1)
    end
  end
  rec(x, y, dir0, L, depth)
  gs.flush(); gl.flush()
  setvalue('branches', nb)
end

---------------------------------------------------------------------------
-- Apollonisches Netz (Descartes)
---------------------------------------------------------------------------
local function apollonius(P)
  local ox, oy = point(P, 1, 0, 0)
  local R = num(P.radius, 2)
  local depth = int(P.depth, 5)
  local minr = num(P.minradius, R * 0.004)
  local cols = colors(P)
  local k1, k2 = pair(P.curvatures, 1 + 2 / s3, 1 + 2 / s3)
  -- Einheitskreis: Kruemmung -1
  local r1, r2 = 1 / k1, 1 / k2
  if r1 + r2 > 1 + 1e-9 then warn('Kruemmungen zu klein: r1+r2 <= 1 noetig'); r1, r2 = 0.5, 0.5; k1, k2 = 2, 2 end
  local d1, d2 = 1 - r1, 1 - r2
  local cth = (d1 * d1 + d2 * d2 - (r1 + r2) ^ 2) / (2 * d1 * d2)
  cth = max(-1, min(1, cth))
  local th = math.acos(cth)
  local C0 = {k = -1, x = 0, y = 0}
  local C1 = {k = k1, x = -d1, y = 0}
  local C2 = {k = k2, x = -d1 + 0, y = 0}
  C2.x, C2.y = -d2 * cos(th), d2 * sin(th)
  -- Descartes: k4 = k1+k2+k3 +- 2 sqrt(k1k2+k2k3+k3k1)
  -- z4 k4 = z1k1+z2k2+z3k3 +- 2 sqrt(k1k2 z1z2 + k2k3 z2z3 + k1k3 z1z3)
  local function csqrt(a, b)
    local m = sqrt(a * a + b * b)
    local re = sqrt(max(0, (m + a) / 2))
    local im = sqrt(max(0, (m - a) / 2))
    if b < 0 then im = -im end
    return re, im
  end
  local function tangent(c, A, B)
    local dd = sqrt((c.x - A.x) ^ 2 + (c.y - A.y) ^ 2)
    local ra, rc = 1 / A.k, 1 / c.k
    local want = A.k < 0 and abs(-ra - rc) or (ra + rc)
    return abs(dd - want) < 1e-6 * max(1, want)
  end
  local function fourth(A, B, C)
    local s = A.k * B.k + B.k * C.k + C.k * A.k
    local k = A.k + B.k + C.k + 2 * sqrt(max(0, s))
    local sr = A.x * A.k + B.x * B.k + C.x * C.k
    local si = A.y * A.k + B.y * B.k + C.y * C.k
    local pr = A.k * B.k * (A.x * B.x - A.y * B.y) + B.k * C.k * (B.x * C.x - B.y * C.y)
             + C.k * A.k * (C.x * A.x - C.y * A.y)
    local pi_ = A.k * B.k * (A.x * B.y + A.y * B.x) + B.k * C.k * (B.x * C.y + B.y * C.x)
             + C.k * A.k * (C.x * A.y + C.y * A.x)
    local qr, qi = csqrt(pr, pi_)
    local cands = {}
    for _, sg in ipairs({1, -1}) do
      local c = {k = k, x = (sr + sg * 2 * qr) / k, y = (si + sg * 2 * qi) / k}
      if tangent(c, A) and tangent(c, B) and tangent(c, C) then cands[#cands + 1] = c end
    end
    return cands
  end
  local circles = {{C0, 0}, {C1, 0}, {C2, 0}}
  local first = fourth(C0, C1, C2)
  -- beide Loesungen (oberhalb und unterhalb) bestimmen
  local C3 = first[1]
  if not C3 then warn('Apollonius: Startkonfiguration nicht gefunden'); return end
  circles[#circles + 1] = {C3, 0}
  -- zweiter Kreis zu (C0,C1,C2): Spiegelung von C3 ueber die Tangentenrichtung
  local function other(A, B, C, D) -- D' = 2(A+B+C) - D (Kruemmung und k*z)
    local k = 2 * (A.k + B.k + C.k) - D.k
    local x = (2 * (A.k * A.x + B.k * B.x + C.k * C.x) - D.k * D.x) / k
    local y = (2 * (A.k * A.y + B.k * B.y + C.k * C.y) - D.k * D.y) / k
    return {k = k, x = x, y = y}
  end
  local C4 = other(C0, C1, C2, C3)
  circles[#circles + 1] = {C4, 0}
  local queue = {}
  local function push(A, B, C, D, lvl) queue[#queue + 1] = {A, B, C, D, lvl} end
  -- Dreiergruppen jeweils mit dem "alten" Kreis
  push(C0, C1, C3, C2, 1); push(C0, C2, C3, C1, 1); push(C1, C2, C3, C0, 1)
  push(C0, C1, C4, C2, 1); push(C0, C2, C4, C1, 1); push(C1, C2, C4, C0, 1)
  local qi = 1
  local limit = 200000
  while qi <= #queue and #circles < limit do
    local t = queue[qi]; qi = qi + 1
    local A, B, C, D, lvl = t[1], t[2], t[3], t[4], t[5]
    if lvl <= depth then
      local N = other(A, B, C, D)
      if N.k > 0 and 1 / N.k * R >= minr then
        circles[#circles + 1] = {N, lvl}
        push(A, B, N, C, lvl + 1); push(A, C, N, B, lvl + 1); push(B, C, N, A, lvl + 1)
      end
    end
  end
  local gs = groupset('fractal circle, tf@user')
  for _, e in ipairs(circles) do
    local c, lvl = e[1], e[2]
    gs.get(lvl, levelcolor(cols, lvl, depth)):circle(ox + R * c.x, oy + R * c.y, R / abs(c.k))
  end
  gs.flush()
  setvalue('circles', #circles)
  setvalue('dimension', 1.3057, 4)
end

---------------------------------------------------------------------------
-- Phyllotaxis
---------------------------------------------------------------------------
local function phyllotaxis(P)
  local ox, oy = point(P, 1, 0, 0)
  local N = int(P.points, 500)
  local ang = num(P.angle, 180 * (3 - sqrt(5))) * rad
  local c = num(P.spacing, 0.1)
  local dr = num(P.dotradius, c * 0.45)
  local grow = bool(P.grow, false)
  local cols = colors(P)
  local gs = groupset('fractal seed, tf@user')
  local NB = 64
  for n = 1, N do
    local r = c * sqrt(n)
    local a = n * ang
    local key, col = 1, cols[1]
    if #cols > 1 then key = floor((n - 1) / max(1, N - 1) * NB + 0.5); col = palette(cols, key / NB) end
    local rr = dr
    if grow then rr = dr * (0.4 + 0.6 * sqrt(n / N)) end
    gs.get(key, col):circle(ox + r * cos(a), oy + r * sin(a), rr)
  end
  gs.flush()
  setvalue('radius', c * sqrt(N), 4)
end

---------------------------------------------------------------------------
-- Zufallsfraktale: Profil (Mittelpunktverschiebung) und Landschaft
---------------------------------------------------------------------------
local function profile(P)
  local ax, ay = point(P, 1, 0, 0)
  local bx, by = point(P, 2, 8, 0)
  local depth = int(P.depth, 8)
  local H = num(P.roughness, 0.5)
  local amp = num(P.amplitude, 0.25)
  local rnd = newrand(int(P.seed, 1))
  local n = 2 ^ depth
  local h = {}
  h[0], h[n] = 0, 0
  local step = n
  local scale = amp
  while step > 1 do
    local half = step // 2
    for i = half, n - half, step do
      h[i] = (h[i - half] + h[i + half]) / 2 + scale * rnd:gauss()
    end
    scale = scale * 2 ^ (-H)
    step = half
  end
  local L = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
  local ux, uy = (bx - ax) / L, (by - ay) / L
  local pts = {}
  for i = 0, n do
    local t = i / n
    local hh = h[i] * L
    pts[#pts + 1] = ax + t * (bx - ax) - hh * uy
    pts[#pts + 1] = ay + t * (by - ay) + hh * ux
  end
  local base = P.base
  local cols = colors(P)
  local closed = false
  if base and base ~= '' then
    local yb = num(base, 0)
    pts[#pts + 1] = bx; pts[#pts + 1] = yb
    pts[#pts + 1] = ax; pts[#pts + 1] = yb
    closed = true
  end
  local g = newgroup(cols[1], nil, (closed and 'fractal fill' or 'fractal line') .. ', tf@user')
  g:poly(pts, closed); g:flush()
  setvalue('dimension', 2 - H, 4)
end

local TERRAIN = {{0.13, 0.36, 0.60}, {0.42, 0.66, 0.85}, {0.93, 0.89, 0.66}, {0.42, 0.68, 0.30},
                 {0.22, 0.48, 0.20}, {0.55, 0.45, 0.33}, {0.62, 0.58, 0.55}, {1, 1, 1}}
local function landscape(P)
  local ox, oy = point(P, 1, 0, 0)
  local depth = min(8, int(P.depth, 6))
  local H = num(P.roughness, 0.8)
  local size = num(P.size, 4)
  local height = num(P.height, 1)
  local sea = num(P.sealevel, 0)
  local az, el
  if type(P.view) == 'table' then az, el = pair(P.view, 30, 35)
  else az, el = require('hhgym-base-view').angles(P.view, 30, 35) end  -- view={az}{el}
  local rnd = newrand(int(P.seed, 1))
  local cols = P.colors and #P.colors > 0 and P.colors or nil
  local mesh = bool(P.mesh, false)
  local n = 2 ^ depth
  local z = {}
  for i = 0, n do z[i] = {} end
  z[0][0], z[0][n], z[n][0], z[n][n] = rnd:sym() * 0.3, rnd:sym() * 0.3, rnd:sym() * 0.3, rnd:sym() * 0.3
  local step, sc = n, 1
  while step > 1 do
    local half = step // 2
    for i = half, n - half, step do for j = half, n - half, step do
      z[i][j] = (z[i - half][j - half] + z[i - half][j + half] + z[i + half][j - half]
        + z[i + half][j + half]) / 4 + sc * rnd:sym()
    end end
    for i = 0, n, half do
      for j = (i + half) % step, n, step do
        local s, c = 0, 0
        if i - half >= 0 then s = s + z[i - half][j]; c = c + 1 end
        if i + half <= n then s = s + z[i + half][j]; c = c + 1 end
        if j - half >= 0 then s = s + z[i][j - half]; c = c + 1 end
        if j + half <= n then s = s + z[i][j + half]; c = c + 1 end
        z[i][j] = s / c + sc * rnd:sym()
      end
    end
    sc = sc * 2 ^ (-H)
    step = half
  end
  -- normieren auf [-1,1]
  local zmin, zmax = 1e300, -1e300
  for i = 0, n do for j = 0, n do zmin = min(zmin, z[i][j]); zmax = max(zmax, z[i][j]) end end
  local zr = max(1e-9, zmax - zmin)
  for i = 0, n do for j = 0, n do z[i][j] = 2 * (z[i][j] - zmin) / zr - 1 end end
  -- Projektion
  local ca, sa = cos(az * rad), sin(az * rad)
  local ce, se = cos(el * rad), sin(el * rad)
  local function proj(i, j)
    local X = (i / n - 0.5) * size
    local Y = (j / n - 0.5) * size
    local Z = max(z[i][j], sea) * height * size / 4
    local u = X * ca - Y * sa
    local v = X * sa + Y * ca
    return ox + u, oy + Z * ce + v * se, -v * ce + Z * se -- Tiefe: groesser = vorne
  end
  local P2 = {}
  for i = 0, n do
    P2[i] = {}
    for j = 0, n do
      local a, b, d = proj(i, j)
      P2[i][j] = {a, b, d}
    end
  end
  local quads = {}
  for i = 0, n - 1 do for j = 0, n - 1 do
    local zm = (z[i][j] + z[i + 1][j] + z[i][j + 1] + z[i + 1][j + 1]) / 4
    local dm = (P2[i][j][3] + P2[i + 1][j][3] + P2[i][j + 1][3] + P2[i + 1][j + 1][3]) / 4
    quads[#quads + 1] = {i, j, zm, dm}
  end end
  table.sort(quads, function(a, b) return a[4] < b[4] end)
  -- Licht: einfache Schattierung ueber die Neigung
  local lx, ly = -0.5, 0.6
  local lx0, ly0, lx1, ly1 = 1e300, 1e300, -1e300, -1e300
  w('\\tfLandBegin')
  for _, q in ipairs(quads) do
    local i, j, zm = q[1], q[2], q[3]
    local col
    if zm <= sea then
      col = cols and cols[1] or TERRAIN[1]
      local t = (zm + 1) / max(1e-9, sea + 1)
      col = palette({TERRAIN[1], TERRAIN[2]}, t)
      if cols then col = cols[1] end
    else
      local t = (zm - sea) / max(1e-9, 1 - sea)
      col = palette(cols or {TERRAIN[3], TERRAIN[4], TERRAIN[5], TERRAIN[6], TERRAIN[7], TERRAIN[8]}, t)
      local gx = (max(z[i + 1][j], sea) - max(z[i][j], sea)) * n / 4
      local gy = (max(z[i][j + 1], sea) - max(z[i][j], sea)) * n / 4
      local sh = 1 + 0.5 * (lx * gx + ly * gy) * height
      sh = max(0.55, min(1.25, sh))
      col = {min(1, col[1] * sh), min(1, col[2] * sh), min(1, col[3] * sh)}
    end
    local a, b, c, d = P2[i][j], P2[i + 1][j], P2[i + 1][j + 1], P2[i][j + 1]
    local q = {}
    for _, p in ipairs({a, b, c, d}) do
      local X, Y = tp(p[1], p[2])
      q[#q + 1] = c3(X); q[#q + 1] = c3(Y)
      lx0, ly0, lx1, ly1 = min(lx0, X), min(ly0, Y), max(lx1, X), max(ly1, Y)
    end
    w(fmt('\\tfQ{%s}%s ', rgbstr(col), concat(q, ' ')))
  end
  w(fmt('\\tfB %s %s %s %s ', c3(lx0), c3(ly0), c3(lx1), c3(ly1)))
  w('\\tfLandEnd')
  setvalue('quads', #quads)
  if mesh then setvalue('mesh', 1) end
end

---------------------------------------------------------------------------
-- Fibonacci-Wort-Fraktale
---------------------------------------------------------------------------
local function fibword(P)
  local n = int(P.n, 10)
  local variant = P.variant or 'classic'
  local s
  local maxlen = 400000
  if variant == 'classic' or variant == 'dense' then
    local f1, f2 = '1', '0'
    for _ = 1, n - 2 do
      local fi = f2 .. f1
      f1, f2 = f2, fi
      if #f2 > maxlen then break end
    end
    s = f2
    if variant == 'dense' then
      local t = {}
      for i = 1, #s - 1, 2 do
        local p = s:sub(i, i + 1)
        t[#t + 1] = p == '00' and '0' or (p == '01' and '1' or '2')
      end
      s = concat(t)
      if P.morphism and P.morphism ~= '' then
        local m = {}
        local k = 0
        for part in (P.morphism .. ','):gmatch('([^,]*),') do m[tostring(k)] = part:gsub('%s', ''); k = k + 1 end
        local u = {}
        for ch in s:gmatch('.') do u[#u + 1] = m[ch] or ch end
        s = concat(u)
      end
    end
  elseif variant == 'i' then
    local i = max(1, int(P.i, 2))
    local f0, f1 = '0', string.rep('0', i - 1) .. '1'
    for _ = 1, n do
      local fi = f1 .. f0
      f0, f1 = f1, fi
      if #f1 > maxlen then break end
    end
    s = f1
  elseif variant == 'k' then
    local k = max(1, int(P.k, 2))
    local f0 = '0'
    local fi = string.rep('0', k - 1) .. '1'
    local f1 = fi
    for _ = 1, n - 1 do
      local t = f1
      for _ = 1, k - 1 do t = t .. fi end
      t = t .. f0
      f0, fi, f1 = fi, t, t
      if #f1 > maxlen then break end
    end
    s = f1
  elseif variant == 'biperiodic' then
    local a, b = max(1, int(P.a, 2)), max(1, int(P.b, 3))
    local f1 = '0'
    local f2 = string.rep('0', a - 1) .. '1'
    for i = 3, n do
      local t = string.rep(f2, (i % 2 == 0) and a or b) .. f1
      f1, f2 = f2, t
      if #f2 > maxlen then break end
    end
    s = f2
  else
    warn('unbekannte Variante ' .. variant)
    s = '0'
  end
  if P.textonly then
    setvalue('length', #s)
    local t = #s <= 20000 and s or s:sub(1, 20000)
    setvalue('word', t)
    local parts = {}
    for i = 1, #t, 60 do parts[#parts + 1] = (t:sub(i, i + 59):gsub('(.)', '%1\\allowbreak ')) end
    setvalue('text', concat(parts, '\n'))
    return
  end
  local ox, oy = point(P, 1, 0, 0)
  local step = num(P.step, 0.1)
  local ang = num(P.angle, 90) * rad
  local dir = num(P.start, 90) * rad
  local x, y = ox, oy
  local pts = {x, y}
  if variant == 'dense' then
    for ch in s:gmatch('.') do
      if ch == '1' then dir = dir - ang elseif ch == '2' then dir = dir + ang end
      x, y = x + step * cos(dir), y + step * sin(dir)
      pts[#pts + 1] = x; pts[#pts + 1] = y
    end
  else
    local k = 0
    for ch in s:gmatch('.') do
      k = k + 1
      x, y = x + step * cos(dir), y + step * sin(dir)
      pts[#pts + 1] = x; pts[#pts + 1] = y
      if ch == '0' then
        if k % 2 == 0 then dir = dir + ang else dir = dir - ang end
      end
    end
  end
  gradpath(pts, colors(P), 'fractal line, tf@user')
  setvalue('length', #s)
  setvalue('word', #s <= 2000 and s or s:sub(1, 2000) .. '...')
end

local function fibsnowflake(P)
  local n = max(0, int(P.n, 2))
  local ox, oy = point(P, 1, 0, 0)
  local step = num(P.step, 0.1)
  local function inv(str) return (str:gsub('[LR]', {L = 'R', R = 'L'})) end
  local q0, q1 = '', 'R'
  for m = 2, 3 * n + 1 do
    local qi
    if m % 3 == 2 then qi = q1 .. q0 else qi = q1 .. inv(q0) end
    q0, q1 = q1, qi
  end
  local Q = q1 .. q1 .. q1 .. q1
  local x, y, dir = ox, oy, 90 * rad
  local pts = {x, y}
  x, y = x + step * cos(dir), y + step * sin(dir)
  pts[#pts + 1] = x; pts[#pts + 1] = y
  for ch in Q:gmatch('.') do
    dir = dir + (ch == 'L' and 90 or -90) * rad
    x, y = x + step * cos(dir), y + step * sin(dir)
    pts[#pts + 1] = x; pts[#pts + 1] = y
  end
  local cols = colors(P)
  local g = newgroup(cols[1], nil, 'fractal line, tf@user')
  g:poly(pts, true); g:flush()
  setvalue('length', #Q + 1)
  setvalue('area', polyarea(pts), 6)
end

---------------------------------------------------------------------------
-- Einstieg
---------------------------------------------------------------------------
local CMDS = {
  escape = escape, orbit = orbit, bifurcation = bifurcation, cobweb = cobweb,
  ifs = ifs, henon = henon, cantor = cantor, sierpinski = sierpinski, carpet = carpet,
  koch = function(P) koch(P, false) end, snowflake = function(P) koch(P, true) end,
  lsystem = lsystem, pythagoras = pythagoras, tree = tree, apollonius = apollonius,
  phyllotaxis = phyllotaxis, profile = profile, landscape = landscape,
  fibword = fibword, fibsnowflake = fibsnowflake,
  lyapunov = lyapunov, buddhabrot = buddhabrot, spacefilling = spacefilling,
}
F.commands = CMDS

-- Bibliotheken: Modul hhgym-fractal-<lib>.lua liefert function(H) -> {cmd = f}
-- mit den Hilfsfunktionen H; der Befehl heisst dann '<lib>:<cmd>'.
local H = {
  F = F, commands = CMDS, warn = warn, num = num, int = int, bool = bool, pair = pair,
  numlist = numlist, point = point, newrand = newrand, w = w, setvalue = setvalue,
  rgbstr = rgbstr, tp = tp, tv = tv, c3 = c3, c4 = c4, newgroup = newgroup, groupset = groupset,
  gradpath = gradpath, colors = colors, palette = palette, levelcolor = levelcolor,
  togray = togray, writepng = writepng, to255 = to255, image = image,
  escapesetup = escapesetup, escapedomain = escapedomain, escaperender = escaperender,
  polylength = polylength, polyarea = polyarea, parserules = parserules, mathenv = mathenv,
  record = function(r) REC = r end,
}
local function findcommand(name)
  local lib, cmd = name:match('^(.-):(.*)$')
  if not lib then return CMDS[name] end
  local m = require('hhgym-fractal-' .. lib)(H)
  return m[cmd]
end

-- weitere Namen fuer pos und dist: M und J (mandelbrotjulia), D, x und y (boxcountingplot), Zahlen an Achsen
local short = setmetatable({}, { __index = function(_, t)
  return t:match('^\\tfPairLabel{(%a)}') or t:match('^\\tf@num{(.-)}$') or t:find('^%$D\\approx') and 'D'
    or t:find('varepsilon)%$$') and (t:find('N(', 1, true) and 'y' or 'x') or nil
end })

function F.run(P)
  out, values, warnings = {}, {}, {}
  bigwarned = false
  REC = nil
  BWOUT = P.bw ~= nil
  P.pngbase = P.outfile and P.outfile:gsub('%.tex$', '') or 'fractal'
  setupcm(P)
  DOT = num((tostring(P.dotsize or '0.5'):gsub('pt', '')), 0.5) / 2
  local f = findcommand(P.cmd)
  if not f then warn('unbekannter Befehl ' .. tostring(P.cmd))
  else
    local ok, err = pcall(f, P)
    if not ok then warn('Fehler: ' .. tostring(err)) end
  end
  local places = Pl.both(P.pos, P.dist, nil, nil, warn)
  local code = Pl.nodes(concat(out, '\n'), places, short)
  for _, k in ipairs(places and places:unused() or {}) do warn('pos/dist: keine Beschriftung ' .. k) end
  local fh = assert(io.open(P.outfile, 'w'))
  fh:write('\\hhgymcachedhash{', P.hash or '', '}\n')
  for _, v in ipairs(values) do fh:write(v, '\n') end
  for _, s in ipairs(warnings) do fh:write('\\tf@warn{', (s:gsub('[\\{}%%#]', '')), '}\n') end
  fh:write(code, '\n')
  fh:close()
end

return F
