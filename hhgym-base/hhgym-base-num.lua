-- hhgym-base-num.lua -- Numerik fuer die hhgym-tex-Pakete
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local N = require('hhgym-base-num')
--   Nullstellen, Extrema:  N.brent(f,a,b,tol), N.roots(f,a,b,n), N.minimize(f,a,b,tol),
--                          N.extrema(f,a,b,n) -> {{x=,y=,kind='max'|'min'}}
--   Ableitung, Integral:   N.deriv(f,x,h), N.deriv2(f,x,h), N.integrate(f,a,b,tol),
--                          N.trapz(xs,ys)
--   Kurvenkennwerte:       N.inflections(f,a,b,n), N.fwhm(f,a,b,n), N.intersections(f,g,a,b,n)
--   Differentialgl.:       N.rk4(F,t0,y0,t1,n), N.dopri(F,t0,y0,t1,opts), N.leapfrog(acc,x0,v0,dt,n)
--   Interpolation:         N.spline(xs,ys) -> Funktion, N.linterp(xs,ys) -> Funktion
--   Spezielle Funktionen:  N.erf, N.erfc, N.gamma, N.lgamma, N.besselI0/I1/K0/K1,
--                          N.besselJ(n,x) (n ganz), N.besselJzero(n,m), N.fresnel(x) -> C, S,
--                          N.ellipK(m), N.ellipE(m), N.ellipPi(n,m), N.RF, N.RD, N.RJ,
--                          N.voigt(x,sigma,gamma) (normiertes Profil), N.lambertW(x)
--   Zufall:                N.rng(seed) -> {uniform(), normal(), int(a,b)}
--   Ausgleichsrechnung:    N.linfit(xs,ys,sig), N.lmfit(f,xs,ys,sig,p0,opts)
-- Alle Funktionen arbeiten mit Lua-Zahlen (double); nichts haengt von TeX ab.
local N = {}

local abs, sqrt, exp, log, floor = math.abs, math.sqrt, math.exp, math.log, math.floor
local pi, huge = math.pi, math.huge
local function finite(x) return x == x and x ~= huge and x ~= -huge end
N.finite = finite

-----------------------------------------------------------------------------
-- Nullstellen und Extrema
-----------------------------------------------------------------------------
-- Brent-Verfahren; f(a) und f(b) muessen verschiedene Vorzeichen haben
function N.brent(f, a, b, tol, maxit)
  tol = tol or 1e-12
  local fa, fb = f(a), f(b)
  if fa == 0 then return a end
  if fb == 0 then return b end
  if not (finite(fa) and finite(fb)) or fa * fb > 0 then return nil end
  local c, fc = a, fa
  local d = b - a
  local e = d
  for _ = 1, maxit or 200 do
    if fb * fc > 0 then c, fc = a, fa; d = b - a; e = d end
    if abs(fc) < abs(fb) then a, b, c = b, c, b; fa, fb, fc = fb, fc, fb end
    local tol1 = 2 * 2.2e-16 * abs(b) + 0.5 * tol
    local xm = 0.5 * (c - b)
    if abs(xm) <= tol1 or fb == 0 then return b end
    if abs(e) >= tol1 and abs(fa) > abs(fb) then
      local s = fb / fa
      local p, q
      if a == c then
        p = 2 * xm * s; q = 1 - s
      else
        local qq, r = fa / fc, fb / fc
        p = s * (2 * xm * qq * (qq - r) - (b - a) * (r - 1))
        q = (qq - 1) * (r - 1) * (s - 1)
      end
      if p > 0 then q = -q end
      p = abs(p)
      if 2 * p < math.min(3 * xm * q - abs(tol1 * q), abs(e * q)) then
        e = d; d = p / q
      else
        d = xm; e = d
      end
    else
      d = xm; e = d
    end
    a, fa = b, fb
    if abs(d) > tol1 then b = b + d else b = b + (xm > 0 and tol1 or -tol1) end
    fb = f(b)
    if not finite(fb) then return nil end
  end
  return b
end

