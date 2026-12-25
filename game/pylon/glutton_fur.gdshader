shader_type spatial;
// El pelaje del cuerpo del Tragón: se estira con la cara y deja libre la panza y la boca. Cada capa es
// una copia de la malla del cuerpo (ver FUR en critter_toon.gdshaderinc).
render_mode diffuse_lambert, shadows_disabled;

#define FACE_BEND
#define SKIN_HOLE
#define FUR
#include "res://critters/critter_toon.gdshaderinc"
