-- hhgym-astro-stars.lua -- Bibliothek stars von hhgym-astro: Hertzsprung-Russell-
-- und Farben-Helligkeits-Diagramm, P-Pdot-Diagramm der Pulsare, Werte.
-- Rechnungen und Modelle in hhgym-base-stars.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local K = require('hhgym-base')
local U = require('hhgym-base-units')
local S = require('hhgym-base-stars')
local RA = require('hhgym-base-radiation')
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
  local function f3(x) return string.format("%.4g", x) end
  local function fmtnum(x, digits, lang)
    local s = string.format("%." .. (digits or 1) .. "f", x)
    if lang == "de" then s = s:gsub("%.", "{,}") end
    return s
  end
  local function items(s)
    local out = {}
    for x in tostring(s or ""):gmatch("[^;]+") do
      x = K.trim(x)
      if x ~= "" then out[#out + 1] = x end
    end
    return out
  end
  local function num(s, d) return K.eval(s or "") or d end
  local function list(s, d)
    s = K.stripbraces(tostring(s or d))
    local out = {}
    for x in s:gmatch("[^,]+") do local v = K.eval(K.trim(x)); if v then out[#out + 1] = v end end
    return out
  end
  -- Zahl als 10er-Potenz fuer Beschriftungen
  local function pow10(x, lang)
    local e = math.floor(log10(x) + 1e-9)
    local m = x / 10 ^ e
    if math.abs(m - 1) < 1e-6 then
      if e >= 0 and e <= 3 then return tostring(math.floor(x + 0.5)) end
      if e < 0 and e >= -2 then return fmtnum(x, -e, lang) end
      return "10^{" .. e .. "}"
    end
    return fmtnum(m, 0, lang) .. "\\cdot 10^{" .. e .. "}"
  end
  local function rgb(T)
    local r, g, b = RA.blackbody_rgb(T)
    return RA.rgbspec(r, g, b)
  end

  ---------------------------------------------------------------------------
  -- HR-Diagramm
  ---------------------------------------------------------------------------
  A.hrd = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local R = H.registry(reg)
    local kind = K.trim(tostring(m.type or "theory"))
    local obs = (kind == "observed" or kind == "obs" or kind == "cmd")
    local W = m.width or "11cm"
    local Hh = m.height or "9cm"
    -- Koordinaten
    local function P(T, Lum)
      if obs then return S.bv_teff(T), S.mv(Lum, T) end
      return T, Lum
    end
    local xmin, xmax, ymin, ymax
    if obs then
      xmin, xmax = num(m.xmin, -0.45), num(m.xmax, 2.1)
      ymin, ymax = num(m.ymin, -9), num(m.ymax, 17)
    else
      local tr = m.track and K.trim(tostring(m.track)) ~= "false"
      xmin, xmax = num(m.xmin, 2200), num(m.xmax, tr and 150000 or 50000)
      ymin, ymax = num(m.ymin, 1e-5), num(m.ymax, 3e6)
    end
    local function inside(x, y)
      return x >= math.min(xmin, xmax) and x <= math.max(xmin, xmax) and y >= ymin and y <= ymax
    end
    local opts
    if obs then
      opts = "astro axis, width=" .. W .. ", height=" .. Hh .. ", xmin=" .. xmin .. ", xmax=" .. xmax ..
        ", ymin=" .. ymin .. ", ymax=" .. ymax .. ", y dir=reverse, xlabel={" ..
        L(lang, "Farbindex", "colour index") .. " $B-V$}, ylabel={" ..
        L(lang, "absolute Helligkeit", "absolute magnitude") .. " $M_V$}"
    else
      opts = "astro axis, width=" .. W .. ", height=" .. Hh .. ", xmode=log, ymode=log, x dir=reverse, xmin=" ..
        xmin .. ", xmax=" .. xmax .. ", ymin=" .. f3(ymin) .. ", ymax=" .. f3(ymax) ..
        ", xtick={3000,5000,10000,20000,40000,100000}, xticklabels={3000,5000,10\\,000,20\\,000,40\\,000,100\\,000}, " ..
        "log basis y=10, ytick={1e-4,1e-2,1,1e2,1e4,1e6}, yticklabels={$10^{-4}$,$10^{-2}$,1,$10^{2}$,$10^{4}$,$10^{6}$}, " ..
        "xlabel={" .. L(lang, "effektive Temperatur", "effective temperature") .. " $T_\\mathrm{eff}$ (K)}, ylabel={" ..
        L(lang, "Leuchtkraft", "luminosity") .. " $L/L_\\odot$}"
    end
    opts = opts .. ", clip mode=individual"
    if m.title then opts = opts .. ", title={" .. K.stripbraces(tostring(m.title)) .. "}" end
    if m.axis then opts = opts .. "," .. K.stripbraces(tostring(m.axis)) end
    local out = { "\\begin{axis}[" .. opts .. "]" }
    local function pt(x, y) return "(axis cs:" .. f3(x) .. "," .. f3(y) .. ")" end
    -- Linien gleichen Radius
    local showr = m.radii and K.trim(tostring(m.radii)) ~= "false"
    if m.radii == nil then showr = true end
    if showr then
      local rr = list((m.radii == nil or K.trim(tostring(m.radii)) == "true") and "0.001,0.01,0.1,1,10,100,1000" or m.radii)
      for _, Rv in ipairs(rr) do
        local pts, lab = {}, nil
        local Tlo, Thi = 2000, 60000
        for k = 0, 60 do
          local T = 10 ^ (log10(Tlo) + k / 60 * (log10(Thi) - log10(Tlo)))
          local x, y = P(T, S.lumR(Rv, T))
          pts[#pts + 1] = "(" .. f3(x) .. "," .. f3(y) .. ")"
          if inside(x, y) then lab = lab or { x, y } end
        end
        out[#out + 1] = "\\addplot[astro hrd radius] coordinates {" .. table.concat(pts, " ") .. "};"
        if lab and K.bool(m["radius labels"], true) then
          -- Beschriftung bei der kuehlsten sichtbaren Stelle, etwas nach innen
          local T0
          for k = 0, 200 do
            local T = 10 ^ (log10(Tlo) + k / 200 * (log10(Thi) - log10(Tlo)))
            local x, y = P(T, S.lumR(Rv, T))
            if inside(x, y) then T0 = T * 1.25; break end
          end
          local x, y = P(T0, S.lumR(Rv, T0))
          if inside(x, y) then
            out[#out + 1] = "\\node[astro hrd radius label] at " .. pt(x, y) .. " {$" .. pow10(Rv, lang) ..
              "\\,R_\\odot$};"
          end
        end
      end
    end
    -- Spektralklassen oben
    if K.bool(m.classes, true) then
      for _, c in ipairs(S.classes) do
        local Tm = math.sqrt(c[2] * c[3])
        if c[1] == "O" then Tm = 40000 end
        if c[1] == "M" then Tm = 3100 end
        local x = obs and S.bv_teff(Tm) or Tm
        if x >= math.min(xmin, xmax) and x <= math.max(xmin, xmax) and not (obs and c[1] == "O") then
          out[#out + 1] = "\\node[astro hrd class] at (axis cs:" .. f3(x) .. "," .. f3(obs and ymin or ymax) ..
            ") {" .. c[1] .. "};"
        end
      end
    end
    -- Bereiche (schematisch)
    if K.bool(m.regions, false) then
      local reg2 = { { 2.2e4, 0.6e3, "Hauptreihe", "main sequence", -32 }, { 4300, 2e2, "Riesen", "giants", 0 },
        { 6500, 3e5, "Überriesen", "supergiants", 0 }, { 1.4e4, 1.5e-3, "Weiße Zwerge", "white dwarfs", -15 } }
      for _, r in ipairs(reg2) do
        local x, y = P(r[1], r[2])
        if obs and r[3] == "Hauptreihe" then x, y = P(9000, 40) end
        out[#out + 1] = "\\node[astro hrd region, rotate=" .. (obs and 0 or r[5]) .. "] at " .. pt(x, y) ..
          " {" .. L(lang, r[3], r[4]) .. "};"
      end
    end
    -- Hauptreihe mit Massen
    if K.bool(m["main sequence"], true) then
      local pts = {}
      for k = 0, 100 do
        local M = 10 ^ (log10(0.1) + k / 100 * (log10(60) - log10(0.1)))
        local T, Lum = S.zams(M)
        local x, y = P(T, Lum)
        pts[#pts + 1] = "(" .. f3(x) .. "," .. f3(y) .. ")"
      end
      out[#out + 1] = "\\addplot[astro hrd main sequence] coordinates {" .. table.concat(pts, " ") .. "};"
      if m.masses ~= nil and K.trim(tostring(m.masses)) ~= "false" then
        local ms = list(K.trim(tostring(m.masses)) == "true" and "0.2,0.5,1,2,5,10,20,50" or m.masses)
        for _, M in ipairs(ms) do
          local T, Lum = S.zams(M)
          local x, y = P(T, Lum)
          if inside(x, y) then
            out[#out + 1] = "\\fill[astro hrd mass] " .. pt(x, y) .. " circle[radius=1pt] node[astro hrd mass label] {$" ..
              fmtnum(M, M < 1 and 1 or 0, lang) .. "\\,M_\\odot$};"
          end
        end
      end
    end
    -- Entwicklungsweg der Sonne (schematisch)
    if m.track and K.trim(tostring(m.track)) ~= "false" then
      -- zwei Abschnitte: bis zum Heliumblitz, dann ab dem Horizontalast; der Sprung gestrichelt
      local segs, cur = {}, {}
      local prev
      for _, q in ipairs(S.suntrack) do
        local x, y = P(10 ^ q[1], 10 ^ q[2])
        local c = "(" .. f3(x) .. "," .. f3(y) .. ")"
        if q[3] == "HB" then
          segs[#segs + 1] = cur
          out[#out + 1] = "\\addplot[astro hrd track jump] coordinates {" .. prev .. " " .. c .. "};"
          cur = {}
        end
        cur[#cur + 1] = c
        prev = c
      end
      segs[#segs + 1] = cur
      for _, sg in ipairs(segs) do
        out[#out + 1] = "\\addplot[astro hrd track] coordinates {" .. table.concat(sg, " ") .. "};"
      end
      if K.bool(m["track labels"], true) then
        for _, q in ipairs(S.suntrack) do
          if q[3] then
            local x, y = P(10 ^ q[1], 10 ^ q[2])
            out[#out + 1] = "\\node[astro hrd track label" .. (q[4] and (", anchor=" .. q[4]) or "") .. "] at " ..
              pt(x, y) .. " {" .. q[3] .. "};"
          end
        end
      end
    end
    -- Sterne
    local which = K.trim(tostring(m.stars or "all"))
    local chosen = {}
    if which == "all" then chosen = S.list
    elseif which == "labelled" or which == "named" then
      for _, s in ipairs(S.list) do if s.label then chosen[#chosen + 1] = s end end
    elseif which ~= "none" and which ~= "false" then
      for _, n in ipairs(items(K.stripbraces(which))) do
        local s = S.find(n)
        if not s then error("Stern '" .. n .. "' nicht in der Liste", 0) end
        chosen[#chosen + 1] = s
      end
    end
    local lab = K.trim(tostring(m.labels or "auto"))
    local colors = K.bool(m.colors, true)
    local size = m["star size"] or "1.8pt"
    local function star(T, Lum, name, labelit, anchor, bv, mv)
      local x, y
      if obs then
        x = bv or S.bv_teff(T)
        y = mv or S.mv(Lum, T)
      else
        x, y = T, Lum
      end
      if not (x and y) then return end
      out[#out + 1] = "\\fill[astro hrd star" .. (colors and (", fill=" .. rgb(T)) or "") .. "] " .. pt(x, y) ..
        " circle[radius=" .. size .. "];"
      if labelit then
        out[#out + 1] = "\\node[astro hrd star label" .. (anchor and (", anchor=" .. anchor) or "") .. "] at " ..
          pt(x, y) .. " {" .. name .. "};"
      end
    end
    local anchors = { ["Sirius B"] = "west", ["Proxima Cen"] = "west", Rigel = "west", Deneb = "south",
      Beteigeuze = "east", Aldebaran = "west", Arktur = "west", Spica = "west", Wega = "east",
      Sonne = "west", Polarstern = "south west" }
    for _, s in ipairs(chosen) do
      local labelit = (lab == "true") or (lab == "auto" and s.label)
      star(s[4], s[5], L(lang, s[1], s[2]), labelit, anchors[s[1]], s[6], s[7])
    end
    -- eigene Sterne (Objekte vom Typ star mit Temperatur und Leuchtkraft)
    for _, n in ipairs(items(K.stripbraces(tostring(m.objects or "")))) do
      local o, e = H.buildobj(R, n)
      if not o then error(e, 0) end
      if not (o.temperature and o.luminosity) then
        error("Objekt '" .. n .. "' braucht zwei von temperature, luminosity, radius", 0)
      end
      star(o.temperature, o.luminosity / U.const.Lsun.value, o.label or n, true, nil)
    end
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- P-Pdot-Diagramm der Pulsare
  ---------------------------------------------------------------------------
  A.ppdot = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local W = m.width or "11cm"
    local Hh = m.height or "8cm"
    local xmin, xmax = num(m.xmin, 1e-3), num(m.xmax, 20)
    local ymin, ymax = num(m.ymin, 1e-21), num(m.ymax, 1e-9)
    local opts = "astro axis, width=" .. W .. ", height=" .. Hh .. ", xmode=log, ymode=log, xmin=" .. f3(xmin) ..
      ", xmax=" .. f3(xmax) .. ", ymin=" .. f3(ymin) .. ", ymax=" .. f3(ymax) ..
      ", xlabel={" .. L(lang, "Periode", "period") .. " $P$ (s)}, ylabel={" ..
      L(lang, "Periodenzunahme", "period derivative") .. " $\\dot P$}, clip mode=individual"
    if m.axis then opts = opts .. "," .. K.stripbraces(tostring(m.axis)) end
    local out = { "\\begin{axis}[" .. opts .. "]" }
    local function line(f, style, labeltxt, at)
      local pts = {}
      for k = 0, 40 do
        local P = 10 ^ (log10(xmin) + k / 40 * (log10(xmax) - log10(xmin)))
        pts[#pts + 1] = "(" .. f3(P) .. "," .. f3(f(P)) .. ")"
      end
      out[#out + 1] = "\\addplot[" .. style .. "] coordinates {" .. table.concat(pts, " ") .. "};"
      if labeltxt then
        local P = at
        local y = f(P)
        if y > ymin and y < ymax then
          out[#out + 1] = "\\node[" .. style .. " label] at (axis cs:" .. f3(P) .. "," .. f3(y) .. ") {" .. labeltxt .. "};"
        end
      end
    end
    if K.bool(m.field, true) then
      for _, B in ipairs(list(m["field lines"] or "1e8,1e10,1e12,1e14")) do
        line(function(P) return (B / 3.2e19) ^ 2 / P end, "astro ppdot field", "$" .. pow10(B, lang) .. "\\,\\mathrm{G}$",
          10 ^ (log10(xmin) + 0.12 * (log10(xmax) - log10(xmin))))
      end
    end
    if K.bool(m.age, true) then
      for _, t in ipairs(list(m["age lines"] or "1e3,1e5,1e7,1e9")) do
        line(function(P) return P / (2 * t * 365.25 * 86400) end, "astro ppdot age",
          "$" .. pow10(t, lang) .. "\\,\\mathrm{" .. L(lang, "a", "yr") .. "}$",
          10 ^ (log10(xmin) + 0.82 * (log10(xmax) - log10(xmin))))
      end
    end
    if K.bool(m.death, true) then
      line(function(P) return 2.82e-17 * P ^ 3 end, "astro ppdot death",
        L(lang, "Todeslinie", "death line"), 6)
    end
    if K.bool(m.pulsars, true) then
      for _, p in ipairs(S.pulsars) do
        out[#out + 1] = "\\fill[astro ppdot pulsar] (axis cs:" .. f3(p[3]) .. "," .. f3(p[4]) ..
          ") circle[radius=1.8pt] node[astro ppdot pulsar label] {" .. L(lang, p[1], p[2]) .. "};"
      end
    end
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Werte
  ---------------------------------------------------------------------------
  A.starvalue = guard(function(reg, name, field, lang)
    field = K.trim(field or "luminosity")
    local s = S.find(name)
    local T, Lum, bv, mv, sp
    if s then T, Lum, bv, mv, sp = s[4], s[5], s[6], s[7], s[3]
    else
      local R = H.registry(reg)
      local o, e = H.buildobj(R, K.trim(name))
      if not o then error(e, 0) end
      T, Lum = o.temperature, o.luminosity and o.luminosity / U.const.Lsun.value
      if not (T and Lum) then error("Objekt '" .. name .. "' braucht Temperatur und Leuchtkraft", 0) end
    end
    if field == "temperature" then return fmtnum(T, 0, lang) .. "\\,K" end
    if field == "luminosity" then
      return "$" .. (Lum >= 0.01 and Lum < 1e4 and fmtnum(Lum, Lum < 1 and 3 or (Lum < 10 and 2 or 0), lang) or pow10(Lum, lang)) ..
        "\\,L_\\odot$"
    end
    if field == "radius" then
      local r = S.radius(Lum, T)
      return "$" .. fmtnum(r, r < 0.1 and 4 or (r < 10 and 2 or 0), lang) .. "\\,R_\\odot$"
    end
    if field == "class" then return sp or S.class(T) end
    if field == "bv" then return "$" .. fmtnum(bv or S.bv_teff(T), 2, lang) .. "$" end
    if field == "mv" then return "$" .. fmtnum(mv or S.mv(Lum, T), 2, lang) .. "$" end
    if field == "bc" then return "$" .. fmtnum(S.bc(T), 2, lang) .. "$" end
    error("Feld '" .. field .. "' unbekannt", 0)
  end)
end
