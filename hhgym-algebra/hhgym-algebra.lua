-- hhgym-algebra.lua -- Rechenkern von hhgym-algebra
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Aufrufe aus TeX (T.run, T.text, T.raw), Zahlen und Achsen: siehe hhgym-base-figure.lua.
-- Teile: -terms (Terme), -plot (Funktionen im Koordinatensystem) und je Bibliothek einer: -equations, -fractions, -systems,
-- -quadratic, -polynomials, -powers, -transcendental, -words, -tiles, -classics.
-- Gerechnet wird in hhgym-cas: -rewrite, -fractions, -powers, -rearrange, -solution, -nonlinear, -equation, -inequality.
--
--   o = T.options(C)              Optionen fuer die Rechenmodule (Sprache, Ausfuehrlichkeit)
--   T.chain(C, L)                 Umformungskette aus Zeilen { s =, law =, info = } mit Gesetzen am Rand
--   T.rows(C, rows)               Zeilen aus hhgym-cas-steps mit Pfeilen
--   T.ask(C, r, err, cmd)         r oder eine lesbare Fehlermeldung
--   T.names(s)                    Namen einer Liste "x, y";  T.assign("x=-2, y=3") -> { x = "-2", y = "3" }, Reihenfolge
--   T.hide(C, i, n, s)            s als Luecke, wenn Zeile i von n eine sein soll (blank)
-- Optionen aller Rechenwege: blank (true, last, laws, steps oder Zeilennummern wie {2,4}), laws, inline, detail
local T = require("hhgym-base-figure").new { prefix = "alg", package = "hhgym-algebra", options = "" }
local E = require("hhgym-cas-expression")
local W = require("hhgym-cas-rewrite")
local St = require("hhgym-cas-steps")
local K = T.K
T.E, T.W, T.St = E, W, St
local warn = T.warn

T.stepkeys = "blank;laws;inline;detail;positive;digits"
function T.options(C)
  local m = C.m
  local o = { lang = C.lang, logic = true }
  if m.detail then
    if m.detail == "more" or m.detail == "less" then o.detail = m.detail elseif m.detail ~= "normal" then warn("detail=" .. tostring(m.detail) .. " unbekannt (less, normal, more)") end
  end
  if m.positive then o.positive = T.list(m.positive) end
  if m.digits then o.digits = T.int(m.digits, 4, 1, 12) end
  return o
end
function T.color(C, s, i) return C.highlight and C.step == i and "\\algnewpart{" .. s .. "}" or s end
function T.failure(cmd, err)
  err = tostring(err):gsub("\nstack traceback.*", "")
  warn("\\" .. cmd .. ": " .. err)
  return "\\textcolor{red}{\\texttt{" .. err:gsub("[\\{}$&#_%%^~]", function(c) return c == "\\" and "\\textbackslash{}" or c == "^" and "\\^{}" or c == "~" and "\\~{}" or "\\" .. c end) .. "}}"
end
-- jeder Textbefehl meldet Rechenfehler als Text an der Stelle
function T.steptext(cmd, keys, f)
  T.textknown[cmd] = T.stepkeys .. ";" .. keys
  T.texts[cmd] = function(m, C, args)
    C.blank = nil
    args[1] = T.trimmed(args[1])
    C.blanks = T.blanks(m.blank)
    local r, err = f(m, C, args)
    if r then return r:find("\\par", 1, true) and "\\algwrap{" .. r .. "}" or r end
    return T.failure(cmd, err)
  end
end
function T.blanks(v)
  if not v or v == "false" then return {} end
  if v == true or v == "true" then return { all = true } end
  local r = {}
  for _, w in ipairs(T.list(v)) do
    if w == "last" or w == "laws" or w == "steps" or w == "notes" then r[w == "notes" and "laws" or w] = true
    elseif tonumber(w) then r[tonumber(w)] = true
    else warn("blank=" .. w .. " unbekannt (last, laws, steps oder Zeilennummern)") end
  end
  return r
end
local function gap(s) return "\\algGap{$\\displaystyle " .. s .. "$}" end
T.gapmath = gap
function T.hidden(C, s) return T.flag(C.m.blank) and "\\algGap{" .. s .. "}" or s end      -- in Zeichnungen
function T.hide(C, i, n, s)
  local b = C.blanks
  if b.all and i > 1 or b.last and i == n or b.steps and i > 1 and i < n or b[i] then return gap(s) end
  return s
end
local function phantom(s) return "\\phantom{" .. s .. "}" end

-- kleine Felder: leer, mit Loesungen rot
function T.small(C, s)
  if not T.flag(C.m.blank) then return s end
  return C.solutions and "\\textcolor{red!80!black}{" .. s .. "}" or ""
end

