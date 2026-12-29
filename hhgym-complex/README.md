# hhgym-complex

**Komplexe Zahlen im Bild und als Rechenweg.**

hhgym-complex zeichnet komplexe Zahlen und rechnet mit ihnen. Man gibt eine Zahl
so an, wie man sie im Heft schreibt, etwa `3+4i`, `5 cis 30` oder `2e^(i*pi/3)`.
Daraus entstehen Zeiger in der Gaußschen Zahlenebene, die Umrechnung zwischen
kartesischer Form, Polarform und Exponentialform und einzelne Werte.

Gerechnet wird genau, solange es geht: aus `2 cis 60` wird 1 + √3·i. Rechenwege
gibt es auch mit Lücken und mit Lösungen in Rot, Bilder auch schrittweise und für
den Schwarzweißdruck.

Die Bibliothek `operations` zeigt die Rechenarten im Bild: Addition als
Parallelogramm, Multiplikation als Drehstreckung, Konjugieren und Kehrwert als
Spiegelung, dazu den Rechenweg. Die Bibliothek `roots` zeichnet Potenzen,
Einheitswurzeln und die Lösungen von Gleichungen, bei quadratischen Gleichungen
direkt an der Parabel, und schreibt den Lösungsweg auf. Die Bibliothek `geometry` zeichnet Ortsmengen,
Gebiete und Figuren unter Abbildungen der Form az+b. Die Bibliothek `euclidean` rechnet
Geometrie mit komplexen Zahlen: Lage prüfen, Punkte bestimmen, am Kreis spiegeln und
Sätze wie Napoleon oder Ptolemäus beweisen. Die Bibliothek `mappings` zeigt Funktionen wie
z² oder 1/z in zwei Ebenen, dazu Winkeltreue, Möbius-Abbildungen und Tragflügelprofile. Die Bibliothek
`coloring` zeichnet Farbbilder und Betragsgebirge und findet Nullstellen und Pole.
Die Bibliothek `sphere` zeichnet die Riemannsche Zahlenkugel. Die Bibliothek
`analysis` rechnet mit Potenzreihen, Residuen und Wegintegralen und zeichnet Riemannsche Flächen.
Die Bibliothek `phasors` rechnet und zeichnet im Wechselstromkreis, `iteration` verfolgt Folgen wie z → z² + c.
Mit `animation` werden aus den Schritten Filme und Folien.

## Dokumentation

- Deutsch: [hhgym-complex-doc-de.pdf](hhgym-complex-doc-de.pdf)
- English: [hhgym-complex-doc-en.pdf](hhgym-complex-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-complex}

\begin{complexplane}[domain=-1:5, range=-1:5, grid=polar]
  \cplxNumber{z}{3+4i}
  \cplxPointer[components, modulus, angle]{z}
\end{complexplane}

