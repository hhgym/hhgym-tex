# Tests

Drei Prüfungen sichern die Rechnungen der Pakete ab.

| Prüfung | Aufruf (aus der Wurzel des Repositorys) | prüft |
|---|---|---|
| Tests der Rechenmodule | `texlua tests/run.lua [Modul ..]` | alle Module aus hhgym-cas (außer `text`) gegen bekannte Werte und Gesetze der Mathematik |
| Vergleich ohne LaTeX | `tests/replay/compare.sh <alter Stand> [Paket ..]` | alle Lua-Aufrufe der Dokumentationen mit altem und neuem Stand |
| Vergleich mit LaTeX | `.github/scripts/compare-tex.sh <alter Stand> <Paket>` | hhgym-euclid, hhgym-solids und hhgym-descriptive, deren Rechnung LaTeX braucht |

`<alter Stand>` ist ein Zweig, Tag oder Commit, etwa `origin/main`. Neu ist der
Arbeitsordner. Statt `texlua` geht auch `lua5.3` (`LUA=lua5.3 tests/replay/compare.sh …`).

Der Vergleich nennt je Dokumentation, wie viele Ausgaben gleich, nur gerundet anders
(höchstens 0,002) oder verschieden sind, und zeigt Beispiele.

Auf GitHub laufen die Tests der Rechenmodule bei jedem Push. Die beiden Vergleiche
startet man im Reiter „Actions“ unter „Tests“ oder mit `[vergleich]` in der
Commit-Nachricht auf einem Arbeitszweig.

Bei hhgym-solids ist der PDF-Text nur ein Hinweis: Einige Seiten der Dokumentation sind
auch bei gleichem Code von Lauf zu Lauf verschieden. Die berechneten Dateien müssen gleich sein.

`tests/replay/calls` enthält die aufgezeichneten Aufrufe. Nach neuen Beispielen in den
Dokumentationen erneuert sie der Lauf „Aufrufe aufzeichnen“. `PRUEFUNG.txt` vergleicht
die Wiederholung mit dem LaTeX-Lauf der Aufzeichnung. Mit `lua5.3`
fehlen die Spektrallinien aus `pgf-spectra` (hhgym-lux, hhgym-astro), mit `texlua` nicht.
