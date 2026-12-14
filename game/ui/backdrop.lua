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
local origShader, menuShader = nil, nil   -- fondo.glsl (expedición y batalla) y fondo_menu.glsl (menú)
local inkCur = {c0={0,0,0}, c1={0,0,0}, c2={0,0,0}, gold={0,0,0}}
-- ===== El fondo va con la música =====
-- Cada canción con ritmo (music/<nombre>_ritmo.lua, sacado del audio con tools/ritmo.py) mueve el fondo: bombea con el
-- bombo (se acerca un poco y se ilumina el centro), gira despacio, brilla más cuando la canción sube y cambia de color poco a
-- poco en cada cambio de sección; en los golpes grandes, un pulso de luz y un cambio de color más marcado. Más fuerte en
-- combate y algo menos fuera. Con «movimiento» apagado, nada. B.beat() lo comparte con el menú (botones, nubes, logo).
-- Todo con el reloj real (love.timer), nunca el del combate: así a x1,5/x2/x3 el fondo no se queda atrás ni se congela.
local rhythms, groove = {}, {hue = 0, hueT = 0, hit = 0, lastPos = nil, e = 0, b = 0, pump = 0, drift = 0, kicks = 0, track = nil}
local RHYTHM_OF = {batalla = "batalla", batalla_triste = "batalla", batalla_jefe = "batalla", menu = "menu", tienda = "tienda",
    hoguera = "hoguera"}
