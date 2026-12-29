-- hhgym-solids-calc-formulas.lua -- Volumen und Oberflaeche von Koerpern mit Rechenweg
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local F = require('hhgym-solids-calc-formulas')
--   L = F.read("cylinder, r=3, h=5 + cone, r=3, h=4")   Teile { kind =, sign = 1|-1, count =, given = { r = Text }, faces = }
--   C = F.volume(L, o), F.surface(L, o)                 bei Fehlern nil, Text
--       C.value (E-Term), C.rows (Zeilen fuer hhgym-cas-steps), C.name, C.exact, C.approx (TeX oder nil), C.missing
--       o.lang, o.digits (2), o.unit ("cm" oder nil), o.letters (true)
--   Fehlt genau ein Mass und ist V oder O angegeben, wird es berechnet: "cylinder, r=3, V=100".
--   F.kinds                                              Koerper mit Massen, Formeln und Flaechen
-- Formeln: @r steht fuer ein Mass, * fuer ein Malzeichen, das in der Formel mit Buchstaben wegfaellt.
local F = {}
local E = require("hhgym-cas-expression")
local St = require("hhgym-cas-steps")
local S = require("hhgym-cas-text")
local Q = require("hhgym-cas-rational")
local trim = S.trim
local function fail(s) error({ s }, 0) end

------------------------------------------------------------------------
-- Koerper
------------------------------------------------------------------------
-- regelmaessiges n-Eck: Flaeche und Inkreisradius
local function polygon(n)
  if n == 3 then return "\\frac{\\sqrt{3}}{4}*@a^{2}", "\\frac{\\sqrt{3}}{6}*@a"
  elseif n == 4 then return "@a^{2}", "\\frac{@a}{2}"
  elseif n == 6 then return "\\frac{3\\sqrt{3}}{2}*@a^{2}", "\\frac{\\sqrt{3}}{2}*@a" end
  return "\\frac{" .. n .. "*@a^{2}}{4*\\tan(" .. S.fmt(180 / n, 4) .. "°)}", "\\frac{@a}{2*\\tan(" .. S.fmt(180 / n, 4) .. "°)}"
