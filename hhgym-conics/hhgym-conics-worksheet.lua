-- hhgym-conics-worksheet.lua -- Aufgaben, Loesungswege, Koordinatengitter
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local sqrt, abs, floor, pi, deg = math.sqrt, math.abs, math.floor, math.pi, math.deg
return function(C, H)
local fmt, trim, bool, sty, num = H.fmt, H.trim, H.bool, H.sty, H.num
local function T(de, en) return C.lang == "de" and de or en end
local function gcd(a, b) a, b = abs(a), abs(b); while b > 0 do a, b = b, a % b end return a end

-- Dezimaltrennzeichen folgt der Sprache
local function dec(x, d)
  local s = fmt(x, d or 3)
  if C.lang == "de" then s = s:gsub("%.", "{,}") end
  return s
end
-- moeglichst ganzzahlige Koeffizienten
local function integers(c)
  local m = 0
  for i = 1, 6 do m = math.max(m, abs(c[i])) end
  local small = 1
  for i = 1, 6 do local v = abs(c[i])/m; if v > 1e-9 then small = math.min(small, v) end end
  for k = 1, 5000 do
    local ok, r, f = true, {}, k/m
    for i = 1, 6 do
      local v = c[i]*f
      r[i] = floor(v + 0.5)
      if abs(v - r[i]) > 1e-7*k or (abs(c[i]) > 1e-9*m and r[i] == 0) then ok = false; break end
    end
    if ok then
      local g = 0; for i = 1, 6 do g = gcd(g, r[i]) end
      local s = 1; for i = 1, 6 do if r[i] ~= 0 then s = r[i] > 0 and 1 or -1; break end end
      for i = 1, 6 do r[i] = s*r[i]/g + 0.0 end
      return r, true
    end
  end
  local r = {}
  local s = abs(c[1]) > 1e-9 and c[1] or (abs(c[3]) > 1e-9 and c[3] or m)
  for i = 1, 6 do r[i] = c[i]/s end
  return r, false
end
local vars = { "x^2", "xy", "y^2", "x", "y", "" }
local function poly(c)
  local t = ""
  for i = 1, 6 do if abs(c[i]) > 1e-9 then
    local a = abs(c[i])
    t = t .. (c[i] < 0 and "-" or (t == "" and "" or "+")) .. ((abs(a-1) < 1e-9 and i < 6) and "" or dec(a)) .. vars[i] end end
  return (t == "" and "0" or t) .. "=0"
end

-- zufaellige Aufgabe mit ganzzahligen Koeffizienten
local kinds = { "ellipse", "hyperbola", "parabola", "circle" }
local function task(rng, kind, shifted, rotated)
  local function pick(a, b) return a + floor(rng()*(b - a + 1)*0.9999999) end
  local function sign() return rng() < 0.5 and -1 or 1 end
  if kind == "random" then kind = kinds[pick(1, rotated and 3 or 4)] end
  local h, k = 0, 0
  if shifted then h, k = sign()*pick(1, 4), sign()*pick(1, 3) end
  if rotated then
    -- Hauptachsen in Richtung (p, q): alpha (p x + q y)^2 + beta (-q x + p y)^2 = gamma
    local dir = ({ { 1, 1 }, { 2, 1 }, { 1, 2 } })[pick(1, 3)]
    local p, q = dir[1], dir[2]
    local n2 = p*p + q*q
    if kind == "parabola" then
      -- (-q x + p y)^2 = 2 p0 n (p x + q y)
      local f = 2*pick(1, 2)*n2
      return { q*q, -2*p*q, p*p, -f*p, -f*q, 0 }
    end
    local a2, b2 = pick(2, 5)^2, pick(1, 3)^2
    if a2 <= b2 then a2 = b2 + 5 end
    local s = kind == "hyperbola" and -1 or 1
    -- (px+qy)^2/(n2 a2) + s (-qx+py)^2/(n2 b2) = 1
    return { b2*p*p + s*a2*q*q, 2*p*q*(b2 - s*a2), b2*q*q + s*a2*p*p, 0, 0, -n2*a2*b2 }
  end
  if kind == "circle" then local r = pick(1, 5); return { 1, 0, 1, -2*h, -2*k, h*h + k*k - r*r } end
  if kind == "parabola" then
    local f = sign()*2*pick(1, 4)                -- (y-k)^2 = f (x-h) oder vertauscht
    if rng() < 0.5 then return { 0, 0, 1, -f, -2*k, k*k + f*h } end
    return { 1, 0, 0, -2*h, -f, h*h + f*k }
  end
  local a = pick(2, 5); local b = pick(1, 4); if b == a then b = a - 1 end
  local a2, b2 = a*a, b*b
  if kind == "hyperbola" then
    local g = sign()                              -- Hauptachse waagerecht oder senkrecht
    return { b2, 0, -a2, -2*b2*h, 2*a2*k, b2*h*h - a2*k*k - g*a2*b2 }
  end
  return { b2, 0, a2, -2*b2*h, -2*a2*k, b2*h*h + a2*k*k - a2*b2 }
