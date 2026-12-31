-- hhgym-quantum-worksheet.lua -- Bibliothek worksheet: Aufgaben mit Zufallszahlen und Loesungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local O, P = T.O, T.P
  local W = require("hhgym-base-worksheet")
  local eq = W.eq
  local cos, rad, sqrt, exp, pi, floor, asin, tan = math.cos, math.rad, math.sqrt, math.exp, math.pi, math.floor, math.asin, math.tan
  local tasks = {}
  local function ctx(en) return { lang = en and "en" or "de" } end
  local function say(en, de, e) return en and e or de end
  local function metal(en, s) local e = O.find(s) return en and e.en or e.de end
  local function volt(C, u, p) return T.sig(C, u, p or 3) .. "\\,\\mathrm V" end

  function tasks.photoeffect(r, en)
    local C = ctx(en)
    local s, nm = r.pick { "Cs", "K", "Na" }, r.pick { 254, 313, 365, 405, 436 }
    local w = T.work[s]
    local E = O.hc / nm
    return say(en, "Licht der Wellenlänge $" .. nm .. "\\,\\mathrm{nm}$ fällt auf " .. metal(en, s) .. " ($W=" .. T.fixed(C, w, 2) .. "\\,\\mathrm{eV}$). Berechne die Photonenenergie, die größte kinetische Energie der Elektronen und die Grenzwellenlänge.",
        "Light of wavelength $" .. nm .. "\\,\\mathrm{nm}$ falls on " .. metal(en, s) .. " ($W=" .. T.fixed(C, w, 2) .. "\\,\\mathrm{eV}$). Find the photon energy, the maximum kinetic energy of the electrons and the threshold wavelength."), nil,
      { eq("E=hc/\\lambda", T.electronvolt(C, E, 3)), eq("E_\\mathrm{kin}=E-W", T.fixed(C, E - w, 2) .. "\\,\\mathrm{eV}"), eq("\\lambda_\\mathrm{max}=hc/W", T.length(C, O.hc / w, 3)) }
  end
  tasks["stopping voltage"] = function(r, en)
    local C = ctx(en)
    local s, nm = r.pick { "Cs", "K", "Na" }, r.pick { 313, 365, 405 }
    local U = O.hc / nm - T.work[s]
    return say(en, "Die Kennlinie gehört zu einer Photozelle, die mit $" .. nm .. "\\,\\mathrm{nm}$ beleuchtet wird. Bei $U=-" .. T.fixed(C, U, 2) .. "\\,\\mathrm V$ wird die Stromstärke null. Bestimme die Austrittsarbeit und das Metall der Kathode.",
        "The curve belongs to a photocell lit with $" .. nm .. "\\,\\mathrm{nm}$. The current becomes zero at $U=-" .. T.fixed(C, U, 2) .. "\\,\\mathrm V$. Find the work function and the metal of the cathode."),
      "\\quantPhotocell[view=curve, wavelength=" .. nm .. ", height=2.8, width=6]{" .. s .. "}",
      { eq("W=hc/\\lambda-eU_0", T.fixed(C, T.work[s], 2) .. "\\,\\mathrm{eV}"), { label = say(en, "Metall", "metal"), text = metal(en, s) } }
  end
  function tasks.led(r, en)
    local C = ctx(en)
    local L, xs, ys, t = { 660, 630, 590, 525, 470, 405 }, {}, {}, {}
    table.remove(L, r.int(1, 6))
    local cells = {}
    for i, nm in ipairs(L) do
      local U = floor((O.hc / nm + r.int(-4, 4) / 100) * 100 + 0.5) / 100
      xs[i], ys[i] = O.c / nm * 1e-5, U
      t[i] = nm .. "/" .. U
      cells[i] = "$" .. T.fixed(C, U, 2) .. "$"
    end
    local n, sx, sy, sxx, sxy = #L, 0, 0, 0, 0
    for i = 1, n do sx, sy, sxx, sxy = sx + xs[i], sy + ys[i], sxx + xs[i] ^ 2, sxy + xs[i] * ys[i] end
    local a = (n * sxy - sx * sy) / (n * sxx - sx * sx)
    return say(en, "Leuchtdioden mit den Wellenlängen $" .. table.concat(L, ";\\,") .. "$ (in nm) beginnen bei den Spannungen " .. table.concat(cells, "; ") .. " (in V) zu leuchten. Das Diagramm zeigt die Messwerte. Zeichne eine Ausgleichsgerade und bestimme die Planck-Konstante.",
        "Light-emitting diodes with the wavelengths $" .. table.concat(L, ",\\,") .. "$ (in nm) start to glow at the voltages " .. table.concat(cells, ", ") .. " (in V). The diagram shows the data. Draw a line of best fit and find the Planck constant."),
      "\\quantLED[grid\\hhgymIfSolutions{}{, fit=none}]{" .. table.concat(t, ",") .. "}",
      { eq("h=\\Delta E/\\Delta f", T.sig(C, a * 1e-14 * O.e, 3) .. "\\,\\mathrm{Js}"), picture = true }
  end
  function tasks.compton(r, en)
    local C = ctx(en)
    local l, a = r.pick { 71.1, 56.1, 154.2, 21.4 }, r.pick { 45, 60, 90, 120, 135, 180 }
    local d = T.comptonlength * (1 - cos(rad(a)))
    return say(en, "Röntgenstrahlung mit $\\lambda=" .. T.fixed(C, l, 1) .. "\\,\\mathrm{pm}$ wird an Graphit gestreut. Berechne die Wellenlänge der unter $" .. a .. "^\\circ$ gestreuten Strahlung und die Energie des Elektrons.",
        "X-rays of $\\lambda=" .. T.fixed(C, l, 1) .. "\\,\\mathrm{pm}$ are scattered by graphite. Find the wavelength of the radiation scattered by $" .. a .. "^\\circ$ and the energy of the electron."), nil,
      { eq("\\Delta\\lambda=\\lambda_\\mathrm C(1-\\cos\\vartheta)", T.sig(C, d, 3) .. "\\,\\mathrm{pm}"), eq("\\lambda'", T.sig(C, l + d, 4) .. "\\,\\mathrm{pm}"), eq("E_\\mathrm e=hc/\\lambda-hc/\\lambda'", T.electronvolt(C, O.hc * 1000 * (1 / l - 1 / (l + d)), 3)) }
  end
  tasks["de broglie"] = function(r, en)
    local C = ctx(en)
    local U = r.pick { 50, 100, 150, 200, 500, 1000, 2000 }
    local s = O.fromE(O.find("electron"), U)
    return say(en, "Elektronen werden mit $" .. U .. "\\,\\mathrm V$ beschleunigt. Berechne ihren Impuls und ihre De-Broglie-Wellenlänge.", "Electrons are accelerated by $" .. U .. "\\,\\mathrm V$. Find their momentum and their de Broglie wavelength."), nil,
      { eq("p=\\sqrt{2meU}", T.si(C, s.p, "kg\\,m/s", 3)), eq("\\lambda=h/p", T.meters(C, s.lambda, 3)) }
  end
  function tasks.diffraction(r, en)
    local C = ctx(en)
    local U, d = r.int(30, 55, 5) / 10, r.pick { 123, 213 }
    local s = O.fromE(O.find("electron"), U * 1000)
    local R = 13.5 * tan(2 * asin(s.lambda * 1e12 / 2 / d))
    return say(en, "In einer Elektronenbeugungsröhre ($U=" .. T.fixed(C, U, 1) .. "\\,\\mathrm{kV}$, Abstand Folie--Schirm $13{,}5\\,\\mathrm{cm}$) hat ein Ring den Radius $" .. T.fixed(C, R, 2) .. "\\,\\mathrm{cm}$. Bestimme den Netzebenenabstand im Graphit.",
        "In an electron diffraction tube ($U=" .. T.fixed(C, U, 1) .. "\\,\\mathrm{kV}$, distance foil--screen $13{,}5\\,\\mathrm{cm}$) a ring has the radius $" .. T.fixed(C, R, 2) .. "\\,\\mathrm{cm}$. Find the spacing of the lattice planes in graphite."),
      "\\quantDiffractionTube[view=tube, spacings=" .. d .. "]{electron, voltage=" .. U .. " kV}",
      { eq("\\lambda=h/\\sqrt{2meU}", T.meters(C, s.lambda, 3)), eq("\\vartheta=\\tfrac12\\arctan(r/\\ell)", T.fixed(C, math.deg(asin(s.lambda * 1e12 / 2 / d)), 2) .. "^\\circ"), eq("d=\\lambda/(2\\sin\\vartheta)", T.sig(C, d, 3) .. "\\,\\mathrm{pm}") }
  end
  tasks["double slit"] = function(r, en)
    local C = ctx(en)
    local U, g = r.pick { 40, 50, 60 }, r.pick { 0.2, 0.5, 1, 2 }
    local s = O.fromE(O.find("electron"), U * 1000)
    return say(en, "Elektronen mit $" .. U .. "\\,\\mathrm{kV}$ treffen einzeln auf einen Doppelspalt mit dem Spaltabstand $" .. T.dec(C, tostring(g)) .. "\\,\\mathrm{\\mu m}$. Der Schirm ist $1\\,\\mathrm m$ entfernt. Berechne den Abstand benachbarter Maxima. Was sieht man nach 10 und was nach 1000 Elektronen?",
        "Electrons of $" .. U .. "\\,\\mathrm{kV}$ hit a double slit one by one. The slits are $" .. T.dec(C, tostring(g)) .. "\\,\\mathrm{\\mu m}$ apart, the screen is $1\\,\\mathrm m$ away. Find the distance between neighbouring maxima. What can be seen after 10 and after 1000 electrons?"), nil,
      { eq("\\lambda", T.meters(C, s.lambda, 3)), eq("a=\\lambda\\ell/d", T.meters(C, s.lambda / g * 1e6, 3)), { label = say(en, "Bild", "picture"), text = say(en, "nach 10: einzelne, scheinbar zufällige Treffer; nach 1000: Interferenzstreifen", "after 10: single hits, seemingly at random; after 1000: interference fringes"), width = "9cm" } }
  end
  function tasks.well(r, en)
    local C = ctx(en)
    local L, a = r.int(4, 12) / 10, r.int(2, 4)
    local b = r.int(1, a - 1)
    local dE = P.box(a, L) - P.box(b, L)
    return say(en, "Ein Elektron ist in einem unendlich tiefen Potentialtopf der Breite $" .. T.fixed(C, L, 1) .. "\\,\\mathrm{nm}$. Es geht von $n=" .. a .. "$ nach $n=" .. b .. "$ über. Zeichne den Übergang ein und berechne Energie und Wellenlänge des Photons.",
        "An electron is in an infinitely deep potential well of width $" .. T.fixed(C, L, 1) .. "\\,\\mathrm{nm}$. It passes from $n=" .. a .. "$ to $n=" .. b .. "$. Draw the transition and find the energy and the wavelength of the photon."),
      "\\quantDraw[height=4, labels=n\\hhgymIfSolutions{, transitions={{" .. a .. ">" .. b .. ", label=none}}}{}]{well, width=" .. L .. "}",
      { eq("E_1=h^2/(8mL^2)", T.electronvolt(C, P.box(1, L), 3)), eq("\\Delta E=(" .. a .. "^2-" .. b .. "^2)E_1", T.electronvolt(C, dE, 3)), eq("\\lambda=hc/\\Delta E", T.length(C, O.hc / dE, 3)), picture = true }
  end
  function tasks.dye(r, en)
    local C = ctx(en)
    local p = r.pick { 5, 7, 9 }
    local L, N, lam = P.dye(p)
    return say(en, "Ein Farbstoffmolekül hat eine Kette aus " .. p .. " C-Atomen zwischen zwei Stickstoffatomen. Im Modell des Potentialtopfs bewegen sich darin $" .. N .. "$ Elektronen auf der Länge $L=" .. T.fixed(C, L, 2) .. "\\,\\mathrm{nm}$. Welche Wellenlänge absorbiert das Molekül?",
        "A dye molecule has a chain of " .. p .. " C atoms between two nitrogen atoms. In the potential well model, $" .. N .. "$ electrons move in it along the length $L=" .. T.fixed(C, L, 2) .. "\\,\\mathrm{nm}$. Which wavelength does the molecule absorb?"), nil,
      { { label = say(en, "Übergang", "transition"), text = T.math(N // 2 .. "\\to" .. N // 2 + 1) }, eq("\\Delta E=\\tfrac{h^2}{8mL^2}(N+1)", T.electronvolt(C, O.hc / lam, 3)), eq("\\lambda=hc/\\Delta E", T.length(C, lam, 3)) }
  end
  function tasks.uncertainty(r, en)
    local C = ctx(en)
    local d = r.pick { 0.05, 0.1, 0.2, 0.5 }
    local q = O.hbar / 2 / d * 1e9
    return say(en, "Ein Elektron ist auf $\\Delta x=" .. T.dec(C, tostring(d)) .. "\\,\\mathrm{nm}$ genau lokalisiert. Wie groß sind die Unbestimmtheiten von Impuls und Geschwindigkeit mindestens?",
        "An electron is localised to $\\Delta x=" .. T.dec(C, tostring(d)) .. "\\,\\mathrm{nm}$. What are the minimum uncertainties of its momentum and its speed?"), nil,
      { eq("\\Delta p\\ge\\hbar/(2\\Delta x)", T.si(C, q, "kg\\,m/s", 3)), eq("\\Delta v=\\Delta p/m", T.si(C, q / O.me, "m/s", 3)) }
  end
  function tasks.tunnelling(r, en)
    local C = ctx(en)
    local D, d = r.pick { 1, 2, 3, 4 }, r.pick { 0.2, 0.3, 0.5 }
    local k = sqrt(D / P.hbar2m)
    return say(en, "Die Energie eines Elektrons liegt $" .. D .. "\\,\\mathrm{eV}$ unter der Höhe einer $" .. T.fixed(C, d, 1) .. "\\,\\mathrm{nm}$ breiten Barriere. Schätze die Tunnelwahrscheinlichkeit mit $T\\approx e^{-2\\kappa d}$ ab.",
        "The energy of an electron lies $" .. D .. "\\,\\mathrm{eV}$ below the height of a barrier $" .. T.fixed(C, d, 1) .. "\\,\\mathrm{nm}$ thick. Estimate the tunnelling probability with $T\\approx e^{-2\\kappa d}$."), nil,
      { eq("\\kappa=\\sqrt{2m(V_0-E)}/\\hbar", T.sig(C, k, 3) .. "\\,\\mathrm{nm^{-1}}"), eq("T\\approx e^{-2\\kappa d}", T.sig(C, exp(-2 * k * d), 2)) }
  end
  tasks["stern gerlach"] = function(r, en)
    local L = r.pick { { "z", "x" }, { "z", "x", "z" }, { "z", "z" }, { "x", "z", "x" }, { "z", "x", "x" } }
    local f, prev = 1, nil
    for i, s in ipairs(L) do if i < #L then f = f * (prev == s and 1 or 0.5) end prev = s end
    local last = L[#L] == L[#L - 1] and { 1, 0 } or { 0.5, 0.5 }
    local C = ctx(en)
    return say(en, "Unpolarisierte Silberatome durchlaufen die gezeigten Stern-Gerlach-Magnete. Nur der Strahl mit $+$ wird jeweils weitergeleitet. Welche Anteile der Atome findet man am Ende in $+$ und $-$?",
        "Unpolarised silver atoms pass through the Stern-Gerlach magnets shown. Only the beam with $+$ is passed on. Which fractions of the atoms are found in $+$ and $-$ at the end?"),
      "\\quantSternGerlach[view=series\\hhgymIfSolutions{}{, labels=none}]{" .. table.concat(L, ",") .. "}",
      { eq("P_+", T.fixed(C, 100 * f * last[1], (100 * f * last[1]) % 1 > 0 and 1 or 0) .. "\\,\\%"), eq("P_-", T.fixed(C, 100 * f * last[2], (100 * f * last[2]) % 1 > 0 and 1 or 0) .. "\\,\\%") }
  end
  function tasks.interferometer(r, en)
    local C = ctx(en)
    local a = r.pick { 0, 60, 90, 120, 180 }
    local p = cos(rad(a / 2)) ^ 2
    return say(en, "Einzelne Photonen durchlaufen das Interferometer. Berechne die Wahrscheinlichkeiten an beiden Detektoren. Was ändert sich, wenn der untere Weg gesperrt wird?",
        "Single photons pass through the interferometer. Find the probabilities at the two detectors. What changes if the lower path is blocked?"),
      "\\quantInterferometer[probabilities=\\hhgymIfSolutions{true}{false}]{" .. a .. "}",
      { eq("P_1=\\cos^2(\\varphi/2)", T.fixed(C, 100 * p, 0) .. "\\,\\%"), eq("P_2=\\sin^2(\\varphi/2)", T.fixed(C, 100 - 100 * p, 0) .. "\\,\\%"),
        { label = say(en, "gesperrt", "blocked"), text = say(en, "je $25\\,\\%$, die Hälfte wird absorbiert", "$25\\,\\%$ each, half of them are absorbed"), width = "7cm" } }
  end
  function tasks.polariser(r, en)
    local C = ctx(en)
    local a, b = 0, r.pick { 30, 45, 60, 90 }
    return say(en, "Ein Photon mit senkrechter Polarisation trifft auf einen Polarisator, der um $" .. b .. "^\\circ$ gegen die Senkrechte gedreht ist. Mit welcher Wahrscheinlichkeit wird es durchgelassen? Wie ist es danach polarisiert?",
        "A vertically polarised photon hits a polariser turned by $" .. b .. "^\\circ$ from the vertical. What is the probability that it passes? How is it polarised afterwards?"), nil,
      { eq("P=\\cos^2 " .. b .. "^\\circ", T.fixed(C, 100 * cos(rad(b)) ^ 2, 0) .. "\\,\\%"), { label = say(en, "danach", "afterwards"), text = b == 90 and "---" or T.math(b .. "^\\circ") } }
  end
  function tasks.key(r, en)
    local seed = r.int(1, 9999)
    local L, k = T.key(10, seed, false), {}
    for _, x in ipairs(L) do if x.keep then k[#k + 1] = x.result end end
    return say(en, "Alice und Bob tauschen einen Schlüssel nach dem Protokoll BB84 aus. Trage die Polarisation der Photonen ein, markiere die Spalten mit gleicher Basis und gib den Schlüssel an.",
        "Alice and Bob exchange a key with the BB84 protocol. Fill in the polarisation of the photons, mark the columns with the same basis and state the key."),
      "\\quantKey[seed=" .. seed .. ", blank]{10}", { { label = say(en, "Schlüssel", "key"), text = T.math(#k > 0 and table.concat(k, "\\,") or "\\text{---}") }, picture = true }
  end
  function tasks.occupation(r, en)
    local n, k = 2, r.int(3, 4)
    return say(en, "Verteile zwei Teilchen auf $" .. k .. "$ Niveaus. Wie viele Möglichkeiten gibt es, wenn die Teilchen unterscheidbar sind, wenn sie Bosonen sind und wenn sie Fermionen im gleichen Spinzustand sind?",
        "Distribute two particles on $" .. k .. "$ levels. How many ways are there if the particles are distinguishable, if they are bosons and if they are fermions in the same spin state?"), nil,
      { eq(say(en, "\\text{unterscheidbar}", "\\text{distinguishable}"), tostring(k * k)), eq(say(en, "\\text{Bosonen}", "\\text{bosons}"), tostring(k * (k + 1) // 2)), eq(say(en, "\\text{Fermionen}", "\\text{fermions}"), tostring(k * (k - 1) // 2)) }
  end
  function tasks.zeeman(r, en)
    local C = ctx(en)
    local B, nm = r.pick { 0.5, 1, 1.5, 2 }, 643.8
    local E = T.muB * B
    return say(en, "Die rote Cadmiumlinie ($643{,}8\\,\\mathrm{nm}$) spaltet in einem Magnetfeld von $" .. T.dec(C, tostring(B)) .. "\\,\\mathrm T$ in drei Linien auf. Berechne den Abstand benachbarter Linien als Energie und als Wellenlänge.",
        "The red cadmium line ($643{,}8\\,\\mathrm{nm}$) splits into three lines in a magnetic field of $" .. T.dec(C, tostring(B)) .. "\\,\\mathrm T$. Find the distance between neighbouring lines as an energy and as a wavelength."), nil,
      { eq("\\Delta E=\\mu_\\mathrm BB", T.electronvolt(C, E, 3)), eq("\\Delta\\lambda=\\lambda^2\\Delta E/(hc)", T.length(C, nm * nm * E / O.hc, 3)) }
  end
  for k, f in pairs(tasks) do                              -- Dezimalkomma nur im Deutschen
    tasks[k] = function(r, en, m, q)
      local a, b, s = f(r, en, m, q)
      if en then
        a = a:gsub("(%d){,}(%d)", "%1.%2")
        for _, e in ipairs(s) do for _, w in ipairs { "formula", "text" } do if type(e[w]) == "string" then e[w] = e[w]:gsub("(%d){,}(%d)", "%1.%2") end end end
      end
      return a, b, s
    end
  end
  local B = W.new { stem = "quant", package = "hhgym-quantum", tasks = tasks, warn = T.warn, color = "quantsolutioncolor", blank = "\\quantGap", separator = ";\\enspace " }
  T.tasks = tasks
  T.rawtexts.quantTask, T.rawtexts.quantSolution, T.rawtexts.quantSheet = B.task, B.solution, B.sheet
end
