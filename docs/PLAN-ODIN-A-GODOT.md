# Plan: llevar a Godot lo que tiene la versión Odin de The Last Tower

Godot es la versión que se desarrolla. Es por turnos (Espacio termina el turno). Este documento solo planifica: no cambia código del juego.

Base de la comparación: Godot en el commit `9b915f4`; Odin en la rama `odin`, commit `e63e9b3` (`C:\Users\thor\dev\tlt-2d`).

## 0. Resumen

- Hoy Godot es un tablero con cartas: entran 3 enemigos al azar por turno, sin fin. No hay victoria, derrota, rondas, mazo, experiencia, árbol de habilidades, menús ni guardado.
- Odin tiene ese juego completo, pero **varias cosas no funcionan como dicen** (sección 6). Se porta la intención, no el fallo.
- Los problemas de turno conocidos no llevan una fase aparte: cada uno se arregla en el paso que porta esa parte del juego. El primer paso es el de las cartas de ataque.
- Las decisiones que te tocan están en la sección 4. Cada una tiene una recomendación.

---

## 1. "A veces las cartas de ataque no disparan"

Lo he reproducido en Godot sin ventana, simulando clics. No lo he probado jugando a mano.

### 1.1 Causas, de la más probable a la menos

| # | Qué te pasa a ti | ¿Fallo o regla? | ¿Reproducido? | Cómo lo hace Odin | Qué hacer (paso 1) |
|---|---|---|---|---|---|
| 1 | Atacas a un caballo, la carta se gasta y no pasa nada. El caballo esquiva (20 %). Si no tiene a dónde moverse, ni se mueve. | Regla, pero invisible: **fallo de información** | Sí, incluido el caballo rodeado | Misma regla, pero muestra "Dodge" y suena un galope | Texto "¡Esquivado!" siempre |
| 2 | Haces clic en un enemigo de otro tipo (carta de peón sobre alfil). No pasa nada y la carta sigue elegida. | Regla nunca explicada | Sí | Igual, también en silencio | Aviso "Esta carta solo ataca peones" y marcar los objetivos válidos |
| 3 | La niebla bloquea el clic **aunque esté detrás del enemigo**. Además dura 20 segundos reales, no turnos. | Bloquear es regla; hacerlo desde detrás es fallo | Sí (niebla centrada detrás del peón) | Solo bloquea si el rayo toca la niebla por encima del suelo; dura 2 turnos | Decisión D4 |
| 4 | Usaste el cañón y, sin disparar, elegiste una carta de ataque: tu clic **dispara el cañón** y la carta de ataque se queda en la mano. Sigue así incluso en el turno siguiente. | Fallo | Sí | No ocurre: el cañón solo actúa mientras está elegido | Elegir otra carta o terminar el turno cancela la puntería |
| 5 | Terminas el turno con una carta elegida y en la mano hay niebla: la carta **parece elegida pero no lo está**. Los clics en enemigos no hacen nada hasta volver a pulsar la carta. | Fallo | Sí | **Tiene el mismo fallo** (leído, no ejecutado) | Al terminar el turno se deselecciona todo |
| 6 | Un enemigo de la fila de delante "se come" el clic: apuntas al de atrás y el juego elige al de delante; si no es del tipo de la carta, no pasa nada. | Límite de la forma de apuntar, sin aviso | Sí: con un rey delante, el 86 % de los puntos del modelo del peón elegían al rey (incluye la parte que el rey ya tapa a la vista) | No lo sufre: se salta los enemigos que la carta no puede atacar | Entre los enemigos bajo el cursor, elegir el que la carta puede atacar; resaltarlo al pasar el ratón |
| 7 | Dos cartas seguidas sobre el mismo peón: la segunda se gasta sin efecto. | Fallo menor | Solo leído en el código | Posible también | Un enemigo ya condenado no se puede elegir |

Descartado:

- **La caja de clic del enemigo** cubre el 100 % de su modelo cuando está solo (probado con las 5 piezas).
- **La flecha** no pierde el blanco: si el objetivo muere antes, desaparece sin más (es el caso 7).

Archivos: `scripts/CardManager.gd` (`_unhandled_input`, `get_enemy_under_mouse`, `select_card_for_play`), `scripts/card.gd` (`attack_enemy`), `scripts/Arrow.gd`, `scripts/FogCloud.gd`, `scripts/GameManager.gd` (`do_resolve_phase`).

### 1.2 Otros fallos de turno (todos reproducidos en Godot)

| Fallo | Resultado medido | Se arregla en |
|---|---|---|
| Se pueden usar cartas durante el turno enemigo | La carta se gastó en el turno enemigo | Paso 1 |
| Una carta que se está quemando aún se puede usar otra vez | Una sola carta mató a dos peones | Paso 1 |
| Un caballo junto a la torre que esquiva **ataca en tu turno** | La torre perdió 1 de vida durante el turno del jugador | Paso 1 |
| La puntería del cañón sobrevive al fin de turno | Sigue activa al turno siguiente | Paso 1 |
| Se puede abrir un segundo medidor del halo | 2 medidores a la vez | Paso 1 |
| La niebla deja la carta elegida "a medias" | Causa 5 | Paso 1 |
| Las minas se saltan enemigos | De 6 peones sobre tierra, sobrevivieron 3 | Paso 2 |
| El cañón se salta enemigos (mismo error) | De 7 peones en el área, sobrevivieron 3 | Paso 2 |
| La tecla Q rellena la mano cuando quieras, sin límite de ataques | Mano llena con un toque | Paso 3 |
| La torre no puede morir | Vida en -81 y el juego sigue | Paso 4 |

---

## 2. Tabla de diferencias

"Portar" = traerlo de Odin. "Ya está" = no hay nada que hacer. "Godot" = se queda lo de Godot. "Dn" = decisión de la sección 4.

### 2.1 Turnos, rondas, victoria y derrota

