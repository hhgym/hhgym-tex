# hhgym-euclid

**Schulgeometrie: vom Dreieck aus den Angaben der Aufgabe bis zum Einheitskreis.**

Eine Geometrieaufgabe nennt drei Größen, etwa zwei Seiten und einen Winkel.
hhgym-euclid nimmt sie so entgegen und zeichnet das Dreieck, auf Wunsch auch
die Konstruktion mit Zirkel und Lineal, Schritt für Schritt und mit
Beschreibung in Worten. Höhen, Seitenhalbierende, Winkelhalbierende,
Mittelsenkrechten, Lote und Parallelen sind je ein Befehl; dazu kommen Winkel
an Geraden und Parallelen und die Beweisfiguren zur Winkelsumme.

Alle Punkte haben feste Namen. Jede Figur lässt sich deshalb mit tkz-euclide
oder TikZ weiterzeichnen und beschriften. `show points` zeigt alle Punkte mit
Namen, `paper` legt Karo-, Punkt- oder Millimeterpapier unter die Figur, `blanks` macht aus den Beschriftungen Lücken zum Ausfüllen,
`show code` zeigt den tkz-elements- und tkz-euclide-Code der Figur.

## Dokumentation

- Deutsch: [hhgym-euclid-doc-de.pdf](hhgym-euclid-doc-de.pdf)
- English: [hhgym-euclid-doc-en.pdf](hhgym-euclid-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-euclid}
\usepackage[constructions,loci,trig,surveying,intercept,pythagoras,circles,centers,polygons,mappings,classics,space,animation]{hhgym-euclid}   % oder gleich mit Bibliotheken
\hhgymuselibrary{euclid}{trig}       % oder später in der Präambel

\begin{euclidscene}
  \euclidTriangle[a=3, b=4, c=5, values]{A,B,C}
  \euclidAltitude[foot]{C,A,B}
\end{euclidscene}
```

Übersetzen: nur mit `lualatex`.

## Bibliotheken

| Bibliothek | Inhalt |
|---|---|
| `constructions` | Grundkonstruktionen mit Zirkel und Lineal Schritt für Schritt (Strecke und Winkel halbieren, Lot, Senkrechte, Parallele, Strecke und Winkel übertragen, 60°, Kreismittelpunkt), Vierecke aus Angaben konstruieren, Beschreibung in Worten, Kongruenzsätze mit Gegenbeispielen |
| `loci` | Ortslinien (gleicher Abstand zu Punkten, Geraden, Strecken und Kreisen, Parabel), Gebiete und Schnittpunkte aus eigenen Bedingungen wie `A<3` oder `A<B` |
| `trig` | Einheitskreis mit sin, cos, tan, cot, sec, csc, verknüpfte Graphen, Bogenmaß, besondere Winkel, Symmetrien, Gleichungen, Wirkung von a, b, c, d; Additionstheoreme, doppelter und halber Winkel, Summe in Produkt, rechtwinkliges Dreieck, Sinussatz, Kosinussatz, Flächenformel, Dreiecke schrittweise berechnen |
| `surveying` | Vermessung: Turmhöhe, Fluss und See, Vorwärts- und Rückwärtseinschneiden, unzugängliche Punkte, Steigung in Prozent, Sichtweite bis zum Horizont |
| `intercept` | Strahlensätze (V- und X-Figur, Umkehrung, Gegenbeispiel, beliebig viele Strahlen und Parallelen), zentrische Streckung, ähnliche Dreiecke, Mittelparallele, Strecken teilen, goldener Schnitt; Anwendungen: Baumhöhe, Försterdreieck, Flussbreite, Daumensprung, Lochkamera |
| `pythagoras` | Satz des Pythagoras (auch mit Halbkreisen und Vielecken), Kathetensatz, Höhensatz, sechs Beweise als Bildfolge, Umkehrung, Möndchen des Hippokrates, Quadratur des Rechtecks, Wurzelschnecke, Tripel, Rechenwege; Anwendungen: Quadrat, Quader, Abstand, Leiter |
| `circles` | Satz des Thales mit Beweis und Umkehrung, Umfangs-, Mittelpunkts- und Sehnentangentenwinkel, Fasskreisbogen, Sehnensatz, Sekantensatz, Sekanten-Tangenten-Satz, Sehnenviereck, Satz des Ptolemäus, Tangentenviereck, Tangenten an einen und zwei Kreise, Potenzgerade, Bezeichnungen am Kreis |
| `centers` | Umkreis, Inkreis, Ankreise, Schwerpunkt und Höhenschnittpunkt mit ihren Linien, Euler-Gerade, Feuerbachkreis mit Berührpunkten, Vergleich von spitz-, recht- und stumpfwinkligem Dreieck, Mitten- und Höhenfußpunktdreieck, Fermat-, Gergonne-, Nagel- und Lemoine-Punkt |
| `polygons` | Vierecke mit Diagonalen, Winkeln und Symmetrien, Haus der Vierecke, Flächenformeln durch Zerlegen und Ergänzen, Kreisfläche aus Sektoren, zusammengesetzte Flächen mit Umfang und Inhalt, Kreisausschnitt, Kreisabschnitt und Kreisring, π nach Archimedes, regelmäßige Vielecke mit Konstruktion von Quadrat, Fünfeck und Sechseck, Spiegelung, Drehung, Punktspiegelung, Verschiebung, Gleitspiegelung, Scherung und ihre Verkettung |
| `mappings` | Mehrere Abbildungen nacheinander mit der Abbildung, die herauskommt (Drehung, Verschiebung, Gleitspiegelung, Drehstreckung, ...), auch nur als Text; Fixpunkte und Fixgeraden; Symmetrieachsen und Drehsymmetrie von Vielecken; Kreisornamente |
| `classics` | Sätze von Ceva, Menelaos, Napoleon, Morley und Varignon, Simson-Gerade, Schmetterlingssatz, Kreis des Apollonios, Dreiteilung des Winkels nach Archimedes, Tangram, Inversion am Kreis, Problem des Apollonios, Satz von Pappos, Heronformel mit Beweisen und Rechenweg, kürzester Weg, Satz von Pick mit Spiegelung |
| `space` | Körper: Prinzip von Cavalieri, Begründung der Volumenformeln, Kugel, Körpernetze (auch halb aufgeklappt), Stützdreiecke für Diagonalen, Höhen und Neigungswinkel, Eulerscher Polyedersatz, platonische und duale Körper, Guldinsche Regeln, Dandelin-Kugeln, kürzester Weg auf einem Körper |
| `animation` | fertige Filme (Einheitskreis mit wachsendem Graphen, Thaleskreis, Euler-Gerade, Cavalieri und weitere), eigene Filme und Bildfolgen, alle Schritte nebeneinander oder auf Folien |

## Schwarzweißdruck

`\hhgymset{print=bw}` setzt alle Figuren in Grau und unterscheidet Linien und Flächen durch Strichmuster und
Schraffuren. Nur für dieses Paket: `\euclidset{print=bw}`, für eine Figur: `[print=bw]`.

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| tkz-elements ab 6.00c | rechnet |
| tkz-euclide | zeichnet |
| listings | setzt den gezeigten Code |
| [hhgym-solids](../hhgym-solids/) (mit luadraw), [hhgym-conics](../hhgym-conics/) | nur für die Bibliothek `space` |
| animate | nur für die Bibliothek `animation` |

## Herkunft und Lizenz

Aufbauend auf tkz-euclide und tkz-elements von Alain Matthes. Es gibt kein
PSTricks-Vorbild.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
