-- hhgym-sets-plane.lua -- Punktmengen der Ebene (Bibliothek plane)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Szene: plane = {A={x^2+y^2<4}, B={y>x}}, domain, y domain, unit, axes, grid, ticks,
-- axis names, corners. Rechnung: hhgym-base-inequalities.lua.
local X = {}
local T = require("hhgym-sets")
local K = require("hhgym-base")
local R = require("hhgym-base-regions")
local D = require("hhgym-base-draw")
local I = require("hhgym-base-inequalities")
local warn = K.warner("hhgym-sets")
local read = D.reader("hhgym-sets")
local fmt = K.fmt
local min, max, abs, sqrt, huge, floor, ceil = math.min, math.max, math.abs, math.sqrt, math.huge, math.floor, math.ceil
local items, mathy = T.tools.items, T.tools.mathy

local function window(m)
  local x1, x2 = read.range(m.domain)
  if not x1 then x1, x2 = -4, 4 end
  local y1, y2 = read.range(m["y domain"])
  if not y1 then y1, y2 = x1, x2 end
  if x2 <= x1 or y2 <= y1 then warn("domain: Bereich a:b mit a < b erwartet"); x1, x2, y1, y2 = -4, 4, -4, 4 end
  return { x1, y1, x2, y2 }
end
local function units(m, B)
  local u = m.unit and m.unit ~= true and K.splittop(m.unit) or {}
  local a = K.eval(u[1])
  if u[1] and not (a and a > 0) then warn("unit=" .. m.unit .. ": Laenge in cm erwartet"); a = nil end
  if not a then a = min(1, 7 / max(B[3] - B[1], B[4] - B[2])) end
  local b = K.eval(u[2])
  return a, b and b > 0 and b or a
end
-- fuer TeX: Laenge der Einheiten in cm
function X.units(sc)
  local m = K.parse(sc).map
  local a, b = units(m, window(m))
  return "{" .. fmt(a, 5) .. "}{" .. fmt(b, 5) .. "}"
end

