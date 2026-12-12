---
sketch: 079
name: admin-lifecycle
question: "r1 · ¿dónde vive la transición? · r2 · ¿qué dice que un bloque se edita? · r3 · ¿inline o en hoja? · r4 · el estado, explícito"
winner: "el ⋮ arriba · tinte + lápiz sutil · la edición en una hoja (d33) · el estado explícito en una franja"
tags: [admin, juegos, lifecycle, retire, menu, kebab, ficha, rhythm, d37, d42, d44, d47, D-19i, D-19j, 064, slice-4]
rounds: 4 + decisión
status: DECIDIDO 2026-09-22 — sin variantes en la página, 36/36. NO confirmado en dispositivo, y con un hueco abierto: el `Guardar` del pie no escribe (ver Open)
---

# Sketch 079: dónde vive la transición de ciclo

**Slice 4 de cuatro.** Levanta el paseo donde lo dejó la 078: el juego está creado, los datos llegaron, el
borrador se completó y se publicó desde su hoja. Ahora es un publicado, y la pregunta es qué se puede
hacer con él después.

El alcance que trajo el desarrollador al intake:

> *"un menú ⋮ con editar / publicar / despublicar"*

## Cómo verlo

```
python3 -m http.server 8765          # desde la raíz del repo
open http://127.0.0.1:8765/.claude/skills/sketch-findings-pukllay_club/sources/079-admin-lifecycle/index.html
node .claude/skills/sketch-findings-pukllay_club/sources/079-admin-lifecycle/verify.js     # 36/36
```

**La página no ofrece ninguna variante**: las cuatro preguntas están contestadas y los toggles eliminados
(convención de 072). Las mediciones de cada ronda quedan abajo, que es lo que sostiene cada decisión.

**El estado y la tapa** se cambian desde el panel. Son **switches de fixture**, no controles de la página:
existen para poder contar qué ofrece el ⋮ en cada estado **sin usar el control que se está midiendo**, y
para ver los 49 juegos sin tapa. Es la lección de la 075: una página que sólo puede llegar a un estado a
través del control bajo prueba no puede medir ese control.

---

## Ronda 1 — dónde vive la transición (DECIDIDA: el ⋮)

---

## Cuatro de las siete mediciones del intake cambiaron de forma al re-chequearlas

### (1) El contenedor NO estaba precedentado — ni siquiera en la superficie que esta ronda toca

`.tb-act` existe, con su comentario que dice *"dos controles"* y su gap de 6px:

```
074:157   .tb-act { display: flex; align-items: center; gap: 6px; flex-shrink: 0; }
075:181   idéntico
```

Pero **nunca renderizó dos**. En los dos sketches `slot` es un solo botón (`074:683`, `075:851`), así que
el gap jamás se ejerció. Y la **078 lo eliminó entero**: la barra decidida arma el botón como hijo directo
de `.tbar`.

```
078:1436-1438   `‹` · <span class="tb-t"> · <button class="btn">Guardar</button>
```

Así que el ⋮ no es *"un patrón nuevo en un contenedor viejo"*: es **un patrón nuevo y un contenedor nuevo**.

Lo que sí existe, y no estaba en la lista, es un **registro de haber rechazado el dropdown del framework**:

> `layouts.ex:792-794` — *"Checked daisyUI's `dropdown` component first … its CSS-only focus/`popover` show
> mechanism has no first-class way to pair a dimmed backdrop, a document-level Escape handler, and the
> `.CatalogNav` scroll-spy's `is-active` class"* → hecho a mano.

O sea que el precedente del proyecto no es *"usar el dropdown de daisyUI"*: es *"si hace falta un panel, se
escribe a mano"*. M1 está escrito a mano.

### (7) La lectura (b) ya se rechazó — por este mismo argumento, y para otra acción

El intake planteaba dos lecturas: (a) el ⋮ en el header del editor, (b) el ⋮ en la fila de la lista. **La (b)
ya está decidida en contra**, y no por el verbo sino por la estructura:

> `juegos-ui-redesign.md:750` — *"Un botón `Reintentar` dentro de la fila es una segunda acción por fila,
> cuando D-19i reserva el slot trailing para 'abre una página'"* → **"la fila se queda SÓLO con su chevron,
> y Reintentar se muda al editor."**

Es exactamente la forma de (b), ya contestada. Por eso esta ronda dibuja las tres variantes **en el editor**.

Corrección menor de paso: la fila que corre **hoy** no tiene chevron ni cluster trailing — el `:action` slot
de `table/1` no se pasa nunca, y la fila entera es un solo `row_click` a `~p"/admin/juegos/#{id}/editar"`.
El chevron está en el **sketch** (078), no en la app.

### (2) Es más fuerte: no falta un botón, falta el DESTINO

`:draft` es un estado de **una sola vía**. Barrido completo sobre `lib/`:

```
game.ex:159        put_change(:status, :draft)      la ÚNICA escritura de :draft en todo lib/
catalog.ex:325     |> Multi.insert(:game, Game.draft_changeset(...))    su ÚNICO sitio de llamada
game.ex:183-212    enrichment_changeset — su propio docstring: "Never casts :status —
                   a draft stays a draft until staff publish it."
game.ex:243+       admin_changeset — tampoco castea :status
                   sin update_all, sin SQL crudo
migración 20260914012900   default 'published', null: false, + CHECK games_status_must_be_known
```

Se entra a borrador **al crear y nunca más** (check 9c). Y las tres transiciones que existen viven en un
solo archivo — `form.ex:112, 127, 166`. El índice no llama ninguna.

### (3) Estaba al revés: `Retirar` ya significa despublicar, y lo dice su propio diálogo

La medición decía que *"Retirar dice lo que no es"* porque `retired` = el club ya no tiene el juego. Pero la
copia que corre hoy dice otra cosa (`form.ex:352-356`, citada carácter por carácter en el check 10a):

> *"¿Retirar Scythe? Vas a poder restaurarlo después. **No va a aparecer más en la ludoteca pública.**"*

Eso **describe despublicar**: reversible, y sobre la visibilidad en la web. En ningún lado dice que el club
no tenga el juego.

Y sin embargo el otro sentido también está en el código, en otro archivo:

```
shelves.ex   status != :retired   en 5 consultas — ubicación, sin ubicar, en estante, búsqueda, pick list
```

Ahí `retired` sí significa *"no está en la colección física"*. **Un estado, dos significados, dos archivos,
en desacuerdo** (check 10d). Eso no es un problema de etiqueta: es el modelo sin decidir.

