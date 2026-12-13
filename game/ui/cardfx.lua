-- Efectos de shader para las cartas: foil (ocho efectos al estilo de Balatro, ver data/foilstyles.lua: Foil = lámina
-- plateada y azul con bandas de reflejo que barren la carta, Pan de oro = dorado con martillado de cúpulas,
-- Holográfico = película rojo-violeta con rejilla de rombos y chispas, Escarcha = facetas de hielo, escarcha en el
-- borde y copos, Polícromo = arcoíris saturado que fluye por toda la carta, Aurora = cielo de noche con cortinas de
-- aurora y estrellas, Vidriera = vidrios de colores con plomo y Eclipse = negativo en tonos de noche con corona
-- dorada, halo de contorno y polvo; y la segunda tanda: Tinta = vetas violetas con filo dorado, Grabado = guilloché
-- plateado con franja de luz, Escamas = escamas de dragón tornasoladas, Pétalos = pétalos rosas que caen, Azulejos = mosaico
-- que se revela en onda, Fichas = fichas de casino que caen sobre un tapete verde), barrido de luz del full art y contorno
-- de energía del Arcano. El foil no sigue al ratón: reacciona al movimiento de la propia carta (inercia al moverse,
-- giro, volteo, crecer al entrar en la mano) y, quieta, deriva despacio (ver motionOf). Solo algunos estilos nuevos
-- (Tinta, Grabado, Escamas, Azulejos) encienden además una luz donde está el ratón (uMouse).
-- La carta se dibuja entera en un lienzo (con un margen para el contorno)
-- y el shader trabaja sobre lo ya dibujado: solo toca los píxeles que tienen alfa, así que
-- respeta siempre la silueta real (esquinas, marcos de mods con transparencias). No usa ninguna
-- imagen nueva: todo sale del propio dibujo de la carta.
-- Todo se cuantiza a la rejilla de píxeles de la ilustración (3 unidades) y los degradados se
-- hacen con tramado ordenado, para que case con el pixel art. Las zonas de texto y números se atenúan.
local T = require("ui.theme")
local g = love.graphics

local FX = {}
FX.enabled = true
-- SOLO MÓVIL (Android/iOS): presupuesto más bajo (el PC no cambia nada). MOB_MAX = tope de efectos por fotograma para
-- las cartas normales; MOB_HARD = tope duro también para las prio (el Álbum las marca todas), salvo la carta tocada;
-- MOB_KMAX = bucket máximo del lienzo (1.5 en vez de 3); MOB_REUSE = el lienzo de la carta se re-pinta cada 2 fotogramas
-- (el brillo del shader sigue a 60 fps; lo caro, o.fn, va a 30 fps).
local OS = love.system and love.system.getOS and love.system.getOS()
local MOBILE = OS == "Android" or OS == "iOS"
local MOB_MAX, MOB_HARD, MOB_KMAX, MOB_REUSE, MOB_CACHE = 10, 16, 1.5, 2, 14
FX.MAX = 24          -- máximo de cartas con efecto por fotograma (el resto se pinta sin efecto)
FX.par = nil         -- {x, y} desplazamiento de la ilustración del full art mientras se pinta con efecto
FX.parState = {}     -- estado suavizado por carta

-- Zonas "tranquilas" (caja de texto, placa del nombre) donde el brillo se atenúa para poder leer,
-- y tamaño de la rejilla de cada tipo de carta.
-- calm3: fila del tipo/emblema (o el nombre en las fichas); art: hueco de la ilustración (polvo);
-- bd: círculos de los números (coste y ataque/vida), donde la luz se atenúa y no se distorsiona.
local KINDS = {
    face  = {pad = 14, P = 3, Pa = 3, rad = 20, calm = {16, 291, 268, 115}, calm2 = {16, 14, 268, 34},  calm3 = {16, 253, 268, 38}, art = {16, 52, 268, 201},
             bd = {{36, 32, 27}, {38, 384, 27}, {262, 384, 27}}, low = {.40, .60}},
    full  = {pad = 14, P = 3, Pa = 3, rad = 20, calm = {16, 268, 268, 138}, calm2 = {16, 14, 268, 34},  calm3 = {0, 0, 0, 0}, art = {10, 52, 280, 216},
             bd = {{36, 32, 27}, {38, 384, 27}, {262, 384, 27}}, low = {.42, .60}},
    token = {pad = 26, P = 3, Pa = 6, rad = 18, calm = {16, 258, 240, 82},  calm2 = {0, 0, 0, 0},       calm3 = {12, 212, 248, 46}, art = {16, 16, 240, 242},
             bd = {{-200, -200, 1}, {-200, -200, 1}, {-200, -200, 1}}, low = {.42, 1}},
}
FX.KINDS = KINDS

local SRC = [[
const float TAU = 6.2831853;

uniform vec2 uSize;      // tamano de la carta en unidades de carta
uniform float uPad;      // margen del lienzo (para el contorno)
uniform float uP;        // pixel de la ilustracion (rejilla del foil)
uniform float uPa;       // pixel del contorno
uniform float uRad;      // radio de las esquinas
uniform vec4 uCalm;      // caja de texto (x, y, ancho, alto)
uniform float uStats;
uniform float uTxtInv;   // 1 solo en cartas normales (caja de pergamino): en full art el texto va sobre el arte y no se invierte    // 1 si la carta lleva ataque y vida (criatura): sus círculos no se invierten en eclipse
uniform vec4 uCalm2;     // placa del nombre
uniform vec4 uCalm3;     // fila del tipo / nombre de la ficha
uniform vec4 uArt;       // hueco de la ilustracion
uniform vec3 uBd0;       // numeros (x, y, radio)
uniform vec3 uBd1;
uniform vec3 uBd2;
uniform vec2 uLow;       // intensidad que queda dentro de cada zona tranquila
uniform vec2 uTilt;      // inclinacion (-1..1), solo para el barrido del full art
uniform vec2 uAng;       // orientacion aparente de la carta (inercia del movimiento + giro + deriva), ~-1.5..1.5
uniform float uFlow;     // fase que avanza despacio sola y deprisa cuando la carta se mueve
uniform float uEn;       // energia del movimiento (0 quieta .. 1 moviendose rapido)
uniform float uT;        // tiempo en segundos
uniform vec4 uPh;        // fases (0..1): bandas, ventanas, destellos, barrido
uniform vec2 uPh2;       // (sin uso), paso de parpadeo
uniform vec4 uAmt;       // foil, barrido, contorno, particulas
uniform vec3 uAuraCol;   // color del contorno
uniform float uSeed;     // semilla de la carta (0..1)
uniform float uDith;     // 1 = tramado, 0 = sin tramado (cartas muy pequenas)
uniform float uStatic;   // 1 = sin parpadeo
uniform float uStyle;    // efecto del foil: 0 Foil, 1 Holografico, 2 Policromo, 3 Eclipse (negativo), 4 Pan de oro, 5 Escarcha, 6 Aurora, 7 Vidriera,
                         // 8 Tinta, 9 Grabado, 10 Escamas, 11 Petalos, 12 Azulejos, 13 Fichas
uniform float uPx;       // pixeles del lienzo por unidad de carta (en cartas pequenas el Grabado abre sus lineas)
uniform vec3 uMouse;     // raton sobre la carta: x, y (0..1 de la carta) y presencia (0 lejos .. 1 encima); solo lo usan Tinta, Grabado, Escamas y Azulejos

float hash21(vec2 p) {
    vec3 p3 = fract(vec3(p.x, p.y, p.x) * 0.1031);
    p3 += dot(p3, p3.yzx + 19.19);
    return fract((p3.x + p3.y) * p3.z);
}

float b2(vec2 c) {
    vec2 m = mod(c, 2.0);
    return mod(m.x * 2.0 + m.y * 3.0, 4.0);
}

float bayer(vec2 c) {
    return (b2(c) * 4.0 + b2(floor(c * 0.5))) / 16.0 + 0.03125;
}

// Cuantiza v (0..1) a n niveles con tramado ordenado.
float qz(float v, float n, vec2 cell) {
    float x = clamp(v, 0.0, 1.0) * n;
    float f = floor(x);
    float fr = x - f;
    float up = step(bayer(cell), fr) * uDith + (1.0 - uDith) * fr;
    return (f + up) / n;
}

// Peso de una zona tranquila con borde difuminado y tramado (0 fuera, 1 dentro del todo).
float calmIn(vec2 p, vec4 r, vec2 cell) {
    vec2 h = r.zw * 0.5;
    vec2 dv = abs(p - r.xy - h) - h;
    float dd = max(dv.x, dv.y);
    return qz(0.35 - dd / 12.0, 3.0, cell) * step(0.5, r.z);
}

// Lo mismo sin tramado y con margen: para el desplazamiento (1 dentro y 2 unidades de margen, 0 a 8).
float calmSoft(vec2 p, vec4 r) {
    vec2 h = r.zw * 0.5;
    vec2 dv = abs(p - r.xy - h) - h;
    float dd = max(dv.x, dv.y);
    return (1.0 - clamp((dd - 2.0) / 6.0, 0.0, 1.0)) * step(0.5, r.z);
}

float badgeOne(vec2 p, vec3 b) {
    return 1.0 - smoothstep(b.z - 1.0, b.z + 6.0, length(p - b.xy));
}

float badgeIn(vec2 p) {
    return max(badgeOne(p, uBd0), max(badgeOne(p, uBd1), badgeOne(p, uBd2)));
}

// Distancia con signo a un rectangulo redondeado centrado (negativa dentro).
float sdRound(vec2 p, vec2 b, float r) {
    vec2 d = abs(p) - b + vec2(r);
    return min(max(d.x, d.y), 0.0) + length(max(d, vec2(0.0))) - r;
}

vec3 rainbow(float h) {
    return vec3(0.5) + vec3(0.5) * cos(TAU * (vec3(h) + vec3(0.0, 0.33, 0.67)));
}

// Mezcla "pantalla": aclara sin quemar.
vec3 scr(vec3 a, vec3 b) {
    return vec3(1.0) - (vec3(1.0) - a) * (vec3(1.0) - b);
}

// Polvo que flota: una particula por celda, sube a saltos de pixel y titila. Devuelve (nivel 0..1, cruz 0/1).
vec2 dustLayer(vec2 sp, float cs, float spd, float sd, float armP) {
    float scroll = uT * spd;
    vec2 p = vec2(sp.x, sp.y + scroll);
    vec2 id = floor(p / cs);
    vec2 fr = p - id * cs;
    float r1 = hash21(id + vec2(sd, sd * 0.37));
    float r2 = hash21(id * 1.7 + vec2(5.3 + sd));
    float r3 = hash21(id * 2.3 + vec2(9.1 - sd));
    float r4 = hash21(id * 3.1 + vec2(1.7 + sd * 2.0));
    vec2 ctr = vec2(0.12 + 0.76 * r1, 0.12 + 0.76 * r2) * cs;
    ctr.x += sin(uT * (0.35 + r3 * 0.4) + r4 * TAU) * 1.6 * uP;
    vec2 dd = abs(fr - ctr) / uP;
    float life = 0.5 + 0.5 * sin(uT * (0.9 + r3 * 1.6) * mix(1.0, 0.0, uStatic) + r1 * TAU);
    float lvl = step(0.22, life) * 0.45 + step(0.55, life) * 0.30 + step(0.85, life) * 0.25;
    float big = step(armP, r4);
    float core = step(dd.x, 0.5) * step(dd.y, 0.5);
    float arms = (step(dd.x, 0.5) * step(dd.y, 1.5) + step(dd.y, 0.5) * step(dd.x, 1.5)) * big * step(0.55, life);
    float hit = max(core, arms) * step(0.25, fract(r1 * 7.31 + r2 * 3.17));
    return vec2(hit * lvl, big);
}

// Brillo especular del foil: bandas diagonales que barren la carta segun su orientacion.
// Devuelve el valor de la banda (0..1) en la coordenada diagonal s.
float sheen(float s, float w) {
    float b = 0.5 + 0.5 * cos(TAU * s);
    b = b * b;
    b = b * b;
    return w > 0.5 ? b * b : b;
}

// Color "holografico": de azul (h 0) a violeta, magenta y rojo (h 1).
vec3 holoRamp(float h) {
    return rainbow(0.37 - 0.42 * h);
}

// Mapa de color del negativo (luminancia invertida -> noche, anil, violeta, turquesa).
vec3 negRamp(float v) {
    vec3 c0 = vec3(0.04, 0.03, 0.12);
    vec3 c1 = vec3(0.22, 0.12, 0.50);
    vec3 c2 = vec3(0.66, 0.26, 0.78);
    vec3 c3 = vec3(0.50, 0.96, 1.00);
    if (v < 0.36) return mix(c0, c1, v / 0.36);
    if (v < 0.72) return mix(c1, c2, (v - 0.36) / 0.36);
    return mix(c2, c3, (v - 0.72) / 0.28);
}

// Ruido de valor suave (0..1) y fbm de 4 octavas (TINTA).
float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (vec2(3.0) - 2.0 * f);
    float a0 = hash21(i);
    float a1 = hash21(i + vec2(1.0, 0.0));
    float a2 = hash21(i + vec2(0.0, 1.0));
    float a3 = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a0, a1, u.x), mix(a2, a3, u.x), u.y);
}

