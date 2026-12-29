shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix;

// PASS 1 (Opaque-Only Outlines): Draws crisp depth-silhouette dark ink lines and
// calm 90-degree normal-crease highlights directly over opaque geometry at
// render_priority = -128. NEVER samples hint_screen_texture, so 100% of transparent
// objects (vision cones, volumetric streetlamps, puddles, rain ripples, stencils,
// Ghost's cyan ring) render completely intact right on top!

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;

uniform float u_pixel_size : hint_range(1.0, 6.0) = 2.6;
uniform float u_normal_edge_strength : hint_range(0.0, 1.0) = 0.16;
uniform float u_depth_edge_strength : hint_range(0.0, 1.0) = 0.62;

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
	float depth_edge = smoothstep(0.08, 0.50, depth_diff) * u_depth_edge_strength;

	vec3 n_c = normalize(texture(normal_tex, snapped_uv).xyz * 2.0 - 1.0);
	vec3 n_r = normalize(texture(normal_tex, clamp(snapped_uv + vec2(step_uv.x, 0.0), 0.0, 1.0)).xyz * 2.0 - 1.0);
	vec3 n_l = normalize(texture(normal_tex, clamp(snapped_uv - vec2(step_uv.x, 0.0), 0.0, 1.0)).xyz * 2.0 - 1.0);
	vec3 n_u = normalize(texture(normal_tex, clamp(snapped_uv + vec2(0.0, step_uv.y), 0.0, 1.0)).xyz * 2.0 - 1.0);
	vec3 n_d = normalize(texture(normal_tex, clamp(snapped_uv - vec2(0.0, step_uv.y), 0.0, 1.0)).xyz * 2.0 - 1.0);

	float n_diff = max(
		max(length(n_c - n_r), length(n_c - n_l)),
		max(length(n_c - n_u), length(n_c - n_d))
	);
	float normal_edge = smoothstep(0.75, 1.40, n_diff) * u_normal_edge_strength;

	float ink_amt = clamp(depth_edge * 0.90, 0.0, 0.92);
	float rim_amt = clamp(normal_edge * 0.42, 0.0, 0.42) * (1.0 - ink_amt);
	float total_alpha = clamp(ink_amt + rim_amt, 0.0, 0.92);
	if (total_alpha < 0.02) {
		discard;
	}
	vec3 ink_col = vec3(0.012, 0.018, 0.028);
	vec3 rim_col = vec3(0.45, 0.58, 0.72);
	float blend_rim = rim_amt / max(total_alpha, 0.0001);
	ALBEDO = mix(ink_col, rim_col, blend_rim);
	ALPHA = total_alpha;
}
