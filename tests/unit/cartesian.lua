local T = ...
local O = T.load("hhgym-cartesian-calc-objects")
local St = T.load("hhgym-cas-steps")
local B = T.load("hhgym-cas-latex")
local E = T.load("hhgym-cas-expression")
local function txt(v) local r = {} for i, t in ipairs(v) do r[i] = E.text(t) end return table.concat(r, ";") end
O.define("A=(1,2,3), B=(4;0;1), C=(1|1/2|-2), a=AB, k=2, u=ka-(1,0,1), p=(t,1,0)")
for _, q in ipairs { { "a", "3;-2;-2" }, { "u", "5;-4;-5" }, { "2A-3B", "-10;4;3" }, { "-1/2 C+OA", "1/2;7/4;4" }, { "ka", "6;-4;-4" }, { "AO", "-1;-2;-3" }, { "(1+k)*(1,0,0)", "3;0;0" }, { "p+a", "t+3;-1;-2" }, { "rAB", "3r;-2r;-2r" }, { "-(1,2)", "-1;-2" } } do
  T.eq((txt(O.vector(q[1])):gsub("[%*%s]", "")), q[2], q[1])
end
T.eq(O.kind("A"), "point") T.eq(O.kind("a"), "vector") T.eq(O.kind("k"), "number") T.eq(O.nametex("AB"), "\\overrightarrow{AB}") T.eq(O.nametex("a1"), "\\vec{a}_{1}")
-- gemeinsame Namen mit hhgym-cas
T.ok(B.run("Matrix", { "2a" }, {}):find("6", 1, true), "casMatrix")
local function bad(f, ...) T.eq((O.guarded(f, ...)), nil) end
bad(O.vector, "q") bad(O.vector, "(1,2)+a") bad(O.define, "O=(1,2,3)") bad(O.define, "x=2y") bad(O.vector, "2a+") bad(O.floats, O.vector("p")) bad(O.define, "e=(1,0,0)")
-- Betrag, Mittelpunkt, Teilpunkt
T.eq(E.text(O.length("(1,2,2)").value), "3") T.eq(O.length("AB").approx, "4{,}12") T.eq(O.length("AB", { lang = "en" }).approx, "4.12")
T.eq(txt(O.divide("A", "B").value), "5/2;1;2") T.eq(txt(O.vector("M")), "5/2;1;2") T.eq(txt(O.divide("A", "B", "1/3", { name = "S" }).value), "2;4/3;7/3")
local n = O.unit("(2,-1,2)").value T.eq(txt(n), "2/3;-1/3;2/3")
T.ok(St.text(O.connect("A", "C").rows):find("-2-3", 1, true)) T.ok(St.text(O.connect("C", "A").rows):find("3-\\left(-2\\right)", 1, true))
-- Linearkombination
O.define("a=(1,0,1), b=(0,1,1), c=(1,1,2), v=(2,3,5), w=(1,1,1)")
local d = O.decompose("v", { "a", "b" }) T.eq(d.kind, "unique") T.eq(txt(d.value), "2;3") T.eq(d.tex, "\\vec{v}=2\\vec{a}+3\\vec{b}")
T.eq(O.decompose("w", { "a", "b" }).kind, "none") T.eq(O.decompose("v", { "a", "b", "c" }).kind, "infinite")
B.names.S = d.matrix
T.ok(B.run("System", { "S", "r,s" }, {}):find("r=2", 1, true), "casSystem")
-- zufaellige Vektoren: Zerlegung wieder einsetzen
math.randomseed(3)
local function r() return math.random(-5, 5) end
for _ = 1, 60 do
  O.define(("f=(%d,%d,%d), g=(%d,%d,%d), h=(%d,%d,%d), x=(%d,%d,%d)"):format(r(), r(), r(), r(), r(), r(), r(), r(), r(), r(), r(), r()))
  local z = O.decompose("x", { "f", "g", "h" })
  if z.kind == "unique" then
    local s = { E.new(0), E.new(0), E.new(0) }
    for j, m in ipairs { "f", "g", "h" } do for i, q in ipairs(O.vector(m)) do s[i] = s[i] + z.value[j] * q end end
    T.eq(txt(s), txt(O.vector("x")))
  end
