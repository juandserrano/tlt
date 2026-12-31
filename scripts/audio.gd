extends Node

# Music and sound effects. Autoload "Audio". The menu's two switches mute the
# "Music" and "Sound" buses, so nothing here has to ask whether they are on.

# Asked for, whether or not the player can hear it; the tests listen to this
signal requested(sound: String)

const SOUNDS = {
	"move": preload("res://resources/sounds/chess_slide.wav"),
	"armor": preload("res://resources/sounds/chess_slide.wav"),
	"impact": preload("res://resources/sounds/falling_impact.wav"),
	"select": preload("res://resources/sounds/microtick.wav"),
	"dodge": preload("res://resources/sounds/gallop.wav"),
	"charge": preload("res://resources/sounds/star-rumble.wav"),
	"laser": preload("res://resources/sounds/queen-cannon.wav"),
	"fog": preload("res://resources/sounds/fog-swoosh.wav"),
	"moat": preload("res://resources/sounds/fog-swoosh.wav"),
}
# Loaded when chosen: a preloaded song is still held at shutdown
const SONGS = [
	"res://resources/sounds/forest_breath.mp3",
	"res://resources/sounds/iron_at_the_gate.mp3",
]
const EFFECT_DB: float = -10.0
const LOUDER_DB = {"dodge": 0.0} # the gallop is a quiet recording
const MUSIC_DB: float = -14.0
const VOICES: int = 8
# The same sound asked for again this soon is one sound, not a pile of them
const REPEAT_MSEC: int = 60

var voices: Array[AudioStreamPlayer] = []
var next_voice: int = 0
var last_played := {}
var music: AudioStreamPlayer

func _ready() -> void:
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Sound"
		add_child(voice)
		voices.append(voice)
	music = AudioStreamPlayer.new()
	music.bus = &"Music"
	music.volume_db = MUSIC_DB
	music.process_mode = Node.PROCESS_MODE_ALWAYS # goes on in the menu
	add_child(music)
	SaveGame.apply_settings()
	var song: AudioStreamMP3 = load(SONGS.pick_random())
	song.loop = true
	music.stream = song
	music.play()

func play(sound: String) -> void:
	requested.emit(sound)
	var now := Time.get_ticks_msec()
	if now - last_played.get(sound, -REPEAT_MSEC) < REPEAT_MSEC: return
	last_played[sound] = now
	var voice := voices[next_voice]
	next_voice = (next_voice + 1) % VOICES
	voice.stream = SOUNDS[sound]
	voice.volume_db = LOUDER_DB.get(sound, EFFECT_DB)
	# A little variety for the sounds that repeat all turn
	voice.pitch_scale = randf_range(0.85, 1.15) if sound in ["move", "impact"] else 1.0
	voice.play()

# Stopped before the engine shuts down, so no song is left holding its file
func _exit_tree() -> void:
	music.stop()
	music.stream = null
	for voice in voices:
		voice.stop()
		voice.stream = null
