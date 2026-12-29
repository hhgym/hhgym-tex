-- hhgym-logic-induction.lua -- vollstaendige Induktion: Beweis als Text, Dominosteine als Bild (Bibliothek induction)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- text(q): Beweis; als Funktion (q, out): Bild. Gerechnet wird in hhgym-logic-calc-induction.lua.
local T = {}
local K = require("hhgym-base")
local M = require("hhgym-logic")
local I = require("hhgym-logic-calc-induction")
local E = require("hhgym-cas-expression")
local warn, trim = M.warn, K.trim
local relations = { ["="] = "=", ["<"] = "<", [">"] = ">", ["<="] = "\\leq ", [">="] = "\\geq " }
local order = { "claim", "base", "hypothesis", "goal", "step" }
local function m(s) return "$" .. s .. "$" end

local function whole(v, default, key)
  if v == nil then return default end
  local n = math.tointeger(tonumber(v))
  if not n then warn(key .. ": eine ganze Zahl") end
  return n or default
end
-- Ansatz des Beweises: Liste aus parts oder blank={..}
local function chosen(v, all)
  local S = {}
  if v == nil then for _, k in ipairs(all) do S[k] = true end return S end
  for _, k in ipairs(M.list(v)) do
    local ok
    for _, a in ipairs(order) do ok = ok or a == k end
    if ok then S[k] = true else warn("Teil '" .. k .. "' unbekannt; moeglich: " .. table.concat(order, ", ")) end
  end
  return S
end

