-- Tsukiko (BlackCard s4_tsukiko, súcubo yandere y tahúr): se presenta UNA vez en el menú del juego normal y te da su carta.
--   * Sale por la esquina de abajo a la derecha, te dice que eres suyo, mira fatal a Milo (que está en el título: se asusta y
--     tiembla, ui/milomenu.lua) y te regala su carta. Después se va por donde vino.
--   * Su cuadro de diálogo NO es el de Milo: granate casi negro, borde morado con espinas y candados de corazón, y letra de naipe
--     de lujo (fuentes serif / serifR) en lugar de la de siempre.
--   * Imágenes (opcionales, PNG con fondo transparente, de cintura para arriba, mirando hacia la izquierda):
--       art/ui/tsukiko/<estado>.png  con estado = neutra, feliz, yandere, posesiva, celosa, enamorada, sonrojada, picara, beso.
--     Si faltan, usa las figuras de su carta (art/blackcard/s4_tsukiko/figura_<estado>.png) y, si tampoco están, su carta.
--   * Animaciones (opcionales): art/ui/tsukiko/anim/<animación>_1.png, _2.png... (mismo encuadre que los retratos). Se usan
--     solas si existen: entra (asoma por la esquina), respira (en reposo), parpadea, habla (boca, mientras escribe),
--     mirada (mira mal a Milo), abrazo (posesiva), corazones (ojos de corazón), carta (saca su carta y te la da), beso,
--     risa, despide (adiós con la mano) y sale (se va por la esquina). Cada frase dice qué animación lleva (anim).
--   * Se recuerda en app.data.tsukiko.intro. Solo offline (en Vesperial Online la colección la lleva el servidor).
--   M.maybeStart(app)   desde el menú: la lanza si toca
--   M.start(app)        la lanza ya (Ayuda > «Conocer a Tsukiko», pruebas)
local utf8 = require("utf8")   -- (en LÖVE no viene cargado: sin esto el texto salía de golpe)
local T = require("ui.theme")
local g = love.graphics

local M = {}
M.CARD = "s4_tsukiko"
M.COL = {.80, .48, 1}          -- morado de Tsukiko
local BOX, EDGE, INK = {.13, .03, .08}, {.62, .24, .78}, {1, .90, .96}

-- Lo que dice. face = expresión; milo = true: mira a Milo (él se asusta).
M.LINES = {
    {face = "feliz", anim = "corazones", t = "Por fin te encuentro :3 Llevaba muchísimo tiempo mirándote... desde aquí, desde la esquina. Siempre ;D"},
    {face = "yandere", anim = "mirada", milo = true, t = "Y tú, bufón... ¿qué haces ahí sentado en MI título? >:C Bájate. Ahora."},
    {face = "posesiva", anim = "abrazo", t = "No vuelvas a hablar con él. Ni con él ni con nadie. Eres mío :3 Mío y de nadie más B)",
        -- respuestas del jugador (botones): cada una tiene su contestación de Tsukiko antes de seguir
        o = {
            {"Soy tuyo, Tsukiko", r = {face = "obsesiva", anim = "corazones", t = "Lo sabía ;D Lo supe desde el primer día. Nunca, nunca, nunca te voy a soltar :3"}},
            {"Pero Milo es mi amigo...", r = {face = "yandere", anim = "mirada", milo = true, t = "¿Amigo? :v Qué gracioso. Bueno... pronto dejará de serlo >:C Tranquilo, no le dolerá. Mucho :p"}},
            {"Me das un poco de miedo", r = {face = "sonrojada", anim = "risa", t = "¿Miedo? Ay, qué mono :3 Eso es que te importo. Ya te acostumbrarás... no tienes otra opción ;D"}},
        }},
    {face = "enamorada", anim = "carta", t = "Toma, mi carta :p Así me llevas contigo a todas las partidas... y yo te veo siempre. Siempre, siempre B)"},
    {face = "picara", anim = "beso", gift = true, t = "Ah, y si te pillo charlando con ese payaso... lo sabré >:C Yo siempre lo sé ;D"},
}
M.FPS = 8   -- fotogramas por segundo de sus animaciones

local imgs = {}
local function load(p)
    local im = imgs[p]
    if im == nil then
        im = false
        if love.filesystem.getInfo(p) then
            local ok, i = pcall(g.newImage, p, {mipmaps = true})
            if not ok then ok, i = pcall(g.newImage, p) end
            if ok and i then pcall(function() i:setFilter("linear", "linear") end); im = i end
        end
        imgs[p] = im
    end
    return im or nil
