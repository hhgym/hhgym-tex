# hhgym-numerics

**Numerische Verfahren Schritt für Schritt: im Bild, als Tabelle und als Rechenweg.**

hhgym-numerics zeigt, wie numerische Verfahren arbeiten. Man gibt die Funktion,
das Verfahren und den Startwert einmal an. Daraus entstehen ein Bild mit allen
Tangenten oder Intervallen, eine Tabelle der Näherungen und der ausgeschriebene
Rechenweg.

Der Kern behandelt Nullstellen: Bisektion, Newton-, Halley- und
Sekantenverfahren, Regula falsi, Illinois und Brent, dazu das Horner-Schema und
alle Nullstellen eines Polynoms zugleich. Ableitungen bestimmt das Paket selbst.
Tabellen und Rechenwege gibt es auch mit Lücken und mit Lösungen in Rot, Bilder
auch schrittweise und für den Schwarzweißdruck.

Bibliotheken ergänzen Fixpunkte und Konvergenz, den euklidischen Algorithmus mit
Kettenbrüchen, Riemann-Summen und Integrale, Kurven durch Punkte,
Bézierkurven, numerische Ableitungen und Rundungsfehler, Differentialgleichungen,
Gleichungssysteme und Determinanten, orthogonale Funktionen, Ausgleichsrechnung und
Optimierung, Taylor-Polynome und schnelle Fourier-Transformation, Wärmeleitung,
Kurven und Flächen zum Gestalten sowie Schritte, Folien und Filme.

## Dokumentation

- Deutsch: [hhgym-numerics-doc-de.pdf](hhgym-numerics-doc-de.pdf)
- English: [hhgym-numerics-doc-en.pdf](hhgym-numerics-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-numerics}

