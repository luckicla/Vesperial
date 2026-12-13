// Fondo del menú y sus pantallas: la primera versión de tinta (la que más gustaba), sin las motas (uStars = 0).
#ifdef GL_ES
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#endif
#define LP mediump
#else
#define LP
#endif
// Fondo de TINTA para las pantallas del menú (ui/backdrop.lua): manchas de tinta que se abren despacio en agua, con filamentos
// finos, bordes marcados y grano de papel. Un color por pantalla (uC0 oscuro, uC1 agua, uC2 tinta, uGold brillo de los bordes).
uniform vec2 uRes; uniform float uTime, uFlowT, uStars;
uniform vec3 uC0, uC1, uC2, uGold;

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
  vec2 p = screen / uRes.y;
  float t = uFlowT;
  // la tinta sube despacio y se retuerce (doble deformación del dominio)
  vec2 q = vec2(fbm(p * 1.5 + vec2(0., -t * .35)), fbm(p * 1.5 + vec2(5.2, 1.3) + vec2(t * .2, -t * .25)));
  vec2 r = vec2(fbm(p * 2.1 + 3.2 * q + vec2(1.7, 9.2) + t * .1), fbm(p * 2.1 + 3.2 * q + vec2(8.3, 2.8) - t * .08));
  float f = fbm(p * 1.7 + 3.4 * r);

  float body = smoothstep(.46, .66, f);                              // donde la tinta es densa
  float rim = 1. - smoothstep(0., .022, abs(f - .56));                // borde fino de la mancha (tinta que seca)
  float fil = pow(clamp(1. - abs(fbm(p * 5.5 + r * 3.5) * 2. - 1.), 0., 1.), 7.);   // filamentos sueltos

  vec3 col = mix(uC0, uC1, smoothstep(.15, .6, f));
  col = mix(col, uC2, body * .9);
  col = mix(col, uC0, smoothstep(.72, .9, f) * .55);                 // el corazón de la mancha, más oscuro (tinta concentrada)
  col += uC2 * fil * .35 * (1. - body);
  col += uGold * rim * .28;

  // motas de pigmento muy tenues
  if (uStars > .004) {
    float h = hash12(floor(screen / 3.));
    col += uGold * step(.997, h) * .25 * uStars;
  }
  // grano de papel y viñeta
  vec2 c = screen / uRes - .5;
  col *= 1. - dot(c, c) * 1.15;
  col += (hash12(screen + fract(uTime) * 61.) - .5) * .03;
  return vec4(clamp(col, 0., 1.), 1.) * tint;
}
