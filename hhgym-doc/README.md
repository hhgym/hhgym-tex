# hhgym-doc – einheitliche Dokumentation für alle Pakete der Sammlung tikz-hhgym

Klasse tkz-doc, Grundfarbe hhgym-blau RGB(20,120,160), gemeinsame Titelseite.
Jedes Paket liefert nur sein eigenes Titelbild (mit dem Paket selbst gezeichnet).

```latex
\documentclass{tkz-doc}
\usepackage[ngerman]{babel}
\usepackage{hhgym-doc}
\usepackage{<paket>}
\usepackage{hyperref}
\hhgymDocSetup{name=<paket>, version=<x.y>, date=<Datum>,
  subtitle={<Untertitel>}, engine={lualatex oder pdflatex -shell-escape}}
\hhgymTitleImage{<Zeichnung, die zeigt, was das Paket kann>}
\begin{document}
\hhgymTitlePage
\tableofcontents
...
```

Beispiele: tkzexample (Bild + Code), tkzltxexample (nur Code, z. B. für Text).
Befehle/Umgebungen: NewMacroBox, NewEnvBox aus tkz-doc.
Weitere Schlüssel: author=..., collection=... (Vorgabe „tikz-hhgym“), license=...

## Befehlskästen (tkz-doc)
Jeder Befehl bekommt einen eigenen Abschnitt und einen `NewMacroBox`
(Umgebungen: `NewEnvBox`), darin Argumente und Optionen:

```latex
\hhgymMacroSection{geoPoint}
\begin{NewMacroBox}{geoPoint}{\oarg{Optionen}\marg{P}\marg{Länge,Breite}}
Beschreibung.
\begin{hhgymTable}
\ArgHead
\TAline{P}{A}{Name des Punktes}
\midrule
\OptHead
\TOline{frame}{world}{Bezugssystem}
\end{hhgymTable}
\end{NewMacroBox}
```
In `NewEnvBox` `\TOenvline` statt `\TOline`. Weitere Kopfzeilen: `\ValHead`,
`\hhgymHead{..}{..}{..}`. Die Tabelle bricht zeilenweise über Seiten um.

## Version 1.1 (2026-12-14)

Neuer Schlüssel `language=de|en` in `\hhgymDocSetup`: englische Tabellenköpfe
(Argument/Example/Meaning, Option/Default) und „Environment“ für englische Dokus.
Voreinstellung `de`, also abwärtskompatibel.