\cplxForms{3+4i}
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`.

## Befehle

| Befehl | Inhalt |
|---|---|
| `complexplane` | Umgebung: Gaußsche Zahlenebene mit kartesischem oder polarem Gitter |
| `\cplxNumber` | eine Zahl speichern |
| `\cplxPoint`, `\cplxPointer` | Punkte und Zeiger mit Real- und Imaginärteil, Betrag und Winkel |
| `\cplxForms` | Umrechnung zwischen den Formen als Rechenweg |
| `\cplxValue`, `\cplxRawValue`, `\cplxStore` | einzelne Werte |
| `\cplxgap`, `\cplxsolution`, `\cplxset`, `\cplxi` | Lücken, Lösungen, Voreinstellungen, imaginäre Einheit |

## Bibliotheken

Geladen mit `\usetikzcomplexlibrary{operations,roots,geometry,euclidean,mappings,coloring,sphere,analysis,phasors,iteration,animation}` oder als Paketoption.

| Bibliothek | Befehle | Inhalt |
|---|---|---|
| `operations` | `\cplxAdd`, `\cplxSubtract`, `\cplxMultiply`, `\cplxDivide`, `\cplxConjugate`, `\cplxInverse`, `\cplxExpression`, `\cplxCalculate` | Rechenarten im Bild und als Rechenweg |
| `roots` | `\cplxPowers`, `\cplxUnitRoots`, `\cplxRoots`, `\cplxQuadratic`, `\cplxPolynomial`, `\cplxSolve` | Potenzen, Wurzeln, quadratische Gleichungen, Polynome |
| `geometry` | `\cplxLocus`, `\cplxRegion`, `\cplxFigure`, `\cplxTransform`, `\cplxDescribe` | Ortsmengen, Gebiete, Vielecke, Abbildungen az+b |
| `euclidean` | `\cplxCheck`, `\cplxConstruct`, `\cplxTriangle`, `\cplxInversion`, `\cplxTheorem`, jeweils auch mit `Steps` oder `Proof` | Lage prüfen, Punkte berechnen, Eulergerade, Inversion am Kreis, Sätze mit Beweis |
| `mappings` | `\cplxMap`, `\cplxMapFigure`, `\cplxMapTable`, `\cplxConformal`, `\cplxDerivative`, `\cplxMoebius`, `\cplxMoebiusSteps`, `\cplxJoukowski` | Gitter und Figuren unter Funktionen, Winkeltreue, Ableitung, Möbius-Abbildungen, Tragflügelprofil |
| `coloring` | `\cplxDomain`, `\cplxColorWheel`, `\cplxZeros`, `\cplxWinding`, `\cplxWindingSteps`, `\cplxLandscape` | Farbbilder, Nullstellen und Pole mit Ordnung, Argumentprinzip, Betragsgebirge |
| `sphere` | `\cplxSphere`, `\cplxProject`, `\cplxProjectSteps`, `\cplxSphereCircle`, `\cplxSphereMap`, `\cplxSphereDomain` | Zahlenkugel mit Projektion, Kreise und Geraden, Abbildungen und Farbbilder auf der Kugel |
| `analysis` | `\cplxEuler`, `\cplxEulerTable`, `\cplxTaylor`, `\cplxSeries`, `\cplxConvergence`, `\cplxResidues`, `\cplxPathIntegral`, `\cplxPathIntegralSteps`, `\cplxRiemannSurface` | Eulersche Formel, Potenz- und Laurentreihen, Residuen, Wegintegrale, Riemannsche Flächen |
| `phasors` | `\cplxPhasors`, `\cplxImpedance`, `\cplxImpedanceSteps`, `\cplxLocusCurve`, `\cplxACPower`, `\cplxACPowerSteps` | Wechselstrom: Zeigerbild mit Kurven, Widerstände, Ortskurve, Leistung |
| `iteration` | `\cplxIterate`, `\cplxIterateTable`, `\cplxParameter` | Bahnen unter z² + c und anderen Termen, Julia-Mengen, Mandelbrot-Menge |
| `animation` | `\cplxStages`, `\cplxPlay`, `\cplxSlides`, `\cplxFilm`, `\cplxFrames`, `\cplxAnimate` | Schritte nebeneinander, als Film und auf Folien |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |
| amsmath | Formeln |

## Rechenmodule

Reines Lua, geladen mit `require("hhgym-complex-calc-…")`:

| Datei | Inhalt |
|---|---|
| `hhgym-complex-calc-conformal.lua` | Bilder von Kurven unter Abbildungen der Ebene: verfeinert an Krümmungen, getrennt an Sprüngen, dazu passender Ausschnitt und Ableitung; Umlaufzahl, Nullstellen und Pole mit Ordnung |
| `hhgym-complex-calc-domaincolor.lua` | Farbbilder komplexer Funktionen (Farbton aus dem Winkel, Helligkeit aus dem Betrag), Farbkreis, Farbkugel, Betragsgebirge und beliebige Flächen als PNG, auch in Grau |
| `hhgym-complex-calc-iteration.lua` | Iteration in der Zahlenebene: Bahn, Zyklen, Julia- und Mandelbrot-Menge |
| `hhgym-complex-calc-moebius.lua` | Möbius-Abbildungen mit genauen Zahlen: aus drei Punkten, verketten, umkehren, Typ, Bilder von Kreisen und Geraden |
| `hhgym-complex-calc-network.lua` | Schaltungen aus R, L und C: Bauteile mit Vorsätzen lesen, Widerstand bei einer Frequenz, technische Schreibweise |
| `hhgym-complex-calc-stereographic.lua` | Riemannsche Zahlenkugel: Projektion vom Nordpol in beide Richtungen, Verdeckung, Raumkurven in sichtbare und verdeckte Stücke zerlegt |

## Herkunft und Lizenz

Neuentwicklung. Fremder Code wurde nicht übernommen.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
