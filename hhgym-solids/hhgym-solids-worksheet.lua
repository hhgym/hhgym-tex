-- hhgym-solids-worksheet.lua -- Arbeitsblaetter (Bibliothek worksheet)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Ansichten auf Karopapier, Bauplaene von Wuerfelgebaeuden, Wuerfelnetze
return function(S)
  local num, numlist, bool, strip = S.num, S.numlist, S.bool, S.stripbraces
  local trim = require("hhgym-base").trim
  local floor = math.floor

  ----------------------------------------------------------------------------
  -- Wuerfelnetze: alle 35 Sechslinge; Netz, wenn beim Abrollen alle 6 Seiten vorkommen
  ----------------------------------------------------------------------------
  local function norm(C)
    local x0, y0 = math.huge, math.huge
    for _, q in ipairs(C) do x0 = math.min(x0, q[1]); y0 = math.min(y0, q[2]) end
    local D = {}
    for i, q in ipairs(C) do D[i] = { q[1] - x0, q[2] - y0 } end
    table.sort(D, function(a, b) return a[2] < b[2] or a[2] == b[2] and a[1] < b[1] end)
    local t = {}
    for i, q in ipairs(D) do t[i] = q[1] .. "," .. q[2] end
    return D, table.concat(t, ";")
  end
  local function canonical(C)
    local best, bk
    for m = 0, 1 do for r = 0, 3 do
      local D = {}
      for i, q in ipairs(C) do
        local x, y = q[1], q[2]
        if m == 1 then x = -x end
        for _ = 1, r do x, y = -y, x end
        D[i] = { x, y }
      end
      local E, k = norm(D)
      -- liegende Form bevorzugen
      local w, h = 0, 0
      for _, q in ipairs(E) do w = math.max(w, q[1]); h = math.max(h, q[2]) end
      k = (w >= h and "0" or "1") .. k
      if not bk or k < bk then best, bk = E, k end
    end end
    return best, bk
  end
  -- Seite des Wuerfels (1..6) unter jedem Feld beim Abrollen; nil, wenn doppelt
  function S.rollcube(C)
    local at = {}
    for i, q in ipairs(C) do at[q[1] .. "," .. q[2]] = i end
    local face, used, ok = {}, {}, true
    -- Lage: unten, oben, nord, sued, ost, west
    local function go(i, d)
      face[i] = d[1]
      if used[d[1]] then ok = false end
      used[d[1]] = true
      local x, y = C[i][1], C[i][2]
      local function try(dx, dy, e) local j = at[(x + dx) .. "," .. (y + dy)]; if j and not face[j] then go(j, e) end end
      try(1, 0, { d[5], d[6], d[3], d[4], d[2], d[1] })
      try(-1, 0, { d[6], d[5], d[3], d[4], d[1], d[2] })
      try(0, 1, { d[3], d[4], d[2], d[1], d[5], d[6] })
      try(0, -1, { d[4], d[3], d[1], d[2], d[5], d[6] })
    end
    -- Augenzahlen: gegenueber zusammen 7
    go(1, { 1, 6, 2, 5, 3, 4 })
    return ok and #C == 6, face
  end
  local nets, wrong
  local function enumerate()
    if nets then return end
    local list, seen = { { { 0, 0 } } }, {}
    for _ = 2, 6 do
      local new = {}
      seen = {}
      for _, C in ipairs(list) do
        local at = {}
        for _, q in ipairs(C) do at[q[1] .. "," .. q[2]] = true end
        for _, q in ipairs(C) do for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
          local x, y = q[1] + d[1], q[2] + d[2]
          if not at[x .. "," .. y] then
            local E = {}
            for i, p in ipairs(C) do E[i] = p end
            E[#E + 1] = { x, y }
            local F, k = canonical(E)
            if not seen[k] then seen[k] = true; F.key = k; new[#new + 1] = F end
          end
        end end
      end
      list = new
    end
    table.sort(list, function(a, b) return a.key < b.key end)
    nets, wrong = {}, {}
    for _, C in ipairs(list) do
      if S.rollcube(C) then nets[#nets + 1] = C else wrong[#wrong + 1] = C end
    end
  end
  function S.cubenets() enumerate() return nets, wrong end

  local function tikznet(C, o, w, ox, oy)
    local a = num(o.a, 0.6)
    local ok, face = S.rollcube(C)
    local hide = {}
    if bool(o.dice, false) and not S.solutions then
      -- nur drei Augenzahlen zeigen, die paarweise nicht gegenueber liegen
      local seen, n = {}, 0
      for i = 1, #C do
        local p = math.min(face[i], 7 - face[i])
        if seen[p] then hide[i] = true else seen[p] = true end
      end
    end
    for i, q in ipairs(C) do
      local x, y = ox + a * q[1], oy + a * q[2]
      w(string.format("\\path[solid cube net] (%.3f,%.3f) rectangle ++(%.3f,%.3f);", x, y, a, a))
      if bool(o.dice, false) and ok then
        w(string.format("\\node[%s] at (%.3f,%.3f) {%s};", hide[i] and "solid net blank" or S.solutions and "solid net dice" or "solid net dice",
          x + a / 2, y + a / 2, hide[i] and "" or tostring(face[i])))
      end
    end
    local W, H = 0, 0
    for _, q in ipairs(C) do W = math.max(W, a * (q[1] + 1)); H = math.max(H, a * (q[2] + 1)) end
    return W, H, ok
  end
  -- \solidCubeNet[a=, dice, wrong]{n}: das n-te der 11 Netze (wrong: der 24 anderen Sechslinge)
  function S.cubenet(n, opts, env)
    S.solutions = env.solutions
    enumerate()
    local o = S.parsekeys(opts)
    local L = bool(o.wrong, false) and wrong or nets
    local C = L[floor(num(n, 1))]
    if not C then error("hhgym-solids: \\solidCubeNet: number must be 1 to " .. #L) end
    local out = {}
    tikznet(C, o, function(s) out[#out + 1] = s end, 0, 0)
    return "\\begin{tikzpicture}[baseline=(current bounding box.center)]" .. table.concat(out) .. "\\end{tikzpicture}"
  end
  -- \solidNetPuzzle[count=6, columns=3, seed=1, a=]: welche Sechslinge sind Wuerfelnetze?
  function S.netpuzzle(opts, env)
    S.solutions = env.solutions
    enumerate()
    local o = S.parsekeys(opts)
    local n, cols, seed = floor(num(o.count, 6)), floor(num(o.columns, 3)), floor(num(o.seed, 1))
    local rng = (seed * 7919 + 17) % 2147483647
    local function rnd(k) rng = (rng * 48271) % 2147483647; return rng % k + 1 end
    for _ = 1, 5 do rnd(2) end
    local A, B = {}, {}
    for i, C in ipairs(nets) do A[i] = C end
    for i, C in ipairs(wrong) do if i > 1 then B[#B + 1] = C end end
    local good = o.nets and floor(num(o.nets, 3)) or math.ceil(n / 2)
    good = math.min(good, n, #A)
    local L = {}
    for i = 1, n do
      local from = (i <= good) and A or B
      if #from == 0 then break end
      L[i] = table.remove(from, rnd(#from))
    end
    for i = #L, 2, -1 do local j = rnd(i); L[i], L[j] = L[j], L[i] end
    local a = num(o.a, 0.5)
    o.a = tostring(a)
    local out = {}
    local function w(s) out[#out + 1] = s end
    local dx, y, k = num(o["column sep"], 6.2 * a + 0.8), 0, 1
    while k <= #L do
      local h, row = 0, {}
      for c = 1, cols do if L[k + c - 1] then
        for _, q in ipairs(L[k + c - 1]) do h = math.max(h, a * (q[2] + 1)) end
      end end
      for c = 1, cols do
        local C = L[k + c - 1]
        if C then
          local x = (c - 1) * dx
          local _, H, ok = tikznet(C, o, w, x, y - h)
          w(string.format("\\node[solid task label] at (%.3f,%.3f) {%s)};", x - 0.1, y - h + H, string.char(96 + (k + c - 2) % 26 + 1)))
          if S.solutions then
            w(string.format("\\node[solid solution mark] at (%.3f,%.3f) {%s};", x - 0.15, y - h + H - 0.55,
              ok and "$\\checkmark$" or "$\\times$"))
          end
        end
      end
      y = y - h - num(o["row sep"], 0.6)
      k = k + cols
    end
    return "\\begin{tikzpicture}[baseline=(current bounding box.center)]" .. table.concat(out) .. "\\end{tikzpicture}"
  end

  ----------------------------------------------------------------------------
  -- Bauplan eines Wuerfelgebaeudes (Blick von oben): Zahl der Wuerfel je Feld
  ----------------------------------------------------------------------------
  function S.plan(spec, opts, env)
    S.solutions = env.solutions
    S.flush()
    local o = S.parsekeys(opts)
    local rows = {}
    local K = S.registry[trim(spec)]
    local str = K and (K.o.heights or "{2,1},{1,0}") or spec
    local nx = 0
    for j, r in ipairs(S.splitlist(strip(str))) do rows[j] = numlist(r); nx = math.max(nx, #rows[j]) end
    local a, out = num(o.a, 0.6), {}
    local show = not bool(o.empty, false) or S.solutions
    for j, r in ipairs(rows) do for i = 1, nx do
      local h = floor(r[i] or 0)
      if h > 0 or bool(o.zeros, false) or not show then
        out[#out + 1] = string.format("\\path[solid plan cell] (%.3f,%.3f) rectangle ++(%.3f,%.3f);", (i - 1) * a, (#rows - j) * a, a, a)
        if show then out[#out + 1] = string.format("\\node[%s] at (%.3f,%.3f) {%d};",
          bool(o.empty, false) and "solid plan solution" or "solid plan number", (i - 0.5) * a, (#rows - j + 0.5) * a, h) end
      end
    end end
    if bool(o.front, true) then
      out[#out + 1] = string.format("\\node[solid view label,below] at (%.3f,0) {%s};", nx * a / 2, S.lang == "de" and "vorn" or "front")
    end
    return "\\begin{tikzpicture}[baseline=(current bounding box.center)]" .. table.concat(out) .. "\\end{tikzpicture}"
  end

  ----------------------------------------------------------------------------
  -- Gemeinsames Fenster der Ansichten: Ausdehnung in x, y, z
  ----------------------------------------------------------------------------
  function S.extent(name)
    S.flush()
    local K = S.registry[trim(name)] or error("hhgym-solids: unknown solid '" .. name .. "'")
    local b = { math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge }
    for _, p in ipairs(K.P.vertices) do
      b[1] = math.min(b[1], p.x); b[2] = math.max(b[2], p.x); b[3] = math.min(b[3], p.y)
      b[4] = math.max(b[4], p.y); b[5] = math.min(b[5], p.z); b[6] = math.max(b[6], p.z)
    end
    return b
  end
  -- Fenster einer Ansicht in Bildkoordinaten, auf ganze Karos gerundet
  function S.viewwindow(name, view, grid)
    local b = S.extent(name)
    local w
    if view == "front" then w = { b[1], b[2], b[5], b[6] }
    elseif view == "back" then w = { -b[2], -b[1], b[5], b[6] }
    elseif view == "left" then w = { -b[4], -b[3], b[5], b[6] }
    elseif view == "right" or view == "side" then w = { b[3], b[4], b[5], b[6] }
    elseif view == "bottom" then w = { b[1], b[2], -b[4], -b[3] }
    else w = { b[1], b[2], b[3], b[4] } end
    local g = grid
    return string.format("%.5f,%.5f,%.5f,%.5f", g * floor(w[1] / g + 1e-6) - g, g * math.ceil(w[2] / g - 1e-6) + g,
      g * floor(w[3] / g + 1e-6) - g, g * math.ceil(w[4] / g - 1e-6) + g)
  end
  local names = { de = { front = "Vorderansicht", top = "Draufsicht", left = "Seitenansicht von links", right = "Seitenansicht von rechts",
      side = "Seitenansicht von rechts", back = "Rückansicht", bottom = "Untersicht" },
    en = { front = "front view", top = "top view", left = "view from the left", right = "view from the right", side = "view from the right",
      back = "back view", bottom = "view from below" } }
  function S.viewname(view, lang) return (names[lang] or names.en)[view] or view end
end
