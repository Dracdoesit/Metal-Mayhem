// Holographic advertising panel: blocky made-up logo, scrolling colour bands,
// scanlines and an occasional flicker. Unshaded and emissive so it glows in fog and
// reflects in wet streets.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix;
uniform vec3 col_a : source_color = vec3(0.1, 0.9, 1.0);
uniform vec3 col_b : source_color = vec3(1.0, 0.2, 0.8);
uniform float seed = 1.0;
uniform float energy = 2.2;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.13) * 43758.5453); }

void fragment() {
	vec2 uv = UV;
	float t = TIME;
	// which of three slides is showing; slides change every 4 s with a glitch
	float slide = floor(t * 0.25 + seed);
	float glitch = step(0.94, fract(t * 0.25 + seed)) * (hash(vec2(floor(uv.y * 40.0), floor(t * 20.0))) - 0.5) * 0.08;
	uv.x += glitch;
	// blocky logo: a symmetric 6x5 grid pattern picked by the slide number
	vec2 cell = floor(vec2(abs(uv.x - 0.5) * 2.0 * 3.0, (uv.y - 0.18) * 7.0));
	float logo = step(0.45, hash(cell + slide * 3.1)) * step(0.0, cell.y) * step(cell.y, 4.0) * step(cell.x, 2.0);
	// scrolling text-like strip near the bottom
	float strip_y = step(0.78, uv.y) * step(uv.y, 0.9);
	float strip = strip_y * step(0.5, hash(vec2(floor((uv.x + t * 0.25) * 18.0), slide)));
	vec3 c = mix(col_a, col_b, smoothstep(0.2, 0.8, sin(uv.y * 3.0 + t * 0.8 + seed) * 0.5 + 0.5));
	float frame = 1.0 - step(0.03, uv.x) * step(uv.x, 0.97) * step(0.03, uv.y) * step(uv.y, 0.97);
	float scan = 0.75 + 0.25 * sin(uv.y * 220.0 - t * 6.0);
	float flicker = 0.9 + 0.1 * step(0.97, hash(vec2(floor(t * 12.0), seed)));
	float lit = clamp(logo + strip * 0.8 + frame, 0.0, 1.0);
	// dark screen glass with the bright content on top
	vec3 glass = vec3(0.015, 0.02, 0.035) + c * 0.06;
	ALBEDO = mix(glass, c * energy * scan * flicker, lit);
}
