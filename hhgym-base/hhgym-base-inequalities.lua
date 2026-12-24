-- hhgym-base-inequalities.lua -- Punktmengen der Ebene aus Gleichungen und Ungleichungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local I = require('hhgym-base-inequalities')
--   P = I.new({"x^2+y^2<4", "y>=x and x>0"}, {x1, y1, x2, y2} [, umgebung])
--        Bedingungen mit < <= > >= = != (auch \le, \geq, ...), Ketten -1<=x<2, verknuepft mit
--        and, or, not, Komma (= and); Rechnung wie in Lua, dazu 2x, |x|, \frac, \sqrt, \cdot
--   P.errors                   Fehlertexte
--   P:holds(i, x, y)           liegt der Punkt in Menge i? (Gleichheit bis 1e-9)
--   P:code(x, y)               Bit i-1: Punkt liegt in Menge i
--   P.A                        Zerlegung nach hhgym-base-regions
--   P:region(t)                Bereich der Punkte mit t[code] (ohne Raender)
--   P:edges(t)                 Randboegen: {arc=, on=, kind="edge"|"line"|"cut", left=, right=}
--        edge = Rand des Bereichs, on = gehoert dazu; line = Linie ohne Flaeche; cut = fehlende Linie
--   P:corners(t, E)            Ecken: {x, y, on=, needed=}; needed: aus den Boegen nicht ablesbar
--   I.tex(text)                Bedingung in LaTeX
--
-- Verfahren: Jede Bedingung f < 0, f = 0 usw. liefert eine Kurve f = 0 (gleiche Kurven nur
-- einmal). Die Kurven teilen das Fenster in Flaechen, Boegen und Ecken. Auf einem Bogen sind
-- genau die Funktionen 0, deren Vorzeichen links und rechts verschieden ist.
local I = {}
local K = require("hhgym-base")
local R = require("hhgym-base-regions")
local D = require("hhgym-base-draw")
local abs, sqrt, min, max, huge = math.abs, math.sqrt, math.min, math.max, math.huge

------------------------------------------------------------------------
-- 1. Bedingungen lesen
------------------------------------------------------------------------
local words = { { "\\leqslant", "<=" }, { "\\geqslant", ">=" }, { "\\leq", "<=" }, { "\\geq", ">=" }, { "\\neq", "~=" }, { "\\lt", "<" }, { "\\gt", ">" },
  { "\\le", "<=" }, { "\\ge", ">=" }, { "\\ne", "~=" }, { "\\land", " and " }, { "\\wedge", " and " }, { "\\lor", " or " }, { "\\vee", " or " },
  { "\\neg", " not " }, { "\\lnot", " not " }, { "\\cdot", "*" }, { "\\times", "*" }, { "\\pi", " pi " }, { "\\left", "" }, { "\\right", "" },
  { "\\sin", "sin" }, { "\\cos", "cos" }, { "\\tan", "tan" }, { "\\ln", "ln" }, { "\\exp", "exp" } }
local signs = { ["≤"] = "<=", ["≥"] = ">=", ["≠"] = "~=", ["∧"] = " and ", ["∨"] = " or ", ["¬"] = " not ", ["·"] = "*", ["−"] = "-", ["²"] = "^2", ["π"] = " pi " }
local function normal(s)
  for a, b in pairs(signs) do s = s:gsub(a, b) end
  for _, w in ipairs(words) do s = s:gsub(w[1]:gsub("\\", "%%\\") .. "%f[%A]", (w[2]:gsub("%%", "%%%%"))) end
  s = s:gsub("%%", ""):gsub("%$", ""):gsub("%f[%a]und%f[%A]", "and"):gsub("%f[%a]oder%f[%A]", "or"):gsub("%f[%a]nicht%f[%A]", "not")
  s = s:gsub("&&?", " and "):gsub("||", " or "):gsub("!=", "~="):gsub("==", "="):gsub("=<", "<="):gsub("\\[,;: !]", " ")
  local k
  repeat s, k = s:gsub("\\[dt]?frac%s*(%b{})%s*(%b{})", function(a, b) return "((" .. a:sub(2, -2) .. ")/(" .. b:sub(2, -2) .. "))" end) until k == 0
  s = s:gsub("\\sqrt%s*(%b{})", function(a) return "sqrt(" .. a:sub(2, -2) .. ")" end)
  return (s:gsub("{", "("):gsub("}", ")"))
