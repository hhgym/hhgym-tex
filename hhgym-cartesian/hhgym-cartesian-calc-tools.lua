-- hhgym-cartesian-calc-tools.lua -- gemeinsame Rechenhelfer der calc-Module
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local H = require('hhgym-cartesian-calc-tools')
-- Vektoren sind Listen aus Termen (hhgym-cas-expression), alles ist genau.
--   H.terms(v)  H.add(a, b)  H.sub(a, b)  H.scale(t, v)  H.along(p, u, t) = p + t u
--   H.dot(a, b)  H.cross(a, b)  H.square(v)  H.norm(v)  H.root(x)
--   H.zero(v)      alle Eintraege 0;  H.sign(x) = -1 | 0 | 1;  H.num(x) Dezimalwert
--   H.list(s)      "A, B,(1,2)" -> { "A", "B", "(1,2)" };  H.math(s) = "$s$"
local H = {}
local E = require("hhgym-cas-expression")
local L = require("hhgym-cas-linalg")
local S = require("hhgym-cas-text")

function H.terms(v) local r = {} for i, x in ipairs(v) do r[i] = E.new(x) end return r end
local terms = H.terms
function H.add(a, b) return terms(L.add(a, b)) end
function H.sub(a, b) return terms(L.sub(a, b)) end
function H.scale(t, v) return terms(L.scale(t, v)) end
function H.along(p, u, t) return terms(L.add(p, L.scale(t, u))) end
function H.dot(a, b) return E.new(L.dot(a, b)) end
function H.cross(a, b) return terms(L.cross(a, b)) end
function H.square(v) return H.dot(v, v) end
function H.root(x) return E.apply("sqrt", E.new(x)) end
function H.norm(v) return H.root(H.dot(v, v)) end
function H.zero(v) for _, x in ipairs(v) do if not E.new(x):iszero() then return false end end return true end
function H.num(x) return E.value(E.new(x)) end
function H.sign(x)
  x = E.new(x)
  if x:iszero() then return 0 end
  local v = E.value(x)
  return math.abs(v) < 1e-11 and 0 or v > 0 and 1 or -1
end
function H.list(s)
  local r = {}
  for _, x in ipairs(S.splittop(s, ",")) do x = S.trim(x) if x ~= "" then r[#r + 1] = x end end
  return r
end
function H.math(s) return "$" .. s .. "$" end
return H
