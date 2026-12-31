# Changelog

Cada push a `main` se documenta aquí, el más reciente arriba (ver `.agents/dev_guidelines.md`, sección 12).

## 2026-12-31 · Limpieza de capturas sin enlazar

**Qué cambia**: se quitan 45 imágenes y GIF de `docs/capturas/` (33 MB) que ningún documento enlazaba. No toca el juego, así que no
publica actualización.

**Cómo se probó**: se buscó cada nombre en todo el repositorio. Siguen en el historial de git.

## 2026-12-27 · La defensa, con un solo frente, campana y cañón desintegrador

**Qué cambia** (pedido del equipo: "que sea como una base, defender de una sola línea y que lo demás esté tapado, pero la línea debe ser
más ancha y que tenga torres más altas; que vengan siempre de enfrente pero salgan un montón; una campana mágica para llamar o acumular
hordas disparándole; que por el día también se pueda construir; y un cañón desintegrador que se use una vez por ronda, se mejore y tarde
en cargarse, con kick e impact frames").

- **El castillo cierra un desfiladero**: una muralla recta de 80 m entre dos acantilados, con seis torres de 13 a 19 m, foso y baluarte. Por
  detrás y por los lados sólo hay roca.
- **La horda viene siempre de frente**, por tres portales, en filas, cuñas, columnas y enjambres. Son 2,4 veces más, y se reparten la vida y los
  golpes. Sin escudo ya no buscan la puerta: saltan la muralla y suben a por el cristal.
- **La campana**: cada hechizo que le des llama a una oleada más. Se acumulan y a los tres segundos de la última campanada salen todas
  juntas. Los llamados dejan más maná (un 20 % por oleada) y cada oleada llamada da una piedra más.
- **De día se construye**: torres, escudo, cristal, runas y cañón, con la horda encima. La piedra va cayendo según la derribas. Mejorar no
  cura lo que ya estaba roto.
- **El cañón desintegrador**: F para subirse, 4,4 segundos de carga, silencio, fotogramas de tinta, retroceso y un rayo que se barre
  con la mirada y deshace a quien pilla. A los jefes les quita como mucho una parte de su vida. Un disparo al día; bajarse antes de que
  dispare no lo gasta. Cuatro mejoras: más ancho, más largo y más daño a los jefes.
- **El mapa de la esquina** ahora es el desfiladero: portales arriba y castillo abajo.
- **Partidas guardadas**: se conservan. La tercera runa y el cañón empiezan sin mejorar.

![El frente](docs/capturas/defensa_frente.jpg)
![El tropel y la campana, desde la muralla](docs/capturas/defensa_tropel.jpg)
![Tres oleadas llamadas](docs/capturas/defensa_campana.jpg)
![El cañón cargando](docs/capturas/defensa_canon_carga.jpg)
![El disparo](docs/capturas/defensa_canon_tinta.jpg)
![El rayo](docs/capturas/defensa_canon_rayo.jpg)

**Cómo se probó:** las 57 pruebas del proyecto, con una nueva, `defense_castle` (nadie atraviesa el escudo ni la roca, un hechizo de verdad hace sonar
la campana, las oleadas se acumulan, construir de día no cura, el cañón deshace el pasillo una vez al día y se puede cancelar). El juego
exportado, con `pack_check`. Un bot ganó los quince días a ritmo normal; con tres veces menos daño cayó el día 12. Después se
suavizaron los tres primeros días. 120 enemigos a la vez cuestan 2,8 ms de guion por fotograma.

**Pendiente:** que lo juegue una persona, y medir los FPS en un equipo con gráfica.

## 2026-12-27 · Iconos pintados

**Qué cambia** (pedido del equipo: "los encuentro muy feos, usa SpriteCook para hacer los iconos").

- **Todos los iconos, pintados a mano**: elementos, Artes, mejoras del Grimorio, runas, dones, sueños, rangos, recursos, ratón y
  micrófono. El estilo lo eligió el equipo entre tres y es el mismo que en «Are u a wizard?».
- **El mago del marcador tiene cara**: barba, sombrero y túnica distintos en cada rango, y los ojos se le encienden al cargar.
- Los oscuros se aclaran y todos llevan un filo de tinta, para que se lean en pequeño.

![Los iconos pintados](docs/capturas/iconos_pintados.jpg)

**Cómo se probó:** capturas en el juego (HUD, runas, Espejo, Altar), `icons_smoke` y las pruebas de las pantallas tocadas, y el
paquete exportado con `pack_check`.
**Pendiente:** las caras de los bichos siguen saliendo de sus modelos 3D.

## 2026-12-26 · El castillo tiene un cristal que defender y un escudo que lo cubre entero

**Qué cambia** (pedido del equipo: "que el mapa también no sea tan feo y que el escudo mágico cubra todo el castillo, no solo las
puertas y que el objetivo de los enemigos sea un cristal que está arriba o algo así").

- **El escudo es una cúpula** sobre todo el castillo. La horda lo golpea por donde llegue, también la que vuela, y se ve dónde le dan.
  Cuanto menos aguanta, más rojo y con más huecos. Bajo él no te pueden pegar. Si cae, se levanta con F en el obelisco del patio.
- **El objetivo es un cristal** que flota en la azotea de la torre. Sin escudo, los enemigos entran por las puertas y saltan a la azotea
  a romperlo, los que vuelan lo rodean y los jefes le pegan desde abajo. Si se rompe, se repite el día.
- **Dos runas del patio te lanzan a la azotea** para defenderlo. A quien empujes fuera se cae y tiene que volver a subir.
- **El castillo y sus alrededores, rehechos**: foso con agua y puentes, plaza de losas con fuente y arriates, calzadas empedradas,
  portales de donde sale la horda, islas flotantes con cristales, menhires con runas, ruinas, campos de lavanda y trigo y árboles en
  flor. Son 36 piezas nuevas de Blender.
- **El mapa de la esquina** enseña el foso, las calzadas, el cristal y el escudo, y marca por dónde lo golpean.
- **Escudo y cristal, cada uno con su barra**. El escudo se mejora una vez, no por puertas. Las partidas guardadas conservan el nivel de
  la mejor puerta y recuperan la piedra de las demás.
- **Dificultad**: reajustada para los quince días con el objetivo nuevo.

![El castillo bajo su escudo](docs/capturas/defensa_escudo.jpg)
![El cristal de la azotea](docs/capturas/defensa_cristal.jpg)
![La horda contra el escudo](docs/capturas/defensa_escudo_horda.jpg)
![Sin escudo, a por el cristal](docs/capturas/defensa_asalto.jpg)
![De noche](docs/capturas/defensa_castillo_noche.jpg)

**Cómo se probó:** las 56 pruebas del proyecto, con casos nuevos en `defense` (cada especie golpea el escudo por fuera, llega al cristal si cae y
vuelve a subir si la empujan). El juego exportado, con `pack_check`. Un bot jugó los días 1 a 13 a ritmo normal: los ganó todos, con
dos derrotas en el día 8, que luego se suavizó sin volver a simularlo. Con tres veces menos daño perdió el día 15. Los hechizos hacen
entre el 59 y el 97 % del daño según el día.

**Pendiente:** que lo juegue una persona, sobre todo los días 8, 14 y 15; y medir los FPS en un equipo con gráfica.

## 2026-12-26 · Seis enemigos nuevos y escudos elementales

**Qué cambia** (pedido del equipo: "haz más variedad de enemigos y que los más avanzados tengan escudos elementales que tienes que
romper con el elemento correcto").

- **Seis especies nuevas**, modeladas en Blender con su esqueleto, sus animaciones, su voz y su retrato:

| Enemigo | Desde el día | Qué hace |
|---|---|---|
| Lobo de niebla | 5 | En manada, suelto por el prado y muy deprisa. Si te ve abajo, va a por ti. |
| Chamán de hueso | 8 | Dispara desde lejos y **les pone escudos a los demás**. |
| Medusa de tormenta | 11 | Flota por encima de la muralla, con escudo. |
| Erizo rodador | 12 | Rueda hecho una bola, con escudo. |
| Gólem de geoda | 13 | Muy resistente y con el escudo más gordo. |
| Caballero hueco | 14 | Escudo y, debajo, armadura. |

- **Escudos elementales**: una burbuja del color de su elemento, con el icono encima y un tramo de aro por cada golpe que aguanta.
  Sólo la rompe ese elemento; lo demás rebota y no quema, ni enfría, ni aturde. Un combinado que lleve el elemento vale por tres
  golpes, una torreta de ese elemento por medio, y un Arte sirve contra cualquiera. Al
  romperla, queda aturdido un segundo y los pedazos le quitan hasta un 40 % de la vida.
- **Se cuentan golpes, no daño**: un elemento recién comprado sirve igual que uno al máximo.
- **Nunca hay un escudo imposible**: cada día salen de uno a cuatro elementos, siempre entre los que ya tienes. La noche antes se ven
  en el marcador, para prepararse.
- **También lo llevan** el ariete (día 9), el trol (día 12) y los jefes desde la Caracolosa, que levantan otro distinto cada vez que
  pierden un cuarto de la vida.

![Las seis especies nuevas](docs/capturas/horda_nuevos.jpg)
![Los escudos, cada uno de su elemento](docs/capturas/horda_escudos.jpg)
![El dragón con su escudo](docs/capturas/horda_escudo_dragon.jpg)

**Cuánto cuesta**, con cincuenta a la vez: 184 llamadas de dibujo (la horda de antes, 181). Los triángulos suben de 608.000 a 984.000 con
la mezcla más pesada, llena de gólems, medusas y caballeros; en un día normal hay muchos menos. Se mide con `horde_bench.gd --late`.

**Cómo se probó:** casos nuevos en `defense_smoke` (qué elementos salen cada día, lo que rebota, lo que rompe, los combinados, las
Artes, los jefes y el chamán), los 56 smokes, el paquete exportado, capturas dentro del castillo y días sueltos simulados con el bot.
Los días 8 a 12, 14 y 15 se ganan; el 13 lo pierde el bot, también con la versión anterior.
**Pendiente:** que lo juegue una persona. En simulaciones largas y aceleradas, el juego se cerró de golpe alguna vez en el hilo de audio
del motor (señal 11). La versión anterior falla en el mismo sitio, así que no es de este cambio; falta encontrar la causa.

## 2026-12-26 · La horda, rehecha: más grande, con voz y con ganas de pegarte

**Qué cambia** (pedido del equipo: "una pasada de calidad a los monstruos, que tengan sonidos, te puedan atacar si te acercas
demasiado, tengan mejor animación de movimiento", "los bosses en especial deben ser enormes").

- **Los diez modelos son nuevos**, con esqueleto: una sola piel que se dobla, en vez de piezas sueltas. Cada especie tiene su forma
  de andar, atacar, marearse y salir por los aires, y el paso va a la par de lo que avanza: no patinan.
- **Más grandes**: los normales, entre 1,4 y 1,65 veces el tamaño de su modelo; el trol, 2,7. **Los tres jefes sobresalen por encima
  de la muralla**, hacen temblar el suelo al pisar y rugen al llegar.
- **Tienen voz**: cada especie gruñe al andar, grita al atacar y se queja al recibir. Son 78 sonidos, todos de grabaciones CC0.
  Sólo suenan los más cercanos.
- **Si te arrimas, te pegan**: se vuelven, avisan con un gesto y un grito, y sueltan el golpe. Apartarse a tiempo lo evita. Empuja y
  quita Reserva; sin Reserva, deja aturdido un momento sin poder lanzar. El sapo te escupe desde más lejos, el murciélago se tira en
  picado y la calabomba revienta. Detrás de la muralla, los de a pie no te alcanzan.

![Los tres jefes ante el castillo](docs/capturas/horda_jefes.jpg)
![La horda por el camino](docs/capturas/horda_camino.jpg)

**Cuánto cuesta**, con cincuenta a la vez, comparado con lo anterior: 169 llamadas de dibujo (antes 189), 584.000 triángulos (antes
641.000) y 2,3 ms de código por fotograma (antes 2,4). Se mide con `tests/tools/horde_bench.gd`.

**Cómo se probó:** `defense_smoke` (con casos nuevos del golpe al mago y del tamaño), `defense_spells_smoke`, `critters_smoke`,
`hardness_reserve_smoke`, el paquete exportado y capturas dentro del castillo.
**Pendiente:** los FPS del equipo no se pueden medir aquí, sin tarjeta gráfica. Los quince días, simulados con los tamaños nuevos, salen
igual de difíciles que antes; falta que los juegue una persona.

## 2026-12-26 · El castillo se construye a la vista y la horda llega por todas partes

**Qué cambia** (pedido del equipo: "se necesita una animación al construir", "que [el resumen] quede por encima de tu cursor hasta
que se vaya y que lo puedas quitar con un clic", "yo no pondría 3 caminos, sino solo 2, más enemigos que no vayan solo por el
camino, sino sueltos por ahí, que tengas un vuelo por defecto pero mejorable", "para ambos modos de juego pon todos los elementos
para comprar al mismo precio de nivel 1").

- **Construir se ve**: un sello se dibuja en el suelo, las piedras suben en espiral, la pieza baja y se clava con un golpe de luz,
  polvo y chispas. Lo tienen las torretas, las runas, las puertas y la torre, también al mejorarlas.
- **El resumen del día** sale por encima de la mira, con las cuentas una a una y una barra con tu parte del daño. Un clic lo quita y
  no lanza nada; los clics del primer medio segundo no cuentan, porque son del último hechizo.
- **Dos caminos en vez de tres** (sur y este). El tercer lado ahora es muralla con su escalera. A una partida empezada se le devuelve
  la piedra gastada en la puerta y la runa que ya no están.
- **Más enemigos y muchos sueltos**: del 20 % el primer día a la mitad el último salen de cualquier parte del bosque, rodean
  la muralla y buscan una puerta. Si te ven en el prado, van a por ti. Caben 50 a la vez.
- **En la defensa se vuela desde el primer día** (salta dos veces y mantén Espacio); la carga y la velocidad se mejoran en el
  Grimorio, como antes. En el modo del cristal, volar sigue siendo una estrella que se compra.
- **Los cinco elementos cuestan 100 de maná en los dos modos** y ninguno pide otro antes.
- Los quince días están reequilibrados para dos caminos. Fuera el anillo de baldosas de tierra sueltas que rodeaba el castillo: era
  del claro del cristal.

![Levantando una torreta](docs/capturas/defensa_construir.jpg)
![El resumen del día](docs/capturas/defensa_resumen.jpg)
![Enemigos sueltos](docs/capturas/defensa_sueltos.jpg)

**Cómo se probó:** `defense_smoke` comprueba además que todos los días traen sueltos, que ninguno atraviesa la muralla, que llegan a las
dos puertas y persiguen al mago si no vuela, que el resumen se quita con un clic, la devolución de piedra y los precios. Las 55
pruebas de humo y `pack_check` sobre el paquete exportado. Partidas que se juegan solas: a ritmo normal gana los quince días
sin perder ninguno y los hechizos hacen entre el 56 y el 94 % del daño (el día 13, el 42 %); disparando tres veces más despacio
repite el día 13. En el modo del cristal, `balance_sim` a ritmo normal acaba en 155
minutos (antes 167); el rato más largo sin poder comprar nada pasa de 364 a 464 s, y en la primera hora baja de 200 a 166 s.
**Pendiente:** que lo juegue una persona.

## 2026-12-26 · Todos los iconos, rehechos

**Qué cambia** (pedido del equipo: "todos los iconos del juego hay que hacerlos con más calidad, incluyendo las runas").

- **123 iconos nuevos** en lugar de los signos de píxeles: elementos, Artes, las mejoras del Grimorio, runas, dones del Legado,
  sueños del castillo, rangos, maná, piedra, astillas, Lágrimas, candados, ratón y micrófono. Son esculturas pequeñas con luz,
  relieve y contorno, como los modelos 3D del juego.
- **Nítidos a cualquier resolución**: se reducen al tamaño exacto de la pantalla en vez de agrandarse a cuadros.
- **Las runas son piedras talladas**, en su pantalla, sobre la mesa del Santuario y alrededor del mago.
- **El mago del marcador** es nuevo, cambia de túnica y sombrero con el rango, y los escudos de rango van a juego.
- **Los bichos del castillo** tienen retrato y cara nuevos, sacados de sus modelos 3D.
- Lo bloqueado o sin aprender sale apagado con el mismo dibujo.
- **Arreglado: las runas de las manos se quedaban pintadas sobre el Altar del Renacer** al abrirlo.

![Los iconos nuevos](docs/capturas/iconos_nuevos.jpg)
![En el juego: sueños, mesa de runas, Grimorio y barra de hechizos](docs/capturas/iconos_en_el_juego.jpg)

**Cómo se probó:** capturas de cada pantalla en el juego (Grimorio, libro, barra de hechizos, estaciones, runas, Espejo, Altar y
castillo); `icons_smoke` (nueva: ninguna mejora, runa, don, sueño ni rango se queda sin icono propio) y las pruebas de las pantallas
tocadas; `pack_check` sobre el paquete exportado.
**Pendiente:** al cambiar los modelos de los bichos hay que volver a sacar sus retratos (`horde.py --portraits`).

## 2026-12-26 · Título, icono e inicio nuevos

**Qué cambia** (pedido del equipo: "quiero que hagas el título, icono del juego, inicio, arte en general más bonito", "el
título-menú está medio abajo ya que el título ocupa mucho arriba").

- **Ilustración propia en el inicio**: el aprendiz, de espaldas, levanta su chispita ante el Cristal Madre al anochecer, con el
  castillo, la aldea y el bosque del juego. Son tres capas que se mueven un poco con el ratón; la chispa arde, el cristal
  destella y las estrellas titilan.
- **Logotipo tallado**: letras de oro agrietadas sobre astillas de cristal y un "?" de hielo, que se sigue pudiendo romper a golpes.
- **El menú sube y va a la izquierda**: antes empezaba en el píxel 140 de 360 y acababa en el 312; ahora va del 118 al 253, sin
  panel que tape el dibujo. Botones nuevos, un rombo señala el elegido y sólo se enciende uno a la vez.
- **Icono nuevo**, dibujado aparte para cada tamaño de Windows (de 16 a 256 px).
- **La pantalla de arranque y la de carga** usan la misma ilustración en penumbra.

![Antes y ahora](docs/capturas/titulo_antes_ahora.jpg)

**Cómo se probó:** capturas en español e inglés del menú, la defensa, las opciones y la carga; `boot`, `language_switch`,
`settings`, `localization`, `updates`, `progression` y `loop`; y `pack_check` sobre el paquete exportado.
**Pendiente:** el icono del `.exe` y la pantalla de arranque sólo cambian al descargar el juego de nuevo; lo demás llega solo.

## 2026-12-26 · La primera torreta ya se puede construir en el juego publicado

**Qué cambia** (pedido del equipo: "estoy aquí pero no pasa nada", al lado del haz de luz; y "demasiado IA el texto que sale al
empezar el día 1, quítalo o cámbialo").

- **Arreglado: "Defender el castillo" no funcionaba en el juego publicado.** Al empaquetar se perdían las tablas del modo (precios,
  vida de las puertas y la torre, oleadas): salía "TORRE 0", no se podía construir y no llegaba nadie. En el proyecto iba bien, y
  todo se había probado ahí. También se perdían los valores de los catorce sueños y los gestos de Babosín y Pelusín.
- **El paquete se prueba antes de publicarse**: se comparan sus 227 ficheros de datos con los del proyecto y el mago juega con él la
  primera noche: llega andando a la torre por la escalera, por la muralla y por el patio, construye con F, duerme y ve llegar la
  horda. Si algo falla, no se publica. `check_parzel.py` avisa además de la forma de escribir que lo provocaba.
- **Fuera el texto del principio** ("De día paras a la horda con tus hechizos..."). Otros dieciséis textos del modo son más cortos y
  directos, en español y en inglés.
- **Un error por fotograma menos**: sin las tablas, el mapa fallaba varias veces en cada fotograma y lo apuntaba en el registro.

![El cartel de la primera torreta](docs/capturas/defensa_primera_torreta.jpg)

**Cómo se probó:** `pack_check.gd` sobre el paquete exportado: falla con lo que estaba publicado y pasa con este. `defense_smoke`,
`localization_smoke` y `progression_smoke`.
**Pendiente:** el equipo jugaba a 19 FPS y sin tarjeta gráfica no se puede medir aquí. El castillo dibuja menos que el valle (unas
250-335 llamadas de dibujo frente a 2026, y la quinta parte de triángulos) y el haz de luz no se nota; falta saber cuánto va con
este parche.

## 2026-12-26 · La primera noche se entiende y la defensa eres tú

**Qué cambia** (pedido del equipo: "no entiendo el tutorial de construir la primera torre, me acerqué a esos círculos pero no pude
hacer nada", "se bugea esa alfombra", "el modo de juego debe ser más que nada tu poder contra los bichos [...] las torres deben
ayudar nada más").

- **La primera noche va paso a paso**: un cartel dice qué toca (1/3 torreta, 2/3 estrellas, 3/3 dormir) y un haz de luz, una flecha
  y los metros dicen dónde. Antes se despertaba al lado de la cama con `[F] DORMIR` delante: el F de "levanta una torreta con F"
  saltaba la noche entera, y de día los círculos no hacen nada. Ahora la cama espera a que se levante algo y no estorba al
  despertar.
- **Los círculos siempre contestan**: de día dicen que se construye de noche; sin piedra, cuánta falta. Al alba, el cartel lleva a
  la muralla y dice que disparar es cosa tuya.
- **Las torretas ayudan, no ganan**: pegan un tercio de lo que pegaban (siguen frenando, aturdiendo y parando voladores), las runas
  del camino, la mitad, y los sueños que las mejoran dan menos. A cambio, contra la horda tus hechizos hacen un 30 % más y **acertar devuelve Reserva**: se puede seguir
  lanzando. Al acabar el día se ve qué parte del daño fue tuya.
- **Se le puede dar a lo que golpea la puerta**: la barrera sale por delante de la muralla y el pretil deja asomarse. Antes el muro
  los tapaba salvo pegado al borde.
- **Arreglado: el Plasma y la Tormenta de Arena no hacían daño** al apuntar justo a un bicho de la horda.
- **La alfombra de la alcoba** y el aro de los solares ya no parpadean: tenían dos caras a la misma altura.
- El día 5 (Rey Gelatón) y los días 8, 9 y del 11 al 15 traen una horda algo más ligera, porque las torretas ya no la frenan tanto.

![La primera noche](docs/capturas/defensa_primera_noche.jpg)
![La alfombra](docs/capturas/defensa_alfombra.jpg)

**Cómo se probó:** `defense_smoke` recorre la lección con la tecla F, comprueba los seis solares desde el patio y desde arriba, que
desde el adarve y las esquinas se ve a quien golpea la puerta y que ninguna torreta a tope llega a medio golpe de mano por segundo;
`defense_spells_smoke` apunta los haces justo a un bicho. Partidas que se juegan solas: a ritmo normal gana los
quince días sin perder ninguno y los hechizos hacen entre el 73 y el 100 % del daño (el día 13, la mitad); antes había días en que
las torretas hacían más de la mitad. Disparando muy despacio pierde y repite algún día (5, 9 y 15).
**Pendiente:** que lo juegue una persona; el bot mide el reparto, no si se entiende.

## 2026-12-26 · Las constelaciones, esculpidas

**Qué cambia** (pedido del equipo, con una captura del Ciervo: "esa constelacion se ve muy feita").

- **Las nueve figuras del Grimorio son nuevas**: tienen volumen, luz y sombra, y están grabadas con trazos que siguen el pelo, las
  plumas, las escamas o la madera. Antes eran siluetas planas. Los ojos y las gemas brillan.
- **Las ramas siguen el dibujo**: la Escarcha sube por el cuello del Ciervo y acaba en su cornamenta, el Rayo recorre el cuerpo
  de la Serpiente, el Viento sube por el mástil, la Tierra trepa a la cumbre y el Arcano rodea el ojo hasta la pupila.
- **Las Artes** quedan junto al principio de su rama, sin una línea que cruce toda la figura, y sus nombres se pisan menos.
- Precios, efectos y requisitos no cambian, ni lo que ya se haya comprado.

![El Ciervo](docs/capturas/cielo_ciervo.jpg)

Las demás: [Mago](docs/capturas/cielo_mago.jpg), [Fénix](docs/capturas/cielo_fenix.jpg),
[Serpiente](docs/capturas/cielo_serpiente.jpg), [Navío](docs/capturas/cielo_navio.jpg), [Tortuga](docs/capturas/cielo_tortuga.jpg),
[Ojo](docs/capturas/cielo_ojo.jpg), [Corazón](docs/capturas/cielo_corazon.jpg), [Búho](docs/capturas/cielo_buho.jpg).

**Cómo se probó:** `sky_chart_smoke` (ninguna estrella encima de otra ni fuera del lienzo), `grimoire_click_smoke` (comprar con el
ratón) y capturas de las nueve a media partida.
**Pendiente:** verlo en una tarjeta gráfica de verdad (aquí sólo hay dibujado por software).

## 2026-12-26 · Defender el castillo, un modo nuevo

**Qué cambia** (pedido del equipo: "en vez de destruir un cristal hay que defender tu castillo de mago de hordas durante el día
para por la noche dormir y comprar las mejoras", "para los enemigos usa blender de la misma calidad [...] y bosses también").

- **DEFENDER EL CASTILLO en el título**, con su partida y sus mejoras aparte: la del cristal no se toca.
- **De día, la horda**: baja por uno, dos o tres caminos y rompe las puertas para llegar a la torre. Valen todos los hechizos,
  combinaciones y Artes. Cada bicho reventado suelta maná, que vuela solo hasta el mago. A él no lo matan: lo empujan y le
  vacían la Reserva. Si cae la torre era una pesadilla: se repite el día con parte del maná y algo de piedra.
- **De noche, se construye y se compra**: con la piedra del día, torretas (Brasas, Escarcha, Trueno y Roca) en las seis torres,
  puertas más duras, la torre y runas en los caminos (F). Con el maná, las constelaciones de siempre (Tab). Arriba se ve quién
  viene mañana y por dónde.
- **Al dormir, un sueño**: se elige uno de tres y dura toda la partida (14 en total: torretas que no duermen, puertas con espinas,
  una estrella que cae sobre el más fuerte...).
- **Siete enemigos, cada uno con su truco**: trasgo, carcomas en tropel, sapo que escupe de lejos, carnero con armadura, calabomba,
  murcigordo que pasa la muralla y trol de cantera. Se presentan de uno en uno, con su retrato y cómo pararlos.
- **Tres jefes**: el **Rey Gelatón** (día 5) salta y cae a plomo sobre la puerta; **Caracolosa, la Torre Andante** (día 10),
  bombardea desde lejos; **Carbonilla, el Dragón** (día 15), derrite puertas y su bramido apaga las torretas. Los tres piden
  ayuda cada vez que pierden un cuarto de vida.
- **Quince días y luego sin fin.** Todo en español y en inglés.

De los buenos del género: el día y la noche y saber siempre qué viene (Thronefall), pelear uno mismo entre trampas con los
caminos a la vista (Orcs Must Die), subir, reventar y dejar respirar (el Director de Left 4 Dead) y un enemigo nuevo cada vez,
que se entiende con verlo (Plants vs. Zombies). Lo propio: es el mismo mago, con sus dos manos y todos sus hechizos.

![Defender el castillo](docs/capturas/defensa.gif)
![La horda](docs/capturas/defensa_horda.jpg)
![De noche, a construir](docs/capturas/defensa_noche.jpg)

**Cómo se probó:** `defense_smoke` (reglas, oleadas, guardado, sueños, enemigos y jefes) y `defense_spells_smoke` (cada elemento,
combinación y Arte contra la horda), nuevas; el resto de pruebas, y partidas enteras que se juegan solas para medir el equilibrio
(el bot gana los quince días con las puertas ya tocadas en los días 8 y 9, y con el Rey y Caracolosa rompiéndole una).
**Pendiente:** jugarlo de verdad con ratón y en una tarjeta gráfica (aquí sólo hay dibujado por software); el equilibrio está medido
con un bot que dispara bien y no usa Artes, trampas ni combinados largos.

## 2026-12-26 · La Constelación vuelve al cielo

**Qué cambia** (pedido del equipo: "¿ese constelation no debería salir del cielo?").

- **La figura se arma arriba, en el cielo**, y desde allí bajan los cañonazos y la columna final. Antes flotaba delante del mago,
  tapando el cristal.
- **La cámara se mueve lo justo**: se busca el trozo de cielo despejado más cercano a donde se mira, y la mirada sube hasta que cabe
  la figura. Al empezar la salva vuelve a ser de quien juega.
- **Los aros del cañón** sólo se abren en el silencio, para que se reconozca la constelación; las franjas de cine son más finas.
- Sigue apuntando sola a la parte más grande y pega lo mismo.

**Cómo se probó:** `arts_smoke` comprueba que la figura está en alto y que el cristal no la tapa; `arts_sky_smoke`, que de espaldas
también acierta; y el hechizo grabado en partida.
**Pendiente:** justo debajo de una peña, donde no se ve cielo, la figura sale delante de ella.

![Orión en el cielo](docs/capturas/arte_constelacion.jpg)

![La columna baja del cielo](docs/capturas/arte_canon_estelar.jpg)

## 2026-12-26 · Cruel Sun espera a los dos clics y la Constelación es un cañón de verdad

**Qué cambia** (pedido del equipo: "no me gusta el sonido de constellation y el efecto tampoco, y es algo débil también, el
sonido es como un arma láser mala en vez de un cañón estelar", "cámbiale el nombre a Cruel Sun a la Forja Solar", "que
constellation apunte a la parte más grande que haya siempre, sin moverte tanto la cámara", "que cruel sun no empiece hasta que
aprietes los 2 clics, que solo salga una chispita" y "que el HUD de carga del sol sea más estético").

- **La Forja Solar se llama Cruel Sun**, también en inglés.
- **Cruel Sun espera**: al lanzarlo sale una chispa en lo alto y nada más. No corre el tiempo hasta que se aprietan los dos
  clics; entonces nace el sol. Con Z se guarda la chispa y devuelve la Reserva, sin recarga.
- **Su marcador es nuevo**: dos medias lunas de fuego a los lados del sol (tamaño y fuerza) y debajo un sol pequeño que enciende
  un rayo por octavo, con el tiempo que queda a cada lado.
- **Constelación, el efecto**: cada estrella de la figura dispara su cañonazo; el cielo se apaga, silencio, y cae una columna de
  cielo profundo que revienta en el cristal. Fuera el rayo dorado.
- **Constelación, el sonido**: cañonazos graves hechos con grabaciones reales, y el último con orquesta y coro. Fuera los
  sintetizadores.
- **Constelación, la puntería**: busca sola la parte más grande que quede (`CrystalSeeker`), aunque se dibuje mirando a otro lado.
  La figura sale delante, y la mirada sólo se corrige si el blanco no cabe en la pantalla.
- **Constelación, la fuerza**: entre un 10 % y un 90 % más según el nivel; ya sólo la gana Cruel Sun. Esencia por lanzamiento:

| Nivel | Antes | Ahora | Cruel Sun |
|---|---|---|---|
| 1 | 130 | 235 | 227 |
| 5 | 453 | 806 | 880 |
| 8 | 1.997 | 3.863 | 4.886 |
| 11 | 14.326 | 27.604 | 34.526 |
| 13 | 179.543 | 196.127 | 306.121 |
| 14 | 276.102 | 387.396 | 494.706 |
| 15 | 492.766 | 829.229 | 886.992 |

El simulador (`tools/balance_sim.py --perfil normal`) sigue en unas 2 h 45 min hasta el Núcleo: no cuenta con las Artes, así que
la vida del cristal no cambia.

**Cómo se probó:** `arts_smoke` (la chispa no crece ni gasta tiempo con un clic, guardarla devuelve la Reserva, los dos clics la
encienden) y `arts_sky_smoke` (de espaldas al cristal, el cañón lo encuentra), la suite entera, y los dos hechizos grabados en
partida con sonido.
**Pendiente:** que el equipo los oiga y los vea en su equipo.

![Cruel Sun y su marcador](docs/capturas/arte_sol.jpg)

![La salva de Orión](docs/capturas/arte_constelacion.jpg)

![El disparo final](docs/capturas/arte_canon_estelar.jpg)

## 2026-12-26 · La voz, encendida de serie

**Qué cambia** (pedido del equipo: "¿por qué tiene que activar los comandos de voz el jugador y descargarlo? que esté por
defecto").

- **Los hechizos por voz vienen encendidos**, también para quien ya tenía el juego. Se apagan en Opciones, Controles.
- **La carpeta de voz (95 MB) se baja sola** la primera vez que se abre el juego, de fondo: se puede ir jugando.
- **El tutorial enseña las dos maneras**, con los clics o con la voz: en los primeros hechizos, con cada Arte nueva ("PULSA Z O DI:
  ...") y, a quien ya lo pasó, una vez cuando la voz está lista. Sólo si la voz escucha de verdad.
- **"Cruel Sun"** (el nombre nuevo de la Forja Solar) se entiende dicho a la española, "cruel san", "cruel sun" o "cruel son"; "Forja
  Solar" sigue valiendo.
- **Decir DOOM ya lo lanza** ("no se puede usar por micrófono, llega a la mitad y se devuelve"): antes había que decirlo dos veces.
  Carga como con la R mantenida y un clic lo para a tiempo.
- **Junto al micrófono sale lo que ha entendido**, sea o no un hechizo (pedido del equipo).
- **Sin micrófono o sin internet** se avisa unos segundos y se juega como siempre.

**Cómo se probó:** `tutorial_smoke`, `settings_smoke`, `voice_smoke` y `voice_pack_smoke` (en Windows, la descarga como al abrir el juego).

## 2026-12-26 · El inglés, a la vista y completo

**Qué cambia** (pedido del equipo: "hay que dar opcion de jugar en ingles").

- **ENGLISH / ESPAÑOL en el título y en la pausa**, cada idioma con su nombre: antes sólo estaba al fondo de Opciones. Cambia al
  momento, también a mitad de partida, y se guarda. La primera vez sigue eligiéndose el del sistema.
- **Números a la inglesa**: 2,500 y 0.08 % en inglés (salían como 2.500 y 0,08 %); en español siguen igual.
- **Repaso de los textos**: "COMBINACIONES DESCUBIERTAS" salía en español en la pantalla final, el Tragón tenía dos nombres
  ("Gulper" y "Glutton") y la recarga otros dos.
- **También en español**: las notas de la Mesa de Runas se cortaban y son más cortas; la lista de teclas ya no ensancha Opciones;
  la versión del título ya no pisa los botones de Opciones.

**Cómo se probó:** `tests/smoke/language_switch_smoke.gd` (nueva) cambia de idioma con cada pantalla abierta y busca textos que
sigan en español; `localization_smoke` y capturas en inglés de título, pausa, Opciones, HUD,
Grimorio, Libro de Hechizos, runas, espejo y pantalla final.
**Pendiente:** que lo repase alguien que tenga el inglés como lengua materna.

## 2026-12-26 · El Libro de Hechizos es un libro de verdad

**Qué cambia** (pedido del equipo: "hay que hacer un libro o compendio que muestre el nombre de todos los hechizos",
"con un botón de fácil accesibilidad y que te abra un libro de verdad, diegético el menú").

- **Un libro en las manos**: con la B (o con Alt, pulsando su icono) el mago saca un tomo 3D, lo abre y le
  pasa las hojas. Sustituye al panel plano de antes.
- **Índice con todos los nombres**: los 6 elementos, las 6 Artes con su tecla, las 2 reacciones y las 21 combinaciones, con
  cuántas llevas descubiertas.
- **Una página por hechizo**: receta, círculo mágico, cómo se lanza y qué hace. Lo que no has descubierto enseña el nombre y una
  pista, pero no la receta.
- **Se usa como un libro**: pulsar un nombre lleva a su página; A/D, la rueda o el borde de la hoja la pasan; B, ESC o pulsar
  fuera lo cierran. También entero con teclado (W/S y F). El icono sale abajo a la izquierda
  sólo con el ratón suelto (Alt), como los demás botones, y late en dorado cuando hay algo nuevo.
- **DOOM no se destripa**: la última página está en blanco hasta que tienes el pergamino. El libro no se abre mientras se lanza.

![Libro de Hechizos](docs/capturas/libro_hechizos.gif)

**Cómo se probó:** `tests/smoke/book_smoke.gd` (nueva) recorre índice, páginas, ratón, teclado y la página de DOOM;
`tests/tools/book_shots.gd` lo graba. Mirado también dentro de la partida completa.
**Pendiente:** verlo en una tarjeta gráfica de verdad (aquí sólo hay dibujado por software).

## 2026-12-26 · Hechizos por voz

**Qué cambia** (pedido del equipo: "podríamos hacer hechizos por voz", "hay que hacer que siempre esté activo", "que también
puedas decir DOOM para el hechizo final").

- **Se dice el nombre y sale**: las seis Artes, las 21 combinaciones ("¡Bola de Fuego!") y los seis elementos, sin tocar ninguna
  tecla. Las combinaciones toman los elementos y se cargan solas; un clic las suelta antes.
- **En español o en inglés**, según el idioma del juego ("Fireball!"), y al cambiarlo cambia también la voz (pedido del equipo).
- **DOOM, dos veces**: la primera avisa y la segunda, antes de 6 segundos, acaba con todo.
- **Viene apagado**: se enciende en Opciones, Controles. La primera vez baja 95 MB (se ve cuánto lleva). Sólo en Windows.
- **Todo en el PC del jugador**: el sonido no se envía ni se guarda, y sólo se escucha mientras se juega.

**Cómo se probó:** `voice_smoke` y `voice_pack_smoke` (nuevas), también en Windows. Escuchando seguido, 581 de 600 hechizos en español y el 95 % en inglés, y dos
que salieron solos en 17 minutos de charla (`docs/voz.md`). El equipo lo probó con su voz y reconoció todos los nombres.
**Pendiente:** DOOM con voces de verdad; las sintéticas lo dicen raro y se entendió 41 de 72 veces.

## 2026-12-26 · DOOM, el hechizo que no hay que usar

**Qué cambia** (pedido del equipo: "que al romper el núcleo en vez de ese pilar que sale caiga un pergamino del hechizo DOOM",
"el más espectacular de todos", "si decides usarlo se acaba todo ya que absorbe todo el planeta y a ti mismo").

- **Adiós al pilar de luz del final.** Del Núcleo reventado cae un pergamino maldito que se abre delante de ti: DOOM, NO USAR.
  Si sales sin cogerlo, espera en el valle al volver.
- **DOOM se lanza manteniendo la R** 2,6 s (tecla libre desde que el báculo está apagado). En la pantalla, sólo NO USAR.
  Soltarla a tiempo no hace nada. Tiene su hueco en la barra, con una calavera.
- **Lo conjuras tú, con las manos** (pedido del equipo: "deberías ser tú el que lo conjura"): grabas un sello de 74 m en el suelo,
  otros cinco en el cielo como una rampa, juntas las palmas, el cielo se rasga y saltas a través de todos hasta el espacio.
- **Cuatro segundos de vacío, sin un solo sonido.** Después abres tres sellos más, los aprietas entre las manos y nace el agujero
  negro. Con él doblas la luz, le das de comer la Tierra y, cuando rompe los sellos que lo sujetaban, te traga: la cámara cae
  dentro mientras las manos se te deshacen en brasas.
- **La voz del agujero negro**: un tono que cae sin parar y nunca llega (glissando de Risset) y un latido que se acelera hasta el
  corte en seco.
- **Al final sientes la energía para renacer** y eliges: RENACER abre el Altar del Renacer, sin VOLVER; CERRAR EL JUEGO guarda y
  sale. La pantalla final ya no tiene botón RENACER; el del menú de pausa sigue.

![DOOM](docs/capturas/doom.jpg)

**Cómo se probó:** `tests/smoke/doom_smoke.gd` (nueva) recorre pergamino, aviso, lanzamiento, altar y renacido;
`tests/tools/doom_shots.gd` lo graba en partida y `doom_lab.gd` ensaya sólo la parte del espacio, sin cargar el valle.
**Pendiente:** medirlo en una tarjeta gráfica floja (aquí sólo hay dibujado por software).

## 2026-12-26 · Alt para mirar tus hechizos con el ratón

**Qué cambia** (pedido del equipo: "que con el ALT puedas activar el mouse y ver con hover los hechizos y cosas así").

- **El tutorial enseña el Alt y nada más**: Alt ya soltaba el ratón, pero nada lo decía. Tras el primer maná, un paso nuevo pide
  pulsarlo y se cumple al volver a la mira. Quien ya terminó el tutorial lo ve una vez, como lección (`Lessons.FREE_MOUSE`).
- **Pantalla limpia al jugar**: MEJORAS, HECHIZOS y MENÚ sólo se ven con el ratón suelto, y se quita el aviso "ESC: MENÚ Y OPCIONES".
- **Ficha de cada hechizo**: al señalar con el ratón suelto cada mano, la gema o un Arte sale qué hace, con qué se lanza, su daño, lo
  que gasta, su recarga y si está listo. Con las dos manos dice también qué combinado sale, o "???" si aún no se ha descubierto.
- **Y del resto de la pantalla**: retrato y rango, Reserva, Pilón, cristal, maná y bolsa. La barra del Pilón se ve mientras el ratón
  está suelto. Si un clic hace algo, la ficha lo dice.
- `HoverCard` dibuja la ficha y `HudInfo` la rellena. Captura: `docs/capturas/ficha_hechizo.png`.

## 2026-12-26 · El efecto de los hechizos en las manos ya no tapa la vista

**Qué cambia** (pedido del equipo: "el efecto de las manos a nivel máximo está demasiado grande, es medio molesto").

- A nivel 15 ocupa **más o menos la mitad de ancho** y cabe en la palma. El resplandor es mucho más pequeño en todos los niveles.
- Orbitan 5 piezas como mucho (antes 7). Los aros, el dibujo de cada elemento y los colores siguen igual.

![Antes y ahora a nivel 15](docs/capturas/manos_nivel15.jpg)

**Cómo se probó:** `hand_levels_smoke` y las pruebas de niveles, manos y arranque; capturas en el juego a nivel 15.
**Pendiente:** nada.

## 2026-12-26 · Criaturas mágicas que cruzan el cielo

**Qué cambia** (pedido del equipo: "que por el cielo de vez en cuando pasen criaturas mágicas y cosas así para que el mundo se
sienta más vivo").

- **Seis visitantes** modelados en Blender (`tools/blender/sky_creatures.py`): una **ballena** con un islote de abetos y cristales en
  el lomo (a veces con su cría), un **dragón** largo de crin turquesa, una bandada de **mantas**, un **fénix** que deja ascuas, un
  grupo de **medusas** que brillan y un **navío volador** con faroles.
- **De vez en cuando**: el primero, a los 18-35 s de salir de la casucha; luego, de 1 a 2 minutos de cielo vacío entre uno y otro.
  Cada paso dura entre 40 y 80 s. No se repite el último.
- **Según la hora**: el fénix prefiere el amanecer y el atardecer, y las medusas la noche, que es cuando más brillan todos.
- **Por donde se ven**: casi siempre cruzan por delante de donde mira el mago, nunca a través del Cristal Madre, y las nubes
  sueltas los tapan o quedan detrás. Con el Núcleo expuesto el cielo se vacía.
- **Cada uno con su voz** (18 sonidos nuevos): canto de ballena, bramido, silbos, grito, campanitas y campana de barco.
- Sólo son para mirar: no dan ni quitan nada, y no tocan la partida.
- Menú de depuración (Alt+F1) > BICHOS > EN EL CIELO: hace pasar otro cada vez que se pulsa.

**Cómo se probó**: `sky_life_smoke` (nueva: 396 rumbos al azar sin rozar el cristal, un paso entero de cada uno, el Núcleo),
además de `updates`, `boot`, `progression`, `localization`, `settings`, `loop`, `debug_menu` y `world_fx`. Capturas de día, al
atardecer y de noche con `tests/tools/sky_life_shots.gd`. Coste mientras pasan: de 2 a 11 draw calls y de 6.000 a 28.000
triángulos; con el cielo vacío, nada. Sin medir en una Steam Deck ni con gráfica de verdad.

![Las seis criaturas](docs/capturas/criaturas_cielo.jpg)

![En movimiento](docs/capturas/criaturas_cielo.gif)

## 2026-12-26 · Constelaciones reales, un cañón estelar gigante y el sol pega el doble

**Qué cambia** (pedido del equipo: "el cañón estelar me refería al cielo de verdad y es muy poco espectacular aún y el sol sigue
pegando poco para lo grande que es").

- **Constelaciones de verdad**: se acabaron la estrella, la corona o el gato. Ahora se dibujan la Cruz del Sur, Casiopea, la Osa
  Mayor, la Lira, el Cisne, Orión, Leo y Escorpio, con cada estrella donde está en el cielo y según su brillo (`StarFigures`). Van de
  un solo trazo, desde cualquiera de las dos puntas, y su nombre se lee mientras se dibujan y se construyen. Con el nivel salen las
  de más estrellas.
- **Cañón estelar**: la figura ya no flota cerca del cristal. Sube a 240 m sobre el valle y ocupa el firmamento: setecientas estrellas
  la construyen trazo a trazo mientras el cielo empieza a girar alrededor como una galaxia. Del cielo baja un ánima de aros de runas,
  todas las estrellas disparan a la vez y el haz, del ancho de una torre, cae por la cara del cristal grabando la figura.
- **Cañón estelar, el rayo** ("que sea un rayo más gordo y con un sonido espacial genial"): más del triple de gordo, con el núcleo
  ancho y tres hebras de luz girando (`star_beam.gdshader`); las aristas del cristal ya no lo cortan. Suena a espacio:
  una carga que sube tres octavas y se corta en seco, un láser gigante con ecos de cable tenso, el zumbido del rayo mientras dura y
  la cola que se aleja (`sfx_cannon_charge`, `sfx_cannon_fire`).
- **Forja Solar**: el cráter es del tamaño del sol que se ve, no solo del centro, y quita alrededor del doble que un corte.
- **Las manos ya no se borran** delante de los cielos de las Artes al mirar hacia arriba.
- **El cristal pasa de 3 a 6 millones de Esencia** para que las seis ultimates no lo acaben antes de tiempo. Las partidas guardadas
  conservan su porcentaje.

Esencia que quita un lanzamiento (medida con 5 millones):

| Nivel | Corte | Sol antes | Sol ahora | Constelación |
| --- | --- | --- | --- | --- |
| 1 | 150 | 149 | 227 | 130 |
| 5 | 441 | 496 | 880 | 453 |
| 8 | 1.723 | 2.331 | 4.886 | 1.997 |
| 11 | 12.251 | 15.615 | 34.526 | 13.369 |
| 13 | 136.423 | 154.310 | 306.121 | 160.584 |
| 14 | 420.539 | 312.693 | 494.706 | 251.118 |
| 15 | 544.400 | 504.183 | 886.992 | 476.497 |

- **Simulador** (jugador normal hasta el Núcleo, contando sólo las Artes que compensan): 163 min antes con
  3 millones y 163 ahora con 6 y las seis ultimates. Con 7 serían 173, con un hueco de 13 min sin comprar.

![El cañón estelar en el cielo](docs/capturas/arte_constelacion.jpg)

![El rayo del cañón estelar](docs/capturas/arte_canon_estelar.jpg)

![El sol y su cráter](docs/capturas/arte_sol.jpg)

**Cómo se probó:** todas las pruebas de humo, y las dos Artes grabadas en el juego completo a nivel 11 con render por software.
**Pendiente:** jugar una partida entera a mano y mirar la fluidez en una tarjeta gráfica de verdad.

## 2026-12-25 · Artes de la Tierra y del Viento: el Titán de Piedra y el Ojo del Huracán

**Qué cambia** (pedido del equipo: "hay que hacer una ultimate para cada rama, igual o más espectaculares de los que hay
ahora"). Faltaban dos ramas; ahora las seis tienen la suya.

- **Titán de Piedra (T, Tierra):** el cielo se vuelve roca con vetas de ámbar y del prado se levanta un coloso con cuernos,
  mandíbula y un hogar encendido en el pecho. Se pone al lado del blanco, de cara al mago y donde nada lo tape. Con los
  clics (o dejándolos apretados) sus puños pegan donde miras, de 6 a 15 golpes según el nivel: cada uno para el mundo un
  instante, arranca trozos y le enciende más vetas de lava, y el último vale por tres. Al acabar arranca una montaña, que
  se pone al rojo, y la tira: revienta en púas y en ocho peñas que caen alrededor.
- **Ojo del Huracán (G, Viento):** girando el ratón en círculos baja un embudo de las nubes que arranca trozos del
  cristal; cuantas más vueltas (hasta 8), más grande. **Con un clic le lanzas el hechizo de esa mano y toda la tormenta se
  vuelve de su elemento** (pedido del equipo: "que puedas tirarle un hechizo para que cambie a un elemento"): tornado de
  fuego, ventisca, tormenta eléctrica, de arena o vórtice arcano, con su cielo, su sonido y sus lanzas. Se puede cambiar
  las veces que quieras (Q y E siguen eligiendo elemento) y no cambia el daño. Al soltar llega la calma, los trozos se
  afilan, caen en ráfaga y los remata una columna de viento.
- **Se aprenden en el Cielo Interior**, detrás de la Potencia de su rama: 15.000 y 10.000 de maná.
- **Daño por lanzamiento** (`trim_by_level`, medido con `arts_measure.gd`), en esencia a nivel 1, 5, 8, 11, 13, 14 y 15.
  Las dos quedan por debajo de la Forja Solar nueva; el Titán pega bastante más que el Huracán hasta el nivel 14:
  Titán 187, 847, 3.616, 24.855, 255.719, 419.984 y 563.114;
  Huracán 143, 498, 2.059, 15.088, 104.600, 341.106 y 593.491.
- **Las rocas y el hielo lejanos pasan por detrás de las manos** (`behind_hands`, `hands_cover.gdshaderinc`).
- **La tecla de depuración de maná gratis pasa de G a H.**
- **Simulador:** sólo cuentan las Artes que rinden más que seguir lanzando (`worthy_arts`); usarlas todas siempre, con seis,
  dejaba las manos ocupadas hasta el 80 % del tiempo y alargaba la partida a 200 min. Así, el jugador normal tarda 163.

**Cómo se probó:** `arts_smoke` y `arts_sky_smoke` cubren las dos nuevas (el segundo no esperaba a que el dragón echara a
  volar y ahora sí). 45 de las 47 de `tests/smoke`; `free_mouse_smoke` y
  `grimoire_click_smoke` ya fallaban en este entorno sin este cambio.
  Grabadas en partida con el renderizador por software.
**Pendiente:** probarlas a mano en una tarjeta gráfica de verdad.

## 2026-12-25 · Los hechizos gastan más maná y el cristal duro da más

**Qué cambia** (pedido del equipo: "hay que hacer que los hechizos gasten más maná" y "los cristales más duros deben dar
más maná, obviamente").

- **Los hechizos sueltos gastan alrededor del 70 % más** de Reserva a nivel bajo, y más del doble al nivel 15: la primera
  barra da para unas 19 Chispas (antes 33).
- **Los combinados y las Artes, de un 30 % más** a nivel bajo a un 67 % más a nivel 15 (`mana_cost_by_level`).
- **Un combinado cuesta como mucho la barra entera.** Antes, una triple de nivel alto sin mejorar la Reserva no se podía
  lanzar nunca.
- **Cada fragmento da más maná cuanto más dura es su capa** (`CrystalLayerDef.mana_mult`): Corteza x1, Manto x1,3, Venas
  x1,8 y Corazón x2,5. El Pilón se llena igual. La bolsa recuerda de qué capa es cada uno (`ShardPool.in_layer`).
- **Los niveles 11 a 15 se abren antes:** con el 18, 30, 42, 55 y 70 % del cristal roto (antes 22, 40, 55, 70 y 82 %). Con
  el gasto nuevo, el simulador pasaba más de 10 minutos sin nada que comprar.
- **Simulador:** el jugador normal pasa de 198 a 180 min y el eficiente de 147 a 142, porque el maná de más en las capas
  duras y los niveles que se abren antes pesan más que el gasto nuevo.
  Con el movimiento y las Artes de esta misma actualización: 181 y 148 min (el simulador ya cuenta `trim_by_level`).

**Cómo se probó:** 45 de las 47 de `tests/smoke`. `free_mouse_smoke` y `grimoire_click_smoke` ya fallaban en este entorno sin
  este cambio. `hardness_reserve_smoke` mide el gasto, el maná por capa y la bolsa.
**Pendiente:** jugar una partida entera a mano.

## 2026-12-25 · Al final de la partida se corre el doble y se vuela

**Qué cambia** (pedido del equipo: "el movimiento en late game es muy malo"). Con todo comprado se corría igual que al empezar
(8 m/s) y la levitación se quedaba a 115 m de los 210 del cristal. Dos estrellas nuevas en la constelación del Mago:

- **Paso veloz** (5 niveles, tras el Doble salto): hasta el doble de carrera (16 m/s) y de subida levitando. Andar gana la mitad.
- **Vuelo libre** (60.000, con Levitación y el Pilón al 30 %): manteniendo Espacio se vuela hacia donde se mira, a 10 m/s o 14 con
  Shift, por la velocidad del Paso veloz (hasta 28). Al soltar se planea y la carga vuelve en 8 s. Rozar el cristal no corta el
  vuelo; para aterrizar, mirar abajo.
- Ya no se puede salir del suelo del valle: a pie o volando, se frena en el borde y un poco por encima de la punta.

| Con todo comprado | Antes | Ahora |
|---|---|---|
| 3 s corriendo | 23 m | 46 m |
| Subir levitando | 115 m y se acaba la carga | 205 m en 16 s |
| Cruzar 190 m volando | unos 24 s | 8 s |

![Vuelo: antes y ahora](docs/capturas/vuelo_libre.jpg)

**Cómo se probó:** `movement_smoke` cubre las dos mejoras, el planeo, el borde y el techo; `tests/tools/move_measure.gd` da la tabla.
**Pendiente:** jugarlo con ratón de verdad: las velocidades y precios están elegidos midiendo, no jugando.

## 2026-12-25 · El sol estalla en llamaradas y la Constelación dispara un cañón estelar

**Qué cambia** (pedido del equipo: "el corte dimensional es demasiado bueno, pero en vez de nerfearlo hay que mejorar el sol […] y
el de dibujar las estrellas es claramente el peor, visualmente y en cuanto a daño"). El Corte y el Dragón no se tocan.

- **Constelación**: al cerrar la figura empieza una minicinemática de cinco segundos. Lo dibujado sube, se abre un trozo de noche y
  cientos de estrellas lo construyen trazo a trazo; la figura se tumba hacia el cristal, unos anillos de runas forman el cañón y el
  haz graba tu dibujo en el cristal antes del estallido. A medio cerrar sigue siendo un rayo por trazo, sin cañón.
- **Forja Solar**: tras el estallido saltan del cráter ocho llamaradas en arco que caen alrededor y vuelven a golpear. Desde el
  nivel 13, dos oleadas.
- El daño de las dos se ajusta nivel a nivel (`ArtDef.trim_by_level`). Esencia que quita un lanzamiento:

| Nivel | Corte (igual) | Sol antes | Sol ahora | Constelación antes | Constelación ahora |
| --- | --- | --- | --- | --- | --- |
| 1 | 130 | 117 | 149 | 75 | 133 |
| 5 | 405 | 385 | 496 | 335 | 450 |
| 8 | 1.876 | 1.978 | 2.331 | 1.600 | 2.000 |
| 11 | 13.290 | 15.550 | 15.615 | 9.390 | 13.592 |
| 15 | 356.227 | 146.320 | 504.183 | 73.739 | 409.467 |

En los niveles 13 y 14 la Constelación se queda en unos tres cuartos del Corte; a cambio gasta menos maná y se recarga antes.

![El cañón estelar](docs/capturas/arte_constelacion.jpg)

![El sol y sus llamaradas](docs/capturas/arte_sol.jpg)

**Cómo se probó:** todas las pruebas de humo; `arts_smoke` comprueba ahora el cañón, la figura a medias y las llamaradas. Vistas en
el juego completo a nivel 8. `arts_measure` acepta `--trim` y `--yaw` para medir siempre en el mismo sitio.

## 2026-12-25 · El Tragón, con las patas cortitas

**Qué cambia** (pedido del equipo: "las patas del hámster son como muy largas, se ve raro"): las de delante son redondas y quedan
  recogidas bajo la panza; antes salían casi medio metro más.

**Cómo se probó:** capturas de frente, de lado y en el valle; pruebas rápidas de entrega y estaciones.

## 2026-12-25 · Los muebles de la casa chocan y el caldero sale de la cama

**Qué cambia** (pedido del equipo: "en la casa los muebles y cosas no tienen hitbox" y el caldero estaba metido en la cama).

- **Dentro**: cama, caldero, mesa, taburete, baldas, chimenea, libros, escoba y perchero ya no se atraviesan ni se meten en la cámara.
- **Fuera**: también chocan el barril, la leña, la calabaza, el farol y las jardineras.
- **Techo y tejado**: saltando dentro ya no se atraviesa el techo.
- **El caldero** está ahora entre la cama y el perchero, con hueco a los dos lados.

![Antes y ahora](docs/capturas/casa_caldero.jpg)

**Cómo se probó:** la nueva `hut_smoke` comprueba que los colliders cubren el modelo entero de muebles, caldero y chimenea, que el mago
se para al andar contra ellos y que se sale por la puerta sin engancharse; también las pruebas que pasa la publicación, el tutorial,
las estaciones, el movimiento y los bichos.
**Pendiente:** nada.

## 2026-12-25 · El Envío directo pasa a ser la última mejora de recoger

**Qué cambia** (pedido del equipo: "el envío directo del juego está demasiado roto, debería ser la mejora final o algo así"). Se
compraba por 1.200 de maná hacia el minuto 12 y quitaba los viajes al Tragón el resto de la partida.

- **Orden nuevo en El Búho**: Telequinesis, Vórtice, Envío directo. Las dos estrellas cambian de sitio en el cielo.
- **Envío directo**: 500.000 de maná (antes 1.200), pide el Vórtice y el Pilón al 75 %.
- **Vórtice**: 120.000 (antes 170.000), se abre con el Pilón al 40 % (antes 75 %). Sin Envío directo llena la bolsa y, cuando no
  cabe más, para.
- **Partidas empezadas**: quien lo tenía con el Pilón por debajo del 75 % lo pierde y recupera sus 1.200 de maná; un aviso lo dice
  al entrar. Por encima del 75 % se conserva. El guardado pasa a la versión 2.

![El Búho](docs/capturas/envio_directo_final.jpg)

**Cómo se probó:** `milestones_smoke` cubre los requisitos, la devolución y que el Vórtice para con la bolsa llena; 12 pruebas de humo;
cargadas partidas viejas con el Pilón al 20 % y al 80 %. Simulador, jugador normal: el Vórtice llega en el minuto 168 y el Envío
directo en el 191, de una partida de 198 (antes 176). Jugador eficiente: de 142 a 147 minutos.
**Pendiente:** jugarlo; la partida normal queda por encima de las 3 h del objetivo.

## 2026-12-25 · Los hechizos de las manos conservan su color y crecen con cada mejora

**Qué cambia** (pedido del equipo: "que el fuego no cambie de color a morado, que se quede rojo al mejorarlo pero más
espectacular, lo mismo para los demás hechizos, en las manos me refiero").

- **El fuego es rojo del nivel 1 al 15**: antes pasaba a rosa en el 4 y a blanco y azul desde el 5. Como lo que vuela es la misma
  llama de la mano, su proyectil también se queda rojo.
- Ningún elemento tira ya hacia el violeta, el dorado o el blanco al subir de nivel (se notaba en destellos e impactos).
- **Cada nivel se nota en la mano**, con los colores de su elemento: desde el 2, versiones pequeñas que lo orbitan (hasta 7); en
  el 4, el 8 y el 12, un aro que lo rodea (llamas, púas de hielo, relámpagos, ráfagas, piedras o runas); del 6 al 9 aparece su
  dibujo detrás (corona de fuego, copo, rayos, torbellino, losas, sello); desde el 11, ondas que laten.
- Los combinados llevan lo mismo según su nivel mientras se cargan.
- Rayo, Viento, Tierra y Arcano se veían igual a todos los niveles; ahora la mano también lo celebra al mejorarlos.

![Antes y ahora](docs/capturas/manos_por_nivel.jpg)

**Cómo se probó:** nueva `hand_levels_smoke` (color constante y aura que crece) y las pruebas de niveles, combinaciones, bucle,
arranque, báculo, Artes y final; capturas en el juego a nivel 7 y 15 de los seis elementos.
**Pendiente:** jugarlo en un equipo con gráfica; aquí se ve por software y no mide FPS.

## 2026-12-25 · El Tragón, con pelaje de verdad y un eructo a la altura de la comilona

**Qué cambia** (pedido del equipo: "hacer el hámster de mejor calidad y que sea más satisfactorio darle comida", "que se tire un
  eructo igual de fuerte que la cantidad de cristales que le des").

- **Modelo nuevo**: pelo por capas, ojos con iris, pupila y párpados, cejas, bigotes, orejas con pelusilla y patitas con dedos y
  almohadillas. Los mofletes son ya de la misma piel que la cara.
- **Comer**: cada bocado va a un moflete y se le van llenando; con la boca llena suena más gordo. Al acabarse la bolsa se lo traga
  todo de un "GLUP" que se ve bajar, salta, cae de culo y baila entre corazones.
- **El eructo crece con lo que ha comido** (`CrystalGlutton.burp_power`): cinco tamaños de sonido, y volumen, duración y boca sin
  escalones. Desde una bolsa buena tiembla la cámara, se ondula el aire y se tumba la hierba.
- El maná llega al Pilón igual de rápido que antes: la fiesta no retrasa nada.
- El pelo no se dibuja a más de 25 m y lleva menos capas con menos detalle del valle.

**Captura**: `docs/capturas/tragon.gif`.

**Cómo se probó:** grabado en el valle con 50 cristales; pruebas rápidas de entrega, estaciones, sonidos, familiares, bichos, hitos,
  tutorial, final y reacciones del valle.
**Pendiente:** oírlo jugando y medir los FPS con el pelo de cerca en un PC de verdad (aquí no hay tarjeta gráfica).

## 2026-12-25 · Saltar ya no frena al mago

**Qué cambia** (pedido del equipo: "el salto que ya no relentice al personaje"). Correr sólo contaba con los pies en el suelo: al
saltar se bajaba de 8 a 4,5 m/s y la cámara cerraba el campo de visión.

- Con Shift mantenido se sigue corriendo en el aire, a la misma velocidad y con la misma vista, y se aterriza sin perder carrera.
- Vale también para el doble salto y la levitación: volando con Shift se avanza a 8 m/s en vez de 4,5.

**Cómo se probó:** `movement_smoke` mide ahora la velocidad durante un salto andando y corriendo; sin el arreglo, falla.

## 2026-12-25 · Los hechizos que eran el mismo rayo ahora son cinco distintos

**Qué cambia** (pedido del equipo: "hay varios hechizos que son como un rayo de algo al soltarlo y es aburrido, no crece mucho con
los niveles y son como lo mismo con otro color"). Del nivel 1 al 15:

- **Lanza de Hielo**: una andanada de lanzas que se clavan una tras otra y revientan todas a la vez. De 1 a 9 lanzas.
- **Lanza Cargada**: una lanza que sube, cae y queda clavada como pararrayos; el cielo le descarga encima. De 1 a 8 rayos.
- **Eco de Hielo**: tras la andanada, dos cercos de círculos arcanos rodean el blanco y clavan lanzas fantasma. De 3 a 9 por cerco.
- **Haz de Plasma**: fuego de una mano y rayo de la otra se trenzan e hinchan un orbe que estalla al final. De 2 a 8 hebras.
- **Tormenta de Arena**: remolinos que corren por el suelo, muelen donde miras y chocan entre sí. De 1 a 5, y hasta el triple de altos.
- Cargar los cuatro primeros ahora también compensa algo. El daño se reparte entre las piezas.

![Antes y ahora](docs/capturas/hechizos_rayo.jpg)

**Cómo se probó:** todas las pruebas de humo y la nueva `ray_spells_smoke`; capturas en el juego a nivel 3 y 15. Esencia medida por
nivel: parecida a la de antes hasta el 9; al 15, las lanzas y el plasma quitan bastante más, siempre por debajo de la Tormenta de
Arena, que queda como estaba. El simulador de balance no termina antes que con la versión anterior.
**Pendiente:** jugarlo en un equipo con gráfica; aquí se ve por software y no mide FPS.

## 2026-12-25 · Tajos encadenados, constelaciones que se dibujan y un sol con manchas

**Qué cambia** (pedido del equipo: "el corte deberías poder mantenerlo para hacer distintos cortes", "que te haga dibujar una forma
sin soltar el mouse" y "al sol le falta más detalle").

- **Corte Dimensional**: con el clic mantenido, cada giro del ratón cierra un tajo y empieza el siguiente. Hay más: de 5 a 10
  según el nivel (antes de 3 a 10). El daño total no cambia.
- **Constelación**: ya no se clavan estrellas a clics. Aparece una figura (estrella, gema, rayo, corona, corazón, gato y estrellas
  de 7, 8 y 9 puntas según el nivel) y se dibuja de un trazo sin soltar. Al cerrarla vuela hasta el cristal y cae el cielo. Si se
  suelta el clic se sigue desde la última estrella.
- **Forja Solar**: la superficie tiene plasma revuelto, zonas rojo oscuro, manchas, filamentos y vetas doradas. Sigue sin blanco.

![Constelación](docs/capturas/arte_constelacion.jpg)
![Corte Dimensional](docs/capturas/arte_corte.jpg)
![Forja Solar](docs/capturas/arte_sol.jpg)

**Cómo se probó:** todas las pruebas de humo; `arts_smoke` dibuja una figura al revés y tres tajos de un solo trazo, y
`arts_sky_smoke`, mirando al cielo y soltando a la mitad. Daño medido a nivel 8 y 15: el mismo que antes. Grabado en el juego.
**Pendiente:** nada.

## 2026-12-25 · Absorber cristales ya no molesta

**Qué cambia** (pedido del equipo: "el sonido de absorber cristales sigue siendo demasiado molesto", "quita bastante la epicidad").

- Cada fragmento hacía sonar a la vez dos campanitas agudas, una de ellas más fuerte que muchos hechizos y otra que subía de nota, y
  luego una tercera escalera de notas en el Pilón.
- **Recoger, Telequinesis, Vórtice y Gravedad comparten una sola voz** (`PickupVoice`): un soplo grave y apagado, sin campanitas y
  mucho más bajo. Al absorber muchos seguidos suena cada vez menos a menudo y más flojo.
- El viento del Vórtice es más grave y suave, sin cristalitos.
- Las gotas de maná del Pilón, los mordiscos de Tragón y los búhos al coger fragmentos también se repiten menos o suenan más suave.
- Se borran los `sfx_vortex_catch_*`.

**Cómo se probó:** `sounds_smoke` comprueba que 200 fragmentos en 10 s dan 25 sonidos como mucho; pruebas del bucle de juego, hitos,
  Pilón, familiares y menú de pruebas.
**Pendiente:** escucharlo jugando; sólo está medido, no oído.

## 2026-12-25 · Sin plugins del editor, para que Parzel compile el .exe

**Qué cambia** (compilación #62 fallida: "Tu proyecto activa plugins del editor").

- Se quita el plugin que fechaba cada copia. Ahora la copia descargada baja lo publicado la primera vez que se abre, y la fecha
  la pone la publicación (la del commit).
- Al descargar el juego otra vez, el paquete de la copia anterior se tira.
- `tools/check_parzel.py` (antes `check_refs.py`) comprueba también los plugins.

**Cómo se probó:** exportada con Godot 4.7.2 en una copia sin git ni plugins: en Windows y en Linux se abre, se
  actualiza, se reinicia y queda al día.
**Pendiente:** ver que Parzel compila este commit.

## 2026-12-25 · El .exe de itch.io vuelve a compilarse

**Qué cambia** (pedido del equipo: "¿por qué sale hace más de 5 horas la update?").

- El servicio que compila el .exe rechazaba `main` desde que hay actualizaciones: el código nombraba dos archivos que sólo existen
  al exportar (`build.json` y `project_settings.cfg`). itch.io seguía con una copia de antes, sin actualizaciones.
- `tools/check_refs.py` detecta ese caso, y se pasa en cada publicación.
- La publicación usa Godot 4.7.2, como ese servicio.

**Cómo se probó:** una copia sin git, exportada con Godot 4.7.2 sin importar antes, se actualiza desde un servidor local y arranca.
**Pendiente:** ver que el servicio compila este commit.

## 2026-12-25 · El título dice qué versión es y por qué no se actualiza

**Qué cambia** (pedido del equipo: "¿por qué entré y no se me actualizó?").

- **Pulsar JUGAR muy rápido ya no se salta la actualización**: si aún se está buscando, espera ("BUSCANDO NOVEDADES") y la instala.
- **Abajo en el título** salen la fecha de la versión y su estado: al día, sin conexión, no se pudo bajar, hay que descargar el
  juego otra vez, o que desde el editor no se actualiza solo. Antes fallaba en silencio.
- **La fecha de cada copia es la de su último commit**, no la de la exportación: una copia vieja que itch.io exportara tarde
  parecía más nueva que lo publicado y no se actualizaba.
- Buscar y bajar pasa a `title/updater.gd`, que llega con las propias actualizaciones; `autoload/updates.gd`, que sólo llega con
  una descarga nueva, se queda con lo mínimo.

**Cómo se probó:** en Windows (servidores de GitHub), la primera versión con actualizaciones baja la de Cloudflare, se reinicia y
  arranca; también pasa a ésta. En Linux, sin conexión lo dice, y pulsar JUGAR antes de tiempo ya la instala. `updates_smoke`, `boot_smoke`, `localization_smoke` y `settings_smoke` bien.

## 2026-12-25 · El Tragón y su Pilón, lejos del camino

**Qué cambia** (pedido del equipo: "el hámster te pedí alejarlo un poco del camino, y a su pylon también").

- **El Tragón queda a unos 14 m del camino de la casucha** (antes a 11, y a 5 al principio) y el Pilón a 22 (antes a 19).
- El sendero que sale de delante del cristal llega hasta su boca, con sus faroles.
- Ninguna roca lo tapa a quien sale de la casucha o viene por el camino.

**Captura**: `docs/capturas/tragon_lejos_del_camino.jpg`.

**Cómo se probó:** capturas desde la casucha, el camino y el cristal, y las pruebas rápidas de estaciones, entrega, familiares,
  hitos, venas, bichos, tutorial, movimiento y final.

## 2026-12-25 · Diez cambios a la vez, unidos

**Qué cambia** (pedido del equipo: "cuando se termine todo, a main"): entran juntas las diez entradas de abajo. Al unirlas:

- El ratón libre toca los huecos de la barra de hechizos nueva para cambiar el elemento de cada mano y la gema; su ayuda pasa
  debajo de los botones, porque abajo tapaba las teclas de la barra.
- El tutorial toma las teclas de `SpellBar`, y el texto en español de las bombas ya no habla del hongo.
- El Corte Dimensional de nivel 15, medido con el cristal nuevo: 375.457 de 3.000.000 (un 13 %).

**Cómo se probó:** las 44 de `tests/smoke`, con todo unido. `veins_pylon_smoke` ("el rayo quita esencia") falla a veces, igual que
  en `main` antes de esto; `milestones_smoke` falló una vez con la máquina cargada y pasó al repetirla.
**Pendiente:** jugarlo en un PC con tarjeta gráfica.

## 2026-12-25 · Más sitio para el Tragón, el Pilón y la Jaula

**Qué cambia** (pedido del equipo: "está muy saturado ahí, lo alejaría un poco, y que el contenedor esté algo más separado").

- **El Pilón queda casi al doble de distancia del Tragón** (de 4,7 a 8,6 m) y el tubo va por el suelo hasta él: se ve pasar el maná.
- **La Jaula de Familiares se aparta**: de 6 a más de 10 m del Tragón. El camino hasta su boca mide casi lo mismo.
- **Los rótulos se amontonan menos**: la línea de ayuda larga ya no empuja los nombres que no pisa.
- La hierba y los bichos dejan libre el tubo y la explanada.

**Captura**: `docs/capturas/estaciones_separadas.jpg`.

**Cómo se probó:** capturas desde la casucha, el camino y el cristal, y las pruebas rápidas de estaciones, entrega, familiares,
  hitos, bichos, tutorial, movimiento y final.

## 2026-12-25 · El cristal aguanta mucho más y ganar cuesta más

**Qué cambia** (pedido del equipo: "el cristal aún es muy fácil de romper, quizás lo requerido para ganar debería
aumentar").

- **Fallo arreglado:** el daño que no cabía en el cráter se cobraba en cualquier capa con la dureza de la de fuera. Una
  Forja Solar de nivel 15 contra la Corteza (3,36 millones de daño) rompía el 99 % del cristal de un golpe. Ahora lo que
  no cabe cuenta con la dureza de la capa más dura que ceda, y el número y los fragmentos también
  (`MotherCrystal.dig`, `CrystalHardness.overflow`): hacen falta 34 golpes así.
- **El triple de esencia:** de 1.000.000 a 3.000.000 (`BalanceConfig.total_essence`), y el Pilón pide lo mismo.
- **Capas de dentro más duras:** Manto x4 (antes x3,5), Venas x18 (antes x9) y Corazón x45 (antes x15).
- **Los niveles 11 a 15 cuestan de 2 a 3,5 veces más.**
- **La Gran Convergencia pide 8 Lágrimas** (antes 3). Una Lágrima cae cada 33.000 de esencia del Corazón (antes 11.000).
- **Las partidas guardadas conservan su porcentaje** de cristal y de Pilón, y su maná.
- **Simulador:** jugador normal de 117 a 164 min, eficiente de 90 a 128.

**Cómo se probó:** las 40 de `tests/smoke`; sólo falla `grimoire_click_smoke`, con las mismas 3 comprobaciones que en
  `main`. `hardness_reserve_smoke` mide el golpe de nivel 15 y `progression_smoke` carga una partida antigua.
**Pendiente:** jugar una partida entera a mano.

## 2026-12-25 · Un botón para que el cristal se regenere

**Qué cambia** (pedido del equipo: "en el menú debug un botón para que el cristal se regenere después de romperse, cada 5
segundos" y "que una vez lo actives se quede activada").

- **REGENERAR CADA 5 S**, en la fila CRISTAL del menú de depuración (Alt+F1): a los 5 segundos de empezar a romperse, el cristal
  vuelve a estar entero, y así cada vez. También con el Núcleo expuesto: se ve 5 segundos y el cristal lo vuelve a tapar.
- **Se queda activado** al cerrar el menú y al volver a abrir el juego, hasta que se apague con el mismo botón.
- La esencia vuelve al máximo y las geodas se cierran; el maná, el Pilón, las mejoras y la bolsa no cambian. Si el cristal crece
  encima del mago, lo saca fuera; las Lágrimas que quedarían dentro vuelan a la mano.
- Espera mientras se carga o vuela la Gran Convergencia. Con la partida terminada no regenera.

**Captura**: `docs/capturas/cristal_se_regenera.jpg`.

**Cómo se probó:** nueva prueba `tests/smoke/crystal_regrow_smoke.gd` (regenera varias veces, también desde el Núcleo, y las mallas
  quedan como al empezar); siguen pasando las del cristal, el final, las Lágrimas, el menú, las opciones y el arranque.
**Pendiente:** medir en un PC con tarjeta gráfica si se nota un tirón al regenerar un cristal muy roto.

## 2026-12-25 · El Corte corta de verdad, el sol no se vuelve blanco y la Constelación se explica sola

**Qué cambia** (pedidos del equipo: "un corte fino como si fueras Zoro, cortar un cristal por la mitad y que caiga", "que el
sol no se vuelva blanco", "su HUD más lejos del medio y que crezca más lento", "no entiendo cómo usar el de las estrellas",
"el corte no se puede usar si no hay cristal").

- **Corte Dimensional**: ya no estalla. Cada trazo es un tajo recto y fino que deja sólo una línea; un instante después, el
  trozo de cristal que ha separado resbala por ella, cae rodando y se rompe contra el suelo. Una punta que quepa en el daño
  cae entera; del resto de la montaña sale una losa. El daño es el de antes.
- **Forja Solar**: siempre naranja y dorado. Crece más despacio (5 s con los dos clics a la vez), con un latido y un anillo en
  cada cuarto, y sus barras están a los lados y abajo.
- **Constelación**: el juego dice el paso siguiente, una flecha señala la estrella que cierra la figura, poner la última la
  cierra sola y hay 10 s en vez de 7.
- **Las cuatro Artes funcionan sin cristal delante**: antes, la Constelación no dejaba poner estrellas y los cortes se iban sin
  hacer nada.

**Capturas**: `docs/capturas/arte_corte.jpg`, `arte_sol.jpg`, `arte_constelacion.jpg`.

**Cómo se probó:** `arts_smoke` (las piezas se separan, descuentan y se rompen), nueva `arts_sky_smoke` (las cuatro mirando al
  cielo) y `arts_measure`.

## 2026-12-25 · Sin hongo nuclear en los hechizos de nivel 13 a 15

**Qué cambia** (pedido del equipo: "ese hongo nuclear no tiene sentido, sácalo, además es feo").

- Al impactar, `NukeBlast` ya no levanta el hongo. Quedan la cúpula, el anillo, la columna de luz, la sacudida y el sonido;
  el daño es el mismo. La ficha del nivel 13 en el Grimorio ya no lo nombra.
- **Cómo se probó:** `arts_smoke`, `localization_smoke` y `spell_levels_smoke`; captura nueva en `docs/capturas/nuke_15.jpg`.

## 2026-12-25 · Fuera las luces azules del cristal y el pilar de luz

**Qué cambia** (pedido del equipo: "esas cosas azules sacalas" y "no sé qué es ese pilar de luz, pero sacalo").

- **Las esferas azules eran el Ojo del Cristal**, un Don del Renacer: un punto débil que multiplicaba el daño (x3, x4 o x6). Se
  retira entero, porque sin luz nadie sabría adónde apuntar. Quien lo tenía recupera al cargar todos los Ecos que pagó y el
  Altar del Renacer se lo cuenta.
- **El pilar dorado marcaba dónde caía la Estrella fugaz**, otro Don. La estrella sigue cayendo y dejando sus fragmentos
  dorados, con su aviso, pero ya sin columna de luz.

**Captura**: `docs/capturas/sin_luces_antes_ahora.jpg`.

**Cómo se probó:** capturas en el juego antes y después (el Ojo y la columna salen antes y no después), y las 40 de `tests/smoke`: 38
  bien. `grimoire_click` falla igual en `main`, y `progression` no llega a compilar ni aquí ni en `main` (aunque sale sin error).

## 2026-12-25 · El menú de pausa, en el centro

**Qué cambia** (pedido del equipo: "el menú de pausa no está centrado, como que se fue para abajo").

- **La pausa y las opciones salen centradas** en la pantalla, tengan los botones que tengan. Antes empezaban siempre a la
  misma altura y cada botón nuevo (RENACER, DEPURACIÓN) las alargaba hacia abajo.

**Captura** (antes a la izquierda, ahora a la derecha): `docs/capturas/pausa_centrada_antes_ahora.jpg`.

**Cómo se probó:** `boot_smoke.gd` comprueba ahora el centrado (con el código de antes falla), y capturas del juego con la
  pausa de 5 y 6 botones y las opciones.

## 2026-12-25 · Las manos se ven claras y sin aura alrededor

**Qué cambia** (pedido del equipo: "ahí tus manos se deben ver claramente, la luz esa arcoíris tiene demasiada presencia" y
"esa aura alrededor tuyo es demasiado, sacala").

- **Los rayos arcoíris de la Apoteosis** brillan un 60 % menos y llevan la mitad de color, al cargar y al golpear.
- **Ningún rayo pasa por encima de las manos** y el oscurecido de la carga casi no las toca (`spell_cinema.gdshader`, con la
  silueta `hands_mask`).
- **Las manos ya no se queman en blanco** con la llama pegada a la palma: la luz de los hechizos tiene un tope
  (`LAMP_MAX` en `wizard_hand.gdshader`).
- **Fuera el aura del Vórtice**: el disco de cintas, las motas y la luz alrededor del mago. La mejora aspira igual, los
  fragmentos siguen brillando en su espiral y se sigue oyendo.

**Captura**: `docs/capturas/manos_claras_antes_ahora.jpg`.

**Cómo se probó:** la misma escena grabada antes y ahora (nivel 12, Vórtice aspirando, lanzar y cargar), de noche, y la nueva también
  de día; pasan `spell_cinema_smoke`, `hand_animator_smoke` y `milestones_smoke`.

## 2026-12-25 · El tutorial, al día

**Qué cambia** (pedido del equipo: "hay que actualizar el tutorial inicial").

- **El tutorial del principio habla del juego de ahora**: el Tragón, el cielo de mejoras (Tab) y la Reserva. Dice menos y no
  depende de dónde están las estaciones ni de luces o rótulos.
- **El cielo se abre por la estrella que pide el tutorial.** Antes señalaba la mejora más barata: con 20 de maná el panel
  pedía la Bola de Fuego y el cielo apuntaba a otra.
- **Lecciones sueltas** (`core/lessons.gd`), una vez cada una y cuando pasa de verdad: subir la Potencia al rebotar en una capa
  dura, Q y E con el segundo elemento, mezclarlo, y la tecla de cada Arte al aprenderla. Se quitan al hacerlo o solas (10 s la
  de la capa dura, 25 s las demás). No salen al renacer.
- Tres consejos nuevos en la pantalla de carga (Reserva, capas y Artes) y la tabla de controles del README.

**Captura**: `docs/capturas/tutorial_nuevo.jpg` (se hace con `tests/tools/tutorial_shots.gd`).

**Cómo se probó:** `tutorial_smoke` recorre el tutorial entero y todas las lecciones; el resto de `tests/smoke`, bien.

## 2026-12-25 · Menos HUD y el cooldown a la vista

**Qué cambia** (pedido del equipo: "mucho HUD ahí, y no queda claro cuándo tu hechizo está en cooldown" y "encuentro molesto
tantas palabras flotando, yo pondría iconos que sólo salgan cuando te alejas mucho").

- **Una sola barra de hechizos, abajo en el centro** (`ui/spell_bar.gd`): las dos manos, la gema del báculo y las Artes, cada
  una con su botón o su tecla. Recargando, el icono se apaga bajo una cortina que baja, con los segundos que faltan; al estar
  listo, destella. Si no llega la Reserva, sale una gota roja. Sustituye a "[Q] ESCARCHA", "ARCANO [E]" y a los huecos de
  abajo a la izquierda.
- **Un arco por mano en la mira**: se llena mientras recarga y desaparece al estar lista. Antes era un solo anillo con la
  media de las dos manos. Pulsar antes de tiempo pone en rojo el arco y sacude el hueco.
- **Panel del mago sin placa ni rótulos**: el número de la Reserva sólo sale cuando no está llena.
- **La barra del Pilón sólo sale** al entregar cristales y a menos de 13 m del Pilón o del Tragón.
- **La bolsa dice "4 / 15"**; lo que vale, sólo al recoger algo o cuando está llena.
- **Las estaciones ya no llevan su nombre flotando**: un icono pequeño (Pilón, Tragón, Santuario, Jaula) que sólo sale a más
  de 32 m. La guía dice el nombre de su objetivo unos segundos y luego deja sólo el rombo.

**Captura**: `docs/capturas/hud_antes_ahora.jpg`.

**Cómo se probó:** en partida con `tests/tools/hud_shots.gd` (nuevo: captura el HUD al empezar, recargando, con todo
  aprendido, sin Reserva y a varias distancias), la prueba nueva `tests/smoke/hud_smoke.gd` y otras 25 de `tests/smoke`.
**Pendiente:** probarlo en Windows y en Steam Deck.

## 2026-12-25 · El ratón libre y un cursor propio

**Qué cambia** (pedido del equipo: "déjame ocupar el mouse más libremente en HUDs, y que tenga un cursor propio el juego").

- **Alt suelta el ratón mientras juegas**: un toque lo deja suelto; mantenida, sólo mientras se aprieta. Se sigue andando.
  Con otro toque o un clic en el valle vuelve la mira. Si te vas con Alt+Tab, al volver también.
- **Con el ratón suelto el HUD se toca**: botones de Mejoras, Hechizos y Menú arriba a la derecha; el retrato abre el
  Espejo, el maná abre el cielo de mejoras y las etiquetas de las manos y la gema cambian de elemento.
- **Arreglado: un clic quitaba el ratón** en la Mesa de Runas, el Libro de Hechizos, el Espejo y la pantalla final.
- **El clic derecho vuelve atrás** en todas las pantallas del juego, y un clic fuera del libro o del Espejo los cierra.
- Con la Mesa de Runas abierta, Esc la cierra (antes salía la pausa). La rueda ya no quita el ratón.
- **Cursor propio** en pixel art: punta de cristal y, sobre lo que se pulsa, el guante del mago. Crece con la ventana.

**Cómo se probó**: `tests/smoke/free_mouse_smoke.gd` (nuevo) y las pruebas de menús, Artes, tutorial, final y arranque;
con teclado y ratón reales en Linux (Xvfb). Sin probar en Windows ni en Steam Deck.

![Ratón suelto](docs/capturas/raton_suelto.png)

## 2026-12-25 · El juego se actualiza solo al abrirlo

**Qué cambia** (pedido del equipo: "actualizaciones automáticas con Cloudflare, que se actualice al entrar").

- **Al abrir el juego se busca si hay algo nuevo**; si lo hay, la pantalla de carga lo baja ("TRAYENDO LAS NOVEDADES"), el
  juego se reinicia solo y el título dice "¡EL VALLE TIENE NOVEDADES!". Sólo se bajan los archivos que cambian.
- **Cada push a `main` se publica solo** en Cloudflare Pages desde GitHub Actions, si pasa las pruebas rápidas.
- Sin internet, con un archivo corrupto o con una actualización que no arranca, se juega con lo que ya había.
- Cómo funciona y cómo se instala: `docs/actualizaciones.md`.

**Captura**: `docs/capturas/actualizacion.jpg`.

**Cómo se probó:** un juego exportado de Linux contra un servidor local: bajó 43 de 3.406 archivos, se reinició y arrancó con
  una clase, una tecla y un parámetro de shader nuevos; también sin servidor, con archivos corruptos y con un paquete que
  no arranca. Nueva prueba `tests/smoke/updates_smoke.gd`.
**Encendido** el mismo día en `https://can-you-destroy-it.pages.dev`. Cada publicación se comprueba sola con el código del juego
  (`tests/tools/updates_live.gd`): la encuentra, baja una muestra y la monta.
**Pendiente:** repartir el juego una vez más (las copias de antes no saben actualizarse) y probarlo en Windows.

## 2026-12-24 · El menú de trucos (Alt+F1), para todos

**Qué cambia** (pedido del equipo: "quiero que siempre esté habilitado, actívalo para todos").

- **Alt+F1 abre el menú de depuración en cualquier build**, también en la final. Antes sólo salía en las de desarrollo o con
  `--debug-menu`; ese argumento y la etiqueta de exportación `debug_menu` desaparecen porque ya no hacen falta.
- **El botón DEPURACIÓN de la pausa** también sale siempre, para los PC donde Alt+F1 lo captura otro programa.
- Las teclas sueltas de desarrollo (G, L, M, N y 1 a 5) siguen sólo en las builds de desarrollo.

**Cómo se probó:** las 39 de `tests/smoke` bien, y una build final de Linux exportada (sin modo debug): Alt+F1 lo abre, los trucos
  funcionan y la pausa enseña el botón, que también lo abre.
**Pendiente:** al publicar logros de Steam, decidir si se desactivan al usar los trucos.

## 2026-12-24 · El Tragón: un bicho gordo se come los cristales

**Qué cambia** (pedido del equipo: "mejorar drásticamente la entrega de cristales... un bicho gigante gordo y gracioso que
haga distintos ruidos según el tamaño del cristal, que tenga un absorbedor en el trasero y saque un líquido mágico que
llega al contenedor", y "que abra la boca con un sonidito cuando te acercas").

- **La trituradora y su palanca desaparecen.** En su sitio está el **Tragón** (`pylon/crystal_glutton.gd`, cuerpo en
  `glutton_body.gd`, modelo de `tools/blender/glutton.py`), de unos 4 m, girado para enseñar la cara a quien llega.
- **Rediseñado tras verlo** (pedido del equipo: "es muy feo y que abra la boca así me perturba", "los dientes atraviesan
  el sprite"): ahora es una bola blandita tipo hámster, con ojazos brillantes, orejas redondas y mofletes que se le
  hinchan al masticar. Ni dientes ni cabeza partida. Los cristales entran siempre de frente.
- **Abre la boca con toda la cara** (pedido del equipo: "no se le deforma la cara ni se le mueve la nariz, sólo cambia su
  boca a un hoyo"): la sonrisa se abre, baja la mandíbula, sube el hocico con la nariz y se estiran los mofletes y los
  ojos. La piel se deforma en `glutton_face.gdshaderinc`; `GluttonBody._bend` mueve lo demás con la misma cuenta.
- **Voz de hámster** (pedido del equipo): chilliditos, roer a mordisquitos, mofletes que hacen pop y una risita tras el
  eructo. El trasero suelta burbujas en vez de pedorretas.
- **Entregar es un toque de F** a menos de 6,5 m, sin mirarlo y sin mantener la tecla: toda la bolsa sale volando a su
  boca. La primera bolsa (15) sale en 0,9 s (antes, 2,7 s y aún había que tirar de la palanca)
  y la más grande (150) en 3,2 s (antes, casi 15 s).
- **Abre la boquita con un "¡iip, iiip!"** cuando te acercas (9 m) y te sigue con los ojos.
- **Cada cristal conserva su tamaño** de la mano a la panza, que es transparente: se amontonan, se empujan y se deshacen.
- **Un ruido por tamaño**, de un "ñic" con la astilla a un "¡pop!" con la boca llena con el pedrusco; al acabar, eructa según lo comido.
- **La ventosa del trasero** suelta el maná: cada cristal es un bulto que recorre el tubo (`mana_hose.gd`) y cae dentro
  del Pilón. El maná se cobra al llegar.
- Es sólido para el mago, pero los hechizos lo atraviesan: no tapa los disparos al cristal.
- Los **familiares**, el **Envío directo**, el **Vórtice** y la **Gravedad** le dan de comer directamente; ya nadie tira
  de nada. La mejora Engranajes pasa a ser **Buen apetito** (mismo coste y mismos valores; se conserva lo comprado).
- Guía, tutorial, rótulos y textos (español e inglés, "Gulper") hablan del Tragón.
- **Balance** (`tools/balance_sim.py`): la partida del jugador normal queda igual (117,0 -> 117,2 min).

**Capturas**: `docs/capturas/tragon.gif`, `tragon_boca.jpg`, `tragon_panza.jpg`, `tragon_tubo.jpg`.

**Cómo se probó:** las 39 de `tests/smoke` bien. `loop_smoke` mide la entrega y `stations_smoke` comprueba que abre la boca,
  que come de espaldas y por los lados, que es sólido y que el pedrusco no encoge. Capturas en el valle real.
**Pendiente:** escuchar los sonidos en una partida; se han medido, no oído.

## 2026-12-24 · Todos los sonidos, nuevos y con grabaciones reales

**Qué cambia** (pedido del equipo: "quiero que los sonidos sean épicos, de buena calidad y que no se vuelvan
repetitivos; el de cargar un hechizo cuando van saliendo los círculos mágicos es muy repetitivo").

- **Cada hechizo suena a sí mismo.** Las 26 combinaciones tienen su propio inicio de carga, un golpe distinto por cada
  círculo mágico (cinco, cada uno mayor que el anterior), su acorde de potencia completa, su bucle, tres lanzamientos y tres
  impactos. Antes todas compartían las mismas cuatro campanas y el mismo acorde.
- **Nada suena dos veces igual** (`fx/sound_takes.gd`): los sonidos frecuentes tienen de 2 a 5 tomas que se reparten sin
  repetir la última. Lo usan `AudioDirector.play_sfx` y todos los reproductores 3D. Se cargan de fondo al arrancar.
- **Las cuatro Artes (X, Z, C, V), las que más impresionan** (pedido del equipo): cada una con entrada propia
  (`ArtDef.begin_sfx`) y un final propio con orquesta, coro y trueno, en vez de compartir la bomba (Constelación no tenía
  final). Su golpe grande suena unos 4 dB por encima de la media de los combinados y dura casi el triple; el valle se calla justo antes
  (Forja Solar y Constelación) y la música baja al máximo (`AudioDirector.heaviness`). Van al compás de sus
  animaciones nuevas (PR 46): la pantalla que se parte, la figura que se desploma y el picado del dragón tienen su sonido. Con
  nivel 13 o más, la bomba suena 8 dB por debajo para no tapar el final.
- **Todo lo demás, rehecho**: cristal, fragmentos, trituradora, Pilón, Lágrimas, runas, báculo, Artes (el dragón ruge con
  osos y leones), bichos, familiares, pájaros, valle de día y de noche, casucha, menús, rangos (cada uno con más orquesta) y
  final.
- **De dónde salen**: grabaciones reales CC0 (ver `CREDITS.md`) cortadas y mezcladas con `tools/sfx/`. Sin voces de IA. La
  música y los volúmenes de serie no cambian; cada sonido nuevo tiene la sonoridad del que sustituye.
- Se borran los 25 `tools/sfx_*.py` del prototipo; el tema del Núcleo que hacía uno de ellos pasa a
  `tools/music_tension.py` (sale idéntico).
- `audio/sfx` pasa de 11 a unos 42 MB.
- **Cómo se probó:** `sounds_smoke` (nuevo) y otras 38 de `tests/smoke`, todas bien. Duración, ataque, sonoridad y graves medidos en los archivos.
- **Pendiente:** escucharlo en una partida. Se ha comprobado midiendo y con espectrogramas, no de oído.

## 2026-12-24 · Las Artes, muy por encima de los demás hechizos

**Qué cambia** (pedido del equipo: "los hechizos que utilizas con las teclas deben ser los más espectaculares con
diferencia"). Sólo cambia lo que se ve: el daño, el maná y las recargas son los mismos.

- **Escenario común** (`ArtStage`): con cualquier Arte cambia el cielo entero y se refleja en el cristal (vacío
  resquebrajado, eclipse, noche estrellada o aurora), el valle se oscurece y las llamas de las manos se recogen. El
  último golpe es un remate propio: cámara lenta, cúpula, nueve columnas de luz, trozos enormes volando y una lluvia de
  brasas, estrellas o hielo.
- **Corte Dimensional**: cada corte deja abierta una grieta al vacío. Cuando han llegado todos, el mundo se para y la
  pantalla se parte por tus trazos; después estalla todo a la vez.
- **Forja Solar**: nace como una brasa y crece hasta llenar media pantalla, con discos de plasma, llamaradas y cola de fuego
  al caer.
- **Constelación**: la figura que dibujas aparece también gigante sobre el cristal; al cerrarla se enciende, se ata a la
  tuya y se desploma encima.
- **Dragón de Escarcha**: más grande, con alas de aurora y estelas. Se despide subiendo, abre un sello, se tira en picado
  y deja una corona de púas de hielo.
- Tiempos nuevos: el Corte espera 0,62 s con la pantalla partida; la figura del cielo tarda 0,6 s en caer; el dragón sube
  hasta 2 s antes del picado.
- Los destellos respetan "Destellos" de las opciones, y el temblor, el suyo.
- **Cómo se probó:** las 38 pruebas de `tests/smoke`, todas bien (`arts_smoke` comprueba además que el cielo se abre y que
  todo se recoge al acabar); el daño de las cuatro a nivel 8, medido antes y después, sale parecido; grabadas en partida a
  nivel 8 y 10. Capturas en `docs/capturas/arte_*`.
- **Pendiente:** jugarlo a mano y medir los FPS con una tarjeta gráfica real y en la Steam Deck: el remate llena la pantalla.

## 2026-12-24 · Sonidos y música más bajos de serie

**Qué cambia** (pedido del equipo: "bájale al volumen de los sonidos por defecto").

- De serie, **Efectos** e **Interfaz** pasan del 100 al 50 % (-6 dB), **Ambiente** del 80 al 60 %
  (-2,5 dB) y **Música** del 80 al 70 % (-1,2 dB). El volumen general sigue igual.
- Quien ya tenía opciones guardadas también lo nota: el volumen que siga en el valor de serie antiguo pasa al nuevo una
  sola vez (`audio/defaults_version` en las opciones). Los que se hubieran movido a mano se respetan.
- **Cómo se probó:** `settings_smoke`, con opciones antiguas, volúmenes elegidos y "Restaurar valores".
- **Pendiente:** escucharlo en una partida; no se ha podido oír, sólo comprobar los valores.

## 2026-12-24 · Cristal duro, Artes, constelaciones, bichitos y cielo, juntos en `main`

**Qué cambia:** entran a la vez los PR 37 a 41 (las siete entradas de abajo). Sólo chocaban estas notas y
`project_context.md`; se conservan todas las entradas.

- **Cómo se probó:** las 38 pruebas de `tests/smoke` con todo junto, todas bien (`grimoire_click_smoke` necesita ventana:
  `xvfb-run`). Partidas guardadas con el `main` anterior, al 35 y al 80 % de cristal roto: cargan con su cristal, su maná y
  sus mejoras, y se pueden acabar. Capturas de día y de noche.
- **Problema conocido, de antes:** con la CPU saturada y muchos golpes enormes seguidos, `CrystalVolume.mesh_chunk` puede
  dar "Out of bounds get index" en un hilo. También pasa en el `main` anterior.
- **Pendiente:** jugarlo a mano y medir los FPS con una tarjeta gráfica real y en la Steam Deck.

## 2026-12-24 · Cielo, nubes y noche estrellada nuevos

**Qué cambia** (pedido del equipo: "las nubes, el cielo y la noche estrellada hay que mejorarlas más").

- **Nubes** con volumen: cúmulos esculpidos bola a bola (`tools/sky_clouds.py`) que el sol y la luna iluminan de
  verdad. De día, blancas con sombra azul; al atardecer, doradas por un lado y violetas por el otro, con el borde
  encendido si el sol queda detrás; de noche, plateadas. Un banco lejano, cúmulos medios que van más deprisa y cirros altos.
- **Nubes del cristal** (`CrystalClouds`): dejan de ser rocas grises y usan las mismas nubes; se funden donde lo rozan.
- **Amanecer y atardecer**: resplandor cálido alrededor del sol bajo y sombra violeta al otro lado.
- **Noche**: Vía Láctea sobre el castillo con la nebulosa del cielo de constelaciones del Grimorio, estrellas redondas
  de cuatro colores que titilan (más juntas en la Vía Láctea), luna con mares y cráteres y alguna estrella fugaz.
- En PIXEL, lo mismo a tres tonos y con trama. Las auroras y el agujero de nubes del final siguen igual.
- Capturas: `docs/capturas/cielo_*`. Herramienta: `tests/tools/sky_shots.gd`.
- **Rendimiento** (`world_bench`, versión corta mirando al cielo, sin niebla, dibujando por CPU): 526 -> 547 ms de
  día y 480 -> 489 ms de noche.
- **Cómo se probó:** las 35 pruebas de `tests/smoke`; sólo falla `grimoire_click_smoke` (3 comprobaciones, las mismas que ya
  fallaban en `main`). Visto en PINTADO y en PIXEL, de día, al amanecer, al atardecer, de noche y en el final.
- **Pendiente:** medirlo con una tarjeta gráfica real y en la Steam Deck.

## 2026-12-24 · El Grimorio se vuelve un cielo de constelaciones

**Qué cambia** (pedido del equipo: "que al apretar TAB mires para arriba y salgan las estrellas, espectaculares, y ese
sea la rama de mejora, que sea más como un árbol que se va abriendo y quede más claro qué es cada mejora"). Va encima de
las entradas de abajo (Artes, ayudantes flojos, capas duras y Reserva).

- **Tab: mirar arriba.** El mago levanta la cabeza, la noche cae sobre el valle con el borde hecho jirones y aparece el
  cielo: nebulosa que se mueve despacio, 2.600 estrellas y nueve constelaciones en anillo. Q y E (o la rueda) lo giran.
- **Cada rama es una figura:** Mago, Fénix (Chispa), Ciervo (Escarcha), Serpiente (Rayo), Navío (Viento), Tortuga
  (Tierra), Ojo (Arcano), Corazón (Núcleo) y Búho. La figura se enciende según lo que se lleva inscrito.
- **Árbol que se abre:** nace en una raíz. La Potencia es el tronco, con una estrella por nivel hasta el 15; las demás
  son medallones con icono, nombre y un arco por nivel. Al comprar, la luz corre por la rama y despierta a las siguientes.
- **Ficha fija a la derecha** (`StarCard`): qué hace, antes y después con los números reales del hechizo, lo que falta
  (mejoras, combinaciones, cristal roto) y el precio.
- **Se compra en cualquier sitio**, ya no sólo en el atril (que sigue abriendo el cielo). Para volver a lo de antes:
  `grimoire_buy_anywhere` apagado en `data/balance/default_balance.tres`. El tutorial pide pulsar Tab.
- Las mejoras de recoger, triturar y familiares pasan del Mago a **El Búho**. Requisitos y efectos, iguales.
- También con teclado: WASD o flechas para moverse, Espacio o Intro para inscribir.
- Con el cielo delante, el valle y la magia no se dibujan; cerrado, el cielo no cuesta nada.
- Herramientas: `tools/sky_art.py` (nebulosa y figuras), `tools/sfx_sky.py` (cinco sonidos),
  `tests/tools/grimoire_shots.gd` y `grimoire_film.gd`. Textos en inglés.
- Capturas: `docs/capturas/cielo_*.jpg`.
- **Cómo se probó:** las 38 pruebas de `tests/smoke` pasan (nueva, `sky_chart_smoke`: cada mejora tiene su estrella y
  ninguna se pisa; `grimoire_click_smoke`, que fallaba en `main`, rehecha para el cielo). Las nueve constelaciones se
  miraron en capturas y la entrada, la compra y el giro en vídeo dentro del juego.
- **Pendiente:** jugarlo a mano y medir los FPS con una tarjeta gráfica real (aquí se dibuja por software); probar a
  1280x800.
- **Costes más altos:** sin viajes al atril la partida se acortaba de 122 a 83 min (simulador, jugador normal), así que
  suben los precios en maná: hasta 35, igual; los de 100 a 3.000, unas 3 veces; de 20.000 a 60.000, cerca del doble; los
  últimos niveles, entre 1,25 y 1,6 veces. Los despertares, las Artes y el Núcleo no cambian. Queda en 117 min (normal) y
  91 (eficiente, antes 99). La espera más larga entre compras pasa de 205 a 276 s.

## 2026-12-24 · Sólo el agujero negro absorbe: Magnetismo, Viento y Tornado nuevos

**Qué cambia** (pedido del equipo: "hay varios hechizos que absorben cristales y sólo es útil el que crea un agujero
negro que absorbe todo, sólo deja ése [...], los otros cámbialos").

- **Gravedad** (Arcano + Tierra) no se toca: es el único hechizo que recoge fragmentos.
- **Magnetismo** (Tierra + Rayo) ya hace daño: imanta el cristal, le arranca siete losas que flotan girando entre rayos
  rojos y azules, y se las estampa de vuelta una tras otra; la última es la mayor (`MagnetSlam`). Daño y coste como el
  Terremoto (gasta 43 en vez de 14, recarga 3,4 s en vez de 6).
- **Viento:** cada golpe abre un tajo de 8 m que cruza el impacto y arranca un 25 % más (`WindBlades`); ya no barre
  fragmentos hacia ti.
- **Tornado** y su Eco: además del túnel, tres tajos de 16 m en estrella alrededor de la boca. Su multiplicador baja
  (6,2 a 4,5 y 5,0 a 3,6) para que en total peguen casi lo mismo que antes.
- Las mejoras Telequinesis y Vórtice, que recogen solas, siguen igual: no son hechizos.
- **Ritmo** (`tools/balance_sim.py`, que ya cuenta las losas y los tajos): jugador normal, unos 122 min (antes 126).
- **Cómo se probó:** `combos_smoke` comprueba que sólo Gravedad recoge fragmentos y que las siete losas salen y vuelven.
  Las 37 pruebas de `tests/smoke`: sólo falla `grimoire_click_smoke`, igual que en `main`.
- Grabación: `tests/tools/spell_shots.gd`. Capturas: `docs/capturas/magnetismo_losas.jpg` y `tornado_tajos.jpg`.

## 2026-12-24 · Artes: hechizos que se hacen con las manos, y niveles hasta el 15

**Qué cambia** (pedido del equipo: "pon 3 niveles más de hechizos para que el nivel máximo sea 15 y sean nukes de
destrucción masiva" y "hay que hacer hechizos más dinámicos e interesantes, no sólo cargar y soltar"). Va encima de la
entrada de abajo (capas duras y Reserva).

- **Niveles 13, 14 y 15** para todas las Potencias: Cataclismo, Extinción y Fin del Mundo. Se abren con el cristal al
  55, 70 y 82 % destruido, cada uno multiplica el daño del anterior por unas 2,5 (`ElementDef.NUKE_GROWTH`) y cargarlos
  del todo premia con x4,5, x6,5 y x10. Al impactar estalla `NukeBlast`: cúpula, anillo que corre por el valle, columna
  y hongo del color del elemento.
- **Artes** (`SpellArts`, `game/spells/arts/`): hechizos aparte, con tecla, recarga y nodo propio en el Grimorio. Suben
  con la Potencia de su elemento y gastan Reserva (como mucho, la barra entera).

  | Arte | Tecla | Cómo se hace | Recarga |
  |---|---|---|---|
  | Forja Solar (Chispa) | Z | Clic izquierdo alimenta un sol en lo alto, el derecho lo comprime; baja solo | 38 s |
  | Corte Dimensional (Arcano) | X | El tiempo se para; se dibujan de 3 a 10 cortes que luego salen uno tras otro | 40 s |
  | Constelación (Rayo) | C | A cámara lenta se clavan estrellas; si se cierra la figura, el cielo cae dentro | 32 s |
  | Dragón de Escarcha (Escarcha) | V | Persigue la mirada, muerde y congela, con las manos libres | 34 s |

- **Tiempo parado** (`HitStop.set_world`): el valle se queda quieto y en gris (`TimeVeil`); manos, magia y HUD siguen en
  color. Cancelar, abrir un menú o perder el foco lo devuelve siempre.
- HUD: huecos abajo a la izquierda con icono, tecla y recarga; instrucciones y medidores junto a la mira (`ArtSlots`).
- Modelos nuevos de Blender (cabeza, anillo y cola del dragón) y 16 sonidos (`tools/sfx_arts.py`). Textos en inglés.
- **Ritmo** (`tools/balance_sim.py`, que ya cuenta las Artes): jugador normal, unas 2 h 10 min; aprende las Artes entre
  el minuto 30 y el 70 y llega al nivel 15 en los últimos minutos.
- Herramientas: `tests/tools/arts_shots.gd` graba las Artes y la bomba; `tests/tools/arts_measure.gd` mide lo que
  arranca cada una.
- Capturas: `docs/capturas/arte_*.jpg` y `nuke_15.jpg`.
- **Cómo se probó:** las 37 pruebas de `tests/smoke` (nueva: `arts_smoke`); sólo falla `grimoire_click_smoke`, con las
  mismas 3 comprobaciones que en `main`. Cada Arte se midió en el juego a niveles 8, 11, 13 y 15 y se grabó en vídeo.
- **Pendiente:** jugarlo a mano de principio a fin y medir el rendimiento con una tarjeta gráfica real.

## 2026-12-24 · Lo que pega solo al cristal apenas lo araña

**Qué cambia** (pedido del equipo: "saca esas cosas que le pegan automáticamente al cristal o hacelas muy débiles").

- **Familiar hechicero:** cada chispa hace el 5 % de una Chispa del mago (antes el 220 %): de 1 a 6 de daño según
  el nivel. Cuesta 350 y 700 (antes 1800 y 3400).
- **Resonancia del Pilón:** el rayo hace de 2 a 30 de daño (antes de 25 a 600). Cuesta de 1100 a 10000 (antes de 5700
  a 51000).
- Las dos siguen por lo que se ve, y sus textos ya dicen que son flojas. Ecos, réplicas y Artes no cambian: salen de
  un hechizo del mago.
- Simulador: jugador normal 126 a 128 min, eficiente 93 a 97 min.

## 2026-12-24 · Cristal por capas de dureza y Reserva de maná

**Qué cambia** (pedido del equipo: "hay que hacer mucho más difícil romper el cristal, no debería poder hacer un
agujero de un lado a otro con sólo la segunda mejora" y "hay que hacer un sistema de maná o de cooldown o el juego es
sólo spamear").

- **Cada capa es más dura que la de fuera** (`CrystalLayerDef.hardness`, `min_level`, `full_level`): por debajo de su
  nivel mínimo el hechizo rebota y el juego dice cuál hace falta; desde ahí muerde cada vez más hasta su nivel pleno.

  | Capa | Dureza | Empieza a ceder | Muerde del todo |
  |---|---|---|---|
  | Corteza | x1 | nivel 1 | nivel 1 |
  | Manto | x3,5 | nivel 5 | nivel 8 |
  | Venas | x9 | nivel 7 | nivel 11 |
  | Corazón | x15 | nivel 9 | nivel 12 |

  Antes, 68 Bolas de Fuego de nivel 3 en el mismo punto atravesaban el cristal entero; ahora rebotan contra el Manto a
  unos 5 m. El cráter también se aplana contra la capa dura en vez de comérsela por detrás.
- **A ras de suelo ya no hay atajo:** al hornear el volumen, el suelo contaba como superficie y los primeros 4 m sobre
  él eran Corteza, así que disparando de pie se cruzaba el cristal entero por debajo del Manto (60 m con 41 golpes de
  nivel 3). Ahora las capas siguen hasta el suelo (`tools/crystal_volume.py`, `buried_depth`); la forma y las geodas no
  cambian, y la rejilla que se guarda en la partida es la misma.
- **Reserva**: lanzar gasta y vuelve sola (4 por segundo, el triple si se deja de lanzar 1 s). Un hechizo suelto
  cuesta de 3 a 7, un combinado de 14 a 48, una triple hasta 69, y más desde el nivel 5 (x1,1 a x2 en el 12; la tabla
  llega al 15). Un golpe resonante devuelve la mitad. Se ve en el panel del mago. Se llama Reserva porque «maná» ya es
  la moneda del Grimorio. La recarga propia de cada hechizo sigue igual.
- **Panel del mago** arriba a la izquierda (`WizardPanel`; pedido del equipo: "un HUD con tu personaje, nivel de mago,
  maná"): retrato con su nivel de mago, el rango con lo que falta para el siguiente y la Reserva como un tubo de maná
  líquido, que enseña lo que costará lo que se está cargando. Al lanzar, el maná sale volando hacia las manos; al
  descansar, vuelve en chispas; si no llega, el panel se sacude en rojo. El mago respira, parpadea, y sus ojos toman el
  color del hechizo que se carga; la túnica y el marco cambian con el rango. El retrato sale de
  `tools/make_wizard_portrait.py`. La barra del Pilón pasa debajo.
- **Dos mejoras nuevas** en la página del Mago: Reserva (100 a 300) y Caudal (4 a 10 por segundo).
- **Ascensión y Apoteosis** multiplican menos (x1,3 a x1,5 y x2, y su premio de carga baja a x2,6 y x3,2): con los
  números de antes, una sola se saltaba todas las capas.
- El maná por fragmento sube en el Manto y las Venas (hasta x2,8), donde cada golpe arranca menos.
- El rayo del Pilón busca un sitio que pueda romper. El número de daño sale apagado si a la capa le falta nivel.
- **Ritmo** (`tools/balance_sim.py`, que ya cuenta dureza y Reserva): jugador normal, de 74 a 126 min; eficiente, de 51
  a 93. Ningún hueco de más de 180 s entre compras.
- Capturas: `docs/capturas/panel_mago.png`, `panel_mago_rangos.png` y `capa_dura.png`.
- **Cómo se probó:** las 36 pruebas de `tests/smoke` (nueva: `hardness_reserve_smoke`); sólo falla
  `grimoire_click_smoke`, con las mismas 3 comprobaciones que en `main`. Se taladró además con nivel 3 desde 45 puntos
  alrededor del cristal: todos acaban rebotando. Siete pruebas daban por hecho que cualquier golpe rompía cualquier
  capa y ahora dicen de qué nivel es el suyo. Falta jugarlo a mano de principio a fin.

## 2026-12-24 · Los bichitos, con el estilo del valle

**Qué cambia** (pedido del equipo: "los bichitos no parecen mucho del juego, puedes editarlos un poco para que calcen más
con el estilo artístico"). Son los mismos cinco bichos y los dos buhitos, retocados: antes parecían juguetes de plástico.

- **Tallados:** piel de caras planas con los cantos gastados (`kit.chisel`), mechones y plumas en punta (`kit.facet`).
- **Pintados como el valle:** manchas, polvo arriba y sombra añil abajo en `critter_toon.gdshader`, pegados al bicho; sin
  brillo de plástico ni tanta luz propia.
- **Colores del valle** en `data/critters/*.tres`; ojos algo más pequeños, blanco hueso y con más iris.
- **Cristales:** les brotan puntas azules, o violeta en Pelusín y Babosín. Dientón lleva musgo.
- **Arreglo:** las plumas de los buhitos salían de canto; ahora se solapan como tejas.
- **Igual que antes:** comportamiento, tamaño, golpes y recompensas.
- **Cómo se probó:** capturas de día, de noche y en movimiento, y las diez pruebas de `tests/smoke` que los usan. `runes_smoke`
  se cerró una vez con un fallo interno de Godot al correr en paralelo; repetida dos veces, pasa.
- **Pendiente:** medir el rendimiento con una tarjeta gráfica real (los modelos tienen más vértices).

## 2026-12-22 · Mapa y hechizos de Blender, juntos en `main`

Se juntan los dos cambios de abajo (PR 34 y 35). No tocaban los mismos archivos del juego: sólo chocaban las notas y se
conservan todas las entradas.

- **Cómo se probó:** las 35 pruebas de `tests/smoke` con todo junto; sólo falla `grimoire_click_smoke` (3
  comprobaciones, las mismas que ya fallaban en `main`).
- **Pendiente:** medir el rendimiento con una tarjeta gráfica real y en la Steam Deck. Las Estalactitas aún se ven
  pequeñas al caer.

## 2026-12-22 · Todo el mapa, modelado en Blender

**Qué cambia** (pedido del equipo: "quiero que pases todo el mapa a Blender, muebles, casas, todo"). Los objetos del
mapa ya no se construyen con prismas por código: son modelos hechos con scripts de Blender (`tools/blender/`).

- **Casucha** con entramado, tejas y chimenea; dentro, cama con colcha, alfombra tejida, estantes con pociones, libros,
  hierbas colgadas, caldero y chimenea de piedra.
- **Santuario** con columnas talladas, suelo de losas con estrella y sus muebles: librerías, mapa estelar, telescopio,
  candelabros, atril, Mesa de Runas, Espejo del Archimago y trofeos. Los muebles miran ahora hacia dentro.
- **Pilón, Trituradora y nido** de los familiares.
- **Castillo** con almenas, matacanes y ventanas, sobre un peñón de roca; **aldea** con tres tipos de casa en corro
  alrededor de su campanario; **sierra** continua con crestas en vez de conos sueltos. Los árboles ya no crecen encima
  de las casas.
- **Bosque** (dos abetos y dos árboles de copa), rocas con musgo, setas, tocones, troncos, losas, farolas y cinco
  flores. La **hierba** son matas de briznas en vez de tacos oscuros.
- **Cristales:** fragmentos sueltos (tres formas por tipo), brotes del valle, geodas, Lágrimas, sellos y Núcleo. El
  Cristal Madre **no se toca**: sigue siendo el volumen que se excava.
- Siguen por código, a propósito: la altura del suelo, las cintas de los caminos, los colliders, las luces y las
  animaciones. No cambian medidas ni sitios de las estaciones; el bosque y la aldea sí se han vuelto a repartir.
- Arreglo: hierba, piedras y farolas se apoyan en la malla del suelo (`Valley.surface_height`); antes podían quedar
  hasta 15 cm hundidas o en el aire.
- Capturas: `docs/capturas/mapa_blender_*.jpg`. Herramientas: `tests/tools/map_shots.gd` (el mapa en partida) y
  `model_gallery.gd` (un modelo suelto).
- **Cómo se probó:** las 35 pruebas de `tests/smoke`; sólo falla `grimoire_click_smoke` (3 comprobaciones, igual que en
  `main`). Después del último retoque (sombras y formato) se repitieron seis: arranque, final, estaciones, hitos,
  efectos del valle y tutorial. Ningún aviso de GDScript nuevo. Visto en PINTADO, en PIXEL y de noche.
- **Rendimiento** (`world_bench`, dibujando por CPU, versión corta de 8 fotogramas por vista): 446 -> 511 ms de media;
  según la vista, entre 2 y 4,4 veces más triángulos, y sus sombras entre 1,5 y 3,2 veces más.
- **Pendiente:** medirlo con una tarjeta gráfica real y en la Steam Deck.

## 2026-12-22 · Hechizos con cuerpo, modelados en Blender

**Qué cambia** (pedido del equipo: "los hechizos que necesiten 3D también deberías ponerlos con Blender, como por
ejemplo el meteorito", "bola de fuego, etc."). Lo que tiene materia ya no es un dibujo plano de cara a la cámara:

- **Meteoro**: roca con cráteres y grietas hondas por las que corre la lava, envuelta en lenguas de fuego que se
  escapan hacia arriba al caer.
- **Bola de Fuego** (y Eco de Fuego y Torbellino): un núcleo que hierve dentro de una piel de llamas que ondean, se
  alargan con la velocidad y se abren en jirones.
- **Tierra, Terremoto y Erupción**: canto y peñasco tallados, en estratos y con vetas encendidas.
- **Escarcha, Ventisca, Lanza de Hielo, Lanza Cargada, Eco de Hielo y Estalactitas**: cristales facetados con vetas por
  dentro; las lanzas apuntan hacia donde vuelan y crecen al alejarse de la mano.
- **Impactos**: el fuego levanta una llamarada con volumen; el hielo y la roca hacen brotar una corona de púas que se
  deshace, y saltan trozos de verdad (antes, cajas).
- La Chispa de la mano, el rayo, el viento, el arcano y el plasma siguen siendo luz: no tienen cuerpo que modelar.
- El daño, los tiempos y los sonidos no cambian.

**Cómo se rehacen**: `pip install bpy` y `python tools/blender/spells.py [nombre]` (`--preview CARPETA` los dibuja sin
abrir el juego). El modelo de cada hechizo se elige en `SpellVisualDef.model`. Para verlos:
`tests/vfx_gallery/models_lab.tscn` y, en partida, `tests/tools/spell_shots.gd`.

[Antes / ahora](docs/capturas/hechizos_3d_antes_ahora.png) ·
[Meteoro](docs/capturas/hechizos_3d_meteoro.gif) · [Bola de Fuego](docs/capturas/hechizos_3d_bola_de_fuego.gif) ·
[Terremoto](docs/capturas/hechizos_3d_terremoto.gif)

**Cómo se probó:** las 35 pruebas de `tests/smoke`: pasan 34 y `grimoire_click_smoke` falla en las mismas 3
comprobaciones que ya fallaban en `main`. Tras el último retoque (corona de hielo más grande) se repitieron
`meteor_smoke`, `combos_smoke` y `fireball_flight_smoke`. Los scripts tocados no dan avisos y cinco hechizos se
compararon en partida, antes y ahora. **Sin medir**: el rendimiento en una gráfica real o en Steam Deck (aquí se dibuja
por CPU).

## 2026-12-22 · Cristal, manos y bichos nuevos, juntos en `main`

Se juntan los tres cambios de abajo (PR 30, 31 y 32) y las **manos 3D pasan a ser las de serie**.

- `arcane_smoke` fallaba a ratos: colocaba al jugador dentro del cristal agrandado. Ahora se pone delante de su cara;
  igual en la herramienta `hands_shots`.
- **Cómo se probó:** las 35 pruebas de `tests/smoke` con todo junto; sólo falla `grimoire_click_smoke` (3
  comprobaciones, las mismas que ya fallaban en `main`). Vistas en partida las manos, la carga y el cristal, por CPU.
- **Pendiente:** medir el rendimiento con una tarjeta gráfica real y en la Steam Deck.

## 2026-12-22 · Manos del mago en 3D, animadas en Blender

**Qué cambia** (pedido del equipo: "hace nuevas animaciones más geniales y de mejor calidad, hace múltiples que se
vean cool y sin deformidades"). Son las manos de serie; las de siempre quedan en *Opciones → Vídeo → Manos*
(CLÁSICAS / ANIMADAS) y se cambian al momento.

- **Mano 3D de verdad**, que ya no copia el sprite: malla anatómica con huesos, antebrazo, manga ancha con ribete
  dorado, brazalete con gemas y anillo. Las poses tienen topes de articulación, así que ningún dedo ni la muñeca
  se dobla de más. Se dibuja en vivo en su propio visor, encima del valle, y la iluminan la llama y la noche.
- **15 animaciones a 30 cuadros**: tres lanzamientos que se turnan (empujar, apuntar y barrer), soltar el combinado,
  chasquido al cambiar de elemento, atrapar en el puño, puño de poder al subir de nivel, juntar las manos, levantar,
  bajar y sostener, más tres gestos al estar quieto (oleada de dedos, girar la muñeca y mostrar la llama).
- **Sellos arcanos** en la piel que se encienden de la muñeca a las yemas con la carga. El rango cambia manga,
  ribete, gema y runas.
- **Efectos al cargar un hechizo** (pedido: "que mientras cargas un hechizo vayan saliendo más efectos en tus
  manos"), del color del hechizo y por capas que se suman: chispas en las yemas, hilos de energía hacia el orbe, un
  aro de runas en la muñeca, llamas en los dedos, un segundo aro que gira al revés y rayos entre dedos. Cada etapa
  completada suelta un anillo y chispas. Con una mano sola, chispas mientras recarga.
- Las manos van más separadas, en reposo y al cargar.
- Código: `HandChargeFx` dibuja los efectos en una sola malla por mano, `HandsView3D` dibuja las manos y `HandAnimator` elige la animación. Modelo en `tools/blender/` y
  `art_source/blender/wizard_hand.blend`. La malla base de la mano es de WebXR Input Profiles (MIT, `CREDITS.md`).
- Opciones: las filas van 1 px más juntas para que quepa la nueva.
- Prueba: `tests/smoke/hand_animator_smoke.gd`. Capturas: `tests/tools/hands_lab.gd` (sólo las manos) y
  `hands_shots.gd` (en partida).
- Pendiente: medir el coste en la Steam Deck.

Clásicas / nuevas: [comparación](docs/capturas/manos_blender_comparacion.png).

## 2026-12-22 · Cristal más grande que se rompe de verdad hasta el Núcleo y poder repartido por toda la partida

**Qué cambia** (pedido del equipo: "solo la 1 y hay que agrandar más el cristal, que tenga más sentido romperlo porque
hay un momento en que llegas a los requeridos y lo que queda del cristal desaparece y llegan al núcleo")

- **Cristal un 25 % más grande en todo**: ~210 m de alto (antes ~168 m) y casi el doble de volumen. La rejilla y los
  trozos de malla son los mismos (celda de 1,25 m), así que cuesta igual. Casucha, Pilón, Santuario, Espejo, Mesa,
  Vitrina y Jaula se corren 16 m a la vez; el relieve, el bosque y las nubes de la punta se apartan a escala. La
  levitación sube un 25 % más deprisa. Las partidas guardadas cargan su cristal a escala.
- **Al Núcleo se llega rompiendo el cristal.** Causa de lo de antes: el cráter de un golpe tiene un tope de tamaño, pero
  el contador restaba el daño entero; al 99 % aún quedaba mucho cristal y se borraba de golpe. Ahora lo contado y no
  arrancado queda apuntado (`CrystalAftershocks`) y se paga con derrumbes de verdad: junto al último golpe y,
  si es enorme, de arriba abajo. El momento del Núcleo espera a que terminen. Las geodas que se quedan sin cristal
  alrededor estallan y sueltan sus fragmentos. Una partida guardada con esa diferencia se pone al día al primer golpe.
- **Poder repartido.** Los niveles 6 a 10 pegan un 28-43 % más cada uno (antes un 5-9 %) y la carga completa premia
  cada vez más desde el 6. El salto enorme del final se reparte en dos: la **Ascensión** (nivel 11) se abre con el 22 %
  del cristal destruido y la **Apoteosis** (12) con el 55 % (antes, las dos al 80 %). Costes nuevos en las ocho Potencias.
  Con todo al máximo, el cristal entero sigue pidiendo 4 combinados cargados.

| Simulador (jugador normal) | Antes | Ahora |
|---|---|---|
| Primera Ascensión | min 115 de 118 | min 59 de 74 |
| Primera Apoteosis | no llegaba | min 67 |
| Cristal que queda al minuto 60 | 84 % | 71 % |
| Hueco máximo entre compras, 1.ª hora | 79 s | 109 s |

La partida es más corta (74 min frente a 118; el jugador eficiente, 52 frente a 89), porque la potencia llega antes.

Capturas: [el contador y el cristal, antes y ahora](docs/capturas/cristal_se_rompe_antes_ahora.png) (mismos golpes en
las dos versiones) y [desde la casucha y desde arriba](docs/capturas/cristal_210m_claro.png).

**Cómo se probó:** `tests/smoke/crystal_ledger_smoke.gd` (nuevo): golpes de 40 a 250.000 de daño por todo el cristal; lo
que queda no se separa ni un 1 % del contador y, cuando el Núcleo se abre, queda menos de un 0,1 % de cristal. Resto de la
batería de `tests/smoke` y `tools/balance_sim.py`. `ending_smoke` fallaba en `main` por mirar un punto que cae dentro del
Núcleo desde que creció: corregido. `grimoire_click_smoke` sigue fallando igual que en `main` (3 comprobaciones).
Salir del juego justo cuando se abre el Núcleo ya no lo cierra con un error.

## 2026-12-22 · Bichos y buhitos modelados en Blender

**Qué cambia** (pedido del equipo: "usa blender para hacer lo más feo del juego, como criaturas, etc."). Los cinco
bichos del valle y los dos familiares eran prismas y cajas hechos por código y desentonaban con el estilo Pintado.
Ahora son modelos de Blender:

- **Gelatín** se derrite en una falda de gotas y le tiembla el rizo; **Dientón** es una zanahoria con surcos, brazos
  de raíz y hojas de verdad; **Pelusín** tiene el pelo peinado y orejas; **Babosín** es una babosa con falda ondulada
  y lunares en relieve; el **Cíclope** tiene ceja, cuernos con anillos, garras, cola y colmillos.
- **Caras**: párpados que parpadean y siguen a la pupila (antes el ojo se aplastaba), iris de color por especie, y
  bocas que se abren de verdad (forma «Open») en bostezos, gestos y sustos.
- **Lo blando se queda atrás** al correr y saltar (hojas, pelo, rizo) y rebota al parar.
- **Buhitos** con plumas en capas, disco facial, garras y alas de tres filas; el recolector lleva alforja y el
  hechicero, sombrero de mago. En estilo Pintado aletean sin saltar de pose en pose.
- **Al reventar**: ojos con su iris, y baba, dientes, huesos y esqueleto nuevos.
- `critters/critter_toon.gdshader` sigue ahora el estilo gráfico (degradado en PINTADO, bandas en PIXEL).
- El comportamiento, las recompensas y las zonas de golpe no cambian.

**Cómo se rehacen**: `pip install bpy` y `python tools/blender/critters.py` / `owls.py` (`--preview CARPETA` los
dibuja sin abrir el juego; `--blend CARPETA` guarda el `.blend`). Capturas: `tests/tools/creature_shots.gd`.

**Rendimiento** (`world_bench`, vistas claro y bosque): tiempo de frame igual dentro del ruido; triángulos 244 k -> 244 k
y 81 k -> 86 k, con LOD automático. Falta medirlo en una Steam Deck.

[Bichos antes / ahora](docs/capturas/bichos_antes_ahora.png) ·
[en movimiento](docs/capturas/bichos_en_movimiento.gif) ·
[buhitos antes / ahora](docs/capturas/buhitos_antes_ahora.png)

**Problemas conocidos**: `ending_smoke` ya fallaba en `main` antes de este cambio.

## 2026-12-13 · Estilo gráfico "Pintado" (3D pintado, inspirado en SCRAPSCRAP)

**Qué cambia** (pedido del equipo: "quiero un estilo gráfico como el de SCRAPSCRAP", manteniendo sus colores e
iluminación). Se toma el aire general de ese juego, sin copiar nada suyo: 3D estilizado con luz suave, materiales
con manchas de pintura y aristas gastadas. **La paleta, el cielo, la niebla y la luz son los de siempre**
(azulada); sólo cambia cómo se pintan las superficies. Es el estilo de serie; el pixel art de antes sigue en
*Opciones → Vídeo → Estilo gráfico* (PINTADO / PIXEL).

- **Parámetro global `art_style`** (`Settings.art_style`, `fx/art_style/art_style.gdshaderinc`): los shaders del
  mundo mezclan los dos caminos. En pintado:
  - `fx/toon.gdshader`, `world/hut_toon.gdshader` y `world/terrain.gdshader`: sombreado en degradado (sin bandas),
    sin rejilla de texeles ni trama, manchas más claras y más oscuras del mismo color, algo de suciedad en lo que
    mira abajo (ruido en espacio de mundo, estable al moverse) y un brillo mate de pintura en los objetos.
  - `fx/outline.gdshader`: el contorno oscuro casi desaparece y las aristas se ven **gastadas** (el mismo color
    más claro, desigual a lo largo del borde y anclado al mundo).
  - `world/sky.gdshader`: los mismos colores en degradado continuo, sol con halo blando y nubes que se funden.
  - `crystal/crystal.gdshader`: la rampa de cada capa en degradado y reflejo del sol con sus propios colores.
- Capturas: `tests/tools/palette_shots.gd` acepta `--style=pixel|pintado`.
- Las manos, la interfaz y los hechizos HD no cambian.

Antes / ahora: [claro](docs/capturas/estilo_pintado_claro.png),
[bosque](docs/capturas/estilo_pintado_bosque.png), [valle](docs/capturas/estilo_pintado_valle.png),
[cristal](docs/capturas/estilo_pintado_cristal.png).

## 2026-12-13 · Fuera la sombra circular que seguía al mago

**Qué cambia** (pedido del equipo: "hay una sombra rara circular que sigue a mi personaje")

- **Causa:** no era una sombra. El brillo de borde ("rim") de `world/terrain.gdshader` se enciende cuando una
  cara se mira de canto (`1 - N·V > 0,72`). En el suelo llano eso pasa a partir de unos 5,5 m de los ojos del mago,
  así que todo el suelo lejano se aclaraba de golpe y el de alrededor de los pies quedaba como un disco oscuro que
  se movía contigo.
- **Arreglo:** en las caras que miran arriba (suelo, caminos) el rim entra en degradado largo (`smoothstep(0.55, 1.0, r)`)
  en vez de con corte; en siluetas (troncos, rocas, laderas) sigue igual. El suelo lejano conserva casi el mismo
  tono y ya no hay borde. Descartadas: sombras del sol, niebla volumétrica y la calma del suelo.
- Captura: `docs/capturas/sombra_circular_antes_ahora.png` (izquierda antes, derecha ahora).

## 2026-12-11 · Círculos de carga delante de las manos al nivel de los del cielo

**Qué cambia** (pedido del equipo: "mejoraste mucho los círculos desde arriba; ahora los de enfrente quedaron mal
en comparación")

- **Aros que cabecean como un giroscopio** (`MagicCircles._tilted`): el primero sigue de frente; los de fuera se
  inclinan hasta ~11° hacia un lado que gira (cada uno a su ritmo y en sentidos alternos), así que se leen en
  perspectiva y no como una diana plana.
- **Sellos satélite** (de 2 a 5, según los aros) que orbitan el túnel por fuera del último aro, inclinados hacia
  fuera; salen a mitad de la carga y a la potencia completa giran el doble.
- **Gran sello al fondo**, 3 m detrás del último aro: una banda de runas hueca (no tapa la mirilla) que gira
  despacio y aparece con la carga.
- Todo queda detrás de las manos (`HandsMask`) y se lanza y cancela con los aros. Para los tests,
  `MagicCircles.visible_rings()` cuenta sólo los aros.

GIF: [circulos_frente.gif](docs/capturas/circulos_frente.gif) (Bola de Fuego cargando en la Apoteosis).

**Cómo se probó**: `charge_stages`, `spell_levels`, `combos` y `staff` en verde (`ending_smoke` ya fallaba en
`main`), `gdlint` limpio en lo tocado y render con `--write-movie`.

## 2026-12-11 · Fotogramas de impacto con más potencia, nivel 12 (Apoteosis) y círculos del cielo épicos

**Qué cambia** (pedido del equipo: "los impact frames aún les falta más potencia" y "a los hechizos de nivel
máximo añádeles un nivel más, aún más espectacular, con un nombre épico")

- **Fotogramas de impacto más fuertes** (`fx/hd/spell_cinema.gd` y `.gdshader`): la tinta ya no es un fotograma
  fino sino una ráfaga de anime: destello al rojo blanco del color del hechizo, tinta sobre papel e invertido
  (55 ms cada uno), con **sombras macizas**, contornos más gruesos, **líneas de velocidad** que apuntan al golpe y el
  círculo de runas que crece y cambia en cada fotograma. Además, **zoom de golpe** hacia el impacto, temblor de
  la imagen, **aberración cromática** en la onda de choque (más fuerte y más ancha), tirón de cámara y un
  **congelado** que crece con la carga (0,06 a 0,14 s, `ImpactStyle.combo_stop_sec`).
- **El aviso de capa nueva ya no tapa el golpe**: su fotograma corto de tinta bloqueaba el del hechizo que lo
  provocaba (un combinado que cruzaba de capa se quedaba con un solo fotograma fino); ahora la ráfaga entera
  lo pisa.
- **Golpes de una mano**: ya llevan su nivel en `SpellHit.level` (antes siempre 1), así que su onda crece con el
  nivel y el fotograma corto de los resonantes a nivel 6+ por fin sale.
- **Nivel 12, Apoteosis** en las ocho Potencias que tenían Ascensión (Chispa, Escarcha, Rayo, Tierra, Arcano,
  Viento, Bola de Fuego y Choque Térmico). Se abre a la vez que la Ascensión (cristal al 80 %) y cuesta 250 k de
  maná (150 k las de Bola de Fuego y Choque Térmico). Cada elemento tiene su nombre: *Sol de la Apoteosis*,
  *Invierno eterno*, *Trueno de los dioses*, *Corazón del mundo*, *Arcano absoluto* y *Aliento divino*.
  - Daño x3 sobre el 11 (`ElementDef.apotheosis_damage_mult`), 6 etapas de carga y 6 círculos (antes, 5 como
    máximo), premio de la carga completa x14, un eco más en el Arcano, cuatro círculos de toque por disparo.
  - Se ve: las llamas de las manos y los proyectiles brillan blanco de sol, más grandes; **la carga apaga casi
    todo el valle y sus rayos son de arco iris**; el golpe da **seis fotogramas de tinta** (destello, papel,
    invertido, uno del color del hechizo, invertido y papel), rayos prismáticos que duran casi el doble y un
    congelado de 0,22 s.
  - En el Grimorio, el último pip de nivel es dorado y la ficha avisa "APOTEOSIS: CON EL CRISTAL AL 80 %".
  - Depuración: el menú (Alt+F1) llega al 12 y `--spell-level=12` en el modo demo.

- **Los círculos mágicos quedan detrás de las manos** (`fx/hands_mask/hands_mask.gd`): las manos son sprites del
  valle y la magia HD va encima, así que los círculos de carga grandes (6 en la Apoteosis) cruzaban los dedos.
  Una SubViewport pequeña copia la silueta de las manos cada fotograma al parámetro global `hands_mask` y
  `hd_magic_circle.gdshader` se recorta ahí. Las llamas de las palmas y los rayos de la toma de cine siguen
  delante. [Captura](docs/capturas/circulos_detras_manos.png).
- **Círculos del cielo más espectaculares** (`MagicCircles.charging_sky`, Meteoro, Trueno y lluvias): un gran
  sello por encima del portal que gira despacio, de 3 a 6 sellos satélite que orbitan por fuera del portal
  (inclinados hacia fuera, a dos alturas y en sentidos contrarios, el doble de rápido a la potencia completa) y
  los aros de en medio que ondulan como si respiraran. [GIF](docs/capturas/circulos_cielo.gif).

GIF de la Apoteosis: [apoteosis.gif](docs/capturas/apoteosis.gif). Antes/ahora del fotograma de impacto
(Bola de Fuego cargada a nivel 11): [impacto_antes_ahora.png](docs/capturas/impacto_antes_ahora.png).

**Accesibilidad**: con "reducir destellos" no hay ráfaga de tinta (como antes) y los rayos prismáticos y la
aberración bajan; el zoom y el temblor escalan con la sacudida de cámara de Opciones.

**Balance** (`tools/balance_sim.py`, ya conoce el nivel 12): el informe sale idéntico al de antes (88:56 el
jugador eficiente, 118:04 el normal). La Apoteosis es un capricho de final de partida, no cambia el ritmo.

**Cómo se probó**: tests de humo en verde (`spell_cinema`, `progression`, `charge_stages`, `spell_levels`,
`arcane`, `localization`, `debug_menu`, `combos`, `runes`, `fireball_flight`, `critters`, `world_fx`,
`milestones`, `combine_input`, `loop`, `hit_stop`, `meteor`, `staff`), `gdlint` y `gdformat` sin problemas
nuevos, y render fotograma a fotograma (`--write-movie`) de la Bola de Fuego cargada a nivel 11 y 12.

**Problemas conocidos**: `grimoire_click_smoke` y `ending_smoke` ya fallaban en `main` antes de este cambio.

## 2026-12-11 · Valle nítido de lejos (sin mareo), menos dientes de sierra y fuera las cáusticas

**Qué cambia** (pedido del equipo: "de lejos se ve tan pixelado que me llego a marear", "los bordes de sierra
siguen en algunos objetos", "el reflejo del cristal sácalo del suelo, se ve feo")

- **Detalle del valle** (Opciones > Vídeo, `Settings.world_detail`): el mundo 3D se dibuja a **1280x720 (NÍTIDO,
  de serie)**, 1920x1080 (ULTRA) o 640x360 (PIXEL, lo de antes). Siempre múltiplos enteros de 640x360: las manos
  (2D dentro del valle) siguen a píxel entero y la interfaz sigue a 640x360. De lejos, un árbol o una arista ya no
  son 2-3 píxeles gordos que saltan al moverse. `size_2d_override` mantiene en 640x360 todo lo que proyecta a
  pantalla (HUD, marcadores, cine), así que no cambia ningún cálculo. `--detail=0|1|2` para capturas.
- **Escalado "sharp bilinear"** (`fx/pixel_snap/sharp_sample.gdshaderinc`, en `world_view.gdshader` y en la
  distorsión): cada píxel del valle sale sólido y sólo el borde entre dos (un píxel de pantalla) se mezcla. Con
  nearest y una ventana que no es múltiplo exacto (1366x768, 1600x900, 1440p con NÍTIDO...) unos píxeles medían 2 y
  otros 3 y esa irregularidad corría por la imagen al girar: era lo que más mareaba.
- **Dientes de sierra**: con el doble de resolución los escalones de las siluetas (rocas, cristal, tejados) miden la
  mitad y ya no son desiguales. Se probó MSAA 2x en el valle y se descartó: borraba el contorno oscuro del pixel art.
- **Fuera las cáusticas** del suelo al pie del cristal (`terrain.gdshader`, parámetro global `crystal_caustics`
  quitado): se veían como manchas de líneas feas. Menos ALU en el suelo.
- `WorldDepthCopy` (profundidad del valle para la magia) rehace su textura si cambia la resolución del valle.
- `graphics_shots.gd`: la vista `causticas` pasa a llamarse `pie_del_cristal`.

Captura: [valle antes | ahora y pie del cristal](docs/capturas/valle_nitido_antes_ahora.png).

**Coste** (`world_bench.gd`, 1280x720, lavapipe en CPU: para comparar): GPU media 239,7 ms en PIXEL → 334,6 ms en
NÍTIDO (+40 %; las sombras y la capa de magia no cambian). Draw calls y triángulos iguales. En la Deck, si hiciera
falta, PIXEL vuelve a lo de antes.

**Pruebas**: 31 de 33 smoke pasan; `ending_smoke` ("no queda cristal fuera del Núcleo") y `grimoire_click_smoke`
fallan igual en `main` antes de este cambio.

## 2026-12-11 · Gráficos más pro: cámara estable, cristal de verdad, magia tapada por el valle y niebla con rayos de sol

**Qué cambia** (pedido del equipo: propuestas 5, 6, 7 y 8 "bien optimizadas")

- **Cámara pixel-perfect estable** (`fx/pixel_snap/`): el valle se dibuja con `PixelSnapCamera`, que copia la
  cámara del jugador con el giro redondeado a un píxel exacto; lo que sobra se compensa desplazando la imagen ya
  escalada (`world_view.gdshader`). Al mirar alrededor el valle no "hierve": en un giro lento, los píxeles que
  cambian aparte del desplazamiento bajan de ~6,3 % a ~4,5 % por fotograma (mediana). Apuntar, manos, HUD y magia
  siguen usando la cámara suave. `--no-pixel-snap` lo quita.
- **Cristal que parece cristal** (`crystal/crystal.gdshader`): capas internas (velos de fractura y motas) a 2, 5
  y 10 m sobre el rayo refractado, que se mueven entre sí con el paralaje; destellos de facetitas que reflejan el
  sol según dónde estés (titilan al moverte, se apagan de noche); y **cáusticas** en el suelo al pie del cristal
  (`world/terrain.gdshader`, red de voronoi a manchas animada a 8 fps, más fuerte a la sombra). `--no-caustics`.
- **Hechizos con profundidad** (`fx/world_depth/`): la magia HD ya no atraviesa rocas, casas ni colinas. Un
  `CompositorEffect` copia la profundidad del valle (640x360) y un quad la escribe en la capa de magia antes que
  nada (tapa también las partículas con StandardMaterial3D); los 14 shaders HD y la roca del Meteoro se funden con
  borde suave al tocar una superficie (`world_soft_fade`). `--no-world-depth`.
- **Niebla volumétrica y rayos de sol** (`world/volumetric_haze.gd`): bruma al amanecer y al atardecer, con rayos
  por los bordes del cristal y los árboles, teñida por las luces de los hechizos. Opción en Vídeo: **Niebla y
  rayos de sol** Alta (64³ con filtro y bruma fina todo el día) / Baja (40³ sin filtro, sólo amanecer y atardecer;
  de serie en Steam Deck) / No. `--no-haze`.

Capturas: [magia tapada](docs/capturas/magia_tapada_por_el_valle.png), [borde suave y cáusticas](docs/capturas/magia_borde_suave_y_causticas.png),
[cristal](docs/capturas/cristal_profundidad_destellos.png), [atardecer](docs/capturas/niebla_rayos_atardecer.png),
[amanecer](docs/capturas/niebla_amanecer.png), [valle](docs/capturas/valle_antes_ahora.png),
[cámara estable](docs/capturas/camara_estable_antes_ahora.gif).

**Coste** (`tests/stress/world_bench.gd`, ahora con tiempo de GPU y `--time=` / `--fog=`; atardecer, cinco vistas,
lavapipe en CPU: vale para comparar, no como cifra de la Deck). Draw calls, objetos y triángulos iguales que antes.

| Configuración | GPU media | vs. antes |
|---|---|---|
| Antes (main) | 216,3 ms | |
| Todo apagado (`--no-*`) | 211,6 ms | -2 % |
| Ahora, niebla No (cámara + profundidad + cristal + cáusticas) | 215,6 ms | 0 % |
| Ahora, niebla Baja | 237,6 ms | +10 % |
| Ahora, niebla Alta | 254,4 ms | +18 % |

En lavapipe el ruido entre corridas es de ±5 %. Fuera del amanecer y del atardecer, en Baja, la niebla volumétrica
está apagada (coste cero). Falta medirlo en una Deck real.

**Cómo se probó**: Godot 4.7 con lavapipe a 1280x720; capturas con `tests/stress/graphics_shots.gd` y el giro con
`tests/stress/pan_frames.gd` (nuevos) en main y en esta rama. `settings_smoke` (guarda la calidad de niebla) y
`localization_smoke` en verde; sin errores de shader ni de RenderingDevice al arrancar.

**Pendiente / conocido**: andar hacia delante sigue teniendo el arrastre natural de la perspectiva (sólo el giro
se redondea). La niebla no tiene caída por altura (Godot la da sólo con FogVolume; se puede añadir si se quiere
bruma a ras de suelo).

## 2026-12-11 · Los golpes grandes suenan con espacio, deforman el aire y el valle reacciona

**Qué cambia** (pedido del equipo: ideas 1, 3 y 4 de "qué más podríamos hacer para que los hechizos sean aún
más espectaculares")

**Sonido con espacio** (`autoload/audio_director.gd`, `tools/sfx_space.py`):

- **El valle devuelve el golpe**: bus nuevo `Valley` (lo crea `AudioDirector`, manda al de efectos, así que el
  volumen de Opciones sigue mandando) con reverb de exterior grande y dos ecos que vuelven de las montañas, más
  apagados. Suenan por él los impactos de hechizo (`MotherCrystal`), el cuerpo del golpe (`HdImpact`) y el
  estruendo del Meteoro.
- **Cola subgrave** (`sfx_sub_tail_01..03`): bajo los golpes grandes queda un bombo que cae de tono y un
  retumbe que rueda unos segundos. Más fuerte cuanto más pesado el golpe (`AudioDirector.heaviness`: lo del
  cielo, el suelo y la Supernova pesan más; lo cargado, más).
- **La música "bombea"**: en un golpe grande la música y el ambiente bajan de golpe (4 a 13 dB) y vuelven
  despacio. Va por un amplificador en esos buses, no por su volumen, así que no toca Opciones.
- **Silencio antes del golpe**: lo que cae del cielo (Meteoro, Cañón Orbital, Glaciar) calla el valle en los
  últimos instantes y suena un soplo al revés (`sfx_inhale_01`) que se corta justo en el impacto.

**Distorsión del aire** (`fx/screen_distortion.gd` + `.gdshader`): material del `SubViewportContainer` del
valle, así que se deforma el mundo y no la magia ni las manos (el hechizo se ve nítido y es el aire de detrás
el que reacciona). A 640x360 con filtro nearest el aire tiembla a píxel entero.

- **Burbuja de choque** en cada golpe grande: una esfera que crece desde el punto (en metros, sigue al punto
  aunque gires), abomba la imagen por dentro y el frente refracta con un filo de color.
- **Calor**: el aire ondula sobre la Bola de Fuego (y todo lo que lleva Chispa) en vuelo, el fuego que arde
  en el cristal, las secuelas de fuego y el cráter del Meteoro mientras se enfría.
- **Vacío**: la Gravedad y la Supernova chupan el valle hacia su centro y lo retuercen, más cuanto más
  cerca están de cerrarse o estallar.
- Escala con "Sacudida de cámara" de Opciones (accesibilidad; a 0, nada). Sin nada activo se quita el material.

**El valle reacciona** (`fx/world_reactions.gd`, `fx/world_shock.gdshaderinc`):

- **Ondas en las plantas**: cada golpe grande suelta una onda que corre por el suelo a 38 m/s; la hierba y
  las flores se aplastan al pasar el frente y vuelven con un vaivén, y los árboles del linde se mecen. Va por
  parámetros globales de shader (`world_shock_0..3`, `world_shock_k`) y `toon`/`terrain` con `bend`: nada en
  CPU por planta. El suelo no se dobla (los árboles usan su propio material).
- **Marcas en el suelo** (`Decal`, pool de 20): los golpes cerca del suelo dejan quemadura con brasas que se
  enfrían (fuego), escarcha (hielo), grietas (roca), quemadura ramificada (rayo) o un círculo de runas que se
  apaga (arcano). Texturas pixel art hechas por código una vez; duran 26 s y se desvanecen; una marca nueva
  encima de otra la refresca. Filtro de decals a nearest (`project.godot`). Las paredes del cristal no se
  manchan (`normal_fade`).
- **Un combinado que cae en la hierba** (un Meteoro que no da en el cristal) ya no es sólo un "fizzle": no
  hace daño, pero deja onda, marca, burbuja de choque y el espacio del sonido (`WorldReactions.ground_hit`).
- `--no-world-fx` quita la distorsión y las reacciones del valle (capturas de antes/ahora).

Capturas: [Meteoro en la hierba: burbuja, marca con brasas y la hierba](docs/capturas/meteoro_valle_reacciona.gif),
[marca en el suelo antes / ahora](docs/capturas/marcas_suelo_antes_ahora.png), [la Gravedad chupa el valle](docs/capturas/gravedad_vacio.gif)
y [audio del Meteoro antes / ahora](docs/audio/meteoro_espacio_antes_ahora.ogg).

**Cómo se probó**: Godot 4.7.1 con lavapipe. Nueva `tests/smoke/world_fx_smoke.gd` (lo pequeño no hace nada; lo
grande deforma el aire, bombea la música, mueve la hierba y deja una marca que se refresca; todo vuelve a la
calma; silencio antes del golpe; sin sacudida no hay distorsión; el calor se pide por fotograma). En verde `boot`, `combos`, `meteor`, `arcane`, `staff`,
`fireball_flight`, `spell_cinema`, `loop`, `music_layers`, `settings`, `critters`, `progression`,
`combine_input`, `charge_stages`, `hit_stop`, `tutorial`, `spell_levels` y `localization`. `gdlint` limpio en lo tocado (`valley_details._free` ya fallaba
en `main`).

## 2026-12-11 · Dones del Renacer y Mesa de Runas compacta

**Qué cambia** (pedido del equipo: "las mejoras de renacer deben ser más interesantes, no solo números aburridos"
y "las mejoras de las runas rehazlas, no me gusta que ocupen toda la pantalla")

**Dones del Renacer** (`crystal/crystal_gifts.gd`, `data/legacy/*.tres`): el Altar se parte en **Dones**, que
cambian cómo se juega, y **Herencia**, lo que te llevas al empezar. Cada mejora lleva su icono.

- **Ojo del Cristal**: un punto débil de luz cian (halo con rayos y un iris que late) se abre en la cara del
  cristal que tienes delante. Darle hace x3 / x4 / x6 de daño y el golpe siempre resuena; estalla y se abre en
  otro sitio a los 2,5 s. Si nadie le da en 25 s, cambia de sitio solo.
- **Racha ardiente**: el daño sube con la racha, hasta +30 / +60 / +100 % a los 30 golpes seguidos. El contador
  de racha lo dice ("x24  FURIA +80 %"); si la dejas caer, se apaga.
- **Estrella fugaz**: cada 2:30 / 1:50 / 1:15 cae una estrella del cielo con estela al pie del cristal, del lado
  donde estás. Revienta y deja fragmentos dorados que valen los últimos 30 s de tu daño; una columna de luz
  dorada marca el sitio 35 s.
- **Hucha encantada**: cada minuto el maná guardado crece un 3 / 5 / 8 % (tope 4.000 de una vez). Gastar ya o
  aguantar para la mejora grande.
- **Buhito leal**: 1 o 2 familiares recolectores desde el primer minuto.
- Herencia: Bolsillo heredado, Telequinesis innata y Memoria del mago (como antes).
- Se quitan las de sólo números (Fuerza ancestral, Eco de Pureza, Chispa despierta, Bolsa del viajero, Paso
  ligero y Lágrima guardada; quedan en `data/legacy/retired/`). Al cargar una partida, sus Ecos se devuelven
  y el Altar lo avisa una vez.
- Números en `BalanceConfig` (grupo "Renacer"). Demo: `--legacy=eye:3,star:1`, `--eye[=s]`, `--star[=s]`.

**Mesa de Runas compacta** (`ui/runes/rune_screen.gd`): ya no tapa la pantalla. Es una losa de 224x256 que entra
por la derecha y deja ver el valle y la mesa de piedra. Arriba las ranuras (con lo que pide la siguiente), en
medio las cinco runas como piedrecitas con glifo, niveles y gema si están inscritas, y abajo la ficha de la
elegida (qué hace ahora, qué hará después) con MEJORAR e INSCRIBIR / BORRAR. Teclado: izquierda / derecha,
Espacio mejora, Enter inscribe; rueda del ratón para elegir; clic fuera de la losa la cierra.

Capturas: [runas antes / ahora](docs/capturas/runas_antes_ahora.png), [Altar antes / ahora](docs/capturas/altar_antes_ahora.png),
[Ojo del Cristal](docs/capturas/ojo_del_cristal.png), [Estrella fugaz](docs/capturas/estrella_fugaz.gif).

**Cómo se probó**: Godot 4.7.1 con lavapipe y capturas en español. Nueva `tests/smoke/gifts_smoke.gd` (el Ojo
multiplica sólo el golpe que le da, resuena, se cierra y se vuelve a abrir; la estrella cae; la Hucha paga) y
`legacy_smoke` al día (furia, hucha, Ecos devueltos). En verde `legacy`, `gifts`, `localization`, `runes`,
`boot`, `loop`, `debug_menu` y `progression`; `ending_smoke` falla igual que en `main`.

## 2026-12-11 · Manos con luz propia, cuadros al lanzar y puño al recoger

**Qué cambia** (pedido del equipo: otra cuenta de Sprite AI con 15 tokens para seguir con las manos)

- **La llama ilumina la mano**: normal maps de Sprite AI para las 7 poses (`player/hands/hand_l_poses_n.png`).
  `hand_rank.gdshader` calcula la luz de cada llama y del orbe combinado desde su sitio en la pantalla (las
  `PointLight2D` no alcanzan la `CanvasLayer` de las manos), en escalones como el sombreado del pixel art. La palma
  que sujeta la llama se enciende por dentro y los dedos en C se iluminan por el lado del orbe. El tinte cálido plano
  de antes baja para no quemarlas en blanco. Cada mano lleva su material (`HandRankStyle.set_param`).
- **Lanzar en dos tiempos**: empuja con los dedos abiertos (`CAST`) y los relaja (`CAST_FOLLOW`) en 0,24 s.
- **Dedos en punta reuniendo poder** (`CAST_WIND`) al cambiar de elemento y al subir de nivel la llama.
- **Puño al recoger un fragmento** (`GRAB`): se cierra una mano, alternando.
- Gestos breves con `WizardHands._act` (tipo, duración) por encima de la pose de estado.
- Captura: [antes / ahora](docs/capturas/manos_luz_poses_antes_ahora.png).

**Pruebas**: `combine_input_smoke`, `loop_smoke`, `progression_smoke` y `boot_smoke` en verde; `gdlint` limpio y
`gd_warnings.py` sin avisos en `hands.gd` y `hand_rank_style.gd`.

## 2026-12-11 · Manos con poses: sujetan la llama, acunan el hechizo y empujan al lanzar

**Qué cambia** (pedido del equipo: "usa las 15 generaciones para mejorar las manos")

- **Cuatro poses nuevas de Sprite AI** (cuenta 4, `docs/sprite_ai.md`) sacadas de la mano actual con `restyle` en
  modo pose, así que conservan manga, brazalete y paleta: relajada, palma vuelta hacia la llama, mano en C
  rodeando el hechizo (al juntarlas las palmas se miran, no miran a la cámara) y empujando con los dedos abiertos. Tira nueva `player/hands/hand_l_poses.png`.
- **`WizardHands` elige la pose por estado** (`_pick_pose`): recargando, relajada; con la llama (carga >= 20 %),
  palma arriba; al juntar las manos, acunan el orbe; al lanzar (y al soltar el combinado o echar a la tolva), 0,16 s
  empujando. Adiós a la mano plana con los dedos arriba que parecía "manos arriba".
- La llama se posa sobre la palma de cada pose (`FLAME_IN_POSE`) y la sigue al cambiar. El orbe combinado baja entre las
  manos, que lo rodean de lado.
- La tira vieja pasa a `art_source/sprite_ai/hands_v3/`.
- Capturas: [antes / ahora](docs/capturas/manos_poses_antes_ahora.png) y [mirando a la llama](docs/capturas/manos_mirando_llama_antes_ahora.png).

**Pruebas**: `combine_input_smoke` y `progression_smoke` en verde.

## 2026-12-11 · Manos con peso: inercia al mirar y balanceo a contratiempo

**Qué cambia** (pedido del equipo: "mejorar las manos")

- **Inercia al mirar** (`WizardHands._update_sway`): al girar la cámara las manos se quedan atrás y vuelven con un
  muelle (hasta 18 px en horizontal y 12 en vertical a 640x360, siempre a píxel entero). El retroceso del lanzamiento
  también las empuja hacia abajo. Un giro brusco (teletransporte, cámara de cine) no las mueve.
- **Cada mano respira a su ritmo** y al andar se balancean a contratiempo, como los brazos: antes eran un reflejo
  exacto y se notaba el espejo.
- **En el aire flotan un poco hacia arriba** (`airborne`, lo pone el jugador) y al aterrizar dan el tirón de siempre.
- La llama baja 6 px, más pegada a la punta de los dedos.
- Demo: `--look-around` gira la vista a un lado y a otro para grabar la inercia.
- Captura: [antes / ahora](docs/capturas/manos_inercia_antes_ahora.gif).
- Siguiente paso (con tokens de Sprite AI, plan en `docs/sprite_ai.md`, cuenta 4): poses nuevas de la mano. La pose
  actual, palma plana hacia la cámara y dedos arriba, se lee como "manos arriba" y no sujeta la llama.

**Pruebas**: `combine_input_smoke` y `progression_smoke` en verde; `gdlint` limpio.

## 2026-12-05 · Cristal Madre más grande y fragmentos que dicen lo que valen

**Qué cambia** (pedido del equipo: "los cristales grandes valen lo mismo que los pequeños o es mi idea" y "haz el
cristal más grande moviendo todo lo necesario")

- **Lo que vale cada fragmento, a la vista.** Ya valían distinto (astilla 1, fragmento 5, grande 25, bloque 100,
  roca 500 de maná), pero al recogerlos todos decían "+1" y en la bolsa cada uno era una casilla. Ahora:
  - El número al recoger es el maná que vale ("FRAGMENTO GRANDE +25"); si llegan varios, suma ("4 FRAGMENTOS
    +60"). Desde 25 sale dorado y con letra grande; lo pequeño, cian.
  - El aviso de apuntar dice su valor ("[F] RECOGER FRAGMENTO GRANDE +25").
  - La bolsa dice cuánto vale lo que llevas ("BOLSA 5 / 15 · VALE 140"), con la Pureza y el rendimiento del
    cristal ya aplicados. El reparto del maná no cambia.
- **Cristal Madre otro 25 % más grande en todo** (`tools/crystal_volume.py`, `S` 2,65625): ~168 m de alto y ~120 m
  de base. La celda pasa de 0,8 a 1,0 m, así que la rejilla, los trozos de malla y el archivo son del mismo tamaño
  que antes (es una copia a escala, igual de cara). Capas, Núcleo y geodas crecen igual; la esencia por golpe no
  cambia (manda el daño; los cráteres se ven mayores).
- **Todo lo de alrededor, 15 m hacia el sur** (`WorldLayout`): casucha, inicio, Pilón, Santuario, Espejo, Mesa de
  Runas, Vitrina y Jaula, a la vez. Quedan igual entre sí y a la misma distancia de la cara del cristal que tienen
  delante (medido en el volumen: el Pilón a 9,9 m libres, antes 9,6). Huella del cristal 50 → 62,5 m (la usan el
  claro, los cristales que asoman del suelo, los bichos, el tutorial y las tormentas de rayos).
- Rocas, setas y tocones del borde del claro se colocan desde la huella del cristal (antes, a 24-46 m, caían
  dentro). Nubes de la punta a la altura nueva. Levitación de 4 a 5 m/s, para subir en proporción.
- Capturas: [antes / ahora](docs/capturas/cristal_grande_antes_ahora.png), [desde la puerta](docs/capturas/cristal_grande_puerta.png).

**Pruebas**: `crystal_volume_smoke`, `movement_smoke` y `critters_smoke` usan las posiciones nuevas. Toda la batería
en verde salvo `grimoire_click_smoke` y `ending_smoke`, que fallan igual en `main`.

## 2026-12-05 · Modo Renacer con mejoras permanentes y Sellos del Núcleo

**Qué hay nuevo** (pedido del equipo: "falta un modo renacer con mejoras permanentes para la siguiente partida" y
"la parte de pegarle al núcleo es aburrida")

**Renacer** (`core/legacy.gd`, `ui/rebirth_altar.gd`, `data/legacy/*.tres`):

- Al renacer la partida se cobra en **Ecos del Cristal**: hasta 10 por lo destruido (proporcional), 12 por
  terminarla y hasta 6 por terminarla deprisa (uno por cada 12 min por debajo de 150). Números en
  `BalanceConfig` (grupo "Renacer").
- **Altar del Renacer**: se abre con RENACER en la pantalla final (antes NUEVA PARTIDA) o desde la pausa en
  cualquier momento. Enseña lo ganado y deja gastar los Ecos en 9 mejoras permanentes; nada cuenta hasta pulsar
  RENACER (VOLVER lo deja todo como estaba). Al renacer, destello y otra partida con el cristal entero.
- Mejoras (`LegacyPerk`): Fuerza ancestral (daño), Eco de Pureza (maná), Bolsillo heredado (maná inicial), Chispa
  despierta (+Potencia), Bolsa del viajero, Telequinesis innata, Paso ligero (velocidad), Lágrima guardada
  (Lágrimas iniciales) y Memoria del mago (el Libro recuerda las combinaciones). Al renacer no hay tutorial; la
  casucha sí, para volver a ver el cristal.
- Se guarda en `save.json` (clave `legacy`) y `GameState.reset()` no lo toca. Una partida terminada que se
  borra con NUEVA PARTIDA también se cobra.

**Sellos del Núcleo** (`ending/core_seals.gd`): con el Núcleo expuesto, cinco sellos de los cinco elementos giran
a su alrededor en órbitas inclinadas. Cada uno aguanta 3 golpes (nota que sube, destello, chispas); al romperse
estalla, el Núcleo se estremece y suelta una Lágrima si faltan para la Gran Convergencia (si no, fragmentos
grandes). Cuantos menos quedan, más rápido giran; rotos los cinco, tormenta de rayos y vuelven a los 20 s. El
aviso pasa a "ROMPE LOS SELLOS DEL NÚCLEO". Antes los golpes sólo rebotaban.

Pruebas: `tests/smoke/legacy_smoke.gd` (nueva) y los sellos en `ending_smoke.gd`. Demo: `--altar`.

![Altar del Renacer](docs/capturas/altar_del_renacer.png)
![Sellos del Núcleo](docs/capturas/nucleo_sellos.png)

## 2026-12-05 · Círculos del cielo épicos, Cañón Orbital y fotogramas de impacto

**Qué hay nuevo** (pedido del equipo: "los círculos mágicos que van de arriba hacia abajo también hacelos más épicos
y vistosos", "alguno de los hechizos combinados más aburridos por el cañón orbital", "impact frames en todo lo que lo
requiera")

- **Círculos del cielo** (`MagicCircles`): el de arriba es un sello "portal" grande, los del medio aros huecos que se
  abren hacia él, y una columna de luz (`fx/hd/hd_pillar.gdshader`) une el blanco con el portal mientras se carga;
  al soltar destella, se estrecha y se apaga. Con "reducir destellos" baja como el resto.
- **Cañón Orbital** (arcano + rayo) sustituye al Eco del Trueno, que sólo repetía el Juicio del Trueno: tres sellos
  apilados en el cielo, un láser fino de puntería y luego un haz de luz cian que cae sobre el blanco con sacudida y
  fotograma a tinta (`fx/hd/orbital_beam.gd`, `SpellRecipe.orbital`). Mismo par de manos, así que no cambia el
  grimorio ni los descubrimientos guardados más allá del nombre.
- **Fotogramas de impacto** (`SpellCinema`): el cañón siempre que salga con potencia; meteoros, terremotos y novas
  desde carga media; el resto, cargados como antes. Nuevos: al romper una geoda (dorado), al pasar de capa del
  cristal y uno corto en los golpes resonantes de una mano a nivel 6 o más (como mucho cada 2,5 s).

![Círculos del cielo antes y ahora](docs/capturas/cielo_antes_ahora.jpg)
![Cañón Orbital](docs/capturas/canon_orbital.jpg)

**Cómo se probó**: Godot 4.7.1 con lavapipe, Meteoro y Cañón Orbital a nivel 11. En verde `combos`, `arcane`,
`localization`, `spell_levels`, `progression`, `meteor`, `spell_cinema`, `staff`, `boot`, `hit_stop` y
`charge_stages` (ahora no cuenta la columna de luz como círculo). `grimoire_click` ya fallaba igual en `main` sin
estos cambios.

## 2026-12-05 · Círculos de carga limpios y sin carteles en el centro

**Qué cambia** (pedido del equipo: "esos círculos mágicos hacia adelante quedan feos… esos anuncios que salen en el
medio a cada rato son molestos, deja sólo los nombres de los hechizos")

- **Círculos de carga** (`hd_magic_circle.gdshader`, uniforme `thin`; `MagicCircles.FP_SIZE`): el primero es el sello
  completo con trazo más fino; los de fuera pasan de bandas de runas amontonadas a aros de órbita finos (una línea,
  marcas y cuatro rombos), cada uno un 22 % más grande en pantalla que el anterior (antes un 10 %). Se lee un sello
  limpio con sus órbitas, como en el vídeo de referencia. En los del cielo, igual a partir del tercero.
- **Carteles del centro**: fuera "¡GOLPE RESONANTE!", "¡CONGELADO!/¡QUEBRADIZO!" y "¡RACHA xN!" (el número flotante
  y el contador de racha ya lo dicen). En el centro sólo sale el nombre del combinado al juntar las manos, pequeño y
  breve. Los avisos (`Events.hint`) pasan a una línea pequeña abajo, sin el salto de tamaño. Menos frecuentes: las
  bromas de los bichos (cada 90 s como poco), los combos de bichos (desde 3 y cada 30 s) y sin "¡EL CRISTAL SE
  RESQUEBRAJA!" (ya lo dicen la grieta, la sacudida y la pausa).

![Círculos antes y ahora](docs/capturas/circulos_limpios_antes_ahora.png)

**Cómo se probó**: Godot 4.7.1 con lavapipe, Bola de Fuego y Meteoro a nivel 11. En verde `localization`, `critters`,
`spell_levels`, `charge_stages`, `tutorial`, `loop`, `combos` y `staff`.

## 2026-12-04 · Toma de cine de los combinados: rayos de luz, mundo que se oscurece y fotograma de tinta

**Qué hay nuevo** (pedido del equipo con un vídeo de referencia de otro juego de magos: "quiero que se vean así de
bien los hechizos")

Del vídeo se tomaron las técnicas, no sus recursos: el hechizo que se carga es el sol de la escena (el mundo se
apaga y salen rayos de luz), y el golpe tiene un fotograma de impacto a tinta con un círculo de runas antes del
estallido. Todo en una pasada a pantalla completa nueva, `SpellCinema` (`fx/hd/spell_cinema.gd` y
`spell_cinema.gdshader`), encima del valle, la magia y las manos y debajo del HUD. Vale para todos los combinados
sin tocar sus `.tres`:

- **Foco de carga**: mientras cargas, el valle se oscurece y pierde color hacia los bordes (lo que brilla no) y del
  orbe entre las manos salen rayos de luz del color del hechizo que crecen con cada etapa; al completar la carga dan
  un pulso. Al soltar, el mundo vuelve en ~0,15 s.
- **Impacto**: rayos de luz que estallan desde el punto del golpe y giran, onda de choque que deforma la imagen y
  tinte del color del hechizo que se apaga en ~0,9 s. Escalan con lo cargado (`SpellHit.fx_scale`).
- **Fotograma de tinta** (sólo si sale cargado, `fx_scale` ≥ 1,32): dos fotogramas de ~45 ms, papel claro con
  contornos y sombras a tinta y un círculo de runas centrado en el golpe, el segundo invertido, como los golpes de
  anime. Como mucho uno cada 1,2 s (lluvias y haces dan varios golpes).
- **Accesibilidad**: con "reducir destellos" no hay fotograma de tinta y rayos y tinte bajan con
  `HdFx.flash_scale`. Va en tiempo real: el hit-stop no lo congela.
- **Rendimiento**: sin nada activo la capa se esconde (cero coste); activa es un rectángulo con 1-5 lecturas de la
  pantalla por píxel.
- Para capturas de antes/ahora: `--no-cinema` la quita.

![Meteoro antes y ahora](docs/capturas/cine_meteoro_antes_ahora.png)

![Meteoro cargado a nivel 11, antes | ahora](docs/capturas/cine_meteoro.gif)

**Cómo se probó**: Godot 4.7.1 con lavapipe, Bola de Fuego, Meteoro y Trueno a nivel 11 con carga completa, antes
(`--no-cinema`) y ahora. Test nuevo `tests/smoke/spell_cinema_smoke.gd` (tinta e inverso, sin tinta con destellos
reducidos, la carga la mantiene y se apaga sola). En verde también `combos`, `boot`, `charge_stages`, `hit_stop`,
`combine_input` y `meteor`. `gdlint` y `gdformat` limpios en los archivos tocados.

**Pasada de calidad** (pedido: "que todos los hechizos cumplan lo que te pedí, que se vean como el vídeo"):

- **Secuelas** (`fx/hd/spell_aftermath.gd`, `SpellAftermath`): tras un combinado cargado (`fx_scale` ≥ 1,2) el
  elemento se queda ardiendo ~4,5 s alrededor del golpe con su forma (fuego, arcano, hielo, rayo o viento), salen
  cascotes del cristal de la capa golpeada que flotan girando como levitados y después caen, y sigue saliendo polvo
  o humo. Sólo se ve: no hace daño ni da fragmentos. `ShardPool.debris_mesh` / `debris_material` prestan la forma.
- **Todos reciben la toma de cine**: al soltar cualquier combinado hay onda y rayos desde las manos; el Haz, el Imán
  y lo que golpea a tics (golpes menores) cuentan su primer golpe como el grande y luego dan un pulso pequeño cada
  0,5 s; los hechizos de una mano dan una onda y rayos pequeños que crecen con el nivel (más el resonante), sin
  tinta y como mucho cada 0,2 s.
- Probado con Meteoro, Terremoto, Haz de Plasma y Chispa + Rayo a una mano a nivel 11. En verde `spell_cinema`,
  `combos`, `boot`, `meteor`, `hit_stop`, `fireball_flight` y `runes`.

![Secuelas del Meteoro, antes y ahora](docs/capturas/cine_secuelas_meteoro.png)

## 2026-12-04 · Los cristales dan el doble de maná a mitad de partida

**Qué cambia** (pedido del equipo: "la progresión después del inicio se siente terriblemente lenta, principalmente
porque los cristales dan muy poco")

- **Rendimiento del cristal** (`BalanceConfig.mana_yield`, `mana_yield_at` / `mana_yield_mult`): cada fragmento
  entregado da más maná según el Pilón. x1 hasta el 0,1 % (los primeros ~5 min y el tutorial, ya afinados), sube a
  **x2** hacia el 0,4 % (minuto ~15), se queda en x2 hasta el 15 % (minuto ~55) y vuelve a x1 hacia el 30 % (minuto
  ~80), cuando los combinados grandes ya dan maná de sobra. Sólo el maná, como la Pureza: el Pilón sigue sumando
  el valor real, así que sigue yendo con el cristal. Se aplica en `GameState.shard_value` (un solo sitio).
- **Despertar la Tierra** 15.000 → 10.000: era el hueco más largo de la primera hora.
- **Lágrimas del Núcleo**: `tear_essence` 15.000 → 11.000. Con más mejoras compradas antes, el Corazón dura menos y
  no daba tiempo a juntar las Lágrimas de la Gran Convergencia.
- Simulador (`tools/balance_sim.py`) lee la curva nueva. Jugador normal, antes → ahora:
  - Maná por segundo: minuto 15 56 → 93; minuto 30 90 → 206; minuto 45 115 → 339; minuto 60 184 → 609.
  - Mejoras compradas: 15-30 min 29 → 34; 30-45 min 18 → 24; 45-60 min 15 → 21; 60-90 min 27 → 34.
  - Primera hora: espera media entre compras 38 → 31 s, la más larga 159 → 79 s. Tierra 41 → 31 min, Arcano
    77 → 59 min.
  - Partida 131 → 118 min (eficiente 96 → 89); el Pilón se llena con el cristal (97,6 %) y llegan las Lágrimas
    para la Gran Convergencia (19,7). Ningún hueco pasa de 3 min.

**Pruebas**: `progression_smoke` comprueba la curva (y se pone al día con la bolsa de 15/30); en verde también
`veins_pylon_smoke` (la Pureza no cambia al principio), `loop_smoke`, `tutorial_smoke`, `runes_smoke` y
`core_tears_smoke`.

## 2026-12-02 · La sierra sin reborde claro de lejos

**Qué cambia** (pedido del equipo: "quita los bordes de la sierra porque se ve mal de lejos")

- El borde iluminado (`rim`) de `world/terrain.gdshader` se apaga con la distancia (`rim_fade_start` 140 m,
  `rim_fade_end` 220 m). Las montañas están a 330-430 m: ahí el rim dibujaba un reborde claro de 1-2 píxeles en
  cada silueta que se veía sucio contra el cielo. De cerca (árboles, rocas, colinas del claro) sigue igual.
- El contorno oscuro de post-proceso (`fx/outline.gdshader`) no llegaba a la sierra (se apaga a 140 m): no se toca.

**Cómo se probó**: Godot 4.7 con lavapipe, `tests/tools/look_shots.gd` desde el claro y el bosque a mediodía y al
atardecer, antes y después. Sólo cambian píxeles en las siluetas lejanas.

**Captura (antes | ahora)**: `docs/capturas/sierra_antes_ahora.png`.

## 2026-12-22 · Chispas de carga sin rayas y brillos por detrás de las manos

**Qué cambia** (pedido del equipo: "las chispas que salen al lanzar las bolas de fuego de nivel bajo, como unas
líneas, se ven muy mal; los brillos de nivel alto al cargar hechizos fuertes deberían estar detrás de las manos")

- **Sin rayas**: los "hilos" de energía de cada yema al orbe (`HandChargeFx._draw_threads`) eran cintas finas que,
  con la carga baja, se veían como rayas sueltas. Ahora son chispas que viajan por la misma curva hacia el orbe:
  nacen pequeñas en la yema, crecen y se funden al llegar.
- **Por detrás de las manos**: todos los efectos de carga de las manos 3D (llamas de los dedos, chispas, aros de
  runas, rayos entre dedos) se dibujan un poco más lejos de la cámara sin cambiar dónde ni de qué tamaño se ven
  (`hand_charge_fx.gdshader`), así los dedos y la palma tapan lo que les cae detrás. Las cintas orbitales de los
  orbes (`spell_ribbon.gdshader`) y el halo (`hd_glow.gdshader`, que deja un resto de luz) usan la silueta de las
  manos (`hands_mask`), como ya hacían los círculos mágicos. El cuerpo de las llamas sigue delante.

**Cómo se probó**: Bola de Fuego de nivel 1 y 9 grabadas antes y después (comparación lado a lado);
`hand_animator_smoke`, `charge_stages_smoke` y `spell_levels_smoke` en verde. `combine_input_smoke` falla igual sin
este cambio (pendiente aparte).

## 2026-12-22 · Botón DEPURACIÓN en la pausa

- En builds de desarrollo, el menú de pausa (Esc) tiene un botón **DEPURACIÓN** que abre el menú de depuración.
  Alt+F1 no llega en todos los PC: la superposición de NVIDIA lo usa para capturas y en muchos portátiles F1 es una
  tecla multimedia sin Fn (un amigo con la misma build de prueba no podía abrirlo).
- Probado: la pausa muestra el botón y al pulsarlo se cierra la pausa y se abre el menú; sin avisos de GDScript.

## 2026-12-01 · El Pilón mira al cristal y el juego llena cualquier pantalla

**Qué cambia** (pedido del equipo: "quedó mal el pilón para entregar las gemas, debe quedar cómodo y mirando hacia
el cristal grande; quiero poder jugar a cualquier resolución, en pantalla completa se ve pequeño")

- **Pilón**: pasa de (5, 58), encajado detrás de un racimo del pie del cristal, a (-10, 61), al oeste del camino, en
  un claro con paso libre desde el cristal. Toda la estación gira para que su frente (la trituradora con la palanca)
  mire al cristal: se llega con la bolsa de frente. El camino termina delante de la palanca y la Jaula de Familiares
  queda detrás, en (-9, 67). Visto desde la casucha, el Pilón a la izquierda y el Santuario a la derecha (GDD).
  Posición, giro y puntos de la estación en `WorldLayout` (`pylon_yaw`, `pylon_point`, `CRUSHER_LOCAL`,
  `PYLON_FRONT_LOCAL`); caminos, hierba, bichos y familiares los usan.
- **Cualquier resolución**: el escalado del proyecto pasa de entero a fraccional. A 1366x768, 1600x900 o 2560x1440
  la imagen llena la ventana (antes, a 1366x768 se quedaba en 1280x720 con bordes negros). La capa de magia HD usa
  el mismo factor.

**Cómo se probó**: vistas desde arriba, desde el cristal y en diagonal del Pilón nuevo; capturas a 1366x768,
1600x900, 2560x1440 y 1920x1200 (la imagen ocupa toda la ventana); `loop_smoke`, `familiars_smoke`,
`critters_smoke`, `tutorial_smoke` y `boot_smoke` en verde; sin avisos de GDScript en los archivos tocados.

**Pendiente**: a escala no entera los píxeles no miden todos lo mismo (es el precio de llenar la pantalla). Si se
echa de menos, una opción "píxeles exactos" en Vídeo podría volver al escalado entero.

## 2026-12-01 · Acerca las estaciones y cierra el tutorial

- El Pilón, la Trituradora y las estaciones de mejora comparten el claro delante del cristal. Entre la
  Trituradora y el atril del Santuario quedan unos 13 m (antes, unos 105 m).
- La bolsa empieza con 15 espacios. Las tres mejoras amplían la capacidad a 30, 60 y 150.
- El tutorial sigue desde Potencia hasta la primera mejora de Bola de Fuego. Al comprarla, recomienda
  la Bolsa de aprendiz como compra opcional y termina. Las mejoras disponibles dejan de generar
  marcadores en el mundo. Las partidas a medias reanudan el paso guardado.

![Estaciones agrupadas, bolsa de 15 espacios y paso de Bola de Fuego](docs/capturas/estaciones_tutorial_bola_de_fuego.png)

Pasaron las pruebas de humo de arranque, tutorial, bucle de juego, estaciones, rangos, depuración y
localización. Los scripts modificados pasan `gdlint` y `gdformat --check`.

El simulador, con el perfil normal, adelanta la primera compra de 47 a 39 s. El Pilón termina al 96,1 %
en la simulación, frente al 100 % previo. Falta comprobar ese resultado en una partida completa.

## 2026-11-26 · Hechizos más espectaculares, ninguno atrás

**Qué hay nuevo** (pedido del equipo: "hacé más espectaculares estética y gráficamente los hechizos, que ninguno se
quede atrás")

En el juego los golpes se fundían en blanco contra el cristal claro y en vuelo casi todos se veían como una bola de
luz. Dos capas nuevas para todos los hechizos (los seis elementos y los combinados que vuelan como orbe), cada una
con la forma de su elemento (`ImpactStyle`):

- **Chispa de golpe** (`fx/hd/hd_hitspark.gdshader`, en `HdImpact`): una estrella de puntas en cuña, al blanco en
  el centro y con **contorno oscuro** que la recorta sobre el cristal y el cielo. Nace de golpe, estira y afila las
  puntas y se apaga en ~0,25 s, como los golpes de anime. Fuego: 7 puntas desiguales; Escarcha: copo de 6 agujas;
  Rayo: 5 puntas quebradas en zigzag; Tierra: 6 puntas gordas; Arcano: 8 puntas curvas en remolino; Viento: 3
  aspas curvas. Crece con el nivel, la carga y los golpes resonantes como el resto del impacto.
- **Vuelo con identidad** (`SparkProjectile._style_flight`): alrededor del orbe gira la estrella de su elemento
  (titila y se enciende al alejarse de las manos para no tapar la vista), y la estela suelta lo suyo en vez de
  brasas de fuego para todos: la Escarcha nieve que cae, el Rayo chispas cortas y rápidas, la Tierra gravilla, el
  Arcano motas que flotan y se arremolinan y el Viento motas en torbellino.
- Meteoro, Bola de Fuego y Terremoto (peñasco) conservan su vuelo propio; reciben la chispa de golpe al llegar.
- Laboratorio: `impact_lab.tscn -- --flight` lanza los seis desde abajo para ver vuelo e impacto.

![Vuelo e impacto de los seis](docs/capturas/hechizos_espectaculares.gif)

**Cómo se probó**: Godot 4.7 con lavapipe, laboratorio con vuelo (`--flight`) y partidas demo antes/ahora con
los seis elementos y dos combinados (Lanza de Hielo, Tempestad). Tests de humo en verde: `hit_stop`, `combos`,
`meteor`, `spell_levels`, `critters`, `arcane`, `fireball_flight`, `boot`, `staff` y `runes`. `gdlint` y
`gdformat` limpios.

**Que los hechizos se vean** (pedido del equipo al revisar las capturas):

- **Restos del precalentado**: al quitar la pantalla de carga quedaban flotando delante del cristal, unos 8 s, las
  chispas, motas y humo con los que la carga compila los efectos (manchas de luz azul y violeta por toda la
  pantalla). `Main._clear_warm_particles` las borra antes de quitar la carga; lo que emite siempre sigue igual.
- **Fogonazo al soltar un combinado**: el orbe entre las manos destellaba entero pegado a la cámara
  (`WizardHands.COMBO_RELEASE_FLASH` 0,3) y la luz del golpe de poder bajó de 6 a 2,5 por fuerza (`CastBurst`).

![Lanza de Hielo antes y ahora](docs/capturas/lanza_hielo_antes_ahora.png)

## 2026-11-26 · Cada elemento golpea a su manera

**Qué hay nuevo** (pedido del equipo: "necesitamos que los hechizos tengan más personalidad y sean más impactantes")

Antes los seis elementos estallaban igual contra el cristal: la misma llamarada, la misma onda y el mismo humo gris;
sólo cambiaba el color. Ahora cada uno tiene su firma (`fx/hd/impact_style.gd`, `ImpactStyle`), en lo que se ve, lo
que se siente y lo que se oye:

| Elemento | Se ve | Se siente | Suena |
|---|---|---|---|
| Chispa (fuego) | Llamarada, brasas que suben y humo (como antes) | Sacudida normal, zoom corto | "Fuuumf" y chisporroteo |
| Escarcha (hielo) | Cristal tallado que se abre de golpe, destello en copo de 6 rayos, esquirlas que caen pesadas, nieve y escarcha blanca que se arrastra | Zoom seco y el congelado más largo de los de una mano | Cristal que revienta en esquirlas |
| Rayo | Fogonazo que **parpadea dos veces** como un relámpago, 12 rayos, chispas rectas y muy rápidas, sin humo | Sacudida fuerte y tirón de zoom hacia dentro | Chasquido, zumbido que parpadea con la luz y trueno corto |
| Tierra (roca) | Canto que se agrieta, polvo marrón pegado al suelo y gravilla que cae | La sacudida más fuerte y un congelado pesado | Golpe sordo y gravilla |
| Arcano | Remolino que **se traga sus propias chispas** y dos ondas (la segunda es su eco) | El campo de visión se abre (como un tirón mágico) | "Vuuum", campana y su eco |
| Viento | Dos ondas grandes y rápidas, medialunas y motas en torbellino, sin humo | Empuja el campo de visión hacia fuera; sin congelado (no frena la cadencia) | Ráfaga que baja de tono con silbido |

- **Los combinados heredan la firma de su forma** (`SpellVisualDef.style`): el Juicio del Trueno parpadea, el
  Terremoto levanta polvo, el Tornado y la Ventisca abren ondas de viento, el Meteoro sigue siendo fuego.
- **Sonido**: 18 sonidos nuevos (`sfx_hit_<estilo>_01..03`, `tools/sfx_impacts.py`, semillas fijas) que suenan bajo
  el "tink" en los golpes de una mano. Del susurro del nivel 1 al golpe que retumba: más fuerte y más grave cuanto
  mayor el nivel (`HdImpact.play_hit`). Los combinados conservan su estruendo propio.
- **Sensación**: la sacudida y el golpe de campo de visión de cada impacto llevan el multiplicador del elemento
  (`CameraRig._on_impact`; todo pasa por `Settings.screen_shake`). El congelado (hit-stop) de los golpes de una mano
  va por elemento y empieza en daño 3 (antes 5 y siempre 0,025 s): de 0 (Viento) a 0,05 s (Tierra).
- También en los bichos del valle.
- Sólo cambia lo que se ve, se oye y se siente: el daño y el balance, igual.
- Laboratorio para verlo: `godot --path game res://tests/vfx_gallery/impact_lab.tscn` (`-- --before` enseña el
  estallido de antes en los seis).

![Antes y ahora](docs/capturas/impactos_por_elemento.gif)

**Cómo se probó**: Godot 4.7 con lavapipe, laboratorio de impactos y partidas en modo demo con cada pareja de
elementos a nivel 6 antes y después (`docs/capturas/impactos_por_elemento.*`). Tests de humo: `hit_stop_smoke`, `combos_smoke`, `meteor_smoke`, `spell_levels_smoke`, `critters_smoke`,
`arcane_smoke`, `fireball_flight_smoke`, `boot_smoke` y `settings_smoke` en verde. `gdlint` y `gdformat`
limpios; 0 avisos de GDScript (`tools/gd_warnings.py`).

## 2026-11-26 · Suelo del Santuario, Grimorio con iconos y palanca fácil

**Qué cambia** (pedido del equipo: "el sitio de la mesa de mejora no tiene hitbox abajo y la atravieso", "que no
haya que clickear para saber qué hace cada mejora, con iconos" y "la palanca para entregar más fácil de clickear")

- **Santuario con suelo sólido**: los dos escalones del templete no tenían colisión y el jugador se hundía en ellos
  hasta el suelo del valle. Ahora el suelo es un tronco de cono (`Sanctum._floor_collision`): rampa suave por fuera
  (se sube andando, sin saltar) y plano a la altura del segundo escalón. El atril también es sólido.
- **Grimorio con medallones**: cada mejora es un medallón con **su icono** (nuevos: Potencia de Escarcha, Rayo,
  Viento y Tierra, Choque profundo, Engranajes, Envío directo; los "Despertar" usan el símbolo de su elemento) en el
  color de su constelación. El marco dice el estado (dorado latiendo con gota de maná: se puede comprar; cian:
  completa; violeta: con niveles; apagado con candado: le falta algo) y debajo van los **pips de nivel**.
- **Ficha al pasar el ratón** (`ui/grimoire_tooltip.gd`): junto al medallón, sin hacer clic, sale qué hace (primera
  frase de la descripción), AHORA y SIGUIENTE, y el coste o lo que falta ("NECESITA: ...").
- **Palanca de la Trituradora**: mirándola con margen (cono de 24°, `CrystalCrusher.lever_targeted`) se ilumina y
  basta con **F o un clic** (el clic no lanza hechizo). Sin mirarla, tocar F sigue tirando de ella, pero la pulsación
  corta pasa de 0,2 s a 0,3 s, y con la bolsa vacía cualquier pulsación tira en el acto. El pomo es algo más grande.

- **Sonido de comprar mejoras más suave** ("es muy molesto"): de un arpegio de 8 campanas brillantes con ruido
  de destellos y 4 s de cola a tres notas de caja de música (La, Do#, Mi) con un colchón cálido, sin agudos y de
  ~1 s (`tools/sfx_loop.py`, `upgrade_buy`). Suena 4 dB más bajo en el Grimorio y con una pizca de variación de tono.

| Antes | Ahora |
|---|---|
| ![Antes](docs/capturas/grimorio_antes_estrellas.png) | ![Ahora](docs/capturas/grimorio_medallones_ficha.png) |

![Ficha de una mejora bloqueada](docs/capturas/grimorio_ficha_bloqueada.png)

**Cómo se probó**: test nuevo `tests/smoke/stations_smoke.gd` (se sube andando al suelo del Santuario y se queda de
pie a su altura, el atril frena; la palanca se elige mirando cerca, un clic tritura, mirando la tolva no se elige);
`grimoire_click_smoke` comprueba la ficha al pasar el ratón. En verde también `loop_smoke`, `familiars_smoke`,
`tutorial_smoke`, `localization_smoke` y `progression_smoke`. Capturas con `tests/tools/grimoire_shots.gd`.

**Pendiente**: el texto "NECESITA: ..." del botón de la página derecha se sale cuando hay dos requisitos largos
(ya pasaba antes).

## 2026-11-26 · Arranque más rápido

- **Los primeros 15 minutos van más deprisa** (pedido del equipo: "la progresión inicial se siente algo lenta"). Bajan
  los costes de las ~20 primeras mejoras; de los ~1.000 maná en adelante todo sigue igual:
  - Potencia de la Chispa 5/8/50/110/220 → **3**/8/**30/70/150** (la primera del tutorial cuesta 3).
  - Bolsa 15/45/330 → 10/35/250; Telequinesis 20/35/150/400 → 12/30/100/280; Engranajes 32/230 → 20/180.
  - Despertar la Escarcha 150 → 100 y el Rayo 2.600 → 1.200; Envío directo 700 → 400; primer familiar 500 → 300;
    Doble salto 100 → 60; Levitación 370 → 250.
  - Primeros niveles de Potencia de Escarcha (30/70/140/300), Bola de Fuego (20/35/60/100/180) y Choque Térmico
    (150/300), Canalización (35/160), Resonancia (25/200) y los tamaños de Chispa, Escarcha, Bola de Fuego y Choque
    Térmico.
- Simulador (`tools/balance_sim.py`), jugador normal antes → ahora: primera mejora 67 → 47 s; maná/s a los 5 min
  2 → 7; Escarcha a los 5:56 → 4:24; Rayo hacia el minuto 22 → 13:43. La partida pasa de 139 a 135 min (eficiente
  106 → 100), el Pilón se llena con el cristal y ningún hueco pasa de 3 min.
- Tests actualizados a los nuevos costes (`tutorial_smoke`, `loop_smoke`, `progression_smoke`).

## 2026-11-26 · Música del valle nueva

- **La música del valle se ha rehecho** (pedido del equipo: "me aburre un poco"). Antes era un bucle de 46 s con el
  mismo acompañamiento todo el rato; ahora es una pieza de 2 min 20 s a 96 BPM con forma de canción: intro,
  estribillo pegadizo (A - E/G# - F#m7 - Dmaj7) y su respuesta, una parte de aventura en F#m con corcheas que
  empujan, una subida "mágica" al II lidio, un puente soñado a medio tiempo (flauta y Dm6 agridulce) que vuelve con
  un redoble, el estribillo en grande (platillo, campanas a la octava, arpegio brillante) y una coda que empalma.
- Sigue en La mayor y en las mismas 5 capas por rango; cada capa cambia de patrón según la sección, así que incluso
  con sólo la primera (Aprendiz: pad, bajo, caja de música y una kalimba nueva) hay variación. Pequeño desvío
  humano de tiempo y fuerza en cada nota.
- Sin cambios de código en el juego: los OGG se llaman igual y duran lo mismo entre sí. `tools/music_title.py` (el
  vals del título) suena idéntico.
- Vista previa con las capas entrando: `docs/audio/musica_valle_capas_preview.ogg`.

## 2026-11-22 · Meteoro más grande

- **El Meteoro es 1,6 veces más grande** (pedido del equipo): la roca, su fuego y la cola en vuelo, y al caer la onda de
  choque, el destello, el cráter encendido y el polvo. Nuevo `SpellVisualDef.meteor_scale` (1,6 en
  `vfx_meteor.tres`); el fuego y la estela de la receta suben en proporción (`orb_scale` 36 → 58,
  `trail_width` 7 → 11). Sólo es aspecto: el daño, el área y el cráter que excava no cambian.
- `tools/gen_spells.py` lee y escribe en UTF-8: en Windows escribía con la codificación del sistema y rompía las
  tildes de las 20 recetas generadas ("círculos" → "c�rculos").
- Probado: `meteor_smoke`, `combos_smoke` y `spell_levels_smoke` en verde, y un Meteoro grabado en modo demo
  (`--autoplay --hands=0,3 --combo --hold=1.6`).

## 2026-11-22 · Icono, pantalla de arranque y metadatos propios

**Qué hay nuevo** (pedido del equipo: "logo, icono, etc. para el juego, que no se vea por defecto en Godot")

- **Icono** (`game/branding/icon.png` y `icon.ico`): el Cristal Madre (tres puntas de hielo con el corazón violeta)
  y la chispa rosa del aprendiz, en una baldosa de cielo nocturno. 32 px de pixel art ampliados por enteros. Es el
  icono de la ventana, del editor, del `.exe` de Windows (16 a 256 px) y de Linux; sustituye al robot de Godot.
- **Pantalla de arranque** (`game/branding/splash.png`): el logo del título ("CAN YOU / DESTROY IT" + "?" de
  cristal, con Pixelify Sans) bajo el cristal, sobre el cielo de estrellas de la pantalla de carga. Sin filtro.
- **Metadatos del `.exe`**: nombre y descripción "Can you destroy it?", versión 0.1.0 (también `config/version`).
- Todo sale de `tools/make_branding.py` (Pillow; la fuente del juego se lee con fontTools): se retoca y se regenera.

![Icono](game/branding/icon.png)
![Pantalla de arranque](game/branding/splash.png)

**Cómo se probó**: exportación release de Windows y Linux sin errores; el `.exe` muestra el icono nuevo y sus
metadatos (nombre, descripción, versión 0.1.0) y arranca limpio.

**Pendiente**: compañía y copyright en los metadatos de Windows (no hay nombre de estudio todavía).

## 2026-11-22 · Presets de exportación para Windows y Linux

- `game/export_presets.cfg` (antes ignorado por `game/.gitignore`, ahora versionado): **Windows Desktop** y
  **Linux**, x86_64, con el `.pck` al lado del ejecutable (Embed PCK desactivado: el servicio de builds lo exige). Incluyen
  `crystal/data/*.bin` (el volumen del cristal no es un recurso de Godot; sin él no carga) y dejan fuera `tests/`.
- Salida en `build/windows/CanYouDestroyIt.exe` y `build/linux/CanYouDestroyIt.x86_64`; `build/` queda ignorada.
- Probado: las dos exportaciones en release salen sin errores (~120 MB y ~86 MB) y llevan el `.bin`, las traducciones
  y la escena del juego; el `.exe` arranca limpio y una exportación debug juega el modo demo contra el cristal.
- Pendiente: icono del ejecutable (`application/icon`), versión y compañía en los metadatos de Windows.

## 2026-11-21 · Los hechizos cargados salen con la fuerza que tienen

**Qué hay nuevo** (pedido del equipo: "la bola de fuego es lenta y no se ve poderosa… que salgan con un efecto de
poder e impacto de tus manos y te lancen un poquito para atrás… el meteorito más grande, el rayo más impactante… el de
tierra es una piedrecita aburrida")

- **Más rápidos cuanto más cargados**: lo que sale de las manos vuela a x1,6 sin cargar y hasta x3,4 con la carga
  completa (`SpellDelivery.FRONT_SPEED`); las lanzas, x1,2-2,2. La Bola de Fuego cargada llega en ~0,4 s en vez de
  ~1,2 s. El daño no cambia: sólo lo que tarda en llegar.
- **Golpe de poder al soltar** (`CastBurst`): fogonazo entre las palmas, hasta tres ondas de choque en cono hacia
  donde apuntas y chispas disparadas, con un estruendo grave. La cámara cabecea hacia arriba y se abre
  (`CameraRig.recoil`), las manos salen despedidas y, si el hechizo sale hacia delante, **el mago retrocede**
  (`Player.knockback`); cargado a tope a nivel alto, con un saltito. Todo escala con la carga.
- **El tamaño va con la destrucción**: lo que se ve en vuelo crece con el premio de la carga (`SpellHit.fx_scale`,
  `SparkProjectile.charged_scale`): un combinado de nivel 11 cargado a tope vuela casi al doble de grande, con estela
  y luz a juego. Lluvias y haces también (Ventisca, Estalactitas, Tormenta de Arena).
- **Meteoro más grande**: roca de 3,4 m de radio (antes 2,4) y fuego de 36 (antes 26), más la escala de la carga.
- **Juicio del Trueno más impactante** (`CrystalCombos.sky_bolt(power)`): más descargas y hebras que convergen desde
  el cielo cuanto más cargado, halo violeta para que se lea sobre el cristal claro, rayos que se abren por el cristal
  al tocarlo y una columna que se queda encendida; más sacudida.
- **Terremoto: un peñasco** (`BoulderRoll`, `SpellVisualDef.boulder`): brota del suelo unos metros por delante, rueda
  sin resbalar con vetas doradas, da botes que retumban, levanta polvo y gravilla y revienta en cascotes contra la
  base del cristal. La Erupción (triple) usa el mismo peñasco al rojo.

**Cómo se probó**: Godot 4.7 con lavapipe, capturas antes/después de la Bola de Fuego, Terremoto, Tornado, Meteoro y
Trueno a nivel 11 con carga completa (`docs/capturas/cargados_*.gif` y `cargados_antes_despues.png`). Tests de humo: `meteor_smoke`,
`fireball_flight_smoke`, `combos_smoke`, `charge_stages_smoke`, `spell_levels_smoke`, `combine_input_smoke`,
`progression_smoke`, `hit_stop_smoke`, `movement_smoke`, `staff_smoke`, `runes_smoke`, `arcane_smoke` y
`localization_smoke` en verde; `gdlint` limpio.

## 2026-11-21 · La vista ya no se cansa: hierba sin moiré y tonemapping AgX

**Qué hay nuevo** (pedido: "sigue molestando a la vista y no sé bien qué es")

- **Causa principal: la hierba hacía moiré.** A partir de unos 7 m los texeles del suelo medían 2-3 píxeles de
  pantalla y la trama de 1 texel (Bayer, matas, motas y bordes de banda de luz tramados) formaba ondas y anillos
  que hervían al moverse: medido caminando de lado, un 10-20 % de los píxeles del suelo parpadeaban cada fotograma.
  El doblado de texel por distancia de `terrain.gdshader` casi nunca entraba porque el suelo visible está cerca.
- **Calma del terreno** (`terrain.gdshader`, global `terrain_calm`, ahora 1.0): donde un texel mide menos de 2-4
  píxeles, la trama se cambia por el tono medio de la rampa (un "mip" de pixel art) y la luz pasa de bandas tramadas
  a degradado. De cerca el suelo no cambia. Parpadeo del suelo: de ~10-20 % a ~1-3 %. Hierba, tierra y hojas.
- **Tonemapping AgX** en el entorno del mundo (antes lineal) con un 6 % menos de contraste de ajuste
  (`ValleyPalette.AGX_CONTRAST`): los blancos y el cielo dejan de quemar (percentil 99 de luminancia 0,84 -> 0,74).
  La capa de magia HD sigue en lineal (no se tocó).
- Se probaron y descartaron: SMAA (casi no ayuda en pixel art a 640x360) y supermuestreo 2x (reduce el parpadeo a
  la mitad pero renderiza 4 veces los píxeles y emborrona el estilo).
- `tests/tools/look_shots.gd`: capturas por opción (`--looks=base,tono,calma,calma50,smaa,ssaa`, combinables con
  `+`) y `--motion=N` para medir el parpadeo caminando.

**Cómo se probó**: Godot 4.7 con lavapipe, capturas de día y de noche desde el cristal, el claro y el bosque, y
20 fotogramas caminando por opción (parpadeo = píxeles que suben y bajan de brillo en fotogramas seguidos).

**Capturas (antes | ahora)**: `docs/capturas/descanso_visual_agx_calma.png`, `docs/capturas/hierba_calma_movimiento.gif`.

## 2026-11-21 · Golpear el Núcleo ya no falla y los golpes enormes dan muchos menos tirones

**Arreglos** (pedido del equipo: "me crasheó al tirarle un hechizo al núcleo morado… al explotar grandes pedazos
del cristal me bajan mucho los fps")

- **Error al golpear el Núcleo**: al quedar expuesto, `CoreReveal` borraba las geodas abiertas pero `CrystalGeodes`
  las seguía teniendo en su lista; el siguiente golpe buscaba una geoda ya borrada ("previously freed" en
  `crystal_geodes.gd:47`) y el golpe se cortaba. Ahora las borra `CrystalGeodes.clear_all()` (vía
  `MotherCrystal.clear_geodes()`). `ending_smoke` abre una geoda antes del final y golpea el Núcleo: con el código
  viejo falla con el mismo error.
- **Tirones en los golpes enormes** (medido en Intel Iris Xe con un Meteoro de 20.000 de daño, 3 golpes):
  | | antes | ahora |
  |---|---|---|
  | `receive_hit` | 64-147 ms | 20-35 ms |
  | peor fotograma tras el golpe | 140-196 ms | 38-47 ms |
  | fotogramas > 20 ms (de 150) | 35-116 | 34-38, casi todos de 20-30 ms |
  - **El remallado del cristal ocupaba todos los núcleos.** Las tareas de malla iban con prioridad alta; con
    decenas de trozos a la vez llenaban los 8 hilos y el render (hilo principal y driver) se quedaba sin CPU:
    el "render" de un fotograma subía de 8 a 110 ms. Ahora van con prioridad baja (`CrystalChunks._start`).
  - **`CrystalVolume.carve` 4,2 veces más rápido**: sólo recorre las celdas dentro de la esfera, sin raíces y con
    la capa, el llenado y los trozos tocados calculados en línea (por fila, no por celda). Mismo resultado (esencia,
    capas y trozos idénticos; la rejilla difiere en redondeos de 2·10⁻⁶). Se nota en el golpe y en cada réplica.
  - **Los trozos rehechos se aplican con presupuesto** (`CrystalChunks.APPLY_BUDGET_MS` = 3 ms por fotograma):
    malla, oclusor y colisión de decenas de trozos ya no caen en el mismo fotograma.
  - **Las tareas de malla se esperan** (al terminar y al borrar el cristal): antes nadie las esperaba y, al salir o
    cambiar de escena con alguna en marcha, un hilo podía seguir con el nodo ya borrado.

**Cómo se probó**: banco temporal con 3 Meteoros enormes (tiempos por fotograma de scripts, física y render),
comparación del `carve` nuevo con el viejo en 40 cráteres al azar, y `ending_smoke`, `crystal_volume_smoke`,
`meteor_smoke`, `veins_pylon_smoke`, `boot_smoke` y `combos_smoke` en verde.

**Pendiente**: el primer fotograma de un golpe enorme sigue costando 20-35 ms (excavar y los ajustes en seco en el
hilo principal) y cada réplica ~10 ms; pasarlo a un hilo es lo siguiente si hace falta. `ending_smoke` termina con un
segfault al cerrar también con el código anterior (no es de este cambio).

## 2026-11-21 · Arranque nuevo: título ligero, pantalla de carga con barra y menos tirones

**Qué hay nuevo** (pedido del equipo: "lagea un montón al iniciar… falta una pantalla de carga… y un menú que
cargue menos cosas")

- **Título propio** (`title/title_screen.gd`, escena principal): ya no es el juego cargado detrás de un menú. Fondo
  pintado del valle al atardecer (`title/title_backdrop.png`, una captura del propio juego) con motas de maná que
  suben y destellos en el cristal, el logo de siempre y CONTINUAR / NUEVA PARTIDA / OPCIONES / SALIR. NUEVA PARTIDA
  con partida guardada pide confirmación ("¿EMPEZAR DE CERO?"). Sale en ~0,3 s.
- **Carga en segundo plano** (`title/scene_flow.gd`): mientras se ve el título, `main.tscn` se carga en otro hilo.
- **Pantalla de carga** (`ui/loading_cover.gd`): cielo de estrellas, barra de progreso con brillo, la etapa
  ("CARGANDO EL VALLE", "TALLANDO EL CRISTAL", "DESPERTANDO EL VALLE", "ENCENDIENDO EL PILÓN"…) y consejos que
  cambian. Entra fundiéndose desde el título, sigue viva durante el precalentado de efectos y se va sola.
- **Menos bloqueo al entrar** (medido en este servidor, sin GPU): el valle se montaba bloqueando ~2,5 s antes de
  enseñar nada; ahora el título sale al instante y el tirón al montar baja a ~0,9 s, tapado por la barra.
  - Las formas de colisión de los fragmentos se hacían con simplificación: ~1 s para 24 piezas pequeñas. Ahora 3 ms.
  - La rejilla y las mallas del cristal se tallan en los hilos durante la pantalla de carga (`CrystalPrebuild`)
    en vez de esperar a que terminen dentro del `_ready` del cristal.
- **Pausa**: nuevo botón MENÚ PRINCIPAL (guarda y vuelve al título, callando el valle). "Nueva partida" desde el
  menú de depuración o la pantalla final pasa también por la pantalla de carga.
- Al entrar desde el título el ratón vuelve a la mira y el tema del título se funde con la música del valle.
- `--autoplay` sigue yendo directo al juego; `--title-play` pulsa JUGAR solo (capturas de la carga); `--backdrop`
  quita HUD y manos; `--warp` respeta la altura del suelo.
- Prueba nueva: `boot_smoke` (título → carga → juego → pausa → título → otra partida).
- **Cero avisos de GDScript** en el Depurador del editor (eran ~830: conversiones desde Variant, divisiones enteras,
  señales del bus, nombres que tapaban otros). Tipado de verdad donde se podía; `VariantCast` (`core/variant_cast.gd`)
  para leer números de guardados, opciones y JSON igual que `int()`/`float()`/`bool()`; `@warning_ignore` sólo en
  las señales de `Events` y en divisiones enteras buscadas. `tools/gd_warnings.py` los lista (vía el LSP del editor).
- **Rebote** (runa): con el cristal más grande, un golpe cerca de la base buscaba el siguiente punto desde bajo
  tierra y rebotaba contra la cara de abajo del cristal; ahora descarta puntos bajo el suelo y caras que miran al
  otro lado, y si los rayos fallan busca otra cara visible hacia el eje del cristal.
- Pruebas que venían rotas de `main`: `staff_smoke` (nombraba `SpellBook` y no contaba la pestaña VIENTO) y
  `runes_smoke` (el rebote de arriba).

## 2026-11-20 · Paleta azulada, niebla lejana y luciérnagas

**Qué hay nuevo**

- **Paleta "azulada" por defecto** (`world/valley_palette.gd`): la luz de la noche llevada al día para que
  no canse la vista. Verdes más hondos y algo azulados, camino menos naranja, sombras azul pizarra, sol crema
  más suave y cielo azul profundo. Se hace con una LUT 3D generada en código (`adjustment_color_correction`),
  fotogramas de día propios en `DayNight` y el ajuste del entorno; no se tocó ningún asset.
  `--palette=actual|suave|pastel` deja probar la original y las otras dos candidatas.
- **Niebla lejana** (perspectiva atmosférica): empieza a 35 m y se funde hacia los 330 m con el color de la
  hora. El fondo (bosque lejano, montañas, castillo) se calma y lo cercano queda nítido.
- **Luciérnagas** (`world/fireflies.gd`): de noche, puntitos amarillo verdoso que flotan sobre la hierba
  alrededor del mago y parpadean. Píxeles sólidos con HDR para el halo.
- `tests/tools/palette_shots.gd`: capturas por paleta, hora y vista para comparar.

**Cómo se probó**: Godot 4.7 con lavapipe, capturas de día, atardecer y noche desde el claro, el cristal, el
castillo, el bosque y el valle. `ending_smoke` y `veins_pylon_smoke` pasan; `gdlint` limpio.

**Capturas (antes | después)**: `docs/capturas/paleta_azulada_niebla.png`, `docs/capturas/noche_luciernagas.png`.

## 2026-11-20 · Hechizos: Viento, nivel 11, cargas que valen la pena y círculos que se ven

**Qué hay nuevo**

- **Viento**, sexto elemento (página propia en el Grimorio, se abre con el Pilón al 35 %): rápido y ligero, y cada
  golpe barre hacia la mano los fragmentos del suelo cerca del impacto. Seis combinaciones nuevas, en su pestaña
  VIENTO del Libro: **Tornado** (perfora), **Torbellino de Fuego** (estalla y quema), **Ventisca** (lluvia de hielo),
  **Tempestad** (lluvia de rayos, de toque), **Tormenta de Arena** (haz que lija) y **Eco del Viento**. Sonidos
  nuevos con `tools/sfx_wind.py`.
- **Cada elemento con su forma**, no sólo su color (`hd_fire.gdshader`, `style`): la Tierra es una roca que rueda
  con vetas doradas (antes, fuego marrón), la Escarcha un cristal facetado con copo, el Rayo arcos quebrados que
  saltan y el Viento medialunas de aire que giran. Laboratorio para compararlos: `tests/vfx_gallery/element_lab.tscn`.
- **Nivel 11 (Ascensión)** en cada Potencia: se abre con el cristal destruido al 80 % y cuesta 100 k de maná.
  Golpea unas 70 veces más que el nivel 10 y su carga completa multiplica x10. Con todo al máximo, de 3 a 5 golpes
  cargados de las mejores combinaciones (Terremoto, Lluvia de Estalactitas, Tormenta de Arena, Tornado, Ventisca,
  Torbellino, Meteoro, Eco de Fuego) rompen el cristal.
- **Cargar vale la pena**: el premio de carga completa sube con el nivel (`full_charge_bonus_by_level`) y el daño
  se reparte por círculos. Sólo algunos hechizos se tiran mejor de toque (Lanza de Hielo, Haz de Plasma, Lanza
  Cargada, Eco de Hielo, Tempestad y las de utilidad): sueltos sin cargar ya hacen casi todo su daño.
- **Círculos en primera persona**: salen de las manos y se colocan delante, separados y cada vez más lejos; al
  soltar vuelan hacia delante en vez de amontonarse en la mano.
- **Lo que cae del cielo cae a plomo** (Meteoro, Trueno, Glaciar, lluvias): sus círculos son anillos horizontales
  apilados encima del blanco, y si hay una punta de cristal en medio, el hechizo aterriza ahí.
- **Réplicas** (`CrystalAftershocks`): un golpe que pediría un cráter de más de 14 m se queda en ese tope y el
  resto del volumen lo excavan réplicas alrededor, una por fotograma.

**Balance** (`tools/balance_sim.py`, ya entiende niveles 11, carga y toque): normal ~138 min, eficiente ~106 min,
todas las mejoras compradas, la Ascensión al final.

**Cómo se probó**: tests de humo (nuevos casos en `progression_smoke`, `charge_stages_smoke`, `meteor_smoke`,
`spell_levels_smoke`, `combos_smoke`), `gdlint` limpio, capturas en `docs/capturas/`.

## 2026-11-20 · Rendimiento: bosque y hierba por trozos con LOD

**Qué hay nuevo**

- **`ChunkedMultiMesh`** (`core/chunked_multimesh.gd`): el bosque (trozos de 48 m) y la hierba y las flores
  (24 m) ya no son un único `MultiMesh` por tipo con una caja que cubría todo el valle. La cámara y cada
  cascada de sombra descartan los trozos que no ven; las plantas se cortan con `visibility_range_end` justo
  donde el shader ya las había encogido a cero.
- **LOD automático** en los cuatro árboles (`ImporterMesh.generate_lods`): de lejos usan versiones con menos
  triángulos; el motor sólo cambia cuando la diferencia es de menos de un píxel.
- **Mallas indexadas**: `MeshKit.commit` comparte los vértices repetidos (menos trabajo de vértices).
- **Banco de pruebas** `tests/stress/world_bench.gd`: cinco vistas fijas con ms por frame, draw calls,
  objetos y triángulos (también de la sombra).

**Medido** (lavapipe, CPU; los ms sirven para comparar, los triángulos son exactos). Media de las cinco vistas:

| | ms / frame | FPS | Triángulos en el claro | Triángulos de sombra en el claro |
|---|---|---|---|---|
| Antes de las texturas nuevas | 282,7 | 3,5 | 376 k | 1,51 M |
| Con texturas nuevas, sin optimizar | 421,4 | 2,4 | 932 k | 5,07 M |
| Con texturas nuevas y optimizado | 238,6 | 4,2 | 262 k | 0,82 M |

Mirando hacia otro lado (vista "atrás") se pasa de 740 k a 45 k triángulos. Las draw calls suben algo (claro:
298 a 413), lejos del límite de 1.500.

**Cómo se probó**: capturas de las cuatro vistas comparadas píxel a píxel con las de antes de optimizar: las
siluetas son las mismas; sólo cambian puntitos sueltos del dibujo de las hojas en árboles lejanos (~1 % de la
imagen). Tests de humo que pasaban siguen pasando; `gdlint` limpio.

**Scripts**: perfilados en headless desactivando nodos uno a uno; con el ruido de la máquina de pruebas no
salió ningún punto caliente claro, así que no se tocaron.

## 2026-11-20 · Texturas pixel art en el paisaje, árboles redondos y formas sin pinchos

**Qué hay nuevo**

- **Textura pixel art procedural** (`world/terrain.gdshader`): el suelo, los caminos, las rocas, las montañas y
  los árboles dejan de ser colores planos. Cada malla elige su dibujo con el alfa del color de vértice
  (`MeshKit.tag`): hierba (manchas tramadas, matas y florecillas; roca en cuestas fuertes), tierra (vetas y
  guijarros), roca (estratos y grietas), roca con nieve (borde tramado a la altura de cada montaña), hojas y
  corteza. Los texeles van en una rejilla del mundo (14 por metro) y se doblan con la distancia para no bajar
  nunca de un píxel: sin parpadeo ni texturas borrosas. Las bandas de luz se tramean (Bayer 4x4).
- **Árboles nuevos** (`Valley._build_pine_mesh`, `_build_broadleaf_mesh`): dos abetos de pisos redondeados
  con el borde ondulado y la punta roma, y dos árboles de copa redonda (varias bolas blandas). Normales
  suaves, color por instancia para que no haya dos iguales. Copas redondas sobre todo en el linde del claro.
- **Formas más suaves**: suelo, montañas (cima redondeada) y colina del castillo con normales suaves en vez
  de facetas; rocas como cantos rodados (`MeshKit.add_blob`); setas con sombrero en cúpula; hierba de hojas
  anchas y punta roma; losas y tocones con más lados.
- `MeshKit`: `add_tri_smooth`, `add_grid` (rejilla con normales suaves) y `add_blob`.

**Cómo se probó**: Godot 4.7 con Vulkan por software (lavapipe) y `--autoplay`, capturas desde el claro, el
bosque y hacia el castillo. Tests de humo: los mismos que ya fallaban en la rama base (cierre con
`double free` en headless) y ninguno nuevo; `grimoire_click_smoke` pasa con ventana. `gdlint` limpio.

**Capturas (antes | después)**: `docs/capturas/texturas_arboles_front.png`, `..._forest.png`,
`..._castle.png`, `..._side.png`.

**Pendiente**: el Cristal Madre y los cristales que brotan del suelo siguen siendo facetados a propósito. El
bosque tiene unas 10 veces más triángulos que antes (~400 k); la pasada de rendimiento va aparte.

## 2026-11-19 · Pulido del mundo: cristal más grande, nubes, nombres de las estaciones; báculo apagado

**Qué hay nuevo**

- **Cristal Madre un 25 % más grande en todo** (`tools/crystal_volume.py`, `S` 2,125): ~135 m de alto y ~95 m
  de base. Capas, Núcleo y geodas crecen igual. La esencia por golpe no cambia (manda el daño; los cráteres se
  ven algo mayores). `WorldLayout`: huella 50 m y Pilón, Santuario, Espejo, Mesa de Runas y Jaula alejados en
  proporción; la casucha se queda donde estaba. Las partidas guardadas con el cristal excavado lo recuperan entero.
- **Sin "dientes" en el cristal**: la normal de cada triángulo sale del gradiente del campo (no de su geometría)
  y el shader ya no varía el tono por la normal cuantizada. Las caras planas se ven limpias.
- **Nubes 3D** (`world/crystal_clouds.gd`, `world/cloud.gdshader`): siete abrazan la punta del cristal y once
  forman un techo lejano. Sin luz del motor, con la paleta de las nubes del cielo y teñidas por la hora del día;
  giran muy despacio alrededor del cristal.
- **Nombres de las estaciones** (`ui/guide/station_labels.gd`): al acercarse (30 a 6 m) se lee qué es cada
  cosa (Pilón, Trituradora, Santuario, Mesa de Runas, Espejo, Vitrina, Jaula). Debajo, para qué sirve, sólo en
  la más cercana a la mira y hasta que se usa una vez. Si se pisan, las lejanas suben.
- **El báculo, apagado por ahora** (`StaffCombos.ENABLED = false`): en las pruebas confundía, así que el
  juego queda sólo con la magia de las manos. Sin mejoras del báculo (`staff`, `staff_power`, `staff_focus`
  fuera de `GameState.UPGRADES`), sin su página en el Grimorio, sin triples en el Libro (sólo PAREJAS), sin R
  ni rueda para la gema y sin vitrina. Una partida guardada que ya lo tenía comprado no lo enseña (el maná
  gastado no se devuelve). El Espejo y la pantalla final cuentan 17 combinaciones en vez de 22. Todo el código
  sigue ahí: para volver, `ENABLED = true` y devolver las tres mejoras y la página. El simulador
  (`tools/balance_sim.py`, que lee el interruptor) termina la partida igual: ~1 h 51 el jugador eficiente.
- **Vitrina del Báculo** (`sanctum/staff_vitrine.gd`, GDD 4.3; no se construye con el báculo apagado): una urna de cristal con marco de oro junto al
  final del camino del Santuario. Dentro flota el báculo: gris y con candado hasta comprarlo; luego se enciende
  con un destello y su gema toma el color del elemento que lleva. Con F se abre el Grimorio directamente por la
  constelación del Báculo (y se puede comprar ahí). Tiene nombre y línea de ayuda como las demás estaciones.
  Para capturas: `--at-staff-vitrine`.
- **Hierba y flores de lejos**: se encogen entre 16 y 40 m de la cámara (`shrink_far` en `fx/toon.gdshader`).
  Ya no se ven palitos negros por todo el valle.
- **Faroles**: los postes ya no proyectan sombra (con el sol bajo dejaban rayas larguísimas).
- **Tutorial**: el primer paso al salir de la casucha es "Acércate al cristal" (`Tutorial.Step.APPROACH`).
  Lanzar antes de llegar también vale.
- **Círculos de la carga**: sólo el primero lleva el dibujo entero; los demás son aros huecos y más separados.
  Ya no se amontonan.
- **Menú de depuración**: los botones bajan de línea si no caben; el panel ya no se sale de la pantalla.

**Cómo se probó**

- Pruebas en headless: todas en verde salvo `grimoire_click_smoke`, que ya fallaba antes ("clic en INSCRIBIR
  compra"). `staff_smoke` apunta ahora por encima de la puntita del pie del cristal, que con el tamaño nuevo
  llega casi al cruce de caminos; con el báculo apagado comprueba que no queda rastro de él (mejoras,
  página, vitrina, R, triples). `ranks_smoke` cuenta 17 combinaciones sin báculo. `milestones_smoke` cuenta
  los fragmentos del Vórtice alrededor del mago (contaba los de todo el valle y fallaba según el ritmo).
  Varias pruebas abortan al salir ("corrupted size vs. prev_size"); también pasa sin estos cambios.
- Capturas a 1280x720 de día, al atardecer y de noche:
  [nubes en la punta](docs/capturas/nubes_punta_cristal.png), [cristal grande](docs/capturas/cristal_grande.png),
  [nombres de las estaciones](docs/capturas/estaciones_nombres.png),
  [tutorial](docs/capturas/tutorial_acercate.png), [círculos de carga](docs/capturas/circulos_carga_aros.png),
  [menú de depuración](docs/capturas/menu_depuracion_cabe.png),
  [Vitrina del Báculo desde el camino](docs/capturas/vitrina_baculo_camino.png),
  [vitrina sin báculo](docs/capturas/vitrina_baculo_apagada.png),
  [vitrina con báculo](docs/capturas/vitrina_baculo_encendida.png),
  [hierba sin palitos](docs/capturas/hierba_lejos.png), [faroles sin rayas](docs/capturas/faroles_sin_sombra.png).

**Pendientes y problemas conocidos**

- Justo al empezar (unos 5 s) se ven restos de los efectos que precalienta la pantalla de carga delante del
  cristal (bolas de luz, algún trozo de cristal en el aire, un brillo fuerte del sol); el título los tapa en una
  partida normal y a los 15 o 20 s ya no queda nada.
- La rejilla del cristal pasa de 3,8 a 8,4 millones de puntos (~67 MB): vigilar la carga y los tirones al excavar
  en Steam Deck.
- Sigue pendiente que los trozos de cristal que quedan sueltos al excavar caigan.
- `runes_smoke` falló una vez ("rebota y vuelve a golpear") con cuatro pruebas a la vez; sola pasa.

## 2026-11-19 · Mesa de Runas y los tres nodos hito del Grimorio

**Qué hay nuevo**

- **Mesa de Runas** (GDD 4.3 y 5.3; `sanctum/rune_table.gd`, `ui/runes/rune_screen.gd`, `core/rune_book.gd`,
  `spells/runes/`, datos en `data/runes/`): estación a unos 8 m del atril, sellada con cadenas hasta el Pilón al
  10 % (se desencadena con sonido y aviso). Las runas se aprenden y mejoran con maná (3 niveles) y se inscriben en
  ranuras limitadas: 1 al abrir y 2 más a la venta desde el Pilón al 25 %. Aprender una runa la inscribe sola si
  hay hueco. Las cinco piedras flotan en arco sobre la mesa y las inscritas bajan a su ranura.
  - **Multidisparo**: chispas doradas de más en abanico, cada una con su propia mira (revientan bichos).
  - **Rebote**: tras golpear el cristal salta a otra faceta (o a un bicho a 6,5 m), cada vez más pequeño.
  - **Perforación**: abre un túnel por detrás del impacto, con fragmentos que salen del agujero y una grieta.
  - **Eco**: a veces el hechizo se relanza gratis con una copia fantasma (reutiliza `SpellEchoes`).
  - **Cosecha**: algo menos de daño y más maná por fragmento (como la Pureza: sólo el maná, no el Pilón).
  - Valen enteras en los hechizos de una mano y a medias en los combinados que salen de las manos (Bola de
    Fuego, Choque Térmico y las lanzas); no en triples, cielo, haz, suelo ni familiares. Los glifos de las runas
    inscritas giran alrededor de cada llama. Sonidos en `tools/sfx_runes.py`.
- **Lanzamiento continuo** (Canalización, página Chispa; `player/auto_cast.gd`): mantén un botón 0,28 s y esa
  mano lanza sola cada vez que recarga. Tiembla, crepita y suena mientras la mantienes; pulsar la otra mano junta
  las dos como siempre. Al abrir un menú o perder el foco se suelta todo.
- **Vórtice** (Telequinesis, página Mago; `player/mana_vortex.gd`, `fx/hd/hd_vortex.gdshader`): un remolino
  alrededor del mago que aspira en espiral los fragmentos sueltos a 45 m y los manda a la tolva. No toca las
  Lágrimas del Núcleo ni lo que ya lleva un familiar.
- **Rompefacetas** (Resonancia, página Mago; `crystal/facet_breaker.gd`, `CrystalVolume.carve_facet`): los golpes
  resonantes parten una losa entera del cristal, que resbala, cae y revienta en fragmentos, con arcos dorados,
  destello, sacudida y hit-stop. Nunca baja del 99 %, no toca el Núcleo y en el Corazón sólo la arrancan los
  combinados, más pequeña.
- **Trofeos de los hitos** junto al templo (`sanctum/milestone_trophies.gd`): un pedestal animado por nodo
  comprado. Sonidos en `tools/sfx_milestones.py`.
- **Depuración**: fila RUNAS → DESBLOQUEAR TODAS; "comprar todo" también llena runas y ranuras. Demo `--runes[=]`,
  `--rune-table`, `--at-rune-table`, `--rune-unseal[=s]`, `--autofire[=s]`, `--autofire-join=s`,
  `--autofire-release=s`, `--vortex[=N]`, `--facet-crit`, `--facet-hit=D`.
- `tools/extract_strings.py` recoge también `_tr("...")` y `combo_note` de los recursos.
- Pruebas nuevas: `runes_smoke`, `milestones_smoke`.
- Simulador: normal 150,7 min (hueco máx. 173 s, maná sin gastar 3,3 %, Pilón al 100 %, todas las Lágrimas),
  eficiente 111,7 min. Hitos hacia los min 81 (Lanzamiento continuo), 121 (Rompefacetas) y 123 (Vórtice); runas
  desde el min ~51. La Cosecha alarga unos 10 min: sin ella había un hueco de 227 s.

## 2026-11-18 · Segunda tanda del GDD: Lágrimas del Núcleo, el final, el Báculo con triples, rangos y la Bola de Fuego nueva

**Qué hay nuevo**

- **Bola de Fuego en vuelo** (`spells/vfx/fireball_flight.gd`, `fx/hd/hd_fireball.gdshader`, `hd_fire_puff.gdshader`):
  cuerpo de fuego que hierve con borde rojo oscuro, lenguas que salen hacia las manos en pantalla, núcleo
  pequeño y caliente, cola de bocanadas que se enfrían, chispas y un hilo de humo; crece y se calienta con el
  nivel (`SpellHit.level`) y el Eco de Fuego va en magenta. Ilumina el cristal al acercarse (`FireGlow`,
  parámetros globales `fire_glow`). Sale del mismo tamaño que la bola entre las manos. El Meteoro suena con un
  solo estruendo y su roca y las bolas se crean en la pantalla de carga.
- **Lágrimas del Núcleo** (`core/tear_drops.gd`, `crystal/core_tears.gd`, `ui/tear_counter.gd`): segunda moneda.
  Sólo caen de combinados en el Corazón Cristalino (daño / 15000, con piedad a los 110 s de buen juego), laten
  como un corazón, se recogen con F o telequinesis (los familiares no) y van al contador junto al maná. Pagan la
  página nueva **Núcleo** del Grimorio: Ojo del Núcleo, Fractura del Corazón, Corazón Vidente y la **Gran
  Convergencia**, que sólo aparece al 99 %. Los iconos del Grimorio pasan a `ui/grimoire_icons.gd`.
- **El final** (`game/ending/`, GDD 9):
  - Al 99 % el cristal se resquebraja, se desprende a trozos y deja el **Núcleo** expuesto: una esfera violeta que
    no cede ("EL NÚCLEO NO CEDE"). Música tensa y el valle se tiñe. Ningún golpe baja del 99 %, y una red de
    seguridad expone el Núcleo si lo que queda del cristal ya no se puede golpear.
  - Con la Gran Convergencia, los cinco elementos acuden a las manos; mantener los dos botones mirando al Núcleo
    carga 5,5 s en cinco escalones (un anillo y una nota por elemento). Soltar antes se deshace sin coste.
  - El Núcleo estalla, el cristal se deshace en lluvia de fragmentos, el Pilón llega al 100 %, una columna de
    maná abre las nubes, auroras, fuegos artificiales, farolillos, campanas y coro; los bichos bailan.
  - **Pantalla final**: "Yes, you could." (en inglés en todos los idiomas; debajo "Sí, pudiste."), tiempo
    jugado, combinaciones, mejoras, fragmentos y hechizos; **Créditos**, **Seguir en el valle** y **Nueva
    partida**. Se guarda: al cargar vuelves al valle de fiesta sin cristal.
- **Báculo y combinaciones triples** (`player/wizard_staff.gd`, `spells/staff_combos.gd`, `spell_delivery.gd`,
  `elemental_storm.gd`, `supernova.gd`): el hito **Báculo** (Elementos, con la Tierra y el Pilón al 10 %; ~min 68)
  da un báculo en primera persona con una gema; **R o la rueda** cambian su elemento. Juntar las manos con la gema
  encendida lanza una triple: **Tormenta Elemental** (Chispa+Escarcha+Rayo, nube que descarga rayos, granizo y
  fuego), **Supernova**, **Glaciar Tronante**, **Lluvia de Estrellas** y **Erupción**, cada una con su
  descubrimiento, entrada del Libro (pestañas PAREJAS / TRIPLES), efectos y sonidos. Página **Báculo** en el
  Grimorio con Gema viva y Foco. Las triples revientan bichos.
- **Rangos de mago** (`core/wizard_ranks.gd`, `data/ranks/`, `ui/rank/`): Aprendiz, Iniciado, Hechicero, Magus,
  Archimago y Leyenda, por progreso (elemento despertado + Pilón). Ceremonia con escudo, "¡ERES X!", coro,
  columna de luz y golpe de cámara; las manos cambian de gema, ribete y runas; la música suma una capa por rango;
  escudo del rango bajo la barra del Pilón. Romper el Núcleo te hace **Leyenda** con su ceremonia en plena fiesta.
- **Espejo del Archimago** (`sanctum/archmage_mirror.gd`, `ui/rank/mirror_screen.gd`) junto al Santuario: F abre
  las cifras (tiempo, rango y siguiente requisito, combinaciones, mejoras, hechizos, fragmentos, maná, mejor
  racha, resonantes, geodas, venas, bichos reventados, capa, cristal). Son las mismas cifras que la pantalla final
  (`Progression.stats`).
- **Depuración**: filas FINAL ("IR AL NÚCLEO (99 %)", "LANZAR GRAN CONVERGENCIA") y "SUBIR DE RANGO"; demo
  `--tears=N`, `--destroyed=`, `--core-exposed`, `--ending[=s]`, `--ending-screen`, `--complete`, `--rank=N`,
  `--rank-up=N`, `--mirror`, `--stats`.
- Pruebas nuevas: `fireball_flight_smoke`, `core_tears_smoke`, `ending_smoke`, `staff_smoke`, `ranks_smoke`.
- Simulador: normal ~141 min (hueco máx. 171 s, maná sin gastar < 2 %, Pilón al 100 %), eficiente ~105 min; todas
  las Lágrimas necesarias llegan antes del final; rangos en 5,9 / 20,4 / 48,2 / 89,1 / 138,6 min.

## 2026-11-18 · Bichos del valle: monstruitos de ojos saltones que revientan con los hechizos

**Qué hay nuevo** (pedido del equipo: "monstruos graciosos con caras chistosas y ojitos grandes")

- **Cinco especies** (`game/critters/`, datos en `data/critters/*.tres`): Gelatín (bola de gelatina), Dientón
  (zanahoria con dientes de conejo), Pelusín (pompón con patitas), Babosín (babosa con ojos en antenas) y Cíclope
  saltarín. Mallas procedurales con su propio shader toon (tinte y destello por instancia, contorno), ojos con
  pupila en un muelle amortiguado que te miran y parpadean, respiración con squash & stretch, cada uno con su forma
  de moverse y gestos (lengua y ojos bizcos, estornudo, bostezo, bailecito). No atacan nunca: si te acercas a 4 m o
  cae un hechizo a 7 m chillan, saltan con los ojos desorbitados y huyen un poco.
- **Aparición** (`CritterZones`, mismas reglas que el pasto): salen del suelo con un "boing" sólo en zonas verdes,
  nunca en caminos, edificios ni junto al cristal. De 7 a 12 a la vez según el Pilón (Pelusín, Babosín y Cíclope se
  desbloquean al 5, 20 y 40 %), cerca del mago; los lejanos y fuera de cámara se esconden para reaparecer cerca.
- **Golpes**: capa de colisión propia (`Critter.LAYER = 1 << 4`) que sólo ven la mira y el Haz de Plasma. Un
  hechizo suelto revienta al que toca; los de área (Bola de Fuego, Meteoro, Terremoto) revientan a todos en su radio
  y en cadena; el Rayo salta de bicho en bicho, también desde un golpe al cristal. Un bicho detrás del cristal no
  roba el golpe; los familiares y el rayo del Pilón no los tocan. La chispa sin daño del tutorial sólo les da un
  coscorrón ("NI COSQUILLAS LE HACES").
- **Reventones** (`CritterGore`): se inflan, ojos fuera, chillido y destello; luego pegotes con brillo húmedo,
  manchas que se secan en ~22 s, gotitas, un diente o huesito, y los dos ojos salen rebotando y se quedan
  mirándote. Sube un alma traslúcida con ojos en X y aureola. Por elemento: Escarcha congela y hace añicos, Rayo
  muestra el esqueleto, Tierra los deja de panqueque, Fuego tostados con humo, Arcano rosa con dos ecos. Avisos
  "¡DOBLE BICHO!", "¡TRIPLE BICHO!", "¡MASACRE DE BICHOS! ×N". Sonidos de `tools/sfx_critters.py`. Todo en pools.
- **Opción "SANGRE DE CARICATURA"** (Accesibilidad, activada): apagada, revientan en confeti, estrellas y nube.
- **Recompensa**: 2-3 astillas por bicho (no mueve el balance) y la estadística `Progression.critters_popped`.
- **Depuración**: botón "BICHOS: APARECER 5" en Alt+F1; en la demo `--critters=N`, `--critter-*`, `--gore-off`.
- Prueba nueva `tests/smoke/critters_smoke.gd` (por el camino real de la mira y los proyectiles).

## 2026-11-18 · Menú de depuración, opciones completas, un tutorial que guía y el balance final

**Qué hay nuevo** (lo que pidió el equipo al probar)

- **Menú de depuración** (`ui/debug_menu.gd`, **Alt+F1**; en builds de debug o con `--debug-menu`): el botón
  ★ **COMPRAR TODO Y HECHIZOS AL MÁXIMO** (compra cada mejora al máximo con sus efectos, descubre todas las
  combinaciones y pone los hechizos a nivel 10 durante la sesión), maná (+100 / +1K / +100K / +1M), llenar y
  vaciar la bolsa, nivel de los hechizos 1-10 o AUTO, Pilón al 25/50/75/99 %, siguiente capa, revelar geoda,
  hora (+3 h, día, noche), velocidad x1/x2/x5, FPS, modo dios, teletransportes (Santuario, Pilón, Cristal),
  guardar y reiniciar (dos pulsaciones). Arriba, FPS, maná, Pilón, capa, fragmentos y bolsa en vivo. Se quita el
  texto "DEBUG 1-5…" de abajo a la izquierda; las teclas viejas siguen en silencio.
- **Opciones** (`ui/options_menu.gd`, en el título y en Esc): pestañas **Vídeo** (campo de visión 60-110 en vivo,
  también en pausa; pantalla completa, VSync, límite de FPS, FPS), **Audio**, **Controles** (sensibilidad,
  invertir Y, teclas) y **Accesibilidad** (sacudida, reducir destellos, mantener para cargar, números de daño),
  con SÍ/NO junto a cada interruptor y **Restaurar valores**. Un aviso "ESC: MENÚ Y OPCIONES" sale hasta que se
  abre el menú. Las llamas de las manos y la capa de magia siguen al FOV.
- **Tutorial que guía** (`core/guidance.gd`, `ui/objective_guide.gd`, `data/ui/guidance.tres`):
  - "[F] RECOGER" sale entero las 4 primeras veces, luego sólo una tecla pequeña y a las 20 desaparece (igual en la
    trituradora, la palanca, el Grimorio y "bolsa llena"); lo aprendido se guarda (`Progression.learned`).
  - Un rombo que gira sobre el objetivo, con la distancia, y una flecha en el borde si no se ve; en lo urgente,
    estela de chispas por el suelo y columna de luz. Lleva al cristal (si no se ve), al pedacito más cercano, a la
    trituradora con la bolsa llena o a la palanca olvidada (no si hay familiares recolectores), y al Santuario con
    una mejora asequible que no has visto (las vistas se guardan, `Progression.seen_upgrades`). Sustituye a los
    marcadores sueltos de la trituradora y de "¡MEJORA!".
- **Balance final** (`tools/balance_sim.py`, propuesta "ritmo" con lo mejor de las otras tres, elegida por dos
  jueces):
  - Jugador normal **~142 min**, eficiente ~105. Ningún hueco de más de 3 min sin poder comprar (máximo 169 s), 0,6 %
    del maná sin gastar y el Pilón lleno con el cristal al 95 %.
  - Desbloqueos (normal): Escarcha 6 min, Envío directo 11, familiar 14, Rayo 25, Tierra 45, Pureza 61, Resonancia
    del Pilón 62, Arcano 87.
  - Épocas: Bola de Fuego 0-25 min, Lanza Cargada 26-56, Meteoro 57-88, Eco de Fuego 89-107 y Resonancia Arcana al
    final; ninguna vuelve atrás.
  - Cambios de reglas: la Bola de Fuego se enfría en 2,5 s; Tierra y Arcano sueltos son lentos y pesados (su fuerza
    está en las combinaciones); Pureza con 12 niveles de +8 %, más niveles de Canalización, Resonancia,
    Telequinesis y Resonancia del Pilón; el familiar lleva como mucho 6; las venas sueltan menos Resonantes.
  - La primera mejora sigue a los ~67 s (la fija el tutorial: Chispa 0 y Potencia 1 a 5).

**Pruebas**: nuevas `debug_menu_smoke` y `settings_smoke`; `tutorial_smoke` comprueba la regla de la F y cada
objetivo de la guía. Todas en verde.

## 2026-11-18 · Texto que se lee, fuego con color y un día que empieza de día

**Qué hay nuevo** (revisión de lo anterior y lo que pidió el equipo)

- **Fuente nueva**: Fusion Pixel 10 y 12 px (con minúsculas, tildes, ñ, ¡ y ¿) en todo el HUD, el tutorial, el
  Grimorio, el Libro, los menús y la pantalla de carga, a través de `UiFonts`. Cada píxel de la letra cae en un
  píxel del juego; las mayúsculas pasan de 5 a 7-9 px. Las barras y el interruptor de Opciones se dibujan en
  píxeles.
- **Fuego**: 5 capas saturadas (borde rojo oscuro, rojo, naranja, amarillo y núcleo blanco pequeño) en vez del
  interior color crema. El anillo de choque de los impactos ya no funde la pantalla a blanco (`hd_ring` `cover`).
- **Carga por etapas**: el círculo del blanco de Meteoro, Trueno y Lluvia sale desde el principio de la carga;
  con pocas etapas los anillos se abren por fuera del orbe y la onda final queda contenida.
- **Día y noche**: el sol sale al amanecer de verdad (antes la partida empezaba con luz de luna bajo un cielo de
  día) y las cascadas de sombra están afinadas.

**Pruebas**: todas en verde.

## 2026-11-18 · Fuego nuevo, meteorito de verdad, carga por etapas y suelo sin rayas

**Qué hay nuevo** (lo que pidió el equipo al probar)

- **Fuego por capas** (`fx/hd/hd_fire.gdshader`): borde rojo oscuro, rojo, naranja y amarillo con un núcleo
  blanco pequeño (lo único que brilla). Ya no se corta en línea recta arriba (se apaga antes del borde del quad),
  las lenguas salen en la dirección del movimiento y el humo tiene volumen sin ser una mancha gris. Los halos de
  fuego tiñen el fondo en vez de quemarlo a blanco (`hd_glow` `cover`). La Bola de Fuego entre las manos va más
  baja y compacta y no tapa la mira; en vuelo sus llamas van hacia arriba.
- **Meteorito** (Chispa + Tierra): una roca que gira con grietas de lava (`MeteorRock`), cola de cometa, humo y
  gotas de lava; entra alto sobre el cristal y de lado (`SkyPath`, comprobando que no atraviesa el cristal),
  acelera al caer, destella en el cielo con un tintineo, silba y revienta con bola de fuego, onda, polvo,
  escombros, cráter que brilla y un estruendo grave (`tools/sfx_meteor.py`).
- **Carga por etapas** (`spells/charge_stages.gd`, `player/charge_feedback.gd`): al juntar las manos la carga va
  por escalones, un círculo mágico por escalón (`BalanceConfig.charge_stages_by_level`: 1 a nivel 2, 5 a nivel
  10). Cada escalón suena (campana de cristal más aguda cada vez; el último, un acorde de "máxima potencia"),
  destella, da un golpe de cámara con pulso de FOV, las manos retroceden y brillan y se enciende un rombo bajo la
  mira. El daño va por el último escalón completado; el tiempo de más de una carga larga sale de la recarga.
  Cancelar (pausa, Grimorio, Libro, perder el foco) no gasta la recarga.
- **Suelo sin rayas ni parpadeo**: las sombras del sol tenían "acné" con el sol alto (el suelo se sombreaba a sí
  mismo y, con la sacudida de cámara de cada hechizo, casi la mitad de sus píxeles cambiaban cada fotograma) y
  "pancaking" al amanecer (todo el valle negro). Arreglado con `shadow_reverse_cull_face` y sin pancake
  (`DayNight._setup_sun_shadows`).

**Pruebas**: nuevas `charge_stages_smoke` y `meteor_smoke`; laboratorio de fuego en `tests/vfx_gallery/fire_lab`.
Todas en verde.

## 2026-11-17 · Venas Resonantes, la rama del Pilón y un valle que celebra

**Qué hay nuevo** (GDD 6, 6.1, 4.2 y 7; oleada 1 del GDD)

- **Venas Resonantes**: en la capa de las venas cada lado del cristal es débil a un elemento (el mismo que pinta
  su color). Golpearlo con ese elemento, o con una combinación que lo lleve, hace **x2 de daño**, enciende la veta
  con chispas, rayos y una campana propia y suelta **Fragmentos Resonantes** (valen 125, como 5 grandes, y
  brillan con el color de su vena). Si fallas el elemento, te dice a cuál es débil.
- **Rama del Pilón**:
  - **Pureza**: cada fragmento entregado da x1,25 de maná por nivel.
  - **Resonancia del Pilón**: el Pilón se carga y dispara un rayo al cristal, más fuerte cuanto más lleno.
- **Hitos del Pilón** (10, 25, 50, 75 y 100 %): columna de luz, coro y campanas, una vez cada uno, y el valle
  cambia: auroras de maná de noche, faroles en la aldea, banderas en el castillo y campanarios que brillan.
- Ajustes al juntarlo con el balance nuevo:
  - Los Resonantes de una vena valen **la mitad del daño del golpe**. Si no llega a uno entero, sale uno con esa
    probabilidad. Antes eran siempre 2: una chispa de 20 de daño daba 250 de maná.
  - La Pureza sube **sólo el maná**. El Pilón suma el valor real de lo entregado, así que sigue yendo con el
    cristal.
  - Los golpes de los familiares y del rayo del Pilón no cuentan como del jugador (racha, cámara, mirilla,
    levitación, avisos).
  - Una geoda vuelve a soltar fragmentos grandes (con los tamaños nuevos iba a soltar 8 pedruscos de 500).
  - Las geodas pasan a `crystal/crystal_geodes.gd`.

**Pruebas**: nueva `tests/smoke/veins_pylon_smoke.gd` (venas, Pureza, hitos y rayo del Pilón). Todas en verde.

## 2026-11-17 · Familiares: buhitos que recogen, trituran y lanzan chispas

**Qué hay nuevo** (GDD 2.2, 4.3 y 7: "familiares que recogen, entregan o lanzan"; oleada 1 del GDD)

- **Jaula de Familiares** detrás del Pilón: una pajarera con perchas en espiral, cúpula dorada y un cristal que
  late; aparece con salto, estrellas y sonido al comprar el primer familiar.
- **Familiar recolector** (hasta 4): buhitos de luz que buscan fragmentos sueltos por todo el claro, cargan
  hasta 3 (uno más por nivel de **Alas ligeras**), los echan a la tolva y tiran de la palanca. Es el primer paso
  de la entrega automática del GDD.
- **Familiar hechicero** (hasta 2): revolotea a los lados de la mira, abre su círculo mágico y lanza chispas
  reales al cristal (no cuentan para la racha ni sacuden la cámara).
- Mejoras nuevas en la constelación del Mago: Familiar (1-4), Alas ligeras (3) y Familiar hechicero (2).
- Revisión: los últimos cristales de la tolva ya no se quedan para siempre, un familiar no se lleva un
  fragmento reciclado, el familiar comprado con el Grimorio abierto aparece al cerrarlo delante del mago y los
  búhos se leen bien contra el cristal.

**Pruebas**: nueva `tests/smoke/familiars_smoke.gd`.

## 2026-11-17 · Balance: el Pilón va con el cristal, piezas más grandes y cada elemento nuevo manda

**Qué hay nuevo** (pedido del equipo: "de ahí en adelante debes balancearlo para hacerlo divertido con buena
progresión, dopamina y gratificante")

- **Simulador de balance** (`tools/balance_sim.py`): juega la partida entera con los datos reales y dos jugadores
  (eficiente y normal) y dice cuánto dura, cómo va el Pilón, cada cuánto se compra algo y para qué se ahorraba.
  Antes del cambio: la Chispa sola a nivel 10 (960 de daño cada 0,1 s) rompía el cristal en 40 minutos, el
  Pilón se quedaba en el 47 % y había ratos de 5 minutos sin poder comprar nada.
- **Los fragmentos valen lo que arranca el golpe**: el maná que da el cristal es la esencia que pierde, así que
  el Pilón y el cristal avanzan juntos. Cuanto más fuerte el golpe, **más grandes las piezas**: Astilla (1),
  Fragmento (5), Fragmento grande (25) y dos nuevas, **Bloque de cristal (100)** y **Pedrusco de maná (500)**. Más
  daño también significa menos viajes, porque la bolsa cuenta piezas.
- **Curva de niveles nueva**: todos los elementos crecen igual por nivel (x1,38) con su propio tamaño (Chispa <
  Escarcha < Rayo < Tierra < Arcano). Al despertar un elemento empieza flojo, pero sus primeros niveles son
  baratos y en pocos minutos se pone por delante.
- **Cada combinación nueva supera a las viejas**: el daño de cada una va con lo que tarda (carga + enfriamiento)
  y sube con cada generación (fuego y hielo < rayo < tierra < arcano). El final lo mandan el Eco de Hielo, la
  Resonancia Arcana y el Terremoto, y ya no el Choque Térmico.
- **Precios** repartidos para que en la primera hora casi siempre haya algo que comprar en menos de un minuto;
  la bolsa empieza en 5 (luego 15, 40 y 100); tras el tutorial la Chispa hace 2 y juntar las manos, 11.
- El maná ya no se corta si el Pilón se llena antes que el cristal.

**Cómo queda (simulador)**: jugador normal, unos 110 min hasta el Núcleo con el Pilón al 97 %; eficiente, unos 80
min. Faltan por sumar los familiares y la rama del Pilón (oleada 1 del GDD), que alargarán la mitad de la partida
hacia las 2 a 3 horas del GDD.

**Pruebas**: `progression_smoke` comprueba que los fragmentos de un golpe valen su daño; `loop_smoke`,
`tutorial_smoke` y `progression_smoke` siguen la bolsa y los daños nuevos. Todas en verde.

## 2026-11-17 · El Arcano: el quinto elemento, sus ecos y la Gravedad

**Qué hay nuevo** (GDD 5.1 y 5.2, oleada 1 del GDD)

- **Arcano**, el quinto elemento: llama violeta y rosa con cometas que orbitan. Cada disparo deja **ecos
  fantasma** que vuelven a golpear el mismo punto (1 eco; 2 a nivel 3, 3 a nivel 6, 4 a nivel 9) y suben de
  tono, y da +6 % de golpe resonante. Se despierta en su constelación (tras la Tierra) y tiene su Potencia hasta
  nivel 10.
- **Cinco combinaciones nuevas**, todas en el Libro (B) con su acertijo:
  - **Eco de Fuego**, **Eco de Hielo** y **Eco del Trueno**: sale el hechizo y, tras él, sus copias fantasma
    brotan de círculos arcanos y vuelven a golpear donde mires.
  - **Gravedad** (Arcano + Tierra): un pozo que se traga en espiral todos los fragmentos sueltos del valle; a la
    bolsa si caben y, si no, a la tolva.
  - **Resonancia Arcana** (Arcano + Arcano): el cristal entero vibra y durante 5 s todo golpe es resonante.
- El HUD junta las recogidas seguidas en un solo número. Textos en español e inglés.
- Revisión: la Resonancia Arcana y los saltos del Rayo sólo sueltan fragmentos donde el cristal cede (antes
  salían del Núcleo sin excavar nada), los ecos resonantes ya no destellan toda la pantalla y los sellos del
  pozo de Gravedad ya no forman un disco blanco al abrirse. Captura: `docs/capturas/gravedad.png`.

**Pruebas**: nueva `tests/smoke/arcane_smoke.gd`; `combos_smoke` cubre ya los 5 elementos y las 15 parejas.

## 2026-11-17 · Tutorial exprés: empiezas siendo una deshonra de mago

**Qué hay nuevo** (pedido del equipo: "al inicio el tutorial muy rápido... que salga una chispa con un sonido muy
suave y se apague como si fueras una deshonra de mago... junta los hechizos y al juntarlos sigue siendo terrible
pero al menos le haces 1 punto de daño... con unos 5 ya puedes comprar la primera mejora que te hace hacer 2")

- **Tutorial en un panel arriba** (`ui/tutorial.gd`), que avanza con lo que pasa de verdad en el juego y empieza al
  abrir la puerta de la casucha. Lleva un ratón pixel art con el botón que toca parpadeando, o la tecla F:
  1. **Clic izquierdo**: sale una chispita temblorosa, suena muy flojito y se apaga contra el cristal con un
     "clink": 0 de daño.
  2. **Clic derecho**: la otra mano, igual de lamentable ("...NI UN RASGUÑO.").
  3. **Los dos clics a la vez**: la primera combinación sigue siendo terrible, pero hace **1 de daño** y suelta un
     pedacito ("¡1 DE DAÑO! ¡CAYÓ UN PEDACITO!").
  4. Recogerlo con F, 5. llevarlo a la trituradora, 6. juntar **5 de maná**, 7. inscribir en el Santuario la
     primera mejora, **Potencia**, con la que la magia ya hace **2 de daño** ("¡AHORA SÍ ERES UN MAGO! (CASI)").
- El paso del tutorial se guarda; las partidas que ya habían empezado no lo ven.
- **Primeros números**: la Chispa de nivel 1 hace 0 de daño (las combinaciones de dos manos sin daño hacen 1); la
  Potencia empieza en "Chispita" y cuesta 5; la primera Bolsa pasa a 12. Cada golpe da tanta esencia como daño
  hace, así que el primer golpe de 1 siempre suelta su pedacito.
- El panel se ajusta al ancho del texto en cada idioma; textos traducidos al inglés.

**Pruebas**: nueva `tests/smoke/tutorial_smoke.gd` (todo el recorrido: chispas sin daño, combinación de 1,
recoger, triturar, juntar 5 y comprar). `progression_smoke` y `loop_smoke` siguen los costes nuevos. Todas en
verde.

## 2026-11-17 · Rayo, Tierra y diez combinaciones para descubrir (Meteoro, Trueno...)

**Qué hay nuevo** (pedidos del equipo: "que las combinaciones sean entretenidas de descubrir", "un meteoro desde
arriba cargando fuego con tierra con círculos mágicos hacia abajo, tipo Megumin", "lo mismo con un trueno",
"que se vean espectaculares manteniendo la calidad")

- **Dos elementos nuevos del GDD**: **Rayo** (casi instantáneo; se ve el rayo de la mano al blanco y salta a
  otro punto del cristal) y **Tierra** (roca fundida, lenta y pesada; fragmentos un tamaño más grandes). Se
  despiertan en sus constelaciones (250 y 500 de maná, tras la Escarcha) y tienen su Potencia hasta nivel 10.
- **Una combinación por cada pareja** (diez), cada una con su manera de llegar al cristal:
  - **Meteoro** (Chispa + Tierra): al cargar se abren círculos mágicos encima del blanco, uno sobre otro por el
    camino de la caída; al soltar, una roca ardiendo cae del cielo atravesándolos y abre un cráter enorme (doble
    estallido, tormenta de rayos, fuego que queda).
  - **Juicio del Trueno** (Rayo + Rayo): círculos en el cielo y tres descargas seguidas que bajan del cielo al
    blanco; luego el rayo salta a cuatro puntos de alrededor.
  - **Lluvia de Estalactitas** (Tierra + Escarcha): un círculo en el cielo y 14 estalactitas que caen escalonadas
    sobre la zona.
  - **Lanza de Hielo** (Escarcha + Escarcha): perfora un túnel de 7 m y deja sus paredes congeladas.
  - **Lanza Cargada** (Escarcha + Rayo): perfora 11 m, con chispas que saltan por el túnel y fragmentos mayores.
  - **Haz de Plasma** (Chispa + Rayo): un haz continuo de 1,6 s que sigue la mirilla (se barre el cristal).
  - **Terremoto** (Tierra + Tierra): una onda corre por el suelo hasta la base del cristal y la revienta.
  - **Magnetismo** (Tierra + Rayo): utilidad; atrae a la bolsa los fragmentos de 45 m a la redonda.
  - Bola de Fuego y Choque Térmico, como antes.
- **Reacciones** que se descubren jugando: **Explosión de Vapor** (fuego sobre cristal congelado: +50 % y lluvia
  de fragmentos) y **Temple** (escarcha sobre cristal ardiendo: se parte en fragmentos grandes).
- **Libro de Combinaciones** (tecla **B**): las 12 entradas con sus iconos de elementos; lo descubierto con
  nombre, cómo se lanza y qué hace; lo que no, como "???" con un **acertijo** de pista ("El fuego solo vuela.
  Dale un cuerpo de piedra y caerá del cielo."); lo que pide un elemento dormido, con candado. Contador de
  descubiertas y aviso al despertar un elemento ("júntalo con los otros").
- El aviso de combinación nueva dice cuántas llevas ("3 / 12 · B LIBRO").
- Los círculos mágicos nunca son más finos que píxel y medio en pantalla (los grandes del cielo no se pierden).
- Datos generados con `tools/gen_spells.py` (aspectos, elementos y recetas) y sonidos con `tools/sfx_combos.py`
  (rayo, roca, trueno, meteoro cayendo y estallando, terremoto, magnetismo, lanza, plasma, cargas del cielo).
- `MotherCrystal` delega los efectos de las combinaciones en `CrystalCombos` y los túneles de demo en
  `CrystalDemo` (el archivo pasaba de 1.000 líneas).

**Capturas**: `docs/capturas/meteoro.gif`, `docs/capturas/meteoro_circulos.png`, `docs/capturas/trueno.gif`,
`docs/capturas/libro_combinaciones.png`, `docs/capturas/haz_plasma.png`, `docs/capturas/estalactitas.png`.

**Cómo se probó**: nuevo `combos_smoke` (cada pareja de elementos tiene una combinación; las reacciones no se
lanzan; las diez se lanzan de verdad contra el cristal, se descubren y quitan esencia) y el resto de tests en verde.

**Pendiente**: oscurecer el cielo mientras se cargan los hechizos del cielo; Arcano y las combinaciones triples
(Tormenta Elemental, Gran Convergencia); variantes por forma de lanzar (en el aire, sobrecarga).

## 2026-11-17 · Hechizos hasta nivel 10 y círculos mágicos

**Qué hay nuevo** (pedido del equipo: "que los hechizos lleguen a nivel 10 y que desde ahí, según el tipo, pasen
cosas; por ejemplo, a la Bola de Fuego que se carga le salen círculos mágicos cada vez más grandes, girando y con
runas, hacia donde la vas a lanzar")

- **Todos los hechizos llegan a nivel 10.** Chispa y Escarcha completan sus niveles a partir del último escrito
  (`ElementDef.ensure_levels`): cada nivel dobla el daño y es algo más rápido, grande y de más área; el color tira
  hacia el violeta arcano. Nombres nuevos (Corona solar, Llama arcana, Supernova, Fuego primigenio, Sol del mago;
  Glaciar ... Era glacial). Las Potencias de Chispa, Escarcha y Bola de Fuego suben a 9 niveles y el Choque Térmico
  estrena la suya (Choque profundo). Los niveles 6 a 10 cuestan 5.000 / 10.000 / 20.000 / 40.000 / 75.000.
- **Desde el nivel 6, efectos según el tipo de hechizo** (`spells/vfx/magic_circles.gd`, `fx/hd/hd_magic_circle.gdshader`):
  - **De carga** (Bola de Fuego, Choque Térmico): mientras cargas se abren `nivel - 5` círculos mágicos (hasta 5 a
    nivel 10) que aparecen uno a uno con la carga, dibujándose en barrido; se alinean desde las manos hacia donde
    apuntas, cada uno más grande, girando en sentidos alternos, con anillos, marcas, una banda de runas inventadas,
    un hexagrama y un sello. Al lanzar, destellan en blanco y se abren mientras el hechizo los cruza.
  - **De toque** (Chispa, Escarcha): cada disparo sale por círculos de runas que giran rápido en la mano (uno a
    nivel 6, dos a nivel 8, tres a nivel 10).
- Con mucha cadencia el cristal ya no encadena estallidos HD (como mucho uno cada 0,12 s salvo resonantes y
  combinados): a nivel alto la pantalla se quedaba en blanco.
- Demo: `--spell-level=N` pone todos los hechizos a nivel N.

**Capturas**: `docs/capturas/bola_de_fuego_nivel10.gif` (carga a nivel 10 y lanzamiento),
`docs/capturas/circulos_magicos.png`.

**Cómo se probó**: nuevo `spell_levels_smoke` (Chispa y Escarcha llegan a 10 con daño creciente, las Potencias a 10,
los círculos salen según nivel y carga, destellan y se apagan al lanzar, círculos de toque) y el resto en verde.

**Pendiente**: a nivel 5 o más, de cerca, la magia sigue siendo muy blanca (ya pasaba antes); toca una pasada de
brillo. Más efectos de nivel alto por tipo (p. ej. los combinados de mantener cuando existan).

## 2026-11-17 · Hechizos que crecen y levitación hasta la punta del cristal

**Qué hay nuevo** (pedidos del equipo: "que todos los hechizos tengan mejoras para hacerlos más grandes; en la mano
siempre el mismo tamaño, pero al salir deben crecer" y "sí" a poder llegar a la punta levitando)

- **Mejoras de Tamaño para cada hechizo**: Chispa enorme y Bola colosal (constelación de la Chispa), Granizo
  gigante y Choque descomunal (constelación de la Escarcha). Cuatro niveles: x1,35 / x1,75 / x2,2 / x2,8.
  - En la mano no cambian; al salir **crecen en el primer tercio del vuelo** hasta su tamaño (orbe, estela y luz).
  - Al llegar todo es más grande: estallido, onda, grieta, explosión en área, quemadura, zona helada o quebradiza
    y el cráter (más ancho), y sueltan más fragmentos (+60 % del aumento). El daño sube la mitad del aumento.
- **Levitación hasta 6 niveles**: 1,6 / 3 / 5 / 8 / 12 / 18 s de vuelo.
- **Impulso del cristal** (pide Levitación): cada golpe que llega al cristal mientras estás en el aire devuelve
  0,25 / 0,45 / 0,7 s de carga (la barra destella en dorado). Golpeando sin parar se sube hasta la punta.
- Iconos nuevos y textos en español e inglés.

**Capturas**: `docs/capturas/hechizo_grande.png` (Chispa a x2,8).

**Cómo se probó**: `movement_smoke` amplía con el Impulso del cristal (un golpe en el aire recarga) y una caída de
20 m sin daño; el resto de tests en verde. Render: Chispa a tamaño x2,8 en vuelo y estallando; páginas de la Chispa
y la Escarcha con las estrellas nuevas.

## 2026-11-17 · Mejoras de movimiento: doble salto y levitación

**Qué hay nuevo** (pedido del equipo: "mejoras de movimiento, doble salto y después levitar como un jetpack con
carga, sin daño por caída")

- **Doble salto** (constelación del Mago, 60 de maná): un segundo impulso en el aire, con estallido de chispas bajo
  los pies y un "fuuum" con dos notas que suben. De 1,5 m a ~3,5 m de altura.
- **Levitación** (pide el doble salto; 250 / 900 / 3.000 de maná): tras el doble salto, mantener ESPACIO sube
  flotando mientras dure la carga (1,6 / 3 / 5 s; con 3 s se pasan los 15 m). Chorro de magia bajo los pies, un
  zumbido encantado que se vuelve más agudo cuando queda poca carga y un "pff, pff" al agotarse. Se controla
  mejor el movimiento en el aire mientras levitas. La carga se recarga entera en ~1 s de suelo.
- **Barra de carga** bajo la mirilla (sólo mientras vuelas o recargas): cian, rosa al final y parpadea cuando se
  acaba.
- **Sin daño por caída**: caer de cualquier altura sólo da el golpe de cámara y el sonido de aterrizar.
- Iconos nuevos en el Grimorio, textos en español e inglés y sonidos con `tools/sfx_move.py`. Demo: `--up=id:nivel`
  (mejoras ya compradas) y `--fly=s` (salta, doble salto y levita).

**Cómo se probó**: nuevo `movement_smoke` (sin mejoras un solo salto; con doble salto se sube más; levitando se
sigue subiendo y se gasta la carga; en el suelo se recarga; se aterriza sin problema) y el resto de tests: OK.
Render: vuelo sobre el valle con la barra y el chorro (`docs/capturas/levitacion.png`); página del Mago con las
dos estrellas nuevas.

## 2026-11-17 · Un cristal aún más grande y se empieza dentro de la casucha

**Qué hay nuevo** (pedidos del equipo: "el cristal debe ser más grande aún" y "partir dentro de una casucha mágica
para que al abrir la puerta veas el cristal, no antes")

- **Cristal de 108 m** (antes 63): la misma forma a escala 1,7, con una base de ~75 m que se apoya en el suelo
  (ya no hay cristal enterrado que contara esencia sin poder excavarse). Celdas de 0,8 m; 40 geodas; capas más
  gruesas (Manto desde 2,2 m, Venas desde 6 m, Corazón desde 10,5 m) y Núcleo más grande. Con tanto volumen,
  cada golpe arranca más: la primera chispa ya deja una muesca de ~1 m.
- **Valle más grande**: claro de 100 m de radio, Pilón y Santuario a ~70 m del centro, bosque y aldea más lejos,
  niebla y sombras hasta más distancia.
- **La casucha del aprendiz**: se empieza dentro, mirando a la puerta. Cama, mesa con el libro abierto y una vela,
  estante de pociones y libros, caldero verde que borbotea, chimenea encendida, alfombra, escoba y cristalitos
  colgando; fuego y velas que parpadean, chisporroteo y burbujas de fondo y la música amortiguada, "desde dentro".
  Sin ventanas hacia el cristal: el HUD tampoco enseña aún la esencia ni el Pilón.
- **La revelación**: junto a la puerta, "[F] ABRIR LA PUERTA". Pestillo, crujido de bisagra, ráfaga de viento, la
  puerta se abre hacia fuera, la música se abre y suena un acorde de cristal que crece: aparece el Cristal Madre
  ("EL CRISTAL MADRE"). La puerta queda abierta en la partida guardada.
- Sonidos nuevos con `tools/sfx_hut.py`. Demo: `--hut` (empezar dentro), `--open-door=s`.

**Capturas**: `docs/capturas/casucha.png`, `docs/capturas/puerta_abierta.png`, `docs/capturas/casucha_fuera.png`,
`docs/capturas/cristal_gigante.png`.

**Cómo se probó**: todos los tests (incluido `crystal_volume_smoke` con el volumen nuevo, 3,7 M de puntos) en verde;
`gdlint` y `gdformat` limpios. Render: dentro de la casucha, la puerta abriéndose, la casucha por fuera y el
cristal desde la puerta.

**Pendiente**: animar el momento de la revelación con la cámara (ahora es la puerta, el sonido y el aviso); la casucha
aún no tiene usos (dormir para pasar la noche, guardar objetos...).

## 2026-11-17 · El Cristal Madre se rompe de verdad y se entra en él por capas

**Qué hay nuevo** (pedido del equipo: "destruible de verdad de a poco, y que las capas sean entrar en el cristal")

- **El cristal es un volumen que se excava.** Cada golpe arranca un trozo del tamaño de su daño: la chispita
  inicial hace una muesca; los hechizos fuertes, cráteres. La malla se rehace al momento por trozos (en otros
  hilos, sin tirones) y la colisión también: **se puede entrar caminando** en lo excavado.
- **Mucho más grande y con otra forma**: un racimo de 63 m (punta principal hexagonal, 8 puntas secundarias,
  racimos al pie y un zócalo ancho que se puede excavar a pie de suelo). Por fuera, placas de cristal, estrías y
  escarcha que centellea. El claro se ha abierto: Pilón y Santuario a ~50 m, el bosque más lejos.
- **Las capas están dentro, por profundidad**: Corteza (los primeros 1,6 m), Manto Geódico (motas de amatista),
  Venas Resonantes (vetas que brillan con el color de cada elemento según el lado), Corazón Cristalino (blanco
  y luminoso) y el Núcleo violeta en la base. Lo excavado se ve "por dentro": más oscuro, centelleante y las capas
  hondas brillan solas. "NUEVA CAPA" la primera vez que llegas a cada una; el HUD dice en qué capa golpeas.
- **Reglas por capa (GDD 6)**: el Corazón sólo cede ante combinaciones (Bola de Fuego, Choque Térmico) y el Núcleo
  no cede todavía; el golpe rebota con un "clonk" y un aviso.
- **Geodas de verdad**: 26 bolsas huecas tapizadas de amatista escondidas en el Manto. Al excavar hasta una se
  abre ("¡UNA GEODA!") y se ve la geoda brillando dentro; un golpe la revienta en 8 fragmentos grandes.
- **La esencia es el cristal que queda**: cada capa tiene su densidad (más dura cuanto más dentro) para que el
  1.000.000 se reparta como en el GDD (Corteza 10 %, Manto 35 %, Venas 35 %, Corazón 19 %, Núcleo 1 %).
- Los fragmentos salen con el color de la capa de la que vienen. El fuego que queda ardiendo también excava.
- Los destellos de la magia ya no se ven a través de las paredes del cristal.
- La excavación se guarda y se recupera con la partida. Demo: `--layer=N`, `--geode`, `--dig=N`.

**Capturas**: `docs/capturas/cristal_gigante.png`, `docs/capturas/tunel_capas.png` (túnel por Manto y Venas hasta
el Corazón), `docs/capturas/geoda_abierta.png`.

**Cómo se probó**

- Tests: los de siempre y el nuevo `crystal_volume_smoke` (reparte 1.000.000 entre capas, se excava y quita
  esencia, la prueba en seco no toca nada, el Núcleo no cede, malla por trozos, guardar y cargar): OK.
  `gdlint` y `gdformat` limpios.
- Golpes repetidos en un punto: cada uno quita ≈ su daño en esencia hasta llegar al Corazón, donde rebotan.
  Geoda: túnel, aviso, golpe y 8 fragmentos grandes. Coste de excavar: 0,2 ms (daño 1) a 2 ms (daño 150).
- Render: cristal desde el inicio, título, túnel por dentro, geoda abierta.

**Pendiente**

- Puntas que se caen enteras al cortarles la base (islas sueltas).
- Mecánica propia de las Venas Resonantes (cada vena, débil a su elemento).
- Golpes enormes del final (miles de daño) cuestan ~20 ms: pasar la excavación a un hilo.
- Ajustar el balance con el simulador: ahora se puede hacer un túnel hasta el Corazón con relativamente poco.

## 2026-11-17 · Español e inglés, título con humor y su propia música

**Qué hay nuevo**

- **Idiomas**: todo el juego en **español e inglés** (menús, HUD, Grimorio, mejoras, capas, avisos y frases del
  título). Se elige en *Opciones → Idioma* y cambia al momento; la primera vez se usa el idioma del sistema.
  **Añadir otro idioma es añadir una columna** a `game/localization/strings.csv`: el juego carga todos los que haya
  (ver `game/localization/README.md`). `tools/extract_strings.py` añade al CSV los textos nuevos del código.
- **Título gracioso**: "CAN YOU / DESTROY IT" con las letras ondulando y un brillo que las recorre, y un **"?" de
  cristal gigante** que flota y destella. Si le haces clic se queja ("¡EH!", "¡OYE, QUE DUELE!"...), se agrieta y al
  quinto golpe estalla en esquirlas y se convierte en "!" (luego se recompone). Debajo rotan frases con humor
  ("SPOILER: PROBABLEMENTE.", "RECOMENDADO POR 9 DE CADA 10 MAGOS SIN CEJAS."...).
- **Música del título**: un vals mágico a 3/4 (caja de música, arpa, flauta, coro y celesta, 40 s en bucle) cuya
  melodía se queda "colgada" como una pregunta. Al empezar a jugar se funde con la música del valle.
- Pruebas sin tocar las opciones: `-- --lang en`.

**Capturas**: `docs/capturas/titulo.png` (español), `docs/capturas/titulo_en.png` y `docs/capturas/grimorio_en.png`.

**Cómo se probó**

- Tests: `progression_smoke`, `combine_input_smoke`, `loop_smoke`, `grimoire_click_smoke`, `hit_stop_smoke`,
  `music_layers_smoke` y el nuevo `localization_smoke` (idiomas completos y con los mismos `%d`/`%s`): OK.
  `gdlint` y `gdformat` limpios.
- Cambio de idioma en vivo desde Opciones (menú, HUD y pistas pasan a inglés); render del título y del Grimorio en
  inglés.

**Pendiente**

- Revisión del inglés por un hablante nativo.

## 2026-11-17 · Pasada de calidad: título y pausa, capas del cristal, geodas y entrega más vistosa

**Qué hay nuevo**

- **Pantalla de título** sobre el valle vivo (logo, Continuar, Nueva partida, Opciones, Salir) y **pausa con Esc**
  (Reanudar, Opciones, Guardar y salir; congela el juego). **Opciones**: volumen general, música, efectos y
  ambiente, sensibilidad del ratón, sacudida de cámara y pantalla completa (se guardan en `settings.cfg`).
- **Entrega más lenta y vistosa** (pedido del equipo): cada cristal sale de las manos en abanico con su propio arco,
  altura y giro, cae en un punto distinto del borde de la tolva y resbala hacia dentro; ya no se apelotonan. Echar y
  triturar van más despacio; el montón de la tolva son agujas finas.
- **Sonidos que ya no se acoplan** (pedido del equipo): tintineos de la tolva, crujidos, gotas del Pilón y golpes al
  cristal con separación mínima, menos voces a la vez y menos volumen.
- **Capas del cristal** (GDD 6): Corteza, Manto Geódico, Venas Resonantes, Corazón Cristalino y Núcleo, con su
  paleta (también en los fragmentos), tono del golpe y transición (tormenta de rayos, retumbe, aviso "NUEVA CAPA").
  El HUD dice en qué capa estás.
- **Geodas** en el Manto Geódico: racimos violetas que laten en la superficie; un golpe cerca las revienta en ocho
  fragmentos grandes ("¡GEODA!") y reaparecen en otro sitio.
- **Mejoras nuevas del Mago**: Engranajes (trituradora más rápida) y Envío directo (lo recogido vuela solo a la
  tolva; pide Telequinesis).
- **Ritmo**: la bolsa empieza en 3 (10, 30, 100) para que, con el Pilón a 30 m, la primera mejora llegue en menos
  de 30 s. La luz del proyectil ya no tiñe el suelo junto al mago.
- Debug: L salta de capa; demo `--layer=N`.

**Capturas**: `docs/capturas/entrega_trituradora.gif`, `docs/capturas/titulo.png`, `docs/capturas/manto_geodico.png`.

**Cómo se probó**

- Tests: `progression_smoke`, `combine_input_smoke`, `loop_smoke` (bolsa de 3, tolva, palanca, salto; con y sin
  ventana), `grimoire_click_smoke`, `hit_stop_smoke`, `music_layers_smoke`: OK. `gdlint` y `gdformat` limpios.
- Render: título, entrega en abanico, trituración, capa Manto Geódico con geodas.

**Pendiente**

- Escuchar el conjunto de sonidos con oídos humanos y ajustar volúmenes finos.
- Venas Resonantes (débiles a un elemento) y Corazón Cristalino (sólo combinaciones) aún sin su mecánica propia.
- Simulador de balance (dev guidelines 8).

## 2026-11-17 · Trituradora para entregar, golpes al cristal variados y el cristal que reacciona

**Qué hay nuevo**

- **Entregar ya no es automático: trituradora** junto al Pilón (`pylon/crystal_crusher.gd`).
  - **Mantén F** junto a la tolva: los cristales salen de tus manos uno a uno, cada vez más deprisa (las manos se
    alternan lanzándolos), caen en la tolva con un tintineo que sube de nota y se amontonan tras su cristal.
  - **Toca F** para tirar de la palanca: la máquina arranca (motor que sube de vueltas), engranajes y rodillos
    girando, vibración, un crujido por cada cristal entre los rodillos con polvo y chispas, el maná viaja brillando
    por la tubería al Pilón (que sube con su gota y su nota) y la trituración acelera; termina con un resoplido de
    vapor por la chimenea y "¡N CRISTALES TRITURADOS!".
  - Sonidos nuevos: tolva, palanca con trinquete, arranque, bucle de maquinaria (motor, engranajes y cadena),
    cuatro crujidos y vapor.
- **Golpes al cristal más variados y menos molestos**: diez sonidos en tres timbres (cuenco, cristal y mazo) con
  ataque suave y cuerpo grave, sin repetir el anterior; más bajos; la racha sube de nota dentro de una octava y
  vuelve a empezar (antes acababa chillando).
- **El cristal reacciona** (capa HD, `fx/hd/crystal_arcs.gd`): rayos de energía cian y violeta que recorren la
  superficie desde cada impacto (más y más largos con la fuerza y la racha; dorados en los resonantes), destellos
  en estrella al golpear y titilando por todo el cristal, chisporroteo eléctrico suave. Cada cierto daño acumulado
  **"¡El cristal se resquebraja!"**: tormenta de rayos que trepa por todo el cristal, destello del corazón,
  retumbe grave, sacudida y una grieta grande que se queda.

**Capturas**: `docs/capturas/trituradora_y_rayos.gif`, `docs/capturas/trituradora.png`.

**Cómo se probó**

- `loop_smoke`: mantener F llena la tolva sin dar maná; la palanca tritura y da el maná (con y sin ventana).
  Resto de tests en verde; `gdlint` y `gdformat` limpios.
- Render fotograma a fotograma: echar cristales acelerando, palanca, trituración, rayos y resquebrajo.

**Pendiente**

- Escuchar los sonidos nuevos con oídos humanos (sobre todo el bucle de maquinaria y los golpes).
- Mejoras para la trituradora (más rápida, tolva más grande) y la telequinesis de entrega directa del GDD.

## 2026-11-17 · Escarcha y Q/E, Grimorio por elementos, día y noche, movimiento y más

**Qué hay nuevo**

- **Arreglo: comprar con clic.** El Grimorio medía 0x0 (anclas sin márgenes) y los clics se iban al mundo. Test
  nuevo `grimoire_click_smoke` (necesita ventana: `xvfb-run`).
- **Un elemento en cada mano (Q / E).** Segundo elemento, la **Escarcha** (3 niveles: Escarcha, Hielo, Ventisca),
  que se despierta en su constelación del Grimorio. Es lenta y **congela** la zona del cristal: los golpes de otros
  elementos allí hacen x2 durante 6 s (escarcha con vetas de hielo en el cristal, aviso "¡CONGELADO! x2").
  **Chispa + Escarcha = Choque Térmico** (combinación nueva por descubrir): deja la zona **quebradiza** y el
  siguiente golpe hace x3 (vapor, grietas al rojo, "¡QUEBRADIZO! x3"). Sin receta (Escarcha + Escarcha), pulsar
  las dos manos lanza ambas. El HUD muestra el elemento de cada mano.
- **Grimorio por elementos**: pestañas Mago, Chispa, Escarcha, Rayo, Tierra y Arcano (Q/E o clic). Mejora nueva
  **Bola de Fuego** (pide haberla descubierto).
- **Subir de nivel se nota**: cada nivel de la Chispa tiene su aspecto (Chispa, Chispa ardiente, Llama, Llama
  mágica, Fuego estelar) y al comprar Potencia las manos se transforman (destello, onda, chispas y acorde).
- **Bola de Fuego más "bola de fuego"**: las llamas se arrastran tras la trayectoria, deja humo y ruge en vuelo;
  quema el cristal (marcas al rojo que se enfrían a hollín) y deja fuego ardiendo que hace daño por quemadura.
- **Movimiento**: Shift corre, Espacio salta (con margen y salto recordado), cabeceo, caída al aterrizar, pasos.
- **Día y noche** (10 min por día): sol y luna, amanecer, atardecer y noche con estrellas; de noche faroles,
  Pilón y Santuario iluminan. **Sonido ambiente**: pájaros de día (coro al amanecer), grillos y búhos de noche,
  repartidos en 3D (`tools/sfx_ambience.py`). Mundo con más contraste (SSAO y ajustes de color).
- **Sin congelaciones**: pantalla de carga que precalienta shaders y partículas (todos los hechizos, impactos,
  quemaduras, entregas) antes de jugar.

**Capturas**: `docs/capturas/magia_hd_dia_noche.gif`, `docs/capturas/bola_de_fuego_noche.png`,
`docs/capturas/atardecer.png`, `docs/capturas/grimorio_elementos.png`.

**Cómo se probó**

- Tests: `progression_smoke` (requisito "recipe:"), `combine_input_smoke` (Q/E, Choque Térmico, sin receta),
  `loop_smoke` (salto), `grimoire_click_smoke` (clic en INSCRIBIR y en pestaña), `hit_stop_smoke`,
  `music_layers_smoke`: OK. `gdlint` y `gdformat` limpios.
- Render fotograma a fotograma: niveles de la Chispa, Bola de Fuego de noche, atardecer, Escarcha y Choque Térmico.

**Pendiente**

- La llama de Escarcha en la mano se lee poco contra el cielo azul; más contraste.
- Medir rendimiento en una GPU real (aquí sólo hay render por software).
- Equilibrar costes y daños (Escarcha, Choque Térmico, quemadura).

## 2026-11-17 · Magia HD (HD-2D), cristal más grande y valle con más detalle

**Qué hay nuevo**

- **Nuevo método para los hechizos: HD-2D.** El valle y las manos siguen en pixel art a 640x360, pero la magia se
  dibuja en una capa aparte a resolución nativa (`fx/hd/magic_layer.gd`) con resplandor HDR y se compone con alfa
  premultiplicado (no se lava sobre el cielo claro). Piezas nuevas en `fx/hd/`:
  - `hd_fire.gdshader`: bola de energía turbulenta (fbm a 60 fps) con lenguas de fuego, núcleo blanco ardiente y
    borde que se vuelve luz; estilo remolino para lo arcano.
  - `hd_glow.gdshader` (halo con rayos), `hd_ring.gdshader` (onda de choque), `hd_trail.gdshader` (estela suave).
  - `HdFx`: brasas suaves, chispas con estela (trails de GPUParticles) y humo.
  - `HdImpact`: destello con rayos, fuego que se hincha y se deshace, onda, chispas, brasas y humo.
  - `SpellOrb` reescrito en HD (misma API): halo, cuerpo de fuego, órbitas suaves, brasas, partículas que se
    arremolinan hacia la Bola de Fuego mientras carga, y estallido con chispas y onda.
- **Bola de Fuego mucho más grande** entre las manos; las manos se tiñen con su luz al cargar.
- **Cristal Madre a escala 2,3** (punta de ~57 m, 30 veces el mago, GDD 4.1). `WorldLayout` reúne las posiciones;
  **Pilón y Santuario más lejos** (~30 m del centro).
- **Valle con más detalle** (`world/valley_details.gd`): caminos de tierra con losas, faroles, hierba y flores,
  rocas, setas, tocones, cristales que brotan del suelo y motas de maná flotando.
- Proyecto: stretch `canvas_items` (antes `viewport`); el mundo vive en `WorldView/WorldViewport`.

**Capturas**: pendientes de grabar en un GIF; ver la sesión.

**Cómo se probó**

- Render Forward+ fotograma a fotograma: llamas en las manos, carga y vuelo de la Bola de Fuego, chispas de nivel
  2 y 5 e impactos; iteración de mezcla (aditivo → premultiplicado), resplandor y rampas de color.
- `progression_smoke`, `combine_input_smoke`, `loop_smoke`: OK. `gdlint` y `gdformat` limpios.

**Pendiente**

- Ciclo de día y noche con sonidos ambientales (pájaros, búhos, grillos), pedido por el equipo.
- Grimorio organizado por elemento (ramas por elemento) y mejora de la Bola de Fuego.
- Mundo menos "lavado": más contraste y profundidad (va con el día y la noche).
- Pulir más los hechizos: distorsión de calor, nivel 5 menos blanquecino, impactos de nivel 1 más legibles.

## 2026-11-17 · Bucle completo jugable y hechizos que resaltan

**Qué hay nuevo**

- **Hechizos que resaltan** (pedido del equipo). La chispa en vuelo ya no es un "+" blanco que se perdía contra el
  cielo: es la misma llama de la mano (`SpellOrb`) de cara a la cámara, con una **estela de fuego** en píxeles sólidos
  (`SpellTrail`), brasas y luz que tiñe el valle; al impactar **estalla** con un fogonazo pixel art
  (`fx/impact_blast.gdshader`) en los colores del hechizo. Cada nivel tiene su aspecto: **Chispa** (1-2), **Llama** (3)
  y **Llama mágica** rosa (4-5), también en las manos. El crepitar al lanzar suena más grave con el nivel y, al
  cargar la Bola de Fuego, las manos tiemblan y el mundo vibra.
- **Bucle completo (M1b)**: golpear → recoger con F → llevar al Pilón → maná → comprar en el Santuario → hechizos
  más fuertes.
  - **Bolsa** con tope (1 al empezar, GDD 8.1). Llena: el fragmento se queda en el suelo y el HUD avisa con sonido.
  - **Pilón de Maná**: columna de vidrio y bronce con el maná líquido subiendo (rosa, violeta, remolinos y burbujas),
    marcas al 10/25/50/75/100 % que se encienden, cristal flotante en la cima y zumbido que crece. Al acercarte, los
    fragmentos salen volando de tus manos con estela, caen dentro con una gota de maná (cada una una nota más alta)
    y la superficie se agita.
  - **Santuario**: templete de tejado azul cobalto con un atril y el Grimorio flotando sobre un orbe arcano. Con
    cada nivel comprado aparece un objeto nuevo con un destello (velas, estantería, bola de cristal, pociones...).
  - **Grimorio de Constelaciones**: libro que sube a pantalla con aleteo de páginas; las mejoras son estrellas que
    crecen con cada nivel y laten en oro si te llega el maná; la página de la derecha se escribe sola con qué hace,
    cómo está ahora y cómo quedará. Al inscribir: acorde mágico, estallido de estrellas y aviso grande
    ("¡CHISPA ARDIENTE!"). F junto al atril para comprar; Tab para consultarlo en cualquier sitio.
  - **5 mejoras** (`data/upgrades/`): Bolsa de aprendiz, Potencia, Canalización, Resonancia y Telequinesis.
  - **HUD**: barra del Pilón con marcas (porcentaje con decimales para que siempre se mueva), maná con número
    rodante, bolsa en casillas que late en oro al llenarse, avisos encadenados para la primera partida
    ("¡RECOGE LOS FRAGMENTOS CON [F]!", "¡LLÉVALOS AL PILÓN!", "¡MEJORA DISPONIBLE!") y marcadores en pantalla
    hacia el Pilón y el Santuario (en el borde con flecha si quedan fuera).
  - **Sonidos nuevos** (`tools/sfx_loop.py`, afinados en La mayor) y la **música** suma una capa cada 3 niveles.
- Debug: G da 100 de maná. Modo demo: `--no-cast`, `--mana=N`, `--bag=N`, `--warp=x,z`,
  `--grimoire [--buy --select=N]`; en modo demo no se carga ni se guarda la partida.

**Capturas**: `docs/capturas/bucle_completo.gif` (golpe, Bola de Fuego, entrega y compra),
`docs/capturas/chispa_cometa.png`, `docs/capturas/pilon_entrega.png`, `docs/capturas/grimorio_compra.png`.

**Cómo se probó**

- Render Forward+ (Vulkan por software) fotograma a fotograma: chispas de nivel 1 y 5, Bola de Fuego, entrega en el
  Pilón, compra en el Grimorio y cambio de llama.
- `loop_smoke` (nuevo): bolsa con tope y aviso, entrega junto al Pilón (y no lejos), compra sólo junto al atril y
  la Potencia sube el nivel de la Chispa. `progression_smoke` (bolsa, mejoras por nivel, bloqueos),
  `combine_input_smoke`, `hit_stop_smoke`, `music_layers_smoke` y galería de VFX: OK. `gdlint` y `gdformat` limpios.
- Rendimiento (modo demo con combos, `--report`): 126 draw calls (218 con la Chispa 5 a toda cadencia).

**Pendiente**

- Jugar los primeros 5 minutos con personas y ajustar el ritmo (costes y valores en `data/upgrades/`); falta el
  simulador de balance. Ojo: con la Potencia alta los fragmentos valen más que la esencia que quitan.
- Escuchar los sonidos nuevos con oídos humanos.
- Q / E para cambiar el elemento de cada mano y la Escarcha (M2).

## 2026-11-17 · Bola de Fuego: una llama en cada mano que se funden en una grande

Retoma lo que quedó a medias: los sonidos de la Bola de Fuego estaban en la rama `claude/keen-lovelace-7haa9v` sin
integrar ni usar (ver su entrada más abajo). Se integran y se implementa la combinación del GDD 5.2.

**Qué hay nuevo**

- **Una llama en cada mano.** Cada mano lleva su elemento (Chispa) como una llamita (`SpellOrb` con
  `data/spells/vfx_fire_spark.tres`) sobre la punta de los dedos, y recarga por separado. Clic izquierdo lanza la
  izquierda y clic derecho la derecha; la chispa sale de su llama, que estalla y se vuelve a encender al recargar.
- **Combinar (GDD 5.2 y 10.1).** Los dos clics a la vez juntan las manos: las dos llamas viajan al centro, se
  encogen y se funden en la **Bola de Fuego** (`data/spells/vfx_fireball.tres`), que crece mientras se mantiene
  (0,7 s a carga completa, con el rugido en bucle subiendo de tono). Al soltar sale volando como orbe de fuego
  (el mismo orbe, sin saltos de tamaño) y estalla contra el cristal: explosión en área con 3 golpes secundarios
  (grietas, destellos, partículas naranjas y astillas), sonido de explosión, hit-stop y sacudida.
- **Combinación descubierta (GDD 10).** La primera vez: pausa breve, "¡COMBINACIÓN NUEVA! BOLA DE FUEGO" en grande
  y fanfarria. Queda registrada en `Progression.discovered_recipes` y en el guardado.
- **Todo en datos**: `SpellRecipe` (`data/spells/recipe_fireball.tres`) lleva daño, área, carga, enfriamiento,
  orbe, proyectil y sonidos; `ElementDef.hand_visual` la llama de cada elemento; `SpellTier.impact_tint` el color
  del impacto; `SpellVisualDef.sparkle_rise` hace que los destellos suban como brasas;
  `BalanceConfig.combine_window_sec` (0,09 s) el margen para pulsar "a la vez".
- Para no perder la combinación, con las dos manos listas un clic suelto espera esa ventana, o sale en el acto al
  soltar el botón (un clic normal dura menos).
- Modo demo: `-- --autoplay --combo [--hold=s]` lanza Bolas de Fuego; `--delay=s` espera antes de empezar.

**Capturas**: `docs/capturas/bola_de_fuego_combinacion.gif`, `docs/capturas/bola_de_fuego_combinacion.png`.

**Cómo se probó**

- Godot 4.7 (Forward+, Vulkan por software): render frame a frame de disparos sueltos y de combinaciones; las
  llamas se ven en cada mano, se funden en el centro y la bola sale sin saltos.
- `combine_input_smoke` (nuevo): clic a la vez = combinación con un solo lanzamiento y un solo descubrimiento,
  clic suelto = una mano, clic corto sale en el acto, sin las dos manos listas no se combina. OK.
- `progression_smoke` (recetas, descubrimientos y su guardado), `hit_stop_smoke`, `music_layers_smoke`: OK.
- Galería de VFX y modo demo sin errores de script. `gdlint` y `gdformat --check` limpios.
- Rendimiento (modo demo con combos, `--report`): 85 draw calls, 6 fragmentos en movimiento.

**Pendiente**

- Balance de la Bola de Fuego (valores en el `.tres`) cuando haya entrega de fragmentos y maná (M1b).
- Cambiar el elemento de cada mano con Q / E y la página del Grimorio que se escribe sola al descubrir (M2).
- Escuchar con oídos humanos los sonidos de la Bola de Fuego en el juego.

## 2026-11-15 · Sonidos de la Bola de Fuego

**Qué hay nuevo** (sólo audio; la integración en el juego la hace la sesión de las manos)

- **`tools/sfx_fireball.py`**: sintetiza los sonidos de la Bola de Fuego y de descubrir una combinación, reutilizando
  `sfx_synth.py`. Deterministas. En `game/audio/sfx/`:
  - `sfx_spell_combine_01`: las manos se juntan; dos tonos a una 5.ª (E5 y A4) se deslizan al unísono en La y suena una campanita.
  - `sfx_fireball_charge_loop` (bucle de 2 s, `loop=true` ya en la importación): rugido de fuego con chisporroteo.
    Pensado para subir `pitch_scale` de 0,85 a 1,25 y el volumen con la carga.
  - `sfx_fireball_cast_01..03`: golpe grave + llamarada con barrido de filtro.
  - `sfx_fireball_impact_01..03`: explosión (sub con caída de tono, estallido, brasas) + lluvia de esquirlas afinadas en
    La mayor (A, C#, E), para casar con la música y el "tink".
  - `sfx_combo_discovered_01`: fanfarria corta del GDD 10 (IV - V - I en La mayor, metal sintético + arpegio de campanas + timbal).
- Demo de la secuencia completa: `docs/audio/bola_de_fuego_preview.ogg` (juntar → cargar → lanzar → impacto → fanfarria).

**Cómo se probó**

- Duraciones y niveles medidos (picos entre -1 y -4 dB); costura del bucle de carga por debajo del salto medio entre
  muestras (sin clic); espectrograma del impacto revisado. Los SFX existentes no cambian (`git status` limpio en ellos).
- Pendiente de escucha humana.

## 2026-11-15 · Integración en main: música del valle por capas

- Entra en `main` la música de la sesión de hechizos/música (rama `claude/keen-lovelace-7haa9v`, ver la entrada siguiente):
  5 capas por rango de mago en bucle, sincronizadas con `AudioStreamSynchronized`; en debug, tecla **M** para sumar capas.
- Verificado tras integrar: importación sin errores, `progression_smoke`, `hit_stop_smoke` y `music_layers_smoke` OK,
  juego en modo demo con `--music-layers=5` y galería de VFX sin errores de script, `gdlint` limpio.
- Pendiente: que alguien la escuche y la valide; opción de volumen de música en Opciones.

## 2026-11-15 · Música del valle por capas

**Qué hay nuevo**

- **`tools/music_synth.py`**: compone y sintetiza la música del valle ("Valle del Cristal") con Python (numpy + scipy),
  de forma determinista. Teoría aplicada (detalle en el propio script):
  - **La mayor**, la tonalidad del "tink" del cristal y de su escala pentatónica de racha: los golpes armonizan con la música.
  - **Color mágico**: II mayor lidio (B/A, con el D#) y iv menor prestado (Dm6) para un momento agridulce.
  - **Forma**: 16 compases a 84 BPM (45,7 s). Pregunta de 8 compases con semicadencia (Esus4 → E) y respuesta más aguda
    que termina en dominante y resuelve en el compás 1, así el bucle se siente como una vuelta.
  - Melodía escrita a mano sobre la pentatónica; sólo 4 notas fuera del acorde, todas cortas y en tiempo débil (de paso).
  - Pad y contramelodía con **conducción de voces automática** (mínimo movimiento entre acordes, notas guía 3.ª y 7.ª).
  - Bucle sin costura: las colas de reverb se suman al principio.
- **5 capas** en `game/audio/music/` (OGG estéreo, bucle activado), una por rango del mago:
  1 Aprendiz (pad, bajo y caja de música), 2 Iniciado (arpa en corcheas), 3 Hechicero (percusión suave),
  4 Magus (contramelodía de flauta), 5 Archimago (destellos de celesta y coro).
- **`AudioDirector.play_music(capas, activas)`** y **`set_music_layers(n, fundido)`**: usan `AudioStreamSynchronized`
  (integrado en Godot) para que todas las capas vayan en sincronía exacta y entren o salgan con fundido.
- `main.gd` arranca la música en Aprendiz (1 capa). En debug, la tecla **M** suma una capa (1 → 5 → 1) y
  `-- --music-layers=N` arranca con N capas.
- Escucha rápida: `docs/audio/musica_valle_capas_preview.ogg` (3 min; entra una capa nueva cada media vuelta).

**Cómo se probó**

- Análisis automático: notas de la melodía frente a cada acorde, nivel de cada capa, salto en la costura del bucle
  (del orden del salto medio entre muestras: sin clic) y espectrograma de la mezcla.
- `tests/smoke/music_layers_smoke.gd` (nuevo): bucle activado, misma duración en las 5 capas y fundidos de volumen. OK.
- El juego arranca en headless con `--music-layers=5` sin errores. `gdlint` limpio en los archivos tocados.
- Nadie lo ha escuchado todavía con oídos humanos: es lo primero que hay que validar.

**Pendiente**

- Conectar las capas al sistema de rangos cuando exista (ahora se queda en Aprendiz salvo con la tecla M).
- Opción de volumen de música en `Settings` (el bus `Music` ya existe).
- Variantes para el Santuario y la Gran Convergencia (misma herramienta, otra progresión).

## 2026-11-15 · Manos verticales que se juntan sobre el hechizo

**Qué hay nuevo**

- **Manos en vertical** (Sprite AI, cuenta 3): el antebrazo sube desde abajo y la mano está en alto, con los dedos
  hacia el centro. Sustituyen a las manos horizontales desde los lados del push anterior.
- **Se juntan dinámicamente desde donde estaban**: tras lanzar quedan abajo y separadas, con la palma abierta;
  mientras recarga suben y se juntan, y los dedos se curvan frame a frame (6 frames) hasta acunar el hechizo.
  Al lanzar dan un empujón hacia arriba y vuelven abajo con rebote.
- **El Orbe Arcano flota sobre las palmas** y crece con la carga; estalla al lanzar y se vuelve a formar.
- **Arreglo en `SpellOrb.appear()`** (código del otro agente): si se llamaba antes de que acabara el estallido,
  el núcleo y las cintas se quedaban ocultos y el orbe no volvía a verse. Ahora `appear()` los restaura.

**Capturas**: `docs/capturas/manos_verticales_orbe.gif`, `docs/capturas/manos_verticales_orbe.png`.

**Cómo se probó**

- Godot 4.7 headless sin errores de script; `progression_smoke` y `hit_stop_smoke`: OK; `gdlint` limpio.
- Render Forward+ en modo demo (nivel 1, 280 frames): el orbe aparece en todos los ciclos y las manos suben y se
  juntan desde abajo. Traza de estado del orbe frame a frame para localizar el fallo de `appear()`.

**Pendiente**

- Cuenta 3 de Sprite AI: 0 tokens.
- Las manos siguen teniendo la palma algo hacia la cámara; con más tokens, una variante vista más desde el lado del pulgar.

## 2026-11-15 · Las manos se juntan para el hechizo + integración del Orbe Arcano

Integra en `main` el trabajo del otro agente (rama `claude/keen-lovelace-7haa9v`: hechizos por capas, `SpellOrb`,
Orbe Arcano y galería de VFX, ver su entrada más abajo) y lo usa en el juego.

**Qué hay nuevo**

- **Manos nuevas que se juntan** (Sprite AI, cuenta 2): las 4 poses anteriores tenían la palma hacia la cámara y se
  veían en diagonal hacia fuera. Ahora una animación de 7 frames de la mano izquierda (la derecha es su reflejo)
  pasa de abierta a ahuecada: los antebrazos entran desde los lados y las palmas se miran, como en la referencia.
- **La carga lo gobierna todo**: mientras recarga, las manos se acercan al centro y se van cerrando frame a frame;
  al estar listas sujetan el hechizo a tope y laten; al lanzar se abren hacia fuera con rebote.
- **Orbe Arcano entre las palmas**: el `SpellOrb` del otro agente crece con la carga, estalla (`release`) al lanzar y
  vuelve a formarse; la chispa sale de su centro.
- Sprites procesados: manga alargada hasta el borde de la pantalla y huecos internos rellenados (se veía el orbe
  3D a través de las palmas). Detalles y registro en `docs/sprite_ai.md`.
- La galería de VFX se adapta a las manos nuevas (oculta el orbe de las manos para mostrar el suyo).

**Capturas**: `docs/capturas/manos_juntas_orbe.png`.

**Cómo se probó**

- Godot 4.7 headless: juego y galería sin errores de script; `progression_smoke` y `hit_stop_smoke`: OK; `gdlint` limpio.
- Render Forward+ en modo demo (nivel 2): ciclo cargar, lanzar, estallar y volver a formar revisado frame a frame.

**Pendiente**

- Las mangas alargadas repiten la tela (bandas horizontales); con otra cuenta de Sprite AI se puede generar un
  antebrazo más largo.
- El color del orbe no cambia todavía con el nivel de la chispa (el `SpellVisualDef` es fijo).
- Cuenta 2 de Sprite AI: 0 tokens.

## 2026-11-15 · Manos pixel art en primera persona (Sprite AI), 3 tamaños de fragmento y recogida

**Qué hay nuevo**

- **Manos del mago nuevas**: sprites pixel art 2D en primera persona generados con Sprite AI, en 4 poses
  (abierta, carga con el orbe entre los dedos, lanzar, reposo). La izquierda es el sprite original (pulgar hacia
  fuera) y la derecha su reflejo. Animación por código a píxel entero: respiración, paso al caminar, empujón con
  rebote al lanzar, cambio de pose según la recarga y tirón al recoger. La chispa sale de la palma que se ve.
- **Orbe mágico** de Sprite AI flotando sobre la palma mientras se carga; brilla al estar listo.
- **3 tamaños de fragmento** según el daño del golpe: **astilla** (aguja fina, daño 1-2), **fragmento** (el de
  antes, daño 3-9) y **fragmento grande** (daño 10+). Un golpe resonante sube un tamaño. Datos en `game/data/shards/`.
- **Recoger fragmentos con F**: el que apuntas (o el más cercano delante) se resalta y aparece "[F] RECOGER
  ASTILLA"; al recogerlo vuela a la mano encogiéndose, suena un "bloop" (más grave cuanto más grande), sale "+1"
  y la **bolsa** (abajo a la derecha) cuenta por tipo. Mantener F recoge en cadena. Todavía no se entregan.
- **Sprite AI integrado**: `.mcp.json` con el servidor `sprite-ai` (clave por variable `SPRITE_AI_API_KEY`, nunca en
  el repo), cliente `tools/sprite_ai/sai.py`, guía y registro de sprites en `docs/sprite_ai.md`, sección 15 de las guías.
- **Documentación**: GDD v0.4 (tamaños de fragmento, control F, manos 2D), contexto y guías actualizados, créditos.

**Capturas**: `docs/capturas/manos_2d_golpe.png`, `docs/capturas/manos_2d_recoger.png`.

**Cómo se probó**

- Godot 4.7 headless sin errores de script; `progression_smoke` (con la bolsa) y `hit_stop_smoke`: OK; `gdlint` limpio.
- Render Forward+ con el modo demo nuevo `--collect` (camina al cristal y mantiene F): recoge y la bolsa cuenta.

**Pendiente y problemas conocidos**

- Los 15 tokens de la cuenta 1 de Sprite AI están gastados; más poses o efectos necesitan otra cuenta.
- La bolsa no tiene límite de capacidad todavía (el GDD pide empezar con 1) ni se entrega al Pilón (M1b).
- Confirmar los términos de uso comercial de Sprite AI.

## 2026-11-15 · Hechizos por capas: el Orbe Arcano

Primer paso hacia hechizos con la calidad de la referencia (`docs/referencias/estilo_referencia.png`):
la magia girando entre las manos en espirales rosa, violeta y cian con destellos blancos.

**Qué hay nuevo**

- **`SpellVisualDef`** (`game/data/defs/spell_visual_def.gd`): el aspecto de un hechizo como pila de capas,
  todo en datos. Cada elemento, combinación y nivel será un `.tres`, no código nuevo.
- **`SpellOrb`** (`game/spells/vfx/`): nodo reutilizable con 4 capas:
  1. **Núcleo** (`spell_core.gdshader`): galaxia de brazos en espiral leída de una rampa de color con
     interpolación constante (bandas duras), centro blanco HDR que activa el glow, destello en cruz y halo tramado (Bayer 4x4).
  2. **Cintas** (`spell_ribbon.gdshader`): órbitas inclinadas con cometas (cabeza blanca, cuerpo de color, cola tramada).
     Se dibujan en dos pasadas (mitad trasera antes del núcleo y delantera después), así rodean el núcleo de verdad
     y se ocultan detrás de las manos por profundidad.
  3. **Destellos**: estrellas pixel con flipbook de parpadeo (`fx/textures/particle_twinkle.png`, 7 frames de 9x9) a 1 texel = 1 píxel.
  4. **Luz**: tiñe las palmas del color del hechizo (el shader toon la pone en bandas).
  - API: `charge` (0..1: tamaño, velocidad de giro, destellos y luz), `release()` (estallido: las órbitas se abren,
    el núcleo se disuelve tramando y salta una lluvia de destellos; emite `released`) y `appear()`.
- **Orbe Arcano** (`game/data/spells/vfx_arcane_orb.tres`): primer hechizo configurado con la paleta del GDD.
- **Galería de VFX** (`game/tests/vfx_gallery/`): carga el juego real (valle, cristal, manos y contorno) y pone el orbe
  entre las manos con un ciclo cargar → mantener → soltar. Opciones `--def=`, `--charge=`, `--yaw=`, `--pitch=`, `--hud`, `--report`;
  teclas Espacio (soltar), 1-5 (carga) y 0 (ciclo).

**Decisiones de estilo** (ver registro de decisiones)

- Magia con **píxeles sólidos** (`blend_mix`) en vez de mezcla aditiva: sobre el cristal y el cielo claros, lo aditivo lo lavaba todo a blanco.
  Sólo el centro y las cabezas de los cometas son HDR para el glow.
- **Animación escalonada a 12 fps** (shaders, órbitas y partículas): lo procedural se lee como pixel art animado a mano.

**Capturas**: `docs/capturas/hechizo_orbe_arcano.gif` (ciclo completo, recorte x3) y `docs/capturas/hechizo_orbe_arcano.png`.

```bash
godot --path game res://tests/vfx_gallery/vfx_gallery.tscn --write-movie /tmp/orbe/f.png --fixed-fps 60 --quit-after 300
```

**Cómo se probó**

- Godot 4.7, Forward+ con Vulkan por software (llvmpipe): galería grabada frame a frame y revisada junto a la referencia en varias iteraciones.
- `tests/smoke/progression_smoke.gd` y `hit_stop_smoke.gd`: OK. Galería en headless sin errores de script.
- `gdlint` y `gdformat` limpios en los archivos nuevos.
- Coste: 1 quad de núcleo, 6 cintas de 144 triángulos (2 pasadas), 2 sistemas de partículas GPU y 1 luz omni sin sombras.
  La escena con el orbe da 40 draw calls (`--report`). Falta medir fps en un Steam Deck real.

**Pendiente**

- Integrarlo en el juego: lo hará quien trabaja en las manos (pose de combinar con las palmas enfrentadas). Basta con
  añadir un `SpellOrb` como hijo de la cámara o de las manos, asignar `def` y mover `charge` mientras se carga.
- Llevar el mismo sistema a la Chispa (proyectil) y crear las defs de Escarcha, Rayo, Tierra y las combinaciones.
- Capa 5 (distorsión de pantalla) para hechizos grandes como la Gran Convergencia: aún sin hacer y con su coste por medir.
- La galería oculta los orbes de chispa de las palmas (`hands.gd`) para ver el hechizo limpio; en el juego siguen igual.

## 2026-11-15 · Hotfix: el tiempo se quedaba congelado tras un golpe fuerte

- **Bug**: tras un hit-stop (golpe resonante o daño 5+), a veces el juego no volvía a la velocidad normal.
  Causa: si el temporizador terminaba 1 ms antes de lo previsto (redondeo), la escala de tiempo no se restauraba nunca.
- **Arreglo** (`game/fx/hit_stop.gd`): si el temporizador llega antes, se reprograma por lo que falte; tope de 0,5 s por congelado;
  y red de seguridad en `main.gd` que restaura la escala si no hay hit-stop activo.
- **Test de regresión**: `tests/smoke/hit_stop_smoke.gd` (OK). Autoplay a nivel 5 durante 15 s: escala de tiempo 1.0 al final.

## 2026-11-15 · Prototipo M1a "El golpe": arte base, la chispa y la reacción del cristal

**Qué hay nuevo**

- **Arte base pixel art** siguiendo el GDD y las referencias, todo generado por código y renderizado a 640x360:
  - valle con suelo ondulado, ~900 pinos, montañas nevadas, colina con castillo de tejados azules y aldea de tejados rojos;
  - cielo pixel art con degradado tramado y nubes de tres tonos, niebla de profundidad;
  - Cristal Madre según la referencia (racimo de 15 prismas, bandas de paleta, corazón violeta en la base, brillo que recorre las facetas);
  - manos del mago en primera persona (mangas violeta, brazaletes dorados, palmas hacia arriba) con animación procedural;
  - contorno de 1 píxel por post-proceso y luz por bandas.
- **Un hechizo: la Chispa**, con 5 niveles de poder (en debug, teclas 1-5) que cambian daño, cadencia, velocidad, tamaño, color, fragmentos, partículas, luz, grietas y sacudida.
- **Reacción completa del cristal** (GDD 10.3): destello y onda en la faceta, grieta persistente, temblor, pulso del corazón, fragmentos físicos que rebotan y brillan, estrellas, esquirlas, anillo, luz, sacudida de cámara y hit-stop.
- **Dopamina** (GDD 10.4): racha cuyo "tink" sube por una escala pentatónica, hitos de racha con aviso y campanilla, golpe resonante (7 %, daño x3, destello dorado), buffer de clic de 0,3 s.
- **Sonido**: 20 efectos sintetizados (`tools/sfx_synth.py`), ambiente del valle y zumbido del cristal en bucle.
- **HUD**: Esencia con número rodante, mira con anillo de carga y marcador de impacto, racha, avisos y números flotantes. Fuentes Silkscreen y Pixelify Sans (OFL, ver `CREDITS.md`).
- **Documentación**: GDD v0.3 (nuevas secciones 10.3 y 10.4, HUD y render actualizados), contexto del proyecto, guías (regla "todo es reactivo", trampas del pipeline, flujo de push a `main` con changelog).

**Capturas**: `docs/capturas/prototipo_golpe.png`, `docs/capturas/prototipo_chispa_nivel1.gif`, `docs/capturas/prototipo_chispa_nivel4.gif`.

**Cómo se probó**

- Godot 4.7 headless: importación y ejecución sin errores de script.
- `tests/smoke/progression_smoke.gd`: OK (añadidos tests de racha).
- `gdlint` y `gdformat`: sin problemas.
- Render con Forward+ (Vulkan por software) y modo demo `--autoplay` a niveles 1 y 4; revisión visual frame a frame.

**Pendiente y problemas conocidos**

- No se ha medido el rendimiento en GPU real ni en Steam Deck (el render de prueba es por software).
- Al cerrar en headless aparecen avisos de "leaked instances" de audio OGG en bucle: es del motor (pasa también en un proyecto vacío).
- Aún no se pueden recoger ni entregar fragmentos; no hay Pilón físico ni mejoras compradas (siguiente hito, M1b).

## 2026-11-15 · Proyecto Godot 4.7 y godot-mcp

- Proyecto en `game/` con configuración pixel art (640x360, escalado entero), autoloads, reglas de progreso con test y escena provisional.
- `.mcp.json` con `@coding-solo/godot-mcp@0.1.1`.

## 2026-11-15 · GDD v0.2, guías y contexto

- GDD v0.2 con estilo pixel art y Godot 4.7; `AGENTS.md`, `.agents/project_context.md` y `.agents/dev_guidelines.md`.
