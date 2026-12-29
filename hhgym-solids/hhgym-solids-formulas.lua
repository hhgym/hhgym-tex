-- hhgym-solids-formulas.lua -- Rechenwege zu Volumen und Oberflaeche setzen (Bibliothek formulas)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- steps(q): q.what = "volume" | "surface", q.opts, q.expr, q.lang; Rechnung: hhgym-solids-calc-formulas.lua
local M = {}
local K = require("hhgym-base")
local F = require("hhgym-solids-calc-formulas")
local St = require("hhgym-cas-steps")
local warn = K.warner("hhgym-solids")
local known = { unit = 1, digits = 1, letters = 1, layout = 1, gap = 1, equation = 1 }
function M.steps(q)
  local m = K.parse(q.opts or "").map
  for k in pairs(m) do if not known[k] then warn("unbekannte Option: " .. k) end end
  local o = { lang = q.lang == "de" and "de" or "en", digits = tonumber(m.digits) or 2, letters = K.bool(m.letters, true) }
  o.unit = type(m.unit) == "string" and m.unit ~= "none" and m.unit or nil
  local layout = m.layout or "lines"
  if not ({ lines = 1, display = 1, result = 1 })[layout] then warn("layout: erwartet wird lines, display oder result") layout = "lines" end
  local L, err = F.read(q.expr)
  local C
  if L then C, err = F[q.what](L, o) end
  if not C then warn(err) return "\\textbf{??}" end
  if C.touching then warn("Oberflaeche zusammengesetzter Koerper: mit faces={..} angeben, welche Flaechen aussen liegen") end
  local gap = K.bool(m.gap, false)
  local function box(s) return gap and "\\solidgap{$" .. s .. "$}" or s end
  if layout == "result" then
    local s = box(C.approx and C.exact .. "\\approx " .. C.approx .. C.unit or C.exact .. C.unit)
    return "\\ensuremath{" .. (K.bool(m.equation, false) and C.name .. "=" or "") .. s .. "}"
  end
  if gap then                              -- das Ergebnis der letzten Zeile
    local r = C.rows[#C.rows]
    local a, b = St.split(r.s)
    local rel, rest = b:match("^(\\approx )(.*)$")
    if not rel then rel, rest = b:sub(1, 1), b:sub(2) end
    r.s = a .. rel .. box(rest)
  end
  if layout == "display" then return St.tex(C.rows) end
  return "\\ensuremath{" .. St.tex(C.rows, true) .. "}"
end
return M
