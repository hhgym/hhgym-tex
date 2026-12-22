-- tikz-waves-worksheet.lua -- Bibliothek worksheet: Aufgaben mit Loesungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Die Befehle schreiben LaTeX-Text (keine Zeichnung); Bilder darin sind gewoehnliche
-- wavescene-Umgebungen. Neue Aufgabentypen: tasks.<name>(r, en) -> Text,
-- Bild oder nil, Liste von eq("Groesse=Formel", Wert).
return function(T)
local K, D, R = T.K, T.D, T.R
local warn, num, fmt = R.warn, R.num, K.fmt
local pi, sqrt, floor, abs = math.pi, math.sqrt, math.floor, math.abs
if not T.random then require("tikz-waves-moire")(T) end

-- Zahl auf s geltende Ziffern, mit Einheit
local function N(x, s)
  if x == 0 then return "\\wvnum{0}" end
  s = s or 3
  local e = 10 ^ (s - 1 - floor(math.log(abs(x), 10) + 1e-12))
  return "\\wvnum{" .. fmt(floor(x * e + 0.5) / e, 8) .. "}"
end
local function Q(x, unit, s) return "$" .. N(x, s) .. "\\,\\mathrm{" .. unit .. "}$" end
-- Ergebnis einer Aufgabe: Groesse, Formel (oder nil), Wert
local function eq(lhs, value)
  local a, b = lhs:match("^(.-)=(.*)$")
  return { sym = a or lhs, formula = b, value = value }
end
local function U(x, unit, s) return N(x, s) .. "\\,\\mathrm{" .. unit .. "}" end

