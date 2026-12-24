-- hhgym-solids-boolean.lua -- zusammengesetzte Koerper (Bibliothek boolean)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(S)
  local CSG = S.CSG
  local v = S.vec
  local num, bool, trim = S.num, S.bool, require("hhgym-base").trim
  local ops = { ["+"] = "union", ["-"] = "difference", ["*"] = "intersection" }

  -- Ausdruck mit + - * und Klammern; get(name) liefert einen Koerper
  function S.booleval(expr, get)
    local s = expr:gsub("∪", "+"):gsub("∩", "*"):gsub("∖", "-"):gsub("\\cup%s*", "+"):gsub("\\cap%s*", "*")
      :gsub("\\setminus%s*", "-")
    local pos = 1
    local function peek() pos = s:find("%S", pos) or #s + 1; return s:sub(pos, pos) end
    local sum
    local function atom()
      if peek() == "(" then
        pos = pos + 1
        local r = sum()
        if peek() ~= ")" then error("missing ) in '" .. expr .. "'") end
        pos = pos + 1
        return r
      end
      local a, b, name = s:find("^([^%s%+%-%*%(%)]+)", pos)
      if not a then error("cannot read '" .. expr .. "'") end
      pos = b + 1
      return get(name)
    end
    local function apply(A, B, op)
      local R = CSG.op(A, B, ops[op])
      R.tag = {}
      for f, src in ipairs(R.src) do R.tag[f] = (src == 1 and A or B).tag[R.face[f]] end
      return R
    end
    local function prod()
      local A = atom()
      while peek() == "*" do pos = pos + 1; A = apply(A, atom(), "*") end
      return A
    end
    function sum()
      local A = prod()
      while true do
        local c = peek()
        if c ~= "+" and c ~= "-" then return A end
        pos = pos + 1
        A = apply(A, prod(), c)
      end
    end
    local R = sum()
    if pos <= #s and peek() ~= "" then error("cannot read '" .. expr .. "'") end
    return R
  end

  -- Operand vorbereiten: jede Flaeche weiss, aus welchem Teil sie stammt
  local function operand(P, info, fill, name)
    if not S.isclosed(P) then error("solid '" .. tostring(name) .. "' is not closed") end
    local Q = S.copypoly(P)
    local base = { smooth = info.smooth, fill = fill, name = name }
    Q.tag = {}
    for i in ipairs(Q.facets) do Q.tag[i] = P.tag and P.tag[i] or base end
    Q.uv = nil
    if CSG.volume(Q) < 0 then
      for i, f in ipairs(Q.facets) do
        local g = {}
        for j = #f, 1, -1 do g[#g + 1] = f[j] end
        Q.facets[i] = g
      end
    end
    return Q
  end
  S.booloperand = operand

  -- \solidCombine[Optionen]{Name}{Ausdruck}
  S.objects.combine = function(sc, obj, op, B)
    local name = trim(obj.args[1])
    local used, names = {}, {}
    local P = S.booleval(obj.args[2], function(n)
      local sol = sc.solids[n]
      if not sol then error("unknown solid '" .. n .. "' in \\solidCombine") end
      used[#used + 1] = sol
      for _, np in ipairs(sol.namedpts or {}) do names[#names + 1] = np end
      return operand(sol.P, sol.info, sol.o.fill and S.stripbraces(sol.o.fill) or nil, n)
    end)
    if #P.facets == 0 then S.warn("\\solidCombine: '" .. obj.args[2] .. "' is empty") end
    if not bool(op.keep, false) then
      for _, u in ipairs(used) do u.hiddenall = true; u.consumed = true end
    end
    if op["color by"] == nil and not op.fill then op["color by"] = "part" end
    P = S.place(P, op)
    local sol = { P = P, info = { smooth = false, kind = "combine" }, o = op, name = name, kind = "combine" }
    if not (op.shift or op.at or op.rotate or op["rotate x"] or op["rotate y"] or op["rotate z"] or op.scale) then sol.namedpts = names end
    sc.solids[name] = sol; S.registry[name] = sol
    sc.order[#sc.order + 1] = sol
    B.push({ kind = "solid", sol = sol })
    for _, p in ipairs(P.vertices) do B.track(p, sol) end
    S.storevalues(name, P)
  end

  -- \solidIntersection[Optionen]{A}{B}
  S.objects.intersection = function(sc, obj, op, B)
    local X = {}
    for i = 1, 2 do
      local n = trim(obj.args[i])
      X[i] = sc.solids[n] or S.registry[n] or error("unknown solid '" .. n .. "' in \\solidIntersection")
    end
    if op.color == nil then op.color = "red!80!black" end
    if op.width == nil then op.width = "1.2" end
    local len, C = 0, CSG.curves(X[1].P, X[2].P)
    for _, L in ipairs(C) do
      for i = 1, #L - (L.closed and 0 or 1) do len = len + v.norm(v.sub(L[i % #L + 1], L[i])) end
      local o = {}
      for k, x in pairs(op) do o[k] = x end
      o.cycle = L.closed or nil
      B.push({ kind = "path", pts = L, op = o, lift = 0.004 })
      for _, p in ipairs(L) do B.track(p) end
    end
    if op.name then S.values[trim(op.name)] = { length = len, curves = #C } end
  end

  -- Fertige Koerper (auch fuer hhgym-descriptive ueber tsolids.make) ----------
  local function mk(kind, spec, fill)
    local o, order = S.parsekeys(spec)
    o.__order = order
    local P, info = S.make(kind, o)
    return operand(P, info, fill, kind)
  end
  local function fold(A, B, op)
    return S.booleval("A" .. op .. "B", function(n) return n == "A" and A or B end)
  end
  local function done(P, info) info.smooth = false; info.combined = true; return P, info end

  -- boolean[expression=A-B, A={cube, a=3}, B={cylinder, r=1, h=4}]
  S.addkind({ "boolean", "combination" }, function(o, info)
    local P = S.booleval(S.stripbraces(o.expression or o.expr or ""), function(n)
      local spec = o[S.normkey(n)]
      if not spec or spec == true then error("boolean: no solid given for '" .. n .. "'") end
      spec = S.stripbraces(spec)
      local l = S.splitlist(spec)
      local kind = table.remove(l, 1)
      local rest = table.concat(l, ",")
      return mk(kind, rest, S.parsekeys(rest).fill)
    end)
    return done(P, info)
  end)
  -- Wuerfel mit Bohrungen: a, r, n; axes=x|xy|xyz; square
  S.addkind({ "drilled cube", "gebohrter wuerfel", "gebohrter würfel" }, function(o, info)
    local a, r, n = num(o.a, 3), num(o.r, nil), math.floor(num(o.n, 48))
    r = r or a / 4
    local P = mk("cube", "a=" .. a .. ",center")
    local ax = o.axes and trim(o.axes) or "z"
    for _, d in ipairs({ "x", "y", "z" }) do
      if ax:find(d) then
        local rot = d == "x" and ",rotate y=90" or d == "y" and ",rotate x=90" or ""
        local Q
        if bool(o.square, false) then
          Q = mk("cuboid", string.format("a=%f,b=%f,c=%f,center", 2 * r, 2 * r, 1.4 * a) .. rot)
        else
          Q = mk("cylinder", string.format("r=%f,h=%f,n=%d,center", r, 1.4 * a, n) .. rot)
        end
        P = fold(P, Q, "-")
      end
    end
    return done(P, info)
  end)
  -- Steinmetz-Koerper: Durchschnitt von 2 oder 3 gleich dicken Zylindern
  S.addkind({ "steinmetz", "bicylinder", "tricylinder", "steinmetz solid" }, function(o, info)
    local r, n = num(o.r, 1.5), math.floor(num(o.n, 48))
    local c = math.floor(num(o.cylinders, info.kind == "tricylinder" and 3 or 2))
    local spec = string.format("r=%f,h=%f,n=%d,center", r, 2.6 * r, n)
    local P = fold(mk("cylinder", spec), mk("cylinder", spec .. ",rotate y=90"), "*")
    if c >= 3 then P = fold(P, mk("cylinder", spec .. ",rotate x=90"), "*") end
    return done(P, info)
  end)
  -- Reuleaux-Tetraeder: Durchschnitt von vier Kugeln um die Ecken
  S.addkind({ "reuleaux tetrahedron", "reuleauxtetraeder" }, function(o, info)
    local a, n = num(o.a, 2), math.floor(num(o.n, 40))
    local T = S.make("tetrahedron", S.parsekeys("a=" .. a))
    local P
    for _, q in ipairs(T.vertices) do
      local K = mk("sphere", string.format("r=%f,n=%d,m=%d,at={%f,%f,%f}", a, n, math.floor(n / 2), q.x, q.y, q.z))
      P = P and fold(P, K, "*") or K
    end
    return done(P, info)
  end)
  -- Linse: Durchschnitt zweier Kugeln (Radius r, Mittenabstand d)
  S.addkind({ "lens", "linse" }, function(o, info)
    local r, d, n = num(o.r, 2), num(o.d, 2.4), math.floor(num(o.n, 48))
    local s = string.format("r=%f,n=%d,m=%d", r, n, math.floor(n / 2))
    return done(fold(mk("sphere", s .. ",at={0,0," .. d / 2 .. "}"), mk("sphere", s .. ",at={0,0," .. -d / 2 .. "}"), "*"), info)
  end)
  -- Wuerfelgebaeude aus dem Bauplan: heights={{hinten},...,{vorn}}, a = Kantenlaenge
end
