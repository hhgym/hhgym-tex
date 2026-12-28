-- hhgym-cas-integral.lua -- Stammfunktionen, bestimmte und uneigentliche Integrale von Termen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Reihenfolge der Verfahren (Linearitaet, Substitution, rationale Funktionen, partielle Integration) nach
-- luacas-integralexpression.lua aus dem Paket luacas 1.0.2 von Evan Cochrane und Timothy All (LPPL 1.3c),
-- https://ctan.org/pkg/luacas . Neu geschrieben; geaendert: ln|x| statt ln(x), Polstellen im Integrationsbereich, uneigentliche
-- Integrale ueber Grenzwerte, Wurzeln aus quadratischen Termen, Ansatz mit unbestimmten Koeffizienten, Probe jedes Ergebnisses.
--
--   local I = require('hhgym-cas-integral')
--   F, T = I.antiderivative(t, "x", o)     Stammfunktion eines Terms oder Textes; T: benutzte Verfahren
--                                          { { rule = "substitution", u =, f =, var = }, { rule = "parts", u =, v =, rest = }, { rule = "apart" }, .. }
--                                          nil, Text, wenn keine gefunden wurde (es kann trotzdem eine geben)
--   r = I.definite(t, "x", a, b, o)        a, b: Term, Zahl, "inf" oder "-inf"
--       r.kind = "finite"     genauer Wert r.t, dazu r.F
--                "approx"     keine Stammfunktion gefunden: r.x gerundet
--                "divergent"  uneigentliches Integral ohne Wert; r.sign = 1 oder -1, wenn es gegen +-unendlich geht
--                "undefined"  der Term ist im Bereich nicht ueberall definiert;  "open": nicht bestimmt, r.why
--       r.cuts                Stellen im Innern, an denen geteilt wurde;  r.improper = true: Grenzwerte noetig
--       r.assumed             mit Parametern: Der Integrand muss im Bereich definiert sein, das wurde nicht geprueft
--   I.antiderivativetex(s, "x", o), I.definitetex(s, "x", a, b, o)     Gleichung mit Ergebnis
--   I.steps(s, "x", o), I.definitesteps(s, "x", a, b, o)               Rechenweg als Liste von Formeln
-- o wie bei E.parse in hhgym-cas-expression (o.positive = { "a" } fuer Parameter), o.lang = "en".
local I = {}
local E = require("hhgym-cas-expression")
local C = require("hhgym-cas-calculus")
local F = require("hhgym-cas-factor")
local M = require("hhgym-cas-multipoly")
local P = require("hhgym-cas-polynomial")
local Q = require("hhgym-cas-rational")
local G = require("hhgym-cas-gaussian")
local X = require("hhgym-cas-matrix")
local S = require("hhgym-cas-equation")
local kernel, new, apply, var = E.kernel, E.new, E.apply, E.var
local has = C.has
local function fail(s) error({ s }, 0) end
local function diff(t, x) local d, err = C.diff(t, x) return d or fail(err) end
local function lnabs(t) return apply("ln", apply("abs", t)) end
local function half(n, d) return Q.new(n, d or 2) end
local function known(t)                     -- Vorzeichen oder nil; a^2 gilt als positiv (a = 0 ist ein Sonderfall)
  if t:iszero() then return 0 end
  if #E.symbols(t) == 0 then return E.value(t) > 0 and 1 or -1 end
  local function s(p) return E.nonnegative(p) and 1 or E.nonnegative(-p) and -1 or nil end
  local a, b = s(t.num), s(t.den)
  return a and b and a * b
