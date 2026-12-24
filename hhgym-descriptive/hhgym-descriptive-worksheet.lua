-- hhgym-descriptive-worksheet.lua -- Bibliothek worksheet von hhgym-descriptive
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Wuerfelgebaeude mit Bauplan, Zuordnungsblaetter (Koerper und Risse),
-- leere Vorlagen.
return function(DG)
local I = DG.internal
local num, bool, trim, fmt, warn, namelist, numlist, stripbraces, splittop =
  I.num, I.bool, I.trim, I.fmt, I.warn, I.namelist, I.numlist, I.stripbraces, I.splittop
local floor, min, max, abs = math.floor, math.min, math.max, math.abs

-- eigener Zufallsgenerator (gleich in allen Laeufen und Maschinen)
local function rng(seed)
  local s = floor(seed or 1) % 2147483647
  if s <= 0 then s = s + 2147483646 end
  for _ = 1, 5 do s = s * 48271 % 2147483647 end
  return function(n) s = s * 48271 % 2147483647; return s % n + 1 end
end

----------------------------------------------------------------------------
-- Wuerfelgebaeude: \dgSolid[heights={{3,2},{1,0}} | random={3,3,3}, seed=, a=1]{cubes}
----------------------------------------------------------------------------
-- Zeilen von hinten nach vorn (wie der Bauplan auf dem Papier), Spalten von
-- links nach rechts
local function readplan(o)
  local H = {}
  if o.random then
    local R = numlist(o.random)
    local nx, ny, m = R[1] or 3, R[2] or 3, R[3] or 3
    local r = rng(num(o.seed, 1))
    for j = 1, ny do H[j] = {}; for i = 1, nx do H[j][i] = r(m + 1) - 1 end end
    -- nicht leer: jede Zeile und Spalte hat einen Wuerfel
    for j = 1, ny do local s = 0; for i = 1, nx do s = s + H[j][i] end; if s == 0 then H[j][r(nx)] = r(m) end end
    for i = 1, nx do local s = 0; for j = 1, ny do s = s + H[j][i] end; if s == 0 then H[r(ny)][i] = r(m) end end
    return H
  end
  local s = trim(tostring(o.heights or o.plan or "1"))
  local rows = s:find(";") and splittop(s, ';') or splittop(s, ',')
  if not s:find("[;{]") then rows = {s} end
  for _, r in ipairs(rows) do
    if trim(r) ~= "" then H[#H + 1] = numlist(r) end
  end
  return H
end
DG.readplan = readplan
DG.solidkinds.cubes = function(sc, o)
  local H = readplan(o)
  local a = num(o.a, 1)
  local ny, nx = #H, 0
  for _, r in ipairs(H) do nx = max(nx, #r) end
  local function h(i, j) return H[ny - j] and H[ny - j][i + 1] or 0 end   -- i nach rechts, j nach hinten
  local S = {V = {}, F = {}, group = {}, alledges = true, plan = {H = H, nx = nx, ny = ny, a = a, h = h}}
  local idx = {}
  local function v(i, j, k)
    local key = i .. ":" .. j .. ":" .. k
    if not idx[key] then S.V[#S.V + 1] = {a * i, a * j, a * k}; idx[key] = #S.V end
    return idx[key]
  end
  local function f(...) S.F[#S.F + 1] = {...} end
  for i = 0, nx - 1 do
    for j = 0, ny - 1 do
      local n = h(i, j)
      if n > 0 then
        f(v(i, j, 0), v(i, j + 1, 0), v(i + 1, j + 1, 0), v(i + 1, j, 0))
        f(v(i, j, n), v(i + 1, j, n), v(i + 1, j + 1, n), v(i, j + 1, n))
      end
      for k = 0, n - 1 do
        if i == 0 or h(i - 1, j) <= k then f(v(i, j, k), v(i, j, k + 1), v(i, j + 1, k + 1), v(i, j + 1, k)) end
        if i == nx - 1 or h(i + 1, j) <= k then f(v(i + 1, j, k), v(i + 1, j + 1, k), v(i + 1, j + 1, k + 1), v(i + 1, j, k + 1)) end
        if j == 0 or h(i, j - 1) <= k then f(v(i, j, k), v(i + 1, j, k), v(i + 1, j, k + 1), v(i, j, k + 1)) end
        if j == ny - 1 or h(i, j + 1) <= k then f(v(i, j + 1, k), v(i, j + 1, k + 1), v(i + 1, j + 1, k + 1), v(i + 1, j + 1, k)) end
      end
    end
  end
  S.nogrid = not bool(o.joints, true)
  if S.nogrid then S.alledges = nil end
  return S
end
DG.valuehooks["cube count"] = function(sc, n)
  for _, S in ipairs(sc.solids) do
    if S.plan and (n == "" or S.name == n) then
      local s = 0
      for _, r in ipairs(S.plan.H) do for _, x in ipairs(r) do s = s + x end end
      return s
    end
  end
  return 0
end
-- \dgPlanNumbers[solution, view=top]{Koerper}
DG.kinds.plannumbers = function(sc, oo, a, st)
  local S = sc.solidname[trim(a[1])]
  if not S or not S.plan then warn("plan numbers: '" .. a[1] .. "' is no cube building"); return end
  local pr = trim(sc.o.projection or "isometric")
  local o2 = (pr == "multiview" or pr == "monge") and {views = "top"} or {}
  sc:addviewdraw(o2, st, function(V, out, xs)
    local P = S.plan
    for i = 0, P.nx - 1 do
      for j = 0, P.ny - 1 do
        local function im(x, y) local u, v = V.proj.map(S.tf({P.a * x, P.a * y, P.a * P.h(i, j)})); return {u, v} end
        out:add("\\draw[dg plan cell" .. xs .. "] " .. out:path({im(i, j), im(i + 1, j), im(i + 1, j + 1), im(i, j + 1)}) .. "--cycle;")
        if sc.shown(oo, st) then
          local c = im(i + 0.5, j + 0.5)
          out:add("\\node[dg plan number" .. xs .. sc.extrastyle(oo, st) .. "] at " .. out:pt(c[1], c[2]) .. " {$" .. fmt(P.h(i, j)) .. "$};")
        end
      end
    end
  end)
end

----------------------------------------------------------------------------
-- Leere Vorlagen: \dgBlank[size={w,h}, step=0.5, ...]{Art}
----------------------------------------------------------------------------
DG.kinds.blank = function(sc, oo, a, st)
  local kind = trim(a[1])
  sc.post2 = sc.post2 or {}
  sc.post2[#sc.post2 + 1] = function(out)
    local sz = numlist(oo.size or "12,9")
    local w, h = sz[1] or 12, sz[2] or 9
    local s = num(oo.step, kind == "isometric" and 1 or 0.5)
    local grid = bool(oo.grid, true)
    local en = DG.lang == "en"
    local function P(x, y) return out:pt(x, y) end
    local function line(style, x1, y1, x2, y2) out:add("\\draw[" .. style .. "] " .. P(x1, y1) .. "--" .. P(x2, y2) .. ";") end
    local function text(style, x, y, t) out:add("\\node[" .. style .. "] at " .. P(x, y) .. " {" .. t .. "};") end
    P(0, 0); P(w, h)
    if kind == "isometric" then
      out:add("\\begin{scope}\\clip (0,0) rectangle (" .. fmt(w) .. "," .. fmt(h) .. ");")
      local dx = s * math.sqrt(3) / 2
      for i = 0, floor(w / dx) + 1 do line("dg paper", i * dx, 0, i * dx, h) end
      local n = math.ceil((h + w / math.sqrt(3)) / s) + 1
      for i = -n, n do
        line("dg paper", 0, i * s, w, i * s + w / math.sqrt(3))
        line("dg paper", 0, i * s, w, i * s - w / math.sqrt(3))
      end
      out:add("\\end{scope}")
    elseif grid then
      out:add("\\draw[dg paper] (0,0) grid[step=" .. fmt(s) .. "] (" .. fmt(w) .. "," .. fmt(h) .. ");")
    end
    if bool(oo.frame, true) then out:add("\\draw[dg blank frame] (0,0) rectangle " .. P(w, h) .. ";") end
    if kind == "multiview" then
      local c = numlist(oo.origin or "")
      local x0, y0 = c[1] or floor(0.58 * w / s) * s, c[2] or floor(0.5 * h / s) * s
      line("dg fold", 0, y0, w, y0)
      line("dg fold", x0, 0, x0, h)
      text("dg fold label, anchor=south west", 0, y0, "$x_{12}$")
      text("dg fold label, anchor=north west", x0, h, "$x_{23}$")
      local m = min(w - x0, y0)
      if bool(oo.miter, true) then line("dg miter", x0, y0, x0 + m, y0 - m) end
      if bool(oo["view names"], true) then
        text("dg view name, anchor=north west", 0, h, "\\dgNameFront")
        text("dg view name, anchor=south west", 0, 0, "\\dgNameTop")
        text("dg view name, anchor=north east", w, h, "\\dgNameSide")
      end
    elseif kind == "cabinet" then
      line("dg axis, -{Stealth[length=4pt]}", s, s, s + 3 * s, s)
      line("dg axis, -{Stealth[length=4pt]}", s, s, s, s + 3 * s)
      local q = num(oo.factor, 0.5) * 3 * s
      line("dg axis, -{Stealth[length=4pt]}", s, s, s + q * 0.70711, s + q * 0.70711)
      text("dg axis label, anchor=west", 4 * s, s, "$x$")
      text("dg axis label, anchor=south", s, 4 * s, "$z$")
      text("dg axis label, anchor=south west", s + q * 0.70711, s + q * 0.70711, "$y$")
    elseif kind == "perspective" then
      local y0 = num(oo.horizon, 0.68 * h)
      line("dg horizon", 0, y0, w, y0)
      text("dg label, anchor=south west", 0, y0, "$h$")
      line("dg horizon", 0, 0.18 * h, w, 0.18 * h)
      text("dg label, anchor=south west", 0, 0.18 * h, "$g$")
      local vp = oo["vanishing points"] and numlist(oo["vanishing points"]) or {0.8, w - 0.8}
      for i, x in ipairs(vp) do
        out:add("\\fill[dg vanishing point] " .. P(x, y0) .. " circle[radius=1.4pt];")
        text("dg label, anchor=south", x, y0, "$" .. (en and "V" or "F") .. (#vp > 1 and ("_{" .. i .. "}") or "") .. "$")
      end
    elseif kind == "cotated" then
      -- Massstab
      local n = 5
      for i = 0, n - 1 do
        out:add((i % 2 == 0 and "\\filldraw" or "\\draw") .. "[dg scale bar] " .. P(s + i, 0.4 * s) .. " rectangle " .. P(s + i + 1, 0.4 * s + 0.12) .. ";")
      end
      for i = 0, n do text("dg contour label, anchor=south", s + i, 0.4 * s + 0.12, tostring(i)) end
    end
    local t = oo.title
    if t and t ~= true then text("dg blank title, anchor=south west", 0, h, stripbraces(t)) end
    if bool(oo["name line"], false) then
      text("dg blank title, anchor=south east", w, h, "\\dgNameLine")
    end
  end
end
table.insert(DG.posthooks, function(sc, out) for _, f in ipairs(sc.post2 or {}) do f(out) end end)

----------------------------------------------------------------------------
-- Zuordnen: \dgMatching[seed=, columns=, scale=, task=views|solid|plan, joints]{Plan; Plan; ...}
----------------------------------------------------------------------------
-- liefert LaTeX-Code: oben die Koerper 1, 2, ..., unten die Risse a, b, ... gemischt
function DG.matching(opts, spec, solutions)
  local o = I.parsekeys(opts)
  local L = {}
  for _, p in ipairs(splittop(spec, ';')) do p = trim(p); if p ~= "" then L[#L + 1] = p end end
  local n = #L
  local r = rng(num(o.seed, 1) + 17)
  local perm = {}
  for i = 1, n do perm[i] = i end
  for i = n, 2, -1 do local k = r(i); perm[i], perm[k] = perm[k], perm[i] end
  local sc = o.scale or "0.6"
  local extra = o.options and ("," .. stripbraces(o.options)) or ""
  local function solid(p)
    if p:find("^random") or p:find("^heights") then return "\\dgSolid[name=Q," .. p .. "]{cubes}" end
    if p:find("^\\") then return p end
    return "\\dgSolid[name=Q,heights={" .. p .. "}]{cubes}"
  end
  local task = trim(tostring(o.task or "views"))
  local function item(lab, body) return "\\dgMatchItem{" .. lab .. "}{" .. body .. "}" end
  local T = {"\\begin{dgmatchrow}"}
  for i = 1, n do
    T[#T + 1] = item(tostring(i), "\\begin{dgscene}[projection=" .. (o.projection or "isometric") .. ",scale=" .. sc .. ",hidden=none,labels=false" .. extra .. "]" .. solid(L[i]) .. "\\end{dgscene}")
  end
  T[#T + 1] = "\\end{dgmatchrow}\\begin{dgmatchrow}"
  for i = 1, n do
    local body
    if task == "plan" then
      body = "\\begin{dgscene}[projection=top,scale=" .. sc .. ",hidden=none,labels=false]" .. solid(L[perm[i]]) .. "\\dgPlanNumbers{Q}\\end{dgscene}"
    else
      body = "\\begin{dgscene}[projection=multiview,scale=" .. sc .. ",hidden=" .. (o.hidden or "none") .. ",labels=false,fold labels=false,gap=0.5]" .. solid(L[perm[i]]) .. "\\end{dgscene}"
    end
    T[#T + 1] = item(string.char(96 + i), body)
  end
  T[#T + 1] = "\\end{dgmatchrow}"
  if solutions then
    local s = {}
    for i = 1, n do for j = 1, n do if perm[j] == i then s[#s + 1] = i .. "\\,--\\,\\textit{" .. string.char(96 + j) .. "}" end end end
    T[#T + 1] = "\\dgMatchSolution{" .. table.concat(s, ",\\enspace ") .. "}"
  end
  return table.concat(T)
end
end
