# hhgym-cas – Rechenpaket der Sammlung hhgym-tex

**Genau rechnen in LaTeX: Terme, Gleichungen, lineare Algebra, Analysis, Statistik und Logik.**

hhgym-cas rechnet beim Übersetzen des Dokuments und setzt das Ergebnis als Formel,
auf Wunsch mit Rechenweg. Es rechnet mit Brüchen, Wurzeln, Parametern und Zahlen
beliebiger Größe. Muss es runden, zeigt es das an.

## Dokumentation

- Deutsch: [hhgym-cas-doc-de.pdf](hhgym-cas-doc-de.pdf)
- English: [hhgym-cas-doc-en.pdf](hhgym-cas-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-cas}      % braucht LuaLaTeX und nur diesen Ordner

\casSolve{k x=2}{x}                       % mit Fallunterscheidung nach k
\casSolve{x^2-5x+6>0}{x}                  % x<2 oder x>3
\casSolve[method=square]{x^2+4x=5}{x}     % quadratische Ergänzung mit Rechenweg
\casDet{1,2;3,k}                          % k-6
\casIntegral[steps]{x e^x}{x}             % partielle Integration mit Rechenweg
\casLimSup{(-1)^n(1+1/n)}{n}{inf}         % 1
\casProb{binomial, n=50, p=0.4}{X>=20}    % 0,5535
\casStatistic{3,5,2,5}{median}            % 4
\casLogic{(A and B) or (A and not B)}     % A
```

## Rechnen in Lua

Die Befehle beruhen auf Lua-Modulen, auf die auch `hhgym-base` und die übrigen
Pakete zurückgreifen. Sie sind reines Lua, brauchen kein anderes Paket der
Sammlung und laufen auch ohne TeX (`texlua` oder `lua5.3`):

```lua
local Q = require("hhgym-cas-rational")
local X = require("hhgym-cas-matrix")
local A = X.parse("2,1;1,3")
local x = X.solve(A, { Q.new(1), Q.new(2) })      -- 1/5 und 3/5
```

Eigenwerte und Gleichungssysteme mit unendlich vielen Lösungen:

```lua
local L = require("hhgym-cas-linalg")
for _, e in ipairs((L.eigen { { 1, 1 }, { 1, 0 } })) do
  print(L.number(e.value))                        -- (1-√5)/2 und (1+√5)/2, genau
