shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// Rain-slicked puddle decal with feathered oval edge, mirror-low roughness,
// and subtle animated procedural raindrop ripples.

uniform vec4 puddle_tint : source_color = vec4(0.07, 0.16, 0.22, 0.78);
uniform float ripple_speed : hint_range(0.5, 10.0) = 5.2;
uniform float ripple_strength : hint_range(0.0, 0.5) = 0.16;

void fragment() {
	vec2 uv_c = UV * 2.0 - vec2(1.0);
	// Organic warped oval silhouette
	float warp = sin(uv_c.x * 3.1 + uv_c.y * 2.2) * 0.12 + cos(uv_c.y * 4.3 - uv_c.x * 1.9) * 0.08;
	float dist = length(uv_c) + warp;
	float edge = 1.0 - smoothstep(0.58, 0.94, dist);

	float r1 = sin(length(UV - vec2(0.36, 0.44)) * 34.0 - TIME * ripple_speed);
	float r2 = sin(length(UV - vec2(0.68, 0.58)) * 28.0 - TIME * (ripple_speed * 0.88) + 2.1);
	float r3 = sin(length(UV - vec2(0.48, 0.28)) * 32.0 - TIME * (ripple_speed * 1.12) + 4.3);
	float ripple = (r1 * 0.4 + r2 * 0.35 + r3 * 0.25) * ripple_strength;

	ALBEDO = puddle_tint.rgb + vec3(0.08, 0.18, 0.24) * max(ripple, 0.0);
	ALPHA = puddle_tint.a * edge;
	ROUGHNESS = 0.04;
	METALLIC = 0.26;
	SPECULAR = 0.92;
}
