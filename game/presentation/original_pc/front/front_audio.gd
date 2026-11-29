extends Node
## Original PC MediaPlayer front cues. Call sites opt in; overlays and mouse motion are silent.
const Assets := preload("res://appearance/local_resources.gd")
const Prefs := preload("res://application/client_preferences.gd")
const BASE := "original_pc/front_audio/"
const WELCOME_AUDIO := "res://assets/local/original_pc/demo_integration/welcome-%s.ogg"
const CUES := ["HugeButtom", "MidButton", "Pop", "PopUp", "TinyButton", "passbutton", "Label"]

var music := AudioStreamPlayer.new()
var effects := AudioStreamPlayer.new()
var _lobby_music: AudioStreamMP3
var _welcome_tracks: Dictionary[String, AudioStreamOggVorbis] = {}
var _tracks: Dictionary[String, AudioStream] = {}


func _ready() -> void:
	music.name = "FrontMusic"
	effects.name = "FrontEffects"
	add_child(music)
	add_child(effects)
	var native := Assets.get_local(BASE + "outgame.mp3") as AudioStreamMP3
	if native != null:
		var track := native.duplicate() as AudioStreamMP3
		track.loop = true
		_lobby_music = track
		music.stream = track
	Prefs.live().audio_changed.connect(_apply_effects_level)
	_apply_effects_level()


func _apply_effects_level() -> void:
	effects.volume_linear = Prefs.live().audio_level("effects") / 100.0
	if effects.volume_linear <= 0.0:
		effects.stop()


func set_music(wanted: bool, level: int, welcome_theme := "") -> void:
	var target: AudioStream = _lobby_music
	if wanted and welcome_theme in ["185", "186"]:
		if not _welcome_tracks.has(welcome_theme):
			var path := WELCOME_AUDIO % welcome_theme
			var track := AudioStreamOggVorbis.load_from_file(path) if FileAccess.file_exists(path) else null
			if track != null:
				track.resource_name = "welcome-" + welcome_theme
				track.loop = true
			_welcome_tracks[welcome_theme] = track
		if _welcome_tracks[welcome_theme] != null:
			target = _welcome_tracks[welcome_theme]
	if wanted and music.stream != target:
		music.stop()
		music.stream = target
	music.volume_linear = clampi(level, 0, 100) / 100.0
	if not wanted or music.stream == null:
		music.stop()
	elif music.volume_linear <= 0.0:
		if music.playing:
			music.stream_paused = true
	else:
		music.stream_paused = false
		if not music.playing:
			music.play()


func play_cue(id: String) -> void:
	if effects.volume_linear <= 0.0 or id not in CUES:
		return
	if not _tracks.has(id):
		var path := "original_pc/classic/Label.mp3" if id == "Label" else BASE + id + ".mp3"
		_tracks[id] = Assets.get_local(path) as AudioStream
	var track: AudioStream = _tracks[id]
	if track != null:
		effects.stream = track
		effects.play()
