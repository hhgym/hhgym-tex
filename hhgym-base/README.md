# hhgym-base – gemeinsame Basis der Pakete der Sammlung tikz-hhgym

Wird von den Paketen selbst geladen; Nutzerinnen und Nutzer brauchen nur den
Ordner im TeX-Suchpfad (wie die übrigen Paketordner).

| Datei | Inhalt |
|---|---|
| `hhgym-base.sty` | Brücke zwischen TeX und den Lua-Rechenkernen: LuaLaTeX rechnet direkt, pdfLaTeX über `texlua` (mit `-shell-escape`), sonst aus dem Cache eines früheren Laufs (MD5-Prüfung, Kopfzeile `\hhgymcachedhash{…}`) |
| `hhgym-base.lua` | Optionen zerlegen (`trim`, `splittop`, `stripbraces`, `parse`), Ausdrücke auswerten (`eval`, `mathenv`), `bool`, Zahlformat `fmt`, Warnungen, Cache-Kopfzeile |
| `hhgym-vec.lua` | Vektoren `{x,y,z}` und 3×3-Matrizen (Skalarprodukt, Kreuzprodukt, Drehungen, Newell-Normale, …) |
| `hhgym-complex.lua` | komplexe Zahlen (Funktionen und Zahlen mit Rechenzeichen für Formeln) |
| `hhgym-png.lua` | PNG-Dateien schreiben (Farbkarten, Fraktale) |

Lua-Module werden in den Rechenkernen mit `require('hhgym-…')` geladen und
über kpathsea gefunden (unter LuaLaTeX und unter `texlua`).

Rechenkern eines Pakets aufrufen (TeX-Seite):

```latex
\RequirePackage{hhgym-base}
\edef\xy@hash{\hhgym@mdfive\xy@params}
\hhgym@luacompute{tikz-xy}{run}{\unexpanded\expandafter{\xy@params},}
  {\xy@hash}{\jobname-xy}{\ifxy@cache}
\ifhhgym@valid \hhgym@input{\hhgym@texfile} \fi
```

Lizenz: LPPL 1.3c oder später.
