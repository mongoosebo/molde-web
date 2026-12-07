extends SkeletonModifier3D
## Runs after the animation has posed the skeleton: lets the player place the
## rifle in the right hand, then bends the left arm so its hand holds the
## rifle's handguard.

## Called with nothing once the animated pose is ready; returns the rifle's
## transform (world space).
var place_weapon: Callable
## Off while the left hand has something else to do (reloading, vaulting).
var enabled := true
## Reach for the rifle however far the animation holds the hand from it.
var force := false
## How far the hand falls short of the rifle when forced (m); 0 when it holds it.
var short_by := 0.0
## The character is mirrored (rifle on the left shoulder).
var mirrored := false
## In the rifle's own space (-Z = towards the muzzle, +Y = up): the spot under
## the handguard the palm presses against, the way the fingers point and the
## way the palm faces.
const PALM_SPOT := Vector3(0.0, 0.05, -0.3)
## The same spot for the weapon in hand now (set by the player).
var palm_spot := PALM_SPOT
const FINGERS := Vector3(0.6, 0.0, -0.8)
const PALM_FACES := Vector3.UP
## The same two for the weapon in hand now (a launcher's rear grip is taken
## from the side, not from below).
var fingers_way := FINGERS
var palm_faces := PALM_FACES
## Where the wrist of the trigger hand sits, in the weapon's space.
var trigger_spot := Vector3.ZERO
## 0…1: the supporting arm hangs at his side, the hand at `hang_point`
## (skeleton space): it has nothing to hold.
var hang := 0.0
var hang_point := Vector3.ZERO
var _hang := 0.0
## 0…1: the supporting hand is led to `lead_point` (skeleton space), palm up
## under whatever it carries there: the rocket, while the launcher is loaded.
var lead := 0.0
var lead_point := Vector3.ZERO
const LEAD_FINGERS := Vector3(0.85, 0.0, -0.5)
## Both hands are put on their grips all the time, not only while the weapon
## is held where the player says: the launcher's clips carry it on the
## shoulder but do not close the hands round its two grips.
var grips := false
## From the wrist bone to the middle of the palm's surface (m).
const PALM_AHEAD := 0.08
## The same for a weapon it grips: it lies across the palm at the roots of
## the fingers (their knuckles are 15 cm from the wrist), so they close over
## it. Under the middle of the palm they stood up beside it, an open hand.
const GRIP_AHEAD := 0.12
## And how far the wrist is below the spot on the weapon's underside: less
## than the palm's thickness, so the weapon is pressed into the hand.
const GRIP_DEPTH := -0.015
## From that spot to the middle of what he grips (m), and how far the hand
## may come round it from underneath to keep the wrist straight (rad).
const GRIP_CORE := 0.025
## The share of the hand's turn about the forearm that the forearm takes.
const FOREARM_TWIST := 0.5
const GRIP_ROLL := 0.9
const PALM_THICKNESS := 0.02
## Beyond this the animation is not holding the rifle two-handed (m).
const MAX_REACH := 0.45

