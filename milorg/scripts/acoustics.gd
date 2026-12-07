extends Node
## The sound of the place: every game sound plays on the "World" bus, whose
## reverb and echo follow the surroundings of the listener. A few rays measure
## them several times a second: how many directions are walled in, how far the
## walls are, and whether there is a roof overhead.

const BUS := "World"
const RAYS := 10
const REACH := 40.0
const WORLD_MASK := 0b001
const INTERVAL := 0.2

## The node the rays are cast from (the player).
var listener: Node3D

## What was last measured: 0 open ground … 1 fully walled in; metres to the
## walls on average; and whether something is overhead.
var enclosure := 0.0
var wall_distance := REACH
var roofed := false

var _reverb := AudioEffectReverb.new()
var _echo := AudioEffectDelay.new()
var _wait := 0.0
var _room := 0.3
var _wet := 0.0
var _echo_level := -60.0
var _echo_ms := 180.0


func _ready() -> void:
	if AudioServer.get_bus_index(BUS) == -1:
		AudioServer.add_bus()
		var bus := AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, BUS)
		AudioServer.set_bus_send(bus, "Master")
		_echo.tap1_active = true
		_echo.tap2_active = false
		_echo.feedback_active = false
		_echo.dry = 1.0
		AudioServer.add_bus_effect(bus, _echo)
		_reverb.predelay_msec = 20.0
		_reverb.hipass = 0.15
		_reverb.dry = 1.0
		AudioServer.add_bus_effect(bus, _reverb)
		# Stops a long burst from clipping.
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(bus, limiter)
	else:
		var bus := AudioServer.get_bus_index(BUS)
		_echo = AudioServer.get_bus_effect(bus, 0)
		_reverb = AudioServer.get_bus_effect(bus, 1)
	_apply(1.0)


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and is_instance_valid(listener):
		_wait = INTERVAL
		_measure()
	_apply(minf(1.0, 3.0 * delta))


func _measure() -> void:
	var space := listener.get_world_3d().direct_space_state
	var ear := listener.global_position + Vector3.UP * 1.6
	var hits := 0
	var total := 0.0
	var far := 0.0
	for i in RAYS:
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / RAYS)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			ear, ear + way * REACH, WORLD_MASK))
		if hit:
			hits += 1
			var distance := ear.distance_to(hit.position)
			total += distance
			far = maxf(far, distance)
	var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		ear, ear + Vector3.UP * 20.0, WORLD_MASK))
	roofed = not up.is_empty()
	enclosure = float(hits) / RAYS
	wall_distance = total / hits if hits > 0 else REACH

	# A room: small and wet. A yard between buildings: bigger, less wet, with
	# a slap of echo off the far wall. Open ground: nearly dry.
	var size := clampf(wall_distance / 30.0, 0.1, 0.9)
	if roofed:
		_room = clampf(0.25 + size * 0.6, 0.2, 0.85)
		_wet = lerpf(0.01, 0.05, enclosure)
		_echo_level = -60.0
	else:
		_room = clampf(0.45 + size * 0.5, 0.3, 0.95)
		_wet = lerpf(0.0, 0.02, enclosure)
		# Sound goes to the far wall and back at 343 m/s.
		if far > 9.0:
			_echo_ms = clampf(2.0 * far / 343.0 * 1000.0, 50.0, 400.0)
			_echo_level = lerpf(-48.0, -38.0, enclosure)
		else:
			_echo_level = -60.0


func _apply(blend: float) -> void:
	_reverb.room_size = lerpf(_reverb.room_size, _room, blend)
	_reverb.wet = lerpf(_reverb.wet, _wet, blend)
	_reverb.damping = lerpf(_reverb.damping, 0.35 if roofed else 0.6, blend)
	_reverb.spread = 1.0
	_echo.tap1_delay_ms = lerpf(_echo.tap1_delay_ms, _echo_ms, blend)
	_echo.tap1_level_db = lerpf(_echo.tap1_level_db, _echo_level, blend)
	_echo.tap1_pan = 0.15
