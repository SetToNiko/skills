// psx-pipeline 1.16: soft areas of a rigid prop. The body is solid; only the vertices weighted in UV2 move.
// soft_dims.y picks the preset: 0 = "bag" (PsxSoftBag), 1 = "cap" (PsxSoftCap). With soft_dims.x = 0 (every
// other prop) nothing happens.
// Bag (crisp bags): UV2 x = seal flap weight, y = corner weight (from the Blender vertex group "soft").
//   Model space: width x, height y (origin at the bottom), front +z.
// Cap (unstructured caps, pipeline unreleased): UV2 x = crown height weight (0 at the band, 1 at the apex),
//   1 - UV2 y = crown mask (glTF flips V: Blender v = 1 on the crown arrives as 0). Origin = crown opening
//   centre, front (logo) +z. Only crown vertices above the band (weight > 0) move.
instance uniform vec4 soft_dent = vec4(0.0);   // dent: model-space unit direction xyz, amount (bag 0..0.35, cap 0..0.2)
instance uniform vec4 soft_flap = vec4(0.0);   // bag: top seal angle, bottom seal angle (rad), corner pull (m), mid height (m)
                                               // cap: wobble x, wobble z (m), squash (fraction of the crown height), 0
instance uniform vec4 soft_dims = vec4(0.0);   // bag: x = flap zone length (m). cap: x = crown top y, y = 1, z = band top y
instance uniform vec4 soft_crush = vec4(0.0);  // cap: lasting crush, model-space unit direction xyz, amount (0..0.35)

vec3 psx_soft_cap(vec3 v, vec2 w) {
	float mask = 1.0 - w.y;
	float u = w.x;
	if (mask < 0.5 || u <= 0.0) {
		return v;
	}
	float top = soft_dims.x;
	float band = soft_dims.z;
	float span = max(top - band, 0.005);
	float t = clamp((v.y - band) / span, 0.0, 1.0);
	// squash: the crown top drops by squash * crown height; the part above the band compresses, bulging a little
	float k = clamp(1.0 - soft_flap.z * top / span, 0.1, 1.0);
	float bulge = 1.0 + (1.0 - k) * 0.25 * sin(3.14159 * t);
	v.x *= bulge;
	v.z *= bulge;
	v.y = band + (v.y - band) * k;
	// dent (springs back) and crush (lasting): compress the crown along the direction, about its middle
	vec3 c = vec3(0.0, band + span * 0.5 * k, 0.0);
	vec3 p = v - c;
	float along = dot(p, soft_dent.xyz);
	v -= soft_dent.xyz * along * soft_dent.w * u;
	p = v - c;
	along = dot(p, soft_crush.xyz);
	v -= soft_crush.xyz * along * soft_crush.w * u;
	v += (p - soft_crush.xyz * along) * soft_crush.w * 0.3 * u;
	// wobble: the crown top sways sideways (at most ~1 cm), the band stays
	v.x += soft_flap.x * u * u;
	v.z += soft_flap.y * u * u;
	return v;
}

vec3 psx_soft(vec3 v, vec2 w) {
	if (soft_dims.x <= 0.0) {
		return v;
	}
	if (soft_dims.y > 0.5) {
		return psx_soft_cap(v, w);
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
