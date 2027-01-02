-- hhgym-cas-equation.lua -- Gleichungen loesen und Gleichungssysteme mit Parametern
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local S = require('hhgym-cas-equation')
--   L = S.solve("a x^2 - 4 = 0", "x", o)    Liste von Faellen; o wie bei E.parse (complex, positive, names); nil, Fehlertext
--     Fall: { conditions = {..}             Bedingungen an die Parameter ({} ohne Parameter), fuer E.conditiontex
--             kind = "finite" | "all" | "none" | "open"     open: nicht (vollstaendig) geloest
--             solutions = { { t = Term, m = Vielfachheit, conditions = {..}, integer = "k" }, .. },
--             except = { Term, .. } }       bei "all": ausgenommene Werte
--     Ohne genaue Loesung steht in x eine gerundete Lua-Zahl statt t. integer: der Buchstabe steht fuer jede ganze Zahl.
--   L, names = S.system({ "x+k y=1", "k x+y=1" }, { "x", "y" }, o)     lineares System; Faelle mit
--             kind = "unique" | "infinite" | "none" | "open", x = { Term, .. }, basis = { Vektoren }, free = { Spalten }
--   S.cases(A, k)                           dasselbe fuer die erweiterte Matrix A mit k Unbekannten
--   S.steps(s, "x", o)                      Rechenweg als Formeln: Gleichung, = 0, faktorisiert
--     o.logic: Loesungen durch das logische Oder verbunden, ohne Nummern; bei Systemen x = 1 und y = 2 durch das Und
--   S.solutiontex(L, "x", o), S.systemtex(L, names, o)            Loesungen als Formel, Faelle in cases
-- Geloest werden Polynomgleichungen (mit Parametern bis zum Grad 2 je Faktor), Bruchgleichungen sowie Gleichungen mit
-- Wurzeln, Betraegen, e^x, a^x, Logarithmen und Winkelfunktionen, die sich auf solche zurueckfuehren lassen. Kandidaten
-- aus nicht aequivalenten Schritten werden in die Ausgangsgleichung eingesetzt.
local S = {}
local E = require("hhgym-cas-expression")
local M = require("hhgym-cas-multipoly")
local F = require("hhgym-cas-factor")
local P = require("hhgym-cas-polynomial")
local Q = require("hhgym-cas-rational")
local G = require("hhgym-cas-gaussian")
local kernel = E.kernel
local function fail(s) error({ s }, 0) end
local function term(p) return E.new(p) end

------------------------------------------------------------------------
-- Fallunterscheidung: ctx.ne = Polynome, die nicht 0 sind; ctx.eq = { { v, Term }, .. } eingesetzte Parameter
------------------------------------------------------------------------
local function lift(c)                     -- Zahl aus hhgym-cas-polynomial als Term, nil, wenn gerundet
  local ok, t = pcall(E.new, c)
  return ok and G.precise(c) and t or nil
end
-- Koeffizienten als genaue komplexe Zahlen; nil bei anderen Bausteinen als Quadratwurzeln
local function numbers(C, n)
  local A = {}
  for k = 0, n do
    if not C[k].den:const() then return nil end
    local z = G.new(0)
    for _, s in ipairs(C[k].num:terms()) do
      local w = G.lift(s.c)
      for v, e in pairs(s.e) do
        if v == "i" and e == 1 then w = w * G.new(0, 1)
        elseif kernel[v] and kernel[v].fn == "sqrt" and kernel[v].a:rational() and e == 1 then w = w * G.new(G.rsqrt(G.real(kernel[v].a:rational())))
        else return nil end
      end
      z = z + w
    end
    A[k + 1] = z
  end
  return A
