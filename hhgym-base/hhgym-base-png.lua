-- hhgym-base-png.lua -- PNG-Dateien schreiben (fuer Farbkarten und Fraktale)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local PNG = require('hhgym-base-png')
--   PNG.write(datei, breite, hoehe, zeilen, {alpha = true, filtered = false})
-- zeilen: Liste von Byte-Strings (RGB bzw. RGBA, 8 Bit); filtered = true,
-- wenn jede Zeile schon mit dem Filterbyte beginnt. Braucht zlib (LuaTeX).
local PNG = {}

local crctable
function PNG.crc32(s)
  if not crctable then
    crctable = {}
    for i = 0, 255 do
      local c = i
      for _ = 1, 8 do
        if c & 1 == 1 then c = 0xEDB88320 ~ (c >> 1) else c = c >> 1 end
      end
      crctable[i] = c
    end
  end
  local c = 0xFFFFFFFF
  for i = 1, #s do c = crctable[(c ~ s:byte(i)) & 0xFF] ~ (c >> 8) end
  return c ~ 0xFFFFFFFF
end
function PNG.chunk(typ, data)
  return string.pack(">I4", #data) .. typ .. data .. string.pack(">I4", PNG.crc32(typ .. data))
end
function PNG.write(fname, w, h, rows, opt)
  opt = opt or {}
  local data
  if opt.filtered then
    data = table.concat(rows)
  else
    local raw = {}
    for i = 1, #rows do raw[i] = "\0" .. rows[i] end
    data = table.concat(raw)
  end
  local f = assert(io.open(fname, "wb"))
  f:write("\137PNG\r\n\26\n")
  f:write(PNG.chunk("IHDR", string.pack(">I4I4BBBBB", w, h, 8, opt.alpha and 6 or 2, 0, 0, 0)))
  f:write(PNG.chunk("IDAT", zlib.compress(data, 9)))
  f:write(PNG.chunk("IEND", ""))
  f:close()
end
-- Farbanteil 0..1 -> Byte
function PNG.byte(x)
  x = math.floor(x * 255 + 0.5)
  return x < 0 and 0 or (x > 255 and 255 or x)
end

return PNG
