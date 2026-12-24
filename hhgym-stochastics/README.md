# hhgym-stochastics 0.11

Schulstochastik mit LaTeX und TikZ. Ein Zufallsexperiment wird einmal angegeben; daraus
entstehen Baumdiagramm, umgekehrter Baum, Vierfeldertafel, Einheitsquadrat und Doppelbaum.
Eigenständige Neuentwicklung, angeregt durch tkz-bernoulli, mptrees, pst-func,
JeuxCartes, pst-poker, luastats und statistics.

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
- Bibliothek `distributions`: Zufallsgrößen (`\stochVariable`) aus 30 Verteilungen (von der
  Bernoulli- bis zur Bose-Einstein- und Vasicek-Verteilung, mit Formelkatalog), eigenen
  Tabellen, eigenen Dichten oder einem Experiment (Augensumme, Gewinn); `\stochPlot` zeichnet
  Säulen, Histogramm, Dichte und kumulierte Verteilung mit Bereichen, σ-Umgebungen und
  Näherung durch die Normalverteilung; Tabellen (`\stochDistributionTable`,
  `\stochBinomialTable`, `\stochNormalTable`, `\stochQuantileTable`); `\stochTrials`
  (dreimal mindestens); Werte wie `P(15<=X<=25)`, `E(X)`, `quantile(X,0.95)` mit Rechnung;
  `\stochProperties` listet Kenngrößen mit Formeln (Erwartungswert, Varianz, Variationskoeffizient,
  Schiefe, Wölbung, Modus, Median, Entropie, momenterzeugende, wahrscheinlichkeitserzeugende und
  charakteristische Funktion).
- Bibliothek `inference`: Tests (`\stochHypothesis`) mit Ablehnungsbereich, Fehlern 1. und
  2. Art, p-Wert und Entscheidungsregel; Binomial-, Alternativ-, Gauß-, t- (auch mit Fehler 2. Art)
  und χ²-Test;
  `\stochTest` zeichnet beide Verteilungen, `\stochPowerCurve` Güte und
  Operationscharakteristik, `\stochErrorTable` die Fehlertabelle; Prognose- und
  Konfidenzintervalle (`\stochPrognosis`, `\stochFunnel`, `\stochConfidence`,
  `\stochConfidenceEllipse`), Stichprobenumfang (`\stochSampleSize`), alle Rechnungen im Text.
- Bibliothek `experiments`: Münzen, Würfel (flach, räumlich, Netz, 4 bis 20 Flächen), Urnen,
  Glücksräder, Spielkarten (Reihe, Fächer, zufällige Hand, kleine Karten im Text),
  Lottoschein, Galtonbrett und Pascalsches Dreieck; Ergebnismengen (`\stochSampleSpace`,
  `\stochOutcomes`) und Abzählverfahren (`\stochCounting`, `\stochCountingTable`,
  `\stochBoxes`) mit beliebig großen Zahlen.
- Bibliothek `simulation`: Gesetz der großen Zahlen, simulierte Zufallsgrößen neben der
  Verteilung, zentraler Grenzwertsatz, Galtonbrett mit vielen Kugeln, viele
  Konfidenzintervalle, Irrfahrt, Monte-Carlo-Methode (π und Flächen), Buffons Nadeln,
  Ziegenproblem, Geburtstagsproblem, Sammelbilder; Zahlen im Text (`\stochSample`,
  `\stochSimValue`); wiederholbar über `seed`.
- Bibliothek `data`: Datensätze (`\stochData`) aus Listen, Anzahlen, Klassen, Wertepaaren oder
  CSV-Dateien; Häufigkeitstabellen, Säulen-, Balken-, Kreis- und Stängel-Blatt-Diagramme,
  flächentreue Histogramme, Summenkurven, Boxplots, Punktdiagramme; Streudiagramme mit
  Ausgleichskurven (linear, Potenzen, exponentiell und mehr) und Korrelation; Kennzahlen und
  Rechnungen im Text (`\stochDataValue`, `\stochDataFormula`).
- Bibliothek `processes`: Markow-Ketten (`\stochChain`) mit Übergangsgraph, Übergangsmatrix
  (spalten- oder zeilenweise), Verteilung nach n Schritten als Tabelle, Diagramm und Baum,
  stationärer Verteilung und Grenzverteilung, absorbierenden Zuständen (Wahrscheinlichkeit
  und mittlere Schrittzahl), Klassen, simulierten Wegen und Rechnungen im Text.
- Bibliothek `joint`: zwei Zufallsgrößen (`\stochJoint`) aus Tabelle, Experiment, unabhängigen
  Verteilungen oder als zweidimensionale Normalverteilung; Tabelle mit Randverteilungen,
  Säulen, Felder, Kreise, Glocke und Höhenlinien; Kovarianz, Korrelation, Unabhängigkeit,
  bedingte Verteilungen; Verteilung von `X+Y` und anderen Ausdrücken (`function`).
- Bibliothek `bayes`: Vermutungen mit jeder Beobachtung ändern (`\stochBelief`): Tabellen,
  Verlauf, Bayes-Faktor, Vorhersage; Dichten für p, λ und μ mit Beta-, Gamma- und Normalverteilung.