## 0…1: the weapon is held where the player says (at the hip, or in the
## shoulder), not where the animation's hand is. Both arms then reach for it
## with their elbows turned the way a body's are, and the head comes down to
## the sights by `eye_shift`.
var hold := 0.0
## The way the character faces, in the skeleton's space (set by the player).
var facing := Vector3.FORWARD
## 0 at the hip … 1 in the shoulder.
var aimed := 0.0
## Whether the supporting hand goes to the weapon too while it is held.
var hold_support := true
## A weapon for one hand (the pistol): the other hand is on it only while it
## is held where the player says and `hold_support` is set, never because the
## animation's hand happens to be near it.
var one_handed := false
## The trigger hand is turned onto its grip all the time, also while the
## clip's arm carries the weapon (the pistol: the clips' hand is as the arm
## leaves it, and the pistol lay across it any way).
var trigger_always := false
## The supporting hand takes the handguard from below with its fingers
## whichever way the forearm comes in (the relaxed hold: the weapon lies
## across his front, and fingers along the barrel would break the wrist).
var fingers_free := false
## 0…1: the relaxed hold. The trigger arm's elbow is out to his side, clear
## of the body, not tucked in behind the weapon.
var relaxed := 0.0
## 0…1: the supporting elbow is held out to the side instead of hanging down
## (the weapon upright close in front of him: hanging, it was in his belly).
var elbow_out := 0.0
## How far each joint of the supporting hand's fingers closes round the
## handguard (radians, from the knuckle out).
const FINGER_CURL := [1.05, 0.9, 0.5]
## The thumb comes up the near side of it, opposite the fingers, and its two
## outer joints bend in over the top.
const THUMB_CURL := [0.0, 0.4, 0.4]
## Which way the thumb points from its root: out to the near side of the
## weapon, up along the palm's facing, and forward along the fingers.
const THUMB_WAY := Vector3(0.3, 0.5, 0.7)
## The weapon's length, in the skeleton's space (set every frame).
var _along := Vector3.FORWARD
var _finger_bones: Array = []
var _thumb_bones: Array = []
## How far the eye has to move to sit behind the sights (skeleton space), and
## where the eye is now.
var eye_shift := Vector3.ZERO
var eye := Vector3.ZERO
## Fingers and palm of the hand on the pistol grip, in the weapon's space.
const TRIGGER_FINGERS := Vector3(0.0, -0.45, -0.9)
const TRIGGER_PALM := Vector3(-1.0, 0.0, 0.0)
## The neck gives this much to bring the eye to the sights (radians).
const NECK_MOST := 0.5
## The most a wrist is bent to lay the hand on the weapon (radians).
const WRIST_MOST := 1.1

var _trigger_upper := -1
var _trigger_fore := -1
var _trigger_hand := -1
var _trigger_rest_basis: Basis
var _trigger_rest_fingers: Vector3
var _trigger_rest_palm: Vector3
var _neck := -1
var _upper := -1
var _fore := -1
var _hand := -1
var _weight := 0.0
## The hand bone's rest pose, with the way its fingers point and its palm
## faces in that pose (skeleton space).
var _rest_basis: Basis
var _rest_fingers: Vector3
var _rest_palm: Vector3


func _ready() -> void:
	set_side(false)


## Which arm supports the rifle: the left one, or the right one when the
## rifle is on the left shoulder.
func set_side(right_arm: bool) -> void:
	mirrored = right_arm
	var side := "Right" if right_arm else "Left"
	var skeleton := get_skeleton()
	_upper = skeleton.find_bone("mixamorig_%sArm" % side)
	_fore = skeleton.find_bone("mixamorig_%sForeArm" % side)
	_hand = skeleton.find_bone("mixamorig_%sHand" % side)
	var rest := skeleton.get_bone_global_rest(_hand)
	_rest_basis = rest.basis.orthonormalized()
	_rest_fingers = (rest.origin - skeleton.get_bone_global_rest(_fore).origin).normalized()
	# T-pose: palms face the ground.
	_rest_palm = (Vector3.DOWN - _rest_fingers * Vector3.DOWN.dot(_rest_fingers)).normalized()
	var other := "Left" if right_arm else "Right"
	_trigger_upper = skeleton.find_bone("mixamorig_%sArm" % other)
	_trigger_fore = skeleton.find_bone("mixamorig_%sForeArm" % other)
	_trigger_hand = skeleton.find_bone("mixamorig_%sHand" % other)
	var trigger_rest := skeleton.get_bone_global_rest(_trigger_hand)
	_trigger_rest_basis = trigger_rest.basis.orthonormalized()
	_trigger_rest_fingers = (trigger_rest.origin
		- skeleton.get_bone_global_rest(_trigger_fore).origin).normalized()
	_trigger_rest_palm = (Vector3.DOWN
		- _trigger_rest_fingers * Vector3.DOWN.dot(_trigger_rest_fingers)).normalized()
	_neck = skeleton.find_bone("mixamorig_Neck")
	_finger_bones = []
	for finger: String in ["Index", "Middle", "Ring", "Pinky"]:
		var joints := []
		for joint in [1, 2, 3]:
			var bone := skeleton.find_bone("mixamorig_%sHand%s%d" % [side, finger, joint])
			if bone >= 0:
				joints.append(bone)
		_finger_bones.append(joints)
	_thumb_bones = []
	for joint in [1, 2, 3]:
		var bone := skeleton.find_bone("mixamorig_%sHandThumb%d" % [side, joint])
		if bone >= 0:
			_thumb_bones.append(bone)


