extends RefCounted
## Sound effects made in code (no audio files): each function returns a short
## mono clip. A gunshot is built the way a recorded one sounds: a sharp crack,
## the body of the report, a low thump, the action cycling, and a tail.

const RATE := 44100


## What each weapon's report is made of. The numbers were fitted to
## recordings (14 of AK-pattern rifles, 16 of Uzis; see README): how the
## energy of the first 60 ms spreads over the spectrum, and how long the
## report takes to fall 20 and 40 dB.
##   AK:  recordings about 9 / 30 / 41 / 18 / 3 % below 120 Hz, to 400, to
##        1.5 k, to 5 k and above; -20 dB after 0.2 s, -40 dB after 0.63 s.
##   Uzi: recordings about 34 / 11 / 27 / 23 / 5 %; -20 dB after 0.11 s.
## Then, by ear (the user's): more bass and low mids, less top. Now the AK
## is 19 / 38 / 32 / 10 / 2 % and the Uzi 27 / 30 / 21 / 20 / 2 %.
const RIFLE := {length = 0.9, crack_hp = 2500.0, crack_k = 500.0, crack = 0.3,
	body_lo = 330.0, body_hi = 1400.0, body_k = 19.0, body = 4.4,
	thump_from = 220.0, thump_to = 70.0, thump_k = 20.0, thump = 0.6,
	tail_lo = 120.0, tail_hi = 800.0, tail_k = 5.0, tail = 0.8, drive = 1.8}
const SMG := {length = 0.7, crack_hp = 3000.0, crack_k = 600.0, crack = 0.5,
	body_lo = 420.0, body_hi = 1800.0, body_k = 34.0, body = 4.2,
	thump_from = 200.0, thump_to = 65.0, thump_k = 30.0, thump = 0.6,
	tail_lo = 160.0, tail_hi = 1000.0, tail_k = 6.5, tail = 0.6, drive = 1.6}
## A 9 mm pistol: the Uzi's round from a barrel less than half as long, so
## a sharper, drier crack with less body under it, and over sooner.
const PISTOL := {length = 0.5, crack_hp = 3200.0, crack_k = 520.0, crack = 0.75,
	body_lo = 520.0, body_hi = 2300.0, body_k = 46.0, body = 3.6,
	thump_from = 190.0, thump_to = 75.0, thump_k = 42.0, thump = 0.4,
	tail_lo = 200.0, tail_hi = 1300.0, tail_k = 9.0, tail = 0.45, drive = 1.5}