- Bibliothek `fit`: Verteilungen an Daten anpassen (19 Verteilungen, Maximum-Likelihood oder
  Momente): Kurve über dem Histogramm, Q-Q-Diagramm mit Band, Vergleichstabelle (AIC, D),
  χ²- und Kolmogorow-Smirnow-Test; die Anpassung als Zufallsgröße weiterverwenden.
- Bibliothek `compare`: Stichproben vergleichen: t-, Welch-, z-, F-Test, verbundene Werte,
  Anteile, Korrelation, Vorzeichen-, Wilcoxon- und Mann-Whitney-Test, Varianzanalyse,
  Kruskal-Wallis; Testbild, Mittelwerte mit Intervallen, Rechentabellen und Rechnungen im Text.
- Bibliothek `time`: Zufallsprozesse in der Zeit: Poisson-Prozess, Warteschlangen (mehrere
  Schalter, begrenzte Plätze), Brownsche Bewegung (mit Drift, geometrisch, Brücke, Schranke).
- Bibliothek `worksheet`: Zufallsaufgaben aus 30 Typen (auch im Abiturstil) mit Bild und ausgeschriebener Lösung
  (`\stochTask`, `\stochSolution`), nummerierte Aufgabenblätter (`\stochSheet`), Bilder und
  Beschreibungen zuordnen (`\stochMatch`), Lücken im Text (`\stochBlank`, `\stochTextGap`).
- Bibliothek `animation`: Bildfolgen und Animationen (`\stochFrames`, `\stochAnimate`,
  `\stochStep`); Bäume und Tafeln Schritt für Schritt mit `reveal`, auch in beamer.
- Schreibweise `P_B(A)` oder `P(A|B)`, Brüche, Dezimalzahlen oder Prozente; Lücken für
  Aufgaben (`gaps`) mit Lösungen.

```latex
\usepackage{hhgym-stochastics}
\stochModel{test}{P(K)=1\%, P(T|K)=95\%, P(T|\overline{K})=10\%}
\stochTree[highlight=T] \stochTree[reversed]
$\stochFormula[bayes]{P(K|T)}$
```

```latex
\usepackage[distributions]{hhgym-stochastics}
\stochVariable{X}{binomial={n=50,p=0.4}}
\stochPlot[mark={15..25}, sigma={1,2}, legend]
$\stochFormula{P(15<=X<=25)}$
```

```latex
\usepackage[inference]{hhgym-stochastics}
\stochHypothesis{T}{n=100, p0=0.5, p1=0.6, alpha=0.05, observed=57}
\stochTest  \stochTestText{rule}  $\stochTestFormula{beta}$
\stochConfidence[n=100, k=42]
```

```latex
\usepackage[experiments]{hhgym-stochastics}
\stochDie[style=3d]{1,3,6} \stochUrn[draw=2]{r=3,b=2} \stochCards[arrangement=fan,random=5]{}
\stochOutcomes[outcomes={1,...,6}, draws=2, show=sum, highlight={sum=7}]
$\stochCounting[n=49, k=6]{formula}$
```

```latex
\usepackage[simulation]{hhgym-stochastics}
\stochLargeNumbers[p=1/6, runs=3, level=0.95]
\stochCentralLimit[uniform=1..6]  \stochMonteCarlo[points=1000]  \stochMonty
```

```latex
\usepackage[data]{hhgym-stochastics}
\stochData{A}{3,2,1,4,2,3,3,5}   \stochData{G}{file=klasse.csv, column=Größe}
\stochFrequencyTable[data=A]  \stochBoxplot[data=G]  $\stochDataFormula[data=A]{mean}$
\stochScatter[file=klasse.csv, x=Größe, y=Masse, fit]
```

```latex
\usepackage[processes]{hhgym-stochastics}
\stochChain{W}{S={S=0.8,R=0.2}, R={S=0.4,R=0.6}, start=S}
\stochChainGraph  \stochChainPlot[limit]  $\stochChainFormula{stationary}$
```

```latex
\usepackage[fit,compare,time]{hhgym-stochastics}
\stochFitPlot[data=G, fit={normal,gamma}]  \stochQQPlot[data=G, fit=normal, band=0.95]
\stochCompareTest[data={A,B}, test=t]  \stochCompareTable[data={A,B,C}]
\stochQueue[arrival=4, service=5, mean]  $\stochTimeFormula[rate=2]{P(N(3)=5)}$
```

```latex
\usepackage[worksheet,animation]{hhgym-stochastics}
\stochSheet[types={urn,bayes,binomial}, seed=3, blanks]{A}
\hhgymset{solutions=true}  \stochSolution{A-1}
\stochTree[P(A)=0.4, P(B|A)=0.7, P(B|\overline{A})=0.2, reveal=beamer]
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`; danach reicht auch
`pdflatex` ohne `-shell-escape`. Braucht `hhgym-base`;
die Bibliotheken `distributions`, `inference`, `simulation`, `data`,
`processes`, `joint`, `bayes`, `fit`, `compare`, `time` und `worksheet` laden pgfplots, `animation` lädt animate.

Doku: `hhgym-stochastics-doc-de.pdf` (deutsch) und `hhgym-stochastics-doc-en.pdf` (englisch)
mit gemeinsamem Inhalt in `hhgym-stochastics-doc-body.tex`.

Lizenz: LPPL 1.3c oder später.
