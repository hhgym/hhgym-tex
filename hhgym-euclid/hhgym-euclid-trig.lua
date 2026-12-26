-- hhgym-euclid-trig.lua -- Einheitskreis, Winkelfunktionen und ihre Graphen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local E = require("hhgym-euclid")
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local F, number, short, opt = E.F, E.number, E.short, E.opt
local num, trim = D.reader("hhgym-euclid").num, K.trim
local rad, deg, abs, min, max, floor = math.rad, math.deg, math.abs, math.min, math.max, math.floor
local C, T = E.commands, E.texts
local function fail(s) error(s, 0) end
local function sind(w) return math.sin(rad(w)) end
local function cosd(w) return math.cos(rad(w)) end
local function yes(v, default) return K.bool(v, default or false) end
local function n3(x) return short(x, 3) end

--------------------------------------------------------------------------------
-- Funktionen und exakte Werte
--------------------------------------------------------------------------------
local value = {
  sin = sind, cos = cosd,
  tan = function(w) return sind(w) / cosd(w) end, cot = function(w) return cosd(w) / sind(w) end,
  sec = function(w) return 1 / cosd(w) end, csc = function(w) return 1 / sind(w) end,
}
local undefined = { tan = cosd, sec = cosd, cot = sind, csc = sind }
local function val(fn, w) -- nil, wo die Funktion nicht erklaert ist
  if undefined[fn] and abs(undefined[fn](w)) < 1e-9 then return nil end
  return value[fn](w)
end
-- Werte im ersten Quadranten
local exact = {
  sin = { [0] = "0", [15] = "\\frac{\\sqrt{6}-\\sqrt{2}}{4}", [18] = "\\frac{\\sqrt{5}-1}{4}", [30] = "\\frac{1}{2}",
    [45] = "\\frac{\\sqrt{2}}{2}", [54] = "\\frac{\\sqrt{5}+1}{4}", [60] = "\\frac{\\sqrt{3}}{2}",
    [75] = "\\frac{\\sqrt{6}+\\sqrt{2}}{4}", [90] = "1" },
  tan = { [0] = "0", [15] = "2-\\sqrt{3}", [30] = "\\frac{\\sqrt{3}}{3}", [45] = "1", [60] = "\\sqrt{3}", [75] = "2+\\sqrt{3}" },
  sec = { [0] = "1", [15] = "\\sqrt{6}-\\sqrt{2}", [30] = "\\frac{2\\sqrt{3}}{3}", [36] = "\\sqrt{5}-1", [45] = "\\sqrt{2}",
    [60] = "2", [72] = "\\sqrt{5}+1", [75] = "\\sqrt{6}+\\sqrt{2}" },
}
exact.cos, exact.cot, exact.csc = {}, {}, {}
for w, s in pairs(exact.sin) do exact.cos[90 - w] = s end
for w, s in pairs(exact.tan) do exact.cot[90 - w] = s end
for w, s in pairs(exact.sec) do exact.csc[90 - w] = s end
local function exacttext(fn, w) -- nil, wenn es keine einfache Form gibt
  local x = val(fn, w)
  if not x then return nil end
  w = w % 360
  if w > 180 then w = 360 - w end
  if w > 90 then w = 180 - w end
  local k = floor(w + 0.5)
  local s = abs(w - k) < 1e-9 and exact[fn][k]
  if not s then return nil end
  if x < -1e-9 then return s:match("^%d%-") and "-(" .. s .. ")" or s:match("^\\sqrt.*[+-]\\") and "-(" .. s .. ")"
    or s:match("^\\sqrt{5}[+-]1$") and "-(" .. s .. ")" or s:match("^2%+") and "-(" .. s .. ")" or "-" .. s end
  return s
end
-- 90 -> \frac{\pi}{2}; nil ausserhalb der Vielfachen von 1/180 mit kleinem Nenner
local function pitext(w)
  local k = floor(w + 0.5)
  if abs(w - k) > 1e-9 then return nil end
  if k == 0 then return "0" end
  local a, b = abs(k), 180
  while b > 0 do a, b = b, a % b end
  local n, m = abs(k) // a, 180 // a
  if m > 36 then return nil end
  local top = (n == 1 and "" or n) .. "\\pi"
  return (k < 0 and "-" or "") .. (m == 1 and top or "\\frac{" .. top .. "}{" .. m .. "}")
end
E.exact, E.pitext = exacttext, pitext

-- "= 0{,}5" oder "\approx 0{,}77"
local function rounded(q, x, d)
  d = d or q.digits
  local s = E.show(q, x, d)
  return (abs(tonumber(short(x, d)) - x) < 1e-9 and "=" or "\\approx ") .. s
end
-- Winkel als Text in der gewaehlten Einheit, ohne $
local function angletext(q, w)
  if not q.rad then return E.show(q, w, min(q.digits, 2)) .. "^\\circ" end
  return pitext(w) or E.show(q, rad(w))
end
local function angleequals(q, w)
  if not q.rad then return (abs(tonumber(short(w, min(q.digits, 2))) - w) < 1e-9 and "=" or "\\approx ") .. angletext(q, w) end
  return pitext(w) and "=" .. pitext(w) or rounded(q, rad(w))
end

local function setup(f, O)
  local q = f.q or f
  if O.values == "exact" then q.values, q.exact = true, true end
  if O.axis ~= nil and O.axis ~= "deg" and O.axis ~= "rad" then fail("axis: deg oder rad, nicht " .. tostring(O.axis)) end
  q.rad = O.axis == "rad"
  local a = O["angle name"]
  q.alpha = type(a) == "string" and trim(a:gsub("%$", "")) or "\\alpha"
