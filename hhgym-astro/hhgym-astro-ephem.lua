-- hhgym-astro-ephem.lua -- Mond, Finsternisse, Ereignisse, Planetenmonde und
-- didaktische Szenen fuer die Bibliothek solarsystem von hhgym-astro
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Erweitert die Tabelle A von hhgym-astro.lua. Rechnung in hhgym-base-ephem und
-- hhgym-base-astro; hier nur Auswahl, Formatierung und TikZ-Code.
local K = require('hhgym-base')
local AS = require('hhgym-base-astro')
local E = require('hhgym-base-ephem')
local Pl = require('hhgym-base-place')

local sin, cos, sqrt, abs, floor, pi = math.sin, math.cos, math.sqrt, math.abs, math.floor, math.pi
local rad, deg = math.rad, math.deg
local function sd(x) return sin(rad(x)) end
local function cd(x) return cos(rad(x)) end

return function(A, H)
  local err = H.err
  local function f4(x) return string.format("%.4f", x) end
  local function pt(x, y) return "(" .. f4(x) .. "," .. f4(y) .. ")" end
  local function guard(f)
    return function(...)
      local ok, r = pcall(f, ...)
      if ok then return r end
      return err(tostring(r))
    end
  end
  local function L(lang, de, en) return lang == "de" and de or en end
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
  -- Datum "JJJJ-MM-TT[ hh:mm]" oder "JJJJ-MM-TTThh:mm" -> JD (UT); Vorgabe 0 Uhr
  local function jdof(s, h0)
    s = K.trim(tostring(s or ""))
    if s == "" then error("Datum fehlt", 0) end
    if s:match("^[%d%.]+$") and tonumber(s) > 100000 then return tonumber(s) end
    local d, t = s:match("^(%-?%d+%-%d+%-%d+)[%sT]*(.*)$")
    if not d then error("Datum '" .. s .. "' nicht im Format JJJJ-MM-TT", 0) end
    return AS.parsejd(d, t, h0 or 0)
  end
  A.jdof = jdof
  local function datestr(jd, lang, fmt)
    jd = jd + 0.5 / 1440                     -- auf Minuten runden
    local y, m, d = AS.caldate(jd)
    local day = floor(d)
    local fr = (jd + 0.5) % 1
    local hh, mm = floor(fr * 24), floor((fr * 24 % 1) * 60)
    local ds = lang == "de" and string.format("%d.\\,%d.\\,%d", day, m, y)
                             or string.format("%04d-%02d-%02d", y, m, day)
    if fmt == "iso" then return string.format("%04d-%02d-%02d", y, m, day) end
    if fmt == "date" then return ds end
    if fmt == "time" then return string.format("%02d:%02d\\,UT", hh, mm) end
    return ds .. string.format(", %02d:%02d\\,UT", hh, mm)
  end
  A.datestr = datestr
  local function fmtnum(x, digits, lang)
    local s = string.format("%." .. (digits or 1) .. "f", x)
    if s:match("^%-0%.?0*$") then s = s:sub(2) end
    if lang == "de" then s = s:gsub("%.", "{,}") end
    return s
  end
  local function labelmode(v)
    v = K.trim(tostring(v or "true"))
    if v == "solution" or v == "solutions" then return "solution" end
    return K.bool(v, true) and "true" or "false"
  end
  -- Beschriftung: "solution" -> nur mit \hhgymset{solutions=true}
  local function lab(mode, text)
    if mode == "false" then return "" end
    if mode == "solution" then return "\\hhgymIfSolutions{" .. text .. "}{}" end
    return text
  end

  ---------------------------------------------------------------------------
  -- Namen
  ---------------------------------------------------------------------------
  local names = {
    moon = { "Mond", "Moon" }, sun = { "Sonne", "Sun" }, earth = { "Erde", "Earth" },
    mercury = { "Merkur", "Mercury" }, venus = { "Venus", "Venus" }, mars = { "Mars", "Mars" },
    jupiter = { "Jupiter", "Jupiter" }, saturn = { "Saturn", "Saturn" }, uranus = { "Uranus", "Uranus" },
    neptune = { "Neptun", "Neptune" }, pluto = { "Pluto", "Pluto" },
    io = { "Io", "Io" }, europa = { "Europa", "Europa" }, ganymede = { "Ganymed", "Ganymede" },
    callisto = { "Kallisto", "Callisto" }, mimas = { "Mimas", "Mimas" },
    enceladus = { "Enceladus", "Enceladus" }, tethys = { "Tethys", "Tethys" }, dione = { "Dione", "Dione" },
    rhea = { "Rhea", "Rhea" }, titan = { "Titan", "Titan" }, iapetus = { "Iapetus", "Iapetus" },
    ceres = { "Ceres", "Ceres" }, pallas = { "Pallas", "Pallas" }, vesta = { "Vesta", "Vesta" },
    eros = { "Eros", "Eros" }, eris = { "Eris", "Eris" }, haumea = { "Haumea", "Haumea" },
    makemake = { "Makemake", "Makemake" }, halley = { "Halley", "Halley" }, encke = { "Encke", "Encke" },
    churyumov = { "Tschurjumow-Gerassimenko", "Churyumov-Gerasimenko" }, halebopp = { "Hale-Bopp", "Hale-Bopp" },
  }
  local alias = {
    merkur = "mercury", erde = "earth", jupiter = "jupiter", neptun = "neptune", mond = "moon",
    sonne = "sun", ganymed = "ganymede", kallisto = "callisto", ["67p"] = "churyumov",
    ["1p"] = "halley", ["2p"] = "encke", ["hale-bopp"] = "halebopp", ["c/1995 o1"] = "halebopp",
    tschurjumow = "churyumov",
  }
  local function bodykey(s)
    s = K.trim(tostring(s)):lower()
    return alias[s] or s
  end
  local function bodyname(k, lang)
    local n = names[k]
    if n then return lang == "de" and n[1] or n[2] end
    return k:sub(1, 1):upper() .. k:sub(2)
  end

  ---------------------------------------------------------------------------
  -- Mond: Werte
  ---------------------------------------------------------------------------
  local phasenames = {
    new = { "Neumond", "new moon" }, first = { "erstes Viertel", "first quarter" },
    full = { "Vollmond", "full moon" }, last = { "letztes Viertel", "last quarter" },
  }
  local function phasename(el, lang)
    local idx = floor(((el + 22.5) % 360) / 45)
    local de = { "Neumond", "zunehmende Sichel", "erstes Viertel", "zunehmender Mond",
                 "Vollmond", "abnehmender Mond", "letztes Viertel", "abnehmende Sichel" }
    local en = { "new moon", "waxing crescent", "first quarter", "waxing gibbous",
                 "full moon", "waning gibbous", "last quarter", "waning crescent" }
    return lang == "de" and de[idx + 1] or en[idx + 1]
  end
  A.moonvalue = guard(function(date, what, raw, lang, opts)
    local jd = jdof(date)
    local m = K.parse(opts or "").map
    local digits = tonumber(m.digits)
    what = K.trim(what)
    local lm, bm, rm = E.moon(jd)
    local el, k = E.moonphase(jd)
    local v, unit, dig
    if what == "longitude" then v, unit, dig = lm, "\\degree", 2
    elseif what == "latitude" then v, unit, dig = bm, "\\degree", 2
    elseif what == "distance" then v, unit, dig = rm, "\\kilo\\metre", 0
    elseif what == "elongation" then v, unit, dig = el, "\\degree", 1
    elseif what == "illumination" or what == "phase" then
      if raw then return string.format("%.6f", k) end
      v, unit, dig = 100 * k, "\\percent", 0
    elseif what == "age" then
      local ph = E.moonphases(jd - 31, jd, { new = true })
      if #ph == 0 then error("kein Neumond gefunden", 0) end
      v, unit, dig = jd - ph[#ph].jd, "d", 1
    elseif what == "name" then return phasename(el, lang)
    elseif what == "diameter" then v, unit, dig = 2 * deg(math.asin(1737.4 / rm)) * 60, "\\arcminute", 1
    else error("unbekannte Groesse '" .. what .. "' (longitude, latitude, distance, elongation, illumination, age, name, diameter)", 0) end
    if raw then return string.format("%.6f", v) end
    return "\\astroQty{" .. fmtnum(v, digits or dig, "en") .. "}{" .. unit .. "}"
  end)

  -- naechste Phase nach einem Datum: \astroNextMoonPhase{full}{2026-12-19}
  A.nextphase = guard(function(kind, date, lang, fmt)
    kind = K.trim(kind)
    local map = { new = "new", neumond = "new", first = "first", full = "full", vollmond = "full", last = "last" }
    local kk = map[kind:lower()]
    if not kk then error("Phase '" .. kind .. "' unbekannt (new, first, full, last)", 0) end
    local jd = jdof(date)
    local ph = E.moonphases(jd, jd + 31, { [kk] = true })
    return datestr(ph[1].jd, lang, K.trim(fmt or ""))
  end)

  ---------------------------------------------------------------------------
  -- Mondscheibe mit Phase
  ---------------------------------------------------------------------------
  -- Elongation el (0 Neumond, 90 erstes Viertel, 180 Vollmond): beleuchteter Teil
  local function litpath(cx, cy, r, el, rot, n)
    n = n or 48
    el = el % 360
    local s = el <= 180 and 1 or -1
    local e = el <= 180 and el or 360 - el
    local cr, sr = cd(rot), sd(rot)
    local function P(x, y) return pt(cx + x * cr - y * sr, cy + x * sr + y * cr) end
    local t = {}
    for i = 0, n do
      local a = -90 + 180 * i / n
      t[#t + 1] = P(s * r * cd(a), r * sd(a))
    end
    for i = n, 0, -1 do
      local b = -90 + 180 * i / n
      t[#t + 1] = P(s * r * cd(b) * cd(e), r * sd(b))
    end
    return table.concat(t, " -- ") .. " -- cycle"
  end
  local known_moon = { at = 1, radius = 1, rotate = 1, hemisphere = 1, elongation = 1, phase = 1,
    label = 1, pos = 1, dist = 1, name = 1, earthshine = 1, date = 1 }
  local function moondisk(m, el, rest)
    local x, y = 0, 0
    if m.at then
      local a, b = tostring(m.at):match("^%s*%(?%s*([^,]+),([^%)]+)%)?%s*$")
      x, y = K.eval(a) or 0, K.eval(b) or 0
    end
    local r = K.eval(m.radius or "0.5") or 0.5
    local rot = K.eval(m.rotate or "0") or 0
    if K.trim(tostring(m.hemisphere or "north")) == "south" then rot = rot + 180 end
    local out = {}
    local dark = K.bool(m.earthshine, false) and "astro moon earthshine" or "astro moon dark"
    out[#out + 1] = "\\fill" .. opt(dark, "") .. " " .. pt(x, y) .. " circle[radius=" .. f4(r) .. "];"
    local k = (1 - cd(el)) / 2
    if k > 0.002 then
      out[#out + 1] = "\\fill" .. opt("astro moon lit", rest) .. " " .. litpath(x, y, r, el, rot) .. ";"
    end
    out[#out + 1] = "\\draw[astro moon limb] " .. pt(x, y) .. " circle[radius=" .. f4(r) .. "];"
    if m.name then
      out[#out + 1] = "\\coordinate (" .. K.trim(m.name) .. ") at " .. pt(x, y) .. ";"
    end
    if m.label then
      out[#out + 1] = "\\node[astro moon label, " .. Pl.options(m.pos, m.dist, nil, nil, m.label, "below", f4(r)) ..
        "] at " .. pt(x, y) .. " {" .. m.label .. "};"
    end
    return table.concat(out, "\n")
  end
  -- \astromoon[opts]{date}: Datum oder leer mit elongation= / phase=
  A.moondraw = guard(function(date, spec, lang)
    local Os = K.parse(spec)
    local m = Os.map
    local el
    if m.elongation then el = K.eval(m.elongation) or 0
    elseif m.phase then
      -- Anteil 0..1, zunehmend; mit Vorzeichen -: abnehmend
      local k = K.eval(m.phase) or 0
      local e = deg(math.acos(1 - 2 * math.min(1, abs(k))))
      el = k >= 0 and e or 360 - e
    else
      el = E.moonphase(jdof(date, 0))
    end
    return moondisk(m, el, tikzrest(Os, known_moon))
  end)

  -- Phasentabelle: Zeilen "Datum & Uhrzeit & Phase \\"
  A.phaserows = guard(function(d0, d1, spec, lang)
    local m = K.parse(spec).map
    local only
    if m.only then
      only = {}
      for w in tostring(m.only):gmatch("[^%s/]+") do only[K.trim(w)] = true end
    end
    local icons = K.bool(m.icons, true)
    local r = K.eval(m["icon size"] or "0.18") or 0.18
    local list = E.moonphases(jdof(d0), jdof(d1), only)
    local rows = {}
    local el0 = { new = 0, first = 90, full = 180, last = 270 }
    for _, p in ipairs(list) do
      local icon = ""
      if icons then
        icon = "\\tikz[baseline=-0.6ex]{" .. moondisk({ radius = tostring(r) }, el0[p.kind], "") .. "} "
      end
      rows[#rows + 1] = datestr(p.jd, lang, "date") .. " & " .. datestr(p.jd, lang, "time") .. " & " ..
        icon .. (lang == "de" and phasenames[p.kind][1] or phasenames[p.kind][2]) .. "\\\\"
    end
    return table.concat(rows, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Finsternisse
  ---------------------------------------------------------------------------
  local etypes = {
    total = { "total", "total" }, partial = { "partiell", "partial" },
    annular = { "ringförmig", "annular" }, hybrid = { "hybrid", "hybrid" },
    penumbral = { "Halbschatten", "penumbral" },
  }
  local function ename(ev, lang)
    if lang == "de" then
      local k = ev.kind == "solar" and "Sonnenfinsternis" or "Mondfinsternis"
      if ev.type == "penumbral" then return "Halbschatten-Mondfinsternis" end
      if ev.type == "annular" then return "ringförmige Sonnenfinsternis" end
      if ev.type == "hybrid" then return "hybride Sonnenfinsternis" end
      return (ev.type == "total" and "totale " or "partielle ") .. k
    end
    return etypes[ev.type][2] .. (ev.kind == "solar" and " solar eclipse" or " lunar eclipse")
  end
  A.eclipserows = guard(function(d0, d1, which, spec, lang)
    which = K.trim(which or "")
    if which == "" or which == "all" or which == "both" then which = nil end
    local m = K.parse(spec).map
    local mag = K.bool(m.magnitude, true)
    local rows = {}
    for _, ev in ipairs(E.eclipses(jdof(d0), jdof(d1), which)) do
      rows[#rows + 1] = datestr(ev.jd, lang, "date") .. " & " .. datestr(ev.jd, lang, "time") ..
        " & " .. ename(ev, lang) .. (mag and (" & " .. fmtnum(ev.magnitude, 2, lang)) or "") .. "\\\\"
    end
    return table.concat(rows, "\n")
  end)
  A.nexteclipse = guard(function(which, date, field, lang)
    which = K.trim(which)
    if which ~= "solar" and which ~= "lunar" then which = nil end
    local jd = jdof(date)
    local list = E.eclipses(jd, jd + 400, which)
    if #list == 0 then error("keine Finsternis gefunden", 0) end
    local ev = list[1]
    field = K.trim(field or "date")
    if field == "type" then return ename(ev, lang)
    elseif field == "magnitude" then return fmtnum(ev.magnitude, 2, lang)
    elseif field == "jd" then return string.format("%.5f", ev.jd)
    elseif field == "time" then return datestr(ev.jd, lang, "time")
    elseif field == "datetime" then return datestr(ev.jd, lang)
    elseif field == "iso" then return datestr(ev.jd, lang, "iso") end
    return datestr(ev.jd, lang, "date")
  end)

  ---------------------------------------------------------------------------
  -- Animation ueber eine Datumsfolge (Paket animate)
  ---------------------------------------------------------------------------
  local function stepdays(v)
    v = K.trim(tostring(v or "1"))
    local x, u = v:match("^([%-%d%.]+)%s*(%a*)$")
    x = tonumber(x) or 1
    if u == "h" then return x / 24 elseif u == "min" then return x / 1440
    elseif u == "y" or u == "a" then return x * 365.25 end
    return x
  end
  local function isotime(jd)
    jd = jd + 0.5 / 1440
    local y, mo, d = AS.caldate(jd)
    local fr = (jd + 0.5) % 1
    return string.format("%04d-%02d-%02d %02d:%02d", y, mo, floor(d), floor(fr * 24), floor((fr * 24 % 1) * 60))
  end
  A.animate = guard(function(date, code, spec)
    local m = K.parse(spec).map
    local jd0 = jdof(date)
    local n = floor(K.eval(m.frames or "12") or 12)
    local st = stepdays(m.step)
    local fps = K.trim(tostring(m.fps or "4"))
    local ao = K.stripbraces and K.stripbraces(K.trim(tostring(m.animate or "controls,loop"))) or tostring(m.animate or "controls,loop")
    local out = { "\\begin{animateinline}[" .. ao .. "]{" .. fps .. "}" }
    for i = 0, n - 1 do
      local ds = isotime(jd0 + i * st)
      if i > 0 then out[#out + 1] = "\\newframe" end
      out[#out + 1] = (code:gsub("\\astrodate%s*", function() return ds end))
    end
    out[#out + 1] = "\\end{animateinline}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Finsterniskarten (in mapscene von hhgym-geo)
  ---------------------------------------------------------------------------
  local OR = require('hhgym-base-orbits')
  local function findeclipse(which, date)
    which = K.trim(which or "")
    if which ~= "solar" and which ~= "lunar" then which = nil end
    local jd = jdof(date)
    local list = E.eclipses(jd - 0.5, jd + 400, which)
    if #list == 0 then error("keine Finsternis gefunden", 0) end
    return list[1]
  end
  local function ll(p) return string.format("%.3f,%.3f", p[1], p[2]) end
  local function plist(pts) local t = {}; for i, p in ipairs(pts) do t[i] = ll(p) end; return table.concat(t, ";") end
  local function sty(base, v) if v and v ~= "" then return base .. "," .. v end return base end
  A.eclipsemap = guard(function(date, spec, lang)
    local m = K.parse(spec).map
    local ev = findeclipse(m.type, date)
    local out = {}
    if ev.kind == "lunar" then
      -- Sichtbarkeit: Halbkugel, ueber der der Mond steht
      local c = E.lunarcontacts(ev.jd)
      local at = K.trim(tostring(m.at or "mid"))
      local tm = c[at:upper()] or c.mid
      local lon, lat = E.sublunar(tm)
      out[#out + 1] = "\\mapCap[astro eclipse visible]{" .. ll({ lon, lat }) .. "}{90}"
      if K.bool(m.contacts, true) then
        local a, b = c.U1 or c.P1, c.U2 or c.P2
        for _, t in ipairs({ a, b }) do
          if t then
            local lo, la = E.sublunar(t)
            out[#out + 1] = "\\mapCircle[astro eclipse contact]{" .. ll({ lo, la }) .. "}{90}"
          end
        end
      end
      if K.bool(m.point, true) then
        out[#out + 1] = "\\mapDot[astro eclipse point]{" .. ll({ lon, lat }) .. "}"
      end
      return table.concat(out, "\n")
    end
    local step = K.eval(m.step or "2") or 2
    local map = E.solareclipsemap(ev.jd, { step = step })
    local G, nl, nb = map.grid, map.nlon, map.nlat
    local function f(x, y)
      local i, j = floor((x + 180) / step + 0.5), floor((y + 90) / step + 0.5)
      local v = G[j] and G[j][i]
      if v == nil then return nil end
      return math.max(v, 0)
    end
    local levels = {}
    for w in tostring(m.levels or "0.2/0.4/0.6/0.8"):gmatch("[^/]+") do levels[#levels + 1] = tonumber(w) end
    if K.bool(m.limit, true) then table.insert(levels, 1, 1e-4) end
    local lines = OR.contours(f, { -180, 180, -90, 90 }, nl, nb, levels)
    local lm = labelmode(m.labels)
    for k, lev in ipairs(levels) do
      local best
      for _, line in ipairs((lines[k] or {}).lines or {}) do
        if #line > 1 then
          local st = lev < 1e-3 and "astro eclipse limit" or "astro eclipse contour"
          out[#out + 1] = "\\mapPolyline[edges=straight, " .. st .. "]{" .. plist(line) .. "}"
          if not best or #line > #best then best = line end
        end
      end
      if best and lev >= 1e-3 then
        local t = lab(lm, fmtnum(lev, 1, lang))
        if t ~= "" then
          local fr = 0.2 + 0.6 * (k - 1) / math.max(#levels - 1, 1)
          out[#out + 1] = "\\mapLabel[astro eclipse label]{" .. ll(best[floor((#best - 1) * fr) + 1]) .. "}{" .. t .. "}"
        end
      end
    end
    if #map.north > 1 and #map.south > 1 and K.bool(m.path, true) then
      local ring = {}
      for _, p in ipairs(map.north) do ring[#ring + 1] = p end
      for i = #map.south, 1, -1 do ring[#ring + 1] = map.south[i] end
      out[#out + 1] = "\\mapPolygon[edges=straight, astro eclipse path]{" .. plist(ring) .. "}"
    end
    if #map.central > 1 and K.bool(m.central, true) then
      out[#out + 1] = "\\mapPolyline[edges=straight, astro eclipse central]{" .. plist(map.central) .. "}"
    end
    if map.greatest and K.bool(m.point, true) then
      out[#out + 1] = "\\mapDot[astro eclipse point]{" .. ll(map.greatest) .. "}"
    end
    return table.concat(out, "\n")
  end)
  A.eclipseat = guard(function(which, date, place, field, lang)
    local ev = findeclipse(which, date)
    local lon, lat = tostring(place):match("^%s*%(?%s*([%-%d%.]+)%s*,%s*([%-%d%.]+)")
    lon, lat = tonumber(lon), tonumber(lat)
    if not lon then error("Ort als Laenge,Breite angeben", 0) end
    local r = E.localeclipse(ev.jd, lon, lat)
    field = K.trim(field or "magnitude")
    if field == "kind" then
      local names = { partial = { "partiell", "partial" }, total = { "total", "total" },
        annular = { "ringförmig", "annular" } }
      if r.magnitude <= 0 then return L(lang, "nicht sichtbar", "not visible") end
      return L(lang, names[r.kind][1], names[r.kind][2])
    elseif field == "time" then
      if not r.jd then return "--" end
      return datestr(r.jd, lang, "time")
    end
    return fmtnum(math.max(r.magnitude, 0), 3, lang)
  end)

  ---------------------------------------------------------------------------
  -- Ereignisse der Planeten
  ---------------------------------------------------------------------------
  local evnames = {
    ["opposition"] = { "Opposition", "opposition" },
    ["conjunction"] = { "Konjunktion", "conjunction" },
    ["inferior conjunction"] = { "untere Konjunktion", "inferior conjunction" },
    ["superior conjunction"] = { "obere Konjunktion", "superior conjunction" },
    ["greatest elongation east"] = { "größte östliche Elongation", "greatest eastern elongation" },
    ["greatest elongation west"] = { "größte westliche Elongation", "greatest western elongation" },
    ["transit"] = { "Durchgang vor der Sonne", "transit across the Sun" },
  }
  local function evstr(ev, lang)
    local n = evnames[ev.kind]
    local s = lang == "de" and n[1] or n[2]
    if ev.elong then s = s .. " (" .. fmtnum(ev.elong, 1, lang) .. "\\textdegree)" end
    return s
  end
  local function events(body, d0, d1)
    local k = bodykey(body)
    if k == "moon" or k == "sun" or k == "earth" then error("Ereignisse nur für Planeten und Kleinkörper", 0) end
    return E.events(k, jdof(d0), jdof(d1)), k
  end
  A.eventrows = guard(function(body, d0, d1, spec, lang)
    local m = K.parse(spec).map
    local only
    if m.only then
      only = {}
      for w in tostring(m.only):gmatch("[^/]+") do only[K.trim(w)] = true end
    end
    local list = events(body, d0, d1)
    local rows = {}
    for _, ev in ipairs(list) do
      local key = ev.kind:match("^greatest") and "greatest elongation" or ev.kind
      if not only or only[ev.kind] or only[key] or (only.conjunction and ev.kind:match("conjunction")) then
        rows[#rows + 1] = datestr(ev.jd, lang, "date") .. " & " .. evstr(ev, lang) .. "\\\\"
      end
    end
    return table.concat(rows, "\n")
  end)
  A.nextevent = guard(function(body, kind, date, field, lang)
    kind = K.trim(kind)
    local list = events(body, date, jdof(date) + (kind == "transit" and 5000 or 1200))
    for _, ev in ipairs(list) do
      if ev.kind == kind or (kind == "greatest elongation" and ev.kind:match("^greatest"))
         or (kind == "conjunction" and ev.kind:match("conjunction")) then
        field = K.trim(field or "date")
        if field == "jd" then return string.format("%.5f", ev.jd)
        elseif field == "name" then return evstr(ev, lang)
        elseif field == "elongation" then return ev.elong and fmtnum(ev.elong, 1, lang) or "--"
        elseif field == "datetime" then return datestr(ev.jd, lang)
        elseif field == "iso" then return datestr(ev.jd, lang, "iso") end
        return datestr(ev.jd, lang, "date")
      end
    end
    error("Ereignis '" .. kind .. "' nicht gefunden", 0)
  end)

  ---------------------------------------------------------------------------
  -- Jupitermonde
  ---------------------------------------------------------------------------
  local known_jm = { scale = 1, flip = 1, labels = 1, time = 1, ["moon size"] = 1, ["show orbits"] = 1 }
  A.jupitermoons = guard(function(date, spec, lang)
    local Os = K.parse(spec)
    local m = Os.map
    local jd = jdof(date)
    local s = K.eval(m.scale or "0.2") or 0.2
    local flip = K.trim(tostring(m.flip or "false"))
    local fx, fy = 1, 1
    if flip == "true" or flip == "both" then fx, fy = -1, -1
    elseif flip == "x" or flip == "mirror" then fx = -1 end
    local lm = labelmode(m.labels)
    local ms = K.eval(m["moon size"] or "1.4") or 1.4
    local g = E.galilean(jd)
    local out = {}
    -- Achse: Westen rechts (Blick nach Sueden, Fernglas)
    if K.bool(m["show orbits"], false) then
      for i = 1, 4 do
        out[#out + 1] = "\\draw[astro jupiter orbit] (" .. f4(-g[i].r * s) .. ",0) -- (" .. f4(g[i].r * s) .. ",0);"
      end
    end
    -- Monde hinter Jupiter zuerst
    local order = { 1, 2, 3, 4 }
    table.sort(order, function(a, b) return g[a].z < g[b].z end)
    local byx = { 1, 2, 3, 4 }
    table.sort(byx, function(a, b) return g[a].x < g[b].x end)
    local updown = {}
    for j, i in ipairs(byx) do updown[i] = j % 2 == 1 and "above" or "below" end
    local drawn = false
    local function planet()
      out[#out + 1] = "\\pic[scale=" .. f4(s) .. "] at (0,0) {astro jupiter disk};"
    end
    for _, i in ipairs(order) do
      if g[i].z >= 0 and not drawn then planet(); drawn = true end
      local x, y = fx * g[i].x * s, fy * g[i].y * s
      local hidden = g[i].z < 0 and abs(g[i].x) < 1 and abs(g[i].y) < 1
      out[#out + 1] = "\\fill[astro galilean, astro galilean " .. E.galilean_names[i] ..
        (hidden and ", astro galilean hidden" or "") .. "] " .. pt(x, y) .. " circle[radius=" .. ms .. "pt];"
      out[#out + 1] = "\\coordinate (" .. E.galilean_names[i] .. ") at " .. pt(x, y) .. ";"
      local t = lab(lm, bodyname(E.galilean_names[i], lang))
      if t ~= "" then
        out[#out + 1] = "\\node[astro galilean label, " .. updown[i] .. "] at " ..
          pt(x, y) .. " {" .. t .. "};"
      end
    end
    if not drawn then planet() end
    local W, Oo = L(lang, "W", "W"), L(lang, "O", "E")
    out[#out + 1] = "\\node[astro compass, anchor=west] at (" .. f4(28 * s) .. ",0) {" .. (fx > 0 and W or Oo) .. "};"
    out[#out + 1] = "\\node[astro compass, anchor=east] at (" .. f4(-28 * s) .. ",0) {" .. (fx > 0 and Oo or W) .. "};"
    return table.concat(out, "\n")
  end)
  -- Kurvendiagramm: Zeit nach unten, Abstand nach rechts (Westen)
  local known_jc = { days = 1, scale = 1, ["day height"] = 1, step = 1, labels = 1, grid = 1 }
  A.jupiterchart = guard(function(date, spec, lang)
    local Os = K.parse(spec)
    local m = Os.map
    local jd0 = jdof(date)
    local days = K.eval(m.days or "10") or 10
    local s = K.eval(m.scale or "0.12") or 0.12
    local h = K.eval(m["day height"] or "0.8") or 0.8
    local step = K.eval(m.step or "0.05") or 0.05
    local lm = labelmode(m.labels)
    local out = {}
    local n = floor(days / step + 0.5)
    local tracks = { {}, {}, {}, {} }
    for j = 0, n do
      local t = j * step
      local g = E.galilean(jd0 + t)
      for i = 1, 4 do
        local x = g[i].x * s
        local seg = tracks[i]
        -- hinter Jupiter verdeckt: Strich unterbrechen
        local hid = g[i].z < 0 and abs(g[i].x) < 1
        if hid then
          if #seg > 0 and #seg[#seg] > 0 then seg[#seg + 1] = {} end
        else
          if #seg == 0 then seg[1] = {} end
          table.insert(seg[#seg], pt(x, -t * h))
        end
      end
    end
    out[#out + 1] = "\\fill[astro jupiter band] (" .. f4(-s) .. ",0) rectangle (" .. f4(s) .. "," .. f4(-days * h) .. ");"
    if K.bool(m.grid, true) then
      for d = 0, floor(days) do
        out[#out + 1] = "\\draw[astro chart grid] (" .. f4(-28 * s) .. "," .. f4(-d * h) .. ") -- (" ..
          f4(28 * s) .. "," .. f4(-d * h) .. ") node[right, astro chart day] {" ..
          datestr(jd0 + d, lang, "date") .. "};"
      end
    end
    for i = 1, 4 do
      for _, seg in ipairs(tracks[i]) do
        if #seg > 1 then
          out[#out + 1] = "\\draw[astro galilean track, astro galilean " .. E.galilean_names[i] .. "] " ..
            table.concat(seg, " -- ") .. ";"
        end
      end
      local first = tracks[i][1] and tracks[i][1][1]
      local t = lab(lm, bodyname(E.galilean_names[i], lang))
      if first and t ~= "" then
        out[#out + 1] = "\\node[astro galilean label, above=" .. (i % 2 == 0 and "8pt" or "1pt") .. "] at " .. first .. " {" .. t .. "};"
      end
    end
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Saturn mit Ringoeffnung
  ---------------------------------------------------------------------------
  local SATDEF = "mimas/enceladus/tethys/dione/rhea/titan"
  local function satsel(v)
    v = K.trim(tostring(v or ""))
    if v == "" or v == "true" then v = SATDEF end
    if v == "all" then v = SATDEF .. "/iapetus" end
    local sel = {}
    for w in v:gmatch("[^/]+") do sel[K.trim(w):lower()] = true end
    return sel
  end
  A.saturnview = guard(function(date, spec, lang)
    local m = K.parse(spec).map
    local jd = jdof(date)
    local withmoons = m.moons ~= nil and K.trim(tostring(m.moons)) ~= "false"
    local moons, Bs, P = E.saturnsystem(jd)
    local B = m.B and (K.eval(m.B) or 0) or E.saturnrings(jd)
    local s = K.eval(m.scale or (withmoons and "0.3" or "1")) or 1
    local tv = K.trim(tostring(m.tilt or (withmoons and "auto" or "0")))
    local tilt = tv == "auto" and P or (K.eval(tv) or 0)
    local flip = K.trim(tostring(m.flip or "false"))
    local fx, fy = 1, 1
    if flip == "true" or flip == "both" then fx, fy = -1, -1
    elseif flip == "x" or flip == "mirror" then fx = -1 end
    if fx * fy < 0 then tilt = -tilt end
    if fy < 0 then tilt = tilt + 180 end
    local out = {}
    local sb = sd(B)
    local function ring(r) return "(0,0) ellipse[x radius=" .. f4(r * s) .. ", y radius=" .. f4(math.max(abs(r * sb), 0.002) * s) .. "]" end
    out[#out + 1] = "\\begin{scope}[rotate=" .. f4(tilt) .. "]"
    -- hinterer Ringteil, Kugel, vorderer Ringteil (vorne = unten, wenn B > 0)
    local front = B >= 0 and "-" or ""
    out[#out + 1] = "\\fill[astro saturn ring, even odd rule] " .. ring(2.27) .. " " .. ring(1.53) .. ";"
    out[#out + 1] = "\\shade[astro saturn globe] (0,0) ellipse[x radius=" .. f4(s) .. ", y radius=" .. f4(0.902 * s) .. "];"
    out[#out + 1] = "\\begin{scope}\\clip (" .. f4(-2.4 * s) .. ",0) rectangle (" .. f4(2.4 * s) .. "," ..
      front .. f4(2.4 * s) .. ");"
    out[#out + 1] = "\\fill[astro saturn ring, even odd rule] " .. ring(2.27) .. " " .. ring(1.53) .. ";"
    out[#out + 1] = "\\draw[astro saturn cassini] " .. ring(1.99) .. ";"
    out[#out + 1] = "\\end{scope}"
    out[#out + 1] = "\\end{scope}"
    if withmoons then
      local sel = satsel(m.moons)
      local lm = labelmode(m.labels)
      local ms = K.eval(m["moon size"] or "1.2") or 1.2
      local list = {}
      for _, mo in ipairs(moons) do if sel[mo.name] then list[#list + 1] = mo end end
      table.sort(list, function(a_, b_) return a_.x < b_.x end)
      local xmax = 3
      for j, mo in ipairs(list) do
        local x, y = fx * mo.x * s, fy * mo.y * s
        xmax = math.max(xmax, abs(mo.x))
        local hidden = mo.z < 0 and mo.x * mo.x + (mo.y / 0.902) ^ 2 < 1
        out[#out + 1] = "\\fill[astro satellite, astro saturn moon " .. mo.name ..
          (hidden and ", astro galilean hidden" or "") .. "] " .. pt(x, y) .. " circle[radius=" .. ms .. "pt];"
        out[#out + 1] = "\\coordinate (" .. mo.name .. ") at " .. pt(x, y) .. ";"
        local t = lab(lm, bodyname(mo.name, lang))
        if t ~= "" then
          out[#out + 1] = "\\node[astro galilean label, " .. (j % 2 == 1 and "above" or "below") .. "] at " ..
            pt(x, y) .. " {" .. t .. "};"
        end
      end
      local W, Oo = "W", L(lang, "O", "E")
      local xc = (xmax + 1.5) * s
      out[#out + 1] = "\\node[astro compass, anchor=west] at (" .. f4(xc) .. ",0) {" .. (fx > 0 and W or Oo) .. "};"
      out[#out + 1] = "\\node[astro compass, anchor=east] at (" .. f4(-xc) .. ",0) {" .. (fx > 0 and Oo or W) .. "};"
    end
    return table.concat(out, "\n")
  end)
  -- Kurvendiagramm der Saturnmonde: Zeit nach unten, Abstand nach rechts (Westen)
  A.saturnchart = guard(function(date, spec, lang)
    local m = K.parse(spec).map
    local jd0 = jdof(date)
    local days = K.eval(m.days or "16") or 16
    local s = K.eval(m.scale or "0.16") or 0.16
    local h = K.eval(m["day height"] or "0.5") or 0.5
    local step = K.eval(m.step or "0.04") or 0.04
    local lm = labelmode(m.labels)
    local sel = satsel(m.moons or "tethys/dione/rhea/titan")
    local out = {}
    local n = floor(days / step + 0.5)
    local tracks, names, xmax = {}, {}, 2.27
    for j = 0, n do
      local t = j * step
      local moons = E.saturnsystem(jd0 + t)
      for _, mo in ipairs(moons) do
        if sel[mo.name] then
          if not tracks[mo.name] then tracks[mo.name] = {}; names[#names + 1] = mo.name end
          xmax = math.max(xmax, abs(mo.x))
          local seg = tracks[mo.name]
          if mo.z < 0 and abs(mo.x) < 1 then
            if #seg > 0 and #seg[#seg] > 0 then seg[#seg + 1] = {} end
          else
            if #seg == 0 then seg[1] = {} end
            table.insert(seg[#seg], pt(mo.x * s, -t * h))
          end
        end
      end
    end
    out[#out + 1] = "\\fill[astro saturn band] (" .. f4(-s) .. ",0) rectangle (" .. f4(s) .. "," .. f4(-days * h) .. ");"
    out[#out + 1] = "\\fill[astro saturn band, opacity=0.4] (" .. f4(-2.27 * s) .. ",0) rectangle (" .. f4(2.27 * s) .. "," .. f4(-days * h) .. ");"
    local xg = (xmax + 1) * s
    if K.bool(m.grid, true) then
      local dstep = days > 20 and 2 or 1
      for d = 0, floor(days), dstep do
        out[#out + 1] = "\\draw[astro chart grid] (" .. f4(-xg) .. "," .. f4(-d * h) .. ") -- (" ..
          f4(xg) .. "," .. f4(-d * h) .. ") node[right, astro chart day] {" ..
          datestr(jd0 + d, lang, "date") .. "};"
      end
    end
    for k, nm in ipairs(names) do
      for _, seg in ipairs(tracks[nm]) do
        if #seg > 1 then
          out[#out + 1] = "\\draw[astro galilean track, astro saturn moon " .. nm .. "] " ..
            table.concat(seg, " -- ") .. ";"
        end
      end
      local first = tracks[nm][1] and tracks[nm][1][1]
      local t = lab(lm, bodyname(nm, lang))
      if first and t ~= "" then
        out[#out + 1] = "\\node[astro galilean label, above=" .. (k % 2 == 0 and "8pt" or "1pt") .. "] at " .. first .. " {" .. t .. "};"
      end
    end
    return table.concat(out, "\n")
  end)
  A.saturnvalue = guard(function(date)
    return "\\astroQty{" .. string.format("%.1f", E.saturnrings(jdof(date))) .. "}{\\degree}"
  end)
  A.saturnmoons = guard(function(spec, lang)
    local m = K.parse(spec).map
    local s = K.eval(m.scale or "0.45") or 0.45
    local lin = K.trim(tostring(m.distance or "sqrt")) == "linear"
    if lin and not m.scale then s = 0.06 end
    local function rr(r) return lin and r * s or sqrt(r) * s end
    local lm = labelmode(m.labels)
    local which = m.moons
    local sel
    if which then sel = {}; for w in tostring(which):gmatch("[^/]+") do sel[K.trim(w):lower()] = true end end
    local out = {}
    out[#out + 1] = "\\fill[astro saturn globe flat] (0,0) circle[radius=" .. f4(rr(1)) .. "];"
    out[#out + 1] = "\\draw[astro saturn ring flat] (0,0) circle[radius=" .. f4(rr(2.27)) .. "];"
    for i, mo in ipairs(E.saturnmoons) do
      if not sel or sel[mo[1]] then
        local r = rr(mo[2])
        local a = 20 + 52 * i
        out[#out + 1] = "\\draw[astro moon orbit] (0,0) circle[radius=" .. f4(r) .. "];"
        out[#out + 1] = "\\fill[astro satellite] " .. pt(r * cd(a), r * sd(a)) .. " circle[radius=1.2pt];"
        local t = lab(lm, bodyname(mo[1], lang) .. "\\,(" .. fmtnum(mo[3], 1, lang) .. "\\,d)")
        if t ~= "" then
          out[#out + 1] = "\\node[astro galilean label, anchor=" .. (cd(a) < 0 and "east" or "west") .. "] at " ..
            pt(r * cd(a), r * sd(a)) .. " {" .. t .. "};"
        end
      end
    end
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Didaktik: Mondphasen auf der Bahn
  ---------------------------------------------------------------------------
  A.moonorbit = guard(function(spec, lang)
    local m = K.parse(spec).map
    local R = K.eval(m.radius or "2.6") or 2.6
    local rm = K.eval(m["moon size"] or "0.3") or 0.3
    local re = K.eval(m["earth size"] or "0.55") or 0.55
    local lm = labelmode(m.labels)
    local inner = K.bool(m.views, true)
    local out = {}
    local sun = K.trim(tostring(m.sun or "right"))
    local sa = sun == "left" and 180 or 0
    -- Sonnenlicht
    for i = -3, 3 do
      local y = i * R / 3.2
      local x0, x1 = R + 1.7, R + 0.9
      if sa == 180 then x0, x1 = -x0, -x1 end
      out[#out + 1] = "\\draw[astro sunlight] (" .. f4(x0) .. "," .. f4(y) .. ") -- (" .. f4(x1) .. "," .. f4(y) .. ");"
    end
    local tsun = lab(lm, L(lang, "Sonnenlicht", "sunlight"))
    if tsun ~= "" then
      out[#out + 1] = "\\node[astro moon label, above] at (" ..
        f4((sa == 0 and 1 or -1) * (R + 1.2)) .. "," .. f4(3 * R / 3.2) .. ") {" .. tsun .. "};"
    end
    out[#out + 1] = "\\draw[astro moon orbit] (0,0) circle[radius=" .. f4(R) .. "];"
    -- Erde mit Tag- und Nachtseite
    out[#out + 1] = "\\fill[astro earth night] (0,0) circle[radius=" .. f4(re) .. "];"
    out[#out + 1] = "\\fill[astro earth day] (0," .. f4(-re) .. ") arc[start angle=" .. (sa == 0 and -90 or 270) ..
      ", end angle=" .. (sa == 0 and 90 or 90) .. ", radius=" .. f4(re) .. "]" .. (sa == 0 and "" or "") .. " -- cycle;"
    if sa == 180 then out[#out] = "\\fill[astro earth day] (0," .. f4(re) .. ") arc[start angle=90, end angle=270, radius=" .. f4(re) .. "] -- cycle;" end
    out[#out + 1] = "\\draw[astro moon limb] (0,0) circle[radius=" .. f4(re) .. "];"
    local te = lab(lm, L(lang, "Erde", "Earth"))
    if te ~= "" then out[#out + 1] = "\\node[astro moon label] at (0,0) {" .. te .. "};" end
    local positions = {}
    if m.date then
      local el = E.moonphase(jdof(m.date))
      positions[1] = el
    else
      local n = tonumber(m.positions) or 8
      for i = 0, n - 1 do positions[#positions + 1] = 360 * i / n end
    end
    for _, el in ipairs(positions) do
      -- Mond bei Elongation el: Winkel von der Sonnenrichtung, gegen den Uhrzeigersinn
      local a = sa + el
      local x, y = R * cd(a), R * sd(a)
      -- Halbkugel zur Sonne hell
      out[#out + 1] = "\\fill[astro moon dark] " .. pt(x, y) .. " circle[radius=" .. f4(rm) .. "];"
      out[#out + 1] = "\\fill[astro moon lit] " .. pt(x, y - rm) .. " arc[start angle=-90, end angle=90, radius=" .. f4(rm) .. "] -- cycle;"
      if sa == 180 then out[#out] = "\\fill[astro moon lit] " .. pt(x, y + rm) .. " arc[start angle=90, end angle=270, radius=" .. f4(rm) .. "] -- cycle;" end
      out[#out + 1] = "\\draw[astro moon limb] " .. pt(x, y) .. " circle[radius=" .. f4(rm) .. "];"
      if inner then
        local Ro = R + 0.95 * (1 + rm)
        local xo, yo = Ro * cd(a), Ro * sd(a)
        out[#out + 1] = moondisk({ at = "(" .. f4(xo) .. "," .. f4(yo) .. ")", radius = tostring(rm) }, el, "")
        local t = lab(lm, phasename(el, lang))
        if t ~= "" then
          local Rl = Ro + rm + 0.1
          local anc = abs(cd(a)) < 0.3 and (sd(a) > 0 and "south" or "north") or (cd(a) > 0 and "west" or "east")
          out[#out + 1] = "\\node[astro moon label, anchor=" .. anc .. ", align=center, text width=1.6cm] at " ..
            pt(Rl * cd(a), Rl * sd(a)) .. " {" .. t .. "};"
        end
      end
    end
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Didaktik: Finsternisse (schematisch, nicht massstaeblich)
  ---------------------------------------------------------------------------
  -- aeussere und innere Tangenten zweier Kreise (x1, r1) und (x2, r2) auf der x-Achse
  local function tangents(x1, r1, x2, r2, L)
    local d = x2 - x1
    local res = {}
    -- aussen (Kernschatten): Winkel a mit sin a = (r1 - r2) / d
    local a = math.asin((r1 - r2) / d)
    local ai = math.asin((r1 + r2) / d)
    for _, sgn in ipairs({ 1, -1 }) do
      local p1 = { x1 + r1 * sin(a), sgn * r1 * cos(a) }
      local p2 = { x2 + r2 * sin(a), sgn * r2 * cos(a) }
      local dx, dy = p2[1] - p1[1], p2[2] - p1[2]
      local l = sqrt(dx * dx + dy * dy)
      res.outer = res.outer or {}
      res.outer[#res.outer + 1] = { p1, { p2[1] + dx / l * L, p2[2] + dy / l * L }, p2 }
      local q1 = { x1 + r1 * sin(ai), sgn * r1 * cos(ai) }
      local q2 = { x2 - r2 * sin(ai), -sgn * r2 * cos(ai) }
      dx, dy = q2[1] - q1[1], q2[2] - q1[2]
      l = sqrt(dx * dx + dy * dy)
      res.inner = res.inner or {}
      res.inner[#res.inner + 1] = { q1, { q2[1] + dx / l * L, q2[2] + dy / l * L }, q2 }
    end
    -- Spitze des Kernschattens
    res.apex = x1 + d * r1 / (r1 - r2)
    return res
  end
  A.eclipsescene = guard(function(spec, lang)
    local m = K.parse(spec).map
    local typ = K.trim(tostring(m.type or "solar"))
    local lm = labelmode(m.labels)
    local out = {}
    local Rs, xs = 1.6, 0
    local function P(p) return pt(p[1], p[2]) end
    if typ == "solar" then
      local xm, rm = 6.0, 0.4
      local xe, re = 8.75, 0.8
      local T = tangents(xs, Rs, xm, rm, 3.5)
      local u, p = T.outer, T.inner
      -- Halbschatten
      out[#out + 1] = "\\fill[astro penumbra] " .. P(p[1][3]) .. " -- " .. P(p[1][2]) .. " -- " .. P(p[2][2]) .. " -- " .. P(p[2][3]) .. " -- cycle;"
      -- Kernschatten bis zur Spitze
      local apex = { T.apex, 0 }
      out[#out + 1] = "\\fill[astro umbra] " .. P(u[1][3]) .. " -- " .. P(apex) .. " -- " .. P(u[2][3]) .. " -- cycle;"
      for i = 1, 2 do
        out[#out + 1] = "\\draw[astro shadow ray] " .. P(u[i][1]) .. " -- " .. P(apex) .. ";"
        out[#out + 1] = "\\draw[astro shadow ray] " .. P(p[i][1]) .. " -- " .. P(p[i][2]) .. ";"
      end
      out[#out + 1] = "\\shade[astro sun ball] (0,0) circle[radius=" .. Rs .. "];"
      out[#out + 1] = "\\fill[astro earth day] (" .. xe .. ",0) circle[radius=" .. re .. "];"
      out[#out + 1] = "\\draw[astro moon limb] (" .. xe .. ",0) circle[radius=" .. re .. "];"
      out[#out + 1] = "\\fill[astro moon dark] (" .. xm .. ",0) circle[radius=" .. rm .. "];"
      out[#out + 1] = "\\draw[astro moon limb] (" .. xm .. ",0) circle[radius=" .. rm .. "];"
      local labels = {
        { "(0," .. -Rs - 0.25 .. ")", L(lang, "Sonne", "Sun"), "below" },
        { "(" .. xm .. "," .. -rm - 0.15 .. ")", L(lang, "Mond", "Moon"), "below" },
        { "(" .. xe .. "," .. re + 0.15 .. ")", L(lang, "Erde", "Earth"), "above" },
        { "(" .. f4((xm + T.apex) / 2) .. ",-0.1)", L(lang, "Kernschatten", "umbra"), "pin" },
        { "(" .. f4(xe - 0.9) .. "," .. f4(1.05) .. ")", L(lang, "Halbschatten", "penumbra"), "pin2" },
      }
      for _, l in ipairs(labels) do
        local t = lab(lm, l[2])
        if t ~= "" then
          if l[3] == "pin" then
            out[#out + 1] = "\\node[inner sep=0pt, pin={[astro moon label, pin edge={astro shadow ray}, pin distance=0.9cm]-100:" .. t .. "}] at " .. l[1] .. " {};"
          elseif l[3] == "pin2" then
            out[#out + 1] = "\\node[inner sep=0pt, pin={[astro moon label, pin edge={astro shadow ray}]80:" .. t .. "}] at " .. l[1] .. " {};"
          else
            out[#out + 1] = "\\node[astro moon label, " .. l[3] .. "] at " .. l[1] .. " {" .. t .. "};"
          end
        end
      end
    else
      local xe, re = 5.0, 0.9
      local xm, rm = 8.6, 0.3
      local T = tangents(xs, Rs, xe, re, 4.6)
      local u, p = T.outer, T.inner
      out[#out + 1] = "\\fill[astro penumbra] " .. P(p[1][3]) .. " -- " .. P(p[1][2]) .. " -- " .. P(p[2][2]) .. " -- " .. P(p[2][3]) .. " -- cycle;"
      local apex = { T.apex, 0 }
      out[#out + 1] = "\\fill[astro umbra] " .. P(u[1][3]) .. " -- " .. P(apex) .. " -- " .. P(u[2][3]) .. " -- cycle;"
      for i = 1, 2 do
        out[#out + 1] = "\\draw[astro shadow ray] " .. P(u[i][1]) .. " -- " .. P(apex) .. ";"
        out[#out + 1] = "\\draw[astro shadow ray] " .. P(p[i][1]) .. " -- " .. P(p[i][2]) .. ";"
      end
      out[#out + 1] = "\\shade[astro sun ball] (0,0) circle[radius=" .. Rs .. "];"
      out[#out + 1] = "\\fill[astro earth day] (" .. xe .. ",0) circle[radius=" .. re .. "];"
      out[#out + 1] = "\\draw[astro moon limb] (" .. xe .. ",0) circle[radius=" .. re .. "];"
      out[#out + 1] = "\\fill[astro moon eclipsed] (" .. xm .. ",0) circle[radius=" .. rm .. "];"
      out[#out + 1] = "\\draw[astro moon limb] (" .. xm .. ",0) circle[radius=" .. rm .. "];"
      local labels = {
        { "(0," .. -Rs - 0.25 .. ")", L(lang, "Sonne", "Sun") },
        { "(" .. xe .. "," .. -re - 0.15 .. ")", L(lang, "Erde", "Earth") },
        { "(" .. xm .. "," .. rm + 0.15 .. ")", L(lang, "Mond", "Moon"), "above" },
      }
      for _, l in ipairs(labels) do
        local t = lab(lm, l[2])
        if t ~= "" then out[#out + 1] = "\\node[astro moon label, " .. (l[3] or "below") .. "] at " .. l[1] .. " {" .. t .. "};" end
      end
      local tu = lab(lm, L(lang, "Kernschatten", "umbra"))
      if tu ~= "" then out[#out + 1] = "\\node[inner sep=0pt, pin={[astro moon label, pin edge={astro shadow ray}]-70:" .. tu .. "}] at (" .. f4(xm - 1.8) .. ",-0.2) {};" end
      local tp = lab(lm, L(lang, "Halbschatten", "penumbra"))
      if tp ~= "" then out[#out + 1] = "\\node[inner sep=0pt, pin={[astro moon label, pin edge={astro shadow ray}]80:" .. tp .. "}] at (" .. f4(xm - 1.5) .. ",1.05) {};" end
    end
    out[#out + 1] = "\\node[astro note, anchor=north west] at (-1.6," .. f4(-Rs - 0.7) .. ") {" ..
      L(lang, "nicht maßstäblich", "not to scale") .. "};"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Didaktik: Jahreszeiten
  ---------------------------------------------------------------------------
  A.seasons = guard(function(spec, lang)
    local m = K.parse(spec).map
    local R = K.eval(m.radius or "3.4") or 3.4
    local fl = K.eval(m.flatten or "0.35") or 0.35
    local re = K.eval(m["earth size"] or "0.45") or 0.45
    local tilt = K.eval(m.tilt or "23.44") or 23.44
    local lm = labelmode(m.labels)
    local year = tonumber(m.year)
    local out = {}
    out[#out + 1] = "\\draw[astro moon orbit] (0,0) ellipse[x radius=" .. f4(R) .. ", y radius=" .. f4(R * fl) .. "];"
    out[#out + 1] = "\\shade[astro sun ball] (0,0) circle[radius=0.55];"
    local ts = lab(lm, L(lang, "Sonne", "Sun"))
    if ts ~= "" then out[#out + 1] = "\\node[astro moon label] at (0,-0.75) {" .. ts .. "};" end
    -- Sonnenlaenge 0 (Fruehling), 90 (Sommer), 180, 270; Erde steht gegenueber
    local nm = {
      { 0, "Frühlingsanfang", "March equinox" }, { 90, "Sommeranfang", "June solstice" },
      { 180, "Herbstanfang", "September equinox" }, { 270, "Winteranfang", "December solstice" },
    }
    for _, s in ipairs(nm) do
      -- Blickrichtung: Sommer (Nordhalbkugel zur Sonne) links
      local ang = ({ [0] = -90, [90] = 180, [180] = 90, [270] = 0 })[s[1]]
      local x, y = R * cd(ang), R * fl * sd(ang)
      -- Tagseite zur Sonne
      local sa = deg(math.atan(-y, -x))
      out[#out + 1] = "\\fill[astro earth night] " .. pt(x, y) .. " circle[radius=" .. f4(re) .. "];"
      out[#out + 1] = "\\fill[astro earth day] " .. pt(x + re * cd(sa - 90), y + re * sd(sa - 90)) ..
        " arc[start angle=" .. f4(sa - 90) .. ", end angle=" .. f4(sa + 90) .. ", radius=" .. f4(re) .. "] -- cycle;"
      out[#out + 1] = "\\draw[astro moon limb] " .. pt(x, y) .. " circle[radius=" .. f4(re) .. "];"
      -- Erdachse: immer gleich, Nordpol nach rechts geneigt (zur Sonne bei der Sommerstellung links)
      local ax, ay = sd(tilt), cd(tilt)
      out[#out + 1] = "\\draw[astro earth axis] " .. pt(x - 1.45 * re * ax, y - 1.45 * re * ay) .. " -- " ..
        pt(x + 1.45 * re * ax, y + 1.45 * re * ay) .. ";"
      -- Aequator
      out[#out + 1] = "\\draw[astro earth equator] " .. pt(x - re * ay, y + re * ax) .. " -- " .. pt(x + re * ay, y - re * ax) .. ";"
      local t = lang == "de" and s[2] or s[3]
      if year then
        local jd0 = AS.jd(year, 1, 1)
        local f = function(tt) local l = E.sun(tt) return ((l - s[1] + 180) % 360) - 180 end
        local tt
        local a, b = jd0, jd0 + 366
        local step = 2
        local prev = f(a)
        local x0 = a
        while x0 < b do
          local x1 = x0 + step
          local v = f(x1)
          if (prev < 0) ~= (v < 0) and abs(prev - v) < 180 then
            local lo, hi = x0, x1
            for _ = 1, 50 do
              local mid = (lo + hi) / 2
              if (f(mid) < 0) == (f(lo) < 0) then lo = mid else hi = mid end
            end
            tt = (lo + hi) / 2
            break
          end
          x0, prev = x1, v
        end
        if tt then t = t .. "\\\\" .. datestr(tt, lang) end
      end
      t = lab(lm, t)
      if t ~= "" then
        local anc = ({ [-90] = "north", [180] = "east", [90] = "south", [0] = "west" })[ang]
        local off = re * 1.6
        out[#out + 1] = "\\node[astro moon label, align=center, anchor=" .. anc .. "] at " ..
          pt(x + off * cd(ang), y + off * sd(ang)) .. " {" .. t .. "};"
      end
    end
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Kleinkoerper: Elemente pruefen, Kometenschweif
  ---------------------------------------------------------------------------
  A.bodyspec = guard(function(spec)
    local m = K.parse(spec).map
    local t = {}
    local function add(k, v) if v then t[#t + 1] = k .. "=" .. string.format("%.12g", v) end end
    local function num(k) return m[k] and K.eval(m[k]) or nil end
    add("q", num("q")); add("a", num("a")); add("e", num("e")); add("i", num("i"))
    add("om", num("node") or num("om")); add("w", num("peri") or num("w"))
    add("n", num("n")); add("M", num("M"))
    if m.tp then add("tp", jdof(m.tp, 0)) end
    if m.epoch then add("ep", jdof(m.epoch, 0)) end
    local s = table.concat(t, ";")
    AS.parsebody(s)   -- prueft
    return s
  end)
  A.bodykind = function(key)
    local b = AS.bodydata(key)
    return b and b.kind or (AS.standish[key] and "planet" or "unknown")
  end
end
