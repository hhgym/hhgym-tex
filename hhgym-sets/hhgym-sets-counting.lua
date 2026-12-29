-- hhgym-sets-counting.lua -- Zaehlen mit Mengen: Siebformel (Bibliothek counting)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local X = {}
local T = require("hhgym-sets")
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local warn = K.warner("hhgym-sets")

-- "A, B, -A \cap B" -> {{sign=1, expr="A"}, ..}
local function terms(s)
  local L = {}
  for _, e in ipairs(K.splittop(s)) do
    e = K.stripbraces(e)
    if e ~= "" then
      local g, r = e:match("^([%+%-])%s*(.*)$")
      L[#L + 1] = { sign = g == "-" and -1 or 1, expr = K.stripbraces(r or e) }
    end
  end
  return L
end
-- wie oft ist jeder Bereich gezaehlt?
local function tally(C, L, codes)
  local n = {}
  for c = 0, C.all - 1 do n[c] = 0 end
  for _, t in ipairs(L) do
    local s = codes(C, t.expr)
    if s then for c = 0, C.all - 1 do if s[c] then n[c] = n[c] + t.sign end end end
  end
  return n
end
X.tally = tally
local known = D.set("solution;labels")
function X.draw(q, C, out, h)
  local m, rest = D.split(q.opts, known)
  local n = tally(C, terms(q.args[1]), h.codes)
  local by, far = {}, {}
  for c = 1, C.all - 1 do by[n[c]] = by[n[c]] or {}; by[n[c]][c] = true end
  if n[0] ~= 0 then by[n[0]] = by[n[0]] or {}; by[n[0]][0] = true end
  local V = {}
  for v in pairs(by) do V[#V + 1] = v end
  table.sort(V)
  for _, v in ipairs(V) do
    local G = h.region(C, by[v])
    if #G.pieces > 0 then
      local k = v < 0 and "negative" or v > 3 and "more" or tostring(v)
      h.loops("sets tally,sets tally " .. k .. (q.bw and v > 0 and ",sets tally hatch " .. math.min(v, 4) or ""), G.loops)
    end
  end
  if not K.bool(m.labels, true) then return end
  for c = 0, C.all - 1 do
    if c > 0 or n[0] ~= 0 then
      local G = h.region(C, { [c] = true })
      if #G.pieces > 0 then
        local x, y, d = h.place(C, G.pieces[1])
        local text = "$" .. n[c] .. "$"
        local small, w = h.tight(C, d, text)
        if small then far[#far + 1] = { x, y, w = w, text = text, style = rest }
        else out:node("sets count" .. (rest ~= "" and "," .. rest or ""), { x, y }, text) end
      end
    end
  end
  h.leaders(C, far, "sets count")
end

------------------------------------------------------------------------
-- Siebformel: Bilder und Formel
------------------------------------------------------------------------
local function subsets(N)      -- [k] = Schnitte von k Mengen in lexikographischer Reihenfolge
  local by = {}
  for k = 1, #N do
    by[k] = {}
    local function rec(from, pick)
      if #pick == k then by[k][#by[k] + 1] = table.concat(pick, " \\cap ") return end
      for i = from, #N do pick[#pick + 1] = N[i]; rec(i + 1, pick); pick[#pick] = nil end
    end
    rec(1, {})
  end
  return by
end
local function read(q)       -- Mengen aus "A,B,C" oder aus "A=12, B=.., A \cap B=.."
  local N, seen, counts = {}, {}, false
  local S = require("hhgym-sets-calc-sets")
  for _, it in ipairs(K.parse(q).order) do
    if it.v then counts = true end
    if it.k ~= "all" and it.k ~= "universe" then
      for _, v in ipairs(S.variables(it.k)) do if not seen[v] then seen[v] = true; N[#N + 1] = v end end
    end
  end
  return N, counts and q or nil
end
local function texname(N, e, q) return T.expr("sets={" .. table.concat(N, ",") .. "}", e, q.notation) end
local function bars(N, e, q) return "\\lvert " .. texname(N, e, q) .. "\\rvert " end
-- Formel; mit Anzahlen auch mit Zahlen
function X.formula(str, notation, numbers)
  local N, counts = read(str)
  local q = { notation = notation }
  if #N < 2 or #N > 5 then warn("setsInclusion: zwei bis fuenf Mengen") return "\\text{??}" end
  local by, t, z = subsets(N), {}, {}
  local sc = "sets={" .. table.concat(N, ",") .. "}"
  local sum, ok = 0, counts ~= nil and numbers
  for k, L in ipairs(by) do
    local s = k % 2 == 1 and "+" or "-"
    for _, e in ipairs(L) do
      t[#t + 1] = (#t == 0 and "" or s) .. bars(N, e, q)
      if ok then
        local v = T.value(sc, counts, "", e):match("\\setsnum{(.-)}")
        if v then z[#z + 1] = (#z == 0 and "" or s) .. v; sum = sum + (k % 2 == 1 and 1 or -1) * tonumber(v) else ok = false end
      end
    end
  end
  local text = bars(N, table.concat(N, " \\cup "), q) .. "=" .. table.concat(t, "\\allowbreak ")
  if ok then text = text .. "=\\allowbreak " .. table.concat(z) .. "=\\allowbreak " .. K.fmt(sum, 6) end
  return text
end
local kshow = D.set("steps;columns;formula;solution;scene;labels;separator")
function X.run(q)
  local out = D.output("sets")
  local ok, err = xpcall(function()
    local m, rest = D.split(q.opts, kshow)
    local N, counts = read(q.args[1])
    if #N < 2 or #N > 4 then warn("setsInclusion: zwei bis vier Mengen") return end
    local by = subsets(N)
    local want = {}
    if m.steps and m.steps ~= true then for w in m.steps:gmatch("%d+") do want[tonumber(w)] = true end
    else for k = 1, #N do want[k] = true end end
    local per = math.max(1, math.floor(K.eval(m.columns or "4") or 4))
    local look = m.scene and m.scene ~= true and K.stripbraces(m.scene) or (#N > 3 and "size=1.9,margin=0.45" or "radius=1,margin=0.3")
    local topt = {}
    if m.solution then topt[1] = "solution=" .. tostring(m.solution) end
    if m.labels then topt[#topt + 1] = "labels=" .. tostring(m.labels) end
    if rest ~= "" then topt[#topt + 1] = rest end
    local sofar, i = {}, 0
    local last = 0
    for k in pairs(want) do last = math.max(last, k) end
    out:emit("\\par{\\centering")
    for k, L in ipairs(by) do
      local sign, line = k % 2 == 1 and "+" or "-", {}
      for j, e in ipairs(L) do
        sofar[#sofar + 1] = sign .. e
        line[j] = ((k == 1 and j == 1) and "" or sign) .. bars(N, e, q)
      end
      if want[k] then
        i = i + 1
        -- lange Zeilen umbrechen
        local rows, per2 = {}, k == 1 and 4 or 2
        for j = 1, #line, per2 do rows[#rows + 1] = "$" .. table.concat(line, "", j, math.min(#line, j + per2 - 1)) .. "$" end
        out:emit("\\begin{tabular}[t]{@{}c@{}}\\begin{setsscene}[baseline=(current bounding box.north),sets={" .. table.concat(N, ",") .. "}," .. look .. "]\\setsTally[" .. table.concat(topt, ",") ..
          "]{" .. table.concat(sofar, ",") .. "}\\end{setsscene}\\\\[2pt]" .. table.concat(rows, "\\\\") .. "\\end{tabular}" ..
          (i % per == 0 and k < last and "\\par\\medskip" or k < last and (m.separator and K.stripbraces(m.separator) or "\\quad") or ""))
      end
    end
    out:emit("\\par}")
    if K.bool(m.formula, true) then
      out:emit("{\\centering\\smallskip$" .. X.formula(q.args[1], q.notation, not m.solution or q.solutions) .. "$\\par}")
    end
  end, debug.traceback)
  if not ok then warn("interner Fehler bei " .. q.cmd .. ": " .. tostring(err)); out = D.output("sets") end
  out:write(q)
end
return X
