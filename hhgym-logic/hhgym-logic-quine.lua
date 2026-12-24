-- hhgym-logic-quine.lua -- Quine-McCluskey als Tabellen (Bibliothek karnaugh)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- primes(q): Stufen des Zusammenfassens nebeneinander; cover(q): welcher Primterm
-- erfasst welche Zeile. Beide geben Mathematik ohne $ zurueck. Rechnung: hhgym-base-logic.lua
local Q = {}
local K = require("hhgym-base")
local S = require("hhgym-base-expr")
local L = require("hhgym-base-logic")
local M = require("hhgym-logic")

local function read(q)
  local m = M.options(q, true)
  local names = M.variables(m, { q.expr })
  local n = #names
  if n < 1 or n > 6 then M.warn("Quine-McCluskey: 1 bis 6 Variablen, hier " .. n) return end
  local t = M.read(q.expr, names, m.implicit)
  if not t then return end
  local f = M.free(m, names)
  local cnf = m.form == "cnf"
  local z = cnf and M.negated(t, f) or t
  local d = { m = m, n = n, z = z, f = f, cnf = cnf, tex = M.shown(m, names), names = names, all = t }
  d.nota, d.sym = M.look(m, q, q.expr)
  d.P = L.primes(z, f, n)
  d.number = {}
  for i, p in ipairs(d.P) do d.number[p.mask << n | p.value] = i end
  d.hide = M.hidden(m, q)
  d.rules = m.rules or "lines"
  if d.rules == "booktabs" and not q.booktabs then M.warn("rules=booktabs braucht \\usepackage{booktabs}"); d.rules = "lines" end
  if d.rules ~= "lines" and d.rules ~= "booktabs" and d.rules ~= "none" then
    M.warn("rules=" .. d.rules .. " unbekannt; moeglich: lines, booktabs, none"); d.rules = "lines"
  end
  local need = false
  for c in pairs(z) do if z[c] and not f[c] then need = true end end
  if not need then M.warn("Quine-McCluskey: Es gibt keine Zeile mit dem Wert " .. (cnf and "0" or "1")) return end
  return d
end
local function rows(p, d)
  local R = {}
  for i = 0, (1 << d.n) - 1 do
    local c = L.code(i, d.n)
    if L.covers(p, c) then R[#R + 1] = d.f[c] and "\\logicdontcare{" .. i .. "}" or tostring(i) end
  end
  return table.concat(R, ",")
end
local function frame(d, spec, head, body)
  local bt, ln = d.rules == "booktabs", d.rules == "lines"
  return "\\begin{array}[t]{" .. spec .. "}" .. (bt and "\\toprule " or "") .. head .. "\\\\"
    .. (bt and "\\midrule " or ln and "\\hline " or "") .. body
    .. (bt and "\\\\ \\bottomrule" or "") .. "\\end{array}"
end
local word = { de = { "Einsen", "Zeilen", "Term" }, en = { "ones", "rows", "term" } }

function Q.primes(q)
  local d = read(q)
  if not d then return "\\text{??}" end
  local w = word[q.language] or word.en
  local bar = d.rules == "lines" and "|" or ""
  local T, stages = {}, L.stages(d.z, d.f, d.n)
  local upto, count = M.upto(d.m, q, #stages)
  for s, stage in ipairs(stages) do
    local late = s - 1 > upto
    local first, body, last = s == 1, {}, nil
    for i, p in ipairs(stage) do
      local ones = 0
      for b = 0, d.n - 1 do ones = ones + (p.value >> b & 1) end
      local r = {}
      if first then r[1] = ones ~= last and tostring(ones) or "" end
      r[#r + 1] = rows(p, d)
      for b = 0, d.n - 1 do r[#r + 1] = p.mask >> b & 1 == 0 and "{-}" or tostring(p.value >> b & 1) end
      local k = d.number[p.mask << d.n | p.value]
      r[#r + 1] = p.used and "\\logicused" or "\\logicprime{" .. k .. "}"
      if s > upto and not late then r[#r] = "\\phantom{" .. r[#r] .. "}" end
      if d.hide and not first then for j = 1, #r do r[j] = "\\phantom{" .. r[j] .. "}" end
      elseif d.hide then r[#r] = "\\phantom{" .. r[#r] .. "}" end
      local sep = i == 1 and "" or ones ~= last and (d.rules == "none" and "\\\\[3pt] " or d.rules == "booktabs" and "\\\\ \\midrule " or "\\\\ \\hline ") or "\\\\ "
      last = ones
      body[i] = sep .. table.concat(r, " & ")
    end
    local head = { "\\text{" .. w[2] .. "}" }
    if first then table.insert(head, 1, "\\text{" .. w[1] .. "}") end
    for b = 1, d.n do head[#head + 1] = d.tex[b] end
    head[#head + 1] = ""
    T[s] = frame(d, (first and "c" .. bar or "") .. "l" .. bar .. ("c@{\\;\\,}"):rep(d.n - 1) .. "c" .. bar .. "l", table.concat(head, " & "), table.concat(body))
    if late then T[s] = "\\phantom{" .. T[s] .. "}" end
  end
  return count .. table.concat(T, "\\quad\\, ")
end

function Q.cover(q)
  local d = read(q)
  if not d then return "\\text{??}" end
  local n, w = d.n, word[q.language] or word.en
  local B = M.blocks(d.m, d.all, d.f, d.names)
  local pick = {}
  for i, p in ipairs(B) do
    local k = p.mask << n | p.value
    if d.number[k] then pick[d.number[k]] = i
    else M.warn("\\logicCoverTable: ein Block in blocks ist kein Primterm und fehlt in der Tabelle") end
  end
  local cols, by = {}, {}
  for i = 0, (1 << n) - 1 do
    local c = L.code(i, n)
    if d.z[c] and not d.f[c] then
      cols[#cols + 1] = c; by[c] = 0
      for _, p in ipairs(d.P) do if L.covers(p, c) then by[c] = by[c] + 1 end end
    end
  end
  local head = { "", "\\text{" .. w[3] .. "}" }
  for _, c in ipairs(cols) do head[#head + 1] = tostring(L.index(c, n)) end
  -- Schritte: Kreuze, einzige Kreuze, dann ein Primterm nach dem anderen
  local extra = 1
  for _, k in pairs(by) do if k == 1 then extra = 2 end end
  local upto, count = M.upto(d.m, q, extra + #B)
  local body, colored = {}, K.bool(d.m.colored, false)
  for i, p in ipairs(d.P) do
    local name = "\\logicprime{" .. i .. "}"
    local term = S.tex((d.cnf and L.cnf or L.dnf)({ p }, n), d.tex, d.nota, d.sym)
    if pick[i] and not d.hide and pick[i] + extra <= upto then
      name = "\\logicchosen{" .. name .. "}"
      if colored then term = "\\" .. q.prefix .. "term{" .. (pick[i] - 1) % 7 + 1 .. "}{" .. term .. "}" end
    end
    local r = { name, term }
    for _, c in ipairs(cols) do
      local x = L.covers(p, c) and (by[c] == 1 and upto > 1 and "\\logiconly" or "\\logiccross") or ""
      r[#r + 1] = (d.hide or upto < 1) and x ~= "" and "\\phantom{" .. x .. "}" or x
    end
    body[i] = table.concat(r, " & ")
  end
  local bar = d.rules == "lines" and "|" or ""
  return count .. frame(d, "ll" .. bar .. ("c"):rep(#cols), table.concat(head, " & "), table.concat(body, "\\\\ "))
end

return Q
