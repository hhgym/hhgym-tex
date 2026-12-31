-- hhgym-quantum-qubits.lua -- Bibliothek qubits: Bloch-Kugel, Messung, Schluesselaustausch BB84, kleine Schaltungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local N, Z = require("hhgym-cas-num"), require("hhgym-cas-complex")
  local cos, sin, sqrt, rad, deg, pi, abs, max, min, floor, atan, acos = math.cos, math.sin, math.sqrt, math.rad, math.deg, math.pi, math.abs, math.max, math.min, math.floor, math.atan, math.acos
  local names = { ["0"] = { 0, 0 }, ["1"] = { 180, 0 }, ["+"] = { 90, 0 }, ["-"] = { 90, 180 }, ["i"] = { 90, 90 }, ["-i"] = { 90, 270 } }
  -- Zustand: Name oder theta/phi in Grad -> Einheitsvektor
  function T.qubit(s)
    s = T.K.trim(s)
    if s == "" then s = "60/40" end
    local a = names[s]
    if not a then
      local t, p = s:match("^([^/]+)/([^/]+)$")
      t, p = T.num(t or s), T.num(p, 0)
      if not t then T.warn("Zustand '" .. s .. "' nicht lesbar (0, 1, +, -, i, -i oder theta/phi)") t, p = 0, 0 end
      a = { t, p }
    end
    local t, p = rad(a[1]), rad(a[2])
    return { sin(t) * cos(p), sin(t) * sin(p), cos(t) }, a[1], a[2], names[s] and s
  end
  -- Drehung um eine Achse
  local function rotate(v, n, a)
    local c, s = cos(a), sin(a)
    local d = (n[1] * v[1] + n[2] * v[2] + n[3] * v[3]) * (1 - c)
    return { v[1] * c + (n[2] * v[3] - n[3] * v[2]) * s + n[1] * d, v[2] * c + (n[3] * v[1] - n[1] * v[3]) * s + n[2] * d, v[3] * c + (n[1] * v[2] - n[2] * v[1]) * s + n[3] * d }
  end
  local h2 = 1 / sqrt(2)
  local gates = { X = { { 1, 0, 0 }, pi }, Y = { { 0, 1, 0 }, pi }, Z = { { 0, 0, 1 }, pi }, H = { { h2, 0, h2 }, pi }, S = { { 0, 0, 1 }, pi / 2 }, T = { { 0, 0, 1 }, pi / 4 } }

  T.known.quantBloch = { "gates;view;size;labels;angles;axes;equator;step angle" }
  function T.cmd.quantBloch(q, m, C, args)
    local o = C.o
    local v, th, ph, nm = T.qubit(args[1] or "")
    local r = T.num(m.size, 2)
    local az, el = 25, 18
    if type(m.view) == "string" then local a, b = m.view:match("^{?([%d%.%-]+)}?%s*[{,]%s*([%d%.%-]+)}?$") if a then az, el = tonumber(a), tonumber(b) else T.warn("view=" .. m.view .. " nicht lesbar, erwartet {25}{18}") end end
    local ca, sa, ce, se = cos(rad(az)), sin(rad(az)), cos(rad(el)), sin(rad(el))
    -- Blick von vorn auf die x-Achse, y nach rechts
    local function P(p) return { r * (p[2] * ca - p[1] * sa), r * (p[3] * ce - (p[1] * ca + p[2] * sa) * se) } end
    local function depth(p) return (p[1] * ca + p[2] * sa) * ce + p[3] * se end
    o:track(-r, -r) o:track(r, r)
    o:emit(("\\path[quant bloch sphere] (0,0) circle[radius=%.3f];"):format(r))
    local function arc(f, a, b, style)
      local run, front = {}, nil
      local function flush() if #run > 1 then o:poly(style .. (front and "" or ", quant hidden"), run) end end
      for i = 0, 90 do
        local p = f(a + (b - a) * i / 90)
        local fr = depth(p) >= -1e-9
        if front ~= nil and fr ~= front then run[#run + 1] = P(p) flush() run = {} end
        front = fr
        run[#run + 1] = P(p)
      end
      flush()
    end
    if m.equator ~= "false" then arc(function(t) return { cos(t), sin(t), 0 } end, 0, 2 * pi, "quant bloch line") end
    if m.axes ~= "false" then
      for _, a in ipairs { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } } do
        o:line("quant bloch axis, quant hidden", P { -a[1], -a[2], -a[3] }, P(a))
        o:line("quant bloch axis, quant axis arrow", P(a), P { 1.22 * a[1], 1.22 * a[2], 1.22 * a[3] })
      end
      local e = 1.24
      T.lab(C, "quant label, anchor=north east", P { e, 0, 0 }, "$x$") T.lab(C, "quant label, anchor=west", P { 0, e, 0 }, "$y$") T.lab(C, "quant label, anchor=west", P { 0, 0, e }, "$z$")
    end
    T.lab(C, "quant label, anchor=south east", P { 0, 0, 1.0 }, "$|0\\rangle$") T.lab(C, "quant label, anchor=north", P { 0, 0, -1.02 }, "$|1\\rangle$")
    o:node("quant bloch pole", P { 0, 0, 1 }, "") o:node("quant bloch pole", P { 0, 0, -1 }, "")
    local w = v
    local list = T.list(m.gates)
    for i, g in ipairs(list) do
      local G = gates[g]
      local n, ang
      if G then n, ang = G[1], G[2]
      else
        local a, d = g:match("^R([xyz])%s+([%d%.%-]+)$")
        if a then n, ang = ({ x = { 1, 0, 0 }, y = { 0, 1, 0 }, z = { 0, 0, 1 } })[a], rad(tonumber(d)) else T.warn("Gatter '" .. g .. "' unbekannt (X, Y, Z, H, S, T, Rx 90, Ry 90, Rz 90)") end
      end
      if n then
        T.stage(C, i + 1)
        o:line("quant bloch vector, quant earlier", { 0, 0 }, P(w))
        local s = w
        local to = i == #list and m["step angle"] and rad(T.num(m["step angle"], 180)) * (ang / pi) or ang
        arc(function(t) return rotate(s, n, t) end, 0, to, "quant bloch path, " .. T.series(i + 1))
        local mid = rotate(s, n, to / 2)
        T.lab(C, "quant label", P { 1.15 * mid[1], 1.15 * mid[2], 1.15 * mid[3] }, "$" .. g:gsub("^R([xyz])%s+(.*)$", "R_%1(%2^\\circ)") .. "$")
        w = rotate(s, n, to)
      end
    end
    T.stage(C, 1)
    local showangles = T.flag(m.angles, #list == 0 and not nm)
    if showangles and th > 1 and th < 179 then
      local t, p = rad(th), rad(ph)
      arc(function(x) return { 0.45 * sin(x) * cos(p), 0.45 * sin(x) * sin(p), 0.45 * cos(x) } end, 0, t, "quant bloch angle")
      arc(function(x) return { 0.4 * cos(x), 0.4 * sin(x), 0 } end, 0, p, "quant bloch angle")
      local e = { sin(t) * cos(p), sin(t) * sin(p), 0 }
      o:line("quant guide", { 0, 0 }, P(e)) o:line("quant guide", P(e), P(v))
      T.lab(C, "quant label", P { 0.6 * sin(t / 2) * cos(p), 0.6 * sin(t / 2) * sin(p), 0.6 * cos(t / 2) }, "$\\vartheta$")
      if abs(ph) > 5 then T.lab(C, "quant label", P { 0.58 * cos(p / 2), 0.58 * sin(p / 2), 0 }, "$\\varphi$") end
    end
    if #list > 0 then T.stage(C, #list + 1) end
    o:line("quant bloch vector", { 0, 0 }, P(w))
    if #list == 0 then T.lab(C, "quant label, anchor=" .. (P(w)[1] >= 0 and "west" or "east"), P { 1.07 * w[1], 1.07 * w[2], 1.07 * w[3] }, nm and (nm == "0" or nm == "1") and "" or nm and "$|" .. nm .. "\\rangle$" or "$|\\psi\\rangle$") end
  end

  -- Messung
  T.known.quantMeasure = { "basis;shots;seed;view;labels;width;height;analyser" }
  function T.cmd.quantMeasure(q, m, C, args)
    local o = C.o
    if m.view == "polariser" then
      local a, b = T.num(args[1] ~= "" and args[1] or "0", 0), T.num(m.analyser, 45)
      local p = cos(rad(a - b)) ^ 2
      local function plane(x, ang, style)
        local c, s = 0.55 * cos(rad(ang)), 0.55 * sin(rad(ang))
        o:line(style, { x - 0.35 * s, -c }, { x + 0.35 * s, c })
      end
      T.source(C, { 0, 0 }, 0) T.beam(C, { { 0, 0 }, { 2.4, 0 } })
      plane(1.0, a, "quant polarisation") T.lab(C, "quant label, anchor=south", { 1.0, 0.62 }, T.math(T.degrees(C, a)))
      o:emit("\\draw[quant polariser] (2.4,0) ellipse[x radius=0.35, y radius=0.8];")
      plane(2.4, b, "quant polariser axis")
      T.lab(C, "quant label, anchor=south", { 2.4, 0.85 }, T.math(T.degrees(C, b)))
      T.beam(C, { { 2.75, 0 }, { 5.2, 0 } }, p < 1e-9 and "quant faint" or nil, p > 1e-9)
      if p > 1e-9 then plane(3.7, b, "quant polarisation") end
      T.detector(C, { 5.2, 0 }, 0, nil)
      T.lab(C, "quant label, anchor=north", { 3.6, -0.95 }, T.math("P=\\cos^2(" .. T.degrees(C, a - b) .. ")=" .. T.fixed(C, 100 * p, 1) .. "\\,\\%"))
      return
    elseif m.view and m.view ~= "histogram" then T.warn("view=" .. m.view .. " unbekannt (histogram, polariser)") end
    local v = T.qubit(args[1] or "")
    local b = m.basis or "z"
    local names2 = { z = { "|0\\rangle", "|1\\rangle", v[3] }, x = { "|{+}\\rangle", "|{-}\\rangle", v[1] }, y = { "|{+}\\mathrm i\\rangle", "|{-}\\mathrm i\\rangle", v[2] } }
    if not names2[b] then T.warn("basis=" .. b .. " unbekannt (x, y, z)") b = "z" end
    local e = names2[b]
    local p = (1 + e[3]) / 2
    local n = T.int(m.shots, 100, 1, 1e6)
    local r, k = N.rng(T.int(m.seed, 1, 0, 1e9)), 0
    for _ = 1, n do if r.uniform() < p then k = k + 1 end end
    local X = T.plane(C, { x1 = 0, x2 = 2, y1 = 0, y2 = 1, w = T.num(m.width, 3.4), h = T.num(m.height, 3), xticks = false, ystep = 0.5, y = "$h$" })
    local bw = 0.55 * X.w / 2
    for i, c in ipairs { { k / n, p, k }, { 1 - k / n, 1 - p, n - k } } do
      local x = X.w / 2 * (i - 0.5)
      T.bar(C, x - bw / 2, 0, bw, X.h * c[1])
      o:line("quant expected", { x - 0.62 * bw, X.h * c[2] }, { x + 0.62 * bw, X.h * c[2] })
      T.lab(C, "quant label, anchor=north", { x, -0.05 }, T.math(e[i]))
      T.lab(C, "quant label, anchor=south", { x, X.h * max(c[1], c[2]) + 0.03 }, T.math(tostring(c[3])))
    end
  end

  -- BB84
  T.known.quantKey = { "seed;eavesdropper;blank;labels;cell" }
  function T.key(n, seed, eve)
    local r = N.rng(seed)
    local function coin() return r.uniform() < 0.5 and 0 or 1 end
    local L = {}
    for i = 1, n do
      local k = { bit = coin(), a = coin(), b = coin() }
      local bit, base = k.bit, k.a
      local e, z = coin(), coin()
      if eve then
        k.e = e
        k.ebit = e == base and bit or z
        bit, base = k.ebit, e
      end
      local y = coin()
      k.result = k.b == base and bit or y
      k.keep = k.a == k.b
      k.wrong = k.keep and k.result ~= k.bit
      L[i] = k
    end
    return L
  end
  function T.cmd.quantKey(q, m, C, args)
    local o = C.o
    local n = T.int(args[1] ~= "" and args[1] or "10", 10, 1, 40)
    local eve, blank = T.flag(m.eavesdropper), T.flag(m.blank)
    local L = T.key(n, T.int(m.seed, 1, 0, 1e9), eve)
    local w, h = T.num(m.cell, 0.62), 0.5
    local arrows = { [0] = { [0] = "\\leftrightarrow", "\\updownarrow" }, { [0] = "\\nearrow\\mkern-18mu\\swarrow", "\\nwarrow\\mkern-18mu\\searrow" } }
    local function base(b) return b == 0 and "$+$" or "$\\times$" end
    local rows = {
      { T.say(C, "Alice: Bit", "Alice: bit"), function(k) return T.math(tostring(k.bit)) end },
      { T.say(C, "Alice: Basis", "Alice: basis"), function(k) return base(k.a) end },
      { T.say(C, "Photon", "photon"), function(k) return T.math(arrows[k.a][k.bit]) end, true } }
    if eve then
      rows[#rows + 1] = { T.say(C, "Eve: Basis", "Eve: basis"), function(k) return base(k.e) end, nil, "quant eve row" }
      rows[#rows + 1] = { T.say(C, "Eve: Ergebnis", "Eve: result"), function(k) return T.math(tostring(k.ebit)) end, nil, "quant eve row" }
    end
    rows[#rows + 1] = { T.say(C, "Bob: Basis", "Bob: basis"), function(k) return base(k.b) end }
    rows[#rows + 1] = { T.say(C, "Bob: Ergebnis", "Bob: result"), function(k) return T.math(tostring(k.result)) end }
    rows[#rows + 1] = { T.say(C, "gleiche Basis", "same basis"), function(k) return k.keep and "$\\checkmark$" or "" end, true }
    rows[#rows + 1] = { T.say(C, "Schlüssel", "key"), function(k) return k.keep and T.math(k.wrong and "\\mathbf{" .. k.result .. "}" or tostring(k.result)) or "" end, true, "quant key row" }
    local wrong, kept = 0, 0
    for _, k in ipairs(L) do if k.keep then kept = kept + 1 end if k.wrong then wrong = wrong + 1 end end
    for j, r in ipairs(rows) do
      local y = -(j - 1) * h
      T.stage(C, j)
      if r[4] then o:rect(r[4], 0, y - h, n * w, y) end
      o:node("quant label, anchor=east", { -0.1, y - h / 2 }, r[1])
      for i, k in ipairs(L) do
        o:rect("quant cell" .. (j == #rows and k.wrong and not blank and ", quant wrong cell" or ""), (i - 1) * w, y - h, i * w, y)
        local t = r[2](k)
        local hidden = blank and r[3]
        if t ~= "" and (not hidden or C.solutions) then o:node("quant label" .. (hidden and ", quant solution" or ""), { (i - 0.5) * w, y - h / 2 }, t) end
      end
    end
    if eve and not blank then T.lab(C, "quant label, anchor=north west", { 0, -#rows * h - 0.05 }, T.say(C, "Fehler im Schlüssel: ", "errors in the key: ") .. T.math(wrong .. "\\text{ " .. T.say(C, "von", "of") .. " }" .. kept)) end
  end

  -- Schaltungen: Zustandsvektor, Qubit 1 ist das hoechste Bit
  T.known.quantCircuit = { "qubits;labels;input;result;spacing" }
  local M = { X = { 0, 0, 1, 0, 1, 0, 0, 0 }, Y = { 0, 0, 0, -1, 0, 1, 0, 0 }, Z = { 1, 0, 0, 0, 0, 0, -1, 0 }, H = { h2, 0, h2, 0, h2, 0, -h2, 0 }, S = { 1, 0, 0, 0, 0, 0, 0, 1 }, T = { 1, 0, 0, 0, 0, 0, h2, h2 } }
  function T.simulate(n, ops, input)
    local V = {}
    for i = 0, 2 ^ n - 1 do V[i] = { 0, 0 } end
    V[tonumber(input or "0", 2) or 0] = { 1, 0 }
    for _, g in ipairs(ops) do
      if g.m then
        local c, t = g.control and 1 << (n - g.control) or 0, 1 << (n - g.target)
        for i = 0, 2 ^ n - 1 do
          if i & t == 0 and i & c == c then
            local a, b, u = V[i], V[i | t], g.m
            V[i] = Z.add(Z.mul({ u[1], u[2] }, a), Z.mul({ u[3], u[4] }, b))
            V[i | t] = Z.add(Z.mul({ u[5], u[6] }, a), Z.mul({ u[7], u[8] }, b))
          end
        end
      end
    end
    return V
  end
  local function amplitude(a)
    -- schoene Werte 1, 1/sqrt2, 1/2, ... mit Vorzeichen oder i, sonst Zahl
    local r = Z.abs(a)
    local num
    for k = 0, 6 do if abs(r - 2 ^ (-k / 2)) < 1e-9 then num = k == 0 and "" or k % 2 == 0 and "\\tfrac1{" .. (1 << k // 2) .. "}" or k == 1 and "\\tfrac1{\\sqrt2}" or "\\tfrac1{" .. (1 << k // 2) .. "\\sqrt2}" end end
    if not num then num = ("%.3g"):format(r) end
    local p = floor(deg(Z.arg(a)) + 0.5) % 360
    if p == 0 then return "+", num elseif p == 180 then return "-", num elseif p == 90 then return "+", num .. "\\mathrm i" elseif p == 270 then return "-", num .. "\\mathrm i" end
    return "+", num .. "e^{" .. p .. "^\\circ\\mathrm i}"
  end
  function T.cmd.quantCircuit(q, m, C, args)
    local o = C.o
    local ops, n = {}, T.int(m.qubits, 1, 1, 6)
    for _, s in ipairs(T.list(args[1])) do
      local g, a, b = s:match("^(%a+)%s+(%d+)%s*(%d*)$")
      a, b = tonumber(a), tonumber(b)
      if g == "CNOT" and b and a ~= b then ops[#ops + 1] = { name = "X", control = a, target = b, m = M.X }
      elseif g == "CZ" and b and a ~= b then ops[#ops + 1] = { name = "Z", control = a, target = b, m = M.Z }
      elseif M[g] and a then ops[#ops + 1] = { name = g, target = a, m = M[g] }
      elseif g == "M" and a then ops[#ops + 1] = { name = "M", target = a }
      else T.warn("Schaltung: '" .. s .. "' nicht lesbar (H 1, X 1, Y 1, Z 1, S 1, T 1, CNOT 1 2, CZ 1 2, M 1)") end
      n = max(n, a or 1, b or 1)
    end
    if n > 6 then T.warn("hoechstens 6 Qubits") return end
    local dy = T.num(m.spacing, 0.95)
    local free, W = {}, 0
    for i = 1, n do free[i] = 1 end
    for _, g in ipairs(ops) do                                     -- so weit links wie moeglich
      local a, b = min(g.target, g.control or g.target), max(g.target, g.control or g.target)
      local c = 1
      for i = a, b do c = max(c, free[i]) end
      g.col = c
      for i = a, b do free[i] = c + 1 end
      W = max(W, c)
    end
    local input = type(m.input) == "string" and m.input:match("^[01]+$") or ("0"):rep(n)
    local x2 = W * 1.0 + 0.5
    for i = 1, n do
      local y = -(i - 1) * dy
      local mx
      for _, g in ipairs(ops) do if g.name == "M" and g.target == i then mx = g.col end end
      o:line("quant wire", { 0, y }, { mx or x2, y })
      if mx then for z = -1, 1, 2 do o:line("quant wire, quant classical wire", { mx, y + 0.03 * z }, { x2, y + 0.03 * z }) end end
      T.lab(C, "quant label, anchor=east", { -0.05, y }, T.math("|" .. (input:sub(i, i) ~= "" and input:sub(i, i) or "0") .. "\\rangle"))
    end
    for k, g in ipairs(ops) do
      T.stage(C, k)
      local y = -(g.target - 1) * dy
      if g.control then
        o:line("quant wire", { g.col, -(g.control - 1) * dy }, { g.col, y })
        o:node("quant control", { g.col, -(g.control - 1) * dy }, "")
        if g.name == "X" then
          o:node("quant target", { g.col, y }, "")
          o:line("quant wire", { g.col - 0.17, y }, { g.col + 0.17, y }) o:line("quant wire", { g.col, y - 0.17 }, { g.col, y + 0.17 })
        else o:node("quant gate", { g.col, y }, "$Z$") end
      elseif g.name == "M" then
        o:node("quant gate", { g.col, y }, "")
        o:emit(("\\draw[quant wire] (%.3f,%.3f) arc[start angle=160, end angle=20, radius=0.19];"):format(g.col - 0.18, y - 0.08))
        o:line("quant wire", { g.col, y - 0.12 }, { g.col + 0.13, y + 0.14 })
      else o:node("quant gate", { g.col, y }, "$" .. g.name .. "$") end
    end
    if m.result ~= "false" then
      local V = T.simulate(n, ops, input)
      local r, k = "", 0
      for i = 0, 2 ^ n - 1 do
        if Z.abs(V[i]) > 1e-9 then
          local s, t = amplitude(V[i])
          local bits = "" for j = n - 1, 0, -1 do bits = bits .. (i >> j & 1) end
          k = k + 1
          if k <= 8 then r = r .. ((k > 1 or s == "-") and s or "") .. t .. "|" .. bits .. "\\rangle" elseif k == 9 then r = r .. "+\\dots" end
        end
      end
      T.stage(C, max(1, #ops))
      T.lab(C, "quant label, anchor=west", { x2 + 0.1, -(n - 1) * dy / 2 }, T.math((m.result == true or not m.result) and r or r))
    end
  end
end
