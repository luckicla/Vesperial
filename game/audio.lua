-- Efectos sintetizados por capas (tono, barrido, ruido filtrado, reverberación corta) y música en bucle.
-- Se generan una sola vez al cargar (A.load) a 44100 Hz y se reutilizan clonando la fuente.
local A = {sounds={}}
local rate = 44100
local tau, pi = math.pi * 2, math.pi
local sin, cos, exp, sqrt, abs, floor, min, max = math.sin, math.cos, math.exp, math.sqrt, math.abs, math.floor, math.min, math.max

-- Capa: {f=Hz, d=duración, t=inicio, w="sine"|"tri"|"sq"|"bell"|"noise"|"band", sw=factor de barrido,
--        v=volumen, a=ataque, dec=caída (def. 2), dk=caída de la campana, det=desafinación en cents (coro),
--        sat=saturación suave, lp/hp=filtros del ruido (0..1, menor = más grave), grain=granos de ruido por
--        segundo (papel), q=resonancia de "band", shape="hann" (sube y baja suave) | swell=crece hasta el final}
-- La lista admite rev (reverberación 0..1) y tail (cola en segundos).
local S = {}
S.tap     = {{f=900, d=.05, w="tri", sw=.75, v=.5, a=.002}, {d=.012, w="noise", lp=.9, hp=.3, v=.22, a=.001}}
S.hover   = {{f=1500, d=.04, w="sine", v=.3, a=.004}}
S.confirm = {{f=523, d=.12, w="tri", v=.45}, {f=784, d=.2, t=.055, w="tri", v=.45}, {f=1568, d=.14, t=.055, w="sine", v=.1}, rev=.08}
S.error   = {{f=190, d=.14, w="sq", sw=.8, v=.3}, {f=130, d=.18, t=.09, w="sq", v=.3}, rev=.04}
S.buy     = {{f=1318, d=.14, w="bell", dk=7, v=.5}, {f=1760, d=.26, t=.06, w="bell", dk=6, v=.5}, {d=.04, w="noise", lp=.9, hp=.35, v=.18},
             rev=.12}
S.pack    = {{d=.4, w="band", f=2600, sw=.6, q=1.4, grain=75, v=.8, shape="hann", skew=.75},
             {d=.3, w="noise", lp=.16, hp=.04, grain=40, v=.35, shape="hann", skew=.7}, {f=170, d=.3, w="tri", sw=.55, v=.1, shape="hann"}, rev=.06}
S.flip    = {{d=.09, w="band", f=2200, sw=2.4, q=1.1, v=.55, shape="hann", skew=.6}, {d=.012, w="noise", lp=.8, hp=.25, v=.22, a=.001},
             {f=640, d=.07, w="sine", sw=1.7, v=.14, shape="hann"}, rev=.05}
S.rare    = {{f=523, d=.22, w="bell", dk=6, v=.45}, {f=659, d=.24, t=.06, w="bell", dk=6, v=.45}, {f=784, d=.28, t=.12, w="bell", dk=6, v=.45},
             {f=1046, d=.7, t=.18, w="bell", dk=4.5, v=.5}, {f=523, d=.7, t=.18, w="sine", det=7, v=.18}, {d=.6, t=.18, w="band", f=6500, q=2, v=.05, shape="hann"},
             rev=.25, tail=.7}
S.draw    = {{d=.11, w="band", f=1500, sw=2.2, q=1.2, v=.5, shape="hann", skew=.7}, {f=700, d=.06, w="tri", sw=1.3, v=.14}, rev=.04}
S.place   = {{f=130, d=.2, w="sine", sw=.45, v=.8, sat=2}, {d=.05, w="noise", lp=.3, v=.3}, {d=.01, w="noise", lp=.7, hp=.2, v=.2, a=.001}, rev=.06}
S.hit     = {{d=.13, w="noise", lp=.45, v=.5}, {f=170, d=.16, w="sine", sw=.4, v=.8, sat=2.5}, {d=.015, w="noise", lp=.9, hp=.3, v=.3, a=.001}, rev=.06}
S.bighit  = {{d=.3, w="noise", lp=.35, v=.6}, {f=95, d=.36, w="sine", sw=.4, v=.9, sat=2.5}, {f=230, d=.22, w="tri", sw=.5, v=.35},
             {d=.02, w="noise", lp=.9, hp=.3, v=.35, a=.001}, rev=.14, tail=.5}
S.shield  = {{f=660, d=.18, w="sine", sw=1.5, v=.4}, {f=990, d=.3, t=.06, w="bell", dk=6, v=.35}, rev=.1}
S.heal    = {{f=523, d=.18, w="bell", dk=6, v=.4}, {f=659, d=.22, t=.07, w="bell", dk=6, v=.4}, {f=784, d=.4, t=.14, w="bell", dk=5, v=.4}, rev=.2}
S.mana    = {{f=740, d=.16, w="sine", sw=1.5, v=.4}, {f=1480, d=.26, t=.05, w="bell", dk=6, v=.25}, rev=.15}
S.death   = {{d=.34, w="noise", lp=.4, v=.5, sw=.3}, {f=320, d=.38, w="tri", sw=.25, v=.45}, rev=.15, tail=.5}
S.chips   = {{d=.035, w="band", f=3200, q=2.5, v=.6}, {d=.035, t=.05, w="band", f=3500, q=2.5, v=.6}, {d=.035, t=.1, w="band", f=3000, q=2.5, v=.55},
             {f=2093, d=.14, t=.1, w="bell", dk=7, v=.18}, rev=.06}
