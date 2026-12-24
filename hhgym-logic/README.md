# hhgym-logic 0.8

Aussagenlogik mit LaTeX und TikZ. Aus einem Ausdruck wie `(A \lor B) \to C` entstehen
Wahrheitstabelle, kürzeste Form, Normalformen und Karnaugh-Tafel. Eigenständige
Neuentwicklung, angeregt durch truthtable und boolalg.

- Ausdrücke in LaTeX (`\land`, `\lor`, `\neg`, `\to`), in Wörtern (`A nand not B`) oder mit
  Zeichen (`!A & B | C`); mit `implicit` auch `AB + A'C`. Neben und, oder, nicht gibt es
  NAND, NOR, XOR, XNOR, Folgerung und Äquivalenz.
- `\logicTruthTable`: Wahrheitstabelle mit Teilausdrücken (`steps`), Zeilennummern
  (`index`), kürzester Form (`simplified`), hervorgehobenen Zeilen und Spalten
  (`highlight`), Linien von booktabs (`rules=booktabs`) oder gesetzt mit tabularray
  (`table=tblr`).
- `\logicStoreTable{\zeilen}{...}` speichert nur die Tabellenzeilen für eigene Tabellen
  mit `tblr`, `tabular` oder `longtable`.
- `\logicSimplify`, `\logicNormalForm`, `\logicFormula`: Terme.
- `\logicNormalForm[steps]` wandelt Schritt für Schritt in die disjunktive oder konjunktive
  Normalform um und nennt zu jedem Schritt das Gesetz; `\logicSimplify[steps]` zeigt den Weg
  zur kürzesten Form.
- `\logicIfEquivalent`, `\logicIfFollows`, `\logicIfTautology`, `\logicClassify`,
  `\logicCounterexample`, `\logicValue`: Aussagen prüfen.
- `\logicOverview`: Term, Tabelle und Tafel nebeneinander in gleichen Farben.
- Bibliothek `karnaugh`: `\logicKarnaugh` für bis zu sechs Variablen mit berechneten oder
  eigenen Blöcken; `\logicPrimeTable` und `\logicCoverTable` zeigen das Verfahren von Quine
  und McCluskey als Tabellen.
- Bibliothek `gates`: `\logicCircuit` zeichnet das Schaltnetz zu einem Ausdruck, mit Gattern
  nach IEC oder in US-Form, auch nur aus NAND oder NOR und mit eingefärbten Signalen;
  `\logicHalfAdder`, `\logicFullAdder`, `\logicGate`.
- Bibliothek `proofs`: `\logicSteps` prüft eigene Umformungen und nennt das Gesetz,
  `\logicTableau` zeichnet Wahrheitsbäume, `\logicResolution` und `\logicResolutionTree`
  zeigen eine Widerlegung, `\logicProof` setzt natürliches Schließen nach Fitch und prüft
  jede Zeile, auch indirekte Beweise, Widerspruchsbeweise und Beweise mit Quantoren.
- Bibliothek `diagrams`: `\logicSyntaxTree`, `\logicDecisionTree` und
  `\logicDecisionDiagram` (reduziertes Entscheidungsdiagramm, auch mit der günstigsten
  Reihenfolge der Variablen).
- Bibliothek `predicates`: `\logicMatrix` zeichnet zu einer Aussage wie
  `\forall s \exists k: H(s,k)` eine Matrix mit möglichst wenigen Feldern, mit Beschreibung
  und als Arbeitsblatt; bei drei Variablen wie `G(s,k,g)` stehen die Matrizen nebeneinander
  oder räumlich übereinander, bei vier als Matrix aus Matrizen; `\logicNegation` verneint Quantoren Schritt für Schritt,
  `\logicIfHolds` wertet über einem endlichen Bereich aus, `\logicCountermodel` sucht zu falschen
  Schlüssen ein kleinstes Gegenbeispiel; auch `\exists!` für genau ein.
- Bibliothek `sentences`: `\logicSentence` schreibt eine Aussage als deutschen oder englischen
  Satz, `\logicMathProof` setzt direkte, indirekte und Widerspruchsbeweise in Sätzen.
- Bibliothek `worksheet`: `\logicTask`, `\logicSolution` und `\logicSheet` schreiben
  Zufallsaufgaben aus 22 Typen mit Lösungen, darunter Übersetzen und Logikrätsel, `\logicMatch` Bilder zum Zuordnen,
  `\logicRandom` zufällige Terme. Lückentabellen: `\logicTruthTable[gaps]`.
- Bibliothek `animation`: `\logicFrames`, `\logicAnimate` und `\logicSlides` (beamer) zeigen
  Wahrheitsbäume, Beweise, Quine-McCluskey, Signale und mehr Schritt für Schritt.

```latex
\usepackage{booktabs}
\usepackage[karnaugh]{hhgym-logic}
\logicTruthTable[rules=booktabs, steps]{(A \lor B) \to C}
\logicKarnaugh{(A \land B) \lor \neg C}
```

Venn-Diagramme zu Aussagen, Gesetze im Bild und Syllogismen zeichnet `hhgym-sets` mit der
Bibliothek `logic`, die dieses Paket lädt.

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`; danach reicht auch
`pdflatex` ohne `-shell-escape`. Braucht `hhgym-base`; `booktabs`, `longtable` und
`tabularray` lädt man bei Bedarf selbst; `animation` lädt `animate`.

Doku: `hhgym-logic-doc-de.pdf` (deutsch) und `hhgym-logic-doc-en.pdf` (englisch) mit
gemeinsamem Inhalt in `hhgym-logic-doc-body.tex`.

Lizenz: LPPL 1.3c oder später.