end
local radius = { r = { "\\frac{@d}{2}", { "d" } } }
local function sides(g) local n = math.tointeger(tonumber(g.n or 4)) if not n or n < 3 or n > 100 then fail("n: eine ganze Zahl ab 3") end return n end
-- aux[x] = { Formel, noetige Masse }: x wird vorher berechnet, wenn es fehlt
-- V, O = { Kurzform oder nil, Formel }; faces[i] = { Name, Formel, deutsch, englisch }; hole: Flaechen einer Bohrung
local kinds = {
  cube = { de = "Würfel", en = "cube", V = { nil, "@a^{3}" }, O = { nil, "6*@a^{2}" },
    faces = { { "bottom", "@a^{2}" }, { "side", "4*@a^{2}" }, { "top", "@a^{2}" } } },
  cuboid = { de = "Quader", en = "cuboid", V = { nil, "@a*@b*@c" }, O = { nil, "2*(@a*@b+@a*@c+@b*@c)" },
    faces = { { "bottom", "@a*@b" }, { "side", "2*(@a+@b)*@c" }, { "top", "@a*@b" } } },
  prism = { de = "Prisma", en = "prism", V = { nil, "@G*@h" }, O = { nil, "2*@G+@u*@h" },
    aux = function(g) local n = sides(g) return { G = { (polygon(n)), { "a" } }, u = { n .. "*@a", { "a" } } } end,
    faces = { { "bottom", "@G" }, { "side", "@u*@h" }, { "top", "@G" } } },
  pyramid = { de = "Pyramide", en = "pyramid", V = { nil, "\\frac{1}{3}*@G*@h" }, O = { nil, "@G+\\frac{1}{2}*@u*@k" },
    aux = function(g)
      local n = sides(g)
      local A, r = polygon(n)
      return { G = { A, { "a" } }, u = { n .. "*@a", { "a" } }, k = { "\\sqrt{@h^{2}+(" .. r .. ")^{2}}", { "a", "h" } }, h = { "\\sqrt{@k^{2}-(" .. r .. ")^{2}}", { "a", "k" } } }
    end,
    faces = { { "bottom", "@G" }, { "side", "\\frac{1}{2}*@u*@k" } } },
  ["pyramid frustum"] = { de = "Pyramidenstumpf", en = "pyramid frustum", V = { nil, "\\frac{1}{3}*@h*(@a^{2}+@a*@b+@b^{2})" }, O = { nil, "@a^{2}+@b^{2}+2*(@a+@b)*@k" },
    aux = { k = { "\\sqrt{@h^{2}+(\\frac{@a-@b}{2})^{2}}", { "a", "b", "h" } } },
    faces = { { "bottom", "@a^{2}" }, { "side", "2*(@a+@b)*@k" }, { "top", "@b^{2}" } } },
  cylinder = { de = "Zylinder", en = "cylinder", V = { "G*h", "\\pi*@r^{2}*@h" }, O = { "2*G+M", "2*\\pi*@r^{2}+2*\\pi*@r*@h" }, aux = radius,
    faces = { { "bottom", "\\pi*@r^{2}" }, { "side", "2*\\pi*@r*@h" }, { "top", "\\pi*@r^{2}" } } },
  cone = { de = "Kegel", en = "cone", V = { "\\frac{1}{3}*G*h", "\\frac{1}{3}*\\pi*@r^{2}*@h" }, O = { "G+M", "\\pi*@r^{2}+\\pi*@r*@s" },
    aux = { r = radius.r, s = { "\\sqrt{@r^{2}+@h^{2}}", { "r", "h" } }, h = { "\\sqrt{@s^{2}-@r^{2}}", { "s", "r" } } },
    faces = { { "bottom", "\\pi*@r^{2}" }, { "side", "\\pi*@r*@s" } } },
  frustum = { de = "Kegelstumpf", en = "truncated cone", V = { nil, "\\frac{1}{3}*\\pi*@h*(@R^{2}+@R*@r+@r^{2})" }, O = { nil, "\\pi*@R^{2}+\\pi*@r^{2}+\\pi*@s*(@R+@r)" },
    aux = { s = { "\\sqrt{@h^{2}+(@R-@r)^{2}}", { "R", "r", "h" } } },
    faces = { { "bottom", "\\pi*@R^{2}" }, { "side", "\\pi*@s*(@R+@r)" }, { "top", "\\pi*@r^{2}" } } },
  sphere = { de = "Kugel", en = "sphere", V = { nil, "\\frac{4}{3}*\\pi*@r^{3}" }, O = { nil, "4*\\pi*@r^{2}" }, aux = radius, faces = { { "side", "4*\\pi*@r^{2}" } } },
  hemisphere = { de = "Halbkugel", en = "hemisphere", V = { nil, "\\frac{2}{3}*\\pi*@r^{3}" }, O = { nil, "3*\\pi*@r^{2}" }, aux = radius,
    faces = { { "bottom", "\\pi*@r^{2}" }, { "side", "2*\\pi*@r^{2}" } } },
  tube = { de = "Hohlzylinder", en = "hollow cylinder", V = { nil, "\\pi*(@R^{2}-@r^{2})*@h" }, O = { nil, "2*\\pi*(@R^{2}-@r^{2})+2*\\pi*(@R+@r)*@h" },
    faces = { { "bottom", "\\pi*(@R^{2}-@r^{2})" }, { "side", "2*\\pi*(@R+@r)*@h" }, { "top", "\\pi*(@R^{2}-@r^{2})" } } },
  torus = { de = "Torus", en = "torus", V = { nil, "2*\\pi^{2}*@R*@r^{2}" }, O = { nil, "4*\\pi^{2}*@R*@r" }, faces = { { "side", "4*\\pi^{2}*@R*@r" } } },
  tetrahedron = { de = "Tetraeder", en = "tetrahedron", V = { nil, "\\frac{\\sqrt{2}}{12}*@a^{3}" }, O = { nil, "\\sqrt{3}*@a^{2}" },
    faces = { { "bottom", "\\frac{\\sqrt{3}}{4}*@a^{2}" }, { "side", "\\frac{3\\sqrt{3}}{4}*@a^{2}" } } },
  octahedron = { de = "Oktaeder", en = "octahedron", V = { nil, "\\frac{\\sqrt{2}}{3}*@a^{3}" }, O = { nil, "2*\\sqrt{3}*@a^{2}" }, faces = { { "side", "2*\\sqrt{3}*@a^{2}" } } },
}
F.kinds = kinds
local facenames = { bottom = { "Grundfläche", "base" }, side = { "Mantel", "lateral surface" }, top = { "Deckfläche", "top" } }
-- Zeichen der Masse in Formeln
local symbols = { de = { k = "h_{a}" }, en = { k = "h_{a}", G = "B", u = "p" } }
local function symbol(x, o) return (symbols[o.lang] or symbols.de)[x] or x end
function F.symbol(what, o) return o.lang == "en" and what == "O" and "S" or what end

