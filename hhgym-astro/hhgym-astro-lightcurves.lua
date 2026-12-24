-- hhgym-astro-lightcurves.lua -- Bibliothek lightcurves von hhgym-astro:
-- Transitlichtkurven mit Skizze, Bedeckungsveraenderliche, Radialgeschwindigkeit,
-- Pulsationsveraenderliche, Masse-Radius-Diagramm, Transmissionsspektren.
-- Rechnungen in hhgym-base-lightcurves.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local K = require('hhgym-base')
local U = require('hhgym-base-units')
local N = require('hhgym-base-num')
local LC = require('hhgym-base-lightcurves')
local RA = require('hhgym-base-radiation')
local sin, cos, sqrt, pi, abs = math.sin, math.cos, math.sqrt, math.pi, math.abs

return function(A, H)
  local err = H.err
  local function guard(f)
    return function(...)
      local ok, r = pcall(f, ...)
      if ok then return r end
      return err(tostring(r))
    end
  end
  local function L(lang, de, en) return lang == "de" and de or en end
  local function f4(x) return string.format("%.5g", x) end
  local function fmtnum(x, digits, lang)
    local s = string.format("%." .. (digits or 1) .. "f", x)
    if s:match("^%-0%.?0*$") then s = s:sub(2) end
    if lang == "de" then s = s:gsub("%.", "{,}") end
    return s
  end
  local function num(s, d) return K.eval(s or "") or d end
  -- Groesse mit Einheit -> Zahl in der Zieleinheit (ohne Einheit: Zahl so wie sie ist)
  local function q(s, unit, d)
    if s == nil then return d end
    s = K.trim(tostring(s))
    local v = K.eval(s)
    if v then return v end
    local x, e = U.quantity(s, unit, unit)
    if not x then error(e, 0) end
    return x / U.parse(unit).f
  end
  local function axisend(out, m)
    out[#out + 1] = "\\end{axis}"
  end
  local function title(m)
    return m.title and (", title={" .. K.stripbraces(tostring(m.title)) .. "}") or ""
  end
  local function extra(m)
    return m.axis and ("," .. K.stripbraces(tostring(m.axis))) or ""
  end

  ---------------------------------------------------------------------------
  -- Transitsystem aus Optionen
  ---------------------------------------------------------------------------
  local function transitsys(m)
    local ld = K.trim(tostring(m.ld or "0.4,0.25"))
    local u1, u2 = ld:match("^%s*([%-%d%.]+)%s*,%s*([%-%d%.]+)")
    if ld == "none" or ld == "false" then u1, u2 = 0, 0 end
    local par = {
      P = q(m.period, "d", 3),
      e = num(m.e, 0), w = num(m.w, 90),
      p = num(m.rp, 0.1), u1 = tonumber(u1) or 0.4, u2 = tonumber(u2) or 0.25,
      ag = m.albedo and num(m.albedo, 0) or nil, night = num(m.night, 0),
      fp = m.fp and num(m.fp, 0) or 0,
    }
    -- a: a/R* direkt (Zahl) oder aus a und Sternradius
    if m.a and not K.eval(m.a) then
      par.a = q(m.a, "m") / q(m.rstar or "1 Rsun", "m")
    else par.a = num(m.a, 10) end
    if m.b then par.b = num(m.b, 0) else par.inc = num(m.inc, 90) end
    return LC.system(par), par
  end

  A.transitvalue = guard(function(reg, spec, field, lang)
    local m = K.parse(spec).map
    local s = transitsys(m)
    local c = LC.contacts(s)
    field = K.trim(field or "depth")
    if field == "depth" then return fmtnum(c.depth * 100, 3, lang) .. "\\,\\%" end
    if field == "ppm" then return fmtnum(c.depth * 1e6, 0, lang) .. "\\,ppm" end
    if field == "duration" or field == "T14" then return fmtnum(c.T14 * 24, 2, lang) .. "\\,h" end
    if field == "T23" then return fmtnum(c.T23 * 24, 2, lang) .. "\\,h" end
    if field == "b" then return fmtnum(c.b, 2, lang) end
    if field == "inc" then return fmtnum(s.inc, 2, lang) .. "\\textdegree" end
    if field == "fp" then return fmtnum(s.fp * 1e6, 1, lang) .. "\\,ppm" end
    error("Feld '" .. field .. "' unbekannt", 0)
  end)

  ---------------------------------------------------------------------------
  -- Transitlichtkurve
  ---------------------------------------------------------------------------
  A.transit = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local s = transitsys(m)
    local c = LC.contacts(s)
    local W, Hh = m.width or "11cm", m.height or "6cm"
    local mode = K.trim(tostring(m.x or "hours"))       -- hours | phase
    local full = K.bool(m.orbit, false)                  -- ganze Bahn (Phase 0..1)
    if full then mode = "phase" end
    local ppm = K.bool(m.ppm, full)
    local range = num(m.range, nil)
    local t0, t1
    if full then t0, t1 = -0.25 * s.P, 0.75 * s.P
    else
      local half = range and (range / 2 / 24) or math.max(c.T14 * 0.9, 0.05 * s.P / 2)
      if range == nil and c.T14 > 0 then half = c.T14 * 0.85 end
      t0, t1 = -half, half
    end
    local function X(t)
      if mode == "phase" then return t / s.P end
      return t * 24
    end
    local function Y(f) return ppm and (f - 1) * 1e6 or f end
    local n = num(m.samples, full and 400 or 300)
    local pts, ymin = {}, 1
    for i = 0, n do
      local t = t0 + (t1 - t0) * i / n
      local f = LC.transit(s, t)
      ymin = math.min(ymin, f)
      pts[#pts + 1] = "(" .. f4(X(t)) .. "," .. f4(Y(f)) .. ")"
    end
    local opts = "astro axis, width=" .. W .. ", height=" .. Hh .. ", xmin=" .. f4(X(t0)) .. ", xmax=" .. f4(X(t1)) ..
      ", xlabel={" .. (mode == "phase" and L(lang, "Phase", "phase") or L(lang, "Zeit zur Transitmitte (h)", "time from mid-transit (h)")) ..
      "}, ylabel={" .. (ppm and L(lang, "Fluss $-1$ (ppm)", "flux $-1$ (ppm)") or L(lang, "relativer Fluss", "relative flux")) ..
      "}, scaled y ticks=false, yticklabel style={/pgf/number format/.cd, fixed, precision=4}"
    -- ganze Bahn: Ausschnitt um Sekundaerbedeckung und Phasenkurve (Transit unten abgeschnitten)
    if full and K.bool(m.zoom, s.fp > 0) and s.fp > 0 then
      local top = s.fp * (1 - s.night) + s.fp * s.night
      opts = opts .. ", ymin=" .. f4(Y(1 - 1.2 * top)) .. ", ymax=" .. f4(Y(1 + 1.3 * top)) .. ", clip=true"
    end
    opts = opts .. title(m) .. extra(m)
    local out = { "\\begin{axis}[" .. opts .. "]" }
    -- Messwerte (synthetisch)
    if m.noise then
      local sig = num(m.noise, 0.001)
      local R = N.rng(num(m.seed, 1))
      local nd = num(m.points, 80)
      local dp = {}
      for i = 0, nd do
        local t = t0 + (t1 - t0) * i / nd
        local f = LC.transit(s, t) + R.normal(0, sig)
        dp[#dp + 1] = "(" .. f4(X(t)) .. "," .. f4(Y(f)) .. ")"
      end
      out[#out + 1] = "\\addplot[astro lc data] coordinates {" .. table.concat(dp, " ") .. "};"
    end
    out[#out + 1] = "\\addplot[astro lc model] coordinates {" .. table.concat(pts, " ") .. "};"
    if K.bool(m.contacts, not full) and c.t1 then
      for k, tk in ipairs({ c.t1, c.t2, c.t3, c.t4 }) do
        if tk then
          local fk = LC.transit(s, tk)
          out[#out + 1] = "\\draw[astro lc contact] (axis cs:" .. f4(X(tk)) .. "," .. f4(Y(fk)) ..
            ") -- (axis cs:" .. f4(X(tk)) .. "," .. f4(Y(1 + (1 - ymin) * 0.12)) .. ") node[astro lc contact label] {" ..
            k .. "};"
        end
      end
    end
    if K.bool(m.depth, not full) then
      out[#out + 1] = "\\draw[astro lc depth] (axis cs:" .. f4(X(0)) .. "," .. f4(Y(1)) .. ") -- (axis cs:" ..
        f4(X(0)) .. "," .. f4(Y(1 - c.depth)) .. ") node[astro lc depth label] {$\\Delta F = " ..
        fmtnum(c.depth * 100, 2, lang) .. "\\,\\%$};"
    end
    axisend(out, m)
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Skizze: Sternscheibe mit Randverdunkelung, Planetenbahn und Kontakten
  ---------------------------------------------------------------------------
  A.transitsketch = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local s = transitsys(m)
    local c = LC.contacts(s)
    local R = num(m.radius, 2)
    local out = {}
    -- Randverdunkelung: Ringe von aussen nach innen
    local base = K.trim(tostring(m.color or "astro-orange"))
    local nr = 24
    for k = nr, 1, -1 do
      local r = k / nr
      local Iv = LC.intensity(r - 0.5 / nr, s.u1, s.u2)
      out[#out + 1] = string.format("\\fill[%s!%d!black] (0,0) circle[radius=%s];", base, math.floor(100 * (0.35 + 0.65 * Iv) + 0.5), f4(R * r))
    end
    out[#out + 1] = "\\draw[astro lc star rim] (0,0) circle[radius=" .. f4(R) .. "];"
    -- Bahn als Sehne (Projektion), Planetenpositionen bei den Kontakten
    local Xa, Ya = LC.pos(s, c.t1 and c.t1 * 1.6 or -0.05 * s.P)
    local Xb, Yb = LC.pos(s, c.t4 and c.t4 * 1.6 or 0.05 * s.P)
    out[#out + 1] = "\\draw[astro lc chord] (" .. f4(R * Xa) .. "," .. f4(R * Ya) .. ") -- (" .. f4(R * Xb) .. "," .. f4(R * Yb) .. ");"
    for k, tk in ipairs({ c.t1, c.t2, 0, c.t3, c.t4 }) do
      if tk then
        local x, y = LC.pos(s, tk)
        local mid = (tk == 0)
        out[#out + 1] = "\\fill[astro lc planet" .. (mid and "" or ", opacity=0.55") .. "] (" .. f4(R * x) .. "," .. f4(R * y) ..
          ") circle[radius=" .. f4(R * s.p) .. "];"
        if not mid then
          local lab = ({ 1, 2, nil, 3, 4 })[k]
          out[#out + 1] = "\\node[astro lc contact label, anchor=" .. (y >= 0 and "south" or "north") .. "] at (" ..
            f4(R * x) .. "," .. f4(R * y + (y >= 0 and 1 or -1) * R * s.p) .. ") {" .. lab .. "};"
        end
      end
    end
    if K.bool(m["impact"], true) and s.b > 0.02 then
      local _, yb = LC.pos(s, 0)
      out[#out + 1] = "\\draw[astro lc impact] (0,0) -- (0," .. f4(R * yb) .. ") node[midway, astro lc impact label] {$b$};"
    end
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Bedeckungsveraenderlicher
  ---------------------------------------------------------------------------
  A.eclipsingbinary = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local ld1 = K.trim(tostring(m.ld1 or m.ld or "0.5,0.2"))
    local ld2 = K.trim(tostring(m.ld2 or m.ld or "0.5,0.2"))
    local a1, b1 = ld1:match("([%-%d%.]+)%s*,%s*([%-%d%.]+)")
    local a2, b2 = ld2:match("([%-%d%.]+)%s*,%s*([%-%d%.]+)")
    local par = { P = q(m.period, "d", 2), r1 = num(m.r1, 0.2), r2 = num(m.r2, 0.15), inc = num(m.inc, 88),
      e = num(m.e, 0), w = num(m.w, 90), u1a = tonumber(a1) or 0.5, u2a = tonumber(b1) or 0.2,
      u1b = tonumber(a2) or 0.5, u2b = tonumber(b2) or 0.2 }
    -- Flaechenhelligkeit: J direkt oder aus Temperaturen (Planck bei lambda)
    if m.J then par.J = num(m.J, 0.5)
    elseif m.T1 and m.T2 then
      local lam = q(m.lambda or "550 nm", "m")
      par.J = RA.planck_lambda(lam, num(m.T2, 5000)) / RA.planck_lambda(lam, num(m.T1, 6000))
    else par.J = 0.5 end
    local W, Hh = m.width or "11cm", m.height or "6cm"
    local mag = K.bool(m.magnitudes, false)
    local n = num(m.samples, 400)
    local pts = {}
    for i = 0, n do
      local ph = -0.25 + 1.0 * i / n
      local f = LC.binary(par, ph * par.P)
      pts[#pts + 1] = "(" .. f4(ph) .. "," .. f4(mag and (-2.5 * math.log10(f)) or f) .. ")"
    end
    local opts = "astro axis, width=" .. W .. ", height=" .. Hh .. ", xmin=-0.25, xmax=0.75, xlabel={" ..
      L(lang, "Phase", "phase") .. "}, ylabel={" .. (mag and L(lang, "$\\Delta m$ (mag)", "$\\Delta m$ (mag)") or
      L(lang, "relativer Fluss", "relative flux")) .. "}" .. (mag and ", y dir=reverse" or "") .. title(m) .. extra(m)
    local out = { "\\begin{axis}[" .. opts .. "]", "\\addplot[astro lc model] coordinates {" .. table.concat(pts, " ") .. "};" }
    if K.bool(m.labels, true) then
      local f0 = LC.binary(par, 0)
      local f5 = LC.binary(par, 0.5 * par.P)
      local Y = function(f) return mag and (-2.5 * math.log10(f)) or f end
      out[#out + 1] = "\\node[astro lc eclipse label] at (axis cs:0," .. f4(Y(f0)) .. ") {" ..
        L(lang, "Hauptminimum", "primary eclipse") .. "};"
      out[#out + 1] = "\\node[astro lc eclipse label] at (axis cs:0.5," .. f4(Y(f5)) .. ") {" ..
        L(lang, "Nebenminimum", "secondary eclipse") .. "};"
    end
    axisend(out, m)
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Radialgeschwindigkeitskurve
  ---------------------------------------------------------------------------
  A.rvcurve = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local P = q(m.period, "d", 4.23)
    local e, w = num(m.e, 0), num(m.w, 90)
    local Kv
    if m.K then Kv = q(m.K, "m/s")
    else
      Kv = LC.K(P * 86400, q(m.planet or "0.47 Mjup", "kg"), q(m.star or "1.1 Msun", "kg"), num(m.inc, 90), e)
    end
    local gam = m.gamma and q(m.gamma, "m/s") or 0
    local par = { P = P, e = e, w = w, K = Kv, gamma = gam, tp = 0 }
    local W, Hh = m.width or "11cm", m.height or "6cm"
    local cycles = num(m.cycles, 1)
    local n = num(m.samples, 300)
    local pts = {}
    for i = 0, n do
      local ph = cycles * i / n
      pts[#pts + 1] = "(" .. f4(ph) .. "," .. f4(LC.rv(par, ph * P)) .. ")"
    end
    local opts = "astro axis, width=" .. W .. ", height=" .. Hh .. ", xmin=0, xmax=" .. cycles ..
      ", xlabel={" .. L(lang, "Phase (ab Periastron)", "phase (from periastron)") .. "}, ylabel={" ..
      L(lang, "Radialgeschwindigkeit", "radial velocity") .. " $v_r$ (m/s)}" .. title(m) .. extra(m)
    local out = { "\\begin{axis}[" .. opts .. "]" }
    if m.noise then
      local R = N.rng(num(m.seed, 1))
      local sig = q(m.noise, "m/s")
      local nd = num(m.points, 25)
      local dp = {}
      for _ = 1, nd do
        local ph = R.uniform() * cycles
        dp[#dp + 1] = "(" .. f4(ph) .. "," .. f4(LC.rv(par, ph * P) + R.normal(0, sig)) .. ") +- (0," .. f4(sig) .. ")"
      end
      out[#out + 1] = "\\addplot[astro lc data, error bars/.cd, y dir=both, y explicit] coordinates {" .. table.concat(dp, " ") .. "};"
    end
    out[#out + 1] = "\\addplot[astro lc model] coordinates {" .. table.concat(pts, " ") .. "};"
    if K.bool(m.marks, true) then
      out[#out + 1] = "\\draw[astro lc gamma] (axis cs:0," .. f4(gam) .. ") -- (axis cs:" .. cycles .. "," .. f4(gam) ..
        ") node[astro lc gamma label] {$\\gamma$};"
      -- K: halbe Spannweite
      local vmax, vmin = -1e99, 1e99
      local tmax
      for i = 0, 400 do
        local v = LC.rv(par, i / 400 * P)
        if v > vmax then vmax, tmax = v, i / 400 end
        vmin = math.min(vmin, v)
      end
      out[#out + 1] = "\\draw[astro lc K] (axis cs:" .. f4(tmax) .. "," .. f4((vmax + vmin) / 2) .. ") -- (axis cs:" ..
        f4(tmax) .. "," .. f4(vmax) .. ") node[midway, astro lc K label] {$K=" .. fmtnum(Kv, Kv < 10 and 1 or 0, lang) ..
        "\\,\\mathrm{m/s}$};"
    end
    axisend(out, m)
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Pulsationsveraenderliche (Vorlagen)
  ---------------------------------------------------------------------------
  A.pulsation = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local list = {}
    for x in K.stripbraces(tostring(m.type or "cepheid")):gmatch("[^;,]+") do list[#list + 1] = K.trim(x) end
    local W, Hh = m.width or "11cm", m.height or "6cm"
    local cycles = num(m.cycles, 2)
    local opts = "astro axis, width=" .. W .. ", height=" .. Hh .. ", xmin=0, xmax=" .. cycles .. ", y dir=reverse, xlabel={" ..
      L(lang, "Phase", "phase") .. "}, ylabel={$\\Delta m$ (mag)}, legend pos=outer north east, legend style={font=\\scriptsize}" ..
      title(m) .. extra(m)
    local out = { "\\begin{axis}[" .. opts .. "]" }
    for _, k in ipairs(list) do
      local tp = LC.templates[k]
      if not tp then error("Vorlage '" .. k .. "' unbekannt (cepheid, rrab, rrc, mira)", 0) end
      local amp = num(m.amplitude, tp.amp)
      local rise = num(m.rise, tp.rise)
      local pts = {}
      for i = 0, 400 do
        local ph = cycles * i / 400
        pts[#pts + 1] = "(" .. f4(ph) .. "," .. f4(LC.pulsation(ph, amp, rise)) .. ")"
      end
      out[#out + 1] = "\\addplot+[astro curve] coordinates {" .. table.concat(pts, " ") .. "};"
      out[#out + 1] = "\\addlegendentry{" .. L(lang, tp.de, tp.en) .. "}"
    end
    axisend(out, m)
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Masse-Radius-Diagramm von Planeten
  ---------------------------------------------------------------------------
  A.planetmr = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local W, Hh = m.width or "11cm", m.height or "7.5cm"
    local xmin, xmax = num(m.xmin, 0.05), num(m.xmax, 3000)
    local ymin, ymax = num(m.ymin, 0.3), num(m.ymax, 30)
    local opts = "astro axis, width=" .. W .. ", height=" .. Hh .. ", xmode=log, ymode=log, xmin=" .. xmin ..
      ", xmax=" .. xmax .. ", ymin=" .. ymin .. ", ymax=" .. ymax .. ", xlabel={" .. L(lang, "Masse", "mass") ..
      " $M/M_\\oplus$}, ylabel={" .. L(lang, "Radius", "radius") .. " $R/R_\\oplus$}, log ticks with fixed point" ..
      ", legend pos=north west, legend style={font=\\scriptsize}" .. title(m) .. extra(m)
    local out = { "\\begin{axis}[" .. opts .. "]" }
    local function curve(f, a, b, style, leg)
      local pts = {}
      for i = 0, 120 do
        local M = 10 ^ (math.log10(a) + (math.log10(b) - math.log10(a)) * i / 120)
        pts[#pts + 1] = "(" .. f4(M) .. "," .. f4(f(M)) .. ")"
      end
      out[#out + 1] = "\\addplot[" .. style .. "] coordinates {" .. table.concat(pts, " ") .. "};"
      out[#out + 1] = "\\addlegendentry{" .. leg .. "}"
    end
    if K.bool(m.compositions, true) then
      curve(function(M) return LC.rocky(M, 1) end, xmin, 30, "astro mr iron", L(lang, "Eisen", "iron"))
      curve(function(M) return LC.rocky(M, 0.33) end, xmin, 30, "astro mr earth", L(lang, "erdähnlich", "Earth-like"))
      curve(function(M) return LC.rocky(M, 0) end, xmin, 30, "astro mr rock", L(lang, "Gestein", "rock"))
    end
    if K.bool(m.forecaster, true) then
      curve(LC.forecaster, xmin, xmax, "astro mr mean", L(lang, "Mittel (Chen \\& Kipping)", "mean (Chen \\& Kipping)"))
    end
    local which = K.trim(tostring(m.planets or "all"))
    if which ~= "none" and which ~= "false" then
      for _, p in ipairs(LC.planets) do
        if which == "all" or (which == "solar" and p[5]) or (which == "exo" and not p[5]) then
          local lab = K.trim(tostring(m.labels or "auto"))
          local show = lab == "true" or (lab == "auto" and not p[1]:find("TRAPPIST%-1 [^e]"))
          out[#out + 1] = "\\fill[" .. (p[5] and "astro mr solar" or "astro mr exo") .. "] (axis cs:" .. f4(p[3]) .. "," ..
            f4(p[4]) .. ") circle[radius=1.7pt]" .. (show and
            (" node[astro mr label] {" .. L(lang, p[1], p[2]) .. "}") or "") .. ";"
        end
      end
    end
    axisend(out, m)
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Transmissionsspektrum (schematisch)
  ---------------------------------------------------------------------------
  A.transmission = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    -- Skalenhoehe H = k T / (mu m_H g); Planet: Radius, Masse; Stern: Radius
    local T = num(m.T, 1100)
    local mu = num(m.mu, 2.3)
    local Rp = q(m.planet or "1.27 Rjup", "m")
    local Mp = q(m.mass or "0.28 Mjup", "kg")
    local Rs = q(m.star or "0.94 Rsun", "m")
    local g = U.const.G.value * Mp / (Rp * Rp)
    local Hm = U.const.kB.value * T / (mu * 1.6735575e-27 * g)
    local mol = {}
    for k, v in (K.stripbraces(tostring(m.molecules or "H2O=1000, CO2=100")) .. ","):gmatch("%s*([%w]+)%s*=%s*([^,]+),") do
      mol[k] = K.eval(v)
    end
    local atoms = {}
    for k, v in (K.stripbraces(tostring(m.atoms or "Na I=30, K I=10")) .. ","):gmatch("%s*([^=,]+)%s*=%s*([^,]+),") do
      atoms[K.trim(k)] = K.eval(v)
    end
    local par = { rayleigh = num(m.rayleigh, 1), molecules = mol, atoms = atoms, width = num(m["line width"], 0.004),
      H = Hm / Rs, p = Rp / Rs, cloud = m.clouds and num(m.clouds, nil) or nil }
    local l0, l1 = num(m.from, 0.4), num(m.to, 5.2)
    local W, Hh = m.width or "11cm", m.height or "6cm"
    local ppm = K.bool(m.ppm, true)
    local pts = {}
    local n = num(m.samples, 600)
    for i = 0, n do
      local lam = l0 * (l1 / l0) ^ (i / n)
      local d = LC.transmission(lam, par)
      pts[#pts + 1] = "(" .. f4(lam) .. "," .. f4(ppm and d * 1e6 or d * 100) .. ")"
    end
    local opts = "astro axis, width=" .. W .. ", height=" .. Hh .. ", xmode=log, xmin=" .. l0 .. ", xmax=" .. l1 ..
      ", log ticks with fixed point, xtick={0.5,1,2,3,4,5}, xlabel={" .. L(lang, "Wellenlänge", "wavelength") ..
      " $\\lambda$ ($\\mu$m)}, ylabel={" .. L(lang, "Transittiefe", "transit depth") .. (ppm and " (ppm)" or " (\\%)") ..
      "}, scaled y ticks=false" .. title(m) .. extra(m)
    local out = { "\\begin{axis}[" .. opts .. "]" }
    if K.bool(m.bands, true) then
      -- Banden beschriften: staerkste Bande je Molekuel im Bereich
      for sp, X in pairs(mol) do
        local best
        for _, b in ipairs(LC.bands[sp] or {}) do
          if b[1] > l0 and b[1] < l1 and (not best or b[2] > best[2]) then best = b end
        end
        if best and X and X > 0 then
          local d = LC.transmission(best[1], par)
          out[#out + 1] = "\\node[astro tr band label] at (axis cs:" .. f4(best[1]) .. "," .. f4(ppm and d * 1e6 or d * 100) ..
            ") {" .. sp:gsub("(%d)", "$_%1$") .. "};"
        end
      end
      for ion, X in pairs(atoms) do
        local Lq = require('hhgym-base-atomic').ions[ion]
        if Lq and X and X > 0 then
          local l = Lq[1][1] * 1e-4
          if l > l0 and l < l1 then
            local d = LC.transmission(l, par)
            out[#out + 1] = "\\node[astro tr band label] at (axis cs:" .. f4(l) .. "," .. f4(ppm and d * 1e6 or d * 100) ..
              ") {" .. ion:gsub(" ", "\\,") .. "};"
          end
        end
      end
    end
    out[#out + 1] = "\\addplot[astro tr spectrum] coordinates {" .. table.concat(pts, " ") .. "};"
    if m.noise then
      local R = N.rng(num(m.seed, 1))
      local sig = num(m.noise, 100)
      local nd = num(m.points, 40)
      local dp = {}
      for i = 0, nd do
        local lam = l0 * (l1 / l0) ^ ((i + 0.5) / (nd + 1))
        local d = LC.transmission(lam, par)
        dp[#dp + 1] = "(" .. f4(lam) .. "," .. f4((ppm and d * 1e6 or d * 100) + R.normal(0, sig)) .. ") +- (0," .. f4(sig) .. ")"
      end
      out[#out + 1] = "\\addplot[astro lc data, error bars/.cd, y dir=both, y explicit] coordinates {" .. table.concat(dp, " ") .. "};"
    end
    if K.bool(m["scale height"], true) then
      out[#out + 1] = "\\node[astro tr info] at (rel axis cs:0.02,0.97) {$H = " .. fmtnum(Hm / 1000, 0, lang) ..
        "\\,\\mathrm{km}$, $2H R_p/R_*^2 = " .. fmtnum(2 * Hm * Rp / (Rs * Rs) * 1e6, 0, lang) .. "\\,\\mathrm{ppm}$};"
    end
    axisend(out, m)
    return table.concat(out, "\n")
  end)
end
