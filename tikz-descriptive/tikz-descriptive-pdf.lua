-- tikz-descriptive-pdf.lua -- Einzelaufrufe von tikz-descriptive unter pdfLaTeX
-- (texlua): laedt den Rechenkern mit der Bibliothek worksheet.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local DG = require("tikz-descriptive")
DG.library("worksheet")
return DG
