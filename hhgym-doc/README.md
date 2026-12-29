# hhgym-doc

**Einheitliche Dokumentation für alle Pakete der Sammlung hhgym-tex**

Klasse `tkz-doc`, Grundfarbe hhgymblau RGB (20, 120, 160), gemeinsame Titelseite,
Vorseite, Tabellen und Verzeichnisse. Version und Datum liest die Dokumentation aus
der Zeile `\ProvidesPackage` des Pakets; sie stehen nur dort.

## Gerüst einer Dokumentation

```latex
\documentclass{tkz-doc}
\usepackage[ngerman]{babel}
\usepackage{hhgym-doc}
\usepackage[<alle Bibliotheken>]{hhgym-xyz}
\usepackage{hyperref}
\hhgymDocSetup{name=hhgym-xyz, language=de, subtitle={<ein Satz>}}
\hhgymTitleImage{\input{hhgym-xyz-doc-titlepic}}
\begin{document}
\hhgymTitlePage
\input{hhgym-xyz-doc-body}
\end{document}
```

`hhgym-xyz-doc-en.tex` unterscheidet sich nur in babel, `language=en` und dem
Untertitel. Den gemeinsamen Text schreibt man mit `\de{…}` und `\en{…}`; Beispiele,
die sich unterscheiden, mit `\ifhhgymen … \else … \fi` um die ganze Umgebung.

| Datei | Inhalt |
|---|---|
| `…-doc-titlepic.tex` | das eine Titelbild |
| `…-doc-body.tex` | Reihenfolge der Teile, Versionsgeschichte |
| `…-doc-preface.tex` | Vorseite: `\hhgymPreface[origin={…}, sources={…}]{…}` |
| `…-doc-core.tex` | Installation und Laden, Kern, gemeinsame Einstellungen, Stile |
| `…-doc-libs.tex`, `…-doc-lib-<name>.tex` | Übersicht der Bibliotheken, je Bibliothek eine Datei |
| `…-doc-back.tex` | mathematischer Hintergrund |
| `…-doc-examples.tex` | ausgearbeitete Beispiele |
| `…-doc-related.tex` | Zusammenspiel, verwandte Pakete, Datenquellen |

## Bausteine

| Befehl | Zweck |
|---|---|
| `hhgymNeeds`, `\hhgymNeed{Paket}{wofür}` | Kasten „Benötigt“ |
| `\hhgymCommon{install}`, `\hhgymCommon{settings}` | gemeinsame Texte aus `hhgym-doc-common.tex` |
| `hhgymLibraries`, `\hhgymLibrary{Name}{Inhalt}` | Tabelle der Bibliotheken |
| `\hhgymLibrarySection{Name}{Titel}` | Überschrift „Bibliothek Name: Titel“ |
| `\hhgymTopic{Titel}` | Thema, unter dem mehrere Befehle stehen; die Befehle darunter als `\hhgymMacroSection[subsubsection]{Befehl}` |
| `\hhgymMacroSection{Befehl}`, `NewMacroBox`, `NewEnvBox` | Abschnitt und Kasten je Befehl oder Umgebung |
| `hhgymTable` mit `\ArgHead`, `\TAline`, `\OptHead`, `\TOline`, `\TOenvline`, `\ValHead` | Tabellen im Kasten: Name, Vorgabe, Bedeutung |
| `\hhgymPlace[Vorgabe]{Namen}{Beispiel pos}{Beispiel dist}` | zwei Tabellenzeilen für die Optionen `pos` und `dist` |
| `hhgymStyles`, `\hhgymStyle{Art}{Stil}{Vorgabe}{Bedeutung}` | Stiltabelle mit Probe; Art ist `line`, `area`, `text`, `dot`, `fdot`, `ball`, `dark`, `darktext` oder `none` |
| `tkzexample`, `tkzltxexample` | Beispiel mit Bild; nur Quelltext |
| `\hhgymTitleCode`, `\hhgymIndex` | Quelltext des Titelbilds, Befehlsindex |
| `hhgymHistory`, `\hhgymVersion{x.y}{JJJJ-MM-TT}{Text}` | Versionsgeschichte |

Jeder Befehl und jede Stiltabelle bekommt mindestens ein Beispiel.

## Lizenz

LPPL 1.3c oder später.
