-- hhgym-geo-proj.lua -- Kartennetzentwuerfe erklaert: Steckbriefe, Formeln,
-- Konstruktionsskizzen und Verzerrungen (Tissot) fuer hhgym-geo.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Wird von hhgym-geo.lua geladen: return function(G, I, OPS).

return function(G, I, OPS)
local pi, sin, cos, tan, asin, acos, atan, sqrt, abs, log, floor =
  math.pi, math.sin, math.cos, math.tan, math.asin, math.acos, math.atan, math.sqrt,
  math.abs, math.log, math.floor
local rad, deg = math.rad, math.deg
local fmt = string.format
local P, ALIAS = G.P, G.ALIAS

---------------------------------------------------------------------------
-- Steckbriefe
---------------------------------------------------------------------------
-- class: cylindrical, pseudocylindrical, conic, pseudoconic, azimuthal,
--        modified azimuthal, interrupted, polyhedral
-- prop:  conformal, equal-area, equidistant, compromise, gnomonic, perspective
-- surf:  Bildflaeche der Skizze; persp: Projektionszentrum (center, antipode,
--        parallel, equator, eye) oder nil (mathematisch definiert)
local INFO = {}
local function def(name, t) INFO[name] = t end
def('plate carree', {de = 'Plattkarte', en = 'Plate carrée', class = 'cylindrical',
  prop = {'equidistant'}, who = 'Marinus von Tyros', year = 'um 100',
  x = [[x = \lambda]], y = [[y = \varphi]], surf = 'cylinder',
  note = {de = 'längentreu entlang der Meridiane und des Äquators',
          en = 'true scale along the meridians and the equator'}})
def('equirectangular', {de = 'Abstandstreue Zylinderprojektion', en = 'Equirectangular',
  class = 'cylindrical', prop = {'equidistant'}, who = 'Marinus von Tyros', year = 'um 100',
  x = [[x = \lambda\cos\varphi_1]], y = [[y = \varphi]], surf = 'cylinder', secant = true,
  note = {de = [[längentreu entlang der Meridiane und der Breitenkreise $\pm\varphi_1$]],
          en = [[true scale along the meridians and the parallels $\pm\varphi_1$]]}})
def('mercator', {de = 'Mercator', en = 'Mercator', class = 'cylindrical', prop = {'conformal'},
  who = 'Gerhard Mercator', year = '1569',
  x = [[x = \lambda]], y = [[y = \ln\tan\Bigl(\dfrac{\pi}{4}+\dfrac{\varphi}{2}\Bigr)]], surf = 'cylinder',
  note = {de = 'Loxodromen sind Geraden; die Pole liegen im Unendlichen',
          en = 'rhumb lines are straight; the poles lie at infinity'}})
def('miller', {de = 'Miller', en = 'Miller', class = 'cylindrical', prop = {'compromise'},
  who = 'Osborn Maitland Miller', year = '1942', x = [[x = \lambda]],
  y = [[y = \tfrac54\ln\tan\Bigl(\dfrac{\pi}{4}+\dfrac{2\varphi}{5}\Bigr)]], surf = 'cylinder',
  note = {de = 'abgeschwächte Mercator-Karte, die Pole sind darstellbar',
          en = 'a moderated Mercator, the poles can be shown'}})
def('lambert', {de = 'Lamberts flächentreue Zylinderprojektion', en = 'Lambert cylindrical equal-area',
  class = 'cylindrical', prop = {'equal-area'}, who = 'Johann Heinrich Lambert', year = '1772',
  x = [[x = \lambda\cos\varphi_1]], y = [[y = \dfrac{\sin\varphi}{\cos\varphi_1}]], surf = 'cylinder',
  persp = 'axis', note = {de = [[Projektion senkrecht auf die Erdachse; mit $\varphi_1=45^\circ$ Gall-Peters, mit $30^\circ$ Behrmann]],
    en = [[projection perpendicular onto the axis; $\varphi_1=45^\circ$ gives Gall-Peters, $30^\circ$ Behrmann]]}})
INFO['gall peters'] = setmetatable({de = 'Gall-Peters', en = 'Gall-Peters', who = 'James Gall, Arno Peters',
  year = '1855/1967', secant = true}, {__index = INFO.lambert})
INFO.behrmann = setmetatable({de = 'Behrmann', en = 'Behrmann', who = 'Walter Behrmann', year = '1910',
  secant = true}, {__index = INFO.lambert})
INFO['cylindrical equal area'] = INFO.lambert
def('central cylindrical', {de = 'Zentralzylinderprojektion', en = 'Central cylindrical',
  class = 'cylindrical', prop = {'perspective'}, who = '', year = '',
  x = [[x = \lambda]], y = [[y = \tan\varphi]], surf = 'cylinder', persp = 'center',
  note = {de = 'Projektion aus dem Erdmittelpunkt; stark verzerrt, Pole im Unendlichen',
          en = 'projection from the centre of the Earth; strongly distorted, poles at infinity'}})
def('gall stereographic', {de = 'Galls stereographische Zylinderprojektion', en = 'Gall stereographic',
  class = 'cylindrical', prop = {'compromise', 'perspective'}, who = 'James Gall', year = '1855',
  x = [[x = \dfrac{\lambda}{\sqrt2}]], y = [[y = \Bigl(1+\dfrac{\sqrt2}{2}\Bigr)\tan\dfrac{\varphi}{2}]],
  surf = 'cylinder', persp = 'equator', secant = true, p1 = 45,
  note = {de = [[Projektion aus dem Gegenpunkt am Äquator auf einen Zylinder, der die Kugel bei $\pm45^\circ$ schneidet]],
          en = [[projection from the antipodal point on the equator onto a cylinder cutting the sphere at $\pm45^\circ$]]}})
def('sinusoidal', {de = 'Sinusoidal (Sanson-Flamsteed)', en = 'Sinusoidal (Sanson-Flamsteed)',
  class = 'pseudocylindrical', prop = {'equal-area'}, who = 'Nicolas Sanson, John Flamsteed', year = '1650',
  x = [[x = \lambda\cos\varphi]], y = [[y = \varphi]],
  note = {de = 'Breitenkreise längentreu, Mittelmeridian längentreu',
          en = 'parallels and central meridian at true scale'}})
def('mollweide', {de = 'Mollweide', en = 'Mollweide', class = 'pseudocylindrical', prop = {'equal-area'},
  who = 'Karl Brandan Mollweide', year = '1805',
  x = [[x = \dfrac{2\sqrt2}{\pi}\,\lambda\cos\theta]], y = [[y = \sqrt2\,\sin\theta]],
  aux = [[2\theta+\sin 2\theta = \pi\sin\varphi]],
  note = {de = 'Umriss eine Ellipse mit Achsenverhältnis $2:1$', en = 'outline an ellipse with axis ratio $2:1$'}})
def('robinson', {de = 'Robinson', en = 'Robinson', class = 'pseudocylindrical', prop = {'compromise'},
  who = 'Arthur H. Robinson', year = '1963',
  x = [[x = 0{,}8487\,X(\varphi)\,\lambda]], y = [[y = 1{,}3523\,Y(\varphi)]],
  aux = [[X,\ Y\ \text{aus einer Tabelle (alle }5^\circ\text{)}]],
  auxen = [[X,\ Y\ \text{from a table (every }5^\circ\text{)}]],
  note = {de = 'nach Augenmaß ausgewogen, ohne geschlossene Formel', en = 'balanced by eye, no closed formula'}})
