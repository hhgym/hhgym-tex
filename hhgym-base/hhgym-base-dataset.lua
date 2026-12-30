-- hhgym-base-dataset.lua -- Tabellen auswaehlen: Filter, Terme aus Spalten, Sortieren, Stichprobe
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local D = require('hhgym-base-dataset')
--   T = {names=, cols=, n=}      Tabelle aus hhgym-base-plot (readcsv)
--   D.column(T, s) -> f, name    f(i) = Wert der Zeile i: Zahl, Text oder nil (fehlt)
--       s ist ein Spaltenname, eine Spaltennummer oder ein Term aus Spalten:
--       "log10(period)", "mass/radius^3"; Funktionen log10 lg ln exp sqrt abs floor
--   D.select(T, o) -> I          Nummern der Zeilen nach den Angaben
--       o.where    Bedingungen, durch Komma getrennt (alle muessen gelten):
--                  distance<50, 10<=distance<50, type=G, type!=G, method=transit|imaging, radius (vorhanden)
--       o.sort     Spalte oder Term, aufsteigend; fallend mit einem Minus davor: "-mass"
--       o.first    nur die ersten n Zeilen
--       o.sample   zufaellige Stichprobe vom Umfang n, o.seed Startzahl (Vorgabe 1)
--   D.keys                       die Schluessel von D.select als Menge
local D = {}
local K = require("hhgym-base")
local trim, strip = K.trim, K.stripbraces
local function stop(s) error(s, 0) end
D.keys = { where = true, sort = true, first = true, sample = true, seed = true }

local missing = { [""] = true, NA = true, ["-"] = true, nan = true, NaN = true }
local function number(v)
  if type(v) == "number" then return v == v and v or nil end
  if type(v) ~= "string" then return nil end
  if v:match("^[+-]?%d*,%d+$") then v = v:gsub(",", ".") end
  local x = tonumber(v)
  return x and x == x and x or nil
end
D.number = number
local function cell(c, i)
  local v = c[i]
  if v == nil or missing[v] then return nil end
  return number(v) or v
end

local functions = { log10 = function(x) return math.log(x, 10) end, ln = math.log, exp = math.exp, sqrt = math.sqrt,
  abs = math.abs, floor = math.floor }
functions.lg = functions.log10
local function unknown(T, name)
  stop("Spalte '" .. name .. "' gibt es nicht (vorhanden: " .. table.concat(T.names, ", ") .. ")")
end
local function direct(T, s) return T.cols[s] or s:match("^%d+$") and T.cols[tonumber(s)] end

