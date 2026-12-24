-- hhgym-logic-tree.lua -- Wahrheitsbaeume und Resolution als Baum (Bibliothek proofs)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Ein Knoten ist { lines = { {text=, w=, style=}, .. }, kids = {..}, foot = {text=, w=, style=} }; kids[i] kann
-- edge = Stil und label = Text der Kante haben, t.drop den Abstand zu den Kindern. Die Breite der
-- Formeln wird aus den Zeichen geschaetzt, damit das Bild in einem Lauf fertig ist.
local K = require("hhgym-base")
local M = require("hhgym-logic")
local P = require("hhgym-logic-proofs")
local max, min = math.max, math.min
local key = P.key

local line, drop, gap = 0.5, 0.75, 0.35

-- geschaetzte Breite in cm bei \small
local wide = { rightarrow = 0.5, leftarrow = 0.5, leftrightarrow = 0.5, oplus = 0.42, land = 0.36, lor = 0.36, cap = 0.36, cup = 0.36,
  setminus = 0.33, triangle = 0.42, uparrow = 0.33, downarrow = 0.33, neg = 0.22, bot = 0.25, top = 0.25, logicemptyclause = 0.25,
  mathbin = 0, mathrel = 0, mathord = 0, overline = 0, text = 0, mathrm = 0, mathsf = 0 }
local function width(s)
  local w = 0
  s = s:gsub("\\(%a+)", function(c) w = w + (wide[c] or 0.3) return "" end)
  s = s:gsub("\\.", function() w = w + 0.16 return "" end):gsub("[{}%s$_^]", "")
  for c in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    w = w + (c:match("[(),.']") and 0.12 or c:match("%u") and 0.26 or c:match("[=+]") and 0.4 or 0.18)
  end
  return w
end

-- Aussage zerlegen: "alpha"|"beta", Listen der entstehenden Aussagen; nil: Literal
local function neg(x) return { op = "not", x } end
local function split(a)
  local o, x, y = a.op, a[1], a[2]
  if o == "and" then return "alpha", { x, y }
  elseif o == "minus" then return "alpha", { x, neg(y) }
  elseif o == "nor" then return "alpha", { neg(x), neg(y) }
  elseif o == "or" then return "beta", { x }, { y }
  elseif o == "nand" then return "beta", { neg(x) }, { neg(y) }
  elseif o == "imp" then return "beta", { neg(x) }, { y }
  elseif o == "rep" then return "beta", { x }, { neg(y) }
  elseif o == "iff" or o == "xnor" then return "beta", { x, y }, { neg(x), neg(y) }
  elseif o == "xor" then return "beta", { x, neg(y) }, { neg(x), y }
  elseif o == "not" then
    o, x, y = x.op, x[1], x[2]
    if o == "not" then return "alpha", { x }
    elseif o == "all" then return "alpha", { { op = "empty" } }
    elseif o == "and" then return "beta", { neg(x) }, { neg(y) }
    elseif o == "minus" then return "beta", { neg(x) }, { y }
    elseif o == "nor" then return "beta", { x }, { y }
    elseif o == "or" then return "alpha", { neg(x), neg(y) }
    elseif o == "nand" then return "alpha", { x, y }
    elseif o == "imp" then return "alpha", { x, neg(y) }
    elseif o == "rep" then return "alpha", { neg(x), y }
    elseif o == "iff" or o == "xnor" then return "beta", { x, neg(y) }, { neg(x), y }
    elseif o == "xor" then return "beta", { x, y }, { neg(x), neg(y) } end
  end
end