def('equal earth', {de = 'Equal Earth', en = 'Equal Earth', class = 'pseudocylindrical', prop = {'equal-area'},
  who = 'Šavrič, Patterson, Jenny', year = '2018',
  x = [[x = \dfrac{2\sqrt3\,\lambda\cos\theta}{3\,(9A_4\theta^8+7A_3\theta^6+3A_2\theta^2+A_1)}]],
  y = [[y = A_1\theta+A_2\theta^3+A_3\theta^7+A_4\theta^9]],
  aux = [[\sin\theta = \tfrac{\sqrt3}{2}\sin\varphi,\quad A_1=1{,}340264,\ A_2=-0{,}081106,\ A_3=0{,}000893,\ A_4=0{,}003796]],
  note = {de = 'flächentreu mit natürlich wirkenden Kontinenten, ähnlich Robinson',
          en = 'equal-area with natural-looking continents, similar to Robinson'}})
def('eckert iv', {de = 'Eckert IV', en = 'Eckert IV', class = 'pseudocylindrical', prop = {'equal-area'},
  who = 'Max Eckert', year = '1906',
  x = [[x = \dfrac{2}{\sqrt{\pi(4+\pi)}}\,\lambda\,(1+\cos\theta)]], y = [[y = 2\sqrt{\dfrac{\pi}{4+\pi}}\,\sin\theta]],
  aux = [[\theta+\sin\theta\cos\theta+2\sin\theta = \Bigl(2+\dfrac{\pi}{2}\Bigr)\sin\varphi]],
  note = {de = 'Pole als halb so lange Linien, Ränder Halbkreise', en = 'poles as lines of half length, sides semicircles'}})
def('collignon', {de = 'Collignon', en = 'Collignon', class = 'pseudocylindrical', prop = {'equal-area'},
  who = 'Édouard Collignon', year = '1865',
  x = [[x = \dfrac{2}{\sqrt\pi}\,\lambda\sqrt{1-\sin|\varphi|}]], y = [[y = \pm\sqrt\pi\,\bigl(1-\sqrt{1-\sin|\varphi|}\bigr)]],
  note = {de = 'Umriss eine Raute', en = 'outline a rhombus'}})
def('kavrayskiy', {de = 'Kawraiski VII', en = 'Kavrayskiy VII', class = 'pseudocylindrical', prop = {'compromise'},
  who = 'Wladimir Kawraiski', year = '1939',
  x = [[x = \dfrac{3\lambda}{2\pi}\sqrt{\dfrac{\pi^2}{3}-\varphi^2}]], y = [[y = \varphi]],
  note = {de = 'Breitenkreise gleichabständig', en = 'equally spaced parallels'}})
def('aitoff', {de = 'Aitoff', en = 'Aitoff', class = 'modified azimuthal', prop = {'compromise'},
  who = 'David A. Aitoff', year = '1889',
  x = [[x = \dfrac{2\cos\varphi\sin\frac{\lambda}{2}}{\operatorname{sinc}\alpha}]], y = [[y = \dfrac{\sin\varphi}{\operatorname{sinc}\alpha}]],
  aux = [[\cos\alpha = \cos\varphi\cos\tfrac{\lambda}{2},\quad \operatorname{sinc}\alpha=\tfrac{\sin\alpha}{\alpha}]],
  note = {de = 'mittabstandstreue Azimutalprojektion der Halbkugel, waagrecht auf das Doppelte gestreckt',
          en = 'azimuthal equidistant hemisphere stretched horizontally by a factor of two'}})
def('winkel tripel', {de = 'Winkel-Tripel', en = 'Winkel tripel', class = 'modified azimuthal', prop = {'compromise'},
  who = 'Oswald Winkel', year = '1921',
  x = [[x = \tfrac12\bigl(x_{\text{Aitoff}} + \tfrac{2}{\pi}\lambda\bigr)]], y = [[y = \tfrac12\bigl(y_{\text{Aitoff}} + \varphi\bigr)]],
  note = {de = [[Mittel aus Aitoff und Plattkarte ($\cos\varphi_1=2/\pi$); kleine Gesamtverzerrung, Weltkarte von National Geographic]],
          en = [[mean of Aitoff and equirectangular ($\cos\varphi_1=2/\pi$); small overall distortion, world map of National Geographic]]}})
def('hammer', {de = 'Hammer-Aitoff', en = 'Hammer-Aitoff', class = 'modified azimuthal', prop = {'equal-area'},
  who = 'Ernst Hammer', year = '1892',
  x = [[x = \dfrac{2\sqrt2\cos\varphi\sin\frac{\lambda}{2}}{\sqrt{1+\cos\varphi\cos\frac{\lambda}{2}}}]],
  y = [[y = \dfrac{\sqrt2\sin\varphi}{\sqrt{1+\cos\varphi\cos\frac{\lambda}{2}}}]],
  note = {de = 'flächentreue Azimutalprojektion der Halbkugel, waagrecht auf das Doppelte gestreckt',
          en = 'Lambert azimuthal hemisphere stretched horizontally by a factor of two'}})
def('bonne', {de = 'Bonne', en = 'Bonne', class = 'pseudoconic', prop = {'equal-area'},
  who = 'Rigobert Bonne', year = '1752',
  x = [[x = \rho\sin E]], y = [[y = \cot\varphi_1-\rho\cos E]],
  aux = [[\rho = \cot\varphi_1+\varphi_1-\varphi,\quad E = \dfrac{\lambda\cos\varphi}{\rho}]], surf = 'cone',
  note = {de = 'Breitenkreise konzentrische Kreisbögen in wahrer Länge', en = 'parallels concentric arcs at true length'}})
def('albers', {de = 'Albers', en = 'Albers', class = 'conic', prop = {'equal-area'},
  who = 'Heinrich C. Albers', year = '1805',
  x = [[x = \rho\sin(n\lambda)]], y = [[y = \rho_0-\rho\cos(n\lambda)]],
  aux = [[n=\tfrac12(\sin\varphi_1+\sin\varphi_2),\ C=\cos^2\varphi_1+2n\sin\varphi_1,\ \rho=\tfrac1n\sqrt{C-2n\sin\varphi}]],
  surf = 'cone', secant = true, note = {de = [[Schnittkegel durch die Breitenkreise $\varphi_1$, $\varphi_2$]],
    en = [[secant cone through the parallels $\varphi_1$, $\varphi_2$]]}})
def('lambert conic', {de = 'Lamberts winkeltreue Kegelprojektion', en = 'Lambert conformal conic',
  class = 'conic', prop = {'conformal'}, who = 'Johann Heinrich Lambert', year = '1772',
  x = [[x = \rho\sin(n\lambda)]], y = [[y = \rho_0-\rho\cos(n\lambda)]],
  aux = [[n=\dfrac{\ln(\cos\varphi_1/\cos\varphi_2)}{\ln\bigl(t(\varphi_2)/t(\varphi_1)\bigr)},\ t(\varphi)=\tan\bigl(\tfrac\pi4+\tfrac\varphi2\bigr),\ \rho=\dfrac{\cos\varphi_1\,t(\varphi_1)^n}{n\,t(\varphi)^n}]],
  surf = 'cone', secant = true, note = {de = 'Standard für Luftfahrtkarten und Karten Europas',
    en = 'standard for aeronautical charts and maps of Europe'}})
