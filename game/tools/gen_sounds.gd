extends SceneTree


func _initialize() -> void:
	call_deferred("_generate_all")


func _generate_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://audio"))
	_write_wav("res://audio/bell.wav", _make_bell(1.4, 22050))
	_write_wav("res://audio/place.wav", _make_place(0.11, 22050))
	_write_wav("res://audio/click.wav", _make_click(0.06, 22050))
	_write_wav("res://audio/fail.wav", _make_fail(0.32, 22050))
	print("Generated audio WAVs in res://audio/")
	quit(0)


func _write_wav(path: String, samples: PackedByteArray, rate: int = 22050) -> void:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = samples
	wav.save_to_wav(path)


func _encode_pcm16(floats: PackedFloat32Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(floats.size() * 2)
	for i: int in range(floats.size()):
		var clamped: float = clampf(floats[i], -0.98, 0.98)
		var sample: int = int(roundf(clamped * 32767.0))
		bytes.encode_s16(i * 2, sample)
	return bytes


func _make_bell(duration: float, rate: int) -> PackedByteArray:
	var count: int = int(duration * float(rate))
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(rate)
		var strike: float = minf(1.0, t / 0.004)
		var s1: float = sin(TAU * 880.0 * t) * exp(-t * 3.2) * 0.45
		var s2: float = sin(TAU * 1320.0 * t) * exp(-t * 4.4) * 0.30
		var s3: float = sin(TAU * 2200.0 * t) * exp(-t * 6.5) * 0.22
		var s4: float = sin(TAU * 3520.0 * t) * exp(-t * 11.0) * 0.12
		buf[i] = strike * (s1 + s2 + s3 + s4)
	return _encode_pcm16(buf)


func _make_place(duration: float, rate: int) -> PackedByteArray:
	var count: int = int(duration * float(rate))
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(rate)
		var env: float = exp(-t * 38.0)
		var tone: float = sin(TAU * 260.0 * t) * 0.4 + sin(TAU * 520.0 * t) * 0.3
		buf[i] = env * tone
	return _encode_pcm16(buf)


func _make_click(duration: float, rate: int) -> PackedByteArray:
	var count: int = int(duration * float(rate))
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(rate)
		var env: float = exp(-t * 65.0)
		buf[i] = env * sin(TAU * 720.0 * t) * 0.45
	return _encode_pcm16(buf)


func _make_fail(duration: float, rate: int) -> PackedByteArray:
	var count: int = int(duration * float(rate))
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(rate)
		var env: float = exp(-t * 10.0) * minf(1.0, t / 0.008)
		var freq: float = lerpf(160.0, 95.0, minf(1.0, t / duration))
		buf[i] = env * (sin(TAU * freq * t) * 0.45 + sin(TAU * freq * 0.5 * t) * 0.25)
	return _encode_pcm16(buf)
