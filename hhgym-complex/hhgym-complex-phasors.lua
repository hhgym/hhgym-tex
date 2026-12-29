-- hhgym-complex-phasors.lua -- Bibliothek phasors: Wechselstromkreis
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Bilder: cplxPhasors (Zeiger und Kurven, in cm), cplxImpedance, cplxLocusCurve, cplxACPower (Zahlenebene)
-- Texte: cplxImpedanceSteps, cplxACPowerSteps
return function(T)
local K, R, G, Pl, warn = T.K, T.R, T.G, T.Pl, T.warn
local N, Cf = require("hhgym-complex-calc-network"), require("hhgym-complex-calc-conformal")
local X, S0 = T.geo, T.maps
local at = T.parts.at
local abs, min, max, cos, sin, sqrt, rad, deg, floor, pi, atan, huge = math.abs, math.min, math.max, math.cos, math.sin, math.sqrt, math.rad, math.deg, math.floor, math.pi, math.atan, math.huge
local function fail(s) error({ s }, 0) end
local function hypot(x, y) return sqrt(x * x + y * y) end

------------------------------------------------------------------------
-- Zahlen mit Einheit
------------------------------------------------------------------------
local units = { Ohm = "\\Omega" }
local function unittex(p, unit)
  local u = units[unit] or "\\mathrm{" .. unit .. "}"
  if p == "" then return unit == "" and "" or "\\," .. u end
  return "\\," .. (p == "u" and "\\mu" or "\\mathrm{" .. p .. "}") .. u
end
local function comma(s, C) return C.lang == "en" and s or (s:gsub("%.", function() return "{,}" end)) end
local function digits(m) return max(1, min(9, floor(R.num(m["significant digits"], 3)))) end
local function quantity(x, unit, C, m)                          -- Formel, genau?
  if abs(x) < 1e-11 then x = 0 end
  local s, p, ok = N.eng(x, digits(m))
  return comma(s, C) .. unittex(p, unit), ok
end
local function plain(x, C, m)                                   -- ohne Vorsatz
  local d = max(0, digits(m) - 1 - (x ~= 0 and floor(math.log(abs(x), 10) + 1e-12) or 0))
  local s = ("%." .. min(d, 12) .. "f"):format(x)
  if s:find("%.") then s = s:gsub("0+$", ""):gsub("%.$", "") end
  if s == "-0" then s = "0" end
  return comma(s, C), abs(tonumber(s) - x) <= 1e-9 * abs(x)
end
local function complex(u, v, unit, C, m)                        -- (100 - 161 j) Ohm
  local big = max(abs(u), abs(v))
  if abs(u) < 1e-9 * big then u = 0 end
  if abs(v) < 1e-9 * big then v = 0 end
  if v == 0 then return quantity(u, unit, C, m) end
  local f, p = N.scale(big)
  local d = max(0, digits(m) - 1 - floor(math.log(big / f, 10) + 1e-12))
  local good = true
  local function num(x)
    local s = ("%." .. d .. "f"):format(x / f)
    if s:find("%.") then s = s:gsub("0+$", ""):gsub("%.$", "") end
    good = good and abs(tonumber(s) * f - x) <= 1e-9 * big
    return comma(s, C)
  end
  local b = num(abs(v))
  b = b .. "\\,\\cplxi"
  if u == 0 then return (v < 0 and "-" or "") .. b .. unittex(p, unit), good end
  return "(" .. num(u) .. (v < 0 and "-" or "+") .. b .. ")" .. unittex(p, unit), good
end
local function degrees(w, C)                                    -- Winkel in Grad, zwischen -180 und 180
  w = (w + 180) % 360 - 180
  if abs(w + 180) < 1e-9 then w = 180 end
  local n = floor(w + 0.5)
  local r = abs(w - n) < 1e-9 and G.real(n) or G.real(w + 0.0)
  local st = {}
  for k, v in pairs(C.st) do st[k] = v end
  st.positive = C.m["angle range"] == "positive"
  return G.angletex(st.positive and G.real(abs(w - n) < 1e-9 and n % 360 or w % 360) or r, st)
end
local function guard(cmd, C, f)
  X.guarded(cmd, function() f() return true end)
end

