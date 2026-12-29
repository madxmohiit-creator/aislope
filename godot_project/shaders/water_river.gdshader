shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.14, 0.48, 0.56);
uniform vec3 deep_color : source_color = vec3(0.05, 0.21, 0.33);
uniform float flow_speed = 0.08;
uniform float is_waterfall = 0.0;

varying vec3 v_world_pos;

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	// Very gentle calm breathing swell on lake & river surface
	if (is_waterfall < 0.5) {
		float swell = sin(wp.x * 0.22 + TIME * 0.55) * cos(wp.z * 0.19 - TIME * 0.42) * 0.045;
		VERTEX.y += swell;
	}
	v_world_pos = wp.xyz;
}

void fragment() {
	vec2 base_uv = is_waterfall > 0.5 ? UV : v_world_pos.xz * 0.045;
	float t = TIME * flow_speed;

	// Slow dual-layer organic ripples (prevents hyper-fast flicker on 60-144Hz release builds)
	vec2 uv_a = base_uv + vec2(t * 0.35, -t);
	vec2 uv_b = base_uv * 1.45 + vec2(-t * 0.28, -t * 0.72);
	float w1 = sin(uv_a.x * 7.5 + sin(uv_a.y * 4.2) * 0.8) * cos(uv_a.y * 6.8);
	float w2 = sin(uv_b.x * 11.0 - cos(uv_b.y * 8.5) * 0.6) * cos(uv_b.y * 9.5);
	float ripple = clamp((w1 * 0.55 + w2 * 0.45) * 0.5 + 0.5, 0.0, 1.0);

	float foam = 0.0;
	float edge_fade = 1.0;
	if (is_waterfall > 0.5) {
		// Soft silky downward waterfall streaks with feathered side edges
		float streak = sin(UV.x * 36.0) * 0.3 + 0.7;
		float fall = sin((UV.y - TIME * 0.52) * 18.0 + streak * 2.0) * 0.5 + 0.5;
		foam = smoothstep(0.45, 0.92, fall) * 0.78 + 0.16;
		edge_fade = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
		float top_fade = smoothstep(0.0, 0.08, UV.y);
		edge_fade *= top_fade;
	} else {
		foam = smoothstep(0.76, 0.96, ripple) * 0.26;
	}

	ALBEDO = mix(deep_color, shallow_color, ripple * 0.62) + vec3(foam * 0.74);
	ROUGHNESS = mix(0.09, 0.34, foam);
	METALLIC = 0.12;
	SPECULAR = 0.65;
	ALPHA = mix(0.76, 0.94, foam) * edge_fade;
}
