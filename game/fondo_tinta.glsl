#ifdef GL_ES
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#endif
#define LP mediump
#else
#define LP
#endif
// Fondo de TINTA de todo el juego (ui/backdrop.lua). La tinta se abre despacio en agua, con filamentos y bordes marcados.
// uOrder (0..1): cuánto se «organiza». 0 = tinta suelta (menú); 1 = remolino de pintura con formas irregulares (combate).
// La música la mueve: uPump (bombo: se acerca un poco y se ilumina), uSpin (giro), uHit (golpes grandes), uPulse (onda de luz).
uniform vec2 uRes; uniform float uTime, uFlowT, uStars;
uniform vec3 uC0, uC1, uC2, uGold;
uniform float uOrder, uSpin, uPump, uHit, uPulse, uPulseR, uSwirl;
uniform vec2 uPush;   // empujón de la tinta con el bombo (cambia de dirección en cada golpe)

float hash12(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * .1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vnoise(vec2 p) {
  vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f);
  return mix(mix(hash12(i), hash12(i + vec2(1., 0.)), f.x), mix(hash12(i + vec2(0., 1.)), hash12(i + vec2(1., 1.)), f.x), f.y);
}
float fbm(vec2 p) {
  float a = .5, s = 0.;
  for (int i = 0; i < 4; i++) { s += a * vnoise(p); p = p * 2.02 + vec2(17.1, 9.2); a *= .5; }
  return s * 1.0667;
}

LP vec4 effect(LP vec4 tint, Image tex, LP vec2 st, LP vec2 screen) {
  float asp = uRes.x / uRes.y;
  vec2 c = vec2(asp * .5, .5);
  vec2 p0 = screen / uRes.y;
  // bombeo: un poco de acercamiento hacia el centro con cada bombo
  p0 = c + (p0 - c) * (1. - .024 * uPump) - uPush;
  float t = uFlowT;

  // --- orden: el espacio se retuerce en remolino alrededor del centro (como el fondo antiguo) ---
  vec2 d0 = p0 - c;
  float r = length(d0);
  // sin torsión hacia el centro (parecía un ojo de pez gigante): el conjunto solo gira despacio, entero, con una
  // ondulación muy leve
  float ang = atan(d0.y, d0.x) + uSpin + uSwirl * (.22 * r + .06 * exp(-2.4 * r));   // un poco de remolino, sin ojo de pez ni zoom en el centro
  vec2 pw = c + r * vec2(cos(ang), sin(ang));
  vec2 p = mix(p0, pw, uOrder);

  // --- tinta: doble deformación del dominio ---
  // Solo tinta. uOrder (sube y baja en ciclos) cambia cómo se organiza la propia tinta: organizada = formas grandes que
  // se arremolinan en corrientes amplias y lentas (la tinta va por las coordenadas giradas pw); suelta = formas más
  // pequeñas y revueltas.
  float org = smoothstep(0., 1., uOrder);
  vec2 pp = mix(p, pw, org * .8);
  float sc = mix(1.6, .95, org);
  // (la tinta cambia de forma casi en el sitio: desplazamientos internos muy pequeños, sin deslizarse hacia los lados;
  // el movimiento grande es el giro, uSpin, y el latido)
  vec2 q = vec2(fbm(pp * sc + vec2(sin(t * .3) * .25, cos(t * .23) * .25)), fbm(pp * sc + vec2(5.2, 1.3) + vec2(cos(t * .27) * .25, sin(t * .19) * .25)));
  vec2 rr = vec2(fbm(pp * sc * 1.35 + 3.2 * q + vec2(1.7, 9.2) + t * .04), fbm(pp * sc * 1.35 + 3.2 * q + vec2(8.3, 2.8) - t * .035));
  float f = fbm(pp * sc * 1.1 + mix(3.4, 4.6, org) * rr);
  float field = f;
  float tt2 = smoothstep(-.15, 1.15, field);
  vec3 col = mix(uC0, uC1, smoothstep(0., .5, tt2));
  col = mix(col, uC2, smoothstep(.38, .98, tt2) * .9);
  float wisp = pow(clamp(1. - abs(fbm(pp * 2.6 + rr) * 2. - 1.) * 1.15, 0., 1.), 4.5);
  col += (uC1 + uC2 * .7) * wisp * .45 * (.4 + .5 * smoothstep(0., .5, tt2));
  col *= .58 + .42 * f;
  // (vetas doradas muy sutiles y difusas: si son finas parecen el contorno de otra capa)
  float vx = fract(field * 2.7 + f * .8);
  col += uGold * (1. - smoothstep(0., .16, abs(vx - .5))) * smoothstep(.55, .8, f) * .05;

  // luz central que late con el bombo y los golpes; onda de luz (uPulse)
  float cl = exp(-r * r * 5.);
  // (sin luz central: quedaba rara)
  if (uPulse > .001) {
    float ring = exp(-pow((r - uPulseR * .9) / .06, 2.));
    col += mix(uC2, uGold, .6) * ring * uPulse * 0.;
  }
  // grano de papel y viñeta
  vec2 v = screen / uRes - .5;
  col *= 1. - dot(v, v) * 1.15;
  col += (hash12(screen + fract(uTime) * 61.) - .5) * .03;
  return vec4(clamp(col, 0., 1.), 1.) * tint;
}
