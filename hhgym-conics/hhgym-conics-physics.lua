-- hhgym-conics-physics.lua -- Keplerbahnen, Wurfparabeln, Reflexion an Kegelschnitten
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local sqrt, abs, sin, cos, rad, deg, pi, huge = math.sqrt, math.abs, math.sin, math.cos, math.rad, math.deg, math.pi, math.huge
return function(C, H)
C.loadlib("algebra")
local fmt, trim, bool, sty, num = H.fmt, H.trim, H.bool, H.sty, H.num
local function arrow(style, P, v) H.line(style, P, { P[1] + v[1], P[2] + v[2] }) end
local function circle(style, M, r) H.emit("\\path[" .. style .. "] " .. H.xy(M) .. " circle[radius=" .. fmt(r) .. "];") end

------------------------------------------------------------------ Keplerbahn
-- \conicOrbit[a=, e=, rotate=, center=, sectors=, at=, velocity at=, ...]
-- Zeiten in Umlaufzeiten (Ellipse) seit dem Perihel; bei e >= 1 in Einheiten,
-- in denen mu = 4 pi^2 (a = 1 gaebe die Umlaufzeit 1)
function C.cmds.orbit(spec)
  local Or = require("hhgym-astro-calc-orbits")
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "orbit")
  local e = num(m.e, 0.5)
  local a, p = num(m.a, nil), num(m.p, nil)
  if m.rp then p = num(m.rp, 1)*(1 + e) end
  if not p and e >= 1 then p = a and abs(a)*abs(1 - e*e) or 1.5; if e == 1 then p = a and 2*a or 1.5 end end
  if not p then p = (a or 2.5)*(1 - e*e) end
  local mu = num(m.mu, 4*pi*pi)
  local w = num(m.rotate, 0)
  local o = Or.orbit{ p = p, e = e, mu = mu, omega = rad(w) }
  local S = H.point(m.center) or { 0, 0 }
  local function pos(nu) local x, y, vx, vy = Or.state_nu(o, nu); return { S[1]+x, S[2]+y }, { vx, vy } end
  local closed = e < 1
  local unit = closed and o.T or 1
  local tmax = num(m["t max"], nil)
  local numax
  if closed then numax = pi
  elseif tmax then numax = Or.nu_of_t(o, tmax)
  else numax = math.min(num(m["nu max"], e == 1 and 120 or 0.8*deg(o.nu_max)), deg(o.nu_max) - 0.5); numax = rad(numax) end
  tmax = tmax or (closed and 0.5 or Or.t_of_nu(o, numax))
  local function sample(n1, n2, n)
    local t = {}
    for i = 0, n do t[#t+1] = (pos(n1 + (n2-n1)*i/n)) end
    return t
  end
  local function nu(t) return Or.nu_of_t(o, t*unit) end      -- fortlaufend auch nach dem Aphel
  local function cont(n1, n2) while n2 < n1 - 1e-12 do n2 = n2 + 2*pi end return n2 end
  -- Sektoren gleicher Dauer
  local fills = H.labels(m["sector colors"], { "coniccolor!35", "orange!35" })
  local function sector(t1, t2, i)
    local n1 = nu(t1); local n2 = cont(n1, nu(t2))
    if closed and t2 - t1 >= 1 - 1e-9 then n2 = n1 + 2*pi end
    local P = sample(n1, n2, math.max(8, math.floor(60*(n2-n1)/pi)))
    table.insert(P, 1, S)
    H.path(sty("conic sector", "fill=" .. fills[(i-1) % #fills + 1]), P, true)
  end
  local ns = num(m.sectors, nil)
  if ns and ns >= 1 then
    ns = math.floor(ns)
    for i = 1, ns do
      if closed then sector((i-1)/ns, i/ns, i) else sector(-tmax + 2*tmax*(i-1)/ns, -tmax + 2*tmax*i/ns, i) end
    end
  end
  local ds = num(m["sector time"], closed and 1/12 or tmax/6)
  for i, t in ipairs(H.numlist(m["sectors at"])) do sector(t, t + ds, i) end
  if ns or m["sectors at"] then
    H.setvalue(name, "sector area", fmt(0.5*o.h*(ns and (closed and unit/ns or 2*tmax/ns) or ds*unit))) end
  -- Bahn
  local pts = closed and sample(0, 2*pi, 240) or sample(-numax, numax, 240)
  if closed then pts[#pts] = nil end
  H.path(sty("conic orbit", H.passthrough(O, { name=1, a=1, e=1, p=1, rp=1, mu=1, rotate=1, center=1, sectors=1,
    ["sector colors"]=1, ["sector time"]=1, ["sectors at"]=1, at=1, ["velocity at"]=1, ["velocity scale"]=1,
    labels=1, apsides=1, ["t max"]=1, ["nu max"]=1, ["radius at"]=1, ["equal steps"]=1, body=1, axis=1, components=1 })), pts, closed)
  local peri = pos(0)
  local apo = closed and pos(pi)
  local labels = m.labels ~= nil and H.labels(m.labels, C.lang == "de" and { "Sonne", "Perihel", "Aphel" } or { "Sun", "perihelion", "aphelion" }) or {}
  if m.axis and bool(m.axis, true) then H.line(sty("conic axis", H.showopt(m.axis)), peri, apo or S) end
  for _, t in ipairs(H.numlist(m["radius at"])) do H.line("conic focal radius", S, (pos(nu(t)))) end
  local vs = num(m["velocity scale"], 1.1/o.vp*1.0)
  for i, t in ipairs(H.numlist(m["velocity at"])) do
    local P, v = pos(nu(t))
    arrow("conic velocity", P, { v[1]*vs, v[2]*vs })
    H.dot2("conic planet", P)
    H.setvalue(name, "v" .. i, fmt(sqrt(v[1]^2 + v[2]^2)))
  end
  local steps = num(m["equal steps"], nil)
  if steps then for i = 0, steps - 1 do H.dot2("conic planet step", (pos(nu(closed and i/steps or -tmax + 2*tmax*i/(steps-1))))) end end
  local ap = m.apsides and bool(m.apsides, true) or labels[2]
  local function outward(P)
    local d = deg(math.atan(P[2]-S[2], P[1]-S[1])) % 360
    return "anchor=" .. string.format("%.0f", (d + 180) % 360) end
  if ap then
    H.dot2("conic vertex", peri, labels[2], outward(peri), "perihelion")
    if apo then H.dot2("conic vertex", apo, labels[3], outward(apo), "aphelion") end
  end
  if bool(m.body, true) then H.dot2(sty("conic central body", H.showopt(m.body) or ""), S, labels[1], "below", "focus") end
  for i, t in ipairs(H.numlist(m.at)) do
    local P = pos(nu(t))
    H.dot2("conic planet", P); H.coord(name .. "-" .. i, P)
    H.setvalue(name, "r" .. i, fmt(sqrt((P[1]-S[1])^2 + (P[2]-S[2])^2)))
    H.setvalue(name, "nu" .. i, fmt(deg(nu(t)) % 360))
  end
  H.coord(name .. "-S", S); H.coord(name .. "-peri", peri); if apo then H.coord(name .. "-apo", apo) end
  -- als Kegelschnitt registrieren (Brennpunkt S)
  local K
  local wr = rad(w)
  if e < 1 then K = H.conic.new("ellipse", S[1] - o.a*e*cos(wr), S[2] - o.a*e*sin(wr), wr, o.a, o.b)
  elseif e == 1 then K = H.conic.new("parabola", peri[1], peri[2], wr + pi, nil, nil, p)
  else K = H.conic.new("hyperbola", S[1] + abs(o.a)*e*cos(wr), S[2] + abs(o.a)*e*sin(wr), wr, abs(o.a), abs(o.b)) end
  H.register(name, K, e > 1 and { -65, 65 } or nil, e > 1 and "left" or nil)
  H.setconic(name, K)
  H.setvalue(name, "rp", fmt(o.rp)); if closed then H.setvalue(name, "ra", fmt(o.ra)); H.setvalue(name, "T", fmt(o.T)) end
  H.setvalue(name, "vp", fmt(o.vp)); if closed then H.setvalue(name, "va", fmt(o.va)) end
  if e > 1 then H.setvalue(name, "vinf", fmt(o.vinf)) end
end

------------------------------------------------------------------ Wurfparabel
-- \conicProjectile[v=, angles={..}, g=, height=, unit=]: Masse in m und s; unit = cm je m
function C.cmds.projectile(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "throw")
  local v, g, h0 = num(m.v, 10), num(m.g, 9.81), num(m.height, 0)
  local u = num(m.unit, 0.5)
  local P0 = H.point(m.start) or { 0, 0 }
  local at = H.numlist(m.angles or m.angle); if #at == 0 then at = { 45 } end
  local function W(x, y) return { P0[1] + u*x, P0[2] + u*y } end
  local st = sty("conic trajectory", H.passthrough(O, { name=1, v=1, g=1, height=1, unit=1, start=1, angles=1, angle=1,
    envelope=1, focus=1, directrix=1, apex=1, velocity=1, ground=1, foci=1, ["time marks"]=1, labels=1, ["velocity scale"]=1 }))
  local xmax, xmin = 0, 0
  local T = {}
  for i, w in ipairs(at) do
    local vx, vy = v*cos(rad(w)), v*sin(rad(w))
    local te = (vy + sqrt(math.max(vy*vy + 2*g*h0, 0)))/g
    T[i] = { vx = vx, vy = vy, te = te }
    xmax, xmin = math.max(xmax, vx*te), math.min(xmin, vx*te)
  end
  local es = H.showopt(m.envelope)
  local R = v*v/g                                -- groesste Wurfweite aus h0 = 0
  if es then
    -- Huellparabel y = h0 + R/2 - x^2/(2R); Brennpunkt ist der Abwurfpunkt
    local xe = R*sqrt(1 + 2*h0/R)
    local pts = {}
    for i = 0, 200 do local x = -xe + 2*xe*i/200; if x >= 0 or xmin < 0 then
      pts[#pts+1] = W(x, h0 + R/2 - x*x/(2*R)) end end
    H.path(sty("conic envelope", es), pts)
    xmax = math.max(xmax, xe); if xmin < 0 then xmin = -xe end
  end
  if bool(m.ground, true) then H.line(sty("conic ground", H.showopt(m.ground) or ""), W(xmin - 0.05*R, 0), W(xmax + 0.05*R, 0)) end
  if h0 > 0 then H.line("conic auxiliary", W(0, 0), W(0, h0)) end
  local dirY = h0 + R/2                          -- gemeinsame Leitlinie aller Bahnen
  if m.directrix and bool(m.directrix, true) then
    H.line(sty("conic directrix", H.showopt(m.directrix)), W(xmin, dirY), W(xmax, dirY)) end
  if m.foci and bool(m.foci, true) then
    circle(sty("conic auxiliary", H.showopt(m.foci)), W(0, h0), u*R/2) end
  for i, t in ipairs(T) do
    local pts = {}
    for k = 0, 100 do local s = t.te*k/100; pts[#pts+1] = W(t.vx*s, h0 + t.vy*s - g*s*s/2) end
    H.path(st, pts)
    local ta = t.vy/g
    local apex = W(t.vx*ta, h0 + t.vy^2/(2*g))
    if m.apex and bool(m.apex, true) and ta > 0 then H.dot2("conic vertex", apex) end
    local F = W(t.vx*ta, h0 + (t.vy^2 - t.vx^2)/(2*g))
    if (m.focus and bool(m.focus, true)) or (m.foci and bool(m.foci, true)) then H.dot2("conic focus", F) end
    local dt = num(m["time marks"], nil)
    if dt and dt > 0 then
      for k = 0, math.floor(t.te/dt + 1e-9) do local s = k*dt; H.dot2("conic planet step", W(t.vx*s, h0 + t.vy*s - g*s*s/2)) end end
    if m.velocity and bool(m.velocity, true) then
      local q = num(m["velocity scale"], 1.2/v)
      arrow("conic velocity", W(0, h0), { q*t.vx, q*t.vy }) end
    H.coord(name .. "-A" .. i, apex); H.coord(name .. "-E" .. i, W(t.vx*t.te, 0)); H.coord(name .. "-F" .. i, F)
    H.setvalue(name, "range " .. i, fmt(t.vx*t.te)); H.setvalue(name, "height " .. i, fmt(h0 + (ta > 0 and t.vy^2/(2*g) or 0)))
    H.setvalue(name, "time " .. i, fmt(t.te)); H.setvalue(name, "speed " .. i, fmt(sqrt(t.vx^2 + (t.vy - g*t.te)^2)))
    if abs(t.vx) > 1e-9 then
      -- registrieren: Scheitel, nach unten offen, p = vx^2/g
      H.register(#T == 1 and name or name .. "-" .. i, H.conic.new("parabola", apex[1], apex[2], -pi/2, nil, nil, u*t.vx^2/g)) end
  end
  H.coord(name .. "-O", W(0, h0)); H.dot2("conic point", W(0, h0))
  H.setvalue(name, "R", fmt(R))
end

------------------------------------------------------------------ Newtons Kanone
-- \conicCannon[radius=, height=, speeds={..}]: Geschwindigkeiten in Einheiten der Kreisbahn
function C.cmds.cannon(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "cannon")
  local R, h = num(m.radius, 1.2), num(m.height, 0.3)
  local r0 = R + h
  local M = H.point(m.center) or { 0, 0 }
  local lim = num(m.limit, 3.2*R)
  local sp = H.numlist(m.speeds); if #sp == 0 then sp = { 0.6, 0.8, 0.92, 1, 1.15, "sqrt(2)", 1.6 }; sp[6] = sqrt(2) end
  local st = H.passthrough(O, { name=1, radius=1, height=1, center=1, limit=1, speeds=1, colors=1, planet=1, mountain=1, labels=1 })
  local cols = H.labels(m.colors, { "red!75!black", "orange!85!black", "yellow!60!black", "green!50!black", "coniccolor", "blue!70!black", "violet!80!black" })
  for i, s in ipairs(sp) do
    -- Start im hoechsten Punkt, waagerecht nach rechts; mu = 1
    local L = r0*s                                  -- Drehimpuls / sqrt(mu r0) ...
    local p = r0*s*s
    local e = abs(s*s - 1)
    local start = s >= 1 and 0 or pi                -- Start im Peri- bzw. Apozentrum
    local pts, kind = {}, "orbit"
    local rmin = p/(1 + e)
    for k = 0, 1440 do
      local nu = start + 2*pi*k/1440
      local den = 1 + e*cos(nu)
      if den <= 1e-9 then kind = "escape"; break end
      local r = p/den
      if r > lim then kind = "escape"; if e < 1 - 1e-9 then pts[#pts+1] = false end
        if e >= 1 - 1e-9 then break end
      else
        if r < R then
          pts[#pts+1] = { M[1] + R*sin(nu - start), M[2] + R*cos(nu - start) }
          kind = "impact"; break end
        pts[#pts+1] = { M[1] + r*sin(nu - start), M[2] + r*cos(nu - start) }
      end
    end
    local sy = sty("conic trajectory,draw=" .. (cols[(i-1) % #cols + 1]), st)
    for _, r in ipairs(H.curves.runs(pts)) do H.path(sy, r) end
    if kind == "impact" then H.dot2("conic impact", pts[#pts]); H.coord(name .. "-" .. i, pts[#pts]) end
    local T = { impact = { "impact", "Einschlag" }, escape = { "escape", "entkommt" }, orbit = { "orbit", "Umlauf" } }
    if kind == "escape" and e < 1 - 1e-9 then kind = "orbit" end
    H.setvalue(name, "type " .. i, T[kind][1]); H.setvalue(name, "typ " .. i, T[kind][2]); H.setvalue(name, "e " .. i, fmt(e))
  end
  circle(sty("conic planet body", H.showopt(m.planet) or ""), M, R)
  if bool(m.mountain, true) then
    local w = 0.55*h + 0.05
    H.path("conic mountain", { { M[1]-w, M[2] + sqrt(R*R - w*w) }, { M[1]-0.12*w, M[2]+r0-0.02 }, { M[1]+0.12*w, M[2]+r0-0.02 }, { M[1]+w, M[2] + sqrt(R*R - w*w) } }, true)
  end
  H.coord(name .. "-M", M); H.coord(name .. "-O", { M[1], M[2] + r0 })
end

------------------------------------------------------------------ Reflexion
-- \conicRays[source=F1|(x,y), angles={w1,w2}, n=, parallel=<Winkel>, width=, bounces=, ...]{K1,K2,..}
-- mehrere Spiegel: der Reihe nach je eine Reflexion
function C.cmds.rays(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "rays")
  local mir = {}
  local arg = trim(spec.args[1])
  if arg:find("=") then mir[1] = H.getconic(arg)
  else for _, s in ipairs(H.split_list(arg)) do mir[#mir+1] = H.getconic(s) end end
  if #mir == 0 then return end
  for _, E in ipairs(mir) do if not E.K then H.warn(name .. ": Spiegel ist entartet"); return end end
  local K = mir[1].K
  local bounces = math.floor(num(m.bounces, #mir))
  local box = H.clipbox(m.clip)
  local scale = select(2, H.extent(K))
  local tail = num(m.length, scale)
  local n = math.floor(num(m.n, 9))
  -- Startstrahlen
  local start = {}
  local foci = K.kind == "parabola" and { K:toworld(K.p/2, 0) } or { K:toworld(-K.c, 0), K:toworld(K.c, 0) }
  local ang = H.numlist(m.angles)
  local src
  if m.parallel then
    local w = rad(num(m.parallel, 0))
    local d = { cos(w), sin(w) }
    local wd = H.numlist(m.width)
    local w1, w2 = wd[1] or -scale/2, wd[2] or -(wd[1] or -scale/2)
    local P = H.point(m.start) or { K.cx, K.cy }
    local back = m.start and 0 or 1.5*scale
    for i = 0, n-1 do
      local s = n == 1 and (w1+w2)/2 or w1 + (w2-w1)*i/(n-1)
      start[#start+1] = { { P[1] - d[2]*s - back*d[1], P[2] + d[1]*s - back*d[2] }, d }
    end
  else
    local s = m.source and trim(m.source) or "F1"
    local f = tonumber(s:match("^F(%d)$"))
    src = f and foci[f] or (not f and H.point(s)) or foci[1]
    if m.towards then
      -- Strahlen, die auf den Punkt towards zielen (Hyperbel: aussen auf F2)
      local tw = trim(m.towards)
      local q = foci[tonumber(tw:match("^F(%d)$") or 0)] or H.point(tw)
      local far = num(m.distance, 2*scale)
      for i = 0, n-1 do
        local w1, w2 = ang[1] or 0, ang[2] or 360*(n-1)/n
        local w = rad(n == 1 and w1 or w1 + (w2-w1)*i/(n-1))
        start[#start+1] = { { q[1] + far*cos(w), q[2] + far*sin(w) }, { -cos(w), -sin(w) } }
      end
      src = nil
    elseif m.angle then
      for _, w in ipairs(H.numlist(m.angle)) do start[#start+1] = { src, { cos(rad(w)), sin(rad(w)) } } end
    else
      local w1, w2 = ang[1] or 0, ang[2] or 360*(n-1)/n
      for i = 0, n-1 do
        local w = rad(n == 1 and w1 or w1 + (w2-w1)*i/(n-1))
        start[#start+1] = { src, { cos(w), sin(w) } }
      end
    end
  end
  -- erster Treffer s > eps auf dem gezeichneten Teil des Spiegels
  local function hit(E, P, d)
    local Q, k = E.Q, E.K
    local p, dd = { P[1], P[2], 1 }, { d[1], d[2], 0 }
    local r = H.polyroots({ H.dot(p, H.matvec(Q, p)), 2*H.dot(p, H.matvec(Q, dd)), H.dot(dd, H.matvec(Q, dd)) })
    local best
    for _, s in ipairs(r or {}) do
      if s[1] ~= huge and s[1] > 1e-6*scale and s[1] < (best or huge) then
        local X = { P[1] + s[1]*d[1], P[2] + s[1]*d[2] }
        local ok = true
        local t = k:param_of(X[1], X[2])
        if k.kind == "hyperbola" then
          local x = k:tolocal(X[1], X[2])
          if E.br == "right" and x < 0 or E.br == "left" and x > 0 then ok = false end
          if x < 0 then t = t - 180 end
        end
        if ok and E.tr[1] then
          if k.kind == "ellipse" then ok = (t - E.tr[1]) % 360 <= E.tr[2] - E.tr[1] + 1e-6
          else ok = t >= E.tr[1] - 1e-6 and t <= E.tr[2] + 1e-6 end
        end
        if ok then best = s[1] end
      end
    end
    return best
  end
  local st = sty("conic ray", H.passthrough(O, { name=1, source=1, angles=1, angle=1, n=1, parallel=1, width=1, bounces=1,
    clip=1, length=1, start=1, travel=1, wavefront=1, virtual=1, arrows=1, caustic=1, points=1, towards=1, distance=1,
    ["virtual length"]=1, ["last style"]=1 }))
  local travel = num(m.travel, nil)
  local front, hits = {}, 0
  local first
  for ri, sd in ipairs(start) do
    local P, d = sd[1], sd[2]
    local path, L, stopped = { P }, 0, false
    local bnc = 0
    while bnc < bounces do
      local E = mir[#mir > 1 and (bnc % #mir) + 1 or 1]
      local s = hit(E, P, d)
      if not s then break end
      if travel and L + s >= travel then
        path[#path+1] = { P[1] + (travel-L)*d[1], P[2] + (travel-L)*d[2] }; stopped = true; break end
      L = L + s
      local X = { P[1] + s*d[1], P[2] + s*d[2] }
      local g = H.matvec(E.Q, { X[1], X[2], 1 })
      local gn = sqrt(g[1]^2 + g[2]^2); local nx, ny = g[1]/gn, g[2]/gn
      local q = 2*(d[1]*nx + d[2]*ny)
      d = { d[1] - q*nx, d[2] - q*ny }
      path[#path+1] = X; P = X; bnc = bnc + 1; hits = hits + 1
      if ri == 1 then H.coord(name .. "-" .. bnc, X) end
      if m.points and bool(m.points, true) then H.dot2("conic touch point", X) end
      if m.virtual and bnc == bounces then
        local vl = num(m["virtual length"], tail)
        H.line("conic virtual ray", X, { X[1] - vl*d[1], X[2] - vl*d[2] })
      end
    end
    if not stopped then
      local r = travel and math.max(0, travel - L) or tail
      if #mir == 1 and bnc < bounces or r > 0 then path[#path+1] = { P[1] + r*d[1], P[2] + r*d[2] } end
    end
    front[#front+1] = path[#path]
    if #path >= 2 then
      first = first or path
      for _, r in ipairs(box and H.curves.clip_box(path, box) or { path }) do
        if m.arrows and bool(m.arrows, true) then
          for i = 1, #r - 1 do H.line(st .. ",conic ray arrow", r[i], r[i+1]) end
        else H.path(st, r) end
      end
    end
  end
  if m.wavefront and #front > 1 then
    H.path(sty("conic wavefront", H.showopt(m.wavefront) or ""), front, not (ang[1] or m.parallel)) end
  -- Einhuellende der Sehnen: konfokaler Kegelschnitt
  local cs = H.showopt(m.caustic)
  if cs and first and K.kind == "ellipse" then
    local x1, y1 = K:tolocal(first[1][1], first[1][2]); local x2, y2 = K:tolocal(first[2][1], first[2][2])
    local l = H.joinline({ x1, y1 }, { x2, y2 })
    local lam = l[1]^2*K.a^2 + l[2]^2*K.b^2 - l[3]^2
    local a2, b2 = K.a^2 - lam, K.b^2 - lam
    local kc
    if b2 > 1e-9 then kc = H.conic.new("ellipse", K.cx, K.cy, K.ang, sqrt(a2), sqrt(b2))
    elseif b2 < -1e-9 and a2 > 1e-9 then kc = H.conic.new("hyperbola", K.cx, K.cy, K.ang, sqrt(a2), sqrt(-b2)) end
    if kc then
      if kc.kind == "hyperbola" then
        -- nur bis zur Ellipse zeichnen
        local x = K.a*sqrt(a2)/K.c; local t = deg(math.acos(math.min(1, sqrt(a2)/x)))
        H.drawentry(sty("conic caustic", cs), { K = kc, Q = kc:matrix(), tr = { -t, t } })
      else H.drawentry(sty("conic caustic", cs), { K = kc, Q = kc:matrix(), tr = {} }) end
      H.setconic(name .. "-caustic", kc)
    end
  end
  if src and not m.parallel then H.dot2("conic source", src); H.coord(name .. "-S", src) end
  H.setvalue(name, "hits", hits)
end
end