## What a reload sounds like, part by part: each weapon's three sounds
## (magazine out, magazine in, the action) are a few strikes and scrapes in
## the order the hands make them.
##   strike: `at` s, `level`, `tones` Hz (the part ringing, `ring` s),
##     `knock` Hz (the dull body of the blow), `snap` (the bright click on top).
##   scrape: `at` to `at + over` s, metal sliding on metal between `low` and
##     `high` Hz, `rise` > 0 when it speeds up (a spring driving it).
## An AK magazine is a stamped steel box rocked in on a front lug: it rattles
## and knocks hollow. Its bolt carrier is half a kilo of steel on a long
## spring: pulled back with a scrape and a stop, let go, and it slams home.
## A pistol's magazine slides straight in a polymer grip (little ring, a
## firm click at the catch); its slide is light and quick.
const RELOADS := {
	rifle_mag_out = {length = 0.42, parts = [
		{kind = "strike", at = 0.0, level = 0.5, tones = [2900.0, 4700.0], ring = 0.012, knock = 900.0, snap = 0.8},
		{kind = "scrape", at = 0.02, over = 0.11, level = 0.3, low = 1800.0, high = 6000.0, rise = 0.0},
		{kind = "strike", at = 0.07, level = 0.85, tones = [610.0, 1130.0, 1870.0], ring = 0.05, knock = 320.0, snap = 0.35},
		{kind = "strike", at = 0.15, level = 0.4, tones = [690.0, 1420.0], ring = 0.04, knock = 380.0, snap = 0.2},
		{kind = "strike", at = 0.19, level = 0.2, tones = [760.0, 1500.0], ring = 0.03, knock = 420.0, snap = 0.15}]},
	rifle_mag_in = {length = 0.45, parts = [
		{kind = "strike", at = 0.0, level = 0.45, tones = [1900.0, 3300.0], ring = 0.02, knock = 700.0, snap = 0.5},
		{kind = "scrape", at = 0.02, over = 0.1, level = 0.3, low = 1500.0, high = 5000.0, rise = 0.6},
		{kind = "strike", at = 0.12, level = 1.0, tones = [540.0, 980.0, 1650.0, 2600.0], ring = 0.06, knock = 260.0, snap = 0.5},
		{kind = "strike", at = 0.145, level = 0.6, tones = [3100.0, 4900.0], ring = 0.012, knock = 1100.0, snap = 1.0}]},
	rifle_bolt = {length = 0.6, parts = [
		{kind = "scrape", at = 0.0, over = 0.13, level = 0.55, low = 900.0, high = 4500.0, rise = 0.5},
		{kind = "strike", at = 0.13, level = 0.7, tones = [820.0, 1500.0, 2450.0], ring = 0.03, knock = 420.0, snap = 0.5},
		{kind = "scrape", at = 0.2, over = 0.055, level = 0.6, low = 1200.0, high = 6500.0, rise = 1.0},
		{kind = "strike", at = 0.255, level = 1.0, tones = [470.0, 890.0, 1380.0, 2250.0, 3600.0], ring = 0.07, knock = 210.0, snap = 0.7},
		{kind = "strike", at = 0.275, level = 0.35, tones = [2600.0, 4100.0], ring = 0.02, knock = 900.0, snap = 0.6}]},
	pistol_mag_out = {length = 0.3, parts = [
		{kind = "strike", at = 0.0, level = 0.6, tones = [3400.0, 5200.0], ring = 0.008, knock = 1300.0, snap = 1.0},
		{kind = "scrape", at = 0.015, over = 0.09, level = 0.35, low = 2200.0, high = 7000.0, rise = 0.7},
		{kind = "strike", at = 0.105, level = 0.3, tones = [1250.0, 2100.0], ring = 0.015, knock = 600.0, snap = 0.3}]},
	pistol_mag_in = {length = 0.3, parts = [
		{kind = "scrape", at = 0.0, over = 0.07, level = 0.4, low = 2000.0, high = 6500.0, rise = 0.8},
		{kind = "strike", at = 0.07, level = 1.0, tones = [980.0, 1750.0, 2900.0], ring = 0.022, knock = 380.0, snap = 0.6},
		{kind = "strike", at = 0.085, level = 0.7, tones = [3600.0, 5600.0], ring = 0.008, knock = 1400.0, snap = 1.0}]},
	pistol_bolt = {length = 0.3, parts = [
		{kind = "strike", at = 0.0, level = 0.4, tones = [3900.0, 6100.0], ring = 0.006, knock = 1500.0, snap = 1.0},
		{kind = "scrape", at = 0.005, over = 0.03, level = 0.6, low = 1800.0, high = 7500.0, rise = 1.0},
		{kind = "strike", at = 0.035, level = 1.0, tones = [880.0, 1640.0, 2700.0, 4300.0], ring = 0.03, knock = 330.0, snap = 0.8},
		{kind = "strike", at = 0.05, level = 0.3, tones = [2900.0, 4700.0], ring = 0.012, knock = 1000.0, snap = 0.5}]},
}


## How much a one-pole low-pass at `cutoff` Hz takes of each new sample.
static func _pole(cutoff: float) -> float:
	return 1.0 - exp(-TAU * cutoff / RATE)


