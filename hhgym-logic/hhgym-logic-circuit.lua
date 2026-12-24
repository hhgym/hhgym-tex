-- hhgym-logic-circuit.lua -- Schaltnetze (Bibliothek gates)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- 1. Netz: gleiche Teilausdruecke nur einmal, wahlweise nur NAND oder nur NOR.
-- 2. Anordnung: Spalten nach der Tiefe; Eingaenge sind senkrechte Schienen links. Eine
--    Leitung, die an einer Spalte vorbeilaeuft, bekommt dort einen Platz (kind = "pass").
-- 3. Zwischen zwei Spalten hat jede Leitung hoechstens eine senkrechte Spur. Endet eine
--    Leitung auf der Hoehe, auf der eine andere beginnt, liegt deren Spur weiter links.
-- y zeigt beim Rechnen nach unten.
local K = require("hhgym-base")
local S = require("hhgym-base-expr")
local L = require("hhgym-base-logic")
local D = require("hhgym-base-draw")
local fmt, abs, max, min = K.fmt, math.abs, math.max, math.min

local pin = 0.4              -- Abstand der Anschluesse
local ball = 0.07            -- Radius des Negationskreises
local track, rail = 0.2, 0.5
local close = 0.1            -- naeher gelten zwei Leitungen als gleich hoch

