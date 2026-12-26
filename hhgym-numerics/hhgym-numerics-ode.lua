-- hhgym-numerics-ode.lua -- gewoehnliche Differentialgleichungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Gerechnet wird in hhgym-base-ode.lua. Eine Angabe heisst zum Beispiel
--   "heun, f=y-x, from=0, start=1, h=0.5, steps=4"           y' = f(x, y)
--   "leapfrog, f=y, g=-sin(x), start={1,0}, h=0.2, steps=60"  x' = f(x, y), y' = g(x, y)
return function(T)
local K, D, M, B, R, warn = T.K, T.D, T.M, T.B, T.R, T.warn
local O = require("hhgym-base-ode")
local max, min, abs, floor, huge = math.max, math.min, math.abs, math.floor, math.huge
local m_, finite, conv, list, numbers, eq = T.math, T.finite, T.number, T.list, T.numbers, T.eq
local function log10(x) return math.log(x, 10) end
local names = { euler = { "Euler", "Euler" }, heun = { "Heun", "Heun" }, midpoint = { "Mittelpunktregel", "midpoint method" },
  rk4 = { "Runge-Kutta", "Runge-Kutta" }, ["implicit euler"] = { "implizites Euler-Verfahren", "implicit Euler" },
  trapezoidal = { "Trapezregel (implizit)", "trapezoidal rule (implicit)" }, ["adams bashforth"] = { "Adams-Bashforth", "Adams-Bashforth" },
  ["euler cromer"] = { "Euler-Cromer", "Euler-Cromer" }, leapfrog = { "Leapfrog", "leapfrog" } }
local alias = { ["runge kutta"] = "rk4", rk2 = "midpoint", ["crank nicolson"] = "trapezoidal", symplectic = "euler cromer", verlet = "leapfrog" }
local keys = D.set("f;g;from;to;start;h;steps;exact;exact 2;energy;end;name")
local function title(P, C) return names[P.method][C.lang == "de" and 1 or 2] end

------------------------------------------------------------------------
-- Angabe lesen
------------------------------------------------------------------------
function T.isode(spec)
  local p = K.parse(spec)
  if p.map.start == nil then return false end
  for _, it in ipairs(p.order) do if it.v == nil and names[alias[it.k] or it.k] then return true end end
  return false
end
local memo = {}
local function read(spec, what)
  if memo[spec] then return memo[spec] end
  local p = K.parse(spec)
  local m, P = p.map, { method = "euler" }
  for _, it in ipairs(p.order) do
    local w = alias[it.k] or it.k
    if it.v == nil and names[w] then P.method = w
    elseif not keys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end
  end
  P.m, P.info = m, O.methods[P.method]
  local function term(s, z)
    local t, err = M.parse(s or z, "x", "y")
    if not t then warn(err) t = M.parse(z, "x", "y") end
    return t
  end
  if not m.f then warn(what .. ": f=... fehlt, es gilt f=y") end
  P.tf = term(m.f, "y")
  local f = M.compile(P.tf)
  P.f = f
  P.system = m.g ~= nil
  P.x0 = conv(m.from, 0)
  if P.system then
    P.tg = term(m.g, "-x")
    local g = M.compile(P.tg)
    P.g = g
    P.F = function(_, y) return { f(y[1], y[2]), g(y[1], y[2]) } end
    local s = numbers(m.start or "1,0")
    P.y0 = { s[1] or 1, s[2] or 0 }
  else
    P.F = function(x, y) return { f(x, y[1]) } end
    P.y0 = { conv(m.start, 1) }
    if P.info.symplectic then warn(what .. ": " .. P.method .. " braucht ein System aus f und g, es gilt euler") P.method = "euler" P.info = O.methods.euler end
  end
  local to, h, n = m.to and conv(m.to), m.h and conv(m.h), m.steps and T.int(m.steps, 4, 1, 20000)
  if to and h and h ~= 0 then n = max(1, floor((to - P.x0) / h + 0.5)) elseif to then n = n or 4 h = (to - P.x0) / n end
  P.h, P.n = h or 0.5, min(n or 4, 20000)
  if P.h <= 0 then warn(what .. ": die Schrittweite muss positiv sein") P.h = 0.5 end
  P.x1 = P.x0 + P.n * P.h
  P.L, P.status = O.run(P.F, P.method, P.x0, P.y0, P.h, P.n)
  if P.status then warn(what .. ": die Loesung laesst sich nicht bis zum Ende berechnen") end
  function P.solution(x1, x0)                                -- genaue Loesung: Term oder sehr feine Rechnung
    if m.exact and (not P.system or m["exact 2"]) then
      local u, v = M.compile(term(m.exact, "x")), P.system and M.compile(term(m["exact 2"], "x"))
      return function(x) return { u(x), v and v(x) } end
    end
    x1, x0 = x1 or P.x1, x0 or P.x0
    local a = O.reference(P.F, P.x0, P.y0, max(x1, P.x0 + 1e-9))
    local b = x0 < P.x0 - 1e-9 and O.reference(P.F, P.x0, P.y0, x0)
    return function(x) return (b and x < P.x0 and b or a)(x) end
  end
  memo[spec] = P
  return P
