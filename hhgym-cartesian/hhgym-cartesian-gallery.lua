-- hhgym-cartesian-gallery.lua -- Musterbilder zu Lagen, Abstaenden, Winkeln, Spiegelungen, Produkten, Scharen und Kugeln
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Jedes Bild ist eine kleine Szene aus den Bausteinen von hhgym-cartesian-pictures.lua; gesetzt werden sie mit \cartFigure.
--   M.pictures[Name]() liefert den Inhalt, M.words[Name] = { deutsch, englisch } die Unterschrift
--   M.find("g,h")      Name des Bildes, das zur Lage der Objekte passt
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local R = require("hhgym-cartesian-calc-positions")
local X = require("hhgym-cartesian-pictures")
require("hhgym-cartesian-calc-spheres")
local M = { pictures = {}, words = {} }
local plane, line, dot, level, red = X.plane, X.line, X.dot, X.level, "cartresult"
local two, three = X.two, X.three
local function into(t)
  return function(new) for k, v in pairs(new) do if t[k] then error("doppelt: " .. k) end t[k] = v end end
end
local pictures, words = into(M.pictures), into(M.words)

------------------------------------------------------------------------
-- Lagebeziehungen
------------------------------------------------------------------------
do
  local function wall(text, color) return plane(text, "(0,1.5,-1.1)", "(3,0,0)", "(0,0.6,2.2)", color) end
  local function floor() return level("$E$", 0) end
  pictures {
    ["point line on"] = function() return line("$g$", "(0,0,0)", "(0,3,1)", nil, ",pos=0.85") .. dot("$A$", "(0,1.5,0.5)") end,
    ["point line off"] = function() return line("$g$", "(0,0,0)", "(0,3,1)", nil, ",pos=0.85") .. dot("$A$", "(0,1.2,1.2)") end,
    ["point plane on"] = function() return floor() .. dot("$A$", "(1.6,1.5,0)") end,
    ["point plane off"] = function() return floor() .. dot("$A$", "(1.6,2.2,1.2)") end,
    ["lines identical"] = function() return line("$g=h$", "(0,0,0)", "(0,3,1)", nil, ",pos=0.9", "g") .. line(nil, "(0,1.35,0.45)", "(0,3,1)", red, ",dashed", "h") end,
    ["lines parallel"] = function() return line("$g$", "(0,0,0.8)", "(0,3,1.8)") .. line("$h$", "(0,0,0)", "(0,3,1)", "cartarrow", ",pos=below") end,
    ["lines intersecting"] = function() return line("$g$", "(0,0,0)", "(0,3,1.6)", nil, ",pos=0.85") .. line("$h$", "(0,0,1.6)", "(0,3,0)", "cartarrow", ",pos=0.85") .. dot("$S$", "(0,1.5,0.8)") end,
    ["lines skew"] = function() return plane("none", "(0,0,0)", "(3,0,0)", "(0,3.4,0)", "black!30") .. plane("none", "(0,0,1.3)", "(3,0,0)", "(0,3.4,0)", "black!30")
      .. line("$g$", "(1.5,0,1.3)", "(1.5,3.4,1.3)", nil, ",pos=0.85") .. line("$h$", "(3,0.8,0)", "(0,2.6,0)", "cartarrow", ",pos={0.8 below}") end,
    ["line plane contained"] = function() return floor() .. line("$g$", "(2.4,0.3,0)", "(0.8,3.1,0)") end,
    ["line plane parallel"] = function() return floor() .. line("$g$", "(2.4,0.3,1)", "(0.8,3.1,1)") end,
    ["line plane intersecting"] = function() return floor() .. line("$g$", "(1.5,1,-1.2)", "(1.5,2.4,1.2)", nil, ",pos=0.9") .. dot("$S$", "(1.5,1.7,0)", "right") end,
    ["planes identical"] = function() return level("$E=F$", 0, nil, "left", "E", "F") end,
    ["planes parallel"] = function() return level("$E$", 1.1) .. level("$F$", 0, two) end,
    ["planes intersecting"] = function() return floor() .. wall("$F$", two) .. line("$s$", "(0,1.8,0)", "(3,1.8,0)", red, ",pos={0.15 below right}") end,
    ["three planes point"] = function() return plane("$E$", "(-1.5,-1.5,0)", "(3,0,0)", "(0,3,0)") .. plane("$F$", "(0,-1.5,-1.5)", "(0,3,0)", "(0,0,3)", two)
      .. plane("$G$", "(-1.5,0,-1.5)", "(3,0,0)", "(0,0,3)", three) .. dot("$S$", "(0,0,0)", "above right") end,
    ["three planes line"] = function() return plane("$E$", "(0,-1.6,0)", "(3,0,0)", "(0,3.2,0)") .. plane("$F$", "(0,-0.8,-1.3)", "(3,0,0)", "(0,1.6,2.6)", two)
      .. plane("$G$", "(0,0.8,-1.3)", "(3,0,0)", "(0,-1.6,2.6)", three) .. line("$s$", "(0,0,0)", "(3,0,0)", red) end,
    ["three planes prism"] = function() return plane("$E$", "(0,-1.6,-0.6)", "(3,0,0)", "(0,3.2,0)") .. plane("$F$", "(0,-1.3,-1.11)", "(3,0,0)", "(0,1.6,2.72)", two, "left")
      .. plane("$G$", "(0,-0.3,1.61)", "(3,0,0)", "(0,1.6,-2.72)", three) .. line(nil, "(0,-1,-0.6)", "(3,-1,-0.6)", red) .. line(nil, "(0,1,-0.6)", "(3,1,-0.6)", red) .. line(nil, "(0,0,1.1)", "(3,0,1.1)", red) end,
    ["three planes two"] = function() return level("$E$", 0.6) .. level("$F$", -0.6, two) .. wall("$G$", three) .. line(nil, "(0,1.9636,0.6)", "(3,1.9636,0.6)", red) .. line(nil, "(0,1.6364,-0.6)", "(3,1.6364,-0.6)", red) end,
    ["three planes parallel"] = function() return level("$E$", 1.8) .. level("$F$", 0.9, two) .. level("$G$", 0, three) end,
    ["three planes identical"] = function() return level("$E=F=G$", 0, nil, "left", "E", "F") end,
    ["three planes two identical"] = function() return level("$E=F$", 0, nil, "left", "E", "F") .. wall("$G$", three) .. line("$s$", "(0,1.8,0)", "(3,1.8,0)", red, ",pos={0.15 below right}") end,
    ["three planes identical parallel"] = function() return level("$E=F$", 1.1, nil, "left", "E", "F") .. level("$G$", 0, three) end,
  }
  words {
    ["point line on"] = { "Punkt auf der Geraden", "point on the line" }, ["point line off"] = { "Punkt nicht auf der Geraden", "point not on the line" },
    ["point plane on"] = { "Punkt in der Ebene", "point in the plane" }, ["point plane off"] = { "Punkt nicht in der Ebene", "point not in the plane" },
    ["lines identical"] = { "identisch", "identical" }, ["lines parallel"] = { "echt parallel", "parallel" }, ["lines intersecting"] = { "Schnittpunkt", "one common point" }, ["lines skew"] = { "windschief", "skew" },
    ["line plane contained"] = { "Gerade in der Ebene", "line in the plane" }, ["line plane parallel"] = { "echt parallel", "parallel" }, ["line plane intersecting"] = { "Schnittpunkt", "one common point" },
    ["planes identical"] = { "identisch", "identical" }, ["planes parallel"] = { "echt parallel", "parallel" }, ["planes intersecting"] = { "Schnittgerade", "line of intersection" },
    ["three planes point"] = { "ein gemeinsamer Punkt", "one common point" }, ["three planes line"] = { "gemeinsame Gerade", "common line" }, ["three planes prism"] = { "drei parallele Geraden", "three parallel lines" },
    ["three planes two"] = { "zwei echt parallel", "two parallel" }, ["three planes parallel"] = { "alle echt parallel", "all parallel" }, ["three planes identical"] = { "alle identisch", "all identical" },
    ["three planes two identical"] = { "zwei identisch, Schnittgerade", "two identical, common line" }, ["three planes identical parallel"] = { "zwei identisch, echt parallel", "two identical, parallel" },
  }
