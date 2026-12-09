extends Node

signal changed

var muted: bool = false
var volume: float = 0.85
var reduced_motion: bool = false
var high_contrast: bool = false


func to_dict() -> Dictionary:
	return {
		"muted": muted,
		"volume": volume,
		"reduced_motion": reduced_motion,
		"high_contrast": high_contrast,
	}


func apply_dict(data: Dictionary) -> void:
	if data.has("muted") and data["muted"] is bool:
		muted = data["muted"]
	if data.has("volume") and (data["volume"] is float or data["volume"] is int):
		volume = clampf(float(data["volume"]), 0.0, 1.0)
	if data.has("reduced_motion") and data["reduced_motion"] is bool:
		reduced_motion = data["reduced_motion"]
	if data.has("high_contrast") and data["high_contrast"] is bool:
		high_contrast = data["high_contrast"]
	changed.emit()


func set_muted(value: bool) -> void:
	muted = value
	changed.emit()


func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	changed.emit()


func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	changed.emit()


func set_high_contrast(value: bool) -> void:
	high_contrast = value
	changed.emit()
