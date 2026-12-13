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

local function mem(app)
    app.data.tsukiko = type(app.data.tsukiko) == "table" and app.data.tsukiko or {}
    return app.data.tsukiko
end
local function motionOn(app) return app.data.options.motion ~= false end
local function smooth(k) k = math.max(0, math.min(1, k)); return k * k * (3 - 2 * k) end

-- Imagen en 9 trozos (esquinas de c px sin estirar; bordes y centro estirados) cubriendo (x, y, w, h).
local quads = {}
local function nine(im, x, y, w, h, c, a)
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
    local cs = c * s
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
M.BOX_IMG, M.BTN_IMG, M.CORNER = "art/ui/tsukiko/caja_dialogo.png", "art/ui/tsukiko/boton_respuesta.png", 96

-- Cuadro de diálogo de Tsukiko: con art/ui/tsukiko/caja_dialogo.png si existe (en 9 trozos); si no, dibujado: granate, borde
-- morado doble, espinas en las esquinas y candado de corazón arriba.
local function box(app, x, y, w, h, a)
    local im = load(M.BOX_IMG)
    if im then nine(im, x - 14, y - 14, w + 28, h + 28, M.CORNER, a); return end
    T.rrect(x + 5, y + 7, w, h, 6, {0, 0, 0}, .45 * a)
    T.rrect(x, y, w, h, 6, BOX, .96 * a)
    -- corazones muy suaves de fondo (art/patrones/corazones.png, patrón de Kenney que se repite), bajando despacio
    local pat = load("art/patrones/corazones.png")
    if pat then
        if not M.patQ then pcall(function() pat:setWrap("repeat", "repeat") end); M.patQ = g.newQuad(0, 0, 1, 1, pat:getDimensions()) end
        local sc = .35
        local off = motionOn(app) and (app.t * 12) % (pat:getHeight() * sc) or 0
        M.patQ:setViewport(0, -off / sc, (w - 16) / sc, (h - 16) / sc, pat:getDimensions())
        local mode = g.getBlendMode()
        g.setBlendMode("add")
        T.color({1, .35, .65}, .07 * a)
        g.draw(pat, M.patQ, x + 8, y + 8, 0, sc, sc)
        g.setBlendMode(mode)
    end
    g.setLineWidth(3); T.rrect(x, y, w, h, 6, EDGE, a, "line")
    g.setLineWidth(1); T.rrect(x + 6, y + 6, w - 12, h - 12, 4, {.95, .45, .70}, .55 * a, "line")
    -- espinas en las cuatro esquinas
    T.color(EDGE, a)
    for _, c in ipairs({{x, y, 1, 1}, {x + w, y, -1, 1}, {x, y + h, 1, -1}, {x + w, y + h, -1, -1}}) do
        local cx, cy, sx, sy = c[1], c[2], c[3], c[4]
        for i = 0, 2 do
            local ox = sx * (10 + i * 12)
            g.polygon("fill", cx + ox - sx * 4, cy, cx + ox + sx * 4, cy, cx + ox, cy - sy * 9)
            local oy = sy * (10 + i * 12)
            g.polygon("fill", cx, cy + oy - sy * 4, cx, cy + oy + sy * 4, cx - sx * 9, cy + oy)
        end
    end
    -- candado de corazón en el centro de arriba (latiendo)
    local beat = motionOn(app) and (1 + .12 * math.max(0, math.sin(app.t * 5)) ^ 4) or 1
    local hx, hy = x + w / 2, y
    T.color({.10, .02, .06}, a); g.rectangle("fill", hx - 9, hy - 4, 18, 14, 3, 3)
    g.setLineWidth(3); T.color(EDGE, a); g.arc("line", "open", hx, hy - 4, 7, math.pi, 2 * math.pi); g.setLineWidth(1)
    T.icon("heart", hx, hy + 3, 9 * beat, {1, .32, .62}, a)
end

-- Botón de respuesta de Tsukiko (art/ui/tsukiko/boton_respuesta.png en 9 trozos, o dibujado), con hover que late.
local function answer(app, id, label, x, y, w, h, a, fn)
    local over = T.inside(x, y, w, h, app.mx or -1, app.my or -1)
    local im = load(M.BTN_IMG)
    local grow = over and 3 or 0
    if im then nine(im, x - grow, y - grow, w + 2 * grow, h + 2 * grow, 40, a)
    else
        T.rrect(x - grow, y - grow, w + 2 * grow, h + 2 * grow, 6, over and {.30, .06, .18} or BOX, .95 * a)
        g.setLineWidth(2); T.rrect(x - grow, y - grow, w + 2 * grow, h + 2 * grow, 6, over and {1, .45, .75} or EDGE, a, "line"); g.setLineWidth(1)
        if over then T.icon("heart", x + 18, y + h / 2, 7, {1, .32, .62}, a) end
    end
    T.text(label, x + 34, y + h / 2 - 11, "serifR", 18, over and {1, 1, 1} or INK, w - 48, "left", a)
    T.hit(app, x, y, w, h, fn, id)
