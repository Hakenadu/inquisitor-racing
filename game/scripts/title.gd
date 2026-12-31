extends Control
## Titelbild mit Einstellungen; dahinter fahren KI-Karts.
var sel := 0
var fb: Font = load("res://fonts/gothic.woff2")
var fu: Font = load("res://fonts/ui.woff2")
var t := 0.0
func _ready() -> void: set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
func rows() -> Array:
	return [["Rennen starten", ""], ["Runden", str(G.laps)], ["Fahrerfeld", str(G.field) if G.field > 1 else "nur Spieler"], ["KI-Gegner", ["Leicht", "Normal", "Schwer"][G.level]],
		["Grafik", ["Niedrig", "Mittel", "Hoch", "Ultra"][G.quality]], ["Musik", "An" if G.music else "Aus"], ["Vibration", "An" if G.rumble else "Aus"], ["Beenden", ""]]
func _process(dt: float) -> void: t += dt; queue_redraw()
func _input(e: InputEvent) -> void:
	var m := G.menu_event(e)
	if m.is_empty(): return
	match m[1]:
		"up": sel = posmod(sel - 1, 8); Sfx.play("move")
		"down": sel = posmod(sel + 1, 8); Sfx.play("move")
		"left": _chg(-1)
		"right": _chg(1)
		"ok", "start":
			if sel == 7: get_tree().quit()
			elif sel == 0: Sfx.play("ok"); G.save(); set_process_input(false); get_tree().current_scene.go("select")
			else: _chg(1)
func _chg(d: int) -> void:
	Sfx.play("move")
	match sel:
		1: G.laps = clampi(G.laps + d, 1, 9)
		2: var o := [1, 4, 6, 8]; G.field = o[clampi(o.find(G.field) + d, 0, 3)]
		3: G.level = posmod(G.level + d, 3)
		4: G.quality = posmod(G.quality + d, 4); G_view.apply(get_viewport(), 1)
		5: G.music = not G.music; Sfx.cur = ""; Sfx.music("menu")
		6: G.rumble = not G.rumble
	G.save()
func _draw() -> void:
	var w := size.x; var tx: Texture2D = G.tx("res://ui/title.png"); var s := 1.0 + sin(t * 1.4) * .012
	draw_rect(Rect2(0, 0, 700, size.y), Color(.02, .01, .02, .62)); draw_rect(Rect2(700, 0, 5, size.y), Color(1, .6, .15, .8))
	draw_texture_rect(tx, Rect2(350 - 310 * s, 28, 620 * s, 413 * s), false)
	var r := rows()
	for i in r.size():
		var y := 520 + i * 60; var c := Color(1, .62, .18) if i == sel else Color(.85, .8, .78)
		if i == sel: draw_rect(Rect2(60, y - 44, 580, 56), Color(1, .5, .1, .16))
		draw_string(fb, Vector2(84, y), r[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 46, c)
		if r[i][1] != "": draw_string(fu, Vector2(340, y), ("◄ %s ►" if i == sel else "%s") % r[i][1], HORIZONTAL_ALIGNMENT_RIGHT, 280, 34, c)
	draw_string(fu, Vector2(60, 1030), "Steuerkreuz/Stick wählen   A bestätigen   Controller: %d verbunden" % Input.get_connected_joypads().size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1, .65))
