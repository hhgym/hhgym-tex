# hhgym-fieldlines

**Elektrische Felder, Magnetfelder und Gravitationsfelder, deren Feldlinien wirklich berechnet werden.**

Feldlinienbilder werden oft von Hand gemalt und stimmen dann nur ungefähr.
hhgym-fieldlines rechnet sie aus. Man stellt Ladungen, Massen, Spulen,
Magnete, Drähte oder Leiter in eine Szene, so viele und wo man will. Das Paket
überlagert ihre Felder und verfolgt jede Feldlinie Schritt für Schritt.
Äquipotentiallinien, Vektorpfeile, ein Farbbild des Potentials und Werte der
Feldstärke entstehen aus derselben Rechnung.

Jede Szene lässt sich als ebener Schnitt oder räumlich zeichnen. Teilchen
bewegen sich unter der Lorentzkraft oder der Gravitation durch das Feld.
Leiter antworten mit Influenzladungen, der Hertzsche Dipol sendet Wellen aus,
und fertige Anordnungen wie Plattenkondensator oder Helmholtz-Spulen brauchen
nur einen Befehl.

Bibliotheken ergänzen Materie im Feld, Strömung und Wärmeleitung, Induktion,
Antennen und Arbeitsblätter. Dabei zeigt sich, dass ganz verschiedene Gebiete
der Physik dieselben Bilder liefern, weil ihnen dieselbe Gleichung zugrunde
liegt.

## Dokumentation

- Deutsch: [hhgym-fieldlines-doc-de.pdf](hhgym-fieldlines-doc-de.pdf)
- English: [hhgym-fieldlines-doc-en.pdf](hhgym-fieldlines-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-fieldlines}
\usepackage[matter,flow]{hhgym-fieldlines}   % oder gleich mit Bibliotheken
\hhgymuselibrary{fieldlines}{worksheet}   % oder später in der Präambel
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Ergebnisse
werden zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`.

## Bibliotheken

| Bibliothek | Inhalt |
|---|---|
| `matter` | Dielektrika, Eisenkerne, Leiter beliebiger Form, Käfig, Leitpapier |
| `flow` | Potentialströmung, Wärmeleitung |
| `induction` | Leiterschleifen, gleitender Stab, Zeitdiagramme |
| `hertz` | Bildfolge des Dipols, B-Feld, Zonen, Strahlungsdiagramme |
| `worksheet` | Aufgaben mit Lösungsschalter |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |
| animate | nur für Animationen |
| luadraw | wahlweise, für eigene Lua-Zeichnungen |

## Herkunft und Lizenz

pst-electricfield, pst-magneticfield und pst-hertz. Ihre Ideen sind für TikZ
neu umgesetzt, mit eigenem Rechenkern und ohne PSTricks-Code oder
PSTricks-Namen.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
