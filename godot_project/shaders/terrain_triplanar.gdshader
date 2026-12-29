shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float weather_wetness;

uniform float snow_line_y = 74.0;
uniform float tree_line_y = 54.0;
uniform float water_level_y = 14.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_color;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += vnoise(p) * a;
		p = p * 2.04 + vec2(11.3, 7.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_color = COLOR.rgb;
}

void fragment() {
	float slope = 1.0 - clamp(v_world_normal.y, 0.0, 1.0);

	// Procedural micro-detail noise: rock strata, soil grain, moss patches & snow sparkle
	float macro_n = fbm(v_world_pos.xz * 0.06);
	float micro_n = fbm(v_world_pos.xz * 0.55);
	float grain = vnoise(v_world_pos.xz * 3.2);
	float strata = sin(v_world_pos.y * 1.4 + macro_n * 5.0) * 0.5 + 0.5;

	float snow_edge = snow_line_y + (macro_n - 0.5) * 14.0;
	float snow_mask = smoothstep(snow_edge - 8.0, snow_edge + 12.0, v_world_pos.y) * (1.0 - smoothstep(0.42, 0.72, slope));
	float rock_mask = smoothstep(0.18, 0.44, slope);

	vec3 base_col = v_color * mix(0.84, 1.14, macro_n) * mix(0.92, 1.08, micro_n);
	vec3 rock_col = mix(vec3(0.32, 0.34, 0.37), vec3(0.48, 0.47, 0.44), strata) * mix(0.85, 1.12, grain);
	vec3 moss_col = vec3(0.22, 0.36, 0.17) * mix(0.85, 1.15, micro_n);

	// Blend moss on flatter shaded faces & stratified granite on cliffs
	base_col = mix(base_col, moss_col, smoothstep(0.62, 0.85, macro_n) * (1.0 - rock_mask) * (1.0 - snow_mask) * 0.42);
	base_col = mix(base_col, rock_col, rock_mask * 0.78);
	base_col = mix(base_col, vec3(0.92, 0.95, 0.98) * mix(0.94, 1.04, grain), snow_mask * 0.82);

	float wet = clamp(weather_wetness * (1.0 - snow_mask * 0.8), 0.0, 1.0);
	ALBEDO = base_col * mix(1.0, 0.68, wet);
	ROUGHNESS = mix(clamp(0.86 + (grain - 0.5) * 0.16 - snow_mask * 0.18, 0.45, 0.96), 0.22, wet);
	SPECULAR = mix(0.28 + snow_mask * grain * 0.22, 0.68, wet);
}
