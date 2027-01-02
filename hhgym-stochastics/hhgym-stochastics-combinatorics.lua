-- hhgym-stochastics-combinatorics.lua -- Bibliothek combinatorics: Abzaehlen im Bild
-- Copyright (C) 2026, 2027. LPPL 1.3c oder spaeter.
--
-- Z.run(q) schreibt ein Bild; q wie in hhgym-stochastics.lua, dazu arg = Inhalt des Pflichtarguments.
-- Neues Bild: keys("<cmd>", "<optionen>") und function Z.draw_<cmd>(q, m, o). Jedes Bild kennt
--   reveal (Schritte aus o:stage) und gaps: Zahlen mit m.gap("42") ausgeben.
local Z = {}
local X = require("hhgym-stochastics-experiments")
local Y = require("hhgym-stochastics-calc-counting")
local M = require("hhgym-stochastics")
local K = require("hhgym-base")
local P = require("hhgym-stochastics-calc-probability")
local C = require("hhgym-cas-combinatorics")
local D = require("hhgym-base-draw")
local T = X.tools
local warn, hue, decimal, width = M.warn, M.hue, M.decimal, M.width
local strip, trim, list, bool, fmt = K.stripbraces, K.trim, P.list, K.bool, K.fmt
local num, whole, items, text, read, scope = T.num, T.whole, T.items, T.text, T.read, T.scope
local max, min, floor, ceil = math.max, math.min, math.floor, math.ceil
local sin, cos, pi, sqrt = math.sin, math.cos, math.pi, math.sqrt
local function f4(x) return fmt(x, 4) end
local function keys(cmd, s) T.keys(cmd, "reveal;gaps;" .. s) end

------------------------------------------------------------------------
-- 1. Gemeinsame Teile
------------------------------------------------------------------------
local function big(m, x, lim) return Y.plain(x, lim or 12, m.de) end
-- "=720", die Zahl als moegliche Luecke
local function eq(m, x, lim)
  local a, b = Y.bignum(x, lim or 12, m.de)
  return b and "\\approx " .. m.gap(b) or "=" .. m.gap(a)
end
local function say(m, de, en) return m.de and de or en end
local function paint(m, i, name) return strip(name and m.map[name] or m.map[i] or hue(i)) end
local function ink(c) return T.dark[c] and "white" or "black" end
-- Elemente: items= oder die ersten n Buchstaben (ab 27 Zahlen)
local function elements(m, n)
  local I = type(m.items) == "string" and items(m.items) or {}
  n = n or #I
  for i = #I + 1, n do I[i] = n <= 26 and string.char(64 + i) or tostring(i) end
  return I
end
-- ein Element als Kugel, Buchstabe oder Person vom Radius r
local shapes = D.set("balls;letters;persons")
local function shape(m, default)
  local s = m.show or default or "balls"
  if not shapes[s] then error("show=" .. tostring(s) .. " unbekannt (balls, letters, persons)", 0) end
  return s
end
local function token(o, m, kind, x, y, r, s, c, extra)
  local show = bool(m.labels, true) and s and s ~= ""
  local function label(dx, dy, color, k) o:node("stoch token label, scale=" .. f4(k * min(1, 3.2 * r / max(0.2, width(s)))) .. ", text=" .. color, { x + dx, y + dy }, text(s)) end
  extra = extra and ", " .. extra or ""
  if kind == "letters" then
    if s then o:node("stoch token label, scale=" .. f4(r / 0.17) .. ", text=" .. c .. extra, { x, y }, text(s)) end
    o:track(x - r, y - r) o:track(x + r, y + r)
  elseif kind == "persons" then
    o:emit("\\path[stoch token, fill=" .. c .. extra .. "] " .. o:co { x - 0.85 * r, y - r } .. " arc[start angle=180, end angle=0, x radius=" .. f4(0.85 * r) .. ", y radius=" .. f4(1.15 * r) .. "] -- cycle;")
    o:emit("\\path[stoch token, fill=" .. c .. extra .. "] " .. o:co { x, y + 0.55 * r } .. " circle[radius=" .. f4(0.45 * r) .. "];")
    o:track(x, y + r)
    if show then label(0, -0.5 * r, ink(c), r / 0.3) end
  else
    o:emit("\\path[stoch token, fill=" .. c .. extra .. "] " .. o:co { x, y } .. " circle[radius=" .. f4(r) .. "];")
    o:track(x - r, y - r) o:track(x + r, y + r)
    if show then label(0, 0, ink(c), r / 0.22) end
  end
end
local function dots(o, x, y) o:node("stoch result", { x, y }, "$\\dots$") end
local function math_(s) return "$" .. s .. "$" end
local function display(s) return "$\\displaystyle " .. s .. "$" end
-- Menge als Formel
local function setof(l, m) return "\\{" .. table.concat(l, m.de and ";" or ",") .. "\\}" end
-- Tabelle aus Texten: cols/rows Breiten und Hoehen; liefert Mittelpunkte
local function cells(o, x0, y0, W, H)
  local function cx(j) local x = x0 for i = 1, j - 1 do x = x + W[i] end return x + W[j] / 2 end
  local function cy(i) local y = y0 for k = 1, i - 1 do y = y - H[k] end return y - H[i] / 2 end
  local R, B = x0, y0
  for _, w in ipairs(W) do R = R + w end
  for _, h in ipairs(H) do B = B - h end
  local function frame()                -- erste Zeile und erste Spalte sind der Kopf
    local x, y = x0, y0
    for j = 1, #W - 1 do x = x + W[j] o:line(j == 1 and "stoch table rule" or "stoch table line", { x, y0 }, { x, B }) end
    for i = 1, #H - 1 do y = y - H[i] o:line(i == 1 and "stoch table rule" or "stoch table line", { x0, y }, { R, y }) end
    o:rect("stoch table frame", x0, y0, R, B)
  end
  return cx, cy, frame, R, B
end
local function shade(o, c, x, y, w, h) o:emit("\\path[stoch highlight cell, fill=" .. c .. "] " .. o:co { x - w / 2 + 0.05, y + h / 2 - 0.05 } .. " rectangle " .. o:co { x + w / 2 - 0.05, y - h / 2 + 0.05 } .. ";") end
local function repeated(s, n) local L = {} for i = 1, n do L[i] = s end return L end

