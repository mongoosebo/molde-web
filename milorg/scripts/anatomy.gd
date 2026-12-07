extends SkeletonModifier3D
## Reads the finished pose (after animation, mirroring, aim and arm IK) and
## says where it is something a human body cannot do: joints past their
## range, hands behind the head or through the body, the weapon through him.
## It changes nothing. `faults` holds what is wrong this frame; `worst`
## keeps the largest excess seen per fault since `reset()`.
## Run `tests/anatomy_check.gd` to put the character through everything he
## does and list the faults.

## Ranges in degrees, from ordinary goniometry tables with some slack for a
## fit soldier and for the skeleton's joints not sitting exactly where real
## ones do.
const ELBOW_FLEX := 150.0
const KNEE_FLEX := 165.0
const WRIST_BEND := 80.0
## Upper arm against the chest: how far behind the line of the shoulders it
## may point when it hangs (extension), how far when raised above the
## shoulder, and how far across the chest.
const ARM_BEHIND_LOW := 55.0
const ARM_BEHIND_RAISED := 15.0
const ARM_ACROSS := 50.0
const HEAD_TURN := 80.0
const HEAD_NOD := 60.0
const HEAD_TILT := 45.0
const SPINE_TWIST := 50.0
const SPINE_BEND := 65.0
const THIGH_FORWARD := 125.0
const THIGH_BACK := 30.0
const THIGH_OUT := 55.0
## Body volumes (m): the head as a ball, the trunk as a capsule.
const HEAD_RADIUS := 0.1
const TRUNK_RADIUS := 0.11

var faults: Array[String] = []
var worst := {}
## The weapon's line from butt to muzzle in world space, if it is to be
## checked against the body (set by the player each frame).
var weapon_line: Array = []

var _bones := {}
var _rest_forward := Vector3.FORWARD


