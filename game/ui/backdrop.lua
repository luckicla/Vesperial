-- Fondo animado: pintura en remolino (shader fondo.glsl) a la resolución real de la pantalla, sin pixelar (en móvil, a la
-- mitad con filtro lineal), con las paletas de Toorband Casino.
-- Con la opción «Fondo: Ilustrado» usa art/fondos/<escena>.png.
local G = love.graphics
local T = require("ui.theme")
local B = {}
local shader, canvas, last
local cur
local RW, RH = 640, 360   -- (se recalcula: resolución real de la pantalla)
-- c1 = niebla, c2 = brillo, c3 = fondo oscuro
-- Paletas y ritmos de las escenas de Toorband Casino.
local function hex(h)
    return {tonumber(h:sub(2, 3), 16) / 255, tonumber(h:sub(4, 5), 16) / 255, tonumber(h:sub(6, 7), 16) / 255}
end
local TB = {
    login      = {c0=hex("#020104"), c1=hex("#120d1f"), c2=hex("#33204f"), gold=hex("#d3ab50"), goldAmt=.8,  spin=.0032, flow=.04,  swirl=1.35, zoom=.85,  contrast=1.7,  intensity=1.0, sigil=.34, stars=.75, center=.10},
    hub        = {c0=hex("#04020a"), c1=hex("#1f0a3d"), c2=hex("#6d2a8f"), gold=hex("#d4ab55"), goldAmt=.62, spin=.0059, flow=.068, swirl=1.55, zoom=1.0,  contrast=2.0,  intensity=.88, sigil=.27, stars=.6,  center=.10},
    shop       = {c0=hex("#060105"), c1=hex("#3e0a1a"), c2=hex("#972438"), gold=hex("#f0c867"), goldAmt=.95, spin=.0105, flow=.11,  swirl=1.7,  zoom=1.08, contrast=2.25, intensity=.92, sigil=.22, stars=.5,  center=.14},
    collection = {c0=hex("#010309"), c1=hex("#0e2250"), c2=hex("#4a74b4"), gold=hex("#c7d2e8"), goldAmt=.55, spin=.0042, flow=.052, swirl=1.4,  zoom=.95,  contrast=1.9,  intensity=1.0, sigil=.25, stars=.85, center=.08},
    blackjack  = {c0=hex("#050103"), c1=hex("#35060f"), c2=hex("#7a1730"), gold=hex("#c9a24b"), goldAmt=.40, spin=.0035, flow=.048, swirl=1.35, zoom=1.0,  contrast=1.8,  intensity=.6,  sigil=.18, stars=.4,  center=.04},
    holdem     = {c0=hex("#010505"), c1=hex("#0a4a43"), c2=hex("#22897a"), gold=hex("#c4a54f"), goldAmt=.4,  spin=.0035, flow=.048, swirl=1.35, zoom=1.0,  contrast=1.8,  intensity=.86, sigil=.18, stars=.4,  center=.04},
    derrota    = {c0=hex("#050102"), c1=hex("#2a0508"), c2=hex("#7d1016"), gold=hex("#b83a30"), goldAmt=.35, spin=.0026, flow=.034, swirl=1.2,  zoom=.95, contrast=2.1,  intensity=.82, sigil=.2,  stars=.3,  center=.06},
    opening    = {c0=hex("#030108"), c1=hex("#2c0b55"), c2=hex("#a53ad0"), gold=hex("#ffd873"), goldAmt=1.0, spin=.0434, flow=.2,   swirl=2.05, zoom=1.12, contrast=2.9,  intensity=1.0, sigil=.30, stars=.7,  center=.62},
}
local sceneMap = {menu="hub", newrun="login", bazaar="shop", opening="opening", album="collection",
    combat="holdem", map="collection", shop="shop", rest="blackjack", event="login", reward="shop",
    summary="hub", help="login", options="login"}
