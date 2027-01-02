# hhgym-tex

TikZ-Pakete für Mathematik, Physik und Astronomie im Unterricht, viele als
Nachbau von PSTricks-Paketen, aber als eigenständige Neufassung ohne
PSTricks-Code und meist ohne PSTricks-Befehlsnamen. Die Pakete wurden mit
Hilfe von [Claude](https://claude.ai) (KI-Assistent von Anthropic) entwickelt. Die Rechnung läuft bei allen
Paketen in Lua (LuaLaTeX empfohlen, pdfLaTeX mit `-shell-escape`).

## Pakete

| Paket | Kurzbeschreibung | Doku |
|---|---|---|
| [hhgym-algebra](hhgym-algebra/) | Terme, Gleichungen und Ungleichungen Schritt für Schritt, mit Bild und Namen der Gesetze. | [de](hhgym-algebra/hhgym-algebra-doc-de.pdf), [en](hhgym-algebra/hhgym-algebra-doc-en.pdf) |
| [hhgym-analysis](hhgym-analysis/) | Graphen, Ableitungen, Integrale und Grenzwerte mit Bild und Rechenweg. | [de](hhgym-analysis/hhgym-analysis-doc-de.pdf), [en](hhgym-analysis/hhgym-analysis-doc-en.pdf) |
| [hhgym-arithmetic](hhgym-arithmetic/) | Das Paket für die Arithmetik: Zahlen und Rechnen im Bild. | [de](hhgym-arithmetic/hhgym-arithmetic-doc-de.pdf), [en](hhgym-arithmetic/hhgym-arithmetic-doc-en.pdf) |
| [hhgym-astro](hhgym-astro/) | Himmel, Sterne und Strahlung in Diagrammen, die aus physikalischen Größen und echten Daten gerechnet werden. | [de](hhgym-astro/hhgym-astro-doc-de.pdf), [en](hhgym-astro/hhgym-astro-doc-en.pdf) |
| [hhgym-atom](hhgym-atom/) | Atommodelle von Demokrit bis zum Orbital, mit Übergängen, Termschemata und Spektren. | [de](hhgym-atom/hhgym-atom-doc-de.pdf), [en](hhgym-atom/hhgym-atom-doc-en.pdf) |
| [hhgym-base](hhgym-base/) | Gemeinsame Basis: Brücke zwischen TeX und Lua mit Zwischenspeicher, gemeinsame Einstellungen, Module zum Zeichnen, Beschriften und für Tabellen | [README](hhgym-base/README.md) |
| [hhgym-cartesian](hhgym-cartesian/) | Analytische Geometrie mit Rechenweg, dazu freie Konstruktionen, Körper, Schnitte und Projektionen im Raum. | [de](hhgym-cartesian/hhgym-cartesian-doc-de.pdf), [en](hhgym-cartesian/hhgym-cartesian-doc-en.pdf) |
| [hhgym-cas](hhgym-cas/) | Genau rechnen: Terme, Gleichungen, lineare Algebra, Analysis, Statistik; auch ohne die anderen Pakete nutzbar | [de](hhgym-cas/hhgym-cas-doc-de.pdf), [en](hhgym-cas/hhgym-cas-doc-en.pdf) |
| [hhgym-complex](hhgym-complex/) | Komplexe Zahlen im Bild und als Rechenweg. | [de](hhgym-complex/hhgym-complex-doc-de.pdf), [en](hhgym-complex/hhgym-complex-doc-en.pdf) |
| [hhgym-conics](hhgym-conics/) | Kegelschnitte in der Ebene und Quadriken im Raum, mit allem, was in der Schule und im Studium dazugehört. | [de](hhgym-conics/hhgym-conics-doc-de.pdf), [en](hhgym-conics/hhgym-conics-doc-en.pdf) |
| [hhgym-curves](hhgym-curves/) | Kurven einmal beschreiben und dann zeichnen, untersuchen und weiterverwenden. | [de](hhgym-curves/hhgym-curves-doc-de.pdf), [en](hhgym-curves/hhgym-curves-doc-en.pdf) |
| [hhgym-descriptive](hhgym-descriptive/) | Räumliche Körper in allen Bildern der darstellenden Geometrie, vom Dreitafelbild bis zur Perspektive. | [de](hhgym-descriptive/hhgym-descriptive-doc-de.pdf), [en](hhgym-descriptive/hhgym-descriptive-doc-en.pdf) |
| [hhgym-doc](hhgym-doc/) | Gemeinsames Aussehen aller Dokumentationen | [README](hhgym-doc/README.md) |
| [hhgym-euclid](hhgym-euclid/) | Schulgeometrie: vom Dreieck aus den Angaben der Aufgabe bis zum Einheitskreis. | [de](hhgym-euclid/hhgym-euclid-doc-de.pdf), [en](hhgym-euclid/hhgym-euclid-doc-en.pdf) |
| [hhgym-fieldlines](hhgym-fieldlines/) | Elektrische Felder, Magnetfelder und Gravitationsfelder, deren Feldlinien wirklich berechnet werden. | [de](hhgym-fieldlines/hhgym-fieldlines-doc-de.pdf), [en](hhgym-fieldlines/hhgym-fieldlines-doc-en.pdf) |
| [hhgym-fractal](hhgym-fractal/) | Fraktale vom Sierpinski-Dreieck bis zur Mandelbrot-Menge, samt ihren Kennzahlen. | [de](hhgym-fractal/hhgym-fractal-doc-de.pdf), [en](hhgym-fractal/hhgym-fractal-doc-en.pdf) |
| [hhgym-hyperbolic](hhgym-hyperbolic/) | Geometrie, in der die Winkelsumme kleiner als 180° ist: Konstruktionen in sechs Modellen. | [de](hhgym-hyperbolic/hhgym-hyperbolic-doc-de.pdf), [en](hhgym-hyperbolic/hhgym-hyperbolic-doc-en.pdf) |
| [hhgym-logic](hhgym-logic/) | Aussagenlogik, die rechnet: ein Ausdruck, viele Darstellungen. | [de](hhgym-logic/hhgym-logic-doc-de.pdf), [en](hhgym-logic/hhgym-logic-doc-en.pdf) |
| [hhgym-lux](hhgym-lux/) | Strahlen- und Wellenoptik, bei der jeder Strahl wirklich gebrochen wird. | [de](hhgym-lux/hhgym-lux-doc-de.pdf), [en](hhgym-lux/hhgym-lux-doc-en.pdf) |
| [hhgym-map](hhgym-map/) | Landkarten und Globen in über dreißig Entwürfen, gezeichnet aus freien Kartendaten. | [de](hhgym-map/hhgym-map-doc-de.pdf), [en](hhgym-map/hhgym-map-doc-en.pdf) |
| [hhgym-numerics](hhgym-numerics/) | Numerische Verfahren Schritt für Schritt: im Bild, als Tabelle und als Rechenweg. | [de](hhgym-numerics/hhgym-numerics-doc-de.pdf), [en](hhgym-numerics/hhgym-numerics-doc-en.pdf) |
| [hhgym-quantum](hhgym-quantum/) | Quantenphysik vom Photoeffekt bis zur Verschränkung, mit Potentialen, Versuchen und Rechenwegen. | [de](hhgym-quantum/hhgym-quantum-doc-de.pdf), [en](hhgym-quantum/hhgym-quantum-doc-en.pdf) |
| [hhgym-relativity](hhgym-relativity/) | Raumzeitdiagramme der Relativitätstheorie: Einen Vorgang einmal beschreiben und aus jedem Bezugssystem zeichnen. | [de](hhgym-relativity/hhgym-relativity-doc-de.pdf), [en](hhgym-relativity/hhgym-relativity-doc-en.pdf) |
| [hhgym-sets](hhgym-sets/) | Mengen im Bild: Ein Ausdruck genügt, und der richtige Bereich wird gefüllt. | [de](hhgym-sets/hhgym-sets-doc-de.pdf), [en](hhgym-sets/hhgym-sets-doc-en.pdf) |
| [hhgym-solids](hhgym-solids/) | Körper im Raum: schneiden, aufklappen, durchbohren und ausmessen. | [de](hhgym-solids/hhgym-solids-doc-de.pdf), [en](hhgym-solids/hhgym-solids-doc-en.pdf) |
| [hhgym-sphere](hhgym-sphere/) | Geometrie auf der Kugel: Großkreise, Dreiecke und Winkel zeichnen und messen. | [de](hhgym-sphere/hhgym-sphere-doc-de.pdf), [en](hhgym-sphere/hhgym-sphere-doc-en.pdf) |
| [hhgym-spirograph](hhgym-spirograph/) | Das Zeichenspielzeug aus Zahnrad und Stift, mit der Mathematik dahinter. | [de](hhgym-spirograph/hhgym-spirograph-doc-de.pdf), [en](hhgym-spirograph/hhgym-spirograph-doc-en.pdf) |
| [hhgym-stochastics](hhgym-stochastics/) | Ein Zufallsexperiment angeben und daraus Baum, Tafel, Diagramm und Rechnung erhalten. | [de](hhgym-stochastics/hhgym-stochastics-doc-de.pdf), [en](hhgym-stochastics/hhgym-stochastics-doc-en.pdf) |
| [hhgym-waves](hhgym-waves/) | Schwingungen und Wellen, gezeichnet aus Wellenlänge, Frequenz und Amplitude. | [de](hhgym-waves/hhgym-waves-doc-de.pdf), [en](hhgym-waves/hhgym-waves-doc-en.pdf) |

Jeder Ordner enthält das Paket (`.sty`, ggf. `.lua` und Datendateien), die
Dokumentation als PDF (deutsch `-doc-de.pdf`, englisch `-doc-en.pdf`) mit ihren
Quellen und eine README.

Die Dokumentations-PDFs baut GitHub Actions bei jedem Push auf `main`
automatisch mit LuaLaTeX (Workflow [`docs.yml`](.github/workflows/docs.yml)):
neu gebaut werden nur die Pakete, in deren Ordner sich beim Commit etwas
geändert hat; die fertigen PDFs committet der Workflow ins Repository.
Pakete, die ein geändertes Paket (z. B. `hhgym-base`) nur laden, werden nicht
mitgebaut. Steht `[docs all]` in der Commit-Nachricht, werden alle
Dokumentationen gebaut; über „Run workflow“ im Reiter *Actions* lassen sich
alle (oder ausgewählte) auch von Hand neu bauen.

## Installation

Das Repository (oder einzelne Paketordner) in den persönlichen TeX-Baum legen,
z. B.

```sh
git clone https://github.com/hhgym/hhgym-tex.git "$(kpsewhich -var-value TEXMFHOME)/tex/latex/hhgym-tex"
```

TeX findet dort alle Dateien, auch über Ordnergrenzen hinweg (die Pakete laden
`hhgym-base` und `hhgym-cas`, die Bibliothek sky von hhgym-astro lädt hhgym-sphere, die Dokumentationen laden `hhgym-doc.sty`). Bei MiKTeX den Ordner
als eigene Wurzel eintragen und die Dateinamen-Datenbank aktualisieren.

Ohne Installation geht es auch mit Suchpfaden:

```sh
TEXINPUTS=/pfad/zu/hhgym-tex//: LUAINPUTS=/pfad/zu/hhgym-tex//: lualatex datei.tex
```

## Gemeinsame Bedienung

- Bibliotheken: als Paketoption, z. B. `\usepackage[planes]{hhgym-cartesian}`, oder später in der Präambel mit
  `\hhgymuselibrary{cartesian}{planes}`; der Paketname steht ohne `hhgym-`. Das gilt für alle Pakete.
- Befehlsnamen: Kürzel des Pakets, dann englische Wörter mit großem Anfangsbuchstaben, z. B. `\cartSphere`, `\fieldCharge`,
  `\fractalMandelbrot`. Für dieselbe Aufgabe steht überall dasselbe Wort:

  | Wort | Bedeutung |
  |---|---|
  | `\<präfix>set` | Voreinstellungen |
  | `Draw` | Hauptbefehl zum Zeichnen, z. B. `\solidDraw`, `\conicDraw` |
  | `Define`, `Store` | Objekt festlegen, Wert speichern |
  | `Value`, `RawValue` | berechneter Wert, formatiert oder roh |
  | `Steps` | Rechenweg |
  | `Stages` | Bilder Schritt für Schritt nebeneinander |
  | `Animate`, `Film`, `Frames`, `Slides` | eigener Film, fertiger Film, Einzelbilder, Folien |
  | `Gap`, `Blank` | Lücke mit eigenem Inhalt, Lücke mit berechnetem Wert |
  | `Sheet`, `Task`, `Solution` | Arbeitsblatt, Aufgabe, Lösung |
- Kugel und hyperbolische Ebene: `\sph…` (hhgym-sphere) und `\hyp…` (hhgym-hyperbolic). Innerhalb der Szenen verweist
  `\geo…` auf den passenden der beiden, damit man dieselbe Figur in beiden Geometrien zeichnen kann.
- Werte: `\<präfix>Value{…}` gibt formatiert aus (meist mit optionalem Zahlformat), `\<präfix>RawValue{…}` die rohe Zahl
  (`\sphValue`, `\hypValue`, `\conicValue`, `\dgValue`, `\solidValue`, `\mapValue`, `\fractalValue`,
  `\astroPlanetValue`, `\spiroValue`, `\fieldValue`, `\curveValue`, `\waveValue`, `\luxValue`, `\setsValue`, `\logicValue`, `\relValue`, `\euclidValue`, `\arithValue`, `\anaValue`, `\algValue`, jeweils mit `…RawValue`).
- Rechenausdrücke in Optionen: Winkelfunktionen (`sin`, `cos`, `tan`, `asin`, `atan` …) rechnen in allen
  Paketen in Grad wie TikZ; `rad(x)` und `deg(x)` rechnen um.
  Ausnahme: Funktionen in hhgym-analysis, hhgym-algebra und hhgym-cas rechnen wie in der Analysis üblich im Bogenmaß.
- Szenen als Umgebung `<name>scene` (z. B. `sphscene`, `mapscene`, `astrocelestialscene`, `curvescene`, `wavescene`, `luxscene`, `setsscene`, `relscene`, `euclidscene`, `cartscene`, `anascene`, `algscene`),
  Voreinstellungen mit `\<paket>set`.
- `\hhgymset{language=auto|de|en, solutions=true|false, print=color|bw}` gilt für alle Pakete:
  `language=auto` folgt babel, `solutions` schaltet Lösungen (`\hhgymIfSolutions{mit}{ohne}`),
  `print=bw` setzt alle Farben in Graustufen.
- 3D-Blickrichtung in allen Paketen `view={az}{el}` (Azimut und Höhe in Grad); hhgym-solids
  gibt sie als `viewdir={az, 90-el}` an luadraw weiter.
- Verdeckte Linien tragen zusätzlich den gemeinsamen Stil `hhgym hidden` (zunächst leer):
  `\tikzset{hhgym hidden/.style={densely dotted}}` ändert sie in allen Paketen.

## Daten

Die Messdaten `hhgym-astro/hhgym-astro-data-*.csv` stehen unter der Lizenz ihrer Quelle, nicht unter der LPPL.
`clusters` (Gaia, CC BY-NC 3.0 IGO), `sunspots` und `sunspotsmonthly` (SILSO, CC BY-NC 4.0) dürfen nicht
kommerziell verwendet werden. Quellen und Links stehen in der Dokumentation von hhgym-astro, Abschnitt „Datenquellen“,
und am Anfang jeder Datei.

## Voraussetzungen

- TikZ/pgf.
- Die Ordner `hhgym-base` und `hhgym-cas` (in diesem Repository): Alle Pakete bauen darauf auf; wer ein Paket
  einzeln weitergibt, gibt beide mit. `hhgym-cas` allein braucht keinen anderen Ordner.
- Einige Pakete rechnen mit Lua-Modulen eines anderen Pakets. Dieses muss installiert sein, wird
  aber nicht geladen: hhgym-map braucht hhgym-astro, hhgym-astro braucht hhgym-lux. Nur für einzelne
  Bibliotheken: hhgym-conics (links, physics) braucht hhgym-astro, hhgym-relativity (optics) braucht hhgym-astro
  und hhgym-lux, hhgym-lux (waves) braucht hhgym-waves. Fehlt ein Paket, nennt die Fehlermeldung seinen Namen.
  `dataset=` in hhgym-stochastics (data) braucht hhgym-astro. hhgym-quantum lädt hhgym-atom mit,
  hhgym-analysis (solids, multivariable) lädt hhgym-solids mit.
  Alle Abhängigkeiten stehen in der Datei `DEPENDS.txt` jedes Ordners.

**Wo ein Lua-Modul liegt:** allgemeine Rechnungen in `hhgym-cas`, gemeinsame Werkzeuge ohne Fachwissen in
`hhgym-base`, alles Fachliche im Ordner des Pakets, zu dem es gehört (`hhgym-<paket>-calc-<modul>.lua`).

- hhgym-solids und hhgym-cartesian brauchen
  [luadraw](https://github.com/pfradin/luadraw) und LuaLaTeX.
- hhgym-euclid braucht LuaLaTeX sowie tkz-euclide und tkz-elements ab Version 6.00c
  (Oktober 2026), also ein aktuelles TeX Live.
- hhgym-analysis braucht LuaLaTeX, tkz-tab und tkz-fn ab Version 1.02c (November 2026).
- Dokumentationen: Klasse `tkz-doc` und `hhgym-doc` (in diesem Repository).

## Lizenz

Autor: Heinrich-Hertz-Gymnasium Berlin. Idee und Entwicklung: Marcel Pietschmann
und Peter Kreißig.

Alle Pakete stehen unter der LaTeX Project Public License, Version 1.3c oder
(nach Wahl) einer späteren Version: <https://www.latex-project.org/lppl.txt>.
Siehe [LICENSE](LICENSE). Kartendaten in hhgym-map stammen aus Natural Earth
(gemeinfrei), Höhen aus ETOPO (NOAA, gemeinfrei), Klimaklassen aus Rubel u. a.
(2017), die Plattengrenzen aus pst-geo (LPPL). Die historischen Grenzen
stammen aus Cliopatria (`hhgym-map/hhgym-map-data-clio*.lua`, CC BY 4.0, Seshat
Global History Databank; bei Verwendung bitte als Quelle nennen) und aus
OpenHistoricalMap (`hhgym-map/hhgym-map-data-ohm*.lua`, gemeinfrei, CC0). Die
feinen Höhenraster in hhgym-map stammen aus Copernicus GLO-90 (Hinweis in
[hhgym-map/README.md](hhgym-map/README.md)), die groben aus gemeinfreien Quellen.