---

## El número que se midió antes de dibujar ningún contenedor

La instrucción de la ronda era *"una pregunta por ronda, medida antes de dibujarla"*. Esto es lo medido:

```
2a   publicado   2 transiciones     Despublicar + Retirar
2b   retirado    1 transición       Restaurar
2c   borrador    0                  no llega a esta página (078:1212 lo manda a la HOJA)
```

**El menú nunca tiene más de dos ítems, y en el único estado que alguna vez va a existir de verdad tiene
uno.** Un menú de un ítem es un botón con un toque de más y la etiqueta escondida.

Las tres variantes leen el **mismo** array (check 1), y el check 1b lo hace falsificable pisando `actions`
desde el arnés — sin eso, el 1 pasaría igual si las tres leyeran una constante muerta.

---

## Las tres respuestas

| | dónde vive | al reposo |
|---|---|---|
| **M1 · el menú ⋮** | en la barra de 074, a la derecha del CTA | **0 verbos** y un glifo que dice que hay algo, no qué |
| **M2 · al pie** | una zona `CICLO` al final del formulario — **el incumbente** | **2 verbos en palabras**, con su explicación |
| **M3 · el read-out es el control** | `● Publicado` se vuelve el que abre la hoja de ciclo | **0 verbos**; sólo la línea de estado |

**M2 no es una propuesta: es lo que corre hoy.** `form.ex:324-330` pone `Retirar` / `Restaurar` en un `<div
class="flex">` pelado **después de `</.form>`**, o sea al pie del cuerpo, fuera del submit. Es la misma forma
que la ronda 3 de la 074 encontró con W2 — la variante que parecía la propuesta era el sistema de registro,
y la pregunta real era si seguir apartándose de él.

Y hay algo más: **en todo el linaje rediseñado (074, 075, 078) la palabra `Retirar` no aparece una sola vez.**
Se dibujó **una** vez, en la G2 de la 073 (`073:797`), dentro de la barra de acción de abajo — y **d42 rechazó
G2 justamente por poner un control destructivo al lado del slot seguro**. Después la 074 borró esa barra.
Desde entonces la transición de ciclo no tiene contenedor en ninguna parte. Se difirió tres veces como
*"slice 5's job"*.

---

## Lo que midió

### El costo de M1 es la regla que el linaje sostuvo tres sketches

```
6a   M2 y M3   Guardar termina en R359      la quilla de 16px de d42, intacta
6b   M1        Guardar termina en R307      52px adentro — y en la quilla queda el ⋮
6c   NEGATIVO  sacando el ⋮, vuelve solo a R359
```

d42: *"el primario siempre termina en el mismo borde."* La 074 ronda 3 volvió a poner ahí la tinta de W3 a
propósito, con `padding-right: 0` y un `::before` que saca el área de toque a R373 sin mover la tinta. **M1
empuja el primario 52px adentro y le da la quilla a un glifo.** El 6c descarta que lo esté moviendo cualquier
otra cosa.

### El costo de M2, y la predicción que la medición desmintió

```
11a   el piso es 740        la 078 sacó la barra de tabs: nada superpone al scroller
11b   la zona arranca en y=591, SOBRE el piso
      Despublicar  y640-715   entera y tocable
      Retirar      y715-773   CORTADA
11d   al fondo aparece entera, y el scroll total del editor es de 157px
```

**El check 11b estaba escrito para asertar lo contrario.** La predicción era que M2 moriría en el pliegue como
murió la V3 de la 075. No muere: la 078 sacó la barra de tabs y este editor mide poco. El check se reescribió
para medir en vez de para confirmar, y queda anotado, porque una aserción escrita antes de medir que después
se ajusta al resultado es la forma exacta en que un arnés deja de poder fallar.

Lo que sí paga M2 está en **11c, que queda en rojo**: al reposo entra **una fila y media**. Y **cuál se corta
lo decide el orden del array**, no el diseño.

### M3 · la banda de d29 no es portable, y lo dijo la captura

075-V4 dibujó *"el diagnóstico ES el remedio"* sin pintura y el pixel-diff dio `diffPx 0 of 270000` — no un
affordance débil: **ninguno**. La salida fue la banda de d29. Acá se reusó verbatim, y en la captura se ve
dónde cae:

```
18   la banda arranca a 0px del borde de la TAPA
     y 14px a la IZQUIERDA de la columna de texto
     → cae en la canaleta de 14px de `.ghead`, no sobre la línea de estado
     queda a 14px del punto que supuestamente marca, y mide 30px contra los 8 del punto
```

En 075-V4 la banda funcionaba porque el bloque era de ancho completo y no tenía nada a su izquierda. **Acá
tiene una tapa de 64px, así que la banda se lee como un separador entre columnas.**

### Y el pixel-diff de 075-V4 NO es portable tampoco — la trampa nueva de esta ronda

```
8a   M3 con banda   vs M2            diffPx 2883 de 31920 · maxDelta 237
8b   M3 SIN banda   vs M2            diffPx 2535 de 31920 · maxDelta 91     ← y no es pintura
8d   M3 con banda   vs M3 sin banda  diffPx  348 de 31920 · maxDelta 237
```

El 8b estaba escrito para dar cero, copiando el resultado de 075-V4. Dio 2535. **La causa no es pintura**: la
geometría entera coincide al píxel (check 7) y ningún color computado difiere. Es que un `<button>` con ancho
de ajuste al contenido mide **231,141px** contra los **265** del `<div>`, y ese ancho fraccionario corre las
posiciones subpíxel de las letras, así que el mismo texto se rasteriza distinto.

**Allá las dos variantes eran el mismo `<div>` y lo único que cambiaba era pintura. Acá cambia el tipo de
caja.** El diff contra M2 no puede aislar la banda; el 8d sí, porque compara las dos imágenes con la misma
caja. El check 8c existe para que ninguno de los tres pueda pasar por un recorte que deje la banda afuera.

### Dos defectos míos que encontraron los checks en rojo

**`esconder` no es `vaciar` (check 5b).** `closeMenu` sólo ponía `hidden`. Los `.mi[data-cyc]` quedaban en el
DOM, así que en estado `borrador` — donde `actions()` devuelve **cero** y no debería existir ningún control de
ciclo en ninguna parte — la página seguía teniendo dos verbos de un estado anterior. Misma forma que registró
la 076: un reset que borra la cosa de la que habla la pantalla tiene que cambiar la pantalla también.

