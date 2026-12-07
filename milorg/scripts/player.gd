extends CharacterBody3D
## Third-person shooter player with a cover system.
##
## The camera orbits freely over the right shoulder; out of cover the body
## turns with it. Looking at a wall, crate or rock marks a cover spot, and the
## cover key runs there. In cover the player hugs the surface, sidles along
## it, crouches behind low cover and can run on to the next marked spot.
## Shooting from cover is always aimed: holding aim pops up or leans out, and
## shooting without it brings him out on the sights for as long as the
## trigger is held. There is no blind fire (its code below is unused).
##
## `Visual/Gun/Muzzle` is where accurate shots start from. The `Weapon` node
## is only the visible model: it follows the hands of the animated character.

signal health_changed(hp: int, max_hp: int)
signal ammo_changed(ammo: int, mag_size: int, reloading: bool)
signal hint_changed(text: String)
signal died
## A shot hit something that takes damage.
signal hit_landed(head: bool, killed: bool)
## How wide the shots scatter right now, as a fraction of half the screen height.
signal spread_changed(fraction: float)
## Hurt from this direction: 0 is straight ahead, positive to the right (radians).
signal hurt_from(angle: float)
signal weapon_changed(name: String)

enum CoverState { NONE, MOVING, IN, VAULTING, ROLLING }

const WALK_SPEED := 5.5
const SPRINT_SPEED := 8.5
## Speeds are matched to what the leg clips really cover (measured on the
## planted foot), or the feet slide: aiming is a walk, backing up a walk
## played backwards, and running sideways is slower than running ahead.
const AIM_SPEED := 2.0
const AIM_SIDE_SPEED := 1.6
const BACK_SPEED := 3.2
const AIM_BACK_SPEED := 1.7
const SIDE_SPEED := 4.8
## The legs run up to this far off the way he faces (degrees).
const RUN_TURN_MOST := 100.0
## …but the hips turn at most this far; the rest the feet take up.
const LEGS_TURN_MOST := 68.0
## Moving mostly sideways is slower than running forward: the strafe clip
## is a sidestep, not a run.
const STRAFE_SPEED := 3.0
const ACCELERATION := 40.0
## Vaulting: what can be vaulted (height above the ground, how far across),
## how close in front it must be, and how fast he crosses it.
const VAULT_MAX_HEIGHT := 1.3
const VAULT_MAX_DEPTH := 1.6
const VAULT_REACH := 1.3
const VAULT_SPEED := 3.3
## The vault clip is clear of the obstacle between these fractions of its
## length; the travel is paced so the obstacle is under him just then.
const VAULT_OVER_FROM := 0.35
const VAULT_OVER_TO := 0.62
## How high the code lifts him over the obstacle. With a vault clip the
## clip carries the height itself.
const VAULT_CLEARANCE := 0.1
## The vault clip clears an obstacle this high with its hand 0.12 m short of
## the top; he is lifted by that, plus whatever the obstacle is taller.
const VAULT_CLIP_CLEARS := 1.03
const VAULT_CLIP_LIFT := 0.12
## Dodge roll: double-tap the vault key. How far, how long, and the longest
## gap between the two taps (s).
const ROLL_DISTANCE := 3.5
const ROLL_TIME := 0.7
const DOUBLE_TAP := 0.3
## Running into cover: from this far out he slows, turns his back to it and
## drops into the cover pose.
const COVER_ENTER_DISTANCE := 1.3
const COVER_ENTER_SPEED := 3.0
## Short moves from cover to cover are run crouched (needs a crouch_run clip).
const COVER_CROUCH_RUN_UNDER := 7.0
const COVER_CROUCH_RUN_SPEED := 5.0
const CROUCH_RUN_CLIP_SPEED := 6.6
## Sprinting: forward lean (degrees) and a slightly lower, closer, wider view.
const SPRINT_LEAN := 7.0
## Sprinting, each foot lands this much nearer the middle than in the clip (m).
const SPRINT_LEGS_IN := 0.06
const SPRINT_CLIP_SPEED := 6.6
const CAMERA_DISTANCE_SPRINT := 2.7
const FOV_SPRINT := 81.0
## Within this distance of the open end of high cover he turns to the corner.
const CORNER_STANCE_REACH := 1.0
const MOUSE_SENSITIVITY := 0.0025
const MAX_HP := 100
## The weapons he carries, in the order of the number keys. `prefix` picks the
## carrying clips (`uzi_idle` in place of `rifle_idle`), `weight` the sound of
## the shot (0 light … 1 heavy), `spread` and `recoil` scale the rifle's.
## `part` is the node that leaves the weapon in a reload and `out`, `fresh`
## and `seated` are when (fractions of the reload): the old one leaves the
## gun, a new one is in the hand, and it is home. `grip` is where the
## supporting hand holds it (weapon space); without one the clips place it.
const WEAPONS := [
	{name = "AK-47", scene = "", prefix = "rifle", aim = "rifle_aim_square",
		reload = "rifle_reload", mag = 30, rpm = 600.0, damage = 25, reload_time = 1.6,
		spread = 1.0, recoil = 1.0, climb = 0.5, kick = 0.35, weight = 1.0, part = "Magazine",
		out = 0.17, fresh = 0.46, seated = 0.72, along_hands = true,
		grip = Vector3(0.0, 0.05, -0.3), back = 0.27,
		# (The wrist is behind and above the pistol grip, the palm on it.)
		trigger_spot = Vector3(0.045, 0.036, 0.087),
		butt = 0.04, sight = 0.13},
	{name = "Uzi", scene = "res://milorg/assets/weapons/uzi/uzi.tscn", prefix = "uzi", aim = "uzi_aim",
		reload = "uzi_reload", mag = 32, rpm = 950.0, damage = 13, reload_time = 1.4,
		spread = 2.0, recoil = 0.7, climb = 0.5, kick = 0.6, weight = 0.1, part = "Magazine",
		out = 0.17, fresh = 0.46, seated = 0.72, stretch = 1.8,
		grip = Vector3(0.0, 0.03, -0.17), back = 0.29,
		trigger_spot = Vector3(0.05, 0.026, 0.057),
		butt = 0.06, sight = 0.14},
	{name = "RPG-7", scene = "res://milorg/assets/weapons/rpg7/rpg7.tscn", prefix = "rpg", aim = "rpg_aim",
		reload = "rpg_reload", mag = 1, rpm = 70.0, damage = 0, reload_time = 2.2,
		spread = 0.5, recoil = 4.0, climb = 1.0, kick = 1.0, weight = 1.0, part = "Rocket",
		out = -1.0, fresh = 0.3, seated = 0.7, rocket = true, back = 0.77,
		# Its two grips hang under the tube: the trigger hand's wrist behind
		# the front one, the other hand round the rear one from its side.
		trigger_spot = Vector3(0.045, 0.026, 0.075), grip = Vector3(-0.03, 0.0, 0.175),
		support_fingers = Vector3(0.5, 0.0, -0.85), support_palm = Vector3(0.85, 0.0, 0.5)},
	# A pistol: on his right thigh until it is chosen, and back there when
	# another weapon is. One shot a pull (`semi`). Carried in one hand; the
	# other comes to it only on the sights, wrapped round the trigger hand
	# from its own side.
	{name = "Glock 17", scene = "res://milorg/assets/weapons/glock/glock.tscn", prefix = "glock", aim = "glock_aim",
		reload = "glock_reload", mag = 17, rpm = 420.0, damage = 22, reload_time = 1.3,
		spread = 1.3, recoil = 0.8, climb = 0.6, kick = 0.7, weight = 0.0, part = "Magazine",
		out = 0.16, fresh = 0.46, seated = 0.72, pistol = true, semi = true, sounds = "pistol",
		back = 0.02, trigger_spot = Vector3(0.025, 0.01, 0.045), grip = Vector3(-0.03, -0.035, 0.0),
		support_fingers = Vector3(0.447, 0.0, -0.894), support_palm = Vector3(0.894, 0.0, 0.447)},
	# Nothing in his hands (`none`): what he changes to when the key of the
	# weapon he holds is pressed again. Its clips are `unarmed_…`, and until
	# those exist the pistol's (which leave the hands as they hang).
	{name = "", scene = "none", prefix = "unarmed", aim = "glock_aim",
		reload = "", mag = 0, rpm = 60.0, damage = 0, reload_time = 1.0,
		spread = 1.0, recoil = 0.0, climb = 0.0, kick = 0.0, weight = 0.0, part = "Magazine",
		out = 0.0, fresh = 0.0, seated = 0.0, none = true, back = 0.0},
]
## The last of them: empty hands.
const UNARMED := 4
## The pistol's clips for taking it from the holster and putting it back, and
## when in them (s) it changes between thigh and hand.
const DRAW_CLIP := "glock_draw"
const HOLSTER_CLIP := "glock_holster"
const DRAW_TAKES := 0.35
const DRAW_IN_HAND := 0.105
const HOLSTER_ON_THIGH := 0.245
## Where the holstered pistol sits, in the character's space standing at rest
## (it is fixed to the right thigh from there): the grip up and to the rear,
## the muzzle down.
const HOLSTER_AT := Vector3(0.225, 0.86, 0.06)
## Fired without aiming it is in both hands close in front of his chest, the
## arms bent; on the sights at arm's length. To the trigger side of the
## body's middle, below the eye, ahead.
const PISTOL_HIP := Vector3(0.05, -0.33, 0.3)
## Standing with nothing to shoot at: lowered in both hands in front of his
## belt (from the same point), the muzzle this far below level (rad).
const PISTOL_READY := Vector3(0.06, -0.52, 0.3)
const PISTOL_READY_DIP := 0.7
## How far the supporting elbow is turned out in that hold (0…1).
const PISTOL_READY_ELBOWS := 0.6
## How far the trigger arm's elbow is out to his side in it (0…1). (All the
## way out the forearm came in from the side, and the wrist could not turn
## the hand onto the grip: it lay on top of the pistol.)
const PISTOL_READY_ELBOW_OUT := 0.4
const PISTOL_AIM := Vector3(0.03, -0.16, 0.42)
## His eye above the line of his shoulders (m).
const PISTOL_EYE := 0.2
## How the pistol lies in the hand that carries it when the clips have it
## (the hand bone's space): measured from `glock_hip`, where the clip's hand
## has it pointing straight ahead.
const PISTOL_IN_HAND := Basis(Quaternion(0.7269, -0.1617, -0.1102, 0.6583))
## Changing weapon: how long it takes; the weapon in the hands changes halfway.
const SWAP_TIME := 0.5
## How far up from his side the pistol is before its first shot leaves (0…1),
## and how fast it comes up and goes down (1/s; the long guns' is 7).
const PISTOL_UP_TO_FIRE := 0.75
## How far the pistol's slide comes back with a shot (m).
const SLIDE_TRAVEL := 0.025
const PISTOL_UP_RATE := 11.0
const SWAP_CLIP := "weapon_swap"
## Taking a long gun into empty hands (s).
const TAKE_OUT_TIME := 0.2
## The recoil keeps the rhythm of the shots: every kick is over by the time
## the next round leaves, and never lasts longer than this (s).
const KICK_TIME := 0.11
## How far each shot lifts the view, the most a burst can lift it, and how
## far it wanders sideways per shot (radians).
const RECOIL_CLIMB := 0.003
const RECOIL_CLIMB_MAX := 0.026
const RECOIL_SWAY := 0.002
## Each shot also knocks the body back this far (m).
const RECOIL_BODY := 0.025
## The sharp part of each shot: a nod of the view, and the rifle jumping
## back and up in the hands.
const RECOIL_PUNCH := 0.006
const RECOIL_PUSH := 0.05
## Shouldered, the kick goes into the body: how far it turns that shoulder
## back (radians, for a weapon with recoil and kick 1).
const RECOIL_SHOULDER := 0.25
## How much of the weapon's own push back is left when it is shouldered: it
## pumps a centimetre in his shoulder, the rest moves him.
const RECOIL_PUMP := 0.5
const RECOIL_MUZZLE_RISE := 0.07
## How fast the view settles back once the trigger is let go (per second).
const RECOIL_RECOVERY := 7.0
## The view also rocks sideways with each shot (radians).
const RECOIL_ROLL := 0.005
## Scatter: the tightest it gets shouldered and from the hip, and how much
## wider it grows at full bloom. Each shot adds to the bloom, moving keeps
## some of it, and it closes again once the trigger is let go.
const SPREAD_AIM := deg_to_rad(0.1)
const SPREAD_HIP := deg_to_rad(1.1)
const BLOOM_AIM := deg_to_rad(0.9)
const BLOOM_HIP := deg_to_rad(2.8)
const BLOOM_PER_SHOT := 0.11
const BLOOM_MOVING := 0.3
const BLOOM_RECOVERY := 2.6
## Reloading without a clip for it: how far the muzzle tips down (radians).
const RELOAD_TIP := 0.55
## Reloading: how far the knees give and the body hunches over the weapon.
const RELOAD_HUNCH := 0.07
const MAX_BULLET_MARKS := 80
const RANGE := 200.0
const FOV_HIP := 75.0
const FOV_AIM := 50.0
const HIT_MASK := 0b101  # world + enemies
const WORLD_MASK := 0b001

## How far away a cover spot can be picked, in metres.
const COVER_SEARCH := 18.0
## Distance from the cover surface to the middle of the body.
const COVER_GAP := 0.5
## How far the model is moved back from there, against the cover (m).
const COVER_SNUG_LOW := 0.36
const COVER_SNUG_HIGH := 0.3
## How far his head is turned along standing cover, the way he moves (degrees).
const COVER_LOOK := 60.0
## A shot from cover that would strike something this close to the muzzle
## (the cover's own corner), with the crosshair clear of it, goes where the
## crosshair is instead (m).
const COVER_CLEAR := 1.5
## Moving along cover onto the cover beside it: the most its face may stand
## out or back from this one (m), half his width (m), and how fast he steps
## out or in to follow it (m/s).
const COVER_STEP_MOST := 0.45
const COVER_BODY := 0.45
const COVER_STEP_SPEED := 1.5
## How long he takes to sink from standing cover to kneeling cover, or rise (s).
const COVER_LEVEL_BLEND := 0.45
## Out of cover, something this close in front of the muzzle stops the shot
## there, whatever the crosshair is on (m).
const MUZZLE_NEAR := 2.0
## Whether he turns towards the corner at the open end of standing cover.
const CORNER_TURN := false
## Cover this close is taken with the cover key wherever he is looking (m).
const COVER_NEARBY := 1.8
## How far ahead of him cover is taken from (m).
const COVER_REACH := 2.2
const COVER_SIDLE_SPEED := 1.0
## Crouched sidling is slower. Both suit the sidestep clips.
const COVER_CROUCH_SPEED := 1.0
const COVER_RUN_SPEED := 8.5
## Cover must reach this height to count at all, and the second to hide a
## standing character (below that it is low cover and the player crouches).
const LOW_PROBE := 0.7
const HIGH_PROBE := 1.55
## Seconds of pushing away from cover, or into an edge, before it takes effect.
const LEAVE_HOLD := 0.2
const CORNER_HOLD := 0.35
## Blind fire scatters shots inside a cone of this half-angle.
const BLIND_SPREAD := deg_to_rad(7.0)
## How long the blind-fire pose is held after a blind shot.
const BLIND_HOLD := 0.5
## How high the rifle is held when blind firing round the end of low cover (m).
const BLIND_LOW_SIDE_HEIGHT := 0.75
## How far to the side a blind shot round an end starts: clear of the corner (m).
const BLIND_SIDE_REACH := 1.0
## How far to his side the corner blind-fire clips hold the rifle (m).
const BLIND_GRIP_OUT := 0.47
## How long the character keeps the rifle shouldered after a shot.
const AIM_POSE_HOLD := 1.6
## The relaxed hold (low ready): where the grip is from the middle of the
## chest, and where the muzzle points (to the supporting side, up, ahead).
const READY_AHEAD := 0.22
const READY_SIDE := 0.05
const READY_UP := -0.36
const READY_AIM := Vector3(0.8, -0.6, 0.12)
## How far the chest is turned in the relaxed hold (rad): nearly square on.
const READY_BLADE := 0.15
## How far the weapon's top is turned up from facing straight ahead.
const READY_ROLL := 1.0
## Hip hold: the grip this far out from the middle of the hips, above them
## and ahead of them (m).
const HIP_SIDE := 0.15
const HIP_UP := 0.1
const HIP_AHEAD := 0.2
## How much of the steady aim-pose trunk is kept while holding at the hip.
const HIP_TORSO_STILL := 0.65
## How much of the chest's movement over a stride the weapon at the hip
## goes along with, in place and in turning.
const HIP_CARRIED := 0.8
const HIP_TURNED := 0.25
## How far the hip hold goes round with a chest that is turned off the aim.
const HIP_WITH_CHEST := 0.7
## Shoulder hold: the butt plate from the shoulder joint, inwards, up and
## ahead (m), and how far over the sights the eye looks.
const SHOULDER_IN := 0.06
const SHOULDER_UP := 0.02
const SHOULDER_AHEAD := 0.05
const EYE_ABOVE_SIGHTS := 0.045
## Of the gap between sights and eye, the share the weapon moves (the head
## tips over for the rest).
const SIGHTS_TO_EYE := 0.4
const SIGHTS_UP_TO_EYE := 0.75
## How far the chest turns side-on to the target when aiming (radians).
const AIM_BLADE := 0.3
const HIP_BLADE := 0.6
## Blind fire over low cover: the grip this high over the ground, this far
## towards the cover and to his weapon side (m).
const OVER_UP := 1.12
## Blind firing over low cover he sits side-on to it, turned this far
## towards it from square along it (degrees).
const OVER_TURNED := 20.0
## Sprinting: where the grip is from the middle of the shoulders (ahead, to
## the trigger side, up), and the way the muzzle points (x to the supporting
## side, y up, z ahead).
const CARRY_AHEAD := 0.27
const CARRY_SIDE := 0.14
const CARRY_UP := -0.27
const CARRY_AIM := Vector3(0.75, 0.4, 0.55)
## How much of the shoulders' swing the weapon takes.
const CARRY_SWUNG := 0.85
## Sprinting, the carried weapon pumps with his arms, in step with his legs:
## the feet this far apart fore and aft is a full stride (m); the weapon
## turns this far each way (rad), and goes this far ahead and up at each
## end of the swing (m).
const CARRY_PUMP_STRIDE := 0.7
const CARRY_PUMP_TURN := 0.2
const CARRY_PUMP_AHEAD := 0.03
const CARRY_PUMP_UP := 0.03
## Behind cover: the same, with the muzzle down.
const COVER_CARRY_AHEAD := 0.24
const COVER_CARRY_SIDE := 0.12
const COVER_CARRY_UP := -0.16
const COVER_CARRY_UP_LOW := -0.14
const COVER_CARRY_AHEAD_LOW := 0.17
const COVER_CARRY_AIM_LOW := Vector3(0.8, -0.4, 0.3)
const COVER_CARRY_AIM := Vector3(0.45, -0.8, 0.3)
## Reloading the launcher: its grip this far out to his side, up and ahead.
const TUBE_SIDE := 0.22
const TUBE_UP := 1.1
const TUBE_AHEAD := 0.13
## Where the palm of the loading hand is, in the launcher's space: resting
## under the tube ahead of the trigger, with the rocket's tail at the muzzle, and with it pushed in.
## (The palm is under the rocket, which it holds 18 cm from the tail.)
const ROCKET_REST := Vector3(0.0, 0.07, -0.13)
const ROCKET_START := Vector3(-0.02, 0.066, -0.48)
const ROCKET_PUSHED := Vector3(-0.02, 0.066, -0.4)
const ROCKET_HELD := Vector3(0.02, 0.0455, 0.18)
const TUBE_UP_LOW := 0.75
## The launcher on his shoulder: where the shoulder joint is in the weapon's
## space (to the trigger side of the tube, under it, behind the grip). At
## rest the muzzle is this far above level (rad) and a little out to the
## side, and it comes level to aim at this rate (1/s).
const TUBE_ON_SHOULDER := Vector3(0.075, 0.045, 0.32)
## The same at rest: higher, clear of the top of the shoulder (it lay in it),
## and a little further from his head.
const TUBE_ON_SHOULDER_REST := Vector3(0.045, -0.035, 0.32)
const TUBE_REST_RISE := 0.3
const TUBE_REST_OUT := 0.06
const TUBE_LEVEL_RATE := 4.0
const TUBE_CARRY_SIDE := 0.06
const TUBE_CARRY_DOWN := 0.4
const TUBE_CARRY_AHEAD := 0.28
const TUBE_AHEAD_COVER := 0.22
const OVER_AHEAD := 0.3
const OVER_SIDE := 0.15
## Ground speeds the clips were made for (from the models window).
const CROUCH_CLIP_SPEED := 1.6
const COVER_LOW_CLIP_SPEED := 0.8
const COVER_HIGH_CLIP_SPEED := 0.8
const WALK_CLIP_SPEED := 1.45
const RUN_CLIP_SPEED := 5.5
const RUN_FROM := 3.5
## The crouch-walk clip is a high stoop (head at 1.4 m): squash the model
## while it plays so the head stays below waist-high cover.
const CROUCH_WALK_SQUASH := 0.72
const STRAFE_CLIP_SPEED := 1.0
const BLIND_BACK_CLIP := "blind_fire_low_back"
const STRAFE_RUN_CLIP_SPEED := 3.6
const WALK_BACK_CLIP_SPEED := 1.3
const RUN_BACK_CLIP_SPEED := 2.7
const RUN_BACK_FROM := 2.4
## The sideways jog: what the clip covers, which way (degrees off straight
## ahead), and how fast he goes with it.
const STRAFE_JOG_CLIP_SPEED := 2.1
const STRAFE_JOG_HEADING := 100.0
const STRAFE_JOG_SPEED := 3.0
## The strafe clips do not travel squarely sideways but this far off straight
## ahead (degrees): the walk and the run.
const STRAFE_HEADING := 81.0
const STRAFE_RUN_HEADING := 66.0
## How far the body leans into a sidestep at full sideways speed (degrees),
## from the hip and while aiming.
const STRAFE_LEAN := 4.0
const STRAFE_LEAN_AIMING := 3.0
## Sprinting diagonally the whole body leans this far into it (degrees).
const SPRINT_SIDE_LEAN := 9.0
## The most his body turns off the view to face the way he sprints (rad).
const SPRINT_TURN_MOST := 1.3
## How much of the shoulders' rocking side to side is taken out at a sprint.
const SPRINT_LEVEL := 0.75
## How much of the sprint clips' forward bend at the waist is taken out.
const SPRINT_UPRIGHT := 0.6
const SPRINT_UPRIGHT_OWN := 0.3
const RUN_UPRIGHT := 0.7
## How long after a sprint the first shot waits, the weapon coming to the hip (s).
const SPRINT_TO_FIRE := 0.2
## Moving in the stealth crouch, and while aiming in it (m/s).
const CROUCH_SPEED := 1.5
## What `stealth_walk` covers at rate 1 (m/s).
const STEALTH_CLIP_SPEED := 1.45
const CROUCH_AIM_SPEED := 1.4
## Shooting from cover without aiming: how long it takes to come out before
## the first shot, and how long he stays out after the last (s).
const FIRE_OUT_DELAY := 0.22
const FIRE_OUT_HOLD := 0.45
## The aim pose that is laid over the upper body, and the bones it takes
## over (names without the "mixamorig_" prefix).
const AIM_CLIP := "rifle_aim_square"
## Aiming round the end of high cover: the feet step this far out (m) and the
## body leans the rest of the way from the hips (radians).
const AIM_LEAN_STEP := 0.3
const AIM_LEAN_ROLL := 0.3
## Blind fire: no part of the body comes nearer the end of the cover than this.
const BLIND_BODY_MARGIN := 0.1
## Footsteps: the length of a stride walking and sprinting (m).
const STRIDE_WALK := 0.75
const STRIDE_SPRINT := 1.3
const UPPER_BODY_BONES := ["Spine", "Spine1", "Spine2", "Neck", "Head",
	"LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
	"RightShoulder", "RightArm", "RightForeArm", "RightHand"]