function X.scene(C, m, set_names)
  local names, conds = {}, {}
  for _, it in ipairs(K.parse(m.plane).order) do
    if it.v == nil then warn("plane: '" .. it.k .. "' hat keine Bedingung (Name={Bedingung})")
    else names[#names + 1], conds[#conds + 1] = it.k, it.v end
  end
  m.sets = table.concat(names, ",")
  C.sets, C.names, C.tex = set_names(m)
  if #names == 0 then C.sets, C.names, C.tex = {}, {}, {} end
  C.n, C.all = #names, 1 << #names
  C.box = window(m)
  C.conds = conds
  C.ux, C.uy = units(m, C.box)
  C.avoid, C.colors = {}, items(m.colors)
  C.plane = I.new(conds, C.box)
  for _, e in ipairs(C.plane.errors) do warn(e) end
  return C
end

local function member(C, i) local t = {} for c = 0, C.all - 1 do t[c] = c >> (i - 1) & 1 == 1 end return t end

-- Boegen gleicher Art zu langen Zuegen verbinden, damit Striche durchlaufen
local function chains(E)
  local at, L = {}, {}
  local function key(v) return v end
  for _, e in ipairs(E) do
    if e.arc.v1 > 0 then
      for _, v in ipairs({ e.arc.v1, e.arc.v2 }) do at[v] = at[v] or {}; table.insert(at[v], e) end
    end
  end
  local used = {}
  local function extend(run, v)
    while v > 0 and #at[v] == 2 do
      local n = at[v][1]
      if used[n] then n = at[v][2] end
      if used[n] then break end
      used[n] = true
      if n.arc.v1 == v then for _, b in ipairs(n.arc) do run[#run + 1] = b end v = n.arc.v2
      else
        for i = #n.arc, 1, -1 do
          local b = n.arc[i]
          run[#run + 1] = { b[7], b[8], b[5], b[6], b[3], b[4], b[1], b[2], line = b.line }
        end
        v = n.arc.v1
      end
    end
    return v
  end
  local function turned(run)
    local r = {}
    for i = #run, 1, -1 do local b = run[i] r[#r + 1] = { b[7], b[8], b[5], b[6], b[3], b[4], b[1], b[2], line = b.line } end
    return r
  end
  for _, e in ipairs(E) do
    if not used[e] then
      used[e] = true
      local run = {}
      for _, b in ipairs(e.arc) do run[#run + 1] = b end
      extend(run, e.arc.v2)
      run = turned(run)
      extend(run, e.arc.v1)
      L[#L + 1] = turned(run)
    end
  end
  return L
end
local function stroke(out, style, run)
  local s = { { run[1][1], run[1][2] } }
  for _, b in ipairs(run) do
    if b.line then s[#s + 1] = { b[7], b[8] } else s[#s + 1] = { b[3], b[4], b[5], b[6], b[7], b[8] } end
  end
  local z = run[#run]
  if abs(z[7] - run[1][1]) + abs(z[8] - run[1][2]) < 1e-9 then out:path(style, out:runstr(s) .. "\\setsZ") else out:run(style, s) end
end
local function edges(C, t, out, style, corners)
  local E = C.plane:edges(t)
  local on, off = {}, {}
  for _, e in ipairs(E) do table.insert(e.on and on or off, e) end
  for _, r in ipairs(chains(off)) do stroke(out, style .. ",sets plane open", r) end
  for _, r in ipairs(chains(on)) do stroke(out, style .. ",sets plane closed", r) end
  local V = C.plane:corners(t, E)
  for _, v in ipairs(V) do
    if v.needed or corners then
      out:node(style .. ",sets plane corner" .. (v.on and "" or ",sets plane corner open"), v)
    end
  end
  return #E + #V > 0
end
function X.outline(C, t, out, style, m, expr)
  if not edges(C, t, out, style, K.bool(m.corners, false)) then
    local all = true
    for _, s in pairs(t) do all = all and s end
    if not all and #C.plane:region(t).pieces == 0 then warn("Bereich '" .. expr .. "' ist im Ausschnitt leer") end
  end
end
-- Linien und Punkte ohne Flaeche; Ergebnis: gibt es noch eine Flaeche zu fuellen?
function X.thin(C, t, out, style)
  local G = C.plane:region(t)
  local E, L = C.plane:edges(t), {}
  for _, e in ipairs(E) do if e.kind == "line" then L[#L + 1] = e end end
  for _, r in ipairs(chains(L)) do stroke(out, "sets plane line" .. (style ~= "" and "," .. style or ""), r) end
  local n = 0
  for _, v in ipairs(C.plane:corners(t, E)) do
    if v.on and v.needed then n = n + 1; out:node("sets plane point set" .. (style ~= "" and "," .. style or ""), v) end
  end
  return #G.pieces > 0 or #L + n == 0
end
-- Stuecke zum Beschriften; Linien und Punkte zaehlen, wenn es keine Flaeche gibt
function X.pieces(C, t)
  local G = C.plane:region(t)
  if #G.pieces > 0 then return G end
  local best, len = nil, 0
  local E = C.plane:edges(t)
  for _, e in ipairs(E) do
    local l = 0
    for _, b in ipairs(e.arc) do l = l + abs(b[7] - b[1]) + abs(b[8] - b[2]) end
    if e.on and l > len then len, best = l, { R.point(e.arc.mid, 0.5) } end
  end
  if not best then for _, v in ipairs(C.plane:corners(t, E)) do if v.on then best = v break end end end
  return { pieces = best and { { spot = best } } or {}, loops = {} }
end

------------------------------------------------------------------------
-- Achsen
------------------------------------------------------------------------
local function step(u, want)
  for _, s in ipairs({ 1, 2, 5, 10, 20, 50, 100, 200, 500, 1000 }) do if s * u >= want then return s end end
  return 1000
end
local function steps(C)
  local v = C.m.ticks
  if v == "false" then return end
  local L = v and v ~= true and K.splittop(v) or {}
  local a = K.eval(L[1])
  local function small(u) return u > 3 and (u > 7 and 0.2 or 0.5) or step(u, 0.45) end
  return a and a > 0 and a or small(C.ux), K.eval(L[2]) or a and a > 0 and a or small(C.uy)
end
function X.open(C, out, region, loops)
  local B = C.box
  for i = 1, C.n do
    if C.colors[i] then loops("sets shade,fill=" .. C.colors[i], region(C, member(C, i)).loops) end
  end
  local sx, sy = steps(C)
  if K.bool(C.m.grid, false) and sx then
    for i = ceil(B[1] / sx - 1e-9), floor(B[3] / sx + 1e-9) do out:line("sets plane grid", { i * sx, B[2] }, { i * sx, B[4] }) end
    for i = ceil(B[2] / sy - 1e-9), floor(B[4] / sy + 1e-9) do out:line("sets plane grid", { B[1], i * sy }, { B[3], i * sy }) end
  end
  out:track(B[1], B[2]) out:track(B[3], B[4])
end
function X.close(C, out, q)
  local B, m = C.box, C.m
  local ux, uy = C.ux, C.uy
  local x0, y0 = max(B[1], min(B[3], 0)), max(B[2], min(B[4], 0))
  local axes = K.bool(m.axes, true)
  if axes then
    local sx, sy = steps(C)
    out:line("sets axis", { B[1], y0 }, { B[3] + 0.35 / ux, y0 })
    out:line("sets axis", { x0, B[2] }, { x0, B[4] + 0.35 / uy })
    local N = items(m["axis names"])
    out:node("sets axis name,anchor=west", { B[3] + 0.35 / ux, y0 }, mathy(N[1] or "x"))
    out:node("sets axis name,anchor=south", { x0, B[4] + 0.35 / uy }, mathy(N[2] or "y"))
    if sx then
      local function each(a, b, s, u, zero, f)
        for i = ceil(a / s - 1e-9), floor(b / s + 1e-9) do
          local v = i * s
          if abs(v - zero) > 1e-9 and v - a > -1e-9 then f(v, "$\\setsnum{" .. fmt(v, 4) .. "}$") end
        end
      end
      each(B[1], B[3], sx, ux, x0, function(v, s)
        out:line("sets tick", { v, y0 - 0.07 / uy }, { v, y0 + 0.07 / uy })
        out:node("sets plane tick label,anchor=north", { v, y0 - 0.09 / uy }, s)
      end)
      each(B[2], B[4], sy, uy, y0, function(v, s)
        out:line("sets tick", { x0 - 0.07 / ux, v }, { x0 + 0.07 / ux, v })
        out:node("sets plane tick label,anchor=east", { x0 - 0.09 / ux, v }, s)
      end)
    end
  end
  if K.bool(m.universe, false) then out:rect("sets universe", table.unpack(B)) end
  local colored = K.bool(m.colored, true)
  -- show sets=solution: Raender und Namen nur mit Loesungen
  local shown = m["show sets"] ~= "solution" and K.bool(m["show sets"], true) or m["show sets"] == "solution" and q.solutions
  -- Raender der Mengen
  local E = {}
  for i = 1, C.n do
    local c = (i - 1) % 7 + 1
    local st = "sets set,sets set " .. c .. (C.colors[i] and ",draw=" .. C.colors[i] or colored and ",sets plane set " .. c or "")
    if shown then edges(C, member(C, i), out, st, K.bool(m.corners, false)) end
  end
  if not shown or not K.bool(m["show names"], true) then return end
  -- Namen: innen am Rand der Menge, wo am meisten Platz ist
  local at = items(m["names at"])
  local lines, placed = {}, {}
  for _, a in ipairs(C.plane.A.arcs) do
    if C.plane:face(a.left) and C.plane:face(a.right) then
      for _, b in ipairs(a) do
        local n = max(2, ceil(max(abs(b[7] - b[1]) * ux, abs(b[8] - b[2]) * uy) / 0.15))
        for i = 0, n do local x, y = R.point(b, i / n) lines[#lines + 1] = { x * ux, y * uy } end
      end
    end
  end
  for i = 1, C.n do
    local c = (i - 1) % 7 + 1
    local st = "sets name,sets name " .. c .. (C.colors[i] and ",text=" .. C.colors[i] or colored and ",sets plane name " .. c or "")
    local w = C.names[i]:match("^%$") and 0.16 or 0.09 * (utf8.len(C.names[i]) or #C.names[i])
    local p
    if at[i] then
      p = read.point(at[i])
      if not (p and p[2]) then warn("names at: Punkt (x,y) erwartet"); p = nil end
    end
    if not p then
      local best = -huge
      local function try(x, y, bonus)      -- in cm
        local e = min(x - w - B[1] * ux, B[3] * ux - x - w, y - 0.18 - B[2] * uy, B[4] * uy - y - 0.18)
        if e < 0 then return end
        local d = 0.45
        for _, l in ipairs(lines) do d = min(d, sqrt((max(0, abs(l[1] - x) - w)) ^ 2 + (l[2] - y) ^ 2)) end
        if axes then d = min(d, max(0, abs(x - x0 * ux) - w), abs(y - y0 * uy), 0.45)
          -- Zahlen an den Achsen
          if abs(y - (y0 * uy - 0.3)) < 0.32 or (x + w > x0 * ux - 0.6 and x - w < x0 * ux) then d = d - 0.15 end
        end
        for _, q in ipairs(placed) do if abs(q[1] - x) < q[3] + w + 0.1 and abs(q[2] - y) < 0.4 then d = d - 1 end end
        local s = min(d, 0.3) + bonus + 0.012 * sqrt((x / ux - (B[1] + B[3]) / 2) ^ 2 * ux * ux + (y / uy - (B[2] + B[4]) / 2) ^ 2 * uy * uy) + 0.004 * (x + y)
        if s > best then best, p = s, { x / ux, y / uy } end
      end
      local t = member(C, i)
      for _, e in ipairs(C.plane:edges(t)) do
        for _, b in ipairs(e.arc) do
          for _, f in ipairs({ 0.03, 0.15, 0.3, 0.5, 0.7, 0.85, 0.97 }) do
            local x, y = R.point(b, f)
            local u, v = R.deriv(b, f)
            u, v = u * ux, v * uy
            local h = sqrt(u * u + v * v)
            if h > 0 then
              for _, s in ipairs(e.kind == "edge" and { e.left and 1 or -1 } or { 1, -1 }) do
                local g = 0.24 + w * abs(v) / h
                try(x * ux - s * g * v / h, y * uy + s * g * u / h, 0)
              end
            end
          end
        end
      end
      if not p then
        local G = X.pieces(C, t)
        if #G.pieces > 0 then
          local q = G.pieces[1]
          if q.spot then p = { q.spot[1] + 0.25 / ux, q.spot[2] + 0.25 / uy } else p = { R.pole(q, 1, 1) } end
        end
      end
    end
    if p then
      placed[#placed + 1] = { p[1] * ux, p[2] * uy, w }
      out:node(st, p, C.names[i])
    else warn("Menge " .. C.sets[i] .. " ist im Ausschnitt leer") end
  end
end

------------------------------------------------------------------------
-- Punkte
------------------------------------------------------------------------
local kpoints = D.set("solution;check;labels")
function X.points(q, C, out, codes)
  if not C.plane then warn("setsPoints braucht eine Szene mit plane=") return end
  local m, rest = D.split(q.opts, kpoints)
  local t = m.check and m.check ~= true and codes(C, m.check)
  for _, it in ipairs(K.parse(q.args[1]).order) do
    local p = read.point(it.v or it.k)
    if not (p and p[1] and p[2]) then warn("setsPoints: Punkt (x,y) erwartet, nicht '" .. it.raw .. "'")
    else
      local st = "sets plane point"
      if t and (q.solutions or not m.solution) then st = st .. (t[C.plane:code(p[1], p[2])] and ",sets point in" or ",sets point out") end
      out:node(st .. (rest ~= "" and "," .. rest or ""), p)
      if it.v and K.bool(m.labels, true) then out:node("sets plane point label", p, mathy(it.k)) end
    end
  end
  if m.solution then q.opts = "" end       -- Punkte bleiben sichtbar, nur die Farbe ist Loesung
end
function X.contains(sc, expr, point)
  local C = T.sceneof(sc)
  if not C.plane then warn("setsIfPoint braucht eine Szene mit plane=") return "0" end
  local p, t = read.point(point), T.codes(C, expr)
  if not (t and p and p[1] and p[2]) then warn("setsIfPoint: Punkt (x,y) erwartet") return "0" end
  return t[C.plane:code(p[1], p[2])] and "1" or "0"
end
function X.condition(sc, name, lang, whole)
  local C = T.sceneof(sc)
  for i, s in ipairs(C.sets) do
    if s == K.trim(name) and C.conds then
      local c = I.tex(C.conds[i], lang == "en")
      return whole and "\\{(x,y)\\mid " .. c .. "\\}" or c
    end
  end
  warn("setsCondition: Menge '" .. name .. "' unbekannt")
  return "\\text{??}"
end
X.tex = I.tex
return X