end

------------------------------------------------------------------------
-- Abstaende, Winkel, Spiegelungen
------------------------------------------------------------------------
do
  local function seg(p, q, text, more) return ("\\cartSegment[label={%s},color=cartresult,dashed%s]{%s,%s}"):format(text or "none", more or "", p, q) end
  local function arc(a, b, c, more) return ("\\cartAngleArc[%s]{%s,%s,%s}"):format(more or "radius=0.9", a, b, c) end
  local function mark(a, b, c) return arc(a, b, c, "radius=0.6,label=none") end
  local side = ",pos={0.5 right}"
  pictures {
    ["distance points"] = function() return dot("$A$", "(0,0,0)", "below", "cartpoint") .. dot("$B$", "(0,2.8,1.2)", "above", "cartpoint") .. seg("(0,0,0)", "(0,2.8,1.2)", "$d$", ",pos=above") end,
    ["distance point line"] = function() return line("$g$", "(0,-0.3,-0.15)", "(0,3,1.5)", nil, ",pos=0.9") .. dot("$A$", "(0,0.7,2.1)", "above", "cartpoint") .. seg("(0,0.7,2.1)", "(0,1.4,0.7)", "$d$", side) .. dot("$F$", "(0,1.4,0.7)", "below") .. mark("(0,0.7,2.1)", "(0,1.4,0.7)", "(0,3,1.5)") end,
    ["distance point plane"] = function() return level("$E$", 0) .. dot("$A$", "(1.5,1.7,1.7)", "above", "cartpoint") .. seg("(1.5,1.7,1.7)", "(1.5,1.7,0)", "$d$", side) .. dot("$F$", "(1.5,1.7,0)", "below") .. mark("(1.5,1.7,1.7)", "(1.5,1.7,0)", "(1.5,3,0)") end,
    ["distance lines parallel"] = function() return line("$g$", "(0,0.2,1.4)", "(0,3.2,2.4)", nil, ",pos=0.9") .. line("$h$", "(0,0,0)", "(0,3,1)", "cartarrow", ",pos={0.9 below}") .. seg("(0,1.1,1.7)", "(0,1.5,0.5)", "$d$", side) .. mark("(0,1.1,1.7)", "(0,1.5,0.5)", "(0,3,1)") end,
    ["distance lines skew"] = function() return plane("none", "(0,0,0)", "(3,0,0)", "(0,3.4,0)", "black!30") .. plane("none", "(0,0,1.5)", "(3,0,0)", "(0,3.4,0)", "black!30")
      .. line("$g$", "(1.5,0,1.5)", "(1.5,3.4,1.5)", nil, ",pos=0.85") .. line("$h$", "(3,0.8,0)", "(0,2.6,0)", "cartarrow", ",pos={0.8 below}")
      .. seg("(1.5,1.7,1.5)", "(1.5,1.7,0)", "$d$", side) .. dot("$F$", "(1.5,1.7,1.5)") .. dot("$G$", "(1.5,1.7,0)", "below") end,
    ["distance line plane"] = function() return level("$E$", 0) .. line("$g$", "(2.4,0.3,1.3)", "(0.8,3.1,1.3)", nil, ",pos=0.85") .. seg("(1.6,1.7,1.3)", "(1.6,1.7,0)", "$d$", side) .. mark("(1.6,1.7,1.3)", "(1.6,1.7,0)", "(1.6,3,0)") end,
    ["distance planes"] = function() return level("$E$", 1.3) .. level("$F$", 0, two) .. seg("(1.5,1.7,1.3)", "(1.5,1.7,0)", "$d$", side) .. mark("(1.5,1.7,1.3)", "(1.5,1.7,0)", "(1.5,3,0)") end,
    ["angle vectors"] = function() return X.arrow("$\\vec{a}$", "(0,0,0)", "(0,2.8,0.2)", "cartarrow", ",pos=below") .. X.arrow("$\\vec{b}$", "(0,0,0)", "(0,1.4,1.9)") .. arc("(0,2.8,0.2)", "(0,0,0)", "(0,1.4,1.9)", "radius=1") end,
    ["angle lines"] = function() return line("$g$", "(0,0,0)", "(0,3,1.6)", nil, ",pos={0.95 above}") .. line("$h$", "(0,0,1.6)", "(0,3,0)", "cartarrow", ",pos={0.95 below}") .. arc("(0,3,1.6)", "(0,1.5,0.8)", "(0,3,0)", "radius=0.8") .. dot("$S$", "(0,1.5,0.8)") end,
    ["angle line plane"] = function() return level("$E$", 0) .. line("$g$", "(1.5,0.6,-1)", "(1.5,3,1.4)", nil, ",pos=0.95") .. seg("(1.5,1.6,0)", "(1.5,3.2,0)") .. arc("(1.5,3.2,0)", "(1.5,1.6,0)", "(1.5,3,1.4)", "radius=0.9") .. dot("$S$", "(1.5,1.6,0)", "left") end,
    ["angle planes"] = function() return plane("$E$", "(0,-1.6,0)", "(3,0,0)", "(0,3.2,0)") .. plane("$F$", "(0,-0.8,-1.3)", "(3,0,0)", "(0,1.6,2.6)", two) .. line("$s$", "(0,0,0)", "(3,0,0)", red, ",pos={0.2 below right}") .. arc("(3,1.6,0)", "(3,0,0)", "(3,0.8,1.3)", "radius=0.9") end,
    ["reflection point point"] = function() return dot("$A$", "(0,0,0)", "above", "cartpoint") .. seg("(0,0,0)", "(0,3,1.2)") .. dot("$Z$", "(0,1.5,0.6)", "above", "cartline") .. dot("$A'$", "(0,3,1.2)") end,
    ["reflection point line"] = function() return line("$g$", "(0,-0.3,-0.15)", "(0,3,1.5)", nil, ",pos=0.95") .. dot("$A$", "(0,0.9,1.7)", "above", "cartpoint") .. seg("(0,0.9,1.7)", "(0,1.9,-0.3)") .. dot("$F$", "(0,1.4,0.7)", "right", "black") .. dot("$A'$", "(0,1.9,-0.3)", "below") .. mark("(0,0.9,1.7)", "(0,1.4,0.7)", "(0,-0.3,-0.15)") end,
    ["reflection point plane"] = function() return level("$E$", 0) .. seg("(1.5,1.7,1.4)", "(1.5,1.7,-1.4)") .. dot("$A$", "(1.5,1.7,1.4)", "above", "cartpoint") .. dot("$F$", "(1.5,1.7,0)", "left", "black") .. dot("$A'$", "(1.5,1.7,-1.4)", "below") .. mark("(1.5,1.7,1.4)", "(1.5,1.7,0)", "(1.5,3,0)") end,
    ["reflection line plane"] = function() return level("$E$", 0) .. line("$g$", "(1.5,1.7,0)", "(1.5,0.4,1.4)", nil, ",pos=0.8", "g") .. line("$g'$", "(1.5,1.7,0)", "(1.5,0.4,-1.4)", red, ",pos={0.8 below}", "g'") .. dot("$S$", "(1.5,1.7,0)", "right", "black") end,
    ["reflection plane plane"] = function() return plane("$F$", "(0,-1.6,0)", "(3,0,0)", "(0,3.2,0)") .. plane("$E$", "(0,0,0)", "(3,0,0)", "(0,0.8,2)", two) .. plane("none", "(0,0,0)", "(3,0,0)", "(0,0.8,-2)", "cartresult!50", nil, "E'") .. "\\cartPoint[dot=false,label={$E'$},color=black,pos=center]{(2.4,0.62,-1.55)}" end,
  }
  words {
    ["distance points"] = { "Punkt, Punkt", "point, point" }, ["distance point line"] = { "Punkt, Gerade", "point, line" }, ["distance point plane"] = { "Punkt, Ebene", "point, plane" },
    ["distance lines parallel"] = { "parallele Geraden", "parallel lines" }, ["distance lines skew"] = { "windschiefe Geraden", "skew lines" }, ["distance line plane"] = { "Gerade, Ebene", "line, plane" }, ["distance planes"] = { "Ebene, Ebene", "plane, plane" },
    ["angle vectors"] = { "Vektoren", "vectors" }, ["angle lines"] = { "Gerade, Gerade", "line, line" }, ["angle line plane"] = { "Gerade, Ebene", "line, plane" }, ["angle planes"] = { "Ebene, Ebene", "plane, plane" },
    ["reflection point point"] = { "Punkt an Punkt", "point in point" }, ["reflection point line"] = { "Punkt an Gerade", "point in line" }, ["reflection point plane"] = { "Punkt an Ebene", "point in plane" },
    ["reflection line plane"] = { "Gerade an Ebene", "line in plane" }, ["reflection plane plane"] = { "Ebene an Ebene", "plane in plane" },
  }