-- alle Vorzeichenwechsel auf n Teilintervallen (Pole werden verworfen)
function N.roots(f, a, b, n)
  n = n or 400
  local out = {}
  local h = (b - a) / n
  local x0, f0 = a, f(a)
  if f0 == 0 then out[#out + 1] = a end
  for i = 1, n do
    local x1 = a + i * h
    local f1 = f(x1)
    if f1 == 0 then out[#out + 1] = x1
    elseif finite(f0) and finite(f1) and f0 * f1 < 0 then
      local r = N.brent(f, x0, x1)
      if r then
        local fr = abs(f(r))
        -- Pol statt Nullstelle: Betrag waechst beim Annaehern
        if fr <= math.max(abs(f0), abs(f1)) then out[#out + 1] = r end
      end
    end
    x0, f0 = x1, f1
  end
  return out
end

-- Minimum auf [a,b] (Brent, Goldener Schnitt mit Parabelschritten)
function N.minimize(f, a, b, tol, maxit)
  tol = tol or 1e-10
  local cg = 0.3819660112501051
  local x = a + cg * (b - a)
  local w, v = x, x
  local fx = f(x)
  local fw, fv = fx, fx
  local d, e = 0, 0
  for _ = 1, maxit or 200 do
    local xm = 0.5 * (a + b)
    local tol1 = tol * abs(x) + 1e-12
    local tol2 = 2 * tol1
    if abs(x - xm) <= tol2 - 0.5 * (b - a) then break end
    local para = false
    if abs(e) > tol1 then
      local r = (x - w) * (fx - fv)
      local q = (x - v) * (fx - fw)
      local p = (x - v) * q - (x - w) * r
      q = 2 * (q - r)
      if q > 0 then p = -p else q = -q end
      if abs(p) < abs(0.5 * q * e) and p > q * (a - x) and p < q * (b - x) then
        e = d; d = p / q; para = true
        local u = x + d
        if u - a < tol2 or b - u < tol2 then d = xm >= x and tol1 or -tol1 end
      end
    end
    if not para then
      e = (x >= xm) and (a - x) or (b - x)
      d = cg * e
    end
    local u = abs(d) >= tol1 and x + d or x + (d > 0 and tol1 or -tol1)
    local fu = f(u)
    if fu <= fx then
      if u >= x then a = x else b = x end
      v, fv, w, fw, x, fx = w, fw, x, fx, u, fu
    else
      if u < x then a = u else b = u end
      if fu <= fw or w == x then v, fv, w, fw = w, fw, u, fu
      elseif fu <= fv or v == x or v == w then v, fv = u, fu end
    end
  end
  return x, fx
end

-- lokale Extrema im Innern von [a,b]: grob abtasten, dann verfeinern
function N.extrema(f, a, b, n)
  n = n or 400
  local h = (b - a) / n
  local ys = {}
  for i = 0, n do ys[i] = f(a + i * h) end
  local out = {}
  for i = 1, n - 1 do
    local y0, y1, y2 = ys[i - 1], ys[i], ys[i + 1]
    if finite(y0) and finite(y1) and finite(y2) then
      local kind
      if y1 > y0 and y1 >= y2 then kind = "max" elseif y1 < y0 and y1 <= y2 then kind = "min" end
      if kind then
        local lo, hi = a + (i - 1) * h, a + (i + 1) * h
        local x
        if kind == "max" then x = N.minimize(function(t) return -f(t) end, lo, hi)
        else x = N.minimize(f, lo, hi) end
        out[#out + 1] = { x = x, y = f(x), kind = kind }
      end
    end
  end
  return out
end

-- groesster bzw. kleinster Wert auf [a,b] einschliesslich der Raender
function N.argmax(f, a, b, n)
  local best = { x = a, y = f(a) }
  local yb = f(b)
  if yb > best.y then best = { x = b, y = yb } end
  for _, e in ipairs(N.extrema(f, a, b, n)) do
    if e.kind == "max" and e.y > best.y then best = { x = e.x, y = e.y } end
  end
  return best.x, best.y
end
function N.argmin(f, a, b, n)
  local x, y = N.argmax(function(t) return -f(t) end, a, b, n)
  return x, -y
end

-----------------------------------------------------------------------------
-- Ableitungen und Integrale
-----------------------------------------------------------------------------
local function step(x, h) return h or 1e-5 * math.max(1, abs(x)) end
function N.deriv(f, x, h)
  h = step(x, h)
  return (f(x - 2 * h) - 8 * f(x - h) + 8 * f(x + h) - f(x + 2 * h)) / (12 * h)
end
function N.deriv2(f, x, h)
  h = h or 1e-4 * math.max(1, abs(x))
  return (-f(x - 2 * h) + 16 * f(x - h) - 30 * f(x) + 16 * f(x + h) - f(x + 2 * h)) / (12 * h * h)
end

-- Wendepunkte: Vorzeichenwechsel der zweiten Ableitung
function N.inflections(f, a, b, n)
  local d2 = function(x) return N.deriv2(f, x) end
  local out = {}
  for _, x in ipairs(N.roots(d2, a, b, n or 200)) do out[#out + 1] = { x = x, y = f(x) } end
  return out
end

-- Schnittpunkte zweier Kurven
function N.intersections(f, g, a, b, n)
  local out = {}
  for _, x in ipairs(N.roots(function(t) return f(t) - g(t) end, a, b, n)) do
    out[#out + 1] = { x = x, y = f(x) }
  end
  return out
end

-- Halbwertsbreite um das groesste Maximum: x links, x rechts, Breite
function N.fwhm(f, a, b, n)
  local xm, ym = N.argmax(f, a, b, n)
  local half = ym / 2
  local g = function(x) return f(x) - half end
  local lo = N.roots(g, a, xm, n or 400)
  local hi = N.roots(g, xm, b, n or 400)
  local xl, xr = lo[#lo], hi[1]
  if not (xl and xr) then return nil end
  return xl, xr, xr - xl, xm, ym
end

-- adaptive Gauss-Kronrod-Integration (G7/K15)
local xk = { 0.991455371120812639, 0.949107912342758525, 0.864864423359769073,
  0.741531185599394440, 0.586087235467691130, 0.405845151377397167,
  0.207784955007898468, 0.0 }
local wk = { 0.022935322010529225, 0.063092092629978553, 0.104790010322250184,
  0.140653259715525919, 0.169004726639267903, 0.190350578064785410,
  0.204432940075298892, 0.209482141084727828 }
local wg = { 0.129484966168869693, 0.279705391489276668, 0.381830050505118945,
  0.417959183673469388 }
local function gk15(f, a, b)
  local c, h = 0.5 * (a + b), 0.5 * (b - a)
  local fc = f(c)
  local rk, rg = wk[8] * fc, wg[4] * fc
  for j = 1, 7 do
    local dx = h * xk[j]
    local s = f(c - dx) + f(c + dx)
    rk = rk + wk[j] * s
    if j % 2 == 0 then rg = rg + wg[j / 2] * s end
  end
  return rk * h, abs((rk - rg) * h)
end
function N.integrate(f, a, b, tol, depth)
  if a == b then return 0 end
  tol = tol or 1e-10
  local function rec(lo, hi, whole, err, d)
    if err <= tol * math.max(1, abs(whole)) or d <= 0 then return whole end
    local mid = 0.5 * (lo + hi)
    local l, el = gk15(f, lo, mid)
    local r, er = gk15(f, mid, hi)
    return rec(lo, mid, l, el, d - 1) + rec(mid, hi, r, er, d - 1)
  end
  local whole, err = gk15(f, a, b)
  return rec(a, b, whole, err, depth or 30)
end
-- Integral bis unendlich (Substitution x = a + t/(1-t))
function N.integrate_inf(f, a, tol)
  return N.integrate(function(t)
    if t >= 1 then return 0 end
    local u = 1 - t
    return f(a + t / u) / (u * u)
  end, 0, 1, tol)
end

function N.trapz(xs, ys)
  local s = 0
  for i = 2, #xs do s = s + 0.5 * (ys[i] + ys[i - 1]) * (xs[i] - xs[i - 1]) end
  return s
end

-----------------------------------------------------------------------------
-- Gewoehnliche Differentialgleichungen y' = F(t, y), y = Tabelle von Zahlen
-----------------------------------------------------------------------------
local function axpy(y, k, h)
  local r = {}
  for i = 1, #y do r[i] = y[i] + h * k[i] end
  return r
end
-- klassisches Runge-Kutta mit n Schritten; Rueckgabe: ts, ys
function N.rk4(F, t0, y0, t1, n)
  local h = (t1 - t0) / n
  local ts, ys = { t0 }, { y0 }
  local t, y = t0, y0
  for _ = 1, n do
    local k1 = F(t, y)
    local k2 = F(t + h / 2, axpy(y, k1, h / 2))
    local k3 = F(t + h / 2, axpy(y, k2, h / 2))
    local k4 = F(t + h, axpy(y, k3, h))
    local yn = {}
    for i = 1, #y do yn[i] = y[i] + h / 6 * (k1[i] + 2 * k2[i] + 2 * k3[i] + k4[i]) end
    t, y = t + h, yn
    ts[#ts + 1] = t; ys[#ys + 1] = y
  end
  return ts, ys
end

-- Dormand-Prince 5(4) mit Schrittweitensteuerung
-- opts: rtol, atol, h, hmax, maxsteps, stop(t,y) -> true beendet
local DP = {
  c = { 0, 1 / 5, 3 / 10, 4 / 5, 8 / 9, 1, 1 },
  a = { {}, { 1 / 5 }, { 3 / 40, 9 / 40 }, { 44 / 45, -56 / 15, 32 / 9 },
    { 19372 / 6561, -25360 / 2187, 64448 / 6561, -212 / 729 },
    { 9017 / 3168, -355 / 33, 46732 / 5247, 49 / 176, -5103 / 18656 },
    { 35 / 384, 0, 500 / 1113, 125 / 192, -2187 / 6784, 11 / 84 } },
  b = { 35 / 384, 0, 500 / 1113, 125 / 192, -2187 / 6784, 11 / 84, 0 },
  e = { 71 / 57600, 0, -71 / 16695, 71 / 1920, -17253 / 339200, 22 / 525, -1 / 40 },
}
function N.dopri(F, t0, y0, t1, opts)
  opts = opts or {}
  local rtol, atol = opts.rtol or 1e-9, opts.atol or 1e-12
  local dir = t1 >= t0 and 1 or -1
  local hmax = opts.hmax or abs(t1 - t0)
  local h = dir * (opts.h or abs(t1 - t0) / 100)
  local t, y = t0, y0
  local ts, ys = { t0 }, { y0 }
  local n = #y0
  for _ = 1, opts.maxsteps or 100000 do
    if (t1 - t) * dir <= 0 then break end
    if (t + h - t1) * dir > 0 then h = t1 - t end
    local k = {}
    for s = 1, 7 do
      local ys_ = {}
      for i = 1, n do
        local acc = y[i]
        for j = 1, s - 1 do acc = acc + h * DP.a[s][j] * k[j][i] end
        ys_[i] = acc
      end
      k[s] = F(t + DP.c[s] * h, ys_)
    end
    local yn, err = {}, 0
    for i = 1, n do
      local acc, ea = y[i], 0
      for s = 1, 7 do acc = acc + h * DP.b[s] * k[s][i]; ea = ea + h * DP.e[s] * k[s][i] end
      yn[i] = acc
      local sc = atol + rtol * math.max(abs(y[i]), abs(acc))
      err = math.max(err, abs(ea) / sc)
    end
    if err <= 1 or abs(h) < 1e-14 * math.max(1, abs(t)) then
      t, y = t + h, yn
      ts[#ts + 1] = t; ys[#ys + 1] = y
      if opts.stop and opts.stop(t, y) then break end
    end
    local fac = err > 0 and 0.9 * err ^ (-0.2) or 5
    fac = math.min(5, math.max(0.2, fac))
    h = h * fac
    if abs(h) > hmax then h = dir * hmax end
  end
  return ts, ys
end

-- symplektischer Leapfrog (Kick-Drift-Kick) fuer x'' = acc(x); x, v Tabellen
function N.leapfrog(acc, x0, v0, dt, n, every)
  every = every or 1
  local x, v = { table.unpack(x0) }, { table.unpack(v0) }
  local a = acc(x)
  local xs = { { table.unpack(x) } }
  for s = 1, n do
    for i = 1, #x do v[i] = v[i] + 0.5 * dt * a[i] end
    for i = 1, #x do x[i] = x[i] + dt * v[i] end
    a = acc(x)
    for i = 1, #x do v[i] = v[i] + 0.5 * dt * a[i] end
    if s % every == 0 then xs[#xs + 1] = { table.unpack(x) } end
  end
  return xs, x, v
end

-----------------------------------------------------------------------------
-- Interpolation
-----------------------------------------------------------------------------
local function locate(xs, x)
  local lo, hi = 1, #xs
  while hi - lo > 1 do
    local m = (lo + hi) // 2
    if xs[m] > x then hi = m else lo = m end
  end
  return lo
end
function N.linterp(xs, ys)
  return function(x)
    if x <= xs[1] then return ys[1] end
    if x >= xs[#xs] then return ys[#ys] end
    local i = locate(xs, x)
    local t = (x - xs[i]) / (xs[i + 1] - xs[i])
    return ys[i] + t * (ys[i + 1] - ys[i])
  end
end
-- natuerlicher kubischer Spline
function N.spline(xs, ys)
  local n = #xs
  if n < 3 then return N.linterp(xs, ys) end
  local y2, u = { [1] = 0 }, { [1] = 0 }
  for i = 2, n - 1 do
    local sig = (xs[i] - xs[i - 1]) / (xs[i + 1] - xs[i - 1])
    local p = sig * y2[i - 1] + 2
    y2[i] = (sig - 1) / p
    local d = (ys[i + 1] - ys[i]) / (xs[i + 1] - xs[i]) - (ys[i] - ys[i - 1]) / (xs[i] - xs[i - 1])
    u[i] = (6 * d / (xs[i + 1] - xs[i - 1]) - sig * u[i - 1]) / p
  end
  y2[n] = 0
  for k = n - 1, 1, -1 do y2[k] = y2[k] * y2[k + 1] + u[k] end
  return function(x)
    local i = locate(xs, math.min(math.max(x, xs[1]), xs[n]))
    if i >= n then i = n - 1 end
    local h = xs[i + 1] - xs[i]
    local a = (xs[i + 1] - x) / h
    local b = (x - xs[i]) / h
    return a * ys[i] + b * ys[i + 1] + ((a ^ 3 - a) * y2[i] + (b ^ 3 - b) * y2[i + 1]) * h * h / 6
  end
end

-----------------------------------------------------------------------------
-- Spezielle Funktionen
-----------------------------------------------------------------------------
-- erfc mit relativer Genauigkeit ~1e-7 (Numerical Recipes, Chebyshev)
function N.erfc(x)
  local z = abs(x)
  local t = 1 / (1 + 0.5 * z)
  local r = t * exp(-z * z - 1.26551223 + t * (1.00002368 + t * (0.37409196 + t * (0.09678418 +
    t * (-0.18628806 + t * (0.27886807 + t * (-1.13520398 + t * (1.48851587 +
    t * (-0.82215223 + t * 0.17087277)))))))))
  return x >= 0 and r or 2 - r
end
function N.erf(x)
  -- Reihe fuer kleine |x| (genauer als 1 - erfc)
  if abs(x) < 0.5 then
    local x2, term, s = x * x, x, x
    for k = 1, 30 do
      term = -term * x2 / k
      local add = term / (2 * k + 1)
      s = s + add
      if abs(add) < 1e-17 * abs(s) then break end
    end
    return 2 / sqrt(pi) * s
  end
  return 1 - N.erfc(x)
end

-- Lanczos-Gammafunktion
local lg = { 676.5203681218851, -1259.1392167224028, 771.32342877765313,
  -176.61502916214059, 12.507343278686905, -0.13857109526572012,
  9.9843695780195716e-6, 1.5056327351493116e-7 }
function N.gamma(x)
  if x < 0.5 then return pi / (math.sin(pi * x) * N.gamma(1 - x)) end
  x = x - 1
  local a = 0.99999999999980993
  local t = x + 7.5
  for i = 1, 8 do a = a + lg[i] / (x + i) end
  return sqrt(2 * pi) * t ^ (x + 0.5) * exp(-t) * a
end
function N.lgamma(x)
  if x < 0.5 then return log(pi / abs(math.sin(pi * x))) - N.lgamma(1 - x) end
  x = x - 1
  local a = 0.99999999999980993
  local t = x + 7.5
  for i = 1, 8 do a = a + lg[i] / (x + i) end
  return 0.5 * log(2 * pi) + (x + 0.5) * log(t) - t + log(a)
end

-- Bessel-Funktionen J_n(x), n ganz: grosse x nach Hankel, sonst Rueckwaertsrekursion
-- (Miller) mit J_0 + 2 (J_2 + J_4 + ...) = 1
function N.besselJ(n, x)
  local s = 1
  if n < 0 then n = -n; if n % 2 == 1 then s = -s end end
  if x < 0 then x = -x; if n % 2 == 1 then s = -s end end
  if x == 0 then return n == 0 and 1 or 0 end
  if x > 30 and x > n * n then
    local mu, P, Q, t = 4 * n * n, 1, 0, 1
    for k = 1, 40 do
      local u = t * (mu - (2 * k - 1) ^ 2) / (k * 8 * x)
      if abs(u) >= abs(t) or abs(u) < 1e-17 then break end
      t = u
      local r = k % 4
      if r == 1 then Q = Q + t elseif r == 2 then P = P - t elseif r == 3 then Q = Q - t else P = P + t end
    end
    local q = x - (n / 2 + 0.25) * pi
    return s * sqrt(2 / (pi * x)) * (P * math.cos(q) - Q * math.sin(q))
  end
  local m = floor(math.max(n, x) + 15 + 3 * math.max(n, x) ^ 0.5)
  m = m + m % 2
  local a, b, sum, r = 0, 1e-250, 0, 0        -- a = J_{k+1}, b = J_k
  for k = m, 1, -1 do
    if k == n then r = b end
    if k % 2 == 0 then sum = sum + 2 * b end
    a, b = b, 2 * k / x * b - a
    if abs(b) > 1e200 then a, b, sum, r = a * 1e-200, b * 1e-200, sum * 1e-200, r * 1e-200 end
  end
  if n == 0 then r = b end
  return s * r / (sum + b)
end
-- m-te positive Nullstelle von J_n
function N.besselJzero(n, m)
  local f = function(x) return N.besselJ(n, x) end
  local x = n == 0 and 1 or n + 1e-3
  local y, i = f(x), 0
  while true do
    local z = f(x + 0.5)
    if y * z <= 0 then
      i = i + 1
      if i == m then return N.brent(f, x, x + 0.5, 1e-13) end
    end
    x, y = x + 0.5, z
  end
end

-- Fresnel-Integrale C(x) = int_0^x cos(pi t^2/2) dt, S(x) ebenso mit sin
function N.fresnel(x)
  local ax = abs(x)
  local c, s
  if ax < 2 then                               -- Potenzreihe
    local q = pi / 2 * ax * ax
    local t = ax
    c, s = 0, 0
    for k = 0, 60 do
      local u = t / (2 * k + 1)
      local r = k % 4
      if r == 0 then c = c + u elseif r == 1 then s = s + u elseif r == 2 then c = c - u else s = s - u end
      if u < 1e-17 then break end
      t = t * q / (k + 1)
    end
  elseif ax > 1e7 then c, s = 0.5, 0.5
  else                                         -- C + i S = (1+i)/2 erf(z), Kettenbruch fuer erfc
    local re, im = 0, 0                         -- w = 1/(z + (1/2)/(z + 1/(z + ...))), z = sqrt(pi)/2 (1-i) x
    local z = sqrt(pi) / 2 * ax
    for k = 120, 1, -1 do
      local a, b = z + re, -z + im
      local d = a * a + b * b
      re, im = k / 2 * a / d, -k / 2 * b / d
    end
    local a, b = z + re, -z + im
    local d = a * a + b * b
    a, b = a / d / sqrt(pi), -b / d / sqrt(pi)
    local q = pi / 2 * ax * ax                  -- erfc = exp(i q) (a + i b)
    local er, ei = math.cos(q) * a - math.sin(q) * b, math.cos(q) * b + math.sin(q) * a
    er, ei = 1 - er, -ei
    c, s = (er - ei) / 2, (er + ei) / 2
  end
  if x < 0 then return -c, -s end
  return c, s
end

-- modifizierte Bessel-Funktionen (Abramowitz/Stegun 9.8.1-9.8.8)
function N.besselI0(x)
  local ax = abs(x)
  if ax < 3.75 then
    local y = (x / 3.75) ^ 2
    return 1 + y * (3.5156229 + y * (3.0899424 + y * (1.2067492 + y * (0.2659732 +
      y * (0.0360768 + y * 0.0045813)))))
  end
  local y = 3.75 / ax
  return exp(ax) / sqrt(ax) * (0.39894228 + y * (0.01328592 + y * (0.00225319 +
    y * (-0.00157565 + y * (0.00916281 + y * (-0.02057706 + y * (0.02635537 +
    y * (-0.01647633 + y * 0.00392377))))))))
end
function N.besselI1(x)
  local ax = abs(x)
  local r
  if ax < 3.75 then
    local y = (x / 3.75) ^ 2
    r = ax * (0.5 + y * (0.87890594 + y * (0.51498869 + y * (0.15084934 +
      y * (0.02658733 + y * (0.00301532 + y * 0.00032411))))))
  else
    local y = 3.75 / ax
    r = exp(ax) / sqrt(ax) * (0.39894228 + y * (-0.03988024 + y * (-0.00362018 +
      y * (0.00163801 + y * (-0.01031555 + y * (0.02282967 + y * (-0.02895312 +
      y * (0.01787654 - y * 0.00420059))))))))
  end
  return x < 0 and -r or r
end
function N.besselK0(x)
  if x <= 2 then
    local y = x * x / 4
    return -log(x / 2) * N.besselI0(x) + (-0.57721566 + y * (0.42278420 + y * (0.23069756 +
      y * (0.03488590 + y * (0.00262698 + y * (0.00010750 + y * 0.0000074))))))
  end
  local y = 2 / x
  return exp(-x) / sqrt(x) * (1.25331414 + y * (-0.07832358 + y * (0.02189568 +
    y * (-0.01062446 + y * (0.00587872 + y * (-0.00251540 + y * 0.00053208))))))
end
function N.besselK1(x)
  if x <= 2 then
    local y = x * x / 4
    return log(x / 2) * N.besselI1(x) + (1 / x) * (1 + y * (0.15443144 + y * (-0.67278579 +
      y * (-0.18156897 + y * (-0.01919402 + y * (-0.00110404 + y * (-0.00004686)))))))
  end
  local y = 2 / x
  return exp(-x) / sqrt(x) * (1.25331414 + y * (0.23498619 + y * (-0.03655620 +
    y * (0.01504268 + y * (-0.00780353 + y * (0.00325614 + y * (-0.00068245)))))))
end

-- Carlson-Integrale (fuer elliptische Integrale)
function N.RF(x, y, z)
  for _ = 1, 100 do
    local sx, sy, sz = sqrt(x), sqrt(y), sqrt(z)
    local l = sx * (sy + sz) + sy * sz
    x, y, z = (x + l) / 4, (y + l) / 4, (z + l) / 4
    local m = (x + y + z) / 3
    local dx, dy, dz = 1 - x / m, 1 - y / m, 1 - z / m
    if math.max(abs(dx), abs(dy), abs(dz)) < 1e-4 then
      local e2, e3 = dx * dy - dz * dz, dx * dy * dz
      return (1 - e2 / 10 + e3 / 14 + e2 * e2 / 24 - 3 * e2 * e3 / 44) / sqrt(m)
    end
  end
end
function N.RD(x, y, z)
  local s, fac = 0, 1
  for _ = 1, 100 do
    local sx, sy, sz = sqrt(x), sqrt(y), sqrt(z)
    local l = sx * (sy + sz) + sy * sz
    s = s + fac / (sz * (z + l))
    fac = fac / 4
    x, y, z = (x + l) / 4, (y + l) / 4, (z + l) / 4
    local m = (x + y + 3 * z) / 5
    local dx, dy, dz = 1 - x / m, 1 - y / m, 1 - z / m
    if math.max(abs(dx), abs(dy), abs(dz)) < 1e-4 then
      local ea, eb = dx * dy, dz * dz
      local ec, ed, ee = ea - eb, ea - 6 * eb, ea - 6 * eb + 2 * (ea - eb)
      return 3 * s + fac * (1 + ed * (-3 / 14 + 9 / 88 * ed - 9 / 52 * dz * ee) +
        dz * (ee / 6 + dz * (-9 / 22 * ec + dz * 3 / 26 * ea))) / (m * sqrt(m))
    end
  end
end
-- RJ ueber die Gauss-Quadratur der Definition (robust auch fuer p < 0 nicht noetig)
function N.RJ(x, y, z, p)
  -- 3/2 * Int_0^inf dt / ((t+p) sqrt((t+x)(t+y)(t+z)))
  return 1.5 * N.integrate_inf(function(t)
    return 1 / ((t + p) * sqrt((t + x) * (t + y) * (t + z)))
  end, 0, 1e-12)
end
-- vollstaendige elliptische Integrale mit Parameter m = k^2
function N.ellipK(m) return N.RF(0, 1 - m, 1) end
function N.ellipE(m) return N.RF(0, 1 - m, 1) - m / 3 * N.RD(0, 1 - m, 1) end
-- Pi(n|m) = Int_0^{pi/2} dphi / ((1 - n sin^2) sqrt(1 - m sin^2))
function N.ellipPi(n, m) return N.RF(0, 1 - m, 1) + n / 3 * N.RJ(0, 1 - m, 1, 1 - n) end

-- Faddeeva-Funktion w(z) nach Humlicek (1982, W4), Re und Im
local function humlicek(x, y)
  local t = { y, -x } -- t = y - i x
  local s = abs(x) + y
  local function cmul(a, b) return { a[1] * b[1] - a[2] * b[2], a[1] * b[2] + a[2] * b[1] } end
  local function cdiv(a, b)
    local d = b[1] * b[1] + b[2] * b[2]
    return { (a[1] * b[1] + a[2] * b[2]) / d, (a[2] * b[1] - a[1] * b[2]) / d }
  end
  local function cadd(a, b) return { a[1] + b[1], a[2] + b[2] } end
  local function cs(c, a) return { c * a[1], c * a[2] } end
  local w
  if s >= 15 then
    w = cdiv(cs(0.5641896, t), cadd({ 0.5, 0 }, cmul(t, t)))
  elseif s >= 5.5 then
    local u = cmul(t, t)
    w = cdiv(cmul(t, cadd({ 1.410474, 0 }, cs(0.5641896, u))),
      cadd({ 0.75, 0 }, cmul(u, cadd({ 3, 0 }, u))))
  elseif y >= 0.195 * abs(x) - 0.176 then
    local num = cadd({ 16.4955, 0 }, cmul(t, cadd({ 20.20933, 0 }, cmul(t, cadd({ 11.96482, 0 },
      cmul(t, cadd({ 3.778987, 0 }, cs(0.5642236, t))))))))
    local den = cadd({ 16.4955, 0 }, cmul(t, cadd({ 38.82363, 0 }, cmul(t, cadd({ 39.27121, 0 },
      cmul(t, cadd({ 21.69274, 0 }, cmul(t, cadd({ 6.699398, 0 }, t)))))))))
    w = cdiv(num, den)
  else
    local u = cmul(t, t)
    local ex = { exp(u[1]) * math.cos(u[2]), exp(u[1]) * math.sin(u[2]) }
    local num = cmul(t, cadd({ 36183.31, 0 }, cs(-1, cmul(u, cadd({ 3321.9905, 0 },
      cs(-1, cmul(u, cadd({ 1540.787, 0 }, cs(-1, cmul(u, cadd({ 219.0313, 0 },
      cs(-1, cmul(u, cadd({ 35.76683, 0 }, cs(-1, cmul(u, cadd({ 1.320522, 0 },
      cs(-0.56419, u))))))))))))))))))
    local den = cadd({ 32066.6, 0 }, cs(-1, cmul(u, cadd({ 24322.84, 0 },
      cs(-1, cmul(u, cadd({ 9022.228, 0 }, cs(-1, cmul(u, cadd({ 2186.181, 0 },
      cs(-1, cmul(u, cadd({ 364.2191, 0 }, cs(-1, cmul(u, cadd({ 61.57037, 0 },
      cs(-1, cmul(u, cadd({ 1.841439, 0 }, cs(-1, u))))))))))))))))))))
    w = cadd(ex, cs(-1, cdiv(num, den)))
  end
  return w[1], w[2]
end
N.faddeeva = humlicek
-- Voigt-Profil (Flaeche 1): Gauss-Breite sigma, Lorentz-Halbwertsbreite gamma (HWHM)
function N.voigt(x, sigma, gamma)
  if sigma <= 0 then return gamma / (pi * (x * x + gamma * gamma)) end
  if gamma <= 0 then return exp(-x * x / (2 * sigma * sigma)) / (sigma * sqrt(2 * pi)) end
  local s2 = sigma * sqrt(2)
  local re = humlicek(x / s2, gamma / s2)
  return re / (sigma * sqrt(2 * pi))
end
function N.gauss(x, sigma) return exp(-x * x / (2 * sigma * sigma)) / (sigma * sqrt(2 * pi)) end
function N.lorentz(x, gamma) return gamma / (pi * (x * x + gamma * gamma)) end

-- Lambert-W, Hauptzweig (x >= -1/e)
function N.lambertW(x)
  local em = -1 / exp(1)
  if x < em - 1e-15 then return nil end
  if x <= em + 1e-15 then return -1 end
  local w
  if x < -0.32 then w = -1 + sqrt(2 * (1 + exp(1) * x))
  elseif x < 3 then w = log(1 + x)
  else w = log(x) - log(log(x)) end
  for _ = 1, 60 do
    local ew = exp(w)
    local f = w * ew - x
    local d = ew * (w + 1) - (w + 2) * f / (2 * w + 2)
    local wn = w - f / d
    if abs(wn - w) < 1e-15 * (1 + abs(wn)) then return wn end
    w = wn
  end
  return w
end

-----------------------------------------------------------------------------
-- Zufallszahlen mit festem Startwert (gleich in jeder TeX-Version)
-----------------------------------------------------------------------------
-- 32-Bit-Generator "mulberry32"; nur Ganzzahlarithmetik (Lua 5.3/5.4)
function N.rng(seed)
  local state = floor(tonumber(seed) or 1) & 0xffffffff
  local R = {}
  function R.uint()
    state = (state + 0x6D2B79F5) & 0xffffffff
    local t = state
    t = ((t ~ (t >> 15)) * (t | 1)) & 0xffffffff
    t = (t ~ (t + (((t ~ (t >> 7)) * (t | 61)) & 0xffffffff))) & 0xffffffff
    return (t ~ (t >> 14)) & 0xffffffff
  end
  function R.uniform(a, b)
    local u = (R.uint() + 0.5) / 4294967296
    if a then return a + (b - a) * u end
    return u
  end
  local spare
  function R.normal(mu, sigma)
    local z
    if spare then z, spare = spare, nil
    else
      local u1, u2 = R.uniform(), R.uniform()
      local r = sqrt(-2 * log(u1))
      z, spare = r * math.cos(2 * pi * u2), r * math.sin(2 * pi * u2)
    end
    return (mu or 0) + (sigma or 1) * z
  end
  function R.int(a, b) return a + floor(R.uniform() * (b - a + 1)) end
  return R
end

-----------------------------------------------------------------------------
-- Ausgleichsrechnung
-----------------------------------------------------------------------------
-- Gerade y = a + b x (gewichtet, falls sig gegeben): a, b, sa, sb, chi2, r
function N.linfit(xs, ys, sig)
  local S, Sx, Sy, Sxx, Sxy = 0, 0, 0, 0, 0
  for i = 1, #xs do
    local w = sig and sig[i] and sig[i] > 0 and 1 / (sig[i] * sig[i]) or 1
    S = S + w; Sx = Sx + w * xs[i]; Sy = Sy + w * ys[i]
    Sxx = Sxx + w * xs[i] * xs[i]; Sxy = Sxy + w * xs[i] * ys[i]
  end
  local D = S * Sxx - Sx * Sx
  local a = (Sxx * Sy - Sx * Sxy) / D
  local b = (S * Sxy - Sx * Sy) / D
  local chi2 = 0
  local my = Sy / S
  local sst = 0
  for i = 1, #xs do
    local w = sig and sig[i] and sig[i] > 0 and 1 / (sig[i] * sig[i]) or 1
    local r = ys[i] - a - b * xs[i]
    chi2 = chi2 + w * r * r
    sst = sst + w * (ys[i] - my) ^ 2
  end
  local sa, sb = sqrt(Sxx / D), sqrt(S / D)
  if not sig then
    -- ohne Fehlerangaben: Streuung aus den Residuen schaetzen
    local s2 = #xs > 2 and chi2 / (#xs - 2) or 0
    sa, sb = sa * sqrt(s2), sb * sqrt(s2)
  end
  local r2 = sst > 0 and 1 - chi2 / sst or 1
  return { a = a, b = b, sa = sa, sb = sb, chi2 = chi2, dof = #xs - 2, r2 = r2 }
end

-- lineares Gleichungssystem A x = b (Gauss mit Spaltenpivot), A n x n
local function solve(A, b)
  local n = #b
  local M = {}
  for i = 1, n do M[i] = { table.unpack(A[i]) }; M[i][n + 1] = b[i] end
  for c = 1, n do
    local p = c
    for r = c + 1, n do if abs(M[r][c]) > abs(M[p][c]) then p = r end end
    if M[p][c] == 0 then return nil end
    M[c], M[p] = M[p], M[c]
    for r = c + 1, n do
      local f = M[r][c] / M[c][c]
      for k = c, n + 1 do M[r][k] = M[r][k] - f * M[c][k] end
    end
  end
  local x = {}
  for i = n, 1, -1 do
    local s = M[i][n + 1]
    for k = i + 1, n do s = s - M[i][k] * x[k] end
    x[i] = s / M[i][i]
  end
  return x
end
N.solve = solve
local function inverse(A)
  local n = #A
  local inv = {}
  for i = 1, n do inv[i] = {} end
  for j = 1, n do
    local e = {}
    for i = 1, n do e[i] = (i == j) and 1 or 0 end
    local col = solve(A, e)
    if not col then return nil end
    for i = 1, n do inv[i][j] = col[i] end
  end
  return inv
end

-- Levenberg-Marquardt: f(x, p) Modell, p0 Startwerte (Tabelle)
-- Rueckgabe: { p = Parameter, sp = Fehler, chi2, dof, redchi2, cov, iter, converged }
function N.lmfit(f, xs, ys, sig, p0, opts)
  opts = opts or {}
  local np, n = #p0, #xs
  local p = { table.unpack(p0) }
  local w = {}
  for i = 1, n do w[i] = sig and sig[i] and sig[i] > 0 and 1 / (sig[i] * sig[i]) or 1 end
  local function chi2of(q)
    local s = 0
    for i = 1, n do
      local r = ys[i] - f(xs[i], q)
      if not finite(r) then return huge end
      s = s + w[i] * r * r
    end
    return s
  end
  local function jac(q)
    local J = {}
    for k = 1, np do
      local h = 1e-6 * math.max(abs(q[k]), opts.hfloor or 1e-8)
      local qp, qm = { table.unpack(q) }, { table.unpack(q) }
      qp[k], qm[k] = q[k] + h, q[k] - h
      for i = 1, n do
        J[i] = J[i] or {}
        J[i][k] = (f(xs[i], qp) - f(xs[i], qm)) / (2 * h)
      end
    end
    return J
  end
  local lambda = opts.lambda or 1e-3
  local chi2 = chi2of(p)
  local converged, it = false, 0
  for iter = 1, opts.maxit or 200 do
    it = iter
    local J = jac(p)
    local A, g = {}, {}
    for a = 1, np do
      A[a] = {}
      g[a] = 0
      for i = 1, n do g[a] = g[a] + w[i] * J[i][a] * (ys[i] - f(xs[i], p)) end
      for b = 1, np do
        local s = 0
        for i = 1, n do s = s + w[i] * J[i][a] * J[i][b] end
        A[a][b] = s
      end
    end
    local improved = false
    for _ = 1, 30 do
      local B = {}
      for a = 1, np do B[a] = { table.unpack(A[a]) }; B[a][a] = A[a][a] * (1 + lambda) end
      local dp = solve(B, g)
      if not dp then lambda = lambda * 10
      else
        local q = {}
        for a = 1, np do q[a] = p[a] + dp[a] end
        local c2 = chi2of(q)
        if c2 < chi2 then
          local rel = (chi2 - c2) / math.max(chi2, 1e-300)
          p, chi2 = q, c2
          lambda = math.max(lambda / 10, 1e-12)
          improved = true
          if rel < (opts.tol or 1e-10) then converged = true end
          break
        end
        lambda = lambda * 10
      end
    end
    if converged or not improved then converged = true; break end
  end
  -- Kovarianz aus J^T W J
  local J = jac(p)
  local A = {}
  for a = 1, np do
    A[a] = {}
    for b = 1, np do
      local s = 0
      for i = 1, n do s = s + w[i] * J[i][a] * J[i][b] end
      A[a][b] = s
    end
  end
  local cov = inverse(A)
  local dof = n - np
  local red = dof > 0 and chi2 / dof or 0
  local sp = {}
  for a = 1, np do
    local v = cov and cov[a][a] or 0
    if not sig then v = v * red end -- ohne Fehlerangaben: Streuung aus Residuen
    sp[a] = sqrt(math.max(v, 0))
  end
  return { p = p, sp = sp, chi2 = chi2, dof = dof, redchi2 = red, cov = cov,
    iter = it, converged = converged }
end

return N
