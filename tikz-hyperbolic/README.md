# tikz-hyperbolic 0.1

Hyperbolische Geometrie mit TikZ, Gegenstück zu tikz-sphere (gleiche
\geo...-Befehle, Umgebung hyperbolicscene).

Modelle: Poincaré-Kreisscheibe (poincare), Beltrami-Klein-Kreisscheibe
(klein), Poincaré-Halbebene (halfplane), Hyperboloid (hyperboloid, 3D mit
Modellebenen und Projektionsstrahlen); Umrechnung mit \geoCoordinates.

Konstruktionen wie bei tkz-elements: Punkte und Fernpunkte, Geraden,
Strecken, Strahlen, Kreise, Horozyklen, Abstandslinien, Lote,
Mittelsenkrechte, Winkelhalbierende, Umkreis-, Inkreis-, Schwer- und
Höhenschnittpunkt, Schnittpunkte, Spiegelung, Drehung, Verschiebung,
Winkel, Vielecke mit Füllung, automatische Beschriftung. Messen (Länge,
Winkel, Defekt, Fläche) und Dreiecksauflösung (\hypSolveTriangle).
Regelmäßige Parkettierungen {p,q} wie in pst-hypertiling (\geoTiling,
Spiegelung oder Punktspiegelung, Motive A/B, Füllfarben), in allen Modellen.

Übersetzen: lualatex oder pdflatex -shell-escape (Ergebnisse werden in
\jobname-hyp<n>.tex zwischengespeichert). Voraussetzung: nur TikZ.

Dateien: tikz-hyperbolic.sty, tikz-hyperbolic.lua,
tikz-hyperbolic-doc-de.tex/.pdf (braucht hhgym-doc.sty und tkz-doc).
Lizenz: LPPL 1.3c oder später.
