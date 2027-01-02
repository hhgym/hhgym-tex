-- run.lua -- Tests der Rechenmodule
-- Aufruf aus der Wurzel des Repositorys: texlua tests/run.lua [Modul ..]   (oder lua5.3)
-- Jede Datei tests/unit/<modul>.lua prueft ein Modul gegen bekannte Werte und Gesetze der Mathematik,
-- nicht gegen fruehere Ausgaben. Sie bekommt T:
--   T.load(name)                 Rechenmodul (Vorsatz siehe unten) oder ein Modul mit vollem Namen hhgym-..
--   T.eq(ist, soll, text)        gleich (tostring)
--   T.near(ist, soll, tol, text) Zahl bis auf tol (Vorgabe 1e-12, bezogen auf max(1, |soll|))
--   T.ok(bedingung, text)        wahr
--   T.fails(f, text)             f() bricht ab oder liefert nil
local prefix = "hhgym-cas-"
local root = arg[0]:match("^(.*)tests[/\\]run%.lua$") or ""
if root == "" then root = "./" end
local units = { "dataset", "astrodata", "real", "integer", "rational", "gaussian", "complex", "divisors", "combinatorics", "term", "laurent", "matrix", "polynomial", "linalg",
  "multipoly", "factor", "reader", "expression", "equation", "inequality", "solution", "absolute", "modular", "calculus", "cluster", "integral", "latex",
  "vec", "num", "quadrature", "rootfinding", "interpolation", "ode", "optimize", "orthogonal", "approx", "fourier", "input", "euclidean",
  "distributions", "statistics", "markov", "logic", "floating", "helpers", "finance", "induction", "formulas", "mappings", "cartesian", "planes", "positions", "metric", "products", "families", "spheres", "construct", "bodies", "atom", "schroedinger", "quantum", "analysis", "rewrite", "powers", "nonlinear", "algebra" }
package.path = root .. "hhgym-cas/?.lua;" .. root .. "hhgym-base/?.lua;" .. root .. "hhgym-arithmetic/?.lua;" .. root .. "hhgym-logic/?.lua;" .. root .. "hhgym-solids/?.lua;" .. root .. "hhgym-euclid/?.lua;" .. root .. "hhgym-cartesian/?.lua;" .. root .. "hhgym-astro/?.lua;" .. root .. "hhgym-lux/?.lua;" .. root .. "hhgym-atom/?.lua;" .. root .. "hhgym-quantum/?.lua;" .. root .. "hhgym-analysis/?.lua;" .. root .. "hhgym-algebra/?.lua;" .. package.path
local only = #arg > 0 and { table.unpack(arg) } or units
local passed, failed = 0, 0
for _, unit in ipairs(only) do
  local T, n, bad = {}, 0, 0
  local function report(ok, text, detail)
    n = n + 1
    if ok then return true end
    bad = bad + 1
    local level = 2                                                       -- Zeile der Testdatei, nicht der Hilfsfunktion
    while debug.getinfo(level, "S") and debug.getinfo(level, "S").what ~= "main" do level = level + 1 end
    local d = debug.getinfo(level, "Sl")
    print(("  FEHLER %s:%d %s%s"):format(d.short_src:match("[^/\\]+$"), d.currentline, text or "", detail and ": " .. detail or ""))
  end
  function T.load(name) return require(name:find("^hhgym%-") and name or prefix .. name) end
  function T.ok(c, text) return report(c and true or false, text) end
  function T.eq(a, b, text) return report(a == b or tostring(a) == tostring(b), text, "ist " .. tostring(a) .. ", soll " .. tostring(b)) end
  function T.near(a, b, tol, text)
    if type(tol) == "string" then tol, text = nil, tol end
    local good = type(a) == "number" and math.abs(a - b) <= (tol or 1e-12) * math.max(1, math.abs(b))
    return report(good, text, "ist " .. tostring(a) .. ", soll " .. tostring(b))
  end
  function T.fails(f, text) local ok, r = pcall(f) return report(not ok or r == nil, text, "ist " .. tostring(r)) end
  local ok, err = xpcall(function() assert(loadfile(root .. "tests/unit/" .. unit .. ".lua"))(T) end, debug.traceback)
  if not ok then bad = bad + 1 print("  ABBRUCH " .. unit .. ": " .. err) end
  print(("%-15s %4d Tests, %d Fehler"):format(unit, n, bad))
  passed, failed = passed + n - bad, failed + bad
end
print(("Zusammen: %d bestanden, %d Fehler"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
