-- hhgym-arithmetic-finance.lua -- Zinsrechnung: Rechenwege, Tabellen, Diagramme
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Gerechnet wird in hhgym-arithmetic-calc-finance.lua, Rechenwege setzt hhgym-cas-steps.lua.
return function(T)
local K, N, Q, R, D, warn = T.K, T.N, T.Q, T.R, T.D, T.warn
local F = require("hhgym-arithmetic-calc-finance")
local St = require("hhgym-cas-steps")
local max, min, floor, ceil = math.max, math.min, math.floor, math.ceil
local trim, fmt = K.trim, K.fmt
local function m(s) return "$" .. s .. "$" end
local function word(lang, de, en) return lang == "de" and de or en end

------------------------------------------------------------------------
-- Angaben "K=1200, p=2.5, t=90 days"
------------------------------------------------------------------------
local units = { day = "d", days = "d", d = "d", tag = "d", tage = "d", month = "m", months = "m", m = "m", monat = "m", monate = "m",
  year = "y", years = "y", y = "y", a = "y", jahr = "y", jahre = "y" }
local function read(s, cmd, known)
  local V = {}
  for _, x in ipairs(K.splittop(K.stripbraces(s or ""))) do
    local i = K.findeq(x)
    if i then
      local k, v = trim(x:sub(1, i - 1)), trim(x:sub(i + 1))
      if not known[k] then warn(cmd .. ": '" .. k .. "' ist keine Angabe")
      else
        local a, u = v:match("^(.-)%s*(%a+)$")
        if k == "t" and a then
          V.unit = units[u:lower()]
          if not V.unit then warn(cmd .. ": Zeit in days, months oder years angeben") end
          v = a
        end
        v = v:gsub("\\?%%$", "")
        V[k] = T.number(v)
        if V[k].neg or Q.value(V[k].q) <= 0 and k ~= "p" then warn(cmd .. ": " .. k .. " muss positiv sein") V[k] = N.parse("1") end
      end
    elseif trim(x) ~= "" then warn(cmd .. ": '" .. trim(x) .. "' ist nicht lesbar, erwartet wird Name=Zahl") end
  end
  return V
end
local function cents(z) return floor(Q.value(z.q) * 100 + 0.5) end
local function years(z, cmd)
  local n = z and floor(Q.value(z.q) + 0.5) or 5
  if n < 1 or n > 60 then warn(cmd .. ": erwartet werden 1 bis 60 Jahre") n = max(1, min(60, n)) end
  return n
