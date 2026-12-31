-- hhgym-atom-worksheet.lua -- Bibliothek worksheet: Aufgaben mit Zufallszahlen und Loesungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local V, E = T.V, T.E
  local W = require("hhgym-base-worksheet")
  local eq = W.eq
  local max, min, floor, abs = math.max, math.min, math.floor, math.abs
  local tasks = {}
  local function ctx(en) return { lang = en and "en" or "de" } end
  local function name(e, en) return en and e.en or e.de end
  local function say(en, de, e) return en and e or de end
  local main = { 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20 }

  -- Teilchenzahlen eines Nuklids oder Ions
  function tasks.particles(r, en)
    local s = r.pick { "Na-23", "Na-24", "C-12", "C-14", "Cl-35", "Cl-37", "O-18", "K-40", "Fe-56", "Ca-40 2+", "Mg-24 2+", "F-19-", "S-32 2-", "Al-27 3+", "Cu-63", "U-235", "U-238", "He-3", "Pb-208" }
    local x = E.species(s)
    local t = T.math(T.symbol(x))
    return say(en, "Gib an, wie viele Protonen, Neutronen und Elektronen das Teilchen " .. t .. " hat.", "State how many protons, neutrons and electrons the particle " .. t .. " has."), nil,
      { { label = say(en, "Protonen", "protons"), text = T.math(tostring(x.z)) }, { label = say(en, "Neutronen", "neutrons"), text = T.math(tostring(x.n)) }, { label = say(en, "Elektronen", "electrons"), text = T.math(tostring(x.electrons)) } }
  end
  -- Schalenmodell zeichnen
  function tasks.shells(r, en)
    local e = E.list[r.pick(main)]
    local occ = E.shells(E.configuration(e.z))
    return say(en, "Trage die Elektronen eines Atoms " .. e.de .. " ($Z=" .. e.z .. "$) in das Schalenmodell ein.", "Draw the electrons of an atom of " .. e.en:lower() .. " ($Z=" .. e.z .. "$) into the shell model."),
      "\\atomDraw[blank, labels, shells=4]{" .. e.sym .. "}", { { label = say(en, "Schalen", "shells"), text = T.math(table.concat(occ, en and ",\\," or ";\\,")) }, picture = true }
  end
  -- Element am Bild erkennen
  function tasks.identify(r, en)
    local e = E.list[r.pick(main)]
    local val = E.valence(e.z)
    return say(en, "Welches Element ist dargestellt? Gib Hauptgruppe und Periode an.", "Which element is shown? State its group and period."),
      "\\atomDraw[nucleus=none, arrange=pairs]{" .. e.sym .. "}",
      { { label = say(en, "Element", "element"), text = name(e, en) .. " ($Z=" .. e.z .. "$)" }, { label = say(en, "Außenelektronen", "outer electrons"), text = T.math(tostring(val)) },
        { label = say(en, "Hauptgruppe", "group"), text = T.math(tostring(en and e.group or (e.group > 2 and e.group - 10 or e.group))) }, { label = say(en, "Periode", "period"), text = T.math(tostring(e.period)) } }
  end
  -- Uebergang im Wasserstoffatom
  function tasks.transition(r, en)
    local b = r.pick { 1, 2, 2, 3 }
    local a = b + r.int(1, 4)
    local C = ctx(en)
    local dE = V.bohr(1, a) - V.bohr(1, b)
    return say(en, "Ein Wasserstoffatom geht von $n=" .. a .. "$ nach $n=" .. b .. "$ über. Zeichne den Übergang ein und berechne Energie und Wellenlänge des Photons. Zu welcher Serie gehört die Linie?",
        "A hydrogen atom passes from $n=" .. a .. "$ to $n=" .. b .. "$. Draw the transition and find the energy and the wavelength of the photon. To which series does the line belong?"),
      "\\atomLevels[scale=stretched, nmax=7, height=5\\hhgymIfSolutions{, transitions={" .. a .. ">" .. b .. "}}{}]{H}",
      { eq("\\Delta E=13{,}6\\,\\mathrm{eV}\\cdot(1/" .. b .. "^2-1/" .. a .. "^2)", T.electronvolt(C, dE, 3)), eq("\\lambda=hc/\\Delta E", T.length(C, V.wavelength(dE), 3)),
        { label = say(en, "Serie", "series"), text = V.series[b] }, picture = true }
  end
  -- Modellatom mit wenigen Niveaus: alle Photonen
  function tasks.photons(r, en)
    local C = ctx(en)
    local L = { 0, r.int(20, 50) / 10 }
    L[3] = L[2] + r.int(11, 25) / 10
    L[4] = L[3] + r.int(5, 10) / 10
    local s, t, n = {}, {}, 0
    for i = 1, 4 do s[i] = ("%.1f"):format(L[i]) end
    local sol = {}
    for i = 4, 2, -1 do for j = i - 1, 1, -1 do n = n + 1 t[n] = i .. ">" .. j sol[n] = eq("E_{" .. i - 1 .. "\\to" .. j - 1 .. "}", T.fixed(C, L[i] - L[j], 1) .. "\\,\\mathrm{eV}") end end
    sol.picture = true
    return say(en, "Ein Atom mit den gezeigten Niveaus ist im höchsten Niveau angeregt. Zeichne alle möglichen Übergänge ein und berechne die Photonenenergien.",
        "An atom with the levels shown is excited to the highest one. Draw all possible transitions and find the photon energies."),
      "\\atomLevels[energies={" .. table.concat(s, ",") .. "}, height=4, width=6, photon=false, label=none, slots=6\\hhgymIfSolutions{, transitions={" .. table.concat(t, ",") .. "}}{}]{}", sol
  end
  function tasks.ionisation(r, en)
    local C = ctx(en)
    local s = r.pick { "H", "He+", "Li2+", "Be3+" }
    local n = r.int(1, 3)
    local x = E.species(s)
    local e = -V.bohr(x.z, n, x.a)
    return say(en, "Welche Energie ist nötig, um " .. T.math(T.symbol(x, { mass = false, number = false })) .. " aus dem Zustand $n=" .. n .. "$ zu ionisieren? Welche Wellenlänge darf das Licht höchstens haben?",
        "Which energy is needed to ionise " .. T.math(T.symbol(x, { mass = false, number = false })) .. " from the state $n=" .. n .. "$? What is the longest wavelength of light that can do it?"), nil,
      { eq("E=13{,}6\\,\\mathrm{eV}\\cdot " .. x.z .. "^2/" .. n .. "^2", T.electronvolt(C, e, 3)), eq("\\lambda=hc/E", T.length(C, V.wavelength(e), 3)) }
  end
  function tasks.boxes(r, en)
    local e = E.list[r.pick { 6, 7, 8, 9, 13, 14, 15, 16, 17, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30 }]
    return say(en, "Trage die Elektronen von " .. e.de .. " ($Z=" .. e.z .. "$) in die Kästchen ein und schreibe die Elektronenkonfiguration auf.", "Fill in the electrons of " .. e.en:lower() .. " ($Z=" .. e.z .. "$) and write down the electron configuration."),
      "\\atomBoxes[blank]{" .. e.sym .. "}", { { text = T.math(T.configurationtex(E.species(e.sym), "full")), label = say(en, "Konfiguration", "configuration"), width = "6cm" }, picture = true }
  end
  function tasks.mistake(r, en)
    local e = E.list[r.pick { 6, 7, 8, 14, 15, 16, 23, 25, 26, 27 }]
    local partial = e.z ~= 0
    local w = r.pick { "hund", "pauli" }
    if w == "pauli" then e = E.list[r.pick { 4, 10, 12, 18, 20 }] end
    return say(en, "Im Kästchenschema von " .. e.de .. " ist ein Fehler. Finde ihn und nenne die verletzte Regel.", "There is a mistake in the box diagram of " .. e.en:lower() .. ". Find it and name the rule that is broken."),
      "\\atomBoxes[wrong=" .. w .. "]{" .. e.sym .. "}",
      { { text = w == "hund" and say(en, "Hundsche Regel: Die Orbitale einer Unterschale werden erst einzeln besetzt.", "Hund's rule: the orbitals of a subshell are first filled singly.") or
        say(en, "Pauli-Prinzip: Zwei Elektronen in einem Orbital haben entgegengesetzte Spins.", "Pauli principle: two electrons in one orbital have opposite spins."), label = say(en, "Regel", "rule"), width = "8cm" } }
  end
  tasks["franck hertz"] = function(r, en)
    local C = ctx(en)
    local U = r.pick { 2.1, 3.2, 4.9, 6.7, 8.4 }
    return say(en, "In einem Franck-Hertz-Versuch mit einem unbekannten Gas liegen die Maxima der Stromstärke im Abstand von $" .. T.fixed(C, U, 1) .. "\\,\\mathrm V$. Bestimme die Anregungsenergie und die Wellenlänge des ausgesandten Lichts.",
        "In a Franck-Hertz experiment with an unknown gas the maxima of the current are $" .. T.fixed(C, U, 1) .. "\\,\\mathrm V$ apart. Find the excitation energy and the wavelength of the light emitted."),
      "\\atomFranckHertz[energy=" .. U .. ", width=6, height=3]{}", { eq("E=e\\cdot\\Delta U", T.fixed(C, U, 1) .. "\\,\\mathrm{eV}"), eq("\\lambda=hc/E", T.length(C, V.wavelength(U), 2)) }
  end
  function tasks.xray(r, en)
    local C = ctx(en)
    local e, U = E.get(r.pick { "Cu", "Mo", "Fe", "Ag", "Co" }), r.int(30, 60, 5)
    local f = 0.75 * V.rydberg * (e.z - 1) ^ 2
    return say(en, "Eine Röntgenröhre mit einer Anode aus " .. e.de .. " wird mit $" .. U .. "\\,\\mathrm{kV}$ betrieben. Berechne die kürzeste Wellenlänge und mit dem Moseley-Gesetz die Energie der K$_\\alpha$-Linie.",
        "An X-ray tube with an anode of " .. e.en:lower() .. " runs at $" .. U .. "\\,\\mathrm{kV}$. Find the shortest wavelength and, with Moseley's law, the energy of the K$_\\alpha$ line."), nil,
      { eq("\\lambda_\\mathrm{min}=hc/(eU)", T.length(C, V.hc / (U * 1000), 3)), eq("E=\\tfrac34\\cdot13{,}6\\,\\mathrm{eV}\\cdot(" .. e.z .. "-1)^2", T.electronvolt(C, f, 3)) }
  end
  function tasks.terms(r, en)
    local C = ctx(en)
    local L = r.pick { { "Na", "3p", "3s" }, { "Li", "2p", "2s" }, { "K", "4p", "4s" }, { "Na", "3d", "3p" }, { "Li", "3d", "2p" }, { "Rb", "5p", "5s" } }
    local S = V.scheme(L[1])
    local function mean(id) local s, n = 0, 0 for _, l in ipairs(V.find(S, id)) do s, n = s + l.e, n + 1 end return s / n end
    local dE = mean(L[2]) - mean(L[3])
    local col = V.wavelength(dE)
    return say(en, "Zeichne im Termschema den Übergang von " .. T.math("\\mathrm{" .. L[2] .. "}") .. " nach " .. T.math("\\mathrm{" .. L[3] .. "}") .. " ein. Lies die Energien ab und berechne die Wellenlänge.",
        "Draw the transition from " .. T.math("\\mathrm{" .. L[2] .. "}") .. " to " .. T.math("\\mathrm{" .. L[3] .. "}") .. " into the term scheme. Read off the energies and find the wavelength."),
      "\\atomTerms[height=5.5, grid, transitions=none\\hhgymIfSolutions{, highlight={" .. L[2] .. ">" .. L[3] .. "}, label=none}{}]{" .. L[1] .. "}",
      { eq("\\Delta E", T.electronvolt(C, dE, 3)), eq("\\lambda=hc/\\Delta E", T.length(C, col, 3)), picture = true }
  end
  -- unbekanntes Spektrum zuordnen
  function tasks.spectrum(r, en)
    local L = r.shuffle { "He", "Na", "Hg", "Li", "Ne", "H" }
    local k = r.int(1, 3)
    return say(en, "Welches der drei Gase ist in der unbekannten Lampe (oben)?", "Which of the three gases is in the unknown lamp (top)?"),
      "\\atomSpectrum[width=8, height=0.4, axis=none, names={?," .. L[1] .. "," .. L[2] .. "," .. L[3] .. "}]{" .. L[k] .. "," .. L[1] .. "," .. L[2] .. "," .. L[3] .. "}",
      { { label = say(en, "Gas", "gas"), text = name(E.get(L[k]), en) } }
  end
  function tasks.scattering(r, en)
    local C = ctx(en)
    local e, En = E.get(r.pick { "Au", "Ag", "Cu", "Al", "Pt" }), r.pick { 4.0, 5.0, 5.5, 6.0, 7.7 }
    local d = 2 * e.z * 1.43996448 / En
    return say(en, "Ein $\\alpha$-Teilchen mit $" .. T.fixed(C, En, 1) .. "\\,\\mathrm{MeV}$ fliegt genau auf einen Kern von " .. e.de .. " ($Z=" .. e.z .. "$) zu. Wie nahe kommt es ihm?",
        "An $\\alpha$ particle of $" .. T.fixed(C, En, 1) .. "\\,\\mathrm{MeV}$ heads straight for a nucleus of " .. e.en:lower() .. " ($Z=" .. e.z .. "$). How close does it get?"), nil,
      { eq("d=\\dfrac{2Ze^2}{4\\pi\\varepsilon_0E}", T.sig(C, d, 3) .. "\\,\\mathrm{fm}") }
  end
  tasks["bond order"] = function(r, en)
    local s = r.pick { "H2", "He2+", "N2", "O2", "O2-", "F2", "B2", "C2", "N2+", "CO", "NO" }
    local z, single = T.bondorder(s)
    local C = ctx(en)
    return say(en, "Fülle das Molekülorbital-Schema von " .. T.math(T.chem(s)) .. " aus. Bestimme die Bindungsordnung und gib an, ob das Teilchen paramagnetisch ist.",
        "Fill in the molecular orbital diagram of " .. T.math(T.chem(s)) .. ". Find the bond order and state whether the particle is paramagnetic."),
      "\\atomMolecularLevels[blank, height=" .. (s:find("H") and 3 or 5) .. "]{" .. s .. "}",
      { { label = say(en, "Bindungsordnung", "bond order"), text = T.math(T.dec(C, ("%g"):format(z))) }, { label = say(en, "paramagnetisch", "paramagnetic"), text = single > 0 and say(en, "ja", "yes") or say(en, "nein", "no") }, picture = true }
  end
  tasks["force constant"] = function(r, en)
    local C = ctx(en)
    local M = T.diatomic(r.pick { "HCl", "HF", "CO", "NO" })
    return say(en, "Die Schwingung des Moleküls " .. T.math(T.chem(M.name)) .. " gehört zur Wellenzahl $" .. ("%d"):format(floor(M.we + 0.5)) .. "\\,\\mathrm{cm^{-1}}$, seine reduzierte Masse ist $" .. T.sig(C, M.mu, 4) .. "\\,\\mathrm{kg}$. Berechne die Frequenz und die Federkonstante der Bindung.",
        "The vibration of the molecule " .. T.math(T.chem(M.name)) .. " belongs to the wavenumber $" .. ("%d"):format(floor(M.we + 0.5)) .. "\\,\\mathrm{cm^{-1}}$, its reduced mass is $" .. T.sig(C, M.mu, 4) .. "\\,\\mathrm{kg}$. Find the frequency and the spring constant of the bond."), nil,
      { eq("f=c\\,\\tilde\\nu", T.hertz(C, 299792458 * M.we * 100, 3)), eq("k=\\mu(2\\pi f)^2", T.sig(C, M.k, 3) .. "\\,\\mathrm{N/m}") }
  end
  for k, f in pairs(tasks) do                              -- Dezimalkomma in den Formeln nur im Deutschen
    tasks[k] = function(r, en, m, q)
      local a, b, s = f(r, en, m, q)
      if en then for _, e in ipairs(s) do if e.formula then e.formula = e.formula:gsub("(%d){,}(%d)", "%1.%2") end if type(e.text) == "string" then e.text = e.text:gsub("(%d){,}(%d)", "%1.%2") end end end
      return a, b, s
    end
  end
  local B = W.new { stem = "atom", package = "hhgym-atom", tasks = tasks, warn = T.warn, color = "atomsolutioncolor", blank = "\\atomGap", separator = ";\\enspace " }
  T.tasks = tasks
  T.rawtexts.atomTask, T.rawtexts.atomSolution, T.rawtexts.atomSheet = B.task, B.solution, B.sheet
end