const LEAN_DISTANCE := 0.75
## Blind fire round a corner shifts the body this far towards the corner,
## so the hands (0.4 m out from the body) reach past it.
const BLIND_LEAN := 0.35
const CAMERA_HEIGHT := 1.6
const CAMERA_HEIGHT_CROUCHED := 1.2
const CAMERA_HEIGHT_LOW_AIM := 1.38
const CAMERA_DISTANCE := 3.2
## Aiming brings the camera right up behind the right shoulder.
const CAMERA_DISTANCE_AIM := 1.25
const CAMERA_SIDE := 0.6
const CAMERA_SIDE_AIM := 0.5
## In cover the camera sits a little further back, to show the cover too.
const CAMERA_DISTANCE_COVER := 3.3
## At an end of cover the camera comes closer and moves out to the open side.
const CAMERA_DISTANCE_COVER_END := 2.8
const CAMERA_SIDE_COVER_END := 1.05
const CAMERA_SIDE_COVER_END_AIM := 0.75

var hp := MAX_HP
var ammo := 30
## The weapon in his hands: these follow WEAPONS[weapon_index].
var weapon_index := 0
var mag_size := 30
var fire_interval := 0.1
var reload_time := 1.6
var reload_clip := "rifle_reload"
var damage := 25
var dead := false

var cover_state := CoverState.NONE
## Points from the cover surface towards the player.
var cover_normal := Vector3.ZERO
## True when the current cover is too low to stand behind.
var cover_low := false
## True while popped up or leaning out to aim.
var exposed := false
## The stealth crouch out of cover (the crouch key toggles it).
var crouching := false
## The marked cover spot: empty, or {position, normal, low}.
var cover_target := {}

var _yaw := 0.0
var _pitch := 0.0
var _fire_cooldown := 0.0
var _reload_left := 0.0
var _blind_left := 0.0
## Shooting from cover without the aim button: how long he stays out after
## the last shot, and how long he has been out.
var _fire_out := 0.0
var _out_for := 0.0
var _blind_origin := Vector3.ZERO
var _blind_direction := Vector3.FORWARD
## Which end of high cover the last blind shot went round: 1 or -1 along
## the cover tangent, 0 for none.
var _blind_side := 0.0
## How far along the cover its end is, in the direction of `_blind_side` (m).
var _blind_end := 0.75
## Sneaking he is bent forward over his knees, less so on the sights (rad).
const STEALTH_STOOP := 0.5
## How fast he turns to the way he sneaks (1/s).
const STEALTH_TURN := 7.0
const STEALTH_STOOP_AIMING := 0.3
var _aim_pose_left := 0.0
## The view is turning round him while he stands (see _move_free).
var _free_look := false
const FREE_LOOK_HEAD := 1.0
## How fast he turns back to the view when he moves or aims (1/s).
const FREE_LOOK_BACK := 14.0
var _right_hand_bone := -1
var _tree: AnimationTree
var _swap_clip_node: AnimationNodeAnimation
## What is still to happen in the change of weapons: [seconds from its start, what].
var _swap_events: Array = []
var _swap_for := 0.0
## The pistol is in his hand (and not on his thigh).
var _pistol_out := false
## 0 lowered in both hands … 1 up in front of him (fired or aimed).
var _pistol_raise := 0.0
## 0 the launcher resting on his shoulder, muzzle up … 1 level, aimed.
var _tube_raise := 0.0
var _tube_shoulder := Vector3.ZERO
var _pistol: Node3D
var _holster_place := Transform3D.IDENTITY
## The trigger has been pulled and no shot has come of it yet (weapons that
## fire once a pull).
var _trigger_fresh := false
var _clips_node: AnimationNodeTransition
## 0 standing behind cover … 1 kneeling: eased, for where the weapon is held.
var _cover_kneel := 0.0
var _clip := ""
var _aim_weight := 0.0
var _left_hand_bone := -1
var _hips_bone := -1
var _head_bone := -1
var _head_top_bone := -1
var _right_arm_bone := -1
var _left_arm_bone := -1
var _right_leg_bone := -1
var _left_leg_bone := -1
var _leave_held := 0.0
var _corner_held := 0.0
var _lost_cover := 0.0
var _sidle_direction := 1.0
var _move_goal := {}
var _move_via := Vector3.INF
var _move_time_left := 0.0
var _detour_side := 0.0
var _detour_left := 0.0
var _input_locked := false
var _camera_height := CAMERA_HEIGHT
var _hint := ""
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _tracer_mesh := BoxMesh.new()
var _tracer_material := StandardMaterial3D.new()
var _marker: MeshInstance3D
var _since_shot := 10.0
## View offset from recoil (x = up, y = sideways) and where it is heading.
var _recoil := Vector2.ZERO
var _recoil_goal := Vector2.ZERO
var _muzzle_flash: Node3D
var _casing_mesh := BoxMesh.new()
var _casing_shape := SphereShape3D.new()
var _impact_mesh := SphereMesh.new()
var _impact_material := StandardMaterial3D.new()
var _flash_left := 0.0
## The vault under way: from, to, height (m above the ground), time and
## duration (s).
var _vault := {}
var _lean_offset := Vector3.ZERO
var _vault_option := {}
var _vault_tip := 0.0
var _roll_left := 0.0
var _roll_direction := Vector3.ZERO
var _last_vault_tap := -10.0
var _sprinting := false
var _entering := false
var _move_crouched := false
var _path: MeshInstance3D
var _path_mesh := ImmediateMesh.new()
var _vault_lift := 0.0
var _free_spot_shape := SphereShape3D.new()
var _bloom := 0.0
## Rifle on the left shoulder and the camera over it: the whole character is
## mirrored, so every clip serves both sides. `_right_hand_bone` is then the
## left hand (the one on the grip).
var _left_shoulder := false
var _mirror: SkeletonModifier3D
## How he moves sideways from the hip, to compare in play (F8 cycles):
## 0 the legs run the way he goes and the body twists back to the target,
## 1 the crossover strafe-run clips with the chest square to the target,
## 2 a slower side-step with the walking strafe clips.
## 3 the sideways jog (`strafe_jog_*`): pelvis and chest face the target.
var strafe_style := 3
var _gait := "ahead"
var _stride := 0.0
var _left_ik: SkeletonModifier3D
var _shake := 0.0
var _reload_tip := 0.0
var _loading_palm := Vector3.ZERO
var _tube_chest := Vector3.ZERO
var _mag_dropped := false
var _mag_seated := false
var _marks: Array[Node3D] = []
var _mark_mesh := QuadMesh.new()
var _spark_mesh := BoxMesh.new()
var _spark_material := StandardMaterial3D.new()
var _smoke_material := StandardMaterial3D.new()
var _mag_mesh := BoxMesh.new()
var _sounds := {}
var _weapons: Array[Node3D] = []
var _ammo_by_weapon: Array[int] = []
var _aim_node: AnimationNodeAnimation
var _steady: SkeletonModifier3D
var anatomy: SkeletonModifier3D
## The weapon is held by the body (hip or shoulder), not by the animation's
## hands, and how far that has come in (0…1).
var _holding := false
var _sprint_carry := 0.0
var _carry_kind := 1
var _hold := 0.0
var _torso_still := 0.0
var _body_pitch := 0.0
var _sight_fit := Vector3.INF
var _cover_look := 0.0
var _sprint_turn := 0.0
var _carry_pump := 0.0
## The free arm's swing with the launcher on his shoulder (-1 back … 1 ahead),
## and how far the hand goes ahead and up with it (m).
var _free_swing := 0.0
## Running, the elbow is bent: the hand is carried this much higher and
## further ahead than it hangs (m).
var _free_run := 0.0
const FREE_RUN_UP := 0.2
const FREE_RUN_AHEAD := 0.2
const FREE_SWING_AHEAD := 0.26
## How much of the swing is kept going back (the shoulder gives less there).
const FREE_SWING_BACK := 0.4
const FREE_SWING_UP := 0.05
const FREE_SWING_UP_AHEAD := 0.14
var _left_foot_bone := -1
var _right_foot_bone := -1
## Which way along the cover he is crossing a gap to the next one (0: not).
var _bridging := 0.0
var _since_sprint := 1.0
var _blade_relaxed := 0.0
## 1 while a reload's clip has the weapon level, easing to 0 after it: the
## weapon goes from there straight back into the hold.
var _level := 0.0
var _cover_look_goal := 0.0
var _hip_height := 0.95
var _chest_mean := Vector3.INF
var _chest_turn_mean := 0.0
var _reload_node: AnimationNodeAnimation
var _fire_node: AnimationNodeAnimation
## The magazine or rocket of the weapon in his hands, and where it sits in it.
var _part: Node3D
var _part_home: Transform3D
var _part_dropped := false
var _bolt_done := false
var _swap_left := 0.0
var _swap_to := -1
var _left_fore_bone := -1
var _right_fore_bone := -1
## The shoulder the player chose; at an end of cover the open side overrides it.
var _shoulder_choice := false
## Which side of the screen the open end of the cover is on: -1, 0 (none) or 1.
var _cover_view_side := 0.0
var _body_bones: PackedInt32Array = []
var _step_travel := 0.0
var _step_count := 0
var _was_on_floor := true
var _blast_shake := 0.0
var _acoustics: Node

@onready var visual: Node3D = $Visual
@onready var character: Node3D = $Visual/Mongoose
@onready var cam_pivot: Node3D = $CamPivot
@onready var spring_arm: SpringArm3D = $CamPivot/SpringArm3D
@onready var camera: Camera3D = $CamPivot/SpringArm3D/Camera3D
@onready var muzzle: Marker3D = $Visual/Gun/Muzzle
@onready var weapon: Node3D = $Weapon
@onready var weapon_muzzle: Marker3D = $Weapon/Muzzle


func _ready() -> void:
	_tracer_mesh.size = Vector3(0.03, 0.03, 1.0)
	_tracer_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_material.albedo_color = Color(1.0, 0.9, 0.4)
	_free_spot_shape.radius = 0.3
	_casing_shape.radius = 0.012
	_yaw = rotation.y
	# The camera rig keeps its own rotation, so the body can face elsewhere.
	cam_pivot.top_level = true
	weapon.top_level = true
	# This script picks the clips itself (rifle set, crouch, aim).
	character.auto_animate = false
	_build_animation_tree()
	_right_hand_bone = character.skeleton.find_bone("mixamorig_RightHand")
	_left_hand_bone = character.skeleton.find_bone("mixamorig_LeftHand")
	_hips_bone = character.skeleton.find_bone("mixamorig_Hips")
	_head_bone = character.skeleton.find_bone("mixamorig_Head")
	_left_foot_bone = character.skeleton.find_bone("mixamorig_LeftFoot")
	_right_foot_bone = character.skeleton.find_bone("mixamorig_RightFoot")
	_head_top_bone = character.skeleton.find_bone("mixamorig_HeadTop_End")
	_right_arm_bone = character.skeleton.find_bone("mixamorig_RightArm")
	_left_arm_bone = character.skeleton.find_bone("mixamorig_LeftArm")
	_right_leg_bone = character.skeleton.find_bone("mixamorig_RightUpLeg")
	_left_leg_bone = character.skeleton.find_bone("mixamorig_LeftUpLeg")
	_right_fore_bone = character.skeleton.find_bone("mixamorig_RightForeArm")
	_left_fore_bone = character.skeleton.find_bone("mixamorig_LeftForeArm")
	for bone: String in ["Hips", "Spine2", "Head", "LeftArm", "RightArm", "LeftUpLeg",
			"RightUpLeg", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot"]:
		var index: int = character.skeleton.find_bone("mixamorig_" + bone)
		if index != -1:
			_body_bones.append(index)
	_mirror = SkeletonModifier3D.new()
	_mirror.set_script(preload("res://milorg/scripts/mirror_pose.gd"))
	character.skeleton.add_child(_mirror)
	_steady = SkeletonModifier3D.new()
	_steady.set_script(preload("res://milorg/scripts/steady_torso.gd"))
	character.skeleton.add_child(_steady)
	var left_hand_ik := SkeletonModifier3D.new()
	left_hand_ik.set_script(preload("res://milorg/scripts/left_hand_ik.gd"))
	left_hand_ik.place_weapon = _update_weapon_model
	character.skeleton.add_child(left_hand_ik)
	_left_ik = left_hand_ik
	# Last of all: reads the finished pose and notes what no body can do.
	anatomy = SkeletonModifier3D.new()
	anatomy.set_script(preload("res://milorg/scripts/anatomy.gd"))
	character.skeleton.add_child(anatomy)
	_build_marker()
	_build_muzzle_flash()
	_build_effects()
	_build_weapons()
	_update_camera(1.0)
	health_changed.emit(hp, MAX_HP)


func _unhandled_input(event: InputEvent) -> void:
	if dead or not _has_pointer():
		return
	if event is InputEventMouseMotion:
		var sensitivity := MOUSE_SENSITIVITY * camera.fov / FOV_HIP
		_yaw -= event.relative.x * sensitivity
		_pitch = clampf(_pitch - event.relative.y * sensitivity, -1.2, 1.0)
	# The wheel is pressed and released within one frame, so it is read here.
	for i in UNARMED:
		if event.is_action_pressed("weapon_%d" % (i + 1)):
			# The key of the weapon in his hands puts it away.
			request_weapon(UNARMED if i == _wanted_weapon() else i)
	# (The wheel goes round the weapons only; from empty hands, to the first
	# or the last.)
	if event.is_action_pressed("weapon_next"):
		request_weapon((_wanted_weapon() + 1) % UNARMED if _wanted_weapon() != UNARMED else 0)
	elif event.is_action_pressed("weapon_previous"):
		request_weapon((_wanted_weapon() + UNARMED - 1) % UNARMED)


func _process(delta: float) -> void:
	_update_recoil(delta)
	_update_camera(minf(1.0, 10.0 * delta))
	# The left hand is busy with the magazine, or planted on the obstacle.
	_left_ik.force = _blind_firing() and not _blind_over()
	_left_ik.enabled = cover_state != CoverState.VAULTING and _swap_left <= 0.0 \
		and (_clip != "rifle_sprint" or WEAPONS[weapon_index].has("butt")) \
		and WEAPONS[weapon_index].has("grip") \
		and not (is_reloading() and _has_clip(reload_clip))
	spread_changed.emit(tan(spread()) / tan(deg_to_rad(camera.fov) / 2.0))
	_flash_left -= delta
	if _flash_left <= 0.0:
		_muzzle_flash.visible = false
	_update_animation()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	_update_footsteps(delta)
	if dead:
		_set_cover_target({})
		_steer(Vector3.ZERO, delta)
		move_and_slide()
		return

	# Cover picking and shooting read the camera, which otherwise only moves
	# on rendered frames: bring it up to date with the latest mouse input.
	_place_camera()
	_fire_out = maxf(0.0, _fire_out - delta)
	var aiming := _aim_held()
	_blind_left = maxf(0.0, _blind_left - delta)
	_aim_pose_left = maxf(0.0, _aim_pose_left - delta)
	exposed = cover_state == CoverState.IN and aiming
	_out_for = _out_for + delta if exposed else 0.0

	if cover_state == CoverState.VAULTING:
		_set_cover_target({})
		_move_vault(delta)
		_update_lean(delta)
		_update_weapon(delta)
		_update_hint()
		return

	if cover_state == CoverState.ROLLING:
		_set_cover_target({})
		_move_roll(delta)
		move_and_slide()
		_update_lean(delta)
		_update_weapon(delta)
		_update_hint()
		return

	if Input.is_action_just_pressed("shoulder"):
		_shoulder_choice = not _left_shoulder
	_update_cover_side()
	set_left_shoulder(_cover_view_side < 0.0 if _cover_view_side != 0.0 else _shoulder_choice)
	_set_cover_target(_find_cover_target())
	_vault_option = _find_vault() if cover_state != CoverState.MOVING else {}
	if Input.is_action_just_pressed("crouch") and cover_state == CoverState.NONE:
		crouching = not crouching
	if cover_state != CoverState.NONE or not is_on_floor():
		crouching = false
	if Input.is_action_just_pressed("cover") and cover_state == CoverState.IN:
		# The same key lets go of the cover again.
		cover_state = CoverState.NONE
		_set_cover_target({})
	elif Input.is_action_just_pressed("cover") and not cover_target.is_empty():
		_run_to(cover_target)
	elif Input.is_action_just_pressed("vault"):
		var now := Time.get_ticks_msec() / 1000.0
		if not _vault_option.is_empty():
			_start_vault(_vault_option)
			return
		if now - _last_vault_tap <= DOUBLE_TAP and cover_state == CoverState.NONE \
				and is_on_floor():
			_last_vault_tap = -10.0
			_start_roll()
			return
		_last_vault_tap = now

	match cover_state:
		CoverState.NONE:
			_move_free(delta, aiming)
		CoverState.MOVING:
			_move_to_cover(delta)
		CoverState.IN:
			_move_in_cover(delta)
	move_and_slide()

	_update_lean(delta)
	var fov := FOV_AIM if aiming else (FOV_SPRINT if _is_sprinting() else FOV_HIP)
	camera.fov = lerpf(camera.fov, fov, minf(1.0, (12.0 if aiming else 5.0) * delta))
	_update_weapon(delta)
	_update_hint()


# --- Vaulting ---------------------------------------------------------------

## The low obstacle that can be vaulted right now: the cover he is behind, or
## one close in front of him. Empty when there is none.
func _find_vault() -> Dictionary:
	if not is_on_floor():
		return {}
	var space := get_world_3d().direct_space_state
	var ground := global_position
	var direction: Vector3
	var face: Vector3
	if cover_state == CoverState.IN:
		if not cover_low:
			return {}
		direction = -cover_normal
		face = ground + direction * COVER_GAP
	else:
		var forward := -global_basis.z
		var from := ground + Vector3.UP * LOW_PROBE
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			from, from + forward * VAULT_REACH, WORLD_MASK))
		if hit.is_empty():
			return {}
		direction = -Vector3(hit.normal.x, 0.0, hit.normal.z).normalized()
		if direction.dot(forward) < 0.7:
			return {}
		face = Vector3(hit.position.x, ground.y, hit.position.z)

	# Nothing may stand in the way above it, all the way to the far side.
	var far := face + direction * (VAULT_MAX_DEPTH + 1.0)
	var over := Vector3.UP * (VAULT_MAX_HEIGHT + 0.15)
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(
			ground + over, far + over, WORLD_MASK)):
		return {}

	# Walk across the top until the ground is clear again.
	var height := 0.0
	var depth := 0.1
	while depth <= VAULT_MAX_DEPTH + 0.01:
		var at := face + direction * depth
		var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			at + over, at + Vector3.UP * 0.2, WORLD_MASK))
		if top.is_empty():
			break
		height = maxf(height, top.position.y - ground.y)
		depth += 0.15
	if depth > VAULT_MAX_DEPTH or height < 0.4:
		return {}
	var landing := face + direction * (depth + 0.6)
	if not _spot_is_free(landing):
		return {}
	var near := _flat_distance(face, ground)
	return {"from": ground, "to": landing, "height": height, "direction": direction,
		"near": near, "far": near + depth}