------------------------------------------------------------------------
-- 2. Urnenmodell
------------------------------------------------------------------------
local four = { { true, true }, { true, false }, { false, true }, { false, false } }
local function wanted(m)                 -- Faelle nach order= und repetition=
  local L = {}
  for _, c in ipairs(four) do
    if (m.order == nil or bool(m.order, true) == c[1]) and (m.repetition == nil or bool(m.repetition, true) == c[2]) then L[#L + 1] = c end
  end
  return L
end
keys("urnmodel", "n;k;order;repetition;items;columns;terms;parts")
function Z.draw_urnmodel(q, m, o)
  m.n = m.n or (type(m.items) ~= "string" and "4") or tostring(#items(m.items))
  m.k = m.k or "2"
  local n, k = Y.need(m)
  if n < 1 or n > 12 then error("das Urnenmodell zeichnet 1 bis 12 Kugeln; die Anzahlen zeigt \\stochCountingTable", 0) end
  local I, L = elements(m, n), wanted(m)
  local show = D.set(";urn;results;formula;")
  if type(m.parts) == "string" then
    show = {}
    for _, p in ipairs(list(m.parts)) do
      if p ~= "urn" and p ~= "results" and p ~= "formula" then error("parts=" .. p .. " unbekannt (urn, results, formula)", 0) end
      show[p] = true
    end
  end
  local cols = whole(m, "columns", min(2, #L), 1, 4)
  local terms = whole(m, "terms", 24, 1, 400)
  local square = k == 2 and n <= 6
  -- Ergebnisse jedes Falls
  local R, high, wide = {}, 1.9, 0
  for i, c in ipairs(L) do
    local r = {}
    if show.results then
      if square then r.w, r.h = n * 0.52, n * 0.52
      else
        r.list, r.cut = C.list(I, k, c[1], c[2], terms)
        local w = 0
        for j, l in ipairs(r.list) do r.list[j] = Y.selection(l, c[1], c[2], m) w = max(w, width(r.list[j])) end
        w = max(w + 0.18, 0.5)
        r.cols = max(1, min(floor(3.9 / w), max(1, #r.list)))
        r.step, r.w, r.h = w, r.cols * w, (ceil((#r.list + (r.cut and 1 or 0)) / r.cols)) * 0.42
      end
    else r.w, r.h = 0, 0 end
    R[i], high, wide = r, max(show.urn and 1.9 or 0, high * (show.urn and 1 or 0), r.h, i > 1 and high or 0), max(wide, r.w)
  end
  local uw = show.urn and 2.3 or 0
  local digits = #big(m, C.count(n, k, true, true))
  local W = max(uw + wide + (wide > 0 and 0.55 or 0.2), 6.6, 3.2 + 0.12 * digits)
  local H = 0.75 + high + (show.formula and 1.05 or 0.15)
  for i, c in ipairs(L) do
    o:stage(i)
    local x0, y0 = ((i - 1) % cols) * (W + 0.25), -((i - 1) // cols) * (H + 0.25)
    o:rect("stoch panel", x0, y0, x0 + W, y0 - H)
    local a, b = Y.names(c[1], c[2], m.de)
    o:node("stoch panel head, name=" .. o.name .. "-" .. i, { x0 + W / 2, y0 - 0.33 }, a .. ", " .. b)
    local mid = y0 - 0.65 - high / 2
    if show.urn then
      -- gezogene Kugeln: bei fester Reihenfolge nummerierte Plaetze; ohne Wiederholung fehlen sie in der Urne
      local r, x, y = 0.19, x0 + 1.2, mid - 0.9
      local per = n <= 4 and 2 or n <= 9 and 3 or 4
      local rowsn = ceil(n / per)
      local w, h = per * 0.46 + 0.12, max(0.95, rowsn * 0.44 + 0.15)
      local t = min(k, 4)
      for j = 1, n do
        local gone = not c[2] and j <= t
        local bx, by = x + ((j - 1) % per - (per - 1) / 2) * 0.46, y + 0.27 + ((j - 1) // per) * 0.42
        if gone then o:emit("\\path[stoch token, stoch taken] " .. o:co { bx, by } .. " circle[radius=" .. r .. "];")
        else token(o, m, "balls", bx, by, r, I[j], paint(m, j, I[j])) end
      end
      o:run("stoch urn", { { x - w / 2, y + h }, { x - w / 2, y }, { x + w / 2, y }, { x + w / 2, y + h } })
      local yy = y + h + 0.42
      for j = 1, t do
        local e = c[2] and (j == t and j > 1 and 1 or j) or j
        e = min(e, n)
        local bx = x + (j - (t + 1) / 2) * 0.48
        token(o, m, "balls", bx, yy, r, I[e], paint(m, e, I[e]))
        if c[1] then o:node("stoch off, font=\\tiny", { bx, yy + 0.3 }, j .. (m.de and "." or "")) end
      end
      if k > t then dots(o, x + (t + 1) / 2 * 0.48, yy) end
      if not c[1] then for _, s in ipairs { -1, 1 } do o:node("inner sep=0pt", { x + s * (t / 2 * 0.48 + 0.08), yy }, s < 0 and "$\\{$" or "$\\}$") end end
    end
    if show.results then
      local r = R[i]
      local x1, y1 = x0 + uw + (W - uw - r.w) / 2, mid + r.h / 2
      if square then
        for a1 = 1, n do for b1 = 1, n do
          local hit = (c[2] or a1 ~= b1) and (c[1] or a1 <= b1)
          local x, y = x1 + (b1 - 0.5) * 0.52, y1 - (a1 - 0.5) * 0.52
          o:rect(hit and "stoch counted, fill=" .. paint(m, a1, I[a1]) or "stoch uncounted", x - 0.26, y + 0.26, x + 0.26, y - 0.26)
          local s = T.outcome({ I[a1], I[b1] }, m):gsub("^%((.*)%)$", "%1")
          if hit then o:node("stoch token label, scale=" .. f4(min(1, 0.46 / max(0.2, width(s) * 0.85))), { x, y }, math_(s)) end
        end end
      else
        for j = 1, #r.list + (r.cut and 1 or 0) do
          o:node("stoch result", { x1 + ((j - 1) % r.cols + 0.5) * r.step, y1 - ((j - 1) // r.cols + 0.5) * 0.42 }, math_(r.list[j] or "\\dots"))
        end
      end
    end
    if show.formula then
      local g, f = Y.formula(n, k, c[1], c[2])
      o:node("stoch result", { x0 + W / 2, y0 - H + 0.52 }, display(g == "0" and "0" or g .. "=" .. f .. eq(m, C.count(n, k, c[1], c[2]))))
    end
  end
end

keys("selections", "n;k;order;repetition;items;word;show;labels;groups;columns;terms;result")
function Z.draw_selections(q, m, o)
  local kind, r = shape(m), 0.2
  local terms = whole(m, "terms", 60, 1, 400)
  local groups, G, caption, cut = bool(m.groups, false), {}, nil, nil
  local function tok(name, i) return { name, i } end
  if type(m.word) == "string" then
    local n, L, v, f, counts = Y.word(m)
    if groups then                      -- gleiche Buchstaben mit Nummern unterscheiden
      local per = (C.factorial(n) // v):number()
      if n > 6 then error("groups: Woerter bis 6 Buchstaben", 0) end
      local W
      W, cut = C.words(counts, max(1, terms // per))
      for _, w in ipairs(W) do
        local variants = { {} }
        for i, l in ipairs(L) do
          local I = {} for j = 1, l[2] do I[j] = j end
          local new = {}
          for _, a in ipairs(variants) do for _, p in ipairs((C.list(I, l[2], true, false))) do
            local b = { table.unpack(a) } b[i] = p new[#new + 1] = b
          end end
          variants = new
        end
        local g, name = {}, {}
        for _, i in ipairs(w) do name[#name + 1] = L[i][1] end
        for _, a in ipairs(variants) do
          local s, at = {}, {}
          for _, i in ipairs(w) do
            at[i] = (at[i] or 0) + 1
            s[#s + 1] = tok(counts[i] > 1 and "$" .. L[i][1] .. "_" .. a[i][at[i]] .. "$" or L[i][1], i)
          end
          g[#g + 1] = s
        end
        g.name = "\\text{" .. table.concat(name) .. "}"
        G[#G + 1] = g
      end
    else
      local W
      W, cut = C.words(counts, terms)
      G[1] = {}
      for _, w in ipairs(W) do local s = {} for j, i in ipairs(w) do s[j] = tok(L[i][1], i) end G[1][#G[1] + 1] = s end
    end
    caption = f .. eq(m, v)
  else
    m.n = m.n or (type(m.items) ~= "string" and "4") or tostring(#items(m.items))
    m.k = m.k or "2"
    local n, k = Y.need(m)
    if k < 1 then error("k muss mindestens 1 sein", 0) end
    local I, J = elements(m, n), {}
    for i = 1, n do J[i] = i end
    local rep, order = bool(m.repetition, false), bool(m.order, false)
    local function row(l) local s = {} for j, i in ipairs(l) do s[j] = tok(I[i], i) end return s end
    if groups then
      local S, left = nil, terms
      S, cut = C.list(J, k, false, rep, 400)
      for _, l in ipairs(S) do
        local count, at, L = {}, {}, {}
        for _, i in ipairs(l) do if not at[i] then L[#L + 1] = i count[#L] = 0 at[i] = #L end count[at[i]] = count[at[i]] + 1 end
        local W = C.words(count, 400)
        if #W > left and #G > 0 then cut = true break end
        left = left - #W
        local g, name = {}, {}
        for _, w in ipairs(W) do local s = {} for j, i in ipairs(w) do s[j] = L[i] end g[#g + 1] = row(s) end
        for j, i in ipairs(l) do name[j] = text(I[i]):gsub("^%$(.*)%$$", "%1") end
        g.name = setof(name, m)
        G[#G + 1] = g
      end
      local all, v = C.count(n, k, true, rep), C.count(n, k, false, rep)
      if rep then caption = m.gap(big(m, all)) .. "\\text{ " .. say(m, "Ergebnisse", "outcomes") .. ", }" .. m.gap(big(m, v)) .. "\\text{ " .. say(m, "Gruppen", "groups") .. "}"
      else caption = "\\frac{" .. big(m, all) .. "}{" .. k .. "!}" .. eq(m, v) end
    else
      local S
      S, cut = C.list(J, k, order, rep, terms)
      G[1] = {}
      for i, l in ipairs(S) do G[1][i] = row(l) end
      if order and not m.columns then m.auto = C.count(n, k, true, rep):number() / n end
      local _, f = Y.formula(n, k, order, rep)
      caption = f == "0" and "0" or f .. eq(m, C.count(n, k, order, rep))
    end
  end
  local k = #(G[1] and G[1][1] or {})
  if k == 0 then error("hier gibt es keine Auswahl", 0) end
  local sw = k * (2 * r + 0.03)            -- Breite einer Auswahl
  local dx, dy = sw + 0.28, 2 * r + 0.22
  local low = 0
  local function selection(x, y, s) for j, t in ipairs(s) do token(o, m, kind, x + (j - 0.5) * (2 * r + 0.03), y, r, t[1], paint(m, t[2], t[1])) end end
  if not groups then
    local N = #G[1] + (cut and 1 or 0)
    local fit = max(1, floor(13.2 / dx))
    local cols = whole(m, "columns", nil, 1)
    if not cols then
      cols = m.auto and m.auto <= fit and floor(m.auto) or min(fit, ceil(sqrt(N * 1.6 * dy / dx)))
    end
    for i = 1, N do
      local x, y = ((i - 1) % cols) * dx, -((i - 1) // cols) * dy
      if G[1][i] then selection(x, y, G[1][i]) else dots(o, x + sw / 2, y) end
      low = y
    end
    m.wide = min(N, cols) * dx - 0.28
  else
    local most, lw = 0, 0
    for _, g in ipairs(G) do most, lw = max(most, #g), max(lw, width(g.name) + 0.25) end
    local inner = min(most, max(1, floor((6.4 - lw) / dx)))
    if most > inner then while most % inner ~= 0 do inner = inner - 1 end end     -- volle Zeilen
    local gw, rows = lw + inner * dx + 0.1, ceil(most / inner)
    local gh = rows * dy + 0.16
    local cols = whole(m, "columns", min(#G, max(1, floor(13.4 / (gw + 0.2))), max(1, ceil(sqrt(#G * 1.5 * gh / gw)))), 1)
    for i, g in ipairs(G) do
      local x, y = ((i - 1) % cols) * (gw + 0.2), -((i - 1) // cols) * (gh + 0.18)
      o:stage(1)
      for j, s in ipairs(g) do selection(x + lw + ((j - 1) % inner) * dx + 0.1, y - 0.19 - r - ((j - 1) // inner) * dy, s) end
      o:stage(2)
      o:rect("stoch group", x, y, x + gw, y - gh)
      o:node("stoch group label, name=" .. o.name .. "-" .. i, { x + lw / 2 + 0.03, y - gh / 2 }, math_(g.name))
      low = y - gh + 0.2
    end
    if cut then dots(o, (min(#G, cols) * (gw + 0.2)) / 2, low - 0.4) low = low - 0.4 end
    m.wide = min(#G, cols) * (gw + 0.2) - 0.2
  end
  if bool(m.result, true) then o:stage(3) o:node("stoch result, anchor=north", { m.wide / 2, low - r - 0.12 }, display(caption)) end
end

keys("countingtable", "n;k;order;repetition")
function Z.draw_countingtable(q, m, o)
  local n, k = Y.need(m)
  local W, H, w0, h0 = 4.7, 1.35, 3, 0.75
  local digits = 0
  for _, c in ipairs(four) do digits = max(digits, #tostring(C.count(n, k, c[1], c[2]))) end
  W = max(W, 3.1 + 0.2 * #tostring(n) + 0.1 * #tostring(k) + 0.225 * min(digits, 12))
  local cx, cy, frame = cells(o, 0, 0, { w0, W, W }, { h0, H, H })
  for i, a in ipairs { true, false } do
    o:stage(1)
    o:node("stoch head", { cx(1), cy(i + 1) }, (Y.names(a, true, m.de)))
    for j, b in ipairs { true, false } do
      o:stage(1)
      if i == 1 then o:node("stoch head", { cx(j + 1), cy(1) }, (select(2, Y.names(true, b, m.de)))) end
      o:stage(2 * i + j - 1)
      if (m.order ~= nil or m.repetition ~= nil) and (m.order == nil or bool(m.order, true) == a) and (m.repetition == nil or bool(m.repetition, true) == b) then
        shade(o, paint(m, m.map[1] and 1 or 2), cx(j + 1), cy(i + 1), W, H)
      end
      local g, f = Y.formula(n, k, a, b)
      o:node("stoch cell, name=" .. o.name .. "-" .. i .. "-" .. j, { cx(j + 1), cy(i + 1) }, display(g == "0" and "0" or g .. "=" .. f .. eq(m, C.count(n, k, a, b))))
    end
  end
  o:stage(1)
  frame()
end

keys("choice", "n;k;order;repetition;examples")
function Z.draw_choice(q, m, o)
  local n, k
  if m.n then n, k = Y.need(m) end
  local yes, no = say(m, "ja", "yes"), say(m, "nein", "no")
  local a, b
  if m.order ~= nil then a = bool(m.order, true) end
  if m.repetition ~= nil then b = bool(m.repetition, true) end
  local w = 3.55
  local function box(style, x, y, s, name, on) o:node(style .. (on and ", stoch chosen" or "") .. ", name=" .. o.name .. "-" .. name, { x, y }, s) end
  local function edge(p, r, s, on)
    o:emit("\\draw[stoch choice edge" .. (on and ", stoch chosen" or "") .. "] (" .. o.name .. "-" .. p .. ") -- node[stoch choice label] {" .. s .. "} (" .. o.name .. "-" .. r .. ");")
  end
  local ex = bool(m.examples, true)
  local E = m.de and { "Zahlenschloss", "Siegerehrung", "Eisbecher", "Lotto" } or { "combination lock", "medal ceremony", "ice cream cup", "lottery" }
  box("stoch question", 0, 0, say(m, "Kommt es auf die\\\\ Reihenfolge an?", "Does the order\\\\ matter?"), "order", a ~= nil)
  for i, x in ipairs { -w, w } do
    o:stage(2)
    local on = a == (i == 1)
    box("stoch question", x, -1.75, say(m, "Darf sich ein Element\\\\ wiederholen?", "May an element occur\\\\ several times?"), i, on)
    edge("order", i, i == 1 and yes or no, on)
    for j, d in ipairs { -w / 2, w / 2 } do
      o:stage(3)
      local c = { i == 1, j == 1 }
      local g, f = Y.formula(n or 9, k or 5, c[1], c[2])
      if not n then g = ({ { "n^k", "\\frac{n!}{(n-k)!}" }, { "\\binom{n+k-1}{k}", "\\binom{n}{k}" } })[i][j] end
      local v = n and C.count(n, k, c[1], c[2])
      local s = display(n and (f == "0" and "0" or f .. eq(m, v)) or m.gap(g))
      if ex then s = s .. "\\\\[2pt]{\\footnotesize " .. E[2 * i + j - 2] .. "}" end
      box("stoch answer", x + d, -3.75, s, i .. "-" .. j, on and b == c[2])
      edge(i, i .. "-" .. j, j == 1 and yes or no, on and b == c[2])
    end
  end
end

------------------------------------------------------------------------
-- 3. Zaehlprinzipien
------------------------------------------------------------------------
keys("boxes", "names;result;contents")
-- Kaestchenmodell: ein Kasten je Stelle mit der Zahl der Moeglichkeiten
function Z.draw_boxes(q, m, o)
  local L = items(q.arg)
  if #L == 0 then error("\\stochBoxes{5,4,3} braucht Zahlen", 0) end
  local cap = m.names and list(m.names) or {}
  local con = m.contents and list(m.contents) or {}
  local w = 0.8
  for i, s in ipairs(L) do w = max(w, width(s) + 0.4, width(cap[i] or "") * 0.85 + 0.05, width(con[i] or "") + 0.4) end
  local gap, all = 0.45, true
  local function count(s) return s:match("^%d+$") and m.gaps and "$" .. m.gap(s) .. "$" or text(s) end
  for i, s in ipairs(L) do
    o:stage(i)
    local x = (i - 1) * (w + gap)
    o:emit("\\path[stoch box] " .. o:co { x - w / 2, -0.4 } .. " rectangle " .. o:co { x + w / 2, 0.4 } .. ";")
    o:node("stoch box label, name=" .. o.name .. "-" .. i, { x, 0 }, con[i] and text(strip(con[i])) or count(s))
    if con[i] then o:node("stoch box count, below", { x, -0.45 }, count(s)) end
    if cap[i] then o:node("stoch caption, above", { x, 0.42 }, strip(cap[i])) end
    if i > 1 then o:node("stoch box label", { x - (w + gap) / 2, con[i] and -0.67 or 0 }, "$\\cdot$") end
    if not s:match("^%d+$") then all = false end
  end
  if bool(m.result, all) then
    if not all then error("result braucht natuerliche Zahlen", 0) end
    for i, s in ipairs(L) do L[i] = tonumber(s) end
    o:stage(#L + 1)
    o:node("stoch box label, anchor=west", { (#L - 1) * (w + gap) + w / 2 + 0.05, con[1] and -0.67 or 0 }, math_(eq(m, C.product(L), 40)))
  end
end

keys("boxcases", "names;repetition;first;result;numbers")
-- Stellen mit eigenen Mengen: eine Zeile je Fall
function Z.draw_boxcases(q, m, o)
  local v, L, order, S = Y.positions(m, q.arg)
  local cap = m.names and list(m.names) or {}
  if #L == 0 then error("es gibt keine Moeglichkeit", 0) end
  local w = 1.1
  for _, c in ipairs(L) do for _, p in ipairs(c.parts) do w = max(w, width(Y.setname(p)) + 0.35) end end
  for _, s in ipairs(cap) do w = max(w, width(s) * 0.85 + 0.05) end
  local gap, h = 0.4, 1.42
  local R = (#S - 1) * (w + gap) + w / 2 + 0.05
  local lab = #L > 1 and -w / 2 - 0.25 or nil
  for i, c in ipairs(L) do
    o:stage(i)
    local y = -(i - 1) * h
    if lab then o:node("stoch caption, anchor=east", { lab, y }, say(m, "Fall ", "Case ") .. i) end
    for j, p in ipairs(c.parts) do
      local x = (j - 1) * (w + gap)
      o:emit("\\path[stoch box] " .. o:co { x - w / 2, y - 0.34 } .. " rectangle " .. o:co { x + w / 2, y + 0.34 } .. ";")
      o:node("stoch box label, name=" .. o.name .. "-" .. i .. "-" .. j, { x, y }, math_(Y.setname(p)))
      o:node("stoch box count", { x, y - 0.62 }, math_(m.gap(tostring(c.counts[j]))))
      if j > 1 then o:node("stoch box label", { x - (w + gap) / 2, y - 0.62 }, "$\\cdot$") end
      if i == 1 then
        local s = cap[j] and strip(cap[j]) or ""
        if bool(m.numbers, #S > 1 and not bool(m.repetition, false)) then
          for t, e in ipairs(order) do if e == j then s = s .. (s ~= "" and " " or "") .. (m.de and "(" .. t .. ".)" or "(" .. t .. ")") end end
        end
        if s ~= "" then o:node("stoch caption, above", { x, 0.36 }, s) end
      end
    end
    o:node("stoch box label, anchor=west", { R, y - 0.62 }, math_(eq(m, c.product)))
  end
  if bool(m.result, #L > 1) and #L > 1 then
    o:stage(#L + 1)
    local A = {}
    for i, c in ipairs(L) do A[i] = big(m, c.product) end
    local y = -(#L - 1) * h - 1.0
    o:line("stoch table rule", { lab - 0.9, y }, { R + 1.2, y })
    o:node("stoch box label, anchor=east", { R + 1.2, y - 0.32 }, math_(table.concat(A, "+") .. eq(m, v)))
  end
end

keys("countingtree", "n;k;items;repetition;order;grow;nested;highlight;counts;leaves;level distance;sibling distance")
function Z.draw_countingtree(q, m, o)
  local arg, root, n = trim(q.arg or ""), {}, 0
  local function add(p, s) n = n + 1 if n > 400 then error("der Baum ist zu gross", 0) end p[#p + 1] = { s = s, up = p } return p[#p] end
  local function options(s) local z = math.tointeger(tonumber(s)) return z and repeated("", z) or items(strip(s)) end
  local levels = {}
  if arg == "" then                     -- Ziehen von k aus n Elementen
    m.n = m.n or (type(m.items) == "string" and tostring(#items(m.items))) or nil
    local nn, k = Y.need(m)
    local I, rep, order = elements(m, nn), bool(m.repetition, false), bool(m.order, true)
    local function go(p, d, used, from)
      if d == 0 then return end
      for i = order and 1 or from, nn do
        if rep or not used[i] then used[i] = true go(add(p, I[i]), d - 1, used, rep and i or i + 1) used[i] = nil end
      end
    end
    go(root, k, {}, 1)
    -- ohne Reihenfolge koennen Aeste zu frueh enden
    local function prune(p, d) for i = #p, 1, -1 do prune(p[i], d + 1) if #p[i] == 0 and d + 1 < k then table.remove(p, i) end end end
    prune(root, 0)
  else
    local L = {}
    for _, e in ipairs(K.splittop(arg)) do L[#L + 1] = trim(e) end
    local function nest(p, L1)
      for _, e in ipairs(L1) do
        local a, b = e:match("^([^={}]+)=(.*)$")
        if a then nest(add(p, trim(a)), (function() local t = {} for _, x in ipairs(K.splittop(strip(trim(b)))) do t[#t + 1] = trim(x) end return t end)())
        elseif p ~= root and tonumber(e) and #L1 == 1 then for _ = 1, tonumber(e) do add(p, "") end
        else add(p, strip(e)) end
      end
    end
    local nested = false
    for _, e in ipairs(L) do if e:match("^[^={}]+=") then nested = true end end
    if nested then nest(root, L)
    else
      local function go(p, d) if L[d] then for _, s in ipairs(options(L[d])) do go(add(p, s), d + 1) end end end
      go(root, 1)
    end
  end
  -- Ebenen und Blaetter
  local leaves, deep = {}, 0
  local function walk(p, d, path)
    p.d, p.path = d, path
    levels[d] = levels[d] or {}
    levels[d][#levels[d] + 1] = p
    if d > deep then deep = d end
    if #p == 0 then leaves[#leaves + 1] = p p.pos = #leaves return end
    for _, c in ipairs(p) do local t = { table.unpack(path) } t[#t + 1] = c.s walk(c, d + 1, t) end
    p.pos = (p[1].pos + p[#p].pos) / 2
  end
  walk(root, 0, {})
  if deep == 0 then error("\\stochCountingTree{{A,B},{1,2,3}} braucht Mengen oder Anzahlen", 0) end
  local right = (m.grow or "right") ~= "down"
  if m.grow and m.grow ~= "down" and m.grow ~= "right" then error("grow=" .. tostring(m.grow) .. " unbekannt (right, down)", 0) end
  local wide = 0
  for d = 1, deep do for _, p in ipairs(levels[d]) do wide = max(wide, width(p.s)) end end
  local dl = num(m, "level distance", right and wide + 1.25 or 1.1)
  local ds = num(m, "sibling distance", right and (wide > 0 and 0.46 or 0.3) or max(0.34, wide + 0.15))
  local function at(p) if right then return { p.d * dl, -p.pos * ds } end return { p.pos * ds, -p.d * dl } end
  -- hervorgehobene Wege
  local hit = {}
  if type(m.highlight) == "string" then
    local H = K.splittop(strip(m.highlight))
    if not trim(H[1] or ""):match("^{") then H = { m.highlight } end
    for _, h in ipairs(H) do
      local p = items(strip(trim(h)))
      local found
      for _, l in ipairs(levels) do for _, e in ipairs(l) do
        if table.concat(e.path, "\0") == table.concat(p, "\0") then found = true local z = e while z.up do hit[z] = true z = z.up end end
      end end
      if not found then warn("CountingTree: highlight={" .. table.concat(p, ",") .. "} gibt es nicht") end
    end
  end
  for d = 1, deep do
    o:stage(d)
    for _, p in ipairs(levels[d]) do
      local a, b = at(p.up), at(p)
      local off = p.up.up and right and p.up.s ~= "" and width(p.up.s) / 2 + 0.12 or 0
      if right then a = { a[1] + off, a[2] } end
      o:line(hit[p] and "stoch counting path" or "stoch counting edge", a, b)
    end
  end
  for d = 0, deep do
    o:stage(max(1, d))
    for i, p in ipairs(levels[d]) do
      local c = at(p)
      local nm = ", name=" .. o.name .. "-" .. d .. "-" .. i
      if p.s and p.s ~= "" then o:node("stoch counting node" .. nm, c, text(p.s))
      else o:emit("\\path[stoch counting dot] " .. o:co(c) .. " circle[radius=0.055];") o:coordinate(o.name .. "-" .. d .. "-" .. i, c) end
    end
  end
  local far = (right and wide / 2 or 0.25) + 0.15
  if bool(m.leaves, false) then
    o:stage(deep)
    for _, p in ipairs(leaves) do
      local c = at(p)
      local s = T.outcome(p.path, m)
      o:node("stoch counting node, anchor=" .. (right and "west" or "north"), right and { c[1] + far, c[2] } or { c[1], c[2] - far }, math_(s))
    end
  end
  -- Produktregel: auf jeder Stufe gleich viele Aeste; sonst Summenregel
  if bool(m.counts, true) then
    local F, same = {}, true
    for d = 0, deep - 1 do
      F[d + 1] = #levels[d][1]
      for _, p in ipairs(levels[d]) do if #p ~= F[d + 1] then same = false end end
    end
    if same then
      for d = 1, deep + 1 do
        o:stage(min(d, deep + 1))
        local s = d > deep and eq(m, #leaves) or (d > 1 and "{}\\cdot " or "") .. m.gap(tostring(F[d]))
        if right then
          o:node("stoch result", { (d - 0.5) * dl + (d > deep and -0.5 * dl + far + 0.35 or 0), -(#leaves + 1.2) * ds - 0.12 }, math_(s))
        else o:node("stoch result, anchor=west", { (#leaves + 0.9) * ds, -(min(d, deep + 1) - 0.5) * dl }, math_(s)) end
      end
    else
      local A = {}
      local function size(p) if #p == 0 then return 1 end local z = 0 for _, c in ipairs(p) do z = z + size(c) end return z end
      for i, p in ipairs(root) do A[i] = tostring(size(p)) end
      o:stage(deep + 1)
      o:node("stoch result", right and { deep * dl / 2, -(#leaves + 1.2) * ds - 0.12 } or { root.pos * ds, -deep * dl - 0.65 }, math_(table.concat(A, "+") .. eq(m, #leaves)))
    end
  end
end

keys("complement", "names;width")
function Z.draw_complement(q, m, o)
  local A = K.splittop(q.arg)
  local a, ta = Y.expression(A[1])
  local b, tb = Y.expression(A[2])
  if a.sign <= 0 or b.sign < 0 or b > a then error("Complement{alle}{keine}: die zweite Anzahl muss zwischen 0 und der ersten liegen", 0) end
  local N = m.names and list(m.names) or m.de and { "alle", "keine", "mindestens eine" } or { "all", "none", "at least one" }
  local W = num(m, "width", 9)
  local w1, w3 = width(big(m, b)), width(big(m, a - b))
  local x = W * b:number() / a:number()
  if b.sign > 0 then x = max(x, w1 + 0.3, width(N[2] or "") * 0.85 + 0.2) end
  if b ~= a then x = min(x, W - max(w3 + 0.3, width(N[3] or "") * 0.85 + 0.2)) end
  o:stage(1)
  o:run("stoch brace", { { 0, 0.75 }, { 0, 0.9 }, { W, 0.9 }, { W, 0.75 } })
  o:node("stoch caption, above", { W / 2, 0.92 }, (N[1] or "") .. ": " .. math_(ta .. (ta == tostring(a) and "" or eq(m, a))))
  o:rect("stoch part, fill=" .. paint(m, 1) .. "!30", 0, 0.6, x, 0)
  o:node("stoch result", { x / 2, 0.3 }, math_(big(m, b)))
  o:node("stoch caption, below", { x / 2, -0.03 }, N[2] or "")
  o:stage(2)
  o:rect("stoch part, fill=" .. paint(m, 2) .. "!45", x, 0.6, W, 0)
  o:node("stoch result", { (x + W) / 2, 0.3 }, math_(m.gap(big(m, a - b))))
  o:node("stoch caption, below", { (x + W) / 2, -0.03 }, N[3] or "")
  o:node("stoch result, below", { W / 2, -0.5 }, math_(ta .. "-" .. (tb:find("[%+%-]") and "(" .. tb .. ")" or tb) .. eq(m, a - b)))
end

keys("seating", "seats;names;shape;together;apart;mirror;show;labels;rotations;terms;result")
function Z.draw_seating(q, m, o)
  local n, t, v, f, names, G = Y.seats(m)
  if n > 30 then error("hoechstens 30 Plaetze zeichnen", 0) end
  local kind, r = shape(m, "persons"), 0.3
  local g, mark = t.together or t.apart, {}
  for i, s in ipairs(G or {}) do
    local hit
    for j, e in ipairs(names) do if e == s and not mark[j] then mark[j] = i hit = true break end end
    if not hit then error("die Person " .. s .. " gibt es nicht", 0) end
  end
  -- Sitzfolge: die genannten nebeneinander oder mit Abstand, sonst wie angegeben
  local seats = {}
  if g then
    local A, B = {}, {}
    for j = 1, n do if mark[j] then A[#A + 1] = j else B[#B + 1] = j end end
    if t.together then for _, j in ipairs(A) do seats[#seats + 1] = j end for _, j in ipairs(B) do seats[#seats + 1] = j end
    else
      if #A > #B + (t.round and 0 or 1) then error("so viele Personen koennen nicht getrennt sitzen", 0) end
      for i = 1, max(#A, #B) do if A[i] then seats[#seats + 1] = A[i] end if B[i] then seats[#seats + 1] = B[i] end end
    end
  else for j = 1, n do seats[j] = j end end
  local low, mid = 0, 0
  local function color(j) return g and (mark[j] and paint(m, 2) or "black!15") or paint(m, j, names[j]) end
  if t.round then
    local R = max(0.75, n * 0.78 / (2 * pi))
    local copies = bool(m.rotations, false) and min(n, whole(m, "terms", 6, 2, 12)) or 1
    local s = copies > 1 and 0.72 or 1
    local step = 2 * (R + 0.42) * s + 0.5
    for c = 1, copies do
      o:stage(c)
      local x0 = (c - 1) * step
      o:emit("\\path[stoch table top] " .. o:co { x0, 0 } .. " circle[radius=" .. f4((R - 0.36) * s) .. "];")
      if t.together and g < n and g > 1 then
        local a = 90
        o:emit("\\draw[stoch seat link, draw=" .. paint(m, 2) .. "] " .. o:co { x0 + R * s * cos(a * pi / 180), R * s * sin(a * pi / 180) } .. " arc[start angle=90, end angle=" .. f4(90 - 360 * (g - 1) / n) .. ", radius=" .. f4(R * s) .. "];")
      end
      for i, j in ipairs(seats) do
        local a = (90 - 360 * (i - 1 + c - 1) / n) * pi / 180
        token(o, m, kind, x0 + R * s * cos(a), R * s * sin(a), r * s, names[j], color(j))
      end
      if c < copies then o:node("stoch result", { x0 + step / 2, 0 }, "$=$") end
    end
    if copies > 1 and copies < n then o:node("stoch result", { (copies - 0.5) * step, 0 }, "$=\\dots$") end
    low, mid = -(R + 0.35) * s, (copies - 1) * step / 2
  else
    if t.together and g > 1 then o:line("stoch seat link, draw=" .. paint(m, 2), { 0, -0.02 }, { (g - 1) * 0.8, -0.02 }) end
    for i, j in ipairs(seats) do token(o, m, kind, (i - 1) * 0.8, 0, r, names[j], color(j)) end
    o:line("stoch table rule", { -0.45, -r - 0.06 }, { (n - 1) * 0.8 + 0.45, -r - 0.06 })
    low, mid = -r - 0.1, (n - 1) * 0.4
  end
  if bool(m.result, true) then o:stage(n + 1) o:node("stoch result, below", { mid, low - 0.1 }, display(f == "0" and "0" or f .. eq(m, v))) end
end

-- Faecher: B[i] = Liste von {Text, Farbe}; liefert Breite und Hoehe
local function bins(o, m, x0, y0, B, a)
  local r, kind = a.r or 0.2, a.kind or "balls"
  local per, most = a.per or 2, 0
  for _, b in ipairs(B) do most = max(most, #b) end
  if not a.per then per = most > 8 and 3 or most <= 3 and 1 or 2 end
  local w = a.w or max(per * 2.2 * r + 0.16, 0.75)
  local h = a.h or max(0.7, ceil(most / per) * 2.2 * r + 0.25)
  for i, b in ipairs(B) do
    local x = x0 + (i - 1) * (w + 0.22)
    for j, t in ipairs(b) do
      local row = (j - 1) // per
      local inrow = min(per, #b - row * per)
      if a.stage then o:stage(a.stage(t, i, j)) end
      token(o, m, kind, x + w / 2 + ((j - 1) % per - (inrow - 1) / 2) * 2.2 * r, y0 + r + 0.05 + row * 2.2 * r, r, t[1], t[2])
    end
    o:stage(a.base or 1)
    o:run("stoch bin" .. (a.mark and a.mark[i] and ", stoch bin marked" or ""), { { x, y0 + h }, { x, y0 }, { x + w, y0 }, { x + w, y0 + h } })
    if a.names and a.names[i] then o:node("stoch caption, below, name=" .. o.name .. "-" .. i, { x + w / 2, y0 - 0.03 }, strip(a.names[i])) end
  end
  return #B * (w + 0.22) - 0.22, h
end
-- {A,B},{C},{} oder 3,0,2
local function contents(m, arg)
  local B, numbered, k = {}, false, 0
  for i, e in ipairs(K.splittop(arg)) do
    e = trim(e)
    B[i] = {}
    if e:match("^%d+$") then
      if tonumber(e) > 60 then error("hoechstens 60 Kugeln je Fach", 0) end
      for j = 1, tonumber(e) do B[i][j] = { nil, paint(m, 1) } k = k + 1 end
    else
      numbered = true
      for j, s in ipairs(items(strip(e))) do B[i][j] = { s } k = k + 1 end
    end
  end
  if numbered then
    local S = {}
    for _, b in ipairs(B) do for _, t in ipairs(b) do if t[1] then S[#S + 1] = t end end end
    table.sort(S, function(a, b) local x, y = tonumber(a[1]), tonumber(b[1]) if x and y then return x < y end return tostring(a[1]) < tostring(b[1]) end)
    for i, t in ipairs(S) do t[2] = paint(m, i, t[1]) t.at = i end
  end
  return B, k
end
keys("bins", "names;show;labels")
function Z.draw_bins(q, m, o)
  local B = contents(m, q.arg)
  if #B == 0 then error("\\stochBins{3,0,2} braucht den Inhalt der Faecher", 0) end
  local i = 0
  bins(o, m, 0, 0, B, { kind = shape(m), names = m.names and list(m.names), stage = function(t) i = i + 1 return 1 + (t.at or i) end })
end
keys("pigeonhole", "names;contents;show;labels;result")
function Z.draw_pigeonhole(q, m, o)
  local A = K.splittop(q.arg)
  local a, b = math.tointeger(tonumber(strip(trim(A[1])))), math.tointeger(tonumber(strip(trim(A[2]))))
  if not a or not b or a < 0 or b < 1 or b > 20 or a > 200 then error("\\stochPigeonhole{7}{3}: 0 bis 200 Gegenstaende, 1 bis 20 Faecher", 0) end
  local need = (a + b - 1) // b
  local L = {}
  if type(m.contents) == "string" then
    local s = 0
    for i, e in ipairs(list(m.contents)) do L[i] = tonumber(e) or 0 s = s + L[i] end
    if s ~= a or #L ~= b then error("contents: " .. b .. " Zahlen mit der Summe " .. a .. " erwartet", 0) end
  else for i = 1, b do L[i] = a // b + (i <= a % b and 1 or 0) end end
  local B, mark = {}, {}
  for i, k in ipairs(L) do B[i] = {} for j = 1, k do B[i][j] = { nil, paint(m, j >= need and 2 or 1), at = j } end mark[i] = k >= need end
  local W = bins(o, m, 0, 0, B, { kind = shape(m), names = m.names and list(m.names), mark = mark, stage = function(t) return 1 + t.at end })
  if bool(m.result, true) then
    o:stage(a + 2)
    local y = m.names and -0.5 or -0.12
    local s = "$\\displaystyle\\left\\lceil\\frac{" .. a .. "}{" .. b .. "}\\right\\rceil=" .. m.gap(tostring(need)) .. "$"
    o:node("stoch result, below, align=center", { W / 2, y }, s .. "\\\\[2pt]" .. say(m, "mindestens ein Fach enthält mindestens ", "at least one box contains at least ") .. "$" .. m.gap(tostring(need)) .. "$")
  end
end

------------------------------------------------------------------------
-- 4. Pascalsches Dreieck und Wege
------------------------------------------------------------------------
keys("pascal", "rows;show;mark;add;sums;modulo;frame;pattern;at")
function Z.draw_pascal(q, m, o)          -- gezeichnet von hhgym-base-pascal
  local G = require("hhgym-base-pascal")
  local n = whole(m, "rows", 5, 0, 60)
  local show = m.show or "numbers"
  if show ~= "numbers" and show ~= "binomials" and show ~= "none" then error("show=" .. show .. " unbekannt (numbers, binomials, none)", 0) end
  local marks = {}
  for _, e in ipairs(G.pairs(m.mark, warn)) do marks[e[1] .. ":" .. e[2]] = m.map[1] and strip(m.map[1]) or "stoch2" end
  G.draw(o, { rows = n, show = show, modulo = m.modulo and whole(m, "modulo", 2, 2, 100), mark = marks, add = G.pairs(m.add, warn),
    sums = bool(m.sums, false), frame = bool(m.frame, false), style = "stoch pascal", name = o.name, warn = warn, stages = true,
    pattern = G.pattern(m, warn, m.de),
    number = function(v, i, j) local s = decimal(v:number(), 0, m.de) return "$" .. (i and m.gap(s, j == 0 or j == i) or s) .. "$" end,
    power = function(i) return m.gap((decimal(2 ^ i, 0, m.de))) end,
    color = function(r) return m.map[r] and strip(m.map[r]) or hue(r) end })
end

keys("pascalreason", "n;k;items;show;labels;element;terms")
-- Auswahlen mit und ohne ein festes Element
function Z.draw_pascalreason(q, m, o)
  m.n = m.n or (type(m.items) == "string" and tostring(#items(m.items))) or "5"
  m.k = m.k or "3"
  local n, k = Y.need(m)
  if k < 1 or k > n or n > 12 then error("1 <= k <= n <= 12 erwartet", 0) end
  local I, kind, r = elements(m, n), shape(m), 0.2
  local e = n
  if type(m.element) == "string" then
    e = nil
    for i, s in ipairs(I) do if s == trim(m.element) then e = i end end
    if not e then error("element=" .. m.element .. " gibt es nicht", 0) end
  end
  local J, S = {}, { {}, {} }
  for i = 1, n do J[i] = i end
  local terms = whole(m, "terms", 40, 1, 400)
  for _, l in ipairs((C.list(J, k, false, false, 1000))) do
    local has = 2
    for _, i in ipairs(l) do if i == e then has = 1 end end
    S[has][#S[has] + 1] = l
  end
  local sw = k * 0.43
  local dx, dy = sw + 0.3, 0.6
  local most = max(#S[1], #S[2])
  local cols = max(1, min(floor(5.9 / dx), ceil(sqrt(most * 1.2 * dy / dx))))
  local W = max(cols * dx, 4.9)
  local rows = ceil(min(most, terms) / cols)
  local bottom = -rows * dy - 0.1
  local name = text(I[e])
  for s = 1, 2 do
    o:stage(s)
    local x0 = (s - 1) * (W + 0.7)
    o:rect("stoch group", x0 - 0.15, 0.95, x0 + W + 0.15, bottom - 1.0)
    o:node("stoch panel head", { x0 + W / 2, 0.6 }, (s == 1 and say(m, "mit ", "with ") or say(m, "ohne ", "without ")) .. name)
    local own = min(cols, max(1, #S[s]))
    local off = (W - own * dx + 0.3) / 2
    for i, l in ipairs(S[s]) do
      if i <= terms then
        local x, y = x0 + off + ((i - 1) % cols) * dx, -((i - 1) // cols) * dy
        for j, t in ipairs(l) do
          token(o, m, kind, x + (j - 0.5) * 0.43, y, r, I[t], s == 1 and t == e and paint(m, 2) or paint(m, 1) .. "!35")
        end
      end
    end
    local a = s == 1 and k - 1 or k
    o:node("stoch result", { x0 + W / 2, bottom - 0.5 }, display("\\binom{" .. n - 1 .. "}{" .. a .. "}" .. eq(m, C.binomial(n - 1, a))))
  end
  o:stage(3)
  o:node("stoch result, below", { W + 0.35, bottom - 1.1 }, display("\\binom{" .. n .. "}{" .. k .. "}=\\binom{" .. n - 1 .. "}{" .. k - 1 .. "}+\\binom{" .. n - 1 .. "}{" .. k .. "}=" ..
    C.binomial(n - 1, k - 1) .. "+" .. C.binomial(n - 1, k) .. eq(m, C.binomial(n, k))))
end

keys("subsets", "n;items;result")
function Z.draw_subsets(q, m, o)
  m.n = m.n or (type(m.items) == "string" and tostring(#items(m.items))) or "4"
  local n = whole(m, "n", 4, 0, 6)
  local I = elements(m, n)
  local Co, W, H = {}, {}, 0
  for k = 0, n do
    local L = C.list(I, k, false, false)
    local w = width("\\binom{9}{9}=99")
    for i, l in ipairs(L) do L[i] = #l == 0 and "\\emptyset" or setof(l, m) w = max(w, width(L[i]) + 0.1 * #l) end
    Co[k + 1], W[k + 1], H = L, w + 0.3, max(H, #L)
  end
  local hh = H * 0.5 + 0.2
  local cx, cy, frame, R, B = cells(o, 0, 0, W, { 0.65, hh, 1.0 })
  for k = 0, n do
    o:stage(k + 1)
    o:node("stoch head", { cx(k + 1), cy(1) }, "$k=" .. k .. "$")
    for i, s in ipairs(Co[k + 1]) do o:node("stoch result", { cx(k + 1), -0.65 - hh / 2 + ((#Co[k + 1] + 1) / 2 - i) * 0.5 }, math_(s)) end
    o:node("stoch result", { cx(k + 1), cy(3) }, math_("\\binom{" .. n .. "}{" .. k .. "}" .. eq(m, #Co[k + 1])))
  end
  o:stage(1)
  local x = 0
  for k = 0, n - 1 do x = x + W[k + 1] o:line("stoch table line", { x, 0 }, { x, B }) end
  o:line("stoch table rule", { 0, -0.65 }, { R, -0.65 })
  o:line("stoch table line", { 0, -0.65 - hh }, { R, -0.65 - hh })
  o:rect("stoch table frame", 0, 0, R, B)
  if bool(m.result, true) then
    o:stage(n + 2)
    local A = {}
    for k = 0, n do A[k + 1] = tostring(C.binomial(n, k)) end
    o:node("stoch result, below", { R / 2, B - 0.08 }, math_(table.concat(A, "+") .. "=2^{" .. n .. "}" .. eq(m, C.power(2, n))))
  end
end

keys("gridpaths", "to;blocked;through;path;show;cell;names;result;corners")
function Z.draw_gridpaths(q, m, o)
  local t, v, N, f = Y.grid(m)
  local a, b = t.to[1], t.to[2]
  if a > 20 or b > 20 then error("hoechstens 20 Schritte je Richtung zeichnen", 0) end
  local show = m.show or "counts"
  if show ~= "counts" and show ~= "binomials" and show ~= "none" then error("show=" .. tostring(show) .. " unbekannt (counts, binomials, none)", 0) end
  local s = num(m, "cell", show == "binomials" and 1.25 or show == "none" and 0.8 or 1.05)
  for x = 0, a do o:line("stoch grid", { x * s, 0 }, { x * s, b * s }) end
  for y = 0, b do o:line("stoch grid", { 0, y * s }, { a * s, y * s }) end
  -- Wege als Folgen aus R und U (auch r, rechts; O, H, N, oben)
  local L = {}
  if type(m.path) == "string" then
    for i, w in ipairs(list(m.path)) do
      local x, y, p = 0, 0, { { 0, 0 } }
      for c in strip(w):upper():gmatch("%S") do
        if c == "R" then x = x + 1 elseif c:match("[UOHN]") then y = y + 1 else error("path=" .. w .. ": nur R (rechts) und U oder O (oben)", 0) end
        p[#p + 1] = { x, y }
      end
      if x ~= a or y ~= b then error("path=" .. w .. " endet bei (" .. x .. "," .. y .. ") statt bei (" .. a .. "," .. b .. ")", 0) end
      L[i] = p
    end
  end
  for i, p in ipairs(L) do
    o:stage(a + b + 1 + i)
    local d = (i - (#L + 1) / 2) * 0.07
    for j, e in ipairs(p) do p[j] = { e[1] * s + d, e[2] * s - d } end
    o:run("stoch grid path, draw=" .. paint(m, i), p)
  end
  local no, must = {}, {}
  for _, p in ipairs(t.blocked) do no[p[1] .. ":" .. p[2]] = true end
  for _, p in ipairs(t.through) do must[p[1] .. ":" .. p[2]] = true end
  for x = 0, a do for y = 0, b do
    o:stage(x + y + 1)
    local p, id = { x * s, y * s }, x .. ":" .. y
    if no[id] then
      o:emit("\\draw[stoch grid blocked] " .. o:co { p[1] - 0.15, p[2] - 0.15 } .. " -- " .. o:co { p[1] + 0.15, p[2] + 0.15 } .. " " .. o:co { p[1] - 0.15, p[2] + 0.15 } .. " -- " .. o:co { p[1] + 0.15, p[2] - 0.15 } .. ";")
      o:coordinate(o.name .. "-" .. x .. "-" .. y, p)
    elseif show == "none" then
      o:coordinate(o.name .. "-" .. x .. "-" .. y, p)
      if must[id] then o:emit("\\draw[stoch grid through] " .. o:co(p) .. " circle[radius=0.16];") end
    else
      local z = N[x][y]
      local w = show == "binomials" and "\\binom{" .. x + y .. "}{" .. x .. "}" or m.gap(big(m, z), x == 0 and y == 0)
      o:node("stoch grid corner" .. (tostring(z) == "0" and ", stoch grid zero" or "") .. (must[id] and ", stoch grid through" or "") .. ", name=" .. o.name .. "-" .. x .. "-" .. y, p, math_(w))
    end
  end end
  o:stage(1)
  local E = m.names and list(m.names) or { say(m, "Start", "start"), say(m, "Ziel", "finish") }
  if E[1] and E[1] ~= "" then o:node("stoch grid label, below left", { 0, show == "none" and 0 or -0.1 }, strip(E[1])) end
  if E[2] and E[2] ~= "" then o:node("stoch grid label, above right", { a * s, b * s + (show == "none" and 0 or 0.1) }, strip(E[2])) end
  if bool(m.result, show ~= "none") then
    o:stage(a + b + 2 + #L)
    o:node("stoch result, below", { a * s / 2, -0.32 }, math_((f and f ~= "0" and f or "N") .. eq(m, v)))
  end
end

keys("vandermonde", "m;n;k;show;labels;names")
function Z.draw_vandermonde(q, m, o)
  local a, b, k = whole(m, "m", 3, 0, 30), whole(m, "n", 4, 0, 30), whole(m, "k", 3, 0, 12)
  if k > a + b then error("k ist groesser als m+n", 0) end
  local kind, r = shape(m, "persons"), 0.18
  local N = m.names and list(m.names) or m.de and { "aus " .. a, "aus " .. b } or { "of " .. a, "of " .. b }
  local w1 = max(1.6, k * 0.42 + 0.3)
  local rows = {}
  for j = max(0, k - b), min(a, k) do rows[#rows + 1] = j end
  local H = { 0.65 }
  for i = 1, #rows do H[i + 1] = 0.95 end
  local cx, cy, frame, R, B = cells(o, 0, 0, { w1, w1, 3.1, 1.5 }, H)
  o:node("stoch head", { cx(1), cy(1) }, strip(N[1])) o:node("stoch head", { cx(2), cy(1) }, strip(N[2] or ""))
  o:node("stoch head", { cx(3), cy(1) }, say(m, "Produkt", "product")) o:node("stoch head", { cx(4), cy(1) }, say(m, "Anzahl", "number"))
  for i, j in ipairs(rows) do
    o:stage(i)
    for side = 1, 2 do
      local c = side == 1 and j or k - j
      for t = 1, c do token(o, m, kind, cx(side) + (t - (c + 1) / 2) * 0.42, cy(i + 1), r, nil, paint(m, side)) end
      if c == 0 then o:node("stoch result, stoch off", { cx(side), cy(i + 1) }, "--") end
    end
    o:node("stoch cell", { cx(3), cy(i + 1) }, math_("\\binom{" .. a .. "}{" .. j .. "}\\cdot \\binom{" .. b .. "}{" .. k - j .. "}"))
    o:node("stoch cell", { cx(4), cy(i + 1) }, math_(m.gap(big(m, C.binomial(a, j) * C.binomial(b, k - j)))))
  end
  o:stage(1)
  frame()
  o:stage(#rows + 1)
  o:node("stoch result, below", { R / 2, B - 0.08 }, display("\\binom{" .. a + b .. "}{" .. k .. "}" .. eq(m, C.binomial(a + b, k))))
end

------------------------------------------------------------------------
-- 5. Verteilen
------------------------------------------------------------------------
keys("starsbars", "n;k;names;result;bins;terms;show;labels")
-- Zahlen je Fach und dazu die Folge aus Sternen und Strichen
function Z.draw_starsbars(q, m, o)
  local L, cut = {}, false
  local arg = trim(q.arg or "")
  if arg == "" then
    local n, k = Y.need(m)
    L, cut = C.compositions(k, n, whole(m, "terms", 12, 1, 60))
  else
    local top = K.splittop(arg)
    if not trim(top[1]):match("^{") then top = { arg } end
    for i, e in ipairs(top) do
      L[i] = {}
      for j, x in ipairs(items(strip(trim(e)))) do L[i][j] = math.tointeger(tonumber(x)) or error("\\stochStarsBars{2,0,3}: Zahlen erwartet", 0) end
    end
  end
  if #L == 0 then error("\\stochStarsBars{2,0,3} oder n=, k= angeben", 0) end
  local n, k = #L[1], 0
  for _, x in ipairs(L[1]) do k = k + x end
  for _, l in ipairs(L) do
    local s = 0 for _, x in ipairs(l) do s = s + x end
    if #l ~= n or s ~= k then error("alle Verteilungen brauchen gleich viele Faecher und Kugeln", 0) end
  end
  if n + k > 40 then error("zu viele Sterne und Striche", 0) end
  local with, names = bool(m.bins, true), m.names and list(m.names)
  local one = #L == 1
  local st = one and 0.45 or 0.36
  local kind, low, mid = shape(m), 0, 0
  local len = (n + k - 1) * st
  local most = 0
  for _, l in ipairs(L) do for _, x in ipairs(l) do most = max(most, x) end end
  local function stars(x, y, l)
    local p = 0
    for i, c in ipairs(l) do
      for _ = 1, c do p = p + 1 o:node("stoch star, text=" .. paint(m, i, names and names[i]), { x + (p - 0.5) * st, y }, "$\\star$") end
      if i < n then p = p + 1 o:line("stoch separator", { x + (p - 0.5) * st, y - 0.2 }, { x + (p - 0.5) * st, y + 0.2 }) end
    end
  end
  local function content(l) local B = {} for i, c in ipairs(l) do B[i] = {} for j = 1, c do B[i][j] = { nil, paint(m, i, names and names[i]) } end end return B end
  if one then
    if with then
      local w = bins(o, m, 0, 0, content(L[1]), { kind = kind, names = names, per = most > 4 and 2 or 1, w = names and (function() local z = 0.8 for _, s in ipairs(names) do z = max(z, width(s) * 0.85 + 0.1) end return z end)() or nil })
      mid, low = w / 2, names and -0.95 or -0.55
    else mid = len / 2 end
    o:stage(2)
    stars(mid - len / 2, low, L[1])
    low = low - 0.3
  else
    local w = n * (0.34 + 0.16) + 0.1
    local cols = with and 2 or 3
    if #L <= 4 then cols = 1 end
    local step, rh = (with and w + 0.55 or 0) + len + 0.8, 0.62
    if with then rh = max(rh, most * 0.2 + 0.45) end
    local per = ceil((#L + (cut and 1 or 0)) / cols)
    for i, l in ipairs(L) do
      local x, y = ((i - 1) // per) * step, -((i - 1) % per) * rh
      o:stage(i)
      if with then
        for j, c in ipairs(l) do          -- kleine Faecher
          local bx = x + (j - 1) * 0.5
          for t = 1, c do o:emit("\\path[stoch token, fill=" .. paint(m, j, names and names[j]) .. "] " .. o:co { bx + 0.2, y - 0.12 + (t - 1) * 0.2 } .. " circle[radius=0.09];") end
          local hh = max(0.3, most * 0.2 + 0.1)
          o:run("stoch bin", { { bx, y - 0.24 + hh }, { bx, y - 0.24 }, { bx + 0.4, y - 0.24 }, { bx + 0.4, y - 0.24 + hh } })
        end
      end
      stars(x + (with and w + 0.35 or 0), y, l)
    end
    if cut then dots(o, ((#L) // per) * step + 0.5, -(#L % per) * rh) end
    mid, low = (min(cols, ceil(#L / per)) * step - 0.8) / 2, -(per - 1) * rh - 0.35
    o:stage(#L + 1)
  end
  if bool(m.result, true) then
    o:stage(one and 3 or #L + 1)
    o:node("stoch result, below", { mid, low }, display("\\binom{" .. n + k - 1 .. "}{" .. k .. "}" .. eq(m, C.count(n, k, false, true))))
  end
end

keys("binstable", "balls;bins;highlight")
function Z.draw_binstable(q, m, o)
  local k, n = whole(m, "balls", 4, 0, 200), whole(m, "bins", 3, 1, 200)
  local rules = { "any", "most", "least" }
  local heads = m.de and { "beliebig", "höchstens eine je Fach", "mindestens eine je Fach" } or { "no restriction", "at most one per bin", "at least one per bin" }
  local sides = m.de and { "Kugeln verschieden,\\\\ Fächer verschieden", "Kugeln gleich,\\\\ Fächer verschieden", "Kugeln verschieden,\\\\ Fächer gleich", "Kugeln gleich,\\\\ Fächer gleich" }
    or { "balls different,\\\\ bins different", "balls equal,\\\\ bins different", "balls different,\\\\ bins equal", "balls equal,\\\\ bins equal" }
  local four2 = { { true, true }, { false, true }, { true, false }, { false, false } }
  local function S(a, b) return "\\genfrac\\{\\}{0pt}{}{" .. a .. "}{" .. b .. "}" end
  local function sum(f) local L = {} for i = 1, min(k, n, 4) do L[i] = f(i) end if min(k, n) > 4 then L[3] = "\\dots" L[4] = f(min(k, n)) end return #L > 0 and table.concat(L, "+") or "1" end
  local F = {
    { n .. "^{" .. k .. "}", k <= n and "\\frac{" .. n .. "!}{" .. n - k .. "!}" or nil, k >= n and n .. "!\\cdot " .. S(k, n) or nil },
    { "\\binom{" .. n + k - 1 .. "}{" .. k .. "}", k <= n and "\\binom{" .. n .. "}{" .. k .. "}" or nil, k >= n and k > 0 and "\\binom{" .. k - 1 .. "}{" .. n - 1 .. "}" or nil },
    { sum(function(i) return S(k, i) end), nil, k >= n and S(k, n) or nil },
    { sum(function(i) return "p_{" .. k .. "," .. i .. "}" end), nil, k >= n and "p_{" .. k .. "," .. n .. "}" or nil },
  }
  local W, H = { 3.1, 3.4, 3.7, 3.7 }, { 0.65, 1.15, 1.15, 1.15, 1.15 }
  if min(k, n) >= 3 then W[2] = 1.3 + 0.8 * min(k, n, 4) end
  local cx, cy, frame = cells(o, 0, 0, W, H)
  local hi = {}
  if type(m.highlight) == "string" then
    for _, e in ipairs(list(m.highlight)) do local i, j = e:match("^%s*(%d)%s*:%s*(%d)%s*$") if i then hi[i .. ":" .. j] = true else warn("BinsTable: highlight={Zeile:Spalte}") end end
  end
  for j = 1, 3 do o:node("stoch head", { cx(j + 1), cy(1) }, heads[j]) end
  for i, c in ipairs(four2) do
    o:stage(i)
    o:node("stoch head, align=center", { cx(1), cy(i + 1) }, sides[i])
    for j = 1, 3 do
      local v = C.distribute(k, n, c[1], c[2], rules[j])
      if hi[i .. ":" .. j] then shade(o, paint(m, m.map[1] and 1 or 2), cx(j + 1), cy(i + 1), W[j + 1], H[i + 1]) end
      o:node("stoch cell, name=" .. o.name .. "-" .. i .. "-" .. j, { cx(j + 1), cy(i + 1) }, math_(F[i][j] and F[i][j] .. eq(m, v) or m.gap(tostring(v))))
    end
  end
  o:stage(1)
  frame()
end

------------------------------------------------------------------------
-- 6. Besondere Zahlen
------------------------------------------------------------------------
keys("derangements", "n;items;show;labels;columns;result")
function Z.draw_derangements(q, m, o)
  m.n = m.n or (type(m.items) == "string" and tostring(#items(m.items))) or "4"
  local n = whole(m, "n", 4, 1, 5)
  local I, J = elements(m, n), {}
  for i = 1, n do J[i] = i end
  local kind, r = shape(m, "letters"), 0.2
  local L = C.list(J, n, true, false)
  local dx, dy = n * 0.43 + 0.4, 0.62
  local cols = whole(m, "columns", n <= 2 and 1 or min(#L // n, floor(13.2 / dx)), 1)
  local free = {}
  for a, p in ipairs(L) do
    local x, y, fixed = ((a - 1) % cols) * dx, -((a - 1) // cols) * dy, false
    o:stage(2)
    for i, e in ipairs(p) do
      if e == i then
        fixed = true
        o:emit("\\path[stoch fixed] " .. o:co { x + (i - 1) * 0.43, y - 0.21 } .. " rectangle " .. o:co { x + i * 0.43, y + 0.21 } .. ";")
      end
    end
    o:stage(1)
    for i, e in ipairs(p) do token(o, m, kind, x + (i - 0.5) * 0.43, y, r, I[e], kind == "letters" and "black" or paint(m, e, I[e])) end
    if not fixed then
      free[#free + 1] = a
      o:stage(3)
      o:rect("stoch group, stoch chosen", x - 0.06, y + 0.25, x + n * 0.43 + 0.06, y - 0.25)
    end
  end
  if bool(m.result, true) then
    o:stage(4)
    o:node("stoch result, below", { (min(cols, #L) * dx - 0.4) / 2, -((#L - 1) // cols) * dy - 0.35 }, math_("D_{" .. n .. "}" .. eq(m, C.derangements(n)) .. "\\text{ " .. say(m, "von ", "of ") .. "}" .. n .. "!=" .. tostring(C.factorial(n))))
  end
end

local function corner(n, i, R) local a = (90 - 360 * (i - 1) / n) * pi / 180 return R * cos(a), R * sin(a) end
keys("setpartitions", "n;k;items;labels;columns;terms;result")
function Z.draw_setpartitions(q, m, o)
  m.n = m.n or (type(m.items) == "string" and tostring(#items(m.items))) or "4"
  local n = whole(m, "n", 4, 1, 8)
  local k = m.k and whole(m, "k", nil, 1, n)
  local I = elements(m, n)
  local R, terms = 0.55, whole(m, "terms", 52, 1, 250)
  local show = bool(m.labels, n <= 5)
  local step = 2 * R + (show and 0.75 or 0.5)
  local cols = whole(m, "columns", max(1, min(floor(13.6 / step), 8)), 1)
  local y, used, stage = 0, 0, 0
  for j = k or 1, k or n do
    local L = C.blocks(n, j, max(0, terms - used))
    used = used + #L
    stage = stage + 1
    o:stage(stage)
    for i, p in ipairs(L) do
      local x0, y0 = ((i - 1) % cols) * step, y - ((i - 1) // cols) * step
      o:emit("\\path[stoch subset circle] " .. o:co { x0, y0 } .. " circle[radius=" .. R .. "];")
      for c, b in ipairs(p) do
        if #b > 1 then
          local s = {}
          for t, e in ipairs(b) do local u, v = corner(n, e, R) s[t] = o:co { x0 + u, y0 + v } end
          local col = paint(m, c)
          o:emit("\\path[stoch subset, draw=" .. col .. ", fill=" .. col .. "] " .. table.concat(s, " -- ") .. (#b > 2 and " -- cycle" or "") .. ";")
        end
      end
      for e = 1, n do
        local u, v = corner(n, e, R)
        o:emit("\\path[stoch subset point] " .. o:co { x0 + u, y0 + v } .. " circle[radius=0.055];")
        if show then local a, b = corner(n, e, R + 0.2) o:node("stoch token label", { x0 + a, y0 + b }, text(I[e])) end
      end
    end
    local rows = max(1, ceil(#L / cols))
    if C.stirling(n, j) > #L then dots(o, (min(#L, cols)) * step - step / 2 + 0.15, y - (rows - 1) * step) end
    if not k then o:node("stoch result, anchor=east", { -R - 0.35, y }, math_("\\genfrac\\{\\}{0pt}{}{" .. n .. "}{" .. j .. "}" .. eq(m, C.stirling(n, j)))) end
    y = y - rows * step
  end
  if bool(m.result, true) then
    o:stage(stage + 1)
    o:node("stoch result, anchor=" .. (k and "north west" or "north east"), { k and -R or -R - 0.35, y + step - R - 0.3 }, math_(k and "\\genfrac\\{\\}{0pt}{}{" .. n .. "}{" .. k .. "}" .. eq(m, C.stirling(n, k)) or "B_{" .. n .. "}" .. eq(m, C.bell(n))))
  end
end

keys("partitions", "n;k;parts;conjugate;columns;terms;result;sums")
function Z.draw_partitions(q, m, o)
  local L, cut, n, k
  if type(m.parts) == "string" then
    local l = {}
    n = 0
    for i, s in ipairs(items(m.parts)) do l[i] = math.tointeger(tonumber(s)) or 0 n = n + l[i] end
    table.sort(l, function(a, b) return a > b end)
    if n < 1 or n > 400 or l[#l] < 1 then error("parts={4,2,1}: natuerliche Zahlen erwartet", 0) end
    L = { l }
  else
    n = whole(m, "n", 5, 1, 40)
    k = m.k and whole(m, "k", nil, 1, n)
    L, cut = C.parts(n, k, whole(m, "terms", 30, 1, 200))
  end
  local d = 0.24
  local function conj(l) local c = {} for i = 1, l[1] do c[i] = 0 for _, x in ipairs(l) do if x >= i then c[i] = c[i] + 1 end end end return c end
  local function dotsof(x, y, l, c) for i, p in ipairs(l) do for j = 1, p do o:emit("\\path[stoch partition dot, fill=" .. paint(m, c or i) .. "] " .. o:co { x + (j - 0.5) * d, y - (i - 0.5) * d } .. " circle[radius=0.09];") end end end
  local both = bool(m.conjugate, false)
  local S, W, H = {}, 0, 0
  for i, l in ipairs(L) do
    local c = conj(l)
    S[i] = { table.concat(l, "+"), table.concat(c, "+"), c }
    W = max(W, l[1] * d + (both and #l * d + 0.9 or 0), bool(m.sums, true) and (width(S[i][1]) + 0.13 * #l) * (both and 2 or 1) + 0.1 + (both and 0.6 or 0) or 0)
    H = max(H, #l, both and #c or 0)
  end
  W = W + 0.45
  H = H * d + (bool(m.sums, true) and 0.8 or 0.35)
  local cols = whole(m, "columns", max(1, min(floor(13.6 / W), #L <= 6 and #L or ceil(sqrt(#L * 2.2 * H / W)))), 1)
  for i, l in ipairs(L) do
    local x, y = ((i - 1) % cols) * W, -((i - 1) // cols) * H
    o:stage(i)
    dotsof(x, y, l)
    if bool(m.sums, true) then o:node("stoch result, anchor=north west, inner xsep=0pt", { x, y - #l * d - 0.02 }, math_(S[i][1])) end
    if both then
      local off = max(l[1] * d, bool(m.sums, true) and width(S[i][1]) + 0.13 * #l or 0) + 0.75
      o:node("stoch result", { x + off - 0.37, y - d * max(#l, #S[i][3]) / 2 }, "$\\leftrightarrow$")
      dotsof(x + off, y, S[i][3], 2)
      if bool(m.sums, true) then o:node("stoch result, anchor=north west, inner xsep=0pt", { x + off, y - #S[i][3] * d - 0.02 }, math_(S[i][2])) end
    end
  end
  if cut then dots(o, (#L % cols) * W + 0.3, -(#L // cols) * H - 0.3) end
  if bool(m.result, not m.parts) and not m.parts then
    o:stage(#L + 1)
    o:node("stoch result, anchor=north west, inner xsep=0pt", { 0, -((#L - 1) // cols + 1) * H }, math_("p_{" .. n .. (k and "," .. k or "") .. "}" .. eq(m, C.partitions(n, k))))
  end
end

keys("catalan", "n;show;terms;result")
function Z.draw_catalan(q, m, o)
  local n = whole(m, "n", 3, 1, 7)
  local L, cut = C.dyck(n, whole(m, "terms", 14, 1, 60))
  local R = list(type(m.show) == "string" and m.show or "brackets,mountains,polygons")
  local d = 0.3
  local draw = {
    brackets = function(x, y, w) local s = {} for i, c in ipairs(w) do s[i] = c > 0 and "(" or ")" end o:node("stoch result", { x, y }, math_(table.concat(s))) end,
    mountains = function(x, y, w)
      local p, h = { { x - n * d, y - n * d / 2 } }, 0
      for i, c in ipairs(w) do h = h + c p[i + 1] = { x + (i - n) * d, y + (h - n / 2) * d } end
      o:line("stoch table line", p[1], p[#p]) o:run("stoch mountain", p)
    end,
    paths = function(x, y, w)
      local s = 0.36
      local x0, y0 = x - n * s / 2, y - n * s / 2
      for i = 0, n do o:line("stoch grid", { x0 + i * s, y0 }, { x0 + i * s, y0 + n * s }) o:line("stoch grid", { x0, y0 + i * s }, { x0 + n * s, y0 + i * s }) end
      o:line("stoch pascal axis", { x0, y0 }, { x0 + n * s, y0 + n * s })
      local p, a, b = { { x0, y0 } }, 0, 0
      for i, c in ipairs(w) do if c > 0 then a = a + 1 else b = b + 1 end p[i + 1] = { x0 + a * s, y0 + b * s } end
      o:run("stoch mountain", p)
    end,
    polygons = function(x, y, w)
      local k, r = n + 2, 0.62
      -- die Seite von 0 bis n+1 liegt unten
      local function pt(i) local a = (-90 - 180 / k - 360 * i / k) * pi / 180 return { x + r * cos(a), y + r * sin(a) } end
      for _, e in ipairs((C.triangulation(w))) do o:line("stoch triangulation diagonal", pt(e[1]), pt(e[2])) end
      local s = {} for i = 0, k - 1 do s[i + 1] = pt(i) end
      o:poly("stoch triangulation", s, true)
    end,
    trees = function(x, y, w)               -- w = ( A ) B: linker Teilbaum A, rechter Teilbaum B
      local nodes, at = {}, 0
      local function go(a, b, depth)
        if a > b then return end
        local h, c = 0, a
        repeat h = h + w[c] c = c + 1 until h == 0
        local l = go(a + 1, c - 2, depth + 1)
        at = at + 1
        local me = { at, depth }
        nodes[#nodes + 1] = me
        me.l, me.r = l, go(c, b, depth + 1)
        return me
      end
      go(1, 2 * n, 0)
      local function p(e) return { x + (e[1] - (n + 1) / 2) * 0.36, y + ((n - 1) / 2 - e[2]) * 0.36 } end
      for _, e in ipairs(nodes) do for _, c in pairs { e.l or false, e.r or false } do if c then o:line("stoch counting edge", p(e), p(c)) end end end
      for _, e in ipairs(nodes) do o:emit("\\path[stoch counting dot] " .. o:co(p(e)) .. " circle[radius=0.075];") end
    end }
  local H = { brackets = 0.6, mountains = n * d + 0.35, paths = n * 0.36 + 0.35, polygons = 1.55, trees = n * 0.36 + 0.4 }
  local W = { brackets = 2 * n * 0.14 + 0.5, mountains = 2 * n * d + 0.35, paths = n * 0.36 + 0.45, polygons = 1.6, trees = n * 0.36 + 0.4 }
  local w, h = 0, 0
  for _, s in ipairs(R) do
    if not draw[s] then error("show=" .. s .. " unbekannt (brackets, mountains, paths, polygons, trees)", 0) end
    w, h = max(w, W[s]), h + H[s]
  end
  local cols = max(1, min(floor(13.8 / w), #L))
  if #L > cols then while ceil(#L / cols) == ceil(#L / (cols - 1)) and cols > 2 do cols = cols - 1 end end
  for i, l in ipairs(L) do
    o:stage(i)
    local x, y = ((i - 1) % cols) * w, -((i - 1) // cols) * (h + 0.3)
    for _, s in ipairs(R) do draw[s](x, y - H[s] / 2, l) y = y - H[s] end
  end
  local low = -((#L - 1) // cols) * (h + 0.3) - h
  if cut then dots(o, (#L % cols) * w, #L % cols == 0 and low - 0.3 or low + h / 2) end
  if bool(m.result, true) then
    o:stage(#L + 1)
    o:node("stoch result, below", { (cols - 1) * w / 2, low - 0.05 }, display("C_{" .. n .. "}=\\frac{1}{" .. n + 1 .. "}\\binom{" .. 2 * n .. "}{" .. n .. "}" .. eq(m, C.catalan(n))))
  end
end

-- Zahlen aus kleineren Zahlen: Dreieckstabellen und Folgen
local recursions = {
  binomial = { f = C.binomial, name = function(n, k) return "\\binom{" .. n .. "}{" .. k .. "}" end, from = 0, rule = function(n, k) return { { n - 1, k - 1 }, { n - 1, k } }, 1, 1 end, sum = "2^n" },
  stirling = { f = C.stirling, name = function(n, k) return "\\genfrac\\{\\}{0pt}{}{" .. n .. "}{" .. k .. "}" end, from = 1, rule = function(n, k) return { { n - 1, k - 1 }, { n - 1, k } }, 1, k end, sum = "B_n" },
  cycles = { f = C.cycles, name = function(n, k) return "\\genfrac[]{0pt}{}{" .. n .. "}{" .. k .. "}" end, from = 1, rule = function(n, k) return { { n - 1, k - 1 }, { n - 1, k } }, 1, n - 1 end, sum = "n!" },
  partitions = { f = C.partitions, name = function(n, k) return "p_{" .. n .. "," .. k .. "}" end, from = 1, rule = function(n, k) return { { n - 1, k - 1 }, { n - k, k } }, 1, 1 end, sum = "p_n" },
  derangements = { f = C.derangements, name = function(n) return "D_{" .. n .. "}" end, from = 0, two = true },
  catalan = { f = C.catalan, name = function(n) return "C_{" .. n .. "}" end, from = 0 },
  bell = { f = C.bell, name = function(n) return "B_{" .. n .. "}" end, from = 0 },
  fibonacci = { f = C.fibonacci, name = function(n) return "F_{" .. n .. "}" end, from = 0, two = true },
}
keys("recursiontable", "numbers;rows;add;sums")
function Z.draw_recursiontable(q, m, o)
  local kind = m.numbers or "stirling"
  local R = recursions[kind]
  if not R then error("numbers=" .. tostring(kind) .. " unbekannt (binomial, stirling, cycles, partitions, derangements, catalan, bell, fibonacci)", 0) end
  local n = whole(m, "rows", 6, R.from, 20)
  local i, j = tostring(m.add or ""):match("^%s*{?%s*(%d+)%s*:?%s*(%d*)%s*}?%s*$")
  i, j = math.tointeger(tonumber(i)), math.tointeger(tonumber(j))
  if m.add and not i then warn("add=" .. tostring(m.add) .. " nicht lesbar (" .. (R.rule and "Zeile:Spalte" or "Stelle") .. ")") end
  local function mark(x, y, w, h) o:emit("\\path[stoch recursion mark] " .. o:co { x - w / 2, y + h / 2 } .. " rectangle " .. o:co { x + w / 2, y - h / 2 } .. ";") end
  local function arrow(a, b, bend) o:emit("\\draw[stoch recursion arrow] (" .. o.name .. "-" .. a .. ") to" .. (bend and "[bend left=" .. bend .. "]" or "") .. " (" .. o.name .. "-" .. b .. ");") end
  if R.rule then
    local sums = bool(m.sums, true)
    local w = max(0.75, 0.17 * #tostring(R.f(n, max(1, n // 2))) + 0.35)
    for k = 0, n do w = max(w, width(tostring(R.f(n, k))) + 0.35) end
    local W, H = { 0.9 }, { 0.6 }
    for k = R.from, n do W[#W + 1] = w end
    local total = sums and width(big(m, (function() local s = R.f(n, 0) for k = 1, n do s = s + R.f(n, k) end return s end)())) + 0.45
    if sums then W[#W + 1] = max(0.9, total) end
    for _ = R.from, n do H[#H + 1] = 0.58 end
    local cx, cy, frame, _, B = cells(o, 0, 0, W, H)
    o:node("stoch head", { cx(1), cy(1) }, "$n\\backslash k$")
    for k = R.from, n do o:node("stoch head", { cx(k - R.from + 2), cy(1) }, math_(k)) end
    if sums then o:node("stoch head", { cx(#W), cy(1) }, math_(R.sum)) end
    for r = R.from, n do
      o:stage(r - R.from + 1)
      local s = R.f(r, 0)
      o:node("stoch head", { cx(1), cy(r - R.from + 2) }, math_(r))
      for k = R.from, r do
        o:node("stoch cell, name=" .. o.name .. "-" .. r .. "-" .. k, { cx(k - R.from + 2), cy(r - R.from + 2) }, math_(m.gap(big(m, R.f(r, k)), k == r)))
        if k > 0 then s = s + R.f(r, k) end
      end
      if sums then o:node("stoch cell, stoch sum", { cx(#W), cy(r - R.from + 2) }, math_(m.gap(big(m, s)))) end
    end
    o:stage(1)
    frame()
    if i then
      if not j or i > n or j < R.from or j > i or i <= R.from then warn("add={" .. tostring(m.add) .. "}: diese Zahl gibt es nicht") return end
      o:stage(n - R.from + 2)
      local from, c1, c2 = R.rule(i, j)
      local S, V = {}, {}
      for t, e in ipairs(from) do
        local f = t == 1 and c1 or c2
        local v = R.f(max(e[1], 0), max(e[2], 0))
        if tostring(v) ~= "0" then
          if e[1] >= R.from and e[2] >= R.from then
            mark(cx(e[2] - R.from + 2), cy(e[1] - R.from + 2), w, 0.58)
            arrow(e[1] .. "-" .. e[2], i .. "-" .. j)
          end
          S[#S + 1] = (f == 1 and "" or f .. "\\cdot ") .. R.name(e[1], e[2])
          V[#V + 1] = (f == 1 and "" or f .. "\\cdot ") .. big(m, v)
        end
      end
      o:node("stoch result, anchor=north west", { 0, B - 0.08 }, math_(R.name(i, j) .. "=" .. table.concat(S, "+") .. "=" .. table.concat(V, "+") .. eq(m, R.f(i, j))))
    end
  else
    local W, H = { 0.9 }, { 0.6, 0.62 }
    for r = R.from, n do W[#W + 1] = max(0.7, width(big(m, R.f(r))) + 0.35) end
    local cx, cy, frame, _, B = cells(o, 0, 0, W, H)
    o:node("stoch head", { cx(1), cy(1) }, "$n$") o:node("stoch head", { cx(1), cy(2) }, math_(R.name("n")))
    for r = R.from, n do
      o:stage(r - R.from + 1)
      o:node("stoch head", { cx(r - R.from + 2), cy(1) }, math_(r))
      o:node("stoch cell, name=" .. o.name .. "-" .. r, { cx(r - R.from + 2), cy(2) }, math_(m.gap(big(m, R.f(r)), r == R.from)))
    end
    o:stage(1)
    frame()
    if i then
      if i > n or i < (R.two and 2 or 1) then warn("add=" .. tostring(m.add) .. ": diese Zahl wird nicht aus kleineren berechnet") return end
      o:stage(n - R.from + 2)
      local S, V, used = {}, {}, {}
      local function val(r) used[r] = true return big(m, R.f(r)) end
      if kind == "derangements" then
        S = (i - 1) .. "\\cdot(D_{" .. i - 1 .. "}+D_{" .. i - 2 .. "})" V = (i - 1) .. "\\cdot(" .. val(i - 1) .. "+" .. val(i - 2) .. ")"
      elseif kind == "fibonacci" then S = "F_{" .. i - 1 .. "}+F_{" .. i - 2 .. "}" V = val(i - 1) .. "+" .. val(i - 2)
      else
        for r = 0, i - 1 do
          if kind == "catalan" then S[#S + 1] = "C_{" .. r .. "}C_{" .. i - 1 - r .. "}" V[#V + 1] = val(r) .. "\\cdot " .. val(i - 1 - r)
          else S[#S + 1] = "\\binom{" .. i - 1 .. "}{" .. r .. "}B_{" .. r .. "}" V[#V + 1] = C.binomial(i - 1, r) .. "\\cdot " .. val(r) end
        end
        if #S > 4 then S = { S[1], S[2], "\\dots", S[#S] } end
        S, V = table.concat(S, "+"), table.concat(V, "+")
      end
      for r = 0, i do if used[r] then mark(cx(r - R.from + 2), cy(2), W[r - R.from + 2], 0.62) end end
      o:node("stoch result, anchor=north west", { 0, B - 0.08 }, math_(R.name(i) .. "=" .. S .. "=" .. V .. eq(m, R.f(i))))
    end
  end
end

------------------------------------------------------------------------
-- 7. Ausgabe
------------------------------------------------------------------------
-- reveal=beamer, beamer+k: Schritt i erst ab Folie i+k
local function slides(o, first)
  local order, L, open = o:stages(true), {}, nil
  local at = {}
  for i, k in ipairs(order) do at[k] = i end
  for i, l in ipairs(o.L) do
    local free = l:find("\\begin{scope}", 1, true) or l:find("\\end{scope}", 1, true) or l:sub(1, 11) == "\\coordinate"
    local s = not free and at[o.S[i]] + first or 1
    if open and open ~= s then L[#L + 1] = "}" open = nil end
    if not open and s > 1 then L[#L + 1] = "\\uncover<" .. s .. "->{%" open = s end
    L[#L + 1] = l
  end
  if open then L[#L + 1] = "}" end
  o.L = L
end
function Z.run(q)
  D.movable(q, warn)
  local o = D.output("stoch")
  local ok, why = pcall(function()
    local m = read(q)
    local fill
    m.gap, fill = Y.gaps(m)
    o.name = type(m.name) == "string" and m.name or "stoch"
    scope(o, m)
    Z["draw_" .. q.cmd](q, m, o)
    o:stage(1)
    o:emit("\\end{scope}")
    for i, l in ipairs(o.L) do o.L[i] = fill(l) end
    local v = m.reveal
    if type(v) == "string" and v ~= "all" and v ~= "false" then
      local first = v:match("^%s*beamer%s*%+?%s*(%d*)%s*$")
      if first then slides(o, tonumber(first) or 0) else o:reveal(max(1, floor(num(m, "reveal", 1))), "stoch covered", true) end
    end
  end)
  if not ok then
    warn(tostring(why))
    o = D.output("stoch")
    o:emit("\\node[red] at (0,0) {??};")
  end
  o:write(q)
end
return Z
