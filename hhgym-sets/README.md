# hhgym-sets 0.12

Mengendiagramme mit TikZ. Einen Bereich beschreibt ein Mengenausdruck wie
`(A \cap B) \setminus C`; das Paket berechnet seinen genauen Rand. Eigenständige
Neuentwicklung, angeregt durch pst-venn und venndiagram.

- Umgebung `setsscene` mit einem, zwei oder drei Kreisen oder frei angeordneten
  Kreisen (Teilmengen, disjunkte Mengen), Grundmenge, Namen und Farben.
- Bereiche: `\setsFill` (Farbe, Muster, Verlauf), `\setsDraw` (Rand),
  `\setsLabel` (Text an der freiesten Stelle), `\setsCoordinate`.
- Ausdrücke in LaTeX (`\cap`, `\cup`, `\setminus`, `\triangle`, `\overline{A}`),
  in Wörtern (`A and not B`) oder mit Zeichen (`A ∩ B`).
- Anzahlen: `\setsCounts{all=28, M=15, P=12, M \cap P=5}` ergänzt alle übrigen
  und meldet Widersprüche; `\setsValue`, `\setsRawValue`, `\setsStore` geben
  Werte im Text aus.
- Elemente: `\setsElements{A={1,2,3}, B={2,4}}` sortiert sie in die Bereiche;
  `\setsMembers{A \cap B}` schreibt sie als Menge.
- Bibliothek `euler`: `\setsShape` gibt einer Menge jede geschlossene Form
  (beliebiger TikZ-Pfad oder zufällige Freiform); `\setsNumbers{7, -3, 1/2,
  sqrt(2)}` sortiert Zahlen in ℕ, ℤ, ℚ, ℝ, ℂ, ℍ ein, auch in
  ℤ⁺, ℤ⁻, ℚ⁺ (Bruchzahlen), ℚ⁻, ℝ⁺, ℝ⁻; `subsets` beschriftet Teilmengen; `proportional` findet Kreise
  oder Ellipsen mit passenden Flächen, `empty` die Lage; `\setsArea`.
- Bibliothek `many`: Venn-Diagramme mit vier bis sieben Mengen als Ellipsen, nach
  Venn oder Edwards, aus sechs Dreiecken, mit Sinuskurven oder drehsymmetrisch
  (`layout=`); kleine Bereiche werden mit einer Linie von außen beschriftet.
- Bibliothek `logic`: lädt das Paket `hhgym-logic`; `\setsTruthTable`, `\setsKarnaugh`,
  `\setsSimplify`, `\setsNormalForm`, `\setsFormula` und `\setsIfEquivalent` sind andere
  Namen für dessen Befehle; `\setsOverview` zeigt Term, Tabelle,
  Tafel und Venn-Diagramm in gleichen Farben, `\setsLaw` Gesetze wie De Morgan als
  Bildpaar, `\setsSyllogism` prüft Schlüsse; `layout=carroll` zeichnet
  Carroll-Diagramme für zwei bis fünf Mengen.
- Bibliothek `relations`: `\setsProduct` (Gitter, Rechteck aus Intervallen), `\setsRelation`
  (Graph, Pfeilbild, Matrix, Gitter; Hüllen, Äquivalenzklassen), `\setsMapping` (Verkettung,
  Umkehrung), `\setsHasse`, `\setsPowerset`, `\setsInterval` (Schnitt, Vereinigung usw. auf
  der Zahlengeraden); `check=` prüft Eigenschaften wie transitiv oder injektiv und zeigt,
  woran es scheitert; dazu Mengen, Klassen und Intervalle als Text.
- Bibliothek `plane`: Mengen als Lösungsmengen von Ungleichungen und Gleichungen in der Ebene
  (`\setsPlane`, `plane=` in `setsscene`), Ränder durchgezogen oder gestrichelt, je nachdem ob
  sie dazugehören; `\setsPoints` und `\setsIfPoint` prüfen Punkte.