end
local function store(name, c)
  local E = H.entry(c)
  H.register(name, E.K or E.Q)
  if E.K then H.setconic(name, E.K)
  else H.setvalue(name, "type", H.typenames[E.why][1]); H.setvalue(name, "typ", H.typenames[E.why][2]) end
  H.setvalue(name, "equation", poly((integers(c))))
  return E
end
-- \conicTask[kind=, seed=, shift, rotate]{Name}
function C.cmds.task(spec)
  local m = H.parse(spec.opts).map
  local N = require("hhgym-base-num")
  local rng = N.rng(floor(num(m.seed, 1))).uniform
  for _ = 1, 5 do rng() end
  store(trim(spec.args[1]), task(rng, trim(m.kind or "random"), bool(m.shift, true), bool(m.rotate, false)))
end

local function pt(p) return "(" .. dec(p[1]) .. T("\\mid ", ",\\,") .. dec(p[2]) .. ")" end
local function kindtext(E)
  local n = E.K and H.typenames[H.kindname(E.K)] or H.typenames[E.why]
  return C.lang == "de" and n[2] or n[1]
end
-- Kurzangabe: Mittelpunkt, Halbachsen usw.
local function data(K)
  local F = K.kind == "parabola" and { K:toworld(K.p/2, 0) } or { K:toworld(-K.c, 0), K:toworld(K.c, 0) }
  local M = pt({ K.cx, K.cy })
  if K.kind == "parabola" then return "S" .. M .. ",\\; p=" .. dec(K.p) .. ",\\; F" .. pt(F[1]) end
  if K.circle then return "M" .. M .. ",\\; r=" .. dec(K.a) end
  return "M" .. M .. ",\\; a=" .. dec(K.a) .. ",\\; b=" .. dec(K.b) .. ",\\; e=" .. dec(K.e)
end
local function sh(v, c)                           -- x-3, x+2, x
  if abs(c) < 1e-9 then return v end
  return "(" .. v .. (c > 0 and "-" or "+") .. dec(abs(c)) .. ")"
end
local function term(c, body, first)
  if abs(c) < 1e-9 then return "" end
  local a = abs(c)
  return (c < 0 and "-" or (first and "" or "+")) .. (abs(a-1) < 1e-9 and "" or dec(a)) .. body
end

