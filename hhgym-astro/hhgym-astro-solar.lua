-- hhgym-astro-solar.lua -- Bibliothek solar von hhgym-astro: Fleckenzyklus,
-- Schmetterlingsdiagramm, differentielle Rotation, Randverdunkelung,
-- Sonnenwind nach Parker und Parker-Spirale, Werte.
-- Rechnungen und Modelle in hhgym-base-solar.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local K = require('hhgym-base')
local U = require('hhgym-base-units')
local S = require('hhgym-base-solar')
local sqrt, log, log10, abs, pi, cos, sin, exp = math.sqrt, math.log, math.log10, math.abs, math.pi, math.cos,
  math.sin, math.exp

local Nn = require('hhgym-base-num')

-- u mit u - ln u = D (D >= 1): kleiner (u <= 1) oder grosser Zweig (u >= 1)
local function usolve(D, upper)
  if D < 1 then return nil end
  local arg = -exp(-D)
  if not upper then return -Nn.lambertW(arg) end
  local lo, hi = -800, -1
  for _ = 1, 200 do
    local mid = (lo + hi) / 2
    if mid * exp(mid) > arg then lo = mid else hi = mid end
  end
  return -(lo + hi) / 2
end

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
  local function num(s, d)
    if s == nil then return d end
    return K.eval(tostring(s)) or d
  end
  local function list(s, d)
    s = K.stripbraces(tostring(s or d))
    if K.trim(s) == "" then s = d end
    local out = {}
    for x in s:gmatch("[^,;]+") do local v = K.eval(K.trim(x)); if v then out[#out + 1] = v end end
    return out
  end
  local function words(s, d)
    s = K.stripbraces(tostring(s or d))
    if K.trim(s) == "" then s = d end
    local out = {}
    for x in s:gmatch("[^,;]+") do x = K.trim(x); if x ~= "" then out[#out + 1] = x end end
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
  local function flag(m, key, d)
    if m[key] == nil then return d end
    return K.bool(m[key], true)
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
      out[#out + 1] = A.data(reg, nm, spec, style, lang)
    end
  end
  local function range(m, d1, d2)
    local a, b = num(m.from, d1), num(m.to, d2)
    if b <= a then error("'to' muss größer als 'from' sein", 0) end
    return a, b
  end

  ---------------------------------------------------------------------------
  -- Fleckenrelativzahl ueber die Zeit (Modell aus Hathaway-Zyklen)
  ---------------------------------------------------------------------------
  A.sunspots = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local a, b = range(m, 1950, 2030)
    local top = 0
    for k = 0, 400 do top = math.max(top, S.sunspots(a + k / 400 * (b - a))) end
    local ymax = num(m.ymax, math.ceil(top * 1.2 / 50) * 50)
    local leg = flag(m, "legend", m.data ~= nil)
    local out = { head(m, "xmin=" .. f4(a) .. ", xmax=" .. f4(b) .. ", ymin=0, ymax=" .. f4(ymax) ..
      ", xlabel={" .. L(lang, "Jahr", "year") .. "}, ylabel={" ..
      L(lang, "Fleckenrelativzahl", "sunspot number") .. " $R$}, x tick label style={/pgf/number format/1000 sep={}}" ..
      (leg and ", legend pos=north west, legend cell align=left" or "")) }
    if flag(m, "cycles", false) then
      for _, c in ipairs(S.cycles) do
        local t0, A0 = c[2], c[3]
        if t0 + 14 > a and t0 < b then
          out[#out + 1] = "\\addplot[astro solar cycle, forget plot, domain=" .. f4(math.max(a, t0)) .. ":" ..
            f4(math.min(b, t0 + 14)) .. "] coordinates {" ..
            sample(function(t) return S.hathaway(t, t0, A0) end, math.max(a, t0), math.min(b, t0 + 14), 150) .. "};"
        end
      end
    end
    if flag(m, "model", true) then
      out[#out + 1] = "\\addplot[astro solar model] coordinates {" .. sample(S.sunspots, a, b, 500) .. "};"
      if leg then out[#out + 1] = "\\addlegendentry{" .. L(lang, "Modell (Hathaway-Zyklen)", "model (Hathaway cycles)") .. "}" end
    end
    if flag(m, "numbers", true) then
      for _, c in ipairs(S.cycles) do
        -- Zeitpunkt des Maximums
        local tm, best = c[2], 0
        for k = 0, 160 do
          local t = c[2] + k / 10
          local v = S.hathaway(t, c[2], c[3])
          if v > best then best, tm = v, t end
        end
        if tm >= a and tm <= b then
          out[#out + 1] = "\\node[astro solar cycle label] at (axis cs:" .. f4(tm) .. "," .. f4(S.sunspots(tm)) ..
            ") {" .. c[1] .. "};"
        end
      end
    end
    if m.mark then
      local t = num(m.mark, nil)
      if t then
        out[#out + 1] = "\\draw[astro solar now] (axis cs:" .. f4(t) .. ",0) -- (axis cs:" .. f4(t) .. "," .. f4(ymax) .. ");"
      end
    end
    dataplots(out, reg, m, "legend=" .. (leg and "true" or "false"), "astro solar data", lang)
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Schmetterlingsdiagramm (synthetisch, mit Spoerer-Gesetz)
  ---------------------------------------------------------------------------
  A.butterfly = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local a, b = range(m, 1975, 2025)
    local spots = S.butterfly(a, b, num(m.seed, 1), num(m.density, 0.06))
    local out = { head(m, "xmin=" .. f4(a) .. ", xmax=" .. f4(b) .. ", ymin=-50, ymax=50, ytick={-40,-20,0,20,40}" ..
      ", xlabel={" .. L(lang, "Jahr", "year") .. "}, ylabel={" .. L(lang, "heliographische Breite", "heliographic latitude") ..
      " (Grad)}, x tick label style={/pgf/number format/1000 sep={}}, height=" .. (m.height or "6cm")) }
    if lang ~= "de" then out[1] = out[1]:gsub("%(Grad%)", "(degrees)") end
    if flag(m, "synthetic", true) then
      local pts = {}
      for _, p in ipairs(spots) do
        if p[1] >= a and p[1] <= b then pts[#pts + 1] = "(" .. f4(p[1]) .. "," .. f4(p[2]) .. ")" end
      end
      if #pts > 0 then
        out[#out + 1] = "\\addplot[astro solar spot, only marks] coordinates {" .. table.concat(pts, " ") .. "};"
      end
    end
    out[#out + 1] = "\\draw[astro solar equator] (axis cs:" .. f4(a) .. ",0) -- (axis cs:" .. f4(b) .. ",0);"
    if flag(m, "sporer", false) then
      for _, c in ipairs(S.cycles) do
        local t0 = c[2]
        if t0 + 12 > a and t0 < b then
          local lo, hi = math.max(a, t0), math.min(b, t0 + 12)
          for _, sg in ipairs({ 1, -1 }) do
            out[#out + 1] = "\\addplot[astro solar sporer] coordinates {" ..
              sample(function(t) return sg * S.latitude(t - t0) end, lo, hi, 60) .. "};"
          end
        end
      end
    end
    if flag(m, "numbers", true) then
      for _, c in ipairs(S.cycles) do
        local tm = c[2] + 4.5
        if tm >= a and tm <= b then
          out[#out + 1] = "\\node[astro solar cycle label, anchor=south] at (axis cs:" .. f4(tm) .. ",40) {" .. c[1] .. "};"
        end
      end
    end
    dataplots(out, reg, m, "legend=false", "astro solar data spot", lang)
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Differentielle Rotation: Periode ueber Breite oder Skizze auf der Scheibe
  ---------------------------------------------------------------------------
  local lawname = {
    doppler = { "Plasma (Doppler)", "plasma (Doppler)" },
    spots = { "Sonnenflecken", "sunspots" },
  }
  A.diffrotation = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local laws = words(m.law, "doppler, spots")
    local syn = flag(m, "synodic", false)
    local maxlat = num(m.latitude, 80)
    local leg = flag(m, "legend", true)
    local what = K.trim(tostring(m.quantity or "period"))
    local function val(lat, law)
      if what == "omega" then
        local w = S.omega(lat, law)
        if syn then w = w - 360 / 365.256363 end
        return w
      end
      return S.period(lat, law, syn)
    end
    local ylabel
    if what == "omega" then
      ylabel = L(lang, "Rotationsrate $\\Omega$ (Grad/Tag)", "rotation rate $\\Omega$ (degrees/day)")
    else
      ylabel = syn and L(lang, "synodische Periode $P$ (Tage)", "synodic period $P$ (days)")
        or L(lang, "siderische Periode $P$ (Tage)", "sidereal period $P$ (days)")
    end
    local out = { head(m, "xmin=0, xmax=" .. f4(maxlat) .. ", xlabel={" ..
      L(lang, "heliographische Breite $\\varphi$ (Grad)", "heliographic latitude $\\varphi$ (degrees)") ..
      "}, ylabel={" .. ylabel .. "}" .. (leg and ", legend pos=" .. (what == "omega" and "south west" or "north west") ..
      ", legend cell align=left" or "")) }
    if flag(m, "carrington", true) and what == "period" then
      local P = syn and 27.2753 or 25.38
      out[#out + 1] = "\\draw[astro solar carrington] (axis cs:0," .. f4(P) .. ") -- (axis cs:" .. f4(maxlat) .. "," .. f4(P) ..
        ") node[pos=0.98, astro solar carrington label] {" .. L(lang, "Carrington", "Carrington") .. " " ..
        fmtnum(P, 2, lang) .. " d};"
    end
    for k, law in ipairs(laws) do
      if not S.rotlaws[law] then error("Rotationsgesetz '" .. law .. "' unbekannt", 0) end
      out[#out + 1] = "\\addplot[astro solar rotation " .. (k == 1 and "a" or "b") .. "] coordinates {" ..
        sample(function(lat) return val(lat, law) end, 0, maxlat, 90) .. "};"
      if leg then
        out[#out + 1] = "\\addlegendentry{" .. L(lang, lawname[law][1], lawname[law][2]) .. "}"
      end
    end
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  -- Skizze: anfangs gerade Meridianlinie wird durch die differentielle Rotation verbogen
  A.diffrotationdisk = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local R = num(m.radius, 1.5)
    local days = list(m.days, "0, 10, 20, 30")
    local law = K.trim(tostring(m.law or "doppler"))
    local out = { "\\begin{scope}" }
    out[#out + 1] = "\\shade[astro solar disk] (0,0) circle[radius=" .. f4(R) .. "];"
    out[#out + 1] = "\\draw[astro solar disk rim] (0,0) circle[radius=" .. f4(R) .. "];"
    out[#out + 1] = "\\draw[astro solar equator] (" .. f4(-R) .. ",0) -- (" .. f4(R) .. ",0);"
    local w0 = S.omega(0, law)
    for k, d in ipairs(days) do
      -- Laengenunterschied zum Aequator (mitrotierendes System des Aequators)
      local segs, cur = {}, {}
      for j = -44, 44 do
        local lat = j / 44 * 88
        local dl = (S.omega(lat, law) - w0) * d
        local x = R * cos(math.rad(lat)) * sin(math.rad(dl))
        local y = R * sin(math.rad(lat))
        if cos(math.rad(dl)) >= 0 then
          cur[#cur + 1] = "(" .. f4(x) .. "," .. f4(y) .. ")"
        elseif #cur > 0 then
          segs[#segs + 1] = cur; cur = {}
        end
      end
      if #cur > 0 then segs[#segs + 1] = cur end
      for _, sg in ipairs(segs) do
        if #sg > 1 then
          out[#out + 1] = "\\draw[astro solar meridian, astro solar meridian " .. ((k - 1) % 4 + 1) ..
            "] plot[smooth] coordinates {" .. table.concat(sg, " ") .. "};"
        end
      end
      if flag(m, "labels", true) then
        -- unterster sichtbarer Punkt der Linie
        for j = -44, 0 do
          local lat = j / 44 * 88
          local dl = (S.omega(lat, law) - w0) * d
          if cos(math.rad(dl)) >= 0 then
            out[#out + 1] = "\\node[astro solar meridian label, astro solar meridian " .. ((k - 1) % 4 + 1) .. "] at (" ..
              f4(R * cos(math.rad(lat)) * sin(math.rad(dl))) .. "," .. f4(R * sin(math.rad(lat))) .. ") {" ..
              fmtnum(d, 0, lang) .. "\\,d};"
            break
          end
        end
      end
    end
    out[#out + 1] = "\\end{scope}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Randverdunkelung: Profil oder Scheibe
  ---------------------------------------------------------------------------
  local function limbof(m)
    local law = K.trim(tostring(m.law or "quadratic"))
    if not S.limblaws[law] then error("Randverdunkelung '" .. law .. "' unbekannt", 0) end
    local u1, u2 = num(m.u1, nil), num(m.u2, nil)
    return law, function(mu) return S.limb(mu, law, u1, u2) end
  end
  A.limbdarkening = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local laws = words(m.law, "eddington, linear, quadratic")
    local leg = flag(m, "legend", true)
    local out = { head(m, "xmin=0, xmax=1, ymin=0, ymax=1.05, xlabel={" ..
      L(lang, "Abstand von der Scheibenmitte $r/R_\\odot$", "distance from disk centre $r/R_\\odot$") ..
      "}, ylabel={" .. L(lang, "Intensität", "intensity") .. " $I/I_0$}" ..
      (leg and ", legend pos=south west, legend cell align=left" or "")) }
    for k, law in ipairs(laws) do
      if not S.limblaws[law] then error("Randverdunkelung '" .. law .. "' unbekannt", 0) end
      out[#out + 1] = "\\addplot[astro limb " .. ((k - 1) % 3 + 1) .. "] coordinates {" ..
        sample(function(th) return S.limb(cos(th), law, num(m.u1, nil), num(m.u2, nil)) end, 0, pi / 2, 120):gsub("%(([^,]+),", function(th) return "(" .. f4(sin(tonumber(th))) .. "," end) .. "};"
      if leg then out[#out + 1] = "\\addlegendentry{" .. L(lang, S.limblaws[law].de, S.limblaws[law].en) .. "}" end
    end
    dataplots(out, reg, m, "legend=" .. (leg and "true" or "false"), "astro solar data", lang)
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)
  -- Sonnenscheibe mit Randverdunkelung (konzentrische Ringe)
  A.limbdisk = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local _, f = limbof(m)
    local R = num(m.radius, 1.5)
    local n = math.floor(num(m.rings, 60))
    local col = K.trim(tostring(m.color or "astro-sun"))
    local out = { "\\begin{scope}" }
    for k = n, 1, -1 do
      local r = k / n
      local rm = (k - 0.5) / n
      local I = f(sqrt(math.max(0, 1 - rm * rm)))
      out[#out + 1] = "\\fill[" .. col .. "!" .. f4(math.floor(100 * I + 0.5)) .. "!black] (0,0) circle[radius=" ..
        f4(R * r) .. "];"
    end
    if flag(m, "spots", false) then
      local rnd = Nn.rng(num(m.seed, 3))
      for _ = 1, math.floor(num(m.spots, 4)) do
        local lat = (rnd.uniform() < 0.5 and -1 or 1) * rnd.uniform(8, 30)
        local lon = rnd.uniform(-60, 60)
        local x = R * cos(math.rad(lat)) * sin(math.rad(lon))
        local y = R * sin(math.rad(lat))
        local s = rnd.uniform(0.03, 0.07) * R
        local mu = cos(math.rad(lat)) * cos(math.rad(lon))
        out[#out + 1] = "\\fill[astro solar penumbra] (" .. f4(x) .. "," .. f4(y) .. ") ellipse[x radius=" ..
          f4(s * 1.6 * mu) .. ", y radius=" .. f4(s * 1.6) .. ", rotate=0];"
        out[#out + 1] = "\\fill[astro solar umbra] (" .. f4(x) .. "," .. f4(y) .. ") ellipse[x radius=" ..
          f4(s * 0.8 * mu) .. ", y radius=" .. f4(s * 0.8) .. "];"
      end
    end
    out[#out + 1] = "\\end{scope}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Sonnenwind nach Parker
  ---------------------------------------------------------------------------
  local AUinRsun = 1.495978707e11 / U.const.Rsun.value
  A.parker = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    if flag(m, "normalized", false) then
      -- Loesungsscharen in x = r/rc, u = v/cs
      local Cs = list(m.constants, "-0.6, -0.3, 0.3, 0.6")
      local xmax = num(m.xmax, 5)
      local out = { head(m, "xmin=0, xmax=" .. f4(xmax) .. ", ymin=0, ymax=" .. f4(num(m.ymax, 3)) ..
        ", xlabel={$r/r_c$}, ylabel={$v/c_s$}") }
      local function D(x, C) return 4 * log(x) + 4 / x - 3 + C end
      local function curve(fun)
        local segs, cur = {}, {}
        for k = 1, 400 do
          local x = k / 400 * xmax
          local u = fun(x)
          if u then cur[#cur + 1] = "(" .. f4(x) .. "," .. f4(sqrt(u)) .. ")"
          elseif #cur > 0 then segs[#segs + 1] = cur; cur = {} end
        end
        if #cur > 0 then segs[#segs + 1] = cur end
        return segs
      end
      local function add(style, fun)
        for _, sg in ipairs(curve(fun)) do
          if #sg > 1 then out[#out + 1] = "\\addplot[" .. style .. "] coordinates {" .. table.concat(sg, " ") .. "};" end
        end
      end
      for _, C in ipairs(Cs) do
        add("astro parker family", function(x) return usolve(D(x, C), false) end)
        add("astro parker family", function(x) return usolve(D(x, C), true) end)
      end
      -- kritische Loesungen (C = 0): Wind (steigend) und Akkretion (fallend)
      add("astro parker accretion", function(x) return usolve(D(x, 0), x < 1) end)
      add("astro parker critical", function(x) return usolve(D(x, 0), x >= 1) end)
      out[#out + 1] = "\\fill[astro parker point] (axis cs:1,1) circle[radius=2pt] node[astro parker point label] {" ..
        L(lang, "kritischer Punkt", "critical point") .. "};"
      if flag(m, "labels", true) then
        local x = xmax * 0.97
        out[#out + 1] = "\\node[astro parker label, anchor=south east] at (axis cs:" .. f4(x) .. "," ..
          f4(sqrt(usolve(D(x, 0), true))) .. ") {" .. L(lang, "Sonnenwind", "solar wind") .. "};"
        local x2 = xmax * 0.97
        out[#out + 1] = "\\node[astro parker label, anchor=north east] at (axis cs:" .. f4(x2) .. "," ..
          f4(sqrt(usolve(D(x2, 0), false))) .. ") {" .. L(lang, "Akkretion", "accretion") .. "};"
      end
      out[#out + 1] = "\\end{axis}"
      return table.concat(out, "\n")
    end
    local Ts = list(m.T, "1e6, 1.5e6, 2e6")
    local rmax = num(m.rmax, 250)
    local unit = K.trim(tostring(m.unit or "Rsun"))
    local inAU = unit == "au" or unit == "AU" or unit == "AE"
    local fx = inAU and (1 / AUinRsun) or 1
    local leg = flag(m, "legend", true)
    local vtop = 0
    for _, T in ipairs(Ts) do vtop = math.max(vtop, S.parker(rmax, T)) end
    local out = { head(m, "xmode=log, xmin=" .. f4(fx) .. ", xmax=" .. f4(rmax * fx) .. ", ymin=0, ymax=" ..
      f4(num(m.vmax, math.ceil(vtop * 1.15 / 100) * 100)) .. ", xlabel={" ..
      L(lang, "Abstand", "distance") .. " $r$ (" .. (inAU and L(lang, "AE", "au") or "$R_\\odot$") .. ")}, ylabel={" ..
      L(lang, "Geschwindigkeit", "speed") .. " $v$ (km/s)}" ..
      (leg and ", legend pos=north west, legend cell align=left" or "")) }
    for k, T in ipairs(Ts) do
      out[#out + 1] = "\\addplot[astro parker " .. ((k - 1) % 4 + 1) .. "] coordinates {" ..
        sample(function(r) return S.parker(r / fx, T) end, fx, rmax * fx, 160, true) .. "};"
      if leg then
        out[#out + 1] = "\\addlegendentry{$T = " .. fmtnum(T / 1e6, 1, lang) .. "\\,\\mathrm{MK}$}"
      end
      if flag(m, "critical", true) then
        local rc = S.parker_rc(T) / U.const.Rsun.value
        if rc >= 1 and rc <= rmax then
          out[#out + 1] = "\\fill[astro parker point, astro parker " .. ((k - 1) % 4 + 1) .. "] (axis cs:" .. f4(rc * fx) .. "," ..
            f4(S.parker_cs(T) / 1000) .. ") circle[radius=1.8pt];"
        end
      end
    end
    if flag(m, "earth", true) and AUinRsun <= rmax then
      out[#out + 1] = "\\draw[astro parker earth] ({axis cs:" .. f4(AUinRsun * fx) .. ",1}|-{rel axis cs:0,0}) -- ({axis cs:" ..
        f4(AUinRsun * fx) .. ",1}|-{rel axis cs:0,1}) node[astro parker earth label] {" .. L(lang, "Erde", "Earth") .. "};"
    end
    dataplots(out, reg, m, "x unit=" .. (inAU and "au" or "Rsun") .. ", y unit=km/s, legend=" .. (leg and "true" or "false"),
      "astro solar data", lang)
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  -- Parker-Spirale in der Ekliptik (Draufsicht), Einheiten: 1 AE = scale cm
  A.parkerspiral = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local v = num(m.v, 400)                 -- km/s
    local n = math.floor(num(m.lines, 8))
    local rmax = num(m.rmax, 1.6)           -- AE
    local sc = num(m.scale, 2.5)            -- cm pro AE
    local Om = S.omega_sun                  -- rad/s
    local AU = 1.495978707e11
    -- r(phi) = (v/Omega) (phi0 - phi), Drehsinn gegen den Uhrzeigersinn
    local k = v * 1000 / Om / AU            -- AE pro rad
    local out = { "\\begin{scope}" }
    out[#out + 1] = "\\draw[astro spiral orbit] (0,0) circle[radius=" .. f4(sc) .. "];"
    for j = 0, n - 1 do
      local p0 = 2 * pi * j / n
      local pts = {}
      local steps = 200
      local phimax = rmax / k
      for s = 0, steps do
        local dphi = s / steps * phimax
        local r = k * dphi
        local phi = p0 - dphi
        pts[#pts + 1] = "(" .. f4(sc * r * cos(phi)) .. "," .. f4(sc * r * sin(phi)) .. ")"
      end
      out[#out + 1] = "\\draw[astro spiral line] plot[smooth] coordinates {" .. table.concat(pts, " ") .. "};"
    end
    out[#out + 1] = "\\shade[astro solar disk] (0,0) circle[radius=" .. f4(math.max(0.12, sc * 0.06)) .. "];"
    if flag(m, "earth", true) then
      local pe = num(m.earth, 0)
      if K.trim(tostring(m.earth)) == "true" then pe = 0 end
      local ex, ey = sc * cos(math.rad(pe)), sc * sin(math.rad(pe))
      out[#out + 1] = "\\fill[astro spiral earth] (" .. f4(ex) .. "," .. f4(ey) .. ") circle[radius=2.2pt];"
      out[#out + 1] = "\\node[astro spiral label, anchor=north west] at (" .. f4(ex) .. "," .. f4(ey) .. ") {" ..
        L(lang, "Erde", "Earth") .. "};"
      if flag(m, "angle", true) then
        local psi = S.spiralangle(1, v)
        -- radiale Richtung und Feldrichtung an der Erde
        local ux, uy = cos(math.rad(pe)), sin(math.rad(pe))
        local l = 0.35 * sc
        out[#out + 1] = "\\draw[astro spiral radial] (" .. f4(ex) .. "," .. f4(ey) .. ") -- ++(" .. f4(l * ux) .. "," .. f4(l * uy) .. ");"
        local a = math.rad(pe - psi)
        out[#out + 1] = "\\draw[astro spiral field] (" .. f4(ex) .. "," .. f4(ey) .. ") -- ++(" .. f4(l * cos(a)) .. "," ..
          f4(l * sin(a)) .. ");"
        out[#out + 1] = "\\draw[astro spiral angle] (" .. f4(ex) .. "," .. f4(ey) .. ") ++(" .. f4(pe) .. ":" .. f4(0.6 * l) ..
          ") arc[start angle=" .. f4(pe) .. ", end angle=" .. f4(pe - psi) .. ", radius=" .. f4(0.6 * l) .. "] node[astro spiral label, anchor=west] {$" ..
          fmtnum(psi, 0, lang) .. "^\\circ$};"
      end
    end
    out[#out + 1] = "\\node[astro spiral label, anchor=north] at (0," .. f4(-sc * rmax * 1.02) .. ") {$v = " ..
      fmtnum(v, 0, lang) .. "\\,\\mathrm{km/s}$};"
    out[#out + 1] = "\\end{scope}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Werte
  ---------------------------------------------------------------------------
  A.solarvalue = guard(function(reg, spec, field, lang)
    local m = K.parse(spec).map
    field = K.trim(field or "period")
    local function qn(x, d, unit) return "$" .. fmtnum(x, d, lang) .. (unit ~= "" and ("\\," .. unit) or "") .. "$" end
    local law = K.trim(tostring(m.law or "doppler"))
    local lat = num(m.latitude, 0)
    if field == "period" then return qn(S.period(lat, law, flag(m, "synodic", false)), 2, "\\mathrm{d}") end
    if field == "omega" then return qn(S.omega(lat, law), 2, "^\\circ/\\mathrm{d}") end
    local t = num(m.t, 2025)
    if field == "sunspots" then return qn(S.sunspots(t), 0, "") end
    if field == "cycle" then
      local c = S.cycleat(t)
      if not c then error("vor Zyklus 1", 0) end
      return tostring(c[1])
    end
    if field == "latitude" then
      local c = S.cycleat(t)
      return qn(S.latitude(t - c[2]), 0, "^\\circ")
    end
    local T = num(m.T, 1e6)
    if field == "sound speed" then return qn(S.parker_cs(T) / 1000, 0, "\\mathrm{km/s}") end
    if field == "critical radius" then return qn(S.parker_rc(T) / U.const.Rsun.value, 1, "R_\\odot") end
    if field == "wind speed" then
      local r = num(m.r, AUinRsun)
      return qn(S.parker(r, T), 0, "\\mathrm{km/s}")
    end
    if field == "spiral angle" then return qn(S.spiralangle(num(m.r, 1), num(m.v, 400)), 0, "^\\circ") end
    if field == "limb" then
      local r = num(m.r, 0.5)
      local _, f = limbof(m)
      return qn(f(sqrt(math.max(0, 1 - r * r))), 3, "")
    end
    error("Feld '" .. field .. "' unbekannt", 0)
  end)
end
