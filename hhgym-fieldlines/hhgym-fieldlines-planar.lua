-- hhgym-fieldlines-planar.lua
-- Koerper in ebenen Feldern (geometry=planar): Dielektrika, Eisenkerne,
-- Leiter beliebiger Form, umstroemte Hindernisse, Waermeleiter, Bleche.
-- Teil des LaTeX-Pakets hhgym-fieldlines.  LPPL 1.3c oder spaeter.
--
-- Verfahren: Randelemente. Auf jeder Koerperoberflaeche sitzt eine stueckweise
-- konstante Flaechenladung sigma; das Feld einer Strecke ist geschlossen
-- bekannt (segfield, segpot im Kern). Bedingungen an den Kollokationspunkten:
--   Grenzflaeche:  eps_a (En + 2 pi sigma) = eps_i (En - 2 pi sigma)
--                  -> sigma = kappa/(2 pi) En,  kappa = (eps_i-eps_a)/(eps_i+eps_a)
--   Leiter:        Potential = Phi des Leiters (Unbekannte), dazu entweder die
--                  Gesamtladung oder das Potential vorgegeben
-- Dieselbe Rechnung gilt fuer E (epsilon), Stroemung (Hindernis: eps_i = 0)
-- und Waerme (Leitfaehigkeit lambda). Beim Magnetfeld sitzen auf den Raendern
-- Stroeme statt Ladungen (Magnetisierungsstroeme): dieselbe Matrix mit -kappa
-- und der Tangentialkomponente von B; so kommt B innen wie aussen direkt
-- heraus, auch fuer sehr grosses mu.
return function(M, X)
local E, base, pt3 = X.E, X.base, X.pt3
local segfield, segpot, solve = X.segfield, X.segpot, X.solve
local K = require("hhgym-base")
local sqrt, abs, pi, floor, ceil, min, max, cos, sin, log =
  math.sqrt, math.abs, math.pi, math.floor, math.ceil, math.min, math.max,
  math.cos, math.sin, math.log
local huge = math.huge
local PL = {}

local function fail(msg) error("hhgym-fieldlines: " .. msg, 0) end

