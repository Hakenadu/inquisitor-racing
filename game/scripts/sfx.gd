extends Node
## Zentrale Klangausgabe. Alle Klänge und die Musik sind selbst erzeugt (tools/synth.py).

var snd := {}
var mus: AudioStreamPlayer
var cur := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mus = AudioStreamPlayer.new(); mus.volume_db = -9; add_child(mus)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())

func get_snd(n: String) -> AudioStream:
	if not snd.has(n):
		var p := "res://audio/%s.ogg" % n; snd[n] = load(p) if ResourceLoader.exists(p) else null
	return snd[n]

func play(n: String, vol := -3.0, pitch := 1.0) -> void:
	var s := get_snd(n)
	if s == null: return
	var p := AudioStreamPlayer.new(); p.stream = s; p.volume_db = vol; p.pitch_scale = pitch * randf_range(.97, 1.03); add_child(p); p.play(); p.finished.connect(p.queue_free)

func play_at(n: String, pos: Vector3) -> void:
	var s := get_snd(n)
	if s == null or get_tree().current_scene == null: return
	var p := AudioStreamPlayer3D.new(); p.stream = s; p.unit_size = 22; p.max_distance = 400; get_tree().current_scene.add_child(p); p.global_position = pos; p.play(); p.finished.connect(p.queue_free)

func music(n: String) -> void:
	if not G.music: mus.stop(); cur = ""; return
	if cur == n and mus.playing: return
	cur = n; var s := get_snd("music_" + n)
	if s: (s as AudioStreamOggVorbis).loop = true; mus.stream = s; mus.play()