- Bibliothek `divisors`: `\setsFactors` zeigt Primfaktoren, Teiler oder Vielfache im
  Venn-Diagramm mit ggT und kgV; `\setsDivisors`, `\setsPrimes`, `\setsMultiples` schreiben die
  Mengen in Klammern, `\setsGcd`, `\setsLcm`, `\setsFactorization` die Werte.
- Bibliothek `counting`: `\setsInclusion` zeigt die Siebformel Schritt für Schritt,
  `\setsTally`, wie oft jeder Bereich gezählt ist.
- Bibliothek `infinite`: `\setsHotel` zeichnet Hilberts Hotel mit einem, mehreren oder
  unendlich vielen neuen Gästen und Bussen, `\setsEnumerate` zählt ℤ, ℕ×ℕ, die Brüche oder
  Terme ab, `\setsDiagonal` und `\setsCantor` zeigen Cantors Diagonalverfahren;
  `\setsNth` und `\setsIndex` schreiben Elemente und Plätze.
- Bibliothek `upset`: `\setsUpset` vergleicht viele Mengen, jeder Schnitt ist eine Säule; Daten
  als Anzahlen, Elemente oder Umfrage aus einer CSV-Datei, sortiert, gefiltert, hervorgehoben;
  `\setsUpsetValue` schreibt Anzahlen und Anteile.
- Bibliothek `spheres`: `\setsSpheres` zeichnet Mengen als Kugeln im Raum, vier Kugeln mit
  allen 16 Bereichen; Teilkörper zu einem Ausdruck, durchscheinend, aufgeschnitten (`cut=`)
  oder auseinandergezogen (`explode=`); `section=` in `setsscene` zeigt ebene Schnitte.
- Bibliothek `worksheet`: `\setsTask` schreibt Zufallsaufgaben aus 24 Typen (Bereiche färben,
  Umfragen, Zahlenbereiche, Gesetze, Relationen, Abbildungen, Intervalle ...) mit Bild,
  `\setsSolution` die Lösung mit Begründung, `\setsSheet` ein ganzes Blatt; `\setsMatch`
  lässt Bilder zuordnen, `\setsBlank` setzt Lücken. `\hhgymset{solutions=true}` zeigt alle Lösungen.
- Bibliothek `animation`: `\setsFrames` zeigt Bildfolgen, `\setsAnimate` macht daraus eine
  Animation im PDF, `\setsStep` baut Lösungen Schritt für Schritt auf.
- Bibliothek `venndiagram`: Umgebungen, Befehle und Optionen des gleichnamigen
  Pakets; alte Dokumente laufen mit `\usepackage[venndiagram]{hhgym-sets}` weiter.
- `\setsExpr` setzt Ausdrücke als Formel, `\setsset` ändert Vorgaben.

```latex
\usepackage{hhgym-sets}
\begin{setsscene}[sets={A,B,C}, universe=$\Omega$]
  \setsFill[blue!30]{(A \cap B) \setminus C}
  \setsLabel{A \cap B \cap C}{$x$}
\end{setsscene}
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Jeder Befehl
speichert sein Ergebnis in `\jobname-sets<n>.tex`; danach reicht auch `pdflatex`
ohne `-shell-escape`. Braucht `hhgym-base`, die Bibliotheken `logic` und
`worksheet` auch `hhgym-logic`, `animation` das Paket animate.

Doku: `hhgym-sets-doc-de.pdf` (deutsch) und `hhgym-sets-doc-en.pdf` (englisch)
mit gemeinsamem Inhalt in `hhgym-sets-doc-body.tex`, `hhgym-sets-doc-euler.tex`, `hhgym-sets-doc-many.tex`,
`hhgym-sets-doc-logic.tex`, `hhgym-sets-doc-relations.tex`, `hhgym-sets-doc-plane.tex`, `hhgym-sets-doc-spheres.tex` und `hhgym-sets-doc-worksheet.tex`. Der Abschnitt „Umstieg von
venndiagram“ übersetzt alle Befehle dieses Pakets.

Lizenz: LPPL 1.3c oder später.
