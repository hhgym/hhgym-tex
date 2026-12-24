-- hhgym-spirograph-sphere.lua -- Bibliothek sphere: Rollkurven auf der Kugel
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Fester Kreis um den Nordpol mit Winkelradius A, rollender Kreis mit
-- Winkelradius B, sin A / sin B = q (Verhaeltnis der Kreisradien).  Gezeichnet
-- wird mit den Befehlen von hhgym-sphere in der Umgebung spherescene.
local cos, sin, pi, abs, max, ceil, floor = math.cos, math.sin, math.pi, math.abs, math.max, math.ceil, math.floor
local rad = pi / 180

return function(H)
  local count = 0
  function H.commands.spherical(out, O, args)
    local q = abs(H.evalnum(args[1], 3))
    local inside = O.str("mode") ~= "outside"
    local A, B
    local inc = O.num("inclination")
    if inc then                                   -- Winkel zwischen den Achsen der Kreise
      local s = inc * rad
      if inside then B = math.atan(sin(s), q - cos(s)) A = B + s
      else B = math.atan(sin(s), q + cos(s)) A = s - B end
    else
      A = O.num("base angle", 60) * rad
      local x = sin(A) / q
      if x > 1 then
        H.warn("Verhaeltnis zu klein fuer base angle=" .. A / rad .. "; der rollende Kreis waere zu gross")
        x = 1
      end
      B = math.asin(x)
    end
    local pol = inside and A - B or A + B
    local pen = O.num("pen", 1) * B
    local n, k = H.fraction(q)
    local full = O.num("turns", k)
    local t0 = O.num("start", 0) * rad
    local b = 2 * pi * full * O.num("progress", 1)
    out:value("lobes", n); out:value("turns", k); out:value("ratio", q)
    out:value("alpha", A / rad); out:value("beta", B / rad)
    -- Punkt im Abstand d (Winkel) von der Radachse
    local function at(t, d)
      local l = t + t0
      local sp, cp, cl, sl = sin(pol), cos(pol), cos(l), sin(l)
      local chi = inside and -q * t or pi + q * t
      local c, u, v = cos(d), sin(d) * cos(chi), sin(d) * sin(chi)
      return c * sp * cl + u * cp * cl - v * sl, c * sp * sl + u * cp * sl + v * cl, c * cp - u * sp
    end
    count = count + 1
    local id = "sp" .. (args[2] or count) .. "-"
    local function f6(x) return require("hhgym-base").fmt(x, 6) end
    local function point(name, x, y, z)
      out:raw("\\geoPoint[xyz]{" .. id .. name .. "}{" .. f6(x) .. "," .. f6(y) .. "," .. f6(z) .. "}%")
    end
    point("P", 0, 0, 1)
    point("C", at(b, 0))
    if O.bool("show circles") or O.bool("show ring") then
      out:raw("\\geoCircle[style={/spirograph/every base circle,/spirograph/base circle}]{" .. id .. "P}{" .. f6(A / rad) .. "}%")
    end
    if O.bool("show circles") then
      out:raw("\\geoCircle[style={/spirograph/every circles,/spirograph/circles}]{" .. id .. "P}{" .. f6(abs(pol) / rad) .. "}%")
    end
    if O.bool("show wheel") then
      out:raw("\\geoDisc[style={/spirograph/every wheel,/spirograph/wheel,draw=none}]{" .. id .. "C}{" .. f6(B / rad) .. "}%")
      out:raw("\\geoCircle[style={/spirograph/every rolling circle,/spirograph/rolling circle}]{" .. id .. "C}{" .. f6(B / rad) .. "}%")
    end
    if O.bool("show curve") and b ~= 0 then
      local N = ceil(abs(b) / (2 * pi) * (1 + q) * O.num("samples", 24) * 1.5)
      N = max(8, N)
      local seg = max(1, O.int("rainbow", 0))
      if seg > 1 then N = seg * ceil(N / seg) end
      for i = 0, N do point(i, at(b * i / N, pen)) end
      local sat, bri = O.num("rainbow saturation", 0.85), O.num("rainbow brightness", 0.8)
      local colors = O.list("colors")
      for s = 1, seg do
        local names = {}
        for i = (s - 1) * N // seg, s * N // seg do names[#names + 1] = id .. i end
        local col = colors[1] and "color=" .. colors[1] or ""
        local last = ""
        if seg > 1 then
          local r, g, bl = H.hsb((s - 0.5) / seg, sat, bri):match("([^,]+),([^,]+),([^,]+)")
          last = "color={rgb,1:red," .. r .. ";green," .. g .. ";blue," .. bl .. "}"
        end
        out:raw("\\spiro@geocurve{" .. col .. "}{" .. last .. "}{" .. table.concat(names, ",") .. "}%")
      end
    end
    if O.bool("show pen") then
      point("S", at(b, pen))
      out:raw("\\geoArc[style={/spirograph/every pen arm,/spirograph/pen arm}]{" .. id .. "C}{" .. id .. "S}%")
      out:raw("\\geoDot[style={/spirograph/every pen hole,/spirograph/pen hole}]{" .. id .. "S}%")
    end
  end
end