**M3 movía texto (checks 7 y 8b).** La primera versión puso `margin-left: -10px` con `padding-left: 14px` —
un neto de +4px — y padding vertical sin margen que lo compensara. El punto se corría 4px y `.glabel` bajaba
10. **Un pixel-diff ahí habría reportado mi CSS como affordance**, que es exactamente lo que 075-V4 perdió una
ronda en descubrir con `font: inherit`. Y el `margin` en atajo además pisaba el `margin-top: 4px` de `.gh-st`.

### El destino de Despublicar, evaluado contra el código de la 078 y no afirmado

El check 9b **lee los predicados reales de `078/index.html`** (`GROUPS`, `opensSheet`, `enrOf`) y los corre
contra la fila que queda después de despublicar:

```
status 'draft' · gap false · enr 'enriched'
  → sección "Borradores"        cerrada al reposo: true
  → opensSheet: true
```

O sea: **la fila sale de "Juegos del club", entra en una sección de excepción cerrada, pierde el chevron, y al
tocarla abre la hoja que te pide completar y PUBLICAR.** Te pide deshacer lo que acabás de hacer.

### Y el retirado no tiene dónde ir

```
078:1170-1172    Sin datos · Borradores · Juegos del club     (decisión 8: PARTICIONAN el catálogo)
                 el predicado de la tercera es `status !== 'draft' && !gap`
078:1176         "el GRUPO nombra el estado, así que la fila nunca lo repite" → la fila sólo lleva el año
index.ex:327     la app que CORRE hoy sí tiene un filtro `Retirados`
```

Un retirado cae en **"Juegos del club"** — el nombre de la sección afirma justo lo que el estado niega — y
**sin ninguna marca**. El rediseño perdió el único lugar donde un retirado era visible, y nadie lo notó
**porque hay 0 filas**. Recontado hoy contra `pukllay_club_dev`: `published 434 · draft 1 · retired 0`.

### Tres cosas que encontró la pantalla y no el arnés

Novena, décima y undécima vez en este linaje. **Los quince checks anteriores estaban todos verdes.**

```
16   el menú abierto de M1 tapa el NOMBRE del juego y su ESTADO — 15.974px² de la cabecera
17   el snack cae encima de la zona CICLO de M2 (label tapado), y es el snack DE LA PROPIA TRANSICIÓN
18   la banda de M3 cae en la canaleta (arriba)
```

El **16** es la forma del check 16 de la 078 (el toast enterrando `Publicar`), pero peor en un sentido: lo
tapado no es un anuncio, es **la identidad del objeto**. Elegís entre despublicar y retirar sin ver de qué
juego ni desde qué estado.

El **17** entró por la puerta de atrás: apareció en una captura contaminada por un snack de un check anterior.
**El accidente vale como hallazgo; dejarlo dentro del arnés no**, así que `atRest` ahora lo limpia y el choque
se mide a propósito.

---

## Qué mirar

Abrí **M1** y tocá el ⋮ **sin scrollear**: mirá qué deja de estar en pantalla mientras elegís. Después
cambiá a `Retirado` en el panel y volvé a abrirlo — un menú de un solo ítem.

Después **M2**, y bajá: la zona `CICLO` aparece sin pedir un scroll de más, pero `Retirar` cruza el piso.
Fijate si dos verbos con su explicación al pie de un formulario se leen como parte del formulario.

Después **M3**, y buscá la banda: está pegada al borde de la tapa, a 14px del punto que dice marcar.

Y en las tres, tocá `Retirar` y **leé el diálogo**: esa copia es la que corre hoy, sin retocar.

---

## Open

- **La ronda 1 está abierta. M1 / M2 / M3 sin decidir.**
- **`retired` significa dos cosas y hay que elegir una.** El diálogo de `form.ex` lo describe como
  *despublicar* (reversible, sobre la web); `shelves.ex` lo usa en 5 consultas como *"el club no lo tiene"*.
  Mientras no se decida, `Despublicar` y `Retirar` son o bien dos nombres de lo mismo, o bien dos cosas de
  las que una no existe. **Esto está antes que la elección de contenedor y puede volverla moot**: si son lo
  mismo, el menú tiene UN ítem en todos los estados.
- **El destino de Despublicar no existe** (check 9c) y `:draft` no es el destino correcto aunque existiera
  (check 9b lo manda a la hoja que te pide publicarlo de nuevo). Si `Despublicar` se decide, hay que decidir
  a qué estado va — y la opción que nadie midió es una cuarta columna o un cuarto valor del enum.
- **El retirado no tiene sección en la lista decidida.** Cualquier variante que ofrezca `Retirar` manda el
  juego a "Juegos del club" sin marca. La 078 no tiene la culpa: hay 0 retirados.
- **11c queda en rojo**: M2 ofrece una fila y media al reposo, y cuál se corta lo decide el orden del array.
- **El menú de M1 tapa la cabecera** (check 16). No se arregló: reubicarlo es una decisión, no un parche.
- **No confirmado en dispositivo.** En este linaje el dispositivo encontró ocho veces lo que el arnés no, y
  esta ronda agregó tres más que encontró la captura y no el número.
- **El guard que falta en el código** sigue faltando: `and g.is_expansion == false` en
  `section_query(:weight_band)` (`catalog.ex:850`).
- **El bug de `bgg_client.ex` sigue sin archivar** — `./` en `name`, `publishers`, `artists`. La página
  pública de Codenames sigue mostrando 3.304 caracteres de *"editado por"*.
- **`publish_game` y `retire_game` siguen sin guard de origen** (`catalog.ex:491`, `:502`), así que un
  retirado puede publicarse directo salteando el guard de `restore_game`. Ninguna variante de esta ronda
  puede arreglar eso: vive en el contexto, no en la pantalla.
- Todo lo abierto en la 078 sigue abierto.


---

# Ronda 2 — E3, la ficha editable

> *"son lo mismo — un solo verbo, y que despublicar sea retirar. The 3 dots opens a bottom sheet with the
> options. for this, the form is closer to how this looks like on the web. the CTA must to have same
> patterh that the 'publish' stacked at bottom."*
>
> *"Yes, second round with ⋮ as the only CTA at top. For 'edit', yes, the full form with the same
> rythm(UI/UX) that how the details looks on the web"*

**Los toggles de la ronda 1 están eliminados** (convención de 072): M1 es la decisión, M2 y M3 salieron de
la página y sus mediciones quedan arriba.

## Premisas del desarrollador — no se varían

