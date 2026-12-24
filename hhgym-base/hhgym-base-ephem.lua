-- hhgym-base-ephem.lua -- Mond, Finsternisse, Ereignisse und Monde der Planeten
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Baut auf hhgym-base-astro auf; Winkel in Grad, Zeiten als Julianisches Datum in
-- UT (Mond und Sonne rechnen intern in TT = UT + Delta T).
--   local E = require('hhgym-base-ephem')
--   E.moon(jd)                    geozentrisch: Laenge, Breite (Aequinoktium des Datums), Abstand (km)
--   E.sun(jd)                     geozentrisch scheinbar: Laenge, Breite, Abstand (AE), VSOP87D
--   E.deltat(jd), E.nutation(jd), E.trueobliquity(jd), E.gast(jd)
--   E.geo(key, jd)                Planet/Kleinkoerper geozentrisch mit Lichtlaufzeit: Laenge, Breite, Abstand (AE)
--   E.moonphase(jd)               Elongation (0..360, zunehmend < 180), beleuchteter Anteil, Phasenwinkel
--   E.moonphases(jd0, jd1)        Liste {jd, kind = new|first|full|last}
--   E.eclipses(jd0, jd1, which)   Liste {jd, kind = solar|lunar, type, magnitude}
--   E.events(key, jd0, jd1)       Oppositionen, Konjunktionen, groesste Elongationen, Durchgaenge
--   E.galilean(jd)                Io, Europa, Ganymed, Kallisto: X, Y in Jupiterradien (X > 0: West)
--   E.saturnrings(jd)             Oeffnung B der Saturnringe (Grad, > 0: Nordseite sichtbar)
--   E.saturnsystem(jd)            Saturnmonde: x (West), y (Nord), z (zur Erde) in Saturnradien; B, P
--   E.solareclipsemap(jd, opts)   Gitter der groessten Bedeckung, Zentrallinie, Grenzen der Zone
--   E.localeclipse(jd, lon, lat)  Sonnenfinsternis am Ort: magnitude, jd, kind
--   E.lunarcontacts(jd), E.sublunar(jd)
-- Quellen: J. Meeus, Astronomical Algorithms (2. Aufl. 1998), Kap. 44 (Jupitermonde,
-- niedrige Genauigkeit), 45 (Saturnringe), 47 (Mond, die groessten Terme).
local A = require("hhgym-base-astro")
local E = {}
local sin, cos, asin, atan, sqrt, abs, floor = math.sin, math.cos, math.asin, math.atan, math.sqrt, math.abs, math.floor
local rad, deg = math.rad, math.deg
local function sd(x) return sin(rad(x)) end
local function cd(x) return cos(rad(x)) end
local function norm(x) return x % 360 end
local function wrap180(x) return (x + 180) % 360 - 180 end

