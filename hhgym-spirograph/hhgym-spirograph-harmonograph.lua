-- hhgym-spirograph-harmonograph.lua -- Bibliothek harmonograph: gedaempfte
-- Pendelschwingungen und Lissajous-Figuren
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local cos, sin, pi, abs, max, min, ceil, exp, log =
  math.cos, math.sin, math.pi, math.abs, math.max, math.min, math.ceil, math.exp, math.log

local lcm = require("hhgym-cas-real").lcm

return function(H)
  -- Pendel: { Ax, Ay, f, px, py, d }:  x = Ax sin(2 pi f t + px) e^{-d t} usw.
  -- Drehtisch: Drehrate rho (Umdrehungen je Zeiteinheit)
  local function motion(P, rho)
    local om = 2 * pi * rho
    return function(t)
      local x, y, u, v = 0, 0, 0, 0
      for _, p in ipairs(P) do
        local w, e = 2 * pi * p[3], exp(-p[6] * t)
        local a, b = w * t + p[4], w * t + p[5]
        x, u = x + p[1] * e * sin(a), u + p[1] * e * (w * cos(a) - p[6] * sin(a))
        y, v = y + p[2] * e * sin(b), v + p[2] * e * (w * cos(b) - p[6] * sin(b))
      end
      if om == 0 then return x, y, u, v end
      local c, s = cos(om * t), -sin(om * t)
      u, v = u + om * y, v - om * x
      return c * x - s * y, s * x + c * y, c * u - s * v, s * u + c * v
    end
  end
  -- Zeit bis zum Schliessen (alle Frequenzen rational), 1 falls keine Schwingung
  local function period(F)
    local L, G = 1, 0
    for _, f in ipairs(F) do
      local _, q = H.fraction(f, 400)
      L = lcm(L, q)
    end
    for _, f in ipairs(F) do G = H.gcd(G, math.floor(abs(f) * L + 0.5)) end
    return G > 0 and L / G or 1
  end
  local function finish(out, O, P, rho, T, wx, wy)
    local f = motion(P, rho)
    local b = T * O.num("progress", 1)
    local fast = abs(rho)
    for _, p in ipairs(P) do fast = max(fast, abs(p[3]) + abs(rho)) end
    local rate = max(fast, 1e-6) * O.num("samples", 24) * 1.2
    if O.bool("fixed box") then out:box(-wx - 0.05, -wy - 0.05, wx + 0.05, wy + 0.05) end
    if O.bool("show box") then
      out:draw("box", H.newpath():poly({ { -wx, -wy }, { wx, -wy }, { wx, wy }, { -wx, wy } }, true))
    end
    out:value("time", T)
    out:value("length", b > 0 and H.length(f, { 0, b / 3, 2 * b / 3, b }) or 0)
    if O.bool("show curve") and b > 0 then
      H.curve(out, O, f, 0, b, nil, function(s, t) return ceil(abs(t - s) * rate) end, 0)
    end
    return f, b
  end
  function H.commands.harmonograph(out, O)
    local P, F, dmin = {}, {}, math.huge
    local wx, wy = 0, 0
    local function read(key, kind)
      for _, s in ipairs(O.list(key)) do
        local t = {}
        for i, a in ipairs(require("hhgym-base").splittop(s)) do t[i] = H.evalnum(a, 0) end
        local A, f, ph, d = t[1] or 1, t[2] or 1, (t[3] or 0) * pi / 180, t[4] or O.num("damping", 0)
        P[#P + 1] = { kind ~= "y" and A or 0, kind ~= "x" and A or 0, f, kind == "r" and ph + pi / 2 or ph, ph, d }
        F[#F + 1] = f
        dmin = min(dmin, d)
        if kind ~= "y" then wx = wx + abs(A) end
        if kind ~= "x" then wy = wy + abs(A) end
      end
    end
    read("pendulum x", "x"); read("pendulum y", "y"); read("pendulum rotary", "r")
    if #P == 0 then
      local d = O.num("damping", 0.03)
      P = { { 3, 0, 2, 0, 0, d }, { 0, 3, 3.01, 0, pi / 2, d } }
      F, dmin, wx, wy = { 2, 3.01 }, d, 3, 3
    end
    local rho = O.num("table rate", 0)
    if rho ~= 0 then
      F[#F + 1] = rho
      wx = math.sqrt(wx * wx + wy * wy); wy = wx
    end
    -- ohne Daempfung bis zum Schliessen, sonst bis die Schwingung auf 5 % gefallen ist
    local T = dmin > 0 and log(20) / dmin or min(period(F), 200)
    local f, b = finish(out, O, P, rho, O.num("time", T), wx, wy)
    if O.bool("show pen") then
      local x, y = f(b)
      out:draw("pen hole", H.newpath():O(x, y, 0.02 * max(wx, wy)))
    end
  end
  function H.commands.lissajous(out, O, args)
    local a, c = H.evalnum(args[1], 1), H.evalnum(args[2], 1)
    local A, B = O.num("width", 4) / 2, O.num("height", 4) / 2
    local ph, d = O.num("phase", 90) * pi / 180, O.num("damping", 0)
    local T = d > 0 and log(20) / d or period({ a, c })
    local P = { { A, 0, a, ph, 0, d }, { 0, B, c, 0, 0, d } }
    T = O.num("time", T)
    local p, q = H.fraction(a / c)
    out:value("a", p); out:value("b", q)
    local con = O.bool("show construction")
    local gap = 0.5
    if con then
      if O.bool("fixed box") then
        out:box(-A - 2 * B - gap - 0.1, -B - 0.1, A + 0.1, B + 2 * A + gap + 0.1)
      end
      local b = T * O.num("progress", 1)
      local e = exp(-d * b)
      local cx, cy = 0, B + gap + A                      -- Kreis fuer x (oben)
      local dx, dy = -A - gap - B, 0                     -- Kreis fuer y (links)
      local u, v = 2 * pi * a * b + ph, 2 * pi * c * b
      local x1, y1 = cx + A * e * sin(u), cy + A * e * cos(u)
      local x2, y2 = dx + B * e * cos(v), dy + B * e * sin(v)
      out:draw("construction", H.newpath():O(cx, cy, A):O(dx, dy, B))
      out:draw("projector", H.newpath():M(x1, y1):L(x1, y2):L(x2, y2))
      out:draw("pen arm", H.newpath():M(cx, cy):L(x1, y1):M(dx, dy):L(x2, y2))
      out:draw("pen hole", H.newpath():O(x1, y1, 0.02 * (A + B)):O(x2, y2, 0.02 * (A + B)))
    end
    local f, b = finish(out, con and setmetatable({ bool = function(k) return k ~= "fixed box" and O.bool(k) end },
      { __index = O }) or O, P, 0, T, A, B)
    if O.bool("show pen") or con then
      local x, y = f(b)
      out:draw("pen hole", H.newpath():O(x, y, 0.02 * (A + B)))
    end
  end
end
