// Harbour water: two scrolling noise layers make small moving waves; low roughness
// lets screen-space reflections mirror cranes and ships, and a fresnel term brightens
// the surface at grazing angles.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.03, 0.16, 0.24);
uniform vec3 shallow : source_color = vec3(0.08, 0.32, 0.38);
uniform float scale = 0.035;
uniform float speed = 0.03;
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv = wp.xz * scale;
	float t = TIME * speed;
	float a = texture(noise_tex, uv + vec2(t, t * 0.7)).r;
	float b = texture(noise_tex, uv * 2.7 - vec2(t * 1.4, -t * 0.5)).g;
	float h = a * 0.6 + b * 0.4;
	// fake a normal from the height field's screen derivatives
	vec3 n = normalize(vec3(-dFdx(h) * 30.0, 1.0, -dFdy(h) * 30.0));
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(n, 0.0)).xyz, 0.35));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(deep, shallow, h) + fres * 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.7;
	ROUGHNESS = 0.04 + h * 0.06;
}
