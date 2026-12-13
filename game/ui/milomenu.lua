-- Milo en el menú principal, SEPARADO del logo: el logo y Milo son dos imágenes distintas.
--   art/ui/logo_vesperial_solo.png   el logo sin Milo (mismo encuadre que logo_vesperial.png)
--   art/ui/milo/sentado_<estado>.png Milo sentado (fondo transparente, de cuerpo entero, mirando al frente), uno por expresión:
--       neutra (obligatoria), habla (boca abierta), sonrojada (al pasar el ratón), asustada (cuando Tsukiko le mira mal),
--       feliz, guino. Si falta una, se usa la neutra.
-- Si faltan el logo sin Milo o sentado_neutra.png, todo sigue como antes (Milo pintado dentro del logo).
--   M.available()                 ¿están las imágenes?
--   M.draw(app, ml, k)            pinta a Milo sobre la R (ml = Z.menuLogo; k = 0..1 de aparición); devuelve x, y, w, h
--   M.rect                        último rectángulo de Milo (para pulsarle y para el piquito del bocadillo)
--   M.mouth()                     punto de su boca (x, y)
local T = require("ui.theme")
local g = love.graphics

local M = {}
M.DIR = "art/ui/milo/"
M.SOLO = "art/ui/logo_vesperial_solo.png"
-- dónde se sienta (fracción del logo: x = centro de Milo, y = donde apoya el culete) y su alto (fracción del alto del logo)
M.SEAT = {x = .69, y = .62, h = .62}

local imgs = {}
local function img(name)
    local p = M.DIR .. "sentado_" .. name .. ".png"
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

function M.available()
    return love.filesystem.getInfo(M.SOLO) ~= nil and love.filesystem.getInfo(M.DIR .. "sentado_neutra.png") ~= nil
end

local hoverK, lastT = 0, nil
local function motionOn(app) return not (app.data and app.data.options) or app.data.options.motion ~= false end

-- ¿Está hablando ahora (el bocadillo de ui/milochat.lua escribiendo)?
local function talking(app)
    local m = app.modal
    return m ~= nil and m.milochat == true and m.typing == true
end