end

-- Versión de la presentación: subirla hace que se vuelva a ver una vez (con arte o diálogos nuevos)
M.INTRO_V = 3

function M.start(app)
    if app.modal then return false end
    local st = {i = 1, tt = app.t, t0 = app.t}
    local m = {tsukiko = true}
    local function close()
        mem(app).intro = M.INTRO_V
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
        T.fill({.05, 0, .04}, .35 * k)
        -- retrato asomando por la esquina, con respiración
        local face = L.face
        -- animación que toca: entrar / salir por la esquina > dar la carta > hablando > la de la frase > respirar;
        -- de vez en cuando parpadea. Sin fotogramas, su retrato fijo de esa expresión.
        local im
        local typing0 = (now - st.tt) * 40 < (utf8 and utf8.len(L.t) or #L.t)
        if kin < 1 then im = frameAt("entra", now, kin)
        elseif st.leave then im = frameAt("sale", now, kout) or frameAt("despide", now - st.leave)
        elseif st.gift then im = frameAt("carta", now, math.min(1, (now - st.gift) / .8)) end
        if not im and typing0 and motion then im = frameAt(L.anim .. "_habla", now - st.tt) or frameAt("habla", now - st.tt) end
        if not im and motion and (now * 1.3) % 4 < .2 then im = frameAt("parpadea", now, ((now * 1.3) % 4) / .2) end
        if not im then im = (motion and frameAt(L.anim or "respira", now - st.tt)) or (motion and frameAt("respira", now)) or nil end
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
        local bw, pad = 520, 24
        local nl, lh = T.lines(L.t, "serifR", 19, bw - 2 * pad)
        local bh = 2 * pad + 28 + nl * lh
        local bx = math.max(T.X0 + 20, px - 300 - bw) - (1 - k) * 60
        local by = T.Y1 - bh - 40
        -- cada frase nueva: la caja da un saltito (y entra desde abajo la primera vez)
        local popK = smooth((now - st.tt) / .22)
        local bsc = 1 + .035 * math.sin(popK * math.pi)
        g.push(); g.translate(bx + bw / 2, by + bh / 2); g.scale(bsc, bsc); g.translate(-bx - bw / 2, -by - bh / 2)
        box(app, bx, by, bw, bh, k)
        -- piquito hacia ella
        T.color(BOX, .96 * k)
        g.polygon("fill", bx + bw - 2, by + bh * .55 - 12, bx + bw + 26, by + bh * .55 + 4, bx + bw - 2, by + bh * .55 + 12)
        T.text("Tsukiko", bx + pad, by + pad - 6, "serif", 20, M.COL, 300, "left", k)
        local n = math.floor((now - st.tt) * 40)
        local shown = L.t
        local len = utf8 and utf8.len(L.t) or #L.t
        local typing = utf8 and n < len
        if typing then shown = L.t:sub(1, (utf8.offset(L.t, n + 1) or (#L.t + 1)) - 1) end
        -- el mismo «tic» de escribir que Milo y el tutorial, pero más grave (su voz)
        if st.lastN == nil or st.lastTT ~= st.tt then st.lastN, st.lastTT = 0, st.tt end
        if typing and n > st.lastN then
            local i = utf8.offset(L.t, n) or n
            if L.t:sub(i, i) ~= " " and n % 2 == 0 then app:play("hover", .55 + (n * 37 % 7) / 28) end
            st.lastN = n
        end
        T.text(shown, bx + pad, by + pad + 22, "serifR", 19, INK, bw - 2 * pad, "left", k)
        g.pop()
        local choosing = L.o and not st.reply and not typing and kin >= 1
        if choosing then
            -- respuestas: botones encima del cuadro, entrando uno detrás de otro
            local bh2, gap = 40, 8
            local oy = by - (#L.o * (bh2 + gap)) - 10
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
            T.text("clic para seguir", bx + bw - 190, by + bh - 26, "serifR", 14, {.85, .6, .9}, 170, "right", (.6 + .4 * math.sin(now * 5)) * k)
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
    if mem(app).intro == M.INTRO_V then return end   -- (al subir M.INTRO_V vuelve a salir una vez)
    -- presentación nueva: se le quita la carta (y sus foils, y del mazo) para que te la vuelva a dar ella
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
    local o = app.data.options or {}
    if not o.milo_intro or app.modal or app.guide or app.trans then idleSince = nil; return end
    idleSince = idleSince or app.t
    if app.t - idleSince > 1.5 then idleSince = nil; M.start(app) end
end

return M
