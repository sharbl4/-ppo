extends SceneTree

## Генератор звуков-заглушек в духе sfxr: простые синтезированные .wav
## (16 бит, моно, 22050 Гц). Одноразовый: запускается, когда меняешь список ниже,
## файлы коммитятся. Настоящие звуки потом просто кладутся поверх с тем же именем.
##   timeout 90 <godot> --headless --path . -s tools/generators/make_sfx.gd
## Только некоторые звуки (остальные файлы не трогаются — например, уже настоящие):
##   timeout 90 <godot> --headless --path . -s tools/generators/make_sfx.gd -- tally new_record
## Потом открыть проект в редакторе (или --editor --quit), чтобы появились .import.
## Каждый звук — словарь параметров (см. synth). Случайность с постоянным seed:
## повторный запуск даёт те же файлы.

const RATE: int = 22050
const OUT_DIR: String = "res://assets/sounds/sfx/"

# wave: square (квадрат), saw (пила), sine (синус), noise (шум)
# freq / freq_end: частота в начале и в конце (Гц), между ними — плавный свип
# notes: вместо свипа — ноты по очереди [частота, ...], каждая length / число нот
# length: длина, с; attack / decay: нарастание и затухание, с
# duty: скважность квадрата (0.5 — ровный); vibrato: глубина (доля), vibrato_speed: Гц
# lowpass: 0..1, сглаживание (больше — глуше); volume: громкость 0..1
const SOUNDS: Dictionary = {
	"jump": {"wave": "square", "freq": 300.0, "freq_end": 620.0, "length": 0.16,
			"attack": 0.0, "decay": 0.1, "duty": 0.5, "volume": 0.45},
	"land": {"wave": "noise", "freq": 900.0, "freq_end": 250.0, "length": 0.09,
			"attack": 0.0, "decay": 0.08, "lowpass": 0.6, "volume": 0.55},
	"step": {"wave": "noise", "freq": 1400.0, "freq_end": 900.0, "length": 0.05,
			"attack": 0.0, "decay": 0.04, "lowpass": 0.75, "volume": 0.3},
	"token": {"wave": "square", "notes": [988.0, 1319.0], "length": 0.2,
			"attack": 0.0, "decay": 0.12, "duty": 0.5, "volume": 0.4},
	"bonus_bird": {"wave": "square", "notes": [523.0, 659.0, 784.0, 1047.0], "length": 0.42,
			"attack": 0.0, "decay": 0.15, "duty": 0.25, "vibrato": 0.02, "vibrato_speed": 12.0, "volume": 0.4},
	"bonus_coffee": {"wave": "saw", "freq": 220.0, "freq_end": 880.0, "length": 0.32,
			"attack": 0.01, "decay": 0.12, "vibrato": 0.04, "vibrato_speed": 18.0, "lowpass": 0.3, "volume": 0.4},
	"stomp": {"wave": "square", "freq": 480.0, "freq_end": 110.0, "length": 0.13,
			"attack": 0.0, "decay": 0.1, "duty": 0.5, "volume": 0.5},
	"scooter_break": {"wave": "noise", "freq": 3200.0, "freq_end": 260.0, "length": 0.38,
			"attack": 0.0, "decay": 0.32, "vibrato": 0.25, "vibrato_speed": 40.0, "lowpass": 0.15, "volume": 0.6},
	"hurt": {"wave": "saw", "freq": 420.0, "freq_end": 140.0, "length": 0.3,
			"attack": 0.0, "decay": 0.2, "vibrato": 0.08, "vibrato_speed": 25.0, "lowpass": 0.2, "volume": 0.5},
	"fall": {"wave": "sine", "freq": 900.0, "freq_end": 120.0, "length": 0.6,
			"attack": 0.01, "decay": 0.25, "vibrato": 0.03, "vibrato_speed": 8.0, "volume": 0.5},
	"checkpoint": {"wave": "sine", "notes": [523.0, 784.0, 1047.0], "length": 0.36,
			"attack": 0.0, "decay": 0.15, "volume": 0.5},
	"finish": {"wave": "square", "notes": [523.0, 659.0, 784.0, 1047.0, 1047.0], "length": 0.6,
			"attack": 0.0, "decay": 0.2, "duty": 0.5, "volume": 0.4},
	"click": {"wave": "square", "freq": 1200.0, "freq_end": 1100.0, "length": 0.035,
			"attack": 0.0, "decay": 0.025, "duty": 0.5, "volume": 0.3},
	"stepanych": {"wave": "saw", "freq": 180.0, "freq_end": 330.0, "length": 0.16,
			"attack": 0.01, "decay": 0.08, "lowpass": 0.45, "volume": 0.5},
	"tally": {"wave": "square", "freq": 880.0, "freq_end": 990.0, "length": 0.07,
			"attack": 0.0, "decay": 0.05, "duty": 0.25, "volume": 0.35},
	"new_record": {"wave": "square", "notes": [784.0, 988.0, 1175.0, 1568.0, 1568.0, 1568.0], "length": 0.6,
			"attack": 0.0, "decay": 0.25, "duty": 0.25, "vibrato": 0.015, "vibrato_speed": 10.0, "volume": 0.45},
	# Интерфейс (имена — UiTokens.SOUND_*): мягкие, короткие, не надоедают
	"ui_focus": {"wave": "sine", "freq": 1500.0, "freq_end": 1600.0, "length": 0.03,
			"attack": 0.0, "decay": 0.025, "volume": 0.18},
	"ui_press": {"wave": "sine", "freq": 520.0, "freq_end": 880.0, "length": 0.07,
			"attack": 0.0, "decay": 0.05, "volume": 0.4},
	"ui_back": {"wave": "sine", "freq": 760.0, "freq_end": 430.0, "length": 0.08,
			"attack": 0.0, "decay": 0.06, "volume": 0.38},
	"ui_open": {"wave": "noise", "freq": 500.0, "freq_end": 2400.0, "length": 0.18,
			"attack": 0.04, "decay": 0.12, "lowpass": 0.7, "volume": 0.25},
	"ui_close": {"wave": "noise", "freq": 2200.0, "freq_end": 450.0, "length": 0.16,
			"attack": 0.02, "decay": 0.12, "lowpass": 0.7, "volume": 0.25},
	"ui_toggle": {"wave": "square", "notes": [660.0, 990.0], "length": 0.06,
			"attack": 0.0, "decay": 0.04, "duty": 0.25, "lowpass": 0.4, "volume": 0.25},
	"ui_tick": {"wave": "sine", "freq": 1800.0, "freq_end": 1800.0, "length": 0.018,
			"attack": 0.0, "decay": 0.015, "volume": 0.2},
	"ui_success": {"wave": "sine", "notes": [784.0, 1175.0], "length": 0.22,
			"attack": 0.0, "decay": 0.12, "volume": 0.4},
	"ui_error": {"wave": "saw", "freq": 220.0, "freq_end": 160.0, "length": 0.18,
			"attack": 0.0, "decay": 0.1, "vibrato": 0.06, "vibrato_speed": 30.0, "lowpass": 0.5, "volume": 0.35},
	"ui_purchase": {"wave": "square", "notes": [1047.0, 1319.0, 1568.0, 2093.0], "length": 0.34,
			"attack": 0.0, "decay": 0.14, "duty": 0.25, "lowpass": 0.2, "volume": 0.35},
}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	# Имена после «--» — делаем только их, иначе все
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for sound_name: String in only:
		if not SOUNDS.has(sound_name):
			print("Нет такого звука: ", sound_name)
			quit(1)
			return
	var made: int = 0
	# seed — номер звука в списке: один и тот же звук всегда получается одинаковым
	var seed_value: int = 1
	for sound_name: String in SOUNDS:
		if only.is_empty() or sound_name in only:
			var data: PackedByteArray = synth(SOUNDS[sound_name], seed_value)
			save_wav(OUT_DIR + sound_name + ".wav", data)
			print("  %s.wav — %.2f с" % [sound_name, SOUNDS[sound_name]["length"]])
			made += 1
		seed_value += 1
	print("Готово: ", made, " звуков в ", OUT_DIR)
	quit(0)


