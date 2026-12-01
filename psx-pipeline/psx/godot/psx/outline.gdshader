// Highlight border for the aimed object (psx-pipeline). A copy of the mesh, scaled from its centre,
// with the front faces culled, so only a border shows around the object. Scaling from the centre has
// no cracks on flat-shaded low-poly meshes (a normal-based outline breaks at hard edges).
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;

uniform vec3 center = vec3(0.0);
uniform vec3 grow = vec3(1.1);
uniform vec4 color : source_color = vec4(1.0, 0.85, 0.25, 1.0);

void vertex() {
	VERTEX = center + (VERTEX - center) * grow;
}

void fragment() {
	ALBEDO = color.rgb;
}
