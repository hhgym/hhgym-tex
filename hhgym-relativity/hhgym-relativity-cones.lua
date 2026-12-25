-- hhgym-relativity-cones.lua -- Bibliothek cones von hhgym-relativity:
-- Lichtkegel in zwei Raumrichtungen und der Zeit, Weltlinie eines kreisenden Koerpers
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Punkte sind {x, y, t} mit c = 1. Der Lichtkegel ist konvex: erst die Rueckwand, dann
-- was im Kegel liegt, dann die Vorderwand. Ebenen der Gleichzeitigkeit treffen ihn nur
-- in der Spitze und liegen deshalb ganz zwischen Vergangenheit und Zukunft.
return function(T)
local K, D = T.K, T.D
local View = require("hhgym-base-view")
local cmd, str, join, num, warn = T.cmd, T.str, T.join, T.I.num, T.I.warn
local sin, cos, sqrt, abs, pi, rad = math.sin, math.cos, math.sqrt, math.abs, math.pi, math.rad
local P = T.parts()

local function flat() return "frames={S},axes=none,ticks=none,unit=1" end
local function new(name, opts) cmd[name] = { opts = D.set(opts), build = function() return {} end, scene = flat } end
local function view(m, az0, el0, scale)
  local az, el = View.angles(str(m.view, "{" .. az0 .. "}{" .. el0 .. "}"), az0, el0)
  if el < 2 or el > 42 then
    warn("view: Hoehe zwischen 2 und 42 Grad, gegeben " .. K.fmt(el)); el = math.max(2, math.min(42, el)) end
  local V = View.new{ az = az, el = el, scale = scale }
  local function Q(p) local x, y = V.proj(p) return { x, y } end
  return V, Q, rad(az), rad(el)
