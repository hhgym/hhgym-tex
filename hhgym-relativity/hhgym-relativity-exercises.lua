-- hhgym-relativity-exercises.lua -- Aufgaben mit Zufallszahlen fuer die Bibliothek worksheet
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Alles in Lichtjahren und Jahren bzw. mit c = 1, soweit nichts anderes dasteht.
-- Neue Aufgabentypen: tasks.<name>(r, en) -> Text, Bild oder nil, Liste der Ergebnisse
-- (siehe hhgym-base-worksheet.lua).
return function(T)
local K, warn = T.K, T.I.warn
local LR = require("hhgym-relativity-calc-relativity")
local WS = require("hhgym-base-worksheet")
local eq = WS.eq
local sqrt, floor, abs, max, min = math.sqrt, math.floor, math.abs, math.max, math.min

local function N(x, s)                        -- auf s geltende Ziffern
  if abs(x) < 1e-9 then return "\\reltasknum{0}" end
  local e = 10 ^ ((s or 3) - 1 - floor(math.log(abs(x), 10) + 1e-12))
  return "\\reltasknum{" .. K.fmt(floor(x * e + 0.5) / e, 8) .. "}"
end
local function U(x, u, s) return N(x, s) .. "\\,\\text{" .. u .. "}" end
local function Q(x, u, s) return "$" .. U(x, u, s) .. "$" end
local function V(v) return "$v=" .. N(v) .. "\\,c$" end
local function gamma(v) return 1 / sqrt(1 - v * v) end
local SPEED = { 0.6, 0.8 }                    -- gamma = 5/4 und 5/3
local function units(en) return en and "ly" or "Lj", en and "yr" or "a" end

-- Diagramm zu Ereignissen {name, x, t}; Loesung: Ablesen an den Achsen von S'
local function diagram(v, L, axes)
  local x0, x1, t1 = -1, 4, 4
  local b = {}
  for i, e in ipairs(L) do
    x0, x1, t1 = min(x0, floor(e[2]) - 1), max(x1, e[2] + 1), max(t1, e[3] + 1)
    b[i] = "\\relEvent{" .. e[1] .. "}{(" .. K.fmt(e[2], 6) .. "," .. K.fmt(e[3], 6) .. ")}\\relReadoff[solution, frame=S']{" .. e[1] .. "}" end
  return ("\\begin{spacetimescene}[v=%s, x=%s:%s, t=-1:%s, grid, unit=%s%s]%s\\end{spacetimescene}"):format(
    K.fmt(v), K.fmt(x0), K.fmt(x1), K.fmt(t1), K.fmt(min(0.9, 7 / (x1 - x0)), 4), axes and ", solution axes=S'" or "", table.concat(b))
end

local tasks = {}
-- Koordinaten umrechnen; case=back: von S' nach S
function tasks.transform(r, en)
  local v, x, t = r.pick(SPEED), r.int(1, 9), r.int(1, 9)
  local back = r.pick({ false, false, true })
  if r.case then back = r.case == "back" end
  local ly, yr = units(en)
  local s = back and 1 or -1
  local g = gamma(v)
  local a, b = back and "'" or "", back and "" or "'"
  local A, B = back and "S'" or "S", back and "S" or "S'"
  local X, Y = g * (x + s * v * t), g * (t + s * v * x)
  local sg = back and "+" or "-"
  return en and ("The frame $S'$ moves relative to $S$ at " .. V(v) .. " in the $x$ direction. An event has the coordinates $x" .. a .. "=" .. U(x, ly) .. "$ and $t" .. a .. "=" .. U(t, yr) .. "$ in $" .. A .. "$. Compute its coordinates in $" .. B .. "$.")
      or ("Das System $S'$ bewegt sich gegenüber $S$ mit " .. V(v) .. " in $x$-Richtung. Ein Ereignis hat in $" .. A .. "$ die Koordinaten $x" .. a .. "=" .. U(x, ly) .. "$ und $t" .. a .. "=" .. U(t, yr) .. "$. Berechne seine Koordinaten in $" .. B .. "$."),
    nil, { eq("\\gamma", N(g)), eq("x" .. b .. "=\\gamma\\,(x" .. a .. sg .. "v\\,t" .. a .. ")", U(X, ly)),
      eq("t" .. b .. "=\\gamma\\,\\bigl(t" .. a .. sg .. "\\tfrac{v}{c^2}\\,x" .. a .. "\\bigr)", U(Y, yr)) }