func _start_vault(option: Dictionary) -> void:
	_vault = option.duplicate()
	_vault.time = 0.0
	_vault.duration = clampf(option.from.distance_to(option.to) / VAULT_SPEED, 0.7, 1.0)
	cover_state = CoverState.VAULTING
	exposed = false
	_blind_left = 0.0
	_aim_pose_left = 0.0
	_input_locked = false
	velocity = Vector3.ZERO
	_face(option.direction)


## He is carried across in a straight line; nothing collides on the way.
func _move_vault(delta: float) -> void:
	_vault.time += delta
	var t := minf(1.0, _vault.time / _vault.duration)
	var lift := 0.0
	if not _has_clip("vault"):
		lift = (_vault.height + VAULT_CLEARANCE) \
			* smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.75, 1.0, t))
	else:
		lift = (VAULT_CLIP_LIFT + maxf(0.0, _vault.height - VAULT_CLIP_CLEARS)) \
			* smoothstep(0.25, 0.4, t) * (1.0 - smoothstep(0.6, 0.75, t))
	_vault_lift = lift
	_vault_tip = -0.07 * sin(PI * t)
	# Reach the obstacle as the clip leaves the ground and be past it as the
	# clip comes down.
	var total: float = _vault.from.distance_to(_vault.to)
	var before: float = maxf(0.0, _vault.near - 0.15)
	var after: float = minf(total, _vault.far + 0.15)
	var gone: float
	if t < VAULT_OVER_FROM:
		gone = before * t / VAULT_OVER_FROM
	elif t < VAULT_OVER_TO:
		gone = lerpf(before, after, (t - VAULT_OVER_FROM) / (VAULT_OVER_TO - VAULT_OVER_FROM))
	else:
		gone = lerpf(after, total, (t - VAULT_OVER_TO) / (1.0 - VAULT_OVER_TO))
	global_position = _vault.from + _vault.direction * gone + Vector3.UP * lift
	if t >= 1.0:
		_vault_lift = 0.0
		_vault_tip = 0.0
		cover_state = CoverState.NONE
		# Land running if a movement key is held.
		var keep_going := Input.get_vector(
			"move_left", "move_right", "move_forward", "move_back").length() > 0.1
		velocity = _vault.direction * WALK_SPEED * (1.0 if keep_going else 0.3)


# --- Dodge roll -------------------------------------------------------------

## Rolls the way he is moving, or forward when standing still.
func _start_roll() -> void:
	var wish := _camera_relative(
		Input.get_vector("move_left", "move_right", "move_forward", "move_back"))
	_roll_direction = wish.normalized() if wish.length() > 0.1 else -global_basis.z
	_roll_left = ROLL_TIME
	cover_state = CoverState.ROLLING
	_aim_pose_left = 0.0
	_face(_roll_direction)


func _move_roll(delta: float) -> void:
	_roll_left -= delta
	var speed := ROLL_DISTANCE / ROLL_TIME
	velocity.x = _roll_direction.x * speed
	velocity.z = _roll_direction.z * speed
	if _roll_left <= 0.0:
		cover_state = CoverState.NONE


# --- Movement ---------------------------------------------------------------

func _move_free(delta: float, aiming: bool) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# Standing still with nothing to do, the view goes round him freely and
	# he stays as he is. Moving, aiming or firing turns him to it again.
	if input.length() < 0.1 and not aiming and not _aim_held() and _aim_pose_left <= 0.0 \
			and not dead:
		_free_look = true
	elif crouching and not aiming and not _aim_held() and _aim_pose_left <= 0.0 and not dead:
		# Sneaking he goes where he is sent, body and all, and the view stays
		# free: walking sideways under a chest held on the crosshair twisted
		# him a quarter turn at the waist.
		_free_look = true
		var way := _camera_relative(input)
		rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), minf(1.0, STEALTH_TURN * delta))
	elif _free_look:
		rotation.y = lerp_angle(rotation.y, _yaw, minf(1.0, FREE_LOOK_BACK * delta))
		if absf(wrapf(_yaw - rotation.y, -PI, PI)) < 0.03:
			_free_look = false
	if not _free_look:
		rotation.y = _yaw
	var speed := WALK_SPEED
	_sprinting = false
	var sideways := absf(input.x) > absf(input.y) * 1.5
	if aiming:
		speed = AIM_SIDE_SPEED if sideways else AIM_SPEED
		if input.y > 0.3:
			speed = AIM_BACK_SPEED
		if crouching:
			speed = minf(speed, CROUCH_AIM_SPEED)
	elif Input.is_action_pressed("sprint") and input.y < 0.0 \
			and not Input.is_action_pressed("shoot") and _aim_pose_left <= 0.0:
		# (There is no shooting at a sprint: the trigger drops him to a run
		# with the weapon at the hip, for as long as the hip pose is held.)
		# (Sprinting gets him up out of a crouch.)
		crouching = false
		speed = SPRINT_SPEED
		_sprinting = true
	elif crouching:
		speed = CROUCH_SPEED
	elif input.y > 0.3:
		# Backing up is slower than running.
		speed = BACK_SPEED
	elif sideways:
		speed = [SIDE_SPEED, STRAFE_RUN_CLIP_SPEED, 2.2, STRAFE_JOG_SPEED][strafe_style]
	_steer(_camera_relative(input) * speed, delta)


## Runs to a cover spot, optionally by way of `via` (used to get clear of a
## corner before turning round it).
func _run_to(goal: Dictionary, via := Vector3.INF) -> void:
	_move_goal = goal
	_move_via = via
	var distance := _flat(goal.position - global_position).length()
	_move_crouched = cover_state == CoverState.IN and distance < COVER_CROUCH_RUN_UNDER \
		and _has_clip("crouch_run")
	_entering = false
	cover_state = CoverState.MOVING
	_move_time_left = distance / COVER_CROUCH_RUN_SPEED + 3.0
	_detour_side = 0.0
	_detour_left = 0.0


func _move_to_cover(delta: float) -> void:
	var heading_to_goal := _move_via == Vector3.INF
	var offset: Vector3 = (_move_goal.position if heading_to_goal else _move_via) - global_position
	offset.y = 0.0
	var distance := offset.length()
	_move_time_left -= delta
	if not heading_to_goal and distance < 0.2:
		_move_via = Vector3.INF
		return
	if distance < 0.2:
		global_position = Vector3(_move_goal.position.x, global_position.y, _move_goal.position.z)
		velocity.x = 0.0
		velocity.z = 0.0
		cover_state = CoverState.IN
		_entering = false
		cover_normal = _move_goal.normal
		cover_low = _move_goal.low
		_leave_held = 0.0
		_corner_held = 0.0
		_lost_cover = 0.0
		# Keys still held from the run mean something else once in cover
		# (after a corner, "along" has become "away"): wait for a release.
		_input_locked = true
		return
	if _move_time_left <= 0.0:
		# Something is in the way: give up rather than run against it forever.
		cover_state = CoverState.NONE
		return
	var direction := offset / distance
	var run_speed := COVER_CROUCH_RUN_SPEED if _move_crouched else COVER_RUN_SPEED
	# Slow down just enough at the end not to overshoot the spot.
	var speed := minf(run_speed, distance / delta)
	# The last stretch: slow, turn the back to the cover and drop into it.
	_entering = heading_to_goal and distance < COVER_ENTER_DISTANCE
	if _entering:
		speed = minf(speed, lerpf(COVER_ENTER_SPEED, run_speed, distance / COVER_ENTER_DISTANCE))
	# Something in the way (often the cover just left): run along its side
	# until the way is clear, keeping to one side so as not to dither.
	_detour_left -= delta
	if is_on_wall() and get_wall_normal().dot(direction) < -0.3:
		var wall_normal := _flat(get_wall_normal())
		var along_wall := wall_normal.cross(Vector3.UP)
		if _detour_left <= 0.0:
			_detour_side = 1.0 if direction.dot(along_wall) >= 0.0 else -1.0
		_detour_left = 0.25
		direction = (along_wall * _detour_side - wall_normal * 0.3).normalized()
		speed = run_speed
		_entering = false
	if _entering:
		var back_to_cover: Vector3 = _move_goal.normal
		rotation.y = lerp_angle(rotation.y, atan2(-back_to_cover.x, -back_to_cover.z),
			minf(1.0, 10.0 * delta))
	else:
		_face(direction)
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed


func _move_in_cover(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if _input_locked:
		_input_locked = input.length() > 0.1
		input = Vector2.ZERO
	var wish := _camera_relative(input)
	var tangent := cover_normal.cross(Vector3.UP)
	var along := wish.dot(tangent)
	velocity.x = 0.0
	velocity.z = 0.0

	# Pushing away from the cover for a moment lets go of it.
	if wish.dot(cover_normal) > 0.7:
		_leave_held += delta
		if _leave_held >= LEAVE_HOLD:
			cover_state = CoverState.NONE
			return
	else:
		_leave_held = 0.0

	# Stay glued to the surface, and notice if the cover is gone.
	var here := _cover_at(global_position)
	if here.is_empty():
		_lost_cover += delta
		if _bridging != 0.0 and signf(along) == _bridging and absf(along) > 0.3 and _lost_cover < 0.6:
			# Crossing the gap to the cover that goes on beside this one.
			var on := tangent * _bridging * (COVER_CROUCH_SPEED if cover_low else COVER_SIDLE_SPEED)
			velocity.x = on.x
			velocity.z = on.z
			return
		if _lost_cover > 0.3:
			cover_state = CoverState.NONE
		return
	_lost_cover = 0.0
	_bridging = 0.0
	cover_normal = here.normal
	cover_low = here.low
	if not cover_low:
		# Low cover beside this, within his own width: he is down before his
		# shoulder is out past the end of the standing cover, and comes up
		# only when all of him is behind it.
		for reach: float in [-COVER_BODY, COVER_BODY]:
			var beside := _cover_at(global_position + tangent * reach)
			if not beside.is_empty() and beside.low:
				cover_low = true

	if absf(along) > 0.3:
		_sidle_direction = signf(along)
		var step := tangent * _sidle_direction
		var speed := COVER_CROUCH_SPEED if cover_low else COVER_SIDLE_SPEED
		if exposed:
			speed *= 0.5
		var next := global_position + step * speed * delta
		# The cover has to continue a little past the body, or part of it
		# would stick out at the end.
		var on := not _cover_at(next + step * 0.3).is_empty()
		if not on:
			# The end of this cover; but another may go on beside it, past
			# a small gap (a low crate next to a stack of them): he moves
			# on to that.
			for reach: float in [0.4, 0.5, 0.6, 0.7]:
				var beside := _cover_at(next + step * reach)
				if not beside.is_empty() and absf((beside.position - next).dot(cover_normal)) < COVER_STEP_MOST:
					on = true
					break
		if on:
			_bridging = _sidle_direction
			_corner_held = 0.0
			var ahead := _cover_at(next)
			var to := next if ahead.is_empty() else (ahead.position as Vector3)
			# Where the cover beside steps out towards him, he comes out
			# with it before his shoulder meets it (and stays out until
			# his other shoulder is past, where it steps back).
			for reach: float in [-COVER_BODY, COVER_BODY]:
				var beside := _cover_at(next + step * reach)
				if not beside.is_empty():
					var out: float = (beside.position - to).dot(cover_normal)
					if out > 0.0 and out < COVER_STEP_MOST:
						to += cover_normal * out
			var move := (to - global_position) / delta
			# (Along it at his pace; in and out no faster than a step.)
			var across := clampf(move.dot(cover_normal), -COVER_STEP_SPEED, COVER_STEP_SPEED)
			move = move - cover_normal * move.dot(cover_normal) + cover_normal * across
			velocity.x = move.x
			velocity.z = move.z
	else:
		_corner_held = 0.0

	# The blind-fire clips turn him towards the cover themselves; only aimed
	# fire turns the body to the target.
	if exposed:
		rotation.y = lerp_angle(rotation.y, _yaw, minf(1.0, 18.0 * delta))
	else:
		# Sit with the back against the cover. Sidling keeps that facing when
		# there are sidestep clips; without them, turn and walk along it.
		var facing := cover_normal
		if absf(along) > 0.3 and not _has_sidestep_clips():
			facing = tangent * _sidle_direction
		if _blind_over():
			# Firing over the top: he sits side-on, the shoulder of the
			# trigger hand to the cover, and lifts the weapon over it. (With
			# his back to it the arms would have to go behind his head.)
			var shoulder := -cover_normal * (-1.0 if _left_shoulder else 1.0)
			facing = (Vector3.UP.cross(shoulder) * cos(deg_to_rad(OVER_TURNED))
				- cover_normal * sin(deg_to_rad(OVER_TURNED))).normalized()
		rotation.y = lerp_angle(rotation.y, atan2(-facing.x, -facing.z), minf(1.0, 12.0 * delta))


func _steer(target: Vector3, delta: float) -> void:
	velocity.x = move_toward(velocity.x, target.x, ACCELERATION * delta)
	velocity.z = move_toward(velocity.z, target.z, ACCELERATION * delta)


func _face(direction: Vector3) -> void:
	rotation.y = atan2(-direction.x, -direction.z)


func _camera_relative(input: Vector2) -> Vector3:
	return Basis(Vector3.UP, _yaw) * Vector3(input.x, 0.0, input.y)


# --- Finding cover -----------------------------------------------------------

## The cover spot the crosshair points at, or {} if there is none.
func _find_cover_target() -> Dictionary:
	if cover_state == CoverState.MOVING:
		return {}
	# Only cover he is standing next to: what is right in front of the camera's
	# heading first, then whatever is closest.
	if cover_state != CoverState.NONE:
		return {}
	var found := {}
	var chest := global_position + Vector3.UP * LOW_PROBE
	var wall := _wall_ray(chest, chest + _flat(-camera.global_transform.basis.z) * COVER_REACH)
	if not wall.is_empty():
		found = _probe_cover(wall.position, wall.normal)
	if found.is_empty():
		found = _find_cover_nearby()
	if found.is_empty() or _flat_distance(found.position, global_position) > COVER_REACH + 0.5:
		return {}
	return found


## Cover within arm's reach in any direction, for taking cover without having
## to look at it. Prefers what is closest and in front of him.
func _find_cover_nearby() -> Dictionary:
	var chest := global_position + Vector3.UP * LOW_PROBE
	var ahead := -global_basis.z
	var best := {}
	var best_score := INF
	for i in 12:
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12.0)
		var wall := _wall_ray(chest, chest + way * COVER_NEARBY)
		if wall.is_empty():
			continue
		var spot := _probe_cover(wall.position, wall.normal)
		if spot.is_empty():
			continue
		var score := _flat_distance(spot.position, global_position) - 0.5 * way.dot(ahead)
		if score < best_score:
			best_score = score
			best = spot
	return best


## Checks a point on a wall: is there a free place to stand against it, and
## is the wall high enough? Returns {position, normal, low} or {}.
func _probe_cover(wall_point: Vector3, wall_normal: Vector3) -> Dictionary:
	var normal := _flat(wall_normal)
	if normal == Vector3.ZERO:
		return {}
	var space := get_world_3d().direct_space_state
	var stand := wall_point + normal * COVER_GAP
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		stand + Vector3.UP * 0.3, stand + Vector3.DOWN * 6.0, WORLD_MASK))
	if floor_hit.is_empty() or absf(floor_hit.position.y - global_position.y) > 1.0:
		return {}
	var spot := _cover_at(Vector3(stand.x, floor_hit.position.y, stand.z), normal)
	if spot.is_empty():
		return {}
	if not _spot_is_free(spot.position):
		return {}
	return spot


## Whether there is room to stand at `feet`.
func _spot_is_free(feet: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _free_spot_shape
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * 0.9)
	query.collision_mask = WORLD_MASK
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## The cover right next to `feet` (a point at ground level), looked for
## against `normal` (default: the current cover). Returns the exact spot to
## stand on, the surface normal there and whether the cover is low.
func _cover_at(feet: Vector3, normal := cover_normal) -> Dictionary:
	var low_from := feet + Vector3.UP * LOW_PROBE + normal * 0.1
	var low := _wall_ray(low_from, low_from - normal * (COVER_GAP + 0.7))
	if low.is_empty():
		return {}
	var surface := _flat(low.normal)
	if surface == Vector3.ZERO or surface.dot(normal) < 0.3:
		return {}
	var spot := Vector3(low.position.x, feet.y, low.position.z) + surface * COVER_GAP
	var high_from := spot + Vector3.UP * HIGH_PROBE
	var high := _wall_ray(high_from, high_from - surface * (COVER_GAP + 0.8))
	return {position = spot, normal = surface, low = high.is_empty()}


## At the end of a piece of cover: the spot just around the corner, if the
## side of the object can be used as cover too.
func _cover_around_corner(step: Vector3) -> Dictionary:
	var behind := global_position + Vector3.UP * LOW_PROBE \
		+ step * 1.0 - cover_normal * (COVER_GAP + 0.3)
	var wall := _wall_ray(behind, behind - step * 1.5)
	if wall.is_empty():
		return {}
	return _probe_cover(wall.position, wall.normal)


## A ray that only reports upright surfaces.
func _wall_ray(from: Vector3, to: Vector3) -> Dictionary:
	var hit := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK))
	if hit.is_empty() or absf(hit.normal.y) > 0.5:
		return {}
	return hit


func _flat(vector: Vector3) -> Vector3:
	vector.y = 0.0
	return vector.normalized()


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _set_cover_target(target: Dictionary) -> void:
	cover_target = target
	_marker.visible = not target.is_empty()
	if _marker.visible:
		_marker.global_position = target.position + Vector3.UP * 0.04
	_draw_path(target)


## Dashes on the ground from his feet to the cover he would run to.
func _draw_path(target: Dictionary) -> void:
	_path_mesh.clear_surfaces()
	if target.is_empty():
		return
	_path.global_transform = Transform3D.IDENTITY
	var from := global_position + Vector3.UP * 0.04
	var to: Vector3 = target.position + Vector3.UP * 0.04
	var length := from.distance_to(to)
	if length < 1.0:
		return
	var along := (to - from) / length
	if absf(along.y) > 0.9 or length < 1.6:
		return
	var across := along.cross(Vector3.UP).normalized() * 0.04
	_path_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := 0.6
	while at < length - 0.5:
		var a := from + along * at
		var b := from + along * minf(at + 0.35, length - 0.45)
		for corner: Vector3 in [a - across, a + across, b + across, a - across, b + across, b - across]:
			_path_mesh.surface_add_vertex(corner)
		at += 0.6
	_path_mesh.surface_end()


func _build_marker() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.3
	ring.outer_radius = 0.38
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.55, 0.1)
	material.no_depth_test = true
	ring.material = material
	_marker = MeshInstance3D.new()
	_marker.mesh = ring
	_marker.scale = Vector3(1.0, 0.15, 1.0)
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.top_level = true
	_marker.visible = false
	add_child(_marker)

	# A line along the ground from him to the marked cover.
	var line := StandardMaterial3D.new()
	line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line.albedo_color = Color(1.0, 0.55, 0.1, 0.55)
	line.cull_mode = BaseMaterial3D.CULL_DISABLED
	_path = MeshInstance3D.new()
	_path.mesh = _path_mesh
	_path.material_override = line
	_path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_path.top_level = true
	add_child(_path)


# --- Camera, pose and prompts -------------------------------------------------

func is_crouched() -> bool:
	if cover_state == CoverState.ROLLING:
		return true
	if cover_state == CoverState.NONE:
		return crouching
	if cover_state == CoverState.MOVING:
		return _move_crouched or (_entering and _move_goal.low)
	return cover_state == CoverState.IN and cover_low and not exposed


