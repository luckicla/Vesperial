# Encargos para ChatGPT (Vesperial)

Nota: la versión más completa de estos encargos (25 expresiones de Tsukiko, animaciones, caja de diálogo y botones, y las 70 ilustraciones para el paralaje) va en el zip Vesperial_ChatGPT.zip.

Copia cada prompt tal cual en ChatGPT. Pide siempre **PNG con fondo transparente** salvo que se diga lo contrario. Cuando tengas
las imágenes, pásamelas y yo las coloco en su carpeta. El juego ya está preparado: mientras falten, usa lo de antes y no se rompe nada.

---

## 1. Logo sin Milo

**Archivo:** `game/art/ui/logo_vesperial_solo.png` (adjunta a ChatGPT el logo actual `game/art/ui/logo_vesperial.png`)

> Edita esta imagen: quita por completo al bufón rubio (Milo) que está sentado encima de la letra R y reconstruye la parte de las
> letras y la cinta roja que tapaba, con el mismo estilo dorado y morado. No cambies nada más: mismo encuadre, mismo tamaño de
> lienzo (1552x611), misma posición de todas las letras, fondo transparente.

## 2. Milo sentado (separado del logo)

**Archivos:** `game/art/ui/milo/sentado_<expresión>.png`, con expresión = `neutra` (obligatoria), `habla`, `sonrojada`, `asustada`, `feliz`, `guino`
(adjunta el logo actual para que copie el estilo)

> Dibuja a Milo, el bufón de este logo, de cuerpo entero y sentado, como si estuviera sentado en el borde de una letra (las piernas
> colgando hacia delante), con el mismo estilo, colores y traje morado y dorado con cascabeles. Fondo transparente, sin sombra
> en el suelo, unos 900 px de alto. Haz varias versiones IDÉNTICAS en postura y encuadre, cambiando solo la cara:
> neutra (sonrisa tranquila), habla (boca abierta como hablando), sonrojada (mejillas muy rojas, ojos tímidos, sonrisa nerviosa),
> asustada (ojos muy abiertos, sudor, se encoge un poco), feliz (sonrisa grande) y guino (guiña un ojo).

Importante: que la postura sea la misma en todas, porque el juego cambia de una a otra según lo que pase.

## 3. Tsukiko (BlackCard nueva)

Tsukiko es una súcubo adulta, tahúr de póker al estilo Kakegurui y **yandere** (no tsundere): dulce por fuera, obsesiva y posesiva por
dentro ("eres mío y de nadie más"). Está enamorada del jugador y odia a Milo. Mismo estilo de dibujo que Milo para que parezcan del mismo
juego. Primero pide la hoja de personaje y, cuando te guste, pide el resto usando esa hoja como referencia.

### 3a. Hoja de personaje

> Diseña a Tsukiko, una súcubo adulta (unos 25 años) que es tahúr de póker al estilo del anime Kakegurui, con el mismo estilo de
> dibujo y paleta que este bufón (adjunto). Muy guapa y de figura voluptuosa, con cuernos pequeños y curvos, cola fina de súcubo
> con punta de corazón, alas pequeñas plegadas, pelo largo negro con mechas moradas, ojos rojos con pupilas de corazón,
> uniforme elegante de casino (chaleco negro, camisa blanca, corbata roja, medias), y una baraja de cartas en la mano. Personalidad
> yandere: sonrisa dulce que da un poco de miedo. Hoja de personaje con vista de frente, de lado y tres caras de ejemplo
> (dulce, yandere con ojos vacíos y sonrisa, celosa). Fondo neutro.

### 3b. Expresiones para su carta (15)

**Archivos:** `game/art/blackcard/s4_tsukiko/figura_<expresión>.png`, 1024x768, fondo transparente. Estas 15:
neutra, feliz, mona, risa, sonrojada, enamorada, picara, beso, yandere, posesiva, obsesiva, celosa, enfado, triste, sorprendida

> Usando la hoja de personaje de Tsukiko, dibuja a Tsukiko de pecho para arriba, centrada, mirando al frente, en un lienzo de
> 1024x768 con fondo transparente, para la ilustración de una carta. Haz 15 imágenes, una por expresión, con la MISMA postura,
> tamaño y posición en todas (solo cambia la cara y un poco las manos): neutra (sonrisa suave), feliz, mona (ojos grandes y
> brillantes), risa (se tapa la boca con la mano), sonrojada, enamorada (mejillas rojas, mirada perdida), picara (guiño y
> lengua), beso (labios lanzando un beso), yandere (ojos vacíos sin brillo, sonrisa dulce y quieta, sombra en la cara),
> posesiva (abraza el aire como si te abrazara a ti, mirada intensa), obsesiva (pupilas de corazón enormes, sonrisa nerviosa),
> celosa (mirada asesina de reojo), enfado (frío, sonrisa que da miedo), triste (lágrima, mirada suplicante) y sorprendida.
> Es yandere, NO tsundere: nada de brazos cruzados ni enfurruñada.

