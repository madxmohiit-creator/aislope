shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled;

uniform vec3 shallow_color : source_color = vec3(0.14, 0.44, 0.52);
uniform vec3 deep_color : source_color = vec3(0.06, 0.20, 0.29);
uniform float flow_speed = 1.1;
uniform float is_waterfall = 0.0;

void fragment() {
	vec2 uv_flow = UV + vec2(0.0, -TIME * flow_speed);
	float ripple = sin(uv_flow.x * 22.0 + TIME * 2.0) * cos(uv_flow.y * 16.0 - TIME * 2.8) * 0.5 + 0.5;
	float foam = smoothstep(0.70, 0.96, ripple) * (0.28 + is_waterfall * 0.72);
	float edge_fade = is_waterfall > 0.5 ? smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x) : 1.0;

	ALBEDO = mix(deep_color, shallow_color, ripple * 0.55) + vec3(foam * 0.82);
	ROUGHNESS = mix(0.08, 0.36, foam);
	METALLIC = 0.10;
	ALPHA = mix(0.82, 0.96, foam) * edge_fade;
}
