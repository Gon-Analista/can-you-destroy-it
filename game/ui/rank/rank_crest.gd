class_name RankCrest
extends RefCounted
## Escudo de cada rango del mago: un blasón con el borde de su metal (plata los primeros, oro
## después) y su emblema (llama, copo, rayo, montaña con meteoro, ojo arcano y corona). Son los
## iconos `rank_*` de `GameIcons`; se usan en el HUD (x1), el Espejo (x2) y la ceremonia (x4).

const SIZE := Vector2i(17, 19)
const ICONS: Array[StringName] = [&"rank_0", &"rank_1", &"rank_2", &"rank_3", &"rank_4", &"rank_5"]


static func icon(rank: int) -> StringName:
	return ICONS[clampi(WizardRanks.def_of(rank).emblem, 0, ICONS.size() - 1)]


## Dibuja el escudo en `ci`, ocupando `SIZE` por `px` con la esquina en `at`.
static func draw(
	ci: CanvasItem, rank: int, at: Vector2, px: int, tint: Color = Color.WHITE
) -> void:
	var box := Vector2(SIZE * maxi(px, 1))
	GameIcons.draw(ci, icon(rank), at + (box - Vector2.ONE * box.y) * 0.5, box.y, tint)
