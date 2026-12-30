-- hhgym-atom-transition.lua -- Uebergaenge und Photonen, gemeinsam fuer Atombild und Niveauschema
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   T.photon(C, p, q, nm, extra)          Photon als Welle in der wahren Farbe von p nach q
--   T.photonlabel(C, m, nm, dE, name)     Beschriftung nach label, digits, medium oder nil
--   T.kind(m, a, b)                       "emission", "absorption", "collision", "ionisation", "recombination"
--   T.segments(list)                      Uebergaenge in Teilschritte zerlegen: { {from=, to=, m=, k=, first=, last=}, .. }
--   T.drawtransitions(C, H, list, prior)  H = Traeger: energy(station) -> eV oder nil, order(station) -> Zahl,
--                                         draw(seg, kind, nm, dE, i, n) zeichnet einen Teilschritt
return function(T)
  local D, V, Lv = T.D, T.V, require("hhgym-base-levels")
  local max, min, floor, abs = math.max, math.min, math.floor, math.abs
  T.Lv = Lv
  T.transitionkeys = "label;digits;medium;unit;photon;by;angle;x;length;color;side;arrow;style;text;stage"
  local set = D.set(T.transitionkeys)

  -- gezeichnete Wellenlaenge waechst schwach mit der wirklichen
  local function drawn(nm) return nm and max(0.13, min(0.42, 0.24 * (nm / 550) ^ 0.3)) or 0.22 end
  function T.photon(C, p, q, nm, extra, color)
    local region, col = T.light(nm)
    C.o:run("atom photon, atom " .. region .. " photon, draw=" .. (color or col) .. (extra or ""), Lv.wave(p, q, 0.075, drawn(nm)))
    return region
  end
  function T.shown(m, nm) return m.medium == "vacuum" and nm or V.air(nm) end
  function T.photonlabel(C, m, nm, dE, name)
    local l = m.label
    if l == "none" or l == "false" then return nil end
    if type(m.text) == "string" then return T.K.stripbraces(m.text) end
    local p = T.int(m.digits, 4, 1, 12)
    if l == nil or l == true or l == "wavelength" then return nm and T.math(T.length(C, T.shown(m, nm), p, m.unit)) end
    if l == "energy" then return dE and T.math(T.electronvolt(C, abs(dE), p)) end
    if l == "frequency" then return dE and T.math(T.hertz(C, V.frequency(dE), p)) end
    if l == "wavenumber" then return dE and T.math(T.sig(C, V.wavenumber(dE), p) .. "\\,\\mathrm{cm^{-1}}") end
    if l == "name" then return name end
    if l == "both" then return nm and "\\shortstack[l]{" .. T.math(T.length(C, T.shown(m, nm), p, m.unit)) .. "\\\\" .. T.math(T.electronvolt(C, abs(dE), p)) .. "}" end
    return T.K.stripbraces(l)
  end
  function T.kind(m, a, b, up)
    if m.by == "collision" then return up and (b == "inf" and "collision ionisation" or "collision") or "deexcitation" end
    if b == "inf" then return "ionisation" end
    if a == "inf" then return "recombination" end
    return up and "absorption" or "emission"
  end
  function T.segments(list)
    local r = {}
    for k, t in ipairs(list) do
      local st = T.stations(t.path)
      if st then
        local m, rest = D.split(t.opts or "", set)
        if T.K.trim(rest) ~= "" then m.style = (m.style and m.style .. "," or "") .. rest end
        for j = 1, #st - 1 do r[#r + 1] = { from = st[j], to = st[j + 1], m = m, k = k, j = j, first = j == 1, last = j == #st - 1, path = t.path } end
      end
    end
    return r
  end
  function T.drawtransitions(C, H, list, prior)
    local before = #T.segments(prior or {})
    local S = T.segments(list)
    for i, s in ipairs(S) do
      for k, v in pairs(C.m) do if s.m[k] == nil and set[k] and k ~= "text" then s.m[k] = v end end
      local a, b = H.energy(s.from), H.energy(s.to)
      local oa, ob = H.order(s.from), H.order(s.to)
      if not oa or not ob then T.warn("Uebergang '" .. s.path .. "': Niveau unbekannt")
      elseif oa == ob then T.warn("Uebergang '" .. s.path .. "': zweimal dasselbe Niveau")
      else
        local dE = a and b and b - a
        local up = ob > oa
        local kind = T.kind(s.m, s.from, s.to, up)
        s.by = nil
        if C.m.stages ~= "false" and C.staged then s.hot = T.stage(C, (C.stagebase or 1) + i) else s.hot = "" end
        -- Bild fuer Bild: das Elektron ist immer dort zu sehen, wo es gerade ist
        local step = C.staged and tonumber(C.m.step)
        if step and H.spot then
          if i == 1 and before == 0 and step <= (C.stagebase or 1) and not H.full then C.o:stage(1) T.electron(C, H.spot(s, kind, before + i, before + #S, "from")) s.hot = T.stage(C, (C.stagebase or 1) + i) end
          if step == (C.stagebase or 1) + i and not s.last then T.electron(C, H.spot(s, kind, before + i, before + #S, "to")) end
        end
        H.draw(s, kind, dE and V.wavelength(dE), dE, before + i, before + #S)
        -- bei "1>3>2>1" regt nur der erste Schritt durch Stoss an
        if s.m.by == "collision" and S[i + 1] and S[i + 1].k == s.k then
          local c = {} for k, v in pairs(S[i + 1].m) do c[k] = v end
          c.by = nil S[i + 1].m = c
          for k, v in pairs(C.m) do if k ~= "by" and c[k] == nil and set[k] then c[k] = v end end
          c.by = "photon"
        end
      end
    end
  end

  -- \atomTransition: Traeger ist das letzte Bild davor
  T.known.atomTransition = { T.transitionkeys }
  function T.cmd.atomTransition(q, m, C, args)
    local cmd, opts, subject, prior = args[2], args[3], args[4], args[5]
    if not T.hosts[cmd] then T.warn("\\atomTransition braucht vorher \\atomDraw, \\atomLevels oder \\atomTerms") return end
    local known = T.known[cmd]
    known.set = known.set or D.set("name;step;highlight;" .. known[1])
    if T.withoptions[cmd] then
      local first, more = T.subject(subject)
      subject, opts = first, more ~= "" and more .. "," .. opts or opts
    end
    local hm = D.split(opts, known.set)
    local H = T.hosts[cmd](C, hm, { subject }, true)
    if not H then return end
    C.name = type(hm.name) == "string" and hm.name or "atom"
    local list = T.transitions(args[1])
    T.drawtransitions(C, H, list, T.transitions(prior))
  end
  T.hosts = {}
end
