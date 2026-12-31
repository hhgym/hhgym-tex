-- hhgym-atom-radial.lua -- Radialfunktionen des Wasserstoffatoms: \atomRadial (Bibliothek orbitals)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local V, D = T.V, T.D
  local W = require("hhgym-atom-calc-wave")
  local max, min, abs = math.max, math.min, math.abs

  T.known.atomRadial = { "show;to;width;height;labels;maxima;nodes;unit;z;grid;stages" }
  function T.cmd.atomRadial(q, m, C, args)
    local o = C.o
    local L = T.list("{" .. args[1] .. "}")
    local Z = T.num(m.z, 1)
    local F, to = {}, 0
    for _, s in ipairs(L) do
      local n, l = s:match("^(%d)([spdf])")
      n, l = tonumber(n), T.E.lnum[l]
      if not n or n <= l then T.warn("Orbital '" .. s .. "' gibt es nicht") else
        F[#F + 1] = { n = n, l = l, f = W.radial(n, l, Z), name = n .. "\\mathrm{" .. T.E.letter[l] .. "}" }
        to = max(to, W.rmax(n, l, Z, 0.985))
      end
    end
    if #F == 0 then return end
    local pm = m.unit == "pm"
    local u = pm and V.bohr_radius or 1
    to = m.to and T.num(m.to, to) / u or to
    local show = m.show or "probability"
    local titles = { probability = { "4\\pi r^2\\,|\\psi|^2", "D(r)=r^2R^2" }, wave = { "R", "R(r)" }, density = { "R^2", "R(r)^2" } }
    if not titles[show] then T.warn("show=" .. show .. " unbekannt (probability, wave, density)") show = "probability" end
    local function g(f) return show == "probability" and function(r) return (r * f(r)) ^ 2 end or show == "density" and function(r) return f(r) ^ 2 end or f end
    local lo, hi = 0, 0
    for _, x in ipairs(F) do
      x.g = g(x.f)
      for i = 0, 400 do local v = x.g(to * i / 400 + 1e-9) lo, hi = min(lo, v), max(hi, v) end
    end
    if show ~= "probability" then                          -- s-Funktionen sind am Kern sehr gross
      local s = 0
      for _, x in ipairs(F) do for i = 8, 400 do s = max(s, abs(x.g(to * i / 400))) end end
      hi = min(hi, 2.2 * s)
    end
    local w, h = T.num(m.width, 8), T.num(m.height, 4.5)
    C.staged = T.flag(m.stages, true)
    local px, py = T.axes(C, { x1 = 0, x2 = to * u, y1 = lo * 1.1, y2 = hi * 1.08, w = w, h = h, yticks = false, grid = T.flag(m.grid),
      x = T.math("r") .. " in " .. (pm and "pm" or T.math("a_0")), y = T.math(titles[show][2]) })
    local spots = {}
    for i, x in ipairs(F) do
      if C.staged then T.stage(C, 1 + i) end
      local a = 0
      if show ~= "probability" and x.g(1e-9) > hi * 1.08 then
        local z = W.zeros(function(r) return x.g(r) - hi * 1.08 end, 1e-9, to, 400) a = z[1] or 0
      end
      local run = D.graph(x.g, a + 1e-9, to, to / 60)
      for _, r in ipairs(run) do for k = 1, #r, 2 do r[k], r[k + 1] = px(r[k] * u), py(r[k + 1]) end end
      o:run("atom curve, atom curve " .. ((i - 1) % 4 + 1), run)
      -- groesstes Maximum
      local best, bv = 0, -1
      for k = 1, 2000 do local r = to * k / 2000 local v = x.g(r) if v > bv and r > a then best, bv = r, v end end
      if T.flag(m.maxima) and show == "probability" then
        o:line("atom help line", { px(best * u), py(0) }, { px(best * u), py(bv) })
      end
      if T.flag(m.nodes) then
        for _, r in ipairs(W.zeros(x.f, to * 1e-3, to, 600)) do o:node("atom node point", { px(r * u), py(0) }, "") end
      end
      if m.labels ~= "none" then
        local r = show == "probability" and best or a + 0.12 * i * to
        local X, Yy, text = px(r * u), py(x.g(r)) + 0.03, x.name
        if show == "probability" then
          if T.flag(m.maxima) then text = text .. "{:}\\," .. T.sig(C, best * u, 3) .. (pm and "\\,\\mathrm{pm}" or "\\,a_0") end
          for _ = 1, 9 do for _, p in ipairs(spots) do if abs(p[1] - X) < (T.flag(m.maxima) and 1.9 or 0.6) and abs(p[2] - Yy) < 0.36 then Yy = p[2] + 0.37 end end end
          spots[#spots + 1] = { X, Yy }
        end
        o:node("atom curve label, anchor=" .. (show == "probability" and "south" or "south west"), { X, Yy }, T.math(text))
      end
    end
  end
end
