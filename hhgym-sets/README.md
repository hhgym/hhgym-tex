# hhgym-sets

**Mengen im Bild: Ein Ausdruck genügt, und der richtige Bereich wird gefüllt.**

In einem Mengendiagramm hat jeder Bereich eine Beschreibung, zum Beispiel `(A
\textbackslash cap B) \textbackslash setminus C`. Genau diese Beschreibung
nimmt hhgym-sets als Eingabe. Das Paket berechnet den Rand des Bereichs und
füllt, umrandet, schraffiert oder beschriftet ihn. Für jeden Bereich genügt
derselbe Befehl.

Das Paket rechnet auch mit. Aus einigen Anzahlen ergänzt es die übrigen und
meldet Widersprüche. Elemente sortiert es selbst in den richtigen Bereich ein.
Ergebnisse wie |A ∪ B| oder die Elemente einer Schnittmenge lassen sich im
Text abrufen.

Der Kern zeichnet Diagramme mit bis zu drei Kreisen. Die Bibliotheken reichen
weit darüber hinaus: Venn-Diagramme mit bis zu sieben Mengen, flächentreue
Diagramme, Relationen und Abbildungen, Punktmengen in der Ebene, Teiler und
Primfaktoren, die Siebformel, Hilberts Hotel, dazu Arbeitsblätter und
Animationen.

## Dokumentation

- Deutsch: [hhgym-sets-doc-de.pdf](hhgym-sets-doc-de.pdf)
- English: [hhgym-sets-doc-en.pdf](hhgym-sets-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-sets}
\usepackage[euler,many]{hhgym-sets}   % oder gleich mit Bibliotheken
\hhgymuselibrary{sets}{venndiagram}   % oder später in der Präambel
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Ergebnisse
werden zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`.

## Bibliotheken

| Bibliothek | Inhalt |
|---|---|
| `euler` | beliebige Formen, Zahlenbereiche, flächentreue Diagramme |
| `many` | Venn-Diagramme mit vier bis sieben Mengen |
| `logic` | Wahrheitstabellen, Gesetze im Bild, Syllogismen (lädt hhgym-logic) |
| `relations` | Produkte, Relationen, Abbildungen, Potenzmenge, Intervalle |
| `plane` | Punktmengen aus Ungleichungen |
| `divisors` | Teilermengen, ggT und kgV |
| `counting` | Siebformel Schritt für Schritt |
| `infinite` | Hilberts Hotel, Abzählen, Cantors Verfahren |
| `upset` | UpSet-Diagramme |
| `spheres` | Venn-Diagramme aus Kugeln |
| `worksheet` | Aufgaben mit Zufallswerten und Lösungen |
| `animation` | Schritt für Schritt, Filmstreifen |
| `venndiagram` | Befehle des gleichnamigen Pakets |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |
| amsmath | Text in Ausdrücken |
| [hhgym-logic](../hhgym-logic/) | nur für die Bibliothek `logic` |
| animate | für die Bibliothek `animation` |

## Rechenmodule

Reines Lua, geladen mit `require("hhgym-sets-calc-…")`:

| Datei | Inhalt |
|---|---|
| `hhgym-sets-calc-euler.lua` | Flächentreue Euler-Diagramme: Kreise oder Ellipsen zu gegebenen Anzahlen oder nur zur gewünschten Lage, erreichte Flächen und Abweichung |
| `hhgym-sets-calc-infinite.lua` | Unendliche Mengen: Wege durch das Gitter, n-tes Element und Platz in ℤ, ℕ×ℕ, ℚ oder den Werten eines Terms, Hilberts Hotel, Ziffern für das Diagonalverfahren |
| `hhgym-sets-calc-numbersets.lua` | Zahlen (auch in LaTeX) den Bereichen ℕ, ℤ, ℚ, ℝ, ℂ, ℍ zuordnen |
| `hhgym-sets-calc-relations.lua` | Relationen aus Paaren oder Regeln lesen, Eigenschaften, Hüllen, Äquivalenzklassen, Abbildungen (injektiv, surjektiv), Verkettung, Hasse-Diagramm; Intervalle lesen und nach Mengenausdrücken verknüpfen |
| `hhgym-sets-calc-sets.lua` | Mengen: unvollständige Anzahlen ergänzen und Widersprüche finden, Elemente einsortieren (Ausdrücke aus `hhgym-cas-expr.lua`) |
| `hhgym-sets-calc-spheres.lua` | Körper aus Kugeln (Schnitt, Vereinigung, Differenz): vorderste Fläche je Sehstrahl, sichtbare Kanten und Umrisse, Schnittebene, Volumen und Schwerpunkte der Teile |
| `hhgym-sets-calc-upset.lua` | Schnittgrößen vieler Mengen aus Anzahlen, Elementen oder CSV-Umfragen, sortieren und filtern |
| `hhgym-sets-calc-venn.lua` | Kurven für Venn-Diagramme mit drei bis sieben Mengen (Ellipsen, Venn, Edwards, Dreiecke, Sinuskurven, drehsymmetrisch, Carroll) |

## Herkunft und Lizenz

Neuentwicklung. Vorbilder sind venndiagram (TikZ) und pst-venn (PSTricks), für
Euler-Diagramme eulerr und eulerAPE, für UpSet-Diagramme die Arbeit von Lex
und anderen. Fremder Code wurde nicht übernommen.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