```
el ⋮ es el ÚNICO control de arriba, y abre una hoja inferior
un solo verbo: Retirar / Restaurar
el CTA es el apilado de 52px de la 078 (`.cta`, 078:860)
el cuerpo es la FICHA, editable en el lugar          ← E3, elegida sobre E1 y E2
```

## El colapso del verbo: lo que resuelve y lo que cuesta

La ronda 1 midió un desacuerdo — el diálogo de `form.ex:352-356` describe `Retirar` como *despublicar*
(*"No va a aparecer más en la ludoteca pública"*) mientras `shelves.ex` lo usa en **5** consultas como
*"el club no lo tiene"*. **Colapsados, el desacuerdo desaparece en vez de resolverse a favor de uno:**
las 5 consultas quedan correctas, y lo que estaba incompleto era la copia, que decía una sola mitad.
Ahora dice las dos (check 31b).

Y evita el destino que la ronda 1 midió y era peor que no existir: `:draft` no es un estado al que volver
(check 9b).

**Lo que cuesta, escrito y no derivado (d47):** se pierde el caso *"lo publiqué por error y todavía lo
tengo"* — ese juego sale también del mapa de estantes. Hoy vale cero (0 retirados, 1 de 435 con estante),
pero es la decisión, no un efecto secundario.

---

## La medición que reencuadró la ronda, antes de dibujar nada

**"El ritmo de la web" sólo está definido para la mitad de los campos.** El editor castea seis:

| campo | ¿está en la ficha pública? | cómo |
|---|---|---|
| **name** | sí | `<h1 class="font-display text-3xl">` — Bebas 30/36, **sin etiqueta** |
| **description** | sí | prosa 16px justificada, clamp de 3 líneas, **sin etiqueta ni título** |
| **weight_band** | sí | un pill de 11px/600 arriba de la tapa, con 3 puntos, **sin etiqueta** |
| **is_expansion** | **no** | cero ocurrencias en `show.ex` |
| **units** | **no** | el campo existe, ninguna plantilla lo lee |
| **shelf** | **no** | sólo en comentarios sobre el carousel |

Y **el único vocabulario etiqueta→valor que tiene la web es de 12px mayúsculas con 0.08em** — `AÑO ·
DISEÑADORES · ILUSTRADORES · MECÁNICAS · TEMÁTICAS · COMUNIDAD BGG` — **y los seis son datos de BGG que el
editor no deja tocar.** El rango de etiqueta de la web existe exactamente para lo que no se edita.

### Por eso el eje de la ronda es el affordance, y no una preferencia

E3 obliga a usar ese mismo rango para `COPIAS`, `ESTANTE` y `ES UNA EXPANSIÓN`, que sí se editan:

```
24   las 3 etiquetas editables son BYTE-IDÉNTICAS en rango a las 5 no editables
     12px | 400 | uppercase | 0.96px | rgb(103,92,125)
```

**En E3 el rango no puede decir qué se puede tocar. Todo el peso queda en el affordance.**

Y d37 no cubre el caso: contestó esta pregunta para el spine del admin — *"etiqueta prominente, valor
subordinado, y el valor lleva `--val`"* — pero la cabecera de E3 **no tiene esa anatomía**: el título es un
`<h1>` pelado, la descripción prosa pelada, el nivel un pill. No hay etiqueta de la cual el valor sea
subordinado. Y 072 ya cerró dos salidas: sacó el chevron (D-19i) y después sacó el `⌄` que lo reemplazó,
aterrizando en **ningún glifo**.

## Las tres respuestas

| | qué marca el bloque editable |
|---|---|
| **A1 · el tinte de d37** | el valor lleva `--val` |
| **A2 · el lápiz** | un glifo de 14px al final de cada bloque |
| **A3 · nada** | la línea base — la forma pura que 075-V4 midió en `diffPx 0` |

## Lo que midió

### El check central queda en rojo, y es el hallazgo

```
26a  A1   el valor editable SÍ se distingue del de BGG      rgb(60,18,105) vs rgb(35,19,57)
26b  A2   se distingue por un NODO, no por tratamiento — el estilo es idéntico al de BGG
26c  A3   editable y no editable son "rgb(35,19,57)|400|none|transparent|none" — LOS DOS
```

Se compara `Copias` (editable) contra `Año` (de BGG), que están en el mismo rango. **En A3 nada distingue
lo que podés cambiar de lo que no.** Es el `diffPx 0` de 075-V4 dicho sobre el par que importa — y se mide
por estilo computado, no por píxeles, porque los dos valores tienen textos distintos ("1" contra "2016") y
un diff de píxeles mediría los glifos, no el tratamiento.

### A1 pinta 6,1× lo que A2 — y choca con algo que no se edita

```
25a  A1 (el tinte)   20.364 px de 1.110.000 contra A3    maxDelta 194
25b  A2 (el lápiz)    3.333 px                            maxDelta 163
25c  el tinte cubre 6,1× — en el spine de d37 el valor es una línea corta;
     acá es un H1 de 30px y un párrafo justificado de tres líneas
25d  EN ROJO — el tinte (rgb 60,18,105) es EL MISMO COLOR que el chip de sección,
     que NO es editable (es `section_names`, virtual)
```

**25d lo encontró la captura.** La causa está medida desde la 074 ronda 3: en tema claro
`--color-primary` y `--color-accent-text` **son el mismo hex**, y `--val` se define sobre el segundo
mientras `.pill.tag` usa el primero. Así que en A1 el tinte **no puede significar "esto se edita": ya
significa otra cosa en la misma pantalla.**

### A2 marca 5 de 7 bloques, no 7 — y contar nodos no lo veía

```
1b   6 lápices de 7 bloques      la TAPA se queda sin marca:
                                 un glifo inline necesita un final de texto del cual colgarse
1c   de esos 6, uno está RECORTADO   el de la descripción vive dentro del clamp de 3 líneas
                                     (el lápiz en y=861, la caja termina en 736)
```

**El check 1b contaba nodos y daba verde sobre una marca que en pantalla no existe.** Es la forma del punto
invisible de la 078 y de la banda de la ronda 1 que pintaba detrás de `.device`. El 1c mide contra el rect
del ancestro que recorta.

### Los dos "apilado abajo" no son el mismo, y acá se ve cuánto

```
23a  el CTA mide 52px, el patrón de Publicar de la 078
23b  y al reposo está en y=1415 contra un piso de 740 — invisible y no tocable.
     Hay que scrollear 751px (1,9 pantallas) para llegar a Guardar
```

