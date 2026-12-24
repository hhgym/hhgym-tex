-- hhgym-fractal-worksheet.lua -- Bibliothek worksheet: Tabellen zu Laenge,
-- Flaeche und Anzahl je Stufe, Bahnen von Hand rechnen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(H)
local M = {}
local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local fmt, concat = string.format, table.concat
local num, int, pair, warn, setvalue = H.num, H.int, H.pair, H.warn, H.setvalue

---------------------------------------------------------------------------
-- Brueche mit ganzen Zahlen
---------------------------------------------------------------------------
local function gcd(a, b) while b ~= 0 do a, b = b, a % b end return abs(a) end
local Q = {}
Q.__index = Q
local function frac(p, q)
  q = q or 1
  local g = gcd(p, q)
  if g == 0 then g = 1 end
  return setmetatable({p // g, q // g}, Q)
end
Q.__mul = function(a, b) return frac(a[1]*b[1], a[2]*b[2]) end
Q.__add = function(a, b) return frac(a[1]*b[2] + b[1]*a[2], a[2]*b[2]) end
Q.__sub = function(a, b) return frac(a[1]*b[2] - b[1]*a[2], a[2]*b[2]) end
local function power(a, n) local r = frac(1) for _ = 1, n do r = r * a end return r end
local function val(a) return a[1] / a[2] end

-- je Figur: Groessen mit Wert (Stufe n) und allgemeinem Term;
-- unit: Faktor davor (a = Startlaenge, A = Startflaeche, V = Startvolumen)
local function geo(c, p, q) -- c (p/q)^n
  return function(n) return frac(c) * power(frac(p, q), n) end
end
local FIG = {
  koch = {count = {geo(1, 4, 1), '4^n'}, length = {geo(1, 1, 3), '\\left(\\frac13\\right)^n', 'a'},
    total = {geo(1, 4, 3), '\\left(\\frac43\\right)^n', 'a'}},
  snowflake = {count = {geo(3, 4, 1), '3\\cdot4^n'}, length = {geo(1, 1, 3), '\\left(\\frac13\\right)^n', 'a'},
    total = {geo(3, 4, 3), '3\\left(\\frac43\\right)^n', 'a'},
    area = {function(n) return frac(8, 5) - frac(3, 5) * power(frac(4, 9), n) end,
      '\\frac85-\\frac35\\left(\\frac49\\right)^n', 'A'}},
  sierpinski = {count = {geo(1, 3, 1), '3^n'}, length = {geo(1, 1, 2), '\\left(\\frac12\\right)^n', 'a'},
    total = {geo(3, 3, 2), '3\\left(\\frac32\\right)^n', 'a'},
    area = {geo(1, 3, 4), '\\left(\\frac34\\right)^n', 'A'}},
  carpet = {count = {geo(1, 8, 1), '8^n'}, length = {geo(1, 1, 3), '\\left(\\frac13\\right)^n', 'a'},
    area = {geo(1, 8, 9), '\\left(\\frac89\\right)^n', 'A'}},
  cantor = {count = {geo(1, 2, 1), '2^n'}, length = {geo(1, 1, 3), '\\left(\\frac13\\right)^n', 'a'},
    total = {geo(1, 2, 3), '\\left(\\frac23\\right)^n', 'a'}},
  menger = {count = {geo(1, 20, 1), '20^n'}, length = {geo(1, 1, 3), '\\left(\\frac13\\right)^n', 'a'},
    area = {function(n) return frac(2) * power(frac(20, 9), n) + frac(4) * power(frac(8, 9), n) end,
      '2\\left(\\frac{20}9\\right)^n+4\\left(\\frac89\\right)^n', 'a^2'},
    volume = {geo(1, 20, 27), '\\left(\\frac{20}{27}\\right)^n', 'V'}},
  tetrahedron = {count = {geo(1, 4, 1), '4^n'}, length = {geo(1, 1, 2), '\\left(\\frac12\\right)^n', 'a'},
    area = {geo(1, 1, 1), '1', 'A'}, volume = {geo(1, 1, 2), '\\left(\\frac12\\right)^n', 'V'}},
}
FIG.kochcurve, FIG.kochsnowflake, FIG.sierpinskitriangle = FIG.koch, FIG.snowflake, FIG.sierpinski
FIG.sierpinskicarpet, FIG.cantorset, FIG.mengersponge = FIG.carpet, FIG.cantor, FIG.menger
FIG.sierpinskitetrahedron = FIG.tetrahedron
local ORDER = {'count', 'length', 'total', 'area', 'volume'}
local HEAD = {
  de = {step = 'Stufe $n$', count = 'Anzahl $N_n$', length = 'Länge $\\ell_n$', total = 'Gesamtlänge $L_n$',
    area = 'Fläche $A_n$', volume = 'Volumen $V_n$', start = '$z_n$', abs = '$|z_n|$', surface = 'Oberfläche $O_n$'},
  en = {step = 'level $n$', count = 'number $N_n$', length = 'length $\\ell_n$', total = 'total length $L_n$',
    area = 'area $A_n$', volume = 'volume $V_n$', start = '$z_n$', abs = '$|z_n|$', surface = 'surface $O_n$'},
}

local function decimal(x, digits)
  return fmt('\\tf@num[fixed,precision=%d]{%.10f}', digits, x)
end

function M.table(P)
  local kind = P.of or 'snowflake'
  local F = FIG[kind]
  if not F then warn('Tabelle fuer ' .. kind .. ' gibt es nicht'); F = FIG.snowflake end
  local head = HEAD[P.lang] or HEAD.de
  local n0, n1 = int(P.from, 0), int(P.to, 4)
  if n1 > 8 then warn('Tabelle bis Stufe 8'); n1 = 8 end
  local cols = {}
  if P.columns and P.columns ~= '' then
    for c in P.columns:gmatch('[^,%s]+') do
      if F[c] then cols[#cols + 1] = c else warn('Spalte ' .. c .. ' gibt es bei ' .. kind .. ' nicht') end
    end
  else
    for _, c in ipairs(ORDER) do if F[c] then cols[#cols + 1] = c end end
  end
  local a = P.a and P.a ~= '' and num(P.a, 1) or nil -- Startlaenge: Zahlenwerte statt Vielfache
  local unit = P.unit or ''
  local digits = int(P.digits, 3)
  local form = P.format or 'fraction'
  if a and not P.format then form = 'decimal' end
  local sol = P.sol == 'true'
  local given = int(P.given, 1) -- so viele Zeilen sind ausgefuellt
  local ismenger = F == FIG.menger
  local istetra = F == FIG.tetrahedron
  local s3 = math.sqrt(3)
  local function base(c) -- Startwert in Einheiten von a
    if c == 'length' or c == 'total' then return a, 1 end
    if c == 'area' then
      if F == FIG.carpet or ismenger then return a*a, 2 end
      if istetra then return s3 * a*a, 2 end
      return s3 / 4 * a*a, 2
    end
    if c == 'volume' then return istetra and a^3 / (6 * math.sqrt(2)) or a^3, 3 end
    return 1, 0
  end
  local function cell(c, n)
    local e = F[c]
    local q = e[1](n)
    if c == 'count' then return fmt('$%d$', q[1]) end
    if a then
      local b, dim = base(c)
      local u = unit ~= '' and '\\,\\mathrm{' .. unit .. (dim > 1 and '}^' .. dim or '}') or ''
      return '$' .. decimal(val(q) * b, digits) .. u .. '$'
    end
    local s = e[3]
    if s == 'A' or s == 'V' then s = s .. '_0' end
    local f
    if q[2] == 1 then f = q[1] == 1 and '' or tostring(q[1])
    else f = fmt('\\frac{%d}{%d}', q[1], q[2]) end
    local d = decimal(val(q), digits)
    if form == 'decimal' then return '$' .. d .. '\\,' .. s .. '$' end
    if form == 'both' and q[2] ~= 1 then return '$' .. f .. '\\,' .. s .. '\\approx' .. d .. '\\,' .. s .. '$' end
    return '$' .. f .. (f ~= '' and '\\,' or '') .. s .. '$'
  end
  local t = {'\\begin{tabular}{|c|' .. string.rep('c|', #cols) .. '}\\hline'}
  local h = {head.step}
  for _, c in ipairs(cols) do
    h[#h + 1] = (c == 'area' and (ismenger or istetra)) and head.surface or head[c]
  end
  t[#t + 1] = '\\tf@strut ' .. concat(h, '&') .. '\\\\\\hline'
  local function row(first, cells, show)
    local r = {first}
    for _, c in ipairs(cells) do r[#r + 1] = show and c or '' end
    t[#t + 1] = '\\tf@strut ' .. concat(r, '&') .. '\\\\\\hline'
  end
  for n = n0, n1 do
    local r = {}
    for i, c in ipairs(cols) do r[i] = cell(c, n) end
    local g = n - n0 < given
    if sol and not g then for i, c in ipairs(r) do r[i] = '\\tf@sol{' .. c .. '}' end end
    row(fmt('$%d$', n), r, g or sol)
  end
  if P.general == 'true' then
    local r = {}
    for i, c in ipairs(cols) do
      local e = F[c]
      local s = e[3] or ''
      if s == 'A' or s == 'V' then s = s .. '_0' end
      local term = e[2]
      if s ~= '' and term:find('[%+%-]') then term = '\\left(' .. term .. '\\right)' end
      if term == '1' then term = '' end
      r[i] = '$' .. term .. (s ~= '' and '\\,' .. s or '') .. '$'
      if sol then r[i] = '\\tf@sol{' .. r[i] .. '}' end
    end
    row('$n$', r, sol)
  end
  t[#t + 1] = '\\end{tabular}'
  for _, c in ipairs(cols) do
    local v = val(F[c][1](n1))
    if a then v = v * (base(c)) end
    setvalue(c, v, 8)
  end
  setvalue('text', concat(t, '%\n'))
end

-- Bahn z -> z^2 + c als Tabelle zum Ausfuellen
function M.orbit(P)
  local cr, ci = pair(P.c, -1, 0)
  local zr, zi = pair(P.start, 0, 0)
  local steps, digits = int(P.steps, 5), int(P.digits, 3)
  local given = int(P.given, 1)
  local sol = P.sol == 'true'
  local real = ci == 0 and zi == 0
  local head = HEAD[P.lang] or HEAD.de
  local function z(a, b)
    if real then return '$' .. decimal(a, digits) .. '$' end
    if abs(b) < 0.5 * 10^-digits then b = 0 end
    if abs(a) < 0.5 * 10^-digits then a = 0 end
    return fmt('$%s\\tf@num[fixed,precision=%d,print sign]{%.10f}\\,\\mathrm{i}$', decimal(a, digits), digits, b)
  end
  local t = {'\\begin{tabular}{|c|c|c|}\\hline', '\\tf@strut $n$&' .. head.start .. '&' .. head.abs .. '\\\\\\hline'}
  local esc
  for n = 0, steps do
    local m = math.sqrt(zr*zr + zi*zi)
    if not esc and m > 2 then esc = n end
    local a, b = z(zr, zi), '$' .. decimal(m, digits) .. '$'
    if n >= given then
      if sol then a, b = '\\tf@sol{' .. a .. '}', '\\tf@sol{' .. b .. '}' else a, b = '', '' end
    end
    t[#t + 1] = fmt('\\tf@strut $%d$&%s&%s\\\\\\hline', n, a, b)
    if m > 1e4 then break end
    zr, zi = zr*zr - zi*zi + cr, 2*zr*zi + ci
  end
  t[#t + 1] = '\\end{tabular}'
  setvalue('escape', esc or -1)
  setvalue('text', concat(t, '%\n'))
end

return M
end
