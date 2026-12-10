class_name FreeBuildTransfer
extends RefCounted

const MAX_JSON_BYTES: int = 256 * 1024


static func export_layout(layout: LayoutData) -> String:
	if layout == null or layout.level_id != "free_build":
		return ""
	return JSON.stringify(layout.to_dict(), "  ")


static func validate_import(raw: String, level: LevelData) -> Dictionary:
	if raw.to_utf8_buffer().size() > MAX_JSON_BYTES:
		return {"ok": false, "error_key": "err_import_too_large", "layout": null}
	if level == null or level.level_id != "free_build":
		return {"ok": false, "error_key": "err_level_mismatch", "layout": null}
	return LayoutData.validate(raw, level)