## Closes the supporting hand round what its palm lies against: every finger
## joint turns towards the palm, the thumb towards the fingers.
func _close_hand(weight: float) -> void:
	if weight <= 0.0 or _hand < 0:
		return
	var skeleton := get_skeleton()
	var turned := skeleton.get_bone_global_pose(_hand).basis.orthonormalized() * _rest_basis.inverse()
	var fingers := (turned * _rest_fingers).normalized()
	var palm := (turned * _rest_palm).normalized()
	var axis := fingers.cross(palm).normalized()
	# From the open hand of the rest pose, not from whatever curl the clip
	# has baked in (they differ per clip and per hand, and would add up).
	for joints: Array in _finger_bones + [_thumb_bones]:
		for bone: int in joints:
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(
				skeleton.get_bone_rest(bone).basis.get_rotation_quaternion(), minf(1.0, weight)))
	for joints: Array in _finger_bones:
		for i in joints.size():
			var pose := skeleton.get_bone_global_pose(joints[i])
			pose.basis = Basis(axis, FINGER_CURL[i] * weight) * pose.basis
			skeleton.set_bone_global_pose(joints[i], pose)
	# The thumb goes to the other side of the weapon from the fingers, so
	# it lies in the palm between them: out across the weapon's length away
	# from where the fingers go, and up.
	if _thumb_bones.size() < 2:
		return
	var across := fingers - _along * fingers.dot(_along)
	across = across - palm * across.dot(palm)
	if across.length() < 0.2:
		return
	var near := -across.normalized()
	var way := (near * THUMB_WAY.x + palm * THUMB_WAY.y + fingers * THUMB_WAY.z).normalized()
	var root := skeleton.get_bone_global_pose(_thumb_bones[0])
	var now := (skeleton.get_bone_global_pose(_thumb_bones[-1]).origin - root.origin).normalized()
	var turn := Quaternion(now, way)
	if turn.get_angle() > 0.001:
		root.basis = Basis(turn.get_axis().normalized(), turn.get_angle() * weight) * root.basis
		skeleton.set_bone_global_pose(_thumb_bones[0], root)
	var over := way.cross(-near)
	if over.length() > 0.01:
		for i in range(1, _thumb_bones.size()):
			var pose := skeleton.get_bone_global_pose(_thumb_bones[i])
			pose.basis = Basis(over.normalized(), THUMB_CURL[i] * weight) * pose.basis
			skeleton.set_bone_global_pose(_thumb_bones[i], pose)


