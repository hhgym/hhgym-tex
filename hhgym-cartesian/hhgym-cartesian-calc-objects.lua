-- hhgym-cartesian-calc-objects.lua -- Punkte und Vektoren festlegen, damit rechnen, Rechenwege
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local O = require('hhgym-cartesian-calc-objects')
-- Objekte liegen unter ihrem Namen in hhgym-cas (B.names, Spaltenmatrix), also auch fuer \casMatrix, \casSystem und die
-- anderen hhgym-Pakete. Grosser Anfangsbuchstabe: Punkt, kleiner: Vektor. O ist der Ursprung.
--   O.define("A=(1,2,3), B=(4,0,1), a=AB, w=2a-(1,0,1), k=2", o)     Zahlen und Terme (k) gehen auch
--   O.clear("A,B")                 Namen freigeben;  O.kind(name)  "point" | "vector" | "matrix" | "number" | nil
--   O.vector(s, o)                 Koordinaten { Term, .. } zu "2a-3AB", "(1,2,k)", "A"
--   O.terms(s, o)                  Linearkombination { { f = Faktor, v = Koordinaten, tex =, name = }, .. }
--   O.floats(v)                    Lua-Zahlen; Fehler, wenn ein Parameter offen ist
--   O.system(v, V)                 erweiterte Matrix zu x1 V1 + x2 V2 + .. = v, Eintraege wie in hhgym-cas-matrix
-- Formeln:  O.nametex(s), O.columntex(v, o), O.pointtex(name, v, o), O.sumtex(L, o), O.numtex(t, o)
-- Rechenwege: { rows = Zeilen fuer hhgym-cas-steps, value = Term oder Koordinaten, tex = Ergebnis, approx = Text oder nil }
--   O.combine(s, o), O.connect("A", "B", o), O.length("a" oder "AB", o), O.unit("a", o)
--   O.divide("A", "B", t, o)       Punkt A + t AB;  t = nil: Mittelpunkt;  o.name: Name des Punkts
--   O.linear({ { Faktor, Formel }, .. }, o)    Formel der Summe ohne die Summanden mit Faktor 0
--   O.decompose(s, { "a", "b" }, o)    v als Linearkombination; .kind = "none" | "unique" | "infinite", .x, .matrix
-- o: lang, digits (2), names = Buchstaben der Koeffizienten.  Fehler: error({ Text })
local O = {}
local B = require("hhgym-cas-latex")
local E = require("hhgym-cas-expression")
local L = require("hhgym-cas-linalg")
local Q = require("hhgym-cas-rational")
local St = require("hhgym-cas-steps")
local S = require("hhgym-cas-text")
local trim = S.trim
local kinds = {}
O.kinds = kinds
O.shown = {}                               -- Formel zu einem Namen, etwa E_m1 -> E_{-1}
local function fail(s) error({ s }, 0) end
O.fail = fail
-- ruft f auf; bei Fehlern nil, Text
function O.guarded(f, ...)
  local r = table.pack(pcall(f, ...))
  if r[1] then return table.unpack(r, 2, r.n) end
  local e = r[2]
  if type(e) == "table" then return nil, tostring(e[1]) end
  error(e, 0)
end

------------------------------------------------------------------------
-- Namen
------------------------------------------------------------------------
local function ismatrix(v) return type(v) == "table" and not E.is(v) and type(v[1]) == "table" end
local reserved = { e = 1, i = 1, pi = 1 }
local function capital(n) return n:find("^%u") ~= nil end
local function column(v) local r = {} for i, x in ipairs(v) do r[i] = { E.is(x) and x:rational() or x } end return r end
local function coordinates(M) local r = {} for i, z in ipairs(M) do r[i] = E.new(z[1]) end return r end
local function known(n)
  local v = B.names[n]
  if ismatrix(v) then return #v[1] == 1 and coordinates(v) or nil end
end
function O.kind(n)
  local v = B.names[n]
  if v == nil then return n == "O" and "point" or nil end
  if not ismatrix(v) then return "number" end
  if #v[1] > 1 then return "matrix" end
  return kinds[n] or capital(n) and "point" or "vector"
end
local function scalars()
  local r = {}
  for k, v in pairs(B.names) do if E.is(v) then r[k] = v end end
  return r