-- --------------------------------------------------------------- Mond
-- Terme (D, M, M', F, Sigma l [1e-6 Grad], Sigma r [m])
local LR = {
  {0,0,1,0,6288774,-20905355}, {2,0,-1,0,1274027,-3699111}, {2,0,0,0,658314,-2955968},
  {0,0,2,0,213618,-569925}, {0,1,0,0,-185116,48888}, {0,0,0,2,-114332,-3149},
  {2,0,-2,0,58793,246158}, {2,-1,-1,0,57066,-152138}, {2,0,1,0,53322,-170733},
  {2,-1,0,0,45758,-204586}, {0,1,-1,0,-40923,-129620}, {1,0,0,0,-34720,108743},
  {0,1,1,0,-30383,104755}, {2,0,0,-2,15327,10321}, {0,0,1,2,-12528,0},
  {0,0,1,-2,10980,79661}, {4,0,-1,0,10675,-34782}, {0,0,3,0,10034,-23210},
  {4,0,-2,0,8548,-21636}, {2,1,-1,0,-7888,24208}, {2,1,0,0,-6766,30824},
  {1,0,-1,0,-5163,-8379}, {1,1,0,0,4987,-16675}, {2,-1,1,0,4036,-12831},
  {2,0,2,0,3994,-10445}, {4,0,0,0,3861,-11650}, {2,0,-3,0,3665,14403},
  {0,1,-2,0,-2689,-7003}, {2,0,-1,2,-2602,0}, {2,-1,-2,0,2390,10056}, {1,0,1,0,-2348,6322},
  {2,-2,0,0,2236,-9884}, {0,1,2,0,-2120,5751}, {0,2,0,0,-2069,0}, {2,-2,-1,0,2048,-4950},
  {2,0,1,-2,-1773,4130}, {2,0,0,2,-1595,0}, {4,-1,-1,0,1215,-3958}, {0,0,2,2,-1110,0},
  {3,0,-1,0,-892,3258}, {2,1,1,0,-810,2616}, {4,-1,-2,0,759,-1897}, {0,2,-1,0,-713,-2117},
  {2,2,-1,0,-700,2354}, {2,1,-2,0,691,0}, {2,-1,0,-2,596,0}, {4,0,1,0,549,-1423},
  {0,0,4,0,537,-1117}, {4,-1,0,0,520,-1571}, {1,0,-2,0,-487,-1739}, {2,1,0,-2,-399,0},
  {0,0,2,-2,-381,-4421}, {1,1,1,0,351,0}, {3,0,-2,0,-340,0}, {4,0,-3,0,330,0},
  {2,-1,2,0,327,0}, {0,2,1,0,-323,1165}, {1,1,-1,0,299,0}, {2,0,3,0,294,0},
  {2,0,-1,-2,0,8752}
}
local B = {
  {0,0,0,1,5128122}, {0,0,1,1,280602}, {0,0,1,-1,277693}, {2,0,0,-1,173237},
  {2,0,-1,1,55413}, {2,0,-1,-1,46271}, {2,0,0,1,32573}, {0,0,2,1,17198}, {2,0,1,-1,9266},
  {0,0,2,-1,8822}, {2,-1,0,-1,8216}, {2,0,-2,-1,4324}, {2,0,1,1,4200}, {2,1,0,-1,-3359},
  {2,-1,-1,1,2463}, {2,-1,0,1,2211}, {2,-1,-1,-1,2065}, {0,1,-1,-1,-1870},
  {4,0,-1,-1,1828}, {0,1,0,1,-1794}, {0,0,0,3,-1749}, {0,1,-1,1,-1565}, {1,0,0,1,-1491},
  {0,1,1,1,-1475}, {0,1,1,-1,-1410}, {0,1,0,-1,-1344}, {1,0,0,-1,-1335}, {0,0,3,1,1107},
  {4,0,0,-1,1021}, {4,0,-1,1,833}, {0,0,1,-3,777}, {4,0,-2,1,671}, {2,0,0,-3,607},
  {2,0,2,-1,596}, {2,-1,1,-1,491}, {2,0,-2,1,-451}, {0,0,3,-1,439}, {2,0,2,1,422},
  {2,0,-3,-1,421}, {2,1,-1,1,-366}, {2,1,0,1,-351}, {4,0,0,1,331}, {2,-1,1,1,315},
  {2,-2,0,-1,302}, {0,0,1,3,-283}, {2,1,1,-1,-229}, {1,1,0,-1,223}, {1,1,0,1,223},
  {0,1,-2,-1,-220}, {2,1,-1,-1,-220}, {1,0,1,1,-185}, {2,-1,-2,-1,181}, {0,1,2,1,-177},
  {4,0,-2,-1,176}, {4,-1,-1,-1,166}, {1,0,1,-1,-164}, {4,0,1,-1,132}, {1,0,-1,-1,-119},
  {4,-1,0,-1,115}, {2,-2,0,1,107}
}
-- Delta T = TT - UT in Sekunden (Tabelle IERS 1900-2025, sonst Espenak/Meeus,
-- Morrison/Stephenson); alle Eingaben sind UT, Mond und Sonne rechnen in TT.
local DT = { {1900, -2.8}, {1910, 10.4}, {1920, 21.2}, {1930, 24.0}, {1940, 24.3},
  {1950, 29.1}, {1960, 33.2}, {1970, 40.2}, {1980, 50.5}, {1990, 56.9},
  {2000, 63.8}, {2005, 64.7}, {2010, 66.1}, {2015, 67.6}, {2020, 69.4},
  {2025, 69.1}, {2050, 93.0} }
function E.deltat(jd)
  local y = 2000 + (jd - 2451545) / 365.25
  if y < 1900 or y > 2150 then
    local u = (y - 1820) / 100
    return -20 + 32 * u * u
  end
  if y > 2050 then return -20 + 32 * ((y - 1820) / 100) ^ 2 - 0.5628 * (2150 - y) end
  for k = 1, #DT - 1 do
    local a, b = DT[k], DT[k + 1]
    if y <= b[1] then return a[2] + (b[2] - a[2]) * (y - a[1]) / (b[1] - a[1]) end
  end
  return DT[#DT][2]
end
local function tt(jd) return jd + E.deltat(jd) / 86400 end

function E.moon(jd)
  local jd0 = jd
  jd = tt(jd)
  local T = (jd - 2451545) / 36525
  local Lp = 218.3164477 + 481267.88123421 * T - 0.0015786 * T * T
  local D  = 297.8501921 + 445267.1114034 * T - 0.0018819 * T * T
  local M  = 357.5291092 + 35999.0502909 * T - 0.0001536 * T * T
  local Mp = 134.9633964 + 477198.8675055 * T + 0.0087414 * T * T
  local F  = 93.2720950 + 483202.0175233 * T - 0.0036539 * T * T
  local A1 = 119.75 + 131.849 * T
  local A2 = 53.09 + 479264.290 * T
  local A3 = 313.45 + 481266.484 * T
  local Ee = 1 - 0.002516 * T - 0.0000074 * T * T
  local sl, sr, sb = 0, 0, 0
  for _, t in ipairs(LR) do
    local arg = t[1] * D + t[2] * M + t[3] * Mp + t[4] * F
    local f = abs(t[2]) == 1 and Ee or (abs(t[2]) == 2 and Ee * Ee or 1)
    sl = sl + f * t[5] * sd(arg)
    sr = sr + f * t[6] * cd(arg)
  end
  for _, t in ipairs(B) do
    local arg = t[1] * D + t[2] * M + t[3] * Mp + t[4] * F
    local f = abs(t[2]) == 1 and Ee or (abs(t[2]) == 2 and Ee * Ee or 1)
    sb = sb + f * t[5] * sd(arg)
  end
  sl = sl + 3958 * sd(A1) + 1962 * sd(Lp - F) + 318 * sd(A2)
  sb = sb - 2235 * sd(Lp) + 382 * sd(A3) + 175 * sd(A1 - F) + 175 * sd(A1 + F)
    + 127 * sd(Lp - Mp) - 115 * sd(Lp + Mp)
  local dp = E.nutation(jd0)
  return norm(Lp + sl / 1e6 + dp), sb / 1e6, 385000.56 + sr / 1000
end

-- Sonne geozentrisch (aus der Erdbahn von hhgym-base-astro, Aequinoktium des Datums)
-- VSOP87D Erde (Bretagnon/Francou 1988), Terme ab 5e-8 (Daten: astronomia, MIT)
local VSOP = {
  L = {
    {
      {1.7534704567,0,0}, {0.03341656456,4.6692568042,6283.07585},
      {0.00034894275,4.6261024176,12566.1517}, {3.417571e-05,2.8288657961,3.523118349},
      {3.497056e-05,2.7441180097,5753.384885}, {3.135896e-05,3.6276704176,77713.77147},
      {2.676218e-05,4.418083514,7860.419392}, {2.342687e-05,6.1351623763,3930.209696},
      {1.273166e-05,2.0370965577,529.6909651}, {1.324292e-05,0.74246356352,11506.76977},
      {9.01855e-06,2.0450544351,26.2983198}, {1.199167e-05,1.1096294432,1577.343542},
      {8.57223e-06,3.5084915696,398.1490034}, {7.79786e-06,1.1788265211,5223.69392},
      {9.9025e-06,5.2326812959,5884.926847}, {7.53141e-06,2.5333905382,5507.553239},
      {5.05264e-06,4.5829256305,18849.22755}, {4.92379e-06,4.2050663986,775.5226113},
      {3.56655e-06,2.9195411687,0.0673103028}, {2.84125e-06,1.8986903419,796.2980068},
      {2.4281e-06,0.34481140906,5486.777843}, {3.17087e-06,5.8490195222,11790.62909},
      {2.71039e-06,0.31488607649,10977.0788}, {2.0616e-06,4.8064660606,2544.31442},
      {2.05385e-06,1.8694781369,5573.142801}, {2.02261e-06,2.4576779546,6069.776755},
      {1.26184e-06,1.0830263021,20.77539549}, {1.55516e-06,0.83306073807,213.2990954},
      {1.15132e-06,0.64544911683,0.9803210682}, {1.02851e-06,0.63599846727,4694.002955},
      {1.01724e-06,4.2667982136,7.113547001}, {9.9206e-07,6.2099294026,2146.165416},
      {1.32212e-06,3.4111827556,2942.463423}, {9.7607e-07,0.6810127227,155.4203994},
      {8.5128e-07,1.2987074302,6275.962303}, {7.4651e-07,1.7550891616,5088.62884},
      {1.01895e-06,0.97569221824,15720.83878}, {8.4711e-07,3.6708009302,71430.69562},
      {7.3547e-07,4.6792656548,801.8209311}, {7.3874e-07,3.5031944317,3154.687085},
      {7.8756e-07,3.0369831314,12036.46073}, {7.9637e-07,1.807913307,17260.15465},
      {8.5803e-07,5.9832263126,161000.6857}, {5.6963e-07,2.7843039804,6286.598968},
      {6.1148e-07,1.8183981102,7084.896781}, {6.9627e-07,0.83297596966,9437.762935},
      {5.6116e-07,4.3869488078,14143.49524}, {6.2449e-07,3.9776388059,8827.39027},
      {5.1145e-07,0.28306864501,5856.477659}, {5.5577e-07,3.4700600906,6279.552732},
      {4.1036e-07,5.368173514,8429.241266}, {5.1605e-07,1.3328274698,1748.016413},
      {5.1992e-07,0.18914945834,12139.55351}, {4.9e-07,0.48735065033,1194.44701},
      {3.92e-07,6.1683299502,10447.38784}, {3.5566e-07,1.7759731469,6812.766815},
      {3.677e-07,6.0413385935,10213.28555}, {3.6596e-07,2.5695523863,1059.38193},
      {3.3291e-07,0.59309499459,17789.84562}, {3.5954e-07,1.708761119,2352.866154},
      {4.0938e-07,2.3985088171,19651.04848}, {3.0047e-07,2.7397512393,1349.86741},
      {3.0412e-07,0.44294464135,83996.84732}, {2.3663e-07,0.48473567763,8031.092263},
      {2.3574e-07,2.0652772005,3340.612427}, {2.1089e-07,4.148254641,951.7184063},
      {2.4738e-07,0.21484762138,3.590428652}, {2.5352e-07,3.164709534,4690.479836},
      {2.282e-07,5.2219788803,4705.732308}, {2.1419e-07,1.4256373552,16730.46369},
      {2.1891e-07,5.5559430256,553.5694028}, {1.7481e-07,4.5605290036,135.06508},
      {1.9925e-07,5.2220847127,12168.0027}, {1.986e-07,5.7747016765,6309.37417},
      {2.03e-07,0.37133792946,283.8593189}, {1.4421e-07,4.1931533255,242.728604},
      {1.6225e-07,5.9883772256,11769.85369}, {1.5077e-07,4.1956718107,6256.77753},
      {1.9124e-07,3.8221999695,23581.25818}, {1.8888e-07,5.3862688097,149854.4001},
      {1.4346e-07,3.7235508442,38.02767264}, {1.7898e-07,2.2149073565,13367.97263},
      {1.2054e-07,2.6222958835,955.5997416}, {1.1287e-07,0.17739328092,4164.31199},
      {1.3971e-07,4.4013814,6681.224853}, {1.3621e-07,1.8893447141,7632.94326},
      {1.2503e-07,1.1305241221,5.522924307}, {1.0498e-07,5.3590951867,1592.596014},
      {9.803e-08,0.99947478995,11371.70469}, {9.22e-08,4.5713860978,4292.330833},
      {1.0327e-07,6.1998256613,6438.496249}, {1.2003e-07,1.003514567,632.7837393},
      {1.0827e-07,0.32734520222,103.0927742}, {8.356e-08,4.5390268595,25132.3034},
      {1.0005e-07,6.0291496328,5746.271338}, {8.409e-08,3.2994674419,7234.794256},
      {8.006e-08,5.8214527191,28.44918747}, {1.0523e-07,0.93871805506,11926.25441},
      {7.686e-08,3.1214236317,7238.675592}, {9.378e-08,2.6241424103,5760.498432},
      {8.127e-08,6.1122800178,4732.030627}, {9.232e-08,0.48343968736,522.5774181},
      {9.802e-08,5.2441399115,27511.46787}, {7.871e-08,0.99590177926,5643.178564},
      {8.123e-08,6.2705301365,426.5981909}, {9.048e-08,5.336863359,6386.168624},
      {8.62e-08,4.1653821089,7058.598461}, {6.297e-08,4.7172481932,6836.645253},
      {7.575e-08,3.9738285891,11499.65622}, {7.756e-08,2.9572905676,23013.53954},
      {7.314e-08,0.60652505806,11513.88332}, {5.955e-08,2.8764104797,6283.14316},
      {6.534e-08,5.7907292603,18073.70494}, {7.188e-08,3.998315087,74.78159857},
      {7.346e-08,4.3858236544,316.3918697}, {5.413e-08,5.3919902464,419.4846439},
      {5.127e-08,2.3606284879,10973.55569}, {7.056e-08,0.32258441903,263.0839234},
      {6.625e-08,3.6647515867,17298.18233}, {6.762e-08,5.911325359,90955.55169},
      {5.547e-08,2.4515259766,12352.8526}, {5.958e-08,3.3205134468,6283.00854},
      {6.153e-08,1.4582333114,233141.3144}, {6.123e-08,1.0749490526,19804.82729},
      {5.188e-08,4.0650386402,6208.294251}, {5.307e-08,0.38217636096,31441.67757},
    },
    {
      {6283.3196675,0,0}, {0.00206058863,2.6782345558,6283.07585},
      {4.30343e-05,2.6351265041,12566.1517}, {4.25264e-06,1.5904698073,3.523118349},
      {1.08977e-06,2.9661800199,1577.343542}, {9.3478e-07,2.5921283537,18849.22755},
      {1.19261e-06,5.795574878,26.2983198}, {7.2122e-07,1.138461582,529.6909651},
      {6.7768e-07,1.8747230479,398.1490034}, {6.7327e-07,4.4091823517,5507.553239},
      {5.9027e-07,2.8879703846,5223.69392}, {5.5976e-07,2.1747168026,155.4203994},
      {4.5407e-07,0.39803079805,796.2980068}, {3.6369e-07,0.46624739835,775.5226113},
      {2.8958e-07,2.6470738388,7.113547001}, {1.9097e-07,1.8462833258,5486.777843},
      {2.0844e-07,5.3413827515,0.9803210682}, {1.8508e-07,4.9685512458,213.2990954},
      {1.6233e-07,0.03216483047,2544.31442}, {1.7293e-07,2.9911686495,6275.962303},
      {1.5832e-07,1.4304928533,2146.165416}, {1.4615e-07,1.2053236632,10977.0788},
      {1.1877e-07,3.2580481561,5088.62884}, {1.1514e-07,2.0750241815,4694.002955},
      {9.721e-08,4.2392547224,1349.86741}, {9.969e-08,1.302629911,6286.598968},
      {9.452e-08,2.6995706286,242.728604}, {1.2461e-07,2.8343228551,1748.016413},
      {1.1808e-07,5.2737979048,1194.44701}, {8.577e-08,5.6447586807,951.7184063},
      {1.0641e-07,0.76614199202,553.5694028}, {7.576e-08,5.3006266489,2352.866154},
      {5.834e-08,1.766499179,1059.38193}, {6.385e-08,2.6503398497,9437.762935},
      {5.223e-08,5.6613576762,71430.69562}, {5.305e-08,0.90857521574,3154.687085},
      {6.101e-08,4.6663258419,4690.479836}, {5.041e-08,1.4249010371,6438.496249},
      {5.198e-08,1.8535319734,801.8209311},
    },
    {
      {0.0005291887,0,0}, {8.719837e-05,1.0720966524,6283.07585},
      {3.09125e-06,0.86728818832,12566.1517}, {2.7339e-07,0.05297871691,3.523118349},
      {1.6334e-07,5.1882669104,26.2983198}, {1.5752e-07,3.6845788943,155.4203994},
      {9.541e-08,0.75742297675,18849.22755}, {8.937e-08,2.0570541912,77713.77147},
      {6.952e-08,0.8267330541,775.5226113}, {5.064e-08,4.6628452527,1577.343542},
    },
    {
      {2.89226e-06,5.8438419872,6283.07585}, {3.4955e-07,0,0},
      {1.6819e-07,5.4876691235,12566.1517},
    },
    {
      {1.14084e-06,3.1415926536,0}, {7.717e-08,4.1344658936,6283.07585},
    },
    {

    },
  },
  B = {
    {
      {2.7962e-06,3.1987015602,84334.66158}, {1.01643e-06,5.4224861926,5507.553239},
      {8.0445e-07,3.8801320446,5223.69392}, {4.3806e-07,3.7044468976,2352.866154},
      {3.1933e-07,4.0002636978,1577.343542}, {2.2724e-07,3.9847383156,1047.747312},
      {1.6392e-07,3.5645611978,5856.477659}, {1.8141e-07,4.9836747026,6283.07585},
      {1.4443e-07,3.7027561491,9437.762935}, {1.4304e-07,3.4111785753,10213.28555},
      {1.1246e-07,4.8282069053,14143.49524}, {1.09e-07,2.0857456233,6812.766815},
      {9.714e-08,3.4730394775,4694.002955}, {1.0367e-07,4.0566392795,71092.88135},
      {8.775e-08,4.4401651567,5753.384885}, {8.366e-08,4.9925151218,7084.896781},
      {6.921e-08,4.3255905407,6275.962303}, {9.145e-08,1.1418264661,6620.890113},
      {7.194e-08,3.6019320575,529.6909651}, {7.698e-08,5.5542574588,167621.5759},
      {5.285e-08,2.4844699157,4705.732308}, {5.208e-08,6.2499267454,18073.70494},
      {5.579e-08,4.4102365374,7860.419392},
    },
    {
      {9.03e-08,3.8972906189,5507.553239}, {6.177e-08,1.7303885035,5223.69392},
    },
    {

    },
    {

    },
    {

    },
  },
  R = {
    {
      {1.000139888,0,0}, {0.01670699626,3.0984635077,6283.07585},
      {0.00013956023,3.0552460962,12566.1517}, {3.08372e-05,5.1984667438,77713.77147},
      {1.628461e-05,1.1738774901,5753.384885}, {1.575568e-05,2.8468524582,7860.419392},
      {9.24799e-06,5.4529223408,11506.76977}, {5.42444e-06,4.5640914978,3930.209696},
      {4.7211e-06,3.6610002215,5884.926847}, {3.2878e-06,5.8998364648,5223.69392},
      {3.45983e-06,0.96368617687,5507.553239}, {3.06784e-06,0.29867139512,5573.142801},
      {1.74844e-06,3.0119363653,18849.22755}, {2.43189e-06,4.2734953615,11790.62909},
      {2.11829e-06,5.8471454031,1577.343542}, {1.85752e-06,5.0219444718,10977.0788},
      {1.09835e-06,5.0551063629,5486.777843}, {9.8316e-07,0.88681311277,6069.776755},
      {8.6499e-07,5.6895977825,15720.83878}, {8.5825e-07,1.2708373335,161000.6857},
      {6.2916e-07,0.92177108832,529.6909651}, {5.7056e-07,2.0137429201,83996.84732},
      {6.4903e-07,0.27250613787,17260.15465}, {4.9384e-07,3.2450124036,2544.31442},
      {5.5736e-07,5.2415979893,71430.69562}, {4.2515e-07,6.01110242,6275.962303},
      {4.6963e-07,2.5780507039,775.5226113}, {3.8968e-07,5.3607173817,4694.002955},
      {4.4661e-07,5.537158073,9437.762935}, {3.566e-07,1.6746805899,12036.46073},
      {3.1921e-07,0.18368229781,5088.62884}, {3.1846e-07,1.7777564209,398.1490034},
      {3.3193e-07,0.24370300098,7084.896781}, {3.8245e-07,2.3925534397,8827.39027},
      {2.8464e-07,1.2134486818,6286.598968}, {3.749e-07,0.82952922332,19651.04848},
      {3.6957e-07,4.9010759191,12139.55351}, {3.4537e-07,1.8427069328,2942.463423},
      {2.6275e-07,4.588968504,10447.38784}, {2.4596e-07,3.7866087548,8429.241266},
      {2.3587e-07,0.26866117066,796.2980068}, {2.7793e-07,1.899343309,6279.552732},
      {2.3927e-07,4.9959854814,5856.477659}, {2.0349e-07,4.6526799543,2146.165416},
      {2.3287e-07,2.8078365093,14143.49524}, {2.2103e-07,1.9500470299,3154.687085},
      {1.9506e-07,5.3822737139,2352.866154}, {1.7958e-07,0.19871379385,6812.766815},
      {1.7174e-07,4.4331556073,10213.28555}, {1.619e-07,5.2316050786,17789.84562},
      {1.7314e-07,6.1520078792,16730.46369}, {1.3814e-07,5.1896207403,8031.092263},
      {1.8833e-07,0.67306674027,149854.4001}, {1.8331e-07,2.2534873373,23581.25818},
      {1.3641e-07,3.685161188,4705.732308}, {1.3139e-07,0.65289581324,13367.97263},
      {1.0414e-07,4.3328568854,11769.85369}, {9.978e-08,4.2012633635,6309.37417},
      {1.0169e-07,1.5939068137,4690.479836}, {7.564e-08,2.6256059739,6256.77753},
      {9.661e-08,3.6758679122,27511.46787}, {6.743e-08,0.56270332741,3340.612427},
      {8.743e-08,6.0635912346,1748.016413}, {7.786e-08,3.6737123564,12168.0027},
      {6.633e-08,5.6614927779,11371.70469}, {7.712e-08,0.31242577789,7632.94326},
      {6.592e-08,3.1357626619,801.8209311}, {7.46e-08,5.6475718814,11926.25441},
      {6.933e-08,2.923845864,6681.224853}, {6.802e-08,1.4232980642,23013.53954},
      {6.115e-08,5.1339361545,1194.44701}, {6.477e-08,2.6498664849,19804.82729},
      {5.233e-08,4.6243405337,6438.496249}, {6.147e-08,3.0286393666,233141.3144},
      {5.314e-08,2.4071658085,11499.65622}, {5.128e-08,5.3239896569,11513.88332},
      {5.519e-08,2.090891545,17298.18233}, {5.625e-08,4.3405290305,90955.55169},
      {5.337e-08,5.099579051,31441.67757},
    },
    {
      {0.00103018608,1.1074896959,6283.07585}, {1.721238e-05,1.0644230142,12566.1517},
      {7.02215e-06,3.1415926536,0}, {3.2346e-07,1.0216905915,18849.22755},
      {3.0799e-07,2.8435380483,5507.553239}, {2.4971e-07,1.3190670948,5223.69392},
      {1.8485e-07,1.4242974861,1577.343542}, {1.0078e-07,5.9137819465,10977.0788},
      {8.634e-08,0.27146150602,5486.777843}, {8.654e-08,1.4204685443,6275.962303},
      {5.069e-08,1.6861342673,5088.62884},
    },
    {
      {4.359385e-05,5.7845513374,6283.07585}, {1.23633e-06,5.5793472216,12566.1517},
      {1.2341e-07,3.1415926536,0}, {8.792e-08,3.627777334,77713.77147},
      {5.689e-08,1.8695890508,5573.142801},
    },
    {
      {1.44595e-06,4.2731943515,6283.07585}, {6.729e-08,3.9169760866,12566.1517},
    },
    {

    },
    {

    },
  },
}
local function vsop(ser, tau)
  local sum, tp = 0, 1
  for _, terms in ipairs(ser) do
    local x = 0
    for _, t in ipairs(terms) do x = x + t[1] * math.cos(t[2] + t[3] * tau) end
    sum = sum + x * tp
    tp = tp * tau
  end
  return sum
end
-- Nutation (Meeus Kap. 22, 0,5"): Delta psi, Delta epsilon in Grad
function E.nutation(jd)
  local T = (tt(jd) - 2451545) / 36525
  local Om = 125.04452 - 1934.136261 * T
  local Ls = 280.4665 + 36000.7698 * T
  local Lm = 218.3165 + 481267.8813 * T
  local dpsi = -17.20 * sd(Om) - 1.32 * sd(2 * Ls) - 0.23 * sd(2 * Lm) + 0.21 * sd(2 * Om)
  local deps = 9.20 * cd(Om) + 0.57 * cd(2 * Ls) + 0.10 * cd(2 * Lm) - 0.09 * cd(2 * Om)
  return dpsi / 3600, deps / 3600
end
-- wahre Schiefe der Ekliptik und scheinbare Sternzeit Greenwich (Grad)
function E.trueobliquity(jd)
  local _, de = E.nutation(jd)
  return A.obliquity(jd) + de
end
function E.gast(jd)
  local dp = E.nutation(jd)
  return A.gmst(jd) * 15 + dp * cd(E.trueobliquity(jd))
end
-- Sonne (scheinbar, Ekliptik des Datums): VSOP87D, FK5, Nutation, Aberration
function E.sun(jd)
  local jt = tt(jd)
  local tau = (jt - 2451545) / 365250
  local L = deg(vsop(VSOP.L, tau))
  local Bv = deg(vsop(VSOP.B, tau))
  local r = vsop(VSOP.R, tau)
  local lon = L + 180
  local lat = -Bv
  local T = tau * 10
  local lp = lon - 1.397 * T - 0.00031 * T * T
  lon = lon - 0.09033 / 3600
  lat = lat + 0.03916 / 3600 * (cd(lp) - sd(lp))
  local dp = E.nutation(jd)
  return norm(lon + dp - 20.4898 / 3600 / r), lat, r
end

-- Planet oder Kleinkoerper geozentrisch mit Lichtlaufzeit (Aequinoktium des Datums)
local LT = 0.0057755183   -- Tage je AE
function E.geo(key, jd)
  local ex, ey, ez = A.helio("earth", jd, true)
  local dist, x, y, z = 0
  for _ = 1, 3 do
    local bx, by, bz = A.helio(key, jd - dist * LT, true)
    x, y, z = bx - ex, by - ey, bz - ez
    dist = sqrt(x * x + y * y + z * z)
  end
  return norm(deg(atan(y, x))), deg(asin(z / dist)), dist
end

-- Winkelabstand zweier Orte (Laenge, Breite)
local function sep(l1, b1, l2, b2)
  local c = sd(b1) * sd(b2) + cd(b1) * cd(b2) * cd(l1 - l2)
  return deg(math.acos(math.max(-1, math.min(1, c))))
end
E.separation = sep

function E.moonphase(jd)
  local lm, bm, rm = E.moon(jd)
  local ls, bs, rs = E.sun(jd)
  local el = norm(lm - ls)
  local psi = sep(lm, bm, ls, bs)
  local R = rs * 149597870.7
  local i = deg(atan(R * sd(psi), rm - R * cd(psi)))
  return el, (1 + cd(i)) / 2, i
end

-- --------------------------------------------------------------- Nullstellen
local function bisect(f, a, b)
  local fa = f(a)
  for _ = 1, 60 do
    local m = (a + b) / 2
    local fm = f(m)
    if (fm < 0) == (fa < 0) then a, fa = m, fm else b = m end
    if b - a < 1e-6 then break end
  end
  return (a + b) / 2
end
-- alle Nulldurchgaenge von f (stetig bis auf Spruenge um 360) in [jd0, jd1]
local function crossings(f, jd0, jd1, step, up)
  local out = {}
  local t, v = jd0, f(jd0)
  while t < jd1 do
    local t2 = math.min(t + step, jd1)
    local v2 = f(t2)
    if (v < 0) ~= (v2 < 0) and abs(v - v2) < 180 then
      if up == nil or (up and v2 > v) or (up == false and v2 < v) then
        out[#out + 1] = bisect(f, t, t2)
      end
    end
    t, v = t2, v2
  end
  return out
end
-- Minimum von f in [a, b] (Goldener Schnitt)
local function golden(f, a, b)
  local g = (sqrt(5) - 1) / 2
  local c, d = b - g * (b - a), a + g * (b - a)
  local fc, fd = f(c), f(d)
  for _ = 1, 60 do
    if fc < fd then b, d, fd = d, c, fc; c = b - g * (b - a); fc = f(c)
    else a, c, fc = c, d, fd; d = a + g * (b - a); fd = f(d) end
    if b - a < 1e-6 then break end
  end
  return (a + b) / 2, f((a + b) / 2)
end
E.golden = golden

-- --------------------------------------------------------------- Mondphasen
local phasekinds = { [0] = "new", [90] = "first", [180] = "full", [270] = "last" }
function E.moonphases(jd0, jd1, only)
  local list = {}
  for target, kind in pairs(phasekinds) do
    if not only or only[kind] then
      local f = function(t)
        local lm = E.moon(t)
        local ls = E.sun(t)
        return wrap180(lm - ls - target)
      end
      for _, t in ipairs(crossings(f, jd0, jd1, 2, true)) do
        list[#list + 1] = { jd = t, kind = kind }
      end
    end
  end
  table.sort(list, function(a, b) return a.jd < b.jd end)
  return list
end

-- --------------------------------------------------------------- Finsternisse
-- Erdradius (km), Mondradius (km), Sonnenradius (km), AE (km)
local RE, RM, RS, AU = 6378.14, 1737.4, 696000, 149597870.7
-- Mondfinsternis zur Zeit des Vollmonds t: Typ, Groesse (Kernschatten), Zeitpunkt der Mitte
local function lunar(t)
  local function s(x)
    local lm, bm = E.moon(x)
    local ls, bs = E.sun(x)
    return sep(lm, bm, ls + 180, -bs)
  end
  local tm, d = golden(s, t - 0.3, t + 0.3)
  local _, _, rm = E.moon(tm)
  local _, _, rs = E.sun(tm)
  local pim = deg(asin(RE / rm))
  local pis = deg(asin(RE / (rs * AU)))
  local ss = deg(asin(RS / (rs * AU)))
  local sm = deg(asin(RM / rm))
  local rhou = 1.02 * (pim + pis - ss)
  local rhop = 1.02 * (pim + pis + ss)
  local mu = (rhou + sm - d) / (2 * sm)
  local mp = (rhop + sm - d) / (2 * sm)
  if mp <= 0 then return nil end
  local typ = mu >= 1 and "total" or (mu > 0 and "partial" or "penumbral")
  return { jd = tm, kind = "lunar", type = typ, magnitude = mu > 0 and mu or mp, sep = d }
end
-- Sonnenfinsternis zur Zeit des Neumonds t (geozentrisch)
local function solar(t)
  local function s(x)
    local lm, bm = E.moon(x)
    local ls, bs = E.sun(x)
    return sep(lm, bm, ls, bs)
  end
  local tm, d = golden(s, t - 0.3, t + 0.3)
  local _, _, rm = E.moon(tm)
  local _, _, rs = E.sun(tm)
  local pim = deg(asin(RE / rm))
  local pis = deg(asin(RE / (rs * AU)))
  local ss = deg(asin(RS / (rs * AU)))
  local sm = deg(asin(RM / rm))
  if d >= pim - pis + sm + ss then return nil end
  local typ
  if d < pim - pis - 0.003 then
    -- zentral: Mond (vom Erdboden aus etwas groesser) gegen Sonne
    local smt = deg(asin(RM / (rm - RE)))
    if smt > ss * 1.0005 then typ = "total"
    elseif sm < ss then typ = "annular" else typ = "hybrid" end
  else
    typ = "partial"
  end
  local mag = (pim - pis + sm + ss - d) / (2 * ss)
  return { jd = tm, kind = "solar", type = typ, magnitude = math.min(mag, sm / ss), sep = d }
end
function E.eclipses(jd0, jd1, which)
  local only = {}
  if which ~= "lunar" then only.new = true end
  if which ~= "solar" then only.full = true end
  local out = {}
  for _, p in ipairs(E.moonphases(jd0 - 1, jd1 + 1, only)) do
    local _, bm = E.moon(p.jd)
    if abs(bm) < 1.6 then
      local ev = p.kind == "full" and lunar(p.jd) or solar(p.jd)
      if ev and ev.jd >= jd0 and ev.jd <= jd1 then out[#out + 1] = ev end
    end
  end
  return out
end

-- --------------------------------------------------------------- Ereignisse
local inner = { mercury = true, venus = true }
function E.events(key, jd0, jd1)
  local out = {}
  local function d(t)
    local l = E.geo(key, t)
    local ls = E.sun(t)
    return wrap180(l - ls)
  end
  local step = inner[key] and 2 or 5
  -- Konjunktionen (und Opposition)
  for _, t in ipairs(crossings(d, jd0, jd1, step)) do
    local _, b, r = E.geo(key, t)
    local _, _, rs = E.sun(t)
    if inner[key] then
      local inf = r < rs
      local ev = { jd = t, kind = inf and "inferior conjunction" or "superior conjunction", lat = b }
      out[#out + 1] = ev
      if inf then
        local ss = deg(asin(RS / (rs * AU)))
        -- kleinster Abstand von der Sonnenmitte
        local tm, dm = golden(function(x)
          local l1, b1 = E.geo(key, x)
          local l2, b2 = E.sun(x)
          return sep(l1, b1, l2, b2)
        end, t - 0.5, t + 0.5)
        if dm < ss then out[#out + 1] = { jd = tm, kind = "transit", sep = dm } end
      end
    else
      out[#out + 1] = { jd = t, kind = "conjunction", lat = b }
    end
  end
  if not inner[key] then
    local function o(t) return wrap180(d(t) + 180) end
    for _, t in ipairs(crossings(o, jd0, jd1, step)) do
      local _, _, r = E.geo(key, t)
      out[#out + 1] = { jd = t, kind = "opposition", dist = r }
    end
  else
    -- groesste Elongationen: Extrema von d
    local function slope(t) return wrap180(d(t + 0.5) - d(t - 0.5)) end
    for _, t in ipairs(crossings(slope, jd0, jd1, step)) do
      local v = d(t)
      if abs(v) > 10 then
        local l, b = E.geo(key, t)
        local ls, bs = E.sun(t)
        out[#out + 1] = { jd = t, kind = v > 0 and "greatest elongation east" or "greatest elongation west",
                          elong = sep(l, b, ls, bs) }
      end
    end
  end
  table.sort(out, function(a, b) return a.jd < b.jd end)
  return out
end

-- --------------------------------------------------------------- Jupitermonde
-- Meeus Kap. 44, niedrige Genauigkeit; X > 0 westlich, Y > 0 noerdlich (Jupiterradien)
function E.galilean(jd)
  local d = jd - 2451545.0
  local V = 172.74 + 0.00111588 * d
  local M = 357.529 + 0.9856003 * d
  local N = 20.020 + 0.0830853 * d + 0.329 * sd(V)
  local J = 66.115 + 0.9025179 * d - 0.329 * sd(V)
  local Aa = 1.915 * sd(M) + 0.020 * sd(2 * M)
  local Bb = 5.555 * sd(N) + 0.168 * sd(2 * N)
  local K = J + Aa - Bb
  local R = 1.00014 - 0.01671 * cd(M) - 0.00014 * cd(2 * M)
  local r = 5.20872 - 0.25208 * cd(N) - 0.00611 * cd(2 * N)
  local Delta = sqrt(r * r + R * R - 2 * r * R * cd(K))
  local psi = deg(asin(R / Delta * sd(K)))
  local lam = 34.35 + 0.083091 * d + 0.329 * sd(V) + Bb
  local DS = 3.12 * sd(lam + 42.8)
  local DE = DS - 2.22 * sd(psi) * cd(lam + 22) - 1.30 * (r - Delta) / Delta * sd(lam - 100.5)
  local dd = d - Delta / 173
  local u1 = 163.8069 + 203.4058646 * dd + psi - Bb
  local u2 = 358.4140 + 101.2916335 * dd + psi - Bb
  local u3 = 5.7176 + 50.2345180 * dd + psi - Bb
  local u4 = 224.8092 + 21.4879800 * dd + psi - Bb
  local G = 331.18 + 50.310482 * dd
  local H = 87.45 + 21.569231 * dd
  local c1, c2 = 0.473 * sd(2 * (u1 - u2)), 1.065 * sd(2 * (u2 - u3))
  local c3, c4 = 0.165 * sd(G), 0.843 * sd(H)
  local r1 = 5.9057 - 0.0244 * cd(2 * (u1 - u2))
  local r2 = 9.3966 - 0.0882 * cd(2 * (u2 - u3))
  local r3 = 14.9883 - 0.0216 * cd(G)
  local r4 = 26.3627 - 0.1939 * cd(H)
  local out = {}
  for i, m in ipairs({ { u1 + c1, r1 }, { u2 + c2, r2 }, { u3 + c3, r3 }, { u4 + c4, r4 } }) do
    -- z > 0: Mond vor Jupiter (naeher an der Erde)
    out[i] = { x = m[2] * sd(m[1]), y = -m[2] * cd(m[1]) * sd(DE), z = m[2] * cd(m[1]), r = m[2] }
  end
  return out, DE
end
E.galilean_names = { "io", "europa", "ganymede", "callisto" }

-- --------------------------------------------------------------- Saturnringe
function E.saturnrings(jd)
  local T = (jd - 2451545) / 36525
  local i = 28.075216 - 0.012998 * T + 0.000004 * T * T
  local O = 169.508470 + 1.394681 * T + 0.000412 * T * T
  local l, b = E.geo("saturn", jd)
  local sB = sd(i) * cd(b) * sd(l - O) - cd(i) * sd(b)
  return deg(asin(sB))
end

-- --------------------------------------------------------------- Himmelsebene
-- J2000-Ekliptik -> J2000-Aequator
local EPS0 = 23.4392911
local function ecl2equvec(x, y, z)
  local c, s = cd(EPS0), sd(EPS0)
  return x, y * c - z * s, y * s + z * c
end
local function vec(lon, lat)
  return cd(lat) * cd(lon), cd(lat) * sd(lon), sd(lat)
end
-- Basis der Himmelsebene um die Richtung d (Aequator J2000): Osten, Norden
local function skybasis(dx, dy, dz)
  local ra = atan(dy, dx)
  local dec = asin(dz)
  local ex, ey, ez = -sin(ra), cos(ra), 0
  local nx, ny, nz = -sin(dec) * cos(ra), -sin(dec) * sin(ra), cos(dec)
  return { ex, ey, ez }, { nx, ny, nz }
end
local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end

-- Saturnmonde: oskulierende Elemente (JPL Horizons, Ekliptik J2000, um Saturn) zur
-- Epoche 2027-01-01 0 h TDB; mittlere Laenge L0 = Knoten + Perizentrum + mittlere
-- Anomalie, fortgeschrieben mit der mittleren siderischen Bewegung n (Grad/Tag).
-- Ohne Praezession der Bahnen: einige Grad genau ueber wenige Jahre.
local SATEP = 2461406.5
local SATR = 60268     -- Aequatorradius Saturn (km)
E.saturnmoondata = {
  { "mimas",     185997, 0.0169, 29.624, 169.344, 256.044, 180.855, 381.994509 },
  { "enceladus", 238412, 0.0054, 28.046, 169.540, 207.287, 305.235, 262.731906 },
  { "tethys",    294974, 0.0011, 28.463, 171.661,  76.221, 359.824, 190.697912 },
  { "dione",     377647, 0.0022, 28.027, 169.556, 267.828, 280.841, 131.534931 },
  { "rhea",      527227, 0.0007, 28.282, 169.947, 177.832, 177.394,  79.690040 },
  { "titan",    1221944, 0.0288, 27.704, 169.081, 178.438, 312.404,  22.576976 },
  { "iapetus",  3564743, 0.0295, 16.971, 138.857, 230.964, 318.540,   4.537957 },
}
-- Saturnpol (Meeus Kap. 45, Ekliptik J2000 genaehert ueber T)
local function saturnpole(jd)
  local T = (jd - 2451545) / 36525
  local i = 28.075216 - 0.012998 * T
  local O = 169.508470 + 1.394681 * T
  -- Pol: Neigung i gegen die Ekliptik, Knoten O (Aequinoktium des Datums -> J2000)
  local Oj = O - A.precession(jd)
  return { sd(i) * sd(Oj), -sd(i) * cd(Oj), cd(i) }
end
-- Orte der Saturnmonde und Lage des Rings, von der Erde aus gesehen.
-- Rueckgabe: Liste {name, x (West), y (Nord), z (zur Erde)} in Saturnradien,
-- B (Grad), P (Positionswinkel des Nordpols, von Nord ueber Ost)
function E.saturnsystem(jd)
  local l, b, dist = E.geo("saturn", jd)
  l = l - A.precession(jd)
  local dx, dy, dz = ecl2equvec(vec(l, b))
  local d = { dx, dy, dz }
  local e, n = skybasis(dx, dy, dz)
  local t = jd - dist * LT
  local out = {}
  for k, m in ipairs(E.saturnmoondata) do
    local a, ec, inc, O, w, M0, nn = m[2], m[3], m[4], m[5], m[6], m[7], m[8]
    local M = rad((M0 + nn * (t - SATEP)) % 360)
    local Ek = M
    for _ = 1, 10 do Ek = Ek - (Ek - ec * sin(Ek) - M) / (1 - ec * cos(Ek)) end
    local xp, yp = a * (cos(Ek) - ec), a * sqrt(1 - ec * ec) * sin(Ek)
    local co, so, cO, sO, ci, si = cd(w), sd(w), cd(O), sd(O), cd(inc), sd(inc)
    local x = (co * cO - so * sO * ci) * xp - (so * cO + co * sO * ci) * yp
    local y = (co * sO + so * cO * ci) * xp + (co * cO * ci - so * sO) * yp
    local z = (so * xp + co * yp) * si
    local r = { ecl2equvec(x / SATR, y / SATR, z / SATR) }
    out[k] = { name = m[1], x = -dot(r, e), y = dot(r, n), z = -dot(r, d), r = a / SATR }
  end
  local p = { ecl2equvec(table.unpack(saturnpole(jd))) }
  local B = deg(asin(-dot(p, d)))
  local P = deg(atan(dot(p, e), dot(p, n)))
  return out, B, P
end

-- --------------------------------------------------------------- Finsternisse auf der Erde
-- geozentrische Rechteckkoordinaten (Aequator des Datums, km) von Mond und Sonne
local function moonsunvec(jd)
  local eps = E.trueobliquity(jd)
  local lm, bm, rm = E.moon(jd)
  local ls, bs, rs = E.sun(jd)
  local function eqv(lon, lat, r)
    local ra, dec = A.ecl2equ(lon, lat, eps)
    return { r * cd(dec) * cd(ra), r * cd(dec) * sd(ra), r * sd(dec) }
  end
  return eqv(lm, bm, rm), eqv(ls, bs, rs * AU)
end
-- Erdellipsoid WGS 84; Beobachter (geogr. Laenge, geodaetische Breite) zur Zeit
-- jd -> Ortsvektor (km) und Normale
local EA, EF = 6378.137, 1 / 298.257223563
local E2 = EF * (2 - EF)
local function observer(jd, lon, lat, th0)
  local th = (th0 or E.gast(jd)) + lon
  local sl, cl = sd(lat), cd(lat)
  local Nr = EA / sqrt(1 - E2 * sl * sl)
  return { Nr * cl * cd(th), Nr * cl * sd(th), Nr * (1 - E2) * sl },
         { cl * cd(th), cl * sd(th), sl }
end
-- Schnitt der Geraden P + s u mit dem Ellipsoid (erster Treffer) -> Punkt oder nil
local function ellhit(P, u)
  local k = 1 / (1 - EF)
  local Q = { P[1], P[2], P[3] * k }
  local w = { u[1], u[2], u[3] * k }
  local aa = w[1] * w[1] + w[2] * w[2] + w[3] * w[3]
  local bb = Q[1] * w[1] + Q[2] * w[2] + Q[3] * w[3]
  local cc = Q[1] * Q[1] + Q[2] * Q[2] + Q[3] * Q[3] - EA * EA
  local disc = bb * bb - aa * cc
  if disc < 0 then return nil end
  local sp = (-bb - sqrt(disc)) / aa
  return { P[1] + sp * u[1], P[2] + sp * u[2], P[3] + sp * u[3] }, sp
end
-- Punkt auf dem Ellipsoid -> geogr. Laenge, geodaetische Breite
local function geodetic(X, th)
  local p = sqrt(X[1] * X[1] + X[2] * X[2])
  local lat = deg(atan(X[3], (1 - E2) * p))
  local lon = ((deg(atan(X[2], X[1])) - th + 180) % 360) - 180
  return lon, lat
end
local function sub(a, b) return { a[1] - b[1], a[2] - b[2], a[3] - b[3] } end
local function len(a) return sqrt(dot(a, a)) end
-- Groesse einer Sonnenfinsternis am Ort (0: keine); auch Abstand d und |sm - ss|
local function topo(Mv, Sv, O, nv)
  local m, s = sub(Mv, O), sub(Sv, O)
  local lm, ls = len(m), len(s)
  if dot(s, nv or O) <= 0 then return -1, 0, 0, 0 end          -- Sonne unter dem Horizont
  local c = dot(m, s) / (lm * ls)
  local d = deg(math.acos(math.max(-1, math.min(1, c))))
  local sm, ss = deg(asin(RM / lm)), deg(asin(RS / ls))
  return (ss + sm - d) / (2 * ss), d, sm, ss
end
-- Karte einer Sonnenfinsternis zur Zeit tm (groesste Annaeherung, geozentrisch):
-- Gitter der groessten Bedeckung, Zentrallinie, Grenzen des Kernschattenpfads
function E.solareclipsemap(tm, opts)
  opts = opts or {}
  local step = (opts.step or 2)            -- Gitter in Grad
  local hw = opts.window or 0.16           -- halbe Dauer der Suche (Tage)
  local nt = opts.times or 120
  local samples = {}
  for k = 0, nt do
    local t = tm - hw + 2 * hw * k / nt
    local Mv, Sv = moonsunvec(t)
    samples[#samples + 1] = { t = t, M = Mv, S = Sv, th = E.gast(t) }
  end
  local nlon, nlat = floor(360 / step + 0.5), floor(180 / step + 0.5)
  local grid = {}
  for j = 0, nlat do
    local lat = -90 + j * step
    local row = {}
    for i = 0, nlon do
      local lon = -180 + i * step
      local best = -1
      for _, sm in ipairs(samples) do
        local O, nv = observer(sm.t, lon, lat, sm.th)
        local g = topo(sm.M, sm.S, O, nv)
        if g > best then best = g end
      end
      row[i] = best
    end
    grid[j] = row
  end
  -- Zentrallinie und Grenzen
  local central, north, south = {}, {}, {}
  local ctimes = {}
  local nc = opts.ctimes or 160
  for k = 0, nc do
    local t = tm - hw + 2 * hw * k / nc
    local Mv, Sv = moonsunvec(t)
    local u = sub(Mv, Sv); local lu = len(u); u = { u[1] / lu, u[2] / lu, u[3] / lu }
    local X = ellhit(Mv, u)
    if X then
      local lon, lat = geodetic(X, E.gast(t))
      central[#central + 1] = { lon, lat }
      ctimes[#ctimes + 1] = t
    end
  end
  -- Grenzen des Kern- bzw. Gegenschattens: in der Grundebene (senkrecht zur
  -- Schattenachse) um den Schattenradius quer zur Bewegung ueber dem Boden
  -- versetzen und entlang der Achse auf die Erde projizieren (Huellkurve).
  for k = 1, #central do
    local t = ctimes[k]
    local Mv, Sv = moonsunvec(t)
    local u = sub(Mv, Sv); local lu = len(u); u = { u[1] / lu, u[2] / lu, u[3] / lu }
    local th = E.gast(t)
    local a = central[math.max(1, k - 1)]
    local b = central[math.min(#central, k + 1)]
    local P1, P2 = observer(t, a[1], a[2]), observer(t, b[1], b[2])
    local v = sub(P2, P1)
    local vu = dot(v, u)
    v = { v[1] - vu * u[1], v[2] - vu * u[2], v[3] - vu * u[3] }
    local lv = len(v)
    if lv > 0 then
      v = { v[1] / lv, v[2] / lv, v[3] / lv }
      local w = { u[2] * v[3] - u[3] * v[2], u[3] * v[1] - u[1] * v[3], u[1] * v[2] - u[2] * v[1] }
      -- Kegel: Halbwinkel und Radius in Abstand s vom Mond
      local dms = lu
      local tf = math.tan(asin((RS - RM) / dms))
      local X = observer(t, central[k][1], central[k][2])
      local s0 = dot(sub(X, Mv), u)
      for _, sg in ipairs({ 1, -1 }) do
        local s = s0
        local hit
        for _ = 1, 4 do
          local r = math.abs(RM - s * tf)
          local C = { Mv[1] + sg * r * w[1], Mv[2] + sg * r * w[2], Mv[3] + sg * r * w[3] }
          local sp
          hit, sp = ellhit(C, u)
          if not hit then break end
          s = sp
        end
        if hit then
          local lon, lat = geodetic(hit, th)
          -- w zeigt nach links der Bewegung; Nordgrenze = groessere Breite
          local tgt = (sg == 1) and north or south
          tgt[#tgt + 1] = { lon, lat }
        end
      end
    end
  end
  -- links/rechts in Nord/Sued ordnen
  if #north > 0 and #south > 0 then
    local sn, ss = 0, 0
    for _, p in ipairs(north) do sn = sn + p[2] end
    for _, p in ipairs(south) do ss = ss + p[2] end
    if sn / #north < ss / #south then north, south = south, north end
  end
  -- Punkt der groessten Finsternis: Zentrallinie zur Zeit tm (falls zentral)
  local greatest, bd = nil, 1e9
  for k, t in ipairs(ctimes) do
    if math.abs(t - tm) < bd then bd, greatest = math.abs(t - tm), central[k] end
  end
  return { grid = grid, step = step, nlon = nlon, nlat = nlat, central = central,
           north = north, south = south, greatest = greatest }
end

-- Sonnenfinsternis an einem Ort: groesste Bedeckung, Zeit, Art (partial/total/annular)
function E.localeclipse(tm, lon, lat, opts)
  opts = opts or {}
  local hw = opts.window or 0.16
  local function g(t)
    local Mv, Sv = moonsunvec(t)
    local O, nv = observer(t, lon, lat)
    return topo(Mv, Sv, O, nv)
  end
  local best, bt = -1, tm
  local n = 200
  for k = 0, n do
    local t = tm - hw + 2 * hw * k / n
    local m = g(t)
    if m > best then best, bt = m, t end
  end
  if best <= 0 then return { magnitude = 0 } end
  local a, b = bt - 2 * hw / n, bt + 2 * hw / n
  for _ = 1, 40 do
    local m1, m2 = a + (b - a) / 3, b - (b - a) / 3
    if g(m1) < g(m2) then a = m1 else b = m2 end
  end
  bt = (a + b) / 2
  local m, d, sm, ss = g(bt)
  local kind = 'partial'
  if d < math.abs(sm - ss) then kind = (sm >= ss) and 'total' or 'annular' end
  return { magnitude = m, jd = bt, kind = kind }
end

-- Mondfinsternis: Kontaktzeiten (Halbschatten, Kernschatten, Totalitaet)
function E.lunarcontacts(tm)
  local function s(x)
    local lm, bm = E.moon(x)
    local ls, bs = E.sun(x)
    return sep(lm, bm, ls + 180, -bs)
  end
  local _, _, rm = E.moon(tm)
  local _, _, rs = E.sun(tm)
  local pim = deg(asin(RE / rm))
  local pis = deg(asin(RE / (rs * AU)))
  local ss = deg(asin(RS / (rs * AU)))
  local sm = deg(asin(RM / rm))
  local rhou = 1.02 * (pim + pis - ss)
  local rhop = 1.02 * (pim + pis + ss)
  local out = { mid = tm }
  local function contact(limit, key)
    if s(tm) >= limit then return end
    local function f(x) return s(x) - limit end
    local a, b = tm - 0.25, tm
    for _ = 1, 50 do local m = (a + b) / 2; if f(m) > 0 then a = m else b = m end end
    out[key .. "1"] = (a + b) / 2
    a, b = tm, tm + 0.25
    for _ = 1, 50 do local m = (a + b) / 2; if f(m) < 0 then a = m else b = m end end
    out[key .. "2"] = (a + b) / 2
  end
  contact(rhop + sm, "P")
  contact(rhou + sm, "U")
  contact(rhou - sm, "T")
  return out
end
-- Bildpunkt des Mondes (geogr. Laenge, Breite)
function E.sublunar(jd)
  local lm, bm = E.moon(jd)
  local ra, dec = A.ecl2equ(lm, bm, A.obliquity(jd))
  return ((ra - E.gast(jd) + 180) % 360) - 180, dec
end

-- Saturnmonde (Kreisbahnen; Radien in Saturnradien, Umlaufzeiten in Tagen)
E.saturnmoons = {
  { "mimas", 3.08, 0.942 }, { "enceladus", 3.95, 1.370 }, { "tethys", 4.89, 1.888 },
  { "dione", 6.26, 2.737 }, { "rhea", 8.74, 4.518 }, { "titan", 20.27, 15.945 },
  { "iapetus", 59.09, 79.33 },
}

-- Beobachter auf dem Ellipsoid: Ortsvektor (km) und Normale, aequatorial des Datums
E.observer = observer

return E
