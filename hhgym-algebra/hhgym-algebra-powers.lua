-- hhgym-algebra-powers.lua -- Bibliothek powers: Potenzen, Wurzeln, Logarithmen, Zehnerpotenzen, Gesetze, Permanenzreihe
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local E, W, K = T.E, T.W, T.K
  local P = require("hhgym-cas-powers")
  local function steps(cmd, f)
    T.steptext(cmd, "condition;exponents;collect", function(m, C, args)
      local o = T.options(C)
      o.exponents = m.exponents
      o.collect = T.flag(m.collect)
      local L, err = f(args[1], o)
      if not L then return nil, err end
      return T.chain(C, L) .. T.conditions(C, L.conditions) .. T.positive(C, L.positive)
    end)
  end
  -- "Alle Variablen sind positiv": nur auf Wunsch
  function T.positive(C, V)
    if not V or #V == 0 or not T.flag(C.m.condition) then return "" end
    local s = {}
    for i, v in ipairs(V) do s[i] = E.tex(E.var(v), { lang = C.lang }) end
    return T.line("(" .. T.say(C, "für ", "for ") .. "$" .. table.concat(s, ",") .. ">0$)")
  end
  steps("algPowerSteps", P.powers)
  steps("algRootSteps", P.roots)
  steps("algLogSteps", P.logarithms)
  T.steptext("algScientificSteps", "", function(m, C, args)
    local L, err = P.scientific(args[1], T.options(C))
    if not L then return nil, err end
    return T.chain(C, L)
  end)

  ------------------------------------------------------------------------
  -- Gesetze
  ------------------------------------------------------------------------
  local laws = {
    basic = {
      { "Kommutativgesetz", "commutative law", "a+b=b+a,\\quad a\\cdot b=b\\cdot a" },
      { "Assoziativgesetz", "associative law", "(a+b)+c=a+(b+c),\\quad (a\\cdot b)\\cdot c=a\\cdot (b\\cdot c)" },
      { "Distributivgesetz", "distributive law", "a\\cdot (b+c)=a\\cdot b+a\\cdot c" },
      { "Minusklammer", "brackets after minus", "a-(b+c)=a-b-c,\\quad a-(b-c)=a-b+c" },
      { "jeden mit jedem", "each by each", "(a+b)\\cdot (c+d)=ac+ad+bc+bd" },
    },
    binomial = {
      { "1. binomische Formel", "square of a sum", "(a+b)^2=a^2+2ab+b^2" },
      { "2. binomische Formel", "square of a difference", "(a-b)^2=a^2-2ab+b^2" },
      { "3. binomische Formel", "difference of squares", "(a+b)(a-b)=a^2-b^2" },
    },
    fractions = {
      { "erweitern, kürzen", "expand, cancel", "\\dfrac{a}{b}=\\dfrac{a\\cdot c}{b\\cdot c}", "b,c\\neq 0" },
      { "addieren", "add", "\\dfrac ab+\\dfrac cd=\\dfrac{ad+bc}{bd}", "b,d\\neq 0" },
      { "multiplizieren", "multiply", "\\dfrac ab\\cdot \\dfrac cd=\\dfrac{ac}{bd}", "b,d\\neq 0" },
      { "dividieren", "divide", "\\dfrac ab:\\dfrac cd=\\dfrac ab\\cdot \\dfrac dc", "b,c,d\\neq 0" },
    },
    powers = {
      { "gleiche Basis", "same base", "a^m\\cdot a^n=a^{m+n},\\quad \\dfrac{a^m}{a^n}=a^{m-n}", "a\\neq 0" },
      { "gleicher Exponent", "same exponent", "a^n\\cdot b^n=(ab)^n,\\quad \\dfrac{a^n}{b^n}=\\left(\\dfrac ab\\right)^n", "b\\neq 0" },
      { "Potenz einer Potenz", "power of a power", "\\left(a^m\\right)^n=a^{m\\cdot n}" },
      { "Exponent null", "zero exponent", "a^0=1", "a\\neq 0" },
      { "negativer Exponent", "negative exponent", "a^{-n}=\\dfrac{1}{a^n}", "a\\neq 0" },
      { "rationaler Exponent", "rational exponent", "a^{\\frac mn}=\\sqrt[n]{a^m}", "a>0" },
    },
    roots = {
      { "Produkt", "product", "\\sqrt{a}\\cdot\\sqrt{b}=\\sqrt{a\\cdot b}", "a,b\\geq 0" },
      { "Quotient", "quotient", "\\dfrac{\\sqrt a}{\\sqrt b}=\\sqrt{\\dfrac ab}", "a\\geq 0,\\;b>0" },
      { "teilweise ziehen", "partial root", "\\sqrt{a^2\\cdot b}=|a|\\cdot\\sqrt b", "b\\geq 0" },
      { "Quadrat", "square", "\\sqrt{a^2}=|a|,\\quad \\left(\\sqrt a\\right)^2=a", "\\text{%s }a\\geq 0" },
      { "Wurzel aus einer Wurzel", "root of a root", "\\sqrt[m]{\\sqrt[n]{a}}=\\sqrt[m\\cdot n]{a}", "a\\geq 0" },
    },
    logarithms = {
      { "Bedeutung", "meaning", "\\log_b a=x\\iff b^x=a", "a,b>0,\\;b\\neq 1" },
      { "Produkt", "product", "\\log_b(u\\cdot v)=\\log_b u+\\log_b v", "u,v>0" },
      { "Quotient", "quotient", "\\log_b\\dfrac uv=\\log_b u-\\log_b v", "u,v>0" },
      { "Potenz", "power", "\\log_b u^r=r\\cdot\\log_b u", "u>0" },
      { "Basiswechsel", "change of base", "\\log_b a=\\dfrac{\\log_c a}{\\log_c b}", "a>0" },
    },
  }
  T.textknown.algLawTable = "blank;names;conditions;rows"
  function T.texts.algLawTable(m, C, args)
    local L = {}
    for _, g in ipairs(T.list(args[1])) do
      if not laws[g] then return T.failure("algLawTable", "Gruppe '" .. g .. "' unbekannt (basic, binomial, fractions, powers, roots, logarithms)") end
      for _, r in ipairs(laws[g]) do L[#L + 1] = r end
      L[#L].last = nil
    end
    local b = m.blank
    local what = T.blanks(b)
    local names = b and tostring(b):find("names")
    local rows, n = {}, 0
    local only = m.rows and T.numbers(m.rows)
    local pick = {}
    for _, i in ipairs(only or {}) do pick[i] = true end
    for i, r in ipairs(L) do if not only or pick[i] then
      n = n + 1
      local name = C.lang == "en" and r[2] or r[1]
      local l, q = T.St.split(r[3])
      local f = r[3]
      if what.all or what[n] or what.last and i == #L then
        -- je Gleichung die rechte Seite als Luecke
        local parts = {}
        for s in (f .. ",\\quad "):gmatch("(.-),\\quad ") do
          local u, v = T.St.split(s)
          local sign = v and (v:match("^\\iff") or v:sub(1, 1))
          parts[#parts + 1] = v and u .. sign .. T.gapmath(v:sub(#sign + 1)) or s
        end
        f = table.concat(parts, ",\\quad ")
      end
      if what.laws then name = "\\algGap{" .. name .. "}" end
      local row = {}
      if T.flag(m.names, true) then row[1] = name end
      row[#row + 1] = "$\\displaystyle " .. f .. "$"
      if T.flag(m.conditions, true) then row[#row + 1] = r[4] and "$" .. r[4]:gsub("%%s", T.say(C, "zweites: ", "second: ")) .. "$" or "" end
      rows[#rows + 1] = table.concat(row, "&")
    end end
    local cols = (T.flag(m.names, true) and "l|" or "") .. "l" .. (T.flag(m.conditions, true) and "|l" or "")
    return "{\\renewcommand\\arraystretch{1.9}\\begin{tabular}{" .. cols .. "}" .. table.concat(rows, "\\\\\\hline ") .. "\\end{tabular}}"
  end

  ------------------------------------------------------------------------
  -- Permanenzreihe
  ------------------------------------------------------------------------
  T.known.algPermanence = { "width;height;blank;arrows;values" }
  function T.cmd.algPermanence(q, m, C, args)
    local O, o = C.o, { lang = C.lang }
    local a, err = E.parse(args[1], o)
    if not a then T.warn("\\algPermanence: " .. tostring(err)) return end
    local from, to = args[2]:match("^%s*(-?%d+)%s*:%s*(-?%d+)%s*$")
    if not from then T.warn("\\algPermanence: Hochzahlen als 3:-3 angeben") return end
    from, to = tonumber(from), tonumber(to)
    local d = to >= from and 1 or -1
    local n = math.abs(to - from) + 1
    local w, h = T.num(m.width, 1.5), T.num(m.height, 0.95)
    local at = E.tex(a, o)
    local base = (#at > 1 and not at:match("^%d+$")) and "\\left(" .. at .. "\\right)" or at
    local function arrow(x1, x2, y, up, s, st)
      local P = {}
      for i = 0, 12 do local t = i / 12 P[i + 1] = { x1 + (x2 - x1) * t, y + up * 0.34 * 4 * t * (1 - t) } end
      O:poly("alg guide, solid, -{Stealth[length=4pt]}" .. st, P)
      O:node("alg label, anchor=" .. (up > 0 and "south" or "north") .. st, { (x1 + x2) / 2, y + up * 0.36 }, T.hidden(C, "$" .. s .. "$"))
    end
    for i = 1, n do
      local k = from + d * (i - 1)
      local x = (i - 1) * w
      local st = T.stage(C, i)
      local v = a ^ k
      local s = E.tex(v, o)
      O:node("alg node, minimum width=" .. ("%.2f"):format(w * 0.72) .. "cm" .. st, { x, 0 }, "$" .. base .. "^{" .. k .. "}$")
      local hide = T.flag(m.blank) and k <= 0
      O:node("alg leaf, minimum width=" .. ("%.2f"):format(w * 0.72) .. "cm" .. st, { x, -h }, hide and T.gapmath(s) and "\\algGap{$" .. s .. "$}" or "$" .. s .. "$")
      if i > 1 and T.flag(m.arrows, true) then
        arrow(x - w * 0.9, x - w * 0.1, 0.3, 1, d > 0 and "+1" or "-1", st)
        arrow(x - w * 0.9, x - w * 0.1, -h - 0.32, -1, d > 0 and "\\cdot " .. base or "{:}\\," .. base, st)
      end
    end
  end
end