| Cosa | Odin | Godot | Qué hacer |
|---|---|---|---|
| Orden del turno | Tu turno → Espacio → cartas automáticas (niebla) y foso → los enemigos actúan uno a uno → entran 3 → tu turno | Igual, sin la parte del foso; los enemigos actúan uno a uno | Ya está; añadir foso (paso 6) |
| Acciones por turno | 2 cartas jugadas (más con habilidades). Aviso "No Actions Left!". La niebla no cuenta | Sin límite | Portar |
| Rondas | Ronda 1, 2, 3… sin fin; mapa, mazo y enemigos nuevos; vida al máximo; se quitan fosos y nieblas | El número de ronda no cambia nunca | Portar |
| Enemigos al empezar la ronda | R1: 3 peones. R2: +1 caballo. R3: +1 alfil. R4+: 3 peones, 2 caballos, 1 alfil | 3 al azar entre los 5 tipos (puede salir un rey) | Portar |
| Bolsa de enemigos (cuántos quedan por salir) | R1: 10 peones, 2 alfiles. R2: 10 P, 3 C, 3 A. R3: 15 P, 6 C, 6 A, 1 reina. R4+: 15 P, 10 C, 8 A, 1 reina, 1 rey | No existe | Portar (D2) |
| Niveles escritos | 9 bolsas en el archivo, pero solo se usan las 4 primeras | — | Portar 4; las rondas posteriores repiten la 4.ª |
| Dónde aparecen | 6 puntos fijos a 12 casillas | Casilla libre al azar a 10 | D2 |
| Victoria de ronda | Sin enemigos en el tablero ni en la bolsa → "Round complete! Press SPACE" | No existe | Portar |
| Derrota | Vida 0 → "GAME OVER"; R reinicia (no lo dice en pantalla) | No existe | Portar, con botón visible |

Odin: `game/round.odin`, `game/enemies.odin`, `game/player.odin`, `config/levels.json`. Godot: `scripts/GameManager.gd`, `scripts/EnemyManager.gd`.

### 2.2 Mazo, mano y descarte

| Cosa | Odin | Godot | Qué hacer |
|---|---|---|---|
| Mazo | Finito, barajado, con pila de descarte que vuelve al mazo al agotarse | No existe: cada robo es una carta al azar de 10 tipos | Portar |
| Mazo por ronda | R1: 5 peón, 3 alfil, 1 halo, 1 cañón, 1 foso. R2: 5 peón, 3 caballo, 3 alfil. R3: + 2 reina. R4+: 5 P, 3 C, 3 A, 2 reina, 2 rey, 1 niebla. Más las desbloqueadas | — | Portar |
| Límite de mano | 5 | 5 huecos | Ya está |
| Robo | Automático al empezar tu turno: rellena huecos | Manual con Q, cuando sea | D1 |
| Descarte | Clic derecho marca, clic en la pila descarta; 1 por turno; se repone al momento; no se puede tras haber atacado | Clic derecho marca (máx. 2), P descarta, sin límite de veces | Portar los límites; conservar P y permitir además clic en la pila |

Odin: `game/deck.odin`, `game/hand.odin`, `game/input.odin`. Godot: `scripts/CardManager.gd`.

### 2.3 Cartas

| Carta | Odin | Godot | Qué hacer |
|---|---|---|---|
| Ataque (peón, caballo, alfil, reina, rey) | Solo a su tipo; 1 de daño + habilidades | Solo a su tipo; 1 de daño; dispara una flecha | Ya está; sumar bonificaciones (paso 10) |
| Cañón | 1 de daño (+1 con habilidad) en 19 casillas (radio 2). Daña 1 a tu torre si el área incluye su casilla central | 1 de daño en 7 casillas (radio 1); no daña la torre | D5 |
| Minas | 1 de daño (+1) a todo enemigo sobre tierra | Igual, pero se salta enemigos | Ya está; arreglar |
| Halo | Medidor: pulsa Espacio en el 20 % central. Acierto: onda que hace 1 a cada enemigo. Fallo: 1 a tu torre | Lo mismo | Ya está; un solo medidor |
| Foso | 12 casillas alrededor de la torre. Con enemigo encima: 1 de daño (+1). Vacía: se hunde. Un enemigo que quiere entrar tarda 2 turnos en rellenarla | Mismas 12 casillas y daño. El enemigo la rellena al instante y pierde ese turno | D6 |
| Niebla | Se juega sola al terminar el turno. Nube de radio 7 en una de 6 posiciones; dura 2 turnos; impide apuntar | Se juega sola. Nube pequeña en casilla al azar; dura 20 segundos | D4 |
| Cómo se activan las especiales | Elegir la carta y hacer otro clic en cualquier sitio (sin forma de arrepentirse salvo pulsar la misma carta) | Botón "Make It So!"; el cañón apunta con el ratón y se cancela con clic derecho | Godot |

Odin: `game/card.odin`, `game/events.odin`, `game/interaction.odin`, `game/fog.odin`. Godot: `scripts/card_resource.gd`, `scripts/card.gd`, `resources/cards/`.

### 2.4 Enemigos

| Enemigo | Vida (Odin = Godot) | Daño Odin / Godot | Casillas por turno Odin / Godot | Especial en Odin |
|---|---|---|---|---|
| Peón | 1 | 1 / 1 | 1 / 1 | Variantes de élite |
| Caballo | 2 | 1 / 1 | 2 / 1 | Esquiva 20 % (también en Godot) |
| Alfil | 2 | 2 / 1 | 3 / 1 | — |
| Reina | 3 | 1 (láser 3) / 1 | 1 / 1 | 30 % cada turno de ponerse a cargar el láser en vez de moverse; dispara al turno siguiente, desde donde esté |
| Rey | 4 | 3 / 1 | 2 / 1 | — |

Qué hacer: **portar** daño, velocidad y láser. La vida ya está. La casilla `moves_per_turn` existe en Godot pero no se usa.

Movimiento (igual idea en ambos): va a la casilla vecina libre más cercana a la torre; al llegar junto a ella se para y ataca **el turno siguiente**. En Godot pasa lo mismo: ya está.

Élites (solo Odin, solo peones, desde la ronda 4; probabilidad 20 % en R4 y +5 % por ronda; a partes iguales):

| Variante | Anillo | Efecto |
|---|---|---|
| Enfurecido | Amarillo | +1 casilla por turno |
| Acorazado | Azul | El primer golpe no hace daño ("BLOCKED") |
| Volátil | Rojo | Al atacar explota; al morir hace 2 a sus vecinos y a la torre (números: D7) |

Odin: `game/enemies.odin`, `game/game.odin` (`clean_enemies`), `config/config.json`. Godot: `scripts/enemy.gd`, `scripts/EnemyManager.gd`, `resources/enemies/`.

