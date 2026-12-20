// Moody arena sky: gradient, drifting cloud layers, optional storm lightning.
shader_type sky;
uniform vec3 top : source_color = vec3(0.1, 0.05, 0.03);
uniform vec3 horizon : source_color = vec3(0.5, 0.25, 0.1);
uniform vec3 ground : source_color = vec3(0.02);
uniform vec3 sun_color : source_color = vec3(1.0, 0.8, 0.6);
uniform float clouds = 0.6;
uniform float lightning = 0.0;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col = mix(horizon, top, smoothstep(0.0, 0.55, h));
	col = mix(col, ground, smoothstep(0.0, -0.08, h));
	if (h > 0.0) {
		vec2 uv = d.xz / (h + 0.12);
		float t = TIME * 0.004;
		float c1 = texture(noise_tex, uv * 0.18 + vec2(t, 0.0)).r;
		float c2 = texture(noise_tex, uv * 0.5 + vec2(t * 1.7, t)).g;
		float cl = smoothstep(0.38, 0.8, c1 * 0.7 + c2 * 0.4) * clouds * smoothstep(0.0, 0.2, h);
		vec3 ccol = mix(horizon * 0.35, horizon * 1.1 + sun_color * 0.08, c2);
		ccol += vec3(0.7, 0.75, 1.0) * lightning * c1 * 2.0;
		col = mix(col, ccol, cl);
	}
	// sun glow
	float sd = max(dot(d, LIGHT0_DIRECTION), 0.0);
	col += sun_color * (pow(sd, 400.0) * 6.0 + pow(sd, 12.0) * 0.35) * LIGHT0_ENERGY * 0.4;
	col += vec3(0.6, 0.65, 1.0) * lightning * 0.4 * smoothstep(-0.1, 0.5, h);
	COLOR = col;
}
