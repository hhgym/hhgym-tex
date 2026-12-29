-- hhgym-cartesian-equations.lua -- Bibliothek equations: Loesungsmenge eines Gleichungssystems als Punkt, Gerade oder Ebene
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local B = require("hhgym-cas-latex")
local K = require("hhgym-base")
local M = {}
local set, trim, list = C.set, K.trim, C.list

local solknown = set "variables"
function M.solution(q)
  return C.query(function()
    local m = C.options(q.opts, solknown, "\\cartSolution")
    local o = { lang = q.lang, variables = m.variables }
    local s = trim(q.second)
    local A = B.names[s]
    if not A or O.kind(s) ~= "matrix" then A = P.system(list(s), o).matrix end
    local r = P.solution(q.expr, A, o)
    if C.scenedim() then C.names() end
    return r.tex
  end, q)
end
return M