### 2.5 Experiencia y árbol de habilidades (todo falta en Godot: portar)

- Experiencia por muerte: peón 1, caballo 1, alfil 2, reina 3, rey 5.
- Niveles: 2 con 10, 3 con 20, 4 con 40 y luego cada 20; máximo 25 (460). Un punto por nivel.
- El árbol se abre con K, o solo al ganar una ronda si tienes puntos. Se puede devolver un punto de una habilidad que no tenga otras colgando.
- Las cartas desbloqueadas entran en el mazo **en la ronda siguiente**.
- Los 29 nodos están marcados como implementados (`is_implemented`), pero **dos no hacen nada** (marcados ⚠).

| Habilidad | Efecto | Coste | Nivel | Requiere |
|---|---|---|---|---|
| Citadel Core | Raíz | 0 | 1 | — |
| Sharp Vengeance | +1 daño de las cartas de ataque | 1 | 2 | Raíz |
| Knightbreaker | +1 daño extra a caballos (se pierde al cargar) | 1 | 3 | Sharp Vengeance |
| Gunpowder | Carta Cañón | 1 | 2 | Sharp Vengeance |
| Demolition | Carta Minas | 2 | 4 | Gunpowder |
| Blast Mastery | Cañón +1 | 2 | 5 | Demolition |
| Siegebreaker | Minas +1 | 2 | 5 | Knightbreaker y Demolition |
| Royal Writ | Carta Atacar Reina | 3 | 7 | Siegebreaker |
| Warlord | Carta Atacar Rey | 3 | 9 | Royal Writ |
| Iron Skin I / II / III | +2 / +2 / +3 vida máxima | 1 / 1 / 2 | 1 / 3 / 6 | En cadena desde la raíz |
| Spike Walls | Quien ataca recibe 1 | 1 | 2 | Raíz |
| Barbed Ramparts | Púas +1 | 2 | 4 | Spike Walls |
| Moatworks | Carta Foso | 2 | 5 | Barbed Ramparts |
| Drowning Grounds | Foso +1 | 2 | 7 | Moatworks |
| ⚠ Fast Learner I | +15 % experiencia: **no suma nada** | 1 | 1 | Raíz |
| Fast Learner II | +15 % más: solo sube 1 punto al matar un rey | 1 | 4 | Fast Learner I |
| Divine Intervention | Carta Halo | 2 | 3 | Fast Learner I |
| Veilcraft | Carta Niebla | 2 | 5 | Divine Intervention |
| ⚠ Battle Planning | Robar 1 más: **no hace nada** (la mano ya está llena) | 3 | 7 | Fast Learner II |
| Royal Study | Carta Atacar Alfil | 2 | 6 | Battle Planning |
| Tactician I / II | +1 acción por turno | 2 / 3 | 4 / 8 | En cadena desde la raíz |
| Quartermaster I / II | +1 descarte por turno | 1 / 2 | 3 / 6 | En cadena desde la raíz |
| Field Medic I / II | Recupera 1 de vida más por turno | 1 / 2 | 3 / 7 | En cadena desde la raíz |
| Marshal's Decree | Carta Atacar Caballo | 3 | 8 | Tactician II, Quartermaster II y Field Medic II |

Odin: `game/skills.odin`, `game/player.odin`.

### 2.6 Pantalla, menús, guardado y sonido

| Cosa | Odin | Godot | Qué hacer |
|---|---|---|---|
| Vida de la torre | Barra no; números con la tecla H (ocultos por defecto). 20 al empezar | 20, sin mostrar | Portar, **siempre visible** |
| Vida de enemigos | Con H. Al pasar el ratón: a medias (código sin conectar) | No | Portar H y hacer el ratón |
| Barra de experiencia, "Actions 2/2", aviso de puntos, "SPACE to end turn", pila de mazo y descarte | Sí | No | Portar |
| Menú | Nueva partida (con nombre), Cargar, Música, Sonido, MSAA, Salir; Esc lo abre y cierra | No | Portar; añadir "Continuar" |
| Pausa | No existe (estado declarado, sin usar); el menú de Esc hace de pausa | No | Pausa = menú |
| "Sound: ON/OFF" | **No hace nada** | — | Portar haciéndolo funcionar |
| MSAA en el menú | Dudoso: cambia el ajuste con la ventana ya creada y no se guarda | Fijo en el proyecto | No portar |
| Guardado | Ranuras con nombre; guarda solo al cambiar de ronda (y Ctrl+S / Ctrl+O). Ronda, vida, experiencia, habilidades y cartas | No | Portar (paso 13) |
| Música | 2 temas; uno al azar al arrancar | No | Portar |
| Sonidos | Mover pieza, caída, elegir carta, esquiva, carga y disparo de la reina, niebla/foso | Solo caída | Portar |

Odin: `game/ui.odin`, `game/ui_main_menu.odin`, `game/save_load.odin`, `game/resources.odin`.

### 2.7 Efectos, cámara, mando, ajustes y trucos

