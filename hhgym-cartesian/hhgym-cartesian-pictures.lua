-- hhgym-cartesian-pictures.lua -- Bausteine der Musterbilder (positions, metric, products)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   X.plane(text, p, u, v, color, pos, name ..)  Parallelogramm; p, u, v wie "(1,2,3)"
--   X.level(text, z, color, pos, name ..)        waagerechte Ebene in der Hoehe z
--   X.line(text, p, q, color, more, name)        Strecke fuer eine Gerade; name = false: ohne Vektoren
--   X.dot(text, p, pos, color)                   Punkt; X.arrow(text, p, d, color, more) Pfeil; X.base(p) Ortsvektor zu p
--   X.render(q, command, pictures, words, find)  setzt das Bild; pictures[Name]() liefert den Inhalt,
--                                                find(k) den Namen zu Objekten
-- Mit der Option vectors zeichnen die Bausteine Orts-, Richtungs- und Normalenvektoren dazu.
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local K = require("hhgym-base")
local X = { two = "cartarrow!60", three = "cartline!60" }
local set, bool, trim, number, list = C.set, K.bool, K.trim, C.number, C.list
local vec, count, origin                          -- gewuenschte Vektoren, Ursprung schon gezeichnet

local function read(s) local r = {} for x in s:gmatch("%-?[%d.]+") do r[#r + 1] = tonumber(x) end return r end
local function write(p) return ("(%.4f,%.4f,%.4f)"):format(p[1], p[2], p[3]) end
local add, sub, norm = C.vadd, C.vsub, C.vnorm
local zero = { 2.2, -0.9, -0.9 }           -- Lage des Ursprungs in den Bildern
function X.arrow(text, p, d, color, more)
  return ("\\cartArrow[from={%s},label={%s},color=%s%s]{%s}"):format(p, text or "none", color or "cartarrow", more or "", d)
end
function X.dot(text, p, pos, color)
  local s = ("\\cartPoint[label={%s},color=%s,pos=%s]{%s}"):format(text, color or "cartresult", pos or "above", p)
  local n = text:match("^%$(%a)%$$")
  if vec and vec.position and n and not n:find("[SFG]") then s = s .. X.position(p, "\\vec{" .. n:lower() .. "}") end
  return s
end
function X.position(p, name, side)
  count = count + 1                        -- Beschriftungen abwechselnd auf beiden Seiten
  local s = X.arrow("$" .. name .. "$", write(zero), write(sub(read(p), zero)), "cartarrow", ",width=0.8,pos={" .. (side or count % 2 == 1 and "0.5 above left" or "0.6 below right") .. "}")
  if not origin then origin = true s = s .. ("\\cartPoint[label={$O$},color=black,pos=below]{%s}"):format(write(zero)) end
  return s
end
-- Ortsvektor zur Ecke p, an der die Pfeile beginnen
function X.base(p) return vec and vec.position and X.position(p, "\\vec{p}", "0.5 below right") or "" end
function X.plane(text, p, u, v, color, pos, ...)
  local s = ("\\cartPlane[shape=parallelogram,label={%s}%s%s]{cartZ: %s+r*%s+s*%s}"):format(text, color and ",color=" .. color or "", pos and ",pos=" .. pos or "", p, u, v)
  local n = ... or text:match("^%$(%a)%$$")
  if not vec or not n then return s end
  local P, U, V = read(p), read(u), read(v)
  if vec.position and not (vec.auto and vec.many) then s = s .. X.position(p, "\\vec{p}_{" .. n .. "}") end
  if vec.direction and not (vec.auto and vec.many) then
    s = s .. X.arrow("$\\vec{u}_{" .. n .. "}$", p, write(add({ 0, 0, 0 }, U, 1.2 / norm(U))), "cartresult") .. X.arrow("$\\vec{v}_{" .. n .. "}$", p, write(add({ 0, 0, 0 }, V, 1.2 / norm(V))), "cartresult")
  end
  if vec.normal then
    local N = { U[2] * V[3] - U[3] * V[2], U[3] * V[1] - U[1] * V[3], U[1] * V[2] - U[2] * V[1] }
    N = add({ 0, 0, 0 }, N, 1 / norm(N))
    for i, x in ipairs { n, (select(2, ...)) } do
      -- neben der Mitte, damit gemeinsame Geraden frei bleiben
      local m = add(add(P, U, i == 1 and 0.75 or 0.3), V, i == 1 and 0.8 or 0.35)
      s = s .. X.arrow("$\\vec{n}_{" .. x .. "}$", write(m), write(N), "cartpoint", ",pos={0.9 right},dist=0.12")
    end
  end
  return s
end
function X.level(text, z, color, pos, ...) return X.plane(text, "(0,0," .. z .. ")", "(3,0,0)", "(0,3.4,0)", color, pos, ...) end
function X.line(text, p, q, color, more, name)
  local s = ("\\cartSegment[label={%s},color=%s,width=1.2%s]{%s,%s}"):format(text or "none", color or "cartline", more or "", p, q)
  local n = name or name == nil and text and text:match("^%$(%a)%$$")
  if not vec or not n or n == "s" then return s end
  if vec.position then s = s .. X.position(p, "\\vec{p}_{" .. n .. "}") end
  if vec.direction then
    local d = sub(read(q), read(p))
    s = s .. X.arrow("$\\vec{u}_{" .. n .. "}$", p, write(add({ 0, 0, 0 }, d, 1.1 / norm(d))), "cartresult", ",width=1.4")
  end
  return s
end

-- Bezeichnungen ersetzen: names={u=\vec{r}, u_g=\vec{a}, g=k}; index: Name des Objekts am Vektor
local function rename(s, N, index)
  local kept = {}
  local function keep(x) kept[#kept + 1] = x return "\1" .. #kept .. "\2" end
  s = s:gsub("\\vec{(%a)}_{(%a'?)}", function(k, x)
    if N[k .. "_" .. x] then return keep(N[k .. "_" .. x]) end
    return keep((N[k] or "\\vec{" .. k .. "}") .. (index and "_{" .. (N[x] or x) .. "}" or ""))
  end)
  s = s:gsub("\\vec{(%a)}", function(k) return keep(N[k] or "\\vec{" .. k .. "}") end)
  s = s:gsub("label={%$([%a'=_{}%d]+)%$}", function(x) return "label={$" .. x:gsub("%a'?", function(y) return N[y] and keep(N[y]) end) .. "$}" end)
  return (s:gsub("\1(%d+)\2", function(i) return kept[tonumber(i)] end))
end
local known = set "caption,scale,vectors,names,index"
local kinds = { position = 1, direction = 1, normal = 1 }
function X.render(q, command, pictures, words, find)
  local m = C.options(q.opts, known, command)
  local s, err = O.guarded(function()
    local k = trim(q.expr)
    if not words[k] then
      k = find and find(k) or O.fail(command .. ": das Bild '" .. k .. "' gibt es nicht")
    end
    vec, count, origin = nil, 0, false
    local v = m.vectors
    if v and v ~= "false" then
      vec = {}
      if v == true or v == "true" then
        vec = { position = true, direction = true, normal = true, auto = true, many = (k:find("planes") or k:find("plane plane")) ~= nil }
      else
        for _, x in ipairs(list(v)) do
          if not kinds[x] then O.fail("vectors: erwartet wird true, position, direction oder normal, nicht " .. x) end
          vec[x] = true
        end
      end
    end
    local old = vec
    local N, index = C.texts(q.opts, "names"), bool(m.index, true)
    local body = rename(pictures[k](), N, index)
    vec = nil
    local t = ("\\begin{cartscene}[vectors=false,scale=%g]%s\\end{cartscene}\\cartClear{cartZ}"):format(number(m.scale, old and 1 or 0.8, "scale"), body)
    if bool(m.caption, false) then t = "\\begin{tabular}[b]{@{}c@{}}" .. t .. "\\\\ \\footnotesize " .. rename(words[k][q.lang == "en" and 2 or 1], N, index) .. "\\end{tabular}" end
    return t
  end)
  vec = nil
  if not s then C.warn(err) return "\\textbf{??}" end
  return s
end
return X
