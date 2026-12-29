class_name WeatherDayNight
extends Node3D

@export_range(0.0, 24.0) var hour_of_day: float = 10.2
@export var auto_cycle: bool = false
@export var sun_light: DirectionalLight3D
@export var world_env: WorldEnvironment
@export var player_path: NodePath

var weather_mode: String = "clear"
var _player: Node3D = null
var _rain_particles: CPUParticles3D = null
var _snow_particles: CPUParticles3D = null

func _ready() -> void:
	if not player_path.is_empty():
		_player = get_node_or_null(player_path) as Node3D
	_setup_precipitation()
	_apply_atmosphere()

func _setup_precipitation() -> void:
	_rain_particles = CPUParticles3D.new()
	_rain_particles.amount = 450
	_rain_particles.lifetime = 0.85
	_rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain_particles.emission_box_extents = Vector3(24.0, 1.0, 24.0)
	_rain_particles.direction = Vector3(0.08, -1.0, 0.0)
	_rain_particles.initial_velocity_min = 20.0
	_rain_particles.initial_velocity_max = 26.0
	var r_mesh := BoxMesh.new()
	r_mesh.size = Vector3(0.04, 0.8, 0.04)
	_rain_particles.mesh = r_mesh
	_rain_particles.emitting = false
	add_child(_rain_particles)

	_snow_particles = CPUParticles3D.new()
	_snow_particles.amount = 380
	_snow_particles.lifetime = 3.2
	_snow_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_snow_particles.emission_box_extents = Vector3(26.0, 1.0, 26.0)
	_snow_particles.direction = Vector3(0.15, -1.0, 0.05)
	_snow_particles.initial_velocity_min = 2.6
	_snow_particles.initial_velocity_max = 4.2
	var s_mesh := SphereMesh.new()
	s_mesh.radius = 0.09
	s_mesh.height = 0.18
	_snow_particles.mesh = s_mesh
	_snow_particles.emitting = false
	add_child(_snow_particles)

func _process(delta: float) -> void:
	if auto_cycle:
		hour_of_day = fposmod(hour_of_day + delta * 0.18, 24.0)
	if _player:
		var p := _player.global_position + Vector3(0.0, 18.0, 0.0)
		if _rain_particles:
			_rain_particles.global_position = p
		if _snow_particles:
			_snow_particles.global_position = p
	_apply_atmosphere()

func set_weather(mode: String) -> void:
	weather_mode = mode
	if _rain_particles:
		_rain_particles.emitting = mode in ["rain", "storm"]
	if _snow_particles:
		_snow_particles.emitting = mode == "snow"
	var wet := 1.0 if mode == "storm" else (0.78 if mode == "rain" else 0.0)
	var wind := 1.35 if mode == "storm" else (0.75 if mode in ["rain", "snow"] else 0.35)
	RenderingServer.global_shader_parameter_set("weather_wetness", wet)
	RenderingServer.global_shader_parameter_set("weather_wind", wind)
	_apply_atmosphere()

func set_hour(h: float) -> void:
	hour_of_day = fposmod(h, 24.0)
	_apply_atmosphere()

func _apply_atmosphere() -> void:
	var phase := ((hour_of_day - 6.0) / 24.0) * TAU
	var elev := sin(phase) * 1.15
	var day := clampf((sin(elev) + 0.1) / 0.55, 0.0, 1.0)
	if sun_light:
		sun_light.rotation.x = -elev
		sun_light.rotation.y = cos(phase) * 1.0 + 0.6
		var weather_mul := 0.3 if weather_mode in ["rain", "storm"] else (0.55 if weather_mode in ["overcast", "snow", "fog"] else 1.0)
		sun_light.light_energy = (0.28 + day * 2.1) * weather_mul
	if world_env and world_env.environment:
		var env := world_env.environment
		env.fog_density = 0.008 if weather_mode == "fog" else (0.005 if weather_mode in ["storm", "snow"] else 0.0014)
		var sky := env.sky
		if sky and sky.sky_material is ProceduralSkyMaterial:
			var sm := sky.sky_material as ProceduralSkyMaterial
			var top := Color(0.05, 0.09, 0.15).lerp(Color(0.18, 0.43, 0.68), day)
			var hor := Color(0.10, 0.15, 0.22).lerp(Color(0.76, 0.85, 0.92), day)
			if weather_mode in ["rain", "storm", "overcast"]:
				top = top.lerp(Color(0.32, 0.38, 0.44), 0.68)
				hor = hor.lerp(Color(0.55, 0.62, 0.68), 0.68)
			sm.sky_top_color = top
			sm.sky_horizon_color = hor
			env.fog_light_color = hor