-- Loesungsweg als Liste { Text, Formel }
local function steps(E)
  local c = integers(H.coeffs(E.Q))
  local A, B, Cq, D, Ee, F = table.unpack(c)
  local S = {}
  local function s(t, f) S[#S+1] = { t, f } end
  local d = 4*A*Cq - B*B
  s(T("Gleichung", "equation"), poly(c))
  s(T("Diskriminante", "discriminant"), "4AC-B^2=" .. dec(d) .. (abs(d) < 1e-9 and "" or (d > 0 and ">0" or "<0")) .. "\\;\\Rightarrow\\;\\text{"
    .. (abs(d) < 1e-9 and T("Parabeltyp", "parabolic type") or (d > 0 and T("Ellipsentyp", "elliptic type") or T("Hyperbeltyp", "hyperbolic type"))) .. "}")
  local K = E.K
  if not K then s(T("Art", "kind"), "\\text{" .. kindtext(E) .. "}"); return S end
  if abs(B) > 1e-9 then
    -- Mittelpunkt, Drehung, Eigenwerte
    if K.kind ~= "parabola" then
      s(T("Mittelpunkt", "centre"), "2A x_M+B y_M+D=0,\\; B x_M+2C y_M+E=0\\;\\Rightarrow\\; M" .. pt({ K.cx, K.cy })) end
    s(T("Drehwinkel", "rotation angle"), (abs(A-Cq) < 1e-9 and "A=C" or "\\tan 2\\varphi=\\tfrac{B}{A-C}=" .. dec(B/(A-Cq)))
      .. "\\;\\Rightarrow\\;\\varphi=" .. dec(deg(K.ang), 2) .. "^\\circ")
    local ca, sa = K.ca, K.sa
    local l1, l2 = A*ca*ca + B*ca*sa + Cq*sa*sa, A*sa*sa - B*ca*sa + Cq*ca*ca
    s(T("Eigenwerte", "eigenvalues"), "\\lambda_1=" .. dec(l1) .. ",\\;\\lambda_2=" .. dec(l2))
  elseif K.kind == "parabola" then
    local v, w, q, l, o, k, h
    if abs(Cq) > 1e-9 then v, w, q, l, o = "y", "x", Cq, Ee, D else v, w, q, l, o = "x", "y", A, D, Ee end
    k = -l/(2*q)
    local f = -o/q; h = (F - q*k*k)/(-o)
    if abs(l) > 1e-9 then
      s(T("quadratische Ergänzung", "completing the square"), term(q, sh(v, k) .. "^2", true) .. "=" .. term(-o, w, true) .. term(q*k*k - F, "1", false):gsub("1$", ""):gsub("^%+$", "+1"):gsub("^%-$", "-1")) end
    s(T("Scheitelform", "vertex form"), sh(v, k) .. "^2=" .. term(f, sh(w, h), true))
  else
    local h, k = K.cx, K.cy
    local R = A*h*h + Cq*k*k - F
    if abs(h) + abs(k) > 1e-9 then
      s(T("quadratische Ergänzung", "completing the square"), term(A, sh("x", h) .. "^2", true) .. term(Cq, sh("y", k) .. "^2", false) .. "=" .. dec(R)) end
    if K.circle then s(T("Mittelpunktsform", "centre form"), sh("x", h) .. "^2+" .. sh("y", k) .. "^2=" .. dec(K.a^2))
    else
      local function fr(v, o, q)
        local g = R/q
        return (g < 0 and "-" or "+") .. "\\frac{" .. sh(v, o) .. "^2}{" .. dec(abs(g)) .. "}" end
      local a, b = fr("x", h, A), fr("y", k, Cq)
      if a:sub(1, 1) == "-" then a, b = b, a end
      s(T("Mittelpunktsform", "centre form"), a:gsub("^%+", "") .. b .. "=1") end
  end
  if abs(B) > 1e-9 then
    s(T("Normalform", "normal form"), (H.normalform(K):gsub("(%d)%.(%d)", C.lang == "de" and "%1{,}%2" or "%1.%2")):gsub("x", "\\xi "):gsub("y", "\\eta ") .. "") end
  s(T("Art", "kind"), "\\text{" .. kindtext(E) .. "}")
  s(T("Bestimmungsstücke", "elements"), data(K))
  if K.kind ~= "parabola" and not K.circle then
    s(T("Brennpunkte", "foci"), "F_1" .. pt(K:toworld(-K.c, 0)) .. ",\\; F_2" .. pt(K:toworld(K.c, 0))) end
  return S
end

-- \conicSolution{K}: Loesungsweg (nur mit \hhgymset{solutions}, ausser mit always)
function C.cmds.solution(spec)
  local m = H.parse(spec.opts).map
  local E = H.getconic(spec.args[1]); if not E then return end
  if not C.solutions and not (m.always and bool(m.always, true)) then return end
  H.emit("{\\conicSolutionStyle\\begin{tabular}{@{}l@{\\quad}l@{}}")
  for _, s in ipairs(steps(E)) do H.emit(s[1] .. ":&$" .. (s[2]:find("\\frac") and "\\rule[-10pt]{0pt}{27pt}" or "") .. "\\displaystyle " .. s[2] .. "$\\\\[3pt]") end
  H.emit("\\end{tabular}}")
end

-- \conicSheet[n=, seed=, kind=, shift, rotate, columns=]: Aufgabentabelle
function C.cmds.sheet(spec)
  local m = H.parse(spec.opts).map
  local N = require("hhgym-base-num")
  local n, seed = floor(num(m.n, 6)), floor(num(m.seed, 1))
  local name = trim(m.name or "task")
  local ks = {}
  for _, s in ipairs(H.splittop(H.strip(m.kind or "random"))) do ks[#ks+1] = trim(s) end
  local rng = N.rng(seed).uniform
  for _ = 1, 5 do rng() end
  local rot = m.rotate and trim(tostring(m.rotate))
  local used = {}
  H.emit("{\\conicSheetStyle\\begin{tabular}{@{}r@{\\quad}l@{\\quad}l@{\\quad}l@{}}\\hline")
  H.emit("&" .. T("Gleichung", "equation") .. "&" .. T("Art", "kind") .. "&" .. T("Bestimmungsstücke", "elements") .. "\\\\\\hline")
  for i = 1, n do
    local ro = rot == "true" or rot == "mixed" and i % 2 == 0
    local kind = ks[(i-1) % #ks + 1]
    local c, eq
    for _ = 1, 20 do                              -- keine Aufgabe doppelt
      c = task(rng, kind, bool(m.shift, true), ro)
      eq = poly((integers(c)))
      if not used[eq] then break end
    end
    used[eq] = true
    local E = store(name .. "-" .. i, c)
    local a, b = "\\conicBlank{2.2cm}", "\\conicBlank{5.6cm}"
    if C.solutions then a, b = "\\conicSolutionText{" .. kindtext(E) .. "}", "\\conicSolutionText{$" .. data(E.K) .. "$}" end
    H.emit(i .. ".&\\rule[-7pt]{0pt}{20pt}$" .. eq .. "$&" .. a .. "&" .. b .. "\\\\")
  end
  H.emit("\\hline\\end{tabular}}")
end

-- \conicGrid[step=, labels]{(x1,y1)(x2,y2)}: Karoraster mit Achsen
function C.cmds.grid(spec)
  local O = H.parse(spec.opts); local m = O.map
  local P = H.pointlist(spec.args[1])
  if #P < 2 then P = { { -4, -4 }, { 4, 4 } } end
  local s = num(m.step, 1)
  local x1, y1, x2, y2 = P[1][1], P[1][2], P[2][1], P[2][2]
  local st = sty("conic task grid", H.passthrough(O, { step=1, labels=1, axes=1 }))
  for i = math.ceil(x1/s - 1e-9), floor(x2/s + 1e-9) do H.line(st, { i*s, y1 }, { i*s, y2 }) end
  for i = math.ceil(y1/s - 1e-9), floor(y2/s + 1e-9) do H.line(st, { x1, i*s }, { x2, i*s }) end
  if bool(m.axes, true) then
    H.emit("\\path[conic task axis] " .. H.xy({ x1, 0 }) .. " -- " .. H.xy({ x2 + 0.3, 0 }) .. " node[below]{$x$};")
    H.emit("\\path[conic task axis] " .. H.xy({ 0, y1 }) .. " -- " .. H.xy({ 0, y2 + 0.3 }) .. " node[left]{$y$};")
  end
  if bool(m.labels, true) then
    for i = math.ceil(x1), floor(x2) do if i ~= 0 then H.emit("\\path " .. H.xy({ i, 0 }) .. " node[conic task label, below]{$" .. i .. "$};") end end
    for i = math.ceil(y1), floor(y2) do if i ~= 0 then H.emit("\\path " .. H.xy({ 0, i }) .. " node[conic task label, left]{$" .. i .. "$};") end end
  end
end
end
