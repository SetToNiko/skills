shader_type spatial;
// psx-pipeline 1.11: family atlas. One mesh and one material for every variant of a family (soda cans).
// Each instance picks its atlas cell with a UV offset: a PsxProp sets the instance uniform cell_offset
// (PsxProp.set_variant), a MultiMesh sets INSTANCE_CUSTOM.xy and use_custom = true.
// Same look as the pack materials: per-vertex lighting, back faces culled, Nearest Mipmap, no specular.
render_mode vertex_lighting, cull_back, specular_disabled;

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap, repeat_disable;
uniform bool use_custom = false;
instance uniform vec2 cell_offset = vec2(0.0);
#include "res://psx/psx_soft.gdshaderinc"

void vertex() {
	VERTEX = psx_soft(VERTEX, UV2);
	UV += use_custom ? INSTANCE_CUSTOM.xy : cell_offset;
}

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
