-- hhgym-curves-roulettes.lua -- Rollkurven beliebiger Kurven (Bibliothek roulettes)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local Cu, K = T.Cu, T.K
  if T.kinds.roulette then return end
  -- roulette, fixed=<Kurve>, rolling=<Kurve>, point=(x,y) (im System der rollenden
  -- Kurve), side=left|right, turns=<n>, start=<t>, contact=<t der rollenden Kurve>
  function T.kinds.roulette(ctx)
    local m, env = ctx.m, ctx.env
    local A = T.lookup(ctx.defs, m.fixed or "line={(0,0)(10,0)}", ctx.upto)
    local B = T.lookup(ctx.defs, m.rolling or "circle, r=1", ctx.upto)
    if not (A and B) then return nil, "roulette braucht fixed und rolling" end
    local F, G = A.pieces[1], B.pieces[1]
    local side = m.side == "right" and -1 or 1
    local start = T.num(m.start, F.a, env)
    local a, b = T.range(m.domain, env)
    if not a then
      a, b = F.a, F.b
      if F.closed then b = F.a + (F.b - F.a) * T.num(m.turns, 1, env) end
    end
    local contact = T.num(m.contact, G.a, env)
    if not G.closed and not m.contact and G.a < 0 and G.b > 0 then contact = 0 end
    if not F.closed and not m.start and F.a < 0 and F.b > 0 then start = 0 end
    local place = Cu.rolling(F, G, side, start, contact)
    local q = T.point(m.point, env) or { 0, 0 }
    -- offene rollende Kurve: nur so weit, wie sie reicht
    local u0, L = G:S(contact), G:L()
    local s0 = F:S(start)
    local P = Cu.piece(function(t)
      if not G.closed then
        local u = u0 + side * (F:S(t) - s0)
        if u < -1e-6 or u > L + 1e-6 then return nil end
      end
      local M = place(t)
      return M and Cu.apply(M, q)
    end, a, b)
    local p0, p1 = P:p(a), P:p(b)
    local M0, M1 = place(a), place(b)
    if F.closed and p0 and p1 and M0 and M1 and Cu.dist(p0, p1) < 1e-6 and Cu.dist(M0, M1) < 1e-6 then
      P = Cu.piece(P.raw, a, b, { closed = true })
    end
    return { pieces = { P }, roll = { fixed = A, rolling = B, place = place, F = F, G = G, point = q } }
  end

  function T.cmd.roulette(q)
    local C = T.get(q)
    if not C then return end
    local R = C.roll
    if not R then T.warn("\\curveRoulette braucht eine Kurve der Art roulette") return end
    local m, rest = T.split_opts(q.opts, T.set("fixed;arm;contact;roller;solution;label;name"))
    if K.bool(m.fixed, true) then
      for _, P in ipairs(R.fixed.pieces) do
        local runs, cl = T.runs_of(R.fixed, P, P.a, P.b, R.fixed.box)
        T.path("curve fixed", runs, cl)
      end
    end
    local L = T.places(C, q.args[2])
    for i, w in ipairs(L) do
      local M, p = R.place(w[2])
      if M then
        local function mv(x) return Cu.apply(M, x) end
        if K.bool(m.roller, true) then
          for _, P in ipairs(R.rolling.pieces) do
            local runs, cl = T.runs_of(R.rolling, P, P.a, P.b, R.rolling.box)
            for _, r in ipairs(runs) do
              r[1] = mv(r[1])
              for j = 2, #r do r[j] = { mv(r[j][1]), mv(r[j][2]), mv(r[j][3]) } end
            end
            T.path(T.sty("curve roller", (cl and "" or "fill=none,") .. rest), runs, cl)
          end
        end
        local e = mv(R.point)
        if K.bool(m.arm, true) then
          -- Arm vom Mittelpunkt (geschlossene Kurven: Schwerpunkt) oder Beruehrpunkt
          local from = p
          if R.G.closed then
            local _, c = Cu.area(R.G)
            if c then from = mv(c) end
          end
          T.lines("curve arm", { { from, e } })
        end
        if K.bool(m.contact, true) then T.dot("curve contact", p) end
        T.dot("curve tracer", e)
        if m.name then T.coordinate(#L > 1 and m.name .. "-" .. i or m.name, e) end
        if m.label and i == 1 then T.label(m.label, e, nil, i) end
      end
    end
  end
end
