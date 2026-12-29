shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float weather_wetness;

uniform float snow_line_y = 74.0;
uniform float tree_line_y = 54.0;
uniform float water_level_y = 14.0;

varying float v_world_y;
varying vec3 v_world_normal;
varying vec3 v_color;

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_y = wp.y;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_color = COLOR.rgb;
}

void fragment() {
	float slope = 1.0 - clamp(v_world_normal.y, 0.0, 1.0);
	float snow_mask = smoothstep(snow_line_y - 8.0, snow_line_y + 12.0, v_world_y) * (1.0 - smoothstep(0.45, 0.72, slope));
	float wet = clamp(weather_wetness * (1.0 - snow_mask * 0.8), 0.0, 1.0);
	vec3 base_col = v_color;
	ALBEDO = base_col * mix(1.0, 0.68, wet);
	ROUGHNESS = mix(0.88 - snow_mask * 0.14, 0.24, wet);
	SPECULAR = mix(0.30, 0.65, wet);
}
