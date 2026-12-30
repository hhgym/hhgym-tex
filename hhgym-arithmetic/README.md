# hhgym-arithmetic

**Das Paket für die Arithmetik: Zahlen und Rechnen im Bild.**

hhgym-arithmetic ist ein Paket für die Arithmetik. Es zeichnet, wo Zahlen auf
dem Zahlenstrahl liegen und was jede Ziffer wert ist, setzt Rechnungen Schritt
für Schritt und stellt Brüche dar. Man gibt die Zahl oder die Aufgabe an, das
Paket erledigt Teilung, Beschriftung und Rechnung.

Gerechnet wird genau: 0,1 ist ein Zehntel und kein gerundeter Wert, Brüche
bleiben Brüche, und Perioden bekommen ihren Strich. Jedes Bild gibt es
vollständig, mit Lücken, leer und mit Lösungen in Rot, dazu schrittweise und
für den Schwarzweißdruck.

## Dokumentation

- Deutsch: [hhgym-arithmetic-doc-de.pdf](hhgym-arithmetic-doc-de.pdf)
- English: [hhgym-arithmetic-doc-en.pdf](hhgym-arithmetic-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-arithmetic}

\arithNumberLine[to=2, ticks=1/4, mark={A=1.5}]
\arithPlaceValue{30472; 5.08}
\arithRound[equation]{347}{10}
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`.

## Befehle

| Befehl | Inhalt |
|---|---|
| `\arithNumberLine` | Zahlenstrahl mit Marken, Lücken, Sprüngen und Lupe |
| `\arithRoundingLine` | Runden am Zahlenstrahl |
| `\arithPlaceValue` | Stellenwerttafel mit Ziffern, Plättchen, Zahlwörtern |
| `\arithRegroup` | Bündeln und Entbündeln |
| `\arithShift` | mal und durch 10, 100, 1000 |
| `\arithNeighbours` | Vorgänger, Nachfolger, Nachbarzehner |
| `\arithValue`, `\arithRound`, `\arithExpanded`, `\arithWords`, `\arithRoman`, `\arithFromRoman`, `\arithCompare`, `\arithOrder` | Zahlen im Text |

## Bibliotheken

`\usepackage[written,fractions,periodic,proportion,finance,units,mental,patterns,factors,integers,equations,roots,historic,animation,bases,binomial]{hhgym-arithmetic}` lädt sie.

| Bibliothek | Inhalt |
|---|---|
| `written` | schriftliches Rechnen, halbschriftliche Verfahren, Malkreuz, Überschlag: `\arithAdd`, `\arithSubtract`, `\arithMultiply`, `\arithDivide`, `\arithPartial`, `\arithCross`, `\arithEstimate` |
| `fractions` | Brüche darstellen, vergleichen, erweitern, kürzen, mit Brüchen rechnen, Hunderterfeld: `\arithFraction`, `\arithFractionWall`, `\arithFractionCompare`, `\arithFractionExtend`, `\arithFractionReduce`, `\arithExtend`, `\arithReduce`, `\arithHundredField`, `\arithFractionForms`, `\arithFractionCalculate`, `\arithFractionAdd`, `\arithFractionSubtract`, `\arithFractionMultiply`, `\arithFractionDivide` |
| `proportion` | Dreisatz, Prozentrechnung, Zuordnungen: `\arithRuleOfThree`, `\arithDoubleLine`, `\arithPercentBar`, `\arithPercentCalculate`, `\arithPercentChange`, `\arithRelationTable`, `\arithRelationArrows`, `\arithRelationGraph` |
| `finance` | Zinsen, Zinseszins, Sparplan, Tilgungsplan: `\arithInterest`, `\arithCompound`, `\arithEffectiveRate`, `\arithInterestTable`, `\arithSavings`, `\arithRepayment`, `\arithInterestChart`, `\arithRepaymentChart` |
| `units` | Einheiten umrechnen, Uhr, Messgeräte, Maßstab: `\arithConvert`, `\arithUnitStairs`, `\arithUnitTable`, `\arithUnitArrows`, `\arithClock`, `\arithDigitalClock`, `\arithTimeSpan`, `\arithRuler`, `\arithWeighing`, `\arithMeasuringCup`, `\arithScaleConvert`, `\arithScaleBar`, `\arithScaleFigure` |
| `mental` | Rechenfiguren: `\arithJumpLine`, `\arithTermTree`, `\arithTermCalculate`, `\arithNumberWall`, `\arithNumberTriangle`, `\arithMagicSquare`, `\arithTimesTable` |
| `patterns` | figurierte Zahlen, Summe nach Gauß, wachsende Muster, Folgen mit Term: `\arithFigurate`, `\arithGaussSum`, `\arithPattern`, `\arithSequence`, `\arithSequenceTerm` |
| `periodic` | periodische Dezimalzahlen: `\arithPeriodCircle`, `\arithPeriodFraction`, `\arithPeriodTable` |
| `factors` | Teiler, Primfaktoren, ggT und kgV, euklidischer Algorithmus: `\arithFactorize`, `\arithGcd`, `\arithLcm`, `\arithFactorTree`, `\arithDivisorPairs`, `\arithDivisibility`, `\arithNumberChart`, `\arithEuclid`, `\arithEuclidSquares`; Kettenbrüche: `\arithContinued`, `\arithContinuedSquares` |
| `integers` | negative Zahlen: `\arithThermometer`, `\arithElevation`, `\arithAccount`, `\arithIntegerArrows`, `\arithCounters`, `\arithSignCalculate`, `\arithSignPattern` |
| `equations` | lineare Gleichungen: `\arithSolve`, `\arithEquationScale`, `\arithEquationBar`, `\arithOperatorChain` |
| `roots` | Quadratwurzeln mit dem Heron-Verfahren: `\arithHeron`, `\arithHeronSquares` |
| `historic` | Rechnen früher und anderswo: `\arithAbacus`, `\arithCountingBoard`, `\arithNapier`, `\arithLattice`, `\arithDoubling`, `\arithSlideRule`, `\arithNumeral` (ägyptische, babylonische, Maya-Ziffern), `\arithEgyptianFraction` |
| `animation` | Schritte nebeneinander, als Film im PDF oder auf Folien, fertige Filme: `\arithStages`, `\arithPlay`, `\arithSlides`, `\arithFilm`, `\arithFrames`, `\arithAnimate` |
| `bases` | Zahlensysteme zu beliebiger Basis: `\arithBase`, `\arithBaseExpanded`, `\arithBaseDivision`, `\arithBasePlaces`, `\arithBaseGroups`, `\arithBaseTable`, `\arithBaseOperations` |
| `binomial` | binomische Formeln, höhere Potenzen, mehrere Summanden, Pascalsches Dreieck: `\arithExpand`, `\arithAreaModel`, `\arithBinomialFormula`, `\arithCube`, `\arithPowerArea`, `\arithPascal`, `\arithPascalPyramid` |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |
| amsmath | Formeln |

## Rechenmodule

Reines Lua, geladen mit `require("hhgym-arithmetic-calc-…")`:

| Datei | Inhalt |
|---|---|
| `hhgym-arithmetic-calc-finance.lua` | Zinsen, Zinseszins, Sparplan und Tilgungsplan in Cent, fehlende Größe berechnen |
| `hhgym-arithmetic-calc-heron.lua` | Heron-Verfahren für Quadratwurzeln: Näherungen als exakte Brüche, richtige Stellen, Rechtecke zeichnen |
| `hhgym-arithmetic-calc-numerals.lua` | Zahlen Ziffer für Ziffer: lesen (auch Perioden), runden, verschieben, in LaTeX setzen, Zahlwörter (de, en), römische Zahlen |
| `hhgym-arithmetic-calc-polynomial.lua` | Terme wie `2x`, `-3y^2`: Klammern ausmultiplizieren, zusammenfassen, in LaTeX setzen |
| `hhgym-arithmetic-calc-radix.lua` | Zahlensysteme zu beliebiger Basis: lesen, umrechnen (auch Perioden), fortgesetztes Teilen, in LaTeX setzen |
| `hhgym-arithmetic-calc-written.lua` | schriftliches Rechnen: jede Ziffer mit Ort, Übertrag und Schritt, auch mit Komma, Rest, Periode, eingebautem Fehler und eindeutig lösbaren Klecksen, zu jeder Basis von 2 bis 36 |

## Herkunft und Lizenz

Neuentwicklung. Fremder Code wurde nicht übernommen.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
