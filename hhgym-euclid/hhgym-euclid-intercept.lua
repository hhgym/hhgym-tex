-- hhgym-euclid-intercept.lua -- Strahlensaetze, Aehnlichkeit, Teilen von Strecken (Bibliothek intercept)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local E = require("hhgym-euclid")
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local key, suffix, number, short, opt = E.key, E.suffix, E.number, E.short, E.opt
local dist, dir, cross, angle = E.dist, E.dir, E.cross, E.angle
local num, trim = D.reader("hhgym-euclid").num, K.trim
local rad, abs, min, max = math.rad, math.abs, math.min, math.max
local C = E.commands
local function fail(s) error(s, 0) end
local function z(n) return "z." .. key(n) end
local function yes(v) return K.bool(v, false) end
local function given(v) return v ~= nil and v ~= true and tostring(v) or nil end

--------------------------------------------------------------------------------
-- gemeinsame Teile
--------------------------------------------------------------------------------
-- Strecke in Formeln: \overline{ZA'}; c = Farbe 1 oder 2 eines Verhaeltnisses
local colours = { "red!80!black", "blue!65!cyan!85!black" }
local function over(A, B, c)
  local s = "\\overline{" .. E.mathname(A) .. E.mathname(B) .. "}"
  return c and "\\textcolor{" .. colours[c] .. "}{" .. s .. "}" or s
end
local function frac(a, b) return "\\dfrac{" .. a .. "}{" .. b .. "}" end
local function eq(q, x, d)
  d = d or q.digits
  return (abs(tonumber(short(x, d)) - x) < 1e-7 and "=" or "\\approx ") .. E.show(q, x, d)
end
local function length(q, x) -- "=3 cm" oder "\approx 3,33 cm"
  return eq(q, x) .. (q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}" or "")
end
-- alle Punkte da, keiner da (dann entsteht das Beispiel), sonst Fehler
local function present(P)
  local n = 0
  for _, p in ipairs(P) do if E.point(p) then n = n + 1 end end
  if n > 0 and n < #P then fail("Von den Punkten " .. table.concat(P, ", ") .. " gibt es nur " .. n) end
  return n > 0
end
-- find={ZA',AB} -> Menge
local function set(v)
  local s = {}
  if type(v) == "string" and K.bool(v, true) then for _, n in ipairs(K.splittop(K.stripbraces(v))) do s[trim(n)] = true end end
  return s
end
-- Text einer Strecke: eigener Text, Zahlenwert bei values, Fragezeichen oder Loesung bei find
local function lengthtext(f, text, find, k, x, show)
  local q, own = f.q, text(k)
  local v = E.length(q, x)
  if find[k] then
    v = q.solutions and "\\textcolor{red!75!black}{" .. v .. "}" or "{?}"
  elseif not (q.values and show) then return own end
  if own then return E.equals(own, v) end
  return find[k] and "$" .. v .. "$" or text(k, "$" .. v .. "$")
end
local origin = E.origin

--------------------------------------------------------------------------------
-- Strahlensaetze
--------------------------------------------------------------------------------
-- Je Satz die Strecken der beiden Farben: oben, unten im ersten und im zweiten Bruch
local theorems = {
  first = { "ZA", "ZA'", "ZB", "ZB'" },
  parts = { "ZA", "AA'", "ZB", "BB'" },
  second = { "AB", "A'B'", "ZA", "ZA'" },
  converse = { "ZA", "ZA'", "ZB", "ZB'" },
  counterexample = { "AB", "A'B''", "ZA", "ZA'" },
  none = {},
}
C.intercept = { args = 5, free = true, known = D.set("theorem;figure;factor;a;b;angle;rotate;at;extend;statement"), run = function(f, P, O)
  local q = f.q
  local theorem = given(O.theorem) or "first"
  local use = theorems[theorem] or fail("theorem: first, parts, second, converse, counterexample oder none, nicht " .. theorem)
  local cross_ = O.figure == "X"
  if O.figure ~= nil and O.figure ~= "X" and O.figure ~= "V" then fail("figure: V oder X") end
  local counter = theorem == "counterexample"
  local Z, A, B, A1, B1 = table.unpack(P)
  local k = num(O.factor, 1.7)
  if k <= 0 or abs(k - 1) < 1e-6 and not cross_ then fail("factor muss positiv und bei der V-Figur ungleich 1 sein") end
  if not present({ Z, A, B }) then
    local a, b = num(O.a, counter and 2.6 or 2.2), num(O.b, counter and 1.5 or 2.6)
    local w, t = num(O.angle, counter and 35 or 40), num(O.rotate, 0)
    if a <= 0 or b <= 0 or w <= 0 or w >= 180 then fail("a und b muessen positiv sein, angle zwischen 0 und 180 Grad") end
    f:lua(z(Z) .. " = " .. origin(O))
    f:lua(("%s = %s + point:polar_deg(%s, %s)"):format(z(A), z(Z), number(a), number(t)))
    f:lua(("%s = %s + point:polar_deg(%s, %s)"):format(z(B), z(Z), number(b), number(t + w)))
    f:new(Z, A, B)
  elseif abs(cross(Z, A, B)) < 1e-6 then fail("Die Punkte " .. Z .. ", " .. A .. ", " .. B .. " liegen auf einer Geraden") end
  f:lua(("%s, %s = %s:homothety(%s, %s, %s)"):format(z(A1), z(B1), z(Z), number(cross_ and -k or k), z(A), z(B)))
  f:new(A1, B1)
  -- Gegenbeispiel: zweiter Schnitt des Kreises um A' durch B' mit der Geraden ZB
  local B2 = B1:gsub("'+$", "") .. "''"
  if counter then
    f:lua(("%s = 2 * %s:projection(%s) - %s"):format(z(B2), f:line(Z, B), z(A1), z(B1)))
    f:new(B2)
    local same = math.cos(dir(Z, B2) - dir(Z, B1)) > 0
    if not same or dist(Z, B2) < 0.1 or dist(B1, B2) < 0.1 then fail("Kein Gegenbeispiel mit diesen Massen: angle kleiner oder a groesser waehlen") end
  end
  local text = E.labeller(O)
  local find = set(O.find)
  local name = { Z = Z, A = A, B = B, ["A'"] = A1, ["B'"] = B1, ["B''"] = B2 }
  local function ends(s) local u, v = s:match("^(%a'*)(%a'*)$") return name[u], name[v] end

  -- Geraden
  local e = num(O.extend, 0.5)
  local function through(style, U, V, u, v) -- Gerade durch U, V, um u und v cm verlaengert
    local d = dist(U, V)
    f:tex(("\\tkzDrawLine%s(%s,%s)"):format(opt(style, O.rest, ("add=%s and %s"):format(short(u / d, 3), short(v / d, 3))), U, V))
  end
  for _, p in ipairs({ { A, A1 }, { B, B1 } }) do
    if cross_ then through("euclid side", p[1], p[2], e, e)
    else
      local far = k > 1 and p[2] or p[1]
      if counter and p[1] == B and dist(Z, B2) > dist(Z, far) then far = B2 end
      through("euclid side", Z, far, 0, e)
    end
  end
  through("euclid parallel", A, B, 0.6 * e, 0.6 * e)
  through(counter and "euclid parallel, euclid second" or "euclid parallel", A1, B1, 0.6 * e, 0.6 * e)
  if counter then
    local turn = E.short(math.deg(dir(A1, B1)), 3)
    local x = (math.deg(dir(A1, B2) - dir(A1, B1)) + 180) % 360 - 180
    f:tex(("\\draw[euclid compass] ($(%s)+(%s:%s)$) arc[start angle=%s, end angle=%s, radius=%s];"):format(A1, short(math.deg(dir(A1, B1)) - (x > 0 and 6 or -6), 3),
      short(dist(A1, B1), 3), short(turn - (x > 0 and 6 or -6), 3), short(turn + x + (x > 0 and 6 or -6), 3), short(dist(A1, B1), 3)))
    through("euclid parallel", A1, B2, 0, 0.6 * e)
  end

  -- Verhaeltnisse: gleiche Farbe = gleiche Stelle im Bruch. Liegt eine Strecke auf einer
  -- anderen, kommt sie als Pfeil daneben.
  f:next()
  local drawn = {}
  local function beside(s, U, V)
    local other = s:match("^ZA") and B or A
    return (cross(U, V, other) > 0 and 1 or -1) * (q.values and 0.85 or 0.5)
  end
  for i, s in ipairs(use) do
    local U, V = ends(s)
    local c = (i - 1) % 2 + 1
    local t = lengthtext(f, text, find, s, dist(U, V), true)
    local third = (s == "ZA'" or s == "ZB'") and not cross_ or (s == "AA'" or s == "BB'") and cross_
    if third then f:measure(U, V, beside(s, U, V), t, "euclid ratio " .. c)
    else
      f:segment("euclid ratio " .. c, U, V)
      local away = (s == "AB" or s:match("^A'B")) and Z or s:match("^[ZA]A") and B or A
      f:segmentlabel(U, V, t, away)
    end
    drawn[s] = true
  end
  -- weitere Texte und gesuchte Strecken, die der Satz nicht benutzt
  for _, s in ipairs({ "ZA", "ZB", "AB", "A'B'", "AA'", "BB'", "ZA'", "ZB'" }) do
    if not drawn[s] then
      local U, V = ends(s)
      local t = lengthtext(f, text, find, s, dist(U, V))
      local long = (s == "ZA'" or s == "ZB'") and not cross_ or (s == "AA'" or s == "BB'") and cross_
      if t and long then f:measure(U, V, beside(s, U, V) * (theorem == "none" and 1 or 2), t)
      else f:segmentlabel(U, V, t, (s == "AB" or s == "A'B'") and Z or s:match("^[ZA]A") and B or A) end
    end
  end
  f.step = 1
  f:points(nil, Z, A, B, A1, B1, counter and B2 or nil)
  -- Namen in den groesseren freien Winkel zwischen Strahl und Verlaengerung der Parallelen
  local function namepoint(p, other)
    local u, back = dir(other, p), dir(p, Z)
    local function gap(v) return (math.deg(v - u) + 180) % 360 - 180 end
    local x = gap(back)
    -- vor einer beschrifteten Strecke lieber nach aussen
    local busy = q.values and not cross_ and dist(Z, p) > max(dist(Z, A), dist(Z, B)) and abs(x) < 105
    if abs(x) < 90 or busy then x = gap(back + math.pi) end
    f:pointname(p, text, E.side(u + rad(x / 2)))
  end
  namepoint(A, B) namepoint(B, A) namepoint(A1, B1) namepoint(B1, A1)
  if counter then namepoint(B2, A1) end
  local bis = (cross_ and math.pi / 2 or math.pi) + math.atan(math.sin(dir(Z, A)) + math.sin(dir(Z, B)), math.cos(dir(Z, A)) + math.cos(dir(Z, B)))
  f:pointname(Z, text, E.side(bis))

  -- Aussage
  if theorem == "none" then return end
  f.step = f.steps
  local function part(i) local U, V = ends(use[i]) return over(U, V, (i - 1) % 2 + 1), dist(U, V) end
  local a, la = part(1) local b, lb = part(2) local c, lc = part(3) local d, ld = part(4)
  local ratio = frac(a, b) .. "=" .. frac(c, d) .. (q.values and next(find) == nil and eq(q, la / lb) or "")
  local AB, CD = E.mathname(A) .. E.mathname(B), E.mathname(A1) .. E.mathname(B1)
  local lines
  if theorem == "converse" then lines = { "$" .. ratio .. "\\quad\\Rightarrow\\quad " .. AB .. "\\parallel " .. CD .. "$" }
  elseif counter then
    lines = { "$" .. ratio .. "$," .. (q.lang == "de" and " aber " or " but ") .. "$" .. AB .. "\\nparallel " .. E.mathname(A1) .. E.mathname(B2) .. "$" }
  else lines = { "$" .. AB .. "\\parallel " .. CD .. "\\quad\\Rightarrow\\quad " .. ratio .. "$" } end
  E.below(f, O, { Z, A, B, A1, B1, counter and B2 or nil }, lines, 0.95)
end }

--------------------------------------------------------------------------------
-- beliebig viele Strahlen und Parallelen
--------------------------------------------------------------------------------
local function list(v) -- "{1,1.5,-2}" -> Zahlen
  local t = {}
  for _, s in ipairs(K.splittop(K.stripbraces(tostring(v)))) do
    t[#t + 1] = num(s) or fail("Zahl erwartet, nicht " .. trim(s))
  end
  return t
end
C.interceptlines = { free = true, known = D.set("figure;parallels;factors;angle;angles;a;b;rotate;at;extend;naming;ratio;statement"), run = function(f, P, O)
  local q = f.q
  if #P < 3 then fail("Scheitel und mindestens zwei Strahlen erwartet, zum Beispiel {Z,A,B,C}") end
  local Z, R = P[1], { table.unpack(P, 2) }
  local n = #R
  if O.figure ~= nil and O.figure ~= "X" and O.figure ~= "V" then fail("figure: V oder X") end

  -- Lage der Parallelen: die erste geht durch die genannten Punkte, Faktor 1
  local k = given(O.factors) and list(O.factors)
  if not k then
    local m = num(O.parallels, 3)
    if m < 2 or m ~= math.floor(m) then fail("parallels: ganze Zahl ab 2") end
    k = {}
    local near = O.figure == "X" and math.ceil(m / 2) or m
    for i = 1, m do k[i] = i <= near and 1 + 0.6 * (i - 1) or -1.3 - 0.6 * (i - near - 1) end
  elseif O.figure == "X" or O.parallels ~= nil then fail("factors legt Anzahl und Lage fest; parallels und figure weglassen (negative Faktoren: andere Seite)") end
  local m, reach, back = #k, 1, 0
  if m < 2 then fail("factors: mindestens zwei Werte") end
  if abs(k[1] - 1) > 1e-9 then fail("factors: der erste Wert ist 1, die Parallele durch die genannten Punkte") end
  for i, x in ipairs(k) do
    if abs(x) < 1e-6 then fail("factors: 0 ist nicht erlaubt") end
    for j = 1, i - 1 do if abs(x - k[j]) < 1e-6 then fail("factors: der Wert " .. short(x) .. " kommt doppelt vor") end end
    reach, back = max(reach, x), min(back, x)
  end

  -- Punkte der ersten Parallelen
  local first, last = R[1], R[n]
  if not present(P) then
    local w = given(O.angles) and list(O.angles)
    if w and #w ~= n then fail("angles: " .. n .. " Winkel erwartet, " .. #w .. " angegeben") end
    if not w then
      local all = num(O.angle, 15 * n + 15)
      if all <= 0 or all >= 180 then fail("angle muss zwischen 0 und 180 Grad liegen") end
      w = {}
      for i = 1, n do w[i] = all * (i - 1) / (n - 1) end
    end
    for i = 2, n do if w[i] <= w[i - 1] then fail("angles: Winkel der Groesse nach angeben") end end
    if w[n] - w[1] >= 180 then fail("angles: alle Strahlen muessen in einer Halbebene liegen") end
    local size = min(2.6, 6.5 / (reach - back))
    local a, b, t = num(O.a, size), num(O.b, size * 1.15), num(O.rotate, 0)
    if a <= 0 or b <= 0 then fail("a und b muessen positiv sein") end
    f:lua(z(Z) .. " = " .. origin(O))
    f:lua(("%s = %s + point:polar_deg(%s, %s)"):format(z(first), z(Z), number(a), number(w[1] + t)))
    f:lua(("%s = %s + point:polar_deg(%s, %s)"):format(z(last), z(Z), number(b), number(w[n] + t)))
    f:new(Z, first, last)
    for i = 2, n - 1 do
      f:lua(("%s = intersection(%s, line:new(%s, %s + point:polar_deg(1, %s)))"):format(z(R[i]), f:line(first, last), z(Z), z(Z), number(w[i] + t)))
      f:new(R[i])
    end
  else
    if abs(cross(Z, first, last)) < 1e-6 then fail("Die Punkte " .. Z .. ", " .. first .. ", " .. last .. " liegen auf einer Geraden") end
    for i = 2, n - 1 do
      if abs(cross(first, last, R[i])) > 1e-4 * dist(first, last) then fail("Der Punkt " .. R[i] .. " liegt nicht auf der Geraden " .. first .. last) end
    end
  end

  -- Punkte der weiteren Parallelen: A', A'' oder mit naming=index A_1, A_2
  -- (tkz-elements kennt hoechstens zwei Striche)
  if O.naming ~= nil and O.naming ~= "index" and O.naming ~= "primes" then fail("naming: primes oder index") end
  if O.naming == "primes" and m > 3 then fail("naming=primes geht nur bis 3 Parallelen, sonst index") end
  local index = O.naming == "index" or O.naming == nil and m > 3
  local X = { R }
  local all = { Z, table.unpack(R) }
  for j = 2, m do
    local from, to = {}, {}
    X[j] = {}
    for i, r in ipairs(R) do
      X[j][i] = index and r .. "_" .. (j - 1) or r .. ("'"):rep(j - 1)
      from[i], to[i] = z(r), z(X[j][i])
      all[#all + 1] = X[j][i]
    end
    f:lua(("%s = %s:homothety(%s, %s)"):format(table.concat(to, ", "), z(Z), number(k[j]), table.concat(from, ", ")))
    f:new(table.unpack(X[j]))
  end
  local text, find = E.labeller(O), set(O.find)

  -- alle Strecken der Figur unter ihrem Namen: Punkte einer Geraden der Reihe nach
  local seg, order = {}, {}
  local function collect(L, ref)
    local s, e = L[1], L[2]
    local w = dir(s, e)
    local function pos(p) local x, y = E.point(p), E.point(s) return (x.re - y.re) * math.cos(w) + (x.im - y.im) * math.sin(w) end
    table.sort(L, function(u, v) return pos(u) < pos(v) end)
    local l = { ref = ref, drawn = {}, beside = 0 }
    for i = 1, #L do for j = i + 1, #L do
      local t = { L[i], L[j], line = l, from = i, to = j }
      order[#order + 1] = L[i] .. L[j]
      seg[L[i] .. L[j]] = t
      seg[L[j] .. L[i]] = { L[j], L[i], line = l, from = i, to = j }
    end end
  end
  for i, r in ipairs(R) do
    local L = { Z }
    for j = 1, m do L[#L + 1] = X[j][i] end
    collect(L, i <= n / 2 and last or first)
  end
  for j = 1, m do collect({ table.unpack(X[j]) }, Z) end

  -- Geraden
  local e = num(O.extend, 0.5)
  local function through(style, U, V)
    local d = dist(U, V)
    f:tex(("\\tkzDrawLine%s(%s,%s)"):format(opt(style, O.rest, ("add=%s and %s"):format(short(U == Z and 0 or e / d, 3), short(e / d, 3))), U, V))
  end
  local far, near = 1, nil
  for j = 1, m do
    if k[j] == reach then far = j end
    if k[j] == back then near = j end
  end
  for i = 1, n do through("euclid side", near and X[near][i] or Z, X[far][i]) end
  for j = 1, m do through("euclid parallel", X[j][1], X[j][n]) end

  -- Verhaeltnisse, zum Beispiel ratio={AB,BC,A'B',B'C'}
  f:next()
  local use = {}
  if given(O.ratio) == "none" then use = {}
  elseif given(O.ratio) then for _, s in ipairs(K.splittop(K.stripbraces(O.ratio))) do use[#use + 1] = trim(s) end
  elseif n > 2 then use = { R[1] .. R[2], R[2] .. R[3], X[2][1] .. X[2][2], X[2][2] .. X[2][3] }
  elseif m > 2 and k[3] > 0 then
    for i = 1, 2 do use[#use + 1] = X[1][i] .. X[2][i] use[#use + 1] = X[2][i] .. X[3][i] end
  else use = { Z .. R[1], Z .. X[2][1], Z .. R[2], Z .. X[2][2] } end
  if #use % 2 == 1 or #use == 2 then fail("ratio: 4, 6, 8, ... Strecken erwartet, immer Zaehler und Nenner") end
  local outside = false
  local function draw(s, t, style, plain)
    local v = seg[s]
    local l = v.line
    local free = true
    for _, d in ipairs(l.drawn) do if v.from < d[2] and d[1] < v.to then free = false end end
    if plain and v.to - v.from > 1 then free = false end
    if free then
      l.drawn[#l.drawn + 1] = { v.from, v.to }
      if style then f:segment(style, v[1], v[2]) end
      if l.ref ~= Z then f:segmentlabel(v[1], v[2], t, l.ref)
      -- Parallelen: Text auf die Strecke, flache auf der Seite von Z (die Punktnamen stehen aussen)
      elseif t and abs(math.sin(dir(v[1], v[2]))) > 0.75 then
        f:tex(("\\path (%s) -- node[euclid measure label] {%s} (%s);"):format(v[1], t, v[2]))
      elseif cross(v[1], v[2], Z) > 0 then f:segmentlabel(v[1], v[2], t)
      else f:segmentlabel(v[2], v[1], t) end
    else
      l.beside, outside = l.beside + 1, true
      f:measure(v[1], v[2], (cross(v[1], v[2], l.ref) > 0 and 1 or -1) * ((q.values and 0.35 or 0) + 0.5 * l.beside), t, style)
    end
  end
  local done, value = {}, nil
  for i, s in ipairs(use) do
    local v = seg[s] or fail("ratio: " .. s .. " ist keine Strecke dieser Figur")
    if done[s] then fail("ratio: " .. s .. " kommt doppelt vor") end
    done[s], done[v[2] .. v[1]] = true, true
    if i % 2 == 0 then
      local u = seg[use[i - 1]]
      local x = dist(u[1], u[2]) / dist(v[1], v[2])
      if value and abs(x / value - 1) > 1e-5 then fail("ratio: " .. use[1] .. ":" .. use[2] .. " und " .. use[i - 1] .. ":" .. s .. " sind verschieden") end
      value = value or x
    end
    draw(s, lengthtext(f, text, find, s, dist(v[1], v[2]), true), "euclid ratio " .. (i - 1) % 2 + 1)
  end
  for s in pairs(find) do if not seg[s] then fail("find: " .. s .. " ist keine Strecke dieser Figur") end end
  -- weitere Texte und gesuchte Strecken
  for _, s in ipairs(order) do
    if not done[s] then
      local v = seg[s]
      local r = v[2] .. v[1]
      if text(r) or find[r] then s, v = r, seg[r] end
      local t = lengthtext(f, text, find, s, dist(v[1], v[2]))
      if t then draw(s, t, nil, true) end
    end
  end

  f.step = 1
  f:points(nil, table.unpack(all))
  -- Namen in den groesseren Winkel zwischen Strahl nach aussen und Parallele
  for j = 1, m do
    for i = 1, n do
      local p = X[j][i]
      local out = dir(Z, p)
      local along = dir(X[j][1], X[j][n])
      local x = (math.deg(along - out) + 180) % 360 - 180
      if abs(x) < 90 then x = x > 0 and x - 180 or x + 180 end
      f:pointname(p, text, E.side(out + rad(x / 2)))
    end
  end
  local u, v = dir(Z, first), dir(Z, last)
  f:pointname(Z, text, E.side((near and math.pi / 2 or math.pi) + math.atan(math.sin(u) + math.sin(v), math.cos(u) + math.cos(v))))

  -- Aussage
  if #use == 0 then return end
  f.step = f.steps
  local lines, ratio = {}, {}
  for j = 1, m do lines[j] = E.mathname(X[j][1]) .. E.mathname(X[j][n]) end
  for i = 1, #use, 2 do
    local a, b = seg[use[i]], seg[use[i + 1]]
    ratio[#ratio + 1] = frac(over(a[1], a[2], 1), over(b[1], b[2], 2))
  end
  local left = "$" .. table.concat(lines, "\\parallel ")
  local right = "\\Rightarrow\\quad " .. table.concat(ratio, "=") .. (q.values and next(find) == nil and eq(q, value) or "") .. "$"
  local two = m + #ratio > 4
  E.below(f, O, all, two and { left .. "$", "\\rule{0pt}{20pt}$" .. right } or { left .. "\\quad" .. right }, (two and 0.75 or 0.95) + (outside and 0.5 or 0))
end }

--------------------------------------------------------------------------------
-- zentrische Streckung
--------------------------------------------------------------------------------
local example = { { 1.7, 0.2 }, { 2.9, 0.7 }, { 1.9, 1.7 }, { 1.1, 1.3 } }
C.dilation = { free = true, known = D.set("factor;image;rays;at;statement"), run = function(f, P, O)
  local q = f.q
  local k = num(O.factor, 1.8)
  if abs(k) < 1e-9 then fail("factor darf nicht 0 sein") end
  if #P < 2 then fail("Zentrum und mindestens ein Punkt erwartet, zum Beispiel {Z,A,B,C}") end
  local Z, V, W = P[1], { table.unpack(P, 2) }, {}
  if not present(P) then
    if #V > #example then fail("Das Beispiel hat hoechstens 4 Ecken; sonst die Punkte vorher anlegen") end
    f:lua(z(Z) .. " = " .. origin(O))
    f:new(Z)
    for i, v in ipairs(V) do
      f:lua(("%s = %s + point:new(%s, %s)"):format(z(v), z(Z), number(example[i][1]), number(example[i][2])))
      f:new(v)
    end
  end
  local own = type(O.image) == "string" and E.names(O.image) or {}
  local from, to = {}, {}
  for i, v in ipairs(V) do W[i] = own[i] or v .. "'" from[i], to[i] = z(v), z(W[i]) end
  f:lua(("%s = %s:homothety(%s, %s)"):format(table.concat(to, ", "), z(Z), number(k), table.concat(from, ", ")))
  f:new(table.unpack(W))
  local text = E.labeller(O)
  local find = set(O.find)
  local function shape(L, style)
    if #L == 1 then return end
    if #L == 2 then f:segment(style, L[1], L[2], O.rest) return end
    f:tex("\\tkzDrawPolygon" .. opt(style, O.rest) .. "(" .. table.concat(L, ",") .. ")")
  end
  local function lengths(L, keys)
    if #L == 1 then return end
    for i = 1, #L == 2 and 1 or #L do
      local a, b = i, i % #L + 1
      f:segmentlabel(L[a], L[b], lengthtext(f, text, find, L[a] .. L[b], dist(L[a], L[b]), true), L[b % #L + 1] ~= L[a] and L[b % #L + 1] or Z)
    end
  end
  if #V > 2 then f:tex("\\tkzFillPolygon[euclid original area](" .. table.concat(V, ",") .. ")") end
  shape(V, "euclid side") lengths(V)
  f:points(nil, Z, table.unpack(V))
  f:next()
  if K.bool(O.rays, true) then
    for i, v in ipairs(V) do
      if k < 0 then f:segment("euclid helper", v, W[i]) else f:segment("euclid helper", Z, abs(k) > 1 and W[i] or v) end
    end
  end
  f:next()
  if #V > 2 then f:tex("\\tkzFillPolygon[euclid image area](" .. table.concat(W, ",") .. ")") end
  shape(W, "euclid side, euclid image") lengths(W)
  f:points("euclid point, euclid image", table.unpack(W))
  -- Namen: Ecken nach aussen, einzelne Punkte und Strecken weg vom Zentrum
  if #V > 2 then
    f.step = 1 f:vertices(V, text)
    f.step = 3 f:vertices(W, text)
  else
    for i, v in ipairs(V) do
      local w = dir(Z, v) + (i == 1 and -1 or 1) * (#V == 2 and cross(Z, V[1], V[2]) < 0 and -1 or 1) * math.pi / 2
      f.step = 1 f:pointname(v, text, E.side(w))
      f.step = 3 f:pointname(W[i], text, E.side(k < 0 and w + math.pi or w))
    end
  end
  f.step = 1
  local x, y = 0, 0
  for _, v in ipairs(V) do x, y = x + math.cos(dir(Z, v)), y + math.sin(dir(Z, v)) end
  f:pointname(Z, text, E.side(math.atan(y, x) + (k < 0 and math.pi / 2 or math.pi)))
  f.step = 3
  local n = E.show(q, abs(k), max(q.digits, 2))
  local s = "$" .. over(Z, W[1]) .. "=" .. n .. "\\cdot" .. over(Z, V[1])
  if #V > 1 then s = s .. ",\\quad " .. over(W[1], W[2]) .. "=" .. n .. "\\cdot" .. over(V[1], V[2]) end
  if #V > 2 then s = s .. ",\\quad F'=" .. n .. "^2\\cdot F" end
  local all = { Z }
  for i, v in ipairs(V) do all[#all + 1] = v all[#all + 1] = W[i] end
  E.below(f, O, all, { s .. "$" }, 0.7)
end }

--------------------------------------------------------------------------------
-- aehnliche Dreiecke
--------------------------------------------------------------------------------
local cases = {
  aa = { angles = { 1, 2 }, sides = {}, "WW", "AA" },
  sas = { angles = { 3 }, sides = { 1, 2 }, "SWS", "SAS" },
  sss = { angles = {}, sides = { 1, 2, 3 }, "SSS", "SSS" },
  ssa = { angles = { 1 }, sides = { 1, 3 }, "SsW", "SsA" },
}
local greek, latin = { "alpha", "beta", "gamma" }, { "a", "b", "c" }
C.similar = { args = 3, free = true, known = D.set(E.trianglekeys .. ";factor;turn;flip;gap;theorem;image;statement"), run = function(f, P, O)
  local q = f.q
  local k = num(O.factor, 1.5)
  if k <= 0 then fail("factor muss positiv sein") end
  local case = given(O.theorem)
  if case and not cases[case] then fail("theorem: aa, sas, sss oder ssa, nicht " .. case) end
  local had = E.build(f, P, O, { a = "2", b = "1.7", c = "2.5" })
  if case == "ssa" and dist(P[2], P[3]) < dist(P[1], P[2]) - 1e-6 then fail("ssa: die Seite a muss mindestens so lang sein wie c") end
  local own = type(O.image) == "string" and E.names(O.image) or {}
  local Q = {}
  for i = 1, 3 do Q[i] = own[i] or P[i] .. "'" end
  -- Bild rechts daneben auf gleicher Hoehe: erst in Zahlen rechnen, dann A' setzen
  local t, flip = num(O.turn, 0), yes(O.flip)
  local base = E.point(P[1])
  local x1, y1, u, v = -math.huge, math.huge, math.huge, math.huge
  local along = dir(P[1], P[2])
  for i = 1, 3 do
    local p = E.point(P[i])
    x1, y1 = max(x1, p.re), min(y1, p.im)
    local r, w = i == 1 and 0 or k * dist(P[1], P[i]), i == 1 and 0 or dir(P[1], P[i])
    if flip then w = 2 * along - w end
    w = w + rad(t)
    u, v = min(u, r * math.cos(w)), min(v, r * math.sin(w))
  end
  f:lua(("%s = point:new(%s, %s)"):format(z(Q[1]), number(tonumber(short(x1 + num(O.gap, q.values and 2.2 or 1.2) - u, 4))), number(tonumber(short(y1 - v, 4)))))
  for i = 2, 3 do
    f:lua(("%s = %s + (%s - %s) * point:polar_deg(%s, %s)"):format(z(Q[i]), z(Q[1]), z(P[i]), z(P[1]), number(k), number(t)))
  end
  if flip then f:lua(z(Q[3]) .. " = " .. f:line(Q[1], Q[2]) .. ":reflection(" .. z(Q[3]) .. ")") end
  f:new(table.unpack(Q))

  -- Texte des zweiten Dreiecks: labels={a'=$x$, alpha'=, A'=$S$}
  local mode, m = E.labelmode(O)
  local text = E.labeller(O)
  local O2 = setmetatable({}, { __index = O })
  if mode ~= "none" then
    local t2 = { mode == "points" and "points" or nil }
    for n, s in pairs(m) do
      local b = n:match("^(%l+)'$")
      if b then t2[#t2 + 1] = b .. "={" .. (s == true and "" or s) .. "}"
      elseif n:match("^%u") then t2[#t2 + 1] = n .. "={" .. (s == true and "" or s) .. "}" end
    end
    O2.labels = #t2 > 0 and table.concat(t2, ",") .. (mode and "" or ",x=") or true
  end
  local find = set(O.find)
  local used = case and cases[case] or { angles = { 1, 2, 3 }, sides = {} }
  local fill = { "euclid first angle", "euclid second angle", "euclid third angle" }
  local function triangle(T, o, second)
    local tx = E.labeller(o)
    local pick = {}
    for n in pairs(find) do local b = second and n:match("^(%l+)'$") or not second and n:match("^%l+$") if b then pick[#pick + 1] = b end end
    for _, i in ipairs(used.angles) do
      local a, b = T[i % 3 + 1], T[(i + 1) % 3 + 1]
      if not pick[greek[i]] then
        local w = angle(a, T[i], b)
        f:angle(a, T[i], b, { text = tx(greek[i], q.values and "$" .. E.degrees(q, w) .. "$" or E.anglename(P, i)), fill = fill[i], right = false })
      end
    end
    local o2 = setmetatable({ angles = "none", ["mark right angle"] = "false", find = #pick > 0 and table.concat(pick, ",") or "none", given = "none" }, { __index = o })
    if #used.sides > 0 then
      local s = {}
      for _, i in ipairs(used.sides) do s[#s + 1] = latin[i] end
      o2.given = table.concat(s, ",")
    end
    E.dressed(f, T, o2, nil)
  end
  triangle(P, O)
  f:next()
  triangle(Q, O2, true)
  f:next()
  local r = {}
  local function inner(s) return trim((s:gsub("%$", ""))) end
  for _, i in ipairs(case and #used.sides > 0 and used.sides or { 1, 2, 3 }) do r[#r + 1] = frac(inner(E.sidename(Q, i)), inner(E.sidename(P, i))) end
  local function tri(T) return "\\triangle " .. E.mathname(T[1]) .. E.mathname(T[2]) .. E.mathname(T[3]) end
  local ratio = table.concat(r, "=") .. (next(find) and not q.solutions and "" or eq(q, k))
  local sim = tri(P) .. "\\sim " .. tri(Q)
  local lines
  if not case then lines = { "$" .. sim .. ":\\quad " .. ratio .. "$" }
  else
    local reason = {}
    for _, i in ipairs(used.angles) do local g = inner(E.anglename(P, i)) reason[#reason + 1] = g .. "=" .. inner(E.anglename(Q, i)) end
    if #used.sides > 0 then table.insert(reason, 1, ratio) end
    lines = { used[q.lang == "de" and 1 or 2] .. ": $" .. table.concat(reason, ",\\ ") .. "\\quad\\Rightarrow\\quad " .. sim .. "$" }
  end
  E.below(f, O, { P[1], P[2], P[3], Q[1], Q[2], Q[3] }, lines, 0.75)
end }

--------------------------------------------------------------------------------
-- Mittelparallele im Dreieck: von A aus gesehen, parallel zu BC
--------------------------------------------------------------------------------
C.midsegment = { args = 3, known = D.set("marks;statement"), run = function(f, P, O)
  local A, B, X = P[1], P[2], P[3]
  local M = "M_" .. (A < B and suffix(A, B) or suffix(B, A))   -- wie bei \euclidMedian{C,A,B}: M_AB
  local N = "M_" .. (A < X and suffix(A, X) or suffix(X, A))
  local own = type(O.name) == "string" and E.names(O.name) or {}
  M, N = own[1] or M, own[2] or N
  local text = E.labeller(O)
  f:lua(z(M) .. " = " .. f:line(A, B) .. ":midpoint()")
  f:lua(z(N) .. " = " .. f:line(A, X) .. ":midpoint()")
  f:new(M, N)
  if K.bool(O.marks, true) then
    f:tex(("\\tkzMarkSegments[euclid mark, mark=|, size=3pt](%s,%s %s,%s)"):format(A, M, M, B))
    f:tex(("\\tkzMarkSegments[euclid mark, mark=||, size=3pt](%s,%s %s,%s)"):format(A, N, N, X))
  end
  f:next()
  f:segment("euclid line", M, N, O.rest)
  local t = O.label
  if t == nil or t == true then t = text("m", f.q.values and "$" .. E.length(f.q, dist(M, N)) .. "$" or "$m$")
  elseif not K.bool(t) or t == "" then t = nil end
  f:segmentlabel(M, N, t, B, "euclid label, euclid line label")
  f:points("euclid point, euclid line", M, N)
  if yes(O.foot) then
    local turn = cross(M, N, A) > 0 and -math.pi / 4 or math.pi / 4
    for _, p in ipairs({ { M, dir(M, N) + turn }, { N, dir(N, M) - turn } }) do   -- schraeg ins Trapez
      f:pointlabel(p[1], text(p[1], "$" .. E.mathname(p[1]) .. "$"), E.side(p[2]), "euclid label, euclid line label")
    end
  end
  if yes(O.statement) then
    E.below(f, O, P, { "$" .. over(M, N) .. "\\parallel" .. over(B, X) .. ",\\quad " .. over(M, N) .. "=\\tfrac12\\," .. over(B, X)
      .. (f.q.values and length(f.q, dist(M, N)) or "") .. "$" }, 0.75)
  end
end }

--------------------------------------------------------------------------------
-- Strecken teilen
--------------------------------------------------------------------------------
local function base(f, P, O)
  if not present(P) then
    f:lua(z(P[1]) .. " = " .. origin(O))
    f:lua(("%s = %s + point:new(5, 0)"):format(z(P[2]), z(P[1])))
    f:new(P[1], P[2])
  end
  if dist(P[1], P[2]) < 1e-6 then fail("Die beiden Endpunkte fallen zusammen") end
end
C.divide = { args = 2, free = true, known = D.set("parts;ratio;angle;at;marks;statement"), run = function(f, P, O)
  local q = f.q
  base(f, P, O)
  local A, B = P[1], P[2]
  local m, n                                     -- Teilung nach m von n Teilen
  if given(O.ratio) then
    local a, b = tostring(O.ratio):match("^%s*(%d+)%s*:%s*(%d+)%s*$")
    m, n = tonumber(a), a and tonumber(a) + tonumber(b)
    if not m or m < 1 or n - m < 1 then fail("ratio braucht zwei ganze Zahlen, zum Beispiel ratio=3:2") end
  else n = num(O.parts, 3) end
  if n ~= math.floor(n) or n < 2 or n > 20 then fail("Moeglich sind 2 bis 20 gleiche Teile, nicht " .. number(n)) end
  local w = num(O.angle, 35)
  if abs(w) < 5 or abs(w) > 120 then fail("angle muss zwischen 5 und 120 Grad liegen") end
  local text = E.labeller(O)
  local l = dist(A, B)
  local u = min(0.85 * l / n, 1.1)
  -- Hilfsstrahl mit n gleichen Strecken
  local s = suffix(A, B)
  local R, T = {}, {}
  for i = 1, n do
    R[i] = "R_" .. i
    f:lua(("%s = %s + (%s - %s) * point:polar_deg(%s, %s)"):format(z(R[i]), z(A), z(B), z(A), number(tonumber(short(i * u / l, 6))), number(w)))
  end
  f:new(table.unpack(R))
  local one = m and (type(O.name) == "string" and E.names(O.name)[1] or "T")
  for i = m or 1, m or n - 1 do
    T[#T + 1] = one or "T_" .. i
    f:lua(("%s = %s:point(%s)"):format(z(T[#T]), f:line(A, B), number(i) .. "/" .. number(n)))
  end
  f:new(table.unpack(T))
  f:segment("euclid side", A, B, O.rest)
  f:points(nil, A, B)
  f:next()
  f:tex(("\\tkzDrawLine[euclid helper, solid, add=0 and %s](%s,%s)"):format(short(0.4 / (n * u), 3), A, R[n]))
  f:next()
  for i = 1, n do
    f:tex(("\\tkzCompass[euclid compass, delta=%s](%s,%s)"):format(short(math.deg(0.16 / u), 0), i == 1 and A or R[i - 1], R[i]))
  end
  f:points("euclid helper point", table.unpack(R))
  for i = 1, n do f:pointlabel(R[i], text(R[i]), E.side(dir(A, R[i]) + (w > 0 and 1 or -1) * math.pi / 2)) end
  f:next()
  f:segment("euclid line", R[n], B)
  f:next()
  for i, t in ipairs(T) do f:segment("euclid line", R[m or i], t) end
  f:points("euclid point, euclid line", table.unpack(T))
  local down = dir(A, B) - (w > 0 and 1 or -1) * math.pi / 2
  for _, t in ipairs(T) do f:pointlabel(t, text(t, "$" .. E.mathname(t) .. "$"), E.side(down), "euclid label, euclid line label") end
  if K.bool(O.marks, true) and not m then
    local seg, last = {}, A
    for _, t in ipairs(T) do seg[#seg + 1] = last .. "," .. t last = t end
    seg[#seg + 1] = last .. "," .. B
    f:tex("\\tkzMarkSegments[euclid mark, mark=|, size=3pt](" .. table.concat(seg, " ") .. ")")
  end
  f.step = 1
  f:pointname(A, text, E.side(down)) f:pointname(B, text, E.side(down))
  f.step = f.steps
  local line
  if m then
    line = over(A, T[1]) .. ":" .. over(T[1], B) .. "=" .. m .. ":" .. n - m
    if q.values then line = line .. ",\\quad " .. over(A, T[1]) .. length(q, l * m / n) .. ",\\quad " .. over(T[1], B) .. length(q, l * (n - m) / n) end
  else line = over(A, T[1]) .. "=\\tfrac{1}{" .. number(n) .. "}\\," .. over(A, B) .. (q.values and length(q, l / n) or "") end
  E.below(f, O, { A, B, w < 0 and R[n] or nil }, { "$" .. line .. "$" }, 0.65)
end }

C.goldensection = { args = 2, free = true, known = D.set("at;statement"), run = function(f, P, O)
  local q = f.q
  base(f, P, O)
  local A, B = P[1], P[2]
  local text = E.labeller(O)
  local s = suffix(A, B)
  local M, S, H, T = "M_" .. s, "S_" .. s, "D_" .. s, type(O.name) == "string" and E.names(O.name)[1] or "T"
  local L = f:line(A, B)
  f:lua(z(T) .. " = " .. L .. ":gold_ratio()")
  f:new(T)
  local l = dist(A, B)
  f:segment("euclid side", A, B, O.rest)
  f:points(nil, A, B)
  if K.bool(O.construct, true) then
    f:lua(z(M) .. " = " .. L .. ":midpoint()")
    f:lua(("%s = %s + (%s - %s) * point:new(0, 0.5)"):format(z(S), z(B), z(B), z(A)))
    f:lua(("%s = %s:point(1/math.sqrt(5))"):format(z(H), f:line(S, A)))
    f:new(M, S, H)
    f:next()
    f:segment("euclid helper, solid", B, S) f:segment("euclid helper, solid", A, S)
    E.square(f, A, B, S, 0.35)
    f:tex(("\\tkzMarkSegments[euclid mark, mark=|, size=3pt](%s,%s %s,%s %s,%s)"):format(A, M, M, B, B, S))
    f:points("euclid helper point", M, S)
    f:next()
    f:tex(("\\tkzDrawArc[euclid compass](%s,%s)(%s)"):format(S, H, B))
    f:points("euclid helper point", H)
    f:next()
    f:tex(("\\tkzDrawArc[euclid compass](%s,%s)(%s)"):format(A, T, H))
    for _, p in ipairs({ { M, -90 }, { S, 45 }, { H, 120 } }) do f:pointlabel(p[1], text(p[1]), E.side(dir(A, B) + rad(p[2]))) end
  end
  f:next()
  f:segment("euclid ratio 1", A, T) f:segment("euclid ratio 2", T, B)
  local find = set(O.find)
  f:segmentlabel(A, T, lengthtext(f, text, find, "AT", dist(A, T), true), nil, nil, nil)
  f:segmentlabel(T, B, lengthtext(f, text, find, "TB", dist(T, B), true), nil, nil, nil)
  f:points(nil, A, B)
  f:points("euclid point, euclid line", T)
  local down = E.side(dir(A, B) - math.pi / 2)
  f:pointlabel(T, text(T, "$" .. E.mathname(T) .. "$"), down, "euclid label, euclid line label")
  f.step = 1
  f:pointname(A, text, down) f:pointname(B, text, down)
  f.step = f.steps
  E.below(f, O, { A, B }, { "$" .. frac(over(A, T, 1), over(T, B, 2)) .. "=" .. frac(over(A, B), over(A, T, 1))
    .. "=\\Phi=\\dfrac{1+\\sqrt5}{2}\\approx " .. E.show(q, (1 + math.sqrt(5)) / 2, max(q.digits, 3)) .. "$" }, 0.65)
end }

--------------------------------------------------------------------------------
-- Anwendungen
--------------------------------------------------------------------------------
-- Schemazeichnungen, nicht massstaeblich. data: Name, Zeichen, Vorgabe, Einheit; das letzte
-- Stueck ist gesucht. points: Orte; draw(f, m) zeichnet, m(name, A, B, abstand) misst.
local function crown(f, x, y, h) -- Baum mit Stamm bei (x,y), Hoehe h
  f:tex(("\\draw[euclid trunk] ([shift={(%s,%s)}]Z) -- ++(0,%s);"):format(short(x), short(y), short(0.45 * h)))
  f:tex(("\\fill[euclid crown] ([shift={(%s,%s)}]Z) ellipse[x radius=%s, y radius=%s];"):format(short(x), short(y + 0.68 * h), short(0.2 * h), short(0.32 * h)))
end
local function person(f, x, y, h) -- Augen in Hoehe h ueber (x,y)
  local at = ("[shift={(%s,%s)}]Z"):format(short(x), short(y))
  f:tex(("\\draw[euclid person] (%s) ++(0,%s) circle[radius=%s] ++(0,-%s) -- ++(0,-%s) coordinate (tkzLeg) -- ++(-0.12,-%s) (tkzLeg) -- ++(0.12,-%s);"):format(
    at, short(h), short(0.12 * h), short(0.12 * h), short(0.45 * h), short(0.43 * h), short(0.43 * h)))
end
local scenes = {
  tree = {
    data = { { "near", "a", 2, "m" }, { "far", "b", 9, "m" }, { "staff", "s", 1.5, "m" }, { "height", "h", nil, "m" } },
    points = { Z = { 0, 0 }, A = { 2, 0 }, B = { 2, 1.2 }, ["A'"] = { 6.5, 0 }, ["B'"] = { 6.5, 3.9 } }, order = { "Z", "A", "B", "A'", "B'" },
    solve = function(d) return d.staff * d.far / d.near end, formula = { "%s=\\dfrac{%s\\cdot %s}{%s}", "height", "staff", "far", "near" },
    ratio = { "height", "staff", "far", "near" },
    draw = function(f, m)
      crown(f, 6.5, 0, 3.9)
      f:tex("\\draw[euclid ground] ([shift={(-0.4,0)}]Z) -- ([shift={(1.2,0)}]A');")
      f:segment("euclid staff", "A", "B")
      f:segment("euclid sight", "Z", "B'")
      m("near", "Z", "A", 0.4) m("far", "Z", "A'", 0.95) m("staff", "A", "B", 0.35) m("height", "A'", "B'", 1.6)
      return { "Z", "A'" }, 1.35
    end },
  forester = {
    data = { { "distance", "d", 12, "m" }, { "eye", "e", 1.6, "m" }, { "height", "h", nil, "m" } },
    points = { Z = { 0, 0 }, E = { 0, 1 }, A = { 0.9, 1 }, B = { 0.9, 1.9 }, ["A'"] = { 3.6, 1 }, ["B'"] = { 3.6, 4.6 }, F = { 3.6, 0 } }, order = { "Z", "E", "A", "B", "A'", "B'", "F" },
    solve = function(d) return d.distance + d.eye end, formula = { "%s=%s+%s", "height", "distance", "eye" },
    draw = function(f, m)
      crown(f, 3.6, 0, 4.6)
      person(f, 0, 0, 1)
      f:tex("\\draw[euclid ground] ([shift={(-0.5,0)}]Z) -- ([shift={(1.2,0)}]F);")
      f:tex("\\tkzDrawPolygon[euclid staff, fill=white](E,A,B)")
      f:segment("euclid sight", "E", "B'") f:segment("euclid sight", "E", "A'")
      E.square(f, "E", "A", "B", 0.25)
      E.square(f, "E", "A'", "B'", 0.35)
      m("distance", "Z", "F", 0.4) m("eye", "Z", "E", -1) m("height", "F", "B'", 1.75)
      return { "Z", "F" }, 0.8
    end, angle = { "A'", "E", "B'", "45^\\circ" } },
  river = {
    data = { { "back", "c", 8, "m" }, { "first", "a", 12, "m" }, { "second", "b", 20, "m" }, { "width", "x", nil, "m" } },
    points = { Z = { 0, 0 }, A = { 0, -2.1 }, B = { 2.4, -2.1 }, ["A'"] = { 0, -3.5 }, ["B'"] = { 4, -3.5 } }, order = { "Z", "A", "B", "A'", "B'" },
    check = function(d) return d.second > d.first and "" or "second muss groesser als first sein" end,
    solve = function(d) return d.first * d.back / (d.second - d.first) end,
    formula = { "\\dfrac{%s}{%s+%s}=\\dfrac{%s}{%s}\\quad\\Rightarrow\\quad %s=\\dfrac{%s\\cdot %s}{%s-%s}", "width", "width", "back", "first", "second", "width", "first", "back", "second", "first" },
    draw = function(f, m)
      f:tex("\\fill[euclid water] ([shift={(-1.3,0)}]Z) rectangle ([shift={(1.9,0)}]B);")
      f:tex("\\fill[euclid crown] ([shift={(0,0.22)}]Z) circle[radius=0.22];")
      f:segment("euclid sight", "Z", "A'") f:segment("euclid sight", "Z", "B'")
      f:segment("euclid side", "A", "B") f:segment("euclid side", "A'", "B'")
      E.square(f, "Z", "A", "B", 0.25) E.square(f, "Z", "A'", "B'", 0.25)
      m("width", "Z", "A", 0.5) m("back", "A", "A'", 0.5) m("first", "A", "B", -0.35) m("second", "A'", "B'", 0.4)
      return { "A'", "B'" }, 0.75
    end },
  thumb = {
    data = { { "arm", "a", 65, "cm" }, { "eyes", "e", 6.5, "cm" }, { "jump", "s", 40, "m" }, { "distance", "d", nil, "m" } },
    points = { Z = { 2.2, 0 }, A = { 0, 0.55 }, B = { 0, -0.55 }, ["A'"] = { 7.2, -1.25 }, ["B'"] = { 7.2, 1.25 }, M = { 0, 0 }, ["M'"] = { 7.2, 0 } },
    order = { "Z", "A", "B", "A'", "B'", "M", "M'" },
    solve = function(d) return d.jump * d.arm / d.eyes end, formula = { "\\dfrac{%s}{%s}=\\dfrac{%s}{%s}\\quad\\Rightarrow\\quad %s=\\dfrac{%s\\cdot %s}{%s}",
      "distance", "arm", "jump", "eyes", "distance", "arm", "jump", "eyes" },
    draw = function(f, m)
      f:tex("\\draw[euclid thumb] ([shift={(-0.09,-0.5)}]Z) -- ++(0,0.5) arc[start angle=180, end angle=0, radius=0.09] -- ++(0,-0.5);")
      f:segment("euclid sight", "A", "A'") f:segment("euclid sight", "B", "B'")
      f:segment("euclid helper", "M", "M'")
      f:segment("euclid side", "A'", "B'")
      f:tex("\\foreach \\p in {A,B} {\\draw[euclid eye] (\\p) circle[radius=0.16]; \\fill ([shift={(0.09,0)}]\\p) circle[radius=0.05];}")
      m("eyes", "A", "B", -0.85) m("jump", "A'", "B'", 0.75)
      f:lua("z.K = z.M + point:new(0, -1.25)") f:lua("z.L = z.Z + point:new(0, -1.25)")
      f:new("K", "L")
      m("arm", "K", "L", 0.35) m("distance", "L", "A'", 0.35)
      return { "K", "A'" }, 0.75
    end },
  camera = {
    data = { { "object distance", "g", 3, "m" }, { "image distance", "b", 20, "cm" }, { "object", "G", 1.8, "m" }, { "image", "B", nil, "cm" } },
    points = { Z = { 5, 0 }, A = { 0, 0 }, B = { 0, 1.9 }, ["A'"] = { 6.8, 0 }, ["B'"] = { 6.8, -0.684 } }, order = { "Z", "A", "B", "A'", "B'" },
    solve = function(d) return d.object * d["image distance"] / d["object distance"] end,
    formula = { "\\dfrac{%s}{%s}=\\dfrac{%s}{%s}\\quad\\Rightarrow\\quad %s=\\dfrac{%s\\cdot %s}{%s}", "image", "object", "image distance", "object distance",
      "image", "object", "image distance", "object distance" },
    draw = function(f, m)
      f:tex("\\draw[euclid camera] ([shift={(0,0.07)}]Z) -- ++(0,0.98) -- ++(1.8,0) -- ++(0,-2.1) -- ++(-1.8,0) -- ++(0,0.98);")
      f:segment("euclid helper", "A", "A'")
      f:segment("euclid sight", "B", "B'")
      f:segment("euclid ratio 1, -Latex", "A", "B") f:segment("euclid ratio 2, -{Latex[length=1.6mm]}", "A'", "B'")
      m("object", "A", "B", -0.8) m("image", "A'", "B'", -0.85)
      f:lua("z.K = z.A + point:new(0, -1.05)") f:lua("z.L = z.Z + point:new(0, -1.05)") f:lua("z.N = z.Ap + point:new(0, -1.05)")
      f:new("K", "L", "N")
      m("object distance", "K", "L", 0.35) m("image distance", "L", "N", 0.35)
      return { "K", "N" }, 0.75
    end },
}
local allkeys = "at;statement;"
for _, s in pairs(scenes) do for _, d in ipairs(s.data) do allkeys = allkeys .. d[1] .. ";" end end
C.interceptscene = { raw = true, known = D.set(allkeys), run = function(f, arg, O)
  local q = f.q
  local s = scenes[trim(arg)] or fail("Anwendung " .. trim(arg) .. " unbekannt (tree, forester, river, thumb, camera)")
  local d, sign = {}, {}
  for _, t in ipairs(s.data) do
    if t[3] then
      d[t[1]] = num(O[t[1]], t[3])
      if d[t[1]] <= 0 then fail(t[1] .. " muss positiv sein") end
    elseif O[t[1]] ~= nil then fail(t[1] .. " wird berechnet") end
  end
  if s.check then local e = s.check(d) if e ~= "" then fail(e) end end
  local text = E.labeller(O)
  local result = s.data[#s.data]
  local x = s.solve(d)
  d[result[1]] = x
  local hide = yes(O.find)
  local function value(t)
    local v = E.show(q, d[t[1]]) .. "\\,\\mathrm{" .. t[4] .. "}"
    if t == result and hide then return q.solutions and "\\textcolor{red!75!black}{" .. v .. "}" or "{?}" end
    return (q.values) and v
  end
  local at = {}
  for _, n in ipairs(s.order) do
    local p = s.points[n]
    f:lua(n == "Z" and p[1] == 0 and p[2] == 0 and "z.Z = " .. origin(O)
      or ("%s = %s + point:new(%s, %s)"):format(z(n), origin(O), number(p[1]), number(p[2])))
    f:new(n)
  end
  local list = {}
  for _, t in ipairs(s.data) do list[t[1]] = t sign[t[1]] = t[2] end
  local function m(name, A, B, gap)
    local t = list[name]
    local v = value(t)
    local own = text(name, "$" .. t[2] .. "$")
    f:measure(A, B, gap, own and (v and E.equals(own, v) or own))
  end
  local low, room = s.draw(f, m)
  if s.angle then
    local arg, t = "(" .. table.concat(s.angle, ",", 1, 3) .. ")", text("angle", "$" .. s.angle[4] .. "$")
    f:tex("\\tkzMarkAngle[euclid angle, size=1.3]" .. arg)
    if t then f:tex("\\tkzLabelAngle[euclid label, dist=1.65]" .. arg .. "{" .. t .. "}") end
  end
  f:points(nil, "Z", trim(arg) ~= "forester" and "A" or nil)
  local a = {}
  for i = 2, #s.formula do a[#a + 1] = sign[s.formula[i]] end
  local line = s.formula[1]:format(table.unpack(a))
  if q.values and (not hide or q.solutions) then
    line = line .. (abs(tonumber(short(x, q.digits)) - x) < 1e-7 and "=" or "\\approx ") .. E.show(q, x) .. "\\,\\mathrm{" .. result[4] .. "}"
  end
  E.below(f, O, low, { "$" .. line .. "$" }, room)
end }