S.poker   = {{f=392, d=.14, w="tri", v=.4}, {f=523, d=.14, t=.06, w="tri", v=.4}, {f=659, d=.16, t=.12, w="tri", v=.4},
             {f=880, d=.4, t=.18, w="bell", dk=5, v=.45}, rev=.15}
S.turn    = {{f=330, d=.24, w="bell", dk=5, v=.4}, {f=494, d=.4, t=.1, w="bell", dk=5, v=.4}, rev=.2}
S.win     = {{f=392, d=.22, w="tri", v=.4}, {f=523, d=.22, t=.12, w="tri", v=.4}, {f=659, d=.27, t=.24, w="tri", v=.4},
             {f=784, d=.32, t=.36, w="tri", v=.45}, {f=1046, d=.9, t=.48, w="bell", dk=4.5, v=.5}, {f=523, d=.9, t=.48, w="sine", det=6, v=.3},
             rev=.25, tail=.7}
S.lose    = {{f=392, d=.38, w="tri", v=.4}, {f=330, d=.38, t=.3, w="tri", v=.4}, {f=262, d=.9, t=.6, w="tri", sw=.9, v=.45, det=8},
             rev=.2, tail=.6}
S.rip     = {{d=.5, w="band", f=3400, sw=.55, q=.9, grain=105, v=.9, a=.012, dec=1.3},
             {d=.45, w="noise", lp=.5, hp=.3, grain=140, v=.4, a=.01, dec=1.5},
             {d=.4, w="noise", lp=.1, hp=.03, v=.3, a=.02, dec=1.6, sw=.5},
             {f=120, d=.16, w="sine", sw=.6, v=.2, sat=1.5}, rev=.07, tail=.35}
