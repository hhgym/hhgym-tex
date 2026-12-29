-- hhgym-euclid-mappings.lua -- Abbildungen verketten, Fixpunkte und Fixgeraden, Symmetrien, Kreisornamente
-- Copyright (C) 2026. LPPL 1.3c oder spaeter. (Bibliothek mappings)
-- Welche Abbildung herauskommt, berechnet hhgym-euclid-calc-mappings.lua; die Punkte berechnet tkz-elements.
local E = require("hhgym-euclid")
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local I = require("hhgym-euclid-calc-mappings")
local key, number, short, opt = E.key, E.number, E.short, E.opt
local dist, dir = E.dist, E.dir
local num, trim = D.reader("hhgym-euclid").num, K.trim
local deg, abs, min, max = math.deg, math.abs, math.min, math.max
local set, quantity, fill, outline, present, low = E.findset, E.quantity, E.fill, E.outline, E.present, E.low
local C = E.commands
local function fail(s) error(s, 0) end
local function z(n) return "z." .. key(n) end
local function on(v) return K.bool(v, true) end
local function given(v) return v ~= nil and v ~= true and tostring(v) or nil end
local function say(f, de, en) return f.q.lang == "de" and de or en end
local function xy(n) local p = E.point(n) return { p.re, p.im } end
local function put(f, n, x, y) f:lua(("%s = point:new(%s, %s)"):format(z(n), number(x), number(y))) f:new(n) end

------------------------------------------------------------------------
-- Eingabe
------------------------------------------------------------------------
local example = { { 0.6, 0.3 }, { 2.3, 0.6 }, { 1.1, 2 }, { 0.2, 1.4 } }
local function original(f, P, O)
  if #P < 1 then fail("mindestens ein Punkt erwartet") end
  if present(P) then return end
  if #P > 4 then fail("Das Beispiel hat hoechstens 4 Punkte; sonst die Punkte vorher anlegen") end
  for i, n in ipairs(P) do f:lua(("%s = %s + point:new(%s, %s)"):format(z(n), E.origin(O), number(example[i][1]), number(example[i][2]))) f:new(n) end
end
local function coordinate(s)
  local t = K.splittop((s:match("^%s*%((.*)%)%s*$") or ""))
  if #t == 2 then return num(t[1], 0), num(t[2], 0) end
end
-- Punkt aus Name oder (x,y); neue Punkte heissen name
local function place(f, s, name)
  s = trim(s)
  local x, y = coordinate(s)
  if x then put(f, name, x, y) return name end
  if not E.point(s) then fail("Punkt " .. s .. " gibt es nicht") end
  return s