### 3c. Capas del fondo de su carta (paralaje)

**Archivos:** `game/art/blackcard/s4_tsukiko/fondo_lejano.png`, `fondo_medio.png`, `fondo_cerca.png` y `adornos.png` (1024x768)

> Fondo para la carta de Tsukiko en tres capas separadas, 1024x768: fondo_lejano (sala de casino privada de noche, luz morada, mesa
> de póker al fondo, opaco), fondo_medio (columnas, cortinas granate y fichas de póker flotando, fondo transparente),
> fondo_cerca (pétalos de rosa negra, cartas y corazones cayendo en primer plano, fondo transparente). Más adornos.png: marco
> decorativo de espinas y candados con forma de corazón, transparente en el centro.

### 3d. Retratos para su presentación en el menú

**Archivos:** `game/art/ui/tsukiko/<expresión>.png` con expresión = `neutra`, `feliz`, `yandere`, `posesiva`, `celosa`, `enamorada`, `sonrojada`, `picara`, `beso`

> Tsukiko de cintura para arriba, girada tres cuartos y mirando hacia la IZQUIERDA (va a asomar por la esquina derecha de la pantalla),
> fondo transparente, unos 1000 px de alto. Una imagen por expresión, misma postura en todas: [lista].

(Si no los haces, el juego usa las expresiones de su carta.)

### 3e. Animaciones de Tsukiko en pantalla (lo más importante)

Tsukiko aparece por la esquina de la pantalla, habla, mira mal a Milo, te da su carta y se va: todo eso va animado con
fotogramas. **Archivos:** `game/art/ui/tsukiko/anim/<animación>_1.png`, `_2.png`, `_3.png`... (fondo transparente, mismo encuadre
y tamaño que los retratos de 3d, cintura para arriba mirando a la izquierda). El juego las reproduce a 8 fotogramas por segundo;
en cuanto existan se usan solas, en el orden de los números.

| Animación | Fotogramas | Qué hace |
|---|---|---|
| `entra` | 6-8 | Asoma desde fuera de la esquina derecha: primero solo el pelo y un cuerno, luego la cara con una sonrisa, al final entera saludando |
| `respira` | 4 | En reposo: respira, se le mueven un poco el pelo y la cola, parpadea despacio (tiene que poder repetirse en bucle) |
| `parpadea` | 3 | Ojos abiertos, medio cerrados, cerrados |
| `habla` | 4 | Habla: boca cerrada, entreabierta, abierta, entreabierta (en bucle) |
| `corazones` | 4 | Le salen corazones de los ojos y se lleva las manos a las mejillas (bucle) |
| `corazones_habla` | 4 | Lo mismo, pero moviendo la boca |
| `mirada` | 6 | Gira la cabeza hacia arriba a la izquierda (donde está Milo), los ojos se le vuelven vacíos y brillan en rojo, sonrisa siniestra |
| `mirada_habla` | 4 | Mirando así, moviendo la boca |
| `abrazo` | 6 | Abre los brazos y abraza el aire hacia ti, posesiva, apretando fuerte (bucle) |
| `abrazo_habla` | 4 | Abrazando, moviendo la boca |
| `carta` | 6-8 | Saca una carta del escote o de la manga con un giro de muñeca y te la ofrece estirando el brazo |
| `beso` | 6 | Te lanza un beso con la mano y guiña un ojo |
| `risa` | 4 | Risa suave y siniestra tapándose la boca (bucle) |
| `despide` | 4 | Dice adiós con la mano, sonriendo dulce (bucle) |
| `sale` | 6-8 | Se va por la esquina: se gira, te mira por encima del hombro y desaparece; lo último que se ve es la punta de la cola |

Prompt (adjunta la hoja de personaje y uno de los retratos de 3d):

> Necesito los fotogramas de una animación de Tsukiko para un juego, como una tira de fotogramas separados en imágenes sueltas.
> Mismo personaje, mismo estilo, mismo tamaño, misma posición y mismo encuadre en TODOS los fotogramas (de cintura para arriba,
> girada tres cuartos mirando a la izquierda, fondo transparente); entre un fotograma y el siguiente solo cambia un poco el
> movimiento, para que al pasarlos seguidos se vea fluido. Animación: [nombre] en [N] fotogramas: [descripción de la tabla].

Consejo: pide primero `respira`, `parpadea` y `habla`, que son las que más se ven, y luego el resto.

## 4. Sketch con el diseño del detective

