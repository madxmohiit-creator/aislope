shader_type spatial;
render_mode cull_disabled, diffuse_burley;

global uniform float weather_wind;

void vertex() {
	float sway_mask = clamp(VERTEX.y * 0.35, 0.0, 1.0);
	vec4 wp = MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	float phase = TIME * (1.5 + weather_wind) + wp.x * 0.35 + wp.z * 0.28;
	VERTEX.x += sin(phase) * sway_mask * 0.16 * (0.35 + weather_wind);
	VERTEX.z += cos(phase * 0.8) * sway_mask * 0.11 * (0.35 + weather_wind);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.82;
}
