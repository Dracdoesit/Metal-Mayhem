// Speed blur: a light radial blur toward the screen centre, only at the edges of the
// view, that grows with speed. Kept subtle so aiming stays easy.
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - vec2(0.5, 0.55);
	float edge = smoothstep(0.18, 0.6, length(d * vec2(1.0, 1.3)));
	float k = amount * edge * 0.035;
	vec3 c = vec3(0.0);
	for (int i = 0; i < 5; i++) {
		c += texture(screen_tex, uv - d * k * float(i)).rgb;
	}
	COLOR = vec4(c / 5.0, 1.0);
}
