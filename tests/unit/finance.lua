local T = ...
local F, Q = T.load("hhgym-arithmetic-calc-finance"), T.load("rational")
T.eq(F.interest(100000, Q.new(3)), 3000) T.eq(F.interest(50, Q.new(1)), 1) T.eq(F.interest(49, Q.new(1)), 0) T.eq(F.interest(120000, Q.new(5, 2)), 3000)
-- Zinseszins: mit Rundung nahe an der Formel; einfache Zinsen genau
for _, p in ipairs { Q.new(1, 2), Q.new(3), Q.new(7) } do
  local L = F.growth(1000000, p, 20)
  T.near(L[20].last, 1000000 * (1 + Q.value(p) / 100) ^ 20, 1e-4) T.eq(#L, 20)
  T.eq(F.growth(1000000, p, 20, true)[20].last, 1000000 + 20 * F.interest(1000000, p))
  -- Sparplan gegen die Summenformel, vor- und nachschuessig
  local q = 1 + Q.value(p) / 100
  T.near(F.savings(50000, p, 10)[10].last, 50000 * q * (q ^ 10 - 1) / (q - 1), 1e-4) T.near(F.savings(50000, p, 10, 0, true)[10].last, 50000 * (q ^ 10 - 1) / (q - 1), 1e-4)
  -- Tilgung: Summe = Kredit, Rest 0, Rate = Zinsen + Tilgung
  for _, o in ipairs { { years = 7 }, { years = 7, constant = true }, { pay = 150000 }, { repay = 90000 } } do
    local R = F.repayment(1000000, p, o)
    local s = 0
    for i, r in ipairs(R) do s = s + r.repay T.eq(r.pay, r.interest + r.repay) T.eq(r.interest, F.interest(r.start, p)) if i > 1 then T.eq(r.start, R[i - 1].last) end end
    T.eq(s, 1000000) T.eq(R[#R].last, 0) if o.years then T.eq(#R, 7) end
    if not o.constant and o.years then T.ok(math.abs(R[7].pay - R[1].pay) < 20) end
  end
end
T.eq(F.repayment(1000000, Q.new(0), { years = 4 })[1].repay, 250000) T.eq(F.repayment(1000000, Q.new(5), { pay = 50000 }), nil) T.eq(F.repayment(1000000, Q.new(5), { pay = 50100 }), nil)
-- jede fehlende Groesse kommt wieder heraus
for _, c in ipairs { { "simple", { K = 800, p = 3, t = 0.25 }, "Z" }, { "compound", { K = 800, p = 3, n = 7 }, "E" } } do
  local v = c[2]
  local _, x = F.solve(c[1], v) v[c[3]] = x
  for _, k in ipairs { "K", "p", "t", "n" } do if v[k] then local w = v[k] v[k] = nil local name, y = F.solve(c[1], v) T.eq(name, k) T.near(y, w, 1e-9) v[k] = w end end
end
T.near(F.effective(6, 12), 6.16778118644995, 1e-12) T.near(F.effective(5, 1), 5, 1e-12)
