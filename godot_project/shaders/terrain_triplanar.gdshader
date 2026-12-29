shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float weather_wetness;

uniform float snow_line_y = 74.0;
uniform float water_level_y = 14.0;
uniform float world_half_size = 340.0;
uniform float tex_scale = 0.14;
uniform float normal_strength = 1.0;

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_orm : filter_linear_mipmap, repeat_enable;

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_orm : filter_linear_mipmap, repeat_enable;

uniform sampler2D snow_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_orm : filter_linear_mipmap, repeat_enable;

uniform sampler2D sand_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_orm : filter_linear_mipmap, repeat_enable;

uniform sampler2D world_ao_map : filter_linear, repeat_disable;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_color;

vec3 triplanar_sample(sampler2D tex, vec3 wp, vec3 w) {
	vec3 sx = texture(tex, wp.zy * tex_scale).rgb;
	vec3 sy = texture(tex, wp.xz * tex_scale).rgb;
	vec3 sz = texture(tex, wp.xy * tex_scale).rgb;
	return sx * w.x + sy * w.y + sz * w.z;
}

vec3 height_blend(vec3 a, float ha, vec3 b, float hb, float blend_w, float depth) {
	float ma = ha + (1.0 - blend_w);
	float mb = hb + blend_w;
	float m = max(ma, mb) - depth;
	float fa = max(ma - m, 0.0);
	float fb = max(mb - m, 0.0);
	return (a * fa + b * fb) / max(0.0001, fa + fb);
}

float height_blend_f(float a, float ha, float b, float hb, float blend_w, float depth) {
	float ma = ha + (1.0 - blend_w);
	float mb = hb + blend_w;
	float m = max(ma, mb) - depth;
	float fa = max(ma - m, 0.0);
	float fb = max(mb - m, 0.0);
	return (a * fa + b * fb) / max(0.0001, fa + fb);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_color = COLOR.rgb;
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	vec3 tw = pow(abs(wn), vec3(4.0));
	tw /= max(0.0001, tw.x + tw.y + tw.z);

	// World-space baked AO & moisture lookup
	vec2 w_uv = clamp((v_world_pos.xz + world_half_size) / (world_half_size * 2.0), 0.0, 1.0);
	vec4 w_diag = texture(world_ao_map, w_uv);
	float world_ao = w_diag.g;
	float world_moist = w_diag.b;
	float slope = 1.0 - clamp(wn.y, 0.0, 1.0);

	// Sample real PBR Albedo, Normal, and packed ORM (R=AO, G=Roughness, B=Height)
	vec3 g_alb = triplanar_sample(grass_albedo, v_world_pos, tw);
	vec3 g_nrm = triplanar_sample(grass_normal, v_world_pos, tw);
	vec3 g_orm = triplanar_sample(grass_orm, v_world_pos, tw);

	vec3 r_alb = triplanar_sample(rock_albedo, v_world_pos, tw);
	vec3 r_nrm = triplanar_sample(rock_normal, v_world_pos, tw);
	vec3 r_orm = triplanar_sample(rock_orm, v_world_pos, tw);

	vec3 s_alb = triplanar_sample(snow_albedo, v_world_pos, tw);
	vec3 s_nrm = triplanar_sample(snow_normal, v_world_pos, tw);
	vec3 s_orm = triplanar_sample(snow_orm, v_world_pos, tw);

	vec3 d_alb = triplanar_sample(sand_albedo, v_world_pos, tw);
	vec3 d_nrm = triplanar_sample(sand_normal, v_world_pos, tw);
	vec3 d_orm = triplanar_sample(sand_orm, v_world_pos, tw);

	// Height-based material splat weights
	float sand_w = clamp((1.0 - smoothstep(water_level_y - 0.5, water_level_y + 2.4, v_world_pos.y)) * max(world_moist, 0.35), 0.0, 1.0);
	float rock_w = smoothstep(0.16, 0.42, slope);
	float snow_w = smoothstep(snow_line_y - 10.0, snow_line_y + 10.0, v_world_pos.y) * (1.0 - smoothstep(0.38, 0.68, slope));

	// Modulate base grass albedo softly with vertex biome tint (meadow vs forest vs birch terrace)
	vec3 col = g_alb * mix(vec3(1.0), v_color * 1.45, 0.48);
	vec3 nrm = g_nrm;
	float micro_ao = g_orm.r;
	float rough = g_orm.g;
	float h_cur = g_orm.b;

	// Height-blend sand beaches & river gravel
	col = height_blend(col, h_cur, d_alb, d_orm.b, sand_w, 0.16);
	nrm = height_blend(nrm, h_cur, d_nrm, d_orm.b, sand_w, 0.16);
	micro_ao = height_blend_f(micro_ao, h_cur, d_orm.r, d_orm.b, sand_w, 0.16);
	rough = height_blend_f(rough, h_cur, d_orm.g, d_orm.b, sand_w, 0.16);
	h_cur = mix(h_cur, d_orm.b, sand_w);

	// Height-blend triplanar stratified cliff rock
	col = height_blend(col, h_cur, r_alb, r_orm.b, rock_w, 0.18);
	nrm = height_blend(nrm, h_cur, r_nrm, r_orm.b, rock_w, 0.18);
	micro_ao = height_blend_f(micro_ao, h_cur, r_orm.r, r_orm.b, rock_w, 0.18);
	rough = height_blend_f(rough, h_cur, r_orm.g, r_orm.b, rock_w, 0.18);
	h_cur = mix(h_cur, r_orm.b, rock_w);

	// Height-blend alpine snow filling rock crevices first
	col = height_blend(col, h_cur, s_alb, s_orm.b, snow_w, 0.14);
	nrm = height_blend(nrm, h_cur, s_nrm, s_orm.b, snow_w, 0.14);
	micro_ao = height_blend_f(micro_ao, h_cur, s_orm.r, s_orm.b, snow_w, 0.14);
	rough = height_blend_f(rough, h_cur, s_orm.g, s_orm.b, snow_w, 0.14);

	// Rain/storm wetness & shoreline dampness
	float shore_wet = smoothstep(water_level_y + 1.2, water_level_y - 0.2, v_world_pos.y) * world_moist;
	float wet = clamp(max(weather_wetness, shore_wet * 0.85) * (1.0 - snow_w * 0.85), 0.0, 1.0);

	ALBEDO = col * mix(1.0, 0.66, wet);
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = mix(clamp(rough, 0.18, 0.96), 0.20, wet);
	SPECULAR = mix(0.28 + snow_w * 0.22, 0.68, wet);
	AO = clamp(micro_ao * world_ao, 0.22, 1.0);
	AO_LIGHT_AFFECT = 0.72;
}