float fbm(vec2 p) {
    float s = 0.0;
    float amp = 0.5;
    vec2 pp = p;
    for (int i = 0; i < 4; i++) {
        s += amp * vnoise(pp);
        pp = pp * 2.03 + vec2(1.7, 9.2);
        amp *= 0.5;
    }
    return s;
}

// Luz del raton sobre la carta: uMouse = (x, y en 0..1 de la carta, presencia 0..1). Mancha suave de radio ~r (en anchos de carta).
float mouseGlow(vec2 q, float r) {
    vec2 dm = (q - uMouse.xy * uSize) / uSize.x;
    return uMouse.z * exp(-dot(dm, dm) / (r * r));
}

// PETALOS: una capa de petalos que caen (uno como mucho por celda de cs unidades, deterministas por un hash de la celda);
// giran en el plano, se mecen de lado y se voltean (se estrechan). Devuelve (cobertura 0..1, luz 0..1).
vec2 petalLayer(vec2 q0, float cs, float spd, float sd) {
    vec2 p = vec2(q0.x, q0.y - uT * spd);
    vec2 id = floor(p / cs);
    vec2 fr = p - id * cs;
    float r1 = hash21(id + vec2(sd, uSeed * 13.0));
    float r2 = hash21(id * 1.7 + vec2(3.1 + sd, 7.0));
    float r3 = hash21(id * 2.9 + vec2(1.3, sd + 5.0));
    float r4 = hash21(id * 3.7 + vec2(sd * 2.0 + 0.5, 2.9));
    vec2 ctr = vec2(0.30 + 0.40 * r2, 0.30 + 0.40 * r3) * cs;
    ctr.x += sin(uT * (0.7 + r1 * 0.6) + r1 * TAU) * cs * 0.12;
    vec2 lp = fr - ctr;
    float ang = uT * (0.6 + r2 * 0.9) * (r3 < 0.5 ? -1.0 : 1.0) + r1 * TAU;
    float ca = cos(ang);
    float sa = sin(ang);
    lp = vec2(ca * lp.x + sa * lp.y, -sa * lp.x + ca * lp.y);
    float flip = 0.30 + 0.70 * abs(cos(uT * (1.1 + r3) + r2 * TAU));
    float sz = cs * (0.11 + 0.05 * r1);
    vec2 e = lp / vec2(sz * flip, sz * 0.55);
    float dd = length(e);
    float al = (1.0 - smoothstep(0.80, 1.0, dd)) * step(0.42, r4);
    return vec2(al, clamp(1.0 - dd, 0.0, 1.0) * (0.55 + 0.45 * flip));
}

// FICHAS: una capa de fichas de casino que caen girando sobre su eje vertical (se estrechan en horizontal). Circulo de color
// con borde discontinuo blanco; colores rojo, azul, dorado y verde. dens: parte de las celdas con ficha. Devuelve (color, cobertura).
vec4 chipLayer(vec2 q0, float cs, float spd, float sd, float dens) {
    vec2 p = vec2(q0.x, q0.y - uT * spd);
    vec2 id = floor(p / cs);
    vec2 fr = p - id * cs;
    float r1 = hash21(id + vec2(sd * 3.0, uSeed * 17.0));
    float r2 = hash21(id * 1.9 + vec2(2.3, sd + 4.0));
    float r3 = hash21(id * 2.6 + vec2(sd + 7.1, 1.1));
    float r4 = hash21(id * 3.3 + vec2(0.7, sd * 1.5 + 6.0));
    vec2 ctr = vec2(0.30 + 0.40 * r2, 0.30 + 0.40 * r3) * cs;
    ctr.x += sin(uT * (0.5 + r3 * 0.5) + r2 * TAU) * cs * 0.08;
    vec2 lp = fr - ctr;
    float spin = cos(uT * (1.4 + r1 * 1.2) + r4 * TAU);
    float sx = max(abs(spin), 0.12);
    float R = cs * 0.17;
    vec2 e = vec2(lp.x / sx, lp.y) / R;
    float rr = length(e);
    vec3 col = r1 < 0.25 ? vec3(0.86, 0.13, 0.16) : r1 < 0.50 ? vec3(0.16, 0.36, 0.92)
             : r1 < 0.75 ? vec3(0.96, 0.74, 0.20) : vec3(0.12, 0.66, 0.32);
    float a = atan(e.y, e.x + 0.00001);
    float dash = step(0.5, fract(a / TAU * 8.0 + r2)) * step(0.70, rr) * step(rr, 0.88);
    float inner = step(abs(rr - 0.58), 0.04);
    float rim = step(0.90, rr);
    vec3 cc = col * (0.80 + 0.20 * (1.0 - rr));
    cc = mix(cc, vec3(0.97, 0.97, 0.95), max(dash, inner * 0.55));
    cc = mix(cc, col * 0.55, rim);
    cc *= 0.60 + 0.40 * sx;
    float al = (1.0 - smoothstep(0.94, 1.0, rr)) * step(1.0 - dens, r4);
    return vec4(cc, al);
}

vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec4 t = Texel(tex, tc);
    float a = t.a;
    vec3 c = t.rgb / max(a, 0.0001);
    vec2 pc = tc * (uSize + vec2(2.0 * uPad)) - vec2(uPad);

    // rejilla de la ilustracion (los bloques de 3 empiezan en 1) y rejilla del contorno
    // (sin pixelar: las coordenadas son continuas, a la resolucion real del lienzo; los patrones usan la rejilla solo como medida)
    vec2 cell = (pc - vec2(1.0)) / uP;
    vec2 q = pc;
    vec2 pu = q;
    vec2 cellA = pc / uPa;
    vec2 qa = pc;
    float d = sdRound(qa - uSize * 0.5, uSize * 0.5, uRad);
    float inside = step(d, 0.0);
    vec2 pnA = (qa - uSize * 0.5) / (uSize * 0.5);
    float uPer = atan(pnA.y, pnA.x) / TAU + 0.5;    // posicion alrededor del perimetro (0..1)
    vec2 uv = q / uSize;
    vec2 A = uAng;
    float F = uFlow;
    // canto que "mira a la luz" y lobulo del halo: giran con la orientacion y el flujo
    float lightAng = fract(0.62 + A.x * 0.16 - A.y * 0.12 + F * 0.045 + uSeed);

    // zonas donde la luz se atenua (texto, numeros)
    float wgt = 1.0;
    wgt = mix(wgt, uLow.x, calmIn(q, uCalm, cell));
    wgt = mix(wgt, uLow.y, calmIn(q, uCalm2, cell));
    wgt = mix(wgt, 0.62, calmIn(q, uCalm3, cell));
    wgt = mix(wgt, 0.45, badgeIn(q));

    float holoVis = 0.0;

    if (uAmt.x > 0.001) {
        float lumC = dot(c, vec3(0.299, 0.587, 0.114));
        float k = uAmt.x * wgt * (0.78 + 0.32 * uEn);
        // coordenada diagonal comun (unos 50 grados) y una ondulacion lenta para que no sea rigido
        float sd = uv.x * 0.64 + uv.y * 0.77;
        float warp = 0.06 * sin(uv.y * 6.5 - uv.x * 3.0 + F * 0.7);

        if (uStyle < 0.5) {
            // FOIL: lamina plateada y azul. Bandas de reflejo que barren la carta al inclinarse o moverse,
            // con un granulado de anillos (metal cepillado) y el canto encendido del lado de la luz.
            float sw = sd * 1.9 - A.x * 0.80 - A.y * 0.50 - F * 0.17 + warp;
            float bMain = sheen(sw, 1.0);
            float bFine = sheen(sw * 2.7 + 0.37, 0.0);
            vec2 rc = (uv - vec2(0.5) - A * vec2(0.28, 0.20)) * vec2(1.0, 1.4);
            float ring = 0.5 + 0.5 * cos(length(rc) * 46.0 - F * 1.6 - A.x * 2.0);
            float lvl = clamp(bMain * (0.70 + 0.30 * ring) + bFine * 0.45 * ring + 0.10 * ring, 0.0, 1.0);
            // la lamina enfria y aclara un poco la carta (plata), sin perder sus colores
            c = mix(c, vec3(lumC) * vec3(0.78, 0.92, 1.18) + vec3(0.02, 0.05, 0.14), 0.30 * k);
            float lq = qz(lvl * (0.65 + 0.55 * lumC), 5.0, cell);
            vec3 col = mix(vec3(0.12, 0.30, 1.00), vec3(0.40, 0.82, 1.00), clamp((lq - 0.15) / 0.40, 0.0, 1.0));
            col = mix(col, vec3(0.96, 0.99, 1.00), clamp((lq - 0.65) / 0.30, 0.0, 1.0));
            // un filo lavanda a los lados de la banda principal (pelicula del foil)
            float film = clamp(1.0 - abs(bMain - 0.30) / 0.22, 0.0, 1.0);
            c = scr(c, col * (lq * 0.90 * k));
            c = scr(c, vec3(0.75, 0.62, 1.0) * (qz(film, 3.0, cell) * 0.22 * k));
            // destellos: pixeles sueltos encendidos dentro de la banda
            vec2 gid = floor(cell / 2.0);
            float gr = hash21(gid + vec2(uSeed * 31.0, 11.0));
            float tw = 0.5 + 0.5 * sin(uT * (2.2 + gr * 3.0) * (1.0 - uStatic) + gr * TAU + F * 2.0);
            vec2 gc = mod(cell, 2.0);
            float glint = step(0.93, gr) * step(0.70, tw) * step(0.45, bMain) * step(0.8, wgt) * step(gc.x, 0.5) * step(gc.y, 0.5);
            c = scr(c, vec3(0.92, 0.97, 1.0) * (glint * 0.85 * k));
            // filo de luz en el canto que mira a la luz
            float face = 0.5 + 0.5 * cos(TAU * (uPer - lightAng));
            face = face * face * face;
            float edge = (1.0 - clamp(-d / (uPa * 1.4), 0.0, 1.0)) * inside;
            c = scr(c, vec3(0.80, 0.92, 1.0) * (qz(edge * (0.25 + 0.75 * face), 3.0, cellA) * 0.55 * uAmt.x));
        } else if (uStyle < 1.5) {
            // HOLOGRAFICO: pelicula rojo-violeta con una rejilla de rombos. El tono recorre azul, violeta,
            // magenta y rojo segun el angulo, y unas franjas anchas de brillo cruzan la carta al moverla.
            float gu = mod(cell.x + cell.y, 4.0);
            float gv = mod(cell.x - cell.y, 4.0);
            float grid = max(step(gu, 0.5), step(gv, 0.5));
            float knot = step(gu, 0.5) * step(gv, 0.5);
            float hh = 0.5 + 0.5 * sin(TAU * (uv.x * 0.85 - uv.y * 0.55) + A.x * 2.4 - A.y * 1.2 + F * 0.55);
            float hue = fract(hh * 0.85 + uv.y * 0.30 + A.y * 0.25 + F * 0.05);
            hue = abs(hue * 2.0 - 1.0);             // ida y vuelta: sin saltos de color
            hue = floor(hue * 8.0 + 0.5) / 8.0;
            vec3 hc = holoRamp(hue);
            float vs = 0.5 + 0.5 * cos(TAU * (uv.x * 0.75 + uv.y * 1.05 - A.x * 0.75 + A.y * 0.45 - F * 0.14 + warp));
            float vis = 0.22 + 0.78 * vs * vs;
            float lv = qz(vis, 4.0, cell);
            // velo de color en toda la carta (muy suave) y la rejilla encima, mas viva en las franjas
            c = mix(c, scr(c * mix(vec3(1.0), hc, 0.35), hc * 0.60), 0.50 * k * lv);
            c = scr(c, mix(hc, vec3(1.0), 0.25 + 0.45 * knot) * (grid * lv * (0.42 + 0.30 * knot) * k));
            c = scr(c, vec3(1.0, 0.92, 0.96) * (qz(vs * vs * vs, 3.0, cell) * 0.14 * k));
            holoVis = vs;
        } else if (uStyle < 2.5) {
            // POLICROMO: arcoiris saturado que fluye por toda la carta. Cambia el color de la carta conservando
            // su luz (se sigue leyendo el dibujo) y avanza con el giro y el desplazamiento; un reflejo blanco
            // con pelicula irisada barre por encima.
            float hf = uv.x * 0.55 + uv.y * 0.80 + 0.10 * sin(uv.y * 5.5 + uv.x * 4.0 + F * 0.8)
                     + A.x * 0.45 - A.y * 0.30 + F * 0.21;
            float hx = fract(hf) * 12.0;
            float hfl = floor(hx);
            float hq = (hfl + step(bayer(cell), hx - hfl) * uDith) / 12.0;
            vec3 rb = rainbow(hq);
            float lr = dot(rb, vec3(0.299, 0.587, 0.114));
            vec3 cc = clamp(vec3(lumC) + (rb - vec3(lr)) * (0.55 + 0.45 * lumC), 0.0, 1.0);
            c = mix(c, cc, 0.58 * k);
            float sw = sd * 1.5 - A.x * 0.70 - A.y * 0.40 - F * 0.12 + warp;
            float bMain = sheen(sw, 1.0);
            c = scr(c, mix(rainbow(fract(hq + 0.5)), vec3(1.0), 0.55) * (qz(bMain, 4.0, cell) * 0.45 * k));
        } else if (uStyle < 3.5) {
            // ECLIPSE (negativo): los colores se invierten hacia una paleta de noche, violeta y turquesa
            // (como el Negativo de Balatro), nunca en el texto ni en los numeros. Una franja de "corona"
            // dorada cruza la carta con el movimiento y un halo calido recorre el contorno.
            // la caja de texto (pergamino + texto, que ya esta en la imagen) tambien se invierte: el pergamino claro pasa a
            // noche y la tinta oscura a turquesa claro por la rampa (sigue leyendose). Los circulos de numeros quedan fuera.
            // solo el interior de los emblemas de ataque/vida queda sin invertir (antes un círculo más grande dejaba huecos de pergamino)
            float bCore = max(1.0 - smoothstep(uBd1.z - 9.0, uBd1.z - 4.0, length(q - uBd1.xy)),
                              1.0 - smoothstep(uBd2.z - 9.0, uBd2.z - 4.0, length(q - uBd2.xy)));
            float wnTxt = calmIn(q, uCalm, cell) * (1.0 - uStats * bCore);
            // la franja del tipo tambien se invierte, a juego con la caja de texto
            float wtxt = max(wnTxt, calmIn(q, uCalm3, cell)) * uTxtInv;
            // solo lo opaco de la carta: la sombra suave del marco (semitransparente) sigue oscura y no asoma clara por detrás
            float wn = max(clamp((wgt - 0.62) / 0.33, 0.0, 1.0), wtxt) * uAmt.x * smoothstep(0.55, 0.92, a);
            vec3 inv = vec3(1.0) - c;
            float li = 1.0 - lumC;
            vec3 nm = negRamp(li * (0.55 + 0.45 * li));
            vec3 ng = mix(inv * 0.85, nm, 0.70);
            // texto: rampa de mas contraste (pergamino -> noche, tinta -> turquesa claro) para que se lea bien
            ng = mix(ng, negRamp(smoothstep(0.18, 0.62, li)), wtxt);
            float sw = sd * 1.4 - A.x * 0.65 - A.y * 0.40 - F * 0.10 + warp;
            float bMain = sheen(sw, 1.0);
            c = mix(c, ng, wn * mix(0.92, 1.0, wtxt));
            c = scr(c, vec3(1.0, 0.82, 0.50) * (qz(bMain, 4.0, cell) * 0.60 * k));
            c = scr(c, vec3(0.45, 0.95, 1.0) * (qz(clamp(1.0 - abs(bMain - 0.25) / 0.18, 0.0, 1.0), 3.0, cell) * 0.22 * k));
            float w1 = 0.5 + 0.5 * cos(TAU * (uPer - lightAng));
            w1 = w1 * w1;
            float w2 = 0.5 + 0.5 * cos(TAU * (uPer * 2.0 - uT * 0.05 - uSeed - F * 0.06));
            w2 = w2 * w2;
            float lobes = 0.22 + 0.78 * max(w1 * (0.55 + 0.45 * uEn), w2 * 0.75);
            float rg = (1.0 - clamp(-d / 22.0, 0.0, 1.0)) * inside;
            rg = rg * rg;
            float lvr = qz(rg * lobes, 5.0, cellA);
            c = scr(c, vec3(1.0, 0.86, 0.58) * (lvr * 0.80 * uAmt.x));
            float ln = (1.0 - clamp(-d / (uPa * 1.6), 0.0, 1.0)) * inside;
            c = scr(c, vec3(1.0, 0.95, 0.80) * (qz(ln * lobes, 3.0, cellA) * 0.65 * uAmt.x));
        } else if (uStyle < 4.5) {
            // PAN DE ORO: la carta se dora (conserva su luz, se sigue leyendo el dibujo) y un martillado de cupulas
            // (filas desplazadas, una cada 4 pixeles) atrapa la luz por el lado que mira a ella; una banda calida barre
            // la carta al moverla y algun golpe destella.
            float gl = clamp((lumC - 0.5) * 1.25 + 0.55, 0.0, 1.0);
            vec3 gLo = vec3(0.30, 0.13, 0.03);
            vec3 gMd = vec3(0.93, 0.58, 0.12);
            vec3 gHi = vec3(1.00, 0.95, 0.70);
            vec3 gt = gl < 0.45 ? mix(gLo, gMd, gl / 0.45) : mix(gMd, gHi, (gl - 0.45) / 0.55);
            c = mix(c, gt + (c - vec3(lumC)) * 0.18, 0.78 * k);
            vec2 hc = cell / 5.0;
            hc.x += mod(floor(hc.y), 2.0) * 0.5;
            vec2 hid = floor(hc);
            vec2 hf = fract(hc) - vec2(0.5);
            hf += (vec2(hash21(hid * 1.3 + vec2(uSeed)), hash21(hid * 2.1 + vec2(3.0))) - vec2(0.5)) * 0.30;
            vec2 L = vec2(cos(TAU * lightAng), sin(TAU * lightAng));
            float shade = clamp(dot(hf, L) * 1.7, -1.0, 1.0);
            float sw = sd * 1.7 - A.x * 0.75 - A.y * 0.45 - F * 0.15 + warp;
            float bMain = sheen(sw, 1.0);
            float bWide = sheen(sw * 0.5 + 0.25, 0.0);
            float lit = clamp(0.5 + 0.5 * shade, 0.0, 1.0) * (0.15 + 0.85 * bMain) + 0.25 * bWide * (0.6 + 0.4 * shade);
            float lq = qz(clamp(lit, 0.0, 1.0), 4.0, cell);
            vec3 gc = mix(vec3(1.0, 0.66, 0.22), vec3(1.0, 0.98, 0.86), clamp((lq - 0.45) / 0.5, 0.0, 1.0));
            c = scr(c, gc * (lq * 0.85 * k));
            c *= 1.0 - 0.12 * k * qz(clamp(-shade, 0.0, 1.0), 2.0, cell) * (1.0 - bMain);
            // destellos: la cima de algun golpe, dentro de la banda
            float gr = hash21(hid + vec2(uSeed * 23.0, 5.0));
            float tw = 0.5 + 0.5 * sin(uT * (1.8 + gr * 2.5) * (1.0 - uStatic) + gr * TAU + F * 2.2);
            float top = step(length(hf - L * 0.18), 0.16);
            c = scr(c, vec3(1.0, 0.98, 0.86) * (step(0.86, gr) * step(0.62, tw) * step(0.40, bMain) * top * step(0.8, wgt) * 0.95 * k));
            // canto dorado encendido del lado de la luz
            float face = 0.5 + 0.5 * cos(TAU * (uPer - lightAng));
            face = face * face;
            float edge = (1.0 - clamp(-d / (uPa * 1.4), 0.0, 1.0)) * inside;
            c = scr(c, vec3(1.0, 0.82, 0.42) * (qz(edge * (0.35 + 0.65 * face), 3.0, cellA) * 0.60 * uAmt.x));
        } else if (uStyle < 5.5) {
            // ESCARCHA: la carta se enfria (hielo palido) y se cubre de facetas triangulares de cristal; cada faceta
            // refleja segun el angulo, los cantos de las facetas brillan al pasar la luz, la escarcha crece desde
            // el borde y algun copo titila.
            c = mix(c, vec3(lumC) * vec3(0.82, 0.96, 1.10) + vec3(0.05, 0.09, 0.15), 0.40 * k);
            vec2 fc = cell / 8.0;
            vec2 fid = floor(fc);
            vec2 ff = fract(fc);
            float fo = step(0.5, hash21(fid + vec2(7.0, uSeed * 19.0)));
            float side = fo > 0.5 ? step(ff.x, ff.y) : step(ff.x + ff.y, 0.875);
            float fct = hash21(fid * 1.7 + vec2(side * 3.1, 1.0 + side));
            float fl = 0.5 + 0.5 * cos(TAU * (fct + A.x * 0.45 - A.y * 0.35 + F * 0.08));
            fl = fl * fl;
            float sw = sd * 1.6 - A.x * 0.70 - A.y * 0.45 - F * 0.13 + warp;
            float bMain = sheen(sw, 0.0);
            float lvl = clamp(fl * (0.10 + 0.90 * bMain) + 0.08 * bMain, 0.0, 1.0);
            float lq = qz(lvl, 4.0, cell);
            vec3 ic = mix(vec3(0.12, 0.30, 0.70), vec3(0.45, 0.90, 1.00), clamp(lq / 0.55, 0.0, 1.0));
            ic = mix(ic, vec3(0.94, 0.99, 1.00), clamp((lq - 0.60) / 0.35, 0.0, 1.0));
            c = scr(c, ic * (lq * 0.62 * k));
            // cantos de las facetas (rejilla y diagonal), encendidos donde da la luz
            float onGrid = max(step(ff.x, 0.03), step(ff.y, 0.03));
            float onDiag = fo > 0.5 ? step(abs(ff.x - ff.y), 0.03) : step(abs(ff.x + ff.y - 0.875), 0.03);
            float ln = max(onGrid, onDiag) * step(0.8, wgt);
            c = scr(c, vec3(0.85, 0.97, 1.0) * (ln * qz(bMain * fl, 2.0, cell) * 0.50 * k));
            // escarcha que crece desde el borde (quieta, en pixeles sueltos y mas densa junto al canto)
            float near = clamp(1.0 - (-d) / 30.0, 0.0, 1.0) * inside;
            float fr = step(1.0 - near * near * 0.85, hash21(floor(cellA) * 0.93 + vec2(uSeed * 41.0, 2.0)));
            c = mix(c, vec3(0.90, 0.98, 1.0), fr * 0.80 * uAmt.x * step(0.55, wgt));
            // copos: cruz de 5 pixeles con aspas en diagonal que titila dentro de la banda
            float cs = uP * 11.0;
            vec2 sc2 = floor(pc / cs);
            float r1 = hash21(sc2 + vec2(uSeed * 29.0, 8.0));
            vec2 cq = (sc2 + vec2(0.3) + vec2(0.4) * vec2(hash21(sc2 * 1.9), hash21(sc2 * 2.7))) * cs;
            vec2 dd = abs(q - cq) / uP;
            float life = fract(uT * 0.25 * (1.0 - uStatic) + r1);
            float on = step(life, 0.22) * step(0.86, r1);
            float flake = max(step(dd.x, 0.5) * step(dd.y, 1.5), step(dd.y, 0.5) * step(dd.x, 1.5));
            flake = max(flake, step(abs(dd.x - 1.0), 0.5) * step(abs(dd.y - 1.0), 0.5) * step(life, 0.18));
            c = mix(c, vec3(0.96, 1.0, 1.0), flake * on * step(0.95, wgt) * 0.92 * step(0.001, uAmt.w));
        } else if (uStyle < 6.5) {
            // AURORA: la carta se oscurece como un cielo de noche y dos cortinas de aurora (verde que sube a violeta,
            // turquesa que sube a azul) ondulan de lado a lado con estrias verticales; se mueven con la carta.
            vec3 night = c * vec3(0.52, 0.60, 0.86) + vec3(0.01, 0.02, 0.07);
            c = mix(c, night, 0.48 * k);
            float xx = q.x / uSize.x;
            float yy = q.y / uSize.y;
            float t2 = F * 0.40 + A.x * 0.35;
            float b1 = 0.46 + 0.10 * sin(xx * 5.0 + t2 * 1.3) + 0.05 * sin(xx * 13.0 - t2 * 2.1 + uSeed * 6.0) + A.y * 0.05;
            float b2 = 0.30 + 0.07 * sin(xx * 4.0 - t2 * 1.1 + 2.0) + 0.04 * sin(xx * 11.0 + t2 * 1.7 + 1.0) + A.y * 0.04;
            float h1 = (b1 - yy) / 0.30;
            float h2 = (b2 - yy) / 0.22;
            float cu1 = yy <= b1 ? pow(clamp(1.0 - h1, 0.0, 1.0), 1.6) : clamp(1.0 - (yy - b1) / 0.025, 0.0, 1.0);
            float cu2 = yy <= b2 ? pow(clamp(1.0 - h2, 0.0, 1.0), 1.6) : clamp(1.0 - (yy - b2) / 0.025, 0.0, 1.0);
            float rays1 = 0.50 + 0.50 * sin(xx * 58.0 + sin(xx * 9.0 + t2) * 3.0 + t2 * 2.0);
            float rays2 = 0.50 + 0.50 * sin(xx * 46.0 - sin(xx * 7.0 - t2) * 2.5 - t2 * 1.6 + 1.3);
            float i1 = qz(cu1 * (0.35 + 0.65 * rays1), 4.0, cell);
            float i2 = qz(cu2 * (0.35 + 0.65 * rays2), 4.0, cell);
            vec3 col1 = mix(vec3(0.22, 1.00, 0.52), vec3(0.86, 0.32, 1.00), clamp(h1, 0.0, 1.0));
            vec3 col2 = mix(vec3(0.20, 0.90, 1.00), vec3(0.36, 0.36, 1.00), clamp(h2, 0.0, 1.0));
            float ka = k * (0.80 + 0.25 * uEn);
            c = scr(c, col2 * (i2 * 0.62 * ka));
            c = scr(c, col1 * (i1 * 0.78 * ka));
            // estrellas: pixeles sueltos que titilan en lo mas oscuro
            float st = hash21(floor(cell) * 0.71 + vec2(uSeed * 13.0, 9.0));
            float tw = 0.5 + 0.5 * sin(uT * (1.2 + st * 3.0) * (1.0 - uStatic) + st * 40.0);
            float dark = step(dot(c, vec3(0.333)), 0.32);
            c = mix(c, vec3(1.0, 0.97, 0.90), step(0.985, st) * step(0.45, tw) * dark * step(0.95, wgt) * 0.90 * uAmt.x);
            // canto verde suave
            float edge = (1.0 - clamp(-d / (uPa * 1.6), 0.0, 1.0)) * inside;
            float face = 0.5 + 0.5 * cos(TAU * (uPer - lightAng));
            c = scr(c, mix(vec3(0.25, 1.0, 0.60), vec3(0.70, 0.40, 1.0), face) * (qz(edge * (0.30 + 0.70 * face), 3.0, cellA) * 0.50 * uAmt.x));
        } else if (uStyle < 7.5) {
            // VIDRIERA: la carta se parte en vidrios de colores (celdas de Voronoi en la rejilla de pixeles) unidos por
            // plomo; la luz los atraviesa y cada vidrio se enciende segun el angulo, con una banda clara que barre.
            vec2 gp = cell / 9.0;
            vec2 gi = floor(gp);
            vec2 gf = gp - gi;
            float d1 = 8.0;
            float d2 = 8.0;
            vec2 bid = gi;
            for (int j = -1; j <= 1; j++) {
                for (int i = -1; i <= 1; i++) {
                    vec2 o = vec2(float(i), float(j));
                    vec2 id = gi + o;
                    vec2 pt = o + vec2(0.15) + 0.70 * vec2(hash21(id + vec2(uSeed * 7.0, 1.0)), hash21(id * 1.9 + vec2(4.0, uSeed * 3.0)));
                    float dd = length(pt - gf);
                    if (dd < d1) { d2 = d1; d1 = dd; bid = id; }
                    else if (dd < d2) { d2 = dd; }
                }
            }
            float jh = hash21(bid * 1.31 + vec2(2.0, uSeed * 11.0));
            vec3 jw = jh < 0.17 ? vec3(0.95, 0.16, 0.26) : jh < 0.34 ? vec3(1.00, 0.62, 0.14) : jh < 0.50 ? vec3(0.16, 0.86, 0.44)
                    : jh < 0.67 ? vec3(0.18, 0.42, 1.00) : jh < 0.84 ? vec3(0.72, 0.28, 0.96) : vec3(0.12, 0.82, 0.86);
            // solo en la ilustracion y el marco (nunca en el texto ni los numeros), y sin tapar el dibujo: el color del
            // vidrio tine poco y sobre todo donde pasa la luz
            float wn = clamp((wgt - 0.62) / 0.33, 0.0, 1.0) * uAmt.x;
            float sw = sd * 1.3 - A.x * 0.60 - A.y * 0.40 - F * 0.10 + warp;
            float bMain = sheen(sw, 0.0);
            float lit = 0.5 + 0.5 * cos(TAU * (jh * 1.7 + A.x * 0.35 - A.y * 0.25 + F * 0.07));
            float glow = lit * (0.25 + 0.75 * bMain);
            vec3 glass = c * (jw * 0.9 + vec3(0.25));
            c = mix(c, glass, (0.16 + 0.38 * glow * bMain + 0.10 * glow) * wn);
            c = scr(c, mix(jw, vec3(1.0), 0.35) * (qz(glow * bMain, 4.0, cell) * 0.55 * k * wn));
            // plomo fino entre vidrios, solo donde pasa la banda de luz (se intuye, no cuadricula la carta)
            float lead = step(d2 - d1, 0.05) * wn;
            c = mix(c, vec3(0.07, 0.06, 0.09), lead * (0.12 + 0.50 * bMain));
            c = scr(c, vec3(0.80, 0.82, 0.90) * (lead * qz(bMain, 2.0, cell) * 0.40 * k));
            // luz que entra: un pixel brillante en el centro de algun vidrio
            float cen = step(d1, 0.09) * step(0.72, hash21(bid + vec2(9.0, uSeed)));
            float tw = 0.5 + 0.5 * sin(uT * 2.0 * (1.0 - uStatic) + jh * TAU + F * 1.5);
            c = scr(c, vec3(1.0, 0.98, 0.92) * (cen * step(0.5, tw) * step(0.9, wgt) * 0.85 * k));
            // canto: marco de plomo con brillo de color
            float edge = (1.0 - clamp(-d / (uPa * 1.4), 0.0, 1.0)) * inside;
            c = mix(c, vec3(0.08, 0.07, 0.10), edge * 0.5 * uAmt.x);
            float face = 0.5 + 0.5 * cos(TAU * (uPer - lightAng));
            c = scr(c, rainbow(uPer + F * 0.05) * (qz(edge * face * face, 3.0, cellA) * 0.55 * uAmt.x));
        } else if (uStyle < 8.5) {
            // TINTA: vetas de tinta violeta que fluyen despacio (fbm con el dominio deformado por otro fbm), con un filo
            // dorado fino donde cambia la veta; laten suave y, con el raton cerca, se enciende una mancha de luz violeta.
            vec2 p = uv * vec2(3.0, 4.2) + vec2(uSeed * 7.0, uSeed * 3.0);
            float tt = uT * 0.06 + F * 0.05;
            vec2 dw = vec2(fbm(p + vec2(tt, 0.0)), fbm(p + vec2(5.2, 1.3) - vec2(0.0, tt)));
            float n = fbm(p + 2.2 * dw + A * 0.30 + vec2(tt * 0.5, 0.0));
            float vb = n * 7.0;
            float vf = fract(vb);
            float vh = hash21(vec2(floor(vb), uSeed * 5.0));
            float pulse = 0.5 + 0.5 * sin(uT * 1.6 + n * 6.0);
            vec3 inkCol = mix(vec3(0.16, 0.05, 0.34), vec3(0.62, 0.30, 1.00), smoothstep(0.10, 0.90, vf));
            inkCol = mix(inkCol, vec3(0.42, 0.18, 0.86), 0.35 * vh);
            c = mix(c, vec3(lumC) * vec3(0.78, 0.64, 1.08) + inkCol * 0.30, 0.42 * k);
            c = scr(c, inkCol * (vf * vf * 0.50 * k * (0.80 + 0.20 * pulse)));
            float ev = min(vf, 1.0 - vf);
            float gold = 1.0 - smoothstep(0.015, 0.060, ev);
            c = scr(c, vec3(1.0, 0.80, 0.38) * (gold * 0.70 * k * (0.70 + 0.30 * pulse)));
            float ml = mouseGlow(q, 0.26);
            c = scr(c, vec3(0.70, 0.45, 1.0) * (ml * 0.55 * uAmt.x * (0.55 + 0.45 * wgt)));
            // canto violeta con brillo dorado del lado de la luz
            float edge = (1.0 - clamp(-d / (uPa * 1.4), 0.0, 1.0)) * inside;
            float face = 0.5 + 0.5 * cos(TAU * (uPer - lightAng));
            c = scr(c, mix(vec3(0.55, 0.30, 1.0), vec3(1.0, 0.82, 0.45), face * face) * (edge * (0.35 + 0.65 * face) * 0.55 * uAmt.x));
        } else if (uStyle < 9.5) {
            // GRABADO: lineas finas onduladas horizontales, como un billete grabado (guilloche, dos familias que se cruzan),
            // plateadas; una franja de luz plateada barre la carta y sigue la inclinacion del raton; las lineas cercanas a la luz
            // brillan mas.
            c = mix(c, vec3(lumC) * vec3(0.92, 0.95, 1.02) + vec3(0.03), 0.30 * k);
            float yy1 = q.y + 2.2 * sin(q.x * 0.090 + uSeed * 6.0) + 1.4 * sin(q.x * 0.230 - q.y * 0.050);
            float yy2 = q.y - 2.2 * sin(q.x * 0.090 + 1.6 + uSeed * 6.0) + 1.1 * sin(q.x * 0.170 + q.y * 0.040 + 2.0);
            float per = 4.0 * max(1.0, 1.6 / max(uPx, 0.1));   // separacion de las lineas (mas abiertas en cartas pequenas: sin muare)
            float l1 = smoothstep(0.34, 0.48, abs(fract(yy1 / per) - 0.5));
            float l2 = smoothstep(0.36, 0.49, abs(fract(yy2 / per + 0.5) - 0.5));
            float lines = max(l1, l2 * 0.60);
            float slope = 0.35 + uTilt.x * 0.50 + A.x * 0.10;
            float s = uv.y + (uv.x - 0.5) * slope;
            float pos = -0.30 + 1.60 * fract(uT * 0.09 + uSeed);
            pos = mix(pos, uMouse.y + (uMouse.x - 0.5) * slope, uMouse.z * 0.70) + A.y * 0.06;
            float bz = (s - pos) / 0.13;
            float band = exp(-bz * bz);
            c *= 1.0 - 0.16 * lines * (1.0 - band) * k;
            c = mix(c, c * 0.82 + vec3(0.10, 0.11, 0.13), band * 0.30 * k);
            c = scr(c, vec3(0.86, 0.90, 0.98) * (lines * (0.24 + 1.10 * band) * k));
            c = scr(c, vec3(0.90, 0.94, 1.0) * (band * 0.30 * k));
            // canto plateado
            float edge = (1.0 - clamp(-d / (uPa * 1.4), 0.0, 1.0)) * inside;
            float face = 0.5 + 0.5 * cos(TAU * (uPer - lightAng));
            c = scr(c, vec3(0.86, 0.90, 0.98) * (edge * (0.30 + 0.70 * face * face) * 0.55 * uAmt.x));
        } else if (uStyle < 10.5) {
            // ESCAMAS: escamas semicirculares en filas desplazadas (escamas de dragon: la fila de arriba tapa la de abajo),
            // tornasoladas: el tono cambia en ola por la carta con el tiempo; brillan mas cerca del raton.
            vec2 gp = q / (uP * 5.0);
            float row = floor(gp.y * 2.0);
            float found = 0.0;
            vec2 sid = vec2(0.0);
            vec2 sloc = vec2(0.0);
            for (int i = 0; i < 3; i++) {
                float rr = row - 1.0 + float(i);
                float off = 0.5 * mod(rr, 2.0);
                float col = floor(gp.x - off + 0.5);
                vec2 dv = gp - vec2(col + off, rr * 0.5);
                if (found < 0.5 && length(dv) < 0.56) {
                    found = 1.0;
                    sid = vec2(col, rr);
                    sloc = dv;
                }
            }
            float sl = length(sloc);
            float rim = 1.0 - smoothstep(0.0, 0.07, 0.56 - sl);
            float sh = clamp(0.5 + sloc.y * 0.9, 0.0, 1.0);
            float hue = fract(uv.x * 0.6 + uv.y * 0.9 - uT * 0.08 + hash21(sid + vec2(uSeed * 9.0, 4.0)) * 0.08 + A.x * 0.20 + F * 0.05);
            vec3 irid = mix(rainbow(hue), vec3(0.40, 0.90, 0.80), 0.25);
            float near = mouseGlow(q, 0.32);
            c = mix(c, vec3(lumC) * irid * 1.20 + (c - vec3(lumC)) * 0.30, 0.26 * k);
            c = scr(c, irid * ((0.12 + 0.30 * sh * sh + 0.55 * near * sh) * k));
            c *= 1.0 - 0.25 * rim * k;
            c = scr(c, mix(irid, vec3(1.0), 0.50) * (rim * (0.15 + 0.60 * near) * k));
            // canto tornasolado
            float edge = (1.0 - clamp(-d / (uPa * 1.4), 0.0, 1.0)) * inside;
            float face = 0.5 + 0.5 * cos(TAU * (uPer - lightAng));
            c = scr(c, rainbow(fract(uPer + hue)) * (edge * (0.30 + 0.70 * face) * 0.50 * uAmt.x));
        } else if (uStyle < 11.5) {
            // PETALOS: petalos rosas (elipses) que caen girando y meciendose, deterministas por celda (dos capas de distinto
            // tamano y velocidad), con un leve brillo rosa general. En el texto se ven menos para que se pueda leer.
            c = mix(c, c * vec3(1.06, 0.94, 1.00) + vec3(0.04, 0.0, 0.02), 0.35 * k);
            c = scr(c, vec3(1.0, 0.55, 0.75) * (0.10 * k));
            vec2 pA = petalLayer(q, 40.0, 14.0, 0.0);
            vec2 pB = petalLayer(q + vec2(19.0, 7.0), 28.0, 9.0, 5.0);
            float rd = clamp((wgt - 0.30) / 0.60, 0.0, 1.0) * uAmt.x;
            vec3 pcB = mix(vec3(0.96, 0.48, 0.66), vec3(1.0, 0.82, 0.90), pB.y);
            c = mix(c, pcB, pB.x * 0.70 * rd);
            vec3 pcA = mix(vec3(1.0, 0.55, 0.72), vec3(1.0, 0.88, 0.93), pA.y);
            c = mix(c, pcA, pA.x * 0.85 * rd);
            // canto rosa
            float edge = (1.0 - clamp(-d / (uPa * 1.4), 0.0, 1.0)) * inside;
            float face = 0.5 + 0.5 * cos(TAU * (uPer - lightAng));
            c = scr(c, vec3(1.0, 0.62, 0.80) * (edge * (0.30 + 0.70 * face) * 0.50 * uAmt.x));
        } else if (uStyle < 12.5) {
            // AZULEJOS: mosaico de azulejos cuadrados con borde azul y un circulo dentro, que se revela en una onda circular
            // desde el centro (o desde el raton) y se vuelve a esconder, en bucle (6 s): un anillo de azulejos que se abre.
            float ts = 30.0;
            vec2 tid = floor(q / ts);
            vec2 tf = q / ts - tid;
            vec2 org = mix(uSize * 0.5, uMouse.xy * uSize, uMouse.z);
            float ph = fract(uT / 6.0 + uSeed);
            float dt = length((tid + vec2(0.5)) * ts - org) / uSize.y;
            float wave = ph * 1.7 - dt;
            float on = smoothstep(0.0, 0.10, wave) * (1.0 - smoothstep(0.55, 0.70, wave));
            float sq = max(abs(tf.x - 0.5), abs(tf.y - 0.5));
            float hw = 0.47 * on;
            float inTile = 1.0 - smoothstep(hw - 0.015, hw, sq);
            float border = inTile * smoothstep(hw - 0.085, hw - 0.065, sq);
            float cr = length(tf - vec2(0.5));
            float ring = inTile * (1.0 - smoothstep(0.025, 0.045, abs(cr - 0.26 * on)));
            float dot0 = inTile * (1.0 - smoothstep(0.05, 0.07, cr)) * step(0.5, on);
            c = mix(c, c * vec3(0.80, 0.90, 1.10) + vec3(0.06, 0.08, 0.14), inTile * 0.30 * k);
            c = mix(c, vec3(0.16, 0.36, 0.90), border * 0.65 * k);
            c = mix(c, vec3(0.30, 0.55, 1.00), max(ring, dot0) * 0.55 * k);
            // brillo en el frente de la onda (continuo, no por azulejo)
            float fz = (ph * 1.7 - length(q - org) / uSize.y - 0.05) / 0.06;
            c = scr(c, vec3(0.60, 0.80, 1.0) * (exp(-fz * fz) * 0.40 * k));
            // canto azul
            float edge = (1.0 - clamp(-d / (uPa * 1.4), 0.0, 1.0)) * inside;
            float face = 0.5 + 0.5 * cos(TAU * (uPer - lightAng));
            c = scr(c, vec3(0.35, 0.60, 1.0) * (edge * (0.30 + 0.70 * face) * 0.55 * uAmt.x));
        } else {
            // FICHAS: tapete verde oscuro de casino (la carta pasa a tonos de fieltro, mas fuerte en el marco que en la
            // ilustracion) con un dibujo sutil de rombos dorados y una luz que lo recorre; encima caen fichas de casino
            // girando sobre su eje (dos capas).
            float artIn = calmSoft(q, uArt);
            vec3 felt = mix(vec3(0.02, 0.14, 0.07), vec3(0.12, 0.46, 0.24), lumC);
            felt += vec3(0.0, 0.03, 0.015) * (hash21(floor(q) + vec2(uSeed * 3.0)) - 0.5);
            c = mix(c, felt, mix(0.85, 0.26, artIn) * k);
            float dg1 = abs(fract((q.x + q.y) / 14.0) - 0.5);
            float dg2 = abs(fract((q.x - q.y) / 14.0) - 0.5);
            float dia = max(smoothstep(0.43, 0.49, dg1), smoothstep(0.43, 0.49, dg2));
            float s = uv.x * 0.6 + uv.y * 0.8;
            float pos = fract(uT * 0.07 + uSeed) * 2.2 - 0.6 + A.x * 0.05;
            float lz = (s - pos) / 0.18;
            float light = exp(-lz * lz);
            c = scr(c, vec3(0.85, 0.66, 0.25) * (dia * (0.10 + 0.40 * light) * k * (1.0 - 0.6 * artIn)));
            c = scr(c, vec3(0.50, 0.90, 0.60) * (light * 0.12 * k));
            float rd = clamp((wgt - 0.30) / 0.60, 0.0, 1.0) * uAmt.x;
            vec4 chB = chipLayer(q + vec2(23.0, 11.0), 40.0, 10.0, 4.0, 0.22);
            c = mix(c, chB.rgb, chB.a * 0.75 * rd);
            vec4 chA = chipLayer(q, 58.0, 16.0, 0.0, 0.38);
            c = mix(c, chA.rgb, chA.a * 0.92 * rd);
            // canto dorado
            float edge = (1.0 - clamp(-d / (uPa * 1.4), 0.0, 1.0)) * inside;
            float face = 0.5 + 0.5 * cos(TAU * (uPer - lightAng));
            c = scr(c, vec3(1.0, 0.80, 0.40) * (edge * (0.30 + 0.70 * face * face) * 0.55 * uAmt.x));
        }
    }

    // CHISPAS (holografico): pixeles sueltos que titilan donde da la luz y alguna estrellita en cruz
    if (uAmt.w > 0.5 && uAmt.x > 0.001 && uStyle > 0.5 && uStyle < 1.5) {
        float vis = holoVis;
        float tw = floor(uT * 5.0 * (1.0 - uStatic) + 4.0);
        float rr = hash21(floor(cell) * 1.31 + vec2(tw * 0.61, uSeed * 17.0));
        float rr2 = hash21(floor(cell) * 0.77 + vec2(11.0 + tw * 0.13, 3.0));
        float px = step(1.0 - 0.010 * vis, rr) * step(0.95, wgt);
        vec3 pcol = mix(rainbow(rr2), vec3(1.0), 0.55);
        c = mix(c, pcol, px * 0.92);
        // estrellitas en cruz, escasas
        float cs = uP * 9.0;
        vec2 sc2 = floor(pc / cs);
        float r1 = hash21(sc2 + vec2(uSeed * 31.0));
        float r2 = hash21(sc2 * 1.7 + vec2(5.3));
        float r3 = hash21(sc2 * 2.3 + vec2(9.1));
        float r4 = hash21(sc2 * 3.1 + vec2(1.7));
        vec2 ctr = (sc2 + vec2(0.32) + vec2(0.36) * vec2(r2, r3)) * cs;
        vec2 cq = ctr;
        vec2 dd = abs(q - cq) / uP;
        float life = fract(uT * 0.22 + r1);
        float tri = clamp(1.0 - abs(life / 0.16 - 1.0), 0.0, 1.0) * step(life, 0.32);
        float armL = step(0.6, tri);
        float sh = step(dd.y, 0.5) * step(dd.x, armL + 0.5);
        float sv = step(dd.x, 0.5) * step(dd.y, armL + 0.5);
        float star = max(sh, sv) * step(0.25, tri) * step(0.60, r4) * step(0.95, wgt) * step(0.25, vis);
        c = mix(c, vec3(1.0, 0.98, 0.92), star * 0.92);
    }

    // POLVO DE ESTRELLAS (eclipse): particulas doradas que flotan sobre la ilustracion
    if (uAmt.w > 0.5 && uAmt.x > 0.001 && uStyle > 2.5 && uStyle < 3.5) {
        vec2 sp = q - vec2(1.0);
        vec2 dA = dustLayer(sp, 33.0, 7.0, 0.0, 0.80);
        vec2 dB = dustLayer(sp + vec2(17.0, 31.0), 48.0, 4.0, 7.0, 0.55);
        float lv = max(dA.x, dB.x);
        float artW = calmIn(q, uArt, cell) * step(0.95, wgt);
        vec3 g1 = vec3(0.86, 0.60, 0.22);
        vec3 g2 = vec3(1.0, 0.82, 0.38);
        vec3 g3 = vec3(1.0, 0.96, 0.78);
        vec3 dcol = lv > 0.85 ? g3 : (lv > 0.5 ? g2 : g1);
        c = mix(c, dcol, step(0.05, lv) * artW * (0.55 + 0.45 * lv));
    }

    // FULL ART: barrido de luz lento y suave
    if (uAmt.y > 0.001) {
        float s = (pu.x / uSize.x) * 0.55 + (pu.y / uSize.y) * 0.85 + uTilt.x * 0.10;
        float pos = -0.4 + uPh.w * 3.0;
        float core = 1.0 - clamp(abs(s - pos) / 0.20, 0.0, 1.0);
        float lv = qz(core, 3.0, cell);
        float wsw = mix(1.0, 0.35, calmIn(q, uCalm, cell));
        c += vec3(1.0, 0.92, 0.78) * (lv * 0.26 * uAmt.y * wsw * (1.0 - 0.25 * uAmt.x));
    }

    c = clamp(c, 0.0, 1.0);
    vec4 res = vec4(c * a, a);

    // ECLIPSE: el halo que asomaba por fuera de la carta, quitado (nada alrededor de las cartas)
    if (false) {
        float w1 = 0.5 + 0.5 * cos(TAU * (uPer - lightAng));
        w1 = w1 * w1;
        float w2 = 0.5 + 0.5 * cos(TAU * (uPer * 2.0 - uT * 0.05 - uSeed - F * 0.06));
        w2 = w2 * w2;
        float lobes = 0.22 + 0.78 * max(w1 * (0.55 + 0.45 * uEn), w2 * 0.75);
        float gl = clamp(1.0 - d / (uPa * 3.6), 0.0, 1.0);
        float lvo = qz(gl * gl * lobes, 4.0, cellA);
        float ao = lvo * 0.62 * uAmt.x;
        res.rgb = res.rgb + vec3(1.0, 0.84, 0.52) * ao * (1.0 - a);
        res.a = a + ao * (1.0 - a);
    }

    // ARCANO: contorno de energia alrededor del borde
    if (uAmt.z > 0.001 && d > -uPa * 3.0) {
        float ang = atan(qa.y - uSize.y * 0.5, qa.x - uSize.x * 0.5 + 0.37);
        float e1 = sin(ang * 3.0 + TAU * uPh.z + uSeed * 6.0);
        float e2 = sin(ang * 5.0 - TAU * uPh.x + uSeed * 17.0);
        float w01 = 0.5 + 0.5 * (0.6 * e1 + 0.4 * e2);
        w01 = w01 * w01 * (3.0 - 2.0 * w01);
        float jit = hash21(floor(cellA) + vec2(uPh2.y));
        float reach = (1.0 + 2.5 * w01) * (1.0 + (jit - 0.5) * 0.5 * (1.0 - uStatic));
        reach = min(reach, 3.5) * uPa;
        float glow = clamp(1.0 - max(d, 0.0) / reach, 0.0, 1.0);
        float lvl = qz(glow * (0.55 + 0.45 * w01), 4.0, cellA);
        float aa = 0.0;   // sin contorno por fuera de la carta: solo queda el borde interior
        vec3 acol = mix(uAuraCol * vec3(1.0, 0.92, 0.85), vec3(1.0, 0.96, 0.78), lvl * w01 * 0.6);
        // un borde interior apenas encendido
        float rimIn = (1.0 - clamp(-d / (uPa * 2.0), 0.0, 1.0)) * step(d, 0.0);
        vec3 inner = uAuraCol * (rimIn * 0.14 * uAmt.z * (0.4 + 0.6 * w01));
        res.rgb = clamp(res.rgb + inner * a, 0.0, 1.0);
        res.rgb = res.rgb + acol * aa * (1.0 - res.a);
        res.a = res.a + aa * (1.0 - res.a);
    }
    return res * color;
}
]]

