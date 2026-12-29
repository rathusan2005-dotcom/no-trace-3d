shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;

uniform vec4 cone_color : source_color = vec4(0.37, 0.76, 0.83, 1.0);
uniform float peak_alpha : hint_range(0.0, 1.0) = 0.24;
uniform float edge_boost : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float r_frac = clamp(UV.x, 0.0, 1.0);
	float ang_frac = clamp(abs(UV.y), 0.0, 1.0);
	float core_glow = exp(-r_frac * 2.4) * 0.52 + pow(1.0 - r_frac, 1.55) * 0.70;
	float outer_fade = smoothstep(1.0, 0.66, r_frac);
	float side_soft = 1.0 - smoothstep(0.56, 1.0, ang_frac);
	float edge_hi = smoothstep(0.68, 0.98, ang_frac) * edge_boost * outer_fade;
	vec3 col = cone_color.rgb * (1.0 + 0.42 * exp(-r_frac * 3.0) * side_soft + edge_hi * 0.35);
	float alpha = clamp(peak_alpha * core_glow * outer_fade * side_soft + edge_hi * peak_alpha * 0.22, 0.0, 0.75);
	ALBEDO = col;
	ALPHA = alpha;
}