def('equidistant conic', {de = 'Abstandstreue Kegelprojektion', en = 'Equidistant conic',
  class = 'conic', prop = {'equidistant'}, who = 'Ptolemäus / de l’Isle', year = 'um 150 / 1745',
  x = [[x = \rho\sin(n\lambda)]], y = [[y = \rho_0-\rho\cos(n\lambda)]],
  aux = [[n=\dfrac{\cos\varphi_1-\cos\varphi_2}{\varphi_2-\varphi_1},\quad \rho=\dfrac{\cos\varphi_1}{n}+\varphi_1-\varphi]],
  surf = 'cone', secant = true, note = {de = 'Meridiane längentreu, Breitenkreise gleichabständig',
    en = 'meridians at true scale, parallels equally spaced'}})
local AZX = [[x = r(c)\sin\alpha]]
local AZY = [[y = r(c)\cos\alpha]]
local AZAUX = [[c\text{: Winkelabstand von der Mitte},\ \alpha\text{: Azimut}]]
local AZAUXEN = [[c\text{: angular distance from the centre},\ \alpha\text{: azimuth}]]
def('orthographic', {de = 'Orthographisch (Globus)', en = 'Orthographic (globe)', class = 'azimuthal',
  prop = {'perspective'}, who = 'Hipparchos', year = [[um 150 v.\,Chr.]], x = AZX, y = AZY,
  aux = [[r(c) = \sin c,\quad ]] .. AZAUX, auxen = [[r(c) = \sin c,\quad ]] .. AZAUXEN,
  surf = 'plane', persp = 'parallel', note = {de = 'Parallelprojektion: so sieht man die Erde aus großer Entfernung',
    en = 'parallel projection: the Earth seen from far away'}})
def('stereographic', {de = 'Stereographisch', en = 'Stereographic', class = 'azimuthal',
  prop = {'conformal', 'perspective'}, who = 'Hipparchos', year = [[um 150 v.\,Chr.]], x = AZX, y = AZY,
  aux = [[r(c) = 2\tan\tfrac{c}{2},\quad ]] .. AZAUX, auxen = [[r(c) = 2\tan\tfrac{c}{2},\quad ]] .. AZAUXEN,
  surf = 'plane', persp = 'antipode', note = {de = 'Projektion aus dem Gegenpunkt; Kreise bleiben Kreise',
    en = 'projection from the antipode; circles stay circles'}})
def('gnomonic', {de = 'Gnomonisch', en = 'Gnomonic', class = 'azimuthal', prop = {'gnomonic', 'perspective'},
  who = 'Thales', year = [[um 600 v.\,Chr.]], x = AZX, y = AZY,
  aux = [[r(c) = \tan c,\quad ]] .. AZAUX, auxen = [[r(c) = \tan c,\quad ]] .. AZAUXEN,
  surf = 'plane', persp = 'center', note = {de = 'Projektion aus dem Erdmittelpunkt; Großkreise werden Geraden',
    en = 'projection from the centre; great circles become straight lines'}})
def('azimuthal equidistant', {de = 'Mittabstandstreue Azimutalprojektion', en = 'Azimuthal equidistant',
  class = 'azimuthal', prop = {'equidistant'}, who = 'al-Biruni', year = 'um 1000', x = AZX, y = AZY,
  aux = [[r(c) = c,\quad ]] .. AZAUX, auxen = [[r(c) = c,\quad ]] .. AZAUXEN,
  surf = 'plane', persp = 'roll', note = {de = 'Entfernungen und Richtungen von der Mitte aus richtig (Emblem der UNO)',
    en = 'distances and directions from the centre are true (UN emblem)'}})
def('lambert azimuthal', {de = 'Lamberts flächentreue Azimutalprojektion', en = 'Lambert azimuthal equal-area',
  class = 'azimuthal', prop = {'equal-area'}, who = 'Johann Heinrich Lambert', year = '1772', x = AZX, y = AZY,
  aux = [[r(c) = 2\sin\tfrac{c}{2},\quad ]] .. AZAUX, auxen = [[r(c) = 2\sin\tfrac{c}{2},\quad ]] .. AZAUXEN,
  surf = 'plane', persp = 'chord', note = {de = 'Sehne vom Berührpunkt zum Ort wird in die Ebene gedreht',
    en = 'the chord from the point of contact to the place is turned down into the plane'}})
def('perspective', {de = 'Allgemeine Perspektive', en = 'General vertical perspective', class = 'azimuthal',
  prop = {'perspective'}, who = '', year = '', x = AZX, y = AZY,
  aux = [[r(c) = \dfrac{(P-1)\sin c}{P-\cos c},\quad P\text{: Augabstand}]],
  auxen = [[r(c) = \dfrac{(P-1)\sin c}{P-\cos c},\quad P\text{: eye distance}]],
  surf = 'plane', persp = 'eye', note = {de = [[Blick aus endlicher Höhe, z.\,B. aus einem Satelliten]],
    en = 'view from a finite height, e.g. from a satellite'}})