local shader
local function getShader()
    if shader == nil then
        local ok, s = pcall(g.newShader, SRC)
        shader = ok and s or false
        if not ok then print("cardfx: el shader no compila (" .. tostring(s) .. "), las cartas se pintan sin efecto") end
    end
    return shader
end

-- Lienzos reutilizables: uno por tamaño (se pintan y se usan al instante, así que se comparten).
local pool, poolN = {}, 0
local function getCanvas(w, h)
    local key = w .. "x" .. h
    local cv = pool[key]
    if cv == nil then
        if poolN >= 8 then for k in pairs(pool) do pool[k] = nil end; poolN = 0 end
        local ok, c = pcall(g.newCanvas, w, h, {dpiscale = 1})
        cv = ok and c or false
        if cv then cv:setFilter("linear", "linear") end
        pool[key] = cv
        poolN = poolN + 1
    end
    return cv
end

-- Resolución del lienzo: la escala real en pantalla redondeada hacia arriba a pasos de ~26 %.
local LOG2 = math.log(2)
local function bucket(ppu)
    local k = 2 ^ (math.ceil(math.log(math.max(ppu, .05)) / LOG2 * 3 - .02) / 3)
    return math.max(.4, math.min(MOBILE and MOB_KMAX or 3, k))
end

-- Caché de la carta ya pintada (cuerpo estático: marco, texto, ilustración) por clave + tamaño de lienzo. En rejillas de 28+ cartas
-- (Álbum, Mazo) se repintaba cada carta entera en cada fotograma (texto con contorno, getWrap, ~150 llamadas por carta).
-- Tope por número y por píxeles totales; se vacía al cambiar mods / idioma (FX.clearBodies).
local BC, bcN, bcPx, bcClock = {}, 0, 0, 0
local BC_MAX, BC_PX = 120, 14000000
function FX.clearBodies() BC, bcN, bcPx = {}, 0, 0 end
local function bcGet(key, cw, ch)
    local e = BC[key]
    bcClock = bcClock + 1
    if e then e.seen = bcClock; return e.cv, true end
    -- hueco: se descartan las más antiguas
    while (bcN >= BC_MAX or bcPx + cw * ch > BC_PX) and bcN > 0 do
        local ok, old
        for k, v in pairs(BC) do if not old or v.seen < old then old, ok = v.seen, k end end
        bcPx = bcPx - BC[ok].px; BC[ok] = nil; bcN = bcN - 1
    end
    local okc, c = pcall(g.newCanvas, cw, ch, {dpiscale = 1})
    if not okc or not c then return nil end
    c:setFilter("linear", "linear")
    BC[key] = {cv = c, seen = bcClock, px = cw * ch}; bcN = bcN + 1; bcPx = bcPx + cw * ch
    return c, false