## Синтез одного звука: 16-битные отсчёты (little-endian)
func synth(p: Dictionary, seed_value: int) -> PackedByteArray:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var length: float = p["length"]
	var count: int = int(length * RATE)
	var wave: String = p["wave"]
	var attack: float = p.get("attack", 0.0)
	var decay: float = p.get("decay", length)
	var duty: float = p.get("duty", 0.5)
	var vibrato: float = p.get("vibrato", 0.0)
	var vibrato_speed: float = p.get("vibrato_speed", 0.0)
	var lowpass: float = p.get("lowpass", 0.0)
	var volume: float = p.get("volume", 0.5)
	var notes: Array = p.get("notes", [])
	var phase: float = 0.0
	var noise_value: float = 0.0
	var smooth: float = 0.0
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t: float = float(i) / RATE
		var progress: float = t / length
		# Частота: нота по очереди или плавный свип (по экспоненте — на слух ровно)
		var freq: float
		if not notes.is_empty():
			freq = notes[mini(int(progress * notes.size()), notes.size() - 1)]
		else:
			freq = p["freq"] * pow(p["freq_end"] / p["freq"], progress)
		freq *= 1.0 + vibrato * sin(TAU * vibrato_speed * t)
		var old_phase: float = phase
		phase = fmod(phase + freq / RATE, 1.0)
		var value: float
		match wave:
			"square":
				value = 1.0 if phase < duty else -1.0
			"saw":
				value = phase * 2.0 - 1.0
			"sine":
				value = sin(TAU * phase)
			_:
				# Шум: новое случайное значение на каждой половине периода
				if phase < old_phase or fmod(phase, 0.5) < fmod(old_phase, 0.5):
					noise_value = rng.randf_range(-1.0, 1.0)
				value = noise_value
		# Сглаживание (простой фильтр низких частот)
		smooth = lerpf(value, smooth, lowpass)
		# Огибающая: нарастание, держим, затухание к нулю
		var envelope: float = 1.0
		if attack > 0.0 and t < attack:
			envelope = t / attack
		elif t > length - decay:
			envelope = clampf((length - t) / decay, 0.0, 1.0)
			envelope *= envelope
		var sample: int = clampi(int(smooth * envelope * volume * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, sample)
	return data


## Записать моно 16 бит PCM в .wav
func save_wav(path: String, data: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer("RIFF".to_ascii_buffer())
	file.store_32(36 + data.size())
	file.store_buffer("WAVE".to_ascii_buffer())
	file.store_buffer("fmt ".to_ascii_buffer())
	file.store_32(16)          # размер блока fmt
	file.store_16(1)           # PCM
	file.store_16(1)           # моно
	file.store_32(RATE)
	file.store_32(RATE * 2)    # байт в секунду
	file.store_16(2)           # байт на отсчёт
	file.store_16(16)          # бит на отсчёт
	file.store_buffer("data".to_ascii_buffer())
	file.store_32(data.size())
	file.store_buffer(data)
	file.close()
