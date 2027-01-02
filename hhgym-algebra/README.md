# hhgym-algebra

**Terme, Gleichungen und Ungleichungen Schritt für Schritt, mit Bild und Namen der Gesetze.**

hhgym-algebra schreibt Rechenwege der Schulalgebra auf. Man gibt einen Term oder
eine Gleichung an, etwa `3(x-2)=x+4`, und bekommt die Umformungen Zeile für Zeile,
am Gleichheitszeichen ausgerichtet und mit dem Namen des benutzten Gesetzes.

Zu vielen Aufgaben gibt es ein Bild, etwa den Aufbau eines Terms, die Zahlengerade,
Fallunterscheidungen oder Algebraplättchen. Jeder Rechenweg lässt sich mit Lücken,
mit Lösungen in Rot und Schritt für Schritt setzen.

## Dokumentation

- Deutsch: [hhgym-algebra-doc-de.pdf](hhgym-algebra-doc-de.pdf)
- English: [hhgym-algebra-doc-en.pdf](hhgym-algebra-doc-en.pdf)

## Laden

```latex
\usepackage[equations]{hhgym-algebra}   % oder [all]

\algExpandSteps{3(x+2)-(x-1)^2}
\algEquationSteps[blank=last]{x^2-5x+6=0}
\algEquationPlot{x^2=x+2}
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`.

## Befehle

| Befehl | Inhalt |
|---|---|
| `\algSimplifySteps`, `\algExpandSteps`, `\algFactorSteps` | Terme umformen |
| `\algSubstituteSteps`, `\algValueTable` | Werte einsetzen, Wertetabelle |
| `\algStructure` | Aufbau eines Terms als Baum |
| `\algValue`, `\algRawValue`, `\algStore` | einzelne Ergebnisse |
| `\algDefine`, `\algset`, `\algGap` | eigene Namen, Voreinstellungen, Lücken |

## Bibliotheken

Laden mit `\usepackage[equations,systems]{hhgym-algebra}` oder `\hhgymuselibrary{algebra}{equations,systems}`; `all` lädt alle.

| Bibliothek | Befehle | Inhalt |
|---|---|---|
| `equations` | `\algEquationSteps`, `\algInequalitySteps`, `\algFormulaSteps`, `\algCheckSteps`, `\algNumberLine`, `\algEquationPlot` | Gleichungen, Ungleichungen, Formeln |
| `fractions` | `\algDomainSteps`, `\algFractionSteps`, `\algDenominatorTable`, `\algCaseTree` | Bruchterme, Fallunterscheidungen |
| `systems` | `\algSystemSteps`, `\algSystemPlot`, `\algSystemCases` | Gleichungssysteme |
| `quadratic` | `\algQuadraticSteps`, `\algSquareSteps`, `\algCompleteSquare`, `\algDiscriminantSteps`, `\algVieta`, `\algSignTable` | quadratische Gleichungen |
| `polynomials` | `\algDivision`, `\algRootCandidates`, `\algRootsSteps`, `\algBinomialSteps` | Polynomdivision, Nullstellen |
| `powers` | `\algPowerSteps`, `\algRootSteps`, `\algLogSteps`, `\algScientificSteps`, `\algLawTable`, `\algPermanence` | Potenzen, Wurzeln, Logarithmen |
| `transcendental` | `\algFalseSolution` | Scheinlösungen |
| `words` | `\algWords`, `\algFromWords`, `\algSetup` | Terme und Worte, Textaufgaben |
| `tiles` | `\algTiles`, `\algTilesProduct`, `\algTilesEquation` | Algebraplättchen |
| `classics` | `\algMeans`, `\algKhwarizmi`, `\algCardanoSteps` | Mittelwerte, al-Chwarizmi, Cardano |
| `animation` | `\algStages`, `\algPlay`, `\algSlides`, `\algFilm`, `\algFrames`, `\algAnimate` | Schritte, Folien und Filme |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/), [hhgym-cas](../hhgym-cas/) | Basis und Rechenmodule der Sammlung, werden selbst geladen |
| TikZ | zeichnet alles |
| amsmath, amssymb, array, varwidth | Formeln, Tabellen und Kästen |
| animate | nur für Filme |

## Herkunft und Lizenz

Neuentwicklung ohne fremden Code.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