| Cosa | Odin | Godot | Qué hacer |
|---|---|---|---|
| Explosiones, números de daño, enemigos cayendo y encogiendo | Sí | Sí | Ya está |
| Textos "Dodge", "BLOCKED", "CHARGING!", "BOOM!", "Shoring!", "+vida", "CRITICAL!", "MISS!" | Sí | Solo números | Portar, cada uno con su mecánica |
| Sacudida de cámara | Sí | No | Portar |
| Transición entre rondas (la torre sube, la cámara se desliza, mapa nuevo) | Sí | No | Portar |
| Animaciones de robar, volar al descarte y rebarajar | Sí | Entrada lateral y quemado | Portar robar y rebarajar; conservar el quemado |
| Fondo espacial, niebla en el borde, anillos de élite, sol que gira | Sí | Cielo por defecto | Portar anillos (paso 9); lo demás es opcional (paso 15) |
| Cursor propio | Sí | No | Portar |
| Cámara | Perspectiva desde un lado; rueda hace zoom; arrastrar con clic derecho | Desde delante; WASD mueve; sin zoom | D9 |
| Mando | Solo el gatillo derecho hace de Espacio; **prácticamente sin hacer** | No | D10 |
| Valores de ajuste | `config/config.json` y `levels.json`, incluidos dentro del ejecutable (recarga en vivo desactivada). `camera_move_speed` y `use_outline_shader` no se usan | Repartidos en el código y en `resources/` | Portar a archivos de recursos editables en Godot |
| Trucos | G: datos en pantalla; º (tecla `` ` ``): 999 puntos y sin requisitos (no te hace invencible); P: ronda siguiente; R: reiniciar | Ninguno | Portar solo en versión de desarrollo |

---

## 3. Lo que Godot tiene y hay que conservar

Odin **también** tiene la esquiva del caballo y los números de daño flotantes; no son exclusivos de Godot. Se conservan igualmente, con el aspecto de Godot.

- Botón "Make It So!" para las especiales y cancelar el cañón con clic derecho.
- Carta que se inclina en 3D al pasar el ratón y se quema al usarse.
- Flecha que sale de la torre.
- Números de daño en arco (naranja en enemigos, rojo en la torre).
- Cámara con WASD.
- Hierba con viento, agua y niebla volumétrica propias.
- La prueba automática de turnos (`tests/turn_test.gd`). Hoy pasa entera: 24 comprobaciones, 0 fallos (Godot 4.7).

---

## 4. Decisiones tuyas

| | Pregunta | Opciones | Recomiendo |
|---|---|---|---|
| **D1** | ¿Cómo se rellena la mano? | (a) Sola al empezar tu turno (Odin). (b) Con Q, una vez por turno | **(a)**: es lo que da sentido al mazo y al límite de acciones |
| **D2** | ¿Enemigos finitos y dónde aparecen? | (a) Bolsas de Odin y sus 6 puntos fijos. (b) Bolsas de Odin, casilla libre al azar en un anillo. (c) Sin fin, como ahora | **(b)**, anillo a 12 casillas: permite ganar la ronda y evita que se apilen en los 6 puntos |
| **D3** | Al esquivar, ¿el caballo puede atacar en tu turno? | (a) No: solo se mueve. (b) Sí, como hacen hoy las dos versiones | **(a)**: en un juego por turnos, nada te daña en tu turno. El plan asume (a) |
| **D4** | ¿Qué tapa la niebla y cuánto dura? | (a) Tapa a los enemigos que están **dentro**; dura 2 turnos. (b) Tapa cualquier clic que la atraviese | **(a)**: se entiende de un vistazo. Posiciones de Odin; el tamaño se ajusta mirándolo |
| **D5** | ¿Área del cañón? | (a) 7 casillas (Godot). (b) 19 casillas y te daña si cae sobre la torre (Odin) | **(b)**: es la versión más trabajada y el daño propio le da riesgo |
| **D6** | ¿Cuánto frena el foso? | (a) 1 turno (Godot). (b) 2 turnos, con aviso "Shoring!" (Odin) | **(b)**: con enemigos que avanzan 2–3 casillas, 1 turno sabe a poco |
| **D7** | ¿Daño de un volátil al explotar contra la torre? | (a) Lo que hace Odin: 5 + 2 por cada casilla de la torre que toque (9 en la prueba). (b) 5 en total. (c) 2 en total | **(b)**: 9 de 20 de vida por un peón parece un error |
| **D8** | ¿Qué hace "Battle Planning", que hoy no hace nada? | (a) +1 carta de límite de mano. (b) +1 acción. (c) Quitarla | **(a)**: respeta lo que promete ("una carta más") |
| **D9** | ¿Qué cámara? | (a) La de Godot, añadiendo zoom con la rueda. (b) La vista lateral de Odin | **(a)** |
| **D10** | ¿Mando? | (a) Dejarlo para después. (b) Hacer soporte completo ahora | **(a)**: en Odin no hay nada que portar |
| **D11** | ¿Cuándo se pueden devolver puntos del árbol? | (a) Siempre (Odin). (b) Solo entre rondas | **(b)**: evita quitar y poner habilidades en mitad del turno |

**D1–D11 aprobadas tal como se recomiendan.**

---

## 5. Pasos, en orden

Cada paso es un pull request que se puede jugar y probar por separado. Tamaño: S pequeño, M mediano, L grande.

Para todas las pruebas automáticas (nuevas, en `tests/`, con el mismo estilo que `turn_test.gd`):

- Sin ventana, Godot lee el ratón real del sistema, así que no sirve para simular clics sobre enemigos. En el paso 1, separar "qué hay en este punto de la pantalla" para que la prueba pueda dar el punto.
- La ventana sin pantalla mide 64×64: la prueba debe fijar 1920×1080.
- Godot 4.7 reescribe archivos `.import` al importar el proyecto (es 4.6): no incluir esos cambios en los pull requests.

### Paso 1 — Cartas de ataque fiables (M) — ✅ Hecho
- **Notarás:** toda carta que no dispara te dice por qué; los objetivos válidos se ven; no se puede jugar fuera de tu turno.
- **Incluye:** causas 1–7 de la sección 1 y los fallos de turno marcados "Paso 1". La niebla pasa a durar turnos (D4).
- **Depende de:** nada (D3, D4).
- **Archivos:** `CardManager.gd`, `card.gd`, `Arrow.gd`, `EnemyManager.gd`, `GameManager.gd`, `FogCloud.gd`.
- **Prueba automática:** `tests/card_attack_test.gd`: acierto, tipo equivocado, caballo con y sin hueco, niebla delante y detrás, cañón cancelado al cambiar de carta, fin de turno, doble uso, turno enemigo.
- **A mano:** atacar cada tipo varias veces; elegir cañón y arrepentirte; terminar el turno con una carta elegida.

### Paso 2 — Cañón, minas y halo como en Odin (S) — ✅ Hecho
- **Notarás:** ningún enemigo se libra del área; cañón según D5.
- **Depende de:** paso 1.
- **Archivos:** `card_resource.gd`, `Cannonball.gd`, `hex_grid.gd` (resaltado del área), `Halo.gd`.
- **Prueba automática:** enemigos en el área y sobre tierra: todos reciben daño; daño a la torre.
- **A mano:** minas con muchos peones; cañón junto a la torre.

### Paso 3 — Mazo, descarte y acciones por turno (L) — ✅ Hecho
- **Notarás:** mazo y pila de descarte visibles, la mano se rellena sola, 2 acciones por turno, 1 descarte.
- **Depende de:** paso 1 (D1).
- **Archivos:** `CardManager.gd`, nuevo recurso de mazos (copia de `levels.json`), `game.tscn`, `project.godot` (acción Q).
- **Prueba automática:** composición del mazo, rebarajado, límite de acciones y descartes, la niebla no gasta acción.
- **A mano:** agotar el mazo y ver que vuelve.

### Paso 4 — Vida visible y derrota (S) — ✅ Hecho
- **Notarás:** ves tu vida y puedes perder.
- **Depende de:** nada.
- **Archivos:** `player.gd`, `GameManager.gd`, nueva interfaz.
- **Prueba automática:** a 0 de vida el juego termina y no acepta Espacio ni cartas; reiniciar deja todo limpio.
- **A mano:** dejarte matar y reiniciar.

### Paso 5 — Rondas, bolsas y victoria (M) — ✅ Hecho
- **Notarás:** la ronda se gana; la siguiente trae mapa, mazo y enemigos nuevos.
- **Depende de:** pasos 3 y 4 (D2).
- **Archivos:** `GameManager.gd`, `EnemyManager.gd`, `hex_grid.gd`, `grass_multimesh.gd`, recurso de niveles.
- **Ojo:** hoy, si el número de ronda cambia, la entrada de enemigos falla (solo está escrita la ronda 1). `turn_test.gd` da por hecho 3 enemigos por turno y habrá que ajustarlo.
- **Prueba automática:** tamaño de cada bolsa, enemigos iniciales, nunca dos en una casilla, victoria al vaciar.
- **A mano:** ganar dos rondas seguidas.

### Paso 6 — Movimiento, daño y foso (M) — ✅ Hecho
- **Notarás:** caballos, alfiles y reyes corren y pegan distinto; el foso frena (D6).
- **Depende de:** paso 5.
- **Archivos:** `resources/enemies/*.tres`, `enemy_resource.gd`, `enemy.gd`, `EnemyManager.gd`, `hex_grid.gd`.
- **Prueba automática:** casillas y daño por tipo; dos turnos de foso; el que llega no ataca hasta el turno siguiente.
- **A mano:** dejar que cada tipo llegue a la torre.

### Paso 7 — Láser de la reina (S) — ✅ Hecho
- **Notarás:** la reina avisa ("CHARGING!") y dispara al turno siguiente.
- **Depende de:** paso 6.
- **Archivos:** `enemy.gd`, `EnemyManager.gd`, efecto nuevo.
- **Prueba automática:** forzar la carga; 3 de daño un turno después; si muere antes, no dispara.
- **A mano:** matar una reina mientras carga.

### Paso 8 — Herramientas de desarrollo (S) — ✅ Hecho
- **Notarás:** teclas para saltar de ronda, ver datos y dar puntos, solo en la versión de desarrollo. Ayudan a probar lo que sigue.
- **Depende de:** paso 5.
- **Archivos:** nuevo `scripts/debug.gd`, `project.godot`.
- **Prueba automática:** no hacen nada en una versión exportada.
- **A mano:** saltar a la ronda 4.

### Paso 9 — Peones de élite (M) — ✅ Hecho
- **Notarás:** desde la ronda 4, peones con anillo de color.
- **Depende de:** pasos 6 y 8 (D7).
- **Archivos:** `enemy.gd`, `EnemyManager.gd`, anillo nuevo.
- **Prueba automática:** cada variante; probabilidad por ronda; daño exacto del volátil.
- **A mano:** jugar la ronda 4.

### Paso 10 — Experiencia y nivel (S) — ✅ Hecho
- **Notarás:** barra de experiencia y nivel.
- **Depende de:** paso 5.
- **Archivos:** `player.gd`, interfaz.
- **Prueba automática:** experiencia por tipo, cortes de nivel, bonificaciones de porcentaje que acumulan decimales.
- **A mano:** ver subir la barra.

### Paso 11 — Árbol de habilidades: pantalla y mejoras de números (L) — ✅ Hecho
- **Notarás:** tecla K; vida, daño, acciones, descartes, curación, púas y experiencia.
- **Depende de:** pasos 3, 6 y 10 (D8, D11).
- **Archivos:** nuevo recurso de habilidades, nueva escena, `player.gd`, `CardManager.gd`.
- **Prueba automática:** requisitos, coste, devolver, partida nueva a cero, se puede seguir a la ronda siguiente con puntos sin gastar.
- **A mano:** recorrer el árbol con el ratón.

### Paso 12 — Cartas desbloqueables (S) — ✅ Hecho
- **Notarás:** las habilidades de carta añaden cartas al mazo de la ronda siguiente.
- **Depende de:** paso 11.
- **Archivos:** recurso de habilidades, `CardManager.gd`.
- **Prueba automática:** desbloquear, pasar de ronda, contar el mazo.
- **A mano:** desbloquear Cañón y encontrarlo.

### Paso 13 — Menú, opciones y guardado (L) — ✅ Hecho
- **Notarás:** menú principal, Continuar, ranuras, guardado automático entre rondas, Esc.
- **Depende de:** pasos 11 y 12.
- **Archivos:** nuevas escenas de menú, nuevo `scripts/save.gd` (en `user://`), `GameManager.gd`. No se leen las partidas de Odin.
- **Prueba automática:** guardar y cargar conserva **todo** (incluido Knightbreaker); cargar no hereda habilidades de la sesión.
- **A mano:** cerrar en la ronda 3 y continuar.

### Paso 14 — Sonido y música (S) — ✅ Hecho
- **Notarás:** música y sonidos; los dos interruptores funcionan.
- **Depende de:** paso 13 para los interruptores (los sonidos pueden ir antes). Licencias: sección 7.
- **Archivos:** `resources/sounds/`, nuevo gestor de audio.
- **Prueba automática:** cada acción pide su sonido; con sonido apagado no suena nada.
- **A mano:** escuchar un turno completo.

### Paso 15 — Acabado visual (M) — ✅ Hecho
- **Notarás:** transición de ronda, sacudida, animaciones de cartas, cursor, zoom, fondo.
- **Depende de:** paso 5 (D9).
- **Archivos:** `camera.gd`, `game.tscn`, `CardManager.gd`, shaders nuevos (los de Odin sirven de guía, no se copian).
- **Prueba automática:** la transición termina y devuelve el control.
- **A mano:** todo es a ojo.

### Paso 16 — Modelos nuevos de piezas (S) — ✅ Hecho
- **Notarás:** peón, reina y rey nuevos.
- **Depende de:** permiso de la sección 7.
- **Archivos:** `resources/models/enemies/`.
- **Prueba automática:** la caja de clic sigue cubriendo cada modelo.
- **A mano:** mirar tamaño y orientación.

---

## 6. Fallos y reglas dudosas de Odin que no hay que copiar

"Probado" = ejecutado en una copia temporal del código. "Leído" = visto en el código, sin ejecutar.

| Fallo | Cómo lo sé |
|---|---|
| Con puntos de habilidad sin gastar, **no se puede pasar de ronda**: Espacio abre el árbol una y otra vez (`round.odin`, `next_round`) | Probado |
| "Battle Planning" no hace nada: la mano sigue en 5 | Probado |
| "Fast Learner I" no suma experiencia (se redondea hacia abajo) | Probado |
| Nueva partida **conserva la experiencia** y puede conservar habilidades (`reset_skill_tree`) | Probado |
| Knightbreaker no se guarda: al cargar aparece comprada pero no hace nada | Probado |
| El volátil daña de más: 9 en la casilla probada | Probado |
| El caballo que esquiva junto a la torre ataca en tu turno | Leído |
| Una niebla que se juega sola deja la carta elegida "a medias" (`hand.odin`, `move_card_to_discard_pile`) | Leído |
| Los enemigos nuevos pueden aparecer encima de otros y quedar imposibles de elegir | Leído |
| Halo, minas y foso se activan con **cualquier** clic, aunque sea sobre otra cosa | Leído |
| "Sound: OFF" no apaga nada; reactivar la música la sube de volumen | Leído |
| Al cargar una partida avanzada recién abierto el juego, puede no sonar música | Leído |
| Cargar no limpia antes las habilidades de la sesión | Leído |
| Devolver "Iron Skin" en mitad del turno puede dejarte en 0 de vida sin "GAME OVER" | Leído |
| P salta de ronda siempre, incluso al escribir el nombre de la partida; R reinicia sin preguntar | Leído |
| Terminar el turno justo mientras una niebla aparece o desaparece colgaría el juego (difícil de provocar) | Leído |
| La barra de experiencia calcula mal el tramo del nivel 2 | Leído |
| A medias: vida al pasar el ratón, botones de interfaz, estado de pausa, mando | Leído |

Pruebas propias de Odin: con la orden normal (`odin test game`) **no compilan** en este equipo (error de enlazado LNK2005 con raylib). Con `-define:RAYLIB_SHARED=true`, compilando en una carpeta temporal, **pasan las 13**, con avisos de memoria sin liberar en las propias pruebas. No cubren los fallos de arriba. Compilador: `dev-2025-12-nightly`.

---

## 7. Archivos que copiar desde Odin

Origen: `C:\Users\thor\dev\tlt-2d\assets\`. Destino: `resources/`.

| Archivo | Para qué | Paso | Origen y licencia |
|---|---|---|---|
| `sounds/chess_slide.wav` | Mover pieza | 14 | **Desconocido** (sin datos) |
| `sounds/fog-swoosh.wav` | Niebla y foso | 14 | **Desconocido** |
| `sounds/microtick.wav` | Elegir carta | 14 | **Desconocido** |
| `sounds/queen-cannon.wav`, `sounds/star-rumble.wav` | Láser y carga | 14 | **Desconocido** |
| `sounds/gallop.wav` | Esquiva | 14 | Etiquetado "Marcelo Augusto / Papel Games, 2019". **Licencia desconocida** |
| `sounds/forest_breath.mp3`, `sounds/iron_at_the_gate.mp3` | Música | 14 | Temas propios. Confirma los derechos de uso antes de publicar |
| `textures/skills/*.png` (13) | Iconos del árbol (copiados a `resources/textures/skills/`) | 11 | **Desconocido** |
| `textures/cursor1.png`, `cursor2.png` (copiados a `resources/textures/cursor/`) | Cursor | 15 | Según el historial, de Gaby: confirma el permiso |
| `models/enemies/pawn_gaby.glb` (copiado; malla en `pawn_gaby_mesh.tres`) | Peón nuevo | 16 | Según su nombre e historial, de Gaby: confirma |
| `models/enemies/queen2.glb`, `king2.glb` (**no copiados**, ver paso 16) | Reina y rey nuevos | 16 | **Desconocido** (exportados desde Blender) |
| `fonts/Lato-Regular.ttf` | Letra | 4 | Copiada con su licencia OFL (`resources/fonts/Lato-OFL.txt`, de google/fonts) |

Ya están en Godot y son idénticos: las imágenes de cartas, `falling_impact.wav` y los modelos de peón, caballo, alfil, reina y rey antiguos. Su origen tampoco está documentado.

Diferente: `models/castle/tower.glb` no es igual en los dos proyectos. Mira cuál prefieres antes de tocarlo.

No copiar: `textures/cards/hq/` (sin usar), `models/other/ring.glb` (sin usar; el anillo se dibuja en el juego), `shaders/` (son para otro motor). El original de Blender está en `res/models.blend`.

---

## 8. Lo que no he podido comprobar

- No he jugado a ninguna de las dos versiones a mano: no he visto ni oído nada en pantalla.
- No sé cuál de las causas de la sección 1 es la que te ha pasado a ti.
- Los fallos de Odin marcados "Leído" no se han ejecutado.
- El origen y las licencias marcados como desconocidos.

---

## 9. Decisiones tomadas al implementar

Cosas que el plan no fijaba. Cámbialas si no te convencen.

### Paso 1

- Los textos nuevos van en inglés, como el resto del juego ("Dodged!", "Hidden by fog", "This card only attacks pawns").
- El enemigo que la carta puede atacar se marca con un anillo blanco en el suelo; el que está bajo el ratón, con uno más grande. (Era amarillo; cambiado en el paso 9 para no confundirlo con el peón enfurecido.)
- La niebla conserva su tamaño visual (tapa a quien esté a menos de 4,5 de su centro) y aparece en uno de 6 sitios a 7 casillas.
- Nadie entra en las casillas pegadas a la torre: un caballo que esquiva a su lado se mueve alrededor.
- Si terminas el turno con una flecha o un disparo en el aire, los enemigos esperan a que impacte.

### Paso 2

- El área del cañón se resalta coloreando las casillas, como antes, ahora las 19.
- El daño del cañón a la torre es 1, aunque el daño de la carta cambie.
- Las minas hacen el daño al instante; las explosiones son solo visuales.
- El halo daña a cada enemigo cuando el anillo llega a él, una sola vez.
- El material de las casillas se crea desde código (`hex_grid.gd`). Antes dependía de un cambio a mano en `dirt_tile.tres`, que Godot regenera desde `basic_ground_tile2.glb` al reimportar (4.7 lo hace al abrir el proyecto) y el tablero quedaba todo marrón. El archivo seguirá apareciendo como modificado al usar 4.7: no hace falta subirlo.

### Paso 3

- Los mazos por ronda están en `resources/decks/round_1.tres` a `round_4.tres` y se pueden editar en el inspector. Aún no se usan.
- Hasta que haya rondas (paso 5) se juega con `provisional.tres`: el mazo de la ronda 4 más 1 halo, 1 cañón, 1 foso y 1 minas (20 cartas), porque ya salen todos los enemigos.
- Las cartas jugadas, las descartadas y la niebla van a la pila de descarte; cuando el mazo se vacía, se baraja y vuelve.
- Una carta usa la acción al hacer efecto, no al seleccionarla. El halo la usa al abrir el medidor, aunque falles.
- El descarte se reemplaza al momento. No se puede descartar después de haber jugado una carta.
- La mano se rellena al empezar tu turno.

### Paso 4

- "Tower health: 20/20" arriba a la izquierda, en rojo cuando queda un cuarto o menos.
- Al llegar a 0 se oscurece la pantalla con "GAME OVER" y un botón "Restart" (solo con el ratón, para que Espacio no reinicie sin querer). No hay tecla R.
- El enemigo que da el último golpe es el último que actúa.
- La letra Lato se usa solo en la interfaz nueva; las cartas no cambian.

### Paso 5

- Las rondas están en `resources/levels/round_1.tres` a `round_4.tres` (bolsa, enemigos iniciales y mazo), editables en el inspector. De la 5 en adelante se repite la 4.
- Se ha quitado el mazo provisional.
- Los enemigos llegan a un anillo a 12 casillas. Para que ninguno quedara detrás de la mano he movido la cámara 4 unidades hacia el jugador (mismo ángulo).
- "Round 1 - Enemies to come: 9" bajo la vida: lo que queda en la bolsa.
- La victoria salta en cuanto no queda nadie; las cartas y el mapa se cambian al pulsar Espacio. La torre recupera toda la vida y desaparecen fosos y nieblas.

### Paso 6

- Velocidad y daño están en `resources/enemies/*.tres`.
- El foso cuesta dos turnos: en el primero la pieza dice "Shoring!" y no avanza; en el segundo lo repite y la casilla se rellena; en el tercero pasa. (Odin tardaba uno más.)
- Una pieza rápida avanza hasta el borde del foso y empieza a rellenarlo ese mismo turno.
- Solo el primer paso puede ser lateral; los siguientes tienen que acercar a la torre.
- El caballo que esquiva da un solo paso y nunca entra en un foso ni lo rellena.

### Paso 7

- 30 % por turno de ponerse a cargar, también si está junto a la torre o llenando un foso. Dispara en su turno siguiente y ese turno no se mueve.
- Mientras carga, una línea roja la une con la torre (además del "CHARGING!").
- Las cartas no interrumpen la carga: hay que matarla. La niebla no la frena.

### Paso 8

- F1 datos, F2 siguiente ronda, F3 un punto de habilidad, F4 reiniciar (la P de Odin ya es descartar aquí).
- F2 solo funciona en tu turno o con la ronda ganada.
- Los puntos aún no sirven para nada: se gastarán en el árbol (paso 11).
- Funcionan en el editor y en exportaciones de depuración; una exportación "release" los quita. No se ha comprobado en una exportación (ver la comparación final).

### Paso 9

- Anillos: amarillo enfurecido, azul acorazado, rojo volátil.
- "BLOCKED" gasta la armadura con cualquier golpe (carta, cañón, minas, halo, foso o explosión).
- El volátil que ataca quita 5 a la torre, muere y su explosión no vuelve a dañarla (sí a sus vecinos, 2).
- Matado junto a la torre (a 2 casillas, donde atacan) le quita 2, aunque sea en tu turno. Una explosión puede encadenar otras.

### Paso 10

- Da experiencia cualquier enemigo que muere, también el volátil que explota contra la torre (como en Odin).
- La experiencia se guarda en centésimas enteras, así los porcentajes se acumulan sin errores de redondeo.
- Cada nivel ganado da un punto y lo avisa en pantalla («Level N! +1 skill point»). La barra va arriba, en el centro, y muestra el total y la meta del nivel.

### Paso 11

- Las 29 habilidades están en `scripts/skills.gd` (una tabla en código, no un recurso `.tres`). La pantalla es `scripts/skill_screen.gd`; el juego queda en pausa mientras está abierta.
- Las ventajas se calculan a partir de las habilidades aprendidas, en vez de sumar y restar valores: así no se descuadran al devolver puntos.
- Se abre con K en el turno del jugador o entre rondas, y sola al ganar una ronda con puntos. Se cierra con K, Esc o la X. Al abrirse, el árbol entero cabe en la ventana.
- Aprender se puede en cualquiera de esos momentos; devolver, solo entre rondas (D11).
- «+1 de daño» (Sharp Vengeance) afecta a las cartas de ataque, no a las de área. Spike Walls daña solo al que golpea cuerpo a cuerpo, no al láser de la reina.
- Field Medic repara al empezar cada turno. Battle Planning (D8) añade una sexta carta a la mano.
- Las habilidades que desbloquean cartas ya se pueden aprender; las cartas entran al mazo en el paso 12.

### Paso 12

- Cada habilidad de carta añade una copia al mazo, encima del mazo de la ronda, cuando empieza la ronda siguiente. Al devolverla (entre rondas) la carta ya no entra en la siguiente.
- La ayuda de esas habilidades lo dice en pantalla («The card joins your deck from the next round»).

### Paso 13

- El juego arranca en el menú principal (`scenes/MainMenu.tscn`); la escena `game.tscn` sigue funcionando sola, sin ranura.
- Cada ranura es un JSON en `user://saves/`. No se leen las partidas de Odin. Una partida dañada, de versión anterior o posterior, o que ya no está, muestra un mensaje; las demás no se tocan.
- Se guarda solo al ganar una ronda (apuntando a la siguiente), al aprender o devolver una habilidad en la pantalla de victoria y al empezar la ronda. Durante la ronda, Ctrl+S y «Save game» guardan cómo empezó la ronda (vida, experiencia, nivel, puntos, habilidades y mazo): cargar, «Continue», «Retry round» o salir a mitad de ronda no regalan experiencia, puntos ni curación, y lo gastado a mitad de ronda se deshace. El mensaje de guardado lo dice. Una partida ya escrita a mitad de ronda con el formato actual se carga con los valores que tiene.
- El primer turno de una ronda no repara vida, para que recargar no cure.
- Si la torre cae con una ranura activa, el botón pasa a ser «Retry round» y repite la ronda desde el último guardado.
- Nombres de ranura: letras, números, espacios, guiones. No se sobrescribe una partida con el mismo nombre. En «Load game» cada ranura tiene «Delete», con una confirmación que la nombra; también sirve para partidas dañadas o de otra versión. Borrar la partida que se está jugando la deja sin ranura, para que el autoguardado no la vuelva a crear.
- «Music» y «Sound» silencian cada uno su bus de audio y se recuerdan. La música llega en el paso 14. No se porta la opción MSAA.
- La pausa (menú y árbol) detiene también los temporizadores del turno enemigo.

### Paso 14

- El gestor es el autoload `Audio` (`scripts/audio.gd`); sustituye al nodo `AudioManager`.
- Suenan: piezas al moverse y al caer, golpe a la torre, explosión del volátil, elegir o marcar carta, esquiva, coraza, carga y disparo de la reina, niebla y foso. El mismo sonido pedido dos veces en 60 ms suena una vez.
- Volúmenes: efectos a -10 dB (el galope a 0 dB, está grabado bajo) y música a -14 dB (el 0,2 de Odin). Reactivar la música no la sube.
- Una de las dos canciones al azar al arrancar, en bucle, también en el menú.
- Los `.mp3` (16 MB entre los dos) van por Git LFS; los `.wav` van en Git normal, como `falling_impact.wav`.

### Paso 15

- Transición: la torre sube, la vista se desliza, aparece el mapa nuevo y la torre cae (1,6 s). Mientras dura no responde Espacio, K ni F2.
- Sacudida al golpear la torre, con flechas, cañón, minas, volátil y caída de piezas. Es un desplazamiento de la vista que vuelve exactamente a su sitio.
- Zoom con la rueda (D9) entre 45° y 80° de apertura; empieza en 75°.
- Las cartas salen de la pila del mazo; al rebarajar, unos dorsos pasan del descarte al mazo. El quemado se conserva.
- Cursor de maza; el punto que hace clic es el centro de la cabeza.
- Fondo de estrellas con un shader propio; la luz que da al tablero es la del cielo anterior (comparada en píxeles).
- No se hacen la niebla del borde ni el sol que gira (opcionales en 2.7).

### Paso 16

- Comparados en el juego, de cerca y con la cámara normal (tamaño, orientación, material y caja de clic).
- **Peón nuevo: sí.** Altura casi igual (1,16 frente a 1,15), de pie y centrado, rojo más vivo que se ve mejor, y 9.600 triángulos en vez de 60.000. Los anillos de élite se siguen distinguiendo.
- **Reina nueva: no, se queda la antigua.** No tiene corona; parece un alfil o una torre de discos.
- **Rey nuevo: no, se queda el antiguo.** No tiene cruz, el remate es plano y el tronco queda torcido; además es casi negro y se pierde sobre el tablero.
- La malla del peón nuevo se guarda con la escala del `.glb` ya aplicada, como las antiguas.

### Cosas de la tabla que ningún paso recogía

- Vida de los enemigos (2.6): la muestra la pieza bajo el ratón; H la muestra en todas. La niebla la oculta.
- «CRITICAL!» y «MISS!» (2.7): salen sobre la torre al resolver el medidor del halo.

### Comparación final con la tabla de la sección 2

Lo que sigue faltando o es distinto, y por qué. Lo que no aparece aquí está hecho.

| Cosa | Cómo ha quedado | Por qué |
|---|---|---|
| Mando | No hay soporte | D10 |
| Cámara | La de Godot con zoom de rueda; no se arrastra el tablero con clic derecho | D9 |
| Opción MSAA en el menú | No está | La tabla dice no portarla |
| Niebla en el borde y sol que gira | No están | Opcionales en 2.7 |
| Reina y rey nuevos | Se quedan los antiguos | Los nuevos se ven peor (paso 16) |
| Entrada y salida de cartas | Robar y rebarajar como en Odin; no vuelan al descarte, se queman | La tabla pide conservar el quemado |
| Tamaño de la niebla | Tapa a menos de 4,5 de su centro; la tabla cita "radio 7" para Odin | D4: el tamaño se ajusta mirándolo. Pruébalo |
| Valores de ajuste | Enemigos, cartas, mazos y rondas en `resources/`; habilidades, probabilidad de élite, acciones, experiencia, duración de la niebla y volúmenes están en el código | Portado solo en parte |
| Trucos | F1 datos, F2 ronda siguiente, F3 un punto respetando requisitos (no 999 sin requisitos), F4 reiniciar; solo en versión de desarrollo | P ya es descartar |
| Reiniciar con R | Botón "Restart" o "Retry round" | Evitar reinicios sin querer |
| Texto "Dodge" | "Dodged!" | Ya se usaba así |
| Partidas | Formato nuevo; no lee las de Odin | Formatos distintos |

Comprobado al final: todos los tests; una partida desde el menú con clics reales (rondas 1 y 2 ganadas, salir y continuar; en las rondas 3, 4 y 5 el programa de prueba cayó tres veces en cada una y las saltó con F2); cerrar la ventana con la X en plena partida, con el árbol y con el menú abiertos; y una exportación de depuración para Windows, que arranca en el menú y se cierra con la X. Dentro de la exportación no se ha jugado.
