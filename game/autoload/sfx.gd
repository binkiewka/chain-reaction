extends Node

var _players: Dictionary = {}
var _streams: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_sound("bell", "res://audio/bell.wav")
	_load_sound("place", "res://audio/place.wav")
	_load_sound("click", "res://audio/click.wav")
	_load_sound("fail", "res://audio/fail.wav")


func _load_sound(sound_name: String, path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var stream: Resource = ResourceLoader.load(path)
	if stream is AudioStream:
		_streams[sound_name] = stream
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.stream = stream
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_players[sound_name] = player


func play(sound_name: String) -> void:
	if Settings.muted or Settings.volume <= 0.001:
		return
	if not _players.has(sound_name):
		return
	var player: AudioStreamPlayer = _players[sound_name]
	player.volume_db = linear_to_db(Settings.volume)
	player.play()