func _update_camera(blend: float) -> void:
	var height := CAMERA_HEIGHT_CROUCHED if is_crouched() else CAMERA_HEIGHT
	if _low_aiming():
		height = CAMERA_HEIGHT_LOW_AIM
	if _is_sprinting():
		height -= 0.1
	_camera_height = lerpf(_camera_height, height, blend)
	var distance := CAMERA_DISTANCE_COVER if cover_state == CoverState.IN else CAMERA_DISTANCE
	var side := CAMERA_SIDE
	var mirror := -1.0 if _left_shoulder else 1.0
	var pace := blend * 0.5
	var at_end := cover_state == CoverState.IN and _cover_view_side != 0.0
	if at_end:
		# Out past the end of the cover, so the view round it is clear.
		distance = CAMERA_DISTANCE_COVER_END
		side = CAMERA_SIDE_COVER_END
	if _aim_held() and not dead \
			and (cover_state == CoverState.NONE or cover_state == CoverState.IN):
		distance = CAMERA_DISTANCE_AIM
		side = CAMERA_SIDE_COVER_END_AIM if at_end else CAMERA_SIDE_AIM
		pace = minf(1.0, blend * 1.4)
	elif _is_sprinting():
		distance = CAMERA_DISTANCE_SPRINT
	spring_arm.spring_length = lerpf(spring_arm.spring_length, distance, pace)
	spring_arm.position.x = lerpf(spring_arm.position.x, side * mirror, pace)
	_place_camera()


## Where he and his weapon take the view to point. With the view free it may
## be anywhere round him: they follow it only `most` radians to either side
## (his head turns to look, the weapon stays ahead), and not at all once it
## is behind him.
func _view_ahead(most: float) -> Vector3:
	var ahead := -camera.global_basis.z
	if not _free_look or cover_state != CoverState.NONE:
		return ahead
	if most <= 0.0:
		# The weapon: level ahead of him, whatever the view looks down on.
		return (-global_basis.z + Vector3.DOWN * 0.08).normalized()
	var off := wrapf(_yaw - rotation.y, -PI, PI)
	var kept := clampf(off, -most, most) * (1.0 - smoothstep(1.9, 2.8, absf(off)))
	return ahead.rotated(Vector3.UP, kept - off)


func _is_sprinting() -> bool:
	return cover_state == CoverState.NONE and _sprinting \
		and Vector2(velocity.x, velocity.z).length() > WALK_SPEED + 0.5


func _place_camera() -> void:
	# The view rises only a little with a vault.
	cam_pivot.global_position = global_position \
		+ Vector3.UP * (_camera_height - _vault_lift * 0.7)
	if exposed and not cover_low:
		# Leaning out round a corner: the view goes out with his head, or the
		# head would sit in the middle of it.
		var head := visual.global_transform * Vector3(0.0, 1.5, 0.0) - global_position
		cam_pivot.global_position += Vector3(head.x, 0.0, head.z)
	var recoil: float = WEAPONS[weapon_index].recoil
	var blast := _blast_shake * _blast_shake
	cam_pivot.rotation = Vector3(
		_pitch + _recoil.x + _kick() * RECOIL_PUNCH * recoil + _vault_tip
			+ blast * randf_range(-0.03, 0.03),
		_yaw + _recoil.y + blast * randf_range(-0.03, 0.03),
		_shake * _kick() * RECOIL_ROLL * recoil + blast * randf_range(-0.02, 0.02))


## 1 at the instant of a shot, back to 0 just before the next one is due.
func _kick() -> float:
	var left := 1.0 - _since_shot / (minf(fire_interval, KICK_TIME) * 0.9)
	return left * left if left > 0.0 else 0.0


func _update_recoil(delta: float) -> void:
	_since_shot += delta
	_blast_shake = maxf(0.0, _blast_shake - delta * 1.6)
	if _since_shot > minf(fire_interval, KICK_TIME) * 2.0:
		_recoil_goal = _recoil_goal.lerp(Vector2.ZERO, minf(1.0, RECOIL_RECOVERY * delta))
	# Each climb is taken within the gap between two shots.
	_recoil = _recoil.lerp(_recoil_goal, minf(1.0, 5.0 / minf(fire_interval, KICK_TIME) * delta))
	# Moving keeps the scatter open; standing still lets it close.
	var least := BLOOM_MOVING * clampf(Vector2(velocity.x, velocity.z).length() / WALK_SPEED, 0.0, 1.0)
	if _bloom < least:
		_bloom = move_toward(_bloom, least, 4.0 * delta)
	elif _since_shot > minf(fire_interval, KICK_TIME) * 1.5:
		_bloom = move_toward(_bloom, least, BLOOM_RECOVERY * delta)


## Half the angle of the cone the next shot will land in.
func spread() -> float:
	var wide: float = WEAPONS[weapon_index].spread
	if _aim_held() and not dead:
		return (SPREAD_AIM + BLOOM_AIM * _bloom) * wide
	return (SPREAD_HIP + BLOOM_HIP * _bloom) * wide


## Aiming over low cover from the knee (needs the clip for it).
func _low_aiming() -> bool:
	return cover_state == CoverState.IN and exposed and cover_low and _has_clip("cover_low_aim")


func is_reloading() -> bool:
	return _reload_left > 0.0


## Behind high cover the player can only shoot past its end: lean the body
## and gun out sideways when an end is close.
func _update_lean(delta: float) -> void:
	var lean := Vector3.ZERO
	var roll := 0.0
	if exposed and not cover_low:
		# A short step towards the end, and the rest from the hips: head,
		# shoulders and rifle lean out while the feet stay behind the cover.
		var out := cover_normal.cross(Vector3.UP) * _open_side()
		lean = out * AIM_LEAN_STEP
		roll = -AIM_LEAN_ROLL * signf(out.dot(global_basis.x)) if out != Vector3.ZERO else 0.0
	elif _blind_firing() and _blind_side != 0.0:
		# Just far enough that the rifle (held BLIND_GRIP_OUT to his side in
		# the clips) pokes past the end. The body stays behind the cover:
		# measure how far it reaches towards the end and back off by that.
		var out := cover_normal.cross(Vector3.UP) * _blind_side
		var slide := clampf(_blind_end + 0.05 - BLIND_GRIP_OUT, -0.3, 0.4)
		var now := (global_basis * _lean_offset).dot(out)
		var body := _body_reach(out)
		slide = minf(slide, now + (_blind_end - BLIND_BODY_MARGIN - body))
		lean = out * clampf(slide, -0.8, 0.4)
	# Waiting behind cover he sits right up against it: the body's place is
	# its collision shape's, 40 cm wide, which left a hand's breadth and more
	# of air between his back and the wall.
	if cover_state == CoverState.IN and not exposed and not dead:
		# (A little less while he moves along it: his feet swing wider.)
		var moving := clampf(Vector2(velocity.x, velocity.z).length() / 0.5, 0.0, 1.0)
		var still := 1.0 - 0.25 * moving
		lean -= cover_normal * (COVER_SNUG_LOW if cover_low else COVER_SNUG_HIGH) * still
	_lean_offset = _lean_offset.lerp(global_basis.inverse() * lean, minf(1.0, 12.0 * delta))
	visual.position = _lean_offset + Vector3(0.0, 0.0,
		RECOIL_BODY * _kick() * minf(2.0, WEAPONS[weapon_index].recoil) * float(WEAPONS[weapon_index].kick))
	var hunch := 0.0
	if is_reloading():
		# The knees give and he hunches over the weapon while his hands work.
		var busy := sin(PI * clampf(1.0 - _reload_left / reload_time, 0.0, 1.0))
		if not _has_clip(reload_clip):
			hunch = -RELOAD_HUNCH * busy
	# Lean into sideways movement (pivoting at the feet).
	if cover_state == CoverState.NONE and is_on_floor():
		var sideways := (global_basis.inverse() * velocity).x
		var most := STRAFE_LEAN_AIMING if _aim_held() else STRAFE_LEAN
		roll = -deg_to_rad(most) * clampf(sideways / STRAFE_SPEED, -1.0, 1.0)
		if _is_sprinting():
			# Sprinting off to one side he banks into it like a runner in a bend.
			roll = -deg_to_rad(SPRINT_SIDE_LEAN) * clampf(sideways / (SPRINT_SPEED * 0.7), -1.0, 1.0)
	# Sprinting off to one side he turns and runs that way, looking where
	# the view does: running straight on with the ground going past
	# sideways under him, his feet skated.
	var turn := 0.0
	if _is_sprinting() and not dead:
		var going := global_basis.inverse() * velocity
		turn = clampf(atan2(-going.x, -going.z), -SPRINT_TURN_MOST, SPRINT_TURN_MOST)
		roll *= 0.3
	_sprint_turn = lerp_angle(_sprint_turn, turn, minf(1.0, 8.0 * delta))
	visual.rotation.y = _sprint_turn
	visual.rotation.z = lerpf(visual.rotation.z, roll, minf(1.0, 8.0 * delta))
	var pitch := -deg_to_rad(SPRINT_LEAN) if _is_sprinting() else hunch
	_body_pitch = lerpf(_body_pitch, pitch, minf(1.0, 6.0 * delta))
	visual.rotation.x = _body_pitch
	# Behind standing cover his back is flat against it, also while he
	# sidesteps along it (the sidestep clips stoop forward off the wall).
	_steady.upright = 1.0 if cover_state == CoverState.IN and not cover_low and not exposed \
		and not dead and not _blind_firing() else 0.0
	if _clip in ["glock_run", "unarmed_run"] and not dead:
		# (And the run with the pistol or empty hands, which leans as far.)
		_steady.upright = RUN_UPRIGHT
	if _is_sprinting() and not dead and not WEAPONS[weapon_index].has("rocket"):
		# The sprint clips have him bent 36-39 degrees forward at the waist.
		# (Not under the launcher: stood up, the hand on its grip was 18 cm
		# behind his back.)
		# (The pistol's and the empty hands' sprint clips have most of it
		# taken out already: 28-32 degrees in the game.)
		_steady.upright = SPRINT_UPRIGHT_OWN if _clip.begins_with("glock_") or _clip.begins_with("unarmed_") \
			else SPRINT_UPRIGHT
	# The stock is in his shoulder: the kick drives that shoulder back.
	_steady.shove = RECOIL_SHOULDER * _kick() * minf(2.0, WEAPONS[weapon_index].recoil) \
		* float(WEAPONS[weapon_index].kick) * _aim_weight \
		* (1.0 if WEAPONS[weapon_index].has("butt") and not dead else 0.0)
	_steady.shove_side = -1.0 if _left_shoulder else 1.0


## How far the body (not the arms) reaches along `way` from where he stands,
## as the skeleton is posed right now (m).
func _body_reach(way: Vector3) -> float:
	var skeleton: Skeleton3D = character.skeleton
	var most := -INF
	for bone in _body_bones:
		var at := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
		most = maxf(most, (at - global_position).dot(way))
	# The joints are inside the body: allow for the flesh round them.
	return most + 0.1


## Works out which side of the screen the open end of the cover is on, if he
## is at one. The camera moves out to that side and the rifle goes to that
## shoulder.
func _update_cover_side() -> void:
	if cover_state != CoverState.IN:
		_cover_view_side = 0.0
		return
	var tangent := cover_normal.cross(Vector3.UP)
	var open := 0.0
	var ends := 0
	for side: float in [1.0, -1.0]:
		var past := _cover_at(global_position + tangent * side * CORNER_STANCE_REACH)
		if past.is_empty() or (past.low and not cover_low):
			open = side
			ends += 1
	if ends == 0:
		_cover_view_side = 0.0
		return
	var right := camera.global_basis.x
	if ends == 2:
		# A narrow piece of cover: the side he is looking past.
		var look := (-camera.global_basis.z).dot(tangent)
		if absf(look) < 0.2:
			return
		open = signf(look)
	var across := (tangent * open).dot(right)
	# Looking along the cover the end is neither left nor right: keep the last.
	if absf(across) > 0.25:
		_cover_view_side = signf(across)


## Which way along high cover its end is within reach: 1 or -1 along the
## tangent, or 0 if the cover carries on both ways. Prefers the side the
## camera is looking past.
func _open_side() -> float:
	var tangent := cover_normal.cross(Vector3.UP)
	var look_side := signf((-camera.global_transform.basis.z).dot(tangent))
	for side: float in [look_side, -look_side]:
		if side == 0.0:
			continue
		var beside := _cover_at(global_position + tangent * side * LEAN_DISTANCE)
		if beside.is_empty() or beside.low:
			return side
	return 0.0


## Which way a blind shot goes round the cover: 1 or -1 along the tangent, or
## 0 for over the top. At the end of low cover he shoots round the end.
func _blind_fire_side() -> float:
	if not cover_low:
		return _open_side()
	var tangent := cover_normal.cross(Vector3.UP)
	var look_side := signf((-camera.global_transform.basis.z).dot(tangent))
	for side: float in [look_side, -look_side]:
		if side == 0.0 or not _cover_at(global_position + tangent * side * LEAN_DISTANCE).is_empty():
			continue
		# A real end, not a gap between two crates: the way past it is clear.
		var beside := global_position + Vector3.UP * BLIND_LOW_SIDE_HEIGHT \
			+ tangent * side * BLIND_SIDE_REACH
		if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
				beside, beside - cover_normal * 2.5, WORLD_MASK)).is_empty():
			return side
	return 0.0


## How far along the cover, towards `side`, the cover he is behind ends.
func _end_distance(side: float) -> float:
	if side == 0.0:
		return 0.75
	var tangent := cover_normal.cross(Vector3.UP)
	var along := 0.1
	while along < 1.0:
		var beside := _cover_at(global_position + tangent * side * along)
		if beside.is_empty() or (beside.low and not cover_low):
			break
		along += 0.05
	return along


## True while holding the blind-fire pose in cover. Behind high cover that
## needs an end of the cover within reach.
func _blind_firing() -> bool:
	return cover_state == CoverState.IN and _blind_left > 0.0 \
		and (cover_low or _blind_side != 0.0)


## Reloading the launcher: the tube is a metre long and the clip's hand is in
## front of his belly, so it is held out beside him or it would go through.
func _tube_aside() -> bool:
	return is_reloading() and WEAPONS[weapon_index].has("rocket") and not dead


## Waiting or moving behind cover: the weapon is held in both hands in front
## of him, muzzle down.
func _cover_carry() -> bool:
	return cover_state == CoverState.IN and not exposed and not dead \
		and not _blind_firing() and not _low_aiming() and not is_reloading() \
		and _swap_left <= 0.0 and WEAPONS[weapon_index].has("butt")


## The launcher behind standing cover: carried in both hands across his
## front, level, along the cover.
func _tube_carry() -> bool:
	return cover_state == CoverState.IN and not exposed and not dead and not cover_low \
		and not is_reloading() and _swap_left <= 0.0 and WEAPONS[weapon_index].has("rocket")


## The launcher at rest: on his shoulder, muzzle up, the trigger hand on its
## grip and the other arm hanging.
func _tube_rest() -> bool:
	return cover_state == CoverState.NONE and not dead and not is_reloading() \
		and _swap_left <= 0.0 and WEAPONS[weapon_index].has("rocket") \
		and not _aim_held() and _aim_pose_left <= 0.0


## The launcher aimed: on his shoulder and level, both hands on its grips.
func _tube_shouldered() -> bool:
	return WEAPONS[weapon_index].has("rocket") and not dead and not is_reloading() \
		and _swap_left <= 0.0 and not _tube_rest() \
		and (cover_state == CoverState.NONE or (cover_state == CoverState.IN and exposed))


## Blind fire over the top of low cover (not round an end of it).
func _blind_over() -> bool:
	return _blind_firing() and cover_low and _blind_side == 0.0 \
		and WEAPONS[weapon_index].has("butt")


