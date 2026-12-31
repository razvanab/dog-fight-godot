extends Node
## Tiny sound effect player. All audio is placeholder and generated (see scripts/gen_audio.py).

var _streams := {}

const NAMES := [
	"cannon", "missile", "explosion", "lock", "hit", "warning", "dodge",
	"thunder", "engine", "levelup", "uiclick", "reload",
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NAMES:
		var path := "res://assets/sfx/%s.wav" % n
		if ResourceLoader.exists(path):
			_streams[n] = load(path)


func play(sound_name: String, volume_db := 0.0, pitch := 1.0) -> void:
	if not _streams.has(sound_name):
		return
	var p := AudioStreamPlayer.new()
	p.stream = _streams[sound_name]
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.bus = "Master"
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
