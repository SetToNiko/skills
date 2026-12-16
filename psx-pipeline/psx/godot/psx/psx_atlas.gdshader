shader_type spatial;
// psx-pipeline 1.11: family atlas. One mesh and one material for every variant of a family (soda cans).
// Each instance picks its atlas cell with a UV offset: a PsxProp sets the instance uniform cell_offset
// (PsxProp.set_variant), a MultiMesh sets INSTANCE_CUSTOM.xy and use_custom = true.
// Same look as the pack materials: per-vertex lighting, back faces culled, Nearest Mipmap, no specular.
render_mode vertex_lighting, cull_back, specular_disabled;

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
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
