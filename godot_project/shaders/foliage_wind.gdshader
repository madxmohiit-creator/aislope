shader_type spatial;
render_mode cull_disabled, diffuse_burley;

global uniform float weather_wind;
global uniform vec3 player_world_pos;

void vertex() {
	float sway_mask = clamp(VERTEX.y * 0.38, 0.0, 1.0);
	vec4 inst_origin = MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	float phase = TIME * (0.95 + weather_wind * 0.65) + inst_origin.x * 0.35 + inst_origin.z * 0.28;

	// Gentle ambient wind sway
	VERTEX.x += sin(phase) * sway_mask * 0.12 * (0.35 + weather_wind);
	VERTEX.z += cos(phase * 0.78) * sway_mask * 0.08 * (0.35 + weather_wind);

	// Soft interactive plant bending away from the walking female explorer
	vec3 world_v = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 to_plant = world_v.xz - player_world_pos.xz;
	float dist = length(to_plant);
	float vert_near = 1.0 - smoothstep(0.0, 2.2, abs(world_v.y - (player_world_pos.y + 0.6)));
	float push = (1.0 - smoothstep(0.2, 1.55, dist)) * vert_near * sway_mask;
	if (push > 0.001 && dist > 0.01) {
		vec2 dir = normalize(to_plant);
		VERTEX.x += dir.x * push * 0.58;
		VERTEX.z += dir.y * push * 0.58;
		VERTEX.y -= push * 0.18;
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.84;
}
