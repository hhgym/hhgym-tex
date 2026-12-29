-- hhgym-cartesian-positions.lua -- Bibliothek positions: Entscheidungsschema der Lagebeziehungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Rechnung: hhgym-cartesian-calc-positions.lua
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local R = require("hhgym-cartesian-calc-positions")
local K = require("hhgym-base")
local M = {}
local set, bool, trim, number, list = C.set, K.bool, K.trim, C.number, C.list

-- Entscheidungsbaum
local schemeknown = set "highlight,results,color,scale,width,texts"
function M.scheme(q)
  local m = C.options(q.opts, schemeknown, "\\cartPositionScheme")
  local s, err = O.guarded(function()
    local art, path = trim(C.clock(q.expr)), {}
    local arts = { ["point line"] = 1, ["point plane"] = 1, lines = 1, ["plane lines"] = 1, ["line plane"] = 1, planes = 1, ["three planes"] = 1 }
    local brief = {}
    if not arts[art] and not R.trees[art] then
      local r, G, F, A = R.classify(list(art))
      art, path = r.art, r.path
      if bool(m.results, true) and bool(m.highlight, true) then brief = R.brief(r, G, F, A, { lang = q.lang }) end
      if not bool(m.highlight, true) then path = {} end
    end
    local function height(d) return brief[d] and brief[d][2] or 0 end
    -- jede Formelzeile hoechstens so breit wie der Kasten
    local function result(b)
      if not b then return "" end
      local L = {}
      for x in (b[1]:gsub("%$\\\\%$", "$\1$") .. "\1"):gmatch("(.-)\1") do L[#L + 1] = x:find("^%$[^$]*%$$") and "\\cartfit{" .. x .. "}" or x end
      local t = table.concat(L, "\\\\")
      return "\\\\[2pt]{\\normalfont\\scriptsize\\arraycolsep=1pt " .. t .. "}"
    end
    local y = { [0] = 0 }          -- Hoehen der Ebenen des Baums
    local T = R.scheme(art, { lang = q.lang, texts = C.texts(q.opts, "texts") })
    local wide = number(m.width, ({ ["three planes"] = 2.3, spheres = 2.2, circles = 2.2 })[art] or 2.6, "width")
    for d = 1, 3 do y[d] = y[d - 1] + (art == "three planes" and 2.8 or 2.1) + (height(d - 1) + math.max(height(d), brief.result and brief.result[2] or 0)) / 2 end
    local col = q.bw and "black" or m.color or "cartresult"
    local out, leaf = {}, 0
    local on0 = #path > 0
    local count = 0
    -- liefert die Mitte des Teilbaums; on: Knoten auf dem Weg
    local limit = tonumber(m.step) or math.huge      -- Bildfolge: Weg bis zu dieser Tiefe
    C.stepcount(#path + 1)
    local function walk(t, depth, on)
      local seen = on and depth < limit
      count = count + 1
      local id = count
      local x
      if type(t) == "string" then
        x = leaf * (wide + 0.15)
        leaf = leaf + 1
      else
        local X, E_ = {}, {}
        for i = 2, #t do
          local yes = on and path[depth + 1] == i - 1
          local c, cid = walk(t[i][2], depth + 1, yes)
          X[#X + 1] = c
          E_[#E_ + 1] = { cid, t[i][1], yes }
        end
        x = (X[1] + X[#X]) / 2
        t.x, t.E = x, E_
      end
      out[#out + 1] = ("\\node[%s,text width=%.2fcm%s] (cartn%d) at (%.3f,%.3f) {%s};"):format(type(t) == "string" and "cart result" or "cart question", wide - 0.27 + (on and type(t) == "table" and brief[depth] and 0.9 or 0),
        seen and (",draw=" .. col .. ",line width=1.1pt") or "", id, x, -y[depth],
        type(t) == "string" and t .. (seen and result(brief.result) or "") or t[1] .. (seen and result(brief[depth]) or ""))
      for _, e in ipairs(type(t) == "table" and t.E or {}) do
        out[#out + 1] = ("\\draw[cart branch%s] (cartn%d) -- node[cart answer] {%s} (cartn%d);"):format(e[3] and depth + 1 < limit and (",draw=" .. col .. ",line width=1.1pt") or "", id, e[2], e[1])
      end
      return x, id
    end
    walk(T, 0, on0)
    return ("\\begin{tikzpicture}[x=%scm,y=%scm,cart scheme]"):format(number(m.scale, 1, "scale"), number(m.scale, 1, "scale")) .. table.concat(out) .. "\\end{tikzpicture}"
  end)
  if not s then C.warn(err) return "\\textbf{??}" end
  return s
end
return M
