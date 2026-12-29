shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform float weather_wind;
global uniform vec3 player_world_pos;

varying float v_height_frac;
varying float v_gust;
varying float v_tip_mask;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	v_height_frac = clamp(VERTEX.y * 1.18, 0.0, 1.0);
	v_tip_mask = smoothstep(0.35, 1.0, v_height_frac);
	float sway_mask = clamp(VERTEX.y * 0.44, 0.0, 1.0);
	vec4 inst_origin = MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);

	// Procedural spatial wind-gust field sweeping smoothly across meadows
	float gust_n = vnoise(inst_origin.xz * 0.055 + vec2(TIME * 0.24, TIME * 0.16));
	v_gust = gust_n;
	float phase = TIME * (0.95 + weather_wind * 0.65) + inst_origin.x * 0.24 + inst_origin.z * 0.18 + gust_n * 3.1;
	float sway_amp = (0.05 + gust_n * 0.14) * (0.35 + weather_wind);
	VERTEX.x += sin(phase) * sway_mask * sway_amp;
	VERTEX.z += cos(phase * 0.78) * sway_mask * sway_amp * 0.72;

	// Soft interactive plant bending away from the walking female explorer
	vec3 world_v = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 to_plant = world_v.xz - player_world_pos.xz;
	float dist = length(to_plant);
	float vert_near = 1.0 - smoothstep(0.0, 2.2, abs(world_v.y - (player_world_pos.y + 0.55)));
	float push = (1.0 - smoothstep(0.22, 1.65, dist)) * vert_near * sway_mask;
	if (push > 0.001 && dist > 0.01) {
		vec2 dir = normalize(to_plant);
		VERTEX.x += dir.x * push * 0.64;
		VERTEX.z += dir.y * push * 0.64;
		VERTEX.y -= push * 0.22;
	}
}

void fragment() {
	// Strong grounded contact AO at soil root + sunlit dew-lit tips + subsurface backlight glow
	float ao = mix(0.42, 1.0, smoothstep(0.0, 0.68, v_height_frac));
	float sheen = mix(0.95, 1.12, v_gust * v_tip_mask);
	vec3 col = COLOR.rgb * mix(0.68, 1.14, v_height_frac) * sheen;

	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.56, v_tip_mask);
	SPECULAR = mix(0.14, 0.48, v_tip_mask);
	AO = ao;
	AO_LIGHT_AFFECT = 0.85;
	// Soft warm emerald-gold translucency when sun shines through blades from behind
	BACKLIGHT = col * mix(0.12, 0.62, v_tip_mask);
}
