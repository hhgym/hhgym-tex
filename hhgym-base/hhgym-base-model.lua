-- hhgym-base-model.lua -- Modellregister fuer physikalische Kurven
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Ein Modell beschreibt einen Zusammenhang y = f(x; Parameter) in SI-Einheiten:
--   Mo.register{
--     name = 'kepler-period',
--     kind = 'exact' | 'approx' | 'empirical',
--     de = 'Drittes Keplersches Gesetz', en = "Kepler's third law",
--     x = { sym = 'a', unit = 'au', de = 'große Halbachse', en = 'semi-major axis' },
--     y = { sym = 'T', unit = 'yr', de = 'Umlaufzeit', en = 'orbital period' },
--     params = { { 'M', '1 Msun', sym = 'M', de = 'Zentralmasse', en = 'central mass' }, ... },
--     f = function(x, P) return ... end,     -- x, P.<name>, Rueckgabe in SI
--     valid = function(x, P) return true|false, Hinweis end,   -- optional
--     formula = 'T = 2\\pi\\sqrt{a^3/(GM)}', ref = 'Newton', note_de = ..., note_en = ...
--   }
--   Mo.get(name)               -> Modell oder nil
--   Mo.params(m, map)          -> P (SI) aus Texten wie "1.2 Msun"; Fehler als zweiter Wert
--   Mo.names()                 -> sortierte Namen
-- Die Einheiten in x.unit, y.unit und den Parametern sind Vorgaben fuer die
-- Ein- und Ausgabe; gerechnet wird immer in SI.
local U = require('hhgym-base-units')
local Mo = { models = {} }

local kinds = {
  exact = { de = "exaktes Gesetz", en = "exact law" },
  approx = { de = "Näherung", en = "approximation" },
  empirical = { de = "empirische Beziehung", en = "empirical relation" },
  numeric = { de = "numerische Rechnung", en = "numerical computation" },
}
Mo.kinds = kinds

function Mo.register(m)
  m.kind = m.kind or "exact"
  m.params = m.params or {}
  m.pindex = {}
  for i, p in ipairs(m.params) do
    p.name = p.name or p[1]
    p.default = p.default or p[2]
    p.sym = p.sym or p.name
    local _, u = U.quantity(p.default)
    p.unit = p.unit or (p.default:match("^%S+%s+(.+)$") or "")
    p.dim = u and u.d
    m.pindex[p.name] = i
  end
  Mo.models[m.name] = m
  for _, a in ipairs(m.aliases or {}) do Mo.models[a] = m end
  return m
end

function Mo.get(name) return Mo.models[name] end

function Mo.names()
  local t, seen = {}, {}
  for k, m in pairs(Mo.models) do
    if not seen[m] then seen[m] = true; t[#t + 1] = m.name end
  end
  table.sort(t)
  return t
end

-- Parameter aus Texten; map[name] = "1.2 Msun" oder Zahl (SI) oder Referenzobjekt
function Mo.params(m, map, refs)
  local P = {}
  for _, p in ipairs(m.params) do
    local v = map and map[p.name]
    if v == nil then v = p.default end
    if type(v) == "number" then P[p.name] = v
    else
      local s = tostring(v)
      local obj = refs and refs[s] or U.ref[s]
      if obj and p.objkey and obj[p.objkey] then
        P[p.name] = obj[p.objkey]
      else
        local x, err = U.quantity(s, p.unit, p.unit ~= "" and p.unit or nil)
        if not x then return nil, "Parameter " .. p.name .. ": " .. err end
        P[p.name] = x
      end
    end
  end
  return P
end

return Mo