\numMethod{A}{newton, f=x^2-2, start=2, steps=3}
\numPlot[zoom]{A}
\numTable[correct]{A}
\numSteps{A}
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`.

## Befehle

| Befehl | Inhalt |
|---|---|
| `\numMethod` | ein Verfahren mit Funktion und Startwerten speichern |
| `\numPlot` | Graph mit Tangenten, Sekanten oder Intervallen, mit Lupe |
| `\numTable` | Näherungen als Tabelle |
| `\numSteps`, `\numFormula` | Rechenweg und Formel |
| `\numValue`, `\numRawValue`, `\numStore` | einzelne Werte |
| `\numCompare`, `\numComparePlot` | Verfahren vergleichen, als Tabelle und als Diagramm |
| `\numSearch` | Startintervalle mit einer Wertetabelle suchen |
| `\numHorner` | Horner-Schema, Nullstellen abspalten |
| `\numRootsPlot`, `\numRootsTable` | alle Nullstellen eines Polynoms zugleich, auch komplexe |
| `\numGap`, `\numSolution`, `\numset` | Lücken, Lösungen, Voreinstellungen |

## Bibliotheken

Laden mit `\usepackage[iteration,euclidean,integration,interpolation,bezier,errors,ode,linear,determinants,orthogonal,optimize,functions,pde,freeform,animation]{hhgym-numerics}` oder
`\hhgymuselibrary{numerics}{iteration,euclidean,integration,interpolation,bezier,errors,ode,linear,determinants,orthogonal,optimize,functions,pde,freeform,animation}`.

| Bibliothek | Befehle | Inhalt |
|---|---|---|
| `iteration` | `\numCobweb`, `\numBanach`, `\numOrder`, `\numAitken`, `\numBasins`, `\numSystemPlot`, `\numSystemTable`, `\numSystemSteps` | Spinnwebdiagramm, Fixpunktsatz von Banach, Konvergenzordnung, Beschleunigung, Einzugsbereiche, Newton-Verfahren mit zwei Variablen |
| `euclidean` | `\numEuclid`, `\numEuclidSquares`, `\numEuclidTable`, `\numEuclidSubtract`, `\numEuclidCount`, `\numEuclidMap`, `\numEuclidValue`, `\numContinuedFraction`, `\numConvergents` | euklidischer Algorithmus, Vielfachsumme, Zahl der Schritte, Kettenbrüche und Näherungsbrüche |
| `integration` | `\numIntegral`, `\numIntegralRefine`, `\numIntegralTable`, `\numIntegralSteps`, `\numIntegralFormula`, `\numIntegralLimit`, `\numIntegralBound`, `\numIntegralCompare`, `\numIntegralComparePlot`, `\numRomberg`, `\numImproper`, `\numImproperPlot`, `\numDoubleIntegral` | Riemann-Summen, Ober-, Unter- und Mittelsumme, Trapez- und Simpsonregel, Fehlerschranken, Romberg, Gauß, Monte Carlo, uneigentliche und doppelte Integrale |
| `interpolation` | `\numInterpolation`, `\numInterpolationBasis`, `\numInterpolationTerm`, `\numInterpolationSteps`, `\numInterpolationErrorPlot`, `\numInterpolationCompare`, `\numInterpolationComparePlot`, `\numDividedDifferences`, `\numNeville`, `\numSplineTable`, `\numChebyshev`, `\numSplineCurve`, `\numBilinear`, `\numBilinearSteps` | Polynome und Splines durch Punkte, Runge-Phänomen, Tschebyscheff-Stellen, trigonometrische und bilineare Interpolation |
| `bezier` | `\numBezierPolygon`, `\numBezierConstruction`, `\numBezierInterpolant`, `\numBezierSplit`, `\numBezierElevate`, `\numBezierHodograph`, `\numBezierBasis` | Bézier- und B-Spline-Kurven |
| `errors` | `\numDerivative`, `\numDerivativeSteps`, `\numDerivativeTable`, `\numDerivativePlot`, `\numRichardson`, `\numDualTable`, `\numFloatLine`, `\numFloatBits`, `\numRoundingTable`, `\numCancellation`, `\numSumTable`, `\numPropagation`, `\numPropagationSteps`, `\numIntervalTable`, `\numIntervalPlot` | Numerische Ableitungen, Gleitkommazahlen, Rundungsfehler, Fehlerfortpflanzung, Intervallrechnung |
| `ode` | `\numField`, `\numOde`, `\numOdeTable`, `\numOdeSteps`, `\numOdeFormula`, `\numOdeCompare`, `\numOdeComparePlot`, `\numPhase`, `\numPhaseTime`, `\numEnergy`, `\numOdeAdaptive`, `\numStability`, `\numShooting`, `\numShootingTable` | Differentialgleichungen, Systeme, Schrittweite, Stabilität, Randwertaufgaben |
| `linear` | `\numGauss`, `\numLU`, `\numCholesky`, `\numQR`, `\numQRPlot`, `\numQRIteration`, `\numLinear`, `\numLinearTable`, `\numLinearSteps`, `\numLinearComparePlot`, `\numConditionPlot`, `\numPowerPlot`, `\numPowerTable` | Lineare Gleichungssysteme, Zerlegungen, Näherungsverfahren, Kondition, Eigenwerte |
| `determinants` | `\numDeterminant`, `\numSarrus`, `\numMinor`, `\numLeibnizTable`, `\numDetArea`, `\numDetVolume`, `\numDetRule`, `\numCramer`, `\numInverse`, `\numDetCost`, `\numDetCostPlot` | Determinanten berechnen und veranschaulichen, Cramersche Regel, inverse Matrix |
| `orthogonal` | `\numGramSchmidt`, `\numGramSchmidtPlot`, `\numProjection`, `\numGramSchmidtLoss`, `\numGramSchmidtFunctions`, `\numBasis`, `\numBasisFormula`, `\numBasisTable`, `\numOrthogonality`, `\numGaussNodes`, `\numExpansion`, `\numExpansionTable`, `\numExpansionCompare`, `\numHarmonic`, `\numZernike` | Gram-Schmidt-Verfahren, orthogonale Funktionensysteme, beste Näherung |
| `optimize` | `\numFit`, `\numFitSteps`, `\numFitTable`, `\numFitIterations`, `\numExtremum`, `\numExtremumTable`, `\numDescent`, `\numDescentTable`, `\numFeasible`, `\numSimplex` | Ausgleichsrechnung, Extremstellen, lineare Optimierung |
| `functions` | `\numTaylor`, `\numTaylorSteps`, `\numPade`, `\numApproximation`, `\numApproximationTable`, `\numCordic`, `\numCordicTable`, `\numConstantTable`, `\numConstantPlot`, `\numConstantFormula`, `\numPowerSteps`, `\numRandom`, `\numRandomPlot`, `\numButterfly`, `\numFourierTable`, `\numFourierCost` | Taylor, CORDIC, π und e, schnelles Potenzieren, Zufallszahlen, FFT |
| `pde` | `\numHeat`, `\numHeatMap`, `\numHeatTable`, `\numStencil`, `\numPlate`, `\numPlateTable`, `\numHatFunctions`, `\numFem`, `\numFemSystem` | Wärmeleitung, Temperatur auf einer Platte, finite Elemente |
| `freeform` | `\numShape`, `\numShapeTable`, `\numShapeCode`, `\numHermiteBasis`, `\numSubdivision`, `\numTransition`, `\numSmoothing`, `\numSurface` | Kurven und Flächen zum Gestalten |
| `animation` | `\numStages`, `\numPlay`, `\numSlides`, `\numFilm`, `\numFrames`, `\numAnimate` | Schritte, Folien und Filme |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |
| amsmath | Formeln |
| [hhgym-curves](../hhgym-curves/) | zeichnet die Kurven der Bibliothek `bezier`, wird von ihr geladen |

## Herkunft und Lizenz

Neuentwicklung. Fremder Code wurde nicht übernommen.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