end
local function arc(Q, c, r, z, a, b)          -- Kreisbogen in der Hoehe z um c
  local q, n = {}, math.max(2, math.ceil(abs(b - a) / (pi / 36)))
  for i = 0, n do local w = a + (b - a) * i / n; q[#q + 1] = Q{ c[1] + r * cos(w), c[2] + r * sin(w), z } end
  return q
end
-- Kegelmantel ab Spitze p, Hoehe h, s = 1 Zukunft, -1 Vergangenheit; front: Vorderwand
local function wall(o, Q, az, el, p, h, s, front, style)
  local b0 = math.acos(math.tan(el) * s)     -- Umriss: Mantel von der Kante gesehen
  local q = front and arc(Q, p, h, p[3] + s * h, az - b0, az + b0) or arc(Q, p, h, p[3] + s * h, az + b0, az - b0 + 2 * pi)
  q[#q + 1] = Q(p)
  o:poly(style, q, true)
end

------------------------------------------------------------------------
-- \relLightCone
------------------------------------------------------------------------
new("lightcone", "part;time;size;view;v;direction;planes;extent;slices;moving slices;hyperboloid;worldline;axes;labels;names;text")
function cmd.lightcone.draw(W, _, m, rest, o)
  local H, de = num(m.time, 2), W.lang == "de"
  local V, Q, az, el = view(m, -65, 20, num(m.size, 1.4))
  local v, d = num(m.v, 0), rad(num(m.direction, 0))
  if abs(v) >= 1 then warn("|v| muss kleiner als c sein"); v = v > 0 and 0.95 or -0.95 end
  local part = str(m.part, "both")
  local future, past = part ~= "past", part ~= "future"
  local dx, dy, g = cos(d), sin(d), 1 / sqrt(1 - v * v)
  local lab = K.bool(m.labels, true)
  local names = K.splittop(str(m.names) or (de and "Zukunft,Vergangenheit" or "future,past"))
  -- von S' nach S: x' in Fahrtrichtung, y' quer dazu
  local function S(xs, ys, ts)
    local x, t = g * (xs + v * ts), g * (ts + v * xs)
    return { x * dx - ys * dy, x * dy + ys * dx, t }
  end
  local w = num(m.extent, 1.25 * H)
  local ax = K.bool(m.axes, true)
  local moving = m.v and v ~= 0
  local showline = K.bool(m.worldline, moving and true or false)

  local function world(s)                    -- Weltlinie im Kegel
    o:stage(4); if showline then
      o:line("rel cone worldline", Q{ 0, 0, 0 }, Q{ s * v * dx * H * 1.12, s * v * dy * H * 1.12, s * H * 1.12 }) end
    o:stage(1); if ax and (s > 0 or past) then
      o:line(s > 0 and "rel axis,rel axis tip" or "rel axis", Q{ 0, 0, 0 }, Q{ 0, 0, s * H * (s > 0 and 1.42 or 1.05) }) end
  end
  -- geschlossene Kurve auf dem Kegel, hinten gestrichelt
  local function loop(style, fn, s)
    local run, state
    local function flush() if run and #run > 1 then o:poly(style .. (state and "" or ",rel hidden slice"), run) end end
    for i = 0, 120 do
      local p = fn(2 * pi * i / 120)
      local front = cos(math.atan(p[2], p[1]) - az) > s * math.tan(el)
      local q = Q(p)
      if state ~= front and run then run[#run + 1] = q; flush(); run = nil end
      state = front
      run = run or {}; run[#run + 1] = q
    end
    flush()
  end
  local function slices(s)
    for _, t in ipairs(T.I.list(m.slices)) do
      if t * s > 0 and abs(t) <= H then
        loop("rel cone slice", function(a) return { abs(t) * cos(a), abs(t) * sin(a), t } end, s) end end
    for _, t in ipairs(T.I.list(m["moving slices"])) do
      if t * s > 0 then
        if g * (1 + abs(v)) * abs(t) > H * (1 + 1e-9) then warn("moving slices: Schnitt ragt aus dem Kegel, time vergroessern")
        else loop("rel cone slice,rel moving slice", function(a) return S(abs(t) * cos(a), abs(t) * sin(a), t) end, s) end
      end end
  end
  local function bowl(s)                     -- Ereignisse mit gleicher Eigenzeit
    for _, tau in ipairs(T.I.list(m.hyperboloid)) do
      if tau > 0 and tau < H then
        local r1 = math.log(H / tau + sqrt((H / tau) ^ 2 - 1))
        local function E(z, a) local r = tau * (math.exp(z) - math.exp(-z)) / 2
          return Q{ r * cos(a), r * sin(a), s * tau * (math.exp(z) + math.exp(-z)) / 2 } end
        for i = 1, 5 do local q = {}
          for j = 0, 72 do q[#q + 1] = E(r1 * i / 5, 2 * pi * j / 72) end
          o:poly("rel hyperboloid", q, true) end
        for j = 0, 11 do local q = {}
          for i = 0, 12 do q[#q + 1] = E(r1 * i / 12, pi * j / 6) end
          o:poly("rel hyperboloid", q) end
      end end
  end
  local list = {}
  local pl = str(m.planes, "S")
  if pl ~= "none" and pl ~= "false" then for _, n in ipairs(K.splittop(pl)) do list[#list + 1] = K.trim(n) end end
  -- Beschriftung rechts neben Kegel und geneigter Ebene
  local right = V.scale * H * 1.05
  for _, n in ipairs(list) do if n == "S'" then
    for _, x in ipairs{ -w, w } do for _, y in ipairs{ -w, w } do
      right = math.max(right, Q{ x, y, v * (x * dx + y * dy) }[1]) end end end end
  local function cone(s)
    o:stage(s > 0 and 2 or 3); wall(o, Q, az, el, { 0, 0, 0 }, H, s, false, "rel cone back," .. (s > 0 and "rel cone future" or "rel cone past"))
    o:stage(5); bowl(s); world(s)
    o:stage(s > 0 and 2 or 3); wall(o, Q, az, el, { 0, 0, 0 }, H, s, true, "rel cone front," .. (s > 0 and "rel cone future" or "rel cone past"))
    o:stage(5); slices(s)
    o:stage(s > 0 and 2 or 3); local z = { 0, 0 }
    if s > 0 then o:poly("rel cone rim", arc(Q, z, H, H, 0, 2 * pi), true)
    else
      local b = pi / 2
      local b0 = math.acos(-math.tan(el))
      o:poly("rel cone rim", arc(Q, z, H, -H, az - b0, az + b0))
      o:poly("rel cone rim,rel hidden slice", arc(Q, z, H, -H, az + b0, az - b0 + 2 * pi)) end
    if lab then
      local n = names[s > 0 and 1 or 2]
      if n and K.trim(n) ~= "" then o:node("rel text,right", { right, Q{ 0, 0, s * H * 0.75 }[2] }, K.trim(n)) end end
  end
  local function plane()
    o:stage(1); for _, n in ipairs(list) do
      if n ~= "S" and n ~= "S'" then warn("planes: S, S' oder none") else
        local q = {}
        for _, c in ipairs{ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
          local x, y = c[1] * w, c[2] * w
          q[#q + 1] = Q{ x, y, n == "S'" and v * (x * dx + y * dy) or 0 } end
        o:poly(n == "S'" and "rel plane,rel moving plane" or "rel plane", q, true)
      end end
    if ax then
      o:line("rel axis,rel axis tip", Q{ 0, 0, 0 }, Q{ w * 1.12, 0, 0 }); o:line("rel axis,rel axis tip", Q{ 0, 0, 0 }, Q{ 0, w * 1.12, 0 })
    end
  end
  if past then cone(-1) end
  plane()
  if future then cone(1) end
  o:stage(1); o:node("rel event", Q{ 0, 0, 0 }, "")
  if ax then
    o:node("rel axis label,below", Q{ w * 1.12, 0, 0 }, "$x$"); o:node("rel axis label,right", Q{ 0, w * 1.12, 0 }, "$y$")
    o:node("rel axis label,left", Q{ 0, 0, H * 1.42 }, "$ct$") end
  if showline and lab and moving and future then
    o:stage(4); local e = Q{ v * dx * H * 1.12, v * dy * H * 1.12, H * 1.12 }
    o:node("rel axis label,rel frame 2,above" .. (e[1] < 0 and " left" or " right"), e, "$ct'$") end
  o:stage(1); P.caption(o, m, W, 0, o.bb[2], nil, nil)
end

------------------------------------------------------------------------
-- \relHelix: Weltlinie eines kreisenden Koerpers mit kleinen Lichtkegeln
------------------------------------------------------------------------
new("helix", "v;radius;turns;count;cone;size;view;past;axes;labels;text")
function cmd.helix.draw(W, _, m, rest, o)
  local v = abs(num(m.v, 0.8))
  if v >= 1 or v == 0 then warn("v muss zwischen 0 und c liegen"); v = 0.8 end
  local r, n = num(m.radius, 1), num(m.turns, 1.25)
  local V, Q, az, el = view(m, -65, 20, num(m.size, 0.75))
  local h, N = num(m.cone, 0.6), math.max(0, math.floor(num(m.count, 6)))
  local a0 = az - pi / 2
  local top = 2 * pi * r * n / v
  local function E(t) local a = a0 + v * t / r return { r * cos(a), r * sin(a), t } end
  local ax = K.bool(m.axes, true)
  o:poly("rel plane", { Q{ -1.6 * r, -1.6 * r, 0 }, Q{ 1.6 * r, -1.6 * r, 0 }, Q{ 1.6 * r, 1.6 * r, 0 }, Q{ -1.6 * r, 1.6 * r, 0 } }, true)
  o:poly("rel cone slice", arc(Q, { 0, 0 }, r, 0, 0, 2 * pi), true)
  local function line(front)                 -- hinter bzw. vor der Zeitachse
    local run = {}
    local function flush() if #run > 1 then o:poly("rel cone worldline", run) end run = {} end
    local k = math.ceil(72 * n)
    for i = 0, k do
      local p = E(top * i / k)
      if (cos(math.atan(p[2], p[1]) - az) > 0) == front then run[#run + 1] = Q(p)
      else if #run > 0 then run[#run + 1] = Q(p) end flush() end
    end
    flush()
  end
  local function cones(front)
    for i = 0, N - 1 do
      local p = E(top * (N > 1 and i / (N - 1) or 0) * 0.94)
      if (cos(math.atan(p[2], p[1]) - az) > 0) == front then
        if K.bool(m.past, false) then
          wall(o, Q, az, el, p, h, -1, true, "rel cone front,rel cone past") end
        wall(o, Q, az, el, p, h, 1, false, "rel cone back,rel cone future")
        wall(o, Q, az, el, p, h, 1, true, "rel cone front,rel cone future")
        o:poly("rel cone rim", arc(Q, p, h, p[3] + h, 0, 2 * pi), true)
        o:node("rel event,rel frame 2,minimum size=3pt", Q(p), "")
      end end
  end
  o:stage(2); line(false); o:stage(3); cones(false)
  o:stage(1); if ax then
    o:line("rel axis,rel axis tip", Q{ 0, 0, 0 }, Q{ 0, 0, top + 1.2 * h + 0.6 })
    o:node("rel axis label,left", Q{ 0, 0, top + 1.2 * h + 0.6 }, "$ct$") end
  o:stage(2); line(true); o:stage(3); cones(true)
  o:stage(1); P.caption(o, m, W, 0, o.bb[2], nil, nil)
end
end
