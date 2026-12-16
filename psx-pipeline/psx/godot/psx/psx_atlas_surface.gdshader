shader_type spatial;
// psx-pipeline: family atlas (psx_atlas.gdshader) with surface layers: normal, ORM and emission maps
// (psx_surface.gdshaderinc, PsxMaterialLibrary). Per-pixel lighting (a normal map needs it), back faces culled,
// Nearest Mipmap. PsxProp.atlas_material picks it for an atlas whose material has a normal map.
render_mode cull_back;

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap, repeat_disable;
uniform bool use_custom = false;
instance uniform vec2 cell_offset = vec2(0.0);
instance uniform vec4 tint_color = vec4(1.0);   // per-instance tint, LINEAR (PsxProp._apply_tint converts the sRGB tints; crates)
// Per material (PsxProp.atlas_material, from the GLB material extra psx_tint): "instance" = tinted, no variant
// offset (crate plastic); "none" = the variant offset, no tint (crate label). PSX_CLIP (a code-made variant for
// alpha MASK materials): alpha scissor at alpha_clip.
uniform bool offset_on = true;
uniform bool tint_on = true;
uniform float alpha_clip = 0.5;
#include "res://psx/psx_soft.gdshaderinc"
#include "res://psx/psx_wind.gdshaderinc"
#include "res://psx/psx_surface.gdshaderinc"

void vertex() {
	VERTEX = psx_soft(VERTEX, UV2);
	VERTEX = psx_wind_vertex(VERTEX, UV2, MODEL_MATRIX, TIME);
	UV += offset_on ? (use_custom ? INSTANCE_CUSTOM.xy : cell_offset) : vec2(0.0);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	ALBEDO = tex.rgb * (tint_on ? tint_color.rgb : vec3(1.0));
#ifdef PSX_CLIP
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_clip;
#endif
	ROUGHNESS = psx_roughness(UV);
	METALLIC = psx_metallic(UV);
	SPECULAR = specular;
	NORMAL_MAP = psx_normal_map(UV);
	NORMAL_MAP_DEPTH = normal_scale;
	EMISSION = psx_emission(UV);
}
