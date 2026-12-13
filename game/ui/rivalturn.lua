local T = require("ui.theme")
local g = love.graphics
local RT = {}

-- Animación de «Turno del rival»: franja carmesí que se abre de golpe, título que entra desde la derecha con rebote, el nombre
-- del rival desde la izquierda, latido rojo en los bordes de la pantalla y la franja que se cierra al final.
function RT.draw(app, rt)
    if not rt then return false end
    local k = (app.t - rt.t0) / rt.dur
    local dir = rt.dir or 1                                     -- 1: entra por la derecha (rival); -1: por la izquierda (tú)
    local G = rt.green
    local function C3(r, g2, b) if G then return {r * .35, math.min(1, g2 * 2.2 + r * .55), b * .7 + .02} end return {r, g2, b} end
    if k >= 1 then return false end
    local function sm(x) x = math.max(0, math.min(1, x)); return x * x * (3 - 2 * x) end
    local function back(x) x = math.max(0, math.min(1, x)); local c = 1.7; return 1 + (c + 1) * (x - 1) ^ 3 + c * (x - 1) ^ 2 end
    local open = sm(k / .14) * (1 - sm((k - .82) / .18))          -- alto de la franja (0..1)
    local cy, bh = 330, 132
    -- latido rojo en los bordes
    local pul = (1 - k) * (.5 + .5 * math.sin(app.t * 14))
    T.fill(C3(.55, .02, .04), .10 * open + .06 * pul * open)
    for i = 0, 4 do
        local m = 20 + i * 26
        T.color(C3(.35, 0, .02), .06 * open)
        g.rectangle("fill", T.X0, T.Y0, T.X1 - T.X0, m)
        g.rectangle("fill", T.X0, T.Y1 - m, T.X1 - T.X0, m)
    end
    if open <= .01 then return true end
    -- franja
    local h = bh * open
    g.push()
    g.translate(640, cy); g.rotate(-.05 * dir); g.translate(-640, -cy)
    T.color(C3(.10, .01, .03), .88)
    g.rectangle("fill", T.X0 - 60, cy - h / 2, T.X1 - T.X0 + 120, h)
    -- bandas que corren por dentro
    T.color(C3(.45, .04, .08), .35)
    for i = 0, 7 do
        local x = T.X0 - 200 + ((dir * app.t * 900 + i * 260) % (T.X1 - T.X0 + 400))
        g.polygon("fill", x, cy - h / 2, x + 60, cy - h / 2, x + 20, cy + h / 2, x - 40, cy + h / 2)
    end
    T.color(C3(1, .30, .26), .95)
    g.rectangle("fill", T.X0 - 60, cy - h / 2 - 3, T.X1 - T.X0 + 120, 3)
    g.rectangle("fill", T.X0 - 60, cy + h / 2, T.X1 - T.X0 + 120, 3)
    T.color(C3(1, .75, .4), .5)
    g.rectangle("fill", T.X0 - 60, cy - h / 2 + 3, T.X1 - T.X0 + 120, 1)
    g.pop()
    -- título y nombre
    local tin = back((k - .06) / .22)
    local tout = sm((k - .80) / .14)
    local tx = 640 + dir * ((1 - tin) * 700 - tout * 900)
    local a = math.min(1, (k - .06) / .08) * (1 - tout)
    if a > 0 then
        local shake = (k < .3) and math.sin(app.t * 70) * 3 * (1 - k / .3) or 0
        T.shadowText(rt.title or "TURNO DEL RIVAL", tx - 600 + shake, cy - 50, "display", 64, C3(1, .32, .28), 1200, "center", a)
        local nx = 640 - dir * ((1 - sm((k - .14) / .2)) * 600 - tout * 600)
        T.text(rt.name or "", nx - 600, cy + 22, "ui", 22, G and {.85, 1, .85} or {1, .85, .8}, 1200, "center", a)
    end
    return true
end

-- Estado para RT.draw: title (por defecto «TURNO DEL RIVAL»), name (debajo), dur en segundos.
function RT.new(app, name, dur, title)
    return {t0 = app.t, dur = dur or 1.6, name = name, title = title}
end

return RT
