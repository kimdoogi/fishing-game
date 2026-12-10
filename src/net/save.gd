extends RefCounted
## The crew's logbook, kept only on the host's PC (docs/design/multiplayer.md §6).
## user://saves/slot_<n>.json — on Windows %APPDATA%\Godot\app_userdata\Manseon\saves.
## Written to a temp file first and then renamed, so a crash mid-write never
## leaves a broken save.

const DIR := "user://saves/"
const SLOTS := 3


static func path(slot: int) -> String:
	return DIR + "slot_%d.json" % slot


static func exists(slot: int) -> bool:
	return FileAccess.file_exists(path(slot))


static func write(slot: int, data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	var tmp := path(slot) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("save: cannot write %s (%s)" % [tmp, FileAccess.get_open_error()])
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	var dir := DirAccess.open(DIR)
	if dir.file_exists(path(slot).get_file()):
		dir.remove(path(slot).get_file())
	return dir.rename(tmp.get_file(), path(slot).get_file()) == OK


static func read(slot: int) -> Dictionary:
	if not exists(slot):
		return {}
	var text := FileAccess.get_file_as_string(path(slot))
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	push_warning("save: slot %d is not valid JSON" % slot)
	return {}


static func remove(slot: int) -> void:
	if exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path(slot)))


## For the title screen: what is in a slot, without loading it.
static func summary(slot: int) -> Dictionary:
	var d := read(slot)
	if d.is_empty():
		return {}
	var crew: Dictionary = d.get("crew", {})
	return {
		"saved_at": d.get("saved_at", ""), "play_secs": int(d.get("play_secs", 0)),
		"money": int(crew.get("money", 0)), "boat": crew.get("boat", ""),
		"species": crew.get("dex", {}).size(), "crew": d.get("players", {}).size(),
	}


## The most recently written slot, or -1.
static func latest() -> int:
	var best := -1
	var best_t := ""
	for i in SLOTS:
		var s := summary(i)
		if not s.is_empty() and String(s["saved_at"]) > best_t:
			best_t = s["saved_at"]
			best = i
	return best
