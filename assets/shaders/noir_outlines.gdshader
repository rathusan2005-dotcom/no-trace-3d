shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix;

// PASS 1 (Opaque-Only Depth Silhouette Ink): Draws subtle dark outer depth-silhouette
// ink directly over opaque geometry at render_priority = -128. NEVER samples
// hint_screen_texture or normal_tex (no CAD wireframe normal-crease lines), so 100%
// of transparent objects (vision cones, volumetric streetlamps, puddles, rain ripples,
// stencils, Ghost's cyan ring) render completely intact right on top.

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

uniform float u_pixel_size : hint_range(1.0, 6.0) = 2.6;
uniform float u_normal_edge_strength : hint_range(0.0, 1.0) = 0.0;
uniform float u_depth_edge_strength : hint_range(0.0, 1.0) = 0.42;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float linear_depth(vec2 uv, mat4 inv_proj) {
	float raw = texture(depth_tex, uv).x;
	vec4 view = inv_proj * vec4(uv * 2.0 - 1.0, raw, 1.0);
	return -view.z / max(abs(view.w), 0.0001);
}

void fragment() {
	vec2 tex_size = vec2(textureSize(depth_tex, 0));
	float px_sz = max(1.0, u_pixel_size);
	vec2 grid = max(tex_size / px_sz, vec2(1.0));
	vec2 snapped_uv = (floor(SCREEN_UV * grid) + vec2(0.5)) / grid;
	vec2 step_uv = vec2(1.0) / grid;

	float d_c = linear_depth(snapped_uv, INV_PROJECTION_MATRIX);
	float d_r = linear_depth(clamp(snapped_uv + vec2(step_uv.x, 0.0), 0.0, 1.0), INV_PROJECTION_MATRIX);
	float d_l = linear_depth(clamp(snapped_uv - vec2(step_uv.x, 0.0), 0.0, 1.0), INV_PROJECTION_MATRIX);
	float d_u = linear_depth(clamp(snapped_uv + vec2(0.0, step_uv.y), 0.0, 1.0), INV_PROJECTION_MATRIX);
	float d_d = linear_depth(clamp(snapped_uv - vec2(0.0, step_uv.y), 0.0, 1.0), INV_PROJECTION_MATRIX);

	float depth_diff = (
		max(0.0, d_r - d_c) +
		max(0.0, d_l - d_c) +
		max(0.0, d_u - d_c) +
		max(0.0, d_d - d_c)
	);
	float depth_edge = smoothstep(0.22, 0.78, depth_diff) * u_depth_edge_strength;
	float total_alpha = clamp(depth_edge * 0.72, 0.0, 0.72);
	if (total_alpha < 0.02) {
		discard;
	}
	vec3 ink_col = vec3(0.010, 0.016, 0.026);
	ALBEDO = ink_col;
	ALPHA = total_alpha;
}