func _process_modification() -> void:
	var skeleton := get_skeleton()
	var rifle: Transform3D = skeleton.global_transform.affine_inverse() * place_weapon.call()
	rifle.basis = rifle.basis.orthonormalized()
	_along = rifle.basis.z
	var flip := Vector3(-1.0 if mirrored else 1.0, 1.0, 1.0)
	var fingers := rifle.basis * (fingers_way * flip).normalized()
	var palm := rifle.basis * (palm_faces * flip).normalized()
	var goal := rifle * palm_spot - fingers * GRIP_AHEAD - palm * GRIP_DEPTH
	short_by = 0.0
	if force:
		# Held at arm's length (blind fire): take the rifle nearer the grip,
		# as far forward as the arm reaches.
		var shoulder := skeleton.get_bone_global_pose(_upper).origin
		var arm := shoulder.distance_to(skeleton.get_bone_global_pose(_fore).origin) \
			+ skeleton.get_bone_global_pose(_fore).origin.distance_to(
				skeleton.get_bone_global_pose(_hand).origin)
		var along := palm_spot.z
		while along < -0.04 and shoulder.distance_to(goal) > arm * 0.97:
			along += 0.03
			goal = rifle * Vector3(palm_spot.x, palm_spot.y, along) \
				- fingers * GRIP_AHEAD - palm * GRIP_DEPTH
		short_by = maxf(0.0, shoulder.distance_to(goal) - arm)
	# The turn that takes the rest pose's fingers and palm onto the rifle.
	var grip := Basis(fingers, -palm, fingers.cross(-palm)) \
		* Basis(_rest_fingers, -_rest_palm, _rest_fingers.cross(-_rest_palm)).inverse() \
		* _rest_basis
	var upper := skeleton.get_bone_global_pose(_upper)
	var fore := skeleton.get_bone_global_pose(_fore)
	var hand := skeleton.get_bone_global_pose(_hand)
	var a := upper.origin
	var b := fore.origin
	var c := hand.origin

	if hold > 0.0 or grips or trigger_always:
		_hold_weapon(rifle, goal, grip)
		if hold > 0.0 and hold_support:
			_weight = maxf(_weight, hold)
			_close_hand(hold)
			return
	_hang = move_toward(_hang, hang, 5.0 * get_process_delta_time())
	if _hang > 0.0 and lead <= 0.0:
		var inward := Vector3.UP.cross(-facing).normalized() * (-1.0 if mirrored else 1.0)
		var down := (Vector3.DOWN + facing * 0.25).normalized()
		var to_body := (inward - down * inward.dot(down)).normalized()
		var loose := Basis(down, -to_body, down.cross(-to_body)) \
			* Basis(_rest_fingers, -_rest_palm, _rest_fingers.cross(-_rest_palm)).inverse() \
			* _rest_basis
		# On its way to his side and back the hand goes out round him, the
		# elbow out: straight there, the forearm cut through his belly.
		var arc := sin(PI * _hang)
		_reach(_upper, _fore, _hand, hang_point - inward * 0.2 * arc + facing * 0.1 * arc,
			(-facing - inward * 0.3).normalized().slerp((-inward - facing * 0.2).normalized(), arc),
			loose, _hang, down)
		_weight = 0.0
		return
	if lead > 0.0:
		var across := (rifle.basis * (LEAD_FINGERS * flip)).normalized()
		var under := rifle.basis.y
		var carry := Basis(across, -under, across.cross(-under)) \
			* Basis(_rest_fingers, -_rest_palm, _rest_fingers.cross(-_rest_palm)).inverse() \
			* _rest_basis
		var own_side := Vector3.UP.cross(-facing).normalized() * (1.0 if mirrored else -1.0)
		_reach(_upper, _fore, _hand, lead_point - across * PALM_AHEAD - under * PALM_THICKNESS,
			Vector3.DOWN * 0.9 + own_side * 0.45, carry, lead, across)
		_weight = 0.0
		return
	var wanted := 1.0 if enabled and not one_handed and (force or c.distance_to(goal) < MAX_REACH) else 0.0
	_weight = move_toward(_weight, wanted, 6.0 * get_process_delta_time())
	if _weight <= 0.0:
		return
	var target := c.lerp(goal, _weight)

	var upper_length := a.distance_to(b)
	var fore_length := b.distance_to(c)
	var reach := clampf(a.distance_to(target),
		absf(upper_length - fore_length) + 0.01, (upper_length + fore_length) * 0.999)

	# 1. Open or close the elbow until the hand is the right distance away.
	var axis := (b - a).cross(c - b)
	if axis.length() < 0.0001:
		axis = Vector3.UP
	axis = axis.normalized()
	var now := (a - b).angle_to(c - b)
	var needed := acos(clampf((upper_length * upper_length + fore_length * fore_length
		- reach * reach) / (2.0 * upper_length * fore_length), -1.0, 1.0))
	var bend := Basis(axis, now - needed)
	if absf(a.distance_to(b + bend * (c - b)) - reach) \
			> absf(a.distance_to(b + bend.inverse() * (c - b)) - reach):
		bend = bend.inverse()
	c = b + bend * (c - b)

	# 2. Swing the whole arm so the hand lands on the target.
	var swing := Basis(Quaternion((c - a).normalized(), (target - a).normalized()))

	upper.basis = swing * upper.basis
	skeleton.set_bone_global_pose(_upper, upper)
	fore = Transform3D(swing * bend * fore.basis, a + swing * (b - a))
	skeleton.set_bone_global_pose(_fore, fore)
	var scale := hand.basis.get_scale()
	hand = Transform3D((swing * bend * hand.basis).orthonormalized().slerp(grip, _weight)
		.scaled_local(scale), a + swing * (c - a))
	skeleton.set_bone_global_pose(_hand, hand)
	_close_hand(_weight)


