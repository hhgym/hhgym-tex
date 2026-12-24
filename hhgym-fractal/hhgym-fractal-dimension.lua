-- hhgym-fractal-dimension.lua -- Bibliothek dimension: Box-Counting
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Die Figur zeichnet ein beliebiger Befehl des Pakets (of=<Befehl>) in den
-- Aufzeichnungsmodus (H.record): statt Pfade auszugeben, werden Strecken,
-- Flaechen und Punkte gesammelt und fuer jede Gitterweite die getroffenen
-- Kaestchen gezaehlt.
return function(H)
local M = {}
local floor, max, min, abs, sqrt, log = math.floor, math.max, math.min, math.abs, math.sqrt, math.log
local fmt, concat = string.format, table.concat
local num, int, bool, pair, point = H.num, H.int, H.bool, H.pair, H.point
local w, c4, warn, setvalue = H.w, H.c4, H.warn, H.setvalue

local OF = { -- Befehl -> Lua-Befehl, feste Parameter
  mandelbrot = {'escape', {julia = 'false'}}, juliaset = {'escape', {julia = 'true'}},
  escapefractal = {'escape', {}}, burningship = {'escape', {type = 'burning ship'}},
  kochcurve = {'koch', {}}, kochsnowflake = {'snowflake', {}}, cantorset = {'cantor', {}},
  sierpinskitriangle = {'sierpinski', {}}, sierpinskicarpet = {'carpet', {}},
  lsystem = {'lsystem', {}}, ifsfractal = {'ifs', {mode = 'dots', points = '40000'}},
  henonmap = {'henon', {}}, fractaltree = {'tree', {}}, pythagorastree = {'pythagoras', {}},
  apolloniangasket = {'apollonius', {}}, fractalprofile = {'profile', {}},
  fibonacciword = {'fibword', {}}, fibonaccisnowflake = {'fibsnowflake', {}},
  hilbertcurve = {'spacefilling', {type = 'hilbert'}}, peanocurve = {'spacefilling', {type = 'peano', depth = '2'}},
  kleinianlimitset = {'kleinian:limitset', {}},
}

local function sourceparams(P)
  local name = P.of or 'kochcurve'
  local Q = {}
  for k, v in pairs(P) do Q[k] = v end
  local e = OF[name]
  if not e then return name, nil, Q end
  for k, v in pairs(e[2]) do if Q[k] == nil then Q[k] = v end end
  if e[1] == 'koch' or e[1] == 'snowflake' then Q.depth = Q.depth or '6' end
  if e[1] == 'escape' then Q.antialias = '1'; Q.pixels = Q.pixels or '500' end
  Q.colors = nil
  if name == 'sierpinskitriangle' then Q.depth = Q.depth or '7' end
  return name, e[1], Q
end

local function command(cmd)
  local lib, c = cmd:match('^(.-):(.*)$')
  if lib then return require('hhgym-fractal-' .. lib)(H)[c] end
  return H.commands[cmd]
end

