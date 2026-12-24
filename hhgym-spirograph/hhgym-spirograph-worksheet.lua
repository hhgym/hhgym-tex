-- hhgym-spirograph-worksheet.lua -- Bibliothek worksheet: Aufgaben mit Loesungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local K = require("hhgym-base")
local floor, max, pi = math.floor, math.max, math.pi

return function(H)
  local TEXT = {
    de = { ring = "Zähne des Kranzes", wheel = "Zähne des Rads", gcd = "ggT", turns = "Umläufe",
      lobes = "Bögen", spins = "Umdrehungen", hole = "Loch", gcdfn = "ggT" },
    en = { ring = "ring teeth", wheel = "wheel teeth", gcd = "gcd", turns = "turns",
      lobes = "lobes", spins = "spins", hole = "hole", gcdfn = "gcd" } }
  local function T(k) return (TEXT[H.lang] or TEXT.en)[k] end
  local function sol(s) return "\\spirosolution{" .. s .. "}" end
  -- Zaehnezahlen des Spielzeugs
  local RINGS = { 96, 105, 144, 150 }
  local WHEELS = { 24, 30, 32, 36, 40, 42, 45, 48, 50, 52, 56, 60, 63, 64, 72, 75, 80, 84 }
  local function rng(O) return require("hhgym-base-num").rng(O.int("seed", 1)).uniform end
  local function pairsof(O, text)
    local r = {}
    for _, s in ipairs(K.splittop(K.stripbraces(text or ""))) do
      s = K.stripbraces(s)
      if s ~= "" then
        local t = {}
        for i, a in ipairs(K.splittop(s)) do t[i] = floor(H.evalnum(a, 1) + 0.5) end
        r[#r + 1] = t
      end
    end
    if #r == 0 then
      local u, seen = rng(O), {}
      local want = math.min(O.int("count", 5), 40)
      while #r < want do
        local a = RINGS[floor(u() * #RINGS) + 1]
        local b = WHEELS[floor(u() * #WHEELS) + 1]
        if not seen[a .. "," .. b] then
          seen[a .. "," .. b] = true
          r[#r + 1] = { a, b, floor(u() * 6) }
        end
      end
    end
    return r
  end
  local function data(O, t)
    local a, b = t[1], t[2] or 1
    local g = H.gcd(a, b)
    return { ring = a, wheel = b, gcd = g, turns = b // g, lobes = a // g,
      spins = (O.str("mode") == "outside" and a + b or math.abs(a - b)) // g }
  end

  function H.commands.gcdtable(out, O, args)
    local cols, given = O.list("columns"), {}
    for _, k in ipairs(O.list("given")) do given[k] = true end
    local head = {}
    for i, c in ipairs(cols) do head[i] = T(c) or c end
    out:raw("\\begin{tabular}{|*{" .. #cols .. "}{c|}}\\hline")
    out:raw(table.concat(head, " & ") .. "\\\\\\hline\\hline")
    for _, t in ipairs(pairsof(O, args[1])) do
      local D, row = data(O, t), {}
      for i, c in ipairs(cols) do
        local v = "$" .. tostring(D[c] or "?") .. "$"
        row[i] = given[c] and v or sol(v)
      end
      out:raw("\\rule[-1.1ex]{0pt}{3.6ex}" .. table.concat(row, " & ") .. "\\\\\\hline")
    end
    out:raw("\\end{tabular}%")
  end

  -- euklidischer Algorithmus
  function H.commands.euclid(out, O, args)
    local a, b = floor(H.evalnum(args[1], 96) + 0.5), floor(H.evalnum(args[2], 36) + 0.5)
    local Z1, Z2 = a, b
    out:raw("$\\begin{array}{r@{\\;=\\;}l}")
    while b > 0 do
      local q, r = a // b, a % b
      out:raw(a == Z1 and b == Z2 and (a .. " & " .. sol(q) .. "\\cdot " .. b .. "+" .. sol(r) .. "\\\\")
        or (sol(a) .. " & " .. sol(q) .. "\\cdot " .. sol(b) .. "+" .. sol(r) .. "\\\\"))
      a, b = b, r
    end
    out:raw("\\mathrm{" .. T("gcdfn") .. "}(" .. Z1 .. "," .. Z2 .. ") & " .. sol(a) .. "\\\\")
    out:raw("\\text{" .. T("lobes") .. "} & " .. Z1 .. ":" .. sol(a) .. "=" .. sol(Z1 // a) .. "\\\\")
    out:raw("\\text{" .. T("turns") .. "} & " .. Z2 .. ":" .. sol(a) .. "=" .. sol(Z2 // a))
    out:raw("\\end{array}$%")
    out:value("gcd", a); out:value("lobes", Z1 // a); out:value("turns", Z2 // a)
  end

  -- Kurve fortsetzen: Anfang sichtbar, Rest als Loesung
  function H.commands.predict(out, O)
    local cut = O.num("cut", 0.15)
    local function with(o)
      return setmetatable({
        num = function(k, d) if o[k] ~= nil then return o[k] end return O.num(k, d) end,
        bool = function(k) if o[k] ~= nil then return o[k] end return O.bool(k) end }, { __index = O })
    end
    if H.solutions then
      out:raw("\\begingroup\\let\\spiro@extra\\@empty\\pgfkeys{/spirograph/curve/.append style={/spirograph/solution curve}}%")
      H.drawall(out, with{ ["show wheel"] = false, ["show pen"] = false, ["show ring"] = false,
        ["show circles"] = false, ["fixed box"] = false, progress = 1 }, H.spiroscene(out, O))
      out:raw("\\endgroup")
    end
    local P = with{ ["fixed box"] = true, progress = cut }
    local n = #out
    local S = H.spiroscene(out, P)
    if not S then return end
    H.drawall(out, P, S)
    if O.bool("question") then
      -- Fragezeile unter dem Bild; Rahmen entsprechend groesser
      for i = n + 1, #out do
        local x1, y1, x2, y2 = out[i]:match("^\\spiro@box{(.-)}{(.-)}{(.-)}{(.-)}")
        if x1 then
          out[i] = out[i] .. "\n\\spiro@question{" .. H.fmt((x1 + x2) / 2) .. "}{" .. y1 .. "}{"
            .. T("lobes") .. ": " .. sol("$" .. S.lobes .. "$") .. "\\quad " .. T("turns") .. ": "
            .. sol("$" .. S.rounds .. "$") .. "}%"
        end
      end
    end
  end

  -- Bilder und Zahnradpaare zuordnen
  function H.commands.match(out, O, args)
    local L = pairsof(O, args[1])
    local u, perm = rng(O), {}
    for i = 1, #L do perm[i] = i end
    for i = #L, 2, -1 do
      local j = floor(u() * i) + 1
      perm[i], perm[j] = perm[j], perm[i]
    end
    local nc = max(1, O.int("columns per row", 3))
    local where = {}
    out:raw("\\begin{tabular}{*{" .. nc .. "}{c}}")
    for i, k in ipairs(perm) do
      local t = L[k]
      where[k] = string.char(64 + i)
      out:raw("\\begin{tabular}{@{}c@{}}\\spiro@matchpicture{ring teeth=" .. t[1] .. ",wheel teeth=" .. t[2]
        .. ",hole=" .. (t[3] or 0) .. ",module=" .. H.fmt(9.6 / t[1]) .. "}\\\\ \\textbf{" .. where[k]
        .. "}\\end{tabular}" .. (i % nc == 0 and "\\\\[2ex]" or i < #L and "&" or "\\\\[2ex]"))
    end
    out:raw("\\end{tabular}\\par\\smallskip")
    out:raw("\\begin{tabular}{@{}rlcc@{}}")
    out:raw(" & \\multicolumn{1}{c}{" .. T("ring") .. " : " .. T("wheel") .. "} & " .. T("hole") .. " & \\\\\\hline")
    for i, t in ipairs(L) do
      out:raw("\\rule{0pt}{2.6ex}" .. i .. ") & \\multicolumn{1}{c}{$" .. t[1] .. " : " .. t[2] .. "$} & $" .. (t[3] or 0)
        .. "$ & " .. sol(where[i]) .. "\\\\")
    end
    out:raw("\\end{tabular}%")
  end
end
