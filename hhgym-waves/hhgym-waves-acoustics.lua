-- hhgym-waves-acoustics.lua -- Bibliothek acoustics: Schallpegel, Hoerflaeche, Schwebung, Kundtsches Rohr
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Beschreibung sound = point | line (Schallquelle); f(x,t) ist der Pegel im Abstand x.
-- Beschriftungen stehen in L (deutsch, englisch); die Sprache kommt als Option lang.
return function(T)
local K, D, W, R = T.K, T.D, T.W, T.R
local A, N = require("hhgym-waves-calc-acoustics"), require("hhgym-cas-num")
local warn, num, fmt, quantity, sty, cmd = R.warn, R.num, K.fmt, T.quantity, T.sty, T.cmd
local pi, sin, cos, sqrt, abs, log = math.pi, math.sin, math.cos, math.sqrt, math.abs, math.log
local max, min, floor, ceil = math.max, math.min, math.floor, math.ceil
local function lg(x) return log(x, 10) end
local function none() return {} end

for k in pairs(D.set("sound;level;levels;power;distance;space")) do T.known[k] = true end

------------------------------------------------------------------------
-- 1. Schallquelle
------------------------------------------------------------------------
function T.kinds.sound(m)
  local line = m.sound == "line"
  if m.sound ~= true and m.sound ~= "point" and not line then warn("sound=" .. tostring(m.sound) .. " unbekannt (point, line)") end
  local list = R.list(m.levels)
  -- Flaeche, auf die sich die Leistung verteilt (Linie: je Meter)
  local part = m.space == "half" and 0.5 or 1
  local r1 = quantity(m.distance, 1)
  local function area(r) return part * (line and 2 * pi * r or 4 * pi * r * r) end
  local P = quantity(m.power)
  local L1 = #list > 0 and A.total(list) or m.level and quantity(m.level)
  if P then L1 = A.level(P / area(r1)) elseif not L1 then L1 = 80 end
  P = A.intensity(L1) * area(r1)
  local slope = line and 10 or 20
  local function L(r) return L1 - slope * lg(max(r, 1e-9) / r1) end
  local o = { kind = "sound", A = L1, hx = r1 / 4, ht = 1, breaksx = none, breakst = none, xmin = 1e-3 * r1 }
  function o.f(x) return L(x) end
  function o.values(key)
    local q, at = key:match("^(.-)%s+at%s+(.+)$")
    if q then
      local r = quantity(at, 1)
      if q == "level" then return L(r) elseif q == "intensity" then return A.intensity(L(r))
      elseif q == "pressure" then return A.pressure(L(r)) end
      return
    end
    q = key:match("^distance for%s+(.+)$")
    if q then return r1 * 10 ^ ((L1 - num(q, L1)) / slope) end
    if key == "level" or key == "total level" then return L1 end
    if key == "power" then return P end
    if key == "power level" then return 10 * lg(P / 1e-12) end
  end
  return o
end

------------------------------------------------------------------------
-- 2. Texte
------------------------------------------------------------------------
local texts = {
  de = { threshold = "Hörschwelle", pain = "Schmerzgrenze", speech = "Sprache", music = "Musik", f = "Frequenz in Hz",
    L = "Schallpegel in dB", beats = "Schwebung", rough = "rauer Klang", two = "zwei Töne", df = "Unterschied der Frequenzen in Hz",
    levels = { { 0, "Hörschwelle" }, { 20, "Blätterrauschen" }, { 30, "Flüstern" }, { 40, "ruhige Wohnung" }, { 60, "Gespräch" },
      { 75, "Straßenverkehr" }, { 85, "Gehörschutz im Beruf" }, { 100, "Motorsäge" }, { 110, "Rockkonzert" }, { 125, "Schmerzgrenze" } } },
  en = { threshold = "threshold of hearing", pain = "threshold of pain", speech = "speech", music = "music", f = "frequency in Hz",
    L = "sound level in dB", beats = "beats", rough = "rough sound", two = "two tones", df = "difference of the frequencies in Hz",
    levels = { { 0, "threshold of hearing" }, { 20, "rustling leaves" }, { 30, "whispering" }, { 40, "quiet room" }, { 60, "conversation" },
      { 75, "road traffic" }, { 85, "ear protection at work" }, { 100, "chain saw" }, { 110, "rock concert" }, { 125, "threshold of pain" } } } }