-- Figur aufzeichnen: segs {x1,y1,x2,y2,...}, polys (gefuellt), dots {x,y,...}
local function record(P)
  local G = {segs = {}, polys = {}, dots = {}}
  local name, cmd, Q = sourceparams(P)
  local function addpoly(pts, closed, style)
    local n = #pts
    if closed and style and style:find('fill') then G.polys[#G.polys + 1] = pts; return end
    local s = G.segs
    for i = 3, n - 1, 2 do
      local k = #s
      s[k+1], s[k+2], s[k+3], s[k+4] = pts[i-2], pts[i-1], pts[i], pts[i+1]
    end
    if closed then
      local k = #s
      s[k+1], s[k+2], s[k+3], s[k+4] = pts[n-1], pts[n], pts[1], pts[2]
    end
  end
  if name == 'polyline' or name == 'points' or P.file then
    local rows = {}
    if P.file and P.file ~= '' then
      local fn = kpse and kpse.find_file(P.file, 'tex') or P.file
      local f = io.open(fn or P.file, 'r')
      if not f then warn('Datei nicht gefunden: ' .. P.file)
      else
        for l in f:lines() do rows[#rows + 1] = l end
        f:close()
      end
    else
      for part in tostring(P.data or '0,0;1,1'):gmatch('[^;]+') do rows[#rows + 1] = part end
    end
    local cur = {}
    local lists = {cur}
    for _, l in ipairs(rows) do
      local a, b = l:match('^%s*([%+%-%d%.eE]+)[%s,]+([%+%-%d%.eE]+)')
      if a and tonumber(a) and tonumber(b) then
        cur[#cur + 1] = tonumber(a); cur[#cur + 1] = tonumber(b)
      elseif l:match('^%s*$') and #cur > 0 then cur = {}; lists[#lists + 1] = cur end
    end
    for _, t in ipairs(lists) do
      if name == 'points' then for _, v in ipairs(t) do G.dots[#G.dots + 1] = v end
      elseif #t > 2 then addpoly(t, bool(P.closed, false)) end
    end
    G.own = lists
  else
    local f = cmd and command(cmd)
    if not f then warn('of: Befehl ' .. name .. ' wird nicht unterstuetzt'); return G end
    H.record({
      poly = addpoly,
      dot = function(x, y) G.dots[#G.dots + 1] = x; G.dots[#G.dots + 1] = y end,
      -- Pixelbild: Rand der Menge = Bildpunkte innen mit einem Nachbarn aussen
      mask = function(m, nx, ny, x0, y0, x1, y1)
        for j = 1, ny - 2 do for i = 1, nx - 2 do
          if m[j*nx + i] and not (m[j*nx + i - 1] and m[j*nx + i + 1] and m[(j-1)*nx + i] and m[(j+1)*nx + i]) then
            G.dots[#G.dots + 1] = x0 + (i + 0.5) / nx * (x1 - x0)
            G.dots[#G.dots + 1] = y1 - (j + 0.5) / ny * (y1 - y0)
          end
        end end
      end,
    })
    local ok, err = pcall(f, Q)
    H.record(nil)
    if not ok then warn('of=' .. name .. ': ' .. tostring(err)) end
  end
  G.run = cmd and function()
    local R = Q
    R.colors = P.colors
    command(cmd)(R)
  end
  -- umschliessendes Rechteck
  local x0, y0, x1, y1 = 1e300, 1e300, -1e300, -1e300
  local function ext(t)
    for i = 1, #t, 2 do
      x0, x1 = min(x0, t[i]), max(x1, t[i]); y0, y1 = min(y0, t[i+1]), max(y1, t[i+1])
    end
  end
  ext(G.segs); ext(G.dots)
  for _, p in ipairs(G.polys) do ext(p) end
  if x1 < x0 then x0, y0, x1, y1 = 0, 0, 1, 1; G.empty = true end
  local side = max(x1 - x0, y1 - y0, 1e-9) * (1 + 1e-9)
  G.x0, G.y0, G.side = x0, y0, side
  G.nyfrac = (y1 - y0) / side
  G.nxfrac = (x1 - x0) / side
  return G
end

-- getroffene Kaestchen bei n Kaestchen auf der laengeren Seite
local function occupied(G, n)
  local hit, count = {}, 0
  local x0, y0, e = G.x0, G.y0, G.side / n
  local function mark(i, j)
    if i < 0 then i = 0 elseif i >= n then i = n - 1 end
    if j < 0 then j = 0 elseif j >= n then j = n - 1 end
    local k = j * n + i
    if not hit[k] then hit[k] = true; count = count + 1 end
  end
  local tiny = 1e-7
  local function segment(ax, ay, bx, by)
    ax, ay, bx, by = (ax - x0) / e, (ay - y0) / e, (bx - x0) / e, (by - y0) / e
    -- Teilungsstellen an den Gitterlinien; Mitte jedes Stuecks bestimmt die Zelle
    local dx, dy = bx - ax, by - ay
    local i0, i1, j0, j1 = floor(ax), floor(bx), floor(ay), floor(by)
    if i0 == i1 and j0 == j1 then
      mark(floor((ax + bx) / 2 + tiny), floor((ay + by) / 2 + tiny)); return
    end
    local t = {0, 1}
    if abs(dx) > 1e-12 then
      for g = floor(min(ax, bx)) + 1, floor(max(ax, bx)) do t[#t+1] = (g - ax) / dx end
    end
    if abs(dy) > 1e-12 then
      for g = floor(min(ay, by)) + 1, floor(max(ay, by)) do t[#t+1] = (g - ay) / dy end
    end
    table.sort(t)
    for k = 2, #t do
      if (t[k] - t[k-1]) * (abs(dx) + abs(dy)) > 1e-6 then
        local m = (t[k] + t[k-1]) / 2
        mark(floor(ax + m*dx + tiny), floor(ay + m*dy + tiny))
      end
    end
  end
  local s = G.segs
  for i = 1, #s, 4 do segment(s[i], s[i+1], s[i+2], s[i+3]) end
  s = G.dots
  for i = 1, #s, 2 do mark(floor((s[i] - x0) / e), floor((s[i+1] - y0) / e)) end
  for _, p in ipairs(G.polys) do
    -- Flaeche: leicht verkleinert (Nachbarkaestchen am Rand zaehlen nicht)
    local m, cx, cy = #p // 2, 0, 0
    for i = 1, m do cx, cy = cx + p[2*i-1] / m, cy + p[2*i] / m end
    local q = {}
    for i = 1, m do
      q[2*i-1] = cx + (p[2*i-1] - cx) * (1 - 1e-5); q[2*i] = cy + (p[2*i] - cy) * (1 - 1e-5)
    end
    local lo, hi = 1e300, -1e300
    for i = 1, m do
      local k = i % m + 1
      segment(q[2*i-1], q[2*i], q[2*k-1], q[2*k])
      lo, hi = min(lo, q[2*i]), max(hi, q[2*i])
    end
    for j = floor((lo - y0) / e), floor((hi - y0) / e) do
      local yc = y0 + (j + 0.5) * e
      local xs = {}
      for i = 1, m do
        local k = i % m + 1
        local ya, yb = q[2*i], q[2*k]
        if (ya <= yc) ~= (yb <= yc) then
          xs[#xs+1] = q[2*i-1] + (yc - ya) / (yb - ya) * (q[2*k-1] - q[2*i-1])
        end
      end
      table.sort(xs)
      for i = 1, #xs - 1, 2 do
        for g = floor((xs[i] - x0) / e), floor((xs[i+1] - x0) / e) do mark(g, j) end
      end
    end
  end
  return count, hit
end

local function sizes(P)
  local t = H.numlist(P.sizes or '2,4,8,16,32,64')
  local r = {}
  for _, v in ipairs(t) do
    v = floor(v + 0.5)
    if v >= 1 and v <= 2048 then r[#r+1] = v end
  end
  table.sort(r)
  if #r < 2 then warn('sizes: mindestens zwei Gitter noetig'); r = {2, 4, 8, 16, 32, 64} end
  return r
end

-- Zaehlen und Ausgleichsgerade log N = D log n + b (dekadisch)
local function series(P, G)
  local S = {n = sizes(P), N = {}, x = {}, y = {}}
  local lg = 1 / log(10)
  for i, n in ipairs(S.n) do
    S.N[i] = occupied(G, n)
    S.x[i], S.y[i] = log(n) * lg, log(max(1, S.N[i])) * lg
  end
  local a, b = 1, #S.n
  if P.fitrange and P.fitrange ~= '' then
    local lo, hi = pair(P.fitrange:gsub(':', ','), 1, 1e9)
    while a < b and S.n[a] < lo do a = a + 1 end
    while b > a and S.n[b] > hi do b = b - 1 end
    if a == b then warn('fit range: weniger als zwei Gitter'); a, b = 1, #S.n end
  end
  local m, sx, sy, sxx, sxy, syy = b - a + 1, 0, 0, 0, 0, 0
  for i = a, b do sx, sy = sx + S.x[i], sy + S.y[i] end
  local mx, my = sx / m, sy / m
  for i = a, b do
    local u, v = S.x[i] - mx, S.y[i] - my
    sxx, sxy, syy = sxx + u*u, sxy + u*v, syy + v*v
  end
  S.D = sxy / sxx
  S.b = my - S.D * mx
  S.r2 = syy > 0 and sxy^2 / (sxx * syy) or 1
  S.a, S.e = a, b
  return S
end
local function setvalues(S, G)
  setvalue('dimension', S.D, 4)
  setvalue('intercept', S.b, 4)
  setvalue('r2', S.r2, 5)
  setvalue('sizes', #S.n)
  for i = 1, #S.n do setvalue('n' .. i, S.n[i]); setvalue('N' .. i, S.N[i]) end
end

-- Figur mit Gitter und getroffenen Kaestchen
function M.boxes(P)
  local G = record(P)
  local n = max(1, int(P.n, 16))
  local count, hit = occupied(G, n)
  local e = G.side / n
  local nx = min(n, math.ceil(G.nxfrac * n - 1e-6)); if nx < 1 then nx = 1 end
  local ny = min(n, math.ceil(G.nyfrac * n - 1e-6)); if ny < 1 then ny = 1 end
  if bool(P.showboxes, true) then
    local g = H.newgroup({0.0784, 0.4706, 0.6275}, nil, 'fractal box')
    for j = 0, ny - 1 do for i = 0, nx - 1 do
      if hit[j*n + i] then g:rect(G.x0 + i*e, G.y0 + j*e, e, e) end
    end end
    g:flush()
  end
  if bool(P.grid, true) then
    local g = H.newgroup({0, 0, 0}, nil, 'fractal grid')
    for i = 0, nx do g:poly({G.x0 + i*e, G.y0, G.x0 + i*e, G.y0 + ny*e}) end
    for j = 0, ny do g:poly({G.x0, G.y0 + j*e, G.x0 + nx*e, G.y0 + j*e}) end
    g:flush()
  end
  if P.of and P.of ~= 'polyline' and P.of ~= 'points' or not G.own then
    if #G.dots > 0 and (P.of == 'mandelbrot' or P.of == 'juliaset' or P.of == 'burningship' or P.of == 'escapefractal') then
      local g = H.newgroup(H.colors(P)[1], 0.4, 'fractal dot')
      for i = 1, #G.dots, 2 do g:dot(G.dots[i], G.dots[i+1]) end
      g:flush()
    elseif G.run then G.run() end
  else
    local c = H.colors(P)[1]
    for _, t in ipairs(G.own) do
      if P.of == 'points' then
        local g = H.newgroup(c, 1, 'fractal dot')
        for i = 1, #t, 2 do g:dot(t[i], t[i+1]) end
        g:flush()
      elseif #t > 2 then
        local g = H.newgroup(c, nil, 'fractal line, tf@user')
        g:poly(t, bool(P.closed, false)); g:flush()
      end
    end
  end
  setvalue('boxes', count)
  setvalue('n', n)
  setvalue('epsilon', e, 6)
end

local function lgticks(a, b)
  local step = 0.5
  if (b - a) / step > 7 then step = 1 end
  if (b - a) / step < 3 then step = 0.2 end
  local t = {}
  for k = math.ceil(a / step - 1e-9), floor(b / step + 1e-9) do t[#t+1] = k * step end
  return t
end

-- log-log-Diagramm mit Ausgleichsgerade
function M.plot(P)
  local G = record(P)
  local S = series(P, G)
  local ox, oy = point(P, 1, 0, 0)
  local wd, ht = num(P.width, 6), num(P.height, 4.5)
  local n = #S.n
  local xa, xb = 0, S.x[n] + 0.12 * (S.x[n] - 0)
  local ya, yb = min(0, floor(S.y[1])), max(S.y[n], S.D * xb + S.b)
  yb = yb + 0.04 * (yb - ya)
  local function X(x) return ox + (x - xa) / (xb - xa) * wd end
  local function Y(y) return oy + (y - ya) / (yb - ya) * ht end
  if bool(P.grid, true) then
    for _, t in ipairs(lgticks(xa, xb)) do
      w(fmt('\\draw[fractal grid] (%s,%s) -- (%s,%s);', c4(X(t)), c4(oy), c4(X(t)), c4(oy + ht)))
    end
    for _, t in ipairs(lgticks(ya, yb)) do
      w(fmt('\\draw[fractal grid] (%s,%s) -- (%s,%s);', c4(ox), c4(Y(t)), c4(ox + wd), c4(Y(t))))
    end
  end
  w(fmt('\\draw[fractal axis] (%s,%s) -- (%s,%s) node[below left, inner ysep=14pt] {$\\log_{10}(1/\\varepsilon)$};',
    c4(ox), c4(oy), c4(ox + wd + 0.3), c4(oy)))
  w(fmt('\\draw[fractal axis] (%s,%s) -- (%s,%s) node[right] {$\\log_{10}N(\\varepsilon)$};',
    c4(ox), c4(oy), c4(ox), c4(oy + ht + 0.3)))
  for _, t in ipairs(lgticks(xa, xb)) do
    w(fmt('\\draw[fractal axis,-] (%s,%s) -- +(0,-2pt) node[fractal tick label, below] {\\tf@num{%g}};', c4(X(t)), c4(oy), t))
  end
  for _, t in ipairs(lgticks(ya, yb)) do
    w(fmt('\\draw[fractal axis,-] (%s,%s) -- +(-2pt,0) node[fractal tick label, left] {\\tf@num{%g}};', c4(ox), c4(Y(t)), t))
  end
  local show = P.fitline or 'true'
  if show == 'solutions' then show = P.sol or 'false' end
  if show ~= 'false' then
    -- Gerade am Rand des Diagramms abschneiden
    local x0, x1 = xa, xb
    if S.D > 1e-9 then x0 = max(x0, (ya - S.b) / S.D); x1 = min(x1, (yb - S.b) / S.D) end
    w(fmt('\\draw[fractal fit] (%s,%s) -- (%s,%s);', c4(X(x0)), c4(Y(S.D*x0 + S.b)), c4(X(x1)), c4(Y(S.D*x1 + S.b))))
    w(fmt('\\node[fractal fit label] at (%s,%s) {$D\\approx\\tf@num[fixed,precision=3]{%.4f}$};',
      c4(ox + wd - 0.1), c4(oy + 0.12), S.D))
  end
  if P.points ~= 'false' then
    for i = 1, n do
      w(fmt('\\node[fractal data point%s] at (%s,%s) {};', (i < S.a or i > S.e) and ', fractal data unused' or '',
        c4(X(S.x[i])), c4(Y(S.y[i]))))
    end
  end
  setvalues(S, G)
end

-- Tabelle der Zaehlergebnisse (Text)
function M.table(P)
  local G = record(P)
  local S = series(P, G)
  local solve = P.hide == nil or P.hide == 'none' or P.sol == 'true'
  local hide = {}
  for s in tostring(P.hide or ''):gmatch('[^,%s]+') do hide[s] = not solve end
  local t = {'\\begin{tabular}{|c|c|c|c|c|}\\hline',
    '\\tf@strut $n=1/\\varepsilon$&$N(\\varepsilon)$&$\\log_{10}n$&$\\log_{10}N$&$\\frac{\\Delta\\log N}{\\Delta\\log n}$\\\\\\hline'}
  for i, n in ipairs(S.n) do
    local slope = ''
    if i > 1 and not hide.slope then
      slope = fmt('$\\tf@num[fixed,precision=3,zerofill]{%.4f}$', (S.y[i] - S.y[i-1]) / (S.x[i] - S.x[i-1]))
    end
    t[#t+1] = fmt('$%d$&%s&%s&%s&%s\\\\\\hline', n,
      hide.count and '' or fmt('$%d$', S.N[i]),
      hide.log and '' or fmt('$\\tf@num[fixed,precision=3,zerofill]{%.4f}$', S.x[i]),
      hide.log and '' or fmt('$\\tf@num[fixed,precision=3,zerofill]{%.4f}$', S.y[i]), slope)
  end
  t[#t+1] = '\\end{tabular}'
  setvalues(S, G)
  setvalue('text', concat(t, '%\n'))
end

return M
end
