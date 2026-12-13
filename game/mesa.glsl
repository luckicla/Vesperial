// Mesa de combate: cristal de tinta que ondula y refracta (vetas que se deforman despacio, brillo que late con el bombo).
// Se dibuja como un rectángulo sobre el fondo; la máscara de esquinas redondeadas la calcula el propio shader.
uniform float uT, uPump;
uniform vec4 uRect;      // x, y, w, h en píxeles de pantalla (ya escalados)
uniform float uRad;
uniform vec3 uTint, uGold;

float h2(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p){
  vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f);
  return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p){ float a = .5, s = 0.; for (int i = 0; i < 4; i++){ s += a * noise(p); p *= 2.03; a *= .5; } return s; }

vec4 effect(vec4 color, Image tex, vec2 uv, vec2 px){
  vec2 c = uRect.xy + uRect.zw * .5;
  vec2 q = abs(px - c) - (uRect.zw * .5 - uRad);
  float d = length(max(q, 0.)) + min(max(q.x, q.y), 0.) - uRad;
  float mask = 1. - smoothstep(-1.5, 1.5, d);
  if (mask <= 0.) discard;
  vec2 p = (px - uRect.xy) / uRect.w * 3.;
  // dominio deformado dos veces: vetas líquidas
  vec2 w = vec2(fbm(p + vec2(0., uT * .05)), fbm(p + vec2(5.2, -uT * .04)));
  vec2 w2 = vec2(fbm(p + 3. * w + vec2(1.7, 9.2) + uT * .03), fbm(p + 3. * w + vec2(8.3, 2.8) - uT * .025));
  float v = fbm(p + 3.5 * w2);
  // cáusticas: líneas finas donde cambia la veta (como luz a través de cristal ondulado)
  float caus = pow(1. - abs(sin(v * 18. + uT * .4)), 10.);
  float edge = smoothstep(-26., 0., d);                 // brillo hacia el borde
  vec3 col = uTint * (.55 + .6 * v);
  col += uGold * caus * (.10 + .10 * uPump);
  col += uGold * edge * (.10 + .12 * uPump);
  float a = (.50 + .12 * v) * mask;
  return vec4(col, a) * color;
}
