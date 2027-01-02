-- hhgym-cas-rearrange.lua -- Formeln nach einer Groesse umstellen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local R = require('hhgym-cas-rearrange')
--   T = R.steps("V=1/3 pi r^2 h", "r", o)      Zeilen fuer hhgym-cas-steps, die letzte ist das Ergebnis; nil, Fehlertext
--       T.t = Ergebnis (Term)
-- Alle Groessen gelten als positiv (o.real = true: nur die in o.positive genannten). Steht die gesuchte Groesse an einer
-- Stelle, wird von aussen nach innen umgekehrt, sonst nach ihr geordnet und ausgeklammert.
local R = {}
local E = require("hhgym-cas-expression")
local W = require("hhgym-cas-rewrite")
local S = require("hhgym-cas-equation")
local Q = require("hhgym-cas-rational")
local U = require("hhgym-cas-inequality")
local St = require("hhgym-cas-steps")
local one = E.new(1)
local function fail(s) error({ s }, 0) end
local function count(n, x)
  if n.k == "leaf" or n.k == "raw" then return E.has(n.t, x) and 1 or 0 end
  local c = 0
  if n.k == "sum" then for _, y in ipairs(n) do c = c + count(y.n, x) end
  elseif n.k == "prod" or n.k == "call" then for _, y in ipairs(n) do c = c + count(y, x) end
  else c = count(n.a, x) + count(n.b or n.e, x) end
  return c
