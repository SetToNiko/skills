// psx-pipeline: building kit decals (PsxBuildingDecal). One material for every decal of a kit (the decal atlas);
// each decal sets the instance uniform `fade` (0 = hidden .. 1 = full) from its deterioration threshold.
// PSX_SURFACE defined (psx_decal_surface.gdshader): the surface layers too (psx_surface.gdshaderinc).
// The fade is an ordered 4x4 dither (no alpha blending, PS1-like), on top of the atlas alpha scissor (0.5).
uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap, repeat_disable;
instance uniform float fade = 1.0;

const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	ivec2 p = ivec2(FRAGCOORD.xy) % 4;
	float t = (BAYER[p.y * 4 + p.x] + 0.5) / 16.0;
	if (c.a < 0.5 || fade < t) {
		discard;
	}
	ALBEDO = c.rgb;
#ifdef PSX_SURFACE
	ROUGHNESS = psx_roughness(UV);
	METALLIC = psx_metallic(UV);
	SPECULAR = specular;
	NORMAL_MAP = psx_normal_map(UV);
	NORMAL_MAP_DEPTH = normal_scale;
	EMISSION = psx_emission(UV);
#else
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
#endif
}