end
-- Rechenausdruck nach Lua: 2x, xy, 3(x+1), |x|
local function arithmetic(s)
  local k
  repeat s, k = s:gsub("|([^|]*)|", " abs(%1) ", 1) until k == 0
  s = s:gsub("%a+", function(w)
    if w:match("^[xy]+$") then return (w:gsub(".", "%0*"):sub(1, -2)) end
  end)
  s = s:gsub("(%d)%s*([%a(])", function(a, b) return a .. "*" .. b end):gsub("(%d)%*e([%+%-]?%d)", "%1e%2")
  s = s:gsub("%)%s*([%w(])", ")*%1"):gsub("%f[%a]([xy])%s*%(", "%1*("):gsub("%f[%a]([xy])%s+([%a%d])", "%1*%2"):gsub("%f[%a]pi%s*([%a(])", "pi*%1")
  return s
end
-- an Woertern oder Zeichen der obersten Ebene teilen
local function split(s, pats)
  local L, depth, from, i = {}, 0, 1, 1
  while i <= #s do
    local c = s:sub(i, i)
    if c == "(" or c == "{" or c == "[" then depth = depth + 1 elseif c == ")" or c == "}" or c == "]" then depth = depth - 1 end
    local hit
    if depth == 0 then
      for _, p in ipairs(pats) do
        if s:sub(i, i + #p - 1) == p and not (p:match("%a") and (s:sub(i - 1, i - 1):match("%a") or s:sub(i + #p, i + #p):match("%a"))) then hit = p break end
      end
    end
    if hit then L[#L + 1] = s:sub(from, i - 1); L[#L + 1] = hit; i = i + #hit; from = i
    else i = i + 1 end
  end
  L[#L + 1] = s:sub(from)
  return L
end
local rels = { "<=", ">=", "~=", "<", ">", "=" }
local function parse(s, atom)
  s = K.trim(s)
  for _, op in ipairs({ { "or", { "or" } }, { "and", { "and", "," } } }) do
    local L = split(s, op[2])
    if #L > 1 then
      local N = { op = op[1] }
      for i = 1, #L, 2 do N[#N + 1] = parse(L[i], atom) end
      return N
    end
  end
  if s:match("^not%f[%A]") then return { op = "not", parse(s:sub(4), atom) } end
  if s:match("^%b()$") and s:find("[<>=]") then return parse(s:sub(2, -2), atom) end
  local L = split(s, rels)
  if #L < 3 then error("Bedingung '" .. s .. "' ohne Vergleichszeichen", 0) end
  local N = { op = "and" }
  for i = 1, #L - 2, 2 do N[#N + 1] = atom(L[i], L[i + 1], L[i + 2]) end
  return #N == 1 and N[1] or N
end
local function truth(N, sign)       -- sign(k) = -1, 0, 1 oder nil (nicht definiert)
  if N.op == "or" then for _, a in ipairs(N) do if truth(a, sign) then return true end end return false end
  if N.op == "and" then for _, a in ipairs(N) do if not truth(a, sign) then return false end end return true end
  if N.op == "not" then return not truth(N[1], sign) end
  local s = sign(N.k)
  if not s then return false end
  s = s * N.s
  local r = N.rel
  return (r == "<" and s < 0) or (r == "<=" and s <= 0) or (r == ">" and s > 0) or (r == ">=" and s >= 0) or (r == "=" and s == 0) or (r == "~=" and s ~= 0)
end

------------------------------------------------------------------------
-- 2. Kurve f = 0 als geschlossener Rand von {f < 0} im vergroesserten Fenster
------------------------------------------------------------------------
local function finite(v) return type(v) == "number" and v == v and abs(v) ~= huge end
-- Halbebene a x + b y + c < 0 im Rechteck
local function halfplane(a, b, c, B)
  local P, Q = { { B[1], B[2] }, { B[3], B[2] }, { B[3], B[4] }, { B[1], B[4] } }, {}
  for i, p in ipairs(P) do
    local q = P[i % 4 + 1]
    local u, v = a * p[1] + b * p[2] + c, a * q[1] + b * q[2] + c
    if u < 0 then Q[#Q + 1] = p end
    if u < 0 ~= (v < 0) then local t = u / (u - v) Q[#Q + 1] = { p[1] + t * (q[1] - p[1]), p[2] + t * (q[2] - p[2]) } end
  end
  return #Q > 2 and R.polygon(Q) or R.join({})
end
-- a, b, c, falls f linear ist
local function linear(f, B)
  local w, h = B[3] - B[1], B[4] - B[2]
  local x0, y0 = B[1] + 0.313 * w, B[2] + 0.417 * h
  local v, vx, vy = f(x0, y0), f(x0 + 0.5 * w, y0), f(x0, y0 + 0.5 * h)
  if not (finite(v) and finite(vx) and finite(vy)) then return end
  local a, b = (vx - v) / (0.5 * w), (vy - v) / (0.5 * h)
  local c = v - a * x0 - b * y0
  local s = abs(a) * w + abs(b) * h
  if s < 1e-12 then return end
  for i = 0, 6 do for j = 0, 6 do
    local x, y = B[1] + (i + 0.137) / 7 * w, B[2] + (j + 0.291) / 7 * h
    local z = f(x, y)
    if not finite(z) or abs(z - a * x - b * y - c) > 1e-9 * (s + abs(c)) then return end
  end end
  return a, b, c
end
local function straight(p, q)
  return { p[1], p[2], (2 * p[1] + q[1]) / 3, (2 * p[2] + q[2]) / 3, (p[1] + 2 * q[1]) / 3, (p[2] + 2 * q[2]) / 3, q[1], q[2], line = true }
end
local function curve(f, B, V, n)
  local w, h = B[3] - B[1], B[4] - B[2]
  local cell = max(w, h) / n
  local nx, ny = math.ceil(w / cell), math.ceil(h / cell)
  local ox, oy = 0.37 * w / nx, 0.41 * h / ny
  local x1, x2, y1, y2 = B[1] - ox, B[3] + ox, B[2] - oy, B[4] + oy
  local F = function(x, y) local v = f(x, y) if finite(v) then return v end return v == -huge and -1e9 or 1e9 end
  local lines = D.contour(function(x, y)
    if x < x1 + 0.1 * w / nx or x > x2 - 0.1 * w / nx or y < y1 + 0.1 * h / ny or y > y2 - 0.1 * h / ny then return 1e9 end
    return max(-1e9, min(1e9, F(x, y)))
  end, x1, x2, y1, y2, nx, ny)
  local e = 1e-5 * cell
  local function grad(x, y) return (F(x + e, y) - F(x - e, y)) / (2 * e), (F(x, y + e) - F(x, y - e)) / (2 * e) end
  local function far(p) return p[1] < V[1] - cell or p[1] > V[3] + cell or p[2] < V[2] - cell or p[2] > V[4] + cell end
  -- Punkt auf die Kurve ziehen; zweiter Wert: Kurve dort glatt?
  local function polish(p)
    if far(p) then return p, false end
    local x, y = p[1], p[2]
    for _ = 1, 12 do
      local v = F(x, y)
      local a, b = grad(x, y)
      local g = a * a + b * b
      if g < 1e-18 or g > 1e16 then break end
      local sx, sy = v * a / g, v * b / g
      if sx * sx + sy * sy > cell * cell then break end
      x, y = x - sx, y - sy
      if abs(x - p[1]) + abs(y - p[2]) > 2 * cell then break end
      if sx * sx + sy * sy < 1e-22 * cell * cell then return { x, y }, true end
    end
    -- Sprung oder Rand des Definitionsbereichs: Vorzeichenwechsel einschachteln
    for _, d in ipairs({ { 1, 0 }, { 0, 1 }, { 1, 1 }, { 1, -1 } }) do
      for _, r in ipairs({ 0.6, 1.2 }) do
        local lo, hi = -r * cell, r * cell
        local s = F(p[1] + lo * d[1], p[2] + lo * d[2]) < 0
        if s ~= (F(p[1] + hi * d[1], p[2] + hi * d[2]) < 0) then
          for _ = 1, 48 do
            local m = (lo + hi) / 2
            if (F(p[1] + m * d[1], p[2] + m * d[2]) < 0) == s then lo = m else hi = m end
          end
          return { p[1] + lo * d[1], p[2] + lo * d[2] }, false
        end
      end
    end
    return p, false
  end
  -- Doppelpunkte und Spitzen: Gradient und f verschwinden zugleich
  local singular = {}
  local function critical(p)
    local x, y, d = p[1], p[2], 1e-3 * cell
    for _ = 1, 60 do
      local a, b = (F(x + d, y) - F(x - d, y)) / (2 * d), (F(x, y + d) - F(x, y - d)) / (2 * d)
      local v = F(x, y)
      local xx, yy = (F(x + d, y) - 2 * v + F(x - d, y)) / (d * d), (F(x, y + d) - 2 * v + F(x, y - d)) / (d * d)
      local xy = (F(x + d, y + d) - F(x + d, y - d) - F(x - d, y + d) + F(x - d, y - d)) / (4 * d * d)
      local det = xx * yy - xy * xy
      if abs(det) < 1e-9 * (xx * xx + yy * yy + xy * xy) + 1e-30 then break end
      local sx, sy = (a * yy - b * xy) / det, (b * xx - a * xy) / det
      x, y = x - sx, y - sy
      if abs(x - p[1]) + abs(y - p[2]) > 4 * cell then return end
      if abs(sx) + abs(sy) < 1e-9 * cell then
        local size = (abs(xx) + abs(yy) + abs(xy)) * cell * cell
        if abs(F(x, y)) < 1e-6 * size then return { x, y } end
        return
      end
    end
  end
  local parts = {}
  for _, L in ipairs(lines) do
    local n, P, gm = #L, {}, 0
    for i = 1, n do
      local q, ok = polish(L[i])
      local a, b = grad(q[1], q[2])
      P[i] = { q[1], q[2], ok = ok, far = far(q), a = a, b = b, g = sqrt(a * a + b * b) }
      if ok then gm = max(gm, P[i].g) end
    end
    for _, p in ipairs(P) do
      if p.g < 0.15 * gm and not p.far then
        local known
        for _, s in ipairs(singular) do if abs(s[1] - p[1]) + abs(s[2] - p[2]) < 3 * cell then known = true end end
        if not known then local s = critical(p) if s then singular[#singular + 1] = s end end
      end
    end
    -- nahe Punkte durch den Doppelpunkt ersetzen
    local Q = {}
    for _, p in ipairs(P) do
      local near
      for _, s in ipairs(singular) do if abs(s[1] - p[1]) < 1.3 * cell and abs(s[2] - p[2]) < 1.3 * cell then near = s end end
      if near then if not (Q[#Q] and Q[#Q].s == near) then Q[#Q + 1] = { near[1], near[2], s = near, corner = true } end
      elseif not Q[#Q] or abs(Q[#Q][1] - p[1]) + abs(Q[#Q][2] - p[2]) > 0.05 * cell then Q[#Q + 1] = p end
    end
    while #Q > 1 and (Q[1].s and Q[1].s == Q[#Q].s or abs(Q[1][1] - Q[#Q][1]) + abs(Q[1][2] - Q[#Q][2]) <= 0.05 * cell) do Q[#Q] = nil end
    -- Knicke wie bei |x|+|y| = 2: Tangenten der Nachbarn schneiden
    local M = {}
    for i, p in ipairs(Q) do
      local q = Q[i % #Q + 1]
      M[#M + 1] = p
      if p.ok and q.ok and p.g > 0 and q.g > 0 then
        local c = (p.a * q.a + p.b * q.b) / (p.g * q.g)
        local det = p.a * q.b - p.b * q.a
        if c < 0.94 and abs(det) > 1e-12 * p.g * q.g then
          local u, v = p.a * p[1] + p.b * p[2], q.a * q[1] + q.b * q[2]
          local x, y = (u * q.b - v * p.b) / det, (p.a * v - q.a * u) / det
          if abs(x - p[1]) + abs(y - p[2]) < 4 * cell and abs(F(x, y)) < 1e-4 * cell * max(p.g, q.g) then M[#M + 1] = { x, y, corner = true } end
        end
      end
    end
    Q = M
    -- zu Bezierstuecken zusammenfassen, solange die Kurve getroffen wird
    local m = #Q
    if m > 2 then
      local start = 1
      for i, p in ipairs(Q) do if p.corner or not p.ok then start = i break end end
      local function at(i) return Q[(start - 1 + i) % m + 1] end
      local function smooth(p) return p.ok and not p.far end
      local function tangent(p, dx, dy)
        local u, v = -p.b / p.g, p.a / p.g
        if u * dx + v * dy < 0 then u, v = -u, -v end
        return u, v
      end
      local function hermite(i, j)
        local p, q = at(i), at(j)
        local dx, dy = q[1] - p[1], q[2] - p[2]
        local l = sqrt(dx * dx + dy * dy)
        local s, z = at(i + 1), at(j - 1)
        -- an Ecken gilt die Richtung der Sehne zum Nachbarn
        local pu, pv, qu, qv
        if p.corner or not smooth(p) then local r = sqrt((s[1] - p[1]) ^ 2 + (s[2] - p[2]) ^ 2) pu, pv = (s[1] - p[1]) / r, (s[2] - p[2]) / r
        else pu, pv = tangent(p, s[1] - p[1], s[2] - p[2]) end
        if q.corner or not smooth(q) then local r = sqrt((q[1] - z[1]) ^ 2 + (q[2] - z[2]) ^ 2) qu, qv = (q[1] - z[1]) / r, (q[2] - z[2]) / r
        else qu, qv = tangent(q, q[1] - z[1], q[2] - z[2]) end
        local c = pu * qu + pv * qv
        if c < 0.5 then return end
        local k = l * 2 / (3 * (1 + sqrt((1 + c) / 2)))        -- wie beim Kreisbogen
        return { p[1], p[2], p[1] + k * pu, p[2] + k * pv, q[1] - k * qu, q[2] - k * qv, q[1], q[2] }
      end
      local function fits(b)
        for t = 1, 7 do
          local x, y = R.point(b, t / 8)
          local a, c = grad(x, y)
          if not (abs(F(x, y)) <= 2e-4 * cell * sqrt(a * a + c * c) + 1e-13) then return false end
        end
        return true
      end
      local C, i = {}, 0
      while i < m do
        local p, best, bj = at(i), nil, i + 1
        if (smooth(p) or p.corner) then
          local j, st = i + 1, 1
          while j <= m do
            local bad
            for z = max(i + 1, j - st), j - 1 do if at(z).corner or not smooth(at(z)) then bad = true end end
            if bad or not (smooth(at(j)) or at(j).corner) then break end
            local b = hermite(i, j)
            if not (b and fits(b)) then break end
            best, bj = b, j
            j = j + 1
          end
        end
        if not best then
          -- Sprungstellen und Fensterrand: gerade Stuecke zusammenfassen
          local j = i + 2
          while j <= m do
            local q, ok = at(j), not at(j - 1).corner and not smooth(at(j - 1))
            local dx, dy = q[1] - p[1], q[2] - p[2]
            local l = sqrt(dx * dx + dy * dy)
            for z = i + 1, j - 1 do
              if abs((at(z)[1] - p[1]) * dy - (at(z)[2] - p[2]) * dx) > (at(z).far and 0.02 or 1e-3) * cell * l then ok = false break end
            end
            if not ok then break end
            bj = j
            j = j + 1
          end
          best = straight(p, at(bj))
        end
        C[#C + 1] = best
        i = bj
      end
      local c = R.path(C)
      c.free = true
      parts[#parts + 1] = c
    end
  end
  return R.join(parts), singular
end

------------------------------------------------------------------------
-- 3. Mengen und Zerlegung
------------------------------------------------------------------------
local P = {}
P.__index = P
local function compile(l, r, env)
  local s = "(" .. arithmetic(l) .. ")-(" .. arithmetic(r) .. ")"
  local f = load("local x,y=... return " .. s, "Bedingung", "t", env)
  if not f then error("Ausdruck '" .. K.trim(l) .. "' oder '" .. K.trim(r) .. "' nicht lesbar", 0) end
  local ok, v = pcall(f, 0.7312, 0.4177)
  if not ok or type(v) ~= "number" then error("Ausdruck '" .. K.trim(l) .. "' oder '" .. K.trim(r) .. "' ergibt keine Zahl", 0) end
  return f
end
function I.new(conds, box, env, n)
  local S = setmetatable({ box = box, atoms = {}, sets = {}, errors = {}, n = #conds }, P)
  env = env or K.radenv
  local w, h = box[3] - box[1], box[4] - box[2]
  local size = max(w, h)
  local probe = {}
  for i = 1, 40 do probe[i] = { box[1] + w * (i * 0.61803 % 1), box[2] + h * (i * 0.754877 % 1) } end
  local function atom(l, rel, r)
    local f = compile(l, r, env)
    local V, big = {}, 0
    for i, p in ipairs(probe) do V[i] = f(p[1], p[2]); if finite(V[i]) then big = max(big, abs(V[i])) end end
    for k, a in ipairs(S.atoms) do        -- bis auf einen Faktor schon da?
      local q, same = nil, true
      for i, v in ipairs(V) do
        local u = a.V[i]
        if finite(u) ~= finite(v) then same = false
        elseif finite(v) and abs(u) > 1e-6 * a.big then
          if not q then q = v / u elseif abs(v - q * u) > 1e-9 * (abs(q) * a.big + big) then same = false end
        end
      end
      if same and q and q ~= 0 then return { op = "atom", k = k, s = q > 0 and 1 or -1, rel = rel } end
    end
    -- Pole und Definitionsluecken brauchen ein feineres Raster
    local fine = (l .. " " .. r):find("/%s*[%(%a]") or (l .. r):find("tan")
    S.atoms[#S.atoms + 1] = { f = f, V = V, big = big, fine = fine and true }
    return { op = "atom", k = #S.atoms, s = 1, rel = rel }
  end
  for i, c in ipairs(conds) do
    local ok, N = pcall(function() return parse(normal(c), atom) end)
    if not ok then S.errors[#S.errors + 1] = tostring(N); N = { op = "or" } end
    S.sets[i] = N
  end
  -- Kurven; jede hat ein eigenes, etwas groesseres Fenster
  local C, m = {}, #S.atoms
  local function big(k) local d = size * (0.05 + 0.0117 * k) return { box[1] - d, box[2] - d * 1.03, box[3] + d * 0.97, box[4] + d * 1.01 } end
  for k = 1, m do
    local a = S.atoms[k]
    local B = big(k)
    local u, v, c = linear(a.f, B)
    if u then C[k] = halfplane(u, v, c, B); a.linear = true
    else
      for i = 0, 40 do for j = 0, 40 do
        local z = a.f(box[1] + (i + 0.23) / 41 * w, box[2] + (j + 0.31) / 41 * h)
        if z ~= z then a.undef, a.fine = true, true end
      end end
      C[k], a.singular = curve(a.f, B, box, n or a.fine and 280 or 110)
    end
  end
  -- Definitionsbereiche
  for k = 1, m do
    local a = S.atoms[k]
    if a.undef then
      a.domain = #C + 1
      C[#C + 1] = curve(function(x, y) local v = a.f(x, y) return v == v and -1 or 1 end, big(#C + 1), box, n or 280)
    end
  end
  S.view = 1 << #C
  C[#C + 1] = R.rect(table.unpack(box))
  S.curves = C
  S.A = R.arrange(C)
  S.memo = {}
  return S
end
function P:sets_of(sign)
  local c = 0
  for i, N in ipairs(self.sets) do if truth(N, sign) then c = c | 1 << (i - 1) end end
  return c
end
-- Mengen, in denen eine Flaeche der Zerlegung liegt; nil ausserhalb des Fensters
function P:face(c)
  if c & self.view == 0 then return end
  local s = self.memo[c]
  if not s then
    s = self:sets_of(function(k)
      local a = self.atoms[k]
      if a.domain and c >> (a.domain - 1) & 1 == 0 then return end
      return c >> (k - 1) & 1 == 1 and -1 or 1
    end)
    self.memo[c] = s
  end
  return s
end
function P:region(t) return self.A:region(function(c) local s = self:face(c) return s and t[s] end) end
local function signat(a, x, y)
  local v = a.f(x, y)
  if not finite(v) then return end
  if abs(v) <= 1e-9 * max(1, min(a.big, 1e3)) then return 0 end
  return v < 0 and -1 or 1
end
function P:code(x, y) return self:sets_of(function(k) return signat(self.atoms[k], x, y) end) end
function P:holds(i, x, y) return self:code(x, y) >> (i - 1) & 1 == 1 end
-- Mengen auf einem Bogen
function P:arcsets(a)
  if a.sets then return a.sets end
  local d = a.left ~ a.right
  local x, y = R.point(a.mid, 0.5)
  local u, v = R.deriv(a.mid, 0.5)
  local h = 1e-7 * self.A.size / sqrt(u * u + v * v)
  local inside = {}
  a.sets = self:sets_of(function(k)
    local at = self.atoms[k]
    local side = a.left
    if at.domain and d >> (at.domain - 1) & 1 == 1 then      -- Rand des Definitionsbereichs: Wert von innen
      local s = a.left >> (at.domain - 1) & 1 == 1 and 1 or -1
      local z = at.f(x - s * h * v, y + s * h * u)
      local z2 = at.f(x - 0.01 * s * h * v, y + 0.01 * s * h * u)     -- kein Grenzwert: nicht definiert
      if not finite(z) or not finite(z2) or abs(z - z2) > 0.01 * max(1, min(at.big, 1e3)) then return end
      if abs(z) < 1e-4 * min(at.big, 1e3) then return 0 end
      return z < 0 and -1 or 1
    elseif at.domain and side >> (at.domain - 1) & 1 == 0 then return end
    if d >> (k - 1) & 1 == 1 then
      local z, z2 = at.f(x - h * v, y + h * u), at.f(x + h * v, y - h * u)
      if finite(z) and finite(z2) and abs(z - z2) < 0.05 * min(at.big, 1e3) then return 0 end
      return                                               -- Sprung- oder Polstelle
    end
    return side >> (k - 1) & 1 == 1 and -1 or 1
  end)
  return a.sets
end
function P:edges(t)
  local E = {}
  for _, a in ipairs(self.A.arcs) do
    local l, r = self:face(a.left), self:face(a.right)
    if l and r then
      local tl, tr, on = t[l] or false, t[r] or false, t[self:arcsets(a)] or false
      local kind = tl ~= tr and "edge" or on and not tl and "line" or tl and not on and "cut"
      if kind then E[#E + 1] = { arc = a, on = on, kind = kind, left = tl, right = tr } end
    end
  end
  return E
end
function P:corners(t, E)
  E = E or self:edges(t)
  local by, L = {}, {}
  for _, a in ipairs(self.A.arcs) do
    if self:face(a.left) and self:face(a.right) and a.v1 > 0 then
      for _, v in ipairs(a.v1 == a.v2 and { a.v1 } or { a.v1, a.v2 }) do
        by[v] = by[v] or { arcs = {}, zero = 0 }
        by[v].zero = by[v].zero | (a.left ~ a.right)
        table.insert(by[v].arcs, a)
      end
    end
  end
  local edge = {}
  for _, e in ipairs(E) do edge[e.arc] = e end
  local eps = 1e-7 * self.A.size
  for v, b in pairs(by) do
    local x, y = self.A.vertices[v][1], self.A.vertices[v][2]
    if x > self.box[1] + eps and x < self.box[3] - eps and y > self.box[2] + eps and y < self.box[4] - eps then
      local c = b.arcs[1].left
      local on = t[self:sets_of(function(k)
        if b.zero >> (k - 1) & 1 == 1 then
          local z = self.atoms[k].f(x, y)
          if self.atoms[k].domain then           -- Ende der Kurve am Rand des Definitionsbereichs
            for _, d in ipairs({ { eps, 0 }, { -eps, 0 }, { 0, eps }, { 0, -eps } }) do
              local w = self.atoms[k].f(x + d[1], y + d[2])
              if finite(w) and not (finite(z) and abs(z) < abs(w)) then z = w end
            end
            if finite(z) and abs(z) < 0.01 * min(self.atoms[k].big, 1e3) then return 0 end
          end
          if self.atoms[k].linear or (finite(z) and abs(z) < 1e-3 * min(self.atoms[k].big, 1e3)) then return 0 end
          return
        end
        local dom = self.atoms[k].domain
        if dom and c >> (dom - 1) & 1 == 0 then return end
        return c >> (k - 1) & 1 == 1 and -1 or 1
      end)] or false
      -- Umgebung: Boegen und Flaechen an dieser Ecke
      local any, yes, no, face = false, false, false, true
      for _, a in ipairs(b.arcs) do
        if edge[a] then any = true end
        if t[self:arcsets(a)] then yes = true else no = true end
        if not t[self:face(a.left)] or not t[self:face(a.right)] then face = false end
      end
      if any or on ~= yes then
        L[#L + 1] = { x, y, on = on, any = any, needed = (on and not yes) or (not on and not no) }
      end
    end
  end
  table.sort(L, function(p, q) if abs(p[1] - q[1]) > 1e-9 then return p[1] < q[1] end return p[2] < q[2] end)
  return L
end

------------------------------------------------------------------------
-- 4. Bedingung setzen
------------------------------------------------------------------------
function I.tex(s, en)
  s = s:gsub("%f[%a]und%f[%A]", "and"):gsub("%f[%a]oder%f[%A]", "or")
  s = s:gsub("%s*<=%s*", "\\le "):gsub("%s*>=%s*", "\\ge "):gsub("%s*[!~]=%s*", "\\ne ")
  s = s:gsub("%s*,%s*", " and ")
  s = s:gsub("%f[%a]and%f[%A]", en and "\\text{ and }" or "\\text{ und }"):gsub("%f[%a]or%f[%A]", en and "\\text{ or }" or "\\text{ oder }")
  s = s:gsub("%f[%a\\]sqrt(%b())", function(a) return "\\sqrt{" .. a:sub(2, -2) .. "}" end):gsub("%f[%a\\]abs(%b())", function(a) return "\\lvert " .. a:sub(2, -2) .. "\\rvert " end)
  s = s:gsub("%f[%a\\](%a%a+)%f[%A]", function(w) if ({ sin = 1, cos = 1, tan = 1, ln = 1, exp = 1, pi = 1 })[w] then return "\\" .. w .. " " end end)
  s = s:gsub("%^(%b())", function(a) return "^{" .. a:sub(2, -2) .. "}" end):gsub("%^(%-?%d%d+)", "^{%1}")
  return (s:gsub("(%d)%s*%*%s*([%a(])", "%1%2"):gsub("%*", "\\cdot "))
end

return I