end
local function several(m, spec, what)
  local L = { read(spec, what) }
  for _, s in ipairs(list(m.with)) do L[#L + 1] = read(spec .. "," .. s, what) end
  return L
end
local function scalar(P, what)
  if P.system then warn(what .. ": nur fuer y' = f(x, y); Systeme zeichnet \\numPhase") return false end
  return true
end
local function single(P, C)                                  -- Text einer Zeile der Legende
  return title(P, C) .. ", $h=" .. (T.short(P.h, 4, C.lang)) .. "$"
end
local function legendtexts(L, C)
  local same, sameh = true, true
  for _, p in ipairs(L) do same = same and p.method == L[1].method sameh = sameh and p.h == L[1].h end
  local r = {}
  for i, p in ipairs(L) do r[i] = sameh and title(p, C) or same and "$h=" .. (T.short(p.h, 4, C.lang)) .. "$" or single(p, C) end
  return r
end

------------------------------------------------------------------------
-- Richtungsfeld
------------------------------------------------------------------------
local fieldopts = "field step;field length;field arrows"
local function field(C, m, V, u, v)
  local st = max(0.15, R.num(m["field step"], 0.5))
  local len = R.num(m["field length"], 0.7 * st) / 2
  local nx, ny = max(1, floor(V.w / st + 1e-6)), max(1, floor(V.h / st + 1e-6))
  local style = "num field" .. (K.bool(m["field arrows"], false) and ",num field arrow" or "")
  for i = 0, nx do
    for j = 0, ny do
      local x, y = V.x1 + (V.x2 - V.x1) * i / nx, V.y1 + (V.y2 - V.y1) * j / ny
      local a, b = u(x, y), v(x, y)
      if finite(a) and finite(b) then
        a, b = a * V.sx, b * V.sy
        local l = math.sqrt(a * a + b * b)
        local p = V:p(x, y)
        if l > 1e-12 then
          a, b = a / l * len, b / l * len
          C.o:line(style, { p[1] - a, p[2] - b }, { p[1] + a, p[2] + b })
        elseif K.bool(m["field arrows"], false) then C.o:node("num field zero", p) end
      end
    end
  end
end
local function exactcurve(C, V, S, style, x1, x2)
  local Q = {}
  for i = 0, 300 do
    local x = x1 + (x2 - x1) * i / 300
    local y = S(x)
    Q[#Q + 1] = { x, y and y[1] or 0 / 0 }
  end
  T.curve(C, V, style, Q)
end
T.known.numField = T.look .. ";through;time;isoclines;" .. fieldopts
T.cmd.numField = function(_, m, C, a)
  local o = C.o
  local P = read(a[1], "numField")
  local V = T.frame(C, setmetatable({ range = m.range or "-3:3" }, { __index = m }), -3, 3, {}, { w = 6, square = true })
  T.clip(C, V, function()
    if P.system then field(C, m, V, P.f, P.g) else field(C, m, V, function() return 1 end, P.f) end
    if m.isoclines then                                      -- Stellen gleicher Steigung
      if P.system then warn("numField: isoclines gibt es nur fuer y' = f(x, y)")
      else
        for _, c in ipairs(numbers(m.isoclines == true and "0" or m.isoclines)) do
          for _, l in ipairs(D.contour(function(x, y) local v = P.f(x, y) return finite(v) and v - c or 1e300 end, V.x1, V.x2, V.y1, V.y2, 80, 80)) do T.curve(C, V, "num isocline", l, l.closed) end
        end
      end
    end
  end)
  for i, p in ipairs(R.points(m.through, conv)) do           -- Loesungen durch Punkte
    o:stage(i + 1)
    local style, mark = "num solution curve", "num point"
    local x, y = p[1], p[2] or 0
    T.clip(C, V, function()
      for _, dir in ipairs { -1, 1 } do
        local Q = {}
        if P.system then
          local far = R.num(m.time, 20)
          local X, Y = T.N.dopri(P.F, 0, { x, y }, dir * far, { rtol = 1e-7, atol = 1e-9, hmax = 0.05, maxsteps = 4000,
            stop = function(_, q) return not (V:inside(q[1], q[2], 0.5)) end })
          for k = 1, #X do Q[k] = { Y[k][1], Y[k][2] } end
        else
          local to = dir > 0 and V.x2 or V.x1
          local dy = 0.2 * (V.y2 - V.y1)
          if (to - x) * dir > 0 then
            local X, Y = T.N.dopri(P.F, x, { y }, to, { rtol = 1e-7, atol = 1e-9, hmax = (V.x2 - V.x1) / 200, maxsteps = 4000,
              stop = function(_, q) return not (q[1] > V.y1 - dy and q[1] < V.y2 + dy) end })
            for k = 1, #X do Q[k] = { X[k], Y[k][1] } end
          end
        end
        T.curve(C, V, style, Q)
      end
    end)
    if V:inside(x, y) then o:node(mark, V:p(x, y)) o:coordinate(C.name .. "-" .. i, V:p(x, y)) end
  end
end

------------------------------------------------------------------------
-- Naeherung und genaue Loesung
------------------------------------------------------------------------
T.known.numOde = T.look .. ";field;exact;points;labels;stages;with;names;legend;pos;dist;digits;statement;" .. fieldopts
T.cmd.numOde = function(_, m, C, a)
  local o = C.o
  local L = several(m, a[1], "numOde")
  local P = L[1]
  if not scalar(P, "numOde") then return end
  local ys, x1, x2 = {}, huge, -huge
  for _, p in ipairs(L) do
    x1, x2 = min(x1, p.x0), max(x2, p.x1)
    for _, e in ipairs(p.L) do ys[#ys + 1] = e.y[1] end
  end
  local exact = K.bool(m.exact, true)
  local pad = 0.06 * (x2 - x1)
  if x1 ~= 0 then x1 = x1 - pad end
  x2 = x2 + pad
  local S = exact and P.solution(x2)
  if S then
    local lo, hi = huge, -huge
    for _, y in ipairs(ys) do lo, hi = min(lo, y), max(hi, y) end
    local c = 1.5 * max(hi - lo, 1e-6)
    for i = 0, 60 do local y = S(P.x0 + (P.x1 - P.x0) * i / 60) if y and y[1] > lo - c and y[1] < hi + c then ys[#ys + 1] = y[1] end end
  end
  local place = T.places(m)
  local V = T.frame(C, m, x1, x2, ys)
  local n = 1
  T.clip(C, V, function()
    if K.bool(m.field, false) then field(C, m, V, function() return 1 end, P.f) end
    if S then exactcurve(C, V, S, "num solution curve", max(P.x0, V.x1), V.x2) end
    for i, p in ipairs(L) do
      local style, mark = "num line", "num iterate"
      if #L > 1 then style, mark = T.comparestyle(i) end
      for k = 2, #p.L do
        o:stage(#L > 1 and i + 1 or k)
        n = max(n, #L > 1 and i + 1 or k)
        o:line(style, V:p(p.L[k - 1].x, p.L[k - 1].y[1]), V:p(p.L[k].x, p.L[k].y[1]))
      end
    end
  end)
  -- Zwischensteigungen eines Schritts
  local k = m.stages and T.int(m.stages == true and "1" or m.stages, 1, 0, #P.L - 1) or 0
  if k > 0 then
    local e, x0 = P.L[k + 1], P.L[k].x
    for j, q in ipairs(e.k) do
      o:stage(k + 1)
      local dx = 0.22 * P.h
      if V:inside(q.x, q.y[1]) then
        T.clip(C, V, function() o:line("num slope", V:p(q.x - dx, q.y[1] - dx * q.d[1]), V:p(q.x + dx, q.y[1] + dx * q.d[1])) end)
        o:node("num slope point", V:p(q.x, q.y[1]))
        T.placed(C, "num slope label", V:p(q.x, q.y[1]), place("k" .. j), j == 3 and "above left" or "below right", 0.1, "$k_{" .. j .. "}$")
      end
    end
  end
  local marks = K.bool(m.points, P.n <= 40)
  for i, p in ipairs(L) do
    local _, mark = T.comparestyle(i)
    if #L == 1 then mark = "num iterate" end
    for j, e in ipairs(p.L) do
      o:stage(#L > 1 and i + 1 or max(1, j))
      if marks and V:inside(e.x, e.y[1]) then
        o:node(mark, V:p(e.x, e.y[1]))
        if #L == 1 then
          o:coordinate(C.name .. "-" .. j - 1, V:p(e.x, e.y[1]))
          if K.bool(m.labels, false) then T.placed(C, "num iterate label", V:p(e.x, e.y[1]), place("P" .. j - 1), j == 1 and "below right" or "above left", 0.1, "$P_{" .. j - 1 .. "}$") end
        end
      end
    end
  end
  local rows = {}
  for i, s in ipairs(legendtexts(L, C)) do
    local st, mk = T.comparestyle(i)
    rows[i] = { #L > 1 and st or "num line", s, marks and (#L > 1 and mk or "num iterate") or nil, stage = #L > 1 and i + 1 or 1 }
  end
  if S then rows[#rows + 1] = { "num solution curve", T.say(C, "genaue Lösung", "exact solution") } end
  T.legends(C, V, m, rows, #L > 1)
  if K.bool(m.statement, false) then
    local d, low = T.int(m.digits, 4, 0, 12), V.low
    for i, p in ipairs(L) do
      local e = p.L[#p.L]
      T.sentence(C, low, n, (#L > 1 and title(p, C):gsub("^%l", string.upper) .. ": " or "") .. "$y(" .. (T.short(e.x, d, C.lang)) .. ")\\approx " .. (T.short(e.y[1], d, C.lang)) .. "$")
      low = low - 0.5
    end
    local e = P.L[#P.L]
    local y = S and S(e.x)
    if y then
      local s, z = T.short(floor(y[1] * 1e9 + 0.5) / 1e9, d, C.lang)
      T.sentence(C, low, n + 1, T.say(C, "Genau: ", "Exact: ") .. "$y(" .. (T.short(e.x, d, C.lang)) .. ")" .. eq(z and m.exact ~= nil) .. s .. "$")
    end
  end
end

------------------------------------------------------------------------
-- Tabelle und Rechenweg
------------------------------------------------------------------------
T.known.numOdeTable = "columns;digits;blank;gaps;seed;row height;statement"
T.cmd.numOdeTable = function(_, m, C, a)
  local P = read(a[1], "numOdeTable")
  if #P.L > 61 then warn("numOdeTable: hoechstens 60 Schritte") return end
  local d = T.int(m.digits, 4, 0, 12)
  local st = #(P.L[2] and P.L[2].k or {})
  if P.method == "adams bashforth" then st = 1 end
  local default = P.system and "n,t,x,y" or "n,x,y" .. (st == 1 and ",k1" or st == 2 and ",k1,k2" or st == 4 and ",k1,k2,k3,k4" or "")
  local cols = list(m.columns or default)
  local head = { n = "$n$", x = "$x_n$", y = "$y_n$", t = "$t_n$", exact = P.system and "$x(t_n)$" or "$y(x_n)$", ["exact 2"] = "$y(t_n)$", error = T.say(C, "Fehler", "error"), energy = "$E$",
    k1 = "$k_1$", k2 = "$k_2$", k3 = "$k_3$", k4 = "$k_4$" }
  local S
  local H, rows = {}, {}
  for i = #cols, 1, -1 do if not head[cols[i]] then warn("numOdeTable: Spalte '" .. cols[i] .. "' gibt es nicht") table.remove(cols, i) end end
  for i, c in ipairs(cols) do H[i] = head[c] if c == "exact" or c == "error" or c == "exact 2" then S = S or P.solution() end end
  local E = P.m.energy and M.compile((M.parse(P.m.energy, "x", "y")) or P.tf)
  for i, e in ipairs(P.L) do
    rows[i] = {}
    local z = S and S(e.x)
    for j, c in ipairs(cols) do
      local v
      if c == "n" then rows[i][j] = m_(i - 1)
      else
        if c == "x" then v = P.system and e.y[1] or e.x elseif c == "t" then v = e.x elseif c == "y" then v = P.system and e.y[2] or e.y[1]
        elseif c == "exact" then v = z and z[1] elseif c == "exact 2" then v = z and z[2]
        elseif c == "error" then v = z and abs(z[1] - e.y[1])
        elseif c == "energy" then v = E and E(e.y[1], e.y[2] or 0)
        else
          local q = P.L[i + 1] and P.L[i + 1].k[tonumber(c:sub(2))]
          if q and not P.system then v = q.d[1] end
        end
        if not v then rows[i][j] = ""
        elseif c == "error" then rows[i][j] = m_(T.errtex(v, C.lang, 1e-9))
        elseif c == "x" and not P.system or c == "t" then rows[i][j] = m_((T.short(v, 6, C.lang)))
        else rows[i][j] = m_(T.fixed(v, d, C.lang)) end
      end
    end
  end
  local _, low = T.table(C, m, H, rows, function(i, j) return cols[j] == "n" or cols[j] == "t" or cols[j] == "x" and not P.system or i == 1 and (cols[j] == "y" or cols[j] == "x") end)
  if K.bool(m.statement, false) and not P.system then
    local e = P.L[#P.L]
    T.sentence(C, low, #rows + 1, "$y(" .. (T.short(e.x, d, C.lang)) .. ")\\approx " .. (T.short(e.y[1], d, C.lang)) .. "$")
  end
end
-- Formel eines Verfahrens; Zeilen { links, rechts }
local formulas = {
  euler = { { "y_{n+1}", "y_n+h\\cdot f(x_n,y_n)" } },
  heun = { { "k_1", "f(x_n,y_n)" }, { "k_2", "f(x_n+h,\\;y_n+h\\,k_1)" }, { "y_{n+1}", "y_n+\\frac{h}{2}\\,(k_1+k_2)" } },
  midpoint = { { "k_1", "f(x_n,y_n)" }, { "k_2", "f\\!\\left(x_n+\\frac{h}{2},\\;y_n+\\frac{h}{2}\\,k_1\\right)" }, { "y_{n+1}", "y_n+h\\,k_2" } },
  rk4 = { { "k_1", "f(x_n,y_n)" }, { "k_2", "f\\!\\left(x_n+\\frac{h}{2},\\;y_n+\\frac{h}{2}\\,k_1\\right)" }, { "k_3", "f\\!\\left(x_n+\\frac{h}{2},\\;y_n+\\frac{h}{2}\\,k_2\\right)" },
    { "k_4", "f(x_n+h,\\;y_n+h\\,k_3)" }, { "y_{n+1}", "y_n+\\frac{h}{6}\\,(k_1+2k_2+2k_3+k_4)" } },
  ["implicit euler"] = { { "y_{n+1}", "y_n+h\\cdot f(x_{n+1},y_{n+1})" } },
  trapezoidal = { { "y_{n+1}", "y_n+\\frac{h}{2}\\left(f(x_n,y_n)+f(x_{n+1},y_{n+1})\\right)" } },
  ["adams bashforth"] = { { "y_{n+1}", "y_n+\\frac{h}{2}\\left(3f(x_n,y_n)-f(x_{n-1},y_{n-1})\\right)" } },
  ["euler cromer"] = { { "y_{n+1}", "y_n+h\\cdot g(x_n,y_n)" }, { "x_{n+1}", "x_n+h\\cdot f(x_n,y_{n+1})" } },
  leapfrog = { { "y_{n+1/2}", "y_n+\\frac{h}{2}\\,g(x_n,y_n)" }, { "x_{n+1}", "x_n+h\\cdot f(x_n,y_{n+1/2})" }, { "y_{n+1}", "y_{n+1/2}+\\frac{h}{2}\\,g(x_{n+1},y_{n+1/2})" } },
}
T.textknown.numOdeFormula = ""
T.texts.numOdeFormula = function(a)
  local name
  for _, it in ipairs(K.parse(a[1]).order) do if it.v == nil then name = alias[it.k] or it.k end end
  local L = formulas[name or "euler"]
  if not L then warn("numOdeFormula: Verfahren '" .. name .. "' gibt es nicht") return "" end
  local out = {}
  for i, l in ipairs(L) do out[i] = l[1] .. "&=" .. l[2] end
  return "\\ensuremath{\\begin{aligned}" .. table.concat(out, "\\\\[\\numlineskip]") .. "\\end{aligned}}"
end
T.textknown.numOdeSteps = "digits;blank;gaps;seed;step;highlight"
T.texts.numOdeSteps = function(a, m, C)
  local P = read(a[1], "numOdeSteps")
  if P.system then warn("numOdeSteps: nur fuer y' = f(x, y)") return "" end
  local d, L, count = T.int(m.digits, 4, 0, 12), {}, 0
  local function n(v) return (T.short(v, d, C.lang)) end
  local function p(v) return T.par(v, d, C.lang) end
  local function ask(v) count = count + 1 local s, e = T.short(v, d, C.lang) return eq(e), { count, s } end
  local function at(q) return "f(" .. n(q.x) .. (C.lang == "en" and "," or "\\,|\\,") .. n(q.y[1]) .. ")" end
  for i = 1, min(#P.L - 1, 12) do
    local e, z = P.L[i], P.L[i + 1]
    local y1, k = "y_{" .. i .. "}", z.k
    local e1, g1
    if P.method == "euler" then
      e1, g1 = ask(z.y[1])
      L[#L + 1] = { y1, "=" .. n(e.y[1]) .. "+" .. n(P.h) .. "\\cdot " .. at(k[1]) .. "=" .. n(e.y[1]) .. "+" .. n(P.h) .. "\\cdot " .. p(k[1].d[1]) .. e1, g1 }
    elseif P.info.implicit then
      e1, g1 = ask(z.y[1])
      local u = n(P.x0 + i * P.h)
      local s = "f(" .. u .. (C.lang == "en" and "," or "\\,|\\,") .. y1 .. ")"
      L[#L + 1] = { y1, "=" .. n(e.y[1]) .. "+" .. (P.method == "trapezoidal" and "\\frac{" .. n(P.h) .. "}{2}\\left(" .. n(k[1].d[1]) .. "+" .. s .. "\\right)" or n(P.h) .. "\\cdot " .. s)
        .. "\\quad\\Rightarrow\\quad " .. y1 .. e1, g1 }
    else
      local multi = P.method == "adams bashforth" and i > 1
      for j, q in ipairs(k) do
        if not multi then
          e1, g1 = ask(q.d[1])
          L[#L + 1] = { "k_" .. j, "=" .. at(q) .. e1, g1 }
        end
      end
      e1, g1 = ask(z.y[1])
      local c
      if multi then c = "+\\frac{" .. n(P.h) .. "}{2}\\left(3\\cdot " .. p(k[1].d[1]) .. "-" .. p(k[2].d[1]) .. "\\right)"
      elseif P.method == "midpoint" then c = "+" .. n(P.h) .. "\\cdot " .. p(k[2].d[1])
      elseif P.method == "rk4" then c = "+\\frac{" .. n(P.h) .. "}{6}\\left(" .. n(k[1].d[1]) .. "+2\\cdot " .. p(k[2].d[1]) .. "+2\\cdot " .. p(k[3].d[1]) .. "+" .. p(k[4].d[1]) .. "\\right)"
      else c = "+\\frac{" .. n(P.h) .. "}{2}\\left(" .. n(k[1].d[1]) .. "+" .. p(k[2].d[1]) .. "\\right)" end
      L[#L + 1] = { y1, "=" .. n(e.y[1]) .. c .. e1, g1 }
    end
  end
  return T.lines(m, L, count)
end

------------------------------------------------------------------------
-- Verfahren und Schrittweiten vergleichen
------------------------------------------------------------------------
local function errors(a, m, C, what)
  local L, H = {}, numbers(a[3])
  local base = read(a[2], what)
  local S = base.solution()(base.x1)
  local nm = list(m.names)
  for i, s in ipairs(list(a[1])) do
    local l = { E = {} }
    for j, h in ipairs(H) do
      local P = read(a[2] .. "," .. s .. ",to=" .. ("%.15g"):format(base.x1) .. ",h=" .. ("%.15g"):format(h), what)
      l.P = P
      local e = P.L[#P.L]
      l.E[j] = { v = e.y[1], e = P.status and huge or abs(e.y[1] - S[1]) }
    end
    l.name = nm[i] or l.P and title(l.P, C)
    L[i] = l
  end
  if #L == 0 or #H == 0 then warn(what .. ": Verfahren und Schrittweiten angeben") return nil end
  return L, H, base
end
T.known.numOdeCompare = "show;digits;names;blank;gaps;seed;row height"
T.cmd.numOdeCompare = function(_, m, C, a)
  local L, H = errors(a, m, C, "numOdeCompare")
  if not L then return end
  local show = m.show or "error"
  if show ~= "error" and show ~= "value" then warn("numOdeCompare: show kennt error und value") show = "error" end
  local head, rows, d = { "$h$" }, {}, T.int(m.digits, 6, 0, 14)
  for i, l in ipairs(L) do head[i + 1] = l.name end
  for j, h in ipairs(H) do
    rows[j] = { m_((T.short(h, 6, C.lang))) }
    for i, l in ipairs(L) do
      local e = l.E[j]
      rows[j][i + 1] = e.e == huge and "--" or m_(show == "value" and T.fixed(e.v, d, C.lang) or T.errtex(e.e, C.lang))
    end
  end
  T.table(C, m, head, rows, function(_, c) return c == 1 end)
end
T.known.numOdeComparePlot = "names;width;height;smallest;grid;labels"
T.cmd.numOdeComparePlot = function(_, m, C, a)
  local L, H = errors(a, m, C, "numOdeComparePlot")
  if not L then return end
  local hi, lo, least, x1, x2 = -99, 0, -T.int(m.smallest, 14, 1, 20), huge, -huge
  local X = {}
  for _, h in ipairs(H) do
    x1, x2 = min(x1, log10(h)), max(x2, log10(h))
    X[#X + 1] = { log10(h), (T.short(h, 5, C.lang)) }
  end
  if x1 == x2 then x2 = x1 + 1 end
  for _, l in ipairs(L) do
    l.pts = {}
    for j, h in ipairs(H) do
      local e = l.E[j].e
      if e > 0 and e < 1e8 then l.pts[#l.pts + 1] = { log10(h), log10(e) } hi, lo = max(hi, log10(e)), min(lo, log10(e)) end
    end
    table.sort(l.pts, function(u, v) return u[1] > v[1] end)
  end
  T.errorplot(C, m, L, { hi = hi, lo = max(lo, least), least = least, x1 = x1, x2 = x2, ticks = X, xname = "$h$", yname = T.say(C, "Fehler", "error") })
end

------------------------------------------------------------------------
-- Systeme: Phasenbild, Verlauf, Energie
------------------------------------------------------------------------
local function systems(m, spec, what)
  local L = several(m, spec, what)
  if L[1].system then return L end
  warn(what .. ": ein System braucht f und g")
end
T.known.numPhase = T.look .. ";field;exact;points;with;names;legend;x label;y label;" .. fieldopts
T.cmd.numPhase = function(_, m, C, a)
  local L = systems(m, a[1], "numPhase")
  if not L then return end
  local P, o = L[1], C.o
  local x1, x2, ys = huge, -huge, {}
  local S = K.bool(m.exact, true) and P.solution()
  local Z = {}
  if S then for i = 0, 800 do local y = S(P.x0 + (P.x1 - P.x0) * i / 800) if y then Z[#Z + 1] = y end end end
  for _, p in ipairs(L) do for _, e in ipairs(p.L) do x1, x2 = min(x1, e.y[1]), max(x2, e.y[1]) ys[#ys + 1] = e.y[2] end end
  for _, y in ipairs(Z) do x1, x2 = min(x1, y[1]), max(x2, y[1]) ys[#ys + 1] = y[2] end
  local pad = 0.08 * max(x2 - x1, 1e-6)
  if x1 > 0 and x1 < 0.6 * (x2 - x1) then x1 = 0 else x1 = x1 - pad end
  local V = T.frame(C, m, x1, x2 + pad, ys, { w = 6, square = true, xname = m["x label"], yname = m["y label"] })
  local marks = K.bool(m.points, P.n <= 40)
  T.clip(C, V, function()
    if K.bool(m.field, false) then field(C, setmetatable({ ["field arrows"] = m["field arrows"] or "true" }, { __index = m }), V, P.f, P.g) end
    T.curve(C, V, "num solution curve", Z)
    for i, p in ipairs(L) do
      local style = #L > 1 and (T.comparestyle(i)) or "num line"
      o:stage(i + 1)
      local Q = {}
      for k, e in ipairs(p.L) do Q[k] = { e.y[1], e.y[2] } end
      T.curve(C, V, style, Q)
    end
  end)
  local rows = {}
  for i, s in ipairs(legendtexts(L, C)) do
    local st, mk = T.comparestyle(i)
    if #L == 1 then st, mk = "num line", "num iterate" end
    o:stage(i + 1)
    if marks then for _, e in ipairs(L[i].L) do if V:inside(e.y[1], e.y[2]) then o:node(mk, V:p(e.y[1], e.y[2])) end end end
    rows[i] = { st, s, marks and mk or nil, stage = i + 1 }
  end
  if S then rows[#rows + 1] = { "num solution curve", T.say(C, "genaue Lösung", "exact solution") } end
  o:stage(1)
  if V:inside(P.y0[1], P.y0[2]) then o:node("num point", V:p(P.y0[1], P.y0[2])) o:coordinate(C.name .. "-start", V:p(P.y0[1], P.y0[2])) end
  T.legends(C, V, m, rows, #L > 1)
end
-- x und y ueber der Zeit
T.known.numPhaseTime = T.look .. ";show;exact;points;names;legend;y label"
T.cmd.numPhaseTime = function(_, m, C, a)
  local L = systems(m, a[1], "numPhaseTime")
  if not L then return end
  local P, show = L[1], m.show or "both"
  if show ~= "x" and show ~= "y" and show ~= "both" then warn("numPhaseTime: show kennt x, y und both") show = "both" end
  local S, ys, which = K.bool(m.exact, false) and P.solution(), {}, show == "both" and { 1, 2 } or show == "x" and { 1 } or { 2 }
  for _, c in ipairs(which) do for _, e in ipairs(P.L) do ys[#ys + 1] = e.y[c] end end
  local V = T.frame(C, m, P.x0, P.x1, ys, { zero = true, xname = "$t$", yname = m["y label"] or " " })
  local rows = {}
  T.clip(C, V, function()
    for _, c in ipairs(which) do
      local Q = {}
      for i, e in ipairs(P.L) do Q[i] = { e.x, e.y[c] } end
      C.o:stage(c + 1)
      T.curve(C, V, (T.comparestyle(c)), Q)
      if S then
        Q = {}
        for i = 0, 400 do local x = P.x0 + (P.x1 - P.x0) * i / 400 local y = S(x) Q[i + 1] = { x, y and y[c] or 0 / 0 } end
        C.o:stage(1)
        T.curve(C, V, "num solution curve", Q)
      end
    end
  end)
  for _, c in ipairs(which) do
    local st, mk = T.comparestyle(c)
    if K.bool(m.points, false) then C.o:stage(c + 1) for _, e in ipairs(P.L) do C.o:node(mk, V:p(e.x, e.y[c])) end end
    rows[#rows + 1] = { st, c == 1 and "$x(t)$" or "$y(t)$", stage = c + 1 }
  end
  if S then rows[#rows + 1] = { "num solution curve", T.say(C, "genaue Lösung", "exact solution") } end
  T.legends(C, V, m, rows, true)
end
-- Energie ueber der Zeit fuer mehrere Verfahren
T.known.numEnergy = T.look .. ";with;names;legend;y label"
T.cmd.numEnergy = function(_, m, C, a)
  local L = systems(m, a[1], "numEnergy")
  if not L then return end
  local P = L[1]
  local t, err = M.parse(P.m.energy or "x^2/2+y^2/2", "x", "y")
  if not P.m.energy or not t then warn(err or "numEnergy: energy=... fehlt, es gilt x^2/2+y^2/2") t = t or M.parse("x^2/2+y^2/2", "x", "y") end
  local E = M.compile(t)
  local e0 = E(P.y0[1], P.y0[2])
  local ys, x2 = { e0 }, P.x1
  for _, p in ipairs(L) do x2 = max(x2, p.x1) for _, e in ipairs(p.L) do ys[#ys + 1] = E(e.y[1], e.y[2]) end end
  local V = T.frame(C, m, P.x0, x2, ys, { zero = true, xname = "$t$", yname = m["y label"] or "$E$" })
  local rows = {}
  T.clip(C, V, function()
    C.o:line("num energy level", V:p(P.x0, e0), V:p(x2, e0))
    for i, p in ipairs(L) do
      local Q = {}
      for k, e in ipairs(p.L) do Q[k] = { e.x, E(e.y[1], e.y[2]) } end
      C.o:stage(i + 1)
      T.curve(C, V, (T.comparestyle(i)), Q)
    end
  end)
  for i, s in ipairs(legendtexts(L, C)) do rows[i] = { (T.comparestyle(i)), s, stage = i + 1 } end
  rows[#rows + 1] = { "num energy level", T.say(C, "genau", "exact") }
  T.legends(C, V, m, rows, true)
end

------------------------------------------------------------------------
-- automatische Schrittweite
------------------------------------------------------------------------
T.known.numOdeAdaptive = T.look .. ";tolerance;first;exact;rejected;sizes;sizes height;digits;statement"
T.cmd.numOdeAdaptive = function(_, m, C, a)
  local P = read(a[1], "numOdeAdaptive")
  if not scalar(P, "numOdeAdaptive") then return end
  local o, tol = C.o, abs(conv(m.tolerance, 0.01))
  if tol == 0 then tol = 0.01 end
  local L, Z, bad = O.adaptive(P.F, P.x0, P.y0, P.x1, { tol = tol, h = m.first and conv(m.first) or P.h })
  if bad then warn("numOdeAdaptive: die Schrittweite wird zu klein") end
  if #L > 400 then warn("numOdeAdaptive: zu viele Schritte, groessere tolerance angeben") return end
  local S = K.bool(m.exact, true) and P.solution()
  local ys = {}
  for i, e in ipairs(L) do ys[i] = e.y[1] end
  if S then for i = 0, 100 do local y = S(P.x0 + (P.x1 - P.x0) * i / 100) ys[#ys + 1] = y and y[1] end end
  local V = T.frame(C, m, P.x0, P.x1, ys)
  T.clip(C, V, function()
    if S then exactcurve(C, V, S, "num solution curve", P.x0, P.x1) end
    for i = 2, #L do o:stage(i) o:line("num line", V:p(L[i - 1].x, L[i - 1].y[1]), V:p(L[i].x, L[i].y[1])) end
  end)
  if K.bool(m.rejected, true) then
    for _, r in ipairs(Z) do
      o:stage(r.after + 1)
      if V:inside(r.x + r.h, r.y[1]) then o:node("num rejected", V:p(r.x + r.h, r.y[1])) end
    end
  end
  for i, e in ipairs(L) do o:stage(i) if V:inside(e.x, e.y[1]) then o:node("num iterate", V:p(e.x, e.y[1])) end end
  local low = V.low
  if K.bool(m.sizes, true) then                              -- darunter die Schrittweiten
    local top, h = 0, max(0.5, R.num(m["sizes height"], 1.5))
    for i = 2, #L do top = max(top, L[i].h) end
    local Y = low - h - 0.55
    local W = T.view(V.x1, V.x2, 0, top * 1.1, 0, Y, V.w, h)
    o:stage(1)
    T.axes(C, W, { xticks = m.ticks, yname = "$h$" })
    T.clip(C, W, function()
      for i = 2, #L do
        o:stage(i)
        local p, q = W:p(L[i - 1].x, 0), W:p(L[i].x, L[i].h)
        o:rect("num step size", p[1], p[2], q[1], q[2])
      end
    end)
    low = Y - 0.45
  end
  if K.bool(m.statement, false) then
    local e = L[#L]
    local d = T.int(m.digits, 4, 0, 12)
    T.sentence(C, low, #L + 1, (T.say(C, "%d Schritte, %d Versuche verworfen, $y(%s)\\approx %s$", "%d steps, %d attempts rejected, $y(%s)\\approx %s$")):format(#L - 1, #Z, (T.short(e.x, d, C.lang)), (T.short(e.y[1], d, C.lang))))
  end
end

------------------------------------------------------------------------
-- Stabilitaetsgebiete
------------------------------------------------------------------------
T.known.numStability = T.look .. ";names;legend;fill;values"
T.cmd.numStability = function(_, m, C, a)
  local L = {}
  for _, s in ipairs(list(a[1])) do
    local w = alias[s] or s
    if names[w] and O.gain(w, 0, 0) then L[#L + 1] = w else warn("numStability: kein Stabilitaetsgebiet fuer '" .. s .. "'") end
  end
  if #L == 0 then return end
  local o = C.o
  local far = false
  for _, w in ipairs(L) do if O.methods[w].implicit then far = true end end
  local V = T.frame(C, setmetatable({ range = m.range or "-3:3", domain = m.domain or (far and "-4:3" or "-4:1.5") }, { __index = m }), -4, 1, {},
    { w = 6, square = true, defer = true, xname = "$\\mathrm{Re}\\,z$", yname = "$\\mathrm{Im}\\,z$" })
  local rows = {}
  T.clip(C, V, function()
    for i, w in ipairs(L) do
      o:stage(i + 1)
      local function g(x, y) return 1 - min(1e3, O.gain(w, x, y) or 1e3) end
      if K.bool(m.fill, #L == 1) then                         -- Gebiet mit |R| <= 1 in Zeilen fuellen
        local nx, ny = 160, 120
        for j = 0, ny - 1 do
          local y, from = V.y1 + (V.y2 - V.y1) * (j + 0.5) / ny, nil
          for k = 0, nx do
            local ok = k < nx and g(V.x1 + (V.x2 - V.x1) * (k + 0.5) / nx, y) >= 0
            if ok and not from then from = k elseif not ok and from then
              local p, q = V:p(V.x1 + (V.x2 - V.x1) * from / nx, V.y1 + (V.y2 - V.y1) * j / ny), V:p(V.x1 + (V.x2 - V.x1) * k / nx, V.y1 + (V.y2 - V.y1) * (j + 1) / ny)
              o:rect("num stable area", p[1], p[2], q[1], q[2] + 0.01)
              from = nil
            end
          end
        end
      end
      local st = #L > 1 and (T.comparestyle(i)) or "num stable border"
      for _, l in ipairs(D.contour(g, V.x1, V.x2, V.y1, V.y2, 140, 140)) do T.curve(C, V, st, l, l.closed) end
      rows[i] = { st, names[w][C.lang == "de" and 1 or 2], stage = i + 1 }
    end
  end)
  V.axes()
  for _, p in ipairs(R.points(m.values, conv)) do o:stage(#L + 2) if V:inside(p[1], p[2] or 0) then o:node("num point", V:p(p[1], p[2] or 0)) end end
  T.legends(C, V, m, rows, #L > 1)
end

------------------------------------------------------------------------
-- Randwertaufgabe y'' = f(x, y) mit dem Schiessverfahren
------------------------------------------------------------------------
local skeys = D.set("f;from;to;start;end;slopes;steps")
local smemo = {}
local function shooting(spec, what)
  if smemo[spec] then return smemo[spec] end
  local p = K.parse(spec)
  for _, it in ipairs(p.order) do if not skeys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end end
  local s, P = p.map, {}
  local t, err = M.parse(s.f or "-y", "x", "y")
  if not s.f or not t then warn(err or what .. ": f=... fehlt, es gilt f=-y") t = t or M.parse("-y", "x", "y") end
  local f = M.compile(t)
  P.F = function(x, y) return { y[2], f(x, y[1]) } end
  P.a, P.b, P.ya, P.yb = conv(s.from, 0), conv(s.to, 1), conv(s.start, 0), conv(s["end"], 1)
  if P.b <= P.a then warn(what .. ": to muss groesser als from sein") P.b = P.a + 1 end
  local q = (P.yb - P.ya) / (P.b - P.a)
  local g = numbers(s.slopes)
  P.L, P.s = O.shoot(P.F, P.a, P.b, P.ya, P.yb, g[1] or q, g[2] or (g[1] or q) + 1, T.int(s.steps, 8, 2, 30))
  if not finite(P.L[#P.L].y) then warn(what .. ": eine Loesung laesst sich nicht bis zum Rand berechnen") end
  smemo[spec] = P
  return P
end
T.known.numShooting = T.look .. ";names;legend;digits;statement"
T.cmd.numShooting = function(_, m, C, a)
  local P, o = shooting(a[1], "numShooting"), C.o
  local Q, ys = {}, { P.ya, P.yb }
  for i, l in ipairs(P.L) do
    local S = O.reference(P.F, P.a, { P.ya, l.s }, P.b)
    Q[i] = {}
    for k = 0, 200 do local x = P.a + (P.b - P.a) * k / 200 local y = S(x) Q[i][k + 1] = { x, y and y[1] or 0 / 0 } ys[#ys + 1] = y and y[1] end
  end
  local e = 0.05 * (P.b - P.a)
  local V = T.frame(C, m, P.a == 0 and 0 or P.a - e, P.b + e, ys)
  local rows, d = {}, T.int(m.digits, 4, 0, 12)
  T.clip(C, V, function()
    o:line("num boundary", V:p(P.b, V.y1), V:p(P.b, V.y2))
    for i, q in ipairs(Q) do
      o:stage(i + 1)
      local last = i == #Q
      local st = last and "num solution curve" or (T.comparestyle((i - 1) % 5 + 1))
      T.curve(C, V, st, q)
      rows[i] = { st, "$s_{" .. i .. "}" .. eq(select(2, T.short(P.L[i].s, d, C.lang))) .. (T.short(P.L[i].s, d, C.lang)) .. "$", stage = i + 1 }
    end
  end)
  o:stage(1)
  for i, p in ipairs { { P.a, P.ya }, { P.b, P.yb } } do if V:inside(p[1], p[2]) then o:node("num target", V:p(p[1], p[2])) o:coordinate(C.name .. (i == 1 and "-start" or "-end"), V:p(p[1], p[2])) end end
  T.legends(C, V, m, rows, true)
  if K.bool(m.statement, false) then T.sentence(C, V.low, #Q + 1, T.say(C, "Anfangssteigung: $", "Initial slope: $") .. "s\\approx " .. (T.short(P.s, d, C.lang)) .. "$") end
end
T.known.numShootingTable = "digits;blank;gaps;seed;row height"
T.cmd.numShootingTable = function(_, m, C, a)
  local P, d, rows = shooting(a[1], "numShootingTable"), T.int(m.digits, 6, 0, 12), {}
  for i, l in ipairs(P.L) do
    local e = abs(l.y - P.yb)
    rows[i] = { m_(i), m_(T.fixed(l.s, d, C.lang)), m_(T.fixed(l.y, d, C.lang)), m_(T.errtex(e, C.lang, 1e-9)) }
  end
  T.table(C, m, { "$i$", T.say(C, "Steigung $s_i$", "slope $s_i$"), T.say(C, "erreichter Wert", "value reached"), T.say(C, "Abweichung", "deviation") }, rows, function(i, c) return c == 1 or c == 2 and i <= 2 end)
end

------------------------------------------------------------------------
-- einzelne Werte
------------------------------------------------------------------------
function T.odequantity(spec, what)
  local P = read(spec, "numValue")
  local name, n = K.trim(what):match("^([%a ]-)%s*(%d*)$")
  local e = P.L[(tonumber(n) or #P.L - 1) + 1]
  if not e then warn("numValue: Schritt " .. n .. " gibt es nicht") return 0 end
  if name == "y" then return P.system and e.y[2] or e.y[1]
  elseif name == "x" then return P.system and e.y[1] or e.x
  elseif name == "t" then return e.x
  elseif name == "exact" or name == "error" then
    local z = P.solution()(e.x)
    return name == "exact" and z[1] or abs(z[1] - e.y[1])
  elseif name == "energy" and P.m.energy then local t = M.parse(P.m.energy, "x", "y") return t and M.compile(t)(e.y[1], e.y[2] or 0) or 0 end
  warn("numValue: Groesse '" .. what .. "' unbekannt")
  return 0
end
end
