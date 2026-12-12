extends Node
## Music and one-shot sounds for the whole game (autoload "AudioManager").
##
## Music has moods. Each mood is a playlist of jazz tracks that plays through in order and loops:
## - "lounge": chill casino jazz, for the hub and the quiet moments between fights;
## - "combat": hot swing, for when the fighting starts.
## `set_mood()` crossfades from one mood to the other; levels call it as fights start and end.

## Paths, loaded the first time a mood plays.
const MOODS := {
	&"lounge": [
		"res://assets/audio/music/lounge_lobby_time.ogg",
		"res://assets/audio/music/lounge_bossa_antigua.ogg",
	],
	&"combat": [
		"res://assets/audio/music/combat_hot_swing.ogg",
		"res://assets/audio/music/combat_fast_talkin.ogg",
	],
}
## Loudness of each mood, in dB (the tracks are normalised to the same level; combat sits a little hotter).
const MOOD_VOLUME := {&"lounge": -19.0, &"combat": -16.0}
const SILENT_DB := -60.0
const FADE_TIME := 1.6
## Loudness of a single song from play_music() (the menus).
const SONG_VOLUME := -20.0

var mood: StringName = &""

## Volume sliders (Settings, in the pause menu and the main menu): 0..1 for each bus of default_bus_layout.tres.
## Saved to user://settings.cfg.
const VOLUME_BUSES := [&"Master", &"Music", &"SFX"]
const SETTINGS_PATH := "user://settings.cfg"
var volumes := {&"Master": 1.0, &"Music": 0.8, &"SFX": 1.0}

var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _track := {}
var _fade: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_volumes()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"Music"
		p.volume_db = SILENT_DB
		p.finished.connect(_on_track_finished.bind(p))
		add_child(p)
		_players.append(p)


## Plays one song (looped by its own import settings). If that song is already playing, it keeps going.
func play_music(stream: AudioStream) -> void:
	if _players[_active].stream == stream and _players[_active].playing:
		return
	mood = &""
	_crossfade_to(stream, SONG_VOLUME, 0.6)


## Crossfades to a mood's playlist ("lounge" or "combat"). Asking for the mood already playing does nothing,
## so levels can call it every time a fight starts or ends.
func set_mood(new_mood: StringName, fade_time := FADE_TIME) -> void:
	if new_mood == mood and _players[_active].playing:
		return
	mood = new_mood
	var list: Array = MOODS[new_mood]
	var index: int = _track.get(new_mood, 0) % list.size()
	_crossfade_to(load(list[index]), MOOD_VOLUME[new_mood], fade_time)


## Fades all music out.
func stop_music(fade_time := FADE_TIME) -> void:
	mood = &""
	_crossfade_to(null, SILENT_DB, fade_time)


func _crossfade_to(stream: AudioStream, volume_db: float, fade_time: float) -> void:
	var old := _players[_active]
	_active = 1 - _active
	var new := _players[_active]
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel()
	if stream:
		new.stream = stream
		new.volume_db = SILENT_DB
		new.play()
		_fade.tween_property(new, "volume_db", volume_db, fade_time).set_trans(Tween.TRANS_SINE)
	else:
		new.stop()
	if old.playing:
		_fade.tween_property(old, "volume_db", SILENT_DB, fade_time).set_trans(Tween.TRANS_SINE)
		_fade.chain().tween_callback(old.stop)


func _on_track_finished(player: AudioStreamPlayer) -> void:
	if player != _players[_active]:
		return
	if mood == &"":
		player.play()  # a single song loops
		return
	var list: Array = MOODS[mood]
	_track[mood] = (_track.get(mood, 0) + 1) % list.size()
	player.stream = load(list[_track[mood]])
	player.play()


const SFX = {
	"health_pickup": preload("res://assets/audio/sfx/HealthPickup.mp3"),
	"weapon_pickup": preload("res://assets/audio/sfx/WeaponPickup.mp3"),
	"pistol_reload": preload("res://assets/audio/sfx/PistolReload.mp3"),
	"shotgun_reload": preload("res://assets/audio/sfx/ShotgunReload.mp3"),
	"explosion": preload("res://assets/audio/sfx/guns/explosion.ogg"),
	"boss_mg": preload("res://assets/audio/sfx/guns/boss_mg.ogg"),
	"boss_bolt": preload("res://assets/audio/sfx/guns/capper.ogg"),
	"boss_stomp": preload("res://assets/audio/sfx/robots/juggernaut_stomp.ogg"),
}

func play_sfx(sfx_name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.bus = &"SFX"
	p.stream = SFX[sfx_name]
	p.volume_db = volume_db
	p.pitch_scale = pitch
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


## Sets a bus's slider (0..1), applies it and saves it. 0 mutes the bus.
func set_volume(bus: StringName, value: float) -> void:
	volumes[bus] = clampf(value, 0.0, 1.0)
	_apply_volume(bus)
	_save_volumes()


func get_volume(bus: StringName) -> float:
	return volumes.get(bus, 1.0)


func _apply_volume(bus: StringName) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	var value: float = volumes[bus]
	AudioServer.set_bus_mute(index, value <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.001)))


func _load_volumes() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		for bus in VOLUME_BUSES:
			volumes[bus] = clampf(float(config.get_value("audio", String(bus), volumes[bus])), 0.0, 1.0)
	for bus in VOLUME_BUSES:
		_apply_volume(bus)


func _save_volumes() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	for bus in VOLUME_BUSES:
		config.set_value("audio", String(bus), volumes[bus])
	config.save(SETTINGS_PATH)
