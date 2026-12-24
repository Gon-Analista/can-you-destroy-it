shader_type spatial;
// La piel de los bichos, con un hueco donde asoma la panza transparente del Tragón.
render_mode diffuse_lambert;

#define FACE_BEND
#define SKIN_HOLE
#include "res://critters/critter_toon.gdshaderinc"
