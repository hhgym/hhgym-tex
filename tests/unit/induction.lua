local T = ...
local I, E = T.load("hhgym-logic-calc-induction"), T.load("expression")
-- richtige Behauptungen: Anfang, Schluss und die Zahlen dazwischen
local good = {
  { "sum(k^2, k=1..n) = n(n+1)(2n+1)/6" }, { "sum(k^3, k=1..n) = n^2(n+1)^2/4" }, { "sum(2k-1, k=1..n) = n^2" }, { "sum(k, k=0..n-1) = n(n-1)/2" },
  { "sum(q^k, k=0..n) = (q^(n+1)-1)/(q-1)" }, { "sum(1/(k(k+1)), k=1..n) = n/(n+1)" }, { "prod(1+1/k, k=1..n) = n+1" }, { "sum(k*k!, k=1..n) = (n+1)!-1" },
  { "a(n) = 2^n-1", { recursion = "2a+1", value = "1" } }, { "a_n = n^2", { recursion = "a+2n+1", value = "1" } },
  { "6 | n^3-n" }, { "6 | 7^n-1" }, { "9 | 4^n+15n-1" }, { "7 | 3^(2n+1)+2^(n+2)", { start = 0 } }, { "5 \\mid n^5-n" }, { "3 | n^3+2n" }, { "2 | n^2+n" }, { "4 | n^2(n+1)^2" },
  { "2^n > n^2", { start = 5 } }, { "n^2 < 2^n", { start = 5 } }, { "n! > 2^n", { start = 4 } }, { "2^n >= n+1", { start = 0 } }, { "3^n > n^3", { start = 4 } },
  { "(1+x)^n >= 1+n*x", { condition = "x>=-1" } }, { "sum(1/k^2, k=1..n) <= 2-1/n" },
}
for _, g in ipairs(good) do
  local c, err = I.read(g[1], g[2] or {})
  T.ok(c, g[1] .. ": " .. tostring(err))
  if c then
    local b = I.base(c)
    T.ok(b and b.ok, g[1] .. ": Anfang")
    T.eq(I.wrong(c, 6), nil)
    local L, _, ok, msg = I.step(c)
    T.ok(ok, g[1] .. ": " .. tostring(msg))
  end
end
-- falsche Behauptungen: Anfang oder Schluss faellt auf
for _, g in ipairs { { "sum(k, k=1..n) = n(n+1)/3" }, { "sum(k, k=1..n) = n(n+1)/2+1" }, { "4 | n^3-n", { start = 1 } }, { "2^n > n^2" }, { "sum(k^2, k=1..n) = n^2" }, { "7 | 7^n+1" },
  { "a(n) = 2^n", { recursion = "2a+1", value = "2" } }, { "n! > 3^n", { start = 5 } } } do
  local c = I.read(g[1], g[2] or {})
  local b = I.base(c)
  local _, _, ok = I.step(c)
  T.ok(not (b.ok and ok), g[1] .. " ist falsch")
  T.ok(I.wrong(c, 6), g[1] .. ": Gegenbeispiel")
end
T.eq(I.wrong(I.read("2^n > n^2", {}), 8), 2)
local c = I.read("sum(k^2, k=1..n) = n(n+1)(2n+1)/6", {})
T.eq(I.tex(c, "right", "next"), "\\frac{(n+1)(n+2)(2n+3)}{6}") T.eq(I.tex(c, "right", 1), "\\frac{1\\cdot 2\\cdot 3}{6}") T.eq(I.tex(c, "left", "next"), "\\sum\\limits_{k=1}^{n+1}k^{2}")
local L = I.step(c)
T.eq(#L, 4) T.eq(L[2].ia, true) T.eq(L[3].tex, "\\frac{2n^{3}+9n^{2}+13n+6}{6}")
for _, s in ipairs { "sum(k, k=1..n)", "n+1=2", "0 | n", "sum(k)=n", "a(n)=2" } do T.eq(I.read(s, {}), nil) end