La 078 podía permitírselo porque su formulario entraba en una hoja corta. **La ficha de la web mide casi
dos pantallas, y la web resuelve el pie con una barra FIJA** (`.pk-mobile-cta-bar`, `position: fixed`, más
148px de `padding-bottom` reservados en el body). Las dos cosas que se pidieron —el ritmo de la web y el
CTA de la 078— **se contradicen exactamente en el pie**, y esto es cuánto.

### Adoptar la quilla de la web rompe R359

```
21a  la quilla es 14px (--pk-gutter 0.875rem a ≤480), no los 16 del admin
21b  así que el CTA termina en R361, no en R359 — el borde que d42 fijó y 074/075/078 sostuvieron
21c  y la barra NO se mudó: el ⋮ sigue en R359 → la página tiene DOS bordes derechos
22   y dos izquierdos: texto a 14, tapa a 31 (= 14 quilla + 1 borde + 16 padding del panel)
```

### El ⋮ como único control: borra su costo y hereda otro

```
27a  la barra tiene 2 controles y NINGÚN primario — Guardar bajó al pie, así que el ⋮ no empuja nada.
     Esto BORRA el único costo que la ronda 1 le midió a M1 (empujaba Guardar de R359 a R307)
27b  pero el ⋮ hereda R359 — la esquina que cinco pantallas enseñaron como LA ACCIÓN PRINCIPAL
```

Es la forma inversa de lo que la 074 ronda 1 encontró con `Descartar` heredando el borde del primario.

### El nivel aparece dos veces, y no es el fixture

```
28   el pill de facts (y=89, EDITABLE) y el chip de sección bajo el título (y=567, NO editable)
```

El chip es `section_names`, que es virtual: publicar mete el juego en la sección de su banda. **Mismo
texto, dos rangos, uno se toca y el otro no.**

### Los 49 sin tapa abren sobre un hueco de media pantalla

```
29   el hueco mide 329px — el 44% de la pantalla — y empuja el título a y=523
```

Son exactamente `no_bgg_id` (41) + `bgg_missing` (8), verificado contra la base: de los 435, los 386
`enriched` tienen tapa y los 49 restantes no, 1:1. **Son los juegos que abrís el editor para arreglar.**

### Tres defectos míos que encontraron los checks y la captura

1. **`font: inherit` en el reset le ganó a la regla del título.** `.pg .ed` puesto *después* de `.pg .h1`,
   misma especificidad (0,2,0): el título salía en **Inter 16** en vez de Bebas 30, y la página se veía
   razonable. **Tercera vez en este linaje** — 075-V4 con el `line-height`, la ronda 1 de este mismo sketch
   con el `margin` en atajo, y yo escribí el comentario que lo advertía y lo hice igual. La regla, de una
   vez: **un reset va antes que las reglas de tipo**, y el check 20 lee lo computado.
2. **`.ed .h1` no es `.ed.h1`.** El bloque editable **es** el título, no lo contiene. Con el selector
   descendiente **A1 no pintaba nada y era byte-idéntica a A3** — la variante del tinte y la de "nada", la
   misma página. Un check de conteo de nodos habría pasado.
3. **La quilla de 14 se sumaba a los 16 que `main` trae de la 078** (línea 146), así que el texto quedaba a
   30px — y eso **se leía como el hallazgo esperado** ("es fiel a la web, la web tiene dos bordes"). Un
   borde heredado que se parece al hallazgo que uno busca es la peor clase de falso verde.

## Qué mirar

Abrí **A3** primero y buscá qué te dice que podés tocar algo. Después **A1**: mirá el párrafo entero en
morado, y fijate que el chip *Ingenio estratega* debajo del título está del mismo color **y no se edita**.
Después **A2**: buscá el lápiz de la descripción — no está, se lo comió el clamp — y el de la tapa, que no
existe.

En las tres, bajá hasta `Guardar`: son casi dos pantallas.

## Open (ronda 2)

- **A1 / A2 / A3 sin decidir.** Y ninguna de las tres pasa limpia: A1 choca de color con un elemento no
  editable (25d), A2 no alcanza 2 de 7 bloques (1b/1c), A3 no marca nada (26c).
- **La cuarta salida no está dibujada:** que el affordance no sea por bloque sino **de página** — un
  estado *"estás editando"* declarado una vez. Nombrada, no construida, porque cambia la premisa de E3
  (la ficha editable *en el lugar*).
- **El pie se contradice y hay que elegir**: el CTA de la 078 a y=1415, o la barra fija de la web con sus
  148px reservados. Medido (23b), no resuelto.
- **La quilla: 14 o 16.** Con 14 el cuerpo termina en R361 y la barra en R359. Con 16 se rompe el espejo.
- **D-19j queda pisada para esta página** (título Bebas 30 en vez de 22/600 Inter) y hay que escribirlo
  como decisión, no dejarlo como deriva — es lo que d47 existe para evitar.
- **El nivel duplicado (28) no se tocó.** El chip de sección es `section_names` y no es editable; que el
  mismo texto aparezca dos veces con dos rangos distintos es de la ficha pública, no del editor.
- **La tapa del sketch es el isologo, no la portada real** (`cover_url` vive en R2 y el arnés corre sin
  red). El `aspect-ratio: 1/1.05` y el `object-fit: contain` sí son los de la app, pero una portada real
  apaisa distinto y eso no está visto.
- **No confirmado en dispositivo.** Esta ronda agregó dos hallazgos más que encontró la captura y no el
  número (el lápiz recortado y el choque de color de A1).
- Todo lo abierto en la ronda 1 y en la 078 sigue abierto.


---

# Ronda 3 — ¿dónde ocurre la edición?

> *"I like A1 + a2 with a subtle pencil. should the edit happen 'inline' the field or on a bottom sheet?"*

**El affordance queda decidido: el tinte de d37 MÁS un lápiz sutil.** A1/A2/A3 salieron de la página
(convención de 072). Lo que queda abierto es la pregunta que hiciste.

## La síntesis tapa los dos agujeros que cada mitad tenía sola — y deja uno

```
1b/1c   el lápiz llega a los 7 bloques, se ve y se toca
```

- **el tinte no podía marcar la tapa** (es una imagen, no tiene color de texto que tintar) → el lápiz va
  de insignia en la esquina, que es donde la ficha pública ya pone su control de compartir
  (`absolute right-3 top-3`, `show.ex:551`)
- **el lápiz no podía marcar la descripción** (vivía dentro del clamp de 3 líneas y salía recortado) → sale
  del párrafo y se ancla en la columna de 44px que el clamp ya reserva para el chevron