## A gunshot. `weight` picks the weapon: 0.5 and up the rifle (AK), below it
## the submachine gun (Uzi), below zero the pistol. Variants differ a little,
## like real shots do.
static func shot(weight: float, variant := 0) -> AudioStreamWAV:
	var p: Dictionary = RIFLE if weight >= 0.5 else SMG if weight >= 0.0 else PISTOL
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 + variant * 7 + int(weight * 100.0)
	var vary := 1.0 + (variant % 3 - 1) * 0.05
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * p.length))
	var crack_a := _pole(p.crack_hp)
	var body_hi := _pole(p.body_hi * vary)
	var body_lo := _pole(p.body_lo * vary)
	var tail_hi := _pole(p.tail_hi)
	var tail_lo := _pole(p.tail_lo)
	var crack_low := 0.0
	var b_hi := 0.0
	var b_lo := 0.0
	var b_out := 0.0
	var t_hi := 0.0
	var t_lo := 0.0
	var phase := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		# Crack: only the top of the spectrum, gone in a few milliseconds.
		crack_low += crack_a * (noise - crack_low)
		var crack: float = (noise - crack_low) * exp(-t * p.crack_k)
		# Body: the report itself, a band of noise in the midrange.
		b_hi += body_hi * (noise - b_hi)
		b_lo += body_lo * (noise - b_lo)
		b_out += body_hi * ((b_hi - b_lo) - b_out)
		var body: float = b_out * exp(-t * p.body_k)
		# Thump: a low tone that falls as it dies.
		phase += TAU * (p.thump_to + (p.thump_from - p.thump_to) * exp(-t / 0.03)) / RATE
		var thump: float = sin(phase) * exp(-t * p.thump_k)
		# Tail: the report rolling away, duller and much longer.
		t_hi += tail_hi * (noise - t_hi)
		t_lo += tail_lo * (noise - t_lo)
		var tail: float = (t_hi - t_lo) * exp(-t * p.tail_k) * minf(1.0, t / 0.004)
		samples[i] = crack * p.crack + body * p.body + thump * p.thump + tail * p.tail
	return _clip(_shape(samples, p.drive))


## The rocket leaving the tube: a heavy bang, then the motor's roar, low and
## rumbling, fading over more than a second. Fitted to 11 recordings of
## RPG-7s: the bang about 41 / 6 / 40 / 12 / 1 % over the same bands as the
## shots, the roar 35 / 13 / 40 / 11 / 1 % at about 0.4 of the bang's level,
## 30 dB down after 1.2 s.
static func launch() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * 2.0))
	var bang_hi := _pole(1800.0)
	var bang_lo := _pole(250.0)
	var roar_hi := _pole(1100.0)
	var roar_lo := _pole(150.0)
	var rumble_a := _pole(110.0)
	var g_hi := 0.0
	var g_lo := 0.0
	var g_out := 0.0
	var r_hi := 0.0
	var r_lo := 0.0
	var r_out := 0.0
	var m1 := 0.0
	var m2 := 0.0
	var phase := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		phase += TAU * (55.0 + 95.0 * exp(-t / 0.05)) / RATE
		var thump := sin(phase) * exp(-t * 14.0)
		g_hi += bang_hi * (noise - g_hi)
		g_lo += bang_lo * (noise - g_lo)
		g_out += bang_hi * ((g_hi - g_lo) - g_out)
		var bang := g_out * exp(-t * 28.0)
		r_hi += roar_hi * (noise - r_hi)
		r_lo += roar_lo * (noise - r_lo)
		r_out += roar_hi * ((r_hi - r_lo) - r_out)
		m1 += rumble_a * (noise - m1)
		m2 += rumble_a * (m1 - m2)
		var roar := (r_out * 3.8 + m2 * 9.0) * exp(-t * 2.2) * minf(1.0, t / 0.03) \
			* (1.0 + 0.25 * sin(TAU * 17.0 * t))
		samples[i] = thump * 0.9 + bang * 5.0 + roar
	return _clip(_shape(samples, 1.7))


## A big, long, low explosion.
static func explosion() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * 2.4))
	var low := 0.0
	var low2 := 0.0
	var mid := 0.0
	var phase := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		mid = lerpf(mid, noise, 0.18)
		low = lerpf(low, noise, 0.02)
		low2 = lerpf(low2, low, 0.02)
		phase += TAU * lerpf(95.0, 28.0, minf(1.0, t / 0.35)) / RATE
		var crack := noise * exp(-t * 220.0)
		var blast := mid * exp(-t * 11.0)
		var boom := sin(phase) * exp(-t * 3.4)
		var rumble := low2 * exp(-t * 1.9) * (1.0 + 0.5 * sin(TAU * 9.0 * t))
		# Debris pattering down afterwards.
		var debris := 0.0
		if t > 0.3 and rng.randf() < 0.0015:
			debris = rng.randf_range(-1.0, 1.0) * exp(-(t - 0.3) * 2.0)
		samples[i] = crack + blast * 1.2 + boom * 1.3 + rumble * 22.0 + debris * 0.5
	return _clip(_shape(samples, 1.8))


