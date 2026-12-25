extends Node
## Settings and the unfinished voyage, kept in local files. Autoloaded as Store.

const Game := preload("res://engine/game.gd")
const Challenge := preload("res://engine/challenge.gd")

const RECENT := 5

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
## Give each new game a random challenge, how often each one was done, and the last
## few that came up, so the next one is different.
var challenges := false
var done := {}
var recent: Array = []
## The last voyage recorded beat an earlier one.
var new_best := false
## Saving doesn't work here, so a game is lost when the player closes it.
var trouble := false
var _lasting := true
var _run := {}   # the game as last saved, in case the file couldn't be written


func _ready() -> void:
	# A browser can refuse to keep anything
	_lasting = not OS.has_feature("web") or OS.is_userfs_persistent()
	trouble = not _lasting
	load_settings()


func load_settings() -> void:
	var d := _read("settings.json")
	music = clampf(_num(d, "music", music), 0, 1)
	effects = clampf(_num(d, "effects", effects), 0, 1)
	for key in ["vibration", "fast", "by_number", "challenges"]:
		if d.get(key) is bool:
			set(key, d[key])
	last_level = clampi(int(_num(d, "last_level", last_level)), 0, 2)
	for key in ["wins", "voyages", "best"]:
		var got: Variant = d.get(key)
		if got is Array and got.size() == 3:
			for i in 3:
				if got[i] is float:
					(get(key) as Array)[i] = maxi(-1 if key == "best" else 0, int(got[i]))
	if d.get("done") is Dictionary:
		for id: String in Challenge.ALL:
			var times: float = _num(d.done, id, 0)
			if times >= 1:
				done[id] = int(times)
	if d.get("recent") is Array:
		recent = (d.recent as Array).filter(func(id: Variant) -> bool: return id is String and Challenge.ALL.has(id)).slice(-RECENT)
	# Before 1.3.0 only wins were counted, and a win is all twelve.
	for i in 3:
		if wins[i] > 0:
			best[i] = 12


func save_settings() -> void:
	_write("settings.json", {"music": music, "effects": effects, "vibration": vibration,
		"fast": fast, "last_level": last_level, "by_number": by_number,
		"wins": wins, "voyages": voyages, "best": best,
		"challenges": challenges, "done": done, "recent": recent})


func challenge_begun(id: String) -> void:
	recent.append(id)
	recent = recent.slice(-RECENT)
	save_settings()


func challenge_done(id: String) -> void:
	done[id] = done.get(id, 0) + 1
	save_settings()


func save_run(g: Game) -> void:
	if g.is_over():
		clear_run()
	else:
		_run = g.to_dict()
		_write("voyage.json", _run)


## The unfinished voyage, or null.
func load_run() -> Game:
	var d := _run if trouble and not _run.is_empty() else _read("voyage.json")
	if d.is_empty():
		return null
	var g := Game.new()
	return g if g.from_dict(d) and not g.is_over() else null


func clear_run() -> void:
	_run = {}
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
	var done := false
	var f := FileAccess.open(folder + file + ".new", FileAccess.WRITE)
	if f:
		done = f.store_string(JSON.stringify(d))
		f.flush()
		done = done and f.get_error() == OK
		f.close()
		done = done and DirAccess.rename_absolute(folder + file + ".new", folder + file) == OK
	trouble = not (done and _lasting)
	if not done:
		push_warning("Could not save %s" % file)
