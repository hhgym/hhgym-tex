-- hhgym-atom-calc-levels.lua -- Energieniveaus, Uebergaenge, beruehmte Linien
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local V = require('hhgym-atom-calc-levels')
--   V.bohr(z, n, a)        Energie der n-ten Schale eines Atoms mit einem Elektron in eV (negativ),
--                          mit der Kernmasse zur Massenzahl a;  V.radius(z, n, a) Bahnradius in pm
--   V.wavelength(dE)       Wellenlaenge in nm (Vakuum) zu einer Energie in eV;  V.energy(nm)
--   V.air(nm)              Wellenlaenge in Luft (ab 200 nm, sonst unveraendert)
--   V.frequency(dE)        in Hz;  V.wavenumber(dE) in 1/cm
--   V.series[n]            Name der Wasserstoffserie, die auf der Schale n endet
--   V.scheme(name)         Termschema: { name=, sym=, columns = {{id=, tex=, mult=}, ..}, limit= (eV),
--                          levels = {{id=, conf=, col=, mult=, L=, J=, e= (eV), par=, tex=, life=}, ..} }
--                          Namen: Li Na K Rb Cs He Ne O Ca Sr Hg Kr "Ca II" "O III" "Fe XIV" ruby "Nd:YAG" H;
--                          eigene mit V.define(name, tabelle)
--   V.find(S, id)          Niveaus zu einer Kennung: "3p3/2", "3p" (beide), "6p 3P1", "6p 3P"
--   V.allowed(a, b)        "allowed", "intercombination" oder "forbidden"
--   V.line(name)           beruehmte Linie: { name=, scheme=, parts = {{from=, to=, label=}, ..}, de=, en= }
--   V.lines                Liste aller Namen
--   V.hyperfine[name]      Hyperfeinstruktur des Grundzustands: H, D, Rb-87, Cs-133
--
-- Quellen der Niveaus: NIST Handbook of Basic Atomic Spectroscopic Data (He, Ne, O, Ca, Ca II, Sr, Hg);
-- Li, Na, K, Rb, Cs nach NIST ASD aus dem Python-Paket ARC (BSD-Lizenz). Die uebrigen (Kr, O III, Fe XIV,
-- Neon 5s und 4p, Rubin, Nd:YAG) sind auf die Wellenlaengen der bekannten Linien abgestimmte Lehrbuchwerte.
local V = {}
local E = require("hhgym-atom-calc-elements")
local U = require("hhgym-base-units")
local h, c, e, me, u = U.const.h.value, U.const.c.value, U.const.e.value, U.const.me.value, U.const.u.value
local HC = h * c / e * 1e9                                  -- 1239.84 eV nm
V.hc = HC
V.rydberg = 13.605693122994                                 -- eV, CODATA 2018
V.bohr_radius = 52.9177210903                               -- pm
local CM = HC * 1e-7                                        -- eV je 1/cm

-- Kernmasse zur Massenzahl: fuer Wasserstoff und Helium genau, sonst genaehert
local light = { ["1-1"] = 1.00727646662, ["1-2"] = 2.01355321275, ["1-3"] = 3.01550071621, ["2-3"] = 3.01493224717,
  ["2-4"] = 4.00150617913 }
local function reduced(z, a)
  if a == math.huge then return 1 end
  local el = E.list[z]
  a = a or el.a
  local m = light[z .. "-" .. a] or (a == el.a and el.mass or a) - z * me / u
  return 1 / (1 + me / u / m)
end
V.reduced = reduced
function V.bohr(z, n, a) return n == math.huge and 0 or -V.rydberg * reduced(z, a) * z * z / (n * n) end
function V.radius(z, n, a) return V.bohr_radius * n * n / (z * reduced(z, a)) end
function V.velocity(z, n) return U.const.c.value * 7.2973525693e-3 * z / n end
function V.wavelength(dE) return HC / math.abs(dE) end
function V.energy(nm) return HC / nm end
function V.frequency(dE) return math.abs(dE) * e / h end
function V.wavenumber(dE) return math.abs(dE) / CM end
-- Brechzahl trockener Luft (Ciddor 1996)
function V.air(nm)
  if nm < 200 or nm > 1e5 then return nm end
  local s = (1e3 / nm) ^ 2
  return nm / (1 + 0.05792105 / (238.0185 - s) + 0.00167917 / (57.362 - s))
