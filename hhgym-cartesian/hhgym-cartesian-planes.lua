-- hhgym-cartesian-planes.lua -- Bibliothek planes: Geraden und Ebenen zeichnen, Formen und Gleichungssysteme setzen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Rechnung: hhgym-cartesian-calc-planes.lua
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local B = require("hhgym-cas-latex")
local K = require("hhgym-base")
local M = {}
local set, bool, trim, number, list = C.set, K.bool, K.trim, C.number, C.list
local add, sub, norm = C.vadd, C.vsub, C.vnorm

------------------------------------------------------------------------
-- Festlegen und Formen
------------------------------------------------------------------------
function M.define(kind, name, s)
  s = C.clock(s)
  local ok, err = O.guarded(P.define, kind, name, s)
  if not ok then C.warn(err) end
end
-- "E" oder "E: 2x+y=3" (legt fest)
local function resolve(kind, s)
  local n, w = s:match("^%s*(%a[%w_]*)%s*:%s*(.+)$")
  if n then P.define(kind, n, w) return n end
  return trim(s)
end
local formknown = set "form,name,variables"
function M.form(q)
  return C.query(function()
    local m = C.options(q.opts, formknown, "\\cartForm")
    return P.show(trim(C.clock(q.expr)), m.form, { lang = q.lang, variables = m.variables, named = bool(m.name, true) })
  end, q)
end
local solknown = set "variables"
function M.solution(q)
  return C.query(function()
    local m = C.options(q.opts, solknown, "\\cartSolution")
    local o = { lang = q.lang, variables = m.variables }
    local s = trim(q.second)
    local A = B.names[s]
    if not A or O.kind(s) ~= "matrix" then A = P.system(list(s), o).matrix end
    local r = P.solution(q.expr, A, o)
    if C.scenedim() then C.names() end
    return r.tex
  end, q)
end

------------------------------------------------------------------------
-- Rechenwege
------------------------------------------------------------------------
local function way(what, name, known, f)
  C.stepknown[what], C.stepnames[what], C.ways[what] = set(known), name, f
end
way("convert", "Convert", "layout,gap,from,to,method,variables", function(q, o, m)
  o.from, o.method = m.from, m.method
  return P.convert(q.expr, m.to, o)
end)
way("test", "Test", "layout,variables", function(q, o) return P.test(q.expr, q.second, o) end)
way("traces", "TracePointSteps", "layout,variables,names", function(q, o) return P.traces(q.expr, o) end)
way("tracelines", "TraceLineSteps", "layout,variables", function(q, o) return P.tracelines(q.expr, o) end)
way("system", "System", "layout,variables,store", function(q, o, m)
  local r = P.system(list(q.expr), o)
  if m.store then O.clear(m.store) B.names[trim(m.store)] = r.matrix end
  return r
end)

------------------------------------------------------------------------
-- Zeichnen
------------------------------------------------------------------------
local known = C.known
known.line = set "from,to,label,color,width,dashed,vectors,names,pos,dist"
known.plane = set "shape,from,to,label,color,opacity,border,vectors,names,normal,pos,dist"
known.tracepoints = set "label,coordinates,color,dot,pos,dist"
known.tracelines = set "label,color,width,dashed,pos,dist"
local function get(kind, s)
  local f = P.get(resolve(kind, s), kind)
  if f.dim ~= C.scenedim() then O.fail(f.name .. " hat " .. f.dim .. " Koordinaten, das Bild " .. C.scenedim()) end
  return f, P.floats(f)
end
-- Gerade p + r u im Kasten lo .. hi: Parameterwerte
local function clip(p, u, lo, hi)
  local a, b = -math.huge, math.huge
  for i = 1, #p do
    if math.abs(u[i]) < 1e-12 then
      if p[i] < lo[i] - 1e-9 or p[i] > hi[i] + 1e-9 then return end
    else
      local s, t = (lo[i] - p[i]) / u[i], (hi[i] - p[i]) / u[i]
      if s > t then s, t = t, s end
      a, b = math.max(a, s), math.min(b, t)
    end
  end
  if b - a > 1e-9 then return a, b end