func _update_animation() -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	var moving := speed > 0.3
	var squash := 1.0
	var shouldered := false
	var steady := false
	var stride := 0.0
	if cover_state == CoverState.VAULTING:
		if _has_clip("vault"):
			# One pass of the clip takes exactly as long as the vault.
			_play("vault", character.anim.get_animation("vault").length / _vault.duration)
		else:
			_play("jump" if _has_clip("jump") else "rifle_run")
	elif cover_state == CoverState.ROLLING:
		if _has_clip("roll"):
			_play("roll", character.anim.get_animation("roll").length / ROLL_TIME)
		else:
			_play("crouch_walk", 2.0)
			squash = CROUCH_WALK_SQUASH
	elif cover_state == CoverState.MOVING and _entering:
		# Dropping into the cover pose while he turns his back to it.
		var kind: String = "low" if _move_goal.low else "high"
		if _has_clip("cover_enter_" + kind):
			_play("cover_enter_" + kind)
		elif _has_clip("cover_%s_idle" % kind):
			_play("cover_%s_idle" % kind)
	elif cover_state == CoverState.MOVING and _move_crouched:
		_play("crouch_run", clampf(speed / CROUCH_RUN_CLIP_SPEED, 0.6, 1.8))
	elif _blind_firing():
		# Left or right as the character sees it.
		var corner := cover_normal.cross(Vector3.UP) * _blind_side
		var side := "right" if corner.dot(global_basis.x) > 0.0 else "left"
		if not cover_low:
			_play("blind_fire_high_" + side)
		elif _blind_side != 0.0 and _has_clip("blind_fire_low_" + side):
			# Crouched at the end of low cover: round the end, not over it.
			_play("blind_fire_low_" + side)
		else:
			# Kneeling side-on to the cover; the trigger arm lifts the weapon
			# over it (see _held_weapon), the other hand rests on the knee.
			_play("cover_low_blind" if _blind_over() and _has_clip("cover_low_blind") else "cover_low_idle")
	elif cover_state == CoverState.IN and not exposed:
		squash = _play_cover_clip(speed)
	else:
		# Legs follow the movement; the aim goes on top of them (below).
		# The kneeling aim has its own arms; the standing aim pose would hold
		# the rifle too low on him.
		# Out of cover the weapon always points where the camera looks: in the
		# shoulder with the eye behind the sights while aiming, held at the
		# hip otherwise (see _held_weapon). Only a sprint drops it.
		shouldered = not dead and not is_reloading() and not _low_aiming() \
			and not _is_sprinting() \
			and (_aim_held() or (WEAPONS[weapon_index].has("rocket") and not _tube_rest()))
		steady = not dead and not _low_aiming() and not _is_sprinting()
		var sideways := global_basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
		if _low_aiming():
			# Kneeling behind low cover: only head and rifle come over the top.
			_play("cover_low_aim")
		elif crouching and _has_clip("crouch_walk"):
			# The stealth crouch: one stooped walk serves every direction.
			# The legs go the way he moves (backwards, the clip runs in
			# reverse); chest, head and weapon stay on the crosshair.
			# (`stealth_idle` and `stealth_walk` are the same height; the
			# older crouch clips stand in until they exist.)
			var walk := "stealth_walk" if _has_clip("stealth_walk") else "crouch_walk"
			if not moving:
				_play("stealth_idle" if _has_clip("stealth_idle") else "crouch_idle", 1.0)
			else:
				var heading := atan2(sideways.x, -sideways.z)
				var rate := clampf(speed / (STEALTH_CLIP_SPEED if walk == "stealth_walk"
					else CROUCH_CLIP_SPEED), 0.5, 1.8)
				if absf(heading) > deg_to_rad(110.0):
					stride = -wrapf(heading - PI, -PI, PI)
					_play(walk, -rate)
				else:
					stride = -clampf(heading, -deg_to_rad(LEGS_TURN_MOST), deg_to_rad(LEGS_TURN_MOST))
					_play(walk, rate)
		elif not moving:
			_play("rifle_idle")
		elif _is_sprinting() and _has_clip("rifle_sprint"):
			_play("rifle_sprint", clampf(speed / SPRINT_CLIP_SPEED, 0.6, 1.8))
		else:
			# Which way he is going, as he sees it: 0 ahead, a quarter turn
			# to the right is +90°.
			var heading := atan2(sideways.x, -sideways.z)
			var run := speed >= RUN_FROM
			_gait = _gait_for(heading, run)
			match _gait:
				"ahead":
					# Sideways the legs do not turn all the way: the chest
					# has to be able to come round to the crosshair.
					stride = -clampf(heading, -deg_to_rad(LEGS_TURN_MOST), deg_to_rad(LEGS_TURN_MOST))
					_play("rifle_run" if run else "rifle_walk",
						clampf(speed / (RUN_CLIP_SPEED if run else WALK_CLIP_SPEED), 0.5, 1.8))
				"back":
					stride = -wrapf(heading - PI, -PI, PI)
					# (Slower than a forward run, so it starts at a lower speed.)
					run = speed >= RUN_BACK_FROM
					var clip := "rifle_run_back" if run else "rifle_walk_back"
					# Their arms are no weapon hold: only where the arms are
					# placed by the body (not the RPG).
					if _has_clip(clip) and WEAPONS[weapon_index].has("butt"):
						_play(clip, clampf(speed / (RUN_BACK_CLIP_SPEED if run
							else WALK_BACK_CLIP_SPEED), 0.5, 1.8))
					else:
						# No backpedal clip: the forward one played backwards.
						_play("rifle_run" if run else "rifle_walk",
							-clampf(speed / (RUN_CLIP_SPEED if run else WALK_CLIP_SPEED), 0.5, 1.8))
				_:
					var right := _gait == "right"
					var side := "right" if right else "left"
					run = run and _has_clip("strafe_run_" + side)
					var clip_heading := deg_to_rad(STRAFE_RUN_HEADING if run else STRAFE_HEADING)
					var jog := strafe_style == 3 and speed > AIM_SPEED + 0.3 \
						and _has_clip("strafe_jog_" + side)
					if jog:
						clip_heading = deg_to_rad(STRAFE_JOG_HEADING)
					stride = -(heading - (clip_heading if right else -clip_heading))
					if jog:
						_play("strafe_jog_" + side, clampf(speed / STRAFE_JOG_CLIP_SPEED, 0.5, 1.8))
					elif run:
						_play("strafe_run_" + side, clampf(speed / STRAFE_RUN_CLIP_SPEED, 0.5, 2.0))
					else:
						_play("strafe_" + side, clampf(speed / STRAFE_CLIP_SPEED, 0.5, 2.0))
	_stride = lerp_angle(_stride, stride, minf(1.0, 10.0 * get_process_delta_time()))
	_steady.stride_turn = _stride
	character.scale.y = lerpf(character.scale.y, squash, 0.25)
	_aim_weight = move_toward(_aim_weight, 1.0 if shouldered else 0.0, 8.0 * get_process_delta_time())
	# At the hip too the trunk is the steady one of the aim pose, not the run
	# clip's swinging shoulders (the arms are placed by the body either way).
	_torso_still = move_toward(_torso_still, HIP_TORSO_STILL if steady and not is_reloading()
		and _swap_left <= 0.0 and (WEAPONS[weapon_index].has("butt") or _pistol_up()) else 0.0,
		6.0 * get_process_delta_time())
	_tree.set("parameters/upper/blend_amount", maxf(_aim_weight, _torso_still))
	_steady.amount = 1.0 if steady else 0.0
	if (WEAPONS[weapon_index].has("pistol") or WEAPONS[weapon_index].has("none")) and not _pistol_up() \
			and cover_state == CoverState.NONE \
			and (_clip.begins_with("glock_") or _clip.begins_with("unarmed_")) \
			and not _clip.contains("strafe"):
		# The pistol hanging in his hand: nothing to hold on a target, the
		# shoulders and arms go with the run. (Only in the clips made for
		# it: the strafes turn the legs under a chest that must be held, or
		# he wobbles: shoulders tilting 10 degrees, the head 11 cm side to side.)
		_steady.amount = 0.0
	_steady.stoop = 0.0
	if crouching and cover_state == CoverState.NONE and not dead:
		_steady.stoop = lerpf(STEALTH_STOOP, STEALTH_STOOP_AIMING, _aim_weight)
	_steady.head_only = 0.8 if _is_sprinting() and not dead else 0.0
	_steady.most_look = _steady.MOST_LOOK
	_steady.level = SPRINT_LEVEL if _is_sprinting() and not dead else 0.0
	# (The run clip has the same wide legs as the sprint built on it.)
	_steady.legs_in = SPRINT_LEGS_IN if not dead and cover_state == CoverState.NONE \
		and (_is_sprinting() or _clip.ends_with("rifle_run") or _clip.ends_with("_run")) else 0.0
	_steady.facing = character.skeleton.global_basis.orthonormalized().inverse() * -global_basis.z
	# Side-on to the target when aiming, the supporting shoulder ahead.
	# (At the hip too, and more: the supporting shoulder comes forward, or
	# that hand does not reach the handguard.)
	# (Reloading he turns side-on as before: the clips need the room.)
	# (Eased: the chest would snap round the instant a reload ends.)
	_blade_relaxed = move_toward(_blade_relaxed,
		_sprint_carry if _carry_kind == 3 and not is_reloading() else 0.0, 3.0 * get_process_delta_time())
	var relaxed := _blade_relaxed
	_steady.blade = -lerpf(lerpf(HIP_BLADE, READY_BLADE, relaxed) if WEAPONS[weapon_index].has("butt") else 0.0,
			AIM_BLADE, _aim_weight) \
		* (-1.0 if _left_shoulder else 1.0)
	_steady.look = character.skeleton.global_basis.orthonormalized().inverse() * _view_ahead(FREE_LOOK_HEAD)
	_steady.head_up = (1.0 - _aim_weight) * (_torso_still / HIP_TORSO_STILL)
	if WEAPONS[weapon_index].has("pistol"):
		# Behind a pistol the head stays up (the aim pose is the rifle's,
		# with the cheek down on a stock that is not there).
		_steady.head_up = _aim_weight
	if (WEAPONS[weapon_index].has("pistol") or WEAPONS[weapon_index].has("none")) \
			and cover_state == CoverState.NONE and not dead and not is_reloading():
		# With a pistol or empty hands he looks straight where the view
		# does, standing, firing from the chest and running: the clips have
		# him looking down at his hands, and the run turns the head with
		# the shoulders.
		_steady.head_only = 1.0
	# Back against cover, standing or kneeling, he looks the way he last
	# moved along it.
	if cover_state == CoverState.IN and not exposed and not dead and not is_reloading():
		var tangent := cover_normal.cross(Vector3.UP)
		var along := Vector3(velocity.x, 0.0, velocity.z).dot(tangent)
		if absf(along) > 0.3:
			_cover_look_goal = signf(along)
		_cover_look = move_toward(_cover_look, _cover_look_goal, 5.0 * get_process_delta_time())
		if _cover_look_goal != 0.0:
			var turned := _cover_look * deg_to_rad(COVER_LOOK)
			_steady.look = character.skeleton.global_basis.orthonormalized().inverse() \
				* (cover_normal * cos(turned) + tangent * sin(turned))
			_steady.head_only = 1.0
			_steady.most_look = PI
	elif cover_state != CoverState.IN:
		_cover_look_goal = 0.0
		_cover_look = 0.0
	_holding = ((steady or _low_aiming() or _is_sprinting()) and not is_reloading() and _swap_left <= 0.0 \
		and WEAPONS[weapon_index].has("butt")) or _pistol_up() or _blind_over() or _tube_aside() or _cover_carry() or _tube_carry() or _tube_rest() \
		or _tube_shouldered()


## The pistol is up in front of him (at the hip after a shot, or on the
## sights), not hanging in his hand at his side.
func _pistol_up() -> bool:
	if not WEAPONS[weapon_index].has("pistol") or dead or is_reloading() or _swap_left > 0.0 \
			or _is_sprinting():
		return false
	if cover_state == CoverState.IN:
		return exposed
	# Standing or walking it is in both hands, lowered; at a run it hangs
	# in the one and the arms pump.
	return cover_state == CoverState.NONE and (_aim_held() or _aim_pose_left > 0.0
		or Vector2(velocity.x, velocity.z).length() < RUN_FROM)


## The game has the mouse (he can look and fire). An automated run never
## takes it (tools/quiet sets MILORG_QUIET) and counts as having it.
func _has_pointer() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or OS.has_environment("MILORG_QUIET")


## Which set of leg clips serves a direction of travel: "ahead" and "back"
## reach 55° to either side (the hips turn the legs that far), the strafe
## clips take the rest. Leaving a set takes 10° more than entering it, so a
## direction on the border does not flicker between two.
##
## At a run there are no strafe clips worth the name (theirs slide): he runs
## the way he is going, up to straight sideways, with the chest, head and
## weapon turned back to the target.
func _gait_for(heading: float, run: bool) -> String:
	var off := absf(rad_to_deg(heading))
	var keep := 10.0
	if run and strafe_style == 0:
		if off <= RUN_TURN_MOST or (_gait == "ahead" and off <= RUN_TURN_MOST + keep):
			return "ahead"
		return "back"
	match _gait:
		"ahead":
			if off <= 55.0 + keep:
				return "ahead"
		"back":
			if off >= 125.0 - keep:
				return "back"
		"left", "right":
			if off > 55.0 - keep and off < 125.0 + keep and (heading > 0.0) == (_gait == "right"):
				return _gait
	if off <= 55.0:
		return "ahead"
	if off >= 125.0:
		return "back"
	return "right" if heading > 0.0 else "left"


## Moves the rifle and the camera to the other shoulder.
func set_left_shoulder(left: bool) -> void:
	if left == _left_shoulder:
		return
	_left_shoulder = left
	_mirror.mirrored = left
	_left_ik.set_side(left)
	# The grip hand and the supporting hand change places.
	var grip := _right_hand_bone
	_right_hand_bone = _left_hand_bone
	_left_hand_bone = grip
	var gun: Node3D = muzzle.get_parent()
	gun.position.x = -absf(gun.position.x) if left else absf(gun.position.x)


func _has_clip(clip: String) -> bool:
	return character.anim.has_animation(clip)


## Switches the full-body clip (with a short blend); `rate` below zero plays
## it backwards.
func _play(clip: String, rate := 1.0) -> void:
	if _left_shoulder:
		# Mirrored: his left is the clip's right.
		var other := clip
		if clip.ends_with("_left"):
			other = clip.trim_suffix("_left") + "_right"
		elif clip.ends_with("_right"):
			other = clip.trim_suffix("_right") + "_left"
		if _has_clip(other):
			clip = other
	if weapon_index != 0 and clip.begins_with("rifle_"):
		# The other weapons have their own carrying clips.
		var own: String = WEAPONS[weapon_index].prefix + clip.trim_prefix("rifle")
		if _has_clip(own):
			clip = own
	if WEAPONS[weapon_index].has("pistol") or WEAPONS[weapon_index].has("none"):
		# The pistol has its own clips behind cover too; empty hands have
		# theirs, or the pistol's where there is none yet.
		for prefix: String in [WEAPONS[weapon_index].prefix, "glock"]:
			var own := ""
			if clip.begins_with("cover_"):
				own = prefix + "_" + clip
			elif clip.begins_with("rifle_"):
				own = prefix + clip.trim_prefix("rifle")
			if own != "" and _has_clip(own):
				clip = own
				break
		# Sideways with nothing held up in front of him, the arms are down
		# (the strafes' own have them on a rifle).
		if clip.begins_with("strafe_") and _has_clip("unarmed_" + clip) and not _pistol_up():
			clip = "unarmed_" + clip
	if clip != _clip:
		# Between standing and kneeling cover he sinks or rises over a
		# longer blend than the snap between other clips.
		var was := _clip.trim_prefix("glock_")
		var now := clip.trim_prefix("glock_")
		var levels := was.begins_with("cover_") and now.begins_with("cover_") \
			and was.begins_with("cover_low") != now.begins_with("cover_low")
		if _clips_node != null:
			_clips_node.xfade_time = COVER_LEVEL_BLEND if levels else 0.2
		_clip = clip
		_tree.set("parameters/clips/transition_request", clip)
	_tree.set("parameters/speed/scale", rate)


## Builds the animation tree that drives the character: one full-body clip
## at a time, with `rifle_aim_square` blended over the upper body only, so
## he can keep the rifle shouldered while his legs walk or run.
func _build_animation_tree() -> void:
	var anim: AnimationPlayer = character.anim
	var blend_tree := AnimationNodeBlendTree.new()

	var clips := AnimationNodeTransition.new()
	clips.xfade_time = 0.2
	_clips_node = clips
	var names := anim.get_animation_list()
	clips.input_count = names.size()
	blend_tree.add_node("clips", clips)
	for i in names.size():
		clips.set_input_name(i, names[i])
		var clip := AnimationNodeAnimation.new()
		clip.animation = names[i]
		blend_tree.add_node("clip_" + names[i], clip)
		blend_tree.connect_node("clips", i, "clip_" + names[i])

	blend_tree.add_node("speed", AnimationNodeTimeScale.new())
	blend_tree.connect_node("speed", 0, "clips")

	var aim := AnimationNodeAnimation.new()
	aim.animation = AIM_CLIP
	blend_tree.add_node("aim", aim)
	_aim_node = aim

	var upper := AnimationNodeBlend2.new()
	upper.filter_enabled = true
	var aim_clip := anim.get_animation(AIM_CLIP)
	for track in aim_clip.get_track_count():
		var path := aim_clip.track_get_path(track)
		var bone := path.get_concatenated_subnames().trim_prefix("mixamorig_")
		# The fingers (LeftHandIndex1 …) go with their hand.
		if bone in UPPER_BODY_BONES or bone.begins_with("LeftHand") \
				or bone.begins_with("RightHand"):
			upper.set_filter_path(path, true)
	blend_tree.add_node("upper", upper)
	blend_tree.connect_node("upper", 0, "speed")
	blend_tree.connect_node("upper", 1, "aim")
	var top := "upper"
	if anim.has_animation(reload_clip):
		# The reload plays once over the same bones, at the reload's own pace.
		var reload_anim := AnimationNodeAnimation.new()
		reload_anim.animation = reload_clip
		blend_tree.add_node("reload_clip", reload_anim)
		_reload_node = reload_anim
		var reload_speed := AnimationNodeTimeScale.new()
		blend_tree.add_node("reload_speed", reload_speed)
		blend_tree.connect_node("reload_speed", 0, "reload_clip")
		var reload := AnimationNodeOneShot.new()
		reload.fadein_time = 0.12
		reload.fadeout_time = 0.15
		reload.filter_enabled = true
		for track in aim_clip.get_track_count():
			var path := aim_clip.track_get_path(track)
			if upper.is_path_filtered(path):
				reload.set_filter_path(path, true)
		blend_tree.add_node("reload", reload)
		blend_tree.connect_node("reload", 0, "upper")
		blend_tree.connect_node("reload", 1, "reload_speed")
		top = "reload"
	if anim.has_animation("hit_react"):
		var flinch_clip := AnimationNodeAnimation.new()
		flinch_clip.animation = "hit_react"
		blend_tree.add_node("flinch_clip", flinch_clip)
		var flinch := AnimationNodeOneShot.new()
		flinch.fadein_time = 0.03
		flinch.fadeout_time = 0.2
		flinch.filter_enabled = true
		for track in aim_clip.get_track_count():
			var path := aim_clip.track_get_path(track)
			if upper.is_path_filtered(path):
				flinch.set_filter_path(path, true)
		blend_tree.add_node("flinch", flinch)
		blend_tree.connect_node("flinch", 0, top)
		blend_tree.connect_node("flinch", 1, "flinch_clip")
		top = "flinch"
	if anim.has_animation("rifle_fire"):
		# Each shot rocks the shoulders.
		_fire_node = AnimationNodeAnimation.new()
		_fire_node.animation = "rifle_fire"
		blend_tree.add_node("fire_clip", _fire_node)
		var kick := AnimationNodeOneShot.new()
		kick.fadein_time = 0.0
		kick.fadeout_time = 0.09
		kick.filter_enabled = true
		for track in aim_clip.get_track_count():
			var path := aim_clip.track_get_path(track)
			if upper.is_path_filtered(path):
				kick.set_filter_path(path, true)
		blend_tree.add_node("fire", kick)
		blend_tree.connect_node("fire", 0, top)
		blend_tree.connect_node("fire", 1, "fire_clip")
		top = "fire"
	if anim.has_animation(SWAP_CLIP):
		var swap_clip := AnimationNodeAnimation.new()
		swap_clip.animation = SWAP_CLIP
		_swap_clip_node = swap_clip
		blend_tree.add_node("swap_clip", swap_clip)
		var swap := AnimationNodeOneShot.new()
		swap.fadein_time = 0.08
		swap.fadeout_time = 0.12
		swap.filter_enabled = true
		for track in aim_clip.get_track_count():
			var path := aim_clip.track_get_path(track)
			if upper.is_path_filtered(path):
				swap.set_filter_path(path, true)
		blend_tree.add_node("swap", swap)
		blend_tree.connect_node("swap", 0, top)
		blend_tree.connect_node("swap", 1, "swap_clip")
		top = "swap"
	blend_tree.connect_node("output", 0, top)

	_tree = AnimationTree.new()
	_tree.tree_root = blend_tree
	character.add_child(_tree)
	_tree.root_node = _tree.get_path_to(anim.get_node(anim.root_node))
	_tree.anim_player = _tree.get_path_to(anim)
	_tree.active = true
	if anim.has_animation(reload_clip):
		_tree.set("parameters/reload_speed/scale",
			anim.get_animation(reload_clip).length / reload_time)
	_play("rifle_idle")


## Plays the clip for sitting in or sidling along cover, and returns how much
## to squash the model. The dedicated cover clips (`cover_low_idle`,
## `cover_low_left`, `cover_low_right` and the same for `cover_high`) are
## used when the animation library has them; until then the crouch and rifle
## clips stand in.
func _play_cover_clip(speed: float) -> float:
	var kind := "cover_low" if cover_low else "cover_high"
	var moving := speed > 0.3
	if moving and _has_sidestep_clips():
		var to_right := Vector3(velocity.x, 0.0, velocity.z).dot(global_basis.x) > 0.0
		_play(kind + ("_right" if to_right else "_left"),
			clampf(speed / (COVER_LOW_CLIP_SPEED if cover_low else COVER_HIGH_CLIP_SPEED), 0.6, 2.0))
		return 1.0
	# (He keeps his back flat against standing cover at its ends too: the
	# turn towards the corner had him side-on and tilted.)
	if CORNER_TURN and not moving and not cover_low and _has_clip("cover_high_corner_left") \
			and _has_clip("cover_high_corner_right"):
		# At the open end of high cover: shoulder to the wall, facing the corner.
		var tangent := cover_normal.cross(Vector3.UP)
		for side: float in [1.0, -1.0]:
			var past := _cover_at(global_position + tangent * side * CORNER_STANCE_REACH)
			if past.is_empty() or past.low:
				var to_right := (tangent * side).dot(global_basis.x) > 0.0
				_play("cover_high_corner_right" if to_right else "cover_high_corner_left")
				return 1.0
	if not moving and character.anim.has_animation(kind + "_idle"):
		_play(kind + "_idle")
		return 1.0
	if not cover_low:
		if moving:
			_play("rifle_walk", clampf(speed / WALK_CLIP_SPEED, 0.6, 1.8))
		else:
			_play("rifle_idle")
		return 1.0
	if moving:
		_play("crouch_walk", clampf(speed / CROUCH_CLIP_SPEED, 0.6, 2.0))
		return CROUCH_WALK_SQUASH
	_play("crouch_idle")
	return 1.0


func _has_sidestep_clips() -> bool:
	var kind := "cover_low" if cover_low else "cover_high"
	return character.anim.has_animation(kind + "_left") \
		and character.anim.has_animation(kind + "_right")