end
V.series = { "Lyman", "Balmer", "Paschen", "Brackett", "Pfund", "Humphreys" }

------------------------------------------------------------------------
-- Termschemata
------------------------------------------------------------------------
local S, order = {}, {}
local letters = { S = 0, P = 1, D = 2, F = 3, G = 4 }
local lower = { [0] = "s", "p", "d", "f" }
local function half(j) return j % 1 == 0 and ("%d"):format(j) or ("%d/2"):format(2 * j) end
V.half = half
function V.define(name, t)
  t.name = name
  t.sym = t.sym or name
  if not S[name] then order[#order + 1] = name end
  S[name] = t
  return t
end
local names = { [2] = "Dublett", [1] = "Singulett", [3] = "Triplett", [5] = "Quintett", [4] = "Quartett" }
local english = { [2] = "doublet", [1] = "singlet", [3] = "triplet", [5] = "quintet", [4] = "quartet" }
function V.multiplicity(m, lang) return (lang == "de" and names or english)[m] or tostring(m) end

local function alkali(sym, data)
  local L = {}
  for n, l, j, en in data:gmatch("(%d)([spdf])(%d) ([%d%.]+)") do
    local J = tonumber(j) / 2
    L[#L + 1] = { id = n .. l .. half(J), conf = n .. l, n = tonumber(n), l = E.lnum[l], col = l:upper(), mult = 2, L = l:upper(), J = J,
      e = tonumber(en), par = E.lnum[l] % 2, tex = n .. l }
  end
  V.define(sym, { alkali = true, z = E.get(sym).z, levels = L, limit = E.get(sym).ion[1],
    columns = { { id = "S" }, { id = "P" }, { id = "D" }, { id = "F" } } })
end
alkali("Li", "2s1 0; 2p1 1.847818; 2p3 1.84786; 3s1 3.373129; 3p1 3.834258; 3p3 3.834258; 3d3 3.878608; 3d5 3.878613; 4s1 4.340942; 4p3 4.521648; 4p1 4.521648; 4d3 4.54072; 4d5 4.540723; 4f7 4.54157; 4f5 4.54157; 5s1 4.748533; 5p3 4.837313; 5p1 4.837313; 5d3 4.847154; 5d5 4.847155; 5f7 4.84834; 5f5 4.84834; 6s1 4.957835; 6p1 5.007826; 6p3 5.007826; 6d3 5.013587; 6d5 5.013589; 7s1 5.07937; 7p1 5.1103; 7p3 5.1103; 7d3 5.11391; 7d5 5.11391; 8s1 5.15614; 8p1 5.176542; 8p3 5.176542; 8d5 5.17898; 8d3 5.17898")
alkali("Na", "3s1 0; 3p1 2.102297; 3p3 2.104429; 4s1 3.191353; 3d5 3.616971; 3d3 3.616977; 4p1 3.752628; 4p3 3.753322; 5s1 4.116359; 4d5 4.283496; 4d3 4.283501; 4f7 4.288232; 4f5 4.288232; 5p1 4.344453; 5p3 4.34476; 6s1 4.50963; 5d5 4.591972; 5d3 4.591975; 5f7 4.594563; 5f5 4.594563; 6p1 4.624154; 6p3 4.624314; 7s1 4.712892; 6d5 4.759413; 6d3 4.759415; 6f5 4.760967; 6f7 4.760967; 7p1 4.778373; 7p3 4.778466; 8s1 4.831479; 7d3 4.860296; 7d5 4.860296; 7f7 4.861294; 7f5 4.861294; 8p1 4.872374; 8p3 4.872435; 8d5 4.925731; 8d3 4.925731; 8f7 4.926408; 8f5 4.926408")
alkali("K", "4s1 0; 4p1 1.609958; 4p3 1.617113; 5s1 2.60696; 3d5 2.66996; 3d3 2.670246; 5p1 3.062581; 5p3 3.064907; 4d5 3.396805; 4d3 3.396937; 6s1 3.403454; 4f5 3.487409; 4f7 3.487409; 6p1 3.595451; 6p3 3.596498; 5d5 3.742493; 5d3 3.742556; 7s1 3.753528; 5f5 3.794751; 5f7 3.794751; 7p1 3.852177; 7p3 3.852735; 6d5 3.929791; 6d3 3.929824; 8s1 3.938405; 6f5 3.961688; 6f7 3.961688; 8p1 3.995693; 8p3 3.996024; 7d5 4.041673; 7d3 4.041692; 7f5 4.062317; 7f7 4.062317; 8d5 4.113564; 8d3 4.113577; 8f5 4.127608; 8f7 4.127608")
alkali("Rb", "5s1 0; 5p1 1.559591; 5p3 1.589049; 4d5 2.399739; 4d3 2.399795; 6s1 2.496113; 6p1 2.940295; 6p3 2.949905; 5d3 3.18646; 5d5 3.186828; 7s1 3.262202; 4f7 3.321796; 4f5 3.321799; 7p1 3.451103; 7p3 3.455453; 6d3 3.55675; 6d5 3.557031; 8s1 3.601346; 5f7 3.629981; 5f5 3.629983; 8p1 3.699061; 8p3 3.701398; 7d3 3.754256; 7d5 3.754442; 6f7 3.797383; 6f5 3.797385; 8d3 3.870965; 8d5 3.871091; 7f7 3.898276; 7f5 3.898278; 8f7 3.963727; 8f5 3.963728")
alkali("Cs", "6s1 0; 6p1 1.385929; 6p3 1.454621; 5d3 1.797679; 5d5 1.809778; 7s1 2.298113; 7p1 2.698559; 7p3 2.721006; 6d3 2.800657; 6d5 2.805971; 8s1 3.014942; 4f7 3.034147; 4f5 3.034169; 8p1 3.187489; 8p3 3.197739; 7d3 3.22952; 7d5 3.232116; 5f7 3.343997; 5f5 3.344015; 8d3 3.448154; 8d5 3.449597; 6f7 3.512399; 6f5 3.512412; 7f7 3.61388; 7f5 3.613889; 8f7 3.679689; 8f5 3.679695")

-- Atome mit zwei Aussenelektronen und andere: "conf mult L J Energie(1/cm) Paritaet"; Spalten nach Term
local function terms(name, limit, columns, data, o)
  local L = {}
  for s in data:gmatch("[^;]+") do
    local conf, mult, l, J, en, rest = s:match("^%s*(%S+) (%d)([SPDF])(%d?/?%d?) ([%d%.]+)%s*(.-)%s*$")
    local j = J ~= "" and (J:match("(%d)/2") and tonumber(J:match("(%d)/2")) / 2 or tonumber(J)) or nil
    L[#L + 1] = { id = conf .. " " .. mult .. l .. J, conf = conf, col = mult .. l, mult = tonumber(mult), L = l, J = j,
      e = tonumber(en) * CM, par = rest:find("o") and 1 or 0, tex = conf, n = tonumber(conf:match("%d")), life = rest:match("life=(%S+)") }
  end
  local C = {}
  for w in columns:gmatch("%S+") do C[#C + 1] = { id = w } end
  o = o or {}
  o.levels, o.limit, o.columns = L, limit and limit * CM, C
  return V.define(name, o)
end
terms("He", 198310.6691, "1S 1P 1D 3S 3P 3D", [[1s2 1S0 0; 2s 3S1 159855.9745 life=7870s; 2s 1S0 166277.4403 life=20ms; 2p 3P2 169086.7666 o;
  2p 3P1 169086.8430 o; 2p 3P0 169087.8309 o; 2p 1P1 171134.8970 o; 3s 3S1 183236.7918; 3s 1S0 184864.8294; 3p 3P2 185564.5620 o;
  3p 3P1 185564.5840 o; 3p 3P0 185564.8547 o; 3d 3D3 186101.5463; 3d 3D2 186101.5488; 3d 3D1 186101.5930; 3d 1D2 186104.9668;
  3p 1P1 186209.3651 o; 4p 1P1 191492.7120 o]], { z = 2, ground = "1s2" })
terms("Hg", 84184.1, "1S 1P 1D 3S 3P 3D", [[6s2 1S0 0; 6p 3P0 37645.080 o; 6p 3P1 39412.300 o; 6p 3P2 44042.977 o; 6p 1P1 54068.781 o;
  7s 3S1 62350.456; 7s 1S0 63928.243; 7p 3P0 69516.66 o; 7p 3P1 69661.89 o; 7p 3P2 71207.51 o; 7p 1P1 71295.15 o; 6d 1D2 71333.182;
  6d 3D1 71336.164; 6d 3D2 71396.220; 6d 3D3 71431.311]], { z = 80, ground = "6s2" })
terms("Ca", 49305.95, "1S 1P 1D 3S 3P 3D", [[4s2 1S0 0; 4p 3P0 15157.901 o; 4p 3P1 15210.063 o; 4p 3P2 15315.943 o; 3d 3D1 20335.360;
  3d 3D2 20349.260; 3d 3D3 20371.000; 3d 1D2 21849.634; 4p 1P1 23652.304 o; 5s 3S1 31539.495; 5s 1S0 33317.264; 5p 3P0 36547.688 o;
  5p 3P1 36554.749 o; 5p 3P2 36575.119 o; 5p 1P1 36731.615 o; 4d 1D2 37298.287; 4d 3D1 37748.197; 4d 3D2 37751.867; 4d 3D3 37757.449]],
  { z = 20, ground = "4s2" })
terms("Sr", 45932.09, "1S 1P 1D 3S 3P 3D", [[5s2 1S0 0; 5p 3P0 14317.520 o; 5p 3P1 14504.351 o; 5p 3P2 14898.563 o; 4d 3D1 18159.056;
  4d 3D2 18218.795; 4d 3D3 18319.267; 4d 1D2 20149.700; 5p 1P1 21698.482 o; 6s 3S1 29038.795; 6s 1S0 30591.80; 5d 1D2 34727.483;
  5d 3D1 35006.943; 5d 3D2 35022.015; 5d 3D3 35045.055]], { z = 38, ground = "5s2" })
terms("O", 109837.02, "1S 1D 3P 3S 5S 5P", [[2p4 3P2 0; 2p4 3P1 158.265; 2p4 3P0 226.977; 2p4 1D2 15867.862 life=2min; 2p4 1S0 33792.583 life=0.8s;
  3s 5S2 73768.200 o; 3s 3S1 76794.978 o; 3p 5P1 86625.757; 3p 5P2 86627.778; 3p 5P3 86631.454; 3p 3P1 88630.587; 3p 3P2 88631.146;
  3p 3P0 88631.303; 4s 5S2 95476.728 o; 4s 3S1 96225.049 o]], { z = 8, ground = "2p4", top = 34000 * CM })
terms("O III", 443085.7, "3P 1D 1S", [[2p2 3P0 0; 2p2 3P1 113.178; 2p2 3P2 306.174; 2p2 1D2 20273.27 life=38s; 2p2 1S0 43185.74 life=0.6s]],
  { z = 8, ground = "2p2", tex = "O^{2+}", top = 43200 * CM })
terms("Fe XIV", nil, "2P", "3p 2P1/2 0 o; 3p 2P3/2 18852.5 o life=17ms", { z = 26, ground = "3p", tex = "Fe^{13+}", top = 18900 * CM, lone = true })
terms("Ca II", 95751.88, "2S 2P 2D 2F", [[4s 2S1/2 0; 3d 2D3/2 13650.20; 3d 2D5/2 13710.89; 4p 2P1/2 25191.518 o; 4p 2P3/2 25414.414 o;
  5s 2S1/2 52166.94; 4d 2D3/2 56839.26; 4d 2D5/2 56858.47; 5p 2P1/2 60533.03 o; 5p 2P3/2 60611.29 o; 4f 2F5/2 68056.92 o; 4f 2F7/2 68056.92 o; 6s 2S1/2 70677.63]],
  { z = 20, ground = "4s", tex = "Ca^+" })

-- Edelgase und Festkoerper: Spalten nach Konfiguration; "Kennung Spalte Energie Paritaet J"
local function groups(name, limit, columns, data, o)
  local L = {}
  for s in data:gmatch("[^;]+") do
    local id, col, en, par, J, band = s:match("^%s*(%S+) (%S+) ([%d%.]+) (%d) (%S+)%s*(%S*)%s*$")
    L[#L + 1] = { id = id:gsub("_", " "), conf = col, col = col, e = tonumber(en) * CM, par = tonumber(par), J = tonumber(J), tex = "", band = tonumber(band) and tonumber(band) * CM }
  end
  local C = {}
  for w in columns:gmatch("%S+") do C[#C + 1] = { id = w, tex = w:gsub("_", " ") } end
  o = o or {}
  o.levels, o.limit, o.columns, o.grouped = L, limit and limit * CM, C, true
  return V.define(name, o)
end
groups("Ne", 173929.75, "2p6 3s 3p 4s 3d 4p 5s", [[2p6 2p6 0 0 0; 1s5 3s 134041.8400 1 2; 1s4 3s 134459.2871 1 1; 1s3 3s 134818.6405 1 0; 1s2 3s 135888.7173 1 1;
  2p10 3p 148257.7898 0 1; 2p9 3p 149657.0393 0 3; 2p8 3p 149824.2215 0 2; 2p7 3p 150121.5922 0 1; 2p6b 3p 150315.8612 0 2; 2p5 3p 150772.1118 0 1;
  2p4 3p 150858.5079 0 2; 2p3 3p 150917.4307 0 0; 2p2 3p 151038.4524 0 1; 2p1 3p 152970.7328 0 0; 2s5 4s 158601.1152 1 2; 2s4 4s 158795.9924 1 1;
  2s3 4s 159379.9935 1 0; 2s2 4s 159534.6196 1 1; 3d1 3d 161509.6305 1 0; 3d2 3d 161524.1739 1 1; 3d3 3d 161590.3412 1 4; 3d4 3d 162408.6536 1 2;
  3p4 4p 163708.60 0 2; 3p1 4p 164285.8872 0 0; 3s2 5s 166656.512 1 1]], { z = 10, ground = "2p6", base = 130000 * CM })
groups("Kr", 112914.43, "4p6 5p 6d", "1p0 4p6 0 0 0; 2p10 5p 91168.515 0 1; 5d5 6d 107676.152 1 1", { z = 36, ground = "4p6", base = 88000 * CM, top = 109000 * CM, sparse = true })
groups("ruby", nil, "4A2 2E 4T2 4T1", "4A2 4A2 0 0 1.5; 2E 2E 14403 0 0.5; 4T2 4T2 18000 0 0.5 1600; 4T1 4T1 24700 0 0.5 1900",
  { sym = "Cr^{3+}", ground = "4A2", solid = true, z = 24 })
groups("Nd:YAG", nil, "4I9/2 4I11/2 4F3/2 4F5/2", "4I9/2 4I9/2 0 0 4.5; 4I11/2 4I11/2 2110 0 5.5; 4F3/2 4F3/2 11507 0 1.5; 4F5/2 4F5/2 12370 0 2.5 260",
  { sym = "Nd^{3+}", ground = "4I9/2", solid = true, z = 60 })

-- Helium-Neon-Laser: Energien beider Atome ueber dem jeweiligen Grundzustand
groups("HeNe", nil, "He_1s2 He_2s Ne_2p6 Ne_3s Ne_3p Ne_4s Ne_4p Ne_5s", [[He_1S0 He_1s2 0 0 0; He_3S1 He_2s 159855.97 0 1; He_1S He_2s 166277.44 0 0;
  2p6 Ne_2p6 0 0 0; 1s4 Ne_3s 134459.29 1 1; 1s2 Ne_3s 135888.72 1 1; 2p10 Ne_3p 148257.79 0 1; 2p4 Ne_3p 150858.51 0 2; 2s2 Ne_4s 159534.62 1 1;
  3p4 Ne_4p 163708.60 0 2; 3s2 Ne_5s 166656.51 1 1]], { sym = "He-Ne", ground = "2p6", base = 128000 * CM, top = 170000 * CM, laser = true, wide = 1.45,
  default = { { "He 1S0", "He 3S1", "collision" }, { "He 1S0", "He 1S", "collision" }, { "He 3S1", "2s2", "transfer" }, { "He 1S", "3s2", "transfer" },
    { "3s2", "2p4", "laser" }, { "2s2", "2p4", "laser" }, { "3s2", "3p4", "laser" }, { "2p4", "1s2", "decay" }, { "1s4", "2p6", "wall" } } })
S["ruby"].default = { { "4A2", "4T2", "pump" }, { "4A2", "4T1", "pump" }, { "4T2", "2E", "nonradiative" }, { "4T1", "2E", "nonradiative" }, { "2E", "4A2", "laser" } }
S["Nd:YAG"].default = { { "4I9/2", "4F5/2", "pump" }, { "4F5/2", "4F3/2", "nonradiative" }, { "4F3/2", "4I11/2", "laser" }, { "4I11/2", "4I9/2", "nonradiative" } }

-- Wasserstoff und Ionen mit einem Elektron: Niveaus nach n und l ohne Feinstruktur
function V.hydrogen(z, a, nmax)
  local L, el = {}, E.list[z]
  local zero = V.bohr(z, 1, a)
  for n = 1, nmax or 7 do
    for l = 0, math.min(n - 1, 3) do
      L[#L + 1] = { id = n .. lower[l], conf = n .. lower[l], n = n, l = l, col = lower[l]:upper(), mult = 2, L = lower[l]:upper(),
        e = V.bohr(z, n, a) - zero, par = l % 2, tex = n .. lower[l] }
    end
  end
  return { name = el.sym, sym = el.sym, z = z, hydrogen = true, alkali = true, levels = L, limit = -zero, ground = "1s",
    tex = z > 1 and el.sym .. "^{" .. (z > 2 and z - 1 or "") .. "+}" or nil,
    columns = { { id = "S" }, { id = "P" }, { id = "D" }, { id = "F" } } }
end
V.define("H", V.hydrogen(1))

local alias = { ["Na I"] = "Na", ["He I"] = "He", ["Hg I"] = "Hg", ["Ne I"] = "Ne", ["O I"] = "O", ["Ca+"] = "Ca II", ["O2+"] = "O III", ["Fe13+"] = "Fe XIV",
  ["He-Ne"] = "HeNe", Rubin = "ruby", rubin = "ruby", ["Nd-YAG"] = "Nd:YAG", Nd = "Nd:YAG", Cr = "ruby" }
function V.scheme(name)
  name = tostring(name):gsub("^%s+", ""):gsub("%s+$", "")
  name = alias[name] or name
  if S[name] then return S[name] end
  local s = E.species(name)
  if not s then return nil end
  if s.electrons == 1 then return V.hydrogen(s.z, s.a) end
  if s.charge == 0 then return S[s.e.sym] end
  return nil
end
V.schemes = order

function V.find(T, id)
  id = id:gsub("^%s+", ""):gsub("%s+$", "")
  local r = {}
  for _, x in ipairs(T.levels) do if x.id == id then return { x } end end
  for _, x in ipairs(T.levels) do
    if x.conf == id or x.id:gsub("[%d/]+$", "") == id or x.id:sub(1, #id + 1) == id .. " " then r[#r + 1] = x end
  end
  return r
end
function V.allowed(a, b)
  if a.J and b.J and (math.abs(a.J - b.J) > 1 or a.J + b.J == 0) then return "forbidden" end
  if a.par == b.par then return "forbidden" end
  if a.l and b.l and math.abs(a.l - b.l) ~= 1 then return "forbidden" end
  if a.mult and b.mult and a.mult ~= b.mult then return "intercombination" end
  if a.L and b.L and not a.l and math.abs(letters[a.L] - letters[b.L]) > 1 then return "forbidden" end
  return "allowed"
end
-- alle erlaubten Uebergaenge eines Schemas (obere Energie zuerst genannt)
function V.transitions(T, inter)
  local r = {}
  for _, a in ipairs(T.levels) do
    for _, b in ipairs(T.levels) do
      if a.e > b.e then
        local k = V.allowed(a, b)
        if k == "allowed" or inter and k == "intercombination" then r[#r + 1] = { from = a, to = b, kind = k, dE = a.e - b.e } end
      end
    end
  end
  return r
end

------------------------------------------------------------------------
-- Beruehmte Linien
------------------------------------------------------------------------
local F, fnames = {}, {}
local function line(name, scheme, parts, de, en, o)
  local P = {}
  for s in parts:gmatch("[^;]+") do
    local a, b, l = s:match("^%s*(.-)%s*>%s*(.-)%s*:%s*(.-)%s*$")
    P[#P + 1] = { from = a, to = b, label = l ~= "" and l or nil }
  end
  local t = { name = name, scheme = scheme, parts = P, de = de, en = en }
  for k, v in pairs(o or {}) do t[k] = v end
  F[name] = t
  fnames[#fnames + 1] = name
end
line("sodium D", "Na", "3p1/2 > 3s1/2 : $\\mathrm D_1$; 3p3/2 > 3s1/2 : $\\mathrm D_2$", "Natriumdampflampe, Flammenfärbung", "sodium lamp, flame test")
line("lithium red", "Li", "2p1/2 > 2s1/2 : ; 2p3/2 > 2s1/2 :", "Flammenfärbung", "flame test", { merge = true })
line("potassium red", "K", "4p1/2 > 4s1/2 : ; 4p3/2 > 4s1/2 :", "Flammenfärbung", "flame test")
line("rubidium red", "Rb", "5p1/2 > 5s1/2 : $\\mathrm D_1$; 5p3/2 > 5s1/2 : $\\mathrm D_2$", "Entdeckung 1861, Laserkühlung", "discovery in 1861, laser cooling")
line("caesium blue", "Cs", "7p1/2 > 6s1/2 : ; 7p3/2 > 6s1/2 :", "Entdeckung 1860", "discovery in 1860")
line("mercury resonance", "Hg", "6p 3P1 > 6s2 1S0 :", "Franck-Hertz-Versuch, Leuchtstoffröhre", "Franck-Hertz experiment, fluorescent tube")
line("mercury green", "Hg", "7s 3S1 > 6p 3P2 :", "Quecksilberdampflampe", "mercury lamp")
line("mercury visible", "Hg", "7s 3S1 > 6p 3P0 : ; 7s 3S1 > 6p 3P1 : ; 7s 3S1 > 6p 3P2 : ; 6d 3D2 > 6p 1P1 : ; 6d 1D2 > 6p 1P1 :", "Quecksilberdampflampe", "mercury lamp")
line("helium D3", "He", "3d 3D3 > 2p 3P2 : $\\mathrm D_3$", "Entdeckung des Heliums in der Sonne 1868", "discovery of helium in the Sun in 1868")
line("HeNe laser", "Ne", "3s2 > 2p4 :", "Laser im Unterricht, Interferometrie", "laser in class, interferometry", { laser = true })
line("HeNe green", "Ne", "3s2 > 2p10 :", "grüner Helium-Neon-Laser", "green helium-neon laser", { laser = true })
line("HeNe infrared", "Ne", "2s2 > 2p4 : ; 3s2 > 3p4 :", "Helium-Neon-Laser im Infraroten", "infrared helium-neon laser", { laser = true })
line("aurora green", "O", "2p4 1S0 > 2p4 1D2 :", "Polarlicht", "aurora")
line("aurora red", "O", "2p4 1D2 > 2p4 3P2 : ; 2p4 1D2 > 2p4 3P1 :", "Polarlicht in großer Höhe", "aurora at high altitude")
line("nebulium", "O III", "2p2 1D2 > 2p2 3P1 : ; 2p2 1D2 > 2p2 3P2 :", "Gasnebel, für ein neues Element gehalten", "gaseous nebulae, taken for a new element")
line("coronium", "Fe XIV", "3p 2P3/2 > 3p 2P1/2 :", "Sonnenkorona, für ein neues Element gehalten", "solar corona, taken for a new element")
line("calcium H and K", "Ca II", "4p 2P1/2 > 4s 2S1/2 : H; 4p 2P3/2 > 4s 2S1/2 : K", "Sonnenspektrum", "solar spectrum")
line("krypton metre", "Kr", "5d5 > 2p10 :", "Definition des Meters 1960 bis 1983", "definition of the metre from 1960 to 1983")
line("strontium clock", "Sr", "5p 3P0 > 5s2 1S0 :", "optische Atomuhr", "optical atomic clock")
line("ruby laser", "ruby", "2E > 4A2 :", "erster Laser 1960", "first laser in 1960", { laser = true })
line("Nd:YAG laser", "Nd:YAG", "4F3/2 > 4I11/2 :", "Technik und Medizin", "engineering and medicine", { laser = true })
local falias = { ["aurora"] = { "aurora green", "aurora red" }, ["sodium D1"] = { "sodium D", 1 }, ["sodium D2"] = { "sodium D", 2 },
  ["cesium blue"] = { "caesium blue" }, ["krypton meter"] = { "krypton metre" }, ["Ca H and K"] = { "calcium H and K" }, ["neodymium laser"] = { "Nd:YAG laser" } }
-- eigenes Termschema aus Text: unit=eV, limit=.., columns={..}, levels={6p 3P1: 4.9, ..}
function V.parse(name, m, K, fail)
  local f = (m.unit == "cm-1" or m.unit == "1/cm") and CM or 1
  local L, C, seen = {}, {}, {}
  for _, s in ipairs(K.splittop(K.stripbraces(m.levels or ""))) do
    s = K.trim(s)
    if s ~= "" then
      local id, en = s:match("^(.-)%s*:%s*([%-%d%.]+)$")
      if not id then fail("Niveau '" .. s .. "' nicht lesbar, erwartet z. B. 6p 3P1: 4.9") else
        local conf, mult, l, J = id:match("^(.-)%s+(%d)([SPDFG])([%d/]*)$")
        local x = { id = id, e = tonumber(en) * f, conf = conf or id, tex = conf or id }
        if conf then
          x.mult, x.L, x.col = tonumber(mult), l, mult .. l
          local a, b = J:match("^(%d+)/(%d)$")
          x.J = a and a / b or tonumber(J)
          local ll = conf:match("%d([spdf])%d*$")
          x.par = ll and E.lnum[ll] % 2 or 0
        else x.col = id:match("^(%S+)%s") or "1" x.par = 0 end
        L[#L + 1] = x
        if not seen[x.col] then seen[x.col] = true C[#C + 1] = { id = x.col } end
      end
    end
  end
  if m.columns then
    C = {}
    for _, s in ipairs(K.splittop(K.stripbraces(m.columns))) do C[#C + 1] = { id = K.trim(s) } end
  end
  return { name = name, sym = m.symbol or name, tex = m.symbol, levels = L, columns = C, limit = m.limit and tonumber(m.limit) * f, own = true }
end
V.lines = fnames
function V.line(name)
  if F[name] then return F[name] end
  local a = falias[name]
  if not a then return nil end
  local t = {}
  for k, v in pairs(F[a[1]]) do t[k] = v end
  t.name = name
  if type(a[2]) == "number" then t.parts = { t.parts[a[2]] }
  elseif a[2] then
    t.parts = {}
    for _, n in ipairs(a) do for _, p in ipairs(F[n].parts) do t.parts[#t.parts + 1] = p end end
  end
  return t
end
-- Niveaus der Teile einer Linie: { {from=niveau, to=niveau, label=, dE=}, .. }
function V.resolve(T, parts)
  local r = {}
  for _, p in ipairs(parts) do
    for _, a in ipairs(V.find(T, p.from)) do
      for _, b in ipairs(V.find(T, p.to)) do
        if #parts > 0 then r[#r + 1] = { from = a, to = b, label = p.label, dE = a.e - b.e, kind = V.allowed(a, b) } end
      end
    end
  end
  return r
end

-- Hyperfeinstruktur des Grundzustands: Frequenz in Hz, Gesamtdrehimpulse F, Kernspin I
V.hyperfine = {
  H = { f = 1420405751.768, low = "0", high = "1", I = "1/2", term = "1\\mathrm s", de = "21-cm-Linie der Radioastronomie", en = "21 cm line of radio astronomy" },
  D = { f = 327384352.522, low = "1/2", high = "3/2", I = "1", term = "1\\mathrm s", de = "Deuterium", en = "deuterium" },
  Rb = { f = 6834682610.904, low = "1", high = "2", I = "3/2", term = "5\\mathrm s", de = "Rubidium-Atomuhr", en = "rubidium clock" },
  Cs = { f = 9192631770, low = "3", high = "4", I = "7/2", term = "6\\mathrm s", de = "Definition der Sekunde", en = "definition of the second" },
}
return V
