-- hhgym-cas-gaussian.lua -- genaue komplexe Zahlen a+bi mit Bruechen und Quadratwurzeln
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local G = require('hhgym-cas-gaussian')
--   Reelle Zahlen R: Summen q1*sqrt(n1) + q2*sqrt(n2) + .. mit Bruechen q; was sich so nicht
--   schreiben laesst, wird Gleitkommazahl.
--     G.real(3), G.real(q)             aus Zahl oder Bruch (hhgym-cas-rational)
--     G.radd, G.rsub, G.rmul, G.rdiv, G.rneg, G.rsqrt, G.rvalue(r), G.rexact(r)
--     G.cosd(r), G.sind(r)             Winkel in Grad, genau bei Vielfachen von 15
--     G.rtex(r, o)                     Formel, genau? (o: siehe unten)
--   Komplexe Zahlen z = { re=, im= }, dazu r= und deg=, wenn sie in Polarform entstanden sind:
--     z, err = G.parse("3+4i", namen)  auch 5 cis 30, 2e^(i*pi/3), 5(cos 30° + i sin 30°), sqrt(2)(1+i),
--                                      1/(1+i), (1-i)^3, conj(z), re(z), im(z), abs(z);
--                                      namen: Tabelle Name -> Zahl. cis: Grad, mit pi Bogenmass
--     G.new(re, im), G.cis(r, deg), G.add, G.sub, G.mul, G.div (nil bei 0), G.neg, G.conj, G.pow
--     + - * / ^                        dasselbe mit Rechenzeichen, auch gemischt mit Bruechen und Lua-Zahlen
--     G.lift(v)                        komplexe Zahl aus Lua-Zahl oder Bruch;  G.is(v)
--     G.xy(z) -> x, y                  Gleitkommazahlen
--     r, deg = G.polar(z)              deg in (-180, 180], nil fuer z = 0
--     G.angle(deg, positiv)            in [0, 360) oder (-180, 180]
--     G.tex(z, o), G.angletex(deg, o), G.polartex(z, o), G.exptex(z, o) -> Formel, genau?
--   o: lang, digits (Stellen gerundeter Zahlen), format = fraction|decimal|nil (nil: Dezimalzahlen, wenn
--      die Eingabe welche enthielt), unit = deg|rad, positive = true: Winkel in [0, 360),
--      i = Zeichen fuer die imaginaere Einheit, raw = true: G.angletex laesst volle Drehungen stehen
local G = {}
local S = require("hhgym-cas-text")
local Q = require("hhgym-cas-rational")
local abs, floor, max = math.abs, math.floor, math.max

------------------------------------------------------------------------
-- Reelle Zahlen: { t = { [n] = Bruch } } mit quadratfreien n oder { x = Gleitkommazahl }.
-- Passt ein Bruch nicht in 64 Bit, sind t und x da: Es wird genau weitergerechnet, gezeigt wird x.
------------------------------------------------------------------------
local function float(x) return { x = x + 0.0 } end
local function exact(t)
  local big, precise = false, true
  for n, q in pairs(t) do
    if not Q.exact(q) then big, precise = true, precise and Q.precise(q)
    elseif q.n == 0 then t[n] = nil end
  end
  if not big then return { t = t } end
  local s = 0.0
  for m, p in pairs(t) do s = s + Q.value(p) * math.sqrt(m) end
  return { t = precise and t or nil, x = s }
end
function G.real(v)
  if type(v) == "table" and (v.t or v.x and getmetatable(v) == nil) then return v end
  if type(v) == "number" and not math.tointeger(v) then return float(v) end
  return exact { [1] = Q.lift(v) }
end
local real = G.real
local zero, one = real(0), real(1)
function G.rexact(a) return a.x == nil end
function G.rvalue(a)
  if a.x then return a.x end
  local s = 0.0
  for n, q in pairs(a.t) do s = s + Q.value(q) * math.sqrt(n) end
  return s
