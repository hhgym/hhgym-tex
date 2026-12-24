-- hhgym-descriptive-pdf.lua -- Einzelaufrufe von hhgym-descriptive unter pdfLaTeX
-- (texlua): laedt den Rechenkern mit der Bibliothek worksheet.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local DG = require("hhgym-descriptive")
DG.library("worksheet")
return DG