end
O.scalars = scalars
O.forget = function() end                  -- Bibliothek planes: Name ist keine Gerade oder Ebene mehr
local function term(s, o)
  local t, err = E.parse(s, { names = scalars(), lang = o and o.lang })
  if not t then fail(err or "nicht lesbar: " .. s) end
  return t
end
function O.set(name, v, kind)
  if not name:find("^%a[%w_]*$") then fail("'" .. name .. "' ist kein Name (Buchstabe, dann Buchstaben, Ziffern und _)") end
  if reserved[name] then fail("der Name " .. name .. " ist vergeben") end
  if name == "O" then fail("O ist der Ursprung") end
  B.names[name], kinds[name] = column(v), kind
  O.forget(name)
end
function O.clear(s)
  for _, n in ipairs(S.splittop(s, ",")) do n = trim(n) B.names[n], kinds[n] = nil, nil O.forget(n) end
end

------------------------------------------------------------------------
-- Eingabe
------------------------------------------------------------------------
-- "(1,2,3)", "(1;2;3)", "(1|2|3)" als Liste von Termen, sonst nil
local function literal(s, o)
  local inner = trim(s):match("^(%b())$")
  if not inner then return nil end
  inner = inner:sub(2, -2)
  local sep = #S.splittop(inner, ";") > 1 and ";" or nil
  if not sep and #S.splittop(inner, ",") > 1 then sep = "," end
  local P
  if sep then P = S.splittop(inner, sep)
  else                                     -- (1|2|3); Betraege gehen nur mit , oder ;
    P = {}
    for x in (inner .. "|"):gmatch("([^|]*)|") do P[#P + 1] = x end
    if #P < 2 then return nil end
  end
  if #P > 3 then fail("zwei oder drei Koordinaten erwartet, nicht " .. #P) end
  local v = {}
  for i, x in ipairs(P) do
    if trim(x) == "" then fail("eine Koordinate fehlt: " .. s) end
    v[i] = term(x, o)
  end
  return v
end
-- Name eines Objekts oder zweier Punkte: Koordinaten (false: Ursprung), Formel, Art
local function object(w)
  if w == "O" then return false, "\\overrightarrow{OO}", "point" end
  local v = known(w)
  if v then return v, nil, O.kind(w) end
  for i = 1, #w - 1 do
    local p, q = w:sub(1, i), w:sub(i + 1)
    if capital(p) and capital(q) and (p == "O" or known(p)) and (q == "O" or known(q)) then
      local a, b = known(p), known(q)
      if not a and not b then return nil end
      if a and b and #a ~= #b then fail(p .. " und " .. q .. " haben verschieden viele Koordinaten") end
      local r = {}
      for j = 1, #(a or b) do r[j] = (b and b[j] or E.new(0)) - (a and a[j] or E.new(0)) end
      return r, nil, "vector", p, q
    end
  end
end
function O.nametex(w)
  if O.shown[w] then return O.shown[w] end
  local _, _, kind, p, q = object(w)
  local function sub(n) return (n:gsub("^(%a)_?(%d+)$", "%1_{%2}"):gsub("_([^{].*)$", "_{%1}")) end
  if p then return "\\overrightarrow{" .. sub(p) .. sub(q) .. "}" end
  if kind == "point" or capital(w) then return sub(w) end
  local a, b = w:match("^(%a+)_?(%w*)$")
  return "\\vec{" .. (a or w) .. "}" .. (b and b ~= "" and "_{" .. b .. "}" or "")
end
-- Punkt als Summand: Ortsvektor
local function arrowtex(w) return O.kind(w) == "point" and "\\overrightarrow{O" .. O.nametex(w) .. "}" or O.nametex(w) end
O.arrowtex = arrowtex

-- Summanden auf der obersten Ebene: { "+", "2a" }, ..
local function summands(s)
  local r, depth, from, sign = {}, 0, 1, "+"
  local function close(to)
    local x = trim(s:sub(from, to))
    if x ~= "" then r[#r + 1] = { sign, x } elseif #r > 0 then fail("nicht lesbar: " .. s) end
  end
  for i = 1, #s do
    local c = s:sub(i, i)
    if c == "(" then depth = depth + 1 elseif c == ")" then depth = depth - 1
    elseif depth == 0 and (c == "+" or c == "-") then
      local before = trim(s:sub(from, i - 1))
      if not before:find("[%*/^]$") then
        if before ~= "" or #r > 0 then close(i - 1) end
        sign, from = c, i + 1
      end
    end
  end
  if depth ~= 0 then fail("eine Klammer ist nicht geschlossen: " .. s) end
  close(#s)
  return r
end
function O.terms(s, o)
  s = trim(S.stripbraces(s)):gsub("%+%s*%-", "-"):gsub("%-%s*%-", "+")
  local T, n = {}, nil
  for _, z in ipairs(summands(s)) do
    local x, f, v, tex, name, kind = z[2], nil, nil, nil, nil, nil
    local head, tail = x:match("^(.-)(%b())$")
    if tail then
      v = literal(tail, o)
      if v then f, tex = head, nil end
    end
    if not v then
      head, tail = x:match("^(.-)(%a[%w_]*)$")
      while tail and not v do              -- ra: r mal a
        local w, _, k = object(tail)
        if w == false then v, kind = {}, "origin"
        elseif w then v, kind = w, k end
        if v then f, name, tex = head, tail, arrowtex(tail)
        else
          head, tail = head .. tail:sub(1, 1), tail:sub(2)
          tail = tail:match("^%a[%w_]*$")
        end
      end
    end
    if not v then fail("'" .. x .. "' ist kein Vektor: zuerst festlegen oder als (1,2,3) schreiben") end
    f = trim(f):gsub("%*$", "")
    local k = f == "" and E.new(1) or term(f, o)
    if z[1] == "-" then k = -k end
    if n and #v > 0 and #v ~= n then fail("verschieden viele Koordinaten in " .. s) end
    if #v > 0 then n = #v end
    T[#T + 1] = { f = k, v = v, tex = tex, name = name, kind = kind }
  end
  if #T == 0 then fail("hier fehlt ein Vektor") end
  for _, t in ipairs(T) do if #t.v == 0 then for i = 1, n or 3 do t.v[i] = E.new(0) end end end
  return T
end
local function sum(T)
  local r = {}
  for i = 1, #T[1].v do
    r[i] = E.new(0)
    for _, t in ipairs(T) do r[i] = r[i] + t.f * t.v[i] end
  end
  return r
end
function O.vector(s, o) return sum(O.terms(s, o)) end
function O.floats(v)
  local r = {}
  for i, t in ipairs(v) do
    local S_ = E.symbols(t)
    if #S_ > 0 then fail("zum Zeichnen fehlt ein Wert für " .. S_[1]) end
    r[i] = E.value(t)
    if r[i] ~= r[i] then fail("eine Koordinate ist keine reelle Zahl") end
  end
  return r
end
-- name = Wert
function O.define(s, o)
  local N = {}
  for _, x in ipairs(S.splittop(s, ",")) do
    if trim(x) ~= "" then
      local n, w = x:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
      if not n then fail("Name=Wert erwartet, nicht '" .. trim(x) .. "'") end
      local ok, v = pcall(O.vector, w, o)
      if ok then O.set(n, v)
      else
        local t = not literal(w, o) and E.parse(w, { names = scalars() })
        -- a=2b mit unbekanntem b ist kein Term, sondern ein Versehen
        if not t or #E.symbols(t) > 0 then error(v, 0) end
        if reserved[n] or n == "O" then fail("der Name " .. n .. " ist vergeben") end
        B.names[n], kinds[n] = t, nil
        O.forget(n)
      end
      N[#N + 1] = n
    end
  end
  return N
end

------------------------------------------------------------------------
-- Formeln
------------------------------------------------------------------------
local function numtex(t, o) return (E.tex(E.new(t), { lang = o and o.lang })) end
O.numtex = numtex
function O.columntex(v, o) return L.vectortex(v, { lang = o and o.lang }) end
local columntex = O.columntex
local function plaincolumn(T) return "\\left(\\begin{array}{@{\\,}c@{\\,}}" .. table.concat(T, "\\\\") .. "\\end{array}\\right)" end
function O.pointtex(name, v, o)
  local T = {}
  for i, t in ipairs(v) do T[i] = numtex(t, o) end
  local s = table.concat(T, "\\,|\\,")
  return (name and O.nametex(name) or "") .. (s:find("\\frac") and "\\left(" .. s .. "\\right)" or "(" .. s .. ")")
end
-- Term, wo nur ein Faktor stehen darf
local function compound(s) return s:gsub("%b{}", ""):gsub("%b()", ""):find(".[+-]") ~= nil end
local function negative(s) return s:sub(1, 1) == "-" end
local function guard(s) return (negative(s) or compound(s)) and "\\left(" .. s .. "\\right)" or s end
O.guard, O.term = guard, term
-- Summe von Faktor mal Formel
local function sumtex(P, o)
  local r = ""
  for i, p in ipairs(P) do
    local f = numtex(p[1], o)
    local s, sign = p[2], "+"
    if compound(f) then f = "\\left(" .. f .. "\\right)"
    elseif negative(f) then sign, f = "-", f:sub(2) end
    if f == "1" then f = "" elseif f ~= "" and s:sub(1, 5) == "\\left" then f = f .. "\\cdot " end
    r = r .. (i == 1 and sign == "+" and "" or sign) .. f .. s
  end
  return r
end
-- dasselbe ohne Nullen, "0" wenn nichts uebrig bleibt
function O.linear(P, o)
  local r = {}
  for _, p in ipairs(P) do if not E.new(p[1]):iszero() then r[#r + 1] = { E.new(p[1]), p[2] } end end
  return #r > 0 and sumtex(r, o) or "0"
end
function O.sumtex(T, o)
  local P = {}
  for i, t in ipairs(T) do P[i] = { t.f, t.tex or columntex(t.v, o) } end
  return sumtex(P, o)
end
local function comma(s, o) return o.lang == "en" and s or (s:gsub("%.", "{,}")) end
-- Naeherung, wenn der Term keine Bruchzahl ist und keinen Parameter hat
local function approx(t, o)
  if t:rational() or #E.symbols(t) > 0 then return end
  local x = E.value(t)
  if x == x then return comma(S.fmt(x, o.digits or 2), o) end
end
O.approximate, O.comma, O.plaincolumn, O.chain = approx, comma, plaincolumn, chain
-- Zeilen a = b = c; gleiche Formeln nur einmal
local function chain(left, T)
  local rows, last = {}, nil
  for _, s in ipairs(T) do
    if s ~= last then rows[#rows + 1] = { s = (#rows == 0 and left or "") .. "=" .. s } end
    last = s
  end
  return rows
end
local function append(R, rows) for _, r in ipairs(rows) do R[#R + 1] = r end return R end

------------------------------------------------------------------------
-- Rechenwege
------------------------------------------------------------------------
function O.combine(s, o)
  o = o or {}
  local name, w = s:match("^%s*([%w_]+)%s*=(.*)$")
  local T = O.terms(w or s, o)
  local v = sum(T)
  local P, D = {}, {}
  for i, t in ipairs(T) do
    P[i] = { t.f, columntex(t.v, o) }
    D[i] = { E.new(1), columntex(L.scale(t.f, t.v), o) }
    local r = t.f:rational()
    if r and r.n < 0 then D[i] = { E.new(-1), columntex(L.scale(-t.f, t.v), o) } end
  end
  if #T == 1 then D = { { E.new(1), columntex(v, o) } } end
  local head = O.sumtex(T, o)
  local rows = chain(name and (capital(name) and "\\overrightarrow{O" .. O.nametex(name) .. "}" or O.nametex(name)) .. "=" .. head or head, { sumtex(P, o), sumtex(D, o), columntex(v, o) })
  if head == sumtex(P, o) then rows = chain(name and O.nametex(name) or head, { sumtex(P, o), sumtex(D, o), columntex(v, o) }) if not name then table.remove(rows, 1) rows[1] = rows[1] and { s = head .. rows[1].s } or { s = head } end end
  if name then O.set(name, v) end
  return { rows = rows, value = v, tex = columntex(v, o), name = name and O.nametex(name) or head }
end
local function ends(w)                     -- AB: A, B
  local _, _, _, p, q = object(w)
  return p, q
end
local function point(n) return n == "O" and "origin" or known(n) or fail("den Punkt " .. n .. " gibt es nicht") end
function O.connect(p, q, o)
  o = o or {}
  local a, b = point(p), point(q)
  if a == "origin" and b == "origin" then fail("zwei verschiedene Punkte erwartet") end
  local v = O.vector(p .. q, o)
  local left = O.nametex(p .. q)
  local T = {}
  if a == "origin" then T[1] = columntex(v, o)
  else
    if b == "origin" then b = {} for i = 1, #a do b[i] = E.new(0) end end
    local C = {}
    for i = 1, #v do C[i] = numtex(b[i], o) .. "-" .. guard(numtex(a[i], o)) end
    T = { plaincolumn(C), columntex(v, o) }
  end
  return { rows = chain(left, T), value = v, tex = columntex(v, o), name = left }
end
-- Betrag; mit zwei Punkten steht der Verbindungsvektor davor
function O.length(s, o)
  o = o or {}
  local rows = {}
  local w = trim(s)
  local p, q = ends(w)
  local T = O.terms(w, o)
  local v = sum(T)
  local name
  if p then
    name = O.nametex(w)
    append(rows, O.connect(p, q, o).rows)
  elseif #T == 1 and T[1].tex and T[1].f == E.new(1) then name = T[1].tex
  else
    name = O.sumtex(T, o)
    if #T > 1 or T[1].tex then append(rows, O.combine(w, o).rows) end
  end
  local C = {}
  for i, t in ipairs(v) do C[i] = guard(numtex(t, o)) if C[i]:find("^\\frac") then C[i] = "\\left(" .. C[i] .. "\\right)" end C[i] = C[i] .. "^{2}" end
  local square, value = L.dot(v, v), nil
  square = E.new(square)
  value = E.apply("sqrt", square)
  local left = "\\left|" .. name .. "\\right|"
  local vt = numtex(value, o)
  append(rows, chain(left, { "\\sqrt{" .. table.concat(C, "+") .. "}", "\\sqrt{" .. numtex(square, o) .. "}", vt }))
  local a = approx(value, o)
  if a then rows[#rows + 1] = { s = "\\approx " .. a } end
  return { rows = rows, value = value, tex = vt, approx = a, name = left }
end
function O.unit(s, o)
  o = o or {}
  local l = O.length(s, o)
  if l.value:iszero() then fail("der Nullvektor hat keinen Einheitsvektor") end
  local v = O.vector(s, o)
  local u = L.scale(E.new(1) / l.value, v)
  local w = trim(s)
  local a, b = w:match("^(%l)_?(%w*)$")
  local left = a and "\\vec{" .. a .. "}_{" .. b .. "0}" or "\\vec{e}"
  local name = l.name:sub(7, -8)           -- ohne \left| und \right|
  local rows = append(l.rows, chain(left, { "\\frac{1}{" .. l.name .. "}\\cdot " .. name, "\\frac{1}{" .. l.tex .. "}\\cdot " .. columntex(v, o), columntex(u, o) }))
  return { rows = rows, value = u, tex = columntex(u, o), name = left }
end
function O.divide(p, q, t, o)
  o = o or {}
  local a, b = point(p), point(q)
  local d = O.vector(p .. q, o)
  local zero = {}
  for i = 1, #d do zero[i] = E.new(0) end
  if a == "origin" then a = zero end
  if b == "origin" then b = zero end
  local M = o.name and trim(o.name) or t and "T" or "M"
  local k = t and term(t, o) or E.new("1/2")
  local v = L.add(a, L.scale(k, d))
  local left = "\\overrightarrow{O" .. O.nametex(M) .. "}"
  local rows
  if not t then
    local s = numtex(k, o) .. "\\cdot "
    rows = chain(left, { s .. "\\left(\\overrightarrow{O" .. O.nametex(p) .. "}+\\overrightarrow{O" .. O.nametex(q) .. "}\\right)",
      s .. "\\left(" .. columntex(a, o) .. "+" .. columntex(b, o) .. "\\right)", columntex(v, o) })
  else
    rows = chain(left, { sumtex({ { E.new(1), "\\overrightarrow{O" .. O.nametex(p) .. "}" }, { k, "\\overrightarrow{" .. O.nametex(p) .. O.nametex(q) .. "}" } }, o),
      sumtex({ { E.new(1), columntex(a, o) }, { k, columntex(d, o) } }, o), columntex(v, o) })
  end
  O.set(M, v, "point")
  return { rows = rows, value = v, tex = O.pointtex(M, v, o), name = left, point = true }
end

-- erweiterte Matrix: Spalten V[1], V[2], .. und rechts v
function O.system(v, V)
  local A = {}
  for i, x in ipairs(v) do
    A[i] = {}
    for j, w in ipairs(V) do
      if #w ~= #v then fail("die Vektoren haben verschieden viele Koordinaten") end
      A[i][j] = w[i]:rational() or w[i]
    end
    A[i][#V + 1] = x:rational() or x
  end
  return A
end
local letters = { "r", "s", "t", "u" }
function O.decompose(s, W, o)
  o = o or {}
  if #W < 1 or #W > 4 then fail("ein bis vier Vektoren erwartet") end
  local N = o.names and S.splittop(S.stripbraces(o.names), ",") or letters
  local v, V, P, C, U = O.vector(s, o), {}, {}, {}, {}
  for j, w in ipairs(W) do
    V[j] = O.vector(w, o)
    U[j] = trim(N[j] or fail("names: " .. #W .. " Buchstaben erwartet"))
    if not U[j]:find("^%a$") then fail("names: einzelne Buchstaben erwartet, nicht " .. U[j]) end
    local T = O.terms(w, o)
    local x = O.sumtex(T, o)
    if #T > 1 or T[1].f ~= E.new(1) then x = "\\left(" .. x .. "\\right)" end
    P[j] = { E.var(U[j]), x }
    C[j] = { E.var(U[j]), columntex(V[j], o) }
  end
  local A = O.system(v, V)
  local free = {}                          -- r, s, t duerfen keine gespeicherten Zahlen sein
  for _, r in ipairs(A) do for _, x in ipairs(r) do if E.is(x) then for _, y in ipairs(E.symbols(x)) do free[y] = true end end end end
  for _, u in ipairs(U) do if free[u] then fail("der Buchstabe " .. u .. " kommt schon vor: andere mit names wählen") end end
  local R = L.system(A, #V)
  local left = O.sumtex(O.terms(s, o), o)
  local w = St.lines()
  w.put(sumtex(P, o) .. "=" .. left)
  w.put(sumtex(C, o) .. "=" .. columntex(v, o))
  local rhs = O.terms(s, o)
  if #rhs == 1 and not rhs[1].tex then w.L[1] = nil w = St.lines() w.put(sumtex(C, o) .. "=" .. columntex(v, o)) end
  local eq = {}
  for i, r in ipairs(A) do
    local t = E.new(0)
    for j, u in ipairs(U) do t = t + E.var(u) * r[j] end
    eq[i] = { t = t, r = E.new(r[#V + 1]) }
  end
  local roman = { "\\mathrm{I}\\colon", "\\mathrm{II}\\colon", "\\mathrm{III}\\colon" }
  for i, e in ipairs(eq) do
    if i == 1 then w.comment(St.word(o, "Gleichungssystem:", "System of equations:")) end
    w.put(numtex(e.t, o) .. "=" .. numtex(e.r, o), nil, roman[i])
  end
  local result
  local name = left
  if R.kind == "none" then
    w.comment(St.word(o, "Das System hat keine Lösung. $" .. name .. "$ ist keine Linearkombination.", "The system has no solution. $" .. name .. "$ is not a linear combination."))
  else
    local x = {}
    for j, u in ipairs(U) do
      local t = E.new(R.x[j])
      if R.kind == "infinite" then for k, f in ipairs(R.free) do t = t + E.new(R.basis[k][j]) * E.var(U[f]) end end
      x[j] = t
    end
    local T = {}
    for j, u in ipairs(U) do if not (x[j] == E.var(u)) then T[#T + 1] = u .. "=" .. numtex(x[j], o) end end
    w.comment(St.word(o, "Lösung des Systems:", "Solution of the system:"))
    w.open()
    w.put(table.concat(T, ",\\;"))
    if R.kind == "infinite" then
      local F = {}
      for i, f in ipairs(R.free) do F[i] = "$" .. U[f] .. "$" end
      w.remark("\\text{" .. table.concat(F, ", ") .. St.word(o, " beliebig", " arbitrary") .. "}")
    else
      local D = {}
      for j in ipairs(U) do if not x[j]:iszero() then D[#D + 1] = { x[j], P[j][2] } end end
      result = left .. "=" .. (#D > 0 and sumtex(D, o) or "0")
      w.comment(St.word(o, "Also gilt:", "Hence:"))
      w.open()
      w.put(result)
    end
    R.x = x
  end
  local rows = w.rows()
  local note = rows.pending and rows.pending[1]
  rows.pending = nil
  return { rows = rows, note = note, value = R.x, kind = R.kind, matrix = A, tex = result, name = left }
end
return O
