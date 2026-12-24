-- hhgym-astro-cosmology.lua -- Bibliothek cosmology von hhgym-astro: Skalenfaktor
-- a(t) fuer Modelluniversen, Entfernungsmasse, Hubble-Diagramm, Dichteentwicklung,
-- Abbremsparameter, Werte.
-- Rechnungen und Modelle in hhgym-base-cosmology.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local K = require('hhgym-base')
local U = require('hhgym-base-units')
local C = require('hhgym-base-cosmology')
local log10 = math.log10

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
  local function items(s)
    local out = {}
    for x in tostring(s or ""):gmatch("[^;]+") do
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
  local function coords(pts)
    local t = {}
    for _, p in ipairs(pts) do
      if p[1] == p[1] and p[2] == p[2] and math.abs(p[1]) < 1e300 and math.abs(p[2]) < 1e300 then
        t[#t + 1] = "(" .. f4(p[1]) .. "," .. f4(p[2]) .. ")"
      end
    end
    return table.concat(t, " ")
  end
  local function zgrid(zmin, zmax, n, logx)
    local z = {}
    for k = 0, n do
      z[#z + 1] = logx and 10 ^ (log10(zmin) + k / n * (log10(zmax) - log10(zmin))) or zmin + k / n * (zmax - zmin)
    end
    return z
  end
  -- Modelle aus Liste "planck18; eds; {Om=0.3, Ol=0, label=...}"
  local function models(list, def)
    local s = K.stripbraces(tostring(list or ""))
    if K.trim(s) == "" then s = def end
    local out = {}
    for _, it in ipairs(items(s)) do out[#out + 1] = C.model(K.stripbraces(it)) end
    return out
  end
  local function name(c, lang)
    if c.label then return c.label end
    if c.de then return L(lang, c.de, c.en) end
    return "$\\Omega_m=" .. fmtnum(c.Om, 2, lang) .. ",\\ \\Omega_\\Lambda=" .. fmtnum(c.Ol, 2, lang) .. "$"
  end
  local function base(m)   -- Kosmologie fuer Einzeldiagramme und Werte
    return C.model(m.model and K.stripbraces(tostring(m.model)) or
      (m.H0 or m.Om or m.Ol) and K.stripbraces(table.concat({
        m.H0 and ("H0=" .. m.H0) or "H0=67.4", m.Om and ("Om=" .. m.Om) or "Om=0.315",
        m.Ol and ("Ol=" .. m.Ol) or "Ol=0.685", "radiation=true" }, ",")) or "planck18")
  end
  local function dataplots(out, reg, m, spec, style, lang)
    if not m.data then return end
    for _, nm in ipairs(items(K.stripbraces(tostring(m.data)))) do
      out[#out + 1] = A.data(reg, nm, spec, style, lang)
    end
  end

  ---------------------------------------------------------------------------
  -- Skalenfaktor a(t)
  ---------------------------------------------------------------------------
  A.scalefactor = guard(function(reg, spec, list, lang)
    local m = K.parse(spec).map
    local rel = K.trim(tostring(m.time or "relative")) ~= "absolute"
    local cs = models(list, "planck18; eds; open; closed; desitter; milne")
    local amax = num(m.amax, 2.5)
    local tmin = num(m.tmin, rel and -15 or 0)
    local tmax = num(m.tmax, rel and 25 or 40)
    local out = { head(m, "xmin=" .. tmin .. ", xmax=" .. tmax .. ", ymin=0, ymax=" .. amax ..
      ", xlabel={" .. (rel and L(lang, "Zeit relativ zu heute", "time relative to today") .. " $t - t_0$ (Gyr)}" or
        L(lang, "Zeit seit dem Urknall", "time since the Big Bang") .. " $t$ (Gyr)}") ..
      ", ylabel={" .. L(lang, "Skalenfaktor", "scale factor") .. " $a$}, legend pos=north west, legend cell align=left" ..
      ", legend style={font=\\scriptsize}") }
    for _, c in ipairs(cs) do
      local pts = c:atcurve(0.02, amax * 1.02, 160, rel)
      local keep = {}
      for _, p in ipairs(pts) do if p[1] >= tmin - 5 and p[1] <= tmax + 5 then keep[#keep + 1] = p end end
      out[#out + 1] = "\\addplot+[astro cosmo curve] coordinates {" .. coords(keep) .. "};"
      out[#out + 1] = "\\addlegendentry{" .. name(c, lang) .. "}"
    end
    if K.bool(m.today, true) then
      local t0 = rel and 0 or (cs[1]:age(0))
      out[#out + 1] = "\\draw[astro cosmo today] (axis cs:" .. f4(t0) .. ",0) -- (axis cs:" .. f4(t0) .. "," ..
        f4(amax) .. ");"
      out[#out + 1] = "\\draw[astro cosmo today] (axis cs:" .. tmin .. ",1) -- (axis cs:" .. tmax .. ",1);"
      out[#out + 1] = "\\node[astro cosmo today label] at (axis cs:" .. f4(t0) .. "," .. f4(amax) .. ") {" ..
        L(lang, "heute", "today") .. "};"
    end
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Entfernungsmasse ueber z
  ---------------------------------------------------------------------------
  local dnames = {
    comoving = { "D_C", "mitbewegt", "comoving" },
    luminosity = { "D_L", "Leuchtkraft", "luminosity" },
    angular = { "D_A", "Winkeldurchmesser", "angular diameter" },
    lighttravel = { "c\\,t_L", "Lichtlaufzeit", "light travel" },
    hubble = { "cz/H_0", "Hubble-Gesetz", "Hubble law" },
  }
  A.distances = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local c = base(m)
    local zmax = num(m.zmax, 5)
    local logx = K.bool(m.logz, false)
    local unit = K.trim(tostring(m.unit or "Gpc"))
    local uf = ({ Mpc = 1, Gpc = 1e3, Gly = 306.6013937879 })[unit] or error("Einheit " .. unit .. " (Mpc, Gpc, Gly)", 0)
    local which = items(K.stripbraces(tostring(m.show or "comoving; luminosity; angular; lighttravel")))
    local zmin = logx and num(m.zmin, 0.01) or 0
    local out = { head(m, "xmin=" .. f4(zmin) .. ", xmax=" .. f4(zmax) .. (logx and ", xmode=log" or "") ..
      ", ymin=0" .. (m.ymax and (", ymax=" .. m.ymax) or "") .. ", xlabel={" .. L(lang, "Rotverschiebung", "redshift") ..
      " $z$}, ylabel={" .. L(lang, "Entfernung", "distance") .. " (" .. unit .. ")}, legend pos=north west" ..
      ", legend cell align=left, legend style={font=\\scriptsize}") }
    local zs = zgrid(logx and zmin or 0, zmax, 120, logx)
    for _, w in ipairs(which) do
      local d = dnames[w] or error("Entfernung '" .. w .. "' unbekannt", 0)
      local pts = {}
      for _, z in ipairs(zs) do
        local v
        if w == "comoving" then v = c:DC(z)
        elseif w == "luminosity" then v = c:DL(z)
        elseif w == "angular" then v = c:DA(z)
        elseif w == "lighttravel" then v = c:lookback(z) * 306.6013937879
        else v = C.c * z / c.H0 end
        pts[#pts + 1] = { z, v / uf }
      end
      out[#out + 1] = "\\addplot+[astro cosmo curve] coordinates {" .. coords(pts) .. "};"
      out[#out + 1] = "\\addlegendentry{$" .. d[1] .. "$ (" .. L(lang, d[2], d[3]) .. ")}"
      if w == "angular" and K.bool(m["max"], true) then
        -- Maximum von D_A
        local a, b = 0.1, math.max(zmax, 0.2)
        for _ = 1, 80 do
          local m1, m2 = a + (b - a) / 3, b - (b - a) / 3
          if c:DA(m1) < c:DA(m2) then a = m1 else b = m2 end
        end
        local zm = (a + b) / 2
        if zm < zmax * 0.98 then
          out[#out + 1] = "\\fill[astro cosmo mark] (axis cs:" .. f4(zm) .. "," .. f4(c:DA(zm) / uf) ..
            ") circle[radius=1.6pt] node[astro cosmo mark label] {$z=" .. fmtnum(zm, 2, lang) .. "$};"
        end
      end
    end
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Hubble-Diagramm: Entfernungsmodul ueber z (oder Geschwindigkeit ueber Entfernung)
  ---------------------------------------------------------------------------
  A.hubblediagram = guard(function(reg, spec, list, lang)
    local m = K.parse(spec).map
    local cs = models(list, "planck18; {H0=67.4, Om=0.315, Ol=0, label=" ..
      L(lang, "ohne Dunkle Energie", "no dark energy") .. "}; eds")
    local kind = K.trim(tostring(m.type or "mu"))
    local out = {}
    if kind == "linear" then
      local dmax = num(m.dmax, 400)
      out[1] = head(m, "xmin=0, xmax=" .. dmax .. ", ymin=0, xlabel={" .. L(lang, "Entfernung", "distance") ..
        " $d$ (Mpc)}, ylabel={" .. L(lang, "Fluchtgeschwindigkeit", "recession velocity") ..
        " $v$ (km/s)}, legend pos=north west, legend cell align=left, legend style={font=\\scriptsize}")
      for _, c in ipairs(cs) do
        out[#out + 1] = "\\addplot+[astro cosmo curve] coordinates {(0,0) (" .. dmax .. "," .. f4(c.H0 * dmax) .. ")};"
        out[#out + 1] = "\\addlegendentry{$H_0 = " .. fmtnum(c.H0, 1, lang) .. "$\\,km/(s\\,Mpc)}"
      end
      dataplots(out, reg, m, "x unit=Mpc, y unit=km/s", "astro cosmo data", lang)
    else
      local zmin, zmax = num(m.zmin, 0.01), num(m.zmax, 2.3)
      local logx = K.bool(m.logz, true)
      local resid = K.bool(m.residuals, false)
      local ref = cs[1]
      out[1] = head(m, "xmin=" .. f4(zmin) .. ", xmax=" .. f4(zmax) .. (logx and ", xmode=log" or "") ..
        ", xlabel={" .. L(lang, "Rotverschiebung", "redshift") .. " $z$}, ylabel={" ..
        (resid and ("$\\Delta\\mu$ " .. L(lang, "gegenüber", "relative to") .. " " .. name(ref, lang)) or
          (L(lang, "Entfernungsmodul", "distance modulus") .. " $\\mu$ (mag)")) ..
        "}, legend pos=" .. (resid and "south west" or "north west") .. ", legend cell align=left, legend style={font=\\scriptsize}")
      local zs = zgrid(zmin, zmax, 100, logx)
      for _, c in ipairs(cs) do
        local pts = {}
        for _, z in ipairs(zs) do
          pts[#pts + 1] = { z, resid and (c:mu(z) - ref:mu(z)) or c:mu(z) }
        end
        out[#out + 1] = "\\addplot+[astro cosmo curve] coordinates {" .. coords(pts) .. "};"
        out[#out + 1] = "\\addlegendentry{" .. name(c, lang) .. "}"
      end
      if not resid then dataplots(out, reg, m, "", "astro cosmo data", lang) end
    end
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Dichteentwicklung: rho_i(a)/rho_c0 oder Anteile Omega_i(a)
  ---------------------------------------------------------------------------
  A.densities = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local c = base(m)
    local frac = K.trim(tostring(m.quantity or "density")) == "fraction"
    local amin, amax = num(m.amin, 1e-6), num(m.amax, 10)
    local opts = "xmode=log, xmin=" .. f4(amin) .. ", xmax=" .. f4(amax) .. ", xlabel={" ..
      L(lang, "Skalenfaktor", "scale factor") .. " $a = 1/(1+z)$}, legend cell align=left, legend style={font=\\scriptsize}"
    if frac then opts = opts .. ", ymin=0, ymax=1.05, ylabel={" .. L(lang, "Anteil", "fraction") .. " $\\Omega_i(a)$}, legend columns=3, legend style={at={(xticklabel cs:0.5)}, anchor=north, yshift=-1.5em, draw=none}"
    else opts = opts .. ", ymode=log, ylabel={$\\rho_i/\\rho_{c,0}$}, legend pos=north east" ..
      (m.ymin and (", ymin=" .. m.ymin) or ", ymin=1e-2") .. (m.ymax and (", ymax=" .. m.ymax) or "") end
    local out = { head(m, opts) }
    local comps = {
      { "r", L(lang, "Strahlung", "radiation"), function(a) return c.Or / a ^ 4 end, "astro cosmo radiation" },
      { "m", L(lang, "Materie", "matter"), function(a) return c.Om / a ^ 3 end, "astro cosmo matter" },
      { "l", L(lang, "Dunkle Energie", "dark energy"), function(a) return c.Ol * c:fde(a) end, "astro cosmo lambda" },
    }
    local as = {}
    for k = 0, 160 do as[#as + 1] = 10 ^ (log10(amin) + k / 160 * (log10(amax) - log10(amin))) end
    for _, cp in ipairs(comps) do
      local present = (cp[1] == "r" and c.Or > 0) or (cp[1] == "m" and c.Om > 0) or (cp[1] == "l" and c.Ol ~= 0)
      if present then
        local pts = {}
        for _, a in ipairs(as) do
          pts[#pts + 1] = { a, frac and c:omega(a)[cp[1]] or cp[3](a) }
        end
        out[#out + 1] = "\\addplot[" .. cp[4] .. "] coordinates {" .. coords(pts) .. "};"
        out[#out + 1] = "\\addlegendentry{" .. cp[2] .. "}"
      end
    end
    if K.bool(m.marks, true) then
      local function mark(a, txt, anchor)
        if a and a > amin and a < amax then
          local ya = frac and "0" or "1"
          out[#out + 1] = "\\draw[astro cosmo today] ({axis cs:" .. f4(a) .. "," .. ya .. "}|-{rel axis cs:0,0}) -- ({axis cs:" ..
            f4(a) .. "," .. ya .. "}|-{rel axis cs:0,1});"
          if txt then
            out[#out + 1] = "\\pgfplotsset{after end axis/.append code={\\node[astro cosmo mark label, anchor=" .. anchor ..
              "] at ({axis cs:" .. f4(a) .. "," .. ya .. "}|-{rel axis cs:0,1}) {" .. txt .. "};}}"
          end
        end
      end
      local ae, al = c:aeq(), c:amL()
      mark(ae, "$z_\\mathrm{eq}=" .. fmtnum(ae and (1 / ae - 1) or 0, 0, lang) .. "$", "south")
      mark(al, "$z_{m\\Lambda}=" .. fmtnum(al and (1 / al - 1) or 0, 2, lang) .. "$", "south east")
      mark(1, nil)
    end
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Abbremsparameter q(z) bzw. H(z)
  ---------------------------------------------------------------------------
  A.deceleration = guard(function(reg, spec, list, lang)
    local m = K.parse(spec).map
    local cs = models(list, "planck18; eds; open; desitter")
    local zmax = num(m.zmax, 5)
    local out = { head(m, "xmin=0, xmax=" .. zmax .. ", ymin=" .. (m.ymin or -1.1) .. ", ymax=" .. (m.ymax or 1.1) ..
      ", xlabel={" .. L(lang, "Rotverschiebung", "redshift") .. " $z$}, ylabel={" ..
      L(lang, "Abbremsparameter", "deceleration parameter") .. " $q$}, legend cell align=left" ..
      ", legend style={font=\\scriptsize, at={(0.97,0.3)}, anchor=south east}") }
    out[#out + 1] = "\\draw[astro cosmo today] (axis cs:0,0) -- (axis cs:" .. zmax .. ",0);"
    local zs = zgrid(0, zmax, 120, false)
    for _, c in ipairs(cs) do
      local pts = {}
      for _, z in ipairs(zs) do pts[#pts + 1] = { z, c:q(z) } end
      out[#out + 1] = "\\addplot+[astro cosmo curve] coordinates {" .. coords(pts) .. "};"
      out[#out + 1] = "\\addlegendentry{" .. name(c, lang) .. "}"
      local zt = c:ztrans()
      if zt and zt < zmax and K.bool(m.transition, true) then
        out[#out + 1] = "\\fill[astro cosmo mark] (axis cs:" .. f4(zt) .. ",0) circle[radius=1.6pt] node[astro cosmo mark label, anchor=south west] {$z=" ..
          fmtnum(zt, 2, lang) .. "$};"
      end
    end
    out[#out + 1] = "\\node[astro cosmo region] at (rel axis cs:0.03,0.95) [anchor=north west] {" ..
      L(lang, "Abbremsung", "deceleration") .. "};"
    out[#out + 1] = "\\node[astro cosmo region] at (rel axis cs:0.33,0.2) {" ..
      L(lang, "beschleunigte Expansion", "accelerated expansion") .. "};"
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Werte
  ---------------------------------------------------------------------------
  A.cosmovalue = guard(function(reg, spec, field, lang)
    local m = K.parse(spec).map
    local c = base(m)
    field = K.trim(field or "age")
    local z = num(m.z, 0)
    local function qn(x, d, unit) return "$" .. fmtnum(x, d, lang) .. (unit ~= "" and ("\\," .. unit) or "") .. "$" end
    local function dist(v)   -- Mpc
      if v >= 1000 then return qn(v / 1000, 2, "\\mathrm{Gpc}") end
      return qn(v, 0, "\\mathrm{Mpc}")
    end
    if field == "age" then
      local t = c:age(z)
      if t < 0.01 then return qn(t * 1000, t < 0.001 and 3 or 1, "\\mathrm{Myr}") end
      return qn(t, 2, "\\mathrm{Gyr}")
    end
    if field == "lookback" then return qn(c:lookback(z), 2, "\\mathrm{Gyr}") end
    if field == "DC" then return dist(c:DC(z)) end
    if field == "DL" then return dist(c:DL(z)) end
    if field == "DA" then return dist(c:DA(z)) end
    if field == "DM" then return dist(c:DM(z)) end
    if field == "mu" then return qn(c:mu(z), 2, "\\mathrm{mag}") end
    if field == "H" then return qn(c:H(z), 1, "\\mathrm{km\\,s^{-1}\\,Mpc^{-1}}") end
    if field == "q" then return qn(c:q(z), 3, "") end
    if field == "T" then return qn(C.T0 * (1 + z), z < 10 and 3 or 0, "\\mathrm{K}") end
    if field == "scale" then   -- kpc pro Bogensekunde
      return qn(c:DA(z) * 1000 * math.pi / 648000, 2, "\\mathrm{kpc}/{}''")
    end
    if field == "horizon" then return dist(c:horizon(z)) end
    if field == "hubble time" then return qn(c.tH, 2, "\\mathrm{Gyr}") end
    if field == "zeq" then local a = c:aeq(); if not a then error("keine Strahlung im Modell", 0) end return qn(1 / a - 1, 0, "") end
    if field == "ztrans" then
      local zt = c:ztrans(); if not zt then error("keine beschleunigte Expansion", 0) end
      return qn(zt, 2, "")
    end
    if field == "zmL" then local a = c:amL(); if not a then error("kein Lambda", 0) end return qn(1 / a - 1, 2, "") end
    if field == "Ok" then return qn(c.Ok, 3, "") end
    error("Feld '" .. field .. "' unbekannt", 0)
  end)
end
