class_name BuoyantProp
extends RigidBody3D

## Real dynamic physics prop that floats and bobs gently in the Azure Lagoon & river.
## Can be kicked, pushed, and bumped by the player explorer.

@export var buoyancy_strength: float = 22.0
@export var water_drag: float = 2.8

func _physics_process(delta: float) -> void:
	var wd := TerrainMath.water_depth_at(global_position.x, global_position.z)
	if wd > 0.05:
		var surf := TerrainMath.water_surface_y_at(global_position.x, global_position.z)
		var submerge := clampf((surf - global_position.y) * 0.85 + 0.22, 0.0, 1.2)
		var wave := sin(Time.get_ticks_msec() * 0.0012 + global_position.x * 0.35) * 0.6
		apply_central_force(Vector3.UP * (submerge * buoyancy_strength + wave) * mass)
		linear_velocity *= maxf(0.0, 1.0 - water_drag * delta)
		angular_velocity *= maxf(0.0, 1.0 - (water_drag * 0.9) * delta)
