-- hhgym-algebra-words.lua -- Bibliothek words: Terme in Worten, Worte als Term, Textaufgaben ansetzen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   s = T.words("3(x+2)", lang)        "das Dreifache der Summe aus x und 2" (Formeln in $..$)
--   s = T.fromwords(text)              Term als Text, "3*(x+2)";  nil, Fehlertext
return function(T)
  local E, W, K = T.E, T.W, T.K

  ------------------------------------------------------------------------
  -- Term -> Worte
  ------------------------------------------------------------------------
  local times = { [2] = "Doppelte", [3] = "Dreifache", [4] = "Vierfache", [5] = "Fünffache", [6] = "Sechsfache", [7] = "Siebenfache", [8] = "Achtfache", [9] = "Neunfache", [10] = "Zehnfache" }
  local entimes = { [2] = "twice", [3] = "three times", [4] = "four times", [5] = "five times", [6] = "six times", [7] = "seven times", [8] = "eight times", [9] = "nine times", [10] = "ten times" }
  -- Artikel: n(ominativ), g(enitiv), d(ativ); Endungen der Hauptwoerter
  local article = { f = { n = "die", g = "der", d = "der" }, m = { n = "der", g = "des", d = "dem" }, t = { n = "das", g = "des", d = "dem" } }
  local function noun(case, gender, n, g, d) return article[gender][case] .. " " .. (case == "g" and g or case == "d" and d or n) end
  local function whole(n) local r = n.k == "leaf" and n.t:rational() return r and r.d == 1 and tonumber(tostring(r.n)) or nil end
  local function flat(n)                                     -- Summe als (erster Teil, Zeichen, letzter Teil)
    local L = {}
    for i, x in ipairs(n) do L[i] = x end
    return L
  end
  local function leafword(n, o) return "$" .. W.tex(n, o) .. "$" end
  local function strip(n)                                    -- Summe mit einem positiven Glied ist das Glied
    while n.k == "sum" and #n == 1 and n[1].s > 0 do n = n[1].n end
    if n.k == "leaf" and not n.t:rational() and n.t.den:const() and #n.t.num:terms() == 1 then      -- 3x ist ein Blatt
      local v = E.symbols(n.t)
      if #v == 1 then
        local c = (n.t / E.var(v[1])):rational()
        if c and c.d == 1 and (tonumber(tostring(c.n)) or 0) >= 2 then return { k = "prod", W.leaf(E.new(c)), W.leaf(E.var(v[1])) } end
      end
    end
    return n
  end
  local powers = { [4] = "vierte", [5] = "fünfte", [6] = "sechste" }
  local function german(n, case, o)
    n = strip(n)
    local function dat(x) return german(x, "d", o) end
    local function gen(x)                                    -- "von x" oder Genitiv
      x = strip(x)
      if x.k == "leaf" and not (x.t:rational() and false) then return "von " .. leafword(x, o) end
      return german(x, "g", o)
    end
    if n.k == "sum" then
      if #n == 1 then return noun(case, "f", "Gegenzahl", "Gegenzahl", "Gegenzahl") .. " " .. gen(n[1].n) end
      local all = true
      for _, x in ipairs(n) do all = all and x.s > 0 end
      if all then
        local L = {}
        for i, x in ipairs(n) do L[i] = dat(x.n) end
        return noun(case, "f", "Summe", "Summe", "Summe") .. " aus " .. table.concat(L, ", ", 1, #L - 1) .. " und " .. L[#L]
      end
      local head = { k = "sum" }
      for i = 1, #n - 1 do head[i] = n[i] end
      local last = n[#n]
      if last.s > 0 then return noun(case, "f", "Summe", "Summe", "Summe") .. " aus " .. dat(head) .. " und " .. dat(last.n) end
      return noun(case, "f", "Differenz", "Differenz", "Differenz") .. " aus " .. dat(head) .. " und " .. dat(last.n)
    elseif n.k == "prod" then
      local c = whole(n[1])
      if c and c >= 2 and #n == 2 then
        local w = times[c] or c .. "-Fache"
        return noun(case, "t", w, w .. "n", w .. "n") .. " " .. gen(n[2])
      end
      local L = {}
      for i, x in ipairs(n) do L[i] = dat(x) end
      return noun(case, "t", "Produkt", "Produkts", "Produkt") .. " aus " .. table.concat(L, ", ", 1, #L - 1) .. " und " .. L[#L]
    elseif n.k == "quot" then
      local a, b = whole(n.a), whole(n.b)
      if a == 1 then return noun(case, "m", "Kehrwert", "Kehrwerts", "Kehrwert") .. " " .. gen(n.b) end
      if b == 2 then return noun(case, "f", "Hälfte", "Hälfte", "Hälfte") .. " " .. gen(n.a) end
      if b == 3 or b == 4 then local w = b == 3 and "Drittel" or "Viertel" return ({ n = "ein ", g = "eines ", d = "einem " })[case] .. w .. (case == "g" and "s" or "") .. " " .. gen(n.a) end
      return noun(case, "m", "Quotient", "Quotienten", "Quotienten") .. " aus " .. dat(n.a) .. " und " .. dat(n.b)
    elseif n.k == "pow" then
      local e = whole(n.e)
      if e == 2 then return noun(case, "t", "Quadrat", "Quadrats", "Quadrat") .. " " .. gen(n.a) end
      if e == 3 then return noun(case, "f", "dritte Potenz", "dritten Potenz", "dritten Potenz") .. " " .. gen(n.a) end
      if e and powers[e] then return noun(case, "f", powers[e] .. " Potenz", powers[e] .. "n Potenz", powers[e] .. "n Potenz") .. " " .. gen(n.a) end
      return noun(case, "f", "Potenz", "Potenz", "Potenz") .. " mit der Basis " .. leafword(n.a, o) .. " und dem Exponenten " .. leafword(n.e, o)
    elseif n.k == "call" then
      if n.name == "sqrt" then return noun(case, "f", "Wurzel", "Wurzel", "Wurzel") .. " aus " .. dat(n[1]) end
      if n.name == "abs" then return noun(case, "m", "Betrag", "Betrags", "Betrag") .. " " .. gen(n[1]) end
      return leafword(n, o)
    end
    return leafword(n, o)
  end
  local enpowers = { [3] = "the cube of", [4] = "the fourth power of", [5] = "the fifth power of", [6] = "the sixth power of" }
  local function english(n, o)
    n = strip(n)
    local function e(x) return english(x, o) end
    local function joined(name, L) return "the " .. name .. " of " .. table.concat(L, ", ", 1, #L - 1) .. " and " .. L[#L] end
    if n.k == "sum" then
      if #n == 1 then return "the opposite of " .. e(n[1].n) end
      local L, all = {}, true
      for i, x in ipairs(n) do all = all and x.s > 0 L[i] = e(x.n) end
      if all then return joined("sum", L) end
      local head = { k = "sum" }
      for i = 1, #n - 1 do head[i] = n[i] end
      return joined(n[#n].s > 0 and "sum" or "difference", { e(head), e(n[#n].n) })
    elseif n.k == "prod" then
      local c = whole(n[1])
      if c and c >= 2 and #n == 2 then return (entimes[c] or c .. " times") .. " " .. e(n[2]) end
      local L = {}
      for i, x in ipairs(n) do L[i] = e(x) end
      return joined("product", L)
    elseif n.k == "quot" then
      local a, b = whole(n.a), whole(n.b)
      if a == 1 then return "the reciprocal of " .. e(n.b) end
      if b == 2 then return "half of " .. e(n.a) end
      if b == 3 then return "a third of " .. e(n.a) end
      if b == 4 then return "a quarter of " .. e(n.a) end
      return joined("quotient", { e(n.a), e(n.b) })
    elseif n.k == "pow" then
      local k = whole(n.e)
      if k == 2 then return "the square of " .. e(n.a) end
      if k and enpowers[k] then return enpowers[k] .. " " .. e(n.a) end
      return "the power with base " .. leafword(n.a, o) .. " and exponent " .. leafword(n.e, o)
    elseif n.k == "call" then
      if n.name == "sqrt" then return "the square root of " .. e(n[1]) end
      if n.name == "abs" then return "the absolute value of " .. e(n[1]) end
    end
    return leafword(n, o)
  end
  function T.words(s, lang)
    local o = { lang = lang }
    return W.protect(function()
      local n = W.read(s, "numeric", o)
      if lang == "en" then return english(n, o) end
      return german(n, "n", o)
    end)
  end
  T.textknown.algWords = "blank;term;capital"
  function T.texts.algWords(m, C, args)
    local w, err = T.words(args[1], C.lang)
    if not w then return T.failure("algWords", err) end
    if T.flag(m.capital) then w = w:gsub("^%l", string.upper) end
    if T.flag(m.blank) then w = "\\algGap{" .. w .. "}" end
    if T.flag(m.term) then w = "$" .. W.tex(W.read(args[1], "plain", { lang = C.lang }), { lang = C.lang }) .. "$: " .. w end
    return w
  end

  ------------------------------------------------------------------------
  -- Worte -> Term
  ------------------------------------------------------------------------
  local numbers = { null = 0, eins = 1, zwei = 2, drei = 3, vier = 4, ["fünf"] = 5, sechs = 6, sieben = 7, acht = 8, neun = 9, zehn = 10, elf = 11, ["zwölf"] = 12,
    zero = 0, one = 1, two = 2, three = 3, four = 4, five = 5, six = 6, seven = 7, eight = 8, nine = 9, ten = 10, eleven = 11, twelve = 12 }
  local multiple = { doppelte = 2, dreifache = 3, vierfache = 4, ["fünffache"] = 5, sechsfache = 6, siebenfache = 7, achtfache = 8, neunfache = 9, zehnfache = 10, twice = 2, double = 2, triple = 3 }
  local part = { ["hälfte"] = 2, drittel = 3, viertel = 4, ["fünftel"] = 5, sechstel = 6, achtel = 8, zehntel = 10, half = 2, third = 3, quarter = 4 }
  local ordinal = { zweite = 2, dritte = 3, vierte = 4, ["fünfte"] = 5, sechste = 6, second = 2, third = 3, fourth = 4, fifth = 5, sixth = 6 }
  local skip = { die = 1, der = 1, das = 1, dem = 1, den = 1, des = 1, the = 1, ein = 1, eine = 1, einer = 1, einem = 1, eines = 1, einen = 1, a = false, an = 1, von = 1, of = 1, aus = 1, from = 1, zwischen = 1, between = 1 }
  local function singular(w, t)                              -- ohne Endungen des Genitivs und Dativs
    for _, e in ipairs { "", "n", "en", "s", "es" } do
      if e == "" then if t[w] then return t[w] end
      elseif w:sub(-#e) == e and t[w:sub(1, -#e - 1)] then return t[w:sub(1, -#e - 1)] end
    end
  end
  local ops = { summe = "+", sum = "+", differenz = "-", difference = "-", produkt = "*", product = "*", quotient = "/" }
  local unary = { quadrat = "sq", square = "sq", kehrwert = "inv", reciprocal = "inv", gegenzahl = "neg", opposite = "neg", wurzel = "sqrt", quadratwurzel = "sqrt", root = "sqrt", betrag = "abs", cube = "cube" }
  function T.fromwords(text)
    local toks = {}
    -- Formeln in $..$ aus lauter Buchstaben sind Produkte
    text = text:gsub("%$([%d%a]+)%$", function(f) return " " .. f:gsub("(%a)(%a)", "%1*%2"):gsub("(%a)(%a)", "%1*%2") .. " " end)
    text = " " .. text:gsub("%$", " "):gsub("Ä", "ä"):gsub("Ö", "ö"):gsub("Ü", "ü"):lower() .. " "
    text = text:gsub("[%.!%?:]%s", " "):gsub(",%s", " , ")
    for w in text:gmatch("%S+") do toks[#toks + 1] = w end
    local i = 1
    local function fail(s) error({ s }, 0) end
    local function peek(k) return toks[i + (k or 0)] end
    local function article()                                  -- "a" vor einem Hauptwort ist der Artikel, sonst die Variable a
      local w = peek(1)
      return peek() == "a" and w and (w == "number" or ops[w] or unary[w] or part[w] or ordinal[w])
    end
    local function skipping() while peek() and (skip[peek()] or article()) do i = i + 1 end end
    local function accept(...) for _, w in ipairs { ... } do if peek() == w then i = i + 1 return true end end return false end
    local expr, primary
    local function par(s) return s:find("^[%w%.]+$") and s or "(" .. s .. ")" end
    function primary()
      skipping()
      local w = peek()
      if not w then fail("der Text endet zu früh") end
      if w == "absolute" and peek(1) == "value" then i = i + 2 return "abs(" .. primary() .. ")" end
      if w == "square" and peek(1) == "root" then i = i + 2 return "sqrt(" .. primary() .. ")" end
      local k = singular(w, multiple)
      if k then i = i + 1 return k .. "*" .. par(primary()) end
      local fold = w:match("^(%d+)%-?fache[n]?$")
      if fold then i = i + 1 return fold .. "*" .. par(primary()) end
      if peek(1) == "times" and (numbers[w] or tonumber(w)) then i = i + 2 return (numbers[w] or w) .. "*" .. par(primary()) end
      local ord = singular(w, ordinal)
      if ord and (peek(1) == "potenz" or peek(1) == "power" or peek(1) == "teil") then
        local p = peek(1) ~= "teil"
        i = i + 2
        return p and par(primary()) .. "^" .. ord or par(primary()) .. "/" .. ord
      end
      k = singular(w, part)
      if k then i = i + 1 return par(primary()) .. "/" .. k end
      local op = singular(w, ops)
      if op then
        i = i + 1
        local L = { primary() }
        while accept(",") do L[#L + 1] = primary() end
        if not accept("und", "and", "mit", "with") then fail("nach '" .. w .. " aus " .. L[1] .. "' fehlt 'und'") end
        L[#L + 1] = primary()
        for j, s in ipairs(L) do
          if op == "+" and j > 1 and s:find("^%-") or op == "-" and j > 1 and s:find("[%+%-]") or op == "*" and s:find("[%+%-/]") or op == "/" and s:find("[%+%-%*/]") then L[j] = par(s) end
        end
        return table.concat(L, op)
      end
      local u = singular(w, unary)
      if u then
        i = i + 1
        local a = primary()
        if u == "sq" then return par(a) .. "^2" elseif u == "cube" then return par(a) .. "^3" elseif u == "inv" then return "1/" .. par(a) elseif u == "neg" then return "-" .. par(a) end
        return u .. "(" .. a .. ")"
      end
      i = i + 1
      if w == "zahl" or w == "number" then
        if peek() and peek():match("^%a$") then i = i + 1 return toks[i - 1] end
        return "x"
      end
      if numbers[w] then return tostring(numbers[w]) end
      if w:match("^%-?%d+[%.,]?%d*$") then return (w:gsub(",", ".")) end
      if w:match("^%d*%a$") or w:match("^[%d%a%+%-%*/%^%(%)]+$") and (#w < 3 or w:find("[%d%+%*/%^]")) then return w end
      fail("das Wort '" .. w .. "' ist nicht bekannt")
    end
    function expr()
      local a = primary()
      while true do
        if accept("plus") then a = a .. "+" .. primary()
        elseif accept("minus") then a = a .. "-" .. par(primary())
        elseif accept("mal") or accept("times") then a = par(a) .. "*" .. par(primary())
        elseif accept("vermehrt", "erhöht", "increased") then if not accept("um", "by") then fail("'um' fehlt") end a = a .. "+" .. primary()
        elseif accept("vermindert", "verringert", "decreased", "reduced") then if not accept("um", "by") then fail("'um' fehlt") end a = a .. "-" .. par(primary())
        elseif accept("multipliziert", "multiplied") then if not accept("mit", "by") then fail("'mit' fehlt") end a = par(a) .. "*" .. par(primary())
        elseif accept("dividiert", "geteilt", "divided") then if not accept("durch", "by") then fail("'durch' fehlt") end a = par(a) .. "/" .. par(primary())
        elseif accept("quadriert", "squared") then a = par(a) .. "^2"
        elseif accept("ist", "ergibt", "is", "equals") then accept("gleich", "equal") accept("to") a = a .. "=" .. primary()
        else return a end
      end
    end
    local ok, r = pcall(expr)
    if not ok then if type(r) == "table" then return nil, r[1] end error(r, 0) end
    if peek() then return nil, "nach '" .. r .. "' ist '" .. peek() .. "' nicht verständlich" end
    return r
  end
  T.textknown.algFromWords = "blank;text"
  function T.texts.algFromWords(m, C, args)
    local r, err = T.fromwords(args[1])
    if not r then return T.failure("algFromWords", err) end
    local o, L = { lang = C.lang }, {}
    for i, s in ipairs((require("hhgym-cas-inequality").relations(r))) do L[i] = W.tex(W.read(s, "plain", o), o) end
    local s = table.concat(L, "=")
    s = T.flag(m.blank) and T.gapmath(s) or s
    return (T.flag(m.text) and args[1] .. ": " or "") .. "$" .. s .. "$"
  end

  ------------------------------------------------------------------------
  -- Textaufgabe ansetzen
  ------------------------------------------------------------------------
  T.steptext("algSetup", "x;values;solve;answer;unit;heads;method", function(m, C, args)
    local o = T.options(C)
    local L = {}
    for _, e in ipairs(K.splittop(K.stripbraces(args[1]), ";")) do
      if K.trim(e) ~= "" then
        local name, term = e:match("^%s*(.-)%s*:%s*(.-)%s*$")
        if not name then return nil, "Eintrag '" .. e .. "': erwartet wird Größe: Term" end
        local t, err = E.parse(term, o)
        if not t then return nil, err end
        L[#L + 1] = { name = name, t = t, tex = W.tex(W.read(term, "plain", o), o) }
      end
    end
    local eq = K.stripbraces(args[2])
    local x = T.variable(eq, m.x)
    local R_, err = T.solved(C, eq, x, m.method)
    if not R_ then return nil, err end
    local sol = R_.list and R_.list[1]
    -- bei mehreren Loesungen zaehlt fuer die Werte die erste, mit der alle Groessen nicht negativ sind
    for _, z in ipairs(R_.list or {}) do
      local fine = z.t ~= nil
      for _, e in ipairs(L) do if fine and E.value(E.subst(e.t, { [x] = z.t })) < 0 then fine = false end end
      if fine then sol = z break end
    end
    local unit = m.unit and "\\," .. (m.unit:find("[%$\\]") and m.unit or "\\text{" .. K.stripbraces(m.unit) .. "}") or ""
    local values = T.flag(m.values) and sol and sol.t
    local solve = T.flag(m.solve, true)
    local n = #R_.rows
    local later = setmetatable({ step = C.step and math.max(0, C.step - 2) or nil }, { __index = C })
    local rows = {}
    for i, e in ipairs(L) do
      local s = (C.blanks.all or C.blanks[i]) and T.gapmath(e.tex) or e.tex
      rows[i] = e.name .. "&$" .. s .. "$"
      if values then
        local v = E.tex(E.subst(e.t, { [x] = sol.t }), o) .. unit
        if C.blanks.all or C.blanks.last then v = T.gapmath(v) end
        rows[i] = rows[i] .. "&" .. ((not C.step or C.step >= n + 2) and "$" .. v .. "$" or "\\phantom{$" .. v .. "$}")
      end
    end
    local heads = m.heads and T.list(m.heads) or { T.say(C, "Größe", "quantity"), T.say(C, "Term", "term"), T.say(C, "Wert", "value") }
    local out = { "\\par\\noindent{\\renewcommand\\arraystretch{1.35}\\begin{tabular}{l|l" .. (values and "|l" or "") .. "}" .. heads[1] .. "&" .. heads[2] .. (values and "&" .. (heads[3] or "") or "") .. "\\\\\\hline " .. table.concat(rows, "\\\\") .. "\\end{tabular}}\\par " }
    if not C.step or C.step >= 2 then
      if solve then
        out[2] = T.line(T.say(C, "Ansatz:", "Equation:"))
        out[3] = T.rows(C.step and later or C, R_.rows)
      else
        local w = R_.rows[1].s
        out[2] = T.line(T.say(C, "Ansatz: ", "Equation: ") .. "$" .. ((C.blanks.all or C.blanks.last) and T.gapmath(w) or w) .. "$")
      end
    end
    if m.answer and sol and sol.t and (not C.step or C.step >= n + 2) then
      local a = K.stripbraces(m.answer)
      -- #(Term) und # durch Werte ersetzen; \# oder * fuer den Wert der Unbekannten
      a = a:gsub("%*(%b())", function(t) local u = E.parse(t, o) return u and "$" .. E.tex(E.subst(u, { [x] = sol.t }), o) .. unit .. "$" or t end)
      a = a:gsub("%*", function() return "$" .. E.tex(sol.t, o) .. unit .. "$" end)
      out[#out + 1] = T.line(T.gapif(C, a))
    end
    return table.concat(out) .. "\\algStepCount{" .. (solve and n + 2 or 2) .. "}"
  end)
end