end
-- Ereignisse ablesen, die in S' auf ganzen Zahlen liegen
function tasks.read(r, en)
  local v = r.pick({ 0.4, 0.5, 0.6 })
  local g = gamma(v)
  local P = r.some({ { 1, 1 }, { 2, 1 }, { 1, 2 }, { 0, 2 }, { 2, 0 }, { 2, 2 }, { 1, 3 }, { -1, 3 } }, 2)
  local L, sol = {}, { picture = true }
  for i, p in ipairs(P) do
    local n = i == 1 and "A" or "B"
    L[i] = { n, g * (p[1] + v * p[2]), g * (p[2] + v * p[1]) }
    sol[i] = { label = "$" .. n .. "$", text = "$x'=" .. N(p[1]) .. "$, $t'=" .. N(p[2]) .. "$", width = "8em" } end
  return en and "Read off the coordinates of the events $A$ and $B$ in the frame $S'$. Draw the auxiliary lines."
      or "Lies die Koordinaten der Ereignisse $A$ und $B$ im System $S'$ ab. Zeichne die Hilfslinien ein.",
    diagram(v, L), sol
end
-- Achsen von S' und ein Ereignis selbst zeichnen
function tasks.draw(r, en)
  local v, x, t = r.pick({ 0.3, 0.4, 0.5, 0.6 }), r.int(1, 4), r.int(2, 5)
  local g = gamma(v)
  return en and ("The frame $S'$ moves relative to $S$ at " .. V(v) .. ". Draw the axes of $S'$ and their units. Read off the coordinates of the event $A$ in $S'$ and check them by calculation.")
      or ("Das System $S'$ bewegt sich gegenüber $S$ mit " .. V(v) .. ". Zeichne die Achsen von $S'$ mit ihren Einheiten ein. Lies die Koordinaten des Ereignisses $A$ in $S'$ ab und prüfe sie durch eine Rechnung."),
    diagram(v, { { "A", x, t } }, true),
    { picture = true, eq("x'=\\gamma\\,(x-v\\,t)", N(g * (x - v * t))), eq("t'=\\gamma\\,\\bigl(t-\\tfrac{v}{c^2}\\,x\\bigr)", N(g * (t - v * x))) }
end
-- Geschwindigkeiten addieren; case=towards: zwei Schiffe fliegen aufeinander zu
function tasks.addition(r, en)
  local u, v = r.int(3, 9) / 10, r.int(3, 9) / 10
  local ship = r.pick({ true, false })
  if r.case then ship = r.case ~= "towards" end
  local w = LR.add(u, v)
  local R = eq("u=\\dfrac{u'+v}{1+u'v/c^2}", N(w) .. "\\,c")
  if ship then
    return en and ("A spaceship moves away from the Earth at $v=" .. N(v) .. "\\,c$. It launches a probe forwards, which moves at $u'=" .. N(u) .. "\\,c$ relative to the ship. How fast is the probe as seen from the Earth?")
        or ("Ein Raumschiff entfernt sich mit $v=" .. N(v) .. "\\,c$ von der Erde. Es startet nach vorn eine Sonde, die sich gegenüber dem Schiff mit $u'=" .. N(u) .. "\\,c$ bewegt. Wie schnell ist die Sonde von der Erde aus gesehen?"),
      nil, { R }
  end
  return en and ("As seen from a space station, two ships approach each other, one at $u'=" .. N(u) .. "\\,c$ and the other at $v=" .. N(v) .. "\\,c$. At what speed does each crew see the other ship approach?")
      or ("Von einer Raumstation aus gesehen fliegen zwei Schiffe aufeinander zu, eines mit $u'=" .. N(u) .. "\\,c$, das andere mit $v=" .. N(v) .. "\\,c$. Mit welcher Geschwindigkeit sieht jede Besatzung das andere Schiff näher kommen?"),
    nil, { R }