end
local s = L.system { { 1, 2, 3, 4 }, { 2, 4, 6, 8 } }
print(s.kind, #s.basis)                           -- infinite  2
```

Lassen sich Eigenwerte nicht mit Quadratwurzeln schreiben, sind sie gerundet
und `e.exact` ist falsch.

Terme, Gleichungen und Gleichungssysteme mit Parameter:

```lua
local E = require("hhgym-cas-expression")
local t, C = E.parse("(x^2-1)/(x-1)")
print(E.tex(t), E.conditiontex(C))                -- x+1   x\neq 1
print(E.factortex(E.new("k^3-3k+2")))             -- (k-1)^{2}(k+2)

local S = require("hhgym-cas-equation")
print(S.solutiontex(S.solve("x^2-5x+6=0", "x"), "x"))      -- x_1=2, x_2=3
print(S.systemtex(S.system({ "x+k y=1", "k x+y=1" }, { "x", "y" })))
```

Das System hat für k ≠ ±1 genau eine Lösung, für k = 1 unendlich viele und für
k = −1 keine; ausgegeben werden alle drei Fälle. Jede Umformung ist äquivalent:
√(x²) ergibt |x|, und beim Kürzen bleibt die Bedingung x ≠ 1 erhalten. Findet das
Modul nicht alle Lösungen, sagt es das.

Ableitungen, Grenzwerte und Integrale, auf Wunsch mit Rechenweg:

```lua
local C = require("hhgym-cas-calculus")
print(C.limittex("(1+1/x)^x", "x", "inf"))        -- lim = e
for _, s in ipairs(C.diffsteps("x e^(2x)", "x")) do print(s.tex) end      -- Ketten-, Produktregel, Ergebnis

local I = require("hhgym-cas-integral")
print(I.antiderivativetex("x ln(x)", "x"))
print(I.definitetex("1/x^2", "x", 1, "inf"))      -- 1
print(I.definite("1/x^2", "x", -1, 1).kind)       -- divergent: Pol im Innern
```

Jede Stammfunktion wird abgeleitet und mit dem Integranden verglichen. Findet das
Modul keine (zu e^(−x²) gibt es keine elementare), nähert es bestimmte Integrale
und kennzeichnet das Ergebnis mit `kind = "approx"`.

**Schreibweise von Termen** in allen Paketen: `2x`, `3(x+1)`, `x sin(x)`, `|x|`,
`30°`, `5!`, `x^2`, `\frac{1}{2}`, `\sqrt{x}`; das Malzeichen darf fehlen.

Winkel stehen im Bogenmaß; Funktionen, die mit Grad rechnen, sagen es im Kopf
ihrer Datei. Dort stehen auch alle Funktionen mit ihren Argumenten.

| Datei | Inhalt |
|---|---|
| `hhgym-cas-real.lua` | kleine Funktionen, die in Lua fehlen: ggT und kgV zweier Zahlen, Fakultät, Hyperbelfunktionen und ihre Umkehrungen, Vorzeichen, Begrenzen, Prüfung auf endliche Zahlen, Zahl der Einsen im Dualsystem |
| `hhgym-cas-text.lua` | Eingaben an Trennzeichen der obersten Ebene zerlegen, Klammern entfernen, Zahlen ausgeben |
| `hhgym-cas-integer.lua` | ganze Zahlen beliebiger Größe: Rechenzeichen, Quotient und Rest, ggT, Wurzel, modulares Potenzieren, Primzahltest; nach dem Paket [luacas](https://ctan.org/pkg/luacas) von Evan Cochrane und Timothy All (LPPL 1.3c) |
| `hhgym-cas-rational.lua` | Exakte Brüche: lesen (Brüche, Dezimalzahlen, Prozente), rechnen, vergleichen; auch mit Zählern und Nennern über 64 Bit genau, bis 1000 Ziffern (`Q.maxdigits`) |
| `hhgym-cas-gaussian.lua` | genaue komplexe Zahlen mit Brüchen und Quadratwurzeln: Terme wie `3+4i`, `5 cis 30`, `2e^(i*pi/3)` lesen, rechnen, in allen drei Formen setzen |
| `hhgym-cas-complex.lua` | komplexe Zahlen (Funktionen und Zahlen mit Rechenzeichen für Formeln) |
| `hhgym-cas-divisors.lua` | Primfaktoren, Teiler, ggT und kgV, Faktoren auf Venn-Bereiche verteilen |
| `hhgym-cas-combinatorics.lua` | Abzählen mit beliebig großen Zahlen: Fakultät, Binomialkoeffizient, Auswahlen mit und ohne Reihenfolge und Wiederholung, Anordnungen, Aufzählen aller Auswahlen; Stellen mit Bedingungen, Wege im Gitter, Sitzordnungen, Verteilen auf Fächer, Stirling-, Bell- und Catalan-Zahlen, Partitionen, fixpunktfreie Anordnungen, Zählausdrücke wie `4*binom(13,5)` |
| `hhgym-cas-term.lua` | Funktionsterme mit einer oder zwei Variablen: lesen (auch `2x`, `sin(x)`, `e^x`), auswerten, ableiten, als Formel setzen, Koeffizienten von Polynomen |
| `hhgym-cas-laurent.lua` | Potenz- und Laurentreihen von Termen mit genauen komplexen Zahlen |
| `hhgym-cas-polynomial.lua` | Polynome mit genauen komplexen Koeffizienten: rechnen, Division mit Rest, ggT, alle Nullstellen mit Vielfachheit (genau, soweit es mit Quadratwurzeln geht) |
| `hhgym-cas-reader.lua` | gemeinsamer Leser für Terme, Gleichungen und Bedingungen in allen Paketen; übersetzt sie auch in Lua-Funktionen |
| `hhgym-cas-expression.lua` | mit Termen rechnen: vereinfachen, ausmultiplizieren, kürzen (mit Bedingungen), faktorisieren, Partialbrüche, einsetzen, vergleichen, als Formel setzen; Wurzeln, Beträge, Potenzen, Logarithmen, Winkelfunktionen |
| `hhgym-cas-equation.lua` | Gleichungen lösen (Polynome, Brüche, Wurzeln, Beträge, Exponential-, Logarithmus- und Winkelfunktionen) und lineare Gleichungssysteme, beides mit Parametern und Fallunterscheidung |
| `hhgym-cas-steps.lua` | Rechenwege ausrichten, mit Folgepfeilen, logischem Oder und `\intertext` |
| `hhgym-cas-absolute.lua` | Gleichungssysteme mit Beträgen durch Fallunterscheidung, auch mit Parametern |
| `hhgym-cas-rewrite.lua` | Terme ausmultiplizieren, zerlegen und einsetzen, ein benanntes Gesetz je Zeile |
| `hhgym-cas-fractions.lua` | Bruchterme, Definitionsmenge, Hauptnenner |
| `hhgym-cas-powers.lua` | Rechenwege zu Potenzen, Wurzeln, Logarithmen, Zehnerpotenzen |
| `hhgym-cas-nonlinear.lua` | nichtlineare Systeme mit zwei Unbekannten, lineare mit einem Parameter |
| `hhgym-cas-rearrange.lua` | Formeln umstellen |
| `hhgym-cas-inequality.lua` | Ungleichungen und Ketten lösen, Lösungen als Intervalle; mit Parametern bis Grad 2 |
| `hhgym-cas-solution.lua` | Rechenwege: p-q-Formel, Mitternachtsformel, quadratische Ergänzung, Nullprodukt, Ersetzen; Additions-, Einsetzungs- und Gleichsetzungsverfahren |
| `hhgym-cas-calculus.lua` | Ableitungen (auch partiell, mit Produkt-, Quotienten- und Kettenregel als Rechenweg), ein- und beidseitige Grenzwerte, Taylor- und Laurentreihen |
| `hhgym-cas-cluster.lua` | Häufungswerte, Limes superior und Limes inferior von Folgen und Funktionen; auch `(-1)^n`, `sin(n pi/3)`, `n mod 3` |
| `hhgym-cas-integral.lua` | Stammfunktionen mit Rechenweg (Substitution, partielle Integration, Partialbrüche), bestimmte und uneigentliche Integrale mit Erkennung von Polstellen; Reihenfolge der Verfahren nach [luacas](https://ctan.org/pkg/luacas) von Evan Cochrane und Timothy All (LPPL 1.3c) |
| `hhgym-cas-multipoly.lua` | Polynome in beliebig vielen Variablen: rechnen, Division, ggT, Resultante |
| `hhgym-cas-factor.lua` | Polynome über den rationalen Zahlen und modulo einer Primzahl faktorisieren, Verkettungen zerlegen; eine Variable nach [luacas](https://ctan.org/pkg/luacas) von Evan Cochrane und Timothy All (LPPL 1.3c) |
| `hhgym-cas-modular.lua` | Rechnen mit Restklassen, auch in Matrizen; Ordnung, Primitivwurzeln, simultane Kongruenzen |
| `hhgym-cas-matrix.lua` | Matrizen mit Brüchen, Wurzeln, komplexen Zahlen, Termen, Restklassen oder Dezimalzahlen: Summe, Produkt, Potenzen, Inverse, Determinante, Rang, Spur, Normen, Zeilen- und Spaltenumformungen, Teilmatrizen, Zufallsmatrizen, Gauß, LR, Cholesky, QR, Näherungsverfahren |
| `hhgym-cas-linalg.lua` | lineare Algebra darauf: Lösungsmenge von Gleichungssystemen, Kern, Bild, kleinste Quadrate, charakteristisches Polynom, Eigenwerte und Eigenvektoren, Diagonalisieren, Vektoren beliebiger Länge (Skalar-, Vektor-, Spatprodukt, Betrag, Winkel, Projektion, Gram-Schmidt), Terme wie `2A*B^T - C^-1`, Rechenwege als Formeln |
| `hhgym-cas-vec.lua` | Vektoren `{x,y,z}` und 3×3-Matrizen (Skalarprodukt, Kreuzprodukt, Drehungen, Newell-Normale, …), konvexe Hülle und Punkt im Vieleck in der Ebene |
| `hhgym-cas-num.lua` | Numerik: Nullstellen (Brent), Integrale (Gauss-Kronrod), Differentialgleichungen (Dormand-Prince, Leapfrog), Splines, Spezialfunktionen (erf, Gamma, Bessel-Funktionen beliebiger Ordnung mit Nullstellen, Fresnel-Integrale, elliptische Integrale nach Carlson, Voigt-Profil, Lambert W), reproduzierbare Zufallszahlen, lineare und nichtlineare Anpassung (Levenberg-Marquardt) |
| `hhgym-cas-quadrature.lua` | Integrale numerisch: Riemann-Summen, Newton-Cotes-Formeln, Gauß, adaptiv, Monte Carlo, Romberg, uneigentliche und doppelte Integrale, Fehlerschranken |
| `hhgym-cas-rootfinding.lua` | Nullstellenverfahren mit allen Zwischenschritten: Newton, Halley, Sekanten, Bisektion, Regula falsi, Illinois, Brent, Fixpunkte, Steffensen; Konvergenzordnung, Fehlerschranken, zwei Variablen; alle Nullstellen eines Polynoms (Weierstraß) |
| `hhgym-cas-interpolation.lua` | Kurven durch Punkte: dividierte Differenzen, Neville, Lagrange, Splines mit wählbaren Rändern, Akima, monoton, trigonometrisch, Tschebyscheff-Stellen, bilinear |
| `hhgym-cas-ode.lua` | Differentialgleichungen Schritt für Schritt: explizite, implizite, symplektische und Mehrschrittverfahren mit Zwischensteigungen, Schrittweitensteuerung, Stabilitätsfunktion, Schießverfahren |
| `hhgym-cas-optimize.lua` | Ausgleichsrechnung, Extremstellen, Simplexverfahren Schritt für Schritt |
| `hhgym-cas-orthogonal.lua` | Gram-Schmidt, orthogonale Funktionensysteme mit Stützstellen, Kugelflächenfunktionen, Zernike-Polynome |
| `hhgym-cas-approx.lua` | Taylorreihen, Padé, Tschebyscheff-Entwicklung, CORDIC, π und e, Zufallsgenerator, FFT |
| `hhgym-cas-fourier.lua` | schnelle Fouriertransformation in einer und zwei Dimensionen, Filtern in der Fourierebene, Ausbreitung von Wellen, Strichgitter |
| `hhgym-cas-latex.lua` | Brücke zwischen den Befehlen aus `hhgym-cas.sty` und den Modulen |
| `hhgym-cas-latex-data.lua` | ebenso für Verteilungen, Statistik, Markow-Ketten, Logik und Kettenbrüche |
| `hhgym-cas-distributions.lua` | Verteilungen (30 Verteilungen von Bernoulli bis Vasicek, auch die nichtzentrale t-Verteilung, eigene Tabellen und Dichten): Wahrscheinlichkeit, beide Ränder, Quantile, Kennzahlen, Ereignisse als Vereinigung von Intervallen |
| `hhgym-cas-characteristics.lua` | Kenngrößen aller Verteilungen: Momente, Variationskoeffizient, Schiefe, Wölbung, Modus, Entropie, momenterzeugende, wahrscheinlichkeitserzeugende und charakteristische Funktion, dazu die Formeln in LaTeX |
| `hhgym-cas-statistics.lua` | beschreibende Statistik: Kennzahlen, Quartile, Klassen, Korrelation, Regression |
| `hhgym-cas-markov.lua` | Markow-Ketten mit exakten Brüchen: Potenzen, Klassen, stationäre Verteilung, Grenzverteilung, Trefferwahrscheinlichkeit und mittlere Schrittzahl |
| `hhgym-cas-pde.lua` | Wärmeleitung, Laplace-Gleichung und finite Elemente auf Gittern |
| `hhgym-cas-schroedinger.lua` | Schrödingergleichung in einer Dimension: Zustände in beliebigen Potentialen, Durchgang durch Barrieren (Transfermatrizen), zeitliche Entwicklung (Crank-Nicolson) |
| `hhgym-cas-expr.lua` | Ausdrücke für Mengen und Aussagen: in LaTeX, Wörtern oder Zeichen lesen (auch NAND, NOR, XNOR und `AB` für „A und B“), Wahrheitswerte für alle Grundbereiche, mit wählbaren Zeichen setzen |
| `hhgym-cas-logic.lua` | Aussagenlogik: Terme vereinfachen (Quine-McCluskey, mit beliebigen Werten), Normalformen, Teilausdrücke, Syllogismen prüfen |
| `hhgym-cas-floating.lua` | Rechnerzahlen (IEEE 754), Runden auf geltende Stellen, Auswerten von Termen mit gerundeten Zahlen, Intervallen und dualen Zahlen, Differenzenquotienten, Kahan-Summe |
| `hhgym-cas-freeform.lua` | Hermite-, Hobby- und Unterteilungskurven, Ausgleichssplines, Flächen |
| `hhgym-cas-inference.lua` | Beurteilende Statistik: Binomial-, Gauß-, t- und χ²-Test (Ablehnungsbereich, Fehler, Güte, p-Wert), Prognose- und Konfidenzintervalle (Wilson, Wald, Clopper-Pearson, Mittelwert), Stichprobenumfang |
| `hhgym-cas-samples.lua` | Stichproben vergleichen: z-, t-, Welch-, F-Test, Anteile, Korrelation, Vorzeichen- und Rangtests (exakt oder genähert), Varianzanalyse, Kruskal-Wallis |
| `hhgym-cas-fit.lua` | Verteilungen an Daten anpassen (Maximum-Likelihood, Momente), Kolmogorow-Smirnow- und χ²-Anpassungstest, Punkte und Band für Q-Q-Diagramme |
| `hhgym-cas-euclidean.lua` | euklidischer Algorithmus: Divisionskette, Vielfachsumme, erweiterter Algorithmus, Zahl der Schritte, Quadrate im Rechteck; Kettenbrüche und Näherungsbrüche |
| `hhgym-cas-input.lua` | Optionen wie `a=1, b={x,y}` lesen, Ausdrücke wie `sqrt(2)/2` zu Zahlen auswerten (Winkel in Grad oder Bogenmaß) |

## Tests

`texlua tests/run.lua` prüft alle Module, siehe [tests](../tests/).

Lizenz: LPPL 1.3c oder später.
