-- Efectos: partículas, números flotantes, proyectiles, estandartes y temblor.
local utf8 = require("utf8")   -- (en LÖVE no viene cargado: sin esto el texto salía de golpe)
local T = require("ui.theme")
local g = love.graphics
local X = {}

function X.new(app)
    return {app=app, parts={}, floats={}, bolts={}, banners={}, rings={}, sprs={}, shake=0, flash=0, flashColor={1,1,1}}
end

local function rnd(a, b) return a + love.math.random() * (b - a) end

function X.burst(fx, x, y, color, n, speed, life, size)
    if not fx.app.data.options.particles then n = math.floor(n / 3) end
    for _ = 1, n do
        local an = rnd(0, math.pi * 2)
        local sp = rnd(.25, 1) * (speed or 180)
        fx.parts[#fx.parts+1] = {x=x, y=y, vx=math.cos(an) * sp, vy=math.sin(an) * sp - 40,
            life=rnd(.6, 1) * (life or .7), t=0, size=rnd(.6, 1.2) * (size or 5), c=color, drag=2.2, grav=120}
    end
end

function X.embers(fx, x, y, w, h, color, n)
    if not fx.app.data.options.particles then return end
    for _ = 1, n do
        fx.parts[#fx.parts+1] = {x=x + rnd(0, w), y=y + rnd(0, h), vx=rnd(-20, 20), vy=rnd(-90, -30),
            life=rnd(.6, 1.3), t=0, size=rnd(2, 5), c=color, drag=.5, grav=-20}
    end
end

-- Partículas que convergen hacia un punto (carga de energía).
function X.inward(fx, cx, cy, r, color, n)
    if not fx.app.data.options.particles then return end
    for _ = 1, n do
        local an = rnd(0, math.pi * 2)
        local d = r * rnd(.7, 1.2)
        local life = rnd(.35, .6)
        fx.parts[#fx.parts+1] = {x=cx + math.cos(an) * d, y=cy + math.sin(an) * d,
            vx=-math.cos(an) * d / life, vy=-math.sin(an) * d / life, life=life, t=0, size=rnd(3, 6), c=color, drag=0, grav=0}
    end
end

-- ===== Partículas con imagen (art/particulas, de Kenney, CC0) =====
-- Blancas: se tiñen con el color que se pida. Las de luz (destellos, fuego, tajos) se suman; el humo se pinta normal.
-- Animaciones por fotogramas en art/particulas/anim/<nombre>_1.png...: explosion, humo_negro, humo_blanco, fogonazo, nube_veneno.
-- Con «partículas» apagado salen muy pocas; con «movimiento» apagado, ninguna.
local sprImgs, animSets = {}, {}
local function loadImg(p)
    if not love.filesystem.getInfo(p) then return false end
    local ok, i = pcall(g.newImage, p, {mipmaps = true})
    if not ok or not i then ok, i = pcall(g.newImage, p) end
    if not (ok and i) then return false end
    pcall(function() i:setFilter("linear", "linear"); i:setMipmapFilter("linear", 0) end)
    return i
end
function X.sprImg(name)
    local im = sprImgs[name]
    if im == nil then im = loadImg("art/particulas/" .. name .. ".png"); sprImgs[name] = im end
    return im or nil
