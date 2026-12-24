extends Node
## Music, ambience and short sounds. Files come from audio/ and can be replaced one by one.

const TRACKS := ["music_morning", "music_evening"]
const PAUSE := 20.0                     # quiet time between two pieces
const EFFECTS := ["tap", "no", "buy", "double", "build", "coins", "ship_in", "ship_out", "book", "research", "chest", "stage"]
const VOICES := 6

var main
var _fx := {}
var _voices := []
var _music := AudioStreamPlayer.new()
var _sea := AudioStreamPlayer.new()
var _forest := AudioStreamPlayer.new()
var _track := 0
var _wait := 0.6
var _tap := false
var _busy := false                      # another sound was asked for in this frame
var _last := {}
var last_played := ""                   # for tests


func _ready() -> void:
	for bus in ["Music", "Sound"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for id in EFFECTS:
		_fx[id] = load("res://audio/%s.ogg" % id)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Sound"
		add_child(p)
		_voices.append(p)
	_music.bus = "Music"
	_music.finished.connect(func(): _wait = PAUSE)
	add_child(_music)
	for q in [[_sea, "amb_sea"], [_forest, "amb_forest"]]:
		var stream: AudioStreamOggVorbis = load("res://audio/%s.ogg" % q[1])
		stream.loop = true
		q[0].stream = stream
		q[0].bus = "Sound"
		q[0].volume_db = -60.0
		add_child(q[0])
		q[0].play()
	set_volumes()


## Called when the player moves a slider. 0 is silent, 1 is full.
func set_volumes() -> void:
	for q in [["Music", main.sim.s.music], ["Sound", main.sim.s.sound]]:
		var i := AudioServer.get_bus_index(q[0])
		AudioServer.set_bus_mute(i, q[1] < 0.01)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.0001, q[1] * q[1])))


## A click that stays silent when the same tap also causes a better sound.
func tap() -> void:
	_tap = true


func play(id: String, db := 0.0) -> void:
	_busy = true
	var now := Time.get_ticks_msec()
	if now - _last.get(id, -1000) < (60 if id in ["tap", "buy"] else 350):
		return
	_last[id] = now
	last_played = id
	var free: AudioStreamPlayer = _voices[0]
	for p in _voices:
		if not p.playing:
			free = p
			break
	_voices.erase(free)
	_voices.append(free)                # the oldest one is reused first
	free.stream = _fx[id]
	free.volume_db = db
	free.pitch_scale = randf_range(.97, 1.03) if id in ["tap", "buy", "coins", "book"] else 1.0
	free.play()


func _process(dt: float) -> void:
	if _tap and not _busy:
		play("tap")
	_tap = false
	_busy = false
	if not _music.playing:
		_wait -= dt
		if _wait <= 0:
			_music.stream = load("res://audio/%s.ogg" % TRACKS[_track])
			_music.play()
			_track = (_track + 1) % TRACKS.size()
			_wait = PAUSE
	# The sea is louder near the water, the birds near the trees.
	var sea: float = main.sea_share()
	var near := clampf((main.zoom - .8) * 4.0, 0, 5) - 5.0
	_sea.volume_db = move_toward(_sea.volume_db, linear_to_db(lerpf(.3, 1, sea)) + near, 30 * dt)
	_forest.volume_db = move_toward(_forest.volume_db, linear_to_db(lerpf(1, .12, sea)) + near, 30 * dt)
