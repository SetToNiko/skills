// psx-pipeline batch 7d: the shared in-engine wind (S4) in the vertex shader. PsxWind sets the material uniform
// psx_wind (the wind velocity, world m/s) on every material it registered, each frame; a mesh opts in with the
// instance uniform wind_span (mode 0 = off: every other prop is unaffected). PsxWind.displace() in GDScript is the
// same formula (tests, CPU users): change both together.
// Modes (wind_span.x):
//   1 hanging cloth (awning valance, noren; PsxClothWind): weight = (wind_span.y - y) / wind_span.z (0 at the top
//     edge, 1 at the hem); the hem swings with the wind; wind_push = a pusher (model xyz) and how far the panels part
//     (w, m): vertices move sideways away from it within wind_wave.z, and back along wind_wave.w (+1 / -1 model z).
//   2 cable (PsxCable, sway mode): weight = 4 t (1 - t), t = UV2.x along the cable: the middle swings, the ends stay.
//   3 ears (sack knot, PsxSoftSack): weight = ((y - wind_span.y) / wind_span.z)^2: the tips flutter both ways.
// wind_span.w = metres of swing per m/s of wind; wind_wave.x = swings per second, wind_wave.y = a phase seed.
uniform vec4 psx_wind = vec4(0.0);
instance uniform vec4 wind_span = vec4(0.0);
instance uniform vec4 wind_wave = vec4(1.0, 0.0, 0.5, 1.0);
instance uniform vec4 wind_push = vec4(0.0);

vec3 psx_wind_vertex(vec3 v, vec2 w2, mat4 model, float time) {
	float mode = wind_span.x;
	if (mode < 0.5) {
		return v;
	}
	vec3 lw = (inverse(model) * vec4(psx_wind.xyz, 0.0)).xyz;
	float amp = wind_span.w;
	float ph = 6.28318 * wind_wave.x * time + wind_wave.y;
	if (mode < 1.5) {
		float wgt = clamp((wind_span.y - v.y) / max(wind_span.z, 0.001), 0.0, 1.0);
		vec3 d = lw * amp * wgt * (0.65 + 0.35 * sin(ph + v.x * 2.0));
		v += d;
		v.y += length(d) * 0.35 * wgt;
		if (wind_push.w > 0.0) {
			float dx = v.x - wind_push.x;
			float f = clamp(1.0 - abs(dx) / max(wind_wave.z, 0.01), 0.0, 1.0);
			float side = dx >= 0.0 ? 1.0 : -1.0;
			v.x += side * wind_push.w * f * wgt;
			v.z += wind_wave.w * wind_push.w * 0.6 * f * wgt;
			v.y += wind_push.w * 0.25 * f * wgt;
		}
		return v;
	}
	if (mode < 2.5) {
		float t = clamp(w2.x, 0.0, 1.0);
		float wgt = 4.0 * t * (1.0 - t);
		vec3 d = lw * amp * wgt * (0.6 + 0.4 * sin(ph + t * 2.5));
		v += d;
		v.y += length(d) * 0.3;
		return v;
	}
	float e = clamp((v.y - wind_span.y) / max(wind_span.z, 0.001), 0.0, 1.0);
	e *= e;
	float o = sin(ph + v.x * 40.0 + v.z * 40.0);
	vec3 side = vec3(-lw.z, 0.0, lw.x);
	v += (lw * (0.6 + 0.4 * o) + side * 0.5 * o) * amp * e;
	return v;
}
