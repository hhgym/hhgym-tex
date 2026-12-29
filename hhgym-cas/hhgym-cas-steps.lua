-- hhgym-cas-steps.lua -- Rechenwege aufschreiben: am Vergleichszeichen ausgerichtet, mit Folgepfeilen und Kommentaren
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local St = require('hhgym-cas-steps')
--   w = St.lines()                     sammelt Zeilen
--     w.put("3x=9", note, label)       Zeile, Umformung hinter dem Strich, Marke am Anfang (statt des Pfeils)
--     w.note("{:}\\,3")                Umformung zur letzten Zeile
--     w.remark("-4<0")                 Bemerkung hinter der letzten Zeile
--     w.comment("Probe:")              Text (mit $..$) zwischen der letzten und der naechsten Zeile, auch mehrere
--     w.show(formel)                   dasselbe als abgesetzte Formel, etwa eine Tabelle
--     w.imply()                        die naechste Zeile folgt nur aus der letzten; sonst sind beide gleichwertig
--     w.open()                         die naechste Zeile steht ohne Pfeil
--     w.rows()                         Liste der Zeilen { s =, note =, label =, remark =, arrow =, before = { .. } }
--   St.tex(rows)                       alignat* mit \intertext;  Zeile mit hidden = true: nur ihr Platz, color = Farbe
--   St.tex(rows, true)                 aligned, auch im Text und in Formeln
--   St.text(rows)                      eine Zeile Text, fuer Tests
--   St.finish(rows, s, o, text)        Ergebnis als letzte Zeile, mit text oder nach w.imply mit "Loesung:" davor
--   St.chain({ "a=b", "a=c" })         Rechnung ohne Umformungen als Zeilen; nil, wenn das nicht geht
--   St.split("x-1=0")                  "x-1", "=0": am ersten Vergleichszeichen der obersten Ebene; ohne eines nil
--   St.word(o, de, en)                 Text ohne \text
local St = {}
local equivalent, implies = "\\Leftrightarrow", "\\Rightarrow"
function St.word(o, de, en) return o and o.lang == "en" and en or de end
function St.lines()
  local L, before, arrow = {}, {}, equivalent
  local w = { L = L }
  function w.put(s, note, label)
    local last = L[#L]
    if last and last.s == s and not label and #before == 0 then last.note = last.note or note return end
    L[#L + 1] = { s = s, note = note, label = label, arrow = #L > 0 and not label and arrow or nil, before = before }
    before, arrow = {}, equivalent
  end
  function w.note(n) if L[#L] then L[#L].note = n end end
  function w.remark(n) if L[#L] then L[#L].remark = n end end
  function w.comment(s) before[#before + 1] = s end
  function w.show(s) before[#before + 1] = { s } end
  function w.imply() arrow, w.oneway = implies, true end
  function w.open() arrow = nil end
  function w.append(rows)                -- Zeilen eines anderen Rechenwegs
    for _, r in ipairs(rows) do L[#L + 1] = r end
  end
  function w.rows() L.oneway = w.oneway L.pending = before return L end
  return w
end
-- Ergebnis s als letzte Zeile; nach einer einseitigen Folgerung oder einem System mit eigenem Text (o.done)
function St.finish(rows, s, o, done)
  local before, last = rows.pending or {}, rows[#rows]
  if last and last.s == s and #before == 0 and not rows.oneway and not done then last.note = nil return rows end
  local own = rows.oneway or done
  if own then before[#before + 1] = done or St.word(o, "Lösung:", "Solution:") end
  rows[#rows + 1] = { s = s, before = before, arrow = #rows > 0 and not own and equivalent or nil }
  rows.pending = nil
  return rows
end
-- Rechnungen a = b = c als Liste von Formeln: gleiche linke Seiten nur einmal; nil bei verschiedenen linken Seiten
function St.chain(T)
  local rows, first = {}, nil
  for i, s in ipairs(T) do
    s = s:gsub("^\\hphantom%b{}", "")
    local l, q = St.split(s)
    first = first or l
    if not l or l ~= "" and l ~= first then return nil end
    if i > 1 then s = q end
    rows[i] = { s = s }
  end
  return rows
end

local relations = { ["\\leq"] = 1, ["\\geq"] = 1, ["\\le"] = 1, ["\\ge"] = 1, ["\\neq"] = 1, ["\\ne"] = 1, ["\\approx"] = 1, ["\\in"] = 1, ["\\notin"] = 1, ["\\equiv"] = 1 }
function St.split(s)
  local depth, i = 0, 1
  while i <= #s do
    local c = s:sub(i, i)
    if c == "\\" then
      local name = s:match("^\\%a+", i) or s:sub(i, i + 1)
      if name == "\\left" or name == "\\begin" then depth = depth + 1
      elseif name == "\\right" or name == "\\end" then depth = depth - 1
      elseif depth == 0 and relations[name] then return s:sub(1, i - 1), s:sub(i) end
      i = i + #name
      if name == "\\left" or name == "\\right" then i = i + 1 end      -- das Klammerzeichen selbst
    else
      if c == "{" or c == "(" or c == "[" then depth = depth + 1 elseif c == "}" or c == ")" or c == "]" then depth = depth - 1
      elseif depth == 0 and (c == "=" or c == "<" or c == ">") then return s:sub(1, i - 1), s:sub(i) end
      i = i + 1
    end
  end
end
function St.tex(rows, inner)
  local T, marks, notes = {}, false, false
  for _, r in ipairs(rows) do marks = marks or r.arrow or r.label notes = notes or r.note end
  for i, r in ipairs(rows) do
    local text = {}
    -- verdeckte Zeilen halten in Bildfolgen den Platz frei
    local function show(s) return s == "" and s or r.hidden and "\\phantom{{}" .. s .. "}" or r.color and "\\textcolor{" .. r.color .. "}{{}" .. s .. "}" or s end
    for _, c in ipairs(r.before or {}) do
      if r.hidden then c = type(c) == "table" and { "\\phantom{" .. c[1] .. "}" } or "\\phantom{" .. c .. "}" end
      if type(c) == "table" then
        text[#text + 1] = inner and "\\noalign{\\vskip\\jot\\hbox{$\\displaystyle " .. c[1] .. "$}\\vskip\\jot}" or "\\intertext{\\hfil$\\displaystyle " .. c[1] .. "$}"
      else text[#text + 1] = inner and "\\noalign{\\vskip\\jot\\hbox{\\strut " .. c .. "}\\vskip\\jot}" or "\\intertext{" .. c .. "}" end
    end
    local l, q = St.split(r.s)
    if not l then l, q = "", r.s:gsub("^%-", "{-}") end
    T[i] = table.concat(text) .. (marks and "&" .. show(r.label or r.arrow or "") .. (i == 1 and "\\quad" or "") .. "&" or "&&") .. (marks and not (i == 1) and "\\quad " or "") .. show(l) .. "&" .. show(q)
      .. (r.remark and show("\\quad(" .. r.remark .. ")") or "") .. (r.note and "&\\qquad&" .. show("\\mid " .. r.note) or "")
  end
  return (inner and "\\begin{alignedat}{3}" or "\\begin{alignat*}{3}") .. table.concat(T, "\\\\") .. (inner and "\\end{alignedat}" or "\\end{alignat*}")
end
function St.text(rows)
  local T = {}
  for i, r in ipairs(rows) do
    local b = {}
    for _, c in ipairs(r.before or {}) do b[#b + 1] = "[" .. (type(c) == "table" and c[1] or c) .. "] " end
    T[i] = table.concat(b) .. (r.label and r.label .. " " or r.arrow == equivalent and "<=> " or r.arrow == implies and "=> " or "") .. r.s .. (r.remark and " (" .. r.remark .. ")" or "") .. (r.note and " | " .. r.note or "")
  end
  return table.concat(T, " ; ")
end
return St