**Archivos** (sustituyen a los actuales con el mismo nombre, 1024x768, fondo transparente), en `game/art/blackcard/s4_sketch/personaje/`:
`sketch_neutro_1..3`, `sketch_mira_1..3`, `sketch_dibuja_1..3`, `sketch_lanza_1..3`, `sketch_orgulloso_1..3`, `sketch_sorprendido_1..3`

Adjunta tu boceto del detective y uno de los dibujos actuales de Sketch (para el tamaño y el estilo de lápiz).

> Redibuja a este personaje con el diseño de mi boceto: detective con gorro de cazador (deerstalker), bigote grande, cejas pobladas,
> lupa en la mano, abrigo con bufanda y pajarita. Estilo de dibujo a lápiz sobre papel, como el segundo adjunto. Lienzo 1024x768,
> fondo transparente, misma posición y tamaño que el adjunto. Hazme estas poses, 3 fotogramas de cada una para animarlas
> (cambios pequeños entre fotogramas): neutro, mira (mira con la lupa de cerca), dibuja (dibuja con un lápiz),
> lanza (lanza un borrón de lápiz), orgulloso (sonrisa satisfecha, se atusa el bigote) y sorprendido.
> Además, un buen surtido de expresiones de cara: contento, pensativo, enfadado, avergonzado y desconfiado.

## 5. Paralaje para las míticas y arcanas que no lo tienen

Cada carta necesita 3 capas en `game/art/capas/<id>/`: `fondo.png` (opaco), `figura.png` (el personaje u objeto, fondo transparente) y
`delante.png` (cosas en primer plano, fondo transparente). Las tres del mismo tamaño que su ilustración actual (`game/art/ilustraciones/<id>.png`).
Ya he cambiado el juego para que cualquier mítica o arcana use sus capas en cuanto existan.

Prompt (adjunta la ilustración actual de la carta):

> Separa esta ilustración en tres capas del mismo tamaño para un efecto de paralaje: fondo.png (solo el fondo, sin el personaje,
> rellenando lo que tapaba, opaco), figura.png (solo el personaje u objeto principal, fondo transparente) y delante.png (solo los
> elementos de primer plano como chispas, hojas o humo, fondo transparente). Mismo estilo, mismo encuadre.

Las que dicen "prestada" usan de momento la ilustración de otra carta: para esas, mejor pedir primero una ilustración propia.

