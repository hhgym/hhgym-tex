# hhgym-cas – Rechenpaket der Sammlung hhgym-tex

Hier liegen die Rechenmodule, auf die `hhgym-base` und die übrigen Pakete
zurückgreifen. Sie sind reines Lua, brauchen kein anderes Paket der Sammlung und
laufen auch ohne TeX (`texlua` oder `lua5.3`):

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
| `hhgym-cas-combinatorics.lua` | Abzählen mit beliebig großen Zahlen: Fakultät, Binomialkoeffizient, Auswahlen mit und ohne Reihenfolge und Wiederholung, Anordnungen, Aufzählen aller Auswahlen |
| `hhgym-cas-term.lua` | Funktionsterme mit einer oder zwei Variablen: lesen (auch `2x`, `sin(x)`, `e^x`), auswerten, ableiten, als Formel setzen, Koeffizienten von Polynomen |
| `hhgym-cas-laurent.lua` | Potenz- und Laurentreihen von Termen mit genauen komplexen Zahlen |
| `hhgym-cas-polynomial.lua` | Polynome mit genauen komplexen Koeffizienten: rechnen, Division mit Rest, ggT, alle Nullstellen mit Vielfachheit (genau, soweit es mit Quadratwurzeln geht) |
| `hhgym-cas-matrix.lua` | Matrizen mit Brüchen, Wurzeln, komplexen Zahlen oder Dezimalzahlen: Summe, Produkt, Potenzen, Inverse, Determinante, Rang, Spur, Normen, Zeilen- und Spaltenumformungen, Teilmatrizen, Zufallsmatrizen, Gauß, LR, Cholesky, QR, Näherungsverfahren |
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

Befehle für LaTeX hat das Paket noch nicht. Sie folgen in einer späteren Etappe,
ebenso das symbolische Rechnen.

## Tests

`texlua tests/run.lua` prüft alle Module, siehe [tests](../tests/).

Lizenz: LPPL 1.3c oder später.
