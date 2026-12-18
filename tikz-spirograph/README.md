# tikz-spirograph 0.1

Spirograph-Kurven mit TikZ: Ein Zahnrad mit Löchern rollt innen in einem
Zahnkranz (Hypotrochoide), außen an einem Zahnrad (Epitrochoide) oder auf
einer Zahnstange (Trochoide); der Stift im gewählten Loch zeichnet die Kurve.
Zahnräder mit Zähnen, Löchern, Stift und Hilfskreisen, Momentaufnahmen,
automatisches Schließen (ggT der Zähnezahlen), mehrere Löcher, gedrehte
Kopien, Regenbogenfarben, Kennzahlen; \trochoid für beliebige Radien,
\spirogear für einzelne Zahnräder. Neufassung der Ideen von pst-spirograph,
ohne PSTricks-Code und -Namen.

Übersetzen: lualatex, oder pdflatex -shell-escape (rechnet über texlua;
die Ergebnisse stehen danach in \jobname.hhlc, spätere Läufe ohne
Änderungen brauchen kein -shell-escape mehr). Gerechnet wird nur noch in
tikz-spirograph.lua. Benötigt TikZ und hhgym-base.

Dateien: tikz-spirograph.sty, tikz-spirograph.lua,
tikz-spirograph-doc-de.tex/.pdf (deutsch), tikz-spirograph-doc-en.tex/.pdf
(englisch), hhgym-doc.sty (nur für die Doku).
Lizenz: LPPL 1.3c oder später.
