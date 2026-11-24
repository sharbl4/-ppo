extends RefCounted

static func clip(kind: StringName) -> AudioStreamWAV:
	const RATE: int = 16000
	var duration: float = 2.35
	var looped: bool = kind in [&"hum", &"fan", &"porch"]
	var notes: Array[int] = [40, 40, 43, 46, 45, 43, 40, 38]
	if kind == &"keys" or kind == &"pigeon":
		duration = 0.78
	elif kind in [&"bell", &"brake", &"doors", &"magpie", &"tin", &"whistle"]:
		duration = 0.63
	elif looped:
		duration = 2.0
	elif kind in [&"chalk", &"tangent", &"left", &"right", &"reader"]:
		duration = 0.36 if kind != &"reader" else 0.15
	var count: int = roundi(duration * RATE)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(count * 2)
	var noise: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 707
	for i: int in count:
		var t: float = float(i) / RATE
		noise = lerpf(noise, rng.randf_range(-1, 1), 0.075)
		var sample: float = 0.0
		match kind:
			&"hum", &"fan", &"porch":
				var base: float = 100.0 if kind == &"hum" else (66.0 if kind == &"fan" else 38.0)
				sample = sin(TAU * base * t) * 0.17 + sin(TAU * base * 2 * t) * 0.04
				sample += noise * (0.2 if kind == &"hum" else 0.65)
			&"whistle":
				sample = sin(TAU * (2460 * t + 490 * t * t)) * maxf(0, sin(TAU * 3.2 * t)) * 0.49
			&"murmur":
				var pulse: float = pow(maxf(0.0, sin(TAU * t * 3.3) * sin(TAU * t * 0.81)), 1.5)
				var voice: float = TAU * (109.0 * t + sin(t * 10.0) * 0.10)
				sample = (sin(voice) * 0.32 + sin(voice * 3.0) * 0.08 + noise * 0.25) * pulse
			&"reader": sample = sin(TAU * 1110.0 * t) * exp(-13 * t) * 0.7
			&"chalk": sample = (sin(TAU * 1830.0 * t) * 0.24 + noise * 2.3) * exp(-5 * t)
			&"tangent": sample = (noise * 1.5 + sin(TAU * (810.0 * t - 480.0 * t * t)) * 0.4) * exp(-7 * t)
			&"left", &"right":
				var high: bool = (kind == &"left") == (t >= 0.13)
				sample = sin(TAU * (760.0 if high else 420.0) * t) * (0.47 if t < 0.09 or t >= 0.13 else 0.0)
			&"bell":
				sample = sin(TAU * (801.0 if t < 0.16 else 644.0) * t) * (0.38 if t < 0.33 else 0.0)
			&"brake":
				sample = noise * sin(PI * t / duration) * 0.9 + sin(TAU * (134 * t - 57 * t * t)) * 0.17
			&"doors":
				sample = noise * exp(-t * 4) * 1.25 + sin(TAU * (91 * t - 13 * t * t)) * exp(-t * 8) * 0.22
			&"magpie":
				sample = (noise * 0.7 + sin(TAU * 1170 * t) * 0.26) * maxf(0, sin(TAU * 7 * t))
			&"tin":
				sample = sin(TAU * 706 * t) * exp(-t * 12) * 0.38 + sin(TAU * 1329 * t) * exp(-t * 24) * 0.22
			&"water":
				var wave: float = 0.35 + 0.30 * sin(t * TAU * 1.25) + 0.13 * sin(t * TAU * 2.1)
				sample = noise * wave * 2.1 + sin(TAU * 67 * t) * 0.1 * wave
			&"riff":
				var note: int = mini(floori(t * 3.5), notes.size() - 1)
				var elapsed: float = t - float(note) / 3.5
				var hz: float = 440.0 * pow(2.0, (notes[note] - 69.0) / 12.0)
				var phase: float = TAU * hz * elapsed
				sample = tanh(2.5 * (sin(phase) + 0.58 * sin(phase * 1.5) + 0.29 * sin(phase * 3.0) + noise * 0.65)) * exp(-elapsed * 6)
			&"pigeon":
				sample = sin(TAU * (164 * t + 23 * t * t)) * pow(maxf(0.0, sin(t * TAU * 3.1)), 2.0) * 0.45 + noise * 0.23
			&"keys":
				for strike: int in 3:
					var age: float = t - strike * 0.11
					if age > 0:
						sample += (sin(age * TAU * (1780 + strike * 170)) + 0.5 * sin(age * TAU * 2731)) * exp(-age * 27) * 0.27
		var envelope: float = minf(1.0, t * 95) * minf(1.0, (duration - t) * 12)
		pcm.encode_s16(i * 2, roundi(clampf(sample, -1, 1) * 13400 * envelope))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = pcm
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count
	return stream