INFO.globe = INFO.orthographic
def('goode', {de = 'Goode (Homolosine, unterbrochen)', en = 'Goode homolosine (interrupted)',
  class = 'interrupted', prop = {'equal-area'}, who = 'John Paul Goode', year = '1923',
  x = [[x = \lambda_k + \lambda\cos\varphi\ \text{bzw. Mollweide}]], y = [[y = \varphi\ \text{bzw.}\ y_{\text{Mollweide}} \mp 0{,}0528]],
  xen = [[x = \lambda_k + \lambda\cos\varphi\ \text{or Mollweide}]], yen = [[y = \varphi\ \text{or}\ y_{\text{Mollweide}} \mp 0{,}0528]],
  aux = [[|\varphi| \le 40^\circ44'\text{: Sinusoidal, darüber Mollweide; sechs Lappen mit eigenem Mittelmeridian }\lambda_k]],
  auxen = [[|\varphi| \le 40^\circ44'\text{: sinusoidal, above Mollweide; six lobes with their own central meridian }\lambda_k]],
  note = {de = 'Unterbrechungen in den Ozeanen halten die Kontinente unverzerrt', en = 'interruptions in the oceans keep the continents undistorted'}})
INFO['interrupted mollweide'] = setmetatable({de = 'Mollweide, unterbrochen', en = 'Interrupted Mollweide',
  class = 'interrupted'}, {__index = INFO.mollweide})
INFO['interrupted sinusoidal'] = setmetatable({de = 'Sinusoidal, unterbrochen', en = 'Interrupted sinusoidal',
  class = 'interrupted'}, {__index = INFO.sinusoidal})
def('dymaxion', {de = 'Dymaxion (Ikosaedernetz)', en = 'Dymaxion (icosahedral net)', class = 'polyhedral',
  prop = {'compromise'}, who = 'Richard Buckminster Fuller', year = '1943/1954',
  x = [[\text{jede der 20 Flächen gnomonisch:}\ \vec p\,' = \dfrac{\vec p}{\vec p\cdot\vec m_k}]],
  xen = [[\text{each of the 20 faces gnomonic:}\ \vec p\,' = \dfrac{\vec p}{\vec p\cdot\vec m_k}]],
  y = [[\text{dann in das ebene Netz abgewickelt}]], yen = [[\text{then unfolded into the flat net}]],
  surf = 'poly', persp = 'center',
  note = {de = 'Ikosaeder in Fullers Lage; Fuller benutzte eine eigene, flächennähere Abbildung je Dreieck',
    en = 'icosahedron in Fuller’s position; Fuller used his own, more equal-area mapping per triangle'}})
G.INFO = INFO

local CLASSNAME = {
  cylindrical = {de = 'zylindrisch', en = 'cylindrical'},
  pseudocylindrical = {de = 'unecht zylindrisch', en = 'pseudocylindrical'},
  conic = {de = 'Kegelentwurf', en = 'conic'},
  pseudoconic = {de = 'unechter Kegelentwurf', en = 'pseudoconic'},
  azimuthal = {de = 'azimutal', en = 'azimuthal'},
  ['modified azimuthal'] = {de = 'abgewandelt azimutal', en = 'modified azimuthal'},
  interrupted = {de = 'unterbrochen', en = 'interrupted'},
  polyhedral = {de = 'Polyederentwurf', en = 'polyhedral'}}
local PROPNAME = {
  conformal = {de = 'winkeltreu', en = 'conformal'},
  ['equal-area'] = {de = 'flächentreu', en = 'equal-area'},
  equidistant = {de = 'abstandstreu', en = 'equidistant'},
  compromise = {de = 'vermittelnd', en = 'compromise'},
  gnomonic = {de = 'Großkreise gerade', en = 'great circles straight'},
  perspective = {de = 'perspektivisch', en = 'perspective'}}
local SURFNAME = {
  cylinder = {de = 'Zylinder', en = 'cylinder'}, cone = {de = 'Kegel', en = 'cone'},
  plane = {de = 'Ebene', en = 'plane'}, poly = {de = 'Ikosaeder', en = 'icosahedron'}}

local function canon(name)
  name = (name or ''):lower():gsub('%-', ' ')
  name = I.trim(name)
  return ALIAS[name] or name
end
local function lg() local S = I.S() return (S and S.lang) or 'de' end
local function pick(t, key)
  local L = lg()
  if L == 'en' and t[key .. 'en'] then return t[key .. 'en'] end
  return t[key]
end
local function propstext(info, L)
  local r = {}
  for _, p in ipairs(info.prop or {}) do r[#r + 1] = PROPNAME[p] and PROPNAME[p][L] or p end
  return table.concat(r, ', ')
end

---------------------------------------------------------------------------
-- Verzerrung (Tissotsche Indikatrix) numerisch
---------------------------------------------------------------------------
-- h: Massstab laengs Meridian, k: laengs Breitenkreis, a, b: Halbachsen,
-- s = a b (Flaechenmassstab), omega: groesste Winkelverzerrung (Grad)
local function tissot(lon, lat)
  local d = 1e-4
  if lat > 90 - 0.01 then lat = 90 - 0.01 elseif lat < -90 + 0.01 then lat = -90 + 0.01 end
  local dd = deg(d)
  local x1, y1 = I.unitxy(lon, lat + dd)
  local x2, y2 = I.unitxy(lon, lat - dd)
  local x3, y3 = I.unitxy(lon + dd, lat)
  local x4, y4 = I.unitxy(lon - dd, lat)
  local xp, yp = (x1 - x2) / (2 * d), (y1 - y2) / (2 * d)
  local xl, yl = (x3 - x4) / (2 * d), (y3 - y4) / (2 * d)
  local cp = cos(rad(lat))
  local h = sqrt(xp * xp + yp * yp)
  local k = sqrt(xl * xl + yl * yl) / cp
  local sarea = abs(xl * yp - xp * yl) / cp
  local A = sqrt(math.max(0, h * h + k * k + 2 * sarea))
  local B = sqrt(math.max(0, h * h + k * k - 2 * sarea))
  local a, b = (A + B) / 2, (A - B) / 2
  local om = (a + b > 0) and deg(2 * asin(math.min(1, (a - b) / (a + b)))) or 0
  return {h = h, k = k, a = a, b = b, s = sarea, omega = om}
end
G.tissot = tissot
-- gewichtete Mittel ueber die Kugel (Raster 5 Grad, ohne Pol-Randzellen)
local function meandistortion()
  local S = I.S()
  local sw, so, sa = 0, 0, 0
  local ref
  -- Flaechenmassstab auf die mittlere Flaeche normieren
  local cells = {}
  for la = -87.5, 87.5, 5 do
    for lo = -177.5, 177.5, 5 do
      local ok = true
      if S.kind == 'world' and (la < S.latmin or la > S.latmax) then ok = false end
      if S.kind == 'cap' then
        local _, _, vis = I.projpoint(lo + S.lon0, la)
        if not vis then ok = false end
      end
      if ok then
        local t = tissot(lo + (S.lon0 or 0), la)
        local w = cos(rad(la))
        if t.s > 0 and t.s < 1e6 then cells[#cells + 1] = {t, w} end
      end
    end
  end
  local lsum = 0
  for _, c in ipairs(cells) do lsum = lsum + log(c[1].s) * c[2] sw = sw + c[2] end
  ref = (sw > 0) and lsum / sw or 0
  sw = 0
  for _, c in ipairs(cells) do
    so = so + c[1].omega * c[2]
    sa = sa + abs(log(c[1].s) - ref) * c[2]
    sw = sw + c[2]
  end
  if sw == 0 then return 0, 0 end
  return so / sw, (math.exp(sa / sw) - 1) * 100
end

---------------------------------------------------------------------------
-- Werte und Texte
---------------------------------------------------------------------------
local function setproj(name)
  local p = I.S()
  local lang = p and p.lang or 'de'
  I.setup({projection = name, language = lang})
  local S = I.S()
  S.lang = lang
end
-- Steckbrief als Werte <name>-<feld>
OPS.projinfo = function(o)
  local name = canon(o.proj)
  local info = INFO[name]
  if not info then I.warn('kein Steckbrief zu "' .. tostring(o.proj) .. '"') return end
  local L = lg()
  local key = o.name or name
  local function sv(f, t, raw) I.setvalue(key .. '-' .. f, t or '', raw or '') end
  sv('name', info[L] or info.de, name)
  sv('class', CLASSNAME[info.class] and CLASSNAME[info.class][L] or info.class, info.class)
  sv('property', propstext(info, L), table.concat(info.prop or {}, ','))
  sv('inventor', info.who or '', info.who or '')
  sv('year', info.year or '', info.year or '')
  sv('x', '$' .. ((L == 'en' and info.xen) or info.x or '') .. '$', '')
  sv('y', '$' .. ((L == 'en' and info.yen) or info.y or '') .. '$', '')
  local aux = (L == 'en' and info.auxen) or info.aux
  sv('aux', aux and ('$' .. aux .. '$') or '', aux and 'true' or '')
  sv('note', info.note and info.note[L] or '', '')
  sv('surface', info.surf and SURFNAME[info.surf] and SURFNAME[info.surf][L] or '---', info.surf or '')
  -- Formel als abgesetzte Formel
  local f = '\\[' .. ((L == 'en' and info.xen) or info.x or '') .. ',\\qquad ' ..
    ((L == 'en' and info.yen) or info.y or '') .. '\\]'
  if aux then f = f .. '\\[' .. aux .. '\\]' end
  sv('formula', f, '')
  if o.distortion then
    local saved = I.S()
    setproj(name)
    local om, ar = meandistortion()
    sv('mean-angle', I.numtext(om, 1) .. '$^\\circ$', fmt('%.4f', om))
    sv('mean-area', I.numtext(ar, 0) .. '\\,\\%', fmt('%.4f', ar))
  end
end
-- Uebersichtstabelle (Zeilen fuer tabular)
OPS.projtable = function(o)
  local L = lg()
  local list = I.list(o.list or '')
  if #list == 0 then
    list = {'plate carree', 'mercator', 'miller', 'lambert', 'gall peters', 'central cylindrical',
      'gall stereographic', 'sinusoidal', 'mollweide', 'robinson', 'equal earth', 'eckert iv',
      'collignon', 'kavrayskiy', 'aitoff', 'hammer', 'winkel tripel', 'bonne', 'albers',
      'lambert conic', 'equidistant conic', 'orthographic', 'stereographic', 'gnomonic',
      'azimuthal equidistant', 'lambert azimuthal', 'goode', 'dymaxion'}
  end
  local rows = {}
  local withd = I.bool(o.distortion)
  for _, nm in ipairs(list) do
    local name = canon(nm)
    local info = INFO[name]
    if info then
      local row = {'\\texttt{' .. name .. '}', info[L] or info.de,
        CLASSNAME[info.class] and CLASSNAME[info.class][L] or '', propstext(info, L),
        (info.who or '') .. ((info.year and info.year ~= '') and (' (' .. info.year .. ')') or '')}
      if withd then
        setproj(name)
        local om, ar = meandistortion()
        row[#row + 1] = I.numtext(om, 1) .. '$^\\circ$'
        row[#row + 1] = I.numtext(ar, 0) .. '\\,\\%'
      end
      rows[#rows + 1] = table.concat(row, ' & ') .. '\\\\'
    end
  end
  I.setvalue(o.name or 'projtable', table.concat(rows, ' '), tostring(#rows))
end
OPS.tissotat = function(o)
  local q = I.getpoint(o.at)
  if not q then return end
  local t = tissot(q[1], q[2])
  local nm = o.name or 'tissot'
  for _, f in ipairs({'h', 'k', 'a', 'b', 's'}) do
    I.setvalue(nm .. '-' .. f, I.numtext(t[f], 3), fmt('%.6f', t[f]))
  end
  I.setvalue(nm .. '-omega', I.numtext(t.omega, 1) .. '$^\\circ$', fmt('%.6f', t.omega))
end

---------------------------------------------------------------------------
-- Verzerrungskarte: Zellen nach Flaechen- oder Winkelverzerrung faerben
---------------------------------------------------------------------------
local PAL = {
  angle = {{1, 1, 0.85}, {1, 0.93, 0.6}, {0.99, 0.8, 0.45}, {0.98, 0.6, 0.3}, {0.92, 0.38, 0.22},
    {0.8, 0.18, 0.15}, {0.6, 0.05, 0.12}},
  area = {{0.17, 0.4, 0.68}, {0.45, 0.66, 0.84}, {0.78, 0.88, 0.94}, {0.97, 0.97, 0.97},
    {0.99, 0.83, 0.7}, {0.95, 0.56, 0.42}, {0.8, 0.25, 0.2}, {0.6, 0.05, 0.12}},
}
G.PAL = PAL
OPS.distortion = function(o)
  local S = I.S()
  local measure = o.measure or 'angle'
  local st = tonumber(o.cellstep) or 5
  local breaks, pal, labels
  if measure == 'area' then
    breaks = I.numlist(o.breaks or '0.5,0.8,0.95,1.05,1.25,2,4')
    pal = PAL.area
  else
    breaks = I.numlist(o.breaks or '1,5,10,20,30,45')
    pal = PAL.angle
  end
  if o.colors then
    pal = {}
    for _, c in ipairs(I.list(o.colors)) do pal[#pal + 1] = c end
  end
  local function colof(v)
    local i = 1
    while i <= #breaks and v >= breaks[i] do i = i + 1 end
    local c = pal[math.min(i, #pal)]
    if type(c) == 'string' then return 'fill=' .. c end
    return 'fill=' .. I.rgb(c)
  end
  -- Flaechenmassstab normieren (Kugel mit gleicher Flaeche wie die Karte)
  local norm = 1
  if measure == 'area' then
    local sw, sl = 0, 0
    for la = -87.5, 87.5, 5 do
      for lo = -177.5, 177.5, 10 do
        local t = tissot(lo + S.lon0, la)
        if t.s > 0 and t.s < 1e6 then sl = sl + log(t.s) * cos(rad(la)) sw = sw + cos(rad(la)) end
      end
    end
    if sw > 0 then norm = math.exp(sl / sw) end
    if o.normalize == 'false' then norm = 1 end
  end
  local bycol = {}
  local order = {}
  for la = -90, 90 - st + 1e-9, st do
    for lo = S.lon0 - 180, S.lon0 + 180 - st + 1e-9, st do
      local cl, cb = lo + st / 2, la + st / 2
      local ok = true
      if S.kind == 'world' and (cb < S.latmin or cb > S.latmax) then ok = false end
      if ok then
        local t = tissot(cl, cb)
        local v = (measure == 'area') and t.s / norm or t.omega
        if measure == 'scale' then v = t.a end
        local c = colof(v)
        if not bycol[c] then bycol[c] = {} order[#order + 1] = c end
        local cell = {{lo, la}, {lo + st, la}, {lo + st, la + st}, {lo, la + st}}
        table.insert(bycol[c], {cell})
      end
    end
  end
  local saved = S.step
  S.step = math.min(S.step, st / 4)
  for _, c in ipairs(order) do I.polygons(bycol[c], o.style, c .. ',draw=none') end
  S.step = saved
  -- Legende
  local leg = {}
  for i = 1, #breaks + 1 do
    local lo, hi = breaks[i - 1], breaks[i]
    local t
    local u = (measure == 'area') and '' or '$^\\circ$'
    if not lo then t = '$<$\\,' .. I.numtext(hi, (measure == 'area') and 2 or 0) .. u
    elseif not hi then t = '$\\ge$\\,' .. I.numtext(lo, (measure == 'area') and 2 or 0) .. u
    else t = I.numtext(lo, (measure == 'area') and 2 or 0) .. '--' .. I.numtext(hi, (measure == 'area') and 2 or 0) .. u end
    local c = pal[math.min(i, #pal)]
    leg[#leg + 1] = {kind = 'box', style = (type(c) == 'string') and ('fill=' .. c) or ('fill=' .. I.rgb(c)), text = t}
  end
  S.legend = {title = (measure == 'area') and ((S.lang == 'en') and 'Area scale' or 'Flächenmaßstab')
    or ((S.lang == 'en') and 'Max.\\ angular distortion' or 'Max.\\ Winkelverzerrung'), entries = leg}
end

---------------------------------------------------------------------------
-- Konstruktionsskizze
---------------------------------------------------------------------------
local View = require('hhgym-base-view')
OPS.sketch = function(o)
  local S = I.S()
  local name = canon(o.proj)
  local info = INFO[name] or {}
  local PR = P[name]
  if not PR then I.warn('Entwurf "' .. tostring(o.proj) .. '" unbekannt') return end
  local el0 = (info.surf == 'plane') and 30 or ((info.surf == 'poly') and 20 or 15)
  local az, el = View.angles(o.view, -55, el0)
  local V = View.new{az = az, el = el}
  local R = (tonumber(o.r) or 2) * I.PT
  local out = {}
  local function E(s) out[#out + 1] = s end
  local function P2(p) local x, y = V.proj(p) return x * R, y * R end
  local function pt(p) local x, y = P2(p) return fmt('(%spt,%spt)', I.num(x), I.num(y)) end
  local function vis(p) return V.depth(p) >= -1e-9 end
  local function sty(s) return s end
  -- Kurve aus 3D-Punkten, aufgeteilt in sichtbare und verdeckte Stuecke
  local function curve(pts, front, back, closed, visf)
    visf = visf or vis
    local cur, cv
    local pieces = {}
    local n = #pts
    local last = closed and n + 1 or n
    for i = 1, last do
      local p = pts[(i - 1) % n + 1]
      local v = visf(p)
      if cur and v == cv then cur[#cur + 1] = p
      else
        if cur then cur[#cur + 1] = p pieces[#pieces + 1] = {cur, cv} end
        cur, cv = {p}, v
      end
    end
    if cur and #cur > 1 then pieces[#pieces + 1] = {cur, cv} end
    for _, pc in ipairs(pieces) do
      local st = pc[2] and front or back
      if st then
        local b = {}
        for _, p in ipairs(pc[1]) do b[#b + 1] = pt(p) end
        E('\\draw[' .. st .. '] ' .. table.concat(b, ' -- ') .. ';\n')
      end
    end
  end
  local function circ(z, r, n)
    local c = {}
    n = n or 96
    for i = 0, n - 1 do
      local t = 2 * pi * i / n
      c[#c + 1] = {r * cos(t), r * sin(t), z}
    end
    return c
  end
  local function sp(lon, lat) return {I.vec(lon, lat)} end
  local raylon = tonumber(o.raylon) or (az + 40)
  local lats = I.numlist(o.lats or '')
  local L = S.lang
  -- Kugel
  E('\\begin{scope}[map sketch]\n')
  E(fmt('\\path[map sketch sphere] (0,0) circle (%spt);\n', I.num(R)))
  local function sphere_grid()
    for la = -60, 60, 30 do
      local c = {}
      for i = 0, 95 do c[#c + 1] = sp(i * 3.75, la) end
      curve(c, 'map sketch grid', 'map sketch grid, map sketch hidden', true)
    end
    for lo = 0, 165, 30 do
      local c = {}
      for i = 0, 95 do
        local t = i * 3.75
        local la = (t <= 180) and (90 - t) or (t - 270)
        local l2 = (t <= 180) and lo or lo + 180
        c[#c + 1] = sp(l2, la)
      end
      curve(c, 'map sketch grid', 'map sketch grid, map sketch hidden', true)
    end
  end
  sphere_grid()
  E(fmt('\\draw[map sketch outline] (0,0) circle (%spt);\n', I.num(R)))
  local surf = info.surf
  local unit = function(x, y, z) return {x, y, z} end
  local function dot(p, lab, pos)
    E('\\fill[map sketch point] ' .. pt(p) .. ' circle (1.3pt);\n')
    if lab and lab ~= '' then
      E('\\node[map sketch label, anchor=' .. (pos or 'south west') .. '] at ' .. pt(p) .. ' {' .. lab .. '};\n')
    end
  end
  local function ray(a, b, mid, styl)
    -- a -> mid (innen, duenn), mid -> b
    if mid then
      E('\\draw[map sketch ray inner' .. (styl or '') .. '] ' .. pt(a) .. ' -- ' .. pt(mid) .. ';\n')
      E('\\draw[map sketch ray' .. (styl or '') .. '] ' .. pt(mid) .. ' -- ' .. pt(b) .. ';\n')
    else
      E('\\draw[map sketch ray' .. (styl or '') .. '] ' .. pt(a) .. ' -- ' .. pt(b) .. ';\n')
    end
  end
  local function arrow(a, b)
    E('\\draw[map sketch map arrow] ' .. pt(a) .. ' to[bend left=25] ' .. pt(b) .. ';\n')
  end
  local lr = rad(raylon)
  local cl, sl = cos(lr), sin(lr)
  if surf == 'cylinder' then
    -- Zylinder: Radius cos(phi1), Hoehe y(phi)
    local Sx = {}
    local p1 = info.p1 or (S.p1 and S.p1 ~= 0 and S.p1) or PR.p1 or 0
    if name == 'equirectangular' and (not S.p1 or S.p1 == 0) then p1 = 0 end
    local rc = cos(rad(p1))
    I.setup({projection = name, standardparallel = p1, p1 = p1, language = L})
    local S2 = I.S()
    S2.lang = L
    local function yof(phi)
      local _, y = PR.f(0, rad(phi), S2)
      return y
    end
    if #lats == 0 then lats = {60, 30, 0, -30} end
    local lim = (name == 'mercator' or name == 'central cylindrical') and 62 or 75
    local ytop, ybot = yof(lim), yof(-lim)
    for _, la in ipairs(lats) do ytop = math.max(ytop, yof(la) + 0.05) ybot = math.min(ybot, yof(la) - 0.05) end
    ytop = math.max(ytop, 1.05) ybot = math.min(ybot, -1.05)
    local function cvis(p) return p[1] * V.v[1] + p[2] * V.v[2] >= 0 end
    -- hintere Kanten
    curve(circ(ytop, rc), nil, 'map sketch surface edge, map sketch hidden', true, cvis)
    curve(circ(ybot, rc), nil, 'map sketch surface edge, map sketch hidden', true, cvis)
    -- Flaeche (vordere Haelfte) und Umrisslinien
    local t0 = rad(az) - pi / 2
    local b = {}
    for i = 0, 48 do
      local t = t0 + pi * i / 48
      b[#b + 1] = pt({rc * cos(t), rc * sin(t), ybot})
    end
    for i = 48, 0, -1 do
      local t = t0 + pi * i / 48
      b[#b + 1] = pt({rc * cos(t), rc * sin(t), ytop})
    end
    E('\\fill[map sketch surface] ' .. table.concat(b, ' -- ') .. ' -- cycle;\n')
    curve(circ(ytop, rc), 'map sketch surface edge', nil, true, cvis)
    curve(circ(ybot, rc), 'map sketch surface edge', nil, true, cvis)
    local s1 = {rc * cos(t0), rc * sin(t0)}
    local s2 = {-s1[1], -s1[2]}
    E('\\draw[map sketch surface edge] ' .. pt({s1[1], s1[2], ybot}) .. ' -- ' .. pt({s1[1], s1[2], ytop}) .. ';\n')
    E('\\draw[map sketch surface edge] ' .. pt({s2[1], s2[2], ybot}) .. ' -- ' .. pt({s2[1], s2[2], ytop}) .. ';\n')
    -- Beruehr- bzw. Schnittkreise
    if abs(p1) < 1e-6 then
      curve(circ(0, 1), 'map sketch standard', 'map sketch standard, map sketch hidden', true)
    else
      curve(circ(sin(rad(p1)), rc), 'map sketch standard', 'map sketch standard, map sketch hidden', true)
      curve(circ(-sin(rad(p1)), rc), 'map sketch standard', 'map sketch standard, map sketch hidden', true)
    end
    -- Bildmeridian
    E('\\draw[map sketch image] ' .. pt({rc * cl, rc * sl, ybot}) .. ' -- ' .. pt({rc * cl, rc * sl, ytop}) .. ';\n')
    for i, la in ipairs(lats) do
      local y = yof(la)
      curve(circ(y, rc), 'map sketch image', nil, true, cvis)
      local Pp = sp(raylon, la)
      local Q = {rc * cl, rc * sl, y}
      if info.persp == 'center' then ray({0, 0, 0}, Q, Pp)
      elseif info.persp == 'equator' then ray({-cl, -sl, 0}, Q, Pp)
      elseif info.persp == 'axis' then ray({0, 0, sin(rad(la))}, Q, Pp)
      else arrow(Pp, Q) end
      dot(Pp, (i == 1) and 'P' or nil, 'south east')
      dot(Q, (i == 1) and "P$'$" or nil, 'west')
    end
    if info.persp == 'center' then dot({0, 0, 0}, 'Z', 'north east')
    elseif info.persp == 'equator' then dot({-cl, -sl, 0}, 'Z', 'east') end
  elseif surf == 'cone' then
    local p1, p2 = S.p1 or 30, S.p2 or 60
    if name == 'bonne' then p1, p2 = 45, 45 end
    if o.p1 then p1 = tonumber(o.p1) p2 = tonumber(o.p2) or p1 end
    I.setup({projection = name, p1 = p1, p2 = p2, lat0 = (p1 + p2) / 2, language = L})
    local S2 = I.S()
    S2.lang = L
    local n = S2.n or sin(rad(p1))
    local rho
    if name == 'albers' then rho = function(phi) return sqrt(math.max(0, S2.C - 2 * n * sin(rad(phi)))) / n end
    elseif name == 'lambert conic' then
      rho = function(phi) return S2.F / tan(pi / 4 + rad(phi) / 2) ^ n end
    elseif name == 'equidistant conic' then rho = function(phi) return S2.Gc - rad(phi) end
    else -- bonne: Beruehrkegel
      n = sin(rad(p1))
      rho = function(phi) return cos(rad(p1)) / n + rad(p1) - rad(phi) end
    end
    local ca = sqrt(math.max(0, 1 - n * n))
    local za = sin(rad(p1)) + rho(p1) * ca
    local function img(phi) return rho(phi) * n, za - rho(phi) * ca end
    if #lats == 0 then lats = {75, 50, 25, 0} end
    local lowlat = -15
    for _, la in ipairs(lats) do lowlat = math.min(lowlat, la - 8) end
    local rb, zb = img(lowlat)
    local apex = {0, 0, za}
    -- Umrisslinien des Kegels
    local nv = {V.v[1], V.v[2], V.v[3]}
    local salpha = n
    local ce = sqrt(nv[1] ^ 2 + nv[2] ^ 2)
    local rhs = (ce > 1e-9) and (-salpha * nv[3] / (ca * ce)) or 2
    local function conevis(p)
      local t = math.atan(p[2], p[1])
      return ca * (cos(t) * nv[1] + sin(t) * nv[2]) + salpha * nv[3] >= 0
    end
    curve(circ(zb, rb), nil, 'map sketch surface edge, map sketch hidden', true, conevis)
    local b = {}
    if abs(rhs) < 1 then
      local th = math.atan(nv[2], nv[1])
      local d = acos(rhs)
      local ta, tb = th - d, th + d
      for i = 0, 64 do
        local t = ta + (tb - ta) * i / 64
        b[#b + 1] = pt({rb * cos(t), rb * sin(t), zb})
      end
      E('\\fill[map sketch surface] ' .. pt(apex) .. ' -- ' .. table.concat(b, ' -- ') .. ' -- cycle;\n')
      E('\\draw[map sketch surface edge] ' .. pt({rb * cos(ta), rb * sin(ta), zb}) .. ' -- ' .. pt(apex) ..
        ' -- ' .. pt({rb * cos(tb), rb * sin(tb), zb}) .. ';\n')
    else
      for i = 0, 96 do
        local t = 2 * pi * i / 96
        b[#b + 1] = pt({rb * cos(t), rb * sin(t), zb})
      end
      E('\\fill[map sketch surface] ' .. table.concat(b, ' -- ') .. ' -- cycle;\n')
    end
    curve(circ(zb, rb), 'map sketch surface edge', nil, true, conevis)
    -- Schnittkreise
    for _, ps in ipairs((abs(p1 - p2) < 1e-6) and {p1} or {p1, p2}) do
      curve(circ(sin(rad(ps)), cos(rad(ps))), 'map sketch standard', 'map sketch standard, map sketch hidden', true)
    end
    E('\\draw[map sketch image] ' .. pt(apex) .. ' -- ' .. pt({rb * cl, rb * sl, zb}) .. ';\n')
    for i, la in ipairs(lats) do
      local r, z = img(la)
      curve(circ(z, r), 'map sketch image', nil, true, conevis)
      local Pp = sp(raylon, la)
      local Q = {r * cl, r * sl, z}
      arrow(Pp, Q)
      dot(Pp, (i == 1) and 'P' or nil, 'south east')
      dot(Q, (i == 1) and "P$'$" or nil, 'west')
    end
    dot(apex, 'S', 'south')
  elseif surf == 'plane' then
    -- Ebene beruehrt den Nordpol
    local rf
    if name == 'orthographic' or name == 'globe' then rf = function(c) return sin(c) end
    elseif name == 'stereographic' then rf = function(c) return 2 * tan(c / 2) end
    elseif name == 'gnomonic' then rf = function(c) return tan(c) end
    elseif name == 'azimuthal equidistant' then rf = function(c) return c end
    elseif name == 'lambert azimuthal' then rf = function(c) return 2 * sin(c / 2) end
    else
      local Pd = tonumber(o.distance) or 3
      rf = function(c) return (Pd - 1) * sin(c) / (Pd - cos(c)) end
    end
    if #lats == 0 then
      if name == 'gnomonic' then lats = {70, 50, 35}
      elseif name == 'orthographic' or name == 'globe' or name == 'perspective' then lats = {60, 30, 5}
      else lats = {60, 30, 0} end
    end
    -- Breiten mit zu grossem (oder unendlichem) Bildradius weglassen
    local keep = {}
    for _, la in ipairs(lats) do
      local r = rf(rad(90 - la))
      if r == r and r >= 0 and r <= 3 and la < 90 then keep[#keep + 1] = la
      else I.warn('Skizze: Breite ' .. la .. ' liegt zu weit aussen und entfaellt') end
    end
    lats = keep
    local hs = 0
    for _, la in ipairs(lats) do hs = math.max(hs, rf(rad(90 - la))) end
    hs = hs * 1.08 + 0.08
    local c4 = {{-hs, -hs, 1}, {hs, -hs, 1}, {hs, hs, 1}, {-hs, hs, 1}}
    local b = {}
    for _, p in ipairs(c4) do b[#b + 1] = pt(p) end
    E('\\filldraw[map sketch surface, map sketch surface edge] ' .. table.concat(b, ' -- ') .. ' -- cycle;\n')
    local Np = {0, 0, 1}
    for i, la in ipairs(lats) do
      local c = rad(90 - la)
      local r = rf(c)
      curve(circ(1, r), 'map sketch image', nil, true, function() return true end)
      local Pp = sp(raylon, la)
      local Q = {r * cl, r * sl, 1}
      if info.persp == 'center' then ray({0, 0, 0}, Q, Pp)
      elseif info.persp == 'antipode' then ray({0, 0, -1}, Q, Pp)
      elseif info.persp == 'parallel' then ray({Pp[1], Pp[2], Pp[3]}, Q)
      elseif info.persp == 'eye' then
        local Pd = tonumber(o.distance) or 3
        ray({0, 0, 1 - Pd}, Q, Pp)
      elseif info.persp == 'chord' then
        -- Sehne N-P in die Ebene drehen: Kreisbogen um N
        local arc = {}
        local d = r
        for j = 0, 24 do
          local t = j / 24
          local ang = (1 - t) * c / 2
          arc[#arc + 1] = pt({d * cos(ang) * cl, d * cos(ang) * sl, 1 - d * sin(ang)})
        end
        E('\\draw[map sketch ray, densely dashed] ' .. pt(Np) .. ' -- ' .. pt(Pp) .. ';\n')
        E('\\draw[map sketch map arrow] ' .. table.concat(arc, ' -- ') .. ';\n')
      elseif info.persp == 'roll' then
        -- Meridianbogen N-P abrollen
        local arc = {}
        for j = 0, 24 do arc[#arc + 1] = pt(sp(raylon, 90 - (90 - la) * j / 24)) end
        E('\\draw[map sketch ray] ' .. table.concat(arc, ' -- ') .. ';\n')
        E('\\draw[map sketch ray] ' .. pt(Np) .. ' -- ' .. pt(Q) .. ';\n')
      else arrow(Pp, Q) end
      dot(Pp, (i == 1) and 'P' or nil, 'south east')
      dot(Q, (i == 1) and "P$'$" or nil, 'south west')
    end
    E('\\draw[map sketch image] ' .. pt(Np) .. ' -- ' .. pt({hs * cl, hs * sl, 1}) .. ';\n')
    dot(Np, 'N', 'north west')
    if info.persp == 'center' then dot({0, 0, 0}, 'Z', 'north east')
    elseif info.persp == 'antipode' then dot({0, 0, -1}, 'Z', 'north west')
    elseif info.persp == 'eye' then dot({0, 0, 1 - (tonumber(o.distance) or 3)}, 'Z', 'west') end
  elseif surf == 'poly' then
    local Vt = {}
    local DV = {{10.536199, 64.7}, {-5.24539, 2.300882}, {58.157706, 10.447378},
      {122.3, 39.1}, {-143.47849, 50.103201}, {-67.13233, 23.717925},
      {36.52151, -50.103201}, {112.86767, -23.717925}, {174.75461, -2.300882},
      {-57.7, -39.1}, {-121.842294, -10.447378}, {-169.463801, -64.7}}
    for i, v in ipairs(DV) do Vt[i] = sp(v[1], v[2]) end
    local function d3(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
    for i = 1, 12 do
      for j = i + 1, 12 do
        if d3(Vt[i], Vt[j]) > 0.4 then
          local m = {(Vt[i][1] + Vt[j][1]) / 2, (Vt[i][2] + Vt[j][2]) / 2, (Vt[i][3] + Vt[j][3]) / 2}
          -- verdeckt, wenn beide anliegenden Flaechen vom Betrachter weg zeigen: Naeherung ueber Mitte
          local v = d3(m, V.v) >= 0
          E('\\draw[map sketch surface edge' .. (v and '' or ', map sketch hidden') .. '] ' ..
            pt(Vt[i]) .. ' -- ' .. pt(Vt[j]) .. ';\n')
        end
      end
    end
    for i = 1, 12 do if vis(Vt[i]) then E('\\fill[map sketch point] ' .. pt(Vt[i]) .. ' circle (1pt);\n') end end
    -- Strahl aus der Mitte durch einen Ort auf eine Flaeche
    local Pp = sp(raylon, 30)
    I.setup({projection = 'dymaxion', language = L})
    local S2 = I.S()
    S2.lang = L
    local best, bd
    for _, fc in ipairs(S2.faces) do
      local dd = d3(Pp, fc.c)
      if not bd or dd > bd then best, bd = fc, dd end
    end
    local Q = {Pp[1] / bd, Pp[2] / bd, Pp[3] / bd}
    ray({0, 0, 0}, Q, Pp)
    dot(Pp, 'P', 'south east')
    dot(Q, "P$'$", 'west')
    dot({0, 0, 0}, 'Z', 'north east')
  else
    -- kein abwickelbares Bild: Kugel und Umriss der Karte daneben
    I.setup({projection = name, language = L})
    local S2 = I.S()
    S2.lang = L
    local rings = I.outline_rings()
    local xmin, xmax, ymin, ymax = math.huge, -math.huge, math.huge, -math.huge
    for _, rg in ipairs(rings) do for _, q in ipairs(rg) do
      xmin, xmax = math.min(xmin, q[1]), math.max(xmax, q[1])
      ymin, ymax = math.min(ymin, q[2]), math.max(ymax, q[2])
    end end
    local w = 2.6 * R
    local k = w / (xmax - xmin)
    local ox = 1.35 * R - xmin * k
    local oy = -(ymin + ymax) / 2 * k
    local function m2(lon, la)
      local x, y = I.unitxy(lon, la)
      x, y = I.finish_xy(x, y)
      return fmt('(%spt,%spt)', I.num(x * k + ox), I.num(y * k + oy))
    end
    for _, rg in ipairs(rings) do
      local b = {}
      for _, q in ipairs(rg) do b[#b + 1] = fmt('(%spt,%spt)', I.num(q[1] * k + ox), I.num(q[2] * k + oy)) end
      E('\\filldraw[map sketch surface, map sketch surface edge] ' .. table.concat(b, ' -- ') .. ' -- cycle;\n')
    end
    for lo = -150, 150, 30 do
      local b = {}
      for la = -90, 90, 5 do b[#b + 1] = m2(lo, la) end
      E('\\draw[map sketch grid] ' .. table.concat(b, ' -- ') .. ';\n')
    end
    for la = -60, 60, 30 do
      local b = {}
      for lo = -180, 180, 5 do b[#b + 1] = m2(lo, la) end
      E('\\draw[map sketch grid] ' .. table.concat(b, ' -- ') .. ';\n')
    end
    if #lats == 0 then lats = {60, 30, 0, -30} end
    for i, la in ipairs(lats) do
      local Pp = sp(raylon, la)
      local rel = I.wrap180(raylon - az)
      local x, y = I.unitxy(I.wrap180(raylon), la)
      x, y = I.finish_xy(x, y)
      local qx, qy = x * k + ox, y * k + oy
      E(fmt('\\draw[map sketch map arrow] %s to[bend left=15] (%spt,%spt);\n', pt(Pp), I.num(qx), I.num(qy)))
      dot(Pp, (i == 1) and 'P' or nil, 'south east')
      E(fmt('\\fill[map sketch point] (%spt,%spt) circle (1.3pt);\n', I.num(qx), I.num(qy)))
      if i == 1 then E(fmt("\\node[map sketch label, anchor=south west] at (%spt,%spt) {P$'$};\n", I.num(qx), I.num(qy))) end
    end
  end
  E('\\end{scope}\n')
  for _, s in ipairs(out) do I.emit(s) end
end
end