end
local function realroots(p, v)             -- reelle Nullstellen von p in v als Terme; zweites Ergebnis false, wenn gerundet
  local C, n = E.poly(term(p), v)
  local A = C and numbers(C, n)
  if not A then return {}, false end
  local L, ok = {}, true
  for _, q in ipairs(P.solve(P.clean(A), {})) do
    local x, y = G.xy(q.z)
    if math.abs(y) <= 1e-9 * math.max(1, math.abs(x)) then local t = lift(q.z) if t then L[#L + 1] = t else ok = false end end
  end
  return L, ok
end
-- Faktoren von t, die 0 sein koennten; leer: t ist nicht 0
local function doubtful(t, ctx)
  local L = {}
  for _, f in ipairs((select(2, F.factor(t.num)))) do
    local sure = E.nonnegative(f.p) == 1 or #E.symbols(term(f.p)) == 0
    for _, q in ipairs(ctx.ne) do sure = sure or q == f.p end
    local V = f.p:vars()
    if not sure and #V == 1 and not kernel[V[1]] then
      local roots, ok = realroots(f.p, V[1])
      sure = ok and #roots == 0
    end
    if not sure then L[#L + 1] = f.p end
  end
  return L
end
local function assume(ctx, L) local n = { table.unpack(ctx.ne) } for _, p in ipairs(L) do n[#n + 1] = p end return { ne = n, eq = ctx.eq, open = ctx.open } end
local function substituted(ctx, v, t)
  local env, ne, eq = { [v] = t }, {}, {}
  for _, p in ipairs(ctx.ne) do
    for _, f in ipairs((select(2, F.factor(E.subst(term(p), env).num)))) do if not f.p:const() then ne[#ne + 1] = f.p end end
  end
  for i, e in ipairs(ctx.eq) do eq[i] = { e[1], E.subst(e[2], env) } end
  eq[#eq + 1] = { v, t }
  return { ne = ne, eq = eq, open = ctx.open }
end
-- alle Moeglichkeiten fuer p = 0: Liste von ctx, v, Term
local function vanishing(p, ctx)
  local out = {}
  local V = p:vars()
  for _, v in ipairs(V) do
    if not kernel[v] then
      local C, n = p:coeffs(v)
      if n == 1 and C[1]:const() then return { { v, -term(C[0]) / C[1]:const() } } end
    end
  end
  if #E.symbols(term(p)) == 1 and not kernel[V[1]] then
    local roots, ok = realroots(p, V[1])
    for _, t in ipairs(roots) do out[#out + 1] = { V[1], t } end
    return out, not ok
  end
  for _, v in ipairs(V) do
    if not kernel[v] and E.poly(term(p), v) then
      local C, n = p:coeffs(v)
      if n == 1 then
        out[1] = { v, -term(C[0]) / term(C[1]), ne = C[1] }
        -- Koeffizient auch 0: dann muss der Rest ebenfalls 0 sein
        return out, #doubtful(term(C[1]), ctx) > 0
      end
    end
  end
  return out, true
end
-- f(ctx, eingesetzt) fuer den allgemeinen Fall t ~= 0 und fuer jeden Sonderfall
local function split(t, ctx, yes, no)
  local L = doubtful(t, ctx)
  yes(assume(ctx, L))
  for i, p in ipairs(L) do
    local before = {}
    for j = 1, i - 1 do before[j] = L[j] end
    local c = assume(ctx, before)
    local W, open = vanishing(p, c)
    for _, w in ipairs(W) do
      local d = c
      if w.ne then local X = {} for _, f in ipairs((select(2, F.factor(w.ne)))) do X[#X + 1] = f.p end d = assume(c, X) end
      no(substituted(d, w[1], w[2]), { [w[1]] = w[2] })
    end
    if open then no(nil, p) end
  end
end
local function conditions(ctx)
  local C, seen = {}, {}
  for _, e in ipairs(ctx.eq) do C[#C + 1] = { left = E.var(e[1]), right = e[2], rel = "==" } end
  for _, p in ipairs(ctx.ne) do
    local s = E.text(term(p))
    if not seen[s] and E.nonnegative(p) ~= 1 and #E.symbols(term(p)) > 0 then seen[s] = true C[#C + 1] = { t = term(p), rel = "~=" } end
  end
  return C
end

------------------------------------------------------------------------
-- Lineare Gleichungssysteme
------------------------------------------------------------------------
function S.cases(A, k)
  k = k or #A[1] - 1
  local out, count = {}, 0
  local function apply(A, env) local B = {} for i, r in ipairs(A) do B[i] = {} for j, v in ipairs(r) do B[i][j] = E.subst(v, env) end end return B end
  local function run(A, ctx)
    count = count + 1
    if count > 200 then fail("zu viele Faelle") end
    local M_, m, n = {}, #A, #A[1]
    for i, r in ipairs(A) do M_[i] = { table.unpack(r) } end
    local function special(ctx, w)
      if ctx then run(apply(A, w), ctx) else out[#out + 1] = { conditions = { { left = term(w), right = E.new(0), rel = "==" } }, kind = "open" } end
    end
    local function eliminate(M_, r, c, pivots, ctx)
      if r > m or c > k then               -- uebrige Zeilen: 0 = Wert
        for i = r, m do
          local v = M_[i][k + 1]
          if not v:iszero() then
            if #doubtful(v, ctx) == 0 then out[#out + 1] = { conditions = conditions(ctx), kind = "none" } return end
            split(v, ctx, function(d) out[#out + 1] = { conditions = conditions(d), kind = "none" } end, special)
            return
          end
        end
        local R = { conditions = conditions(ctx), pivots = pivots, free = {}, x = {}, basis = {} }
        local row = {}
        for i, p in ipairs(pivots) do row[p] = i end
        for j = 1, k do
          if not row[j] then R.free[#R.free + 1] = j end
          R.x[j] = row[j] and M_[row[j]][k + 1] or E.new(0)
        end
        for b, f in ipairs(R.free) do
          R.basis[b] = {}
          for j = 1, k do R.basis[b][j] = row[j] and -M_[row[j]][f] or E.new(j == f and 1 or 0) end
        end
        R.kind = #R.free > 0 and "infinite" or "unique"
        out[#out + 1] = R
        return
      end
      -- Pivot: am liebsten eine Zahl, dann ein sicher von 0 verschiedener Term, sonst der einfachste
      local best, rank
      for i = r, m do
        local v = M_[i][c]
        if not v:iszero() then
          local x = v:rational() and 0 or (#doubtful(v, ctx) == 0 and 1 or 10 + v.num:total() * 10 + #v.num:terms())
          if not rank or x < rank then best, rank = i, x end
        end
      end
      if not best then return eliminate(M_, r, c + 1, pivots, ctx) end
      local function go(ctx)
        local N = {}
        for i = 1, m do N[i] = { table.unpack(M_[i]) } end
        N[r], N[best] = N[best], N[r]
        local f = N[r][c]
        for j = 1, n do N[r][j] = N[r][j] / f end
        for i = 1, m do
          if i ~= r and not N[i][c]:iszero() then
            local g = N[i][c]
            for j = 1, n do N[i][j] = N[i][j] - g * N[r][j] end
          end
        end
        eliminate(N, r + 1, c + 1, pivots, ctx)
      end
      local P_ = pivots
      pivots = { table.unpack(P_) }
      pivots[#pivots + 1] = c
      if rank <= 1 then go(ctx) else split(M_[best][c], ctx, go, special) end
    end
    eliminate(M_, 1, 1, {}, ctx)
  end
  local B = {}
  for i, r in ipairs(A) do B[i] = {} for j, v in ipairs(r) do B[i][j] = E.new(v) end end
  run(B, { ne = {}, eq = {} })
  return out
end

------------------------------------------------------------------------
-- Eine Gleichung
------------------------------------------------------------------------
local function contains(v, x) return v == x or kernel[v] ~= nil and (function() for _, w in ipairs(E.symbols(E.var(v))) do if w == x then return true end end return false end)() end
local has = E.has
local solveterm
-- Loesungen von t = 0 fuer einen in x unzerlegbaren Faktor; add(Loesung), open()
local function inverse(k, y, x, depth, add, open)          -- Baustein k = y
  local a = k.a
  local function on(z, integer)
    if not z then return end
    solveterm(a - z, x, depth + 1, function(s) s.integer = s.integer or integer add(s) end, open)
  end
  local real = #E.symbols(y) == 0
  local value = real and E.value(y)
  local function letter() local n = "k" while n == x or has(y, n) or has(a, n) do n = n == "k" and "n" or n == "n" and "m" or n .. "_1" end return n end
  local fn = k.fn
  if fn == "exp" then if not real or value > 0 then on(E.apply("ln", y)) end
  elseif fn == "pow" then
    if has(k.a, x) then return open() end
    a = k.b
    if not real or value > 0 then on(E.apply("log", k.a, y)) end
  elseif fn == "ln" then on(E.apply("exp", y)) elseif fn == "lg" then on(E.new(10) ^ y) elseif fn == "lb" then on(E.new(2) ^ y)
  elseif fn == "log" then
    if has(k.a, x) then return open() end
    a = k.b on(k.a ^ y)
  elseif fn == "sqrt" then if not real or value >= -1e-12 then on(y * y) end
  elseif fn == "root" then if k.n % 2 == 1 or not real or value >= -1e-12 then on(y ^ k.n) end
  elseif fn == "abs" then if not real or value >= -1e-12 then on(y) if not y:iszero() then on(-y) end end
  elseif fn == "sin" or fn == "cos" then
    if real and math.abs(value) > 1 + 1e-12 then return end
    local n = letter()
    local turn, half = E.var(n) * E.var("pi") * 2, E.var("pi")
    local w = E.apply(fn == "sin" and "asin" or "acos", y)
    if y:iszero() then on((fn == "sin" and w or half / 2) + E.var(n) * half, n)
    elseif y == E.new(1) or y == E.new(-1) then on(w + turn, n)
    else on(w + turn, n) on((fn == "sin" and half - w or -w) + turn, n) end
  elseif fn == "asin" or fn == "acos" or fn == "atan" then on(E.apply(fn:sub(2), y))
  else open() end
end
local islog = { ln = true, lg = true, lb = true, log = true }
local function sameline(b, v) local k = kernel[v] return k.fn == b.fn and (b.fn ~= "log" or k.a == b.a and not E.has(b.a, "x")) end
-- p = 0 mit sin u und cos u: cos^2 u = 1 - sin^2 u (oder umgekehrt), a sin u + b cos u + c = 0, sin 2x = 2 sin x cos x
local function trigonometric(p, K, plainx, x, depth, add, open)
  if plainx or #K < 2 then return false end
  local same = true
  for _, v in ipairs(K) do
    local k = kernel[v]
    if k.fn ~= "sin" and k.fn ~= "cos" then return false end
    same = same and k.a == kernel[K[1]].a
  end
  if not same then                         -- verschiedene Winkel: Additionssaetze
    local t = E.spread(term(p))
    if E.text(t) == E.text(term(p)) then return false end
    for _, v in ipairs(t.num:vars()) do if kernel[v] and has(E.var(v), x) and kernel[v].fn ~= "sin" and kernel[v].fn ~= "cos" then return false end end
    solveterm(t, x, depth + 1, add, open)
    return true
  end
  if #K ~= 2 then return false end
  local c, s = K[1], K[2]
  if kernel[c].fn ~= "cos" then c, s = s, c end
  if kernel[c].fn ~= "cos" or kernel[s].fn ~= "sin" then return false end
  for _, pair in ipairs { { c, s }, { s, c } } do
    local B, n = p:coeffs(pair[1])
    local even = n > 0
    for k = 1, n, 2 do even = even and (not B[k] or B[k]:iszero()) end
    if even then
      local y, q = M.var("?y"), M.new(0)
      for k = 0, n, 2 do if B[k] then q = q + B[k]:subst(pair[2], y) * (1 - y * y) ^ (k // 2) end end
      local bad, ys = false, {}
      solveterm(term(q), "?y", depth + 1, function(z) ys[#ys + 1] = z end, function() bad = true end)
      if bad then open() end
      for _, z in ipairs(ys) do
        if z.complex then elseif z.t then inverse(kernel[pair[2]], z.t, x, depth, function(w) w.m = (w.m or 1) * z.m add(w) end, open) else open() end
      end
      return true
    end
  end
  local B, n = p:coeffs(c)
  if n ~= 1 or p:degree(s) ~= 1 then return false end
  local b, A, m = term(B[1]), B[0]:coeffs(s)
  if m ~= 1 or has(b, x) or E.has(b, x) then return false end
  for _, v in ipairs(B[1]:vars()) do if v == s then return false end end
  local a, d = term(A[1]), term(A[0] or M.new(0))
  if d:iszero() or #E.symbols(a) + #E.symbols(b) + #E.symbols(d) > 0 then return false end
  -- a sin u + b cos u = R sin(u + w)
  local R_ = E.apply("sqrt", a * a + b * b)
  local w = E.apply("atan", b / a)
  if E.value(a) < 0 then R_ = -R_ end
  inverse({ fn = "sin", a = kernel[s].a + w }, -d / R_, x, depth, add, open)
  return true
end
function solveterm(t, x, depth, add, open)
  if depth > 6 then return open() end
  if t:iszero() then return end
  for _, f in ipairs((select(2, F.factor(t.num)))) do
    local p = term(f.p)
    if has(p, x) then
      local C, n = E.poly(p, x)
      local function found(s) s.m = (s.m or 1) * f.m add(s) end
      if C and n == 1 then found { t = -C[0] / C[1] }
      elseif C then
        local plain = true
        for k = 0, n do plain = plain and #E.symbols(C[k]) == 0 end
        local A = plain and numbers(C, n)
        -- a x^n + c = 0: die n-te Wurzel genau
        local root
        if plain and n >= 3 then
          local pure = not C[0]:iszero()
          for k = 1, n - 1 do pure = pure and C[k]:iszero() end
          local q = pure and -C[0] / C[n]
          local v = q and E.value(q)
          if v and v == v and (v > 0 or n % 2 == 1) then
            local ok, r = pcall(E.parse, "(" .. E.text(v > 0 and q or -q) .. ")^(1/" .. n .. ")")
            if ok and E.is(r) then root = v > 0 and r or -r end
          end
        end
        if not A and root then
          found { t = root }
          if n % 2 == 0 then found { t = -root } end
        elseif A then
          for _, q in ipairs(P.solve(P.clean(A), {})) do
            local u = lift(q.z)
            if u then found { t = u, m = q.m, complex = not G.riszero(q.z.im) }
            else
              local a, b = G.xy(q.z)
              if root and b == 0 then found { t = a * E.value(root) > 0 and root or -root, m = q.m } else
              found { x = a, y = b ~= 0 and b or nil, m = q.m, complex = b ~= 0 } end
            end
          end
        elseif n == 2 then
          local D = C[1] * C[1] - 4 * C[2] * C[0]
          local r, a = nil, C[2] * 2
          local negative = plain and E.value(D) < 0
          if D:iszero() then found { t = -C[1] / a, m = 2 }
          elseif negative then
            r = E.var("i") * E.apply("sqrt", -D)
            found { t = (-C[1] - r) / a, complex = true } found { t = (-C[1] + r) / a, complex = true }
          else
            r = E.apply("sqrt", D)
            local need = not plain and E.nonnegative(D.num) == nil and { { t = D.den:const() and term(D.num) or term(D.num * D.den), rel = ">=" } } or nil
            -- D ist ein Quadrat mal Zahl >= 0: keine Bedingung
            if need then
              local c, Z = F.squarefree(need[1].t.num)
              local even = Q.cmp(c, 0) > 0
              for _, z in ipairs(Z) do even = even and z.m % 2 == 0 end
              if even then need = nil end
            end
            found { t = (-C[1] - r) / a, conditions = need } found { t = (-C[1] + r) / a, conditions = need }
          end
        else open() end
      else
        -- Bausteine, die x enthalten
        local K, plainx = {}, false
        for _, v in ipairs(f.p:vars()) do if v == x then plainx = true elseif contains(v, x) then K[#K + 1] = v end end
        local D = f.p:terms()
        local k = kernel[K[1]]
        local function shift()                -- a e^(2x+1) + b = 0: gleich logarithmieren
          return k.fn == "exp" and #D == 2 and (D[1].e[K[1]] == nil) ~= (D[2].e[K[1]] == nil)
        end
        if #K == 1 and not plainx and not shift() then
          local ys = {}
          local bad
          solveterm(term(f.p:subst(K[1], M.var("?y"))), "?y", depth + 1, function(s) ys[#ys + 1] = s end, function() bad = true end)
          if bad then open() end
          for _, s in ipairs(ys) do
            if s.complex then -- nur reelle Zwischenwerte
            elseif s.t then inverse(k, s.t, x, depth, function(z) z.m = (z.m or 1) * s.m z.conditions = z.conditions or s.conditions found(z) end, open)
            else open() end
          end
        elseif trigonometric(f.p, K, plainx, x, depth, found, open) then      -- erledigt
        elseif #K == 2 and not plainx and kernel[K[1]].a == kernel[K[2]].a and kernel[K[1]].fn == "cos" and kernel[K[2]].fn == "sin"
          and #D == 2 and f.p:degree(K[1]) == 1 and f.p:degree(K[2]) == 1 and not D[1].e[K[1]] ~= not D[2].e[K[1]] then
          -- a sin u + b cos u = 0
          local B = f.p:coeffs(K[1])
          local A = B[0]:coeffs(K[2])
          local n = has(kernel[K[1]].a, "k") and "n" or x == "k" and "n" or "k"
          local w = E.apply("atan", -term(B[1]) / term(A[1])) + E.var(n) * E.var("pi")
          solveterm(kernel[K[1]].a - w, x, depth + 1, function(s) s.integer = n found(s) end, open)
        elseif (k.fn == "sqrt" or k.fn == "abs") and f.p:degree(K[1]) == 1 then
          -- A s + B = 0: quadrieren oder zwei Faelle; Probe folgt
          local B = f.p:coeffs(K[1])
          if k.fn == "sqrt" then solveterm(term(B[1]) ^ 2 * k.a - term(B[0]) ^ 2, x, depth + 1, function(s) s.check = true s.m = 1 found(s) end, open)
          else
            for _, sign in ipairs { 1, -1 } do
              local u = term(B[1]) * k.a * sign + term(B[0])
              if not u:iszero() then solveterm(u, x, depth + 1, function(s) s.check = true s.m = 1 found(s) end, open) else open() end
            end
          end
        else
          local powers, logs = #D == 2, true
          for _, s in ipairs(D) do for v in pairs(s.e) do
            local b = kernel[v]
            if contains(v, x) and not (b and (b.fn == "exp" or b.fn == "pow" and not has(b.a, x))) then powers = false end
            if contains(v, x) and not (b and islog[b.fn] and sameline(b, K[1]) and s.e[v] == 1 and next(s.e, next(s.e)) == nil) then logs = false end
          end end
          if powers then                   -- a 2^x = b 3^x: logarithmieren
            local sum, c = E.new(0), {}
            for i, s in ipairs(D) do
              c[i] = E.new(s.c)
              for v, m in pairs(s.e) do
                if contains(v, x) then
                  local b = kernel[v]
                  sum = sum + (b.fn == "exp" and b.a or b.b * E.apply("ln", b.a)) * m * (i == 1 and 1 or -1)
                else c[i] = c[i] * E.var(v) ^ m end
              end
            end
            local q = -c[2] / c[1]
            if #E.symbols(q) > 0 or E.value(q) > 0 then solveterm(sum - E.apply("ln", q), x, depth + 1, found, open) end
          elseif logs then                 -- ln u + ln v = c: zusammenfassen; Probe folgt
            local prod, rest = E.new(1), E.new(0)
            for _, s in ipairs(D) do
              local v = next(s.e)
              if v and contains(v, x) then
                if s.c.d ~= 1 or math.abs(s.c.n) > 20 then return open() end
                prod = prod * (kernel[v].fn == "log" and kernel[v].b or kernel[v].a) ^ s.c.n
              else local m = E.new(s.c) for w, e in pairs(s.e) do m = m * E.var(w) ^ e end rest = rest + m end
            end
            local b = kernel[K[1]]
            solveterm(prod - (b.fn == "ln" and E.apply("exp", -rest) or (b.fn == "lg" and E.new(10) or b.fn == "lb" and E.new(2) or b.a) ^ -rest), x, depth + 1, function(s) s.check = true found(s) end, open)
          else open() end
        end
      end
    end
  end
end
-- Probe: true, false oder nil (haengt von Parametern ab)
local function holds(t, C, x, s)
  local list = { 0 }
  if s.integer then list = { -3, -2, -1, 0, 1, 2, 3 } end
  local good, bad = 0, 0
  for _, n in ipairs(list) do
    local r
    if s.x then
      if #E.symbols(t) > 1 then return nil end
      local v = E.value(t, { [x] = s.x })
      r = v == v and math.abs(v) < 1e-6 * math.max(1, math.abs(s.x))
    else
      local u = s.integer and E.subst(s.t, { [s.integer] = n }) or s.t
      local ok, v = pcall(E.subst, t, { [x] = u })
      if not ok and type(v) ~= "table" then error(v, 0) end
      if not ok then r = false
      elseif v:iszero() then r = true
      elseif #E.symbols(v) > 0 then return nil
      else local z = E.value(v) r = z == z and math.abs(z) < 1e-9 end
    end
    if r then good = good + 1 else bad = bad + 1 end
  end
  if good > 0 and bad > 0 then return nil end
  return good > 0
end
local function allowed(C, x, s)            -- Bedingungen der Ausgangsgleichung: true, false, Liste offener Bedingungen
  local rest = {}
  for _, c in ipairs(C) do
    if has(c.t, x) then
      if s.x then
        local v = E.value(c.t, { [x] = s.x })
        if #E.symbols(c.t) == 1 and (v ~= v or c.rel == "~=" and math.abs(v) < 1e-9 or c.rel ~= "~=" and v < -1e-9) then return false end
      else
        local ok, v = pcall(E.subst, c.t, { [x] = s.t })
        if not ok then return false end
        if v:iszero() then if c.rel ~= ">=" then return false end
        elseif #E.symbols(v) == 0 then if c.rel ~= "~=" and E.value(v) < 0 then return false end
        elseif c.rel ~= "~=" then if not v.den:const() or E.nonnegative(v.num) == nil then rest[#rest + 1] = { t = v, rel = c.rel } end
        elseif not s.integer then
          for _, f in ipairs((select(2, F.factor(v.num)))) do if E.nonnegative(f.p) ~= 1 then rest[#rest + 1] = { t = term(f.p), rel = "~=" } end end
        end
      end
    end
  end
  return true, rest
end
local function sides(src)
  local depth, at = 0, nil
  for i = 1, #src do
    local c = src:sub(i, i)
    if c == "(" or c == "{" then depth = depth + 1 elseif c == ")" or c == "}" then depth = depth - 1 end
    if c == "=" and depth == 0 then if at then fail("mehr als ein Gleichheitszeichen") end at = i end
  end
  if not at then return src, "0" end
  return src:sub(1, at - 1), src:sub(at + 1)
end
local function read(src, o)                -- linke Seite, rechte Seite, Differenz, Bedingungen
  if type(src) == "table" and not E.is(src) then src = src[1] .. "=" .. src[2] end
  if E.is(src) then return src, E.new(0), src, {} end
  local l, r = sides(src)
  local a, b = E.parse(l, o)
  if not a then fail(b) end
  local c, d = E.parse(r, o)
  if not c then fail(d) end
  local t, C = E.parse("(" .. l .. ")-(" .. r .. ")", o)
  if not t then fail(C) end
  if not t.den:const() then C[#C + 1] = { t = term(t.den), rel = "~=" } end
  -- Definitionsbereich der Bausteine
  local function domain(p) for _, v in ipairs(p:vars()) do
    local k = kernel[v]
    if k then
      if k.fn == "sqrt" or k.fn == "root" and k.n % 2 == 0 then C[#C + 1] = { t = k.a, rel = ">=" }
      elseif k.fn == "ln" or k.fn == "lg" or k.fn == "lb" then C[#C + 1] = { t = k.a, rel = ">" }
      elseif k.fn == "log" then C[#C + 1] = { t = k.b, rel = ">" } end
      domain(k.a.num) domain(k.a.den)
    end
  end end
  domain(t.num) domain(t.den)
  return a, c, t, C
end
S.read = read                              -- fuer hhgym-cas-inequality und -solution
function S.solve(src, x, o)
  o = o or {}
  local ok, L = pcall(function()
    local _, _, t, C = read(src, o)
    local out, count = {}, 0
    local function run(t, C, ctx)
      count = count + 1
      if count > 60 then fail("zu viele Faelle") end
      local function special(ctx, w)
        if not ctx then out[#out + 1] = { conditions = { { left = term(w), right = E.new(0), rel = "==" } }, kind = "open", solutions = {} } return end
        local D = {}
        for i, c in ipairs(C) do
          local ok, u = pcall(E.subst, c.t, w)
          if not ok or u:iszero() and c.rel ~= ">=" then return end            -- hier gibt es die Gleichung nicht
          D[i] = { t = u, rel = c.rel }
        end
        local ok, u = pcall(E.subst, t, w)
        if ok then run(u, D, ctx) end
      end
      local function done(kind, L, ctx, except) out[#out + 1] = { conditions = conditions(ctx), kind = kind, solutions = L or {}, except = except } end
      if t:iszero() then
        local except = {}
        for _, c in ipairs(C) do
          if has(c.t, x) and c.rel == "~=" then solveterm(c.t, x, 0, function(s) if not s.complex and s.t then except[#except + 1] = s.t end end, function() end) end
        end
        return done("all", nil, ctx, except)
      end
      if not has(t, x) then
        if #doubtful(t, ctx) == 0 then return done("none", nil, ctx) end
        return split(t, ctx, function(d) done("none", nil, d) end, special)
      end
      -- Inhalt ohne x und Leitkoeffizienten der Faktoren duerfen nicht 0 sein
      for _, f in ipairs((select(2, F.factor(t.num)))) do
        local p = term(f.p)
        local lead = p
        if has(p, x) then
          local K, n = E.poly(p, x)
          lead = K and n > 0 and K[n] or nil
          if not K then                    -- ein Baustein: Leitkoeffizient darin
            for _, v in ipairs(f.p:vars()) do if contains(v, x) and not lead then local B, d = f.p:coeffs(v) if not has(term(B[d]), x) then lead = term(B[d]) end end end
          end
        end
        if lead and not lead:rational() and #E.symbols(lead) > 0 and #doubtful(lead, ctx) > 0 then
          return split(lead, ctx, function(d) run(t, C, d) end, special)
        end
      end
      local L, open = {}, false
      solveterm(t, x, 0, function(s) L[#L + 1] = s end, function() open = true end)
      local keep = {}
      for _, s in ipairs(L) do
        local good = not s.complex or o.complex
        local rest
        if good and not s.complex then
          good, rest = allowed(C, x, s)
          if good and (s.check or s.integer) then
            local r = holds(t, C, x, s)
            if r == false then good = false elseif r == nil then s.unchecked = true end
          end
        end
        if good then
          if rest and #rest > 0 then s.conditions = { table.unpack(s.conditions or {}) } for _, c in ipairs(rest) do table.insert(s.conditions, c) end end
          for _, q in ipairs(keep) do      -- gleiche Loesung aus zwei Faktoren
            if s and s.t and q.t and s.t == q.t then q.m = q.m + s.m s = nil end
          end
          if s then
            if s.unchecked then open = true end
            keep[#keep + 1] = s
          end
        end
      end
      local function key(s) if s.x then return s.x end if #E.symbols(s.t) == 0 and not s.complex then return E.value(s.t) end return 0 / 0 end
      for _, s in ipairs(keep) do s.key = key(s) end
      local sortable = true
      for _, s in ipairs(keep) do sortable = sortable and s.key == s.key end
      if sortable then table.sort(keep, function(a, b) return a.key < b.key end) end
      for _, s in ipairs(keep) do s.key, s.check, s.unchecked = nil, nil, nil end
      done(open and "open" or #keep > 0 and "finite" or "none", keep, ctx)
    end
    run(t, C, { ne = {}, eq = {} })
    if not o.positive or #o.positive == 0 then return out end
    local L = {}                            -- Faelle und Bedingungen weglassen, die fuer positive Parameter entschieden sind
    for _, c in ipairs(out) do
      local D, possible = {}, true
      for _, q in ipairs(c.conditions) do
        local d = q.t or q.left - q.right
        local up, down, rel = E.above(d, o), E.above(-d, o), q.rel
        if rel == "==" then possible = possible and not up and not down D[#D + 1] = q
        elseif rel == "~=" and (up or down) or (rel == ">" or rel == ">=") and up then
        else possible = possible and not ((rel == ">" or rel == ">=") and down) D[#D + 1] = q end
      end
      if possible then c.conditions = D L[#L + 1] = c end
    end
    return L
  end)
  if ok then return L end
  if type(L) ~= "table" then error(L, 0) end
  return nil, L[1]
end
function S.system(L, names, o)
  o = o or {}
  local ok, r = pcall(function()
    if not names then                      -- x, y, z oder alle Buchstaben
      local seen = {}
      for _, s in ipairs(L) do local _, _, t = read(s, o) for _, v in ipairs(E.symbols(t)) do seen[v] = true end end
      names = {}
      for _, v in ipairs { "x", "y", "z" } do if seen[v] then names[#names + 1] = v end end
      if #names == 0 then for v in pairs(seen) do names[#names + 1] = v end table.sort(names) end
    end
    local A = {}
    for i, s in ipairs(L) do
      local _, _, t = read(s, o)
      A[i] = {}
      local rest = t
      for j, v in ipairs(names) do
        local C, n = E.poly(rest, v)
        if not C or n > 1 then fail("Gleichung " .. i .. " ist nicht linear in " .. v) end
        A[i][j] = n == 1 and C[1] or E.new(0)
        rest = C[0]
      end
      for j in ipairs(names) do for _, v in ipairs(names) do if has(A[i][j], v) then fail("Gleichung " .. i .. " ist nicht linear") end end end
      A[i][#names + 1] = -rest
    end
    return S.cases(A, #names)
  end)
  if ok then return r, names end
  if type(r) ~= "table" then error(r, 0) end
  return nil, r[1]
end

------------------------------------------------------------------------
-- Formeln
------------------------------------------------------------------------
function S.steps(src, x, o)
  o = setmetatable({ main = x }, { __index = o or {} })
  local ok, L = pcall(function()
    local a, b, t = read(src, o)
    local L = { E.tex(a, o) .. "=" .. E.tex(b, o) }
    local function put(s) if s ~= L[#L] then L[#L + 1] = s end end
    if not b:iszero() then put(E.tex(t, o) .. "=0") end
    if not t.den:const() then put(E.tex(term(t.num), o) .. "=0") end
    local n = 0
    local Z = E.factor(term(t.num))
    for _, f in ipairs(Z) do n = n + f.m end
    local _, whole = t.num:primitive()
    if n > 1 then put(E.factortex(term(whole), o) .. "=0") end
    return L
  end)
  if ok then return L end
  if type(L) ~= "table" then error(L, 0) end
  return nil, L[1]
end
local say = require("hhgym-cas-text").word
local function cases(L, o, body)
  if #L == 1 and #L[1].conditions == 0 then return body(L[1]) end
  local R_ = {}
  for i, c in ipairs(L) do
    local s = E.conditiontex(c.conditions, o)
    R_[i] = body(c) .. " & " .. (s == "" and say(o, "sonst", "otherwise") or say(o, "für ", "for ") .. s)
  end
  return "\\begin{cases}" .. table.concat(R_, "\\\\") .. "\\end{cases}"
end
function S.solutiontex(L, x, o)
  o = o or {}
  local name = E.tex(E.var(x), o)
  return cases(L, o, function(c)
    if c.kind == "all" then
      if #c.except == 0 then return name .. "\\in\\mathbb{R}" end
      local E_ = {}
      for i, t in ipairs(c.except) do E_[i] = E.tex(t, o) end
      return name .. "\\in\\mathbb{R}\\setminus\\{" .. table.concat(E_, ";\\,") .. "\\}"
    end
    if c.kind == "none" then return say(o, "keine Lösung", "no solution") end
    local out = {}
    for i, s in ipairs(c.solutions) do
      local v
      if s.t then v = "=" .. E.tex(s.t, o)
      else
        v = "\\approx " .. G.tex(G.new(s.x, s.y or 0), { i = "\\mathrm{i}", digits = o.digits or 4, lang = o.lang })
      end
      out[i] = name .. (#c.solutions > 1 and not o.logic and "_{" .. i .. "}" or "") .. v
      if s.integer then out[i] = out[i] .. "\\;(" .. s.integer .. "\\in\\mathbb{Z})" end
      if s.conditions and #s.conditions > 0 then out[i] = out[i] .. "\\;(" .. E.conditiontex(s.conditions, o) .. ")" end
    end
    if c.kind == "open" then out[#out + 1] = say(o, "nicht vollständig gelöst", "not completely solved") end
    return table.concat(out, o.logic and "\\;\\lor\\;" or ",\\; ")
  end)
end
function S.systemtex(L, names, o)
  o = o or {}
  return cases(L, o, function(c)
    if c.kind == "none" then return say(o, "keine Lösung", "no solution") end
    if c.kind == "open" then return say(o, "nicht entschieden", "undecided") end
    local out, letters = {}, {}
    local used = {}
    for _, v in ipairs(names) do used[v] = true end
    for _, t in ipairs(c.x) do for _, v in ipairs(E.symbols(t)) do used[v] = true end end
    for _, b in ipairs(c.basis) do for _, t in ipairs(b) do for _, v in ipairs(E.symbols(t)) do used[v] = true end end end
    for _, v in ipairs { "t", "s", "r", "u", "v", "w", "p", "q" } do if not used[v] then letters[#letters + 1] = v end end
    for j, v in ipairs(names) do
      local t = c.x[j]
      for b, d in ipairs(c.basis) do t = t + d[j] * E.var(letters[b] or "t_" .. b) end
      out[j] = E.tex(E.var(v), o) .. "=" .. E.tex(t, o)
    end
    return table.concat(out, o.logic and "\\;\\land\\;" or ",\\; ")
  end)
end
return S
