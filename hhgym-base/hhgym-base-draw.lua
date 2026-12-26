-- hhgym-base-draw.lua -- Optionen lesen und PGF-Pfade ausgeben (gemeinsam fuer Rechenkerne)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local D = require('hhgym-base-draw')
--   Lesen:   local R = D.reader('hhgym-xy')      Warnungen unter diesem Paketnamen
--            R.num(v, default, env), R.range("a:b:c"), R.list("1,2,3:5:0.5", conv),
--            R.point("(1,2)"), R.points("(..)(..)"), R.fun(ausdruck, "x,t", env)
--            D.split(text, known) -> eigene Optionen (Tabelle), uebrige als TikZ-Text
--            D.set("a;b;c") -> Menge
--   Kurven:  D.graph(f, a, b, h, breaks) -> Zug aus kubischen Bezierstuecken (Hermite),
--            an den Stellen breaks geteilt (Knicke, Spruenge)
--   Raster:  D.contour(f, x1, x2, y1, y2, nx, ny, keep) -> Linienzuege f(x,y) = 0;
--            f liefert den Wert und beliebige Zusatzwerte, keep(zusatz) waehlt Stuecke aus
--   Ausgabe: local o = D.output('wv')           Makros \wvM \wvL \wvC \wvZ \wvPath
--            o:run(style, zug), o:poly(style, punkte, close), o:line(style, p, q),
--            o:rect(style, x1, y1, x2, y2), o:param(style, P, dP, a, b, n),
--            o:open(optionen), o:close() (Bereich), o:node(style, p, text), o:coordinate(name, p),
--            o:emit(text), o:stage(k), o:reveal(n, stil, base), o:write(q, solution)
--   Lage:    D.movable(q, warn) nimmt pos und dist aus q.opts heraus (dazu q.pos und q.dist der Szene);
--            (places.pathsonly = true: ohne Namen nur Beschriftungen an Wegen);
--            o:write verschiebt dann die Beschriftungen, deren Text sie nennen
local D = {}
local K = require("hhgym-base")
local Pl = require("hhgym-base-place")
local fmt, trim, floor, abs, max = K.fmt, K.trim, math.floor, math.abs, math.max

function D.set(s) local t = {} for w in s:gmatch("[^;]+") do t[w] = true end return t end