end
local value = G.rvalue
local function rational(a)              -- Bruch oder nil
  if a.x then return nil end
  for n in pairs(a.t) do if n ~= 1 then return nil end end
  return a.t[1] or Q.new(0)
end
G.rational = rational
local function iszero(a) if not a.t then return abs(a.x) < 1e-13 end return next(a.t) == nil end
G.riszero = iszero
local function radd(a, b)
  if not (a.t and b.t) then return float(value(a) + value(b)) end
  local t = {}
  for n, q in pairs(a.t) do t[n] = q end
  for n, q in pairs(b.t) do t[n] = t[n] and t[n] + q or q end
  return exact(t)
end
local function rneg(a)
  if not a.t then return float(-a.x) end
  local t = {}
  for n, q in pairs(a.t) do t[n] = -q end
  return { t = t, x = a.x and -a.x }
end
local function rmul(a, b)
  if not (a.t and b.t) then return float(value(a) * value(b)) end
  local t = {}
  for n, p in pairs(a.t) do
    for m, q in pairs(b.t) do
      local g = Q.gcd(n, m)
      local k = (n // g) * (m // g)
      local v = p * q * g
      t[k] = t[k] and t[k] + v or v
    end
  end
  return exact(t)
end
local function factor(n)                -- kleinster Primteiler
  local p = 2
  while p * p <= n do if n % p == 0 then return p end p = p + 1 end
  return n
end
local function rinv(a)
  if not a.t then return float(1 / a.x) end
  local n, more = next(a.t)
  if next(a.t, n) == nil then return exact { [n] = Q.lift(1) / (more * n) } end
  local p
  for m in pairs(a.t) do if m > 1 then p = factor(m) break end end
  local c = {}                          -- (A+B sqrt p)(A-B sqrt p) enthaelt sqrt p nicht mehr
  for m, q in pairs(a.t) do c[m] = m % p == 0 and -q or q end
  c = exact(c)
  return rmul(c, rinv(rmul(a, c)))
end
function G.rdiv(a, b) if iszero(b) then return nil end return rmul(a, rinv(b)) end
function G.rsqrt(a)
  local q = rational(a)
  if value(a) < 0 then return nil end
  if not q or q.n * 1.0 * q.d > 1e12 then return float(math.sqrt(value(a))) end
  local n, k, p = q.n * q.d, 1, 2       -- sqrt(n/d) = sqrt(n d)/d
  if n == 0 then return zero end
  while p * p <= n do
    if n % (p * p) == 0 then n = n // (p * p); k = k * p else p = p + 1 end
  end
  return exact { [n] = Q.new(k, q.d) }
end
G.radd, G.rneg, G.rmul = radd, rneg, rmul
function G.rsub(a, b) return radd(a, rneg(b)) end

local r2, r3, r6, half = { t = { [2] = Q.new(1, 2) } }, { t = { [3] = Q.new(1, 2) } }, nil, real(Q.new(1, 2))
r6 = function(s) return { t = { [6] = Q.new(1, 4), [2] = Q.new(s, 4) } } end
local cosines = { [0] = one, r6(1), r3, r2, half, r6(-1), zero }
function G.cosd(w)
  local q = rational(w)
  q = q and q / 15
  if not q or q.d ~= 1 then return float(math.cos(math.rad(value(w)))) end
  local k = q.n % 24
  if k > 12 then k = 24 - k end
  if k > 6 then return rneg(cosines[12 - k]) end
  return cosines[k]
end
function G.sind(w) return G.cosd(G.rsub(real(90), w)) end

------------------------------------------------------------------------
-- Komplexe Zahlen
------------------------------------------------------------------------
local cm = {}                             -- Rechenzeichen, siehe unten
cm.__index = cm
local function new(re, im) return setmetatable({ re = real(re), im = real(im or 0) }, cm) end
G.new = new
local function mark(z, a, b) z.dec = a.dec or b and b.dec or nil return z end   -- Eingabe mit Dezimalpunkt
function G.xy(z) return value(z.re), value(z.im) end
function G.iszero(z) return iszero(z.re) and iszero(z.im) end
function G.exact(z) return z.re.x == nil and z.im.x == nil end
function G.precise(z) return z.re.t ~= nil and z.im.t ~= nil end           -- auch, wenn zu gross fuer die Anzeige
-- Winkel (Grad) in (-180, 180] oder [0, 360)
function G.angle(w, positive)
  local v = value(w)
  local k = positive and floor(v / 360 + 1e-13) or math.ceil((v - 180) / 360 - 1e-13)
  return k == 0 and w or radd(w, real(-360 * k))
end
function G.cis(r, w)
  r, w = real(r), real(w)
  if value(r) < 0 then r, w = rneg(r), radd(w, real(180)) end
  if iszero(r) then return new(0) end
  w = G.angle(w)
  return setmetatable({ re = rmul(r, G.cosd(w)), im = rmul(r, G.sind(w)), r = r, deg = w }, cm)
end
function G.polar(z)
  if z.r then return z.r, z.deg end
  if G.iszero(z) then return zero, nil end
  local x, y = G.xy(z)
  local r = iszero(z.im) and (x < 0 and rneg(z.re) or z.re) or iszero(z.re) and (y < 0 and rneg(z.im) or z.im) or
    G.rsqrt(radd(rmul(z.re, z.re), rmul(z.im, z.im)))
  local w = math.deg(math.atan(y, x))
  if iszero(z.im) then w = x < 0 and 180.0 or 0.0 end
  if G.exact(z) then
    local c = real(15 * floor(w / 15 + 0.5))
    if iszero(G.rsub(rmul(z.re, G.sind(c)), rmul(z.im, G.cosd(c)))) then return r, G.angle(c) end
  end
  return r, float(w)
end
function G.add(a, b) return mark(new(radd(a.re, b.re), radd(a.im, b.im)), a, b) end
function G.neg(a) return mark(a.r and G.cis(a.r, radd(a.deg, real(180))) or new(rneg(a.re), rneg(a.im)), a) end
function G.sub(a, b) return G.add(a, G.neg(b)) end
function G.conj(a) return mark(a.r and G.cis(a.r, rneg(a.deg)) or new(a.re, rneg(a.im)), a) end
local function ispolar(a) return a.r and not G.exact(a) end
local function real_(a) return iszero(a.im) and a.re.t end
function G.mul(a, b)
  if (a.r or b.r) and (ispolar(a) or ispolar(b) or real_(a) or real_(b) or a.r and b.r) then
    if G.iszero(a) or G.iszero(b) then return new(0) end
    local r, u = G.polar(a)
    local s, v = G.polar(b)
    if u.t and v.t then return mark(G.cis(rmul(r, s), radd(u, v)), a, b) end
  end
  return mark(new(G.rsub(rmul(a.re, b.re), rmul(a.im, b.im)), radd(rmul(a.re, b.im), rmul(a.im, b.re))), a, b)
end
function G.inv(a)
  if G.iszero(a) then return nil end
  if a.r then return mark(G.cis(rinv(a.r), rneg(a.deg)), a) end
  local k = rinv(radd(rmul(a.re, a.re), rmul(a.im, a.im)))
  return mark(new(rmul(a.re, k), rneg(rmul(a.im, k))), a)
end
function G.div(a, b) local c = G.inv(b) return c and G.mul(a, c) end
function G.pow(a, n)                    -- n ganz: genau; n Bruch: Hauptwert
  n = Q.lift(n)
  if Q.exact(n) and n.d == 1 and abs(n.n) <= 200 then
    if n.n < 0 then local c = G.inv(a) return c and G.pow(c, -n) end
    local r = new(1)
    for _ = 1, n.n do r = G.mul(r, a) end
    return r
  end
  local r, w = G.polar(a)
  if not w then return new(0) end
  if Q.exact(n) and n.d == 2 and abs(n.n) == 1 then
    if not a.r and G.exact(a) and rational(r) then        -- sqrt((r+x)/2) + i sqrt((r-x)/2)
      local c = new(G.rsqrt(rmul(radd(r, a.re), half)), G.rsqrt(rmul(G.rsub(r, a.re), half)))
      if value(a.im) < 0 then c = G.conj(c) end
      return mark(n.n < 0 and G.inv(c) or c, a)
    end
    local c = G.cis(G.rsqrt(r), rmul(w, half))
    if n.n < 0 then c = G.inv(c) end
    return mark(a.r and c or new(c.re, c.im), a)
  end
  return mark(G.cis(float(value(r) ^ Q.value(n)), rmul(w, real(n))), a)
end

-- Rechenzeichen + - * / ^, mischbar mit Bruechen und Lua-Zahlen
local function lift(v) return getmetatable(v) == cm and v or new(v) end
G.lift = lift
function G.is(v) return getmetatable(v) == cm end
cm.__add = function(a, b) return G.add(lift(a), lift(b)) end
cm.__sub = function(a, b) return G.sub(lift(a), lift(b)) end
cm.__mul = function(a, b) return G.mul(lift(a), lift(b)) end
cm.__div = function(a, b) return G.div(lift(a), lift(b)) end
cm.__unm = G.neg
cm.__pow = function(a, n) return G.pow(lift(a), n) end
cm.__tostring = function(a) return (G.tex(a, { i = "i", lang = "en", digits = 6 })) end
-- fuer hhgym-cas-matrix
cm.iszero = G.iszero
cm.conj = G.conj
function cm.size(a) local x, y = G.xy(a) return y == 0 and abs(x) or math.sqrt(x * x + y * y) end

------------------------------------------------------------------------
-- Lesen. Zwischenwerte: { z = Zahl, p = Faktor von pi (Zahl) oder nil }
------------------------------------------------------------------------
local pi180 = Q.new(1, 180)
G.half = Q.new(1, 2)                      -- G.pow(z, G.half): Wurzel
local function flat(v)
  if not v.p then return v.z end
  local a, b = G.xy(v.z)
  local c, d = G.xy(v.p)
  return mark(new(float(a + math.pi * c), float(b + math.pi * d)), v.z, v.p)
end
-- Winkel in Grad: Vielfache von pi genau, sonst Bogenmass (bare: Zahl ohne pi ist schon Grad)
local function degrees(v, bare)
  local w = v.p and radd(real(0), rmul(v.p.re, real(180))) or real(0)
  if iszero(v.z.re) then return w end
  return radd(w, bare and v.z.re or float(math.deg(value(v.z.re))))
end
local reserved = {}
for w in ("sqrt conj abs re im cis exp cos sin pi e i j"):gmatch("%a+") do reserved[w] = true end
G.reserved = reserved
local funs = { "sqrt", "conj", "abs", "cis", "exp", "cos", "sin", "re", "im" }
local function prepare(s)
  s = S.stripbraces(s):gsub("%$", ""):gsub("\\cplxi%s*", "i "):gsub("\\mathrm%s*{([^{}]*)}", " %1 "):gsub("\\left%f[%A]", ""):gsub("\\right%f[%A]", "")
  s = s:gsub("%^%s*{%s*\\circ%s*}", "°"):gsub("%^%s*\\circ", "°"):gsub("\\degree%f[%A]", "°")
  s = s:gsub("\\cdot%f[%A]", "*"):gsub("\\times%f[%A]", "*"):gsub("\\[,;:! ]", " "):gsub("−", "-"):gsub("·", "*")
  for _ = 1, 6 do
    s = s:gsub("\\[dt]?frac%s*(%b{})%s*(%b{})", function(a, b) return "((" .. a:sub(2, -2) .. ")/(" .. b:sub(2, -2) .. "))" end)
  end
  return (s:gsub("\\(%a+)", "%1"):gsub("{", "("):gsub("}", ")"))
end
G.prepare = prepare
function G.parse(src, names)
  names = names or {}
  local s = prepare(tostring(src or ""))
  local order = {}
  for n in pairs(names) do order[#order + 1] = n end
  table.sort(order, function(a, b) if #a ~= #b then return #a > #b end return a < b end)
  local p, dec = 1, false
  local function fail(m) error({ m }, 0) end
  local function peek() p = s:find("%S", p) or #s + 1 return s:sub(p, p) end
  local function starts(w) return s:sub(p, p + #w - 1) == w end
  local sum, unary, power
  local function wrap(z) if not z then fail("Division durch 0") end return { z = z } end
  local function call(f, v)
    if f == "exp" then
      local z, q = v.z, v.p
      if iszero(z.im) and (not q or iszero(q.re)) then      -- e^(a + i q pi)
        local r = iszero(z.re) and one or float(math.exp(value(z.re)))
        return wrap(G.cis(r, q and rmul(q.im, real(180)) or 0))
      end
      local a, b = G.xy(flat(v))
      return wrap(G.cis(a == 0 and one or float(math.exp(a)), float(math.deg(b))))
    end
    if f == "cis" or f == "cos" or f == "sin" then
      if not iszero(v.z.im) or v.p and not iszero(v.p.im) then fail("Winkel nach " .. f .. " ist nicht reell") end
      local w = degrees(v, f == "cis")
      if f == "cis" then return wrap(G.cis(1, w)) end
      return wrap(new(f == "cos" and G.cosd(w) or G.sind(w)))
    end
    local z = flat(v)
    if f == "sqrt" then return wrap(G.pow(z, Q.new(1, 2)))
    elseif f == "conj" then return wrap(G.conj(z))
    elseif f == "abs" then return wrap(new((G.polar(z))))
    elseif f == "re" then return wrap(new(z.re)) end
    return wrap(new(z.im))
  end
  local function atom()
    local c = peek()
    if c == "" then fail("Angabe endet zu frueh") end
    if c == "(" or c == "[" then
      p = p + 1
      local v = sum()
      c = peek()
      if c ~= ")" and c ~= "]" then fail("schliessende Klammer fehlt") end
      p = p + 1
      return v
    end
    local d = s:match("^%d+%.?%d*", p) or s:match("^%.%d+", p)
    if d then
      p = p + #d
      if d:find("%.") then dec = true end
      local e = s:match("^[eE][%+%-]?%d+", p)               -- 2e5 ist eine Zahl, 2e^(i pi) ein Term
      if e then p = p + #e return { z = new(float(tonumber(d .. e))) } end
      return { z = new((Q.parse(d))) }
    end
    for _, n in ipairs(order) do
      if starts(n) then
        local z = names[n]
        p = p + #n
        if z.dec then dec = true end
        return { z = z }
      end
    end
    for _, f in ipairs(funs) do
      if starts(f) then
        p = p + #f
        return call(f, peek() == "(" and atom() or unary())
      end
    end
    if starts("pi") then p = p + 2 return { z = new(0), p = new(1) } end
    if starts("π") then p = p + #"π" return { z = new(0), p = new(1) } end
    if c == "e" then p = p + 1 return { z = new(math.exp(1)), e = true } end
    if c == "i" or c == "j" then p = p + 1 return { z = new(0, 1) } end
    fail("'" .. s:sub(p, p + 7) .. "' ist unbekannt")
  end
  function power()
    local a = atom()
    if peek() == "^" then
      p = p + 1
      local b = unary()
      if a.e then return call("exp", b) end
      b = flat(b)
      local n = rational(b.re)
      if not iszero(b.im) or not n then fail("Hochzahl muss eine reelle Zahl sein; komplexe Hochzahlen gibt es nur bei e") end
      a = wrap(G.pow(flat(a), n))
    end
    peek()
    if starts("°") then
      p = p + #"°"
      local z = flat(a)
      a = { z = new(0), p = new(rmul(z.re, real(pi180))) }
    end
    return a
  end
  function unary()
    local c = peek()
    if c == "-" then p = p + 1 local v = unary() return { z = G.neg(v.z), p = v.p and G.neg(v.p) } end
    if c == "+" then p = p + 1 return unary() end
    return power()
  end
  local function times(a, b)
    if a.p and b.p then return { z = G.mul(flat(a), flat(b)) } end
    local q, o = a.p and a or b, a.p and b or a
    return { z = G.mul(a.z, b.z), p = q.p and G.mul(q.p, o.z) }
  end
  local function product()
    local a = unary()
    while true do
      local c = peek()
      if c == "*" then p = p + 1; a = times(a, unary())
      elseif c == "/" then
        p = p + 1
        local z = G.inv(flat(unary()))
        a = times(a, wrap(z))
      elseif c == "(" or c == "[" or c:find("[%d%.%a]") or starts("π") then a = times(a, power())
      else return a end
    end
  end
  function sum()
    local a = product()
    while true do
      local c = peek()
      if c ~= "+" and c ~= "-" then return a end
      p = p + 1
      local b = product()
      local f = c == "+" and G.add or G.sub
      a = { z = G.iszero(b.z) and a.z or c == "+" and G.iszero(a.z) and b.z or f(a.z, b.z),
        p = (a.p or b.p) and f(a.p or new(0), b.p or new(0)) }
    end
  end
  local ok, v = pcall(function()
    local v = sum()
    if peek() ~= "" then fail("'" .. s:sub(p, p + 7) .. "' ist hier unerwartet") end
    return flat(v)
  end)
  if not ok then return nil, "Zahl '" .. tostring(src) .. "': " .. (type(v) == "table" and v[1] or tostring(v)) end
  local z = setmetatable({}, cm)
  for k, x in pairs(v) do z[k] = x end
  z.dec = dec or nil
  return z
end

------------------------------------------------------------------------
-- Formeln
------------------------------------------------------------------------
local function comma(s, o) return o.lang == "en" and s or (s:gsub("%.", function() return "{,}" end)) end
local function rounded(x, o)
  local d = o.digits or 2
  if x ~= 0 and (abs(x) >= 1e7 or abs(x) < 0.5 * 10.0 ^ -d and abs(x) > 1e-12) then
    local e = floor(math.log(abs(x), 10) + 1e-12)
    local a = string.format("%." .. d .. "f", x / 10.0 ^ e):gsub("0+$", ""):gsub("%.$", "")
    return comma(a, o) .. "\\cdot 10^{" .. e .. "}", false
  end
  local s = string.format("%." .. d .. "f", x)
  local ok = abs(tonumber(s) - x) <= 1e-12 * max(1, abs(x))
  if s:find("%.") then s = s:gsub("0+$", ""):gsub("%.$", "") end
  if s == "-0" then s = "0" end
  return comma(s, o), ok
end
local function terminating(q)
  local d = q.d
  while d % 2 == 0 do d = d // 2 end
  while d % 5 == 0 do d = d // 5 end
  return d == 1 and 10 ^ 5 % q.d == 0
end
-- dec: die Eingabe enthielt Dezimalzahlen
function G.rtex(a, o, dec)
  o = o or {}
  if a.x then return rounded(a.x, o) end
  if o.format == "decimal" then
    local q = rational(a)
    if not (q and q.d == 1) then return rounded(value(a), o) end
  end
  local q = rational(a)
  if q and q.d ~= 1 and dec and o.format ~= "fraction" and terminating(q) then
    return comma(string.format("%.10g", Q.value(q)), o), true
  end
  local L, D = {}, 1
  for n, c in pairs(a.t) do
    L[#L + 1] = n
    D = D // Q.gcd(D, c.d) * c.d
  end
  if #L == 0 then return "0", true end
  if dec and D > 1000 and o.format ~= "fraction" then return rounded(value(a), o) end   -- 0.9^6 nicht als Bruch
  table.sort(L, function(m, n)          -- positive Teile zuerst, dann nach der Wurzel
    local u, v = a.t[m].n > 0, a.t[n].n > 0
    if u ~= v then return u end
    return m < n end)
  if #L > 1 and value(a) < 0 then local s, e = G.rtex(rneg(a), o, dec) return D == 1 and "-(" .. s .. ")" or "-" .. s, e end
  local s, sign = "", ""
  for i, n in ipairs(L) do
    local c = a.t[n].n * (D // a.t[n].d)
    local m = abs(c)
    local t = n == 1 and tostring(m) or (m == 1 and "" or m) .. "\\sqrt{" .. n .. "}"
    if i == 1 then sign = c < 0 and "-" or ""; s = t else s = s .. (c < 0 and "-" or "+") .. t end
  end
  return sign .. (D == 1 and s or "\\frac{" .. s .. "}{" .. D .. "}"), true
end
local function terms(a) local n = 0 for _ in pairs(a.t or {}) do n = n + 1 end return n end
local function denominator(a) local d = 1 for _, q in pairs(a.t or {}) do d = max(d, q.d) end return d end
-- braucht der Faktor eine Klammer?
local function sumlike(a, o) return not a.x and o.format ~= "decimal" and terms(a) > 1 and denominator(a) == 1 end
function G.tex(z, o)
  o = o or {}
  local I = o.i or "\\cplxi"
  local re, e1 = G.rtex(z.re, o, z.dec)
  local neg = value(z.im) < 0
  local b = neg and rneg(z.im) or z.im
  local im, e2 = G.rtex(b, o, z.dec)
  local ok = e1 and e2
  if im == "0" then return re, ok end
  if im == "1" then im = I
  elseif sumlike(b, o) then im = "(" .. im .. ")" .. I
  else im = im .. (im:find("\\") and not im:find("{,}$") and "\\," or "") .. I end
  if re == "0" then return (neg and "-" or "") .. im, ok end
  return re .. (neg and "-" or "+") .. im, ok
end
function G.angletex(w, o)
  o = o or {}
  if not w then return "\\text{--}", true end
  if not o.raw then w = G.angle(w, o.positive) end
  if o.unit ~= "rad" then
    local s, e = G.rtex(w, o, true)
    return s .. "^\\circ", e
  end
  local q = rational(w)
  if not q or o.format == "decimal" then return rounded(math.rad(value(w)), o) end
  q = q / 180
  if q.n == 0 then return "0", true end
  local n = abs(q.n) == 1 and "" or abs(q.n)
  return (q.n < 0 and "-" or "") .. (q.d == 1 and n .. "\\pi" or "\\frac{" .. n .. "\\pi}{" .. q.d .. "}"), true
end
local function modulus(r, z, o)         -- Betrag als Faktor vor Klammer oder e
  local s, e = G.rtex(r, o, z.dec)
  if s == "1" then return "", e end
  return sumlike(r, o) and "(" .. s .. ")" or s, e
end
G.modulustex = modulus
function G.polartex(z, o)
  o = o or {}
  local r, w = G.polar(z)
  if not w then return "0", true end
  local s, e1 = modulus(r, z, o)
  local a, e2 = G.angletex(w, o)
  if a:sub(1, 1) == "-" then a = "(" .. a .. ")" end
  local body = "\\cos " .. a .. "+" .. (o.i or "\\cplxi") .. "\\sin " .. a
  return s == "" and body or s .. "\\left(" .. body .. "\\right)", e1 and e2
end
function G.exptex(z, o)
  o = o or {}
  local r, w = G.polar(z)
  if not w then return "0", true end
  local s, e1 = modulus(r, z, o)
  local a, e2 = G.angletex(w, o)
  if value(w) == 0 then return s == "" and "1" or s, e1 end
  local minus = a:sub(1, 1) == "-"
  if minus then a = a:sub(2) end
  local I = o.i or "\\cplxi"
  -- 2 pi/3 i steht als Bruch vor i, Zahlen dahinter
  local x = a == "\\pi" and I .. "\\pi" or a:find("^\\frac") and a .. I or I .. "\\cdot " .. a
  return s .. (s == "" and "" or "\\,") .. "\\mathrm{e}^{" .. (minus and "-" or "") .. x .. "}", e1 and e2
end

return G