| Id | Carta | Rareza | Tipo | Ilustración |
|---|---|---|---|---|
| `s1_6` | Corona de lava | Mítica | hechizo | propia |
| `s1_7` | El Mago | Arcana | criatura | propia |
| `s1_8` | La Fuerza | Arcana | criatura | propia |
| `s1_9` | La Torre | Arcana | hechizo | propia |
| `s1_10` | El Sol | Arcana | criatura | propia |
| `s2_6` | Leviatán lunar | Mítica | criatura | propia |
| `s2_7` | La Sacerdotisa | Arcana | criatura | propia |
| `s2_8` | El Carro | Arcana | criatura | propia |
| `s2_9` | La Templanza | Arcana | hechizo | propia |
| `s2_10` | La Luna | Arcana | hechizo | propia |
| `s3_6` | Corazón del bosque | Mítica | criatura | propia |
| `s3_7` | La Emperatriz | Arcana | criatura | propia |
| `s3_8` | El Ermitaño | Arcana | criatura | propia |
| `s3_9` | La Estrella | Arcana | hechizo | propia |
| `s3_10` | El Mundo | Arcana | criatura | propia |
| `s4_6` | Devorasol | Mítica | criatura | propia |
| `s4_7` | El Loco | Arcana | criatura | propia |
| `s4_8` | La Rueda | Arcana | hechizo | propia |
| `s4_9` | La Muerte | Arcana | hechizo | propia |
| `s4_10` | El Juicio | Arcana | criatura | propia |
| `s1_13` | Coloso de magma | Mítica | criatura | prestada de `s1_4` |
| `s1_17` | Corona de llamas | Mítica | artefacto | prestada de `s1_7` |
| `s1_20` | Fénix del alba | Arcana | criatura | prestada de `s1_3` |
| `s2_13` | Leviatán dormido | Mítica | criatura | prestada de `s2_4` |
| `s2_20` | Kraken de las profundidades | Arcana | criatura | prestada de `s2_7` |
| `s3_13` | Treant milenario | Mítica | criatura | prestada de `s3_4` |
| `s3_17` | Raíz madre | Mítica | artefacto | prestada de `s3_7` |
| `s3_20` | Gran Ent guardián | Arcana | criatura | prestada de `s3_8` |
| `s4_13` | Devorador de estrellas | Mítica | criatura | prestada de `s4_3` |
| `s4_16` | Reloj de luna | Mítica | artefacto | prestada de `s4_8` |
| `s4_20` | Señor de la noche | Arcana | criatura | prestada de `s4_10` |
| `s3_21` | Semilla del mundo | Mítica | hechizo | prestada de `s3_9` |
| `s1_24` | Dragón de la aurora | Mítica | criatura | prestada de `s1_10` |
| `s4_25` | Caballero sin sombra | Mítica | criatura | prestada de `s4_6` |
| `s1_26` | Guardia del Sol | Mítica | refuerzo | prestada de `s1_7` |
| `s4_23` | Hurto del alma | Mítica | hechizo | prestada de `s4_3` |
| `s1_43` | Rey Calabaza | Mítica | criatura | propia |
| `s2_41` | Dama de la Gran Ola | Arcana | criatura | propia |
| `s2_42` | Último vals | Mítica | criatura | propia |
| `s3_42` | Cuervo tuerto | Mítica | criatura | propia |
| `s3_43` | Unicornio de la última luz | Arcana | criatura | propia |
| `s4_41` | Tejedora de pesadillas | Mítica | criatura | propia |
| `s4_87` | El croupier ciego | Mítica | criatura | prestada de `s4_8` |
| `s4_88` | El Tahúr sin sombra | Mítica | criatura | prestada de `s4_25` |
| `s4_89` | Cazadora de eclipses | Mítica | criatura | prestada de `s4_24` |
| `s4_90` | Sacerdotisa de la luna negra | Mítica | criatura | prestada de `s4_41` |
| `s4_91` | Eclipse menor | Mítica | hechizo | prestada de `s4_10` |
| `s4_92` | Medianoche | Mítica | hechizo | prestada de `s4_16` |
| `s4_93` | Devorador de lunas | Mítica | criatura | prestada de `s4_13` |
| `s4_94` | Nigromante del velo | Mítica | criatura | prestada de `s4_33` |
| `s4_95` | Espejo de obsidiana | Mítica | artefacto | prestada de `s4_3` |
| `s4_96` | Mil ojos | Mítica | hechizo | prestada de `s4_5` |
| `s4_97` | La Reina Velada | Arcana | criatura | prestada de `s4_10` |
| `s4_98` | Eclipse total | Arcana | hechizo | prestada de `s4_6` |
| `s4_99` | El Ojo que no duerme | Arcana | criatura | prestada de `s4_5` |
| `s4_100` | El Velo del mundo | Arcana | artefacto | prestada de `s4_18` |
| `s4_101` | La Sombra del Tahúr | Arcana | criatura | prestada de `s4_25` |
| `s1_46` | La Reina de ceniza | Arcana | criatura | prestada de `s1_10` |
| `s1_47` | Guardia de la Reina | Mítica | refuerzo | prestada de `s1_26` |
| `s1_58` | Martillo del padre | Mítica | equipo | prestada de `s1_13` |
| `s1_60` | Cuerno de la carga | Mítica | artefacto | prestada de `s1_17` |
| `s2_46` | Capitán ahogado | Mítica | criatura | prestada de `s2_13` |
| `s2_53` | Perla del oráculo | Mítica | equipo | prestada de `s2_43` |
| `s2_58` | Corona de coral | Mítica | equipo | prestada de `s2_20` |
| `s2_61` | El Ojo del faro | Arcana | artefacto | prestada de `s2_41` |
| `s3_52` | Guardabosques | Mítica | refuerzo | prestada de `s3_13` |
| `s3_58` | Coraza de corteza | Mítica | equipo | prestada de `s3_20` |
| `s3_59` | Huerto de los nombres | Mítica | artefacto | prestada de `s3_21` |
| `s3_61` | El Primer Árbol | Arcana | artefacto | prestada de `s3_10` |
| `s4_104` | Guante de carterista | Mítica | equipo | prestada de `s4_65` |

## 6. Sonidos

- Kenney (dominio público, packs de interfaz, casino y RPG): https://kenney.nl/assets
- Pixabay, efectos de sonido gratis sin créditos: https://pixabay.com/sound-effects/
- Freesound (filtra por licencia Creative Commons 0): https://freesound.org
- Sonniss GDC, packs profesionales gratis para juegos: https://sonniss.com/gameaudiogdc
- jsfxr, para hacer sonidos retro tú mismo: https://sfxr.me
- OpenGameArt (sección de sonido): https://opengameart.org

Los que más faltan: monedas (`coin`), Milo (seducir, risita, quejido), Tsukiko (risa dulce, susurro, veneno), activar reliquia,
muerte súbita, mejorar carta y una por cada mano de póker. Pásamelos en .ogg, .wav o .mp3 y dime para qué es cada uno.
