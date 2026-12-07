extends SkeletonModifier3D
## Keeps the chest turned to the target while the legs do something else.
## The strafe and run clips turn the hips, and often the upper body with
## them, so the weapon and head would swing off the aim. This turns the spine
## until the line of the shoulders faces the way the character does, as far
## as a spine twists; the neck turns the head the rest of the way. It also
## turns the hips so the legs stride along the direction of travel.

## 0 leaves the animation alone, 1 holds the chest fully (set by the player).
var amount := 0.0
## The way the character faces, in the skeleton's space (set by the player).
var facing := Vector3.FORWARD
## How far the chest is turned off that, about the up axis (radians): a
## rifleman stands a little side-on, the supporting shoulder ahead.
var blade := 0.0

## How far the hips are turned from where the clip has them, so the legs
## stride along the direction of travel (radians, set by the player).
var stride_turn := 0.0
## Where he looks (skeleton space) and how much the head is turned to it
## (0 leaves the animation's head; 1 at the hip, 0 on the sights).
var look := Vector3.ZERO
var head_up := 0.0
## The same with the rest of this left off (sprinting).
var head_only := 0.0
## The most the head is turned from where the clip has it (rad).
var most_look := MOST_LOOK
## How far each foot is brought in towards the other (m; sprinting).
var legs_in := 0.0
## The forward lean of a stoop (radians): sneaking, the trunk is bent over
## his knees instead of carried upright.
var stoop := 0.0
## 0…1: the trunk is stood straight up from the hips whatever the clip does
## with it: his back flat against standing cover.
var upright := 0.0
## 0…1: how far the line of the shoulders is brought back to level (the
## sprint clip rocks it 15–20° each way, a shoulder up and down 19 cm a stride).
var level := 0.0
var _level := 0.0
var _upright := 0.0
## A shot's kick, taken by the body through the stock (radians): the
## shoulder the weapon is in is driven back (`shove_side` 1 = right, -1 =
## left) and the trunk rocks back a little with it.
var shove := 0.0
var shove_side := 1.0
## How much of the shove rocks the trunk back, against turning the shoulder.
const SHOVE_BACK := 0.4

## The most the chest is turned against the hips, and the head against the
## chest on top of that (radians).
const MOST_TWIST := 0.85
const MOST_NECK := 0.5
const MOST_TWIST_INSTANT := 0.95
const MOST_LOOK := 0.8
## How much of the hips' standing offset from over the feet is taken out, and
## how much of their sway round it is kept.
const CENTRED := 1.0
const SWAY_KEPT := 0.35
## How much of the trunk's rocking and leaning is taken out, and the forward
## lean it is allowed (radians).
const LEVELLED := 0.9
## How much of the pelvis' sideways tilt is taken out.
const HIPS_LEVELLED := 0.75
const LEAN_LEAST := 0.05
const LEAN_MOST := 0.2

var _hips := -1
var _spine := -1
var _neck := -1
var _head := -1
var _head_rest_inverse: Basis
var _rest_forward := Vector3.FORWARD
var _left_arm := -1
var _right_arm := -1
var _left_leg := -1
var _right_leg := -1
var _weight := 0.0
var _head_only := 0.0
var _legs_in := 0.0
var _left_foot := -1
var _right_foot := -1
var _hips_mean := 0.0
var _hips_place := Vector3.INF
var _lean := 0.08


