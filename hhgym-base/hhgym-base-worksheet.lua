-- hhgym-base-worksheet.lua -- Aufgaben mit Zufallszahlen und Loesungen, Aufgabenblaetter
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local W = require('hhgym-base-worksheet')
--   r = W.dice(seed, salt [, quelle])   r.pick(L), r.int(a, b [, schritt]), r.shuffle(L), r.some(L, k)
--        quelle(seed) liefert eine Funktion fuer Zufallszahlen in [0,1)
--   B = W.new{ stem="wave", tasks=.., warn=.., color="wavesolutioncolor", blank="\\wvblank", .. }
--   B.task(q, out), B.solution(q, out), B.sheet(q, out)   schreiben LaTeX-Text nach out:emit
--        before=".."  LaTeX-Code vor jeder Loesung, style=".." am Anfang ihres Absatzes
--        special={typ=true}: Typen, die nur mit type bzw. types drankommen
--        q = {opts=, args={name}, lang=, solutions=}
-- Eine Aufgabe tasks.<name>(r, en, m, q) gibt zurueck: Text, Bild (LaTeX) oder nil, Liste der
-- Ergebnisse. Ergebnis: W.eq("Groesse=Formel", Wert) oder {label=.., text=..} fuer Worte.
-- Jedes Ergebnis darf part="a)" (Aufgabenteil) und full=".." (fertiger LaTeX-Text der Loesung)
-- haben. r.case ist die Option case. Liste.picture = true: die Loesung zeigt auch das Bild.
local W = {}
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local floor = math.floor

function W.eq(lhs, value)
  local a, b = lhs:match("^(.-)=(.*)$")
  return { sym = a or lhs, formula = b, value = value }
