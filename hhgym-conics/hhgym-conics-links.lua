-- hhgym-conics-links.lua -- Verbindung zu hhgym-curves, hhgym-sphere und den Planetenbahnen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local sqrt, abs, pi, rad, deg = math.sqrt, math.abs, math.pi, math.rad, math.deg
local sin, cos = math.sin, math.cos
return function(C, H)
C.loadlib("algebra")
local fmt, trim, bool, sty, num = H.fmt, H.trim, H.bool, H.sty, H.num
local function g(x) return string.format("(%.10g)", x) end

-- \conicToCurve[branch=, t range=]{Kurvenname}{K}: \curveDefine von hhgym-curves
function C.cmds.tocurve(spec)
  local m = H.parse(spec.opts).map
  local E = H.getconic(spec.args[2]); if not E then return end
  if not E.K then H.warn("conicToCurve: Kegelschnitt ist entartet"); return end
  local K = E.K
  local r = H.numlist(m["t range"])
  if #r < 2 then r = E.tr end
  local X, Y, t1, t2
  if K.kind == "ellipse" then X, Y, t1, t2 = g(K.a) .. "*cos(t)", g(K.b) .. "*sin(t)", 0, 360
  elseif K.kind == "hyperbola" then
    local left = (m.branch and trim(m.branch) or E.br) == "left"
    X, Y, t1, t2 = (left and "-" or "") .. g(K.a) .. "/cos(t)", (left and "-" or "") .. g(K.b) .. "*tan(t)", -65, 65
  else X, Y, t1, t2 = "t*t/" .. g(2*K.p), "t", -2.5*K.p, 2.5*K.p end
  t1, t2 = r[1] or t1, r[2] or t2
  H.emit("\\cq@later{\\curveDefine{" .. trim(spec.args[1]) .. "}{x={" .. g(K.cx) .. "+" .. g(K.ca) .. "*(" .. X .. ")-" .. g(K.sa) .. "*(" .. Y .. ")}, y={"
    .. g(K.cy) .. "+" .. g(K.sa) .. "*(" .. X .. ")+" .. g(K.ca) .. "*(" .. Y .. ")}, domain=" .. string.format("%.8g:%.8g", t1, t2) .. "}}")
end

-- \conicSpherical[a=, b=, center={lon,lat}, rotate=, foci, name=]: sphaerische Ellipse
-- mit den Halbachsen a, b (Grad) in einer sphscene von hhgym-sphere
function C.cmds.sphereconic(spec)
  local O = H.parse(spec.opts); local m = O.map
  local name = trim(m.name or "kegel")
  local a, b = num(m.a, 40), num(m.b, 25)
  local w = num(m.rotate, 0)
  if b > a then a, b = b, a; w = w + 90 end
  if a >= 90 then H.warn(name .. ": Halbachsen muessen kleiner als 90 Grad sein"); return end
  local ct = H.numlist(m.center)
  local lo, la = rad(ct[1] or 0), rad(ct[2] or 0)
  -- Zweibein im Mittelpunkt: Osten, Norden; a-Achse um w gegen Osten gedreht
  local M = { cos(la)*cos(lo), cos(la)*sin(lo), sin(la) }
  local E, N = { -sin(lo), cos(lo), 0 }, { -sin(la)*cos(lo), -sin(la)*sin(lo), cos(la) }
  local U = H.add(H.mul(E, cos(rad(w))), H.mul(N, sin(rad(w))))
  local V = H.add(H.mul(E, -sin(rad(w))), H.mul(N, cos(rad(w))))
  local function ll(p) return string.format("%.5f,%.5f", deg(math.atan(p[2], p[1])), deg(math.asin(math.max(-1, math.min(1, p[3]/H.norm(p)))))) end
  local function P(t, s)
    local v = H.add(M, H.add(H.mul(U, math.tan(rad(a))*cos(t)), H.mul(V, math.tan(rad(b))*sin(t))))
    return H.mul(v, s or 1)
  end
  local n = math.floor(num(m.n, 72))
  local st = H.passthrough(O, { name=1, a=1, b=1, center=1, rotate=1, foci=1, n=1, antipodal=1, ["string at"]=1 })
  local function curve(s, pre)
    local list = {}
    for i = 1, n do
      list[i] = pre .. i
      H.emit("\\sphPoint{" .. pre .. i .. "}{" .. ll(P(2*pi*i/n, s)) .. "}")
    end
    list[n+1] = pre .. 1
    H.emit("\\sphPolyline[" .. sty("conic curve", st) .. "]{" .. table.concat(list, ",") .. "}")
  end
  curve(1, name .. "-k")
  if m.antipodal and bool(m.antipodal, true) then curve(-1, name .. "-g") end
  -- Brennpunkte: cos a = cos b cos c
  local c = math.acos(math.min(1, cos(rad(a))/cos(rad(b))))
  for i, s in ipairs({ -1, 1 }) do
    H.emit("\\sphPoint{" .. name .. "-F" .. i .. "}{" .. ll(H.add(H.mul(M, cos(c)), H.mul(U, s*sin(c)))) .. "}") end
  H.emit("\\sphPoint{" .. name .. "-M}{" .. ll(M) .. "}")
  if m.foci and bool(m.foci, true) then H.emit("\\sphDot[" .. sty("conic focus", H.showopt(m.foci)) .. "]{" .. name .. "-F1," .. name .. "-F2}") end
  if m["string at"] then
    local p = P(rad(num(m["string at"], 60)))
    H.emit("\\sphPoint{" .. name .. "-P}{" .. ll(p) .. "}")
    for i = 1, 2 do H.emit("\\sphArc[conic string]{" .. name .. "-F" .. i .. "}{" .. name .. "-P}") end
    H.emit("\\sphDot[conic point]{" .. name .. "-P}")
  end
  H.setvalue(name, "c", fmt(deg(c))); H.setvalue(name, "sum", fmt(2*a))