## A boot coming down: a dull heel thud and the scuff of the sole.
## `weight` 0 (a careful step) to 1 (a running step or a landing).
static func footstep(variant: int, weight: float) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + variant * 13
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * 0.22))
	var grit := 0.0
	var dull := 0.0
	var tone := rng.randf_range(62.0, 84.0)
	var scuff_at := rng.randf_range(0.018, 0.035)
	var phase := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		dull = lerpf(dull, noise, 0.05)
		grit = lerpf(grit, noise, 0.35)
		phase += TAU * lerpf(tone * 1.8, tone, minf(1.0, t / 0.03)) / RATE
		var heel := (sin(phase) * 0.9 + dull * 2.5) * exp(-t * 55.0) * minf(1.0, t / 0.002)
		var ts := t - scuff_at
		var scuff := 0.0
		if ts > 0.0:
			scuff = (grit - dull) * exp(-ts * 38.0) * minf(1.0, ts / 0.008)
		samples[i] = heel * lerpf(0.6, 1.0, weight) + scuff * lerpf(0.5, 0.3, weight)
	return _clip(_shape(samples, 1.0))


## Metal parts meeting: a magazine catch, a bolt. `pitch` in Hz sets the size
## of the part, `ring` how long it rings (s).
static func clack(pitch: float, ring := 0.05, seed_value := 5) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * (ring * 4.0 + 0.05)))
	var dull := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		dull = lerpf(dull, noise, 0.3)
		var strike := noise * exp(-t * 700.0) + dull * exp(-t * 120.0) * 0.6
		var metal := (sin(TAU * pitch * t) + sin(TAU * pitch * 1.71 * t) * 0.6
			+ sin(TAU * pitch * 2.63 * t) * 0.35) * exp(-t / ring)
		samples[i] = strike * 0.7 + metal * 0.35
	return _clip(_shape(samples, 1.0))


## One of the `RELOADS`: its strikes and scrapes laid down in order.
static func reload_sound(sound: String) -> AudioStreamWAV:
	var made: Dictionary = RELOADS[sound]
	var rng := RandomNumberGenerator.new()
	rng.seed = sound.hash()
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * made.length))
	for part: Dictionary in made.parts:
		var from := int(part.at * RATE)
		if part.kind == "strike":
			var knock_a := _pole(part.knock)
			var knock := 0.0
			var bright_low := 0.0
			var bright_a := _pole(3500.0)
			var phases := []
			for tone: float in part.tones:
				phases.append(rng.randf() * TAU)
			for i in range(from, samples.size()):
				var t := float(i - from) / RATE
				if t > part.ring * 9.0 + 0.06:
					break
				var noise := rng.randf_range(-1.0, 1.0)
				knock += knock_a * (noise - knock)
				bright_low += bright_a * (noise - bright_low)
				var metal := 0.0
				for n in part.tones.size():
					# The higher a part of the ring, the sooner it is gone.
					metal += sin(TAU * part.tones[n] * t + phases[n]) * exp(-t / (part.ring / (1.0 + n * 0.5))) / (1.0 + n * 0.4)
				samples[i] += part.level * (knock * exp(-t * 85.0) * 2.2
					+ (noise - bright_low) * exp(-t * 900.0) * part.snap
					+ metal * 0.3 * minf(1.0, t / 0.0004))
		else:
			var low := 0.0
			var high := 0.0
			var count := int(part.over * RATE)
			for i in range(from, mini(from + count, samples.size())):
				var along := float(i - from) / count
				var noise := rng.randf_range(-1.0, 1.0)
				# Faster as it goes when a spring drives it: brighter and louder.
				var speed := lerpf(1.0 - part.rise * 0.6, 1.0, along)
				high += _pole(part.high * speed) * (noise - high)
				low += _pole(part.low * speed) * (noise - low)
				# Grain: the surfaces catch and let go a few hundred times a second.
				var grain := 0.6 + 0.4 * sin(TAU * 310.0 * speed * float(i - from) / RATE)
				samples[i] += part.level * (high - low) * 3.0 * grain * speed * sin(PI * minf(1.0, along * 1.15))
	return _clip(_shape(samples, 1.2))


