class_name LevelResultRouter
extends RefCounted


static func text_keys(level_id: String, success: bool, failure_kind: String = "") -> Dictionary:
	if level_id == "polite_chain":
		if success:
			return {
				"title": "result_chain_success_title",
				"sub": "result_chain_success_sub",
				"timed": true
			}
		if failure_kind == "spill":
			return {
				"title": "result_chain_failure_title",
				"sub": "result_chain_spill_sub",
				"timed": false
			}
		return {
			"title": "result_chain_timeout_title", "sub": "result_chain_timeout_sub", "timed": false
		}
	if level_id == "special_delivery":
		if success:
			return {
				"title": "result_delivery_success_title",
				"sub": "result_delivery_success_sub",
				"timed": true
			}
		return {
			"title": "result_delivery_timeout_title",
			"sub": "result_delivery_timeout_sub",
			"timed": false
		}
	if success:
		return {"title": "result_success_title", "sub": "result_success_sub", "timed": true}
	return {"title": "result_timeout_title", "sub": "result_timeout_sub", "timed": false}
