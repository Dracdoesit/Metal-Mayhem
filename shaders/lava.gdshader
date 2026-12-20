// Molten pool: flowing crust over a glowing core.
shader_type spatial;
render_mode cull_back, diffuse_burley;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 hot : source_color = vec3(1.0, 0.45, 0.06);
uniform vec3 core : source_color = vec3(1.0, 0.85, 0.4);
uniform vec3 crust : source_color = vec3(0.08, 0.03, 0.02);
uniform float energy = 6.0;
uniform float scale = 0.05;
uniform float speed = 0.02;
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv = wp.xz * scale;
	float t = TIME * speed;
	float a = texture(noise_tex, uv + vec2(t, t * 0.6)).g;
	float b = texture(noise_tex, uv * 2.3 - vec2(t * 1.3, -t)).b;
	float c = texture(noise_tex, uv * 0.6 + vec2(-t * 0.4, t * 0.7)).a;
	float m = a * 0.6 + b * 0.4;
	float glow = smoothstep(0.42, 0.62, m) + c * 0.6;
	float pulse = 0.85 + 0.15 * sin(TIME * 2.0 + wp.x * 0.2);
	vec3 e = mix(hot, core, smoothstep(0.7, 1.0, glow));
	ALBEDO = mix(crust, vec3(0.2, 0.05, 0.0), glow);
	ROUGHNESS = mix(0.9, 0.4, glow);
	EMISSION = e * glow * energy * pulse;
}