------------------------------------------------------------------------
-- Zahlen
------------------------------------------------------------------------
-- endlicher Dezimalbruch bis zu vier Stellen als Text oder nil
local function decimal(q)
  if not q then return end
  local v = Q.value(q)
  local s = ("%.4f"):format(v)
  if math.abs(v) < 1e9 and Q.parse(s) and (Q.parse(s) - q).n == 0 then return (s:gsub("0+$", ""):gsub("%.$", "")) end
end
local function comma(s, o) return o.lang == "en" and s or (s:gsub("%.", "{,}")) end
local pi = E.new("pi")
function F.tex(v, o)                       -- 45 pi, 31,25 pi, 12,5, sonst wie hhgym-cas; zweites Ergebnis: ohne Rundung lesbar
  local s = decimal(v:rational())
  if s then return comma(s, o), true end
  local p = v / pi
  s = decimal(p:rational())
  if s then return (s == "1" and "" or s == "-1" and "-" or comma(s, o)) .. "\\pi" end
  return (E.tex(v, { lang = o.lang }))
end
-- lesbares Ergebnis und Zeichen davor; Werte mit tan(36°) werden gerundet
local function readable(v, o)
  local s, exact = F.tex(v, o)
  if s:find("\\sin") or s:find("\\cos") then return comma(S.fmt(E.value(v), 4), o), "\\approx ", false end
  return s, "=", exact
end
function F.approx(v, o)
  if #E.symbols(v) > 0 then return end
  local x = E.value(v)
  if x ~= x then return end
  return comma(S.fmt(x, o.digits or 2), o)
end
local function unittex(o, k)
  if not o.unit then return "" end
  return "\\,\\text{" .. o.unit .. "}" .. (k > 1 and "^{" .. k .. "}" or "")
end