## Puts the rifle model in the right hand, pointing at the left hand. During
## blind fire it points the way the shots go instead.
## Runs right after the animation has posed the skeleton (from left_hand_ik),
## so the rifle sits in the hand on the same frame instead of trailing it.
## Returns where the rifle is.
func _update_weapon_model() -> Transform3D:
	var delta := get_process_delta_time()
	var skeleton: Skeleton3D = character.skeleton
	var right := skeleton.global_transform * skeleton.get_bone_global_pose(_right_hand_bone).origin
	var left := skeleton.global_transform * skeleton.get_bone_global_pose(_left_hand_bone).origin
	var direction := left - right
	if not WEAPONS[weapon_index].has("along_hands"):
		# Only the rifle's clips hold it along the line between the hands.
		direction = -global_basis.z + Vector3.DOWN * 0.08
		if cover_state == CoverState.IN and not exposed:
			direction = -global_basis.z + Vector3.UP * 1.5
	elif direction.length() < 0.15:
		# Hands together (crouch idle): hold the rifle upright in front.
		direction = -global_basis.z + Vector3.UP * 1.5
	if _clip == "rifle_sprint":
		# Carried low in one hand, muzzle down and ahead.
		direction = -global_basis.z + Vector3.DOWN * 0.55
	var in_hand := Basis.IDENTITY
	var pistol: bool = WEAPONS[weapon_index].has("pistol")
	if pistol:
		# It lies in the hand as the hand is: hanging at his side it points
		# at the ground, behind cover up past his shoulder.
		var lies := PISTOL_IN_HAND
		if _left_shoulder:
			lies = Basis.FLIP_X * lies * Basis.FLIP_X
		in_hand = (skeleton.global_basis * skeleton.get_bone_global_pose(_right_hand_bone).basis).orthonormalized() * lies
		direction = -in_hand.z
		if cover_state == CoverState.NONE and not is_reloading() and _swap_left <= 0.0:
			# Carried in the one hand (running): it points the way the
			# forearm does, its magazine to the ground, and the hand is
			# turned onto its grip (the run clips leave the hand as the arm
			# has it, and the pistol lay over on its side).
			var fore := skeleton.get_bone_global_pose(_right_hand_bone).origin \
				- skeleton.get_bone_global_pose(skeleton.get_bone_parent(_right_hand_bone)).origin
			direction = (skeleton.global_basis * fore).normalized()
			var top := Vector3.UP - global_basis.z * 0.6
			top = (top - direction * top.dot(direction)).normalized()
			in_hand = Basis.looking_at(direction, top)
	if _blind_left > 0.0:
		direction = _blind_direction
	if (is_reloading() and _has_clip(reload_clip)) or _swap_left > 0.0:
		# The left hand is off the weapon: it stays level, pointing ahead, so
		# the hand in the clip meets the magazine well.
		_level = 1.0
	else:
		# (Not at once back along the line between the hands: the clip is
		# still fading and they are anywhere, which flipped the weapon over
		# on its way back into the hold.)
		_level = move_toward(_level, 0.0, 2.5 * delta)
	direction = direction.normalized().slerp(-global_basis.z, smoothstep(0.0, 1.0, _level)).normalized()
	# Shouldered: point it where the camera looks, not just along the hands.
	direction = direction.slerp(_view_ahead(0.0),
		1.0 if _low_aiming() and not is_reloading() else _aim_weight)
	# (Back into the hold after a reload it goes at half the pace.)
	_hold = move_toward(_hold, 1.0 if _holding else 0.0,
		(PISTOL_UP_RATE if pistol else 3.5 if _holding and _level > 0.0 else 7.0) * delta)
	var held := Transform3D.IDENTITY
	if _hold > 0.0:
		held = _held_weapon()
		direction = direction.slerp(-held.basis.z, _hold).normalized()
	_left_ik.hold = _hold
	if _hold <= 0.0:
		_left_ik.facing = skeleton.global_basis.orthonormalized().inverse() * -global_basis.z
	# (Reloading the launcher the other hand is busy with the rocket.)
	# (And over low cover he fires with one hand: side-on to it the other
	# would have to come up behind him.)
	# (Nor does an arm hanging at his side take hold of the tube for the
	# instant it is swapped away: it went there through his belly.)
	_left_ik.hold_support = not _tube_aside() and not _blind_over() and not _tube_rest() \
		and not (_swap_left > 0.0 and _left_ik.hanging())
	_left_ik.hang = 1.0 if _tube_rest() else 0.0
	_left_ik.relaxed = _sprint_carry if _carry_kind == 3 and WEAPONS[weapon_index].has("butt") else 0.0
	_left_ik.elbow_out = _sprint_carry if _carry_kind == 2 and not cover_low else 0.0
	_left_ik.trigger_always = false
	if pistol:
		# (Only carried in the one hand in the open: blind firing round
		# cover it pulled the arm across his chest.)
		_left_ik.trigger_always = cover_state == CoverState.NONE and not is_reloading() \
			and _swap_left <= 0.0
		# Lowered in both hands the elbows are out from his sides (they
		# were in his armour), and come in as it goes up.
		_left_ik.relaxed = (1.0 - _pistol_raise) * _hold * PISTOL_READY_ELBOW_OUT
		_left_ik.elbow_out = (1.0 - _pistol_raise) * _hold * PISTOL_READY_ELBOWS
	_left_ik.fingers_free = _carry_kind == 3 and _sprint_carry > 0.0 and not is_reloading() \
		and WEAPONS[weapon_index].has("butt")
	if _tube_rest():
		var hips_at := skeleton.global_transform * skeleton.get_bone_global_pose(_hips_bone).origin
		var body_now := global_basis.orthonormalized()
		# The free arm swings as he moves: forward as the leg on its side
		# goes back, the hand rising at each end of the swing. (It hung
		# stiff at his side while he ran.)
		var feet_apart := skeleton.global_basis * (skeleton.get_bone_global_pose(_left_foot_bone).origin
			- skeleton.get_bone_global_pose(_right_foot_bone).origin)
		var running := clampf(Vector2(velocity.x, velocity.z).length() / RUN_FROM, 0.0, 1.0)
		var swing_to := clampf(-feet_apart.dot(-body_now.z) / CARRY_PUMP_STRIDE, -1.0, 1.0) \
			* (-1.0 if _left_shoulder else 1.0) * running
		_free_run = lerpf(_free_run, running, minf(1.0, 6.0 * get_process_delta_time()))
		if swing_to < 0.0:
			swing_to *= FREE_SWING_BACK
		_free_swing = lerpf(_free_swing, swing_to, minf(1.0, 14.0 * get_process_delta_time()))
		_left_ik.hang_point = skeleton.global_transform.affine_inverse() * (hips_at
			- body_now.x * (-1.0 if _left_shoulder else 1.0) * 0.27 + Vector3.DOWN * 0.12 - body_now.z * 0.05
			- body_now.z * (_free_swing * FREE_SWING_AHEAD + _free_run * FREE_RUN_AHEAD)
			+ Vector3.UP * _free_run * FREE_RUN_UP
			+ Vector3.UP * (absf(_free_swing) * FREE_SWING_UP + maxf(_free_swing, 0.0) * FREE_SWING_UP_AHEAD))
	var kind_now: Dictionary = WEAPONS[weapon_index]
	if kind_now.has("support_fingers"):
		# On the shoulder the other hand takes the rear grip from its own
		# side of the tube; carried across his front, from his side of it.
		var near := Vector3(-1.0, 1.0, 1.0) if _tube_carry() else Vector3.ONE
		_left_ik.palm_spot = kind_now.grip * near
		_left_ik.fingers_way = kind_now.support_fingers * near
		_left_ik.palm_faces = kind_now.support_palm * near
	_left_ik.aimed = 1.0 if _blind_over() or _low_aiming() or WEAPONS[weapon_index].has("rocket") \
		else _aim_weight
	var up := Vector3.RIGHT if absf(direction.y) > 0.95 else Vector3.UP
	if pistol:
		# Its top goes with the hand's too (level again as it comes up).
		up = in_hand.y.slerp(Vector3.UP, _hold)
		if absf(up.normalized().dot(direction.normalized())) > 0.97:
			up = in_hand.y if absf(in_hand.y.dot(direction.normalized())) < 0.97 else Vector3.RIGHT
	# Only the turning is eased (poses switch); the grip never leaves the hand.
	var basis := weapon.global_basis.orthonormalized().slerp(
		Basis.looking_at(direction, up), minf(1.0, 30.0 * delta))
	# Recoil: the rifle jumps straight back and the muzzle flips up.
	var kick := _kick()
	# Reloading without a clip for it: the muzzle tips down and the rifle
	# rolls over to show the magazine well.
	var tip := 0.0
	if is_reloading() and not _has_clip(reload_clip):
		tip = sin(PI * clampf(1.0 - _reload_left / reload_time, 0.0, 1.0))
	_reload_tip = lerpf(_reload_tip, tip, minf(1.0, 14.0 * delta))
	basis = basis * Basis(Vector3.RIGHT, -_reload_tip * RELOAD_TIP) \
		* Basis(Vector3.FORWARD, _reload_tip * 0.5)
	# (`kick` is how much of it each weapon shows: the jump of the weapon
	# and of his body, not where the shots go.)
	var recoil := minf(2.5, WEAPONS[weapon_index].recoil) * float(WEAPONS[weapon_index].kick)
	# In the shoulder the butt stays where it is, pressed into him: the
	# muzzle rises about the butt plate, and the push goes into his body
	# (see `_steady.shove`), not between him and the weapon.
	var seated := _aim_weight * _hold if WEAPONS[weapon_index].has("butt") and not _low_aiming() else 0.0
	# (Against where the hold has the weapon, not where it is this frame:
	# its turning is eased, and still carries the last frame's rise.)
	basis = basis * Basis(Vector3.RIGHT, kick * RECOIL_MUZZLE_RISE * recoil)
	var plate := Vector3(0.0, WEAPONS[weapon_index].get("butt", 0.0), WEAPONS[weapon_index].get("back", 0.0))
	weapon.global_transform = Transform3D(basis,
		(right - basis * (_left_ik.trigger_spot * Vector3(-1.0 if _left_shoulder else 1.0, 1.0, 1.0)))
			.lerp(held.origin, _hold) + basis.z * kick * RECOIL_PUSH * recoil * (1.0 - seated * (1.0 - RECOIL_PUMP))
			+ (held.basis * plate - basis * plate) * seated)
	# A pistol's slide goes back with the shot.
	var slide: Node3D = weapon.get_node_or_null("Slide")
	var seat: Node3D = weapon.get_node_or_null("SlideSeat")
	if slide != null and seat != null:
		slide.position = seat.position + Vector3.BACK * clampf(kick, 0.0, 1.0) * SLIDE_TRAVEL
	_lead_loading_hand()
	_place_part(left)
	_place_holstered()
	anatomy.weapon_line = [weapon.global_transform * Vector3(0.0, 0.06, WEAPONS[weapon_index].back),
		weapon_muzzle.global_position]
	return weapon.global_transform


## Where the body holds the weapon when it is not just riding in the
## animation's hands. Aiming: the butt in the pocket of the shoulder and the
## sights brought up towards the eye (the neck does the rest, see
## left_hand_ik). Otherwise at the hip: grip beside the waist, butt clamped
## under the forearm, both hands on it, muzzle where the camera looks.
func _held_weapon() -> Transform3D:
	var kind: Dictionary = WEAPONS[weapon_index]
	var skeleton: Skeleton3D = character.skeleton
	var side := -1.0 if _left_shoulder else 1.0
	# Left, right and ahead are the chest's: running sideways it is turned
	# part of the way to where the legs go.
	var across := skeleton.global_transform * skeleton.get_bone_global_pose(_right_arm_bone).origin \
		- skeleton.global_transform * skeleton.get_bone_global_pose(_left_arm_bone).origin
	across = Vector3(across.x, 0.0, across.z).normalized()
	var right := across * side
	var ahead := Vector3.UP.cross(across)
	var aim := _view_ahead(0.0)
	if _blind_over():
		# Over the cover: above his ducked head, level, the way the shots go.
		var level := Basis.looking_at(_blind_direction, Vector3.UP)
		_left_ik.facing = skeleton.global_basis.orthonormalized().inverse() * -cover_normal
		_left_ik.eye_shift = Vector3.ZERO
		return Transform3D(level, global_position + Vector3.UP * maxf(OVER_UP,
				_blind_origin.y - global_position.y - 0.04)
			- cover_normal * OVER_AHEAD - global_basis.z * OVER_SIDE)
	if kind.has("pistol"):
		# In both hands: close in front of the chest when he fires without
		# aiming, at arm's length in front of the eye on the sights.
		var up_front := 1.0 if _low_aiming() else _aim_weight
		_left_ik.facing = skeleton.global_basis.orthonormalized().inverse() * ahead
		_left_ik.eye_shift = Vector3.ZERO
		# (From the shoulders, not the head: it comes down to the sights,
		# and the pistol would follow it down.)
		var eye := (skeleton.global_transform * skeleton.get_bone_global_pose(_right_arm_bone).origin
			+ skeleton.global_transform * skeleton.get_bone_global_pose(_left_arm_bone).origin) * 0.5 \
			+ Vector3.UP * PISTOL_EYE
		var at_hip := eye + right * PISTOL_HIP.x + Vector3.UP * PISTOL_HIP.y + aim * PISTOL_HIP.z
		var on_sights := eye + right * PISTOL_AIM.x + Vector3.UP * PISTOL_AIM.y + aim * PISTOL_AIM.z
		# Nothing to shoot at: lowered in both hands in front of his belt,
		# the muzzle at the ground ahead of his feet.
		var raised := _aim_held() or _aim_pose_left > 0.0 or cover_state != CoverState.NONE
		_pistol_raise = move_toward(_pistol_raise, 1.0 if raised else 0.0,
			(PISTOL_UP_RATE if raised else 4.0) * get_process_delta_time())
		var lift := smoothstep(0.0, 1.0, _pistol_raise)
		var lowered := eye + right * PISTOL_READY.x + Vector3.UP * PISTOL_READY.y + ahead * PISTOL_READY.z
		var down := (ahead * cos(PISTOL_READY_DIP) + Vector3.DOWN * sin(PISTOL_READY_DIP)).normalized()
		return Transform3D(Basis.looking_at(down.slerp(aim, lift), Vector3.UP),
			lowered.lerp(at_hip.lerp(on_sights, up_front), lift))
	if not kind.has("butt"):
		# The launcher, being reloaded (and for the moment after, while the
		# hold lets go).
		var body := global_basis.orthonormalized()
		_left_ik.eye_shift = Vector3.ZERO
		if _tube_rest() or _tube_shouldered():
			# On his shoulder: the tube lies on it a hand's breadth behind
			# the rear grip, nearly half of it out behind him. Aiming it is
			# level along the view; otherwise it rests there muzzle up, the
			# trigger hand on its grip and the other arm hanging.
			_left_ik.facing = skeleton.global_basis.orthonormalized().inverse() * -body.z
			var shoulder := skeleton.global_transform * skeleton.get_bone_global_pose(
				_left_arm_bone if _left_shoulder else _right_arm_bone).origin
			# (Followed loosely against where he stands, not in the world:
			# sprinting, that left it half a metre behind him.)
			var from_feet := shoulder - global_position
			_tube_shoulder = from_feet if _hold < 0.05 else _tube_shoulder.lerp(from_feet,
				minf(1.0, 14.0 * get_process_delta_time()))
			_tube_chest = global_position + _tube_shoulder
			_tube_raise = move_toward(_tube_raise, 0.0 if _tube_rest() else 1.0,
				TUBE_LEVEL_RATE * get_process_delta_time())
			var level := smoothstep(0.0, 1.0, _tube_raise)
			var resting := (-body.z * cos(TUBE_REST_RISE) + Vector3.UP * sin(TUBE_REST_RISE)
				+ body.x * side * TUBE_REST_OUT).normalized()
			var lies := Basis.looking_at(resting.slerp(aim, level), Vector3.UP)
			return Transform3D(lies, _tube_chest
				- lies * (TUBE_ON_SHOULDER_REST.lerp(TUBE_ON_SHOULDER, level) * Vector3(side, 1.0, 1.0)))
		if _tube_carry():
			body = character.global_basis.orthonormalized()
			# It hangs from his shoulders, which duck and lean as he moves
			# along the cover (followed loosely, or it would shake).
			var chest := (skeleton.global_transform * skeleton.get_bone_global_pose(_right_arm_bone).origin
				+ skeleton.global_transform * skeleton.get_bone_global_pose(_left_arm_bone).origin) * 0.5
			_tube_chest = chest if _hold < 0.05 else _tube_chest.lerp(chest,
				minf(1.0, 10.0 * get_process_delta_time()))
			_left_ik.facing = skeleton.global_basis.orthonormalized().inverse() * -body.z
			# (Level and along the cover: nothing of it is in the wall behind
			# him or in front of his face.)
			# Standing with his back to it the muzzle is to his trigger side
			# (the rear grip is then on the other hand's side); turned
			# to move along it, the muzzle leads and the tail passes his hip.
			var along := cover_normal.cross(Vector3.UP).normalized()
			var turned := along.dot(-body.z)
			if absf(turned) > 0.5:
				along *= signf(turned)
			else:
				along *= signf(along.dot(body.x * side))
			var beside := smoothstep(0.5, 0.9, absf(turned))
			return Transform3D(Basis.looking_at(
					along + Vector3.DOWN * 0.12 + cover_normal * 0.1, Vector3.UP),
				_tube_chest + body.x * side * lerpf(-TUBE_CARRY_SIDE, 0.25, beside)
				+ Vector3.DOWN * TUBE_CARRY_DOWN - body.z * lerpf(TUBE_CARRY_AHEAD, 0.16, beside))
		if cover_state != CoverState.NONE and not exposed:
			# Back against the cover: muzzle up, so the tail is down by his
			# leg and not in the wall.
			body = character.global_basis.orthonormalized()
			_left_ik.facing = skeleton.global_basis.orthonormalized().inverse() * -body.z
			return Transform3D(Basis.looking_at(-body.z * 0.45 + Vector3.UP, body.z),
				global_position + body.x * side * TUBE_SIDE
				+ Vector3.UP * (TUBE_UP_LOW if cover_low else TUBE_UP) - body.z * TUBE_AHEAD_COVER)
		_left_ik.facing = skeleton.global_basis.orthonormalized().inverse() * -body.z
		# Muzzle a little inwards and up, where the other hand brings the rocket.
		# Brought down in front of the hip, muzzle across the body and up: the
		# elbow hangs at his side and the other hand reaches the muzzle.
		return Transform3D(Basis.looking_at(-body.z * 0.62 + Vector3.UP * 0.25 - body.x * side * 0.68, Vector3.UP),
			global_position + body.x * side * TUBE_SIDE + Vector3.UP * TUBE_UP - body.z * TUBE_AHEAD)
	var basis := Basis.looking_at(aim, Vector3.UP)
	# Kneeling behind low cover he is always on the sights.
	var aimed := 1.0 if _low_aiming() else _aim_weight
	# Hip.
	# Hip: set out from where he stands along the way he aims, not from the
	# chest, which swings as he runs; it takes half of the hips' bob.
	var hips := skeleton.global_transform * skeleton.get_bone_global_pose(_hips_bone).origin
	_hip_height = lerpf(_hip_height, hips.y - global_position.y, minf(1.0, 6.0 * get_process_delta_time()))
	# Running sideways the chest cannot face the target; the hold goes most of
	# the way round with it, or the arms would have to reach behind him.
	var chest_off := _stride - clampf(_stride, -_steady.MOST_TWIST, _steady.MOST_TWIST)
	var level := global_basis.orthonormalized().rotated(Vector3.UP, chest_off * HIP_WITH_CHEST)
	var at_hip := global_position + visual.position.x * level.x \
		+ Vector3.UP * (lerpf(_hip_height, hips.y - global_position.y, 0.5) + HIP_UP) \
		+ level.x * side * HIP_SIDE - level.z * HIP_AHEAD
	# The body carries the weapon: it goes with the chest's movement over
	# each stride (measured against where the chest is on average), and
	# turns a little with it, so it is not a fixed thing he runs around.
	var chest := (skeleton.global_transform * skeleton.get_bone_global_pose(_right_arm_bone).origin
		+ skeleton.global_transform * skeleton.get_bone_global_pose(_left_arm_bone).origin) * 0.5 \
		- global_position
	# (The chest itself is held on the target; what turns with each stride
	# is the pelvis.)
	var pelvis := skeleton.global_transform * skeleton.get_bone_global_pose(_right_leg_bone).origin \
		- skeleton.global_transform * skeleton.get_bone_global_pose(_left_leg_bone).origin
	var chest_turn := (-global_basis.z).signed_angle_to(
		Vector3.UP.cross(Vector3(pelvis.x, 0.0, pelvis.z).normalized()), Vector3.UP)
	var ease := minf(1.0, 2.5 * get_process_delta_time())
	if _chest_mean == Vector3.INF:
		_chest_mean = chest
		_chest_turn_mean = chest_turn
	_chest_mean = _chest_mean.lerp(chest, ease)
	_chest_turn_mean = lerp_angle(_chest_turn_mean, chest_turn, ease)
	var carried := (chest - _chest_mean).limit_length(0.12) * HIP_CARRIED
	at_hip += Vector3(carried.x, carried.y * 0.5, carried.z)
	basis = basis.rotated(Vector3.UP,
		clampf(angle_difference(_chest_turn_mean, chest_turn), -0.3, 0.3) * HIP_TURNED)
	_left_ik.facing = skeleton.global_basis.orthonormalized().inverse() * ahead
	_left_ik.eye_shift = Vector3.ZERO
	# Sprinting: carried across the chest in both hands, muzzle up to the
	# supporting side, out in front of him. It is set out from the chest as
	# it is this instant, so weapon and arms swing with the shoulders, in
	# step with the legs.
	var carrying := 1 if _is_sprinting() else (2 if _cover_carry() else 0)
	# Nothing to shoot at: lowered in both hands, muzzle to the ground. A
	# shot from the hip brings it up to the hip hold for a while, the aim
	# button to the shoulder.
	if carrying == 0 and aimed <= 0.0 and _aim_pose_left <= 0.0 and not _aim_held() \
			and cover_state == CoverState.NONE and not dead:
		carrying = 3
	if carrying != 0:
		_carry_kind = carrying
	_sprint_carry = move_toward(_sprint_carry, 1.0 if carrying != 0 else 0.0,
		5.0 * get_process_delta_time())
	if _sprint_carry > 0.0:
		var chest_now := (skeleton.global_transform * skeleton.get_bone_global_pose(_right_arm_bone).origin
			+ skeleton.global_transform * skeleton.get_bone_global_pose(_left_arm_bone).origin) * 0.5
		var carry: Transform3D
		if _carry_kind == 1:
			# (Not the whole swing: the shoulders turn 30 degrees with each stride.)
			var body := global_basis.orthonormalized().rotated(Vector3.UP, _sprint_turn)
			var fixed := Vector3(global_position.x, chest_now.y, global_position.z) \
				- body.z * (CARRY_AHEAD + 0.12) + body.x * side * CARRY_SIDE + Vector3.UP * CARRY_UP
			var swung := chest_now + ahead * CARRY_AHEAD + right * CARRY_SIDE + Vector3.UP * CARRY_UP
			var way := (ahead * CARRY_AIM.z - right * CARRY_AIM.x + Vector3.UP * CARRY_AIM.y).slerp(
				-body.z * CARRY_AIM.z - body.x * side * CARRY_AIM.x + Vector3.UP * CARRY_AIM.y, 1.0 - CARRY_SWUNG)
			carry = Transform3D(Basis.looking_at(way, Vector3.UP), fixed.lerp(swung, CARRY_SWUNG))
			# His arms pump with it: the supporting hand goes forward as
			# the leg on that side goes back, and the other way round. (Held
			# still in front of him while he ran, it looked carried on a tray.)
			var feet := skeleton.global_basis * (skeleton.get_bone_global_pose(_left_foot_bone).origin
				- skeleton.get_bone_global_pose(_right_foot_bone).origin)
			var stride := clampf(feet.dot(-body.z) / CARRY_PUMP_STRIDE, -1.0, 1.0) * side
			_carry_pump = lerpf(_carry_pump, stride, minf(1.0, 14.0 * get_process_delta_time()))
			carry.basis = Basis(Vector3.UP, _carry_pump * CARRY_PUMP_TURN) * carry.basis
			carry.origin += -body.z * absf(_carry_pump) * CARRY_PUMP_AHEAD + Vector3.UP * (absf(_carry_pump) - 0.5) * CARRY_PUMP_UP
		else:
			# Behind cover: in both hands in front of him, muzzle down to
			# the supporting side (and kept off the ground when he kneels).
			# (Kneeling there is no room below him: it lies across his knees,
			# muzzle to the supporting side and a little down.)
			# (Eased from the one to the other: he goes from standing cover
			# on to kneeling cover beside it without stopping.)
			_cover_kneel = move_toward(_cover_kneel, 1.0 if cover_low else 0.0,
				get_process_delta_time() / COVER_LEVEL_BLEND)
			var aim_low := COVER_CARRY_AIM.lerp(COVER_CARRY_AIM_LOW, _cover_kneel)
			var at := chest_now + ahead * lerpf(COVER_CARRY_AHEAD, COVER_CARRY_AHEAD_LOW, _cover_kneel) \
				+ right * COVER_CARRY_SIDE \
				+ Vector3.UP * lerpf(COVER_CARRY_UP, COVER_CARRY_UP_LOW, _cover_kneel)
			if _carry_kind == 3:
				aim_low = READY_AIM
				at = chest_now + ahead * READY_AHEAD + right * READY_SIDE + Vector3.UP * READY_UP
			var way := (ahead * aim_low.z - right * aim_low.x + Vector3.UP * aim_low.y).normalized()
			var reach: float = kind.get("length", 0.6)
			var low := (global_position.y + 0.16 - at.y) / reach
			if way.y < low:
				var flat := Vector3(way.x, 0.0, way.z).normalized()
				low = clampf(low, -1.0, 0.0)
				way = flat * sqrt(1.0 - low * low) + Vector3.UP * low
			# (Relaxed, its top is turned up and away from him, so the
			# supporting hand comes in under the handguard.)
			carry = Transform3D(Basis.looking_at(way, ahead + Vector3.UP * READY_ROLL if _carry_kind == 3 else ahead), at)
		var blend := smoothstep(0.0, 1.0, _sprint_carry)
		return Transform3D(basis, at_hip).interpolate_with(carry, blend)
	if aimed <= 0.0:
		return Transform3D(basis, at_hip)
	# Shoulder: the butt plate against it.
	var joint := skeleton.global_transform * skeleton.get_bone_global_pose(
		_left_arm_bone if _left_shoulder else _right_arm_bone).origin
	var pocket := joint - right * SHOULDER_IN + Vector3.UP * SHOULDER_UP + ahead * SHOULDER_AHEAD
	var at_shoulder := pocket - basis * Vector3(0.0, kind.butt, kind.back)
	# The eye and the line of the sights.
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(_head_bone)
	var crown := (skeleton.global_transform * skeleton.get_bone_global_pose(_head_top_bone).origin
		- head.origin).normalized()
	var eye := head.origin + crown * 0.09 + aim * 0.09 + right * 0.032
	var sights := at_shoulder + basis * Vector3(0.0, kind.sight + EYE_ABOVE_SIGHTS, 0.0)
	var off := (sights + aim * (eye - sights).dot(aim)) - eye
	# The weapon comes part of the way to the eye; the head goes the rest.
	# (A neck tips the head sideways easily but hardly lowers it, so the
	# weapon rises most of the height: the butt rides high in the shoulder.)
	var weapon_share := Vector3(SIGHTS_TO_EYE, SIGHTS_UP_TO_EYE, SIGHTS_TO_EYE)
	# (Eased, in his own frame: every shot lifts the line of sight and rocks
	# his head, and a weapon that followed at once would hop in his
	# shoulder with each one.)
	var body_frame := global_basis.orthonormalized()
	var fit := body_frame.inverse() * (off * weapon_share)
	_sight_fit = fit if aimed < 0.5 or _sight_fit == Vector3.INF \
		else _sight_fit.lerp(fit, minf(1.0, 5.0 * get_process_delta_time()))
	var fitted := body_frame * _sight_fit
	at_shoulder -= fitted
	var inverse := skeleton.global_transform.affine_inverse()
	_left_ik.eye = inverse * eye
	_left_ik.eye_shift = inverse.basis * (off - fitted) * aimed
	return Transform3D(basis, at_hip.lerp(at_shoulder, smoothstep(0.0, 1.0, aimed)))


