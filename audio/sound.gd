extends Node
## Music and sound effects. Autoloaded as Sound.

const TRACKS := {
	"menu": preload("res://audio/menu.wav"),
	"battle": preload("res://audio/battle.wav"),
	"abyss": preload("res://audio/abyss.wav"),
}
const EFFECTS := {
	"tap": preload("res://audio/tap.wav"), "deal": preload("res://audio/deal.wav"),
	"throw": preload("res://audio/throw.wav"), "hit": preload("res://audio/hit.wav"),
	"bighit": preload("res://audio/bighit.wav"), "lamp": preload("res://audio/lamp.wav"),
	"anchor": preload("res://audio/anchor.wav"), "bell": preload("res://audio/bell.wav"),
	"roar": preload("res://audio/roar.wav"), "strike": preload("res://audio/strike.wav"),
	"tame": preload("res://audio/tame.wav"), "beacon": preload("res://audio/beacon.wav"),
	"sink": preload("res://audio/sink.wav"), "arrive": preload("res://audio/arrive.wav"),
	"win": preload("res://audio/win.wav"), "lose": preload("res://audio/lose.wav"),
}

var track := ""
var _music: AudioStreamPlayer
var _old: AudioStreamPlayer
var _fade: Tween
var _pool: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Each piece of music fades on a bus of its own. Changing a player's volume every
	# frame can crash the engine's sound thread (seen in tests at thousands of frames
	# a second).
	for bus in ["Music", "Effects", "MusicA", "MusicB"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
		if bus.length() == 6:
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Music")
	for key: String in TRACKS:
		var s: AudioStreamWAV = TRACKS[key]
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(round(s.get_length() * s.mix_rate))
	_music = _player("MusicA")
	_old = _player("MusicB")
	for i in 10:
		_pool.append(_player("Effects"))
	apply_volume()


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func apply_volume() -> void:
	for pair: Array in [["Music", Store.music * 0.8], ["Effects", Store.effects]]:
		var bus := AudioServer.get_bus_index(pair[0])
		AudioServer.set_bus_mute(bus, pair[1] < 0.01)
		# Squared, so the slider feels even to the ear.
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.0001, pair[1] * pair[1])))


func play(effect: String, pitch := 1.0) -> void:
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = EFFECTS[effect]
	p.pitch_scale = pitch
	p.play()


## Crossfades to another piece; "" fades to silence.
func music(name_: String) -> void:
	if name_ == track:
		return
	track = name_
	var gone := _music
	_music = _old
	_old = gone
	if _fade:
		_fade.kill()   # or it would stop the new piece as it ends
	_fade = create_tween().set_parallel()
	_fade.tween_method(_loud.bind(_old.bus), _volume(_old.bus), -50.0, 1.2)
	if name_ != "":
		_music.stream = TRACKS[name_]
		_loud(-30.0, _music.bus)
		_music.play()
		_fade.tween_method(_loud.bind(_music.bus), -30.0, 0.0, 0.9)
	_fade.chain().tween_callback(gone.stop)


func _loud(db: float, bus: StringName) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), db)


func _volume(bus: StringName) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


func _notification(what: int) -> void:
	if _music == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_music.stream_paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_music.stream_paused = false