## The weapon is where the player put it: head to the sights, trigger hand to
## the grip, supporting hand to the handguard.
func _hold_weapon(rifle: Transform3D, support_goal: Vector3, support_grip: Basis) -> void:
	var skeleton := get_skeleton()
	var side := -1.0 if mirrored else 1.0
	# Head: the neck tips until the eye is behind the sights.
	if _neck >= 0 and eye_shift.length() > 0.002:
		var neck := skeleton.get_bone_global_pose(_neck)
		var arm := eye - neck.origin
		var axis := arm.cross(eye_shift)
		if axis.length() > 0.0001 and arm.length() > 0.05:
			var turn := minf(NECK_MOST, eye_shift.length() / arm.length()) * hold
			neck.basis = Basis(axis.normalized(), turn) * neck.basis
			skeleton.set_bone_global_pose(_neck, neck)
	var right := Vector3.UP.cross(-facing).normalized() * side
	# Trigger arm: elbow down, out and a little back.
	var fingers := (rifle.basis * TRIGGER_FINGERS).normalized()
	var palm := rifle.basis * (TRIGGER_PALM * Vector3(side, 1.0, 1.0))
	var trigger_grip := Basis(fingers, -palm, fingers.cross(-palm)) \
		* Basis(_trigger_rest_fingers, -_trigger_rest_palm,
			_trigger_rest_fingers.cross(-_trigger_rest_palm)).inverse() * _trigger_rest_basis
	# At the hip the elbow is behind him, the forearm along the stock.
	# (And out from his waist: there is a hand's breadth of air between them.)
	var at_hip := -facing + right * 0.95 + Vector3.UP * 0.15
	var in_shoulder := Vector3.DOWN * 0.8 + right * 0.55 - facing * 0.35
	# Relaxed, it is out to his side and down, well clear of his ribs.
	var at_rest := right * 1.0 + Vector3.DOWN * 0.45 - facing * 0.15
	_reach(_trigger_upper, _trigger_fore, _trigger_hand,
		rifle * (trigger_spot * Vector3(side, 1.0, 1.0)),
		at_hip.normalized().slerp(at_rest.normalized(), relaxed).slerp(in_shoulder.normalized(), aimed), trigger_grip,
		1.0 if grips or trigger_always else hold, fingers)
	# Supporting arm: elbow down and out on its own side.
	if not hold_support or hold <= 0.0:
		return
	# The weapon turned away to the trigger side of the chest (running
	# sideways): the supporting hand takes it nearer the magazine, or the arm
	# would have to cross the chest.
	var forward := -rifle.basis.z
	var off := facing.signed_angle_to(Vector3(forward.x, 0.0, forward.z).normalized(), Vector3.UP) * -side
	# (Not with a launcher: its rear grip is where it is.)
	var back := 0.0 if grips else clampf(off / 0.7, 0.0, 1.0) * 0.2
	var support_pole := (Vector3.DOWN * 0.9 - right * 0.45).normalized().slerp(
		(Vector3.DOWN * 0.35 - right * 1.0 - facing * 0.1).normalized(), elbow_out)
	var support_fingers := (rifle.basis * (fingers_way * Vector3(-side, 1.0, 1.0))).normalized()
	if fingers_free:
		# Where the elbow will be for a hand at the spot, and from there the
		# way the forearm points: the lie follow it, flat on the weapon.
		var under := (rifle.basis * (palm_faces * Vector3(-side, 1.0, 1.0))).normalized()
		var spot := rifle * palm_spot
		# The middle of what he holds: the hand turns about it.
		var core := spot + under * GRIP_CORE
		var beneath := under
		var top := skeleton.get_bone_global_pose(_upper).origin
		var upper_length := top.distance_to(skeleton.get_bone_global_pose(_fore).origin)
		var fore_length := skeleton.get_bone_global_pose(_fore).origin.distance_to(
			skeleton.get_bone_global_pose(_hand).origin)
		var lie := support_fingers
		for i in 3:
			var wrist := spot - lie * GRIP_AHEAD - under * GRIP_DEPTH
			var along := (wrist - top).normalized()
			var reach := clampf(top.distance_to(wrist), absf(upper_length - fore_length) + 0.01,
				(upper_length + fore_length) * 0.999)
			var out := (support_pole - along * support_pole.dot(along)).normalized()
			var cos_a := clampf((upper_length * upper_length + reach * reach - fore_length * fore_length)
				/ (2.0 * upper_length * reach), -1.0, 1.0)
			var elbow := top + along * upper_length * cos_a + out * upper_length * sqrt(1.0 - cos_a * cos_a)
			var forearm := spot - elbow
			var flat := forearm - under * forearm.dot(under)
			if flat.length() < 0.01:
				break
			lie = flat.normalized()
			# The hand comes round the weapon to meet the forearm, so the
			# wrist is not bent back: the palm faces across weapon and forearm.
			var across := _along.cross(core - elbow)
			if across.length() > 0.01 and relaxed > 0.0:
				across = across.normalized() * signf(across.dot(beneath))
				var turn := minf(beneath.angle_to(across), GRIP_ROLL) * relaxed
				if turn > 0.001:
					under = beneath.rotated(beneath.cross(across).normalized(), turn)
					spot = core - under * GRIP_CORE
		support_fingers = support_fingers.slerp(lie, hold)
		support_fingers = (support_fingers - under * support_fingers.dot(under)).normalized()
		support_goal = spot - support_fingers * GRIP_AHEAD - under * GRIP_DEPTH
		support_grip = Basis(support_fingers, -under, support_fingers.cross(-under)) \
			* Basis(_rest_fingers, -_rest_palm, _rest_fingers.cross(-_rest_palm)).inverse() \
			* _rest_basis
		back = 0.0
	_reach(_upper, _fore, _hand, support_goal + rifle.basis.z * back,
		support_pole, support_grip, hold, support_fingers)


