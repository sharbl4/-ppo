extends RefCounted

static func clip(kind: StringName) -> AudioStreamWAV:
	const RATE: int = 16000
	var duration: float = 2.35
	var notes: Array[int] = [40, 40, 43, 46, 45, 43, 40, 38]
	if kind == &"keys" or kind == &"pigeon":
		duration = 0.78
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
	return stream
