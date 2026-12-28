# SpriteCook: los iconos de los dos juegos

Los iconos de «Can you destroy it?» y de «Are u a wizard?» están pintados con [SpriteCook](https://www.spritecook.ai/api-docs).
Se generan de nueve en nueve (12 créditos la hoja, a 1K, con el fondo ya transparente) y `tools/icons/build.py` los recorta,
los aclara, les pone un filo de tinta y monta los compuestos (Potencia, Tamaño, runas).

## La clave nunca va al repo

`tools/icons/spritecook.py` la lee de la variable `SPRITECOOK_API_KEY`. En la nube, el entorno tiene que permitir
`api.spritecook.ai`.

## Añadir iconos

1. `python3 tools/icons/spritecook.py mi_hoja "a golden bell" "a red heart" ...` (nueve dibujos, en inglés).
2. Apunta cada casilla (`"mi_hoja/0"` a `"mi_hoja/8"`) en `ART` (este juego) o `WIZARD` (el otro) de `build.py`.
3. `python3 tools/icons/build.py --sheet /tmp/hoja.png` y míralos también a 24 y 16 px. Para el otro juego,
   `--wizard ../are-u-a-wizard/game/ui/icons`.

El estilo lo marca la hoja `basico`, que se manda como referencia en cada petición. Lo eligió el equipo entre tres
(píxel, pintado y dibujado).

## Lo que se pidió en cada hoja

| Hoja | Casillas 0 a 8 |
| --- | --- |
| `basico` | a flame; a snowflake crystal; a lightning bolt (sin usar); a swirling gust of wind; a chunk of cracked brown rock; a violet four-pointed arcane star; a glossy magenta mana droplet; a golden padlock; a green check mark |
| `hechizos` | a golden-yellow lightning bolt; a steel shield with gold rim; a silver sword with gold hilt, diagonal; a violet hypnotic spiral; a green glowing beast paw print; a wooden magic wand with a golden sparkle at its tip; a brass pocket clock; a glossy red heart; a radiant golden star-shaped burst of light |
| `equipo` | a cream parchment speech bubble, blank; a wizard staff with a blue crystal head, diagonal; a purple pointed wizard hat with gold band; a blue wizard robe; a brown leather boot; a cut turquoise relic gem set in gold; a brown boot with a white feathered wing; a coiled metal spring with an upward arrow; a pair of spread white feathered wings |
| `efectos` | a glowing magic target circle with concentric rings; a bubbling puddle of orange lava; a dark storm cloud with a yellow lightning bolt; a green snail; a red heart dripping blood; a blue droplet with a white plus sign on it; a blue droplet with a golden coin; a golden blowing horn with sound waves; a fiery phoenix with raised wings |
| `artes` | a blazing yellow sun with curling flares; an ice-blue dragon head in profile; a constellation of bright golden stars joined by glowing lines; a violet curved slash tearing space open; a horned stone titan head with glowing eyes; a teal hurricane funnel; a horned demon skull with red glowing eyes; a white burst of light where six coloured beams meet; a golden shooting star with a blue tail |
| `mago` | three orange fire sparks flying in a row; a meteor fireball with a flaming tail; a cyan crystal breaking in two; a blue crystal pushed upward by two curved arrows; a golden bell; a round flask of glowing blue potion; a blue droplet circled by two arrows; a golden hourglass; a flame and an ice shard clashing |
| `buho` | a brown boot with two upward blue arrows; a white fluffy cloud with upward blue arrows; a cute blue owl facing front; a cute orange owl holding a small flame; a white owl wing; a leather pouch with crystals sticking out; a cute chubby golden hamster face with mouth open; three colourful crystals floating above a violet ring; a cyan crystal dart flying with speed lines |
| `castillo` | a pile of three grey-beige cut stones; a cluster of cyan crystal shards; a violet teardrop with a white star inside; a pale pink pure droplet with sparkles; a stone pedestal pylon with a floating magenta crystal; a pedestal pylon with a magenta crystal shooting yellow lightning; a stone castle tower with blue roof; a bone-white skull with violet glowing eyes; a ring of crimson thorns |
| `nucleo` | a violet magic eye with slit pupil; a pink crystal heart split by a crack; a pink heart with an open eye in the middle; an open spellbook with glowing blue pages; a closed purple grimoire with gold clasp; a pink piggy bank with a gold coin; a roaring campfire of three tall flames; a violet swirling vortex; a grey stone brick wall |
| `runas` | a blank dark octagonal carved stone tablet, no symbol; a glowing yellow rune: arrow splitting into three prongs; a glowing magenta rune: zigzag bouncing arrow; a glowing red rune: one upward arrow piercing two horizontal bars; a glowing violet rune: three concentric rings; a glowing green rune: wheat sprout; a glowing white rune: simple X cross; a violet hexagonal gem with light rays; a violet gem wrapped in violet flame |
| `rangos` | a silver heater shield emblem with a flame; a blue heater shield emblem with a snowflake; a purple heater shield emblem with a lightning bolt; a bronze heater shield emblem with a mountain; a magenta heater shield emblem with a four-pointed star; a royal gold heater shield emblem with a crown; two open wizard hands with an orange fire orb above; two interlocked brass gears; two stacked golden chevrons pointing up |
| `botones` | a white computer mouse seen from above; a white computer mouse seen from above with its LEFT button painted gold; a white computer mouse seen from above with its RIGHT button painted gold; a white computer mouse seen from above with BOTH buttons painted gold; a silver studio microphone; a silver studio microphone crossed out by a red slash; a dark red droplet with a crack; a green heart with a white cross; a pale yellow crescent moon with two stars |
| `magos` | bust portrait of an old wizard with white beard, plain blue hat and robe; bust portrait of the same old wizard, teal hat with silver band; bust portrait of the same old wizard, purple hat with gold band; bust portrait of the same old wizard, burnt-orange hat with gold band and gem; bust portrait of the same old wizard, magenta hat with stars; bust portrait of the same old wizard, white and gold hat with crown and glowing eyes; a blue ceramic bowl with a magenta droplet above; a golden five-pointed star; a golden square corner bracket ornament, L-shaped, top-left corner |
| `fiesta` | a pair of bold pink and gold music notes (escuela del baile en el otro juego); disco ball; golden bell; party hat; trumpet; maraca; smiling star; heart; gift box (sin usar) |
| `sortilegios_1` a `sortilegios_5` | uno por hechizo de «Are u a wizard?», en el orden de `SPELLS` en `build.py`; las dos últimas filas de la 5 son modificadores |
| `mejoras_1` a `mejoras_4` | uno por mejora de hechizo; en la 4, además, la muerte y la maldición |
| `retoques` | los que salieron cortados por el borde o se leían mal en pequeño |
| `equipo_1` a `equipo_5` | uno por pieza de equipo de «Are u a wizard?» (`GEAR` en `build.py`); las cuatro últimas de la 5, sin usar |
| `ingredientes` | el hechizo Haste; polvo, ascua, escarcha, pluma, corazón de estrella y poción; pergamino y libro, sin usar |