**Lo que NO se arregló, y se mide en vez de afirmarse:**

```
25    el tinte sigue siendo el MISMO color que el chip de sección (rgb 60,18,105), que NO se edita
25b   el lápiz mide 14×14 contra un título de 36px
```

`--color-primary` y `--color-accent-text` son el mismo hex en claro (medido desde la 074 r3) y no se
arregla sin tocar la paleta. **Así que la desambiguación pasó a depender del glifo, no del tinte** — y el
glifo es lo más chico de la pantalla. "Sutil" tomado literal tiene ese precio.

---

## La respuesta a tu pregunta: **en hoja**, y son cuatro números

El eje se dibujó con **el mismo control en los dos modos** — una sola definición, montada en dos lugares
(check 35a) — para que todo lo de abajo sea sobre *dónde* y no sobre *qué*.

### 1 · Inline, el bloque se multiplica por hasta 11

```
36   name 36→96px (2,7×) · description 72→173 (2,4×) · band 28→305 (10,9×)
     units 22→100 (4,5×) · shelf 22→142 (6,5×) · exp 22→88 (4×)
```

El control del nivel son **tres opciones apiladas con descriptor** — el que la 078 decidió, con los textos
de `vocabulary.ex:24-40`. Contra un pill de 28px no hay forma de que entre sin recortarlo, y recortarlo
sería rehacer una decisión tomada.

### 2 · Y el ritmo entero se corre

```
37   al abrir el nivel inline, todo lo de abajo baja 317px
38   en modo H la ficha de atrás no se mueve NI UN PÍXEL
```

**Éste es el argumento, y no es de preferencia.** La premisa de E3 —la que elegiste sobre E1 y E2— es que
el editor *se ve como la ficha*. Inline, deja de verse como la ficha **exactamente cuando lo estás usando**.
La hoja es lo único que deja el espejo intacto mientras editás, que es lo que d33 compra.

### 3 · El teclado

```
39a   en hoja   el textarea queda en y=315-434, arriba del piso del teclado (448)
39b   inline    queda en y=595-713 → EL TECLADO LO TAPA
```

Inline hereda la posición del bloque, y el bloque está donde la ficha lo puso, **no donde un campo de texto
necesita estar**. La hoja lo sube sola porque `.sheet.form` ya tiene `bottom: 292px` bajo `device.kbd`
(078:537) — o sea que el problema ya estaba resuelto, en la hoja.

### 4 · Y d33 ya lo había contestado, para filas

`d33` — *"cada valor es una fila que abre una hoja"* — es sobre lo que se construyeron seis sketches. No
cubre E3 **literalmente**, porque E3 no tiene filas en la cabecera (el título es un `<h1>`, la descripción
un párrafo clampeado, la tapa una imagen, el nivel un pill). Pero las tres mediciones de arriba llegan al
mismo lugar por caminos que d33 no había recorrido. **Es la regla vieja confirmada en un caso nuevo, no
extendida por analogía.**

### El único punto a favor de inline, dicho igual

En hoja, el mismo control mide distinto: la página tiene quilla de 14 y la hoja padding de 16, así que el
control tiene 4px menos de ancho adentro y los descriptores envuelven distinto (check 35b: `band` 257 vs
249, `exp` 40 vs 25). Es chico, pero es real: **el control que ves al editar no es exactamente el que
verías en la página.**

---

## Qué mirar

Poné **I** y tocá el pill del nivel: mirá cuánto baja todo lo de abajo. Después la descripción, con el
teclado: el campo queda debajo.

Poné **H** y hacé lo mismo: la ficha de atrás no se mueve, y el textarea sube solo.

Y en las dos, buscá el chip *Ingenio estratega* bajo el título — es del mismo morado que todo lo editable,
y es lo único de ese color **sin lápiz**.

## Open (ronda 3)

- **El modo no está decidido por vos todavía** — la medición recomienda la hoja, fuerte.
- **La ambigüedad del tinte no se arregla en la pantalla** (check 25): `--color-primary` y
  `--color-accent-text` son el mismo hex en claro. O se toca la paleta, o el lápiz de 14px es lo único que
  desambigua. **Es el mismo `TODO(palette)` que 073/075 vienen debiendo.**
- **La tapa no se puede editar de verdad** — elegir otra imagen es revertir 01.3.1/D-07, que vació
  `gallery_urls` a propósito. El control de la tapa dice eso y no hace nada.
- **El pie sigue contradiciéndose** (ronda 2, check 23b): el CTA de la 078 a 1,9 pantallas de scroll contra
  la barra fija de la web. Con la hoja decidida esto se vuelve más agudo, no menos: si cada campo abre una
  hoja, el `Guardar` del fondo es el único momento en que volvés a ver la página entera.
- **El lápiz es un glifo nuevo** y 072 había aterrizado en "ningún glifo" después de sacar el `›` y el `⌄`.
  D-19i gobierna el chevron, no el lápiz, así que no lo prohíbe — pero hay que escribirlo como decisión.
- **D-19j y la quilla siguen pisadas** (ronda 2) y siguen sin escribirse como decisión.
- Todo lo abierto en las rondas 1 y 2 y en la 078 sigue abierto.


---

# Ronda 4 — la hoja rota, y el estado que el espejo había borrado

> *"Be sure the bottom sheet looks correct, since now looks broken (not following same design that the
> rest). and for 'state', that should be explicit, not something to figure out on the bottom sheet open
> from the 3 menu dots at top."*

Las dos cosas son defectos míos, no preguntas abiertas. Las dos se arreglaron y quedaron con guarda.

## La hoja: no usé la función que ya existía

La 078 tiene `sheetChrome(head, body)`, y yo armé el marcado a mano: un `<h2>` suelto y un `.sh-hr` que
**no existe en la hoja de estilos**. Lo que se veía:

```
el título       con los estilos del UA, enorme, en vez de .sh-title 18/600
el ✕            en su propia línea DEBAJO, en vez de a la derecha en la misma fila
la agarradera   ausente
el divisor      ausente
```

Todo estaba definido — `.sh-top`, `.grab`, `.sh-head`, `.sh-txt`, `.sh-title`, `.sh-sub`, `.sh-x` — y no
lo usé. **Es la forma que este linaje ya nombró dos veces: leer la prosa de una decisión en vez de su
artefacto.** Acá ni siquiera había que leer: había una función. Ahora es esa función, textual, y el
check 44 asserta la estructura *y* la geometría que la rotura producía (`✕` en la misma fila y a la
derecha, cero `<h2>` sueltos, título 18px/600).

