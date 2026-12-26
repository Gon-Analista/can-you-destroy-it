shader_type spatial;
// La piel de los de la horda: la de los bichos (critter_toon) más el dibujo de cada materia, los ojos y
// lo que brilla solo, todo en una sola malla con huesos (ver tools/blender/horde_rig.py).
render_mode diffuse_lambert;
#define FOE
#include "res://critters/critter_toon.gdshaderinc"
