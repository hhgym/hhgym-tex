-- hhgym-base-resultlines.lua
-- Ergebnis eines Lua-Aufrufs fuer pdfLaTeX in eine Datei schreiben (\hhgym@luacall).
-- Erste Zeile 0: das Ergebnis steht in der zweiten Zeile. Erste Zeile 1: langes
-- Ergebnis in Klammern, zwischen zwei Befehlen (";" vor "\") in Zeilen geteilt,
-- (ein Leerzeichen dort entfaellt), denn TeX liest hoechstens 200000 Zeichen je Zeile.
return function(result, file)
  local r = tostring(result):gsub("\n", " ")
  local f = assert(io.open(file, "w"))
  if #r <= 50000 then
    f:write("0\n", r)
  else
    f:write("1\n{")
    local from = 1
    while true do
      local cut = r:find("; ?\\", from + 5000)
      if not cut then break end
      f:write(r:sub(from, cut), "\n")
      from = cut + 1
    end
    f:write(r:sub(from), "}\n")
  end
  f:close()
end