------------------------------------------------------------------------
-- 1. Netz
------------------------------------------------------------------------
-- N[i] = { op=, [1..]=Nummern der Vorgaenger, ast= }; op: set and or not nand nor xor xnor all empty
local function network(o)
  local N, index = {}, {}
  local C = { N = N }
  local names = { ["and"] = "and", ["or"] = "or", nand = "nand", nor = "nor", xor = "xor", xnor = "xnor" }
  function C.node(op, T, i)
    local U = { table.unpack(T or {}) }
    table.sort(U)
    local k = op .. ":" .. (i or table.concat(U, ","))
    if index[k] then return index[k] end
    local n = { op = op, i = i }
    for j, x in ipairs(T or {}) do n[j] = x end
    local ast
    if op == "set" then ast = { op = "set", i = i }
    elseif op == "not" or (op == "nand" or op == "nor") and T[1] == T[2] and #T == 2 then ast = { op = "not", N[T[1]].ast }
    elseif names[op] then
      local base = op == "nand" and "and" or op == "nor" and "or" or op
      ast = N[T[1]].ast
      for j = 2, #T do ast = { op = base, ast, N[T[j]].ast } end
      if base ~= op then ast = #T == 2 and { op = op, N[T[1]].ast, N[T[2]].ast } or { op = "not", ast } end
    else ast = { op = op } end
    n.ast = ast
    N[#N + 1] = n
    index[k] = #N
    return #N
  end
  local node = C.node
  -- Teile einer Und- oder Oder-Kette
  local function parts(a, op, T)
    if a.op == op and (o.fan == 0 or #T == 0) then
      parts(a[1], op, T); parts(a[2], op, T)
    else T[#T + 1] = a end
    return T
  end
  local function chain(a, op)
    if o.fan == 2 then return { a[1], a[2] } end
    local T = parts(a, op, {})
    if o.fan > 2 then          -- hoechstens fan Eingaenge
      while #T > o.fan do
        local g = { op = op }
        local U = { table.unpack(T, 1, o.fan) }
        g.list = U
        T = { g, table.unpack(T, o.fan + 1) }
      end
    end
    return T
  end
  local plain, only
  local function each(T, f) local R = {} for i, x in ipairs(T) do R[i] = f(x) end return R end
  -- doppelte Anschluesse zusammenfassen
  local function unique(T)
    local R, seen = {}, {}
    for _, x in ipairs(T) do if not seen[x] then seen[x] = true; R[#R + 1] = x end end
    return R
  end
  function plain(a)
    local p = a.op
    if p == "set" then return node("set", nil, a.i) end
    if p == "all" or p == "empty" then return node(p) end
    if p == "not" then
      local x = plain(a[1])
      local n = N[x]
      if not o.circle or n.op == "set" or n.op == "all" or n.op == "empty" then return node("not", { x }) end
      if n.op == "not" then return n[1] end
      return node(o.flip[n.op], { table.unpack(n) })     -- Kreis am Ausgang des Gatters
    end
    if p == "and" or p == "or" then
      local T = unique(each(a.list or chain(a, p), plain))
      return #T == 1 and T[1] or node(p, T)
    end
    if p == "imp" then return plain({ op = "or", { op = "not", a[1] }, a[2] }) end
    if p == "rep" then return plain({ op = "or", a[1], { op = "not", a[2] } }) end
    if p == "minus" then return plain({ op = "and", a[1], { op = "not", a[2] } }) end
    if p == "iff" then p = "xnor" end
    return node(p, { plain(a[1]), plain(a[2]) })
  end
  -- nur NAND (g = "nand") oder nur NOR; and und or tauschen dabei die Rollen
  function only(a)
    local g = o.basis
    local own, other = "and", "or"
    if g == "nor" then own, other = other, own end
    local function no(x)
      local n = N[x]
      if n.op == g and #n == 2 and n[1] == n[2] then return n[1] end
      if n.op == "all" then return node("empty") elseif n.op == "empty" then return node("all") end
      return node(g, { x, x })
    end
    local function gate(T)
      T = unique(T)
      return #T == 1 and no(T[1]) or node(g, T)
    end
    local p = a.op
    if p == "set" then return node("set", nil, a.i) end
    if p == "all" or p == "empty" then return node(p) end
    if p == "not" then return no(only(a[1])) end
    if p == own then return no(gate(each(a.list or chain(a, p), only))) end
    if p == other then return gate(each(a.list or chain(a, p), function(x) return no(only(x)) end)) end
    if p == "nand" then return only({ op = "not", { op = "and", a[1], a[2] } }) end
    if p == "nor" then return only({ op = "not", { op = "or", a[1], a[2] } }) end
    if p == "imp" then return only({ op = "or", { op = "not", a[1] }, a[2] }) end
    if p == "rep" then return only({ op = "or", a[1], { op = "not", a[2] } }) end
    if p == "minus" then return only({ op = "and", a[1], { op = "not", a[2] } }) end
    -- vier Gatter: mit NAND entsteht xor, mit NOR xnor
    local x, y = only(a[1]), only(a[2])
    if x == y then return node((p == "xor") and "empty" or "all") end
    local t = gate({ x, y })
    local r = gate({ gate({ x, t }), gate({ y, t }) })
    return (p == "xor") == (g == "nand") and r or no(r)
  end
  C.add = o.basis and only or plain
  -- Werte aller Knoten bei der Belegung c
  function C.values(c)
    local v = {}
    for i, n in ipairs(N) do
      local p = n.op
      if p == "set" then v[i] = (c >> (n.i - 1)) & 1 == 1
      elseif p == "all" or p == "empty" then v[i] = p == "all"
      elseif p == "not" then v[i] = not v[n[1]]
      elseif p == "xor" or p == "xnor" then v[i] = (v[n[1]] ~= v[n[2]]) == (p == "xor")
      else
        local r = p == "and" or p == "nand"
        for _, j in ipairs(n) do if p == "and" or p == "nand" then r = r and v[j] else r = r or v[j] end end
        v[i] = r == (p == "and" or p == "or")
      end
    end
    return v
  end
  return C
end

------------------------------------------------------------------------
-- 2. Anordnung
------------------------------------------------------------------------
local flip = { ["and"] = "nand", nand = "and", ["or"] = "nor", nor = "or", xor = "xnor", xnor = "xor" }
-- N: Knoten, outs: Knoten der Ausgaenge; o: gap (Abstand der Gatter), bubble (Negation als Kreis)
local function arrange(N, outs, o)
  -- Negation als Kreis am Eingang: Anschluss = Vorgaenger + Kreis
  local function through(i)
    local neg = false
    while o.bubble and N[i].op == "not" do i = N[i][1]; neg = not neg end
    return i, neg
  end
  local G = { layers = {} }
  local depth = {}
  local function layer(i)
    if depth[i] then return depth[i] end
    local n, d = N[i], 0
    if n.op ~= "set" then d = 1; for _, j in ipairs(n) do d = max(d, 1 + layer((through(j)))) end end
    depth[i] = d
    return d
  end
  local last = 0
  local ends = {}
  for k, i in ipairs(outs) do
    local j, neg = i, false
    if N[i].op ~= "not" or not o.bubble then j = i else j, neg = through(i) end
    -- ein Kreis am Ausgang braucht ein Gatter davor
    if neg and N[j].op == "set" then j, neg = i, false end
    ends[k] = { j, neg }
    last = max(last, layer(j))
  end
  last = last + 1
  for k = 1, last do G.layers[k] = {} end
  local at = {}
  local carry
  local function item(k, t)
    local T = G.layers[k]
    T[#T + 1] = t; t.layer = k
    return t
  end
  local function gate(i)
    local n = N[i]
    local pins = {}
    for j, x in ipairs(n) do
      local y, neg = through(x)
      if n.op == "not" then y, neg = x, false end
      pins[j] = { net = y, neg = neg }
    end
    for _, p in ipairs(pins) do carry(p.net, depth[i] - 1) end
    local k = #pins
    for j, p in ipairs(pins) do p.off = (j - (k + 1) / 2) * pin end
    return item(depth[i], { kind = "gate", node = i, net = i, pins = pins, h = max(0.8, k * pin + 0.1) })
  end
  function carry(i, k)
    if k == 0 or k < layer(i) then return end
    at[k] = at[k] or {}
    if at[k][i] then return end
    if depth[i] == k then at[k][i] = gate(i) return end
    carry(i, k - 1)
    at[k][i] = item(k, { kind = "pass", net = i, pins = { { net = i, off = 0 } }, h = 0.2 })
  end
  for k, e in ipairs(ends) do
    layer(e[1])
    carry(e[1], last - 1)
    item(last, { kind = "out", index = k, neg = e[2], pins = { { net = e[1], off = 0 } }, h = 0.4 })
  end
  G.at, G.last = at, last

  -- Hoehen: Wunschlage ist das Mittel der Nachbarn, Reihenfolge und Abstand bleiben
  local function space(a, b)
    local g = (a.kind == "pass" or b.kind == "pass") and max(0.2, o.gap - 0.05) or o.gap
    return (a.h + b.h) / 2 + g
  end
  local function settle(T, want)
    local s, B = 0, {}
    for i, t in ipairs(T) do
      if i > 1 then s = s + space(T[i - 1], t) end
      t.s = s
      local w = t.kind == "pass" and 3 or 1
      B[#B + 1] = { z = want[i] - s, w = w, from = i, to = i }
      while #B > 1 and B[#B - 1].z > B[#B].z do
        local b = table.remove(B)
        local a = B[#B]
        a.z = (a.z * a.w + b.z * b.w) / (a.w + b.w); a.w = a.w + b.w; a.to = b.to
      end
    end
    for _, b in ipairs(B) do for i = b.from, b.to do T[i].y = b.z + T[i].s end end
  end
  local function source(k, net) return at[k - 1][net] end
  local zero = {}
  for i in ipairs(G.layers[1]) do zero[i] = 0 end
  settle(G.layers[1], zero)
  local function forward(k)
    local want = {}
    for i, t in ipairs(G.layers[k]) do
      local s = 0
      for _, p in ipairs(t.pins) do s = s + source(k, p.net).y - p.off end
      want[i] = #t.pins > 0 and s / #t.pins or t.y or 0
    end
    settle(G.layers[k], want)
  end
  local function backward(k)
    local sum, num, want = {}, {}, {}
    for _, t in ipairs(G.layers[k + 1]) do
      for _, p in ipairs(t.pins) do
        sum[p.net] = (sum[p.net] or 0) + t.y + p.off; num[p.net] = (num[p.net] or 0) + 1
      end
    end
    for i, t in ipairs(G.layers[k]) do want[i] = num[t.net] and sum[t.net] / num[t.net] or t.y end
    settle(G.layers[k], want)
  end
  for k = 2, last do forward(k) end
  for _ = 1, 6 do
    for k = last - 1, 1, -1 do backward(k) end
    for k = 2, last do forward(k) end
  end
  -- kleine Versaetze begradigen
  local function fits(T, i, y)
    return (i == 1 or y - T[i - 1].y >= space(T[i - 1], T[i]) - 1e-6) and (i == #T or T[i + 1].y - y >= space(T[i], T[i + 1]) - 1e-6)
  end
  for k = 2, last do
    local T = G.layers[k]
    for i, t in ipairs(T) do
      local best
      for _, p in ipairs(t.pins) do
        local d = source(k, p.net).y - t.y - p.off
        if not best or abs(d) < abs(best) then best = d end
      end
      if best and best ~= 0 and abs(best) < 0.21 then
        local y = t.y + best
        if fits(T, i, y) then t.y = y end
      end
    end
  end
  for k = last - 1, 1, -1 do
    local T = G.layers[k]
    for i, t in ipairs(T) do
      if t.kind == "pass" or k == 1 then
        local best
        for _, u in ipairs(G.layers[k + 1]) do
          for _, p in ipairs(u.pins) do
            local d = u.y + p.off - t.y
            if p.net == t.net and (not best or abs(d) < abs(best)) then best = d end
          end
        end
        if best and best ~= 0 and abs(best) < 0.21 and fits(T, i, t.y + best) then t.y = t.y + best end
      end
    end
  end

  -- Spuren zwischen Spalte k-1 und k
  G.channel = {}
  local function route(k)
    local nets, R = {}, {}
    for _, t in ipairs(G.layers[k]) do
      for _, p in ipairs(t.pins) do
        local r = nets[p.net]
        if not r then r = { net = p.net, y = source(k, p.net).y, to = {} }; nets[p.net] = r; R[#R + 1] = r end
        r.to[#r.to + 1] = t.y + p.off
      end
    end
    local open = {}
    for _, r in ipairs(R) do
      r.top, r.bottom = r.y, r.y
      for _, y in ipairs(r.to) do r.top, r.bottom = min(r.top, y), max(r.bottom, y) end
      if r.bottom - r.top > 1e-6 then open[#open + 1] = r end
    end
    -- p vor q: q endet auf der Hoehe, auf der p beginnt
    local function before(p, q)
      for _, y in ipairs(q.to) do if abs(y - p.y) < close then return true end end
    end
    -- weniger Kreuzungen: abwaerts die untere zuerst, aufwaerts die obere
    local function crossings(p, q)      -- p links von q
      local c = 0
      if q.y > p.top and q.y < p.bottom then c = c + 1 end
      for _, y in ipairs(p.to) do if y > q.top and y < q.bottom then c = c + 1 end end
      return c
    end
    local n = 0
    while #open > 0 do
      local best, cost
      for i, p in ipairs(open) do
        local ok, c = true, 0
        for j, q in ipairs(open) do
          if i ~= j then
            if before(q, p) then ok = false end
            c = c + crossings(p, q) - crossings(q, p)
          end
        end
        if ok and (not best or c < cost) then best, cost = i, c end
      end
      if not best then return nil end
      n = n + 1
      table.remove(open, best).track = n
    end
    return R, n
  end
  for k = 2, last do
    local R, n = route(k)
    local tries = 0
    while not R and tries < 12 do       -- im Kreis: Spalte etwas verschieben
      tries = tries + 1
      for _, t in ipairs(G.layers[k]) do t.y = t.y + 0.13 end
      R, n = route(k)
    end
    if not R then error("keine Leitungsfuehrung gefunden") end
    G.channel[k] = { nets = R, tracks = n }
  end
  return G
end

------------------------------------------------------------------------
-- 3. Zeichnung
------------------------------------------------------------------------
local inverted = { ["not"] = true, nand = true, nor = true, xnor = true }
local base = { nand = "and", nor = "or", xnor = "xor" }
local sign = { ["and"] = "\\&", ["or"] = "$\\ge$1", xor = "=1", ["not"] = "1" }
local function width(op, us) return op == "all" and 0.3 or op == "empty" and 0.3 or us and (op == "not" and 0.6 or op:find("x", 1, true) and 1 or 0.9) or 0.8 end
local function path(s) return "\\path[%s] " .. s .. ";" end
-- Symbol mit linkem Rand x und Mitte y (nach oben); liefert den rechten Rand und
-- eine Funktion fuer den linken Rand auf der Hoehe dy
local function symbol(out, op, x, y, h, us, hide)
  local w = width(op, us)
  local b = base[op] or op
  local style = "logic gate,logic gate " .. op
  local function p(a, c) return ("(%s,%s)"):format(fmt(x + a), fmt(y + c)) end
  local back = function() return x end
  local H = h / 2
  if op == "all" or op == "empty" then
    out:node("logic gate label", { x + w / 2, y }, op == "all" and "1" or "0")
    return x + w, back
  end
  if hide or not us then
    out:rect(style, x, y - H, x + w, y + H)
    if not hide then out:node("logic gate label", { x + w / 2, y }, sign[b]) end
    if hide then return x + w, back end
  elseif b == "not" then
    H = 0.3
    out:emit(path(p(0, -H) .. " -- " .. p(w, 0) .. " -- " .. p(0, H) .. " -- cycle"):format(style))
  elseif b == "and" then
    local r, k = w / 2, 0.5523
    out:emit(path(p(0, -H) .. " -- " .. p(r, -H) .. " .. controls " .. p(r + k * r, -H) .. " and " .. p(w, -k * H) .. " .. " .. p(w, 0)
      .. " .. controls " .. p(w, k * H) .. " and " .. p(r + k * r, H) .. " .. " .. p(r, H) .. " -- " .. p(0, H) .. " -- cycle"):format(style))
  else
    -- Rueckseite: Parabel x = d (1 - (y/H)^2)
    local d, e = 0.16, b == "xor" and 0.1 or 0
    out:emit(path(p(e, -H) .. " .. controls " .. p(e + 0.5 * (w - e), -H) .. " and " .. p(e + 0.8 * (w - e), -0.55 * H) .. " .. " .. p(w, 0)
      .. " .. controls " .. p(e + 0.8 * (w - e), 0.55 * H) .. " and " .. p(e + 0.5 * (w - e), H) .. " .. " .. p(e, H)
      .. " .. controls " .. p(e + 4 * d / 3, H / 3) .. " and " .. p(e + 4 * d / 3, -H / 3) .. " .. cycle"):format(style))
    if b == "xor" then
      out:emit(path(p(0, -H) .. " .. controls " .. p(4 * d / 3, -H / 3) .. " and " .. p(4 * d / 3, H / 3) .. " .. " .. p(0, H)):format(style .. ",fill=none"))
    end
    back = function(dy) return x + d * (1 - (dy / H) ^ 2) end
  end
  if inverted[op] then
    out:emit(("\\path[%s] (%s,%s) circle[radius=%s];"):format(style, fmt(x + w + ball), fmt(y), fmt(ball)))
    return x + w + 2 * ball, back
  end
  return x + w, back
end

local kinds = D.set("and;or;not;nand;nor;xor;xnor")
local function single(q, out, M, m, rest, us)
  local op = K.trim(q.gate)
  if not kinds[op] then M.warn("\\logicGate: '" .. op .. "' unbekannt; moeglich: and, or, not, nand, nor, xor, xnor") return end
  local n = op == "not" and 1 or (op == "xor" or op == "xnor") and 2 or max(2, math.floor(tonumber(m["fan in"]) or 2))
  if rest ~= "" then out:open(rest) end
  local h = max(0.8, n * pin + 0.1)
  local lines = {}
  local x2, back = symbol({ emit = function() end, node = function() end, rect = function() end }, op, 0, 0, h, us)
  for j = 1, n do
    local y = ((n + 1) / 2 - j) * pin
    out:line("logic wire", { -0.35, y }, { back(y), y })
  end
  symbol(out, op, 0, 0, h, us, M.hidden(m, q))
  out:line("logic wire", { x2, 0 }, { x2 + 0.35, 0 })
  if rest ~= "" then out:close() end
end

local function draw(q, out, M)
  local m, rest = M.options(q)
  local us = m.gates == "us"
  if m.gates and m.gates ~= "us" and m.gates ~= "iec" then M.warn("gates=" .. tostring(m.gates) .. " unbekannt; moeglich: iec, us") end
  if q.gate then return single(q, out, M, m, rest, us) end
  local basis = m.basis
  if basis and basis ~= "nand" and basis ~= "nor" then M.warn("basis=" .. tostring(basis) .. " unbekannt; moeglich: nand, nor"); basis = nil end
  local fan = math.floor(tonumber(m["fan in"]) or 0)
  if fan == 1 or fan < 0 then M.warn("fan in: mindestens 2"); fan = 2 end
  if m.negation and m.negation ~= "gate" and m.negation ~= "circle" then M.warn("negation=" .. tostring(m.negation) .. " unbekannt; moeglich: gate, circle") end

  local exprs = M.list(q.expr)
  local names = M.variables(m, exprs)
  local n = #names
  if n > 12 then M.warn("Schaltnetz: hoechstens 12 Variablen") return end
  local tex = M.shown(m, names)
  local C = network({ basis = basis, fan = fan, circle = m.negation == "circle", flip = flip })
  local outs, truth = {}, {}
  for k, e in ipairs(exprs) do
    local t, a = M.read(e, names, m.implicit)
    if not t then return end
    if not a or K.bool(m.simplified, false) then
      if n > 6 then M.warn("Vereinfachen: hoechstens 6 Variablen") return end
      local P, cnf = M.blocks(m, t, M.free(m, names), names)
      a = (cnf and L.cnf or L.dnf)(P, n)
      t = S.codes(a, n)
    end
    outs[k], truth[k] = C.add(a), t
  end
  if #outs == 0 then return end
  for c = 0, (1 << n) - 1 do
    local v = C.values(c)
    for k, i in ipairs(outs) do if v[i] ~= truth[k][c] then error("Netz stimmt nicht mit dem Ausdruck ueberein") end end
  end
  -- Signale
  local value
  if type(m.signals) == "string" then
    local given, c = K.parse(m.signals).map, 0
    local yes = { ["1"] = true, w = true, t = true, wahr = true, ["true"] = true }
    for i, s in ipairs(names) do
      local v = given[s]
      if v == nil then M.warn("signals: Wert von " .. s .. " fehlt")
      elseif v == true or yes[v:lower()] then c = c | 1 << (i - 1) end
    end
    value = C.values(c)
  end
  local nota, sym = M.look(m, q, q.expr)
  local subterms = K.bool(m.subterms, false)
  local bubble = m.negation == "circle" and not basis
  local N = C.N
  local G = arrange(N, outs, { gap = subterms and 0.45 or 0.25, bubble = bubble })
  local hide = M.hidden(m, q)
  -- Signale laufen Stufe um Stufe durch die Gatter
  local level, depth = {}, 0
  for k = 1, G.last do for _, t in ipairs(G.layers[k]) do
    if t.kind == "gate" then
      local x = 0
      for _, p in ipairs(t.pins) do x = max(x, level[p.net] or 0) end
      level[t.net] = x + 1
      depth = max(depth, x + 1)
    end
  end end
  local upto, count = M.upto(m, q, value and depth or 0)
  if value and count ~= "" then out:emit(count) end
  local function known(net) return (level[net] or 0) <= upto end
  local function look(kind, net, neg)
    if not value or not known(net) then return "logic " .. kind end
    return "logic " .. kind .. ",logic " .. kind .. (value[net] ~= (neg or false) and " on" or " off")
  end

  if rest ~= "" then out:open(rest) end
  -- Waagrechte Lage
  local X, x = {}, (n > 0 and (n - 1) * rail or 0) + 0.45
  for k = 1, G.last do
    if k > 1 then
      local c = G.channel[k]
      c.x = x + 0.2
      x = x + 0.4 + max(0, c.tracks - 1) * track
    end
    local w, balls = 0, false
    for _, t in ipairs(G.layers[k]) do
      if t.kind == "gate" then
        local op = N[t.node].op
        w = max(w, width(op, us) + (inverted[op] and 2 * ball or 0))
        for _, p in ipairs(t.pins) do balls = balls or p.neg end
        if subterms and #N[t.node] > 0 then
          t.label = S.tex(N[t.node].ast, tex, nota, sym)
          -- Breite geschaetzt: Zeichen ohne Klammern und mit einem je Befehl
          w = max(w, 0.19 * utf8.len((t.label:gsub("\\%a+%s*", "x"):gsub("[{}%s_^]", ""))) + 0.1)
        end
      elseif t.neg then balls = true end
    end
    if balls then x = x + 2 * ball end
    X[k] = x
    x = x + w
    G.layers[k].right = x
  end
  local shapes, wires, dots = {}, {}, {}
  local function wire(net, x1, y1, x2, y2)
    if abs(x1 - x2) + abs(y1 - y2) > 1e-6 then wires[#wires + 1] = { net, x1, -y1, x2, -y2 } end
  end
  local top, bottom = math.huge, -math.huge
  for _, T in ipairs(G.layers) do for _, t in ipairs(T) do top, bottom = min(top, t.y - t.h / 2), max(bottom, t.y + t.h / 2) end end
  top = top - (subterms and 0.45 or 0.25)
  -- linker Rand der Anschluesse
  local dry = { emit = function() end, node = function() end, rect = function() end }
  local function edge(t, p, k)
    if t.kind ~= "gate" then return X[k] - (t.neg and 2 * ball or 0) end
    local _, back = symbol(dry, N[t.node].op, X[k], 0, t.h, us, hide)
    return back(p.off) - (p.neg and 2 * ball or 0)
  end
  local taps = {}
  for k, T in ipairs(G.layers) do
    for _, t in ipairs(T) do
      for _, p in ipairs(t.pins) do
        local y, x2 = t.y + p.off, edge(t, p, k)
        if k == 1 and N[p.net].op == "set" then
          local v = N[p.net].i
          taps[v] = taps[v] or {}
          table.insert(taps[v], y)
          taps[v].net = p.net
          wire(p.net, (v - 1) * rail, y, x2, y)
        elseif k > 1 then
          local c = G.channel[k]
          for _, r in ipairs(c.nets) do
            if r.net == p.net then wire(p.net, r.track and c.x + (r.track - 1) * track or G.layers[k - 1].right, y, x2, y) end
          end
        end
        if p.neg then shapes[#shapes + 1] = { "ball", x2 + ball, -y } end
      end
      if t.kind == "pass" then wire(t.net, X[k], t.y, T.right, t.y)
      elseif t.kind == "gate" then
        local x2 = symbol(dry, N[t.node].op, X[k], 0, t.h, us, hide)
        wire(t.net, x2, t.y, T.right, t.y)
        shapes[#shapes + 1] = { "gate", t, k }
      else
        if t.neg then shapes[#shapes + 1] = { "ball", X[k] - ball, -t.y } end
        shapes[#shapes + 1] = { "out", t, k }
      end
    end
    if k > 1 then
      local c = G.channel[k]
      for _, r in ipairs(c.nets) do
        if r.track then              -- sonst gerade durch
          local xs = c.x + (r.track - 1) * track
          wire(r.net, G.layers[k - 1].right, r.y, xs, r.y)
          wire(r.net, xs, r.top, xs, r.bottom)
          local count = {}
          local function touch(y) y = math.floor(y * 1e4 + 0.5); count[y] = (count[y] or 0) + 1 end
          touch(r.y); touch(r.top); touch(r.bottom)
          for _, y in ipairs(r.to) do touch(y) end
          -- innere Punkte haben schon zwei senkrechte Enden
          for y, z in pairs(count) do
            local inner = y / 1e4 > r.top + 1e-3 and y / 1e4 < r.bottom - 1e-3
            if inner or z > 2 then dots[#dots + 1] = { r.net, xs, -y / 1e4 } end
          end
        end
      end
    end
  end
  for i = 1, n do
    local xr, T = (i - 1) * rail, taps[i]
    local low = bottom
    if T then
      table.sort(T)
      low = T[#T]
      for j = 1, #T - 1 do dots[#dots + 1] = { T.net, xr, -T[j] } end
    end
    local net = T and T.net
    if net then wire(net, xr, top, xr, low) else out:line("logic wire", { xr, -top }, { xr, -low }) end
    out:node("logic input", { xr, -top }, "$" .. tex[i] .. "$")
    if value and net then out:node("logic input", { xr, -top + 0.35 }, value[net] and "1" or "0") end
  end
  table.sort(dots, function(a, b) if a[2] ~= b[2] then return a[2] < b[2] end return a[3] < b[3] end)
  -- erst 0, dann 1, damit hervorgehobene Leitungen oben liegen
  for pass = 0, 1 do
    for _, w in ipairs(wires) do
      if (value and value[w[1]] and known(w[1]) and 1 or 0) == pass then out:line(look("wire", w[1]), { w[2], w[3] }, { w[4], w[5] }) end
    end
  end
  for _, d in ipairs(dots) do out:emit(("\\path[%s] (%s,%s) circle[radius=0.045];"):format(look("junction", d[1]), fmt(d[2]), fmt(d[3]))) end
  local labels = M.list(m.outputs)
  for _, s in ipairs(shapes) do
    if s[1] == "ball" then
      out:emit(("\\path[logic gate] (%s,%s) circle[radius=%s];"):format(fmt(s[2]), fmt(s[3]), fmt(ball)))
    elseif s[1] == "gate" then
      local t = s[2]
      symbol(out, N[t.node].op, X[s[3]], -t.y, t.h, us, hide)
      if t.label and not hide then out:node("logic subterm", { X[s[3]], -t.y + t.h / 2 }, "$" .. t.label .. "$") end
    else
      local t = s[2]
      local name = labels[t.index] or (#outs == 1 and "f" or "f_{" .. t.index .. "}")
      name = name:match("^%$(.*)%$$") or name
      if value then name = name .. "=" .. (not known(outs[t.index]) and "\\phantom{0}" or value[outs[t.index]] and "1" or "0") end
      out:node("logic output", { X[s[3]], -t.y }, "$" .. name .. "$")
    end
  end
  if rest ~= "" then out:close() end
  return { G = G, X = X, wires = wires, dots = dots, N = N }      -- zum Pruefen
end

return setmetatable({ network = network, arrange = arrange }, { __call = function(_, q, out, M) return draw(q, out, M) end })