## A magazine sliding out of or into the gun, ending in a click.
static func magazine(inward: bool) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41 if inward else 43
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * 0.26))
	var rasp := 0.0
	var dull := 0.0
	var click_at := 0.13 if inward else 0.015
	var pitch := 1900.0 if inward else 1400.0
	for i in samples.size():
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		rasp = lerpf(rasp, noise, 0.5)
		dull = lerpf(dull, noise, 0.08)
		# The slide: a short scrape before (in) or after (out) the click.
		var slide_t := t if inward else t - 0.03
		var slide := 0.0
		if slide_t > 0.0 and slide_t < 0.12:
			slide = (rasp - dull) * sin(PI * slide_t / 0.12) * 0.25
		var tc := t - click_at
		var click := 0.0
		if tc > 0.0:
			click = (noise * exp(-tc * 600.0) * 0.8 + dull * exp(-tc * 90.0) * 1.5
				+ (sin(TAU * pitch * tc) + sin(TAU * pitch * 1.6 * tc) * 0.5) * exp(-tc * 45.0) * 0.3)
		samples[i] = slide + click * (1.0 if inward else 0.7)
	return _clip(_shape(samples, 1.0))


## A spent case ringing on the ground.
static func casing(variant: int) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * 0.35))
	var pitch := 3600.0 + variant * 420.0
	for i in samples.size():
		var t := float(i) / RATE
		var ring := 0.0
		# Two or three bounces, each quieter.
		for bounce: float in [0.0, 0.09, 0.15]:
			var tb := t - bounce
			if tb > 0.0:
				ring += (sin(TAU * pitch * tb) + sin(TAU * pitch * 1.52 * tb) * 0.5) \
					* exp(-tb * 60.0) * (1.0 - bounce * 4.0)
		samples[i] = ring * 0.4
	return _clip(samples)


## A bullet striking something hard nearby.
static func impact(variant: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 61 + variant
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * 0.25))
	var dull := 0.0
	var grit := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		dull = lerpf(dull, noise, 0.1)
		grit = lerpf(grit, noise, 0.6)
		samples[i] = grit * exp(-t * 220.0) * 0.8 + dull * exp(-t * 30.0) * 1.6 \
			+ (grit - dull) * exp(-t * 18.0) * 0.12
	return _clip(_shape(samples, 1.0))


static func tick() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * 0.05))
	for i in samples.size():
		var t := float(i) / RATE
		samples[i] = sin(TAU * 1500.0 * t) * exp(-t * 70.0) * 0.6
	return _clip(samples)


static func thud() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * 0.2))
	for i in samples.size():
		var t := float(i) / RATE
		samples[i] = sin(TAU * 70.0 * t) * exp(-t * 22.0)
	return _clip(samples)


## Cloth and webbing moving: for the weapon swap and getting into cover.
static func rustle() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * 0.3))
	var soft := 0.0
	var softer := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		soft = lerpf(soft, noise, 0.3)
		softer = lerpf(softer, noise, 0.05)
		samples[i] = (soft - softer) * sin(PI * t / 0.3) * (0.6 + 0.4 * sin(TAU * 14.0 * t)) * 0.5
	return _clip(samples)


## Brings the loudest sample to full level, then rounds off the peaks (as a
## microphone close to a gunshot does), which makes it denser and louder.
static func _shape(samples: PackedFloat32Array, drive: float) -> PackedFloat32Array:
	var peak := 0.0001
	for sample in samples:
		peak = maxf(peak, absf(sample))
	for i in samples.size():
		samples[i] = tanh(samples[i] / peak * drive) / tanh(drive)
	return samples


static func _clip(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	# A few milliseconds of fade so no clip ends on a click.
	var fade := mini(samples.size(), RATE / 100)
	for i in samples.size():
		var level := minf(1.0, float(samples.size() - i) / fade)
		data.encode_s16(i * 2, int(clampf(samples[i] * level, -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream
