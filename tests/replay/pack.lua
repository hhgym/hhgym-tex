-- pack.lua -- fasst eine Aufzeichnung (.rec und die .lua-Dateien der Rechnungen) zu einer .calls-Datei zusammen
-- Aufruf: pack.lua <Ordner mit der Aufzeichnung> <doku> <Ziel.calls> <Ziel fuer die erwarteten Texte>
-- .calls: return { {"run", <Lua-Text>}, {"call", <Modul>, <Aufruf>}, .. }; gleiche Aufrufe mit Text nur einmal
local dir, doc, target, expected = arg[1], arg[2], arg[3], arg[4]
local out, exp = assert(io.open(target, "w")), assert(io.open(expected, "w"))
local seen, n = {}, 0
local function q(s) return (string.format("%q", s):gsub("\\\n", "\\n")) end
out:write("return {\n")
for line in assert(io.open(dir .. "/" .. doc .. ".rec")):lines() do
  local c = assert(load("return " .. line, "=rec", "t", {}))()
  if c[1] == "run" then
    local f = assert(io.open(dir .. "/" .. c[2] .. ".lua"))
    out:write('{"run",', q(f:read("a")), "},\n") f:close()
    n = n + 1
  else
    local key = c[2] .. "\0" .. c[3]
    if not seen[key] then
      seen[key] = true
      n = n + 1
      out:write('{"call",', q(c[2]), ",", q(c[3]), "},\n")
      exp:write(n, "\t", c[2], ".", (c[3]:gsub("%s+", " ")), "\t", c[4], "\n")
    end
  end
end
out:write("}\n") out:close() exp:close()
print(doc, n .. " Aufrufe")
