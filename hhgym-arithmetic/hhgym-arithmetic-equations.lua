-- hhgym-arithmetic-equations.lua -- lineare Gleichungen: loesen, Waage, Streifenbild, Operatorkette
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D, N, Q, R, warn = T.K, T.D, T.N, T.Q, T.R, T.warn
local max, min, floor, abs = math.max, math.min, math.floor, math.abs
local trim, fmt = K.trim, K.fmt
local val = Q.value
local zero, one = Q.new(0), Q.new(1)
local function m(s) return "$" .. s .. "$" end
local function pt(x, y) return "(" .. fmt(x) .. "," .. fmt(y) .. ")" end
local function box(s, on) return on and "\\arithgap{" .. m(s) .. "}" or m(s) end
local function same(p, q) return Q.cmp(p, q) == 0 end
-- abbrechende Dezimalzahlen bleiben Dezimalzahlen, alles andere wird ein Bruch
local function tex(q, F)
  local z = N.fromq(q)
  local f = F.format or z.rep ~= "" and "fraction" or nil
  return N.tex(z, { lang = F.lang, group = F.group, format = f })
end
local function divided(F) return F.lang == "de" and "\\mathbin{:}" or "\\div " end

------------------------------------------------------------------------
-- Gleichung lesen: jede Seite wird zu a*x + b
------------------------------------------------------------------------
local function side(s)
  local i, var = 1, nil
  local sum
  local function atom()
    local c = s:sub(i, i)
    if c == "(" then
      i = i + 1
      local e = sum()
      if not e or s:sub(i, i) ~= ")" then return nil end
      i = i + 1
      return e
    end
    local a = s:match("^%d+[.,]?%d*()", i)
    if a then
      local z = N.parse(s:sub(i, a - 1), true)
      i = a
      return z and { zero, z.q }
    end
    if c:match("%a") then
      if var and var ~= c then return nil end
      var = c
      i = i + 1
      return { one, zero }
    end
  end
  local function product()
    local neg = false
    while s:sub(i, i) == "-" do neg = not neg i = i + 1 end
    local a = atom()
    while a do
      local c = s:sub(i, i)
      if c == "*" or c:match("[%a(]") then
        if c == "*" then i = i + 1 end
        local minus = s:sub(i, i) == "-"
        if minus then i = i + 1 end
        local b = atom()
        if not b or not Q.iszero(a[1]) and not Q.iszero(b[1]) then return nil end
        a = Q.iszero(a[1]) and { a[2] * b[1], a[2] * b[2] } or { a[1] * b[2], a[2] * b[2] }
        if minus then a = { -a[1], -a[2] } end
      elseif c == ":" then
        i = i + 1
        local b = atom()
        if not b or not Q.iszero(b[1]) or Q.iszero(b[2]) then return nil end
        a = { a[1] / b[2], a[2] / b[2] }
      else break end
    end
    if a and neg then a = { -a[1], -a[2] } end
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
      a = c == "+" and { a[1] + b[1], a[2] + b[2] } or { a[1] - b[1], a[2] - b[2] }
    end
    return a
  end
  local e = sum()
  if e and i == #s + 1 then return e, var end
end
local function clean(s)
  return ((s or ""):gsub("\\cdot%s*", "*"):gsub("·", "*"):gsub("−", "-"):gsub("÷", ":"):gsub("/", ":"):gsub("[%s~]", ""))
end
-- die Eingabe unveraendert setzen: Zahlen, Rechenzeichen, einfache Brueche 3/4
local function original(s, F)
  s = (s or ""):gsub("\\cdot%s*", "*"):gsub("·", "*"):gsub("−", "-"):gsub("÷", ":"):gsub("[%s~]", "")
  s = s:gsub("(%d+)/(%d+)", "\1%1\2%2\3")
  s = s:gsub("%d+[.,]%d+", function(x) return N.tex(N.parse(x), { lang = F.lang, group = F.group }) end)
  s = s:gsub("%d%d%d%d%d+", function(x) return N.tex(N.parse(x), { lang = F.lang, group = F.group }) end)
  s = s:gsub("\1(%d+)\2(%d+)\3", "\\tfrac{%1}{%2}"):gsub("%*", "\\cdot "):gsub("[:/]", function() return divided(F) end)
  return s