------------------------------------------------------------------------
-- Eingabe
------------------------------------------------------------------------
local allkeys = { a = 1, b = 1, c = 1, d = 1, h = 1, k = 1, n = 1, r = 1, R = 1, s = 1, G = 1, u = 1, V = 1, O = 1 }
local function part(s, sign)
  local P = S.splittop(s)
  local head = trim(P[1] or "")
  local count, kind = head:match("^(%d+)%s*%*?%s*(%a.*)$")
  kind = trim(kind or head)
  if not kinds[kind] then
    local names = {}
    for k in pairs(kinds) do names[#names + 1] = k end
    table.sort(names)
    fail("Koerper '" .. kind .. "' unbekannt; moeglich: " .. table.concat(names, ", "))
  end
  local p = { kind = kind, sign = sign, count = tonumber(count) or 1, given = {} }
  for i = 2, #P do
    local k, v = P[i]:match("^%s*(%a+)%s*=%s*(.-)%s*$")
    if k == "faces" then p.faces = S.stripbraces(v)
    elseif k and allkeys[k] then
      p.given[k] = v
    elseif trim(P[i]) ~= "" then fail("Angabe '" .. trim(P[i]) .. "' unbekannt") end
  end
  return p
end
local function read(s)
  s = S.stripbraces(s)
  local L, from, sign, i = {}, 1, 1, 1
  while true do
    local a, b, op = s:find("%s([%+%-])%s+", i)
    if not a then break end
    local name = trim(s:sub(b + 1):match("^%d*%s*%*?%s*([%a ]*)") or "")
    if kinds[name] then
      L[#L + 1] = part(s:sub(from, a), sign)
      from, sign = b + 1, op == "+" and 1 or -1
    end
    i = b
  end
  L[#L + 1] = part(s:sub(from), sign)
  return L
end
local function guard(f, ...)
  local T = table.pack(pcall(f, ...))
  if T[1] then return table.unpack(T, 2, T.n) end
  return nil, type(T[2]) == "table" and T[2][1] or tostring(T[2])
end
function F.read(s) return guard(read, s) end

------------------------------------------------------------------------
-- Rechnen
------------------------------------------------------------------------
-- grosse Klammern um Brueche
local brackets
function brackets(s)
  s = s:gsub("\\left%f[%A]", ""):gsub("\\right%f[%A]", "")
  return (s:gsub("%b()", function(b)
    local t = brackets(b:sub(2, -2))
    return t:find("\\frac") and "\\left(" .. t .. "\\right)" or "(" .. t .. ")"
  end))
end
local function letters(f, o)
  local s = f:gsub("(%d)%*(\\frac)", "%1\\cdot %2"):gsub("%*", ""):gsub("°", "^{\\circ}"):gsub("(\\%a+)@", "%1 @")
  s = s:gsub("@(%a)", function(x) return symbol(x, o) end)
  return brackets(s)
end
local function filled(f, V, o)             -- mit Zahlen, als TeX
  local s = f:gsub("%*", "\\cdot "):gsub("°", "^{\\circ}")
  s = s:gsub("(@%a)(%^?)", function(x, up)
    local v = V[x:sub(2)]
    if not v then return symbol(x:sub(2), o) .. up end
    local t = v.tex
    if t:find("[%+%-]") or up ~= "" and (t:find("\\") or t:find("%a") and #t > 1) then t = "(" .. t .. ")" end
    return t .. up
  end)
  if o.lang ~= "en" then s = s:gsub("(%d)%.(%d)", "%1{,}%2") end
  return brackets(s)
end
local function term(f, V)                  -- als Term; Masse ohne Wert bleiben als z_r stehen
  local t, err = E.parse((f:gsub("@(%a)", "(z_{%1})")))
  if not t then fail(err) end
  local env = {}
  for x, v in pairs(V) do env["z_" .. x] = v.t end
  return E.subst(t, env)
end
local function known(p, o)
  local V, used = {}, { n = true, V = true, O = true }
  local K = kinds[p.kind]
  local aux = type(K.aux) == "function" and K.aux(p.given) or K.aux or {}
  local function use(f) for x in f:gmatch("@(%a)") do used[x] = true end end
  use(K.V[2]) use(K.O[2])
  for _, A in pairs(aux) do use(A[1]) end
  for k in pairs(p.given) do if not used[k] then fail(p.kind .. ": das Mass " .. k .. " gibt es hier nicht") end end
  for k, v in pairs(p.given) do
    if k ~= "n" and k ~= "V" and k ~= "O" then
      local t, err = E.parse(v)
      if not t then fail(k .. "=" .. v .. ": " .. err) end
      if t:rational() and Q.value(t:rational()) <= 0 then fail(k .. "=" .. v .. " muss positiv sein") end
      V[k] = { t = t, tex = F.tex(t, o) }
    end
  end
  return V
end
-- Bestandteile @x einer Formel
local function needs(f)
  local T, seen = {}, {}
  for x in f:gmatch("@(%a)") do if not seen[x] then seen[x] = true T[#T + 1] = x end end
  return T
end
-- fehlende Groessen vorher berechnen; Zeilen dazu an w; liefert die Liste der Masse, die nicht zu bekommen sind
local function supply(w, f, V, aux, o, busy)
  local miss = {}
  for _, x in ipairs(needs(f)) do
    if not V[x] then
      local A = aux[x]
      busy = busy or {}
      local ok = A and not busy[x]
      if ok then
        busy[x] = true
        for _, y in ipairs(A[2]) do
          if not V[y] then ok = ok and aux[y] ~= nil and not busy[y] and #supply(w, "@" .. y, V, aux, o, busy) == 0 end
        end
        busy[x] = nil
      end
      if ok then
        local t = term(A[1], V)
        if not F.approx(t, o) and #E.symbols(t) == 0 then fail("diese Masse passen nicht zusammen") end
        local res, rel = readable(t, o)
        V[x] = { t = t, tex = res }
        local s, num = symbol(x, o), filled(A[1], V, o)
        w.open() w.put(s .. "=" .. letters(A[1], o))
        if num ~= V[x].tex and num ~= letters(A[1], o) then w.open() w.put("=" .. num) end
        w.open() w.put(rel .. res)
        w.count = w.count + 1
      else miss[#miss + 1] = x end
    end
  end
  return miss
end
local function auxof(p) local a = kinds[p.kind].aux return type(a) == "function" and a(p.given) or a or {} end

-- eine Groesse mit Kurzform, Formel, Zahlen und Ergebnis
local function quantity(w, name, short, f, V, o, k, last)
  local t = term(f, V)
  local lhs = name .. "="
  if o.letters ~= false then
    if short then w.open() w.put(lhs .. letters(o.lang == "en" and short:gsub("G", "B"):gsub("M", "L") or short, o)) lhs = "=" end
    w.open() w.put(lhs .. letters(f, o)) lhs = "="
  end
  local num = filled(f, V, o)
  local res, rel = readable(t, o)
  if num ~= res and (o.letters == false or num ~= letters(f, o)) then w.open() w.put(lhs .. num) lhs = "=" end
  if o.letters == false or num == res or res ~= letters(f, o) then w.open() w.put((lhs == "=" and rel or name .. rel) .. res .. (last and unittex(o, k) or "")) end
  return t
end
local function finish(w, C, t, o, k)
  local s, rel, exact = readable(t, o)
  C.value, C.exact, C.unit = t, s, unittex(o, k)
  if not exact and rel ~= "=" then w.L[#w.L] = nil end      -- die letzte Zeile war schon gerundet
  if not exact then
    C.approx = F.approx(t, o)
    if C.approx then w.open() w.put((#w.L == 0 and C.name or "") .. "\\approx " .. C.approx .. unittex(o, k)) end
  end
  C.rows = w.rows()
  return C
end
-- fehlendes Mass aus V oder O: a x^m + b = Wert
local function inverse(p, what, o)
  local K, V = kinds[p.kind], known(p, o)
  local w = St.lines()
  w.count = 0
  local f = K[what][2]
  local miss = supply(w, f, V, auxof(p), o)
  if #miss ~= 1 then fail("genau ein Mass darf fehlen") end
  local x = miss[1]
  local total, err = E.parse(p.given[what])
  if not total then fail(err) end
  local t = term(f, V)
  local P, m = E.poly(t, "z_" .. x)
  if not P then fail("nach " .. x .. " laesst sich hier nicht aufloesen") end
  for i = 1, m - 1 do if not P[i]:iszero() then fail("nach " .. x .. " laesst sich hier nicht aufloesen") end end
  local name, xs = F.symbol(what, o), symbol(x, o)
  local tt = F.tex(total, o)
  w.open() w.put(name .. "=" .. letters(f, o))
  if w.count > 0 then w.comment(St.word(o, "Einsetzen und nach $" .. xs .. "$ auflösen:", "Substitute and solve for $" .. xs .. "$:")) else w.open() end
  local a, b = P[m], P[0]
  local up = xs .. (m > 1 and "^{" .. m .. "}" or "")
  local at = F.tex(a, o)
  local lead = (a == E.new(1) and "" or at .. (at:find("\\%a+$") and " " or "")) .. up
  local num = filled(f, V, o)
  if num:gsub("\\cdot ", "") ~= lead then w.put(tt .. "=" .. num) w.open() end
  w.put(tt .. "=" .. lead .. (b:iszero() and "" or "+" .. F.tex(b, o)))
  local rest = total
  if not b:iszero() then
    w.note("-" .. F.tex(b, o))
    rest = total - b
    w.put(F.tex(rest, o) .. "=" .. lead)
  end
  local v = rest / a
  if a ~= E.new(1) then
    w.note("{:}\\," .. ((at:find("[%+%-]") or at:find("\\")) and at ~= "\\pi" and brackets("(" .. at .. ")") or at))
    w.put(up .. "=" .. F.tex(v, o))
  end
  if m > 1 then
    w.note(m == 2 and "\\sqrt{\\phantom{x}}" or "\\sqrt[" .. m .. "]{\\phantom{x}}")
    v = m == 2 and E.apply("sqrt", v) or E.apply("root", v, E.new(m))
    w.put(xs .. "=" .. F.tex(v, o))
  end
  if #E.symbols(v) == 0 and not (E.value(v) > 0) then fail("dazu gibt es keinen solchen Koerper") end
  local C = { name = xs, missing = x }
  local L = w.L
  local row = L[#L]
  finish(w, C, v, o, 1)
  if not C.approx then row.s = row.s .. unittex(o, 1) end
  return C
end

local function title(p, o) return o.lang == "en" and kinds[p.kind].en or kinds[p.kind].de end
local function sum(T)                      -- { {Vorzeichen, Anzahl, Text} }
  local s = ""
  for i, x in ipairs(T) do
    local k = x[2] == 1 and "" or x[2] .. (x[3]:find("^[AV]_") and "" or "\\cdot ")
    s = s .. (x[1] < 0 and "-" or i > 1 and "+" or "") .. k .. (x[3]:find("^%-") and "(" .. x[3] .. ")" or x[3])
  end
  return s
end
local function total(w, name, T, o, k)     -- T: { Vorzeichen, Anzahl, Name, Term }
  local A, B, t = {}, {}, E.new(0)
  for i, x in ipairs(T) do
    A[i], B[i] = { x[1], x[2], x[3] }, { x[1], x[2], (readable(x[4], o)) }
    t = t + E.new(x[1] * x[2]) * x[4]
  end
  w.comment(St.word(o, "Zusammen:", "Total:"))
  w.open() w.put(name .. "=" .. sum(A))
  w.open() w.put("=" .. sum(B))
  local s, rel, exact = readable(t, o)
  if s ~= sum(B) then w.open() w.put(rel .. s .. (exact and unittex(o, k) or "")) end
  return t
end

local function volume(L, o)
  if #L == 1 and L[1].given.V then return inverse(L[1], "V", o) end
  local w, C, T = St.lines(), { name = "V" }, {}
  w.count = 0
  local many = #L > 1 or L[1].count > 1
  for i, p in ipairs(L) do
    local K, V = kinds[p.kind], known(p, o)
    if many then w.comment(title(p, o) .. ":") end
    local miss = supply(w, K.V[2], V, auxof(p), o)
    if #miss > 0 then fail(p.kind .. ": es fehlt " .. table.concat(miss, ", ")) end
    local name = many and #L > 1 and "V_{" .. i .. "}" or many and "V_{1}" or "V"
    local _, exact = F.tex(term(K.V[2], V), o)
    T[i] = { p.sign, p.count, name, quantity(w, name, K.V[1], K.V[2], V, o, 3, not many and exact) }
  end
  local t = many and total(w, "V", T, o, 3) or T[1][4]
  return finish(w, C, t, o, 3)
end
function F.volume(L, o) return guard(volume, L, o or {}) end

local function surface(L, o)
  if #L == 1 and L[1].given.O then return inverse(L[1], "O", o) end
  local w, name = St.lines(), F.symbol("O", o)
  local C, T, n = { name = name }, {}, 0
  w.count = 0
  local many = #L > 1 or L[1].count > 1 or L[1].faces
  for _, p in ipairs(L) do
    local K, V = kinds[p.kind], known(p, o)
    local aux = auxof(p)
    if not many then
      local miss = supply(w, K.O[2], V, aux, o)
      if #miss > 0 then fail(p.kind .. ": es fehlt " .. table.concat(miss, ", ")) end
      local _, exact = F.tex(term(K.O[2], V), o)
      T[1] = { 1, 1, name, quantity(w, name, K.O[1], K.O[2], V, o, 2, exact) }
    else
      -- eine Bohrung nimmt Grund- und Deckflaeche weg und bringt ihren Mantel dazu
      local want, order = {}, {}
      if p.faces then
        for _, x in ipairs(S.splittop(p.faces)) do
          x = trim(x)
          local m, k = x:match("^([%+%-]?)%s*(%a+)$")
          if not facenames[k] then fail("faces: moeglich sind bottom, side, top, auch mit Minus davor") end
          want[k] = m == "-" and -1 or 1
        end
      else for _, f in ipairs(K.faces) do want[f[1]] = (p.sign < 0 and f[1] ~= "side") and -1 or 1 end end
      if #L > 1 and p.sign > 0 and not p.faces and L.first then C.touching = true end
      if p.sign > 0 then L.first = true end
      -- gleiche Grund- und Deckflaechen zusammenfassen
      for _, f in ipairs(K.faces) do
        if want[f[1]] then
          local same
          for _, g in ipairs(order) do if g.f == f[2] and g.sign == want[f[1]] then same = g end end
          if same then same.count = same.count + 1 same.names[#same.names + 1] = f[1]
          else order[#order + 1] = { f = f[2], sign = want[f[1]], count = 1, names = { f[1] } } end
          want[f[1]] = nil
        end
      end
      if next(want) then fail(p.kind .. " hat keine Flaeche " .. next(want)) end
      for _, g in ipairs(order) do
        local names = {}
        for i, x in ipairs(g.names) do names[i] = facenames[x][o.lang == "en" and 2 or 1] end
        w.comment(title(p, o) .. ", " .. table.concat(names, St.word(o, " und ", " and ")) .. ":")
        local miss = supply(w, g.f, V, aux, o)
        if #miss > 0 then fail(p.kind .. ": es fehlt " .. table.concat(miss, ", ")) end
        n = n + 1
        T[n] = { g.sign, g.count * p.count, "A_{" .. n .. "}", quantity(w, "A_{" .. n .. "}", nil, g.f, V, o, 2) }
      end
    end
  end
  local t = many and total(w, name, T, o, 2) or T[1][4]
  return finish(w, C, t, o, 2)
end
function F.surface(L, o) return guard(surface, L, o or {}) end
return F
