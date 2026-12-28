-- hhgym-spirograph-nested.lua -- Bibliothek nested: Raeder in (an) Raedern
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Rad 1 rollt innen im Kranz, Rad k+1 in der Innenverzahnung von Rad k oder
-- aussen an Rad k.  Alle Bewegungen sind gleichfoermig, die Stiftkurve ist also
-- eine Summe von Kreisbewegungen A e^{i(w t + p)}.
local Cu = require("hhgym-base-curves")
local K = require("hhgym-base")
local lcm = require("hhgym-cas-real").lcm
local cos, sin, pi, abs, max, ceil, floor = math.cos, math.sin, math.pi, math.abs, math.max, math.ceil, math.floor

return function(H)
  function H.commands.nested(out, O)
    local m = O.num("module", 0.1)
    local Z0 = H.teethnumber(O, "ring teeth", 96)
    local alpha, prof = O.num("pressure angle", 20) * pi / 180, O.str("tooth profile")
    local teeth = O.bool("show teeth")
    -- Raeder lesen
    local W = {}
    local track, internal = Z0, true          -- Bahn fuer das naechste Rad
    local mode0 = O.str("mode")
    if mode0 ~= "outside" then mode0 = "inside" end
    if mode0 == "outside" then internal = false end
    for i, spec in ipairs(O.list("wheels")) do
      local P = K.parse(spec)
      local z = P.map.teeth or (P.order[1] and P.order[1].v == nil and P.order[1].k)
      z = floor(H.evalnum(z or 24) + 0.5)
      local w = { Z = z, on = track, rate = P.map.rate and H.evalnum(P.map.rate, 1) or 1 }
      w.mode = internal and "inside" or "outside"
      if P.map.outside then w.mode, w.on = "outside", i > 1 and W[i - 1].Z or track end
      if w.mode == "inside" and z >= w.on then
        out:raw("\\spiro@toobig{" .. z .. "}{" .. w.on .. "}%")
        return
      end
      if P.map.inner then
        w.inner = floor(H.evalnum(P.map.inner) + 0.5)
        if w.inner > w.Z - 5 then H.warn("inner=" .. w.inner .. " ist zu gross fuer ein Rad mit "
          .. w.Z .. " Zaehnen (hoechstens Zaehne - 5)") end
        track, internal = w.inner, true
      else track, internal = w.Z, false end
      W[i] = w
    end
    if #W == 0 then H.warn("wheels={...} fehlt"); return end
    -- Kreisbewegungen; T Runden von Rad 1 bis zum Schliessen (Brueche p/q)
    local E, rot, rp, T = {}, 0, 0, 1         -- rot = Drehrate, rp = Anfangswinkel des Koerpers
    local start = O.num("start", 0) * pi / 180
    local function turns(x) local _, q = H.fraction(x) T = lcm(T, q) end
    for i, w in ipairs(W) do
      local R, r = m * w.on / 2, m * w.Z / 2
      -- Aussenverzahnung hat bei Winkel 0 eine Luecke: um einen halben Zahn versetzen
      local d = (w.mode == "outside" and i > 1) and pi / w.on or 0
      local rate = i == 1 and 1 or w.rate
      local k, base = Cu.rollrate(w.mode, R, r)
      local t0 = i == 1 and start or 0
      E[#E + 1] = { w.mode == "inside" and R - r or R + r, rot + rate, rp + d + t0 }
      rp = rp + d + k * t0 + base
      rot = rot + k * rate
      w.rot, w.phase, w.n = rot, rp, #E
      turns(E[#E][2]); turns(rot)
    end
    local last = W[#W]
    local L = { r = m * last.Z / 2, m = m, n = max(1, O.int("hole count", 9)), layout = O.str("hole layout") }
    if last.inner and O.num("pen") == nil then L.r = m * last.inner / 2 end
    local full = O.num("turns", T)
    local tmax = 2 * pi * full
    local b = tmax * O.num("progress", 1)
    local function sumto(n, t)
      local x, y = 0, 0
      for i = 1, n do local e = E[i] x, y = x + e[1] * cos(e[2] * t + e[3]), y + e[1] * sin(e[2] * t + e[3]) end
      return x, y
    end
    local function penof(k)
      local pa, p = O.num("pen angle", 0) * pi / 180, O.num("pen")
      if p then return p * m * last.Z / 2, pa end
      local d, a = H.hole(L, H.evalnum(k))
      return d, a + pa
    end
    local function curve(d, a)
      local n = #E
      return function(t)
        local x, y, u, v = 0, 0, 0, 0
        for i = 1, n + 1 do
          local A, w, p
          if i <= n then A, w, p = E[i][1], E[i][2], E[i][3] else A, w, p = d, last.rot, last.phase + a end
          local c, s = A * cos(w * t + p), A * sin(w * t + p)
          x, y, u, v = x + c, y + s, u - w * s, v + w * c
        end
        return x, y, u, v
      end
    end
    -- Zahl der Boegen: Drehsymmetrie = ggT der Frequenzunterschiede mal T
    local sym, fast = 0, abs(last.rot)
    for i = 1, #E do
      sym = H.gcd(sym, floor(abs(E[i][2] - last.rot) * T + 0.5))
      fast = max(fast, abs(E[i][2]))
    end
    local hs = O.list("holes")
    if #hs == 0 then hs = { "0" } end
    local ld, la = penof(hs[#hs])
    local f = curve(ld, la)
    local N = max(1, fast) * O.num("samples", 24) / (2 * pi) * 1.3
    local n = function(a, c) return ceil(abs(c - a) * N) end
    out:value("turns", T)
    out:value("lobes", sym)
    out:value("d", ld)
    out:value("length", b ~= 0 and H.length(f, { 0, b }) or 0)
    if O.bool("fixed box") then
      local R = 0
      for _, e in ipairs(E) do R = R + e[1] end
      R = R + max(ld, m * (last.Z / 2 + 1))
      if O.bool("show ring") then R = max(mode0 == "inside" and m * Z0 / 2 + H.rim(m, m * Z0 / 2) or 0, R) end
      out:box(-R, -R, R, R)
    end
    local function g(Z, int, phase)
      return { shape = H.circle(m * Z / 2), Z = Z, m = m, alpha = alpha, teeth = teeth, profile = prof,
        internal = int, phase = phase }
    end
    if O.bool("show ring") then
      local p, R = H.newpath(), m * Z0 / 2
      H.gear(p, g(Z0, mode0 == "inside", 0))
      out:draw("ring", p:O(0, 0, mode0 == "inside" and R + H.rim(m, R) or 0.12 * R))
    end
    if O.bool("show wheel") then
      for i, w in ipairs(W) do
        local x, y = sumto(w.n, b)
        local phi = w.rot * b + w.phase
        local p = H.newpath()
        H.gear(p, g(w.Z, false, 0.5), x, y, phi)
        if w.inner then H.gear(p, g(w.inner, true, 0), x, y, phi)
        elseif i == #W and O.bool("show holes") then
          H.holes(p, L, x, y, phi)
        end
        out:draw("wheel", p)
      end
    end
    if O.bool("show curve") and b ~= 0 then
      local copies = max(1, O.int("copies", 1))
      local ca = O.num("copy angle")
      ca = ca and ca * pi / 180 or 2 * pi / (max(1, sym) * copies)
      local idx = 0
      for _, k in ipairs(hs) do
        local d, a = penof(k)
        local h = curve(d, a)
        for j = 0, copies - 1 do
          local c, s = cos(j * ca), sin(j * ca)
          H.curve(out, O, function(t)
            local x, y, u, v = h(t)
            return c * x - s * y, s * x + c * y, c * u - s * v, s * u + c * v
          end, 0, b, nil, n, idx)
          idx = idx + 1
        end
      end
    end
    if O.bool("show vectors") then
      local p, x, y = H.newpath():M(0, 0), 0, 0
      for i = 1, #E do x, y = sumto(i, b) p:L(x, y) end
      x, y = f(b)
      out:draw("vectors", p:L(x, y))
    end
    if O.bool("show pen") then
      local x, y = f(b)
      local cx, cy = sumto(#E, b)
      if not O.bool("show vectors") then out:draw("pen arm", H.newpath():M(cx, cy):L(x, y)) end
      out:draw("pen hole", H.newpath():O(x, y, H.holeradius(L) * 1.15))
    end
  end
end
