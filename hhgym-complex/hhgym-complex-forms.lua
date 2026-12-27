-- hhgym-complex-forms.lua -- Umrechnung zwischen den Formen, einzelne Werte
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, R, G, warn = T.K, T.R, T.G, T.warn

-- Summand im Quadrat, negative und zusammengesetzte Zahlen in Klammern
local function square(a, st, dec)
  local s = G.rtex(a, st, dec)
  if s:find("^%d+$") or s:find("^%d+{,}%d+$") or s:find("^%d+%.%d+$") then return s .. "^2" end
  return (s:find("\\frac") and "\\left(" .. s .. "\\right)" or "(" .. s .. ")") .. "^2"
end
local function paren(s) return s:find("\\frac") and "\\left(" .. s .. "\\right)" or "(" .. s .. ")" end

T.textknown.cplxForms = "to;form;substitute;blank;gaps;seed;step;highlight"
T.texts.cplxForms = function(a, m, C)
  local st = C.st
  local z = T.number(a[1], C.names)
  if not z then return "" end
  local name = z.name and T.nametex(z.name) or "z"
  local to = m.to or "auto"
  if to == "auto" then to = z.r and "cartesian" or "both" end
  if not ({ cartesian = 1, polar = 1, exponential = 1, both = 1 })[to] then
    warn("\\cplxForms: to=" .. tostring(to) .. " gibt es nicht: cartesian, polar, exponential oder both") to = "both"
  end
  local sub = K.bool(m.substitute, true)
  local L, n = {}, 0
  local function gap(s) n = n + 1 return { n, s } end
  local r, deg = G.polar(z)
  local R1, e1 = G.rtex(r, st, z.dec)
  local start, exact
  if to == "cartesian" then
    start, exact = T.form(z, st, m.form or "polar")
    L[1] = { name, T.eq(exact) .. start }
    if deg then
      local w = G.angletex(deg, st)
      if w:sub(1, 1) == "-" then w = "(" .. w .. ")" end
      for _, p in ipairs { { "a", "\\cos", z.re }, { "b", "\\sin", z.im } } do
        local s, e = G.rtex(p[3], st, z.dec)
        L[#L + 1] = { p[1], "=r\\cdot " .. p[2] .. "\\varphi", sub and "=" .. (r.t and R1 or paren(R1)) .. "\\cdot " .. p[2] .. " " .. w or "", T.eq(e), gap(s) }
      end
      local s, e = G.tex(z, st)
      L[#L + 1] = { name, "=a+b\\,\\cplxi", T.eq(e), gap(s) }
    end
    return T.lines(m, L, n)
  end
  start, exact = G.tex(z, st)
  L[1] = { name, T.eq(exact) .. start }
  if not deg then
    L[2] = { "r", "=", gap("0") }
    L[3] = { "\\varphi", "\\text{ " .. T.say(C, "ist nicht bestimmt", "is undefined") .. "}" }
    return T.lines(m, L, n)
  end
  L[2] = { "r", "=\\sqrt{a^2+b^2}", sub and "=\\sqrt{" .. square(z.re, st, z.dec) .. "+" .. square(z.im, st, z.dec) .. "}" or "", T.eq(e1), gap(R1) }
  local x, y = G.xy(z)
  local w, e2 = G.angletex(deg, st)
  if G.riszero(z.re) or G.riszero(z.im) then
    local where = G.riszero(z.im) and (x > 0 and T.say(C, "auf der positiven reellen Achse", "on the positive real axis") or T.say(C, "auf der negativen reellen Achse", "on the negative real axis"))
      or (y > 0 and T.say(C, "auf der positiven imaginären Achse", "on the positive imaginary axis") or T.say(C, "auf der negativen imaginären Achse", "on the negative imaginary axis"))
    L[3] = { "\\varphi", T.eq(e2), gap(w), "\\quad\\text{(" .. where .. ")}" }
  else
    -- arctan liefert nur Winkel zwischen -90 und 90 Grad
    local half = G.rvalue(G.angle(deg, st.positive)) - math.deg(math.atan(y / x))
    local turn = math.floor(half / 180 + 0.5)
    local extra = ""
    if turn ~= 0 then
      extra = (turn > 0 and "+" or "-") .. (st.unit == "rad" and (math.abs(turn) == 1 and "\\pi" or "2\\pi") or 180 * math.abs(turn) .. "^\\circ")
    end
    local q, ok = G.rtex(G.rdiv(z.im, z.re), st, z.dec)
    L[3] = { "\\varphi", "=\\arctan\\frac{b}{a}" .. extra, sub and T.eq(ok) .. "\\arctan" .. paren(q) .. extra or "", T.eq(e2), gap(w) }
  end
  if to ~= "exponential" then
    local s, e = G.polartex(z, st)
    L[#L + 1] = { name, T.eq(e), gap(s) }
  end
  if to ~= "polar" then
    local s, e = G.exptex(z, st)
    L[#L + 1] = { name, T.eq(e), gap(s) }
  end
  return T.lines(m, L, n)
end

------------------------------------------------------------------------
-- Einzelne Werte
------------------------------------------------------------------------
local text = {
  cartesian = G.tex, polar = G.polartex, exponential = G.exptex,
  re = function(z, st) return G.rtex(z.re, st, z.dec) end,
  im = function(z, st) return G.rtex(z.im, st, z.dec) end,
  abs = function(z, st) return G.rtex((G.polar(z)), st, z.dec) end,
  arg = function(z, st) return G.angletex(select(2, G.polar(z)), st) end,
  conj = function(z, st) return G.tex(G.conj(z), st) end,
}
local what = "re, im, abs, arg, conj, cartesian, polar, exponential"
T.textknown.cplxValue = "equation"
T.texts.cplxValue = function(a, m, C)
  local z = T.number(a[1], C.names)
  if not z then return "?" end
  local k = K.trim(a[2])
  local f = text[k]
  if not f then warn("\\cplxValue: Groesse '" .. k .. "' gibt es nicht: " .. what) return "?" end
  local s, ok = f(z, C.st)
  if K.bool(m.equation, false) then
    local n = z.name and T.nametex(z.name) or "z"
    local left = ({ re = "\\operatorname{Re}(" .. n .. ")", im = "\\operatorname{Im}(" .. n .. ")", abs = "|" .. n .. "|",
      arg = "\\arg(" .. n .. ")", conj = "\\overline{" .. n .. "}" })[k] or n
    s = left .. T.eq(ok) .. s
  end
  return "\\ensuremath{" .. s .. "}"
end
local raw = {
  re = function(z) return (G.xy(z)) end, im = function(z) return select(2, G.xy(z)) end,
  abs = function(z) return G.rvalue((G.polar(z))) end,
  arg = function(z, st) local _, w = G.polar(z) return w and G.rvalue(G.angle(w, st.positive)) or 0 end,
}
raw["arg rad"] = function(z, st) return math.rad(raw.arg(z, st)) end
function T.raw(s, k, opts, defs)
  local z = T.number(s, T.names(defs))
  k = K.trim(k)
  local f = raw[k]
  if not f then warn("\\cplxRawValue: Groesse '" .. k .. "' gibt es nicht: re, im, abs, arg, arg rad") end
  return K.fmt(z and f and f(z, T.style(K.parse(opts).map, {})) or 0, 10)
end
end
