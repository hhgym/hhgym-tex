-- hhgym-solids-textures.lua -- Text und Bilder auf Flaechen (Bibliothek textures)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Der Inhalt steht als Kasten von 100pt x 100pt bereit; der Maler legt ihn je Dreieck
-- der Flaeche mit einer affinen Abbildung auf das Blatt (Bildkoordinaten 0..1).
return function(S)
  local v = S.vec
  local num, numlist, bool = S.num, S.numlist, S.bool
  local trim = require("hhgym-base").trim
  local abs, sqrt, floor = math.abs, math.sqrt, math.floor
  S.aspect = {}   -- Hoehe : Breite des Inhalts

  function S.setimage(name, wd, ht) S.aspect[name] = wd > 0 and ht / wd or 1 end
  function S.imagekey(name) return string.format("%.6f", S.aspect[name] or 1) end

  -- Bildkoordinaten einer Facette (nach Ecken geordnet) fuer alle Bilder des Koerpers
  function S.facetimages(sol, fi, L, n)
    local res = {}
    for _, im in ipairs(sol.images) do
      if im.face then
        if im.face == fi then
          local uv = {}
          for i, p in ipairs(L) do
            local d = v.sub(p, im.o)
            uv[i] = { v.dot(d, im.a), v.dot(d, im.b) }
          end
          res[#res + 1] = { name = im.name, uv = uv }
        end
      else
        local t = sol.P.uv and sol.P.uv[fi]
        if t and #t == #L then
          local per = sol.P.uv.period
          for k = per and -2 or 0, per and 2 or 0 do
            local uv, a1, a2, b1, b2 = {}, math.huge, -math.huge, math.huge, -math.huge
            for i, q in ipairs(t) do
              local a = (q[1] + k * (per or 0) - im.u1) / (im.u2 - im.u1)
              local b = (q[2] - im.v1) / (im.v2 - im.v1)
              uv[i] = { a, b }
              a1 = math.min(a1, a); a2 = math.max(a2, a); b1 = math.min(b1, b); b2 = math.max(b2, b)
            end
            if a1 < 1 and a2 > 0 and b1 < 1 and b2 > 0 then res[#res + 1] = { name = im.name, uv = uv } end
          end
        end
      end
    end
    for _, im in ipairs(sol.images) do if im.shaded then res.shaded = true end end
    return #res > 0 and res or nil
  end

  -- \solidWrap[at={u,v}, width=.. | u range=, v range=, repeat=n]{K}{Inhalt}
  S.objects.wrap = function(sc, obj, op, B)
    local K = S.getsolid(obj.args[1])
    local name = obj.args[2]
    if not K.P.uv then error("hhgym-solids: \\solidWrap: '" .. trim(obj.args[1]) .. "' has no surface coordinates (cut or combined solid?)") end
    local asp = S.aspect[name] or 1
    local d = K.info.dom
    K.images = K.images or {}
    local at = op.at and numlist(op.at) or { d[2] - d[1] >= 359 and -60 or (d[1] + d[2]) / 2, (d[3] + d[4]) / 2 }
    local ur, vr = op["u range"] and numlist(op["u range"]), op["v range"] and numlist(op["v range"])
    -- Laenge je Einheit von u und v an der Stelle at
    local function speed(du, dv)
      local h = 1e-3
      return v.norm(v.sub(S.surfacepoint(K, at[1] + h * du, at[2] + h * dv), S.surfacepoint(K, at[1] - h * du, at[2] - h * dv))) / (2 * h)
    end
    local su, sv = speed(1, 0), speed(0, 1)
    if ur then at[1] = (ur[1] + ur[2]) / 2 end
    if vr then at[2] = (vr[1] + vr[2]) / 2 end
    local wu, wv
    if ur then wu = ur[2] - ur[1] end
    if vr then wv = vr[2] - vr[1] end
    if op.width or not (wu or wv) then wu = num(op.width, 1.5) / su end
    if not wv then wv = wu * su * asp / sv end
    if not wu then wu = wv * sv / asp / su end
    local rep = floor(num(op["repeat"], 1))
    local step = op["repeat step"] and num(op["repeat step"], 0) or (K.P.uv.period or (d[2] - d[1])) / rep
    for k = 0, rep - 1 do
      local u0 = at[1] + k * step
      K.images[#K.images + 1] = { name = name, shaded = bool(op.shaded, false), u1 = u0 - wu / 2, u2 = u0 + wu / 2, v1 = at[2] - wv / 2, v2 = at[2] + wv / 2 }
    end
  end

  -- \solidFaceImage[fit=contain|cover|stretch, scale=, rotate=]{K}{Flaeche(n)}{Inhalt}
  S.objects.faceimage = function(sc, obj, op, B)
    local K = S.getsolid(obj.args[1])
    local name = obj.args[3]
    local asp = S.aspect[name] or 1
    K.images = K.images or {}
    for _, fi in ipairs(numlist(obj.args[2])) do
      fi = floor(fi)
      local f = K.P.facets[fi]
      if not f then error("hhgym-solids: \\solidFaceImage: no face " .. fi) end
      local L = {}
      for i, k in ipairs(f) do L[i] = K.P.vertices[k] end
      local n, C = v.unit(v.newell(L)), v.centroid(L)
      local z = S.CSG.point(0, 0, 1)
      -- aufrecht: b moeglichst nach oben, bei waagerechten Flaechen nach hinten
      local b = v.sub(z, v.mul(v.dot(z, n), n))
      if v.norm(b) < 1e-3 then b = S.CSG.point(0, n.z > 0 and 1 or -1, 0) end
      b = v.unit(b)
      local a = v.cross(b, n)
      local w = num(op.rotate, 0) * math.pi / 180
      a, b = v.add(v.mul(math.cos(w), a), v.mul(math.sin(w), b)), v.add(v.mul(-math.sin(w), a), v.mul(math.cos(w), b))
      local a1, a2, b1, b2 = math.huge, -math.huge, math.huge, -math.huge
      for _, p in ipairs(L) do
        local x, y = v.dot(v.sub(p, C), a), v.dot(v.sub(p, C), b)
        a1 = math.min(a1, x); a2 = math.max(a2, x); b1 = math.min(b1, y); b2 = math.max(b2, y)
      end
      local W, H = a2 - a1, b2 - b1
      local fit = op.fit and trim(op.fit) or "contain"
      if fit ~= "stretch" then
        local q = W * asp
        if (fit == "contain") == (q > H) then W = H / asp else H = q end
      end
      local s = num(op.scale, fit == "contain" and 0.8 or 1)
      W, H = W * s, H * s
      local m = fit == "stretch" and v.add(C, v.add(v.mul((a1 + a2) / 2, a), v.mul((b1 + b2) / 2, b))) or C
      local o = v.sub(m, v.add(v.mul(W / 2, a), v.mul(H / 2, b)))
      K.images[#K.images + 1] = { name = name, shaded = bool(op.shaded, false), face = fi, o = o, a = v.mul(1 / W, a), b = v.mul(1 / H, b) }
    end
  end
end