## Keeps the magazine (or rocket) where it belongs during a reload: in the
## weapon, in the supporting hand on its way to the belt and back, or sliding
## home. `hand` is that hand's wrist.
## Loading the launcher: the free hand goes to the hip for a rocket, brings it
## to the muzzle, pushes it in and comes back under the tube. The path is
## set out against the tube, so the rocket goes in straight wherever it is.
func _lead_loading_hand() -> void:
	_left_ik.lead = 0.0
	if not _tube_aside():
		return
	var done := 1.0 - _reload_left / reload_time
	var side := -1.0 if _left_shoulder else 1.0
	var flip := Vector3(side, 1.0, 1.0)
	var tube := weapon.global_transform
	var skeleton: Skeleton3D = character.skeleton
	var body := character.global_basis.orthonormalized()
	var rest := tube * (ROCKET_REST * flip)
	var hip := skeleton.global_transform * skeleton.get_bone_global_pose(_hips_bone).origin \
		- body.x * side * 0.24 - body.z * 0.06
	var start := tube * (ROCKET_START * flip)
	var pushed := tube * (ROCKET_PUSHED * flip)
	if done < 0.3:
		_loading_palm = rest.lerp(hip, smoothstep(0.0, 0.2, done))
	elif done < 0.5:
		_loading_palm = hip.lerp(start, smoothstep(0.3, 0.5, done))
	elif done < 0.74:
		_loading_palm = start.lerp(pushed, smoothstep(0.5, 0.68, done))
	else:
		_loading_palm = pushed.lerp(rest, smoothstep(0.74, 0.92, done))
	_left_ik.lead_point = skeleton.global_transform.affine_inverse() * _loading_palm
	_left_ik.lead = minf(smoothstep(0.0, 0.06, done), 1.0 - smoothstep(0.92, 1.0, done))


func _place_part(hand: Vector3) -> void:
	if _part == null:
		return
	var kind: Dictionary = WEAPONS[weapon_index]
	_part.transform = _part_home
	if not is_reloading() or not _has_clip(reload_clip):
		return
	var done := 1.0 - _reload_left / reload_time
	if done < kind.out or done >= kind.seated or kind.out < 0.0 and done < kind.fresh:
		return
	# The palm is a little beyond the wrist, along the forearm.
	var skeleton: Skeleton3D = character.skeleton
	var fore := skeleton.global_transform * skeleton.get_bone_global_pose(
		_right_fore_bone if _left_shoulder else _left_fore_bone).origin
	var palm := hand + (hand - fore).normalized() * 0.08
	var held := weapon.global_basis * _part_home.basis
	var grip: Vector3
	if kind.has("rocket"):
		# Lying in the palm that is led to the muzzle; its origin is the tail.
		grip = _loading_palm + weapon.global_basis.orthonormalized() \
			* (ROCKET_HELD * Vector3(-1.0 if _left_shoulder else 1.0, 1.0, 1.0))
	else:
		# Held round its body; its origin is the top.
		grip = palm + weapon.global_basis.y * 0.07
		held = held.scaled_local(Vector3(1.0, kind.get("stretch", 1.0), 1.0))
	# Over the last stretch it slides out of the hand into its seat.
	var home := weapon.global_transform * _part_home.origin
	var slide := smoothstep(kind.seated - 0.1, kind.seated, done)
	_part.global_transform = Transform3D(held, grip.lerp(home, slide))


func _update_hint() -> void:
	var text := ""
	if not cover_target.is_empty():
		text = ("[X] Take cover" if OS.has_feature("web") else "[Ctrl] Take cover")
	elif cover_state == CoverState.IN:
		text = ("[X] Leave cover" if OS.has_feature("web") else "[Ctrl] Leave cover")
	if not _vault_option.is_empty() and cover_state != CoverState.VAULTING:
		text += ("   " if text != "" else "") + "[Space] Vault"
	if text != _hint:
		_hint = text
		hint_changed.emit(text)


# --- Weapon -----------------------------------------------------------------

func _update_weapon(delta: float) -> void:
	_fire_cooldown = maxf(0.0, _fire_cooldown - delta)
	_since_sprint = 0.0 if _is_sprinting() else _since_sprint + delta
	var kind: Dictionary = WEAPONS[weapon_index]
	if Input.is_action_just_pressed("shoot"):
		_trigger_fresh = true
	elif not Input.is_action_pressed("shoot"):
		_trigger_fresh = false
	if _swap_left > 0.0:
		_swap_left -= delta
		_swap_for += delta
		while not _swap_events.is_empty() and _swap_events[0][0] <= _swap_for:
			(_swap_events.pop_front()[1] as Callable).call()
		if _swap_left <= 0.0:
			while not _swap_events.is_empty():
				(_swap_events.pop_front()[1] as Callable).call()
		return
	if kind.has("none"):
		# Empty hands: nothing to fire or load.
		return
	if _reload_left > 0.0:
		_reload_left -= delta
		var done := 1.0 - _reload_left / reload_time
		if kind.out >= 0.0 and done >= kind.out and not _mag_dropped:
			_mag_dropped = true
			_sound(_reload_sounds() + "_mag_out")
		# The old magazine is let go at the belt.
		if kind.out >= 0.0 and done >= kind.out + 0.13 and not _part_dropped:
			_part_dropped = true
			_drop_magazine()
		if _part != null:
			_part.visible = not (_part_dropped and done < kind.fresh) \
				and not (kind.out < 0.0 and done < kind.fresh)
		if done >= kind.seated and not _mag_seated:
			_mag_seated = true
			_sound(_reload_sounds() + "_mag_in")
		if done >= 0.86 and not _bolt_done and not kind.has("rocket"):
			_bolt_done = true
			_sound(_reload_sounds() + "_bolt")
		if _reload_left <= 0.0:
			ammo = mag_size
			ammo_changed.emit(ammo, mag_size, false)
		return
	if cover_state == CoverState.MOVING or cover_state == CoverState.VAULTING \
			or cover_state == CoverState.ROLLING:
		return
	if kind.has("rocket") and ammo <= 0 and _fire_cooldown <= 0.0:
		# A launcher is no use empty: load the next rocket straight away.
		start_reload()
	elif Input.is_action_just_pressed("reload") and ammo < mag_size:
		start_reload()
	elif Input.is_action_pressed("shoot") and _fire_cooldown <= 0.0 \
			and (_trigger_fresh or not kind.has("semi")) \
			and _has_pointer():
		if ammo <= 0:
			start_reload()
		elif kind.has("pistol") and cover_state == CoverState.NONE \
				and (_hold < PISTOL_UP_TO_FIRE or _pistol_raise < PISTOL_UP_TO_FIRE) \
				and _since_sprint >= SPRINT_TO_FIRE:
			# From hanging at his side it snaps up to the hip first: the
			# shot leaves a moment later, from there.
			_aim_pose_left = AIM_POSE_HOLD
		elif _since_sprint < SPRINT_TO_FIRE:
			# Just out of a sprint: the weapon comes down to the hip first.
			_aim_pose_left = AIM_POSE_HOLD
		elif cover_state == CoverState.IN:
			# There is no blind fire: shooting from cover brings him out on
			# the sights first, and he stays out while the trigger is held.
			_fire_out = FIRE_OUT_HOLD
			if exposed and (_out_for >= FIRE_OUT_DELAY or Input.is_action_pressed("aim")):
				fire()
		else:
			fire()


## Aiming: the aim button, or the moment after shooting from cover (which
## brings him out to aim).
func _aim_held() -> bool:
	if WEAPONS[weapon_index].has("none"):
		return false
	return Input.is_action_pressed("aim") or (cover_state == CoverState.IN and _fire_out > 0.0)


func start_reload() -> void:
	_reload_left = reload_time
	_mag_dropped = false
	_mag_seated = false
	_part_dropped = false
	_bolt_done = false
	if _has_clip(reload_clip):
		_tree.set("parameters/reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	ammo_changed.emit(ammo, mag_size, true)


## Fires one shot at the crosshair. A blind shot starts over or beside the
## cover instead of at the muzzle, and scatters.
func fire(blind := false) -> void:
	_trigger_fresh = false
	ammo -= 1
	_fire_cooldown = fire_interval
	_since_shot = 0.0
	_shake = randf_range(0.5, 1.0) * (1.0 if randf() < 0.5 else -1.0)
	# From the hip it climbs more than shouldered. Blind fire already scatters.
	var loose := 1.0 if blind or _aim_held() else 1.6
	loose *= WEAPONS[weapon_index].recoil
	# How far the view climbs per shot, and in all, is each weapon's own.
	var climb: float = WEAPONS[weapon_index].climb
	_recoil_goal.x = minf(_recoil_goal.x + RECOIL_CLIMB * loose * climb,
		RECOIL_CLIMB_MAX * maxf(1.0, WEAPONS[weapon_index].recoil) * climb)
	_recoil_goal.y += randf_range(-RECOIL_SWAY, RECOIL_SWAY) * loose
	ammo_changed.emit(ammo, mag_size, false)

	var space := get_world_3d().direct_space_state
	var forward := -camera.global_transform.basis.z
	var start := _blind_fire_origin() if blind else muzzle.global_position

	# Find what the crosshair is on. The ray starts level with the gun, so
	# nothing between the camera and the player can be picked.
	var from := camera.global_position
	from += forward * maxf(0.0, (start - from).dot(forward))
	var aim_point := from + forward * RANGE
	var hit := space.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, aim_point, HIT_MASK, [get_rid()]))
	if hit:
		aim_point = hit.position

	# The bullet itself leaves the gun, so cover in front of it stops it.
	var bullet_dir := (aim_point - start).normalized()
	if blind:
		bullet_dir = _scatter(bullet_dir, BLIND_SPREAD)
		_blind_left = BLIND_HOLD
		_blind_side = _blind_fire_side()
		_blind_end = _end_distance(_blind_side)
		_blind_origin = start
		_blind_direction = bullet_dir
	else:
		_aim_pose_left = AIM_POSE_HOLD
		# (The shoulders rock only with a weapon that shows its full kick.)
		if _fire_node != null and WEAPONS[weapon_index].kick >= 0.8:
			_tree.set("parameters/fire/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		# The shot goes along the line of the crosshair, not up to it from
		# the muzzle below the view: over a crate's edge it struck the edge,
		# under the crosshair. Only something right in front of the muzzle
		# stops it there (a wall he stands against), and from cover not even
		# that: the cover's own corner is always that close.
		if not WEAPONS[weapon_index].has("rocket"):
			var near := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				start, start + bullet_dir * MUZZLE_NEAR, HIT_MASK, [get_rid()]))
			if not near or near.collider.has_method("take_damage") or (cover_state == CoverState.IN
					and start.distance_to(aim_point) > COVER_CLEAR + 0.5):
				start = from
				bullet_dir = (aim_point - start).normalized()
		# Anywhere inside the crosshair's ticks.
		bullet_dir = _scatter(bullet_dir, spread())
		_bloom = minf(1.0, _bloom + BLOOM_PER_SHOT)
	if WEAPONS[weapon_index].has("rocket"):
		_fire_rocket(start, bullet_dir)
		return
	var end := start + bullet_dir * RANGE
	hit = space.intersect_ray(
		PhysicsRayQueryParameters3D.create(start, end, HIT_MASK, [get_rid()]))
	if hit:
		end = hit.position
		if hit.collider.has_method("take_damage"):
			var result: Dictionary = hit.collider.take_damage(damage, hit.position, bullet_dir)
			hit_landed.emit(result.get("head", false), result.get("killed", false))
			_sound("hit")
		else:
			_spawn_impact(hit.position, hit.normal)
			var away: float = hit.position.distance_to(global_position)
			if away < 45.0:
				_sound("impact_%d" % (randi() % 3), -away * 0.45)
			_spawn_sparks(hit.position, hit.normal)
			if hit.collider is StaticBody3D:
				_mark_surface(hit.position, hit.normal)
	_eject_casing()
	_spawn_smoke()
	_sound("shot_%d_%d" % [weapon_index, randi() % 3])
	# The shot is worked out from `start`, but what is seen leaves the barrel.
	_spawn_tracer(weapon_muzzle.global_position, end)
	_flash_muzzle()


## Where a blind shot leaves from: just above low cover, or past the near
## end of high cover. With no end in reach the gun stays behind the cover.
func _blind_fire_origin() -> Vector3:
	var side := _blind_fire_side()
	if cover_low and side == 0.0:
		# Measure how high the cover is right in front of the player.
		var over := global_position - cover_normal * (COVER_GAP + 0.15)
		var top := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(over + Vector3.UP * (HIGH_PROBE + 0.1), over, WORLD_MASK))
		var height: float = top.position.y - global_position.y if top else 1.1
		return global_position + Vector3.UP * (height + 0.15) - cover_normal * 0.3
	if side == 0.0:
		return muzzle.global_position
	return global_position + Vector3.UP * (BLIND_LOW_SIDE_HEIGHT if cover_low else 1.3) \
		+ cover_normal.cross(Vector3.UP) * side * BLIND_SIDE_REACH \
		- cover_normal * (0.6 if cover_low else 0.2)


## A random direction within `angle` of `direction`.
func _scatter(direction: Vector3, angle: float) -> Vector3:
	var side := direction.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var tilted := direction.rotated(side, randf() * angle)
	return tilted.rotated(direction, randf() * TAU)


func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.5:
		return
	var direction := (to - from) / length
	var up := Vector3.RIGHT if absf(direction.y) > 0.99 else Vector3.UP
	var tracer := MeshInstance3D.new()
	tracer.mesh = _tracer_mesh
	tracer.material_override = _tracer_material
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(tracer)
	tracer.global_transform = Transform3D(
		Basis.looking_at(direction, up).scaled_local(Vector3(1.0, 1.0, length)),
		(from + to) / 2.0)
	get_tree().create_timer(0.05).timeout.connect(tracer.queue_free)


func _build_muzzle_flash() -> void:
	# Two crossed quads that always glow, plus a light on the surroundings.
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.95, 0.75, 1.0))
	gradient.set_color(1, Color(1.0, 0.45, 0.1, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	material.albedo_texture = texture
	_muzzle_flash = Node3D.new()
	_muzzle_flash.visible = false
	weapon_muzzle.add_child(_muzzle_flash)
	for i in 3:
		var quad := QuadMesh.new()
		# One facing the muzzle, two lengthwise along the barrel.
		quad.size = Vector2(0.22, 0.22) if i == 0 else Vector2(0.14, 0.42)
		quad.material = material
		var flare := MeshInstance3D.new()
		flare.mesh = quad
		flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i > 0:
			flare.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
			flare.position.z = -0.16
			flare.rotate_object_local(Vector3.UP, PI / 2.0 * (i - 1))
		_muzzle_flash.add_child(flare)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.75, 0.4)
	light.light_energy = 3.0
	light.omni_range = 6.0
	light.shadow_enabled = false
	_muzzle_flash.add_child(light)

	_casing_mesh.size = Vector3(0.012, 0.012, 0.04)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.85, 0.65, 0.25)
	brass.metallic = 0.9
	brass.roughness = 0.35
	_casing_mesh.material = brass
	_impact_mesh.radius = 0.06
	_impact_mesh.height = 0.12
	_impact_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_impact_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_impact_material.albedo_color = Color(0.85, 0.75, 0.6, 0.8)


## A different flash for every shot.
func _flash_muzzle() -> void:
	_muzzle_flash.scale = Vector3.ONE * randf_range(0.7, 1.4)
	_muzzle_flash.rotation.z = randf() * TAU
	_muzzle_flash.visible = true
	_flash_left = 0.045


## A spent case thrown out to the right; it lies on the ground for a while.
func _eject_casing() -> void:
	var casing := RigidBody3D.new()
	casing.collision_layer = 0
	casing.collision_mask = WORLD_MASK
	casing.mass = 0.02
	var shape := CollisionShape3D.new()
	shape.shape = _casing_shape
	casing.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = _casing_mesh
	casing.add_child(mesh)
	get_parent().add_child(casing)
	var rifle := weapon.global_transform
	casing.global_transform = Transform3D(rifle.basis, rifle * Vector3(0.03, 0.09, -0.12))
	casing.linear_velocity = velocity + rifle.basis * Vector3(
		randf_range(1.8, 2.8) * (-1.0 if _left_shoulder else 1.0), randf_range(1.2, 2.0), randf_range(-0.3, 0.5))
	casing.angular_velocity = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))
	get_tree().create_timer(4.0).timeout.connect(casing.queue_free)
	# It rings on the ground a moment later.
	get_tree().create_timer(randf_range(0.4, 0.55)).timeout.connect(
		_sound.bind("casing_%d" % (randi() % 3)))


