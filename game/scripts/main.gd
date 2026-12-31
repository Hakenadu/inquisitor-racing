extends Node
## Ablauf: Titel -> Auswahl -> Rennen. Pause liegt hier, damit sie über allem funktioniert.
var cur: Node
var over: CanvasLayer
var state := ""
var pause_ui: Control
var warm: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize(); Input.joy_connection_changed.connect(_joy)
	if G.args.has("test"): add_child(load("res://scripts/autotest.gd").new()); return
	go("title")

func go(s: String) -> void:
	get_tree().paused = false; state = ""
	if pause_ui: pause_ui.queue_free(); pause_ui = null
	if cur: cur.queue_free(); cur = null
	if over: over.queue_free(); over = null
	over = CanvasLayer.new(); over.layer = 50; add_child(over)
	var ld := Load.new(); over.add_child(ld)
	for i in 3: await get_tree().process_frame
	var w := get_window(); w.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED if s == "race" else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	match s:
		"title":
			var r := Race.new(); r.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(r); cur = r; G_view.apply(get_viewport(), 1); r.start(true)
			var m: Control = load("res://scripts/title.gd").new(); over.add_child(m); over.move_child(m, 0); Sfx.music("menu")
		"select":
			var m: Control = load("res://scripts/select.gd").new(); over.add_child(m); over.move_child(m, 0); Sfx.music("menu")
		"race":
			var r := Race.new(); r.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(r); cur = r; r.start(); Sfx.mus.stop(); Sfx.cur = ""
	for i in 4: await get_tree().process_frame
	if is_instance_valid(ld): ld.fade = true
	state = s

func _joy(dev: int, on: bool) -> void:
	if not on and state == "race" and pause_ui == null:
		for p in G.players:
			if p.dev == dev: _pause("Controller %d getrennt" % (dev + 1))

func _input(e: InputEvent) -> void:
	if state != "race" or cur == null or cur.ended: return
	var m := G.menu_event(e)
	if not m.is_empty() and m[1] == "start" and pause_ui == null: _pause("Pause"); get_viewport().set_input_as_handled()

func _pause(t: String) -> void:
	get_tree().paused = true; pause_ui = PauseUi.new(); pause_ui.title = t; pause_ui.main = self; over.add_child(pause_ui); Sfx.play("ok")

class Load extends Control:
	var fade := false
	func _ready() -> void: set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
	func _process(dt: float) -> void:
		if fade: modulate.a -= dt * 2.5
		if modulate.a <= 0: queue_free()
		queue_redraw()
	func _draw() -> void:
		if size.y < 80: return
		draw_rect(Rect2(Vector2.ZERO, size), Color(.015, .01, .015)); var s := size.y * .5; var tx: Texture2D = G.tx("res://ui/title.png")
		draw_texture_rect(tx, Rect2(size.x * .5 - s * .75, size.y * .2, s * 1.5, s), false)
		draw_string(load("res://fonts/ui.woff2"), Vector2(0, size.y * .82), "Motorenöl wird gesegnet …", HORIZONTAL_ALIGNMENT_CENTER, size.x, int(size.y * .03), Color(1, .75, .4))

class PauseUi extends Control:
	var title := ""
	var main: Node
	var sel := 0
	var age := 0.0
	const OPT := ["Weiter", "Neustart", "Fahrer wechseln", "Hauptmenü"]
	func _ready() -> void: set_anchors_and_offsets_preset(PRESET_FULL_RECT); process_mode = Node.PROCESS_MODE_ALWAYS
	func _process(dt: float) -> void: age += dt; queue_redraw()
	func _input(e: InputEvent) -> void:
		var m := G.menu_event(e)
		if m.is_empty() or age < .15: return
		get_viewport().set_input_as_handled()
		match m[1]:
			"up": sel = posmod(sel - 1, 4); Sfx.play("move")
			"down": sel = posmod(sel + 1, 4); Sfx.play("move")
			"start", "back": _go(0)
			"ok": _go(sel)
	func _go(s: int) -> void:
		Sfx.play("ok"); get_tree().paused = false; main.pause_ui = null; queue_free()
		if s > 0: main.go(["", "race", "select", "title"][s])
	func _draw() -> void:
		var k := size.y / 1080.0; draw_rect(Rect2(Vector2.ZERO, size), Color(.02, .01, .02, .7)); var f: Font = load("res://fonts/gothic.woff2")
		draw_string(f, Vector2(0, 330 * k), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, int(120 * k), Color(1, .78, .35))
		for i in 4: draw_string(f, Vector2(0, (500 + i * 90) * k), ("» %s «" if i == sel else "%s") % OPT[i], HORIZONTAL_ALIGNMENT_CENTER, size.x, int(66 * k), Color(1, .6, .15) if i == sel else Color(.78, .73, .7))
