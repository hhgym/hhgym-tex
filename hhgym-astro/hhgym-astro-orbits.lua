-- hhgym-astro-orbits.lua -- TeX-Schnittstelle der Bibliothek orbits von hhgym-astro
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Erweitert die Tabelle A von hhgym-astro.lua um Zeichenbefehle fuer Bahnen
-- (Kepler-Bahnen, Flaechensatz, Hohmann-Transfer, Lagrange-Punkte,
-- Roche-Potential, Bahnen im Feld mehrerer Massen). Rechnung in hhgym-base-orbits.
local K = require('hhgym-base')
local U = require('hhgym-base-units')
local O = require('hhgym-base-orbits')

local sqrt, sin, cos, pi, abs = math.sqrt, math.sin, math.cos, math.pi, math.abs
local rad, deg = math.rad, math.deg
local G = U.const.G.value

return function(A, H)
  local err, num, qty, registry = H.err, H.num, H.qty, H.registry
  local function f4(x) return string.format("%.4f", x) end
  local function pt(x, y) return "(" .. f4(x) .. "," .. f4(y) .. ")" end
  local function q(s, unit)
    local x, e = U.quantity(tostring(s), unit)
    if not x then error(e, 0) end
    return x
  end
  local function guard(f)
    return function(...)
      local ok, r = pcall(f, ...)
      if ok then return r end
      return err(tostring(r))
    end
  end
  -- unbekannte Schluessel als TikZ-Optionen weiterreichen
  local function tikzrest(O_, known)
    local t = {}
    for _, it in ipairs(O_.order) do
      if not known[it.k] then t[#t + 1] = it.raw end
    end
    return table.concat(t, ",")
  end
  local function opt(base, rest)
    if rest and rest ~= "" then return "[" .. base .. "," .. rest .. "]" end
    return "[" .. base .. "]"
  end
  -- Massstab: unit (TikZ-Einheiten je Laengeneinheit), length unit (au)
  local function scale(m)
    local lu = m["length unit"] and K.trim(m["length unit"]) or "au"
    local f = U.parse(lu)
    if not f then error("Einheit " .. lu .. " unbekannt", 0) end
    local u = K.eval(m.unit or "1") or 1
    return u / f.f, lu
  end

  ---------------------------------------------------------------------------
  -- Bahn aus einer Angabe
  ---------------------------------------------------------------------------
  local function getorbit(R, name)
    local s = R.orbit[K.trim(name)]
    if not s then error("Bahn '" .. name .. "' unbekannt (\\astroorbitdef)", 0) end
    local Om = K.parse(s)
    local m = Om.map
    local mass = q(m.mass or "1 Msun", "Msun")
    local mu = G * mass
    local omega = rad(K.eval(m.omega or "0") or 0)
    local o
    if m.r and m.v then
      o = O.from_rv(mu, q(m.r, "au"), q(m.v, "km/s"), rad(K.eval(m.gamma or "0") or 0), omega)
    else
      local e = K.eval(m.e or "0") or 0
      local t = { mu = mu, e = e, omega = omega }
      if m.a then t.a = q(m.a, "au") end
      if m.rp then t.rp = q(m.rp, "au") end
      if m.p then t.p = q(m.p, "au") end
      if m.rp and m.ra then
        local rp, ra = q(m.rp, "au"), q(m.ra, "au")
        t.e = (ra - rp) / (ra + rp); t.a = (ra + rp) / 2; t.rp = nil
      end
      o = O.orbit(t)
    end
    o.mass = mass
    o.label = m.label
    return o
  end

  -- Ort zu einer Angabe: t (Zeit seit Perizentrum), phase (Bruchteil der Periode),
  -- nu (wahre Anomalie), M (mittlere Anomalie), E (exzentrische Anomalie)
  local function locate(o, m)
    if m.nu then return rad(K.eval(m.nu) or 0) end
    if m.phase then
      if not o.T then error("phase= nur bei geschlossenen Bahnen", 0) end
      return O.nu_of_t(o, (K.eval(m.phase) or 0) * o.T)
    end
    if m.M then
      local M = rad(K.eval(m.M) or 0)
      return O.nu_of_t(o, M / o.n)
    end
    if m.E then
      local E = rad(K.eval(m.E) or 0)
      return 2 * math.atan(sqrt((1 + o.e) / (1 - o.e)) * sin(E / 2), cos(E / 2) * 1)
    end
    if m.t then return O.nu_of_t(o, q(m.t, "d")) end
    return 0
  end

  ---------------------------------------------------------------------------
  -- \astroorbit
  ---------------------------------------------------------------------------
  local known_orbit = { unit = 1, ["length unit"] = 1, samples = 1, focus = 1, center = 1,
    ["second focus"] = 1, axes = 1, apsides = 1, ["semi axes"] = 1, name = 1, ["nu max"] = 1,
    asymptotes = 1, labels = 1, ["focus size"] = 1, ["r max"] = 1 }
  A.orbitdraw = guard(function(reg, name, spec)
    local R = registry(reg)
    local o = getorbit(R, name)
    local Os = K.parse(spec)
    local m = Os.map
    local s = scale(m)
    local id = m.name and K.trim(m.name) or K.trim(name)
    local n = tonumber(m.samples) or 200
    local out = {}
    local numax = pi
    if o.e >= 1 then
      if m["nu max"] then
        numax = math.min(rad(K.eval(m["nu max"]) or 90), 0.999 * o.nu_max)
      else
        -- bis zum Abstand r max (Vorgabe 6 rp)
        local rmax = m["r max"] and q(m["r max"], "au") or 6 * o.rp
        local cn = (o.p / rmax - 1) / o.e
        numax = math.acos(math.max(-1, math.min(1, cn)))
      end
    elseif m["r max"] then
      -- Ellipse mit Apozentrum jenseits von r max: nur der Bogen bis r max
      local rmax = q(m["r max"], "au")
      if o.ra > rmax then
        numax = math.acos(math.max(-1, math.min(1, (o.p / rmax - 1) / o.e)))
      end
    end
    local open_arc = o.e < 1 and numax < pi
    local pts = {}
    for i = 0, n do
      local nu = -numax + 2 * numax * i / n
      local x, y = O.state_nu(o, nu)
      pts[#pts + 1] = pt(x * s, y * s)
    end
    local closed = (o.e < 1 and not open_arc) and " -- cycle" or ""
    if o.e < 1 and not open_arc then table.remove(pts) end
    out[#out + 1] = "\\draw" .. opt("astro orbit", tikzrest(Os, known_orbit)) .. " " ..
      table.concat(pts, " -- ") .. closed .. ";"
    -- Punkte
    local co, so = cos(o.omega), sin(o.omega)
    local function rot(x, y) return x * co - y * so, x * so + y * co end
    local px, py = rot(o.rp * s, 0)
    out[#out + 1] = "\\coordinate (" .. id .. "-F) at (0,0);"
    out[#out + 1] = "\\coordinate (" .. id .. "-P) at " .. pt(px, py) .. ";"
    if o.e < 1 and not open_arc then
      local ax, ay = rot(-o.ra * s, 0)
      local cx, cy = rot(-o.a * o.e * s, 0)
      local fx, fy = rot(-2 * o.a * o.e * s, 0)
      local bx, by = rot(-o.a * o.e * s, o.b * s)
      out[#out + 1] = "\\coordinate (" .. id .. "-A) at " .. pt(ax, ay) .. ";"
      out[#out + 1] = "\\coordinate (" .. id .. "-C) at " .. pt(cx, cy) .. ";"
      out[#out + 1] = "\\coordinate (" .. id .. "-F2) at " .. pt(fx, fy) .. ";"
      out[#out + 1] = "\\coordinate (" .. id .. "-B) at " .. pt(bx, by) .. ";"
      if K.bool(m.axes, false) then
        local b2x, b2y = rot(-o.a * o.e * s, -o.b * s)
        out[#out + 1] = "\\draw[astro orbit axis] (" .. id .. "-P) -- (" .. id .. "-A);"
        out[#out + 1] = "\\draw[astro orbit axis] " .. pt(bx, by) .. " -- " .. pt(b2x, b2y) .. ";"
      end
      if K.bool(m["semi axes"], false) then
        out[#out + 1] = "\\draw[astro orbit semiaxis] (" .. id .. "-C) -- node[astro orbit label, auto=right] {$a$} (" .. id .. "-P);"
        out[#out + 1] = "\\draw[astro orbit semiaxis] (" .. id .. "-C) -- node[astro orbit label, auto=left] {$b$} (" .. id .. "-B);"
      end
      if K.bool(m.center, false) then
        out[#out + 1] = "\\fill[astro orbit center] (" .. id .. "-C) circle[radius=0.7pt];"
      end
      if K.bool(m["second focus"], false) then
        out[#out + 1] = "\\draw[astro orbit second focus] (" .. id .. "-F2) circle[radius=1.2pt];"
      end
    elseif K.bool(m.asymptotes, false) and o.e > 1 then
      -- Asymptoten durch das Zentrum der Hyperbel
      local cx, cy = rot(-o.a * o.e * s, 0)  -- a < 0: Zentrum hinter dem Brennpunkt
      cx, cy = rot((o.rp - o.a) * s, 0)
      local L = 1.2 * math.max(o.p * s, 1)
      for _, sg in ipairs({ 1, -1 }) do
        local th = o.omega + sg * o.nu_max
        out[#out + 1] = "\\draw[astro orbit axis] " .. pt(cx - L * cos(th), cy - L * sin(th)) ..
          " -- " .. pt(cx + L * cos(th), cy + L * sin(th)) .. ";"
      end
    end
    if K.bool(m.apsides, false) then
      out[#out + 1] = "\\fill[astro orbit point] (" .. id .. "-P) circle[radius=1pt] node[astro orbit label, anchor=" ..
        (co >= 0 and "west" or "east") .. "] {P};"
      if o.e < 1 then
        out[#out + 1] = "\\fill[astro orbit point] (" .. id .. "-A) circle[radius=1pt] node[astro orbit label, anchor=" ..
          (co >= 0 and "east" or "west") .. "] {A};"
      end
    end
    if K.bool(m.focus, true) then
      local fs = m["focus size"] and K.trim(m["focus size"]) or "2pt"
      out[#out + 1] = "\\fill[astro orbit focus] (" .. id .. "-F) circle[radius=" .. fs .. "];"
    end
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- \astroorbitpoint
  ---------------------------------------------------------------------------
  local known_point = { unit = 1, ["length unit"] = 1, t = 1, phase = 1, nu = 1, M = 1, E = 1,
    name = 1, radius = 1, velocity = 1, ["velocity scale"] = 1, label = 1, ["label pos"] = 1,
    mark = 1, components = 1 }
  A.orbitpoint = guard(function(reg, name, spec)
    local R = registry(reg)
    local o = getorbit(R, name)
    local Os = K.parse(spec)
    local m = Os.map
    local s = scale(m)
    local nu = locate(o, m)
    local x, y, vx, vy = O.state_nu(o, nu)
    local id = m.name and K.trim(m.name) or (K.trim(name) .. "-X")
    local out = { "\\coordinate (" .. id .. ") at " .. pt(x * s, y * s) .. ";" }
    local rest = tikzrest(Os, known_point)
    if K.bool(m.radius, false) then
      out[#out + 1] = "\\draw[astro radius vector] (0,0) -- (" .. id .. ");"
    end
    if K.bool(m.velocity, false) then
      local vs = K.eval(m["velocity scale"] or "0.05") or 0.05  -- Einheiten je km/s
      local ex, ey = vx / 1e3 * vs, vy / 1e3 * vs
      out[#out + 1] = "\\draw[astro velocity] (" .. id .. ") -- ++" .. pt(ex, ey) .. ";"
      if K.bool(m.components, false) then
        local r = sqrt(x * x + y * y)
        local ux, uy = x / r, y / r
        local vr = (vx * ux + vy * uy) / 1e3 * vs
        local tx, ty = -uy, ux
        local vt = (vx * tx + vy * ty) / 1e3 * vs
        out[#out + 1] = "\\draw[astro velocity component] (" .. id .. ") -- ++" .. pt(vr * ux, vr * uy) .. ";"
        out[#out + 1] = "\\draw[astro velocity component] (" .. id .. ") -- ++" .. pt(vt * tx, vt * ty) .. ";"
      end
    end
    if K.bool(m.mark, true) then
      out[#out + 1] = "\\fill" .. opt("astro orbit body", rest) .. " (" .. id .. ") circle[radius=1.6pt];"
    end
    if m.label then
      out[#out + 1] = "\\node[astro orbit label, " .. (m["label pos"] and K.trim(m["label pos"]) or "above") ..
        "] at (" .. id .. ") {" .. m.label .. "};"
    end
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Flaechensatz: \astroorbitsectors (gleiche Zeiten) und \astroorbitarea
  ---------------------------------------------------------------------------
  local function sector(o, s, nu1, nu2, n)
    local pts = { "(0,0)" }
    if nu2 < nu1 then nu2 = nu2 + 2 * pi end
    for i = 0, n do
      local nu = nu1 + (nu2 - nu1) * i / n
      local x, y = O.state_nu(o, nu)
      pts[#pts + 1] = pt(x * s, y * s)
    end
    return table.concat(pts, " -- ") .. " -- cycle"
  end
  local known_sec = { unit = 1, ["length unit"] = 1, n = 1, start = 1, every = 1, marks = 1,
    from = 1, to = 1, label = 1, ["label pos"] = 1 }
  A.orbitsectors = guard(function(reg, name, spec)
    local R = registry(reg)
    local o = getorbit(R, name)
    if not o.T then error("Flaechensatz nur fuer geschlossene Bahnen", 0) end
    local Os = K.parse(spec)
    local m = Os.map
    local s = scale(m)
    local n = tonumber(m.n) or 8
    local every = tonumber(m.every) or 2
    local start = K.eval(m.start or "0") or 0
    local rest = tikzrest(Os, known_sec)
    local out = {}
    for k = 0, n - 1 do
      if k % every == 0 then
        local nu1 = O.nu_of_t(o, (start + k / n) * o.T)
        local nu2 = O.nu_of_t(o, (start + (k + 1) / n) * o.T)
        out[#out + 1] = "\\filldraw" .. opt("astro sector", rest) .. " " .. sector(o, s, nu1, nu2, 40) .. ";"
      end
    end
    if K.bool(m.marks, true) then
      for k = 0, n - 1 do
        local x, y = O.state(o, (start + k / n) * o.T)
        out[#out + 1] = "\\fill[astro orbit point] " .. pt(x * s, y * s) .. " circle[radius=1pt];"
      end
    end
    return table.concat(out, "\n")
  end)
  A.orbitarea = guard(function(reg, name, spec)
    local R = registry(reg)
    local o = getorbit(R, name)
    local Os = K.parse(spec)
    local m = Os.map
    local s = scale(m)
    local function at(v)
      local O2 = K.parse(K.stripbraces(K.trim(v)))
      if not (O2.map.t or O2.map.phase or O2.map.nu or O2.map.M) then
        -- Zahl allein: Bruchteil der Periode
        return locate(o, { phase = v })
      end
      return locate(o, O2.map)
    end
    local nu1, nu2 = at(m.from or "0"), at(m.to or "0.1")
    local out = { "\\filldraw" .. opt("astro sector", tikzrest(Os, known_sec)) .. " " .. sector(o, s, nu1, nu2, 60) .. ";" }
    if m.label then
      local nm = (nu1 + (nu2 < nu1 and nu2 + 2 * pi or nu2)) / 2
      local x, y = O.state_nu(o, nm)
      out[#out + 1] = "\\node[astro sector label] at " .. pt(0.6 * x * s, 0.6 * y * s) .. " {" .. m.label .. "};"
    end
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Werte einer Bahn
  ---------------------------------------------------------------------------
  local oq = {
    a = { "a", "au" }, e = { "e", "1" }, b = { "b", "au" }, p = { "p", "au" },
    rp = { "rp", "au" }, ra = { "ra", "au" }, period = { "T", "d" }, vp = { "vp", "km/s" },
    va = { "va", "km/s" }, vinf = { "vinf", "km/s" }, energy = { "energy", "km^2/s^2" },
    h = { "h", "km^2/s" }, n = { "n", "deg/d" },
  }
  oq.perihelion, oq.aphelion, oq.T = oq.rp, oq.ra, oq.period
  local function outval(v, unit, def, raw)
    unit = K.trim(unit or "")
    if unit == "" then unit = def end
    local u, e = U.parse(unit)
    if not u then error(e, 0) end
    local w = v / u.f
    if raw == "raw" then return num(w) end
    return qty(w, u.tex)
  end
  A.orbitvalue = guard(function(reg, name, what, unit, raw)
    local R = registry(reg)
    local o = getorbit(R, name)
    what = K.trim(what)
    local d = oq[what]
    if what == "kind" then return o.kind end
    if not d then
      -- Ort/Geschwindigkeit zu einer Angabe: "r at phase=0.25", "v at nu=90"
      local qn, rest = what:match("^(%a+)%s+at%s+(.+)$")
      if qn then
        local Om = K.parse(rest)
        local nu = locate(o, Om.map)
        local x, y, vx, vy, r = O.state_nu(o, nu)
        if qn == "r" then return outval(r, unit, "au", raw) end
        if qn == "v" then return outval(sqrt(vx * vx + vy * vy), unit, "km/s", raw) end
        if qn == "nu" then return outval(nu, unit, "deg", raw) end
        if qn == "t" then return outval(O.t_of_nu(o, nu), unit, "d", raw) end
      end
      error("Größe '" .. what .. "' unbekannt", 0)
    end
    local v = o[d[1]]
    if what == "n" then v = o.n end
    if v == nil or v == math.huge then error("Größe '" .. what .. "' gibt es für diese Bahn nicht", 0) end
    return outval(v, unit, d[2], raw)
  end)

  ---------------------------------------------------------------------------
  -- Hohmann-Transfer
  ---------------------------------------------------------------------------
  local function hohm(m)
    local mass = q(m.mass or "1 Msun", "Msun")
    local r1, r2 = q(m.r1 or "1 au", "au"), q(m.r2 or "1.524 au", "au")
    return O.hohmann(G * mass, r1, r2), r1, r2, G * mass
  end
  local known_h = { unit = 1, ["length unit"] = 1, mass = 1, r1 = 1, r2 = 1, name = 1, labels = 1,
    ["dv arrows"] = 1, ["dv scale"] = 1, start = 1, target = 1, ["target at start"] = 1 }
  A.hohmann = guard(function(spec)
    local Os = K.parse(spec)
    local m = Os.map
    local s = scale(m)
    local h, r1, r2 = hohm(m)
    local id = m.name and K.trim(m.name) or "H"
    local th0 = rad(K.eval(m.start or "0") or 0)
    local out = {}
    out[#out + 1] = "\\draw[astro orbit] (0,0) circle[radius=" .. f4(r1 * s) .. "];"
    out[#out + 1] = "\\draw[astro orbit] (0,0) circle[radius=" .. f4(r2 * s) .. "];"
    local o = O.orbit { a = h.a, e = h.e, mu = G, omega = r2 > r1 and th0 or th0 + pi }
    local pts = {}
    for i = 0, 120 do
      local nu = (r2 > r1 and 0 or pi) + pi * i / 120
      local x, y = O.state_nu(o, nu)
      pts[#pts + 1] = pt(x * s, y * s)
    end
    out[#out + 1] = "\\draw" .. opt("astro transfer", tikzrest(Os, known_h)) .. " " .. table.concat(pts, " -- ") .. ";"
    local sx, sy = r1 * s * cos(th0), r1 * s * sin(th0)
    local ex, ey = -r2 * s * cos(th0), -r2 * s * sin(th0)
    out[#out + 1] = "\\coordinate (" .. id .. "-1) at " .. pt(sx, sy) .. ";"
    out[#out + 1] = "\\coordinate (" .. id .. "-2) at " .. pt(ex, ey) .. ";"
    out[#out + 1] = "\\fill[astro orbit focus] (0,0) circle[radius=2pt];"
    out[#out + 1] = "\\fill[astro orbit body] (" .. id .. "-1) circle[radius=1.6pt];"
    out[#out + 1] = "\\fill[astro orbit body] (" .. id .. "-2) circle[radius=1.6pt];"
    if K.bool(m["target at start"], false) then
      -- Ort des Ziels beim Start (Phasenwinkel)
      local ph = th0 + h.phase
      out[#out + 1] = "\\coordinate (" .. id .. "-T) at " .. pt(r2 * s * cos(ph), r2 * s * sin(ph)) .. ";"
      out[#out + 1] = "\\draw[astro orbit axis] (0,0) -- (" .. id .. "-T);"
      out[#out + 1] = "\\draw[astro orbit axis] (0,0) -- " .. pt(r2 * s * cos(th0), r2 * s * sin(th0)) .. ";"
      out[#out + 1] = "\\fill[astro orbit target] (" .. id .. "-T) circle[radius=1.6pt];"
    end
    if K.bool(m["dv arrows"], false) then
      local ds = K.eval(m["dv scale"] or "0.2") or 0.2
      local t1x, t1y = -sin(th0), cos(th0)
      out[#out + 1] = "\\draw[astro dv] (" .. id .. "-1) -- ++" .. pt(t1x * h.dv1 / 1e3 * ds, t1y * h.dv1 / 1e3 * ds) .. ";"
      out[#out + 1] = "\\draw[astro dv] (" .. id .. "-2) -- ++" .. pt(-t1x * h.dv2 / 1e3 * ds, -t1y * h.dv2 / 1e3 * ds) .. ";"
    end
    if m.labels and K.bool(m.labels, true) then
      out[#out + 1] = "\\node[astro orbit label, anchor=north west] at (" .. id .. "-1) {$\\Delta v_1$};"
      out[#out + 1] = "\\node[astro orbit label, anchor=south east] at (" .. id .. "-2) {$\\Delta v_2$};"
    end
    return table.concat(out, "\n")
  end)
  local hq = { dv1 = { "dv1", "km/s" }, dv2 = { "dv2", "km/s" }, dv = { "dv", "km/s" },
    time = { "time", "d" }, a = { "a", "au" }, e = { "e", "1" }, v1 = { "v1", "km/s" },
    v2 = { "v2", "km/s" }, vp = { "vp", "km/s" }, va = { "va", "km/s" },
    synodic = { "synodic", "d" }, phase = { "phase", "deg" } }
  A.hohmannvalue = guard(function(spec, what, unit, raw)
    local m = K.parse(spec).map
    local h = hohm(m)
    local d = hq[K.trim(what)]
    if not d then error("Größe '" .. what .. "' unbekannt", 0) end
    return outval(h[d[1]], unit, d[2], raw)
  end)

  ---------------------------------------------------------------------------
  -- Lagrange-Punkte und Roche-Potential (mitrotierend, Abstand = unit)
  ---------------------------------------------------------------------------
  local known_l = { unit = 1, q = 1, contours = 1, levels = 1, grid = 1, box = 1, points = 1,
    ["roche lobe"] = 1, bodies = 1, labels = 1, ["body size"] = 1, name = 1 }
  A.lagrange = guard(function(spec)
    local Os = K.parse(spec)
    local m = Os.map
    local s = K.eval(m.unit or "3") or 3
    local qq = K.eval(m.q or "0.3") or 0.3
    local mu = qq / (1 + qq)
    local L = O.lagrange(mu)
    local out = {}
    local phiL = {}
    for i = 1, 5 do phiL[i] = O.roche(L[i][1], L[i][2], mu) end
    -- Hoehenlinien
    local levels = {}
    if m.levels then
      for _, v in ipairs(K.splittop(K.stripbraces(K.trim(m.levels)))) do levels[#levels + 1] = K.eval(v) end
    elseif K.bool(m.contours, true) then
      levels = { phiL[1], phiL[2], phiL[3] }
      local lo = phiL[1]
      levels[#levels + 1] = lo - 0.15; levels[#levels + 1] = lo - 0.35
      levels[#levels + 1] = phiL[3] + 0.35 * (phiL[4] - phiL[3])
      levels[#levels + 1] = phiL[3] + 0.7 * (phiL[4] - phiL[3])
      levels[#levels + 1] = phiL[3] + 0.95 * (phiL[4] - phiL[3])
    end
    local box = { -1.6, 1.6, -1.4, 1.4 }
    if m.box then
      local b = K.splittop(K.stripbraces(K.trim(m.box)))
      box = { K.eval(b[1]), K.eval(b[2]), K.eval(b[3]), K.eval(b[4]) }
    end
    local ng = tonumber(m.grid) or 140
    local f = function(x, y) return math.max(O.roche(x, y, mu), -6) end
    local rest = tikzrest(Os, known_l)
    if #levels > 0 then
      local C = O.contours(f, box, ng, math.floor(ng * (box[4] - box[3]) / (box[2] - box[1])), levels)
      for k, c in ipairs(C) do
        local st = "astro contour"
        if K.bool(m["roche lobe"], true) and k == 1 and not m.levels then st = "astro roche lobe" end
        for _, line in ipairs(c.lines) do
          if #line > 2 then
            local p = {}
            for _, xy in ipairs(line) do p[#p + 1] = pt(xy[1] * s, xy[2] * s) end
            local closed = (abs(line[1][1] - line[#line][1]) < 1e-9 and abs(line[1][2] - line[#line][2]) < 1e-9)
            out[#out + 1] = "\\draw" .. opt(st, rest) .. " " .. table.concat(p, " -- ") .. (closed and " -- cycle" or "") .. ";"
          end
        end
      end
    end
    -- Koerper
    local id = m.name and K.trim(m.name) or "L"
    out[#out + 1] = "\\coordinate (" .. id .. "-M1) at " .. pt(-mu * s, 0) .. ";"
    out[#out + 1] = "\\coordinate (" .. id .. "-M2) at " .. pt((1 - mu) * s, 0) .. ";"
    out[#out + 1] = "\\coordinate (" .. id .. "-S) at (0,0);"
    if K.bool(m.bodies, true) then
      local bs = K.eval(m["body size"] or "3") or 3
      out[#out + 1] = "\\fill[astro body 1] (" .. id .. "-M1) circle[radius=" .. f4(bs * (1 - mu) ^ (1 / 3)) .. "pt];"
      out[#out + 1] = "\\fill[astro body 2] (" .. id .. "-M2) circle[radius=" .. f4(bs * mu ^ (1 / 3)) .. "pt];"
    end
    for i = 1, 5 do
      out[#out + 1] = "\\coordinate (" .. id .. i .. ") at " .. pt(L[i][1] * s, L[i][2] * s) .. ";"
    end
    if K.bool(m.points, true) then
      local anch = { "south", "south west", "south east", "south", "north" }
      for i = 1, 5 do
        out[#out + 1] = "\\node[astro lagrange point] at (" .. id .. i .. ") {};"
        if K.bool(m.labels, true) then
          out[#out + 1] = "\\node[astro lagrange label, anchor=" .. anch[i] .. "] at (" .. id .. i .. ") {$L_" .. i .. "$};"
        end
      end
    end
    return table.concat(out, "\n")
  end)
  A.lagrangevalue = guard(function(qs, which, what, raw)
    local qq = K.eval(qs) or 0.3
    local mu = qq / (1 + qq)
    local L = O.lagrange(mu)
    local i = tonumber((K.trim(which):gsub("^L", "")))
    if not i or not L[i] then error("Lagrange-Punkt '" .. which .. "' unbekannt", 0) end
    what = K.trim(what)
    local v
    if what == "x" then v = L[i][1] elseif what == "y" then v = L[i][2]
    elseif what == "phi" then v = O.roche(L[i][1], L[i][2], mu)
    elseif what == "d2" then v = abs(L[i][1] - (1 - mu))     -- Abstand vom kleineren Koerper
    elseif what == "lobe" then v = O.eggleton(1 / qq)         -- Roche-Volumen des Hauptkoerpers
    elseif what == "lobe2" then v = O.eggleton(qq)
    else error("Größe '" .. what .. "' unbekannt (x, y, phi, d2, lobe, lobe2)", 0) end
    return raw == "raw" and num(v) or ("\\num{" .. string.format("%.4f", v) .. "}")
  end)

  ---------------------------------------------------------------------------
  -- Bahn eines Probekoerpers im Feld fester Massen
  ---------------------------------------------------------------------------
  local known_t = { unit = 1, ["length unit"] = 1, bodies = 1, start = 1, velocity = 1, time = 1,
    samples = 1, ["draw bodies"] = 1, rmax = 1, ["velocity unit"] = 1 }
  A.trajectory = guard(function(spec)
    local Os = K.parse(spec)
    local m = Os.map
    local s, lu = scale(m)
    local bodies = {}
    local bl = K.trim(m.bodies or "{m=1 Mearth}")
    local items = bl:sub(1, 1) == "{" and K.splittop(bl) or { bl }
    for _, b in ipairs(items) do
      local mb = K.parse(K.stripbraces(K.trim(b))).map
      bodies[#bodies + 1] = {
        m = q(mb.m or mb.mass or "1 Mearth", "Mearth"),
        x = q(mb.x or "0", lu), y = q(mb.y or "0", lu),
        R = mb.R and q(mb.R, lu) or nil,
      }
    end
    local st = K.splittop(K.stripbraces(K.trim(m.start or "{1,0}")))
    local x0, y0 = q(st[1], lu), q(st[2], lu)
    local vu = m["velocity unit"] and K.trim(m["velocity unit"]) or "km/s"
    local vv = K.splittop(K.stripbraces(K.trim(m.velocity or "{0,1}")))
    local vx0, vy0 = q(vv[1], vu), q(vv[2], vu)
    local T = q(m.time or "1 d", "d")
    local ts, ys = O.integrate(bodies, x0, y0, vx0, vy0, T,
      { rmax = m.rmax and q(m.rmax, lu) or nil })
    local p = {}
    local step = math.max(1, math.floor(#ys / (tonumber(m.samples) or 400)))
    for i = 1, #ys, step do p[#p + 1] = pt(ys[i][1] * s, ys[i][2] * s) end
    if (#ys - 1) % step ~= 0 then p[#p + 1] = pt(ys[#ys][1] * s, ys[#ys][2] * s) end
    local out = { "\\draw" .. opt("astro trajectory", tikzrest(Os, known_t)) .. " " .. table.concat(p, " -- ") .. ";" }
    if K.bool(m["draw bodies"], false) then
      for _, b in ipairs(bodies) do
        if b.R then
          out[#out + 1] = "\\filldraw[astro body] " .. pt(b.x * s, b.y * s) .. " circle[radius=" .. f4(b.R * s) .. "];"
        else
          out[#out + 1] = "\\fill[astro orbit focus] " .. pt(b.x * s, b.y * s) .. " circle[radius=2pt];"
        end
      end
    end
    return table.concat(out, "\n")
  end)
end