-- Fondo de TINTA (fondo_tinta.glsl) en las pantallas del menú, un color por pantalla. Las de la expedición (mapa, combate,
-- tienda de la run, descanso...) siguen con el remolino de siempre. Al pasar de unas a otras se funde de un fondo al otro.
local INK = {
    menu    = {c0=hex("#06030c"), c1=hex("#1d0c33"), c2=hex("#7a3fb0"), gold=hex("#e0b860")},   -- violeta
    bazaar  = {c0=hex("#080205"), c1=hex("#3a0a18"), c2=hex("#b02a4a"), gold=hex("#f0c867")},   -- carmesí (Bazar)
    album   = {c0=hex("#02040a"), c1=hex("#0c1d45"), c2=hex("#3f7fd0"), gold=hex("#c7d2e8")},   -- azul (álbum y mazo)
    options = {c0=hex("#020706"), c1=hex("#0b2a2a"), c2=hex("#2f9a8c"), gold=hex("#c4e0d0")},   -- verde azulado
    stats   = {c0=hex("#020706"), c1=hex("#0b2a2a"), c2=hex("#2f9a8c"), gold=hex("#c4e0d0")},
    help    = {c0=hex("#050307"), c1=hex("#231a33"), c2=hex("#8a76b8"), gold=hex("#e8dcc0")},   -- lavanda
    mods    = {c0=hex("#050307"), c1=hex("#231a33"), c2=hex("#8a76b8"), gold=hex("#e8dcc0")},
    newrun  = {c0=hex("#070402"), c1=hex("#2a1606"), c2=hex("#b07a2a"), gold=hex("#ffd873")},   -- ámbar (preparar expedición)
    opening = {c0=hex("#05020c"), c1=hex("#2c0b55"), c2=hex("#c04ae0"), gold=hex("#ffd873"), speed=.35},   -- abrir sobres: más vivo
}
B.INK = INK
local inkShader, inkK, inkPal, inkT = nil, 0, nil, math.random() * 50
local inkCur = {c0={0,0,0}, c1={0,0,0}, c2={0,0,0}, gold={0,0,0}}
-- El fondo va con la música de batalla (music/batalla.ogg): con su ritmo (music/batalla_ritmo.lua, sacado del audio) se mueve
-- más deprisa y brilla más cuando la canción sube, late con los graves, cambia de color poco a poco en cada cambio de
-- sección y da un pulso de luz con un cambio de color más fuerte en los golpes grandes. Todo suave, y menos cuanto más
-- apagada suena (al preparar la expedición casi nada; en el mapa algo; en combate entero). Con «movimiento» apagado, nada.
local rhythm, groove = nil, {hue = 0, hueT = 0, hit = 0, lastPos = nil, e = 0, b = 0, pump = 0, drift = 0, turn = 0}
local function rhythmData()
    if rhythm == nil then
        local ok, r = pcall(require, "music.batalla_ritmo")
        rhythm = (ok and type(r) == "table" and r.e) and r or false
    end
    return rhythm or nil
end
-- gira un color alrededor del eje de los grises (cambio de tono que conserva el brillo)
local function hueRot(c, a)
    if math.abs(a) < .001 then return c end
    local cs, sn = math.cos(a), math.sin(a)
    local k = (1 - cs) / 3
    local q = math.sqrt(1 / 3) * sn
    local m00, m01, m02 = cs + k, k - q, k + q
    local r = c[1] * m00 + c[2] * m01 + c[3] * m02
    local g2 = c[1] * m02 + c[2] * m00 + c[3] * m01
    local b = c[1] * m01 + c[2] * m02 + c[3] * m00
    return {math.max(0, math.min(1, r)), math.max(0, math.min(1, g2)), math.max(0, math.min(1, b))}
