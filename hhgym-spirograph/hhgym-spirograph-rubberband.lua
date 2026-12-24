-- hhgym-spirograph-rubberband.lua -- Bibliothek rubberband: zwei Zahnraeder,
-- dazwischen ein Gummiband, ein Stift am Band zeichnet
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local View = require("hhgym-base-view")
local cos, sin, pi, abs, max, min, ceil = math.cos, math.sin, math.pi, math.abs, math.max, math.min, math.ceil

return function(H)
  local function pair(O, key, a, b)
    local t = O.list(key)
    return t[1] and H.evalnum(t[1], a) or a, t[2] and H.evalnum(t[2], b) or t[1] and H.evalnum(t[1], b) or b
  end
  function H.commands.rubberband(out, O)
    local m = O.num("module", 0.1)
    local Z1, Z2 = pair(O, "gears", 20, 40)
    Z1, Z2 = math.floor(Z1 + 0.5), math.floor(Z2 + 0.5)
    local r1, r2 = m * Z1 / 2, m * Z2 / 2
    local D = r1 + r2                                    -- Achsabstand
    local p1, p2 = pair(O, "pins", 0.8, 0.8)
    p1, p2 = p1 * r1, p2 * r2
    local a1, a2 = pair(O, "pin angles", 180, 0)
    a1, a2 = a1 * pi / 180, a2 * pi / 180
    local q = O.num("band position", 0.5)
    local g = H.gcd(Z1, Z2)
    local auto = Z2 // g                                 -- Umdrehungen von Rad 1
    local full = O.num("turns", auto)
    local b = 2 * pi * full * O.num("progress", 1)
    local w2 = Z1 / Z2                                   -- Rad 1 dreht mit -t, Rad 2 mit +w2 t
    local az, el = View.angles(O.str("view"), -60, 40)
    local V = View.new{ az = az, el = el }
    local top = O.num("gear height", 0.25)
    local hp = top + O.num("pin height", 1)
    local function P(x, y, z) return V.proj({ x - D / 2, y, z }) end
    local function pinA(t) return p1 * cos(a1 - t), p1 * sin(a1 - t) end
    local function pinB(t) return D + p2 * cos(a2 + w2 * t), p2 * sin(a2 + w2 * t) end
    -- Stift = (1-q) A + q B; Bild der Ableitung ohne Verschiebung
    local function f(t)
      local xa, ya = pinA(t)
      local xb, yb = pinB(t)
      local x, y = (1 - q) * xa + q * xb, (1 - q) * ya + q * yb
      local u = (1 - q) * ya - q * w2 * yb
      local v = -(1 - q) * xa + q * w2 * (xb - D)
      local X, Y = P(x, y, top)
      local U, W = V.proj({ u, v, 0 })
      return X, Y, U, W
    end
    out:value("turns", auto)
    out:value("lobes", (Z1 + Z2) // g)
    out:value("gcd", g)
    out:value("R", r1); out:value("r", r2)
    -- Zahnraeder als niedrige Prismen, das hintere zuerst
    local function gearpts(cx, r, Z, phi, phase)
      return H.moved(H.gearpoints{ shape = H.circle(r), Z = Z, m = m, alpha = O.num("pressure angle", 20) * pi / 180,
        teeth = true, profile = O.str("tooth profile"), phase = phase }, cx, 0, phi)
    end
    local function drawgear(cx, r, Z, phi, phase, role)
      local pts
      if O.bool("show teeth") then pts = gearpts(cx, r, Z, phi, phase)
      else
        pts = {}
        for i = 0, 71 do pts[#pts + 1] = { cx + r * cos(i * pi / 36), r * sin(i * pi / 36) } end
      end
      local side = {}
      for i, u in ipairs(pts) do
        local w = pts[i % #pts + 1]
        local nx, ny = w[2] - u[2], u[1] - w[1]
        if nx * V.v[1] + ny * V.v[2] > 0 then
          side[#side + 1] = { u, w, V.depth({ (u[1] + w[1]) / 2, (u[2] + w[2]) / 2, 0 }) }
        end
      end
      table.sort(side, function(A, B) return A[3] < B[3] end)
      if top > 0 and el < 89.9 then
        for _, s in ipairs(side) do
          local x1, y1 = P(s[1][1], s[1][2], 0)
          local x2, y2 = P(s[2][1], s[2][2], 0)
          local x3, y3 = P(s[2][1], s[2][2], top)
          local x4, y4 = P(s[1][1], s[1][2], top)
          out:draw("gear side", H.newpath():poly({ { x1, y1 }, { x2, y2 }, { x3, y3 }, { x4, y4 } }, true))
        end
      end
      local t = {}
      for i, u in ipairs(pts) do t[i] = { P(u[1], u[2], top) } end
      out:draw(role, H.newpath():poly(t, true))
      -- Achse
      t = {}
      for i = 0, 23 do t[#t + 1] = { P(cx + 0.09 * r * cos(i * pi / 12), 0.09 * r * sin(i * pi / 12), top) } end
      out:draw("axle", H.newpath():poly(t, true))
    end
    local function pin(x, y)
      local x1, y1 = P(x, y, top)
      local x2, y2 = P(x, y, hp)
      out:draw("pin", H.newpath():M(x1, y1):L(x2, y2))
      out:draw("pin head", H.newpath():O(x2, y2, 0.06 * min(r1, r2) + 0.02))
    end
    if O.bool("fixed box") then
      local x1, y1, x2, y2 = 1e9, 1e9, -1e9, -1e9
      local function add(X, Y) x1, y1, x2, y2 = min(x1, X), min(y1, Y), max(x2, X), max(y2, Y) end
      for i = 0, 71 do
        local c, s = cos(i * pi / 36), sin(i * pi / 36)
        for _, z in ipairs({ 0, top, hp }) do
          add(P((z == hp and p1 or r1 + m) * c, (z == hp and p1 or r1 + m) * s, z))
          add(P(D + (z == hp and p2 or r2 + m) * c, (z == hp and p2 or r2 + m) * s, z))
        end
      end
      out:box(x1 - 0.15, y1 - 0.15, x2 + 0.15, y2 + 0.15)
    end
    if O.bool("show paper") then
      local e = 0.25 * min(r1, r2) + m
      local rm = max(r1, r2) + e
      local t = { { P(-r1 - e, -rm, 0) }, { P(D + r2 + e, -rm, 0) }, { P(D + r2 + e, rm, 0) }, { P(-r1 - e, rm, 0) } }
      out:draw("paper", H.newpath():poly(t, true))
    end
    if O.bool("show gears") then
      local A = function() drawgear(0, r1, Z1, -b, 0, "gear a") end
      local B = function() drawgear(D, r2, Z2, w2 * b + pi, 0.5, "gear b") end
      if V.v[1] >= 0 then A() B() else B() A() end
    end
    if O.bool("show curve") and b ~= 0 then
      local rate = max(1, w2) * O.num("samples", 24) / (2 * pi) * 1.3
      H.curve(out, O, f, 0, b, nil, function(s, t) return ceil(abs(t - s) * rate) end, 0)
    end
    if O.bool("show band") then
      local xa, ya = pinA(b)
      local xb, yb = pinB(b)
      local x, y = (1 - q) * xa + q * xb, (1 - q) * ya + q * yb
      local first = V.depth({ xa, ya, 0 }) <= V.depth({ xb, yb, 0 })
      if first then pin(xa, ya) pin(xb, yb) else pin(xb, yb) pin(xa, ya) end
      local u1, v1 = P(xa, ya, hp)
      local u2, v2 = P(xb, yb, hp)
      out:draw("band", H.newpath():M(u1, v1):L(u2, v2))
      local s1, t1 = P(x, y, hp)
      local s2, t2 = P(x, y, top)
      out:draw("pencil", H.newpath():M(s1, t1):L(s2, t2))
      out:draw("pen hole", H.newpath():O(s1, t1, 0.05 * min(r1, r2) + 0.02))
    end
  end
end