end
-- Ebene n x = d im Kasten: Ecken der Reihe nach
local function polygon(n, d, lo, hi)
  local pts = {}
  for i = 1, 3 do
    local j, k = i % 3 + 1, (i + 1) % 3 + 1
    if math.abs(n[i]) > 1e-12 then
      for _, a in ipairs { lo[j], hi[j] } do for _, b in ipairs { lo[k], hi[k] } do
        local x = (d - n[j] * a - n[k] * b) / n[i]
        if x > lo[i] - 1e-9 and x < hi[i] + 1e-9 then
          local p = {}
          p[i], p[j], p[k] = x, a, b
          local new = true
          for _, q in ipairs(pts) do new = new and norm(sub(p, q)) > 1e-7 end
          if new then pts[#pts + 1] = p end
        end
      end end
    end
  end
  if #pts < 3 then return end
  local c = { 0, 0, 0 }
  for _, p in ipairs(pts) do c = add(c, p, 1 / #pts) end
  local u = sub(pts[1], c)
  local v = { n[2] * u[3] - n[3] * u[2], n[3] * u[1] - n[1] * u[3], n[1] * u[2] - n[2] * u[1] }
  local lu, lv = norm(u), norm(v)
  local function angle(p)
    local w, x, y = sub(p, c), 0, 0
    for i = 1, 3 do x, y = x + w[i] * u[i] / lu, y + w[i] * v[i] / lv end
    return math.atan(y, x)
  end
  local W = {}
  for _, p in ipairs(pts) do W[p] = angle(p) end
  table.sort(pts, function(p, q) return W[p] < W[q] end)
  return pts, c
end
local function hints(f, F)
  for _, t in ipairs((f.n or f.dim == 2) and P.tracepoints(f) or {}) do
    local p = O.floats(t[2])
    if norm(p) <= 12 then C.hint(p) end
  end
  C.hint(F.p)
end
local function vectors(op, L, f, F)
  local _, all = C.wants(op)                -- Schalter der Szene: mehrere Objekte, darum mit Index
  local function text(k) return C.vectorname(op, k, f.name, P.nametex(f.name), all) end
  local names = { text "u", text "v" }
  local w = 1
  if C.wants(op, "position") and norm(F.p) > 1e-9 then
    local col = C.color({}, "cartarrow")
    C.arrow(({ [2] = { 0, 0 }, [3] = { 0, 0, 0 } })[f.dim], F.p, col, w)
    C.label(L, { F.p, add(F.p, F.p, -1) }, text "p", "p", nil, 0.08, col, 0.5)
  end
  for i, u in ipairs(C.wants(op, "direction") and F.D or {}) do
    local col = C.color({}, "cartresult")
    C.arrow(F.p, add(F.p, u), col, w)
    C.label(L, { F.p, add(F.p, u) }, names[i], ({ "u", "v" })[i], nil, 0.08, col, 0.5)
  end
end
function C.commands.line(op, s)
  local L = C.placing(op)
  for _, x in ipairs(s:find(":") and { s } or list(s)) do
    local f, F = get("line", x)
    local col, u = C.color(op, "cartline"), F.D[1]
    local a, b = op.from and number(op.from, nil, "from"), op.to and number(op.to, nil, "to")
    if C.wants(op) then vectors(op, L, f, F) end
    if not (a and b) then C.hint(F.p) C.hint(add(F.p, u)) end
    if a then C.hint(add(F.p, u, a)) end
    if b then C.hint(add(F.p, u, b)) end
    C.later(function(lo, hi)
      local c, d = clip(F.p, u, lo, hi)
      if not c and not (a and b) then O.fail("die Gerade " .. f.name .. " liegt außerhalb des Bildes: from und to an \\cartAxes ändern") end
      local p, q = add(F.p, u, a or c), add(F.p, u, b or d)
      C.emit { type = "path", pts = { p, q }, color = col, width = number(op.width, 1, "width"), dash = bool(op.dashed, false) }
      C.label(L, { p, q }, C.caption(op, "$" .. P.nametex(f.name) .. "$"), f.name, nil, 0.08, col, 0.93)
    end)
  end
  C.later(function() C.unused(L) end)
end
function C.commands.plane(op, s)
  local L = C.placing(op)
  if C.scenedim() ~= 3 then O.fail("\\cartPlane geht nur im Raum") end
  local shape = op.shape or "box"
  if not ({ box = 1, triangle = 1, parallelogram = 1 })[shape] then C.warn("shape: erwartet wird box, triangle oder parallelogram") shape = "box" end
  for _, x in ipairs((s:find(":") or s:find("[=(]")) and { s } or list(s)) do
    local f, F = get("plane", x)
    local col = C.color(op, "cartplane")
    if C.scene.env.bw and not op.color then col = "black!35" end
    local function draw(pts, c)
      C.emit { type = "face", pts = pts, color = col, opacity = number(op.opacity, 0.4, "opacity"), border = bool(op.border, true) and "black!55" or nil }
      local best
      for _, p in ipairs(pts) do if not best or p[3] > best[3] + 1e-9 or math.abs(p[3] - best[3]) < 1e-9 and p[2] > best[2] then best = p end end
      local side                             -- etwas neben der Ecke, zur Ecke mit dem groessten x_2 hin
      for _, p in ipairs(pts) do if p ~= best and (not side or p[2] > side[2]) then side = p end end
      C.label(L, { add(add(best, sub(c, best), 0.15), sub(side, best), 0.17) }, C.caption(op, "$" .. P.nametex(f.name) .. "$"), f.name, "center", 0, "black", nil)
      local on, all, named = C.wants(op, "normal")
      if op.normal or on and (all or named) then
        local n = add({ 0, 0, 0 }, F.n, (op.normal == true or not op.normal) and 1 or number(op.normal == "true" and "1" or op.normal, 1, "normal"))
        local nc = C.color({}, "cartresult")
        C.arrow(c, add(c, n), nc, 1)
        C.label(L, { c, add(c, n) }, C.vectorname(op, "n", f.name, P.nametex(f.name), not op.normal), "n", nil, 0.08, nc, 0.6)
      end
    end
    if C.wants(op) then vectors(op, L, f, F) end
    local T = P.tracepoints(f)
    if shape == "triangle" and (#T < 3 or f.d:iszero()) then
      C.warn(f.name .. ": ohne drei Spurpunkte gibt es kein Spurdreieck, gezeichnet wird der Ausschnitt")
      shape = "box"
    end
    if shape == "triangle" then
      local pts, c = {}, { 0, 0, 0 }
      for i, t in ipairs(T) do pts[i] = O.floats(t[2]) c = add(c, pts[i], 1 / 3) end
      draw(pts, c)
    elseif shape == "parallelogram" then
      local function two(k, d) local l = op[k] and op[k] ~= true and list(op[k]) or {} return number(l[1], d, k), number(l[2] or l[1], d, k) end
      local a, b = two("from", 0)
      local c, d = two("to", 1)
      local u, v = F.D[1], F.D[2]
      local function at(r, t) return add(add(F.p, u, r), v, t) end
      if a >= c or b >= d then O.fail("from muss kleiner als to sein") end
      draw({ at(a, b), at(c, b), at(c, d), at(a, d) }, at((a + c) / 2, (b + d) / 2))
    else
      hints(f, F)
      C.later(function(lo, hi)
        local pts, c = polygon(F.n, F.d, lo, hi)
        if not pts then O.fail("die Ebene " .. f.name .. " liegt außerhalb des Bildes: from und to an \\cartAxes ändern") end
        draw(pts, c)
      end)
    end
  end
  C.later(function() C.unused(L) end)
end
function C.commands.tracepoints(op, s)
  local L = C.placing(op)
  local f = P.get(trim(s))
  if f.dim ~= C.scenedim() then O.fail(f.name .. " passt nicht zum Bild") end
  local col = C.color(op, "cartresult")
  local T, seen = P.tracepoints(f), {}
  if #T == 0 then O.fail(f.name .. " hat keine Spurpunkte") end
  for _, t in ipairs(T) do
    local p = O.floats(t[2])
    local key = ("%.6f %.6f %.6f"):format(p[1], p[2], p[3] or 0)
    if not seen[key] then
      if bool(op.dot, true) then C.emit { type = "dot", p = p, color = col } end
      C.label(L, { p }, C.caption(op, "$" .. (bool(op.coordinates, false) and O.pointtex(t[1], t[2], { lang = C.scenelang() }) or O.nametex(t[1])) .. "$"), t[1], "above right", 0.1, col)
    end
    seen[key] = true
  end
  C.unused(L)
end
function C.commands.tracelines(op, s)
  local L = C.placing(op)
  local f, F = get("plane", s)
  local col = C.color(op, "cartresult")
  hints(f, F)
  C.later(function(lo, hi)
    for k = 3, 1, -1 do
      local i, j = k == 1 and 2 or 1, k == 3 and 2 or 3
      local a, b = F.n[i], F.n[j]
      if math.abs(a) + math.abs(b) > 1e-12 then
        local p, u, m = { 0, 0, 0 }, { 0, 0, 0 }, a * a + b * b
        p[i], p[j], u[i], u[j] = F.d * a / m, F.d * b / m, -b, a
        local c, d = clip(p, u, lo, hi)
        if c then
          local q, r = add(p, u, c), add(p, u, d)
          C.emit { type = "path", pts = { q, r }, color = col, width = number(op.width, 1, "width"), dash = bool(op.dashed, false) }
          C.label(L, { q, r }, C.caption(op, "$s_{" .. i .. j .. "}$"), "s" .. i .. j, nil, 0.08, col, 0.5)
        end
      end
    end
    C.unused(L)
  end)
end
return M
