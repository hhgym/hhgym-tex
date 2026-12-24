-- hhgym-lux-worksheet.lua -- Bibliothek worksheet: Aufgaben, Loesungswege, Aufgabenblaetter
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- types.<Art>(R, m, L) liefert eine Aufgabe:
--   text    Aufgabentext, steps = {{Text, Formel}, ...} Loesungsweg
--   answers = {{Zeichen, Wert, Einheit, Stellen} oder {Zeichen, Wort}, ...}
--   values  Werte fuer \luxValue, pic = Bild als TeX-Code, box = Bildrahmen, lib = noetige Bibliothek
-- R: Zufall (pick, int, from), L(de, en): Sprache. Die Aufgabe haengt nur von type, case und
-- seed ab. Sie wird deshalb nicht gespeichert, sondern bei Bedarf neu berechnet.
return function(T)
local K, O = T.K, T.O
local N = require("hhgym-base-num")
local cmd, set, num, on, list, warn = T.cmd, T.set, T.num, T.on, T.list, T.warn
local abs, max, min, floor = math.abs, math.max, math.min, math.floor
local rad, deg, sin, cos, asin, atan = math.rad, math.deg, math.sin, math.cos, math.asin, math.atan
local trim = K.trim
local function text(v) if v == nil or v == true or v == false then return nil end return trim(K.stripbraces(tostring(v))) end
local function round(x, d) local q = 10 ^ (d or 0) return floor(x * q + 0.5) / q end

-- Zahl und Groesse im Mathemodus
local function Z(x, d) return "\\pgfmathprintnumber[fixed,precision=" .. (d or 2) .. "]{" .. K.fmt(round(x, d or 2), d or 2) .. "}" end
local units = { cm = "\\,\\mathrm{cm}", m = "\\,\\mathrm{m}", mm = "\\,\\mathrm{mm}", nm = "\\,\\mathrm{nm}", deg = "^\\circ",
  dpt = "\\,\\mathrm{dpt}", D = "\\,\\mathrm{D}", percent = "\\,\\%", [""] = "" }
local function U(x, u, d) return Z(x, d) .. units[u or ""] end
local function M(sym, x, u, d) return "$" .. sym .. "=" .. U(x, u, d) .. "$" end
local function neg(x, d) return x < 0 and "(" .. Z(x, d) .. ")" or Z(x, d) end