end

------------------------------------------------------------------------
-- Produkte
------------------------------------------------------------------------
do
  local A, B2, H = "(3,0,0)", "(0.6,3,0)", "(0.3,0.8,2)"
  -- Figur aus Zahlen, die Pfeile einzeln beschriftet
  local function figure(kind, arrows, more)
    local N = arrows == 2 and A .. "," .. B2 or A .. "," .. B2 .. "," .. H
    local s = ("\\cartSpan[figure=%s,arrows=false%s]{%s}"):format(kind, more or "", N)
    s = s .. X.arrow("$\\vec{a}$", "(0,0,0)", A, nil, ",pos=above left") .. X.arrow("$\\vec{b}$", "(0,0,0)", B2, nil, ",pos={0.65 above}")
    if arrows == 3 then s = s .. X.arrow("$\\vec{c}$", "(0,0,0)", H) end
    return s .. X.base("(0,0,0)")
  end
  local function up(d, text) return X.arrow("$" .. text .. "$", "(0,0,0)", d, "cartresult", ",pos={0.9 right}") end
  local function flat(a, more) return X.arrow("$\\vec{b}$", "(0,0,0)", "(0,3,0)", nil, ",pos={0.9 below}") .. X.arrow("$\\vec{a}$", "(0,0,0)", a) .. (more or "") .. X.base("(0,0,0)") end
  local function shadow(y, z) return X.arrow("$\\vec{a}_{\\vec{b}}$", "(0,0,0)", "(0," .. y .. ",0)", "cartresult", ",pos=below,width=1.5") .. ("\\cartSegment[dashed,color=black!60]{(0,%s,%s),(0,%s,0)}\\cartAngleArc[radius=0.5,label=none,color=black!60]{(0,%s,%s),(0,%s,0),(0,3,0)}"):format(y, z, y, y, z, y) end
  pictures {
    ["projection acute"] = function() return flat("(0,1.7,1.6)", shadow("1.7", "1.6")) end,
    ["projection orthogonal"] = function() return flat("(0,0,1.6)", "\\cartAngleArc[radius=0.6]{(0,0,1),(0,0,0),(0,1,0)}") end,
    ["projection obtuse"] = function() return flat("(0,-1.4,1.6)", shadow("-1.4", "1.6")) end,
    ["cross"] = function() return figure("parallelogram", 2) .. up("(0,0,2)", "\\vec{a}\\times\\vec{b}") end,
    ["cross reversed"] = function() return figure("parallelogram", 2) .. up("(0,0,-2)", "\\vec{b}\\times\\vec{a}") end,
    ["parallelogram"] = function() return figure("parallelogram", 2, ",label={$|\\vec{a}\\times\\vec{b}|$}") end,
    ["triangle"] = function() return figure("triangle", 2) .. "\\cartSegment[dashed,color=black!55]{(3,0,0),(3.6,3,0),(0.6,3,0)}" end,
    ["parallelepiped"] = function() return figure("parallelepiped", 3) end,
    ["prism"] = function() return figure("prism", 3) end,
    ["pyramid"] = function() return figure("pyramid", 3) end,
    ["tetrahedron"] = function() return figure("tetrahedron", 3) end,
    ["height"] = function() return figure("parallelepiped", 3, ",height") .. up("(0,0,2.8)", "\\vec{a}\\times\\vec{b}") end,
    ["coplanar"] = function() return X.level("$E$", 0) .. X.arrow("$\\vec{a}$", "(1.4,0.8,0)", "(1.3,0.4,0)") .. X.arrow("$\\vec{b}$", "(1.4,0.8,0)", "(0.4,1.8,0)", nil, ",pos=below") .. X.arrow("$\\vec{c}$", "(1.4,0.8,0)", "(-1,1,0)") .. X.base("(1.4,0.8,0)") end,
  }
  words {
    ["projection acute"] = { "$\\vec{a}\\cdot\\vec{b}>0$", "$\\vec{a}\\cdot\\vec{b}>0$" }, ["projection orthogonal"] = { "$\\vec{a}\\cdot\\vec{b}=0$", "$\\vec{a}\\cdot\\vec{b}=0$" }, ["projection obtuse"] = { "$\\vec{a}\\cdot\\vec{b}<0$", "$\\vec{a}\\cdot\\vec{b}<0$" },
    ["cross"] = { "Vektorprodukt", "cross product" }, ["cross reversed"] = { "vertauschte Reihenfolge", "reversed order" }, ["parallelogram"] = { "Parallelogramm", "parallelogram" }, ["triangle"] = { "Dreieck, die Hälfte", "triangle, one half" },
    ["parallelepiped"] = { "Spat", "parallelepiped" }, ["prism"] = { "Prisma, die Hälfte", "prism, one half" }, ["pyramid"] = { "Pyramide, ein Drittel", "pyramid, one third" }, ["tetrahedron"] = { "dreiseitig, ein Sechstel", "triangular, one sixth" },
    ["height"] = { "Grundfläche mal Höhe", "base times height" }, ["coplanar"] = { "Spatprodukt 0", "triple product 0" },
  }