end
function FX.cachedCanvas(key, cw, ch, render)
    local c, hit = bcGet(key, cw, ch)
    if not c then return nil end
    if not hit then
        g.push("all")
        local gg0 = T.gGray
        T.gGray = nil   -- el lienzo se guarda en color (el gris se aplica al dibujarlo): si no, la gema del coste quedaba azul
        local ok, err = pcall(function()
            g.setCanvas(c); g.setStencilTest(); g.setScissor(); g.setShader(); g.setBlendMode("alpha")
            g.origin(); g.clear(0, 0, 0, 0)
            render()
        end)
        T.gGray = gg0
        g.pop()
        T.refreshScissor()
        if not ok then BC[key] = nil; bcN = bcN - 1; bcPx = bcPx - cw * ch; error(err, 0) end
        -- red de seguridad: si el lienzo ha salido vacío (p. ej. pintado en un estado raro), no se guarda y la carta se pinta en directo
        local okd, data = pcall(c.newImageData, c)
        if okd and data then
            local any = false
            for _, p in ipairs({{.5, .5}, {.5, .2}, {.5, .8}, {.25, .5}, {.75, .5}}) do
                local _, _, _, a = data:getPixel(math.floor(cw * p[1]), math.floor(ch * p[2]))
                if a > .05 then any = true; break end
            end
            data:release()
            if not any then BC[key] = nil; bcN = bcN - 1; bcPx = bcPx - cw * ch; return nil end
        end
    end
    return c