end
local function uniform(seed) local r = require("hhgym-base-num").rng(seed) return function() return r.uniform() end end
function W.dice(seed, salt, source)
  for i = 1, #salt do seed = seed * 31 + salt:byte(i) end
  local z = (source or uniform)(seed % 1000003)
  local r = {}
  function r.pick(L) return L[1 + floor(z() * #L)] end
  function r.int(a, b, st) st = st or 1 return a + st * floor(z() * (floor((b - a) / st + 1e-9) + 1)) end
  function r.shuffle(L)      -- vertauscht L selbst
    for i = #L, 2, -1 do local j = r.int(1, i) L[i], L[j] = L[j], L[i] end
    return L
  end
  function r.some(L, k)      -- k verschiedene Eintraege, L bleibt
    local M = {}
    for i, e in ipairs(L) do M[i] = e end
    r.shuffle(M)
    for i = #M, k + 1, -1 do M[i] = nil end
    return M
  end
  return r
end

local K_task = "type;case;seed;number;picture;blanks;space;points;always"
local K_sheet = D.set("types;n;seed;steps;start;separator")
function W.new(o)
  local B, tasks, warn = {}, o.tasks, o.warn
  local known = D.set(K_task .. (o.keys and ";" .. o.keys or ""))
  local reader = D.reader(o.package)
  local num = reader.num
  local names = {}
  local all = {}
  for k in pairs(tasks) do
    all[#all + 1] = k
    if not (o.special and o.special[k]) then names[#names + 1] = k end
  end
  table.sort(names) table.sort(all)
  B.names = all
  -- Aufgabe nach type (mit case) und seed; ohne type waehlt seed den Typ
  function B.make(m, en, q)
    local seed = floor(num(m.seed, 1))
    local name = m.type and m.type ~= true and K.trim(m.type) or W.dice(seed, "type", o.random).pick(names)
    if not tasks[name] then
      warn("Aufgabentyp '" .. name .. "' unbekannt (" .. table.concat(all, ", ") .. ")")
      return
    end
    local r = W.dice(seed, name, o.random)
    r.case = m.case
    return tasks[name](r, en, m, q)
  end
  function B.task(q, out)
    local m = D.split(q.opts, known)
    local en = q.lang == "en"
    local text, pic, sol = B.make(m, en, q)
    if not text then return end
    local head = ""
    if m.number then head = "\\" .. o.stem .. "TaskHead{" .. (en and "Exercise" or "Aufgabe") .. " " .. tostring(m.number) .. "}" end
    if m.points then
      local p = num(m.points, 1)
      text = text .. "\\hspace*{1em plus 1fill}\\mbox{(" .. K.fmt(p) .. "~" .. (en and (p == 1 and "point" or "points") or (p == 1 and "Punkt" or "Punkte")) .. ")}"
    end
    local where = m.picture or "below"
    if pic and where == "right" then
      out:emit("\\par\\noindent\\begin{minipage}[c]{0.46\\linewidth}" .. head .. text .. "\\end{minipage}\\hfill")
      out:emit("\\begin{minipage}[c]{0.5\\linewidth}\\raggedleft " .. (o.narrow and o.narrow(pic) or pic) .. "\\end{minipage}\\par")
    else
      out:emit("\\par\\noindent " .. head .. text .. "\\par")
      if pic and where ~= "none" then out:emit("{\\centering\\smallskip " .. pic .. "\\par}") end
    end
    if m.blanks and #sol > 0 then
      local L = {}
      for i, e in ipairs(sol) do
        local width = e.width and "[" .. e.width .. "]" or ""
        if e.part and e.text and not e.label then L[i] = "\\mbox{" .. e.part .. "\\enspace}" .. o.blank .. width .. "{" .. e.text .. "}"
        elseif e.text then L[i] = "\\mbox{" .. (e.part and e.part .. "~" or "") .. e.label .. ":\\enspace}" .. o.blank .. width .. "{" .. e.text .. "}"
        elseif e.long then L[i] = "\\mbox{" .. (e.part and e.part .. "~" or "") .. "$" .. e.sym .. "=$\\,}" .. o.blank .. width .. "{$" .. e.value .. "$}"
        else L[i] = "\\mbox{" .. (e.part and e.part .. "~" or "") .. "$" .. e.sym .. "=$\\," .. o.blank .. width .. "{$" .. e.value .. "$}}" end
      end
      out:emit("\\par\\smallskip{\\raggedright\\noindent " .. table.concat(L, "\\quad ") .. "\\par}")
    end
    if m.space and not q.solutions then out:emit("\\vspace{" .. K.stripbraces(m.space) .. "}") end
  end
  function B.solution(q, out)
    local m = D.split(q.opts, known)
    if not (m.always or q.solutions) then return end
    local en, L = q.lang == "en", {}
    local text, pic, sol = B.make(m, en, q)
    if not text then return end
    for i, e in ipairs(sol) do
      L[i] = (e.part and e.part .. "~" or "") .. (e.full or e.text and (e.label and e.label .. ": " or "") .. e.text or "$" .. e.sym .. "=" .. (e.formula and e.formula .. "=" or "") .. e.value .. "$")
    end
    out:emit("\\par" .. (o.before or "") .. "{\\noindent" .. (o.style or "") .. "\\color{" .. o.color .. "}" .. (en and "Solution" or "Lösung") ..
      (m.number and " " .. tostring(m.number) or "") .. ": " .. table.concat(L, o.separator or ", "))
    if #sol == 0 and q.solutions then out:emit(en and "see the picture." or "siehe Bild.") end
    if pic and not q.solutions and (#sol == 0 or sol.picture) then
      out:emit("\\par\\hhgymset{solutions=true}\\normalcolor\\centering " .. pic)
    end
    out:emit("\\par}")
  end
  function B.sheet(q, out)
    local m, rest = D.split(q.opts, K_sheet)
    local L = m.types and m.types ~= true and K.splittop(K.stripbraces(m.types)) or {}
    local n = floor(num(m.n, #L > 0 and #L or 4))
    local seed, start = floor(num(m.seed, 1)), floor(num(m.start, 1))
    local name = K.trim(q.args[1])
    if #L == 0 then
      -- ohne types: alle Typen in zufaelliger Reihenfolge
      for i, k in ipairs(names) do L[i] = k end
      W.dice(seed, "sheet", o.random).shuffle(L)
    end
    for i = 1, n do
      local s = "{" .. name .. "-" .. i .. "}"
      out:emit("\\" .. o.stem .. "Task[number=" .. (start + i - 1) .. ",type=" .. K.trim(L[(i - 1) % #L + 1]) .. ",seed=" .. (seed + i - 1) ..
        "," .. rest .. "]" .. s)
      if m.steps then out:emit("\\" .. o.stem .. "Solution" .. s) end
      if i < n then out:emit("\\" .. o.stem .. "sheetsep") end
    end
  end
  return B
end

return W
