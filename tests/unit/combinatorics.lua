local T = ...
local C = T.load("combinatorics")
T.eq(C.factorial(0), "1") T.eq(C.factorial(5), "120") T.eq(C.factorial(30), "265252859812191058636308480000000")
T.eq(C.binomial(49, 6), "13983816") T.eq(C.binomial(100, 50), "100891344545564193334812497256") T.eq(C.binomial(3, 5), "0")
T.eq(C.power(2, 100), "1267650600228229401496703205376") T.eq(C.falling(10, 3), "720")
T.eq(C.arrangements { 3, 2, 1 }, "60") T.eq(C.product { 6, 6, 2 }, "72")
T.eq(C.count(4, 2, true, true), "16") T.eq(C.count(4, 2, true, false), "12")
T.eq(C.count(4, 2, false, true), "10") T.eq(C.count(4, 2, false, false), "6")
T.near(C.factorial(20):number(), 2432902008176640000)
for _, o in ipairs { true, false } do for _, r in ipairs { true, false } do
  T.eq(#C.list({ "a", "b", "c", "d" }, 3, o, r), C.count(4, 3, o, r), "Zahl der Listen")
end end
T.eq(select(2, C.list({ 1, 2, 3 }, 3, true, true, 5)), "true", "abgeschnitten")
for n = 1, 12 do -- Pascal
  T.near(C.binomial(n, 4):number(), C.binomial(n - 1, 4):number() + C.binomial(n - 1, 3):number())
end
T.fails(function() return C.factorial(-1) end)