func _ready() -> void:
	var skeleton := get_skeleton()
	_hips = skeleton.find_bone("mixamorig_Hips")
	_spine = skeleton.find_bone("mixamorig_Spine")
	_neck = skeleton.find_bone("mixamorig_Neck")
	_head = skeleton.find_bone("mixamorig_Head")
	if _head >= 0:
		_head_rest_inverse = skeleton.get_bone_global_rest(_head).basis.orthonormalized().inverse()
	var toes := skeleton.find_bone("mixamorig_LeftToeBase")
	var foot := skeleton.find_bone("mixamorig_LeftFoot")
	if toes >= 0 and foot >= 0:
		var along := skeleton.get_bone_global_rest(toes).origin - skeleton.get_bone_global_rest(foot).origin
		_rest_forward = Vector3(along.x, 0.0, along.z).normalized()
	_left_arm = skeleton.find_bone("mixamorig_LeftArm")
	_right_arm = skeleton.find_bone("mixamorig_RightArm")
	_left_leg = skeleton.find_bone("mixamorig_LeftUpLeg")
	_left_foot = skeleton.find_bone("mixamorig_LeftFoot")
	_right_foot = skeleton.find_bone("mixamorig_RightFoot")
	_right_leg = skeleton.find_bone("mixamorig_RightUpLeg")


## The way a pair of joints (shoulders or hip joints) faces, flat.
func _front(left: int, right: int, up: Vector3) -> Vector3:
	var skeleton := get_skeleton()
	var across := skeleton.get_bone_global_pose(right).origin \
		- skeleton.get_bone_global_pose(left).origin
	return up.cross(across - up * across.dot(up)).normalized()