end

-- \conicPlanetOrbits[date=, unit=, labels, apsides]{mercury,venus,..}: Keplerellipsen der
-- Planeten in ihren Bahnebenen (Blick von Norden), Elemente aus hhgym-astro-calc-astro
local names = { mercury = "Merkur", venus = "Venus", earth = "Erde", mars = "Mars", jupiter = "Jupiter", saturn = "Saturn",
  uranus = "Uranus", neptune = "Neptun", pluto = "Pluto", ceres = "Ceres", vesta = "Vesta", halley = "Halley" }
function C.cmds.planets(spec)
  local A = require("hhgym-astro-calc-astro")
  local O = H.parse(spec.opts); local m = O.map
  local u = num(m.unit, 1)
  local jd = A.parsejd(trim(m.date or "2027-01-01"), trim(m.time or "0:00"))
  if type(jd) ~= "number" then H.warn("\\conicPlanetOrbits: Datum nicht lesbar"); return end
  local st = H.passthrough(O, { unit=1, date=1, time=1, labels=1, apsides=1, axis=1, positions=1, radius=1, sectors=1, ["sector days"]=1 })
  local Or = require("hhgym-astro-calc-orbits")
  for _, k in ipairs(H.split_list(spec.args[1])) do
    local ok, el = pcall(A.elements, k, jd)
    if not ok or not el then H.warn("\\conicPlanetOrbits: Koerper '" .. k .. "' unbekannt")
    else
      local e, a, w = el.e, u*el.a, rad(el.w or (el.om + el.O))
      if e < 1 then
        local K = H.conic.new("ellipse", -a*e*cos(w), -a*e*sin(w), w, a, a*sqrt(1 - e*e))
        H.register(k, K); H.setconic(k, K)
        local peri, apo = K:toworld(a, 0), K:toworld(-a, 0)
        -- Ort aus der Ekliptiklaenge des heliozentrischen Orts
        local x, y, z = A.helio(k, jd)
        local r = u*sqrt(x*x + y*y + z*z)
        local cn = math.max(-1, math.min(1, (a*(1 - e*e)/r - 1)/math.max(e, 1e-12)))
        local lon = math.atan(y, x)
        local nu = math.acos(cn)
        if sin(lon - w) < 0 then nu = -nu end
        local function pos(v) local q = a*(1 - e*e)/(1 + e*cos(v)); return { q*cos(v + w), q*sin(v + w) } end
        local sd = num(m["sector days"], nil)
        if sd then                               -- ueberstrichene Flaeche der naechsten sd Tage
          local o = Or.orbit{ a = el.a, e = e, mu = (2*pi)^2/365.256363^2 }
          local t0 = Or.t_of_nu(o, nu); local v2 = Or.nu_of_t(o, t0 + sd)
          while v2 < nu do v2 = v2 + 2*pi end
          local L = { { 0, 0 } }
          for i = 0, 60 do L[#L+1] = pos(nu + (v2 - nu)*i/60) end
          H.path("planet sector", L, true)
        end
        H.path(sty("planet orbit", st), H.curves.sample(K:fn(), 0, 360, 240), true)
        if m.axis and bool(m.axis, true) then H.line("conic axis", peri, apo) end
        if m.apsides and bool(m.apsides, true) then H.dot2("planet apsis", peri); H.dot2("planet apsis", apo) end
        local P = pos(nu)
        H.coord(k, P); H.coord(k .. "-peri", peri); H.coord(k .. "-apo", apo)
        if bool(m.positions, true) then
          local lab
          if m.labels and bool(m.labels, true) then lab = C.lang == "de" and names[k] or k:sub(1,1):upper() .. k:sub(2) end
          H.dot2("planet " .. "body", P, lab, "above right", k)
        end
        H.setvalue(k, "r", fmt(r/u)); H.setvalue(k, "nu", fmt(deg(nu) % 360)); H.setvalue(k, "aAU", fmt(el.a))
        H.setvalue(k, "perihelion", fmt(el.a*(1-e))); H.setvalue(k, "aphelion", fmt(el.a*(1+e)))
      end
    end
  end
  H.dot2("planet sun", { 0, 0 }); H.coord("sun", { 0, 0 })
end
end