## A puff of dust where a bullet strikes the world.
func _spawn_impact(at: Vector3, normal: Vector3) -> void:
	var puff := MeshInstance3D.new()
	puff.mesh = _impact_mesh
	var material: StandardMaterial3D = _impact_material.duplicate()
	puff.material_override = material
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(puff)
	puff.global_position = at + normal * 0.03
	var tween := puff.create_tween().set_parallel()
	tween.tween_property(puff, "scale", Vector3.ONE * 3.5, 0.35)
	tween.tween_property(puff, "global_position", at + normal * 0.25 + Vector3.UP * 0.1, 0.35)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.35)
	tween.chain().tween_callback(puff.queue_free)


func take_damage(amount: int, from := Vector3.INF) -> void:
	if dead:
		return
	hp = maxi(0, hp - amount)
	_sound("hurt")
	if _has_clip("hit_react"):
		_tree.set("parameters/flinch/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	if from != Vector3.INF:
		var to_source := camera.global_basis.inverse() * (from - global_position)
		hurt_from.emit(atan2(to_source.x, -to_source.z))
	health_changed.emit(hp, MAX_HP)
	if hp == 0:
		dead = true
		cover_state = CoverState.NONE
		died.emit()


# --- Shot effects and sound ---------------------------------------------------

func _build_effects() -> void:
	_mark_mesh.size = Vector2(0.07, 0.07)
	var mark := StandardMaterial3D.new()
	mark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.03, 0.03, 0.03, 0.95))
	gradient.set_color(1, Color(0.1, 0.1, 0.1, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	mark.albedo_texture = texture
	_mark_mesh.material = mark
	_spark_mesh.size = Vector3(0.012, 0.012, 0.09)
	_spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spark_material.albedo_color = Color(1.0, 0.8, 0.35)
	_spark_mesh.material = _spark_material
	_smoke_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_material.albedo_color = Color(0.75, 0.75, 0.75, 0.16)
	_mag_mesh.size = Vector3(0.03, 0.17, 0.06)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.12, 0.12, 0.13)
	steel.metallic = 0.6
	steel.roughness = 0.5
	_mag_mesh.material = steel

	_acoustics = Node.new()
	_acoustics.set_script(preload("res://milorg/scripts/acoustics.gd"))
	_acoustics.listener = self
	add_child(_acoustics)
	# name, clip, volume (dB), how many may sound at once.
	var Sounds := preload("res://milorg/scripts/sounds.gd")
	var entries: Array = [
		["launch", Sounds.launch(), -3.0, 2], ["explosion", Sounds.explosion(), 0.0, 3],
		["hit", Sounds.tick(), -14.0, 4],
		["hurt", Sounds.thud(), -6.0, 2], ["rustle", Sounds.rustle(), -14.0, 2],
		["land", Sounds.footstep(9, 1.0), -7.0, 2]]
	for action: String in Sounds.RELOADS:
		entries.append([action, Sounds.reload_sound(action), -8.0 if action.begins_with("rifle") else -10.0, 1])
	for i in 3:
		entries.append(["shot_0_%d" % i, Sounds.shot(1.0, i), -5.0, 6])
		entries.append(["shot_3_%d" % i, Sounds.shot(-1.0, i), -8.0, 6])
		entries.append(["shot_1_%d" % i, Sounds.shot(0.1, i), -8.0, 8])
		entries.append(["casing_%d" % i, Sounds.casing(i), -27.0, 3])
		entries.append(["impact_%d" % i, Sounds.impact(i), -10.0, 4])
	for i in 6:
		entries.append(["step_%d" % i, Sounds.footstep(i, 0.3 if i < 3 else 1.0), -14.0, 2])
	for entry: Array in entries:
		var speaker := AudioStreamPlayer.new()
		speaker.stream = entry[1]
		speaker.volume_db = entry[2]
		speaker.max_polyphony = entry[3]
		# The hit marker is in his head; everything else is out in the world.
		speaker.bus = &"Master" if entry[0] == "hit" else &"World"
		speaker.set_meta("level", entry[2])
		add_child(speaker)
		_sounds[entry[0]] = speaker


## Which of the reload sounds the weapon in his hands makes.
func _reload_sounds() -> String:
	return WEAPONS[weapon_index].get("sounds", "rifle")


## Plays a sound, `louder` dB above (or, negative, below) its usual level.
func _sound(sound: String, louder := 0.0) -> void:
	var speaker: AudioStreamPlayer = _sounds[sound]
	speaker.pitch_scale = randf_range(0.95, 1.05)
	speaker.volume_db = float(speaker.get_meta("level")) + louder
	speaker.play()


## A footstep each stride, by how far he has gone: soft walking and sidling,
## heavy running, and a thud when he lands.
func _update_footsteps(delta: float) -> void:
	var grounded := is_on_floor()
	if grounded and not _was_on_floor and cover_state != CoverState.VAULTING:
		_sound("land")
	_was_on_floor = grounded
	if dead or not grounded or cover_state == CoverState.VAULTING \
			or cover_state == CoverState.ROLLING:
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed < 0.3:
		# Standing: the next step comes soon after he sets off.
		_step_travel = maxf(_step_travel, STRIDE_WALK * 0.6)
		return
	_step_travel += speed * delta
	var stride := lerpf(STRIDE_WALK, STRIDE_SPRINT, clampf((speed - 1.5) / 7.0, 0.0, 1.0))
	if is_crouched() or cover_state == CoverState.IN:
		stride = 0.6
	if _step_travel < stride:
		return
	_step_travel = 0.0
	_step_count += 1
	var heavy := speed >= RUN_FROM
	var level := lerpf(-16.0, -6.0, clampf(speed / SPRINT_SPEED, 0.0, 1.0))
	if is_crouched() or cover_state == CoverState.IN:
		level -= 5.0
	# Left and right feet differ, and no two steps in a row are the same.
	var pick := (_step_count % 2) + (randi() % 2) * (_step_count % 2 + 1)
	_sound("step_%d" % ((3 if heavy else 0) + pick % 3), level)


# --- Weapons in hand ------------------------------------------------------------

## The other weapons are made here; the rifle is already in the scene.
func _build_weapons() -> void:
	for kind: Dictionary in WEAPONS:
		var node: Node3D = weapon
		if kind.has("none"):
			node = Node3D.new()
			var nowhere := Marker3D.new()
			nowhere.name = "Muzzle"
			node.add_child(nowhere)
			add_child(node)
			node.top_level = true
		elif kind.scene != "":
			node = load(kind.scene).instantiate() if ResourceLoader.exists(kind.scene) \
				else _stand_in_pistol()
			add_child(node)
			node.top_level = true
			node.visible = false
		if kind.has("pistol"):
			_pistol = node
		_weapons.append(node)
		_ammo_by_weapon.append(kind.mag)
	# The holster: where the pistol is against the thigh bone when he stands
	# at rest.
	var skeleton: Skeleton3D = character.skeleton
	var thigh := skeleton.global_transform * skeleton.get_bone_global_rest(_right_leg_bone)
	var holstered := Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), HOLSTER_AT)
	_holster_place = thigh.affine_inverse() * (character.global_transform * holstered)
	if _pistol != null and _pistol.has_meta("holstered"):
		# (The model's own: set against the baked holster on his thigh.)
		_holster_place = _pistol.get_meta("holstered")
	_equip(0)


## A pistol-sized block with the nodes a weapon scene has, until the model is made.
func _stand_in_pistol() -> Node3D:
	var node := Node3D.new()
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.08, 0.08, 0.09)
	dark.roughness = 0.6
	for part: Array in [["Model", Vector3(0.028, 0.03, 0.186), Vector3(0.0, 0.085, -0.07)],
			["Frame", Vector3(0.03, 0.105, 0.045), Vector3(0.0, 0.02, 0.005)],
			["Magazine", Vector3(0.022, 0.11, 0.032), Vector3(0.0, 0.015, 0.005)]]:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[1]
		box.material = dark
		mesh.mesh = box
		mesh.name = part[0]
		mesh.position = part[2]
		node.add_child(mesh)
	node.get_node("Frame").rotation.x = 0.3
	node.get_node("Magazine").rotation.x = 0.3
	var muzzle_at := Marker3D.new()
	muzzle_at.name = "Muzzle"
	muzzle_at.position = Vector3(0.0, 0.085, -0.165)
	node.add_child(muzzle_at)
	return node


## The pistol on his thigh, when it is not the weapon in his hands.
func _place_holstered() -> void:
	if _pistol == null or _pistol_out:
		return
	var skeleton: Skeleton3D = character.skeleton
	var place := skeleton.global_transform * skeleton.get_bone_global_pose(_right_leg_bone) * _holster_place
	_pistol.visible = true
	_pistol.global_transform = Transform3D(place.basis.orthonormalized(), place.origin)


## The weapon he is changing to, or holds.
func _wanted_weapon() -> int:
	return _swap_to if _swap_to != -1 else weapon_index


## Starts changing to another weapon (0 = the first in WEAPONS).
func request_weapon(index: int) -> void:
	if index == _wanted_weapon() or dead or index < 0 or index >= WEAPONS.size():
		return
	if cover_state == CoverState.VAULTING or cover_state == CoverState.ROLLING:
		return
	if is_reloading():
		# The reload is abandoned; the magazine it had out goes back.
		_reload_left = 0.0
		if _reload_node != null:
			_tree.set("parameters/reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
		if _part != null:
			_part.visible = ammo > 0 or not WEAPONS[weapon_index].has("rocket")
	_swap_events.clear()
	_swap_to = index
	_swap_for = 0.0
	_aim_pose_left = 0.0
	_blind_left = 0.0
	var take := func() -> void:
		_equip(index)
		_swap_to = -1
	var draws: bool = WEAPONS[index].has("pistol") and _has_clip(DRAW_CLIP)
	var holsters: bool = _pistol_out and _has_clip(HOLSTER_CLIP)
	var empty: bool = WEAPONS[weapon_index].has("none") and _swap_left <= 0.0
	if draws and empty:
		# Straight to the thigh and up with the pistol.
		_swap_left = DRAW_TAKES
		_swap_clip(DRAW_CLIP)
		_swap_events = [[DRAW_IN_HAND, take]]
	elif draws:
		# The long gun is put away (the first half of the swap), then the
		# hand goes to the thigh and comes up with the pistol.
		_swap_left = SWAP_TIME / 2.0 + DRAW_TAKES
		_swap_clip(SWAP_CLIP)
		_swap_events = [[SWAP_TIME / 2.0, func() -> void:
				weapon.visible = false
				_swap_clip(DRAW_CLIP)],
			[SWAP_TIME / 2.0 + DRAW_IN_HAND, take]]
	elif holsters and index == UNARMED:
		# The pistol goes back on the thigh and the hand comes away empty.
		_swap_left = DRAW_TAKES
		_swap_clip(HOLSTER_CLIP)
		_swap_events = [[HOLSTER_ON_THIGH, take]]
	elif holsters:
		# The pistol goes back on the thigh, then the other weapon comes
		# into his hands (it is there halfway through the swap).
		_swap_left = DRAW_TAKES + SWAP_TIME * 0.75
		_swap_clip(HOLSTER_CLIP)
		_swap_events = [[HOLSTER_ON_THIGH, func() -> void: _pistol_out = false],
			[DRAW_TAKES - SWAP_TIME * 0.25, func() -> void: _swap_clip(SWAP_CLIP)],
			[DRAW_TAKES + SWAP_TIME * 0.25, take]]
	elif empty:
		# A long gun into empty hands: they come up from his sides straight
		# onto it. (The swap clip first brings both hands together at his
		# belt, as if to put something away: the left forearm went into
		# his armour.)
		_swap_left = TAKE_OUT_TIME
		_swap_events = [[TAKE_OUT_TIME * 0.4, take]]
	elif index == UNARMED:
		# A long gun put away: the first half of the swap, and it is gone.
		_swap_left = SWAP_TIME * 0.7
		_swap_clip(SWAP_CLIP)
		_swap_events = [[SWAP_TIME / 2.0, take]]
	else:
		_swap_left = SWAP_TIME
		_swap_clip(SWAP_CLIP)
		_swap_events = [[SWAP_TIME / 2.0, take]]
	_sound("rustle")


## Plays one of the clips of changing weapon over the arms.
func _swap_clip(clip: String) -> void:
	if _swap_clip_node == null or not _has_clip(clip):
		return
	_swap_clip_node.animation = clip
	_tree.set("parameters/swap/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Puts weapon `index` in his hands, with its own numbers and clips.
func _equip(index: int) -> void:
	_ammo_by_weapon[weapon_index] = ammo
	weapon.visible = false
	weapon_index = index
	var kind: Dictionary = WEAPONS[index]
	weapon = _weapons[index]
	weapon.visible = true
	_pistol_out = kind.has("pistol")
	_left_ik.one_handed = kind.has("pistol") or kind.has("none")
	weapon_muzzle = weapon.get_node("Muzzle")
	_muzzle_flash.reparent(weapon_muzzle, false)
	mag_size = kind.mag
	fire_interval = 60.0 / kind.rpm
	damage = kind.damage
	reload_time = kind.reload_time
	reload_clip = kind.reload
	ammo = _ammo_by_weapon[index]
	if _has_clip(kind.aim):
		_aim_node.animation = kind.aim
	if _fire_node != null and _has_clip(kind.prefix + "_fire"):
		_fire_node.animation = kind.prefix + "_fire"
	if _reload_node != null and _has_clip(reload_clip):
		_reload_node.animation = reload_clip
		_tree.set("parameters/reload_speed/scale",
			character.anim.get_animation(reload_clip).length / reload_time)
	_part = weapon.get_node_or_null(kind.part)
	if _part != null:
		if not _part.has_meta("home"):
			_part.set_meta("home", _part.transform)
		_part_home = _part.get_meta("home")
		_part.transform = _part_home
		_part.visible = ammo > 0 or not kind.has("rocket")
	if kind.has("grip"):
		_left_ik.palm_spot = kind.grip
	_left_ik.fingers_way = kind.get("support_fingers", _left_ik.FINGERS)
	_left_ik.palm_faces = kind.get("support_palm", _left_ik.PALM_FACES)
	_left_ik.trigger_spot = kind.get("trigger_spot", Vector3.ZERO)
	_left_ik.grips = kind.has("rocket")
	_fire_cooldown = maxf(_fire_cooldown, 0.15)
	_bloom = 0.0
	weapon_changed.emit(kind.name)
	ammo_changed.emit(ammo, mag_size, false)


## Sends the rocket on its way: the tube is left empty, and the blast comes
## out of the back.
func _fire_rocket(start: Vector3, direction: Vector3) -> void:
	var rocket := Node3D.new()
	rocket.set_script(preload("res://milorg/scripts/rocket.gd"))
	rocket.direction = direction
	rocket.shooter = self
	rocket.exploded.connect(_on_explosion)
	get_parent().add_child(rocket)
	var up := Vector3.RIGHT if absf(direction.y) > 0.95 else Vector3.UP
	rocket.global_transform = Transform3D(Basis.looking_at(direction, up), start)
	if _part != null:
		var body := _part.duplicate()
		rocket.add_child(body)
		body.visible = true
		body.transform = Transform3D(_part_home.basis, Vector3(0.0, 0.0, 0.3))
		_part.visible = false
	_sound("launch")
	_flash_muzzle()
	_blast_shake = maxf(_blast_shake, 0.45)
	# Flame and smoke out of the back of the tube, and dust off the ground.
	var back := weapon.global_basis.z
	var tail := weapon.global_position + back * 0.55 + weapon.global_basis.y * 0.11
	for i in 9:
		var puff := MeshInstance3D.new()
		puff.mesh = _impact_mesh
		var material: StandardMaterial3D = _smoke_material.duplicate()
		material.albedo_color = Color(0.85, 0.82, 0.78, 0.5) if i > 1 else Color(1.0, 0.75, 0.4, 0.9)
		puff.material_override = material
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		get_parent().add_child(puff)
		puff.global_position = tail
		var drift := back * randf_range(1.0, 4.0) + Vector3(randf_range(-0.6, 0.6),
			randf_range(-0.2, 0.9), randf_range(-0.6, 0.6))
		var life := randf_range(0.5, 1.4) if i > 1 else 0.12
		var tween := puff.create_tween().set_parallel()
		tween.tween_property(puff, "scale", Vector3.ONE * randf_range(8.0, 16.0), life) \
			.set_ease(Tween.EASE_OUT)
		tween.tween_property(puff, "global_position", tail + drift, life).set_ease(Tween.EASE_OUT)
		tween.tween_property(material, "albedo_color:a", 0.0, life)
		tween.chain().tween_callback(puff.queue_free)


## A rocket went off at `at`: heard and felt according to how near it was.
func _on_explosion(at: Vector3) -> void:
	var away := at.distance_to(global_position)
	_sound("explosion", -minf(24.0, away * 0.25))
	_blast_shake = maxf(_blast_shake, clampf(1.2 - away / 30.0, 0.0, 1.0))


## Grey smoke left hanging at the muzzle; it builds up over a burst.
func _spawn_smoke() -> void:
	var puff := MeshInstance3D.new()
	puff.mesh = _impact_mesh
	var material: StandardMaterial3D = _smoke_material.duplicate()
	puff.material_override = material
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(puff)
	var at := weapon_muzzle.global_position - weapon.global_basis.z * 0.1
	puff.global_position = at
	var drift := -weapon.global_basis.z * randf_range(0.2, 0.5) \
		+ Vector3(randf_range(-0.1, 0.1), randf_range(0.25, 0.45), randf_range(-0.1, 0.1))
	var life := 0.9
	var tween := puff.create_tween().set_parallel()
	tween.tween_property(puff, "scale", Vector3.ONE * randf_range(4.0, 6.0), life) \
		.set_ease(Tween.EASE_OUT)
	tween.tween_property(puff, "global_position", at + drift, life).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, life)
	tween.chain().tween_callback(puff.queue_free)


## A few sparks thrown off the surface.
func _spawn_sparks(at: Vector3, normal: Vector3) -> void:
	for i in 4:
		var way := (normal + Vector3(randf_range(-0.8, 0.8), randf_range(-0.3, 0.9),
			randf_range(-0.8, 0.8))).normalized()
		var spark := MeshInstance3D.new()
		spark.mesh = _spark_mesh
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		get_parent().add_child(spark)
		var up := Vector3.RIGHT if absf(way.y) > 0.95 else Vector3.UP
		spark.global_transform = Transform3D(Basis.looking_at(way, up), at + normal * 0.02)
		var life := randf_range(0.1, 0.2)
		var tween := spark.create_tween().set_parallel()
		tween.tween_property(spark, "global_position", at + way * randf_range(0.3, 0.7), life)
		tween.tween_property(spark, "scale", Vector3(1.0, 1.0, 0.1), life)
		tween.chain().tween_callback(spark.queue_free)


## A dark mark where the bullet went in; the oldest go when there are many.
func _mark_surface(at: Vector3, normal: Vector3) -> void:
	var mark := MeshInstance3D.new()
	mark.mesh = _mark_mesh
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(mark)
	var up := Vector3.RIGHT if absf(normal.y) > 0.95 else Vector3.UP
	# The quad faces +Z; lay it on the surface, just clear of it.
	mark.global_transform = Transform3D(Basis.looking_at(-normal, up), at + normal * 0.004)
	mark.rotate_object_local(Vector3.FORWARD, randf() * TAU)
	_marks.append(mark)
	if _marks.size() > MAX_BULLET_MARKS:
		_marks.pop_front().queue_free()


## The empty magazine falls out of the rifle and lies on the ground a while.
func _drop_magazine() -> void:
	var magazine := RigidBody3D.new()
	magazine.collision_layer = 0
	magazine.collision_mask = WORLD_MASK
	magazine.mass = 0.2
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = _mag_mesh.size
	shape.shape = box
	magazine.add_child(shape)
	get_parent().add_child(magazine)
	var rifle := weapon.global_transform
	if _part != null:
		# The very magazine that was in the weapon, from where the hand has it.
		magazine.global_transform = Transform3D(rifle.basis.orthonormalized(), _part.global_position)
		var copy := _part.duplicate()
		magazine.add_child(copy)
		copy.visible = true
		copy.global_transform = _part.global_transform
		shape.position = Vector3(0.0, -0.08, 0.0)
	else:
		var mesh := MeshInstance3D.new()
		mesh.mesh = _mag_mesh
		magazine.add_child(mesh)
		magazine.global_transform = Transform3D(rifle.basis, rifle * Vector3(0.0, -0.1, -0.08))
	magazine.linear_velocity = velocity + rifle.basis * Vector3(0.0, -1.0, 0.0)
	magazine.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	get_tree().create_timer(8.0).timeout.connect(magazine.queue_free)