local function language(m) return texts[m.lang] or texts.de end

------------------------------------------------------------------------
-- 3. Hoerflaeche
------------------------------------------------------------------------
local K_hear = D.set("width;height;phon;pain;threshold;speech;music;points;labels;grid;center;solution;lang;levels;contour labels")
function cmd.hearing(q)
  local out = T.out
  local m, rest = D.split(q.opts, K_hear)
  local tx = language(m)
  local w, h = num(m.width, 10), num(m.height, 6.5)
  local la, lb = R.range(m.levels)
  la, lb = la or -10, lb or 130
  local function X(f) return w * lg(f / 20) / 3 end
  local function Y(l) return h * (l - la) / (lb - la) end
  out:open("shift={" .. out:co(R.point(m.center) or { 0, 0 }) .. "},x=1cm,y=1cm")
  local on = function(k, d) return K.bool(m[k], d) end
  local names = on("labels", true)
  if on("grid", true) then
    for e = 1, 4 do for d = 1, 9 do
      local f = d * 10 ^ e
      if f > 20 and f < 20000 then out:line(d == 1 and "wave hearing grid,wave hearing major" or "wave hearing grid", { X(f), 0 }, { X(f), h }) end
    end end
    for l = ceil(la / 10) * 10, lb, 10 do
      if l > la and l < lb then out:line(l % 20 == 0 and "wave hearing grid,wave hearing major" or "wave hearing grid", { 0, Y(l) }, { w, Y(l) }) end
    end
  end
  local function area(key, f1, f2, l1, l2)
    if not on(key, true) then return end
    local cx, cy, a, b = (X(f1) + X(f2)) / 2, Y((l1 + l2) / 2), (X(f2) - X(f1)) / 2, (Y(l2) - Y(l1)) / 2
    out:emit(("\\path[wave hearing %s] (%s,%s) ellipse[x radius=%s,y radius=%s];"):format(key, fmt(cx), fmt(cy), fmt(a), fmt(b)))
    if names then out:node("wave hearing label", key == "music" and { cx, cy + 0.75 * b } or { cx - 0.55 * a, cy }, tx[key]) end
  end
  out:open("")
  out:emit(("\\clip (0,0) rectangle (%s,%s);"):format(fmt(w), fmt(h)))
  area("music", 45, 12000, 25, 100)
  area("speech", 130, 6500, 40, 72)
  local function curve(style, f, f1, f2)
    out:run(style, D.graph(function(x) return Y(f(20 * 10 ^ (3 * x / w))) end, X(f1), X(f2), w / 60))
  end
  local ph = m.phon == nil and { 20, 40, 60, 80 } or m.phon == "none" and {} or R.list(m.phon)
  for _, p in ipairs(ph) do
    if p < 20 or p > 90 then warn("phon=" .. fmt(p) .. ": ISO 226 gilt von 20 bis 90 phon") end
    curve(sty("wave hearing contour", rest), function(f) return A.contour(p, f) end, A.fmin, A.fmax)
  end
  if on("threshold", true) then curve("wave hearing threshold", A.threshold, 20, 18000) end
  local pain = m.pain == nil and 125 or m.pain ~= "false" and m.pain ~= "none" and num(m.pain, 125)
  if pain then out:line("wave hearing pain", { 0, Y(pain) }, { w, Y(pain) }) end
  out.bb = { 0, 0, w, h }
  out:close()
  if K.bool(m["contour labels"], names) then
    for _, p in ipairs(ph) do
      out:node("wave hearing contour label", { X(1000), Y(A.contour(p, 1000)) }, "\\wvnum{" .. fmt(p) .. "}\\,phon")
    end
  end
  if names then
    if on("threshold", true) then out:node("wave hearing label,anchor=north west", { X(36), Y(A.threshold(100)) }, tx.threshold) end
    if pain then out:node("wave hearing label,anchor=north west", { 0.1, Y(pain) }, tx.pain) end
  end
  out:rect("wave frame", 0, 0, w, h)
  for _, f in ipairs({ 20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000 }) do
    out:line("wave tick", { X(f), 0 }, { X(f), -0.07 })
    out:node("wave tick label,below", { X(f), -0.07 }, "$" .. (f >= 1000 and "\\wvnum{" .. fmt(f / 1000) .. "}\\,\\mathrm{k}" or fmt(f)) .. "$")
  end
  for l = ceil(la / 20) * 20, lb, 20 do
    out:line("wave tick", { 0, Y(l) }, { -0.07, Y(l) })
    out:node("wave tick label,left", { -0.07, Y(l) }, "$" .. fmt(l) .. "$")
  end
  out:node("wave axis label,below", { w / 2, -0.4 }, tx.f)
  out:node("wave axis label,rotate=90,above", { -0.55, h / 2 }, tx.L)
  -- eigene Punkte {Frequenz, Pegel, Text}
  local pts = K.splittop(m.points and K.stripbraces(m.points) or "")
  if pts[1] and not pts[1]:match("^%s*{") then pts = { table.concat(pts, ",") } end     -- ein einzelner Punkt
  for i, p in ipairs(pts) do
    local e = K.splittop(K.stripbraces(K.trim(p)))
    if e[2] then
      local z = { X(max(20, quantity(e[1], 1000))), Y(num(e[2], 0)) }
      out:node("wave dot,wave hearing point", z)
      if e[3] then out:node("wave hearing label,right", z, K.stripbraces(K.trim(e[3]))) end
      out:coordinate("tone-" .. i, z)
    end
  end
  out:close()
