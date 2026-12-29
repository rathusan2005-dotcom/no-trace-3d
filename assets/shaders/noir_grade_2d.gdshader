shader_type canvas_item;

// PASS 2 (Complete Opaque + Transparent Grade & Pixelation):
// Runs inside CanvasLayer(layer = 0), strictly BELOW MinimalHud(layer = 2).
// Samples the FULL rendered 3D frame (ink outlines + vision cones + volumetric lamp
// beams + flashlights + rain ripples + organic puddles + stencils + Ghost ring!)
// and applies No Trace 1's exact pixelation, Bayer dithering, Prussian-teal split
// toning, shadow floor, film grain, vignette, and Sin City kill impact.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;

uniform float u_pixel_size : hint_range(1.0, 6.0) = 2.6;
uniform float u_retro_dither : hint_range(0.0, 1.0) = 0.50;
uniform float u_color_steps = 28.0;
uniform float u_contrast = 1.08;
uniform float u_saturation = 1.18;
uniform float u_grain_strength = 0.0095;
uniform float u_vignette_strength = 0.27;
uniform vec3 u_shadow_tint = vec3(0.80, 0.96, 1.10);
uniform vec3 u_shadow_floor = vec3(0.014, 0.026, 0.044);
uniform float u_impact_sin_city : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float bayer4x4(ivec2 pos) {
	int x = pos.x & 3;
	int y = pos.y & 3;
	int idx = y * 4 + x;
	if (idx == 0) return 0.0 / 16.0;
	if (idx == 1) return 8.0 / 16.0;
	if (idx == 2) return 2.0 / 16.0;
	if (idx == 3) return 10.0 / 16.0;
	if (idx == 4) return 12.0 / 16.0;
	if (idx == 5) return 4.0 / 16.0;
	if (idx == 6) return 14.0 / 16.0;
	if (idx == 7) return 6.0 / 16.0;
	if (idx == 8) return 3.0 / 16.0;
	if (idx == 9) return 11.0 / 16.0;
	if (idx == 10) return 1.0 / 16.0;
	if (idx == 11) return 9.0 / 16.0;
	if (idx == 12) return 15.0 / 16.0;
	if (idx == 13) return 7.0 / 16.0;
	if (idx == 14) return 13.0 / 16.0;
	return 5.0 / 16.0;
}

void fragment() {
	vec2 tex_size = vec2(textureSize(screen_tex, 0));
	float px_sz = max(1.0, u_pixel_size);
	vec2 grid = max(tex_size / px_sz, vec2(1.0));
	vec2 snapped_uv = (floor(SCREEN_UV * grid) + vec2(0.5)) / grid;

	vec3 col = texture(screen_tex, snapped_uv).rgb;

	// Contrast & saturation lift
	col = max(vec3(0.0), (col - 0.14) * u_contrast + 0.14);
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = max(vec3(0.0), mix(vec3(luma), col, u_saturation));

	// Guaranteed Prussian-slate shadow floor (zero crushed blacks)
	float toe_mask = 1.0 - smoothstep(0.0, 0.25, luma);
	col = col + u_shadow_floor * toe_mask;

	// Deep cool Prussian-teal shadow tint
	float shadow_mask = clamp(1.0 - smoothstep(0.02, 0.44, luma), 0.0, 1.0);
	col *= mix(vec3(1.0), u_shadow_tint, shadow_mask * 0.62);

	// 4x4 Bayer ordered dithering gated to lit transitions
	ivec2 px = ivec2(floor(SCREEN_UV * grid));
	float bayer = bayer4x4(px) - 0.5;
	float steps = max(8.0, u_color_steps);
	float dither_gate = smoothstep(0.05, 0.22, luma);
	vec3 quantized = floor(max(vec3(0.0), col) * steps + bayer * u_retro_dither * dither_gate + 0.5) / steps;
	col = mix(col, quantized, 0.36 * u_retro_dither * dither_gate);

	// 18 FPS pixel-snapped film grain
	float grain_frame = floor(TIME * 18.0);
	vec2 grain_coord = floor(SCREEN_UV * grid) + vec2(grain_frame * 17.3, grain_frame * 31.7);
	float grain = (hash12(grain_coord) - 0.5) * u_grain_strength;
	col = max(vec3(0.0), col + grain);

	// Unified Sin City kill impact frame (stark B&W + blazing crimson isolation)
	float sin_amt = clamp(u_impact_sin_city, 0.0, 1.0);
	if (sin_amt > 0.001) {
		float imp_luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
		float ink_bw = smoothstep(0.11, 0.58, imp_luma);
		vec3 bw = mix(vec3(0.025, 0.03, 0.04), vec3(0.92, 0.94, 0.95), ink_bw);
		float red_dom = smoothstep(0.07, 0.28, col.r - max(col.g, col.b));
		vec3 crimson_pop = vec3(max(col.r * 1.48, 0.78), col.g * 0.16, col.b * 0.16);
		col = mix(col, mix(bw, crimson_pop, red_dom), sin_amt);
	}

	// Radial noir vignette
	vec2 centered = SCREEN_UV - vec2(0.5);
	float dist = length(centered) * 1.4142;
	float vig = 1.0 - smoothstep(0.56, 1.12, dist) * u_vignette_strength;
	col *= vig;

	COLOR = vec4(col, 1.0);
}
