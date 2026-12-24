-- hhgym-sets-divisors.lua -- Teiler, Vielfache und Primfaktoren als Mengen (Bibliothek divisors)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Rechnung: hhgym-base-divisors.lua
local X = {}
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local N = require("hhgym-base-divisors")
local warn = K.warner("hhgym-sets")

local function numbers(s, quiet)
  local L = {}
  for _, e in ipairs(K.splittop(K.stripbraces(s))) do
    if K.trim(e) ~= "" then
      local v = K.eval(e)
      v = v and math.tointeger(v)
      if v and v >= 1 and v < 1e12 then L[#L + 1] = v
      elseif not quiet then warn("'" .. K.trim(e) .. "' ist keine natuerliche Zahl ab 1") end
    end
  end
  return L
end
X.numbers = numbers
-- Ergebniszeile: ggT und kgV mit ihren Primfaktoren
local function gcdname(en) return en and "\\gcd" or "\\operatorname{ggT}" end
local function lcmname(en) return en and "\\operatorname{lcm}" or "\\operatorname{kgV}" end
local function plain(L) local t = {} for i, n in ipairs(L) do t[i] = tostring(n) end return t end
local function args(L, en) return "(" .. table.concat(plain(L), en and ",\\," or ";\\,") .. ")" end
function X.value(kind, list, lang, form)
  local L, en = numbers(list), lang == "en"
  if #L == 0 then return "\\text{??}" end
  local v = N[kind](L)
  if not v then warn("kgV von " .. list .. " ist zu gross") return "\\text{??}" end
  if form == "" then return tostring(v) end
  local head = (kind == "gcd" and gcdname or lcmname)(en) .. args(L, en) .. "="
  local p = N.power(N.factors(v))
  return head .. (form == "steps" and p ~= tostring(v) and p .. "=" or "") .. v
end
function X.factorization(n)
  local L = numbers(n)
  return L[1] and N.power(N.factors(L[1])) or "\\text{??}"
end
local function braces(L, sep) return #L == 0 and "\\emptyset" or "\\{" .. table.concat(L, sep .. "\\,\\allowbreak ") .. "\\}" end
local function seps(lang) return lang == "en" and "," or ";" end
-- gemeinsame Teiler, Primfaktoren (einfach oder mit Wiederholung), Vielfache bis max
function X.set(kind, list, lang, o)
  local L, m = numbers(list), K.parse(o).map
  if #L == 0 then return "\\text{??}" end
  local S, dots = nil, false
  if kind == "divisors" then S = N.divisors(N.gcd(L))
  elseif kind == "primes" then
    local all = K.bool(m.multiple, false)
    if #L == 1 or not all then S = N.primes(N.gcd(L), not all)
    else S = N.primes(N.gcd(L)) end
  else
    local v = N.lcm(L)
    S = {}
    local top = m.max and K.eval(m.max)
    local n = K.eval(m.n) or 6
    if v then
      for i = 1, top and math.min(500, top // v) or n do S[i] = math.tointeger(i * v) end
    end
    if not top then dots = true end
  end
  S = plain(S)
  if dots then S[#S + 1] = "\\dots" end
  local text = braces(S, seps(lang))
  if m.name then
    local h = {}
    local letter = kind == "divisors" and (lang == "en" and "D" or "T") or kind == "primes" and "P" or (lang == "en" and "M" or "V")
    if m.name ~= true then letter = m.name end
    for i, n in ipairs(L) do h[i] = letter .. "_{" .. n .. "}" end
    text = table.concat(h, "\\cap ") .. "=" .. text
  end
  return text
end

-- Zeichnen in der Szene, deren Mengen zu den Zahlen gehoeren
local known = D.set("solution;show;max;result;highlight")
function X.draw(q, C, out, elements)
  local m, rest = D.split(q.opts, known)
  local L, en = numbers(q.args[1]), q.args[2] == "en"
  if #L ~= C.n or C.n > 3 or C.n < 1 then warn("setsFactors: eine bis drei Zahlen, je Menge eine") return end
  local show = m.show or "factors"
  local cell, mark = {}, nil
  local high = K.bool(m.highlight, true)
  local all = (1 << C.n) - 1
  if show == "factors" then
    for c, P in pairs(N.cells(L)) do cell[c] = plain(P) end
  else
    local g, v = N.gcd(L), N.lcm(L)
    local seen, top = {}, K.eval(m.max)
    local function code(x)
      local c = 0
      for i, n in ipairs(L) do if (show == "divisors" and n % x or x % n) == 0 then c = c | 1 << (i - 1) end end
      return c
    end
    if show == "multiples" then
      top = top or math.min(v or 1e9, 6 * math.max(table.unpack(L)))
      for x = 1, math.min(top, 1000) do
        local c = code(x)
        if c > 0 or (C.frame and m.max) then cell[c] = cell[c] or {}; table.insert(cell[c], tostring(math.tointeger(x))) end
      end
      mark = tostring(v)
    elseif show == "divisors" then
      local list = {}
      for _, n in ipairs(L) do for _, d in ipairs(N.divisors(n)) do if not seen[d] then seen[d] = true; list[#list + 1] = d end end end
      if C.frame and m.max and top then for x = 1, math.min(top, 1000) do if not seen[x] then list[#list + 1] = math.tointeger(x) end end end
      table.sort(list)
      for _, d in ipairs(list) do local c = code(d); cell[c] = cell[c] or {}; table.insert(cell[c], tostring(d)) end
      mark = tostring(g)
    else warn("show=" .. show .. ": factors, divisors oder multiples") return end
  end
  q.cell = cell
  if high and mark and C.n > 1 then q.mark = function(c, e) return c == all and e == mark end end
  local o = {}
  for _, k in ipairs({ "solution" }) do if m[k] ~= nil then o[#o + 1] = k .. "=" .. tostring(m[k]) end end
  local opts = q.opts
  q.opts = table.concat(o, ",") .. (rest ~= "" and "," .. rest or "")
  elements(q, C)
  q.opts = opts
  if m.result and C.n > 1 then
    local r = m.result == true and "gcd,lcm" or m.result
    local t = {}
    for w in r:gmatch("%a+") do
      if w == "gcd" or w == "lcm" then
        t[#t + 1] = "$" .. X.value(w, q.args[1], q.args[2], show == "factors" and "steps" or "short") .. "$"
      elseif w ~= "true" then warn("result=" .. r .. ": gcd, lcm oder beide") end
    end
    local b = C.frame and C.box or C.inner
    out:node("sets result", { (b[1] + b[3]) / 2, b[2] - 0.1 }, table.concat(t, "\\\\"))
  end
end
return X
