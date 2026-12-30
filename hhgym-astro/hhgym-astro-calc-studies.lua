-- hhgym-astro-calc-studies.lua -- fertige Untersuchungen fuer \astroStudy: Vorgaben, Rechnungen, Texte
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   S.order      Namen in der Reihenfolge der Dokumentation
--   S[name] = { title, options, compute, values, text, questions }
--     title, options, text, questions: {deutsch, englisch} oder ein Wert fuer beide
--     options    Vorgaben als Schluesselliste von \astroStudy
--     compute(R, tools)              eigene Rechnungen; Ergebnisse in R.results fuer \astroStudyValue
--     values(R, add, lang, show)     add(de, en, Zahl oder Formel, Stellen): Zeile der Kennzahlen
--     text       Text oder Funktion (R, f): f(x, Stellen) setzt eine Zahl;  questions: { {Frage, Loesung}, .. }
--   R.B  Gruppen mit name, I (Zeilen), n, X, Y, fit;  R.fit  erste Anpassung;  R.T  Tabelle;  R.m  Optionen
local S = { order = {} }
local K = require("hhgym-base")
local function study(name, s) S[name] = s S.order[#S.order + 1] = name end
local function lg(x) return math.log(x, 10) end
local function median(V) table.sort(V) local n = #V return n % 2 == 1 and V[(n + 1) // 2] or (V[n // 2] + V[n // 2 + 1]) / 2 end
local function column(R, g, name, W)
  local f, V = W.column(R.T, name), {}
  for _, i in ipairs(g.I) do local v = f(i) if type(v) == "number" then V[#V + 1] = v end end
  return V
end
local de = function(R) return R.lang == "de" end

study("star sample", {
  title = { "Sind die hellsten Sterne typische Sterne?", "Are the brightest stars typical stars?" },
  options = { "data=stars, groups={hellste={sort=magnitude, first=100}, nächste={sort=distance, first=100}}, x=color, y=absolute magnitude, reverse=y",
    "data=stars, groups={brightest={sort=magnitude, first=100}, nearest={sort=distance, first=100}}, x=color, y=absolute magnitude, reverse=y" },
  compute = function(R, t)
    R.results = {}
    for k, g in ipairs(R.B) do
      local M, d, c = column(R, g, "absolute magnitude", t.W), column(R, g, "distance", t.W), 0
      for _, x in ipairs(M) do if x < 4.83 then c = c + 1 end end
      g.share, g.median, g.distance = 100 * c / #M, median(M), median(d)
      R.results["share " .. k], R.results["median " .. k], R.results["distance " .. k] = g.share, g.median, g.distance
    end
  end,
  values = function(R, add, lang, show)
    for _, g in ipairs(R.B) do
      add(g.name .. ": Median von $M$", g.name .. ": median of $M$", g.median, 1)
      add(g.name .. ": heller als die Sonne", g.name .. ": brighter than the Sun", show(g.share, lang, 0) .. "\\,\\%")
      add(g.name .. ": Median der Entfernung", g.name .. ": median distance", show(g.distance, lang) .. "\\text{ pc}")
    end
  end,
  text = { function(R, f)
      local a, b = R.B[1], R.B[2]
      if not b then return "Verglichen wird nur eine Auswahl von Sternen." end
      return "In der Gruppe \\emph{" .. a.name .. "} leuchten " .. f(a.share, 0) .. "\\,\\% der Sterne heller als die Sonne, in der Gruppe \\emph{" .. b.name .. "} nur " .. f(b.share, 0)
        .. "\\,\\%. Wer nur die auffälligen Sterne am Himmel betrachtet, sieht vor allem leuchtkräftige Sterne in großer Entfernung und übersieht die vielen schwachen in der Nähe. Die Stichprobe ist verzerrt (Auswahleffekt)."
    end, function(R, f)
      local a, b = R.B[1], R.B[2]
      if not b then return "Only one selection of stars is shown." end
      return "In the group \\emph{" .. a.name .. "}, " .. f(a.share, 0) .. "\\,\\% of the stars are more luminous than the Sun, in the group \\emph{" .. b.name .. "} only " .. f(b.share, 0)
        .. "\\,\\%. Whoever looks only at the striking stars in the sky mainly sees luminous, distant stars and misses the many faint ones nearby. The sample is biased (selection effect)."
    end },
  questions = { {
      { "Beschreibe, wo die beiden Gruppen im Diagramm liegen.", "Die hellsten Sterne liegen oben, die meisten nahen Sterne unten rechts: rote Zwerge." },
      { "Warum eignen sich die hellsten Sterne nicht, um auf alle Sterne zu schließen?", "Leuchtkräftige Sterne sind noch aus großer Entfernung zu sehen, schwache nur aus der Nähe. Leuchtkräftige sind deshalb stark überrepräsentiert." },
    }, {
      { "Describe where the two groups lie in the diagram.", "The brightest stars lie at the top, most of the nearby ones at the bottom right: red dwarfs." },
      { "Why are the brightest stars not suited for conclusions about all stars?", "Luminous stars can be seen from far away, faint ones only from nearby. Luminous stars are therefore strongly over-represented." },
    } },
})

study("star clusters", {
  title = { "Wie alt ist ein Sternhaufen?", "How old is a star cluster?" },
  options = "data=clusters, groups={Pleiades={cluster=Pleiades}, M 67={cluster=M 67}}, x=color, y=absolute magnitude, reverse=y, height=9cm, turnoff={Pleiades=-1.8, Praesepe=0.7, Hyades=0.8, M 67=3.6}",
  compute = function(R, t)
    R.results = {}
    local O = K.parse(K.stripbraces(R.m.turnoff or "")).map
    for k, g in ipairs(R.B) do
      g.distance = 1000 / median(column(R, g, "parallax", t.W))
      local M = tonumber(O[g.name] or "")
      if M then
        g.turnoff, g.mass = M, 10 ^ (0.4 * (4.67 - M) / 3.5)
        g.age = 1e4 * g.mass ^ -2.5
        R.results["age " .. k], R.results["mass " .. k] = g.age, g.mass
      end
      R.results["distance " .. k] = g.distance
    end
  end,
  values = function(R, add, lang, show)
    for _, g in ipairs(R.B) do
      add(g.name .. ": Entfernung $1/p$", g.name .. ": distance $1/p$", show(g.distance, lang) .. "\\text{ pc}")
      if g.age then
        add(g.name .. ": Abknickpunkt $M_G$", g.name .. ": turn-off point $M_G$", g.turnoff, 1)
        add(g.name .. ": Masse dort", g.name .. ": mass there", show(g.mass, lang) .. "\\,M_\\odot")
        add(g.name .. ": Alter etwa", g.name .. ": age about", (g.age >= 1000 and show(g.age / 1000, lang, 1) .. (lang == "de" and "\\text{ Mrd. Jahre}" or "\\text{ billion years}") or show(g.age, lang, 0) .. (lang == "de" and "\\text{ Mio. Jahre}" or "\\text{ million years}")))
      end
    end
  end,
  text = { "Alle Sterne eines Haufens sind gleich alt. Massereiche Sterne verbrauchen ihren Wasserstoff schneller und verlassen die Hauptreihe zuerst. Je tiefer die Hauptreihe nach rechts abknickt, desto älter ist der Haufen. "
      .. "Aus der Helligkeit am Abknickpunkt folgt mit $L\\sim m^{3{,}5}$ die Masse und mit $t\\approx 10\\text{ Mrd. Jahre}\\cdot(m/M_\\odot)^{-2{,}5}$ das Alter. Das ist eine Schätzung; der Abknickpunkt ist aus dem Diagramm abgelesen (\\texttt{turnoff}).",
    "All stars of a cluster have the same age. Massive stars use up their hydrogen faster and leave the main sequence first. The lower the main sequence bends off to the right, the older the cluster. "
      .. "The magnitude at the turn-off point gives the mass with $L\\sim m^{3.5}$ and the age with $t\\approx 10\\text{ billion years}\\cdot(m/M_\\odot)^{-2.5}$. This is an estimate; the turn-off point is read off the diagram (\\texttt{turnoff})." },
  questions = { {
      { "Lies für beide Haufen die absolute Helligkeit am Abknickpunkt ab.", "Etwa $-1{,}8$ bei den Plejaden und etwa $3{,}6$ bei M 67." },
      { "Welcher Haufen ist älter? Begründe mit der Lebensdauer der Sterne.", "M 67: Dort fehlen schon die Sterne, die etwas massereicher als die Sonne sind." },
    }, {
      { "Read off the absolute magnitude at the turn-off point for both clusters.", "About $-1.8$ for the Pleiades and about $3.6$ for M 67." },
      { "Which cluster is older? Give reasons using the lifetime of stars.", "M 67: stars only slightly more massive than the Sun are already missing there." },
    } },
})

study("kepler law", {
  title = { "Gilt das dritte Keplersche Gesetz auch bei anderen Sternen?", "Does Kepler's third law hold for other stars?" },
  options = "data=exoplanets, where={0.9<=star mass<=1.1}, x=axis, y=period, log=xy, fit=power, reference=365.25*x^1.5",
  compute = function(R) R.results = { deviation = R.fit and R.fit.c[2] - 1.5 } end,
  values = function(R, add, lang, show)
    add("Anzahl der Planeten", "number of planets", R.B[1].n)
    if R.fit then
      add("Anstieg der Ausgleichsgerade", "slope of the fitted line", R.fit.c[2], 3)
      add("Anstieg nach Kepler", "slope according to Kepler", 1.5, 3)
      add("Umlaufzeit bei $a=1$ AE", "period at $a=1$ au", show(R.fit.c[1], lang) .. (lang == "de" and "\\text{ Tage}" or "\\text{ days}"))
    end
  end,
  text = { function(R, f)
      return "Nach Kepler ist $T^2\\sim a^3$, also $\\lg T=\\frac32\\lg a+c$: Auf doppelt logarithmischen Achsen liegen die Planeten auf einer Geraden mit dem Anstieg $1{,}5$. " .. (R.fit and "Die Ausgleichsgerade hat den Anstieg " .. f(R.fit.c[2], 3) .. ". " or "")
        .. "Vorsicht: Bei vielen dieser Planeten ist die große Halbachse nicht gemessen, sondern mit dem Keplerschen Gesetz aus Umlaufzeit und Sternmasse berechnet. Für sie ist das Diagramm keine unabhängige Prüfung."
    end, function(R, f)
      return "According to Kepler $T^2\\sim a^3$, that is $\\lg T=\\frac32\\lg a+c$: on doubly logarithmic axes the planets lie on a line with slope $1.5$. " .. (R.fit and "The fitted line has the slope " .. f(R.fit.c[2], 3) .. ". " or "")
        .. "Caution: for many of these planets the semi-major axis is not measured but calculated from period and stellar mass with Kepler's law. For them the diagram is no independent test."
    end },
  questions = { {
      { "Warum werden nur Sterne mit etwa einer Sonnenmasse betrachtet?", "Im Gesetz steht die Sternmasse: $T^2=\\frac{4\\pi^2}{GM}a^3$. Nur bei gleicher Masse liegen alle Planeten auf derselben Geraden." },
      { "Leite aus $T^2\\sim a^3$ den Anstieg im doppelt logarithmischen Diagramm her.", "$2\\lg T=3\\lg a+c'$, also $\\lg T=\\frac32\\lg a+c$." },
    }, {
      { "Why are only stars of about one solar mass considered?", "The law contains the stellar mass: $T^2=\\frac{4\\pi^2}{GM}a^3$. Only for equal masses do all planets lie on the same line." },
      { "Derive the slope in the doubly logarithmic diagram from $T^2\\sim a^3$.", "$2\\lg T=3\\lg a+c'$, hence $\\lg T=\\frac32\\lg a+c$." },
    } },
})

study("hubble law", {
  title = { "Wie schnell dehnt sich das Universum aus?", "How fast does the universe expand?" },
  options = "data=hubble, x=distance, y=velocity, fit=linear",
  compute = function(R) R.results = { age = R.fit and 977.8 / R.fit.c[2] } end,
  values = function(R, add, lang, show)
    add("Anzahl der Galaxien", "number of galaxies", R.B[1].n)
    if R.fit then
      add("Anstieg $H_0$", "slope $H_0$", show(R.fit.c[2], lang) .. "\\,\\frac{\\text{km/s}}{\\text{Mpc}}")
      add("$1/H_0$", "$1/H_0$", show(R.results.age, lang) .. (lang == "de" and "\\text{ Mrd. Jahre}" or "\\text{ billion years}"))
    end
  end,
  text = { function(R, f) return "Je weiter eine Galaxie entfernt ist, desto schneller entfernt sie sich. " .. (R.fit and "Aus Hubbles Werten von 1929 folgt $H_0\\approx$ " .. f(R.fit.c[2]) .. " km/s je Mpc. " or "")
      .. "Heute misst man etwa 70. Hubble hatte die Entfernungen rund siebenmal zu klein geschätzt, deshalb ist $1/H_0$ hier kleiner als das Alter der Erde. Der Zusammenhang war trotzdem richtig erkannt." end,
    function(R, f) return "The more distant a galaxy, the faster it recedes. " .. (R.fit and "Hubble's values of 1929 give $H_0\\approx$ " .. f(R.fit.c[2]) .. " km/s per Mpc. " or "")
      .. "Today's measurements give about 70. Hubble had underestimated the distances by a factor of about seven, which is why $1/H_0$ is smaller here than the age of the Earth. The relation itself was recognised correctly." end },
  questions = { {
      { "Einige Galaxien haben negative Geschwindigkeiten. Was bedeutet das?", "Sie kommen auf uns zu. In der Nähe ist die Eigenbewegung größer als die Ausdehnung." },
      { "Warum schätzt $1/H_0$ das Alter des Universums?", "Bei gleichbleibender Geschwindigkeit $v=H_0d$ war vor der Zeit $d/v=1/H_0$ alles an einem Ort." },
    }, {
      { "Some galaxies have negative velocities. What does this mean?", "They approach us. Nearby, the peculiar motion is larger than the expansion." },
      { "Why does $1/H_0$ estimate the age of the universe?", "With constant velocity $v=H_0d$, everything was at one place a time $d/v=1/H_0$ ago." },
    } },
})

study("star counts", {
  title = { "Sind die Sterne gleichmäßig im Raum verteilt?", "Are the stars distributed uniformly in space?" },
  options = "data=stars, column=magnitude, where={magnitude<=6.5}, cumulative, range={2..6.5}, log=y, fit=exponential",
  compute = function(R) local b = R.fit and lg(R.fit.c[2]) or nil R.results = { factor = b and 10 ^ b } end,
  values = function(R, add)
    add("Anzahl der Sterne", "number of stars", R.B[1].n)
    if R.results.factor then
      add("Faktor je Größenklasse", "factor per magnitude", R.results.factor, 2)
      add("Faktor bei gleichmäßiger Verteilung", "factor for a uniform distribution", 10 ^ 0.6, 2)
    end
  end,
  text = { function(R, f) return "Ein Stern gleicher Leuchtkraft erscheint eine Größenklasse schwächer, wenn er $10^{0{,}2}$-mal so weit entfernt ist. Bei gleichmäßiger Verteilung wächst die Anzahl mit dem Volumen, also um den Faktor $10^{0{,}6}\\approx 3{,}98$. "
      .. (R.results.factor and "Gezählt wird nur ein Faktor von etwa " .. f(R.results.factor, 2) .. ". " or "") .. "Die Sterndichte nimmt also mit der Entfernung ab: Die Milchstraße ist eine flache Scheibe, und Staub schwächt das Licht." end,
    function(R, f) return "A star of the same luminosity appears one magnitude fainter if it is $10^{0.2}$ times as far away. For a uniform distribution the number grows with the volume, that is by a factor of $10^{0.6}\\approx 3.98$. "
      .. (R.results.factor and "The counts give a factor of only about " .. f(R.results.factor, 2) .. ". " or "") .. "So the density of stars decreases with distance: the Milky Way is a flat disc, and dust dims the light." end },
  questions = { {
      { "Zeige, dass eine Größenklasse dem Faktor $10^{0{,}2}$ in der Entfernung entspricht.", "Aus $m-M=5\\lg d-5$ folgt bei gleichem $M$: $\\Delta m=5\\lg(d_2/d_1)=1$, also $d_2/d_1=10^{0{,}2}$." },
      { "Warum bildet eine Gerade auf der logarithmischen Achse ein Wachstum mit festem Faktor ab?", "Aus $N=N_0\\cdot q^m$ folgt $\\lg N=\\lg N_0+m\\lg q$." },
    }, {
      { "Show that one magnitude corresponds to a factor of $10^{0.2}$ in distance.", "From $m-M=5\\lg d-5$ with equal $M$: $\\Delta m=5\\lg(d_2/d_1)=1$, hence $d_2/d_1=10^{0.2}$." },
      { "Why does a line on the logarithmic axis show growth by a fixed factor?", "From $N=N_0\\cdot q^m$ it follows that $\\lg N=\\lg N_0+m\\lg q$." },
    } },
})

study("planet discovery", {
  title = { "Findet jede Methode die gleichen Planeten?", "Does every method find the same planets?" },
  options = { "data=exoplanets, groups={Transit={method=transit}, Radialgeschwindigkeit={method=radial velocity}, Mikrolinsen={method=microlensing}, direkte Aufnahme={method=imaging}}, column=period, kind=boxplot, log=x",
    "data=exoplanets, groups={transit={method=transit}, radial velocity={method=radial velocity}, microlensing={method=microlensing}, imaging={method=imaging}}, column=period, kind=boxplot, log=x" },
  text = { "Transits findet man vor allem bei Planeten, die ihren Stern eng umkreisen: Sie ziehen oft und mit größerer Wahrscheinlichkeit vor dem Stern vorbei. Direkte Aufnahmen gelingen nur weit entfernt vom Stern, wo die Umläufe sehr lange dauern. "
      .. "Der Katalog zeigt also, was die Methoden finden können, und nicht, wie häufig welche Planeten sind.",
    "Transits are mainly found for planets close to their star: they pass in front of it often and with a higher probability. Direct images succeed only far from the star, where the orbits take very long. "
      .. "So the catalogue shows what the methods are able to find, not how frequent which planets are." },
  questions = { {
      { "Bei welcher Methode ist der Median der Umlaufzeit am kleinsten?", "Bei der Transitmethode." },
      { "Die Erde würde von einem fernen Beobachter gesucht. Welche Schwierigkeit hat die Transitmethode?", "Der Transit käme nur einmal im Jahr vor, und nur bei passender Blickrichtung (Wahrscheinlichkeit etwa $0{,}5\\,\\%$)." },
    }, {
      { "For which method is the median of the period smallest?", "For the transit method." },
      { "A distant observer searches for the Earth. What is difficult for the transit method?", "The transit would occur only once a year, and only for a suitable line of sight (probability about $0.5\\,\\%$)." },
    } },
})

study("asteroid sizes", {
  title = { "Wie viele kleine Asteroiden kommen auf einen großen?", "How many small asteroids are there for each large one?" },
  options = "data=asteroids, column=absolute magnitude, cumulative, log=y, fit=exponential, range={16..20}",
  compute = function(R) local b = R.fit and lg(R.fit.c[2]) or nil R.results = { alpha = b, exponent = b and 5 * b, factor = b and 2 ^ (5 * b) } end,
  values = function(R, add)
    add("Anzahl in der Stichprobe", "number in the sample", R.B[1].n)
    if R.results.alpha then
      add("Anstieg $\\alpha$ zwischen $H=16$ und $H=20$", "slope $\\alpha$ between $H=16$ and $H=20$", R.results.alpha, 2)
      add("Exponent $5\\alpha$ in $N\\sim D^{-5\\alpha}$", "exponent $5\\alpha$ in $N\\sim D^{-5\\alpha}$", R.results.exponent, 1)
      add("Faktor bei halbem Durchmesser", "factor for half the diameter", R.results.factor, 1)
    end
  end,
  text = { function(R, f) return "Eine größere absolute Helligkeit $H$ bedeutet einen kleineren Asteroiden: Fünf Größenklassen entsprechen einem Zehntel des Durchmessers. " .. (R.results.factor and "Die Anzahl der Asteroiden ab einem Durchmesser $D$ wächst etwa auf das " .. f(R.results.factor, 1) .. "-Fache, wenn man $D$ halbiert. " or "")
      .. "Ab etwa $H=22$ bleibt die Kurve unter der Geraden zurück. Das liegt vor allem daran, dass die meisten kleinen Asteroiden noch nicht entdeckt sind." end,
    function(R, f) return "A larger absolute magnitude $H$ means a smaller asteroid: five magnitudes correspond to a tenth of the diameter. " .. (R.results.factor and "The number of asteroids from a diameter $D$ upwards grows by a factor of about " .. f(R.results.factor, 1) .. " when $D$ is halved. " or "")
      .. "From about $H=22$ the curve falls below the line, mainly because most small asteroids have not been discovered yet." end },
  questions = { {
      { "Bis zu welcher Helligkeit folgen die Daten der Geraden?", "Etwa bis $H=21$." },
      { "Wie viele Asteroiden bis $H=25$ erwartet man in der Stichprobe, wenn die Gerade weiter gilt? Vergleiche.", "Deutlich mehr als gezählt. Der Unterschied schätzt die noch unentdeckten Asteroiden." },
    }, {
      { "Up to which magnitude do the data follow the line?", "Up to about $H=21$." },
      { "How many asteroids up to $H=25$ are expected in the sample if the line continues to hold? Compare.", "Considerably more than counted. The difference estimates the undiscovered asteroids." },
    } },
})

study("galaxy types", {
  title = { "Welche Galaxientypen stehen im Katalog?", "Which types of galaxies does the catalogue contain?" },
  options = "data=galaxies, where={type!=}, column=type, kind=bars",
  text = { "Spiralgalaxien machen den größten Teil aus. Irreguläre Galaxien sind im Katalog selten, im Weltall aber häufig: Sie sind meist klein und leuchtschwach und fehlen deshalb in einem Katalog heller Objekte.",
    "Spiral galaxies are the largest group. Irregular galaxies are rare in the catalogue but frequent in space: most of them are small and faint and are therefore missing from a catalogue of bright objects." },
  questions = { { { "Bestimme den Anteil der Spiralgalaxien mit und ohne Balken.", "Anzahl der beiden Spiraltypen durch die Gesamtzahl; etwas mehr als die Hälfte." } },
    { { "Determine the share of spiral galaxies with and without a bar.", "Number of both spiral types divided by the total number; slightly more than half." } } },
})

study("sunspot cycles", {
  title = { "Sind kurze Sonnenfleckenzyklen stärker?", "Are short sunspot cycles stronger?" },
  options = "data=cycles, x=length, y=maximum, fit=linear, labels=number",
  compute = function(R, t)
    local s = t.S.new(R.B[1].X)
    R.results = { length = s.mean, sd = s:sd(1), r = t.S.pair(R.B[1].X, R.B[1].Y).r }
  end,
  values = function(R, add, lang, show)
    add("Anzahl der Zyklen", "number of cycles", R.B[1].n)
    add("mittlere Länge", "mean length", show(R.results.length, lang, 1) .. (lang == "de" and "\\text{ Jahre}" or "\\text{ years}"))
    add("Standardabweichung", "standard deviation", show(R.results.sd, lang, 1) .. (lang == "de" and "\\text{ Jahre}" or "\\text{ years}"))
    add("Korrelation $r$", "correlation $r$", R.results.r, 2)
  end,
  text = { function(R, f) return "Der Fleckenzyklus dauert im Mittel " .. f(R.results.length, 1) .. " Jahre, einzelne Zyklen weichen aber um Jahre davon ab. Mit $r=$ " .. f(R.results.r, 2)
      .. " ist der Zusammenhang zwischen Länge und Stärke schwach: Kurze Zyklen sind im Durchschnitt etwas stärker, aus der Länge allein lässt sich die Stärke nicht vorhersagen." end,
    function(R, f) return "The sunspot cycle lasts " .. f(R.results.length, 1) .. " years on average, but single cycles deviate by years. With $r=$ " .. f(R.results.r, 2)
      .. " the relation between length and strength is weak: short cycles are somewhat stronger on average, but the length alone does not predict the strength." end },
  questions = { { { "Wie viel Prozent der Streuung der Maxima erklärt die Ausgleichsgerade?", "Das Bestimmtheitsmaß $r^2$, also nur einen kleinen Teil." } },
    { { "What percentage of the variation of the maxima does the fitted line explain?", "The coefficient of determination $r^2$, that is only a small part." } } },
})

study("magnetic storms", {
  title = { "Gibt es im Fleckenmaximum mehr magnetische Stürme?", "Are there more magnetic storms at sunspot maximum?" },
  options = "data=storms, x=year, y=storm days, kind=line, width=13cm",
  compute = function(R, t)
    -- Fleckenzahlen von SILSO; fehlt die Datei (CTAN-Paket), Modellkurve aus hhgym-astro-calc-solar
    local ok, Q = pcall(t.D.open, "sunspots")
    local C, N = require("hhgym-astro-calc-solar"), {}
    if ok then for i = 1, Q.n do N[Q.cols.year[i]] = Q.cols.number[i] end end
    R.model = not ok
    R.results = {}
    for lag = 0, 3 do
      local X, Y = {}, {}
      for i, x in ipairs(R.B[1].X) do X[i], Y[i] = N[x - lag] or C.sunspots(x + 0.5 - lag), R.B[1].Y[i] end
      R.results["r" .. lag] = t.S.pair(X, Y).r
      if not R.best or R.results["r" .. lag] > R.results["r" .. R.best] then R.best = lag end
    end
    R.results.lag = R.best
  end,
  values = function(R, add)
    add("Anzahl der Jahre", "number of years", R.B[1].n)
    for lag = 0, 3 do add("Korrelation, Stürme " .. lag .. " Jahre später", "correlation, storms " .. lag .. " years later", R.results["r" .. lag], 2) end
  end,
  text = { function(R, f) return "Verglichen wird die Zahl der Sturmtage mit " .. (R.model and "einer Modellkurve der Sonnenflecken" or "der Fleckenrelativzahl von WDC-SILSO") .. ". Am besten passen beide zusammen, wenn die Stürme " .. f(R.best, 0) .. " Jahre nach den Flecken betrachtet werden ($r=$ " .. f(R.results["r" .. R.best], 2)
      .. "). Viele Stürme entstehen also erst, wenn die Zahl der Flecken schon wieder abnimmt. Dann treffen schnelle Ströme des Sonnenwinds aus koronalen Löchern häufiger die Erde." end,
    function(R, f) return "The number of storm days is compared with " .. (R.model and "a model curve of the sunspots" or "the sunspot number of WDC-SILSO") .. ". They match best when the storms are taken " .. f(R.best, 0) .. " years after the sunspots ($r=$ " .. f(R.results["r" .. R.best], 2)
      .. "). So many storms occur only when the number of sunspots is already declining. Fast streams of the solar wind from coronal holes then hit the Earth more often." end },
  questions = { { { "Lies die Jahre mit den meisten Sturmtagen ab und vergleiche mit den Maxima des Fleckenzyklus.", "Die Spitzen liegen meist einige Jahre nach dem Fleckenmaximum." } },
    { { "Read off the years with the most storm days and compare them with the maxima of the sunspot cycle.", "The peaks mostly lie a few years after sunspot maximum." } } },
})

study("sunspot period", {
  title = { "Wie lang ist der Sonnenfleckenzyklus?", "How long is the sunspot cycle?" },
  options = "data=sunspots, x=year, y=number, kind=line, width=14cm",
  compute = function(R, t)
    -- Autokorrelation der Jahreswerte: Verschiebung mit der groessten Korrelation zwischen 5 und 16 Jahren
    local N = {}
    for i, x in ipairs(R.B[1].X) do N[x] = R.B[1].Y[i] end
    local best, value = nil, -2
    for lag = 5, 16 do
      local X, Y = {}, {}
      for x, y in pairs(N) do if N[x + lag] then X[#X + 1], Y[#Y + 1] = y, N[x + lag] end end
      if #X > 20 then local r = t.S.pair(X, Y).r if r > value then best, value = lag, r end end
    end
    R.results = { period = best, r = best and value }
  end,
  values = function(R, add, lang, show)
    add("Anzahl der Jahre", "number of years", R.B[1].n)
    if R.results.period then
      add("Verschiebung mit der größten Korrelation", "shift with the largest correlation", R.results.period .. (lang == "de" and "\\text{ Jahre}" or "\\text{ years}"))
      add("Korrelation dabei", "correlation there", R.results.r, 2)
    end
  end,
  text = { function(R, f) if not R.results.period then return "Der gewählte Zeitraum ist zu kurz, um eine Periode zu bestimmen." end
      return "Die Kurve wird mit sich selbst verglichen: Verschiebt man sie um " .. f(R.results.period, 0) .. " Jahre, passen Maxima auf Maxima, und die Korrelation ist mit " .. f(R.results.r, 2) .. " am größten. Der Zyklus ist aber keine Uhr. Länge und Höhe schwanken, und zwischen 1645 und 1715 gab es kaum Flecken (Maunder-Minimum)." end,
    function(R, f) if not R.results.period then return "The chosen range is too short to determine a period." end
      return "The curve is compared with itself: shifted by " .. f(R.results.period, 0) .. " years, maxima fall on maxima and the correlation is largest with " .. f(R.results.r, 2) .. ". But the cycle is no clock. Length and height vary, and between 1645 and 1715 there were hardly any spots (Maunder minimum)." end },
  questions = { { { "Zähle die Maxima zwischen 1750 und 1950 und bestimme die mittlere Länge eines Zyklus.", "Der Abstand vom ersten zum letzten Maximum, geteilt durch die Anzahl der Zyklen dazwischen; etwa 11 Jahre." } },
    { { "Count the maxima between 1750 and 1950 and determine the mean length of a cycle.", "The interval from the first to the last maximum divided by the number of cycles in between; about 11 years." } } },
})

study("kirkwood gaps", {
  title = { "Warum hat der Asteroidengürtel Lücken?", "Why does the asteroid belt have gaps?" },
  options = "data=asteroidbelt, column=axis, range={2.1..3.25}, classes=115, width=14cm, mark={2.501=$3:1$, 2.825=$5:2$, 2.957=$7:3$}",
  compute = function(R)
    R.results = {}
    local X = R.B[1].X
    for _, p in ipairs { { 3, 1 }, { 5, 2 }, { 7, 3 } } do
      local a, near, ring = 5.2029 * (p[2] / p[1]) ^ (2 / 3), 0, 0
      for _, x in ipairs(X) do local d = math.abs(x - a) if d < 0.01 then near = near + 1 elseif d < 0.06 then ring = ring + 1 end end
      R.results["axis " .. p[1] .. ":" .. p[2]] = a
      R.results["share " .. p[1] .. ":" .. p[2]] = ring > 0 and 100 * near / (ring / 5) or nil
    end
  end,
  values = function(R, add, lang, show)
    add("Anzahl der Asteroiden", "number of asteroids", R.B[1].n)
    for _, p in ipairs { "3:1", "5:2", "7:3" } do
      add("Resonanz $" .. p .. "$ bei", "resonance $" .. p .. "$ at", show(R.results["axis " .. p], lang, 2) .. (lang == "de" and "\\text{ AE}" or "\\text{ au}"))
      if R.results["share " .. p] then add("Dichte dort im Vergleich zur Umgebung", "density there compared with the surroundings", show(R.results["share " .. p], lang, 0) .. "\\,\\%") end
    end
  end,
  text = { "Umläuft ein Asteroid die Sonne genau dreimal, während Jupiter einmal umläuft, wiederholen sich Jupiters Störungen immer an derselben Stelle der Bahn. Sie schaukeln sich auf, bis der Asteroid die Bahn verlässt. "
      .. "Aus dem dritten Keplerschen Gesetz folgt der Ort der Lücke: $a=5{,}20\\text{ AE}\\cdot(1/3)^{2/3}\\approx 2{,}50\\text{ AE}$. Die Lücken heißen Kirkwood-Lücken.",
    "If an asteroid orbits the Sun exactly three times while Jupiter orbits once, Jupiter's perturbations are always repeated at the same place of the orbit. They build up until the asteroid leaves its orbit. "
      .. "Kepler's third law gives the place of the gap: $a=5.20\\text{ au}\\cdot(1/3)^{2/3}\\approx 2.50\\text{ au}$. The gaps are called Kirkwood gaps." },
  questions = { { { "Berechne die große Halbachse für die Resonanz $5:2$.", "$a=5{,}20\\text{ AE}\\cdot(2/5)^{2/3}\\approx 2{,}82\\text{ AE}$." },
      { "Sieht man die Lücken auch, wenn man die Asteroiden zu einem Zeitpunkt von oben betrachtet?", "Nein. Die Bahnen sind elliptisch, der Abstand von der Sonne schwankt um die große Halbachse." } },
    { { "Calculate the semi-major axis for the resonance $5:2$.", "$a=5.20\\text{ au}\\cdot(2/5)^{2/3}\\approx 2.82\\text{ au}$." },
      { "Would the gaps also be visible if one looked at the asteroids from above at one moment?", "No. The orbits are elliptical, the distance from the Sun varies around the semi-major axis." } } },
})

study("quasar epochs", {
  title = { "Wann gab es die meisten Quasare?", "When were quasars most frequent?" },
  options = "data=quasars, column=redshift, range={0..5}, classes=25",
  compute = function(R, t)
    local C = require("hhgym-astro-calc-cosmology").model("")
    local V = {}
    for i, x in ipairs(R.B[1].X) do V[i] = x end
    R.results = { redshift = median(V) }
    R.results.time = C:lookback(R.results.redshift)
  end,
  values = function(R, add, lang, show)
    add("Anzahl der Quasare", "number of quasars", R.B[1].n)
    add("Median der Rotverschiebung", "median redshift", R.results.redshift, 2)
    add("Lichtlaufzeit dazu", "light travel time", show(R.results.time, lang, 1) .. (lang == "de" and "\\text{ Mrd. Jahre}" or "\\text{ billion years}"))
  end,
  text = { function(R, f) return "Die Hälfte der Quasare hat eine Rotverschiebung über " .. f(R.results.redshift, 2) .. ". Ihr Licht war rund " .. f(R.results.time, 1) .. " Milliarden Jahre unterwegs. In unserer Nähe, also heute, gibt es kaum helle Quasare: Die großen Schwarzen Löcher bekommen weniger Materie. "
      .. "Das Histogramm zeigt aber auch, wonach die Durchmusterung gesucht hat. Schwache, ferne Quasare fehlen, und einzelne sehr große Werte können Fehlmessungen sein." end,
    function(R, f) return "Half of the quasars have a redshift above " .. f(R.results.redshift, 2) .. ". Their light has travelled for about " .. f(R.results.time, 1) .. " billion years. Near us, that is today, there are hardly any bright quasars: the large black holes receive less matter. "
      .. "But the histogram also shows what the survey was looking for. Faint, distant quasars are missing, and single very large values may be measuring errors." end },
  questions = { { { "Warum bedeutet eine große Rotverschiebung einen Blick in die Vergangenheit?", "Das Licht war lange unterwegs; wir sehen den Quasar so, wie er bei der Aussendung war." } },
    { { "Why does a large redshift mean a look into the past?", "The light has travelled for a long time; we see the quasar as it was when the light was emitted." } } },
})

study("spectral classes", {
  title = { "Wie unterscheiden sich die Spektralklassen?", "How do the spectral classes differ?" },
  options = "data=spectra, kind=spectrum, x=wavelength, y={O,A,F,G,K,M5}, range={385..800}, width=13cm, height=11cm, mark={486.3=H$\\beta$, 656.5=H$\\alpha$, 589.3=Na, 393.5=Ca}, axis={enlarge x limits={upper, value=0.06}}",
  values = function(R, add, lang, show)
    for _, s in ipairs(R.B[1].S) do
      local top = s.P[1]
      for _, p in ipairs(s.P) do if p[2] > top[2] then top = p end end
      local t = R.lang == "de" and "Klasse " or "Class "
      add(t .. s.name .. ": hellste Stelle", t .. s.name .. ": brightest place", show(top[1], lang, 0) .. "\\text{ nm}")
    end
  end,
  text = { "Von O bis M werden die Sterne kühler. Heiße Sterne strahlen im Blauen am stärksten, kühle im Roten. Die Wasserstofflinien H$\\alpha$ und H$\\beta$ sind in den Klassen A und F am kräftigsten: Bei kühleren Sternen sind zu wenige Atome angeregt, bei heißeren zu viele ionisiert. "
      .. "In Klasse G und K treten Linien von Metallen wie Calcium und Natrium hervor, in Klasse M breite Banden von Molekülen (Titanoxid).",
    "From O to M the stars become cooler. Hot stars are brightest in the blue, cool ones in the red. The hydrogen lines H$\\alpha$ and H$\\beta$ are strongest in classes A and F: in cooler stars too few atoms are excited, in hotter ones too many are ionised. "
      .. "In classes G and K lines of metals such as calcium and sodium stand out, in class M broad bands of molecules (titanium oxide)." },
  questions = { { { "In welchen Klassen sind die Wasserstofflinien am stärksten?", "In den Klassen A und F." }, { "Woran erkennt man einen Stern der Klasse M?", "An den breiten Banden im Roten und dem schwachen blauen Licht." } },
    { { "In which classes are the hydrogen lines strongest?", "In classes A and F." }, { "How can a class M star be recognised?", "By the broad bands in the red and the weak blue light." } } },
})

study("fraunhofer lines", {
  title = { "Welche Stoffe verrät das Sonnenlicht?", "Which substances does sunlight reveal?" },
  options = "data=sunlight, kind=spectrum, x=wavelength, y=irradiance, range={390..700}, width=14cm, band, mark={393.5=K, 397=H, 430.9=G, 486.3=F, 517.6=b, 589.3=D, 656.5=C}",
  values = function(R, add, lang, show)
    local P = R.B[1].S[1].P
    for _, l in ipairs { { "K", "Ca$^+$", 393.48 }, { "F", "H$\\beta$", 486.27 }, { "D$_2$", "Na", 589.16 }, { "C", "H$\\alpha$", 656.46 } } do
      local low
      for _, p in ipairs(P) do if math.abs(p[1] - l[3]) < 0.3 and (not low or p[2] < low[2]) then low = p end end
      if low then add("Linie " .. l[1] .. " (" .. l[2] .. ")", "line " .. l[1] .. " (" .. l[2] .. ")", show(low[1], lang, 2) .. "\\text{ nm}") end
    end
  end,
  text = { "Das Farbband über dem Diagramm ist aus den Messwerten berechnet. Die dunklen Linien entstehen in der kühleren Sonnenatmosphäre: Atome nehmen dort Licht genau ihrer Wellenlängen auf. Joseph von Fraunhofer benannte die stärksten Linien mit Buchstaben. "
      .. "K und H stammen von Calcium-Ionen, F und C von Wasserstoff, D von Natrium, b von Magnesium, G vor allem von Eisen und CH. Die Wellenlängen gelten im Vakuum und sind etwa $0{,}03\\,\\%$ größer als in Luft.",
    "The colour band above the diagram is computed from the measured values. The dark lines arise in the cooler solar atmosphere: atoms absorb light of exactly their own wavelengths there. Joseph von Fraunhofer named the strongest lines with letters. "
      .. "K and H come from calcium ions, F and C from hydrogen, D from sodium, b from magnesium, G mainly from iron and CH. The wavelengths are vacuum wavelengths, about $0.03\\,\\%$ larger than in air." },
  questions = { { { "Warum sind die Linien dunkel und nicht hell?", "Die Atome nehmen Licht aus der Richtung zu uns auf und senden es in alle Richtungen wieder aus. In unserer Richtung fehlt es." } },
    { { "Why are the lines dark and not bright?", "The atoms absorb light travelling towards us and re-emit it in all directions. It is missing in our direction." } } },
})

study("solar temperature", {
  title = { "Wie heiß ist die Sonne?", "How hot is the Sun?" },
  options = "data=sun, kind=spectrum, x=wavelength, y=irradiance, range={203..2500}, width=13cm",
  compute = function(R)
    local P = R.B[1].S[1].P
    local function planck(l, T) return 1e14 * l ^ -5 / (math.exp(1.438777e7 / (l * T)) - 1) end
    local best, scale, err
    local function try(T)
      local a, b, e = 0, 0, 0
      for _, p in ipairs(P) do local q = planck(p[1], T) a, b = a + q * p[2], b + q * q end
      local k = a / b
      for _, p in ipairs(P) do e = e + (p[2] - k * planck(p[1], T)) ^ 2 end
      if not err or e < err then best, scale, err = T, k, e end
    end
    for T = 3000, 12000, 200 do try(T) end
    for T = best - 200, best + 200, 5 do try(T) end
    local sum, top = 0, P[1]
    for i = 2, #P do sum = sum + (P[i][2] + P[i - 1][2]) / 2 * (P[i][1] - P[i - 1][1]) if P[i][2] > top[2] then top = P[i] end end
    R.results = { planck = best, peak = top[1], wien = 2.897772e6 / top[1], sum = sum,
      boltzmann = (sum * (149597870.7 / 695700) ^ 2 / 5.670374e-8) ^ 0.25 }
    local Q = {}
    for i = 0, 150 do local l = P[1][1] + i / 150 * (P[#P][1] - P[1][1]) Q[#Q + 1] = { l, scale * planck(l, best) } end
    R.curve(Q, "astro study fit")
  end,
  values = function(R, add, lang, show)
    local r = R.results
    add("beste Planck-Kurve", "best Planck curve", show(r.planck, lang, 0) .. "\\text{ K}")
    add("größter Wert bei", "largest value at", show(r.peak, lang, 0) .. "\\text{ nm}")
    add("Temperatur nach Wien", "temperature according to Wien", show(r.wien, lang, 0) .. "\\text{ K}")
    add("Fläche unter der Kurve", "area under the curve", show(r.sum, lang, 0) .. "\\,\\text{W/m}^2")
    add("Temperatur nach Stefan und Boltzmann", "temperature according to Stefan and Boltzmann", show(r.boltzmann, lang, 0) .. "\\text{ K}")
  end,
  text = { "Drei Wege führen zur Temperatur: die passende Planck-Kurve, das Maximum (Wien) und die gesamte Strahlung (Stefan und Boltzmann). Der Weg über das Maximum ist unsicher, weil die Kurve dort flach ist und viele Linien fehlen lassen, was an Licht zu erwarten wäre. "
      .. "Die Fläche enthält nur den gemessenen Bereich, deshalb fällt der dritte Wert etwas zu klein aus. Die effektive Temperatur der Sonne beträgt $5772\\text{ K}$.",
    "Three ways lead to the temperature: the matching Planck curve, the maximum (Wien) and the total radiation (Stefan and Boltzmann). The way via the maximum is uncertain because the curve is flat there and many lines remove part of the light. "
      .. "The area only contains the measured range, so the third value is slightly too small. The effective temperature of the Sun is $5772\\text{ K}$." },
  questions = { { { "Lies das Maximum ab und berechne die Temperatur mit $T=2{,}898\\cdot 10^6\\text{ nm\\,K}/\\lambda_\\mathrm{max}$.", "Je nach abgelesener Stelle zwischen etwa 5800 K und 6400 K." },
      { "Warum liegt die Messung im Ultravioletten unter der Planck-Kurve?", "Dort nehmen sehr viele Linien und Ionen in der Sonnenatmosphäre Licht auf." } },
    { { "Read off the maximum and calculate the temperature with $T=2.898\\cdot 10^6\\text{ nm\\,K}/\\lambda_\\mathrm{max}$.", "Between about 5800 K and 6400 K, depending on the place read off." },
      { "Why does the measurement lie below the Planck curve in the ultraviolet?", "Very many lines and ions in the solar atmosphere absorb light there." } } },
})

local lines = { { "[O\\,II]", 372.8 }, { "H$\\beta$", 486.27 }, { "[O\\,III]", 500.82 }, { "H$\\alpha$", 656.46 } }
study("redshift", {
  title = { "Wie weit ist diese Galaxie entfernt?", "How far away is this galaxy?" },
  options = "data=galaxyspectrum, kind=spectrum, x=wavelength, y=flux, width=14cm",
  compute = function(R)
    -- staerkste Linie ist H alpha; damit die uebrigen Linien suchen
    local P, top = R.B[1].S[1].P, nil
    for _, p in ipairs(P) do if not top or p[2] > top[2] then top = p end end
    local z0, sum, n, mark = top[1] / 656.46 - 1, 0, 0, {}
    R.lines = {}
    for _, l in ipairs(lines) do
      local hit
      for _, p in ipairs(P) do if math.abs(p[1] - l[2] * (1 + z0)) < 1.2 and (not hit or p[2] > hit[2]) then hit = p end end
      if hit then
        local z = hit[1] / l[2] - 1
        R.lines[#R.lines + 1] = { l[1], l[2], hit[1], z }
        sum, n = sum + z, n + 1
        mark[#mark + 1] = string.format("%.5g=%s", hit[1], l[1])
      end
    end
    if not R.m.mark then R.m.mark = "{" .. table.concat(mark, ",") .. "}" end
    local z = sum / n
    R.results = { redshift = z, velocity = 299792.458 * z, distance = 299792.458 * z / 70 }
  end,
  values = function(R, add, lang, show)
    for _, l in ipairs(R.lines) do
      add(l[1] .. ": gemessen, im Labor", l[1] .. ": measured, in the laboratory", show(l[3], lang, 1) .. "\\text{ nm},\\;" .. show(l[2], lang, 1) .. "\\text{ nm}")
    end
    add("Rotverschiebung $z$", "redshift $z$", R.results.redshift, 4)
    add("Geschwindigkeit $cz$", "velocity $cz$", show(math.floor(R.results.velocity / 100 + 0.5) * 100, lang, 0) .. "\\text{ km/s}")
    add("Entfernung mit $H_0=70$", "distance with $H_0=70$", show(R.results.distance, lang, 0) .. "\\text{ Mpc}")
  end,
  text = { function(R, f) return "Alle Linien sind um denselben Faktor $1+z$ zu größeren Wellenlängen verschoben. Daran erkennt man, dass die Zuordnung stimmt. Aus $z=\\frac{\\lambda}{\\lambda_0}-1\\approx$ " .. f(R.results.redshift, 4)
      .. " folgt mit $d\\approx cz/H_0$ eine Entfernung von rund " .. f(R.results.distance, 0) .. " Mpc. Die Näherung gilt nur für kleine $z$. Die hellen Linien stammen von leuchtendem Gas, in dem gerade viele Sterne entstehen." end,
    function(R, f) return "All lines are shifted to longer wavelengths by the same factor $1+z$. This confirms the identification. From $z=\\frac{\\lambda}{\\lambda_0}-1\\approx$ " .. f(R.results.redshift, 4)
      .. " the distance $d\\approx cz/H_0$ is about " .. f(R.results.distance, 0) .. " Mpc. The approximation only holds for small $z$. The bright lines come from glowing gas in which many stars are being formed." end },
  questions = { { { "Bestimme $z$ aus der Linie H$\\alpha$ ($\\lambda_0=656{,}5\\text{ nm}$) und prüfe es an H$\\beta$ ($486{,}3\\text{ nm}$).", "Beide Linien liefern bis auf Messfehler denselben Wert." } },
    { { "Determine $z$ from the line H$\\alpha$ ($\\lambda_0=656.5\\text{ nm}$) and check it with H$\\beta$ ($486.3\\text{ nm}$).", "Both lines give the same value apart from measuring errors." } } },
})
return S