end

-- Pinta un cuerpo estático (sin efecto) desde la caché: true si lo ha dibujado. Se llama dentro de la transformación de la carta
-- (0..W, 0..H) con T.localScale ya puesto. Devuelve false si no hay lienzo (quien llama pinta en directo).
function FX.plainBody(ckey, W, H, fn)
    if MOBILE or not ckey then return false end
    local dpi = g.getDPIScale and g.getDPIScale() or 1
    local k = bucket(T.screenScale * T.localScale * dpi)
    local cw, ch = math.ceil(W * k), math.ceil(H * k)
    local cv = FX.cachedCanvas(ckey .. "|" .. cw .. "x" .. ch .. "|0", cw, ch, function()
        local oa2, od2, ol2, onw = T.gAlpha, T.gDim, T.localScale, T.noWave
        g.scale(cw / W, ch / H)
        T.gAlpha, T.gDim, T.noWave = 1, 1, true
        T.localScale = (cw / W) / T.screenScale
        local ok2, e2 = pcall(fn)
        T.gAlpha, T.gDim, T.localScale, T.noWave = oa2, od2, ol2, onw
        if not ok2 then error(e2, 0) end
    end)
    if not cv then return false end
    T.color({1, 1, 1}, 1)
    g.draw(cv, 0, 0, 0, W / cw, H / ch)
    return true
