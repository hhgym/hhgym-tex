-- hhgym-arithmetic-calc-heron.lua -- Heron-Verfahren fuer Quadratwurzeln: rechnen und zeichnen (fuer mehrere Pakete)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   H.start(a)              automatischer Startwert: naechste natuerliche Zahl ueber der Wurzel
--   H.steps(a, x, n)        { {x=, y=, m=}, ... } mit y = a/x und m = (x+y)/2, Brueche aus hhgym-cas-rational
--                           (exakt, solange Zaehler und Nenner in 64 Bit passen, danach Gleitkommazahlen)
--   H.agree(x, a, digits)   x mit digits Nachkommastellen als Text, dazu die Laenge des Anfangs, der mit
--                           der Wurzel aus a uebereinstimmt
--   H.drawsquares(o, L, opt) Rechtecke x mal a/x mit gleichem Flaecheninhalt, die zum Quadrat werden
--     o ist eine Ausgabe von hhgym-base-draw. opt: style (Vorsilbe der Stile), unit (cm je 1), gap (Abstand),
--     label(q, k), labels, width(s)
local H = {}
local Q = require("hhgym-cas-rational")
local max, floor = math.max, math.floor

function H.start(a)
  local r = floor(math.sqrt(Q.value(a)))
  while (r + 1) * (r + 1) <= Q.value(a) do r = r + 1 end
  return Q.new(r + 1)
end
function H.steps(a, x, n)
  local L = {}
  for k = 1, n do
    local y = a / x
    local m = (x + y) / 2
    L[k] = { x = x, y = y, m = m }
    x = m
  end
  return L
end
function H.agree(x, a, digits)
  local s = ("%." .. digits .. "f"):format(Q.value(x))
  local w = ("%.15f"):format(math.sqrt(Q.value(a)))
  local k = 0
  if s:find("^%d+") and #s:match("^%d+") == #w:match("^%d+") then
    while k < #s and s:sub(k + 1, k + 1) == w:sub(k + 1, k + 1) do k = k + 1 end
  end
  if s:sub(k, k) == "." then k = k - 1 end
  return s, k
end
function H.drawsquares(o, L, opt)
  local st, u, x = opt.style, opt.unit, 0
  local low = 0
  for k, e in ipairs(L) do
    local w, h = Q.value(e.x) * u, Q.value(e.y) * u
    o:stage(k)
    o:rect(st .. " rectangle" .. (k == #L and ", " .. st .. " last" or ""), x, 0, x + w, h)
    if opt.labels then
      local a, b = opt.label(e.x, k, "x"), opt.label(e.y, k, "y")
      o:node(st .. " label, anchor=north", { x + w / 2, -0.06 }, a)
      o:node(st .. " label, anchor=west", { x + w + 0.04, h / 2 }, b)
      low = -0.5
      o:track(x + w / 2, low)
      o:track(x + w + 0.15 + opt.width(b), h)
      x = x + w + max(opt.width(b), opt.width(a) / 2 - w / 2) + 0.15
    else x = x + w end
    x = x + opt.gap
  end
  return x - opt.gap, low
end
return H