func _process_modification() -> void:
	_weight = move_toward(_weight, amount, 6.0 * get_process_delta_time())
	_head_only = move_toward(_head_only, head_only, 4.0 * get_process_delta_time())
	_legs_in = move_toward(_legs_in, legs_in, 0.3 * get_process_delta_time())
	if _weight <= 0.0 or _hips < 0 or _spine < 0:
		_narrow_legs()
		_level_shoulders()
		_stand_up()
		_take_kick()
		_look_up(_head_only)
		return
	var skeleton := get_skeleton()
	var up := (skeleton.global_basis.inverse() * Vector3.UP).normalized()
	var wanted := (facing - up * facing.dot(up)).normalized().rotated(up, blade)
	# Some leg clips carry the whole body off to one side and rock it there;
	# the hips are brought back over the feet and keep only part of the sway.
	var hips_pose := skeleton.get_bone_global_pose(_hips)
	var flat := hips_pose.origin - up * hips_pose.origin.dot(up)
	if _hips_place == Vector3.INF:
		_hips_place = flat
	_hips_place = _hips_place.lerp(flat, minf(1.0, 2.0 * get_process_delta_time()))
	hips_pose.origin -= (_hips_place * CENTRED + (flat - _hips_place) * (1.0 - SWAY_KEPT)) * _weight
	skeleton.set_bone_global_pose(_hips, hips_pose)
	# The legs first: the hips turn so the clip's stride runs along the way
	# he is actually moving (a forward run serves the diagonals).
	if absf(stride_turn) > 0.001:
		var hips := skeleton.get_bone_global_pose(_hips)
		hips.basis = Basis(up, stride_turn * _weight) * hips.basis
		skeleton.set_bone_global_pose(_hips, hips)
	# The pelvis is kept nearly level: some clips drop a hip with every step,
	# which reads as dancing. The thighs keep the direction the clip gave
	# them, so the feet stay where they were to within a centimetre or two.
	if _left_leg >= 0 and _right_leg >= 0:
		var left_thigh := skeleton.get_bone_global_pose(_left_leg).basis
		var right_thigh := skeleton.get_bone_global_pose(_right_leg).basis
		var across := (skeleton.get_bone_global_pose(_right_leg).origin
			- skeleton.get_bone_global_pose(_left_leg).origin).normalized()
		var flat_across := (across - up * across.dot(up)).normalized()
		var tilt := Quaternion(across, flat_across)
		if tilt.get_angle() > 0.001:
			var hips := skeleton.get_bone_global_pose(_hips)
			hips.basis = Basis(tilt.get_axis().normalized(), tilt.get_angle() * HIPS_LEVELLED * _weight) * hips.basis
			skeleton.set_bone_global_pose(_hips, hips)
			for leg: Array in [[_left_leg, left_thigh], [_right_leg, right_thigh]]:
				var thigh := skeleton.get_bone_global_pose(leg[0])
				thigh.basis = leg[1]
				skeleton.set_bone_global_pose(leg[0], thigh)
	_narrow_legs()
	# Then the chest, as far towards the target as a spine twists.
	# The limit is taken from where the hips point on average (the way he
	# runs), not where they are this instant: they sway with every stride,
	# and the shoulders would sway with them.
	var flat_facing := (facing - up * facing.dot(up)).normalized()
	var hips_now := flat_facing.signed_angle_to(_front(_left_leg, _right_leg, up), up)
	_hips_mean = lerp_angle(_hips_mean, hips_now, minf(1.0, 3.0 * get_process_delta_time()))
	var hips_front := flat_facing.rotated(up, _hips_mean)
	var chest_front := _front(_left_arm, _right_arm, up)
	var turn := chest_front.signed_angle_to(wanted, up)
	var twist := hips_front.signed_angle_to(chest_front, up)
	var allowed := clampf(twist + turn, -MOST_TWIST, MOST_TWIST) - twist
	# Against the hips as they are this instant the chest gets a little more,
	# but not more than a spine has.
	var instant := flat_facing.rotated(up, hips_now).signed_angle_to(chest_front, up)
	allowed = clampf(instant + allowed, -MOST_TWIST_INSTANT, MOST_TWIST_INSTANT) - instant
	var spine := skeleton.get_bone_global_pose(_spine)
	spine.basis = Basis(up, allowed * _weight) * spine.basis
	skeleton.set_bone_global_pose(_spine, spine)
	# And upright: no rocking from side to side, no leaning back, and only as
	# much forward lean as the clip has on average (within reason).
	var trunk := (skeleton.get_bone_global_pose(_neck).origin
		- skeleton.get_bone_global_pose(_hips).origin).normalized()
	var ahead := (facing - up * facing.dot(up)).normalized()
	_lean = lerpf(_lean, maxf(stoop,
			clampf(asin(clampf(trunk.dot(ahead), -1.0, 1.0)), LEAN_LEAST, LEAN_MOST)),
		minf(1.0, (5.0 if stoop > 0.0 or _lean > LEAN_MOST else 2.0) * get_process_delta_time()))
	var upright := (up * cos(_lean) + ahead * sin(_lean)).normalized()
	var level := Quaternion(trunk, upright)
	if level.get_angle() > 0.001:
		spine = skeleton.get_bone_global_pose(_spine)
		spine.basis = Basis(level.get_axis().normalized(), level.get_angle() * LEVELLED * _weight) * spine.basis
		skeleton.set_bone_global_pose(_spine, spine)
	# The neck gives what is left, so he keeps looking at the target.
	var left_over := clampf(turn - allowed, -MOST_NECK, MOST_NECK)
	if _neck >= 0 and absf(left_over) > 0.001:
		var neck := skeleton.get_bone_global_pose(_neck)
		neck.basis = Basis(up, left_over * _weight) * neck.basis
		skeleton.set_bone_global_pose(_neck, neck)

	_level_shoulders()
	_stand_up()
	_take_kick()
	_look_up(maxf(head_up * _weight, _head_only))


## The trunk gives to a shot: from the small of the back up it turns the
## weapon's shoulder back and rocks back, and comes forward again.
func _take_kick() -> void:
	if absf(shove) < 0.0005 or _spine < 0 or _left_arm < 0 or _right_arm < 0:
		return
	var skeleton := get_skeleton()
	var up := (skeleton.global_basis.inverse() * Vector3.UP).normalized()
	var across := skeleton.get_bone_global_pose(_right_arm).origin \
		- skeleton.get_bone_global_pose(_left_arm).origin
	across = (across - up * across.dot(up)).normalized()
	var ahead := up.cross(across)
	if ahead.dot(facing) < 0.0:
		ahead = -ahead
	# Turning about `up` by a positive angle carries a point at `across`
	# towards up x across.
	var turn := -shove * shove_side * signf(up.cross(across).dot(ahead))
	var spine := skeleton.get_bone_global_pose(_spine)
	spine.basis = Basis(ahead.cross(up).normalized(), -shove * SHOVE_BACK) * Basis(up, turn) * spine.basis
	skeleton.set_bone_global_pose(_spine, spine)