end
-- Bausteine von t, die x enthalten
local function blocks(t, x)
  local L, seen = {}, {}
  for _, p in ipairs { t.num, t.den } do for _, v in ipairs(p:vars()) do
    if not seen[v] and kernel[v] and has(var(v), x) then seen[v] = true L[#L + 1] = v end
  end end
  return L
end
local function linear(t, x) local K, n = E.poly(t, x) if K and n == 1 then return K[1], K[0] end end
-- t = Summe c m; c ohne x, m Potenzprodukt; nil, wenn der Nenner mehrere Glieder mit x hat
local function monomials(t, x)
  local D = t.den:terms()
  local down, below = {}, new(t.den)
  if has(below, x) then
    if #D > 1 then return nil end
    below = new(D[1].c)
    for v, e in pairs(D[1].e) do if v == x or has(var(v), x) then down[v] = e else below = below * var(v) ^ e end end
  end
  local by, L = {}, {}
  for _, s in ipairs(t.num:terms()) do
    local c, e = new(s.c) / below, {}
    for v, k in pairs(down) do e[v] = -k end
    for v, k in pairs(s.e) do if v == x or has(var(v), x) then e[v] = (e[v] or 0) + k else c = c * var(v) ^ k end end
    local names = {}
    for v, k in pairs(e) do if k ~= 0 then names[#names + 1] = v end end
    table.sort(names)
    local key = ""
    for _, v in ipairs(names) do key = key .. v .. "^" .. e[v] .. ";" end
    local w = by[key]
    if w then w.c = w.c + c
    else
      w = { c = c, key = key, e = e, names = names }
      by[key] = w
      L[#L + 1] = w
    end
  end
  for _, w in ipairs(L) do
    w.m = new(1)
    for _, v in ipairs(w.names) do w.m = w.m * var(v) ^ w.e[v] end
  end
  return L
end

------------------------------------------------------------------------
-- Rationale Funktionen
------------------------------------------------------------------------
-- N / q mit irreduziblem q vom Grad > 2: Summe ueber die Nullstellen, wenn sie genau angebbar sind
local function overroots(N, q, x)
  local A, n = E.poly(q, x)
  local B, m = E.poly(N, x)
  local a, b = {}, {}
  for k = 0, n do local z = A[k]:rational() if not z then return nil end a[k + 1] = G.new(z) end
  for k = 0, m do local z = B[k]:rational() if not z then return nil end b[k + 1] = G.new(z) end
  local function at(L, z) local r = G.new(0) for k = #L, 1, -1 do r = r * z + L[k] end return r end
  local d = {}
  for k = 1, n do d[k] = a[k + 1] * k end
  local r = new(0)
  for _, s in ipairs(P.solve(P.clean(a), {})) do
    if not G.precise(s.z) then return nil end
    local _, y = G.xy(s.z)
    if G.riszero(s.z.im) or y > 0 then
      local c = at(b, s.z) / at(d, s.z)
      if not G.precise(c) then return nil end
      local u, v = new(G.new(s.z.re)), new(G.new(s.z.im))
      local alpha, beta = new(G.new(c.re)), new(G.new(c.im))
      if G.riszero(s.z.im) then r = r + alpha * lnabs(var(x) - u)
      else r = r + alpha * apply("ln", (var(x) - u) ^ 2 + v * v) - 2 * beta * apply("atan", (var(x) - u) / v) end
    end
  end
  return r
end
local function rational(f, x, trace)
  local _, deg = E.poly(new(f.den), x)
  if #blocks(f, x) > 0 or not deg then return nil end
  local parts = E.apart(f, x)
  if not parts then return nil end
  if #parts > 1 and deg > 0 then trace[#trace + 1] = { rule = "apart", f = f } end
  local r = new(0)
  for _, t in ipairs(parts) do
    if not t.base then
      local K, n = E.poly(t, x)
      for k = 0, n do r = r + K[k] * var(x) ^ (k + 1) / (k + 1) end
    else
      local q, k = new(t.base), t.power
      local N = t * q ^ k
      local A, n = E.poly(q, x)
      if n == 1 then
        if k == 1 then r = r + N / A[1] * lnabs(q) else r = r + N / (A[1] * (1 - k)) / q ^ (k - 1) end
      elseif n == 2 then
        local B = E.poly(N, x)
        local a, b, c = A[2], A[1], A[0]
        local B1, B0 = B[1] or new(0), B[0]
        local D = 4 * a * c - b * b
        local sg = known(D)
        if not sg then trace.why = "haengt vom Vorzeichen von " .. E.text(D) .. " ab" return nil end
        local z = 2 * a * var(x) + b
        local rest = B0 - B1 * b / (2 * a)
        r = r + B1 / (2 * a) * (k == 1 and (sg > 0 and known(a) and apply("ln", known(a) * q) or lnabs(q)) or 1 / (q ^ (k - 1) * (1 - k)))
        if not rest:iszero() then
          local J
          if sg > 0 then local s = apply("sqrt", D) J = 2 / s * apply("atan", z / s)
          else local s = apply("sqrt", -D) J = (lnabs(z - s) - lnabs(z + s)) / s end
          for j = 2, k do J = z / ((j - 1) * D * q ^ (j - 1)) + 2 * (2 * j - 3) * a / ((j - 1) * D) * J end
          r = r + rest * J
        end
      else
        if k > 1 then return nil end
        local w = overroots(N, q, x)
        if not w then return nil end
        r = r + w
      end
    end
  end
  return r
end

------------------------------------------------------------------------
-- Ansatz: x^n, e-Funktionen, sin, cos, sinh, cosh mit linearem Argument
------------------------------------------------------------------------
local closed = { exp = true, pow = true, sin = true, cos = true, sinh = true, cosh = true }
-- F = Summe c_i B_i mit F' = f; Koeffizienten der Potenzprodukte vergleichen
local function combine(f, basis, x)
  local rows, index = {}, {}
  local function put(t, col)
    local L = monomials(t, x)
    if not L then return false end
    for _, w in ipairs(L) do
      if not index[w.key] then index[w.key] = #rows + 1 rows[#rows + 1] = {} end
      rows[index[w.key]][col] = w.c
    end
    return true
  end
  for i, b in ipairs(basis) do if not put(diff(b, x), i) then return nil end end
  local n = #basis
  if not put(f, n + 1) then return nil end
  for _, r in ipairs(rows) do for j = 1, n + 1 do r[j] = r[j] or new(0) end end
  -- Gauss; ueberzaehlige Unbekannte werden 0
  local row, pivots = 1, {}
  for c = 1, n do
    local best, size
    for i = row, #rows do local z = rows[i][c]:size() if z > 0 and (not size or z > size) then best, size = i, z end end
    if best then
      rows[row], rows[best] = rows[best], rows[row]
      local p = rows[row][c]
      for j = c, n + 1 do rows[row][j] = rows[row][j] / p end
      for i = 1, #rows do
        local g = rows[i][c]
        if i ~= row and not g:iszero() then for j = c, n + 1 do rows[i][j] = rows[i][j] - g * rows[row][j] end end
      end
      pivots[row] = c
      row = row + 1
    end
  end
  for i = row, #rows do if not rows[i][n + 1]:iszero() then return nil end end
  local r = new(0)
  for i, c in ipairs(pivots) do r = r + rows[i][n + 1] * basis[c] end
  return r
end
local function ansatz(f, x)
  for _, v in ipairs(blocks(f, x)) do
    local k = kernel[v]
    if not closed[k.fn] or not linear(k.fn == "pow" and k.b or k.a, x) or k.fn == "pow" and has(k.a, x) then return nil end
  end
  local L = monomials(f, x)
  if not L then return nil end
  local seen, list = {}, {}
  local function add(t)
    for _, w in ipairs(monomials(t, x) or {}) do
      if (w.e[x] or 0) < 0 then return false end
      if not seen[w.key] then seen[w.key] = true list[#list + 1] = w.m end
    end
    return true
  end
  if not add(f) then return nil end
  local i = 1
  while i <= #list do
    if #list > 40 then return nil end
    if not add(diff(list[i], x)) then return nil end
    i = i + 1
  end
  local basis = {}
  for _, m in ipairs(list) do basis[#basis + 1] = m end
  local r = combine(f, basis, x)
  if r then return r end
  for _, m in ipairs(list) do
    local w = monomials(m * var(x), x)[1]
    if not seen[w.key] then seen[w.key] = true basis[#basis + 1] = w.m end
  end
  return combine(f, basis, x)
end

------------------------------------------------------------------------
-- Substitution
------------------------------------------------------------------------
-- t durch u ausdruecken: env[Baustein] = Term, x^n = xn (nil: x darf nicht vorkommen); nil, wenn etwas uebrig bleibt
local function rewrite(t, x, env, n, xn)
  local cache = {}
  local function value(v)
    if cache[v] ~= nil then return cache[v] end
    local r = false
    if env[v] then r = env[v]
    elseif not has(var(v), x) then r = var(v)
    elseif kernel[v] then
      local k = kernel[v]
      local a = rewrite(k.a, x, env, n, xn)
      local b = k.b and rewrite(k.b, x, env, n, xn) or k.n and new(k.n)
      if a and (b or not k.b) then
        local ok, z = pcall(apply, k.fn, a, b)
        r = ok and z or false
      end
    end
    cache[v] = r
    return r
  end
  local function poly(p)
    local r = new(0)
    for _, s in ipairs(p:terms()) do
      local m = new(s.c)
      for v, e in pairs(s.e) do
        if v == x then
          if not n or e % n ~= 0 then return nil end
          m = m * xn ^ (e // n)
        elseif env.square and env.square[v] then           -- nur gerade Potenzen
          if e % 2 ~= 0 then return nil end
          m = m * env.square[v] ^ (e // 2)
        else
          local z = value(v)
          if not z then return nil end
          m = m * z ^ e
        end
      end
      r = r + m
    end
    return r
  end
  local a = poly(t.num)
  local b = a and poly(t.den)
  if not b or b:iszero() then return nil end
  return a / b
end
I.rewrite = rewrite
-- Vorschlaege { g = innere Funktion, h = Integrand in u }
local function substitutions(f, x, u)
  local out, seen = {}, {}
  local U = var(u)
  local function add(g, h, last) if h and not has(h, x) then out[#out + 1] = { g = g, h = h, last = last } end end
  local function try(g, env, n, xn, last)
    local d = diff(g, x)
    if d:iszero() then return end
    add(g, rewrite(f / d, x, env, n, xn), last)
  end
  local function visit(t)
    for _, v in ipairs(blocks(t, x)) do
      if not seen[v] then
        seen[v] = true
        local k = kernel[v]
        local K = var(v)
        for _, a in ipairs { k.a, k.b } do
          if has(a, x) and a ~= var(x) then
            local A, n = E.poly(a, x)
            if A then
              local single = n
              for j = 1, n - 1 do if not A[j]:iszero() then single = nil end end
              if single then try(a, {}, n, (U - A[0]) / A[n]) else try(a, { [v] = apply(k.fn, a == k.a and U or k.a, a == k.b and U or k.b or k.n and new(k.n)) }) end
            else
              local B = blocks(a, x)
              if #B == 1 and a == var(B[1]) then try(a, { [B[1]] = U }) end
            end
          end
        end
        if k.fn == "sqrt" or k.fn == "root" then
          local p, q = linear(k.a, x)
          local n = k.n or 2
          if p then                        -- x = (u^n - q) / p
            local z = (U ^ n - q) / p
            add(K, (function() local h = rewrite(f, x, { [v] = U }, 1, z) return h and h * n * U ^ (n - 1) / p end)())
          else try(K, { [v] = U }) end
        elseif k.fn == "ln" and linear(k.a, x) then          -- x = (e^u - q) / p
          local p, q = linear(k.a, x)
          try(K, { [v] = U })
          try(K, { [v] = U }, 1, (apply("exp", U) - q) / p, true)
        elseif k.fn == "sin" or k.fn == "cos" then
          local sine, c = apply("sin", k.a), apply("cos", k.a)
          local v, w = sine.num:vars()[1], c.num:vars()[1]
          if k.fn == "sin" then try(K, { [v] = U, square = { [w] = 1 - U * U } }) else try(K, { [w] = U }) end
          -- u = tan(a): sin = u cos, cos^2 = 1/(1+u^2)
          local p = linear(k.a, x)
          if p and c == var(w) and sine == var(v) then
            local h = f
            local cs = var("?c")
            h = rewrite(h, x, { [v] = U * cs, [w] = cs })
            if h then
              local s = 1 / (1 + U * U)
              local a, b = h.num, h.den
              local da, db = a:degree("?c") % 2, b:degree("?c") % 2
              if da == db then
                if da == 1 then h = (new(a) * cs) / 1 local hb = new(b) * cs
                  local x1, x2 = rewrite(h, x, { square = { ["?c"] = s } }), rewrite(hb, x, { square = { ["?c"] = s } })
                  h = x1 and x2 and x1 / x2
                else h = rewrite(h, x, { square = { ["?c"] = s } }) end
                if h then add(apply("tan", k.a), h * s / p) end
              end
            end
          end
        elseif k.fn ~= "abs" then try(K, { [v] = U }) end
        visit(k.a)
        if k.b then visit(k.b) end
      end
    end
  end
  visit(f)
  if #blocks(f, x) == 0 then               -- rational: u = x^n
    for n = 6, 2, -1 do try(var(x) ^ n, {}, n, U) end
  end
  return out
end

------------------------------------------------------------------------
-- Wurzel aus einem quadratischen Term
------------------------------------------------------------------------
local function rootof(q, x, s)             -- Integral 1/sqrt(q)
  local A = E.poly(q, x)
  local a, b, c = A[2], A[1], A[0]
  local sg = known(a)
  if not sg then return nil, "haengt vom Vorzeichen von " .. E.text(a) .. " ab" end
  local z = 2 * a * var(x) + b
  if sg > 0 then
    local w = apply("sqrt", a)
    local inner = z / (2 * a) + s / w
    return (known(4 * a * c - b * b) == 1 and apply("ln", inner) or lnabs(inner)) / w
  end
  local d = known(b * b - 4 * a * c)
  if d ~= 1 then return nil, d == nil and "haengt vom Vorzeichen von " .. E.text(b * b - 4 * a * c) .. " ab" or nil end
  return apply("asin", -z / apply("sqrt", b * b - 4 * a * c)) / apply("sqrt", -a)
end
local search
local function quadraticroot(f, x, depth, trace)
  local K = blocks(f, x)
  if #K ~= 1 or kernel[K[1]].fn ~= "sqrt" then return nil end
  local v = K[1]
  local q, s = kernel[v].a, var(v)
  local _, n = E.poly(q, x)
  if n ~= 2 then return nil end
  -- f = (n0 + n1 s) / (d0 + d1 s) = R + B / s
  local N, D = f.num:coeffs(v), f.den:coeffs(v)
  local n0, n1, d0, d1 = new(N[0]), new(N[1] or 0), new(D[0]), new(D[1] or 0)
  local e = d0 * d0 - d1 * d1 * q
  if e:iszero() then return nil end
  local R, B = (n0 * d0 - n1 * d1 * q) / e, (n1 * d0 - n0 * d1) * q / e
  local r = new(0)
  if not R:iszero() then
    r = rational(R, x, trace)
    if not r then return nil end
  end
  local K1, m = E.poly(B, x)
  if K1 then
    local J, why = rootof(q, x, s)
    if not J then trace.why = why or trace.why return nil end
    local basis = { J }
    for k = 0, m - 1 do basis[#basis + 1] = var(x) ^ k * s end
    -- Vergleich nach Multiplikation mit s: (P s)' s = P' q + P q'/2, J' s = 1
    local dq = diff(q, x) / 2
    local rows = {}
    for i, b in ipairs(basis) do
      local t = new(1)
      if i > 1 then local p = var(x) ^ (i - 2) t = diff(p, x) * q + p * dq end
      local T, d = E.poly(t, x)
      for j = 0, math.max(m, 0) do rows[j + 1] = rows[j + 1] or {} rows[j + 1][i] = j <= d and T[j] or new(0) end
    end
    local rhs = {}
    for j = 0, m do rhs[j + 1] = K1[j] end
    local w = X.solve(rows, rhs, 0)
    if not w then return nil end
    for i, b in ipairs(basis) do r = r + w[i] * b end
    trace[#trace + 1] = { rule = "root", u = q }
    return r
  end
  -- B / s mit Nenner: Substitution von Euler
  local A = E.poly(q, x)
  local U = var("?e" .. depth)
  local z, h, back
  if known(A[2]) == 1 then                 -- s = u - w x
    local w = apply("sqrt", A[2])
    z = (U * U - A[0]) / (A[1] + 2 * w * U)
    h, back = 2 / (A[1] + 2 * w * U), s + w * var(x)
  elseif known(A[2]) == -1 then            -- s = (x - p) u, p Nullstelle
    local d = known(A[1] ^ 2 - 4 * A[2] * A[0])
    if d ~= 1 then return nil end
    local w = apply("sqrt", A[1] ^ 2 - 4 * A[2] * A[0])
    local p, p2 = (-A[1] + w) / (2 * A[2]), (-A[1] - w) / (2 * A[2])
    z = (A[2] * p2 - p * U * U) / (A[2] - U * U)           -- a (x - p2) = (x - p) u^2
    h, back = diff(z, "?e" .. depth) / ((z - p) * U), s / (var(x) - p)
  else return nil end
  local g = rewrite(B, x, {}, 1, z)
  if not g then return nil end
  local w = search(g * h, "?e" .. depth, depth + 1, trace)
  if not w then return nil end
  trace[#trace + 1] = { rule = "root", u = q }
  return r + E.subst(w, { ["?e" .. depth] = back })
end

------------------------------------------------------------------------
-- Suche
------------------------------------------------------------------------
local late = { ln = true, lg = true, lb = true, log = true, asin = true, acos = true, atan = true, acot = true }
local function byparts(f, x, depth, trace)
  for _, v in ipairs(blocks(f, x)) do
    local k = kernel[v]
    if late[k.fn] and f.den:degree(v) == 0 then
      local K, n = f.num:coeffs(v)
      local only = true
      for j = 0, n - 1 do only = only and K[j]:iszero() end
      if only and n <= 6 then
        local rest, mark = new(K[n]) / new(f.den), #trace
        local W = search(rest, x, depth + 1, trace)
        if W then
          local u = var(v) ^ n
          -- Konstante so, dass sich der Rest kuerzt: x atan(x) mit (x^2+1)/2
          local du = diff(u, x)
          local best = W * du
          if k.fn == "atan" or k.fn == "acot" then
            local one = E.poly(W, x) and E.poly(1 + k.a * k.a, x)
            if one and select(2, E.poly(W, x)) == 2 and select(2, E.poly(1 + k.a * k.a, x)) == 2 then
              local w = E.poly(W, x)
              local c = w[2] / one[2] * one[0] - w[0]
              if w[1] == w[2] / one[2] * one[1] then W = W + c best = W * du end
            end
          end
          for j = #trace, mark + 1, -1 do trace[j] = nil end
          trace[#trace + 1] = { rule = "parts", u = u, v = W, dv = rest, du = du, rest = best }
          local Z = search(best, x, depth + 1, trace)
          if Z then return u * W - Z end
        end
        for j = #trace, mark + 1, -1 do trace[j] = nil end
      end
    end
  end
end
local function toexp(t)                    -- sinh, cosh, tanh durch e-Funktionen
  local env, hit = {}, false
  for _, p in ipairs { t.num, t.den } do for _, v in ipairs(p:vars()) do
    local k = kernel[v]
    if k and (k.fn == "sinh" or k.fn == "cosh" or k.fn == "tanh") then
      local a, b = apply("exp", k.a), apply("exp", -k.a)
      env[v] = k.fn == "sinh" and (a - b) / 2 or k.fn == "cosh" and (a + b) / 2 or (a - b) / (a + b)
      hit = true
    end
  end end
  return hit and E.subst(t, env) or nil
end
-- x^n g(x): partiell, wenn g eine Stammfunktion hat
local function powerparts(f, x, depth, trace)
  local n = f.num:degree(x)
  if depth > 3 or n < 1 or f.den:degree(x) > 0 then return nil end
  local u = var(x) ^ n
  local dv = f / u
  if dv.den:degree(x) > 0 then return nil end
  local W = search(dv, x, depth + 1, trace)
  if not W then return nil end
  local du = diff(u, x)
  trace[#trace + 1] = { rule = "parts", u = u, v = W, dv = dv, du = du, rest = W * du }
  local Z = search(W * du, x, depth + 1, trace)
  return Z and u * W - Z
end
-- sin(a x), cos(a x) mit t = tan(a x / 2)
local function halfangle(f, x, depth, trace)
  local K = blocks(f, x)
  local a
  for _, v in ipairs(K) do
    local k = kernel[v]
    if k.fn ~= "sin" and k.fn ~= "cos" or a and k.a ~= a then return nil end
    a = k.a
  end
  local p = a and linear(a, x)
  if not p then return nil end
  local u = "?t" .. depth
  local U = var(u)
  local h = rewrite(f, x, { ["sin(" .. E.text(a) .. ")"] = 2 * U / (1 + U * U), ["cos(" .. E.text(a) .. ")"] = (1 - U * U) / (1 + U * U) })
  if not h then return nil end
  local g = apply("sin", a) / (1 + apply("cos", a))
  trace[#trace + 1] = { rule = "substitution", u = apply("tan", a / 2), f = h * 2 / (1 + U * U) / p, var = u }
  local w = rational(h * 2 / (1 + U * U) / p, u, trace)
  return w and E.subst(w, { [u] = g })
end
-- x^n mal e-Funktion, sin oder cos: der Ansatz ersetzt n-malige partielle Integration, hier als Schritte
local function stepwise(f, x, trace)
  for _ = 1, 4 do
    local L = monomials(f, x)
    if #L ~= 1 or (L[1].e[x] or 0) < 1 or #L[1].names ~= 2 then return end
    local u = var(x) ^ L[1].e[x]
    local dv = f / u
    local v = ansatz(dv, x)
    if not v then return end
    f = v * diff(u, x)
    trace[#trace + 1] = { rule = "parts", u = u, v = v, dv = dv, du = diff(u, x), rest = f }
  end
end
local function verified(r, f, x)
  local ok, d = pcall(diff, r, x)
  if not ok then return false end
  local fine, e = pcall(E.equal, d, f)
  return fine and e ~= false
end
local budget
function search(f, x, depth, trace)
  if f:iszero() then return new(0) end
  if not has(f, x) then return f * var(x) end
  if depth > 6 then return nil end
  budget = budget - 1
  if budget < 0 then return nil end
  local mark = #trace
  local function reset() for j = #trace, mark + 1, -1 do trace[j] = nil end end
  local function good(r)
    if r and verified(r, f, x) then return r end
    reset()
  end
  local K = blocks(f, x)
  local r
  if #K > 0 and has(new(f.den), x) and f.den:degree(x) == 0 then       -- g'/g
    local c = f * new(f.den) / diff(new(f.den), x)
    if not has(c, x) then
      r = good(c * lnabs(new(f.den)))
      if r then trace[#trace + 1] = { rule = "logarithmic", u = new(f.den), c = c, var = x } return r end
    end
  end
  if #K == 1 and kernel[K[1]].fn == "tanh" and f == var(K[1]) and linear(kernel[K[1]].a, x) then
    return apply("ln", apply("cosh", kernel[K[1]].a)) / (linear(kernel[K[1]].a, x))
  end
  r = good(rational(f, x, trace))
  if r then return r end
  r = good(ansatz(f, x))
  if r then stepwise(f, x, trace) return r end
  local L = monomials(f, x)
  if L and #L == 1 then
    local w = L[1]
    if w.c ~= new(1) then                  -- konstanter Faktor
      r = search(w.m, x, depth, trace)
      return r and w.c * r
    end
    if #K == 1 and kernel[K[1]].fn == "pow" and not has(kernel[K[1]].b, x) then        -- (p x + q)^a x^m
      local k = kernel[K[1]]
      local p = linear(k.a, x)
      local m = w.e[x] or 0
      if p and (m == 0 or k.a == var(x)) then
        local e = k.b * w.e[K[1]] + m + 1
        if not e:iszero() then r = good(f * k.a / (p * e)) if r then return r end end
      end
    end
  end
  -- |a| mit linearem a: F(x) |a|/a, in der Nullstelle stetig
  for _, v in ipairs(K) do
    local k = kernel[v]
    local p, q = linear(k.a, x)
    if k.fn == "abs" and p and f.den:degree(v) == 0 and f.num:degree(v) == 1 then
      local N = f.num:coeffs(v)
      local A, B = search(new(N[0]) / new(f.den), x, depth + 1, trace), search(new(N[1]) * k.a / new(f.den), x, depth + 1, trace)
      local ok, z = pcall(function() return E.subst(B, { [x] = -q / p }) end)
      if A and B and ok then return good(A + (B - z) * var(v) / k.a) end
      reset()
    end
  end
  if L and #L > 1 then                     -- Summe
    local s = new(0)
    for _, w in ipairs(L) do
      local z = search(w.m, x, depth + 1, trace)
      if not z then s = nil break end
      s = s + w.c * z
    end
    if s then return s end
    reset()
  end
  local u = "?u" .. depth
  local tried = {}
  local W = substitutions(f, x, u)
  local function substitute(last) for _, w in ipairs(W) do
    local key = E.text(w.h)
    if not tried[key] and w.last == last then
      tried[key] = true
      trace[#trace + 1] = { rule = "substitution", u = w.g, f = w.h, var = u }
      local z = search(w.h, u, depth + 1, trace)
      if z then
        local ok, b = pcall(E.subst, z, { [u] = w.g })
        r = ok and good(b)
        if r then return r end
      end
      reset()
    end
  end end
  r = substitute(nil)
  if r then return r end
  r = good(byparts(f, x, depth, trace)) or good(quadraticroot(f, x, depth, trace)) or good(powerparts(f, x, depth, trace)) or good(halfangle(f, x, depth, trace))
    or substitute(true)
  if r then return r end
  local h = toexp(f)
  if h then
    r = search(h, x, depth + 1, trace)
    if r then return r end
  end
  return nil
end
-- Summanden ohne x weglassen
local function trimmed(r, x)
  if has(new(r.den), x) then return r end
  local s = new(0)
  for _, w in ipairs(r.num:terms()) do
    local m, dep = new(w.c), false
    for v, e in pairs(w.e) do m = m * var(v) ^ e dep = dep or v == x or has(var(v), x) end
    if dep then s = s + m end
  end
  return s / new(r.den)
end
local function find(f, x)
  local trace = {}
  budget = 400
  local r = search(f, x, 0, trace)
  if not r then return nil, trace.why or "keine Stammfunktion gefunden" end
  return trimmed(r, x), trace
end
local function guarded(o, f)
  local ok, a, b = pcall(function()
    local more
    local r = C.under(o, function() local r r, more = f() return r end)
    return r, more
  end)
  if ok then return a, b end
  if type(a) ~= "table" then error(a, 0) end
  return nil, a[1]
end
local function read(t, o)
  if E.is(t) then return t end
  local r, err = E.parse(t, o)
  return r or fail(err)
end
function I.antiderivative(t, x, o)
  return guarded(o, function() return find(read(t, o), x) end)
end

------------------------------------------------------------------------
-- Bestimmte Integrale
------------------------------------------------------------------------
-- Stellen, an denen sich ein Baustein von t anders verhaelt: Nenner, Argumente von ln, |..|, Wurzeln = 0
local function critical(t, x, lo, hi)
  local L, unsure, seen = {}, false, {}
  local function zeros(p)
    for _, f in ipairs((select(2, F.factor(p)))) do
      local q = new(f.p)
      local key = E.text(q)
      if has(q, x) and not seen[key] then
        seen[key] = true
        local R = S.solve(q, x)
        for _, c in ipairs(R or { { kind = "open", solutions = {} } }) do
          if c.kind == "open" then unsure = true end
          for _, s in ipairs(c.solutions) do
            if s.x then L[#L + 1] = { x = s.x } if s.x > lo and s.x < hi then unsure = true end
            elseif s.integer then
              for n = -200, 200 do
                local z = E.subst(s.t, { [s.integer] = n })
                local v = E.value(z)
                if v > lo - 1e-9 and v < hi + 1e-9 then L[#L + 1] = { x = v, t = z } end
              end
              if lo == -math.huge or hi == math.huge then unsure = true end
            else L[#L + 1] = { x = E.value(s.t), t = s.t } end
          end
        end
      end
    end
  end
  local function visit(t)
    zeros(t.den)
    for _, v in ipairs(blocks(t, x)) do
      local k = kernel[v]
      if k.fn == "log" then zeros(k.b.num) elseif k.fn == "pow" and has(k.a, x) then zeros(k.a.num)
      elseif k.fn == "ln" or k.fn == "lg" or k.fn == "lb" or k.fn == "abs" or k.fn == "sqrt" or k.fn == "root" then zeros(k.a.num) end
      visit(k.a)
      if k.b then visit(k.b) end
    end
  end
  visit(t)
  return L, unsure
end
local function settle(t, x, at)            -- |a| durch a oder -a ersetzen, Vorzeichen an der Stelle at
  for _ = 1, 5 do
    local env, hit = {}, false
    local function visit(t) for _, v in ipairs(blocks(t, x)) do
      local k = kernel[v]
      visit(k.a)
      if k.fn == "abs" then env[v] = E.value(k.a, { [x] = at }) < 0 and -k.a or k.a hit = true end
    end end
    visit(t)
    if not hit then return t end
    t = E.subst(t, env)
  end
  return t
end
local function pointvalue(a) return a == "inf" and math.huge or a == "-inf" and -math.huge or E.value(a) end
local function between(a, b)
  if a == -math.huge and b == math.huge then return 0.137 end
  if a == -math.huge then return b - 1.137 elseif b == math.huge then return a + 1.137 end
  return a + (b - a) * 0.4317
end
local function numeric(f, x, a, b)
  local quadrature = require("hhgym-cas-quadrature")
  local ok, v = pcall(quadrature.exact, function(z) return E.value(f, { [x] = z }) end, a, b)
  if ok and v and v == v and math.abs(v) < math.huge then return v end
end
-- F an der Stelle p von einer Seite
local function edge(H, x, p, side)
  if E.is(p) then
    local ok, v = pcall(E.subst, H, { [x] = p })
    if ok and #blocks(v, x) == 0 then
      local plain = true                    -- stetige Bausteine: einsetzen genuegt
      local function visit(t) for _, w in ipairs(blocks(t, x)) do
        local k = kernel[w]
        if k.fn == "factorial" then plain = false end
        visit(k.a) if k.b then visit(k.b) end
      end end
      visit(H)
      if plain and (#E.symbols(v) > 0 or E.value(v) == E.value(v)) then return { kind = "finite", t = v } end
    end
  end
  return C.limit(H, x, p, E.is(p) and side or nil)
end
local function definite(f, x, a, b)
  local free = #E.symbols(f)
  if has(f, x) then free = free - 1 end
  local symbolic = free > 0 or E.is(a) and #E.symbols(a) > 0 or E.is(b) and #E.symbols(b) > 0
  if symbolic then
    local H, why = find(f, x)
    if not H then return { kind = "open", why = why } end
    local u, v = edge(H, x, a, "+"), edge(H, x, b, "-")
    if u.kind == "finite" and v.kind == "finite" then
      local r = { kind = "finite", t = v.t - u.t, F = H, cuts = {}, assumed = not f.den:const() and has(new(f.den), x) or nil, improper = not E.is(a) or not E.is(b) or nil }
      for _, w in ipairs(blocks(f, x)) do if not closed[kernel[w].fn] then r.assumed = true end end
      return r
    end
    for _, w in ipairs { u, v } do if w.kind ~= "finite" and w.kind ~= "inf" and w.kind ~= "-inf" then return { kind = "open", why = w.why } end end
    return { kind = "divergent", F = H }
  end
  local lo, hi = pointvalue(a), pointvalue(b)
  if lo == hi then return { kind = "finite", t = new(0), cuts = {} } end
  if lo > hi then
    local r = definite(f, x, b, a)
    if r.t then r.t = -r.t end
    if r.x then r.x = -r.x end
    if r.sign then r.sign = -r.sign end
    return r
  end
  local cuts, unsure = critical(f, x, lo, hi)
  local L, inner = { { x = lo, t = a } }, {}
  table.sort(cuts, function(p, q) return p.x < q.x end)
  for _, c in ipairs(cuts) do
    if c.x > lo + 1e-9 and c.x < hi - 1e-9 and c.x - L[#L].x > 1e-9 then
      if not c.t then unsure = true else L[#L + 1] = c inner[#inner + 1] = c.t end
    end
  end
  L[#L + 1] = { x = hi, t = b }
  for i = 1, #L - 1 do
    for _, p in ipairs { 0.1713, 0.4317, 0.8571 } do
      local z = between(L[i].x, L[i + 1].x)
      if math.abs(L[i].x) < math.huge and math.abs(L[i + 1].x) < math.huge then z = L[i].x + (L[i + 1].x - L[i].x) * p end
      local v = E.value(f, { [x] = z })
      if v ~= v then return { kind = "undefined", cuts = inner } end
    end
  end
  local function approx(why)
    local s = 0
    for i = 1, #L - 1 do
      local v = numeric(f, x, L[i].x, L[i + 1].x)
      if not v then return { kind = "open", why = why, cuts = inner } end
      s = s + v
    end
    return { kind = "approx", x = s, why = why, cuts = inner }
  end
  local total, up, down, first = new(0), false, false, nil
  local improper = not E.is(a) or not E.is(b)
  for i = 1, #L - 1 do
    local u, v = L[i], L[i + 1]
    local g = settle(f, x, between(u.x, v.x))
    local H, why = find(g, x)
    if not H then return approx(why) end
    first = first or H
    -- H kann eigene Sprungstellen haben (tan(x/2) in x = pi)
    local extra, open = critical(H, x, u.x, v.x)
    local cutsH = { u }
    table.sort(extra, function(p, q) return p.x < q.x end)
    for _, c in ipairs(extra) do
      if c.x > cutsH[#cutsH].x + 1e-9 and c.x < v.x - 1e-9 then if c.t then cutsH[#cutsH + 1] = c else open = true end end
    end
    cutsH[#cutsH + 1] = v
    unsure = unsure or open
    for j = 1, #cutsH - 1 do
      local l, r = edge(H, x, cutsH[j].t, "+"), edge(H, x, cutsH[j + 1].t, "-")
      for s, w in pairs { [-1] = l, [1] = r } do
        if w.kind == "finite" then total = total + s * w.t
        elseif w.kind == "inf" or w.kind == "-inf" then
          if (w.kind == "inf") == (s == 1) then up = true else down = true end
        elseif w.kind == "none" then return { kind = "divergent", F = H, cuts = inner }
        else return approx(w.why or "Grenzwert der Stammfunktion nicht bestimmt") end
      end
    end
    for _, e in ipairs { { u, "+" }, { v, "-" } } do
      if E.is(e[1].t) then local ok, z = pcall(E.subst, f, { [x] = e[1].t }) if not ok or E.value(z) ~= E.value(z) then improper = true end end
    end
  end
  if up or down then return { kind = "divergent", sign = up ~= down and (up and 1 or -1) or nil, F = first, cuts = inner, improper = true } end
  local r = { kind = "finite", t = total, F = first, cuts = inner, improper = improper or nil }
  -- Probe
  local s = 0
  for i = 1, #L - 1 do local v = s and numeric(f, x, L[i].x, L[i + 1].x) s = v and s + v end
  if s then
    local v = E.value(total)
    if not (math.abs(v - s) <= 1e-5 * math.max(1, math.abs(s))) then return { kind = "open", why = "die Probe mit Zahlen stimmt nicht", cuts = inner } end
    r.checked = true
  elseif unsure then return { kind = "open", why = "Unstetigkeitsstellen nicht vollstaendig bestimmt", cuts = inner } end
  return r
end
function I.definite(t, x, a, b, o)
  local r, err = guarded(o, function() return definite(read(t, o), x, C.point(a), C.point(b)) end)
  return r or { kind = "open", why = err }
end

------------------------------------------------------------------------
-- Formeln
------------------------------------------------------------------------
-- Stammfunktion mit Nenner: Logarithmen und Umkehrfunktionen einzeln, der Rest als Bruch
local function resulttex(H, x, o)
  if H.den:const() and #blocks(H, x) == 0 then return (E.tex(H, o)) end
  if #H.den:terms() < 2 or not has(new(H.den), x) then return C.shorttex(H, o) end
  local by, L = {}, {}
  for _, s in ipairs(H.num:terms()) do
    local a, m = new(s.c), new(1)
    for v, e in pairs(s.e) do if kernel[v] and late[kernel[v].fn] and has(var(v), x) then m = m * var(v) ^ e else a = a * var(v) ^ e end end
    local key = E.text(m)
    if not by[key] then by[key] = { m = m, a = new(0), key = key } L[#L + 1] = by[key] end
    by[key].a = by[key].a + a
  end
  table.sort(L, function(p, q) return (p.key == "1" and "" or p.key) < (q.key == "1" and "" or q.key) end)
  local out = ""
  for i, w in ipairs(L) do
    local s = C.shorttex(w.a * w.m / new(H.den), o)
    out = out .. (i > 1 and s:sub(1, 1) ~= "-" and "+" or "") .. s
  end
  return out
end
local function options(x, o) return setmetatable({ main = x }, { __index = o or {} }) end
local function integrand(s, o)
  local w, r = C.inputtex(s, o)
  if not w then fail(r) end
  return (r or 3) < 2 and "\\left(" .. w .. "\\right)" or w
end
local function d(x, o) return "\\,\\mathrm{d}" .. E.tex(var(x), o) end
local function say(o, de, en) return "\\;\\text{" .. (o.lang == "en" and en or de) .. "}" end
function I.antiderivativetex(s, x, o)
  o = options(x, o)
  return guarded(nil, function()
    local H = I.antiderivative(s, x, o)
    local left = "\\int " .. integrand(s, o) .. d(x, o)
    if not H then return left .. say(o, "nicht gefunden", "not found") end
    return left .. "=" .. resulttex(H, x, o) .. "+C"
  end)
end
local function bounds(s, x, a, b, o)
  return "\\int_{" .. C.pointtex(C.point(a), o) .. "}^{" .. C.pointtex(C.point(b), o) .. "}" .. integrand(s, o) .. d(x, o)
end
local function value(r, o)
  if r.kind == "finite" then return "=" .. C.shorttex(r.t, o) end
  if r.kind == "approx" then return "\\approx " .. G.tex(G.new(r.x), { digits = o.digits or 4, lang = o.lang }) end
  if r.kind == "divergent" then
    return r.sign and "=" .. (r.sign > 0 and "" or "-") .. "\\infty" .. say(o, "(divergent)", "(divergent)") or say(o, "existiert nicht (divergent)", "does not exist (divergent)")
  end
  return r.kind == "undefined" and say(o, "ist nicht definiert", "is not defined") or say(o, "nicht bestimmt", "not determined")
end
function I.definitetex(s, x, a, b, o)
  o = options(x, o)
  return guarded(nil, function() return bounds(s, x, a, b, o) .. value(I.definite(s, x, a, b, o), o) end)
end
local letters = { "u", "v", "w", "z", "t", "s", "r" }
-- Verfahren als Formeln; Hilfsvariablen bekommen Buchstaben, die im Term nicht vorkommen
local function methods(T, x, used, o)
  local L, names, n = {}, {}, 0
  local function letter(v)
    if not names[v] then
      repeat n = n + 1 until not letters[n] or not used[letters[n]] and letters[n] ~= x
      names[v] = var(letters[n] or "u_" .. n)
    end
    return names[v]
  end
  local function show(t)
    local env = {}
    for _, v in ipairs(E.symbols(t)) do if v:sub(1, 1) == "?" then env[v] = letter(v) end end
    return E.subst(t, env)
  end
  local function tex(t) return C.shorttex(show(t), o) end
  local function inner(t)                   -- Variable, nach der abgeleitet wird
    local best = x
    for _, v in ipairs(E.symbols(t)) do if v:match("^%?") then best = v end end
    return best
  end
  for _, s in ipairs(T) do
    if s.rule == "substitution" then
      local v = inner(s.u)
      local w = letter(s.var)
      L[#L + 1] = E.tex(w, o) .. "=" .. tex(s.u) .. ",\\; \\mathrm{d}" .. E.tex(w, o) .. "=" .. (function()
        local q = tex(diff(s.u, v))
        return q == "1" and "" or (q:find("[+%-]", 2) and not q:find("^\\frac") and "\\left(" .. q .. "\\right)" or q) .. "\\,"
      end)() .. "\\mathrm{d}" .. E.tex(show(var(v)), o) .. ":\\; \\int " .. (function()
        local q, r = tex(s.f), select(2, E.tex(s.f, o))
        return (r or 3) < 2 and "\\left(" .. q .. "\\right)" or q
      end)() .. "\\,\\mathrm{d}" .. E.tex(w, o)
    elseif s.rule == "parts" then
      L[#L + 1] = "f=" .. tex(s.u) .. ",\\; g'=" .. tex(s.dv) .. ",\\; f'=" .. tex(s.du) .. ",\\; g=" .. tex(s.v)
    elseif s.rule == "logarithmic" then
      L[#L + 1] = "g=" .. tex(s.u) .. ",\\; g'=" .. tex(diff(s.u, inner(s.u))) .. ":\\; " .. (function()
        local c = tex(s.c)
        return c == "1" and "" or c == "-1" and "-" or c
      end)() .. "\\int \\frac{g'}{g}\\,\\mathrm{d}" .. E.tex(show(var(inner(s.u))), o)
    elseif s.rule == "apart" then
      local v = inner(s.f)
      local t = show(s.f)
      L[#L + 1] = E.tex(t, o) .. "=" .. E.aparttex(t, v == x and x or names[v].num:vars()[1], o)
    end
  end
  return L
end
function I.steps(s, x, o)
  o = options(x, o)
  return guarded(nil, function()
    local t = read(s, o)
    local H, T = I.antiderivative(t, x, o)
    if not H then fail(T) end
    local used = {}
    for _, v in ipairs(E.symbols(t)) do used[v] = true end
    local L = methods(T, x, used, o)
    L[#L + 1] = I.antiderivativetex(s, x, o)
    return L
  end)
end
function I.definitesteps(s, x, a, b, o)
  o = options(x, o)
  return guarded(nil, function()
    local t = read(s, o)
    local r = I.definite(t, x, a, b, o)
    local p, q = C.point(a), C.point(b)
    local L = {}
    local head = bounds(s, x, a, b, o)
    if r.kind == "finite" and r.F and #r.cuts == 0 and not r.improper then
      local u, v = E.subst(r.F, { [x] = p }), E.subst(r.F, { [x] = q })
      local w, k = E.tex(u, o)
      L[1] = head .. "=\\left[" .. resulttex(r.F, x, o) .. "\\right]_{" .. E.tex(p, o) .. "}^{" .. E.tex(q, o) .. "}"
      L[2] = "=" .. E.tex(v, o) .. "-" .. ((k or 3) < 2 and "\\left(" .. w .. "\\right)" or w)
      local z = "=" .. C.shorttex(r.t, o)
      if z ~= L[2] then L[3] = z end
    else
      L[1] = head
      if r.cuts and #r.cuts > 0 then
        local E_ = { p }
        for _, c in ipairs(r.cuts) do E_[#E_ + 1] = c end
        E_[#E_ + 1] = q
        local S_ = {}
        for i = 1, #E_ - 1 do S_[i] = "\\int_{" .. C.pointtex(E_[i], o) .. "}^{" .. C.pointtex(E_[i + 1], o) .. "}" .. integrand(s, o) .. d(x, o) end
        L[#L + 1] = "=" .. table.concat(S_, "+")
      elseif r.F and r.improper then
        L[#L + 1] = "F(" .. E.tex(var(x), o) .. ")=" .. resulttex(r.F, x, o)
        local function side(z, dir) return "\\lim_{" .. E.tex(var(x), o) .. "\\to " .. C.pointtex(z, o) .. (E.is(z) and "^{" .. dir .. "}" or "") .. "}F(" .. E.tex(var(x), o) .. ")" end
        L[#L + 1] = "=" .. side(q, "-") .. "-" .. side(p, "+")
      end
      L[#L + 1] = (value(r, o):gsub("^\\;", ""))
    end
    return L
  end)
end
return I