function T.text(q)
  local o = M.options(q, true)
  local de = q.language == "de"
  local function word(a, b) return de and a or b end
  local lang = de and "de" or "en"
  local x = type(o.variable) == "string" and trim(o.variable) or "n"
  local c, err = I.read(q.expr, { variable = x, start = whole(o.start, nil, "start"), condition = type(o.condition) == "string" and o.condition or nil,
    recursion = type(o.recursion) == "string" and o.recursion or nil, value = o.value and tostring(o.value), lang = lang })
  if not c then warn("logicInduction: " .. err) return "\\textbf{??}" end
  local function statement(at)             -- A(n) als Formel
    if c.kind == "divides" then return c.d .. "\\mid " .. I.tex(c, "left", at) end
    return I.tex(c, "left", at) .. relations[c.rel] .. I.tex(c, "right", at)
  end
  local extra = c.left.seq and word(" mit ", " with ") .. m(c.left.seq .. "_{" .. c.start .. "}=" .. E.tex(c.left.value, c.o)) .. word(" und ", " and ")
    .. m(I.tex(c, "left", "next") .. "=" .. (I.recursion(c))) or ""
  local cond = type(o.condition) == "string" and word(" und ", " and ") .. m((o.condition:gsub(">=", "\\geq "):gsub(">%s*%f[%d%-%.]", ">"))) or ""
  local from = m(x .. "\\geq " .. c.start)
  local P = {}
  P.claim = word("Für alle natürlichen Zahlen ", "For all integers ") .. from .. cond .. word(" gilt ", ", ") .. m("\\displaystyle " .. statement()) .. extra .. "."

  -- Anfang
  local b, bad = I.base(c)
  if not b then warn("logicInduction: " .. bad) return "\\textbf{??}" end
  local function eq(side, v)
    local a, z = I.tex(c, side, c.start), E.tex(v, c.o)
    return a == z and a or a .. "=" .. z
  end
  local start = word("Für ", "For ") .. m(x .. "=" .. c.start) .. word(" ist ", " we have ")
  if c.kind == "divides" then
    local z = E.tex(b.left, c.o)
    start = start .. m(eq("left", b.left)) .. (b.ok and word(", und ", ", and ") .. m(z .. "=" .. c.d .. "\\cdot " .. ((E.tex(b.left / E.new(c.d), c.o)):gsub("^%-.*$", "(%0)"))) .. word(" ist durch ", " is divisible by ")
      .. m(c.d) .. word(" teilbar.", ".") or word(", und das ist nicht durch ", ", which is not divisible by ") .. m(c.d) .. word(" teilbar.", "."))
  else
    local seq = c.left.seq
    local l = eq("left", b.left)
    start = start .. m("\\displaystyle " .. l) .. word(" und ", " and ") .. m("\\displaystyle " .. eq("right", b.right)) .. "."
    if b.ok and c.rel ~= "=" and b.left:rational() and b.right:rational() then
      start = start .. word(" Es gilt ", " Indeed, ") .. m(E.tex(b.left, c.o) .. relations[c.rel] .. E.tex(b.right, c.o)) .. "."
    elseif b.ok then start = start .. word(" Die Aussage gilt.", " The statement holds.") end
  end
  if not b.ok then
    warn("logicInduction: Die Aussage gilt nicht fuer " .. x .. "=" .. c.start)
    start = start .. " \\logicwrong{" .. word("Die Aussage gilt hier nicht.", "The statement does not hold here.") .. "}"
  end
  P.base = start
  P.hypothesis = word("Für eine Zahl ", "For some number ") .. from .. word(" gelte ", ", let ") .. m("\\displaystyle " .. statement()) .. "."
  P.goal = word("Dann gilt auch ", "Then also ") .. m("\\displaystyle " .. statement("next")) .. "."

  -- Schluss
  if q.own then P.step = "\\logicownstep "
  else
    local L, why, ok, msg = I.step(c)
    if not ok then
      warn("logicInduction: " .. msg .. (L and "" or "; eigener Schluss mit step={..}"))
      local n = I.wrong(c, 12)
      if n and n > c.start then warn("logicInduction: Die Aussage ist fuer " .. x .. "=" .. n .. " falsch") end
    end
    if not L then P.step = "\\logicwritelines{" .. (whole(o.lines, 3, "lines")) .. "}"
    else
      local R = { "\\begin{align*}" .. (L.first or I.tex(c, "left", "next")) }
      for i, r in ipairs(L) do
        local rel = relations[r.rel]
        if r.ia then rel = "\\logicbyhypothesis{" .. rel .. "}" elseif r.wrong then rel = "\\logicnotequal " end
        if i == #L and why and why.left and not why.zero and ok then
          R[#R + 1] = "\\intertext{" .. word("Wegen ", "Since ") .. m(why.left .. "=" .. why.right .. "\\geq 0") .. word(" für ", " for ") .. from .. word(" folgt weiter", " it follows that") .. "}"
        end
        R[#R + 1] = "&" .. rel .. r.tex .. (i < #L and not (i == #L - 1 and why and why.left and not why.zero and ok) and "\\\\" or "")
      end
      R[#R + 1] = "\\end{align*}"
      local s = table.concat(R)
      if c.kind == "divides" and ok then
        local tt, d = m(I.tex(c, "left")), m(c.d)
        if why.even then
          s = s .. word("Eine der aufeinanderfolgenden Zahlen ", "One of the consecutive numbers ") .. m(why.even) .. word(" und ", " and ") .. m(why.odd)
            .. word(" ist gerade, also ist der letzte Summand durch ", " is even, so the last term is divisible by ") .. d .. word(" teilbar. ", ". ")
        elseif why.rest then
          s = s .. word("Der letzte Summand ist durch ", "The last term is divisible by ") .. d .. word(" teilbar; das zeigen die Reste von ", "; this follows by checking the remainders of ") .. m(x)
            .. word(" bei der Division durch ", " on division by ") .. d .. ". "
        end
        s = s .. word("Nach der Induktionsannahme ist ", "By the induction hypothesis ") .. tt .. word(" durch ", " is divisible by ") .. d .. word(" teilbar, also auch ", ", and so is ") .. m(I.tex(c, "left", "next")) .. "."
      elseif not ok then s = s .. "\\logicwrong{" .. word("Der Schluss gelingt nicht.", "The step fails.") .. "}" end
      P.step = s
    end
    if ok and b.ok then
      local k
      P.step, k = P.step:gsub("\\end{align%*}$", function() return "\\tag*{\\logicinductionsign}\\end{align*}" end)
      if k == 0 then P.step = P.step .. "\\logicinductionend{}" end
    end
  end

  -- Ausgabe
  local show = chosen(o.parts, order)
  local hide = {}
  if M.hidden({ blank = o.blank == nil and "false" or type(o.blank) == "string" and (o.blank == "false" and "false" or "true") or o.blank, solution = o.solution }, q) then
    local v = type(o.blank) == "string" and o.blank ~= "true" and o.blank ~= "false" and o.blank or nil
    if v and K.bool(o.solution, false) and q.solutions then v = "" end
    hide = v == "" and {} or chosen(v, { "base", "hypothesis", "goal", "step" })
  end
  local n = whole(o.lines, 3, "lines")
  local names = { claim = word("Behauptung", "Claim"), base = word("Induktionsanfang", "Base case"), hypothesis = word("Induktionsannahme", "Induction hypothesis"),
    goal = word("Induktionsbehauptung", "Induction claim"), step = word("Induktionsschluss", "Induction step") }
  local R, count = {}, 0
  for _, k in ipairs(order) do if show[k] then count = count + 1 end end
  local upto, steps = M.upto(o, q, count)
  count = 0
  for _, k in ipairs(order) do
    if show[k] then
      count = count + 1
      if count <= upto then
        R[#R + 1] = "\\logicinductionpart{" .. names[k] .. "}{" .. (hide[k] and "\\logicwritelines{" .. ((k == "step") and n or 1) .. "}" or P[k]) .. "}"
      end
    end
  end
  return steps .. table.concat(R)
end

------------------------------------------------------------------------
-- Dominosteine: jeder faellt, bis seine Ecke die linke Seite des naechsten beruehrt
------------------------------------------------------------------------
local sin, cos, pi = math.sin, math.cos, math.pi
local function corners(px, w, h, a)
  local function at(u, v) return { px + u * cos(a) + v * sin(a), -u * sin(a) + v * cos(a) } end
  return { at(0, 0), at(-w, 0), at(-w, h), at(0, h) }
end
function T.angles(n, w, h, d, standing, missing)  -- d: Abstand der Drehpunkte; standing: erster stehender Stein
  local A = {}
  for i = n, 1, -1 do
    if missing[i] then A[i] = nil
    elseif i >= standing then A[i] = 0
    elseif i == n or A[i + 1] == nil then A[i] = pi / 2
      -- hinter einer Luecke kann er noch den uebernaechsten beruehren
      if i + 2 <= n and A[i + 2] and h > 2 * d - w then A[i] = math.asin((2 * d - w) / h) end
    else
      local b = A[i + 1]
      local function past(a)               -- Ecke rechts oben hinter der linken Seite des naechsten?
        local x, y = h * sin(a), h * cos(a)
        local bx, by = d - w * cos(b), w * sin(b)
        return (x - bx) * cos(b) - (y - by) * sin(b) > 0
      end
      local lo, hi = 0, pi / 2
      for _ = 1, 50 do local k = (lo + hi) / 2 if past(k) then hi = k else lo = k end end
      A[i] = (lo + hi) / 2
    end
  end
  return A
end
local function dominoes(q, out)
  local o = M.options(q, true)
  local n = math.max(2, math.min(30, whole(o.count, 7, "count")))
  local w, h, d = tonumber(o.thickness) or 0.28, tonumber(o.height) or 1.6, tonumber(o.distance) or 1.1
  if d <= w then warn("distance muss groesser als thickness sein") d = w + 0.5 end
  local missing = {}
  for _, v in ipairs(M.list(o.missing)) do local k = whole(v, nil, "missing") if k and k >= 1 and k <= n then missing[k] = true end end
  local fallen = math.max(0, math.min(n, whole(o.fallen, math.min(3, n), "fallen")))
  local total = n
  for k = 1, n do if missing[k] then total = k - 1 break end end   -- weiter kommt die Kette nicht
  local gap = missing[total + 1] and total + 2 <= n and h > 2 * d - w
  if gap then warn("logicDominoes: Der Stein vor der Luecke erreicht den naechsten; distance vergroessern") end
  local upto, steps = M.upto(o, q, total)
  if steps ~= "" then out:emit(steps) end
  if upto < math.huge then fallen = math.min(total, upto) end
  fallen = math.min(fallen, total)
  local A = T.angles(n, w, h, d, fallen + 1, missing)
  local right = n * d + math.max(0.5, fallen == n and h or 0.5)
  out:line("logic domino floor", { -w - 0.7, 0 }, { right, 0 })
  local first = whole(o.start, 1, "start")
  local names = type(o.labels) == "string" and o.labels ~= "false" and o.labels ~= "true" and M.list(o.labels) or nil
  local shown = K.bool(o.labels == nil and true or names and true or o.labels, true)
  for i = 1, n do
    local px = (i - 1) * d
    if A[i] then out:poly(i > fallen and "logic domino" or "logic domino, logic domino fallen", corners(px, w, h, A[i]), true)
    else out:rect("logic domino missing", px - w, 0, px, h) end
    if shown then out:node("logic domino label", { px - w / 2, -0.3 }, names and (names[i] or "") or "$A(" .. first + i - 1 .. ")$") end
  end
  if K.bool(o.arrows, true) then
    for i = 1, n - 1 do
      local x = (i - 1) * d - w / 2
      local broken = missing[i] or missing[i + 1]
      out:emit("\\draw[logic domino arrow" .. (broken and ", logic domino arrow broken" or "") .. "] " .. out:co({ x + 0.1, -0.55 }) .. " to[bend right=35] " .. out:co({ x + d - 0.1, -0.55 }) .. ";")
    end
    out:track(0, -0.55 - 0.2 * d)
  end
  if K.bool(o.push, true) and not missing[1] and A[1] == 0 then
    out:line("logic domino push", { -w - 0.7, h * 0.85 }, { -w - 0.05, h * 0.85 })
  end
end
return setmetatable(T, { __call = function(_, q, out) return dominoes(q, out) end })
