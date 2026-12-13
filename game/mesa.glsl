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
  // con la música: cada golpe empuja la tinta hacia fuera desde el centro (onda suave) y la mesa respira
  vec2 ctr = vec2(1.5 * uRect.z / uRect.w, 1.5);   // centro de la mesa (p va de 0 a 3 en alto)
  vec2 dc = p - ctr;
  float rc = length(dc);
  p -= dc * uPump * .09 * exp(-rc * .6);
  // dominio deformado dos veces: vetas líquidas
  vec2 w = vec2(fbm(p + vec2(0., uT * .05)), fbm(p + vec2(5.2, -uT * .04)));
  vec2 w2 = vec2(fbm(p + 3. * w + vec2(1.7, 9.2) + uT * .03), fbm(p + 3. * w + vec2(8.3, 2.8) - uT * .025));
  float v = fbm(p + 3.5 * w2);
  vec3 col = uTint * (.55 + .6 * v);
  // relieves: líneas finas donde cambia la veta (como luz a través de cristal ondulado) que resuenan con la música:
  // se ensanchan y se avivan con cada golpe (sin brillo en el borde de la mesa)
  float caus = pow(1. - abs(sin(v * 18. + uT * .4 + uPump * 1.2)), mix(10., 6., uPump));
  col += uGold * caus * (.08 + .14 * uPump);
  col *= 1. + .16 * uPump;
  col += uTint * .35 * uPump * smoothstep(.45, .8, v);
  float a = (.50 + .12 * v + .06 * uPump) * mask;
  return vec4(col, a) * color;
}
