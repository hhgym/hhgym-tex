-- hhgym-arithmetic-mental.lua -- Rechenfiguren: Rechenstrich, Rechenbaum, Zahlenmauer, Zauberquadrat ...
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D, N, Q, R, warn = T.K, T.D, T.N, T.Q, T.R, T.warn
local max, min, floor, abs = math.max, math.min, math.floor, math.abs
local trim, fmt = K.trim, K.fmt
local val = Q.value
local function m(s) return "$" .. s .. "$" end
local function pt(x, y) return "(" .. fmt(x) .. "," .. fmt(y) .. ")" end
local function box(s, on) return on and "\\arithgap{" .. m(s) .. "}" or m(s) end
local function tex(q, F) return N.tex(N.fromq(q), { lang = F.lang, group = F.group }) end
local function neg(q) return val(q) < 0 end
-- Text in einem Feld; verdeckt bleibt es leer oder zeigt die Loesung
local function put(C, st, p, s, hide)
  if not hide or C.sol then C.o:node(st .. (hide and ", arith solution" or ""), p, m(s)) else C.o:track(p[1], p[2]) end
end

------------------------------------------------------------------------
-- Eindeutig loesbare Luecken: Rang modulo einer Primzahl
------------------------------------------------------------------------
local prime = 1000003
local function inverse(a)
  local r, e, b = 1, prime - 2, a % prime
  while e > 0 do
    if e % 2 == 1 then r = r * b % prime end
    b, e = b * b % prime, e // 2
  end
  return r
end
local function rank(M, n)                              -- Zeilen M mit n Spalten
  local A = {}
  for i, r in ipairs(M) do A[i] = {} for j = 1, n do A[i][j] = (r[j] or 0) % prime end end
  local k = 0
  for j = 1, n do
    local p
    for i = k + 1, #A do if A[i][j] ~= 0 then p = i break end end
    if p then
      k = k + 1
      A[k], A[p] = A[p], A[k]
      local f = inverse(A[k][j])
      for i = k + 1, #A do
        if A[i][j] ~= 0 then
          local g = A[i][j] * f % prime
          for l = j, n do A[i][l] = (A[i][l] - g * A[k][l]) % prime end
        end
      end
    end
  end
  return k
end
-- verdeckt der Reihe nach Felder, solange ok(H) gilt; want: Anzahl, true (so viele wie moeglich) oder Liste
local function hidden(mm, n, ok, cmd)
  if K.bool(mm.blank, false) and mm.gaps == nil then return nil end
  local v = mm.gaps
  if v == nil or v == "false" then return {} end
  if type(v) == "string" and v:find("[,;]") then
    local H = T.gapset(v, 1, n)
    if not ok(H) then warn(cmd .. ": mit diesen Luecken gibt es keine eindeutige Loesung") end
    return H
  end
  local want = (v == true or v == "all" or v == "true") and n or floor(R.num(v, 1))
  local r = require("hhgym-base-num").rng(floor(R.num(mm.seed, 1)))
  local L, H, c = {}, {}, 0
  for i = 1, n do L[i] = i end
  for i = n, 2, -1 do local j = 1 + floor(r.uniform() * i) L[i], L[j] = L[j], L[i] end
  for _, i in ipairs(L) do
    if c < want then
      H[i] = true
      if ok(H) then c = c + 1 else H[i] = nil end
    end
  end
  if want < n and c < want then warn(cmd .. ": nur " .. c .. " Luecken, sonst waere die Loesung nicht eindeutig") end
  return H
