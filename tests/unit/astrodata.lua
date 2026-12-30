local T = ...
local find = kpse.find_file
kpse.find_file = function(n) return n:match("^hhgym%-astro%-data") and "hhgym-astro/" .. n or nil end
local D = T.load("hhgym-astro-calc-data")
local W = T.load("hhgym-base-dataset")
-- jede mitgelieferte Datei laesst sich lesen, jede beschriebene Spalte ist vorhanden
for _, n in ipairs(D.order) do
  local d = D.sets[n]
  if d.file or d.make then
    local ok, t = pcall(D.open, n, nil, "de")
    T.ok(ok and t.n > 0, n .. ": " .. tostring(ok and "" or t))
    if ok then for _, c in ipairs(d.columns) do
      local f, hit = W.column(t, c[1]), false
      for i = 1, t.n do if f(i) ~= nil then hit = true break end end
      T.ok(hit, n .. ": " .. c[1])
    end end
    T.ok(d.source and d.license, n .. ": Quelle und Lizenz")
  end
end
for _, d in ipairs(D.downloads) do T.ok(#d == 4 and d[2]:match("^https://"), d[1][1]) end
local s = D.open("sunspots")
T.eq(s.cols.year[1] + 0, 1700, "erstes Jahr")
kpse.find_file = find