end

------------------------------------------------------------------------
-- Scharen
------------------------------------------------------------------------
do
  local shades = { "cartarrow", "cartresult!33!cartarrow", "cartresult!67!cartarrow", "cartresult" }
  local function sub(n, i) return "$" .. n .. "_{" .. i .. "}$" end
  -- waagerechte Gerade durch c in der Richtung w (Grad) der Ebene x_2, x_3
  local function ray(text, w, c, r, color, name, back)
    local x, z = math.cos(math.rad(w)), math.sin(math.rad(w))
    return line(text, ("(%g,%.4f,%.4f)"):format(c[1], c[2] - (back or r) * x, c[3] - (back or r) * z), ("(%g,%.4f,%.4f)"):format(c[1], c[2] + r * x, c[3] + r * z), color, ",pos=0.95", name)
  end
  pictures {
    ["family planes parallel"] = function() return level(sub("E", 3), 1.8, shades[4], nil, "a") .. level(sub("E", 2), 0.9, shades[2], nil, false) .. level(sub("E", 1), 0, shades[1], nil, false) end,
    ["family planes pencil"] = function()
      local s = ""
      for i, w in ipairs { 0, 60, 120 } do
        local x, z = 1.6 * math.cos(math.rad(w)), 1.6 * math.sin(math.rad(w))
        s = s .. plane(sub("E", i), ("(0,%.4f,%.4f)"):format(-x, -z), "(3,0,0)", ("(0,%.4f,%.4f)"):format(2 * x, 2 * z), shades[i == 3 and 4 or i], nil, i == 1 and "a" or false)
      end
      return s .. line("$s$", "(-0.4,0,0)", "(3.4,0,0)", "black", ",pos={1 below left}")
    end,
    ["family planes point"] = function()
      local s = ""
      for i, w in ipairs { 20, 140, 260 } do -- Ebenen durch S, die einen Kegel beruehren
        local c, d = math.cos(math.rad(w)), math.sin(math.rad(w))
        local u, v = { -d, c, 0 }, { 1.2 * c, 1.2 * d, 1 }
        s = s .. plane(sub("E", i), ("(%.4f,%.4f,%.4f)"):format(-1.3 * u[1] - 1.3 * v[1], -1.3 * u[2] - 1.3 * v[2], -1.3), ("(%.4f,%.4f,0)"):format(2.6 * u[1], 2.6 * u[2]),
          ("(%.4f,%.4f,2.6)"):format(2.6 * v[1], 2.6 * v[2]), shades[i == 3 and 4 or i], nil, i == 1 and "a" or false)
      end
      return s .. dot("$S$", "(0,0,0)", "above right", "black")
    end,
    ["family lines parallel"] = function()
      local s = plane("$E$", "(0,-0.3,0)", "(3,0,0)", "(0,4.4,0)", "black!30", nil, false)
      for i = 1, 3 do s = s .. line(sub("g", i), ("(%g,0,0)"):format(3.4 - 0.9 * i), ("(%g,3,0)"):format(3.4 - 0.9 * i), shades[i == 3 and 4 or i], ",pos={1 right}", i == 1 and "a" or false) end
      return s
    end,
    ["family lines pencil"] = function()
      local s = plane("$E$", "(-0.2,-0.2,0)", "(3.4,0,0)", "(0,4.6,0)", "black!30", nil, false)
      for i, w in ipairs { 0, 48, 115 } do
        local x, y = 1.5 * math.cos(math.rad(w)), 1.5 * math.sin(math.rad(w))
        s = s .. line(sub("g", i), ("(%.4f,%.4f,0)"):format(1.5 - x, 1.6 - y), ("(%.4f,%.4f,0)"):format(1.5 + x, 1.6 + y), shades[i == 3 and 4 or i], ",pos=0.97", i == 1 and "a" or false)
      end
      return s .. dot("$S$", "(1.5,1.6,0)", "above right", "black")
    end,
    ["family lines space"] = function()
      local s = ""
      for i, w in ipairs { 290, 20, 110 } do
        local x, y = 0.95 * math.cos(math.rad(w)), 0.95 * math.sin(math.rad(w))
        s = s .. line(sub("g", i), ("(%.4f,%.4f,-1.5)"):format(-x, -y), ("(%.4f,%.4f,1.5)"):format(x, y), shades[i == 3 and 4 or i], ",pos=0.95", i == 1 and "a" or false)
      end
      return s .. dot("$S$", "(0,0,0)", "right", "black")
    end,
    ["family lines skew"] = function()
      local s = ""
      for i = 1, 4 do
        local x, z = 3.4 - 0.85 * i, 0.55 * (i - 1)
        s = s .. line(sub("g", i), ("(%.4f,0,%.4f)"):format(x, 1.65 - z), ("(%.4f,3,%.4f)"):format(x, z), shades[i], ",pos=0.95", i == 1 and "a" or false)
      end
      return s
    end,
    ["family line plane"] = function()
      local s = level("$E$", 0, "black!40", nil, "E")
      for i, w in ipairs { 0, -35, -70 } do s = s .. ray(sub("g", i), w, { 1.5, 0.6, 1.1 }, w == 0 and 2.4 or w == -35 and 2.25 or 1.7, shades[i == 3 and 4 or i], i == 1 and "a" or false, 0.6) end
      return s .. dot("$S$", "(1.5,0.6,1.1)", "above", "black")
        .. ("\\cartPoint[label=none,color=cartresult]{(1.5,%.4f,0)}\\cartPoint[label=none,color=cartresult]{(1.5,%.4f,0)}"):format(0.6 + 1.1 / math.tan(math.rad(35)), 0.6 + 1.1 / math.tan(math.rad(70)))
    end,
  }
  words {
    ["family planes parallel"] = { "parallele Ebenen", "parallel planes" }, ["family planes pencil"] = { "Ebenenbüschel", "pencil of planes" }, ["family planes point"] = { "nur ein gemeinsamer Punkt", "only one common point" },
    ["family lines parallel"] = { "parallele Geraden", "parallel lines" }, ["family lines pencil"] = { "Geradenbüschel", "pencil of lines" }, ["family lines space"] = { "gemeinsamer Punkt im Raum", "common point in space" },
    ["family lines skew"] = { "paarweise windschief", "skew in pairs" }, ["family line plane"] = { "eine Gerade ist parallel", "one line is parallel" },
  }
