shader_type canvas_item;

// Tiered Sin City kill impact overlay: high-contrast noir monochrome with vivid
// crimson accent isolation and subtle vignette. Driven by ImpactFeel.sin_city.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 col = texture(screen_texture, SCREEN_UV).rgb;
	if (intensity <= 0.001) {
		COLOR = vec4(col, 0.0);
	} else {
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		float bw = smoothstep(0.14, 0.76, luma);
		float red_dom = col.r - max(col.g, col.b);
		float red_mask = smoothstep(0.14, 0.38, red_dom);
		vec3 noir = mix(vec3(bw * 0.94), vec3(min(col.r * 1.45, 1.0), 0.05, 0.06), red_mask);

		vec2 centered = SCREEN_UV - vec2(0.5);
		float vig = 1.0 - smoothstep(0.32, 0.88, length(centered)) * 0.42;
		vec3 out_col = mix(col, noir * vig, intensity);
		COLOR = vec4(out_col, intensity);
	}
}