end
local function moneytex(c, G)              -- Cent mit zwei Stellen
  return N.tex(N.parse(("%d.%02d"):format(c // 100, c % 100)), { lang = G.lang, group = G.group, reduce = false })
end
local function decimaltex(x, k, G)         -- gerundete Zahl ohne Nullen am Ende; zweites Ergebnis: gerundet
  local s = ("%." .. k .. "f"):format(x)
  local exact = math.abs(tonumber(s) - x) < 1e-9 * max(1, math.abs(x))
  if s:find("%.") then s = s:gsub("0+$", ""):gsub("%.$", "") end
  return N.tex(N.parse(s), { lang = G.lang, group = G.group }), not exact
end
local function unittex(mm) return mm.unit == "none" and "" or "\\,\\text{" .. (type(mm.unit) == "string" and mm.unit or "€") .. "}" end

------------------------------------------------------------------------
-- Rechenwege
------------------------------------------------------------------------
-- L.formula: Ausgangsformel; L.solved: Zwischenschritte bis zur gesuchten Groesse; L.numbers: mit Zahlen
local function calculation(L, mm, G)
  local layout = mm.layout or "lines"
  if not ({ lines = 1, line = 1, result = 1, display = 1 })[layout] then warn("layout: erwartet wird lines, line, result oder display") layout = "lines" end
  local res = K.bool(mm.gap, false) and "\\text{\\arithGap{$" .. L.result .. "$}}" or L.result
  local eq = L.rounded and "\\approx " or "="
  if layout == "result" then return "\\ensuremath{" .. (K.bool(mm.equation, false) and L.name .. eq or "") .. res .. "}" end
  local letters = K.bool(mm.letters, true)
  local w = St.lines()
  if letters then
    w.put(L.formula)
    for _, s in ipairs(L.solved) do w.put(s) end
    w.open() w.put("=" .. L.numbers)
  else w.put(L.name .. "=" .. L.numbers) end
  w.open() w.put(eq .. res)
  if L.remark then w.remark("\\text{" .. L.remark .. "}") end
  local rows = w.rows()
  if layout == "line" then                 -- nur die aufgeloeste Formel, fortlaufend
    local last = L.solved[#L.solved] or L.formula
    return "\\ensuremath{" .. (letters and last .. "=" or L.name .. "=") .. L.numbers .. eq .. res .. "}"
  end
  if layout == "display" then return St.tex(rows) end
  return "\\ensuremath{" .. St.tex(rows, true) .. "}"
end
local textkeys = "unit;digits;days;layout;letters;gap;equation"
local function given(z, G) return N.tex(z, { lang = G.lang, group = G.group, reduce = false }) end
local function missing(V, L, cmd, default)
  local miss = {}
  for _, k in ipairs(L) do if not V[k] then miss[#miss + 1] = k end end
  if #miss == 1 then return V, miss[1] end
  warn(cmd .. ": genau eine der Angaben " .. table.concat(L, ", ") .. " muss fehlen")
  return read(default, cmd, D.set(table.concat(L, ";"))), L[#L]
end

T.textknown.arithInterest = D.set(textkeys)
T.texts.arithInterest = function(a, mm, G, lang)
  local L = { "K", "p", "t", "Z" }
  local V, find = missing(read(a[1], "arithInterest", D.set("K;p;t;Z")), L, "arithInterest", "K=1000, p=3, t=1")
  local days = mm.days == "365" and 365 or 360
  if mm.days and mm.days ~= "365" and mm.days ~= "360" then warn("days: erwartet wird 360 oder 365") end
  local u = V.unit or "y"
  if find == "t" and mm.time then u = units[tostring(mm.time)] or "y" end
  local base = ({ d = days, m = 12, y = 1 })[u]
  local n = {}
  for _, k in ipairs(L) do n[k] = V[k] and Q.value(V[k].q) end
  if n.p == 0 then warn("arithInterest: der Zinssatz darf nicht 0 sein") n.p = 1 end
  if n.t then n.t = n.t / base end
  local _, x = F.solve("simple", n)
  local s = lang == "de" and { K = "K", p = "p", t = "t", Z = "Z" } or { K = "P", p = "p", t = "t", Z = "I" }
  local g, e = {}, unittex(mm)
  for _, k in ipairs(L) do g[k] = V[k] and given(V[k], G) .. ((k == "K" or k == "Z") and e or "") end
  local function frac(c, o)                -- Bruch mit den Buchstaben oder Zahlen aus c
    local top, low = { c.Z, "100" }, {}
    if base > 1 then top[#top + 1] = tostring(base) end
    for _, k in ipairs { "K", "p", "t" } do if k ~= find then low[#low + 1] = c[k] end end
    return "\\frac{" .. table.concat(top, "\\cdot ") .. "}{" .. table.concat(low, "\\cdot ") .. "}"
  end
  local function forward(c) return "\\frac{" .. c.K .. "\\cdot " .. c.p .. "}{100}\\cdot " .. (base > 1 and "\\frac{" .. c.t .. "}{" .. base .. "}" or c.t) end
  local C = { name = find == "p" and s.p or s[find], formula = s.Z .. "=" .. forward(s), solved = {} }
  if find == "Z" then C.numbers = forward(g)
  else
    C.solved[1] = s[find] .. "=" .. frac(s)
    C.numbers = frac(g)
  end
  if find == "K" or find == "Z" then
    local c = floor(x * 100 + 0.5 + 1e-9)
    C.result, C.rounded = moneytex(c, G) .. e, math.abs(c / 100 - x) > 1e-9 * max(1, x)
  elseif find == "p" then C.result, C.rounded = decimaltex(x, floor(R.num(mm.digits, 2)), G)
  else
    C.result, C.rounded = decimaltex(x * base, floor(R.num(mm.digits, 2)), G)
    C.result = C.result .. "\\,\\text{" .. (({ d = { "Tage", "days" }, m = { "Monate", "months" }, y = { "Jahre", "years" } })[u][lang == "de" and 1 or 2]) .. "}"
  end
  return calculation(C, mm, G)
end
T.textknown.arithInterest.time = true

T.textknown.arithCompound = D.set(textkeys)
T.texts.arithCompound = function(a, mm, G, lang)
  local L = { "K", "p", "n", "E" }
  local V, find = missing(read(a[1], "arithCompound", D.set("K;p;n;E")), L, "arithCompound", "K=1000, p=3, n=5")
  local n = {}
  for _, k in ipairs(L) do n[k] = V[k] and Q.value(V[k].q) end
  if n.K and n.E and n.E <= n.K then warn("arithCompound: das Endkapital E muss groesser als K sein") n.E = 2 * n.K V.E = N.fromq(V.K.q * 2) end
  if n.p == 0 then warn("arithCompound: der Zinssatz darf nicht 0 sein") n.p = 1 V.p = N.parse("1") end
  local _, x = F.solve("compound", n)
  local C0 = lang == "de" and "K" or "P"
  local s = { K = C0 .. "_{0}", E = C0 .. "_{n}", p = "p", n = "n" }
  local g, e = {}, unittex(mm)
  for _, k in ipairs(L) do g[k] = V[k] and given(V[k], G) .. ((k == "K" or k == "E") and e or "") end
  local function q(p) return "1+\\frac{" .. p .. "}{100}" end
  local function b(p) return "\\left(" .. q(p) .. "\\right)" end
  local fac = V.p and N.tex(N.fromq(Q.new(1) + V.p.q / 100), { lang = G.lang, group = G.group })
  local C = { name = s[find], formula = s.E .. "=" .. s.K .. "\\cdot " .. b("p") .. "^{n}", solved = {} }
  local digits = floor(R.num(mm.digits, 2))
  local ratio = "\\frac{" .. s.E .. "}{" .. s.K .. "}"
  if find == "E" then C.numbers = g.K .. "\\cdot " .. fac .. "^{" .. g.n .. "}"
  elseif find == "K" then
    C.solved[1] = s.K .. "=\\frac{" .. s.E .. "}{" .. b("p") .. "^{n}}"
    C.numbers = "\\frac{" .. g.E .. "}{" .. fac .. "^{" .. g.n .. "}}"
  elseif find == "p" then
    C.solved = { b("p") .. "^{n}=" .. ratio, q("p") .. "=\\sqrt[n]{" .. ratio .. "}", "p=100\\cdot\\left(\\sqrt[n]{" .. ratio .. "}-1\\right)" }
    C.numbers = "100\\cdot\\left(\\sqrt[" .. g.n .. "]{\\frac{" .. given(V.E, G) .. "}{" .. given(V.K, G) .. "}}-1\\right)"
  else
    C.solved = { b("p") .. "^{n}=" .. ratio, "n=\\log_{1+\\frac{p}{100}}\\left(" .. ratio .. "\\right)" }
    C.numbers = "\\frac{\\lg\\left(\\frac{" .. given(V.E, G) .. "}{" .. given(V.K, G) .. "}\\right)}{\\lg\\left(" .. fac .. "\\right)}"
    C.remark = word(lang, "erreicht nach " .. ceil(x - 1e-9) .. " Jahren", "reached after " .. ceil(x - 1e-9) .. " years")
  end
  if find == "E" or find == "K" then
    local c = floor(x * 100 + 0.5 + 1e-9)
    C.result, C.rounded = moneytex(c, G) .. e, math.abs(c / 100 - x) > 1e-9 * max(1, x)
  else C.result, C.rounded = decimaltex(x, digits, G) end
  return calculation(C, mm, G)
end

T.textknown.arithEffectiveRate = D.set(textkeys)
T.texts.arithEffectiveRate = function(a, mm, G)
  local V = read(a[1], "arithEffectiveRate", D.set("p;m"))
  V.p, V.m = V.p or N.parse("6"), V.m or N.parse("12")
  local p, k = Q.value(V.p.q), max(1, floor(Q.value(V.m.q) + 0.5))
  local function f(p_, m_) return "100\\cdot\\left(\\left(1+\\frac{" .. p_ .. "}{100\\cdot " .. m_ .. "}\\right)^{" .. m_ .. "}-1\\right)" end
  local C = { name = "p_{\\text{eff}}", formula = "p_{\\text{eff}}=" .. f("p", "m"), solved = {}, numbers = f(given(V.p, G), tostring(k)) }
  C.result, C.rounded = decimaltex(F.effective(p, k), floor(R.num(mm.digits, 2)), G)
  return calculation(C, mm, G)
end

------------------------------------------------------------------------
-- Tabellen
------------------------------------------------------------------------
local tablekeys = "unit;heads;blank;gaps;seed;row height;total"
-- columns: { Feld, Kopf }; sums: Felder mit Summe
local function draw(C, mm, rows, columns, sums)
  local o, lang = C.o, C.lang
  local G = { lang = lang, group = C.fmt.group }
  local e = mm.unit == "none" and "" or word(lang, " in ", " in ") .. (type(mm.unit) == "string" and mm.unit or "€")
  local heads = type(mm.heads) == "string" and K.splittop(K.stripbraces(mm.heads)) or {}
  local head, L = {}, {}
  for c, k in ipairs(columns) do
    head[c] = heads[c] and trim(heads[c]) or k[2] .. (c > 1 and e or "")
  end
  for i, r in ipairs(rows) do
    L[i] = {}
    for c, k in ipairs(columns) do L[i][c] = c == 1 and m(tostring(r.year)) or m(moneytex(r[k[1]], G)) end
  end
  if K.bool(mm.total, false) then
    local t = { word(lang, "Summe", "total") }
    for c = 2, #columns do
      local k, s = columns[c][1], 0
      for _, r in ipairs(rows) do s = s + r[k] end
      t[c] = sums[k] and m(moneytex(s, G)) or ""
    end
    L[#L + 1] = t
  end
  local w = #columns - 1
  local S = T.gapset(mm.gaps, mm.seed, #L * w - 1) or {}
  local blank = K.bool(mm.blank, false)
  require("hhgym-base-table").draw(o, { style = "arith finance", head = head, rows = L, h = R.num(mm["row height"], 0.6), sol = C.sol,
    stage = function(r, c) return c == 1 and r <= #rows and 1 or r + 1 end,
    hide = function(r, c)                  -- der erste Betrag ist gegeben
      local i = (r - 1) * w + c - 2
      return c > 1 and i > 0 and (blank or S[i])
    end,
    cell = function(r) if r > #rows then return "arith finance total" end end })
end
local function plan(V, cmd)
  if not V.p then warn(cmd .. ": der Zinssatz p fehlt") V.p = N.parse("3") end
  return V.p.q
end
T.known.arithInterestTable = tablekeys .. ";kind"
T.cmd.arithInterestTable = function(_, mm, C, a)
  local V = read(a[1], "arithInterestTable", D.set("K;p;n"))
  local p = plan(V, "arithInterestTable")
  if mm.kind and mm.kind ~= "simple" and mm.kind ~= "compound" then warn("kind: erwartet wird compound oder simple") end
  local L = F.growth(cents(V.K or N.parse("1000")), p, years(V.n, "arithInterestTable"), mm.kind == "simple")
  draw(C, mm, L, { { "year", word(C.lang, "Jahr", "year") }, { "start", word(C.lang, "Anfang", "start") }, { "interest", word(C.lang, "Zinsen", "interest") }, { "last", word(C.lang, "Ende", "end") } }, { interest = true })
end
T.known.arithSavings = tablekeys .. ";at"
T.cmd.arithSavings = function(_, mm, C, a)
  local V = read(a[1], "arithSavings", D.set("R;p;n;K"))
  local p = plan(V, "arithSavings")
  if mm.at and mm.at ~= "begin" and mm.at ~= "end" then warn("at: erwartet wird begin oder end") end
  local L = F.savings(cents(V.R or N.parse("100")), p, years(V.n, "arithSavings"), V.K and cents(V.K) or 0, mm.at == "end")
  draw(C, mm, L, { { "year", word(C.lang, "Jahr", "year") }, { "start", word(C.lang, "Anfang", "start") }, { "deposit", word(C.lang, "Einzahlung", "deposit") },
    { "interest", word(C.lang, "Zinsen", "interest") }, { "last", word(C.lang, "Ende", "end") } }, { deposit = true, interest = true })
end
local function repayment(V, mm, cmd)
  local p = plan(V, cmd)
  local constant = mm.kind == "constant"
  if mm.kind and not constant and mm.kind ~= "annuity" then warn("kind: erwartet wird annuity oder constant") end
  local o = {}
  if V.A then if constant then o.repay = cents(V.A) else o.pay = cents(V.A) end
  else o.years, o.constant = years(V.n, cmd), constant end
  local L, err = F.repayment(cents(V.K or N.parse("10000")), p, o)
  if not L then warn(cmd .. ": " .. err) L = F.repayment(1000000, Q.new(4), { years = 5 }) end
  return L
end
T.known.arithRepayment = tablekeys .. ";kind"
T.cmd.arithRepayment = function(_, mm, C, a)
  local L = repayment(read(a[1], "arithRepayment", D.set("K;p;n;A")), mm, "arithRepayment")
  draw(C, mm, L, { { "year", word(C.lang, "Jahr", "year") }, { "start", word(C.lang, "Restschuld", "debt") }, { "interest", word(C.lang, "Zinsen", "interest") },
    { "repay", word(C.lang, "Tilgung", "repayment") }, { "pay", word(C.lang, "Rate", "instalment") }, { "last", word(C.lang, "Rest am Ende", "remaining") } },
    { interest = true, repay = true, pay = true })
end

------------------------------------------------------------------------
-- Diagramme
------------------------------------------------------------------------
local chartkeys = "width;height;unit;ticks;legend;values;blank"
-- parts[i] = { Stil, Name }; bars[i] = Anteile in Cent von unten nach oben
local function chart(C, mm, bars, parts, labels)
  local o, lang = C.o, C.lang
  local G = { lang = lang, group = C.fmt.group }
  local w, h = R.num(mm.width, 9), R.num(mm.height, 5)
  local top = 0
  for _, b in ipairs(bars) do local s = 0 for _, v in ipairs(b) do s = s + v end top = max(top, s) end
  if top <= 0 then return end
  local step = mm.ticks and R.num(mm.ticks, 0) * 100 or 0
  if step <= 0 or top / step > 40 then
    if step ~= 0 then warn("ticks: Abstand ungeeignet") end
    step = floor(Q.value(T.nice(top, 6)) + 0.5)
  end
  local limit = ceil(top / step - 1e-9) * step
  local function y(v) return v / limit * h end
  local n = #bars
  local dx = w / n
  o:stage(1)
  for k = 0, floor(limit / step + 1e-9) do
    if k > 0 then o:line("arith finance grid", { 0, y(k * step) }, { w, y(k * step) }) end
    local t = N.tex(N.parse(fmt(k * step / 100)), G)
    o:node("arith finance label, anchor=east", { -0.12, y(k * step) }, m(t))
    o:track(-0.3 - T.width(t), y(k * step))
  end
  local every = max(1, ceil(0.45 / dx))
  local blank = K.bool(mm.blank, false)
  for i, b in ipairs(bars) do
    local s = 0
    o:stage(i + 1)
    for j, v in ipairs(b) do
      if v > 0 and (not blank or C.sol or i == 1) then o:rect("arith finance bar, " .. parts[j][1], (i - 0.85) * dx, y(s), (i - 0.15) * dx, y(s + v)) end
      s = s + v
    end
    if K.bool(mm.values, false) and (not blank or C.sol or i == 1) then o:node("arith finance label, anchor=south", { (i - 0.5) * dx, y(s) + 0.05 }, m(moneytex(s, G))) end
    o:stage(1)
    if (labels[i] % every) == 0 or n <= 12 and every == 1 then o:node("arith finance label, anchor=north", { (i - 0.5) * dx, -0.08 }, m(tostring(labels[i]))) end
  end
  o:line("arith finance axis", { 0, 0 }, { w + 0.4, 0 })
  o:line("arith finance axis", { 0, 0 }, { 0, h + 0.5 })
  o:node("arith finance label, anchor=west", { w + 0.45, 0 }, word(lang, "Jahr", "year"))
  if mm.unit ~= "none" then o:node("arith finance label, anchor=south", { 0, h + 0.5 }, word(lang, "Betrag in ", "amount in ") .. (type(mm.unit) == "string" and mm.unit or "€")) end
  o:track(-0.8, -0.6) o:track(w + 1.4, h + 1)
  if K.bool(mm.legend, true) then
    local x = 0
    for _, p in ipairs(parts) do
      o:rect("arith finance bar, " .. p[1], x, -1.05, x + 0.32, -0.78)
      o:node("arith finance label, anchor=west", { x + 0.4, -0.92 }, p[2])
      x = x + 0.9 + T.width(p[2])
    end
    o:track(x, -1.2)
  end
end
T.known.arithInterestChart = chartkeys
T.cmd.arithInterestChart = function(_, mm, C, a)
  local V = read(a[1], "arithInterestChart", D.set("K;p;n"))
  local p, c, n = plan(V, "arithInterestChart"), cents(V.K or N.parse("1000")), years(V.n or N.parse("10"), "arithInterestChart")
  local A, B = F.growth(c, p, n, true), F.growth(c, p, n)
  local bars, labels = { { c, 0, 0 } }, { 0 }
  for i = 1, n do
    local z = A[i].last - c
    bars[i + 1], labels[i + 1] = { c, z, max(0, B[i].last - c - z) }, i
  end
  chart(C, mm, bars, { { "arith finance capital", word(C.lang, "Kapital", "capital") }, { "arith finance interest", word(C.lang, "Zinsen auf das Kapital", "interest on the capital") },
    { "arith finance compound", word(C.lang, "Zinsen auf Zinsen", "interest on interest") } }, labels)
end
T.known.arithRepaymentChart = chartkeys .. ";kind"
T.cmd.arithRepaymentChart = function(_, mm, C, a)
  local L = repayment(read(a[1], "arithRepaymentChart", D.set("K;p;n;A")), mm, "arithRepaymentChart")
  local bars, labels = {}, {}
  for i, r in ipairs(L) do bars[i], labels[i] = { r.repay, r.interest }, i end
  chart(C, mm, bars, { { "arith finance capital", word(C.lang, "Tilgung", "repayment") }, { "arith finance interest", word(C.lang, "Zinsen", "interest") } }, labels)
end
end