func _ready() -> void:
	var skeleton := get_skeleton()
	for name in ["Hips", "Spine", "Spine2", "Neck", "Head", "HeadTop_End",
			"LeftArm", "LeftForeArm", "LeftHand", "LeftHandMiddle1",
			"RightArm", "RightForeArm", "RightHand", "RightHandMiddle1",
			"LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase",
			"RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]:
		_bones[name] = skeleton.find_bone("mixamorig_" + name)
	if _bones.LeftToeBase >= 0:
		var toes := skeleton.get_bone_global_rest(_bones.LeftToeBase).origin \
			- skeleton.get_bone_global_rest(_bones.LeftFoot).origin
		_rest_forward = Vector3(toes.x, 0.0, toes.z).normalized()


func reset() -> void:
	worst.clear()


func _at(name: String) -> Vector3:
	return get_skeleton().get_bone_global_pose(_bones[name]).origin


func _note(fault: String, excess: float, unit := "°") -> void:
	if excess <= 0.0:
		return
	faults.append("%s +%.0f%s" % [fault, excess, unit])
	worst[fault] = maxf(worst.get(fault, 0.0), excess)


func _angle(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(a.angle_to(b))


func _process_modification() -> void:
	faults.clear()
	if _bones.Hips < 0:
		return
	var skeleton := get_skeleton()
	# The chest: up along the spine, right along the shoulders.
	var chest_up := (_at("Neck") - _at("Spine")).normalized()
	var chest_right := _at("RightArm") - _at("LeftArm")
	chest_right = (chest_right - chest_up * chest_right.dot(chest_up)).normalized()
	var chest_forward := chest_up.cross(chest_right)
	if chest_forward.dot(skeleton.get_bone_global_pose(_bones.Spine2).basis * _rest_forward) < 0.0:
		chest_forward = -chest_forward
	# The pelvis.
	var hips_right := _at("RightUpLeg") - _at("LeftUpLeg")
	var hips_up := (_at("Spine") - _at("Hips")).normalized()
	hips_right = (hips_right - hips_up * hips_right.dot(hips_up)).normalized()
	var hips_forward := hips_up.cross(hips_right)
	if hips_forward.dot(skeleton.get_bone_global_pose(_bones.Hips).basis * _rest_forward) < 0.0:
		hips_forward = -hips_forward

	# Spine: twist and bend of the chest against the pelvis.
	var flat := chest_forward - hips_up * chest_forward.dot(hips_up)
	if flat.length() > 0.2:
		_note("spine twisted", _angle(flat, hips_forward) - SPINE_TWIST)
	_note("spine bent", _angle(chest_up, hips_up) - SPINE_BEND)

	# Head against the chest.
	var head := skeleton.get_bone_global_pose(_bones.Head).basis.orthonormalized()
	var head_rest := skeleton.get_bone_global_rest(_bones.Head).basis.orthonormalized()
	var face := (head * head_rest.inverse()) * _rest_forward
	var crown := (_at("HeadTop_End") - _at("Head")).normalized()
	var face_flat := face - chest_up * face.dot(chest_up)
	if face_flat.length() > 0.2:
		_note("head turned", _angle(face_flat, chest_forward) - HEAD_TURN)
	_note("head nodded", absf(rad_to_deg(asin(clampf(face.dot(chest_up), -1.0, 1.0)))) - HEAD_NOD)
	_note("head tilted", absf(rad_to_deg(asin(clampf(crown.dot(chest_right), -1.0, 1.0)))) - HEAD_TILT)

	var head_centre := _at("Head") + crown * 0.1
	var trunk_low := _at("Hips")
	var trunk_high := _at("Neck") - chest_up * 0.08
	for side: String in ["Left", "Right"]:
		var out := chest_right if side == "Right" else -chest_right
		var shoulder := _at(side + "Arm")
		var elbow := _at(side + "ForeArm")
		var wrist := _at(side + "Hand")
		var knuckle := _at(side + "HandMiddle1")
		var name := side.to_lower()
		# Elbow: 0 straight.
		_note(name + " elbow over-bent", _angle(elbow - shoulder, wrist - elbow) - ELBOW_FLEX)
		_note(name + " wrist over-bent", _angle(wrist - elbow, knuckle - wrist) - WRIST_BEND)
		# Upper arm against the chest.
		var arm := (elbow - shoulder).normalized()
		var behind := rad_to_deg(asin(clampf(-arm.dot(chest_forward), -1.0, 1.0)))
		var raised := arm.dot(chest_up) > 0.2
		_note(name + " upper arm too far back" + (" (raised)" if raised else ""),
			behind - (ARM_BEHIND_RAISED if raised else ARM_BEHIND_LOW))
		var across := rad_to_deg(asin(clampf(-arm.dot(out), -1.0, 1.0)))
		_note(name + " upper arm too far across the chest", across - ARM_ACROSS)
		# The hand: not behind the head, not behind the back, not inside him.
		var palm := wrist.lerp(knuckle, 0.5)
		# Behind it for the face and for the chest both: a hand held high in
		# front of a bowed head is not behind it.
		var back_of_head := minf((palm - head_centre).dot(-face),
			(palm - head_centre).dot(-chest_forward))
		if back_of_head > 0.02 and palm.distance_to(head_centre) < 0.35 \
				and (palm - _at("Neck")).dot(chest_up) > 0.0:
			_note(name + " hand behind the head", back_of_head * 100.0, " cm")
		var behind_back := (palm - trunk_high).dot(-chest_forward)
		if behind_back > 0.16 and (palm - trunk_low).dot(chest_up) > 0.1:
			_note(name + " hand behind the back", (behind_back - 0.16) * 100.0, " cm")
		_note(name + " hand inside the head",
			(HEAD_RADIUS - palm.distance_to(head_centre)) * 100.0, " cm")
		_note(name + " hand inside the body",
			(TRUNK_RADIUS - 0.03 - _to_line(palm, trunk_low, trunk_high)) * 100.0, " cm")
		_note(name + " elbow inside the body",
			(TRUNK_RADIUS - 0.04 - _to_line(elbow, trunk_low, trunk_high)) * 100.0, " cm")

		# Leg.
		var hip := _at(side + "UpLeg")
		var knee := _at(side + "Leg")
		var ankle := _at(side + "Foot")
		_note(name + " knee over-bent", _angle(knee - hip, ankle - knee) - KNEE_FLEX)
		# The knee only bends one way: the shin never swings in front of the
		# line of the thigh.
		var thigh := (knee - hip).normalized()
		var shin := (ankle - knee).normalized()
		var hinge := hips_right
		var forward_of_thigh := thigh.cross(shin).dot(hinge)
		if _angle(thigh, shin) > 8.0 and forward_of_thigh > 0.0:
			_note(name + " knee bent backwards", rad_to_deg(asin(clampf(forward_of_thigh, 0.0, 1.0))) - 8.0)
		var forward := rad_to_deg(atan2(thigh.dot(hips_forward), -thigh.dot(hips_up)))
		_note(name + " thigh too far forward", forward - THIGH_FORWARD)
		_note(name + " thigh too far back", -forward - THIGH_BACK)
		var outward := rad_to_deg(asin(clampf(thigh.dot(hips_right if side == "Right" else -hips_right), -1.0, 1.0)))
		_note(name + " thigh too far out", outward - THIGH_OUT)
		_note(name + " thigh crossed over", -outward - 35.0)

	# The weapon through the head or the trunk.
	if weapon_line.size() == 2:
		var inverse := skeleton.global_transform.affine_inverse()
		var butt: Vector3 = inverse * weapon_line[0]
		var muzzle: Vector3 = inverse * weapon_line[1]
		_note("weapon through the head",
			(HEAD_RADIUS - 0.02 - _to_line(head_centre, butt, muzzle)) * 100.0, " cm")
		_note("weapon through the body",
			(TRUNK_RADIUS - 0.06 - _between_lines(butt, muzzle, trunk_low, trunk_high)) * 100.0, " cm")


## Distance from a point to a line segment.
func _to_line(point: Vector3, a: Vector3, b: Vector3) -> float:
	var along := clampf((point - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
	return point.distance_to(a.lerp(b, along))


## Shortest distance between two line segments (sampled; exact enough here).
func _between_lines(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> float:
	var least := INF
	for i in 13:
		least = minf(least, _to_line(a.lerp(b, i / 12.0), c, d))
	return least
