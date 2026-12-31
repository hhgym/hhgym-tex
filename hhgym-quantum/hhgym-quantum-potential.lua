-- hhgym-quantum-potential.lua -- \quantDraw: Potential mit Energien und Wellenfunktionen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   T.problem(art, m)   Potential und Zustaende nach den Optionen: R (hhgym-quantum-calc-potential), first (kleinste Quantenzahl), N Elektronen
return function(T)
  local A, D = T.A, T.D
  local P = require("hhgym-quantum-calc-potential")
  local Lv = require("hhgym-base-levels")
  local max, min, abs, huge, floor = math.max, math.min, math.abs, math.huge, math.floor
  T.P = P
  local kinds = { well = "well", harmonic = "harmonic", ["double well"] = "double", wells = "chain", ["step well"] = "step",
    triangle = "triangle", morse = "morse", dye = "dye", term = "term" }
  T.potentialkinds = kinds
  T.potentialkeys = "width;depth;mass;particle;quantum;gap;count;step height;field;a;potential;range;chain;levels;electrons"
  T.known.quantDraw = { T.potentialkeys .. ";show;size;height;labels;scale;axis;stages;energy unit;amplitude;fill;transitions;" .. A.transitionkeys }

  function T.problem(name, m)
    local k = kinds[name]
    if not k then T.warn("Potential '" .. name .. "' unbekannt (well, dye, step well, double well, wells, harmonic, triangle, morse, term)") k = "well" end
    local mass = T.q(m.mass, "1", 1)
    if m.particle then local ob = T.O.find(m.particle) if ob and ob.m > 0 then mass = ob.m / T.O.me else T.warn("particle=" .. m.particle .. " unbekannt") end end
    local t = { kind = k, mass = mass, width = T.q(m.width, "nm", 1), depth = T.q(m.depth, "eV"), quantum = T.q(m.quantum, "eV"), gap = T.q(m.gap, "nm"),
      count = T.int(m.count, 3, 1, 12), step = T.q(m["step height"], "eV"), field = T.q(m.field, "1"), a = T.q(m.a, "1") }
    local N = m.electrons and T.int(m.electrons, 0, 0, 60)
    if k == "dye" then
      local p = T.int(m.chain, 5, 1, 21)
      if p % 2 == 0 then T.warn("chain=" .. p .. ": eine Kette zwischen zwei Stickstoffatomen hat ungerade viele C-Atome") p = p + 1 end
      t.kind = "well"
      t.width, N = P.dye(p)
      t.depth = nil
    elseif k == "term" then
      t.f = T.R.fun(m.potential or "20*x^2", "x")
      if not t.f then t.f = function(x) return 20 * x * x end end
      if m.range then t.x1, t.x2 = T.R.range(m.range) end
    elseif k == "double" and not m.width then t.width = 0.5
    elseif k == "chain" and not m.width then t.width = 0.5 end
    if (k == "double" or k == "chain") and not t.gap then t.gap = 0.1 end
    if t.width <= 0 then T.warn("width muss positiv sein") t.width = 1 end
    local count = T.int(m.levels, N and max(3, math.ceil(N / 2) + 1) or k == "chain" and 2 * t.count or 4, 1, 40)
    local R = P.solve(t, count)
    R.kind, R.first, R.electrons, R.t = k, (k == "harmonic" or k == "morse") and 0 or 1, N or 0, t
    if #R.S == 0 then T.warn("das Potential bindet keinen Zustand") end
    return R
  end

  function T.cmd.quantDraw(q, m, C, args)
    local o = C.o
    local R = T.problem(args[1] ~= "" and args[1] or "well", m)
    local S = R.S
    if #S == 0 then return end
    local w, h = T.num(m.size, 3.6), T.num(m.height, R.kind == "chain" and 5 or 6)
    local f0 = R.first
    local open = R.walls or R.leftwall
    local mg = R.margin or 0
    local xa, xb = R.x1 - (R.walls and 0 or mg), R.x2 + mg
    local function px(x) return w * (x - xa) / (xb - xa) end
    local function wx(c) return xa + c / w * (xb - xa) end
    local lo = 0
    if R.kind == "term" then lo = huge for i = 0, 300 do lo = min(lo, R.V(xa + (xb - xa) * i / 300)) end end
    local finite = R.top < huge
    local hi = finite and R.top or S[#S].E
    local even = m.scale == "even"
    if m.scale and not even and m.scale ~= "true" then T.warn("scale=" .. tostring(m.scale) .. " unbekannt (true, even)") end
    if R.kind == "term" then hi = S[#S].E end
    local top = finite and R.kind ~= "term" and 0.94 * h or 0.88 * h
    local function py(e) return top * (e - lo) / (hi - lo) end
    for n, s in ipairs(S) do s.y = even and 0.5 + (n - 1) * (h - 0.9) / max(1, #S - 1) or py(s.E) end
    C.staged = T.flag(m.stages, true)
    -- Potential: Flaeche unter der Kurve und die Kurve selbst
    local cut = h + 0.25
    local function V(c) return min(cut, max(0, py(min(1e9, R.V(wx(c)))))) end
    if not even or R.walls then
      if R.segments then
        local L, yd = { { 0, 0 }, { 0, top } }, top
        for _, g in ipairs(R.segments) do for _, p in ipairs { { g[1], yd }, { g[1], 0 }, { g[2], 0 }, { g[2], yd } } do L[#L + 1] = { px(p[1]), p[2] } end end
        L[#L + 1] = { w, yd } L[#L + 1] = { w, 0 }
        if m.fill ~= "none" then o:poly("quant wall", L, true) end
        table.remove(L, 1) L[#L] = nil
        o:poly("quant potential", L)
      elseif R.walls then
        local L = { { 0, cut }, { 0, 0 }, { w, 0 }, { w, cut } }
        if R.kind == "step" and not even then
          local y1 = py(R.V(R.x2))
          L = { { 0, cut }, { 0, 0 }, { w / 2, 0 }, { w / 2, y1 }, { w, y1 }, { w, cut } }
          if m.fill ~= "none" then o:rect("quant wall", w / 2, 0, w, y1) end
        end
        if m.fill ~= "none" then o:rect("quant wall", -0.3, 0, 0, cut) o:rect("quant wall", w, 0, w + 0.3, cut) end
        o:poly("quant potential", L)
      else
        local L, a, b = {}, 0, w
        for i = 0, 200 do
          local c = w * i / 200
          if py(min(1e9, R.V(wx(c)))) <= cut then L[#L + 1] = { c, V(c) } end
        end
        if m.fill ~= "none" then
          local F = {} for i, p in ipairs(L) do F[i] = p end
          F[#F + 1] = { L[#L][1], 0 }
          if not R.leftwall then table.insert(F, 1, { L[1][1], 0 }) end
          o:poly("quant wall", F, true)
        end
        if R.leftwall then
          if m.fill ~= "none" then o:rect("quant wall", -0.3, 0, 0, cut) end
          table.insert(L, 1, { 0, 0 }) table.insert(L, 1, { 0, cut })
        end
        o:poly("quant potential", L)
      end
    end
    local show = m.show or "wave"
    if not (show == "wave" or show == "density" or show == "none" or show == "both") then T.warn("show=" .. show .. " unbekannt (wave, density, both, none)") end
    local f, unit = A.energyunit(m)
    local side = R.walls and 0.3 or 0
    local left, right = {}, {}
    for n, s in ipairs(S) do
      if C.staged then T.stage(C, n) end
      local gap = min((S[n + 1] and S[n + 1].y or s.y + 2) - s.y, n > 1 and s.y - S[n - 1].y or 9)
      local a = T.num(m.amplitude, max(min(0.42, 0.42 * gap), 0.16))
      -- Strich zwischen den Umkehrpunkten, bei Kastenformen ueber die ganze Breite
      local x1, x2 = 0, w
      if not (R.segments or R.walls) and not even then
        for i = 0, 400 do if R.V(wx(w * i / 400)) <= s.E then x1 = w * i / 400 break end end
        for i = 400, 0, -1 do if R.V(wx(w * i / 400)) <= s.E then x2 = w * i / 400 break end end
      end
      o:line("quant level", { x1, s.y }, { x2, s.y })
      local peak = 0
      for i = 0, 600 do peak = max(peak, abs(s.psi(wx(w * i / 600)))) end
      -- Teil, in dem etwas zu sehen ist
      local c1, c2 = 0, w
      while c1 < w / 2 and abs(s.psi(wx(c1))) < 0.004 * peak do c1 = c1 + w / 200 end
      while c2 > w / 2 and abs(s.psi(wx(c2))) < 0.004 * peak do c2 = c2 - w / 200 end
      local st = w / (10 * n + 40)
      if show == "density" or show == "both" then
        local r = D.graph(function(x) return s.y + 1.5 * a * (s.psi(wx(x)) / peak) ^ 2 end, c1, c2, st)
        local L = { { c1, s.y } }
        for _, p in ipairs(r) do L[#L + 1] = p end
        L[#L + 1] = { c2, s.y }
        o:run("quant density", L)
      end
      if show == "wave" or show == "both" then o:run("quant wave", D.graph(function(x) return s.y + a * s.psi(wx(x)) / peak end, c1, c2, st)) end
      left[n] = { y = s.y, text = T.math((R.kind == "morse" and "v=" or "n=") .. (n - 1 + f0)), stage = C.staged and n or nil }
      right[n] = { y = s.y, text = T.math(T.sig(C, s.E * f, T.int(m.digits, 3, 1, 9)) .. "\\," .. unit), stage = C.staged and n or nil }
      for e = 1, min(2, R.electrons - 2 * (n - 1)) do
        local x, d = w / 2 + (e == 1 and -0.12 or 0.12), e == 1 and 0.17 or -0.17
        o:line("quant spin arrow", { x, s.y - d }, { x, s.y + d })
      end
    end
    local lb = m.labels
    if lb ~= "none" then
      local g = { gap = 0.3, style = "quant level label", line = "quant label line", lead = 0.22 }
      if lb ~= "energy" then g.items, g.x, g.side = left, -side, "left" Lv.label(o, g) end
      if lb ~= "n" then g.items, g.x, g.side = right, w + side, "right" Lv.label(o, g) end
    end
    o:stage(1)
    if m.axis ~= "none" and R.kind ~= "harmonic" and R.kind ~= "morse" and R.kind ~= "triangle" and R.kind ~= "term" then
      local s = R.segments and R.segments[1] or { R.x1, R.x2 }
      o:line("quant measure", { px(s[1]), -0.2 }, { px(s[2]), -0.2 })
      T.lab(C, "quant label, anchor=north", { (px(s[1]) + px(s[2])) / 2, -0.24 }, T.math("L=" .. T.length(C, s[2] - s[1], 3)))
    elseif m.axis ~= "none" then
      o:line("quant axis, quant axis arrow", { -0.1, 0 }, { w + 0.4, 0 })
      T.lab(C, "quant axis label, anchor=north", { w + 0.4, -0.02 }, "$x$")
    end
    local list = A.transitions(m.transitions)
    if R.kind == "dye" and not m.transitions then local n = R.electrons // 2 list = { { path = n .. ">" .. n + 1, opts = "" } } end
    if #list > 0 then
      local H = {}
      local function at(n) return type(n) == "number" and S[n - f0 + 1] end
      function H.energy(n) return at(n) and at(n).E end
      function H.order(n) return at(n) and n end
      function H.draw(t, kind, nm, dE, i, cnt)
        A.levelarrow(C, t, kind, nm, dE, w * (R.electrons > 0 and 0.62 + 0.3 * (i - 0.5) / cnt or 0.25 + 0.5 * (i - 0.5) / cnt), at(t.from).y, at(t.to).y)
      end
      C.stagebase = #S
      m.length = m.length or "0.9"
      if m.medium == nil then m.medium = "vacuum" end
      A.drawtransitions(C, H, list)
    end
  end
end