function D.split(str, known)
  local m, rest = {}, {}
  for _, it in ipairs(K.parse(str).order) do
    if known[it.k] then m[it.k] = it.v == nil and true or it.v
    else rest[#rest + 1] = it.raw end
  end
  return m, table.concat(rest, ",")
end

function D.reader(pkg)
  local warn = K.warner(pkg)
  local R = { warn = warn }
  function R.num(v, default, env)
    if v == nil or v == true then return default end
    local x, err = K.eval(v, env)
    if x then return x end
    if err then warn(err) end
    return default
  end
  function R.range(v, conv)
    if type(v) ~= "string" then return nil end
    local q = K.splittop(K.stripbraces(v), ":")
    if #q < 2 then return nil end
    conv = conv or R.num
    return conv(q[1], 0), conv(q[2], 1), q[3] and conv(q[3])
  end
  -- Kommaliste aus Zahlen und Bereichen von:bis:schritt
  function R.list(v, conv)
    conv = conv or R.num
    local out = {}
    if type(v) == "number" then return { v } end
    if type(v) ~= "string" then return out end
    for _, x in ipairs(K.splittop(K.stripbraces(v))) do
      if trim(x) ~= "" then
        local a, b, st = R.range(x, conv)
        if a then
          if not st or st == 0 then st = b == a and 1 or (b - a) / 10 end
          for i = 0, math.min(5000, floor((b - a) / st + 1e-6)) do out[#out + 1] = a + i * st end
        else out[#out + 1] = conv(x, 0) end
      end
    end
    return out
  end
  function R.point(v, conv)
    if type(v) ~= "string" then return nil end
    v = K.stripbraces(v)
    local p = {}
    for i, x in ipairs(K.splittop(v:match("^%((.*)%)$") or v)) do p[i] = (conv or R.num)(x, 0) end
    return p
  end
  function R.points(v, conv)
    local out = {}
    if type(v) == "string" then for p in v:gmatch("%b()") do out[#out + 1] = R.point(p, conv) end end
    return out
  end
  function R.fun(expr, args, env)
    expr = K.stripbraces(tostring(expr))
    local f = load("local " .. args .. " = ... return " .. expr, "Ausdruck", "t", env or K.degenv)
    if not f then warn("Ausdruck '" .. expr .. "' nicht lesbar") return function() return 0 end end
    local told
    return function(...)
      local ok, r = pcall(f, ...)
      if ok and type(r) == "number" and r == r then return r end
      if not told then told = true; warn("Ausdruck '" .. expr .. "' ergibt keine Zahl") end
      return 0
    end
  end
  return R
end

-- Funktionsgraph als Zug { {x,y}, {x1,y1,x2,y2,x,y} | {x,y}, ... }; {x,y} = Strecke
function D.graph(f, a, b, h, breaks)
  local cuts, eps = { a }, 1e-9 * math.max(1, abs(a), abs(b))
  local s = {}
  for _, x in ipairs(breaks or {}) do if x > a + 10 * eps and x < b - 10 * eps then s[#s + 1] = x end end
  table.sort(s)
  for _, x in ipairs(s) do if x > cuts[#cuts] + 10 * eps then cuts[#cuts + 1] = x end end
  cuts[#cuts + 1] = b
  local run = {}
  for i = 1, #cuts - 1 do
    local u, v = cuts[i] + eps, cuts[i + 1] - eps
    local n = math.max(1, math.ceil((v - u) / h - 1e-6))
    local st = (v - u) / n
    local e = 1e-4 * st
    local function slope(x)      -- einseitig an den Raendern des Stuecks
      if x - e < u then return (-3 * f(u) + 4 * f(u + e) - f(u + 2 * e)) / (2 * e) end
      if x + e > v then return (3 * f(v) - 4 * f(v - e) + f(v - 2 * e)) / (2 * e) end
      return (f(x + e) - f(x - e)) / (2 * e)
    end
    local y0, m0 = f(u), slope(u)
    if #run == 0 then run[1] = { u, y0 }
    elseif abs(run[#run][#run[#run]] - y0) > 1e-6 then run[#run + 1] = { u, y0 } end
    for j = 1, n do
      local x0, x1 = u + (j - 1) * st, u + j * st
      local y1, m1 = f(x1), slope(x1)
      run[#run + 1] = { x0 + st / 3, y0 + m0 * st / 3, x1 - st / 3, y1 - m1 * st / 3, x1, y1 }
      y0, m0 = y1, m1
    end
  end
  return run
end

-- Nullinie von f auf einem Raster (Dreiecke, linear), zu Linienzuegen verbunden.
-- f(x,y) -> wert, zusatz; keep(zusatz, interpoliert) entscheidet je Punkt.
function D.contour(f, x1, x2, y1, y2, nx, ny, keep)
  local hx, hy, V, E = (x2 - x1) / nx, (y2 - y1) / ny, {}, {}
  local w = nx + 1
  for j = 0, ny do
    for i = 0, nx do
      local v, e = f(x1 + i * hx, y1 + j * hy)
      V[j * w + i], E[j * w + i] = v == 0 and 1e-300 or v, e
    end
  end
  local P, adj = {}, {}
  -- Schnittpunkt auf der Kante zwischen den Gitterpunkten a und b
  local function cut(a, b)
    if a > b then a, b = b, a end
    local key = a * 4 + (b - a == 1 and 0 or b - a == w and 1 or 2)
    if P[key] == nil then
      local s = V[a] / (V[a] - V[b])
      if keep and not keep(E[a] + s * (E[b] - E[a])) then P[key] = false
      else
        local ia, ib = a % w, b % w
        local ja, jb = a // w, b // w
        P[key] = { x1 + (ia + s * (ib - ia)) * hx, y1 + (ja + s * (jb - ja)) * hy }
      end
    end
    return P[key] and key
  end
  local function join(a, b)
    if not (a and b) then return end
    adj[a], adj[b] = adj[a] or {}, adj[b] or {}
    adj[a][#adj[a] + 1], adj[b][#adj[b] + 1] = b, a
  end
  local function tri(a, b, c)
    local p, q, r = V[a] > 0, V[b] > 0, V[c] > 0
    if p == q and q == r then return end
    if p == q then join(cut(a, c), cut(b, c)) elseif p == r then join(cut(a, b), cut(b, c))
    else join(cut(a, b), cut(a, c)) end
  end
  for j = 0, ny - 1 do
    for i = 0, nx - 1 do
      local a = j * w + i
      tri(a, a + 1, a + w + 1)
      tri(a, a + w, a + w + 1)
    end
  end
  local keys, used, out = {}, {}, {}
  for k in pairs(adj) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b)          -- offene Enden zuerst
    local u, v = #adj[a], #adj[b]
    if u ~= v then return u < v end
    return a < b end)
  for _, k in ipairs(keys) do
    if not used[k] then
      local l = { P[k] }
      used[k] = true
      local c, closed = k, false
      while true do
        local n
        for _, z in ipairs(adj[c]) do if not used[z] then n = z break end end
        if not n then
          for _, z in ipairs(adj[c]) do if z == k and #l > 2 then closed = true end end
          break
        end
        used[n], c = true, n
        l[#l + 1] = P[n]
      end
      l.closed = closed
      if #l > 1 then out[#out + 1] = l end
    end
  end
  return out
end

local O = {}
O.__index = O
function D.output(prefix)
  return setmetatable({ p = "\\" .. prefix, L = {}, S = {}, at = 1, bb = { math.huge, math.huge, -math.huge, -math.huge } }, O)
end
function O:track(x, y)
  local b = self.bb
  b[1], b[2], b[3], b[4] = math.min(b[1], x), math.min(b[2], y), math.max(b[3], x), math.max(b[4], y)
end
function O:emit(s) self.L[#self.L + 1] = s; self.S[#self.L] = self.at end
-- Schritte: was nach o:stage(k) kommt, gehoert zu Schritt k. o:reveal(n, stil) verdeckt alles
-- nach dem n-ten Schritt (Platz und Koordinaten bleiben) und liefert die Zahl der Schritte;
-- leere Schritte zaehlen nicht, n = nil zaehlt nur. base: Schritt 1 gibt es in jedem Fall
function O:stage(k) self.at = k end
function O:stages(base)
  local used, order = { [1] = base }, {}
  for i, l in ipairs(self.L) do if l ~= "%" and l:sub(1, 11) ~= "\\coordinate" then used[self.S[i]] = true end end
  for k in pairs(used) do order[#order + 1] = k end
  table.sort(order)
  return order
end
function O:stageat(n, base) return self:stages(base)[n] end      -- k des n-ten Schritts
function O:reveal(n, style, base)
  local order = self:stages(base)
  if n and order[n] and n < #order then
    local last, L, covered = order[max(1, n)], {}, false
    for i, l in ipairs(self.L) do
      local free = self.S[i] <= last or l:find("\\begin{scope}", 1, true) or l:find("\\end{scope}", 1, true) or
        l:find("clip", 1, true) or l:sub(1, 11) == "\\coordinate" or l:sub(-7) == "%bounds"
      if covered and free then L[#L + 1] = "\\end{scope}"; covered = false
      elseif not covered and not free then L[#L + 1] = "\\begin{scope}[" .. style .. "]"; covered = true end
      L[#L + 1] = l
    end
    if covered then L[#L + 1] = "\\end{scope}" end
    self.L = L
  end
  return max(1, #order)
end
function O:co(p)
  self:track(p[1], p[2])
  return "(" .. fmt(p[1], 5) .. "," .. fmt(p[2], 5) .. ")"
end
function O:xy(x, y) self:track(x, y) return "{" .. fmt(x, 5) .. "}{" .. fmt(y, 5) .. "}" end
function O:path(style, body) self:emit(self.p .. "Path{" .. style .. "}{" .. body .. "}%") end
function O:runstr(run, back)
  local s = {}
  for i, r in ipairs(run) do
    if #r == 6 then
      s[#s + 1] = self.p .. "C" .. self:xy(r[1], r[2]) .. self:xy(r[3], r[4]) .. self:xy(r[5], r[6])
    else s[#s + 1] = self.p .. ((i == 1 and not back) and "M" or "L") .. self:xy(r[1], r[2]) end
    if i % 5 == 0 then s[#s + 1] = "%\n" end
  end
  return table.concat(s)
end
function O:run(style, run) if #run > 1 then self:path(style, self:runstr(run)) end end
-- Bereich mit eigenen Koordinaten; close vermerkt seinen Platz im Bereich
function O:open(opts)
  self:emit("\\begin{scope}[" .. opts .. "]")
  self.stack = { up = self.stack, bb = self.bb }
  self.bb = { math.huge, math.huge, -math.huge, -math.huge }
end
function O:close()
  local b = self.bb
  if b[1] <= b[3] then
    self:emit("\\path (" .. fmt(b[1]) .. "," .. fmt(b[2]) .. ") rectangle (" .. fmt(b[3]) .. "," .. fmt(b[4]) .. ");%bounds")
  end
  self:emit("\\end{scope}")
  self.bb, self.stack = self.stack.bb, self.stack.up
end
-- Kurve durch P(s) = x, y mit Ableitung dP(s), n kubische Stuecke
function O:param(style, P, dP, a, b, n)
  local h = (b - a) / n
  local x0, y0 = P(a)
  local u0, v0 = dP(a)
  local run = { { x0, y0 } }
  for i = 1, n do
    local x1, y1 = P(a + i * h)
    local u1, v1 = dP(a + i * h)
    run[#run + 1] = { x0 + h / 3 * u0, y0 + h / 3 * v0, x1 - h / 3 * u1, y1 - h / 3 * v1, x1, y1 }
    x0, y0, u0, v0 = x1, y1, u1, v1
  end
  self:run(style, run)
end
function O:poly(style, pts, close)
  if #pts > 1 then self:path(style, self:runstr(pts) .. (close and self.p .. "Z" or "")) end
end
function O:line(style, p, q) self:poly(style, { p, q }) end
function O:rect(style, x1, y1, x2, y2)
  self:poly(style, { { x1, y1 }, { x2, y1 }, { x2, y2 }, { x1, y2 } }, true)
end
function O:node(style, p, text) self:emit("\\node[" .. style .. "] at " .. self:co(p) .. " {" .. (text or "") .. "};") end
function O:coordinate(name, p) self:emit("\\coordinate (" .. name .. ") at " .. self:co(p) .. ";") end
function D.movable(q, warn)
  if q.places then return end
  local pos, dist
  q.opts, pos, dist = Pl.split(q.opts or "")
  q.places, q.warn = Pl.both(pos, dist, q.pos, q.dist, warn), warn
end
-- solution = true: Ausgabe ist eine Loesung; ohne q.solutions bleiben nur Platz und Koordinaten
function O:write(q, solution)
  local L, b = self.L, self.bb
  if solution and not q.solutions then
    L = {}
    for _, l in ipairs(self.L) do 
      if l:sub(1, 11) == "\\coordinate" or l:sub(1, 13) == "\\begin{scope}" or l:sub(1, 11) == "\\end{scope}" or
        l:sub(-7) == "%bounds" then L[#L + 1] = l end
    end
    if b[1] <= b[3] then
      L[#L + 1] = "\\path (" .. fmt(b[1]) .. "," .. fmt(b[2]) .. ") rectangle (" .. fmt(b[3]) .. "," .. fmt(b[4]) .. ");"
    end
  end
  local f = assert(io.open(q.outfile, "w"))
  f:write(K.cachehead(q.hash), "\n", Pl.nodes(table.concat(L, "\n"), q.places), "\n", q.tail or "")
  if q.places and L == self.L then
    for _, k in ipairs(q.places:unused()) do q.warn("pos/dist: keine Beschriftung " .. k) end
  end
  f:close()
end

return D
