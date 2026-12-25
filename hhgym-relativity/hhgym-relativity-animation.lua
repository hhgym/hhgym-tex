-- hhgym-relativity-animation.lua -- Bibliothek animation von hhgym-relativity:
-- wandernde Linie der Gleichzeitigkeit
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D = T.K, T.D
local cmd, str, join, num = T.cmd, T.str, T.join, T.I.num

-- \relNow{Zeit}: was im System frame zu dieser Zeit gleichzeitig ist; Punkte auf allen
-- Weltlinien und Lichtsignalen, cover verdeckt die Zukunft
cmd.now = { opts = D.set("cover;dots;line") }
function cmd.now.build(W, m, a)
  local F = T.frame(W, m)
  return { F = F, t = num(a[1], 0) * W.c }
end
function cmd.now.draw(W, e, m, rest, o)
  local R, F = T.R, e.F
  local a, b = R.fromsys(F, { -W.big, e.t }), R.fromsys(F, { W.big, e.t })
  local p, q = T.disp(W, a), T.disp(W, b)
  if K.bool(m.cover, false) then
    local dx, dy = q[1] - p[1], q[2] - p[2]
    local l = math.sqrt(dx * dx + dy * dy)
    dx, dy = dx / l, dy / l
    local s = T.disp(W, R.fromsys(F, { 0, e.t }))
    local r = T.halfplane(T.rect(W.box), dy, -dx, dy * s[1] - dx * s[2])
    if #r > 2 then o:poly("rel cover", r, true) end
  end
  if K.bool(m.line, true) then
    local z = T.trace(W, o, join("rel now", F.style, rest), { a, b })
    T.endlabel(o, m, z, str(m.label), join("rel label", F.style, rest))
  end
  if not K.bool(m.dots, true) then return end
  local N = { pts = { a, b } }
  local function dot(L, style)
    local z = T.meet(W, L, N)
    z = z and T.disp(W, z)
    if z and T.inside(W, z) then o:node(join("rel now dot", style), z, "") end
  end
  local names = {}
  for n in pairs(W.lines) do names[#names + 1] = n end
  table.sort(names)
  for _, n in ipairs(names) do local L = W.lines[n]; dot(L, L.frame and L.frame.style) end
  for _, s in ipairs(W.signals) do dot({ pts = s }, "rel light dot") end
end
end
