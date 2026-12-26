-- hhgym-base-euclidean.lua -- euklidischer Algorithmus: rechnen und zeichnen (fuer mehrere Pakete)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   E.steps(48, 18)        { {a=48,b=18,q=2,r=12}, {a=18,b=12,q=1,r=6}, {a=12,b=6,q=2,r=0} }, ggT 6
--   E.back(steps)          Rueckwaerts einsetzen: { {i=2, s=1, t=-1}, {i=1, s=-1, t=3} },
--                          jede Zeile heisst ggT = s*a_i + t*b_i mit den Zahlen aus Schritt i
--   E.bezout(48, 18)       ggT, s, t mit ggT = s*48 + t*18
--   E.squares(48, 18)      Quadrate, die das Rechteck auslegen: { {x=,y=,size=,step=}, ... }
--   E.table(48, 18)        erweiterter Algorithmus vorwaerts: { {r=, q=, s=, t=}, ... } mit r = s*a + t*b
--   E.subtractions(48, 18) Paare beim wiederholten Abziehen: { {48,18}, {30,18}, ..., {6,0} }
--   E.count(48, 18)        ggT, Zahl der Divisionen, Zahl der Subtraktionen
--   E.fraction(n, d)       Kettenbruch von n/d: { 2, 1, 2 }
--   E.root(n, k)           Kettenbruch von sqrt(n): k Glieder, Laenge der Periode
--   E.real(x, k)           hoechstens k Glieder zu einer Gleitkommazahl
--   E.convergents(c)       Naeherungsbrueche { {p=, q=}, ... } zu den Gliedern c
--   E.draw(o, st, opt)     Kette der Divisionen;  E.drawsquares(o, a, b, opt)   Rechteck mit Quadraten
--     o ist eine Ausgabe von hhgym-base-draw. opt: style (Vorsilbe der Stile), tex(n), width(s), box(s),
--     hide(i, "q"|"r"), sol, solution (Stil), arrows, extended, blank, times, equals ...
local E = {}
local max, min, floor, abs = math.max, math.min, math.floor, math.abs