end
local function animOf(name)
    local f = animSets[name]
    if f == nil then
        f = {}
        for i = 1, 30 do
            local im = loadImg("art/particulas/anim/" .. name .. "_" .. i .. ".png")
            if not im then break end
            f[#f + 1] = im
        end
        if #f == 0 then f = false end
        animSets[name] = f
    end
    return f or nil
end
local function sprOK(fx, keep)
    local o = fx.app.data.options
    if o.motion == false then return false end
    if o.particles == false and not keep then return love.math.random() < .25 end
    return true
end
-- Una partícula con imagen. o: size (px), size1 (tamaño final), c (color), a (opacidad), life, vx, vy, rot, spin, drag,
-- grav, add (true = se suma: luz), keep (sale aunque las partículas estén apagadas).
function X.sprite(fx, name, x, y, o)
    o = o or {}
    if not fx.sprs or not sprOK(fx, o.keep) then return end
    local im = X.sprImg(name)
    if not im then return end
    fx.sprs[#fx.sprs + 1] = {img = im, x = x, y = y, vx = o.vx or 0, vy = o.vy or 0, rot = o.rot or 0, spin = o.spin or 0,
        s0 = o.size or 64, s1 = o.size1 or o.size or 64, c = o.c or {1, 1, 1}, a = o.a or 1, life = o.life or .5, t = 0,
        drag = o.drag or 0, grav = o.grav or 0, add = o.add ~= false, fin = o.fadeIn or .08}
end
-- Animación por fotogramas (dura life segundos repartidos entre sus fotogramas).
function X.anim(fx, name, x, y, o)
    o = o or {}
    if not fx.sprs or not sprOK(fx, o.keep) then return end
    local fr = animOf(name)
    if not fr then return end
    fx.sprs[#fx.sprs + 1] = {frames = fr, x = x, y = y, vx = o.vx or 0, vy = o.vy or 0, rot = o.rot or 0, spin = o.spin or 0,
        s0 = o.size or 160, s1 = o.size1 or o.size or 160, c = o.c or {1, 1, 1}, a = o.a or 1, life = o.life or .6, t = 0,
        drag = 0, grav = o.grav or 0, add = o.add == true, fin = 0}
end
local function pick(list) return list[love.math.random(#list)] end
-- Atajos para el combate y las cartas
function X.slash(fx, x, y, c, big)           -- tajo de un golpe (y fogonazo; explosión si es grande)
    local r = rnd(-.6, .6)
    X.sprite(fx, pick({"slash_01", "slash_02", "slash_03", "slash_04", "scratch_01"}), x, y, {size = big and 190 or 130, size1 = big and 230 or 160,
        c = c or {1, .85, .7}, life = .28, rot = r, add = true, keep = true})
    X.anim(fx, "fogonazo", x, y, {size = big and 170 or 110, life = .3, add = true, keep = true})
    if big then X.anim(fx, "explosion", x, y, {size = 220, size1 = 260, life = .55, keep = true}) end
end
function X.smoke(fx, x, y, n, c, size)       -- bocanadas de humo que suben
    for _ = 1, n or 4 do
        X.sprite(fx, pick({"smoke_01", "smoke_02", "smoke_04", "smoke_07", "smoke_08"}), x + rnd(-20, 20), y + rnd(-14, 14),
            {size = (size or 70) * rnd(.7, 1.1), size1 = (size or 70) * rnd(1.4, 2), c = c or {.6, .58, .65}, a = .55, life = rnd(.8, 1.4),
            vx = rnd(-15, 15), vy = rnd(-60, -25), spin = rnd(-.8, .8), rot = rnd(0, 6.28), add = false, fadeIn = .15})
    end
end
function X.flames(fx, x, y, w, h, n, c)       -- llamas sueltas que suben de una zona
    for _ = 1, n or 4 do
        X.sprite(fx, pick({"flame_01", "flame_02", "flame_03", "flame_04", "flame_05", "flame_06", "fire_01", "fire_02"}),
            x + rnd(0, w or 0), y + rnd(0, h or 0), {size = rnd(30, 56), size1 = rnd(10, 24), c = c or {1, .62, .25}, life = rnd(.4, .75),
            vy = rnd(-90, -50), vx = rnd(-10, 10), add = true})
    end
end
function X.stars(fx, x, y, c, n, r)          -- destellos de luz alrededor de un punto
    for _ = 1, n or 6 do
        local an, d = rnd(0, 6.28), rnd(0, r or 60)
        X.sprite(fx, pick({"star_01", "star_04", "star_06", "star_07", "star_08", "flare_01"}), x + math.cos(an) * d, y + math.sin(an) * d,
            {size = rnd(18, 42), size1 = 4, c = c or {1, .9, .6}, life = rnd(.4, .8), spin = rnd(-2, 2), vy = rnd(-30, 0), add = true})
    end
end
function X.sparks(fx, x, y, c, n)            -- rayos (aturdir, romper la égida)
    for _ = 1, n or 3 do
        X.sprite(fx, pick({"spark_01", "spark_02", "spark_03", "spark_04"}), x + rnd(-30, 30), y + rnd(-30, 30),
            {size = rnd(60, 100), c = c or {1, .9, .4}, life = rnd(.15, .3), rot = rnd(0, 6.28), add = true, keep = true})
    end
end
function X.aura(fx, x, y, c, r, life)        -- aro de luz que se abre
    X.sprite(fx, "circle_02", x, y, {size = (r or 80) * .5, size1 = (r or 80) * 2.4, c = c or {1, .85, .45}, life = life or .45, add = true, keep = true})
end

-- Onda expansiva de ruido a pantalla completa (la aplica main.lua al pintar).
-- opts (opcional): {tint={r,g,b}, inward=true}: misma onda con otro tono y cerrándose hacia el centro (derrota).
function X.shockwave(app, x, y, dur, opts)
    if not app.data.options.motion then return end
    app.shock = {t0=app.t, x=x or 640, y=y or 360, dur=dur or 1.5, seed=love.math.random() * 100,
        tint=opts and opts.tint, inward=opts and opts.inward}
end

-- Confeti de colores que cae.
function X.confetti(fx, n, x0, x1, y)
    if not fx.app.data.options.particles then n = math.floor(n / 4) end
    local cols = {{1,.85,.4}, {1,.45,.35}, {.45,.8,1}, {.55,.95,.5}, {.8,.6,1}, {1,1,1}}
    for _ = 1, n do
        fx.parts[#fx.parts+1] = {x=rnd(x0 or T.X0, x1 or T.X1), y=(y or (T.Y0 - 20)) - rnd(0, 120), vx=rnd(-60, 60), vy=rnd(40, 160),
            life=rnd(1.8, 3), t=0, size=rnd(4, 8), c=cols[love.math.random(#cols)], drag=.3, grav=220}
    end
end

function X.float(fx, x, y, text, color, size, opts)
    opts = opts or {}
    fx.floats[#fx.floats+1] = {x=x, y=y, text=text, c=color, size=size or 30, t=0, life=opts.life or 1.1,
        rise=opts.rise or 60, font=opts.font or "bold", bubble=opts.bubble, cps=opts.cps}
end

function X.ring(fx, x, y, r, color, life)
    fx.rings[#fx.rings+1] = {x=x, y=y, r=r, c=color, t=0, life=life or .5}
end

-- Proyectil de (x1,y1) a (x2,y2).
function X.bolt(fx, x1, y1, x2, y2, color, dur, big)
    fx.bolts[#fx.bolts+1] = {x1=x1, y1=y1, x2=x2, y2=y2, c=color, t=0, dur=dur or .3, big=big,
        bend=rnd(-90, 90)}
end

function X.banner(fx, text, sub, color, dur)
    fx.banners[#fx.banners+1] = {text=text, sub=sub, c=color or T.gold, t=0, dur=dur or 1.1}
end

function X.shake(fx, amount)
    if not fx.app.data.options.motion then return end
    fx.shake = math.min(18, math.max(fx.shake, amount))
end

-- Derrota (o rendirse): onda roja hacia dentro (main.lua: shockBegin/shockEnd) con sonido, tiembla, el fondo se vuelve rojo
-- (ui/backdrop.lua, paleta «derrota»),
-- caen cenizas rojas y empieza la música de muerte (main.lua mira app.defeatAt). fx puede ser nil.
function X.defeat(app, fx)
    if app.defeatAt and app.t - app.defeatAt < 3 then return end   -- ya en curso (varios avisos del mismo final)
    app.defeatAt = app.t
    -- la misma onda de la victoria, en rojo, más lenta y cerrándose hacia dentro; con su sonido de derrota
    X.shockwave(app, 640, 360, 2.3, {tint={1, .12, .1}, inward=true})
    app:play("lose")
    app:play("thud", .8)
    if fx then
        X.shake(fx, 12)
        X.flashScreen(fx, {.85, .06, .08}, .55)
        if fx.app.data.options.particles then
            for _ = 1, 90 do
                fx.parts[#fx.parts+1] = {x=rnd(T.X0, T.X1), y=rnd(T.Y0 - 40, 300), vx=rnd(-25, 25), vy=rnd(40, 140),
                    life=rnd(1.2, 2.4), t=0, size=rnd(2, 6), c={.75, .12, .10}, drag=.3, grav=40}
            end
        end
    end
end

-- Capa roja de la derrota encima de la escena: sube en 0,15 s, aguanta y se va en ~2 s; viñeta oscura que late.
function X.drawDefeat(app)
    local at = app.defeatAt
    if not at then return end
    local t = math.max(0, app.t - at)
    if t > 2.6 then return end
    local k = t < .15 and t / .15 or math.max(0, 1 - (t - .15) / 2.45)
    k = k * k
    T.fill({.55, .02, .04}, .22 * k)
    -- viñeta: bandas cada vez más oscuras hacia los bordes
    for i = 0, 5 do
        local m = 30 + i * 22
        local a = .07 * k * (1 + .3 * math.sin(t * 9))
        T.color({.25, 0, .02}, a)
        local x0, y0, x1, y1 = T.X0, T.Y0, T.X1, T.Y1
        g.rectangle("fill", x0, y0, x1 - x0, m); g.rectangle("fill", x0, y1 - m, x1 - x0, m)
        g.rectangle("fill", x0, y0 + m, m, y1 - y0 - 2 * m); g.rectangle("fill", x1 - m, y0 + m, m, y1 - y0 - 2 * m)
    end
    T.color({1, 1, 1}, 1)
end

function X.flashScreen(fx, color, a)
    fx.flash = a or .35
    fx.flashColor = color or {1,1,1}
end

function X.update(fx, dt)
    for i = #fx.parts, 1, -1 do
        local p = fx.parts[i]
        p.t = p.t + dt
        if p.t >= p.life then table.remove(fx.parts, i)
        else
            p.vx = p.vx * math.max(0, 1 - p.drag * dt)
            p.vy = p.vy * math.max(0, 1 - p.drag * dt) + p.grav * dt
            p.x = p.x + p.vx * dt
            p.y = p.y + p.vy * dt
        end
    end
    for i = #(fx.sprs or {}), 1, -1 do
        local p = fx.sprs[i]
        p.t = p.t + dt
        if p.t >= p.life then table.remove(fx.sprs, i)
        else
            p.vx = p.vx * math.max(0, 1 - p.drag * dt)
            p.vy = p.vy * math.max(0, 1 - p.drag * dt) + p.grav * dt
            p.x, p.y, p.rot = p.x + p.vx * dt, p.y + p.vy * dt, p.rot + p.spin * dt
        end
    end
    for i = #fx.floats, 1, -1 do
        local f = fx.floats[i]
        f.t = f.t + dt
        if f.t >= f.life then table.remove(fx.floats, i) end
    end
    for i = #fx.rings, 1, -1 do
        local r = fx.rings[i]
        r.t = r.t + dt
        if r.t >= r.life then table.remove(fx.rings, i) end
    end
    for i = #fx.bolts, 1, -1 do
        local b = fx.bolts[i]
        b.t = b.t + dt
        local k = math.min(1, b.t / b.dur)
        local x, y = X.boltPos(b, k)
        if fx.app.data.options.particles then
            for _ = 1, b.big and 4 or 2 do
                fx.parts[#fx.parts+1] = {x=x + rnd(-4, 4), y=y + rnd(-4, 4), vx=rnd(-30, 30), vy=rnd(-30, 30),
                    life=rnd(.25, .5), t=0, size=rnd(3, b.big and 9 or 6), c=b.c, drag=3, grav=0}
            end
        end
        if b.t >= b.dur then
            X.burst(fx, b.x2, b.y2, b.c, b.big and 34 or 18, b.big and 300 or 200, .6, b.big and 7 or 5)
            X.ring(fx, b.x2, b.y2, b.big and 90 or 55, b.c, .4)
            table.remove(fx.bolts, i)
        end
    end
    for i = #fx.banners, 1, -1 do
        local b = fx.banners[i]
        b.t = b.t + dt
        if b.t >= b.dur then table.remove(fx.banners, i) end
    end
    fx.shake = math.max(0, fx.shake - dt * 40)
    fx.flash = math.max(0, fx.flash - dt * 1.6)
end

function X.boltPos(b, k)
    local e = k * k * (3 - 2 * k)
    local mx, my = (b.x1 + b.x2) / 2, (b.y1 + b.y2) / 2
    local dx, dy = b.x2 - b.x1, b.y2 - b.y1
    local len = math.sqrt(dx*dx + dy*dy) + .001
    local nx, ny = -dy / len, dx / len
    local cx, cy = mx + nx * b.bend, my + ny * b.bend
    local u = 1 - e
    return u*u*b.x1 + 2*u*e*cx + e*e*b.x2, u*u*b.y1 + 2*u*e*cy + e*e*b.y2
end

function X.offset(fx)
    if fx.shake <= 0 then return 0, 0 end
    local t = fx.app.t
    return math.sin(t * 91) * fx.shake * .6, math.cos(t * 77) * fx.shake * .6
end

-- Anillo hecho de píxeles cuadrados (nada de círculos lisos).
local function pixelRing(cx, cy, r, th, P)
    P = P or 3
    cx, cy = math.floor(cx / P) * P, math.floor(cy / P) * P
    local steps = math.max(16, math.floor(2 * math.pi * r / P))
    for st = 0, steps - 1 do
        local an = st / steps * math.pi * 2
        local c, s2 = math.cos(an), math.sin(an)
        for tt = 0, th - 1, P do
            g.rectangle("fill", math.floor((cx + c * (r - tt)) / P) * P, math.floor((cy + s2 * (r - tt)) / P) * P, P, P)
        end
    end
end
X.pixelRing = pixelRing

-- Partículas con imagen de un tipo (add = las de luz o el humo).
local function drawSprs(fx, add)
    for _, p in ipairs(fx.sprs or {}) do
        if p.add == add then
            local k = p.t / p.life
            local im = p.img
            if p.frames then im = p.frames[math.min(#p.frames, math.floor(k * #p.frames) + 1)] end
            local a = p.a * math.min(1, p.fin > 0 and p.t / p.fin or 1) * (p.frames and 1 or (1 - k))
            local sz = p.s0 + (p.s1 - p.s0) * k
            local iw, ih = im:getDimensions()
            local sc = sz / math.max(iw, ih)
            T.color(p.c, a)
            g.draw(im, p.x, p.y, p.rot, sc, sc, iw / 2, ih / 2)
        end
    end
end

function X.draw(fx)
    drawSprs(fx, false)   -- humo (normal), debajo de todo
    local mode = g.getBlendMode()
    g.setBlendMode("add")
    drawSprs(fx, true)    -- luz: destellos, fuego, tajos
    for _, p in ipairs(fx.parts) do
        local k = 1 - p.t / p.life
        T.color(p.c, k)
        -- partículas cuadradas en la rejilla de píxeles
        local sz = math.max(2, math.floor(p.size * (.4 + k * .6) / 2) * 2)
        g.rectangle("fill", math.floor(p.x / 2) * 2 - sz / 2, math.floor(p.y / 2) * 2 - sz / 2, sz, sz)
    end
    for _, b in ipairs(fx.bolts) do
        local k = math.min(1, b.t / b.dur)
        local x, y = X.boltPos(b, k)
        T.glow(x, y, b.big and 70 or 44, b.c, .9)
        T.glow(x, y, b.big and 26 or 16, {1,1,1}, .9)
    end
    for _, r in ipairs(fx.rings) do
        local k = r.t / r.life
        T.color(r.c, (1 - k) * .9)
        pixelRing(r.x, r.y, r.r * (.3 + k * .9), math.max(3, math.floor((4 * (1 - k) + 2) / 3) * 3), 3)
    end
    g.setLineWidth(1)
    g.setBlendMode(mode)
    for _, f in ipairs(fx.floats) do
        if f.bubble then X.drawBubble(f) else
        local k = f.t / f.life
        local pop = k < .15 and (k / .15) * 1.25 or (k < .25 and 1.25 - (k - .15) / .1 * .25 or 1)
        local a = k > .7 and (1 - k) / .3 or 1
        local size = f.size * pop
        local y = f.y - f.rise * (1 - (1 - k) ^ 2)
        local font = T.font(f.font, size)
        local w = font:getWidth(f.text)
        T.text(f.text, f.x - w/2 + 2, y - size/2 + 3, f.font, size, {0,0,0}, nil, nil, a * .7)
        T.text(f.text, f.x - w/2, y - size/2, f.font, size, f.c, nil, nil, a)
        end
    end
end

-- Bocadillo de un personaje en combate (X.float con opts.bubble = {fill, edge, glow}): aparece con un saltito, el texto se
-- escribe letra a letra (opts.cps) y se desvanece al final. El tamaño sale del texto entero (no cambia mientras escribe).
function X.drawBubble(f)
    local b = f.bubble
    local k = f.t / f.life
    local a = (k > .82) and (1 - k) / .18 or 1
    local pop = math.min(1, f.t / .18)
    local sc = .6 + .4 * pop + .08 * math.sin(pop * math.pi)
    if not f.trd then f.text = require("idioma").tr(f.text); f.trd = true end   -- traducida antes de medir y recortar
    local font = T.font(f.font, f.size)
    local maxW = 300
    local nl, lh = T.lines(f.text, f.font, f.size, maxW)
    local w = math.min(maxW, font:getWidth(f.text)) + 28
    local h = nl * lh + 18
    local x, y = f.x - w / 2, f.y - h - f.rise * math.min(1, f.t * 2)
    x = math.max(T.X0 + 6, math.min(T.X1 - w - 6, x))
    local shown = f.text
    if f.cps and utf8 then
        local n = math.floor(f.t * f.cps)
        local len = utf8.len(f.text) or #f.text
        if n < len then shown = f.text:sub(1, (utf8.offset(f.text, n + 1) or (#f.text + 1)) - 1) end
    end
    g.push()
    g.translate(f.x, y + h); g.scale(sc, sc); g.translate(-f.x, -(y + h))
    T.rrect(x + 3, y + 5, w, h, 10, {0, 0, 0}, .35 * a)
    T.rrect(x, y, w, h, 10, b.fill, .96 * a)
    T.color(b.fill, .96 * a)
    g.polygon("fill", f.x - 9, y + h - 1, f.x + 9, y + h - 1, f.x, y + h + 12)
    g.setLineWidth(2); T.rrect(x, y, w, h, 10, b.edge, a, "line")
    T.color(b.edge, a); g.line(f.x - 9, y + h, f.x, y + h + 12, f.x + 9, y + h); g.setLineWidth(1)
    if b.glow then
        local mode = g.getBlendMode(); g.setBlendMode("add")
        T.rrect(x + 3, y + 3, w - 6, 6, 3, b.glow, .18 * a); g.setBlendMode(mode)
    end
    T.text(shown, x + 14, y + 9, f.font, f.size, f.c, w - 28, "left", a)
    g.pop()
end

function X.drawBanners(fx)
    for _, b in ipairs(fx.banners) do
        local k = b.t / b.dur
        local inK = math.min(1, b.t / .18)
        local outK = k > .78 and (1 - k) / .22 or 1
        local a = math.min(inK, outK)
        local y = 300
        local h = 92 * (0.6 + .4 * inK)
        T.rrect(T.X0, y - h/2, T.X1 - T.X0, h, 0, {.03,.02,.05}, .78 * a)
        T.color(b.c, .9 * a)
        g.rectangle("fill", T.X0, y - h/2, T.X1 - T.X0, 2)
        g.rectangle("fill", T.X0, y + h/2 - 2, T.X1 - T.X0, 2)
        T.glow(T.W/2, y, 260, b.c, .25 * a)
        local slide = (1 - inK) * 120
        T.shadowText(b.text, slide, y - (b.sub and 38 or 28), "display", 50, b.c, T.W, "center", a)
        if b.sub then T.text(b.sub, -slide, y + 16, "ui", 19, T.paper, T.W, "center", a) end
    end
    if fx.flash > 0 then
        T.fill(fx.flashColor, fx.flash)
    end
end

return X