function D.column(T, s)
  s = trim(strip(tostring(s)))
  local c = direct(T, s)
  if c then return function(i) return cell(c, i) end, s:match("^%d+$") and T.names[tonumber(s)] or s end
  if not s:find("[%(%)%^%*/%+%-]") then unknown(T, s) end
  -- Term: Spaltennamen (laengste zuerst) durch Werte ersetzen
  local names = {}
  for _, n in ipairs(T.names) do if type(n) == "string" and n:find("%a") then names[#names + 1] = n end end
  table.sort(names, function(a, b) return #a > #b end)
  local code, used, p = {}, {}, 1
  while p <= #s do
    local hit
    for _, n in ipairs(names) do
      if s:sub(p, p + #n - 1) == n and not s:sub(p + #n, p + #n):match("[%w_]") then hit = n break end
    end
    if hit then
      used[#used + 1] = T.cols[hit]
      code[#code + 1] = "v[" .. #used .. "]"
      p = p + #hit
    else
      local w = s:match("^%d+%.?%d*[eE][+-]?%d+", p) or s:match("^%d+%.?%d*", p) or s:match("^%.%d+", p)
      local f = s:match("^%a[%w]*", p)
      if w then code[#code + 1] = w p = p + #w
      elseif f then
        if not functions[f] then unknown(T, f) end
        code[#code + 1] = "f." .. f p = p + #f
      elseif s:sub(p, p):match("[%s%(%)%^%*/%+%-]") then code[#code + 1] = s:sub(p, p):gsub("%s", " ") p = p + 1
      else stop("Term '" .. s .. "' ist nicht lesbar") end
    end
  end
  local run = load("local v, f = ... return " .. table.concat(code, " "), "=term", "t", {})
  if not run then stop("Term '" .. s .. "' ist nicht lesbar") end
  return function(i)
    local v = {}
    for k, c1 in ipairs(used) do
      v[k] = cell(c1, i)
      if type(v[k]) ~= "number" then return nil end
    end
    local ok, y = pcall(run, v, functions)
    if not ok then stop("Term '" .. s .. "' ist nicht lesbar") end
    if y ~= y or y == math.huge or y == -math.huge then return nil end
    return y
  end, s
end

local compare = {
  ["<"] = function(a, b) return a < b end, ["<="] = function(a, b) return a <= b end,
  [">"] = function(a, b) return a > b end, [">="] = function(a, b) return a >= b end,
}
-- Zahl oder Term ohne Spalten
local function value(s)
  local x = number(s)
  if x then return x end
  if s:match("^[%d%.%s%+%-%*/%^%(%)eE]+$") and s:find("%d") then return K.eval(s) end
end
-- eine Bedingung als Funktion der Zeile
local function condition(T, s)
  s = trim(strip(s))
  local parts, ops, rest = {}, {}, s
  while true do
    local a, op, b = rest:match("^([^<>=!]*)([<>=!]=?)(.*)$")
    if not a then parts[#parts + 1] = trim(rest) break end
    parts[#parts + 1], ops[#ops + 1], rest = trim(a), op, b
  end
  if #ops == 0 then
    local f = D.column(T, s)
    return function(i) return f(i) ~= nil end
  end
  if #ops == 1 and (ops[1] == "=" or ops[1] == "==" or ops[1] == "!=") then
    local f, yes = D.column(T, parts[1]), ops[1] ~= "!="
    local want = {}
    for w in (strip(parts[2]) .. "|"):gmatch("([^|]*)|") do want[#want + 1] = trim(strip(w)) end
    return function(i)
      local v, hit = f(i), false
      for _, w in ipairs(want) do
        if v == nil and w == "" or v ~= nil and (tostring(v) == w or type(v) == "number" and v == value(w)) then hit = true end
      end
      return hit == yes
    end
  end
  local side = {}
  for k, p in ipairs(parts) do
    local x = value(p)
    if x then side[k] = function() return x end else side[k] = D.column(T, p) end
  end
  for _, op in ipairs(ops) do if not compare[op] then stop("Bedingung '" .. s .. "' ist nicht lesbar") end end
  return function(i)
    for k, op in ipairs(ops) do
      local a, b = side[k](i), side[k + 1](i)
      if type(a) ~= "number" or type(b) ~= "number" or not compare[op](a, b) then return false end
    end
    return true
  end
end

local function count(v, what)
  local n = number(trim(strip(tostring(v))))
  if not n or n < 1 or n ~= math.floor(n) then stop(what .. " braucht eine natuerliche Zahl") end
  return math.floor(n)
end
function D.select(T, o)
  local C, I = {}, {}
  if type(o.where) == "string" then
    for _, s in ipairs(K.splittop(strip(o.where), ",")) do if s:find("%S") then C[#C + 1] = condition(T, s) end end
  end
  for i = 1, T.n do
    local ok = true
    for _, c in ipairs(C) do if not c(i) then ok = false break end end
    if ok then I[#I + 1] = i end
  end
  if type(o.sort) == "string" then
    local f, V, J = D.column(T, o.sort), {}, {}
    for _, i in ipairs(I) do V[i] = f(i) if V[i] ~= nil then J[#J + 1] = i end end
    table.sort(J, function(a, b)
      local u, v = V[a], V[b]
      if type(u) ~= type(v) then u, v = tostring(u), tostring(v) end
      if u == v then return a < b end
      return u < v
    end)
    I = J
  end
  if o.first then
    for i = #I, count(o.first, "first") + 1, -1 do I[i] = nil end
  end
  if o.sample then
    local n = count(o.sample, "sample")
    if n < #I then
      local r = require("hhgym-cas-num").rng(o.seed and count(o.seed, "seed") or 1)
      for i = 1, n do
        local j = i + math.floor(r.uniform() * (#I - i + 1))
        I[i], I[j] = I[j], I[i]
      end
      for i = #I, n + 1, -1 do I[i] = nil end
      table.sort(I)
    end
  end
  return I
end
return D