---------------------------------------------------------------------------
-- Formen: Liste geschlossener Polygone um den Ursprung. Aussenrand gegen,
-- Loecher im Uhrzeigersinn. smooth = Kreis/Ellipse (gleichmaessig unterteilt)
---------------------------------------------------------------------------
local function area(L)
  local a = 0
  for i = 1, #L do
    local p, q = L[i], L[i % #L + 1]
    a = a + p[1] * q[2] - q[1] * p[2]
  end
  return a / 2
end
local function orient(L, sgn)
  if area(L) * sgn < 0 then
    local r = {}
    for i = #L, 1, -1 do r[#r + 1] = L[i] end
    r.smooth = L.smooth
    return r
  end
  return L
end
local function ellipse(a, b, n)
  local L = { smooth = true }
  -- Vieleck gleicher Flaeche: Radius etwas groesser als der Kreis
  local f = sqrt(2 * pi / n / sin(2 * pi / n))
  for k = 0, n - 1 do
    local t = 2 * pi * k / n
    L[#L + 1] = { f * a * cos(t), f * b * sin(t) }
  end
  return L
end
-- Ecken abrunden
local function rounded(L, r)
  if not r or r <= 0 then return L end
  local out, n = {}, #L
  for i = 1, n do
    local a, p, b = L[(i - 2) % n + 1], L[i], L[i % n + 1]
    local ux, uy, vx, vy = a[1] - p[1], a[2] - p[2], b[1] - p[1], b[2] - p[2]
    local lu, lv = sqrt(ux * ux + uy * uy), sqrt(vx * vx + vy * vy)
    ux, uy, vx, vy = ux / lu, uy / lu, vx / lv, vy / lv
    local c = ux * vx + uy * vy
    local half = math.acos(max(-1, min(1, c))) / 2
    if half > pi / 2 - 0.05 then out[#out + 1] = p
    else
      local d = min(r / math.tan(half), 0.48 * lu, 0.48 * lv)
      local rr = d * math.tan(half)
      local bx, by = ux + vx, uy + vy
      local lb = sqrt(bx * bx + by * by)
      local h = sqrt(d * d + rr * rr)
      local mx, my = p[1] + bx / lb * h, p[2] + by / lb * h
      local a1 = math.atan(p[2] + d * uy - my, p[1] + d * ux - mx)
      local a2 = math.atan(p[2] + d * vy - my, p[1] + d * vx - mx)
      local da = (a2 - a1 + pi) % (2 * pi) - pi
      local m = max(3, ceil(abs(da) / 0.3))
      for k = 0, m do
        out[#out + 1] = { mx + rr * cos(a1 + da * k / m), my + rr * sin(a1 + da * k / m) }
      end
    end
  end
  return out
end
local function rect(w, h) return { { -w / 2, -h / 2 }, { w / 2, -h / 2 }, { w / 2, h / 2 }, { -w / 2, h / 2 } } end
-- NACA-Profil (4 Ziffern), Drehpunkt im vorderen Viertel, Hinterkante scharf
local function naca(code, c)
  local m, p, t = tonumber(code:sub(1, 1)) / 100, tonumber(code:sub(2, 2)) / 10, tonumber(code:sub(3, 4)) / 100
  local up, lo = {}, {}
  local n = 44
  for k = 0, n do
    local x = (1 - cos(pi * k / n)) / 2
    local yt = 5 * t * (0.2969 * sqrt(x) - 0.1260 * x - 0.3516 * x ^ 2 + 0.2843 * x ^ 3 - 0.1036 * x ^ 4)
    local yc, dy = 0, 0
    if m > 0 and p > 0 then
      if x < p then yc = m / p ^ 2 * (2 * p * x - x * x); dy = 2 * m / p ^ 2 * (p - x)
      else yc = m / (1 - p) ^ 2 * (1 - 2 * p + 2 * p * x - x * x); dy = 2 * m / (1 - p) ^ 2 * (p - x) end
    end
    local th = math.atan(dy)
    up[#up + 1] = { (x - yt * sin(th) - 0.25) * c, (yc + yt * cos(th)) * c }
    lo[#lo + 1] = { (x + yt * sin(th) - 0.25) * c, (yc - yt * cos(th)) * c }
  end
  local L = { asis = true }              -- ab Hinterkante oben herum, gegen den Uhrzeigersinn
  for k = n + 1, 1, -1 do L[#L + 1] = up[k] end
  for k = 2, n do L[#L + 1] = lo[k] end
  return L
end

local function points(str)
  local L = {}
  for inner in (str or ""):gmatch("%(([^()]*)%)") do
    local c = K.splittop(inner)
    local x, y = K.eval(c[1]), K.eval(c[2])
    if not (x and y) then fail("Punkt (" .. inner .. ") ist nicht lesbar") end
    L[#L + 1] = { x, y }
  end
  if #L < 3 then fail("shape=polygon braucht points={(x,y) (x,y) ...} mit mindestens drei Punkten") end
  return L
end

function PL.shape(s, size)
  -- Zahl der Randelemente eines runden Randes nach seiner Groesse im Bild
  local function seg(rad)
    return min(96, max(20, 4 * ceil(2 * pi * rad / (0.018 * (size or 10)) / 4)))
  end
  local w, h, r = s.w or 2, s.h or 1, s.r or 1
  local t, g, rd = s.wall or 0.3, s.gap or 0.5, s.rounding or 0
  local k = s.shape or "circle"
  if k == "circle" then return { ellipse(r, r, seg(r)) } end
  if k == "ellipse" then return { ellipse(w / 2, h / 2, max(48, seg(max(w, h) / 2))) } end
  if k == "ring" then
    if t >= r then fail("ring: wall muss kleiner als radius sein") end
    return { ellipse(r, r, max(48, seg(r))), orient(ellipse(r - t, r - t, max(48, seg(r))), -1) }
  end
  if k == "rectangle" then return { rounded(rect(w, h), rd) } end
  if k == "box" then
    if 2 * t >= min(w, h) then fail("box: wall ist zu gross") end
    return { rounded(rect(w, h), rd),
             orient(rounded(rect(w - 2 * t, h - 2 * t), max(0, rd - t)), -1) }
  end
  if k == "c core" then                    -- Joch mit Luftspalt rechts
    local a, b = w / 2, h / 2
    return { rounded({ { a, -g / 2 }, { a - t, -g / 2 }, { a - t, -b + t }, { -a + t, -b + t },
      { -a + t, b - t }, { a - t, b - t }, { a - t, g / 2 }, { a, g / 2 }, { a, b }, { -a, b },
      { -a, -b }, { a, -b } }, rd) }
  end
  if k == "u core" then                    -- oben offen
    local a, b = w / 2, h / 2
    return { rounded({ { -a, -b }, { a, -b }, { a, b }, { a - t, b }, { a - t, -b + t },
      { -a + t, -b + t }, { -a + t, b }, { -a, b } }, rd) }
  end
  if k == "airfoil" then return { naca(s.naca or "2412", w) } end
  if k == "polygon" then return { rounded(orient(points(s.points), 1), rd) } end
  fail("unbekannte Form shape=" .. tostring(k))
end

---------------------------------------------------------------------------
-- Koerper als Element der Szene
---------------------------------------------------------------------------
local function inloop(L, x, y)
  local c = false
  local a = L[#L]
  local ax, ay = a[1], a[2]
  for i = 1, #L do
    local b = L[i]
    local bx, by = b[1], b[2]
    if (ay > y) ~= (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax then c = not c end
    ax, ay = bx, by
  end
  return c
end

function E.body2(s, ctx)
  local cx, cy = pt3(s.p)
  local e = base({ field = s.field or "E", kind = "body", src = s, cx = cx, cy = cy, cz = 0,
    mode = s.mode, eps = s.eps or 1 })
  e.conductor = (s.mode == "grounded" or s.mode == "neutral" or s.mode == "charged"
    or s.mode == "potential") or false
  e.obstacle = (s.mode == "obstacle")
  e.sheet = (s.mode == "sheet")
  if e.obstacle then e.eps = 0 end
  local ca, sa = cos((s.angle or 0) * pi / 180), sin((s.angle or 0) * pi / 180)
  e.loops = {}
  local x1, x2, y1, y2 = huge, -huge, huge, -huge
  for i, L in ipairs(PL.shape(s, ctx.size)) do
    local W = { smooth = L.smooth, asis = L.asis }
    for j, p in ipairs(L) do
      local x, y = cx + ca * p[1] - sa * p[2], cy + sa * p[1] + ca * p[2]
      W[j] = { x, y }
      x1, x2, y1, y2 = min(x1, x), max(x2, x), min(y1, y), max(y2, y)
    end
    e.loops[i] = W
  end
  e.bbox = { x1, x2, y1, y2 }
  e.a = max(x2 - x1, y2 - y1) / 2
  e.perimeter = 0
  for _, L in ipairs(e.loops) do
    for i = 1, #L do
      local a, b = L[i], L[i % #L + 1]
      e.perimeter = e.perimeter + sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
    end
  end
  function e:inside(x, y)
    if x < x1 or x > x2 or y < y1 or y > y2 then return false end
    local c = false
    for i = 1, #self.loops do if inloop(self.loops[i], x, y) then c = not c end end
    return c
  end
  -- naechster Randpunkt
  function e:nearest(x, y)
    local best, bx, by = huge, x, y
    for i = 1, #self.loops do
      local L = self.loops[i]
      local a = L[#L]
      for j = 1, #L do
        local b = L[j]
        local ux, uy = b[1] - a[1], b[2] - a[2]
        local t = ((x - a[1]) * ux + (y - a[2]) * uy) / (ux * ux + uy * uy)
        t = max(0, min(1, t))
        local qx, qy = a[1] + t * ux, a[2] + t * uy
        local d = (x - qx) ^ 2 + (y - qy) ^ 2
        if d < best then best, bx, by = d, qx, qy end
        a = b
      end
    end
    return sqrt(best), bx, by
  end
  function e:dist(x, y)
    local dx = max(x1 - x, 0, x - x2)
    local dy = max(y1 - y, 0, y - y2)
    local d = sqrt(dx * dx + dy * dy)
    if d > 0.06 * ctx.size then return d end
    return (self:nearest(x, y))
  end
  function e:snap(x, y)
    local _, bx, by = self:nearest(x, y)
    return bx, by, 0
  end
  if e.conductor then
    function e:hit(x, y) return self:inside(x, y) end
    function e:hide(x, y) return self:inside(x, y) end
  elseif e.obstacle then
    function e:hide(x, y) return self:inside(x, y) end
  elseif e.sheet then
    function e:hide(x, y) return not self:inside(x, y) end
    function e:hit(x, y) return not self:inside(x, y) end
    e.amount = 0
  end
  -- Feld und Potential der Flaechenladungen
  function e:F(px, py)
    local fx, fy = 0, 0
    local PX, PY, TX, TY, LL, MX, MY, S = self.PX, self.PY, self.TX, self.TY, self.LL, self.MX, self.MY, self.S
    for j = 1, #S do
      local s_ = S[j]
      local dx, dy = px - MX[j], py - MY[j]
      local d2 = dx * dx + dy * dy
      local L = LL[j]
      if d2 > 36 * L * L then
        local f = 2 * s_ * L / d2
        fx, fy = fx + f * dx, fy + f * dy
      else
        local tx, ty = TX[j], TY[j]
        local ft, fn = segfield(px, py, PX[j], PY[j], tx, ty, L)
        fx, fy = fx + s_ * (ft * tx + fn * ty), fy + s_ * (ft * ty - fn * tx)
      end
    end
    if self.field == "B" then fx, fy = -fy, fx end
    if self.gamma and self.gamma ~= 0 then
      local dx, dy = px - self.vx, py - self.vy
      local f = self.gamma / (2 * pi * max(dx * dx + dy * dy, 1e-9))
      fx, fy = fx - f * dy, fy + f * dx
    end
    return fx, fy, 0
  end
  function e:V(px, py)
    local v = 0
    local PX, PY, TX, TY, LL, MX, MY, S = self.PX, self.PY, self.TX, self.TY, self.LL, self.MX, self.MY, self.S
    for j = 1, #S do
      local L = LL[j]
      local dx, dy = px - MX[j], py - MY[j]
      local d2 = dx * dx + dy * dy
      if d2 > 36 * L * L then v = v - S[j] * L * log(d2)
      else v = v + S[j] * segpot(px, py, PX[j], PY[j], TX[j], TY[j], L) end
    end
    return v - (self.shift or 0)
  end
  -- Randpunkte mit Normale, Gewicht und Ladungsdichte (fuer Feldlinien, Influenz)
  function e:samples(spacing)
    local out = {}
    for j = 1, #self.S do
      local n = max(1, ceil(self.LL[j] / spacing))
      for k = 1, n do
        local t = (k - 0.5) / n * self.LL[j]
        out[#out + 1] = { self.PX[j] + t * self.TX[j], self.PY[j] + t * self.TY[j], 0,
          self.TY[j], -self.TX[j], 0, self.LL[j] / n, self.S[j] }
      end
    end
    return out
  end
  return e
end

---------------------------------------------------------------------------
-- Unterteilung in Randelemente (an Ecken feiner)
---------------------------------------------------------------------------
local function panels(e, target)
  e.PX, e.PY, e.TX, e.TY, e.LL, e.MX, e.MY, e.S, e.loopof = {}, {}, {}, {}, {}, {}, {}, {}, {}
  local function put(ax, ay, bx, by, il)
    local L = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
    if L < 1e-12 then return end
    local n = #e.PX + 1
    e.PX[n], e.PY[n], e.LL[n] = ax, ay, L
    e.TX[n], e.TY[n] = (bx - ax) / L, (by - ay) / L
    e.MX[n], e.MY[n] = (ax + bx) / 2, (ay + by) / 2
    e.S[n], e.loopof[n] = 0, il
  end
  for il, L in ipairs(e.loops) do
    for i = 1, #L do
      local a, b = L[i], L[i % #L + 1]
      if L.smooth or L.asis then put(a[1], a[2], b[1], b[2], il)
      else
        local len = sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
        local n = max(1, ceil(len / target))
        if n >= 3 then n = max(n, 8) end
        for k = 0, n - 1 do
          local t1, t2 = k / n, (k + 1) / n
          if n >= 3 then t1, t2 = (1 - cos(pi * t1)) / 2, (1 - cos(pi * t2)) / 2 end
          put(a[1] + t1 * (b[1] - a[1]), a[2] + t1 * (b[2] - a[2]),
              a[1] + t2 * (b[1] - a[1]), a[2] + t2 * (b[2] - a[2]), il)
        end
      end
    end
  end
end

---------------------------------------------------------------------------
-- Loesen: je Feldart ein Gleichungssystem
---------------------------------------------------------------------------
local function solve_field(f, src, bodies, ctx, size)
  -- Stoffwert an einem Ort: kleinster Koerper, der ihn enthaelt
  local function container(x, y, skip)
    local best
    for _, b in ipairs(bodies) do
      if b ~= skip and not b.conductor and b:inside(x, y)
         and (not best or b.perimeter < best.perimeter) then best = b end
    end
    return best
  end
  local sheet
  for _, b in ipairs(bodies) do
    if b.sheet then
      if sheet then fail("nur ein Blech je Szene") end
      sheet = b
    end
  end
  -- Zahl der Randelemente begrenzen
  local per = 0
  for _, b in ipairs(bodies) do per = per + b.perimeter end
  local target = max(0.02 * size, per / 260)
  local idx, N = {}, 0
  for _, b in ipairs(bodies) do
    panels(b, target)
    b.first = N
    for j = 1, #b.PX do idx[N + j] = { b, j } end
    N = N + #b.PX
    if b.sheet then b.epsout = 0
    else
      local L = b.loops[1]
      local c = container(L[1][1], L[1][2], b)
      b.outer = c
      b.epsout = c and c.eps or 1
    end
  end
  if N > 900 then fail("zu viele Koerper (mehr als 900 Randelemente)") end
  -- freie Quellen; Punktladungen in einem Stoff wirken mit q/eps
  local free, qsum = {}, 0
  for _, e in ipairs(src) do
    local scale = 1
    if (e.kind == "charge" or e.kind == "rod") and f ~= "W" then
      local c = container(e.cx, e.cy)
      if c and c.eps > 0 then scale = 1 / c.eps end
    elseif e.kind == "wire" or e.kind == "coil" or e.kind == "magnet" then
      local pts = { { e.cx, e.cy } }
      if e.kind == "coil" then
        pts = {}
        for _, l in ipairs(e.loops) do
          pts[#pts + 1] = { l.cx + l.a * e.e1x, l.cy + l.a * e.e1y }
          pts[#pts + 1] = { l.cx - l.a * e.e1x, l.cy - l.a * e.e1y }
        end
      end
      for _, p in ipairs(pts) do
        if container(p[1], p[2]) then
          fail("Stroeme und Magnete duerfen nicht im Inneren eines magnetisierbaren Koerpers liegen")
        end
      end
    end
    e.scale = scale
    if scale ~= 1 then
      local F0, V0 = e.F, e.V
      function e:F(x, y, z) local a, b, c = F0(self, x, y, z) return scale * a, scale * b, scale * c end
      function e:V(x, y, z) return scale * V0(self, x, y, z) end
    end
    free[#free + 1] = e
    if e.charge2 then qsum = qsum + e.charge2 * scale
    elseif e.kind ~= "vortex" and e.kind ~= "uniform" and e.kind ~= "region" and f ~= "B" then
      qsum = qsum + e.amount * scale
    end
  end
  local function F0(x, y)
    local fx, fy = 0, 0
    for i = 1, #free do
      local a, b = free[i]:F(x, y, 0)
      fx, fy = fx + a, fy + b
    end
    return fx, fy
  end
  local function V0(x, y)
    local v = 0
    for i = 1, #free do v = v + free[i]:V(x, y, 0) end
    return v
  end
  -- Leitergruppen (gemeinsames Potential, gemeinsame Ladung)
  local groups, gof, needC = {}, {}, false
  for _, b in ipairs(bodies) do
    if b.conductor then
      local id = b.src.group and ("g" .. b.src.group) or b
      local g = gof[id]
      if not g then
        g = { mode = b.mode, U = b.src.U or 0, Q = b.src.Q or 0, list = {} }
        gof[id] = g
        groups[#groups + 1] = g
        g.col = N + #groups
      end
      g.list[#g.list + 1] = b
      b.groupdata = g
      if g.mode == "grounded" or g.mode == "potential" then needC = true end
    end
  end
  local n = N + #groups + (needC and 1 or 0)
  local colC = needC and n or nil
  -- Wirbel (Zirkulation) von Hindernissen: getrennt behandelt
  local kutta = {}
  for _, b in ipairs(bodies) do
    b.vx, b.vy = b.cx, b.cy
    b.gamma = b.src.gamma or 0
    if b.obstacle and b.src.kutta then kutta[#kutta + 1] = b end
  end
  local A, rhs = {}, {}
  local ncol = 1 + #kutta
  for c = 1, ncol do rhs[c] = {} end
  for i = 1, n do
    A[i] = {}
    for j = 1, n do A[i][j] = 0 end
    for c = 1, ncol do rhs[c][i] = 0 end
  end
  local function vortexF(b, x, y)
    local dx, dy = x - b.vx, y - b.vy
    local d = 2 * pi * max(dx * dx + dy * dy, 1e-9)
    return -dy / d, dx / d
  end
  -- Freie Ladung innerhalb einer Randkurve
  local function enclosed(L)
    local q, cond = 0, false
    if f == "B" then                       -- umschlossene Stroeme
      for _, e in ipairs(free) do
        if e.kind == "wire" and inloop(L, e.cx, e.cy) then q = q + e.I
        elseif e.kind == "coil" then
          for _, l in ipairs(e.loops) do
            if inloop(L, l.cx + l.a * e.e1x, l.cy + l.a * e.e1y) then q = q + l.I end
            if inloop(L, l.cx - l.a * e.e1x, l.cy - l.a * e.e1y) then q = q - l.I end
          end
        end
      end
      return q, false
    end
    for _, e in ipairs(free) do
      if (e.kind == "charge" or e.kind == "rod") and inloop(L, e.cx, e.cy) then
        q = q + (e.charge2 or e.amount)
      elseif (e.kind == "ring" or e.kind == "plate") and inloop(L, e.cx, e.cy) then
        q = q + e.amount
      end
    end
    for _, b in ipairs(bodies) do
      local p = b.loops[1][1]
      if b.conductor and inloop(L, p[1], p[2]) then cond = true end
    end
    return q, cond
  end
  -- Eigenanteil der Randelemente: Durch die eigene geschlossene Randkurve
  -- tritt von jeder Flaechenladung genau der halbe Fluss (2 pi). Die Diagonale
  -- wird so gewaehlt, dass das auch fuer die Zerlegung gilt; das beruecksichtigt
  -- die Kruemmung und haelt stark polarisierbare Koerper genau.
  local diag = {}
  for j = 1, N do
    local c, m = idx[j][1], idx[j][2]
    if not c.conductor then
      local il = c.loopof[m]
      local tx, ty = c.TX[m], c.TY[m]
      local s = 0
      for k = 1, #c.PX do
        if k ~= m and c.loopof[k] == il then
          local ft, fn = segfield(c.MX[k], c.MY[k], c.PX[m], c.PY[m], tx, ty, c.LL[m])
          s = s + c.LL[k] * ((ft * tx + fn * ty) * c.TY[k] - (ft * ty - fn * tx) * c.TX[k])
        end
      end
      local want = 2 * pi * ((il > 1) and -1 or 1)
      -- s: Fluss je Flaechenladung mal Laenge
      diag[j] = (want * c.LL[m] - s) / c.LL[m]
      c.diag = c.diag or {}
      c.diag[m] = diag[j]
    end
  end
  for i = 1, N do
    local b, k = idx[i][1], idx[i][2]
    local x, y = b.MX[k], b.MY[k]
    local nx, ny = b.TY[k], -b.TX[k]
    local Ai = A[i]
    if b.conductor then
      for j = 1, N do
        local c, m = idx[j][1], idx[j][2]
        Ai[j] = segpot(x, y, c.PX[m], c.PY[m], c.TX[m], c.TY[m], c.LL[m])
      end
      Ai[b.groupdata.col] = -1
      rhs[1][i] = -V0(x, y)
    else
      local ei, ea = b.eps, b.epsout
      local kap = (ei - ea) / (ei + ea) / (2 * pi)
      if f == "B" then kap = -kap end
      for j = 1, N do
        if j ~= i then
          local c, m = idx[j][1], idx[j][2]
          local tx, ty = c.TX[m], c.TY[m]
          local ft, fn = segfield(x, y, c.PX[m], c.PY[m], tx, ty, c.LL[m])
          Ai[j] = -kap * ((ft * tx + fn * ty) * nx + (ft * ty - fn * tx) * ny)
        end
      end
      Ai[i] = Ai[i] + 1 - kap * diag[i]
      local fx, fy = F0(x, y)
      for _, o in ipairs(bodies) do
        if o.gamma ~= 0 then
          local a1, a2 = vortexF(o, x, y)
          fx, fy = fx + o.gamma * a1, fy + o.gamma * a2
        end
      end
      if f == "B" then rhs[1][i] = kap * (fx * b.TX[k] + fy * b.TY[k])
      else rhs[1][i] = kap * (fx * nx + fy * ny) end
      for c, o in ipairs(kutta) do
        local a1, a2 = vortexF(o, x, y)
        rhs[c + 1][i] = kap * (a1 * nx + a2 * ny)
      end
      -- Gesamtladung der Randkurve ist bekannt (Gauss); als Zusatzterm nimmt
      -- sie duennen, stark polarisierbaren Schalen die schlechte Kondition
      local il = b.loopof[k]
      local L = b.loops[il]
      if L.enc == nil then L.enc, L.hascond = enclosed(L) end
      if not L.hascond then
        local want = 0
        if L.enc ~= 0 and f ~= "W" then
          local inner, outer = ei, ea
          if il > 1 then inner, outer = ea, ei end
          if f == "B" then want = L.enc * (outer - inner)
          elseif inner > 0 and outer > 0 then want = L.enc * (1 / outer - 1 / inner) end
        end
        local w = 1 / b.perimeter
        for m = 1, #b.PX do
          if b.loopof[m] == il then Ai[b.first + m] = Ai[b.first + m] + w * b.LL[m] end
        end
        rhs[1][i] = rhs[1][i] + w * want
      end
    end
  end
  for gi, g in ipairs(groups) do
    local r = A[N + gi]
    if g.mode == "grounded" or g.mode == "potential" then
      r[g.col], r[colC] = 1, -1
      rhs[1][N + gi] = (g.mode == "potential") and g.U or 0
    else
      for _, b in ipairs(g.list) do
        for m = 1, #b.PX do r[b.first + m] = b.LL[m] end
      end
      rhs[1][N + gi] = (g.mode == "charged") and g.Q or 0
    end
  end
  if colC then
    for j = 1, N do A[n][j] = idx[j][1].LL[idx[j][2]] end
    rhs[1][n] = -qsum
  end
  solve(A, rhs)
  -- Kutta-Bedingung: gleiche Geschwindigkeit ober- und unterhalb der Hinterkante
  local sol = rhs[1]
  if #kutta > 0 then
    local function vt(col, b, first, self_)
      -- Tangentialgeschwindigkeit am ersten bzw. letzten Randelement
      local k = first and 1 or #b.PX
      local x, y = b.MX[k], b.MY[k]
      local fx, fy = 0, 0
      if col == 1 then
        fx, fy = F0(x, y)
        for _, o in ipairs(bodies) do
          if o.gamma ~= 0 then
            local a1, a2 = vortexF(o, x, y)
            fx, fy = fx + o.gamma * a1, fy + o.gamma * a2
          end
        end
      else
        fx, fy = vortexF(kutta[col - 1], x, y)
      end
      for j = 1, N do
        local c, m = idx[j][1], idx[j][2]
        local tx, ty = c.TX[m], c.TY[m]
        local ft, fn = segfield(x, y, c.PX[m], c.PY[m], tx, ty, c.LL[m])
        if c == b and m == k then fn = 0 end
        local s_ = rhs[col][j]
        fx, fy = fx + s_ * (ft * tx + fn * ty), fy + s_ * (ft * ty - fn * tx)
      end
      return fx * b.TX[k] + fy * b.TY[k]
    end
    local A2, b2 = {}, {}
    for i, b in ipairs(kutta) do
      A2[i] = {}
      for c = 1, #kutta do A2[i][c] = vt(c + 1, b, true) + vt(c + 1, b, false) end
      b2[i] = -(vt(1, b, true) + vt(1, b, false))
    end
    solve(A2, { b2 })
    for c, b in ipairs(kutta) do
      b.gamma = b.gamma + b2[c]
      for i = 1, N do sol[i] = sol[i] + b2[c] * rhs[c + 1][i] end
    end
  end
  for i = 1, N do idx[i][1].S[idx[i][2]] = sol[i] end
  local shift = colC and sol[colC] or 0
  if f == "E" or f == "T" then
    -- der Nullpunkt des Potentials gehoert zum geerdeten Leiter
    if bodies[1] then bodies[1].shift = shift end
  end
  for _, g in ipairs(groups) do
    g.phi = sol[g.col] - shift
    g.charge = 0
    for _, b in ipairs(g.list) do
      local q = 0
      for j = 1, #b.S do q = q + b.S[j] * b.LL[j] end
      local c = container(b.cx, b.cy, b)
      q = q * ((c and c.eps > 0) and c.eps or 1)
      b.total, b.amount = q, q
      g.charge = g.charge + q
    end
  end
end

-- Flussdichte J = eps E im Inneren von Stoffen aus der dualen Rechnung:
-- J ist ausser an den freien Ladungen quellenfrei; auf den Raendern sitzen
-- Wirbelbelegungen (wie Magnetisierungsstroeme). Damit ist das Innenfeld auch
-- fuer sehr grosses eps genau, wo eps * E Rundungsreste verstaerken wuerde.
local function solve_dual(src, bodies)
  local idx, N = {}, 0
  local conds, inner = {}, false
  for _, b in ipairs(bodies) do
    if b.conductor then
      local e = 1
      local best
      for _, c in ipairs(bodies) do
        if not c.conductor and c:inside(b.cx, b.cy) and (not best or c.perimeter < best.perimeter) then best = c end
      end
      if best and best.eps > 0 then e = best.eps end
      conds[#conds + 1] = { b, e }
    else
      if not b.obstacle then inner = true end
      b.dfirst = N
      for j = 1, #b.PX do idx[N + j] = { b, j } end
      N = N + #b.PX
    end
  end
  if not inner then return end
  local function J0(x, y)
    local fx, fy = 0, 0
    for i = 1, #src do
      local a, b = src[i]:F(x, y, 0)
      fx, fy = fx + a / (src[i].scale or 1), fy + b / (src[i].scale or 1)
    end
    for i = 1, #conds do
      local a, b = conds[i][1]:F(x, y)
      fx, fy = fx + a * conds[i][2], fy + b * conds[i][2]
    end
    return fx, fy
  end
  local A, rhs = {}, {}
  for i = 1, N do
    local b, k = idx[i][1], idx[i][2]
    local x, y, nx, ny = b.MX[k], b.MY[k], b.TY[k], -b.TX[k]
    local kap = -(b.eps - b.epsout) / (b.eps + b.epsout) / (2 * pi)
    local Ai = {}
    for j = 1, N do
      if j == i then Ai[j] = 1 - kap * b.diag[k]
      else
        local c, m = idx[j][1], idx[j][2]
        local tx, ty = c.TX[m], c.TY[m]
        local ft, fn = segfield(x, y, c.PX[m], c.PY[m], tx, ty, c.LL[m])
        Ai[j] = -kap * ((ft * tx + fn * ty) * nx + (ft * ty - fn * tx) * ny)
      end
    end
    for m = 1, #b.PX do                    -- Gesamtwirbel jeder Randkurve ist 0
      if b.loopof[m] == b.loopof[k] then
        Ai[b.dfirst + m] = Ai[b.dfirst + m] + b.LL[m] / b.perimeter
      end
    end
    A[i] = Ai
    local fx, fy = J0(x, y)
    rhs[i] = kap * (fx * b.TX[k] + fy * b.TY[k])
  end
  solve(A, { rhs })
  local sheets = {}
  for _, b in ipairs(bodies) do
    if not b.conductor then
      local S = {}
      for j = 1, #b.PX do S[j] = rhs[b.dfirst + j] end
      sheets[#sheets + 1] = { field = "B", PX = b.PX, PY = b.PY, TX = b.TX, TY = b.TY, LL = b.LL,
        MX = b.MX, MY = b.MY, S = S, F = b.F }
    end
  end
  return function(x, y)
    local fx, fy = J0(x, y)
    for i = 1, #sheets do
      local a, b = sheets[i]:F(x, y)
      fx, fy = fx + a, fy + b
    end
    return fx, fy
  end
end

-- alle Koerper der Szene loesen; liefert die Koerper als Elemente
function PL.solve(real, bodies, ctx, size)
  ctx.size = size
  local byf = {}
  for _, b in ipairs(bodies) do
    byf[b.field] = byf[b.field] or {}
    table.insert(byf[b.field], b)
  end
  for f, list in pairs(byf) do
    local src = {}
    for _, e in ipairs(real) do if e.field == f then src[#src + 1] = e end end
    solve_field(f, src, list, ctx, size)
    if f == "E" or f == "T" then list[1].flux = solve_dual(src, list) end
  end
  return bodies
end

-- Feld im Koerper: Waermestrom = lambda E, in Leitern und Hindernissen 0;
-- E und B sind schon die gesuchten Feldgroessen.
function PL.wrap(C, f, bodies)
  local list = {}
  for _, b in ipairs(bodies) do if b.field == f then list[#list + 1] = b end end
  if #list == 0 then return end
  local F, J = C.F[f], list[1].flux
  C.F[f] = function(x, y, z)
    local best, sheet
    for i = 1, #list do
      local b = list[i]
      if b:inside(x, y) then
        if b.conductor or b.obstacle then return 0, 0, 0 end
        if not best or b.perimeter < best.perimeter then best = b end
      elseif b.sheet then return 0, 0, 0 end
    end
    if best and J and best.eps > 0 then    -- im Stoff: aus der Flussdichte
      local fx, fy = J(x, y)
      if f == "T" then return fx, fy, 0 end
      return fx / best.eps, fy / best.eps, 0
    end
    local fx, fy = F(x, y, 0)
    if best and f == "T" then return best.eps * fx, best.eps * fy, 0 end
    return fx, fy, 0
  end
end

---------------------------------------------------------------------------
-- Quellen der Stroemungs- und Waermefelder
---------------------------------------------------------------------------
-- Quelle/Senke: Feld q/(2 pi r) radial
function E.flowsource(s, ctx)
  local x, y = pt3(s.p)
  local q, r = s.q or 1, s.r or 0.1
  local e = base({ field = s.field or "W", kind = "charge", x = x, y = y, z = 0, cx = x, cy = y,
    cz = 0, q = q, amount = q, charge2 = q / (4 * pi), r = r, src = s, dot = true })
  function e:F(px, py)
    local dx, dy = px - x, py - y
    local f = q / (2 * pi * max(dx * dx + dy * dy, 1e-12))
    return f * dx, f * dy, 0
  end
  function e:V(px, py)
    return -q / (4 * pi) * log(max((px - x) ^ 2 + (py - y) ^ 2, 1e-12))
  end
  function e:dist(px, py) return sqrt((px - x) ^ 2 + (py - y) ^ 2) end
  function e:hit(px, py) return (px - x) ^ 2 + (py - y) ^ 2 < 0.81 * r * r end
  function e:snap(px, py)
    local d = self:dist(px, py)
    if d < 1e-12 then return px, py, 0 end
    return x + (px - x) * r / d, y + (py - y) * r / d, 0
  end
  return e
end
-- Potentialwirbel: v = Gamma/(2 pi r), gegen den Uhrzeigersinn positiv
function E.vortex(s, ctx)
  local x, y = pt3(s.p)
  local g, r = s.gamma or 1, s.r or 0.1
  local e = base({ field = "W", kind = "vortex", x = x, y = y, z = 0, cx = x, cy = y, cz = 0,
    gamma = g, r = r, src = s, ux = 0, uy = 0, uz = 1 })
  function e:F(px, py)
    local dx, dy = px - x, py - y
    local f = g / (2 * pi * max(dx * dx + dy * dy, 1e-12))
    return -f * dy, f * dx, 0
  end
  function e:dist(px, py) return sqrt((px - x) ^ 2 + (py - y) ^ 2) end
  return e
end

return PL
end
