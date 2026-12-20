// Glass window bands on city buildings: separate panes with frames, a per-pane tint and
// interior, sky reflections by day, and a random pattern of lit rooms at night.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec3 glass : source_color = vec3(0.16, 0.24, 0.32);
uniform vec3 frame : source_color = vec3(0.12, 0.12, 0.13);
uniform float pane_w = 1.7;
uniform bool night = false;
uniform vec3 lit_a : source_color = vec3(1.0, 0.78, 0.45);
uniform vec3 lit_b : source_color = vec3(0.6, 0.85, 1.0);
uniform float lit_energy = 2.6;

varying vec3 wpos;
varying vec3 wnrm;

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// run along whichever horizontal axis the face spans
	float u = abs(wnrm.x) > 0.5 ? wpos.z : wpos.x;
	float side = abs(wnrm.x) > 0.5 ? sign(wnrm.x) * 7.0 : sign(wnrm.z) * 13.0;
	float cell = floor(u / pane_w);
	float fu = fract(u / pane_w);
	float fv = fract(wpos.y / 3.6 + 0.22);
	float fr = step(fu, 0.06) + step(0.94, fu) + step(fv, 0.05) + step(0.45, fv) * step(fv, 0.48);
	fr = clamp(fr, 0.0, 1.0);
	float r = h21(vec2(cell + side, floor(wpos.y / 3.6)));
	float r2 = h21(vec2(cell * 1.7 + 3.0, floor(wpos.y / 3.6) + side));
	vec3 col = glass * (0.75 + r * 0.5);
	// blinds pulled part way down in some rooms
	float blind = step(r2, 0.3) * step(1.0 - fv, 0.2 + r * 0.5);
	col = mix(col, vec3(0.55, 0.52, 0.46), blind * 0.7);
	ALBEDO = mix(col, frame, fr);
	METALLIC = mix(0.85, 0.6, fr);
	ROUGHNESS = mix(0.04 + r * 0.06, 0.5, fr);
	if (night) {
		float on = step(0.45, r2);
		vec3 lc = mix(lit_a, lit_b, step(0.75, r));
		EMISSION = lc * lit_energy * on * (1.0 - fr) * (0.6 + 0.4 * r);
	} else {
		// a faint view into lit interiors keeps glass from reading as flat paint
		EMISSION = vec3(0.1, 0.16, 0.22) * 0.6 * (1.0 - fr) * (0.5 + r);
	}
}