## Whether the supporting arm is (still partly) hanging at his side.
func hanging() -> bool:
	return _hang > 0.0


## Kept short of the most the wrist bends (rad).
const WRIST_SPARE := 0.08
var _twist_last := {}
const TWIST_KEPT_FROM := 2.0


## Two-bone reach with the elbow turned towards `pole`.
func _reach(upper_bone: int, fore_bone: int, hand_bone: int, goal: Vector3,
		pole: Vector3, grip: Basis, weight: float, fingers: Vector3) -> void:
	var skeleton := get_skeleton()
	var upper := skeleton.get_bone_global_pose(upper_bone)
	var fore := skeleton.get_bone_global_pose(fore_bone)
	var hand := skeleton.get_bone_global_pose(hand_bone)
	var a := upper.origin
	var b := fore.origin
	var c := hand.origin
	var upper_length := a.distance_to(b)
	var fore_length := b.distance_to(c)
	var target := c.lerp(goal, weight)
	var reach := clampf(a.distance_to(target),
		absf(upper_length - fore_length) + 0.01, (upper_length + fore_length) * 0.999)
	var along := (target - a).normalized()
	target = a + along * reach
	# Where the elbow goes: on the circle round the shoulder-hand line,
	# towards the pole (eased in from where the animation has it).
	var now := (b - a) - along * (b - a).dot(along)
	var wanted := pole - along * pole.dot(along)
	if now.length() < 0.001:
		now = wanted
	var out := now.normalized().slerp(wanted.normalized(), weight) if wanted.length() > 0.001 \
		else now.normalized()
	out = (out - along * out.dot(along)).normalized()
	var cos_a := clampf((upper_length * upper_length + reach * reach - fore_length * fore_length)
		/ (2.0 * upper_length * reach), -1.0, 1.0)
	var elbow := a + along * upper_length * cos_a + out * upper_length * sqrt(1.0 - cos_a * cos_a)
	var first := Basis(Quaternion((b - a).normalized(), (elbow - a).normalized()))
	var second := Basis(Quaternion((first * (c - b)).normalized(), (target - elbow).normalized()))
	upper.basis = first * upper.basis
	skeleton.set_bone_global_pose(upper_bone, upper)
	skeleton.set_bone_global_pose(fore_bone, Transform3D(second * first * fore.basis, elbow))
	var scale := hand.basis.get_scale()
	# The hand closes on the weapon only as far as the wrist bends.
	# (Past that the grip is tipped back towards the forearm by what is
	# over. It was blended part of the way from the clip's hand instead,
	# and where the two were near half a turn apart the blend went the
	# other way round from one frame to the next: the hand flipped over.)
	var forearm := (target - elbow).normalized()
	var bend := forearm.angle_to(fingers)
	var held := grip
	if bend > WRIST_MOST - WRIST_SPARE:
		var over := fingers.cross(forearm)
		if over.length() > 0.0001:
			held = Basis(over.normalized(), bend - (WRIST_MOST - WRIST_SPARE)) * grip
	var placed := (second * first * hand.basis).orthonormalized().slerp(held.orthonormalized(), weight)
	# The forearm takes its share of the hand's turn about it, as its two
	# bones do: all of it at the wrist wrung the wrist thin.
	var lower := skeleton.get_bone_global_pose(fore_bone)
	var rest := skeleton.get_bone_global_rest(fore_bone).basis.orthonormalized().inverse() \
		* skeleton.get_bone_global_rest(hand_bone).basis.orthonormalized()
	var turned := Quaternion(placed * (lower.basis.orthonormalized() * rest).inverse())
	var axis := (target - elbow).normalized()
	var about := Vector3(turned.x, turned.y, turned.z).dot(axis)
	var twist := wrapf(2.0 * atan2(about, turned.w), -PI, PI)
	# (Near half a turn it is as short either way round, and which way
	# changed from frame to frame: the forearm spun right over. It stays
	# on the side it was last.)
	var last: float = _twist_last.get(fore_bone, twist)
	if absf(twist - last) > PI and absf(last) > TWIST_KEPT_FROM:
		twist -= signf(twist - last) * TAU
	_twist_last[fore_bone] = twist
	if absf(twist) > 0.01:
		lower.basis = Basis(axis, twist * FOREARM_TWIST) * lower.basis
		skeleton.set_bone_global_pose(fore_bone, lower)
	skeleton.set_bone_global_pose(hand_bone, Transform3D(placed.scaled_local(scale), target))
