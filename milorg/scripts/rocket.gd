extends Node3D
## A rocket in flight: flies straight, trails smoke, and explodes on the first
## thing it meets. Everything that takes damage inside the blast is hurt, less
## the further away it is.

signal exploded(at: Vector3)

const SPEED := 55.0
const LIFE := 4.0
const BLAST_RADIUS := 6.0
const DAMAGE := 260
## Whoever fired it is hurt less by their own blast.
const OWN_DAMAGE := 0.35
const HIT_MASK := 0b101
const WORLD_MASK := 0b001

var direction := Vector3.FORWARD
var shooter: Node3D

var _age := 0.0
var _smoke_due := 0.0
var _smoke_mesh := SphereMesh.new()


func _ready() -> void:
	_smoke_mesh.radius = 0.12
	_smoke_mesh.height = 0.24
	# The motor's flame.
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.35)
	light.light_energy = 2.5
	light.omni_range = 5.0
	light.position.z = 0.5
	add_child(light)


func _physics_process(delta: float) -> void:
	_age += delta
	var step := direction * SPEED * delta
	var exclude: Array[RID] = []
	if is_instance_valid(shooter) and shooter is CollisionObject3D:
		exclude.append(shooter.get_rid())
	var query := PhysicsRayQueryParameters3D.create(
		global_position, global_position + step, HIT_MASK, exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		_explode(hit.position + hit.normal * 0.1)
		return
	global_position += step
	if _age >= LIFE:
		_explode(global_position)
		return
	_smoke_due -= delta
	if _smoke_due <= 0.0:
		_smoke_due = 0.02
		_puff(global_position - direction * 0.3, Color(0.8, 0.8, 0.8, 0.5), 3.0, 1.2, Vector3.UP * 0.4)


func _explode(at: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var targets := get_tree().get_nodes_in_group("enemies")
	if is_instance_valid(shooter):
		targets.append(shooter)
	for target: Node3D in targets:
		if not target.has_method("take_damage"):
			continue
		var chest := target.global_position + Vector3.UP * 1.0
		var distance := at.distance_to(chest)
		if distance > BLAST_RADIUS:
			continue
		# Cover between the blast and the target protects it.
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(at, chest, WORLD_MASK)):
			continue
		var amount := DAMAGE * (1.0 - distance / BLAST_RADIUS)
		if target == shooter:
			target.take_damage(int(amount * OWN_DAMAGE), at)
		else:
			target.take_damage(int(amount), chest, (chest - at).normalized())
	_fireball(at)
	exploded.emit(at)
	queue_free()


func _fireball(at: Vector3) -> void:
	var world := get_parent()
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.65, 0.3)
	light.light_energy = 14.0
	light.omni_range = 16.0
	world.add_child(light)
	light.global_position = at + Vector3.UP * 0.5
	var fade := light.create_tween()
	fade.tween_property(light, "light_energy", 0.0, 0.45)
	fade.tween_callback(light.queue_free)
	# A white-hot core, the fireball, then dark smoke rising, and debris.
	_puff(at, Color(1.0, 0.95, 0.8, 1.0), 22.0, 0.14, Vector3.ZERO, true)
	for i in 7:
		var out := Vector3(randf_range(-1, 1), randf_range(0.0, 1.0), randf_range(-1, 1)) * 1.3
		_puff(at + out * 0.4, Color(1.0, randf_range(0.4, 0.7), 0.1, 0.95),
			randf_range(8.0, 13.0), randf_range(0.3, 0.5), out, true)
	for i in 10:
		var out := Vector3(randf_range(-1, 1), randf_range(0.2, 1.0), randf_range(-1, 1)) * 1.6
		var grey := randf_range(0.12, 0.3)
		_puff(at + out * 0.5, Color(grey, grey, grey, 0.75), randf_range(12.0, 20.0),
			randf_range(1.8, 3.2), out + Vector3.UP * randf_range(1.5, 3.0))
	var chip := BoxMesh.new()
	chip.size = Vector3(0.06, 0.06, 0.06)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.15, 0.13, 0.12)
	chip.material = dark
	for i in 14:
		var piece := RigidBody3D.new()
		piece.collision_layer = 0
		piece.collision_mask = WORLD_MASK
		piece.mass = 0.1
		var shape := CollisionShape3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.03
		shape.shape = ball
		piece.add_child(shape)
		var mesh := MeshInstance3D.new()
		mesh.mesh = chip
		piece.add_child(mesh)
		world.add_child(piece)
		piece.global_position = at + Vector3.UP * 0.2
		piece.linear_velocity = Vector3(randf_range(-6, 6), randf_range(4, 11), randf_range(-6, 6))
		piece.angular_velocity = Vector3(randf_range(-15, 15), randf_range(-15, 15), randf_range(-15, 15))
		piece.get_tree().create_timer(5.0).timeout.connect(piece.queue_free)
	# A scorch on the ground, if it is close below.
	var ground := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 2.0, WORLD_MASK))
	if ground and ground.normal.y > 0.7:
		var quad := QuadMesh.new()
		quad.size = Vector2(4.5, 4.5)
		var soot := StandardMaterial3D.new()
		soot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		soot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var gradient := Gradient.new()
		gradient.set_color(0, Color(0.02, 0.02, 0.02, 0.85))
		gradient.set_color(1, Color(0.05, 0.05, 0.05, 0.0))
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(0.5, 0.0)
		soot.albedo_texture = texture
		quad.material = soot
		var scorch := MeshInstance3D.new()
		scorch.mesh = quad
		scorch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(scorch)
		scorch.global_position = ground.position + Vector3.UP * 0.01
		scorch.rotation.x = -PI / 2.0
		var gone := scorch.create_tween()
		gone.tween_interval(20.0)
		gone.tween_callback(scorch.queue_free)


## One ball of smoke or fire that swells, drifts and fades.
func _puff(at: Vector3, colour: Color, swell: float, life: float, drift: Vector3,
		glowing := false) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glowing:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = colour
	var puff := MeshInstance3D.new()
	puff.mesh = _smoke_mesh
	puff.material_override = material
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(puff)
	puff.global_position = at
	var tween := puff.create_tween().set_parallel()
	tween.tween_property(puff, "scale", Vector3.ONE * swell, life).set_ease(Tween.EASE_OUT)
	tween.tween_property(puff, "global_position", at + drift, life).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, life).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(puff.queue_free)
