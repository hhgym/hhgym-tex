local T = ...
local St = T.load("steps")
local W, S, E, U = T.load("solution"), T.load("equation"), T.load("expression"), T.load("inequality")
local function way(src, soll, method, o)
  local L, err = W.equation(src, "x", o, method)
  T.eq(L and St.text(L) or err, soll, src)
end
way("3x-2=7", "3x-2=7 | +2 ; <=> 3x=9 | {:}\\,3")
way("x^2=5x-6", "x^{2}=5x-6 | +6-5x ; <=> x^{2}-5x+6=0 ; <=> (x-3)(x-2)=0 ; [Satz vom Nullprodukt:] <=> x-3=0\\;\\lor\\;x-2=0")
way("x^2+2x+5=0", "x^{2}+2x+5=0 | -5 ; <=> x^{2}+2x=-5 | +1^{2} ; [Quadratische Ergänzung:] <=> x^{2}+2x+1^{2}=-5+1 ; [Binomische Formel:] <=> \\left(x+1\\right)^{2}=-4 (-4<0)", "square")
way("e^(2x+1)=5", "\\mathrm{e}^{2x+1}=5 | \\ln ; <=> 2x+1=\\ln(5) | -1 ; <=> 2x=\\ln(5)-1 | {:}\\,2")
T.eq(St.split("\\left|x\\right|\\leq 2"), "\\left|x\\right|") T.eq(St.split("\\frac{a=b}{2}"), nil) T.eq(select(2, St.split("x_{1,2}=3")), "=3")
T.ok(St.tex({ { s = "x=1" } }):find("alignat*", 1, true)) T.ok(St.tex({ { s = "x=1" } }, true):find("alignedat", 1, true)) T.eq(St.chain({ "a=b", "c=d" }), nil)
T.ok(W.equation("sqrt(x+3)=x-3", "x").oneway) T.ok(not W.equation("sqrt(x)=2", "x").oneway)
T.eq(W.equation("2x+1=3", "x", {}, "pq"), nil) T.eq(W.equation("x^2-3=0", "x", {}, "factor"), nil) T.eq(W.equation("x^2=1", "x", {}, "normal"), nil) T.eq(W.equation("x^2=1", "x", {}, "raten"), nil)
-- jede Zeile "links = rechts" ohne Hilfsgroessen muss fuer alle Loesungen stimmen
local function lines(src, method)
  local L, err = W.equation(src, "x", {}, method)
  if not L then T.ok(false, src .. ": " .. err) return end
  T.ok(#L >= 1, src)
  for _, c in ipairs(S.solve(src, "x")) do for _, s in ipairs(c.solutions or {}) do
    for i, z in ipairs(L) do
      z = z.s
      if z:find("\\lor", 1, true) and not z:find("[zpq]") then              -- mindestens ein Teil stimmt
        local good, read = false, true
        for part in (z .. "\\;\\lor\\;"):gmatch("(.-)\\;\\lor\\;") do
          local l, r = part:match("^(.-)=(.*)$")
          local a, b = E.parse(l), E.parse(r)
          if a and b then local x = s.x or E.value(s.t) good = good or math.abs(E.value(a, { x = x }) - E.value(b, { x = x })) < 1e-6 else read = false end
        end
        T.ok(good or not read, src .. " Zeile " .. i .. " " .. z)
      elseif not z:find("text") and not z:find("[zpqD]") and not z:find("x_") and not z:find("mathbb") and not z:find("^x=.*pm") then
        local l, r = z:match("^(.-)=(.*)$")
        local two = r and r:find("\\pm")
        r = r and r:gsub("\\pm", "")
        local a, b = E.parse(l or "?"), E.parse(r or "?")
        if a and b then
          local x = s.x or E.value(s.t)
          local u, v = E.value(a, { x = x }), E.value(b, { x = x })
          if two then u, v = math.abs(u), math.abs(v) end
          T.near(u, v, 1e-6, src .. " Zeile " .. i .. " " .. z)
        end
      end
    end
  end end
end
for _, s in ipairs { "3(x-2)+4=5x+1", "7=2x+1", "x/2+1/3=x", "2x^2-5x+1=0", "3x^2-12=0", "x^2=2", "x^2=3x", "x^3=8", "x^3-6x^2+11x-6=0", "1/(x-1)+1/x=2", "3/x=6", "sqrt(x+3)=x-3", "2sqrt(x)+1=5", "2^x=8",
  "5*2^x=15", "ln(x-1)=2", "ln(x)+ln(x-1)=ln(6)", "lg(x)=3", "x^2+x=x^2+3", "(x+1)^2=x^2+5", "x+1=1/x", "2/(x^2-1)=1/(x-1)", "4-x^2=x", "cbrt(x)=2", "3e^(x-1)=6", "2^(x+1)=16" } do lines(s) end
for _, m in ipairs { "pq", "abc", "square" } do for _, s in ipairs { "x^2=5x-6", "2x^2-5x+1=0", "-x^2+4x=1", "x^2-2=0", "x^2+2x+1=0", "3x^2=x" } do lines(s, m) end end
T.ok(St.text(St.finish(W.equation("x/(x-2)=2/(x-2)", "x"), "L", {})):find("2\\notin D", 1, true)) T.ok(St.text(W.equation("sqrt(x+3)=x-3", "x")):find("Scheinlösung", 1, true))
T.ok(St.text(W.equation("x^4-5x^2+4=0", "x")):find("z=x^{2}", 1, true)) T.ok(#W.equation("sin(x)=x", "x") >= 1) T.ok(#W.equation("k x+1=x", "x") >= 1)
-- Ungleichungen
T.eq(St.text(W.inequality("3-2x<7", "x", {}, U.solve("3-2x<7", "x"))), "3-2x<7 | -3 ; <=> -2x<4 | {:}\\,\\left(-2\\right)\\quad\\text{(Zeichen dreht sich um)}")
-- Systeme: die letzten Werte stimmen, in jedem Lösungsweg
for _, m in ipairs { "addition", "substitution", "equating" } do
  for _, q in ipairs { { "2x+y=5", "x-y=1", 2, 1 }, { "3x+2y=7", "5x-3y=-1", 1, 2 }, { "2x=4", "x+y=3", 2, 1 }, { "y=2x+1", "y=-x+4", 1, 3 }, { "x/2+y/3=2", "x-y=-1", 2, 3 }, { "x+y=0", "3x-y=4", 1, -1 } } do
    local L, err = W.system({ q[1], q[2] }, { "x", "y" }, {}, m)
    local t = L and " " .. St.text(L) .. " " or err
    local function found(s) return (t .. ";"):find(" " .. s .. " ;", 1, true) or t:find(s .. " ", 1, true) end
    T.ok(found("x=" .. q[3]) and found("y=" .. q[4]), m .. " " .. q[1] .. ": " .. t)
  end
  T.ok(#W.system({ "x+y=1", "2x+2y=3" }, { "x", "y" }, {}, m) >= 3)
end
T.ok(#W.system({ "x+y+z=6", "x-y=0", "z=2" }, { "x", "y", "z" }) > 2) T.eq(W.system({ "x+k y=1", "x=2" }, { "x", "y" }, {}, "addition"), nil) T.eq(W.system({ "x=1", "y=2" }, { "x", "y" }, {}, "raten"), nil)
