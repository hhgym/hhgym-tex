-- hhgym-base-view.lua -- gemeinsame 3D-Ansicht der hhgym-tex-Pakete
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Blickrichtung aus Azimut az und Hoehe el (Grad):
--   v = zum Betrachter, r = rechts auf dem Bild, u = oben auf dem Bild
--   (v, r, u als Listen {x, y, z}; az = 0, el = 0: Blick aus Richtung +x)
--
--   local View = require('hhgym-base-view')
--   local V = View.new{az = 30, el = 20, scale = 1, central = false, distance = 5}
--   V.proj(p)      -> X, Y (Bild, mal scale; zentral: Augpunkt distance * v)
--   V.depth(p)     -> Tiefe (groesser = naeher am Betrachter)
--   V.matrix()     -> r, u, v als 9 Zahlen (Zeilen), z. B. fuer TikZ x/y/z-Vektoren
--   View.frame(az, el)          -> v, r, u
--   View.tdplot(theta, phi)     -> az, el zu tikz-3dplot \tdplotsetmaincoords{theta}{phi}
--   View.texmatrix(az, el), View.textdplot(theta, phi)  dasselbe als Text fuer TeX
--   View.angles(s, az0, el0)    -> az, el aus "{az}{el}", "az,el" oder "{az,el}"
--                                  (Ausdruecke erlaubt; nil/leer -> az0, el0)
--   View.luadraw(az, el[, central, distance])
--                               -> viewdir fuer luadraw (graph3d:new{viewdir = ...})
local View = {}
local sin, cos, rad = math.sin, math.cos, math.pi / 180

local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end

function View.frame(az, el)
  local ca, sa, ce, se = cos(az * rad), sin(az * rad), cos(el * rad), sin(el * rad)
  local v = { ce * ca, ce * sa, se }
  local r = { -sa, ca, 0 }
  local u = { -se * ca, -se * sa, ce }      -- = v x r
  return v, r, u
end

-- tikz-3dplot: Drehung theta um die x-Achse, phi um die z-Achse
function View.tdplot(theta, phi) return phi - 90, 90 - theta end

function View.new(o)
  o = o or {}
  local V = { az = tonumber(o.az) or 0, el = tonumber(o.el) or 90 }
  V.v, V.r, V.u = View.frame(V.az, V.el)
  V.scale = tonumber(o.scale) or 1
  V.central = o.central and true or false
  V.distance = tonumber(o.distance) or 5
  local v, r, u, k0 = V.v, V.r, V.u, V.scale
  if V.central then
    local d = V.distance
    function V.proj(p)
      local k = k0 * d / (d - dot(p, v))
      return k * dot(p, r), k * dot(p, u)
    end
  else
    function V.proj(p) return k0 * dot(p, r), k0 * dot(p, u) end
  end
  function V.depth(p) return dot(p, v) end
  function V.matrix() return r[1], r[2], r[3], u[1], u[2], u[3], v[1], v[2], v[3] end
  return V
end

-- fuer TeX (\hhgym@luacall): Zeilen r, u, v als "9 Zahlen, durch Kommas getrennt"
function View.texmatrix(az, el)
  local v, r, u = View.frame(az, el)
  local t = {}
  for _, w in ipairs({ r, u, v }) do
    for i = 1, 3 do t[#t + 1] = string.format("%.10f", w[i]) end
  end
  return table.concat(t, ",")
end
-- Ansicht als Text lesen: "{az}{el}" (wie view={az}{el} in TikZ-Schluesseln),
-- "az,el" oder "{az,el}"; Zahlen oder Ausdruecke in Grad.
function View.angles(s, az0, el0)
  if s == nil or s == true then return az0, el0 end
  local K = require('hhgym-base')
  s = K.stripbraces(tostring(s))
  if s == "" then return az0, el0 end
  local a, b = s:match("^(%b{})%s*(%b{})$")
  local parts
  if a then parts = { a:sub(2, -2), b:sub(2, -2) }
  else parts = K.splittop(s, ",") end
  local env = K.mathenv('deg')
  local az = K.eval(parts[1] or "", env)
  local el = K.eval(parts[2] or "", env)
  return az or az0, el or el0
end

-- Uebergabe an luadraw: viewdir = {theta, phi} mit theta = az, phi = 90 - el
-- (luadraw misst phi von der z-Achse aus).
function View.luadraw(az, el, central, distance)
  if central then return { "central", az, 90 - el, distance or 15 } end
  return { az, 90 - el }
end

function View.textdplot(theta, phi) return View.texmatrix(View.tdplot(theta, phi)) end

return View
