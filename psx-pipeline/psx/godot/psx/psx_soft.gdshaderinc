// psx-pipeline 1.16: soft areas of a rigid prop (preset "bag": crisp bags). The body is solid; only the vertices
// weighted in UV2 move (x = seal flap weight, y = corner weight; from the Blender vertex group "soft").
// Model space: width x, height y (origin at the bottom), front +z. PsxSoftBag sets the instance uniforms;
// with soft_dims.x = 0 (every other prop) nothing happens.
instance uniform vec4 soft_dent = vec4(0.0);   // dent: model-space unit direction xyz, amount (0..0.15)
instance uniform vec4 soft_flap = vec4(0.0);   // top seal angle, bottom seal angle (rad), corner pull (m), mid height (m)
instance uniform vec4 soft_dims = vec4(0.0);   // x: flap zone length (m)

vec3 psx_soft(vec3 v, vec2 w) {
	if (soft_dims.x <= 0.0) {
		return v;
	}
	float top = step(soft_flap.w, v.y);
	float ang = mix(soft_flap.y, soft_flap.x, top);
	float d = w.x * soft_dims.x;
	v.z += sin(ang) * d;
	v.y -= (1.0 - cos(ang)) * d * (top * 2.0 - 1.0);
	v.x -= sign(v.x) * soft_flap.z * w.y;
	v.y -= sign(v.y - soft_flap.w) * soft_flap.z * 0.5 * w.y;
	vec3 p = v - vec3(0.0, soft_flap.w, 0.0);
	float along = dot(p, soft_dent.xyz);
	v -= soft_dent.xyz * along * soft_dent.w;
	v += (p - soft_dent.xyz * along) * soft_dent.w * 0.5;
	return v;
}