end
-- Reise zu einem Stern
function tasks.journey(r, en)
  local v, d = r.pick(SPEED), r.int(4, 24, 2)
  local ly, yr = units(en)
  local g = gamma(v)
  return en and ("A spaceship flies at " .. V(v) .. " to a star at a distance of " .. Q(d, ly) .. " from the Earth. How long does the flight take for the Earth and how long for the crew? How far apart are Earth and star for the crew?")
      or ("Ein Raumschiff fliegt mit " .. V(v) .. " zu einem Stern, der " .. Q(d, ly) .. " von der Erde entfernt ist. Wie lange dauert der Flug für die Erde und wie lange für die Besatzung? Wie weit sind Erde und Stern für die Besatzung voneinander entfernt?"),
    nil, { eq("\\Delta t=d/v", U(d / v, yr)), eq("\\Delta t'=\\Delta t/\\gamma", U(d / v / g, yr)), eq("d'=d/\\gamma", U(d / g, ly)) }
end
function tasks.length(r, en)
  local v, L = r.pick({ 0.6, 0.8, 0.28, 0.96 }), r.int(50, 400, 25)
  local g = gamma(v)
  return en and ("A spaceship has a length of " .. Q(L, "m") .. " at rest. It passes a space station at " .. V(v) .. ". How long is it for the station? How long does it take to pass a point of the station ($c=3\\cdot10^8\\,\\text{m/s}$)?")
      or ("Ein Raumschiff ist in Ruhe " .. Q(L, "m") .. " lang. Es fliegt mit " .. V(v) .. " an einer Raumstation vorbei. Wie lang ist es für die Station? Wie lange braucht es, um an einem Punkt der Station vorbeizufliegen ($c=3\\cdot10^8\\,\\text{m/s}$)?"),
    nil, { eq("L=L_0/\\gamma", U(L / g, "m")), eq("\\Delta t=L/v", U(L / g / (v * 0.3), "ns")) }
end
-- Alter der Zwillinge
function tasks.twins(r, en)
  local v, d, a = r.pick(SPEED), r.int(4, 24, 4), r.int(20, 35)
  local ly, yr = units(en)
  local g = gamma(v)
  local T0 = 2 * d / v
  return en and ("Two twins are " .. a .. " years old. One of them flies at " .. V(v) .. " to a star at a distance of " .. Q(d, ly) .. " and returns at once at the same speed. How old are the two when they meet again?")
      or ("Zwei Zwillinge sind " .. a .. " Jahre alt. Einer fliegt mit " .. V(v) .. " zu einem " .. Q(d, ly) .. " entfernten Stern und kehrt sofort mit gleicher Geschwindigkeit zurück. Wie alt sind beide, wenn sie sich wieder treffen?"),
    nil, { eq("\\Delta t=2d/v", U(T0, yr)), eq("\\Delta t'=\\Delta t/\\gamma", U(T0 / g, yr)),
      { label = en and "on Earth" or "auf der Erde", text = "$" .. U(a + T0, yr) .. "$" }, { label = en and "travelling" or "gereist", text = "$" .. U(a + T0 / g, yr) .. "$" } }