end

local used, hooked, frameNo = 0, false, 0
-- caché de lienzos por carta (solo móvil): se descartan los no vistos hace poco (all = también los más viejos si está lleno)
local MCACHE, mcN = {}, 0
local function mcSweep(all)
    local oldest, ok = nil, nil
    for k, e in pairs(MCACHE) do
        if frameNo - (e.seen or 0) > 20 then MCACHE[k] = nil; mcN = mcN - 1
        elseif all and (not oldest or (e.seen or 0) < oldest) then oldest, ok = e.seen or 0, k end
    end
    if all and mcN >= MOB_CACHE and ok then MCACHE[ok] = nil; mcN = mcN - 1 end
end
function FX.frame() return frameNo end
function FX.hooked() return hooked end   -- ¿hay beginFrame cada fotograma? (si no, quien lo use debe medir el tiempo)
function FX.beginFrame() used = 0; hooked = true; frameNo = frameNo + 1 end

-- Una carta fuera de la pantalla (o del recorte de una lista) no gasta efecto.
local function visible(x, y, w, h)
    local m = math.max(w, h) * .75
    if x < T.X0 - m or x > T.X1 + m or y < T.Y0 - m or y > T.Y1 + m then return false end
    local sx, sy, sw, sh = g.getScissor()
    if sx then
        local s = T.screenScale
        local x0, y0 = sx / s + T.X0, sy / s + T.Y0
        local x1, y1 = x0 + sw / s, y0 + sh / s
        if x < x0 - m or x > x1 + m or y < y0 - m or y > y1 + m then return false end
    end
    return true
end

local function clamp(v, a, b) return v < a and a or (v > b and b or v) end

-- Estilos de foil (data/foilstyles.lua): cada copia foil tiene el suyo, sorteado al conseguirla. Quien llama pasa el
-- estilo (nombre "holo"... o número de efecto 0..13); sin estilo (cartas que no son tuyas, vistas de ejemplo) se elige
-- uno estable por un hash del id (así todas las vistas coinciden), solo entre los cuatro clásicos.
local FS = require("data.foilstyles")
FX.STYLES = {}
FX.STYLE_NAMES = {}
local STYLE_IDX = {}
for _, st in ipairs(FS.LIST) do
    FX.STYLES[st.idx + 1] = st.id
    FX.STYLE_NAMES[st.id] = st.name
    STYLE_IDX[st.id] = st.idx
end
FX.NSTYLES = #FX.STYLES

-- Devuelve el índice del efecto (0..13). saved: nombre ("holo"...) o número 0..13, o nil.
function FX.styleIndex(id, saved)
    local n = (type(saved) == "string" and STYLE_IDX[saved]) or (type(saved) == "number" and saved >= 0 and saved < FX.NSTYLES and math.floor(saved)) or nil
    if n then return n end
    local h = 17
    for i = 1, #(id or "") do h = (h * 37 + id:byte(i)) % 65521 end
    return (h * 7 + math.floor(h / 4)) % 4
end

function FX.styleOf(id, saved) return FX.STYLES[FX.styleIndex(id, saved) + 1] end

function FX.seedOf(id)
    local n = 0
    for i = 1, #(id or "") do n = (n * 31 + id:byte(i)) % 997 end
    return n / 997
end

