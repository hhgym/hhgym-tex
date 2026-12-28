-- record.lua -- schreibt beim Bau einer Doku alle Lua-Aufrufe der Pakete mit (nur fuer record-calls.sh)
-- <jobname>.rec: eine Lua-Tabelle je Zeile, in der Reihenfolge des letzten LaTeX-Laufs:
--   {"run", <Dateiname ohne Endung>}            Rechnung mit Ergebnisdatei (\hhgym@luacompute)
--   {"call", <Modul>, <Aufruf>, <Ergebnis>}     Aufruf mit Text als Ergebnis (\hhgym@luacall)
local out = assert(io.open(tex.jobname .. ".rec", "w"))
local function q(s) return (string.format("%q", s):gsub("\\\n", "\\n")) end
function hhgym_rec(...)
  local t = { ... }
  for i, s in ipairs(t) do t[i] = q(tostring(s)) end
  out:write("{", table.concat(t, ","), "}\n")
  out:flush()
end
