-- diff.lua -- vergleicht zwei Ergebnisordner von replay.lua
-- Aufruf: diff.lua <alt> <neu> <Name der Doku> [Zahl der gezeigten Beispiele]
-- Unterschiede nur in Zahlen, hoechstens um tol (bezogen auf max(1,|x|)): "gerundet anders"; sonst "verschieden"
local old, new, doc, show = arg[1], arg[2], arg[3], tonumber(arg[4] or 3)
local tol = 2e-3
local number = "%-?%d+%.?%d*[eE]?%-?%d*"
local function read(p) local f = io.open(p, "rb") if not f then return nil end local s = f:read("a") f:close() return s end
local function names(d) local L = {} for n in io.popen('ls "' .. d .. '"'):lines() do L[#L + 1] = n end return L end
local function numbers(s) local L = {} for n in s:gmatch(number) do L[#L + 1] = tonumber(n) or n end return L end
local function close(a, b)
  if a:gsub(number, "#") ~= b:gsub(number, "#") then return false end
  local x, y = numbers(a), numbers(b)
  for i = 1, #x do
    if type(x[i]) ~= type(y[i]) or x[i] ~= y[i] and (type(x[i]) ~= "number" or math.abs(x[i] - y[i]) > tol * math.max(1, math.abs(x[i]))) then return false end
  end
  return true
end
local same, near, other, shown = 0, 0, 0, 0
local function lines(s) local L = {} for l in (s .. "\n"):gmatch("(.-)\n") do L[#L + 1] = l end return L end
local function sorted(s) local L = lines(s) table.sort(L) return table.concat(L, "\n") end
local function differ(what, a, b)
  if a == b then same = same + 1 return end
  if a and b and sorted(a) == sorted(b) then same = same + 1 return end        -- Reihenfolge aus pairs()
  if a and b and close(a, b) then near = near + 1 return end
  other = other + 1
  if shown >= show then return end
  shown = shown + 1
  print("  " .. what)
  if not a or not b then print(a and "    fehlt jetzt" or "    ist neu") return end
  local A, B = lines(a), lines(b)
  for i = 1, math.max(#A, #B) do
    if A[i] ~= B[i] and not (A[i] and B[i] and close(A[i], B[i])) then
      print("    alt: " .. (A[i] or "(Ende)"):sub(1, 200)) print("    neu: " .. (B[i] or "(Ende)"):sub(1, 200)) break
    end
  end
end
-- Ordnernamen und die Kennung in der ersten Zeile (Pruefsumme ueber Eingabe und Code) zaehlen nicht
local hash = ("%x"):rep(32)
local function clean(s, d) return s and s:gsub(d:gsub("%p", "%%%0") .. "/?", ""):gsub("^(%% hhgym%-[%w-]+ )" .. hash, "%1") end
local seen = {}
for _, n in ipairs(names(old)) do seen[n] = true end
for _, n in ipairs(names(new)) do seen[n] = true end
local all = {} for n in pairs(seen) do all[#all + 1] = n end table.sort(all)
for _, n in ipairs(all) do
  local a, b = clean(read(old .. "/" .. n), old), clean(read(new .. "/" .. n), new)
  if n == "values.txt" then
    local A, B = {}, {}
    for l in (a or ""):gmatch("[^\n]+") do A[l:match("^%d+")or 0] = l end
    for l in (b or ""):gmatch("[^\n]+") do B[l:match("^%d+") or 0] = l end
    local K = {} for k in pairs(A) do K[k] = true end for k in pairs(B) do K[k] = true end
    local S = {} for k in pairs(K) do S[#S + 1] = k end table.sort(S, function(x, y) return tonumber(x) < tonumber(y) end)
    for _, k in ipairs(S) do differ("Aufruf " .. k, A[k], B[k]) end
  else differ(n, a, b) end
end
print(("%-32s %5d gleich %4d gerundet anders %4d verschieden"):format(doc, same, near, other))
os.exit(other == 0 and 0 or 1)
