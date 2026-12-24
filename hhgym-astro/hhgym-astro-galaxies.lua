-- hhgym-astro-galaxies.lua -- Bibliothek galaxies von hhgym-astro: Rotationskurven
-- mit Komponenten, Dichteprofile von Halos und Sphaeroiden, Sersic-Profile,
-- BPT-Diagramme, Jeans-Diagramm, Werte.
-- Rechnungen und Modelle in hhgym-base-galaxies.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local K = require('hhgym-base')
local U = require('hhgym-base-units')
local G = require('hhgym-base-galaxies')
local log10, log = math.log10, math.log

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
  local function q(s, unit, d)
    if s == nil then return d end
    s = K.trim(tostring(s))
    local v = K.eval(s)
    if v then return v end
    local x, e = U.quantity(s, unit, unit)
    if not x then error(e, 0) end
    return x / U.parse(unit).f
  end
  local function items(s)
    local out = {}
    for x in tostring(s or ""):gmatch("[^;]+") do
      x = K.trim(x)
      if x ~= "" then out[#out + 1] = x end
    end
    return out
  end
  local function pow10(x, lang)
    local e = math.floor(log10(x) + 1e-9)
    local m = x / 10 ^ e
    if math.abs(m - 1) < 1e-6 then
      if e >= 0 and e <= 3 then return tostring(math.floor(x + 0.5)) end
      return "10^{" .. e .. "}"
    end
    return fmtnum(m, 1, lang) .. "\\cdot 10^{" .. e .. "}"
  end
  local function head(m, opts)
    opts = "astro axis, width=" .. (m.width or "11cm") .. ", height=" .. (m.height or "7cm") .. ", " .. opts
    if m.title then opts = opts .. ", title={" .. K.stripbraces(tostring(m.title)) .. "}" end
    if m.axis then opts = opts .. "," .. K.stripbraces(tostring(m.axis)) end
    return "\\begin{axis}[" .. opts .. "]"
  end
  local function sample(f, a, b, n, logx)
    local pts = {}
    for k = 0, n do
      local x = logx and 10 ^ (log10(a) + k / n * (log10(b) - log10(a))) or a + k / n * (b - a)
      local y = f(x)
      if y and y == y and y ~= math.huge and y ~= -math.huge then
        pts[#pts + 1] = "(" .. f4(x) .. "," .. f4(y) .. ")"
      end
    end
    return table.concat(pts, " ")
  end
  local function dataplots(out, reg, m, spec, style, lang)
    if not m.data then return end
    for _, nm in ipairs(items(K.stripbraces(tostring(m.data)))) do
      local s = A.data(reg, nm, spec, style, lang)
      out[#out + 1] = s
    end
  end

  -- Galaxie aus Optionen (Vorgabe: Milchstrasse)
  local function galaxyof(m)
    local base = (m.galaxy and K.trim(tostring(m.galaxy)) ~= "milkyway") and {} or G.milkyway
    local specs = {}
    for _, nm in ipairs({ "bulge", "disk", "gas", "halo" }) do
      local v = m[nm]
      if v == nil then specs[nm] = base[nm] else specs[nm] = K.stripbraces(tostring(v)) end
    end
    return G.galaxy(specs)
  end
  local compname = {
    bulge = { "Bulge", "bulge" }, disk = { "Sternscheibe", "stellar disk" },
    gas = { "Gas", "gas" }, halo = { "Dunkle Materie", "dark matter" },
  }

  ---------------------------------------------------------------------------
  -- Rotationskurve
  ---------------------------------------------------------------------------
  A.rotationcurve = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local g = galaxyof(m)
    local rmax = q(m.rmax, "kpc", 30)
    local rmin = rmax / 400
    -- groesste Geschwindigkeit fuer die Achse
    local vtop = 0
    for k = 1, 200 do
      local R = rmax * k / 200
      vtop = math.max(vtop, g.v(R))
      for _, nm in ipairs(g.names) do vtop = math.max(vtop, g.parts[nm].v(R)) end
    end
    local vmax = q(m.vmax, "km/s", math.ceil(vtop * 1.15 / 50) * 50)
    local out = { head(m, "xmin=0, xmax=" .. f4(rmax) .. ", ymin=0, ymax=" .. f4(vmax) ..
      ", xlabel={" .. L(lang, "Abstand vom Zentrum", "distance from centre") .. " $R$ (kpc)}, ylabel={" ..
      L(lang, "Rotationsgeschwindigkeit", "rotation velocity") .. " $v$ (km/s)}" ..
      (K.bool(m.legend, true) and ", astro rc legend" or "")) }
    local leg = K.bool(m.legend, true)
    local function add(style, f, label)
      out[#out + 1] = "\\addplot[" .. style .. "] coordinates {" .. sample(f, rmin, rmax, 150) .. "};"
      if leg and label then out[#out + 1] = "\\addlegendentry{" .. label .. "}" end
    end
    if K.bool(m.components, true) then
      for _, nm in ipairs(g.names) do
        local c = g.parts[nm]
        add("astro rc " .. nm, function(R) return c.v(R) end, L(lang, compname[nm][1], compname[nm][2]))
      end
    end
    local bary = { bulge = true, disk = true, gas = true }
    if K.bool(m.visible, true) and g.parts.halo then
      add("astro rc visible", function(R) return g.v(R, bary) end, L(lang, "sichtbare Materie", "visible matter"))
    end
    if m.kepler ~= nil and K.bool(m.kepler, false) ~= false then
      local Mv = g.mass(bary)
      local R0 = math.max(rmax * 0.15, 1)
      add("astro rc kepler", function(R) return R >= R0 and math.sqrt(G.G * Mv / R) or 0 / 0 end,
        L(lang, "Kepler (sichtbare Masse im Zentrum)", "Kepler (visible mass at centre)"))
    end
    if K.bool(m.total, true) then
      add("astro rc total", function(R) return g.v(R) end, L(lang, "gesamt", "total"))
    end
    if m.sun ~= nil and K.bool(m.sun, false) ~= false then
      local R0 = (K.trim(tostring(m.sun)) == "true") and 8.2 or q(m.sun, "kpc", 8.2)
      local v0 = g.v(R0)
      out[#out + 1] = "\\draw[astro rc sun] (axis cs:" .. f4(R0) .. ",0) -- (axis cs:" .. f4(R0) .. "," .. f4(v0) ..
        ") node[astro rc sun label] {" .. L(lang, "Sonne", "Sun") .. "};"
      out[#out + 1] = "\\fill[astro rc sun] (axis cs:" .. f4(R0) .. "," .. f4(v0) .. ") circle[radius=1.6pt];"
    end
    dataplots(out, reg, m, "x unit=kpc, y unit=km/s, legend=" .. (leg and "true" or "false"), "astro rc data", lang)
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Dichteprofile im Vergleich (dimensionslos: r/r_s)
  ---------------------------------------------------------------------------
  local function unitcomp(kind, alpha)
    if kind == "sis" then return G.component("sis", { v = 1 }) end
    if G.kinds[kind].par[1] == "M" then return G.component(kind, { M = 1, a = 1 }) end
    return G.component(kind, { rho0 = 1, rs = 1, alpha = alpha })
  end
  A.densityprofiles = guard(function(reg, spec, list, lang)
    local m = K.parse(spec).map
    local what = K.trim(tostring(m.quantity or "density"))
    local kinds = {}
    for x in K.stripbraces(tostring(list or "")):gmatch("[^,;]+") do
      x = K.trim(x)
      if x ~= "" then
        if not G.kinds[x] or x == "disk" or x == "point" then error("Profil '" .. x .. "' unbekannt", 0) end
        kinds[#kinds + 1] = x
      end
    end
    if #kinds == 0 then kinds = { "nfw", "einasto", "burkert", "isothermal" } end
    local xmin, xmax = num(m.xmin, 0.01), num(m.xmax, 100)
    local alpha = num(m.alpha, 0.17)
    local ylab, ymode, f = nil, "log", nil
    local opts = "xmode=log, xmin=" .. f4(xmin) .. ", xmax=" .. f4(xmax) ..
      ", xlabel={$r/r_s$}, legend pos=" .. (what == "density" and "south west" or "south east") ..
      ", legend cell align=left, legend style={font=\\scriptsize}"
    local function fn(c)
      if what == "density" then
        local n0 = c.rho(1)
        return function(x) return c.rho(x) / n0 end
      elseif what == "mass" then
        local n0 = c.M(1)
        return function(x) return c.M(x) / n0 end
      elseif what == "velocity" then
        local n0 = c.v(1)
        return function(x) return c.v(x) / n0 end
      elseif what == "slope" then
        return function(x)
          local h = 1e-4
          return (log(c.rho(x * (1 + h))) - log(c.rho(x * (1 - h)))) / (log(1 + h) - log(1 - h))
        end
      end
      error("quantity '" .. what .. "' unbekannt", 0)
    end
    if what == "density" then
      opts = opts .. ", ymode=log, ylabel={$\\rho(r)/\\rho(r_s)$}"
    elseif what == "mass" then
      opts = opts .. ", ymode=log, ylabel={$M(r)/M(r_s)$}"
    elseif what == "velocity" then
      opts = opts .. ", ymin=0, ylabel={$v(r)/v(r_s)$}"
    else
      opts = opts .. ", ymin=-4.2, ymax=0.2, ylabel={$\\mathrm{d}\\ln\\rho/\\mathrm{d}\\ln r$}"
    end
    if m.ymin and what ~= "slope" then opts = opts .. ", ymin=" .. m.ymin end
    if m.ymax and what ~= "slope" then opts = opts .. ", ymax=" .. m.ymax end
    local out = { head(m, opts) }
    for i, k in ipairs(kinds) do
      local c = unitcomp(k, alpha)
      out[#out + 1] = "\\addplot+[astro profile] coordinates {" .. sample(fn(c), xmin, xmax, 160, true) .. "};"
      local nm = L(lang, G.kinds[k].de, G.kinds[k].en)
      if k == "einasto" then nm = nm .. " ($\\alpha=" .. fmtnum(alpha, 2, lang) .. "$)" end
      out[#out + 1] = "\\addlegendentry{" .. nm .. "}"
    end
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Sersic-Profile
  ---------------------------------------------------------------------------
  A.sersic = guard(function(reg, spec, list, lang)
    local m = K.parse(spec).map
    local ns = {}
    for x in K.stripbraces(tostring(list or "")):gmatch("[^,;]+") do
      local v = K.eval(K.trim(x)); if v then ns[#ns + 1] = v end
    end
    if #ns == 0 then ns = { 0.5, 1, 2, 4, 8 } end
    local quarter = K.trim(tostring(m.scale or "linear")) == "quarter"
    local what = K.trim(tostring(m.quantity or "mu"))
    local xmax = num(m.xmax, quarter and 2.5 ^ 0.25 * 1.3 or 4)
    local xmin = quarter and 0 or 0
    local opts = "xmin=0, xmax=" .. f4(xmax) .. ", legend pos=" .. (what == "mu" and "north east" or "north east") ..
      ", legend cell align=left, legend style={font=\\scriptsize}, xlabel={" .. (quarter and "$(R/R_e)^{1/4}$" or "$R/R_e$") .. "}"
    if what == "mu" then
      opts = opts .. ", y dir=reverse, ymin=" .. (m.ymin or -5) .. ", ymax=" .. (m.ymax or 8) ..
        ", ylabel={$\\mu - \\mu_e$ (mag/arcsec$^2$)}"
    else
      opts = opts .. ", ymode=log, ymin=" .. (m.ymin or 1e-3) .. ", ymax=" .. (m.ymax or 1e3) ..
        ", ylabel={$I/I_e$}"
    end
    local out = { head(m, opts) }
    if K.bool(m.re, true) then
      local xr = 1
      out[#out + 1] = "\\draw[astro sersic re] (axis cs:" .. xr .. ",\\pgfkeysvalueof{/pgfplots/ymin}) -- (axis cs:" ..
        xr .. ",\\pgfkeysvalueof{/pgfplots/ymax}) node[astro sersic re label] {$R_e$};"
    end
    for _, n in ipairs(ns) do
      local f
      if what == "mu" then f = function(R) return G.sersic_mu(R, 1, n, 0) end
      else f = function(R) return G.sersic_I(R, 1, n) end end
      local g = quarter and function(x) return f(x ^ 4) end or f
      out[#out + 1] = "\\addplot+[astro profile] coordinates {" .. sample(g, quarter and 1e-3 or 1e-3, xmax, 200) .. "};"
      local lab = "$n=" .. fmtnum(n, n == math.floor(n) and 0 or 1, lang) .. "$"
      if n == 1 then lab = lab .. L(lang, " (Scheibe)", " (disk)") end
      if n == 4 then lab = lab .. " (de Vaucouleurs)" end
      out[#out + 1] = "\\addlegendentry{" .. lab .. "}"
    end
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- BPT-Diagramm
  ---------------------------------------------------------------------------
  A.bpt = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local dname = K.trim(tostring(m.diagram or "nii"))
    local D = G.bpt[dname]
    if not D then error("Diagramm '" .. dname .. "' unbekannt (nii, sii, oi)", 0) end
    local xmin, xmax = num(m.xmin, D.xmin), num(m.xmax, D.xmax)
    local ymin, ymax = num(m.ymin, -1.2), num(m.ymax, 1.5)
    local out = { head(m, "xmin=" .. xmin .. ", xmax=" .. xmax .. ", ymin=" .. ymin .. ", ymax=" .. ymax ..
      ", xlabel={$" .. D.xlabel .. "$}, ylabel={$\\log([\\mathrm{O\\,III}]\\,\\lambda5007/\\mathrm{H}\\beta)$}" ..
      ", clip mode=individual") }
    local function curve(style, f, a, b)
      out[#out + 1] = "\\addplot[" .. style .. "] coordinates {" ..
        sample(function(x) local y = f(x); return (y >= ymin - 0.5 and y <= ymax + 0.5) and y or 0 / 0 end, a, b, 160) .. "};"
    end
    local ke = D.kewley
    curve("astro bpt kewley", ke.f, xmin, math.min(ke.xmax - 0.01, xmax))
    if D.kauffmann then curve("astro bpt kauffmann", D.kauffmann.f, xmin, math.min(D.kauffmann.xmax - 0.01, xmax)) end
    -- Trennlinie Seyfert/LINER rechts der Kewley-Linie
    local xs
    do  -- Schnittpunkt mit der Kewley-Linie
      local a, b = xmin, ke.xmax - 1e-6
      local function h(x) return D.seyfert.f(x) - ke.f(x) end
      if h(a) * h(b) < 0 then
        for _ = 1, 80 do local c = (a + b) / 2; if h(a) * h(c) <= 0 then b = c else a = c end end
        xs = (a + b) / 2
      else xs = ke.xmax end
    end
    curve("astro bpt seyfert", D.seyfert.f, xs, xmax)
    if K.bool(m.labels, true) then
      local labs = {
        { xmin + 0.12 * (xmax - xmin), ymin + 0.12 * (ymax - ymin), L(lang, "Sternentstehung", "star-forming"), "south west" },
        { xmin + 0.30 * (xmax - xmin), ymax - 0.08 * (ymax - ymin), "Seyfert", "north" },
        { xmax - 0.04 * (xmax - xmin), ymin + 0.25 * (ymax - ymin), "LINER", "south east" },
      }
      if D.kauffmann then
        labs[#labs + 1] = { 0.0, ymin + 0.03 * (ymax - ymin), L(lang, "Mischtyp", "composite"), "south, font=\\scriptsize\\itshape" }
      end
      for _, l in ipairs(labs) do
        out[#out + 1] = "\\node[astro bpt label, anchor=" .. l[4] .. "] at (axis cs:" .. f4(l[1]) .. "," .. f4(l[2]) ..
          ") {" .. l[3] .. "};"
      end
    end
    -- Punkte direkt: points={(x,y) (x,y)}; classify=true faerbt nach Klasse
    if m.points then
      local cls = K.bool(m.classify, true)
      local s = K.stripbraces(tostring(m.points))
      for x, y in s:gmatch("%(%s*([^,%)]+)%s*,%s*([^%)]+)%)") do
        local xv, yv = K.eval(x), K.eval(y)
        if xv and yv then
          local c = cls and G.bptclass(xv, yv, dname) or "point"
          out[#out + 1] = "\\fill[astro bpt class " .. c .. "] (axis cs:" .. f4(xv) .. "," .. f4(yv) .. ") circle[radius=" ..
            (m["point size"] or "1.8pt") .. "];"
        end
      end
    end
    dataplots(out, reg, m, "legend=false", "astro bpt data", lang)
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Jeans-Diagramm: Dichte n gegen Temperatur T mit Linien gleicher Jeans-Masse
  ---------------------------------------------------------------------------
  A.jeans = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local mu = num(m.mu, 2.33)
    local nmin, nmax = num(m.nmin, 1e-3), num(m.nmax, 1e7)
    local Tmin, Tmax = num(m.Tmin, 3), num(m.Tmax, 1e7)
    local out = { head(m, "xmode=log, ymode=log, xmin=" .. f4(nmin) .. ", xmax=" .. f4(nmax) .. ", ymin=" .. f4(Tmin) ..
      ", ymax=" .. f4(Tmax) .. ", xlabel={" .. L(lang, "Teilchendichte", "number density") ..
      " $n$ (cm$^{-3}$)}, ylabel={" .. L(lang, "Temperatur", "temperature") .. " $T$ (K)}, clip mode=individual") }
    local masses = {}
    local ms = m.masses and K.stripbraces(tostring(m.masses)) or "1,1e2,1e4,1e6,1e8"
    for x in ms:gmatch("[^,]+") do local v = K.eval(K.trim(x)); if v then masses[#masses + 1] = v end end
    for _, MJ in ipairs(masses) do
      -- M_J = M_J(n, 1 K) T^(3/2)  ->  T = (M_J / M_J(n,1))^(2/3)
      local f = function(n) return (MJ / G.jeans(n, 1, mu)) ^ (2 / 3) end
      out[#out + 1] = "\\addplot[astro jeans line] coordinates {" .. sample(f, nmin, nmax, 40, true) .. "};"
      -- Beschriftung am oberen oder rechten Rand
      local nl = nmax / 3
      local Tl = f(nl)
      if Tl > Tmax / 2 then
        -- sonst oben: n bei T = Tmax/2 aus M_J(n, 1 K) = M_J(1, 1 K) n^(-1/2)
        local T = Tmax / 2
        nl = (G.jeans(1, 1, mu) * T ^ 1.5 / MJ) ^ 2
        Tl = T
      end
      if nl > nmin and nl < nmax and Tl > Tmin then
        out[#out + 1] = "\\node[astro jeans label] at (axis cs:" .. f4(nl) .. "," .. f4(Tl) .. ") {$" ..
          pow10(MJ, lang) .. "\\,M_\\odot$};"
      end
    end
    if K.bool(m.phases, true) then
      for _, p in ipairs(G.ism) do
        if not p.hide then
          out[#out + 1] = "\\fill[astro jeans phase] (axis cs:" .. f4(p[3]) .. "," .. f4(p[4]) ..
            ") circle[radius=2pt] node[astro jeans phase label" ..
            (p.anchor and (", anchor=" .. p.anchor) or "") .. "] {" .. L(lang, p[1], p[2]) .. "};"
        end
      end
    end
    if m.points then
      local s = K.stripbraces(tostring(m.points))
      for x, y in s:gmatch("%(%s*([^,%)]+)%s*,%s*([^%)]+)%)") do
        local xv, yv = K.eval(x), K.eval(y)
        if xv and yv then
          out[#out + 1] = "\\fill[astro jeans point] (axis cs:" .. f4(xv) .. "," .. f4(yv) .. ") circle[radius=2pt];"
        end
      end
    end
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Werte
  ---------------------------------------------------------------------------
  A.galaxyvalue = guard(function(reg, spec, field, lang)
    local m = K.parse(spec).map
    field = K.trim(field or "v")
    local function qty(x, d, unit)
      return "$" .. fmtnum(x, d, lang) .. "\\," .. unit .. "$"
    end
    local function sci(x, unit)
      if x >= 0.01 and x < 1e4 then return qty(x, x < 1 and 3 or (x < 100 and 1 or 0), unit) end
      return "$" .. pow10(x, lang) .. "\\," .. unit .. "$"
    end
    if field == "jeans mass" or field == "jeans length" then
      local n, T = q(m.n, "", 100), q(m.T, "K", 10)
      if field == "jeans mass" then return sci(G.jeans(n, T, num(m.mu, 2.33)), "M_\\odot") end
      return sci(G.jeans_length(n, T, num(m.mu, 2.33)), "\\mathrm{pc}")
    end
    if field == "bn" then return "$" .. fmtnum(G.sersic_b(num(m.n, 4)), 3, lang) .. "$" end
    if field == "bpt" then
      local c = G.bptclass(num(m.x, 0), num(m.y, 0), K.trim(tostring(m.diagram or "nii")))
      local names = { starforming = { "Sternentstehung", "star-forming" }, composite = { "Mischtyp", "composite" },
        seyfert = { "Seyfert", "Seyfert" }, liner = { "LINER", "LINER" } }
      return L(lang, names[c][1], names[c][2])
    end
    local g = galaxyof(m)
    local R = q(m.r, "kpc", 8.2)
    local which
    local comp = field:match("^v%s+(%a+)$")
    if comp then
      if not g.parts[comp] then error("Komponente '" .. comp .. "' fehlt", 0) end
      which = { [comp] = true }
      return qty(g.v(R, which), 0, "\\mathrm{km/s}")
    end
    if field == "v" then return qty(g.v(R), 0, "\\mathrm{km/s}") end
    if field == "mass" then return sci(g.M(R), "M_\\odot") end
    if field == "dark fraction" then
      local f = g.parts.halo and g.parts.halo.v2(R) / g.v2(R) or 0
      return "$" .. fmtnum(100 * f, 0, lang) .. "\\,\\%$"
    end
    local h = g.parts.halo
    if field == "rs" or field == "r200" then
      if not (h and h.p[field]) then error("Halo hat keinen Wert " .. field, 0) end
      return qty(h.p[field], 1, "\\mathrm{kpc}")
    end
    if field == "rho0" then
      if not h then error("kein Halo", 0) end
      return sci(h.p.rho0, "M_\\odot/\\mathrm{kpc}^3")
    end
    error("Feld '" .. field .. "' unbekannt", 0)
  end)
end