local function dice(seed, salt)
  for i = 1, #salt do seed = seed * 31 + salt:byte(i) end
  local z = T.random(seed % 1000003)
  local r = {}
  function r.pick(L) return L[1 + floor(z() * #L)] end
  function r.int(a, b, st) st = st or 1 return a + st * floor(z() * (floor((b - a) / st + 1e-9) + 1)) end
  return r
end

------------------------------------------------------------------------
-- 1. Aufgabentypen
------------------------------------------------------------------------
local tasks = {}
-- Momentbild ablesen
function tasks.read(r, en)
  local lam, A, c = r.pick({ 1.5, 2, 2.5, 3, 4 }), r.pick({ 0.5, 1, 1.5 }), r.pick({ 2, 5, 10, 12, 20 })
  local ph = r.pick({ 0, 90, 180, -90 })
  return en and ("The snapshot shows a wave travelling at " .. Q(c, "m/s") .. " (lengths in metres). Read off the wavelength and the amplitude. Compute the frequency and the period.")
      or ("Das Momentbild zeigt eine Welle, die sich mit " .. Q(c, "m/s") .. " ausbreitet (Längen in Metern). Lies Wellenlänge und Amplitude ab. Berechne Frequenz und Periodendauer."),
    ("\\begin{wavescene}[length=8, height=1.8, grid, x ticks=1, y ticks=0.5]\\drawwave{wavelength=%s, amplitude=%s, phase=%s}\\end{wavescene}")
      :format(fmt(lam), fmt(A), fmt(ph)),
    { eq("\\lambda", U(lam, "m")), eq("A", U(A, "m")), eq("f=c/\\lambda", U(c / lam, "Hz")),
      eq("T=1/f", U(lam / c, "s")) }
end
-- c = lambda f
function tasks.speed(r, en)
  local M = r.pick({ { 340, "Luft", "air" }, { 1480, "Wasser", "water" }, { 5100, "Stahl", "steel" } })
  local f = r.int(200, 2000, 20)
  return en and ("Sound travels at " .. Q(M[1], "m/s", 4) .. " in " .. M[3] .. ". What is the wavelength of a tone of " .. Q(f, "Hz", 4) .. "? How long does the sound take for " .. Q(500, "m") .. "?")
      or ("In " .. M[2] .. " breitet sich Schall mit " .. Q(M[1], "m/s", 4) .. " aus. Welche Wellenlänge hat ein Ton von " .. Q(f, "Hz", 4) .. "? Wie lange braucht der Schall für " .. Q(500, "m") .. "?"),
    nil, { eq("\\lambda=c/f", U(M[1] / f, "m")), eq("t=s/c", U(500 / M[1], "s")) }
end
-- Summe zeichnen
function tasks.superposition(r, en)
  local a, b = r.pick({ 2, 4 }), r.pick({ 4 / 3, 4, 8 })
  if a == b then b = 2 end
  local A, B, ph = r.pick({ 0.8, 1 }), r.pick({ 0.5, 0.8, 1 }), r.pick({ 0, 90, 180 })
  local s1 = ("wavelength=%s, amplitude=%s"):format(fmt(a), fmt(A))
  local s2 = ("wavelength=%s, amplitude=%s, phase=%s"):format(fmt(b), fmt(B), fmt(ph))
  return en and "Draw the superposition of the two waves." or "Zeichne die Überlagerung der beiden Wellen ein.",
    ("\\begin{wavescene}[length=8, height=2.2, grid, x ticks=0.5, y ticks=0.5, tick labels=false]\\drawwave[wave component 1]{%s}\\drawwave[wave component 2]{%s}\\drawwave[solution, wavesolutioncolor]{sum={{%s},{%s}}}\\end{wavescene}")
      :format(s1, s2, s1, s2), {}
end
-- stehende Welle auf einem Seil
function tasks.standing(r, en)
  local n, L, f = r.int(2, 5), r.pick({ 0.6, 0.9, 1.2, 1.5, 2, 2.4 }), r.int(10, 60, 5)
  return en and ("A string of length " .. Q(L, "m") .. " is fixed at both ends and vibrates at " .. Q(f, "Hz") .. " as shown. Mark the nodes. Find the wavelength, the wave speed and the frequency of the fundamental.")
      or ("Ein Seil der Länge " .. Q(L, "m") .. " ist an beiden Enden eingespannt und schwingt mit " .. Q(f, "Hz") .. " wie im Bild. Markiere die Knoten. Bestimme Wellenlänge, Ausbreitungsgeschwindigkeit und die Frequenz der Grundschwingung."),
    ("\\begin{wavescene}[length=8, axes=none]\\wavedef{wvS}{standing={wavelength=%s, amplitude=0.4}, at=8}\\waveEnvelope[solid, wave line]{wvS}\\waveNodes[solution]{wvS}\\waveEnd[side=left]{0}\\waveEnd{8}\\end{wavescene}")
      :format(fmt(16 / n, 8)),
    { eq("\\lambda=2L/" .. n, U(2 * L / n, "m")), eq("c=\\lambda f", U(2 * L / n * f, "m/s")), eq("f_1=f/" .. n, U(f / n, "Hz")) }
end
function tasks.beat(r, en)
  local f, d = r.pick({ 220, 262, 330, 440, 524 }), r.int(2, 8)
  return en and ("Two tuning forks sound at " .. Q(f, "Hz") .. " and " .. Q(f + d, "Hz") .. ". Find the beat frequency, the time between two maxima of loudness and the frequency of the tone that is heard.")
      or ("Zwei Stimmgabeln klingen mit " .. Q(f, "Hz") .. " und " .. Q(f + d, "Hz") .. ". Bestimme die Schwebungsfrequenz, den Abstand zweier Lautstärkemaxima und die Frequenz des gehörten Tons."),
    nil, { eq("f_\\mathrm{S}", U(d, "Hz")), eq("T_\\mathrm{S}", U(1 / d, "s")), eq("f", U(f + d / 2, "Hz", 5)) }
end
function tasks.spring(r, en)
  local m, k = r.int(100, 800, 50) / 1000, r.int(20, 80, 5)
  return en and ("A body of mass " .. Q(m * 1000, "g") .. " hangs from a spring with the spring constant " .. Q(k, "N/m") .. ". Find the extension at rest ($g=9.81\\,\\mathrm{m/s^2}$), the period and the frequency of the oscillation.")
      or ("An einer Feder mit der Federkonstante " .. Q(k, "N/m") .. " hängt ein Körper der Masse " .. Q(m * 1000, "g") .. ". Bestimme die Dehnung in Ruhe ($g=\\wvnum{9.81}\\,\\mathrm{m/s^2}$), die Periodendauer und die Frequenz der Schwingung."),
    nil, { eq("s=mg/D", U(m * 9.81 / k * 100, "cm")), eq("T=2\\pi\\sqrt{m/D}", U(2 * pi * sqrt(m / k), "s")), eq("f", U(sqrt(k / m) / 2 / pi, "Hz")) }
end
function tasks.pendulum(r, en)
  local L = r.int(20, 200, 10)
  local t = r.pick({ 1, 1.5, 2, 3 })
  local g = "($g=" .. (en and "9.81" or "\\wvnum{9.81}") .. "\\,\\mathrm{m/s^2}$)"
  return en and ("What is the period of a simple pendulum of length " .. Q(L, "cm") .. " for small amplitudes " .. g .. "? How long must it be for a period of " .. Q(t, "s") .. "?")
      or ("Welche Periodendauer hat ein Fadenpendel der Länge " .. Q(L, "cm") .. " bei kleiner Auslenkung " .. g .. "? Wie lang muss es für eine Periodendauer von " .. Q(t, "s") .. " sein?"),
    nil, { eq("T=2\\pi\\sqrt{l/g}", U(2 * pi * sqrt(L / 981), "s")), eq("l=gT^2/(4\\pi^2)", U(9.81 * t * t / 4 / pi ^ 2, "m")) }
end
function tasks.pipe(r, en)
  local L, open = r.int(20, 120, 5) / 100, r.pick({ true, false })
  if r.case then open = r.case == "open" end
  local f = 340 / ((open and 2 or 4) * L)
  local k = open and { 2, 3 } or { 3, 5 }
  return en and ("An organ pipe of length " .. Q(L * 100, "cm") .. " is " .. (open and "open at both ends" or "closed at one end") .. ". Find the fundamental and the first two overtones ($c=340\\,\\mathrm{m/s}$).")
      or ("Eine Orgelpfeife der Länge " .. Q(L * 100, "cm") .. " ist " .. (open and "an beiden Enden offen" or "an einem Ende geschlossen") .. ". Bestimme den Grundton und die ersten beiden Obertöne ($c=340\\,\\mathrm{m/s}$)."),
    nil, { eq("f_1=c/(" .. (open and 2 or 4) .. "L)", U(f, "Hz")), eq(k[1] .. "f_1", U(k[1] * f, "Hz")), eq(k[2] .. "f_1", U(k[2] * f, "Hz")) }
end
function tasks.doppler(r, en)
  local v, f = r.int(36, 144, 18), r.pick({ 400, 440, 500, 600, 800 })
  local u = v / 3.6
  return en and ("The siren of an ambulance has a frequency of " .. Q(f, "Hz") .. ". It passes a pedestrian at " .. Q(v, "km/h") .. ". Which frequencies does the pedestrian hear before and after ($c=340\\,\\mathrm{m/s}$)?")
      or ("Das Martinshorn eines Krankenwagens hat die Frequenz " .. Q(f, "Hz") .. ". Er fährt mit " .. Q(v, "km/h") .. " an einem Fußgänger vorbei. Welche Frequenzen hört der Fußgänger vorher und nachher ($c=340\\,\\mathrm{m/s}$)?"),
    nil, { eq("f/(1-v/c)", U(f / (1 - u / 340), "Hz")), eq("f/(1+v/c)", U(f / (1 + u / 340), "Hz")) }
end
function tasks.refraction(r, en)
  local c1, c2, a, f = r.int(24, 36, 2), r.int(12, 22, 2), r.int(20, 60, 5), r.pick({ 5, 8, 10, 12 })
  local b = math.deg(math.asin(math.sin(math.rad(a)) * c2 / c1))
  return en and ("Water waves of " .. Q(f, "Hz") .. " pass from deep water ($c_1=" .. U(c1, "cm/s") .. "$) into shallow water ($c_2=" .. U(c2, "cm/s") .. "$). The angle of incidence is $" .. N(a) .. "^\\circ$. Find both wavelengths and the angle of refraction.")
      or ("Wasserwellen von " .. Q(f, "Hz") .. " laufen aus tiefem Wasser ($c_1=" .. U(c1, "cm/s") .. "$) in flaches Wasser ($c_2=" .. U(c2, "cm/s") .. "$). Der Einfallswinkel beträgt $" .. N(a) .. "^\\circ$. Bestimme beide Wellenlängen und den Brechungswinkel."),
    nil, { eq("\\lambda_1", U(c1 / f, "cm")), eq("\\lambda_2", U(c2 / f, "cm")), eq("\\beta", N(b) .. "^\\circ") }
end
function tasks.interference(r, en)
  local lam, d = r.pick({ 1, 1.5, 2, 2.5 }), r.pick({ 4.4, 5.2, 6.4, 7.2 })
  local n = floor(d / lam)
  local L = {}
  for i = 1, n do
    L[i] = eq("\\alpha_" .. i .. "=\\arcsin(" .. (i > 1 and i or "") .. "\\lambda/d)", N(math.deg(math.asin(i * lam / d))) .. "^\\circ")
  end
  L[n + 1] = eq("N=2\\cdot" .. n .. "+1", 2 * n + 1)
  return en and ("Two exciters in phase at a distance of " .. Q(d, "cm") .. " produce water waves with the wavelength " .. Q(lam, "cm") .. ". At which angles does one find constructive interference far away? Find the number $N$ of such directions on one side of the exciters.")
      or ("Zwei gleichphasige Erreger im Abstand " .. Q(d, "cm") .. " erzeugen Wasserwellen der Wellenlänge " .. Q(lam, "cm") .. ". Unter welchen Winkeln verstärken sich die Wellen in großer Entfernung? Bestimme die Zahl $N$ dieser Richtungen auf einer Seite der Erreger."),
    nil, L
end

local names = {}
for k in pairs(tasks) do names[#names + 1] = k end
table.sort(names)
-- Aufgabe nach type (mit case) und seed; ohne type waehlt seed den Typ
local function make(m, en)
  local seed = floor(num(m.seed, 1))
  local name = m.type and m.type ~= true and K.trim(m.type) or dice(seed, "type").pick(names)
  if not tasks[name] then
    warn("Aufgabentyp '" .. name .. "' unbekannt (" .. table.concat(names, ", ") .. ")")
    return
  end
  local r = dice(seed, name)
  r.case = m.case
  return tasks[name](r, en)
end
local K_task = D.set("type;case;seed;number;picture;blanks;space;points;always")
function T.cmd.task(q)
  local m = D.split(q.opts, K_task)
  local en, out = q.lang == "en", T.out
  local text, pic, sol = make(m, en)
  if not text then return end
  local head = ""
  if m.number then head = "\\waveTaskHead{" .. (en and "Exercise" or "Aufgabe") .. " " .. tostring(m.number) .. "}" end
  if m.points then
    local p = num(m.points, 1)
    text = text .. "\\hspace*{\\fill}\\mbox{(" .. fmt(p) .. "~" .. (en and (p == 1 and "point" or "points") or (p == 1 and "Punkt" or "Punkte")) .. ")}"
  end
  local where = m.picture or "below"
  if pic and where == "right" then
    out:emit("\\par\\noindent\\begin{minipage}[c]{0.46\\linewidth}" .. head .. text .. "\\end{minipage}\\hfill")
    out:emit("\\begin{minipage}[c]{0.5\\linewidth}\\raggedleft " .. pic:gsub("length=8", "length=8, x=0.68cm", 1) .. "\\end{minipage}\\par")
  else
    out:emit("\\par\\noindent " .. head .. text .. "\\par")
    if pic and where ~= "none" then out:emit("{\\centering\\smallskip " .. pic .. "\\par}") end
  end
  if m.blanks and #sol > 0 then
    local L = {}
    for i, e in ipairs(sol) do L[i] = "\\mbox{$" .. e.sym .. "=$\\,\\wvblank{$" .. e.value .. "$}}" end
    out:emit("\\par\\smallskip\\noindent " .. table.concat(L, "\\quad ") .. "\\par")
  end
  if m.space and not q.solutions then out:emit("\\vspace{" .. K.stripbraces(m.space) .. "}") end
end
function T.cmd.solution(q)
  local m = D.split(q.opts, K_task)
  if not (m.always or q.solutions) then return end
  local en, L = q.lang == "en", {}
  local text, pic, sol = make(m, en)
  if not text then return end
  for i, e in ipairs(sol) do L[i] = "$" .. e.sym .. "=" .. (e.formula and e.formula .. "=" or "") .. e.value .. "$" end
  T.out:emit("\\par{\\noindent\\color{wavesolutioncolor}" .. (en and "Solution" or "Lösung") ..
    (m.number and " " .. tostring(m.number) or "") .. ": " .. table.concat(L, ", "))
  if #sol == 0 then
    if q.solutions then T.out:emit(en and "see the picture." or "siehe Bild.")
    else T.out:emit("\\par\\hhgymset{solutions=true}\\normalcolor\\centering " .. pic) end
  end
  T.out:emit("\\par}")
end
local K_sheet = D.set("types;n;seed;steps;start;separator")
function T.cmd.sheet(q)
  local m, rest = D.split(q.opts, K_sheet)
  local L = m.types and m.types ~= true and K.splittop(K.stripbraces(m.types)) or {}
  local n = floor(num(m.n, #L > 0 and #L or 4))
  local seed, start = floor(num(m.seed, 1)), floor(num(m.start, 1))
  local name = K.trim(q.args[1])
  if #L == 0 then
    -- ohne types: alle Typen in zufaelliger Reihenfolge
    local r = dice(seed, "sheet")
    for i, k in ipairs(names) do L[i] = k end
    for i = #L, 2, -1 do local j = r.int(1, i) L[i], L[j] = L[j], L[i] end
  end
  for i = 1, n do
    local s = "{" .. name .. "-" .. i .. "}"
    T.out:emit("\\waveTask[number=" .. (start + i - 1) .. ",type=" .. K.trim(L[(i - 1) % #L + 1]) .. ",seed=" .. (seed + i - 1) ..
      "," .. rest .. "]" .. s)
    if m.steps then T.out:emit("\\waveSolution" .. s) end
    if i < n then T.out:emit("\\wavesheetsep") end
  end
end

-- Zeichenpapier (in tikzpicture oder wavescene)
function T.cmd.paper(q)
  local m, rest = D.split(q.opts, D.set("type;step;solution"))
  local p, z = R.point(q.args[1]), R.point(q.args[2])
  if not (p and z and p[2] and z[2]) then warn("Papier: zwei Ecken (x,y) noetig") return end
  local x1, x2, y1, y2 = math.min(p[1], z[1]), math.max(p[1], z[1]), math.min(p[2], z[2]), math.max(p[2], z[2])
  local kind, out = m.type or "mm", T.out
  local h = num(m.step, kind == "mm" and 0.1 or 0.5)
  if h <= 0 or (x2 - x1) / h > 2000 or (y2 - y1) / h > 2000 then warn("Papier: step unbrauchbar") return end
  local function marks(a, b) return math.ceil(a / h - 1e-6), floor(b / h + 1e-6) end
  local i1, i2 = marks(x1, x2)
  local j1, j2 = marks(y1, y2)
  if kind == "dots" then
    for i = i1, i2 do for j = j1, j2 do out:node(T.sty("wave dot,wave paper dot", rest), { i * h, j * h }) end end
    return
  end
  for level = 1, kind == "mm" and 3 or 1 do
    local each = kind == "mm" and ({ 1, 5, 10 })[level] or 1
    local st = T.sty(kind == "mm" and "wave paper " .. level or "wave paper square", rest)
    for i = i1, i2 do if i % each == 0 then out:line(st, { i * h, y1 }, { i * h, y2 }) end end
    for j = j1, j2 do if j % each == 0 then out:line(st, { x1, j * h }, { x2, j * h }) end end
  end
end

------------------------------------------------------------------------
-- 2. Wertetabelle
------------------------------------------------------------------------
local symbol = { wavelength = "\\lambda", frequency = "f", period = "T", speed = "c", amplitude = "A", phase = "\\varphi",
  wavenumber = "k", ["angular frequency"] = "\\omega", ["node distance"] = "d", ["beat frequency"] = "f_\\mathrm{S}",
  ["beat period"] = "T_\\mathrm{S}", ["mean frequency"] = "\\bar f", ["fringe spacing"] = "D", ["fringe angle"] = "\\beta" }
local function columns(v, default)
  local L = K.splittop(K.stripbraces(v and v ~= true and v or default))
  for i, c in ipairs(L) do
    c = K.trim(c)
    local k, u = c:match("^(.-)%s+in%s+(.+)$")
    L[i] = { key = c, name = k or c, unit = u }
  end
  return L
end
local function sym(c)
  return symbol[c.name] and "$" .. symbol[c.name] .. "$" or c.name
end
local function quantityof(q, spec, c)
  local d = c.name == "phase" and not c.unit and "^\\circ" or ""
  local v = T.value(q.defs, spec, c.key)
  local x = tonumber(v:match("^\\wvnum{(.*)}$"))
  return "$" .. (x and N(x, 4) or v) .. d .. "$"
end
local K_table = D.set("columns;given;seed;known;names;solution")
function T.cmd.table(q)
  local m = D.split(q.opts, K_table)
  local C, out = columns(m.columns, "wavelength,frequency,speed"), T.out
  local S = K.splittop(q.args[1])
  local given, z = {}, T.random(num(m.seed, 1))
  if m.given and m.given ~= "random" then
    for _, g in ipairs(K.splittop(K.stripbraces(tostring(m.given)))) do given[K.trim(g)] = true end
  elseif not m.given then for i = 1, math.min(2, #C - 1) do given[C[i].name] = true end end
  local names = K.bool(m.names, false)
  local h = {}
  for i, c in ipairs(C) do h[i] = sym(c) .. (c.unit and " in " .. "$\\mathrm{" .. c.unit .. "}$" or "") end
  out:emit("{\\renewcommand\\arraystretch{1.25}\\begin{tabular}{" .. (names and "l" or "") .. ("c"):rep(#C) .. "}\\hline")
  out:emit((names and "&" or "") .. table.concat(h, "&") .. "\\\\\\hline")
  for _, s in ipairs(S) do
    local g = given
    if m.given == "random" then
      local I = {}
      for i = 1, #C do I[i] = i end
      g = {}
      for _ = 1, math.min(#C - 1, floor(num(m.known, 2))) do g[C[table.remove(I, 1 + floor(z() * #I))].name] = true end
    end
    local r = {}
    for i, c in ipairs(C) do
      local v = quantityof(q, K.stripbraces(K.trim(s)), c)
      r[i] = g[c.name] and v or "\\wvblank{" .. v .. "}"
    end
    out:emit((names and K.trim(s) .. "&" or "") .. table.concat(r, "&") .. "\\\\")
  end
  out:emit("\\hline\\end{tabular}}")
end

------------------------------------------------------------------------
-- 3. Zuordnen: Bilder A, B, ... zu Angaben 1, 2, ...
------------------------------------------------------------------------
local K_match = D.set("show;seed;columns;scene;solution")
function T.cmd.match(q)
  local m, rest = D.split(q.opts, K_match)
  local S, out = K.splittop(q.args[1]), T.out
  local C, n = columns(m.show, "wavelength,amplitude"), #S
  if n > 26 then warn("hoechstens 26 Bilder") return end
  local z, P = T.random(num(m.seed, 1) + 17), {}
  for i = 1, n do P[i] = i end
  for i = n, 2, -1 do local j = 1 + floor(z() * i) P[i], P[j] = P[j], P[i] end
  local per = math.max(1, floor(num(m.columns, 3)))
  local scene = m.scene and m.scene ~= true and K.stripbraces(m.scene) or "length=4, height=1.3, grid, tick labels=false"
  out:emit("\\par{\\centering")
  local where = {}
  for i = 1, n do
    where[P[i]] = string.char(64 + i)
    out:emit("\\begin{tabular}{@{}c@{}}\\begin{wavescene}[" .. scene .. "]\\drawwave[" .. rest .. "]{" ..
      K.stripbraces(K.trim(S[P[i]])) .. "}\\end{wavescene}\\\\" .. string.char(64 + i) .. "\\end{tabular}" ..
      (i % per == 0 and "\\par\\medskip" or "\\quad"))
  end
  out:emit("\\par}\\noindent")
  for i = 1, n do
    local r = {}
    for k, c in ipairs(C) do
      r[k] = sym(c) .. "$\\;=\\;$" .. quantityof(q, K.stripbraces(K.trim(S[i])), c) .. (c.unit and "\\,$\\mathrm{" .. c.unit .. "}$" or "")
    end
    out:emit("\\mbox{(" .. i .. ") " .. table.concat(r, ", ") .. ": \\wvblank[1em]{" .. where[i] .. "}}" .. (i < n and "\\qquad " or "\\par"))
  end
end
end