end
local HUES = {0, .55, -.6, .95, -.3}   -- tonos por los que va pasando (radianes): el de la paleta y cuatro variaciones
local function grooveStep(app, dt)
    local A = package.loaded["audio"]
    local R = 0
    local data = rhythmData()
    local pos = A and A.position and A.position("batalla")
    if data and pos and app.data.options.motion ~= false then
        R = A.presence("batalla") or 0
        local i = math.floor(pos * data.fps) + 1
        local e, b = (data.e[i] or 0) / 99, (data.b[i] or 0) / 99
        groove.e = groove.e + (e - groove.e) * math.min(1, dt * 6)
        groove.b = groove.b + (b - groove.b) * math.min(1, dt * 10)
        local lp = groove.lastPos
        if lp and pos ~= lp then
            local function crossed(t) if pos >= lp then return t > lp and t <= pos else return t > lp or t <= pos end end
            for _, t in ipairs(data.hits or {}) do
                if crossed(t) and R > .3 then
                    groove.hit = 1; groove.hueT = groove.hueT + 2
                    app.pulseTime = app.t   -- onda de luz del fondo
                end
            end
            for _, t in ipairs(data.secs or {}) do if crossed(t) then groove.hueT = groove.hueT + 1 end end
            -- bombo: el fondo «bombea» (se acerca un poco y se ilumina el centro) y vuelve enseguida
            for k, t in ipairs(data.kicks or {}) do
                if crossed(t) then groove.pump = math.max(groove.pump, (data.kf and data.kf[k]) or .8) end
            end
        end
        groove.lastPos = pos
    else
        groove.e = groove.e * math.max(0, 1 - dt * 2); groove.b = groove.b * math.max(0, 1 - dt * 2)
        groove.lastPos = nil
    end
    groove.R = (groove.R or 0) + (R - (groove.R or 0)) * math.min(1, dt * 2)
    groove.hit = math.max(0, groove.hit - dt * 1.4)
    groove.pump = groove.pump * math.exp(-dt * 7)            -- el bombeo se va en un cuarto de segundo
    -- mientras suena: giro lento extra y deriva de color muy lenta (una vuelta de color en unos dos minutos y medio)
    groove.turn = groove.turn + dt * .035 * groove.R
    groove.drift = groove.drift + dt * .04 * groove.R
    local target = (HUES[(groove.hueT % #HUES) + 1] + .35 * math.sin(groove.drift)) * math.min(1, groove.R * 1.3)
    groove.hue = groove.hue + (target - groove.hue) * math.min(1, dt * (groove.hit > .5 and 2.5 or .6))
end
local NUM = {"goldAmt","spin","flow","swirl","zoom","contrast","intensity","sigil","stars","center"}
local COL = {"c0","c1","c2","gold"}
local spinT, flowT = math.random() * 6.28, math.random() * 40
local images = {}
local function bgImage(mode)
    if images[mode] == nil then
        local path = "art/fondos/" .. mode .. ".png"
        images[mode] = false
        if love.filesystem.getInfo(path) then
            local ok, img = pcall(G.newImage, path)
            if ok then img:setFilter("nearest", "nearest"); images[mode] = img end
        end
    end
    return images[mode]
end
-- Colores del fondo de la escena (niebla/brillo y dorado) para el frente de aparición del sello (ui/sello.lua).
function B.glowColors(app, mode)
    local pal = TB[sceneMap[mode or app.sceneName] or "hub"]
    if app.defeatAt then pal = TB.derrota end
    return pal.c2, pal.gold
end

-- Paleta que se ve ahora mismo en el fondo (ya fundida entre pantallas): c0 oscuro, c1 niebla, c2 brillo, dorado.
-- La usan las ventanas (ui/ventana.lua) para teñir su interior con los colores del fondo actual.
function B.palette(app, mode)
    local pal = TB[sceneMap[mode or (app and app.sceneName)] or "hub"]
    if app and app.defeatAt then pal = TB.derrota end
    local c = cur or pal
    return c.c0, c.c1, c.c2, c.gold
end

-- Lienzo del fondo ya pintado (para las ventanas translúcidas con ondas de agua, ui/ventana.lua): devuelve el lienzo, su ancho y
-- alto en píxeles, y el oscurecido que se le aplica encima. nil si todavía no se ha pintado ninguno. Cubre toda la ventana.
function B.canvas()
    if not canvas or not last or shader == false then return nil end
    return canvas, RW, RH, B.dim or .25
end

local sudPal = {c0={}, c1={}, c2={}, gold={}}
function B.suddenPalette(pal, k)
    local red, m = TB.derrota, .7 * k
    for _, n in ipairs(NUM) do sudPal[n] = pal[n] end
    sudPal.spin, sudPal.flow = pal.spin * (1 + .8 * k), pal.flow * (1 + .8 * k)
    for _, n in ipairs(COL) do
        for j = 1, 3 do sudPal[n][j] = pal[n][j] + (red[n][j] - pal[n][j]) * m end
    end
    return sudPal
end

function B.draw(app, mode, dim)
    local oldA = T.gAlpha; T.gAlpha = 1
    local key = mode or app.sceneName
    local pal = TB[sceneMap[key] or "hub"]
    if app.defeatAt then pal = TB.derrota end   -- derrota o rendición: fondo rojo oscuro hasta volver al menú (main.lua limpia defeatAt)
    -- muerte súbita (ui/suddendeath.lua): más rápido y tirando a rojo, sin saltos (cur se acerca poco a poco a esta paleta)
    local sd = app.sudden
    if sd and app.t - sd.t < .25 and not app.defeatAt then pal = B.suddenPalette(pal, sd.k) end
    local motion = app.data.options.motion
    local img = false -- el fondo ilustrado se retiró: siempre el animado
    if img then
        local t = motion and app.t or 0
        local iw, ih = img:getDimensions()
        local T = require("ui.theme")
        local vw, vh = T.X1 - T.X0, T.Y1 - T.Y0
        local sc = math.max(vw / iw, vh / ih) * (1.03 + .012 * math.sin(t * .25))
        G.setColor(1, 1, 1)
        G.draw(img, (T.X0 + T.X1) / 2 + math.sin(t * .13) * 6, (T.Y0 + T.Y1) / 2 + math.cos(t * .11) * 4, 0, sc, sc, iw / 2, ih / 2)
        -- motas de luz flotando
        if app.data.options.particles then
            G.setBlendMode("add")
            for i = 1, 22 do
                local px = (i * 173.3 + t * (6 + i % 5 * 3)) % 1320 - 20
                local py = 740 - ((t * (10 + i % 7 * 4) + i * 61) % 780)
                local a = .25 + .25 * math.sin(t * 2 + i)
                G.setColor(1, .8, .45, a)
                local s = 2 + i % 3
                G.rectangle("fill", math.floor(px / 2) * 2, math.floor(py / 2) * 2, s, s)
            end
            G.setBlendMode("alpha")
        end
        T.fill({0,0,0}, dim or .25)
        T.gAlpha = oldA
        return
    end
    -- lienzo a la resolución real (píxeles físicos de la ventana); en móvil, a la mitad y con filtro lineal
    local pw, ph = 1280, 720
    local dw, dh
    if G.getPixelDimensions then dw, dh = G.getPixelDimensions() end
    if not (dw and dh) and G.getDimensions then dw, dh = G.getDimensions() end
    if type(dw) == "number" and type(dh) == "number" and dw > 0 and dh > 0 then pw, ph = dw, dh end
    local q = app.mobile and .5 or 1
    local nw, nh = math.max(320, math.floor(pw * q)), math.max(180, math.floor(ph * q))
    if not canvas or RW ~= nw or RH ~= nh then
        RW, RH = nw, nh
        -- dpiscale=1: el lienzo mide exactamente RW x RH píxeles y el shader trabaja en píxeles reales
        canvas = G.newCanvas(RW, RH, {dpiscale = 1})
        canvas:setFilter("linear", "linear")
        last = nil
    end
    if shader == nil then
        local ok, s = pcall(G.newShader, "fondo.glsl")
        shader = ok and s or false
        if not ok and app.diagAdd then app:diagAdd("Fondo: " .. tostring(s)) end
    end
    if not cur then
        cur = {}
        for _, k in ipairs(NUM) do cur[k] = pal[k] end
        for _, k in ipairs(COL) do cur[k] = {unpack(pal[k])} end
    end
    if not last or app.t - last >= 1/30 then
        local dt = math.min(.1, app.t - (last or app.t))
        local k = math.min(1, dt * 2.6)
        for _, n in ipairs(NUM) do cur[n] = cur[n] + (pal[n] - cur[n]) * k end
        for _, n in ipairs(COL) do for j = 1, 3 do cur[n][j] = cur[n][j] + (pal[n][j] - cur[n][j]) * k end end
        local m = motion and 1 or .12
        grooveStep(app, dt)
        local gR = groove.R or 0
        local gE, gB = groove.e * gR, groove.b * gR
        local gP = groove.pump * gR
        spinT = (spinT + dt * cur.spin * m * (1 + 1.2 * gB + 1.5 * groove.hit) + dt * .035 * gR) % (math.pi * 2 * 64)
        flowT = flowT + dt * cur.flow * m * (1 + .9 * gE + 1.2 * groove.hit)
        last = app.t
        G.push("all"); G.setCanvas(canvas); G.origin(); G.setScissor(); G.clear(0, 0, 0, 1)
        -- tinta del menú: cuánto se ve (0..1) y su paleta (se funde de una pantalla a otra)
        local ipal = (not app.defeatAt) and INK[key] or nil
        if ipal then
            if not inkPal then for _, n in ipairs(COL) do inkCur[n] = {unpack(ipal[n])} end end
            inkPal = ipal
        end
        inkK = inkK + ((ipal and 1 or 0) - inkK) * k
        inkT = inkT + dt * ((inkPal and inkPal.speed) or .1) * m
        if inkK > .003 and inkShader == nil then
            local ok, s2 = pcall(G.newShader, "fondo_tinta.glsl")
            inkShader = ok and s2 or false
            if not ok and app.diagAdd then app:diagAdd("Fondo de tinta: " .. tostring(s2)) end
        end
        local fullInk = inkK > .999 and inkShader
        if fullInk then
            -- solo tinta: el remolino no se pinta (ahorra)
        elseif shader then
            G.setShader(shader)
            local pulse = math.max(0, 1 - (app.t - (app.pulseTime or -9)) * 1.2)
            local hu = groove.hue
            local params = {uRes={RW, RH}, uTime=app.t, uSpinT=spinT, uFlowT=flowT, uPix=RH / 360,
                uC0=cur.c0, uC1=hueRot(cur.c1, hu), uC2=hueRot(cur.c2, hu), uGold=cur.gold, uPulseC={1, .8, .4},
                uGoldAmt=cur.goldAmt * (1 + .5 * gE), uContrast=cur.contrast + .35 * gE + .4 * groove.hit,
                uIntensity=cur.intensity * (1 + .15 * gE + .12 * gP + .25 * groove.hit), uZoom=cur.zoom * (1 - .03 * gP),
                uSigil=0, uStars=0, uCenter=cur.center + .12 * gP + .2 * groove.hit,
                uSwirl=cur.swirl, uPulse=pulse, uPulseR=math.min(1.5, (app.t - (app.pulseTime or -9)) * .6),
                uCrt=.6, uFocus={.5, .5}}
            for k2, v in pairs(params) do pcall(shader.send, shader, k2, v) end
            G.setColor(1, 1, 1)
            G.rectangle("fill", 0, 0, RW, RH)
        else
            G.clear(cur.c1[1], cur.c1[2], cur.c1[3])
        end
        if inkK > .003 and inkShader and inkPal then
            for _, n in ipairs(COL) do for j = 1, 3 do inkCur[n][j] = inkCur[n][j] + (inkPal[n][j] - inkCur[n][j]) * k end end
            G.setShader(inkShader)
            local ip = {uRes={RW, RH}, uTime=app.t, uFlowT=inkT, uStars=0,
                uC0=inkCur.c0, uC1=inkCur.c1, uC2=inkCur.c2, uGold=inkCur.gold}
            for k2, v in pairs(ip) do pcall(inkShader.send, inkShader, k2, v) end
            G.setColor(1, 1, 1, inkK)
            G.rectangle("fill", 0, 0, RW, RH)
            G.setShader()
        end
        G.pop()
    end
    local T = require("ui.theme")
    local vw, vh = T.X1 - T.X0, T.Y1 - T.Y0
    local sc = math.max(vw / RW, vh / RH)
    G.setColor(1, 1, 1)
    G.draw(canvas, (T.X0 + T.X1) / 2, (T.Y0 + T.Y1) / 2, 0, sc, sc, RW / 2, RH / 2)
    -- el oscurecido también se funde entre pantallas
    B.dim = B.dim or (dim or .25)
    B.dim = B.dim + ((dim or .25) - B.dim) * math.min(1, (app.dt or .016) * 4)
    T.fill({0,0,0}, B.dim)
    T.gAlpha = oldA
end
return B