end
-- Myonen; case: keine
function tasks.muon(r, en)
  local v, h = r.pick({ 0.99, 0.995, 0.998 }), r.int(3, 12)
  local g, half = gamma(v), 1.52                 -- Halbwertszeit 1,52 Mikrosekunden
  local t = h * 1000 / (v * 299.792458)
  return en and ("Muons are created at an altitude of " .. Q(h, "km") .. " and fly down at " .. V(v) .. ". Their half-life at rest is $" .. U(half, "\\textmu s") .. "$. How long do they take to reach the ground, as seen from the Earth and for the muons? Which fraction $N/N_0$ arrives, and which would arrive without time dilation?")
      or ("Myonen entstehen in " .. Q(h, "km") .. " Höhe und fliegen mit " .. V(v) .. " nach unten. Ihre Halbwertszeit in Ruhe beträgt $" .. U(half, "\\textmu s") .. "$. Wie lange brauchen sie bis zum Boden, von der Erde aus und für die Myonen? Welcher Anteil $N/N_0$ kommt an, und welcher wäre es ohne Zeitdilatation?"),
    nil, { eq("t=h/v", U(t, "\\textmu s")), eq("t'=t/\\gamma", U(t / g, "\\textmu s")),
      eq("N/N_0=2^{-t'/T}", N(100 * 2 ^ (-t / g / half)) .. "\\,\\%"),
      { full = (en and "without time dilation: " or "ohne Zeitdilatation: ") .. "$2^{-t/T}=" .. N(100 * 2 ^ (-t / half), 2) .. "\\,\\%$",
        label = en and "without time dilation" or "ohne Zeitdilatation", text = "$" .. N(100 * 2 ^ (-t / half), 2) .. "\\,\\%$" } }
end
-- Dopplereffekt; case=away oder towards
function tasks.doppler(r, en)
  local v, l = r.int(1, 8) / 10, r.int(400, 640, 20)
  local away = r.pick({ true, false })
  if r.case then away = r.case ~= "towards" end
  local k = sqrt((1 + v) / (1 - v)) if not away then k = 1 / k end
  return en and ("A spaceship " .. (away and "recedes from" or "approaches") .. " the Earth at " .. V(v) .. " and sends light of the wavelength " .. Q(l, "nm") .. ". Which wavelength is received on Earth? The ship sends one signal per minute. How much time passes on Earth between two signals?")
      or ("Ein Raumschiff " .. (away and "entfernt sich mit " .. V(v) .. " von der Erde" or "nähert sich der Erde mit " .. V(v)) .. " und sendet Licht der Wellenlänge " .. Q(l, "nm") .. ". Welche Wellenlänge kommt auf der Erde an? Das Schiff sendet jede Minute ein Signal. Wie viel Zeit vergeht auf der Erde zwischen zwei Signalen?"),
    nil, { eq("\\lambda_E=\\lambda_S\\sqrt{\\dfrac{c" .. (away and "+" or "-") .. "v}{c" .. (away and "-" or "+") .. "v}}", U(l * k, "nm")), eq("T_E", U(60 * k, "s")) }
end
-- Abstand zweier Ereignisse; case=time oder space
function tasks.interval(r, en)
  local P = r.pick({ { 3, 5 }, { 5, 13 }, { 6, 10 }, { 8, 10 }, { 4, 5 }, { 7, 25 }, { 9, 15 } })
  local time = r.pick({ true, false })
  if r.case then time = r.case ~= "space" end
  local x, t = P[1], P[2]
  if not time then x, t = t, x end
  local ly, yr = units(en)
  local s = sqrt(abs(t * t - x * x))
  local q = "$\\Delta x=" .. U(x, ly) .. "$ " .. (en and "and" or "und") .. " $\\Delta t=" .. U(t, yr) .. "$"
  local sol
  if time then sol = { { label = en and "Cause possible" or "Ursache möglich", text = en and "yes, since $c\\,\\Delta t>\\Delta x$" or "ja, denn $c\\,\\Delta t>\\Delta x$", width = "9em" },
    eq("v=\\Delta x/\\Delta t", N(x / t) .. "\\,c"), eq("\\Delta\\tau=\\sqrt{\\Delta t^2-\\Delta x^2/c^2}", U(s, yr)) }
  else sol = { { label = en and "Cause possible" or "Ursache möglich", text = en and "no, since $c\\,\\Delta t<\\Delta x$" or "nein, denn $c\\,\\Delta t<\\Delta x$", width = "9em" },
    eq("v=c^2\\,\\Delta t/\\Delta x", N(t / x) .. "\\,c"), eq("\\Delta s=\\sqrt{\\Delta x^2-c^2\\,\\Delta t^2}", U(s, ly)) } end
  return (en and "Two events are separated by " .. q .. " in $S$. Can the first be the cause of the second? "
      or "Zwei Ereignisse haben in $S$ den Abstand " .. q .. ". Kann das erste die Ursache des zweiten sein? ") ..
    (time and (en and "At which speed does a clock move which is present at both, and which time does it show between them?" or "Wie schnell bewegt sich eine Uhr, die bei beiden dabei ist, und welche Zeit zeigt sie dazwischen an?")
      or (en and "In a certain frame both happen simultaneously. How fast does it move, and how far apart are the events there?" or "In einem bestimmten System finden beide gleichzeitig statt. Wie schnell bewegt es sich, und wie weit liegen die Ereignisse dort auseinander?")),
    nil, sol