-- Wahrheitsbaum; Ergebnis: Wurzel mit rows = { {ast, number, from} }, closed = {i,j}, model = {[var]=bool}
local function tableau(F)
  local count, event = 0, 0      -- event: Nummer der Zerlegung
  local function clash(a, on)
    if a.op == "empty" then return true end
    return on[key(neg(a))] or a.op == "not" and on[key(a[1])] or a.op == "not" and a[1].op == "all"
  end
  local function grow(node, new, from, on, todo, now)
    local seen = setmetatable({}, { __index = on })
    todo = { table.unpack(todo) }
    local function add(a, src)
      if seen[key(a)] then return end
      count = count + 1
      if count > 400 then error("mehr als 400 Zeilen", 0) end
      local hit = clash(a, seen)
      node.rows[#node.rows + 1] = { ast = a, number = count, from = src, event = now }
      node.event = now
      seen[key(a)] = count
      if hit then node.closed = hit == true and { count } or { hit, count } return true end
      if split(a) then todo[#todo + 1] = { ast = a, number = count } end
    end
    for _, a in ipairs(new) do if add(a, from) then return node end end
    while true do
      local pick, score
      for i, t in ipairs(todo) do
        local kind, x, y = split(t.ast)
        local s
        if kind == "alpha" then s = 100
        else
          local function dead(T)
            for _, a in ipairs(T) do if clash(a, seen) then return 1 end end
            return 0
          end
          local function known(T) for _, a in ipairs(T) do if not seen[key(a)] then return false end end return true end
          s = (known(x) or known(y)) and 200 or 10 * (dead(x) + dead(y)) + 2 - #x
        end
        if not pick or s > score then pick, score = i, s end
      end
      if not pick then
        node.model = {}
        node.event = now
        for k = 1, 16 do
          if seen[tostring(k)] then node.model[k] = true elseif seen["not(" .. k .. ")"] then node.model[k] = false end
        end
        return node
      end
      local t = table.remove(todo, pick)
      local kind, x, y = split(t.ast)
      if score ~= 200 then event = event + 1; now = event end
      if kind == "alpha" then for _, a in ipairs(x) do if add(a, t.number) then return node end end
      elseif score ~= 200 then
        node.kids = { grow({ rows = {}, born = now }, x, t.number, seen, todo, now), grow({ rows = {}, born = now }, y, t.number, seen, todo, now) }
        return node
      end
    end
  end
  return grow({ rows = {} }, F, nil, {}, {}, 0), event
end

-- Anordnung: x der Mitte jedes Knotens; Ergebnis links, rechts relativ zur Mitte
local function place(t)
  local w = 0
  for _, s in ipairs(t.lines) do w = max(w, s.w) end
  if t.foot then w = max(w, t.foot.w) end
  t.left, t.right = -w / 2, w / 2
  if not t.kids then return end
  local x = 0
  for i, k in ipairs(t.kids) do
    place(k)
    if i > 1 then x = x + t.kids[i - 1].right + gap - k.left end
    k.dx = x
  end
  local mid = t.kids[#t.kids].dx / 2
  for _, k in ipairs(t.kids) do
    k.dx = k.dx - mid
    t.left, t.right = min(t.left, k.dx + k.left), max(t.right, k.dx + k.right)
  end
end
-- dir = -1: Kinder unten, 1: Kinder oben
local function draw(out, t, x, y, dir, style)
  for i, s in ipairs(t.lines) do
    if s.text then out:node(s.style or style, { x, y - (i - 1) * line }, "$" .. s.text .. "$") end
    out:track(x - s.w / 2, y - (i - 1) * line - 0.2)
    out:track(x + s.w / 2, y - (i - 1) * line + 0.2)
  end
  local bottom = y - (#t.lines - 1) * line
  if t.foot then
    if t.foot.text then out:node(t.foot.style, { x, bottom - line }, "$" .. t.foot.text .. "$") end
    out:track(x - t.foot.w / 2, bottom - line - 0.2)
    out:track(x + t.foot.w / 2, bottom - line)
  end
  for _, k in ipairs(t.kids or {}) do
    local ky = (dir < 0 and bottom or y) + dir * (t.drop or drop)
    if not t.hide and not k.late then
      local y1, y2 = (dir < 0 and bottom or y) + dir * 0.23, ky - dir * 0.23
      out:line(k.edge or "logic tree branch", { x, y1 }, { x + k.dx, y2 })
      if k.label then out:node("logic edge label", { x + 0.5 * k.dx, (y1 + y2) / 2 }, k.label) end
    end
    draw(out, k, x + k.dx, ky, dir, style)
  end
end

-- mit upto bekommen alle Schritte denselben Ausschnitt
local function frame(out)
  local b = out.bb
  out:emit(("\\path (%s,%s) rectangle (%s,%s);"):format(K.fmt(b[1]), K.fmt(b[2]), K.fmt(b[3]), K.fmt(b[4])))
end
local function trees(q, out)
  local d = P.read(q)
  if not d then return out:node("red", { 0, 0 }, "??") end
  local hide = M.hidden(d.m, q)
  local root
  if q.kind == "tableau" then
    local F = { table.unpack(d.left) }
    if d.right then F[#F + 1] = neg(d.right) end
    local ok, t, events = pcall(tableau, F)
    if not ok then M.warn("logicTableau: " .. t) return out:node("red", { 0, 0 }, "??") end
    local numbers = K.bool(d.m.numbers, true)
    local upto, count = M.upto(d.m, q, events)
    if count ~= "" then out:emit(count) end
    local function dress(x, top)
      x.lines = {}
      for i, r in ipairs(x.rows) do
        local s = d.show(r.ast)
        local w = width(s) + 0.1
        if numbers then
          s = "\\logictreeline{" .. r.number .. "}{" .. s .. "}{" .. (r.from or "") .. "}"
          w = w + 0.25 + (r.from and 0.45 or 0)
        end
        x.lines[i] = { text = r.event <= upto and (not hide or top and not r.from) and s or nil, w = w }
      end
      if #x.lines == 0 then x.lines[1] = { w = 0.2 } end
      x.late = (x.born or 0) > upto
      local done = not hide and (x.event or x.born or 0) <= upto
      if x.closed then
        local s = numbers and table.concat(x.closed, ",") or ""
        x.foot = { text = done and "\\logicclosed{" .. s .. "}" or nil, w = 0.4 + 0.15 * #s, style = "logic tree closed" }
      elseif x.model then
        local T = {}
        for k in ipairs(d.names) do if x.model[k] ~= nil then T[#T + 1] = d.tex[k] .. "=" .. (x.model[k] and 1 or 0) end end
        local s = table.concat(T, ",\\,")
        x.foot = { text = done and "\\logicopen{" .. s .. "}" or nil, w = 0.4 + 0.8 * width(s), style = "logic tree open" }
      end
      x.hide = hide
      for _, k in ipairs(x.kids or {}) do dress(k) end
    end
    dress(t, true)
    root = t
    place(root)
    draw(out, root, 0, 0, -1, "logic tree formula")
    if count ~= "" then frame(out) end
  else
    local r = P.refute(d)
    if not r then return out:node("red", { 0, 0 }, "??") end
    if not r.root then
      M.warn("logicResolutionTree: Es gibt keinen Widerspruch, also keinen Baum")
      return out:node("red", { 0, 0 }, "??")
    end
    local inputs = 0
    for _, c in ipairs(r.rows) do if c.input then inputs = inputs + 1 end end
    local upto, steps = M.upto(d.m, q, #r.rows - inputs)
    if steps ~= "" then out:emit(steps) end
    local count = 0
    local function tree(c)
      count = count + 1
      if count > 200 then error("logicResolutionTree: mehr als 200 Knoten") end
      local s = P.clause(d, c)
      local late = not c.input and c.number - inputs > upto
      local t = { hide = late, lines = { { text = not late and (not hide or c.input) and s or nil, w = width(s) + 0.2 } } }
      if c[1] then t.kids = { tree(c[1]), tree(c[2]) } end
      return t
    end
    root = tree(r.root)
    place(root)
    draw(out, root, 0, 0, 1, "logic tree clause")
    if steps ~= "" then frame(out) end
  end
end
local T = setmetatable({ tableau = tableau, split = split, place = place, draw = draw, width = width }, { __call = function(_, q, out) return trees(q, out) end })
return T
