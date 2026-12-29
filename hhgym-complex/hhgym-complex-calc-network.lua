-- hhgym-complex-calc-network.lua -- Schaltungen aus R, L und C: Bauteile lesen, Widerstand bei einer Frequenz, Zahlen mit Einheit
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local N = require("hhgym-complex-calc-network")
--   N.number("4.7k") -> 4700              Vorsaetze p n u m k M G, Einheit dahinter erlaubt ("10uF"); nil bei Fehlern
--   parts, err = N.parts("R=100, L=0.5, C=10u")     Liste { name=, kind="R"|"L"|"C", value= }, auch parts[name]
--   net, err = N.network("R+L||C", parts)  Baum { op="+"|"|", .. } oder Bauteil; || (oder |) bindet staerker als +
--   u, v = N.impedance(net, w)             komplexer Widerstand bei der Kreisfrequenz w
--   N.eng(x, ziffern) -> m, vorsatz, genau   technische Schreibweise: Zahltext mit Punkt, "k", stimmt der Text genau?
--   N.scale(x) -> faktor, vorsatz          Vorsatz fuer die Groessenordnung von x
local N = {}
local abs, floor, log = math.abs, math.floor, math.log
local pre = { p = 1e-12, n = 1e-9, u = 1e-6, m = 1e-3, k = 1e3, M = 1e6, G = 1e9 }
local order = { { 1e9, "G" }, { 1e6, "M" }, { 1e3, "k" }, { 1, "" }, { 1e-3, "m" }, { 1e-6, "u" }, { 1e-9, "n" }, { 1e-12, "p" } }
local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function N.number(s)
  local d, rest = trim(tostring(s)):match("^([%d%.]+)%s*(.*)$")
  if not d then return nil end
  local e = rest:match("^e([%+%-]?%d+)")
  if e then d, rest = d .. "e" .. e, rest:gsub("^e[%+%-]?%d+%s*", "") end
  local x = tonumber(d)
  if not x then return nil end
  if rest == "" or rest:match("^Ohm$") or rest:match("^[HFVAWS]$") or rest == "Hz" then return x end
  local p, unit = rest:match("^([pnumkMG])(%a*)$")
  if not p or not (unit == "" or unit == "Ohm" or unit == "Hz" or unit:match("^[HFVAWS]$")) then return nil end
  return x * pre[p]
end
function N.parts(src)
  local L = {}
  for s in (src .. ","):gmatch("([^,]*),") do
    s = trim(s)
    if s ~= "" then
      local name, v = s:match("^(%a[%w_]*)%s*=%s*(.+)$")
      local kind = name and name:sub(1, 1)
      if not name or not (kind == "R" or kind == "L" or kind == "C") then return nil, "'" .. s .. "': Bauteile heissen wie R=100, L1=0.5 oder C=10u" end
      local x = N.number(v)
      if not x or x <= 0 then return nil, "'" .. s .. "': positive Zahl erwartet, auch mit Vorsatz wie 10u oder 4.7k" end
      if L[name] then return nil, name .. " kommt doppelt vor" end
      L[#L + 1] = { name = name, kind = kind, value = x }
      L[name] = L[#L]
    end
  end
  if #L == 0 then return nil, "kein Bauteil angegeben" end
  return L
end
function N.network(src, parts)
  local s, p = src:gsub("%s", ""):gsub("||", "|"), 1
  local sum
  local function atom()
    if s:sub(p, p) == "(" then
      p = p + 1
      local t = sum()
      if s:sub(p, p) ~= ")" then error({ "schliessende Klammer fehlt" }, 0) end
      p = p + 1
      return t
    end
    local n = s:match("^%a[%w_]*", p)
    if not n or not parts[n] then error({ "'" .. (n or s:sub(p, p + 4)) .. "' ist kein Bauteil der Liste" }, 0) end
    p = p + #n
    return parts[n]
  end
  local function chain(op, next)
    local t = { op = op, next() }
    while s:sub(p, p) == op do p = p + 1 t[#t + 1] = next() end
    return #t == 1 and t[1] or t
  end
  function sum() return chain("+", function() return chain("|", atom) end) end
  local ok, t = pcall(sum)
  if not ok then
    if type(t) ~= "table" then error(t, 0) end
    return nil, t[1]
  end
  if p <= #s then return nil, "'" .. s:sub(p) .. "' ist ueberfluessig" end
  return t
end
local function inv(u, v) local q = u * u + v * v return u / q, -v / q end
function N.impedance(t, w)
  if t.kind == "R" then return t.value, 0 end
  if t.kind == "L" then return 0, w * t.value end
  if t.kind == "C" then return 0, -1 / (w * t.value) end
  local a, b = 0, 0
  for _, e in ipairs(t) do
    local u, v = N.impedance(e, w)
    if t.op == "|" then u, v = inv(u, v) end
    a, b = a + u, b + v
  end
  if t.op == "|" then return inv(a, b) end
  return a, b
end
function N.scale(x)
  x = abs(x)
  if x > 0 then for _, e in ipairs(order) do if x >= e[1] * 0.9999999 then return e[1], e[2] end end return 1e-12, "p" end
  return 1, ""
end
function N.eng(x, digits)
  digits = digits or 3
  if x == 0 then return "0", "", true end
  local f, p = N.scale(x)
  local m = x / f
  local d = math.max(0, digits - 1 - floor(log(abs(m), 10) + 1e-12))
  local s = ("%." .. d .. "f"):format(m)
  if abs(tonumber(s)) >= 1000 and f < 1e9 then return N.eng(tonumber(s) * f, digits) end
  if s:find("%.") then s = s:gsub("0+$", ""):gsub("%.$", "") end
  return s, p, abs(tonumber(s) - m) <= 1e-9 * abs(m)
end
return N