end
for _, s in ipairs { "u=2a-3b", "a+b", "3a", "2(1,0,2)-a" } do T.ok(#O.combine(s).rows > 0, s) if os.getenv("SHOW") then print(St.text(O.combine(s).rows)) end end
if os.getenv("SHOW") then for _, x in ipairs { O.length("a-b"), O.unit("a"), O.divide("A", "B", "1/3"), d } do print(St.text(x.rows)) end end
O.clear("a,b") T.eq(O.kind("a"), nil)
-- Befehle: Text und Bild in der Ebene
local C = require("hhgym-cartesian")
local St2 = require("hhgym-cartesian-steps")
C.define("A=(3,1), B=(1,4), a=AB")
T.ok(C.show({ lang = "de", expr = "A" }):find("A(3", 1, true), "show")
T.eq(C.value("AB", "x2"), "3")
T.eq(C.value("(3,4)", "length"), "5")
for _, x in ipairs { { "combine", "2a-A" }, { "connect", "A,B" }, { "length", "AB" }, { "unit", "a" }, { "midpoint", "A,B" }, { "decompose", "(1,1)", "a,A" },
  { "decompose", "(0,0)", "a,2a" }, { "decompose", "(1,1)", "a,2a" } } do
  for _, l in ipairs { "", "gap", "layout=display", "layout=result" } do
    local s = St2.steps { what = x[1], expr = x[2], second = x[3], opts = l, lang = "de" }
    T.ok(not s:find("??", 1, true) and not s:find("\\ ", 1, true) and select(2, s:gsub("{", "")) == select(2, s:gsub("}", "")), x[1] .. " " .. x[2] .. " " .. l)
  end
end
local out
local old = tex
tex = { sprint = function(s) out = s end }
C.begin("dim=2,pos={A=left}", { bw = false, solutions = false, lang = "de" })
C.add("axes", "grid") C.add("point", "coordinates,lines=path", "A,P=(2,2)") C.add("sum", "rule=parallelogram", "a,(1,1)")
C.add("arrow", "from={O,A},components", "a") C.add("multiples", "factors={1,1/2}", "a") C.add("segment", "cycle", "A,B,P")
C.finish()
tex = old
T.ok(out and out:find("begin{tikzpicture}", 1, true) and select(2, out:gsub("cart tip", "")) == 9, "plane")
for k in pairs(B.names) do B.names[k] = nil end
-- Bildfolgen: laufende Werte mit Vorzeichen, Auswahl der Vektoren, verdeckte und hervorgehobene Zeilen
do
  local function v(s) return table.concat(O.floats(O.vector(s)), " ") end
  T.eq(v("(2,0,0)+-0.5*(-2,4,2)"), v("(2,0,0)-0.5*(-2,4,2)"))
  T.eq(v("(2,0,0)--0.5*(-2,4,2)"), v("(2,0,0)+0.5*(-2,4,2)"))
  T.eq(C.wants({ vectors = "normal" }, "normal"), true) T.eq(C.wants({ vectors = "normal,position" }, "direction"), false)
  T.eq(C.wants({ vectors = "false" }, "normal"), false) T.eq(C.wants({ vectors = "true" }, "direction"), true)
  T.eq((O.guarded(C.wants, { vectors = "unsinn" }, "normal")), nil)
  local rows = { { s = "x=1" }, { s = "x=2", arrow = "\\Leftrightarrow", hidden = true, before = { "Text" } } }
  local t = St.tex(rows)
  T.ok(t:find("\\phantom{Text}", 1, true) and t:find("\\phantom{{}x}", 1, true) and not t:find("\\phantom{{}1}", 1, true), "hidden")
  rows[2].hidden, rows[2].color = nil, "cartnew"
  T.ok(St.tex(rows):find("\\textcolor{cartnew}{{}x}", 1, true), "color")
end