De paso: el anillo de foco de la primera opción salía **negro**, del UA, encima del control decidido.
Ahora es el mismo anillo que usan `.opt`, `.frow` y `.sh-x`.

## El estado: `status` es el CUARTO campo huérfano, y el peor

Medido antes de dibujar:

```
un juego publicado y uno retirado renderizaban una página BYTE-IDÉNTICA
mismo texto · mismo PNG · 92.885 bytes los dos
```

La causa es exactamente la que la ronda 2 ya había nombrado y yo no llevé hasta el final: **la ficha
pública no muestra el estado, así que espejarla lo borró.** La ronda 2 contó tres huérfanos —`units`,
`shelf`, `is_expansion`—; `status` es el cuarto.

**Y es el peor de los cuatro, porque no es un dato más: califica la premisa entera de la página.** Para un
retirado, *"así se ve en la web"* es falso — no se ve en ninguna parte. Por eso no va como una fila entre
las otras: va como una franja bajo la barra, que es lo único que puede hablar de la página entera.

```
41   la franja está en y=56, 39px de alto, sin scrollear y sin nada encima
42   y dice la CONSECUENCIA, no el nombre:
     "Publicado · Así se ve en la web."
     "Retirado · No se ve en la web ni está en el estante."
```

La frase es **textual de 075:941**, donde ya existía para el diagnóstico de BGG. No es una frase nueva.

### El check que de verdad prueba algo es el negativo

```
40a  publicado vs retirado   diffPx 1.096.548 de 1.110.000 (99%)   ← mide el REFLOW, no la franja
40b  sin la franja           diffPx 0                              ← esto sí
```

**El 99% no mide la franja: mide que la franja empuja todo lo de abajo.** Un número enorme sobre un
reflow, y habría pasado igual con una franja en blanco. El 40b saca la franja y los dos estados vuelven a
ser idénticos — que es a la vez la prueba de que la franja es lo único que lleva el estado, y la
reproducción exacta del defecto que la ronda vino a arreglar.

### Y el estado se dice una vez, no tres

```
43   una vez en la página, una en la cabecera de la hoja. El cuerpo de la hoja ya no lo repite.
```

Es la forma que la 077 contó cuando la fila y la hoja decían *"Trayendo datos de BGG"* a 310px una de otra.

## El punto de estado desapareció TRES veces, de tres maneras distintas

Vale escribirlo junto porque es el mismo defecto con tres causas, y **las tres veces los checks de conteo
de nodos pasaron**:

```
078      transparente   `--color-accent` no existe en el tema (se renombró a --color-accent-bg)
079 r4   naranja        los modificadores vivían bajo `.gh-st`, y el espejo borró ese contenedor,
                        así que quedaba el `background: #D9892B` de base — advertencia sobre un estado sano
079 r4   ancho cero     `.dot` no declara `display`, así que un `<span>` vacío se queda `inline`
                        y el alto y el ancho no aplican
```

El check 40c ahora lee **el rect y el color resuelto**, nunca la existencia del nodo, y exige que los dos
estados den colores distintos.

## Y un defecto de mi propio parche, que encontró el navegador

Al insertar la CSS de esta ronda, el `replace` matcheó `.dot.ok { … }` **como subcadena de
`.gh-st .dot.ok { … }`**, así que todo el bloque quedó anidado bajo un selector huérfano: el navegador
parseó `.gh-st .stbar`, la franja no tomaba ni el padding ni el `display: flex`, y el punto se quedaba
`inline` con 0px de ancho. Se vio primero en la captura (el texto pegado al borde) y se confirmó
enumerando `document.styleSheets`. **Un `replace` sobre un selector que es prefijo de otro es un editor
de texto pretendiendo entender CSS.**

## Open (ronda 4)

- **La ronda 3 sigue abierta: I / H sin decidir** (la medición recomienda la hoja).
- **La franja es la única respuesta dibujada.** Las otras dos no se construyeron y valen nombrarse: el
  estado en la cabecera de la ficha (donde 075/078 lo habían decidido, pero ahí rompe el espejo) y una
  fila en `DEL CLUB` sin lápiz (consistente con los otros tres huérfanos, pero a ~1000px de scroll — que
  es justamente "algo que hay que ir a averiguar").
- **La franja gasta 39px de chrome permanente en 434 de 435 casos.** Publicado es lo normal; la franja lo
  anuncia igual. Si molesta, la alternativa es que sólo aparezca cuando el estado NO es publicado — pero
  entonces su ausencia pasa a significar algo, y eso es más difícil de aprender que su presencia.
- **El fondo de la franja para `retirado` usa `--warn`**, que sigue siendo un token local: `TODO(palette)`
  #2, el mismo que 075 dejó abierto.
- **El `Retirado` no tiene sección en la lista** (ronda 1) — la franja dice el estado en el editor, pero la
  lista decidida sigue mandándolo a "Juegos del club" sin marca.
- Todo lo abierto en las rondas 1, 2 y 3 y en la 078 sigue abierto.


---

# Decidido — la edición ocurre en la hoja (2026-09-22)

> *"Yes, the edits happens on the bottom sheet"*

**Las cuatro preguntas están contestadas y los toggles eliminados** (convención de 072: lo que está en
pantalla es LA DECISIÓN y no un menú de decisiones). El check 1 lo asserta como ausencia, para que no
vuelvan de a una.

| ronda | | |
|---|---|---|
| **r1** · dónde vive la transición | **el ⋮** | único control de la barra, abre una hoja |
| **r2** · qué dice que se edita | **el tinte de d37 + un lápiz sutil** | síntesis de A1 y A2 |
| **r3** · dónde ocurre la edición | **en una hoja (d33)** | inline salió de la página |
| **r4** · el estado | **explícito**, en una franja bajo la barra | dice la consecuencia, no el nombre |

Más las premisas del desarrollador: el verbo colapsado (`Retirar` = despublicar), el cuerpo con el ritmo
de la ficha pública (E3) y el CTA apilado de 52px.

## Sacar el modo inline destapó que yo había usado el control equivocado

La 078 tiene **dos** patrones de control, para dos superficies distintas, y ya los había separado:

```
la HOJA DEL BORRADOR (078 r4)      un formulario clásico: `.seg` de tres con descriptor, `.sw`,
                                   `.fld` — todo junto, con UN CTA al final