end

------------------------------------------------------------------------
-- 4. Pegelleiter
------------------------------------------------------------------------
local K_lev = D.set("items;height;width;max;center;intensity;solution;lang;bars;mark")
function cmd.levels(q)
  local out = T.out
  local m, rest = D.split(q.opts, K_lev)
  local tx = language(m)
  local h, w, top = num(m.height, 7), num(m.width, 0.6), num(m.max, 130)
  local L = {}
  if q.args[1] and K.trim(q.args[1]) ~= "" then
    for _, p in ipairs(K.splittop(q.args[1])) do
      local e = K.splittop(K.stripbraces(K.trim(p)))
      L[#L + 1] = { num(e[1], 0), e[2] and K.stripbraces(K.trim(table.concat(e, ",", 2))) or "" }
    end
  else L = tx.levels end
  out:open("shift={" .. out:co(R.point(m.center) or { 0, 0 }) .. "},x=1cm,y=1cm")
  local function Y(l) return h * l / top end
  local n = 26
  for i = 1, n do
    local l = (i - 0.5) / n
    local s = l < 0.5 and ("wavelevellow!%d!wavelevelmid"):format(floor(100 - 200 * l + 0.5)) or
      ("wavelevelmid!%d!wavelevelhigh"):format(floor(200 - 200 * l + 0.5))
    out:rect("fill=" .. s, 0, h * (i - 1) / n, w, min(h, h * (i + 0.05) / n))
  end
  out:rect("wave frame", 0, 0, w, h)
  for l = 0, top, 10 do
    out:line("wave tick", { 0, Y(l) }, { l % 20 == 0 and -0.12 or -0.07, Y(l) })
    if l % 20 == 0 then
      out:node("wave tick label,left", { -0.12, Y(l) }, "$" .. fmt(l) .. "$" .. (l == 0 and "" or ""))
      if m.intensity then
        out:node("wave tick label,left", { -0.75, Y(l) }, "$10^{" .. fmt(l / 10 - 12) .. "}$")
      end
    end
  end
  out:node("wave tick label,above left", { 0, h }, "dB")
  if m.intensity then out:node("wave tick label,above left", { -0.72, h }, "$\\mathrm{W/m^2}$") end
  -- Texte rechts, bei Enge nach oben geschoben
  table.sort(L, function(a, b) return a[1] < b[1] end)
  local last = -1
  for _, e in ipairs(L) do
    local y = Y(e[1])
    local z = max(y, last + 0.42)
    last = z
    out:poly("wave level pointer", { { w, y }, { w + 0.18, y }, { w + 0.38, z }, { w + 0.48, z } })
    out:node(sty("wave level label", rest), { w + 0.48, z }, "\\wvnum{" .. fmt(e[1]) .. "}\\,dB\\enspace " .. e[2])
  end
  if m.mark then
    for _, l in ipairs(R.list(m.mark)) do out:line("wave level mark", { -0.1, Y(l) }, { w + 0.1, Y(l) }) end
  end
  out:close()
end

------------------------------------------------------------------------
-- 5. Schwebung hoeren
------------------------------------------------------------------------
local K_zone = D.set("width;height;max;marks;center;labels;solution;lang")
function cmd.beatzones(q)
  local out = T.out
  local m, rest = D.split(q.opts, K_zone)
  local tx = language(m)
  local f = quantity(q.args[1], 440)
  local g = A.criticalband(f)
  local top = quantity(m.max, ceil(1.6 * g / 20) * 20)
  local w, h = num(m.width, 10), num(m.height, 0.8)
  local function X(d) return w * d / top end
  out:open("shift={" .. out:co(R.point(m.center) or { 0, 0 }) .. "},x=1cm,y=1cm")
  local cut = { 0, min(top, 15), min(top, g), top }
  for i, k in ipairs({ "beats", "rough", "two" }) do
    if cut[i + 1] > cut[i] then
      out:rect(sty("wave zone " .. i, rest), X(cut[i]), 0, X(cut[i + 1]), h)
      if K.bool(m.labels, true) then
        out:node("wave zone label" .. (i == 1 and ",above" or ""), { X((cut[i] + cut[i + 1]) / 2), i == 1 and h or h / 2 }, tx[k])
      end
    end
  end
  out:rect("wave frame", 0, 0, w, h)
  local st = 10
  while top / st > 10 do st = st == 10 and 20 or st == 20 and 50 or st * 2 end
  for d = 0, top, st do
    out:line("wave tick", { X(d), 0 }, { X(d), -0.08 })
    out:node("wave tick label,below", { X(d), -0.08 }, "$" .. fmt(d) .. "$")
  end
  out:node("wave axis label,below", { w / 2, -0.4 }, tx.df)
  for _, d in ipairs(R.list(m.marks, quantity)) do
    out:line("wave zone mark", { X(d), -0.05 }, { X(d), h + 0.15 })
  end
  out:close()
end

-- Tondatei neben dem Dokument
local K_snd = D.set("duration;rate;volume;text;file;at;start;lang;solution")
function cmd.sound(q)
  local m, rest = D.split(q.opts, K_snd)
  if K.trim(rest) ~= "" then warn("\\waveSound: '" .. rest .. "' unbekannt") end
  local o = T.get(q)
  if not o then return end
  local d, rate = quantity(m.duration, 2), max(4000, min(48000, floor(num(m.rate, 22050))))
  if d > 60 then warn("\\waveSound: hoechstens 60 s") d = 60 end
  local x, t0 = T.placeof(o, m.at), quantity(m.start, 0)
  local file = m.file and tostring(m.file) or q.outfile:gsub("%.tex$", "")
  if not file:find("%.wav$") then file = file .. ".wav" end
  if not A.wav(file, function(t) return o.f(x, t0 + t) end, d, rate, { volume = num(m.volume, 0.8) }) then
    warn("Tondatei " .. file .. " nicht schreibbar") return end
  T.out:emit("\\wvSoundLink{" .. file .. "}{" .. (m.text and m.text ~= true and m.text or "\\wvSoundIcon") .. "}%")
end

------------------------------------------------------------------------
-- 6. Kundtsches Rohr
------------------------------------------------------------------------
local K_kun = D.set("height;dust;grains;ripples;measure;label;speaker;piston;curve;seed;center;solution;lang")
function cmd.kundt(q)
  local out = T.out
  local o = T.get(q)
  if not o then return end
  local m, rest = D.split(q.opts, K_kun)
  if not (o.linear and o.resonator == "pipe") then warn("\\waveKundt braucht resonator=pipe (Bibliothek modes)") return end
  local on = function(k, d) return K.bool(m[k], d) end
  local L, h = o.length, num(m.height, 1.2) / 2
  local top = 1e-9
  for i = 0, 200 do top = max(top, W.envelope(o, L * i / 200, 0)) end
  local e = function(x) return min(1, W.envelope(o, x, 0) / top) end
  local c = R.point(m.center) or { 0, 0 }
  out:open("shift={" .. out:co(c) .. "},y=1cm")
  out:rect(sty("wave kundt tube", rest), 0, -h, L, h)
  local kn = W.nodes(o, 0, L, 0)
  if on("dust", true) then
    -- der Staub sammelt sich, wo die Luft ruht: Haeufchen an den Knoten der Auslenkung
    local H = 0.75 * h
    local y = function(x) return -h + 0.03 + H * (1 - e(x)) ^ 3 end
    local run = D.graph(y, 0, L, L / (24 * max(1, #kn)))
    out:path("wave dust", out:runstr(run) .. out.p .. "L" .. out:xy(L, -h) .. out.p .. "L" .. out:xy(0, -h) .. out.p .. "Z")
    if on("grains", true) then
      local z = N.rng(num(m.seed, 1)).uniform
      for _ = 1, 400 do
        local x = L * z()
        local r = (1 - e(x)) ^ 3
        if z() < r then
          out:node("wave grain", { x, -h + 0.03 + H * r * (0.3 + 0.95 * z()) })
        end
      end
    end
    if on("ripples", true) then       -- feine Rippen an den Baeuchen
      local n = floor(L / (L / max(1, #kn) / 26))
      for i = 1, n - 1 do
        local x = L * i / n
        local a = e(x)
        if a > 0.55 then out:line("wave ripple", { x, -h }, { x, -h + 0.28 * h * (a - 0.45) }) end
      end
    end
  end
  if m.curve then
    for _, s in ipairs({ 1, -1 }) do
      out:run("wave resonator envelope", D.graph(function(x) return s * 0.8 * h * e(x) end, 0, L, L / (24 * max(1, #kn)), (function()
        local b = {} for i, p in ipairs(kn) do b[i] = p.x end return b end)()))
    end
  end
  -- Membran links, Stempel rechts
  if on("speaker", true) then
    out:emit(("\\path[wave speaker] (0,%s) -- ([xshift=-0.35cm]0,%s) -- ([xshift=-0.35cm]0,%s) -- (0,%s) -- cycle ([xshift=-0.6cm]0,%s) rectangle ([xshift=-0.35cm]0,%s);"):format(
      fmt(-0.85 * h), fmt(-0.35 * h), fmt(0.35 * h), fmt(0.85 * h), fmt(-0.35 * h), fmt(0.35 * h)))
    out:emit("\\path ([xshift=-0.62cm]0,0);")
  end
  if on("piston", o.right == "fixed") then
    out:emit(("\\path[wave kundt piston] (%s,%s) rectangle ([xshift=0.14cm]%s,%s) ([xshift=0.14cm]%s,-0.05) rectangle ([xshift=0.9cm]%s,0.05);"):format(
      fmt(L), fmt(-0.97 * h), fmt(L), fmt(0.97 * h), fmt(L), fmt(L)))
  end
  if on("measure", true) and #kn >= 2 then
    local i = max(1, floor(#kn / 2))
    local a, b = kn[i].x, kn[i + 1].x
    local y = -h - 0.3
    out:line("wave measure line", { a, -h }, { a, y - 0.05 })
    out:line("wave measure line", { b, -h }, { b, y - 0.05 })
    out:line("wave measure", { a, y }, { b, y })
    out:node("wave measure label,below", { (a + b) / 2, y }, m.label and m.label ~= true and m.label or "$\\lambda/2$")
  end
  for i, p in ipairs(kn) do out:coordinate("heap-" .. i, { p.x, -h }) end
  out:close()
end
end