------------------------------------------------------------------------
-- Zeiger und Kurven
------------------------------------------------------------------------
T.known.cplxPhasors = "size;time;time width;periods;turn;project;circle;units;chain;angle;label;significant digits;blank;pos;dist"
T.cmd.cplxPhasors = function(_, m, C, a)
  guard("cplxPhasors", C, function()
    if C.q.scene then fail("das Zeigerbild passt nicht in die Umgebung complexplane") end
    local place = T.places(m)
    local unit = {}
    for _, s in ipairs(K.splittop(K.stripbraces(m.units or "U=V,I=A"))) do
      local k, u = s:match("^%s*(%a)%s*=%s*(%a+)%s*$")
      if k then unit[k] = u else warn("units: Angaben wie U=V erwartet, nicht " .. s) end
    end
    -- Zeiger nach Art (erster Buchstabe) ordnen
    local Z, kinds = {}, {}
    for _, s in ipairs(K.splittop(K.stripbraces(a[1] or ""))) do
      s = K.trim(s)
      if s ~= "" then
        local name, v = s:match("^(%a[%w_]*'*)%s*=%s*(.+)$")
        if not name then fail("'" .. s .. "': Angaben wie U=230 cis 30 erwartet") end
        local z = T.number(v, C.names)
        if not z then return end
        local x, y = G.xy(z)
        local q = { name = name, x = x, y = y, r = hypot(x, y), w = deg(atan(y, x)), kind = name:sub(1, 1) }
        if not kinds[q.kind] then kinds[q.kind] = { big = 0, x = 0, y = 0 } kinds[#kinds + 1] = q.kind end
        q.i = #Z + 1
        Z[q.i] = q
      end
    end
    if #Z == 0 then fail("kein Zeiger angegeben") end
    local chain = K.bool(m.chain, false)
    for _, q in ipairs(Z) do
      local k = kinds[q.kind]
      k.n = (k.n or 0) + 1
      q.fx, q.fy = 0, 0
      if chain then q.fx, q.fy = k.x, k.y end
      k.x, k.y = k.x + q.x, k.y + q.y
      k.big = max(k.big, q.r, chain and hypot(k.x, k.y) or 0)
    end
    if chain then
      for _, n in ipairs(kinds) do
        local k = kinds[n]
        if k.n > 1 then
          Z[#Z + 1] = { name = n, x = k.x, y = k.y, r = hypot(k.x, k.y), w = deg(atan(k.y, k.x)), kind = n, fx = 0, fy = 0, i = #Z + 1, total = true }
        end
      end
    end
    local size = Pl.length(m.size or "") or 1.8
    if size <= 0 then fail("size muss positiv sein") end
    local turn = R.num(m.turn, 0)
    local o = C.o
    local function draw(q) return kinds[q.kind].scale end
    for i, n in ipairs(kinds) do kinds[n].scale = kinds[n].big > 0 and size * max(0.4, 1.25 - 0.25 * i) / kinds[n].big or 0 end
    local function turned(x, y) local c, s = cos(rad(turn)), sin(rad(turn)) return x * c - y * s, x * s + y * c end
    local time = K.bool(m.time, true)
    local width = Pl.length(m["time width"] or "") or 6
    local periods = max(0.25, min(6, R.num(m.periods, 1)))
    local x0 = size + 0.9
    o:line("cplx phasor axis", { -size - 0.15, 0 }, { size + 0.15, 0 })
    o:line("cplx phasor axis", { 0, -size - 0.15 }, { 0, size + 0.15 })
    if K.bool(m.circle, true) then
      local seen = {}
      for _, q in ipairs(Z) do
        local r = q.r * draw(q)
        local key = ("%.3f"):format(r)
        if (not chain or q.total) and r > 0 and not seen[key] then
          seen[key] = true
          o:param("cplx phasor circle", function(t) return r * cos(t), r * sin(t) end, function(t) return -r * sin(t), r * cos(t) end, 0, 2 * pi, 12)
        end
      end
    end
    if time then
      o:line("cplx axis,cplx axis arrow", { x0, 0 }, { x0 + width + 0.35, 0 })
      o:line("cplx axis,cplx axis arrow", { x0, -size - 0.15 }, { x0, size + 0.4 })
      T.placed(C, "cplx axis label", { x0 + width + 0.35, 0 }, place("$\\omega t$", "t"), "right", 0.05, "$\\omega t$")
      local step = periods <= 1.5 and 90 or periods <= 3 and 180 or 360
      for w = step, 360 * periods + 1e-6, step do
        local x = x0 + width * w / (360 * periods)
        o:line("cplx tick", { x, -0.07 }, { x, 0.07 })
        local st = {}
        for k, v in pairs(C.st) do st[k] = v end
        st.raw = true
        o:node("cplx tick label, anchor=north", { x, -0.1 }, "$" .. G.angletex(G.real(math.tointeger(w) or w), st) .. "$")
      end
    end
    for _, q in ipairs(Z) do
      o:stage(q.i + 1)
      local s = draw(q)
      local k = "cplx series " .. (q.i - 1) % 6 + 1
      local fx, fy = turned(q.fx * s, q.fy * s)
      local x, y = turned((q.fx + q.x) * s, (q.fy + q.y) * s)
      if q.r > 0 then o:line("cplx pointer,cplx pointer " .. (q.i - 1) % 6 + 1 .. "," .. k, { fx, fy }, { x, y }) end
      o:coordinate(C.name .. "-" .. q.name, { x, y })
      local v = m.label
      if v == nil then v = true end
      local num, ok = quantity(q.r, unit[q.kind] or "", C, m)
      local ang, ok2 = degrees(q.w, C)
      local t = T.caption(v, T.nametex(q.name), num .. "\\;\\angle\\," .. ang, ok and ok2)
      if t then
        if chain and not q.total then T.along(C, "cplx label," .. k, { fx, fy }, { x, y }, place(t, q.name), Pl.side(deg(atan(y - fy, x - fx)) - 90), 0.08, t)
        else T.placed(C, "cplx label," .. k, { x, y }, place(t, q.name), deg(atan(y - fy, x - fx)), 0.1, t) end
      end
      if time then
        local r, w = q.r * s, rad(q.w + turn)
        local e = 2 * pi * periods
        local g = width / e
        o:param("cplx wave," .. k, function(p) return x0 + p * g, r * sin(p + w) end, function(p) return g, r * cos(p + w) end, 0, e, max(8, floor(16 * periods)))
        if K.bool(m.project, not chain) then o:line("cplx projection", { x, y }, { x0, r * sin(w) }) end
      end
    end
    -- Phasenwinkel zwischen den ersten Zeigern zweier Arten
    if #kinds > 1 and m.angle ~= "none" and m.angle ~= "false" then
      local p, q
      for _, z in ipairs(Z) do
        if z.r > 0 and (not chain or z.total or kinds[z.kind].n == 1) then
          if z.kind == kinds[1] and not p then p = z elseif z.kind == kinds[2] and not q then q = z end
        end
      end
      if p and q then
        local w = (p.w - q.w + 180) % 360 - 180
        if abs(w) > 0.01 then
          o:stage(#Z + 2)
          local r = 0.38 * size
          local a0, a1 = rad(q.w + turn), rad(q.w + turn + w)
          o:param("cplx angle", function(t) return r * cos(t), r * sin(t) end, function(t) return -r * sin(t), r * cos(t) end, a0, a1, max(2, math.ceil(abs(w) / 45)))
          local s, ok = degrees(w, C)
          local t = T.caption(m.angle == nil and true or m.angle, "\\varphi", s, ok)
          local h = (a0 + a1) / 2
          if t then T.placed(C, "cplx label", { r * cos(h), r * sin(h) }, place(t, "phi"), deg(h), 0.06, t) end
        end
      end
    end
    T.parts.hide({ C = C, m = m }, 1)
  end)
end

------------------------------------------------------------------------
-- Schaltung lesen
------------------------------------------------------------------------
local function circuit(src, m)
  local P, err = N.parts(K.stripbraces(src))
  if not P then fail(err) end
  local names = {}
  for i, p in ipairs(P) do names[i] = p.name end
  local t
  t, err = N.network(m.network and K.stripbraces(m.network) or table.concat(names, "+"), P)
  if not t then fail("network: " .. err) end
  return P, t
end
local function omega(m)
  if m.omega then
    local w = N.number(m.omega)
    if not w or w <= 0 then fail("omega: positive Zahl erwartet") end
    return w, nil
  end
  local f = N.number(m.frequency or "50")
  if not f or f <= 0 then fail("frequency: positive Zahl in Hertz erwartet, wie 50 oder 2k") end
  return 2 * pi * f, f
end
local function reactance(p) return "X_{" .. T.nametex(p.name) .. "}" end
local function symbol(t)                                        -- Zeichen eines Bauteils oder Teilnetzes
  if t.kind == "R" then return T.nametex(t.name) end
  if t.kind == "L" then return "\\cplxi " .. reactance(t) end
  if t.kind == "C" then return "-\\cplxi " .. reactance(t) end
  return t.sign
end
local function name(t, state)                                   -- Teilnetze: Z_1, Z_2, ..
  if t.kind then return end
  for _, e in ipairs(t) do name(e, state) end
  if not t.top then state.n = state.n + 1 t.sign = "Z_{" .. state.n .. "}" end
end

------------------------------------------------------------------------
-- Zeiger aneinander, dazu Summe und Winkel
------------------------------------------------------------------------
-- L: { {u, v, text}, .. } in Einheiten der Ebene; sum: Text der Summe
local function triangle(S, L, sum, phi, key)
  local C, m, o = S.C, S.m, S.C.o
  local x, y, pu, pv = 0, 0, nil, nil
  local colors = { 1, 2, 4, 5, 6 }
  for i, e in ipairs(L) do
    local u, v = e[1], e[2]
    local r = hypot(u, v)
    if r > 0 then
      o:stage(i)
      local k = colors[(i - 1) % 5 + 1]
      local sx, sy = 0, 0
      if pu and (pu * u + pv * v) < -0.999 * hypot(pu, pv) * r then sx, sy = v / r * 0.12, -u / r * 0.12 end   -- laeuft zurueck: daneben
      local A, E = at(S, { x, y }), at(S, { x + u, y + v })
      A, E = { A[1] - sx, A[2] - sy }, { E[1] - sx, E[2] - sy }
      o:line("cplx pointer,cplx pointer " .. k .. ",cplx series " .. k, A, E)
      o:coordinate(C.name .. "-" .. e.key, E)
      if e.text then
        local w = deg(atan(v, u))
        local side = sx ~= 0 and w + 90 or w - 90
        if abs(u) < 1e-9 * r and sx == 0 then side = 0 elseif abs(u) < 1e-9 * r then side = 180 end
        if abs(v) < 1e-9 * r then side = phi > 0 and -90 or 90 end
        T.along(C, "cplx label,cplx series " .. k .. ",cplx map text", A, E, S.place(e.text, e.key), Pl.side(side), abs(v) < 1e-9 * r and side < 0 and 0.32 or 0.08, e.text)
      end
      x, y, pu, pv = x + u, y + v, u, v
    end
  end
  if hypot(x, y) > 0 and (#L > 1 or L.single) then
    o:stage(#L + 1)
    local A, E = { 0, 0 }, at(S, { x, y })
    o:line("cplx pointer,cplx pointer 3,cplx series 3", A, E)
    o:coordinate(C.name .. "-" .. key, E)
    if sum then T.along(C, "cplx label,cplx series 3,cplx map text", A, E, S.place(sum, key), Pl.side(deg(atan(y, x)) + (phi >= 0 and 90 or -90)), 0.08, sum) end
    local w = deg(atan(y, x))
    if abs(w) > 0.01 and m.angle ~= "none" and m.angle ~= "false" then
      o:stage(#L + 2)
      local r = min(0.9, 0.35 * hypot(E[1], E[2]))
      o:param("cplx angle", function(t) return r * cos(t), r * sin(t) end, function(t) return -r * sin(t), r * cos(t) end, 0, rad(w), max(2, math.ceil(abs(w) / 45)))
      local s, ok = degrees(w, C)
      local t = T.caption(m.angle == nil and true or m.angle, "\\varphi", s, ok)
      if t then T.placed(C, "cplx label,cplx map text", { r * cos(rad(w / 2)), r * sin(rad(w / 2)) }, S.place(t, "phi"), w / 2, 0.08, t) end
    end
  end
end
local function axisunit(m, what, f, unit)
  local u = unittex(f == "" and "" or f, unit):gsub("^\\,", "")
  m["im ticks"] = m["im ticks"] or "number"
  m["axis names"] = m["axis names"] or ("$\\operatorname{Re}%s/%s$,$\\operatorname{Im}%s/%s$"):format(what, u, what, u)
end
local function choose(m, cmd, t)                                -- impedance oder admittance
  local v = m.quantity
  if v == nil or v == "auto" then return t.op == "|" and "admittance" or "impedance" end
  if v == "impedance" or v == "admittance" then return v end
  warn("\\" .. cmd .. ": quantity=" .. tostring(v) .. " gibt es nicht: impedance oder admittance")
  return "impedance"
end
T.known.cplxImpedance = T.planekeys .. ";frequency;omega;network;quantity;angle;label;significant digits;blank;pos;dist"
T.cmd.cplxImpedance = function(_, m, C, a)
  guard("cplxImpedance", C, function()
    local _, t = circuit(a[1], m)
    local w = omega(m)
    t.top = true
    name(t, { n = 0 })
    local what = choose(m, "cplxImpedance", t)
    local adm = what == "admittance"
    local L, big = {}, 0
    local list = (t.op == "+" and not adm or t.op == "|" and adm) and t or { t }
    local tu, tv = 0, 0
    for i, e in ipairs(list) do
      local u, v = N.impedance(e, w)
      if adm then local q = u * u + v * v u, v = u / q, -v / q end
      tu, tv = tu + u, tv + v
      local s, ok = quantity(hypot(u, v), adm and "S" or "Ohm", C, m)
      local n = symbol(e)
      if n and adm then n = "\\frac{1}{" .. n .. "}" end
      local lab = m.label
      if lab == nil then lab = true end
      if lab == "both" and n then n = n:gsub("^%-?\\cplxi ", "") end
      L[i] = { u, v, text = n and T.caption(lab, n, s, ok), key = e.name or e.sign and "Z" .. i or "Z" }
      big = max(big, hypot(tu, tv), hypot(u, v))
    end
    local s, ok = quantity(hypot(tu, tv), adm and "S" or "Ohm", C, m)
    local lab = m.label
    if lab == nil then lab = true end
    local sym = adm and "Y" or "Z"
    if lab == "both" then sym = "\\left|" .. sym .. "\\right|" end
    local sum = T.caption(lab, sym, s, ok)
    local f, p = N.scale(big)
    local pts, x, y = {}, 0, 0
    for _, e in ipairs(L) do e[1], e[2] = e[1] / f, e[2] / f x, y = x + e[1], y + e[2] pts[#pts + 1] = { x, y } end
    axisunit(m, adm and "Y" or "Z", p, adm and "S" or "Ohm")
    T.plane(C, m, pts)
    local S = { C = C, m = m, place = T.places(m), u = C.V.u }
    if #list == 1 then
      triangle(S, { { x, y, key = adm and "Y" or "Z", text = sum } }, nil, atan(y, x), "Z")
    else triangle(S, L, sum, atan(y, x), adm and "Y" or "Z") end
    T.parts.hide(S, 0)
  end)
  if not C.V then T.plane(C, {}) end
end

T.textknown.cplxImpedanceSteps = "frequency;omega;network;voltage;significant digits;blank;gaps;seed;step;highlight"
T.texts.cplxImpedanceSteps = function(a, m, C)
  local L, count = {}, 0
  local function gap(s) count = count + 1 return { count, s } end
  local ok = X.guarded("cplxImpedanceSteps", function()
    local P, t = circuit(a[1], m)
    local w, f = omega(m)
    t.top, t.sign = true, "Z"
    name(t, { n = 0 })
    if t.kind then t = { op = "+", t, top = true, sign = "Z" } end
    local s, g = plain(w, C, m)
    local per = "\\,\\frac{1}{\\mathrm{s}}"
    local fs = f and quantity(f, "Hz", C, m)
    L[1] = f and { "\\omega", "=2\\pi f=2\\pi\\cdot " .. fs, T.eq(g), gap(s .. per) } or { "\\omega", T.eq(g) .. s .. per }
    for _, p in ipairs(P) do
      if p.kind ~= "R" then
        local _, v = N.impedance(p, w)
        local r, e = quantity(abs(v), "Ohm", C, m)
        local n = T.nametex(p.name)
        L[#L + 1] = { reactance(p), p.kind == "L" and "=\\omega " .. n or "=\\frac{1}{\\omega " .. n .. "}", T.eq(e), gap(r) }
      end
    end
    local function walk(e)
      if e.kind then return end
      for _, k in ipairs(e) do walk(k) end
      local u, v = N.impedance(e, w)
      local r, ex = complex(u, v, "Ohm", C, m)
      if e.op == "+" then
        local sum = ""
        for i, k in ipairs(e) do local q = symbol(k) sum = sum .. (i > 1 and q:sub(1, 1) ~= "-" and "+" or "") .. q end
        L[#L + 1] = { e.sign, "=" .. sum, T.eq(ex), gap(r) }
      else
        local sum = ""
        for i, k in ipairs(e) do
          local q = symbol(k)
          local minus = q:sub(1, 1) == "-"
          sum = sum .. (minus and "-" or i > 1 and "+" or "") .. "\\frac{1}{" .. (minus and q:sub(2) or q) .. "}"
        end
        local d = u * u + v * v
        local y, ey = complex(u / d, -v / d, "S", C, m)
        L[#L + 1] = { "\\frac{1}{" .. e.sign .. "}", "=" .. sum, T.eq(ey), gap(y) }
        L[#L + 1] = { e.sign, T.eq(ex), gap(r) }
      end
    end
    walk(t)
    local u, v = N.impedance(t, w)
    local r, e = quantity(hypot(u, v), "Ohm", C, m)
    L[#L + 1] = { "\\left|Z\\right|", T.eq(e), gap(r) }
    local d, e2 = degrees(deg(atan(v, u)), C)
    L[#L + 1] = { "\\varphi", T.eq(e2), gap(d) }
    if m.voltage then
      local V = N.number(m.voltage)
      if not V then fail("voltage: Zahl in Volt erwartet") end
      local i, e3 = quantity(V / hypot(u, v), "A", C, m)
      L[#L + 1] = { "I", "=\\frac{U}{\\left|Z\\right|}", T.eq(e3), gap(i) }
    end
    return true
  end)
  if not ok then return "?" end
  return T.lines(m, L, count)
end

------------------------------------------------------------------------
-- Ortskurve
------------------------------------------------------------------------
T.known.cplxLocusCurve = T.planekeys .. ";network;quantity;frequency;omega;vary;from;to;marks;resonance;at;label;significant digits;blank;pos;dist"
T.cmd.cplxLocusCurve = function(_, m, C, a)
  guard("cplxLocusCurve", C, function()
    local P, t = circuit(a[1], m)
    local adm = m.quantity == "admittance"
    if m.quantity and not adm and m.quantity ~= "impedance" then warn("\\cplxLocusCurve: quantity=" .. m.quantity .. " gibt es nicht: impedance oder admittance") end
    local vary = m.vary or "frequency"
    local part = P[vary]
    if vary ~= "frequency" and not part then fail("vary: frequency oder ein Bauteil der Liste erwartet, nicht " .. tostring(vary)) end
    -- typischer Wert: Resonanz oder Grenzfrequenz
    local r, l, c
    for _, p in ipairs(P) do if p.kind == "R" then r = r or p.value elseif p.kind == "L" then l = l or p.value else c = c or p.value end end
    local mid
    if part then mid = part.value
    else mid = (l and c and 1 / sqrt(l * c) or l and r and r / l or c and r and 1 / (r * c) or 2 * pi * 50) / (2 * pi) end
    local function limit(v, key, default)
      if v == nil then return default end
      local x = N.number(v)
      if not x or x <= 0 then warn(key .. ": positive Zahl erwartet, nicht " .. tostring(v)) return default end
      return x
    end
    local wide = l and c and not part and 5 or 20
    local lo, hi = limit(m.from, "from", mid / wide), limit(m.to, "to", mid * wide)
    if lo >= hi then fail("from muss kleiner als to sein") end
    local w0 = part and omega(m)
    local function value(x)
      local u, v
      if part then
        local old = part.value
        part.value = x
        u, v = N.impedance(t, w0)
        part.value = old
      else u, v = N.impedance(t, 2 * pi * x) end
      if adm then local q = u * u + v * v u, v = u / q, -v / q end
      return u, v
    end
    local function param(s) return lo * (hi / lo) ^ s end
    local all, big = {}, 0
    for i = 0, 200 do local u, v = value(param(i / 200)) if u == u and hypot(u, v) < 1e12 then all[#all + 1] = { u, v } big = max(big, hypot(u, v)) end end
    local f, p = N.scale(big)
    for _, q in ipairs(all) do q[1], q[2] = q[1] / f, q[2] / f end
    axisunit(m, adm and "Y" or "Z", p, adm and "S" or "Ohm")
    T.plane(C, m, all)
    local S = { C = C, m = m, place = T.places(m), u = C.V.u }
    local o = C.o
    local function point(x) local u, v = value(x) return { u / f, v / f } end
    o:stage(2)
    T.clip(C, function()
      o:stage(2)
      S0.trace(S, { a = 0, b = 1, n = 60, P = function(s) local q = point(param(s)) return q[1], q[2] end }, nil, "cplx locus,cplx series 1")
      -- Richtung wachsender Werte, nach der halben Laenge
      local len, L = 0, { 0 }
      for i = 2, #all do len = len + hypot(all[i][1] - all[i - 1][1], all[i][2] - all[i - 1][2]) L[i] = len end
      for i = 2, #all do
        if L[i] >= 0.35 * len then
          local A, E = at(S, all[i - 1]), at(S, all[i])
          local d = hypot(E[1] - A[1], E[2] - A[2])
          if d > 0 then o:line("cplx locus arrow,cplx series 1", { E[1] - 0.15 * (E[1] - A[1]) / d, E[2] - 0.15 * (E[2] - A[2]) / d }, E) end
          break
        end
      end
    end)
    local letter = part and T.nametex(part.name) or "f"
    local unit = part and ({ R = "Ohm", L = "H", C = "F" })[part.kind] or "Hz"
    local show = m.label
    if show == nil then show = "both" end
    local function mark(x, style, name, key, stage)
      local q = point(x)
      if not S0.inside(C.V, q) then return end
      o:stage(stage)
      local e = at(S, q)
      o:node(style, e, "")
      o:coordinate(C.name .. "-" .. key, e)
      local s, ok = quantity(x, unit, C, m)
      local r = T.caption(show, name, s, ok)
      if r then
        -- senkrecht zur Kurve, vom Nullpunkt weg
        local A, B = point(x * 0.999), point(x * 1.001)
        local w = deg(atan(B[2] - A[2], B[1] - A[1])) + 90
        if cos(rad(w)) * q[1] + sin(rad(w)) * q[2] < 0 then w = w + 180 end
        if abs(q[2]) * S.u < 0.3 and abs(sin(rad(w))) < 0.5 then w = 45 end   -- nicht auf die Achse
        T.placed(C, "cplx label,cplx map text", e, S.place(r, key), w, w == 45 and 0.25 or 0.12, r)
      end
    end
    if m.marks ~= "none" then
      local n = 0
      for _, s in ipairs(m.marks and K.splittop(K.stripbraces(m.marks)) or {}) do
        local x = N.number(s)
        if x and x > 0 then n = n + 1 mark(x, "cplx point,cplx series 1", letter, tostring(n), 3) else warn("marks: positive Zahlen erwartet, nicht " .. s) end
      end
    end
    if K.bool(m.resonance, true) then                           -- Nullstellen des Imaginaerteils
      local n = 0
      local function im(s) local _, v = value(param(s)) return v end
      local s0, v0 = 0, im(0)
      for i = 1, 400 do
        local s1 = i / 400
        local v1 = im(s1)
        if v0 * v1 < 0 and abs(v0) + abs(v1) < 0.5 * big then
          local x, y = s0, s1
          for _ = 1, 60 do local h = (x + y) / 2 if im(h) * v0 > 0 then x = h else y = h end end
          n = n + 1
          mark(param((x + y) / 2), "cplx resonance", (part and letter or "f") .. "_{0}", n == 1 and "resonance" or "resonance" .. n, 4)
        end
        s0, v0 = s1, v1
      end
    end
    if m.at then
      local x = limit(m.at, "at", mid)
      local q = point(x)
      o:stage(5)
      local E = at(S, q)
      o:line("cplx pointer,cplx pointer 2,cplx series 2", { 0, 0 }, E)
      o:coordinate(C.name .. "-at", E)
      local s, ok = quantity(x, unit, C, m)
      local r = T.caption(show == "none" and "none" or "both", letter, s, ok)
      if r then T.placed(C, "cplx label,cplx series 2,cplx map text", E, S.place(r, "at"), deg(atan(q[2], q[1])), 0.1, r) end
    end
    T.parts.hide(S, 1)
  end)
  if not C.V then T.plane(C, {}) end
end

------------------------------------------------------------------------
-- Leistung
------------------------------------------------------------------------
local function power(a, m, C)
  local U, J = T.number(a[1], C.names), T.number(a[2], C.names)
  if not U or not J then fail("Spannung und Strom als Zahlen erwartet, wie 230 und 2 cis -30") end
  local E = { U = U, I = J }
  local ux, uy = G.xy(U)
  local ix, iy = G.xy(J)
  E.u, E.i = hypot(ux, uy), hypot(ix, iy)
  if E.u == 0 or E.i == 0 then fail("Spannung und Strom duerfen nicht 0 sein") end
  E.wu, E.wi = deg(atan(uy, ux)), deg(atan(iy, ix))
  E.P, E.Q = ux * ix + uy * iy, uy * ix - ux * iy
  E.S = hypot(E.P, E.Q)
  if abs(E.P) < 1e-10 * E.S then E.P = 0 end
  if abs(E.Q) < 1e-10 * E.S then E.Q = 0 end
  E.phi = deg(atan(E.Q, E.P))
  if m.correct then
    local c = tonumber(m.correct)
    if not c or c <= 0 or c > 1 or E.P <= 0 then fail("correct: Leistungsfaktor zwischen 0 und 1 erwartet, bei positiver Wirkleistung") end
    E.target = c
    E.Q2 = E.P * sqrt(1 - c * c) / c * (E.Q < 0 and -1 or 1)
    if abs(E.Q2) >= abs(E.Q) then warn("correct: der Leistungsfaktor ist schon so gross") E.target = nil end
  end
  return E
end
T.known.cplxACPower = T.planekeys .. ";correct;angle;label;significant digits;blank;pos;dist"
T.cmd.cplxACPower = function(_, m, C, a)
  guard("cplxACPower", C, function()
    local E = power(a, m, C)
    local f, p = N.scale(E.S)
    m["axis names"] = m["axis names"] or ("$P/%s$,$Q/%s$"):format((unittex(p, "W"):gsub("^\\,", "")), (unittex(p, "var"):gsub("^\\,", "")))
    m["im ticks"] = m["im ticks"] or "number"
    T.plane(C, m, { { E.P / f, E.Q / f } })
    local S = { C = C, m = m, place = T.places(m), u = C.V.u }
    local lab = m.label
    if lab == nil then lab = "both" end
    local function text(n, x, unit) local s, ok = quantity(x, unit, C, m) return T.caption(lab, n, s, ok) end
    triangle(S, { { E.P / f, 0, key = "P", text = text("P", E.P, "W") }, { 0, E.Q / f, key = "Q", text = text("Q", E.Q, "var") }, single = true }, text("S", E.S, "VA"), rad(E.phi), "S")
    if E.target then                                            -- Blindleistung verringern
      local o = C.o
      o:stage(5)
      local q = at(S, { E.P / f, E.Q2 / f })
      local top = at(S, { E.P / f, E.Q / f })
      o:line("cplx pointer,cplx pointer 4,cplx series 4", { 0, 0 }, q)
      o:line("cplx pointer,cplx pointer 5,cplx series 5", { top[1] - 0.14, top[2] }, { q[1] - 0.14, q[2] })
      o:coordinate(C.name .. "-S'", q)
      local s = text("S'", E.P / E.target, "VA")
      if s then T.along(C, "cplx label,cplx series 4,cplx map text", { 0, 0 }, q, S.place(s, "S'"), Pl.side(E.Q < 0 and 90 or -90), 0.05, s) end
      s = text("Q_{\\mathrm C}", abs(E.Q - E.Q2), "var")
      if s then T.along(C, "cplx label,cplx series 5,cplx map text", { top[1] - 0.14, top[2] }, { q[1] - 0.14, q[2] }, S.place(s, "QC"), "left", 0.08, s) end
    end
    T.parts.hide(S, 0)
  end)
  if not C.V then T.plane(C, {}) end
end
T.textknown.cplxACPowerSteps = "correct;frequency;omega;significant digits;blank;gaps;seed;step;highlight"
T.texts.cplxACPowerSteps = function(a, m, C)
  local L, count = {}, 0
  local function gap(s) count = count + 1 return { count, s } end
  local ok = X.guarded("cplxACPowerSteps", function()
    local E = power(a, m, C)
    local wu, e1 = degrees(E.wu, C)
    local wi, e2 = degrees(E.wi, C)
    local d, e = degrees(E.phi, C)
    local function paren(s) return s:sub(1, 1) == "-" and "(" .. s .. ")" or s end
    L[1] = { "\\varphi", "=\\varphi_{U}-\\varphi_{I}=" .. wu .. "-" .. paren(wi), T.eq(e and e1 and e2), gap(d) }
    local s, g = quantity(E.S, "VA", C, m)
    local us, is = quantity(E.u, "V", C, m), quantity(E.i, "A", C, m)
    L[2] = { "S", "=U\\cdot I=" .. us .. "\\cdot " .. is, T.eq(g), gap(s) }
    s, g = quantity(E.P, "W", C, m)
    L[3] = { "P", "=S\\cos\\varphi", T.eq(g), gap(s) }
    s, g = quantity(E.Q, "var", C, m)
    L[4] = { "Q", "=S\\sin\\varphi", T.eq(g), gap(s) }
    s, g = plain(E.P / E.S, C, m)
    L[5] = { "\\cos\\varphi", "=\\frac{P}{S}", T.eq(g), gap(s) }
    if E.target then
      local c = plain(E.target, C, m)
      s, g = quantity(E.Q2, "var", C, m)
      L[6] = { "Q'", "=P\\tan\\varphi'\\text{ " .. T.say(C, "mit", "with") .. " }\\cos\\varphi'=" .. c, ",\\;Q'", T.eq(g), gap(s) }
      s, g = quantity(abs(E.Q - E.Q2), "var", C, m)
      L[7] = { "Q_{\\mathrm C}", E.Q > 0 and "=Q-Q'" or "=Q'-Q", T.eq(g), gap(s) }
      local w = omega(m)
      if E.Q > 0 then
        s, g = quantity((E.Q - E.Q2) / (w * E.u * E.u), "F", C, m)
        L[8] = { "C", "=\\frac{Q_{\\mathrm C}}{\\omega\\,U^2}", T.eq(g), gap(s) }
      end
    end
    return true
  end)
  if not ok then return "?" end
  return T.lines(m, L, count)
end
end
