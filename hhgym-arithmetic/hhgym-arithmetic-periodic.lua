-- hhgym-arithmetic-periodic.lua -- periodische Dezimalzahlen: Reste im Kreis, Weg zum Bruch, Tafel
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D, N, Q, R, warn = T.K, T.D, T.N, T.Q, T.R, T.warn
local max, min, floor, pi = math.max, math.min, math.floor, math.pi
local fmt = K.fmt
local function m(s) return "$" .. s .. "$" end
local function word(C, de, en) return C.lang == "de" and de or en end
local function colon(lang) return lang == "de" and "\\mathbin{:}" or "\\div " end

local function fraction(s, cmd)
  local z = T.number(s)
  if not Q.exact(z.q) or z.neg or Q.cmp(z.q, 0) <= 0 or z.q.d > 10 ^ 9 then warn(cmd .. ": erwartet wird ein positiver Bruch") return 1, 7, z end
  local p, q = z.q.n, z.q.d
  local a, b = tostring(s):match("^%s*(%d+)%s*[/:]%s*(%d+)%s*$")     -- Schreibweise ungekuerzt lassen
  if a and tonumber(b) > 0 then p, q = math.tointeger(tonumber(a)), math.tointeger(tonumber(b)) end
  return p, q
end
-- Reste und Ziffern: L[i] = {r=, d=}; from = Beginn der Periode oder nil (Division geht auf)
local function remainders(p, q, limit)
  local L, seen, r = {}, {}, p % q
  while r ~= 0 and not seen[r] and #L < limit do
    seen[r] = #L + 1
    L[#L + 1] = { r = r, d = r * 10 // q }
    r = r * 10 % q
  end
  return L, r ~= 0 and seen[r] or nil, r ~= 0 and not seen[r]
end
T.remainders = remainders

T.known.arithPeriodCircle = "radius;digits;blank;gaps;seed;gap;statement"
T.cmd.arithPeriodCircle = function(_, mm, C, a)
  local o = C.o
  local p, q = fraction(a[1], "arithPeriodCircle")
  local L, from, over = remainders(p, q, 60)
  if over then warn("arithPeriodCircle: die Periode ist laenger als 60 Stellen") p, q = 1, 7 L, from = remainders(p, q, 60) end
  local n = #L
  local blank = K.bool(mm.blank, false)
  local G = mm.gaps and T.gapset(mm.gaps, mm.seed, max(1, n)) or {}
  local digits = K.bool(mm.digits, true)
  local pre = from and from - 1 or n                -- Reste vor dem Kreis
  local len = from and n - pre or 0
  local r0 = 0.3 + 0.05 * max(0, #tostring(q) - 2)  -- Radius eines Restes
  local gapd = 2 * r0 + 0.75
  local rad = R.num(mm.radius, max(0.9, len * gapd / (2 * pi)))
  if len == 1 then rad = R.num(mm.radius, 0.45) end
  local P = {}
  for i = 1, pre do P[i] = { (i - 1) * gapd, 0 } end
  local cx = pre * gapd + rad
  for i = 1, len do
    local w = pi - 2 * pi * (i - 1) / len
    P[pre + i] = { cx + rad * math.cos(w), rad * math.sin(w), w }
  end
  if not from then P[n + 1] = { n * gapd, 0 } L[n + 1] = { r = 0 } end
  local function digit(x, y, d, hide)
    if digits and (not hide or C.sol) then o:node("arith cycle digit" .. (hide and ", arith solution" or ""), { x, y }, m(d)) end
    o:track(x, y)
  end
  for i = 1, #P do
    o:stage(i)
    local hide = i > 1 and (blank or G[i])
    local x, y = P[i][1], P[i][2]
    o:emit(("\\path[arith cycle remainder%s] (%s,%s) circle[radius=%s];"):format(i > pre and from and ", arith cycle period" or "", fmt(x), fmt(y), fmt(r0)))
    o:track(x - r0, y - r0) o:track(x + r0, y + r0)
    o:coordinate(C.name .. "-" .. i, { x, y })
    if not hide or C.sol then o:node("arith cycle number" .. (hide and ", arith solution" or ""), { x, y }, m(L[i].r)) end
  end
  for i = 1, n do
    o:stage(i + 1)
    local hide = blank
    if i <= pre then
      local x1, x2 = P[i][1] + r0 + 0.05, P[i + 1][1] - r0 - 0.05
      o:line("arith cycle arrow", { x1, 0 }, { x2, 0 })
      digit((x1 + x2) / 2, 0.24, L[i].d, hide)
    elseif len == 1 then                              -- der Rest wiederholt sich sofort
      local x, y = P[i][1], P[i][2]
      o:emit(("\\draw[arith cycle arrow] (%s,%s) to[out=50, in=-50, looseness=5] (%s,%s);"):format(fmt(x + 0.8 * r0), fmt(y + 0.75 * r0), fmt(x + 0.8 * r0), fmt(y - 0.75 * r0)))
      digit(x + r0 + 0.6, y, L[i].d, hide)
      o:track(x + r0 + 0.75, y)
    else
      local step = 2 * pi / len
      local off = 2 * math.asin(min(1, (r0 + 0.05) / (2 * rad)))
      local w1, w2 = P[i][3] - off, P[i][3] - step + off
      o:emit(("\\draw[arith cycle arrow] (%s,%s) arc[start angle=%s, end angle=%s, radius=%s];"):format(
        fmt(cx + rad * math.cos(w1)), fmt(rad * math.sin(w1)), fmt(math.deg(w1)), fmt(math.deg(w2)), fmt(rad)))
      local w = P[i][3] - step / 2
      digit(cx + (rad + 0.27) * math.cos(w), (rad + 0.27) * math.sin(w), L[i].d, hide)
    end
  end
  local gap = K.bool(mm.gap, false)
  if K.bool(mm.statement, gap) then
    o:stage(#P + 2)
    local s = N.tex(N.fromq(Q.new(p, q)), { lang = C.lang, group = "none", format = "decimal" })
    local l = p .. colon(C.lang) .. q .. "="
    local low = o.bb[2] - 0.2
    o:node("arith cycle text, anchor=north west", { -r0, low }, m(l .. "{}") .. ((blank or gap) and "\\arithgap{" .. m(s) .. "}" or m(s)))
    o:track(T.width(l .. s) - r0 + 0.4, low - 0.5)
  end
end

-- x = 0,1666...: Vielfache so waehlen, dass sich die Perioden aufheben
T.textknown.arithPeriodFraction = D.set("layout;symbol;gap;reduce;step;highlight;group")
T.texts.arithPeriodFraction = function(a, mm, F, lang)
  local z = T.number(a[1])
  if z.rep == "" and z.kind ~= "decimal" and Q.exact(z.q) then z = N.fromq(z.q) end
  if z.rep == "" then
    if z.kind == "integer" or z.frac == "" then warn("arithPeriodFraction: '" .. tostring(a[1]) .. "' ist keine periodische Dezimalzahl") end
  end
  local s, p = #z.frac, #z.rep
  if s + p > 15 or #z.int + s + p > 17 or not Q.exact(z.q) then warn("arithPeriodFraction: die Zahl ist zu lang") z = N.parse("0.1(6)") s, p = 1, 1 end
  local x = type(mm.symbol) == "string" and mm.symbol or "x"
  local G = { lang = lang, group = "none", format = "decimal" }
  local function t(n) return N.tex(N.parse(tostring(n)), { lang = lang, group = F.group }) end
  -- 10^k * x als Ziffernfolge
  local function shown(k)
    local d = z.frac
    while #d < k do d = d .. z.rep end
    local int = (z.int .. d:sub(1, k)):gsub("^0+", "")
    local rest = d:sub(k + 1)
    local rep = z.rep
    if p > 0 and k > s then local r = (k - s) % p rep = z.rep:sub(r + 1) .. z.rep:sub(1, r) rest = "" end
    return N.tex(N.parse((int == "" and "0" or int) .. ((rest ~= "" or rep ~= "") and "." .. rest or "") .. (rep ~= "" and "(" .. rep .. ")" or ""), true), G), tonumber(int == "" and "0" or int)
  end
  local function times(k) return (k == 0 and "" or t(math.tointeger(10 ^ k)) .. "\\,") .. x end
  local L = { { x, (shown(0)) } }
  local function put(l, r) L[#L + 1] = { l, r } end
  local n, d
  if p == 0 then                                   -- abbrechend
    d = math.tointeger(10 ^ s)
    local v, w = shown(s)
    n = math.tointeger(w)
    if s > 0 then put(times(s), v) end
  else
    local a1, w1 = shown(s)
    local a2, w2 = shown(s + p)
    if s > 0 then put(times(s), a1) end
    put(times(s + p), a2)
    n, d = math.tointeger(w2 - w1), math.tointeger(10 ^ (s + p) - 10 ^ s)
    put(times(s + p) .. "-" .. times(s), a2 .. "-" .. a1)
    put(t(d) .. "\\," .. x, t(n))
  end
  local g = Q.gcd(n, d)
  local r1, r2 = "\\frac{" .. t(n) .. "}{" .. t(d) .. "}", d == g and t(n // g) or "\\frac{" .. t(n // g) .. "}{" .. t(d // g) .. "}"
  local gap = K.bool(mm.gap, false)
  local function e(v) return gap and "\\arithgap{" .. m(v) .. "}" or v end
  if d > 1 or #L > 1 then put(x, g > 1 and K.bool(mm.reduce, true) and r1 .. "=" .. e(r2) or e(r1)) end
  if mm.layout == "result" then return "\\ensuremath{" .. L[1][2] .. "=" .. e(r2) .. "}" end
  local s1 = {}
  for i, l in ipairs(L) do s1[i] = l[1] .. "&=" .. l[2] end
  return "\\ensuremath{\\begin{aligned}[t]" .. table.concat(s1, i == #L and "\\\\[2pt]" or "\\\\") .. "\\end{aligned}}"
end

T.known.arithPeriodTable = "columns;factors;blank;gaps;seed;row height"
T.cmd.arithPeriodTable = function(_, mm, C, a)
  local o = C.o
  local L = {}
  for _, x in ipairs(K.splittop(K.stripbraces(a[1]))) do
    local u, v = x:match("^%s*(%d+)%s*:%s*(%d+)%s*$")
    if u then for i = tonumber(u), min(tonumber(v), tonumber(u) + 60) do L[#L + 1] = Q.new(1, max(1, math.tointeger(i))) end
    elseif x:match("^%s*%d+%s*$") then L[#L + 1] = Q.new(1, max(1, math.tointeger(tonumber(x))))
    else local z = T.number(x) if Q.exact(z.q) then L[#L + 1] = z.q end end
  end
  if #L == 0 then return end
  local factors = K.bool(mm.factors, true)
  local V = require("hhgym-base-divisors")
  local head = { word(C, "Bruch", "fraction"), word(C, "Dezimalzahl", "decimal"), word(C, "Vorperiode", "before period"), word(C, "Periode", "period") }
  if factors then head[5] = word(C, "Nenner", "denominator") end
  local rows = {}
  for i, q in ipairs(L) do
    local z = N.fromq(q)
    local s = N.tex(z, { lang = C.lang, group = "none", format = "decimal" })
    if #z.frac + #z.rep > 24 then s = N.tex(N.parse(z.int .. "." .. (z.frac .. z.rep):sub(1, 18)), { lang = C.lang, group = "none", format = "decimal" }) .. "\\dots" end
    rows[i] = { m(q.d == 1 and q.n or "\\tfrac{" .. q.n .. "}{" .. q.d .. "}"), m(s), m(z.rep == "" and "-" or #z.frac), m(#z.rep) }
    if factors then
      rows[i][5] = m(q.d == 1 and "1" or V.power(V.factors(q.d)))
    end
  end
  local blank = K.bool(mm.blank, false)
  local k = #head - 1
  local S = mm.gaps and T.gapset(mm.gaps, mm.seed, #L * k) or {}
  local blocks = max(1, min(#L, floor(R.num(mm.columns, 1))))
  local per = math.ceil(#L / blocks)
  local x = 0
  for b = 1, blocks do
    local part = { table.unpack(rows, (b - 1) * per + 1, min(#L, b * per)) }
    if #part == 0 then break end
    local off = (b - 1) * per
    o:open("shift={(" .. fmt(x) .. ",0)}")
    local right, low = require("hhgym-base-table").draw(o, { style = "arith period", head = head, rows = part, h = R.num(mm["row height"], 0.62), sol = C.sol,
      stage = function(r) return off + r + 1 end,
      hide = function(r, c) return c > 1 and (blank or S[(off + r - 1) * k + c - 1]) end,
      cell = function(r, c) if c == 4 and L[off + r].d > 1 and rows[off + r][4] ~= "$0$" then return " arith period length" end end })
    o:close()
    o:track(x, 0.62) o:track(x + right, low)
    x = x + right + 0.5
  end
end
end
