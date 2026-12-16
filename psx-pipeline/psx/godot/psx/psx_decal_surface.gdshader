shader_type spatial;
// psx-pipeline: building kit decals with surface layers (normal, ORM, emission maps; psx_surface.gdshaderinc):
// per-pixel lighting, the same dither fade and alpha scissor 0.5 as psx_decal.gdshader.
render_mode cull_back;
#define PSX_SURFACE
#include "res://psx/psx_surface.gdshaderinc"
#include "res://psx/psx_decal.gdshaderinc"