end
function R.steps(src, x, o)
  o = setmetatable({}, { __index = o or {} })
  return W.protect(function()
    local sides = U.relations(src)
    if #sides ~= 2 then fail("'" .. src .. "' ist keine Gleichung") end
    if not o.real then
      local V, seen = {}, {}
      for _, s in ipairs(sides) do local t, err = E.parse(s, o) if not t then fail(err) end for _, v in ipairs(E.symbols(t)) do if not seen[v] then seen[v] = true V[#V + 1] = v end end end
      if not seen[x] then fail("die Größe " .. x .. " kommt in der Formel nicht vor") end
      o.positive = V
    end
    local rows
    local ok, err = E.run(o, function()
      local N = { W.read(sides[1], "power", o), W.read(sides[2], "power", o) }
      local w = St.lines()
      local X = E.tex(E.var(x), o)
      local a, b = count(N[1], x), count(N[2], x)
      local left = a > 0                                     -- auf welcher Seite steht x?
      local function nice(t)                                  -- Zahlen unter einen Bruchstrich: (3-y)/2
        local d = select(2, Q.parts((t.num:primitive())))
        d = E.new(Q.new(d, 1))
        if t.num:const() or #t.num:terms() < 2 or d == one or not t.den:const() then return (E.tex(t, o)) end
        return "\\frac{" .. E.tex(t * d, o) .. "}{" .. E.tex(d, o) .. "}"
      end
      local kept                                              -- Schreibweise des letzten Ergebnisses
      local function show(n, v, tex)
        kept = tex
        local l = type(n) == "string" and n or W.tex(n, o)
        local r = tex or nice(v)
        w.put(left and l .. "=" .. r or r .. "=" .. l)
      end
      w.put(W.tex(N[1], o) .. "=" .. W.tex(N[2], o))
      local function bracket(t) local s, r = E.tex(t, o) return (s:sub(1, 1) == "-" or (r or 3) < 2) and "\\left(" .. s .. "\\right)" or s end
      local function signed(t) local s = E.tex(t, o) return s:sub(1, 1) == "-" and s or "+" .. s end
      local function finish(v) left = true w.put(X .. "=" .. (kept or nice(v))) rows = w.rows() rows.t = v end
      if a + b ~= 1 then                                      -- mehrere Stellen: linear in x ordnen
        local t = W.value(N[1]) - W.value(N[2])
        local p = E.new(t.num)
        local P, n = E.poly(p, x)
        if not P or n ~= 1 then
          local L, e = S.solve(p, x, o)
          if not L or #L > 1 or L[1].kind ~= "finite" or #L[1].solutions ~= 1 or not L[1].solutions[1].t then fail("nach " .. x .. " lässt sich diese Formel hier nicht umstellen") end
          return finish(L[1].solutions[1].t)
        end
        if not t.den:const() then w.note("\\cdot " .. bracket(E.new(t.den))) end
        left = true
        local k, c = P[1], -P[0]
        if W.negative(k) or #k.num:terms() > 1 and k.num:lead().c.n < 0 then k, c = -k, -c end
        local A = W.sumof(k)
        local T = { k = "sum" }
        if A.k == "sum" then for i, y in ipairs(A) do T[i] = W.signedleaf(y.n.t * E.var(x), y.s) end show(T, c) else show(W.leaf(k * E.var(x)), c) end
        if A.k == "sum" then w.comment("$" .. X .. "$" .. St.word(o, " ausklammern:", " as a common factor:")) show({ k = "prod", W.leaf(E.var(x)), A }, c) end
        if not (k == one) then w.note("{:}\\," .. bracket(k)) end
        return finish(c / k)
      end
      local n, v = left and N[1] or N[2], W.value(left and N[2] or N[1])
      for _ = 1, 30 do
        if n.k == "leaf" then
          if n.t == E.var(x) then return finish(v) end
          fail("nach " .. x .. " lässt sich diese Formel hier nicht umstellen")
        elseif n.k == "sum" then
          local rest, mine = E.new(0), nil
          for _, y in ipairs(n) do if count(y.n, x) > 0 then mine = y else rest = rest + W.value(y.n) * y.s end end
          if not rest:iszero() then
            w.note(signed(-rest))
            v = v - rest
            n = mine.s > 0 and mine.n or { k = "sum", mine }
            show(n, v)
          end
          if mine.s < 0 and mine.n.k == "prod" then n = { k = "prod", W.leaf(-1), table.unpack(mine.n) }
          elseif mine.s < 0 then w.note("\\cdot (-1)") v, n = -v, mine.n show(n, v) end
          if mine.s > 0 then n = mine.n end
        elseif n.k == "prod" then
          local q, mine = one, nil
          for _, y in ipairs(n) do if count(y, x) > 0 then mine = y else q = q * W.value(y) end end
          n = mine
          if not (q == one) then
            local r = q:rational()
            w.note(r and r.d ~= 1 and r.n == 1 and "\\cdot " .. r.d or "{:}\\," .. bracket(q))
            v = v / q
            show(n, v)
          end
        elseif n.k == "quot" then
          if count(n.a, x) > 0 then
            local d = W.value(n.b)
            w.note("\\cdot " .. bracket(d))
            n, v = n.a, v * d
            show(n, v)
          else
            local c, d = W.value(n.a), W.value(n.b)
            if c == one then w.note(o.lang == "en" and "\\text{reciprocal}" or "\\text{Kehrwert}")
            else
              w.note("\\cdot " .. bracket(d))
              local r = W.tex({ k = "prod", dots = true, W.raw(E.tex(v, o), select(2, E.tex(v, o)), v), n.b }, o)
              left = not left
              w.put(left and r .. "=" .. E.tex(c, o) or E.tex(c, o) .. "=" .. r, "{:}\\," .. bracket(v))
            end
            n = n.b
            local top, low = E.new(v.num), E.new(v.den)
            v = c / v
            show(n, v, c == one and #top.num:terms() > 1 and "\\frac{" .. E.tex(low, o) .. "}{" .. E.tex(top, o) .. "}" or nil)
          end
        elseif n.k == "pow" and count(n.a, x) > 0 then
          local e = W.value(n.e)
          local r = e:rational()
          w.note(r and r.n == 2 and r.d == 1 and "\\sqrt{\\phantom{x}}" or r and r.d == 1 and r.n > 0 and "\\sqrt[" .. r.n .. "]{\\phantom{x}}" or "(\\ldots)^{" .. E.tex(1 / e, o) .. "}")
          local old = E.tex(v, o)
          n, v = n.a, v ^ (1 / e)
          show(n, v, r and r.d == 1 and r.n > 1 and E.tex(v, o):find("\\sqrt", 1, true) and "\\sqrt" .. (r.n > 2 and "[" .. r.n .. "]" or "") .. "{" .. old .. "}" or nil)
        elseif n.k == "pow" then
          local base = W.value(n.a)
          w.note(base == E.apply("exp", 1) and "\\ln" or "\\log_{" .. E.tex(base, o) .. "}")
          n, v = n.e, base == E.apply("exp", 1) and E.apply("ln", v) or E.apply("log", base, v)
          show(n, v)
        elseif n.k == "call" and (n.name == "sqrt" or n.name == "cbrt") then
          local m = n.name == "sqrt" and 2 or 3
          w.note("(\\ldots)^{" .. m .. "}")
          n, v = n[1], v ^ m
          show(n, v)
        elseif n.k == "call" and (n.name == "ln" or n.name == "lg" or n.name == "lb" or n.name == "exp") then
          local f = { ln = { "\\mathrm{e}^{\\ldots}", function(t) return E.apply("exp", t) end }, lg = { "10^{\\ldots}", function(t) return E.new(10) ^ t end },
            lb = { "2^{\\ldots}", function(t) return E.new(2) ^ t end }, exp = { "\\ln", function(t) return E.apply("ln", t) end } }
          w.note(f[n.name][1])
          v, n = f[n.name][2](v), n[1]
          show(n, v)
        elseif n.k == "call" and (n.name == "sin" or n.name == "cos" or n.name == "tan") then
          w.note("\\arc" .. n.name)
          v, n = E.apply("a" .. n.name, v), n[1]
          show(n, v)
        else fail("nach " .. x .. " lässt sich diese Formel hier nicht umstellen") end
      end
    end)
    if not ok then fail(err) end
    return rows
  end)
end
return R
