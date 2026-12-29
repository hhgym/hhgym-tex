-- Optionen und Ausdruecke
local T = ...
local K = T.load("input")
local o = K.parse("a=1, b={x,y}, flag, c = {p=2,q}, d=")
T.eq(o.map.a, "1") T.eq(o.map.b, "x,y") T.eq(o.map.flag, true) T.eq(o.map.c, "p=2,q") T.eq(o.map.d, "") T.eq(#o.order, 5)
T.eq(o.order[2].k, "b") T.eq(#K.parse(nil).order, 0) T.eq(K.findeq("{a=1}=2"), 6) T.eq(K.findeq("(a=1)"), nil)
T.near(K.eval("sqrt(2)/2"), math.sin(math.pi / 4)) T.near(K.eval("sin(30)"), 0.5) T.near(K.eval("cos(pi/3)", K.radenv), 0.5)
T.near(K.eval("2x+1", K.mathenv("deg", { x = 3 })), 7) T.near(K.eval(" {360/7} "), 360 / 7) T.near(K.eval("atan2(1,1)"), 45)
T.eq(K.eval(5), 5) T.eq(K.eval(nil), nil) T.eq(K.eval(""), nil) T.fails(function() return K.eval("unbekannt+1") end)
