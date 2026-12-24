extends Node
## Settings and the unfinished voyage, kept in local files. Autoloaded as Store.

const Game := preload("res://engine/game.gd")

## Tests point this somewhere else so they never touch a real save.
var folder := "user://"

var music := 0.7
var effects := 0.8
var vibration := true
var fast := false
var last_level := 0
## Show the hand by number instead of by suit.
var by_number := false
var wins: Array = [0, 0, 0]
var voyages: Array = [0, 0, 0]
## Most beasts beaten in one voyage on each level, or -1 if not known.
var best: Array = [-1, -1, -1]
## The last voyage recorded beat an earlier one.
var new_best := false


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	var d := _read("settings.json")
	music = clampf(_num(d, "music", music), 0, 1)
	effects = clampf(_num(d, "effects", effects), 0, 1)
	vibration = bool(d.get("vibration", vibration))
	fast = bool(d.get("fast", fast))
	last_level = clampi(int(_num(d, "last_level", last_level)), 0, 2)
	by_number = bool(d.get("by_number", by_number))
	for key in ["wins", "voyages", "best"]:
		var got: Variant = d.get(key)
		if got is Array and got.size() == 3:
			for i in 3:
				if got[i] is float:
					(get(key) as Array)[i] = maxi(-1 if key == "best" else 0, int(got[i]))
	# Before 1.3.0 only wins were counted, and a win is all twelve.
	for i in 3:
		if wins[i] > 0:
			best[i] = 12


func save_settings() -> void:
	_write("settings.json", {"music": music, "effects": effects, "vibration": vibration,
		"fast": fast, "last_level": last_level, "by_number": by_number,
		"wins": wins, "voyages": voyages, "best": best})


func save_run(g: Game) -> void:
	if g.is_over():
		clear_run()
	else:
		_write("voyage.json", g.to_dict())


## The unfinished voyage, or null.
func load_run() -> Game:
	var d := _read("voyage.json")
	if d.is_empty():
		return null
	var g := Game.new()
	return g if g.from_dict(d) and not g.is_over() else null


func clear_run() -> void:
	if FileAccess.file_exists(folder + "voyage.json"):
		DirAccess.remove_absolute(folder + "voyage.json")


func record(g: Game) -> void:
	var beaten := 12 if g.phase == Game.Phase.WON else g.tide
	new_best = best[g.difficulty] >= 0 and beaten > best[g.difficulty]
	best[g.difficulty] = maxi(best[g.difficulty], beaten)
	voyages[g.difficulty] += 1
	if g.phase == Game.Phase.WON:
		wins[g.difficulty] += 1
	save_settings()


func buzz(ms: int) -> void:
	if vibration and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


func _num(d: Dictionary, key: String, fallback: float) -> float:
	var v: Variant = d.get(key)
	return float(v) if v is float or v is int else fallback


func _read(file: String) -> Dictionary:
	if not FileAccess.file_exists(folder + file):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(folder + file)) != OK or not json.data is Dictionary:
		return {}
	return json.data


## Written beside the old file first, so a crash can't leave half a save.
func _write(file: String, d: Dictionary) -> void:
	var f := FileAccess.open(folder + file + ".new", FileAccess.WRITE)
	if f == null:
		push_warning("Could not save %s" % file)
		return
	f.store_string(JSON.stringify(d))
	f.close()
	DirAccess.rename_absolute(folder + file + ".new", folder + file)
