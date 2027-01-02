-- hhgym-algebra-tiles.lua -- Bibliothek tiles: Algebraplaettchen x^2, x und 1 fuer Terme, Produkte und Gleichungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local E, W = T.E, T.W
  local U = require("hhgym-cas-inequality")
  local abs, max = math.abs, math.max
  -- ganzzahlige Koeffizienten bis Grad 2
  local function counts(s, x, o, degree)
    local t, err = E.parse(s, o)
    if not t then return nil, err end
    local P, d = E.poly(t, x)
    if not P or d > degree then return nil, "'" .. s .. "': Plättchen gibt es nur bis zum Grad " .. degree end
    local c = {}
    for i = 0, degree do
      local r = E.new(P[i] or 0):rational()
      if not r or r.d ~= 1 then return nil, "'" .. s .. "': Plättchen brauchen ganze Zahlen" end
      c[i] = tonumber(tostring(r.n))
      if abs(c[i]) > 40 then return nil, "'" .. s .. "': zu viele Plättchen" end
    end
    return c, t
  end
  local function sizes(m)
    local u = T.num(m.unit, 0.42)
    return u, u * T.num(m.length, 3.4), T.num(m.gap, 0.12)
  end
  local kind = { [2] = "alg square tile", [1] = "alg strip tile", [0] = "alg unit tile" }
  local function tile(C, k, sign, x1, y1, w, h, text, st)
    C.o:rect("alg tile, " .. (sign < 0 and "alg negative tile" or kind[k]) .. st, x1, y1, x1 + w, y1 + h)
    if text then C.o:node("alg label, inner sep=0pt" .. st, { x1 + w / 2, y1 + h / 2 }, text) end
  end
  local function label(C, k, sign, X) return "$" .. (sign < 0 and "-" or "") .. (k == 2 and X .. "^2" or k == 1 and X or "1") .. "$" end

  T.known.algTiles = { "x;unit;length;gap;labels;names;columns;blank;zero" }
  function T.cmd.algTiles(q, m, C, args)
    local o = { lang = C.lang }
    local x = T.variable(args[1], m.x)
    local u, l, g = sizes(m)
    local X = E.tex(E.var(x), o)
    -- Glieder einzeln, damit 3x-x als Nullpaare zu sehen ist
    local ok, n = pcall(W.read, args[1], "plain", o)
    local parts = {}
    if ok and n.k == "sum" then for _, e in ipairs(n) do parts[#parts + 1] = (e.s < 0 and "-" or "") .. "(" .. E.text(W.value(e.n)) .. ")" end else parts[1] = args[1] end
    local px = 0
    local function put(k, c, st)
      local s = c > 0 and 1 or -1
      local showlabel = T.flag(m.labels, k > 0)
      local w, h = k == 2 and l or u, k == 0 and u or l
      local rows = k == 0 and max(1, math.floor((l + g) / (u + g))) or 1
      if k == 0 and m.columns then rows = math.ceil(abs(c) / T.int(m.columns, 1, 1, 40)) end
      for i = 0, abs(c) - 1 do
        local X1, Y1 = px + (i // rows) * (w + g), l - h - (i % rows) * (h + g)
        tile(C, k, s, X1, Y1, w, h, showlabel and label(C, k, s, X) or nil, st)
      end
      px = px + math.ceil(abs(c) / rows) * (w + g) + g * 1.5
    end
    for i, p in ipairs(parts) do
      local c, err = counts(p, x, o, 2)
      if not c then T.warn("\\algTiles: " .. err) return end
      for k = 2, 0, -1 do if c[k] ~= 0 then put(k, c[k], T.stage(C, i)) end end
    end
    if T.flag(m.names, true) then
      local t = E.parse(args[1], o)
      local s, v = W.tex(n, o), E.tex(t, o)
      C.o:node("alg text, anchor=north west" .. T.stage(C, #parts + 1), { 0, -0.15 }, T.hidden(C, "$" .. s .. (s ~= v and "=" .. v or "") .. "$"))
    end
  end

  T.known.algTilesProduct = { "x;unit;length;gap;labels;names;blank" }
  function T.cmd.algTilesProduct(q, m, C, args)
    local o = { lang = C.lang }
    local x = T.variable(args[1] .. "+" .. args[2], m.x)
    local u, l, g = sizes(m)
    local X = E.tex(E.var(x), o)
    local F = {}
    for i = 1, 2 do
      local c, err = counts(args[i], x, o, 1)
      if not c then T.warn("\\algTilesProduct: " .. err) return end
      F[i] = {}
      for k = 1, 0, -1 do for _ = 1, abs(c[k]) do F[i][#F[i] + 1] = { k = k, s = c[k] > 0 and 1 or -1 } end end
    end
    local function size(e) return e.k == 1 and l or u end
    local O = C.o
    -- Raender: erster Faktor links, zweiter oben
    local b = u * 0.75
    local st = T.stage(C, 1)
    local y = 0
    for _, e in ipairs(F[1]) do tile(C, e.k, e.s, -b - 2 * g, y - size(e), b, size(e), label(C, e.k, e.s, X), st) e.y = y - size(e) y = y - size(e) - g / 2 end
    local px = 0
    for _, e in ipairs(F[2]) do tile(C, e.k, e.s, px, 2 * g, size(e), b, label(C, e.k, e.s, X), st) e.x = px px = px + size(e) + g / 2 end
    O:line("alg axis" .. st, { -g, 2 * g + b }, { -g, y }) O:line("alg axis" .. st, { -b - 2 * g, g }, { px, g })
    local st2 = T.stage(C, 2)
    for _, r in ipairs(F[1]) do for _, c in ipairs(F[2]) do
      local k, s = r.k + c.k, r.s * c.s
      tile(C, k, s, c.x, r.y, size(c), size(r), T.flag(m.labels, k > 0) and T.small(C, label(C, k, s, X)) or nil, st2)
    end end
    if T.flag(m.names, true) then
      local a, b_ = E.parse(args[1], o), E.parse(args[2], o)
      local L = {}
      local P = E.poly(a * b_, x)
      local function f(t) local s = E.tex(t, o) return #t.num:terms() > 1 and "(" .. s .. ")" or s end
      O:node("alg text, anchor=north west" .. T.stage(C, 3), { -b - 2 * g, y - 0.12 }, "$" .. f(a) .. "\\cdot " .. f(b_) .. "=" .. (T.flag(m.blank) and T.gapmath(E.tex(a * b_, o)) or E.tex(a * b_, o)) .. "$")
    end
  end

  T.known.algTilesEquation = { "x;unit;length;gap;labels;names;distance;blank;columns" }
  function T.cmd.algTilesEquation(q, m, C, args)
    local o = { lang = C.lang }
    local src = args[1]
    local sides, rels = U.relations(src)
    if #sides ~= 2 or rels[1] ~= "==" then T.warn("\\algTilesEquation: eine Gleichung angeben") return end
    local x = T.variable(src, m.x)
    local A, B = counts(sides[1], x, o, 1), counts(sides[2], x, o, 1)
    if not A or not B then T.warn("\\algTilesEquation: nur lineare Gleichungen mit ganzen Zahlen") return end
    local X = E.tex(E.var(x), o)
    -- Zustaende: { a, b, c, d } fuer a x + b = c x + d
    local S, a, b, c, d = {}, A[1], A[0], B[1], B[0]
    local function add(note) S[#S + 1] = { a, b, c, d, note = note } end
    local function signed(k, s) return "$|" .. (k > 0 and "-" or "+") .. (s == "" and abs(k) or (abs(k) == 1 and "" or abs(k)) .. s) .. "$" end
    add()
    if a ~= 0 and c ~= 0 then
      local k = a >= c and c or a
      S[#S].note = signed(k, X)
      a, c = a - k, c - k
      add()
    end
    local left = a ~= 0
    local k = left and b or d
    if (a ~= 0 or c ~= 0) and k ~= 0 then
      S[#S].note = signed(k, "")
      b, d = b - k, d - k
      add()
    end
    local f = left and a or c
    if f < 0 then S[#S].note = "$|\\cdot(-1)$" a, b, c, d = -a, -b, -c, -d f = -f add() end
    local r = left and d or b
    if f > 1 and r % f == 0 then
      S[#S].note = "$|:" .. f .. "$"
      if left then a, d = 1, d // f else c, b = 1, b // f end
      add()
    elseif f > 1 then T.warn("\\algTilesEquation: die Lösung ist keine ganze Zahl, das Teilen wird nicht gelegt") end
    local u, l, g = sizes(m)
    l = l * 0.8
    local perrow = T.int(m.columns, 5, 1, 20)
    local function width(n1, n0) return abs(n1) * (u + g) + (n1 ~= 0 and g or 0) + math.ceil(abs(n0) / math.max(1, math.floor((l + g) / (u + g)))) * (u + g) end
    local wl, wr = 1, 1
    for _, s in ipairs(S) do wl, wr = max(wl, width(s[1], s[2])), max(wr, width(s[3], s[4])) end
    local dy = l + T.num(m.distance, 0.55)
    local O = C.o
    local function side(n1, n0, px, y, st)
      for _ = 1, abs(n1) do tile(C, 1, n1, px, y, u, l, T.flag(m.labels, true) and label(C, 1, n1, X) or nil, st) px = px + u + g end
      if n1 ~= 0 then px = px + g end
      local rows = math.max(1, math.floor((l + g) / (u + g)))
      for i = 0, abs(n0) - 1 do tile(C, 0, n0, px + (i // rows) * (u + g), y + l - u - (i % rows) * (u + g), u, u, T.flag(m.labels, true) and n0 < 0 and "$-$" or nil, st) end
    end
    local function text(n1, n0) return E.tex(E.new(n1) * E.var(x) + E.new(n0), o) end
    for i, s in ipairs(S) do
      local y, st = -(i - 1) * dy, T.stage(C, i)
      O:rect("alg edge, rounded corners=2pt" .. st, -g, y - g, wl + g, y + l + g)
      O:rect("alg edge, rounded corners=2pt" .. st, wl + 0.55, y - g, wl + 0.55 + wr + 2 * g, y + l + g)
      O:node("alg text" .. st, { wl + 0.33, y + l / 2 }, "$=$")
      side(s[1], s[2], 0, y, st)
      side(s[3], s[4], wl + 0.55 + g, y, st)
      if T.flag(m.names, true) then
        O:node("alg text, anchor=west" .. st, { wl + wr + 1.1, y + l / 2 }, i == 1 and "$" .. text(s[1], s[2]) .. "=" .. text(s[3], s[4]) .. "$" or T.hidden(C, "$" .. text(s[1], s[2]) .. "=" .. text(s[3], s[4]) .. "$"))
        if s.note then O:node("alg text, anchor=west, text=alglaw" .. st, { wl + wr + 1.1 + 2.6, y + l / 2 }, s.note) end
      end
    end
  end
end