function M.draw(app, ml, k)
    M.rect = nil
    if not ml then return end
    k = k or 1
    local motion = motionOn(app)
    local t = app.t
    local dt = lastT and math.max(0, math.min(.1, t - lastT)) or 0
    lastT = t
    local base = img("neutra")
    if not base then return end
    -- mientras charla contigo, Milo ha salido del logo (ui/milochat.lua): su sitio en la R se queda vacío
    if app.modal and app.modal.milochat then
        local lw0, lh0 = ml.w * ml.s, ml.h * ml.s
        local iw0, ih0 = base:getDimensions()
        local h0 = lh0 * M.SEAT.h
        local px0, py0 = ml.cx - lw0 / 2 + lw0 * M.SEAT.x, ml.cy - lh0 / 2 + lh0 * M.SEAT.y
        M.rect = {px0 - iw0 * h0 / ih0 / 2, py0 - h0, iw0 * h0 / ih0, h0}
        return
    end
    local lw, lh = ml.w * ml.s, ml.h * ml.s
    local lx, ly = ml.cx - lw / 2, ml.cy - lh / 2
    local iw, ih = base:getDimensions()
    local hgt = lh * M.SEAT.h
    local sc = hgt / ih
    local w = iw * sc
    local px, py = lx + lw * M.SEAT.x, ly + lh * M.SEAT.y     -- punto de apoyo (abajo, centro)
    -- si te llevas el logo (ui/grab.lua), su asiento se va con él: Milo sale volando detrás, asustado y agitándose,
    -- hasta que lo alcanza y se vuelve a sentar
    local gx, gy, gr = ml.gx or 0, ml.gy or 0, ml.gr or 0
    if gx ~= 0 or gy ~= 0 or gr ~= 0 then
        -- el asiento gira con el logo alrededor de su centro
        local cx, cy = ml.cx, ml.cy
        local rx, ry = px - cx, py - cy
        px = cx + rx * math.cos(gr) - ry * math.sin(gr) + gx
        py = cy + rx * math.sin(gr) + ry * math.cos(gr) + gy
    end
    local ch = M.chase
    if not ch or not motion then ch = {x = px, y = py, vx = 0, vy = 0, fly = 0}; M.chase = ch end
    do
        -- muelle con retraso: va detrás del asiento, con algo de inercia
        local ax, ay = (px - ch.x) * 38 - ch.vx * 7.5, (py - ch.y) * 38 - ch.vy * 7.5
        ch.vx, ch.vy = ch.vx + ax * dt, ch.vy + ay * dt
        ch.x, ch.y = ch.x + ch.vx * dt, ch.y + ch.vy * dt
        local far = math.sqrt((px - ch.x) ^ 2 + (py - ch.y) ^ 2) + math.sqrt(ch.vx ^ 2 + ch.vy ^ 2) * .08
        ch.fly = ch.fly + (((far > 14) and 1 or 0) - ch.fly) * math.min(1, dt * (far > 14 and 10 or 3))
        if ch.fly > .5 and not ch.flying then ch.flying = true; app:play("swoosh", 1.3) end
        if ch.fly < .1 and ch.flying then ch.flying = nil; ch.landed = t end
    end
    local flyK = ch.fly
    px, py = ch.x, ch.y - flyK * 8 * math.abs(math.sin(t * 14))   -- aletea al volar
    -- a Milo solo también se le puede coger (ui/grab.lua, id «milo_chat»): se pone nerviosísimo, patalea y suda
    local Gb = require("ui.grab")
    local mgx, mgy, mgr = Gb.offset(app, "milo_chat", 0, 0, 0, 0, false)
    local heldMe = Gb.grabbing("milo_chat")
    if heldMe and not M.wasHeld then app:play(math.random() < .5 and "milo_quejido" or "milo_risita", 1.15) end
    if not heldMe and M.wasHeld then M.dropT = t end
    M.wasHeld = heldMe
    M.heldK = (M.heldK or 0) + (((heldMe or math.abs(mgx) + math.abs(mgy) > 6) and 1 or 0) - (M.heldK or 0)) * math.min(1, dt * 10)
    px, py = px + mgx, py + mgy
    local x0, y0 = px - w / 2, py - hgt
    local over = not app.modal and T.inside(x0, y0, w, hgt, app.mx or -1, app.my or -1)
    hoverK = hoverK + ((over and 1 or 0) - hoverK) * math.min(1, dt * 8)
    -- expresión: asustado (Tsukiko le mira mal) > hablando > sonrojado (ratón encima) > neutra
    local scared = (app.miloScared and t - app.miloScared < 2.2) or (M.chase and M.chase.fly > .3) or (M.heldK or 0) > .3
    local face = "neutra"
    if scared then face = "asustada"
    elseif talking(app) and motion and math.floor(t * 9) % 2 == 0 then face = "habla"
    elseif hoverK > .5 then face = "sonrojada" end
    local im = img(face) or base
    -- respiración y balanceo; un saltito y temblor si se asusta; aparece cayendo un poco
    local breath = motion and (1 + .014 * math.sin(t * 2.1)) or 1
    local sway = motion and math.sin(t * .9) * .025 or 0
    local shake = (scared and motion and app.miloScared) and math.sin(t * 60) * 2.5 * math.max(0, 1 - (t - app.miloScared) / 1.2) or 0
    -- volando: se inclina hacia donde va, agita brazos (se balancea rápido) y patalea; al aterrizar, un botecito
    if M.chase and motion then
        sway = sway + M.chase.fly * (math.max(-.5, math.min(.5, M.chase.vx * .0025)) + math.sin(t * 22) * .12) + (gr or 0)
        if M.chase.landed and t - M.chase.landed < .35 then breath = breath * (1 - .08 * math.sin((t - M.chase.landed) / .35 * math.pi)) end
    end
    -- cogido: tiembla, patalea (balanceo rápido) y se estira un poco colgando; al soltarlo, rebote
    local hk = M.heldK or 0
    if hk > .01 and motion then
        shake = shake + math.sin(t * 55) * 2.2 * hk
        sway = sway + (math.sin(t * 17) * .16 + (mgr or 0)) * hk
        breath = breath * (1 + .05 * hk)
    end
    if M.dropT and t - M.dropT < .4 and motion then breath = breath * (1 - .1 * math.sin((t - M.dropT) / .4 * math.pi)) end
    local hop = (over and motion) and -3 * math.abs(math.sin(t * 6)) or 0
    local drop = (1 - k) * -30
    g.push()
    g.translate(px + shake, py + hop + drop)
    g.rotate(sway)
    g.scale(1, breath)
    T.color({1, 1, 1}, k)
    g.draw(im, -w / 2, -hgt, 0, sc, sc)
    -- sonrojo extra al pasar el ratón: un brillo rosa suave encima (también si aún no hay imagen «sonrojada»)
    if hoverK > .02 then
        local mode = g.getBlendMode()
        g.setBlendMode("add")
        T.color({1, .45, .7}, .10 * hoverK * k)
        g.draw(im, -w / 2, -hgt, 0, sc, sc)
        g.setBlendMode(mode)
    end
    g.pop()
    -- gotas de sudor mientras lo tienes cogido
    if hk > .05 and motion then
        for i = 1, 3 do
            local ph = (t * 1.6 + i / 3) % 1
            local sx2 = px + (i == 2 and -1 or 1) * w * (.22 + .06 * i) + (i == 2 and -1 or 1) * ph * 18
            local sy2 = y0 + hgt * .18 + ph * ph * 40
            T.color({.55, .8, 1}, hk * k * (1 - ph) * .9)
            g.circle("fill", sx2, sy2, 3.2)
            g.polygon("fill", sx2 - 2.6, sy2 - 1, sx2 + 2.6, sy2 - 1, sx2, sy2 - 7)
        end
    end
    -- corazoncitos que suben al pasar el ratón
    if hoverK > .05 and motion then
        for i = 1, 4 do
            local ph = (t * .6 + i / 4) % 1
            local hx = px + (i % 2 == 0 and 1 or -1) * w * (.18 + .08 * (i % 3)) + math.sin(t * 2 + i) * 4
            local hy = y0 + hgt * .25 - ph * 50
            T.icon("heart", hx, hy, 5 + i % 2 * 2, {1, .5, .75}, hoverK * k * math.min(1, ph * 4) * (1 - ph))
        end
    end
    M.rect = {x0, y0, w, hgt}
    M.mouthX, M.mouthY = px + w * .02, y0 + hgt * .24
    return x0, y0, w, hgt
end

function M.mouth() return M.mouthX, M.mouthY end

return M
