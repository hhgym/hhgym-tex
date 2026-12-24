# tikz-stochastics 0.3

Schulstochastik mit LaTeX und TikZ. Ein Zufallsexperiment wird einmal angegeben; daraus
entstehen Baumdiagramm, umgekehrter Baum, Vierfeldertafel, Einheitsquadrat und Doppelbaum.
Eigenständige Neuentwicklung, angeregt durch tkz-bernoulli, mptrees und pst-func.

- `\stochModel`: Wahrscheinlichkeiten und Häufigkeiten in beliebiger Kombination, auch
  bedingt (`P(T|K)=95\%`), Zerlegungen, Unabhängigkeit; Urnen mit und ohne Zurücklegen,
  Würfe, Bernoulli-Ketten (auch mit Buchstaben), freie Bäume. Fehlende Werte werden mit
  exakten Brüchen berechnet, Widersprüche gemeldet.
- `\stochTree`: Bäume in vier Richtungen, mit Pfaden, Produkten und Häufigkeiten,
  hervorgehobenen Ereignissen, verkürzt auf die günstigen Pfade; `reversed` kehrt den Baum
  um, `lattice` zeichnet den verkürzten Binomialbaum.
- `\stochTable`: Vierfeldertafel und größere Tafeln mit Wahrscheinlichkeiten,
  Häufigkeiten, Zeilen- und Spaltenanteilen.
- `\stochSquare`, `\stochDoubleTree`: Einheitsquadrat und Doppelbaum;
  `\stochOverview{tree,table,reversed}` setzt Bilder nebeneinander.
- `\stochValue`, `\stochFormula`, `\stochIndependence`, `\stochIfIndependent`: Werte und
  ganze Rechnungen im Text (Pfadregeln, totale Wahrscheinlichkeit, Satz von Bayes).
- Bibliothek `distributions`: Zufallsgrößen (`\stochVariable`) aus 13 Verteilungen, eigenen
  Tabellen, eigenen Dichten oder einem Experiment (Augensumme, Gewinn); `\stochPlot` zeichnet
  Säulen, Histogramm, Dichte und kumulierte Verteilung mit Bereichen, σ-Umgebungen und
  Näherung durch die Normalverteilung; Tabellen (`\stochDistributionTable`,
  `\stochBinomialTable`, `\stochNormalTable`, `\stochQuantileTable`); `\stochTrials`
  (dreimal mindestens); Werte wie `P(15<=X<=25)`, `E(X)`, `quantile(X,0.95)` mit Rechnung.
- Bibliothek `inference`: Tests (`\stochHypothesis`) mit Ablehnungsbereich, Fehlern 1. und
  2. Art, p-Wert und Entscheidungsregel; Binomial-, Alternativ-, Gauß-, t- und χ²-Test;
  `\stochTest` zeichnet beide Verteilungen, `\stochPowerCurve` Güte und
  Operationscharakteristik, `\stochErrorTable` die Fehlertabelle; Prognose- und
  Konfidenzintervalle (`\stochPrognosis`, `\stochFunnel`, `\stochConfidence`,
  `\stochConfidenceEllipse`), Stichprobenumfang (`\stochSampleSize`), alle Rechnungen im Text.
- Schreibweise `P_B(A)` oder `P(A|B)`, Brüche, Dezimalzahlen oder Prozente; Lücken für
  Aufgaben (`gaps`) mit Lösungen.

```latex
\usepackage{tikz-stochastics}
\stochModel{test}{P(K)=1\%, P(T|K)=95\%, P(T|\overline{K})=10\%}
\stochTree[highlight=T] \stochTree[reversed]
$\stochFormula[bayes]{P(K|T)}$
```

```latex
\usepackage[distributions]{tikz-stochastics}
\stochVariable{X}{binomial={n=50,p=0.4}}
\stochPlot[mark={15..25}, sigma={1,2}, legend]
$\stochFormula{P(15<=X<=25)}$
```

```latex
\usepackage[inference]{tikz-stochastics}
\stochHypothesis{T}{n=100, p0=0.5, p1=0.6, alpha=0.05, observed=57}
\stochTest  \stochTestText{rule}  $\stochTestFormula{beta}$
\stochConfidence[n=100, k=42]
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`; danach reicht auch
`pdflatex` ohne `-shell-escape`. Braucht `hhgym-base`;
die Bibliotheken `distributions` und `inference` laden pgfplots.

Doku: `tikz-stochastics-doc-de.pdf` (deutsch) und `tikz-stochastics-doc-en.pdf` (englisch)
mit gemeinsamem Inhalt in `tikz-stochastics-doc-body.tex`.

Lizenz: LPPL 1.3c oder später.
