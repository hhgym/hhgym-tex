# hhgym-solids 0.2

Räumliche Körper mit TikZ und luadraw, in der Art von pst-solides3d,
pst-shell und pst-rubans, aber ohne PSTricks-Code und ohne PSTricks-Namen.

- Umgebung `solidscene` (Blickrichtung, Zentralprojektion, Licht mit
  Lambert-Schattierung und Glanzlicht, verdeckte Kanten gestrichelt/aus).
- `\solid{typ}`: Würfel, Quader, Spat, Keil, platonische und archimedische
  Körper, Prismen, Antiprismen, Pyramiden, Doppelpyramiden,
  Pyramidenstümpfe, Zylinder, Kegel, Kegelstumpf, Rohr, Kugel, Halbkugel,
  Kugelkappe, Torus, geodätische Kugel, Rotationskörper (r(z) oder Profil),
  Flächen z=f(x,y), Parameterflächen, Sattel, eigene Ecken/Flächen,
  OBJ/OFF-Dateien. Eckennamen, Färbung nach Flächentyp/-nummer.
- Abwandlungen: Dual, Ecken abschneiden, Kanten brechen, Pyramiden
  aufsetzen, Gerüst (Rahmen), Flächen entfernen, Aufklappen.
- `\solidCut`: ebene Schnitte (Ebene als Gleichung, drei Punkte oder Punkt +
  Normale), Teil behalten/abheben, Schnittfläche gefärbt und benannt,
  Werte (Schnittfläche, Volumen beider Teile).
- Weitere Objekte: `\solidPlane`, `\solidPoint`, `\solidPath`,
  `\solidCurve`, `\solidCircle`, `\solidRightAngle`, `\solidLabel`,
  `\solidFaceText`, `\solidAxes`, `\solidTikz`; Verdeckung beachtet.
- `\solidNet`: Netze mit Klebelaschen, Faltlinien, Nummern.
- `\solidRawValue`/`\solidValue`: Ecken, Kanten, Flächen, Euler, Oberfläche,
  Volumen.
- Szene: Schrägbild auf Karopapier, mehrere farbige Lichter, Schraffur für
  den Schwarzweißdruck, Objekte nur in Aufgabe oder nur in Lösung.
- Schnitte auch durch nicht konvexe und durchbohrte Körper.
- Bibliotheken (`\usepackage[boolean,measure]{hhgym-solids}`, `all` für alle):
  - `boolean`: Vereinigung, Differenz, Durchschnitt (`\solidCombine`),
    Durchdringungskurven, durchbohrter Würfel, Steinmetz-Körper.
  - `polyhedra`: 92 Johnson-Körper, catalanische Körper, Kepler-Poinsot-Sterne,
    Verbundkörper, Zonoeder, Császár, Szilassi, Würfelgebäude, konvexe Hülle.
  - `surfaces`: Quadriken, Möbiusband, Kleinsche Flasche, Minimalflächen,
    Knoten, Federn, Oloid; Kurven, Gradnetz und Großkreise auf Flächen.
  - `textures`: Text und Bilder auf ebenen und gekrümmten Flächen.
  - `shells`: Muscheln und Schneckenhäuser; `ribbons`: Bänder, Doppelhelix.
  - `measure`: Längen, Winkel, Flächenwinkel, Höhen, Neigung, Diagonalen.
  - `worksheet`: Ansichten, Baupläne, Würfelnetze und Netz-Rätsel mit Lösungen.
  - `animation`: Animationen (Paket animate) und Filmstreifen.
- Lua-Schnittstelle `require('hhgym-solids')` für eigene luadraw-Grafiken.

Übersetzen: nur `lualatex`. Benötigt luadraw ab Version 3.8
(https://github.com/pfradin/luadraw; falls nicht in der TeX-Distribution:
Inhalt von `files/` nach `~/texmf/tex/lualatex/luadraw/` kopieren).
Jede Szene wird in `\jobname-sol<n>.tkz` zwischengespeichert (MD5-Prüfung)
und nur bei Änderungen neu berechnet; Paketoption `recompute` erzwingt das.
Kleine Szenen zeichnet luadraw exakt, große (über 400 Flächen) ein schneller
eigener Maleralgorithmus.

Dateien: hhgym-solids.sty, hhgym-solids.lua, je Bibliothek
hhgymsolidslibrary<name>.code.tex (meist mit hhgym-solids-<name>.lua), Doku deutsch
(hhgym-solids-doc-de.tex/.pdf) und englisch (hhgym-solids-doc-en.tex/.pdf) mit
gemeinsamem Inhalt hhgym-solids-doc-body.tex und hhgym-solids-doc-libs.tex, Titelseite
hhgym-solids-doc-title.tex und Titelbild hhgym-solids-doc-titlepic.tex,
hhgym-doc.sty (nur für die Doku).

Lizenz: LPPL 1.3c oder später.
