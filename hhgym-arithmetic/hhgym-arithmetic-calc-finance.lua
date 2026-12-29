-- hhgym-arithmetic-calc-finance.lua -- Zinsen, Zinseszins, Sparplan, Tilgungsplan
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local F = require('hhgym-arithmetic-calc-finance')
-- Geldbetraege sind ganze Zahlen in Cent, p ist ein Bruch (hhgym-cas-rational) in Prozent. Zinsen werden wie bei Banken
-- jedes Jahr auf Cent gerundet.
--   F.interest(c, p)                 Jahreszinsen von c
--   F.growth(c, p, n, simple)        { { year, start, interest, last }, .. };  simple: Zinsen werden nicht mitverzinst
--   F.savings(d, p, n, c, late)      { { year, start, deposit, interest, last }, .. }: Rate d zu Beginn jedes Jahres
--                                    (late: am Ende), Startkapital c
--   F.repayment(c, p, o)             { { year, start, interest, repay, pay, last }, .. };  nil, Fehlertext
--       o.pay  feste Jahresrate (Annuitaet);  o.years  Laufzeit, die Annuitaet wird berechnet;
--       o.repay  feste Tilgung;  o.constant mit o.years: gleich hohe Tilgung
--   F.solve(kind, v)                 fehlende Groesse als Lua-Zahl
--       "simple": K, p, t (Jahre), Z;   "compound": K, p, n, E
--   F.effective(p, m)                effektiver Jahreszins bei m Zinsterminen im Jahr
local F = {}
local Q = require("hhgym-cas-rational")
local function round(a, b) return (2 * a + b) // (2 * b) end      -- a / b, ab 5 aufwaerts; a, b > 0
function F.interest(c, p)
  if Q.exact(p) and c * p.n < 1e17 then return round(c * p.n, 100 * p.d) end
  return math.floor(c * Q.value(p) / 100 + 0.5)
end
function F.growth(c, p, n, simple)
  local T, first = {}, F.interest(c, p)
  for y = 1, n do
    local z = simple and first or F.interest(c, p)
    T[y] = { year = y, start = c, interest = z, last = c + z }
    c = c + z
  end
  return T
end
function F.savings(d, p, n, c, late)
  local T = {}
  c = c or 0
  for y = 1, n do
    local z = F.interest(late and c or c + d, p)
    T[y] = { year = y, start = c, deposit = d, interest = z, last = c + d + z }
    c = c + d + z
  end
  return T
end
function F.repayment(c, p, o)
  local T, pay, repay = {}, o.pay, o.repay
  if o.years and o.years < 1 then return nil, "die Laufzeit muss mindestens ein Jahr sein" end
  if o.years and o.constant then repay = -(-c // o.years)
  elseif o.years then
    local q = 1 + Q.value(p) / 100
    pay = math.ceil((q == 1 and c / o.years or c * q ^ o.years * (q - 1) / (q ^ o.years - 1)) - 1e-6)
  end
  if not repay and (not pay or pay <= F.interest(c, p)) then return nil, "die Rate deckt nicht einmal die Zinsen des ersten Jahres" end
  if repay and repay <= 0 then return nil, "die Tilgung muss positiv sein" end
  while c > 0 do
    if #T >= 60 then return nil, "der Tilgungsplan hat mehr als 60 Jahre" end
    local z = F.interest(c, p)
    local r = math.min(c, repay or pay - z)
    if o.years and #T + 1 == o.years then r = c end
    T[#T + 1] = { year = #T + 1, start = c, interest = z, repay = r, pay = z + r, last = c - r }
    c = c - r
  end
  return T
end
function F.solve(kind, v)
  if kind == "simple" then
    if not v.Z then return "Z", v.K * v.p / 100 * v.t end
    if not v.K then return "K", v.Z * 100 / (v.p * v.t) end
    if not v.p then return "p", v.Z * 100 / (v.K * v.t) end
    return "t", v.Z * 100 / (v.K * v.p)
  end
  if not v.E then return "E", v.K * (1 + v.p / 100) ^ v.n end
  if not v.K then return "K", v.E / (1 + v.p / 100) ^ v.n end
  if not v.p then return "p", 100 * ((v.E / v.K) ^ (1 / v.n) - 1) end
  return "n", math.log(v.E / v.K) / math.log(1 + v.p / 100)
end
function F.effective(p, m) return 100 * ((1 + p / 100 / m) ^ m - 1) end
return F
