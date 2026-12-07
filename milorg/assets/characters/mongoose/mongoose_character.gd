extends Node3D
## The soldier, ready to drop under a CharacterBody3D.
##
## Faces -Z, stands 1.8 m tall with its feet at the origin. It picks idle, walk or
## run from the speed of the CharacterBody3D it sits under (any ancestor); a model with
## tail bones gets them swung by a spring. For anything else, set `auto_animate = false` and
## call `play()` yourself.

## Speed (m/s) the walk and run clips look right at; the clips are sped up or
## slowed down to match the body's actual speed.
@export var walk_clip_speed := 1.4
@export var run_clip_speed := 4.7
## Above this speed (m/s) the character runs instead of walks.
@export var run_from := 3.5
@export var auto_animate := true

## Attach held items here: follows the right hand bone.
var right_hand: BoneAttachment3D
var skeleton: Skeleton3D

var _body: CharacterBody3D

@onready var anim: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	skeleton = $Model.find_children("*", "Skeleton3D", true, false)[0]
	_add_tail_spring()
	right_hand = BoneAttachment3D.new()
	right_hand.name = "RightHand"
	skeleton.add_child(right_hand)
	right_hand.bone_name = "mixamorig_RightHand"
	var node := get_parent()
	while node and not node is CharacterBody3D:
		node = node.get_parent()
	_body = node
	play("idle")


func _process(_delta: float) -> void:
	if not auto_animate or _body == null:
		return
	var velocity := _body.velocity
	velocity.y = 0.0
	var speed := velocity.length()
	if speed < 0.3:
		play("idle")
		return
	# Moving against the way the body faces: play the clip backwards.
	var backwards := velocity.dot(-_body.global_basis.z) < -0.3 * speed
	var clip := "run" if speed >= run_from else "walk"
	var rate := clampf(speed / (run_clip_speed if clip == "run" else walk_clip_speed), 0.6, 1.8)
	play(clip, -rate if backwards else rate)


## Switch to a clip ("idle", "walk", "run") with a short blend; `rate` below zero plays it backwards.
func play(clip: String, rate := 1.0) -> void:
	if anim.current_animation != clip:
		anim.play(clip, 0.2)
	anim.speed_scale = rate


func _add_tail_spring() -> void:
	if skeleton.find_bone("Tail1") < 0:
		return  # the human soldier has no tail
	var spring := SpringBoneSimulator3D.new()
	spring.name = "TailSpring"
	skeleton.add_child(spring)
	spring.setting_count = 1
	spring.set_root_bone_name(0, "Tail1")
	spring.set_end_bone_name(0, "Tail6")
	spring.set_extend_end_bone(0, true)
	spring.set_end_bone_length(0, 0.16)
	spring.set_stiffness(0, 3.5)
	spring.set_drag(0, 0.2)
	spring.set_gravity(0, 0.6)
	spring.set_gravity_direction(0, Vector3.DOWN)
