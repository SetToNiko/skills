// psx-pipeline: surface layers (normal / ORM / emission maps) for the pack's custom shaders, with the same
// conventions as the pack StandardMaterial3D copies (PsxMaterialLibrary): tangent-space normal map, OpenGL Y+
// (glTF), strength normal_scale (live library bump); ORM map R = 1, G roughness, B metallic: with use_orm the
// uniforms roughness / metallic MULTIPLY the map (library scales), else they are the values. Nearest Mipmap.
// PsxMaterialLibrary.setup / apply set every uniform; the shaders that include this are per-pixel lit.
uniform sampler2D normal_tex : hint_normal, filter_nearest_mipmap, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_nearest_mipmap, repeat_disable;
uniform sampler2D emission_tex : source_color, hint_default_black, filter_nearest_mipmap, repeat_disable;
uniform bool use_normal = false;
uniform bool use_orm = false;
uniform float normal_scale = 1.0;
uniform float roughness = 1.0;
uniform float metallic = 0.0;
uniform float specular = 0.0;
uniform float emission_energy = 0.0;

vec3 psx_normal_map(vec2 uv) {
	return use_normal ? texture(normal_tex, uv).rgb : vec3(0.5, 0.5, 1.0);
}

float psx_roughness(vec2 uv) {
	return clamp(use_orm ? texture(orm_tex, uv).g * roughness : roughness, 0.0, 1.0);
}

float psx_metallic(vec2 uv) {
	return clamp(use_orm ? texture(orm_tex, uv).b * metallic : metallic, 0.0, 1.0);
}

vec3 psx_emission(vec2 uv) {
	return texture(emission_tex, uv).rgb * emission_energy;
}