end
-- Felder als Summen der Unbekannten: loesbar, wenn die sichtbaren Felder vollen Rang haben
local function byvectors(Vec, dim)
  return function(H)
    local M = {}
    for i, v in ipairs(Vec) do if not H[i] then M[#M + 1] = v end end
    return rank(M, dim) == dim
  end
end

------------------------------------------------------------------------
-- Terme mit Klammern und Vorrangregeln
------------------------------------------------------------------------
local level = { ["+"] = 1, ["-"] = 1, ["*"] = 2, [":"] = 2, ["^"] = 3 }
local function parse(s)
  s = (s or ""):gsub("\\cdot%s*", "*"):gsub("\\left", ""):gsub("\\right", ""):gsub("·", "*"):gsub("−", "-"):gsub("÷", ":"):gsub("\\div%s*", ":"):gsub("/", ":"):gsub("[%s~]", "")
  local i = 1
  local sum
  local function atom()
    local c = s:sub(i, i)
    if c == "(" then
      i = i + 1
      local e = sum()
      if not e or s:sub(i, i) ~= ")" then return nil end
      i = i + 1
      e.paren = true
      return e
    end
    local a, b = s:match("^%-?%d+[.,]?%d*()", i), nil
    if a then
      b = s:sub(i, a - 1)
      i = a
      local z = N.parse(b, true)
      return z and { q = z.q }
    end
  end
  local function power()
    local a = atom()
    if a and s:sub(i, i) == "^" then
      i = i + 1
      local e
      if s:sub(i, i) == "{" then
        local j = s:find("}", i, true)
        e = j and tonumber(s:sub(i + 1, j - 1))
        i = j and j + 1 or i
      else e = tonumber(s:match("^%d", i)) i = i + 1 end
      e = math.tointeger(e)
      if not e or e < 0 or e > 60 then return nil end
      return { op = "^", a = a, b = { q = Q.new(e) } }
    end
    return a
  end
  local function product()
    local a = power()
    while a do
      local c = s:sub(i, i)
      if c ~= "*" and c ~= ":" then break end
      i = i + 1
      local b = power()
      if not b then return nil end
      a = { op = c, a = a, b = b }
    end
    return a
  end
  function sum()
    local a = product()
    while a do
      local c = s:sub(i, i)
      if c ~= "+" and c ~= "-" then break end
      i = i + 1
      local b = product()
      if not b then return nil end
      a = { op = c, a = a, b = b }
    end
    return a
  end
  local e = sum()
  if e and i == #s + 1 then e.paren = nil return e end
end
local function apply(op, x, y)
  if op == "+" then return x + y elseif op == "-" then return x - y elseif op == "*" then return x * y end
  if op == ":" then if Q.iszero(y) then return nil end return x / y end
  local r = Q.new(1)
  for _ = 1, val(y) do r = r * x end
  return r
end
local function value(e)                                -- traegt den Wert in jeden Knoten ein
  if not e.op then return e.q end
  local x, y = value(e.a), value(e.b)
  e.q = x and y and apply(e.op, x, y)
  return e.q
end
local function term(s, cmd, default)
  local e = parse(s)
  if not e then warn(cmd .. ": Term '" .. tostring(s) .. "' nicht lesbar, erwartet wird zum Beispiel " .. default) e = parse(default) end
  if not value(e) then warn(cmd .. ": Division durch null") e = parse(default) value(e) end
  return e
end
local function signof(op, F)
  if op == "*" then return "\\cdot " elseif op == ":" then return F.lang == "de" and "\\mathbin{:}" or "\\div " end
  return op
end
-- Term setzen; mark: Teile unterstreichen, die als naechstes berechnet werden
local function ready(e) return e.op and not e.a.op and not e.b.op end
local function show(e, F, mark, first)
  if not e.op then
    local s = tex(e.q, F)
    if neg(e.q) and not first then s = "(" .. s .. ")" end
    return s
  end
  local s
  if e.op == "^" then
    local a = show(e.a, F, mark, false)
    if not e.a.op and e.a.q.d ~= 1 and not neg(e.a.q) and a:find("frac") then a = "(" .. a .. ")" end
    s = a .. "^{" .. tex(e.b.q, F) .. "}"
  else s = show(e.a, F, mark, first or e.paren) .. signof(e.op, F) .. show(e.b, F, mark, false) end
  if mark and ready(e) then s = "\\underline{" .. s .. "}" end
  if e.paren then s = "(" .. s .. ")" end
  return s
end
local function reduceonce(e)                           -- alle Rechnungen, deren Teile schon Zahlen sind
  if not e.op then return e end
  if ready(e) then return { q = e.q } end
  return { op = e.op, a = reduceonce(e.a), b = reduceonce(e.b), q = e.q, paren = e.paren }
end
T.term = { parse = parse, value = value, show = show, once = reduceonce }

T.textknown.arithTermCalculate = D.set("step;highlight;layout;mark;gap;steps")
T.texts.arithTermCalculate = function(a, mm, F)
  local e = term(a[1], "arithTermCalculate", "3+4*5")
  local mark = K.bool(mm.mark, false)
  local L = { show(e, F, mark, true) }
  local final = tex(e.q, F)
  while e.op do
    e = reduceonce(e)
    if e.op and K.bool(mm.steps, true) then L[#L + 1] = show(e, F, mark, true) end
  end
  if #L > 1 or L[1] ~= final then L[#L + 1] = K.bool(mm.gap, false) and "\\text{\\arithgap{" .. m(final) .. "}}" or final end
  if mm.layout == "lines" then
    local t = { "&" .. (L[1]:gsub("^%-", "{-}")) }
    for i = 2, #L do t[i] = "={}&" .. L[i]:gsub("^%-", "{-}") end
    return "\\ensuremath{\\begin{aligned}[t]" .. table.concat(t, "\\\\") .. "\\end{aligned}}"
  end
  if mm.layout and mm.layout ~= "line" then warn("layout: erwartet wird line oder lines") end
  return "\\ensuremath{" .. table.concat(L, "=") .. "}"
end

T.known.arithTermTree = "blank;gaps;seed;gap;statement;distance;height"
T.cmd.arithTermTree = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local e = term(a[1], "arithTermTree", "(3+4)*5")
  local original = show(e, F, false, true)
  local h, dist = R.num(mm.height, 1.5), R.num(mm.distance, 0.5)
  local ops, x = {}, 0
  local function layout(n)
    local w = max(0.6, T.width(tex(n.q, F)) + 0.3)
    n.w = w
    if not n.op then
      n.x, n.level = x + w / 2, 0
      x = x + w + dist
    else
      layout(n.a) layout(n.b)
      n.x, n.level = (n.a.x + n.b.x) / 2, max(n.a.level, n.b.level) + 1
      ops[#ops + 1] = n
    end
  end
  layout(e)
  table.sort(ops, function(p, q) if p.level ~= q.level then return p.level < q.level end return p.x < q.x end)
  local G = K.bool(mm.blank, false) and T.pickgaps("all", 1, #ops) or mm.gaps and T.gapset(mm.gaps, mm.seed, #ops) or {}
  if K.bool(mm.gap, false) and #ops > 0 then G[#ops] = true end
  local function field(n, hide)
    local y = -n.level * h
    o:rect(n.op and (n == e and "arith term result" or "arith term box") or "arith term number", n.x - n.w / 2, y - 0.27, n.x + n.w / 2, y + 0.27)
    put(C, "arith digit", { n.x, y }, tex(n.q, F), hide)
  end
  local function leaves(n) if n.op then leaves(n.a) leaves(n.b) else field(n) end end
  o:stage(1)
  leaves(e)
  for i, n in ipairs(ops) do
    o:stage(i + 1)
    local y = -n.level * h
    local yo = y + 0.27 + (h - 0.54) * 0.42            -- Hoehe des Rechenzeichens
    for _, c in ipairs { n.a, n.b } do
      local top = -(n.level - 1) * h - 0.27             -- bis hierhin senkrecht, dann schraeg
      if c.level < n.level - 1 then o:poly("arith term line", { { c.x, -c.level * h - 0.27 }, { c.x, top }, { n.x, yo } })
      else o:line("arith term line", { c.x, top }, { n.x, yo }) end
    end
    o:line("arith term line", { n.x, yo }, { n.x, y + 0.27 })
    o:node("arith term sign", { n.x, yo }, m(n.op == "^" and "\\wedge" or trim(signof(n.op, F)):gsub("\\mathbin{:}", ":")))
    field(n, G[i])
  end
  if K.bool(mm.statement, false) then
    o:stage(#ops + 2)
    local low = -e.level * h - 0.27
    o:node("arith term text, anchor=north", { e.x, low - 0.15 }, m(original .. "={}") .. box(tex(e.q, F), G[#ops]))
    local w = T.width(original) / 2 + 0.8
    o:track(e.x - w, low - 0.7) o:track(e.x + w, low - 0.7)
  end
end

------------------------------------------------------------------------
-- Rechenstrich
------------------------------------------------------------------------
T.known.arithJumpLine = "jumps;method;blank;gap;statement;width"
T.cmd.arithJumpLine = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local e = parse(a[1])
  if not (e and ready(e) and (e.op == "+" or e.op == "-") and value(e)) then
    warn("arithJumpLine: '" .. tostring(a[1]) .. "' nicht lesbar, erwartet wird eine Aufgabe wie 347+238 oder 503-67")
    e = parse("347+238") value(e)
  end
  local x, y, r = e.a.q, e.b.q, e.q
  local fill = mm.method == "complement"               -- ergaenzen: von y hinauf bis x
  if mm.method and not fill and mm.method ~= "jumps" then warn("method: erwartet wird jumps oder complement") end
  if fill and (e.op ~= "-" or neg(r)) then warn("method=complement geht nur bei Subtraktionen mit positivem Ergebnis") fill = false end
  local J = {}
  local total = fill and r or e.op == "+" and y or -y
  if type(mm.jumps) == "string" then
    local sum = Q.new(0)
    for i, z in ipairs(T.numbers(mm.jumps)) do
      local q = z.q
      if not fill and e.op == "-" and not neg(q) then q = -q end
      J[i], sum = q, sum + q
    end
    if Q.cmp(sum, total) ~= 0 then warn("arithJumpLine: die Spruenge ergeben nicht " .. N.raw(N.fromq(total))) J = {} end
  end
  if #J == 0 and fill then                             -- bis zum naechsten Zehner, Hunderter ...
    local z, p = N.fromq(y), y
    for k = -#z.frac, 15 do
      local unit = T.pow10(k + 1)
      local v = p / unit
      local up = v.x and p or unit * Q.new(-((-v.n) // v.d))
      if Q.cmp(up, x) > 0 then break end
      if Q.cmp(up, p) > 0 then J[#J + 1] = up - p p = up end
    end
    if Q.cmp(x, p) > 0 then J[#J + 1] = x - p end
  elseif #J == 0 then
    for _, t in ipairs(N.terms(N.fromq(total))) do
      local q = T.pow10(t[2]) * t[1]
      J[#J + 1] = neg(total) and -q or q
    end
  end
  if #J == 0 then J[1] = Q.new(0) end
  local P = { fill and y or x }
  for i, q in ipairs(J) do P[i + 1] = P[i] + q end
  -- Lage: jeder Sprung bekommt eine Mindestbreite, der Rest waechst mit der Wurzel der Laenge
  local n = #J
  local W = R.num(mm.width, max(5, 2.1 * n + 1.5))
  local sum, X = 0, { 0 }
  for _, q in ipairs(J) do sum = sum + math.sqrt(abs(val(q))) end
  local least = min(1.4, W / n)
  for i, q in ipairs(J) do X[i + 1] = X[i] + (neg(q) and -1 or 1) * (least + (W - n * least) * (sum > 0 and math.sqrt(abs(val(q))) / sum or 1 / n)) end
  local x1, x2 = 0, 0
  for _, v in ipairs(X) do x1, x2 = min(x1, v), max(x2, v) end
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  o:stage(1)
  o:line("arith axis", { x1 - 0.5, 0 }, { x2 + 0.5, 0 })
  o:track(x1 - 0.5, -0.7) o:track(x2 + 0.5, 1.1)
  for i, v in ipairs(X) do
    o:stage(i)
    o:line("arith tick", { v, -0.1 }, { v, 0.1 })
    local given = i == 1 or fill and i == #X
    o:node("arith jump number, anchor=north", { v, -0.18 }, box(tex(P[i], F), not given and (blank or gap and i == #X)))
    if i > 1 then
      local u = X[i - 1]
      o:emit(("\\draw[arith jump arrow] %s .. controls %s and %s .. %s;"):format(pt(u, 0.1), pt(u + (v - u) * 0.2, 0.75), pt(v - (v - u) * 0.2, 0.75), pt(v, 0.1)))
      local q = J[i - 1]
      o:node("arith jump label, anchor=south", { (u + v) / 2, 0.6 }, box((neg(q) and "" or "+") .. tex(q, F), blank))
    end
  end
  if K.bool(mm.statement, fill and gap) then
    o:stage(#X + 1)
    o:node("arith term text, anchor=north", { (x1 + x2) / 2, -0.8 }, m(show(e, F, false, true) .. "={}") .. box(tex(r, F), blank or gap))
    o:track(0, -1.35)
  end
end

------------------------------------------------------------------------
-- Zahlenmauer und Rechendreieck
------------------------------------------------------------------------
local function operation(mm)
  local op = mm.operation or "+"
  if op == "x" or op == "." then op = "*" end
  if op ~= "+" and op ~= "*" then warn("operation: erwartet wird + oder *") op = "+" end
  return op
end
T.known.arithNumberWall = "operation;blank;gaps;seed;width;height"
T.cmd.arithNumberWall = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local L = T.numbers(a[1])
  if #L < 2 or #L > 12 then warn("arithNumberWall: erwartet werden 2 bis 12 Zahlen fuer die unterste Reihe") L = T.numbers("3;5;2") end
  local op, n = operation(mm), #L
  local rows, Vec, index, wide = { {} }, {}, {}, 0
  for i, z in ipairs(L) do rows[1][i] = { q = z.q, v = {} } rows[1][i].v[i] = 1 end
  for r = 2, n do
    rows[r] = {}
    for i = 1, n - r + 1 do
      local p, q = rows[r - 1][i], rows[r - 1][i + 1]
      local v = {}
      for j = 1, n do v[j] = (p.v[j] or 0) + (q.v[j] or 0) end
      rows[r][i] = { q = apply(op, p.q, q.q), v = v }
    end
  end
  for r = 1, n do for i = 1, #rows[r] do
    Vec[#Vec + 1] = rows[r][i].v
    index[#Vec] = { r, i }
    wide = max(wide, T.width(tex(rows[r][i].q, F)))
  end end
  local w, h = R.num(mm.width, max(1.1, wide + 0.4)), R.num(mm.height, 0.65)
  local H = hidden(mm, #Vec, byvectors(Vec, n), "arithNumberWall")
  if not H then H = {} for i = n + 1, #Vec do H[i] = true end end
  for k, p in ipairs(index) do
    local r, i = p[1], p[2]
    local x, y = (i - 1 + (r - 1) / 2) * w, (r - 1) * h
    o:stage(r)
    o:rect("arith wall brick", x, y, x + w, y + h)
    put(C, "arith digit", { x + w / 2, y + h / 2 }, tex(rows[r][i].q, F), H[k])
  end
end

T.known.arithNumberTriangle = "operation;blank;gaps;seed;size"
T.cmd.arithNumberTriangle = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local L = T.numbers(a[1])
  if #L ~= 3 then warn("arithNumberTriangle: erwartet werden drei Zahlen fuer die inneren Felder") L = T.numbers("4;7;5") end
  local op = operation(mm)
  local s = R.num(mm.size, 3.4)
  local t = s * math.sqrt(3) / 2
  -- Ecken: oben, links unten, rechts unten; aussen steht jede Zahl an der Seite zwischen zwei Ecken
  local P = { { s / 2, t }, { 0, 0 }, { s, 0 } }
  local M = { s / 2, t / 3 }
  local side = { { 1, 2, "east", -0.1, 0.05 }, { 2, 3, "north", 0, -0.12 }, { 3, 1, "west", 0.1, 0.05 } }
  local Vec = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 }, { 1, 1, 0 }, { 0, 1, 1 }, { 1, 0, 1 } }
  local H = hidden(mm, 6, byvectors(Vec, 3), "arithNumberTriangle") or { [4] = true, [5] = true, [6] = true }
  o:stage(1)
  o:poly("arith triangle", P, true)
  for i = 1, 3 do
    local c, d = P[side[i][1]], P[side[i][2]]
    o:line("arith triangle line", M, { (c[1] + d[1]) / 2, (c[2] + d[2]) / 2 })
    put(C, "arith digit", { P[i][1] + (M[1] - P[i][1]) * 0.52, P[i][2] + (M[2] - P[i][2]) * 0.52 }, tex(L[i].q, F), H[i])
  end
  for i, e in ipairs(side) do
    o:stage(i + 1)
    local c, d = P[e[1]], P[e[2]]
    local q = tex(apply(op, L[e[1]].q, L[e[2]].q), F)
    local w = max(0.8, T.width(q) + 0.3)
    local x, y = (c[1] + d[1]) / 2 + e[4] * 2, (c[2] + d[2]) / 2 + e[5]
    if e[3] == "east" then x = x - w / 2 elseif e[3] == "west" then x = x + w / 2 else y = y - 0.27 end
    o:rect("arith triangle box", x - w / 2, y - 0.27, x + w / 2, y + 0.27)
    put(C, "arith digit", { x, y }, q, H[3 + i])
  end
end

------------------------------------------------------------------------
-- Zauberquadrat
------------------------------------------------------------------------
local function magic(n)                                -- Zahlen 1 bis n^2
  local A = {}
  for i = 1, n do A[i] = {} end
  if n % 2 == 1 then                                   -- siamesische Methode
    local r, c = 1, (n + 1) // 2
    for k = 1, n * n do
      A[r][c] = k
      local u, v = (r - 2) % n + 1, c % n + 1
      if A[u][v] then r = r % n + 1 else r, c = u, v end
    end
  elseif n % 4 == 0 then
    for i = 1, n do for j = 1, n do
      local k = (i - 1) * n + j
      local x, y = (i - 1) % 4, (j - 1) % 4
      A[i][j] = (x == y or x + y == 3) and n * n + 1 - k or k
    end end
  else                                                 -- LUX-Methode von Conway
    local u = n // 2
    local B = magic(u)
    local mid = (u + 1) // 2
    local form = { L = { 4, 1, 2, 3 }, U = { 1, 4, 2, 3 }, X = { 1, 4, 3, 2 } }
    for i = 1, u do for j = 1, u do
      local f = i <= mid and "L" or i == mid + 1 and "U" or "X"
      if j == mid and i == mid then f = "U" elseif j == mid and i == mid + 1 then f = "L" end
      local b, g = 4 * (B[i][j] - 1), form[f]
      A[2 * i - 1][2 * j - 1], A[2 * i - 1][2 * j], A[2 * i][2 * j - 1], A[2 * i][2 * j] = b + g[1], b + g[2], b + g[3], b + g[4]
    end end
  end
  return A
end
T.magic = magic
T.known.arithMagicSquare = "start;increment;variant;sums;blank;gaps;seed;cell;statement"
T.cmd.arithMagicSquare = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local s = trim(K.stripbraces(a[1] or ""))
  local A = {}
  local n = math.tointeger(tonumber(s))
  if n and (n < 3 or n > 12) then warn("arithMagicSquare: die Seitenlaenge liegt zwischen 3 und 12") n = 3 end
  if n then
    local u, d = T.number(mm.start, "1").q, T.number(mm.increment, "1").q
    local B = magic(n)
    local v = floor(R.num(mm.variant, 1)) - 1
    for i = 1, n do
      A[i] = {}
      for j = 1, n do
        local r, c = i, j
        if v & 4 ~= 0 then r, c = c, r end             -- acht Lagen: spiegeln und drehen
        if v & 1 ~= 0 then r = n + 1 - r end
        if v & 2 ~= 0 then c = n + 1 - c end
        A[i][j] = u + d * (B[r][c] - 1)
      end
    end
  else
    for row in (s .. ";"):gmatch("([^;]*);") do
      if trim(row) ~= "" then
        local r = {}
        for x in row:gmatch("%S+") do r[#r + 1] = T.number(x).q end
        A[#A + 1] = r
      end
    end
    n = #A
    local ok = n > 1
    for _, r in ipairs(A) do ok = ok and #r == n end
    if not ok then warn("arithMagicSquare: erwartet wird eine Seitenlaenge oder ein Quadrat wie 2 7 6; 9 5 1; 4 3 8") A = {} n = 3
      for i, r in ipairs(magic(3)) do A[i] = {} for j, k in ipairs(r) do A[i][j] = Q.new(k) end end end
  end
  -- Linien: Zeilen, Spalten, Diagonalen
  local lines = {}
  for i = 1, n do
    local r, c = {}, {}
    for j = 1, n do r[j], c[j] = (i - 1) * n + j, (j - 1) * n + i end
    lines[i], lines[n + i] = r, c
  end
  local d1, d2 = {}, {}
  for i = 1, n do d1[i], d2[i] = (i - 1) * n + i, i * n - i + 1 end
  lines[2 * n + 1], lines[2 * n + 2] = d1, d2
  local function total(l) local t = Q.new(0) for _, k in ipairs(l) do t = t + A[(k - 1) // n + 1][(k - 1) % n + 1] end return t end
  local S = total(lines[1])
  for _, l in ipairs(lines) do if Q.cmp(total(l), S) ~= 0 then warn("arithMagicSquare: das ist kein Zauberquadrat, die Summen sind verschieden") break end end
  local sums, statement = K.bool(mm.sums, false), K.bool(mm.statement, false)
  -- eindeutig: Unbekannte sind die verdeckten Felder und, wenn sie nirgends steht, die Summe
  local function ok(H)
    local col, c = {}, 0
    for i = 1, n * n do if H[i] then c = c + 1 col[i] = c end end
    local total1 = not (sums or statement)
    if total1 then c = c + 1 end
    local M = {}
    for i, l in ipairs(lines) do
      M[i] = {}
      for _, k in ipairs(l) do if col[k] then M[i][col[k]] = 1 end end
      if total1 then M[i][c] = -1 end
    end
    return rank(M, c) == c
  end
  local H = hidden(mm, n * n, ok, "arithMagicSquare") or T.pickgaps("all", 1, n * n)
  local wide = T.width(tex(S, F))
  for _, r in ipairs(A) do for _, q in ipairs(r) do wide = max(wide, T.width(tex(q, F))) end end
  local c = R.num(mm.cell, max(0.8, wide + 0.3))
  o:stage(1)
  for i = 1, n do for j = 1, n do
    put(C, "arith digit", { (j - 0.5) * c, -(i - 0.5) * c }, tex(A[i][j], F), H[(i - 1) * n + j])
  end end
  for i = 1, n - 1 do
    o:line("arith table", { 0, -i * c }, { n * c, -i * c })
    o:line("arith table", { i * c, 0 }, { i * c, -n * c })
  end
  o:rect("arith table frame", 0, -n * c, n * c, 0)
  if sums then
    o:stage(2)
    local t = tex(S, F)
    local w = T.width(t)
    for i = 1, n do
      o:node("arith magic sum, anchor=west", { n * c + 0.15, -(i - 0.5) * c }, m(t))
      o:node("arith magic sum, anchor=north", { (i - 0.5) * c, -n * c - 0.12 }, m(t))
    end
    o:node("arith magic sum, anchor=north west", { n * c + 0.08, -n * c - 0.08 }, m(t))
    o:node("arith magic sum, anchor=south west", { n * c + 0.08, 0.02 }, m(t))
    o:track(n * c + 0.2 + w, 0.4) o:track(0, -n * c - 0.5)
  end
  if statement then
    o:stage(2)
    o:node("arith term text, anchor=north", { n * c / 2, -n * c - (sums and 0.6 or 0.12) }, (C.lang == "de" and "Summe: " or "sum: ") .. m(tex(S, F)))
    o:track(0, -n * c - (sums and 1.1 or 0.6))
  end
end

------------------------------------------------------------------------
-- Einmaleinstafel
------------------------------------------------------------------------
local function series(s, cmd, default)                 -- "10", "1..12" oder "2;5;10"
  s = trim(K.stripbraces(s or ""))
  local L = {}
  local a, b = s:match("^(%-?%d+)%s*%.%.%s*(%-?%d+)$")
  if not a and s:match("^%d+$") then a, b = "1", s end
  if a then for i = tonumber(a), tonumber(b) do L[#L + 1] = Q.new(math.tointeger(i)) end
  else for i, z in ipairs(T.numbers(s)) do L[i] = z.q end end
  if #L < 1 or #L > 40 then warn(cmd .. ": erwartet werden bis zu 40 Zahlen wie 10, 1..12 oder 2;5;10") return series(default, cmd, "10") end
  return L
end
T.known.arithTimesTable = "columns;operation;highlight;mark;blank;gaps;seed;cell;row height"
T.cmd.arithTimesTable = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local A = series(a[1], "arithTimesTable", "10")
  local B = mm.columns and series(mm.columns, "arithTimesTable", "10") or A
  local op = mm.operation or "*"
  if op ~= "+" and op ~= "-" and op ~= "*" then warn("operation: erwartet wird *, + oder -") op = "*" end
  local wide = 0
  for _, p in ipairs(A) do wide = max(wide, T.width(tex(p, F))) for _, q in ipairs(B) do wide = max(wide, T.width(tex(apply(op, p, q), F))) end end
  local w, h = R.num(mm.cell, max(0.7, wide + 0.25)), R.num(mm["row height"], 0.6)
  local nr, nc = #A, #B
  local G = K.bool(mm.blank, false) and T.pickgaps("all", 1, nr * nc) or mm.gaps and T.gapset(mm.gaps, mm.seed, nr * nc) or {}
  -- mark={7*8}: Zeile, Spalte und Feld;  highlight=squares oder Werte
  local rr, cc
  if type(mm.mark) == "string" then
    local e = parse(mm.mark)
    if e and ready(e) then
      for i, p in ipairs(A) do if Q.cmp(p, e.a.q) == 0 then rr = i end end
      for j, q in ipairs(B) do if Q.cmp(q, e.b.q) == 0 then cc = j end end
    end
    if not rr or not cc then warn("mark: '" .. mm.mark .. "' steht nicht in der Tafel") rr, cc = nil, nil end
  end
  local light, squares = {}, false
  if type(mm.highlight) == "string" then
    if mm.highlight == "squares" then squares = true else light = T.numbers(mm.highlight) end
  end
  o:stage(1)
  o:rect("arith head", 0, -h, (nc + 1) * w, 0)
  o:rect("arith head", 0, -(nr + 1) * h, w, -h)
  for i, p in ipairs(A) do for j, q in ipairs(B) do
    local v = apply(op, p, q)
    local on = squares and Q.cmp(p, q) == 0
    for _, z in ipairs(light) do on = on or Q.cmp(z.q, v) == 0 end
    if on then o:stage(nr + 2) o:rect("arith times highlight", j * w, -(i + 1) * h, (j + 1) * w, -i * h) end
    if rr and (i == rr and j <= cc or j == cc and i <= rr) then
      o:stage(nr + 2)
      o:rect(i == rr and j == cc and "arith times cell" or "arith times way", j * w, -(i + 1) * h, (j + 1) * w, -i * h)
    end
  end end
  o:stage(1)
  o:node("arith head label", { w / 2, -h / 2 }, m(op == "*" and "\\cdot" or op))
  for j, q in ipairs(B) do o:node("arith head label", { (j + 0.5) * w, -h / 2 }, m(tex(q, F))) end
  for i, p in ipairs(A) do
    o:stage(1)
    o:node("arith head label", { w / 2, -(i + 0.5) * h }, m(tex(p, F)))
    o:stage(i + 1)
    for j, q in ipairs(B) do put(C, "arith digit", { (j + 0.5) * w, -(i + 0.5) * h }, tex(apply(op, p, q), F), G[(i - 1) * nc + j]) end
  end
  o:stage(1)
  for i = 2, nr do o:line("arith table", { 0, -i * h }, { (nc + 1) * w, -i * h }) end
  for j = 2, nc do o:line("arith table", { j * w, 0 }, { j * w, -(nr + 1) * h }) end
  o:line("arith table frame", { 0, -h }, { (nc + 1) * w, -h })
  o:line("arith table frame", { w, 0 }, { w, -(nr + 1) * h })
  o:rect("arith table frame", 0, -(nr + 1) * h, (nc + 1) * w, 0)
end
end
