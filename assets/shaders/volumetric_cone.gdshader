shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, fog_disabled;

// Bold soft additive volumetric streetlamp cone designed to shine brightly
// through the NoirPostFx + AgX tonemapping pipeline (matching NT1 Mission 4).

uniform vec4 cone_color : source_color = vec4(1.0, 0.72, 0.36, 1.0);
uniform float intensity : hint_range(0.0, 2.0) = 0.58;

void fragment() {
	float v_fade = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.35);
	float top_soft = smoothstep(0.0, 0.08, UV.y);
	float fres = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.25);
	float beam = intensity * v_fade * top_soft * fres * 1.45;
	ALBEDO = cone_color.rgb * beam;
	ALPHA = clamp(beam, 0.0, 1.0);
}
