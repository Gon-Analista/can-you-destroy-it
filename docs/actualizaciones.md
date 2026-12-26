# Actualizaciones automáticas

Al abrir el juego, el título pregunta a Cloudflare si hay algo más nuevo. Si lo hay, sale la pantalla de carga
("TRAYENDO LAS NOVEDADES"), se bajan **sólo los archivos que cambian**, el juego se reinicia solo y el título dice
"¡EL VALLE TIENE NOVEDADES!". Sin internet, o si algo falla, se juega con lo que ya hay. La partida guardada no se toca.

## Cómo se publica

Cada push a `main` que toque `game/` lanza `.github/workflows/actualizaciones.yml`: importa el proyecto, pasa unas pruebas
rápidas, exporta y sube el resultado a **Cloudflare Pages**. Si una prueba falla, no se publica nada.

Antes de subirlo **prueba el paquete exportado** (`tests/tools/pack_check.gd`), que no es igual que el proyecto: al exportar, los
`.tres` se convierten y pueden perder datos. Compara todos con los del proyecto y juega la primera noche del castillo. En local,
borrar antes `game/.godot/exported`: guarda los recursos ya convertidos aunque cambie su script.

Al final comprueba lo publicado con el código del juego (`tests/tools/updates_live.gd`).

Se instala una vez (hecho el 2026-12-25 en `https://can-you-destroy-it.pages.dev`):

1. En Cloudflare, copiar el **Account ID** y crear un **API token** con el permiso *Account → Cloudflare Pages → Edit*.
2. En GitHub, *Settings → Secrets and variables → Actions*, añadir `CLOUDFLARE_ACCOUNT_ID` y `CLOUDFLARE_API_TOKEN`.
3. Lanzar "Publicar actualización" en la pestaña *Actions* y copiar la dirección del proyecto (`https://….pages.dev`) en
   la clave `updates/url` de `[application]`, en `game/project.godot`. **Vacía = actualizaciones apagadas.**
   No poner una dirección que no sea nuestra: el juego ejecuta lo que haya en ella. Por lo mismo, no borrar el
   proyecto de Pages mientras haya juegos instalados.
4. Exportar y repartir el juego una vez más: los de antes no saben actualizarse.

## El .exe de itch.io

Lo compila otro servicio (Parzel) con cada push a `main`, y es lo que descarga quien no tiene el juego. Rechaza el commit si
el código nombra un `res://archivo` que no está en él o si hay plugins del editor activados: `python3 tools/check_parzel.py` lo
comprueba y hay que pasarlo antes de cada push. Usa Godot 4.7.2; el workflow, la misma versión. Si un push no compila, el
aviso sale en su pestaña *Resumen*.

Esa copia no lleva fecha. La primera vez que se abre baja lo publicado (unos pocos archivos si ya venía al día) y desde
entonces sabe qué versión es. Si se descarga otra copia, el paquete de la anterior se tira (`Updates.base_id`).

## Cómo funciona

| Pieza | Qué hace |
|---|---|
| `tools/publish_update.py` | Convierte la exportación en `manifest.json` (ruta → huella sha256) y un archivo por huella. |
| `game/autoload/updates.gd` | Primer autoload: monta el paquete guardado en `user://updates/` antes que nada. No llega con las actualizaciones: tocarlo lo mínimo. |
| `game/title/updater.gd` | Busca, baja, comprueba las huellas y junta el paquete. Sí llega con las actualizaciones. |
| `game/title/title_screen.gd` | `_start_loading`: busca con el título ya a la vista y enseña la descarga. Abajo, la versión y su estado (`Updater.describe`). |

- Vale para cualquier juego instalado, sea de la fecha que sea: compara con lo que tiene cada uno.
- Los ajustes de `project.godot` (teclas nuevas, parámetros globales de shaders) también viajan.
- Si una actualización no llega al título dos veces seguidas, se tira y se vuelve al juego instalado.
- En el editor no se ve: se prueba con una exportación y `-- --updates-url=http://127.0.0.1:8000`, sirviendo
  `build/updates` con `python3 -m http.server`.

## Qué obliga a descargar el juego entero otra vez

Cambiar de versión de Godot (4.7 a 4.8), añadir, quitar o renombrar un autoload, o añadir una GDExtension (GodotSteam).
En los dos primeros casos el juego instalado se da cuenta solo y no se actualiza. Los cambios en `updates.gd` también
llegan sólo con una descarga nueva.

Límites de Cloudflare Pages gratis: 20.000 archivos (hoy, unos 3.400) y 25 MiB por archivo (hoy, 8 como mucho).