for k, tt in ipairs({0, .045, .1, .16, .22, .3, .37}) do     -- crujidos de las fibras del papel
    S.rip[#S.rip + 1] = {d=.014, t=tt, w="band", f=2400 + (k * 977) % 2600, q=2, v=.55 - k * .04, a=.001}
end
S.whoosh  = {{d=.34, w="band", f=380, sw=4, q=.8, v=.8, shape="hann", skew=.8}, {d=.3, w="noise", lp=.12, sw=3, v=.25, shape="hann"}, rev=.1}
S.thud    = {{f=100, d=.22, w="sine", sw=.45, v=.9, sat=2}, {d=.06, w="noise", lp=.25, v=.3}, {d=.012, w="band", f=1800, q=1.5, v=.25, a=.001}, rev=.06}
S.ding    = {{f=1046, d=.5, w="bell", dk=5, v=.45}, rev=.18, tail=.5}
S.chord   = {{f=523, d=1.1, w="bell", dk=3.5, v=.3}, {f=659, d=1.1, t=.03, w="bell", dk=3.5, v=.3}, {f=784, d=1.1, t=.06, w="bell", dk=3.5, v=.3},
             {f=1046, d=1.2, t=.09, w="bell", dk=3.2, v=.3}, {f=262, d=1.1, w="sine", det=6, v=.3}, {d=.9, w="band", f=7000, q=2, v=.05, shape="hann"},
             rev=.3, tail=.9}

-- Revelación de una carta especial: carga que sube, explosión y fanfarria propia.
S.reveal_charge = {{f=110, d=1.2, w="tri", sw=4.2, v=.3, swell=true}, {f=220, d=1.2, w="sine", sw=4.2, v=.22, swell=true},
                   {d=1.2, w="band", f=300, sw=9, q=1.2, v=.35, swell=true}, {f=55, d=1.2, w="sine", sw=2, v=.35, swell=true},
                   {f=1760, d=1.2, w="sine", sw=2, v=.05, swell=true, det=12}, rev=.1, tail=.15}
S.reveal_boom   = {{d=.02, w="noise", lp=.9, hp=.3, v=.5, a=.001}, {d=1.0, w="noise", lp=.3, v=.55}, {f=70, d=1.0, w="sine", sw=.35, v=1, sat=2.5},
                   {f=140, d=.6, w="tri", sw=.4, v=.45}, {d=1.4, t=.05, w="band", f=5200, q=1.6, v=.1, shape="hann", skew=.4}, rev=.22, tail=.9}
S.reveal_jingle = {{f=523, d=.18, w="bell", dk=6, v=.45}, {f=659, d=.18, t=.11, w="bell", dk=6, v=.45}, {f=784, d=.18, t=.22, w="bell", dk=6, v=.45},
                   {f=988, d=.2, t=.33, w="bell", dk=6, v=.45}, {f=1046, d=1.3, t=.46, w="bell", dk=3.2, v=.55},
                   {f=523, d=1.3, t=.46, w="tri", det=7, v=.25}, {f=659, d=1.3, t=.46, w="tri", det=7, v=.2}, {f=784, d=1.3, t=.46, w="tri", det=7, v=.2},
                   {f=262, d=1.4, t=.46, w="sine", v=.4}, {d=1.2, t=.46, w="band", f=7000, q=2, v=.05, shape="hann"}, rev=.3, tail=1.1}
S.slide         = {{d=.22, w="band", f=1500, sw=2.2, q=1.3, v=.55, shape="hann", skew=.7}, {d=.012, t=.15, w="band", f=3800, q=1.8, v=.3, a=.001},
                   {f=600, d=.08, t=.12, w="tri", sw=1.3, v=.1}, rev=.05}

-- Volumen final de cada sonido (pico), para que queden equilibrados entre sí.
local GAIN = {hover=.2, tap=.36, confirm=.46, error=.42, buy=.5, pack=.5, flip=.45, rare=.6, draw=.45, place=.7, hit=.72, bighit=.88,
    shield=.5, heal=.52, mana=.5, death=.7, chips=.5, poker=.55, turn=.5, win=.62, lose=.58, rip=.72, whoosh=.5, thud=.78, ding=.5,
    chord=.6, reveal_charge=.55, reveal_boom=.95, reveal_jingle=.68, slide=.42}

-- Partes de la campana: razón de frecuencia, amplitud, caída extra
local BELL = {{1, .62, 0}, {2, .14, .6}, {2.756, .28, 1}, {4.07, .1, 1.5}, {5.404, .14, 2}}

local function ramp(x) if x >= 1 then return 1 end return .5 - .5 * cos(pi * x) end

-- Envolvente: ataque en coseno (sin clics), caída suave hasta cero.
local function envAt(l, i, n, att)
    local prog = i / n
    if l.shape == "hann" then
        local s = sin(pi * (l.skew and prog ^ l.skew or prog))
        return s * s
    elseif l.swell then
        return prog ^ 1.6 * min(1, (1 - prog) * 14)
    end
    return ramp(i / rate / att) * (1 - prog) ^ (l.dec or 2)
end

local function soft(v, sat)
    local s = v * sat
    return s / (1 + abs(s)) * (1 + sat) / sat
end

-- Un tono (sin armónicos limitados en banda para que no haya aliasing)
local function osc(w, x, f)
    local v = sin(x)
    if w == "tri" then
        if f < 3500 then v = v - sin(3 * x) / 9 + sin(5 * x) / 25 end
    elseif w == "sq" then
        v = v * .75
        if f < 3000 then v = v + sin(3 * x) / 4 + sin(5 * x) / 7 + sin(7 * x) / 10 end
    end
    return v
end

local function renderTone(l, buf, samples)
    local start = floor((l.t or 0) * rate)
    local n = floor(l.d * rate)
    local att = l.a or .005
    local amp = (l.v or .5) * .5
    local sw = l.sw or 1
    local det = l.det and 2 ^ (l.det / 1200)
    local ph, ph2 = 0, 0
    for i = 0, n - 1 do
        local idx = start + i + 1
        if idx > samples then break end
        local f = l.f * (1 + (sw - 1) * i / n)
        ph = ph + f / rate
        local v = osc(l.w, tau * ph, f)
        if det then
            ph2 = ph2 + f * det / rate
            v = (v + osc(l.w, tau * ph2, f)) * .5
        end
        if l.sat then v = soft(v, l.sat) end
        buf[idx] = buf[idx] + v * envAt(l, i, n, att) * amp
    end
end

local function renderBell(l, buf, samples)
    local start = floor((l.t or 0) * rate)
    local n = floor(l.d * rate)
    local att = l.a or .002
    local amp = (l.v or .5) * .5
    local dk = l.dk or 5.5
    local sw = l.sw or 1
    local m = #BELL
    local ph, a, dec = {}, {}, {}
    for j = 1, m do ph[j] = 0; a[j] = BELL[j][2]; dec[j] = exp(-dk * (1 + BELL[j][3] * .5) / n) end
    for i = 0, n - 1 do
        local idx = start + i + 1
        if idx > samples then break end
        local f = l.f * (1 + (sw - 1) * i / n)
        local v = 0
        for j = 1, m do
            local fj = f * BELL[j][1]
            if fj < 16000 then
                ph[j] = ph[j] + fj / rate
                v = v + sin(tau * ph[j]) * a[j]
            end
            a[j] = a[j] * dec[j]
        end
        -- ataque suave y salida a cero en el último tramo
        buf[idx] = buf[idx] + v * ramp(i / rate / att) * min(1, (n - i) / (.02 * rate)) * amp
    end
end

-- Ruido filtrado: "noise" (paso bajo de dos polos + paso alto opcional) o "band" (filtro de estado resonante).
local function renderNoise(l, buf, samples, rnd)
    local start = floor((l.t or 0) * rate)
    local n = floor(l.d * rate)
    local att = l.a or .008
    local amp = (l.v or .5) * .6
    local sw = l.sw or 1
    local band = l.w == "band"
    local k = l.lp or .5
    local hpk = l.hp and (1 - sqrt(1 - l.hp))
    local s1, s2, h1, low, bnd = 0, 0, 0, 0, 0
    local q1 = 1 / (l.q or 1.2)
    local gdt, gTarget, gAmp, gCoef = 0, 1, 1, 0
    local gEvery
    if l.grain then gEvery = floor(rate / l.grain); gCoef = 1 - exp(-4 * l.grain / rate) end
    for i = 0, n - 1 do
        local idx = start + i + 1
        if idx > samples then break end
        local prog = i / n
        local x = rnd()
        local v
        if band then
            local fc = min(7000, l.f * (1 + (sw - 1) * prog))
            local f1 = 2 * sin(pi * fc / rate)
            low = low + f1 * bnd
            local high = x - low - q1 * bnd
            bnd = bnd + f1 * high
            v = bnd * q1 * min(10, 1 / sqrt(pi * fc * q1 / rate))
        else
            local kk = min(.99, max(.004, k * (1 + (sw - 1) * prog)))
            kk = 1 - sqrt(1 - kk)
            s1 = s1 + (x - s1) * kk
            s2 = s2 + (s1 - s2) * kk
            local a = 1 - kk
            v = s2 / sqrt(kk * (1 + a * a) / (2 - kk) ^ 3)
            if v > 6 then v = 6 elseif v < -6 then v = -6 end
            v = v * .7
        end
        if hpk then h1 = h1 + (v - h1) * hpk; v = v - h1 end
        if gEvery then
            if i % gEvery == 0 then gTarget = (rnd() * .5 + .5) ^ 2 end
            gAmp = gAmp + (gTarget - gAmp) * gCoef
            v = v * (.2 + .8 * gAmp * 1.6)
        end
        buf[idx] = buf[idx] + v * envAt(l, i, n, att) * amp
    end
end

-- Reverberación corta (4 peines con amortiguación + 2 pasa-todo), mezclada con la señal seca.
local function reverb(buf, samples, mix)
    local ms = {29.7, 37.1, 41.1, 43.7}
    local combs = {}
    for j, m in ipairs(ms) do
        local len = floor(m * rate / 1000)
        local line = {}
        for i = 1, len do line[i] = 0 end
        combs[j] = {line=line, len=len, pos=1, lp=0}
    end
    local aps = {}
    for j, m in ipairs({5, 1.7}) do
        local len = floor(m * rate / 1000)
        local line = {}
        for i = 1, len do line[i] = 0 end
        aps[j] = {line=line, len=len, pos=1}
    end
    local fb, damp = .78, .35
    for i = 1, samples do
        local x = buf[i]
        local w = 0
        for j = 1, 4 do
            local c = combs[j]
            local y = c.line[c.pos]
            c.lp = c.lp + (y - c.lp) * (1 - damp)
            c.line[c.pos] = x + c.lp * fb
            c.pos = c.pos + 1
            if c.pos > c.len then c.pos = 1 end
            w = w + y
        end
        w = w * .25
        for j = 1, 2 do
            local ap = aps[j]
            local y = ap.line[ap.pos]
            local z = w + y * .5
            ap.line[ap.pos] = z
            w = y - z * .5
            ap.pos = ap.pos + 1
            if ap.pos > ap.len then ap.pos = 1 end
        end
        buf[i] = x + w * mix * 1.6
    end
end

local function make(name, layers)
    local length = 0
    for _, l in ipairs(layers) do length = max(length, (l.t or 0) + l.d) end
    local rev = layers.rev or 0
    local tail = layers.tail or (rev > 0 and .3 or .06)
    local samples = floor((length + tail) * rate)
    local buf = {}
    for i = 1, samples do buf[i] = 0 end
    local seed = 12345
    for c = 1, #name do seed = (seed * 31 + name:byte(c)) % 2147483647 end
    local function rnd() seed = seed * 16807 % 2147483647; return seed / 1073741824 - 1 end
    for _, l in ipairs(layers) do
        if l.w == "noise" or l.w == "band" then renderNoise(l, buf, samples, rnd)
        elseif l.w == "bell" then renderBell(l, buf, samples)
        else renderTone(l, buf, samples) end
    end
    if rev > 0 then reverb(buf, samples, rev) end
    -- quita continua, suaviza lo más agudo y deja la salida a cero en los extremos
    local fade = min(floor(.05 * rate), floor(tail * .6 * rate))
    local x1, y1, lp = 0, 0, 0
    local peak = 1e-9
    for i = 1, samples do
        local x = buf[i]
        local y = x - x1 + .997 * y1
        x1, y1 = x, y
        lp = lp + (y - lp) * .82
        local left = samples - i
        local f = left < fade and ramp(left / fade) or 1
        local o = lp * f * ramp(i / (.002 * rate))
        buf[i] = o
        if abs(o) > peak then peak = abs(o) end
    end
    local g = (GAIN[name] or .55) / peak
    local data = love.sound.newSoundData(samples, rate, 16, 1)
    for i = 1, samples do data:setSample(i - 1, buf[i] * g) end
    return love.audio.newSource(data, "static")
end

-- Sonidos grabados: si existe sfx/<nombre>.ogg (o .wav/.mp3) sustituye al sintetizado.
-- Puedes poner variantes (sfx/<nombre>_2.ogg, _3...) y se elige una al azar cada vez.
A.files = {}
local function loadFile(path)
    if love.filesystem.getInfo(path) then
        local ok, src = pcall(love.audio.newSource, path, "static")
        if ok then return src end
    end
end
local function loadRecorded(name)
    local list = {}
    for k = 1, 16 do
        local base = "sfx/" .. name .. (k == 1 and "" or ("_" .. k))
        local src = loadFile(base .. ".ogg") or loadFile(base .. ".wav") or loadFile(base .. ".mp3")
        if src then list[#list+1] = src elseif k > 1 then break end
    end
    if #list > 0 then A.files[name] = list end
end

-- Música ---------------------------------------------------------------------
-- Como en Balatro: las versiones de una misma canción forman una «familia». Mientras una
-- familia está en uso, todas sus versiones suenan a la vez y sincronizadas (las que no se
-- oyen, a volumen 0). Al cambiar de pantalla solo cambia qué versión se oye: la música
-- sigue por el mismo segundo pero con otro tono. Entre canciones distintas hay un fundido
-- cruzado con filtro, y cada canción recuerda por dónde iba.
A.TRACKS = {"run_verse", "run_breakdown", "run_piano", "run_neuro", "run_intro",
    "menu", "menu2", "bazar", "derrota", "jefefinal", "hoguera", "batalla", "tienda", "batalla_triste", "batalla_jefe"}
A.FAMILY = {run_verse="run", run_breakdown="run", run_piano="run", run_neuro="run", run_intro="run",
    -- la canción de batalla y su versión triste (más grave y oscura, misma duración): suenan sincronizadas y se pasa de una a
    -- otra sin perder el compás (poca vida, perder)
    batalla="bat", batalla_triste="bat", batalla_jefe="bat"}
-- volumen relativo de cada pista (los archivos ya están igualados a -14 LUFS)
A.GAIN = {run_verse=1, run_breakdown=1, run_piano=1, run_neuro=1, run_intro=1,
    menu=1, menu2=1, bazar=1, derrota=1, jefefinal=1, hoguera=1, batalla=1, tienda=1, batalla_triste=1, batalla_jefe=1}
local SAME_FADE = .9              -- cambio dentro de la misma canción (como Balatro)
local FADE_IN, FADE_OUT = 2.2, 1.6
local MUFFLED = .22               -- filtro para la versión «apagada» (pausa, hoguera...)
local mus = {cur=nil, k={}, lp={}, started=false}

-- Efectos de cinta sobre la música que suena (A.tapeFx):
--   "win"  frenazo corto: el ritmo y el tono bajan un momento (0,6 s) y vuelven solos en 1,4 s
--   "lose" se para como una cinta (tono abajo y volumen a cero en 1,4 s) y luego vuelve a entrar en 1,6 s (ya la triste)
function A.tapeFx(kind) mus.fx = {kind = kind, t0 = love.timer.getTime()} end
local function tapeNow()
    local fx = mus.fx
    if not fx then return 1, 1 end
    local t = love.timer.getTime() - fx.t0
    local function sm(x) x = math.max(0, math.min(1, x)); return x * x * (3 - 2 * x) end
    if fx.kind == "win" then
        if t > 2 then mus.fx = nil; return 1, 1 end
        if t < .6 then return 1 - .14 * sm(t / .6), 1 end
        return .86 + .14 * sm((t - .6) / 1.4), 1
    elseif fx.kind == "lose" then
        if t > 3 then mus.fx = nil; return 1, 1 end
        if t < 1.4 then local k = t / 1.4; return 1 - .55 * k * k, 1 - sm(k) end
        return 1, sm((t - 1.4) / 1.6)
    end
    mus.fx = nil
    return 1, 1
end

-- ===== Transiciones tipo DJ entre canciones distintas =====
-- Con el pulso de cada canción (music/<nombre>_ritmo.lua: beat y phase), al pasar de una a otra:
--   * la nueva espera al siguiente pulso de la que suena y arranca justo en un pulso suyo (los golpes caen juntos);
--   * entra al tempo de la que suena y en unos 4 pulsos las dos se deslizan juntas hasta el tempo de la nueva (la que se va
--     acelera o frena con ella, así nunca se descuadran); el filtro abre una y cierra la otra.
-- Si los tempos están muy lejos (más de un 25 %, contando mitad y doble), solo se cuadra el arranque.
local RHYTHM_FILE = {batalla = "batalla", batalla_triste = "batalla", batalla_jefe = "batalla", menu = "menu", tienda = "tienda",
    hoguera = "hoguera"}
local rhythmCache = {}
local function rhythmOf(name)
    local f = name and RHYTHM_FILE[name]
    if not f then return nil end
    if rhythmCache[f] == nil then
        rhythmCache[f] = false
        local ok, chunk = pcall(love.filesystem.load, "music/" .. f .. "_ritmo.lua")
        if ok and chunk then
            local ok2, d = pcall(chunk)
            if ok2 and type(d) == "table" and d.beat and d.beat > 0 then rhythmCache[f] = d end
        end
    end
    return rhythmCache[f] or nil
end
-- reloj del audio (no el del juego, que corre a x2/x3 en combate)
local function now() return love.timer.getTime() end
-- grupo de pistas que suenan juntas: la familia o la pista sola
local function groupOf(name) return name and (A.FAMILY[name] or name) or nil end

local function setLP(src, hg)
    if not src.setFilter then return end
    if hg >= .99 then pcall(src.setFilter, src) else pcall(src.setFilter, src, {type="lowpass", volume=1, highgain=math.max(.01, hg)}) end
end

local function members(fam)
    local list = {}
    for _, name in ipairs(A.TRACKS) do if A.FAMILY[name] == fam and A.tracks[name] then list[#list+1] = name end end
    return list
end

-- chosen: pista que debe oírse; muffle: versión apagada (true: filtro cerrado; número 0..1: cuánto agudo deja pasar)
function A.update(chosen, volume, dt, muffle)
    if not A.tracks then return end
    if not A.tracks[chosen] then chosen = A.tracks.menu and "menu" or next(A.tracks) end
    if not chosen then return end
    local prevCur = mus.cur
    if not mus.started then
        mus.started = true
        mus.lp[chosen] = .08
    end
    local switching = chosen ~= mus.cur
    local sameFam = switching and mus.cur and A.FAMILY[chosen] and A.FAMILY[chosen] == A.FAMILY[mus.cur]
    if switching then
        mus.fast = sameFam
        if not sameFam then mus.lp[chosen] = math.min(mus.lp[chosen] or .08, .08) end
        mus.cur = chosen
        mus.dj = nil
        -- cruce DJ: solo entre canciones distintas que tengan pulso, y si la que suena se oye de verdad
        local ra, rb = rhythmOf(prevCur), rhythmOf(chosen)
        local srcA = prevCur and A.tracks[prevCur]
        local srcB = A.tracks[chosen]
        if not sameFam and ra and rb and srcA and srcB and srcA:isPlaying() and (mus.k[prevCur] or 0) > .3 then
            local okA, posA = pcall(srcA.tell, srcA)
            if okA and posA then
                local pa = mus.pitch and mus.pitch[groupOf(prevCur)] or 1
                -- tempo relativo, contando mitad y doble (la bossa de la tienda puede ir «a medias» de la de batalla)
                local r = (60 / rb.beat) / (60 / ra.beat)
                local best = r
                for _, m in ipairs({.5, 2}) do if math.abs(math.log(r * m)) < math.abs(math.log(best)) then best = r * m end end
                local match = math.abs(math.log(best)) < math.log(1.25)
                -- siguiente pulso de la que suena (en segundos reales)
                local into = (posA - (ra.phase or 0)) % ra.beat
                local wait = (ra.beat - into) / math.max(.5, pa)
                if wait < .06 then wait = wait + ra.beat / math.max(.5, pa) end
                -- la nueva: desde donde se quedó, al siguiente pulso suyo
                local gB = groupOf(chosen)
                local posB = (mus.famPos and mus.famPos[gB]) or 0
                if not A.FAMILY[chosen] then local okB, pB = pcall(srcB.tell, srcB); if okB and pB then posB = pB end end
                local ph = rb.phase or 0
                posB = ph + math.ceil((posB - ph) / rb.beat - 1e-3) * rb.beat
                if posB >= srcB:getDuration() - 1 then posB = ph end
                mus.famPos = mus.famPos or {}
                mus.famPos[gB] = posB
                if not A.FAMILY[chosen] then pcall(srcB.pause, srcB); pcall(srcB.seek, srcB, posB) end
                local dur = math.max(1.6, math.min(3.2, 4 * ra.beat))
                mus.dj = {from = groupOf(prevCur), to = gB, start = now() + wait, dur = dur,
                    r = match and best or 1, pa = pa}
            end
        end
    end
    -- en espera del pulso: la nueva aún no suena
    local djWait = mus.dj and now() < mus.dj.start and mus.dj.to or nil
    -- familias: si alguna versión se oye o va a oírse, todas suenan sincronizadas
    local fams = {}
    for name, tr in pairs(A.tracks) do
        local fam = A.FAMILY[name]
        if fam and (name == chosen or (mus.k[name] or 0) > 0) then fams[fam] = true end
    end
    for fam in pairs(fams) do
      if fam ~= djWait then
        local list = members(fam)
        local master
        for _, n in ipairs(list) do if A.tracks[n]:isPlaying() then master = A.tracks[n]; break end end
        local pos = master and master:tell() or (mus.famPos and mus.famPos[fam]) or 0
        for _, n in ipairs(list) do
            local tr = A.tracks[n]
            if not tr:isPlaying() then pcall(tr.seek, tr, pos); tr:play()
            elseif tr ~= master then
                local d = math.abs(tr:tell() - pos)
                if d > .04 and d < tr:getDuration() - .5 then pcall(tr.seek, tr, pos) end
            end
        end
      end
    end
    -- canciones sueltas: la elegida suena, las demás se pausan al apagarse
    local tr = A.tracks[chosen]
    if not A.FAMILY[chosen] and not tr:isPlaying() and djWait ~= chosen then tr:play() end
    -- fundidos: curva de igual potencia + filtro paso bajo
    local inT = mus.fast and SAME_FADE or FADE_IN
    local outT = mus.fast and SAME_FADE or FADE_OUT
    -- cruce DJ: tono (= tempo) de cada grupo. La nueva empieza al tempo de la vieja (1/r) y llega a 1; la vieja la sigue
    -- (r veces la nueva), así los pulsos de las dos van juntos todo el rato.
    mus.pitch = mus.pitch or {}
    local dj = mus.dj
    local djPitch = {}
    if dj then
        local e = math.max(0, math.min(1, (now() - dj.start) / dj.dur))
        e = e * e * (3 - 2 * e)
        local pb = (1 / dj.r) + (1 - 1 / dj.r) * e
        local pa = pb * dj.r * (dj.pa or 1) ^ (1 - e)
        if dj.r == 1 then pa = 1 end
        djPitch[dj.to] = pb
        djPitch[dj.from] = pa
        if now() < dj.start then inT = 9e9 else inT = dj.dur * .8 end   -- la nueva sube en el cruce
        outT = dj.dur
        if now() > dj.start + dj.dur + .2 then mus.dj = nil; djPitch[dj.from] = nil end
    end
    mus.famPos = mus.famPos or {}
    local fxPitch, fxVol = tapeNow()
    for name, s in pairs(A.tracks) do
        local on = name == mus.cur
        local k = mus.k[name] or 0
        if on then k = math.min(1, k + dt / inT) else k = math.max(0, k - dt / outT) end
        if on and djWait == groupOf(name) then k = 0 end
        -- la que se va sigue entera hasta que entra la nueva en su pulso (luego se cruzan)
        if not on and djWait and mus.dj and groupOf(name) == mus.dj.from then k = mus.k[name] or 0 end
        mus.k[name] = k
        -- muffle: true = apagada del todo (pausa, eventos); un número = cuánto pasa (abrir sobres: algo amortiguada)
        local target = on and ((type(muffle) == "number" and muffle) or (muffle and MUFFLED) or 1) or .04
        local f = mus.lp[name] or 1
        local rate = dt / ((on and inT or outT) * .7)
        if f < target then f = math.min(target, f + rate) else f = math.max(target, f - rate) end
        mus.lp[name] = f
        s:setVolume(math.sin(k * math.pi / 2) * (volume / 100) * (A.GAIN[name] or 1) * fxVol)
        local gp = djPitch[groupOf(name)] or 1
        mus.pitch[groupOf(name)] = gp
        if s.setPitch then pcall(s.setPitch, s, fxPitch * gp) end
        setLP(s, f)
    end
    -- pausar lo que ya no se oye (las familias enteras a la vez, recordando el punto)
    local famAlive = {}
    for name in pairs(A.tracks) do
        local fam = A.FAMILY[name]
        if fam and (mus.k[name] or 0) > 0 then famAlive[fam] = true end
    end
    for name, s in pairs(A.tracks) do
        local fam = A.FAMILY[name]
        if s:isPlaying() and (mus.k[name] or 0) <= 0 and name ~= mus.cur then
            if not fam then s:pause()
            elseif not famAlive[fam] and A.FAMILY[mus.cur] ~= fam then
                mus.famPos[fam] = s:tell()
                s:pause()
            end
        end
    end
end

-- Introducción de la música del menú (music/menu_intro.ogg): suena UNA vez con la animación de inicio (ui/sello.lua) y
-- acaba justo donde empieza music/menu.ogg (la explosión de la canción). La animación sigue el reloj de este audio.
function A.introLoad()
    if A.introSrc == nil then
        A.introSrc = false
        if love.filesystem.getInfo("music/menu_intro.ogg") then
            local ok, src = pcall(love.audio.newSource, "music/menu_intro.ogg", "stream")
            if ok and src then A.introSrc = src; A.introDur = src:getDuration() end
        end
    end
    return A.introSrc or nil
end
function A.introStart(volume)
    local s = A.introLoad()
    if not s then return false end
    pcall(s.stop, s); s:setVolume((volume or 70) / 100); pcall(s.seek, s, 0); s:play()
    return true
end
function A.introPos()
    local s = A.introSrc
    if not s or not s:isPlaying() then return nil end
    local ok, p = pcall(s.tell, s)
    return ok and p or nil
end
function A.introStop() if A.introSrc then pcall(A.introSrc.stop, A.introSrc) end end
-- Arranca una pista YA, a tope y desde el principio (sin fundido ni filtro): el «boom» del menú al acabar la intro.
function A.hardStart(name)
    local tr = A.tracks and A.tracks[name]
    if not tr then return end
    for n, s in pairs(A.tracks) do if n ~= name and s:isPlaying() then pcall(s.stop, s); mus.k[n] = 0 end end
    pcall(tr.seek, tr, 0); tr:play()
    mus.cur, mus.started, mus.fast = name, true, false
    mus.k[name], mus.lp[name] = 1, 1
end

-- Para que el fondo vaya con la música (ui/backdrop.lua): segundo por el que va una pista y cuánto se oye ahora mismo
-- (0..1: fundido de volumen por lo abierto que esté el filtro; apagada en la pantalla de inicio de la expedición = poco).
function A.current() return mus.cur end
function A.position(name)
    local tr = A.tracks and A.tracks[name]
    if not tr or not tr:isPlaying() then return nil end
    local ok, p = pcall(tr.tell, tr)
    return ok and p or nil
end
function A.presence(name)
    if name == "batalla" then   -- la triste cuenta a medias (el fondo se mueve menos cuando la música está triste)
        local function one(n) local k = mus.k[n] or 0; return k <= 0 and 0 or math.sin(k * math.pi / 2) * (.55 + .45 * (mus.lp[n] or 1)) end
        return math.max(one("batalla"), one("batalla_jefe"), one("batalla_triste") * .5)
    end
    local k = mus.k[name] or 0
    if k <= 0 then return 0 end
    -- apagada (filtro cerrado) se nota menos, pero nunca desaparece del todo: el fondo sigue bailando en el mapa
    return math.sin(k * math.pi / 2) * (.55 + .45 * (mus.lp[name] or 1))
end

-- Al volver de segundo plano (sobre todo en Android) el sistema puede dejar las
-- fuentes «sonando» pero mudas: se reinician desde donde iban.
function A.resume()
    if not A.tracks then return end
    pcall(function() love.audio.setVolume(love.audio.getVolume()) end)
    for name, s in pairs(A.tracks) do
        local pos = 0
        pcall(function() pos = s:tell() end)
        local wasOn = (mus.k[name] or 0) > 0 or name == mus.cur
        pcall(s.stop, s)
        if wasOn then pcall(s.seek, s, pos); pcall(s.play, s) end
    end
end

-- tick(f): opcional, f entre 0 y 1; la pantalla de carga de main.lua lo usa para repartir el trabajo entre frames.
function A.load(tick)
    local total, n = 3 + #A.TRACKS, 0
    for _ in pairs(S) do total = total + 1 end
    local function step() n = n + 1; if tick then tick(n / total) end end
    for name, layers in pairs(S) do
        local ok, src = pcall(make, name, layers)
        if ok then A.sounds[name] = src end
        loadRecorded(name)
        step()
    end
    for _, extra in ipairs({"burn", "shuffle", "swoosh", "campana", "coin", "milo_seducir", "milo_risita", "milo_quejido", "tsukiko_risa_dulce", "tsukiko_susurro", "tsukiko_veneno", "reliquia_activar", "muerte_subita", "mejorar_carta", "mano_carta_alta", "mano_pareja", "mano_doble_pareja", "mano_trio", "mano_escalera", "mano_color", "mano_full", "mano_poker", "mano_escalera_color", "mano_escalera_real", "aplauso", "hechizo", "cadenas", "metal", "rugido", "libro"}) do loadRecorded(extra); step() end
    A.tracks = {}
    for _, key in ipairs(A.TRACKS) do
        local path = "music/" .. key .. ".ogg"
        if not love.filesystem.getInfo(path) then path = "music/" .. key .. ".wav" end
        if not love.filesystem.getInfo(path) then path = "music/" .. key .. ".mp3" end
        if love.filesystem.getInfo(path) then
            local ok, src = pcall(love.audio.newSource, path, "stream")
            if ok then src:setLooping(true); A.tracks[key] = src
            else
                local app = rawget(_G, "VESPERAL")
                if app and app.diagAdd then app:diagAdd("Música " .. key .. ": " .. tostring(src)) end
            end
        end
        step()
    end
end

-- volumen relativo de algunos efectos (swoosh: de fondo, que acompañe sin cansar)
A.SFX_GAIN = {swoosh = .45, aplauso = .8}
function A.play(name, volume, pitch)
    local rec = A.files[name]
    if volume and A.SFX_GAIN[name] then volume = volume * A.SFX_GAIN[name] end
    if rec and volume and volume > 0 then
        -- nunca la misma variante dos veces seguidas
        A.lastVar = A.lastVar or {}
        local k = love.math.random(#rec)
        if #rec > 1 and k == A.lastVar[name] then k = k % #rec + 1 end
        A.lastVar[name] = k
        local s = rec[k]:clone()
        -- golpes: más variación de tono y de volumen para que no se sientan repetitivos; el resto, leve
        local hitty = name == "hit" or name == "bighit"
        local pv = hitty and (.88 + love.math.random() * .24) or (.96 + love.math.random() * .08)
        local vv = hitty and (.85 + love.math.random() * .3) or 1
        s:setVolume(volume / 100 * vv)
        pcall(s.setPitch, s, (pitch or 1) * pv)
        s:play()
        return
    end
    if name == "burn" then name = "rip" end
    local source = A.sounds[name]
    if source and volume and volume > 0 then
        local s = source:clone()
        s:setVolume(volume / 100)
        if pitch then pcall(s.setPitch, s, pitch) end
        s:play()
    end
end


return A