function E.steps(a, b)
  local L = {}
  while b ~= 0 do
    L[#L + 1] = { a = a, b = b, q = a // b, r = a % b }
    a, b = b, a % b
  end
  return L, a
end
function E.back(L)
  local n = #L
  if n < 2 then return { { i = 1, s = 0, t = 1 } } end
  local s, t = 1, -L[n - 1].q
  local B = { { i = n - 1, s = s, t = t } }
  for i = n - 2, 1, -1 do
    s, t = t, s - L[i].q * t
    B[#B + 1] = { i = i, s = s, t = t }
  end
  return B
end
function E.bezout(a, b)
  local L, g = E.steps(a, b)
  if #L == 0 then return g, 1, 0 end
  local B = E.back(L)
  return g, B[#B].s, B[#B].t
end
function E.table(a, b)
  local L = { { r = a, s = 1, t = 0 }, { r = b, s = 0, t = 1 } }
  while L[#L].r ~= 0 do
    local u, v = L[#L - 1], L[#L]
    v.q = u.r // v.r
    L[#L + 1] = { r = u.r % v.r, s = u.s - v.q * v.s, t = u.t - v.q * v.t }
  end
  return L, L[#L - 1]
end
function E.subtractions(a, b)
  local L = { { a, b } }
  while a > 0 and b > 0 and #L < 1000 do
    if a >= b then a = a - b else b = b - a end
    L[#L + 1] = { a, b }
  end
  return L
end
function E.count(a, b)
  local L, g = E.steps(max(a, b), min(a, b))
  local n = 0
  for _, e in ipairs(L) do n = n + e.q end
  return g, #L, n
end
function E.fraction(n, d)
  local c = {}
  while d ~= 0 do c[#c + 1] = n // d; n, d = d, n % d end
  return c
end
function E.root(n, k)
  local a0 = floor(math.sqrt(n))
  while a0 * a0 > n do a0 = a0 - 1 end
  while (a0 + 1) * (a0 + 1) <= n do a0 = a0 + 1 end
  local c = { a0 }
  if a0 * a0 == n then return c, 0 end
  local m, d, a, period = 0, 1, a0, 0
  repeat
    m = d * a - m
    d = (n - m * m) // d
    a = (a0 + m) // d
    period = period + 1
    if #c < k then c[#c + 1] = a end
  until a == 2 * a0
  for i = #c + 1, k do c[i] = c[i - period] end
  return c, period
end
function E.real(x, k)
  local c, e = {}, 1e-15 * max(1, abs(x))                 -- e: Unsicherheit der Zahl
  for i = 1, k do
    local a = floor(x + e)
    c[i] = math.tointeger(a)
    local r = x - a
    if r <= 2 * e then break end
    x, e = 1 / r, e / (r * r)
    if e > 0.01 then break end
  end
  return c
end
function E.convergents(c)
  local L, p0, q0, p1, q1 = {}, 0, 1, 1, 0
  for i, a in ipairs(c) do
    p0, q0, p1, q1 = p1, q1, a * p1 + p0, a * q1 + q0
    L[i] = { p = p1, q = q1 }
  end
  return L
end
function E.squares(a, b)
  local S, x, y, w, h, k = {}, 0, 0, a, b, 0
  while w > 0 and h > 0 do
    k = k + 1
    if w >= h then
      for _ = 1, w // h do S[#S + 1] = { x = x, y = y, size = h, step = k } x = x + h end
      w = w % h
    else
      for _ = 1, h // w do S[#S + 1] = { x = x, y = y, size = w, step = k } y = y + w end
      h = h % w
    end
  end
  return S, k
end

-- Kette: a = q * b + r, die Zahlen stehen spaltenweise untereinander
function E.draw(o, L, opt)
  local st, tex, sol = opt.style, opt.tex, opt.sol
  local W = { a = 0, q = 0, b = 0, r = 0 }
  for _, e in ipairs(L) do for k in pairs(W) do W[k] = max(W[k], opt.width(tex(e[k])) + 0.12) end end
  local h = opt.height or 0.7
  local x = {}
  x.a = W.a
  x.q = x.a + 0.6 + W.q
  x.b = x.q + 0.4 + W.b
  x.r = x.b + 0.6 + W.r
  local function put(k, i, s, extra, hide)
    if hide and not sol then return end
    o:node(st .. " number, anchor=base east" .. (extra or "") .. (hide and ", " .. (opt.solution or "arith solution") or ""), { x[k], -(i - 1) * h }, "$" .. s .. "$")
  end
  for i, e in ipairs(L) do
    o:stage(i)
    local y = -(i - 1) * h
    local last = i == #L - 1 or #L == 1
    for _, k in ipairs { "a", "q", "b", "r" } do       -- Kaestchen hinter den Luecken
      if opt.hide(i, k) and (i > 1 or k == "q" or k == "r") then o:rect(st .. " box", x[k] - W[k] + 0.02, y - 0.14, x[k] + 0.03, y + 0.36) end
    end
    if last then
      local k = #L == 1 and "b" or "r"
      if not opt.hide(i, k) or sol then o:rect(st .. " gcd", x[k] - W[k], y - 0.15, x[k] + 0.05, y + 0.37) end
    end
    put("a", i, tex(e.a), nil, i > 1 and opt.hide(i, "a"))
    o:node(st .. " number, anchor=base", { x.a + 0.3, y }, "$=$")
    put("q", i, tex(e.q), nil, opt.hide(i, "q"))
    o:node(st .. " number, anchor=base", { x.q + 0.18, y }, "$\\cdot$")
    put("b", i, tex(e.b), nil, i > 1 and opt.hide(i, "b"))
    o:node(st .. " number, anchor=base", { x.b + 0.3, y }, "$+$")
    put("r", i, tex(e.r), nil, opt.hide(i, "r"))
    if opt.arrows and i < #L then
      o:stage(i + 1)
      o:line(st .. " arrow", { x.b - W.b / 2, y - 0.16 }, { x.a - W.a / 2 + 0.25, y - h + 0.34 })
      o:line(st .. " arrow", { x.r - W.r / 2, y - 0.16 }, { x.b - W.b / 2 + 0.25, y - h + 0.34 })
    end
  end
  o:track(0, 0.4) o:track(x.r + 0.1, -(#L - 1) * h - 0.2)
  return x.r, -(#L - 1) * h
end
-- Vielfachsumme durch Rueckwaertseinsetzen, eine Zeile je Schritt
function E.sum(e, L, tex)
  local a, b = L[e.i].a, L[e.i].b
  local function term(c, v) return tex(abs(c)) .. "\\cdot " .. tex(v) end
  if e.s == 0 then return (e.t < 0 and "-" or "") .. term(e.t, b) end
  return (e.s < 0 and "-" or "") .. term(e.s, a) .. (e.t < 0 and "-" or "+") .. term(e.t, b)
end
function E.drawback(o, L, g, x, y, opt)
  local st, tex = opt.style, opt.tex
  local h = opt.height or 0.7
  local w = opt.width(tex(g))
  for k, e in ipairs(E.back(L)) do
    o:stage(#L + k)
    local s = E.sum(e, L, tex)
    if k == 1 then o:node(st .. " number, anchor=base east", { x + w, y }, "$" .. tex(g) .. "$") end
    o:node(st .. " number, anchor=base west", { x + w + 0.12, y - (k - 1) * h }, "${}={}$" .. (opt.blank and opt.box("$" .. s .. "$") or "$" .. s .. "$"))
    o:track(x + w + 0.7 + (opt.width(s) + 0.2) * (opt.blank and 1.5 or 1), y - (k - 1) * h - 0.2)
  end
end

-- Rechteck a x b, ausgelegt mit moeglichst grossen Quadraten
function E.drawsquares(o, a, b, opt)
  local st, tex = opt.style, opt.tex
  local c = opt.width_cm / max(a, b)
  local S, n = E.squares(a, b)
  local W, H = a * c, b * c
  if not opt.blank or opt.sol then
    for _, q in ipairs(S) do
      o:stage(q.step)
      local x, y, d = q.x * c, H - q.y * c, q.size * c
      local style = q.step == n and st .. " square last" or st .. " square " .. ((q.step - 1) % 3 + 1)
      o:rect(st .. " square, " .. style, x, y - d, x + d, y)
      local t = tex(q.size)
      if opt.labels and d > opt.width(t) + 0.12 and d > 0.36 then
        if opt.gap then t = opt.box("$" .. t .. "$") else t = "$" .. t .. "$" end
        if not opt.gap or d > 1 then o:node(st .. " label" .. (opt.blank and ", " .. (opt.solution or "arith solution") or ""), { x + d / 2, y - d / 2 }, t) end
      end
    end
  end
  o:stage(1)
  o:rect(st .. " outline", 0, 0, W, H)
  o:node(st .. " label, anchor=south", { W / 2, H + 0.08 }, "$" .. tex(a) .. "$")
  o:node(st .. " label, anchor=east", { -0.1, H / 2 }, "$" .. tex(b) .. "$")
  o:track(-0.1 - opt.width(tex(b)) - 0.1, H + 0.5)
  return W, H, n
end
return E
