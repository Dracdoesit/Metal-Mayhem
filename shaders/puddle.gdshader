// Rain puddles on the road: an irregular mirror-smooth patch that picks up reflections.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.04, 0.045, 0.05);
uniform float seed = 0.0;

void fragment() {
	vec2 c = UV - 0.5;
	float n = texture(noise_tex, UV * 0.6 + seed).r * 0.6 + texture(noise_tex, UV * 1.7 + seed * 2.0).g * 0.4;
	float m = 0.5 - length(c) * 1.1 + (n - 0.5) * 0.7;
	if (m < 0.0) discard;
	float edge = smoothstep(0.0, 0.12, m);
	ALBEDO = tint;
	METALLIC = 0.0;
	ROUGHNESS = mix(0.35, 0.02, edge);
	SPECULAR = 0.7;
}