local function rhythmData(name)
    if not name then return nil end
    local r = rhythms[name]
    if r == nil then
        local ok, d = pcall(require, "music." .. name .. "_ritmo")
        r = (ok and type(d) == "table" and d.e) and d or false
        rhythms[name] = r
    end
    return r or nil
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
local HUES = {0, .55, -.6, .95, -.3}
-- cuánto se nota en cada pantalla (1 = combate)
local MOVE = {combat = 1, reward = .85, map = .75, event = .65, newrun = .7, summary = .7, cashout = .7, opening = .9}
local function grooveStep(app, dt, key)
    local A = package.loaded["audio"]
    local cur = A and A.current and A.current() or nil
    local rn = RHYTHM_OF[cur or ""]
    local data = rhythmData(rn)
    local pos = data and A.position(rn)
    local R = 0
    if data and pos and app.data.options.motion ~= false then
        R = (A.presence(cur) or 0) * (MOVE[key] or .7)
        if cur == "batalla_triste" then R = R * .5 end
        if groove.track ~= rn then groove.track = rn; groove.lastPos = nil end
        local i = math.floor(pos * data.fps) + 1
        local e, b = (data.e[i] or 0) / 99, (data.b[i] or 0) / 99
        groove.e = groove.e + (e - groove.e) * math.min(1, dt * 6)
        groove.b = groove.b + (b - groove.b) * math.min(1, dt * 10)
        -- latido exacto: se mira el último bombo antes del segundo por el que va la canción (búsqueda binaria), así va
        -- clavado con el audio aunque el juego vaya a tirones; se va en un cuarto de segundo
        local ks, kf = data.kicks or {}, data.kf or {}
        local lo, hi = 1, #ks
        local idx = 0
        while lo <= hi do
            local mid = math.floor((lo + hi) / 2)
            if ks[mid] <= pos then idx = mid; lo = mid + 1 else hi = mid - 1 end
        end
        local kt, kk
        if idx > 0 then kt, kk = ks[idx], kf[idx] or .8
        elseif #ks > 0 then kt, kk = ks[#ks] - (data.dur or 0), kf[#ks] or .8 end   -- (justo después de volver a empezar)
        -- latido suave: un toque ligero en cada bombo (se va despacio, sin «BOOM») más la energía real de los graves y de
        -- las notas en ese instante, para que siga la canción entera y no solo el tempo
        local kick = kt and (kk * math.exp(-(pos - kt) * 6)) or 0
        local env = math.max(0, (groove.b or 0) - .25) / .75 * .6 + math.max(0, (groove.o or 0) - .2) / .8 * .4
        -- el bombo se nota (latido), pero más suave que al principio; la energía de la canción lo acompaña
        local target = .6 * kick + .4 * env
        local cur0 = groove.pump or 0
        -- sube rápido (25 ms) y baja suave (unos 170 ms)
        groove.pump = cur0 + (target - cur0) * math.min(1, dt * (target > cur0 and 40 or 6))
        if idx ~= groove.kidx then
            groove.kidx = idx
            -- cada golpe de bombo: un empujoncito de tono (el fondo cambia un poco con la música)
            if idx > 0 then groove.kicks = groove.kicks + 1; groove.hueT = groove.hueT + .12 * (R or 1) end
        end
        -- golpes grandes y cambios de sección: se detectan al pasar por ellos
        local lp = groove.lastPos
        if lp and ((pos > lp and pos - lp < 2) or pos < lp) then
            local function crossed(t) if pos >= lp then return t > lp and t <= pos else return t > lp or t <= pos end end
            for _, t in ipairs(data.hits or {}) do
                if crossed(t) and R > .3 then groove.hit = 1; groove.hueT = groove.hueT + 2 end
            end
            for _, t in ipairs(data.secs or {}) do if crossed(t) then groove.hueT = groove.hueT + 1 end end
        end
        -- notas y golpes agudos: la tinta se desplaza con ellos (no solo late)
        local ov = (data.o and data.o[i] or 0) / 99
        groove.o = (groove.o or 0) + (ov - (groove.o or 0)) * math.min(1, dt * 12)
        groove.lastPos = pos
    else
        groove.e = groove.e * math.max(0, 1 - dt * 2); groove.b = groove.b * math.max(0, 1 - dt * 2)
        groove.lastPos = nil
    end
    groove.R = (groove.R or 0) + (R - (groove.R or 0)) * math.min(1, dt * 2)
    groove.hit = math.max(0, groove.hit - dt * 1.4)
    if not (data and pos) then groove.pump = groove.pump * math.exp(-dt * 8); groove.o = (groove.o or 0) * math.exp(-dt * 4) end
    groove.drift = groove.drift + dt * .04 * groove.R
    -- (hueT puede no ser entero: cada bombo lo empuja un poco; se interpola entre dos tonos de la lista)
    local hi = math.floor(groove.hueT)
    local hf = groove.hueT - hi
    local h1, h2 = HUES[hi % #HUES + 1], HUES[(hi + 1) % #HUES + 1]
    local target = ((h1 + (h2 - h1) * hf) + .35 * math.sin(groove.drift)) * math.min(1, groove.R * 1.3)
    groove.hue = groove.hue + (target - groove.hue) * math.min(1, dt * (groove.hit > .5 and 2.5 or .6))
end
-- Para el menú: bombo (0..1, se va en un cuarto de segundo), número de bombos hasta ahora, golpe grande y cuánto se nota.
function B.beat() return groove.pump * (groove.R or 0), groove.kicks, groove.hit, groove.R or 0 end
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
    if not canvas or not last or inkShader == false then return nil end
    return canvas, RW, RH, B.dim or .25
end

local sudPal = {c0={}, c1={}, c2={}, gold={}}
function B.suddenPalette(pal, k)
    local red, m = TB.derrota, .7 * k
    for _, n in ipairs(NUM) do sudPal[n] = pal[n] end
    sudPal.spin, sudPal.flow = (pal.spin or .004) * (1 + .8 * k), (pal.flow or .05) * (1 + .8 * k)
    sudPal.swirl, sudPal.speed = pal.swirl, pal.speed
    for _, n in ipairs(COL) do
        for j = 1, 3 do sudPal[n][j] = pal[n][j] + (red[n][j] - pal[n][j]) * m end
    end
    return sudPal
end

-- Paleta de tinta y cuánto se «organiza» (0 = tinta suelta, 1 = remolino de combate) de cada pantalla.
-- Poca vida en combate (app.lowHp, de 0 a 1, lo pone scenes/combat.lua): los colores del fondo se van a rojo oscuro y
-- laten despacio, como un corazón (sin destellos)
local LOWHP = {{.07, .01, .02}, {.34, .03, .06}, {.62, .08, .10}}
local function lowHpCol(app, key, c, i)
    local k = (key == "combat" and app and app.lowHp) or 0
    if k < .01 or not c then return c end
    local beat = .5 + .5 * math.sin(love.timer.getTime() * 2 * math.pi * .9)   -- ~54 latidos por minuto
    local kk = k * (.75 + .25 * beat)
    local r = LOWHP[i + 1]
    return {c[1] + (r[1] - c[1]) * kk, c[2] + (r[2] - c[2]) * kk, c[3] + (r[3] - c[3]) * kk}
end

-- La masa se organiza, se deshace y se vuelve a organizar en ciclos lentos (B.orderNow): cuánto oscila en cada sitio
-- (en combate pasa más tiempo organizada; en el menú casi siempre suelta, «vibing», con algún momento en que se junta)
local ORDER_SWING = {combat = .15, map = .25}
function B.orderNow(key, base, rt, e)
    local amp = ORDER_SWING[key] or .4
    local cyc = .5 + .5 * math.sin(rt * .21 + math.sin(rt * .067) * 2.2)    -- unos 30 s por ciclo, irregular
    local o = base * (1 - amp) + amp * cyc + .08 * (e or 0)               -- la música la aprieta un pelín
    return math.max(0, math.min(1, o))
end
local ORDER = {combat = .85, menu = .15, map = .45, reward = .55, event = .35, newrun = .2, rest = .3, shop = .35, summary = .4, cashout = .4, opening = .6}
local function inkPalette(app, key)
    if app.defeatAt then return TB.derrota end
    return INK[key] or TB[sceneMap[key] or "hub"]
end
local lastRT, pulseSeen, pulseAt, sudSeen, sudAt = nil, nil, -9, nil, -9
function B.draw(app, mode, dim)
    local oldA = T.gAlpha; T.gAlpha = 1
    local key = mode or app.sceneName
    local RT = love.timer.getTime()      -- reloj real: el del combate puede ir a x3
    local pal = inkPalette(app, key)
    -- muerte súbita (ui/suddendeath.lua): tirando a rojo. app.sudden.t se renueva cada fotograma mientras dura.
    local sd = app.sudden
    if sd and sd.t ~= sudSeen then sudSeen = sd.t; sudAt = RT end
    if sd and RT - sudAt < .25 and not app.defeatAt then pal = B.suddenPalette(pal, sd.k) end
    -- onda de luz (app.pulseTime): se mira cuándo cambia, no su valor (puede venir del reloj del combate)
    if app.pulseTime ~= pulseSeen then pulseSeen = app.pulseTime; if app.pulseTime then pulseAt = RT end end
    local motion = app.data.options.motion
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
        canvas = G.newCanvas(RW, RH, {dpiscale = 1})
        canvas:setFilter("linear", "linear")
        last = nil
    end
    if inkShader == nil then
        local ok, s2 = pcall(G.newShader, "fondo_tinta.glsl")
        inkShader = ok and s2 or false
        if not ok and app.diagAdd then app:diagAdd("Fondo de tinta: " .. tostring(s2)) end
    end
    if not cur then
        cur = {order = ORDER[key] or 0, spin = pal.spin or .004, swirl = pal.swirl or 1.5}
        for _, k in ipairs(COL) do cur[k] = {unpack(pal[k])} end
    end
    if not lastRT or RT - lastRT >= 1/50 or RT < lastRT then
        local dt = math.max(0, math.min(.1, RT - (lastRT or RT)))
        lastRT = RT
        last = RT
        local k = math.min(1, dt * 2.6)
        for _, n in ipairs(COL) do for j = 1, 3 do cur[n][j] = cur[n][j] + (pal[n][j] - cur[n][j]) * k end end
        -- la tinta se organiza al entrar en combate y se desordena al salir (despacio)
        cur.order = cur.order + ((ORDER[key] or 0) - cur.order) * math.min(1, dt * .9)
        cur.spin = cur.spin + ((pal.spin or .004) - cur.spin) * k
        cur.swirl = cur.swirl + ((pal.swirl or 1.5) - cur.swirl) * k
        local m = motion and 1 or .12
        grooveStep(app, dt, key)
        local gR = groove.R or 0
        local gE, gB, gP = groove.e * gR, groove.b * gR, groove.pump * gR
        -- giro: muy lento para no marear (un pelín más con los graves)
        -- (en batalla gira un poco más rápido: x1.6)
        spinT = (spinT + dt * m * cur.spin * (1 + .3 * gB + 1.5 * gP) * (1 + 1.2 * cur.order) * (key == "combat" and 1.6 or 1)) % (math.pi * 2 * 64)
        -- la tinta avanza más deprisa con cada nota o golpe agudo: se mueve con la música
        local gO = (groove.o or 0) * gR
        local speed = (pal.speed or (.1 + .06 * cur.order)) * (1 + .3 * gE + .8 * gO + .3 * groove.hit)
        -- en batalla, mucho más quieto: movimientos pequeños y lentos (la música lo mueve poco)
        if key == "combat" then speed = (pal.speed or .1) * .4 * (1 + .25 * gE + .6 * gO) end
        inkT = inkT + dt * speed * m
        -- y se empuja un poco hacia un lado que va cambiando con cada golpe de bombo
        local pa = groove.kicks * 2.39996
        groove.pushX = (groove.pushX or 0) + (math.cos(pa) * .02 * gP - (groove.pushX or 0)) * math.min(1, dt * 6)
        groove.pushY = (groove.pushY or 0) + (math.sin(pa) * .02 * gP - (groove.pushY or 0)) * math.min(1, dt * 6)
        G.push("all"); G.setCanvas(canvas); G.origin(); G.setScissor(); G.clear(0, 0, 0, 1)
        -- Dos fondos: en la expedición y la batalla, el ORIGINAL (fondo.glsl: pintura que gira y palpita, definida y con
        -- color), con el giro, el latido y el tono atados a la música; en el menú y sus pantallas, la PRIMERA tinta
        -- (fondo_menu.glsl). Así al volver de la batalla al menú no cambia la escala de golpe (el «mega zoom»).
        local RUNK = {combat = true, map = true, reward = true, event = true, newrun = true, rest = true, shop = true,
            summary = true, cashout = true}
        if RUNK[key] then
            if origShader == nil then local ok3, s3 = pcall(G.newShader, "fondo.glsl"); origShader = ok3 and s3 or false end
        elseif menuShader == nil then
            local ok4, s4 = pcall(G.newShader, "fondo_menu.glsl"); menuShader = ok4 and s4 or false
        end
        local hu = groove.hue
        local pumpK = motion and gP or 0
        if RUNK[key] and origShader then
            local pulseK = math.max(0, 1 - (RT - math.max(pulseAt, groove.pulseAt or -9)) * 1.2)
            local battle = key == "combat"
            local op = {uRes = {RW, RH}, uTime = RT, uSpinT = spinT, uFlowT = inkT, uPix = RH / 360,
                uC0 = lowHpCol(app, key, cur.c0, 0), uC1 = lowHpCol(app, key, hueRot(cur.c1, hu), 1),
                uC2 = lowHpCol(app, key, hueRot(cur.c2, hu), 2), uGold = cur.gold, uPulseC = {1, .8, .4},
                uGoldAmt = .6, uContrast = battle and 2.35 or 2.0, uIntensity = .95,
                uZoom = 1 - (battle and .028 or .035) * pumpK,          -- palpita con el bombo (se acerca un poco)
                uSigil = 0, uStars = 0, uCenter = .06 + .10 * pumpK, uSwirl = cur.swirl,
                uPulse = motion and pulseK * .5 or 0, uPulseR = math.min(1.5, (RT - math.max(pulseAt, groove.pulseAt or -9)) * .6),
                uCrt = 0, uFocus = {.5, .5}}   -- (sin el efecto de tele antigua: líneas, viñeta y curvatura)
            G.setShader(origShader)
            for k2, v in pairs(op) do pcall(origShader.send, origShader, k2, v) end
            G.setColor(1, 1, 1, 1)
            G.rectangle("fill", 0, 0, RW, RH)
            G.setShader()
        elseif not RUNK[key] and menuShader then
            local mp = {uRes = {RW, RH}, uTime = RT, uFlowT = inkT, uStars = 0,
                uC0 = cur.c0, uC1 = hueRot(cur.c1, hu), uC2 = hueRot(cur.c2, hu), uGold = cur.gold}
            G.setShader(menuShader)
            for k2, v in pairs(mp) do pcall(menuShader.send, menuShader, k2, v) end
            G.setColor(1, 1, 1, 1)
            G.rectangle("fill", 0, 0, RW, RH)
            G.setShader()
        elseif inkShader then
            local pulseK = math.max(0, 1 - (RT - math.max(pulseAt, groove.pulseAt or -9)) * 1.2)
            local ip = {uRes = {RW, RH}, uTime = RT, uFlowT = inkT, uStars = 0,
                uC0 = lowHpCol(app, key, cur.c0, 0), uC1 = lowHpCol(app, key, hueRot(cur.c1, hu), 1),
                uC2 = lowHpCol(app, key, hueRot(cur.c2, hu), 2), uGold = cur.gold,
                uOrder = B.orderNow(key, cur.order, RT, gE), uSpin = spinT, uPump = motion and (key == "combat" and gP * .45 or gP) or 0, uHit = groove.hit * gR * .5, uSwirl = cur.swirl,
                uPush = {0, 0},   -- (sin empujones hacia los lados: el fondo gira y palpita, no se desplaza)
                uPulse = motion and pulseK or 0, uPulseR = math.min(1.5, (RT - math.max(pulseAt, groove.pulseAt or -9)) * .6)}
            G.setShader(inkShader)
            for k2, v in pairs(ip) do pcall(inkShader.send, inkShader, k2, v) end
            G.setColor(1, 1, 1, 1)
            G.rectangle("fill", 0, 0, RW, RH)
            G.setShader()
        else
            G.clear(cur.c1[1], cur.c1[2], cur.c1[3])
        end
        G.pop()
    end
    local vw, vh = T.X1 - T.X0, T.Y1 - T.Y0
    local sc = math.max(vw / RW, vh / RH)
    G.setColor(1, 1, 1)
    G.draw(canvas, (T.X0 + T.X1) / 2, (T.Y0 + T.Y1) / 2, 0, sc, sc, RW / 2, RH / 2)
    -- el oscurecido también se funde entre pantallas
    B.dim = B.dim or (dim or .25)
    B.dim = B.dim + ((dim or .25) - B.dim) * math.min(1, (love.timer.getDelta() or .016) * 4)
    T.fill({0,0,0}, B.dim)
    T.gAlpha = oldA
end
return B