local types, order = {}, {}
local function new(name, f) types[name] = f; order[#order+1] = name end
local function case(R, m, t)
  local c = text(m.case)
  if c and c ~= "random" then
    for _, k in ipairs(t) do if k == c then return c end end
    warn("case=" .. c .. " gibt es hier nicht: " .. table.concat(t, ", "))
  end
  return R.from(t)
end

------------------------------------------------------------------------
-- Abbildung an Linse und Hohlspiegel
------------------------------------------------------------------------
local function rahmen(x1, y1, x2, y2) return { x1, y1, x2, y2 } end
local function abbildung(R, L, f, g, G, mirror)
  local b = f * g / (g - f)
  local B = abs(b / g) * G
  local virt = b < 0
  local art = virt and L("virtuell, aufrecht", "virtual, upright") or L("reell, umgekehrt", "real, inverted")
  local groesse = abs(B - G) < 1e-6 and L("gleich groß", "same size") or B > G and L("vergrößert", "enlarged") or L("verkleinert", "reduced")
  local t = { values = { f = f, g = g, G = G, b = b, B = B, scale = B / G } }
  t.answers = { { "b", b, "cm", 2 }, { "B", B, "cm", 2 }, { L("Bild", "image"), art .. ", " .. groesse } }
  t.steps = {
    { L("Linsengleichung", mirror and "mirror equation" or "lens equation"), "\\frac1f=\\frac1g+\\frac1b\\;\\Rightarrow\\; b=\\frac{f\\,g}{g-f}" },
    { L("Bildweite", "image distance"), "b=\\frac{" .. neg(f) .. "\\cdot " .. Z(g) .. "}{" .. Z(g) .. (f < 0 and "+" or "-") .. Z(abs(f)) .. "}\\,\\mathrm{cm}=" .. U(b, "cm") },
    { L("Bildgröße", "image size"), "B=\\frac{|b|}{g}\\,G=\\frac{" .. Z(abs(b)) .. "}{" .. Z(g) .. "}\\cdot " .. U(G, "cm") .. "=" .. U(B, "cm") },
    { L("Art des Bildes", "kind of image"), "b" .. (virt and "<" or ">") .. "0:\\;\\text{" .. art .. ", " .. groesse .. "}" } }
  if mirror then t.steps[1][1] = L("Abbildungsgleichung", "mirror equation") end
  local xb = (mirror or virt) and -abs(b) or b
  if mirror and virt then xb = abs(b) end
  local xl, xr = min(-g, xb, -abs(f)) - 0.8, max(xb, abs(f)) + 0.8
  if mirror then xr = max(xb, 0) + 0.8 end
  local h = max(G, B, 1.2) + 0.5
  if mirror or virt then t.box = rahmen(xl, -h, xr, h) else t.box = rahmen(xl, -h, xr, h) end
  t.pic = "\\lux" .. (mirror and "Mirror" or "Lens") .. "[name=L, f=" .. K.fmt(f, 3) .. ", height=" .. K.fmt(2 * h - 0.3, 2) .. ", focal points]{0}"
    .. "\\luxObject[name=G, height=" .. K.fmt(G, 2) .. ", label=$G$]{" .. K.fmt(-g, 3) .. "}"
    .. "\\luxImage[principal rays, label=$B$, solution]{L}{G}"
  t.axis = true
  return t
end
-- Vergroesserung b/g so gewaehlt, dass g und b hoechstens eine Nachkommastelle haben
local function gegenstandsweite(R, f, c)
  if c == "real" then return f * R.from{ 1.5, 2, 3, 1.5, 3 } end
  if c == "virtual" then return f * 0.5 end
  return abs(f) * R.from{ 1, 2, 1.5, 3 }
end
new("lens", function(R, m, L)
  local c = case(R, m, { "real", "virtual", "diverging" })
  local f = (c == "diverging" and -1 or 1) * R.from{ 2, 2.4, 3 }
  local g, G = gegenstandsweite(R, f, c), R.from{ 1, 1.2, 1.5 }
  local t = abbildung(R, L, f, g, G)
  t.text = L("Ein Gegenstand der Höhe " .. M("G", G, "cm") .. " steht " .. M("g", g, "cm") .. " vor einer "
      .. (f < 0 and "Zerstreuungslinse" or "Sammellinse") .. " mit " .. M("f", f, "cm") .. ". Konstruiere das Bild. Berechne Bildweite und Bildgröße und beschreibe das Bild.",
    "An object of height " .. M("G", G, "cm") .. " is placed " .. M("g", g, "cm") .. " in front of a "
      .. (f < 0 and "diverging" or "converging") .. " lens with " .. M("f", f, "cm") .. ". Construct the image. Calculate its distance and size and describe the image.")
  return t
end)
new("mirror", function(R, m, L)
  local c = case(R, m, { "real", "virtual" })
  local f = R.from{ 2, 2.4, 3 }
  local g, G = gegenstandsweite(R, f, c), R.from{ 1, 1.2 }
  local t = abbildung(R, L, f, g, G, true)
  table.insert(t.steps, 1, { L("Brennweite", "focal length"), "f=\\frac r2=" .. U(f, "cm") })
  t.text = L("Ein Gegenstand der Höhe " .. M("G", G, "cm") .. " steht " .. M("g", g, "cm") .. " vor einem Hohlspiegel mit dem Krümmungsradius "
      .. M("r", 2 * f, "cm") .. ". Konstruiere das Bild. Berechne Bildweite und Bildgröße und beschreibe das Bild.",
    "An object of height " .. M("G", G, "cm") .. " is placed " .. M("g", g, "cm") .. " in front of a concave mirror with radius of curvature "
      .. M("r", 2 * f, "cm") .. ". Construct the image. Calculate its distance and size and describe the image.")
  return t
end)
new("focal length", function(R, m, L)
  local f = R.from{ 5, 6, 8, 10, 12, 15 }
  local q = R.from{ 0.25, 0.5, 1, 2, 4 }
  local g, b = f * (1 + 1 / q), f * (1 + q)
  return { values = { f = f, g = g, b = b, D = 100 / f },
    text = L("Eine Kerze steht " .. M("g", g, "cm") .. " vor einer Sammellinse. Auf einem Schirm " .. M("b", b, "cm") .. " hinter der Linse ist ihr Bild scharf. Bestimme Brennweite und Brechkraft.",
      "A candle is placed " .. M("g", g, "cm") .. " in front of a converging lens. Its image is sharp on a screen " .. M("b", b, "cm") .. " behind the lens. Find the focal length and the power."),
    answers = { { "f", f, "cm", 2 }, { "D", 100 / f, L("dpt", "D"), 2 } },
    steps = { { L("Linsengleichung", "lens equation"), "\\frac1f=\\frac1g+\\frac1b\\;\\Rightarrow\\; f=\\frac{g\\,b}{g+b}" },
      { L("Brennweite", "focal length"), "f=\\frac{" .. Z(g) .. "\\cdot " .. Z(b) .. "}{" .. Z(g) .. "+" .. Z(b) .. "}\\,\\mathrm{cm}=" .. U(f, "cm") },
      { L("Brechkraft", "power"), "D=\\frac1f=\\frac1{" .. U(f / 100, "m", 3) .. "}=" .. U(100 / f, L("dpt", "D")) } } }
end)
new("lens maker", function(R, m, L)
  local n = R.from{ 1.5, 1.6 }
  local r1, r2 = R.from{ 10, 12, 15, 20 }, R.from{ 10, 20, 30, 40 }
  local f = 1 / ((n - 1) * (1 / r1 + 1 / r2))
  return { values = { f = f, n = n, R1 = r1, R2 = r2 },
    text = L("Eine dünne bikonvexe Linse aus Glas (" .. M("n", n) .. ") hat die Krümmungsradien " .. M("r_1", r1, "cm") .. " und " .. M("r_2", r2, "cm") .. ". Berechne ihre Brennweite in Luft.",
      "A thin biconvex glass lens (" .. M("n", n) .. ") has the radii of curvature " .. M("r_1", r1, "cm") .. " and " .. M("r_2", r2, "cm") .. ". Calculate its focal length in air."),
    answers = { { "f", f, "cm", 1 } },
    steps = { { L("Linsenmacherformel", "lens maker's equation"), "\\frac1f=(n-1)\\left(\\frac1{r_1}+\\frac1{r_2}\\right)" },
      { L("Einsetzen", "insert"), "\\frac1f=" .. Z(n - 1) .. "\\left(\\frac1{" .. U(r1, "cm") .. "}+\\frac1{" .. U(r2, "cm") .. "}\\right)=" .. Z(1 / f, 4) .. "\\,\\tfrac1{\\mathrm{cm}}" },
      { L("Brennweite", "focal length"), "f=" .. U(f, "cm", 1) } } }
end)

------------------------------------------------------------------------
-- Brechung
------------------------------------------------------------------------
local stoffe = { { "Wasser", "water", 1.33 }, { "Glas", "glass", 1.5 }, { "Plexiglas", "acrylic glass", 1.49 }, { "Diamant", "diamond", 2.42 } }
new("refraction", function(R, m, L)
  local c = case(R, m, { "into", "out" })
  local s = R.from(stoffe)
  local n = s[3]
  local n1, n2 = 1, n
  local a = 5 * R.int(4, 14)
  if c == "out" then n1, n2 = n, 1; a = max(5, floor(0.85 * deg(asin(1 / n)) / 5) * 5 - 5 * R.int(0, 1)) end
  local b = deg(asin(n1 * sin(rad(a)) / n2))
  local nm = L(s[1], s[2])
  local von, nach = L("Luft", "air"), nm
  if c == "out" then von, nach = nach, von end
  local x = 2 * sin(rad(max(a, b))) + 0.7
  return { values = { angle = a, refraction = b, n = n },
    text = L("Ein Lichtstrahl in " .. von .. " trifft unter dem Einfallswinkel " .. M("\\alpha", a, "deg") .. " auf die Grenzfläche zu " .. nach .. " (" .. nm .. ": " .. M("n", n) .. "). Berechne den Brechungswinkel und zeichne den gebrochenen Strahl.",
      "A light ray in " .. von .. " hits the boundary to " .. nach .. " at the angle of incidence " .. M("\\alpha", a, "deg") .. " (" .. nm .. ": " .. M("n", n) .. "). Calculate the angle of refraction and draw the refracted ray."),
    answers = { { "\\beta", b, "deg", 1 } },
    steps = { { L("Brechungsgesetz", "law of refraction"), "n_1\\sin\\alpha=n_2\\sin\\beta\\;\\Rightarrow\\;\\sin\\beta=\\frac{n_1}{n_2}\\sin\\alpha" },
      { L("Einsetzen", "insert"), "\\sin\\beta=\\frac{" .. Z(n1) .. "}{" .. Z(n2) .. "}\\cdot\\sin " .. U(a, "deg") .. "=" .. Z(sin(rad(b)), 3) },
      { L("Brechungswinkel", "angle of refraction"), "\\beta=" .. U(b, "deg", 1) } },
    box = rahmen(-x, -2.1, x, 2.1),
    pic = "\\luxInterface[name=W, above=" .. K.fmt(n1, 3) .. ", below=" .. K.fmt(n2, 3) .. ", width=" .. K.fmt(2 * x, 3) .. ", height=4]{0}"
      .. "\\node[lux label, below left] at (" .. K.fmt(x, 3) .. ",2) {" .. von .. "};\\node[lux label, above right] at (" .. K.fmt(-x, 3) .. ",-2) {" .. nach .. "};"
      .. "\\draw[lux normal] (0,-1.9) -- (0,1.9);"
      .. "\\draw[lux ray] (" .. K.fmt(90 + a, 3) .. ":2) -- (0,0);"
      .. "\\draw[lux angle] (90:0.8) arc[start angle=90, end angle=" .. K.fmt(90 + a, 3) .. ", radius=0.8];"
      .. "\\node[lux angle label] at (" .. K.fmt(90 + a / 2, 3) .. ":1.08) {$\\alpha$};"
      .. "\\hhgymIfSolutions{\\draw[lux ray] (0,0) -- (" .. K.fmt(-90 + b, 3) .. ":2);"
      .. "\\draw[lux angle] (-90:0.8) arc[start angle=-90, end angle=" .. K.fmt(-90 + b, 3) .. ", radius=0.8];"
      .. "\\node[lux angle label] at (" .. K.fmt(-90 + b / 2, 3) .. ":1.08) {$\\beta$};}{}" }
end)
new("critical angle", function(R, m, L)
  local s = R.from(stoffe)
  local a = deg(asin(1 / s[3]))
  return { values = { n = s[3], ["critical angle"] = a },
    text = L("Berechne den Grenzwinkel der Totalreflexion beim Übergang von " .. s[1] .. " (" .. M("n", s[3]) .. ") in Luft.",
      "Calculate the critical angle of total internal reflection for light passing from " .. s[2] .. " (" .. M("n", s[3]) .. ") into air."),
    answers = { { "\\alpha_\\mathrm{g}", a, "deg", 1 } },
    steps = { { L("Grenzfall", "limiting case"), "\\beta=90^\\circ\\;\\Rightarrow\\; n\\sin\\alpha_\\mathrm{g}=1" },
      { L("Grenzwinkel", "critical angle"), "\\sin\\alpha_\\mathrm{g}=\\frac1{" .. Z(s[3]) .. "}=" .. Z(1 / s[3], 3) .. "\\;\\Rightarrow\\;\\alpha_\\mathrm{g}=" .. U(a, "deg", 1) } } }
end)
new("prism", function(R, m, L)
  local e, n = R.from{ 30, 45, 60 }, R.from{ 1.5, 1.6, 1.65 }
  local d = 2 * deg(asin(n * sin(rad(e / 2)))) - e
  return { values = { apex = e, n = n, deviation = d, angle = (d + e) / 2 },
    text = L("Ein Prisma mit dem brechenden Winkel " .. M("\\varepsilon", e, "deg") .. " besteht aus Glas mit " .. M("n", n) .. ". Berechne die kleinste Ablenkung und den zugehörigen Einfallswinkel.",
      "A prism with the refracting angle " .. M("\\varepsilon", e, "deg") .. " is made of glass with " .. M("n", n) .. ". Calculate the minimum deviation and the corresponding angle of incidence."),
    answers = { { "\\delta_{\\min}", d, "deg", 1 }, { "\\alpha", (d + e) / 2, "deg", 1 } },
    steps = { { L("symmetrischer Durchgang", "symmetric path"), "\\beta=\\frac\\varepsilon2=" .. U(e / 2, "deg", 1) },
      { L("Einfallswinkel", "angle of incidence"), "\\sin\\alpha=n\\sin\\beta=" .. Z(n * sin(rad(e / 2)), 3) .. "\\;\\Rightarrow\\;\\alpha=" .. U((d + e) / 2, "deg", 1) },
      { L("Ablenkung", "deviation"), "\\delta_{\\min}=2\\alpha-\\varepsilon=" .. U(d, "deg", 1) } } }
end)

------------------------------------------------------------------------
-- Instrumente
------------------------------------------------------------------------
new("telescope", function(R, m, L)
  local c = case(R, m, { "kepler", "galilei" })
  local f2 = R.from{ 2, 2.5, 4, 5 }
  local v = R.from{ 8, 10, 20, 25, 30 }
  local f1 = v * f2
  local s = c == "kepler" and 1 or -1
  local w = c == "kepler" and { "keplersches", "Keplerian" } or { "galileisches", "Galilean" }
  return { values = { magnification = v, f1 = f1, f2 = s * f2, length = f1 + s * f2 },
    text = L("Ein " .. w[1] .. " Fernrohr hat ein Objektiv mit " .. M("f_1", f1, "cm") .. " und ein Okular mit " .. M("f_2", s * f2, "cm") .. ". Berechne Vergrößerung und Länge des Fernrohrs.",
      "A " .. w[2] .. " telescope has an objective with " .. M("f_1", f1, "cm") .. " and an eyepiece with " .. M("f_2", s * f2, "cm") .. ". Calculate the magnification and the length of the telescope."),
    answers = { { L("V", "M"), v, "", 1 }, { "l", f1 + s * f2, "cm", 1 } },
    steps = { { L("Vergrößerung", "magnification"), L("V", "M") .. "=\\frac{f_1}{|f_2|}=\\frac{" .. Z(f1) .. "}{" .. Z(f2) .. "}=" .. Z(v) },
      { L("Länge", "length"), "l=f_1+f_2=" .. Z(f1) .. "\\,\\mathrm{cm}" .. (s < 0 and "-" or "+") .. U(f2, "cm") .. "=" .. U(f1 + s * f2, "cm") } } }
end)
new("microscope", function(R, m, L)
  local f1, f2, t = R.from{ 0.4, 0.5, 0.8, 1 }, R.from{ 2.5, 5 }, 16
  local v1, v2 = t / f1, 25 / f2
  return { values = { magnification = v1 * v2, f1 = f1, f2 = f2 },
    text = L("Ein Mikroskop hat die optische Tubuslänge " .. M("t", t, "cm") .. ", ein Objektiv mit " .. M("f_1", f1 * 10, "mm") .. " und ein Okular mit " .. M("f_2", f2 * 10, "mm") .. ". Berechne die Gesamtvergrößerung (deutliche Sehweite " .. M("s_0", 25, "cm") .. ").",
      "A microscope has the optical tube length " .. M("t", t, "cm") .. ", an objective with " .. M("f_1", f1 * 10, "mm") .. " and an eyepiece with " .. M("f_2", f2 * 10, "mm") .. ". Calculate the total magnification (near point distance " .. M("s_0", 25, "cm") .. ")."),
    answers = { { L("V", "M"), v1 * v2, "", 0 } },
    steps = { { L("Objektiv", "objective"), "\\frac{t}{f_1}=" .. Z(v1) }, { L("Okular", "eyepiece"), "\\frac{s_0}{f_2}=" .. Z(v2) },
      { L("Gesamtvergrößerung", "total magnification"), L("V", "M") .. "=" .. Z(v1) .. "\\cdot " .. Z(v2) .. "=" .. Z(v1 * v2, 0) } } }
end)
new("glasses", function(R, m, L)
  local s = R.from{ 20, 25, 40, 50, 80, 100, 200 }
  return { values = { D = -100 / s, f = -s },
    text = L("Ein kurzsichtiges Auge sieht nur bis zur Entfernung " .. M("s", s, "cm") .. " scharf (Fernpunkt). Welche Brechkraft muss die Brille haben, damit weit entfernte Gegenstände scharf erscheinen? Der Abstand zwischen Brille und Auge wird vernachlässigt.",
      "A short-sighted eye sees sharply only up to the distance " .. M("s", s, "cm") .. " (far point). What power must the glasses have to make distant objects appear sharp? Neglect the distance between glasses and eye."),
    answers = { { "D", -100 / s, L("dpt", "D"), 2 } },
    steps = { { L("Bedingung", "condition"), "g\\to\\infty,\\quad b=-s\\;\\Rightarrow\\; f=" .. U(-s, "cm") },
      { L("Brechkraft", "power"), "D=\\frac1f=\\frac1{" .. U(-s / 100, "m") .. "}=" .. U(-100 / s, L("dpt", "D")) } } }
end)

------------------------------------------------------------------------
-- Wellenoptik und Polarisation
------------------------------------------------------------------------
local farben = { 405, 450, 532, 589, 633, 650 }
new("double slit", function(R, m, L)
  local c = case(R, m, { "spacing", "wavelength" })
  local l, d, a = R.from(farben), R.from{ 0.1, 0.2, 0.25, 0.4, 0.5 }, R.from{ 1.5, 2, 2.5, 3, 4 }
  local s = l * 1e-6 * a * 1e3 / d                 -- mm
  local t = { values = { ["fringe spacing"] = s, wavelength = l, spacing = d, distance = a }, lib = "waves" }
  if c == "spacing" then
    t.text = L("Licht der Wellenlänge " .. M("\\lambda", l, "nm") .. " fällt auf einen Doppelspalt mit dem Spaltabstand " .. M("d", d, "mm") .. ". Der Schirm steht " .. M("a", a, "m") .. " dahinter. Berechne den Abstand benachbarter heller Streifen.",
      "Light of wavelength " .. M("\\lambda", l, "nm") .. " falls on a double slit with slit spacing " .. M("d", d, "mm") .. ". The screen is " .. M("a", a, "m") .. " behind it. Calculate the distance of neighbouring bright fringes.")
    t.answers = { { "\\Delta x", s, "mm", 2 } }
    t.steps = { { L("kleine Winkel", "small angles"), "\\frac{\\Delta x}{a}=\\frac\\lambda d\\;\\Rightarrow\\;\\Delta x=\\frac{\\lambda\\,a}{d}" },
      { L("Streifenabstand", "fringe spacing"), "\\Delta x=\\frac{" .. U(l, "nm") .. "\\cdot " .. U(a, "m") .. "}{" .. U(d, "mm") .. "}=" .. U(s, "mm") } }
  else
    local x10 = round(10 * s, 0)                    -- Messwert in ganzen mm
    l = x10 / 10 * d / a * 1e3
    t.values.wavelength, t.values["fringe spacing"] = l, x10 / 10
    t.text = L("Hinter einem Doppelspalt (" .. M("d", d, "mm") .. ") misst man auf einem Schirm im Abstand " .. M("a", a, "m") .. " über zehn Streifenabstände die Strecke $" .. U(x10, "mm") .. "$. Berechne die Wellenlänge.",
      "Behind a double slit (" .. M("d", d, "mm") .. "), ten fringe spacings on a screen at the distance " .. M("a", a, "m") .. " measure $" .. U(x10, "mm") .. "$. Calculate the wavelength.")
    t.answers = { { "\\lambda", l, "nm", 0 } }
    t.steps = { { L("Streifenabstand", "fringe spacing"), "\\Delta x=\\frac{" .. U(x10, "mm") .. "}{10}=" .. U(x10 / 10, "mm") },
      { L("Wellenlänge", "wavelength"), "\\lambda=\\frac{\\Delta x\\,d}{a}=\\frac{" .. U(x10 / 10, "mm") .. "\\cdot " .. U(d, "mm") .. "}{" .. U(a, "m") .. "}=" .. U(l, "nm", 0) } }
  end
  t.scale = 1
  t.pic = "\\luxDiffraction[slits=2, width=" .. K.fmt(d / 4, 4) .. "mm, spacing=" .. K.fmt(d, 3) .. "mm, distance=" .. K.fmt(a, 2) .. "m, wavelength="
    .. K.fmt(l, 2) .. "nm, show=screen, range=" .. K.fmt(max(20, 10 * floor(1.2 * s)), 2) .. "mm]{0}"
  return t
end)
new("grating", function(R, m, L)
  local l, z = R.from(farben), R.from{ 100, 200, 300, 500, 600 }
  local g = 1e6 / z                                -- nm
  local top = floor(g / l + 1e-9)
  local k = R.int(1, min(2, top))
  local a = deg(asin(k * l / g))
  return { values = { angle = a, ["highest order"] = top, wavelength = l, order = k },
    text = L("Licht der Wellenlänge " .. M("\\lambda", l, "nm") .. " fällt senkrecht auf ein Gitter mit $" .. Z(z) .. "$ Strichen pro Millimeter. Unter welchem Winkel liegt das Maximum der Ordnung $" .. k .. "$? Welche Ordnung ist die höchste?",
      "Light of wavelength " .. M("\\lambda", l, "nm") .. " falls perpendicularly on a grating with $" .. Z(z) .. "$ lines per millimetre. At what angle is the maximum of order $" .. k .. "$? What is the highest order?"),
    answers = { { "\\alpha_" .. k, a, "deg", 1 }, { "k_{\\max}", top, "", 0 } },
    steps = { { L("Gitterkonstante", "grating constant"), "g=\\frac{1\\,\\mathrm{mm}}{" .. Z(z) .. "}=" .. U(g, "nm", 0) },
      { L("Winkel", "angle"), "\\sin\\alpha_" .. k .. "=\\frac{" .. k .. "\\cdot\\lambda}{g}=" .. Z(k * l / g, 3) .. "\\;\\Rightarrow\\;\\alpha_" .. k .. "=" .. U(a, "deg", 1) },
      { L("höchste Ordnung", "highest order"), "k\\le\\frac g\\lambda=" .. Z(g / l, 2) .. "\\;\\Rightarrow\\; k_{\\max}=" .. top } } }
end)
new("gaussian beam", function(R, m, L)
  local l, w = R.from{ 532, 633, 1064 }, R.from{ 0.2, 0.25, 0.4, 0.5 }
  local z = R.from{ 1, 2, 5, 10 }
  local zR = math.pi * w * w * 1e3 / l               -- m
  local q = w * math.sqrt(1 + (z / zR) ^ 2)
  return { values = { ["rayleigh length"] = zR, radius = q, waist = w, wavelength = l },
    text = L("Ein Laserstrahl mit " .. M("\\lambda", l, "nm") .. " hat an der engsten Stelle den Radius " .. M("w_0", w, "mm") .. ". Berechne die Rayleigh-Länge und den Strahlradius in $" .. U(z, "m") .. "$ Entfernung von dieser Stelle.",
      "A laser beam with " .. M("\\lambda", l, "nm") .. " has the radius " .. M("w_0", w, "mm") .. " at its waist. Calculate the Rayleigh length and the beam radius at a distance of $" .. U(z, "m") .. "$ from the waist."),
    answers = { { "z_R", zR, "m", 2 }, { "w", q, "mm", 2 } },
    steps = { { L("Rayleigh-Länge", "Rayleigh length"), "z_R=\\frac{\\pi w_0^2}{\\lambda}=" .. U(zR, "m") },
      { L("Strahlradius", "beam radius"), "w=w_0\\sqrt{1+(z/z_R)^2}=" .. Z(w) .. "\\cdot\\sqrt{1+" .. Z((z / zR) ^ 2, 2) .. "}\\,\\mathrm{mm}=" .. U(q, "mm") } } }
end)
new("depth of field", function(R, m, L)
  local f, k, g = R.from{ 28, 35, 50, 85 }, R.from{ 2.8, 4, 5.6, 8 }, R.from{ 2, 3, 4 }
  local c = 0.03
  local h = f * f / (k * c) + f                      -- mm
  local s = g * 1000
  local a = s * (h - f) / (h + s - 2 * f) / 1000
  local b = s < h and s * (h - f) / (h - s) / 1000 or math.huge
  local far = b < math.huge
  return { values = { near = a, far = b, hyperfocal = h / 1000 },
    text = L("Ein Objektiv mit " .. M("f", f, "mm") .. " ist auf $" .. U(g, "m") .. "$ scharf gestellt, die Blendenzahl ist $k=" .. Z(k) .. "$. Unschärfekreise bis " .. M("c", c, "mm") .. " gelten als scharf. Berechne die hyperfokale Distanz, den Nahpunkt und den Fernpunkt.",
      "A lens with " .. M("f", f, "mm") .. " is focused at $" .. U(g, "m") .. "$, the f-number is $k=" .. Z(k) .. "$. Blur circles up to " .. M("c", c, "mm") .. " count as sharp. Calculate the hyperfocal distance, the near point and the far point."),
    answers = { { "h", h / 1000, "m", 2 }, { "g_n", a, "m", 2 }, far and { "g_f", b, "m", 2 } or { "g_f", L("unendlich", "infinity") } },
    steps = { { L("hyperfokale Distanz", "hyperfocal distance"), "h=\\frac{f^2}{k\\,c}+f=" .. U(h / 1000, "m") },
      { L("Nahpunkt", "near point"), "g_n=\\frac{g\\,(h-f)}{h+g-2f}=" .. U(a, "m") },
      { L("Fernpunkt", "far point"), far and "g_f=\\frac{g\\,(h-f)}{h-g}=" .. U(b, "m") or "g\\ge h\\;\\Rightarrow\\; g_f=\\infty" } } }
end)
new("resolution", function(R, m, L)
  local D, l = R.from{ 6, 8, 10, 15, 20, 25 }, R.from{ 500, 550, 600 }
  local w = 1.22 * l * 1e-9 / (D / 100)
  local s = w * 180 / math.pi * 3600
  local q = R.from{ 0.7, 0.8, 1.3, 1.6 } * s
  q = floor(q * 100 + 0.5) / 100
  local yes = q >= s
  return { values = { resolution = s, separation = q },
    text = L("Ein Fernrohr hat eine Öffnung von " .. M("D", D, "cm") .. ". Welchen kleinsten Winkelabstand kann es bei " .. M("\\lambda", l, "nm") .. " auflösen? Trennt es einen Doppelstern mit dem Abstand $" .. Z(q) .. "''$?",
      "A telescope has an aperture of " .. M("D", D, "cm") .. ". What is the smallest angle it can resolve at " .. M("\\lambda", l, "nm") .. "? Does it separate a double star with a separation of $" .. Z(q) .. "''$?"),
    answers = { { "\\alpha", L("$" .. Z(s) .. "''$", "$" .. Z(s) .. "''$") }, { L("getrennt", "separated"), yes and L("ja", "yes") or L("nein", "no") } },
    steps = { { L("Rayleigh-Kriterium", "Rayleigh criterion"), "\\alpha=" .. Z(1.22) .. "\\,\\frac{\\lambda}{D}=" .. Z(w * 1e6, 2) .. "\\cdot10^{-6}" },
      { L("in Bogensekunden", "in arcseconds"), "\\alpha=" .. Z(s) .. "''" },
      { L("Vergleich", "comparison"), Z(q) .. "''" .. (yes and "\\ge" or "<") .. "\\alpha\\;\\Rightarrow\\;\\text{" .. (yes and L("getrennt", "separated") or L("nicht getrennt", "not separated")) .. "}" } } }
end)
new("resonator", function(R, m, L)
  local c = case(R, m, { "stable", "unstable" })
  local l, r1, r2
  for _ = 1, 200 do
    l, r1, r2 = R.from{ 30, 40, 50, 60, 100 }, R.from{ 40, 50, 80, 100, 200 }, R.from{ 40, 50, 80, 100, 200 }
    local g = (1 - l / r1) * (1 - l / r2)
    if c == "stable" and g > 0.02 and g < 0.98 or c == "unstable" and (g < -0.02 or g > 1.02) then break end
  end
  local g1, g2 = 1 - l / r1, 1 - l / r2
  local ok = g1 * g2 > 0 and g1 * g2 < 1
  local d = 299792458 / (2 * l / 100) / 1e6
  return { values = { g1 = g1, g2 = g2, ["mode spacing"] = d, stable = ok and 1 or 0 },
    text = L("Ein Laserresonator der Länge " .. M("L", l, "cm") .. " hat zwei Hohlspiegel mit den Krümmungsradien " .. M("R_1", r1, "cm") .. " und " .. M("R_2", r2, "cm") .. ". Prüfe, ob er stabil ist, und berechne den Frequenzabstand der Längsmoden.",
      "A laser resonator of length " .. M("L", l, "cm") .. " has two concave mirrors with radii of curvature " .. M("R_1", r1, "cm") .. " and " .. M("R_2", r2, "cm") .. ". Check whether it is stable and calculate the frequency spacing of the longitudinal modes."),
    answers = { { L("Resonator", "resonator"), ok and L("stabil", "stable") or L("instabil", "unstable") }, { "\\Delta f", "$" .. Z(d, 0) .. "\\,\\mathrm{MHz}$" } },
    steps = { { L("Spiegelparameter", "mirror parameters"), "g_1=1-\\frac{L}{R_1}=" .. Z(g1) .. ",\\quad g_2=1-\\frac{L}{R_2}=" .. Z(g2) },
      { L("Stabilität", "stability"), "g_1g_2=" .. Z(g1 * g2, 3) .. ":\\;\\text{" .. (ok and L("zwischen 0 und 1, stabil", "between 0 and 1, stable") or L("nicht zwischen 0 und 1, instabil", "not between 0 and 1, unstable")) .. "}" },
      { L("Modenabstand", "mode spacing"), "\\Delta f=\\frac{c}{2L}=" .. Z(d, 0) .. "\\,\\mathrm{MHz}" } } }
end)
new("coating", function(R, m, L)
  local l, n = R.from{ 500, 520, 550, 580, 600 }, 1.38
  local d = l / 4 / n
  return { values = { thickness = d, wavelength = l, n = n },
    text = L("Eine Linse aus Glas (" .. M("n", 1.5) .. ") wird mit Magnesiumfluorid (" .. M("n_1", n) .. ") entspiegelt. Wie dick muss die Schicht mindestens sein, damit sie bei senkrechtem Einfall die Reflexion von Licht mit " .. M("\\lambda", l, "nm") .. " möglichst stark schwächt?",
      "A glass lens (" .. M("n", 1.5) .. ") gets an antireflection coating of magnesium fluoride (" .. M("n_1", n) .. "). What is the smallest thickness that weakens the reflection of light with " .. M("\\lambda", l, "nm") .. " as much as possible at normal incidence?"),
    answers = { { "d", d, "nm", 0 } },
    steps = { { L("Phasensprung", "phase jump"), L("\\text{an beiden Flächen, er hebt sich heraus}", "\\text{at both surfaces, it cancels}") },
      { L("Auslöschung", "cancellation"), "2\\,n_1 d=\\frac\\lambda2\\;\\Rightarrow\\; d=\\frac{\\lambda}{4\\,n_1}" },
      { L("Dicke", "thickness"), "d=\\frac{" .. U(l, "nm") .. "}{4\\cdot " .. Z(n) .. "}=" .. U(d, "nm", 0) } } }
end)
new("brewster", function(R, m, L)
  local s = R.from(stoffe)
  local a = deg(atan(s[3]))
  return { values = { ["brewster angle"] = a, refraction = 90 - a, n = s[3] },
    text = L("Unter welchem Einfallswinkel ist das an " .. s[1] .. " (" .. M("n", s[3]) .. ") reflektierte Licht vollständig polarisiert? Wie groß ist dann der Brechungswinkel?",
      "At what angle of incidence is light reflected by " .. s[2] .. " (" .. M("n", s[3]) .. ") completely polarised? What is the angle of refraction then?"),
    answers = { { "\\alpha_\\mathrm{B}", a, "deg", 1 }, { "\\beta", 90 - a, "deg", 1 } },
    steps = { { L("Brewster-Winkel", "Brewster angle"), "\\tan\\alpha_\\mathrm{B}=n=" .. Z(s[3]) .. "\\;\\Rightarrow\\;\\alpha_\\mathrm{B}=" .. U(a, "deg", 1) },
      { L("Brechungswinkel", "angle of refraction"), "\\beta=90^\\circ-\\alpha_\\mathrm{B}=" .. U(90 - a, "deg", 1) } } }
end)
new("malus", function(R, m, L)
  local w = R.from{ 20, 30, 40, 45, 50, 60, 70 }
  local I = cos(rad(w)) ^ 2
  return { values = { angle = w, intensity = I / 2 },
    text = L("Unpolarisiertes Licht der Intensität $I_0$ geht durch zwei Polarisatoren, deren Richtungen den Winkel " .. M("\\vartheta", w, "deg") .. " bilden. Welcher Anteil der Intensität bleibt übrig?",
      "Unpolarised light of intensity $I_0$ passes two polarisers whose directions form the angle " .. M("\\vartheta", w, "deg") .. ". Which part of the intensity remains?"),
    answers = { { "I/I_0", 50 * I, "percent", 1 } },
    steps = { { L("erster Polarisator", "first polariser"), "I_1=\\tfrac12 I_0" },
      { L("Gesetz von Malus", "Malus's law"), "I=I_1\\cos^2\\vartheta=\\tfrac12\\cos^2(" .. U(w, "deg") .. ")\\,I_0=" .. Z(I / 2, 3) .. "\\,I_0" } } }
end)
T.tasktypes = types

------------------------------------------------------------------------
-- Aufgaben erzeugen
------------------------------------------------------------------------
local function rng(seed)
  local r = N.rng(floor(seed))
  local u = r.uniform
  for _ = 1, 5 do u() end
  local R = {}
  function R.int(a, b) return a + floor(u() * (b - a + 1) * 0.9999999) end
  function R.from(t) return t[R.int(1, #t)] end
  return R
end
local function make(kind, seed, m, lang)
  local f = types[kind]
  if not f then warn("Aufgabe type=" .. tostring(kind) .. " unbekannt: " .. table.concat(order, ", ")); kind = "lens"; f = types.lens end
  local t = f(rng(seed), m, function(de, en) return lang == "de" and de or en end)
  t.type = kind
  return t
end
local function kindof(m, i)
  local t = list(text(m.type or m.types) or "lens")
  if t[1] == "all" then t = order end
  return t[((i or 1) - 1) % #t + 1]
end
-- alle Aufgaben eines Blatts; gleiche Texte werden vermieden
local function sheet(m, lang)
  local L, used = {}, {}
  local n, seed = max(1, floor(num(m.n, 6))), num(m.seed, 1)
  for i = 1, n do
    local t
    for q = 0, 30 do
      t = make(kindof(m, i), seed * 1000 + i + 100 * q, m, lang)
      if not used[t.text] then break end
    end
    used[t.text] = true; L[i] = t
  end
  return L
end
local function register(W, name, t)
  local e = { kind = "task", name = name, values = t.values, m = {}, names = {} }
  W.ent[name] = e
  return e
end
cmd.task = { opts = set("type,case,seed") }
function cmd.task.build(W, m, args) return register(W, trim(args[1]), make(kindof(m), num(m.seed, 1), m, W.lang)) end
cmd.sheet = { opts = set("types,case,seed,n") }
function cmd.sheet.build(W, m, args)
  local e
  for i, t in ipairs(sheet(m, W.lang)) do e = register(W, trim(args[1]) .. "-" .. i, t) end
  return e
end

------------------------------------------------------------------------
-- Ausgabe als TeX-Text
------------------------------------------------------------------------
local function answer(a, sol)
  local word = type(a[2]) == "string"
  local s = word and a[1] .. ": " or "$" .. a[1] .. "="
  local v = word and a[2] or U(a[2], a[3], a[4])
  if sol then return word and s .. "\\luxAnswer{" .. v .. "}" or s .. "\\luxAnswer{" .. v .. "}$" end
  if word then return s .. "\\luxGap{4cm}" end
  return s .. "\\luxGap{1.6cm}" .. units[a[3]] .. "$"
end
local function answers(t, sol)
  local r = {}
  for i, a in ipairs(t.answers) do r[i] = "\\mbox{" .. answer(a, sol) .. "}" end
  return table.concat(r, "\\qquad\\allowbreak ")
end
local function steps(t)
  local r = {}
  for _, s in ipairs(t.steps) do
    r[#r+1] = s[1] .. ":&" .. (s[2]:find("\\frac", 1, true) and "\\rule[-11pt]{0pt}{27pt}" or "") .. "$\\displaystyle " .. s[2] .. "$\\\\[4pt]"
  end
  return "{\\luxSolutionStyle\\begin{tabular}{@{}l@{\\quad}l@{}}" .. table.concat(r) .. "\\end{tabular}}"
end
local function picture(t, m)
  if not t.pic then return nil end
  if t.lib and not T.loaded[t.lib] then return nil end
  local sc = text(m.scale) or K.fmt(t.scale or m.paper and 1 or 0.7, 3)
  local s = "\\begin{luxscene}[scale=" .. sc .. "]"
  if t.box then
    local b = t.box
    local p, q = "(" .. K.fmt(b[1], 2) .. "," .. K.fmt(b[2], 2) .. ")", "(" .. K.fmt(b[3], 2) .. "," .. K.fmt(b[4], 2) .. ")"
    s = s .. "\\useasboundingbox " .. p .. " rectangle " .. q .. ";\\clip " .. p .. " rectangle " .. q .. ";"
    if m.paper then s = s .. "\\luxPaper[type=" .. (text(m.paper) == "true" and "mm" or text(m.paper) or "mm") .. "]{" .. p .. "}{" .. q .. "}" end
    if t.axis then s = s .. "\\luxAxis{" .. K.fmt(b[1] + 0.1, 2) .. "}{" .. K.fmt(b[3] - 0.1, 2) .. "}" end
  end
  return s .. t.pic .. "\\end{luxscene}"
end
-- Text und Bild einer Aufgabe; blanks: Antwortzeile mit Luecken
local function body(t, m, sol, bl)
  local s = t.text
  if on(m.blanks, bl) then s = s .. "\\par\\smallskip " .. answers(t, sol) end
  local where = text(m.picture) or m.picture and "below" or "none"
  local p = where ~= "none" and where ~= "false" and picture(t, m)
  if p and where == "right" then
    return "\\luxBeside{" .. s .. "}{" .. p .. "}"
  elseif p then s = s .. "\\par\\smallskip{\\centering " .. p .. "\\par}" end
  return s
end
local function P_(s) return K.parse(s).map end
-- Aufruf aus TeX ueber T.tasktext: \luxTask, \luxSolution, \luxSheet
function T.taskbody(what, def, opt, lang, sol)
  local d, m = P_(def), P_(opt)
  for _, k in ipairs{ "case", "types", "type" } do m[k] = d[k] end
  if what == "sheet" then
    local r = {}
    for i, t in ipairs(sheet(d, lang)) do
      r[i] = "\\item " .. body(t, m, sol, not (sol and on(m.steps, false)))
      if sol and on(m.steps, false) then r[i] = r[i] .. "\\par\\smallskip " .. steps(t) end
    end
    return table.concat(r)
  end
  local t
  local ix = tonumber(d.index)
  if ix then t = sheet(d, lang)[ix] else t = make(kindof(d), num(d.seed, 1), d, lang) end
  if not t then warn("Aufgabe Nr. " .. tostring(ix) .. " gibt es nicht"); return "" end
  return what == "solution" and steps(t) or body(t, m, sol, false)
end
end