end
local arguments = { reflection = 2, rotation = 2, ["point reflection"] = 1, translation = 1, glide = 3, dilation = 2 }
-- maps = "reflection={G,H}, rotation={Z,60}, .."
local function read(s)
  local L = {}
  for _, x in ipairs(K.splittop(K.stripbraces(s))) do
    local i = K.findeq(x)
    local k = trim(i and x:sub(1, i - 1) or x)
    if not arguments[k] then fail("maps: moeglich sind reflection, rotation, point reflection, translation, glide und dilation, nicht " .. k) end
    if not i then fail("maps: nach " .. k .. " fehlen die Angaben") end
    local v = trim(x:sub(i + 1))
    local a = arguments[k] == 1 and { (K.stripbraces(v)) } or K.splittop(K.stripbraces(v))
    if #a ~= arguments[k] then fail(("maps: %s braucht %d Angaben"):format(k, arguments[k])) end
    L[#L + 1] = { kind = k, a = a }
  end
  if #L < 1 or #L > 6 then fail("maps: ein bis sechs Abbildungen") end
  return L
end

------------------------------------------------------------------------
-- Zeichnen
------------------------------------------------------------------------
local function draw(f, P, style, line, text)
  if #P > 2 then fill(f, style, table.unpack(P)) outline(f, line, table.unpack(P)) elseif #P == 2 then f:segment(line, P[1], P[2]) end
  f:points(nil, table.unpack(P))
  if #P > 2 then f:vertices(P, text) else for _, n in ipairs(P) do f:pointname(n, text, "above") end end
end
-- Gerade AB so weit, dass alle Punkte aus list daneben liegen; ergibt das obere Ende fuer den Namen
local function axis(f, style, A, B, list, name, text, extra)
  local a, w, d = xy(A), dir(A, B), dist(A, B)
  local lo, hi = 0, d
  for _, n in ipairs(list) do
    local p = xy(n)
    local t = (p[1] - a[1]) * math.cos(w) + (p[2] - a[2]) * math.sin(w)
    lo, hi = min(lo, t), max(hi, t)
  end
  lo, hi = lo - (extra or 0.4), hi + (extra or 0.4)
  f:tex(("\\tkzDrawLine%s(%s,%s)"):format(opt(style, ("add=%s and %s"):format(short(-lo / d, 3), short((hi - d) / d, 3))), A, B))
  local top = math.sin(w) > -1e-9 and hi or lo
  local v = f.text(name[1], "$" .. name[2] .. "$")
  if v then f:segmentlabel(A, B, v, nil, nil, short((top + (top == hi and 0.05 or -0.05)) / d, 3)) end
end
local function arrow(f, A, B) if dist(A, B) > 0.05 then f:segment("euclid compose arrow", A, B) end end
local function arc(f, Zn, A, w, style)
  local r = dist(Zn, A)
  if r > 1e-3 then
    local a = deg(dir(Zn, A))
    f:tex(("\\draw[%s] (%s) arc[start angle=%s, end angle=%s, radius=%s];"):format(style, A, short(a, 3), short(a + w, 3), short(r, 4)))
  end
end
local function turned(f, Zn, A, B, w, text)
  if dist(Zn, A) < 0.05 then return end
  if w < 0 then A, B = B, A end
  f:angle(A, Zn, B, { fill = "euclid first angle", text = text, reflex = abs(w) % 360 > 180, right = false })
end
local function vectortex(q, v) return "\\begin{pmatrix}" .. E.show(q, v[1]) .. "\\\\" .. E.show(q, v[2]) .. "\\end{pmatrix}" end

-- Text zur Abbildung r (aus I.classify); Zn, g: Namen in der Figur
local function describe(f, r, Zn, g)
  local q = f.q
  local Zt, w = "$" .. E.mathname(Zn or "Z") .. "$", r.angle and "$" .. E.degrees(q, r.angle) .. "$"
  local k = r.factor and "$" .. E.show(q, r.factor) .. "$"
  g = "$" .. (g or "g") .. "$"
  return ({
    identity = function() return say(f, "Identität: Jeder Punkt bleibt, wo er ist", "identity: every point stays where it is") end,
    translation = function() return say(f, "Verschiebung um ", "translation by ") .. "$\\vec v=" .. vectortex(q, r.vector) .. "$" end,
    rotation = function() return say(f, "Drehung um " .. Zt .. " mit dem Winkel " .. w, "rotation about " .. Zt .. " through " .. w) end,
    ["point reflection"] = function() return say(f, "Punktspiegelung an " .. Zt, "point reflection in " .. Zt) end,
    reflection = function() return say(f, "Spiegelung an ", "reflection in ") .. g end,
    glide = function() return say(f, "Gleitspiegelung an " .. g .. ", verschoben um ", "glide reflection in " .. g .. ", moved by ") .. "$" .. E.length(q, abs(r.factor)) .. "$" end,
    dilation = function() return say(f, "zentrische Streckung an " .. Zt .. " mit dem Faktor " .. k, "dilation with centre " .. Zt .. " and factor " .. k) end,
    spiral = function() return say(f, "Drehstreckung um " .. Zt .. " mit " .. w .. " und dem Faktor " .. k, "spiral similarity about " .. Zt .. " with " .. w .. " and factor " .. k) end,
    ["dilative reflection"] = function() return say(f, "Spiegelung an " .. g .. " und Streckung an " .. Zt .. " mit dem Faktor " .. k, "reflection in " .. g .. " and dilation with centre " .. Zt .. " and factor " .. k) end,
  })[r.kind]()
end

------------------------------------------------------------------------
-- \euclidCompose[maps={..}]{A,B,C}
------------------------------------------------------------------------
C.compose = { free = true, known = D.set("maps;lines;result;intermediate;image;at;statement"), run = function(f, P, O)
  original(f, P, O)
  local o = O.at and { K.splittop(O.at:match("^%s*%((.*)%)%s*$") or O.at) } or { { 0, 0 } }
  local ox, oy = num(o[1][1], 0), num(o[1][2], 0)
  local M = read(given(O.maps) or ("reflection={(%s,%s),(%s,%s)}, reflection={(%s,%s),(%s,%s)}"):format(short(3.2 + ox), short(-0.6 + oy), short(2.4235 + ox, 4), short(2.2978 + oy, 4), short(3.2 + ox), short(-0.6 + oy), short(5.4575 + ox, 4), short(0.9808 + oy, 4)))
  local text, find = E.labeller(O), set(O.find)
  f.text = text
  local n = #M
  local lines, middle = on(O.lines), on(O.intermediate)
  local own = given(O.image) and E.names(O.image) or {}
  -- Namen der Bilder: A', A'' oder A_1, A_2, ..
  local F = { [0] = P }
  for i = 1, n do
    F[i] = {}
    for j, p in ipairs(P) do
      if i == n and own[j] then F[i][j] = own[j]
      elseif n <= 2 and not p:find("'") then F[i][j] = p .. ("'"):rep(i)
      elseif p:find("[_']") then fail("Bildpunkte von " .. p .. ": bei mehr als zwei Abbildungen Punktnamen ohne Strich und Index waehlen")
      else F[i][j] = p .. "_" .. i end
    end
  end
  local g, all = { a = { 1, 0 }, b = { 0, 0 } }, { table.unpack(P) }
  local function index(name, k) local c = 0 for _, m in ipairs(M) do if m.name == name then c = c + 1 end end return c > 1 and name .. "_" .. k or name end
  -- Buchstaben: Achsen g, Zentren Z, Verschiebungen v; mit Nummer, sobald es mehrere gibt
  local letter = { reflection = "g", glide = "g", rotation = "Z", ["point reflection"] = "Z", dilation = "Z", translation = "v" }
  for _, m in ipairs(M) do m.name = letter[m.kind] end
  local count = {}
  for i, m in ipairs(M) do
    count[m.name] = (count[m.name] or 0) + 1
    m.label = index(m.name, count[m.name])
    local from, to = {}, {}
    for j in ipairs(P) do from[j], to[j] = z(F[i - 1][j]), z(F[i][j]) end
    local function images(object, args) f:lua(("%s = %s(%s)"):format(table.concat(to, ", "), object, (args and args .. ", " or "") .. table.concat(from, ", "))) f:new(table.unpack(F[i])) end
    local h
    if m.name == "g" then
      m.G, m.H = place(f, m.a[1], "G_" .. i), place(f, m.a[2], "H_" .. i)
      if dist(m.G, m.H) < 1e-6 then fail("maps: Die Achse braucht zwei verschiedene Punkte") end
      images(f:line(m.G, m.H) .. ":reflection")
      m.s = m.kind == "glide" and num(m.a[3], 1) or 0
      if m.kind == "glide" then
        for j in ipairs(P) do f:lua(("%s = %s + %s * (%s - %s)"):format(to[j], to[j], number(m.s / dist(m.G, m.H)), z(m.H), z(m.G))) f:new(F[i][j]) end
      end
      h = I.glide(xy(m.G), xy(m.H), m.s)
      all[#all + 1], all[#all + 2] = m.G, m.H
    elseif m.name == "Z" then
      m.Z = place(f, m.a[1], (m.label == "Z" and E.point("Z") and "Z_" .. i) or m.label)
      if m.kind == "rotation" then m.w = num(m.a[2], 90) images(z(m.Z) .. ":rotation", "math.rad(" .. number(m.w) .. ")") h = I.rotation(xy(m.Z), m.w)
      elseif m.kind == "dilation" then
        m.k = num(m.a[2], 2)
        if abs(m.k) < 1e-6 then fail("maps: Der Streckfaktor darf nicht 0 sein") end
        images(z(m.Z) .. ":homothety", number(m.k)) h = I.dilation(xy(m.Z), m.k)
      else images(z(m.Z) .. ":symmetry") h = I.rotation(xy(m.Z), 180) end
    else
      local x, y = coordinate(m.a[1])
      if not x then fail("maps: translation={(x,y)} erwartet") end
      for j in ipairs(P) do f:lua(("%s = %s + point:new(%s, %s)"):format(to[j], from[j], number(x), number(y))) f:new(F[i][j]) end
      h = I.translation({ x, y })
    end
    g = I.compose(g, h)
    for _, p in ipairs(F[i]) do all[#all + 1] = p end
  end
  -- zuerst alles fuer jede Abbildung, die Figuren liegen darueber
  for i, m in ipairs(M) do
    f:next()
    local A, B = F[i - 1], F[i]
    if m.name == "g" then
      local near = { table.unpack(A) }
      for _, p in ipairs(B) do near[#near + 1] = p end
      axis(f, "euclid compose axis", m.G, m.H, near, { m.label, m.label }, text)
      if lines and m.kind == "reflection" then for j, p in ipairs(A) do if dist(p, B[j]) > 0.05 then f:segment("euclid helper", p, B[j]) end end
      elseif lines then for j, p in ipairs(A) do arrow(f, p, B[j]) end end
    elseif m.name == "Z" then
      f:points("euclid compose center", m.Z) f:pointname(m.Z, text, "below")
      if lines then
        for j, p in ipairs(A) do
          if m.kind == "rotation" then arc(f, m.Z, p, m.w, "euclid helper") elseif dist(p, B[j]) > 0.05 then f:segment("euclid helper", p, B[j]) if m.kind == "dilation" then f:segment("euclid helper", m.Z, abs(m.k) > 1 and p or B[j]) end end
        end
      end
    elseif lines then
      for j, p in ipairs(A) do arrow(f, p, B[j]) end
      local v = text(m.label, "$\\vec " .. (m.label:find("_") and "v_" .. m.label:match("%d+") or "v") .. "$")
      if v and dist(A[1], B[1]) > 0.05 then f:segmentlabel(A[1], B[1], v, A[2]) end
    end
    if i < n and middle then draw(f, B, "euclid compose step", "euclid compose step line", text) elseif i == n then draw(f, B, "euclid compose image", opt("euclid side", O.rest):sub(2, -2), text) end
  end
  -- die Abbildung, die herauskommt
  local r = I.classify(g)
  local Zn, gn
  if on(O.result) and n > 1 then
    f:next()
    local A, B = P, F[n]
    if r.center then
      for _, m in ipairs(M) do if m.Z and math.sqrt((xy(m.Z)[1] - r.center[1]) ^ 2 + (xy(m.Z)[2] - r.center[2]) ^ 2) < 1e-6 then Zn = m.Z end end
      if not Zn then
        Zn = (E.point("Z") or count.Z) and "Z_0" or "Z"
        put(f, Zn, r.center[1], r.center[2])
      end
      all[#all + 1] = Zn
    end
    if r.axis then
      gn = count.g and "g_0" or "g"
      put(f, "G_0", r.axis[1][1], r.axis[1][2]) put(f, "H_0", r.axis[2][1], r.axis[2][2])
      -- die Punkte der Achse neben die Figuren legen
      f:lua(("%s = %s:projection(%s)"):format(z("Q_0"), f:line("G_0", "H_0"), z(A[1]))) f:new("Q_0")
      f:lua(("%s = %s + %s - %s"):format(z("R_0"), z("Q_0"), z("H_0"), z("G_0"))) f:new("R_0")
      local near = { table.unpack(A) }
      for _, p in ipairs(B) do near[#near + 1] = p end
      axis(f, "euclid compose result axis", "Q_0", "R_0", near, { gn, gn }, text)
    end
    local v = r.angle and quantity(f, text, find, "angle", "\\varphi", E.degrees(f.q, r.angle))
    if r.kind == "rotation" or r.kind == "spiral" then
      f:segment("euclid compose result", Zn, A[1]) f:segment("euclid compose result", Zn, B[1])
      turned(f, Zn, A[1], B[1], r.angle, v)
    elseif r.kind == "point reflection" or r.kind == "dilation" then
      for j, p in ipairs(A) do f:segment("euclid compose result", p, abs(r.factor) < 1 and p ~= Zn and r.factor > 0 and Zn or B[j]) if r.factor > 1 then f:segment("euclid compose result", Zn, p) end end
    elseif r.kind == "translation" or r.kind == "glide" then
      for j, p in ipairs(A) do if dist(p, B[j]) > 0.05 then f:segment("euclid compose result arrow", p, B[j]) end end
      if r.kind == "translation" then
        local t = text("v", "$\\vec v$")
        if t and dist(A[1], B[1]) > 0.05 then f:segmentlabel(A[1], B[1], t, A[2]) end
      end
    elseif r.kind == "reflection" then
      for j, p in ipairs(A) do if dist(p, B[j]) > 0.05 then f:segment("euclid compose result", p, B[j]) end end
    end
    if Zn then f:points("euclid compose center", Zn) f:pointname(Zn, text, r.angle and r.kind ~= "dilation" and r.kind ~= "point reflection" and E.gap(Zn, { A[1], B[1] }) or "below") end
  end
  f.step = 1
  draw(f, P, "euclid compose original", "euclid side", text)
  f.step = f.steps
  low(f, all)(O, { describe(f, r, Zn, gn and E.mathname(gn)) }, 1)
end }
-- nur der Name der Abbildung, als Text
E.texts.composename = { known = {}, run = function(q)
  local g = { a = { 1, 0 }, b = { 0, 0 } }
  local function p(s) local x, y = coordinate(s) if not x then fail("Punkte als (x,y) angeben") end return { x, y } end
  for _, m in ipairs(read(q.arg)) do
    local a = m.a
    local h = m.kind == "reflection" and I.reflection(p(a[1]), p(a[2])) or m.kind == "glide" and I.glide(p(a[1]), p(a[2]), num(a[3], 1)) or m.kind == "translation" and I.translation(p(a[1]))
      or m.kind == "rotation" and I.rotation(p(a[1]), num(a[2], 90)) or m.kind == "dilation" and I.dilation(p(a[1]), num(a[2], 2)) or I.rotation(p(a[1]), 180)
    g = I.compose(g, h)
  end
  local r = I.classify(g)
  local f = { q = q }
  local function pair(v) return "(" .. E.show(q, v[1]) .. "\\,|\\," .. E.show(q, v[2]) .. ")" end
  local s = describe(f, r, "Z")
  if r.center then s = s .. ", $Z" .. pair(r.center) .. "$" end
  if r.axis then
    local a, b = r.axis[1], r.axis[2]
    local dx, dy = b[1] - a[1], b[2] - a[2]
    if abs(dx) < 1e-7 then s = s .. ", $g\\colon x=" .. E.show(q, a[1]) .. "$"
    else
      local k, c = dy / dx, a[2] - dy / dx * a[1]
      local kt, ct = E.show(q, abs(k)), E.show(q, abs(c))
      local t = kt == "0" and "" or (k < 0 and "-" or "") .. (kt == "1" and "" or kt) .. "x"
      if ct ~= "0" or t == "" then t = t .. (c < 0 and ct ~= "0" and "-" or t ~= "" and "+" or "") .. ct end
      s = s .. ", $g\\colon y=" .. t .. "$"
    end
  end
  return s
end }

------------------------------------------------------------------------
-- \euclidFixedElements{reflection}: Fixpunkte und Fixgeraden
------------------------------------------------------------------------
C.fixedelements = { raw = true, known = D.set("angle;factor;at;statement"), run = function(f, _, O)
  local kind = trim(f.q.arg or "")
  if kind == "" then kind = "reflection" end
  local text = E.labeller(O)
  f.text = text
  local o = E.origin(O)
  local function at(n, x, y) f:lua(("%s = %s + point:new(%s, %s)"):format(z(n), o, number(x), number(y))) f:new(n) end
  local function fixed(A, B) f:segment("euclid fixed line", A, B) end
  local function pair(i, x, y, u, v)
    at("P_" .. i, x, y) at("Q_" .. i, u, v)
    f:segment("euclid compose arrow", "P_" .. i, "Q_" .. i) f:points(nil, "P_" .. i, "Q_" .. i)
    if i == 1 then
      f:pointlabel("P_1", text("P", "$P$"), "above") f:pointlabel("Q_1", text("P'", "$P'$"), "above")
    end
  end
  local function centre()
    f:points("euclid fixed point", "Z") f:pointname("Z", text, "below=2pt")
  end
  local note, box = nil, { "S", "T" }
  at("S", -2.4, -1.6) at("T", 2.4, 1.6)
  if kind == "reflection" or kind == "glide" then
    at("G", 0, -1.6) at("H", 0, 1.6)
    if kind == "reflection" then
      for i, y in ipairs({ 0.9, 0, -0.9 }) do at("U_" .. i, -2.4, y) at("V_" .. i, 2.4, y) fixed("U_" .. i, "V_" .. i) end
    end
    f:segment(kind == "reflection" and "euclid fixed axis" or "euclid fixed line", "G", "H")
    f:pointlabel("H", text("g", "$g$"), "right")
    f:next()
    if kind == "reflection" then pair(1, -1.5, 0.9, 1.5, 0.9) pair(2, 0.9, -0.9, -0.9, -0.9)
      note = say(f, "Fixpunkte: alle Punkte von $g$\\\\Fixgeraden: $g$ und alle Senkrechten zu $g$", "fixed points: all points of $g$\\\\fixed lines: $g$ and all perpendiculars to $g$")
    else pair(1, -1.2, -0.7, 1.2, 0.5) pair(2, 0, -1, 0, 0.2)
      note = say(f, "Fixpunkte: keine\\\\Fixgerade: nur $g$", "fixed points: none\\\\fixed line: only $g$") end
  elseif kind == "translation" then
    for i, y in ipairs({ 1.1, 0.2, -0.7 }) do at("U_" .. i, -2.4, y - 0.35) at("V_" .. i, 2.4, y + 0.35) fixed("U_" .. i, "V_" .. i) end
    f:next()
    local s = 0.35 / 2.4
    pair(1, -1.2, 1.1 - 1.2 * s, 0.6, 1.1 + 0.6 * s) pair(2, -0.3, -0.7 - 0.3 * s, 1.5, -0.7 + 1.5 * s)
    note = say(f, "Fixpunkte: keine\\\\Fixgeraden: alle Geraden parallel zu $\\vec v$", "fixed points: none\\\\fixed lines: all lines parallel to $\\vec v$")
  elseif kind == "point reflection" or kind == "dilation" then
    at("Z", 0, 0)
    for i, w in ipairs({ 20, 80, 140 }) do
      local c, s = math.cos(math.rad(w)), math.sin(math.rad(w))
      local r = min(2.4 / abs(c), 1.6 / abs(s))
      at("U_" .. i, -r * c, -r * s) at("V_" .. i, r * c, r * s) fixed("U_" .. i, "V_" .. i)
    end
    f:next()
    local k = kind == "dilation" and num(O.factor, 2) or -1
    local r = min(1.1, 1.8 / max(abs(k), 1))
    for i, w in ipairs({ 140, 20 }) do
      local c, s = math.cos(math.rad(w)), math.sin(math.rad(w))
      pair(i, r * c, r * s, k * r * c, k * r * s)
    end
    centre()
    note = say(f, "Fixpunkt: nur $Z$\\\\Fixgeraden: alle Geraden durch $Z$", "fixed point: only $Z$\\\\fixed lines: all lines through $Z$")
  elseif kind == "rotation" then
    at("Z", 0, 0)
    f:next()
    local w = num(O.angle, 100)
    for i, x in ipairs({ { 1.4, 15 }, { 0.8, 160 } }) do
      E.polar(f, "P_" .. i, "Z", x[1], x[2]) E.polar(f, "Q_" .. i, "Z", x[1], x[2] + w)
      arc(f, "Z", "P_" .. i, w, "euclid compose arrow") f:points(nil, "P_" .. i, "Q_" .. i)
    end
    f:pointlabel("P_1", text("P", "$P$"), "right") f:pointlabel("Q_1", text("P'", "$P'$"), "above")
    centre()
    note = say(f, "Fixpunkt: nur $Z$\\\\Fixgeraden: keine", "fixed point: only $Z$\\\\fixed lines: none")
    if abs(w % 360 - 180) < 1e-6 then note = say(f, "Fixpunkt: nur $Z$\\\\Fixgeraden: alle Geraden durch $Z$", "fixed point: only $Z$\\\\fixed lines: all lines through $Z$") end
  else fail("reflection, point reflection, rotation, translation, glide oder dilation, nicht " .. kind) end
  low(f, box)(O, { note }, 0.6)
end }

------------------------------------------------------------------------
-- \euclidSymmetry[figure=..]{A,B,C}: Achsen und Drehsymmetrie eines Vielecks
------------------------------------------------------------------------
local shapes = {
  square = { { 0, 0 }, { 2.6, 0 }, { 2.6, 2.6 }, { 0, 2.6 } }, rectangle = { { 0, 0 }, { 3.6, 0 }, { 3.6, 2 }, { 0, 2 } }, rhombus = { { 0, 0 }, { 1.8, -1.1 }, { 3.6, 0 }, { 1.8, 1.1 } },
  parallelogram = { { 0, 0 }, { 3, 0 }, { 4, 1.9 }, { 1, 1.9 } }, kite = { { 0, 0 }, { 1.2, -1.2 }, { 3.6, 0 }, { 1.2, 1.2 } }, trapezoid = { { 0, 0 }, { 3.6, 0 }, { 2.7, 1.9 }, { 0.9, 1.9 } },
}
local function regular(n, r, inner)
  local T = {}
  local m = inner and 2 * n or n
  for i = 0, m - 1 do
    local w = math.pi / 2 + 2 * math.pi * i / m
    local s = inner and i % 2 == 1 and inner or r
    T[#T + 1] = { r + s * math.cos(w), r + s * math.sin(w) }
  end
  return T
end
C.symmetry = { free = true, known = D.set("figure;n;axes;center;at;statement"), run = function(f, P, O)
  local n = #P
  local figure = given(O.figure)
  if not (n > 0 and present(P)) then
    local V
    if figure == "star" or figure == "regular" or not figure then
      local k = math.floor(num(O.n, figure == "star" and 5 or n > 2 and n or 3))
      if k < 3 or k > 12 then fail("n: 3 bis 12") end
      V = regular(k, 1.6, figure == "star" and 0.7)
    else V = shapes[figure] or fail("figure: regular, star, square, rectangle, rhombus, parallelogram, kite oder trapezoid, nicht " .. figure) end
    if n > 0 and n ~= #V then fail(#V .. " Punktnamen erwartet") end
    f.silent = n == 0
    for i = 1, #V do
      if f.silent then P[i] = "P_" .. i end
      f:lua(("%s = %s + point:new(%s, %s)"):format(z(P[i]), E.origin(O), number(V[i][1]), number(V[i][2]))) f:new(P[i])
    end
  end
  if #P < 3 then fail("mindestens drei Ecken erwartet") end
  local text, find = E.labeller(O), set(O.find)
  local L = {}
  for i, p in ipairs(P) do L[i] = xy(p) end
  local S = I.symmetries(L)
  fill(f, "euclid symmetric figure", table.unpack(P)) outline(f, opt("euclid side", O.rest):sub(2, -2), table.unpack(P))
  if not f.silent then f:points(nil, table.unpack(P)) f:vertices(P, text) end
  if on(O.axes) and #S.axes > 0 then
    f:next()
    for i, a in ipairs(S.axes) do
      -- Enden kurz hinter dem Rand
      local d = { a[2][1] - S.center[1], a[2][2] - S.center[2] }
      local r1, r2 = 0, 0
      for j, p in ipairs(L) do
        local q = L[j % #L + 1]
        local ex, ey = q[1] - p[1], q[2] - p[2]
        local det = d[1] * ey - d[2] * ex
        if abs(det) > 1e-9 then
          local px, py = p[1] - S.center[1], p[2] - S.center[2]
          local t, u = (px * ey - py * ex) / det, (px * d[2] - py * d[1]) / det
          if u > -1e-6 and u < 1 + 1e-6 then r1, r2 = min(r1, t), max(r2, t) end
        end
      end
      r1, r2 = r1 - 0.45, r2 + 0.45
      put(f, "S_" .. i, S.center[1] + r1 * d[1], S.center[2] + r1 * d[2]) put(f, "T_" .. i, S.center[1] + r2 * d[1], S.center[2] + r2 * d[2])
      f:segment("euclid compose axis", "S_" .. i, "T_" .. i)
    end
  end
  if K.bool(O.center, S.order > 1) then
    f:next()
    put(f, "M", S.center[1], S.center[2])
    if S.order > 1 then
      local k = 1
      for i, p in ipairs(L) do if dist(P[i], "M") > 1e-3 then k = i break end end
      local step
      for i = 1, #P do                     -- Bild der Ecke k bei der kleinsten Drehung
        local w = (deg(dir("M", P[i])) - deg(dir("M", P[k]))) % 360
        if abs(w - 360 / S.order) < 0.01 and abs(dist("M", P[i]) - dist("M", P[k])) < 1e-3 then step = i end
      end
      if step then
        f:segment("euclid helper", "M", P[k]) f:segment("euclid helper", "M", P[step])
        turned(f, "M", P[k], P[step], 360 / S.order, quantity(f, text, find, "angle", find.angle and "\\varphi" or E.degrees(f.q, 360 / S.order), E.degrees(f.q, 360 / S.order), false))
      end
    end
    f:points("euclid compose center", "M")
    if #S.axes < 3 or text("M") then f:pointname("M", text, #S.axes == 2 and "below right" or "below") end
  end
  local a = #S.axes
  local t = f.q.lang == "de" and (a == 0 and "keine Symmetrieachse" or a == 1 and "eine Symmetrieachse" or a .. " Symmetrieachsen") or a == 0 and "no axis of symmetry" or a == 1 and "one axis of symmetry" or a .. " axes of symmetry"
  local u = S.order == 1 and say(f, "nicht drehsymmetrisch", "no rotational symmetry") or say(f, "drehsymmetrisch mit ", "rotational symmetry with ") .. "$" .. E.degrees(f.q, 360 / S.order) .. "$"
    .. (S.order % 2 == 0 and say(f, ", punktsymmetrisch", ", point symmetry") or "")
  low(f, P)(O, { t .. "\\\\" .. u }, 0.9)
end }

------------------------------------------------------------------------
-- \euclidOrnament[order=6, mirror]{M}: Motiv um M gedreht
------------------------------------------------------------------------
local motifs = { petal = { { 0.35, 0 }, { 1.2, -0.38 }, { 2, 0 }, { 1.2, 0.38 } }, hook = { { 0.3, 0 }, { 1.9, 0 }, { 1.9, 0.75 }, { 1.5, 0.3 } }, triangle = { { 0.5, 0.1 }, { 1.9, 0.1 }, { 1.4, 0.7 } } }
C.ornament = { free = true, known = D.set("order;mirror;motif;lines;size;at;statement"), run = function(f, P, O)
  if #P ~= 1 then fail("der Name des Mittelpunkts erwartet") end
  local M = P[1]
  if not E.point(M) then f:lua(z(M) .. " = " .. E.origin(O)) f:new(M) end
  local n = math.floor(num(O.order, 6))
  if n < 2 or n > 24 then fail("order: 2 bis 24") end
  local mirror = K.bool(O.mirror, false)
  local s = num(O.size, 1)
  if s <= 0 then fail("size muss positiv sein") end
  local V = motifs[given(O.motif) or "hook"]
  if not V then
    V = {}
    for _, c in ipairs(K.splittop(K.stripbraces(O.motif))) do local x, y = coordinate(c) if not x then fail("motif: petal, hook, triangle oder Punkte {(0.5,0),(2,0),..}") end V[#V + 1] = { x, y } end
    if #V < 3 or #V > 26 then fail("motif: 3 bis 26 Punkte") end
  end
  local text = E.labeller(O)
  local names, far = {}, 0
  for j, v in ipairs(V) do
    names[j] = "A_" .. j
    far = max(far, s * math.sqrt(v[1] ^ 2 + v[2] ^ 2))
    E.offset(f, names[j], z(M), s * v[1], s * v[2])
  end
  local base = { names }
  if mirror then                           -- an der Achse in der Mitte eines Sektors oder am Strahl unter dem Motiv
    E.polar(f, "H", M, far, 0)
    local B, from = {}, {}
    for j in ipairs(V) do B[j] = "B_" .. j from[j] = z(names[j]) end
    local to = {}
    for j, b in ipairs(B) do to[j] = z(b) end
    f:lua(("%s = %s:reflection(%s)"):format(table.concat(to, ", "), f:line(M, "H"), table.concat(from, ", "))) f:new(table.unpack(B))
    base[2] = B
  end
  local function show(L, i, half) fill(f, "euclid ornament " .. (half == 2 and 2 or (i % 2 == 0 and not mirror and n % 2 == 0) and 2 or 1), table.unpack(L)) outline(f, opt("euclid ornament line", O.rest):sub(2, -2), table.unpack(L)) end
  if K.bool(O.lines, false) then
    for i = 0, n - 1 do
      E.polar(f, "S_" .. i, M, far + 0.4, 360 / n * i)
      f:segment("euclid compose axis", M, "S_" .. i)
      if mirror then E.polar(f, "T_" .. i, M, far + 0.4, 360 / n * (i + 0.5)) f:segment("euclid compose axis", M, "T_" .. i) end
    end
  end
  for h, B in ipairs(base) do show(B, 1, h) end
  for i = 2, n do
    f:next()
    for h, B in ipairs(base) do
      local from, to, L = {}, {}, {}
      for j, b in ipairs(B) do L[j] = b:sub(1, 1):lower() .. "_" .. j .. "x" .. i from[j], to[j] = z(b), z(L[j]) end
      f:lua(("%s = %s:rotation(math.rad(%s), %s)"):format(table.concat(to, ", "), z(M), number(360 / n * (i - 1)), table.concat(from, ", "))) f:new(table.unpack(L))
      show(L, i, h)
    end
  end
  f.step = 1
  f:points(nil, M) f:pointname(M, text, "below")
  f.step = f.steps
  E.polar(f, "S", M, far, -90)
  low(f, { "S" })(O, { mirror and say(f, "Drehungen um Vielfache von $" .. E.degrees(f.q, 360 / n) .. "$ und " .. n .. " Achsen", "rotations through multiples of $" .. E.degrees(f.q, 360 / n) .. "$ and " .. n .. " axes")
    or say(f, "Drehungen um Vielfache von $", "rotations through multiples of $") .. E.degrees(f.q, 360 / n) .. "$" }, 0.6)
end }
