// Photo-scanned PBR surface (Poly Haven CC0), world-space planar mapping on the dominant axis.
// A low-frequency noise breaks up tiling; tint lets one scan serve many buildings.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tex_scale = 0.25;
uniform float normal_strength = 1.0;
uniform float rough_mul = 1.0;
uniform float metal_mul = 1.0;
uniform float macro = 0.25;
uniform float wet = 0.0;
instance uniform float hit_flash = 0.0;

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 a = abs(wn);
	vec2 uv;
	if (a.y > a.x && a.y > a.z) {
		uv = wp.xz;
	} else if (a.x > a.z) {
		uv = vec2(wp.z * sign(wn.x), -wp.y);
	} else {
		uv = vec2(-wp.x * sign(wn.z), -wp.y);
	}
	uv *= tex_scale;
	vec3 col = texture(albedo_tex, uv).rgb * tint;
	float m = texture(noise_tex, wp.xz * 0.011).r;
	col *= 1.0 - macro * 0.5 + macro * m;
	vec3 arm = texture(arm_tex, uv).rgb;
	ALBEDO = col;
	AO = arm.r;
	AO_LIGHT_AFFECT = 0.4;
	float r = clamp(arm.g * rough_mul, 0.04, 1.0);
	ROUGHNESS = mix(r, 0.1, wet * smoothstep(0.4, 0.6, m));
	METALLIC = clamp(arm.b * metal_mul, 0.0, 1.0);
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	float fade = 1.0 - smoothstep(25.0, 110.0, length(VERTEX));
	NORMAL_MAP_DEPTH = normal_strength * (0.35 + 0.65 * fade);
	EMISSION = vec3(1.0, 0.85, 0.7) * hit_flash * 0.5;
}
