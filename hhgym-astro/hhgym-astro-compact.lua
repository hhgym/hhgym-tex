-- hhgym-astro-compact.lua -- Bibliothek compact von hhgym-astro: Gravitationslinsen
-- (Bilder am Himmel, Strahlengang, Mikrolinsen-Lichtkurven), Gravitationswellen,
-- Masse-Radius-Diagramm Weisser Zwerge und Neutronensterne, effektives Potential.
-- Rechnungen und Modelle in hhgym-base-compact.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local K = require('hhgym-base')
local U = require('hhgym-base-units')
local X = require('hhgym-base-compact')
local sqrt, log10, abs, pi, cos, sin = math.sqrt, math.log10, math.abs, math.pi, math.cos, math.sin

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
  local function list(s, d)
    s = K.stripbraces(tostring(s or d))
    if K.trim(s) == "" then s = d end
    local out = {}
    for x in s:gmatch("[^,;]+") do local v = K.eval(K.trim(x)); if v then out[#out + 1] = v end end
    return out
  end
  local function items(s)
    local out = {}
    for x in tostring(s or ""):gmatch("[^;,]+") do
      x = K.trim(x)
      if x ~= "" then out[#out + 1] = x end
    end
    return out
  end
  local function head(m, opts)
    opts = "astro axis, width=" .. (m.width or "11cm") .. ", height=" .. (m.height or "7cm") .. ", " .. opts
    if m.title then opts = opts .. ", title={" .. K.stripbraces(tostring(m.title)) .. "}" end
    if m.axis then opts = opts .. "," .. K.stripbraces(tostring(m.axis)) end
    return "\\begin{axis}[" .. opts .. "]"
  end
  local function coords(pts, i, j)
    i, j = i or 1, j or 2
    local t = {}
    for _, p in ipairs(pts) do
      if p[i] == p[i] and p[j] == p[j] then t[#t + 1] = "(" .. f4(p[i]) .. "," .. f4(p[j]) .. ")" end
    end
    return table.concat(t, " ")
  end
  local function dataplots(out, reg, m, spec, style, lang)
    if not m.data then return end
    for _, nm in ipairs(items(K.stripbraces(tostring(m.data)))) do
      out[#out + 1] = A.data(reg, nm, spec, style, lang)
    end
  end

  ---------------------------------------------------------------------------
  -- Bilder einer Gravitationslinse am Himmel (Einheiten: Einstein-Radius)
  ---------------------------------------------------------------------------
  A.lensimages = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local kind = K.trim(tostring(m.lens or "point"))
    if kind ~= "point" and kind ~= "sis" then error("lens=point oder sis", 0) end
    local bx, by = num(m.x or m.beta, 0.3), num(m.y, 0)
    local rs = num(m.radius, 0.12)
    local sc = num(m.scale, 1.6)   -- cm je Einstein-Radius
    local out = { "\\begin{scope}[x=" .. sc .. "cm, y=" .. sc .. "cm]" }
    local ext = num(m.extent, 2.4)
    if K.bool(m.grid, true) then
      out[#out + 1] = "\\draw[astro lens axis] (-" .. ext .. ",0) -- (" .. ext .. ",0); \\draw[astro lens axis] (0,-" ..
        ext .. ") -- (0," .. ext .. ");"
    end
    out[#out + 1] = "\\draw[astro lens ring] (0,0) circle[radius=1];"
    if kind == "sis" and K.bool(m.caustic, true) then
      out[#out + 1] = "\\draw[astro lens caustic] (0,0) circle[radius=1];"
    end
    -- Quelle (gestrichelt) und Bilder
    out[#out + 1] = "\\draw[astro lens source] (" .. f4(bx) .. "," .. f4(by) .. ") circle[radius=" .. f4(rs) .. "];"
    local imgs = X.imageoutlines(bx, by, rs, kind, 240)
    local function path(p)
      local t = {}
      for _, q in ipairs(p) do t[#t + 1] = "(" .. f4(q[1]) .. "," .. f4(q[2]) .. ")" end
      return table.concat(t, " -- ") .. " -- cycle"
    end
    if bx * bx + by * by < rs * rs and imgs[2] then
      -- Quelle ueberdeckt die Linse: Einstein-Ring (Ring zwischen beiden Umrissen)
      out[#out + 1] = "\\filldraw[astro lens image, even odd rule] " .. path(imgs[1]) .. " " .. path(imgs[2]) .. ";"
    else
      for k = 1, 2 do
        local p = imgs[k]
        if p and #p > 2 then out[#out + 1] = "\\filldraw[astro lens image] " .. path(p) .. ";" end
      end
    end
    out[#out + 1] = "\\fill[astro lens lens] (0,0) circle[radius=0.045];"
    if K.bool(m.labels, true) then
      out[#out + 1] = "\\node[astro lens label, anchor=north west] at (" .. f4(0.72) .. "," .. f4(-0.72) .. ") {$\\theta_E$};"
      out[#out + 1] = "\\node[astro lens label, anchor=south] at (" .. f4(bx) .. "," .. f4(by + rs) .. ") {" ..
        L(lang, "Quelle", "source") .. "};"
      out[#out + 1] = "\\node[astro lens label, anchor=north east] at (0,0) {" .. L(lang, "Linse", "lens") .. "};"
    end
    if K.bool(m.values, false) then
      local b = sqrt(bx * bx + by * by)
      local Atot = X.magnification(math.max(b, 1e-6), kind)
      out[#out + 1] = "\\node[astro lens label, anchor=south west, align=left] at (-" .. ext .. ",-" .. ext .. ") {$\\beta = " ..
        fmtnum(b, 2, lang) .. "\\,\\theta_E$\\\\$A = " .. fmtnum(Atot, 2, lang) .. "$};"
    end
    out[#out + 1] = "\\end{scope}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Strahlengang: Beobachter, Linse, Quelle (schematisch, Winkel uebertrieben)
  ---------------------------------------------------------------------------
  A.lensgeometry = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local W = num(m.length, 10)       -- cm Beobachter-Quelle
    local f = num(m.lensat, 0.5)      -- Dl/Ds
    local beta = num(m.beta, 0.5)     -- in theta_E
    local hE = num(m.height, 1.0)     -- cm: Hoehe des Einstein-Rings in der Linsenebene
    local Dl, Ds = f * W, W
    -- Winkel in Einheiten: theta_E entspricht hE/Dl
    local thE = hE / Dl
    local im = X.images(beta, "point")
    local out = { "\\begin{scope}" }
    out[#out + 1] = "\\draw[astro lens axis] (0,0) -- (" .. f4(W) .. ",0);"
    out[#out + 1] = "\\draw[astro lens plane] (" .. f4(Dl) .. ",-" .. f4(hE * 1.6) .. ") -- (" .. f4(Dl) .. "," ..
      f4(hE * 1.6) .. ") node[above, astro lens label] {" .. L(lang, "Linsenebene", "lens plane") .. "};"
    out[#out + 1] = "\\draw[astro lens plane] (" .. f4(Ds) .. ",-" .. f4(hE * 1.6) .. ") -- (" .. f4(Ds) .. "," ..
      f4(hE * 1.6) .. ") node[above, astro lens label] {" .. L(lang, "Quellebene", "source plane") .. "};"
    local ys = beta * thE * Ds
    -- Strahlen: Beobachter -> Linsenebene bei theta*Dl -> Quelle
    for k, q in ipairs(im) do
      local yl = q[1] * thE * Dl
      out[#out + 1] = "\\draw[astro lens ray] (" .. f4(Ds) .. "," .. f4(ys) .. ") -- (" .. f4(Dl) .. "," .. f4(yl) ..
        ") -- (0,0);"
      -- scheinbare Richtung (gestrichelt verlaengert)
      out[#out + 1] = "\\draw[astro lens apparent] (" .. f4(Dl) .. "," .. f4(yl) .. ") -- (" .. f4(Ds) .. "," ..
        f4(q[1] * thE * Ds) .. ");"
      out[#out + 1] = "\\fill[astro lens image] (" .. f4(Ds) .. "," .. f4(q[1] * thE * Ds) .. ") circle[radius=2pt];"
      out[#out + 1] = "\\node[astro lens label, anchor=west] at (" .. f4(Ds) .. "," .. f4(q[1] * thE * Ds) .. ") {" ..
        L(lang, "Bild ", "image ") .. k .. "};"
    end
    out[#out + 1] = "\\fill[astro lens lens] (" .. f4(Dl) .. ",0) circle[radius=3pt] node[below right, astro lens label] {" ..
      L(lang, "Linse $M$", "lens $M$") .. "};"
    out[#out + 1] = "\\fill[astro lens sourcept] (" .. f4(Ds) .. "," .. f4(ys) .. ") circle[radius=2.5pt];"
    out[#out + 1] = "\\node[astro lens label, anchor=west] at (" .. f4(Ds) .. "," .. f4(ys) .. ") {" ..
      L(lang, "Quelle", "source") .. "};"
    out[#out + 1] = "\\fill (0,0) circle[radius=2pt] node[below, astro lens label] {" ..
      L(lang, "Beobachter", "observer") .. "};"
    if K.bool(m.angles, true) then
      local r1 = 0.45 * Dl
      local a1 = math.deg(math.atan(im[1][1] * thE))
      local ab = math.deg(math.atan(beta * thE))
      out[#out + 1] = "\\draw[astro lens angle] (" .. f4(r1) .. ",0) arc[start angle=0, end angle=" .. f4(a1) ..
        ", radius=" .. f4(r1) .. "] node[midway, right, astro lens label] {$\\theta$};"
      out[#out + 1] = "\\draw[astro lens angle] (" .. f4(r1 * 0.7) .. ",0) arc[start angle=0, end angle=" .. f4(ab) ..
        ", radius=" .. f4(r1 * 0.7) .. "];"
      out[#out + 1] = "\\draw[astro lens ray, densely dotted] (0,0) -- (" .. f4(Ds) .. "," .. f4(ys) .. ");"
      out[#out + 1] = "\\node[astro lens label, anchor=west] at (" .. f4(r1 * 0.7 * cos(math.rad(ab / 2))) .. "," ..
        f4(r1 * 0.7 * sin(math.rad(ab / 2)) - 0.12) .. ") {$\\beta$};"
      -- Distanzen
      out[#out + 1] = "\\draw[astro lens dim] (0,-" .. f4(hE * 1.9) .. ") -- node[below, astro lens label] {$D_l$} (" ..
        f4(Dl) .. ",-" .. f4(hE * 1.9) .. ");"
      out[#out + 1] = "\\draw[astro lens dim] (" .. f4(Dl) .. ",-" .. f4(hE * 1.9) .. ") -- node[below, astro lens label] {$D_{ls}$} (" ..
        f4(Ds) .. ",-" .. f4(hE * 1.9) .. ");"
    end
    out[#out + 1] = "\\end{scope}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Mikrolinsen-Lichtkurven fuer mehrere Stossparameter u0
  ---------------------------------------------------------------------------
  A.microlensing = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local u0s = list(m.u0, "0.1,0.3,0.5,1")
    local tE = num(m.tE, 1)
    local trange = num(m.trange, 2)
    local mag = K.bool(m.magnitudes, false)
    local out = { head(m, "xmin=-" .. trange .. ", xmax=" .. trange .. ", xlabel={" ..
      (tE == 1 and "$(t - t_0)/t_E$" or (L(lang, "Zeit", "time") .. " $t - t_0$ (d)")) .. "}, ylabel={" ..
      (mag and "$\\Delta m$ (mag)" or (L(lang, "Verstärkung", "magnification") .. " $A$")) .. "}" ..
      (mag and ", y dir=reverse" or ", ymin=1") ..
      ", legend pos=north east, legend cell align=left, legend style={font=\\scriptsize}") }
    for _, u0 in ipairs(u0s) do
      local pts = {}
      for k = 0, 300 do
        local t = -trange * tE + 2 * trange * tE * k / 300
        local Av = X.paczynski(t, 0, tE, u0)
        pts[#pts + 1] = { t / (tE == 1 and 1 or 1), mag and -2.5 * log10(Av) or Av }
      end
      out[#out + 1] = "\\addplot+[astro lens curve] coordinates {" .. coords(pts) .. "};"
      out[#out + 1] = "\\addlegendentry{$u_0 = " .. fmtnum(u0, 2, lang) .. "$}"
    end
    dataplots(out, reg, m, "x unit=d", "astro lens data", lang)
    out[#out + 1] = "\\end{axis}"
    -- Skizze der Bahnen der Quelle durch den Einstein-Ring
    if K.bool(m.tracks, true) then
      local sc = num(m["track scale"], 0.75)
      local x0 = m.width and "(current axis.east)" or "(current axis.east)"
      out[#out + 1] = "\\begin{scope}[shift={($(current axis.north east)+(" .. f4(1.3 * sc + 0.3) .. "cm,-" ..
        f4(1.3 * sc + 0.2) .. "cm)$)}, x=" .. sc .. "cm, y=" .. sc .. "cm]"
      out[#out + 1] = "\\draw[astro lens ring] (0,0) circle[radius=1];"
      out[#out + 1] = "\\fill[astro lens lens] (0,0) circle[radius=0.06];"
      for i, u0 in ipairs(u0s) do
        local hl = math.min(trange, 1.5)
        out[#out + 1] = "\\draw[astro lens track, astro lens track " .. ((i - 1) % 6 + 1) .. "] (-" .. f4(hl) .. "," ..
          f4(u0) .. ") -- (" .. f4(hl) .. "," .. f4(u0) .. ");"
      end
      out[#out + 1] = "\\node[astro lens label, anchor=north] at (0,-1.05) {" ..
        L(lang, "Bahnen der Quelle", "source tracks") .. "};"
      out[#out + 1] = "\\end{scope}"
    end
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Gravitationswelle einer Verschmelzung
  ---------------------------------------------------------------------------
  A.chirp = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local m1, m2 = num(m.m1, 36), num(m.m2, 29)
    local D = num(m.distance, 410)
    local tstart = num(m.from, 0.2)
    local what = K.trim(tostring(m.quantity or "strain"))
    local w, info = X.chirp(m1, m2, D, { tstart = tstart, n = 2500 })
    local tmax = num(m.to, 0.05)
    local scale = 1e21
    local out
    if what == "frequency" then
      out = { head(m, "xmin=-" .. f4(tstart) .. ", xmax=" .. f4(tmax) .. ", ymode=log, log ticks with fixed point, scaled x ticks=false, xticklabel style={/pgf/number format/fixed, /pgf/number format/precision=3}, xlabel={" ..
        L(lang, "Zeit", "time") .. " $t$ (s)}, ylabel={" .. L(lang, "Frequenz", "frequency") .. " $f$ (Hz)}") }
      local pts = {}
      for _, p in ipairs(w) do if p[1] <= tmax then pts[#pts + 1] = { p[1], p[3] } end end
      out[#out + 1] = "\\addplot[astro gw strain] coordinates {" .. coords(pts) .. "};"
    else
      out = { head(m, "xmin=-" .. f4(tstart) .. ", xmax=" .. f4(tmax) .. ", scaled x ticks=false, xticklabel style={/pgf/number format/fixed, /pgf/number format/precision=3}, xlabel={" ..
        L(lang, "Zeit", "time") .. " $t$ (s)}, ylabel={" .. L(lang, "Dehnung", "strain") .. " $h$ ($10^{-21}$)}") }
      local pts = {}
      for _, p in ipairs(w) do if p[1] <= tmax then pts[#pts + 1] = { p[1], p[2] * scale } end end
      out[#out + 1] = "\\addplot[astro gw strain] coordinates {" .. coords(pts) .. "};"
      if K.bool(m.phases, true) then
        local ymax = 0
        for _, p in ipairs(pts) do ymax = math.max(ymax, abs(p[2])) end
        local y = ymax * 1.15
        local ti = -info.tisco
        out[#out + 1] = "\\draw[astro gw phase] (axis cs:" .. f4(ti) .. "," .. f4(-y) .. ") -- (axis cs:" .. f4(ti) .. "," .. f4(y) .. ");"
        out[#out + 1] = "\\node[astro gw phase label, anchor=north east] at (axis cs:" .. f4(ti) .. "," .. f4(y) .. ") {" ..
          L(lang, "Spiralphase", "inspiral") .. "};"
        out[#out + 1] = "\\node[astro gw phase label, anchor=north west] at (axis cs:" .. f4(ti) .. "," .. f4(y) .. ") {" ..
          L(lang, "Verschmelzung, Abklingen", "merger, ringdown") .. "};"
      end
    end
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Masse-Radius-Diagramm kompakter Objekte
  ---------------------------------------------------------------------------
  A.massradius = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local kind = K.trim(tostring(m.type or "ns"))
    local out = {}
    if kind == "wd" then
      out[1] = head(m, "xmin=0, xmax=" .. (m.xmax or 1.5) .. ", ymin=0, ymax=" .. (m.ymax or 20000) ..
        ", xlabel={" .. L(lang, "Masse", "mass") .. " $M/M_\\odot$}, ylabel={" .. L(lang, "Radius", "radius") ..
        " $R$ (km)}, legend pos=north east, legend cell align=left, legend style={font=\\scriptsize}, clip mode=individual")
      for _, mue in ipairs(list(m.mue, "2")) do
        local pts = {}
        local Mch = X.mch(mue)
        for k = 1, 200 do
          local M = Mch * (k / 200) ^ 0.6 * 0.9999
          pts[#pts + 1] = { M, X.wd_radius(M, mue) }
        end
        out[#out + 1] = "\\addplot+[astro mr curve] coordinates {(0.02," .. f4(X.wd_radius(0.02, mue)) .. ") " .. coords(pts) .. "};"
        out[#out + 1] = "\\addlegendentry{$\\mu_e = " .. fmtnum(mue, mue == math.floor(mue) and 0 or 2, lang) .. "$}"
        out[#out + 1] = "\\draw[astro mr limit] (axis cs:" .. f4(Mch) .. ",0) -- (axis cs:" .. f4(Mch) .. "," ..
          (m.ymax or 20000) .. ") node[astro mr limit label, pos=0.5, anchor=south, rotate=90] {$M_\\mathrm{Ch} = " ..
          fmtnum(Mch, 2, lang) .. "\\,M_\\odot$};"
      end
      if K.bool(m.measured, true) then
        for _, d in ipairs(X.wddata) do
          out[#out + 1] = "\\addplot[astro mr data, forget plot] coordinates {(" .. d[2] .. "," .. d[4] .. ") +- (" ..
            d[3] .. "," .. d[5] .. ")} node[astro mr data label" .. (d.anchor and (", anchor=" .. d.anchor) or "") ..
            "] {" .. d[1] .. "};"
        end
      end
    else
      local eoss = items(K.stripbraces(tostring(m.eos or "SLy; APR4; MPA1; H4; WFF1; MS1")))
      local xmin, xmax = num(m.xmin, 8), num(m.xmax, 16)
      out[1] = head(m, "xmin=" .. xmin .. ", xmax=" .. xmax .. ", ymin=0, ymax=" .. (m.ymax or 3) ..
        ", xlabel={" .. L(lang, "Radius", "radius") .. " $R$ (km)}, ylabel={" .. L(lang, "Masse", "mass") ..
        " $M/M_\\odot$}, legend pos=north east, legend cell align=left, legend style={font=\\scriptsize}")
      -- Grenzen: Schwarzschild R = 2GM/c^2, Buchdahl R = 9/4 GM/c^2, Kausalitaet R ~ 2.9 GM/c^2
      local GMc2 = U.const.G.value * U.const.Msun.value / U.const.c.value ^ 2 / 1000   -- km je Msun
      if K.bool(m.limits, true) then
        local lims = { { 2.9, L(lang, "Kausalität", "causality"), "astro mr causal" },
          { 9 / 4, "Buchdahl", "astro mr buchdahl" }, { 2, L(lang, "Schwarzes Loch", "black hole"), "astro mr bh" } }
        for _, l in ipairs(lims) do
          local function Ml(R) return R / (l[1] * GMc2) end
          out[#out + 1] = "\\fill[" .. l[3] .. "] (axis cs:" .. xmin .. "," .. f4(Ml(xmin)) .. ") -- (axis cs:" .. xmax .. "," ..
            f4(Ml(xmax)) .. ") -- (axis cs:" .. xmin .. "," .. f4(Ml(xmax)) .. ") -- cycle;"
        end
        out[#out + 1] = "\\node[astro mr limit label, anchor=north west] at (rel axis cs:0,1) {" ..
          L(lang, "ausgeschlossen", "excluded") .. "};"
      end
      for _, e in ipairs(eoss) do
        local cv = X.ns_curve(e)
        out[#out + 1] = "\\addplot+[astro mr curve] coordinates {" .. coords(cv) .. "};"
        out[#out + 1] = "\\addlegendentry{" .. e .. "}"
      end
      if K.bool(m.measured, true) then
        for _, d in ipairs(X.nsdata) do
          out[#out + 1] = "\\addplot[astro mr data, forget plot] coordinates {(" .. d[4] .. "," .. d[2] .. ") +- (" ..
            d[5] .. "," .. d[3] .. ")} node[astro mr data label" .. (d.anchor and (", anchor=" .. d.anchor) or "") ..
            "] {" .. d[1] .. "};"
        end
      end
    end
    dataplots(out, reg, m, "", "astro mr data", lang)
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Effektives Potential der Schwarzschild-Metrik
  ---------------------------------------------------------------------------
  A.effpotential = guard(function(reg, spec, ls, lang)
    local m = K.parse(spec).map
    local lv = list(ls, "1.5,1.732,2,2.5")
    local kind = K.trim(tostring(m.type or "massive"))
    local xmax = num(m.xmax, 30)
    local out = { head(m, "xmin=1, xmax=" .. xmax .. ", xmode=" .. (K.bool(m.logx, true) and "log" or "normal") ..
      ", xlabel={$r/r_s$}, ylabel={" .. (kind == "photon" and "$V_\\gamma\\,r_s^2$" or "$V_\\mathrm{eff}/(mc^2)$") .. "}" ..
      (kind == "photon" and ", ymin=0, ymax=0.16" or (", ymin=" .. (m.ymin or -0.12) .. ", ymax=" .. (m.ymax or 0.08))) ..
      ", legend pos=north east, legend cell align=left, legend style={font=\\scriptsize}") }
    local function curve(f, style, leg)
      local pts = {}
      for k = 0, 300 do
        local x = 10 ^ (log10(1.0001) + k / 300 * (log10(xmax) - log10(1.0001)))
        pts[#pts + 1] = { x, f(x) }
      end
      out[#out + 1] = "\\addplot+[" .. style .. "] coordinates {" .. coords(pts) .. "};"
      if leg then out[#out + 1] = "\\addlegendentry{" .. leg .. "}" end
    end
    if kind == "photon" then
      curve(function(x) return X.veff(x, 0, "photon") end, "astro gr curve", nil)
      out[#out + 1] = "\\fill[astro gr mark] (axis cs:1.5," .. f4(4 / 27) .. ") circle[radius=1.6pt] node[astro gr mark label, anchor=south west] {" ..
        L(lang, "Photonensphäre", "photon sphere") .. " $r = 1{,}5\\,r_s$};"
    else
      for _, l in ipairs(lv) do
        curve(function(x) return X.veff(x, l) end, "astro gr curve", "$\\ell = " .. fmtnum(l, 2, lang) .. "$")
        local xs, xu = X.circular(l)
        if xs and K.bool(m.circular, true) then
          if xs <= xmax then
            out[#out + 1] = "\\fill[astro gr mark] (axis cs:" .. f4(xs) .. "," .. f4(X.veff(xs, l)) .. ") circle[radius=1.4pt];"
          end
          out[#out + 1] = "\\draw[astro gr mark, fill=white] (axis cs:" .. f4(xu) .. "," .. f4(X.veff(xu, l)) .. ") circle[radius=1.4pt];"
        end
      end
      if K.bool(m.newton, false) then
        local l = lv[#lv]
        curve(function(x) return X.veff(x, l, "newton") end, "astro gr newton",
          L(lang, "Newton", "Newton") .. " ($\\ell = " .. fmtnum(l, 2, lang) .. "$)")
      end
      if K.bool(m.isco, true) then
        out[#out + 1] = "\\draw[astro gr isco] (axis cs:3,\\pgfkeysvalueof{/pgfplots/ymin}) -- (axis cs:3,\\pgfkeysvalueof{/pgfplots/ymax}) node[astro gr mark label, anchor=north west] {ISCO};"
      end
    end
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Werte
  ---------------------------------------------------------------------------
  A.compactvalue = guard(function(reg, spec, field, lang)
    local m = K.parse(spec).map
    field = K.trim(field or "einstein radius")
    local function qn(x, d, unit) return "$" .. fmtnum(x, d, lang) .. (unit ~= "" and ("\\," .. unit) or "") .. "$" end
    local M = num(m.M, 1)
    if field == "einstein radius" then
      local th = X.thetaE(M, num(m.Dl, 4), num(m.Ds, 8))
      if th >= 1000 then return qn(th / 1000, 2, "''") end
      return qn(th, 2, "\\mathrm{mas}")
    end
    if field == "einstein time" then return qn(X.tE(M, num(m.Dl, 4), num(m.Ds, 8), num(m.v, 200)), 1, "\\mathrm{d}") end
    if field == "magnification" then return qn(X.magnification(num(m.u, 0.5), K.trim(tostring(m.lens or "point"))), 3, "") end
    if field == "schwarzschild radius" then
      local r = 2 * U.const.G.value * M * U.const.Msun.value / U.const.c.value ^ 2
      if r < 1e4 then return qn(r / 1000, 2, "\\mathrm{km}") end
      if r < 1.5e11 then return qn(r / 1000, 0, "\\mathrm{km}") end
      return qn(r / 1.495978707e11, 2, "\\mathrm{AE}")
    end
    if field == "chandrasekhar" then return qn(X.mch(num(m.mue, 2)), 2, "M_\\odot") end
    if field == "wd radius" then return qn(X.wd_radius(M, num(m.mue, 2)), 0, "\\mathrm{km}") end
    local eos = K.trim(tostring(m.eos or "SLy"))
    if field == "ns max mass" then return qn(X.ns_curve(eos).mmax, 2, "M_\\odot") end
    if field == "ns radius" then
      local R = X.ns_radius(eos, num(m.M, 1.4))
      if not R then error("Masse außerhalb des stabilen Astes", 0) end
      return qn(R, 1, "\\mathrm{km}")
    end
    local m1, m2 = num(m.m1, 36), num(m.m2, 29)
    if field == "chirp mass" then return qn(X.chirpmass(m1, m2), 1, "M_\\odot") end
    if field == "isco frequency" then return qn(X.fisco(m1 + m2), 0, "\\mathrm{Hz}") end
    if field == "ringdown frequency" then
      local _, info = X.chirp(m1, m2, num(m.distance, 410), { n = 10 })
      return qn(info.fqnm, 0, "\\mathrm{Hz}")
    end
    error("Feld '" .. field .. "' unbekannt", 0)
  end)
end
