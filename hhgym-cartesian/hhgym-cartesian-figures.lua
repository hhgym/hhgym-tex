-- hhgym-cartesian-figures.lua -- Bibliothek figures: fertige Abbildungen aus den Konstruktionen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Jede Abbildung ist eine Szene aus den Befehlen der Bibliotheken construct, bodies und projections.
-- Namen, die sie festlegt, gelten nur in ihr: davor wird der Stand gesichert und danach zurueckgeholt.
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local B = require("hhgym-cartesian-calc-spheres")
local N = require("hhgym-cas-latex")
local T = require("hhgym-cartesian-calc-construct")
local D = require("hhgym-cartesian-calc-bodies")
local X = require("hhgym-cartesian-gallery")
local Y = require("hhgym-cartesian-pictures")
local K = require("hhgym-base")
local M = {}
local set, bool, trim, number, list = C.set, K.bool, K.trim, C.number, C.list

local stack = {}
local function tables() return { N.names, O.kinds, O.shown, P.flats, B.balls, T.circles, T.polygons, D.solids } end
function M.save()
  local s = {}
  for i, t in ipairs(tables()) do s[i] = {} for k, v in pairs(t) do s[i][k] = v end end
  stack[#stack + 1] = s
  O.clear(table.concat((function() local L = {} for k in pairs(N.names) do L[#L + 1] = k end return L end)(), ","))
end
function M.restore()
  local s = table.remove(stack)
  for i, t in ipairs(tables()) do
    for k in pairs(t) do t[k] = nil end
    for k, v in pairs(s[i]) do t[k] = v end
  end
end

-- { Inhalt, deutsch, englisch }
local F = {}
local tetra = [[\cartDefine{A=(4,0,0),B=(0,5,0),C=(0,0,0),D=(1,1,4)}]]
F["tetrahedron centroid"] = { tetra .. [[\cartDefineSolid[tetrahedron]{T}{A,B,C,D}\cartSolid[opacity=0.15]{T}
\cartDefinePoint[centroid]{P}{B,C,D}\cartDefinePoint[centroid]{Q}{A,C,D}\cartDefinePoint[centroid]{R}{A,B,D}\cartDefinePoint[centroid]{U}{A,B,C}
\cartDefinePoint[centroid]{S}{A,B,C,D}\cartSegment[color=cartresult]{A,P}\cartSegment[color=cartresult]{B,Q}\cartSegment[color=cartresult]{C,R}\cartSegment[color=cartresult]{D,U}
\cartPoint[label=none,color=cartarrow]{P,Q,R,U}\cartPoint[color=cartresult,pos=30,dist=0.15]{S}]],
  "Die vier Schwerlinien eines Tetraeders schneiden sich im Schwerpunkt", "The four medians of a tetrahedron meet in the centroid" }
F["euler line"] = { [[\cartDefine{A=(6,0,0),B=(0,5,0),C=(1,2,4)}\cartPolygon[points,opacity=0.2]{A,B,C}
\cartDefinePoint[circumcenter]{U}{A,B,C}\cartDefinePoint[centroid]{S}{A,B,C}\cartDefinePoint[orthocenter]{H}{A,B,C}
\cartDefinePoint[ratio=-0.2]{P}{U,H}\cartDefinePoint[ratio=1.2]{Q}{U,H}\cartSegment[color=cartresult]{P,Q}\cartPoint[color=cartresult]{U,S,H}]],
  "Eulersche Gerade: Umkreismittelpunkt, Schwerpunkt und Höhenschnittpunkt", "Euler line: circumcentre, centroid and orthocentre" }
F["circumscribed sphere"] = { tetra .. [[\cartDefineSolid[tetrahedron]{T}{A,B,C,D}\cartSolid[opacity=0.4]{T}
\cartDefineSphere[circumscribed]{K}{T}\cartSphere[label=none,opacity=0.15]{K}]], "Umkugel eines Tetraeders", "Circumscribed sphere of a tetrahedron" }
F["inscribed sphere"] = { tetra .. [[\cartDefineSolid[tetrahedron]{T}{A,B,C,D}\cartSolid[opacity=0.15]{T}
\cartDefineSphere[inscribed]{K}{T}\cartSphere[label=none,opacity=0.8]{K}]], "Inkugel eines Tetraeders", "Inscribed sphere of a tetrahedron" }
F["common perpendicular"] = { [[\cartDefineLine{g}{(0,0,0)+r*(1,3,0)}\cartDefineLine{h}{(0,3,3)+r*(3,-1,0)}\cartLine[from=-0.3,to=1.6]{g}\cartLine[from=-0.7,to=1.1]{h}
\cartDefinePoint[nearest]{F,G}{g,h}\cartSegment[color=cartresult,label={$d$}]{F,G}\cartPoint[color=cartresult,pos={F=below,G=above}]{F,G}
\cartDefinePoint[on=1.3]{P}{g}\cartDefinePoint[on=0.7]{Q}{h}\cartMarkRightAngle{P,F,G;Q,G,F}]],
  "Gemeinsames Lot zweier windschiefer Geraden", "Common perpendicular of two skew lines" }
local cube = [[\cartDefineSolid[cube=4,names={A,B,C,D,E,F,G,H}]{W}{O}]]
F["cube triangle"] = { cube .. [[\cartSolid[opacity=0.15]{W}\cartSection{W,(B,D,E)}]], "Schnitt eines Würfels: gleichseitiges Dreieck", "Section of a cube: equilateral triangle" }
F["cube hexagon"] = { cube .. [[\cartSolid[opacity=0.15]{W}\cartSection[points]{W,x+y+z=6}\cartSegment[dashed]{A,G}]],
  "Schnitt eines Würfels: regelmäßiges Sechseck, orthogonal zur Raumdiagonalen", "Section of a cube: regular hexagon, orthogonal to the space diagonal" }
F["pyramid section"] = { [[\cartDefine{A=(2,-2,0),B=(2,2,0),C=(-2,2,0),D=(-2,-2,0),S=(0,0,5)}\cartDefineSolid[pyramid]{P}{A,B,C,D,S}\cartSolid[opacity=0.2]{P}
\cartSection[names={K,L,M,N}]{P,2y+3z=5}]], "Schiefer Schnitt einer Pyramide", "Oblique section of a pyramid" }
F["frustum"] = { [[\cartDefine{A=(2,-2,0),B=(2,2,0),C=(-2,2,0),D=(-2,-2,0),S=(0,0,5)}\cartDefineSolid[pyramid]{P}{A,B,C,D,S}
\cartDefineSolid[below={z=2.5}]{Q}{P}\cartSolid{Q}\cartSection{P,z=2.5}
\cartDefinePolygon[section]{s}{P,z=2.5}\cartPoint{S}\cartSegment[dashed]{(1,-1,2.5),S}\cartSegment[dashed]{(1,1,2.5),S}\cartSegment[dashed]{(-1,1,2.5),S}\cartSegment[dashed]{(-1,-1,2.5),S}]],
  "Pyramidenstumpf und Ergänzungspyramide", "Frustum and the pyramid cut off" }
F["pyramid height"] = { [[\cartDefine{A=(2,-2,0),B=(2,2,0),C=(-2,2,0),D=(-2,-2,0)}\cartDefinePoint[apex=4]{S}{A,B,C,D}\cartDefinePoint[centroid]{F}{A,B,C,D}\cartDefinePoint[midpoint]{M}{B,C}
\cartDefineSolid[pyramid]{P}{A,B,C,D,S}\cartSolid[opacity=0.15]{P}\cartPolygon[color=cartresult]{F,M,S}\cartPoint[pos={F=below,M=below right}]{F,M}\cartMarkRightAngle{S,F,M;S,M,B}\cartMarkSegments{B,M;M,C}]],
  "Höhe, Seitenhöhe und halbe Grundkante einer Pyramide", "Height, slant height and half the base edge of a pyramid" }
F["cylinder section"] = { [[\cartDefineSolid[cylinder=2]{Z}{(0,0,0),(0,0,5)}\cartSolid[opacity=0.2]{Z}\cartSection{Z,y+2z=5}]], "Schiefer Schnitt eines Zylinders: Ellipse", "Oblique section of a cylinder: ellipse" }
F["cone section"] = { [[\cartDefineSolid[cone=2.5]{Z}{(0,0,0),(0,0,5)}\cartSolid[opacity=0.2]{Z}\cartSection{Z,2y+z=3}]], "Schnitt eines Kegels parallel zu einer Mantellinie: Parabel", "Section of a cone parallel to a generator: parabola" }
F["coordinate sections"] = { [[\cartAxes[numbers=none]\cartDefineSphere{K}{(1,1,1),r=3}\cartSphere[label=none,opacity=0.15]{K}\cartCoordinateSections{K}]],
  "Schnittkreise einer Kugel mit den Koordinatenebenen", "Circles in which a sphere meets the coordinate planes" }
F["parallel shadow"] = { [[\cartAxes[numbers=none]\cartDefine{A=(3,0,0),B=(3,3,0),C=(0,3,0),D=(0,0,0),S=(1.5,1.5,4),l=(-1,3,-4)}\cartDefineSolid[pyramid]{P}{A,B,C,D,S}
\cartShadow[direction=l]{P}\cartSolid[opacity=0.6,labels=false]{P}\cartShadow[direction=l]{S}\cartPoint{S}]], "Schatten einer Pyramide bei parallelem Licht", "Shadow of a pyramid in parallel light" }
F["central projection"] = { [[\cartAxes[numbers=none]\cartDefine{A=(3,1,2),B=(2,3,3),C=(1,1,3),Z=(2,1.5,6)}\cartPolygon[points]{A,B,C}\cartDefinePolygon{p}{A,B,C}\cartShadow[center=Z,rays,labels]{p}\cartPoint{Z}]],
  "Zentralprojektion eines Dreiecks aus dem Punkt $Z$", "Central projection of a triangle from the point $Z$" }
F["point projections"] = { [[\cartAxes[numbers=none]\cartDefine{P=(3,4,3)}\cartPoint{P}\cartShadow[onto={x1x2,x2x3,x1x3}]{P}]],
  "Senkrechte Projektionen eines Punkts auf die Koordinatenebenen", "Orthogonal projections of a point onto the coordinate planes" }
F["triangle projections"] = { [[\cartAxes[numbers=none]\cartDefine{A=(4,1,1),B=(2,5,2),C=(1,2,5)}\cartDefinePolygon{p}{A,B,C}\cartPolygon[points,color=cartarrow]{p}\cartShadow[onto={x1x2,x2x3,x1x3}]{p}]],
  "Ein Dreieck und seine Bilder in den Koordinatenebenen", "A triangle and its images in the coordinate planes" }
F["tetrahedron in cube"] = { cube .. [[\cartSolid[opacity=0.05,color=black]{W}\cartDefineSolid[tetrahedron]{T}{A,C,F,H}\cartSolid[opacity=0.6,color=cartresult,labels=false]{T}]],
  "Regelmäßiges Tetraeder im Würfel", "Regular tetrahedron in a cube" }
F["octahedron in cube"] = { cube .. [[\cartSolid[opacity=0.05,color=black]{W}\cartDefineSolid[hull]{T}{(2,2,0),(2,2,4),(2,0,2),(2,4,2),(0,2,2),(4,2,2)}\cartSolid[opacity=0.6,color=cartresult]{T}]],
  "Oktaeder aus den Mittelpunkten der Würfelflächen", "Octahedron from the centres of the faces of a cube" }
F["mediator plane"] = { [[\cartDefine{A=(2,0,1),B=(2,5,1),P=(1,2.5,3.5)}\cartDefinePoint[midpoint]{M}{A,B}\cartPolygon[color=cartplane]{(4,2.5,-1),(0,2.5,-1),(0,2.5,4),(4,2.5,4)}
\cartSegment{A,B}\cartSegment[color=cartresult]{A,P,B}\cartMarkSegments{A,M;M,B}\cartMarkSegments[mark=||]{A,P;P,B}\cartPoint[pos={M=below}]{A,B,M,P}\cartMarkRightAngle{B,M,(0,2.5,1)}]],
  "Mittelsenkrechte Ebene: gleich weit von $A$ und $B$ entfernt", "Perpendicular bisector plane: equidistant from $A$ and $B$" }
F["rotation"] = { [[\cartAxes[numbers=none]\cartDefine{A=(3,0,2),Z=(0,0,2)}\cartDefineCircle[around]{k}{A,x3}\cartCircle[label=none,dashed,opacity=0.15]{k}\cartDefinePoint[rotation=110]{B}{A,x3}
\cartArc[around=x3,angle=110,arrow]{A}\cartSegment{Z,A}\cartSegment{Z,B}\cartArc[fill,label={$\varphi$}]{Z,(1,0,2),B}\cartPoint{A,B}]], "Drehung eines Punkts um eine Achse", "Rotation of a point about an axis" }
F["three perpendiculars"] = { [[\cartDefine{P=(1,1,3.5),F=(1,1,0),Q=(3.5,1,0),R=(3.5,4,0),U=(3.5,-1.5,0)}\cartPolygon[color=cartplane]{(4.6,-2,0),(4.6,4.5,0),(-0.5,4.5,0),(-0.5,-2,0)}
\cartSegment[width=1.2,color=cartline]{U,R}\cartPolygon[color=cartresult,opacity=0.2]{P,F,Q}\cartMarkRightAngle{P,F,Q;F,Q,R;P,Q,R}\cartPoint[pos={F=left,Q=below left}]{P,F,Q}]],
  "Satz von den drei Senkrechten", "Theorem of the three perpendiculars" }
F["varignon"] = { [[\cartDefine{A=(4,0,0),B=(3,5,1),C=(0,4,4),D=(0,0,2)}\cartSegment{A,B,C,D,cycle}\cartDefinePoint[midpoint]{P}{A,B}\cartDefinePoint[midpoint]{Q}{B,C}\cartDefinePoint[midpoint]{R}{C,D}\cartDefinePoint[midpoint]{S}{D,A}
\cartPolygon[color=cartresult]{P,Q,R,S}\cartSegment[dashed]{A,C}\cartSegment[dashed]{B,D}\cartPoint{A,B,C,D}\cartPoint[color=cartresult]{P,Q,R,S}]],
  "Die Seitenmitten eines räumlichen Vierecks bilden ein Parallelogramm", "The midpoints of a skew quadrilateral form a parallelogram" }
M.figures = F
for k in pairs(F) do if X.pictures[k] then error("Name doppelt: " .. k) end end

local known = set "caption,scale,vectors,names,index,scene"
-- F: Abbildungen aus Konstruktionen; X: Musterbilder zu Lagen, Abstaenden, Winkeln, Produkten, Scharen und Kugeln
function M.figure(q)
  local s, err = O.guarded(function()
    local m = C.options(q.opts, known, "\\cartFigure")
    local k, own = trim(q.expr), C.texts(q.opts, "names")
    local t, word, width = nil, nil, "5.2cm"
    if F[k] then
      local names, shown = {}, ""
      for n, x in pairs(own) do
        names[#names + 1] = n .. "={" .. x .. "}"
        if n:find("^%u") then shown = shown .. ("\\directlua{hhgymcart.shown('%s',[==[\\detokenize{%s}]==])}"):format(n, x) end
      end
      table.sort(names)
      local v = m.vectors
      t = shown .. "\\begin{cartscene}[scale=" .. ("%g"):format(number(m.scale, 0.8, "scale")) .. ",vectors={" .. (v == true and "true" or v or "false") .. "},names={"
        .. table.concat(names, ",") .. "}" .. (m.scene and "," .. m.scene or "") .. "]" .. F[k][1] .. "\\end{cartscene}"
      word = F[k][q.lang == "en" and 3 or 2]
    else
      if not X.pictures[k] then k = X.find(k) or O.fail("\\cartFigure: die Abbildung '" .. k .. "' gibt es nicht") end
      t, word = Y.build(k, X.pictures[k], X.words[k][q.lang == "en" and 2 or 1], m, own)
      width = "3.6cm"
    end
    t = "\\directlua{hhgymcartfigures.save()}" .. t .. "\\directlua{hhgymcartfigures.restore()}"
    if bool(m.caption, false) then t = "\\cartcaptioned[" .. width .. "]{" .. t .. "}{" .. word .. "}" end
    return t
  end)
  if not s then C.warn(err) return "\\textbf{??}" end
  return s
end
return M
