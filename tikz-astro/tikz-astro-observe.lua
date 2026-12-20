-- tikz-astro-observe.lua -- Bibliothek sky von tikz-astro: Beobachtungsplanung
-- nach dem Vorbild von STARALT (Hoehe ueber die Nacht, Bahn am Himmel,
-- Sichtbarkeit ueber das Jahr, beobachtbare Zeit), Auf- und Untergaenge,
-- Daemmerung. Rechnungen in hhgym-observe.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local K = require('hhgym-base')
local AS = require('hhgym-astro')
local E = require('hhgym-ephem')
local O = require('hhgym-observe')
local floor, abs = math.floor, math.abs
local sin, cos, rad = math.sin, math.cos, math.rad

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
  local function f3(x) return string.format("%.3f", x) end
  local function fmtnum(x, digits, lang)
    local s = string.format("%." .. (digits or 1) .. "f", x)
    if s:match("^%-0%.?0*$") then s = s:sub(2) end
    if lang == "de" then s = s:gsub("%.", "{,}") end
    return s
  end
  local COLORS = { "astro-blue", "astro-vermillion", "astro-green", "astro-purple",
    "astro-orange", "astro-sky", "black" }
  local DASH = { "solid", "dashed", "dash dot", "densely dotted", "loosely dashed",
    "dash dot dot", "solid" }

  -- Ziele: "Vega; M31; moon; M57=18:53:35 +33:01:45; file:liste.txt"
  local function readfile(name)
    local path = kpse and kpse.find_file(name) or name
    local fh = path and io.open(path, "r")
    if not fh then error("Datei '" .. name .. "' nicht gefunden", 0) end
    local out = {}
    for line in fh:lines() do
      line = K.trim(line)
      if line ~= "" and not line:match("^[#%%!]") then
        local nm, rest = line:match("^(%S+)%s+(.+)$")
        if nm then
          -- STARALT: Name RA Dec [Epoche]; nur die ersten sechs Zahlen bzw. zwei Felder
          local toks = {}
          for t in rest:gmatch("%S+") do toks[#toks + 1] = t end
          local c
          if #toks >= 6 then c = table.concat(toks, " ", 1, 6)
          else c = toks[1] .. " " .. (toks[2] or "") end
          if #toks == 3 or #toks == 7 then
            -- letzte Zahl ist die Epoche
            if #toks == 3 then c = toks[1] .. " " .. toks[2] end
          end
          out[#out + 1] = nm .. "=" .. c
        end
      end
    end
    fh:close()
    return out
  end
  local function targets(list, reg)
    local out = {}
    for item in tostring(list):gmatch("[^;]+") do
      item = K.trim(item)
      if item ~= "" then
        local f = item:match("^file:%s*(.+)$")
        if f then
          for _, s in ipairs(readfile(K.trim(f))) do out[#out + 1] = O.target(s, reg) end
        else
          out[#out + 1] = O.target(item, reg)
        end
      end
    end
    if #out == 0 then error("keine Ziele angegeben", 0) end
    return out
  end
  local names = { sun = { "Sonne", "Sun" }, moon = { "Mond", "Moon" }, mercury = { "Merkur", "Mercury" },
    venus = { "Venus", "Venus" }, mars = { "Mars", "Mars" }, jupiter = { "Jupiter", "Jupiter" },
    saturn = { "Saturn", "Saturn" }, uranus = { "Uranus", "Uranus" }, neptune = { "Neptun", "Neptune" },
    pluto = { "Pluto", "Pluto" } }
  local function tname(tg, lang)
    if tg.kind == "body" and names[tg.key] then return L(lang, names[tg.key][1], names[tg.key][2]) end
    return tg.name
  end
  local function siteof(m, reg, def)
    local s = O.site(m.site or def, reg)
    if m.tz then s.tz = K.eval(m.tz) or 0 end
    return s
  end
  -- Uhrzeit (jd) als Zeichenkette in UT oder Zonenzeit
  local function clock(jd, tz, suffix)
    if not jd then return "--" end
    local t = (jd + 0.5 + tz / 24 + 0.5 / 1440) % 1 * 24
    local s = string.format("%02d:%02d", floor(t), floor((t % 1) * 60))
    if suffix and tz == 0 then s = s .. "\\,UT" end
    return s
  end
  local function tzlabel(tz, lang)
    if tz == 0 then return "UT" end
    local s = (tz > 0 and "+" or "-") .. fmtnum(abs(tz), abs(tz) % 1 == 0 and 0 or 1, lang)
    return L(lang, "Zonenzeit (UT" .. s .. ")", "zone time (UT" .. s .. ")")
  end
  local function datelabel(jd, lang)
    local y, mo, d = AS.caldate(jd)
    if lang == "de" then return string.format("%d.\\,%d.\\,%d", floor(d), mo, y) end
    return string.format("%04d-%02d-%02d", y, mo, floor(d))
  end
  local function nightof(jd, site) return O.night(jd, site) end

  ---------------------------------------------------------------------------
  -- Werte
  ---------------------------------------------------------------------------
  A.riseset = guard(function(reg, date, target, field, defsite, lang)
    local site = O.site(defsite, reg)
    local tg = O.target(target, reg)
    local r = O.riseset(tg, A.jdof(date), site)
    field = K.trim(field or "rise")
    if field == "altitude" then return r.altitude and (fmtnum(r.altitude, 1, lang) .. "\\textdegree") or "--" end
    if field == "azrise" or field == "azset" then
      local v = r[field]; return v and (fmtnum(v, 0, lang) .. "\\textdegree") or "--"
    end
    if (field == "rise" or field == "set") and not r[field] then
      if r.always == true then return L(lang, "zirkumpolar", "circumpolar") end
      if r.always == false then return L(lang, "geht nicht auf", "does not rise") end
    end
    return clock(r[field], site.tz, true)
  end)
  A.twilight = guard(function(reg, date, field, defsite, lang)
    local site = O.site(defsite, reg)
    local n = O.night(A.jdof(date), site)
    field = K.trim(field or "sunset")
    if field == "night" or field == "dark" then
      local a, b = n["astronomical dusk"], n["astronomical dawn"]
      if field == "night" then a, b = n.sunset, n.sunrise end
      if not a or not b then return "--" end
      local h = (b - a) * 24
      return string.format("%d:%02d\\,h", floor(h), floor((h % 1) * 60 + 0.5))
    end
    return clock(n[field], site.tz, true)
  end)
  A.altaz = guard(function(reg, date, target, field, defsite, lang)
    local site = O.site(defsite, reg)
    local tg = O.target(target, reg)
    local alt, az = O.altaz(tg, A.jdof(date), site)
    field = K.trim(field or "altitude")
    if field == "azimuth" then return fmtnum(az, 1, lang) .. "\\textdegree" end
    if field == "airmass" then local x = O.airmass(alt); return x and fmtnum(x, 2, lang) or "--" end
    return fmtnum(alt, 1, lang) .. "\\textdegree"
  end)

  ---------------------------------------------------------------------------
  -- Hoehe ueber die Nacht (STARALT)
  ---------------------------------------------------------------------------
  A.staralt = guard(function(reg, date, list, spec, defsite, lang)
    local m = K.parse(spec).map
    local site = siteof(m, reg, defsite)
    local tz = site.tz
    local jd = A.jdof(date)
    local n = nightof(jd, site)
    local tgs = targets(list, reg)
    local t0 = n.sunset and (n.sunset - 1 / 24) or n.start
    local t1 = n.sunrise and (n.sunrise + 1 / 24) or n.stop
    if n.sunrise and n.sunset and n.sunrise < n.sunset then t0, t1 = n.start, n.stop end
    local d0 = floor(t0 + 0.5) - 0.5
    local function X(t) return (t - d0) * 24 + tz end
    local W = m.width or "12cm"
    local Hh = m.height or "7cm"
    local step = (K.eval(m.step or "5") or 5) / 1440
    local out = {}
    -- Achsenstriche: volle Stunden, Beschriftung modulo 24
    local xa, xb = X(t0), X(t1)
    local ticks, labs = {}, {}
    local every = (xb - xa) > 16 and 2 or 1
    for h = math.ceil(xa), floor(xb) do
      if h % every == 0 then ticks[#ticks + 1] = h; labs[#labs + 1] = tostring(h % 24) end
    end
    local title = ""
    if K.bool(m.title, true) then
      title = ", title={" .. (site.name ~= "" and site.name .. ", " or "") .. datelabel(n.start, lang) .. "}"
    end
    local axisopts = "astro axis, width=" .. W .. ", height=" .. Hh .. ", xmin=" .. f3(xa) .. ", xmax=" .. f3(xb) ..
      ", ymin=0, ymax=90, ytick={0,10,...,90}, xtick={" .. table.concat(ticks, ",") .. "}, xticklabels={" ..
      table.concat(labs, ",") .. "}, xlabel={" .. tzlabel(tz, lang) .. "}, ylabel={" ..
      L(lang, "Höhe", "Altitude") .. " (\\textdegree)}, axis on top, unbounded coords=jump, clip=true" .. title
    local airm = K.bool(m.airmass, true)
    if airm then axisopts = axisopts .. ", axis y line*=left" end
    if K.bool(m.legend, true) then
      axisopts = axisopts .. ", legend style={font=\\scriptsize, at={(1,1)}, anchor=north west, xshift=" .. (airm and "1.7cm" or "0.2cm") .. "}"
    end
    if m.axis then axisopts = axisopts .. "," .. K.stripbraces(tostring(m.axis)) end
    out[#out + 1] = "\\begin{axis}[" .. axisopts .. "]"
    -- Daemmerung
    if K.bool(m.twilight, true) then
      local function band(a, b, style)
        if a and b and b > a then
          out[#out + 1] = "\\fill[" .. style .. "] (axis cs:" .. f3(X(a)) .. ",0) rectangle (axis cs:" .. f3(X(b)) .. ",90);"
        end
      end
      band(t0, n.sunset, "astro day")
      band(n.sunset, n["civil dusk"], "astro civil twilight")
      band(n["civil dusk"], n["nautical dusk"], "astro nautical twilight")
      band(n["nautical dusk"], n["astronomical dusk"], "astro astronomical twilight")
      band(n["astronomical dawn"], n["nautical dawn"], "astro astronomical twilight")
      band(n["nautical dawn"], n["civil dawn"], "astro nautical twilight")
      band(n["civil dawn"], n.sunrise, "astro civil twilight")
      band(n.sunrise, t1, "astro day")
      if not n.sunset and not n.sunrise and O.sunalt(n.midnight, site) > 0 then band(t0, t1, "astro day") end
    end
    local lim = K.eval(m.limit or "")
    if lim then
      out[#out + 1] = "\\draw[astro altitude limit] (axis cs:" .. f3(xa) .. "," .. lim .. ") -- (axis cs:" .. f3(xb) .. "," .. lim .. ");"
    end
    if K.bool(m.midnight, false) then
      out[#out + 1] = "\\draw[astro midnight] (axis cs:" .. f3(X(n.midnight)) .. ",0) -- (axis cs:" .. f3(X(n.midnight)) .. ",90);"
    end
    local moon = { kind = "body", key = "moon" }
    local function curve(tg, style, legend)
      local pts = {}
      local best, bx = -90, nil
      local t = t0
      while t <= t1 + 1e-9 do
        local alt = O.altaz(tg, t, site)
        if alt >= 0 then pts[#pts + 1] = "(" .. f3(X(t)) .. "," .. f3(alt) .. ")"
        else pts[#pts + 1] = "(" .. f3(X(t)) .. ",nan)" end
        if alt > best then best, bx = alt, X(t) end
        t = t + step
      end
      out[#out + 1] = "\\addplot[" .. style .. "] coordinates {" .. table.concat(pts, " ") .. "};"
      if legend then out[#out + 1] = "\\addlegendentry{" .. legend .. "}"
      else out[#out + 1] = "" end
      return best, bx
    end
    local showlegend = K.bool(m.legend, true)
    local showlabels = K.bool(m.labels, not showlegend)
    local midm = n.midnight
    for i, tg in ipairs(tgs) do
      local c = COLORS[(i - 1) % #COLORS + 1]
      local d = DASH[(i - 1) % #DASH + 1]
      local leg
      if showlegend then
        leg = tname(tg, lang)
        if not (tg.kind == "body" and tg.key == "moon") and K.bool(m["moon distance"], true) then
          leg = leg .. " (" .. fmtnum(O.separation(tg, moon, midm, site), 0, lang) .. "\\textdegree)"
        end
      end
      local best, bx = curve(tg, "astro target, draw=" .. c .. ", " .. d .. (showlegend and "" or ", forget plot"), leg)
      if showlabels and best > 0 then
        out[#out + 1] = "\\node[astro target label, text=" .. c .. "] at (axis cs:" .. f3(bx) .. "," .. f3(best) .. ") {" .. tname(tg, lang) .. "};"
      end
    end
    if K.bool(m.moon, true) then
      local _, illum = E.moonphase(midm)
      local leg = L(lang, "Mond", "Moon") .. " (" .. fmtnum(illum * 100, 0, lang) .. "\\,\\%)"
      curve(moon, "astro moon curve" .. (showlegend and "" or ", forget plot"), showlegend and leg or nil)
    end
    out[#out + 1] = "\\end{axis}"
    if airm then
      local xs = { 1.0, 1.1, 1.2, 1.3, 1.5, 2.0, 3.0 }
      local pos, labsx = {}, {}
      for _, x in ipairs(xs) do
        local a = x == 1.0 and 90 or O.altforairmass(x)
        pos[#pos + 1] = f3(a); labsx[#labsx + 1] = fmtnum(x, 1, lang)
      end
      local o2 = "astro axis, width=" .. W .. ", height=" .. Hh .. ", xmin=" .. f3(xa) .. ", xmax=" .. f3(xb) ..
        ", ymin=0, ymax=90, axis x line=none, axis y line*=right, ytick pos=right, yticklabel pos=right, ytick={" .. table.concat(pos, ",") ..
        "}, yticklabels={" .. table.concat(labsx, ",") .. "}, ylabel={" .. L(lang, "Luftmasse", "Airmass") .. "}" .. title:gsub("title=%b{}", "title={\\phantom{x}}")
      if m.axis then o2 = o2 .. "," .. K.stripbraces(tostring(m.axis)) end
      out[#out + 1] = "\\begin{axis}[" .. o2 .. "]\\addplot[draw=none] coordinates {(" .. f3(xa) .. ",0)};\\end{axis}"
    end
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Bahn am Himmel (STARALT: Startrack), Polardiagramm Hoehe/Azimut
  ---------------------------------------------------------------------------
  A.startrack = guard(function(reg, date, list, spec, defsite, lang)
    local m = K.parse(spec).map
    local site = siteof(m, reg, defsite)
    local tz = site.tz
    local jd = A.jdof(date)
    local n = nightof(jd, site)
    local tgs = targets(list, reg)
    local R = K.eval(m.radius or "3") or 3
    local during = K.trim(tostring(m.during or "night"))
    local t0, t1 = n.sunset or n.start, n.sunrise or n.stop
    if during == "astronomical" or during == "dark" then
      t0, t1 = n["astronomical dusk"] or t0, n["astronomical dawn"] or t1
    elseif during == "all" or during == "day" then t0, t1 = n.start, n.stop end
    local east = K.trim(tostring(m.view or "sky")) == "map" and 1 or -1
    local function P(alt, az)
      local r = R * (90 - alt) / 90
      return r * math.sin(rad(az)) * (east > 0 and 1 or -1), r * math.cos(rad(az))
    end
    local function pt(x, y) return "(" .. f3(x) .. "," .. f3(y) .. ")" end
    local out = {}
    out[#out + 1] = "\\fill[astro track sky] (0,0) circle[radius=" .. f3(R) .. "];"
    for _, a in ipairs({ 30, 60 }) do
      out[#out + 1] = "\\draw[astro track grid] (0,0) circle[radius=" .. f3(R * (90 - a) / 90) .. "];"
      out[#out + 1] = "\\node[astro track grid label] at " .. pt(0, R * (90 - a) / 90) .. " {" .. a .. "\\textdegree};"
    end
    for az = 0, 315, 45 do
      local x, y = P(0, az)
      out[#out + 1] = "\\draw[astro track grid] (0,0) -- " .. pt(x, y) .. ";"
    end
    local lim = K.eval(m.limit or "")
    if lim then out[#out + 1] = "\\draw[astro altitude limit] (0,0) circle[radius=" .. f3(R * (90 - lim) / 90) .. "];" end
    out[#out + 1] = "\\draw[astro track horizon] (0,0) circle[radius=" .. f3(R) .. "];"
    local card = { { 0, "N" }, { 90, L(lang, "O", "E") }, { 180, "S" }, { 270, "W" } }
    for _, c in ipairs(card) do
      local x, y = P(-8, c[1])
      out[#out + 1] = "\\node[astro track compass] at " .. pt(x, y) .. " {" .. c[2] .. "};"
    end
    local step = 1 / 288
    local hstep = floor(K.eval(m["hour step"] or "2") or 2)
    local function track(tg, style, labelit, color)
      local seg, segs = {}, {}
      local t = t0
      while t <= t1 + 1e-9 do
        local alt, az = O.altaz(tg, t, site)
        if alt >= 0 then seg[#seg + 1] = pt(P(alt, az))
        elseif #seg > 0 then segs[#segs + 1] = seg; seg = {} end
        t = t + step
      end
      if #seg > 0 then segs[#segs + 1] = seg end
      for _, s in ipairs(segs) do
        if #s > 1 then out[#out + 1] = "\\draw[" .. style .. "] " .. table.concat(s, " -- ") .. ";" end
      end
      -- Stundenmarken
      if K.bool(m.hours, true) then
        local h = math.ceil(((t0 - 0.5) % 1) * 24 + tz)
        local th = floor(t0 + 0.5) - 0.5 + (h - tz) / 24
        while th <= t1 do
          if th >= t0 then
            local alt, az = O.altaz(tg, th, site)
            if alt >= 0 then
              out[#out + 1] = "\\fill[" .. color .. "] " .. pt(P(alt, az)) .. " circle[radius=1.1pt];"
              if (h % 24) % hstep == 0 then
                out[#out + 1] = "\\node[astro track hour, text=" .. color .. "] at " .. pt(P(alt, az)) .. " {" .. (h % 24) .. "};"
              end
            end
          end
          h = h + 1; th = th + 1 / 24
        end
      end
      if labelit then
        local best, ba, bz = -90
        t = t0
        while t <= t1 do local alt, az = O.altaz(tg, t, site); if alt > best then best, ba, bz = alt, alt, az end; t = t + 1 / 96 end
        if best > 0 then
          out[#out + 1] = "\\node[astro target label, text=" .. color .. "] at " .. pt(P(ba, bz)) .. " {" .. tname(tg, lang) .. "};"
        end
      end
    end
    for i, tg in ipairs(tgs) do
      local c = COLORS[(i - 1) % #COLORS + 1]
      track(tg, "astro track, draw=" .. c, K.bool(m.labels, true), c)
    end
    if K.bool(m.moon, false) then track({ kind = "body", key = "moon" }, "astro moon curve", K.bool(m.labels, true), "gray") end
    if K.bool(m.title, true) then
      out[#out + 1] = "\\node[astro track title] at " .. pt(0, R + 0.75) .. " {" ..
        (site.name ~= "" and site.name .. ", " or "") .. datelabel(n.start, lang) .. "};"
    end
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Ueber das Jahr: Hoehe um Mitternacht (Starobs) und beobachtbare Zeit
  ---------------------------------------------------------------------------
  local MONTHS = { de = { "Jan", "Feb", "Mär", "Apr", "Mai", "Jun", "Jul", "Aug", "Sep", "Okt", "Nov", "Dez" },
    en = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" } }
  local function yearaxis(year, lang)
    local pos, lab = {}, {}
    local ml = MONTHS[lang] or MONTHS.en
    for mo = 1, 12 do
      pos[#pos + 1] = f3(AS.jd(year, mo, 1) - AS.jd(year, 1, 1))
      lab[#lab + 1] = ml[mo]
    end
    return "xtick={" .. table.concat(pos, ",") .. "}, xticklabels={" .. table.concat(lab, ",") ..
      "}, x tick label style={anchor=north west, font=\\scriptsize}, xmin=0, xmax=" ..
      f3(AS.jd(year + 1, 1, 1) - AS.jd(year, 1, 1)) .. ", xmajorgrids"
  end
  local function yearplot(kind, reg, yearstr, list, spec, defsite, lang)
    local m = K.parse(spec).map
    local site = siteof(m, reg, defsite)
    local year = tonumber(K.trim(tostring(yearstr)):match("^(%-?%d+)")) or 2027
    local tgs = targets(list, reg)
    local W = m.width or "12cm"
    local Hh = m.height or "6.5cm"
    local step = K.eval(m.step or (kind == "obs" and "3" or "4")) or 3
    local j0 = AS.jd(year, 1, 1)
    local j1 = AS.jd(year + 1, 1, 1)
    local lim = K.eval(m.limit or "30") or 30
    local sunlim = K.eval(m.sun or "-18") or -18
    local at = K.trim(tostring(m.at or "midnight"))
    local yl, ymax
    if kind == "obs" then
      yl = L(lang, "Höhe", "Altitude") .. " (\\textdegree)" .. (at == "midnight" and L(lang, " um Mitternacht", " at midnight") or "")
      ymax = 90
    else
      yl = L(lang, "Beobachtbare Zeit (h)", "Observable time (h)")
      ymax = 14
    end
    ymax = K.eval(m.ymax or "") or ymax
    local opts = "astro axis, width=" .. W .. ", height=" .. Hh .. ", " .. yearaxis(year, lang) ..
      ", ymin=0, ymax=" .. ymax .. ", ylabel={" .. yl .. "}, unbounded coords=jump, ymajorgrids"
    if K.bool(m.title, true) then
      opts = opts .. ", title={" .. (site.name ~= "" and site.name .. ", " or "") .. year ..
        (kind == "obs" and "" or (", h > " .. lim .. "\\textdegree, " .. L(lang, "Sonne", "Sun") .. " < " .. sunlim .. "\\textdegree")) .. "}"
    end
    if K.bool(m.legend, true) then opts = opts .. ", legend pos=outer north east, legend style={font=\\scriptsize}" end
    if m.axis then opts = opts .. "," .. K.stripbraces(tostring(m.axis)) end
    local out = { "\\begin{axis}[" .. opts .. "]" }
    if kind ~= "obs" and K.bool(m.night, true) then
      local pts = {}
      local t = j0
      while t < j1 do
        local n = O.night(t, site)
        local a, b = n["astronomical dusk"], n["astronomical dawn"]
        if sunlim > -18 then
          -- Grenze aus der Option: eigene Suche
          local f = function(x) return O.sunalt(x, site) end
          local cr = O.crossings(f, n.start, n.stop, sunlim, 1 / 48)
          a, b = nil, nil
          for _, c in ipairs(cr) do if c.up then b = b or c.jd else a = a or c.jd end end
        end
        local h = (a and b and b > a) and (b - a) * 24 or 0
        pts[#pts + 1] = "(" .. f3(t - j0) .. "," .. f3(h) .. ")"
        t = t + step
      end
      out[#out + 1] = "\\addplot[astro dark time] coordinates {" .. table.concat(pts, " ") .. "};"
      out[#out + 1] = K.bool(m.legend, true) and ("\\addlegendentry{" .. L(lang, "dunkle Nacht", "dark night") .. "}") or ""
    end
    for i, tg in ipairs(tgs) do
      local c = COLORS[(i - 1) % #COLORS + 1]
      local d = DASH[(i - 1) % #DASH + 1]
      local pts = {}
      local t = j0
      while t < j1 do
        local n = O.night(t, site)
        local v
        if kind == "obs" then
          if at == "max" then
            local a, b = n["astronomical dusk"] or n.sunset, n["astronomical dawn"] or n.sunrise
            v = nil
            if a and b then
              local best = -90
              for s = a, b, 1 / 96 do local alt = O.altaz(tg, s, site); if alt > best then best = alt end end
              v = best
            end
          else
            v = O.altaz(tg, n.midnight, site)
          end
          if v and v < 0 then v = nil end
        else
          v = O.observable(tg, t, site, lim, sunlim, 1 / 96)
        end
        pts[#pts + 1] = "(" .. f3(t - j0) .. "," .. (v and f3(v) or "nan") .. ")"
        t = t + step
      end
      out[#out + 1] = "\\addplot[astro target, draw=" .. c .. ", " .. d .. "] coordinates {" .. table.concat(pts, " ") .. "};"
      out[#out + 1] = K.bool(m.legend, true) and ("\\addlegendentry{" .. tname(tg, lang) .. "}") or ""
    end
    out[#out + 1] = "\\end{axis}"
    return table.concat(out, "\n")
  end
  A.starobs = guard(function(reg, year, list, spec, defsite, lang) return yearplot("obs", reg, year, list, spec, defsite, lang) end)
  A.observable = guard(function(reg, year, list, spec, defsite, lang) return yearplot("time", reg, year, list, spec, defsite, lang) end)
end