end
-- Gleichzeitigkeit
function tasks.simultaneity(r, en)
  local v, d = r.pick(SPEED), r.int(300, 1500, 150)
  local g = gamma(v)
  local dt = g * v * d / 0.3 / 1000            -- in Mikrosekunden
  return en and ("Two lightning bolts strike a straight track simultaneously for the platform, " .. Q(d, "m") .. " apart. A very fast train travels at " .. V(v) .. " from the first point $A$ towards the second point $B$. Which bolt strikes first for the passengers, and by how much ($c=3\\cdot10^8\\,\\text{m/s}$)?")
      or ("Zwei Blitze schlagen für den Bahnsteig gleichzeitig in ein gerades Gleis ein, " .. Q(d, "m") .. " voneinander entfernt. Ein sehr schneller Zug fährt mit " .. V(v) .. " vom ersten Ort $A$ zum zweiten Ort $B$. Welcher Blitz schlägt für die Fahrgäste zuerst ein, und wie viel früher ($c=3\\cdot10^8\\,\\text{m/s}$)?"),
    nil, { { label = en and "first" or "zuerst", text = "$B$" }, eq("\\Delta t'=\\gamma\\,v\\,\\Delta x/c^2", U(dt, "\\textmu s")) }
end
-- Energie eines Teilchens
function tasks.energy(r, en)
  local p = r.pick({ { "Elektron", "electron", 0.511, "Ein", "An" }, { "Proton", "proton", 938.3, "Ein", "A" } })
  if r.case then p = r.case == "proton" and { "Proton", "proton", 938.3, "Ein", "A" } or { "Elektron", "electron", 0.511, "Ein", "An" } end
  local v = r.pick({ 0.5, 0.6, 0.8, 0.9, 0.95, 0.99 })
  local g = gamma(v)
  return en and (p[5] .. " " .. p[2] .. " ($mc^2=" .. U(p[3], "MeV", 4) .. "$) has the speed " .. V(v) .. ". Compute its total energy, its kinetic energy and its momentum. Compare the kinetic energy with the classical value $\\frac12mv^2$.")
      or (p[4] .. " " .. p[1] .. " ($mc^2=" .. U(p[3], "MeV", 4) .. "$) hat die Geschwindigkeit " .. V(v) .. ". Berechne Gesamtenergie, kinetische Energie und Impuls. Vergleiche die kinetische Energie mit dem klassischen Wert $\\frac12mv^2$."),
    nil, { eq("E=\\gamma\\,mc^2", U(g * p[3], "MeV")), eq("E_\\text{kin}=(\\gamma-1)\\,mc^2", U((g - 1) * p[3], "MeV")),
      eq("p=\\gamma\\,mv", U(g * v * p[3], "MeV") .. "/c"), eq("\\tfrac12mv^2", U(v * v / 2 * p[3], "MeV")) }
end

local B = WS.new{ stem = "rel", package = "hhgym-relativity", tasks = tasks, warn = warn,
  color = "relsolutioncolor", blank = "\\reltaskblank",
  narrow = function(pic) return "\\resizebox{!}{\\ifdim\\height>4.5cm 4.5cm\\else\\height\\fi}{" .. pic .. "}" end }
function T.exercise(kind, opts, name, lang, solutions)
  local L = {}
  B[kind]({ opts = opts, args = { name }, lang = lang, solutions = solutions }, { emit = function(_, s) L[#L + 1] = s end })
  return (table.concat(L, " "):gsub("\n", " "):gsub("~", "\\nobreakspace{}"))
end
end