end
local function portrait(face)
    return load("art/ui/tsukiko/" .. face .. ".png") or load("art/ui/tsukiko/neutra.png")
        or load("art/blackcard/s4_tsukiko/figura_" .. face .. ".png") or load("art/blackcard/s4_tsukiko/figura_neutra.png")
end

-- Fotogramas de una animación (art/ui/tsukiko/anim/<nombre>_1.png, _2.png...): lista de imágenes o nil si no hay.
local animCache = {}
local function frames(name)
    local f = animCache[name]
    if f == nil then
        f = {}
        for i = 1, 24 do
            local im = load("art/ui/tsukiko/anim/" .. name .. "_" .. i .. ".png")
            if not im then break end
            f[#f + 1] = im
        end
        if #f == 0 then f = false end
        animCache[name] = f
    end
    return f or nil
end
-- Fotograma de una animación: en bucle (t en segundos) o por avance (k = 0..1, para entrar, salir y dar la carta).
local function frameAt(name, t, k)
    local f = frames(name)
    if not f then return nil end
    if k then return f[math.max(1, math.min(#f, math.floor(k * #f) + 1))] end
    return f[math.floor(t * M.FPS) % #f + 1]
end
-- Una sola pasada: nil cuando ya terminó (o si aún no ha empezado)
local function frameOnce(name, t)
    local f = frames(name)
    if not f or t < 0 then return nil end
    local i = math.floor(t * M.FPS) + 1
    if i > #f then return nil end
    return f[i]
end

local function mem(app)
    app.data.tsukiko = type(app.data.tsukiko) == "table" and app.data.tsukiko or {}
    return app.data.tsukiko
end
local function motionOn(app) return app.data.options.motion ~= false end
local function smooth(k) k = math.max(0, math.min(1, k)); return k * k * (3 - 2 * k) end

-- Imagen en 9 trozos (esquinas de c px sin estirar; bordes y centro estirados) cubriendo (x, y, w, h).
local quads = {}
-- cs: tamaño de la esquina en pantalla (por defecto, el de la imagen limitado por la caja)
local function nine(im, x, y, w, h, c, a, cs0)
    local iw, ih = im:getDimensions()
    local q = quads[im]
    if not q then
        q = {}
        local xs, ys = {0, c, iw - c, iw}, {0, c, ih - c, ih}
        for j = 1, 3 do for i = 1, 3 do
            q[#q + 1] = g.newQuad(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j], iw, ih)
        end end
        quads[im] = q
    end
    local s = math.min(1, h / (2 * c + 8), w / (2 * c + 8))   -- cajas pequeñas: esquinas más pequeñas
    local cs = math.min(cs0 or c * s, h / 2, w / 2)
    local dx, dy = {x, x + cs, x + w - cs}, {y, y + cs, y + h - cs}
    local dw, dh = {cs, w - 2 * cs, cs}, {cs, h - 2 * cs, cs}
    local sw, sh = {c, iw - 2 * c, c}, {c, ih - 2 * c, c}
    T.color({1, 1, 1}, a)
    local n = 0
    for j = 1, 3 do for i = 1, 3 do
        n = n + 1
        g.draw(im, q[n], dx[i], dy[j], 0, dw[i] / sw[i], dh[j] / sh[j])
    end end
end
-- Arte de ChatGPT (art/ui/tsukiko/): caja, placa del nombre, botones y marco de las respuestas, con los adornos solo en
-- las esquinas y el centro liso para estirarlos en 9 trozos; bordes morados tirando a negro.
M.BOX_IMG, M.BTN_IMG, M.CORNER = "art/ui/tsukiko/caja_dialogo.png", "art/ui/tsukiko/boton_respuesta.png", 150
M.BTN_HOVER = "art/ui/tsukiko/boton_respuesta_hover.png"
M.PLATE_IMG = "art/ui/tsukiko/placa_nombre.png"
M.OPTS_IMG = "art/ui/tsukiko/marco_respuestas.png"

-- Cuadro de diálogo de Tsukiko: con art/ui/tsukiko/caja_dialogo.png si existe (en 9 trozos); si no, dibujado: granate, borde
-- morado doble, espinas en las esquinas y candado de corazón arriba.
local function box(app, x, y, w, h, a)
    local im = M.BOX_IMG and load(M.BOX_IMG)
    if im then
        -- sombra suave debajo y la caja de ChatGPT en 9 trozos (esquinas con filigrana a 58 px)
        for i = 3, 1, -1 do T.rrect(x - i * 3 + 4, y - i * 3 + 8, w + i * 6, h + i * 6, 16 + i * 3, {0, 0, 0}, .10 * a) end
        nine(im, x - 6, y - 6, w + 12, h + 12, M.CORNER, a, 58)
        return
    end
    -- (sin imagen: dibujada) sombra suave
    for i = 3, 1, -1 do T.rrect(x - i * 3 + 4, y - i * 3 + 8, w + i * 6, h + i * 6, 16 + i * 3, {0, 0, 0}, .10 * a) end
    -- panel: ciruela muy oscura, casi opaca (se lee sobre cualquier cosa)
    T.rrect(x, y, w, h, 14, {.075, .025, .07}, .97 * a)
    -- degradado suave de arriba (un poco más claro) hecho con bandas
    for i = 0, 5 do T.rrect(x + 2, y + 2 + i * 6, w - 4, h * .5 - i * 6, 12, {.25, .08, .22}, .025 * a) end
    -- filo: amatista y una línea fina rosada por dentro
    g.setLineWidth(2); T.rrect(x, y, w, h, 14, {.62, .32, .86}, .95 * a, "line")
    g.setLineWidth(1); T.rrect(x + 5, y + 5, w - 10, h - 10, 10, {1, .55, .82}, .28 * a, "line")
    -- adorno: un corazón pequeño en cada esquina de abajo
    T.icon("heart", x + 16, y + h - 15, 5, {1, .4, .7}, .55 * a)
    T.icon("heart", x + w - 16, y + h - 15, 5, {1, .4, .7}, .55 * a)
end
-- Placa con su nombre, encima del borde del cuadro (a la izquierda)
local function namePlate(x, y, a)
    local name = "Tsukiko"
    local tw = T.width(name, "serif", 22)
    local w, h = tw + 44, 34
    local pim = M.PLATE_IMG and load(M.PLATE_IMG)
    if pim then
        w = tw + 64
        nine(pim, x, y, w, h + 4, 70, a, (h + 4) / 2)
        T.shadowText(name, x + 32, y + (h + 4 - T.font("serif", 22):getHeight()) / 2 - 1, "serif", 22, {1, .92, .98}, tw + 10, "left", a)
        return
    end
    local beat = 1
    T.rrect(x + 3, y + 5, w, h, 17, {0, 0, 0}, .35 * a)
    T.rrect(x, y, w, h, 17, {.36, .10, .40}, a)
    g.setLineWidth(2); T.rrect(x, y, w, h, 17, {.85, .55, 1}, .9 * a, "line"); g.setLineWidth(1)
    T.icon("heart", x + 15, y + h / 2, 5 * beat, {1, .55, .8}, a)
    T.text(name, x + 26, y + (h - T.font("serif", 22):getHeight()) / 2 - 1, "serif", 22, {1, .92, .98}, tw + 10, "left", a)
end

-- Botón de respuesta de Tsukiko (art/ui/tsukiko/boton_respuesta.png en 9 trozos, o dibujado), con hover que late.
local function answer(app, id, label, x, y, w, h, a, fn)
    local over = T.inside(x, y, w, h, app.mx or -1, app.my or -1)
    local im = over and M.BTN_HOVER and load(M.BTN_HOVER) or (M.BTN_IMG and load(M.BTN_IMG))
    local grow = over and 3 or 0
    if im then nine(im, x - grow, y - grow, w + 2 * grow, h + 2 * grow, 60, a, (h + 2 * grow) * .5)
    else
        T.rrect(x - grow + 3, y - grow + 5, w + 2 * grow, h + 2 * grow, 12, {0, 0, 0}, .3 * a)
        T.rrect(x - grow, y - grow, w + 2 * grow, h + 2 * grow, 12, over and {.30, .08, .30} or {.10, .03, .09}, .97 * a)
        g.setLineWidth(2); T.rrect(x - grow, y - grow, w + 2 * grow, h + 2 * grow, 12, over and {1, .6, .9} or {.62, .32, .86}, a, "line"); g.setLineWidth(1)
        if over then T.icon("heart", x + 18, y + h / 2, 7, {1, .32, .62}, a) end
    end
    -- en una sola línea dentro del botón (después del corazón y antes del borde): si no cabe, letra más pequeña
    local size, lw = 18, w - 34 - 28
    while size > 12 and T.width(label, "serifR", size) > lw do size = size - 1 end
    local fh = T.font("serifR", size):getHeight()
    T.shadowText(label, x + 34, y + (h - fh) / 2, "serifR", size, over and {1, 1, 1} or INK, lw, "left", a)
    T.hit(app, x, y, w, h, fn, id)
end

-- Versión de la presentación: subirla hace que se vuelva a ver una vez (con arte o diálogos nuevos)
M.INTRO_V = 3

function M.start(app)
    if app.modal then return false end
    -- presentación nueva: se le quita la carta (y sus foils, y del mazo) justo ahora, para que te la vuelva a dar ella
    if mem(app).reset ~= M.INTRO_V then
        mem(app).reset = M.INTRO_V
        local d = app.data
        if d.collection then d.collection[M.CARD] = nil end
        if type(d.foils) == "table" then d.foils[M.CARD] = nil end
        if type(d.foilStyles) == "table" then d.foilStyles[M.CARD] = nil end
        if type(d.foilShow) == "table" then d.foilShow[M.CARD] = nil end
        if type(d.mazo) == "table" then
            local keep = {}
            for _, id in ipairs(d.mazo) do if id ~= M.CARD then keep[#keep + 1] = id end end
            d.mazo = keep
        end
        pcall(function() app:save() end)
    end

    local st = {i = 1, tt = app.t, t0 = app.t}
    local m = {tsukiko = true}
    local function close()
        mem(app).intro = M.INTRO_V
        local col = app.data.collection
        if col and (col[M.CARD] or 0) == 0 then col[M.CARD] = 1 end
        pcall(function() app:save() end)
        if app.modal == m then app.modal = nil end
    end
    local function give()
        local col = app.data.collection or {}
        app.data.collection = col
        if (col[M.CARD] or 0) == 0 then col[M.CARD] = 1 end
        mem(app).intro = M.INTRO_V
        pcall(function() app:save() end)
        st.gift = app.t
        app:play("rare", .9); app:play("chord", .85); app:play("tsukiko_risa_dulce")
    end
    local function advance()
        local L = st.reply or M.LINES[st.i]
        local n = math.floor((app.t - st.tt) * 40)
        local len = utf8 and utf8.len(L.t) or #L.t
        if n < len then st.tt = app.t - 99; return end         -- primer clic: termina de escribir
        if L.o and not st.reply then return end                 -- tiene que elegir una respuesta
        st.reply = nil
        if st.i == 4 and not st.gave then st.gave = true; give(); return end
        if st.i >= #M.LINES then st.leave = app.t; return end
        st.i = st.i + 1
        st.tt = app.t
        app:play("tap", .8)
        if M.LINES[st.i].milo then app.miloScared = app.t; app:play("thud", .7) end
    end
    m.close = close
    m.draw = function()
        local now = app.t
        local motion = motionOn(app)
        -- entrada (0,6 s) y salida (0,5 s) por la esquina de abajo a la derecha
        local kin = smooth((now - st.t0) / .6)
        local kout = st.leave and smooth((now - st.leave) / .5) or 0
        if st.leave and kout >= 1 then close(); return end
        local k = kin * (1 - kout)
        local L = st.reply or M.LINES[st.i]
        -- velo suave para que se lea (sin tapar del todo el menú: Milo tiene que verse en el título)
        T.fill({.04, 0, .03}, .5 * k)   -- (más oscuro detrás: el cuadro se lee mejor)
        -- retrato asomando por la esquina, con respiración
        local face = L.face
        -- animación que toca: entrar / salir por la esquina > dar la carta > hablando > la de la frase > respirar;
        -- de vez en cuando parpadea. Sin fotogramas, su retrato fijo de esa expresión.
        local im
        local typing0 = (now - st.tt) * 40 < (utf8 and utf8.len(L.t) or #L.t)
        if kin < 1 then im = frameAt("entra", now, kin)
        elseif st.leave then im = frameAt("sale", now, kout) or frameOnce("despide", now - st.leave)
        elseif st.gift then im = frameAt("carta", now, math.min(1, (now - st.gift) / .8)) end
        -- (sin animación de boca al hablar: quedaba rara; mientras escribe se queda con su expresión y respira)
        if typing0 then im = nil end
        if not im and motion and (now * 1.3) % 4 < .2 then im = frameAt("parpadea", now, ((now * 1.3) % 4) / .2) end
        -- su animación de la frase, UNA vez, al terminar de escribirla; luego quieta con su expresión
        if not im and not typing0 and motion and L.anim then
            local typedEnd = st.tt + (utf8.len(L.t) or #L.t) / 40
            im = frameOnce(L.anim, now - typedEnd)
        end
        im = im or portrait(face)
        local px, py = T.X1 - 40 + (1 - k) * 420, T.Y1 + 10
        local breath = motion and (1 + .012 * math.sin(now * 2)) or 1
        if im then
            local iw, ih = im:getDimensions()
            local sc = 440 / ih
            g.push(); g.translate(px, py); g.scale(1, breath)
            T.color({1, 1, 1}, k)
            g.draw(im, -iw * sc, -ih * sc, 0, sc, sc)
            g.pop()
        else
            local V = require("ui.cardview")
            V.card(M.CARD, false, px - 140, py - 210, 230, {alpha = k, rot = -.12, face = face, eager = true, shadow = true})
        end
        -- mirada asesina a Milo: línea morada temblorosa del retrato al título y una marca de enfado
        if L.milo and motion then
            local mx, my = T.W / 2 + 120, 80
            local hx, hy, hw, hh = require("ui.milochat").hitRect(require("ui.sello").menuLogo)
            if hx then mx, my = hx + hw / 2, hy + hh * .3 end
            local sx, sy = px - 200, py - 330
            local a = k * (.35 + .25 * math.sin(now * 14))
            g.setLineWidth(3); T.color({.85, .2, .5}, a)
            local seg, pts = 10, {}
            for j = 0, seg do
                local f2 = j / seg
                pts[#pts + 1] = sx + (mx - sx) * f2 + math.sin(now * 30 + j) * 3
                pts[#pts + 1] = sy + (my - sy) * f2 + math.cos(now * 27 + j) * 3
            end
            g.line(pts); g.setLineWidth(1)
            T.text("!!", mx - 30, my - 40 + math.sin(now * 12) * 2, "display", 26, {1, .3, .4}, 60, "center", k)
        end
        -- regalo: su carta en el centro
        if st.gift then
            local e = smooth((now - st.gift) / .6)
            T.glow(T.W / 2, T.H / 2 - 30, 280 * e + 40, M.COL, .35 * e)
            local V = require("ui.cardview")
            V.card(M.CARD, false, T.W / 2, T.H / 2 - 50 + (1 - e) * 60, 230 * (.6 + .4 * e), {alpha = e, face = "enamorada", eager = true, shadow = true})
            T.text("¡Tsukiko te da su carta!", 0, T.H / 2 + 125, "serif", 30, M.COL, T.W, "center", e)
            if e >= 1 then
                local VW = require("ui.ventana")
                VW.button(app, "tsu_gift_ok", "Guardar en el álbum", T.W / 2 - 130, T.H / 2 + 172, 260, 46, function()
                    st.gift = nil
                    if app.notify then app:notify("Nueva carta en tu álbum: Tsukiko", M.COL) end
                    st.i = st.i + 1; st.tt = app.t
                end)
            end
            return
        end
        -- cuadro de diálogo (a la izquierda del retrato) con su letra
        -- zona del texto: fuera de las filigranas de las esquinas (58 px) por los lados, y con aire arriba y abajo
        local bw, pad, padY = 640, 62, 34
        local nl, lh = T.lines(L.t, "serifR", 20, bw - 2 * pad)
        local bh = padY + nl * lh + 16 + 30 + 18               -- texto + aire + fila de «clic para seguir» + margen de abajo
        bh = math.max(bh, 2 * 58 + 20)                         -- nunca más baja que sus dos esquinas
        local bx = math.min(T.X0 + 70, px - 360 - bw) - (1 - k) * 60
        bx = math.max(T.X0 + 20, bx)
        local by = T.Y1 - bh - 44
        -- cada frase nueva: la caja da un saltito (y entra desde abajo la primera vez)
        local popK = smooth((now - st.tt) / .22)
        local bsc = 1 + .035 * math.sin(popK * math.pi)
        g.push(); g.translate(bx + bw / 2, by + bh / 2); g.scale(bsc, bsc); g.translate(-bx - bw / 2, -by - bh / 2)
        box(app, bx, by, bw, bh, k)
        namePlate(bx + 22, by - 18, k)
        local LT = require("idioma").tr(L.t)   -- traducida entera antes de recortarla
        local n = math.floor((now - st.tt) * 40)
        local shown = LT
        local len = utf8 and utf8.len(LT) or #LT
        local typing = utf8 and n < len
        if typing then shown = LT:sub(1, (utf8.offset(LT, n + 1) or (#LT + 1)) - 1) end
        -- el mismo «tic» de escribir que Milo y el tutorial, pero más grave (su voz)
        if st.lastN == nil or st.lastTT ~= st.tt then st.lastN, st.lastTT = 0, st.tt end
        if typing and n > st.lastN then
            local i = utf8.offset(LT, n) or n
            if LT:sub(i, i) ~= " " and n % 2 == 0 then app:play("hover", .55 + (n * 37 % 7) / 28) end
            st.lastN = n
        end
        -- con relieve: sombra oscura detrás de las letras para que se lea sobre cualquier fondo
        do
            local tx, ty, tw = bx + pad, by + padY, bw - 2 * pad
            T.text(shown, tx + 2, ty + 3, "serifR", 20, {0, 0, 0}, tw, "left", .55 * k)            -- sombra
            for _, o in ipairs({{-1, 0}, {1, 0}, {0, -1}, {0, 1}, {-1, -1}, {1, 1}, {1, -1}, {-1, 1}}) do   -- contorno
                T.text(shown, tx + o[1], ty + o[2], "serifR", 20, {.06, .01, .06}, tw, "left", .9 * k)
            end
            T.text(shown, tx, ty, "serifR", 20, {1, .95, .98}, tw, "left", k)
        end
        g.pop()
        local choosing = L.o and not st.reply and not typing and kin >= 1
        if choosing then
            -- respuestas: botones encima del cuadro, entrando uno detrás de otro
            local bh2, gap = 44, 10
            local oy = by - (#L.o * (bh2 + gap)) - 34
            local mim = M.OPTS_IMG and load(M.OPTS_IMG)
            if mim then
                local e0 = smooth((now - st.tt - (utf8.len(L.t) or #L.t) / 40) / .25)
                nine(mim, bx + 20, oy - 12, bw - 40, #L.o * (bh2 + gap) + 14, 110, k * e0, 40)
            end
            for i, o in ipairs(L.o) do
                local e = smooth((now - st.tt - (utf8 and utf8.len(L.t) or #L.t) / 40 - i * .08) / .25)
                answer(app, "tsu_opt" .. i, o[1], bx + 40 + (1 - e) * 30, oy + (i - 1) * (bh2 + gap), bw - 80, bh2, k * e, function()
                    st.reply = o.r; st.tt = app.t
                    app:play("tap", .8)
                    if o.r.milo then app.miloScared = app.t; app:play("thud", .7) end
                end)
            end
        end
        if not typing and kin >= 1 and not choosing then
            T.shadowText("clic para seguir", bx + bw - pad - 176, by + bh - 18 - 26, "serifR", 15, {.95, .7, 1}, 176, "right", (.6 + .4 * math.sin(now * 5)) * k)
        end
        if kin >= 1 and not st.leave and not choosing then T.hit(app, T.X0, T.Y0, T.X1 - T.X0, T.Y1 - T.Y0, advance, "tsu_next") end
    end
    app.modal = m
    app:play("whoosh", .7)
    app:play("tsukiko_susurro")
    return true
end

-- Desde el menú: una sola vez, en el juego normal, cuando el menú está tranquilo (ya pasó la presentación de Milo, sin
-- ventanas ni guía) y tras un segundo y medio de menú.
local idleSince
function M.maybeStart(app)
    if app.mode == "online" or not app.data then return end
    if mem(app).intro == M.INTRO_V then
        -- ya te la dio: si por lo que sea no está en tu álbum (se cerró la charla a medias, partida guardada vieja...), vuelve
        local col = app.data.collection
        if col and (col[M.CARD] or 0) == 0 then col[M.CARD] = 1; pcall(function() app:save() end) end
        return
    end
    local o = app.data.options or {}
    -- espera a que Milo acabe su presentación y sus tutoriales (también los que estén en cola)
    if not o.milo_intro or app.modal or app.guide or app.guidePending or app.trans then idleSince = nil; return end
    idleSince = idleSince or app.t
    if app.t - idleSince > 1.5 then idleSince = nil; M.start(app) end
end

return M
