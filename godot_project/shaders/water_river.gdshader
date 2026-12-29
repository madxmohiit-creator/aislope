shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.14, 0.48, 0.56);
uniform vec3 deep_color : source_color = vec3(0.05, 0.21, 0.33);
uniform float flow_speed = 0.08;
uniform float is_waterfall = 0.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += vnoise(p) * a;
		p = p * 2.08 + vec2(5.2, 1.7);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	if (is_waterfall < 0.5) {
		float swell = (vnoise(wp.xz * 0.14 + vec2(TIME * 0.18, -TIME * 0.14)) - 0.5) * 0.09;
		VERTEX.y += swell;
	}
	v_world_pos = wp.xyz;
}

void fragment() {
	float t = TIME * flow_speed;
	float ripple = 0.0;
	float foam = 0.0;
	float edge_fade = 1.0;

	if (is_waterfall > 0.5) {
		// Organic domain-warped silky waterfall streaks
		vec2 wuv = vec2(UV.x * 14.0, (UV.y - TIME * 0.42) * 8.5);
		float n1 = fbm(wuv);
		float n2 = fbm(wuv * 1.8 + vec2(n1 * 1.4, -TIME * 0.25));
		ripple = n1;
		foam = smoothstep(0.32, 0.80, n2) * 0.82 + 0.14;
		edge_fade = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x) * smoothstep(0.0, 0.08, UV.y);
	} else {
		// Calm domain-warped FBM ripples & subtle caustics
		vec2 p = v_world_pos.xz * 0.09;
		float warp_x = fbm(p + vec2(t * 0.45, -t * 0.85));
		float warp_y = fbm(p * 1.3 + vec2(-t * 0.35, t * 0.65));
		float n_a = fbm(p * 1.4 + vec2(warp_x, warp_y) * 1.15 + vec2(t * 0.25, -t * 0.55));
		float n_b = fbm(p * 2.5 - vec2(warp_y, warp_x) * 0.75 + vec2(-t * 0.22, -t * 0.42));
		ripple = clamp(n_a * 0.6 + n_b * 0.4, 0.0, 1.0);
		foam = smoothstep(0.68, 0.90, ripple) * 0.24;
	}

	ALBEDO = mix(deep_color, shallow_color, smoothstep(0.25, 0.82, ripple)) + vec3(foam * 0.72);
	ROUGHNESS = mix(0.08, 0.36, foam);
	METALLIC = 0.12;
	SPECULAR = 0.66;
	ALPHA = mix(0.76, 0.94, foam) * edge_fade;
}
