-- hhgym-algebra-polynomials.lua -- Bibliothek polynomials: Polynomdivision, Nullstellen, binomischer Lehrsatz
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   D = T.divide(p, d, x)      schriftliche Division: D.A (Koeffizienten ab 0), D.quotient, D.rest (Terme),
--                              D.steps = { { k = Hochzahl, c = Koeffizient, product = {..}, rest = {..} }, .. }
--   T.divisiontex(C, D, o)     Schema
return function(T)
  local E, W, St, K = T.E, T.W, T.St, T.K
  local function lazy(n) return function() return require("hhgym-cas-" .. n) end end
  local S, U = lazy("equation"), lazy("inequality")
  local abs, max = math.abs, math.max
  local zero, one = E.new(0), E.new(1)

  local function coefficients(t, x)
    local P, d = E.poly(t, x)
    if not P then return nil end
    local A = {}
    for i = 0, d do A[i] = E.new(P[i] or 0) end
    return A, d
  end
  function T.divide(p, d, x)
    local A, n = coefficients(p, x)
    local B, k = coefficients(d, x)
    if not A or not B then return nil, "erwartet werden zwei Polynome in " .. x end
    if d:iszero() then return nil, "durch 0 lässt sich nicht teilen" end
    local D = { A = A, B = B, n = n, k = k, x = x, d = d, steps = {}, quotient = zero }
    local R = {}
    for i = 0, n do R[i] = A[i] end
    local top = n
    while top >= k do
      if top > 0 and R[top]:iszero() then top = top - 1
      else
        if R[top]:iszero() then break end
        local c = R[top] / B[k]
        local s = { k = top - k, c = c, top = top, product = {}, rest = {} }
        for i = 0, k do
          s.product[i + top - k] = B[i] * c
          R[i + top - k] = R[i + top - k] - B[i] * c
        end
        D.quotient = D.quotient + c * E.var(x) ^ (top - k)
        for i = 0, top - 1 do s.rest[i] = R[i] end
        D.steps[#D.steps + 1] = s
        if top == 0 then break end
        top = top - 1
      end
    end
    D.rest = zero
    for i = 0, k - 1 do if R[i] then D.rest = D.rest + R[i] * E.var(x) ^ i end end
    return D
  end
  function T.divisiontex(C, D, o)
    o = setmetatable({ main = D.x }, { __index = o })
    local X = E.var(D.x)
    local function term(c, i, first, full)
      if c:iszero() and not (full and i == 0) then return "" end
      local s
      if #c.num:terms() > 1 then s = "+\\left(" .. E.tex(c, o) .. "\\right)" .. (i > 0 and E.tex(X ^ i, o) or "")
      else s = E.tex(c * X ^ i, o) end
      if first then return (s:gsub("^%+", "")) end
      return "{}" .. (s:sub(1, 1) == "-" and s or s:sub(1, 1) == "+" and s or "+" .. s)
    end
    local n, total = D.n, 1 + 2 * #D.steps
    local function shown(k) return not C.step or C.step >= k end
    local b = C.blanks
    local function cell(s, k, gapped)
      if s == "" then return "" end
      if gapped then s = T.gapmath(s) end
      s = T.color(C, s, k)
      return shown(k) and s or "\\phantom{" .. s .. "}"
    end
    local rows = {}
    local function emit(M, from, to, k, open, close, gapped)
      local c, first = {}, true
      for i = n, 0, -1 do
        local s = ""
        if i <= from and i >= to and M[i] then
          s = term(M[i], i, first)
          if s ~= "" then
            s = cell(s, k, gapped)
            if first and open then s = (shown(k) and open or "\\phantom{" .. open .. "}") .. "\\mathopen{}" .. s end
            first = false
          end
        end
        if i == to and close then s = s .. "\\rlap{" .. (shown(k) and close or "") .. "}" end
        c[#c + 1] = s
      end
      return table.concat(c, "&")
    end
    -- Ergebnis, Glied fuer Glied
    local res, left = {}, false
    for j, s in ipairs(D.steps) do
      local w = term(s.c, s.k, j == 1)
      res[j] = cell(w, 2 * j, false)
    end
    local qt = table.concat(res)
    if #D.steps == 0 then qt = "0" end
    if not D.rest:iszero() then
      local r = E.tex(D.rest, o)
      local q = "+\\frac{" .. r .. "}{" .. E.tex(D.d, o) .. "}"
      qt = qt .. (shown(total) and q or "\\phantom{" .. q .. "}")
    end
    if b.all or b.last then qt = T.gapmath(qt) end
    rows[1] = emit(D.A, n, 0, 1, "\\llap{(}", ")") .. "&\\;\\;:(" .. E.tex(D.d, o) .. ")=" .. qt .. "\\\\"
    for j, s in ipairs(D.steps) do
      local low = s.k
      rows[#rows + 1] = emit(s.product, s.top, low, 2 * j, "\\llap{$-($}", ")", b.all or b.steps) .. "&\\\\"
      -- Strich unter den betroffenen Spalten
      if shown(2 * j) then rows[#rows] = rows[#rows] .. "\\cline{" .. n - s.top + 1 .. "-" .. n - low + 1 .. "}" end
      -- Rest mit dem naechsten Glied
      local nexts = D.steps[j + 1]
      local downto = nexts and nexts.k or 0
      local M, any = {}, false
      for i = s.top - 1, downto, -1 do M[i] = s.rest[i] if M[i] and not M[i]:iszero() then any = true end end
      if any then rows[#rows + 1] = emit(M, s.top - 1, downto, 2 * j + 1, nil, nil, b.all or b.steps) .. "&\\\\"
      else
        local c = {}
        for i = n, 0, -1 do c[#c + 1] = i == (nexts and nexts.k or low) and cell("0", 2 * j + 1, b.all or b.steps) or "" end
        rows[#rows + 1] = table.concat(c, "&") .. "&\\\\"
      end
    end
    local body = "{\\renewcommand\\arraystretch{1.25}\\setlength\\arraycolsep{1.5pt}\\begin{array}{" .. ("r"):rep(n + 1) .. "l}" .. table.concat(rows) .. "\\end{array}}"
    return body, total
  end
  local function block(n, body) return "\\algStepCount{" .. n .. "}\\algdisplay{\\[" .. body .. "\\]}{" .. body .. "}" end
  T.steptext("algDivision", "x", function(m, C, args)
    local o = T.options(C)
    local p, err = E.parse(args[1], o)
    if not p then return nil, err end
    local d, e2 = E.parse(args[2], o)
    if not d then return nil, e2 end
    local x = m.x or T.variable(args[2])
    local D
    D, err = T.divide(p, d, x)
    if not D then return nil, err end
    local body, n = T.divisiontex(C, D, o)
    return block(n, body)
  end)

  ------------------------------------------------------------------------
  -- Kandidaten fuer Nullstellen
  ------------------------------------------------------------------------
  local function gcd(a, b) while b ~= 0 do a, b = b, a % b end return a end
  local function whole(A, n)                                  -- ganzzahlige Koeffizienten, ggT 1
    local l = 1
    local r = {}
    for i = 0, n do
      local q = A[i]:rational()
      if not q then return nil end
      r[i] = { tonumber(tostring(q.n)), tonumber(tostring(q.d)) }
      if not r[i][1] or not r[i][2] then return nil end
      l = l // gcd(l, r[i][2]) * r[i][2]
    end
    local g, I = 0, {}
    for i = 0, n do I[i] = math.tointeger(r[i][1] * (l // r[i][2])) g = gcd(g, abs(I[i])) end
    for i = 0, n do I[i] = I[i] // max(g, 1) end
    return I
  end
  function T.candidates(t, x)
    local A, n = coefficients(t, x)
    local I = A and whole(A, n)
    if not I then return nil, "für die Kandidaten müssen die Koeffizienten Brüche sein" end
    if I[0] == 0 then return nil, "das Absolutglied ist 0, " .. x .. " lässt sich ausklammern" end
    local function divisors(k) k = abs(k) local L = {} for i = 1, k do if k % i == 0 then L[#L + 1] = i end if i > 20000 then break end end return L end
    local L, seen = {}, {}
    for _, q in ipairs(divisors(I[n])) do for _, p in ipairs(divisors(I[0])) do
      if gcd(p, q) == 1 then for _, s in ipairs { 1, -1 } do L[#L + 1] = E.new(s * p) / E.new(q) end end
    end end
    table.sort(L, function(a, b) local u, v = E.value(a), E.value(b) if abs(u) ~= abs(v) then return abs(u) < abs(v) end return u > v end)
    return L, I, n
  end
  local function polynomial(src, x, o)
    local s = U().relations(src)
    local t, err = E.parse(s[1], o)
    if not t then return nil, err end
    if s[2] then local r r, err = E.parse(s[2], o) if not r then return nil, err end t = t - r end
    x = T.variable(src, x)
    if not E.poly(t, x) or #E.symbols(t) ~= 1 then return nil, "'" .. src .. "' ist kein Polynom in einer Variablen ohne Parameter" end
    return t, x
  end
  T.steptext("algRootCandidates", "x;name;columns", function(m, C, args)
    local o = T.options(C)
    local t, x = polynomial(args[1], m.x, o)
    if not t then return nil, x end
    o.main = x
    local L, I, n = T.candidates(t, x)
    if not L then return nil, I end
    local name, X = m.name or "p", E.tex(E.var(x), o)
    local head, low = { "$" .. X .. "$" }, { "$" .. name .. "(" .. X .. ")$" }
    local hits = {}
    for i, c in ipairs(L) do
      if i > 24 then break end
      local y = E.subst(t, { [x] = c })
      local hit = y:iszero()
      if hit then hits[#hits + 1] = X .. "=" .. E.tex(c, o) end
      local v = E.tex(y, o)
      if C.blanks.all or C.blanks[i] then v = T.gapmath(v) end
      head[#head + 1] = "$" .. E.tex(c, o) .. "$"
      low[#low + 1] = hit and "\\textbf{\\boldmath $" .. v .. "$}" or "$" .. v .. "$"
    end
    local per = T.int(m.columns, 12, 1, 24)
    local out = {}
    for from = 2, #head, per do
      local a, b = { head[1] }, { low[1] }
      for i = from, math.min(#head, from + per - 1) do a[#a + 1] = head[i] b[#b + 1] = low[i] end
      out[#out + 1] = "{\\renewcommand\\arraystretch{1.4}\\begin{tabular}{r|" .. ("c"):rep(#a - 1) .. "}" .. table.concat(a, "&") .. "\\\\\\hline " .. table.concat(b, "&") .. "\\end{tabular}}"
    end
    local rule = I[n] == 1 or I[n] == -1
    local why = rule and T.say(C, "Ganzzahlige Nullstellen teilen das Absolutglied ", "Integer zeros divide the constant term ") .. "$" .. I[0] .. "$."
      or T.say(C, "Rationale Nullstellen sind Brüche $\\frac pq$, wobei $p$ das Absolutglied ", "Rational zeros are fractions $\\frac pq$, where $p$ divides the constant term ") .. "$" .. I[0] .. "$" .. T.say(C, " und $q$ den Leitkoeffizienten ", " and $q$ the leading coefficient ") .. "$" .. I[n] .. "$" .. T.say(C, " teilt.", ".")
    local result = #hits == 0 and T.say(C, "Keine davon ist eine Nullstelle.", "None of them is a zero.") or T.say(C, "Nullstellen: ", "Zeros: ") .. "$" .. table.concat(hits, ",\\;") .. "$"
    return T.line(why) .. "\\par\\smallskip\\noindent " .. table.concat(out, "\\par\\smallskip\\noindent ") .. "\\par\\smallskip" .. T.line(T.gapif(C, result))
  end)

  ------------------------------------------------------------------------
  -- Nullstellen hoeheren Grades
  ------------------------------------------------------------------------
  T.steptext("algRootsSteps", "x;name", function(m, C, args)
    local o = T.options(C)
    local t, x = polynomial(args[1], m.x, o)
    if not t then return nil, x end
    o.main = x
    local name, X = m.name or "p", E.tex(E.var(x), o)
    local B, zeros = {}, {}
    local function put(f) B[#B + 1] = f end
    local function tell(s) put(function() return T.line(s) end) end
    local function note(z, k) zeros[#zeros + 1] = { t = z.t, x = z.x or E.value(z.t), m = k or 1 } end
    local quiet = setmetatable({ step = false, blanks = C.blanks }, { __index = C })
    quiet.step = nil
    tell("$" .. name .. "(" .. X .. ")=" .. E.tex(t, o) .. "$")
    local rest, count, guard = t, 0, 0
    while true do
      guard = guard + 1
      local A, n = coefficients(rest, x)
      if n <= 2 or guard > 20 then break end
      if A[0]:iszero() then
        local k = 0
        while A[k]:iszero() do k = k + 1 end
        rest = rest / E.var(x) ^ k
        note({ t = zero }, k)
        tell("$" .. X .. (k > 1 and "^{" .. k .. "}" or "") .. "$ " .. T.say(C, "ausklammern: ", "taken out: ") .. "$" .. X .. (k > 1 and "^{" .. k .. "}" or "") .. "\\cdot\\left(" .. E.tex(rest, o) .. "\\right)$, " .. T.say(C, "also ", "so ") .. "$" .. X .. "=0$" .. (k > 1 and " (" .. k .. T.say(C, "-fach", "-fold") .. ")" or "") .. ".")
      else
        -- nur gerade Hochzahlen: Substitution
        local even = true
        for i = 1, n, 2 do if not A[i]:iszero() then even = false end end
        if even and n == 4 then break end
        local L = T.candidates(rest, x)
        local hit
        for _, c in ipairs(L or {}) do if E.subst(rest, { [x] = c }):iszero() then hit = c break end end
        if not hit then break end
        count = count + 1
        local D = T.divide(rest, E.var(x) - hit, x)
        tell(T.say(C, "Probieren mit den Teilern des Absolutglieds: ", "Trying the divisors of the constant term: ") .. "$" .. X .. "=" .. E.tex(hit, o) .. "$ " .. T.say(C, "ist eine Nullstelle. Division durch ", "is a zero. Division by ") .. "$" .. E.tex(E.var(x) - hit, o) .. "$:")
        put(function() local body = T.divisiontex(quiet, D, o) return block(1, body) end)
        note({ t = hit })
        rest = D.quotient
      end
    end
    local A, n = coefficients(rest, x)
    if n >= 1 then
      local R_, err = T.solved(quiet, E.text(rest) .. "=0", x)
      if not R_ then return nil, err end
      if n > 1 then tell(T.say(C, "Übrig bleibt:", "What remains:")) end
      put(function() return T.rows(quiet, R_.rows) end)
      for _, z in ipairs(R_.list or {}) do if not z.integer then note(z, z.m or 1) end end
    end
    -- gleiche Nullstellen zusammenfassen
    table.sort(zeros, function(a, b) return a.x < b.x end)
    local Z = {}
    for _, z in ipairs(zeros) do if #Z > 0 and abs(Z[#Z].x - z.x) < 1e-9 then Z[#Z].m = Z[#Z].m + z.m else Z[#Z + 1] = { t = z.t, x = z.x, m = z.m } end end
    local s = {}
    for i, z in ipairs(Z) do
      s[i] = X .. "_{" .. i .. "}" .. (z.t and "=" or "\\approx ") .. (T.pointtex(C, z)) .. (z.m > 1 and "\\;(" .. T.say(C, "\\text{" .. z.m .. "-fach}", "\\text{multiplicity " .. z.m .. "}") .. ")" or "")
    end
    local sum = #Z == 0 and T.say(C, "Es gibt keine reelle Nullstelle.", "There is no real zero.") or T.say(C, "Nullstellen: ", "Zeros: ") .. "$" .. table.concat(s, ",\\;") .. "$"
    local f = E.factortex(t, o)
    tell(T.gapif(C, sum))
    if f ~= E.tex(t, o) then tell(T.gapif(C, "$" .. name .. "(" .. X .. ")=" .. f .. "$")) end
    local out = {}
    for i, b in ipairs(B) do if not C.step or i <= C.step then out[i] = b() end end
    return table.concat(out) .. "\\algStepCount{" .. #B .. "}"
  end)

  ------------------------------------------------------------------------
  -- binomischer Lehrsatz
  ------------------------------------------------------------------------
  T.steptext("algBinomialSteps", "", function(m, C, args)
    local o = T.options(C)
    return W.protect(function()
      local n = W.read(args[1], "plain", o)
      local e = n.k == "pow" and W.value(n.e):rational()
      local base = n.a
      if not e or e.d ~= 1 or not base or base.k ~= "sum" or #base ~= 2 then error({ "erwartet wird eine Potenz wie (a+2b)^4" }, 0) end
      e = tonumber(tostring(e.n))
      if e < 2 or e > 12 then error({ "die Hochzahl muss zwischen 2 und 12 liegen" }, 0) end
      local u, v, sign = base[1], base[2].n, base[2].s
      local function p(k, i, one_)
        if i == 0 and one_ then return "" end
        local s, r = W.tex(k, o)
        if r < 3.5 or #s > 1 and i ~= 1 or s:find("frac") then s = "\\left(" .. s .. "\\right)" end
        return s .. (i == 1 and one_ and "" or "^{" .. i .. "}")
      end
      if u.s < 0 then u = { k = "sum", u } else u = u.n end
      local binom = require("hhgym-cas-combinatorics").binomial
      local A, B = {}, {}
      for k = 0, e do
        local s = k == 0 and "" or sign < 0 and k % 2 == 1 and "-" or "+"
        local c = tostring(binom(e, k))
        A[#A + 1] = s .. "\\tbinom{" .. e .. "}{" .. k .. "}" .. p(u, e - k) .. p(v, k)
        local a, b = p(u, e - k, true), p(v, k, true)
        B[#B + 1] = s .. (c == "1" and "" or c .. "\\cdot ") .. a .. (a ~= "" and b ~= "" and "\\cdot " or "") .. b
      end
      local L = { { s = (W.tex(n, o)) }, { s = table.concat(A), law = "binomial" }, { s = table.concat(B), law = "coefficients" }, { s = (E.tex(W.value(n), o)), law = "compute" } }
      if L[3].s == L[4].s then L[4] = nil end
      return T.chain(C, L)
    end)
  end)
  W.laws.coefficients = W.laws.coefficients or { "Binomialkoeffizienten", "binomial coefficients" }
end