end
local function equation(s, cmd, default)
  local l, r = clean(s):match("^([^=]+)=([^=]+)$")
  local a, v, b, w
  if l then
    a, v = side(l)
    b, w = side(r)
  end
  if not a or not b or v and w and v ~= w then
    warn(cmd .. ": Gleichung '" .. tostring(s) .. "' nicht lesbar, erwartet wird eine lineare Gleichung wie " .. default)
    return equation(default, cmd, default)
  end
  return { a[1], a[2], b[1], b[2], var = v or w or "x", text = s }
end
local function linear(a, b, v, F)                      -- a*x + b
  local s = ""
  if not Q.iszero(a) then
    local t = same(a, one) and "" or same(a, -one) and "-" or tex(a, F)
    s = t .. v
  end
  if not Q.iszero(b) or s == "" then
    s = s .. (s ~= "" and val(b) > 0 and "+" or "") .. tex(b, F)
  end
  return s
end
local function show(e, F) return linear(e[1], e[2], e.var, F), linear(e[3], e[4], e.var, F) end
-- Aequivalenzumformungen: { {e=, op=TeX der naechsten Umformung}, ... }; Ergebnis x oder "none", "all"
local function solve(e, F)
  local v = e.var
  local L = { { e = e } }
  local function go(op, a, b, c, d)
    L[#L].op = op
    e = { a, b, c, d, var = v }
    L[#L + 1] = { e = e }
  end
  local function plus(q, x) return (val(q) < 0 and "-" or "+") .. (x and same(q < zero and -q or q, one) and "" or tex(val(q) < 0 and -q or q, F)) .. (x and v or "") end
  if not Q.iszero(e[1]) and not Q.iszero(e[3]) then    -- der kleinere x-Term faellt weg
    local q = val(e[1]) >= val(e[3]) and e[3] or e[1]
    go(plus(-q, true), e[1] - q, e[2], e[3] - q, e[4])
  end
  if Q.iszero(e[1]) and Q.iszero(e[3]) then return L, same(e[2], e[4]) and "all" or "none" end
  local left = not Q.iszero(e[1])
  local b = left and e[2] or e[4]
  if not Q.iszero(b) then go(plus(-b), e[1], e[2] - b, e[3], e[4] - b) end
  local a = left and e[1] or e[3]
  if not same(a, one) then
    local op
    if not a.x and a.d ~= 1 then op = "\\cdot " .. (val(a) < 0 and "(" .. tex(one / a, F) .. ")" or tex(one / a, F))
    else op = divided(F) .. (val(a) < 0 and "(" .. tex(a, F) .. ")" or tex(a, F)) end
    go(op, e[1] / a, zero + e[2] / a, e[3] / a, zero + e[4] / a)
  end
  return L, left and e[4] or e[2]
end
T.equation = { parse = equation, solve = solve }

T.textknown.arithSolve = D.set("step;highlight;layout;operations;check;gap;blank;format;solution")
T.texts.arithSolve = function(a, mm, F, lang)
  if mm.format == "decimal" then F.format = "decimal" elseif mm.format ~= "fraction" and mm.format ~= "mixed" then F.format = nil end
  local de = lang == "de"
  if not mm.format and (a[1] or ""):find("[:/]") then F.format = "fraction" end
  local e = equation(a[1], "arithSolve", "3x+2=14")
  local L, x = solve(e, F)
  local text = clean(e.text) ~= "" and e.text or "3x+2=14"
  local lt, rt = text:match("^([^=]+)=([^=]+)$")
  local rows = {}
  local ol, orr = original(lt, F), original(rt, F)
  -- schon vereinfacht, auch mit der Zahl vorn: 10-2x
  local function plain(s, p, q)
    s = s:gsub("\\tfrac", "\\frac")
    if s == linear(p, q, e.var, F) then return true end
    return not Q.iszero(p) and not Q.iszero(q) and s == tex(q, F) .. (val(p) > 0 and "+" or "") .. linear(p, zero, e.var, F)
  end
  local simple = plain(ol, e[1], e[2]) and plain(orr, e[3], e[4])
  if not simple then rows[1] = { ol, orr } end
  for i, s in ipairs(L) do
    local l, r = show(s.e, F)
    if simple and i == 1 then l, r = ol, orr end
    rows[#rows + 1] = { l, r, s.op }
  end
  local last = L[#L].e
  if type(x) ~= "string" and Q.iszero(last[1]) then rows[#rows + 1] = { e.var, tex(x, F) } end
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local function hide(s) return "\\text{\\arithgap{" .. m(s) .. "}}" end
  local result
  if type(x) == "string" then
    result = x == "none" and (de and "keine Lösung" or "no solution") or (de and "jede Zahl ist Lösung" or "every number is a solution")
    result = "\\text{" .. result .. "}"
  end
  if mm.layout == "line" then
    local s = ol .. "=" .. orr .. "\\;\\Rightarrow\\;"
    if result then return "\\ensuremath{" .. s .. ((gap or blank) and hide(result) or result) .. "}" end
    return "\\ensuremath{" .. s .. e.var .. "=" .. ((gap or blank) and hide(tex(x, F)) or tex(x, F)) .. "}"
  end
  if mm.layout and mm.layout ~= "lines" then warn("layout: erwartet wird lines oder line") end
  local ops = K.bool(mm.operations, true)
  local t = {}
  for i, r in ipairs(rows) do
    local l, q, op = r[1], r[2]:gsub("^%-", "{-}"), r[3]
    if i > 1 and blank then l, q = hide(l), hide((q:gsub("{%-}", "-"))) end
    if gap and not blank and i == #rows - 1 and type(x) ~= "string" and Q.iszero(last[1]) then l = hide(l) end
    if i == #rows and gap and not blank and not result then q = hide((q:gsub("{%-}", "-"))) end
    if op and ops then
      op = op:gsub("^\\mathbin{:}", "{:}\\,"):gsub("^\\cdot ", "{\\cdot}\\,"):gsub("^\\div ", "{\\div}\\,"):gsub("^([%+%-])", "{%1}")
      op = "\\quad&&\\vert\\;" .. (blank and hide((op:gsub("^{([%+%-])}", "%1"))) or op)
    else op = "" end
    t[#t + 1] = l .. "&=" .. q .. op
  end
  if result then t[#t + 1] = "&\\phantom{=}\\llap{" .. m("\\Rightarrow\\;") .. "}" .. ((gap or blank) and hide(result) or result) end
  if K.bool(mm.solution, false) and not result then
    t[#t + 1] = "L&=" .. ((gap or blank) and hide("\\{" .. tex(x, F) .. "\\}") or "\\{" .. tex(x, F) .. "\\}")
  end
  if K.bool(mm.check, false) and not result then
    local function insert(s)                           -- Probe: x einsetzen
      local w = tex(x, F)
      local p = val(x) < 0 and "(" .. w .. ")" or w
      s = trim(s):gsub("[%s~]", ""):gsub("\\cdot%s*", "*")
      s = s:gsub("([%d%)])" .. e.var, "%1*" .. e.var):gsub("(%d)%(", "%1*("):gsub(e.var .. "%(", e.var .. "*(")
      s = original(s, F)
      -- nur die Variable ersetzen, nicht die Buchstaben von Befehlen
      return (s:gsub("(\\?%a+)", function(c) return c == e.var and p or nil end))
    end
    local v = tex(e[1] * x + e[2], F)
    local function part(s) local u = insert(s) return u == v and v or u .. "=" .. v end
    local c = de and "\\text{Probe:}\\;" or "\\text{check:}\\;"
    local l, r = part(lt), part(rt)
    return "\\ensuremath{\\begin{aligned}[t]&\\begin{aligned}[t]" .. table.concat(t, "\\\\") .. "\\end{aligned}\\\\[1ex]&"
      .. c .. (blank and hide(l) or l:gsub("^%-", "{-}")) .. ",\\quad " .. (blank and hide(r) or r) .. "\\end{aligned}}"
  end
  return "\\ensuremath{\\begin{aligned}[t]" .. table.concat(t, "\\\\") .. "\\end{aligned}}"
end

------------------------------------------------------------------------
-- Waagemodell
------------------------------------------------------------------------
local function whole(q) return not q.x and q.d == 1 and q.n >= 0 end
T.known.arithEquationScale = "states;width;weights;equation;operations;blank;gap;distance"
T.cmd.arithEquationScale = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local e = equation(a[1], "arithEquationScale", "3x+2=14")
  local L = solve(e, F)
  local function fits() for _, s in ipairs(L) do for i = 1, 4 do if not whole(s.e[i]) or i % 2 == 1 and val(s.e[i]) > 12 then return false end end end return true end
  if not fits() then
    warn("arithEquationScale: die Waage zeigt nur natuerliche Zahlen in jedem Schritt und hoechstens 12 Paeckchen")
    e = equation("3x+2=14", "", "3x+2=14") L = solve(e, F)
  end
  local show1 = {}
  if type(mm.states) == "string" and mm.states ~= "all" then
    for x in K.stripbraces(mm.states):gmatch("%d+") do
      local k = tonumber(x)
      if L[k] then show1[#show1 + 1] = k else warn("states: es gibt nur " .. #L .. " Zustaende") end
    end
  end
  if #show1 == 0 then for i = 1, #L do show1[i] = i end end
  local top = 0
  for _, s in ipairs(L) do top = max(top, val(s.e[2]), val(s.e[4])) end
  local single = mm.weights ~= "sum" and (mm.weights == "units" or top <= 20)
  if mm.weights and mm.weights ~= "sum" and mm.weights ~= "units" then warn("weights: erwartet wird units oder sum") end
  local u, g = 0.5, 0.36                               -- Paeckchen und Gewichtsstuecke
  local W = R.num(mm.width, 7)
  local pan = W * 0.4
  local per = floor((pan - 0.1) / g)
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local function load(cx, n, k, sol)                   -- n Paeckchen, darauf k Gewichte; Hoehe zurueck
    local y = 0.05
    local pack = floor((pan - 0.1) / (u + 0.05))
    local items = {}
    local i = 0
    while i < n do
      local c = min(pack, n - i)
      local rest = i + c == n and pan - 0.1 - c * (u + 0.05) or 0
      local w = c * (u + 0.05)
      local tail = 0
      if i + c == n and single then tail = min(k, floor(rest / g)) end
      if i + c == n and not single and k > 0 and rest > 0.75 then tail = -1 end
      local total = w + (tail > 0 and tail * g or tail < 0 and 0.75 or 0)
      local x = cx - total / 2
      for j = 1, c do
        o:rect("arith scale box" .. sol, x + (j - 1) * (u + 0.05), y, x + (j - 1) * (u + 0.05) + u, y + u)
        o:node("arith scale unknown", { x + (j - 1) * (u + 0.05) + u / 2, y + u / 2 }, m(e.var))
      end
      if tail > 0 then
        for j = 1, tail do items[#items + 1] = { x + w + (j - 0.5) * g, y } end
        k = k - tail
      elseif tail < 0 then items[#items + 1] = { x + w + 0.36, y, k } k = 0 end
      i = i + c
      y = y + u + 0.05
    end
    if single then
      while k > 0 do
        local c = min(per, k)
        for j = 1, c do items[#items + 1] = { cx - c * g / 2 + (j - 0.5) * g, y } end
        k, y = k - c, y + g
      end
    elseif k > 0 then items[#items + 1] = { cx, y, k } y = y + 0.6 end
    for _, p in ipairs(items) do
      if p[3] then
        o:poly("arith scale weight" .. sol, { { p[1] - 0.33, p[2] }, { p[1] + 0.33, p[2] }, { p[1] + 0.25, p[2] + 0.5 }, { p[1] - 0.25, p[2] + 0.5 } }, true)
        o:node("arith scale unknown", { p[1], p[2] + 0.24 }, m(tex(Q.new(math.tointeger(p[3])), F)))
      else
        o:emit(("\\path[arith scale weight%s] %s circle[radius=%s];"):format(sol, pt(p[1], p[2] + g / 2 - 0.01), fmt(g / 2 - 0.02)))
        o:node("arith scale one", { p[1], p[2] + g / 2 - 0.01 }, "$1$")
      end
    end
    return y
  end
  local y0 = 0
  for pos, k in ipairs(show1) do
    local s = L[k].e
    o:stage(pos)
    -- zuerst die Hoehe schaetzen, damit nichts uebereinander liegt
    local function height(n, c)
      local pack = floor((pan - 0.1) / (u + 0.05))
      return math.ceil(n / pack) * (u + 0.05) + (single and math.ceil(c / per) * g or c > 0 and 0.6 or 0)
    end
    local H = max(height(val(s[1]), val(s[2])), height(val(s[3]), val(s[4])), 0.5)
    local y = y0 - H - (pos > 1 and 0.2 or 0)
    o:emit(("\\begin{scope}[shift={%s}]"):format(pt(0, y)))
    local bb = { table.unpack(o.bb) }
    local hide = blank and k > 1
    local sol = hide and ", arith scale solution" or ""
    if not hide or C.sol then
      load(W * 0.22, floor(val(s[1])), floor(val(s[2])), sol)
      load(W * 0.78, floor(val(s[3])), floor(val(s[4])), sol)
    end
    for _, x in ipairs { 0.22, 0.78 } do
      o:poly("arith scale pan", { { W * x - pan / 2, 0.05 }, { W * x - pan / 2 + 0.12, -0.1 }, { W * x + pan / 2 - 0.12, -0.1 }, { W * x + pan / 2, 0.05 } }, true)
      o:line("arith scale beam", { W * x, -0.1 }, { W * x, -0.3 })
    end
    o:line("arith scale beam", { W * 0.22, -0.3 }, { W * 0.78, -0.3 })
    o:poly("arith scale stand", { { W / 2, -0.3 }, { W / 2 - 0.3, -0.85 }, { W / 2 + 0.3, -0.85 } }, true)
    local l, r = show(s, F)
    local low = -0.85
    if K.bool(mm.equation, true) then
      o:node("arith scale text", { W / 2, -1.12 }, box(l .. "=" .. r, hide or gap))
      low = -1.4
    end
    o:emit("\\end{scope}")
    o.bb = bb                                          -- Kasten in verschobenen Koordinaten selbst fuehren
    o:track(-0.05, y + H + 0.1) o:track(W + 0.05, y + low)
    if K.bool(mm.operations, true) and show1[pos + 1] == k + 1 then
      o:stage(pos + 1)
      local op = L[k].op:gsub("^\\mathbin{:}", "{:}\\,"):gsub("^\\cdot ", "{\\cdot}\\,"):gsub("^\\div ", "{\\div}\\,"):gsub("^([%+%-])", "{%1}")
      for _, x in ipairs { 0.02, 0.98 } do
        o:emit(("\\draw[arith scale step] %s -- %s;"):format(pt(W * x, y + low + 0.35), pt(W * x, y + low - 0.45)))
        o:node("arith scale label, anchor=" .. (x < 0.5 and "west" or "east"), { W * x + (x < 0.5 and 0.1 or -0.1), y + low - 0.05 }, box(op, blank))
      end
    end
    y0 = y + low - R.num(mm.distance, 0.25)
  end
end

------------------------------------------------------------------------
-- Streifenbild
------------------------------------------------------------------------
T.known.arithEquationBar = "width;height;blank;gap;solution;equation"
T.cmd.arithEquationBar = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local s = a[1] or ""
  local term = not s:find("=")
  local e
  if term then
    local p, v = side(clean(s))
    if not p then warn("arithEquationBar: Term '" .. s .. "' nicht lesbar") p, v, s = side("2x+3"), "x", "2x+3" end
    e = { p[1], p[2], zero, zero, var = v or "x", text = s }
  else e = equation(s, "arithEquationBar", "2x+3=11") end
  local _, x
  if not term then _, x = solve(e, F) end
  if type(x) == "string" then warn("arithEquationBar: die Gleichung hat keine eindeutige Loesung") e = equation("2x+3=11", "", "2x+3=11") _, x = solve(e, F) end
  -- was fehlt, kommt auf die andere Seite: 2x-3=11 wird 2x = 11+3
  local top, low = { e[1], e[2], {} }, { e[3], e[4], {} }  -- drittes Feld: heruebergeholte Zahl als eigenes Stueck
  for i = 1, 2 do
    if val(top[i]) < 0 then
      if i == 2 then low[3][1] = -top[2] else low[1] = low[1] - top[1] end
      top[i] = zero
    end
    if val(low[i]) < 0 then
      if i == 2 then top[3][1] = -low[2] else top[1] = top[1] - low[1] end
      low[i] = zero
    end
  end
  if term and (val(e[1]) < 0 or val(e[2]) < 0) then warn("arithEquationBar: ein Term ohne Gleichung braucht positive Zahlen") return end
  if x and val(x) <= 0 then warn("arithEquationBar: das Streifenbild braucht eine positive Loesung") return end
  if not whole(top[1]) or not whole(low[1]) or val(top[1]) > 20 or val(low[1]) > 20 then
    warn("arithEquationBar: vor der Unbekannten stehen hier natuerliche Zahlen bis 20") return
  end
  local W, h = R.num(mm.width, 8), R.num(mm.height, 0.7)
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local xv = x and val(x) or max(1, val(top[2]) * 0.6)
  local total = val(top[1]) * xv + val(top[2]) + (top[3][1] and val(top[3][1]) or 0)
  if total <= 0 then warn("arithEquationBar: hier gibt es nichts zu zeichnen") return end
  local function bar(P, y)
    local at = 0
    local function piece(st, w, t, sol)
      o:rect(st, at, y, at + w, y + h)
      if t and w > 0.2 then
        local tight = T.width(t) + 0.1 > w
        o:node("arith bar label" .. (tight and ", scale=0.7" or ""), { at + w / 2, y + h / 2 }, m(t))
      end
      at = at + w
    end
    for _ = 1, floor(val(P[1])) do piece("arith bar unknown", xv / total * W, e.var) end
    if val(P[2]) > 0 then piece("arith bar known", val(P[2]) / total * W, tex(P[2], F)) end
    if P[3][1] then piece("arith bar known", val(P[3][1]) / total * W, tex(P[3][1], F)) end
  end
  o:stage(1)
  bar(top, 0)
  if not term then bar(low, -h) end
  local y = term and 0 or -h
  if K.bool(mm.equation, false) then
    local l, r = original(e.text:match("^[^=]*"), F), not term and original(e.text:match("=(.*)$"), F)
    o:node("arith scale text, anchor=south", { W / 2, h + 0.1 }, m(l .. (r and "=" .. r or "")))
    o:track(W / 2, h + 0.6)
  end
  if x and K.bool(mm.solution, gap or blank) then
    o:stage(2)
    o:node("arith scale text, anchor=north", { W / 2, y - 0.12 }, m(e.var .. "={}") .. box(tex(x, F), gap or blank))
    o:track(W / 2, y - 0.65)
  end
end

------------------------------------------------------------------------
-- Operatorkette und Umkehraufgabe
------------------------------------------------------------------------
T.known.arithOperatorChain = "back;distance;blank;gap"
T.cmd.arithOperatorChain = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local function read(s)
    local P = {}
    for p in (s .. ";"):gmatch("([^;]*);") do P[#P + 1] = trim(p) end
    while #P > 0 and P[#P] == "" do P[#P] = nil end
    local ops, start, stop = {}, P[1], nil
    for i = 2, #P do
      local c, z = clean(P[i]):match("^([%+%-%*:])(.+)$")
      z = N.parse(z or "", true)
      if c and z and not (Q.iszero(z.q) and (c == ":" or c == "*")) then ops[#ops + 1] = { c, z.q }
      elseif i == #P and N.parse(P[i], true) then stop = N.parse(P[i], true).q
      else return nil end
    end
    if not start or #ops == 0 then return nil end
    local first = N.parse(start, true)
    if not first and not stop then return nil end
    return ops, first and first.q, stop, start
  end
  local ops, first, stop, name = read(a[1] or "")
  if not ops then
    warn("arithOperatorChain: '" .. tostring(a[1]) .. "' nicht lesbar, erwartet wird 5;*3;+4 oder x;*3;+4;19")
    ops, first, stop, name = read("x;*3;+4;19")
  end
  local turn = { ["+"] = "-", ["-"] = "+", ["*"] = ":", [":"] = "*" }
  local function apply(q, c, z) if c == "+" then return q + z elseif c == "-" then return q - z elseif c == "*" then return q * z end return q / z end
  local n = #ops
  local V = {}
  if first then
    V[1] = first
    for i, p in ipairs(ops) do V[i + 1] = apply(V[i], p[1], p[2]) end
    if stop and not same(stop, V[n + 1]) then warn("arithOperatorChain: am Ende steht " .. N.raw(N.fromq(V[n + 1])) .. ", nicht die angegebene Zahl") end
  else
    V[n + 1] = stop
    for i = n, 1, -1 do V[i] = apply(V[i + 1], turn[ops[i][1]], ops[i][2]) end
  end
  local back = K.bool(mm.back, not first)
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local dist = R.num(mm.distance, 1.7)
  local function sign(c, z) return (c == "*" and "\\cdot " or c == ":" and (F.lang == "de" and "{:}\\," or "\\div ") or c):gsub("^\\cdot ", "{\\cdot}\\,"):gsub("^\\div ", "{\\div}\\,") .. (val(z) < 0 and "(" .. tex(z, F) .. ")" or tex(z, F)) end
  local x, X = 0, {}
  for i, q in ipairs(V) do
    local w = max(0.85, T.width(tex(q, F)) + 0.35)
    X[i] = { x, x + w }
    x = x + w + dist
  end
  for i, q in ipairs(V) do
    o:stage(first and i or n + 2 - i)
    local given = first and i == 1 or not first and i == n + 1
    local result = first and i == n + 1 or not first and i == 1
    local hide = not given and (blank or gap and result)
    o:rect(given and "arith chain given" or "arith chain box", X[i][1], -0.3, X[i][2], 0.3)
    if not hide or C.sol then o:node("arith digit" .. (hide and ", arith solution" or ""), { (X[i][1] + X[i][2]) / 2, 0 }, m(tex(q, F))) end
    if not first and i == 1 and name:match("^%a$") then
      o:node("arith chain label, anchor=east", { X[1][1] - 0.08, 0 }, m(name .. "={}"))
      o:track(X[1][1] - 0.75, 0)
    end
  end
  for i, p in ipairs(ops) do
    local u, v = X[i][2], X[i + 1][1]
    o:stage(first and i + 1 or 1)
    o:emit(("\\draw[arith chain arrow] %s to[bend left=30] %s;"):format(pt(u + 0.05, 0.15), pt(v - 0.05, 0.15)))
    o:node("arith chain label, anchor=south", { (u + v) / 2, 0.42 }, m(sign(p[1], p[2])))
    o:track(u, 0.95)
    if back then
      o:stage(first and 2 * n + 2 - i or n + 2 - i)
      o:emit(("\\draw[arith chain back] %s to[bend left=30] %s;"):format(pt(v - 0.05, -0.15), pt(u + 0.05, -0.15)))
      o:node("arith chain label, arith chain inverse, anchor=north", { (u + v) / 2, -0.42 }, box(sign(turn[p[1]], p[2]), blank))
      o:track(u, -0.95)
    end
  end
end
end
