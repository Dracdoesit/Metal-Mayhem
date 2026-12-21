// Static studio lighting for specular reflections. No per-frame scene capture.
shader_type sky;

void sky() {
	vec3 d = EYEDIR;
	vec3 room = mix(vec3(0.014, 0.017, 0.024), vec3(0.09, 0.12, 0.17),
		smoothstep(-0.08, 0.75, d.y));
	vec2 ceiling = d.xz / max(d.y, 0.001);
	float strips = 1.0 - smoothstep(0.09, 0.14, abs(abs(ceiling.x) - 0.54));
	strips *= 1.0 - smoothstep(1.25, 1.4, abs(ceiling.y));
	float rim = 1.0 - smoothstep(0.055, 0.11, abs(d.y - 0.18));
	vec3 panel = mix(vec3(0.52, 0.78, 1.0), vec3(1.0, 0.64, 0.37), smoothstep(-0.6, 0.6, d.x));
	COLOR = room + vec3(3.2, 3.4, 3.8) * strips + panel * rim * 0.95;
}
