// Generic triplanar PBR surface: paint, metal, concrete, ground. Grime, wear, panel lines.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

uniform vec3 albedo : source_color = vec3(0.5);
uniform vec3 albedo2 : source_color = vec3(0.12, 0.1, 0.08);
uniform vec3 albedo3 : source_color = vec3(0.3);
uniform float grime : hint_range(0.0, 1.0) = 0.3;
uniform float variation : hint_range(0.0, 1.0) = 0.3;
uniform float cracks : hint_range(0.0, 1.0) = 0.0;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.7;
uniform float rough_var : hint_range(0.0, 1.0) = 0.25;
uniform float tex_scale = 0.25;
uniform float normal_strength = 0.6;
uniform float panel = 0.0;
uniform float stripes = 0.0;
uniform vec3 stripe_color : source_color = vec3(0.9, 0.7, 0.05);
uniform float edge_wear = 0.0;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
uniform float clearcoat_amt = 0.0;
uniform float wet = 0.0;
uniform bool world_space = false;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// runtime damage / flash
uniform float hit_flash = 0.0;
uniform float char_amount = 0.0;
uniform float cloak = 0.0;
uniform float frozen = 0.0;
uniform float dent = 0.0;     // battle damage: dents the panels and scuffs the paint
uniform float dent_geo = 1.0; // 0 on wheels, so only the bodywork changes shape

varying vec3 tp_pos;
varying vec3 tp_nrm;

void vertex() {
	if (dent > 0.0 && dent_geo > 0.0 && !world_space) {
		// crumple: vertices sink toward the part's centre in uneven lumps. The offset
		// depends only on position, so vertices shared by a hard edge move together.
		float len = length(VERTEX);
		if (len > 0.05) {
			float n = textureLod(noise_tex, VERTEX.xz * 0.37 + VERTEX.y * 0.21, 0.0).r;
			float d = dent * dent_geo * 0.065 * smoothstep(0.35, 0.8, n);
			VERTEX -= (VERTEX / len) * d * clamp(len / 0.4, 0.0, 1.0);
		}
	}
	if (world_space) {
		tp_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		tp_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	} else {
		tp_pos = VERTEX;
		tp_nrm = NORMAL;
	}
}

vec4 tri(sampler2D s, vec3 p, vec3 w) {
	return texture(s, p.zy) * w.x + texture(s, p.xz + 0.37) * w.y + texture(s, p.xy + 0.71) * w.z;
}

// one sample on the dominant axis: used for the fine detail layers, far cheaper than triplanar
vec4 mono(sampler2D s, vec3 p, vec3 w) {
	vec2 uv = (w.x > w.y && w.x > w.z) ? p.zy : ((w.y > w.z) ? p.xz + 0.37 : p.xy + 0.71);
	return texture(s, uv);
}

void fragment() {
	vec3 w = pow(abs(tp_nrm), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = tp_pos * tex_scale;
	vec4 n1 = tri(noise_tex, p, w);
	vec4 n2 = mono(noise_tex, p * 3.7, w);
	// fade fine grain with distance so big floors read as surfaces, not static
	float dist_fade = 1.0 - smoothstep(12.0, 70.0, length(VERTEX));
	n2 = mix(vec4(0.5), n2, 0.35 + 0.65 * dist_fade);
	float gm = smoothstep(0.42, 0.78, n1.r * 0.55 + n2.g * 0.45 + (grime - 0.5) * 0.6);
	// panel seams
	float pl = 0.0;
	if (panel > 0.0) {
		vec3 q = abs(fract(tp_pos / panel + 0.5) - 0.5) * panel;
		float lx = (w.x > 0.5) ? min(q.y, q.z) : ((w.y > 0.5) ? min(q.x, q.z) : min(q.x, q.y));
		pl = 1.0 - smoothstep(0.012, 0.035, lx);
	}
	vec3 col = albedo * mix(1.0 - variation * 0.5, 1.0 + variation * 0.5, n1.g);
	col = mix(col, albedo3, smoothstep(0.55, 0.9, n2.r) * variation);
	if (stripes > 0.0) {
		float s = step(0.5, fract((tp_pos.x + tp_pos.z + tp_pos.y * 0.0) / stripes));
		col = mix(col, stripe_color, s);
	}
	col = mix(col, albedo2, gm * grime);
	col *= 1.0 + (n2.b - 0.5) * mix(0.36, 0.05, clearcoat_amt);
	float ck = smoothstep(0.55, 0.85, n1.a) * cracks;
	col *= 1.0 - ck * 0.75;
	col *= 1.0 - pl * 0.55;
	// edge wear: bright bare metal where fine noise peaks
	float wear = smoothstep(0.78, 0.92, n2.b * 0.6 + n1.g * 0.5) * edge_wear;
	col = mix(col, vec3(0.55, 0.55, 0.56), wear);
	// scuffs: paint scraped back to bare metal in streaks as the car takes damage
	vec4 nb = mono(noise_tex, tp_pos * 0.09, w);
	// only painted panels scuff (tires and rubber stay as they are)
	float scuff = smoothstep(0.72, 0.85, nb.g * 0.65 + nb.b * 0.45) * dent * (1.0 - step(0.6, roughness));
	col = mix(col, vec3(0.36, 0.35, 0.34), scuff * 0.6);
	col = mix(col, vec3(0.03, 0.025, 0.02), clamp(char_amount * (0.5 + n1.r), 0.0, 0.92));
	col = mix(col, vec3(0.6, 0.85, 1.0), frozen * 0.7);
	ALBEDO = col;
	METALLIC = clamp(metallic * (1.0 - gm * grime * 0.7) + wear * 0.8, 0.0, 1.0);
	float r = roughness + (n2.g - 0.5) * rough_var + gm * grime * 0.3 + ck * 0.2;
	r = mix(r, 0.08, wet * smoothstep(0.35, 0.6, n1.r));
	r = mix(r, 0.15, frozen);
	// Dirt and exposed metal interrupt the gloss instead of reflecting through damage.
	float abrasion = clamp(scuff + wear + char_amount + gm * grime, 0.0, 1.0);
	CLEARCOAT = clearcoat_amt * (1.0 - abrasion) * (1.0 - cloak);
	CLEARCOAT_ROUGHNESS = mix(0.13, 0.55, abrasion);
	ROUGHNESS = clamp(r + 0.32 * abrasion * clearcoat_amt, 0.04, 1.0);
	NORMAL_MAP = mono(normal_tex, p * 1.7, w).rgb;
	NORMAL_MAP_DEPTH = normal_strength * (1.0 + ck * 2.0) * (0.3 + 0.7 * dist_fade);
	EMISSION = emission_color * emission_energy + vec3(1.0, 0.85, 0.7) * hit_flash * 0.5;
	if (cloak > 0.0) {
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		ALBEDO = mix(ALBEDO, vec3(0.0), cloak);
		EMISSION += vec3(0.0, 0.9, 1.0) * fres * cloak * 3.0;
	}
}
