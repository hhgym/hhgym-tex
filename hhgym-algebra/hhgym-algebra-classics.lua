-- hhgym-algebra-classics.lua -- Bibliothek classics: Mittelwerte am Halbkreis, al-Chwarizmi, Formel von Cardano
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local E, W, St, K = T.E, T.W, T.St, T.K
  local sqrt, abs = math.sqrt, math.abs

  ------------------------------------------------------------------------
  -- Mittelwerte
  ------------------------------------------------------------------------
  T.known.algMeans = { "width;names;values;blank;means" }
  function T.cmd.algMeans(q, m, C, args)
    local O = C.o
    local a, b = K.eval(args[1]), K.eval(args[2])
    if not a or not b or a <= 0 or b <= 0 then T.warn("\\algMeans: zwei positive Zahlen angeben") return end
    if a < b then a, b = b, a end
    local s = T.num(m.width, 8) / (a + b)
    local r = s * (a + b) / 2
    local P = { 2 * r - s * b, 0 }                            -- Trennpunkt
    local H = { P[1], s * sqrt(a * b) }
    local M = { r, 0 }
    local N = { r, r }
    local st = T.stage(C, 1)
    local arc = {}
    for i = 0, 72 do arc[i + 1] = { r + r * math.cos(math.pi * i / 72), r * math.sin(math.pi * i / 72) } end
    O:poly("alg axis" .. st, arc)
    O:line("alg axis" .. st, { 0, 0 }, { 2 * r, 0 })
    for _, p in ipairs { { 0, 0 }, P, { 2 * r, 0 } } do O:node("alg point" .. st, p, "") end
    O:node("alg label, anchor=north" .. st, { P[1] / 2, -0.08 }, "$a$") O:node("alg label, anchor=north" .. st, { (P[1] + 2 * r) / 2, -0.08 }, "$b$")
    -- Lot von P auf die Strecke M H: das harmonische Mittel ist die Strecke von H zum Fusspunkt
    local dx, dy = H[1] - M[1], H[2]
    local t = ((P[1] - M[1]) * dx) / (dx * dx + dy * dy)
    local F = { M[1] + t * dx, t * dy }
    local color = { A = "algcolor", G = "algsecond", H = "algnegative", Q = "blue!70!black" }
    local names = {
      A = { T.say(C, "arithmetisches Mittel", "arithmetic mean"), "A", "\\frac{a+b}{2}", (a + b) / 2 },
      G = { T.say(C, "geometrisches Mittel", "geometric mean"), "G", "\\sqrt{ab}", sqrt(a * b) },
      H = { T.say(C, "harmonisches Mittel", "harmonic mean"), "H", "\\frac{2ab}{a+b}", 2 * a * b / (a + b) },
      Q = { T.say(C, "quadratisches Mittel", "quadratic mean"), "Q", "\\sqrt{\\frac{a^2+b^2}{2}}", sqrt((a * a + b * b) / 2) },
    }
    local pick = {}
    for _, k in ipairs(T.list(m.means or "{H,G,A,Q}")) do pick[#pick + 1] = k:upper() end
    local seg = { A = { M, N }, G = { P, H }, H = { F, H }, Q = { P, N } }
    for i, k in ipairs(pick) do
      if not seg[k] then T.warn("\\algMeans: means=" .. k .. " unbekannt (H, G, A, Q)") return end
      local s2 = T.stage(C, i + 1)
      if k == "H" then
        O:line("alg guide" .. s2, M, H) O:line("alg guide" .. s2, P, F)
      end
      O:line("line width=1.3pt, draw=" .. color[k] .. s2, seg[k][1], seg[k][2])
      local u, v = seg[k][1], seg[k][2]
      local w = { A = "east", G = "west", H = "south east", Q = "south west" }
      local f = ({ A = 0.55, G = 0.5, H = 0.5, Q = 0.72 })[k]
      O:node("alg label, anchor=" .. w[k] .. ", text=" .. color[k] .. s2, { u[1] + f * (v[1] - u[1]), u[2] + f * (v[2] - u[2]) }, "$" .. names[k][2] .. "$")
      if T.flag(m.names, true) then
        local val = T.flag(m.values, true) and (function()
          local z = names[k][4]
          local d = ("%.4g"):format(z)
          return (abs(tonumber(d) - z) < 1e-9 and "=" or "\\approx ") .. T.dec(C, d)
        end)() or ""
        local tex = "$" .. names[k][3] .. val .. "$"
        O:node("alg text, anchor=west, text=" .. color[k] .. s2, { 2 * r + 0.5, r - 0.1 - 0.85 * (i - 1) }, "$" .. names[k][2] .. "$: " .. names[k][1] .. "  " .. T.hidden(C, tex))
      end
    end
    if T.flag(m.names, true) and #pick == 4 then
      O:node("alg text, anchor=west" .. T.stage(C, 6), { 2 * r + 0.5, r - 0.1 - 3.4 }, "$H\\leq G\\leq A\\leq Q$" .. (a == b and ", " .. T.say(C, "hier gleich", "here equal") or ""))
    end
  end

  ------------------------------------------------------------------------
  -- al-Chwarizmi: x^2 + b x = c mit positiven Zahlen
  ------------------------------------------------------------------------
  T.known.algKhwarizmi = { "x;strips;scale;length;names;blank" }
  function T.cmd.algKhwarizmi(q, m, C, args)
    local o = { lang = C.lang }
    local a, b, c, x = T.quadratic(args[1], m.x, o)
    if not a then T.warn("\\algKhwarizmi: " .. b) return end
    b, c = b / a, -c / a
    if not b:rational() or not c:rational() or E.value(b) <= 0 or E.value(c) <= 0 then T.warn("\\algKhwarizmi: erwartet wird x^2+bx=c mit positiven Zahlen b und c") return end
    local four = T.int(m.strips, 2, 2, 4) == 4
    local X = E.tex(E.var(x), o)
    local h = b / E.new(four and 4 or 2)
    local scale = T.num(m.scale, 1)
    local w = 2.2 * scale * T.num(m.length, 1)
    local d = math.min(math.max(0.5, E.value(h) / 5 * 1.1), 1.4) * scale
    local O = C.o
    local function area(x1, y1, x2, y2, style, s, k)
      local st = T.stage(C, k)
      O:rect("alg tile, " .. style .. st, x1, y1, x2, y2)
      O:node("alg text" .. st, { (x1 + x2) / 2, (y1 + y2) / 2 }, s)
    end
    local strip, corner = "$" .. E.tex(h * E.var(x), o) .. "$", "$" .. E.tex(h * h, o) .. "$"
    local ht, size = E.tex(h, o), w
    local y0 = 0
    area(0, 0, w, w, "alg square tile", "$" .. X .. "^2$", 1)
    if four then
      area(0, w, w, w + d, "alg strip tile", strip, 2) area(0, -d, w, 0, "alg strip tile", strip, 2)
      area(-d, 0, 0, w, "alg strip tile", strip, 2) area(w, 0, w + d, w, "alg strip tile", strip, 2)
      for _, p in ipairs { { -d, -d }, { w, -d }, { -d, w }, { w, w } } do area(p[1], p[2], p[1] + d, p[2] + d, "alg missing tile", T.small(C, corner), 3) end
      y0 = -d
    else
      area(w, 0, w + d, w, "alg strip tile", strip, 2) area(0, w, w, w + d, "alg strip tile", strip, 2)
      area(w, w, w + d, w + d, "alg missing tile", T.small(C, corner), 3)
    end
    O:node("alg label, anchor=north" .. T.stage(C, 1), { w / 2, y0 - 0.05 }, "$" .. X .. "$")
    O:node("alg label, anchor=north" .. T.stage(C, 2), { w + d / 2, y0 - 0.05 }, "$" .. ht .. "$")
    O:node("alg label, anchor=east" .. T.stage(C, 1), { (four and -d or 0) - 0.05, w / 2 }, "$" .. X .. "$")
    O:node("alg label, anchor=east" .. T.stage(C, 2), { (four and -d or 0) - 0.05, w + d / 2 }, "$" .. ht .. "$")
    if T.flag(m.names, true) then
      local half = b / E.new(2)
      local add = half * half
      local sum = c + add
      local root = E.apply("sqrt", sum)
      local L = {
        X .. "^2+" .. E.tex(b * E.var(x), o) .. "=" .. E.tex(c, o),
        false,
        X .. "^2+" .. E.tex(b * E.var(x), o) .. "+" .. (four and "4\\cdot " .. E.tex(h * h, o) or E.tex(add, o)) .. "=" .. E.tex(c, o) .. "+" .. E.tex(add, o),
        "\\left(" .. X .. "+" .. E.tex(half, o) .. "\\right)^2=" .. E.tex(sum, o),
        X .. "+" .. E.tex(half, o) .. "=" .. E.tex(root, o),
        X .. "=" .. E.tex(root - half, o),
      }
      local k = 0
      for i, s in ipairs(L) do if s then
        O:node("alg text, anchor=west" .. T.stage(C, i), { w + d + 0.7, w + d - 0.25 - 0.62 * k }, (i > 2) and T.hidden(C, "$" .. s .. "$") or "$" .. s .. "$")
        k = k + 1
      end end
    end
  end

  ------------------------------------------------------------------------
  -- Formel von Cardano
  ------------------------------------------------------------------------
  T.steptext("algCardanoSteps", "x", function(m, C, args)
    local o = T.options(C)
    local sides = require("hhgym-cas-inequality").relations(args[1])
    local t, err = E.parse(sides[1], o)
    if not t then return nil, err end
    if sides[2] then local r r, err = E.parse(sides[2], o) if not r then return nil, err end t = t - r end
    local x = T.variable(args[1], m.x)
    local P, deg = E.poly(t, x)
    if not P or deg ~= 3 or #E.symbols(t) ~= 1 then return nil, "erwartet wird eine kubische Gleichung mit Zahlen" end
    local function c(i) return E.new(P[i] or 0) / E.new(P[3]) end
    local b, c1, c0 = c(2), c(1), c(0)
    for _, z in ipairs { b, c1, c0 } do if not z:rational() then return nil, "die Koeffizienten müssen Brüche sein" end end
    local w = St.lines()
    local X = E.tex(E.var(x), o)
    local function num(v) local s = ("%.5g"):format(abs(v) < 1e-12 and 0 or v) return (abs(tonumber(s) - v) < 1e-10 and "=" or "\\approx ") .. T.dec(C, s) end
    local function br(z) local s = E.tex(z, o) return (s:sub(1, 1) == "-" or s:find("frac")) and "\\left(" .. s .. "\\right)" or s end
    local three, two = E.new(3), E.new(2)
    w.put(E.tex(E.new(P[3]) * (E.var(x) ^ 3 + b * E.var(x) ^ 2 + c1 * E.var(x) + c0), setmetatable({ main = x }, { __index = o })) .. "=0")
    local p, q = c1 - b * b / three, two * b * b * b / E.new(27) - b * c1 / three + c0
    local Y, shift = X, b / three
    if not b:iszero() then
      Y = x == "y" and "z" or "y"
      w.comment("$" .. X .. "=" .. E.tex(E.var(Y) - shift, setmetatable({ main = Y }, { __index = o })) .. "$ " .. T.say(C, "einsetzen, damit das quadratische Glied wegfällt:", "removes the quadratic term:"))
    end
    local reduced = E.var(Y) ^ 3 + p * E.var(Y) + q
    if not b:iszero() or not (E.new(P[3]) - E.new(1)):iszero() then w.put(E.tex(reduced, setmetatable({ main = Y }, { __index = o })) .. "=0") end
    w.comment(T.say(C, "Vergleich mit ", "Comparison with ") .. "$" .. Y .. "^3+p" .. Y .. "+q=0$: $p=" .. E.tex(p, o) .. "$, $q=" .. E.tex(q, o) .. "$. " .. T.say(C, "Ansatz ", "Put ") .. "$" .. Y .. "=u+v$ " .. T.say(C, "mit ", "with ") .. "$3uv=-p$:")
    w.open()
    local D = q * q / E.new(4) + p * p * p / E.new(27)
    w.put("D=\\left(\\frac{q}{2}\\right)^2+\\left(\\frac{p}{3}\\right)^3=" .. br(q / two) .. "^2+" .. br(p / three) .. "^3=" .. E.tex(D, o))
    local pv, qv, dv, sv = E.value(p), E.value(q), E.value(D), E.value(shift)
    local function cbrt(v) return v < 0 and -((-v) ^ (1 / 3)) or v ^ (1 / 3) end
    local R = {}
    if D:iszero() or dv > 0 then
      local function rad(sign) return "\\sqrt[3]{" .. (q:iszero() and "" or E.tex(-q / two, o)) .. sign .. E.tex(E.apply("sqrt", D), o) .. "}" end
      if D:iszero() then
        w.comment(T.say(C, "$D=0$: eine einfache und eine doppelte Lösung oder eine dreifache.", "$D=0$: a simple and a double solution, or a triple one."))
        w.open()
        w.put("u=v=\\sqrt[3]{-\\tfrac{q}{2}}=\\sqrt[3]{" .. E.tex(-q / two, o) .. "}" .. num(cbrt(-qv / 2)))
        local u = cbrt(-qv / 2)
        R = { 2 * u, -u }
        if abs(u) < 1e-12 then R = { 0 } end
      else
        w.comment(T.say(C, "$D>0$: genau eine reelle Lösung.", "$D>0$: exactly one real solution."))
        local u, v = cbrt(-qv / 2 + sqrt(dv)), cbrt(-qv / 2 - sqrt(dv))
        w.open()
        w.put("u=\\sqrt[3]{-\\tfrac{q}{2}+\\sqrt{D}}=" .. rad("+") .. num(u))
        w.open()
        w.put("v=\\sqrt[3]{-\\tfrac{q}{2}-\\sqrt{D}}=" .. rad("-") .. num(v))
        R = { u + v }
      end
    else
      w.comment(T.say(C, "$D<0$: drei reelle Lösungen; die Wurzeln sind nicht reell, deshalb mit dem Kosinus (Casus irreducibilis):", "$D<0$: three real solutions; the roots are not real, so the cosine helps (casus irreducibilis):"))
      w.open()
      local r = sqrt(-pv / 3)
      local phi = math.acos(math.max(-1, math.min(1, -qv / 2 / r ^ 3)))
      w.put("r=\\sqrt{-\\tfrac{p}{3}}=" .. E.tex(E.apply("sqrt", -p / three), o) .. (function() local s = num(r) return s:sub(1, 1) == "=" and "" or s end)())
      w.open()
      w.put("\\cos\\varphi=-\\frac{q}{2r^3}" .. num(-qv / 2 / r ^ 3) .. ",\\quad\\varphi" .. num(math.deg(phi)) .. "^\\circ")
      w.open()
      w.put(Y .. "_k=2r\\cos\\frac{\\varphi+k\\cdot 360^\\circ}{3},\\quad k=0,1,2")
      for k = 0, 2 do R[#R + 1] = 2 * r * math.cos((phi + 2 * math.pi * k) / 3) end
    end
    table.sort(R)
    -- genaue Werte nach Moeglichkeit
    local exact = {}
    local S = require("hhgym-cas-equation").solve(t, x, o)
    for _, z in ipairs(S and S[1].solutions or {}) do if z.t then exact[#exact + 1] = z.t end end
    local s = {}
    for i, v in ipairs(R) do
      local val = num(v - sv)
      for _, e in ipairs(exact) do if abs(E.value(e) - (v - sv)) < 1e-9 and #E.tex(e, o) < 24 then val = "=" .. E.tex(e, o) end end
      s[i] = X .. (#R > 1 and "_" .. i or "") .. val
    end
    local rows = w.rows()
    rows.given = 1
    St.finish(rows, table.concat(s, ",\\quad "), o, "$" .. X .. "=" .. (b:iszero() and "u+v" or Y .. (E.value(shift) > 0 and "-" or "+") .. E.tex(E.value(shift) > 0 and shift or -shift, o)) .. "$:")
    if dv < 0 and b:iszero() then rows[#rows].before[#rows[#rows].before] = T.say(C, "Lösungen:", "Solutions:") end
    return T.rows(C, rows)
  end)
end
