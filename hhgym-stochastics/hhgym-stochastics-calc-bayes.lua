-- hhgym-stochastics-calc-bayes.lua -- Vermutungen mit Beobachtungen schrittweise aendern (Satz von Bayes)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local B = require('hhgym-stochastics-calc-bayes')
--   S = B.update(prior, like, data)      prior: Liste von Bruechen, like(i, x) -> P(x|H_i)
--     S[0].post = prior; S[k] = { x=, prior=, like=, joint=, evidence=, post= }
--   B.predict(post, like, x)             P(naechste Beobachtung = x)
--   C = B.beta(a, b), B.gamma(shape, rate), B.normal(mu, sigma, s)      konjugierte Verteilungen
--     C:after(data)      Verteilung nach den Beobachtungen; data = Liste (bei beta 1 und 0)
--     C:params(data)     deren Parameter
local B = {}
local Q = require("hhgym-cas-rational")
local V = require("hhgym-cas-distributions")
local sqrt = math.sqrt

function B.update(prior, like, data)
  local S = { [0] = { post = prior } }
  for k, x in ipairs(data) do
    local s = { x = x, prior = S[k - 1].post, like = {}, joint = {}, post = {}, evidence = Q.new(0) }
    for i, p in ipairs(s.prior) do
      s.like[i] = like(i, x)
      s.joint[i] = p * s.like[i]
      s.evidence = s.evidence + s.joint[i]
    end
    if Q.value(s.evidence) == 0 then error("Beobachtung " .. k .. " ist nach allen Vermutungen unmoeglich", 0) end
    for i, q in ipairs(s.joint) do s.post[i] = q / s.evidence end
    S[k] = s
  end
  return S
end
function B.predict(post, like, x)
  local s = Q.new(0)
  for i, p in ipairs(post) do s = s + p * like(i, x) end
  return s
end

local mt = {}
mt.__index = mt
function mt:after(data)
  local a, b = self:params(data)
  local t = self.kind == "beta" and "a=%.15g,b=%.15g" or self.kind == "gamma" and "shape=%.15g,rate=%.15g" or "mu=%.15g,sigma=%.15g"
  return V.new(self.kind, t:format(a, b), function(s) error(s, 0) end)
end
local function total(L) local s = 0 for _, x in ipairs(L or {}) do s = s + x end return s end
function mt:params(L)
  local n, s = #(L or {}), total(L)
  if L and L.n then n, s = L.n, L.sum end                -- zusammengefasste Beobachtungen
  if self.kind == "beta" then return self.a + s, self.b + n - s end
  if self.kind == "gamma" then return self.a + s, self.b + n end
  local w, v = 1 / self.b ^ 2, 1 / self.s ^ 2
  return (w * self.a + v * s) / (w + n * v), 1 / sqrt(w + n * v)
end
local function make(kind) return function(a, b, s) return setmetatable({ kind = kind, a = a, b = b, s = s }, mt) end end
B.beta, B.gamma, B.normal = make("beta"), make("gamma"), make("normal")
return B