la HOJA DE CAMPO DEL EDITOR        `.opt` + TICK: una opción por fila, el tick marca la elegida,
(078:1788-1823)                    y elegir CIERRA. Más un `Guardar` propio para los de texto.
```

**Yo había traído el `.seg` de la hoja del borrador al editor.** Mientras el modo inline existía no se
notaba, porque inline el `.seg` es lo correcto — es un formulario en la página. En cuanto la hoja quedó
sola, el editor estaba usando el control de otra superficie. Ahora las hojas son textuales del artefacto
del editor: subtítulo en cada una, tick en la elegida, `Guardar` ancho en los de texto, y el hint de
copias con su número real.

Y con eso apareció un defecto que el modo inline tapaba: **los campos de texto no tenían cómo confirmar.**
Inline tenían un botón `Listo`; en la hoja, escribir el nombre y cerrar con el ✕ lo descartaba en
silencio. Checks 3a/3b: cerrar no escribe, `Guardar` sí y el valor aparece en **los dos** lugares que lo
muestran (el título y la barra).

```
2b   las de elección usan .opt con UN tick, no .seg    band 3/1 · shelf 2/1 · exp 2/1
2d   los de texto llevan su Guardar; los de elección no (elegir ES el commit)
3a   escribir y cerrar con el ✕ no escribe nada
3b   Guardar escribe, cierra, y actualiza título y barra
3c   elegir escribe y cierra de una
3e   el stepper repinta la hoja Y la página detrás
```

El **3e** es el defecto que la 078 encontró en su ronda 3 y que había que no reintroducir: una edición
hecha *dentro* de una hoja que el resto de la pantalla no puede ver es el modelo fallando en silencio.

## Un tercer nodo presente que no dibujaba nada

```
2c   el tick tiene un path de verdad, no un <svg> vacío
```

`P['tick']` no existía en el mapa de iconos, así que `ic('tick')` producía un `<svg>` con `undefined`
adentro: **nodo presente, con tamaño, sin nada pintado.** Lo encontró la captura — la opción actual no
estaba marcada. Es la tercera forma del mismo defecto en este sketch, después del lápiz recortado por el
clamp y del punto de estado (que desapareció tres veces por tres causas distintas). Todos los checks de
marca leen ahora rect y color resuelto.

## Lo que quedó en la página

```
la barra        ‹ · título (aparece al scrollear) · ⋮          R359, sin primario
la franja       ● Publicado · Así se ve en la web.             y=56, 39px, siempre visible
el cuerpo       la ficha pública, con su ritmo:
                pills → tapa → título Bebas 30 → chip de sección → descripción
                → AÑO / DISEÑADORES / ILUSTRADORES / MECÁNICAS / TEMÁTICAS
                → ——— → COPIAS / ESTANTE / ES UNA EXPANSIÓN
el affordance   tinte `--val` + lápiz de 14px en los 7 bloques editables
la edición      cada bloque abre su hoja (.opt + tick, o campo + Guardar)
el ciclo        el ⋮ abre la hoja de ciclo: UN verbo, con diálogo D-19f
el CTA          Guardar, 52px, al pie del formulario
```

## Los cuatro costos que quedan medidos y sin resolver

```
5c   la quilla de 14 de la web deja el cuerpo en R361 y la barra en R359: dos bordes derechos
5f   el tinte es el MISMO hex que el chip de sección, que no se edita — lo único que
     desambigua es un lápiz de 14×14, la marca más chica de la pantalla
5g   el CTA está a 790px de scroll (1,9 pantallas). La web resuelve el pie con una barra FIJA
8a   el ⋮ hereda la esquina que cinco pantallas enseñaron como LA ACCIÓN PRINCIPAL
```

## Open

- **EL `Guardar` DEL EDITOR NO ESCRIBE — hueco encontrado DESPUÉS de marcar el sketch como decidido, y
  registrado acá en vez de dejarlo pasar (d47).** Cada hoja de campo commitea al cerrarse (`setField`
  escribe en `G` y renderiza), y el CTA del pie sólo hace `snack('Cambios guardados')` (índex:1621). **Dos
  puntos de commit y uno solo escribe.**

  La 078 ronda 2 midió exactamente este eje — *la hoja guarda* (A) contra *la hoja prepara* (B) — y la
  ronda 4 lo retiró… **pero lo retiró para la HOJA DEL BORRADOR, que tiene un solo CTA.** El editor se
  quedó con los dos, y nadie decidió cuál manda. Las dos salidas son reales y excluyentes:

  ```
  la hoja escribe      el CTA del pie sobra y hay que borrarlo (y con él se va el
                       patrón de `Publicar` que el desarrollador pidió)
  la hoja prepara      vuelve el estado sucio, vuelve el confirmar-al-salir de 074,
                       y el CTA nace muerto — la octava excepción a la 064
  ```

  **Hasta que se decida, el editor promete algo que no hace.** No se arregló acá porque elegir entre esas
  dos es una ronda, no un parche.
- **No confirmado en dispositivo.** En este linaje el dispositivo encontró ocho veces lo que el arnés no,
  y este sketch agregó cinco más que encontró la captura y no el número.
- **`TODO(palette)`:** el tinte no se puede desambiguar sin tocar la paleta (`--color-primary` y
  `--color-accent-text` son el mismo hex en claro), y `--warn` —el fondo de la franja para retirado—
  sigue siendo un token local. Los dos vienen de 073/075.
- **D-19j y la quilla quedan pisadas para esta página** y hay que escribirlo como decisión, no dejarlo
  como deriva (d47). Lo mismo el lápiz: 072 había aterrizado en "ningún glifo" después de sacar el `›` y
  el `⌄`.
- **El pie sigue contradiciéndose**: el CTA de la 078 contra la barra fija de la web.
- **El retirado no tiene sección en la lista** (r1): la franja lo dice en el editor, pero la lista
  decidida lo manda a "Juegos del club" sin marca.
- **La tapa no se puede editar de verdad** — es una reversión de 01.3.1/D-07, no una pantalla.
- **El guard que falta en el código**: `and g.is_expansion == false` en `section_query(:weight_band)`
  (`catalog.ex:850`).
- **El bug de `bgg_client.ex` sigue sin archivar** — `./` en `name`, `publishers`, `artists`; la página
  pública de Codenames sigue mostrando 3.304 caracteres de *"editado por"*.
- **`publish_game` y `retire_game` siguen sin guard de origen** (`catalog.ex:491`, `:502`). Vive en el
  contexto, no en la pantalla.
