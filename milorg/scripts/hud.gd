extends CanvasLayer
## On-screen display: crosshair, health, ammo, wave and kills.

var _health: Label
var _ammo: Label
var _weapon: Label
var _wave: Label
var _message: Label
var _hint: Label
var _hit_marker: Control
var _hurt: ColorRect
var _last_hp := -1
var _ticks: Array[ColorRect] = []
var _hurt_arc: Control
var _gap := 10.0

const HURT_SHADER := """
shader_type canvas_item;
uniform float strength = 0.0;
void fragment() {
	float edge = smoothstep(0.35, 0.75, distance(UV, vec2(0.5)));
	COLOR = vec4(0.75, 0.0, 0.0, edge * strength);
}
"""


func _init() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var crosshair := ColorRect.new()
	crosshair.color = Color(1, 1, 1, 0.9)
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -1.5
	crosshair.offset_top = -1.5
	crosshair.offset_right = 1.5
	crosshair.offset_bottom = 1.5
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)

	# Four ticks round the dot; shots land inside them (see `set_spread`).
	var reticle := Control.new()
	reticle.set_anchors_preset(Control.PRESET_CENTER)
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(reticle)
	for i in 4:
		var tick := ColorRect.new()
		tick.color = Color(1, 1, 1, 0.85)
		tick.size = Vector2(10, 2)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var arm := Control.new()
		arm.rotation = i * PI / 2.0
		arm.add_child(tick)
		reticle.add_child(arm)
		_ticks.append(tick)
	set_spread(0.02)

	# A red arc round the crosshair, towards whoever hurt the player.
	_hurt_arc = Control.new()
	_hurt_arc.set_anchors_preset(Control.PRESET_CENTER)
	_hurt_arc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt_arc.modulate.a = 0.0
	root.add_child(_hurt_arc)
	for i in 7:
		var piece := ColorRect.new()
		piece.color = Color(0.95, 0.1, 0.05)
		piece.size = Vector2(24, 7)
		piece.position = Vector2(-12, -140)
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var arm := Control.new()
		arm.rotation = (i - 3) * 0.16
		arm.add_child(piece)
		_hurt_arc.add_child(arm)

	# Four short diagonal ticks around the crosshair, shown when a shot lands.
	_hit_marker = Control.new()
	_hit_marker.set_anchors_preset(Control.PRESET_CENTER)
	_hit_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hit_marker.modulate.a = 0.0
	root.add_child(_hit_marker)
	for i in 4:
		var tick := ColorRect.new()
		tick.color = Color(1, 1, 1)
		tick.size = Vector2(12, 3)
		tick.position = Vector2(9, -1.5)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var arm := Control.new()
		arm.rotation = PI / 4.0 + i * PI / 2.0
		arm.add_child(tick)
		_hit_marker.add_child(arm)

	# Red screen edges when hurt.
	_hurt = ColorRect.new()
	_hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = HURT_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	_hurt.material = material
	root.add_child(_hurt)

	_health = _label(root, Control.PRESET_BOTTOM_LEFT, 32)
	_ammo = _label(root, Control.PRESET_BOTTOM_RIGHT, 32)
	_weapon = _label(root, Control.PRESET_BOTTOM_RIGHT, 22)
	_weapon.offset_top -= 44
	_weapon.offset_bottom -= 44
	_weapon.modulate = Color(1, 1, 1, 0.8)
	_wave = _label(root, Control.PRESET_TOP_LEFT, 28)
	_message = _label(root, Control.PRESET_CENTER, 56)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.offset_top = -220
	_message.offset_bottom = -220
	_hint = _label(root, Control.PRESET_CENTER, 26)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.offset_top = 150
	_hint.offset_bottom = 150


func _label(parent: Control, preset: Control.LayoutPreset, font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	label.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 32)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.grow_vertical = Control.GROW_DIRECTION_BOTH
	if preset == Control.PRESET_BOTTOM_RIGHT:
		label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	if preset == Control.PRESET_BOTTOM_RIGHT or preset == Control.PRESET_BOTTOM_LEFT:
		label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if preset == Control.PRESET_BOTTOM_LEFT or preset == Control.PRESET_TOP_LEFT:
		label.grow_horizontal = Control.GROW_DIRECTION_END
	if preset == Control.PRESET_TOP_LEFT:
		label.grow_vertical = Control.GROW_DIRECTION_END
	parent.add_child(label)
	return label


## The gap from the crosshair's centre to its ticks, from the shot scatter as
## a fraction of half the screen height.
func set_spread(fraction: float) -> void:
	var wanted := 5.0 + fraction * get_viewport().get_visible_rect().size.y / 2.0 \
		if is_inside_tree() else 10.0
	_gap = lerpf(_gap, wanted, 0.5)
	for tick in _ticks:
		tick.position = Vector2(_gap, -1.0)


## Shows where damage came from: 0 is straight ahead, positive to the right.
func show_hurt_from(angle: float) -> void:
	_hurt_arc.rotation = angle
	_hurt_arc.modulate.a = 1.0
	_hurt_arc.create_tween().tween_property(_hurt_arc, "modulate:a", 0.0, 1.2)


## White for a hit, orange for a headshot, red and larger for a kill.
func show_hit(head := false, killed := false) -> void:
	_hit_marker.modulate = Color(1.0, 0.15, 0.1) if killed \
		else (Color(1.0, 0.6, 0.1) if head else Color.WHITE)
	_hit_marker.scale = Vector2.ONE * (1.4 if killed else 1.0)
	_hit_marker.modulate.a = 1.0
	_hit_marker.create_tween().tween_property(_hit_marker, "modulate:a", 0.0, 0.25)


func set_health(hp: int, max_hp: int) -> void:
	if _last_hp >= 0 and hp < _last_hp:
		# Flash on the hit, and stay faintly red while badly hurt.
		var resting := 0.45 if hp * 4 <= max_hp else 0.0
		var material: ShaderMaterial = _hurt.material
		material.set_shader_parameter("strength", 0.9)
		create_tween().tween_property(material, "shader_parameter/strength", resting, 0.6)
	_last_hp = hp
	_health.text = "HP %d / %d" % [hp, max_hp]
	_health.modulate = Color(1, 0.35, 0.3) if hp * 4 <= max_hp else Color.WHITE


func set_ammo(ammo: int, mag_size: int, reloading: bool) -> void:
	_ammo.text = "Reloading..." if reloading else "%d / %d" % [ammo, mag_size] if mag_size > 0 else ""
	_ammo.modulate = Color(1, 0.35, 0.3) if not reloading and ammo * 4 <= mag_size \
		else Color.WHITE


func set_weapon(name: String) -> void:
	_weapon.text = name


func set_progress(wave: int, kills: int, enemies_left: int) -> void:
	_wave.text = "Wave %d\nEnemies left: %d\nKills: %d" % [wave, enemies_left, kills]


func set_hint(text: String) -> void:
	_hint.text = text


func set_message(text: String) -> void:
	_message.text = text
