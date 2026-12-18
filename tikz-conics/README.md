# tikz-conics 0.1

Kegelschnitte und Quadriken mit TikZ. Neufassung der Ideen von
pst-hyperboloid und pst-ellipsoid (und mehr), ohne PSTricks-Code und ohne
PSTricks-Namen.

- Ebene Kegelschnitte: `\conic` (Normalform, Brennpunkte, Brennpunkt +
  Leitlinie + e, allgemeine Gleichung, fünf Punkte) mit Brennpunkten,
  Scheiteln, Achsen, Leitlinien, Asymptoten, Haupt-/Nebenkreis,
  Brennpunktsehne, Tangenten, Normalen, Brennstrahlen, Gärtnerkonstruktion,
  Schmiegkreisen, Evolute, Tangenten von einem Punkt, Polare; Werte mit
  `\conicRawValue`/`\conicValue` (Art, a, b, c, e, p, Normalform, Gleichung …).
- Räumliche Szenen: Umgebung `quadricscene` mit `\quadric` (Ellipsoid, Kugel,
  ein-/zweischaliges Hyperboloid, Kegel, Paraboloid, Sattel, Zylinder;
  schattiert, Schachbrett, Schnitte, Ausschnitte, Erzeugende, Fadenmodell,
  Nabelpunkte, Kreisschnitte), `\quadricPlane`, `\quadricSection` (Art wird
  erkannt), `\quadricPoint`, `\quadricLine`, `\quadricCircle`,
  `\quadricCurve`, `\quadricAxes`, `\quadricTikz`; Verdeckung exakt.
- Dandelin-Kugeln: `\dandelin` (3D, Ellipse/Parabel/Hyperbel, Punkt P mit
  Mantellinie, Werte |PF1|+|PF2|) und `\dandelinsection` (ebenes Schnittbild).

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Jede Figur
wird in `\jobname-cn<n>.tex` zwischengespeichert; danach reicht auch
`pdflatex` ohne `-shell-escape`.

Dateien: tikz-conics.sty, tikz-conics.lua, Doku deutsch
(tikz-conics-doc-de.tex/.pdf) und englisch (tikz-conics-doc-en.tex/.pdf) mit
gemeinsamem Inhalt tikz-conics-doc-body.tex, Titelbild
tikz-conics-doc-titlepic.tex, hhgym-doc.sty v1.1 (nur für die Doku).

Lizenz: LPPL 1.3c oder später.