------------------------------------------------------------------------
-- Ketten a = b = c
------------------------------------------------------------------------
-- Zeilen einer Kette fuer alignedat; label: Text vor der ersten Zeile, offset: schon gezaehlte Schritte, total: alle
function T.chainrows(C, L, label, offset, total, left)
  offset = offset or 0
  local n, show, out = total or #L, T.flag(C.m.laws, true), {}
  for i, x in ipairs(L) do
    local k = i + offset
    local s = T.color(C, i == 1 and not C.blanks[k] and x.s or T.hide(C, k, n, x.s), k)
    local law = ""
    if show and x.law then
      local w = W.law(x.law, { lang = C.lang })
      if x.info then
        if x.law == "common" then w = w .. ": $" .. x.info .. "$"
        elseif x.law == "cancel" then w = w .. (C.lang == "en" and " $" or " mit $") .. x.info .. "$"
        else w = w .. " ($" .. x.info .. "$)" end
      end
      if C.blanks.laws then w = "\\algGap{" .. w .. "}" end
      law = "\\alglawtext{" .. w .. "}"
    end
    local first = i == 1 and not left
    local head = i == 1 and ((label and "\\text{" .. label .. "}\\quad " or "") .. (left or "")) or ""
    local row
    if C.step and k > C.step then
      row = (head ~= "" and phantom(head) or "") .. "&" .. phantom("{}={}" .. x.s)
      law = law ~= "" and phantom(law) or ""
    else row = head .. (first and "&\\hphantom{{}={}}\\mathopen{}" or "&{}" .. (x.rel or "=") .. " ") .. s end
    out[i] = row .. (law ~= "" and "&\\qquad&" .. law or "")
  end
  return out
end
function T.aligned(n, rows)
  local body = "\\begin{alignedat}{2}" .. table.concat(rows, "\\\\[\\alglineskip]") .. "\\end{alignedat}"
  return "\\algStepCount{" .. n .. "}\\algdisplay{\\[" .. body .. "\\]}{" .. body .. "}"
end
function T.chain(C, L, left)
  local n = #L
  if T.flag(C.m.inline) then
    local r = {}
    for i, x in ipairs(L) do if not C.step or i <= C.step then r[#r + 1] = (i > 1 and (x.rel or "=") or left and left .. "=" or "") .. T.color(C, T.hide(C, i, n, x.s), i) end end
    return "\\algStepCount{" .. n .. "}$" .. table.concat(r) .. "$"
  end
  return T.aligned(n, T.chainrows(C, L, nil, 0, n, left))
end

------------------------------------------------------------------------
-- Gleichungen untereinander
------------------------------------------------------------------------
function T.rows(C, rows)
  local n = #rows
  local out = {}
  for i, r in ipairs(rows) do
    local c = {}
    for k, v in pairs(r) do c[k] = v end
    if C.step and i > C.step then c.hidden = true elseif C.highlight and C.step == i then c.color = "algcurrent" end
    if not (r.label and i <= (rows.given or 1)) then
      local h = T.hide(C, i <= (rows.given or 1) and 1 or i, n, "")
      if h ~= "" then
        local l, q = St.split(r.s)
        if l and not r.s:find("\\lor", 1, true) and not r.s:find("\\land", 1, true) then
          local sign = q:match("^\\%a+%s*") or q:sub(1, 1)
          c.s = l .. sign .. gap(q:sub(#sign + 1))
        else c.s = gap(r.s) end
      end
    end
    if r.note then
      if not T.flag(C.m.laws, true) then c.note = nil
      elseif C.blanks.laws then c.note = gap(r.note) end
    end
    out[i] = c
  end
  return "\\algStepCount{" .. n .. "}\\algdisplay{" .. St.tex(out) .. "}{" .. St.tex(out, true) .. "}"
end

------------------------------------------------------------------------
-- Eingaben
------------------------------------------------------------------------
function T.names(s) return T.list(s) end
function T.assign(s)
  local r, order = {}, {}
  for _, it in ipairs(T.list(s)) do
    local k, v = it:match("^%s*([%a_][%w_{}]*)%s*=%s*(.-)%s*$")
    if not k then return nil, "'" .. it .. "' ist keine Angabe wie x=2" end
    k = k:gsub("[{}]", "")
    r[k] = K.stripbraces(v)
    order[#order + 1] = k
  end
  return r, order
end
-- Gleichungen mit Semikolon oder Komma getrennt
function T.equations(s)
  s = K.stripbraces(s)
  local L = {}
  for _, e in ipairs(K.splittop(s, s:find(";") and ";" or ",")) do e = K.trim(e) if e ~= "" then L[#L + 1] = e end end
  return L
end
-- Variable einer Gleichung: die genannte oder die einzige, sonst x
function T.variable(src, name)
  if name and name ~= "" then return name end
  local seen, V = {}, {}
  for _, s in ipairs(require("hhgym-cas-inequality").relations(src)) do
    local t = E.parse(s)
    for _, v in ipairs(t and E.symbols(t) or {}) do if not seen[v] then seen[v] = true V[#V + 1] = v end end
  end
  if seen.x then return "x" end
  return V[1] or "x"
end
function T.vartex(C, x) return E.tex(E.var(x), { lang = C.lang }) end

-- gespeicherte Namen kommen mit einem Komma am Ende an
function T.trimmed(s) return type(s) == "string" and (s:gsub("%s*,%s*$", "")) or s end
local run = T.run
function T.run(q) if q.args then q.args[1] = T.trimmed(q.args[1]) end return run(q) end

T.load("terms,plot")
return T
