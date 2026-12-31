# hhgym-atom

**Atommodelle von Demokrit bis zum Orbital, mit Übergängen, Termschemata und Spektren.**

hhgym-atom zeichnet Atome. Man nennt ein Element, ein Isotop oder ein Ion, und
das Paket kennt Kernladung, Elektronenkonfiguration und Energien. Der Kern
zeichnet das Bohrsche Modell und das Schalenmodell für alle 118 Elemente,
Übergänge mit Photonen in ihrer wahren Farbe und Niveauschemata mit den Serien
des Wasserstoffs. Dazu schreibt er Werte und Rechenwege.

Bibliotheken ergänzen Termschemata mit berühmten Linien, Spektren, historische
Modelle, Prozesse in der Atomhülle, Kästchenschema und Periodensystem,
Elektronenwellen, Orbitale, Moleküle, Arbeitsblätter und Filme. Potentialtöpfe,
Photoeffekt und Spin zeichnet [hhgym-quantum](../hhgym-quantum/).

## Dokumentation

- Deutsch: [hhgym-atom-doc-de.pdf](hhgym-atom-doc-de.pdf)
- English: [hhgym-atom-doc-en.pdf](hhgym-atom-doc-en.pdf)

## Laden

```latex
\usepackage[terms]{hhgym-atom}   % oder [all]

\atomDraw{Na}
\atomLevels[series={1,...,5}]{H}
\atomTerms[highlight=sodium D, zoom]{Na}
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`.

## Befehle

| Befehl | Inhalt |
|---|---|
| `\atomDraw` | Atom im Bohrschen Modell, im Schalenmodell und in den Modellen der Bibliotheken |
| `\atomLevels` | Niveauschema mit Übergängen und Serien |
| `\atomTransition` | Übergang mit Photon oder Stoß im letzten Bild |
| `\atomSymbol`, `\atomConfiguration` | Symbol und Elektronenkonfiguration |
| `\atomValue`, `\atomRawValue`, `\atomStore` | einzelne Werte |
| `\atomSteps` | Rechenwege |
| `\atomDefine`, `\atomset`, `\atomGap` | eigene Namen, Voreinstellungen, Lücken |

## Bibliotheken

Laden mit `\usepackage[terms,spectra]{hhgym-atom}` oder `\hhgymuselibrary{atom}{terms,spectra}`; `all` lädt alle.

| Bibliothek | Befehle | Inhalt |
|---|---|---|
| `terms` | `\atomTerms`, `\atomDefineTerms`, `\atomLines`, `\atomHyperfine` | Termschemata, berühmte Linien, Laser, Hyperfeinstruktur |
| `spectra` | `\atomSpectrum`, `\atomFranckHertz`, `\atomXraySpectrum`, `\atomMoseley` | Spektren, Franck-Hertz-Versuch, Röntgenstrahlung |
| `history` | `\atomTimeline`, `\atomCompare`, `\atomScattering`, `\atomStandingWave` | historische Modelle, Rutherfordscher Streuversuch, stehende Elektronenwellen |
| `reactions` | `\atomReaction`, `\atomDefineReaction` | Ionisation, Anregung, Rekombination, Auger-Effekt |
| `configuration` | `\atomBoxes`, `\atomFillingOrder`, `\atomPeriodicTable`, `\atomIonisation` | Kästchenschema, Periodensystem, Ionisierungsenergien |
| `orbitals` | `\atomOrbital`, `\atomHybrid`, `\atomRadial` | Orbitale als Fläche, Punktwolke, Dichte, Höhenlinien, Radialfunktionen |
| `molecules` | `\atomBond`, `\atomMolecularLevels`, `\atomMoleculeCurve`, `\atomMolecule` | Bindungen, Molekülorbital-Schema, Schwingung und Rotation, räumlicher Bau |
| `worksheet` | `\atomTask`, `\atomSolution`, `\atomSheet`, `\atomBlank` | Aufgaben mit Zufallszahlen und Lösungen |
| `animation` | `\atomStages`, `\atomPlay`, `\atomSlides`, `\atomFilm`, `\atomFrames`, `\atomAnimate` | Schritte, Folien und Filme |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/), [hhgym-lux](../hhgym-lux/) | Rechenmodule der Sammlung, werden selbst geladen |
| TikZ | zeichnet alles |
| amsmath, amssymb, graphicx | Formeln, Bilder der Orbitale |
| pgf-spectra | gemessene Spektrallinien für die Bibliothek `spectra` |
| animate | nur für Filme |

## Herkunft und Lizenz

Neuentwicklung, angeregt durch bohr, atomicreactions, orbitals und tikzorbital.
Deren Code wurde nicht übernommen. Die Quellen der Daten nennt die Dokumentation.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
