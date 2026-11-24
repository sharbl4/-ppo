extends RefCounted

const RATE: int = 16000
const GUITAR_ROOTS: Array[float] = [82.41, 82.41, 98.0, 110.0, 98.0, 82.41, 73.42, 82.41]


static func clip(kind: StringName, duration: float, looped: bool = false) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 419
	var count: int = roundi(RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var noise: float = 0.0
	for i: int in count:
		var t: float = float(i) / RATE
		var white: float = rng.randf_range(-1, 1)
		noise = lerpf(noise, white, 0.065)
		var wave: float = 0.0
		match kind:
			&"bark":
				var pulse: float = fposmod(t, 0.25)
				var pitch: float = 164.0 - 320.0 * pulse
				wave = (sin(TAU * pitch * pulse) + noise * 2.5) * exp(-pulse * 22.0) * 0.37
			&"traffic", &"ride":
				var passby: float = pow(0.5 - cos(TAU * t / duration) * 0.5, 2)
				var motor: float = TAU * (55 * t + sin(t * TAU / duration) * 4)
				wave = (noise * 1.3 + sin(motor) * 0.14 + sin(motor * 2) * 0.05) * (0.17 + passby)
			&"guitars":
				var beat: float = t / duration * GUITAR_ROOTS.size()
				var age: float = fposmod(beat, 1.0) * duration / GUITAR_ROOTS.size()
				var phase: float = TAU * GUITAR_ROOTS[floori(beat)] * age
				var chord: float = sin(phase) + 0.54 * sin(phase * 1.5) + 0.25 * sin(phase * 3.0)
				wave = tanh(chord * 1.7) * minf(age * 130, 1) * exp(-age * 5.6) * 0.4 + noise * 0.18
			&"creak":
				wave = (sin(TAU * (260 * t - 128 * t * t)) * 0.31 + noise * 0.85) * exp(-4 * t)
			&"stage":
				var note: float = TAU * (375 * t - 74 * t * t)
				wave = (sin(note) * 0.38 + sin(note * 2) * 0.14 + noise * 0.27) * exp(-t * 6.5)
			&"bell":
				wave = (sin(TAU * 318 * t) * 0.55 + sin(TAU * 611 * t) * 0.22
					+ sin(TAU * 861 * t) * 0.14 + sin(TAU * 1241 * t) * 0.09) * exp(-t * 3.8)
			&"slam":
				wave = (sin(TAU * 84 * t) * 0.55 + noise * 1.7) * exp(-t * 13)
			&"ice":
				wave = (white * 0.56 + sin(TAU * 1640 * t) * 0.2) * exp(-t * 20)
		var envelope: float = minf(1, t * 125) * minf(1, (duration - t) * 14)
		pcm.encode_s16(i * 2, roundi(clampf(wave, -1, 1) * envelope * 18000))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = pcm
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count
	return stream
