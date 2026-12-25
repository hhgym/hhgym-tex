-- hhgym-relativity-blackholes.lua -- Bibliothek blackholes von hhgym-relativity: rotierende
-- (Kerr) und geladene (Reissner-Nordstroem) Schwarze Loecher
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Laengen in r_s = 2GM/c^2, also M = 1/2. spin a = 0..1 (Bruchteil des groessten Drehimpulses),
-- charge q = 0..1 (Bruchteil der groessten Ladung).
return function(T)
local K = T.K
local cmd, str, num, warn, join = T.cmd, T.str, T.I.num, T.I.warn, T.join
local sqrt, abs, min, max, floor, pi = math.sqrt, math.abs, math.min, math.max, math.floor, math.pi
local sin, cos, acos, rad, log, atan2 = math.sin, math.cos, math.acos, math.rad, math.log, math.atan
local P, G = T.parts(), T.gravityparts
local caption, plane, curve, legend, ellipse, new, rn = P.caption, P.plane, P.curve, P.legend, P.ellipse, P.new, P.rn
local bool = K.bool
local function choice(...) return P.choice(warn, ...) end
local function share(m, key, d)               -- 0 .. 1
  local a = num(m[key], d)
  if abs(a) > 1 then warn(key .. " muss zwischen -1 und 1 liegen"); a = a > 0 and 1 or -1 end
  return a end

------------------------------------------------------------------------
-- Radien
------------------------------------------------------------------------
local function horizons(a) local w = sqrt(1 - a * a) return (1 + w) / 2, (1 - w) / 2 end
local function ergo(a, th) return (1 + sqrt(max(0, 1 - (a * cos(th)) ^ 2))) / 2 end
-- innerste stabile Kreisbahn (Bardeen, Press, Teukolsky 1972); a < 0: gegenlaeufig
local function isco(a)
  local b = abs(a)
  local z1 = 1 + (1 - b * b) ^ (1 / 3) * ((1 + b) ^ (1 / 3) + (1 - b) ^ (1 / 3))
  local z2 = sqrt(3 * b * b + z1 * z1)
  return (3 + z2 - (a < 0 and -1 or 1) * sqrt(max(0, (3 - z1) * (3 + z1 + 2 * z2)))) / 2 end
local function photon(a) return 1 + cos(2 / 3 * acos(-max(-1, min(1, a)))) end
T.calcs["spin horizon"] = function(m) return (horizons(share(m, "spin", 0.9))) end
T.calcs["spin inner horizon"] = function(m) return (select(2, horizons(share(m, "spin", 0.9)))) end
T.calcs["spin ergosphere"] = function(m) return ergo(share(m, "spin", 0.9), rad(num(m.angle, 90))) end
T.calcs["spin last orbit"] = function(m) return isco(share(m, "spin", 0.9)) end
T.calcs["spin photon orbit"] = function(m) return photon(share(m, "spin", 0.9)) end
T.calcs["charge horizon"] = function(m) return (horizons(share(m, "charge", 0.9))) end
T.calcs["charge inner horizon"] = function(m) return (select(2, horizons(share(m, "charge", 0.9)))) end

------------------------------------------------------------------------
-- \relErgosphere: Schnitt laengs der Achse; Kerr-Schild-Koordinaten:
-- Abstand von der Achse sqrt(r^2+a^2) sin(theta), Hoehe r cos(theta)
------------------------------------------------------------------------
new("ergosphere", "spin;size;labels;rings;names;text")
function cmd.ergosphere.draw(W, _, m, rest, o)
  local s, de = share(m, "spin", 0.95), W.lang == "de"
  local a, k = abs(s) / 2, num(m.size, 2.2)
  local rp, ri = horizons(s)
  local function surface(style, fn)
    local q = {}
    for i = 0, 120 do local th = 2 * pi * i / 120
      local r = fn(th)
      q[#q + 1] = { k * sqrt(r * r + a * a) * sin(th), k * r * cos(th) } end
    o:poly(style, q, true) end
  local n = P.names(m, de and "Ergosphäre,Horizont,innerer Horizont,Ringsingularität" or "ergosphere,horizon,inner horizon,ring singularity")
  local top = k * ergo(s, 0)
  o:stage(3); surface("rel ergosphere", function(th) return ergo(s, th) end)
  o:stage(1); surface("rel hole region", function() return rp end)
  o:stage(2); if ri > 1e-3 then surface("rel inner region", function() return ri end) end
  o:stage(1)
  o:line("rel spin axis", { 0, -top - 0.35 }, { 0, top + 0.6 })
  if s ~= 0 then
    local d = s > 0 and 1 or -1
    o:param("rel spin", function(z) return 0.3 * cos(z), top + 0.35 + 0.1 * sin(z) end, function(z) return -0.3 * sin(z), 0.1 * cos(z) end, d > 0 and rad(130) or rad(50), d > 0 and rad(410) or rad(-230), 6) end
  o:stage(2)
  for _, z in ipairs{ -1, 1 } do o:node("rel ring point", { z * k * a, 0 }, "") end
  if bool(m.labels, true) then
    local x = k * sqrt(1 + a * a) + 0.55
    local L = { { 3, n[1], 0.62, function() local th = rad(68) local r = ergo(s, th) return { k * sqrt(r * r + a * a) * sin(th) - 0.05, k * r * cos(th) } end },
      { 1, n[2], 0.2, function() local th = rad(80) return { k * sqrt(rp * rp + a * a) * sin(th) - 0.05, k * rp * cos(th) } end },
      { 2, n[3], -0.25, function() local th = rad(100) return { k * sqrt(ri * ri + a * a) * sin(th), k * ri * cos(th) } end },
      { 2, n[4], -0.7, function() return { k * a, 0 } end } }
    for _, l in ipairs(L) do if l[2] ~= "" and not (ri <= 1e-3 and l[3] == -0.25) then
      o:stage(l[1]); local p, y = l[4](), l[3] * k / 1.6
      o:line("rel pointer", p, { x, y }); o:node("rel text,right", { x, y }, l[2]) end end end
  local t = "$a=" .. rn(s) .. "$"
  o:stage(1); caption(o, m, W, 0, -top - 0.4, t, t)
end

------------------------------------------------------------------------
-- \relDragging: Aequatorebene von oben. Wellenfront eines Blitzes nach kurzer Zeit:
-- g = eta + H l l, H = 1/r: Ellipse, Mitte -H/(1+H) l, Halbachsen 1/(1+H) laengs l, 1/sqrt(1+H) quer
------------------------------------------------------------------------
new("dragging", "spin;size;at;count;flash;fall;start;labels;names;text")
function cmd.dragging.draw(W, _, m, rest, o)
  local s, de = share(m, "spin", 0.95), W.lang == "de"
  local d = s < 0 and -1 or 1                  -- a < 0: Spiegelbild
  local a, k = abs(s) / 2, num(m.size, 1.5)
  local rp, ri = horizons(s)
  local function R(r) return k * sqrt(r * r + a * a) end
  local zero = { 0, 0 }
  local n = P.names(m, de and "Ergosphäre,Horizont" or "ergosphere,horizon")
  o:stage(2); ellipse(o, "rel ergosphere", zero, R(1), R(1))
  o:stage(1); ellipse(o, "rel hole region", zero, R(rp), R(rp))
  if ri > 1e-3 then ellipse(o, "rel inner region", zero, R(ri), R(ri)) end
  if a > 0 then ellipse(o, "rel ring", zero, k * a, k * a) else o:node("rel ring point", zero, "") end
  o:stage(3)
  local size, count = num(m.flash, 0.26), max(1, floor(num(m.count, 8) + 0.5))
  local list = T.I.list(m.at or ("0.8,1.35,2"))
  local far = 1
  for j, r in ipairs(list) do if r > ri then
    far = max(far, r)
    local H, T2 = 1 / r, r * r + a * a
    for i = 0, count - 1 do
      local z = 2 * pi * (i + (j % 2) / 2) / count
      local rho = sqrt(T2)
      local x, y = rho * cos(z), rho * sin(z)
      local lx, ly = (r * x + a * y) / T2, (r * y - a * x) / T2
      local c, u, v = -H / (1 + H), 1 / (1 + H), 1 / sqrt(1 + H)
      local function at(q) local p1, p2 = c + u * cos(q), v * sin(q)
        return k * (x + size * (p1 * lx - p2 * ly)), d * k * (y + size * (p1 * ly + p2 * lx)) end
      o:param(r < rp and "rel front,rel front caught" or r < 1 and "rel front,rel front dragged" or "rel front", at,
        function(q) local p1, p2 = -u * sin(q), v * cos(q) return k * size * (p1 * lx - p2 * ly), d * k * size * (p1 * ly + p2 * lx) end, 0, 2 * pi, 8)
      o:node("rel flash point", { k * x, d * k * y }, "") end end end
  if bool(m.fall, true) then                   -- freier Fall ohne Drehimpuls, spiralt mit
    o:stage(4)
    local r0, q, N = max(1.1, num(m.start, 2.6)), {}, 300
    far = max(far, r0)
    local z, h = rad(100), r0 / N
    for i = 0, N do
      local r = max(1e-6, r0 - i * h)
      local T2 = r * r + a * a
      q[#q + 1] = { k * sqrt(T2) * cos(z), d * k * sqrt(T2) * sin(z) }
      local rm = max(1e-6, r - h / 2)
      local tm = rm * rm + a * a
      local w = sqrt(rm / tm)
      z = z + h * a / tm * w / (1 + w) end
    o:poly("rel fall", q); end
  if s ~= 0 then o:stage(1)
    local r = R(far) + 0.35
    local z1, z2 = rad(-65), rad(-25)
    if d < 0 then z1, z2 = z2, z1 end
    o:param("rel spin", function(z) return r * cos(z), r * sin(z) end, function(z) return -r * sin(z), r * cos(z) end, z1, z2, 3) end
  if bool(m.labels, true) then
    local x = R(far) + 0.6
    for _, l in ipairs{ { 2, n[1], R(1), 0.95 }, { 1, n[2], R(rp), 0.4 } } do if l[2] ~= "" then
      o:stage(l[1]); local z = rad(14)
      o:line("rel pointer", { l[3] * cos(z), l[3] * sin(z) }, { x, l[4] }); o:node("rel text,right", { x, l[4] }, l[2]) end end end
  local t = "$a=" .. rn(s) .. "$"
  o:stage(1); caption(o, m, W, 0, -R(far) - 0.45, t, t)
end

------------------------------------------------------------------------
-- \relSpinCurve: Horizonte und besondere Bahnen ueber dem Drehimpuls (Aequatorebene)
------------------------------------------------------------------------
new("spincurve", "width;height;max;mark;labels")
function cmd.spincurve.draw(W, _, m, rest, o)
  local de, w, h, top = W.lang == "de", num(m.width, 7), num(m.height, 5.5), num(m.max, 4.8)
  local X, Y = plane(o, w, h, 1, top, "$a$", "$\\frac{r}{r_s}$", 0.2, 1)
  local L = { { "rel spin curve 5", de and "letzte stabile Bahn, gegenläufig" or "last stable orbit, retrograde", function(a) return isco(-a) end },
    { "rel spin curve 5,densely dashed", de and "letzte stabile Bahn, gleichläufig" or "last stable orbit, prograde", isco },
    { "rel spin curve 4", de and "Lichtbahn, gegenläufig" or "light orbit, retrograde", function(a) return photon(-a) end },
    { "rel spin curve 4,densely dashed", de and "Lichtbahn, gleichläufig" or "light orbit, prograde", function(a) return photon(a) end },
    { "rel spin curve 3", de and "Rand der Ergosphäre" or "edge of the ergosphere", function() return 1 end },
    { "rel spin curve 1", de and "Horizont" or "horizon", function(a) return (horizons(a)) end },
    { "rel spin curve 2", de and "innerer Horizont" or "inner horizon", function(a) return (select(2, horizons(a))) end } }
  local I = {}
  for i, l in ipairs(L) do
    o:stage(i + 1)
    -- bei a = 1 senkrechte Tangente: dort dichter abtasten
    curve(o, "rel spin curve," .. l[1], X, Y, function(z) local a = 1 - (1 - z) ^ 3 return a, l[3](a) end, 0, 1, 1.0001, top)
    I[i] = { "rel spin curve," .. l[1], l[2], at = i + 1 } end
  if m.mark ~= nil then o:stage(1); local a = min(1, abs(num(m.mark, 0.7))); o:line("rel readoff", { X(a), 0 }, { X(a), h }) end
  if bool(m.labels, true) then legend(o, w + 0.6, h, I) end
end

------------------------------------------------------------------------
-- \relChargedCones: Lichtkegel am geladenen Loch, einlaufende Eddington-Koordinaten
------------------------------------------------------------------------
new("chargedcones", "charge;max;time;width;at;rays;size;names;text")
function cmd.chargedcones.draw(W, _, m, rest, o)
  local q, de = abs(share(m, "charge", 0.8)), W.lang == "de"
  local rmax, tmax, w = max(1.2, num(m.max, 2.4)), num(m.time, 1.8), num(m.width, 8)
  local k = w / rmax
  local h = tmax * k
  local B = { 0, 0, w, h }
  local rp, ri = horizons(q)
  local function F(r) return 1 - 1 / r + q * q / (4 * r * r) end
  o:rect("rel hole region", ri * k, 0, rp * k, h)
  o:rect("rel inner region", 0, 0, ri * k, h)
  local gap = num(m.rays, 0.6)
  local function tout(r)                       -- auslaufender Strahl: 2 Integral(1/F) - r
    if rp - ri < 1e-6 then return 2 * (r + 2 * rp * log(abs(r - rp)) - rp * rp / (r - rp)) - r end
    return 2 * (r + (rp * rp * log(abs(r - rp)) - (ri > 0 and ri * ri * log(abs(r - ri)) or 0)) / (rp - ri)) - r end
  if gap > 0 then
    o:stage(2)
    local lim = { { rp, rmax } }
    if rp - ri > 1e-6 then lim[2] = { ri, rp } end
    if ri > 1e-6 then lim[3] = { 0, ri } end
    for n = -30, 30 do
      G.inbox(o, B, "rel ray in", { { 0, (n * gap + rmax) * k }, { w, n * gap * k } })
      for _, l in ipairs(lim) do
        local pts, c = {}, tout((l[1] + l[2]) / 2)
        for i = 0, 160 do
          local z = 1 / (1 + math.exp(-14 + 28 * i / 160))
          local r = l[1] + (l[2] - l[1]) * z
          if r > l[1] and r < l[2] then pts[#pts + 1] = { r * k, (tout(r) - c + n * gap) * k } end end
        G.inbox(o, B, "rel ray out", pts) end end end
  o:stage(1); plane(o, w, h, rmax, tmax, "$\\frac{r}{r_s}$", "$\\bar t$ in $\\frac{r_s}{c}$", 0.5, 0.5)
  local top = {}
  for i = 0, 60 do top[#top + 1] = { 0, h * i / 60 } end
  G.zigzag(o, { -1, 0, 1, h }, "rel singularity", top)
  o:line("rel event horizon", { rp * k, 0 }, { rp * k, h })
  if ri > 1e-6 and rp - ri > 1e-6 then o:line("rel event horizon", { ri * k, 0 }, { ri * k, h }) end
  local n = P.names(m, "$r_-$,$r_+$")
  if ri > 1e-6 and n[1] ~= "" and rp - ri > 0.02 then o:node("rel clock label,above", { ri * k, h }, n[1]) end
  if n[2] ~= "" then o:node("rel clock label,above", { rp * k, h }, n[2]) end
  o:stage(3)
  local def = {}
  if ri > 0.15 then def[1] = ri * 0.75 end
  if rp - ri > 0.05 then def[#def + 1] = (ri + rp) / 2 end
  def[#def + 1] = rp; for _, r in ipairs{ rp + 0.4, rp + 1.1 } do def[#def + 1] = r end
  for _, r in ipairs(m.at and T.I.list(m.at) or def) do if r > 0 and r <= rmax then
    local g = F(r)
    for _, t in ipairs{ 0.18, 0.62 } do G.cone(o, { r * k, t * h }, { -1, 1 }, { g / 2, 1 - g / 2 }, num(m.size, 0.55)) end end end
  local t = "$q=" .. rn(q) .. "$"
  o:stage(1); caption(o, m, W, w / 2, -0.55, t, t)
end

------------------------------------------------------------------------
-- \relPenroseTower: Loch mit zwei Horizonten, ein Stueck des unendlichen Turms (schematisch)
------------------------------------------------------------------------
new("penrosetower", "kind;size;fall;cones;labels;names;text")
function cmd.penrosetower.draw(W, _, m, rest, o)
  local de = W.lang == "de"
  local kind = choice("kind", str(m.kind, "rotating"), "rotating;charged")
  local k = num(m.size, 1.6)
  local function Q(x, y) return { x * k, y * k } end
  local lab = bool(m.labels, true)
  local n = P.names(m, de and "unsere Welt,andere Welt,neue Welt" or "our world,other world,new world")
  o:poly("rel hole region", { Q(0, 0), Q(1, 1), Q(0, 2), Q(-1, 1) }, true)
  o:stage(2); o:poly("rel inner region", { Q(1, 1), Q(0, 2), Q(1, 3) }, true); o:poly("rel inner region", { Q(-1, 1), Q(0, 2), Q(-1, 3) }, true)
  o:stage(1)
  for _, s in ipairs{ -1, 1 } do
    o:line("rel infinity", Q(s, 1), Q(2 * s, 0)); o:line("rel infinity", Q(2 * s, 0), Q(s, -1))
    o:line("rel event horizon", Q(0, 0), Q(s, 1)); o:line("rel event horizon", Q(0, 0), Q(s, -1))
    o:stage(2); o:line("rel cauchy horizon", Q(s, 1), Q(0, 2)); o:line("rel cauchy horizon", Q(0, 2), Q(s, 3))
    local q = {} for i = 0, 60 do q[#q + 1] = Q(s, 1 + 2 * i / 60) end
    G.zigzag(o, { -99, -99, 99, 99 }, "rel singularity", q)
    o:stage(3)
    o:line("rel event horizon", Q(s, 3), Q(0, 4)); o:line("rel infinity", Q(s, 3), Q(2 * s, 4)); o:line("rel event horizon", Q(0, 4), Q(s, 5)); o:line("rel infinity", Q(2 * s, 4), Q(s, 5))
    o:stage(1) end
  if bool(m.fall, true) then                   -- schematische Weltlinie, ueberall steiler als 45 Grad
    o:stage(4)
    local c = { { 1, -1 }, { 0.93, -0.5 }, { 0.78, 0.05 }, { 0.62, 0.6 }, { 0.5, 1.1 }, { 0.44, 1.6 }, { 0.46, 2.05 }, { 0.5, 2.5 }, { 0.58, 3 }, { 0.74, 3.6 }, { 0.92, 4.3 }, { 1, 5 } }
    local q = {}
    for i = 1, #c - 1 do                       -- Catmull-Rom
      local p0, p1, p2, p3 = c[max(1, i - 1)], c[i], c[i + 1], c[min(#c, i + 2)]
      for j = 0, 11 do local z = j / 12
        local r = {}
        for d = 1, 2 do r[d] = 0.5 * (2 * p1[d] + (p2[d] - p0[d]) * z + (2 * p0[d] - 5 * p1[d] + 4 * p2[d] - p3[d]) * z * z + (3 * p1[d] - p0[d] - 3 * p2[d] + p3[d]) * z ^ 3) end
        q[#q + 1] = Q(r[1], r[2]) end end
    q[#q + 1] = Q(1, 5); o:poly("rel fall", q) end
  if bool(m.cones, false) then o:stage(5)
    for _, p in ipairs{ { 1.4, 0 }, { -0.3, 1 }, { -0.75, 2 } } do G.cone(o, Q(p[1], p[2]), { -1, 1 }, { 1, 1 }, 0.3) end end
  if lab then
    local function text(st, x, y, t, s) o:stage(st); if t ~= "" then o:node("rel text," .. (s or ""), Q(x, y), t) end end
    text(1, 2, 0, n[1], "right"); text(1, -2, 0, n[2], "left"); text(3, 2, 4, n[3], "right"); text(3, -2, 4, n[3], "left")
    text(1, 0.5, 0.5, "$r_+$", "rotate=45,above,inner sep=1pt"); text(1, -0.5, 0.5, "$r_+$", "rotate=-45,above,inner sep=1pt")
    text(2, -0.5, 1.5, "$r_-$", "rotate=45,above,inner sep=1pt"); text(2, -0.5, 2.5, "$r_-$", "rotate=-45,above,inner sep=1pt")
    text(2, 1.06, 2, kind == "charged" and "$r=0$" or (de and "Ring" or "ring"), "relred,right"); text(2, -1.06, 2, kind == "charged" and "$r=0$" or (de and "Ring" or "ring"), "relred,left")
  end
  o:stage(1); caption(o, m, W, 0, -k - 0.1, nil, nil)
end
end
