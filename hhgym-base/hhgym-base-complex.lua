-- hhgym-base-complex.lua -- komplexe Zahlen fuer die hhgym-tex-Pakete
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Eine komplexe Zahl ist eine Tabelle {re, im}.
--   local Z = require('hhgym-base-complex')
--   Z.new(a, b), Z.add, Z.sub, Z.mul, Z.div (nil bei Division durch 0),
--   Z.conj, Z.scale(s, z), Z.abs, Z.abs2, Z.arg, Z.expi(t), Z.exp, Z.log, Z.sqrt
--   Z.num(a, b): Zahl mit Rechenzeichen (+ - * / ^, auch mit reellen Zahlen)
--   Z.env: Umgebung fuer Formeln wie 'z^2 + c' (i, exp, log, sin, ...)
local Z = {}
local sqrt, exp, log, sin, cos, atan, floor = math.sqrt, math.exp, math.log, math.sin, math.cos, math.atan, math.floor
local function cosh(x) return (exp(x) + exp(-x)) / 2 end
local function sinh(x) return (exp(x) - exp(-x)) / 2 end

function Z.new(a, b) return { a, b or 0 } end
function Z.add(a, b) return { a[1] + b[1], a[2] + b[2] } end
function Z.sub(a, b) return { a[1] - b[1], a[2] - b[2] } end
function Z.mul(a, b) return { a[1] * b[1] - a[2] * b[2], a[1] * b[2] + a[2] * b[1] } end
function Z.div(a, b)
  local d = b[1] * b[1] + b[2] * b[2]
  if d == 0 then return nil end
  return { (a[1] * b[1] + a[2] * b[2]) / d, (a[2] * b[1] - a[1] * b[2]) / d }
end
function Z.conj(a) return { a[1], -a[2] } end
function Z.scale(s, a) return { s * a[1], s * a[2] } end
function Z.abs2(a) return a[1] * a[1] + a[2] * a[2] end
function Z.abs(a) return sqrt(a[1] * a[1] + a[2] * a[2]) end
function Z.arg(a) return atan(a[2], a[1]) end
function Z.expi(t) return { cos(t), sin(t) } end
function Z.exp(a) local e = exp(a[1]) return { e * cos(a[2]), e * sin(a[2]) } end
function Z.log(a) return { 0.5 * log(a[1] * a[1] + a[2] * a[2]), atan(a[2], a[1]) } end
-- Hauptwert der Wurzel
function Z.sqrt(a)
  local m = sqrt(a[1] * a[1] + a[2] * a[2])
  local re = sqrt(math.max(0, (m + a[1]) / 2))
  local im = sqrt(math.max(0, (m - a[1]) / 2))
  if a[2] < 0 then im = -im end
  return { re, im }
end

-- Zahlen mit Rechenzeichen (fuer Formeln der Nutzer)
local Cx = {}
Cx.__index = Cx
local function num(a, b) return setmetatable({ a, b or 0 }, Cx) end
local function to(v) if type(v) == "number" then return num(v, 0) end return v end
Z.num, Z.tonum = num, to
Cx.__add = function(p, q) p, q = to(p), to(q) return num(p[1] + q[1], p[2] + q[2]) end
Cx.__sub = function(p, q) p, q = to(p), to(q) return num(p[1] - q[1], p[2] - q[2]) end
Cx.__unm = function(p) return num(-p[1], -p[2]) end
Cx.__mul = function(p, q)
  p, q = to(p), to(q)
  return num(p[1] * q[1] - p[2] * q[2], p[1] * q[2] + p[2] * q[1])
end
Cx.__div = function(p, q)
  p, q = to(p), to(q)
  local d = q[1] * q[1] + q[2] * q[2]
  if d == 0 then return num(1e300, 0) end
  return num((p[1] * q[1] + p[2] * q[2]) / d, (p[2] * q[1] - p[1] * q[2]) / d)
end
local function cexp(z) z = to(z) local e = exp(z[1]) return num(e * cos(z[2]), e * sin(z[2])) end
local function clog(z) z = to(z) return num(0.5 * log(z[1] * z[1] + z[2] * z[2]), atan(z[2], z[1])) end
Cx.__pow = function(p, q)
  p = to(p)
  if type(q) == "number" and q == floor(q) and q >= 0 and q <= 64 then
    local r = num(1, 0)
    for _ = 1, q do r = r * p end
    return r
  end
  if p[1] == 0 and p[2] == 0 then return num(0, 0) end
  return cexp(clog(p) * q)
end
Z.cexp, Z.clog = cexp, clog

-- Umgebung fuer Formeln: z^2 + c, exp(i*z), sqrt(z), conj(z), abs(z), re(z), im(z)
Z.env = setmetatable({
  i = num(0, 1), exp = cexp, log = clog,
  sin = function(z) z = to(z) return num(sin(z[1]) * cosh(z[2]), cos(z[1]) * sinh(z[2])) end,
  cos = function(z) z = to(z) return num(cos(z[1]) * cosh(z[2]), -sin(z[1]) * sinh(z[2])) end,
  sqrt = function(z) return to(z) ^ 0.5 end,
  conj = function(z) z = to(z) return num(z[1], -z[2]) end,
  abs = function(z) z = to(z) return num(sqrt(z[1] * z[1] + z[2] * z[2]), 0) end,
  re = function(z) return num(to(z)[1], 0) end,
  im = function(z) return num(to(z)[2], 0) end,
  pi = math.pi,
}, { __index = math })

return Z