-- Movimiento de cada carta para el foil (como en Balatro: el brillo cambia cuando la carta se mueve,
-- se inclina, gira o crece, no al pasar el ratón). Se guarda un estado por carta pintada; si hay
-- varias copias de la misma carta en pantalla, cada una se empareja con la copia más cercana del
-- fotograma anterior. De ahí salen:
--   ang  orientación aparente: inercia del movimiento (la carta "se inclina" hacia donde va), giro,
--        volteo y una deriva lenta, para que quieta también respire;
--   flow fase que avanza despacio sola y deprisa mientras la carta se mueve o gira;
--   en   energía (0..1): sube enseguida al moverse y baja despacio al parar.
FX.motState = {}
local lastSweep = 0
local RESP = .58        -- respuesta del brillo al giro, inclinacion y movimiento (1 = la de antes)
local function motionOf(o, t, seed, x, y, w, rot, flip)
    local fk = hooked and frameNo or t      -- fotograma actual (sin beginFrame, el reloj)
    local id = tostring(o.id or seed)
    local list = FX.motState[id]
    if not list then list = {}; FX.motState[id] = list end
    w = math.max(1, w)
    -- la copia más cercana que aún no se haya usado en este fotograma
    local best, bd = nil, math.max(w * 1.5, 160) ^ 2
    for i = 1, #list do
        local m = list[i]
        if m.f ~= fk then
            local dd = (m.x - x) ^ 2 + (m.y - y) ^ 2
            if dd < bd then best, bd = m, dd end
        end
    end
    if not best then
        best = {x = x, y = y, w = w, rot = rot, flip = flip, t = t, vx = 0, vy = 0, lx = 0, ly = 0, en = 0, flow = seed * 3, sp = 0}
        list[#list + 1] = best
    end
    local m = best
    local dt = t - m.t
    if dt > 0 then
        dt = math.min(dt, .1)
        local rvx, rvy = (x - m.x) / w / dt, (y - m.y) / w / dt
        local drot = (rot - m.rot + math.pi) % (2 * math.pi) - math.pi
        local vr = drot / dt
        local vs = (w - m.w) / m.w / dt
        local vf = (flip - m.flip) / dt
        -- un salto enorme (la carta reaparece en otro sitio) no cuenta como movimiento
        if math.abs(rvx) > 40 or math.abs(rvy) > 40 then rvx, rvy = 0, 0 end
        local k = 1 - math.exp(-dt * 12)
        m.vx = m.vx + (rvx - m.vx) * k
        m.vy = m.vy + (rvy - m.vy) * k
        local k2 = 1 - math.exp(-dt * 6)
        m.lx = m.lx + (clamp(m.vx * .30, -1.2, 1.2) - m.lx) * k2
        m.ly = m.ly + (clamp(m.vy * .30, -1.2, 1.2) - m.ly) * k2
        local sp = math.min(6, math.sqrt(m.vx * m.vx + m.vy * m.vy))
        local spin = math.min(8, math.abs(vr))
        local gr = math.min(4, math.abs(vs))
        local fv = math.min(8, math.abs(vf))
        local act = math.min(1, sp * .35 + spin * .6 + gr * 1.5 + fv * .5)
        m.en = m.en + (act - m.en) * (1 - math.exp(-dt * (act > m.en and 10 or 2.5)))
        m.flow = (m.flow + dt * (.14 + RESP * (sp * .55 + spin * .8 + gr * 1.2 + fv * .6))) % 1000
    end
    m.x, m.y, m.w, m.rot, m.flip, m.t, m.f, m.seen = x, y, w, rot, flip, t, fk, t
    -- de vez en cuando se olvidan las cartas que ya no se pintan
    if t - lastSweep > 2 then
        lastSweep = t
        for key, l in pairs(FX.motState) do
            for i = #l, 1, -1 do if t - (l[i].seen or 0) > 1.5 then table.remove(l, i) end end
            if #l == 0 then FX.motState[key] = nil end
        end
    end
    local tl = o.tilt or {}
    -- respuesta al giro/inclinacion moderada (RESP): la deriva en reposo (los senos) no cambia
    local ax = .30 * math.sin(t * .31 + seed * 6.3) + RESP * (m.lx + math.sin(rot) * 1.2 + (1 - flip) * .6 + (tl[1] or 0) * .9)
    local ay = .22 * math.sin(t * .23 + 1.7 + seed * 4.1) + RESP * (m.ly - math.sin(rot) * .4 + (tl[2] or 0) * .9)
    return {ax, ay}, m.flow, m.en * RESP
end

-- o: {kind, W, H, fn, prio (ignora el tope FX.MAX), foil, foilStyle (nombre o 0..13), sweep, aura (color), seed, x, y, w (ancho en pantalla),
--     rot, flip (−1..1), motion, particles, mx, my (solo para la profundidad del full art), tilt}
-- Devuelve true si ha pintado la carta con efecto (si no, quien llama la pinta normal).
function FX.card(o)
    if not FX.enabled then return false end
    local K = KINDS[o.kind]
    local sh = K and getShader()
    if not sh then return false end
    local oa, od, ol = T.gAlpha, T.gDim, T.localScale
    if oa < .03 then return false end
    local W, H = o.W, o.H
    if not visible(o.x, o.y, o.w, o.w * H / W) then return false end
    -- pasado el tope por fotograma el resto se pinta sin efecto, salvo la carta con prioridad (la que tiene el ratón encima)
    if hooked and used >= FX.MAX and not o.prio and not o.top then return false end
    if MOBILE and hooked then
        if used >= MOB_MAX and not o.prio and not o.top then return false end
        if used >= MOB_HARD and not o.top then   -- (o.top: carta ampliada/inclinada/vista grande: nunca pierde el foil)   -- ni las prio pasan del tope duro, salvo la carta bajo el dedo
            local touched = o.mx and o.my and o.w and math.abs(o.mx - o.x) < o.w * .5 and math.abs(o.my - o.y) < o.w * .7 * o.H / o.W
            if not touched then return false end
        end
    end

    local styleIdx = FX.styleIndex(o.id, o.foilStyle)
    local pad = (o.aura or (o.foil and styleIdx == 3)) and K.pad or 0
    local dpi = g.getDPIScale and g.getDPIScale() or 1
    local ppu = T.screenScale * ol * dpi
    local k = bucket(ppu)
    local Wp, Hp = W + 2 * pad, H + 2 * pad
    local cw, ch = math.ceil(Wp * k), math.ceil(Hp * k)
    local ckey = (o.ckey and not MOBILE and not o.sweep) and (o.ckey .. "|" .. cw .. "x" .. ch .. "|" .. pad) or nil
    local cv = ckey and true or getCanvas(cw, ch)
    if not cv then return false end
    used = used + 1

    local motion = o.motion ~= false
    local sparks = o.particles ~= false and motion
    local seed = o.seed or 0
    local t = motion and love.timer.getTime() or 4.0
    local function ph(f, off) return (t * f + off) % 1 end

    -- orientación y movimiento del foil: no sigue al ratón, sino a la propia carta (ver motionOf)
    local ang, flow, en
    local mrot = 0   -- giro real de la carta en pantalla (para llevar el ratón a coordenadas de la carta, uMouse)
    if o.foil then
        if motion then
            -- posición, tamaño, giro y volteo reales en pantalla: se leen de la transformación con la que
            -- se pinta la carta (así cuenta cualquier movimiento: mano, arrastre, sobres, listas que se desplazan)
            local x, y, w, rot, flip = o.x or 0, o.y or 0, o.w or 1, o.rot or 0, o.flip or 1
            local tp = o.tpts   -- puntos ya medidos por quien pinta la carta en un lienzo propio (la inclinación 3D de V.card)
            if tp or g.transformPoint then
                local cx, cy, ex, ey, bx, by
                if tp then cx, cy, ex, ey, bx, by = tp[1], tp[2], tp[3], tp[4], tp[5], tp[6]
                else
                    cx, cy = g.transformPoint(W / 2, H / 2)
                    ex, ey = g.transformPoint(W, H / 2)
                    bx, by = g.transformPoint(W / 2, H)
                end
                if type(cx) ~= "number" or type(cy) ~= "number" or type(by) ~= "number" or type(ey) ~= "number" then cx = nil end
                local ux, uy, vx, vy = 0, 0, 0, 0
                if cx then ux, uy, vx, vy = ex - cx, ey - cy, bx - cx, by - cy end
                local lu, lv = math.sqrt(ux * ux + uy * uy), math.sqrt(vx * vx + vy * vy)
                if lv > 1e-4 then
                    x, y, rot = cx, cy, math.atan2(-vx, vy)
                    w = lv * 2 * W / H
                    flip = clamp(lu / (lv * W / H), 0, 1)
                end
            end
            mrot = rot
            ang, flow, en = motionOf(o, t, seed, x, y, w, rot, flip)
        else ang, flow, en = {.25 + (seed - .5) * .4, -.12}, seed * 3, 0 end
    end

    -- inclinación: la que pase la vista, o la del ratón respecto al centro de la carta
    local tx, ty = 0, 0
    if motion then
        if o.tilt then tx, ty = o.tilt[1] or 0, o.tilt[2] or 0
        elseif o.mx and o.my then
            local dx, dy = (o.mx - o.x) / (o.w * 1.3), (o.my - o.y) / (o.w * 1.3 * H / W)
            local kk = clamp(1.6 - math.sqrt(dx * dx + dy * dy) * 1.1, 0, 1)
            tx, ty = clamp(dx, -1, 1) * kk, clamp(dy, -1, 1) * kk
        end
        -- profundidad del full art: sigue al ratón con suavidad (sin saltos ni vaivén propio)
        if o.sweep then
            local key = o.id or seed
            local pv = FX.parState[key] or {x = 0, y = 0, t = t}
            local dt = math.min(.1, math.max(0, t - (pv.t or t)))
            local kk = 1 - math.exp(-dt * 6)
            pv.x = pv.x + (tx - pv.x) * kk
            pv.y = pv.y + (ty - pv.y) * kk
            pv.t = t
            FX.parState[key] = pv
            FX.par = {x = clamp(pv.x, -1, 1), y = clamp(pv.y, -1, 1)}
        else
            FX.par = nil
        end
    else
        FX.par = nil
    end

    -- 1) la carta entera, sin alfa ni atenuación globales, al lienzo
    -- (móvil: lienzo propio por carta que se reutiliza MOB_REUSE fotogramas; clave = id + posición/tamaño en pantalla)
    local ent, skipRender
    if ckey then
        cv = FX.cachedCanvas(ckey, cw, ch, function()
            local oa2, od2, ol2, onw = T.gAlpha, T.gDim, T.localScale, T.noWave
            g.scale(cw / Wp, ch / Hp)
            g.translate(pad, pad)
            T.gAlpha, T.gDim, T.noWave = 1, 1, true
            T.localScale = (cw / Wp) / T.screenScale
            local ok2, e2 = pcall(o.fn)
            T.gAlpha, T.gDim, T.localScale, T.noWave = oa2, od2, ol2, onw
            if not ok2 then error(e2, 0) end
        end)
        if not cv then cv = getCanvas(cw, ch); if not cv then return false end
        else skipRender = true end
    elseif MOBILE then
        local key = table.concat({o.id or "?", math.floor((o.x or 0) + .5), math.floor((o.y or 0) + .5), math.floor((o.w or 0) + .5),
            cw, ch, o.foil and 1 or 0, o.foilStyle or "", o.sweep and 1 or 0}, "|")
        ent = MCACHE[key]
        if not ent then
            if mcN >= MOB_CACHE then mcSweep() end   -- lleno y sin caducados (p. ej. scroll): usa el lienzo compartido
            local okc, c
            if mcN < MOB_CACHE then okc, c = pcall(g.newCanvas, cw, ch, {dpiscale = 1}) end
            if okc and c then c:setFilter("linear", "linear"); ent = {cv = c, f = -99}; MCACHE[key] = ent; mcN = mcN + 1 end
        end
        if ent then
            cv = ent.cv
            skipRender = frameNo - ent.f < MOB_REUSE
            ent.seen = frameNo
            if not skipRender then ent.f = frameNo end
        end
    end
    if not skipRender then
    g.push("all")
    local gg0 = T.gGray
    T.gGray = nil
    local ok, err = pcall(function()
        g.setCanvas(cv)
        g.setStencilTest()
        g.setScissor()
        g.setShader()
        g.setBlendMode("alpha")
        g.origin()
        g.clear(0, 0, 0, 0)
        g.scale(cw / Wp, ch / Hp)
        g.translate(pad, pad)
        T.gAlpha, T.gDim = 1, 1
        T.localScale = (cw / Wp) / T.screenScale
        o.fn()
    end)
    T.gGray = gg0
    g.pop()
    T.refreshScissor()   -- de vuelta del lienzo: el recorte de quien llama, bien orientado (ver ui/theme.lua)
    T.gAlpha, T.gDim, T.localScale = oa, od, ol
    FX.par = nil
    if not ok then error(err, 0) end
    end

    -- 2) el lienzo con el shader encima de la carta (mezcla premultiplicada)
    local function send(name, ...) pcall(sh.send, sh, name, ...) end
    send("uSize", {W, H}); send("uPad", pad); send("uP", K.P); send("uPa", K.Pa); send("uRad", K.rad)
    send("uCalm", K.calm); send("uCalm2", K.calm2); send("uCalm3", K.calm3); send("uArt", K.art); send("uLow", K.low)
    send("uBd0", K.bd[1]); send("uBd1", K.bd[2]); send("uBd2", K.bd[3])
    do local cd = require("data.cards").byId[o.id]; send("uStats", (cd and cd.type == "unit") and 1 or 0) end
    send("uTxtInv", o.kind == "face" and 1 or 0)
    send("uAng", ang or {0, 0}); send("uFlow", flow or 0); send("uEn", en or 0); send("uT", t % 1000)
    send("uTilt", {tx, ty})
    -- ratón en coordenadas de la carta (0..1, deshaciendo el giro) y presencia: 1 encima, se apaga a ~1/3 de carta por fuera
    do
        local mu, mv, mk = .5, .5, 0
        if o.foil and motion and o.mx and o.my and o.x and o.y and (o.w or 0) > 0 then
            local dx, dy = o.mx - o.x, o.my - o.y
            local cr, sr = math.cos(-mrot), math.sin(-mrot)
            local lx, ly = dx * cr - dy * sr, dx * sr + dy * cr
            mu, mv = lx / o.w + .5, ly / (o.w * H / W) + .5
            local out = math.max(math.abs(mu - .5) - .5, math.abs(mv - .5) - .5, 0)
            mk = clamp(1 - out / .35, 0, 1)
            if mk <= 0 then mu, mv = .5, .5 end
        end
        send("uMouse", {mu, mv, mk})
        send("uPx", cw / Wp)
    end
    send("uPh", {ph(.16, seed * .7), ph(.06, seed * .3), ph(.22, seed * .5), motion and ph(1 / 7, seed * .9) or .22})
    send("uPh2", {0, motion and sparks and (math.floor(t * 6) % 64) or 0})
    send("uStyle", styleIdx)
    send("uAmt", {o.foil and 1 or 0, o.sweep and 1 or 0, o.aura and 1 or 0, (o.foil and sparks) and 1 or 0})
    send("uAuraCol", o.aura or {1, 1, 1})
    send("uSeed", seed)
    send("uDith", 0)   -- sin tramado: degradados suaves a la resolución real
    send("uStatic", (motion and sparks) and 0 or 1)
    local prevSh = g.getShader()
    local bm, am = g.getBlendMode()
    local r, gg, b, al = g.getColor()
    g.setShader(sh)
    g.setBlendMode("alpha", "premultiplied")
    g.setColor(od * oa, od * oa, od * oa, oa)
    g.draw(cv, -pad, -pad, 0, Wp / cw, Hp / ch)
    g.setShader(prevSh)
    g.setBlendMode(bm, am)
    g.setColor(r, gg, b, al)
    return true
end

return FX
