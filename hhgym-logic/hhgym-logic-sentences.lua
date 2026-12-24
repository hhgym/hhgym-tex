-- hhgym-logic-sentences.lua -- Aussagen als deutsche und englische Saetze (Bibliothek sentences)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- sentence(q), legend(q), proof(q): LaTeX-Text
-- N.say(ast, saetze, sprache, variante) -> Satz ohne grossen Anfang und Punkt
-- N.read(text, sprache) liest einen Satz: "die Strasse *ist* nass / die Strasse *ist* trocken";
--      das gebeugte Verb steht zwischen Sternen, hinter " / " die Verneinung
-- saetze[i] gehoert zur Variablen i. Verschachteltes steht in Anfuehrungszeichen, damit der Satz
-- nur eine Bedeutung hat.
local N = {}
local K = require("hhgym-base")
local S = require("hhgym-base-expr")
local M = require("hhgym-logic")
local warn, trim = M.warn, K.trim

------------------------------------------------------------------------
-- 1. Einfache Saetze
------------------------------------------------------------------------
local function set(s) local T = {} for w in s:gmatch("%S+") do T[w] = true end return T end
local verbs = {
  de = set("ist sind war waren hat haben kann können wird werden muss müssen darf will soll gilt liegt steht regnet schneit scheint kommt kommen geht gehen lernt schläft spielt"),
  en = set("is are was were am has have can will must may should holds"),
}
local auxiliary = set("is are was were am can will must may should")
local articles = set("der die das ein eine mein meine dein deine sein seine ihr ihre unser unsere jeder jede jedes")
local function join(...)
  local T = {}
  for _, x in ipairs({ ... }) do if x ~= "" then T[#T + 1] = x end end
  return table.concat(T, " ")
end
-- Satz -> { s = vor dem Verb, v = Verb, r = Rest }
local function split(t, language)
  t = trim(t):gsub("%.$", "")
  local s, v, r = t:match("^([^*]-)%*([^*$]+)%*(.*)$")
  if not s then
    local W = {}
    for w in t:gmatch("%S+") do W[#W + 1] = w end
    local at
    for i = 2, #W do if verbs[language][W[i]] then at = i break end end
    if not at then
      at = language == "de" and (#W == 2 and 2 or articles[W[1]:lower()] and 3) or 2
      if #W < at then return { s = t, v = "", r = "" } end
      if language == "de" and #W > 2 then warn("Satz '" .. t .. "': Verb nicht erkannt; mit Sternen markieren, etwa die Tuer *ist* offen") end
    end
    s, v, r = table.concat(W, " ", 1, at - 1), W[at], table.concat(W, " ", at + 1)
  end
  return { s = trim(s), v = trim(v), r = trim(r) }
end
function N.read(text, language)
  local a, b = text:match("^(.-)%s/%s(.*)$")
  local f = split(a or text, language)
  if b then f.no = split(b, language)
  elseif language == "de" then
    local r = f.r:gsub("^ein(%a*)%f[%s]", "kein%1")
    f.no = { s = f.s, v = f.v, r = r ~= f.r and r or join("nicht", f.r) }
  elseif auxiliary[f.v] then f.no = { s = f.s, v = f.v .. " not", r = f.r } end
  return f
end

------------------------------------------------------------------------
-- 2. Zusammengesetzte Saetze
------------------------------------------------------------------------
local function neg(x) return { op = "not", x } end
function N.negated(x) return x.op == "not" and x[1] or neg(x) end
-- seltene Verknuepfungen durch bekannte ersetzen
local function plain(a)
  local o = a.op
  if o == "minus" then return { op = "and", a[1], neg(a[2]) }
  elseif o == "rep" then return { op = "imp", a[2], a[1] }
  elseif o == "nand" then return neg({ op = "and", a[1], a[2] })
  elseif o == "nor" then return neg({ op = "or", a[1], a[2] })
  elseif o == "xnor" then return { op = "iff", a[1], a[2] } end
  return a
end
local function literal(a) return a.op == "set" or a.op == "not" and a[1].op == "set" end
-- Reihe gleicher Verknuepfungen aus einfachen Aussagen
local function flat(a)
  if literal(a) then return true end
  if a.op ~= "and" and a.op ~= "or" then return false end
  for i = 1, 2 do if not literal(a[i]) and not (a[i].op == a.op and flat(a[i])) then return false end end
  return true
end

-- Wortstellung: main "es regnet", sub "(dass) es regnet", inv "(dann) regnet es"
function N.say(a, T, language, variant)
  local de = language == "de"
  local say, quote
  local function simple(f, how)
    if not de or f.v == "" then return join(f.s, f.v, f.r) end
    if how == "sub" then return join(f.s, f.r, f.v)
    elseif how == "inv" then return join(f.v, f.s, f.r) end
    return join(f.s, f.v, f.r)
  end
  function quote(x, how)
    if not de then return "“" .. say(x, "main") .. "” holds" end
    local t = "„" .. say(x, "main") .. "“"
    return how == "sub" and t .. " gilt" or how == "inv" and "gilt " .. t or "es gilt " .. t
  end
  local function title(x) return de and "„" .. say(x, "main") .. "“" or "“" .. say(x, "main") .. "”" end
  local function notthat(x, how)
    local inner = flat(x) and say(x, "sub") or quote(x, "sub")
    if not de then return "it is not the case that " .. inner end
    return (how == "sub" and "es nicht stimmt, dass " or how == "inv" and "stimmt es nicht, dass " or "es stimmt nicht, dass ") .. inner
  end
  local function clause(x, how)      -- in wenn .., dann ..
    x = plain(x)
    if flat(x) or x.op == "not" or x.op == "xor" and how == "sub" and literal(x[1]) and literal(x[2]) then return say(x, how) end
    return quote(x, how)
  end
  function say(x, how, v)
    x = plain(x)
    local o, y, z = x.op, x[1], x[2]
    if o == "set" then return simple(T[x.i], how)
    elseif o == "all" or o == "empty" then
      local s = o == "all" and "$\\top$" or "$\\bot$"
      return de and (how == "inv" and "gilt " .. s or s .. " gilt") or s .. " holds"
    elseif o == "not" then
      if y.op == "set" and T[y.i].no then return simple(T[y.i].no, how) end
      return notthat(plain(y), how)
    elseif o == "and" or o == "or" then
      local function part(p, h)
        p = plain(p)
        if literal(p) or p.op == o then return say(p, h) end
        return quote(p, h)
      end
      if o == "and" and v == 2 then return part(y, how) .. (de and ", aber " or ", but ") .. part(z, how == "inv" and "main" or how) end
      return part(y, how) .. (o == "and" and (de and " und " or " and ") or de and " oder " or " or ") .. part(z, how == "inv" and "main" or how)
    elseif o == "xor" then
      if how == "inv" then return quote(x, how) end
      local function part(p) p = plain(p) return literal(p) and say(p, how) or quote(p, how) end
      return (de and "entweder " or "either ") .. part(y) .. (de and " oder " or " or ") .. part(z)
    elseif how ~= "main" and de then return quote(x, how)
    elseif o == "imp" then
      if v == 2 then return (flat(z) and literal(z) and say(z, "main") or quote(z, "main")) .. (de and ", falls " or " if ") .. clause(y, "sub")
      elseif v == 3 then
        if de then return "nur wenn " .. clause(z, "sub") .. ", " .. (literal(y) and say(y, "inv") or quote(y, "inv")) end
        return (literal(y) and say(y, "main") or quote(y, "main")) .. " only if " .. clause(z, "sub")
      elseif v == 4 then return de and "aus " .. title(y) .. " folgt " .. title(z) or title(y) .. " implies " .. title(z)
      elseif v == 5 then return title(y) .. (de and " ist hinreichend für " or " is sufficient for ") .. title(z)
      elseif v == 6 then return title(z) .. (de and " ist notwendig für " or " is necessary for ") .. title(y) end
      return (de and "wenn " or "if ") .. clause(y, "sub") .. (de and ", dann " or ", then ") .. clause(z, "inv")
    elseif o == "iff" then
      if v == 2 then return title(y) .. (de and " ist gleichwertig zu " or " is equivalent to ") .. title(z) end
      if de then return "genau dann " .. (literal(plain(y)) and say(y, "inv") or quote(y, "inv")) .. ", wenn " .. clause(z, "sub") end
      return (literal(plain(y)) and say(y, "main") or quote(y, "main")) .. " if and only if " .. clause(z, "sub")
    end
  end
  return say(a, "main", variant)
end
-- grosser Anfang, auch nach einem Anfuehrungszeichen, und Punkt
local small = { ["ä"] = "Ä", ["ö"] = "Ö", ["ü"] = "Ü" }
function N.capital(s)
  local q, rest = "", s
  for _, m in ipairs({ "„", "“", "‚", "‘" }) do if s:sub(1, #m) == m then q, rest = m, s:sub(#m + 1) end end
  local two = small[rest:sub(1, 2)]
  if two then return q .. two .. rest:sub(3) end
  return q .. rest:sub(1, 1):upper() .. rest:sub(2)
end
function N.full(s) return N.capital(s) .. "." end

------------------------------------------------------------------------
-- 3. Befehle
------------------------------------------------------------------------
-- Saetze zu den Variablen; ohne Angabe "$A$ gilt"
function N.table(text, names, shown, language)
  local given = type(text) == "string" and K.parse(text).map or {}
  local T, left = {}, {}
  for k in pairs(given) do left[k] = true end
  for i, n in ipairs(names) do
    local s = given[n]
    left[n] = nil
    if s and s ~= true then T[i] = N.read(K.stripbraces(s), language)
    else
      if type(text) == "string" then warn("sentences: Satz zu " .. n .. " fehlt") end
      T[i] = N.read("$" .. shown[i] .. "$" .. (language == "de" and " *gilt*" or " *holds* / $" .. shown[i] .. "$ *does not hold*"), language)
    end
  end
  return T
end
local function read(q)
  local m = M.options(q, true)
  local names = M.variables(m, { q.expr })
  local t, a = M.read(q.expr, names, m.implicit)
  if not a then
    if t then warn("Saetze brauchen einen Ausdruck, keine Zeilennummern") end
    return
  end
  return a, m, N.table(m.sentences, names, M.shown(m, names), q.language), names
end
function N.sentence(q)
  local a, m, T = read(q)
  if not a then return "\\textbf{??}" end
  local v = m.variant and tonumber(m.variant)
  if m.variant and not v then warn("variant: eine Zahl von 1 bis 6") end
  local s = N.say(a, T, q.language, v)
  return q.inline and s or N.full(s)
end
-- "$A$: Es regnet; $B$: .."
function N.legend(q)
  local m = M.options(q, true)
  local given = type(m.sentences) == "string" and K.parse(m.sentences) or { map = {} }
  local names, R = M.list(m.variables), {}
  if #names == 0 then for k in pairs(given.map) do names[#names + 1] = k end table.sort(names) end
  if #names == 0 then warn("logicStatements: sentences={A=.., B=..} fehlt") return "\\textbf{??}" end
  local tex, T = M.shown(m, names), nil
  T = N.table(m.sentences or "", names, tex, q.language)
  for i in ipairs(names) do
    R[i] = "\\logicstatement{$" .. tex[i] .. "$}{" .. N.capital(N.say({ op = "set", i = i }, T, q.language)) .. "}"
  end
  return table.concat(R, "\\logicstatementsep ")
end
-- Beweis als Text: {Behauptung}{Art}{Anfang}{Ende}{Zahl der Schreiblinien, -1: Beweis zeigen}
local kinds = { direct = "direct", contraposition = "indirect", indirect = "indirect", contradiction = "contradiction" }
function N.proof(q)
  local a, m, T = read(q)
  if not a then return "{??}{}{}{}{-1}" end
  local de = q.language == "de"
  local kind = kinds[m.type or "direct"]
  if not kind then warn("type=" .. tostring(m.type) .. " unbekannt; moeglich: direct, indirect, contradiction"); kind = "direct" end
  a = plain(a)
  local imp = a.op == "imp"
  if kind == "indirect" and not imp then warn("type=indirect braucht eine Aussage A \\to B; type=contradiction geht immer"); kind = "contradiction" end
  local function say(x) return N.say(x, T, q.language) end
  local head = ({ direct = de and "Direkter Beweis" or "Direct proof", indirect = de and "Indirekter Beweis" or "Proof by contraposition",
    contradiction = de and "Widerspruchsbeweis" or "Proof by contradiction" })[kind]
  local first, last = "", de and "Damit ist die Behauptung bewiesen." or "This proves the claim."
  -- "Also ist .." braucht die Stellung nach dem Verb: aus wenn .., dann .. gewinnen
  local function so(x)
    if not de then return "Therefore " .. say(x) .. "." end
    local s = N.say({ op = "imp", { op = "empty" }, x }, T, "de")
    return "Also " .. s:match(", dann (.*)$") .. "."
  end
  local assume = de and "Angenommen, " or "Assume that "
  if kind == "contradiction" then
    local no = imp and { op = "and", a[1], N.negated(a[2]) } or N.negated(a)
    first = (de and "Angenommen, die Behauptung ist falsch. Dann gilt: " or "Assume that the claim is false. Then: ") .. N.full(say(no))
    last = de and "Das ist ein Widerspruch. Also gilt die Behauptung." or "This is a contradiction, so the claim holds."
  elseif kind == "indirect" then
    local x, y = N.negated(a[2]), N.negated(a[1])
    first = (de and "Wir zeigen die Kontraposition: " or "We show the contrapositive: ") .. N.full(say({ op = "imp", x, y })) .. " " .. assume .. say(x) .. "."
    last = so(y) .. (de and " Damit gilt die Kontraposition und auch die Behauptung." or " This proves the contrapositive and hence the claim.")
  elseif imp then
    first = assume .. say(a[1]) .. "."
    last = so(a[2]) .. " " .. last
  end
  local lines = M.hidden(m, q) and math.max(1, math.floor(tonumber(m.lines) or 5)) or -1
  return "{" .. N.full(say(a)) .. "}{" .. head .. "}{" .. first .. "}{" .. last .. "}{" .. lines .. "}"
end

return N