end
local function functions(list, allowed)
  local t, set = {}, {}
  for _, n in ipairs(K.splittop(K.stripbraces(list))) do
    n = trim(n):gsub("^\\", "")
    if n ~= "" then
      if not allowed:find(n .. ";", 1, true) then fail("Funktion " .. n .. " geht hier nicht (" .. allowed:gsub(";$", ""):gsub(";", ", ") .. ")") end
      if not set[n] then t[#t + 1] = n set[n] = true end
    end
  end
  if #t == 0 then fail("Es fehlt eine Funktion, zum Beispiel sin") end
  return t, set
end
local function range(O, lo, hi, w)
  if type(O.range) == "string" then
    local p = K.splittop(K.stripbraces(O.range), ":")
    lo, hi = num(p[1], lo), num(p[2], hi)
    if hi <= lo then fail("range: Anfang muss kleiner sein als Ende") end
    if hi - lo > 3600 then fail("range: hoechstens 3600 Grad") end
  elseif w then
    if w < lo then lo = floor(w / 90) * 90 end
    if w > hi then hi = -floor(-w / 90) * 90 end
  end
  return lo, hi
end

--------------------------------------------------------------------------------
-- Kreis
--------------------------------------------------------------------------------
-- Mittelpunkt O, I = (1,0), J = (0,1); turn dreht das Bild (90: Kosinus nach oben)
local function frame(f, O, turn, r)
  local at = type(O.at) == "string" and K.splittop(O.at:match("^%((.*)%)$") or O.at) or { 0, 0 }
  local S = { x = num(at[1], 0), y = num(at[2], 0), r = num(O.radius, r or 1.5), turn = turn or 0 }
  if S.r <= 0 then fail("radius muss positiv sein") end
  f:lua(("z.O = point:new(%s, %s)"):format(number(S.x), number(S.y)))
  if S.turn == 0 then
    f:lua(("z.I = z.O + point:new(%s, 0)"):format(number(S.r)))
    f:lua(("z.J = z.O + point:new(0, %s)"):format(number(S.r)))
  else
    f:lua(("z.I = z.O + point:polar_deg(%s, %s)"):format(number(S.r), number(S.turn)))
    f:lua(("z.J = z.O + point:polar_deg(%s, %s)"):format(number(S.r), number(S.turn + 90)))
  end
  f:new("O", "I", "J")
  f:object("L", "OI", "line:new(z.O, z.I)")
  f:object("L", "OJ", "line:new(z.O, z.J)")
  return S
end
local function oncircle(f, S, name, w)
  f:lua(("z.%s = z.O + point:polar_deg(%s, %s)"):format(name, number(S.r), number(w + S.turn)))
  f:new(name)
end
local function draw(f, style, code, extra) f:tex("\\draw" .. opt(style, extra) .. " " .. code .. ";") end
local function node(f, style, x, y, text, extra)
  f:tex(("\\node%s at (%s,%s) {%s};"):format(opt(style, extra), n3(x), n3(y), text))
end
local function axes(f, S, more)
  local l, m = S.r + 0.45, more or {}
  draw(f, "euclid axis", ("(%s,%s) -- (%s,%s)"):format(n3(S.x - (m.left or l)), n3(S.y), n3(S.x + (m.right or l)), n3(S.y)))
  draw(f, "euclid axis", ("(%s,%s) -- (%s,%s)"):format(n3(S.x), n3(S.y - (m.down or l)), n3(S.x), n3(S.y + (m.up or l))))
end
-- Winkelbogen vom Strahl from ueber sweep Grad, auch ueber 360 Grad als Spirale
local function wedge(f, S, sweep, size, text, o)
  o = o or {}
  local a, b = S.turn, S.turn + sweep
  if abs(sweep) < 0.01 then return end
  if abs(sweep) <= 360 then
    local arc = ("(%s:%s) arc[start angle=%s, end angle=%s, radius=%s]"):format(n3(a), n3(size), n3(a), n3(b), n3(size))
    if o.fill ~= false then f:tex("\\fill" .. opt(o.fill or "euclid angle fill", "shift={(O)}") .. " (0,0) -- " .. arc .. " -- cycle;") end
    draw(f, "euclid angle", arc, "shift={(O)}, -{Latex[length=1.4mm]}")
  else
    draw(f, "euclid angle", ("plot[domain=0:%s, samples=%d, variable=\\x] ({%s+\\x}:{%s+%s*\\x})"):format(
      n3(sweep), min(200, floor(abs(sweep) / 6)), n3(a), n3(0.6 * size), short(0.4 * size / sweep, 6)), "shift={(O)}, -{Latex[length=1.4mm]}")
  end
  if text then
    local marked, place = text, nil
    text, place = E.take(text)
    local wide = min(abs(sweep), 360)
    local w = a + (sweep > 0 and wide or -wide) / 2
    local inside = wide * size > (#text > 8 and 40 or 24) and #text:gsub("\\%a+", "x"):gsub("[%${}^ ]", "") < 4
    local d = inside and 0.62 * size or size + (#text > 9 and 0.38 or 0.22)
    if place and not place.all then
      local x = not place.side and not place.from and place.at
      if place.pos and not x then text = marked             -- Richtung: siehe E.placeline
      else
        if x then w = a + (sweep > 0 and 0 or -wide) + x * wide end
        d = place.dist and place.dist / (E.scene().zoom or 1) or d
      end
    end
    f:tex(("\\node[euclid label] at ($(O)+(%s:%s)$) {%s};"):format(n3(w), n3(d), text))
  end
end
-- Name eines Kreispunkts nach aussen
local function outer(f, S, name, w, text, style)
  f:pointlabel(name, text, E.side(rad(w + S.turn)), style)
end

-- Strecken der Funktionen; ergibt die Punkte, von denen die Hilfslinien ausgehen
local function segments(f, S, w, set, text, o)
  local has = {}
  local q = f.q
  local s, c = sind(w), cosd(w)
  local limit = o.limit
  local function label(fn)
    if o.nolabels then return nil end
    local t = "$\\" .. fn .. " " .. q.alpha .. "$"
    if q.values and val(fn, w) then
      local e = q.exact and exacttext(fn, w)
      local a = angletext(q, w)
      if a:sub(1, 1) == "-" then a = "(" .. a .. ")" end
      t = "$\\" .. fn .. " " .. a .. (e and "=" .. e or rounded(q, val(fn, w))) .. "$"
    end
    return text(fn, t)
  end
  local function seg(fn, A, B, away, pos)
    if E.dist(A, B) < 0.03 then return end
    f:segment("euclid " .. fn, A, B)
    f:segmentlabel(A, B, label(fn), away, "euclid label, euclid " .. fn .. " label", pos)
  end
  oncircle(f, S, "P", w)
  if set.tan or set.sec then
    local t = val("tan", w)
    if t and abs(t) <= limit then
      f:object("L", "t_I", "circle:new(z.O, z.I):tangent_at(z.I)")
      f:lua("z.T = intersection(line:new(z.O, z.P), L.t_I)")
      f:new("T")
      has.T = true
    else E.warn("tan/sec: bei " .. short(w, 2) .. " Grad liegt der Punkt T ausserhalb des Bildes (limit)") end
  end
  if set.cot or set.csc then
    local t = val("cot", w)
    if t and abs(t) <= limit then
      f:object("L", "t_J", "circle:new(z.O, z.J):tangent_at(z.J)")
      f:lua("z.K = intersection(line:new(z.O, z.P), L.t_J)")
      f:new("K")
      has.K = true
    else E.warn("cot/csc: bei " .. short(w, 2) .. " Grad liegt der Punkt K ausserhalb des Bildes (limit)") end
  end
  if set.sin or set.cos then
    f:lua("z.P_x = L.OI:projection(z.P)")
    f:lua("z.P_y = L.OJ:projection(z.P)")
    f:new("P_x", "P_y")
  end
  if has.T then f:tex("\\tkzDrawLine[euclid guide, add=0.1 and 0.1](" .. (c > 0 and "O" or "P") .. ",T)") end
  if has.K then f:tex("\\tkzDrawLine[euclid guide, add=0.1 and 0.1](" .. (s > 0 and "O" or "P") .. ",K)") end
  f:segment("euclid radius", "O", "P")
  if set.cos and not set.sin and abs(s) > 0.02 then f:segment("euclid guide", "P", "P_x") end
  if set.sec and has.T then seg("sec", "O", "T", "I", set.csc and "0.3" or "0.7") end
  if set.csc and has.K then seg("csc", "O", "K", set.sec and "I" or "J", set.sec and "0.5" or "0.7") end
  if set.tan and has.T then seg("tan", "I", "T", "O") end
  if set.cot and has.K then seg("cot", "J", "K", "O") end
  if set.cos then seg("cos", "O", "P_x", abs(s) > 1e-6 and "P" or "J") end
  if set.sin then seg("sin", "P_x", "P", abs(c) > 0.02 and "O" or "I") end
  return has
end
local function finishcircle(f, S, w, has, text, O)
  local list = { "O", "P" }
  if has.T then list[#list + 1] = "T" end
  if has.K then list[#list + 1] = "K" end
  f:points(nil, table.unpack(list))
  local q = f.q
  local p = "$P$"
  if yes(O.coordinates) then
    local a, b = "\\cos " .. q.alpha, "\\sin " .. q.alpha
    if q.values then
      a = q.exact and exacttext("cos", w) or E.show(q, cosd(w))
      b = q.exact and exacttext("sin", w) or E.show(q, sind(w))
    end
    p = "$P\\left(" .. a .. (q.lang == "de" and "\\,\\middle|\\," or ",\\,") .. b .. "\\right)$"
  end
  local d = w + (((has.T and cosd(w) > 0) or (has.K and sind(w) > 0)) and 60 or 0)
  outer(f, S, "P", d, text("P", p))
end
local function anglelabel(q, w, text)
  return text("alpha", q.values and "$" .. angletext(q, w) .. "$" or "$" .. q.alpha .. "$")
end
local function ones(f, S, text)
  local a, b = S.turn == 0 and "below right" or "above right", S.turn == 0 and "above left" or "below left"
  local one = text("one", "$1$")
  if one then
    f:tex("\\tkzLabelPoint" .. opt("euclid tick label", a) .. "(I){" .. one .. "}")
    f:tex("\\tkzLabelPoint" .. opt("euclid tick label", b) .. "(J){" .. one .. "}")
  end
end
local function arcline(f, S, w)
  if abs(w) > 0.01 then
    local e = max(-360, min(360, w))
    draw(f, "euclid arc", ("(I) arc[start angle=%s, end angle=%s, radius=%s]"):format(n3(S.turn), n3(S.turn + e), n3(S.r)))
  end
end

local basic = "angle;radius;at;axis;angle name;limit;coordinates;"
C.unitcircle = { raw = true, known = D.set(basic .. "functions;arc"), run = function(f, _, O)
  setup(f, O)
  local list, set = functions(O.functions or "sin,cos", "sin;cos;tan;cot;sec;csc;")
  local w = num(O.angle, 50)
  local text, none = E.labeller(O)
  local S = frame(f, O, 0, 2)
  axes(f, S)
  f:tex("\\tkzDrawCircle" .. opt("euclid circle", O.rest) .. "(O,I)")
  wedge(f, S, w, 0.32 * S.r, not none and anglelabel(f.q, w, text) or nil)
  if yes(O.arc) then arcline(f, S, w) end
  local has = segments(f, S, w, set, text, { limit = num(O.limit, 3), nolabels = none })
  if not none then ones(f, S, text) end
  finishcircle(f, S, w, has, text, O)
end }

--------------------------------------------------------------------------------
-- Graphen
--------------------------------------------------------------------------------
-- G: Koordinatensystem { x, y (Ursprung), s (cm je Grad), h (cm je 1), lo, hi, down }
local function place(G, t, v)
  if G.down then return G.x + G.h * v, G.y - G.s * t end
  return G.x + G.s * t, G.y + G.h * v
end
local function xy(G, t, v) local a, b = place(G, t, v) return "(" .. n3(a) .. "," .. n3(b) .. ")" end
-- Achsen mit Teilung; skip = Stellen, an denen die Zahl wegbleibt
local function grid(f, G, o)
  local q = f.q
  local bare = f.O.ticks ~= nil and f.O.ticks ~= true and not K.bool(f.O.ticks)   -- ticks=none: Achsen ohne Zahlen
  local step = bare and 90 or num(f.O.ticks, 90)
  if step <= 0 then fail("ticks muss positiv sein") end
  while (G.hi - G.lo) / step > 40 do step = step * 2 end
  local up, dn = o.up or 1, o.dn or -1
  local e = 0.4 / G.s
  draw(f, "euclid axis", xy(G, G.lo - (G.lo < 0 and 0.2 / G.s or 0), 0) .. " -- " .. xy(G, G.hi + e, 0))
  draw(f, "euclid axis", xy(G, 0, dn - 0.3 / G.h) .. " -- " .. xy(G, 0, up + 0.4 / G.h))
  if bare then return end
  local t = {}
  for k = math.ceil(G.lo / step - 1e-9), floor(G.hi / step + 1e-9) do
    local w = k * step
    if abs(w) > 1e-9 then
      local hide
      for _, s in ipairs(o.skip or {}) do hide = hide or abs(s - w) * G.s < 0.42 end
      t[#t + 1] = n3(w * G.s * (G.down and -1 or 1)) .. "/" .. (hide and "{}" or "$" .. angletext(q, w) .. "$")
    end
  end
  local tick = G.down and "(0.06,\\x) -- (-0.06,\\x) node[euclid tick label, left]" or "(\\x,0.06) -- (\\x,-0.06) node[euclid tick label, below]"
  if #t > 0 then
    f:tex(("\\foreach \\x/\\l in {%s} {\\draw[euclid tick, shift={(%s,%s)}] %s {\\l};}"):format(table.concat(t, ", "), n3(G.x), n3(G.y), tick))
  end
  local v = {}
  for _, k in ipairs(o.values or { -1, 1 }) do v[#v + 1] = n3(k * G.h) .. "/$" .. E.show(q, k) .. "$" end
  tick = G.down and "(\\x,0.06) -- (\\x,-0.06) node[euclid tick label, above]" or "(0.06,\\x) -- (-0.06,\\x) node[euclid tick label, left]"
  f:tex(("\\foreach \\x/\\l in {%s} {\\draw[euclid tick, shift={(%s,%s)}] %s {\\l};}"):format(table.concat(v, ", "), n3(G.x), n3(G.y), tick))
end
-- Stuecke, auf denen |f| <= limit bleibt
local function pieces(fn, lo, hi, limit)
  if fn == "sin" or fn == "cos" then return { { lo, hi } }, {} end
  local m, o, t, poles = deg(math.atan(limit)), fn == "cot" and 90 or 0, {}, {}
  for k = floor((lo - o) / 180) - 1, floor((hi - o) / 180) + 2 do
    local a, b = max(lo, o + 180 * k - m), min(hi, o + 180 * k + m)
    if b - a > 0.5 then t[#t + 1] = { a, b } end
    local p = o + 180 * k + 90
    if p >= lo - 1e-9 and p <= hi + 1e-9 then poles[#poles + 1] = p end
  end
  return t, poles
end
local function plot(f, G, fn, style, a, b)
  if b - a < 0.5 then return end
  local t, v = short(G.s * (G.down and -1 or 1), 6) .. "*\\x", n3(G.h) .. "*" .. fn .. "(\\x)"
  draw(f, "euclid graph, " .. style, ("plot[domain=%s:%s, samples=%d, smooth, variable=\\x] ({%s},{%s})"):format(
    n3(a), n3(b), max(6, min(240, floor((b - a) / 6) + 1)), G.down and v or t, G.down and t or v), ("shift={(%s,%s)}"):format(n3(G.x), n3(G.y)))
end
local function asymptotes(f, G, poles, limit)
  for _, p in ipairs(poles) do
    if abs(p) > 1e-9 then draw(f, "euclid asymptote", xy(G, p, -limit) .. " -- " .. xy(G, p, limit)) end
  end
end

C.triggraph = { raw = true, known = D.set(basic .. "range;width;layout;ticks;trace;arc;circle;gap"), run = function(f, arg, O)
  setup(f, O)
  local list, set = functions(arg, "sin;cos;tan;cot;")
  local w = num(O.angle, 50)
  local lo, hi = range(O, 0, 360, w)
  if w < lo or w > hi then fail("Der Winkel liegt nicht in range") end
  local layout = O.layout
  if layout ~= nil and layout ~= "right" and layout ~= "below" then fail("layout: right oder below") end
  local upright = set.sin or set.tan
  if layout == "right" and upright and (set.cos or set.cot) then fail("layout=right: sin/tan und cos/cot brauchen verschieden gedrehte Kreise") end
  if layout == "below" and upright and not (set.cos or set.cot) then fail("layout=below gibt es nur fuer cos und cot") end
  local turn = (not upright and layout ~= "below") and 90 or 0
  local text, none = E.labeller(O)
  local limit = num(O.limit, 2)
  local S = frame(f, O, turn)
  -- Platz fuer die Texte zwischen Kreis und Graph
  local wide = set.tan or set.cot
  local gap = num(O.gap, not (upright and (set.cos or set.cot)) and layout ~= "below" and (none and 0.9 or f.q.values and (wide and 2.6 or cosd(w) > 0 and 1.6 or 0.9) or wide and 1.2) or 0.9)
  local r = S.r
  local circle = K.bool(O.circle, true)
  -- in wahrer Laenge ist die Achse so lang wie der abgewickelte Bogen
  local scale = O.width and num(O.width, 9) / 360 or rad(1) * r
  local right, below = {}, {}
  for _, fn in ipairs(list) do
    local t = (fn == "sin" or fn == "tan" or turn == 90) and right or below
    t[#t + 1] = fn
  end
  local function tall(t) for _, fn in ipairs(t) do if fn == "tan" or fn == "cot" then return limit end end return 1 end
  local ur, ub = tall(right), tall(below)
  local beside = circle and r + gap + 0.25 or 0
  local GR = #right > 0 and { x = S.x + beside - lo * scale, y = S.y, s = scale, h = r, lo = lo, hi = hi }
  local GB = #below > 0 and { x = S.x, y = S.y - (circle and max(r, ur * r) + gap or 0) + lo * scale, s = scale, h = r, lo = lo, hi = hi, down = true }

  if circle then
    local l = r + 0.45
    axes(f, S, turn == 90 and { up = max(l, ur * r + 0.3) } or { right = max(l, 0), up = l })
    f:tex("\\tkzDrawCircle" .. opt("euclid circle", O.rest) .. "(O,I)")
    wedge(f, S, w, 0.36 * r, not none and anglelabel(f.q, w, text) or nil)
  end
  for _, g in ipairs({ { GR, right, ur }, { GB, below, ub } }) do
    if g[1] then
      local vals = {}
      for k = -floor(g[3]), floor(g[3]) do if k ~= 0 then vals[#vals + 1] = k end end
      grid(f, g[1], { up = g[3], dn = -g[3], skip = { w }, values = vals })
      for _, fn in ipairs(g[2]) do
        local ps, poles = pieces(fn, lo, hi, limit)
        asymptotes(f, g[1], poles, limit)
        for _, p in ipairs(ps) do
          if yes(O.trace) then
            plot(f, g[1], fn, "euclid " .. fn, p[1], min(p[2], w))
            plot(f, g[1], fn, "euclid " .. fn .. ", euclid graph rest", max(p[1], w), p[2])
          else plot(f, g[1], fn, "euclid " .. fn, p[1], p[2]) end
        end
      end
    end
  end
  local has = {}
  if circle then
    if K.bool(O.arc, true) then arcline(f, S, w) end
    has = segments(f, S, w, set, text, { limit = limit, nolabels = none })
  else oncircle(f, S, "P", w) end
  -- Hilfslinien vom Kreis zum Graphen
  for _, g in ipairs({ { GR, right }, { GB, below } }) do
    local G = g[1]
    if G then
      local zero, along
      for _, fn in ipairs(g[2]) do
        local from = fn == "tan" and "T" or fn == "cot" and "K" or "P"
        local v = val(fn, w)
        if v and abs(v) <= limit then
          local a, b = place(G, w, v)
          local gx = G.down and ("point:new(z.%s.re, %s)"):format(from, number(b)) or ("point:new(%s, z.%s.im)"):format(number(a), from)
          if not circle then gx = ("point:new(%s, %s)"):format(number(a), number(b)) end
          f:lua("z.G_" .. fn .. " = " .. gx)
          f:new("G_" .. fn)
          zero = G.down and ("point:new(z.O.re, z.G_%s.im)"):format(fn) or ("point:new(z.G_%s.re, z.O.im)"):format(fn)
          along = along or fn
          local X = G.down and "Y_0" or "X_0"
          f:lua("z." .. X .. " = " .. zero)
          f:new(X)
          if circle then f:segment("euclid guide", from, "G_" .. fn) end
          if abs(v) > 0.02 then f:segment("euclid " .. fn, X, "G_" .. fn) end
        end
      end
      if along then
        local X = G.down and "Y_0" or "X_0"
        if K.bool(O.arc, true) and abs(w) > 0.01 then draw(f, "euclid arc", xy(G, 0, 0) .. " -- (" .. X .. ")") end
        for _, fn in ipairs(g[2]) do if E.point("G_" .. fn) and val(fn, w) and abs(val(fn, w)) <= limit then f:points(nil, "G_" .. fn) end end
        if not none then
          local up = val(along, w) < -1e-6
          f:pointlabel(X, anglelabel(f.q, w, text), G.down and (up and "right" or "left") or (up and "above" or "below"))
        end
      end
      if not none then -- Namen der Graphen am Ende der Achse
        for i, fn in ipairs(g[2]) do
          local t = text("graph " .. fn, "$\\" .. fn .. "$")
          local a, b
          if G.down then a, b = G.x + r * (i - 1) + 0.55, G.y - G.s * G.hi - 0.3
          else a, b = G.x + G.s * G.hi + 0.45, G.y + 0.42 * i end
          if t then node(f, "euclid label, euclid " .. fn .. " label", a, b, t) end
        end
      end
    end
  end
  if circle then finishcircle(f, S, w, has, text, O) if not none then ones(f, S, text) end end
end }

--------------------------------------------------------------------------------
-- Bogenmass: der Zahlenstrahl liegt am Kreis an und wird aufgewickelt
--------------------------------------------------------------------------------
C.arcmeasure = { raw = true, known = D.set("angle;radius;at;angle name;stages"), run = function(f, _, O)
  setup(f, O)
  local w = num(O.angle, 80)
  if w <= 0 or w > 360 then fail("angle muss zwischen 0 und 360 Grad liegen") end
  local text, none = E.labeller(O)
  local S = frame(f, O, 0, 2)
  local r, q = S.r, f.q
  oncircle(f, S, "P", w)
  f:lua(("z.U = z.I + point:new(0, %s)"):format(number(rad(w) * r)))
  f:new("U")
  axes(f, S)
  local top = max(rad(w), 1) * r + 0.6
  draw(f, "euclid axis", ("(I) -- ++(0,%s)"):format(n3(top)))
  local t = {}
  for k = 1, floor((top - 0.3) / r) do if abs(k - rad(w)) > 0.2 then t[#t + 1] = n3(k * r) .. "/$" .. k .. "$" end end
  if #t > 0 then f:tex(("\\foreach \\x/\\l in {%s} {\\draw[euclid tick, shift={(I)}] (-0.06,\\x) -- (0.06,\\x) node[euclid tick label, right] {\\l};}"):format(table.concat(t, ", "))) end
  f:tex("\\tkzDrawCircle" .. opt("euclid circle", O.rest) .. "(O,I)")
  wedge(f, S, w, 0.32 * r, not none and text("alpha", "$" .. (q.values and angletext({ digits = q.digits, lang = q.lang }, w) or q.alpha) .. "$") or nil)
  local n = floor(num(O.stages, 3))
  for k = 1, n do
    local a = w * k / (n + 1)
    draw(f, "euclid guide", ("(I) arc[start angle=0, end angle=%s, radius=%s] -- ++(%s:%s)"):format(n3(a), n3(r), n3(a + 90), n3(rad(w - a) * r)))
  end
  if n > 0 then
    draw(f, "euclid compass", ("plot[domain=0:%s, samples=40, smooth, variable=\\x] ({%s*(cos(\\x)-rad(%s-\\x)*sin(\\x))},{%s*(sin(\\x)+rad(%s-\\x)*cos(\\x))})"):format(
      n3(w), n3(r), n3(w), n3(r), n3(w)), "shift={(O)}")
  end
  f:segment("euclid radius", "O", "P")
  arcline(f, S, w)
  f:segment("euclid arc", "I", "U")
  f:points(nil, "O", "I", "P", "U")
  if not none then
    outer(f, S, "P", w + 100, text("P", "$P$"))
    local x = pitext(w)
    local full = "$x=\\frac{\\pi}{180^\\circ}\\cdot " .. E.show(q, w) .. "^\\circ" .. (x and "=" .. x or "") .. rounded(q, rad(w)) .. "$"
    f:pointlabel("U", text("x", q.values and full or "$x$"), "right", "euclid label, euclid level label")
    local zero = text("0", "$0$")
    if zero then f:tex("\\tkzLabelPoint" .. opt("euclid tick label", "below right") .. "(I){" .. zero .. "}") end
  end
end }

--------------------------------------------------------------------------------
-- Vorzeichen
--------------------------------------------------------------------------------
C.trigsigns = { raw = true, known = D.set("radius;at;quadrants;gap"), run = function(f, arg, O)
  setup(f, O)
  local list = functions(arg, "sin;cos;tan;cot;sec;csc;")
  local at = type(O.at) == "string" and K.splittop(O.at:match("^%((.*)%)$") or O.at) or { 0, 0 }
  local r, x, y = num(O.radius, 1), num(at[1], 0), num(at[2], 0)
  local text, none = E.labeller(O)
  for i, fn in ipairs(list) do
    if i > 1 then f:next() end
    local S = { x = x + (i - 1) * (2 * r + num(O.gap, 1.2)), y = y, r = r, turn = 0 }
    local c = ("(%s,%s)"):format(n3(S.x), n3(S.y))
    for k = 0, 3 do
      local sign = value[fn](90 * k + 45) > 0
      f:tex(("\\fill[euclid %s, shift={%s}] (0,0) -- (%d:%s) arc[start angle=%d, end angle=%d, radius=%s] -- cycle;"):format(
        sign and "plus" or "minus", c, 90 * k, n3(r), 90 * k, 90 * k + 90, n3(r)))
    end
    axes(f, S)
    f:tex("\\draw" .. opt("euclid circle", O.rest) .. " " .. c .. " circle[radius=" .. n3(r) .. "];")
    for k = 0, 3 do
      local w = 90 * k + 45
      if f.q.solutions or not yes(O.find) then
        node(f, "euclid label", S.x + 0.55 * r * cosd(w), S.y + 0.55 * r * sind(w), value[fn](w) > 0 and "$+$" or "$-$")
      end
      if K.bool(O.quadrants, true) then
        node(f, "euclid tick label", S.x + (r + 0.3) * cosd(w), S.y + (r + 0.3) * sind(w), ({ "I", "II", "III", "IV" })[k + 1])
      end
    end
    local t = not none and text(fn, "$\\" .. fn .. " " .. f.q.alpha .. "$")
    if t then node(f, "euclid statement", S.x, S.y - r - 0.55, t) end
  end
end }

--------------------------------------------------------------------------------
-- besondere Winkel
--------------------------------------------------------------------------------
local function anglelist(v, default)
  local t = {}
  for _, s in ipairs(K.splittop(K.stripbraces(type(v) == "string" and v or default))) do
    local w = num(s)
    if w then t[#t + 1] = w end
  end
  if #t == 0 then fail("angles: keine Winkel") end
  return t
end
-- exakter Wert oder Dezimalzahl, nil wenn nicht erklaert
local function best(q, fn, w)
  if not val(fn, w) then return nil end
  return exacttext(fn, w) or E.show(q, val(fn, w))
end
C.specialangles = { raw = true, known = D.set("angles;radius;at;show;solution"), run = function(f, _, O)
  setup(f, O)
  local list = anglelist(O.angles, "0,30,45,60,90,120,135,150,180,210,225,240,270,300,315,330")
  local S = frame(f, O, 0, 2.8)
  local q, r = f.q, S.r
  local set = {}
  for _, n in ipairs(K.splittop(K.stripbraces(type(O.show) == "string" and O.show or "degrees,radians,coordinates"))) do set[trim(n)] = true end
  if E.labelmode(O) then set = {} end
  local hide = yes(O.solution) and not q.solutions
  local red = yes(O.solution) and q.solutions and "red!75!black" or nil
  axes(f, S)
  f:tex("\\tkzDrawCircle" .. opt("euclid circle", O.rest) .. "(O,I)")
  for i, w in ipairs(list) do
    local n = "P_" .. i
    oncircle(f, S, n, w)
    f:segment("euclid helper", "O", n)
  end
  for i, w in ipairs(list) do
    local n = "P_" .. i
    f:points(nil, n)
    local function inner(k, s) f:tex(("\\node[euclid tick label, fill=white, inner sep=1pt] at ($(O)+(%s:%s)$) {$%s$};"):format(n3(w), n3(k * r), s)) end
    if set.degrees then inner(set.radians and 0.52 or 0.68, E.show(q, w) .. "^\\circ") end
    if set.radians then inner(0.8, pitext(w) or E.show(q, rad(w))) end
    if set.coordinates then
      local s = "\\left(" .. best(q, "cos", w) .. (q.lang == "de" and "\\,\\middle|\\," or ",\\,") .. best(q, "sin", w) .. "\\right)"
      if hide then s = q.lang == "de" and "(\\;?\\;|\\;?\\;)" or "(\\;?\\;,\\;?\\;)" end
      -- auf den Achsen neben die Pfeilspitze
      local side = E.side(rad(w))
      if w % 180 == 0 then side = "above " .. side elseif w % 90 == 0 then side = side .. " right" end
      f:pointlabel(n, "$" .. s .. "$", side, "euclid tick label" .. (red and ", " .. red or ""))
    end
  end
  f:points(nil, "O")
end }

--------------------------------------------------------------------------------
-- Symmetrien
--------------------------------------------------------------------------------
local symmetry = {
  supplement = { function(w) return 180 - w end, "180^\\circ-%s", "\\pi-%s", { "\\sin", "" }, { "\\cos", "-" } },
  halfturn = { function(w) return 180 + w end, "180^\\circ+%s", "\\pi+%s", { "\\sin", "-" }, { "\\cos", "-" } },
  negative = { function(w) return -w end, "-%s", "-%s", { "\\sin", "-" }, { "\\cos", "" } },
  complement = { function(w) return 90 - w end, "90^\\circ-%s", "\\tfrac{\\pi}{2}-%s", { "\\cos", "" }, { "\\sin", "" } },
}
C.trigsymmetry = { raw = true, known = D.set("angle;radius;at;axis;angle name;statement"), run = function(f, arg, O)
  setup(f, O)
  local s = symmetry[trim(arg)]
  if not s then fail("Art " .. arg .. " unbekannt (supplement, halfturn, negative, complement)") end
  local w = num(O.angle, trim(arg) == "complement" and 25 or 35)
  if w <= 0 or w >= 90 then fail("angle muss zwischen 0 und 90 Grad liegen") end
  local text, none = E.labeller(O)
  local S = frame(f, O, 0, 2.2)
  local q, r = f.q, S.r
  local v = s[1](w)
  local name = (q.rad and s[3] or s[2]):format(q.alpha)
  oncircle(f, S, "P", w) oncircle(f, S, "Q", v)
  f:lua("z.P_x = L.OI:projection(z.P)")
  f:lua("z.Q_x = L.OI:projection(z.Q)")
  f:new("P_x", "Q_x")
  axes(f, S)
  f:tex("\\tkzDrawCircle" .. opt("euclid circle", O.rest) .. "(O,I)")
  wedge(f, S, v, 0.5 * r, nil, { fill = "euclid second angle" })
  wedge(f, S, w, 0.3 * r, nil, { fill = "euclid first angle" })
  if trim(arg) == "complement" then draw(f, "euclid asymptote", ("(O) -- ++(45:%s)"):format(n3(r + 0.4)))
  elseif trim(arg) == "halfturn" then f:segment("euclid guide", "P", "Q")
  else f:segment("euclid guide", "P", "Q") end
  f:segment("euclid radius", "O", "P") f:segment("euclid radius", "O", "Q")
  local function part(fn, A, B, away, t, pos)
    f:segment("euclid " .. fn, A, B)
    if t and not none then f:segmentlabel(A, B, t, away, "euclid label, euclid " .. fn .. " label", pos) end
  end
  local same = abs(cosd(v) - cosd(w)) < 1e-9
  local close = trim(arg) == "complement"
  part("cos", "O", "P_x", "P", not close and text("cos", "$\\cos " .. q.alpha .. "$"))
  if not same then part("cos", "O", "Q_x", "Q", not close and text("cos image", "$\\cos(" .. name .. ")$")) end
  part("sin", "P_x", "P", "O", not close and text("sin", "$\\sin " .. q.alpha .. "$"))
  part("sin", "Q_x", "Q", "O", not close and text("sin image", nil))
  f:points(nil, "O", "P", "Q")
  if not none then
    f:tex(("\\node[euclid label] at ($(O)+(%s:%s)$) {%s};"):format(n3(w / 2), n3(0.21 * r), text("alpha", "$" .. q.alpha .. "$") or ""))
    outer(f, S, "P", w, text("P", "$P$"))
    outer(f, S, "Q", v, text("Q", "$Q$"))
    local at = trim(arg) == "negative" and v * 0.72 or trim(arg) == "complement" and 40 or 118
    f:tex(("\\node[euclid label] at ($(O)+(%s:%s)$) {%s};"):format(n3(at), n3(0.5 * r + (at == 40 and 0.5 or 0.3)), text("image", "$" .. name .. "$") or ""))
  end
  if K.bool(O.statement, false) then
    local function line(fn, t) return "\\" .. fn .. "(" .. name .. ")=" .. t[2] .. t[1] .. " " .. q.alpha end
    f:tex(("\\node[euclid statement] at (%s,%s) {$%s$\\\\$%s$};"):format(n3(S.x), n3(S.y - r - 0.55), line("sin", s[4]), line("cos", s[5])))
  end
end }

--------------------------------------------------------------------------------
-- Gleichungen
--------------------------------------------------------------------------------
-- "sin x = 0.5" -> sin, 0.5, Name der Variablen
local function equation(s)
  local l, c = s:match("^(.-)=(.+)$")
  local fn, x = (l or ""):gsub("[%$%(%){}]", " "):match("^%s*\\?(%a%a%a)%s*(\\?%a*)%s*$")
  if not fn or not (fn == "sin" or fn == "cos" or fn == "tan") then fail("Gleichung wie sin x = 0.5 erwartet (sin, cos oder tan)") end
  c = trim(c:gsub("%$", ""))
  local v = num(c)
  if not v then fail("Rechte Seite " .. c .. " ist keine Zahl") end
  return fn, v, x ~= "" and x or "x", c
end
-- Loesungen in [0,360), dann alle in [lo,hi]
local function solutions(fn, c, lo, hi)
  local one = {}
  if fn == "tan" then local a = deg(math.atan(c)) % 180 one = { a, a + 180 }
  elseif abs(c) <= 1 + 1e-12 then
    c = max(-1, min(1, c))
    local a = deg(fn == "sin" and math.asin(c) or math.acos(c))
    local b = fn == "sin" and 180 - a or -a
    a, b = a % 360, b % 360
    one = abs(a - b) < 1e-6 and { a } or { min(a, b), max(a, b) }
  end
  for i, a in ipairs(one) do local k = floor(a + 0.5) if abs(a - k) < 1e-7 then one[i] = k end end
  local all = {}
  for _, a in ipairs(one) do
    for k = math.ceil((lo - a) / 360 - 1e-9), floor((hi - a) / 360 + 1e-9) do all[#all + 1] = a + 360 * k end
  end
  table.sort(all)
  return one, all
end
local function solutiontext(q, fn, x, one, all, general)
  if #one == 0 then return q.lang == "de" and "keine Lösung" or "no solution" end
  local t = {}
  if general then
    local per = fn == "tan" and 180 or 360
    if fn == "tan" then one = { one[1] } end
    for i, a in ipairs(one) do
      t[i] = "$" .. x .. (#one > 1 and "_" .. i or "") .. angleequals(q, a) .. "+k\\cdot " .. angletext(q, per) .. "$"
    end
    return table.concat(t, ", ") .. " ($k\\in\\mathbb{Z}$)"
  end
  if #all == 0 then return q.lang == "de" and "keine Lösung im Bereich" or "no solution in the range" end
  for i, a in ipairs(all) do t[i] = "$" .. x .. (#all > 1 and "_{" .. i .. "}" or "") .. angleequals(q, a) .. "$" end
  return table.concat(t, ", ")
end

C.trigequation = { raw = true, known = D.set("radius;at;axis;range;width;ticks;statement;limit;gap"), run = function(f, arg, O)
  setup(f, O)
  local fn, c, x = equation(arg)
  local lo, hi = range(O, 0, 360)
  local one, all = solutions(fn, c, lo, hi)
  local text, none = E.labeller(O)
  local S = frame(f, O, fn == "cos" and 90 or 0)
  local r, q = S.r, f.q
  local scale = O.width and num(O.width, 9) / 360 or rad(1) * r
  local top = fn == "tan" and max(num(O.limit, 2), abs(c) * 1.15) or max(1, abs(c))
  local G = { x = S.x + r + num(O.gap, O.values and 1.5 or 0.9) + 0.25 - lo * scale, y = S.y, s = scale, h = r, lo = lo, hi = hi }
  axes(f, S)
  f:tex("\\tkzDrawCircle" .. opt("euclid circle", O.rest) .. "(O,I)")
  grid(f, G, { up = top, dn = -top, skip = all })
  local ps, poles = pieces(fn, lo, hi, top)
  asymptotes(f, G, poles, top)
  for _, p in ipairs(ps) do plot(f, G, fn, "euclid " .. fn, p[1], p[2]) end
  -- Name der Loesung am Kreis: die erste mit derselben Richtung
  local function index(a) for i, b in ipairs(all) do if abs((b - a) % 360) < 1e-6 or abs((b - a) % 360 - 360) < 1e-6 then return i, b end end end
  local function named(i, a) return q.values and "$" .. angletext(q, a) .. "$" or "$" .. x .. "_{" .. i .. "}$" end
  for i, a in ipairs(one) do
    oncircle(f, S, "P_" .. i, a)
  end
  if fn == "tan" then
    f:object("L", "t_I", "circle:new(z.O, z.I):tangent_at(z.I)")
    f:lua("z.T = intersection(line:new(z.O, z.P_1), L.t_I)")
    f:new("T")
    f:tex("\\tkzDrawLine[euclid guide, add=0 and 0.1](" .. (cosd(one[1]) > 0 and "P_2" or "P_1") .. ",T)")
    f:segment("euclid tan", "I", "T")
  end
  for i, a in ipairs(one) do
    local k = index(a)
    if k then wedge(f, S, a, (0.2 + 0.16 * i) * r, nil, { fill = i == 1 and "euclid first angle" or false }) end
    f:segment("euclid radius", "O", "P_" .. i)
  end
  local left = fn == "tan" and n3(S.x + r) or n3(S.x - r - 0.45)
  draw(f, "euclid level", ("(%s,%s) -- %s"):format(left, n3(S.y + c * r), xy(G, hi, c)))
  if not none then
    local t = text("c", "$" .. "y=" .. E.show(q, c, max(q.digits, 2)) .. "$")
    if t then node(f, "euclid label, euclid level label", G.x + G.s * hi, S.y + c * r, t, "right") end
  end
  for i, a in ipairs(one) do
    f:points(nil, "P_" .. i)
    local k, b = index(a)
    if k and not none then outer(f, S, "P_" .. i, a + (fn == "tan" and 55 or 0), text("P_" .. i, named(k, b))) end
  end
  if fn == "tan" then f:points(nil, "T") end
  for i, a in ipairs(all) do
    local px = place(G, a, c)
    f:lua(("z.G_%d = point:new(%s, z.O.im + %s)"):format(i, number(px), number(c * r)))
    f:lua(("z.X_%d = point:new(z.G_%d.re, z.O.im)"):format(i, i))
    f:new("G_" .. i, "X_" .. i)
    if abs(c) > 0.02 then f:segment("euclid guide", "G_" .. i, "X_" .. i) end
    f:points(nil, "G_" .. i)
    if not none then f:pointlabel("X_" .. i, text("x_" .. i, named(i, a)), c < -1e-9 and "above" or "below") end
  end
  if O.statement ~= nil and K.bool(O.statement) then
    local s = "$\\" .. fn .. " " .. x .. "=" .. E.show(q, c, max(q.digits, 2)) .. "$: " .. solutiontext(q, fn, x, one, all, O.statement == "general")
    node(f, "euclid statement", (S.x - r + G.x + G.s * hi) / 2, S.y - max(top, 1) * r - 0.6, s)
  end
end }

--------------------------------------------------------------------------------
-- a sin(b(x-c))+d
--------------------------------------------------------------------------------
local function signed(q, x) return (x < 0 and "-" or "+") .. E.show(q, abs(x)) end
local function formula(q, fn, p)
  local a, b, c, d = p.a, p.b, p.c, p.d
  local x = "x"
  if c ~= 0 then x = "x" .. (c > 0 and "-" or "+") .. angletext(q, abs(c)) end
  if b ~= 1 then x = (b == -1 and "-" or E.show(q, b)) .. (c ~= 0 and "\\,(" .. x .. ")" or "\\," .. x) end
  local s = (a == 1 and "" or a == -1 and "-" or E.show(q, a) .. "\\,") .. "\\" .. fn
    .. ((c ~= 0 or b < 0) and "\\bigl(" .. x .. "\\bigr)" or "(" .. x .. ")")
  return s .. (d ~= 0 and signed(q, d) or "")
end
C.sinewave = { raw = true, known = D.set("a;b;c;d;at;axis;range;width;height;ticks;show;compare;statement"), run = function(f, arg, O)
  setup(f, O)
  local fn = functions(arg, "sin;cos;")[1]
  local q = f.q
  local text, none = E.labeller(O)
  local P, many, count = { a = 1, b = 1, c = 0, d = 0 }, nil, 1
  local lists = {}
  for _, k in ipairs({ "a", "b", "c", "d" }) do
    if O[k] ~= nil and O[k] ~= true then
      local l = {}
      for _, s in ipairs(K.splittop(K.stripbraces(O[k]))) do l[#l + 1] = num(s) end
      if #l == 0 then fail(k .. " ist keine Zahl") end
      if #l > 1 then
        if many then fail("Nur einer der Parameter a, b, c, d darf mehrere Werte haben") end
        if #l > 5 then fail("Hoechstens fuenf Werte fuer " .. k) end
        many, count, lists = k, #l, l
      else P[k] = l[1] end
    end
  end
  local curves = {}
  for i = 1, count do
    local p = { a = P.a, b = P.b, c = P.c, d = P.d }
    if many then p[many] = lists[i] end
    if p.b == 0 or p.a == 0 then fail("a und b duerfen nicht 0 sein") end
    curves[i] = p
  end
  local lo, hi = range(O, 0, 360)
  local at = type(O.at) == "string" and K.splittop(O.at:match("^%((.*)%)$") or O.at) or { 0, 0 }
  local h = num(O.height, 0.9)
  local G = { x = num(at[1], 0), y = num(at[2], 0), s = num(O.width, 9) / 360, h = h, lo = lo, hi = hi }
  local up, dn = 1, -1
  for _, p in ipairs(curves) do up, dn = max(up, p.d + abs(p.a)), min(dn, p.d - abs(p.a)) end
  local vals = {}
  local vs = max(1, math.ceil((up - dn) / 12))
  for k = math.ceil(dn / vs), floor(up / vs) do if k ~= 0 then vals[#vals + 1] = k * vs end end
  grid(f, G, { up = up, dn = dn, values = vals })
  local function curve(p, style)
    draw(f, "euclid graph, " .. style, ("plot[domain=%s:%s, samples=%d, smooth, variable=\\x] ({%s*\\x},{%s*(%s*%s(%s*(\\x-(%s)))+(%s))})"):format(n3(lo), n3(hi),
      max(30, min(400, floor((hi - lo) * abs(p.b) / 10) + 1)), short(G.s, 6), n3(h), number(p.a), fn, number(p.b), number(p.c), number(p.d)),
      ("shift={(%s,%s)}"):format(n3(G.x), n3(G.y)))
  end
  local plain = { a = 1, b = 1, c = 0, d = 0 }
  local p = curves[1]
  local changed = many or p.a ~= 1 or p.b ~= 1 or p.c ~= 0 or p.d ~= 0
  if changed and K.bool(O.compare, true) then curve(plain, "euclid original") end
  if many then
    for i, c in ipairs(curves) do curve(c, "euclid family " .. i) end
    if not none then
      for i, c in ipairs(curves) do
        local t = many == "c" and angletext(q, c.c) or E.show(q, c[many])
        t = text("curve " .. i, "$" .. many .. "=" .. t .. "$")
        if t then node(f, "euclid label, euclid family " .. i, G.x + G.s * hi + 0.6, G.y + h * up - 0.45 * (i - 1), t, "right") end
      end
    end
    return
  end
  curve(p, "euclid " .. fn .. (O.rest ~= "" and ", " .. O.rest or ""))
  -- Punkte: S Anfang, H erstes Extremum, E Ende einer Periode
  local per = 360 / abs(p.b)
  local start = p.c
  while start < lo - 1e-9 do start = start + per end
  while start - per >= lo - 1e-9 and start - per >= 0 do start = start - per end
  local peak = fn == "sin" and start + (p.b > 0 and 90 or 90) / abs(p.b) or start
  local ext = p.a * (fn == "sin" and p.b < 0 and -1 or 1)
  local function pt(n, t, v) local a, b = place(G, t, v) f:lua(("z.%s = point:new(%s, %s)"):format(n, number(a), number(b))) f:new(n) end
  local set = {}
  local show = O.show
  if show == nil or show == true then show = "amplitude,period,shift,midline" end
  for _, n in ipairs(K.splittop(K.stripbraces(show))) do set[trim(n)] = true end
  local s0 = fn == "sin" and p.d or p.d + p.a
  pt("S", start, s0) pt("E", start + per, s0) pt("H", peak, p.d + ext) pt("M", peak, p.d)
  local function arrow(a, b, t, where)
    if none then t = nil end
    f:tex("\\draw" .. opt("euclid measure") .. " " .. a .. " -- " .. (t and "node[euclid measure label, " .. where .. "] {" .. t .. "} " or "") .. b .. ";")
  end
  if set.midline and p.d ~= 0 then draw(f, "euclid guide", xy(G, lo, p.d) .. " -- " .. xy(G, hi, p.d)) end
  if set.amplitude and peak <= hi then arrow("(M)", "(H)", text("a", "$|a|=" .. E.show(q, abs(p.a)) .. "$"), "right") end
  if set.period and start + per <= hi + 1e-6 then
    local y = dn - (fn == "cos" and p.c ~= 0 and 0.95 or 0.75) / h
    draw(f, "euclid extension", ("(S) -- %s (E) -- %s"):format(xy(G, start, y), xy(G, start + per, y)))
    arrow(xy(G, start, y), xy(G, start + per, y), text("p", "$p=" .. angletext(q, per) .. "$"), "below")
  end
  if set.shift and p.c ~= 0 and p.c >= lo and p.c <= hi then
    local y = fn == "sin" and p.d or p.d + p.a
    if fn == "cos" then
      y = dn - 0.35 / h
      draw(f, "euclid extension", xy(G, p.c, p.d + p.a) .. " -- " .. xy(G, p.c, y))
    end
    arrow(xy(G, 0, y), xy(G, p.c, y), text("c", "$c=" .. angletext(q, p.c) .. "$"), fn == "cos" and (p.c > 0 and "left, pos=0" or "right, pos=0") or "above")
  end
  if set.midline and p.d ~= 0 then
    arrow(xy(G, hi, 0), xy(G, hi, p.d), text("d", "$d=" .. E.show(q, p.d) .. "$"), "right")
  end
  local pts = { "S", "H" }
  if start + per <= hi + 1e-6 then pts[3] = "E" end
  f:points(nil, table.unpack(pts))
  if K.bool(O.statement, false) then
    local s = "$f(x)=" .. formula(q, fn, p) .. "$"
    if not E.labelmode(O) then s = text("f", s) or "" end
    node(f, "euclid statement", G.x + G.s * (lo + hi) / 2, G.y + h * dn - (set.period and 1.5 or 0.55), s)
  end
end }

--------------------------------------------------------------------------------
-- Text: Tafel, exakte Werte, Loesungen
--------------------------------------------------------------------------------
T.trigtable = { known = D.set("angles;functions;layout;solution"), run = function(q, O)
  setup(q, O)
  local list = anglelist(O.angles, "0,30,45,60,90")
  local fns = functions(O.functions or "sin,cos,tan", "sin;cos;tan;cot;sec;csc;")
  local task = yes(O.solution)
  local rows = { { "$\\alpha$" }, { "$x$" } }
  for _, w in ipairs(list) do
    table.insert(rows[1], "$" .. E.show(q, w) .. "^\\circ$")
    table.insert(rows[2], "$" .. (pitext(w) or E.show(q, rad(w))) .. "$")
  end
  for _, fn in ipairs(fns) do
    local r = { "$\\" .. fn .. "\\alpha$" }
    for _, w in ipairs(list) do
      local s = best(q, fn, w)
      s = s and "$" .. s .. "$" or "--"
      if task then s = q.solutions and "\\textcolor{red!75!black}{" .. s .. "}" or "\\phantom{" .. s .. "}" end
      r[#r + 1] = s
    end
    rows[#rows + 1] = r
  end
  if O.layout == "rows" then -- ein Winkel je Zeile
    local t = {}
    for j = 1, #rows[1] do t[j] = {} for i = 1, #rows do t[j][i] = rows[i][j] end end
    rows = t
  end
  local out = {}
  for i, r in ipairs(rows) do out[i] = table.concat(r, " & ") .. "\\\\" end
  local rule = O.layout == "rows" and 1 or 2
  out[rule] = out[rule] .. "\\hline"
  return "\\begingroup\\renewcommand\\arraystretch{1.5}\\begin{tabular}{c|" .. ("c"):rep(#rows[1] - 1) .. "}"
    .. table.concat(out, " ") .. "\\end{tabular}\\endgroup"
end }
T.exactvalue = { known = {}, run = function(q)
  local fn, w = q.arg:match("^%s*\\?(%a%a%a)%s*(.-)%s*$")
  if not value[fn or ""] then fail("Ausdruck wie sin(60) erwartet") end
  w = num(K.stripbraces(w):match("^%((.*)%)$") or w)
  if not w then fail("Winkel fehlt") end
  local s = best(q, fn, w)
  if not s then return "\\ensuremath{\\text{--}}" end
  return "\\ensuremath{" .. (exacttext(fn, w) and "" or "\\approx ") .. s .. "}"
end }
T.trigsolutions = { known = D.set("range;axis;general"), run = function(q, O)
  setup(q, O)
  local fn, c, x = equation(q.arg)
  local lo, hi = range(O, 0, 360)
  local one, all = solutions(fn, c, lo, hi)
  return solutiontext(q, fn, x, one, all, yes(O.general))
end }
-- Bausteine fuer hhgym-euclid-addition.lua
E.trig = { frame = frame, axes = axes, oncircle = oncircle, outer = outer, wedge = wedge, draw = draw, node = node, setup = setup,
  sind = sind, cosd = cosd, n3 = n3 }
require("hhgym-euclid-addition")
return E
