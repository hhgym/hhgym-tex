-- hhgym-solids-shells.lua -- Muscheln und Schneckenhaeuser (Bibliothek shells)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Ein Querschnitt (Ellipse a x b, Abstand d von der Achse) laeuft um die z-Achse und
-- waechst je Umlauf um den Faktor growth; h senkt ihn dabei ab (Turmhoehe).
return function(S)
  local num, numlist = S.num, S.numlist
  local M = S.CSG.point
  local floor, rad = math.floor, math.pi / 180
  local function s(x) return math.sin(x * rad) end
  local function c(x) return math.cos(x * rad) end
  -- growth, turns, a, b, d, h, tilt, ribs, rib height, spiral ribs
  S.shellpresets = {
    nautilus = { growth = 3, turns = 2.6, a = 0.5, b = 0.42, d = 0.5, h = 0 },
    ammonite = { growth = 1.75, turns = 4.5, a = 0.24, b = 0.24, d = 0.78, h = 0, ribs = 26, ribheight = 0.09 },
    turritella = { growth = 1.28, turns = 9, a = 0.36, b = 0.4, d = 0.3, h = 3.4, cords = 5, cordheight = 0.05 },
    snail = { growth = 2, turns = 4.5, a = 0.5, b = 0.5, d = 0.46, h = 0.9 },
    whelk = { growth = 1.7, turns = 6, a = 0.42, b = 0.72, d = 0.36, h = 1.75, ribs = 11, ribheight = 0.1 },
    cone = { growth = 1.35, turns = 6, a = 0.42, b = 1.15, d = 0.36, h = 1.2, tilt = -20 },
    wentletrap = { growth = 1.42, turns = 7, a = 0.33, b = 0.33, d = 0.38, h = 2.1, ribs = 14, ribheight = 0.16 },
    planorbis = { growth = 1.6, turns = 5, a = 0.22, b = 0.26, d = 0.78, h = 0.1 },
  }
  local presets = S.shellpresets
  local names = { "nautilus", "ammonite", "turritella", "snail", "whelk", "cone", "wentletrap", "planorbis" }
  local function build(q, o, info)
    local g, n = num(o.growth, q.growth), num(o.turns, q.turns)
    local a, b, d, h = num(o.a, q.a), num(o.b, q.b), num(o.d, q.d), num(o.h, q.h)
    local tilt = num(o.tilt, q.tilt or 0)
    local ribs, rh = num(o.ribs, q.ribs or 0), num(o["rib height"], q.ribheight or 0.1)
    local cords, ch = num(o.cords, q.cords or 0), num(o["cord height"], q.cordheight or 0.05)
    local size = num(o.size, 1.4)
    local gr = o.grid and o.grid ~= true and numlist(o.grid) or {}
    local nu, nv = floor(gr[1] or math.max(24, 4 * ribs) * n), floor(gr[2] or math.max(18, 6 * cords))
    local P = S.gridsurface(function(u, w)
      local k = size * g ^ (u / 360)
      local e = 1
      if ribs > 0 then e = e + rh * math.max(0, c(ribs * u)) ^ 2 end
      if cords > 0 then e = e + ch * c(cords * w) end
      local x, z = a * e * c(w), b * e * s(w)
      local r = d + x * c(tilt) - z * s(tilt)
      return M(k * r * c(u), k * r * s(u), k * (x * s(tilt) + z - h))
    end, -360 * n, 0, 0, 360, nu, nv, false, true)
    info.smooth = true; info.open = true; info.contour = true; info.crease = 75
    -- Spitze nach oben, Hoehe bei 0 beginnen
    local z0 = math.huge
    for _, p in ipairs(P.vertices) do z0 = math.min(z0, p.z) end
    for i, p in ipairs(P.vertices) do P.vertices[i] = M(p.x, p.y, p.z - z0) end
    local f = P.map
    P.map = function(u, w) local p = f(u, w) return M(p.x, p.y, p.z - z0) end
    if S.CSG.volume(P) < 0 then S.flip(P) end
    return P, info
  end
  function S.flip(P)
    for i, f in ipairs(P.facets) do
      local t, q = {}, {}
      for j = #f, 1, -1 do t[#t + 1] = f[j]; if P.uv then q[#q + 1] = P.uv[i][j] end end
      P.facets[i] = t; if P.uv then P.uv[i] = q end
    end
  end
  -- shell[type=nautilus, ...]; auch direkt "nautilus shell" usw.
  S.addkind({ "shell", "muschel", "schnecke" }, function(o, info)
    local t = o.type and require("hhgym-base").trim(o.type):lower() or "snail"
    return build(presets[t] or error("hhgym-solids: unknown shell type '" .. t .. "'"), o, info)
  end)
  for _, n in ipairs(names) do
    S.addkind({ n .. " shell" }, function(o, info) return build(presets[n], o, info) end)
  end
end