end

------------------------------------------------------------------------
-- Kreise und Kugeln
------------------------------------------------------------------------
do
  local function ball(c, r, name, at, side, color)
    return ("\\cartDefineSphere{cartB%s}{(%s),r=%s}\\cartSphere[label=none,center=false,vectors=false,color=%s]{cartB%s}\\cartPoint[dot=false,label={$%s$},color=%s,pos=%s,vectors=false]{(0,%.4f,%.4f)}")
      :format(name, c, r, color, name, name, color, side, at[1], at[2])
  end
  local function K1() return ball("0,0,0", "1.4", "K", { 1.02, -1 }, "below right", "cartline") .. X.dot("$M$", "(0,0,0)", "below", "black") end
  local function seg(p, q, text, side) return ("\\cartSegment[label={%s},color=black,width=0.7,dashed,pos={0.5 %s}]{%s,%s}"):format(text or "none", side or "above", p, q) end
  local function ringat(x, r, z)             -- Kreis in der Ebene x3 = z oder x2 = x
    local t = {}
    for i = 0, 36 do
      local w = math.rad(10 * i)
      t[#t + 1] = z and ("(%.4f,%.4f,%.4f)"):format(r * math.cos(w), r * math.sin(w), z) or ("(%.4f,%.4f,%.4f)"):format(r * math.cos(w), x, r * math.sin(w))
    end
    return "\\cartSegment[label=none,color=cartresult,width=1.3]{" .. table.concat(t, ",") .. "}"
  end
  local function pair(y, r)
    return K1() .. ball("0," .. y .. ",0", r, "L", { y + 0.71 * r, 0.71 * r }, "above right", "cartarrow") .. dot("$N$", "(0," .. y .. ",0)", "below", "black")
  end
  pictures {
    ["sphere point inside"] = function() return K1() .. dot("$A$", "(0,0.5,0.6)", "above") .. seg("(0,0,0)", "(0,0.5,0.6)") end,
    ["sphere point on"] = function() return K1() .. dot("$A$", "(0,0.99,0.99)", "above right") .. seg("(0,0,0)", "(0,0.99,0.99)", "$r$") end,
    ["sphere point outside"] = function() return K1() .. dot("$A$", "(0,1.7,1.4)", "above right") .. seg("(0,0,0)", "(0,1.7,1.4)", "$d$") end,
    ["sphere line secant"] = function() return K1() .. line("$g$", "(0,-2,0.5)", "(0,2.2,0.5)", nil, ",pos={0.97 above}") .. dot("$S_1$", "(0,-1.3077,0.5)", "above left") .. dot("$S_2$", "(0,1.3077,0.5)", "below right") .. seg("(0,0,0)", "(0,0,0.5)", "$d$", "right") end,
    ["sphere line tangent"] = function() return K1() .. line("$g$", "(0,-2,1.4)", "(0,2.2,1.4)", nil, ",pos={0.97 above}") .. dot("$T$", "(0,0,1.4)", "above") .. seg("(0,0,0)", "(0,0,1.4)", "$r$", "right") end,
    ["sphere line passant"] = function() return K1() .. line("$g$", "(0,-2,1.9)", "(0,2.2,1.9)", nil, ",pos={0.97 above}") .. seg("(0,0,0)", "(0,0,1.9)", "$d$", "right") end,
    ["sphere plane circle"] = function() return K1() .. X.plane("$E$", "(-1.8,-1.8,0.7)", "(3.6,0,0)", "(0,3.6,0)") .. ringat(0, 1.2124, 0.7) .. dot("$M'$", "(0,0,0.7)", "right") .. seg("(0,0,0)", "(0,0,0.7)", "$d$", "right") end,
    ["sphere plane tangent"] = function() return K1() .. X.plane("$E$", "(-1.8,-1.8,1.4)", "(3.6,0,0)", "(0,3.6,0)") .. dot("$T$", "(0,0,1.4)", "above") .. seg("(0,0,0)", "(0,0,1.4)", "$r$", "right") end,
    ["sphere plane none"] = function() return K1() .. X.plane("$E$", "(-1.8,-1.8,1.9)", "(3.6,0,0)", "(0,3.6,0)") .. seg("(0,0,0)", "(0,0,1.9)", "$d$", "right") end,
    ["spheres outside"] = function() return pair("2.7", "0.9") .. seg("(0,0,0)", "(0,2.7,0)", "$d$") end,
    ["spheres external"] = function() return pair("2.3", "0.9") .. seg("(0,0,0)", "(0,2.3,0)") .. dot("$T$", "(0,1.4,0)", "above") end,
    ["spheres intersecting"] = function() return pair("1.8", "1") .. seg("(0,0,0)", "(0,1.8,0)") .. ringat(1.1667, 0.7738) end,
    ["spheres internal"] = function() return pair("0.7", "0.7") .. seg("(0,0,0)", "(0,1.4,0)") .. dot("$T$", "(0,1.4,0)", "right") end,
    ["spheres within"] = function() return pair("0.5", "0.6") .. seg("(0,0,0)", "(0,0.5,0)") end,
    ["tangent cone"] = function()
      return K1() .. "\\cartDrawTangent[vectors=false]{cartBK,(0,3.2,0)}" .. dot("$A$", "(0,3.2,0)", "right", "cartpoint") .. seg("(0,0,0)", "(0,3.2,0)")
    end,
  }
  words {
    ["sphere point inside"] = { "$d<r$: innerhalb", "$d<r$: inside" }, ["sphere point on"] = { "$d=r$: auf der Kugel", "$d=r$: on the sphere" }, ["sphere point outside"] = { "$d>r$: außerhalb", "$d>r$: outside" },
    ["sphere line secant"] = { "Sekante", "secant" }, ["sphere line tangent"] = { "Tangente", "tangent" }, ["sphere line passant"] = { "Passante", "no common point" },
    ["sphere plane circle"] = { "Schnittkreis", "circle of intersection" }, ["sphere plane tangent"] = { "Tangentialebene", "tangent plane" }, ["sphere plane none"] = { "kein gemeinsamer Punkt", "no common point" },
    ["spheres outside"] = { "getrennt", "separate" }, ["spheres external"] = { "berühren sich außen", "touching from outside" }, ["spheres intersecting"] = { "Schnittkreis", "circle of intersection" },
    ["spheres internal"] = { "berühren sich innen", "touching from inside" }, ["spheres within"] = { "ineinander", "one inside the other" }, ["tangent cone"] = { "Berührkegel", "tangent cone" },
  }
end

function M.find(k)
  local N = C.list(k)
  if #N < 2 then return end
  local r = R.classify(N)
  local n
  if r.ball then
    local a = r.art:match("^(%a+) ")
    n = a and "sphere " .. a .. " " .. r.kind or "spheres " .. r.kind
  else n = (r.art == "plane lines" and "lines" or r.art) .. " " .. r.kind end
  if not M.words[n] then O.fail("zu dieser Lage gibt es kein Bild (" .. r.kind .. ")") end
  return n
end
return M
