# hhgym-analysis

**Graphen, Ableitungen, Integrale und Grenzwerte mit Bild und Rechenweg aus einer Zeile.**

hhgym-analysis zeichnet Graphen und rechnet dazu. Man schreibt eine Funktion wie
im Heft, etwa `f(x)=x^3-3x`, und bekommt ihren Graphen in einem passenden
Ausschnitt, ihre besonderen Punkte, eine Tabelle oder einen Rechenweg.

Gerechnet wird mit genauen Werten. Gezeichnet wird mit
[tkz-fn](https://ctan.org/pkg/tkz-fn), Vorzeichen- und Variationstabellen setzt
[tkz-tab](https://ctan.org/pkg/tkz-tab).

## Dokumentation

- Deutsch: [hhgym-analysis-doc-de.pdf](hhgym-analysis-doc-de.pdf)
- English: [hhgym-analysis-doc-en.pdf](hhgym-analysis-doc-en.pdf)

## Laden

```latex
\usepackage[derivative,discussion]{hhgym-analysis}   % oder [all]

\anaDraw[points={zeros,extrema}]{f(x)=x^3-3x}
\anaTangent[label=equation]{f(x)=x^2/2}{1}
\anaSteps{f(x)=x^3-3x}{extrema}
```

Übersetzen: `lualatex`. Mit `\hhgymset{solutions}` füllen sich die Lücken von `blank`.

## Befehle

| Befehl | Inhalt |
|---|---|
| `\anaDraw`, `\anaPoint`, `\anaLine`, `\anaVerticals` | Graphen, Punkte, Geraden |
| `anascene` | mehrere Befehle in einem Koordinatensystem |
| `\anaTable`, `\anaFormula` | Wertetabelle, Funktionsgleichung |
| `\anaValue`, `\anaRawValue`, `\anaStore` | einzelne Werte |
| `\anaSteps` | Rechenwege |
| `\anaDefine`, `\anaset`, `\anaGap` | eigene Namen, Voreinstellungen, Lücken |

## Bibliotheken

Laden mit `\usepackage[derivative,integral]{hhgym-analysis}` oder `\hhgymuselibrary{analysis}{derivative,integral}`; `all` lädt alle.

| Bibliothek | Befehle | Inhalt |
|---|---|---|
| `functions` | `\anaSlopeTriangle`, `\anaIntersection`, `\anaThrough`, `\anaCatalogue`, `\anaProperties`, `\anaGrowthTable`, `\anaTransform`, `\anaSine`, `\anaInverse`, `\anaComposition`, `\anaLineTest` | Funktionstypen und ihre Eigenschaften |
| `derivative` | `\anaSecant`, `\anaQuotientTable`, `\anaTangent`, `\anaNormal`, `\anaOneSided`, `\anaLinearize`, `\anaSlopeCurve`, `\anaCompare`, `\anaSlopeMarks` | Differenzenquotient, Tangente, graphisches Ableiten |
| `discussion` | `\anaVariationTable`, `\anaSignTable`, `\anaDiscussion` | Funktionsuntersuchung und Tabellen |
| `integral` | `\anaSums`, `\anaSumTable`, `\anaDirichlet`, `\anaArea`, `\anaAreaBetween`, `\anaMeanValue`, `\anaIntegralFunction`, `\anaAntiderivatives`, `\anaLogArea` | Summen, Flächen, Stammfunktionen |
| `limits` | `\anaSequence`, `\anaSequenceLine`, `\anaNestedIntervals`, `\anaLimit`, `\anaLimitTable`, `\anaSqueeze` | Folgen, Grenzwerte, Stetigkeit |
| `theorems` | `\anaTheorem`, `\anaStatement`, `\anaProof` | Sätze mit Bild, Wortlaut und Beweis |
| `families` | `\anaFamily`, `\anaLocus`, `\anaDetermine` | Scharen, Ortskurven, Funktionen aus Bedingungen |
| `solids` | `\anaRevolution`, `\anaCrossSections`, `\anaArcLength` | Rotationskörper, Querschnitte, Bogenlänge |
| `applications` | `\anaOptimize`, `\anaInscribed`, `\anaOpenBox`, `\anaGrowth`, `\anaMotion`, `\anaWork`, `\anaSolutions` | Extremwertprobleme, Wachstum, Bewegung, Differentialgleichungen |
| `series` | `\anaSeries`, `\anaSeriesTable`, `\anaGeometric`, `\anaIntegralTest`, `\anaConvergence`, `\anaRemainder` | Reihen, Konvergenz, Taylorpolynom |
| `multivariable` | `\anaSurface`, `\anaTangentPlane`, `\anaPartial`, `\anaSections`, `\anaSectionGraph`, `\anaDifferential`, `\anaSurfacePath`, `\anaPathGraph`, `\anaDirectional`, `\anaGradient`, `\anaDirectionGraph`, `\anaAscent`, `\anaSurfaceMap`, `\anaApproximation`, `\anaLagrange`, `\anaContours`, `\anaGradientField` | Funktionen mit zwei Variablen |
| `animation` | `\anaStages`, `\anaPlay`, `\anaSlides`, `\anaFilm`, `\anaFrames`, `\anaAnimate` | Schritte, Folien und Filme |

Jede Bibliothek ergänzt außerdem Rechenwege für `\anaSteps`.

## Benötigt

| Paket | wofür |
|---|---|
| LuaLaTeX | rechnet und zeichnet, pdfLaTeX geht nicht |
| tkz-fn ab 1.02c | Graphen, Achsen, Flächen |
| tkz-tab | Vorzeichen- und Variationstabellen |
| [hhgym-base](../hhgym-base/), [hhgym-cas](../hhgym-cas/) | Basis und Rechenmodule der Sammlung, werden selbst geladen |
| [hhgym-solids](../hhgym-solids/) | Körper und Flächen im Raum, nur für `solids` und `multivariable` |
| amsmath, amssymb, listings | Formeln, gezeigter Code |
| animate | nur für Filme |

## Herkunft und Lizenz

Neuentwicklung auf der Grundlage von tkz-fn und tkz-tab von Alain Matthes.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
