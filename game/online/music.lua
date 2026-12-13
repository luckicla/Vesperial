-- Música de las escenas de Vesperal Online, con las mismas reglas que el juego (main.lua):
--   combates = la versión de combate de la expedición (Opciones > Sonido: «Tranquila» / «Intensa»), jefes y élites la
--   suya, poca vida la oscura; preparar partida (sala, cola, torneos) = la de preparar la expedición; Tienda y Bazar = la
--   del taller (bazar.ogg, «Workshop»); amigos, perfil y clasificación = la del álbum y las opciones.
-- main.lua llama a Music.pick(app, sn, OUT, FIGHT) solo con escenas que no son del juego normal; devuelve música y
-- si va apagada, o nil si la escena no es online (entonces main.lua deja la del menú).
local Music = {}

local PREP = {lobby = true, ranked_queue = true, tournament = true}
local CALM = {friends = true, profile = true, leaderboard = true, login = true}

local function loaded(name)
    local m = package.loaded[name]
    return type(m) == "table" and m or nil
end

-- Poca vida en una mesa (como en el juego: <= 20 % o <= 6, y viva).
local function dying(side)
    return type(side) == "table" and type(side.hp) == "number" and type(side.max) == "number"
        and side.hp > 0 and side.hp <= math.max(6, side.max * .2)
end

-- Audio nuevo (como el juego normal, main.lua): si existe la canción de batalla (music/batalla.ogg) suena en todo lo que es
-- partida y solo cambia lo apagada que se oye; poca vida y derrota, su versión triste; hoguera y tienda, su canción propia.
local function bat()
    local A = package.loaded["audio"]
    return (A and A.tracks and A.tracks.batalla) and true or false
end
local function has(name)
    local A = package.loaded["audio"]
    return (A and A.tracks and A.tracks[name]) and true or false
end

local function coop(app, OUT, FIGHT)
    local S = loaded("online.scenes.coop_game")
    local v = S and S.view
    local B = bat()
    if not v then return B and "batalla" or OUT, B and .35 or false end
    local ph = v.phase
    if v.over or ph == "end" then
        local r = v.result
        local won = type(r) == "table" and (r.victory == true or r.reason == "victory")
        if B then return won and "batalla" or "batalla_triste", won and .35 or .6 end
        return won and OUT or "derrota", false
    end
    if ph == "fight" and v.fight then
        local f = v.fight
        local mine = f.tables and v.you and f.tables[v.you]
        local low = f.kind ~= "boss" and mine and mine.p and dying(mine.p)
        if B then return low and "batalla_triste" or "batalla", false end
        local music = f.kind == "boss" and "run_neuro" or f.kind == "elite" and "run_intro" or FIGHT
        if low then music = "derrota" end
        return music, false
    end
    if ph == "rest" then return has("hoguera") and "hoguera" or "run_breakdown", false end
    if ph == "shop" then return has("tienda") and "tienda" or "run_intro", false end
    if ph == "event" then if B then return "batalla", .25 end; return OUT, true end
    if B then return "batalla", .35 end                -- mapa y botín: la de batalla algo apagada
    return "run_intro", false
end

function Music.pick(app, sn, OUT, FIGHT)
    local B = bat()
    if sn == "coop" or sn == "coop_game" then return coop(app, OUT, FIGHT) end
    if sn == "relay" then
        -- banquillo (esperas a que juegue tu compañero): la misma canción, apagada; en la mesa, a tope
        local R = loaded("online.scenes.relay")
        local bench = R and R.onBench and R.onBench()
        if B then return "batalla", bench and .35 or false end
        if bench then return "run_breakdown", false end
        return FIGHT, false
    end
    if sn == "ffa" or sn == "match_duel" or sn == "duel" then return B and "batalla" or FIGHT, false end
    if PREP[sn] then if B then return "batalla", .1 end; return OUT, false end   -- preparar partida: muy apagada
    if sn == "match_result" then
        local R = loaded("online.scenes.match_result")
        local won = R and R.won and R.won()
        if B then return won == false and "batalla_triste" or "batalla", won == false and .6 or .35 end
        if won == false then return "derrota", false end
        return OUT, false
    end
    if sn == "online_shop" then   -- la canción de la tienda (music/tienda.ogg); si falta, la del Bazar de antes
        return has("tienda") and "tienda" or "bazar", false
    end
    if CALM[sn] then return "menu", .55 end   -- la canción del menú, un poco apagada (como los submenús del juego)
    return nil
end

return Music
