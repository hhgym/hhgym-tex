# hhgym-logic

**Aussagenlogik, die rechnet: ein Ausdruck, viele Darstellungen.**

Wer eine Wahrheitstabelle von Hand setzt, tippt viele Zeichen und macht leicht
Fehler. hhgym-logic nimmt nur den Ausdruck entgegen, etwa `(A \textbackslash
lor B) \textbackslash to C`, und rechnet die Tabelle aus. Aus derselben
Eingabe entstehen der gesetzte Term, die kürzeste Form, die Normalformen und
mit den Bibliotheken Karnaugh-Tafel, Schaltnetz und Entscheidungsdiagramm.

Das Paket kann auch urteilen. Es prüft, ob zwei Aussagen gleichwertig sind, ob
eine Aussage immer wahr ist und ob ein Schluss gilt. Gilt er nicht, nennt es
ein Gegenbeispiel. Umformungen, Tableaus, Resolution und natürliches Schließen
erscheinen Schritt für Schritt, und Aussagen mit Quantoren wertet das Paket
über endlichen Bereichen aus.

Im Unterricht helfen Tabellen mit Lücken, Aufgaben mit Zufallswerten samt
Lösung, Sätze in Worten und Bildfolgen für den Beamer. Alle Darstellungen
eines Ausdrucks benutzen dieselben Farben, damit man zusammengehörige Teile
wiederfindet.

## Dokumentation

- Deutsch: [hhgym-logic-doc-de.pdf](hhgym-logic-doc-de.pdf)
- English: [hhgym-logic-doc-en.pdf](hhgym-logic-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-logic}
\usepackage[karnaugh,gates]{hhgym-logic}   % oder gleich mit Bibliotheken
\hhgymuselibrary{logic}{animation}   % oder später in der Präambel
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Ergebnisse
werden zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`.

## Bibliotheken

| Bibliothek | Inhalt |
|---|---|
| `karnaugh` | Karnaugh-Tafeln, Primterme und Überdeckung |
| `gates` | Schaltnetze aus Ausdrücken, Addierer, Gatter |
| `proofs` | Umformungen, Tableaus, Resolution, natürliches Schließen |
| `diagrams` | Syntaxbaum, Entscheidungsbaum, Entscheidungsdiagramm |
| `predicates` | Aussagen mit Quantoren über endlichen Bereichen, Gegenmodelle |
| `sentences` | Aussagen in Worten, Beweistexte |
| `induction` | vollständige Induktion mit nachgerechnetem Beweis, Dominosteine: `\logicInduction`, `\logicDominoes` |
| `worksheet` | Aufgaben mit Zufallswerten und Lösungen, Rätsel |
| `animation` | Schritt für Schritt, Filmstreifen, Folien |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |
| amsmath | Text in Ausdrücken |
| animate | für die Bibliothek `animation` |

## Rechenmodule

Reines Lua, geladen mit `require("hhgym-logic-calc-…")`:

| Datei | Inhalt |
|---|---|
| `hhgym-logic-calc-induction.lua` | Behauptungen für die vollständige Induktion lesen, Anfang und Schluss exakt nachrechnen |
| `hhgym-logic-calc-laws.lua` | Aussagen Schritt für Schritt in die disjunktive oder konjunktive Normalform umwandeln, mit Gesetzesnamen auf Deutsch und Englisch |
| `hhgym-logic-calc-predicates.lua` | Aussagen mit Quantoren lesen, verneinen, auswerten |

## Herkunft und Lizenz

Neuentwicklung. Anregungen kamen von truthtable (Dominic Flück) und boolalg
(Param Srivastava). Es gibt kein PSTricks-Vorbild.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
