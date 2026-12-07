extends SkeletonModifier3D
## Mirrors the animated pose left to right, so right-handed clips serve a
## rifle held on the left shoulder. Each bone takes the mirror image of what
## its opposite number (Left… / Right…) did relative to the rest pose; bones
## on the centre line mirror themselves.

var mirrored := false

var _opposite := PackedInt32Array()
var _rest: Array[Transform3D] = []
var _rest_inverse: Array[Transform3D] = []
const FLIP := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))


func _ready() -> void:
	var skeleton := get_skeleton()
	for bone in skeleton.get_bone_count():
		var name := skeleton.get_bone_name(bone)
		var other := name
		if name.contains("Left"):
			other = name.replace("Left", "Right")
		elif name.contains("Right"):
			other = name.replace("Right", "Left")
		var found := skeleton.find_bone(other)
		_opposite.append(found if found >= 0 else bone)
		var rest := skeleton.get_bone_global_rest(bone)
		_rest.append(rest)
		_rest_inverse.append(rest.affine_inverse())


func _process_modification() -> void:
	if not mirrored:
		return
	var skeleton := get_skeleton()
	var flip := Transform3D(FLIP, Vector3.ZERO)
	var wanted: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		var other := _opposite[bone]
		# What the opposite bone did since its rest pose, seen in the mirror.
		var moved := flip * (skeleton.get_bone_global_pose(other) * _rest_inverse[other]) * flip
		wanted.append(moved * _rest[bone])
	# Parents come before their children in the bone list.
	for bone in skeleton.get_bone_count():
		skeleton.set_bone_global_pose(bone, wanted[bone])