## Brings the line of the shoulders back towards level.
func _level_shoulders() -> void:
	_level = move_toward(_level, level, 4.0 * get_process_delta_time())
	if _level <= 0.0 or _spine < 0 or _left_arm < 0 or _right_arm < 0:
		return
	var skeleton := get_skeleton()
	var up := (skeleton.global_basis.inverse() * Vector3.UP).normalized()
	var across := skeleton.get_bone_global_pose(_right_arm).origin \
		- skeleton.get_bone_global_pose(_left_arm).origin
	var flat := across - up * across.dot(up)
	if flat.length() < 0.01:
		return
	var turn := Quaternion(across.normalized(), flat.normalized())
	if turn.get_angle() < 0.001:
		return
	var spine := skeleton.get_bone_global_pose(_spine)
	spine.basis = Basis(turn.get_axis().normalized(), turn.get_angle() * _level) * spine.basis
	skeleton.set_bone_global_pose(_spine, spine)


## Stands the trunk straight up over the hips.
func _stand_up() -> void:
	_upright = move_toward(_upright, upright, 5.0 * get_process_delta_time())
	if _upright <= 0.0 or _spine < 0 or _neck < 0 or _hips < 0:
		return
	var skeleton := get_skeleton()
	var up := (skeleton.global_basis.inverse() * Vector3.UP).normalized()
	var trunk := (skeleton.get_bone_global_pose(_neck).origin
		- skeleton.get_bone_global_pose(_hips).origin).normalized()
	var turn := Quaternion(trunk, up)
	if turn.get_angle() < 0.001:
		return
	var spine := skeleton.get_bone_global_pose(_spine)
	spine.basis = Basis(turn.get_axis().normalized(), turn.get_angle() * _upright) * spine.basis
	skeleton.set_bone_global_pose(_spine, spine)


## Brings each foot in towards the other by turning the leg at the hip: the
## run clip plants the feet a hip's width apart, and a sprinter's land
## nearly under him.
func _narrow_legs() -> void:
	if _legs_in <= 0.0 or _left_leg < 0 or _right_leg < 0 or _left_foot < 0 or _right_foot < 0:
		return
	var skeleton := get_skeleton()
	var across := (skeleton.get_bone_global_pose(_right_leg).origin
		- skeleton.get_bone_global_pose(_left_leg).origin).normalized()
	for leg: Array in [[_left_leg, _left_foot, 1.0], [_right_leg, _right_foot, -1.0]]:
		var thigh := skeleton.get_bone_global_pose(leg[0])
		var reach := skeleton.get_bone_global_pose(leg[1]).origin - thigh.origin
		var turn := Quaternion(reach.normalized(), (reach + across * _legs_in * leg[2]).normalized())
		if turn.get_angle() > 0.0005:
			thigh.basis = Basis(turn.get_axis().normalized(), turn.get_angle()) * thigh.basis
			skeleton.set_bone_global_pose(leg[0], thigh)


## The head looks where he aims (the aim pose alone has it down on the
## sights, which is wrong when the weapon is at the hip; sprinting, the lean
## has him staring at the ground).
func _look_up(weight: float) -> void:
	if _head < 0 or weight <= 0.0 or look.length() < 0.1:
		return
	var skeleton := get_skeleton()
	var head := skeleton.get_bone_global_pose(_head)
	var face := (head.basis.orthonormalized() * _head_rest_inverse) * _rest_forward
	var to := Quaternion(face.normalized(), look.normalized())
	var angle := to.get_angle()
	if angle > 0.001:
		head.basis = Basis(to.get_axis().normalized(), minf(angle, most_look) * weight) * head.basis
		skeleton.set_bone_global_pose(_head, head)
