-- replay.lua -- wiederholt die aufgezeichneten Lua-Aufrufe einer Dokumentation ohne LaTeX
-- Aufruf: replay.lua <Wurzel mit den Paketen> <Aufzeichnung .calls> <Ergebnisordner>
-- Im Ergebnisordner entstehen die Ergebnisdateien der Rechnungen und values.txt mit den Texten.
local root, calls, out = arg[1], arg[2], arg[3]
local pkgs = {}
for d in io.popen('ls -d "' .. root .. '"/hhgym-*/'):lines() do pkgs[#pkgs + 1] = d end
for _, d in ipairs(pkgs) do package.path = package.path .. ";" .. d .. "?.lua" end
package.cpath = ""
-- Mit texlua findet kpse auch Dateien aus TeX Live (Spektrallinien aus pgf-spectra)
local tl = kpse
if tl then
  tl.set_program_name("luatex")
  -- danach sucht require nicht mehr in package.path: Module der Pakete selbst laden
  table.insert(package.searchers, 2, function(name)
    local p = package.searchpath(name, package.path)
    if p then return assert(loadfile(p)), p end
    return "\n\tnicht in den Paketen: " .. name
  end)
end
-- Aeltere Staende haben manche Module noch in hhgym-base
table.insert(package.searchers, function(name)
  local m = name:match("^hhgym%-%a+%-calc%-(.+)$") or name:match("^hhgym%-cas%-(.+)$")
  local p = m and package.searchpath("hhgym-base-" .. m, package.path)
  if p then return assert(loadfile(p)), p end
end)
local function find(name, ...)
  local f = io.open(name) if f then f:close() return name end
  for _, d in ipairs(pkgs) do
    local g = io.open(d .. name) if g then g:close() return d .. name end
  end
  return tl and tl.find_file(name, ...) or nil
end
kpse = { find_file = find, set_program_name = function() end }
tex, texio, token, luatexbase = nil, nil, nil, nil
-- ohne LuaTeX fehlt zlib: Bilder dann ungepackt vergleichen
zlib = zlib or { compress = function(s) return s end }
local L = assert(loadfile(calls, "t", {}))()
local values = assert(io.open(out .. "/values.txt", "w"))
local n = 0
for i, c in ipairs(L) do
  local ok, r
  if c[1] == "run" then
    local src = c[2]:gsub("outfile='([^']*)'", function(f) return "outfile='" .. out .. "/" .. f .. "'" end)
    ok, r = xpcall(assert(load(src, "=Aufruf " .. i)), debug.traceback)
  else
    ok, r = xpcall(function() return tostring(assert(load("return require('" .. c[2] .. "')." .. c[3], "=Aufruf " .. i))()) end, debug.traceback)
    if ok then values:write(i, "\t", c[2], ".", (c[3]:gsub("%s+", " ")), "\t", r, "\n") end
  end
  if not ok then values:write(i, "\tFEHLER\t", (tostring(r):match("^[^\n]*"):gsub(root, ""):gsub("^[^ ]*/", "")), "\n") io.stderr:write(calls, " Aufruf ", i, ": ", tostring(r), "\n") end
  n = n + 1
end
values:close()
