-- hhgym-hyperbolic-isometries.lua -- Rechenteil der Bibliothek isometries
-- Benannte Isometrien: Art, Fixpunkte, Achse, Potenzen, Bahnen, Fixkurven.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local Z = require("hhgym-base-complex")
local K = require("hhgym-base")
local pi, abs, sqrt, min, max = math.pi, math.abs, math.sqrt, math.min, math.max
local rad, deg = pi / 180, 180 / pi

return function(H, S)
  local Hd, out, num, warn, getp = S.Hd, S.out, S.num, S.warn, S.getp
  local apply, compose = H.apply, H.compose
  local ONE, ZERO = { 1, 0 }, { 0, 0 }
  local isos = {}

  -- Parabolische Abbildung mit Fernpunkt xi: in der Halbebene mit xi = inf die
  -- Verschiebung w -> w + s
  local function parabolic(xi, s)
    local t = Z.arg(xi)
    -- w = i(1+z)/(1-z); w + s, zurueckgerechnet auf die Kreisscheibe
    -- z' = ((2i - s) z + s) / (-s z + (2i + s)); mit -i erweitert:
    local m = { { 2, s }, { 0, -s }, { 0, s }, { 2, -s }, false }
    return compose(H.rot(t), compose(m, H.rot(-t)))
  end
  local function derivative(g, z) -- komplexe Ableitung des Moebius-Teils
    local d = Z.add(Z.mul(g[3], z), g[4])
    local det = Z.sub(Z.mul(g[1], g[4]), Z.mul(g[2], g[3]))
    return Z.div(det, Z.mul(d, d))
  end

  -- Art und Bestimmungsstuecke
  local function classify(g)
    g = H.normmob(g)
    if g[5] then -- Mitten von P und g(P) liegen auf der Achse
      local ms = {}
      for _, p in ipairs({ ZERO, { 0.5, 0 }, { 0, 0.5 }, { -0.4, -0.3 } }) do ms[#ms + 1] = H.midpoint(p, apply(g, p)) end
      local A, B, best = nil, nil, 0
      for i = 1, #ms do for j = i + 1, #ms do
        local d = H.dist(ms[i], ms[j])
        if d > best then A, B, best = ms[i], ms[j], d end
      end end
      local u, v = H.ends(A, B)
      local c = classify(compose(g, H.reflection(u, v)))
      if c.type == "translation" then return { type = "glide", u = c.u, v = c.v, len = c.len } end
      return { type = "reflection", u = u, v = v }
    end
    local a, b, c, d = g[1], g[2], g[3], g[4]
    if Z.abs(b) < 1e-9 and Z.abs(c) < 1e-9 and Z.abs(Z.sub(a, d)) < 1e-9 then return { type = "identity" } end
    local tr = Z.add(a, d)
    local t2 = Z.mul(tr, tr)[1] -- Spur^2: < 4 Drehung, > 4 Verschiebung
    if Z.abs(c) < 1e-12 then return { type = "rotation", c = ZERO, angle = Z.arg(Z.div(a, d)) * deg } end
    local s = Z.sqrt(Z.sub(Z.mul(tr, tr), { 4, 0 }))
    local den = Z.scale(2, c)
    local z1 = Z.div(Z.add(Z.sub(a, d), s), den)
    local z2 = Z.div(Z.sub(Z.sub(a, d), s), den)
    if abs(t2 - 4) < 1e-9 then
      local xi = Z.div(Z.sub(a, d), den)
      xi = Z.scale(1 / Z.abs(xi), xi)
      local w = H.d2u(Z.mul(apply(g, ZERO), Z.conj(xi)))
      return { type = "parabolic", xi = xi, s = w[1] }
    elseif t2 < 4 then
      local z = Z.abs2(z1) < Z.abs2(z2) and z1 or z2
      return { type = "rotation", c = z, angle = Z.arg(derivative(g, z)) * deg }
    end
    local d1 = Z.abs(derivative(g, z1))
    local v, u = z1, z2
    if d1 > 1 then u, v = z1, z2; d1 = 1 / d1 end
    u, v = Z.scale(1 / Z.abs(u), u), Z.scale(1 / Z.abs(v), v)
    return { type = "translation", u = u, v = v, len = -math.log(d1) }
  end
  H.classify = classify

  -- Potenz g^t (t reell; Spiegelung und Gleitspiegelung: der gerade Teil stetig,
  -- gespiegelt wird bei ungerader gerundeter Zahl)
  local function power(I, t)
    local c = I.data
    if t == 1 then return I.g end
    if c.type == "rotation" then return H.rotation(c.c, t * c.angle * rad)
    elseif c.type == "translation" then return H.translation(c.u, c.v, t * c.len)
    elseif c.type == "parabolic" then return parabolic(c.xi, t * c.s)
    elseif c.type == "reflection" or c.type == "glide" then
      local g = c.type == "glide" and H.translation(c.u, c.v, t * c.len) or H.IDENT
      if math.floor(t + 0.5) % 2 == 1 then g = compose(g, H.reflection(c.u, c.v)) end
      return g
    end
    return H.IDENT
  end
  local function iso(name)
    local I = isos[name]
    if not I then warn("Isometrie '" .. tostring(name) .. "' unbekannt") end
    return I
  end

  function Hd.iso(o)
    local function p(k) return getp(o[k], "Isometrie") end
    local k, g = o.kind, nil
    if k == "rotation" then
      local c = S.interior(o.a, "Drehung")
      g = c and H.rotation(c, num(o.v) * rad)
    elseif k == "translation" or k == "glide" then
      local a, b = p("a"), p("b")
      g = a and b and H.translation(a, b, num(o.v))
      if g and k == "glide" then g = compose(g, H.reflection(a, b)) end
    elseif k == "reflection" then
      local a, b = p("a"), p("b")
      g = a and b and H.reflection(a, b)
    elseif k == "parabolic" then
      local a = p("a")
      if a and not H.isideal(a) then warn("parabolic: '" .. o.a .. "' ist kein Fernpunkt"); return end
      g = a and parabolic(a, num(o.v))
    elseif k == "compose" then
      for w in tostring(o.a):gmatch("[^,]+") do
        local I = iso(K.trim(w))
        if not I then return end
        g = g and compose(g, I.g) or I.g
      end
    elseif k == "inverse" then
      local I = iso(o.a)
      g = I and H.inverse(I.g)
    elseif k == "power" then
      local I = iso(o.a)
      g = I and power(I, num(o.v))
    elseif k == "map" then -- A -> C, Richtung AB -> Richtung CD
      local a, b, c, d = p("a"), p("b"), p("c"), p("d")
      if a and b and c and d then
        local w = Z.arg(apply(H.T(c), d)) - Z.arg(apply(H.T(a), b))
        g = compose(H.Tinv(c), compose(H.rot(w), H.T(a)))
        if abs(H.dist(a, b) - H.dist(c, d)) > 1e-6 and not (H.isideal(b) and H.isideal(d)) then
          warn("map: die Strecken sind nicht gleich lang, abgebildet wird nur die Richtung")
        end
      end
    end
    if g then
      g = H.normmob(g)
      local data = classify(g)
      -- Drehwinkel wie angegeben (270 statt -90), damit Zwischenlagen stimmen
      if k == "rotation" and data.type == "rotation" then data.angle = num(o.v) end
      isos[o.name] = { g = g, data = data }
    end
  end

  local function split(s)
    local t = {}
    for w in tostring(s):gmatch("[^,]+") do t[#t + 1] = K.trim(w) end
    return t
  end
  function Hd.isoapply(o)
    local I = iso(o.iso)
    if not I then return end
    local g = power(I, o.power and num(o.power) or 1)
    local new, old = split(o.name), split(o.a)
    for i, n in ipairs(new) do
      local p = getp(old[i] or "?", "Abbildung")
      if p then S.setpt(n, apply(g, p)) end
    end
  end
  function Hd.isotransform(o)
    local I = iso(o.iso)
    if not I then return end
    S.prepare(o.motif)
    S.motif(o.motif, power(I, o.power and num(o.power) or 1))
  end

  -- Fixkurve durch p: Kreis, Horozyklus, Abstandslinie
  local function invariant(c, p)
    if c.type == "rotation" then return H.fcircle(c.c, H.dist(c.c, p)), 0, 360
    elseif c.type == "parabolic" then return (H.fhoro(c.xi, p)), 1e-4, 360 - 1e-4
    elseif c.u then
      local m = H.linemid(c.u, c.v)
      local z = apply(H.rot(-Z.arg(apply(H.T(m), c.v))), apply(H.T(m), p))
      local y = H.d2b(z)[2] -- Hoehe im Streifen: tanh(d/2) = tan(y/2)
      return H.fhyper(c.u, c.v, 2 * H.atanh(math.tan(y / 2))), -1, 1
    end
  end
  function Hd.isoorbit(o)
    local I, p = iso(o.iso), getp(o.a, "Bahn")
    if not (I and p) then return end
    local n0, n1 = math.floor(num(o.from)), math.floor(num(o.to))
    if o.curve then
      local f, a, b = invariant(I.data, p)
      if f and not I.g[5] then out:curve(f, a, b, S.copts(o))
      elseif f then -- Gleitspiegelung: beide Abstandslinien
        out:curve(f, a, b, S.copts(o))
        local f2 = invariant(I.data, apply(I.g, p))
        out:curve(f2, a, b, S.copts(o))
      end
    end
    for k = n0, n1 do
      local q = apply(power(I, k), p)
      if o.name then S.setpt(o.name .. k, q) end
      if o.path and k < n1 then
        if I.g[5] then out:curve(H.fsegment(q, apply(power(I, k + 1), p)), 0, 1, S.copts(o))
        else out:curve(function(t) return apply(power(I, t), p) end, k, k + 1, S.copts(o)) end
      end
    end
    for k = n0, n1 do
      S.drawdot(apply(power(I, k), p), { style = o.dotstyle, on = o.on })
    end
  end
  -- Schar von Fixkurven
  function Hd.isoflow(o)
    local I = iso(o.iso)
    if not I then return end
    local c, step, n = I.data, num(o.step) or 0.5, num(o.count) or 4
    for k = c.type == "rotation" and 1 or -n, n do
      if c.type == "rotation" then
        local cc = S.copts(o); cc.closed = true; cc.n = 24
        out:curve(H.fcircle(c.c, k * step), 0, 360, cc)
      elseif c.type == "parabolic" then
        local f = H.fhoro(c.xi, Z.scale(H.tanh(k * step / 2), c.xi))
        local cc = S.copts(o); cc.n = 24
        out:curve(f, 1e-4, 360 - 1e-4, cc)
      elseif c.u then
        local f = k == 0 and H.fsegment(c.u, c.v) or H.fhyper(c.u, c.v, k * step)
        out:curve(f, k == 0 and 0 or -1, 1, S.copts(o))
      end
    end
  end
  function Hd.isofixed(o)
    local I = iso(o.iso)
    if not I then return end
    local c = I.data
    if c.u then out:curve(H.fsegment(c.u, c.v), 0, 1, S.copts(o)) end
    if o.name then
      local t = split(o.name)
      if c.u then S.setpt(t[1], c.u); if t[2] then S.setpt(t[2], c.v) end
      else S.setpt(t[1], c.c or c.xi or ZERO) end
    end
    for _, p in ipairs(c.type == "rotation" and { c.c } or c.type == "parabolic" and { c.xi } or
      (c.type == "translation" or c.type == "glide") and { c.u, c.v } or {}) do
      S.drawdot(p, { style = o.dotstyle, on = o.on })
    end
  end
  -- Zerlegung in zwei Spiegelungen: g = Spiegelung an CD nach Spiegelung an AB,
  -- die erste Gerade geht durch den Punkt at
  function Hd.isomirrors(o)
    local I = iso(o.iso)
    if not I then return end
    local c = I.data
    local a, b
    local q = o.at and getp(o.at) or nil
    if c.type == "rotation" then
      local w = q and Z.arg(apply(H.T(c.c), q)) or 0
      a, b = apply(H.Tinv(c.c), Z.expi(w + pi)), apply(H.Tinv(c.c), Z.expi(w))
    elseif c.type == "translation" then
      local m = H.linemid(c.u, c.v)
      if q then m = H.midpoint(q, apply(H.reflection(c.u, c.v), q)) end
      local w = Z.arg(apply(H.T(m), c.v)) + pi / 2
      a, b = apply(H.Tinv(m), Z.expi(w + pi)), apply(H.Tinv(m), Z.expi(w))
    elseif c.type == "parabolic" then
      a, b = H.ends(q or ZERO, c.xi)
    else
      warn("Zerlegung in zwei Spiegelungen nur fuer Drehung, Verschiebung und Grenzdrehung")
      return
    end
    local h = power(I, 0.5)
    for i, n in ipairs(split(o.name)) do
      S.setpt(n, ({ a, b, apply(h, a), apply(h, b) })[i])
    end
  end

  local NAMES = {
    de = { identity = "Identität", rotation = "Drehung", translation = "Verschiebung",
      parabolic = "Grenzdrehung", reflection = "Spiegelung", glide = "Gleitspiegelung" },
    en = { identity = "identity", rotation = "rotation", translation = "translation",
      parabolic = "limit rotation", reflection = "reflection", glide = "glide reflection" },
  }
  function Hd.isodata(o)
    local I = iso(o.iso)
    if not I then return end
    local c, n = I.data, o.name
    S.setraw(n .. "-type", (NAMES[S.P.lang] or NAMES.en)[c.type], c.type)
    S.setval(n .. "-angle", c.angle or 0)
    S.setval(n .. "-length", c.len or 0)
    local g = H.normmob(I.g)
    S.setval(n .. "-trace", Z.abs(Z.add(g[1], g[4])))
  end
end
