-- hhgym-astro-calendar.lua -- Bibliothek calendar von hhgym-astro: Kalenderblaetter,
-- Mondkalender, Jahreskreis, Osterdatum, Schaltregeln, Kalender verschiedener Kulturen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local K = require('hhgym-base')
local AS = require('hhgym-base-astro')
local E = require('hhgym-base-ephem')
local TZ = require('hhgym-base-timezone')
local C = require('hhgym-base-calendar')
local floor, abs, sin, cos, rad, max, min = math.floor, math.abs, math.sin, math.cos, math.rad, math.max, math.min

return function(A, H)
  local X = A._obs
  local L, fmtnum = X.L, X.fmtnum
  -- geschuetztes Leerzeichen als Befehl, da das Ergebnis mit festen Kategoriecodes gelesen wird
  local function guard(f)
    return X.guard(function(...) return (f(...):gsub("~", "\\nobreakspace{}")) end)
  end
  local G = C.calendars.gregorian
  local function f3(x)
    local s = string.format("%.3f", x)
    return s == "-0.000" and "0.000" or s
  end
  local function pt(x, y) return "(" .. f3(x) .. "," .. f3(y) .. ")" end
  local MON = { de = C.calendars.gregorian.months.de, en = C.calendars.gregorian.months.en }
  local DAY = { de = { [0] = "Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag" },
    en = { [0] = "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" } }
  local function lg(lang) return lang == "de" and "de" or "en" end
  local function dayshort(w, lang) local s = DAY[lg(lang)][w] return s:sub(1, 2) end
  -- Tageszahl aus "2027-03-14", "14.3.2027", "1987-06-05" mit negativen Jahren
  local function daynumber(s)
    s = K.trim(tostring(s))
    local y, m, d = s:match("^(%-?%d+)%-(%d+)%-(%d+)")
    if not y then d, m, y = s:match("^(%d+)%.%s*(%d+)%.%s*(%-?%d+)$") end
    if not y then error("Datum '" .. s .. "' nicht lesbar", 0) end
    return G.to(tonumber(y), tonumber(m), tonumber(d))
  end
  local function yeartext(y, lang)
    if y > 0 then return tostring(y) end
    return (1 - y) .. L(lang, "~v.\\,Chr.", "~BC")
  end
  local function datetext(y, m, d, lang, months, mode)
    local mm = months or MON
    if mode == "short" then
      if lang == "de" then return d .. ".\\," .. m .. "." end
      return MON.en[m]:sub(1, 3) .. "~" .. d
    end
    local t = mm[lg(lang)][m]
    if lang == "de" then return d .. ".~" .. t .. "~" .. yeartext(y, lang) end
    return d .. "~" .. t .. "~" .. yeartext(y, lang)
  end
  local function zoneof(m)
    return TZ.zone(K.trim(tostring(m.zone or "Europe/Berlin"))) or TZ.zone("UTC")
  end
  -- Kalendertag (Tageszahl) eines Zeitpunkts in der Zone
  local function localday(z, jd) return floor(jd + TZ.offset(z, jd) / 24 + 0.5) end

  ---------------------------------------------------------------------------
  -- Mondscheibe: beleuchteter Teil; el = Elongation (0 Neumond, 180 Vollmond)
  ---------------------------------------------------------------------------
  local function moondisc(x, y, r, el, south)
    el = el % 360
    local out = { "\\path[astro calendar moon dark] " .. pt(x, y) .. " circle[radius=" .. f3(r) .. "];" }
    local k = -cos(rad(el))                                 -- -1 Neumond .. 1 Vollmond
    local right = (el < 180) ~= (south or false)
    local pts = {}
    local s = right and 1 or -1
    for i = 0, 12 do local a = rad(90 - 15 * i) pts[#pts + 1] = pt(x + s * r * cos(a), y + r * sin(a)) end
    for i = 1, 11 do local a = rad(-90 + 15 * i) pts[#pts + 1] = pt(x - s * k * r * cos(a), y + r * sin(a)) end
    if el > 4 and el < 356 then out[#out + 1] = "\\path[astro calendar moon light] " .. table.concat(pts, " -- ") .. " -- cycle;" end
    out[#out + 1] = "\\draw[astro calendar moon rim] " .. pt(x, y) .. " circle[radius=" .. f3(r) .. "];"
    return table.concat(out, "\n")
  end
  local PHASE = { new = 0, first = 90, full = 180, last = 270 }
  local function phases(n0, n1, z)
    local r = {}
    for _, p in ipairs(E.moonphases(n0 - 1.5, n1 + 1.5)) do r[localday(z, p.jd)] = PHASE[p.kind] end
    return r
  end

  ---------------------------------------------------------------------------
  -- Kalenderblatt: Monat oder Jahr
  ---------------------------------------------------------------------------
  local function pairsof(s)                                 -- {2027-03-14=Pi-Tag; ...}
    local r = {}
    for item in K.stripbraces(tostring(s or "")):gmatch("[^;]+") do
      local a, b = item:match("^([^=]+)=(.+)$")
      a = K.trim(a or item)
      if a ~= "" then r[daynumber(a)] = K.trim(b or "") end
    end
    return r
  end
  local function month(out, y, m, x0, y0, o)
    local cw, ch, lang = o.cw, o.ch, o.lang
    local wk = o.weeks and 1 or 0
    out[#out + 1] = "\\node[astro calendar title" .. (o.year and " small" or "") .. "] at " .. pt(x0 + (3.5 + wk) * cw, y0 + 0.95 * o.hh) .. " {" .. MON[lg(lang)][m] .. (o.year and "" or "~" .. y) .. "};"
    if o.weeks then out[#out + 1] = "\\node[astro calendar week" .. o.suf .. "] at " .. pt(x0 + 0.5 * cw, y0) .. " {" .. L(lang, "KW", "Wk") .. "};" end
    for i = 0, 6 do
      local w = (o.first + i) % 7
      out[#out + 1] = "\\node[astro calendar weekday" .. o.suf .. "] at " .. pt(x0 + (i + 0.5 + wk) * cw, y0) .. " {" .. dayshort(w, lang) .. "};"
    end
    local n1 = G.to(y, m, 1)
    local len = C.monthlength("gregorian", y, m)
    local off = (C.weekday(n1) - o.first) % 7
    local rows = math.ceil((off + len) / 7)
    local top = y0 - 0.5 * o.hh
    for d = 1, len do
      local n = n1 + d - 1
      local k = off + d - 1
      local cx, cy = x0 + (k % 7 + 0.5 + wk) * cw, top - (k // 7 + 0.5) * ch
      local w = C.weekday(n)
      local st = "astro calendar day" .. o.suf
      local hol = o.holidays and o.holidays[n]
      if hol or w == 0 then st = st .. ",astro calendar free" elseif w == 6 then st = st .. ",astro calendar saturday" end
      if o.boxes then
        out[#out + 1] = "\\path[astro calendar cell" .. ((hol or w == 0) and ",astro calendar free cell" or "") .. "] " .. pt(cx - cw / 2, cy - ch / 2) .. " rectangle " .. pt(cx + cw / 2, cy + ch / 2) .. ";"
      end
      local mk = o.marks[n]
      if mk then out[#out + 1] = "\\path[astro calendar mark" .. (mk ~= "" and "," .. mk or "") .. "] " .. pt(o.boxes and cx - cw / 2 + 0.22 or cx, o.boxes and cy + ch / 2 - 0.2 or cy) .. " circle[radius=" .. f3(o.boxes and 0.2 or 0.42 * min(cw, ch)) .. "];" end
      if o.boxes then
        out[#out + 1] = "\\node[" .. st .. ",anchor=center] at " .. pt(cx - cw / 2 + 0.22, cy + ch / 2 - 0.2) .. " {" .. d .. "};"
        local t = {}
        if hol then t[1] = hol[lang == "de" and 1 or 2] end
        if o.events[n] and o.events[n] ~= "" then t[#t + 1] = o.events[n] end
        if #t > 0 then out[#out + 1] = "\\node[astro calendar event,text width=" .. f3(cw - 0.08) .. "cm] at " .. pt(cx - cw / 2 + 0.04, cy - ch / 2 + 0.04) .. " {" .. table.concat(t, "\\\\ ") .. "};" end
      else out[#out + 1] = "\\node[" .. st .. "] at " .. pt(cx, cy) .. " {" .. d .. "};" end
      if o.moon and o.moon[n] then
        if o.boxes then out[#out + 1] = moondisc(cx + cw / 2 - 0.2, cy + ch / 2 - 0.2, 0.12, o.moon[n], o.south)
        else out[#out + 1] = moondisc(cx + 0.36 * cw, cy + 0.26 * ch, 0.13 * min(cw, ch), o.moon[n], o.south) end
      end
      if o.second then
        local c = C.calendars[o.second]
        local _, m2, d2 = c.from(n)
        local t = tostring(d2)
        if d2 == 1 or d == 1 then t = d2 .. "~" .. c.months[lg(lang)][m2] end
        if o.boxes then out[#out + 1] = "\\node[astro calendar second,anchor=west] at " .. pt(cx - cw / 2 + 0.42, cy + ch / 2 - 0.2) .. " {" .. (o.moon and o.moon[n] and tostring(d2) or t) .. "};" end
      end
      if o.weeks and (k % 7 == 0 or d == 1) then
        -- Woche des Donnerstags der Zeile
        local th = n - (k % 7) + (4 - o.first) % 7
        local _, kw = C.isoweek(th)
        out[#out + 1] = "\\node[astro calendar week" .. o.suf .. "] at " .. pt(x0 + 0.5 * cw, cy) .. " {" .. kw .. "};"
      end
    end
    return rows
  end
  A.calendar = guard(function(reg, date, spec, lang)
    local m = K.parse(spec).map
    local y, mo = K.trim(date):match("^(%-?%d+)%-(%d+)")
    y = tonumber(y or K.trim(date))
    if not y then error("Jahr oder Monat '" .. date .. "' nicht lesbar", 0) end
    mo = tonumber(mo)
    local o = { lang = lang, first = tostring(m["first day"] or "monday"):sub(1, 3) == "sun" and 0 or 1,
      weeks = K.bool(m.weeks, mo ~= nil), south = K.bool(m.south, false), year = not mo, suf = mo and "" or " small",
      marks = pairsof(m.marks), events = pairsof(m.events) }
    if m.holidays then
      local h = m.holidays == true and "" or K.trim(tostring(m.holidays))
      o.holidays = C.holidays(y, h ~= "true" and h or "")
    end
    if K.bool(m.moon, false) then o.moon = phases(G.to(y, mo or 1, 1), G.to(mo and y or y + 1, mo and mo or 1, 1) + (mo and 32 or 0), zoneof(m)) end
    if m.second then
      o.second = K.trim(tostring(m.second))
      if not C.calendars[o.second] then error("Kalender '" .. o.second .. "' unbekannt", 0) end
    end
    local out = { "\\begin{scope}" }
    if mo then
      o.boxes = K.bool(m.boxes, true)
      o.cw = K.eval(m["cell width"] or (o.boxes and "1.7" or "0.75"))
      o.ch = K.eval(m["cell height"] or (o.boxes and "1.15" or "0.55"))
      o.hh = 0.55
      month(out, y, mo, 0, 0, o)
    else
      o.cw, o.ch, o.hh = K.eval(m["cell width"] or "0.5"), K.eval(m["cell height"] or "0.38"), 0.42
      local cols = tonumber(m.columns) or 3
      local W, Hh = (7 + (o.weeks and 1 or 0)) * o.cw + 0.6, 6 * o.ch + 1.15
      if K.bool(m.title, true) then
        out[#out + 1] = "\\node[astro calendar title] at " .. pt((cols * W - 0.6) / 2, 1.1) .. " {" .. yeartext(y, lang) .. "};"
      end
      for k = 1, 12 do month(out, y, k, (k - 1) % cols * W, -((k - 1) // cols) * Hh, o) end
    end
    out[#out + 1] = "\\end{scope}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Mondkalender eines Jahres
  ---------------------------------------------------------------------------
  A.mooncalendar = guard(function(reg, date, spec, lang)
    local m = K.parse(spec).map
    local y = tonumber(K.trim(date))
    local z = zoneof(m)
    local dx, dy = K.eval(m["cell width"] or "0.46"), K.eval(m["cell height"] or "0.62")
    local r = 0.42 * min(dx, dy)
    local south = K.bool(m.south, false)
    local ph = phases(G.to(y, 1, 1), G.to(y + 1, 1, 1), z)
    local out = { "\\begin{scope}" }
    for d = 1, 31 do out[#out + 1] = "\\node[astro calendar week small] at " .. pt((d + 0.5) * dx, 0.45 * dy) .. " {" .. d .. "};" end
    for mo = 1, 12 do
      local yy = -(mo - 0.5) * dy
      out[#out + 1] = "\\node[astro calendar month label] at " .. pt(0.75 * dx, yy) .. " {" .. MON[lg(lang)][mo] .. "};"
      for d = 1, C.monthlength("gregorian", y, mo) do
        local n = G.to(y, mo, d)
        local el = E.moonphase(n + (12 - 12 - TZ.offset(z, n)) / 24)
        out[#out + 1] = moondisc((d + 0.5) * dx, yy, r, el, south)
        if ph[n] and K.bool(m.marks, true) and (ph[n] == 0 or ph[n] == 180) then
          out[#out + 1] = "\\path[astro calendar phase " .. (ph[n] == 0 and "new" or "full") .. "] " .. pt((d + 0.5) * dx, yy) .. " circle[radius=" .. f3(1.12 * r) .. "];"
        end
      end
    end
    out[#out + 1] = "\\end{scope}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Jahreskreis: Monate, Jahreszeiten, Feste, Vollmonde
  ---------------------------------------------------------------------------
  -- Zeitpunkt der Sonnenlaenge lon (Grad) nahe jd
  local function sunat(lon, jd)
    for _ = 1, 8 do
      local d = (lon - E.sun(jd) + 180) % 360 - 180
      jd = jd + d * 365.2422 / 360
    end
    return jd
  end
  A.yearcircle = guard(function(reg, date, spec, lang)
    local m = K.parse(spec).map
    local y = tonumber(K.trim(date))
    local R = K.eval(m.radius or "3.5")
    local z = zoneof(m)
    local n0, n1 = G.to(y, 1, 1), G.to(y + 1, 1, 1)
    local function ang(n) return 90 - 360 * (n - n0) / (n1 - n0) end
    local function P(a, r) return pt(r * cos(rad(a)), r * sin(rad(a))) end
    local out = { "\\begin{scope}" }
    local function sector(a, b, r1, r2, style)              -- a > b (im Uhrzeigersinn)
      out[#out + 1] = "\\path[" .. style .. "] " .. P(a, r1) .. " -- " .. P(a, r2) .. " arc[start angle=" .. f3(a) .. ",end angle=" .. f3(b) .. ",radius=" .. f3(r2) .. "] -- " .. P(b, r1) ..
        " arc[start angle=" .. f3(b) .. ",end angle=" .. f3(a) .. ",radius=" .. f3(r1) .. "] -- cycle;"
    end
    local q = {}
    for i, g in ipairs({ { 0, 3, 20 }, { 90, 6, 21 }, { 180, 9, 22 }, { 270, 12, 21 } }) do q[i] = sunat(g[1], G.to(y, g[2], g[3]) - 0.5) + 0.5 + TZ.offset(z, n0 + 1) / 24 end
    local names = lang == "de" and { "Frühling", "Sommer", "Herbst", "Winter" } or { "spring", "summer", "autumn", "winter" }
    if K.bool(m.south, false) then names = { names[3], names[4], names[1], names[2] } end
    local late = {}
    for i = 1, 4 do
      local a, b = ang(q[i]), i < 4 and ang(q[i + 1]) or ang(q[1]) - 360
      sector(a, b, 0.45 * R, 0.68 * R, "astro year season " .. ((K.bool(m.south, false) and i + 1 or i - 1) % 4 + 1))
      local c = (a + b) / 2
      late[#late + 1] = "\\node[astro year season label,rotate=" .. f3(sin(rad(c)) >= 0 and c - 90 or c + 90) .. "] at " .. P(c, 0.565 * R) .. " {" .. names[i] .. "};"
      out[#out + 1] = "\\draw[astro year solstice] " .. P(a, 0.45 * R) .. " -- " .. P(a, R) .. ";"
      local _, mo, d = G.from(floor(q[i]))
      if K.bool(m["season dates"], true) then out[#out + 1] = "\\node[astro year date] at " .. P(a, 0.33 * R) .. " {" .. datetext(y, mo, d, lang, nil, "short") .. "};" end
    end
    for _, t in ipairs(late) do out[#out + 1] = t end
    for mo = 1, 12 do
      local a, b = ang(G.to(y, mo, 1)), mo < 12 and ang(G.to(y, mo + 1, 1)) or -270
      sector(a, b, 0.68 * R, 0.88 * R, "astro year month")
      local c = (a + b) / 2
      out[#out + 1] = "\\node[astro year month label,rotate=" .. f3(sin(rad(c)) >= 0 and c - 90 or c + 90) .. "] at " .. P(c, 0.78 * R) .. " {" .. MON[lg(lang)][mo] .. "};"
    end
    out[#out + 1] = "\\draw[astro year rim] (0,0) circle[radius=" .. f3(R) .. "];"
    for n = n0, n1 - 1 do
      local w, _, _, d = C.weekday(n), G.from(n)
      if d == 1 then out[#out + 1] = "\\draw[astro year tick] " .. P(ang(n), 0.88 * R) .. " -- " .. P(ang(n), R) .. ";"
      elseif w == 1 and K.bool(m.weeks, true) then out[#out + 1] = "\\draw[astro year week] " .. P(ang(n), 0.95 * R) .. " -- " .. P(ang(n), R) .. ";" end
    end
    if K.bool(m.moon, true) then
      for n, p in pairs(phases(n0, n1 - 1, z)) do
        if n >= n0 and n < n1 and (p == 180 or p == 0) then
          out[#out + 1] = "\\path[astro calendar moon " .. (p == 180 and "light" or "dark") .. ",astro calendar moon rim] " .. P(ang(n + 0.5), 0.915 * R) .. " circle[radius=" .. f3(0.022 * R) .. "];"
        end
      end
    end
    local ev = {}
    if m.holidays then
      local h = m.holidays == true and "" or tostring(m.holidays)
      for n, t in pairs(C.holidays(y, h ~= "true" and h or "")) do ev[n] = t[lang == "de" and 1 or 2] end
    end
    for n, t in pairs(pairsof(m.events)) do ev[n] = t end
    local ns = {}
    for n in pairs(ev) do ns[#ns + 1] = n end
    table.sort(ns)
    -- Beschriftungen mit Mindestabstand auseinanderziehen
    local pos = {}
    local gap = 0.36 / (R * 1.13) * 180 / math.pi
    for i, n in ipairs(ns) do pos[i] = ang(n + 0.5) if i > 1 then pos[i] = min(pos[i], pos[i - 1] - gap) end end
    -- das Jahresende nicht in den Januar schieben
    if #ns > 1 then
      local lim = pos[1] - 360 + gap
      for i = #ns, 2, -1 do if pos[i] < lim then pos[i] = lim end lim = pos[i] + gap end
    end
    for i, n in ipairs(ns) do
      local a, b = ang(n + 0.5), pos[i]
      out[#out + 1] = "\\draw[astro year event line] " .. P(a, R) .. " -- " .. P(b, 1.1 * R) .. ";"
      out[#out + 1] = "\\path[astro year event] " .. P(a, R) .. " circle[radius=0.05];"
      local left = cos(rad(b)) < 0
      out[#out + 1] = "\\node[astro year event label,anchor=" .. (left and "east" or "west") .. ",rotate=" .. f3(left and b - 180 or b) .. "] at " .. P(b, 1.11 * R) .. " {" .. ev[n] .. "};"
    end
    out[#out + 1] = "\\node[astro calendar title] at (0,0) {" .. yeartext(y, lang) .. "};"
    out[#out + 1] = "\\end{scope}"
    return table.concat(out, "\n")
  end)

  ---------------------------------------------------------------------------
  -- Ostern
  ---------------------------------------------------------------------------
  -- Haeufigkeit der Ostertermine 22. Maerz .. 25. April im Zyklus von 5 700 000 Jahren
  local CYCLE = { 27550, 54150, 81225, 110200, 133000, 165300, 186200, 192850, 189525, 189525, 192850, 186200, 192850,
    186200, 192850, 189525, 189525, 192850, 186200, 192850, 186200, 192850, 189525, 189525, 192850, 186200, 192850,
    197400, 220400, 189525, 162450, 137750, 106400, 82650, 42000 }
  A.easterdiagram = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local cyc = K.bool(m.cycle, false)
    local cnt, total = {}, 0
    local a, b = tonumber(m.from) or 1900, tonumber(m.to) or 2199
    for i = 1, 35 do cnt[i] = 0 end
    if cyc then for i, v in ipairs(CYCLE) do cnt[i] = v / 57000 end
    else
      for y = a, b do
        local _, mo, d = G.from(C.easter(y))
        local i = (mo == 3 and d or d + 31) - 21
        cnt[i] = cnt[i] + 1
        total = total + 1
      end
    end
    local tick, lab = {}, {}
    for _, i in ipairs({ 1, 5, 10, 15, 20, 25, 30, 35 }) do
      local d = 21 + i
      tick[#tick + 1] = i
      lab[#lab + 1] = d <= 31 and datetext(2027, 3, d, lang, nil, "short") or datetext(2027, 4, d - 31, lang, nil, "short")
    end
    local c = {}
    for i = 1, 35 do c[i] = "(" .. i .. "," .. f3(cnt[i]) .. ")" end
    return "\\begin{axis}[astro axis, width=" .. (m.width or "12cm") .. ", height=" .. (m.height or "5.5cm") .. ", ybar, bar width=" .. (m["bar width"] or "5pt") ..
      ", xmin=0, xmax=36, ymin=0, xtick={" .. table.concat(tick, ",") .. "}, xticklabels={{" .. table.concat(lab, "},{") .. "}}, ylabel={" ..
      (cyc and L(lang, "Häufigkeit in \\%", "frequency in \\%") or L(lang, "Anzahl der Jahre", "number of years")) .. "}, xlabel={" .. L(lang, "Ostersonntag", "Easter Sunday") ..
      (cyc and "" or " " .. a .. "--" .. b) .. "}, enlarge x limits=false]\n\\addplot[astro calendar bar] coordinates {" .. table.concat(c, " ") .. "};\n\\end{axis}"
  end)
  local FEAST = { ashwednesday = -46, carnival = -48, palmsunday = -7, maundythursday = -3, goodfriday = -2, sunday = 0, monday = 1, ascension = 39, whitsunday = 49, whitmonday = 50, corpuschristi = 60 }
  A.easter = guard(function(reg, year, field, lang)
    local y = tonumber(K.trim(year))
    field = K.trim(field)
    local short = false
    local f = field:match("^(.-)%s*,%s*short$")
    if f then field, short = f, true end
    if field == "short" then field, short = "sunday", true end
    local n
    if field == "julian" or field == "orthodox" then n = C.easterjulian(y)
    elseif field == "advent" then n = G.to(y, 12, 25) n = n - (C.weekday(n) == 0 and 7 or C.weekday(n)) - 21
    elseif field == "fullmoon" then
      -- zyklischer Ostervollmond: 21. Maerz + h (mit den beiden Ausnahmen)
      local s = C.eastersteps(y)
      n = G.to(y, 3, 21) + s.h - ((s.h == 29 or (s.h == 28 and s.a > 10)) and 1 or 0)
    elseif FEAST[field] then n = C.easter(y) + FEAST[field]
    else error("Feld '" .. field .. "' unbekannt", 0) end
    local yy, mo, d = G.from(n)
    return datetext(yy, mo, d, lang, nil, short and "short" or nil)
  end)
  A.eastersteps = guard(function(reg, year, spec, lang)
    local y = tonumber(K.trim(year))
    local m = K.parse(spec).map
    local s = C.eastersteps(y)
    local blank = K.bool(m.blank, false)
    local r = {}
    local function row(k, f, t)
      local v = tostring(s[k])
      if blank then v = "\\astrocalendarblank{" .. v .. "}" end
      r[#r + 1] = "$" .. k .. "$&$" .. f .. "$&" .. v .. "&" .. t
    end
    row("a", y .. " \\bmod 19", L(lang, "Stellung im Mondzirkel", "place in the lunar cycle"))
    row("b", "\\lfloor " .. y .. "/100\\rfloor", L(lang, "Jahrhundert", "century"))
    row("c", y .. " \\bmod 100", L(lang, "Jahr im Jahrhundert", "year of the century"))
    row("d", "\\lfloor b/4\\rfloor", L(lang, "Schaltregel der Jahrhunderte", "century leap rule"))
    row("e", "b \\bmod 4", "")
    row("f", "\\lfloor (b+8)/25\\rfloor", L(lang, "Mondgleichung", "lunar correction"))
    row("g", "\\lfloor (b-f+1)/3\\rfloor", "")
    row("h", "(19a+b-d-g+15) \\bmod 30", L(lang, "Tage vom 21.\\,3. bis zum Vollmond", "days from March 21 to the full moon"))
    row("i", "\\lfloor c/4\\rfloor", L(lang, "Schaltjahre im Jahrhundert", "leap years of the century"))
    row("k", "c \\bmod 4", "")
    row("l", "(32+2e+2i-h-k) \\bmod 7", L(lang, "Tage bis zum Sonntag", "days to Sunday"))
    row("m", "\\lfloor (a+11h+22l)/451\\rfloor", L(lang, "Ausnahmen", "exceptions"))
    local _, mo, d = G.from(C.easter(y))
    local v = datetext(y, mo, d, lang)
    r[#r + 1] = "\\hline\\multicolumn{2}{@{}l}{" .. L(lang, "Ostersonntag: 22.\\,März$\\;+\\;h+l-7m$", "Easter Sunday: March 22$\\;+\\;h+l-7m$") .. "}&\\multicolumn{2}{l@{}}{" .. (blank and "\\astrocalendarblank{" .. v .. "}" or "\\textbf{" .. v .. "}") .. "}"
    return "\\begin{tabular}{@{}lllp{5.4cm}@{}}\\hline " .. table.concat(r, "\\\\ ") .. "\\\\\\hline\\end{tabular}"
  end)

  ---------------------------------------------------------------------------
  -- Schaltregeln: Datum der Maerz-Tag-und-Nacht-Gleiche ueber die Jahre
  ---------------------------------------------------------------------------
  local function marchequinox(y)                            -- Meeus, Tab. 27.A/B (Mittelwert)
    if y >= 1000 then
      local t = (y - 2000) / 1000
      return 2451623.80984 + 365242.37404 * t + 0.05169 * t ^ 2 - 0.00411 * t ^ 3 - 0.00057 * t ^ 4
    end
    local t = y / 1000
    return 1721139.29189 + 365242.13740 * t + 0.06134 * t ^ 2 + 0.00111 * t ^ 3 - 0.00071 * t ^ 4
  end
  A.leapdrift = guard(function(reg, spec, lang)
    local m = K.parse(spec).map
    local a, b = tonumber(m.from) or 1600, tonumber(m.to) or 2400
    local cals = {}
    for x in tostring(m.calendars or "gregorian"):gmatch("%a+") do cals[#cals + 1] = x end
    local st = max(1, floor((b - a) / 1200))
    local plots, lo, hi = {}, 1e9, -1e9
    for i, c in ipairs(cals) do
      local pts = {}
      for y = a, b, st do
        local e = marchequinox(y)
        local v
        if c == "none" then v = e - (2451544.5 + 365 * (y - 2000)) - 59 + 1
          v = v - 0
        else
          if not C.calendars[c] or (c ~= "gregorian" and c ~= "julian") then error("Kalender '" .. c .. "' nicht moeglich", 0) end
          v = e - (C.calendars[c].to(y, 3, 1) - 0.5) + 1
        end
        lo, hi = min(lo, v), max(hi, v)
        pts[#pts + 1] = "(" .. y .. "," .. string.format("%.4f", v) .. ")"
      end
      plots[#plots + 1] = "\\addplot[astro calendar drift " .. i .. "] coordinates {" .. table.concat(pts, " ") .. "};\n\\addlegendentry{" ..
        (c == "gregorian" and L(lang, "gregorianisch", "Gregorian") or (c == "julian" and L(lang, "julianisch", "Julian") or L(lang, "ohne Schaltjahre", "no leap years"))) .. "}"
    end
    local span = hi - lo
    local s = span < 5 and 1 or (span < 12 and 2 or (span < 40 and 5 or 20))
    local tk, lab = {}, {}
    for d = math.floor(lo / s) * s, math.ceil(hi / s) * s, s do
      tk[#tk + 1] = d
      local _, mo, dd = G.from(G.to(2027, 3, 1) + d - 1)
      lab[#lab + 1] = datetext(2027, mo, dd, lang, nil, "short")
    end
    return "\\begin{axis}[astro axis, width=" .. (m.width or "12cm") .. ", height=" .. (m.height or "6cm") .. ", xmin=" .. a .. ", xmax=" .. b ..
      ", xticklabel style={/pgf/number format/1000 sep=}, ytick={" .. table.concat(tk, ",") .. "}, yticklabels={{" .. table.concat(lab, "},{") .. "}}, ymajorgrids, xlabel={" .. L(lang, "Jahr", "year") ..
      "}, ylabel={" .. L(lang, "Frühlingsanfang", "March equinox") .. "}, legend pos=" .. (m["legend pos"] or "north east") .. (#cals == 1 and ", every axis legend/.append style={draw=none,fill=none,opacity=0}" or "") .. "]\n" ..
      table.concat(plots, "\n") .. "\n\\end{axis}"
  end)

  ---------------------------------------------------------------------------
  -- Ein Datum in verschiedenen Kalendern
  ---------------------------------------------------------------------------
  local CNAME = { gregorian = { "gregorianisch", "Gregorian" }, julian = { "julianisch", "Julian" }, islamic = { "islamisch (tabellarisch)", "Islamic (tabular)" },
    hebrew = { "jüdisch", "Hebrew" }, persian = { "persisch", "Persian" }, coptic = { "koptisch", "Coptic" }, ethiopic = { "äthiopisch", "Ethiopian" },
    indian = { "indisch (Saka)", "Indian (Saka)" }, republican = { "französisch-revolutionär", "French Republican" }, maya = { "Maya", "Maya" },
    jd = { "Julianische Tageszahl", "Julian day number" }, mjd = { "modifiziertes JD", "modified JD" }, iso = { "ISO-Woche", "ISO week" } }
  local function roman(n)
    local r = ""
    for _, p in ipairs({ { 1000, "M" }, { 900, "CM" }, { 500, "D" }, { 400, "CD" }, { 100, "C" }, { 90, "XC" }, { 50, "L" }, { 40, "XL" }, { 10, "X" }, { 9, "IX" }, { 5, "V" }, { 4, "IV" }, { 1, "I" } }) do
      while n >= p[1] do r, n = r .. p[2], n - p[1] end
    end
    return r
  end
  local function incalendar(c, n, lang)
    if c == "maya" then local a, b, d = C.maya(n) return a .. ", " .. b .. ", " .. d end
    if c == "jd" then return tostring(n) end
    if c == "mjd" then return tostring(n - 2400001) end
    if c == "iso" then local a, b, d = C.isoweek(n) return string.format("%d-W%02d-%d", a, b, d) end
    local q = C.calendars[c]
    if not q then error("Kalender '" .. c .. "' unbekannt", 0) end
    local y, m, d = q.from(n)
    if not y then return "--" end
    if c == "republican" then
      if m == 13 then return d .. ".~" .. L(lang, "Ergänzungstag", "complementary day") .. "~" .. roman(y) end
      return d .. "~" .. q.months.de[m] .. "~" .. roman(y)
    end
    if c == "hebrew" and m == 12 and C.hleap(y) then return d .. (lang == "de" and ".~" or "~") .. "Adar I~" .. y end
    return datetext(y, m, d, lang, q.months)
  end
  A.caldate = guard(function(reg, date, field, lang)
    local n = daynumber(date)
    field = K.trim(field)
    if field == "weekday" then return DAY[lg(lang)][C.weekday(n)] end
    if field == "week" then local _, w = C.isoweek(n) return tostring(w) end
    if field == "dayofyear" then local y = G.from(n) return tostring(n - G.to(y, 1, 1) + 1) end
    if field == "short" then local y, m, d = G.from(n) return datetext(y, m, d, lang, nil, "short") end
    if field == "raw" then return tostring(n) end
    return incalendar(field, n, lang)
  end)
  -- Datum eines anderen Kalenders -> gregorianisch
  A.fromcalendar = guard(function(reg, date, cal, lang)
    local c = C.calendars[K.trim(cal)]
    if not c then error("Kalender '" .. cal .. "' unbekannt", 0) end
    local y, m, d = K.trim(date):match("^(%-?%d+)%-(%d+)%-(%d+)$")
    if not y then error("Datum '" .. date .. "' nicht lesbar", 0) end
    local n = c.to(tonumber(y), tonumber(m), tonumber(d))
    local a, b, e = G.from(n)
    return datetext(a, b, e, lang)
  end)
  A.datespan = guard(function(reg, a, b) return tostring(daynumber(b) - daynumber(a)) end)
  A.calendartable = guard(function(reg, date, spec, lang)
    local m = K.parse(spec).map
    local n = daynumber(date)
    local list = {}
    for x in tostring(m.calendars or "gregorian; julian; islamic; hebrew; persian; coptic; ethiopic; indian; republican; maya; iso; jd"):gmatch("[%a]+") do list[#list + 1] = x end
    local r = {}
    for _, c in ipairs(list) do
      if not CNAME[c] then error("Kalender '" .. c .. "' unbekannt", 0) end
      r[#r + 1] = CNAME[c][lang == "de" and 1 or 2] .. "&" .. incalendar(c, n, lang)
    end
    return "\\begin{tabular}{@{}ll@{}}\\hline\\multicolumn{2}{@{}l@{}}{\\textbf{" .. DAY[lg(lang)][C.weekday(n)] .. ", " .. incalendar("gregorian", n, lang) .. "}}\\\\\\hline " .. table.concat(r, "\\\\ ") .. "\\\\\\hline\\end{tabular}"
  end)
  -- Wochentag nach Gauss
  A.weekdaysteps = guard(function(reg, date, spec, lang)
    local bl = K.bool(K.parse(spec).map.blank, false)
    local n = daynumber(date)
    local y, m, d = G.from(n)
    local yy = m <= 2 and y - 1 or y
    local mm = (m + 9) % 12 + 1
    local c, j = floor(yy / 100), yy % 100
    local t = floor(2.6 * mm - 0.2 + 1e-9)
    local s = d + t + j + floor(j / 4) + floor(c / 4) - 2 * c
    local w = s % 7
    local function v(x) return bl and "\\astrocalendarblank{" .. x .. "}" or tostring(x) end
    local r = {
      L(lang, "Tag", "day") .. "&$d=" .. d .. "$&" .. v(d),
      L(lang, "Monat ab März gezählt", "month counted from March") .. "&$\\lfloor 2{" .. (lang == "de" and "," or ".") .. "}6\\cdot " .. mm .. "-0{" .. (lang == "de" and "," or ".") .. "}2\\rfloor$&" .. v(t),
      L(lang, "Jahr im Jahrhundert", "year of the century") .. (m <= 2 and L(lang, " (Vorjahr)", " (previous year)") or "") .. "&$" .. j .. "+\\lfloor " .. j .. "/4\\rfloor$&" .. v(j + floor(j / 4)),
      L(lang, "Jahrhundert", "century") .. "&$\\lfloor " .. c .. "/4\\rfloor-2\\cdot " .. c .. "$&" .. v("$" .. floor(c / 4) - 2 * c .. "$"),
      "\\hline " .. L(lang, "Summe", "sum") .. "&&" .. v("$" .. s .. "$"),
      L(lang, "Rest bei Teilung durch 7", "remainder modulo 7") .. "&$" .. (bl and "" or s) .. "\\bmod 7$&" .. v(w .. "~(" .. DAY[lg(lang)][w] .. ")") }
    return "\\begin{tabular}{@{}lll@{}}\\hline " .. table.concat(r, "\\\\ ") .. "\\\\\\hline\\end{tabular}"
  end)
  A.holidaytable = guard(function(reg, year, spec, lang)
    local m = K.parse(spec).map
    local y = tonumber(K.trim(year))
    local r, ns = {}, {}
    local h = C.holidays(y, tostring(m.state or ""))
    for n in pairs(h) do ns[#ns + 1] = n end
    table.sort(ns)
    for _, n in ipairs(ns) do
      local a, b, c = G.from(n)
      r[#r + 1] = dayshort(C.weekday(n), lang) .. "&" .. datetext(a, b, c, lang, nil, "short") .. "&" .. h[n][lang == "de" and 1 or 2]
    end
    return "\\begin{tabular}{@{}lrl@{}}\\hline " .. table.concat(r, "\\\\ ") .. "\\\\\\hline\\end{tabular}"
  end)
end
